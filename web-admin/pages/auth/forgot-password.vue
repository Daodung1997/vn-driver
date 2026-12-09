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
      <div class="font-semibold">{{ t('otpSentSuccess') }}</div>
      <div>
        {{ t('openMailpitLabel') }}
        <a href="http://localhost:8028" target="_blank" class="underline font-bold">http://localhost:8028</a>
      </div>
      <NuxtLink :to="`/auth/reset-password?email=${encodeURIComponent(email)}`" class="inline-block mt-1 px-3 py-1.5 rounded-lg bg-emerald-600 text-white font-semibold">
        {{ t('goToResetBtn') }}
      </NuxtLink>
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
        class="w-full h-11 rounded-xl bg-gradient-to-r from-blue-600 to-indigo-600 hover:from-blue-700 hover:to-indigo-700 disabled:opacity-60 disabled:cursor-not-allowed disabled:pointer-events-none text-white font-bold text-sm inline-flex items-center justify-center gap-2 transition"
      >
        <Loader2 v-if="loading" class="w-4 h-4 animate-spin" />
        <span>{{ loading ? '...' : t('sendOtp') }}</span>
      </button>
    </form>

    <div class="mt-5 text-center">
      <NuxtLink to="/auth/login" class="text-xs font-semibold text-slate-600 hover:text-blue-600">
        ← {{ t('backToLogin') }}
      </NuxtLink>
    </div>
  </div>
</template>

<script setup lang="ts">
import { Mail, Loader2 } from 'lucide-vue-next'

definePageMeta({ layout: 'auth' })
const { t, apiFetch } = useAppState()
const { emailRule } = useFieldValidators()
const email = ref('dispatcher@vndrivez.com')
const loading = ref(false)
const sent = ref(false)
const errorMsg = ref('')

const forgotFv = useFormValidation(() => ({
  email: emailRule(email.value, t('fieldEmailLogin'), true)
}))

const submitForgot = async () => {
  if (loading.value) return
  if (!forgotFv.validateAll()) return
  loading.value = true
  errorMsg.value = ''
  try {
    await apiFetch('/auth/forgot-password', {
      method: 'POST',
      body: JSON.stringify({ email: email.value })
    })
    sent.value = true
  } catch (e: any) {
    errorMsg.value = e.message || 'Failed to send OTP'
  } finally {
    loading.value = false
  }
}
</script>
