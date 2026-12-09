import fs from 'node:fs'
import path from 'node:path'

// Load ../.env.local (written by `neon deploy`) and ../.env without overriding existing process.env keys
function loadParentEnvFiles() {
  for (const rel of ['../.env.local', '.env.local', '../.env', '.env']) {
    const full = path.resolve(process.cwd(), rel)
    if (!fs.existsSync(full)) continue
    const lines = fs.readFileSync(full, 'utf8').split(/\r?\n/)
    for (const raw of lines) {
      const line = raw.trim()
      if (!line || line.startsWith('#')) continue
      const eq = line.indexOf('=')
      if (eq <= 0) continue
      const key = line.slice(0, eq).trim()
      let val = line.slice(eq + 1).trim()
      if (
        (val.startsWith('"') && val.endsWith('"')) ||
        (val.startsWith("'") && val.endsWith("'"))
      ) {
        val = val.slice(1, -1)
      }
      if (!(key in process.env)) {
        process.env[key] = val
      }
    }
  }
}

loadParentEnvFiles()

export default defineNuxtConfig({
  compatibilityDate: '2025-01-01',
  ssr: false,
  devtools: { enabled: false },
  routeRules: {
    '/_nuxt/**': {
      headers: { 'Cache-Control': 'public, max-age=31536000, immutable' }
    },
    '/**': {
      headers: {
        'Cache-Control': 'no-store, no-cache, must-revalidate, proxy-revalidate',
        Pragma: 'no-cache',
        Expires: '0'
      }
    }
  },
  modules: ['@nuxtjs/tailwindcss'],
  css: ['~/assets/css/main.css'],
  app: {
    head: {
      title: 'VnDriveZ Admin — Trung tâm Điều phối & Quản trị Đội xe',
      meta: [
        { name: 'viewport', content: 'width=device-width, initial-scale=1' },
        { name: 'theme-color', content: '#1E1B4B' },
        { name: 'application-name', content: 'VnDriveZ Admin' },
        { name: 'description', content: 'VnDriveZ Admin — Enterprise Corporate & Rental Fleet Dispatch Platform (VI / EN / JA)' }
      ],
      link: [
        { rel: 'icon', type: 'image/svg+xml', href: '/favicon.svg' },
        { rel: 'alternate icon', type: 'image/x-icon', href: '/favicon.ico' },
        { rel: 'apple-touch-icon', sizes: '180x180', href: '/apple-touch-icon.png' },
        { rel: 'preconnect', href: 'https://fonts.googleapis.com' },
        { rel: 'preconnect', href: 'https://fonts.gstatic.com', crossorigin: '' },
        {
          rel: 'stylesheet',
          href: 'https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:wght@400;500;600;700&family=Noto+Sans+JP:wght@400;500;700&display=swap'
        },
        {
          rel: 'stylesheet',
          href: 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.css'
        }
      ]
    }
  },
  runtimeConfig: {
    public: {
      apiBase: process.env.NUXT_PUBLIC_API_BASE || 'https://vndrivez-api.onrender.com/api/v1',
      wsUrl: process.env.NUXT_PUBLIC_WS_URL || 'wss://vndrivez-api.onrender.com/ws',
      neonAuthUrl:
        process.env.NUXT_PUBLIC_NEON_AUTH_URL ||
        process.env.VITE_NEON_AUTH_URL ||
        process.env.NEON_AUTH_BASE_URL ||
        '',
      neonBranch: process.env.NEON_BRANCH || ''
    }
  }
})
