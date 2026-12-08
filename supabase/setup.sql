-- =====================================================================
--  College Cup · SQL complementario para Supabase
--  Ejecutar completo en: Supabase Dashboard > SQL Editor > New query
--  Es idempotente: se puede correr varias veces sin romper nada.
--
--  Supone que ya existen tu función is_admin() y tus tablas.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 00) Función is_coach() (se usa en revisión de resultados y Top 10)
-- ---------------------------------------------------------------------
create or replace function public.is_coach()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'coach'
  );
$$;
grant execute on function public.is_coach() to anon, authenticated;

-- ---------------------------------------------------------------------
-- 1) Crear perfil automáticamente al registrarse (nombre + categoría)
--    El rol SIEMPRE es 'student' (no se confía en lo que mande la app).
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_cat_id   uuid;
  v_cat_name text;
begin
  begin
    v_cat_id := nullif(new.raw_user_meta_data->>'category_id', '')::uuid;
  exception when others then
    v_cat_id := null;
  end;

  select name into v_cat_name from public.categories where id = v_cat_id;

  insert into public.profiles (id, name, email, role, category, category_id, created_at)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data->>'name', ''), split_part(new.email, '@', 1)),
    new.email,
    'student',
    v_cat_name,
    v_cat_id,
    now()
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- 2) Proteger campos sensibles del perfil
--    Un alumno puede editar su nombre, pero NO su rol, correo ni categoría.
-- ---------------------------------------------------------------------
create or replace function public.protect_profile_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- auth.uid() es null cuando se ejecuta desde el SQL Editor / service role
  if auth.uid() is not null and not public.is_admin() then
    if new.role is distinct from old.role
       or new.category_id is distinct from old.category_id
       or new.category is distinct from old.category
       or new.email is distinct from old.email then
      raise exception 'No tienes permiso para cambiar rol, correo o categoría';
    end if;
  end if;

  -- Mantener sincronizado el nombre de la categoría (columna de texto)
  if new.category_id is distinct from old.category_id then
    select name into new.category from public.categories where id = new.category_id;
  end if;

  return new;
end;
$$;

drop trigger if exists protect_profile_fields on public.profiles;
create trigger protect_profile_fields
  before update on public.profiles
  for each row execute function public.protect_profile_fields();

-- ---------------------------------------------------------------------
-- 3) Un solo intento por alumno y cuestionario
-- ---------------------------------------------------------------------
create unique index if not exists results_one_attempt
  on public.results (student_id, quiz_id)
  where quiz_id is not null;

-- La calificación ahora se hace en el servidor (submit_quiz).
-- Quitamos el INSERT directo para que nadie pueda "inventarse" una nota.
drop policy if exists results_insert on public.results;

-- ---------------------------------------------------------------------
-- 4) RPC: obtener preguntas de un cuestionario (SIN respuestas correctas)
-- ---------------------------------------------------------------------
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

-- ---------------------------------------------------------------------
-- 5) RPC: enviar respuestas y calificar automáticamente
--    p_answers = { "<question_id>": "<option_id>", ... }
-- ---------------------------------------------------------------------
create or replace function public.submit_quiz(p_quiz_id uuid, p_answers jsonb)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  q          public.quizzes%rowtype;
  p          public.profiles%rowtype;
  r          record;
  v_result   uuid := gen_random_uuid();
  v_score    int := 0;
  v_total    int := 0;
  v_pct      numeric;
  v_level    text;
  v_sel      uuid;
  v_ok       boolean;
  v_answers  jsonb := '[]'::jsonb;
begin
  select * into p from public.profiles where id = auth.uid();
  if not found then
    raise exception 'Perfil no encontrado';
  end if;

  select * into q from public.quizzes where id = p_quiz_id;
  if not found or not q.is_published then
    raise exception 'Cuestionario no disponible';
  end if;
  if q.category_id is distinct from p.category_id then
    raise exception 'Este cuestionario no pertenece a tu categoría';
  end if;
  -- 5 minutos de gracia para quien empezó justo antes del cierre
  if now() < q.opens_at or now() > q.closes_at + interval '5 minutes' then
    raise exception 'El cuestionario está fuera del periodo de disponibilidad';
  end if;

  -- Evita doble envío simultáneo
  perform pg_advisory_xact_lock(hashtext(p.id::text || p_quiz_id::text));
  if exists (select 1 from public.results
             where quiz_id = p_quiz_id and student_id = p.id) then
    raise exception 'Ya realizaste este cuestionario';
  end if;

  for r in
    select qu.id, qu.points, qq.position,
           (select o.id from public.question_options o
             where o.question_id = qu.id and o.is_correct
             order by o.position limit 1) as correct_id
    from public.quiz_questions qq
    join public.questions qu on qu.id = qq.question_id
    where qq.quiz_id = p_quiz_id
    order by qq.position
  loop
    begin
      v_sel := nullif(p_answers->>(r.id::text), '')::uuid;
    exception when others then
      v_sel := null;
    end;

    -- La opción enviada debe pertenecer a esa pregunta
    if v_sel is not null and not exists (
      select 1 from public.question_options
      where id = v_sel and question_id = r.id
    ) then
      v_sel := null;
    end if;

    v_ok := v_sel is not null and exists (
      select 1 from public.question_options
      where id = v_sel and question_id = r.id and is_correct
    );

    v_total := v_total + coalesce(r.points, 1);
    if v_ok then
      v_score := v_score + coalesce(r.points, 1);
    end if;

    v_answers := v_answers || jsonb_build_array(jsonb_build_object(
      'question_id',        r.id,
      'selected_option_id', v_sel,
      'correct_option_id',  r.correct_id,
      'is_correct',         v_ok,
      'position',           r.position
    ));
  end loop;

  if v_total = 0 then
    raise exception 'El cuestionario no tiene preguntas';
  end if;

  v_pct := round(v_score * 100.0 / v_total, 2);
  v_level := case
    when v_pct >= 90 then 'Excelente'
    when v_pct >= 75 then 'Muy bien'
    when v_pct >= 60 then 'Aprobado'
    else 'Necesita mejorar'
  end;

  insert into public.results
    (id, student_id, student_name, student_email, category, score, total,
     percentage, level, answers, created_at, quiz_id)
  values
    (v_result, p.id, p.name, p.email,
     (select name from public.categories where id = q.category_id),
     v_score, v_total, v_pct, v_level, v_answers, now(), p_quiz_id);

  insert into public.result_answers
    (result_id, question_id, selected_option_id, is_correct, position)
  select v_result,
         (a->>'question_id')::uuid,
         nullif(a->>'selected_option_id', '')::uuid,
         (a->>'is_correct')::boolean,
         (a->>'position')::int2
  from jsonb_array_elements(v_answers) a;

  return v_result;
end;
$$;

-- ---------------------------------------------------------------------
-- 6) RPC: revisión de un resultado (con respuestas correctas)
--    Puede verlo el dueño del resultado, un admin o un coach.
-- ---------------------------------------------------------------------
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

-- ---------------------------------------------------------------------
-- 7) RPC: Top 10 de la categoría (del cuestionario más reciente)
-- ---------------------------------------------------------------------
create or replace function public.get_category_top10(p_category_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_cat  uuid;
  v_quiz public.quizzes%rowtype;
begin
  if p_category_id is not null and (public.is_admin() or public.is_coach()) then
    v_cat := p_category_id;
  else
    select category_id into v_cat from public.profiles where id = auth.uid();
  end if;

  select * into v_quiz
  from public.quizzes q
  where q.category_id = v_cat
    and q.is_published
    and q.opens_at <= now()
    and exists (select 1 from public.results r where r.quiz_id = q.id)
  order by q.opens_at desc
  limit 1;

  if not found then
    return jsonb_build_object('quiz_title', null, 'rows', '[]'::jsonb);
  end if;

  return jsonb_build_object(
    'quiz_title', v_quiz.title,
    'category',   (select name from public.categories where id = v_cat),
    'rows', (
      select coalesce(jsonb_agg(t order by t.rank), '[]'::jsonb)
      from (
        select row_number() over (order by r.percentage desc, r.created_at asc) as rank,
               r.student_name,
               r.score,
               r.total,
               r.percentage,
               r.level,
               (r.student_id = auth.uid()) as is_me
        from public.results r
        where r.quiz_id = v_quiz.id
        order by r.percentage desc, r.created_at asc
        limit 10
      ) t
    )
  );
end;
$$;

-- Permisos de ejecución
revoke all on function public.get_quiz_for_student(uuid)  from public, anon;
revoke all on function public.submit_quiz(uuid, jsonb)     from public, anon;
revoke all on function public.get_result_review(uuid)      from public, anon;
revoke all on function public.get_category_top10(uuid)     from public, anon;
grant execute on function public.get_quiz_for_student(uuid) to authenticated;
grant execute on function public.submit_quiz(uuid, jsonb)    to authenticated;
grant execute on function public.get_result_review(uuid)     to authenticated;
grant execute on function public.get_category_top10(uuid)    to authenticated;

-- ---------------------------------------------------------------------
-- 8) Storage para imágenes y videos de las preguntas
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('quiz-media', 'quiz-media', true)
on conflict (id) do nothing;

drop policy if exists quiz_media_read   on storage.objects;
drop policy if exists quiz_media_insert on storage.objects;
drop policy if exists quiz_media_update on storage.objects;
drop policy if exists quiz_media_delete on storage.objects;

create policy quiz_media_read on storage.objects
  for select using (bucket_id = 'quiz-media');
create policy quiz_media_insert on storage.objects
  for insert to authenticated with check (bucket_id = 'quiz-media' and public.is_admin());
create policy quiz_media_update on storage.objects
  for update to authenticated using (bucket_id = 'quiz-media' and public.is_admin());
create policy quiz_media_delete on storage.objects
  for delete to authenticated using (bucket_id = 'quiz-media' and public.is_admin());

-- ---------------------------------------------------------------------
-- 9) Crear tu primer administrador (cambia el correo y descomenta)
-- ---------------------------------------------------------------------
-- update public.profiles set role = 'admin' where email = 'tu-correo@collegecup-ca.com';
