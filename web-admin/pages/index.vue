<template>
  <div class="space-y-5">
    <!-- Top Executive Welcome & Quick Actions Banner (Vibrant Royal-Ocean Blue) -->
    <div class="bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 rounded-2xl p-5 text-white shadow-md shadow-blue-900/10 flex flex-wrap items-center justify-between gap-4">
      <div>
        <div class="text-[11px] uppercase tracking-wider text-cyan-200 font-extrabold">{{ t('dashHeroBadge') }}</div>
        <h1 class="text-lg font-extrabold text-white mt-0.5">
          {{
            t('dashHeroTitle', {
              vehicles: summary.total_vehicles ?? 0,
              drivers: summary.total_drivers ?? 0,
              customers: summary.total_customers ?? 0
            })
          }}
        </h1>
        <p class="text-xs text-blue-100 mt-0.5">
          {{ t('dashHeroSub') }}
        </p>
      </div>
      <div class="flex items-center gap-2.5">
        <NuxtLink
          to="/fleet"
          class="px-3.5 py-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white text-xs font-bold transition flex items-center gap-1.5"
        >
          <MapPin class="w-3.5 h-3.5 text-emerald-300" />
          <span>{{ t('dashBtnLiveMap') }}</span>
        </NuxtLink>
        <NuxtLink
          to="/dispatch"
          class="px-4 py-2 rounded-xl bg-white hover:bg-cyan-50 text-blue-800 text-xs font-extrabold shadow-md transition flex items-center gap-1.5"
        >
          <CalendarClock class="w-3.5 h-3.5" />
          <span>{{ t('dashBtnOpenDispatch') }}</span>
        </NuxtLink>
      </div>
    </div>

    <!-- 6 Crisp Executive KPI Stat Cards -->
    <div class="grid grid-cols-2 md:grid-cols-3 xl:grid-cols-6 gap-3.5">
      <div class="bg-white rounded-2xl p-4 border border-slate-200/90 shadow-2xs flex flex-col justify-between">
        <div class="flex items-center justify-between">
          <span class="text-xs font-semibold text-slate-500">{{ t('kpiVehicles') }}</span>
          <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-800 flex items-center justify-center">
            <Car class="w-4 h-4" />
          </div>
        </div>
        <div class="text-2xl font-extrabold text-slate-900 mt-2">{{ summary.total_vehicles ?? 0 }}</div>
        <div class="mt-2 flex flex-wrap gap-1 text-[10px]">
          <span class="px-1.5 py-0.5 rounded bg-blue-50 text-blue-700 font-bold">{{ te('FIXED') }} {{ summary.fixed_vehicles ?? 0 }}</span>
          <span class="px-1.5 py-0.5 rounded bg-violet-50 text-violet-700 font-bold">{{ te('POOL') }} {{ summary.pool_vehicles ?? 0 }}</span>
          <span class="px-1.5 py-0.5 rounded bg-amber-50 text-amber-700 font-bold">BU {{ summary.backup_vehicles ?? 0 }}</span>
        </div>
      </div>

      <div class="bg-white rounded-2xl p-4 border border-slate-200/90 shadow-2xs flex flex-col justify-between">
        <div class="flex items-center justify-between">
          <span class="text-xs font-semibold text-slate-500">{{ t('kpiTripsToday') }}</span>
          <div class="w-8 h-8 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
            <CalendarClock class="w-4 h-4" />
          </div>
        </div>
        <div class="text-2xl font-extrabold text-blue-800 mt-2">{{ summary.today_trips ?? 0 }}</div>
        <div class="text-[11px] text-emerald-600 font-semibold mt-2 flex items-center gap-1">
          <span class="w-2 h-2 rounded-full bg-emerald-500 animate-pulse"></span>
          <span>{{ t('kpiActiveRolling', { count: summary.active_trips ?? 0 }) }}</span>
        </div>
      </div>

      <div class="bg-white rounded-2xl p-4 border border-slate-200/90 shadow-2xs flex flex-col justify-between">
        <div class="flex items-center justify-between">
          <span class="text-xs font-semibold text-slate-500">{{ t('kpiTodayKm') }}</span>
          <div class="w-8 h-8 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
            <Gauge class="w-4 h-4" />
          </div>
        </div>
        <div class="text-2xl font-extrabold text-emerald-600 mt-2">
          {{ summary.today_km ?? 0 }} <span class="text-sm font-bold">km</span>
        </div>
        <div class="text-[11px] text-slate-500 mt-2">{{ t('kpiDualReconcile') }}</div>
      </div>

      <div class="bg-white rounded-2xl p-4 border border-slate-200/90 shadow-2xs flex flex-col justify-between">
        <div class="flex items-center justify-between">
          <span class="text-xs font-semibold text-slate-500">{{ t('kpiPendingOt') }}</span>
          <div class="w-8 h-8 rounded-xl bg-amber-50 text-amber-600 flex items-center justify-center">
            <Clock class="w-4 h-4" />
          </div>
        </div>
        <div class="text-2xl font-extrabold text-amber-600 mt-2">{{ summary.pending_approvals ?? 0 }}</div>
        <NuxtLink to="/approvals" class="text-[11px] text-blue-800 font-semibold mt-2 hover:underline">
          {{ t('kpiOneTapLink') }}
        </NuxtLink>
      </div>

      <div class="bg-white rounded-2xl p-4 border border-slate-200/90 shadow-2xs flex flex-col justify-between">
        <div class="flex items-center justify-between">
          <span class="text-xs font-semibold text-slate-500">{{ t('kpiAlerts') }}</span>
          <div class="w-8 h-8 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center">
            <ShieldAlert class="w-4 h-4" />
          </div>
        </div>
        <div class="text-2xl font-extrabold text-rose-600 mt-2">{{ summary.unack_alerts ?? 0 }}</div>
        <NuxtLink to="/fleet" class="text-[11px] text-rose-600 font-semibold mt-2 hover:underline">
          {{ t('kpiCheckFleetLink') }}
        </NuxtLink>
      </div>

      <NuxtLink
        to="/dispatch?tab=QUEUE"
        class="bg-white rounded-2xl p-4 border border-slate-200/90 hover:border-blue-300 shadow-2xs flex flex-col justify-between transition"
      >
        <div class="text-xs font-semibold text-slate-500">{{ t('kpiDispatchQueue') }}</div>
        <div class="mt-2 space-y-1 text-[11px] font-bold">
          <div class="flex justify-between text-rose-600"><span>{{ t('kpiQueueUnassigned') }}</span><span>{{ summary.unassigned_trips ?? 0 }}</span></div>
          <div class="flex justify-between text-orange-600"><span>{{ t('kpiQueueHold') }}</span><span>{{ summary.hold_trips ?? 0 }}</span></div>
          <div class="flex justify-between text-amber-600"><span>{{ t('kpiQueueMissing') }}</span><span>{{ summary.missing_info_trips ?? 0 }}</span></div>
        </div>
      </NuxtLink>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 sm:gap-5">
      <!-- Today's Schedule Snapshot -->
      <div class="lg:col-span-2 bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-3.5 sm:p-5">
        <div class="flex flex-col sm:flex-row sm:items-center justify-between mb-3.5 sm:mb-4 gap-2.5 sm:gap-3">
          <div>
            <h2 class="text-sm font-bold text-slate-900">{{ t('dashTodayScheduleTitle') }}</h2>
            <p class="text-xs text-slate-500">{{ t('dashTodayScheduleSub') }}</p>
          </div>
          <NuxtLink to="/dispatch" class="w-full sm:w-auto text-center px-3.5 py-1.5 rounded-xl bg-blue-800 hover:bg-blue-900 text-white text-xs font-semibold transition shrink-0">
            {{ t('dashOpenMatrixBtn') }}
          </NuxtLink>
        </div>

        <div v-if="todayTrips.length === 0" class="p-8 text-center text-xs text-slate-400 border border-dashed border-slate-200 rounded-xl">
          {{ t('dashEmptyToday') }}
        </div>

        <div v-else class="space-y-2.5 max-h-[52vh] overflow-y-auto pr-1">
          <NuxtLink
            v-for="trip in todayTrips"
            :key="trip.id"
            :to="`/dispatch?trip_id=${trip.id}`"
            class="p-3 sm:p-3.5 rounded-xl border border-slate-200/90 hover:border-blue-400 hover:bg-blue-50/20 flex flex-col sm:flex-row sm:items-center justify-between gap-2.5 sm:gap-4 transition block"
          >
            <div class="flex items-start gap-3 min-w-0">
              <div
                :class="[
                  'w-1.5 h-12 rounded-full shrink-0 mt-0.5',
                  trip.dispatch_color_status === 'ALERT_RED'
                    ? 'bg-rose-600'
                    : trip.dispatch_color_status === 'HOLD_ORANGE'
                    ? 'bg-orange-500'
                    : trip.dispatch_color_status === 'MISSING_YELLOW'
                    ? 'bg-amber-400'
                    : 'bg-emerald-600'
                ]"
              ></div>
              <div class="min-w-0">
                <div class="flex items-center gap-1.5 flex-wrap">
                  <span class="text-xs font-mono font-bold px-2 py-0.5 rounded-md bg-slate-100 text-slate-800">
                    {{ fmtTime(trip.scheduled_start) }} → {{ fmtTime(trip.scheduled_end) }}
                  </span>
                  <span class="text-[10px] font-bold px-2 py-0.5 rounded-md bg-blue-50 text-blue-700">
                    {{ te(trip.trip_category) }}
                  </span>
                  <span v-if="trip.vehicle_plate" class="text-[10px] font-bold px-2 py-0.5 rounded-md bg-indigo-50 text-indigo-800 border border-indigo-200">
                    {{ trip.vehicle_plate }} ({{ te(trip.vehicle_category) }})
                  </span>
                </div>
                <div class="font-bold text-xs text-slate-900 mt-1 truncate">{{ trip.title }}</div>
                <div class="text-[11px] text-slate-500 truncate mt-0.5">
                  📍 {{ trip.pickup_address }} → {{ trip.dropoff_address }}
                </div>
              </div>
            </div>
            <div class="flex items-center sm:block sm:text-right justify-between gap-2 shrink-0 pl-4 sm:pl-0">
              <span class="px-2.5 py-1 rounded-lg text-[10px] font-bold bg-emerald-50 text-emerald-700">
                {{ te(trip.status) }}
              </span>
              <div class="text-[11px] text-slate-500 sm:mt-1 font-medium">{{ trip.driver_name || t('dashUnassignedDriver') }}</div>
            </div>
          </NuxtLink>
        </div>
      </div>

      <!-- Critical Alerts Panel -->
      <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-5">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-sm font-bold text-slate-900">{{ t('dashRealtimeAlertsTitle') }}</h2>
          <NuxtLink to="/approvals" class="text-xs font-semibold text-blue-800 hover:underline">{{ t('dashViewAllLink') }}</NuxtLink>
        </div>

        <div class="space-y-3">
          <div
            v-for="al in alerts"
            :key="al.id"
            :class="[
              'p-3.5 rounded-xl border text-xs space-y-1',
              al.severity === 'CRITICAL' ? 'bg-rose-50/70 border-rose-200' : 'bg-amber-50/70 border-amber-200'
            ]"
          >
            <div class="flex items-center justify-between">
              <span :class="['font-bold px-2 py-0.5 rounded-md text-[10px]', al.severity === 'CRITICAL' ? 'bg-rose-600 text-white' : 'bg-amber-500 text-white']">
                {{ te(al.alert_type) }}
              </span>
              <span class="text-[11px] text-slate-500 font-mono font-bold">{{ al.vehicle_plate || te('SYSTEM') }}</span>
            </div>
            <div class="font-bold text-slate-900 pt-1">
              {{ locale === 'ja' ? al.title_ja : locale === 'en' ? al.title_en : al.title_vi }}
            </div>
            <div class="text-slate-600 leading-relaxed">
              {{ locale === 'ja' ? al.message_ja : locale === 'en' ? al.message_en : al.message_vi }}
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Section 3.1 & G9: Monthly Contract Quota Billing Reconciliation + Proactive Maintenance & Backup Warm-up Watch -->
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 sm:gap-5">
      <!-- Left 2 Cols: Corporate Rental Monthly Km Quota, OT & Expenses Reconciliation -->
      <div class="lg:col-span-2 bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-3.5 sm:p-5">
        <div class="flex items-center justify-between gap-2 mb-3">
          <div>
            <h2 class="text-sm font-bold text-slate-900">{{ t('quotaPanelTitle') }}</h2>
            <p class="text-xs text-slate-500">{{ t('quotaPanelSub') }}</p>
          </div>
          <NuxtLink to="/approvals" class="text-xs font-semibold text-blue-800 hover:underline shrink-0">
            {{ t('kpiOneTapLink') }}
          </NuxtLink>
        </div>

        <div class="overflow-x-auto">
          <table class="w-full min-w-[540px] text-xs text-left">
            <thead class="text-slate-500 font-semibold border-b border-slate-200">
              <tr>
                <th class="py-2.5 pr-3">{{ t('colCompanyClient') }}</th>
                <th class="py-2.5 pr-3">{{ t('colContractQuota') }}</th>
                <th class="py-2.5 pr-3">{{ t('colDrivenMonth') }}</th>
                <th class="py-2.5 pr-3">{{ t('colOtAndExp') }}</th>
                <th class="py-2.5 text-right">{{ t('colExtraEst') }}</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-slate-100">
              <tr v-for="cq in compliance.company_quotas" :key="cq.id" class="hover:bg-slate-50/70">
                <td class="py-2.5 pr-3">
                  <div class="font-bold text-slate-900">{{ cq.name }}</div>
                  <div class="text-[10.5px] font-mono text-slate-500">{{ cq.code }}</div>
                </td>
                <td class="py-2.5 pr-3 font-mono font-semibold text-slate-700">
                  {{ Math.round(cq.monthly_km_quota).toLocaleString() }} km
                </td>
                <td class="py-2.5 pr-3 font-mono">
                  <span class="font-bold text-slate-900">{{ cq.driven_km_month.toFixed(1) }} km</span>
                  <span v-if="cq.over_km > 0" class="ml-1 px-1.5 py-0.5 rounded bg-rose-100 text-rose-700 text-[10px] font-bold">
                    +{{ cq.over_km.toFixed(1) }} km
                  </span>
                </td>
                <td class="py-2.5 pr-3 text-[11px] text-slate-700">
                  <div>OT: <b>{{ cq.ot_hours_month.toFixed(1) }}h</b></div>
                  <div class="text-slate-500">{{ Math.round(cq.approved_expenses_vnd).toLocaleString() }} {{ t('currencyVnd') }}</div>
                </td>
                <td class="py-2.5 text-right font-mono font-extrabold text-emerald-700">
                  {{ Math.round(cq.estimated_extra_charge_vnd).toLocaleString() }} {{ t('currencyVnd') }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>

      <!-- Right Col: G9 Proactive Legal Inspection / Maintenance & Excel "Nổ máy" Depot Warm-up Watch -->
      <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-5 space-y-3">
        <div>
          <h2 class="text-sm font-bold text-slate-900">{{ t('maintWatchTitle') }}</h2>
          <p class="text-xs text-slate-500 mt-0.5">{{ t('maintWatchSub') }}</p>
        </div>

        <div class="space-y-2 max-h-[340px] overflow-y-auto pr-1 text-xs">
          <div
            v-for="ev in compliance.expiring_vehicles"
            :key="'exp-' + ev.id"
            class="p-3 rounded-xl bg-amber-50/70 border border-amber-200 space-y-1"
          >
            <div class="flex items-center justify-between">
              <span class="font-mono font-extrabold text-slate-900">🚘 {{ ev.plate_number }}</span>
              <span class="px-2 py-0.5 rounded bg-amber-200/80 text-amber-950 text-[10px] font-bold">
                {{ ev.brand }} {{ ev.model }}
              </span>
            </div>
            <div class="flex flex-wrap gap-1.5 text-[11px] font-semibold text-amber-900">
              <span v-if="ev.days_until_inspection != null && ev.days_until_inspection <= 45">
                📋 {{ t('inspDueInDays', { days: ev.days_until_inspection }) }}
              </span>
              <span v-if="ev.km_until_maintenance <= 1500">
                🔧 {{ t('maintDueInKm', { km: Math.max(0, Math.round(ev.km_until_maintenance)) }) }}
              </span>
            </div>
          </div>

          <div
            v-for="ib in compliance.idle_backup_vehicles"
            :key="'idle-' + ib.id"
            class="p-3 rounded-xl bg-sky-50/70 border border-sky-200 space-y-1"
          >
            <div class="flex items-center justify-between">
              <span class="font-mono font-extrabold text-slate-900">🔋 {{ ib.plate_number }} (BU)</span>
              <span class="text-[10.5px] font-semibold text-slate-600">{{ ib.brand }} {{ ib.model }}</span>
            </div>
            <div class="text-[11px] font-bold text-sky-800">
              {{ t('idleWarmupBadge', { days: ib.days_idle }) }}
            </div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { Car, CalendarClock, Gauge, Clock, ShieldAlert, MapPin } from 'lucide-vue-next'

const { t, te, locale, apiFetch, lastEvent } = useAppState()
const summary = ref<any>({})
const todayTrips = ref<any[]>([])
const alerts = ref<any[]>([])
const compliance = ref<any>({
  expiring_vehicles: [],
  idle_backup_vehicles: [],
  company_quotas: []
})

const fmtTime = (iso: string) => {
  const d = new Date(iso)
  return d.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit', hour12: false })
}

const loadData = async () => {
  const start = new Date()
  start.setHours(0, 0, 0, 0)
  const end = new Date()
  end.setHours(23, 59, 59, 999)

  const [sumRes, calRes, alRes, compRes] = await Promise.all([
    apiFetch('/dashboard/summary'),
    apiFetch(`/dispatch/calendar?from=${start.toISOString()}&to=${end.toISOString()}`),
    apiFetch('/fleet/alerts'),
    apiFetch('/fleet/compliance-summary').catch(() => ({ data: {} }))
  ])
  summary.value = sumRes.data
  todayTrips.value = calRes.data
  alerts.value = alRes.data.slice(0, 6)
  compliance.value = compRes.data || { expiring_vehicles: [], idle_backup_vehicles: [], company_quotas: [] }
}

watch(lastEvent, () => loadData())
onMounted(() => loadData())
</script>
