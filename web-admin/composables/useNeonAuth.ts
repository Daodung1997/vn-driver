import { createAuthClient, type VanillaBetterAuthClient } from '@neon/auth'

let cachedClient: VanillaBetterAuthClient | null = null
let cachedUrl = ''

export const useNeonAuth = () => {
  const config = useRuntimeConfig()
  const { apiFetch, setSession } = useAppState()

  const neonAuthUrl = computed(() => String(config.public.neonAuthUrl || '').trim())
  const isNeonAuthConfigured = computed(() => neonAuthUrl.value.startsWith('http'))

  const getClient = (): VanillaBetterAuthClient | null => {
    if (!import.meta.client || !isNeonAuthConfigured.value) return null
    if (!cachedClient || cachedUrl !== neonAuthUrl.value) {
      cachedUrl = neonAuthUrl.value
      cachedClient = createAuthClient(cachedUrl)
    }
    return cachedClient
  }

  const exchangeCurrentNeonSession = async (fallbackBearer?: string | null) => {
    const client = getClient()
    if (!client) throw new Error('Neon Auth client is not configured')

    let neonJwt: string | null = null
    try {
      const tokRes = await (client as any).token()
      neonJwt = tokRes?.data?.token || null
    } catch {
      // fallback to session token if JWT endpoint unavailable
    }

    if (!neonJwt) {
      const sessRes = await client.getSession()
      neonJwt =
        (sessRes as any)?.data?.session?.token ||
        fallbackBearer ||
        null
    }

    if (!neonJwt) {
      throw new Error('Could not obtain Neon Auth JWT token')
    }

    const res = await apiFetch('/auth/neon/exchange', {
      method: 'POST',
      body: JSON.stringify({
        neon_jwt: neonJwt,
        device_info: 'Nuxt3-Neon-Managed-Better-Auth',
        client_portal: 'WEB_ADMIN'
      })
    })
    setSession(res.data)
    return res.data
  }

  const signInWithNeonEmail = async (email: string, password: string) => {
    const client = getClient()
    if (!client) throw new Error('Neon Auth is not configured')
    const { data, error } = await client.signIn.email({ email, password })
    if (error) {
      throw new Error(error.message || 'Neon Auth sign-in failed')
    }
    return exchangeCurrentNeonSession((data as any)?.token)
  }

  const signUpWithNeonEmail = async (name: string, email: string, password: string) => {
    const client = getClient()
    if (!client) throw new Error('Neon Auth is not configured')
    const { data, error } = await client.signUp.email({ name, email, password })
    if (error) {
      throw new Error(error.message || 'Neon Auth sign-up failed')
    }
    return exchangeCurrentNeonSession((data as any)?.token)
  }

  const signInWithNeonGoogle = async () => {
    const client = getClient()
    if (!client || !import.meta.client) throw new Error('Neon Auth is not configured')
    const callbackURL = `${window.location.origin}/auth/login?neon_oauth=1`
    const { error } = await client.signIn.social({
      provider: 'google',
      callbackURL
    })
    if (error) {
      throw new Error(error.message || 'Google OAuth redirect failed')
    }
  }

  const tryCompleteNeonOAuthCallback = async () => {
    const client = getClient()
    if (!client) return null
    const { data } = await client.getSession()
    if (!data?.user) return null
    return exchangeCurrentNeonSession((data as any)?.session?.token)
  }

  const signOutNeon = async () => {
    const client = getClient()
    if (!client) return
    try {
      await client.signOut()
    } catch {
      // ignore if user was not signed in via Neon Auth
    }
  }

  return {
    isNeonAuthConfigured,
    signInWithNeonEmail,
    signUpWithNeonEmail,
    signInWithNeonGoogle,
    tryCompleteNeonOAuthCallback,
    signOutNeon
  }
}
