-- =====================================================================
--  College Cup · Grupos de preguntas compartidas
--  Ej.: "Fútbol 11" (U14, U16, U19, Fem) comparte preguntas;
--       cada categoría sigue teniendo sus propias evaluaciones.
--  Ejecutar en: Supabase Dashboard > SQL Editor > New query
--  Es idempotente: se puede correr varias veces.
-- =====================================================================

-- 1) Tabla de grupos
create table if not exists public.question_groups (
  id          uuid primary key default gen_random_uuid(),
  name        text not null unique,
  description text,
  created_at  timestamptz not null default now()
);

alter table public.question_groups enable row level security;

drop policy if exists question_groups_read on public.question_groups;
create policy question_groups_read on public.question_groups
  for select to authenticated using (true);

drop policy if exists question_groups_admin on public.question_groups;
create policy question_groups_admin on public.question_groups
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

grant select, insert, update, delete on public.question_groups to authenticated;

-- 2) Cada categoría pertenece (opcionalmente) a un grupo
alter table public.categories
  add column if not exists group_id uuid references public.question_groups(id) on delete set null;

-- 3) Cada pregunta es: compartida en un grupo  O  exclusiva de una categoría
alter table public.questions
  add column if not exists group_id uuid references public.question_groups(id) on delete restrict;
alter table public.questions alter column category_id drop not null;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'questions_scope_check') then
    alter table public.questions
      add constraint questions_scope_check
      check ((category_id is null) <> (group_id is null));
  end if;
end $$;

-- 4) Grupos iniciales
insert into public.question_groups (name, description) values
  ('Fútbol 11', 'U14 en adelante y Fem'),
  ('Fútbol 9',  'Categorías menores de U14'),
  ('Baby',      'Categorías Baby'),
  ('Voleibol',  'Jugadores de voleibol')
on conflict (name) do nothing;

-- 5) Asignar categorías a su grupo (solo las que aún no tienen grupo)
update public.categories c set group_id = g.id
  from public.question_groups g
 where c.group_id is null and g.name = 'Fútbol 11'
   and c.name in ('U14', 'U16', 'U19', 'Fem');

update public.categories c set group_id = g.id
  from public.question_groups g
 where c.group_id is null and g.name = 'Fútbol 9'
   and c.name in ('U8', 'U10', 'U10-Fem', 'U12');

update public.categories c set group_id = g.id
  from public.question_groups g
 where c.group_id is null and g.name = 'Baby'
   and c.name in ('Baby 2-4', 'Baby 5-6');

update public.categories c set group_id = g.id
  from public.question_groups g
 where c.group_id is null and g.name = 'Voleibol'
   and c.name in ('Volley');

-- 6) Revisión: cómo quedó cada categoría
select c.name as categoria, coalesce(g.name, '— sin grupo —') as grupo
  from public.categories c
  left join public.question_groups g on g.id = c.group_id
 order by g.name nulls last, c.name;
