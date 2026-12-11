<template>
  <div class="space-y-4">
    <MasterModuleBar resource="branches" mode="list" />

    <!-- KPI Row (SCR_WEB_014) -->
    <div class="grid grid-cols-1 sm:grid-cols-3 gap-3.5">
      <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-4 flex items-center justify-between gap-3">
        <div>
          <div class="text-[11px] font-bold uppercase tracking-wider text-slate-500">{{ L.kpiTotal }}</div>
          <div class="text-2xl font-black text-slate-900 mt-0.5">{{ meta.total_branches }}</div>
        </div>
        <div class="w-10 h-10 rounded-xl bg-blue-50 text-blue-800 flex items-center justify-center shrink-0">
          <GitBranch class="w-5 h-5" />
        </div>
      </div>

      <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-4 flex items-center justify-between gap-3">
        <div>
          <div class="text-[11px] font-bold uppercase tracking-wider text-slate-500">{{ L.kpiActive }}</div>
          <div class="text-2xl font-black text-emerald-700 mt-0.5">{{ meta.active_branches }}</div>
        </div>
        <div class="w-10 h-10 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center shrink-0">
          <CheckCircle2 class="w-5 h-5" />
        </div>
      </div>

      <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-4 flex items-center justify-between gap-3">
        <div>
          <div class="text-[11px] font-bold uppercase tracking-wider text-slate-500">{{ L.kpiResources }}</div>
          <div class="text-2xl font-black text-indigo-700 mt-0.5">
            {{ meta.assigned_vehicles }} 🚘 / {{ meta.assigned_drivers }} 👨‍✈️
          </div>
        </div>
        <div class="w-10 h-10 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center shrink-0">
          <Users class="w-5 h-5" />
        </div>
      </div>
    </div>

    <!-- Main Branch Management Table Card -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
      <div class="px-4 sm:px-5 py-3.5 border-b border-slate-200 flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 class="text-sm font-extrabold text-slate-900 flex items-center gap-2">
            <GitBranch class="w-4 h-4 text-blue-800" />
            <span>{{ L.pageTitle }}</span>
          </h1>
          <p class="text-xs text-slate-500 mt-0.5">{{ L.pageSub }}</p>
        </div>

        <button type="button" @click="openCreateModal()" class="ui-btn-primary">
          <Plus class="w-4 h-4 shrink-0" />
          <span>{{ L.btnAdd }}</span>
        </button>
      </div>

      <!-- Labeled Filter & Search Bar -->
      <div class="ui-filter-panel">
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3 items-end">
          <div class="lg:col-span-2">
            <label class="ui-filter-label">
              <Search class="w-3 h-3 text-blue-800" />
              <span>{{ L.searchLabel }}</span>
            </label>
            <div class="relative">
              <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
              <input
                v-model="filters.q"
                @input="onSearchInput"
                :placeholder="L.searchPh"
                :class="['ui-filter-input pl-8 pr-7', filters.q.trim() ? 'ui-filter-input-active' : '']"
              />
              <button
                v-if="filters.q"
                type="button"
                @click="filters.q = ''; fetchBranchesList()"
                class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
              >
                ✕
              </button>
            </div>
          </div>

          <div>
            <label class="ui-filter-label">{{ L.statusLabel }}</label>
            <UiSelect v-model="filters.status" :options="statusFilterOptions" compact />
          </div>

          <div class="flex items-center justify-end">
            <button
              v-if="filters.q || filters.status !== 'ALL'"
              type="button"
              @click="filters.q = ''; filters.status = 'ALL'; fetchBranchesList()"
              class="h-9 px-3 rounded-xl bg-white hover:bg-rose-50 border border-slate-200 text-xs font-bold text-slate-600 hover:text-rose-700 inline-flex items-center gap-1.5 transition"
            >
              <RotateCcw class="w-3.5 h-3.5" />
              <span>{{ t('btnResetFilters') }}</span>
            </button>
          </div>
        </div>
      </div>

      <div class="overflow-x-auto">
        <div v-if="loading && rows.length === 0" class="p-6 space-y-2.5">
          <div v-for="n in 4" :key="n" class="animate-pulse h-12 bg-slate-100 rounded-xl"></div>
        </div>

        <div v-else-if="!loading && rows.length === 0" class="p-12 text-center text-xs text-slate-400">
          {{ t('noMatchingData') }}
        </div>

        <table v-else class="w-full min-w-[820px] text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold">
            <tr>
              <th class="p-3.5">{{ L.colCode }}</th>
              <th class="p-3.5">{{ L.colName }}</th>
              <th class="p-3.5">{{ L.colRegion }}</th>
              <th class="p-3.5">{{ L.colManager }}</th>
              <th class="p-3.5">{{ L.colResources }}</th>
              <th class="p-3.5">{{ L.colStatus }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="b in rows" :key="b.id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5 font-mono font-extrabold text-slate-900">
                <span class="inline-flex items-center gap-2 px-2.5 py-1 rounded-lg bg-slate-100 border border-slate-200">
                  <span class="w-2.5 h-2.5 rounded-full shrink-0" :style="{ backgroundColor: b.dot_color || '#2563EB' }"></span>
                  <span>{{ b.code }}</span>
                </span>
              </td>
              <td class="p-3.5">
                <div class="font-bold text-slate-900">{{ localizedName(b) }}</div>
                <div class="text-[11px] text-slate-500 mt-0.5">
                  {{ [b.name_vi, b.name_ja, b.name_en].filter(Boolean).join(' • ') }}
                </div>
              </td>
              <td class="p-3.5 text-slate-700">
                <div>{{ b.operating_region || '—' }}</div>
                <div v-if="b.address" class="text-[11px] text-slate-400 truncate max-w-[220px]" :title="b.address">📍 {{ b.address }}</div>
              </td>
              <td class="p-3.5">
                <div class="font-semibold text-slate-800">{{ b.manager_name || '—' }}</div>
                <div class="text-[11px] font-mono text-slate-500">{{ b.phone || '' }}</div>
              </td>
              <td class="p-3.5 font-mono text-[11px] font-bold">
                <span class="px-2 py-0.5 rounded bg-blue-50 text-blue-700 mr-1">{{ b.vehicle_count ?? 0 }} 🚘</span>
                <span class="px-2 py-0.5 rounded bg-emerald-50 text-emerald-700">{{ b.driver_count ?? 0 }} 👨‍✈️</span>
              </td>
              <td class="p-3.5">
                <button
                  type="button"
                  :disabled="togglingId === b.id"
                  @click="toggleStatus(b)"
                  :class="[
                    'px-2.5 py-1 rounded-full text-[10.5px] font-bold inline-flex items-center gap-1 border transition',
                    b.is_active
                      ? 'bg-emerald-50 text-emerald-800 border-emerald-200 hover:bg-emerald-100'
                      : 'bg-slate-100 text-slate-600 border-slate-200 hover:bg-slate-200'
                  ]"
                >
                  <Loader2 v-if="togglingId === b.id" class="w-3 h-3 animate-spin" />
                  <span>{{ b.is_active ? L.statusActive : L.statusPaused }}</span>
                </button>
              </td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <button type="button" @click="openEditModal(b)" class="ui-btn-table-edit">
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </button>
                  <button type="button" @click="deleteBranch(b)" :disabled="deletingId === b.id" class="ui-btn-table-delete">
                    <Loader2 v-if="deletingId === b.id" class="w-3.5 h-3.5 animate-spin" />
                    <Trash2 v-else class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Email Delivery Audit Trail ([M], BU, OTP, Welcome Credentials) -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
      <div class="px-4 sm:px-5 py-3 border-b border-slate-200 flex items-center justify-between gap-2">
        <div class="flex items-center gap-2">
          <Mail class="w-4 h-4 text-indigo-600" />
          <span class="text-xs font-extrabold text-slate-900">{{ L.emailAuditTitle }}</span>
        </div>
        <button
          type="button"
          :disabled="loadingEmails"
          @click="fetchEmailLogs"
          class="ui-btn-secondary"
        >
          <Loader2 v-if="loadingEmails" class="w-3.5 h-3.5 animate-spin" />
          <RotateCcw v-else class="w-3.5 h-3.5" />
          <span>{{ L.refreshBtn }}</span>
        </button>
      </div>
      <div class="overflow-x-auto max-h-72">
        <table class="w-full min-w-[740px] text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0">
            <tr>
              <th class="p-3">{{ L.emailColTime }}</th>
              <th class="p-3">{{ L.emailColTemplate }}</th>
              <th class="p-3">{{ L.emailColRecipient }}</th>
              <th class="p-3">{{ L.emailColSubject }}</th>
              <th class="p-3">{{ L.emailColProvider }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-if="emailLogs.length === 0">
              <td colspan="5" class="p-6 text-center text-slate-400">{{ t('noMatchingData') }}</td>
            </tr>
            <tr v-for="em in emailLogs" :key="em.id" class="hover:bg-slate-50/70">
              <td class="p-3 font-mono text-[11px] text-slate-500 whitespace-nowrap">{{ new Date(em.created_at).toLocaleString() }}</td>
              <td class="p-3 font-mono font-bold text-indigo-700">{{ em.template_id }} • {{ em.recipient_lang.toUpperCase() }}</td>
              <td class="p-3 font-semibold text-slate-800">{{ em.recipient_email }}</td>
              <td class="p-3">
                <div class="font-bold text-slate-900 truncate max-w-[320px]">{{ em.subject }}</div>
                <div class="text-[10.5px] text-slate-500 truncate max-w-[320px]">{{ em.body_preview }}</div>
              </td>
              <td class="p-3">
                <span
                  :class="[
                    'px-2 py-0.5 rounded-full text-[10px] font-bold',
                    em.status === 'SENT'
                      ? 'bg-emerald-100 text-emerald-800'
                      : em.status === 'FAILED'
                      ? 'bg-rose-100 text-rose-800'
                      : 'bg-sky-100 text-sky-800'
                  ]"
                >
                  {{ em.provider }} • {{ em.status }}
                </span>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Create / Edit Branch Modal (SCR_WEB_014) -->
    <UiModal
      v-model="showModal"
      size="lg"
      :title="editingId ? L.modalEditTitle : L.modalCreateTitle"
      :badge="editingId ? form.code : 'NEW'"
    >
      <form @submit.prevent="saveBranch" novalidate class="space-y-4 text-xs">
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-3.5">
          <UiField :label="L.fieldCode" required :error="branchFv.errorOf('code')">
            <input
              v-model="form.code"
              :disabled="Boolean(editingId)"
              maxlength="15"
              @input="form.code = form.code.toUpperCase().replace(/\s+/g, '')"
              @focusout="branchFv.touch('code')"
              @keydown.enter="branchFv.onEnter('code', $event, saveBranch)"
              placeholder="DANANG"
              :class="['ui-input font-mono uppercase', editingId ? 'bg-slate-100 text-slate-500 cursor-not-allowed' : '', branchFv.hasError('code') ? 'ui-input-error' : '']"
            />
          </UiField>

          <UiField :label="L.statusLabel" required>
            <select v-model="form.is_active" class="ui-input">
              <option :value="true">{{ L.statusActive }}</option>
              <option :value="false">{{ L.statusPaused }}</option>
            </select>
          </UiField>

          <UiField :label="L.fieldDotColor">
            <div class="flex items-center gap-2">
              <input v-model="form.dot_color" type="color" class="w-10 h-9 rounded-lg border border-slate-200 cursor-pointer p-0.5 bg-white" />
              <input v-model="form.dot_color" class="ui-input font-mono flex-1" />
            </div>
          </UiField>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-3 gap-3.5">
          <UiField :label="L.fieldNameVi" required :error="branchFv.errorOf('name_vi')">
            <input
              v-model="form.name_vi"
              maxlength="100"
              @focusout="branchFv.touch('name_vi')"
              @keydown.enter="branchFv.onEnter('name_vi', $event, saveBranch)"
              placeholder="Chi nhánh Đà Nẵng"
              :class="['ui-input', branchFv.hasError('name_vi') ? 'ui-input-error' : '']"
            />
          </UiField>

          <UiField :label="L.fieldNameJa" show-optional>
            <input v-model="form.name_ja" maxlength="100" placeholder="ダナン拠点" class="ui-input" />
          </UiField>

          <UiField :label="L.fieldNameEn" show-optional>
            <input v-model="form.name_en" maxlength="100" placeholder="Da Nang Branch" class="ui-input" />
          </UiField>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-3 gap-3.5">
          <UiField :label="L.fieldRegion" show-optional>
            <input v-model="form.operating_region" maxlength="100" placeholder="Đà Nẵng & Miền Trung" class="ui-input" />
          </UiField>

          <UiField :label="L.fieldManager" show-optional>
            <input v-model="form.manager_name" maxlength="100" placeholder="Nguyễn Văn A" class="ui-input" />
          </UiField>

          <UiField :label="L.fieldPhone" show-optional :error="branchFv.errorOf('phone')">
            <input
              v-model="form.phone"
              maxlength="20"
              @focusout="branchFv.touch('phone')"
              placeholder="0236-3888-9999"
              :class="['ui-input font-mono', branchFv.hasError('phone') ? 'ui-input-error' : '']"
            />
          </UiField>
        </div>

        <UiField :label="L.fieldAddress" show-optional>
          <input v-model="form.address" maxlength="255" placeholder="Số 120 Nguyễn Văn Linh, Hải Châu, Đà Nẵng" class="ui-input" />
        </UiField>

        <div class="flex justify-end gap-2 pt-2 border-t border-slate-100">
          <button type="button" :disabled="saving" @click="showModal = false" class="ui-btn-secondary">
            <X class="w-3.5 h-3.5" />
            <span>{{ t('cancelBtn') }}</span>
          </button>
          <button type="submit" :disabled="saving" class="ui-btn-primary">
            <Loader2 v-if="saving" class="w-3.5 h-3.5 animate-spin" />
            <Save v-else class="w-3.5 h-3.5" />
            <span>{{ saving ? '...' : t('btnSaveChanges') }}</span>
          </button>
        </div>
      </form>
    </UiModal>
  </div>
</template>

<script setup lang="ts">
import {
  GitBranch,
  CheckCircle2,
  Users,
  Plus,
  Search,
  RotateCcw,
  Pencil,
  Trash2,
  Loader2,
  Save,
  X,
  Mail
} from 'lucide-vue-next'

const { apiFetch, locale, t } = useAppState()
const { loadBranches, localizedName } = useBranches()
const toast = useToast()
const { reqText, phoneRule } = useFieldValidators()

const L = computed(() => {
  if (locale.value === 'ja') {
    return {
      pageTitle: '拠点・車両チーム管理（動的マスタ）',
      pageSub: '稼働中の拠点は配車・車両・運転手マスタの全セレクトに自動同期されます。',
      kpiTotal: '登録拠点数',
      kpiActive: '稼働中拠点',
      kpiResources: '配属車両・運転手',
      btnAdd: '拠点・チームを追加',
      searchLabel: '拠点検索',
      searchPh: 'コード、拠点名、エリア、責任者で検索...',
      statusLabel: 'ステータス',
      statusActive: '稼働中 (Active)',
      statusPaused: '停止中 (Paused)',
      colCode: '拠点コード',
      colName: '拠点名 (VI/JA/EN)',
      colRegion: '担当エリア・所在地',
      colManager: '責任者・連絡先',
      colResources: '配属車両・運転手',
      colStatus: '状態',
      modalCreateTitle: '新規拠点・チーム登録',
      modalEditTitle: '拠点・チーム情報編集',
      fieldCode: '拠点コード (2–15文字・大文字)',
      fieldDotColor: '識別カラー',
      fieldNameVi: '拠点名 (VI)',
      fieldNameJa: '拠点名 (JA)',
      fieldNameEn: '拠点名 (EN)',
      fieldRegion: '担当エリア',
      fieldManager: '責任者名',
      fieldPhone: '電話番号',
      fieldAddress: '所在地・車庫住所',
      emailAuditTitle: '自動送信メール履歴 ([M] / BU / OTP / 新規アカウント)',
      refreshBtn: '更新',
      emailColTime: '日時',
      emailColTemplate: 'テンプレート・言語',
      emailColRecipient: '宛先',
      emailColSubject: '件名・プレビュー',
      emailColProvider: '配信状態'
    }
  }
  if (locale.value === 'en') {
    return {
      pageTitle: 'Branch & Fleet Team Management (Dynamic)',
      pageSub: 'Active branches sync dynamically to Dispatch, Vehicles, Drivers, and Traffic Intelligence.',
      kpiTotal: 'Total Branches',
      kpiActive: 'Active Branches',
      kpiResources: 'Assigned Vehicles & Drivers',
      btnAdd: 'Add Branch',
      searchLabel: 'Search Branches',
      searchPh: 'Code, Name, Region, Manager...',
      statusLabel: 'Status',
      statusActive: 'Active',
      statusPaused: 'Paused',
      colCode: 'Code',
      colName: 'Branch Name (VI/JA/EN)',
      colRegion: 'Region & Address',
      colManager: 'Manager & Phone',
      colResources: 'Fleet & Drivers',
      colStatus: 'Status',
      modalCreateTitle: 'Create Branch / Fleet Team',
      modalEditTitle: 'Edit Branch / Fleet Team',
      fieldCode: 'Branch Code (2–15 Uppercase)',
      fieldDotColor: 'Badge Color',
      fieldNameVi: 'Branch Name (VI)',
      fieldNameJa: 'Branch Name (JA)',
      fieldNameEn: 'Branch Name (EN)',
      fieldRegion: 'Operating Region',
      fieldManager: 'Branch Manager',
      fieldPhone: 'Phone',
      fieldAddress: 'Office / Depot Address',
      emailAuditTitle: 'Automated Email Audit Log ([M] / BU / OTP / Credentials)',
      refreshBtn: 'Refresh',
      emailColTime: 'Sent At',
      emailColTemplate: 'Template • Lang',
      emailColRecipient: 'Recipient',
      emailColSubject: 'Subject & Preview',
      emailColProvider: 'Delivery Status'
    }
  }
  return {
    pageTitle: 'Quản lý Chi nhánh / Đội xe (Danh mục động)',
    pageSub: 'Chi nhánh đang hoạt động tự động đồng bộ sang bộ lọc và form Điều phối, Xe, Tài xế và Bản đồ.',
    kpiTotal: 'Tổng số Chi nhánh',
    kpiActive: 'Chi nhánh Đang hoạt động',
    kpiResources: 'Tổng Xe & Tài xế phân bổ',
    btnAdd: 'Thêm Chi nhánh',
    searchLabel: 'Tìm kiếm Chi nhánh',
    searchPh: 'Tìm theo Mã, Tên (VI/JA/EN), Khu vực, Người phụ trách...',
    statusLabel: 'Trạng thái',
    statusActive: 'Đang hoạt động',
    statusPaused: 'Tạm ngưng',
    colCode: 'Mã CN',
    colName: 'Tên Chi nhánh (VI/JA/EN)',
    colRegion: 'Khu vực & Địa chỉ',
    colManager: 'Phụ trách & SĐT',
    colResources: 'Xe & Tài xế',
    colStatus: 'Trạng thái',
    modalCreateTitle: 'Thêm mới Chi nhánh / Đội xe',
    modalEditTitle: 'Cập nhật Chi nhánh / Đội xe',
    fieldCode: 'Mã Chi nhánh (2–15 ký tự)',
    fieldDotColor: 'Màu hiển thị',
    fieldNameVi: 'Tên Chi nhánh (VI)',
    fieldNameJa: 'Tên Chi nhánh (JA)',
    fieldNameEn: 'Tên Chi nhánh (EN)',
    fieldRegion: 'Khu vực hoạt động',
    fieldManager: 'Người phụ trách',
    fieldPhone: 'Số điện thoại',
    fieldAddress: 'Địa chỉ văn phòng / bãi xe',
    emailAuditTitle: 'Nhật ký Gửi Email Tự động ([M] / BU / OTP / Cấp tài khoản)',
    refreshBtn: 'Làm mới',
    emailColTime: 'Thời gian',
    emailColTemplate: 'Mẫu Email • Ngôn ngữ',
    emailColRecipient: 'Người nhận',
    emailColSubject: 'Tiêu đề & Tóm tắt',
    emailColProvider: 'Trạng thái gửi'
  }
})

const statusFilterOptions = computed(() => [
  { value: 'ALL', label: t('allFilter') },
  { value: 'ACTIVE', label: L.value.statusActive, dotColor: '#059669' },
  { value: 'INACTIVE', label: L.value.statusPaused, dotColor: '#64748B' }
])

const rows = ref<any[]>([])
const emailLogs = ref<any[]>([])
const loading = ref(false)
const loadingEmails = ref(false)
const saving = ref(false)
const togglingId = ref<string | null>(null)
const deletingId = ref<string | null>(null)
const showModal = ref(false)
const editingId = ref<string | null>(null)
const filters = reactive({ q: '', status: 'ALL' })
const meta = reactive({
  total_branches: 0,
  active_branches: 0,
  assigned_vehicles: 0,
  assigned_drivers: 0
})

const form = reactive({
  code: '',
  name_vi: '',
  name_ja: '',
  name_en: '',
  operating_region: '',
  manager_name: '',
  phone: '',
  address: '',
  dot_color: '#2563EB',
  is_active: true
})

const branchFv = useFormValidation(() => ({
  code: editingId.value ? '' : reqText(form.code, L.value.fieldCode),
  name_vi: reqText(form.name_vi, L.value.fieldNameVi),
  phone: phoneRule(form.phone, L.value.fieldPhone, false)
}))

let searchTimer: ReturnType<typeof setTimeout> | null = null
const onSearchInput = () => {
  if (searchTimer) clearTimeout(searchTimer)
  searchTimer = setTimeout(() => fetchBranchesList(), 250)
}

const fetchBranchesList = async () => {
  loading.value = true
  try {
    const p = new URLSearchParams({ limit: '100', status: filters.status })
    if (filters.q.trim()) p.set('q', filters.q.trim())
    const res = await apiFetch<any>(`/masters/branches?${p.toString()}`)
    rows.value = Array.isArray(res?.data) ? res.data : []
    if (res?.meta) {
      meta.total_branches = res.meta.total_branches ?? rows.value.length
      meta.active_branches = res.meta.active_branches ?? rows.value.filter((x: any) => x.is_active).length
      meta.assigned_vehicles = res.meta.assigned_vehicles ?? 0
      meta.assigned_drivers = res.meta.assigned_drivers ?? 0
    }
  } finally {
    loading.value = false
  }
}

const fetchEmailLogs = async () => {
  loadingEmails.value = true
  try {
    const res = await apiFetch<any>('/masters/email-logs')
    emailLogs.value = Array.isArray(res?.data) ? res.data : []
  } catch {} finally {
    loadingEmails.value = false
  }
}

const openCreateModal = () => {
  editingId.value = null
  form.code = ''
  form.name_vi = ''
  form.name_ja = ''
  form.name_en = ''
  form.operating_region = ''
  form.manager_name = ''
  form.phone = ''
  form.address = ''
  form.dot_color = '#2563EB'
  form.is_active = true
  branchFv.reset()
  showModal.value = true
}

const openEditModal = (b: any) => {
  editingId.value = b.id
  form.code = b.code || ''
  form.name_vi = b.name_vi || ''
  form.name_ja = b.name_ja || ''
  form.name_en = b.name_en || ''
  form.operating_region = b.operating_region || ''
  form.manager_name = b.manager_name || ''
  form.phone = b.phone || ''
  form.address = b.address || ''
  form.dot_color = b.dot_color || '#2563EB'
  form.is_active = b.is_active !== false
  branchFv.reset()
  showModal.value = true
}

const saveBranch = async () => {
  if (saving.value) return
  if (!branchFv.validateAll()) return
  saving.value = true
  try {
    const payload = {
      code: form.code.trim().toUpperCase(),
      name_vi: form.name_vi.trim(),
      name_ja: form.name_ja.trim() || null,
      name_en: form.name_en.trim() || null,
      operating_region: form.operating_region.trim() || null,
      manager_name: form.manager_name.trim() || null,
      phone: form.phone.trim() || null,
      address: form.address.trim() || null,
      dot_color: form.dot_color || '#2563EB',
      is_active: form.is_active
    }
    if (editingId.value) {
      await apiFetch(`/masters/branches/${editingId.value}`, {
        method: 'PUT',
        body: JSON.stringify(payload)
      })
    } else {
      await apiFetch('/masters/branches', {
        method: 'POST',
        body: JSON.stringify(payload)
      })
    }
    toast.success(t('toastSavedSuccess'))
    showModal.value = false
    await Promise.all([fetchBranchesList(), loadBranches(true)])
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    saving.value = false
  }
}

const toggleStatus = async (b: any) => {
  if (togglingId.value) return
  togglingId.value = b.id
  try {
    await apiFetch(`/masters/branches/${b.id}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ is_active: !b.is_active })
    })
    toast.success(t('toastSavedSuccess'))
    await Promise.all([fetchBranchesList(), loadBranches(true)])
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    togglingId.value = null
  }
}

const deleteBranch = async (b: any) => {
  if (deletingId.value) return
  deletingId.value = b.id
  try {
    await apiFetch(`/masters/branches/${b.id}`, { method: 'DELETE' })
    toast.info(t('toastDeletedSuccess'), b.code)
    await Promise.all([fetchBranchesList(), loadBranches(true)])
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    deletingId.value = null
  }
}

watch(() => filters.status, () => fetchBranchesList())
onMounted(() => {
  fetchBranchesList()
  fetchEmailLogs()
})
</script>
