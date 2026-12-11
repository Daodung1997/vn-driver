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

    <div v-if="errorMsg" class="mb-4 p-3.5 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 text-xs font-semibold">
      ⚠️ {{ errorMsg }}
    </div>

    <!-- Standard VnDriveZ Enterprise RBAC Login -->
    <form @submit.prevent="submitLogin" novalidate class="space-y-4">
      <UiField :label="t('identifier')" required :error="loginFv.errorOf('identifier')">
        <div class="relative">
          <Mail class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="identifier"
            type="text"
            @focusout="loginFv.touch('identifier')"
            @keydown.enter="loginFv.onEnter('identifier', $event, submitLogin)"
            placeholder="dispatcher@vndrivez.com"
            :class="['ui-input pl-10 h-11 text-sm', loginFv.hasError('identifier') ? 'ui-input-error' : '']"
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
          <NuxtLink to="/auth/forgot-password" class="text-xs font-semibold text-blue-800 hover:underline">
            {{ t('forgotPassword') }}
          </NuxtLink>
        </div>
        <div class="relative">
          <Lock class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="password"
            :type="showPw ? 'text' : 'password'"
            @focusout="loginFv.touch('password')"
            @keydown.enter="loginFv.onEnter('password', $event, submitLogin)"
            :class="['ui-input pl-10 pr-10 h-11 text-sm', loginFv.hasError('password') ? 'ui-input-error' : '']"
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
        <p v-if="loginFv.errorOf('password')" class="text-[11px] font-semibold text-rose-600 flex items-center gap-1">
          <span>⚠</span>
          <span>{{ loginFv.errorOf('password') }}</span>
        </p>
      </div>

      <button
        type="submit"
        :disabled="loading"
        class="w-full h-11 rounded-xl bg-gradient-to-r from-blue-800 to-indigo-900 hover:from-blue-900 hover:to-indigo-950 disabled:opacity-60 disabled:cursor-not-allowed disabled:pointer-events-none text-white font-bold text-sm shadow-lg shadow-blue-600/25 inline-flex items-center justify-center gap-2 transition"
      >
        <Loader2 v-if="loading" class="w-4 h-4 animate-spin" />
        <span>{{ loading ? t('signingIn') : t('signIn') }}</span>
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
          :disabled="loading"
          @click="quickFill(acc.email)"
          class="text-left p-2.5 rounded-xl border border-slate-200/90 hover:border-blue-500 hover:bg-blue-50/50 disabled:opacity-60 disabled:pointer-events-none transition group"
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
import { Mail, Lock, Eye, EyeOff, Loader2 } from 'lucide-vue-next'

definePageMeta({ layout: 'auth' })

const { t, locale, apiFetch, setSession } = useAppState()
const toast = useToast()

const identifier = ref('dispatcher@vndrivez.com')
const password = ref('Password@123')
const showPw = ref(false)
const loading = ref(false)
const errorMsg = ref('')

const demoAccounts = [
  { role: 'DISPATCHER', labelKey: 'demoDispatcher', email: 'dispatcher@vndrivez.com' },
  { role: 'SUPER_ADMIN', labelKey: 'demoSuperAdmin', email: 'admin@vndrivez.com' },
  { role: 'COMPANY_ADMIN', labelKey: 'demoGaManager', email: 'ga-manager@canon-vn.com' }
]

const { reqText, minLenRule } = useFieldValidators()
const loginFv = useFormValidation(() => ({
  identifier: reqText(identifier.value, t('identifier')),
  password: minLenRule(password.value, t('password'), 6, true)
}))

const quickFill = (email: string) => {
  if (loading.value) return
  identifier.value = email
  password.value = 'Password@123'
  loginFv.reset()
  submitLogin()
}

const submitLogin = async () => {
  if (loading.value) return
  if (!loginFv.validateAll()) return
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
</script>
