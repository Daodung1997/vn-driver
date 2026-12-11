<template>
  <div class="space-y-4">
    <!-- Quick 24h Auto-Reconciliation Banner -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs px-4 py-3 flex flex-wrap items-center justify-between gap-3 text-xs">
      <div class="flex items-center gap-2.5 min-w-0">
        <span class="w-8 h-8 rounded-xl bg-blue-50 text-blue-800 border border-blue-200/80 flex items-center justify-center font-bold shrink-0">🔄</span>
        <div class="min-w-0">
          <div class="font-bold text-slate-900">
            {{ locale === 'ja' ? '24時間自動承認期限チェック・未退勤整理' : locale === 'en' ? '24h Automatic Overdue Approval & Shift Reconciliation' : 'Tự động đối soát 24h: Đóng ca cũ & Hủy phê duyệt quá hạn' }}
          </div>
          <div class="text-[11px] text-slate-500 truncate">
            {{ locale === 'ja' ? '期限切れ申請の自動取消日数やルールを変更、または今すぐスキャンを実行できます。' : locale === 'en' ? 'Configure expire days or trigger an immediate overdue scan across trips, shifts, and expenses.' : 'Tự động hủy các phiếu chấm công/chi phí chờ duyệt quá hạn và đóng ca quên tan ca theo cấu hình.' }}
          </div>
        </div>
      </div>
      <div class="flex items-center gap-2 shrink-0">
        <button
          type="button"
          :disabled="reconcileRunning"
          @click="runQuickReconcile"
          class="h-8 px-3 rounded-xl bg-blue-800 hover:bg-blue-900 disabled:opacity-60 text-white font-bold inline-flex items-center gap-1.5 transition"
        >
          <Loader2 v-if="reconcileRunning" class="w-3.5 h-3.5 animate-spin" />
          <span>{{ reconcileRunning ? '...' : (locale === 'ja' ? '今すぐ整理実行' : locale === 'en' ? 'Scan Overdue Now' : 'Quét quá hạn ngay') }}</span>
        </button>
        <NuxtLink
          to="/masters/auto-rules"
          class="h-8 px-3 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-800 border border-slate-200/80 font-bold inline-flex items-center gap-1 transition"
        >
          <span>⚙️ {{ locale === 'ja' ? 'ルール設定' : locale === 'en' ? '24h Settings' : 'Cấu hình 24h' }}</span>
        </NuxtLink>
      </div>
    </div>

    <div class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4 sm:gap-5">
    <!-- 1. 1-Tap Attendance & OT Approval -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-3.5 sm:p-5 space-y-4">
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
            :disabled="bulkAttLoading"
            @click="bulkApprovePending"
            class="min-w-[132px] px-3 py-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white text-xs font-bold shadow-2xs inline-flex items-center justify-center gap-1.5 transition"
          >
            <Loader2 v-if="bulkAttLoading" class="w-3.5 h-3.5 animate-spin" />
            <CheckCheck v-else class="w-3.5 h-3.5" />
            <span>{{ t('apprBulkApproveBtn', { count: pendingCount }) }}</span>
          </button>
        </div>
      </div>

      <!-- Labeled Filter & Search Box -->
      <div class="p-3 rounded-xl bg-gradient-to-b from-slate-50/95 to-blue-50/25 border border-slate-200/85 space-y-2.5">
        <div>
          <label class="ui-filter-label">
            {{ locale === 'ja' ? '承認ステータス' : locale === 'en' ? 'Approval Status' : 'Trạng thái xét duyệt' }}
          </label>
          <div class="h-9 inline-flex items-center gap-1 bg-white px-1 rounded-xl border border-slate-200/90 shadow-2xs w-full text-xs">
            <button
              v-for="f in (['ALL', 'PENDING', 'PROCESSED'] as const)"
              :key="f"
              type="button"
              @click="attFilter = f"
              :class="[
                'flex-1 h-7 px-2.5 rounded-lg font-bold transition',
                attFilter === f ? 'bg-blue-800 text-white shadow-2xs' : 'text-slate-600 hover:bg-slate-100'
              ]"
            >
              {{ f === 'ALL' ? t('allFilter') : f === 'PENDING' ? t('filterPending') : t('filterProcessed') }}
            </button>
          </div>
        </div>

        <div>
          <label class="ui-filter-label">
            <Search class="w-3 h-3 text-blue-800" />
            <span>{{ locale === 'ja' ? 'ドライバー・車両検索' : locale === 'en' ? 'Search Driver / Vehicle' : 'Tìm kiếm tài xế / biển số' }}</span>
          </label>
          <div class="relative">
            <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
            <input
              v-model="attSearch"
              :placeholder="t('apprSearchPh')"
              :class="['ui-filter-input pl-8 pr-7', attSearch.trim() ? 'ui-filter-input-active' : '']"
            />
            <button
              v-if="attSearch"
              type="button"
              @click="attSearch = ''"
              class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
            >
              ✕
            </button>
          </div>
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
                  : item.approval_status === 'CANCELLED'
                  ? 'bg-slate-200 text-slate-700'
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
              type="button"
              :disabled="Boolean(attBusyMap[item.id])"
              @click="decideAttendance(item.id, 'APPROVED', item.driver_name)"
              class="min-w-[112px] h-8 px-3.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white font-bold inline-flex items-center justify-center gap-1.5 transition shadow-2xs"
            >
              <Loader2 v-if="attBusyMap[item.id] === 'APPROVED'" class="w-3.5 h-3.5 animate-spin" />
              <Check v-else class="w-3.5 h-3.5" />
              <span>{{ t('approve') }}</span>
            </button>
            <button
              type="button"
              :disabled="Boolean(attBusyMap[item.id])"
              @click="decideAttendance(item.id, 'REJECTED', item.driver_name)"
              class="min-w-[104px] h-8 px-3.5 rounded-xl bg-slate-100 hover:bg-rose-50 hover:text-rose-700 border border-slate-200/80 disabled:opacity-60 text-slate-700 font-bold inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="attBusyMap[item.id] === 'REJECTED'" class="w-3.5 h-3.5 animate-spin" />
              <X v-else class="w-3.5 h-3.5" />
              <span>{{ t('reject') }}</span>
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
            :disabled="bulkExpLoading"
            @click="bulkApproveExpenses"
            class="min-w-[132px] px-3 py-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white text-xs font-bold shadow-2xs inline-flex items-center justify-center gap-1.5 transition"
          >
            <Loader2 v-if="bulkExpLoading" class="w-3.5 h-3.5 animate-spin" />
            <CheckCheck v-else class="w-3.5 h-3.5" />
            <span>{{ t('expBulkApproveBtn', { count: pendingExpenseCount }) }}</span>
          </button>
        </div>
      </div>

      <!-- Labeled Filter & Search Box -->
      <div class="p-3 rounded-xl bg-gradient-to-b from-slate-50/95 to-blue-50/25 border border-slate-200/85 space-y-2.5">
        <div>
          <label class="ui-filter-label">
            {{ locale === 'ja' ? '承認ステータス' : locale === 'en' ? 'Approval Status' : 'Trạng thái chứng từ' }}
          </label>
          <div class="h-9 inline-flex items-center gap-1 bg-white px-1 rounded-xl border border-slate-200/90 shadow-2xs w-full text-xs">
            <button
              v-for="f in (['ALL', 'PENDING', 'PROCESSED'] as const)"
              :key="f"
              type="button"
              @click="expFilter = f"
              :class="[
                'flex-1 h-7 px-2.5 rounded-lg font-bold transition',
                expFilter === f ? 'bg-blue-800 text-white shadow-2xs' : 'text-slate-600 hover:bg-slate-100'
              ]"
            >
              {{ f === 'ALL' ? t('allFilter') : f === 'PENDING' ? t('filterPending') : t('filterProcessed') }}
            </button>
          </div>
        </div>

        <div>
          <label class="ui-filter-label">
            <Search class="w-3 h-3 text-blue-800" />
            <span>{{ locale === 'ja' ? '経費・車両検索' : locale === 'en' ? 'Search Expense / Plate' : 'Tìm kiếm khoản chi / biển số' }}</span>
          </label>
          <div class="relative">
            <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
            <input
              v-model="expSearch"
              :placeholder="t('apprSearchPh')"
              :class="['ui-filter-input pl-8 pr-7', expSearch.trim() ? 'ui-filter-input-active' : '']"
            />
            <button
              v-if="expSearch"
              type="button"
              @click="expSearch = ''"
              class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
            >
              ✕
            </button>
          </div>
        </div>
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
                  : ex.approval_status === 'CANCELLED'
                  ? 'bg-slate-200 text-slate-700'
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
              class="text-[11px] font-bold text-blue-800 hover:underline"
            >
              ↗ Tab mới
            </a>
          </div>

          <div v-if="ex.approval_status === 'PENDING'" class="flex items-center gap-2 pt-1">
            <button
              type="button"
              :disabled="Boolean(expBusyMap[ex.id])"
              @click="decideExpense(ex.id, 'APPROVED', ex.driver_name)"
              class="min-w-[112px] h-8 px-3.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white font-bold inline-flex items-center justify-center gap-1.5 transition shadow-2xs"
            >
              <Loader2 v-if="expBusyMap[ex.id] === 'APPROVED'" class="w-3.5 h-3.5 animate-spin" />
              <Check v-else class="w-3.5 h-3.5" />
              <span>{{ t('approve') }}</span>
            </button>
            <button
              type="button"
              :disabled="Boolean(expBusyMap[ex.id])"
              @click="decideExpense(ex.id, 'REJECTED', ex.driver_name)"
              class="min-w-[104px] h-8 px-3.5 rounded-xl bg-slate-100 hover:bg-rose-50 hover:text-rose-700 border border-slate-200/80 disabled:opacity-60 text-slate-700 font-bold inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="expBusyMap[ex.id] === 'REJECTED'" class="w-3.5 h-3.5 animate-spin" />
              <X v-else class="w-3.5 h-3.5" />
              <span>{{ t('reject') }}</span>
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
            :disabled="bulkAlertLoading"
            @click="bulkAckAllAlerts"
            class="min-w-[132px] px-3 py-1.5 rounded-xl bg-blue-800 hover:bg-blue-900 disabled:opacity-60 text-white text-xs font-bold shadow-2xs inline-flex items-center justify-center gap-1.5 transition"
          >
            <Loader2 v-if="bulkAlertLoading" class="w-3.5 h-3.5 animate-spin" />
            <CheckCheck v-else class="w-3.5 h-3.5" />
            <span>{{ t('alertsBulkAckBtn', { count: unackedAlertCount }) }}</span>
          </button>
          <button
            type="button"
            :disabled="sosLoading"
            @click="sendTestSos"
            class="min-w-[124px] px-3 py-1.5 rounded-xl bg-rose-600 hover:bg-rose-700 disabled:opacity-60 text-white text-xs font-bold shadow-2xs inline-flex items-center justify-center gap-1.5 transition shrink-0"
          >
            <Loader2 v-if="sosLoading" class="w-3.5 h-3.5 animate-spin" />
            <Siren v-else class="w-3.5 h-3.5" />
            <span>{{ t('triggerTestSosBtn') }}</span>
          </button>
        </div>
      </div>

      <!-- Labeled Filter & Search Box -->
      <div class="p-3 rounded-xl bg-gradient-to-b from-slate-50/95 to-blue-50/25 border border-slate-200/85 space-y-2.5">
        <div>
          <label class="ui-filter-label">
            {{ locale === 'ja' ? 'アラート状態' : locale === 'en' ? 'Alert Status' : 'Trạng thái xử lý cảnh báo' }}
          </label>
          <div class="h-9 inline-flex items-center gap-1 bg-white px-1 rounded-xl border border-slate-200/90 shadow-2xs w-full text-xs">
            <button
              v-for="f in (['ALL', 'PENDING', 'PROCESSED'] as const)"
              :key="f"
              type="button"
              @click="alertFilter = f"
              :class="[
                'flex-1 h-7 px-2.5 rounded-lg font-bold transition',
                alertFilter === f ? 'bg-blue-800 text-white shadow-2xs' : 'text-slate-600 hover:bg-slate-100'
              ]"
            >
              {{ f === 'ALL' ? t('allFilter') : f === 'PENDING' ? t('filterPending') : t('filterProcessed') }}
            </button>
          </div>
        </div>

        <div>
          <label class="ui-filter-label">
            <Search class="w-3 h-3 text-blue-800" />
            <span>{{ locale === 'ja' ? 'アラート・車両検索' : locale === 'en' ? 'Search Alert / Plate' : 'Tìm kiếm cảnh báo / biển số' }}</span>
          </label>
          <div class="relative">
            <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
            <input
              v-model="alertSearch"
              :placeholder="t('apprSearchPh')"
              :class="['ui-filter-input pl-8 pr-7', alertSearch.trim() ? 'ui-filter-input-active' : '']"
            />
            <button
              v-if="alertSearch"
              type="button"
              @click="alertSearch = ''"
              class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
            >
              ✕
            </button>
          </div>
        </div>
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
            <span class="font-bold px-2 py-0.5 rounded-md bg-blue-800 text-white text-[10px]">
              {{ te(al.alert_type) }} • {{ al.vehicle_plate || te('SYSTEM') }}
            </span>
            <button
              v-if="!al.is_acknowledged"
              type="button"
              :disabled="Boolean(alertBusyMap[al.id])"
              @click="ackAlert(al.id, al.vehicle_plate)"
              class="min-w-[128px] h-7 px-3 rounded-lg bg-white border border-slate-300 font-bold text-slate-800 hover:bg-slate-100 disabled:opacity-60 inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="alertBusyMap[al.id]" class="w-3 h-3 animate-spin" />
              <Check v-else class="w-3 h-3 text-emerald-600" />
              <span>{{ t('ackAlertBtn') }}</span>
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
              class="px-4 py-2 rounded-xl bg-blue-800 hover:bg-blue-500 text-white text-xs font-bold shadow"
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
  </div>
</template>

<script setup lang="ts">
import { Search, Check, CheckCheck, X, Siren, Loader2 } from 'lucide-vue-next'

const { t, te, locale, apiFetch, resolveMediaUrl, lastEvent } = useAppState()
const toast = useToast()
const attendanceList = ref<any[]>([])
const expensesList = ref<any[]>([])
const alerts = ref<any[]>([])
const attSearch = ref('')
const expSearch = ref('')
const alertSearch = ref('')
const previewLightboxUrl = ref('')
const attBusyMap = reactive<Record<string, string>>({})
const expBusyMap = reactive<Record<string, string>>({})
const alertBusyMap = reactive<Record<string, boolean>>({})
const bulkAttLoading = ref(false)
const bulkExpLoading = ref(false)
const bulkAlertLoading = ref(false)
const sosLoading = ref(false)
const reconcileRunning = ref(false)

const runQuickReconcile = async () => {
  if (reconcileRunning.value) return
  reconcileRunning.value = true
  try {
    const res = await apiFetch('/masters/housekeeping/run', { method: 'POST', body: '{}' })
    const total = res.data?.summary?.total_changes ?? 0
    toast.success(
      locale.value === 'ja' ? '日次自動整理完了' : locale.value === 'en' ? '24h Reconciliation Done' : 'Đã chạy đối soát tự động 24h',
      locale.value === 'ja' ? `${total} 件を更新しました` : locale.value === 'en' ? `Updated ${total} overdue records` : `Đã chuyển trạng thái ${total} bản ghi quá hạn.`
    )
    await loadAll()
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    reconcileRunning.value = false
  }
}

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
  const kw = alertSearch.value.trim().toLowerCase()
  return alerts.value.filter(x => {
    if (alertFilter.value === 'PENDING' && x.is_acknowledged) return false
    if (alertFilter.value === 'PROCESSED' && !x.is_acknowledged) return false
    if (!kw) return true
    return `${x.vehicle_plate || ''} ${x.title_vi || ''} ${x.title_en || ''} ${x.alert_type || ''}`.toLowerCase().includes(kw)
  })
})

const filteredExpenses = computed(() => {
  const kw = expSearch.value.trim().toLowerCase()
  return expensesList.value.filter(x => {
    if (expFilter.value === 'PENDING' && x.approval_status !== 'PENDING') return false
    if (expFilter.value === 'PROCESSED' && x.approval_status === 'PENDING') return false
    if (!kw) return true
    return `${x.driver_name || ''} ${x.vehicle_plate || ''} ${x.trip_title || ''} ${x.note || ''}`.toLowerCase().includes(kw)
  })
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
  if (expBusyMap[id]) return
  expBusyMap[id] = decision
  try {
    await apiFetch(`/expenses/${id}/approve`, {
      method: 'POST',
      body: JSON.stringify({ decision })
    })
    if (decision === 'APPROVED') toast.success(t('toastExpApproved', { name: driverName }))
    else toast.info(t('toastExpRejected', { name: driverName }))
    await loadAll()
  } finally {
    delete expBusyMap[id]
  }
}

const bulkApproveExpenses = async () => {
  if (bulkExpLoading.value) return
  bulkExpLoading.value = true
  try {
    await apiFetch('/expenses/approve-all', { method: 'POST' })
    toast.success(t('toastBulkApproved'))
    await loadAll()
  } finally {
    bulkExpLoading.value = false
  }
}

const decideAttendance = async (id: string, decision: 'APPROVED' | 'REJECTED', driverName: string) => {
  if (attBusyMap[id]) return
  attBusyMap[id] = decision
  try {
    await apiFetch(`/attendance/${id}/approve`, {
      method: 'POST',
      body: JSON.stringify({ decision })
    })
    if (decision === 'APPROVED') toast.success(t('toastOtApproved', { name: driverName }))
    else toast.info(t('toastOtRejected', { name: driverName }))
    await loadAll()
  } finally {
    delete attBusyMap[id]
  }
}

const bulkApprovePending = async () => {
  if (bulkAttLoading.value) return
  bulkAttLoading.value = true
  try {
    await apiFetch('/attendance/approve-all', { method: 'POST' })
    toast.success(t('toastBulkApproved'))
    await loadAll()
  } finally {
    bulkAttLoading.value = false
  }
}

const ackAlert = async (id: string, plate?: string) => {
  if (alertBusyMap[id]) return
  alertBusyMap[id] = true
  try {
    await apiFetch(`/fleet/alerts/${id}/acknowledge`, { method: 'PATCH' })
    toast.success(t('toastAlertAcked'), plate || undefined)
    await loadAll()
  } finally {
    delete alertBusyMap[id]
  }
}

const bulkAckAllAlerts = async () => {
  if (bulkAlertLoading.value) return
  bulkAlertLoading.value = true
  try {
    await apiFetch('/fleet/alerts/acknowledge-all', { method: 'POST' })
    toast.success(t('toastBulkAcked'))
    await loadAll()
  } finally {
    bulkAlertLoading.value = false
  }
}

const sendTestSos = async () => {
  if (sosLoading.value) return
  sosLoading.value = true
  try {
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
  } finally {
    sosLoading.value = false
  }
}

watch(lastEvent, () => loadAll())
onMounted(() => loadAll())
</script>
