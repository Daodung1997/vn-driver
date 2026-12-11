<template>
  <div class="space-y-4">
    <MasterModuleBar :resource="resource" mode="detail" :record-title="primaryHeading" />

    <div v-if="loading" class="max-w-6xl mx-auto ui-card p-10 space-y-4">
      <div class="animate-pulse h-20 bg-slate-100 rounded-2xl"></div>
      <div class="grid grid-cols-4 gap-4">
        <div v-for="n in 4" :key="n" class="animate-pulse h-20 bg-slate-100 rounded-2xl"></div>
      </div>
      <div class="animate-pulse h-48 bg-slate-100 rounded-2xl"></div>
    </div>

    <div v-else-if="record" class="max-w-6xl mx-auto space-y-5 text-xs">
      <!-- ================================================================= -->
      <!-- EXECUTIVE DOSSIER HERO CARD                                       -->
      <!-- ================================================================= -->
      <div class="ui-card overflow-hidden">
        <div class="h-20 bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 relative overflow-hidden">
          <div class="absolute -right-12 -top-12 w-56 h-56 rounded-full bg-blue-500/15 blur-2xl"></div>
          <div class="absolute left-1/3 -bottom-10 w-44 h-44 rounded-full bg-indigo-400/15 blur-2xl"></div>
        </div>

        <div class="px-6 pb-6">
          <div class="flex flex-wrap items-end justify-between gap-4 -mt-8 relative z-10">
            <div class="flex items-end gap-4 min-w-0">
              <div
                class="w-16 h-16 rounded-2xl bg-gradient-to-br from-blue-800 to-indigo-900 ring-4 ring-white shadow-lg overflow-hidden flex items-center justify-center text-white font-extrabold text-lg shrink-0"
                :class="heroImageUrl ? 'cursor-pointer' : ''"
                @click="heroImageUrl && (lightboxUrl = heroImageUrl)"
              >
                <img v-if="heroImageUrl" :src="heroImageUrl" class="w-full h-full object-cover" alt="Hero" />
                <span v-else>{{ avatarInitials }}</span>
              </div>
              <div class="pt-9 sm:pt-8 min-w-0">
                <div class="flex items-center gap-2 flex-wrap">
                  <span class="px-2 py-0.5 rounded-md bg-blue-50 text-blue-700 border border-blue-200/70 font-bold text-[10px] uppercase tracking-wider">
                    {{ resourceLabel }}
                  </span>
                  <span v-if="secondaryBadge" class="px-2 py-0.5 rounded-md bg-slate-100 text-slate-700 font-mono font-bold text-[11px]">
                    {{ secondaryBadge }}
                  </span>
                  <span
                    :class="[
                      'inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[10px] font-bold',
                      isActiveStatus ? 'bg-emerald-50 text-emerald-700 border border-emerald-200' : 'bg-rose-50 text-rose-700 border border-rose-200'
                    ]"
                  >
                    <span :class="['w-1.5 h-1.5 rounded-full', isActiveStatus ? 'bg-emerald-500' : 'bg-rose-500']"></span>
                    <span>{{ statusDisplay }}</span>
                  </span>
                </div>
                <h1 class="text-xl font-extrabold text-slate-900 tracking-tight mt-1 truncate">{{ primaryHeading }}</h1>
                <p class="text-xs text-slate-500 mt-0.5 truncate">{{ subHeading }}</p>
              </div>
            </div>

            <div class="flex items-center gap-2 flex-wrap pt-2">
              <NuxtLink :to="`/masters/${resource}`" class="ui-btn-secondary">
                <ArrowLeft class="w-3.5 h-3.5" />
                <span>{{ t('btnBackToList') }}</span>
              </NuxtLink>
              <NuxtLink :to="`/masters/${resource}/${recordId}/edit`" class="ui-btn-primary">
                <Pencil class="w-3.5 h-3.5" />
                <span>{{ t('btnEditRecord') }}</span>
              </NuxtLink>
              <button @click="showDeleteModal = true" class="ui-btn-danger">
                <Trash2 class="w-3.5 h-3.5" />
                <span>{{ t('btnDeleteRecord') }}</span>
              </button>
            </div>
          </div>
        </div>
      </div>

      <!-- ================================================================= -->
      <!-- 4-TILE CONTEXTUAL KPI METRIC STRIP                                -->
      <!-- ================================================================= -->
      <div class="grid grid-cols-2 lg:grid-cols-4 gap-3.5">
        <div v-for="(kpi, idx) in kpiTiles" :key="idx" class="ui-card p-4 flex items-center gap-3.5">
          <div :class="['w-10 h-10 rounded-xl flex items-center justify-center shrink-0', kpi.iconBg]">
            <component :is="kpi.icon" class="w-5 h-5" />
          </div>
          <div class="min-w-0">
            <div class="text-[11px] text-slate-500 font-medium truncate">{{ kpi.label }}</div>
            <div class="text-base font-extrabold text-slate-900 truncate mt-0.5">{{ kpi.value }}</div>
          </div>
        </div>
      </div>

      <!-- ================================================================= -->
      <!-- 1. ACCOUNT DOSSIER + ACTIVE REFRESH SESSIONS SECURITY PANEL       -->
      <!-- ================================================================= -->
      <div v-if="resource === 'accounts'" class="grid grid-cols-1 lg:grid-cols-3 gap-5">
        <div class="lg:col-span-2 ui-card overflow-hidden">
          <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
            <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-800 flex items-center justify-center">
              <User class="w-4 h-4" />
            </div>
            <h3 class="text-xs font-bold text-slate-800">{{ t('secBasicInfo') }}</h3>
          </div>
          <div class="divide-y divide-slate-100 px-6">
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('fieldFullName') }}</span><b class="col-span-2 text-slate-900">{{ record.full_name }}</b></div>
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('fieldEmailLogin') }}</span><b class="col-span-2 font-mono text-slate-900">{{ record.email }}</b></div>
            <div class="py-3.5 grid grid-cols-3 gap-4">
              <span class="text-slate-500 font-medium">{{ t('fieldPhone') }}</span>
              <div class="col-span-2 space-y-1">
                <b class="text-slate-800 font-mono">{{ record.phone || '—' }}</b>
                <div v-if="record.previous_phone" class="text-[11px] text-amber-800 font-semibold">
                  ↺ {{ locale === 'ja' ? '旧番号' : locale === 'en' ? 'Previous' : 'Số ĐT cũ' }}: <span class="font-mono">{{ record.previous_phone }}</span>
                </div>
                <div v-if="record.phone_note" class="text-[11px] text-slate-500">📝 {{ record.phone_note }}</div>
              </div>
            </div>
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('fieldRole') }}</span><span class="col-span-2"><span class="px-2.5 py-0.5 rounded-md bg-blue-50 text-blue-700 font-bold text-[11px]">{{ te(record.role) }}</span></span></div>
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('colLang') }}</span><b class="col-span-2 uppercase text-slate-800">{{ record.preferred_lang }}</b></div>
            <div class="py-3.5 grid grid-cols-3 gap-4">
              <span class="text-slate-500 font-medium">{{ t('colCompany') }}</span>
              <div class="col-span-2">
                <NuxtLink v-if="record.company_id" :to="`/masters/companies/${record.company_id}`" class="inline-flex items-center gap-1.5 font-bold text-blue-800 hover:underline">
                  <Building2 class="w-3.5 h-3.5" />
                  <span>{{ record.company_name }}</span>
                </NuxtLink>
                <span v-else class="font-semibold text-slate-700">{{ t('centralFleetLabel') }}</span>
              </div>
            </div>
          </div>
        </div>

        <div class="ui-card overflow-hidden flex flex-col">
          <div class="px-5 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center justify-between">
            <div class="flex items-center gap-2.5">
              <div class="w-8 h-8 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
                <KeyRound class="w-4 h-4" />
              </div>
              <h3 class="text-xs font-bold text-slate-800">{{ t('secActiveSessions') }}</h3>
            </div>
            <span class="px-2 py-0.5 rounded-full bg-blue-50 text-blue-700 font-bold text-[10px]">
              {{ activeSessions.length }}
            </span>
          </div>

          <div class="p-5 flex-1 flex flex-col justify-between space-y-4">
            <div v-if="activeSessions.length === 0" class="text-slate-400 py-8 text-center">
              {{ t('noActiveSessions') }}
            </div>
            <div v-else class="space-y-2.5 max-h-60 overflow-y-auto pr-1">
              <div v-for="s in activeSessions" :key="s.id" class="p-3 rounded-xl bg-slate-50 border border-slate-200/90 space-y-1">
                <div class="font-bold text-slate-800 flex items-center gap-1.5">
                  <ShieldCheck class="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                  <span class="truncate">{{ s.device_info || t('webMobileSession') }}</span>
                </div>
                <div class="font-mono text-[10px] text-slate-500">{{ t('sessionExpiresPrefix') }} {{ new Date(s.expires_at).toLocaleString() }}</div>
              </div>
            </div>

            <button
              v-if="activeSessions.length > 0"
              type="button"
              :disabled="revokingSessions"
              @click="revokeAllSessions"
              class="w-full h-10 px-4 rounded-xl bg-amber-500 hover:bg-amber-600 disabled:opacity-60 disabled:pointer-events-none text-white font-bold transition shadow-2xs flex items-center justify-center gap-1.5"
            >
              <Loader2 v-if="revokingSessions" class="w-4 h-4 animate-spin" />
              <ShieldAlert v-else class="w-4 h-4" />
              <span>{{ t('revokeSessionsBtn') }}</span>
            </button>
          </div>
        </div>
      </div>

      <!-- ================================================================= -->
      <!-- 2. VEHICLE DOSSIER                                                -->
      <!-- ================================================================= -->
      <div v-else-if="resource === 'vehicles'" class="grid grid-cols-1 lg:grid-cols-3 gap-5">
        <div class="lg:col-span-2 ui-card overflow-hidden">
          <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
            <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-800 flex items-center justify-center">
              <Car class="w-4 h-4" />
            </div>
            <h3 class="text-xs font-bold text-slate-800">{{ t('secOperationalSpecs') }}</h3>
          </div>
          <div class="divide-y divide-slate-100 px-6">
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('fieldPlateNumber') }}</span><b class="col-span-2 text-slate-900 font-mono text-sm">{{ record.plate_number }}</b></div>
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('fieldCode') }}</span><b class="col-span-2 font-mono">{{ record.code }}</b></div>
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('colModelSeats') }}</span><b class="col-span-2">{{ record.brand }} {{ record.model }} ({{ record.seat_capacity }} {{ t('seatsUnit') }} • {{ record.manufacture_year }})</b></div>
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('fieldBranch') }} / {{ t('colCategory') }}</span><b class="col-span-2">{{ branchLabel(record.branch_code) }} • {{ te(record.vehicle_category) }}</b></div>
            <div class="py-3.5 grid grid-cols-3 gap-4"><span class="text-slate-500 font-medium">{{ t('fieldColor') }}</span><b class="col-span-2">{{ record.color }} {{ record.old_plate_number ? `(${t('oldPlatePrefix')} ${record.old_plate_number})` : '' }}</b></div>
            <div v-if="(record.equipments || []).length" class="py-3.5 grid grid-cols-3 gap-4">
              <span class="text-slate-500 font-medium">{{ t('fieldEquipments') }}</span>
              <div class="col-span-2 flex flex-wrap gap-1.5">
                <span v-for="eq in record.equipments" :key="eq" class="px-2.5 py-0.5 rounded-md bg-blue-50 text-blue-700 font-semibold text-[11px]">
                  ✨ {{ eq }}
                </span>
              </div>
            </div>
          </div>
        </div>

        <div class="ui-card overflow-hidden">
          <div class="px-5 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-2.5">
            <div class="w-8 h-8 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <Link2 class="w-4 h-4" />
            </div>
            <h3 class="text-xs font-bold text-slate-800">{{ t('quickNavRelations') }}</h3>
          </div>
          <div class="p-5 space-y-3">
            <div class="p-3.5 rounded-xl border border-slate-200/90 bg-slate-50/50 space-y-1">
              <span class="text-[11px] text-slate-400 font-medium block">{{ t('colFixedDriver') }}</span>
              <NuxtLink v-if="record.fixed_driver_id" :to="`/masters/drivers/${record.fixed_driver_id}`" class="font-bold text-blue-800 hover:underline flex items-center justify-between">
                <span>👨‍✈️ {{ record.fixed_driver_name }}</span>
                <ArrowUpRight class="w-3.5 h-3.5" />
              </NuxtLink>
              <span v-else class="font-semibold text-slate-700">{{ t('flexibleLabel') }}</span>
            </div>

            <div class="p-3.5 rounded-xl border border-slate-200/90 bg-slate-50/50 space-y-1">
              <span class="text-[11px] text-slate-400 font-medium block">{{ t('colCompanyTenant') }}</span>
              <NuxtLink v-if="record.company_id" :to="`/masters/companies/${record.company_id}`" class="font-bold text-blue-800 hover:underline flex items-center justify-between">
                <span>🏢 {{ record.company_name }}</span>
                <ArrowUpRight class="w-3.5 h-3.5" />
              </NuxtLink>
              <span v-else class="font-semibold text-slate-700">{{ t('centralFleetLabel') }}</span>
            </div>
          </div>
        </div>
      </div>

      <!-- ================================================================= -->
      <!-- 3. DRIVER / CUSTOMER / COMPANY / LOCATION DOSSIERS                -->
      <!-- ================================================================= -->
      <div v-else class="ui-card overflow-hidden">
        <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
          <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-800 flex items-center justify-center">
            <FileText class="w-4 h-4" />
          </div>
          <h3 class="text-xs font-bold text-slate-800">{{ t('secBasicInfo') }}</h3>
        </div>

        <div class="p-6 grid grid-cols-1 md:grid-cols-3 gap-5">
          <template v-if="resource === 'drivers'">
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('colEmpCode') }}</span><b class="font-mono text-slate-900">{{ record.employee_code }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldEmailLogin') }}</span><b class="font-mono text-slate-900">{{ record.email }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100">
              <span class="text-slate-400 block mb-0.5">{{ t('fieldPhone') }}</span>
              <b class="text-slate-900 font-mono">{{ record.phone || '—' }}</b>
              <div v-if="record.previous_phone" class="text-[11px] text-amber-800 font-semibold mt-0.5">
                ↺ {{ locale === 'ja' ? '旧番号' : locale === 'en' ? 'Previous' : 'Số ĐT cũ' }}: <span class="font-mono">{{ record.previous_phone }}</span>
              </div>
              <div v-if="record.phone_note" class="text-[11px] text-slate-500 mt-0.5">📝 {{ record.phone_note }}</div>
            </div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldLicenseClass') }}</span><b class="text-slate-900">{{ record.license_class }} • {{ record.license_number }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldLicenseExp') }}</span><b class="font-mono text-slate-900">{{ record.license_expiry }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100">
              <span class="text-slate-400 block mb-0.5">{{ t('colAssignedCar') }}</span>
              <NuxtLink v-if="record.fixed_vehicle_id" :to="`/masters/vehicles/${record.fixed_vehicle_id}`" class="font-bold text-blue-800 hover:underline">
                🚘 {{ record.fixed_vehicle_plate }} ({{ record.fixed_vehicle_model }})
              </NuxtLink>
              <span v-else class="font-semibold">{{ t('spareDriverLabel') }}</span>
            </div>
            <div class="p-3.5 rounded-xl bg-emerald-50/70 border border-emerald-200/80">
              <span class="text-emerald-700 font-semibold block mb-0.5">
                {{ locale === 'ja' ? 'アプリ専用ログイン権限' : locale === 'en' ? 'Implicit Mobile App Access' : 'Quyền đăng nhập App (Ngầm định)' }}
              </span>
              <b class="text-emerald-900">
                📱 VnDriveZ Driver ({{ record.is_active !== false ? t('statusActive') : t('statusLocked') }})
              </b>
              <div class="text-[10px] text-emerald-700 mt-0.5">
                {{ locale === 'ja' ? 'Web管理画面アクセス不可' : locale === 'en' ? 'No Web Console access' : 'Không có quyền đăng nhập Web Quản lý' }}
              </div>
            </div>
            <div v-if="record.personal_constraint_note" class="md:col-span-3 p-3.5 rounded-xl bg-amber-50/70 border border-amber-200 text-amber-900">
              <b>{{ t('fieldPersonalNote') }}:</b> {{ record.personal_constraint_note }}
            </div>
          </template>

          <template v-else-if="resource === 'customers'">
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('colCusCode') }}</span><b class="font-mono">{{ record.customer_code }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('colUsageTier') }}</span><b class="text-blue-700">{{ te(record.customer_tier) }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldEmailLogin') }}</span><b class="font-mono">{{ record.email }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100">
              <span class="text-slate-400 block mb-0.5">{{ t('fieldPhone') }}</span>
              <b class="font-mono text-slate-900">{{ record.phone || '—' }}</b>
              <div v-if="record.previous_phone" class="text-[11px] text-amber-800 font-semibold mt-0.5">
                ↺ {{ locale === 'ja' ? '旧番号' : locale === 'en' ? 'Previous' : 'Số ĐT cũ' }}: <span class="font-mono">{{ record.previous_phone }}</span>
              </div>
              <div v-if="record.phone_note" class="text-[11px] text-slate-500 mt-0.5">📝 {{ record.phone_note }}</div>
            </div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100">
              <span class="text-slate-400 block mb-0.5">{{ t('colCompany') }}</span>
              <NuxtLink v-if="record.company_id" :to="`/masters/companies/${record.company_id}`" class="font-bold text-blue-800 hover:underline">
                🏢 {{ record.company_name }}
              </NuxtLink>
              <span v-else>—</span>
            </div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100">
              <span class="text-slate-400 block mb-0.5">{{ t('colLinkedCar') }}</span>
              <NuxtLink v-if="record.dedicated_vehicle_id" :to="`/masters/vehicles/${record.dedicated_vehicle_id}`" class="font-bold text-blue-800 hover:underline">
                🚘 {{ record.dedicated_vehicle_plate }}
              </NuxtLink>
              <span v-else>{{ t('perTripLabel') }}</span>
            </div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldDefaultPickup') }}</span><b>{{ record.default_pickup_address || '—' }}</b></div>
            <div class="p-3.5 rounded-xl bg-indigo-50/70 border border-indigo-200/80">
              <span class="text-indigo-700 font-semibold block mb-0.5">
                {{ locale === 'ja' ? 'アプリ専用ログイン権限' : locale === 'en' ? 'Implicit Mobile App Access' : 'Quyền đăng nhập App (Ngầm định)' }}
              </span>
              <b class="text-indigo-900">
                📱 VnDriveZ Customer ({{ record.is_active !== false ? t('statusActive') : t('statusLocked') }})
              </b>
              <div class="text-[10px] text-indigo-700 mt-0.5">
                {{ locale === 'ja' ? 'Web管理画面アクセス不可' : locale === 'en' ? 'No Web Console access' : 'Không có quyền đăng nhập Web Quản lý' }}
              </div>
            </div>
          </template>

          <template v-else-if="resource === 'companies'">
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldCode') }}</span><b class="font-mono">{{ record.code }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldTaxCode') }}</span><b class="font-mono">{{ record.tax_code || '—' }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldContactPerson') }}</span><b>{{ record.contact_person || '—' }} {{ record.contact_phone ? `(${record.contact_phone})` : '' }}</b></div>
            <div class="md:col-span-3 p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldAddress') }}</span><b>{{ record.address || '—' }}</b></div>
          </template>

          <template v-else>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldLocNameVi') }}</span><b>{{ record.name_vi }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldLocNameEn') }}</span><b>{{ record.name_en }}</b></div>
            <div class="p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldLocNameJa') }}</span><b>{{ record.name_ja }}</b></div>
            <div class="md:col-span-2 p-3.5 rounded-xl bg-slate-50/70 border border-slate-100"><span class="text-slate-400 block mb-0.5">{{ t('fieldAddress') }}</span><b>{{ record.address }}</b></div>
            <div class="p-3.5 rounded-xl bg-blue-50/60 border border-blue-200 flex items-center justify-between">
              <div>
                <span class="text-blue-700 font-semibold block mb-0.5">{{ t('geofenceRadiusLabel', { radius: record.geofence_radius_m }) }}</span>
                <span class="font-mono font-bold text-slate-900">{{ record.lat }}, {{ record.lng }}</span>
              </div>
              <a :href="`https://maps.google.com/?q=${record.lat},${record.lng}`" target="_blank" class="px-3 py-1.5 rounded-xl bg-blue-800 text-white font-bold hover:bg-blue-700 transition inline-flex items-center gap-1">
                <span>{{ t('openInGoogleMaps') }}</span>
                <ArrowUpRight class="w-3.5 h-3.5" />
              </a>
            </div>
          </template>
        </div>
      </div>

      <!-- Phone Change History & Tracking Notes Card -->
      <div
        v-if="['accounts', 'drivers', 'customers'].includes(resource) && (record.previous_phone || record.phone_note || (record.phone_history || []).length > 0)"
        class="ui-card overflow-hidden"
      >
        <div class="px-6 py-4 bg-amber-50/70 border-b border-amber-100 flex items-center justify-between flex-wrap gap-2">
          <div class="flex items-center gap-3">
            <div class="w-8 h-8 rounded-xl bg-amber-100 text-amber-700 flex items-center justify-center font-bold">↺</div>
            <div>
              <h3 class="text-xs font-bold text-slate-800">
                {{ locale === 'ja' ? '旧電話番号・変更履歴と追跡メモ' : locale === 'en' ? 'Previous Phone History & Tracking Notes' : 'Số điện thoại cũ & Lịch sử thay đổi / Ghi chú theo dõi' }}
              </h3>
              <p v-if="record.phone_note" class="text-[11px] text-amber-900 mt-0.5">📝 {{ record.phone_note }}</p>
            </div>
          </div>
          <span v-if="record.previous_phone" class="px-2.5 py-1 rounded-lg bg-white border border-amber-200 text-amber-900 font-mono font-bold text-[11px]">
            {{ locale === 'ja' ? '直前の旧番号' : locale === 'en' ? 'Previous Phone' : 'Số ĐT cũ gần nhất' }}: {{ record.previous_phone }}
          </span>
        </div>

        <div v-if="(record.phone_history || []).length > 0" class="divide-y divide-slate-100 px-6">
          <div v-for="(item, idx) in record.phone_history" :key="idx" class="py-3 flex flex-wrap items-center justify-between gap-3">
            <div class="space-y-0.5">
              <div class="font-mono font-bold text-slate-900">
                <span class="text-slate-500">{{ item.old_phone || '—' }}</span>
                <span class="mx-1.5 text-blue-800">→</span>
                <span class="text-emerald-700">{{ item.new_phone || '—' }}</span>
              </div>
              <div v-if="item.note" class="text-[11px] text-slate-600">📝 {{ item.note }}</div>
            </div>
            <div class="text-right text-[11px] text-slate-400 font-mono">
              <div>{{ item.changed_at ? new Date(item.changed_at).toLocaleString() : '' }}</div>
              <div v-if="item.changed_by" class="text-[10px] text-slate-500">{{ item.changed_by }}</div>
            </div>
          </div>
        </div>
      </div>

      <!-- S3 Images & Attached Documents Dossier Card -->
      <div v-if="heroImageUrl || licenseImageUrl || recordAttachments.length > 0" class="ui-card overflow-hidden">
        <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center justify-between">
          <div class="flex items-center gap-3">
            <div class="w-8 h-8 rounded-xl bg-sky-50 text-sky-600 flex items-center justify-center">
              <FileText class="w-4 h-4" />
            </div>
            <h3 class="text-xs font-bold text-slate-800">
              {{ locale === 'ja' ? '登録画像・S3添付書類' : locale === 'en' ? 'S3 Photos & Attached Documents' : 'Hình ảnh & Tài liệu Hồ sơ (AWS S3)' }}
            </h3>
          </div>
          <span class="px-2 py-0.5 rounded-md bg-sky-50 text-sky-700 font-mono font-bold text-[10px]">S3 BUCKET</span>
        </div>

        <div class="p-6 space-y-4">
          <div v-if="heroImageUrl || licenseImageUrl" class="flex flex-wrap gap-4">
            <div v-if="heroImageUrl" class="space-y-1.5">
              <div class="text-[11px] font-semibold text-slate-500">
                {{ locale === 'ja' ? 'メイン画像' : locale === 'en' ? 'Primary Image' : 'Hình ảnh chính' }}
              </div>
              <img
                :src="heroImageUrl"
                @click="lightboxUrl = heroImageUrl"
                class="w-28 h-28 rounded-2xl object-cover border border-slate-200 cursor-pointer hover:opacity-90 transition"
                alt="Primary S3"
              />
            </div>
            <div v-if="licenseImageUrl" class="space-y-1.5">
              <div class="text-[11px] font-semibold text-slate-500">
                {{ locale === 'ja' ? '運転免許証' : locale === 'en' ? 'Driver License' : 'Ảnh Bằng lái xe (GPLX)' }}
              </div>
              <img
                :src="licenseImageUrl"
                @click="lightboxUrl = licenseImageUrl"
                class="w-40 h-28 rounded-2xl object-cover border border-slate-200 cursor-pointer hover:opacity-90 transition"
                alt="License S3"
              />
            </div>
          </div>

          <div v-if="recordAttachments.length > 0" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
            <a
              v-for="(att, idx) in recordAttachments"
              :key="att.id || att.url || idx"
              :href="resolveMediaUrl(att.url, !(att.is_image || /\.(jpg|jpeg|png|webp|gif|svg)$/i.test(att.name || '')))"
              target="_blank"
              rel="noopener"
              class="p-3 rounded-xl border border-slate-200 hover:border-blue-400 bg-slate-50/40 flex items-center gap-3 transition"
            >
              <img
                v-if="att.is_image || /\.(jpg|jpeg|png|webp|gif|svg)$/i.test(att.name || '')"
                :src="resolveMediaUrl(att.url)"
                class="w-11 h-11 rounded-lg object-cover border border-slate-200 bg-white shrink-0"
                :alt="att.name"
              />
              <div v-else class="w-11 h-11 rounded-lg bg-indigo-50 text-indigo-700 font-mono font-extrabold text-[10px] flex items-center justify-center shrink-0 uppercase">
                {{ (att.name || 'FILE').split('.').pop()?.slice(0, 4) }}
              </div>
              <div class="min-w-0 flex-1">
                <div class="font-bold text-slate-800 truncate">{{ att.name }}</div>
                <div class="text-[10.5px] text-blue-800 font-semibold mt-0.5">
                  {{ locale === 'ja' ? 'S3ファイルを開く ↗' : locale === 'en' ? 'Open S3 File ↗' : 'Mở / Tải từ S3 ↗' }}
                </div>
              </div>
            </a>
          </div>
        </div>
      </div>

      <!-- Full-Screen Lightbox -->
      <Teleport to="body">
        <div v-if="lightboxUrl" @click="lightboxUrl = ''" class="fixed inset-0 z-[100] bg-slate-950/80 backdrop-blur-xs flex items-center justify-center p-4">
          <img :src="lightboxUrl" class="max-w-4xl max-h-[88vh] rounded-2xl shadow-2xl object-contain bg-white" alt="Preview" />
        </div>
      </Teleport>
    </div>

    <!-- Localized Delete Confirmation Modal -->
    <div v-if="showDeleteModal" @click.self="showDeleteModal = false" class="fixed inset-0 bg-slate-950/45 backdrop-blur-xs z-50 flex items-center justify-center p-4">
      <div class="bg-white rounded-2xl max-w-sm w-full p-6 shadow-2xl border border-slate-200 space-y-4 text-xs">
        <div class="flex items-center gap-3">
          <div class="w-10 h-10 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center shrink-0">
            <Trash2 class="w-5 h-5" />
          </div>
          <div class="text-sm font-bold text-slate-900">{{ t('confirmDeleteTitle') }}</div>
        </div>
        <p class="text-slate-600 leading-relaxed">{{ t('confirmDeleteDesc', { name: primaryHeading }) }}</p>
        <div class="flex justify-end gap-2 pt-2">
          <button type="button" :disabled="deletingRecord" @click="showDeleteModal = false" class="ui-btn-secondary">
            <X class="w-3.5 h-3.5" />
            <span>{{ t('cancelBtn') }}</span>
          </button>
          <button type="button" :disabled="deletingRecord" @click="executeDelete" class="ui-btn-danger bg-rose-600 text-white hover:bg-rose-700 border-rose-600">
            <Loader2 v-if="deletingRecord" class="w-3.5 h-3.5 animate-spin" />
            <Trash2 v-else class="w-3.5 h-3.5" />
            <span>{{ t('btnDeleteRecord') }}</span>
          </button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import {
  ArrowLeft,
  ArrowUpRight,
  Pencil,
  Trash2,
  User,
  KeyRound,
  ShieldCheck,
  ShieldAlert,
  Building2,
  Car,
  Link2,
  FileText,
  Gauge,
  CalendarClock,
  Award,
  Globe,
  MapPin,
  CreditCard,
  Loader2,
  X
} from 'lucide-vue-next'
import type { MasterResourceSlug } from '~/components/MasterModuleBar.vue'

const route = useRoute()
const { apiFetch, resolveMediaUrl, t, te, locale } = useAppState()
const toast = useToast()
const { branchLabel } = useBranches()
const lightboxUrl = ref('')

const resource = computed(() => String(route.params.resource || 'accounts') as MasterResourceSlug)
const resourceLabel = computed(() => {
  const stripEmoji = (s: string) => s.replace(/^[^\p{L}\p{N}]+\s*/u, '')
  const map: Record<string, string> = {
    accounts: stripEmoji(t('tabMasterAccounts')),
    vehicles: stripEmoji(t('tabMasterVehicles')),
    drivers: stripEmoji(t('tabMasterDrivers')),
    customers: stripEmoji(t('tabMasterCustomers')),
    companies: stripEmoji(t('masterCompTitle')),
    locations: stripEmoji(t('tabMasterCompanies'))
  }
  return map[resource.value] || resource.value
})
const recordId = computed(() => String(route.params.id || ''))
const apiBase = computed(() => (resource.value === 'accounts' ? '/masters/users' : `/masters/${resource.value}`))

const loading = ref(true)
const record = ref<any>(null)
const activeSessions = ref<any[]>([])
const extraStats = ref<any>({})
const showDeleteModal = ref(false)
const revokingSessions = ref(false)
const deletingRecord = ref(false)

const primaryHeading = computed(() => {
  if (!record.value) return ''
  if (resource.value === 'locations') {
    if (locale.value === 'ja') return record.value.name_ja || record.value.name_vi
    if (locale.value === 'en') return record.value.name_en || record.value.name_vi
    return record.value.name_vi
  }
  return record.value.plate_number || record.value.full_name || record.value.name || record.value.name_vi || ''
})

const avatarInitials = computed(() => (primaryHeading.value || 'DZ').trim().slice(0, 2).toUpperCase())
const heroImageUrl = computed(() => {
  const r = record.value
  if (!r) return ''
  return resolveMediaUrl(r.avatar_url || r.image_url || r.logo_url || '')
})
const licenseImageUrl = computed(() => resolveMediaUrl(record.value?.license_image_url || ''))
const recordAttachments = computed(() => (Array.isArray(record.value?.attachments) ? record.value.attachments : []))

const secondaryBadge = computed(() => {
  if (!record.value) return ''
  if (record.value.role) return te(record.value.role)
  if (record.value.location_type) return te(record.value.location_type)
  return record.value.code || record.value.employee_code || record.value.customer_code || ''
})

const subHeading = computed(() => {
  if (!record.value) return ''
  if (resource.value === 'vehicles') return `${record.value.brand} ${record.value.model}`
  return record.value.email || record.value.address || ''
})

const isActiveStatus = computed(() => {
  if (!record.value) return true
  if (typeof record.value.is_active === 'boolean') return record.value.is_active
  return record.value.status !== 'MAINTENANCE' && record.value.status !== 'INACTIVE'
})

const statusDisplay = computed(() => {
  if (!record.value) return ''
  if (resource.value === 'vehicles') return te(record.value.status)
  if (resource.value === 'drivers') return te(record.value.shift_status)
  return isActiveStatus.value ? t('statusActive') : t('statusLocked')
})

const kpiTiles = computed(() => {
  const r = record.value || {}
  if (resource.value === 'accounts') {
    return [
      { label: t('fieldRole'), value: te(r.role) || '-', icon: ShieldCheck, iconBg: 'bg-blue-50 text-blue-800' },
      { label: t('secActiveSessions'), value: String(activeSessions.value.length), icon: KeyRound, iconBg: 'bg-indigo-50 text-indigo-600' },
      { label: t('bioDevicesBadge', { count: r.biometric_devices_count ?? 0 }), value: String(r.biometric_devices_count ?? 0), icon: Award, iconBg: 'bg-emerald-50 text-emerald-600' },
      { label: t('colLang'), value: String(r.preferred_lang || 'vi').toUpperCase(), icon: Globe, iconBg: 'bg-amber-50 text-amber-600' }
    ]
  }
  if (resource.value === 'vehicles') {
    return [
      { label: t('fieldOdometerKm'), value: `${Math.round(r.current_odometer_km || 0).toLocaleString()} km`, icon: Gauge, iconBg: 'bg-blue-50 text-blue-800' },
      { label: t('fleetTodayGpsKm'), value: `${(r.today_km || 0).toFixed(1)} km`, icon: MapPin, iconBg: 'bg-emerald-50 text-emerald-600' },
      { label: t('detailTotalTrips'), value: String(extraStats.value.total_trips ?? 0), icon: CalendarClock, iconBg: 'bg-indigo-50 text-indigo-600' },
      { label: t('fieldSeats'), value: `${r.seat_capacity || 4} ${t('seatsUnit')}`, icon: Car, iconBg: 'bg-amber-50 text-amber-600' }
    ]
  }
  if (resource.value === 'drivers') {
    return [
      { label: t('fieldSafetyScore'), value: `⭐ ${r.safety_score ?? 95}/100`, icon: Award, iconBg: 'bg-emerald-50 text-emerald-600' },
      { label: t('fieldLicenseClass'), value: r.license_class || 'B2', icon: ShieldCheck, iconBg: 'bg-blue-50 text-blue-800' },
      { label: t('detailTotalTrips'), value: String(extraStats.value.total_trips ?? 0), icon: CalendarClock, iconBg: 'bg-indigo-50 text-indigo-600' },
      { label: t('colLanguages'), value: (r.spoken_languages || ['vi']).join('/').toUpperCase(), icon: Globe, iconBg: 'bg-amber-50 text-amber-600' }
    ]
  }
  if (resource.value === 'customers') {
    return [
      { label: t('colUsageTier'), value: te(r.customer_tier), icon: User, iconBg: 'bg-blue-50 text-blue-800' },
      { label: t('colLinkedCar'), value: r.dedicated_vehicle_plate || t('perTripLabel'), icon: Car, iconBg: 'bg-indigo-50 text-indigo-600' },
      { label: t('detailTotalTrips'), value: String(extraStats.value.total_trips ?? 0), icon: CalendarClock, iconBg: 'bg-emerald-50 text-emerald-600' },
      { label: t('colLang'), value: String(r.preferred_lang || 'vi').toUpperCase(), icon: Globe, iconBg: 'bg-amber-50 text-amber-600' }
    ]
  }
  if (resource.value === 'companies') {
    return [
      { label: t('fieldMonthlyQuota'), value: `${r.monthly_km_quota || 0} km`, icon: CreditCard, iconBg: 'bg-blue-50 text-blue-800' },
      { label: t('detailTotalVehicles'), value: String(extraStats.value.vehicles_count ?? 0), icon: Car, iconBg: 'bg-emerald-50 text-emerald-600' },
      { label: t('detailTotalUsers'), value: String(extraStats.value.users_count ?? 0), icon: User, iconBg: 'bg-indigo-50 text-indigo-600' },
      { label: t('detailTotalTrips'), value: String(extraStats.value.trips_count ?? 0), icon: CalendarClock, iconBg: 'bg-amber-50 text-amber-600' }
    ]
  }
  return [
    { label: t('fieldLocType'), value: te(r.location_type || 'OFFICE'), icon: MapPin, iconBg: 'bg-blue-50 text-blue-800' },
    { label: t('fieldGeofenceRadius'), value: `${r.geofence_radius_m || 150}m`, icon: ShieldCheck, iconBg: 'bg-emerald-50 text-emerald-600' },
    { label: t('fieldLatitude'), value: String(r.lat ?? '-'), icon: Globe, iconBg: 'bg-indigo-50 text-indigo-600' },
    { label: t('fieldLongitude'), value: String(r.lng ?? '-'), icon: Globe, iconBg: 'bg-amber-50 text-amber-600' }
  ]
})

const loadDetail = async () => {
  loading.value = true
  try {
    const res = await apiFetch(`${apiBase.value}/${recordId.value}`)
    const d = res.data
    if (resource.value === 'accounts') {
      record.value = d.account
      activeSessions.value = d.active_sessions || []
    } else if (resource.value === 'vehicles') {
      record.value = d.vehicle
      extraStats.value = { total_trips: d.total_trips }
    } else if (resource.value === 'drivers') {
      record.value = d.driver
      extraStats.value = { total_trips: d.total_trips }
    } else if (resource.value === 'customers') {
      record.value = d.customer
      extraStats.value = { total_trips: d.total_trips }
    } else if (resource.value === 'companies') {
      record.value = d.company
      extraStats.value = d.stats || {}
    } else {
      record.value = d
    }
  } finally {
    loading.value = false
  }
}

const revokeAllSessions = async () => {
  if (revokingSessions.value) return
  revokingSessions.value = true
  try {
    await apiFetch(`/masters/users/${recordId.value}/revoke-sessions`, { method: 'POST' })
    toast.success(t('toastSessionsRevoked'))
    await loadDetail()
  } finally {
    revokingSessions.value = false
  }
}

const executeDelete = async () => {
  if (deletingRecord.value) return
  deletingRecord.value = true
  try {
    await apiFetch(`${apiBase.value}/${recordId.value}`, { method: 'DELETE' })
    toast.info(t('toastDeletedSuccess'))
    navigateTo(`/masters/${resource.value}`)
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    deletingRecord.value = false
  }
}

onMounted(() => loadDetail())
</script>
