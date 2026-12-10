-- JobFlow AI — Migración 005: permisos de tabla (ejecutada 2026-12-09)
-- Supabase nuevo no da CRUD automático a authenticated/anon.
grant select, insert, update, delete on public.profiles, public.jobs,
  public.applications, public.saved_searches, public.interviews,
  public.cv_backups to authenticated;
grant select on public.jobs, public.donations to anon;
