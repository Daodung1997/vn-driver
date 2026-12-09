<template>
  <div class="max-w-md mx-auto bg-white rounded-3xl shadow-xl shadow-blue-950/10 p-8 border border-slate-200/90">
    <div class="mb-5">
      <div class="flex items-center gap-3 mb-3">
        <BrandLogoAdmin size="md" class="w-11 h-11" />
        <div>
          <div class="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full bg-indigo-50 text-indigo-700 border border-indigo-200/70 text-[10.5px] font-extrabold">
            <span>VnDriveZ Admin • {{ t('authPortalBadge') }}</span>
          </div>
          <h2 class="text-xl font-extrabold text-slate-900 tracking-tight mt-0.5">{{ t('loginTitle') }}</h2>
        </div>
      </div>
      <p class="text-xs text-slate-500">{{ t('loginSubtitle') }}</p>
    </div>

    <!-- Auth Mode Switcher when Neon Managed Better Auth is configured -->
    <div
      v-if="isNeonAuthConfigured"
      class="mb-4 p-1 rounded-xl bg-slate-100 border border-slate-200/80 grid grid-cols-3 gap-1 text-xs font-bold"
    >
      <button
        type="button"
        @click="authMode = 'enterprise'"
        :class="[
          'py-1.5 px-2 rounded-lg transition',
          authMode === 'enterprise' ? 'bg-white text-blue-700 shadow-2xs' : 'text-slate-600 hover:text-slate-900'
        ]"
      >
        VnDriveZ
      </button>
      <button
        type="button"
        @click="authMode = 'neon-signin'"
        :class="[
          'py-1.5 px-2 rounded-lg transition',
          authMode === 'neon-signin' ? 'bg-white text-emerald-700 shadow-2xs' : 'text-slate-600 hover:text-slate-900'
        ]"
      >
        Neon Sign In
      </button>
      <button
        type="button"
        @click="authMode = 'neon-signup'"
        :class="[
          'py-1.5 px-2 rounded-lg transition',
          authMode === 'neon-signup' ? 'bg-white text-emerald-700 shadow-2xs' : 'text-slate-600 hover:text-slate-900'
        ]"
      >
        Neon Sign Up
      </button>
    </div>

    <div v-if="errorMsg" class="mb-4 p-3.5 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 text-xs font-semibold">
      ⚠️ {{ errorMsg }}
    </div>

    <!-- 1. Standard VnDriveZ Enterprise RBAC Login -->
    <form v-if="authMode === 'enterprise'" @submit.prevent="submitLogin" class="space-y-4">
      <UiField :label="t('identifier')" required>
        <div class="relative">
          <Mail class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="identifier"
            type="text"
            required
            placeholder="dispatcher@vndrivez.com"
            class="ui-input pl-10 h-11 text-sm"
          />
        </div>
      </UiField>

      <div class="space-y-1.5">
        <div class="flex items-center justify-between gap-2">
          <label class="text-xs font-semibold text-slate-700 flex items-center gap-1.5">
            <span>{{ t('password') }}</span>
            <span class="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded-md bg-rose-50 text-rose-600 border border-rose-200/80 text-[10px] font-bold">
              * {{ t('reqBadge') }}
            </span>
          </label>
          <NuxtLink to="/auth/forgot-password" class="text-xs font-semibold text-blue-600 hover:underline">
            {{ t('forgotPassword') }}
          </NuxtLink>
        </div>
        <div class="relative">
          <Lock class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="password"
            :type="showPw ? 'text' : 'password'"
            required
            class="ui-input pl-10 pr-10 h-11 text-sm"
          />
          <button
            type="button"
            @click="showPw = !showPw"
            class="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-700"
          >
            <EyeOff v-if="showPw" class="w-4 h-4" />
            <Eye v-else class="w-4 h-4" />
          </button>
        </div>
      </div>

      <button
        type="submit"
        :disabled="loading"
        class="w-full h-11 rounded-xl bg-gradient-to-r from-blue-600 to-indigo-600 hover:from-blue-700 hover:to-indigo-700 disabled:opacity-50 text-white font-bold text-sm shadow-lg shadow-blue-600/25 transition"
      >
        {{ loading ? t('signingIn') : t('signIn') }}
      </button>
    </form>

    <!-- 2. Neon Auth (Managed Better Auth) Sign-In / Sign-Up + Google Social OAuth -->
    <form v-else @submit.prevent="submitNeonAuth" class="space-y-4">
      <div class="p-2.5 rounded-xl bg-emerald-50/80 border border-emerald-200/80 text-[11px] font-semibold text-emerald-800 flex items-center justify-between">
        <span>⚡ Neon Managed Better Auth (Lakebase Postgres)</span>
        <span class="px-1.5 py-0.5 rounded bg-emerald-100 text-[10px] font-extrabold">EdDSA JWKS</span>
      </div>

      <UiField v-if="authMode === 'neon-signup'" :label="locale === 'ja' ? '氏名' : locale === 'en' ? 'Full Name' : 'Họ và tên'" required>
        <input
          v-model="neonFullName"
          type="text"
          required
          placeholder="Nguyen Van A"
          class="ui-input h-11 text-sm"
        />
      </UiField>

      <UiField label="Email" required>
        <div class="relative">
          <Mail class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="neonEmail"
            type="email"
            required
            placeholder="you@company.com"
            class="ui-input pl-10 h-11 text-sm"
          />
        </div>
      </UiField>

      <UiField :label="t('password')" required>
        <div class="relative">
          <Lock class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="neonPassword"
            :type="showPw ? 'text' : 'password'"
            required
            minlength="8"
            placeholder="••••••••"
            class="ui-input pl-10 pr-10 h-11 text-sm"
          />
          <button
            type="button"
            @click="showPw = !showPw"
            class="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-700"
          >
            <EyeOff v-if="showPw" class="w-4 h-4" />
            <Eye v-else class="w-4 h-4" />
          </button>
        </div>
      </UiField>

      <button
        type="submit"
        :disabled="loading"
        class="w-full h-11 rounded-xl bg-gradient-to-r from-emerald-600 to-teal-600 hover:from-emerald-700 hover:to-teal-700 disabled:opacity-50 text-white font-bold text-sm shadow-lg shadow-emerald-600/25 transition"
      >
        {{
          loading
            ? t('signingIn')
            : authMode === 'neon-signup'
            ? (locale === 'ja' ? 'Neon Authで新規登録' : locale === 'en' ? 'Create Account with Neon Auth' : 'Đăng ký bằng Neon Auth')
            : (locale === 'ja' ? 'Neon Authでログイン' : locale === 'en' ? 'Sign In with Neon Auth' : 'Đăng nhập bằng Neon Auth')
        }}
      </button>

      <button
        type="button"
        :disabled="loading"
        @click="handleNeonGoogle"
        class="w-full h-10 rounded-xl bg-white hover:bg-slate-50 border border-slate-300 text-slate-800 font-bold text-xs transition flex items-center justify-center gap-2"
      >
        <span>🌐</span>
        <span>{{ locale === 'ja' ? 'Googleで続行 (Neon OAuth)' : locale === 'en' ? 'Continue with Google (Neon OAuth)' : 'Tiếp tục với Google (Neon OAuth)' }}</span>
      </button>
    </form>

    <!-- Quick 1-Click Demo Role Switcher (Web Management Accounts Only) -->
    <div class="mt-6 pt-5 border-t border-slate-200">
      <div class="text-xs font-semibold text-slate-500 mb-2.5">{{ t('demoAccounts') }}</div>
      <div class="grid grid-cols-1 sm:grid-cols-3 gap-2">
        <button
          v-for="acc in demoAccounts"
          :key="acc.email"
          type="button"
          @click="quickFill(acc.email)"
          class="text-left p-2.5 rounded-xl border border-slate-200/90 hover:border-blue-500 hover:bg-blue-50/50 transition group"
        >
          <div class="flex items-center justify-between">
            <span class="text-[10px] font-extrabold px-1.5 py-0.5 rounded bg-slate-100 group-hover:bg-blue-100 text-slate-700 group-hover:text-blue-700">
              {{ acc.role }}
            </span>
          </div>
          <div class="text-xs font-bold text-slate-800 mt-1">{{ t(acc.labelKey) }}</div>
          <div class="text-[10px] text-slate-400 truncate">{{ acc.email }}</div>
        </button>
      </div>
      <div class="mt-3 p-2.5 rounded-xl bg-slate-50 border border-slate-200/80 text-[11px] text-slate-600 leading-relaxed">
        📱
        {{
          locale === 'ja'
            ? '運転手・顧客アカウントはモバイルアプリ（VnDriveZ Driver / VnDriveZ Customer）専用です（Web管理画面へのログイン権限はありません）。'
            : locale === 'en'
            ? 'Driver & Customer accounts sign in exclusively via the VnDriveZ Driver / VnDriveZ Customer Mobile Apps (no Web Console access).'
            : 'Tài khoản Lái xe & Khách hàng chỉ có quyền đăng nhập trên ứng dụng di động VnDriveZ Driver / VnDriveZ Customer (không đăng nhập trên Web Quản lý).'
        }}
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { Mail, Lock, Eye, EyeOff } from 'lucide-vue-next'

definePageMeta({ layout: 'auth' })

const route = useRoute()
const { t, locale, apiFetch, setSession } = useAppState()
const {
  isNeonAuthConfigured,
  signInWithNeonEmail,
  signUpWithNeonEmail,
  signInWithNeonGoogle,
  tryCompleteNeonOAuthCallback
} = useNeonAuth()
const toast = useToast()

const authMode = ref<'enterprise' | 'neon-signin' | 'neon-signup'>('enterprise')
const identifier = ref('dispatcher@vndrivez.com')
const password = ref('Password@123')
const neonFullName = ref('')
const neonEmail = ref('')
const neonPassword = ref('')
const showPw = ref(false)
const loading = ref(false)
const errorMsg = ref('')

const demoAccounts = [
  { role: 'DISPATCHER', labelKey: 'demoDispatcher', email: 'dispatcher@vndrivez.com' },
  { role: 'SUPER_ADMIN', labelKey: 'demoSuperAdmin', email: 'admin@vndrivez.com' },
  { role: 'COMPANY_ADMIN', labelKey: 'demoGaManager', email: 'ga-manager@canon-vn.com' }
]

const quickFill = (email: string) => {
  authMode.value = 'enterprise'
  identifier.value = email
  password.value = 'Password@123'
  submitLogin()
}

const submitLogin = async () => {
  loading.value = true
  errorMsg.value = ''
  try {
    const res = await apiFetch('/auth/login', {
      method: 'POST',
      body: JSON.stringify({
        identifier: identifier.value,
        password: password.value,
        device_info: 'Nuxt3-Web-Console',
        client_portal: 'WEB_ADMIN'
      })
    })
    setSession(res.data)
    toast.success(
      t('welcomeToastTitle', { name: res.data.user.full_name }),
      t('welcomeToastSub', { role: res.data.user.role })
    )
    navigateTo('/')
  } catch (e: any) {
    errorMsg.value = e.message || 'Login failed'
  } finally {
    loading.value = false
  }
}

const submitNeonAuth = async () => {
  loading.value = true
  errorMsg.value = ''
  try {
    const session =
      authMode.value === 'neon-signup'
        ? await signUpWithNeonEmail(neonFullName.value.trim(), neonEmail.value.trim(), neonPassword.value)
        : await signInWithNeonEmail(neonEmail.value.trim(), neonPassword.value)
    toast.success(
      t('welcomeToastTitle', { name: session.user.full_name }),
      `Neon Auth • ${session.user.role}`
    )
    navigateTo('/')
  } catch (e: any) {
    errorMsg.value = e.message || 'Neon Auth failed'
  } finally {
    loading.value = false
  }
}

const handleNeonGoogle = async () => {
  loading.value = true
  errorMsg.value = ''
  try {
    await signInWithNeonGoogle()
  } catch (e: any) {
    errorMsg.value = e.message || 'Google OAuth failed'
    loading.value = false
  }
}

onMounted(async () => {
  if (route.query.neon_oauth === '1' && isNeonAuthConfigured.value) {
    loading.value = true
    try {
      const session = await tryCompleteNeonOAuthCallback()
      if (session?.user) {
        toast.success(
          t('welcomeToastTitle', { name: session.user.full_name }),
          `Neon OAuth • ${session.user.role}`
        )
        navigateTo('/')
      }
    } catch (e: any) {
      errorMsg.value = e.message || 'Neon OAuth session exchange failed'
    } finally {
      loading.value = false
    }
  }
})
</script>
