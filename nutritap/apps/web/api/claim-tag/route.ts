import { NextResponse } from 'next/server'
import { createClient } from '@/lib/supabase/server'
import { createAdminClient } from '@/lib/supabase/admin'

// Reclama un tag NFC para el usuario actualmente logueado.
// Reglas:
//   - Requiere sesión activa (se llama DESPUÉS del magic link).
//   - Si el tag no existe -> 404.
//   - Si el tag ya fue reclamado por OTRO usuario -> 409 (conflicto).
//   - Si el tag ya es del mismo usuario -> 200 (idempotente, no falla).
//   - Si el tag está sin reclamar -> lo vincula y responde 200.
export async function POST(request: Request) {
  const { tagId } = await request.json()

  if (!tagId) {
    return NextResponse.json({ error: 'tagId requerido' }, { status: 400 })
  }

  // Cliente con sesión: para saber QUIÉN está pidiendo el claim
  const supabase = await createClient()
  const { data: { user } } = await supabase.auth.getUser()

  if (!user) {
    return NextResponse.json({ error: 'No autenticado' }, { status: 401 })
  }

  // Cliente admin: para leer/escribir nfc_tags sin las restricciones de RLS
  const admin = createAdminClient()

  const { data: tag, error: fetchError } = await admin
    .from('nfc_tags')
    .select('tag_id, user_id, activo')
    .eq('tag_id', tagId)
    .single()

  if (fetchError || !tag) {
    return NextResponse.json({ error: 'Tag no encontrado' }, { status: 404 })
  }

  if (!tag.activo) {
    return NextResponse.json({ error: 'Tag desactivado' }, { status: 403 })
  }

  if (tag.user_id && tag.user_id !== user.id) {
    return NextResponse.json(
      { error: 'Este tag ya pertenece a otro usuario' },
      { status: 409 }
    )
  }

  if (tag.user_id === user.id) {
    // Ya reclamado por este mismo usuario, no hay nada que hacer
    return NextResponse.json({ ok: true, alreadyClaimed: true })
  }

  const { error: updateError } = await admin
    .from('nfc_tags')
    .update({ user_id: user.id, claimed_at: new Date().toISOString() })
    .eq('tag_id', tagId)

  if (updateError) {
    return NextResponse.json({ error: 'Error al reclamar el tag' }, { status: 500 })
  }

  return NextResponse.json({ ok: true, alreadyClaimed: false })
}
