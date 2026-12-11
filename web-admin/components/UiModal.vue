<template>
  <Teleport to="body">
    <div
      v-if="modelValue"
      @click.self="$emit('update:modelValue', false)"
      class="fixed inset-0 z-[70] bg-blue-950/35 backdrop-blur-[2px] flex items-center justify-center p-2 sm:p-4"
    >
      <div
        :class="[
          'w-full bg-white rounded-3xl border border-slate-200 shadow-2xl shadow-blue-950/20 overflow-hidden',
          resolvedWidthClass
        ]"
      >
        <div class="px-4 py-3 sm:px-6 sm:py-4 bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 text-white flex items-center justify-between gap-3">
          <div class="min-w-0">
            <h3 class="text-sm sm:text-base font-extrabold text-white">{{ title }}</h3>
            <p v-if="subtitle" class="text-[11.5px] text-blue-100 mt-0.5 truncate">{{ subtitle }}</p>
          </div>
          <button
            type="button"
            @click="$emit('update:modelValue', false)"
            class="w-8 h-8 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white flex items-center justify-center shrink-0 transition"
          >
            ✕
          </button>
        </div>
        <div class="p-4 sm:p-6 max-h-[85dvh] overflow-y-auto">
          <slot />
        </div>
      </div>
    </div>
  </Teleport>
</template>

<script setup lang="ts">
type ModalWidthSize = 'sm' | 'md' | 'lg' | 'xl' | '2xl' | '3xl'

const props = withDefaults(
  defineProps<{
    modelValue: boolean
    title?: string
    subtitle?: string
    maxWidth?: ModalWidthSize
    size?: ModalWidthSize
  }>(),
  {
    title: '',
    subtitle: '',
    maxWidth: undefined,
    size: undefined
  }
)

const resolvedWidthClass = computed(() => {
  const sz = props.maxWidth || props.size || 'md'
  switch (sz) {
    case '3xl':
      return 'max-w-4xl'
    case '2xl':
      return 'max-w-3xl'
    case 'xl':
      return 'max-w-2xl'
    case 'lg':
      return 'max-w-xl'
    case 'sm':
      return 'max-w-sm'
    default:
      return 'max-w-md'
  }
})

defineEmits<{
  (e: 'update:modelValue', val: boolean): void
}>()
</script>
