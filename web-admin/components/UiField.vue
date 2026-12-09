<template>
  <div :class="compact ? 'space-y-1' : 'space-y-1.5'">
    <div class="flex items-center justify-between gap-2">
      <label :class="['font-semibold text-slate-700 flex items-center gap-1.5 leading-none', compact ? 'text-[11px]' : 'text-xs']">
        <span>{{ label }}</span>
        <span
          v-if="required"
          class="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded-md bg-rose-50 text-rose-600 border border-rose-200/80 text-[10px] font-bold tracking-tight"
        >
          <span>*</span>
          <span>{{ t('reqBadge') }}</span>
        </span>
        <span
          v-else-if="showOptional"
          class="px-1.5 py-0.5 rounded-md bg-slate-100 text-slate-400 text-[10px] font-medium"
        >
          {{ t('optBadge') }}
        </span>
      </label>
    </div>

    <slot />

    <p v-if="error" class="text-[11px] font-semibold text-rose-600 flex items-center gap-1">
      <span>⚠</span>
      <span>{{ error }}</span>
    </p>
    <p v-else-if="hint" class="text-[11px] text-slate-400 leading-snug">
      {{ hint }}
    </p>
  </div>
</template>

<script setup lang="ts">
withDefaults(
  defineProps<{
    label: string
    required?: boolean
    showOptional?: boolean
    hint?: string
    error?: string
    compact?: boolean
  }>(),
  {
    required: false,
    showOptional: false,
    compact: false
  }
)

const { t } = useAppState()
</script>
