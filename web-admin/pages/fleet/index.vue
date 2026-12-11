<template>
  <div class="space-y-5">
  <div class="grid grid-cols-1 lg:grid-cols-3 gap-5">
    <!-- Left Vehicle List with Quick Search, Status Filter Pills & Progressive Display -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-4 flex flex-col max-h-[84vh]">
      <div class="mb-3 space-y-2.5">
        <div class="flex items-center justify-between">
          <h2 class="text-sm font-bold text-slate-900">{{ t('fleetListTitle', { count: filteredVehicles.length }) }}</h2>
          <span class="px-2 py-0.5 rounded-full bg-emerald-50 text-emerald-700 text-[10px] font-bold">{{ t('fleetLiveGpsBadge') }}</span>
        </div>

        <div class="p-3 rounded-xl bg-gradient-to-b from-slate-50/95 to-blue-50/25 border border-slate-200/85 space-y-2.5">
          <div>
            <label class="ui-filter-label">
              <Search class="w-3 h-3 text-blue-800" />
              <span>{{ locale === 'ja' ? '車両番号・運転手検索' : locale === 'en' ? 'Search Plate / Chauffeur' : 'Tìm kiếm biển số / tài xế' }}</span>
            </label>
            <div class="relative">
              <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
              <input
                v-model="fleetSearch"
                :placeholder="t('fleetSearchPh')"
                :class="['ui-filter-input pl-8 pr-7', fleetSearch.trim() ? 'ui-filter-input-active' : '']"
              />
              <button
                v-if="fleetSearch"
                type="button"
                @click="fleetSearch = ''"
                class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
              >
                ✕
              </button>
            </div>
          </div>

          <!-- Quick Status Filter Chips -->
          <div>
            <label class="ui-filter-label">
              {{ locale === 'ja' ? '稼働ステータス絞り込み' : locale === 'en' ? 'Operating Status Filter' : 'Trạng thái vận hành' }}
            </label>
            <div class="flex flex-wrap gap-1.5">
              <button
                v-for="sf in statusFilters"
                :key="sf.id"
                type="button"
                @click="statusFilter = sf.id"
                :class="[
                  'px-2.5 py-1 rounded-lg text-[10.5px] font-bold transition border',
                  statusFilter === sf.id
                    ? 'bg-blue-800 text-white border-blue-800 shadow-2xs'
                    : 'bg-white hover:bg-blue-50 text-slate-600 border-slate-200/90'
                ]"
              >
                {{ sf.label }}
              </button>
            </div>
          </div>
        </div>
      </div>

      <div class="space-y-2 overflow-y-auto flex-1 pr-1">
        <div
          v-for="v in visibleVehicles"
          :key="v.id"
          @click="selectVehicle(v)"
          :class="[
            'p-3 rounded-xl border cursor-pointer transition-all',
            activeVehicle?.id === v.id
              ? 'border-blue-800 bg-blue-50/40 ring-2 ring-blue-500/15'
              : 'border-slate-200/90 hover:border-blue-300'
          ]"
        >
          <div class="flex items-center justify-between gap-2">
            <div class="flex items-center gap-2 min-w-0">
              <span
                class="w-2.5 h-2.5 rounded-full shrink-0 ring-2 ring-white shadow-xs"
                :style="{ backgroundColor: vehicleBodyColor(v) }"
              ></span>
              <span class="font-bold text-xs text-slate-900 font-mono">{{ v.plate_number }}</span>
              <span class="text-[10px] font-bold px-1.5 py-0.5 rounded bg-slate-100 text-slate-700 truncate">{{ te(v.vehicle_category) }}</span>
            </div>
            <span
              :class="[
                'text-[10px] font-bold px-2 py-0.5 rounded-full shrink-0',
                v.parked_watch_enabled
                  ? 'bg-amber-100 text-amber-800'
                  : v.status === 'ON_TRIP'
                  ? 'bg-emerald-100 text-emerald-800'
                  : v.status === 'MAINTENANCE'
                  ? 'bg-rose-100 text-rose-800'
                  : 'bg-slate-100 text-slate-600'
              ]"
            >
              {{ v.parked_watch_enabled ? `🔒 ${te('PARKED_WATCH')}` : te(v.status) }}
            </span>
          </div>

          <div class="text-[11px] text-slate-500 mt-1 truncate">{{ v.brand }} {{ v.model }} • 👨‍✈️ {{ v.fixed_driver_name || t('spareDriverLabel') }}</div>

          <div class="mt-2 pt-2 border-t border-slate-100 grid grid-cols-3 gap-2 text-[11px]">
            <div>
              <div class="text-slate-400 text-[10px]">{{ t('fleetTodayGpsKm') }}</div>
              <div class="font-bold text-emerald-700">{{ v.today_gps_km.toFixed(1) }} km</div>
            </div>
            <div>
              <div class="text-slate-400 text-[10px]">{{ t('fleetSpeed') }}</div>
              <div class="font-bold text-slate-800">{{ v.last_speed_kmh.toFixed(0) }} km/h</div>
            </div>
            <div>
              <div class="text-slate-400 text-[10px]">{{ t('fleetTotalOdo') }}</div>
              <div class="font-mono font-semibold text-slate-700">{{ Math.round(v.current_odometer_km).toLocaleString() }}</div>
            </div>
          </div>
        </div>

        <button
          v-if="visibleLimit < filteredVehicles.length"
          @click="visibleLimit += 30"
          class="w-full py-2 rounded-xl border border-slate-200 text-xs font-semibold text-blue-800 hover:bg-blue-50 transition"
        >
          {{ t('fleetShowMoreBtn', { shown: visibleVehicles.length, total: filteredVehicles.length }) }}
        </button>
      </div>
    </div>

    <!-- Right Interactive Grab-Style Fleet Map + Prescribed Road-Network Guidance -->
    <div class="lg:col-span-2 space-y-4">
      <div class="bg-white rounded-2xl border border-slate-200 shadow-2xs overflow-hidden relative">
        <div id="fleet-leaflet-map" class="w-full h-[475px] z-0"></div>

        <!-- Floating Top-Right 100% Free Map Layer Switcher + Plates Toggle + Fit All -->
        <div class="absolute top-3 right-3 z-[400] flex flex-wrap items-center gap-1 bg-white/95 backdrop-blur-md p-1.5 rounded-xl border border-slate-200/90 shadow-md text-[11px]">
          <button
            v-for="ly in mapLayerOptions"
            :key="ly.id"
            type="button"
            @click="switchTileLayer(ly.id)"
            :class="[
              'px-2.5 py-1 rounded-lg font-bold transition',
              activeTileLayerId === ly.id
                ? 'bg-blue-800 text-white shadow-2xs'
                : 'text-slate-700 hover:bg-slate-100'
            ]"
          >
            {{ ly.label }}
          </button>

          <div class="w-px h-4 bg-slate-200 mx-0.5"></div>

          <button
            type="button"
            @click="toggleAlwaysShowPlates"
            :class="[
              'px-2.5 py-1 rounded-lg font-bold transition inline-flex items-center gap-1',
              showAllPlates
                ? 'bg-blue-800 text-white'
                : 'text-slate-700 hover:bg-slate-100'
            ]"
          >
            <Tag class="w-3 h-3" />
            <span>{{ t('mapShowPlatesBtn') }}</span>
          </button>

          <button
            type="button"
            @click="fitAllFleetBounds"
            class="px-2.5 py-1 rounded-lg font-bold text-slate-700 hover:bg-blue-50 hover:text-blue-700 transition inline-flex items-center gap-1"
          >
            <LocateFixed class="w-3.5 h-3.5" />
            <span>{{ t('mapFitAllBtn') }}</span>
          </button>
        </div>

        <!-- Floating Bottom-Left High-Contrast Frosted Card for Map Route & Vehicle Legend (Desktop/Tablet) -->
        <div
          class="hidden sm:flex absolute bottom-3 left-3 z-[400] max-w-[calc(100%-1.5rem)] bg-white/95 backdrop-blur-md text-slate-800 px-3 py-2 rounded-xl shadow-lg ring-1 ring-slate-900/10 border border-slate-300/90 flex-wrap items-center gap-1.5 text-[11px] font-bold"
        >
          <span class="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-lg bg-blue-50 text-blue-900 border border-blue-200/90">
            <span class="w-4 h-1 rounded-full bg-blue-800 shrink-0"></span>
            <span>{{ t('roadLegendDriven') }}</span>
          </span>
          <span class="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-lg bg-emerald-50 text-emerald-900 border border-emerald-200/90">
            <span class="w-4 h-0 border-t-2 border-dashed border-emerald-600 shrink-0"></span>
            <span>{{ t('roadLegendAhead') }}</span>
          </span>
          <span class="text-slate-300 px-0.5 select-none">|</span>
          <span class="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-lg bg-emerald-50/90 text-emerald-900 border border-emerald-200/80">
            <span class="w-2.5 h-2.5 rounded-full bg-emerald-500 ring-2 ring-white shadow-2xs shrink-0"></span>
            <span>{{ te('ON_TRIP') }}</span>
          </span>
          <span class="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-lg bg-blue-50/90 text-blue-900 border border-blue-200/80">
            <span class="w-2.5 h-2.5 rounded-full bg-blue-800 ring-2 ring-white shadow-2xs shrink-0"></span>
            <span>{{ te('FIXED') }}</span>
          </span>
          <span class="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-lg bg-violet-50/90 text-violet-900 border border-violet-200/80">
            <span class="w-2.5 h-2.5 rounded-full bg-violet-600 ring-2 ring-white shadow-2xs shrink-0"></span>
            <span>{{ te('POOL') }}</span>
          </span>
          <span class="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-lg bg-amber-50/90 text-amber-950 border border-amber-200/90">
            <span class="w-2.5 h-2.5 rounded-full bg-amber-500 ring-2 ring-white shadow-2xs shrink-0"></span>
            <span>{{ te('PARKED_WATCH') }}</span>
          </span>
        </div>
      </div>

      <!-- Compact Mobile Map Legend Bar (< sm) placed cleanly below map so map stays unobstructed -->
      <div
        class="sm:hidden bg-white text-slate-800 px-3 py-2 rounded-xl border border-slate-200 shadow-2xs flex flex-wrap items-center gap-1.5 text-[10.5px] font-bold"
      >
        <span class="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-blue-50 text-blue-900 border border-blue-200">
          <span class="w-3 h-1 rounded-full bg-blue-800"></span>
          <span>{{ t('roadLegendDriven') }}</span>
        </span>
        <span class="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-emerald-50 text-emerald-900 border border-emerald-200">
          <span class="w-3 h-0 border-t-2 border-dashed border-emerald-600"></span>
          <span>{{ t('roadLegendAhead') }}</span>
        </span>
        <span class="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-emerald-50 text-emerald-900 border border-emerald-200">
          <span class="w-2 h-2 rounded-full bg-emerald-500"></span>
          <span>{{ te('ON_TRIP') }}</span>
        </span>
        <span class="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-blue-50 text-blue-900 border border-blue-200">
          <span class="w-2 h-2 rounded-full bg-blue-800"></span>
          <span>{{ te('FIXED') }}</span>
        </span>
        <span class="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-violet-50 text-violet-900 border border-violet-200">
          <span class="w-2 h-2 rounded-full bg-violet-600"></span>
          <span>{{ te('POOL') }}</span>
        </span>
        <span class="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-amber-50 text-amber-950 border border-amber-200">
          <span class="w-2 h-2 rounded-full bg-amber-500"></span>
          <span>{{ te('PARKED_WATCH') }}</span>
        </span>
      </div>

      <!-- Active Vehicle Road-Network Guidance + Daily Km History Card -->
      <div v-if="activeVehicle" class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-3.5 sm:p-5 space-y-3.5 sm:space-y-4">
        <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <div>
            <h3 class="text-sm font-bold text-slate-900 flex items-center gap-2">
              <span
                class="w-3 h-3 rounded-full inline-block shrink-0"
                :style="{ backgroundColor: vehicleBodyColor(activeVehicle) }"
              ></span>
              <span>{{ activeVehicle.plate_number }} — {{ activeVehicle.brand }} {{ activeVehicle.model }}</span>
            </h3>
            <p class="text-xs text-slate-500 mt-0.5">
              {{
                t('fleetCompanyDriverSub', {
                  company: activeVehicle.company_name || t('centralFleetLabel'),
                  driver: activeVehicle.fixed_driver_name || t('flexibleLabel')
                })
              }}
            </p>
          </div>

          <div class="grid grid-cols-2 sm:flex sm:flex-wrap items-center gap-2 w-full sm:w-auto">
            <NuxtLink
              :to="`/dispatch?q=${encodeURIComponent(activeVehicle.plate_number)}`"
              class="w-full sm:w-auto justify-center px-3 py-2 rounded-xl bg-blue-50 hover:bg-blue-100 border border-blue-200 text-blue-700 text-xs font-bold transition inline-flex items-center gap-1.5"
            >
              <CalendarClock class="w-3.5 h-3.5 shrink-0" />
              <span class="truncate">{{ t('fleetOpenDispatchBtn') }}</span>
            </NuxtLink>

            <button
              type="button"
              :disabled="togglingParked"
              @click="toggleParked(activeVehicle)"
              :class="[
                'w-full sm:w-auto sm:min-w-[136px] px-3 py-2 rounded-xl text-xs font-bold inline-flex items-center justify-center gap-1.5 disabled:opacity-60 transition shadow-2xs',
                activeVehicle.parked_watch_enabled
                  ? 'bg-amber-500 text-white hover:bg-amber-600'
                  : 'bg-amber-50 text-amber-900 border border-amber-300 hover:bg-amber-100'
              ]"
            >
              <Loader2 v-if="togglingParked" class="w-3.5 h-3.5 animate-spin shrink-0" />
              <span v-else>{{ activeVehicle.parked_watch_enabled ? '🔓' : '🔒' }}</span>
              <span class="truncate">{{ activeVehicle.parked_watch_enabled ? t('parkedWatchOff') : t('parkedWatch') }}</span>
            </button>

            <button
              type="button"
              :disabled="simulatingGps"
              @click="stepAlongRoad(activeVehicle)"
              class="w-full sm:w-auto sm:min-w-[128px] px-3 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white text-xs font-bold shadow-2xs inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="simulatingGps" class="w-3.5 h-3.5 animate-spin shrink-0" />
              <span v-else>📡</span>
              <span class="truncate">{{ t('simulateGps') }}</span>
            </button>

            <button
              type="button"
              @click="toggleAutoDrive"
              :class="[
                'w-full sm:w-auto sm:min-w-[132px] px-3 py-2 rounded-xl text-xs font-bold shadow-2xs transition inline-flex items-center justify-center gap-1.5',
                autoDriving
                  ? 'bg-rose-600 hover:bg-rose-700 text-white'
                  : 'bg-indigo-600 hover:bg-indigo-700 text-white'
              ]"
            >
              <Navigation class="w-3.5 h-3.5 shrink-0" />
              <span class="truncate">{{ autoDriving ? t('autoDriveStopBtn') : t('autoDriveStartBtn') }}</span>
            </button>

            <button
              v-if="roadGuidance.hasActiveDestination"
              type="button"
              :disabled="simulatingOffRoute"
              @click="simulateOffRouteTurn(activeVehicle)"
              class="col-span-2 sm:col-span-1 w-full sm:w-auto sm:min-w-[124px] px-3 py-2 rounded-xl bg-orange-50 hover:bg-orange-100 disabled:opacity-60 text-orange-700 border border-orange-300 text-xs font-bold shadow-2xs inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="simulatingOffRoute" class="w-3.5 h-3.5 animate-spin shrink-0" />
              <span v-else>↪</span>
              <span class="truncate">{{ t('testOffRouteBtn') }}</span>
            </button>
          </div>
        </div>

        <!-- Urgent Off-Route Deviation Reminder & Dual Recovery Banner -->
        <div
          v-if="roadGuidance.isOffRoute"
          class="p-3.5 rounded-2xl bg-orange-50 border-2 border-orange-400 space-y-2.5 text-xs"
        >
          <div class="font-extrabold text-orange-900 flex items-center justify-between gap-2">
            <span>⚠️ {{ t('offRouteTitle', { meters: Math.round(roadGuidance.offRouteMeters) }) }}</span>
          </div>
          <p class="text-[11px] text-orange-800 leading-relaxed">{{ t('offRouteDesc') }}</p>
          <div class="flex flex-wrap items-center gap-2">
            <button
              type="button"
              :disabled="recoveringRoute"
              @click="stepBackOntoPrescribedRoute(activeVehicle)"
              class="min-w-[140px] px-3 py-1.5 rounded-xl bg-white hover:bg-orange-100 disabled:opacity-60 disabled:pointer-events-none text-orange-800 border border-orange-400 font-bold text-xs inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="recoveringRoute" class="w-3.5 h-3.5 animate-spin" />
              <span v-else>↩</span>
              <span>{{ t('btnReturnPrescribed') }}</span>
            </button>
            <button
              type="button"
              :disabled="recoveringRoute"
              @click="adoptCurrentAlternateRoad(activeVehicle)"
              class="min-w-[140px] px-3 py-1.5 rounded-xl bg-teal-700 hover:bg-teal-800 disabled:opacity-60 disabled:pointer-events-none text-white font-bold text-xs inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="recoveringRoute" class="w-3.5 h-3.5 animate-spin" />
              <span v-else>🧭</span>
              <span>{{ t('btnAdoptNewRoad') }}</span>
            </button>
          </div>
        </div>

        <!-- Prescribed Real-Road Guidance Strip (Sequential Multi-Stop + 2-3 Ranked Routes + OSRM Streets) -->
        <div class="p-3.5 rounded-2xl bg-slate-50 border border-slate-200/90 space-y-3 text-xs">
          <div class="flex flex-wrap items-center justify-between gap-2">
            <div class="font-bold text-slate-900 flex items-center gap-1.5">
              <Route class="w-4 h-4 text-emerald-600" />
              <span>{{ t('roadGuideTitle') }}</span>
            </div>
            <div v-if="roadGuidance.remainingKm > 0" class="flex items-center gap-2 text-[11px]">
              <span class="px-2.5 py-0.5 rounded-lg bg-emerald-100 text-emerald-800 font-bold">
                {{ t('roadRemainingKm') }}: {{ roadGuidance.remainingKm.toFixed(1) }} km
              </span>
              <span class="px-2.5 py-0.5 rounded-lg bg-blue-100 text-blue-800 font-bold">
                {{ t('roadEtaMin') }}: {{ t('roadEtaVal', { min: Math.max(1, Math.round(roadGuidance.etaMinutes)) }) }}
              </span>
            </div>
          </div>

          <!-- Ordered Sequential Waypoints: A -> 1 -> 2 -> ... -> B -->
          <div class="space-y-1.5">
            <div v-if="roadGuidance.intermediateStops.length" class="text-[11px] font-bold text-slate-600">
              {{ t('seqStopsLabel') }}
            </div>
            <div class="flex flex-wrap items-center gap-2 text-[11px] text-slate-700">
              <span class="inline-flex items-center gap-1 font-semibold">
                <span class="w-4 h-4 rounded-full bg-blue-800 text-white text-[9px] font-extrabold inline-flex items-center justify-center">A</span>
                <span>{{ roadGuidance.originLabel }}</span>
              </span>

              <template v-for="st in roadGuidance.intermediateStops" :key="st.seq">
                <span class="text-slate-400 font-bold">→</span>
                <span
                  :class="[
                    'inline-flex items-center gap-1.5 px-2 py-0.5 rounded-lg border font-semibold',
                    st.completed
                      ? 'bg-teal-50 border-teal-200 text-teal-800 line-through'
                      : st.isCurrentTarget
                      ? 'bg-amber-50 border-amber-400 text-amber-950 font-extrabold'
                      : 'bg-white border-slate-200 text-slate-700'
                  ]"
                >
                  <span
                    :class="[
                      'w-4 h-4 rounded-full text-white text-[9px] font-extrabold inline-flex items-center justify-center',
                      st.completed ? 'bg-teal-600' : st.isCurrentTarget ? 'bg-amber-600' : 'bg-slate-500'
                    ]"
                  >
                    {{ st.completed ? '✓' : st.seq }}
                  </span>
                  <span>{{ st.label }}</span>
                  <button
                    v-if="st.isCurrentTarget && activeTripInfo"
                    type="button"
                    :disabled="completingStopSeq === st.seq"
                    @click="completeSequentialStop(st.seq)"
                    class="ml-1 px-2 py-0.5 rounded bg-teal-700 hover:bg-teal-800 disabled:opacity-60 disabled:pointer-events-none text-white text-[10px] font-extrabold no-underline inline-flex items-center gap-1"
                  >
                    <Loader2 v-if="completingStopSeq === st.seq" class="w-3 h-3 animate-spin" />
                    <span>{{ t('btnMarkStopDone', { seq: st.seq }) }}</span>
                  </button>
                </span>
              </template>

              <span class="text-slate-400 font-bold">→</span>
              <span v-if="roadGuidance.hasActiveDestination" class="inline-flex items-center gap-1 font-semibold">
                <span class="w-4 h-4 rounded-full bg-emerald-600 text-white text-[9px] font-extrabold inline-flex items-center justify-center">B</span>
                <span>{{ roadGuidance.destLabel }}</span>
              </span>
              <span v-else class="inline-flex items-center gap-1 text-slate-500 italic">
                <span>{{ roadGuidance.destLabel }}</span>
              </span>
            </div>
          </div>

          <!-- 2-3 Ranked Optimal Priority Routes Selector -->
          <div v-if="roadGuidance.rankedRoutes.length > 0" class="space-y-1.5 pt-1 border-t border-slate-200/80">
            <div class="text-[11px] font-bold text-slate-700">{{ t('rankedRoutesTitle') }}</div>
            <div class="grid grid-cols-1 md:grid-cols-3 gap-2">
              <button
                v-for="(rt, rIdx) in roadGuidance.rankedRoutes"
                :key="rIdx"
                type="button"
                @click="selectRankedRoute(rIdx)"
                :class="[
                  'text-left p-2.5 rounded-xl border transition space-y-1',
                  roadGuidance.selectedRouteIdx === rIdx
                    ? 'bg-emerald-50/90 border-emerald-500 ring-1 ring-emerald-500/30'
                    : 'bg-white hover:bg-slate-50 border-slate-200'
                ]"
              >
                <div class="flex items-center justify-between gap-1.5">
                  <span class="font-extrabold text-[11px] text-slate-900">
                    {{ rIdx === 0 ? t('priorityRank1') : rIdx === 1 ? t('priorityRank2') : t('priorityRank3') }}
                  </span>
                  <span class="px-1.5 py-0.5 rounded-md bg-slate-100 text-slate-800 font-bold text-[10px] shrink-0">
                    {{ rt.distanceKm.toFixed(1) }}km • ~{{ Math.max(1, Math.round(rt.adjustedMin)) }}p
                  </span>
                </div>
                <div
                  :class="[
                    'text-[10.5px] font-bold',
                    rt.isClean ? 'text-emerald-700' : 'text-amber-700'
                  ]"
                >
                  {{ rt.conditionText }}
                </div>
                <div v-if="rt.streets.length" class="text-[10px] text-slate-500 truncate">
                  {{ rt.streets.slice(0, 4).join(' → ') }}
                </div>
              </button>
            </div>
          </div>

          <div v-if="roadGuidance.streets.length" class="flex flex-wrap items-center gap-1.5 pt-0.5">
            <span class="text-[11px] text-slate-500 font-medium">{{ t('roadViaStreets') }}</span>
            <template v-for="(stName, idx) in roadGuidance.streets" :key="idx">
              <span class="px-2 py-0.5 rounded-md bg-white border border-slate-200 font-semibold text-[11px] text-slate-800">
                {{ stName }}
              </span>
              <span v-if="idx < roadGuidance.streets.length - 1" class="text-slate-400 text-[10px]">→</span>
            </template>
          </div>
        </div>

        <!-- Daily Km History Table -->
        <div class="overflow-x-auto">
          <table class="w-full min-w-[460px] text-xs text-left border-t border-slate-100">
            <thead class="text-slate-500 font-semibold border-b border-slate-100">
              <tr>
                <th class="py-2.5">{{ t('fleetColDate') }}</th>
                <th class="py-2.5">{{ t('fleetColOdoStart') }}</th>
                <th class="py-2.5">{{ t('fleetColOdoEnd') }}</th>
                <th class="py-2.5">{{ t('fleetColOdoKm') }}</th>
                <th class="py-2.5">{{ t('fleetColGpsKm') }}</th>
                <th class="py-2.5">{{ t('fleetColTrips') }}</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-slate-100">
              <tr v-for="m in dailyHistory" :key="m.metric_date" class="hover:bg-slate-50">
                <td class="py-2 font-mono font-semibold">{{ m.metric_date }}</td>
                <td class="py-2 font-mono">{{ m.odometer_start_km != null ? Math.round(m.odometer_start_km).toLocaleString() : '-' }}</td>
                <td class="py-2 font-mono">{{ m.odometer_end_km != null ? Math.round(m.odometer_end_km).toLocaleString() : '-' }}</td>
                <td class="py-2 font-bold text-slate-800">{{ m.odometer_driven_km.toFixed(1) }} km</td>
                <td class="py-2 font-bold text-emerald-700">{{ m.gps_driven_km.toFixed(1) }} km</td>
                <td class="py-2">{{ m.total_trips }}</td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </div>
  </div>

  <!-- Full-Width 3rd-Party Traffic Congestion & Urban Flood Intelligence + Statistics Center -->
  <HazardIntelligencePanel
    :active-hazards="roadHazards"
    :default-lat="activeVehicle?.last_lat"
    :default-lng="activeVehicle?.last_lng"
    @refresh-hazards="onHazardsRefreshed"
    @focus-coord="onFocusHazardCoord"
  />
  </div>
</template>

<script setup lang="ts">
import { Search, CalendarClock, LocateFixed, Tag, Route, Navigation, Loader2 } from 'lucide-vue-next'

const { t, te, locale, apiFetch, lastEvent } = useAppState()
const route = useRoute()
const toast = useToast()
const vehicles = ref<any[]>([])
const activeVehicle = ref<any>(null)
const activeTripInfo = ref<any>(null)
const dailyHistory = ref<any[]>([])
const routePoints = ref<any[]>([])
const fleetSearch = ref('')
const statusFilter = ref<'ALL' | 'ON_TRIP' | 'AVAILABLE' | 'PARKED_WATCH' | 'MAINTENANCE'>('ALL')
const visibleLimit = ref(30)
const showAllPlates = ref(false)
const currentZoom = ref(12)
const autoDriving = ref(false)
const togglingParked = ref(false)
const simulatingGps = ref(false)
const simulatingOffRoute = ref(false)
const recoveringRoute = ref(false)
const completingStopSeq = ref<number | null>(null)
let autoDriveTimer: ReturnType<typeof setInterval> | null = null

const roadHazards = ref<any[]>([])

interface IntermediateStopVm {
  seq: number
  label: string
  lat: number
  lng: number
  completed: boolean
  isCurrentTarget: boolean
}

interface RankedRouteVm {
  coords: Array<[number, number]>
  distanceKm: number
  adjustedMin: number
  score: number
  streets: string[]
  isClean: boolean
  conditionText: string
}

// Real OSRM Road-Network Guidance State for Selected Vehicle
const roadGuidance = reactive<{
  aheadCoords: Array<[number, number]>
  drivenSnappedCoords: Array<[number, number]>
  originCoord: [number, number] | null
  intermediateStops: IntermediateStopVm[]
  rankedRoutes: RankedRouteVm[]
  selectedRouteIdx: number
  isOffRoute: boolean
  offRouteMeters: number
  returnToRouteCoords: Array<[number, number]>
  hasActiveDestination: boolean
  remainingKm: number
  etaMinutes: number
  streets: string[]
  originLabel: string
  destLabel: string
  destLat: number | null
  destLng: number | null
}>({
  aheadCoords: [],
  drivenSnappedCoords: [],
  originCoord: null,
  intermediateStops: [],
  rankedRoutes: [],
  selectedRouteIdx: 0,
  isOffRoute: false,
  offRouteMeters: 0,
  returnToRouteCoords: [],
  hasActiveDestination: false,
  remainingKm: 0,
  etaMinutes: 0,
  streets: [],
  originLabel: '',
  destLabel: '',
  destLat: null,
  destLng: null
})

// Free OpenStreetMap Nominatim Geocoding cache for custom free-text addresses without stored lat/lng
const nominatimCache = new Map<string, { lat: number; lng: number } | null>()
const geocodeVietnamAddress = async (rawAddr: string | null | undefined): Promise<{ lat: number; lng: number } | null> => {
  const q = String(rawAddr || '').trim()
  if (q.length < 4) return null
  if (nominatimCache.has(q)) return nominatimCache.get(q) || null
  try {
    const url = `https://nominatim.openstreetmap.org/search?format=json&limit=1&countrycodes=vn&q=${encodeURIComponent(q)}`
    const res = await fetch(url, { headers: { 'Accept-Language': 'vi,en' } })
    if (!res.ok) {
      nominatimCache.set(q, null)
      return null
    }
    const items = await res.json()
    if (Array.isArray(items) && items.length > 0 && items[0].lat && items[0].lon) {
      const hit = { lat: Number(items[0].lat), lng: Number(items[0].lon) }
      if (Number.isFinite(hit.lat) && Number.isFinite(hit.lng)) {
        nominatimCache.set(q, hit)
        return hit
      }
    }
  } catch {
    // ignore network failure
  }
  nominatimCache.set(q, null)
  return null
}

const statusFilters = computed(() => [
  { id: 'ALL' as const, label: t('fleetFilterAll', { count: vehicles.value.length }) },
  { id: 'ON_TRIP' as const, label: te('ON_TRIP') },
  { id: 'AVAILABLE' as const, label: te('AVAILABLE') },
  { id: 'PARKED_WATCH' as const, label: `🔒 ${te('PARKED_WATCH')}` },
  { id: 'MAINTENANCE' as const, label: te('MAINTENANCE') }
])

const filteredVehicles = computed(() => {
  const kw = fleetSearch.value.trim().toLowerCase()
  return vehicles.value.filter(v => {
    if (statusFilter.value === 'PARKED_WATCH' && !v.parked_watch_enabled) return false
    if (statusFilter.value !== 'ALL' && statusFilter.value !== 'PARKED_WATCH' && v.status !== statusFilter.value) return false
    if (!kw) return true
    return `${v.plate_number} ${v.brand} ${v.model} ${v.fixed_driver_name || ''}`.toLowerCase().includes(kw)
  })
})

const visibleVehicles = computed(() => filteredVehicles.value.slice(0, visibleLimit.value))

type TileLayerId = 'OSM' | 'CLEAN' | 'SAT'
const activeTileLayerId = ref<TileLayerId>('OSM')

const TILE_PROVIDERS: Record<TileLayerId, { url: string; attribution: string; maxZoom: number }> = {
  OSM: {
    url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank">OpenStreetMap</a> contributors',
    maxZoom: 19
  },
  CLEAN: {
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
    attribution: '&copy; OpenStreetMap &amp; Esri World Street Map',
    maxZoom: 19
  },
  SAT: {
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    attribution: '&copy; Esri World Imagery',
    maxZoom: 19
  }
}

const mapLayerOptions = computed(() => [
  { id: 'OSM' as const, label: t('mapStyleOsm') },
  { id: 'CLEAN' as const, label: t('mapStyleClean') },
  { id: 'SAT' as const, label: t('mapStyleSat') }
])

let L: any = null
let map: any = null
let currentTileLayer: any = null
let markersLayer: any = null
let routeGroup: any = null

const vehicleBodyColor = (v: any): string => {
  if (v.parked_watch_enabled) return '#F59E0B'
  if (v.status === 'MAINTENANCE') return '#64748B'
  if (v.status === 'ON_TRIP' || (v.last_speed_kmh || 0) > 2) return '#10B981'
  if (v.vehicle_category === 'POOL') return '#7C3AED'
  if (v.vehicle_category === 'BACKUP') return '#0D9488'
  return '#2563EB'
}

const computeBearingDeg = (lat1: number, lon1: number, lat2: number, lon2: number): number => {
  const toRad = (d: number) => (d * Math.PI) / 180
  const toDeg = (r: number) => (r * 180) / Math.PI
  const phi1 = toRad(lat1)
  const phi2 = toRad(lat2)
  const dLon = toRad(lon2 - lon1)
  const y = Math.sin(dLon) * Math.cos(phi2)
  const x = Math.cos(phi1) * Math.sin(phi2) - Math.sin(phi1) * Math.cos(phi2) * Math.cos(dLon)
  return (toDeg(Math.atan2(y, x)) + 360) % 360
}

const haversineMeters = (lat1: number, lon1: number, lat2: number, lon2: number): number => {
  const R = 6371000
  const toRad = (d: number) => (d * Math.PI) / 180
  const dLat = toRad(lat2 - lat1)
  const dLon = toRad(lon2 - lon1)
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2
  return 2 * R * Math.asin(Math.sqrt(a))
}

// Queries 100% Free OSRM Driving Router (supporting alternatives=3 & steps=true)
const fetchOsrmRoadCandidates = async (
  waypointsLatLng: Array<[number, number]>,
  withSteps = false,
  wantAlternatives = false
): Promise<Array<{
  coords: Array<[number, number]>
  distanceKm: number
  durationMin: number
  streets: string[]
  hasNarrowName: boolean
}>> => {
  if (waypointsLatLng.length < 2) return []
  const coordStr = waypointsLatLng.map(([lat, lng]) => `${lng.toFixed(6)},${lat.toFixed(6)}`).join(';')
  const altParam = wantAlternatives && waypointsLatLng.length === 2 ? '&alternatives=3' : ''
  const qs = `overview=full&geometries=geojson${withSteps ? '&steps=true' : ''}${altParam}`
  const endpoints = [
    `https://router.project-osrm.org/route/v1/driving/${coordStr}?${qs}`,
    `https://routing.openstreetmap.de/routed-car/route/v1/driving/${coordStr}?${qs}`
  ]

  for (const url of endpoints) {
    try {
      const res = await fetch(url)
      if (!res.ok) continue
      const json = await res.json()
      const routes = json?.routes
      if (!Array.isArray(routes) || !routes.length) continue
      const out = []
      for (const rt of routes) {
        if (!rt?.geometry?.coordinates?.length) continue
        const coords: Array<[number, number]> = rt.geometry.coordinates.map(
          (c: [number, number]) => [c[1], c[0]]
        )
        const streets: string[] = []
        let hasNarrowName = false
        if (withSteps && Array.isArray(rt.legs)) {
          for (const leg of rt.legs) {
            for (const st of leg.steps || []) {
              const nm = String(st.name || st.ref || '').trim()
              if (nm) {
                const lw = nm.toLowerCase()
                if (lw.includes('ngõ') || lw.includes('ngách') || lw.includes('hẻm') || lw.startsWith('đê ')) {
                  hasNarrowName = true
                }
                if (streets[streets.length - 1] !== nm && streets.length < 7) {
                  streets.push(nm)
                }
              }
            }
          }
        }
        out.push({
          coords,
          distanceKm: (rt.distance || 0) / 1000,
          durationMin: (rt.duration || 0) / 60,
          streets,
          hasNarrowName
        })
      }
      if (out.length) return out
    } catch {
      // try fallback router
    }
  }
  return []
}

const fetchOsrmRoadRoute = async (
  waypointsLatLng: Array<[number, number]>,
  withSteps = false
) => {
  const list = await fetchOsrmRoadCandidates(waypointsLatLng, withSteps, false)
  return list[0] || null
}

// Fallback realistic demo destination hub ONLY used if user clicks "Simulate Step / Auto-Drive" on an idle unassigned car
const defaultDestinationForVehicle = (v: any): { lat: number; lng: number; label: string } => {
  const lat = v.last_lat || 21.0320
  const lng = v.last_lng || 105.8143
  // Hai Phong region
  if (lng > 106.3) {
    return lng < 106.66
      ? { lat: 20.8582, lng: 106.6865, label: 'Khách sạn Pullman Hải Phòng' }
      : { lat: 20.9185, lng: 106.6785, label: 'KCN VSIP Thủy Nguyên Hải Phòng' }
  }
  if (lat > 21.09) {
    return { lat: 21.0320, lng: 105.8143, label: 'Vinhomes Metropolis, 29 Liễu Giai' }
  }
  return { lat: 21.1235, lng: 105.7768, label: 'Nhà máy Canon Bắc Thăng Long' }
}

const buildGrabStyleCarHtml = (v: any, isSelected: boolean, forceShowPlate: boolean) => {
  const bodyColor = vehicleBodyColor(v)
  const isMoving = v.status === 'ON_TRIP' || (v.last_speed_kmh || 0) > 2
  const heading = Number.isFinite(v.last_heading) ? v.last_heading : 0

  const size = isSelected ? 34 : 26
  const speedBadge = isMoving ? ` • ${Math.round(v.last_speed_kmh || 0)}km/h` : ''
  const lockBadge = v.parked_watch_enabled ? '🔒 ' : ''

  const haloHtml = isSelected
    ? `<span class="grab-car-halo grab-car-halo-selected"></span>`
    : isMoving
    ? `<span class="grab-car-halo grab-car-halo-moving"></span>`
    : ''

  const carSvg = `
    <svg width="${size}" height="${size}" viewBox="0 0 40 40" fill="none" xmlns="http://www.w3.org/2000/svg" style="transform: rotate(${heading}deg); filter: drop-shadow(0 2px 4px rgba(15,23,42,0.38)); transition: transform 0.35s ease;">
      ${isMoving ? '<path d="M13 3 L9 -5 L31 -5 L27 3 Z" fill="url(#beam)" opacity="0.45"/>' : ''}
      <defs>
        <linearGradient id="beam" x1="20" y1="3" x2="20" y2="-5" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#34D399" stop-opacity="0.7"/>
          <stop offset="100%" stop-color="#34D399" stop-opacity="0"/>
        </linearGradient>
      </defs>
      <rect x="7.2" y="13.5" width="3.2" height="4.2" rx="1.4" fill="${bodyColor}" stroke="#ffffff" stroke-width="1.2"/>
      <rect x="29.6" y="13.5" width="3.2" height="4.2" rx="1.4" fill="${bodyColor}" stroke="#ffffff" stroke-width="1.2"/>
      <rect x="9.5" y="4.5" width="21" height="31" rx="8.5" fill="${bodyColor}" stroke="#ffffff" stroke-width="2.2"/>
      <ellipse cx="14.2" cy="6.2" rx="2.1" ry="1.1" fill="#FEF08A"/>
      <ellipse cx="25.8" cy="6.2" rx="2.1" ry="1.1" fill="#FEF08A"/>
      <path d="M12.3 14.5 C12.8 10.6 27.2 10.6 27.7 14.5 L26.3 18.2 H13.7 L12.3 14.5 Z" fill="#0F172A" fill-opacity="0.82"/>
      <rect x="13.5" y="18.2" width="13" height="8.6" rx="2.5" fill="#ffffff" fill-opacity="0.24"/>
      <path d="M13.8 27.2 H26.2 L27.1 30.5 C26.4 32.1 13.6 32.1 12.9 30.5 L13.8 27.2 Z" fill="#0F172A" fill-opacity="0.75"/>
      <rect x="12.5" y="33.2" width="3.8" height="1.4" rx="0.7" fill="#FCA5A5"/>
      <rect x="23.7" y="33.2" width="3.8" height="1.4" rx="0.7" fill="#FCA5A5"/>
    </svg>
  `

  const tagClass = isSelected
    ? 'grab-car-tag grab-car-tag-selected'
    : forceShowPlate
    ? 'grab-car-tag grab-car-tag-visible'
    : 'grab-car-tag'

  return `
    <div class="grab-car-wrapper ${isSelected ? 'is-selected' : ''}">
      <div class="${tagClass}">${lockBadge}${v.plate_number}${isSelected ? speedBadge : ''}</div>
      ${haloHtml}
      <div class="grab-car-icon">${carSvg}</div>
    </div>
  `
}

const applyTileLayer = (id: TileLayerId) => {
  if (!map || !L) return
  if (currentTileLayer) {
    map.removeLayer(currentTileLayer)
    currentTileLayer = null
  }
  const cfg = TILE_PROVIDERS[id]
  currentTileLayer = L.tileLayer(cfg.url, {
    attribution: cfg.attribution,
    maxZoom: cfg.maxZoom
  }).addTo(map)
}

const switchTileLayer = (id: TileLayerId) => {
  activeTileLayerId.value = id
  applyTileLayer(id)
}

const toggleAlwaysShowPlates = () => {
  showAllPlates.value = !showAllPlates.value
  renderMapMarkers()
}

const fitAllFleetBounds = () => {
  if (!map || !L) return
  const coords = filteredVehicles.value
    .filter(v => v.last_lat && v.last_lng)
    .map(v => [v.last_lat, v.last_lng])
  if (coords.length > 0) {
    map.fitBounds(coords, { padding: [40, 40], maxZoom: 14 })
  }
}

const renderMapMarkers = () => {
  if (!map || !L) return
  if (markersLayer) markersLayer.clearLayers()
  else markersLayer = L.layerGroup().addTo(map)

  const forcePlates = showAllPlates.value || currentZoom.value >= 15

  filteredVehicles.value.forEach((v) => {
    if (!v.last_lat || !v.last_lng) return
    const isSelected = activeVehicle.value?.id === v.id

    if (v.parked_watch_enabled) {
      L.circle([v.last_lat, v.last_lng], {
        radius: 65,
        color: '#D97706',
        dashArray: '4 4',
        weight: 1.5,
        fillColor: '#F59E0B',
        fillOpacity: 0.14
      }).addTo(markersLayer)
    }

    const size = isSelected ? 38 : 30
    const icon = L.divIcon({
      className: 'grab-fleet-pin',
      html: buildGrabStyleCarHtml(v, isSelected, forcePlates),
      iconSize: [size, size],
      iconAnchor: [size / 2, size / 2],
      popupAnchor: [0, -16]
    })

    const m = L.marker([v.last_lat, v.last_lng], {
      icon,
      zIndexOffset: isSelected ? 1000 : v.status === 'ON_TRIP' ? 300 : 0
    }).addTo(markersLayer)

    m.bindPopup(
      `<div style="font-size:11.5px;line-height:1.45;min-width:170px;">
        <div style="font-weight:800;font-size:12.5px;color:#0f172a;">🚘 ${v.plate_number}</div>
        <div style="color:#475569;font-weight:600;">${v.brand} ${v.model} (${v.seat_capacity} ${t('seatsUnit')})</div>
        <div style="margin-top:4px;padding-top:4px;border-top:1px solid #e2e8f0;color:#334155;">
          👨‍✈️ ${v.fixed_driver_name || t('flexibleLabel')}<br/>
          ⚡ <b>${v.last_speed_kmh.toFixed(0)} km/h</b> • ${te(v.status)}<br/>
          📍 ${t('fleetTodayGpsKm')}: <b style="color:#059669;">${v.today_gps_km.toFixed(1)} km</b>
        </div>
      </div>`
    )
    m.on('click', () => selectVehicle(v))
  })
}

const renderRoadPolylines = () => {
  if (!map || !L) return
  if (routeGroup) {
    map.removeLayer(routeGroup)
    routeGroup = null
  }
  routeGroup = L.layerGroup().addTo(map)

  // 0. Active Road Hazard Zones (3rd-Party Synced: Open-Meteo, TomTom, HERE, Auto-GPS & Field Reports)
  for (const hz of roadHazards.value) {
    const col =
      hz.hazard_type === 'FLOODING'
        ? '#0284C7'
        : hz.hazard_type === 'NARROW_DIFFICULT'
        ? '#D97706'
        : '#DC2626'
    const emoji =
      hz.hazard_type === 'FLOODING' ? '🌊' : hz.hazard_type === 'NARROW_DIFFICULT' ? '⚠️' : '🚦'
    const title =
      locale.value === 'ja' ? hz.title_ja : locale.value === 'en' ? hz.title_en : hz.title_vi
    const advice =
      locale.value === 'ja' ? hz.advice_ja : locale.value === 'en' ? hz.advice_en : hz.advice_vi
    const srcTag = hz.source_provider ? `[${hz.source_provider} • ${hz.confidence_pct || 90}%]` : ''
    const metricsBits: string[] = []
    if (hz.penalty_minutes) metricsBits.push(`+${Math.round(hz.penalty_minutes)} min`)
    if (hz.current_speed_kmh) metricsBits.push(`${Number(hz.current_speed_kmh).toFixed(1)} km/h`)
    if (hz.estimated_water_cm) metricsBits.push(`~${Number(hz.estimated_water_cm).toFixed(0)} cm`)
    if (hz.rain_mm_1h) metricsBits.push(`${Number(hz.rain_mm_1h).toFixed(1)} mm/h`)

    L.circle([hz.lat, hz.lng], {
      radius: hz.radius_m || 550,
      color: col,
      weight: 1.6,
      fillColor: col,
      fillOpacity: 0.16
    })
      .bindTooltip(`${emoji} ${title} ${srcTag}`)
      .bindPopup(
        `<div style="font-size:11.5px;line-height:1.45;max-width:250px;">
          <div style="font-weight:800;color:#0f172a;">${emoji} ${title}</div>
          <div style="margin-top:3px;font-size:10.5px;font-weight:700;color:${col};">${srcTag} ${metricsBits.join(' • ')}</div>
          <div style="margin-top:4px;color:#475569;">${advice || ''}</div>
        </div>`
      )
      .addTo(routeGroup)
  }

  // 1. Unselected Alternative Ranked Routes (#2, #3)
  roadGuidance.rankedRoutes.forEach((rt, idx) => {
    if (idx === roadGuidance.selectedRouteIdx || rt.coords.length < 2) return
    L.polyline(rt.coords, { color: '#ffffff', weight: 6, opacity: 0.75 }).addTo(routeGroup)
    const poly = L.polyline(rt.coords, {
      color: rt.isClean ? '#6366F1' : '#94A3B8',
      weight: 3.8,
      opacity: 0.82,
      dashArray: '5 6'
    }).addTo(routeGroup)
    poly.on('click', () => selectRankedRoute(idx))
  })

  // 2. Driven Road Track (Solid Grab/Google Blue along actual streets)
  const driven = roadGuidance.drivenSnappedCoords
  if (driven.length > 1) {
    L.polyline(driven, { color: '#1E3A8A', weight: 7, opacity: 0.42, lineCap: 'round', lineJoin: 'round' }).addTo(routeGroup)
    L.polyline(driven, { color: '#2563EB', weight: 4.2, opacity: 0.96, lineCap: 'round', lineJoin: 'round' }).addTo(routeGroup)
  }

  const originPinCoord = roadGuidance.originCoord || (driven.length > 0 ? driven[0] : null)
  if (originPinCoord) {
    const pinA = L.divIcon({
      className: 'grab-fleet-pin',
      html: `<div style="width:20px;height:20px;border-radius:999px;background:#2563EB;color:#fff;font-size:10px;font-weight:900;display:flex;align-items:center;justify-content:center;border:2px solid #fff;box-shadow:0 2px 6px rgba(0,0,0,0.3);">A</div>`,
      iconSize: [20, 20],
      iconAnchor: [10, 10]
    })
    L.marker(originPinCoord, { icon: pinA }).bindTooltip(roadGuidance.originLabel).addTo(routeGroup)
  }

  // 3. Sequential Intermediate Stop Pins (1, 2, ...)
  for (const st of roadGuidance.intermediateStops) {
    const bg = st.completed ? '#0D9488' : st.isCurrentTarget ? '#D97706' : '#475569'
    const sz = st.isCurrentTarget ? 24 : 20
    const pinS = L.divIcon({
      className: 'grab-fleet-pin',
      html: `<div style="width:${sz}px;height:${sz}px;border-radius:999px;background:${bg};color:#fff;font-size:10px;font-weight:900;display:flex;align-items:center;justify-content:center;border:2px solid #fff;box-shadow:0 2px 7px rgba(0,0,0,0.35);">${st.completed ? '✓' : st.seq}</div>`,
      iconSize: [sz, sz],
      iconAnchor: [sz / 2, sz / 2]
    })
    L.marker([st.lat, st.lng], { icon: pinS }).bindTooltip(`#${st.seq}: ${st.label}`).addTo(routeGroup)
  }

  // 4. Prescribed Active Priority Route Ahead
  const ahead = roadGuidance.aheadCoords
  if (roadGuidance.hasActiveDestination && ahead.length > 1) {
    L.polyline(ahead, { color: '#ffffff', weight: 6.8, opacity: 0.9, lineCap: 'round', lineJoin: 'round' }).addTo(routeGroup)
    L.polyline(ahead, {
      color: '#059669',
      weight: 4.3,
      opacity: 0.96,
      dashArray: '8 7',
      lineCap: 'round',
      lineJoin: 'round'
    }).addTo(routeGroup)
  }

  // 5. Off-Route Return-to-Prescribed-Route Orange Connector!
  if (roadGuidance.isOffRoute && roadGuidance.returnToRouteCoords.length > 1) {
    L.polyline(roadGuidance.returnToRouteCoords, { color: '#ffffff', weight: 7.2, opacity: 0.92 }).addTo(routeGroup)
    L.polyline(roadGuidance.returnToRouteCoords, {
      color: '#EA580C',
      weight: 4.6,
      opacity: 0.98,
      lineCap: 'round',
      lineJoin: 'round'
    }).addTo(routeGroup)
  }

  if (roadGuidance.hasActiveDestination && roadGuidance.destLat && roadGuidance.destLng) {
    const destCoord: [number, number] =
      ahead.length > 1 ? ahead[ahead.length - 1] : [roadGuidance.destLat, roadGuidance.destLng]
    const pinB = L.divIcon({
      className: 'grab-fleet-pin',
      html: `<div style="width:22px;height:22px;border-radius:999px;background:#059669;color:#fff;font-size:10px;font-weight:900;display:flex;align-items:center;justify-content:center;border:2px solid #fff;box-shadow:0 2px 8px rgba(0,0,0,0.35);">B</div>`,
      iconSize: [22, 22],
      iconAnchor: [11, 11]
    })
    L.marker(destCoord, { icon: pinB }).bindTooltip(roadGuidance.destLabel).addTo(routeGroup)
  }
}

const isDistinctRouteCoords = (a: Array<[number, number]>, b: Array<[number, number]>) => {
  if (a.length < 2 || b.length < 2) return false
  const mid = a[Math.floor(a.length / 2)]
  let minD = Infinity
  const step = Math.max(1, Math.floor(b.length / 35))
  for (let i = 0; i < b.length; i += step) {
    minD = Math.min(minD, haversineMeters(mid[0], mid[1], b[i][0], b[i][1]))
  }
  return minD > 260
}

const evaluateCrossTrackMeters = (lat: number, lng: number, poly: Array<[number, number]>) => {
  if (poly.length < 2) return { distM: 0, segIdx: 0 }
  const cosLat = Math.cos((lat * Math.PI) / 180)
  const mLat = 111320
  const mLng = 111320 * cosLat
  let minD = Infinity
  let bestIdx = 0
  for (let i = 0; i < poly.length - 1; i++) {
    const ax = (poly[i][1] - lng) * mLng
    const ay = (poly[i][0] - lat) * mLat
    const bx = (poly[i + 1][1] - lng) * mLng
    const by = (poly[i + 1][0] - lat) * mLat
    const dx = bx - ax
    const dy = by - ay
    const lenSq = dx * dx + dy * dy
    const u = lenSq > 0.01 ? Math.max(0, Math.min(1, -(ax * dx + ay * dy) / lenSq)) : 0
    const d = Math.hypot(ax + u * dx, ay + u * dy)
    if (d < minD) {
      minD = d
      bestIdx = i
    }
  }
  return { distM: minD, segIdx: bestIdx }
}

const selectRankedRoute = async (idx: number) => {
  if (!roadGuidance.rankedRoutes[idx]) return
  roadGuidance.selectedRouteIdx = idx
  const chosen = roadGuidance.rankedRoutes[idx]
  roadGuidance.aheadCoords = chosen.coords
  roadGuidance.remainingKm = chosen.distanceKm
  roadGuidance.etaMinutes = chosen.adjustedMin
  roadGuidance.streets = chosen.streets
  if (activeVehicle.value?.last_lat && activeVehicle.value?.last_lng) {
    const chk = evaluateCrossTrackMeters(activeVehicle.value.last_lat, activeVehicle.value.last_lng, chosen.coords)
    roadGuidance.isOffRoute = chk.distM > 75
    roadGuidance.offRouteMeters = chk.distM
  }
  renderRoadPolylines()
}

const computeAndRenderRoadGuidance = async (v: any, forceDemoTarget = false, preserveCurrentRoute = false) => {
  const rawPts: Array<[number, number]> = routePoints.value.map(p => [p.lat, p.lng])
  if (v.last_lat && v.last_lng) {
    const lastPt = rawPts[rawPts.length - 1]
    if (!lastPt || haversineMeters(lastPt[0], lastPt[1], v.last_lat, v.last_lng) > 8) {
      rawPts.push([v.last_lat, v.last_lng])
    }
  }

  let hasSparseGap = false
  for (let i = 1; i < rawPts.length; i++) {
    if (haversineMeters(rawPts[i - 1][0], rawPts[i - 1][1], rawPts[i][0], rawPts[i][1]) > 450) {
      hasSparseGap = true
      break
    }
  }

  if (hasSparseGap && rawPts.length >= 2) {
    const step = Math.max(1, Math.floor(rawPts.length / 10))
    const keyWps: Array<[number, number]> = []
    for (let i = 0; i < rawPts.length; i += step) keyWps.push(rawPts[i])
    if (keyWps[keyWps.length - 1] !== rawPts[rawPts.length - 1]) keyWps.push(rawPts[rawPts.length - 1])
    const snapped = await fetchOsrmRoadRoute(keyWps, false)
    roadGuidance.drivenSnappedCoords = snapped ? snapped.coords : rawPts
  } else {
    roadGuidance.drivenSnappedCoords = rawPts
  }

  // If preserving current route after a move/off-route turn, check cross-track deviation first!
  if (preserveCurrentRoute && roadGuidance.aheadCoords.length > 1 && v.last_lat && v.last_lng) {
    const chk = evaluateCrossTrackMeters(v.last_lat, v.last_lng, roadGuidance.aheadCoords)
    if (chk.distM > 75) {
      roadGuidance.isOffRoute = true
      roadGuidance.offRouteMeters = chk.distM
      const rejoinPt = roadGuidance.aheadCoords[Math.min(roadGuidance.aheadCoords.length - 1, chk.segIdx + 10)]
      const retRoute = await fetchOsrmRoadRoute([[v.last_lat, v.last_lng], rejoinPt], false)
      roadGuidance.returnToRouteCoords = retRoute ? retRoute.coords : [[v.last_lat, v.last_lng], rejoinPt]
      renderRoadPolylines()
      return
    }
  }

  roadGuidance.isOffRoute = false
  roadGuidance.offRouteMeters = 0
  roadGuidance.returnToRouteCoords = []

  const trip = activeTripInfo.value
  const parsedStops: IntermediateStopVm[] = []
  if (trip) {
    roadGuidance.originLabel = trip.pickup_address || t('roadOriginFallback')
    roadGuidance.destLabel = trip.dropoff_address || t('roadDestFallback')

    let pLat: number | null = trip.pickup_lat ?? null
    let pLng: number | null = trip.pickup_lng ?? null
    if ((pLat == null || pLng == null) && trip.pickup_address) {
      const geoP = await geocodeVietnamAddress(trip.pickup_address)
      if (geoP) { pLat = geoP.lat; pLng = geoP.lng }
    }
    roadGuidance.originCoord =
      pLat != null && pLng != null ? [pLat, pLng] : roadGuidance.drivenSnappedCoords[0] || null

    let dLat: number | null = trip.dropoff_lat ?? null
    let dLng: number | null = trip.dropoff_lng ?? null
    if ((dLat == null || dLng == null) && trip.dropoff_address) {
      const geoD = await geocodeVietnamAddress(trip.dropoff_address)
      if (geoD) { dLat = geoD.lat; dLng = geoD.lng }
    }
    roadGuidance.hasActiveDestination = Boolean(dLat != null && dLng != null)
    roadGuidance.destLat = dLat
    roadGuidance.destLng = dLng

    // Parse sequential intermediate itinerary_stops (1..N)
    if (Array.isArray(trip.itinerary_stops)) {
      let foundTarget = false
      for (let i = 0; i < trip.itinerary_stops.length; i++) {
        const s = trip.itinerary_stops[i] || {}
        const seq = Number(s.seq || i + 1)
        const label = String(s.location || s.address || `Stop #${seq}`)
        let sLat = s.lat != null ? Number(s.lat) : null
        let sLng = s.lng != null ? Number(s.lng) : null
        if (sLat == null || sLng == null) {
          const gs = await geocodeVietnamAddress(label)
          if (gs) { sLat = gs.lat; sLng = gs.lng }
        }
        if (sLat == null || sLng == null) continue
        if (pLat != null && pLng != null && haversineMeters(pLat, pLng, sLat, sLng) < 45) continue
        if (dLat != null && dLng != null && haversineMeters(dLat, dLng, sLat, sLng) < 45) continue
        const done = Boolean(s.completed)
        const isCurrentTarget = !done && !foundTarget
        if (isCurrentTarget) foundTarget = true
        parsedStops.push({ seq, label, lat: sLat, lng: sLng, completed: done, isCurrentTarget })
      }
    }
    roadGuidance.intermediateStops = parsedStops
  } else if (forceDemoTarget) {
    const fallback = defaultDestinationForVehicle(v)
    roadGuidance.originLabel = t('roadOriginFallback')
    roadGuidance.originCoord = roadGuidance.drivenSnappedCoords[0] || (v.last_lat && v.last_lng ? [v.last_lat, v.last_lng] : null)
    roadGuidance.destLabel = fallback.label
    roadGuidance.intermediateStops = []
    roadGuidance.hasActiveDestination = true
    roadGuidance.destLat = fallback.lat
    roadGuidance.destLng = fallback.lng
  } else {
    roadGuidance.originLabel = t('roadOriginFallback')
    roadGuidance.originCoord = roadGuidance.drivenSnappedCoords[0] || null
    roadGuidance.destLabel = t('noActiveRouteAssigned')
    roadGuidance.intermediateStops = []
    roadGuidance.rankedRoutes = []
    roadGuidance.selectedRouteIdx = 0
    roadGuidance.hasActiveDestination = false
    roadGuidance.destLat = null
    roadGuidance.destLng = null
    roadGuidance.aheadCoords = []
    roadGuidance.remainingKm = 0
    roadGuidance.etaMinutes = 0
    roadGuidance.streets = []
    renderRoadPolylines()
    return
  }

  const destLat = roadGuidance.destLat
  const destLng = roadGuidance.destLng
  if (v.last_lat && v.last_lng && destLat != null && destLng != null) {
    // Build strict sequential remaining target chain: [pendingStop_k, pendingStop_{k+1}, ..., B]
    const pendingTargets: Array<[number, number]> = parsedStops
      .filter(s => !s.completed)
      .map(s => [s.lat, s.lng])
    pendingTargets.push([destLat, destLng])

    const firstTarget = pendingTargets[0]
    const distToFirst = haversineMeters(v.last_lat, v.last_lng, firstTarget[0], firstTarget[1])

    if (distToFirst > 45 || pendingTargets.length > 1) {
      // 1. Fetch 1..3 real-road candidates for active leg (currentPos -> firstTarget)
      const legCands = await fetchOsrmRoadCandidates([[v.last_lat, v.last_lng], firstTarget], true, true)
      if (legCands.length < 3 && distToFirst > 1300) {
        const midLat = (v.last_lat + firstTarget[0]) / 2
        const midLng = (v.last_lng + firstTarget[1]) / 2
        const dLa = firstTarget[0] - v.last_lat
        const dLn = firstTarget[1] - v.last_lng
        const len = Math.hypot(dLa, dLn)
        if (len > 0.001) {
          const pLa = -dLn / len
          const pLn = dLa / len
          const off = Math.min(0.03, Math.max(0.008, len * 0.24))
          for (const sgn of [1, -1]) {
            if (legCands.length >= 3) break
            const via: [number, number] = [midLat + sgn * pLa * off, midLng + sgn * pLn * off]
            const alt = await fetchOsrmRoadRoute([[v.last_lat, v.last_lng], via, firstTarget], true)
            if (alt && legCands.every(c => isDistinctRouteCoords(c.coords, alt.coords))) {
              if (!legCands[0] || alt.distanceKm <= legCands[0].distanceKm * 1.75) {
                legCands.push(alt)
              }
            }
          }
        }
      }

      // 2. Stitch remaining sequential stops tail if multiple stops remain
      let tail: Awaited<ReturnType<typeof fetchOsrmRoadRoute>> = null
      if (pendingTargets.length >= 2) {
        tail = await fetchOsrmRoadRoute(pendingTargets, true)
      }

      const scored: RankedRouteVm[] = legCands.slice(0, 3).map((c) => {
        const coords = tail ? [...c.coords, ...tail.coords.slice(1)] : c.coords
        const distanceKm = c.distanceKm + (tail ? tail.distanceKm : 0)
        const baseMin = c.durationMin + (tail ? tail.durationMin : 0)
        const streets = Array.from(new Set([...c.streets, ...(tail ? tail.streets : [])])).slice(0, 6)
        let hasFlood = false
        let hasJam = false
        let hasNarrow = c.hasNarrowName || Boolean(tail?.hasNarrowName)
        let penalty = 0
        let delay = 0

        const step = Math.max(1, Math.floor(coords.length / 80))
        for (const hz of roadHazards.value) {
          for (let i = 0; i < coords.length; i += step) {
            if (haversineMeters(coords[i][0], coords[i][1], hz.lat, hz.lng) <= (hz.radius_m || 550)) {
              const p = Number(hz.penalty_minutes || 12)
              if (hz.hazard_type === 'FLOODING') { hasFlood = true; penalty += p * 1.9; delay += p * 0.85 }
              else if (hz.hazard_type === 'TRAFFIC_JAM') { hasJam = true; penalty += p * 1.25; delay += p }
              else { hasNarrow = true; penalty += p * 1.35; delay += p * 0.6 }
              break
            }
          }
        }
        if (c.hasNarrowName) { penalty += 7.5; delay += 4 }

        const tags: string[] = []
        if (hasFlood) tags.push(t('condFlooding'))
        if (hasJam) tags.push(t('condTrafficJam'))
        if (hasNarrow) tags.push(t('condNarrowRoad'))
        const isClean = tags.length === 0

        return {
          coords,
          distanceKm,
          adjustedMin: baseMin + delay,
          score: baseMin + penalty,
          streets,
          isClean,
          conditionText: isClean ? t('condSmoothArterial') : tags.join(' • ')
        }
      })

      scored.sort((a, b) => a.score - b.score)
      const altHasRisk = scored.slice(1).some(r => !r.isClean)
      if (scored[0]?.isClean && altHasRisk) {
        scored[0].conditionText = t('condOptimalClean')
      }

      roadGuidance.rankedRoutes = scored
      roadGuidance.selectedRouteIdx = 0
      if (scored[0]) {
        roadGuidance.aheadCoords = scored[0].coords
        roadGuidance.remainingKm = scored[0].distanceKm
        roadGuidance.etaMinutes = scored[0].adjustedMin
        roadGuidance.streets = scored[0].streets
      }
    } else {
      roadGuidance.rankedRoutes = []
      roadGuidance.aheadCoords = []
      roadGuidance.remainingKm = 0
      roadGuidance.etaMinutes = 0
      roadGuidance.streets = []
    }
  } else {
    roadGuidance.rankedRoutes = []
    roadGuidance.aheadCoords = []
    roadGuidance.remainingKm = 0
    roadGuidance.etaMinutes = 0
    roadGuidance.streets = []
  }

  renderRoadPolylines()
}

const selectVehicle = async (v: any, flyMap = true, keepDemoTarget = false, preserveCurrentRoute = false) => {
  if (autoDriving.value && activeVehicle.value?.id !== v.id) {
    stopAutoDrive()
  }
  activeVehicle.value = v
  renderMapMarkers()
  const hist = await apiFetch(`/fleet/vehicles/${v.id}/history`)
  dailyHistory.value = hist.data.daily_metrics || []
  routePoints.value = hist.data.route_points || []
  activeTripInfo.value = hist.data.active_trip || null
  await computeAndRenderRoadGuidance(v, keepDemoTarget || autoDriving.value, preserveCurrentRoute)

  if (flyMap && map && v.last_lat && v.last_lng) {
    const framePts: Array<[number, number]> = [
      ...roadGuidance.drivenSnappedCoords,
      ...roadGuidance.aheadCoords
    ]
    if (roadGuidance.originCoord) framePts.push(roadGuidance.originCoord)
    if (roadGuidance.hasActiveDestination && roadGuidance.destLat && roadGuidance.destLng) {
      framePts.push([roadGuidance.destLat, roadGuidance.destLng])
    }
    framePts.push([v.last_lat, v.last_lng])

    if (framePts.length >= 2) {
      map.fitBounds(framePts, { padding: [46, 46], maxZoom: 15, animate: true, duration: 0.6 })
    } else {
      map.flyTo([v.last_lat, v.last_lng], Math.max(map.getZoom(), 14), { duration: 0.55 })
    }
  }
}

const toggleParked = async (v: any) => {
  if (togglingParked.value) return
  togglingParked.value = true
  try {
    stopAutoDrive()
    const next = !v.parked_watch_enabled
    await apiFetch(`/fleet/vehicles/${v.id}/parked-watch`, {
      method: 'POST',
      body: JSON.stringify({ enabled: next })
    })
    toast.info(
      next ? t('toastParkedOn', { plate: v.plate_number }) : t('toastParkedOff', { plate: v.plate_number })
    )
    await loadFleet()
  } finally {
    togglingParked.value = false
  }
}

const completeSequentialStop = async (seq: number) => {
  if (!activeTripInfo.value || !activeVehicle.value || completingStopSeq.value !== null) return
  completingStopSeq.value = seq
  try {
    await apiFetch(`/dispatch/trips/${activeTripInfo.value.id}/stops/progress`, {
      method: 'POST',
      body: JSON.stringify({ seq, completed: true })
    })
    toast.success(t('toastStopCompleted', { seq }))
    await selectVehicle(activeVehicle.value, false, true, false)
  } finally {
    completingStopSeq.value = null
  }
}

const simulateOffRouteTurn = async (v: any) => {
  if (!v?.last_lat || !v?.last_lng || simulatingOffRoute.value) return
  simulatingOffRoute.value = true
  try {
    stopAutoDrive()
    const turnRad = (((v.last_heading || 45) + 82) % 360) * (Math.PI / 180)
    let candLat = v.last_lat + Math.cos(turnRad) * 0.0023
    let candLng = v.last_lng + Math.sin(turnRad) * 0.0023
    try {
      const snapRes = await fetch(`https://router.project-osrm.org/nearest/v1/driving/${candLng.toFixed(6)},${candLat.toFixed(6)}?number=1`)
      if (snapRes.ok) {
        const sj = await snapRes.json()
        const loc = sj?.waypoints?.[0]?.location
        if (Array.isArray(loc) && haversineMeters(v.last_lat, v.last_lng, loc[1], loc[0]) > 105) {
          candLat = loc[1]
          candLng = loc[0]
        }
      }
    } catch {}
    const hdg = computeBearingDeg(v.last_lat, v.last_lng, candLat, candLng)
    await apiFetch('/fleet/telemetry', {
      method: 'POST',
      body: JSON.stringify({ vehicle_id: v.id, lat: candLat, lng: candLng, speed_kmh: 38, heading: hdg })
    })
    await loadFleet()
    const updated = vehicles.value.find(x => x.id === v.id)
    if (updated) await selectVehicle(updated, false, true, true)
  } finally {
    simulatingOffRoute.value = false
  }
}

const stepBackOntoPrescribedRoute = async (v: any) => {
  if (!v || roadGuidance.returnToRouteCoords.length < 2 || recoveringRoute.value) return
  recoveringRoute.value = true
  try {
    const poly = roadGuidance.returnToRouteCoords
    const idx = Math.min(poly.length - 1, 5)
    const [lat, lng] = poly[idx]
    const prev = poly[Math.max(0, idx - 1)]
    const hdg = computeBearingDeg(prev[0], prev[1], lat, lng)
    await apiFetch('/fleet/telemetry', {
      method: 'POST',
      body: JSON.stringify({ vehicle_id: v.id, lat, lng, speed_kmh: 44, heading: hdg })
    })
    await loadFleet()
    const updated = vehicles.value.find(x => x.id === v.id)
    if (updated) await selectVehicle(updated, false, true, true)
  } finally {
    recoveringRoute.value = false
  }
}

const adoptCurrentAlternateRoad = async (v: any) => {
  if (!v || recoveringRoute.value) return
  recoveringRoute.value = true
  try {
    toast.success(t('toastAdoptedNewRoad'))
    await selectVehicle(v, false, true, false)
  } finally {
    recoveringRoute.value = false
  }
}

// Moves the vehicle strictly ALONG the prescribed OSRM road vertices (never cutting off-road!)
const stepAlongRoad = async (v: any, silentToast = false) => {
  if (simulatingGps.value && !silentToast) return
  if (!silentToast) simulatingGps.value = true
  try {
  if (roadGuidance.isOffRoute && roadGuidance.returnToRouteCoords.length >= 2) {
    await stepBackOntoPrescribedRoute(v)
    return
  }
  if (roadGuidance.aheadCoords.length < 2) {
    await computeAndRenderRoadGuidance(v, true)
  }

  if (roadGuidance.aheadCoords.length < 2) {
    stopAutoDrive()
    toast.success(t('toastArrivedDest', { plate: v.plate_number }))
    return
  }

  // Advance ~6 road vertices (~250m–500m along actual road curves & bridges)
  const stepIdx = Math.min(roadGuidance.aheadCoords.length - 1, 6)
  const prevCoord = roadGuidance.aheadCoords[Math.max(0, stepIdx - 1)]
  const targetCoord = roadGuidance.aheadCoords[stepIdx]
  const nextCoord = roadGuidance.aheadCoords[Math.min(roadGuidance.aheadCoords.length - 1, stepIdx + 1)]

  const heading =
    targetCoord[0] !== nextCoord[0] || targetCoord[1] !== nextCoord[1]
      ? computeBearingDeg(targetCoord[0], targetCoord[1], nextCoord[0], nextCoord[1])
      : computeBearingDeg(prevCoord[0], prevCoord[1], targetCoord[0], targetCoord[1])

  // Send intermediate road vertices too if gap > 2 vertices so historical polyline stays 100% glued to road curves!
  const subIndices = stepIdx >= 4 ? [Math.floor(stepIdx / 2), stepIdx] : [stepIdx]
  let totalDeltaKm = 0

  for (const idx of subIndices) {
    const [lat, lng] = roadGuidance.aheadCoords[idx]
    const p = roadGuidance.aheadCoords[Math.max(0, idx - 1)]
    const hdg = computeBearingDeg(p[0], p[1], lat, lng) || heading
    const res = await apiFetch('/fleet/telemetry', {
      method: 'POST',
      body: JSON.stringify({
        vehicle_id: v.id,
        lat,
        lng,
        speed_kmh: 52,
        heading: Math.round(hdg * 10) / 10
      })
    })
    totalDeltaKm += Number(res.data?.delta_km || 0)
  }

  if (!silentToast) {
    toast.success(
      t('toastGpsSimulated', {
        plate: v.plate_number,
        km: Math.max(0.05, totalDeltaKm).toFixed(2)
      })
    )
  }

  // Auto-advance sequential intermediate stop if vehicle reached within 95m!
  const targetStop = roadGuidance.intermediateStops.find(s => s.isCurrentTarget)
  if (targetStop && activeTripInfo.value) {
    const lastReached = roadGuidance.aheadCoords[stepIdx]
    if (haversineMeters(lastReached[0], lastReached[1], targetStop.lat, targetStop.lng) < 95) {
      await apiFetch(`/dispatch/trips/${activeTripInfo.value.id}/stops/progress`, {
        method: 'POST',
        body: JSON.stringify({ seq: targetStop.seq, completed: true })
      })
      toast.success(t('toastStopCompleted', { seq: targetStop.seq }))
    }
  }

  await loadFleet()
  if (activeVehicle.value?.id === v.id) {
    const updated = vehicles.value.find(x => x.id === v.id)
    if (updated) await selectVehicle(updated, false, true, false)
  }
  } finally {
    if (!silentToast) simulatingGps.value = false
  }
}

const stopAutoDrive = () => {
  autoDriving.value = false
  if (autoDriveTimer) {
    clearInterval(autoDriveTimer)
    autoDriveTimer = null
  }
}

const toggleAutoDrive = () => {
  if (autoDriving.value) {
    stopAutoDrive()
    return
  }
  if (!activeVehicle.value) return
  autoDriving.value = true
  stepAlongRoad(activeVehicle.value, true)
  autoDriveTimer = setInterval(() => {
    if (!autoDriving.value || !activeVehicle.value) {
      stopAutoDrive()
      return
    }
    stepAlongRoad(activeVehicle.value, true)
  }, 1800)
}

const loadFleet = async () => {
  const [res, hzRes] = await Promise.all([
    apiFetch('/fleet/live'),
    apiFetch('/fleet/road-hazards').catch(() => ({ data: [] }))
  ])
  vehicles.value = res.data
  roadHazards.value = hzRes.data || []
  if (activeVehicle.value) {
    activeVehicle.value = vehicles.value.find(x => x.id === activeVehicle.value.id) || vehicles.value[0]
  } else if (vehicles.value.length) {
    activeVehicle.value = vehicles.value[0]
  }
  renderMapMarkers()
}

const onHazardsRefreshed = async () => {
  await loadFleet()
  if (activeVehicle.value) {
    await computeAndRenderRoadGuidance(activeVehicle.value, false, false)
  } else {
    renderRoadPolylines()
  }
}

const onFocusHazardCoord = (payload: { lat: number; lng: number; label: string; zoom?: number }) => {
  if (!map) return
  const mapEl = document.getElementById('fleet-leaflet-map')
  if (mapEl) {
    mapEl.scrollIntoView({ behavior: 'smooth', block: 'center' })
  }
  map.flyTo([payload.lat, payload.lng], payload.zoom || 14, { duration: 0.65 })
}

watch([statusFilter, fleetSearch], () => {
  renderMapMarkers()
})

watch([lastEvent, locale], () => loadFleet())

onMounted(async () => {
  if (import.meta.client) {
    L = await import('leaflet')
    map = L.map('fleet-leaflet-map', { zoomControl: true }).setView([21.065, 105.815], 12)
    applyTileLayer(activeTileLayerId.value)
    map.on('zoomend', () => {
      const z = map.getZoom()
      const crossedThreshold = (currentZoom.value < 15 && z >= 15) || (currentZoom.value >= 15 && z < 15)
      currentZoom.value = z
      if (crossedThreshold && !showAllPlates.value) {
        renderMapMarkers()
      }
    })
  }
  await loadFleet()
  const qPlate = String(route.query.plate || '').trim().toLowerCase()
  const qVid = String(route.query.vehicle_id || '').trim()
  if (qVid) {
    const matchedById = vehicles.value.find(v => v.id === qVid)
    if (matchedById) activeVehicle.value = matchedById
  } else if (qPlate) {
    const matchedByPlate = vehicles.value.find(v => String(v.plate_number || '').toLowerCase() === qPlate)
    if (matchedByPlate) activeVehicle.value = matchedByPlate
  }
  if (activeVehicle.value) {
    await selectVehicle(activeVehicle.value)
  }
})

onBeforeUnmount(() => {
  stopAutoDrive()
})
</script>

<style>
.grab-fleet-pin {
  background: transparent !important;
  border: none !important;
}

.grab-car-wrapper {
  position: relative;
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
}

.grab-car-icon {
  position: relative;
  z-index: 2;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: transform 0.18s cubic-bezier(0.16, 1, 0.3, 1);
}

.grab-car-wrapper:hover .grab-car-icon {
  transform: scale(1.22);
}

.grab-car-tag {
  position: absolute;
  bottom: calc(100% + 2px);
  left: 50%;
  transform: translateX(-50%) translateY(3px);
  opacity: 0;
  pointer-events: none;
  white-space: nowrap;
  font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
  font-size: 9.5px;
  font-weight: 800;
  line-height: 1;
  padding: 2.5px 6px;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.96);
  color: #0f172a;
  border: 1px solid rgba(148, 163, 184, 0.65);
  box-shadow: 0 2px 6px rgba(15, 23, 42, 0.18);
  transition: opacity 0.15s ease, transform 0.15s ease;
  z-index: 5;
}

.grab-car-wrapper:hover .grab-car-tag,
.grab-car-tag-visible {
  opacity: 1;
  transform: translateX(-50%) translateY(0);
}

.grab-car-tag-selected {
  opacity: 1 !important;
  transform: translateX(-50%) translateY(-1px) !important;
  background: #2563eb;
  color: #ffffff;
  border-color: #93c5fd;
  font-size: 10px;
  padding: 3px 7.5px;
  box-shadow: 0 4px 12px rgba(37, 99, 235, 0.3);
}

.grab-car-halo {
  position: absolute;
  border-radius: 9999px;
  pointer-events: none;
  z-index: 1;
}

.grab-car-halo-moving {
  width: 30px;
  height: 30px;
  background: rgba(16, 185, 129, 0.22);
  animation: grabPulse 2.1s infinite ease-out;
}

.grab-car-halo-selected {
  width: 40px;
  height: 40px;
  background: rgba(37, 99, 235, 0.22);
  border: 2px solid rgba(37, 99, 235, 0.65);
  animation: grabPulse 1.8s infinite ease-out;
}

@keyframes grabPulse {
  0% {
    transform: scale(0.82);
    opacity: 0.9;
  }
  100% {
    transform: scale(1.45);
    opacity: 0;
  }
}
</style>
