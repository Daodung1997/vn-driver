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

    <form @submit.prevent="submitForgot" class="space-y-4">
      <UiField :label="t('fieldEmailLogin')" required>
        <div class="relative">
          <Mail class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            v-model="email"
            type="email"
            required
            placeholder="dispatcher@vndrivez.com"
            class="ui-input pl-10 h-11 text-sm"
          />
        </div>
      </UiField>

      <button
        type="submit"
        :disabled="loading"
        class="w-full h-11 rounded-xl bg-gradient-to-r from-blue-600 to-indigo-600 hover:from-blue-700 hover:to-indigo-700 text-white font-bold text-sm transition"
      >
        {{ loading ? '...' : t('sendOtp') }}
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
import { Mail } from 'lucide-vue-next'

definePageMeta({ layout: 'auth' })
const { t, apiFetch } = useAppState()
const email = ref('dispatcher@vndrivez.com')
const loading = ref(false)
const sent = ref(false)

const submitForgot = async () => {
  loading.value = true
  try {
    await apiFetch('/auth/forgot-password', {
      method: 'POST',
      body: JSON.stringify({ email: email.value })
    })
    sent.value = true
  } finally {
    loading.value = false
  }
}
</script>
