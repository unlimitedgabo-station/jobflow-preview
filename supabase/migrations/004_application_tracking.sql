-- JobFlow AI — Migración 004 (BORRADOR, no ejecutar sin revisión)
-- Seguimiento inteligente: la empresa dueña de la vacante actualiza el
-- estado de las solicitudes ligadas a su vacante. Sin inventar revisiones:
-- "seen" solo cuando la empresa abre el currículum desde su panel.
alter table public.applications
  add column if not exists job_id uuid references public.jobs(id) on delete set null,
  add column if not exists employer_status text
    check (employer_status is null or employer_status in
      ('received','seen','review','interview','offer','rejected')),
  add column if not exists employer_updated_at timestamptz;

create table if not exists public.application_messages (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.applications(id) on delete cascade,
  sender_id uuid not null,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);
alter table public.application_messages enable row level security;
-- Políticas a revisar con diagnóstico antes de ejecutar:
-- candidato y empresa dueña de la vacante leen/escriben sus mensajes;
-- empresa actualiza solo employer_status de solicitudes de sus vacantes.

-- RLS: empresa dueña lee solicitudes de sus vacantes y actualiza
-- SOLO employer_status/employer_updated_at (verificar con diagnóstico
-- que no existan políticas permisivas previas en applications).
drop policy if exists "Employers read applications of own jobs" on public.applications;
create policy "Employers read applications of own jobs" on public.applications
  for select using (exists (select 1 from public.jobs j
    where j.id = applications.job_id and j.owner_id = auth.uid())
    and applications.status <> 'saved');
drop policy if exists "Employers update status of own job applications" on public.applications;
create policy "Employers update status of own job applications" on public.applications
  for update using (exists (select 1 from public.jobs j
    where j.id = applications.job_id and j.owner_id = auth.uid())
    and applications.status <> 'saved')
  with check (exists (select 1 from public.jobs j
    where j.id = applications.job_id and j.owner_id = auth.uid())
    and applications.status <> 'saved');

-- Mensajes: candidato dueño de la solicitud o empresa dueña de la vacante.
drop policy if exists "Application participants read messages" on public.application_messages;
create policy "Application participants read messages" on public.application_messages
  for select using (exists (select 1 from public.applications a
    left join public.jobs j on j.id = a.job_id
    where a.id = application_messages.application_id
      and a.status <> 'saved'
      and (a.user_id = auth.uid() or j.owner_id = auth.uid())));
drop policy if exists "Application participants send messages" on public.application_messages;
create policy "Application participants send messages" on public.application_messages
  for insert with check (sender_id = auth.uid() and exists (
    select 1 from public.applications a
    left join public.jobs j on j.id = a.job_id
    where a.id = application_messages.application_id
      and a.status <> 'saved'
      and (a.user_id = auth.uid() or j.owner_id = auth.uid())));

-- cv_path: ruta del currículum en bucket privado documents (opcional).
alter table public.applications
  add column if not exists cv_path text;

-- La empresa SOLO puede cambiar employer_status/employer_updated_at.
-- RLS no limita columnas: se impone con trigger.
create or replace function public.guard_employer_application_update()
returns trigger language plpgsql as $$
declare
  o jsonb := to_jsonb(old) - 'employer_status' - 'employer_updated_at';
  n jsonb := to_jsonb(new) - 'employer_status' - 'employer_updated_at';
  is_employer boolean;
begin
  if auth.uid() is null then
    return new; -- SQL Editor / service_role
  end if;
  if auth.uid() = old.user_id then
    -- Candidato: nunca toca el estado empresarial.
    if new.employer_status is distinct from old.employer_status
       or new.employer_updated_at is distinct from old.employer_updated_at
       or new.user_id is distinct from old.user_id
       or new.job_id is distinct from old.job_id then
      raise exception 'El candidato no puede modificar el estado empresarial ni la identidad de la solicitud';
    end if;
    return new;
  end if;
  select exists (select 1 from public.jobs j
    where j.id = old.job_id and j.owner_id = auth.uid()) into is_employer;
  if is_employer then
    -- Empresa: solo estado empresarial.
    if o is distinct from n then
      raise exception 'La empresa solo puede actualizar el estado empresarial';
    end if;
    return new;
  end if;
  raise exception 'Sin permiso para modificar esta solicitud';
end $$;
drop trigger if exists guard_employer_application_update on public.applications;
create trigger guard_employer_application_update
  before update on public.applications
  for each row execute function public.guard_employer_application_update();

-- Ampliar estados del candidato (diagnóstico 2026-12-09: el CHECK actual
-- solo permite los valores antiguos y rechazaría los nuevos al sincronizar).
do $$
declare c record;
begin
  for c in
    select con.conname
    from pg_constraint con
    join pg_attribute att
      on att.attrelid = con.conrelid and att.attnum = any(con.conkey)
    where con.conrelid = 'public.applications'::regclass
      and con.contype = 'c'
      and array_length(con.conkey, 1) = 1
      and att.attname = 'status'
  loop
    execute format('alter table public.applications drop constraint %I', c.conname);
  end loop;
end $$;
alter table public.applications drop constraint if exists applications_status_check;
alter table public.applications add constraint applications_status_check
  check (status in ('saved','applied','received','seen','review',
                    'interview','offer','rejected','withdrawn'));

-- Bucket documents sigue privado. La empresa dueña de la vacante puede
-- leer SOLO el archivo cv_path de solicitudes de sus vacantes (para
-- generar el enlace firmado); ningún otro usuario ajeno puede.
drop policy if exists "Employers read candidate resume of own jobs" on storage.objects;
create policy "Employers read candidate resume of own jobs" on storage.objects
  for select using (
    bucket_id = 'documents' and exists (
      select 1 from public.applications a
      join public.jobs j on j.id = a.job_id
      where a.status <> 'saved'
        and a.cv_path = storage.objects.name
        and (storage.foldername(storage.objects.name))[1] = a.user_id::text
        and j.owner_id = auth.uid()));

-- Permisos explícitos: mensajes solo leer y enviar, nunca editar/borrar.
revoke all on public.application_messages from anon, authenticated;
grant select, insert on public.application_messages to authenticated;
