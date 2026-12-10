-- JobFlow AI — Migración 006: bolsa de talento (avisos por WhatsApp/correo)
create table if not exists public.talent_pool (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 120),
  contact text not null check (char_length(contact) between 5 and 160),
  trade text,
  city text,
  created_at timestamptz not null default now()
);
alter table public.talent_pool enable row level security;
drop policy if exists "Anyone can join talent pool" on public.talent_pool;
create policy "Anyone can join talent pool" on public.talent_pool
  for insert to anon, authenticated with check (true);
revoke all on public.talent_pool from anon, authenticated;
grant insert on public.talent_pool to anon, authenticated;
