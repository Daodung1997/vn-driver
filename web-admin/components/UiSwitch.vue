<template>
  <button
    type="button"
    role="switch"
    :aria-checked="modelValue"
    @click="$emit('update:modelValue', !modelValue)"
    :class="[
      'w-full flex items-center justify-between gap-3 border text-left transition-all cursor-pointer',
      compact ? 'px-3 py-1.5 rounded-lg' : 'px-4 py-3 rounded-xl',
      modelValue
        ? 'bg-blue-50/50 border-blue-200 ring-2 ring-blue-500/10'
        : 'bg-slate-50/70 border-slate-200/90 hover:border-slate-300'
    ]"
  >
    <div class="min-w-0">
      <div class="text-xs font-bold text-slate-800">{{ label }}</div>
      <div v-if="description" class="text-[11px] text-slate-500 mt-0.5">{{ description }}</div>
    </div>

    <span
      :class="[
        'relative inline-flex h-5 w-9 shrink-0 rounded-full transition-colors duration-200 ease-in-out',
        modelValue ? 'bg-blue-800' : 'bg-slate-300'
      ]"
    >
      <span
        :class="[
          'pointer-events-none inline-block h-4 w-4 transform rounded-full bg-white shadow-sm transition duration-200 ease-in-out mt-0.5',
          modelValue ? 'translate-x-4' : 'translate-x-0.5'
        ]"
      />
    </span>
  </button>
</template>

<script setup lang="ts">
defineProps<{
  modelValue: boolean
  label: string
  description?: string
  compact?: boolean
}>()

defineEmits<{
  (e: 'update:modelValue', val: boolean): void
}>()
</script>
