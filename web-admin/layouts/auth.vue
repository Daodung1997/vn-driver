<template>
  <div class="min-h-screen bg-gradient-to-br from-slate-900 via-blue-900 to-indigo-950 flex flex-col justify-between p-5 sm:p-6 relative overflow-hidden">
    <div class="pointer-events-none absolute -top-32 -left-32 w-96 h-96 rounded-full bg-cyan-400/25 blur-3xl"></div>
    <div class="pointer-events-none absolute top-1/3 -right-32 w-96 h-96 rounded-full bg-sky-300/20 blur-3xl"></div>
    <div class="pointer-events-none absolute -bottom-32 left-1/4 w-96 h-96 rounded-full bg-indigo-400/25 blur-3xl"></div>

    <div class="flex flex-wrap items-center justify-between gap-3 max-w-6xl w-full mx-auto relative z-10">
      <div class="flex items-center gap-3">
        <BrandLogoAdmin size="md" class="w-11 h-11 shadow-lg shadow-blue-950/25 rounded-xl ring-1 ring-white/25" />
        <div>
          <div class="text-white font-extrabold text-lg tracking-tight flex items-center gap-2">
            <span>VnDriveZ Admin</span>
            <span class="px-2 py-0.5 rounded-md bg-white/15 text-cyan-100 border border-white/25 text-[10px] font-extrabold uppercase tracking-wider">Web Console</span>
          </div>
          <div class="text-blue-100/90 text-xs">{{ t('brandSubtitle') }}</div>
        </div>
      </div>

      <div class="flex flex-wrap items-center gap-2">
        <NuxtLink
          to="/welcome"
          class="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white text-xs font-bold backdrop-blur-md transition"
        >
          <span>🌐 {{ locale === 'ja' ? 'サービス紹介ページ' : locale === 'en' ? 'Service Landing Page' : 'Trang giới thiệu dịch vụ' }}</span>
        </NuxtLink>

        <div class="flex items-center gap-1 bg-blue-950/30 backdrop-blur-md rounded-xl p-1 border border-white/20">
          <button
            v-for="lang in (['vi', 'en', 'ja'] as const)"
            :key="lang"
            @click="setLocale(lang)"
            :class="[
              'px-2.5 sm:px-3 py-1.5 rounded-lg text-xs font-bold transition',
              locale === lang ? 'bg-white text-blue-800 shadow-sm' : 'text-blue-100 hover:bg-white/15 hover:text-white'
            ]"
          >
            {{ lang === 'vi' ? '🇻🇳 Tiếng Việt' : lang === 'en' ? '🇺🇸 English' : '🇯🇵 日本語' }}
          </button>
        </div>
      </div>
    </div>

    <div class="my-auto py-8 relative z-10 w-full">
      <slot />
    </div>

    <div class="text-center text-xs text-blue-100/85 relative z-10">
      {{ t('authFooterCopy') }}
    </div>

    <ToastContainer />
  </div>
</template>

<script setup lang="ts">
const { locale, setLocale, t, initFromStorage } = useAppState()
onMounted(() => initFromStorage())
</script>
