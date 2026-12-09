-- JobFlow AI — Diagnóstico previo a la migración 003 (PR #5)
-- Correr en Supabase > SQL Editor ANTES de 003_audit_hardening.sql.
-- Solo lectura: no modifica nada.

-- A) ¿Existe la tabla donations y tiene RLS activado?
select relname, relrowsecurity as rls_enabled
from pg_class
where relnamespace = 'public'::regnamespace and relname = 'donations';

-- B) TODAS las políticas actuales de donations (comando, roles, condición).
--    Revisar cualquier INSERT/UPDATE/DELETE/ALL para anon o authenticated:
--    la migración 003 las elimina todas y deja solo SELECT público.
select policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public' and tablename = 'donations'
order by cmd, policyname;

-- C) Filas existentes (la migración NO las borra).
--    Seguro si donations aún no existe: detecta y continúa sin errores.
do $$
declare
  total bigint;
  suma numeric;
begin
  if to_regclass('public.donations') is null then
    raise notice 'La tabla public.donations todavía no existe. La migración 003 la creará; no hay filas que revisar.';
  else
    execute 'select count(*), coalesce(sum(amount), 0) from public.donations'
      into total, suma;
    raise notice 'Donaciones existentes: % filas, suma %. La migración NO las borra.', total, suma;
  end if;
end $$;

-- Para ver las últimas 20 donaciones (solo si la tabla ya existe),
-- descomenta la siguiente consulta después de confirmar en A) que existe:
-- select id, name, amount, created_at
-- from public.donations
-- order by created_at desc
-- limit 20;

-- D) Políticas de jobs (detectar políticas permisivas abiertas que se
--    sumarían a "Owners can manage jobs").
select policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public' and tablename = 'jobs'
order by cmd, policyname;

-- E) Tipo actual de las columnas de salario (debe pasar a numeric(10,2)).
select column_name, data_type, numeric_precision, numeric_scale
from information_schema.columns
where table_schema = 'public' and table_name = 'jobs'
  and column_name in ('salary_min', 'salary_max');

-- F) Vacantes que violarían las nuevas constraints (revisar antes de correr).
select id, title, salary_min, salary_max, url
from public.jobs
where char_length(title) not between 1 and 160
   or char_length(company) not between 1 and 160
   or char_length(description) not between 1 and 4000
   or (salary_min is not null and salary_min not between 0 and 1000000)
   or (salary_max is not null and salary_max not between 0 and 1000000)
   or (salary_min is not null and salary_max is not null and salary_max < salary_min)
   or (url is not null and url !~* '^(https://|http://|mailto:|tel:)');

-- G) Duplicados que impedirían el índice único de cv_backups.
select user_id, title, count(*) as copias
from public.cv_backups
group by user_id, title
having count(*) > 1;
