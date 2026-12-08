<template>
  <div
    :class="[
      'shrink-0 select-none inline-flex items-center justify-center',
      sizeClass
    ]"
  >
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" fill="none" class="w-full h-full drop-shadow-sm">
      <defs>
        <linearGradient :id="`admBg-${uid}`" x1="0" y1="0" x2="128" y2="128" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#0B1124" />
          <stop offset="52%" stop-color="#312E81" />
          <stop offset="100%" stop-color="#4F46E5" />
        </linearGradient>
        <radialGradient :id="`admGlow-${uid}`" cx="76%" cy="22%" r="65%">
          <stop offset="0%" stop-color="#38BDF8" stop-opacity="0.4" />
          <stop offset="100%" stop-color="#38BDF8" stop-opacity="0" />
        </radialGradient>
      </defs>
      <rect width="128" height="128" rx="28" :fill="`url(#admBg-${uid})`" />
      <rect width="128" height="128" rx="28" :fill="`url(#admGlow-${uid})`" />
      <rect x="2" y="2" width="124" height="124" rx="26" stroke="#FFFFFF" stroke-opacity="0.22" stroke-width="2.2" />
      <polygon points="64,18 104,41 104,87 64,110 24,87 24,41" fill="#0F173A" fill-opacity="0.58" stroke="#7DD3FC" stroke-width="3.8" stroke-linejoin="round" />
      <circle cx="64" cy="64" r="30" stroke="#6366F1" stroke-opacity="0.55" stroke-width="2.2" />
      <path d="M45 45H83" stroke="#E0F2FE" stroke-width="7.4" stroke-linecap="round" />
      <path d="M45 83H83" stroke="#7DD3FC" stroke-width="7.4" stroke-linecap="round" />
      <path d="M83 45L45 83" stroke="#FFFFFF" stroke-width="7.6" stroke-linecap="round" />
      <circle cx="45" cy="45" r="5" fill="#38BDF8" />
      <circle cx="45" cy="83" r="5" fill="#FFFFFF" />
      <circle cx="83" cy="83" r="5" fill="#38BDF8" />
      <circle cx="83" cy="45" r="6.8" fill="#FFFFFF" />
      <circle cx="83" cy="45" r="4.2" fill="#10B981" />
    </svg>
  </div>
</template>

<script setup lang="ts">
const props = withDefaults(
  defineProps<{
    size?: 'xs' | 'sm' | 'md' | 'lg'
  }>(),
  { size: 'sm' }
)

const uid = useId()

const sizeClass = computed(() => {
  switch (props.size) {
    case 'xs':
      return 'w-6 h-6'
    case 'md':
      return 'w-11 h-11'
    case 'lg':
      return 'w-13 h-13'
    default:
      return 'w-8.5 h-8.5'
  }
})
</script>
