<template>
  <div class="max-w-md mx-auto bg-white rounded-3xl shadow-xl shadow-blue-950/8 p-8 border border-slate-200/90">
    <div class="flex items-center gap-3 mb-3">
      <BrandLogoAdmin size="sm" class="w-9 h-9" />
      <span class="px-2.5 py-0.5 rounded-full bg-indigo-50 text-indigo-700 border border-indigo-200/70 text-[10.5px] font-extrabold">VnDriveZ Admin</span>
    </div>
    <h2 class="text-2xl font-extrabold text-slate-900 mb-1">{{ t('forgotPassword') }}</h2>
    <p class="text-xs text-slate-500 mb-6 leading-relaxed">
      {{ t('forgotSubtitle') }}
    </p>

    <div v-if="sent" class="mb-4 p-3.5 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs space-y-2">
      <div class="font-semibold">{{ t('otpSentSuccess') }} ({{ locale === 'ja' ? '有効期限5分' : locale === 'en' ? 'Valid 5 min' : 'Hiệu lực 5 phút' }})</div>
      <div class="flex flex-wrap items-center gap-2 pt-1">
        <NuxtLink :to="`/auth/reset-password?email=${encodeURIComponent(email)}`" class="inline-block px-3 py-1.5 rounded-lg bg-emerald-600 text-white font-semibold">
          {{ t('goToResetBtn') }}
        </NuxtLink>
        <button
          type="button"
          :disabled="loading || cooldownSecs > 0"
          @click="submitForgot"
          class="px-3 py-1.5 rounded-lg bg-white border border-emerald-300 text-emerald-800 font-semibold disabled:opacity-60"
        >
          {{ cooldownSecs > 0 ? `${cooldownSecs}s` : (locale === 'ja' ? '再送信' : locale === 'en' ? 'Resend OTP' : 'Gửi lại mã') }}
        </button>
      </div>
    </div>

    <div v-if="errorMsg" class="mb-4 p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 text-xs font-semibold">
      ⚠️ {{ errorMsg }}
    </div>

    <form @submit.prevent="submitForgot" novalidate class="space-y-4">
      <UiField :label="t('fieldEmailLogin')" required :error="forgotFv.errorOf('email')">
        <div class="relative">
          <Mail class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="email"
            type="email"
            @focusout="forgotFv.touch('email')"
            @keydown.enter="forgotFv.onEnter('email', $event, submitForgot)"
            placeholder="dispatcher@vndrivez.com"
            :class="['ui-input pl-10 h-11 text-sm', forgotFv.hasError('email') ? 'ui-input-error' : '']"
          />
        </div>
      </UiField>

      <button
        type="submit"
        :disabled="loading"
        class="w-full h-11 rounded-xl bg-gradient-to-r from-blue-800 to-indigo-900 hover:from-blue-900 hover:to-indigo-950 disabled:opacity-60 disabled:cursor-not-allowed disabled:pointer-events-none text-white font-bold text-sm inline-flex items-center justify-center gap-2 transition"
      >
        <Loader2 v-if="loading" class="w-4 h-4 animate-spin" />
        <span>{{ loading ? '...' : t('sendOtp') }}</span>
      </button>
    </form>

    <div class="mt-5 text-center">
      <NuxtLink to="/auth/login" class="text-xs font-semibold text-slate-600 hover:text-blue-800">
        ← {{ t('backToLogin') }}
      </NuxtLink>
    </div>
  </div>
</template>

<script setup lang="ts">
import { Mail, Loader2 } from 'lucide-vue-next'

definePageMeta({ layout: 'auth' })
const { t, locale, apiFetch } = useAppState()
const { emailRule } = useFieldValidators()
const email = ref('dispatcher@vndrivez.com')
const loading = ref(false)
const sent = ref(false)
const errorMsg = ref('')
const cooldownSecs = ref(0)
let cooldownTimer: ReturnType<typeof setInterval> | null = null

const startCooldown = (secs = 60) => {
  cooldownSecs.value = secs
  if (cooldownTimer) clearInterval(cooldownTimer)
  cooldownTimer = setInterval(() => {
    if (cooldownSecs.value <= 1) {
      cooldownSecs.value = 0
      if (cooldownTimer) {
        clearInterval(cooldownTimer)
        cooldownTimer = null
      }
    } else {
      cooldownSecs.value -= 1
    }
  }, 1000)
}

onBeforeUnmount(() => {
  if (cooldownTimer) clearInterval(cooldownTimer)
})

const forgotFv = useFormValidation(() => ({
  email: emailRule(email.value, t('fieldEmailLogin'), true)
}))

const submitForgot = async () => {
  if (loading.value || cooldownSecs.value > 0) return
  if (!forgotFv.validateAll()) return
  loading.value = true
  errorMsg.value = ''
  try {
    const res = await apiFetch<any>('/auth/forgot-password', {
      method: 'POST',
      body: JSON.stringify({ email: email.value, lang: locale.value })
    })
    sent.value = true
    startCooldown(Number(res?.cooldown_seconds || 60))
  } catch (e: any) {
    errorMsg.value = e.message || 'Failed to send OTP'
  } finally {
    loading.value = false
  }
}
</script>
