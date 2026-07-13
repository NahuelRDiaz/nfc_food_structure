-- =========================================================
-- NutriTap — Schema inicial + RLS
-- Ejecutar como una migración de Supabase:
--   supabase migration new init_schema
--   (pegar este contenido en el archivo generado)
--   supabase db push
-- =========================================================

-- Extensión necesaria para gen_random_uuid()
create extension if not exists "pgcrypto";

-- =========================================================
-- 1. PROFILES
-- 1:1 con auth.users. Guarda objetivo, restricciones y biometría.
-- =========================================================
create table public.profiles (
  user_id       uuid primary key references auth.users(id) on delete cascade,
  nombre        text not null,
  objetivo      text not null check (objetivo in (
                  'perdida_grasa', 'ganancia_muscular', 'mantenimiento', 'rendimiento'
                )),
  restricciones text[] default '{}',        -- ej: ['vegano', 'sin_gluten', 'sin_lactosa']
  biometria     jsonb,                      -- ej: {"peso_kg": 78, "altura_cm": 175, "edad": 29, "sexo": "M"}
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

comment on table public.profiles is 'Perfil nutricional del usuario, vinculado 1:1 a auth.users';
comment on column public.profiles.biometria is 'Datos opcionales para cálculo de BMR/TDEE en python-worker';

-- =========================================================
-- 2. NFC_TAGS
-- Mapeo tagId corto (grabado en el chip físico) -> user_id
-- =========================================================
create table public.nfc_tags (
  tag_id      text primary key,             -- ej: nanoid corto, "a1B2c3D4"
  user_id     uuid not null references public.profiles(user_id) on delete cascade,
  activo      boolean not null default true,
  created_at  timestamptz not null default now()
);

comment on table public.nfc_tags is 'Vincula el ID grabado en el chip NFC físico con un usuario. tag_id es público (se puede leer con cualquier lector NFC), por eso NO se usa como secreto.';

create index idx_nfc_tags_user_id on public.nfc_tags(user_id);
create index idx_nfc_tags_activo on public.nfc_tags(activo) where activo = true;

-- =========================================================
-- 3. MENUS
-- Menú generado por el workflow de n8n. contenido = JSON del LLM.
-- =========================================================
create table public.menus (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references public.profiles(user_id) on delete cascade,
  objetivo_snapshot text not null,           -- copia del objetivo al momento de generar (auditable si el user lo cambia después)
  contenido         jsonb not null,          -- JSON validado según el schema del system prompt
  generado_at       timestamptz not null default now(),
  vigente_hasta     timestamptz              -- opcional: para lógica de "regenerar si venció"
);

comment on table public.menus is 'Menús generados por IA vía n8n. Solo el service_role escribe acá.';

create index idx_menus_user_id on public.menus(user_id);
create index idx_menus_user_generado on public.menus(user_id, generado_at desc);

-- =========================================================
-- 4. GENERATION_LOGS
-- Trazabilidad de cada llamada al LLM: prompt, modelo, latencia, status.
-- =========================================================
create table public.generation_logs (
  id            uuid primary key default gen_random_uuid(),
  menu_id       uuid references public.menus(id) on delete set null,
  user_id       uuid references public.profiles(user_id) on delete set null,
  prompt_usado  text not null,
  modelo        text not null,               -- ej: "claude-sonnet-4-6"
  latencia_ms   integer,
  status        text not null check (status in ('success', 'error', 'timeout', 'invalid_json')),
  error_detalle text,
  created_at    timestamptz not null default now()
);

comment on table public.generation_logs is 'Auditoría técnica de generaciones IA. Nunca expuesta al cliente final, solo para debugging interno del equipo AIONEX.';

create index idx_generation_logs_menu_id on public.generation_logs(menu_id);
create index idx_generation_logs_status on public.generation_logs(status);

-- =========================================================
-- 5. Trigger para updated_at en profiles
-- =========================================================
create or replace function public.set_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row
  execute function public.set_updated_at();

-- =========================================================
-- 6. ROW LEVEL SECURITY
-- Regla general del proyecto:
--   - Lectura (SELECT): el usuario autenticado solo ve SUS propios datos.
--   - Escritura (INSERT/UPDATE/DELETE): NO se define ninguna policy para
--     'authenticated'. Con RLS activado, la ausencia de policy = acceso
--     denegado por default. Solo 'service_role' (usado por n8n con la
--     service_role key) puede escribir, porque ese rol IGNORA RLS
--     completamente por diseño de Supabase.
-- =========================================================

alter table public.profiles         enable row level security;
alter table public.nfc_tags         enable row level security;
alter table public.menus            enable row level security;
alter table public.generation_logs  enable row level security;

-- --- profiles: SELECT propio únicamente ---
create policy "profiles_select_own"
  on public.profiles
  for select
  to authenticated
  using (auth.uid() = user_id);

-- --- nfc_tags: SELECT propio únicamente ---
-- (el usuario puede ver qué tags tiene vinculados, ej. en su dashboard)
create policy "nfc_tags_select_own"
  on public.nfc_tags
  for select
  to authenticated
  using (auth.uid() = user_id);

-- --- menus: SELECT propio únicamente ---
create policy "menus_select_own"
  on public.menus
  for select
  to authenticated
  using (auth.uid() = user_id);

-- --- generation_logs: SIN policy para 'authenticated' ---
-- Esta tabla es 100% interna (debugging del equipo AIONEX vía dashboard
-- de Supabase o service_role). Ningún usuario final debe verla, por eso
-- no se crea ninguna policy de SELECT para 'authenticated': queda
-- completamente bloqueada para ese rol.

-- =========================================================
-- 7. Notas de implementación para n8n
-- =========================================================
-- En n8n, la credencial de Supabase debe usar la SERVICE_ROLE KEY
-- (no la anon key) para poder:
--   - Leer profiles/nfc_tags sin restricción de auth.uid()
--   - Insertar en menus y generation_logs
-- La service_role key NUNCA debe exponerse en el frontend/PWA.
-- El frontend (Next.js) usa siempre la ANON KEY + sesión de auth.uid().
