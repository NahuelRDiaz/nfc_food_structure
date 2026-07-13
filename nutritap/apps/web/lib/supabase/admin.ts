import { createClient as createSupabaseClient } from '@supabase/supabase-js'

// ⚠️ SOLO usar dentro de Route Handlers (app/api/**) o Server Actions.
// NUNCA importar este archivo desde un Client Component ('use client').
// SUPABASE_SERVICE_ROLE_KEY (sin prefijo NEXT_PUBLIC_) no se expone al bundle del cliente.
export function createAdminClient() {
  return createSupabaseClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    {
      auth: {
        autoRefreshToken: false,
        persistSession: false,
      },
    }
  )
}
