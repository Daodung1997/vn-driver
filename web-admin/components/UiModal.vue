<template>
  <Teleport to="body">
    <div
      v-if="modelValue"
      @click.self="$emit('update:modelValue', false)"
      class="fixed inset-0 z-[70] bg-blue-950/35 backdrop-blur-[2px] flex items-center justify-center p-4"
    >
      <div
        :class="[
          'w-full bg-white rounded-3xl border border-slate-200 shadow-2xl shadow-blue-950/20 overflow-hidden',
          maxWidth === 'xl'
            ? 'max-w-2xl'
            : maxWidth === 'lg'
            ? 'max-w-xl'
            : maxWidth === 'sm'
            ? 'max-w-sm'
            : 'max-w-md'
        ]"
      >
        <div class="px-5 py-4 bg-gradient-to-r from-blue-700 via-indigo-700 to-sky-700 text-white flex items-center justify-between gap-3">
          <h3 class="text-sm sm:text-base font-extrabold text-white">{{ title }}</h3>
          <button
            type="button"
            @click="$emit('update:modelValue', false)"
            class="w-7 h-7 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white flex items-center justify-center transition"
          >
            ✕
          </button>
        </div>
        <div class="p-5 max-h-[82vh] overflow-y-auto">
          <slot />
        </div>
      </div>
    </div>
  </Teleport>
</template>

<script setup lang="ts">
withDefaults(
  defineProps<{
    modelValue: boolean
    title?: string
    maxWidth?: 'sm' | 'md' | 'lg' | 'xl'
  }>(),
  {
    title: '',
    maxWidth: 'md'
  }
)

defineEmits<{
  (e: 'update:modelValue', val: boolean): void
}>()
</script>
