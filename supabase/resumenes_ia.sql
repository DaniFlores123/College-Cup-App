-- =====================================================================
--  College Cup · Resúmenes de estudio con IA
--  Ejecutar en: Supabase Dashboard > SQL Editor > New query
--  Es idempotente: se puede correr varias veces.
-- =====================================================================

-- Resumen personal de cada alumno (uno por resultado; se genera una sola vez)
create table if not exists public.study_summaries (
  result_id    uuid primary key references public.results(id) on delete cascade,
  student_id   uuid not null references public.profiles(id) on delete cascade,
  summary      jsonb not null,
  focus_topics text[] not null default '{}',   -- temas a repasar (para el progreso)
  percentage   numeric,
  created_at   timestamptz not null default now()
);

alter table public.study_summaries enable row level security;

drop policy if exists study_summaries_read on public.study_summaries;
create policy study_summaries_read on public.study_summaries
  for select to authenticated
  using (student_id = auth.uid() or public.is_admin());

grant select on public.study_summaries to authenticated;

-- Resumen grupal de cada evaluación (para entrenadores)
create table if not exists public.quiz_group_summaries (
  quiz_id       uuid primary key references public.quizzes(id) on delete cascade,
  summary       jsonb not null,
  results_count int not null,                   -- cuántos resultados había al generarlo
  created_at    timestamptz not null default now()
);

alter table public.quiz_group_summaries enable row level security;

drop policy if exists quiz_group_summaries_read on public.quiz_group_summaries;
create policy quiz_group_summaries_read on public.quiz_group_summaries
  for select to authenticated
  using (public.is_admin());

grant select on public.quiz_group_summaries to authenticated;

-- Los resúmenes solo los crea la función "study-summary" (con la llave de servicio),
-- por eso no hay políticas de INSERT/UPDATE para usuarios.
