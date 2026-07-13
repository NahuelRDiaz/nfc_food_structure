import { NextResponse } from 'next/server'
import { createClient } from '@/lib/supabase/server'

// Supabase redirige acá con un ?code=... después de que el usuario
// clickea el magic link en su email. Intercambiamos ese code por
// una sesión activa (cookies), y volvemos a la ruta del tag original.
export async function GET(request: Request) {
  const { searchParams, origin } = new URL(request.url)
  const code = searchParams.get('code')
  // 'next' viaja como query param desde el signInWithOtp original
  // (ver app/t/[tagId]/page.tsx) — apunta de vuelta a /t/{tagId}
  const next = searchParams.get('next') ?? '/'

  if (code) {
    const supabase = await createClient()
    const { error } = await supabase.auth.exchangeCodeForSession(code)
    if (!error) {
      return NextResponse.redirect(`${origin}${next}`)
    }
  }

  // Si algo falló, mandamos a una pantalla de error genérica
  return NextResponse.redirect(`${origin}/auth/error`)
}
