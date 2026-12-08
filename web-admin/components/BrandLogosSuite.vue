<template>
  <div :class="['shrink-0 select-none inline-flex items-center justify-center', sizeClass]">
    <!-- 1. VnDriveZ Admin SVG -->
    <svg v-if="variant === 'admin'" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" fill="none" class="w-full h-full">
      <defs>
        <linearGradient :id="`aBg-${uid}`" x1="0" y1="0" x2="128" y2="128" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#0B1124" />
          <stop offset="52%" stop-color="#312E81" />
          <stop offset="100%" stop-color="#4F46E5" />
        </linearGradient>
      </defs>
      <rect width="128" height="128" rx="28" :fill="`url(#aBg-${uid})`" />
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

    <!-- 2. VnDriveZ Driver SVG -->
    <svg v-else-if="variant === 'driver'" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" fill="none" class="w-full h-full">
      <defs>
        <linearGradient :id="`dBg-${uid}`" x1="0" y1="0" x2="128" y2="128" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#022C22" />
          <stop offset="52%" stop-color="#0F766E" />
          <stop offset="100%" stop-color="#10B981" />
        </linearGradient>
      </defs>
      <rect width="128" height="128" rx="28" :fill="`url(#dBg-${uid})`" />
      <rect x="2" y="2" width="124" height="124" rx="26" stroke="#FFFFFF" stroke-opacity="0.22" stroke-width="2.2" />
      <circle cx="64" cy="65" r="42.5" fill="#042F2E" fill-opacity="0.56" stroke="#99F6E4" stroke-width="5.8" />
      <line x1="64" y1="22.5" x2="64" y2="29" stroke="#CCFBF1" stroke-width="4" stroke-linecap="round" />
      <line x1="21.5" y1="65" x2="28" y2="65" stroke="#CCFBF1" stroke-width="4" stroke-linecap="round" />
      <line x1="100" y1="65" x2="106.5" y2="65" stroke="#CCFBF1" stroke-width="4" stroke-linecap="round" />
      <polygon points="64,34 64,74 40.5,85.5" fill="#FFFFFF" />
      <polygon points="64,34 87.5,85.5 64,74" fill="#99F6E4" />
      <circle cx="64" cy="92.5" r="4.4" fill="#FBBF24" />
    </svg>

    <!-- 3. VnDriveZ Customer SVG -->
    <svg v-else xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" fill="none" class="w-full h-full">
      <defs>
        <linearGradient :id="`cBg-${uid}`" x1="0" y1="0" x2="128" y2="128" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#0B132B" />
          <stop offset="52%" stop-color="#1D4ED8" />
          <stop offset="100%" stop-color="#3B82F6" />
        </linearGradient>
      </defs>
      <rect width="128" height="128" rx="28" :fill="`url(#cBg-${uid})`" />
      <rect x="2" y="2" width="124" height="124" rx="26" stroke="#FFFFFF" stroke-opacity="0.22" stroke-width="2.2" />
      <path
        d="M64 110L35.4 77.6A34.5 34.5 0 1 1 92.6 77.6L64 110Z"
        fill="#0F1742"
        fill-opacity="0.62"
        stroke="#93C5FD"
        stroke-width="4.5"
        stroke-linejoin="round"
      />
      <polygon points="64,29 66.5,35.8 73.2,38.2 66.5,40.6 64,47.4 61.5,40.6 54.8,38.2 61.5,35.8" fill="#FBBF24" />
      <rect x="43.5" y="67" width="6" height="6.5" rx="1.6" fill="#BFDBFE" />
      <rect x="78.5" y="67" width="6" height="6.5" rx="1.6" fill="#BFDBFE" />
      <polygon points="49.2,52 78.8,52 84.2,61 43.8,61" fill="#FFFFFF" />
      <polygon points="52.5,54.2 75.5,54.2 79.8,60.2 48.2,60.2" fill="#1E3A8A" />
      <rect x="39.4" y="60" width="49.2" height="10.4" rx="4.2" fill="#FFFFFF" />
      <ellipse cx="47.8" cy="65.2" rx="2.9" ry="2.1" fill="#FBBF24" />
      <ellipse cx="80.2" cy="65.2" rx="2.9" ry="2.1" fill="#FBBF24" />
      <rect x="55" y="64" width="18" height="2.6" rx="1.2" fill="#1E40AF" />
    </svg>
  </div>
</template>

<script setup lang="ts">
const props = withDefaults(
  defineProps<{
    variant: 'admin' | 'driver' | 'customer'
    sizeClass?: string
  }>(),
  {
    sizeClass: 'w-11 h-11'
  }
)

const uid = useId()
</script>
