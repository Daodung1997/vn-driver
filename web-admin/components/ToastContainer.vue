<template>
  <div class="fixed bottom-5 right-5 z-[100] flex flex-col gap-2.5 max-w-sm w-full pointer-events-none">
    <TransitionGroup name="toast-pop">
      <div
        v-for="item in toasts"
        :key="item.id"
        :class="[
          'pointer-events-auto rounded-2xl px-4 py-3 shadow-xl border backdrop-blur-md flex items-start gap-3 text-xs',
          item.type === 'success'
            ? 'bg-emerald-700/95 border-emerald-500 text-white'
            : item.type === 'error'
            ? 'bg-rose-700/95 border-rose-500 text-white'
            : 'bg-blue-700/95 border-blue-400 text-white'
        ]"
      >
        <span class="text-sm mt-0.5">
          {{ item.type === 'success' ? '✓' : item.type === 'error' ? '⚠' : 'ℹ' }}
        </span>
        <div class="flex-1 min-w-0">
          <div class="font-bold leading-snug">{{ item.title }}</div>
          <div v-if="item.message" class="opacity-85 mt-0.5 leading-relaxed">{{ item.message }}</div>
        </div>
        <button @click="remove(item.id)" class="opacity-60 hover:opacity-100 font-bold">✕</button>
      </div>
    </TransitionGroup>
  </div>
</template>

<script setup lang="ts">
const { toasts, remove } = useToast()
</script>

<style scoped>
.toast-pop-enter-active,
.toast-pop-leave-active {
  transition: all 0.22s cubic-bezier(0.16, 1, 0.3, 1);
}
.toast-pop-enter-from,
.toast-pop-leave-to {
  opacity: 0;
  transform: translateY(12px) scale(0.96);
}
</style>
