<template>
  <div class="space-y-4">
    <!-- Top Module Selector & Breadcrumb -->
    <MasterModuleBar :resource="resource" mode="list" />

    <!-- Main Dedicated List Card -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
      <!-- Header + Dedicated Create Page CTA -->
      <div class="px-5 py-4 border-b border-slate-200 flex flex-wrap items-center justify-between gap-3">
        <div>
          <div class="flex items-center gap-2">
            <h2 class="text-sm font-bold text-slate-900">{{ pageTitle }}</h2>
            <span class="px-2 py-0.5 rounded-full bg-blue-50 text-blue-700 text-[11px] font-bold">
              {{ meta.total }}
            </span>
          </div>
          <p class="text-xs text-slate-500 mt-0.5">{{ pageSubtitle }}</p>
        </div>

        <NuxtLink
          :to="`/masters/${resource}/create`"
          class="ui-btn-primary"
        >
          <Plus class="w-4 h-4" />
          <span>{{ t('btnCreateNew') }}</span>
        </NuxtLink>
      </div>

      <!-- ================================================================= -->
      <!-- MULTI-FIELD FILTER & LIVE SEARCH TOOLBAR                          -->
      <!-- ================================================================= -->
      <div class="p-4 bg-slate-50/70 border-b border-slate-200 space-y-2.5">
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-2.5 items-center">
          <!-- Search Input -->
          <div class="relative lg:col-span-2">
            <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
            <input
              v-model="filters.q"
              @input="onSearchInput"
              :placeholder="resource === 'accounts' ? t('accSearchPh') : t('masterSearchPh')"
              class="w-full pl-8 pr-7 py-2 rounded-xl border border-slate-200 bg-white text-xs outline-none focus:border-blue-600 focus:ring-2 focus:ring-blue-500/15"
            />
            <button
              v-if="filters.q"
              @click="filters.q = ''; reloadFirstPage()"
              class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-slate-700 font-bold"
            >
              ✕
            </button>
          </div>

          <!-- 1) ACCOUNTS FILTERS: Role + Active Status + Company + Lang -->
          <template v-if="resource === 'accounts'">
            <UiSelect v-model="filters.role" :options="roleFilterOptions" compact />
            <UiSelect v-model="filters.is_active" :options="activeFilterOptions" compact />
            <AsyncSelect
              v-model="filters.company_id"
              endpoint="/masters/companies"
              :limit="30"
              compact
              :placeholder="t('filterCompanyPh')"
              :format-item="fmtCompany"
            />
          </template>

          <!-- 2) VEHICLES FILTERS: Category + Branch + Status -->
          <template v-else-if="resource === 'vehicles'">
            <UiSelect v-model="filters.category" :options="vehCatFilterOptions" compact />
            <UiSelect v-model="filters.branch" :options="branchFilterOptions" compact />
            <UiSelect v-model="filters.status" :options="vehStatusFilterOptions" compact />
          </template>

          <!-- 3) DRIVERS FILTERS: Branch + License + Shift Status -->
          <template v-else-if="resource === 'drivers'">
            <UiSelect v-model="filters.branch" :options="branchFilterOptions" compact />
            <UiSelect v-model="filters.license_class" :options="licFilterOptions" compact />
            <UiSelect v-model="filters.shift_status" :options="shiftFilterOptions" compact />
          </template>

          <!-- 4) CUSTOMERS FILTERS: Tier + Company + Lang -->
          <template v-else-if="resource === 'customers'">
            <UiSelect v-model="filters.tier" :options="tierFilterOptions" compact />
            <AsyncSelect
              v-model="filters.company_id"
              endpoint="/masters/companies"
              :limit="30"
              compact
              :placeholder="t('filterCompanyPh')"
              :format-item="fmtCompany"
            />
            <UiSelect v-model="filters.lang" :options="langFilterOptions" compact />
          </template>

          <!-- 5) COMPANIES FILTERS: Type + Active + Lang -->
          <template v-else-if="resource === 'companies'">
            <UiSelect v-model="filters.company_type" :options="compTypeFilterOptions" compact />
            <UiSelect v-model="filters.is_active" :options="activeFilterOptions" compact />
            <UiSelect v-model="filters.lang" :options="langFilterOptions" compact />
          </template>

          <!-- 6) LOCATIONS FILTERS: Location Type + Company -->
          <template v-else>
            <UiSelect v-model="filters.location_type" :options="locTypeFilterOptions" compact />
            <AsyncSelect
              v-model="filters.company_id"
              endpoint="/masters/companies"
              :limit="30"
              compact
              :placeholder="t('filterCompanyPh')"
              :format-item="fmtCompany"
            />
            <div></div>
          </template>
        </div>

        <!-- Secondary Filter Row (Company for Vehicles / Driver Type for Drivers / Reset Button) -->
        <div class="flex flex-wrap items-center justify-between gap-2">
          <div class="flex flex-wrap items-center gap-2">
            <div v-if="resource === 'vehicles'" class="w-56">
              <AsyncSelect
                v-model="filters.company_id"
                endpoint="/masters/companies"
                :limit="30"
                compact
                :placeholder="t('filterCompanyPh')"
                :format-item="fmtCompany"
              />
            </div>
            <div v-else-if="resource === 'drivers'" class="w-56">
              <UiSelect v-model="filters.driver_type" :options="drvTypeFilterOptions" compact />
            </div>
            <div v-else-if="resource === 'accounts'" class="w-44">
              <UiSelect v-model="filters.lang" :options="langFilterOptions" compact />
            </div>
          </div>

          <button
            v-if="hasActiveFilters"
            type="button"
            @click="resetAllFilters"
            class="px-3 py-1.5 rounded-xl bg-white hover:bg-slate-100 border border-slate-200 text-xs font-semibold text-slate-600 flex items-center gap-1.5 transition"
          >
            <RotateCcw class="w-3.5 h-3.5" />
            <span>{{ t('btnResetFilters') }}</span>
          </button>
        </div>
      </div>

      <!-- ================================================================= -->
      <!-- DEDICATED SCROLLABLE DATA TABLE (30 RECORDS PER BATCH!)           -->
      <!-- ================================================================= -->
      <div ref="tableScrollRef" @scroll="onTableScroll" class="max-h-[63vh] overflow-y-auto">
        <div v-if="loading && rows.length === 0" class="p-8 space-y-3">
          <div v-for="n in 6" :key="n" class="animate-pulse h-11 bg-slate-100 rounded-xl"></div>
        </div>

        <div v-else-if="!loading && rows.length === 0" class="p-12 text-center text-xs text-slate-400">
          {{ t('noMatchingData') }}
        </div>

        <!-- 1. ACCOUNTS TABLE -->
        <table v-else-if="resource === 'accounts'" class="w-full text-xs text-left">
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
                  <NuxtLink :to="`/masters/accounts/${u.id}`" class="px-2.5 py-1 rounded-lg bg-slate-100 hover:bg-blue-50 text-slate-700 hover:text-blue-700 font-semibold transition">
                    {{ t('btnViewDetail') }}
                  </NuxtLink>
                  <NuxtLink :to="`/masters/accounts/${u.id}/edit`" class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-semibold transition">
                    {{ t('btnEditRecord') }}
                  </NuxtLink>
                  <button @click="promptDelete(u.id, u.full_name)" class="px-2.5 py-1 rounded-lg bg-rose-50 hover:bg-rose-100 text-rose-700 font-semibold transition">
                    {{ t('btnDeleteRecord') }}
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 2. VEHICLES TABLE -->
        <table v-else-if="resource === 'vehicles'" class="w-full text-xs text-left">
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
                      <span class="text-[10px] px-1.5 py-0.5 rounded-md bg-slate-100 text-slate-600 font-semibold">{{ te(v.branch_code) }}</span>
                      <span v-if="(v.attachments || []).length" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-700 text-[10px] font-mono">📎 {{ v.attachments.length }}</span>
                    </div>
                    <div class="text-slate-400 font-mono text-[11px] mt-0.5">{{ v.code }}</div>
                  </div>
                </div>
              </td>
              <td class="p-3.5">
                <div class="font-medium text-slate-800">{{ v.brand }} {{ v.model }} ({{ v.seat_capacity }} {{ t('seatsUnit') }} • {{ v.manufacture_year }})</div>
                <div v-if="(v.equipments || []).length" class="text-[11px] text-blue-600 font-medium mt-0.5">✨ {{ v.equipments.join(', ') }}</div>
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
                  <NuxtLink :to="`/masters/vehicles/${v.id}`" class="px-2.5 py-1 rounded-lg bg-slate-100 hover:bg-blue-50 text-slate-700 hover:text-blue-700 font-semibold transition">
                    {{ t('btnViewDetail') }}
                  </NuxtLink>
                  <NuxtLink :to="`/masters/vehicles/${v.id}/edit`" class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-semibold transition">
                    {{ t('btnEditRecord') }}
                  </NuxtLink>
                  <button @click="promptDelete(v.id, v.plate_number)" class="px-2.5 py-1 rounded-lg bg-rose-50 hover:bg-rose-100 text-rose-700 font-semibold transition">
                    {{ t('btnDeleteRecord') }}
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>

        <!-- 3. DRIVERS TABLE -->
        <table v-else-if="resource === 'drivers'" class="w-full text-xs text-left">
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
                      <span class="text-[10px] px-1.5 py-0.5 rounded-md bg-slate-100 text-slate-600">{{ te(d.branch_code) }}</span>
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
                  <NuxtLink :to="`/masters/drivers/${d.user_id}`" class="px-2.5 py-1 rounded-lg bg-slate-100 hover:bg-blue-50 text-slate-700 hover:text-blue-700 font-semibold transition">
                    {{ t('btnViewDetail') }}
                  </NuxtLink>
                  <NuxtLink :to="`/masters/drivers/${d.user_id}/edit`" class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-semibold transition">
                    {{ t('btnEditRecord') }}
                  </NuxtLink>
                  <button @click="promptDelete(d.user_id, d.full_name)" class="px-2.5 py-1 rounded-lg bg-rose-50 hover:bg-rose-100 text-rose-700 font-semibold transition">
                    {{ t('btnDeleteRecord') }}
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
                    <div class="font-bold text-slate-900 flex items-center gap-1.5">
                      <span>{{ c.full_name }}</span>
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
                  <NuxtLink :to="`/masters/customers/${c.user_id}`" class="px-2.5 py-1 rounded-lg bg-slate-100 hover:bg-blue-50 text-slate-700 hover:text-blue-700 font-semibold transition">
                    {{ t('btnViewDetail') }}
                  </NuxtLink>
                  <NuxtLink :to="`/masters/customers/${c.user_id}/edit`" class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-semibold transition">
                    {{ t('btnEditRecord') }}
                  </NuxtLink>
                  <button @click="promptDelete(c.user_id, c.full_name)" class="px-2.5 py-1 rounded-lg bg-rose-50 hover:bg-rose-100 text-rose-700 font-semibold transition">
                    {{ t('btnDeleteRecord') }}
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
                  <NuxtLink :to="`/masters/companies/${cp.id}`" class="px-2.5 py-1 rounded-lg bg-slate-100 hover:bg-blue-50 text-slate-700 hover:text-blue-700 font-semibold transition">
                    {{ t('btnViewDetail') }}
                  </NuxtLink>
                  <NuxtLink :to="`/masters/companies/${cp.id}/edit`" class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-semibold transition">
                    {{ t('btnEditRecord') }}
                  </NuxtLink>
                  <button @click="promptDelete(cp.id, cp.name)" class="px-2.5 py-1 rounded-lg bg-rose-50 hover:bg-rose-100 text-rose-700 font-semibold transition">
                    {{ t('btnDeleteRecord') }}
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
                  <NuxtLink :to="`/masters/locations/${lc.id}`" class="px-2.5 py-1 rounded-lg bg-slate-100 hover:bg-blue-50 text-slate-700 hover:text-blue-700 font-semibold transition">
                    {{ t('btnViewDetail') }}
                  </NuxtLink>
                  <NuxtLink :to="`/masters/locations/${lc.id}/edit`" class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-semibold transition">
                    {{ t('btnEditRecord') }}
                  </NuxtLink>
                  <button @click="promptDelete(lc.id, lc.name_vi)" class="px-2.5 py-1 rounded-lg bg-rose-50 hover:bg-rose-100 text-rose-700 font-semibold transition">
                    {{ t('btnDeleteRecord') }}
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
          class="text-blue-600 hover:underline font-semibold flex items-center gap-1.5"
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
        <form @submit.prevent="addHoliday" class="flex flex-wrap items-center gap-2">
          <input v-model="holForm.holiday_date" type="date" required class="px-3 py-1.5 rounded-xl border border-slate-200 font-mono" />
          <input v-model="holForm.name_vi" required :placeholder="t('holNamePh')" class="px-3 py-1.5 rounded-xl border border-slate-200" />
          <button type="submit" class="px-3.5 py-1.5 rounded-xl bg-blue-600 hover:bg-blue-700 text-white font-bold transition">{{ t('addHolidayBtn') }}</button>
        </form>
      </div>
      <div class="grid grid-cols-1 md:grid-cols-3 gap-2.5">
        <div v-for="h in holidays" :key="h.id" class="p-3 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between">
          <div>
            <div class="font-mono font-bold text-rose-600">{{ h.holiday_date }}</div>
            <div class="font-medium text-slate-800">{{ locale === 'ja' ? h.name_ja : locale === 'en' ? h.name_en : h.name_vi }}</div>
          </div>
          <button @click="removeHoliday(h.id)" class="text-slate-400 hover:text-rose-600 font-bold px-1.5">✕</button>
        </div>
      </div>
    </div>

    <!-- Localized Delete Confirmation Modal -->
    <div v-if="deleteTarget" @click.self="deleteTarget = null" class="fixed inset-0 bg-slate-950/40 backdrop-blur-xs z-50 flex items-center justify-center p-4">
      <div class="bg-white rounded-2xl max-w-sm w-full p-6 shadow-2xl border border-slate-200 space-y-4 text-xs">
        <div class="text-sm font-bold text-slate-900">{{ t('confirmDeleteTitle') }}</div>
        <p class="text-slate-600 leading-relaxed">
          {{ t('confirmDeleteDesc', { name: deleteTarget.name }) }}
        </p>
        <div class="flex justify-end gap-2 pt-2">
          <button @click="deleteTarget = null" class="px-4 py-2 rounded-xl border border-slate-200 font-semibold text-slate-700 hover:bg-slate-50">
            {{ t('cancelBtn') }}
          </button>
          <button @click="confirmDeleteNow" class="px-4 py-2 rounded-xl bg-rose-600 hover:bg-rose-700 text-white font-bold">
            {{ t('btnDeleteRecord') }}
          </button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { Search, Plus, Loader2, RotateCcw } from 'lucide-vue-next'
import type { MasterResourceSlug } from '~/components/MasterModuleBar.vue'
import type { FormattedAsyncOption } from '~/components/AsyncSelect.vue'

const route = useRoute()
const { apiFetch, resolveMediaUrl, t, te, locale } = useAppState()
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

const hasActiveFilters = computed(() =>
  Object.values(filters).some(v => String(v).trim() !== '')
)

const roleFilterOptions = computed(() => [
  { value: '', label: t('filterRoleAll') },
  { value: 'SUPER_ADMIN', label: t('roleSuperAdmin'), dotColor: '#DC2626' },
  { value: 'DISPATCHER', label: t('roleDispatcher'), dotColor: '#2563EB' },
  { value: 'COMPANY_ADMIN', label: t('roleCompanyAdmin'), dotColor: '#7C3AED' },
  { value: 'DRIVER', label: t('roleDriver'), dotColor: '#059669' },
  { value: 'PASSENGER', label: t('rolePassenger'), dotColor: '#0891B2' }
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

const branchFilterOptions = computed(() => [
  { value: '', label: t('branchAll') },
  { value: 'HANOI', label: t('branchHanoi'), dotColor: '#2563EB' },
  { value: 'HAIPHONG', label: t('branchHaiphong'), dotColor: '#0891B2' }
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
let searchDebounce: ReturnType<typeof setTimeout> | null = null

const holForm = reactive({
  holiday_date: '2027-01-01',
  name_vi: ''
})

const buildQuery = (pageNum: number) => {
  const p = new URLSearchParams()
  p.set('page', String(pageNum))
  p.set('limit', '30')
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
    const list = Array.isArray(res.data) ? res.data : []
    rows.value = append ? [...rows.value, ...list] : list
    meta.page = res.meta?.page ?? targetPage
    meta.total = res.meta?.total ?? rows.value.length
    meta.hasMore = Boolean(res.meta?.has_more)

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
  if (!deleteTarget.value) return
  try {
    await apiFetch(`${apiBase.value}/${deleteTarget.value.id}`, { method: 'DELETE' })
    toast.info(t('toastDeletedSuccess'), deleteTarget.value.name)
    deleteTarget.value = null
    await fetchPage(1, false)
  } catch (e: any) {
    toast.error('Error', e.message)
  }
}

const addHoliday = async () => {
  if (!holForm.name_vi.trim()) return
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
  toast.success(t('toastSavedSuccess'))
  await fetchPage(1, false)
}

const removeHoliday = async (id: string) => {
  await apiFetch(`/masters/holidays/${id}`, { method: 'DELETE' })
  toast.info(t('toastDeletedSuccess'))
  await fetchPage(1, false)
}

watch(
  () => [
    filters.role,
    filters.is_active,
    filters.company_id,
    filters.lang,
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
