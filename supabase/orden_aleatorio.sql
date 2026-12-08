-- =====================================================================
--  College Cup · Orden aleatorio de opciones (por alumno)
--  Como la IA deja siempre la respuesta correcta en la opción A, las
--  opciones se mezclan para cada alumno. Cada alumno ve un orden distinto
--  pero estable (el mismo en el examen y en su revisión).
--  Ejecutar en: Supabase > SQL Editor
-- =====================================================================

create or replace function public.get_quiz_for_student(p_quiz_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  q     public.quizzes%rowtype;
  v_cat uuid;
begin
  select category_id into v_cat from public.profiles where id = auth.uid();
  select * into q from public.quizzes where id = p_quiz_id;

  if not found or not q.is_published then
    raise exception 'Cuestionario no disponible';
  end if;
  if q.category_id is distinct from v_cat and not public.is_admin() then
    raise exception 'Este cuestionario no pertenece a tu categoría';
  end if;
  if now() < q.opens_at or now() > q.closes_at then
    raise exception 'El cuestionario está fuera del periodo de disponibilidad';
  end if;
  if exists (select 1 from public.results
             where quiz_id = p_quiz_id and student_id = auth.uid()) then
    raise exception 'Ya realizaste este cuestionario';
  end if;

  return (
    select coalesce(jsonb_agg(
      jsonb_build_object(
        'id',         qu.id,
        'statement',  qu.statement,
        'media_type', qu.media_type,
        'media_url',  qu.media_url,
        'points',     qu.points,
        'position',   qq.position,
        'options', (
          select coalesce(jsonb_agg(
            jsonb_build_object(
              'id',        o.id,
              'content',   o.content,
              'media_url', o.media_url,
              'position',  o.position
            ) order by md5(o.id::text || auth.uid()::text)), '[]'::jsonb)
          from public.question_options o
          where o.question_id = qu.id
        )
      ) order by qq.position), '[]'::jsonb)
    from public.quiz_questions qq
    join public.questions qu on qu.id = qq.question_id
    where qq.quiz_id = p_quiz_id
  );
end;
$$;

create or replace function public.get_result_review(p_result_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  res public.results%rowtype;
begin
  select * into res from public.results where id = p_result_id;
  if not found then
    raise exception 'Resultado no encontrado';
  end if;
  if res.student_id <> auth.uid() and not public.is_admin() and not public.is_coach() then
    raise exception 'No tienes permiso para ver este resultado';
  end if;

  return jsonb_build_object(
    'result', to_jsonb(res) - 'answers',
    'quiz_title', (select title from public.quizzes where id = res.quiz_id),
    'questions', (
      select coalesce(jsonb_agg(
        jsonb_build_object(
          'id',                 qu.id,
          'statement',          qu.statement,
          'media_type',         qu.media_type,
          'media_url',          qu.media_url,
          'explanation',        qu.explanation,
          'points',             qu.points,
          'selected_option_id', ra.selected_option_id,
          'is_correct',         ra.is_correct,
          'options', (
            select coalesce(jsonb_agg(
              jsonb_build_object(
                'id',         o.id,
                'content',    o.content,
                'media_url',  o.media_url,
                'is_correct', o.is_correct,
                'position',   o.position
              ) order by md5(o.id::text || res.student_id::text)), '[]'::jsonb)
            from public.question_options o
            where o.question_id = qu.id
          )
        ) order by ra.position), '[]'::jsonb)
      from public.result_answers ra
      join public.questions qu on qu.id = ra.question_id
      where ra.result_id = p_result_id
    )
  );
end;
$$;
