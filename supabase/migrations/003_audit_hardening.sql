-- JobFlow AI — Migración 003 (auditoría 2026-12-08, revisión PR #5)
-- Ejecutar en Supabase > SQL Editor SOLO tras correr 003_diagnostico.sql.
-- Segura e idempotente: se puede correr más de una vez sin error.
-- No borra registros. No contiene claves secretas.

-- 1) Donaciones: lectura pública; NADIE escribe desde la app.
--    Se eliminan TODAS las políticas existentes de la tabla (cualquier
--    nombre, cualquier comando), no solo las conocidas, para que ninguna
--    política permisiva deje INSERT/UPDATE/DELETE a anon o authenticated.
--    Las donaciones se registran solo desde el SQL Editor / panel
--    (service_role), que no pasa por RLS.
create table if not exists public.donations (
  id uuid primary key default gen_random_uuid(),
  name text check (name is null or char_length(name) <= 80),
  amount numeric not null check (amount > 0 and amount <= 100000),
  created_at timestamptz not null default now()
);
alter table public.donations enable row level security;

do $$
declare
  pol record;
begin
  for pol in
    select policyname
    from pg_policies
    where schemaname = 'public' and tablename = 'donations'
  loop
    execute format('drop policy if exists %I on public.donations', pol.policyname);
  end loop;
end $$;

-- Única política resultante: SELECT público (contador y apoyos recientes).
-- Sin políticas de INSERT/UPDATE/DELETE, RLS niega toda escritura a
-- anon y authenticated.
create policy "donations public read"
  on public.donations
  for select
  to anon, authenticated
  using (true);

-- 2) Vacantes: salario con decimales ($18.50 se guarda 18.50, no 19).
--    Las columnas eran integer; pasarlas a numeric(10,2) conserva los
--    valores existentes. Idempotente: repetir el alter no cambia nada.
alter table public.jobs
  alter column salary_min type numeric(10,2) using salary_min::numeric(10,2),
  alter column salary_max type numeric(10,2) using salary_max::numeric(10,2);

-- 3) Vacantes: límites anti-abuso y URL segura (idempotente vía DO).
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'jobs_title_len' and conrelid = 'public.jobs'::regclass) then
    alter table public.jobs add constraint jobs_title_len
      check (char_length(title) between 1 and 160);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'jobs_company_len' and conrelid = 'public.jobs'::regclass) then
    alter table public.jobs add constraint jobs_company_len
      check (char_length(company) between 1 and 160);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'jobs_description_len' and conrelid = 'public.jobs'::regclass) then
    alter table public.jobs add constraint jobs_description_len
      check (char_length(description) between 1 and 4000);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'jobs_salary_sane' and conrelid = 'public.jobs'::regclass) then
    alter table public.jobs add constraint jobs_salary_sane check (
      (salary_min is null or salary_min between 0 and 1000000) and
      (salary_max is null or salary_max between 0 and 1000000) and
      (salary_min is null or salary_max is null or salary_max >= salary_min));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'jobs_url_scheme' and conrelid = 'public.jobs'::regclass) then
    alter table public.jobs add constraint jobs_url_scheme check (
      url is null or url ~* '^(https://|http://|mailto:|tel:)');
  end if;
end $$;

-- 4) Respaldo de CV: índice único que el upsert (user_id,title) necesita.
create unique index if not exists cv_backups_user_title_uidx
  on public.cv_backups (user_id, title);

-- 5) Perfil: impedir cambiar el id en un update (idempotente).
drop policy if exists "Profiles can be updated by owner" on public.profiles;
create policy "Profiles can be updated by owner" on public.profiles
  for update using (auth.uid() = id) with check (auth.uid() = id);

-- 6) Vacantes: dueño explícito también en WITH CHECK (insert/update).
--    OJO: esta política es permisiva y se suma a cualquier otra existente
--    de jobs; revisar con el diagnóstico que no haya políticas abiertas.
drop policy if exists "Owners can manage jobs" on public.jobs;
create policy "Owners can manage jobs" on public.jobs
  for all using (auth.uid() = owner_id) with check (auth.uid() = owner_id);
