<template>
  <div class="max-w-md mx-auto bg-white rounded-3xl shadow-xl shadow-blue-950/8 p-8 border border-slate-200/90">
    <div class="flex items-center gap-3 mb-3">
      <BrandLogoAdmin size="sm" class="w-9 h-9" />
      <span class="px-2.5 py-0.5 rounded-full bg-indigo-50 text-indigo-700 border border-indigo-200/70 text-[10.5px] font-extrabold">VnDriveZ Admin</span>
    </div>
    <h2 class="text-2xl font-extrabold text-slate-900 mb-1">{{ t('resetPassword') }}</h2>
    <p class="text-xs text-slate-500 mb-6 leading-relaxed">{{ t('resetSubtitle') }}</p>

    <div v-if="errorMsg" class="mb-4 p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 text-xs">
      {{ errorMsg }}
    </div>
    <div v-if="done" class="mb-4 p-3.5 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs font-semibold">
      {{ t('resetDoneRedirect') }}
    </div>

    <form @submit.prevent="submitReset" novalidate class="space-y-4">
      <UiField :label="t('fieldEmailLogin')" required :error="resetFv.errorOf('email')">
        <input
          v-model="email"
          type="email"
          @focusout="resetFv.touch('email')"
          @keydown.enter="resetFv.onEnter('email', $event, submitReset)"
          :class="['ui-input h-11 text-sm', resetFv.hasError('email') ? 'ui-input-error' : '']"
        />
      </UiField>

      <UiField :label="t('otp6DigitsLabel')" required :error="resetFv.errorOf('resetCode')">
        <input
          v-model="resetCode"
          type="text"
          maxlength="6"
          @focusout="resetFv.touch('resetCode')"
          @keydown.enter="resetFv.onEnter('resetCode', $event, submitReset)"
          placeholder="123456"
          :class="['ui-input h-11 text-sm font-mono tracking-widest', resetFv.hasError('resetCode') ? 'ui-input-error' : '']"
        />
      </UiField>

      <UiField :label="t('newPasswordLabel')" required :error="resetFv.errorOf('newPassword')">
        <input
          v-model="newPassword"
          type="password"
          @focusout="resetFv.touch('newPassword')"
          @keydown.enter="resetFv.onEnter('newPassword', $event, submitReset)"
          :class="['ui-input h-11 text-sm', resetFv.hasError('newPassword') ? 'ui-input-error' : '']"
        />
      </UiField>

      <button
        type="submit"
        :disabled="loading"
        class="w-full h-11 rounded-xl bg-gradient-to-r from-blue-600 to-indigo-600 hover:from-blue-700 hover:to-indigo-700 disabled:opacity-60 disabled:cursor-not-allowed disabled:pointer-events-none text-white font-bold text-sm inline-flex items-center justify-center gap-2 transition"
      >
        <Loader2 v-if="loading" class="w-4 h-4 animate-spin" />
        <span>{{ loading ? '...' : t('resetPassword') }}</span>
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
import { Loader2 } from 'lucide-vue-next'

definePageMeta({ layout: 'auth' })
const route = useRoute()
const { t, apiFetch } = useAppState()
const { emailRule, otp6Rule, passwordPolicyRule } = useFieldValidators()
const email = ref((route.query.email as string) || '')
const resetCode = ref('')
const newPassword = ref('')
const loading = ref(false)
const errorMsg = ref('')
const done = ref(false)

const resetFv = useFormValidation(() => ({
  email: emailRule(email.value, t('fieldEmailLogin'), true),
  resetCode: otp6Rule(resetCode.value, t('otp6DigitsLabel')),
  newPassword: passwordPolicyRule(newPassword.value, t('newPasswordLabel'), true)
}))

const submitReset = async () => {
  if (loading.value) return
  if (!resetFv.validateAll()) return
  loading.value = true
  errorMsg.value = ''
  try {
    await apiFetch('/auth/reset-password', {
      method: 'POST',
      body: JSON.stringify({
        email: email.value,
        reset_code: resetCode.value,
        new_password: newPassword.value
      })
    })
    done.value = true
    setTimeout(() => navigateTo('/auth/login'), 1500)
  } catch (e: any) {
    errorMsg.value = e.message
  } finally {
    loading.value = false
  }
}
</script>
