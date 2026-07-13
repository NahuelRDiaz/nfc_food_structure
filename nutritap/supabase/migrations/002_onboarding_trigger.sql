-- =========================================================
-- NutriTap — Trigger de onboarding automático
-- Crea una fila en public.profiles apenas se registra un
-- usuario en auth.users (con valores placeholder a completar
-- en la pantalla de onboarding de la PWA).
-- =========================================================

create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (user_id, nombre, objetivo)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nombre', 'Usuario'),
    'mantenimiento'  -- default seguro hasta que complete el onboarding real
  );
  return new;
end;
$$ language plpgsql security definer set search_path = public;

-- Nota: security definer es necesario porque este trigger corre
-- en el schema auth, con permisos que el rol authenticated no tiene
-- sobre public.profiles directamente.

create trigger trg_on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- =========================================================
-- Policy adicional: permitir que el usuario actualice SU PROPIO
-- perfil durante el onboarding (nombre, objetivo, restricciones,
-- biometría). Esto es la única escritura de cliente que sí
-- habilitamos — todo lo demás (menus, generation_logs, nfc_tags)
-- sigue exclusivo de service_role.
-- =========================================================

create policy "profiles_update_own"
  on public.profiles
  for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
