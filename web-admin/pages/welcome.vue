<template>
  <div class="min-h-screen bg-slate-50 text-slate-900 selection:bg-blue-800 selection:text-white overflow-x-hidden">
    <!-- Sticky Vibrant Royal-Ocean Blue Header / Navbar -->
    <header
      class="sticky top-0 z-50 bg-gradient-to-r from-slate-900/95 via-blue-950/95 to-indigo-950/95 backdrop-blur-xl border-b border-blue-800/40 text-white shadow-md shadow-blue-900/10 transition-all"
    >
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 sm:h-[68px] flex items-center justify-between gap-3">
        <!-- Brand Identity -->
        <a href="#top" class="flex items-center gap-2.5 sm:gap-3 min-w-0 group">
          <BrandLogosSuite variant="admin" size-class="w-9 h-9 sm:w-10 sm:h-10 rounded-xl shadow-md ring-1 ring-white/25 group-hover:scale-105 transition-transform" />
          <div class="min-w-0 leading-tight">
            <div class="flex items-center gap-1.5">
              <span class="font-extrabold text-base sm:text-lg tracking-tight text-white">VnDriveZ</span>
              <span
                class="hidden sm:inline-flex px-1.5 py-0.5 rounded-md bg-cyan-400/20 border border-cyan-300/40 text-cyan-100 text-[9px] font-extrabold uppercase tracking-wider"
              >
                Mobility DX
              </span>
            </div>
            <div class="text-[10px] sm:text-[11px] text-blue-100/85 truncate max-w-[155px] sm:max-w-[230px]">
              {{ locale === 'ja' ? '法人運転手派遣・社用車DX' : locale === 'en' ? 'Corporate Chauffeur & Fleet DX' : 'Xe & Tài xế Doanh nghiệp' }}
            </div>
          </div>
        </a>

        <!-- Desktop Anchor Navigation -->
        <nav class="hidden xl:flex items-center gap-1 text-xs font-bold text-blue-100">
          <a
            v-for="link in navLinks"
            :key="link.href"
            :href="link.href"
            class="px-3 py-2 rounded-xl hover:text-white hover:bg-white/15 transition whitespace-nowrap"
          >
            {{ link.label }}
          </a>
        </nav>

        <!-- Right Controls: Language Switcher + Console / Quote CTAs + Mobile Hamburger -->
        <div class="flex items-center gap-2 shrink-0">
          <!-- Trilingual Switcher -->
          <div class="flex items-center gap-0.5 bg-blue-950/35 p-0.5 sm:p-1 rounded-xl border border-white/20">
            <button
              v-for="lang in (['vi', 'en', 'ja'] as const)"
              :key="lang"
              type="button"
              @click="switchLang(lang)"
              :class="[
                'px-2 sm:px-2.5 py-1 rounded-lg text-[11px] font-bold transition',
                locale === lang
                  ? 'bg-white text-blue-800 shadow-xs'
                  : 'text-blue-100 hover:text-white hover:bg-white/10'
              ]"
            >
              {{ lang === 'vi' ? 'VI' : lang === 'en' ? 'EN' : '日本語' }}
            </button>
          </div>

          <!-- Console Login / Open Dashboard (Desktop & Tablet) -->
          <NuxtLink
            :to="consoleTargetUrl"
            class="hidden md:inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-xs font-bold text-white transition"
          >
            <LayoutDashboard class="w-3.5 h-3.5 text-cyan-200" />
            <span>{{ isLoggedIn ? c.btnOpenDashboard : c.btnConsoleLogin }}</span>
          </NuxtLink>

          <!-- Primary Quote CTA (Desktop & Tablet) -->
          <a
            href="#contact"
            class="hidden sm:inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-white hover:bg-cyan-50 text-xs font-extrabold text-blue-800 shadow-md transition"
          >
            <span>{{ c.btnGetQuote }}</span>
            <ArrowRight class="w-3.5 h-3.5" />
          </a>

          <!-- Mobile / Tablet Menu Toggle Button -->
          <button
            type="button"
            @click="mobileMenuOpen = !mobileMenuOpen"
            class="xl:hidden inline-flex items-center justify-center w-9 h-9 rounded-xl bg-white/15 border border-white/25 text-white hover:bg-white/25 transition"
            aria-label="Toggle Menu"
          >
            <X v-if="mobileMenuOpen" class="w-5 h-5" />
            <Menu v-else class="w-5 h-5" />
          </button>
        </div>
      </div>

      <!-- Collapsible Royal-Blue Mobile & Tablet Navigation Drawer -->
      <div
        v-if="mobileMenuOpen"
        class="xl:hidden bg-blue-950 border-t border-blue-900/60 px-4 pt-3 pb-5 space-y-3 shadow-2xl"
      >
        <div class="grid grid-cols-2 sm:grid-cols-3 gap-1.5">
          <a
            v-for="link in navLinks"
            :key="link.href"
            :href="link.href"
            @click="mobileMenuOpen = false"
            class="px-3.5 py-2.5 rounded-xl bg-blue-900/45 hover:bg-blue-900/70 border border-white/15 text-xs font-bold text-white flex items-center justify-between"
          >
            <span>{{ link.label }}</span>
            <ChevronRight class="w-3.5 h-3.5 text-cyan-200" />
          </a>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-1">
          <NuxtLink
            :to="consoleTargetUrl"
            @click="mobileMenuOpen = false"
            class="flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-white/15 border border-white/25 text-xs font-bold text-white"
          >
            <LayoutDashboard class="w-4 h-4 text-cyan-200" />
            <span>{{ isLoggedIn ? c.btnOpenDashboard : c.btnConsoleLogin }}</span>
          </NuxtLink>

          <a
            href="#contact"
            @click="mobileMenuOpen = false"
            class="flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-white text-xs font-extrabold text-blue-800 shadow-md"
          >
            <span>{{ c.btnGetQuote }}</span>
            <ArrowRight class="w-4 h-4" />
          </a>
        </div>
      </div>
    </header>

    <!-- 1. VIBRANT ROYAL-OCEAN BLUE HERO SECTION (Bright, Colorful, High-Contrast — Zero Black!) -->
    <section
      id="top"
      class="relative bg-gradient-to-br from-slate-900 via-blue-900 to-indigo-950 text-white pt-10 pb-16 sm:pt-14 sm:pb-20 lg:pt-20 lg:pb-24 overflow-hidden"
    >
      <!-- Luminous Cyan & Sky Glows -->
      <div class="pointer-events-none absolute -top-32 -left-24 w-96 h-96 rounded-full bg-cyan-400/25 blur-3xl"></div>
      <div class="pointer-events-none absolute top-1/3 -right-28 w-[28rem] h-[28rem] rounded-full bg-sky-300/20 blur-3xl"></div>
      <div class="pointer-events-none absolute bottom-0 left-1/3 w-96 h-64 rounded-full bg-emerald-400/20 blur-3xl"></div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 relative z-10">
        <div class="grid grid-cols-1 lg:grid-cols-12 gap-10 items-center">
          <!-- Left Copy & KPIs (7 cols on Desktop) -->
          <div class="lg:col-span-7 space-y-6">
            <div
              class="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-white/15 border border-cyan-300/40 text-cyan-100 text-[11px] sm:text-xs font-extrabold tracking-wide backdrop-blur-xs"
            >
              <Sparkles class="w-3.5 h-3.5 text-amber-300 shrink-0" />
              <span>{{ c.heroBadge }}</span>
            </div>

            <h1 class="text-3xl sm:text-4xl lg:text-5xl font-black tracking-tight leading-[1.15]">
              <span class="block text-white">{{ c.heroTitle1 }}</span>
              <span class="block mt-1.5 bg-gradient-to-r from-cyan-200 via-sky-100 to-emerald-200 bg-clip-text text-transparent">
                {{ c.heroTitleHighlight }}
              </span>
            </h1>

            <p class="text-sm sm:text-base lg:text-[17px] text-blue-50/95 leading-relaxed max-w-2xl">
              {{ c.heroDesc }}
            </p>

            <!-- Hero Action Buttons -->
            <div class="flex flex-col sm:flex-row flex-wrap items-stretch sm:items-center gap-3 pt-1">
              <a
                href="#contact"
                class="inline-flex items-center justify-center gap-2 px-6 py-3.5 rounded-2xl bg-white hover:bg-cyan-50 text-blue-800 font-extrabold text-sm shadow-xl shadow-blue-950/20 transition"
              >
                <span>{{ c.heroCtaPrimary }}</span>
                <ArrowRight class="w-4 h-4" />
              </a>

              <a
                href="#ecosystem"
                class="inline-flex items-center justify-center gap-2 px-5 py-3.5 rounded-2xl bg-white/15 hover:bg-white/25 border border-white/30 text-white font-bold text-sm backdrop-blur-md transition"
              >
                <Layers class="w-4 h-4 text-cyan-200" />
                <span>{{ c.heroCtaSecondary }}</span>
              </a>

              <a
                :href="driverApkUrl"
                target="_blank"
                rel="noopener"
                class="inline-flex items-center justify-center gap-2 px-4 py-3.5 rounded-2xl bg-emerald-500 hover:bg-emerald-400 text-white font-extrabold text-xs sm:text-sm shadow-lg shadow-emerald-900/20 transition"
              >
                <Download class="w-4 h-4" />
                <span>{{ c.heroDownloadApk }}</span>
              </a>
            </div>

            <!-- 4 Trust KPI Cards -->
            <div class="grid grid-cols-2 sm:grid-cols-4 gap-3 pt-3">
              <div
                v-for="(stat, idx) in c.heroStats"
                :key="idx"
                class="p-3.5 rounded-2xl bg-white/14 border border-white/25 backdrop-blur-md"
              >
                <div class="text-lg sm:text-xl font-black text-white tracking-tight">{{ stat.value }}</div>
                <div class="text-[11px] sm:text-xs text-blue-100 mt-0.5 leading-snug">{{ stat.label }}</div>
              </div>
            </div>
          </div>

          <!-- Right Crisp White Live Dispatch & Telemetry Card on Royal Blue Hero (5 cols) -->
          <div class="lg:col-span-5">
            <div
              class="rounded-3xl bg-white text-slate-900 border border-blue-200/80 shadow-2xl shadow-blue-950/25 p-4 sm:p-5 space-y-3.5"
            >
              <!-- Top Live Status Header -->
              <div class="flex items-center justify-between gap-2 flex-wrap">
                <div class="inline-flex items-center gap-2 px-2.5 py-1 rounded-full bg-emerald-50 border border-emerald-200 text-emerald-700 text-[10px] font-extrabold tracking-wider">
                  <span class="w-2 h-2 rounded-full bg-emerald-500 animate-pulse"></span>
                  <span>{{ c.mockLiveTag }}</span>
                </div>
                <span class="text-[10px] font-mono font-bold text-blue-800">WS • S3 • GPS</span>
              </div>

              <!-- Executive Car Live Telemetry Card -->
              <div class="p-3.5 rounded-2xl bg-slate-50 border border-slate-200/90 space-y-3">
                <div class="flex items-start gap-3">
                  <BrandLogosSuite variant="driver" size-class="w-10 h-10 rounded-xl shrink-0 shadow-xs" />
                  <div class="min-w-0 flex-1">
                    <div class="text-xs sm:text-sm font-extrabold text-slate-900 truncate">{{ c.mockVehicleTitle }}</div>
                    <div class="text-[11px] text-slate-500 mt-0.5 leading-snug">{{ c.mockDriverSub }}</div>
                  </div>
                </div>

                <!-- Simulated Multi-Stop Route Strip -->
                <div class="px-3 py-2.5 rounded-xl bg-white border border-slate-200/90 space-y-2">
                  <div class="flex items-center justify-between text-[10px] font-bold text-blue-700">
                    <span>Keangnam Tower</span>
                    <span>→ Stop 1: KCN Bắc Thăng Long</span>
                    <span>→ Lotte</span>
                  </div>
                  <div class="w-full h-2 rounded-full bg-slate-100 overflow-hidden">
                    <div class="h-full w-2/3 rounded-full bg-gradient-to-r from-blue-800 via-blue-600 to-emerald-500"></div>
                  </div>
                </div>

                <div class="flex flex-wrap items-center gap-2">
                  <span class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-blue-50 border border-blue-200 text-blue-800 text-[11px] font-bold">
                    <Gauge class="w-3.5 h-3.5 text-blue-800" />
                    {{ c.mockKmBadge }}
                  </span>
                  <span class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-amber-50 border border-amber-200 text-amber-800 text-[11px] font-bold">
                    <ShieldCheck class="w-3.5 h-3.5 text-amber-600" />
                    {{ c.mockParkedBadge }}
                  </span>
                </div>
              </div>

              <!-- Auto-Translated Trilingual Chat Preview -->
              <div class="p-3.5 rounded-2xl bg-indigo-50/75 border border-indigo-200/90 space-y-2">
                <div class="flex items-center justify-between">
                  <span class="text-[11px] font-extrabold text-indigo-900 flex items-center gap-1.5">
                    <Languages class="w-3.5 h-3.5 text-indigo-600" />
                    {{ c.mockChatTitle }}
                  </span>
                  <span class="px-2 py-0.5 rounded bg-indigo-600 text-[10px] font-bold text-white">AI Realtime</span>
                </div>
                <div class="p-2.5 rounded-xl bg-white text-[11px] text-slate-700 leading-relaxed border border-slate-200/90">
                  {{ c.mockChatJa }}
                </div>
                <div class="p-2.5 rounded-xl bg-emerald-50 text-[11px] text-emerald-900 font-medium leading-relaxed border border-emerald-200">
                  {{ c.mockChatVi }}
                </div>
              </div>

              <!-- Sequential Shared-Pool Time-Slot Strip -->
              <div class="p-3.5 rounded-2xl bg-slate-50 border border-slate-200/90 space-y-2">
                <div class="text-[11px] font-bold text-slate-700 flex items-center gap-1.5">
                  <CalendarClock class="w-3.5 h-3.5 text-blue-800 shrink-0" />
                  <span class="truncate">{{ c.mockSlotsTitle }}</span>
                </div>
                <div class="grid grid-cols-3 gap-1.5 text-[10px] font-bold text-center">
                  <div class="py-1.5 px-2 rounded-lg bg-blue-100/80 border border-blue-200 text-blue-800">
                    08:00–09:00 • HR
                  </div>
                  <div class="py-1.5 px-2 rounded-lg bg-indigo-100/80 border border-indigo-200 text-indigo-800">
                    09:00–10:00 • Sales
                  </div>
                  <div class="py-1.5 px-2 rounded-lg bg-emerald-100/80 border border-emerald-300 text-emerald-800">
                    10:00–11:00 • OPEN
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 2. FOUR REASONS / CORE SERVICE PILLARS (#services) -->
    <section id="services" class="py-16 sm:py-20 lg:py-24 bg-slate-100/70 border-b border-slate-200/80">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="max-w-3xl mx-auto text-center space-y-3">
          <div class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-blue-100 border border-blue-200 text-blue-800 text-[11px] font-extrabold tracking-wider uppercase">
            {{ c.secServicesTag }}
          </div>
          <h2 class="text-2xl sm:text-3xl lg:text-4xl font-black text-slate-900 tracking-tight">
            {{ c.secServicesTitle }}
          </h2>
          <p class="text-sm sm:text-base text-slate-600 leading-relaxed">
            {{ c.secServicesSub }}
          </p>
        </div>

        <div class="mt-12 grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-5 sm:gap-6">
          <div
            v-for="(card, idx) in c.servicesCards"
            :key="idx"
            class="group rounded-3xl bg-white p-6 border border-slate-200 hover:border-blue-400 shadow-sm hover:shadow-xl hover:shadow-blue-900/8 transition-all duration-200 flex flex-col justify-between"
          >
            <div class="space-y-4">
              <div class="flex items-center justify-between gap-2">
                <div
                  :class="[
                    'w-12 h-12 rounded-2xl flex items-center justify-center shadow-sm',
                    idx === 0
                      ? 'bg-blue-800 text-white'
                      : idx === 1
                      ? 'bg-indigo-600 text-white'
                      : idx === 2
                      ? 'bg-emerald-600 text-white'
                      : 'bg-sky-600 text-white'
                  ]"
                >
                  <component :is="serviceIcons[idx]" class="w-6 h-6" />
                </div>
                <span class="px-2.5 py-1 rounded-full bg-blue-50 border border-blue-200 text-[10px] font-extrabold text-blue-700 tracking-wider">
                  {{ card.badge }}
                </span>
              </div>

              <h3 class="text-base sm:text-lg font-extrabold text-slate-900 leading-snug group-hover:text-blue-700 transition-colors">
                {{ card.title }}
              </h3>

              <p class="text-xs sm:text-sm text-slate-600 leading-relaxed">
                {{ card.desc }}
              </p>
            </div>

            <div class="pt-5 mt-5 border-t border-slate-100 flex items-center justify-between text-xs font-bold text-blue-800">
              <span>VnDriveZ Enterprise</span>
              <ArrowUpRight class="w-4 h-4 group-hover:translate-x-0.5 group-hover:-translate-y-0.5 transition-transform" />
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 3. SIDE-BY-SIDE DX COMPARISON (#comparison) -->
    <section id="comparison" class="py-16 sm:py-20 lg:py-24 bg-white border-b border-slate-200/80">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="max-w-3xl mx-auto text-center space-y-3">
          <div class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-indigo-100 border border-indigo-200 text-indigo-800 text-[11px] font-extrabold tracking-wider uppercase">
            {{ c.secCompTag }}
          </div>
          <h2 class="text-2xl sm:text-3xl lg:text-4xl font-black text-slate-900 tracking-tight">
            {{ c.secCompTitle }}
          </h2>
          <p class="text-sm sm:text-base text-slate-600 leading-relaxed">
            {{ c.secCompSub }}
          </p>
        </div>

        <!-- Desktop & Tablet Royal-Blue Header Comparison Table -->
        <div class="hidden md:block mt-12 rounded-3xl overflow-hidden border border-slate-200 bg-white shadow-xl shadow-blue-950/8">
          <div class="grid grid-cols-12 bg-gradient-to-r from-slate-900 via-blue-950 to-indigo-950 text-white text-xs sm:text-sm font-extrabold">
            <div class="col-span-3 px-6 py-4 flex items-center text-blue-100">
              {{ c.compColTopic }}
            </div>
            <div class="col-span-5 px-6 py-4 bg-emerald-600 flex items-center gap-2">
              <CheckCircle2 class="w-4 h-4 text-emerald-100 shrink-0" />
              <span>{{ c.compColVndz }}</span>
            </div>
            <div class="col-span-4 px-6 py-4 flex items-center gap-2 text-blue-100">
              <XCircle class="w-4 h-4 text-rose-300 shrink-0" />
              <span>{{ c.compColTrad }}</span>
            </div>
          </div>

          <div class="divide-y divide-slate-200/80">
            <div
              v-for="(row, idx) in c.compRows"
              :key="idx"
              class="grid grid-cols-12 items-stretch hover:bg-slate-50/80 transition"
            >
              <div class="col-span-3 px-6 py-5 font-extrabold text-sm text-slate-900 flex items-center bg-slate-50/80">
                {{ row.topic }}
              </div>
              <div class="col-span-5 px-6 py-5 bg-emerald-50/40 border-x border-emerald-100 text-xs sm:text-sm text-slate-800 font-medium leading-relaxed flex items-start gap-2.5">
                <CheckCircle2 class="w-4 h-4 text-emerald-600 shrink-0 mt-0.5" />
                <span>{{ row.vndz }}</span>
              </div>
              <div class="col-span-4 px-6 py-5 text-xs sm:text-sm text-slate-500 leading-relaxed flex items-start gap-2.5">
                <XCircle class="w-4 h-4 text-rose-400 shrink-0 mt-0.5" />
                <span>{{ row.trad }}</span>
              </div>
            </div>
          </div>
        </div>

        <!-- Mobile Stacked Comparison Cards -->
        <div class="md:hidden mt-8 space-y-4">
          <div
            v-for="(row, idx) in c.compRows"
            :key="idx"
            class="rounded-2xl bg-white border border-slate-200 shadow-sm overflow-hidden"
          >
            <div class="px-4 py-3 bg-gradient-to-r from-blue-900 to-indigo-950 text-white font-extrabold text-sm flex items-center justify-between">
              <span>{{ row.topic }}</span>
              <span class="text-[10px] font-mono text-cyan-200">0{{ idx + 1 }}</span>
            </div>
            <div class="p-4 space-y-3">
              <div class="p-3.5 rounded-xl bg-emerald-50/80 border border-emerald-200 space-y-1">
                <div class="text-[11px] font-extrabold text-emerald-800 flex items-center gap-1.5">
                  <CheckCircle2 class="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                  <span>{{ c.compColVndz }}</span>
                </div>
                <p class="text-xs text-slate-800 leading-relaxed font-medium">{{ row.vndz }}</p>
              </div>
              <div class="p-3.5 rounded-xl bg-slate-50 border border-slate-200/80 space-y-1">
                <div class="text-[11px] font-bold text-slate-500 flex items-center gap-1.5">
                  <XCircle class="w-3.5 h-3.5 text-rose-400 shrink-0" />
                  <span>{{ c.compColTrad }}</span>
                </div>
                <p class="text-xs text-slate-500 leading-relaxed">{{ row.trad }}</p>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 4. INTERACTIVE 4-TAB PRODUCT TOUR (#product-tour) -->
    <section id="product-tour" class="py-16 sm:py-20 lg:py-24 bg-slate-100/70 border-b border-slate-200/80">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="max-w-3xl mx-auto text-center space-y-3">
          <div class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-emerald-100 border border-emerald-200 text-emerald-800 text-[11px] font-extrabold tracking-wider uppercase">
            {{ c.secTourTag }}
          </div>
          <h2 class="text-2xl sm:text-3xl lg:text-4xl font-black text-slate-900 tracking-tight">
            {{ c.secTourTitle }}
          </h2>
          <p class="text-sm sm:text-base text-slate-600 leading-relaxed">
            {{ c.secTourSub }}
          </p>
        </div>

        <!-- 4 Responsive Module Selector Buttons -->
        <div class="mt-10 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-2.5 sm:gap-3">
          <button
            v-for="(tab, idx) in c.tourTabs"
            :key="tab.id"
            type="button"
            @click="activeTourIdx = idx"
            :class="[
              'p-3.5 sm:p-4 rounded-2xl border text-left transition-all flex items-center gap-3',
              activeTourIdx === idx
                ? 'bg-gradient-to-r from-blue-900 to-indigo-950 text-white border-blue-700 shadow-lg shadow-blue-700/20'
                : 'bg-white hover:bg-blue-50 text-slate-700 border-slate-200 shadow-2xs'
            ]"
          >
            <div
              :class="[
                'w-10 h-10 rounded-xl flex items-center justify-center shrink-0',
                activeTourIdx === idx ? 'bg-white/20 text-white' : 'bg-blue-50 text-blue-700 border border-blue-100'
              ]"
            >
              <component :is="tourIcons[idx]" class="w-5 h-5" />
            </div>
            <div class="min-w-0">
              <div :class="['text-[10px] font-extrabold uppercase tracking-wider', activeTourIdx === idx ? 'text-cyan-200' : 'text-slate-400']">
                0{{ idx + 1 }}
              </div>
              <div class="text-xs sm:text-sm font-extrabold truncate">{{ tab.badge }}</div>
            </div>
          </button>
        </div>

        <!-- Active Product Tour Vibrant Sapphire-Blue Split Card -->
        <div
          v-if="activeTour"
          class="mt-6 rounded-3xl bg-gradient-to-br from-slate-900 via-blue-900 to-indigo-950 text-white p-6 sm:p-8 lg:p-10 border border-blue-800/40 shadow-2xl shadow-blue-950/15"
        >
          <div class="grid grid-cols-1 lg:grid-cols-12 gap-8 items-center">
            <!-- Left Feature Details -->
            <div class="lg:col-span-6 space-y-5">
              <div class="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-white/15 border border-cyan-300/35 text-cyan-100 text-xs font-extrabold">
                <span>{{ activeTour.badge }}</span>
              </div>

              <h3 class="text-xl sm:text-2xl lg:text-3xl font-black leading-snug">
                {{ activeTour.title }}
              </h3>

              <p class="text-sm sm:text-base text-blue-50/95 leading-relaxed">
                {{ activeTour.desc }}
              </p>

              <ul class="space-y-3 pt-1">
                <li
                  v-for="(b, bIdx) in activeTour.bullets"
                  :key="bIdx"
                  class="flex items-start gap-2.5 text-xs sm:text-sm text-white font-medium"
                >
                  <CheckCircle2 class="w-4 h-4 text-emerald-300 shrink-0 mt-0.5" />
                  <span>{{ b }}</span>
                </li>
              </ul>

              <div class="pt-2 flex flex-wrap items-center gap-3">
                <span class="px-3.5 py-2 rounded-xl bg-white/15 border border-white/25 text-xs font-bold text-cyan-100">
                  ⚡ {{ activeTour.previewMetric }}
                </span>
              </div>
            </div>

            <!-- Right Dynamic Crisp White UI Preview Card (High Contrast on Sapphire Card) -->
            <div class="lg:col-span-6">
              <!-- Tab 0: Google-Calendar Dispatch & Shared Pool -->
              <div v-if="activeTour.id === 'dispatch'" class="rounded-2xl bg-white text-slate-900 border border-blue-200/80 shadow-xl p-4 sm:p-5 space-y-3.5">
                <div class="flex items-center justify-between flex-wrap gap-2">
                  <div class="text-xs font-extrabold text-slate-900 flex items-center gap-2">
                    <CalendarClock class="w-4 h-4 text-blue-800" />
                    <span>Google-Calendar Dispatch Matrix</span>
                  </div>
                  <div class="flex items-center gap-1 text-[10px] font-bold">
                    <span class="px-2 py-0.5 rounded bg-blue-800 text-white">Day</span>
                    <span class="px-2 py-0.5 rounded bg-slate-100 text-slate-600">Week</span>
                    <span class="px-2 py-0.5 rounded bg-slate-100 text-slate-600">Timeline</span>
                  </div>
                </div>

                <div class="space-y-2 text-xs">
                  <div class="p-3 rounded-xl bg-indigo-50 border-l-4 border-indigo-600 flex items-center justify-between gap-2">
                    <div class="min-w-0">
                      <div class="font-extrabold text-slate-900 truncate">07:30 – 17:30 • 30K-888.99 (Camry VIP)</div>
                      <div class="text-[11px] text-indigo-700 truncate">Dedicated CEO • Mon–Fri Recurrence (Skip Holidays)</div>
                    </div>
                    <span class="px-2 py-0.5 rounded bg-indigo-600 text-[10px] font-bold text-white shrink-0">FIXED 1-1</span>
                  </div>

                  <div class="p-3 rounded-xl bg-slate-50 border border-slate-200 space-y-2">
                    <div class="flex items-center justify-between text-[11px] font-bold text-blue-700">
                      <span>30H-777.55 • Innova Cross (Shared Pool)</span>
                      <span class="text-emerald-700">0 Overlaps</span>
                    </div>
                    <div class="grid grid-cols-1 sm:grid-cols-3 gap-1.5 text-[11px]">
                      <div class="p-2 rounded-lg bg-blue-100/80 border border-blue-200 text-blue-900 font-semibold">
                        08:00–09:00 • Ms. Lan
                      </div>
                      <div class="p-2 rounded-lg bg-purple-100/80 border border-purple-200 text-purple-900 font-semibold">
                        09:00–10:00 • Mr. Sato
                      </div>
                      <div class="p-2 rounded-lg bg-emerald-100/80 border border-emerald-300 text-emerald-900 font-bold">
                        10:00–11:00 • + Book
                      </div>
                    </div>
                  </div>

                  <div class="p-2.5 rounded-xl bg-amber-50 border border-amber-200 flex items-center justify-between text-[11px] text-amber-900">
                    <span>🔄 Backup Ready: 29A-999.12 + Spare Driver Tran Minh</span>
                    <span class="px-2 py-0.5 rounded bg-amber-500 text-white font-bold text-[10px]">1-TAP SWAP</span>
                  </div>
                </div>
              </div>

              <!-- Tab 1: Multi-Stop Smart Navigation -->
              <div v-else-if="activeTour.id === 'navigation'" class="rounded-2xl bg-white text-slate-900 border border-blue-200/80 shadow-xl p-4 sm:p-5 space-y-3.5">
                <div class="flex items-center justify-between gap-2">
                  <div class="text-xs font-extrabold text-slate-900 flex items-center gap-2">
                    <Navigation class="w-4 h-4 text-emerald-600" />
                    <span>Sequential Multi-Stop & Route Ranking</span>
                  </div>
                  <span class="px-2 py-0.5 rounded-full bg-emerald-100 text-emerald-800 text-[10px] font-bold">ON ROUTE</span>
                </div>

                <div class="grid grid-cols-4 gap-1.5 text-[10px] font-bold text-center">
                  <div class="p-2 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800">✓ Origin A</div>
                  <div class="p-2 rounded-xl bg-blue-800 text-white shadow-xs">→ Stop 1</div>
                  <div class="p-2 rounded-xl bg-slate-100 text-slate-600">Stop 2</div>
                  <div class="p-2 rounded-xl bg-slate-100 text-slate-600">Dest B</div>
                </div>

                <div class="space-y-2 text-xs">
                  <div class="p-3 rounded-xl bg-emerald-50 border border-emerald-300 flex items-center justify-between gap-2">
                    <div>
                      <div class="font-extrabold text-emerald-900">#1 Priority Route • 28 min (19.4 km)</div>
                      <div class="text-[11px] text-slate-600">Võ Chí Công Elevated — Clear traffic, zero flood risk</div>
                    </div>
                    <span class="px-2 py-1 rounded-lg bg-emerald-600 text-white font-black text-[10px] shrink-0">ACTIVE</span>
                  </div>
                  <div class="p-2.5 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between gap-2 text-slate-700">
                    <span class="text-[11px] font-medium">#2 Alternative • 33 min (Open-Meteo Flood & Jam Checked)</span>
                    <span class="text-[10px] font-mono font-bold text-blue-700">21.1 km</span>
                  </div>
                  <div class="p-2.5 rounded-xl bg-amber-50 border border-amber-200 text-[11px] text-amber-900 flex items-center justify-between">
                    <span>🛡️ Parked Watch Geofence (&lt;50m radius)</span>
                    <span class="font-extrabold">ARMED</span>
                  </div>
                </div>
              </div>

              <!-- Tab 2: GPS + S3 Selfie + Odometer & 1-Tap Approval -->
              <div v-else-if="activeTour.id === 'attendance'" class="rounded-2xl bg-white text-slate-900 border border-blue-200/80 shadow-xl p-4 sm:p-5 space-y-3.5">
                <div class="flex items-center justify-between gap-2">
                  <div class="text-xs font-extrabold text-slate-900 flex items-center gap-2">
                    <Camera class="w-4 h-4 text-blue-800" />
                    <span>S3 Selfie Clock-In & Dual Km Reconciliation</span>
                  </div>
                  <span class="px-2 py-0.5 rounded bg-sky-100 text-sky-800 text-[10px] font-bold">AWS S3</span>
                </div>

                <div class="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-xs">
                  <div class="p-3 rounded-xl bg-slate-50 border border-slate-200 space-y-1">
                    <div class="text-[10px] text-slate-500 uppercase font-bold">Start / End Odometer</div>
                    <div class="font-mono font-black text-base text-slate-900">48,210 → 48,253 km</div>
                    <div class="text-[11px] text-emerald-700 font-bold">✓ Delta 43.0 km ≈ 42.8 km GPS</div>
                  </div>
                  <div class="p-3 rounded-xl bg-slate-50 border border-slate-200 space-y-1">
                    <div class="text-[10px] text-slate-500 uppercase font-bold">Clock-In Verification</div>
                    <div class="font-bold text-slate-900">07:15 AM • 21.0285°N, 105.8542°E</div>
                    <div class="text-[11px] text-blue-700 font-semibold">📸 S3 Selfie & VETC Receipt Attached</div>
                  </div>
                </div>

                <div class="p-3.5 rounded-xl bg-indigo-50 border border-indigo-200 flex items-center justify-between gap-3 flex-wrap">
                  <div>
                    <div class="text-xs font-extrabold text-slate-900">OT Request: +1.5h Evening Client Dinner + 95,000₫ Toll</div>
                    <div class="text-[11px] text-indigo-700">Auto-calculated 150% weekday rate • Receipt verified</div>
                  </div>
                  <span class="px-3 py-1.5 rounded-xl bg-emerald-600 text-white font-black text-xs">✓ 1-Tap Approved</span>
                </div>
              </div>

              <!-- Tab 3: Auto-Translated 3-Language Chat -->
              <div v-else class="rounded-2xl bg-white text-slate-900 border border-blue-200/80 shadow-xl p-4 sm:p-5 space-y-3">
                <div class="flex items-center justify-between gap-2">
                  <div class="text-xs font-extrabold text-slate-900 flex items-center gap-2">
                    <MessageSquareText class="w-4 h-4 text-blue-800" />
                    <span>Trip #TRP-2089 • VI ⇄ EN ⇄ JA Chat</span>
                  </div>
                  <span class="px-2 py-0.5 rounded bg-emerald-100 text-emerald-800 text-[10px] font-bold">&lt;50ms WS</span>
                </div>

                <div class="space-y-2.5 text-xs">
                  <div class="p-3 rounded-2xl bg-blue-50 border border-blue-200 space-y-1">
                    <div class="text-[10px] font-bold text-blue-700">🇯🇵 Tanaka-san (JA → VI)</div>
                    <div class="text-slate-900 font-medium">ロビー北口の写真です。黒いスーツで待っています。</div>
                    <div class="text-emerald-700 text-[11px] font-semibold">→ Đây là ảnh sảnh Bắc. Tôi mặc vest đen đang đợi nhé.</div>
                    <div class="inline-flex items-center gap-1.5 px-2 py-1 rounded-lg bg-white border border-blue-200 text-[10px] text-blue-700 font-mono">
                      📎 s3://vndrivez-media/chat/north_lobby_gate.jpg
                    </div>
                  </div>

                  <div class="p-3 rounded-2xl bg-slate-50 border border-slate-200 space-y-1">
                    <div class="text-[10px] font-bold text-emerald-700">🇻🇳 TX Hùng (VI → JA / EN)</div>
                    <div class="text-slate-800">Dạ em đã thấy sảnh Bắc, xe tới trong 2 phút ạ!</div>
                    <div class="text-indigo-700 text-[11px] font-medium">→ 北口を確認しました。あと2分で到着いたします！</div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 5. 3-APP SEPARATED ECOSYSTEM SHOWCASE (#ecosystem — Rich Ocean-Indigo Gradient + Crisp White Cards) -->
    <section
      id="ecosystem"
      class="py-16 sm:py-20 lg:py-24 bg-gradient-to-br from-slate-900 via-blue-900 to-indigo-950 text-white"
    >
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="max-w-3xl mx-auto text-center space-y-3">
          <div class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-white/15 border border-cyan-300/35 text-cyan-100 text-[11px] font-extrabold tracking-wider uppercase">
            {{ c.secEcoTag }}
          </div>
          <h2 class="text-2xl sm:text-3xl lg:text-4xl font-black tracking-tight">
            {{ c.secEcoTitle }}
          </h2>
          <p class="text-sm sm:text-base text-blue-100 leading-relaxed">
            {{ c.secEcoSub }}
          </p>
        </div>

        <div class="mt-12 grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div
            v-for="app in c.ecoApps"
            :key="app.variant"
            class="rounded-3xl bg-white text-slate-900 border border-blue-200/80 p-6 sm:p-7 flex flex-col justify-between shadow-2xl shadow-blue-950/20 transition-all hover:-translate-y-0.5"
          >
            <div class="space-y-5">
              <div class="flex items-center gap-3.5">
                <BrandLogosSuite :variant="app.variant" size-class="w-14 h-14 rounded-2xl shadow-md" />
                <div class="min-w-0">
                  <div
                    :class="[
                      'text-[10px] font-extrabold uppercase tracking-wider',
                      app.variant === 'admin'
                        ? 'text-indigo-600'
                        : app.variant === 'driver'
                        ? 'text-emerald-600'
                        : 'text-blue-800'
                    ]"
                  >
                    {{ app.roleTag }}
                  </div>
                  <h3 class="text-xl font-black text-slate-900 tracking-tight mt-0.5">{{ app.name }}</h3>
                </div>
              </div>

              <p class="text-xs sm:text-sm text-slate-600 leading-relaxed">
                {{ app.desc }}
              </p>
            </div>

            <div class="pt-6 mt-6 border-t border-slate-100 flex flex-col sm:flex-row gap-2.5">
              <NuxtLink
                v-if="app.variant === 'admin'"
                :to="consoleTargetUrl"
                class="flex-1 inline-flex items-center justify-center gap-2 px-4 py-3 rounded-xl bg-indigo-600 hover:bg-indigo-500 text-white font-extrabold text-xs sm:text-sm shadow-md shadow-indigo-600/20 transition"
              >
                <span>{{ app.ctaPrimary }}</span>
                <ArrowUpRight class="w-4 h-4" />
              </NuxtLink>

              <template v-else-if="app.variant === 'driver'">
                <a
                  :href="driverWebUrl"
                  target="_blank"
                  rel="noopener"
                  class="flex-1 inline-flex items-center justify-center gap-1.5 px-4 py-3 rounded-xl bg-emerald-600 hover:bg-emerald-500 text-white font-extrabold text-xs sm:text-sm shadow-md shadow-emerald-600/20 transition"
                >
                  <span>{{ app.ctaPrimary }}</span>
                  <ArrowUpRight class="w-4 h-4" />
                </a>
                <a
                  :href="driverApkUrl"
                  target="_blank"
                  rel="noopener"
                  class="inline-flex items-center justify-center gap-1.5 px-3.5 py-3 rounded-xl bg-emerald-50 hover:bg-emerald-100 border border-emerald-200 text-emerald-800 font-bold text-xs transition"
                >
                  <Download class="w-3.5 h-3.5" />
                  <span>{{ app.ctaApk }}</span>
                </a>
              </template>

              <a
                v-else
                :href="customerWebUrl"
                target="_blank"
                rel="noopener"
                class="flex-1 inline-flex items-center justify-center gap-2 px-4 py-3 rounded-xl bg-blue-800 hover:bg-blue-500 text-white font-extrabold text-xs sm:text-sm shadow-md shadow-blue-600/20 transition"
              >
                <span>{{ app.ctaPrimary }}</span>
                <ArrowUpRight class="w-4 h-4" />
              </a>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 6. 5-STAGE CHAUFFEUR SCREENING & FAST ONBOARDING (#screening) -->
    <section id="screening" class="py-16 sm:py-20 lg:py-24 bg-white border-b border-slate-200/80">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 space-y-16">
        <div>
          <div class="max-w-3xl mx-auto text-center space-y-3">
            <div class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-amber-100 border border-amber-200 text-amber-900 text-[11px] font-extrabold tracking-wider uppercase">
              {{ c.secScreenTag }}
            </div>
            <h2 class="text-2xl sm:text-3xl lg:text-4xl font-black text-slate-900 tracking-tight">
              {{ c.secScreenTitle }}
            </h2>
            <p class="text-sm sm:text-base text-slate-600 leading-relaxed">
              {{ c.secScreenSub }}
            </p>
          </div>

          <div class="mt-12 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-4 sm:gap-5">
            <div
              v-for="(item, idx) in c.screenItems"
              :key="idx"
              class="rounded-3xl bg-slate-50 border border-slate-200/90 p-5 sm:p-6 space-y-3 hover:border-blue-400 hover:bg-white hover:shadow-lg transition"
            >
              <div class="flex items-center justify-between">
                <span class="text-2xl font-black bg-gradient-to-r from-blue-800 to-indigo-900 bg-clip-text text-transparent">
                  {{ item.num }}
                </span>
                <ShieldCheck class="w-5 h-5 text-emerald-600" />
              </div>
              <h3 class="text-sm sm:text-base font-extrabold text-slate-900 leading-snug">
                {{ item.title }}
              </h3>
              <p class="text-xs text-slate-600 leading-relaxed">
                {{ item.desc }}
              </p>
            </div>
          </div>
        </div>

        <!-- 4-Step Fast Onboarding Banner (Vibrant Royal/Sky Blue Gradient) -->
        <div class="rounded-3xl bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 text-white p-6 sm:p-8 lg:p-10 shadow-xl shadow-blue-700/15">
          <div class="text-center max-w-2xl mx-auto mb-8">
            <h3 class="text-xl sm:text-2xl font-black tracking-tight">{{ c.onboardTitle }}</h3>
          </div>

          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            <div
              v-for="(st, idx) in c.onboardSteps"
              :key="idx"
              class="p-5 rounded-2xl bg-white/15 backdrop-blur-xs border border-white/25 space-y-2"
            >
              <div class="inline-flex items-center px-2.5 py-0.5 rounded-md bg-white text-blue-800 text-[11px] font-extrabold">
                {{ st.step }}
              </div>
              <div class="text-sm sm:text-base font-extrabold text-white">{{ st.title }}</div>
              <p class="text-xs text-blue-50 leading-relaxed">{{ st.desc }}</p>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 7. INTERACTIVE FAQ ACCORDION (#faq) -->
    <section id="faq" class="py-16 sm:py-20 lg:py-24 bg-slate-100/70 border-b border-slate-200/80">
      <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="text-center space-y-3 mb-10">
          <div class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-blue-100 border border-blue-200 text-blue-800 text-[11px] font-extrabold tracking-wider uppercase">
            {{ c.secFaqTag }}
          </div>
          <h2 class="text-2xl sm:text-3xl lg:text-4xl font-black text-slate-900 tracking-tight">
            {{ c.secFaqTitle }}
          </h2>
        </div>

        <div class="space-y-3">
          <div
            v-for="(faq, idx) in c.faqs"
            :key="idx"
            class="rounded-2xl bg-white border border-slate-200 overflow-hidden shadow-xs"
          >
            <button
              type="button"
              @click="openFaqIdx = openFaqIdx === idx ? -1 : idx"
              class="w-full px-5 sm:px-6 py-4 sm:py-5 text-left flex items-center justify-between gap-4 hover:bg-blue-50/40 transition"
            >
              <span class="text-sm sm:text-base font-extrabold text-slate-900 leading-snug">{{ faq.q }}</span>
              <ChevronDown
                :class="[
                  'w-5 h-5 text-slate-500 shrink-0 transition-transform duration-200',
                  openFaqIdx === idx ? 'rotate-180 text-blue-800' : ''
                ]"
              />
            </button>
            <div
              v-if="openFaqIdx === idx"
              class="px-5 sm:px-6 pb-5 pt-1 text-xs sm:text-sm text-slate-600 leading-relaxed border-t border-slate-100"
            >
              {{ faq.a }}
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 8. CONSULTATION & DEMO QUOTE REQUEST FORM (#contact) -->
    <section id="contact" class="py-16 sm:py-20 lg:py-24 bg-white">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="grid grid-cols-1 lg:grid-cols-12 gap-10 items-start">
          <!-- Left Pitch & Regional Coverage -->
          <div class="lg:col-span-5 space-y-6">
            <div class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-indigo-100 border border-indigo-200 text-indigo-800 text-[11px] font-extrabold tracking-wider uppercase">
              {{ c.contactTag }}
            </div>
            <h2 class="text-2xl sm:text-3xl lg:text-4xl font-black text-slate-900 tracking-tight leading-tight">
              {{ c.contactTitle }}
            </h2>
            <p class="text-sm sm:text-base text-slate-600 leading-relaxed">
              {{ c.contactDesc }}
            </p>

            <!-- Service Coverage Hubs -->
            <div class="p-5 rounded-2xl bg-slate-50 border border-slate-200 space-y-3">
              <div class="text-xs font-extrabold text-slate-800 uppercase tracking-wider flex items-center gap-1.5">
                <MapPin class="w-4 h-4 text-blue-800" />
                <span>{{ locale === 'ja' ? '主要対応エリア' : locale === 'en' ? 'Active Service Hubs' : 'Khu vực vận hành trọng điểm' }}</span>
              </div>
              <div class="flex flex-wrap gap-2 text-xs font-bold text-slate-700">
                <span
                  v-for="hub in ['Hà Nội', 'Hải Phòng', 'Bắc Ninh', 'Vĩnh Phúc', 'TP. Hồ Chí Minh', 'Bình Dương', 'Đồng Nai', 'Đà Nẵng']"
                  :key="hub"
                  class="px-3 py-1.5 rounded-xl bg-white border border-slate-200 shadow-2xs"
                >
                  {{ hub }}
                </span>
              </div>
            </div>

            <!-- Direct Portal Shortcuts (Royal Blue Card) -->
            <div class="p-5 rounded-2xl bg-gradient-to-r from-blue-900 to-indigo-950 text-white space-y-3 shadow-md">
              <div class="text-xs font-extrabold text-cyan-200 uppercase tracking-wider">
                {{ locale === 'ja' ? '今すぐデモ画面にアクセス' : locale === 'en' ? 'Instant Live Demo Access' : 'Truy cập nhanh hệ thống Live Demo' }}
              </div>
              <div class="flex flex-wrap gap-2">
                <NuxtLink
                  :to="consoleTargetUrl"
                  class="px-3.5 py-2 rounded-xl bg-white text-blue-800 hover:bg-cyan-50 text-xs font-extrabold shadow-xs transition"
                >
                  VnDriveZ Admin
                </NuxtLink>
                <a
                  :href="driverWebUrl"
                  target="_blank"
                  rel="noopener"
                  class="px-3.5 py-2 rounded-xl bg-emerald-500 hover:bg-emerald-400 text-white text-xs font-extrabold shadow-xs transition"
                >
                  VnDriveZ Driver
                </a>
                <a
                  :href="customerWebUrl"
                  target="_blank"
                  rel="noopener"
                  class="px-3.5 py-2 rounded-xl bg-sky-500 hover:bg-sky-400 text-white text-xs font-extrabold shadow-xs transition"
                >
                  VnDriveZ Customer
                </a>
              </div>
            </div>
          </div>

          <!-- Right Interactive Form Card -->
          <div class="lg:col-span-7">
            <div class="rounded-3xl bg-slate-50 border border-slate-200 p-6 sm:p-8 shadow-xl shadow-blue-950/5">
              <div v-if="formSubmitted" class="py-8 text-center space-y-4">
                <div class="w-14 h-14 rounded-2xl bg-emerald-100 text-emerald-700 flex items-center justify-center mx-auto">
                  <CheckCircle2 class="w-8 h-8" />
                </div>
                <h3 class="text-xl font-black text-slate-900">{{ c.formSuccessTitle }}</h3>
                <p class="text-sm text-slate-600 max-w-lg mx-auto leading-relaxed">{{ c.formSuccessDesc }}</p>
                <div class="pt-2">
                  <button
                    type="button"
                    @click="resetLeadForm"
                    class="px-5 py-2.5 rounded-xl bg-blue-700 hover:bg-blue-800 text-white text-xs font-bold transition"
                  >
                    {{ locale === 'ja' ? '新しいお問い合わせを送る' : locale === 'en' ? 'Submit Another Inquiry' : 'Gửi yêu cầu tư vấn khác' }}
                  </button>
                </div>
              </div>

              <form v-else @submit.prevent="submitLeadForm" novalidate class="space-y-4">
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  <div>
                    <label class="block text-xs font-extrabold text-slate-700 mb-1.5">{{ c.formCompany }} <span class="text-rose-500">*</span></label>
                    <input
                      v-model="leadForm.company"
                      type="text"
                      @focusout="leadFv.touch('company')"
                      @keydown.enter="leadFv.onEnter('company', $event, submitLeadForm)"
                      :placeholder="c.formCompanyPh"
                      :class="['w-full px-3.5 py-2.5 rounded-xl bg-white border text-sm focus:outline-none focus:ring-2', leadFv.hasError('company') ? 'border-rose-500 ring-rose-500/20 bg-rose-50/30' : 'border-slate-300 focus:ring-blue-600']"
                    />
                    <p v-if="leadFv.errorOf('company')" class="text-[11px] font-semibold text-rose-600 mt-1">⚠ {{ leadFv.errorOf('company') }}</p>
                  </div>
                  <div>
                    <label class="block text-xs font-extrabold text-slate-700 mb-1.5">{{ c.formName }} <span class="text-rose-500">*</span></label>
                    <input
                      v-model="leadForm.name"
                      type="text"
                      @focusout="leadFv.touch('name')"
                      @keydown.enter="leadFv.onEnter('name', $event, submitLeadForm)"
                      :placeholder="c.formNamePh"
                      :class="['w-full px-3.5 py-2.5 rounded-xl bg-white border text-sm focus:outline-none focus:ring-2', leadFv.hasError('name') ? 'border-rose-500 ring-rose-500/20 bg-rose-50/30' : 'border-slate-300 focus:ring-blue-600']"
                    />
                    <p v-if="leadFv.errorOf('name')" class="text-[11px] font-semibold text-rose-600 mt-1">⚠ {{ leadFv.errorOf('name') }}</p>
                  </div>
                </div>

                <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  <div>
                    <label class="block text-xs font-extrabold text-slate-700 mb-1.5">{{ c.formContact }} <span class="text-rose-500">*</span></label>
                    <input
                      v-model="leadForm.contact"
                      type="text"
                      @focusout="leadFv.touch('contact')"
                      @keydown.enter="leadFv.onEnter('contact', $event, submitLeadForm)"
                      :placeholder="c.formContactPh"
                      :class="['w-full px-3.5 py-2.5 rounded-xl bg-white border text-sm focus:outline-none focus:ring-2', leadFv.hasError('contact') ? 'border-rose-500 ring-rose-500/20 bg-rose-50/30' : 'border-slate-300 focus:ring-blue-600']"
                    />
                    <p v-if="leadFv.errorOf('contact')" class="text-[11px] font-semibold text-rose-600 mt-1">⚠ {{ leadFv.errorOf('contact') }}</p>
                  </div>
                  <div>
                    <label class="block text-xs font-extrabold text-slate-700 mb-1.5">{{ c.formScale }}</label>
                    <select
                      v-model="leadForm.scaleIdx"
                      @change="leadFv.touch('scaleIdx')"
                      class="w-full px-3.5 py-2.5 rounded-xl bg-white border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-blue-600"
                    >
                      <option v-for="(opt, oIdx) in c.formScaleOpts" :key="oIdx" :value="oIdx">
                        {{ opt }}
                      </option>
                    </select>
                  </div>
                </div>

                <div>
                  <label class="block text-xs font-extrabold text-slate-700 mb-1.5">{{ c.formNote }}</label>
                  <textarea
                    v-model="leadForm.note"
                    rows="3"
                    :placeholder="c.formNotePh"
                    class="w-full px-3.5 py-2.5 rounded-xl bg-white border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-blue-600"
                  ></textarea>
                </div>

                <button
                  type="submit"
                  :disabled="leadSubmitting"
                  class="w-full py-3.5 px-6 rounded-2xl bg-gradient-to-r from-blue-900 to-indigo-950 hover:from-blue-600 hover:to-indigo-600 disabled:opacity-60 disabled:pointer-events-none text-white font-extrabold text-sm shadow-lg shadow-blue-700/20 flex items-center justify-center gap-2 transition"
                >
                  <Loader2 v-if="leadSubmitting" class="w-4 h-4 animate-spin" />
                  <Send v-else class="w-4 h-4" />
                  <span>{{ c.formSubmit }}</span>
                </button>
              </form>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 9. ROYAL OCEAN BLUE ENTERPRISE FOOTER (Cohesive Deep Blue, Zero Black!) -->
    <footer class="bg-gradient-to-r from-blue-900 via-indigo-900 to-blue-800 text-blue-100 border-t border-blue-700/60 py-10">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 space-y-8">
        <div class="flex flex-col md:flex-row items-start md:items-center justify-between gap-6">
          <div class="flex items-center gap-3">
            <BrandLogosSuite variant="admin" size-class="w-10 h-10 rounded-xl ring-1 ring-white/20" />
            <BrandLogosSuite variant="driver" size-class="w-10 h-10 rounded-xl ring-1 ring-white/20" />
            <BrandLogosSuite variant="customer" size-class="w-10 h-10 rounded-xl ring-1 ring-white/20" />
            <div class="pl-1">
              <div class="text-white font-extrabold text-base tracking-tight">VnDriveZ Ecosystem</div>
              <div class="text-xs text-blue-200">VnDriveZ Admin • VnDriveZ Driver • VnDriveZ Customer</div>
            </div>
          </div>

          <div class="flex flex-wrap items-center gap-4 text-xs font-bold text-blue-100">
            <a v-for="link in navLinks" :key="link.href" :href="link.href" class="hover:text-white transition">
              {{ link.label }}
            </a>
          </div>
        </div>

        <div class="pt-6 border-t border-blue-700/60 flex flex-col sm:flex-row items-center justify-between gap-3 text-xs text-blue-200">
          <div>{{ c.footerCopy }}</div>
          <div class="font-mono text-cyan-200/80">Rust Axum • Nuxt 3 • Flutter iOS/Android • AWS S3</div>
        </div>
      </div>
    </footer>

    <ToastContainer />
  </div>
</template>

<script setup lang="ts">
import {
  ArrowRight,
  ArrowUpRight,
  CalendarClock,
  Camera,
  Car,
  CheckCircle2,
  ChevronDown,
  ChevronRight,
  Download,
  Gauge,
  Languages,
  Layers,
  LayoutDashboard,
  Loader2,
  MapPin,
  Menu,
  MessageSquareText,
  Navigation,
  Send,
  ShieldCheck,
  Sparkles,
  Users,
  X,
  XCircle
} from 'lucide-vue-next'
import type { LocaleCode } from '~/utils/i18n'
import { landingContent } from '~/utils/landingContent'

definePageMeta({
  layout: false
})

const { locale, setLocale, accessToken, initFromStorage } = useAppState()
const toast = useToast()

const mobileMenuOpen = ref(false)
const activeTourIdx = ref(0)
const openFaqIdx = ref(0)
const formSubmitted = ref(false)
const hostName = ref('localhost')

const leadForm = reactive({
  company: '',
  name: '',
  contact: '',
  scaleIdx: 0,
  note: ''
})

const c = computed(() => landingContent[locale.value] || landingContent.vi)

useHead(() => ({
  title:
    locale.value === 'ja'
      ? 'VnDriveZ — 法人向け運転手派遣・社用車運行管理DXプラットフォーム'
      : locale.value === 'en'
      ? 'VnDriveZ — Enterprise Chauffeur & Fleet Dispatch Platform'
      : 'VnDriveZ — Nền tảng Điều phối Xe & Tài xế Doanh nghiệp'
}))

const isLoggedIn = computed(() => Boolean(accessToken.value))
const consoleTargetUrl = computed(() => (isLoggedIn.value ? '/' : '/auth/login'))

const driverWebUrl = computed(() => `http://${hostName.value}:3011`)
const driverApkUrl = computed(() => `http://${hostName.value}:3011/vndrivez-driver.apk`)
const customerWebUrl = computed(() => `http://${hostName.value}:3012`)

const navLinks = computed(() => [
  { href: '#services', label: c.value.navServices },
  { href: '#comparison', label: c.value.navComparison },
  { href: '#product-tour', label: c.value.navProductTour },
  { href: '#ecosystem', label: c.value.navEcosystem },
  { href: '#screening', label: c.value.navScreening },
  { href: '#faq', label: c.value.navFaq }
])

const serviceIcons = [Car, CalendarClock, Gauge, Users]
const tourIcons = [CalendarClock, Navigation, Camera, MessageSquareText]

const activeTour = computed(() => c.value.tourTabs?.[activeTourIdx.value] || c.value.tourTabs?.[0])

const switchLang = (lang: LocaleCode) => {
  setLocale(lang)
}

const leadSubmitting = ref(false)
const { reqText: reqLeadText, contactRule } = useFieldValidators()
const leadFv = useFormValidation(() => ({
  company: reqLeadText(leadForm.company, c.value.formCompany),
  name: reqLeadText(leadForm.name, c.value.formName),
  contact: contactRule(leadForm.contact, c.value.formContact, true)
}))

const submitLeadForm = () => {
  if (leadSubmitting.value) return
  if (!leadFv.validateAll()) return
  leadSubmitting.value = true
  setTimeout(() => {
    formSubmitted.value = true
    leadSubmitting.value = false
    toast.success(c.value.formSuccessTitle)
  }, 250)
}

const resetLeadForm = () => {
  leadForm.company = ''
  leadForm.name = ''
  leadForm.contact = ''
  leadForm.scaleIdx = 0
  leadForm.note = ''
  leadFv.reset()
  formSubmitted.value = false
}

onMounted(() => {
  initFromStorage()
  if (typeof window !== 'undefined' && window.location?.hostname) {
    hostName.value = window.location.hostname
  }
})
</script>
