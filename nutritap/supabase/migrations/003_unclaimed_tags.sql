-- =========================================================
-- NutriTap — Soporte para tags "sin reclamar"
-- Un tag se graba físicamente ANTES de saber quién lo va a usar.
-- user_id queda NULL hasta el primer tap + magic link exitoso.
-- =========================================================

alter table public.nfc_tags
  alter column user_id drop not null;

alter table public.nfc_tags
  add column claimed_at timestamptz;

-- Un tag ya reclamado no puede volver a reclamarse por otro usuario
-- (la lógica de "quién puede reclamar" vive en el server, no en RLS,
-- porque el claim lo hace un API route con service_role — ver código).

comment on column public.nfc_tags.user_id is 'NULL = tag sin reclamar (recién grabado, esperando primer tap). Se completa en el claim.';
comment on column public.nfc_tags.claimed_at is 'Timestamp del primer tap exitoso que vinculó el tag a un usuario.';
