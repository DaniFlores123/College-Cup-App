-- =====================================================================
--  College Cup · Anuncios (publicidad para alumnos)
--  Ejecutar en: Supabase Dashboard > SQL Editor > New query
--  Es idempotente: se puede correr varias veces.
-- =====================================================================

create table if not exists public.ads (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  ad_type     text not null check (ad_type in ('popup', 'banner')),   -- popup = grande, banner = inferior
  media_type  text not null check (media_type in ('image', 'video')),
  media_url   text not null,
  link_url    text,                                                   -- opcional: a dónde lleva al tocarlo
  starts_at   timestamptz not null,                                   -- apertura
  ends_at     timestamptz not null,                                   -- cierre
  is_active   boolean not null default true,                          -- pausar sin borrar
  created_by  uuid default auth.uid() references auth.users(id) on delete set null,
  created_at  timestamptz not null default now(),
  constraint ads_dates_check check (ends_at > starts_at)
);

create index if not exists ads_schedule_idx
  on public.ads (ad_type, is_active, starts_at, ends_at);

alter table public.ads enable row level security;

-- Administradores: control total
drop policy if exists ads_admin on public.ads;
create policy ads_admin on public.ads
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Alumnos: solo ven anuncios activos dentro de su periodo
drop policy if exists ads_read_live on public.ads;
create policy ads_read_live on public.ads
  for select to authenticated
  using (is_active and now() between starts_at and ends_at);

grant select, insert, update, delete on public.ads to authenticated;

-- Las imágenes y videos se guardan en el bucket 'quiz-media' (carpeta ads/),
-- que ya tiene permisos de subida para administradores.
