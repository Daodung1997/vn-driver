<template>
  <div class="space-y-4">
    <!-- Top Module Selector & Breadcrumb -->
    <MasterModuleBar :resource="resource" mode="list" />

    <!-- Main Dedicated List Card -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
      <!-- Header + Dedicated Create Page CTA -->
      <div class="px-3.5 sm:px-5 py-3 sm:py-4 border-b border-slate-200 flex flex-wrap items-center justify-between gap-3">
        <div>
          <div class="flex items-center gap-2">
            <h2 class="text-sm font-bold text-slate-900">{{ pageTitle }}</h2>
            <span class="px-2 py-0.5 rounded-full bg-blue-50 text-blue-700 text-[11px] font-bold">
              {{ meta.total }}
            </span>
          </div>
          <p class="text-xs text-slate-500 mt-0.5">{{ pageSubtitle }}</p>
          <div
            v-if="resource === 'accounts'"
            class="mt-2 inline-flex flex-wrap items-center gap-1.5 px-2.5 py-1 rounded-lg bg-indigo-50/80 border border-indigo-200/70 text-[11px] text-indigo-900"
          >
            <ShieldCheck class="w-3.5 h-3.5 text-indigo-600 shrink-0" />
            <span>
              {{
                locale === 'ja'
                  ? 'Web管理専用ロールのみ表示（運転手・顧客のアプリ権限は各マスタで自動管理）：'
                  : locale === 'en'
                  ? 'Showing Web Console roles only (Driver & Customer App access is managed implicitly):'
                  : 'Chỉ hiển thị tài khoản đăng nhập Web Quản lý. Quyền đăng nhập App được xử lý ngầm tại:'
              }}
            </span>
            <NuxtLink to="/masters/drivers" class="font-extrabold text-emerald-700 hover:underline">
              {{ locale === 'ja' ? '運転手マスタ' : locale === 'en' ? 'Drivers Master' : 'Master Lái xe' }}
            </NuxtLink>
            <span class="text-slate-400">•</span>
            <NuxtLink to="/masters/customers" class="font-extrabold text-blue-700 hover:underline">
              {{ locale === 'ja' ? '顧客マスタ' : locale === 'en' ? 'Customers Master' : 'Master Khách hàng' }}
            </NuxtLink>
          </div>
        </div>

        <NuxtLink
          :to="`/masters/${resource}/create`"
          class="ui-btn-primary"
        >
          <Plus class="w-4 h-4 shrink-0" />
          <span>{{ t('btnCreateNew').replace(/^\+\s*/, '') }}</span>
        </NuxtLink>
      </div>

      <!-- SCR_WEB_007: Driver View Switcher (Driver List vs Monthly Leave Schedule) -->
      <div v-if="resource === 'drivers'" class="px-3.5 sm:px-5 py-2.5 bg-slate-50/70 border-b border-slate-200 flex flex-wrap items-center justify-between gap-2.5 text-xs">
        <div class="inline-flex p-1 rounded-xl bg-slate-200/70 border border-slate-200">
          <button
            type="button"
            @click="driverTab = 'LIST'"
            :class="[
              'px-3 py-1.5 rounded-lg font-bold transition inline-flex items-center gap-1.5',
              driverTab === 'LIST' ? 'bg-white text-blue-700 shadow-2xs' : 'text-slate-600 hover:text-slate-900'
            ]"
          >
            <span>{{ locale === 'ja' ? '運転手一覧' : locale === 'en' ? 'Driver List' : 'Danh sách Tài xế' }}</span>
          </button>
          <button
            type="button"
            @click="switchDriverTab('LEAVE')"
            :class="[
              'px-3 py-1.5 rounded-lg font-bold transition inline-flex items-center gap-1.5',
              driverTab === 'LEAVE' ? 'bg-white text-blue-700 shadow-2xs' : 'text-slate-600 hover:text-slate-900'
            ]"
          >
            <CalendarOff class="w-3.5 h-3.5" />
            <span>{{ locale === 'ja' ? '月間休暇スケジュール' : locale === 'en' ? 'Monthly Leave Schedule' : 'Lịch nghỉ trong tháng' }}</span>
          </button>
        </div>

        <div v-if="driverTab === 'LEAVE'" class="flex flex-wrap items-center gap-2">
          <label class="text-[11px] font-bold text-slate-600">
            {{ locale === 'ja' ? '対象月:' : locale === 'en' ? 'Month:' : 'Tháng:' }}
          </label>
          <input
            v-model="leaveMonth"
            type="month"
            @change="fetchMonthlyLeaves"
            class="ui-filter-input w-40 font-mono"
          />
        </div>
      </div>

      <!-- ================================================================= -->
      <!-- LABELED MULTI-FIELD FILTER & LIVE SEARCH PANEL                    -->
      <!-- ================================================================= -->
      <div class="ui-filter-panel">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <div class="flex items-center gap-2">
            <span class="w-6 h-6 rounded-lg bg-blue-100/80 text-blue-700 inline-flex items-center justify-center">
              <SlidersHorizontal class="w-3.5 h-3.5" />
            </span>
            <span class="text-xs font-extrabold text-slate-800">{{ FL.panelTitle }}</span>
            <span
              v-if="activeFilterCount > 0"
              class="px-2 py-0.5 rounded-full bg-blue-800 text-white text-[10px] font-extrabold"
            >
              {{ FL.activeBadge(activeFilterCount) }}
            </span>
          </div>

          <button
            v-if="hasActiveFilters"
            type="button"
            @click="resetAllFilters"
            class="h-7 px-3 rounded-lg bg-white hover:bg-rose-50 border border-slate-200/90 hover:border-rose-200 text-[11px] font-bold text-slate-600 hover:text-rose-700 inline-flex items-center gap-1.5 shadow-2xs transition"
          >
            <RotateCcw class="w-3 h-3" />
            <span>{{ t('btnResetFilters') }}</span>
          </button>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6 gap-3 items-end">
          <!-- Keyword Search Input (2 cols on 4-select tabs, 3 cols on 3-select/2-select tabs) -->
          <div :class="resource === 'drivers' ? 'lg:col-span-1' : ['accounts', 'vehicles'].includes(resource) ? 'lg:col-span-2' : 'lg:col-span-3'">
            <label class="ui-filter-label">
              <Search class="w-3 h-3 text-blue-800" />
              <span>{{ FL.searchLabel }}</span>
            </label>
            <div class="relative">
              <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
              <input
                v-model="filters.q"
                @input="onSearchInput"
                :placeholder="resource === 'accounts' ? t('accSearchPh') : t('masterSearchPh')"
                :class="['ui-filter-input pl-8 pr-7', filters.q.trim() ? 'ui-filter-input-active' : '']"
              />
              <button
                v-if="filters.q"
                type="button"
                @click="filters.q = ''; reloadFirstPage()"
                class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
              >
                ✕
              </button>
            </div>
          </div>

          <!-- 1) ACCOUNTS FILTERS: Role + Active Status + Company + Lang -->
          <template v-if="resource === 'accounts'">
            <div>
              <label class="ui-filter-label">{{ FL.role }}</label>
              <UiSelect v-model="filters.role" :options="roleFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.status }}</label>
              <UiSelect v-model="filters.is_active" :options="activeFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.company }}</label>
              <AsyncSelect
                v-model="filters.company_id"
                endpoint="/masters/companies"
                :limit="30"
                compact
                :placeholder="t('filterCompanyPh')"
                :format-item="fmtCompany"
              />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.lang }}</label>
              <UiSelect v-model="filters.lang" :options="langFilterOptions" compact />
            </div>
          </template>

          <!-- 2) VEHICLES FILTERS: Category + Branch + Status + Company -->
          <template v-else-if="resource === 'vehicles'">
            <div>
              <label class="ui-filter-label">{{ FL.vehCategory }}</label>
              <UiSelect v-model="filters.category" :options="vehCatFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.branch }}</label>
              <UiSelect v-model="filters.branch" :options="branchFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.vehStatus }}</label>
              <UiSelect v-model="filters.status" :options="vehStatusFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.company }}</label>
              <AsyncSelect
                v-model="filters.company_id"
                endpoint="/masters/companies"
                :limit="30"
                compact
                :placeholder="t('filterCompanyPh')"
                :format-item="fmtCompany"
              />
            </div>
          </template>

          <!-- 3) DRIVERS FILTERS: Branch + Spoken Language + License + Shift Status + Driver Type -->
          <template v-else-if="resource === 'drivers'">
            <div>
              <label class="ui-filter-label">{{ FL.branch }}</label>
              <UiSelect v-model="filters.branch" :options="branchFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.spokenLang }}</label>
              <UiSelect v-model="filters.spoken_lang" :options="langFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.license }}</label>
              <UiSelect v-model="filters.license_class" :options="licFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.shiftStatus }}</label>
              <UiSelect v-model="filters.shift_status" :options="shiftFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.driverType }}</label>
              <UiSelect v-model="filters.driver_type" :options="drvTypeFilterOptions" compact />
            </div>
          </template>

          <!-- 4) CUSTOMERS FILTERS: Tier + Company + Lang -->
          <template v-else-if="resource === 'customers'">
            <div>
              <label class="ui-filter-label">{{ FL.cusTier }}</label>
              <UiSelect v-model="filters.tier" :options="tierFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.company }}</label>
              <AsyncSelect
                v-model="filters.company_id"
                endpoint="/masters/companies"
                :limit="30"
                compact
                :placeholder="t('filterCompanyPh')"
                :format-item="fmtCompany"
              />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.lang }}</label>
              <UiSelect v-model="filters.lang" :options="langFilterOptions" compact />
            </div>
          </template>

          <!-- 5) COMPANIES FILTERS: Type + Active + Lang -->
          <template v-else-if="resource === 'companies'">
            <div>
              <label class="ui-filter-label">{{ FL.compType }}</label>
              <UiSelect v-model="filters.company_type" :options="compTypeFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.status }}</label>
              <UiSelect v-model="filters.is_active" :options="activeFilterOptions" compact />
            </div>
            <div>
              <label class="ui-filter-label">{{ FL.lang }}</label>
              <UiSelect v-model="filters.lang" :options="langFilterOptions" compact />
            </div>
          </template>

          <!-- 6) LOCATIONS FILTERS: Location Type + Company -->
          <template v-else>
            <div>
              <label class="ui-filter-label">{{ FL.locType }}</label>
              <UiSelect v-model="filters.location_type" :options="locTypeFilterOptions" compact />
            </div>
            <div class="lg:col-span-2">
              <label class="ui-filter-label">{{ FL.company }}</label>
              <AsyncSelect
                v-model="filters.company_id"
                endpoint="/masters/companies"
                :limit="30"
                compact
                :placeholder="t('filterCompanyPh')"
                :format-item="fmtCompany"
              />
            </div>
          </template>
        </div>
      </div>

      <!-- ================================================================= -->
      <!-- DEDICATED SCROLLABLE DATA TABLE (30 RECORDS PER BATCH!)           -->
      <!-- ================================================================= -->
      <div ref="tableScrollRef" @scroll="onTableScroll" class="max-h-[65dvh] overflow-auto">
        <div v-if="loading && rows.length === 0" class="p-8 space-y-3">
          <div v-for="n in 6" :key="n" class="animate-pulse h-11 bg-slate-100 rounded-xl"></div>
        </div>

        <div v-else-if="!loading && rows.length === 0" class="p-12 text-center text-xs text-slate-400">
          {{ t('noMatchingData') }}
        </div>

        <!-- 1. ACCOUNTS TABLE -->
        <table v-else-if="resource === 'accounts'" class="w-full min-w-[780px] text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0 z-10">
            <tr>
              <th class="p-3.5">{{ t('colAccUser') }}</th>
              <th class="p-3.5">{{ t('colAccRole') }}</th>
              <th class="p-3.5">{{ t('colCompany') }}</th>
              <th class="p-3.5">{{ t('colAccSecurity') }}</th>
              <th class="p-3.5">{{ t('colLang') }}</th>
              <th class="p-3.5">{{ t('colStatus') }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="u in rows" :key="u.id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5">
                <div class="flex items-center gap-2.5">
                  <img v-if="resolveMediaUrl(u.avatar_url)" :src="resolveMediaUrl(u.avatar_url)" class="w-8 h-8 rounded-lg object-cover border border-slate-200 shrink-0" alt="Avatar" />
                  <div>
                    <div class="font-bold text-slate-900 flex items-center gap-1.5">
                      <span>{{ u.full_name }}</span>
                      <span v-if="(u.attachments || []).length" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-700 text-[10px] font-mono">📎 {{ u.attachments.length }}</span>
                    </div>
                    <div class="text-slate-500 mt-0.5 flex items-center gap-1.5 flex-wrap">
                      <span>{{ u.email }} {{ u.phone ? `• ${u.phone}` : '' }}</span>
                      <span
                        v-if="u.previous_phone"
                        :title="u.phone_note || ''"
                        class="px-1.5 py-0.5 rounded bg-amber-50 text-amber-800 border border-amber-200/80 text-[10px] font-mono"
                      >
                        ↺ {{ u.previous_phone }}
                      </span>
                    </div>
                  </div>
                </div>
              </td>
              <td class="p-3.5">
                <span :class="['px-2.5 py-0.5 rounded-md font-bold text-[10px]', roleBadgeClass(u.role)]">
                  {{ te(u.role) }}
                </span>
                <div v-if="u.employee_code || u.customer_code" class="text-[10px] font-mono text-slate-400 mt-0.5">
                  {{ u.employee_code || u.customer_code }} {{ u.customer_tier ? `(${te(u.customer_tier)})` : '' }}
                </div>
              </td>
              <td class="p-3.5 text-slate-700">{{ u.company_name || t('centralFleetLabel') }}</td>
              <td class="p-3.5">
                <div class="flex flex-wrap gap-1.5">
                  <span class="px-2 py-0.5 rounded bg-blue-50 text-blue-700 font-semibold text-[10px]">
                    🔑 {{ t('activeSessionsBadge', { count: u.active_sessions_count || 0 }) }}
                  </span>
                  <span v-if="u.biometric_devices_count > 0" class="px-2 py-0.5 rounded bg-emerald-50 text-emerald-700 font-semibold text-[10px]">
                    👆 {{ t('bioDevicesBadge', { count: u.biometric_devices_count }) }}
                  </span>
                </div>
              </td>
              <td class="p-3.5 uppercase font-bold text-slate-600">{{ u.preferred_lang }}</td>
              <td class="p-3.5">
                <span :class="['px-2 py-0.5 rounded-full text-[10px] font-bold', u.is_active ? 'bg-emerald-100 text-emerald-800' : 'bg-rose-100 text-rose-800']">
                  {{ u.is_active ? t('statusActive') : t('statusLocked') }}
                </span>
              </td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <NuxtLink :to="`/masters/accounts/${u.id}`" class="ui-btn-table-view">
                    <Eye class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnViewDetail') }}</span>
                  </NuxtLink>
                  <NuxtLink :to="`/masters/accounts/${u.id}/edit`" class="ui-btn-table-edit">
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </NuxtLink>
                  <button type="button" @click="promptDelete(u.id, u.full_name)" class="ui-btn-table-delete">
                    <Trash2 class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 2. VEHICLES TABLE -->
        <table v-else-if="resource === 'vehicles'" class="w-full min-w-[780px] text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0 z-10">
            <tr>
              <th class="p-3.5">{{ t('colPlateCode') }}</th>
              <th class="p-3.5">{{ t('colModelSeats') }}</th>
              <th class="p-3.5">{{ t('colCategory') }}</th>
              <th class="p-3.5">{{ t('colFixedDriver') }}</th>
              <th class="p-3.5">{{ t('colCompanyTenant') }}</th>
              <th class="p-3.5">{{ t('colOdoTodayKm') }}</th>
              <th class="p-3.5">{{ t('colStatus') }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="v in rows" :key="v.id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5">
                <div class="flex items-center gap-2.5">
                  <img v-if="resolveMediaUrl(v.image_url)" :src="resolveMediaUrl(v.image_url)" class="w-9 h-9 rounded-lg object-cover border border-slate-200 shrink-0" alt="Vehicle" />
                  <div>
                    <div class="font-bold text-slate-900 flex items-center gap-1.5">
                      <span>{{ v.plate_number }}</span>
                      <span class="text-[10px] px-1.5 py-0.5 rounded-md bg-slate-100 text-slate-600 font-semibold">{{ branchLabel(v.branch_code) }}</span>
                      <span v-if="(v.attachments || []).length" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-700 text-[10px] font-mono">📎 {{ v.attachments.length }}</span>
                    </div>
                    <div class="text-slate-400 font-mono text-[11px] mt-0.5">{{ v.code }}</div>
                  </div>
                </div>
              </td>
              <td class="p-3.5">
                <div class="font-medium text-slate-800">{{ v.brand }} {{ v.model }} ({{ v.seat_capacity }} {{ t('seatsUnit') }} • {{ v.manufacture_year }})</div>
                <div v-if="(v.equipments || []).length" class="text-[11px] text-blue-800 font-medium mt-0.5">✨ {{ v.equipments.join(', ') }}</div>
              </td>
              <td class="p-3.5">
                <span :class="['px-2.5 py-0.5 rounded-md font-bold text-[10px]', v.vehicle_category === 'FIXED' ? 'bg-blue-100 text-blue-800' : v.vehicle_category === 'BACKUP' ? 'bg-amber-100 text-amber-800' : 'bg-violet-100 text-violet-800']">
                  {{ te(v.vehicle_category) }}
                </span>
              </td>
              <td class="p-3.5 font-medium text-slate-800">{{ v.fixed_driver_name || t('flexibleLabel') }}</td>
              <td class="p-3.5 text-slate-600">{{ v.company_name || t('centralFleetLabel') }}</td>
              <td class="p-3.5 font-mono text-slate-700">{{ Math.round(v.current_odometer_km).toLocaleString() }} km ({{ v.today_km.toFixed(1) }} km)</td>
              <td class="p-3.5">
                <span class="px-2 py-0.5 rounded-full bg-emerald-50 text-emerald-700 font-bold text-[10px]">{{ te(v.status) }}</span>
              </td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <NuxtLink :to="`/masters/vehicles/${v.id}`" class="ui-btn-table-view">
                    <Eye class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnViewDetail') }}</span>
                  </NuxtLink>
                  <NuxtLink :to="`/masters/vehicles/${v.id}/edit`" class="ui-btn-table-edit">
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </NuxtLink>
                  <button type="button" @click="promptDelete(v.id, v.plate_number)" class="ui-btn-table-delete">
                    <Trash2 class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 3B. DRIVERS MONTHLY LEAVE SCHEDULE TAB (SCR_WEB_007 Tab 2) -->
        <table v-else-if="resource === 'drivers' && driverTab === 'LEAVE'" class="w-full min-w-[760px] text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0 z-10">
            <tr>
              <th class="p-3.5">{{ t('colNameTitle') }}</th>
              <th class="p-3.5">{{ FL.branch }}</th>
              <th class="p-3.5">{{ locale === 'ja' ? '休暇期間' : locale === 'en' ? 'Leave Range' : 'Thời gian nghỉ phép' }}</th>
              <th class="p-3.5">{{ locale === 'ja' ? '理由・メモ' : locale === 'en' ? 'Reason / Note' : 'Lý do / Ghi chú' }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-if="filteredLeaveRows.length === 0">
              <td colspan="5" class="p-10 text-center text-slate-400">{{ t('noMatchingData') }}</td>
            </tr>
            <tr v-for="lv in filteredLeaveRows" :key="lv.id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5 font-bold text-slate-900">👨‍✈️ {{ lv.driver_name || '—' }}</td>
              <td class="p-3.5">
                <span class="px-2 py-0.5 rounded-md bg-slate-100 text-slate-700 font-semibold text-[11px]">
                  {{ branchLabel(lv.driver_branch || 'HANOI') }}
                </span>
              </td>
              <td class="p-3.5 font-mono font-bold text-rose-700">
                {{ String(lv.start_time || '').slice(0, 10) }} → {{ String(lv.end_time || '').slice(0, 10) }}
              </td>
              <td class="p-3.5 text-slate-600">{{ lv.title || lv.note || '—' }}</td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <button
                  type="button"
                  :disabled="deletingLeaveId === lv.id"
                  @click="removeLeaveBlock(lv.id)"
                  class="ui-btn-table-delete"
                >
                  <Loader2 v-if="deletingLeaveId === lv.id" class="w-3.5 h-3.5 animate-spin" />
                  <Trash2 v-else class="w-3.5 h-3.5 shrink-0" />
                  <span>{{ t('btnDeleteRecord') }}</span>
                </button>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 3. DRIVERS TABLE -->
        <table v-else-if="resource === 'drivers'" class="w-full min-w-[820px] text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0 z-10">
            <tr>
              <th class="p-3.5">{{ t('colEmpCode') }}</th>
              <th class="p-3.5">{{ t('colNameContact') }}</th>
              <th class="p-3.5">{{ t('colDriverType') }}</th>
              <th class="p-3.5">{{ t('colAssignedCar') }}</th>
              <th class="p-3.5">{{ t('colLicenseSafety') }}</th>
              <th class="p-3.5">{{ t('colShiftStatus') }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="d in rows" :key="d.user_id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5 font-mono font-bold text-slate-700">{{ d.employee_code }}</td>
              <td class="p-3.5">
                <div class="flex items-center gap-2.5">
                  <img v-if="resolveMediaUrl(d.avatar_url)" :src="resolveMediaUrl(d.avatar_url)" class="w-8 h-8 rounded-lg object-cover border border-slate-200 shrink-0" alt="Driver" />
                  <div>
                    <div class="font-bold text-slate-900 flex items-center gap-1.5 flex-wrap">
                      <span>{{ d.full_name }}</span>
                      <span class="text-[10px] px-1.5 py-0.5 rounded-md bg-slate-100 text-slate-600">{{ branchLabel(d.branch_code) }}</span>
                      <span
                        :class="[
                          'px-1.5 py-0.5 rounded border text-[10px] font-bold',
                          d.is_active !== false
                            ? 'bg-emerald-50 text-emerald-700 border-emerald-200/80'
                            : 'bg-rose-50 text-rose-700 border-rose-200/80'
                        ]"
                      >
                        {{ d.is_active !== false ? '📱 Driver App' : '🔒 App Locked' }}
                      </span>
                      <span v-if="(d.attachments || []).length || d.license_image_url" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-700 text-[10px] font-mono">📎 {{ (d.attachments || []).length + (d.license_image_url ? 1 : 0) }}</span>
                    </div>
                    <div class="text-slate-500 mt-0.5 flex items-center gap-1.5 flex-wrap">
                      <span>{{ d.phone }} • {{ d.email }}</span>
                      <span
                        v-if="d.previous_phone"
                        :title="d.phone_note || ''"
                        class="px-1.5 py-0.5 rounded bg-amber-50 text-amber-800 border border-amber-200/80 text-[10px] font-mono"
                      >
                        ↺ {{ d.previous_phone }}
                      </span>
                    </div>
                  </div>
                </div>
              </td>
              <td class="p-3.5">
                <span :class="['px-2 py-0.5 rounded-md text-[10px] font-bold', d.driver_type === 'SPARE_DRIVER' ? 'bg-amber-100 text-amber-800' : 'bg-emerald-100 text-emerald-800']">
                  {{ te(d.driver_type) }}
                </span>
              </td>
              <td class="p-3.5 font-semibold text-blue-700">{{ d.fixed_vehicle_plate || t('spareDriverLabel') }}</td>
              <td class="p-3.5 font-medium">{{ t('licensePrefix') }} <b>{{ d.license_class }}</b> • ⭐ {{ d.safety_score }} • 🌐 {{ (d.spoken_languages || []).join('/').toUpperCase() }}</td>
              <td class="p-3.5 font-bold text-slate-700">{{ te(d.shift_status) }}</td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <button type="button" @click="openDriverLeaveModal(d)" class="px-2.5 py-1.5 rounded-lg bg-amber-50 hover:bg-amber-100 border border-amber-200 text-amber-800 text-[11px] font-bold inline-flex items-center gap-1 transition">
                    <CalendarOff class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ locale === 'ja' ? '休暇' : locale === 'en' ? 'Leave' : 'Nghỉ' }}</span>
                  </button>
                  <NuxtLink :to="`/masters/drivers/${d.user_id}`" class="ui-btn-table-view">
                    <Eye class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnViewDetail') }}</span>
                  </NuxtLink>
                  <NuxtLink :to="`/masters/drivers/${d.user_id}/edit`" class="ui-btn-table-edit">
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </NuxtLink>
                  <button type="button" @click="promptDelete(d.user_id, d.full_name)" class="ui-btn-table-delete">
                    <Trash2 class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 4. CUSTOMERS TABLE -->
        <table v-else-if="resource === 'customers'" class="w-full text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0 z-10">
            <tr>
              <th class="p-3.5">{{ t('colCusCode') }}</th>
              <th class="p-3.5">{{ t('colNameTitle') }}</th>
              <th class="p-3.5">{{ t('colUsageTier') }}</th>
              <th class="p-3.5">{{ t('colCompany') }}</th>
              <th class="p-3.5">{{ t('colLinkedCar') }}</th>
              <th class="p-3.5">{{ t('colLang') }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="c in rows" :key="c.user_id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5 font-mono font-bold text-slate-700">{{ c.customer_code }}</td>
              <td class="p-3.5">
                <div class="flex items-center gap-2.5">
                  <img v-if="resolveMediaUrl(c.avatar_url)" :src="resolveMediaUrl(c.avatar_url)" class="w-8 h-8 rounded-lg object-cover border border-slate-200 shrink-0" alt="Customer" />
                  <div>
                    <div class="font-bold text-slate-900 flex items-center gap-1.5 flex-wrap">
                      <span>{{ c.full_name }}</span>
                      <span
                        :class="[
                          'px-1.5 py-0.5 rounded border text-[10px] font-bold',
                          c.is_active !== false
                            ? 'bg-indigo-50 text-indigo-700 border-indigo-200/80'
                            : 'bg-rose-50 text-rose-700 border-rose-200/80'
                        ]"
                      >
                        {{ c.is_active !== false ? '📱 Customer App' : '🔒 App Locked' }}
                      </span>
                      <span v-if="(c.attachments || []).length" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-700 text-[10px] font-mono">📎 {{ c.attachments.length }}</span>
                    </div>
                    <div class="text-slate-500 mt-0.5 flex items-center gap-1.5 flex-wrap">
                      <span>{{ c.job_title || c.email }}{{ c.phone ? ` • ${c.phone}` : '' }}</span>
                      <span
                        v-if="c.previous_phone"
                        :title="c.phone_note || ''"
                        class="px-1.5 py-0.5 rounded bg-amber-50 text-amber-800 border border-amber-200/80 text-[10px] font-mono"
                      >
                        ↺ {{ c.previous_phone }}
                      </span>
                    </div>
                  </div>
                </div>
              </td>
              <td class="p-3.5">
                <span class="px-2.5 py-0.5 rounded-md bg-blue-50 text-blue-700 font-bold text-[10px]">{{ te(c.customer_tier) }}</span>
              </td>
              <td class="p-3.5 text-slate-700">{{ c.company_name || '-' }}</td>
              <td class="p-3.5 font-semibold text-slate-800">{{ c.dedicated_vehicle_plate || t('perTripLabel') }}</td>
              <td class="p-3.5 uppercase font-bold text-slate-600">{{ c.preferred_lang }}</td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <NuxtLink :to="`/masters/customers/${c.user_id}`" class="ui-btn-table-view">
                    <Eye class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnViewDetail') }}</span>
                  </NuxtLink>
                  <NuxtLink :to="`/masters/customers/${c.user_id}/edit`" class="ui-btn-table-edit">
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </NuxtLink>
                  <button type="button" @click="promptDelete(c.user_id, c.full_name)" class="ui-btn-table-delete">
                    <Trash2 class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 5. COMPANIES TABLE -->
        <table v-else-if="resource === 'companies'" class="w-full text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0 z-10">
            <tr>
              <th class="p-3.5">{{ t('fieldCode') }}</th>
              <th class="p-3.5">{{ t('colCompany') }}</th>
              <th class="p-3.5">{{ t('colCategory') }}</th>
              <th class="p-3.5">{{ t('secContractPricing') }}</th>
              <th class="p-3.5">{{ t('colStatus') }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="cp in rows" :key="cp.id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5 font-mono font-bold text-slate-700">{{ cp.code }}</td>
              <td class="p-3.5">
                <div class="flex items-center gap-2.5">
                  <img v-if="resolveMediaUrl(cp.logo_url)" :src="resolveMediaUrl(cp.logo_url)" class="w-8 h-8 rounded-lg object-cover border border-slate-200 shrink-0" alt="Logo" />
                  <div>
                    <div class="font-bold text-slate-900 flex items-center gap-1.5">
                      <span>{{ cp.name }}</span>
                      <span v-if="(cp.attachments || []).length" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-700 text-[10px] font-mono">📎 {{ cp.attachments.length }}</span>
                    </div>
                    <div class="text-slate-500 mt-0.5">{{ cp.address || '-' }}</div>
                  </div>
                </div>
              </td>
              <td class="p-3.5">
                <span class="px-2 py-0.5 rounded bg-slate-100 font-mono text-[10px] font-bold">{{ te(cp.company_type) }}</span>
              </td>
              <td class="p-3.5 text-slate-700">
                {{
                  t('compQuotaInfo', {
                    quota: cp.monthly_km_quota,
                    overRate: cp.over_km_rate_vnd.toLocaleString(),
                    otRate: cp.ot_hourly_rate_vnd.toLocaleString()
                  })
                }}
              </td>
              <td class="p-3.5">
                <span :class="['px-2 py-0.5 rounded-full text-[10px] font-bold', cp.is_active ? 'bg-emerald-100 text-emerald-800' : 'bg-rose-100 text-rose-800']">
                  {{ cp.is_active ? t('statusActive') : t('statusLocked') }}
                </span>
              </td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <NuxtLink :to="`/masters/companies/${cp.id}`" class="ui-btn-table-view">
                    <Eye class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnViewDetail') }}</span>
                  </NuxtLink>
                  <NuxtLink :to="`/masters/companies/${cp.id}/edit`" class="ui-btn-table-edit">
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </NuxtLink>
                  <button type="button" @click="promptDelete(cp.id, cp.name)" class="ui-btn-table-delete">
                    <Trash2 class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 6. LOCATIONS TABLE -->
        <table v-else class="w-full text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold sticky top-0 z-10">
            <tr>
              <th class="p-3.5">{{ t('colLocMultilang') }}</th>
              <th class="p-3.5">{{ t('fieldLocType') }}</th>
              <th class="p-3.5">{{ t('fieldAddress') }}</th>
              <th class="p-3.5">{{ t('colGpsGeofence') }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="lc in rows" :key="lc.id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5">
                <div class="flex items-center gap-2.5">
                  <img v-if="resolveMediaUrl(lc.image_url)" :src="resolveMediaUrl(lc.image_url)" class="w-8 h-8 rounded-lg object-cover border border-slate-200 shrink-0" alt="Location" />
                  <div>
                    <div class="font-bold text-slate-900 flex items-center gap-1.5">
                      <span>{{ locale === 'ja' ? (lc.name_ja || lc.name_vi) : locale === 'en' ? (lc.name_en || lc.name_vi) : lc.name_vi }}</span>
                      <span v-if="(lc.attachments || []).length" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-700 text-[10px] font-mono">📎 {{ lc.attachments.length }}</span>
                    </div>
                    <div class="text-slate-500 mt-0.5">{{ locale === 'ja' ? lc.name_vi : lc.name_ja }}</div>
                  </div>
                </div>
              </td>
              <td class="p-3.5">
                <span class="px-2 py-0.5 rounded bg-blue-50 text-blue-700 font-bold text-[10px]">{{ te(lc.location_type) }}</span>
              </td>
              <td class="p-3.5 text-slate-600">{{ lc.address }}</td>
              <td class="p-3.5 font-mono text-[11px] text-slate-600">
                {{ lc.lat.toFixed(4) }}, {{ lc.lng.toFixed(4) }} ({{ t('geofenceRadiusLabel', { radius: lc.geofence_radius_m }) }})
              </td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <NuxtLink :to="`/masters/locations/${lc.id}`" class="ui-btn-table-view">
                    <Eye class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnViewDetail') }}</span>
                  </NuxtLink>
                  <NuxtLink :to="`/masters/locations/${lc.id}/edit`" class="ui-btn-table-edit">
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </NuxtLink>
                  <button type="button" @click="promptDelete(lc.id, lc.name_vi)" class="ui-btn-table-delete">
                    <Trash2 class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Sticky Pagination Status Footer -->
      <div class="px-5 py-3 bg-slate-50 border-t border-slate-200 flex items-center justify-between text-xs text-slate-600">
        <span>{{ t('showingRecords', { shown: rows.length, total: meta.total }) }}</span>
        <button
          v-if="meta.hasMore"
          @click="loadNextPage"
          :disabled="loadingMore"
          class="text-blue-800 hover:underline font-semibold flex items-center gap-1.5"
        >
          <Loader2 v-if="loadingMore" class="w-3.5 h-3.5 animate-spin" />
          <span>{{ t('scrollToLoadMore', { limit: 30 }) }}</span>
        </button>
        <span v-else class="text-emerald-600 font-semibold">{{ t('allLoaded') }}</span>
      </div>
    </div>

    <!-- Registered Corporate Holidays Card (Shown under Locations module) -->
    <div v-if="resource === 'locations'" class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-5 space-y-3 text-xs">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div class="font-bold text-sm text-slate-900">{{ t('holidaysSectionTitle') }}</div>
        <form @submit.prevent="addHoliday" novalidate class="flex flex-wrap items-start gap-2">
          <div>
            <input
              v-model="holForm.holiday_date"
              type="date"
              @change="holFv.touch('holiday_date')"
              @focusout="holFv.touch('holiday_date')"
              :class="['h-9 px-3 rounded-xl border border-slate-200 font-mono', holFv.hasError('holiday_date') ? 'ui-input-error' : '']"
            />
            <p v-if="holFv.errorOf('holiday_date')" class="text-[11px] font-semibold text-rose-600 mt-1">⚠ {{ holFv.errorOf('holiday_date') }}</p>
          </div>
          <div>
            <input
              v-model="holForm.name_vi"
              @focusout="holFv.touch('name_vi')"
              @keydown.enter="holFv.onEnter('name_vi', $event, addHoliday)"
              :placeholder="t('holNamePh')"
              :class="['h-9 px-3 rounded-xl border border-slate-200', holFv.hasError('name_vi') ? 'ui-input-error' : '']"
            />
            <p v-if="holFv.errorOf('name_vi')" class="text-[11px] font-semibold text-rose-600 mt-1">⚠ {{ holFv.errorOf('name_vi') }}</p>
          </div>
          <button
            type="submit"
            :disabled="addingHoliday"
            class="inline-flex items-center justify-center gap-1.5 min-w-[120px] h-9 px-3.5 rounded-xl bg-blue-800 hover:bg-blue-900 disabled:opacity-60 disabled:pointer-events-none text-white font-bold transition"
          >
            <Loader2 v-if="addingHoliday" class="w-3.5 h-3.5 animate-spin" />
            <Plus v-else class="w-3.5 h-3.5" />
            <span>{{ t('addHolidayBtn') }}</span>
          </button>
        </form>
      </div>
      <div class="grid grid-cols-1 md:grid-cols-3 gap-2.5">
        <div v-for="h in holidays" :key="h.id" class="p-3 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between gap-2">
          <div>
            <div class="font-mono font-bold text-rose-600">{{ h.holiday_date }}</div>
            <div class="font-medium text-slate-800">{{ locale === 'ja' ? h.name_ja : locale === 'en' ? h.name_en : h.name_vi }}</div>
          </div>
          <button
            type="button"
            :disabled="removingHolidayId === h.id"
            @click="removeHoliday(h.id)"
            class="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-white hover:bg-rose-50 border border-slate-200 text-slate-500 hover:text-rose-600 disabled:opacity-60 transition"
            :title="t('btnDeleteRecord')"
          >
            <Loader2 v-if="removingHolidayId === h.id" class="w-3.5 h-3.5 animate-spin" />
            <Trash2 v-else class="w-3.5 h-3.5" />
          </button>
        </div>
      </div>
    </div>

    <!-- Localized Delete Confirmation Modal -->
    <div v-if="deleteTarget" @click.self="!deletingRecord && (deleteTarget = null)" class="fixed inset-0 bg-slate-950/40 backdrop-blur-xs z-50 flex items-center justify-center p-4">
      <div class="bg-white rounded-2xl max-w-sm w-full p-6 shadow-2xl border border-slate-200 space-y-4 text-xs">
        <div class="flex items-center gap-3">
          <div class="w-10 h-10 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center shrink-0">
            <Trash2 class="w-5 h-5" />
          </div>
          <div class="text-sm font-bold text-slate-900">{{ t('confirmDeleteTitle') }}</div>
        </div>
        <p class="text-slate-600 leading-relaxed">
          {{ t('confirmDeleteDesc', { name: deleteTarget.name }) }}
        </p>
        <div class="flex justify-end gap-2 pt-2">
          <button
            type="button"
            :disabled="deletingRecord"
            @click="deleteTarget = null"
            class="ui-btn-secondary"
          >
            <X class="w-3.5 h-3.5" />
            <span>{{ t('cancelBtn') }}</span>
          </button>
          <button
            type="button"
            :disabled="deletingRecord"
            @click="confirmDeleteNow"
            class="ui-btn-danger bg-rose-600 text-white hover:bg-rose-700 border-rose-600"
          >
            <Loader2 v-if="deletingRecord" class="w-3.5 h-3.5 animate-spin" />
            <Trash2 v-else class="w-3.5 h-3.5" />
            <span>{{ t('btnDeleteRecord') }}</span>
          </button>
        </div>
      </div>
    </div>

    <!-- SCR_WEB_007: Driver Date-Range Leave Registration Modal -->
    <UiModal
      v-model="showLeaveModal"
      size="md"
      :title="locale === 'ja' ? '運転手 休暇スケジュール登録' : locale === 'en' ? 'Driver Leave Registration' : 'Đăng ký Lịch nghỉ phép Tài xế'"
      :badge="leaveTargetDriver?.employee_code || ''"
    >
      <div v-if="leaveTargetDriver" class="space-y-4 text-xs">
        <div class="p-3 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between gap-2">
          <div>
            <div class="font-extrabold text-slate-900">👨‍✈️ {{ leaveTargetDriver.full_name }}</div>
            <div class="text-[11px] text-slate-500">{{ branchLabel(leaveTargetDriver.branch_code) }} • {{ leaveTargetDriver.fixed_vehicle_plate || t('spareDriverLabel') }}</div>
          </div>
          <span class="px-2 py-0.5 rounded bg-blue-100 text-blue-800 font-bold">{{ t('licensePrefix') }} {{ leaveTargetDriver.license_class }}</span>
        </div>

        <form @submit.prevent="submitDriverLeave" class="space-y-3">
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label class="block text-[11px] font-bold text-slate-600 mb-1">
                {{ locale === 'ja' ? '開始日' : locale === 'en' ? 'From Date' : 'Từ ngày' }} *
              </label>
              <input v-model="leaveForm.from_date" type="date" class="ui-input font-mono" required />
            </div>
            <div>
              <label class="block text-[11px] font-bold text-slate-600 mb-1">
                {{ locale === 'ja' ? '終了日' : locale === 'en' ? 'To Date' : 'Đến ngày' }} *
              </label>
              <input v-model="leaveForm.to_date" type="date" :min="leaveForm.from_date" class="ui-input font-mono" required />
            </div>
          </div>
          <div>
            <label class="block text-[11px] font-bold text-slate-600 mb-1">
              {{ locale === 'ja' ? '休暇理由' : locale === 'en' ? 'Reason' : 'Lý do nghỉ phép' }} *
            </label>
            <input v-model="leaveForm.reason" class="ui-input" :placeholder="locale === 'ja' ? '例：有給休暇・私用' : locale === 'en' ? 'Annual leave / Personal' : 'VD: Nghỉ phép năm / Việc gia đình'" required />
          </div>
          <div class="flex justify-end gap-2">
            <button type="button" @click="showLeaveModal = false" class="ui-btn-secondary">{{ t('cancelBtn') }}</button>
            <button type="submit" :disabled="savingLeave" class="ui-btn-primary">
              <Loader2 v-if="savingLeave" class="w-3.5 h-3.5 animate-spin" />
              <span>{{ locale === 'ja' ? '休暇を登録' : locale === 'en' ? 'Register Leave' : 'Lưu lịch nghỉ' }}</span>
            </button>
          </div>
        </form>

        <div class="pt-3 border-t border-slate-200 space-y-2">
          <div class="font-bold text-slate-700">
            {{ locale === 'ja' ? '登録済みの休暇一覧' : locale === 'en' ? 'Existing Leaves' : 'Các kỳ nghỉ đã đăng ký' }}
          </div>
          <div v-if="targetDriverLeaves.length === 0" class="text-slate-400 py-2">{{ t('noMatchingData') }}</div>
          <div v-for="lv in targetDriverLeaves" :key="lv.id" class="p-2.5 rounded-xl bg-rose-50/70 border border-rose-200 flex items-center justify-between gap-2">
            <div>
              <div class="font-mono font-bold text-rose-800">{{ String(lv.start_time || '').slice(0, 10) }} → {{ String(lv.end_time || '').slice(0, 10) }}</div>
              <div class="text-[11px] text-slate-600">{{ lv.title }}</div>
            </div>
            <button type="button" :disabled="deletingLeaveId === lv.id" @click="removeLeaveBlock(lv.id)" class="px-2 py-1 rounded-lg bg-white border border-rose-200 text-rose-700 font-bold text-[11px]">
              {{ t('btnDeleteRecord') }}
            </button>
          </div>
        </div>
      </div>
    </UiModal>
  </div>
</template>

<script setup lang="ts">
import { Search, Plus, Loader2, RotateCcw, Eye, Pencil, Trash2, X, SlidersHorizontal, ShieldCheck, CalendarOff } from 'lucide-vue-next'
import type { MasterResourceSlug } from '~/components/MasterModuleBar.vue'
import type { FormattedAsyncOption } from '~/components/AsyncSelect.vue'

const route = useRoute()
const { apiFetch, resolveMediaUrl, t, te, locale } = useAppState()
const { branchFilterOptions, branchLabel } = useBranches()
const toast = useToast()

const validSlugs: MasterResourceSlug[] = ['accounts', 'vehicles', 'drivers', 'customers', 'companies', 'locations']
const resource = computed<MasterResourceSlug>(() => {
  const s = String(route.params.resource || 'accounts') as MasterResourceSlug
  return validSlugs.includes(s) ? s : 'accounts'
})

const apiBase = computed(() =>
  resource.value === 'accounts' ? '/masters/users' : `/masters/${resource.value}`
)

const pageTitle = computed(() => {
  switch (resource.value) {
    case 'accounts':
      return t('masterAccTitle')
    case 'vehicles':
      return t('masterVehTitle')
    case 'drivers':
      return t('masterDrvTitle')
    case 'customers':
      return t('masterCusTitle')
    case 'companies':
      return t('masterCompTitle')
    default:
      return t('masterLocTitle', { shown: rows.value.length, total: meta.total })
  }
})

const pageSubtitle = computed(() => {
  switch (resource.value) {
    case 'accounts':
      return t('masterAccSub')
    case 'vehicles':
      return t('masterVehSub')
    case 'drivers':
      return t('masterDrvSub')
    case 'customers':
      return t('masterCusSub')
    default:
      return t('brandSubtitle')
  }
})

const filters = reactive({
  q: '',
  role: '',
  is_active: '',
  company_id: '',
  lang: '',
  spoken_lang: '',
  category: '',
  branch: '',
  status: '',
  license_class: '',
  driver_type: '',
  shift_status: '',
  tier: '',
  company_type: '',
  location_type: ''
})

const driverTab = ref<'LIST' | 'LEAVE'>('LIST')
const leaveMonth = ref(new Date().toISOString().slice(0, 7))
const leaveBlocks = ref<any[]>([])
const showLeaveModal = ref(false)
const leaveTargetDriver = ref<any>(null)
const savingLeave = ref(false)
const deletingLeaveId = ref<string | null>(null)
const leaveForm = reactive({
  from_date: new Date().toISOString().slice(0, 10),
  to_date: new Date().toISOString().slice(0, 10),
  reason: ''
})

const activeFilterCount = computed(() =>
  Object.values(filters).filter(v => String(v).trim() !== '').length
)

const hasActiveFilters = computed(() => activeFilterCount.value > 0)

const FL = computed(() => {
  if (locale.value === 'ja') {
    return {
      panelTitle: '検索・絞り込みフィルター',
      activeBadge: (n: number) => `${n}件適用中`,
      searchLabel: 'キーワード検索',
      role: '権限ロール',
      status: 'ステータス',
      company: '所属・契約企業',
      lang: '優先言語',
      vehCategory: '車両区分',
      branch: '拠点・エリア',
      spokenLang: '対応言語スキル',
      vehStatus: '稼働状態',
      license: '免許区分',
      shiftStatus: 'シフト状態',
      driverType: '雇用区分',
      cusTier: '顧客グループ',
      compType: '企業区分',
      locType: '地点種別'
    }
  }
  if (locale.value === 'en') {
    return {
      panelTitle: 'Filter & Quick Search',
      activeBadge: (n: number) => `${n} active`,
      searchLabel: 'Keyword Search',
      role: 'User Role',
      status: 'Status',
      company: 'Company / Tenant',
      lang: 'Language',
      vehCategory: 'Vehicle Category',
      branch: 'Branch / Region',
      spokenLang: 'Spoken Languages',
      vehStatus: 'Operating Status',
      license: 'License Class',
      shiftStatus: 'Shift Status',
      driverType: 'Chauffeur Type',
      cusTier: 'Customer Tier',
      compType: 'Company Type',
      locType: 'Location Type'
    }
  }
  return {
    panelTitle: 'Bộ lọc & Tìm kiếm nhanh',
    activeBadge: (n: number) => `Đang lọc ${n} tiêu chí`,
    searchLabel: 'Tìm kiếm từ khóa',
    role: 'Quyền hạn (Role)',
    status: 'Trạng thái',
    company: 'Công ty / Đơn vị',
    lang: 'Ngôn ngữ',
    vehCategory: 'Phân loại xe',
    branch: 'Chi nhánh / Vùng',
    spokenLang: 'Ngoại ngữ tài xế',
    vehStatus: 'Trạng thái vận hành',
    license: 'Hạng bằng lái',
    shiftStatus: 'Trạng thái ca trực',
    driverType: 'Loại hình tài xế',
    cusTier: 'Phân nhóm khách hàng',
    compType: 'Loại hình công ty',
    locType: 'Loại địa điểm'
  }
})

const roleFilterOptions = computed(() => [
  { value: '', label: t('filterRoleAll') },
  { value: 'SUPER_ADMIN', label: t('roleSuperAdmin'), dotColor: '#DC2626' },
  { value: 'DISPATCHER', label: t('roleDispatcher'), dotColor: '#2563EB' },
  { value: 'COMPANY_ADMIN', label: t('roleCompanyAdmin'), dotColor: '#7C3AED' }
])

const activeFilterOptions = computed(() => [
  { value: '', label: t('filterStatusAll') },
  { value: 'true', label: t('statusActive'), dotColor: '#059669' },
  { value: 'false', label: t('statusLocked'), dotColor: '#DC2626' }
])

const langFilterOptions = computed(() => [
  { value: '', label: t('filterLangAll') },
  { value: 'vi', label: '🇻🇳 Tiếng Việt (vi)' },
  { value: 'en', label: '🇺🇸 English (en)' },
  { value: 'ja', label: '🇯🇵 日本語 (ja)' }
])

const vehCatFilterOptions = computed(() => [
  { value: '', label: t('catAll') },
  { value: 'FIXED', label: t('catFixed'), dotColor: '#2563EB' },
  { value: 'POOL', label: t('catPool'), dotColor: '#7C3AED' },
  { value: 'BACKUP', label: t('catBackup'), dotColor: '#D97706' },
  { value: 'OUTSOURCED', label: t('catOutsourced'), dotColor: '#64748B' }
])

const vehStatusFilterOptions = computed(() => [
  { value: '', label: t('filterStatusAll') },
  { value: 'AVAILABLE', label: t('vehStatusAvailable'), dotColor: '#059669' },
  { value: 'ON_TRIP', label: t('vehStatusOnTrip'), dotColor: '#2563EB' },
  { value: 'PARKED_WATCH', label: t('vehStatusParked'), dotColor: '#D97706' },
  { value: 'MAINTENANCE', label: t('vehStatusMaint'), dotColor: '#DC2626' }
])

const licFilterOptions = computed(() => [
  { value: '', label: t('filterLicAll') },
  { value: 'B2', label: t('licB2') },
  { value: 'D', label: t('licD') },
  { value: 'E', label: t('licE') }
])

const drvTypeFilterOptions = computed(() => [
  { value: '', label: t('filterDrvTypeAll') },
  { value: 'FULL_TIME', label: t('drvFullTime') },
  { value: 'SPARE_DRIVER', label: t('drvSpare') }
])

const shiftFilterOptions = computed(() => [
  { value: '', label: t('filterShiftAll') },
  { value: 'ON_DUTY', label: 'ON_DUTY', dotColor: '#059669' },
  { value: 'ON_TRIP', label: 'ON_TRIP', dotColor: '#2563EB' },
  { value: 'OFF_DUTY', label: 'OFF_DUTY', dotColor: '#64748B' },
  { value: 'ON_LEAVE', label: 'ON_LEAVE', dotColor: '#DC2626' }
])

const tierFilterOptions = computed(() => [
  { value: '', label: t('filterTierAll') },
  { value: 'EXECUTIVE_DEDICATED', label: t('tripCatExec') },
  { value: 'SHARED_POOL', label: t('tripCatShared') },
  { value: 'INTERNAL_STAFF', label: t('tripCatStaff') },
  { value: 'EXTERNAL_GUEST', label: t('tripCatGuest') }
])

const compTypeFilterOptions = computed(() => [
  { value: '', label: t('filterCompTypeAll') },
  { value: 'RENTAL_CLIENT', label: t('compTypeClient') },
  { value: 'INTERNAL', label: t('compTypeInternal') }
])

const locTypeFilterOptions = computed(() => [
  { value: '', label: t('filterLocTypeAll') },
  { value: 'OFFICE', label: 'OFFICE' },
  { value: 'FACTORY', label: 'FACTORY' },
  { value: 'AIRPORT', label: 'AIRPORT' },
  { value: 'HOTEL', label: 'HOTEL' },
  { value: 'RESIDENCE', label: 'RESIDENCE' }
])

const fmtCompany = (c: any): FormattedAsyncOption => ({
  badge: c.company_type,
  label: c.name,
  sub: c.code
})

const roleBadgeClass = (role: string) => {
  switch (role) {
    case 'SUPER_ADMIN':
      return 'bg-rose-100 text-rose-800'
    case 'DISPATCHER':
      return 'bg-blue-100 text-blue-800'
    case 'COMPANY_ADMIN':
      return 'bg-violet-100 text-violet-800'
    case 'DRIVER':
      return 'bg-emerald-100 text-emerald-800'
    default:
      return 'bg-cyan-100 text-cyan-800'
  }
}

const rows = ref<any[]>([])
const holidays = ref<any[]>([])
const meta = reactive({ page: 1, total: 0, hasMore: false })
const loading = ref(false)
const loadingMore = ref(false)
const tableScrollRef = ref<HTMLElement | null>(null)
const deleteTarget = ref<{ id: string; name: string } | null>(null)
const deletingRecord = ref(false)
const addingHoliday = ref(false)
const removingHolidayId = ref<string | null>(null)
let searchDebounce: ReturnType<typeof setTimeout> | null = null

const holForm = reactive({
  holiday_date: '2027-01-01',
  name_vi: ''
})

const WEB_ADMIN_ROLES = new Set(['SUPER_ADMIN', 'DISPATCHER', 'COMPANY_ADMIN'])

const buildQuery = (pageNum: number) => {
  const p = new URLSearchParams()
  p.set('page', String(pageNum))
  p.set('limit', resource.value === 'accounts' ? '100' : '30')
  if (resource.value === 'accounts') {
    p.set('scope', 'web')
  }
  Object.entries(filters).forEach(([k, v]) => {
    if (String(v).trim() !== '') {
      p.set(k, String(v).trim())
    }
  })
  return `${apiBase.value}?${p.toString()}`
}

const fetchPage = async (targetPage = 1, append = false) => {
  if (append) loadingMore.value = true
  else loading.value = true
  try {
    const res = await apiFetch(buildQuery(targetPage))
    const rawList = Array.isArray(res.data) ? res.data : []
    const isAccounts = resource.value === 'accounts'
    const list = isAccounts
      ? rawList.filter((u: any) => WEB_ADMIN_ROLES.has(String(u.role || '').toUpperCase()))
      : rawList
    const strippedMobileAccounts = isAccounts && list.length < rawList.length

    rows.value = append ? [...rows.value, ...list] : list
    meta.page = res.meta?.page ?? targetPage
    meta.total = strippedMobileAccounts ? rows.value.length : (res.meta?.total ?? rows.value.length)
    meta.hasMore = strippedMobileAccounts ? false : Boolean(res.meta?.has_more)

    if (resource.value === 'locations' && !append) {
      const holRes = await apiFetch('/masters/holidays')
      holidays.value = holRes.data || []
    }
  } finally {
    loading.value = false
    loadingMore.value = false
  }
}

const reloadFirstPage = () => fetchPage(1, false)

const loadNextPage = () => {
  if (!loading.value && !loadingMore.value && meta.hasMore) {
    fetchPage(meta.page + 1, true)
  }
}

const onTableScroll = () => {
  const el = tableScrollRef.value
  if (!el || loading.value || loadingMore.value || !meta.hasMore) return
  if (el.scrollTop + el.clientHeight >= el.scrollHeight - 64) {
    fetchPage(meta.page + 1, true)
  }
}

const onSearchInput = () => {
  if (searchDebounce) clearTimeout(searchDebounce)
  searchDebounce = setTimeout(() => fetchPage(1, false), 250)
}

const resetAllFilters = () => {
  Object.keys(filters).forEach((k) => {
    ;(filters as any)[k] = ''
  })
  fetchPage(1, false)
}

const promptDelete = (id: string, name: string) => {
  deleteTarget.value = { id, name }
}

const confirmDeleteNow = async () => {
  if (!deleteTarget.value || deletingRecord.value) return
  deletingRecord.value = true
  try {
    await apiFetch(`${apiBase.value}/${deleteTarget.value.id}`, { method: 'DELETE' })
    toast.info(t('toastDeletedSuccess'), deleteTarget.value.name)
    deleteTarget.value = null
    await fetchPage(1, false)
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    deletingRecord.value = false
  }
}

const { reqText: reqHolText } = useFieldValidators()
const holFv = useFormValidation(() => ({
  holiday_date: reqHolText(holForm.holiday_date, t('gcalDateLabel')),
  name_vi: reqHolText(holForm.name_vi, t('holNamePh'))
}))

const addHoliday = async () => {
  if (addingHoliday.value) return
  if (!holFv.validateAll()) return
  addingHoliday.value = true
  try {
    await apiFetch('/masters/holidays', {
      method: 'POST',
      body: JSON.stringify({
        holiday_date: holForm.holiday_date,
        name_vi: holForm.name_vi,
        name_en: holForm.name_vi,
        name_ja: holForm.name_vi
      })
    })
    holForm.name_vi = ''
    holFv.reset()
    toast.success(t('toastSavedSuccess'))
    await fetchPage(1, false)
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    addingHoliday.value = false
  }
}

const removeHoliday = async (id: string) => {
  if (removingHolidayId.value) return
  removingHolidayId.value = id
  try {
    await apiFetch(`/masters/holidays/${id}`, { method: 'DELETE' })
    toast.info(t('toastDeletedSuccess'))
    await fetchPage(1, false)
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    removingHolidayId.value = null
  }
}

const fetchMonthlyLeaves = async () => {
  try {
    const [yr, mo] = leaveMonth.value.split('-').map(Number)
    const fromIso = new Date(Date.UTC(yr, mo - 1, 1, 0, 0, 0)).toISOString()
    const toIso = new Date(Date.UTC(yr, mo, 1, 0, 0, 0)).toISOString()
    const res = await apiFetch<any>(`/dispatch/blocks?from=${encodeURIComponent(fromIso)}&to=${encodeURIComponent(toIso)}`)
    const list = Array.isArray(res?.data) ? res.data : []
    leaveBlocks.value = list.filter((b: any) => b.block_type === 'DRIVER_LEAVE')
  } catch {}
}

const switchDriverTab = async (tab: 'LIST' | 'LEAVE') => {
  driverTab.value = tab
  if (tab === 'LEAVE') {
    await fetchMonthlyLeaves()
  }
}

const filteredLeaveRows = computed(() => {
  const kw = filters.q.trim().toLowerCase()
  return leaveBlocks.value.filter((lv: any) => {
    if (filters.branch && lv.driver_branch && lv.driver_branch !== filters.branch) return false
    if (kw && !`${lv.driver_name || ''} ${lv.title || ''} ${lv.note || ''}`.toLowerCase().includes(kw)) return false
    return true
  })
})

const targetDriverLeaves = computed(() => {
  if (!leaveTargetDriver.value) return []
  return leaveBlocks.value.filter((b: any) => b.driver_id === leaveTargetDriver.value.user_id)
})

const openDriverLeaveModal = async (drv: any) => {
  leaveTargetDriver.value = drv
  leaveForm.from_date = new Date().toISOString().slice(0, 10)
  leaveForm.to_date = leaveForm.from_date
  leaveForm.reason = ''
  showLeaveModal.value = true
  await fetchMonthlyLeaves()
}

const submitDriverLeave = async () => {
  if (!leaveTargetDriver.value || savingLeave.value) return
  if (leaveForm.to_date < leaveForm.from_date) {
    toast.error(t('toastErrorTitle'), locale.value === 'en' ? 'End date must be >= Start date' : 'Đến ngày phải >= Từ ngày')
    return
  }
  savingLeave.value = true
  try {
    await apiFetch('/dispatch/blocks', {
      method: 'POST',
      body: JSON.stringify({
        driver_id: leaveTargetDriver.value.user_id,
        block_type: 'DRIVER_LEAVE',
        start_time: new Date(`${leaveForm.from_date}T00:00:00+07:00`).toISOString(),
        end_time: new Date(`${leaveForm.to_date}T23:59:59+07:00`).toISOString(),
        title: leaveForm.reason.trim() || 'Nghỉ phép',
        note: 'SCR_WEB_007 Leave Schedule'
      })
    })
    leaveForm.reason = ''
    toast.success(t('toastSavedSuccess'))
    await fetchMonthlyLeaves()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    savingLeave.value = false
  }
}

const removeLeaveBlock = async (blockId: string) => {
  if (deletingLeaveId.value) return
  deletingLeaveId.value = blockId
  try {
    await apiFetch(`/dispatch/blocks/${blockId}`, { method: 'DELETE' })
    toast.info(t('toastDeletedSuccess'))
    await fetchMonthlyLeaves()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    deletingLeaveId.value = null
  }
}

watch(
  () => [
    filters.role,
    filters.is_active,
    filters.company_id,
    filters.lang,
    filters.spoken_lang,
    filters.category,
    filters.branch,
    filters.status,
    filters.license_class,
    filters.driver_type,
    filters.shift_status,
    filters.tier,
    filters.company_type,
    filters.location_type
  ],
  () => fetchPage(1, false)
)

watch(resource, () => {
  resetAllFilters()
})

onMounted(() => fetchPage(1, false))
</script>
