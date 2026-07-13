'use client'

import { useEffect, useState } from 'react'
import { useParams } from 'next/navigation'
import { createClient } from '@/lib/supabase/client'

type Status = 'checking' | 'needs_email' | 'sent_link' | 'claiming' | 'ready' | 'error'

export default function TagPage() {
  const { tagId } = useParams<{ tagId: string }>()
  const supabase = createClient()

  const [status, setStatus] = useState<Status>('checking')
  const [email, setEmail] = useState('')
  const [errorMsg, setErrorMsg] = useState('')

  useEffect(() => {
    checkSessionAndClaim()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  async function checkSessionAndClaim() {
    const { data: { session } } = await supabase.auth.getSession()

    if (!session) {
      // Sin sesión en este dispositivo -> pedimos email para magic link
      setStatus('needs_email')
      return
    }

    // Hay sesión -> intentamos reclamar el tag (idempotente si ya es suyo)
    setStatus('claiming')
    const res = await fetch('/api/claim-tag', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ tagId }),
    })

    if (!res.ok) {
      const body = await res.json()
      setErrorMsg(body.error ?? 'Error desconocido')
      setStatus('error')
      return
    }

    // A partir de acá: fetch del menú vigente en Supabase (o trigger de
    // generación si no existe todavía) — se conecta con el workflow n8n
    // descrito en la arquitectura general.
    setStatus('ready')
  }

  async function handleSendMagicLink(e: React.FormEvent) {
    e.preventDefault()
    setStatus('claiming')

    const { error } = await supabase.auth.signInWithOtp({
      email,
      options: {
        // 'next' le dice al callback adónde volver después del login
        emailRedirectTo: `${window.location.origin}/auth/callback?next=/t/${tagId}`,
      },
    })

    if (error) {
      setErrorMsg(error.message)
      setStatus('error')
      return
    }

    setStatus('sent_link')
  }

  if (status === 'checking' || status === 'claiming') {
    return <LoadingScreen />
  }

  if (status === 'needs_email') {
    return (
      <div className="flex min-h-dvh flex-col items-center justify-center p-6">
        <h1 className="mb-2 text-xl font-semibold">Activá tu NutriTap</h1>
        <p className="mb-6 text-sm text-muted-foreground">
          Ingresá tu email para vincular este tag a tu cuenta.
        </p>
        <form onSubmit={handleSendMagicLink} className="flex w-full max-w-sm flex-col gap-3">
          <input
            type="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="tu@email.com"
            className="rounded-lg border px-4 py-3"
          />
          <button type="submit" className="rounded-lg bg-black px-4 py-3 text-white">
            Enviar link de acceso
          </button>
        </form>
      </div>
    )
  }

  if (status === 'sent_link') {
    return (
      <div className="flex min-h-dvh flex-col items-center justify-center p-6 text-center">
        <h1 className="mb-2 text-xl font-semibold">Revisá tu email</h1>
        <p className="text-sm text-muted-foreground">
          Te mandamos un link a {email}. Abrilo desde este mismo dispositivo.
        </p>
      </div>
    )
  }

  if (status === 'error') {
    return (
      <div className="flex min-h-dvh flex-col items-center justify-center p-6 text-center">
        <h1 className="mb-2 text-xl font-semibold text-red-600">Algo falló</h1>
        <p className="text-sm text-muted-foreground">{errorMsg}</p>
      </div>
    )
  }

  // status === 'ready' -> acá va el componente del menú (siguiente paso del roadmap)
  return <div className="p-6">Menú listo — placeholder, se conecta en el próximo paso.</div>
}

function LoadingScreen() {
  return (
    <div className="flex min-h-dvh items-center justify-center">
      <p className="animate-pulse text-sm text-muted-foreground">Cargando tu plan...</p>
    </div>
  )
}

