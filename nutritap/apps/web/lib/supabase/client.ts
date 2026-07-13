import { createBrowserClient } from '@supabase/ssr'

// Cliente para Client Components. Usa la ANON KEY.
// Cada request respeta RLS según el auth.uid() de la sesión activa.
export function createClient() {
  return createBrowserClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
  )
}

