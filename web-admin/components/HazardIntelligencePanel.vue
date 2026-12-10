<template>
  <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-4 sm:p-5 space-y-5">
    <!-- 1. Header & Sync Controls -->
    <div class="flex flex-col xl:flex-row xl:items-center justify-between gap-3.5 pb-3.5 border-b border-slate-100">
      <div class="space-y-1">
        <div class="flex flex-wrap items-center gap-2">
          <span class="px-2.5 py-0.5 rounded-full bg-blue-50 border border-blue-200 text-blue-700 text-[10px] font-extrabold uppercase tracking-wider">
            3rd-Party Intelligence
          </span>
          <h3 class="text-sm sm:text-base font-extrabold text-slate-900">
            {{ L.panelTitle }}
          </h3>
        </div>
        <p class="text-xs text-slate-500">
          {{ L.panelSub }}
        </p>
      </div>

      <div class="flex flex-wrap items-end gap-2 sm:gap-2.5">
        <!-- Region Filter -->
        <div class="w-[calc(50%-0.25rem)] sm:w-40">
          <label class="ui-filter-label">
            {{ locale === 'ja' ? '監視エリア' : locale === 'en' ? 'Region' : 'Khu vực giám sát' }}
          </label>
          <select
            v-model="selectedRegion"
            @change="reloadAnalyticsAndNotify"
            class="ui-filter-select"
          >
            <option value="ALL">{{ L.allRegions }}</option>
            <option value="HANOI">Hà Nội</option>
            <option value="HAIPHONG">Hải Phòng</option>
            <option value="BACNINH">Bắc Ninh</option>
            <option value="HCMC">TP. Hồ Chí Minh</option>
            <option value="DANANG">Đà Nẵng</option>
          </select>
        </div>

        <!-- Period Filter -->
        <div class="w-[calc(50%-0.25rem)] sm:w-32">
          <label class="ui-filter-label">
            {{ locale === 'ja' ? '集計期間' : locale === 'en' ? 'Period' : 'Chu kỳ thống kê' }}
          </label>
          <select
            v-model.number="selectedDays"
            @change="loadAnalytics"
            class="ui-filter-select"
          >
            <option :value="7">7 {{ L.daysUnit }}</option>
            <option :value="14">14 {{ L.daysUnit }}</option>
            <option :value="30">30 {{ L.daysUnit }}</option>
          </select>
        </div>

        <!-- Live Sync Button -->
        <button
          type="button"
          :disabled="syncing"
          @click="runLiveSync(false)"
          class="h-9 px-3.5 rounded-xl bg-blue-600 hover:bg-blue-700 disabled:opacity-60 text-white text-xs font-bold shadow-2xs transition inline-flex items-center gap-1.5"
        >
          <RefreshCw :class="['w-3.5 h-3.5', syncing ? 'animate-spin' : '']" />
          <span>{{ syncing ? L.syncingBtn : L.syncNowBtn }}</span>
        </button>

        <!-- Rain Drill Test Button -->
        <button
          type="button"
          :disabled="syncing"
          @click="runLiveSync(true)"
          class="h-9 px-3.5 rounded-xl bg-sky-50 hover:bg-sky-100 border border-sky-200 text-sky-800 text-xs font-bold transition inline-flex items-center gap-1.5"
          :title="L.rainDrillTip"
        >
          <CloudRain class="w-3.5 h-3.5 text-sky-600" />
          <span>{{ L.rainDrillBtn }}</span>
        </button>

        <!-- Manual Pin Button -->
        <button
          type="button"
          @click="showPinModal = true"
          class="h-9 px-3.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-800 text-xs font-bold transition inline-flex items-center gap-1"
        >
          <Plus class="w-3.5 h-3.5" />
          <span>{{ L.pinHazardBtn }}</span>
        </button>

        <!-- Provider Config Modal Button -->
        <button
          type="button"
          @click="openProviderModal"
          class="h-9 px-3.5 rounded-xl bg-indigo-50 hover:bg-indigo-100 border border-indigo-200 text-indigo-800 text-xs font-bold transition inline-flex items-center gap-1.5"
        >
          <Settings2 class="w-3.5 h-3.5 text-indigo-600" />
          <span>{{ L.configApiBtn }}</span>
        </button>
      </div>
    </div>

    <!-- 2. Live Open-Meteo Regional Weather & Hydrological Flood Risk Strip -->
    <div v-if="analytics.weather_hubs.length" class="space-y-2">
      <div class="flex items-center justify-between gap-2 flex-wrap">
        <div class="text-xs font-extrabold text-slate-800 flex items-center gap-1.5">
          <CloudRain class="w-4 h-4 text-sky-600" />
          <span>{{ L.weatherStripTitle }}</span>
        </div>
        <span class="text-[11px] text-slate-400 font-mono">
          Open-Meteo API • {{ fmtSyncTime(analytics.weather_hubs[0]?.updated_at) }}
        </span>
      </div>

      <div class="grid grid-cols-2 sm:grid-cols-3 xl:grid-cols-6 gap-2.5">
        <div
          v-for="hub in analytics.weather_hubs"
          :key="hub.region_code"
          @click="focusMap(hub.lat, hub.lng, regionLabel(hub), 12)"
          class="p-3 rounded-xl border border-slate-200/90 hover:border-sky-400 bg-slate-50/70 hover:bg-white cursor-pointer transition space-y-1.5"
        >
          <div class="flex items-center justify-between gap-1">
            <span class="font-extrabold text-xs text-slate-900 truncate">{{ regionLabel(hub) }}</span>
            <span
              :class="[
                'px-1.5 py-0.5 rounded text-[9.5px] font-extrabold shrink-0',
                hub.flood_risk_level === 'CRITICAL'
                  ? 'bg-rose-600 text-white'
                  : hub.flood_risk_level === 'WARNING'
                  ? 'bg-amber-500 text-white'
                  : hub.flood_risk_level === 'WATCH'
                  ? 'bg-sky-100 text-sky-800'
                  : 'bg-emerald-100 text-emerald-800'
              ]"
            >
              {{ riskBadgeText(hub.flood_risk_level) }}
            </span>
          </div>

          <div class="flex items-baseline justify-between">
            <span class="text-sm font-black text-slate-900">{{ hub.rain_1h_mm.toFixed(1) }} <span class="text-[10px] font-bold text-slate-500">mm/h</span></span>
            <span class="text-xs font-bold text-slate-600">{{ hub.temperature_c.toFixed(1) }}°C</span>
          </div>

          <div class="text-[10px] text-slate-500 flex items-center justify-between">
            <span>3h: <b class="text-slate-700">{{ hub.rain_3h_mm.toFixed(1) }}mm</b></span>
            <span>+3h: <b class="text-sky-700">{{ hub.forecast_next_3h_mm.toFixed(1) }}mm</b></span>
          </div>
        </div>
      </div>
    </div>

    <!-- 3. 4 Core Statistical KPI Cards -->
    <div class="grid grid-cols-2 lg:grid-cols-4 gap-3">
      <div class="p-3.5 rounded-2xl bg-rose-50/55 border border-rose-200/80 space-y-1">
        <div class="text-[11px] font-bold text-rose-800 flex items-center justify-between">
          <span>{{ L.kpiTrafficTitle }}</span>
          <span>🚦</span>
        </div>
        <div class="text-2xl font-black text-rose-700">{{ analytics.kpi.active_traffic_count }}</div>
        <div class="text-[11px] text-slate-600">
          {{ L.peakHourLabel }}: <b class="text-slate-900">{{ analytics.kpi.peak_hour_window }}</b>
        </div>
      </div>

      <div class="p-3.5 rounded-2xl bg-sky-50/65 border border-sky-200/80 space-y-1">
        <div class="text-[11px] font-bold text-sky-800 flex items-center justify-between">
          <span>{{ L.kpiFloodTitle }}</span>
          <span>🌊</span>
        </div>
        <div class="text-2xl font-black text-sky-700">{{ analytics.kpi.active_flood_count }}</div>
        <div class="text-[11px] text-slate-600">
          {{ L.narrowActiveLabel }}: <b class="text-amber-700">{{ analytics.kpi.active_narrow_count }}</b>
        </div>
      </div>

      <div class="p-3.5 rounded-2xl bg-emerald-50/60 border border-emerald-200/80 space-y-1">
        <div class="text-[11px] font-bold text-emerald-800 flex items-center justify-between">
          <span>{{ L.kpiThirdPartyShare }}</span>
          <ShieldCheck class="w-4 h-4 text-emerald-600" />
        </div>
        <div class="text-2xl font-black text-emerald-700">{{ analytics.kpi.third_party_share_pct }}%</div>
        <div class="text-[11px] text-slate-600">
          {{ L.driverShareSub }}: <b>{{ analytics.kpi.driver_report_share_pct }}%</b>
        </div>
      </div>

      <div class="p-3.5 rounded-2xl bg-indigo-50/60 border border-indigo-200/80 space-y-1">
        <div class="text-[11px] font-bold text-indigo-800 flex items-center justify-between">
          <span>{{ L.kpiConfidenceTitle }}</span>
          <BarChart3 class="w-4 h-4 text-indigo-600" />
        </div>
        <div class="text-2xl font-black text-indigo-700">{{ analytics.kpi.avg_active_confidence_pct }}%</div>
        <div class="text-[11px] text-slate-600">
          {{ analytics.kpi.total_observations }} {{ L.obsInPeriod }} ({{ selectedDays }}d)
        </div>
      </div>
    </div>

    <!-- 4. Statistical Tables & Charts: Top Hotspots + Source & Time-of-Day Breakdown -->
    <div class="grid grid-cols-1 xl:grid-cols-12 gap-5">
      <!-- Left 7 cols: Top Congestion & Flood Hotspots Ranking -->
      <div class="xl:col-span-7 rounded-2xl border border-slate-200/90 p-4 space-y-3">
        <div class="flex items-center justify-between gap-2">
          <h4 class="text-xs sm:text-sm font-extrabold text-slate-900">
            {{ L.topHotspotsTitle }} ({{ selectedDays }} {{ L.daysUnit }})
          </h4>
          <span class="text-[11px] text-slate-500 font-semibold">{{ L.clickToFlyHint }}</span>
        </div>

        <div class="overflow-x-auto">
          <table class="w-full text-xs text-left">
            <thead class="text-slate-500 font-bold border-b border-slate-200 text-[11px]">
              <tr>
                <th class="py-2 pr-2">{{ L.colCorridor }}</th>
                <th class="py-2 pr-2">{{ L.colType }}</th>
                <th class="py-2 pr-2">{{ L.colSource }}</th>
                <th class="py-2 pr-2 text-center">{{ L.colFreq }}</th>
                <th class="py-2 pr-2">{{ L.colImpact }}</th>
                <th class="py-2 text-right">{{ L.colMap }}</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-slate-100">
              <tr
                v-for="(hs, idx) in analytics.top_hotspots"
                :key="idx"
                class="hover:bg-slate-50/90 transition"
              >
                <td class="py-2.5 pr-2">
                  <div class="font-bold text-slate-900 flex items-center gap-1.5">
                    <span
                      v-if="hs.currently_active"
                      class="w-2 h-2 rounded-full bg-rose-500 animate-pulse shrink-0"
                      title="Active now"
                    ></span>
                    <span>{{ hs.corridor_name }}</span>
                  </div>
                  <div class="text-[10px] font-mono text-slate-400">{{ hs.region_code }} • {{ hs.avg_confidence_pct }}% conf</div>
                </td>
                <td class="py-2.5 pr-2">
                  <span
                    :class="[
                      'px-2 py-0.5 rounded-md text-[10px] font-extrabold whitespace-nowrap',
                      hs.hazard_type === 'FLOODING'
                        ? 'bg-sky-100 text-sky-800'
                        : hs.hazard_type === 'NARROW_DIFFICULT'
                        ? 'bg-amber-100 text-amber-800'
                        : 'bg-rose-100 text-rose-800'
                    ]"
                  >
                    {{ hs.hazard_type === 'FLOODING' ? '🌊 ' + L.typeFlood : hs.hazard_type === 'NARROW_DIFFICULT' ? '⚠️ ' + L.typeNarrow : '🚦 ' + L.typeJam }}
                  </span>
                </td>
                <td class="py-2.5 pr-2">
                  <span :class="['px-2 py-0.5 rounded text-[10px] font-bold whitespace-nowrap', sourceBadgeClass(hs.primary_source)]">
                    {{ sourceLabel(hs.primary_source) }}
                  </span>
                </td>
                <td class="py-2.5 pr-2 text-center font-mono font-extrabold text-slate-800">
                  {{ hs.total_occurrences }}x
                </td>
                <td class="py-2.5 pr-2 text-[11px]">
                  <div class="font-bold text-slate-800">+{{ hs.avg_delay_minutes }}p</div>
                  <div v-if="hs.max_water_cm" class="text-[10px] text-sky-700 font-semibold">~{{ hs.max_water_cm }}cm</div>
                  <div v-else-if="hs.min_speed_kmh" class="text-[10px] text-rose-700 font-semibold">{{ hs.min_speed_kmh.toFixed(0) }} km/h</div>
                </td>
                <td class="py-2.5 text-right">
                  <button
                    v-if="hs.lat && hs.lng"
                    type="button"
                    @click="focusMap(hs.lat, hs.lng, hs.corridor_name, 14)"
                    class="px-2 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-bold text-[10px] transition"
                  >
                    📍 Map
                  </button>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>

      <!-- Right 5 cols: Source Provenance Share + Peak Hour Distribution -->
      <div class="xl:col-span-5 space-y-4">
        <!-- Source Share -->
        <div class="rounded-2xl border border-slate-200/90 p-4 space-y-2.5">
          <h4 class="text-xs sm:text-sm font-extrabold text-slate-900">{{ L.sourceBreakdownTitle }}</h4>
          <div class="space-y-2">
            <div v-for="src in analytics.by_source" :key="src.source_provider" class="space-y-1">
              <div class="flex items-center justify-between text-[11px]">
                <span class="font-bold text-slate-800 flex items-center gap-1.5">
                  <span :class="['px-1.5 py-0.5 rounded text-[10px] font-bold', sourceBadgeClass(src.source_provider)]">
                    {{ sourceLabel(src.source_provider) }}
                  </span>
                  <span class="text-[10px] text-slate-400">({{ src.avg_confidence_pct }}% conf)</span>
                </span>
                <span class="font-mono font-bold text-slate-700">
                  {{ src.obs_count }} ({{ sharePct(src.obs_count) }}%)
                </span>
              </div>
              <div class="w-full h-2 rounded-full bg-slate-100 overflow-hidden">
                <div
                  :class="['h-full rounded-full', src.source_provider === 'DRIVER_REPORT' ? 'bg-slate-400' : 'bg-blue-600']"
                  :style="{ width: `${Math.max(4, sharePct(src.obs_count))}%` }"
                ></div>
              </div>
            </div>
          </div>
        </div>

        <!-- Hourly Distribution (VN Time) -->
        <div class="rounded-2xl border border-slate-200/90 p-4 space-y-2.5">
          <div class="flex items-center justify-between">
            <h4 class="text-xs sm:text-sm font-extrabold text-slate-900">{{ L.hourlyDistTitle }}</h4>
            <div class="flex items-center gap-2 text-[10px] font-bold">
              <span class="inline-flex items-center gap-1 text-rose-700"><span class="w-2 h-2 rounded-full bg-rose-500"></span>{{ L.typeJam }}</span>
              <span class="inline-flex items-center gap-1 text-sky-700"><span class="w-2 h-2 rounded-full bg-sky-500"></span>{{ L.typeFlood }}</span>
            </div>
          </div>

          <div class="space-y-2">
            <div v-for="slot in analytics.hourly_distribution" :key="slot.slot_order" class="space-y-1">
              <div class="flex items-center justify-between text-[11px]">
                <span class="font-mono font-bold text-slate-700">{{ slot.slot_label }}</span>
                <span class="text-[10.5px] font-semibold text-slate-600">
                  🚦 {{ slot.traffic_count }} • 🌊 {{ slot.flood_count }}
                </span>
              </div>
              <div class="w-full h-2.5 rounded-full bg-slate-100 overflow-hidden flex">
                <div
                  class="h-full bg-rose-500"
                  :style="{ width: `${slotBarPct(slot.traffic_count)}%` }"
                ></div>
                <div
                  class="h-full bg-sky-500"
                  :style="{ width: `${slotBarPct(slot.flood_count)}%` }"
                ></div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 5. Currently Active Map Hazards List with 1-Click Resolve ("Đã thông đường / Hết ngập") -->
    <div class="pt-3 border-t border-slate-100 space-y-2.5">
      <div class="flex items-center justify-between flex-wrap gap-2">
        <h4 class="text-xs sm:text-sm font-extrabold text-slate-900">
          {{ L.activeMapListTitle }} ({{ activeHazards.length }})
        </h4>
        <span class="text-[11px] text-slate-500">{{ L.activeMapListSub }}</span>
      </div>

      <div v-if="activeHazards.length === 0" class="p-4 rounded-xl bg-emerald-50/60 border border-emerald-200 text-xs font-semibold text-emerald-800">
        ✓ {{ L.allClearMsg }}
      </div>

      <div v-else class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-2.5">
        <div
          v-for="hz in activeHazards"
          :key="hz.id"
          class="p-3 rounded-xl border border-slate-200/90 bg-slate-50/60 hover:bg-white flex flex-col justify-between gap-2 transition"
        >
          <div class="space-y-1">
            <div class="flex items-center justify-between gap-1.5">
              <span :class="['px-2 py-0.5 rounded text-[10px] font-extrabold', sourceBadgeClass(hz.source_provider)]">
                {{ sourceLabel(hz.source_provider) }} • {{ hz.confidence_pct || 90 }}%
              </span>
              <span class="text-[10px] font-mono font-bold text-slate-500">+{{ Math.round(hz.penalty_minutes) }}p</span>
            </div>
            <div class="font-bold text-xs text-slate-900 leading-snug">
              {{ hz.hazard_type === 'FLOODING' ? '🌊' : hz.hazard_type === 'NARROW_DIFFICULT' ? '⚠️' : '🚦' }}
              {{ hazardTitle(hz) }}
            </div>
            <div class="text-[10.5px] text-slate-500 flex flex-wrap gap-2">
              <span v-if="hz.current_speed_kmh">⚡ {{ hz.current_speed_kmh.toFixed(1) }} km/h</span>
              <span v-if="hz.estimated_water_cm">💧 ~{{ hz.estimated_water_cm.toFixed(0) }} cm</span>
              <span v-if="hz.rain_mm_1h">🌧️ {{ hz.rain_mm_1h.toFixed(1) }} mm/h</span>
            </div>
          </div>

          <div class="flex items-center justify-between gap-2 pt-1.5 border-t border-slate-200/70">
            <button
              type="button"
              @click="focusMap(hz.lat, hz.lng, hazardTitle(hz), 14)"
              class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-bold text-[11px] transition"
            >
              📍 {{ L.btnFocusMap }}
            </button>
            <button
              v-if="hz.source_provider !== 'OSM_ROAD_GEOMETRY'"
              type="button"
              @click="resolveHazard(hz.id)"
              class="px-2.5 py-1 rounded-lg bg-emerald-50 hover:bg-emerald-100 text-emerald-800 border border-emerald-200 font-bold text-[11px] transition"
            >
              ✓ {{ L.btnMarkClear }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Modal 1: Configure 3rd-Party Providers (Open-Meteo, TomTom Traffic API, HERE Traffic API) -->
    <UiModal v-model="showProviderModal" :title="L.providerModalTitle" max-width="lg">
      <div class="space-y-4 text-xs">
        <p class="text-slate-600 leading-relaxed">{{ L.providerModalDesc }}</p>

        <div class="space-y-3">
          <div
            v-for="p in analytics.providers"
            :key="p.provider_code"
            class="p-3.5 rounded-2xl border border-slate-200 bg-slate-50/70 space-y-2.5"
          >
            <div class="flex items-start justify-between gap-2">
              <div>
                <div class="font-extrabold text-slate-900 text-xs sm:text-sm">{{ p.display_name }}</div>
                <div class="text-[11px] text-slate-500 mt-0.5">{{ p.last_message }}</div>
              </div>
              <span
                :class="[
                  'px-2 py-0.5 rounded-full text-[10px] font-extrabold shrink-0',
                  p.last_status === 'ACTIVE'
                    ? 'bg-emerald-100 text-emerald-800'
                    : p.last_status === 'AWAITING_API_KEY'
                    ? 'bg-amber-100 text-amber-800'
                    : 'bg-slate-200 text-slate-700'
                ]"
              >
                {{ p.last_status }}
              </span>
            </div>

            <div v-if="p.requires_api_key" class="flex flex-col sm:flex-row gap-2">
              <input
                v-model="providerKeyInputs[p.provider_code]"
                type="password"
                :placeholder="p.has_api_key ? `${L.savedKeyLabel}: ${p.api_key_masked}` : `Paste ${p.provider_code} API Key...`"
                class="ui-input flex-1 font-mono text-xs"
              />
              <button
                type="button"
                :disabled="savingProviderCode === p.provider_code"
                @click="saveProviderKey(p.provider_code)"
                class="min-w-[132px] px-3.5 py-2 rounded-xl bg-blue-600 hover:bg-blue-700 disabled:opacity-60 disabled:pointer-events-none text-white font-bold text-xs shrink-0 inline-flex items-center justify-center gap-1.5 transition"
              >
                <Loader2 v-if="savingProviderCode === p.provider_code" class="w-3.5 h-3.5 animate-spin" />
                <span>{{ L.saveAndSyncBtn }}</span>
              </button>
            </div>
          </div>
        </div>
      </div>
    </UiModal>

    <!-- Modal 2: Dispatcher Pin New Hazard -->
    <UiModal v-model="showPinModal" :title="L.pinModalTitle" max-width="md">
      <form @submit.prevent="submitPinHazard" novalidate class="space-y-3.5 text-xs">
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <UiField :label="L.colType" required :error="pinFv.errorOf('hazard_type')">
            <select
              v-model="pinForm.hazard_type"
              @change="pinFv.touch('hazard_type')"
              @focusout="pinFv.touch('hazard_type')"
              :class="['ui-input', pinFv.hasError('hazard_type') ? 'ui-input-error' : '']"
            >
              <option value="TRAFFIC_JAM">🚦 {{ L.typeJam }}</option>
              <option value="FLOODING">🌊 {{ L.typeFlood }}</option>
              <option value="NARROW_DIFFICULT">⚠️ {{ L.typeNarrow }}</option>
            </select>
          </UiField>
          <UiField label="Severity" required :error="pinFv.errorOf('severity')">
            <select
              v-model="pinForm.severity"
              @change="pinFv.touch('severity')"
              @focusout="pinFv.touch('severity')"
              :class="['ui-input', pinFv.hasError('severity') ? 'ui-input-error' : '']"
            >
              <option value="HIGH">HIGH</option>
              <option value="WARNING">WARNING</option>
            </select>
          </UiField>
        </div>

        <UiField :label="L.colCorridor" required :error="pinFv.errorOf('title')">
          <input
            v-model="pinForm.title"
            @focusout="pinFv.touch('title')"
            @keydown.enter="pinFv.onEnter('title', $event, submitPinHazard)"
            placeholder="VD: Ngập cục bộ Ngã tư Thái Hà – Chùa Bộc"
            :class="['ui-input', pinFv.hasError('title') ? 'ui-input-error' : '']"
          />
        </UiField>

        <div class="grid grid-cols-2 gap-3">
          <UiField label="Latitude" required :error="pinFv.errorOf('lat')">
            <input
              v-model.number="pinForm.lat"
              type="number"
              step="0.0001"
              @focusout="pinFv.touch('lat')"
              @change="pinFv.touch('lat')"
              @keydown.enter="pinFv.onEnter('lat', $event, submitPinHazard)"
              :class="['ui-input font-mono', pinFv.hasError('lat') ? 'ui-input-error' : '']"
            />
          </UiField>
          <UiField label="Longitude" required :error="pinFv.errorOf('lng')">
            <input
              v-model.number="pinForm.lng"
              type="number"
              step="0.0001"
              @focusout="pinFv.touch('lng')"
              @change="pinFv.touch('lng')"
              @keydown.enter="pinFv.onEnter('lng', $event, submitPinHazard)"
              :class="['ui-input font-mono', pinFv.hasError('lng') ? 'ui-input-error' : '']"
            />
          </UiField>
        </div>

        <div class="flex justify-end gap-2 pt-2">
          <button type="button" :disabled="pinSubmitting" @click="showPinModal = false" class="ui-btn-secondary">{{ t('cancelBtn') }}</button>
          <button type="submit" :disabled="pinSubmitting" class="ui-btn-primary">
            <Loader2 v-if="pinSubmitting" class="w-3.5 h-3.5 animate-spin" />
            <span>{{ L.pinHazardBtn }}</span>
          </button>
        </div>
      </form>
    </UiModal>
  </div>
</template>

<script setup lang="ts">
import { BarChart3, CloudRain, Loader2, Plus, RefreshCw, Settings2, ShieldCheck } from 'lucide-vue-next'

const props = defineProps<{
  activeHazards: any[]
  defaultLat?: number
  defaultLng?: number
}>()

const emit = defineEmits<{
  (e: 'refresh-hazards'): void
  (e: 'focus-coord', payload: { lat: number; lng: number; label: string; zoom?: number }): void
}>()

const { locale, apiFetch, t } = useAppState()
const toast = useToast()

const selectedRegion = ref('ALL')
const selectedDays = ref(14)
const syncing = ref(false)
const showProviderModal = ref(false)
const showPinModal = ref(false)
const pinSubmitting = ref(false)
const savingProviderCode = ref<string | null>(null)
const providerKeyInputs = reactive<Record<string, string>>({
  TOMTOM_TRAFFIC: '',
  HERE_TRAFFIC: ''
})

const pinForm = reactive({
  hazard_type: 'FLOODING',
  severity: 'HIGH',
  title: '',
  lat: 21.0195,
  lng: 105.7830
})

const analytics = reactive<{
  kpi: Record<string, any>
  weather_hubs: any[]
  providers: any[]
  by_source: any[]
  top_hotspots: any[]
  hourly_distribution: any[]
}>({
  kpi: {
    active_traffic_count: 0,
    active_flood_count: 0,
    active_narrow_count: 0,
    avg_active_confidence_pct: 94,
    total_observations: 0,
    third_party_share_pct: 92,
    driver_report_share_pct: 8,
    peak_hour_window: '16:00–19:30'
  },
  weather_hubs: [],
  providers: [],
  by_source: [],
  top_hotspots: [],
  hourly_distribution: []
})

const L = computed(() => {
  if (locale.value === 'ja') {
    return {
      panelTitle: '外部API連携 渋滞・冠水リアルタイム統計センター',
      panelSub: 'Open-Meteo気象API・TomTom/HERE交通情報・自動GPS低速検知を5分周期で自動統合（ドライバー報告への依存を解消）',
      allRegions: '全エリア',
      daysUnit: '日間',
      syncNowBtn: '外部API今すぐ同期',
      syncingBtn: '同期中...',
      rainDrillBtn: '大雨冠水テスト (42mm/h)',
      rainDrillTip: '大雨シナリオをシミュレーションし、低地冠水アラートと自動迂回ルートを検証します',
      pinHazardBtn: '手動ピン登録',
      configApiBtn: '外部API設定',
      weatherStripTitle: 'エリア別リアルタイム降雨量＆冠水リスク（Open-Meteo API連動）',
      kpiTrafficTitle: '現在発生中の渋滞区間',
      peakHourLabel: 'ピーク時間帯',
      kpiFloodTitle: '現在発生中の冠水警戒',
      narrowActiveLabel: '狭路注意区間',
      kpiThirdPartyShare: '外部API＆自動検知比率',
      driverShareSub: '運転手手動報告',
      kpiConfidenceTitle: 'データ平均信頼度',
      obsInPeriod: '件の記録',
      topHotspotsTitle: '渋滞・冠水ホットスポット上位ランキング',
      clickToFlyHint: '📍をクリックで地図移動',
      colCorridor: '路線・区間名',
      colType: '種別',
      colSource: '情報ソース',
      colFreq: '発生回数',
      colImpact: '遅延・水位',
      colMap: '地図',
      typeFlood: '冠水',
      typeJam: '渋滞',
      typeNarrow: '狭路',
      sourceBreakdownTitle: 'データソース別割合＆信頼度',
      hourlyDistTitle: '時間帯別の発生分布（ベトナム時間）',
      activeMapListTitle: '現在マップ上で有効な規制・警戒ポイント',
      activeMapListSub: '解消済みのポイントはワンクリックで解除できます',
      allClearMsg: '現在アクティブな冠水・渋滞アラートはありません（全ルート順調）',
      btnFocusMap: '地図表示',
      btnMarkClear: '解消済みにする',
      providerModalTitle: '外部データプロバイダー連携設定（5分自動同期）',
      providerModalDesc: 'Open-Meteoおよび自動GPSプローブはキー不要で稼働中です。TomTomまたはHEREの無料APIキーを入力すると都市全体の渋滞イベントを直接取得します。',
      savedKeyLabel: '設定済キー',
      saveAndSyncBtn: '保存して同期',
      pinModalTitle: '配車デスクから冠水・渋滞ポイントを登録'
    }
  }
  if (locale.value === 'en') {
    return {
      panelTitle: '3rd-Party Traffic Congestion & Urban Flood Intelligence',
      panelSub: 'Automated 5-minute sync via Open-Meteo Hydrology, TomTom/HERE Traffic APIs & Fleet GPS Probes — stable without relying on driver reports',
      allRegions: 'All Hubs',
      daysUnit: 'days',
      syncNowBtn: 'Sync Live APIs',
      syncingBtn: 'Syncing...',
      rainDrillBtn: 'Heavy Rain Drill (42mm/h)',
      rainDrillTip: 'Simulate a 42mm/h storm to test automatic flood basin activation & route re-ranking',
      pinHazardBtn: 'Pin Hazard',
      configApiBtn: '3rd-Party APIs',
      weatherStripTitle: 'Live Regional Rainfall & Hydrological Flood Risk (Open-Meteo API)',
      kpiTrafficTitle: 'Active Traffic Bottlenecks',
      peakHourLabel: 'Peak window',
      kpiFloodTitle: 'Active Flood Warnings',
      narrowActiveLabel: 'Narrow road zones',
      kpiThirdPartyShare: '3rd-Party & Auto Share',
      driverShareSub: 'Driver reports',
      kpiConfidenceTitle: 'Avg Data Confidence',
      obsInPeriod: 'logged events',
      topHotspotsTitle: 'Top Recurring Congestion & Flood Corridors',
      clickToFlyHint: 'Click 📍 to fly map',
      colCorridor: 'Corridor / Basin',
      colType: 'Type',
      colSource: 'Primary Source',
      colFreq: 'Count',
      colImpact: 'Delay / Level',
      colMap: 'Map',
      typeFlood: 'Flooding',
      typeJam: 'Congestion',
      typeNarrow: 'Narrow',
      sourceBreakdownTitle: 'Observations by Data Provider',
      hourlyDistTitle: 'Time-of-Day Distribution (VN Time)',
      activeMapListTitle: 'Currently Active Map Hazard Zones',
      activeMapListSub: 'Dispatchers can clear resolved incidents in 1 click',
      allClearMsg: 'No active flood or major congestion warnings right now.',
      btnFocusMap: 'Locate',
      btnMarkClear: 'Mark Cleared',
      providerModalTitle: '3rd-Party Traffic & Weather API Connectors',
      providerModalDesc: 'Open-Meteo Hydrology and Auto-GPS Telemetry run out-of-the-box with zero API key. Add your free TomTom or HERE API key anytime for city-wide incident feeds.',
      savedKeyLabel: 'Saved Key',
      saveAndSyncBtn: 'Save & Sync',
      pinModalTitle: 'Pin Verified Flood / Congestion Zone'
    }
  }
  return {
    panelTitle: 'Thống kê & Đồng bộ Ngập úng / Ùn tắc từ Bên thứ 3',
    panelSub: 'Tự động đồng bộ mỗi 5 phút từ Open-Meteo Khí tượng, TomTom/HERE Traffic API & Vận tốc GPS Đội xe — ổn định khách quan không phụ thuộc tài xế báo về',
    allRegions: 'Tất cả khu vực',
    daysUnit: 'ngày',
    syncNowBtn: 'Đồng bộ API Thực tế',
    syncingBtn: 'Đang đồng bộ...',
    rainDrillBtn: 'Thử Kịch bản Mưa lớn (42mm/h)',
    rainDrillTip: 'Mô phỏng mưa lớn 42mm/h để kiểm thử tự động bật các điểm ngập trũng và đổi lộ trình tránh ngập; bấm Đồng bộ API Thực tế để về thời tiết hiện tại',
    pinHazardBtn: 'Ghim điểm mới',
    configApiBtn: 'Cấu hình API Bên thứ 3',
    weatherStripTitle: 'Lượng mưa & Nguy cơ Ngập úng Thời gian thực theo Vùng (Open-Meteo API)',
    kpiTrafficTitle: 'Điểm Ùn tắc Đang diễn ra',
    peakHourLabel: 'Khung cao điểm',
    kpiFloodTitle: 'Điểm Ngập / Cảnh báo Ngập',
    narrowActiveLabel: 'Đường hẹp theo dõi',
    kpiThirdPartyShare: 'Tỷ trọng Bên thứ 3 & Tự động',
    driverShareSub: 'Lái xe báo về chỉ chiếm',
    kpiConfidenceTitle: 'Độ tin cậy Dữ liệu TB',
    obsInPeriod: 'lượt ghi nhận',
    topHotspotsTitle: 'Bảng xếp hạng Tuyến đường / Điểm nóng Ngập & Tắc',
    clickToFlyHint: 'Bấm 📍 để xem trên bản đồ',
    colCorridor: 'Tuyến đường / Lưu vực',
    colType: 'Phân loại',
    colSource: 'Nguồn dữ liệu',
    colFreq: 'Tần suất',
    colImpact: 'Trễ / Mực nước',
    colMap: 'Bản đồ',
    typeFlood: 'Ngập úng',
    typeJam: 'Ùn tắc',
    typeNarrow: 'Đường hẹp',
    sourceBreakdownTitle: 'Tỷ trọng & Độ tin cậy theo Nguồn thu thập',
    hourlyDistTitle: 'Thống kê Mật độ theo Khung giờ trong ngày',
    activeMapListTitle: 'Các điểm Ngập / Ùn tắc đang kích hoạt trên Bản đồ',
    activeMapListSub: 'Tự động tắt khi hết mưa/hết giờ cao điểm hoặc Điều phối bấm Đã thông đường',
    allClearMsg: 'Hiện tại thời tiết khô ráo & ngoài khung kẹt xe — không có cảnh báo ngập/tắc nghiêm trọng.',
    btnFocusMap: 'Xem vị trí',
    btnMarkClear: 'Đã thông / Hết ngập',
    providerModalTitle: 'Kết nối Nguồn Dữ liệu Giao thông & Ngập úng Bên thứ 3',
    providerModalDesc: 'Open-Meteo (Lượng mưa & Thủy văn ngập đô thị) và Auto-GPS Telemetry hoạt động tự động 100% không cần Key. Bạn có thể dán thêm API Key miễn phí của TomTom hoặc HERE để kéo trực tiếp toàn bộ sự cố kẹt xe toàn thành phố.',
    savedKeyLabel: 'Đã lưu Key',
    saveAndSyncBtn: 'Lưu & Đồng bộ',
    pinModalTitle: 'Điều phối viên ghim điểm Ngập / Ùn tắc xác thực'
  }
})

const regionLabel = (hub: any) =>
  locale.value === 'ja' ? hub.region_name_ja : locale.value === 'en' ? hub.region_name_en : hub.region_name_vi

const hazardTitle = (hz: any) =>
  locale.value === 'ja' ? hz.title_ja : locale.value === 'en' ? hz.title_en : hz.title_vi

const riskBadgeText = (lvl: string) => {
  if (locale.value === 'ja') {
    return lvl === 'CRITICAL' ? '冠水危険' : lvl === 'WARNING' ? '冠水警戒' : lvl === 'WATCH' ? '降雨注意' : '平常(乾燥)'
  }
  if (locale.value === 'en') {
    return lvl === 'CRITICAL' ? 'CRITICAL' : lvl === 'WARNING' ? 'FLOOD WARN' : lvl === 'WATCH' ? 'RAIN WATCH' : 'DRY / SAFE'
  }
  return lvl === 'CRITICAL' ? 'NGẬP NẶNG' : lvl === 'WARNING' ? 'CẢNH BÁO NGẬP' : lvl === 'WATCH' ? 'CÓ MƯA' : 'KHÔ RÁO'
}

const sourceLabel = (src: string) => {
  switch (src) {
    case 'OPEN_METEO_HYDRO':
      return 'Open-Meteo Hydro'
    case 'TOMTOM_TRAFFIC':
      return 'TomTom Traffic'
    case 'HERE_TRAFFIC':
      return 'HERE Traffic v7'
    case 'FLEET_TELEMETRY_AUTO':
      return 'Auto-GPS Probe'
    case 'URBAN_FLOW_MODEL':
      return locale.value === 'en' ? 'Urban Flow Model' : locale.value === 'ja' ? '都市交通流モデル' : 'Lưu lượng Đô thị'
    case 'OSM_ROAD_GEOMETRY':
      return 'OpenStreetMap'
    case 'DISPATCHER_PIN':
      return locale.value === 'en' ? 'Dispatcher Verified' : locale.value === 'ja' ? '配車デスク確認' : 'Điều phối xác thực'
    default:
      return locale.value === 'en' ? 'Driver Report' : locale.value === 'ja' ? '運転手報告' : 'Lái xe báo cáo'
  }
}

const sourceBadgeClass = (src: string) => {
  switch (src) {
    case 'OPEN_METEO_HYDRO':
      return 'bg-sky-100 text-sky-800'
    case 'TOMTOM_TRAFFIC':
    case 'HERE_TRAFFIC':
      return 'bg-indigo-100 text-indigo-800'
    case 'FLEET_TELEMETRY_AUTO':
    case 'URBAN_FLOW_MODEL':
      return 'bg-emerald-100 text-emerald-800'
    case 'OSM_ROAD_GEOMETRY':
      return 'bg-amber-100 text-amber-800'
    default:
      return 'bg-slate-200 text-slate-700'
  }
}

const sharePct = (cnt: number) => {
  const tot = Number(analytics.kpi.total_observations || 0)
  if (tot <= 0) return 0
  return Math.round((cnt / tot) * 1000) / 10
}

const maxSlotTotal = computed(() => {
  let m = 1
  for (const s of analytics.hourly_distribution) {
    m = Math.max(m, Number(s.traffic_count || 0) + Number(s.flood_count || 0))
  }
  return m
})

const slotBarPct = (val: number) => Math.round((Number(val || 0) / maxSlotTotal.value) * 100)

const fmtSyncTime = (iso?: string) => {
  if (!iso) return ''
  try {
    return new Date(iso).toLocaleTimeString()
  } catch {
    return ''
  }
}

const focusMap = (lat: number, lng: number, label: string, zoom = 14) => {
  emit('focus-coord', { lat, lng, label, zoom })
}

const loadAnalytics = async () => {
  try {
    const res = await apiFetch(
      `/fleet/road-hazards/analytics?days=${selectedDays.value}&region=${encodeURIComponent(selectedRegion.value)}`
    )
    if (res?.data) {
      Object.assign(analytics.kpi, res.data.kpi || {})
      analytics.weather_hubs = res.data.weather_hubs || []
      analytics.providers = res.data.providers || []
      analytics.by_source = res.data.by_source || []
      analytics.top_hotspots = res.data.top_hotspots || []
      analytics.hourly_distribution = res.data.hourly_distribution || []
    }
  } catch {}
}

const reloadAnalyticsAndNotify = async () => {
  await loadAnalytics()
}

const runLiveSync = async (simulateStorm: boolean) => {
  syncing.value = true
  try {
    const targetReg = selectedRegion.value === 'ALL' ? 'HANOI' : selectedRegion.value
    const body = simulateStorm
      ? { simulate_rain_region: targetReg, rain_mm: 42.0 }
      : {}
    await apiFetch('/fleet/road-hazards/sync', {
      method: 'POST',
      body: JSON.stringify(body)
    })
    await loadAnalytics()
    emit('refresh-hazards')
    toast.success(
      simulateStorm
        ? `🌧️ Đã kích hoạt kịch bản mưa lớn 42mm/h tại ${targetReg} & cập nhật các điểm ngập trũng!`
        : '✓ Đã đồng bộ dữ liệu thời tiết Open-Meteo & lưu lượng giao thông thực tế!'
    )
  } catch (e: any) {
    toast.error('Sync Error', e.message)
  } finally {
    syncing.value = false
  }
}

const resolveHazard = async (id: string) => {
  try {
    await apiFetch(`/fleet/road-hazards/${id}/resolve`, {
      method: 'PATCH',
      body: JSON.stringify({ is_active: false })
    })
    await loadAnalytics()
    emit('refresh-hazards')
    toast.success('✓ Đã cập nhật trạng thái thông đường / hết ngập!')
  } catch (e: any) {
    toast.error('Error', e.message)
  }
}

const openProviderModal = () => {
  showProviderModal.value = true
}

const saveProviderKey = async (providerCode: string) => {
  if (savingProviderCode.value) return
  const key = (providerKeyInputs[providerCode] || '').trim()
  savingProviderCode.value = providerCode
  try {
    await apiFetch('/fleet/road-hazards/providers', {
      method: 'PUT',
      body: JSON.stringify({
        provider_code: providerCode,
        api_key: key,
        is_enabled: true
      })
    })
    providerKeyInputs[providerCode] = ''
    await loadAnalytics()
    emit('refresh-hazards')
    toast.success(`✓ Đã lưu cấu hình & đồng bộ ${providerCode}!`)
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    savingProviderCode.value = null
  }
}

const { reqText: reqPinText, reqSelect: reqPinSelect, numberRangeRule: pinRangeRule } = useFieldValidators()
const pinFv = useFormValidation(() => ({
  hazard_type: reqPinSelect(pinForm.hazard_type, L.value.colType),
  severity: reqPinSelect(pinForm.severity, 'Severity'),
  title: reqPinText(pinForm.title, L.value.colCorridor),
  lat: pinRangeRule(pinForm.lat, 'Latitude', -90, 90, true),
  lng: pinRangeRule(pinForm.lng, 'Longitude', -180, 180, true)
}))

watch(showPinModal, (open) => {
  if (open) pinFv.reset()
})

const submitPinHazard = async () => {
  if (pinSubmitting.value) return
  if (!pinFv.validateAll()) return
  pinSubmitting.value = true
  try {
    await apiFetch('/fleet/road-hazards', {
      method: 'POST',
      body: JSON.stringify({
        hazard_type: pinForm.hazard_type,
        severity: pinForm.severity,
        title: pinForm.title,
        corridor_name: pinForm.title,
        lat: pinForm.lat,
        lng: pinForm.lng,
        radius_m: 580
      })
    })
    showPinModal.value = false
    pinForm.title = ''
    pinFv.reset()
    await loadAnalytics()
    emit('refresh-hazards')
    focusMap(pinForm.lat, pinForm.lng, pinForm.title || 'Hazard', 14)
    toast.success('✓ Đã ghim điểm cảnh báo mới lên bản đồ!')
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    pinSubmitting.value = false
  }
}

watch(
  () => [props.defaultLat, props.defaultLng],
  ([la, ln]) => {
    if (la && ln) {
      pinForm.lat = Number(la.toFixed(5))
      pinForm.lng = Number(ln.toFixed(5))
    }
  },
  { immediate: true }
)

onMounted(() => {
  loadAnalytics()
})
</script>
