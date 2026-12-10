import { messages, type LocaleCode } from '~/utils/i18n'

export interface UserProfile {
  id: string
  email: string
  phone?: string
  previous_phone?: string | null
  phone_note?: string | null
  phone_history?: Array<{
    old_phone?: string
    new_phone?: string
    note?: string
    changed_by?: string
    changed_at?: string
  }>
  full_name: string
  avatar_url?: string | null
  role: string
  preferred_lang: LocaleCode
  company_id?: string
  company_name?: string
  customer_tier?: string
}

export interface S3UploadedAsset {
  id?: string
  s3_bucket?: string
  s3_key?: string
  url: string
  presigned_s3_url?: string
  name: string
  content_type?: string
  size_bytes?: number
  is_image?: boolean
  category?: string
}

export interface SessionPayload {
  access_token: string
  refresh_token?: string | null
  access_expires_in?: number
  user: UserProfile
}

export const WEB_ADMIN_ROLES = ['SUPER_ADMIN', 'DISPATCHER', 'COMPANY_ADMIN'] as const

export const isWebAdminRole = (role?: string | null): boolean =>
  WEB_ADMIN_ROLES.includes(String(role || '').trim().toUpperCase() as any)

// Single-flight lock on client so concurrent 401 calls share a single /auth/refresh rotation
let inflightRefreshPromise: Promise<'OK' | 'AUTH_INVALID' | 'NETWORK_ERR'> | null = null
let proactiveRefreshTimer: ReturnType<typeof setTimeout> | null = null
let storageSyncBound = false

export const useAppState = () => {
  const config = useRuntimeConfig()
  const user = useState<UserProfile | null>('vndz_user', () => null)
  const accessToken = useState<string | null>('vndz_token', () => null)
  const refreshToken = useState<string | null>('vndz_refresh_token', () => null)
  const accessExpiresAt = useState<number | null>('vndz_token_exp', () => null)
  const locale = useState<LocaleCode>('vndz_locale', () => 'vi')
  const wsConnected = useState<boolean>('vndz_ws_connected', () => false)
  const lastEvent = useState<any>('vndz_last_ws_event', () => null)
  const notifications = useState<any[]>('vndz_notifications', () => [])
  const unreadNotificationsCount = useState<number>('vndz_unread_notifications', () => 0)
  const notificationsTotal = useState<number>('vndz_notif_total', () => 0)
  const notificationCategoryCounts = useState<Array<{ category: string; total: number; unread: number }>>(
    'vndz_notif_cat_counts',
    () => []
  )

  const t = (key: string, params?: Record<string, string | number>): string => {
    let raw = messages[locale.value]?.[key] || messages.vi[key] || key
    if (params) {
      for (const [k, v] of Object.entries(params)) {
        raw = raw.replaceAll(`{${k}}`, String(v))
      }
    }
    return raw
  }

  // Translates dynamic backend enum codes (e.g. 'ON_TRIP', 'SHARED_POOL', 'ADMIN') across VI / EN / JA
  const te = (code?: string | null): string => {
    if (!code) return ''
    const key = `enum_${code}`
    return messages[locale.value]?.[key] || messages.vi[key] || code
  }

  const scheduleProactiveRefresh = () => {
    if (!import.meta.client) return
    if (proactiveRefreshTimer) {
      clearTimeout(proactiveRefreshTimer)
      proactiveRefreshTimer = null
    }
    if (!accessExpiresAt.value || !refreshToken.value) return
    // Refresh 90 seconds before JWT expiration (minimum 15s delay)
    const msUntilRefresh = Math.max(15_000, accessExpiresAt.value - Date.now() - 90_000)
    proactiveRefreshTimer = setTimeout(() => {
      refreshSession()
    }, msUntilRefresh)
  }

  const initFromStorage = () => {
    if (!import.meta.client) return
    const savedTok = localStorage.getItem('vndz_access_token')
    const savedRef = localStorage.getItem('vndz_refresh_token')
    const savedExp = localStorage.getItem('vndz_access_expires_at')
    const savedUser = localStorage.getItem('vndz_user')
    const savedLang = localStorage.getItem('vndz_locale') as LocaleCode | null

    if (savedTok) accessToken.value = savedTok
    if (savedRef) refreshToken.value = savedRef
    if (savedExp) accessExpiresAt.value = Number(savedExp) || null
    if (savedUser) {
      try {
        user.value = JSON.parse(savedUser)
      } catch {}
    }
    if (savedLang && ['vi', 'en', 'ja'].includes(savedLang)) {
      locale.value = savedLang
    }

    // Purge any stale non-Web-Admin (DRIVER / PASSENGER) browser session
    if (user.value && !isWebAdminRole(user.value.role)) {
      clearSession()
      return
    }

    if (!storageSyncBound) {
      storageSyncBound = true
      window.addEventListener('storage', (e) => {
        if (e.key === 'vndz_access_token') {
          accessToken.value = e.newValue
          if (e.newValue) connectRealtime()
        } else if (e.key === 'vndz_refresh_token') {
          refreshToken.value = e.newValue
        } else if (e.key === 'vndz_access_expires_at') {
          accessExpiresAt.value = e.newValue ? Number(e.newValue) : null
        }
      })
    }
    scheduleProactiveRefresh()
  }

  const setLocale = (lang: LocaleCode) => {
    locale.value = lang
    if (import.meta.client) {
      localStorage.setItem('vndz_locale', lang)
    }
  }

  const setSession = (
    tokenOrPayload: string | SessionPayload,
    legacyProfile?: UserProfile,
    legacyRefresh?: string | null
  ) => {
    const payload: SessionPayload =
      typeof tokenOrPayload === 'string'
        ? {
            access_token: tokenOrPayload,
            refresh_token: legacyRefresh,
            access_expires_in: 7200,
            user: legacyProfile!
          }
        : tokenOrPayload

    if (!isWebAdminRole(payload.user?.role)) {
      clearSession()
      const msg =
        locale.value === 'ja'
          ? 'このアカウント（運転手／顧客）はモバイルアプリ専用のため、Web管理コンソールにはログインできません。'
          : locale.value === 'en'
          ? 'This account (Driver / Customer) is restricted to the VnDriveZ Mobile App and cannot access the Web Admin Console.'
          : 'Tài khoản Lái xe / Khách hàng chỉ có quyền đăng nhập trên ứng dụng di động VnDriveZ, không có quyền truy cập Web Quản lý.'
      throw new Error(msg)
    }

    accessToken.value = payload.access_token
    if (payload.refresh_token !== undefined) {
      refreshToken.value = payload.refresh_token || null
    }
    const expiresSec = payload.access_expires_in || 7200
    accessExpiresAt.value = Date.now() + expiresSec * 1000
    user.value = payload.user

    if (payload.user?.preferred_lang && ['vi', 'en', 'ja'].includes(payload.user.preferred_lang)) {
      locale.value = payload.user.preferred_lang as LocaleCode
    }

    if (import.meta.client) {
      localStorage.setItem('vndz_access_token', payload.access_token)
      if (refreshToken.value) {
        localStorage.setItem('vndz_refresh_token', refreshToken.value)
      }
      localStorage.setItem('vndz_access_expires_at', String(accessExpiresAt.value))
      localStorage.setItem('vndz_user', JSON.stringify(payload.user))
      localStorage.setItem('vndz_locale', locale.value)
    }
    scheduleProactiveRefresh()
  }

  const clearSession = () => {
    accessToken.value = null
    refreshToken.value = null
    accessExpiresAt.value = null
    user.value = null
    notifications.value = []
    unreadNotificationsCount.value = 0
    notificationsTotal.value = 0
    notificationCategoryCounts.value = []
    if (proactiveRefreshTimer) {
      clearTimeout(proactiveRefreshTimer)
      proactiveRefreshTimer = null
    }
    if (import.meta.client) {
      localStorage.removeItem('vndz_access_token')
      localStorage.removeItem('vndz_refresh_token')
      localStorage.removeItem('vndz_access_expires_at')
      localStorage.removeItem('vndz_user')
      const w = window as any
      if (w.__vndz_ws) {
        try {
          w.__vndz_ws.close()
        } catch {}
        w.__vndz_ws = null
      }
    }
  }

  const refreshSessionWithOutcome = async (): Promise<'OK' | 'AUTH_INVALID' | 'NETWORK_ERR'> => {
    if (inflightRefreshPromise) return inflightRefreshPromise

    inflightRefreshPromise = (async () => {
      if (import.meta.client && !refreshToken.value) {
        refreshToken.value = localStorage.getItem('vndz_refresh_token')
      }
      if (!refreshToken.value) return 'AUTH_INVALID'

      try {
        const res = await fetch(`${config.public.apiBase}/auth/refresh`, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'Accept-Language': locale.value
          },
          body: JSON.stringify({
            refresh_token: refreshToken.value,
            device_info: 'Nuxt3-Web-AutoRefresh',
            client_portal: 'WEB_ADMIN'
          })
        })
        const json = await res.json().catch(() => ({}))
        if (res.status === 401 || res.status === 403) {
          clearSession()
          return 'AUTH_INVALID'
        }
        if (!res.ok || !json?.success || !json?.data?.access_token) {
          return 'NETWORK_ERR'
        }
        setSession(json.data as SessionPayload)
        // Reconnect WS cleanly with fresh access token
        if (import.meta.client) {
          const w = window as any
          if (w.__vndz_ws) {
            try {
              w.__vndz_ws.close()
            } catch {}
            w.__vndz_ws = null
          }
          connectRealtime()
        }
        return 'OK'
      } catch {
        return 'NETWORK_ERR'
      } finally {
        inflightRefreshPromise = null
      }
    })()

    return inflightRefreshPromise
  }

  const refreshSession = async (): Promise<boolean> => {
    return (await refreshSessionWithOutcome()) === 'OK'
  }

  const logoutSession = async () => {
    const rt = refreshToken.value || (import.meta.client ? localStorage.getItem('vndz_refresh_token') : null)
    if (rt) {
      try {
        await fetch(`${config.public.apiBase}/auth/logout`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ refresh_token: rt })
        })
      } catch {}
    }
    clearSession()
  }

  const apiFetch = async <T = any>(path: string, options: RequestInit = {}, isRetry = false): Promise<T> => {
    if (import.meta.client && !accessToken.value && localStorage.getItem('vndz_access_token')) {
      initFromStorage()
    }

    const isAuthPublic =
      path.startsWith('/auth/login') ||
      path.startsWith('/auth/register') ||
      path.startsWith('/auth/refresh') ||
      path.startsWith('/auth/logout') ||
      path.startsWith('/auth/forgot-password') ||
      path.startsWith('/auth/reset-password') ||
      path.startsWith('/auth/biometric/')

    // Proactive refresh if access token is < 45s from expiring
    if (
      !isAuthPublic &&
      !isRetry &&
      accessExpiresAt.value &&
      Date.now() > accessExpiresAt.value - 45_000 &&
      refreshToken.value
    ) {
      await refreshSessionWithOutcome()
    }

    const sentToken = accessToken.value
    const isFormData = typeof FormData !== 'undefined' && options.body instanceof FormData
    const headers: Record<string, string> = {
      ...(isFormData ? {} : { 'Content-Type': 'application/json' }),
      'Accept-Language': locale.value,
      ...((options.headers as Record<string, string>) || {})
    }
    if (sentToken) {
      headers.Authorization = `Bearer ${sentToken}`
    }

    const res = await fetch(`${config.public.apiBase}${path}`, {
      ...options,
      headers
    })

    // Automatic 401 Silent Refresh + Transparent Request Retry while user is actively working!
    if (res.status === 401 && !isAuthPublic && !isRetry) {
      // Check if another tab or parallel request ALREADY rotated the token in localStorage
      if (import.meta.client) {
        const latestStoredTok = localStorage.getItem('vndz_access_token')
        if (latestStoredTok && latestStoredTok !== sentToken) {
          accessToken.value = latestStoredTok
          return apiFetch<T>(path, options, true)
        }
      }

      const outcome = await refreshSessionWithOutcome()
      if (outcome === 'OK' && accessToken.value) {
        return apiFetch<T>(path, options, true)
      }
      if (outcome === 'AUTH_INVALID') {
        clearSession()
        if (import.meta.client) {
          navigateTo('/auth/login')
        }
      }
    }

    const json = await res.json().catch(() => ({}))
    if (!res.ok || json.success === false) {
      const msg = json?.i18n?.[locale.value] || json?.message || `HTTP ${res.status}`
      throw new Error(msg)
    }
    return json
  }

  const fetchNotifications = async () => {
    if (!accessToken.value) return
    try {
      const res = await apiFetch<any>('/notifications?limit=40')
      notifications.value = Array.isArray(res?.data) ? res.data : []
      unreadNotificationsCount.value = Number(res?.unread_count || 0)
      notificationsTotal.value = Number(res?.all_total ?? res?.total ?? notifications.value.length)
      notificationCategoryCounts.value = Array.isArray(res?.category_counts) ? res.category_counts : []
    } catch {}
  }

  const markNotificationRead = async (id: string) => {
    try {
      const target = notifications.value.find(n => n.id === id)
      if (target && !target.is_read) {
        target.is_read = true
        unreadNotificationsCount.value = Math.max(0, unreadNotificationsCount.value - 1)
        const catEntry = notificationCategoryCounts.value.find(c => c.category === target.category)
        if (catEntry && catEntry.unread > 0) catEntry.unread -= 1
      }
      const res = await apiFetch<any>(`/notifications/${id}/read`, { method: 'POST' })
      if (typeof res?.unread_count === 'number') {
        unreadNotificationsCount.value = res.unread_count
      }
    } catch {}
  }

  const markAllNotificationsRead = async () => {
    try {
      notifications.value = notifications.value.map(n => ({ ...n, is_read: true }))
      unreadNotificationsCount.value = 0
      notificationCategoryCounts.value = notificationCategoryCounts.value.map(c => ({ ...c, unread: 0 }))
      await apiFetch('/notifications/read-all', { method: 'POST' })
    } catch {}
  }

  const connectRealtime = () => {
    if (!import.meta.client || !accessToken.value) return
    const w = window as any
    if (w.__vndz_ws && w.__vndz_ws.readyState <= 1) return

    const ws = new WebSocket(`${config.public.wsUrl}?token=${encodeURIComponent(accessToken.value)}`)
    w.__vndz_ws = ws

    ws.onopen = () => {
      wsConnected.value = true
      fetchNotifications()
    }
    ws.onmessage = (e) => {
      try {
        const parsed = JSON.parse(e.data)
        lastEvent.value = parsed
        if (parsed?.event === 'NOTIFICATION_CREATED' && parsed?.payload) {
          const p = parsed.payload
          const myId = user.value?.id
          const recipients: string[] = Array.isArray(p.recipient_user_ids) ? p.recipient_user_ids : []
          if (myId && recipients.includes(myId)) {
            const resolvedId = p.id_by_user?.[myId] || p.id
            const item = {
              id: resolvedId,
              category: p.category || 'DISPATCH',
              severity: p.severity || 'INFO',
              title_vi: p.title_vi || '',
              title_en: p.title_en || '',
              title_ja: p.title_ja || '',
              body_vi: p.body_vi || '',
              body_en: p.body_en || '',
              body_ja: p.body_ja || '',
              entity_type: p.entity_type,
              entity_id: p.entity_id,
              action_url: p.action_url,
              meta_json: p.meta_json || {},
              is_read: false,
              created_at: p.created_at || new Date().toISOString()
            }
            if (!notifications.value.some(n => n.id === resolvedId)) {
              notifications.value = [item, ...notifications.value].slice(0, 60)
              unreadNotificationsCount.value += 1
              notificationsTotal.value += 1
              const existingCat = notificationCategoryCounts.value.find(c => c.category === item.category)
              if (existingCat) {
                existingCat.total += 1
                existingCat.unread += 1
              } else {
                notificationCategoryCounts.value = [
                  { category: item.category, total: 1, unread: 1 },
                  ...notificationCategoryCounts.value
                ]
              }
            }
            const loc = locale.value
            const titleText = (loc === 'ja' ? item.title_ja : loc === 'en' ? item.title_en : item.title_vi) || item.title_vi
            const bodyText = (loc === 'ja' ? item.body_ja : loc === 'en' ? item.body_en : item.body_vi) || item.body_vi
            const toast = useToast()
            if (item.severity === 'CRITICAL') toast.error(titleText, bodyText)
            else if (item.severity === 'SUCCESS') toast.success(titleText, bodyText)
            else toast.info(titleText, bodyText)
          }
        }
      } catch {}
    }
    ws.onclose = () => {
      wsConnected.value = false
      setTimeout(() => {
        if (accessToken.value) connectRealtime()
      }, 3000)
    }
  }

  const resolveMediaUrl = (rawUrl?: string | null, download = false): string => {
    if (!rawUrl) return ''
    const trimmed = rawUrl.trim()
    if (!trimmed) return ''
    let full = ''
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      full = trimmed
    } else if (trimmed.startsWith('/api/v1/')) {
      const origin = String(config.public.apiBase).replace(/\/api\/v1\/?$/, '')
      full = `${origin}${trimmed}`
    } else if (trimmed.startsWith('/')) {
      full = `${config.public.apiBase}${trimmed}`
    } else {
      // Legacy placeholder seed string without path (e.g. 'vetc_receipt_001.jpg')
      return ''
    }
    if (download) {
      return full.includes('?') ? `${full}&download=true` : `${full}?download=true`
    }
    return full
  }

  const uploadToS3 = async (
    file: File,
    opts?: { category?: string; entityType?: string; entityId?: string }
  ): Promise<S3UploadedAsset> => {
    const fd = new FormData()
    fd.append('file', file)
    if (opts?.category) fd.append('category', opts.category)
    if (opts?.entityType) fd.append('entity_type', opts.entityType)
    if (opts?.entityId) fd.append('entity_id', opts.entityId)
    const res = await apiFetch<{ success: boolean; data: S3UploadedAsset }>('/storage/upload', {
      method: 'POST',
      body: fd
    })
    return res.data
  }

  const syncUserProfile = (updated: UserProfile) => {
    user.value = updated
    if (updated?.preferred_lang && ['vi', 'en', 'ja'].includes(updated.preferred_lang)) {
      locale.value = updated.preferred_lang as LocaleCode
    }
    if (import.meta.client) {
      localStorage.setItem('vndz_user', JSON.stringify(updated))
    }
  }

  return {
    user,
    accessToken,
    refreshToken,
    accessExpiresAt,
    locale,
    wsConnected,
    lastEvent,
    notifications,
    unreadNotificationsCount,
    notificationsTotal,
    notificationCategoryCounts,
    fetchNotifications,
    markNotificationRead,
    markAllNotificationsRead,
    initFromStorage,
    setLocale,
    t,
    te,
    setSession,
    syncUserProfile,
    clearSession,
    refreshSession,
    logoutSession,
    apiFetch,
    resolveMediaUrl,
    uploadToS3,
    connectRealtime,
    isWebAdminRole
  }
}
