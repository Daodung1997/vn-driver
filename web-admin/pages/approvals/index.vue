<template>
  <div class="grid grid-cols-1 xl:grid-cols-3 gap-5">
    <!-- 1. 1-Tap Attendance & OT Approval -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-5 space-y-4">
      <div class="flex flex-wrap items-start justify-between gap-2">
        <div>
          <h2 class="text-sm font-bold text-slate-900">{{ t('apprTitle') }}</h2>
          <p class="text-xs text-slate-500 mt-0.5">{{ t('apprSub') }}</p>
        </div>
        <div class="flex items-center gap-2">
          <span class="px-2.5 py-1 rounded-full bg-amber-50 text-amber-700 border border-amber-200 text-[11px] font-bold shrink-0">
            {{ t('apprPendingBadge', { count: pendingCount }) }}
          </span>
          <button
            v-if="pendingCount > 0"
            type="button"
            @click="bulkApprovePending"
            class="px-3 py-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold shadow-2xs transition"
          >
            ✓ {{ t('apprBulkApproveBtn', { count: pendingCount }) }}
          </button>
        </div>
      </div>

      <!-- Filter Pills + Search -->
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div class="flex items-center gap-1 bg-slate-100 p-1 rounded-xl w-fit text-xs">
          <button
            v-for="f in (['ALL', 'PENDING', 'PROCESSED'] as const)"
            :key="f"
            @click="attFilter = f"
            :class="[
              'px-3 py-1 rounded-lg font-semibold transition',
              attFilter === f ? 'bg-white text-slate-900 shadow-2xs' : 'text-slate-500 hover:text-slate-800'
            ]"
          >
            {{ f === 'ALL' ? t('allFilter') : f === 'PENDING' ? t('filterPending') : t('filterProcessed') }}
          </button>
        </div>

        <div class="relative flex-1 min-w-[180px] max-w-xs">
          <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input v-model="attSearch" :placeholder="t('apprSearchPh')" class="ui-input pl-8 h-8 text-xs" />
        </div>
      </div>

      <div class="space-y-3 max-h-[68vh] overflow-y-auto pr-1">
        <div v-if="filteredAttendance.length === 0" class="p-8 text-center text-xs text-slate-400">
          {{ t('noMatchingData') }}
        </div>

        <div
          v-for="item in filteredAttendance"
          :key="item.id"
          class="p-4 rounded-xl border border-slate-200/90 hover:border-slate-300 space-y-2.5 text-xs transition"
        >
          <div class="flex items-center justify-between">
            <div class="font-bold text-slate-900 flex items-center gap-1.5">
              <span>👨‍✈️ {{ item.driver_name }}</span>
              <NuxtLink
                v-if="item.vehicle_plate"
                :to="`/fleet?plate=${encodeURIComponent(item.vehicle_plate)}`"
                class="text-[11px] font-mono px-2 py-0.5 rounded-md bg-blue-50 hover:bg-blue-100 text-blue-800 border border-blue-200 transition"
                title="Xem vị trí xe trên Bản đồ"
              >
                🚘 {{ item.vehicle_plate }}
              </NuxtLink>
              <span v-else class="text-[11px] font-mono px-2 py-0.5 rounded-md bg-slate-100 text-slate-700">-</span>
            </div>
            <span
              :class="[
                'px-2.5 py-0.5 rounded-full text-[10px] font-bold',
                item.approval_status === 'APPROVED'
                  ? 'bg-emerald-100 text-emerald-800'
                  : item.approval_status === 'REJECTED'
                  ? 'bg-rose-100 text-rose-800'
                  : 'bg-amber-100 text-amber-800'
              ]"
            >
              {{ te(item.approval_status) }}
            </span>
          </div>

          <div class="text-slate-600 grid grid-cols-2 gap-2">
            <div>{{ t('apprWorkDate') }} <b>{{ item.work_date }}</b></div>
            <div>{{ t('apprClientServed') }} <b>{{ item.passenger_name || t('centralFleetLabel') }}</b></div>
            <div>
              {{ t('apprTotalShift') }}
              <b>{{ t('workHoursFmt', { h: Math.floor(item.working_minutes / 60), m: item.working_minutes % 60 }) }}</b>
              (OT: <b class="text-amber-700">{{ item.ot_minutes }}m</b>)
            </div>
            <div>{{ t('apprOdoLabel') }} <b class="font-mono">{{ item.odometer_start_km ?? '-' }} → {{ item.odometer_end_km ?? t('apprRunningNow') }}</b></div>
          </div>

          <!-- Dual-Km Reconciliation Badge (Spec G6 & BR-FLEET-01: Odometer Delta vs GPS Km > 8% Alert) -->
          <div
            v-if="(item.odo_driven_km ?? 0) > 0 || (item.gps_driven_km ?? 0) > 0"
            :class="[
              'px-3 py-1.5 rounded-xl border text-[11px] font-bold flex items-center justify-between gap-2',
              item.is_km_divergent
                ? 'bg-rose-50 border-rose-200 text-rose-800'
                : 'bg-emerald-50/70 border-emerald-200 text-emerald-800'
            ]"
          >
            <span>
              {{
                item.is_km_divergent
                  ? (locale === 'ja' ? `⚠️ 距離乖離 ${item.km_divergence_pct}% (>8%)` : locale === 'en' ? `⚠️ Km Divergence ${item.km_divergence_pct}% (>8%)` : `⚠️ Cảnh báo lệch Km ${item.km_divergence_pct}% (>8%)`)
                  : (locale === 'ja' ? '✓ メーター・GPS距離一致' : locale === 'en' ? '✓ Dual-Km Reconciled' : '✓ Đối soát Km khớp chuẩn')
              }}
            </span>
            <span class="font-mono text-[10.5px]">
              ODO {{ Number(item.odo_driven_km || 0).toFixed(1) }}km • GPS {{ Number(item.gps_driven_km || 0).toFixed(1) }}km
            </span>
          </div>

          <div v-if="item.adjustment_reason" class="p-2.5 rounded-xl bg-slate-50 border border-slate-100 text-slate-700">
            📝 {{ item.adjustment_reason }}
          </div>

          <div v-if="resolveMediaUrl(item.check_in_selfie_url) || resolveMediaUrl(item.check_out_selfie_url)" class="pt-1 flex flex-wrap gap-2">
            <button
              v-if="resolveMediaUrl(item.check_in_selfie_url)"
              type="button"
              @click="previewLightboxUrl = resolveMediaUrl(item.check_in_selfie_url)"
              class="inline-flex items-center gap-2 px-2.5 py-1.5 rounded-xl bg-sky-50 hover:bg-sky-100 border border-sky-200 text-sky-800 font-bold text-[11px] transition"
            >
              <img :src="resolveMediaUrl(item.check_in_selfie_url)" class="w-6 h-6 rounded-md object-cover bg-white" alt="Selfie In" />
              <span>📷 Selfie vào ca</span>
            </button>
            <button
              v-if="resolveMediaUrl(item.check_out_selfie_url)"
              type="button"
              @click="previewLightboxUrl = resolveMediaUrl(item.check_out_selfie_url)"
              class="inline-flex items-center gap-2 px-2.5 py-1.5 rounded-xl bg-teal-50 hover:bg-teal-100 border border-teal-200 text-teal-800 font-bold text-[11px] transition"
            >
              <img :src="resolveMediaUrl(item.check_out_selfie_url)" class="w-6 h-6 rounded-md object-cover bg-white" alt="Selfie Out" />
              <span>📷 Selfie tan ca</span>
            </button>
          </div>

          <div v-if="item.approval_status === 'PENDING'" class="flex items-center gap-2 pt-1">
            <button
              @click="decideAttendance(item.id, 'APPROVED', item.driver_name)"
              class="px-4 py-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold transition shadow-2xs"
            >
              ✓ {{ t('approve') }}
            </button>
            <button
              @click="decideAttendance(item.id, 'REJECTED', item.driver_name)"
              class="px-4 py-1.5 rounded-xl bg-slate-100 hover:bg-rose-50 hover:text-rose-700 text-slate-700 font-bold transition"
            >
              ✕ {{ t('reject') }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- 2. G10: 1-Tap Trip Expenses Approval (Toll VETC/ePass, Fuel, Parking, Airport Fee) -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-5 space-y-4">
      <div class="flex flex-wrap items-start justify-between gap-2">
        <div>
          <h2 class="text-sm font-bold text-slate-900">{{ t('expCenterTitle') }}</h2>
          <p class="text-xs text-slate-500 mt-0.5">{{ t('expCenterSub') }}</p>
        </div>
        <div class="flex items-center gap-2">
          <span class="px-2.5 py-1 rounded-full bg-indigo-50 text-indigo-700 border border-indigo-200 text-[11px] font-bold shrink-0">
            {{ t('apprPendingBadge', { count: pendingExpenseCount }) }}
          </span>
          <button
            v-if="pendingExpenseCount > 0"
            type="button"
            @click="bulkApproveExpenses"
            class="px-3 py-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold shadow-2xs transition"
          >
            ✓ {{ t('expBulkApproveBtn', { count: pendingExpenseCount }) }}
          </button>
        </div>
      </div>

      <div class="flex items-center gap-1 bg-slate-100 p-1 rounded-xl w-fit text-xs">
        <button
          v-for="f in (['ALL', 'PENDING', 'PROCESSED'] as const)"
          :key="f"
          @click="expFilter = f"
          :class="[
            'px-3 py-1 rounded-lg font-semibold transition',
            expFilter === f ? 'bg-white text-slate-900 shadow-2xs' : 'text-slate-500 hover:text-slate-800'
          ]"
        >
          {{ f === 'ALL' ? t('allFilter') : f === 'PENDING' ? t('filterPending') : t('filterProcessed') }}
        </button>
      </div>

      <div class="space-y-3 max-h-[68vh] overflow-y-auto pr-1">
        <div v-if="filteredExpenses.length === 0" class="p-8 text-center text-xs text-slate-400">
          {{ t('noMatchingData') }}
        </div>

        <div
          v-for="ex in filteredExpenses"
          :key="ex.id"
          class="p-4 rounded-xl border border-slate-200/90 hover:border-slate-300 space-y-2 text-xs transition"
        >
          <div class="flex items-center justify-between gap-2">
            <div class="flex items-center gap-1.5 flex-wrap">
              <span class="px-2 py-0.5 rounded-md bg-blue-50 text-blue-800 font-bold text-[10.5px]">
                {{ te(ex.expense_type) }}
              </span>
              <span class="font-mono font-bold text-slate-800 bg-slate-100 px-2 py-0.5 rounded-md text-[11px]">
                {{ ex.vehicle_plate }}
              </span>
            </div>
            <span
              :class="[
                'px-2.5 py-0.5 rounded-full text-[10px] font-bold',
                ex.approval_status === 'APPROVED'
                  ? 'bg-emerald-100 text-emerald-800'
                  : ex.approval_status === 'REJECTED'
                  ? 'bg-rose-100 text-rose-800'
                  : 'bg-amber-100 text-amber-800'
              ]"
            >
              {{ te(ex.approval_status) }}
            </span>
          </div>

          <div class="flex items-baseline justify-between gap-2">
            <span class="font-semibold text-slate-700">👨‍✈️ {{ ex.driver_name }}</span>
            <span class="text-sm font-extrabold font-mono text-emerald-700">
              {{ Math.round(ex.amount_vnd).toLocaleString() }} {{ t('currencyVnd') }}
            </span>
          </div>

          <div v-if="ex.trip_title" class="text-[11px] text-slate-500 truncate">
            🧭 [{{ ex.trip_code }}] {{ ex.trip_title }}
          </div>
          <div v-if="ex.note" class="p-2 rounded-lg bg-slate-50 border border-slate-100 text-slate-700 text-[11px]">
            🧾 {{ ex.note }}
          </div>

          <div v-if="resolveMediaUrl(ex.receipt_url)" class="pt-0.5 flex items-center gap-2">
            <button
              type="button"
              @click="previewLightboxUrl = resolveMediaUrl(ex.receipt_url)"
              class="inline-flex items-center gap-2 px-2.5 py-1.5 rounded-xl bg-indigo-50 hover:bg-indigo-100 border border-indigo-200 text-indigo-800 font-bold text-[11px] transition"
            >
              <span>🔍 Xem nhanh hóa đơn S3</span>
            </button>
            <a
              :href="resolveMediaUrl(ex.receipt_url)"
              target="_blank"
              rel="noopener"
              class="text-[11px] font-bold text-blue-600 hover:underline"
            >
              ↗ Tab mới
            </a>
          </div>

          <div v-if="ex.approval_status === 'PENDING'" class="flex items-center gap-2 pt-1">
            <button
              @click="decideExpense(ex.id, 'APPROVED', ex.driver_name)"
              class="px-3.5 py-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold transition shadow-2xs"
            >
              ✓ {{ t('approve') }}
            </button>
            <button
              @click="decideExpense(ex.id, 'REJECTED', ex.driver_name)"
              class="px-3.5 py-1.5 rounded-xl bg-slate-100 hover:bg-rose-50 hover:text-rose-700 text-slate-700 font-bold transition"
            >
              ✕ {{ t('reject') }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- 3. Smart Fleet Alerts Management -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-5 space-y-4">
      <div class="flex flex-wrap items-start justify-between gap-2">
        <div>
          <h2 class="text-sm font-bold text-slate-900">{{ t('alertsCenterTitle') }}</h2>
          <p class="text-xs text-slate-500 mt-0.5">{{ t('alertsCenterSub') }}</p>
        </div>
        <div class="flex items-center gap-2">
          <button
            v-if="unackedAlertCount > 0"
            type="button"
            @click="bulkAckAllAlerts"
            class="px-3 py-1.5 rounded-xl bg-blue-600 hover:bg-blue-700 text-white text-xs font-bold shadow-2xs transition"
          >
            ✓ {{ t('alertsBulkAckBtn', { count: unackedAlertCount }) }}
          </button>
          <button
            @click="sendTestSos"
            class="px-3 py-1.5 rounded-xl bg-rose-600 hover:bg-rose-700 text-white text-xs font-bold shadow-2xs transition shrink-0"
          >
            {{ t('triggerTestSosBtn') }}
          </button>
        </div>
      </div>

      <div class="flex items-center gap-1 bg-slate-100 p-1 rounded-xl w-fit text-xs">
        <button
          v-for="f in (['ALL', 'PENDING', 'PROCESSED'] as const)"
          :key="f"
          @click="alertFilter = f"
          :class="[
            'px-3 py-1 rounded-lg font-semibold transition',
            alertFilter === f ? 'bg-white text-slate-900 shadow-2xs' : 'text-slate-500 hover:text-slate-800'
          ]"
        >
          {{ f === 'ALL' ? t('allFilter') : f === 'PENDING' ? t('filterPending') : t('filterProcessed') }}
        </button>
      </div>

      <div class="space-y-3 max-h-[68vh] overflow-y-auto pr-1">
        <div
          v-for="al in filteredAlerts"
          :key="al.id"
          :class="[
            'p-4 rounded-xl border text-xs space-y-1.5 transition',
            al.is_acknowledged
              ? 'bg-slate-50 border-slate-200 opacity-70'
              : al.severity === 'CRITICAL'
              ? 'bg-rose-50/80 border-rose-200'
              : 'bg-amber-50/80 border-amber-200'
          ]"
        >
          <div class="flex items-center justify-between gap-2">
            <span class="font-bold px-2 py-0.5 rounded-md bg-blue-600 text-white text-[10px]">
              {{ te(al.alert_type) }} • {{ al.vehicle_plate || te('SYSTEM') }}
            </span>
            <button
              v-if="!al.is_acknowledged"
              @click="ackAlert(al.id, al.vehicle_plate)"
              class="px-3 py-1 rounded-lg bg-white border border-slate-300 font-bold text-slate-800 hover:bg-slate-100 transition"
            >
              {{ t('ackAlertBtn') }}
            </button>
            <span v-else class="text-emerald-700 font-bold">{{ t('ackedLabel') }}</span>
          </div>

          <div class="font-bold text-slate-900">
            {{ locale === 'ja' ? al.title_ja : locale === 'en' ? al.title_en : al.title_vi }}
          </div>
          <div class="text-slate-600 leading-relaxed">
            {{ locale === 'ja' ? al.message_ja : locale === 'en' ? al.message_en : al.message_vi }}
          </div>
        </div>
      </div>
    </div>

    <!-- Inline S3 Selfie & Receipt Lightbox Modal -->
    <Teleport to="body">
      <div
        v-if="previewLightboxUrl"
        @click="previewLightboxUrl = ''"
        class="fixed inset-0 z-[100] bg-blue-950/75 backdrop-blur-xs flex items-center justify-center p-4"
      >
        <div class="relative max-w-3xl w-full flex flex-col items-center gap-3" @click.stop>
          <img :src="previewLightboxUrl" class="max-h-[82vh] rounded-2xl shadow-2xl object-contain bg-white p-1" alt="S3 Preview" />
          <div class="flex items-center gap-2">
            <a
              :href="previewLightboxUrl"
              target="_blank"
              rel="noopener"
              class="px-4 py-2 rounded-xl bg-blue-600 hover:bg-blue-500 text-white text-xs font-bold shadow"
            >
              ↗ Mở ảnh gốc
            </a>
            <button
              type="button"
              @click="previewLightboxUrl = ''"
              class="px-4 py-2 rounded-xl bg-white hover:bg-slate-100 text-slate-800 text-xs font-bold shadow"
            >
              ✕ Đóng
            </button>
          </div>
        </div>
      </div>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import { Search } from 'lucide-vue-next'

const { t, te, locale, apiFetch, resolveMediaUrl, lastEvent } = useAppState()
const toast = useToast()
const attendanceList = ref<any[]>([])
const expensesList = ref<any[]>([])
const alerts = ref<any[]>([])
const attSearch = ref('')
const previewLightboxUrl = ref('')

const attFilter = ref<'ALL' | 'PENDING' | 'PROCESSED'>('ALL')
const expFilter = ref<'ALL' | 'PENDING' | 'PROCESSED'>('ALL')
const alertFilter = ref<'ALL' | 'PENDING' | 'PROCESSED'>('ALL')

const pendingCount = computed(() => attendanceList.value.filter(x => x.approval_status === 'PENDING').length)
const pendingExpenseCount = computed(() => expensesList.value.filter(x => x.approval_status === 'PENDING').length)
const unackedAlertCount = computed(() => alerts.value.filter(x => !x.is_acknowledged).length)

const filteredAttendance = computed(() => {
  const kw = attSearch.value.trim().toLowerCase()
  return attendanceList.value.filter(x => {
    if (attFilter.value === 'PENDING' && x.approval_status !== 'PENDING') return false
    if (attFilter.value === 'PROCESSED' && x.approval_status === 'PENDING') return false
    if (!kw) return true
    return `${x.driver_name || ''} ${x.vehicle_plate || ''} ${x.passenger_name || ''}`.toLowerCase().includes(kw)
  })
})

const filteredAlerts = computed(() => {
  if (alertFilter.value === 'PENDING') return alerts.value.filter(x => !x.is_acknowledged)
  if (alertFilter.value === 'PROCESSED') return alerts.value.filter(x => x.is_acknowledged)
  return alerts.value
})

const filteredExpenses = computed(() => {
  if (expFilter.value === 'PENDING') return expensesList.value.filter(x => x.approval_status === 'PENDING')
  if (expFilter.value === 'PROCESSED') return expensesList.value.filter(x => x.approval_status !== 'PENDING')
  return expensesList.value
})

const loadAll = async () => {
  const [attRes, expRes, alRes] = await Promise.all([
    apiFetch('/attendance'),
    apiFetch('/expenses').catch(() => ({ data: [] })),
    apiFetch('/fleet/alerts')
  ])
  attendanceList.value = attRes.data
  expensesList.value = expRes.data || []
  alerts.value = alRes.data
}

const decideExpense = async (id: string, decision: 'APPROVED' | 'REJECTED', driverName: string) => {
  await apiFetch(`/expenses/${id}/approve`, {
    method: 'POST',
    body: JSON.stringify({ decision })
  })
  if (decision === 'APPROVED') toast.success(t('toastExpApproved', { name: driverName }))
  else toast.info(t('toastExpRejected', { name: driverName }))
  await loadAll()
}

const bulkApproveExpenses = async () => {
  await apiFetch('/expenses/approve-all', { method: 'POST' })
  toast.success(t('toastBulkApproved'))
  await loadAll()
}

const decideAttendance = async (id: string, decision: 'APPROVED' | 'REJECTED', driverName: string) => {
  await apiFetch(`/attendance/${id}/approve`, {
    method: 'POST',
    body: JSON.stringify({ decision })
  })
  if (decision === 'APPROVED') toast.success(t('toastOtApproved', { name: driverName }))
  else toast.info(t('toastOtRejected', { name: driverName }))
  await loadAll()
}

const bulkApprovePending = async () => {
  await apiFetch('/attendance/approve-all', { method: 'POST' })
  toast.success(t('toastBulkApproved'))
  await loadAll()
}

const ackAlert = async (id: string, plate?: string) => {
  await apiFetch(`/fleet/alerts/${id}/acknowledge`, { method: 'PATCH' })
  toast.success(t('toastAlertAcked'), plate || undefined)
  await loadAll()
}

const bulkAckAllAlerts = async () => {
  await apiFetch('/fleet/alerts/acknowledge-all', { method: 'POST' })
  toast.success(t('toastBulkAcked'))
  await loadAll()
}

const sendTestSos = async () => {
  await apiFetch('/fleet/alerts/sos', {
    method: 'POST',
    body: JSON.stringify({
      lat: 21.0315,
      lng: 105.8135,
      note: 'SOS Alert Test from Web Console'
    })
  })
  toast.error(t('toastSosSent'))
  await loadAll()
}

watch(lastEvent, () => loadAll())
onMounted(() => loadAll())
</script>
