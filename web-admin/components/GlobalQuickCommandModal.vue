<template>
  <Teleport to="body">
    <div
      v-if="modelValue"
      @click.self="close"
      class="fixed inset-0 z-[90] bg-blue-950/40 backdrop-blur-[2px] flex items-start justify-center pt-[9vh] px-4"
    >
      <div class="w-full max-w-2xl bg-white rounded-3xl border border-slate-200 shadow-2xl shadow-blue-950/25 overflow-hidden text-xs">
        <!-- Search Input Header -->
        <div class="px-4 py-3.5 bg-gradient-to-r from-slate-900 via-blue-950 to-indigo-950 text-white flex items-center gap-3">
          <Search class="w-4 h-4 text-cyan-200 shrink-0" />
          <input
            ref="inputRef"
            v-model="keyword"
            @input="onInput"
            @keydown.esc="close"
            :placeholder="L.placeholder"
            class="flex-1 bg-transparent text-white placeholder:text-blue-200/80 text-sm font-semibold outline-none"
          />
          <span v-if="loading" class="text-[11px] text-cyan-200 font-mono">...</span>
          <button
            type="button"
            @click="close"
            class="px-2 py-0.5 rounded-lg bg-white/15 hover:bg-white/25 text-[10px] font-mono font-bold text-white"
          >
            ESC
          </button>
        </div>

        <div class="max-h-[68vh] overflow-y-auto p-3.5 space-y-3.5">
          <!-- Default Quick Actions when input is empty -->
          <div v-if="!keyword.trim()" class="space-y-2">
            <div class="px-2 text-[10.5px] font-extrabold uppercase tracking-wider text-slate-400">
              {{ L.quickActionsTitle }}
            </div>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
              <button
                v-for="act in quickShortcuts"
                :key="act.to"
                type="button"
                @click="go(act.to)"
                class="p-3 rounded-2xl border border-slate-200/90 hover:border-blue-400 hover:bg-blue-50/50 text-left flex items-center justify-between transition"
              >
                <div>
                  <div class="font-extrabold text-slate-900">{{ act.title }}</div>
                  <div class="text-[11px] text-slate-500 mt-0.5">{{ act.sub }}</div>
                </div>
                <ArrowUpRight class="w-4 h-4 text-blue-800 shrink-0" />
              </button>
            </div>
          </div>

          <!-- Grouped Instant Search Results -->
          <template v-else>
            <div v-if="!loading && isEmptyResult" class="py-8 text-center text-slate-400 font-medium">
              {{ L.emptyMsg }} "{{ keyword }}"
            </div>

            <!-- 1. Vehicles -->
            <div v-if="results.vehicles.length" class="space-y-1.5">
              <div class="px-2 text-[10.5px] font-extrabold uppercase tracking-wider text-blue-700">
                🚘 {{ L.secVehicles }}
              </div>
              <div
                v-for="v in results.vehicles"
                :key="v.id"
                class="p-2.5 rounded-xl border border-slate-200/90 hover:border-blue-300 bg-slate-50/60 hover:bg-white flex items-center justify-between gap-2 transition"
              >
                <div class="min-w-0">
                  <div class="font-extrabold text-slate-900 font-mono">
                    {{ v.plate_number }}
                    <span class="font-sans font-semibold text-slate-600">• {{ v.subtitle }}</span>
                  </div>
                  <div class="text-[10.5px] text-slate-500">{{ te(v.category) }} • {{ te(v.status) }}</div>
                </div>
                <div class="flex items-center gap-1.5 shrink-0">
                  <button
                    type="button"
                    @click="go(`/fleet?plate=${encodeURIComponent(v.plate_number)}`)"
                    class="px-2.5 py-1 rounded-lg bg-blue-800 hover:bg-blue-900 text-white font-bold text-[11px]"
                  >
                    📍 Map
                  </button>
                  <button
                    type="button"
                    @click="go(`/dispatch?q=${encodeURIComponent(v.plate_number)}`)"
                    class="px-2.5 py-1 rounded-lg bg-indigo-50 hover:bg-indigo-100 text-indigo-800 font-bold text-[11px]"
                  >
                    📅 {{ L.btnSchedule }}
                  </button>
                  <button
                    type="button"
                    @click="go(`/masters/vehicles/${v.id}`)"
                    class="px-2 py-1 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold text-[11px]"
                  >
                    Master
                  </button>
                </div>
              </div>
            </div>

            <!-- 2. Trips -->
            <div v-if="results.trips.length" class="space-y-1.5">
              <div class="px-2 text-[10.5px] font-extrabold uppercase tracking-wider text-indigo-700">
                🧭 {{ L.secTrips }}
              </div>
              <div
                v-for="tr in results.trips"
                :key="tr.id"
                class="p-2.5 rounded-xl border border-slate-200/90 hover:border-indigo-300 bg-slate-50/60 hover:bg-white flex items-center justify-between gap-2 transition"
              >
                <div class="min-w-0">
                  <div class="font-extrabold text-slate-900 truncate">
                    <span class="font-mono text-indigo-700">[{{ tr.code }}]</span> {{ tr.title }}
                  </div>
                  <div class="text-[10.5px] text-slate-500">
                    {{ fmtDt(tr.scheduled_start) }} • {{ tr.vehicle_plate || '-' }} • {{ te(tr.status) }}
                  </div>
                </div>
                <div class="flex items-center gap-1.5 shrink-0">
                  <button
                    type="button"
                    @click="go(`/dispatch?trip_id=${tr.id}`)"
                    class="px-2.5 py-1 rounded-lg bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-[11px]"
                  >
                    📅 {{ L.btnOpenTrip }}
                  </button>
                  <button
                    type="button"
                    @click="go(`/chat?trip_id=${tr.id}`)"
                    class="px-2.5 py-1 rounded-lg bg-emerald-50 hover:bg-emerald-100 text-emerald-800 border border-emerald-200 font-bold text-[11px]"
                  >
                    💬 Chat
                  </button>
                </div>
              </div>
            </div>

            <!-- 3. Drivers -->
            <div v-if="results.drivers.length" class="space-y-1.5">
              <div class="px-2 text-[10.5px] font-extrabold uppercase tracking-wider text-emerald-700">
                👨‍✈️ {{ L.secDrivers }}
              </div>
              <button
                v-for="d in results.drivers"
                :key="d.id"
                type="button"
                @click="go(`/masters/drivers/${d.id}`)"
                class="w-full p-2.5 rounded-xl border border-slate-200/90 hover:border-emerald-300 bg-slate-50/60 hover:bg-white flex items-center justify-between gap-2 text-left transition"
              >
                <div class="min-w-0">
                  <div class="font-extrabold text-slate-900">{{ d.full_name }}</div>
                  <div class="text-[10.5px] text-slate-500 font-mono">
                    📞 {{ d.phone || '-' }}
                    <span v-if="d.previous_phone" class="text-amber-700"> (Old: {{ d.previous_phone }})</span>
                    <span v-if="d.vehicle_plate" class="text-blue-700"> • 🚘 {{ d.vehicle_plate }}</span>
                  </div>
                </div>
                <ArrowUpRight class="w-4 h-4 text-slate-400 shrink-0" />
              </button>
            </div>

            <!-- 4. Customers -->
            <div v-if="results.customers.length" class="space-y-1.5">
              <div class="px-2 text-[10.5px] font-extrabold uppercase tracking-wider text-sky-700">
                👤 {{ L.secCustomers }}
              </div>
              <button
                v-for="c in results.customers"
                :key="c.id"
                type="button"
                @click="go(`/masters/customers/${c.id}`)"
                class="w-full p-2.5 rounded-xl border border-slate-200/90 hover:border-sky-300 bg-slate-50/60 hover:bg-white flex items-center justify-between gap-2 text-left transition"
              >
                <div class="min-w-0">
                  <div class="font-extrabold text-slate-900">
                    {{ c.full_name }}
                    <span v-if="c.company_name" class="font-semibold text-slate-500">• {{ c.company_name }}</span>
                  </div>
                  <div class="text-[10.5px] text-slate-500 font-mono">
                    📞 {{ c.phone || '-' }}
                    <span v-if="c.previous_phone" class="text-amber-700"> (Old: {{ c.previous_phone }})</span>
                    • {{ te(c.customer_tier) }}
                  </div>
                </div>
                <ArrowUpRight class="w-4 h-4 text-slate-400 shrink-0" />
              </button>
            </div>
          </template>
        </div>
      </div>
    </div>
  </Teleport>
</template>

<script setup lang="ts">
import { ArrowUpRight, Search } from 'lucide-vue-next'

const props = defineProps<{ modelValue: boolean }>()
const emit = defineEmits<{ (e: 'update:modelValue', val: boolean): void }>()

const { locale, te, apiFetch } = useAppState()
const inputRef = ref<HTMLInputElement | null>(null)
const keyword = ref('')
const loading = ref(false)
let debounceTimer: ReturnType<typeof setTimeout> | null = null

const results = reactive<{
  vehicles: any[]
  trips: any[]
  drivers: any[]
  customers: any[]
}>({
  vehicles: [],
  trips: [],
  drivers: [],
  customers: []
})

const L = computed(() => {
  if (locale.value === 'ja') {
    return {
      placeholder: '車両番号・予約番号・運転手・顧客・旧電話番号を瞬時に検索...',
      quickActionsTitle: 'クイック移動ショートカット',
      emptyMsg: '該当するデータが見つかりません:',
      secVehicles: '車両 (Vehicles)',
      secTrips: '配車スケジュール (Trips)',
      secDrivers: '運転手 (Drivers)',
      secCustomers: '顧客・乗客 (Customers)',
      btnSchedule: '配車表',
      btnOpenTrip: '開く'
    }
  }
  if (locale.value === 'en') {
    return {
      placeholder: 'Instant search: Plate, Trip code, Driver, Customer, or Previous Phone...',
      quickActionsTitle: 'Quick Navigation Shortcuts',
      emptyMsg: 'No results matching',
      secVehicles: 'Vehicles',
      secTrips: 'Dispatch Trips',
      secDrivers: 'Chauffeurs',
      secCustomers: 'Customers & Executives',
      btnSchedule: 'Schedule',
      btnOpenTrip: 'Open'
    }
  }
  return {
    placeholder: 'Tìm siêu tốc: Biển số xe, Mã chuyến, Tài xế, Khách hàng, SĐT mới/cũ...',
    quickActionsTitle: 'Phím tắt điều hướng nhanh (Ctrl + K)',
    emptyMsg: 'Không tìm thấy kết quả khớp với',
    secVehicles: 'Phương tiện (Xe)',
    secTrips: 'Chuyến đi & Lịch điều phối',
    secDrivers: 'Đội ngũ Tài xế',
    secCustomers: 'Khách hàng & Chuyên gia',
    btnSchedule: 'Lịch xe',
    btnOpenTrip: 'Mở lịch'
  }
})

const quickShortcuts = computed(() => [
  {
    to: '/dispatch',
    title: locale.value === 'ja' ? '📅 配車カレンダーを開く' : locale.value === 'en' ? '📅 Dispatch Calendar Matrix' : '📅 Mở Lịch Điều phối',
    sub: locale.value === 'ja' ? '新規配車・定期予約・予備車切替' : locale.value === 'en' ? 'Create trips, recurrence & backup swap' : 'Tạo chuyến mới, lặp lịch & đổi xe dự phòng'
  },
  {
    to: '/fleet',
    title: locale.value === 'ja' ? '🗺️ ライブ車両マップ＆渋滞冠水統計' : locale.value === 'en' ? '🗺️ Live Fleet Map & 3rd-Party Hazards' : '🗺️ Bản đồ Đội xe & Thống kê Ngập/Tắc',
    sub: locale.value === 'ja' ? 'GPS追跡・Open-Meteo冠水・駐車監視' : locale.value === 'en' ? 'Live GPS, Open-Meteo flood & Parked Watch' : 'Theo dõi GPS, Open-Meteo & khóa Đỗ chờ'
  },
  {
    to: '/approvals',
    title: locale.value === 'ja' ? '✅ ワンタップ残業・経費承認' : locale.value === 'en' ? '✅ 1-Tap OT & Expense Approvals' : '✅ Duyệt OT & Chi phí 1 chạm',
    sub: locale.value === 'ja' ? 'GPS×メーター二重照合＆S3領収書確認' : locale.value === 'en' ? 'Dual GPS-Odometer check & S3 receipts' : 'Đối soát kép Odometer vs GPS & xem hóa đơn S3'
  },
  {
    to: '/notifications',
    title: locale.value === 'ja' ? '🔔 通知履歴・管理センター' : locale.value === 'en' ? '🔔 Notification History & Manager' : '🔔 Lịch sử & Quản lý Thông báo',
    sub: locale.value === 'ja' ? '種別件数・検索フィルター・一斉配信' : locale.value === 'en' ? 'Per-type counts, filters & broadcast' : 'Đếm theo loại, lọc nâng cao & gửi thông báo'
  },
  {
    to: '/chat',
    title: locale.value === 'ja' ? '💬 3言語自動翻訳チャット' : locale.value === 'en' ? '💬 3-Language Auto-Translated Chat' : '💬 Tin nhắn Chat dịch tự động',
    sub: locale.value === 'ja' ? '日⇄英⇄越 リアルタイム運行連絡' : locale.value === 'en' ? 'VI ⇄ EN ⇄ JA per-trip messaging' : 'Liên lạc theo chuyến Việt ⇄ Anh ⇄ Nhật'
  },
  {
    to: '/masters/app-versions',
    title: locale.value === 'ja' ? '📱 アプリ版管理 (Android & iOS)' : locale.value === 'en' ? '📱 Mobile App Versions (Android & iOS)' : '📱 Quản lý & Tải nhanh App (Android / iOS)',
    sub: locale.value === 'ja' ? 'DEV / PRODUCTION ビルド配布・QRコード' : locale.value === 'en' ? 'DEV & PRODUCTION release links & QR download' : 'Quản lý bản DEV & PRODUCTION kèm link tải 1 chạm'
  }
])

const isEmptyResult = computed(
  () =>
    results.vehicles.length === 0 &&
    results.trips.length === 0 &&
    results.drivers.length === 0 &&
    results.customers.length === 0
)

const fmtDt = (iso?: string) => {
  if (!iso) return ''
  try {
    return new Date(iso).toLocaleString([], { month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' })
  } catch {
    return ''
  }
}

const close = () => {
  emit('update:modelValue', false)
}

const go = (url: string) => {
  close()
  navigateTo(url)
}

const runSearch = async () => {
  const q = keyword.value.trim()
  if (!q) {
    results.vehicles = []
    results.trips = []
    results.drivers = []
    results.customers = []
    return
  }
  loading.value = true
  try {
    const res = await apiFetch(`/search/quick?q=${encodeURIComponent(q)}`)
    if (res?.data) {
      results.vehicles = res.data.vehicles || []
      results.trips = res.data.trips || []
      results.drivers = res.data.drivers || []
      results.customers = res.data.customers || []
    }
  } catch {
  } finally {
    loading.value = false
  }
}

const onInput = () => {
  if (debounceTimer) clearTimeout(debounceTimer)
  debounceTimer = setTimeout(runSearch, 150)
}

watch(
  () => props.modelValue,
  (open) => {
    if (open) {
      nextTick(() => inputRef.value?.focus())
    }
  }
)
</script>
