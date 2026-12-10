import type { ComputedRef, Ref } from 'vue'

export type ValidationRulesMap = Record<string, string>

export interface FormValidationHandle {
  touched: Record<string, boolean>
  submitted: Ref<boolean>
  rawErrors: ComputedRef<ValidationRulesMap>
  isFormValid: ComputedRef<boolean>
  firstError: ComputedRef<string>
  touch: (field: string) => void
  touchMany: (fields: string[]) => void
  onEnter: (field: string, e?: KeyboardEvent, onValidSubmit?: () => void) => void
  errorOf: (field: string) => string
  hasError: (field: string) => boolean
  validateAll: () => boolean
  reset: () => void
}

/**
 * Shared realtime form validation composable supporting enter, focusout/blur,
 * select/picker change events, inline error display, and safe submit gating.
 */
export const useFormValidation = (rulesGetter: () => ValidationRulesMap): FormValidationHandle => {
  const touched = reactive<Record<string, boolean>>({})
  const submitted = ref(false)

  const rawErrors = computed<ValidationRulesMap>(() => rulesGetter())
  const isFormValid = computed(() => Object.values(rawErrors.value).every(msg => !msg))
  const firstError = computed(() => Object.values(rawErrors.value).find(Boolean) || '')

  const touch = (field: string) => {
    touched[field] = true
  }

  const touchMany = (fields: string[]) => {
    for (const f of fields) touched[f] = true
  }

  const errorOf = (field: string): string => {
    if (!touched[field] && !submitted.value) return ''
    return rawErrors.value[field] || ''
  }

  const hasError = (field: string): boolean => Boolean(errorOf(field))

  const validateAll = (): boolean => {
    submitted.value = true
    return isFormValid.value
  }

  const reset = () => {
    submitted.value = false
    for (const key of Object.keys(touched)) {
      delete touched[key]
    }
  }

  const onEnter = (field: string, e?: KeyboardEvent, onValidSubmit?: () => void) => {
    touch(field)
    if (rawErrors.value[field] || !isFormValid.value) {
      e?.preventDefault()
      return
    }
    if (onValidSubmit) {
      e?.preventDefault()
      onValidSubmit()
    }
  }

  return {
    touched,
    submitted,
    rawErrors,
    isFormValid,
    firstError,
    touch,
    touchMany,
    onEnter,
    errorOf,
    hasError,
    validateAll,
    reset
  }
}

export const useFieldValidators = () => {
  const { locale } = useAppState()

  const msg = (vi: string, en: string, ja: string) =>
    locale.value === 'ja' ? ja : locale.value === 'en' ? en : vi

  const reqText = (val: unknown, label: string): string => {
    if (String(val ?? '').trim().length > 0) return ''
    return msg(`Vui lòng nhập ${label}`, `Please enter ${label}`, `${label}を入力してください`)
  }

  const reqSelect = (val: unknown, label: string): string => {
    if (val !== null && val !== undefined && String(val).trim().length > 0) return ''
    return msg(`Vui lòng chọn ${label}`, `Please select ${label}`, `${label}を選択してください`)
  }

  const emailRule = (val: unknown, label: string, required = true): string => {
    const s = String(val ?? '').trim()
    if (!s) return required ? reqText(s, label) : ''
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(s)) {
      return msg(
        `${label} không đúng định dạng email (vd: user@company.com)`,
        `${label} must be a valid email address`,
        `${label}のメールアドレス形式が正しくありません`
      )
    }
    return ''
  }

  const phoneRule = (val: unknown, label: string, required = false): string => {
    const s = String(val ?? '').trim()
    if (!s) return required ? reqText(s, label) : ''
    const digits = s.replace(/\D/g, '')
    if (!/^[\d\s+\-().]{8,22}$/.test(s) || digits.length < 8 || digits.length > 15) {
      return msg(
        `${label} không hợp lệ (8–15 chữ số)`,
        `${label} must be 8–15 digits`,
        `${label}は8〜15桁の電話番号を入力してください`
      )
    }
    return ''
  }

  const contactRule = (val: unknown, label: string, required = true): string => {
    const s = String(val ?? '').trim()
    if (!s) return required ? reqText(s, label) : ''
    if (s.includes('@')) return emailRule(s, label, required)
    const digits = s.replace(/\D/g, '')
    if (digits.length >= 8 && /^[\d\s+\-().]{8,22}$/.test(s)) return ''
    return msg(
      `Vui lòng nhập đúng SĐT (8–15 số) hoặc Email hợp lệ`,
      `Please enter a valid phone (8–15 digits) or email`,
      `有効な電話番号またはメールアドレスを入力してください`
    )
  }

  const minLenRule = (val: unknown, label: string, min: number, required = true): string => {
    const s = String(val ?? '').trim()
    if (!s) return required ? reqText(s, label) : ''
    if (s.length < min) {
      return msg(
        `${label} phải có ít nhất ${min} ký tự`,
        `${label} must be at least ${min} characters`,
        `${label}は${min}文字以上で入力してください`
      )
    }
    return ''
  }

  /**
   * BR-AUTH-01 / MSG-AUTH-E05:
   * 8–64 characters, no whitespace, must include at least 1 letter and 1 digit.
   */
  const passwordPolicyRule = (val: unknown, label: string, required = true): string => {
    const s = String(val ?? '')
    if (!s.trim()) return required ? reqText('', label) : ''
    const hasWhitespace = /\s/.test(s)
    const hasLetter = /[A-Za-zÀ-ỹ]/.test(s)
    const hasDigit = /\d/.test(s)
    if (s.length < 8 || s.length > 64 || hasWhitespace || !hasLetter || !hasDigit) {
      return msg(
        `${label} phải dài 8–64 ký tự (chữ + số, không khoảng trắng)`,
        `${label} must be 8–64 chars (letters + numbers, no spaces)`,
        `${label}は空白なしの英数字8〜64文字で入力してください`
      )
    }
    return ''
  }

  const otp6Rule = (val: unknown, label: string): string => {
    const s = String(val ?? '').trim()
    if (!s) return reqText(s, label)
    if (!/^\d{6}$/.test(s)) {
      return msg(
        `${label} phải gồm đúng 6 chữ số`,
        `${label} must be exactly 6 digits`,
        `${label}は6桁の数字で入力してください`
      )
    }
    return ''
  }

  const numberRangeRule = (
    val: unknown,
    label: string,
    min: number,
    max: number,
    required = true
  ): string => {
    if (val === '' || val === null || val === undefined) {
      return required ? reqText('', label) : ''
    }
    const num = Number(val)
    if (!Number.isFinite(num) || num < min || num > max) {
      return msg(
        `${label} phải từ ${min} đến ${max}`,
        `${label} must be between ${min} and ${max}`,
        `${label}は${min}〜${max}の範囲で入力してください`
      )
    }
    return ''
  }

  const minNumberRule = (val: unknown, label: string, min: number, required = true): string => {
    if (val === '' || val === null || val === undefined) {
      return required ? reqText('', label) : ''
    }
    const num = Number(val)
    if (!Number.isFinite(num) || num < min) {
      return msg(
        `${label} phải lớn hơn hoặc bằng ${min}`,
        `${label} must be at least ${min}`,
        `${label}は${min}以上で入力してください`
      )
    }
    return ''
  }

  const urlOrPathRule = (val: unknown, label: string, required = true): string => {
    const s = String(val ?? '').trim()
    if (!s) return required ? reqText(s, label) : ''
    if (!/^(https?:\/\/|\/).+/i.test(s)) {
      return msg(
        `${label} phải bắt đầu bằng https://, http:// hoặc /`,
        `${label} must start with https://, http:// or /`,
        `${label}は https://、http:// または / で始まる必要があります`
      )
    }
    return ''
  }

  const endAfterStartRule = (startVal: string, endVal: string): string => {
    if (!startVal || !endVal) {
      return msg(
        'Vui lòng chọn đầy đủ thời gian bắt đầu & kết thúc',
        'Please select both start and end time',
        '開始日時と終了日時を選択してください'
      )
    }
    const s = new Date(startVal).getTime()
    const e = new Date(endVal).getTime()
    if (Number.isNaN(s) || Number.isNaN(e)) {
      return msg('Định dạng ngày giờ không hợp lệ', 'Invalid date/time format', '日時の形式が正しくありません')
    }
    if (e <= s) {
      return msg(
        'Thời gian kết thúc phải sau thời gian bắt đầu',
        'End time must be after start time',
        '終了日時は開始日時より後に設定してください'
      )
    }
    return ''
  }

  return {
    msg,
    reqText,
    reqSelect,
    emailRule,
    phoneRule,
    contactRule,
    minLenRule,
    passwordPolicyRule,
    otp6Rule,
    numberRangeRule,
    minNumberRule,
    urlOrPathRule,
    endAfterStartRule
  }
}
