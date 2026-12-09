<template>
  <form @submit.prevent="handleSubmit" novalidate class="max-w-6xl mx-auto space-y-5 text-xs">
    <!-- =================================================================== -->
    <!-- TOP EXECUTIVE FORM HEADER & REQUIRED LEGEND                         -->
    <!-- =================================================================== -->
    <div class="ui-card p-5 flex flex-wrap items-center justify-between gap-4 border-l-4 border-l-blue-600">
      <div class="flex items-start gap-3.5">
        <div class="w-11 h-11 rounded-2xl bg-gradient-to-br from-blue-600 to-indigo-600 text-white flex items-center justify-center shadow-md shadow-blue-600/20 shrink-0">
          <component :is="moduleIcon" class="w-5 h-5" />
        </div>
        <div>
          <div class="flex items-center gap-2">
            <span class="px-2 py-0.5 rounded-md bg-blue-50 text-blue-700 font-bold text-[10px] uppercase tracking-wider">
              {{ mode === 'create' ? t('bcCreate') : t('bcEdit') }}
            </span>
            <span class="text-[11px] text-slate-400 font-medium">{{ t('dsModuleSubtitle') }}</span>
          </div>
          <h1 class="text-base font-extrabold text-slate-900 mt-1">{{ headerSubtitle }}</h1>
          <p class="text-[11px] text-slate-500 mt-0.5 flex items-center gap-1.5">
            <span class="inline-block w-1.5 h-1.5 rounded-full bg-rose-500"></span>
            <span>{{ t('reqLegendBanner') }}</span>
          </p>
        </div>
      </div>

      <NuxtLink :to="cancelUrl" class="ui-btn-secondary">
        <ArrowLeft class="w-3.5 h-3.5" />
        <span>{{ t('btnBackToList') }}</span>
      </NuxtLink>
    </div>

    <div v-if="errorMsg" class="p-4 rounded-2xl bg-rose-50 border border-rose-200 text-rose-700 font-semibold flex items-center gap-2.5">
      <AlertCircle class="w-4 h-4 shrink-0 text-rose-600" />
      <span>{{ errorMsg }}</span>
    </div>

    <!-- =================================================================== -->
    <!-- TWO-COLUMN ASYMMETRIC LAYOUT: FORM SECTIONS + STICKY PREVIEW        -->
    <!-- =================================================================== -->
    <div class="grid grid-cols-1 lg:grid-cols-[1fr_320px] gap-5 items-start">
      <!-- LEFT COLUMN: STRUCTURED SECTION CARDS -->
      <div class="space-y-5">
        <!-- --------------------------------------------------------------- -->
        <!-- 1. ACCOUNTS (LOGIN USERS & ROLES)                               -->
        <!-- --------------------------------------------------------------- -->
        <template v-if="resource === 'accounts'">
          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
                <User class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secBasicInfo') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <UiField :label="t('fieldFullName')" required :error="fieldError('full_name')">
                <div class="relative">
                  <User class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="acc.full_name"
                    @focusout="fv.touch('full_name')"
                    @keydown.enter="fv.onEnter('full_name', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('full_name') ? 'ui-input-error' : '']"
                    :placeholder="t('phFullName')"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldEmailLogin')" required :error="fieldError('email')">
                <div class="relative">
                  <Mail class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="acc.email"
                    type="email"
                    @focusout="fv.touch('email')"
                    @keydown.enter="fv.onEnter('email', $event, handleSubmit)"
                    :class="['ui-input pl-9 font-mono', fieldError('email') ? 'ui-input-error' : '']"
                    placeholder="user@vndrivez.com"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldPhone')" show-optional :error="fieldError('phone')">
                <div class="relative">
                  <Phone class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="acc.phone"
                    @focusout="fv.touch('phone')"
                    @keydown.enter="fv.onEnter('phone', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('phone') ? 'ui-input-error' : '']"
                    placeholder="0901 234 567"
                  />
                </div>
              </UiField>

              <UiField :label="t('colLang')" required :error="fieldError('preferred_lang')">
                <UiSelect
                  v-model="acc.preferred_lang"
                  :options="langOptions"
                  :invalid="Boolean(fieldError('preferred_lang'))"
                  @change="fv.touch('preferred_lang')"
                  @blur="fv.touch('preferred_lang')"
                />
              </UiField>

              <UiField :label="locale === 'ja' ? '旧電話番号（自動保存／予備）' : locale === 'en' ? 'Previous Phone (Auto-saved)' : 'Số điện thoại cũ trước đó'" show-optional :error="fieldError('previous_phone')">
                <input
                  v-model="acc.previous_phone"
                  @focusout="fv.touch('previous_phone')"
                  @keydown.enter="fv.onEnter('previous_phone', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('previous_phone') ? 'ui-input-error' : '']"
                  placeholder="Tự động lưu khi đổi SĐT"
                />
              </UiField>

              <UiField :label="locale === 'ja' ? '電話番号メモ・変更理由' : locale === 'en' ? 'Phone Change Note' : 'Ghi chú SĐT / Lý do đổi số'" show-optional>
                <input v-model="acc.phone_note" class="ui-input" placeholder="VD: Đổi SIM mới, số cũ vẫn dùng Zalo..." />
              </UiField>
            </div>
          </div>

          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
                <ShieldCheck class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secAccessSecurity') }}</div>
            </div>
            <div class="p-6 space-y-4">
              <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                <UiField :label="t('fieldRole')" required :error="fieldError('role')">
                  <UiSelect
                    v-model="acc.role"
                    :options="roleOptions"
                    :invalid="Boolean(fieldError('role'))"
                    @change="fv.touch('role')"
                    @blur="fv.touch('role')"
                  />
                </UiField>

                <UiField :label="t('colCompany')" show-optional>
                  <AsyncSelect
                    v-model="acc.company_id"
                    endpoint="/masters/companies"
                    :limit="30"
                    :initial-label="acc.company_name"
                    :empty-option-label="t('centralFleetLabel')"
                    :format-item="fmtCompany"
                    @select="(c) => { acc.company_name = c?.name || '' }"
                  />
                </UiField>
              </div>

              <UiField :label="t('password')" :required="false" show-optional :hint="t('fieldNewPasswordOpt')" :error="fieldError('password')">
                <div class="relative">
                  <Lock class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="acc.password"
                    type="password"
                    @focusout="fv.touch('password')"
                    @keydown.enter="fv.onEnter('password', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('password') ? 'ui-input-error' : '']"
                    placeholder="Password@123"
                  />
                </div>
              </UiField>

              <UiSwitch
                v-model="acc.is_active"
                :label="t('fieldAccountActive')"
                :description="acc.is_active ? t('statusActive') : t('statusLocked')"
              />
            </div>
          </div>
        </template>

        <!-- --------------------------------------------------------------- -->
        <!-- 2. VEHICLES                                                     -->
        <!-- --------------------------------------------------------------- -->
        <template v-else-if="resource === 'vehicles'">
          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
                <Car class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secBasicInfo') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <UiField :label="t('fieldCode')" required :error="fieldError('code')">
                <div class="relative">
                  <Hash class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="veh.code"
                    @focusout="fv.touch('code')"
                    @keydown.enter="fv.onEnter('code', $event, handleSubmit)"
                    :placeholder="t('vehCodePh')"
                    :class="['ui-input pl-9 font-mono uppercase', fieldError('code') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldPlateNumber')" required :error="fieldError('plate_number')">
                <div class="relative">
                  <Car class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="veh.plate_number"
                    @focusout="fv.touch('plate_number')"
                    @keydown.enter="fv.onEnter('plate_number', $event, handleSubmit)"
                    :placeholder="t('vehPlatePh')"
                    :class="['ui-input pl-9 font-bold uppercase', fieldError('plate_number') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldBrand')" required :error="fieldError('brand')">
                <input
                  v-model="veh.brand"
                  @focusout="fv.touch('brand')"
                  @keydown.enter="fv.onEnter('brand', $event, handleSubmit)"
                  :placeholder="t('vehBrandPh')"
                  :class="['ui-input', fieldError('brand') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('fieldModel')" required :error="fieldError('model')">
                <input
                  v-model="veh.model"
                  @focusout="fv.touch('model')"
                  @keydown.enter="fv.onEnter('model', $event, handleSubmit)"
                  :placeholder="t('vehModelPh')"
                  :class="['ui-input', fieldError('model') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('colCategory')" required :error="fieldError('vehicle_category')">
                <UiSelect
                  v-model="veh.vehicle_category"
                  :options="vehicleCatOptions"
                  :invalid="Boolean(fieldError('vehicle_category'))"
                  @change="fv.touch('vehicle_category')"
                  @blur="fv.touch('vehicle_category')"
                />
              </UiField>

              <UiField :label="t('fieldBranch')" required :error="fieldError('branch_code')">
                <UiSelect
                  v-model="veh.branch_code"
                  :options="branchOptions"
                  :invalid="Boolean(fieldError('branch_code'))"
                  @change="fv.touch('branch_code')"
                  @blur="fv.touch('branch_code')"
                />
              </UiField>

              <UiField :label="t('fieldSeats')" required :error="fieldError('seat_capacity')">
                <input
                  v-model.number="veh.seat_capacity"
                  type="number"
                  min="2"
                  max="60"
                  @focusout="fv.touch('seat_capacity')"
                  @change="fv.touch('seat_capacity')"
                  @keydown.enter="fv.onEnter('seat_capacity', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('seat_capacity') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('fieldManufYear')" show-optional :error="fieldError('manufacture_year')">
                <input
                  v-model.number="veh.manufacture_year"
                  type="number"
                  min="1995"
                  max="2035"
                  @focusout="fv.touch('manufacture_year')"
                  @change="fv.touch('manufacture_year')"
                  @keydown.enter="fv.onEnter('manufacture_year', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('manufacture_year') ? 'ui-input-error' : '']"
                />
              </UiField>
            </div>
          </div>

          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
                <Settings2 class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secOperationalSpecs') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <UiField
                :label="t('colFixedDriver')"
                required
                :error="fieldError('fixed_driver_id')"
                :hint="
                  trMedia(
                    'Mỗi xe phải có 1 lái xe mặc định cố định. Khi điều phối chọn xe, hệ thống sẽ tự chọn lái xe này (nếu đổi người khác sẽ đánh dấu Thay lái xe).',
                    'Every vehicle requires 1 fixed default chauffeur. Dispatch auto-fills this driver when picking the vehicle and flags any substitution.',
                    '各車両には専属ドライバー1名が必須です。配車時に自動設定され、別ドライバー選択時は運転手交代として記録されます。'
                  )
                "
              >
                <AsyncSelect
                  v-model="veh.fixed_driver_id"
                  endpoint="/masters/drivers"
                  value-key="user_id"
                  :limit="30"
                  :clearable="false"
                  :initial-label="veh.fixed_driver_name"
                  :invalid="Boolean(fieldError('fixed_driver_id'))"
                  :placeholder="t('fieldPickDriverPh')"
                  :format-item="fmtDriver"
                  @select="(d) => { veh.fixed_driver_name = d?.full_name || ''; fv.touch('fixed_driver_id') }"
                  @change="fv.touch('fixed_driver_id')"
                  @blur="fv.touch('fixed_driver_id')"
                />
              </UiField>

              <UiField :label="t('colCompanyTenant')" show-optional>
                <AsyncSelect
                  v-model="veh.company_id"
                  endpoint="/masters/companies"
                  :limit="30"
                  :initial-label="veh.company_name"
                  :empty-option-label="t('centralFleetLabel')"
                  :format-item="fmtCompany"
                  @select="(c) => { veh.company_name = c?.name || '' }"
                />
              </UiField>

              <UiField :label="t('colStatus')" required :error="fieldError('status')">
                <UiSelect
                  v-model="veh.status"
                  :options="vehicleStatusOptions"
                  :invalid="Boolean(fieldError('status'))"
                  @change="fv.touch('status')"
                  @blur="fv.touch('status')"
                />
              </UiField>

              <UiField :label="t('fieldOdometerKm')" show-optional :error="fieldError('current_odometer_km')">
                <input
                  v-model.number="veh.current_odometer_km"
                  type="number"
                  min="0"
                  step="10"
                  @focusout="fv.touch('current_odometer_km')"
                  @change="fv.touch('current_odometer_km')"
                  @keydown.enter="fv.onEnter('current_odometer_km', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('current_odometer_km') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('fieldColor')" show-optional>
                <input v-model="veh.color" class="ui-input" />
              </UiField>

              <UiField :label="t('fieldOldPlate')" show-optional>
                <input v-model="veh.old_plate_number" class="ui-input font-mono" />
              </UiField>

              <div class="md:col-span-2">
                <UiField :label="t('fieldEquipments')" show-optional>
                  <input v-model="veh.equipments_csv" :placeholder="t('phEquipments')" class="ui-input" />
                </UiField>
              </div>
            </div>
          </div>
        </template>

        <!-- --------------------------------------------------------------- -->
        <!-- 3. DRIVERS                                                      -->
        <!-- --------------------------------------------------------------- -->
        <template v-else-if="resource === 'drivers'">
          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
                <UserCheck class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secBasicInfo') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <UiField :label="t('colEmpCode')" required :error="fieldError('employee_code')">
                <div class="relative">
                  <Hash class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="drv.employee_code"
                    @focusout="fv.touch('employee_code')"
                    @keydown.enter="fv.onEnter('employee_code', $event, handleSubmit)"
                    :placeholder="t('drvCodePh')"
                    :class="['ui-input pl-9 font-mono uppercase', fieldError('employee_code') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldFullName')" required :error="fieldError('full_name')">
                <div class="relative">
                  <User class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="drv.full_name"
                    @focusout="fv.touch('full_name')"
                    @keydown.enter="fv.onEnter('full_name', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('full_name') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldEmailLogin')" required :error="fieldError('email')">
                <div class="relative">
                  <Mail class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="drv.email"
                    type="email"
                    @focusout="fv.touch('email')"
                    @keydown.enter="fv.onEnter('email', $event, handleSubmit)"
                    :class="['ui-input pl-9 font-mono', fieldError('email') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldPhone')" required :error="fieldError('phone')">
                <div class="relative">
                  <Phone class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="drv.phone"
                    @focusout="fv.touch('phone')"
                    @keydown.enter="fv.onEnter('phone', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('phone') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="locale === 'ja' ? '旧電話番号（自動保存／予備）' : locale === 'en' ? 'Previous Phone (Auto-saved)' : 'Số điện thoại cũ trước đó'" show-optional :error="fieldError('previous_phone')">
                <input
                  v-model="drv.previous_phone"
                  @focusout="fv.touch('previous_phone')"
                  @keydown.enter="fv.onEnter('previous_phone', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('previous_phone') ? 'ui-input-error' : '']"
                  placeholder="Tự động lưu khi đổi SĐT"
                />
              </UiField>

              <UiField :label="locale === 'ja' ? '電話番号メモ・変更理由' : locale === 'en' ? 'Phone Change Note' : 'Ghi chú SĐT / Lý do đổi số'" show-optional>
                <input v-model="drv.phone_note" class="ui-input" placeholder="VD: Đổi sang số công ty mới..." />
              </UiField>
            </div>
          </div>

          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
                <Award class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secOperationalSpecs') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <UiField :label="t('fieldLicenseNo')" required :error="fieldError('license_number')">
                <input
                  v-model="drv.license_number"
                  @focusout="fv.touch('license_number')"
                  @keydown.enter="fv.onEnter('license_number', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('license_number') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('fieldLicenseClass')" required :error="fieldError('license_class')">
                <UiSelect
                  v-model="drv.license_class"
                  :options="licenseOptions"
                  :invalid="Boolean(fieldError('license_class'))"
                  @change="fv.touch('license_class')"
                  @blur="fv.touch('license_class')"
                />
              </UiField>

              <UiField :label="t('fieldLicenseExp')" required :error="fieldError('license_expiry')">
                <input
                  v-model="drv.license_expiry"
                  type="date"
                  @change="fv.touch('license_expiry')"
                  @focusout="fv.touch('license_expiry')"
                  :class="['ui-input font-mono', fieldError('license_expiry') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('colDriverType')" required :error="fieldError('driver_type')">
                <UiSelect
                  v-model="drv.driver_type"
                  :options="driverTypeOptions"
                  :invalid="Boolean(fieldError('driver_type'))"
                  @change="fv.touch('driver_type')"
                  @blur="fv.touch('driver_type')"
                />
              </UiField>

              <UiField :label="t('fieldBranch')" required :error="fieldError('branch_code')">
                <UiSelect
                  v-model="drv.branch_code"
                  :options="branchOptions"
                  :invalid="Boolean(fieldError('branch_code'))"
                  @change="fv.touch('branch_code')"
                  @blur="fv.touch('branch_code')"
                />
              </UiField>

              <UiField :label="t('colShiftStatus')" required :error="fieldError('shift_status')">
                <UiSelect
                  v-model="drv.shift_status"
                  :options="shiftStatusOptions"
                  :invalid="Boolean(fieldError('shift_status'))"
                  @change="fv.touch('shift_status')"
                  @blur="fv.touch('shift_status')"
                />
              </UiField>

              <UiField :label="t('fieldSafetyScore')" show-optional :error="fieldError('safety_score')">
                <input
                  v-model.number="drv.safety_score"
                  type="number"
                  min="0"
                  max="100"
                  @focusout="fv.touch('safety_score')"
                  @change="fv.touch('safety_score')"
                  @keydown.enter="fv.onEnter('safety_score', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('safety_score') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('fieldSpokenLangs')" show-optional>
                <input v-model="drv.spoken_csv" placeholder="vi, en, ja" class="ui-input" />
              </UiField>

              <UiField :label="t('fieldPersonalNote')" show-optional>
                <input v-model="drv.personal_constraint_note" class="ui-input" />
              </UiField>

              <UiField :label="t('fieldRestrictedNote')" show-optional>
                <input v-model="drv.restricted_client_note" class="ui-input" />
              </UiField>
            </div>
          </div>

          <!-- Implicit Mobile App Access Card for Driver -->
          <div class="ui-card overflow-hidden border-emerald-200/80">
            <div class="px-6 py-4 bg-emerald-50/60 border-b border-emerald-100 flex items-center justify-between gap-3 flex-wrap">
              <div class="flex items-center gap-3">
                <div class="w-8 h-8 rounded-xl bg-emerald-100 text-emerald-700 flex items-center justify-center">
                  <Smartphone class="w-4 h-4" />
                </div>
                <div>
                  <div class="font-bold text-slate-800 text-xs">
                    {{ trMedia('Quyền đăng nhập Ứng dụng Di động (VnDriveZ Driver)', 'Mobile App Login Access (VnDriveZ Driver)', 'モバイルアプリ専用ログイン権限 (VnDriveZ Driver)') }}
                  </div>
                  <div class="text-[11px] text-emerald-800 mt-0.5">
                    {{
                      trMedia(
                        'Tự động gán ngầm quyền DRIVER để đăng nhập App Lái xe — không có quyền đăng nhập Web Quản lý.',
                        'Implicitly granted DRIVER role for VnDriveZ Driver App only — blocked from Web Admin Console.',
                        'DRIVER権限が自動付与され、運転手アプリのみログイン可能です（Web管理画面へのアクセス権限なし）。'
                      )
                    }}
                  </div>
                </div>
              </div>
              <span class="px-2.5 py-1 rounded-full bg-emerald-600 text-white text-[10px] font-extrabold tracking-wide">
                📱 APP ONLY • NO WEB ACCESS
              </span>
            </div>
            <div class="p-6 space-y-4">
              <UiField
                :label="trMedia('Mật khẩu đăng nhập App Lái xe', 'Driver App Password', '運転手アプリ用パスワード')"
                :required="false"
                show-optional
                :error="fieldError('password')"
                :hint="
                  mode === 'create'
                    ? trMedia('Để trống sẽ dùng mật khẩu mặc định: Password@123', 'Leave blank to use default: Password@123', '空欄の場合は初期パスワード Password@123 が設定されます')
                    : t('fieldNewPasswordOpt')
                "
              >
                <div class="relative">
                  <Lock class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="drv.password"
                    type="password"
                    @focusout="fv.touch('password')"
                    @keydown.enter="fv.onEnter('password', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('password') ? 'ui-input-error' : '']"
                    placeholder="Password@123"
                  />
                </div>
              </UiField>

              <UiSwitch
                v-model="drv.is_active"
                :label="trMedia('Cho phép đăng nhập VnDriveZ Driver App', 'Allow VnDriveZ Driver App Login', 'VnDriveZ Driverアプリのログインを許可')"
                :description="drv.is_active ? t('statusActive') : t('statusLocked')"
              />
            </div>
          </div>
        </template>

        <!-- --------------------------------------------------------------- -->
        <!-- 4. CUSTOMERS                                                    -->
        <!-- --------------------------------------------------------------- -->
        <template v-else-if="resource === 'customers'">
          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
                <Users class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secBasicInfo') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <UiField :label="t('colCusCode')" required :error="fieldError('customer_code')">
                <div class="relative">
                  <Hash class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="cus.customer_code"
                    @focusout="fv.touch('customer_code')"
                    @keydown.enter="fv.onEnter('customer_code', $event, handleSubmit)"
                    :placeholder="t('cusCodePh')"
                    :class="['ui-input pl-9 font-mono uppercase', fieldError('customer_code') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldFullName')" required :error="fieldError('full_name')">
                <div class="relative">
                  <User class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="cus.full_name"
                    @focusout="fv.touch('full_name')"
                    @keydown.enter="fv.onEnter('full_name', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('full_name') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldEmailLogin')" required :error="fieldError('email')">
                <div class="relative">
                  <Mail class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="cus.email"
                    type="email"
                    @focusout="fv.touch('email')"
                    @keydown.enter="fv.onEnter('email', $event, handleSubmit)"
                    :class="['ui-input pl-9 font-mono', fieldError('email') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('fieldPhone')" show-optional :error="fieldError('phone')">
                <div class="relative">
                  <Phone class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="cus.phone"
                    @focusout="fv.touch('phone')"
                    @keydown.enter="fv.onEnter('phone', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('phone') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="locale === 'ja' ? '旧電話番号（自動保存／予備）' : locale === 'en' ? 'Previous Phone (Auto-saved)' : 'Số điện thoại cũ trước đó'" show-optional :error="fieldError('previous_phone')">
                <input
                  v-model="cus.previous_phone"
                  @focusout="fv.touch('previous_phone')"
                  @keydown.enter="fv.onEnter('previous_phone', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('previous_phone') ? 'ui-input-error' : '']"
                  placeholder="Tự động lưu khi đổi SĐT"
                />
              </UiField>

              <UiField :label="locale === 'ja' ? '電話番号メモ・変更理由' : locale === 'en' ? 'Phone Change Note' : 'Ghi chú SĐT / Lý do đổi số'" show-optional>
                <input v-model="cus.phone_note" class="ui-input" placeholder="VD: Số trợ lý cũ / Đổi SIM mới..." />
              </UiField>
            </div>
          </div>

          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
                <Settings2 class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secOperationalSpecs') }}</div>
            </div>
            <div class="p-6 space-y-4">
              <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                <UiField :label="t('colUsageTier')" required :error="fieldError('customer_tier')">
                  <UiSelect
                    v-model="cus.customer_tier"
                    :options="customerTierOptions"
                    :invalid="Boolean(fieldError('customer_tier'))"
                    @change="fv.touch('customer_tier')"
                    @blur="fv.touch('customer_tier')"
                  />
                </UiField>

                <UiField :label="t('colCompany')" show-optional>
                  <AsyncSelect
                    v-model="cus.company_id"
                    endpoint="/masters/companies"
                    :limit="30"
                    :initial-label="cus.company_name"
                    :empty-option-label="t('walkInClientLabel')"
                    :format-item="fmtCompany"
                    @select="(c) => { cus.company_name = c?.name || '' }"
                  />
                </UiField>

                <UiField :label="t('colLinkedCar')" show-optional>
                  <AsyncSelect
                    v-model="cus.dedicated_vehicle_id"
                    endpoint="/masters/vehicles"
                    :limit="30"
                    :initial-label="cus.dedicated_vehicle_plate"
                    :empty-option-label="t('perTripLabel')"
                    :format-item="fmtVehicle"
                    @select="(v) => { cus.dedicated_vehicle_plate = v?.plate_number || '' }"
                  />
                </UiField>

                <UiField :label="t('colLang')" required :error="fieldError('preferred_lang')">
                  <UiSelect
                    v-model="cus.preferred_lang"
                    :options="langOptions"
                    :invalid="Boolean(fieldError('preferred_lang'))"
                    @change="fv.touch('preferred_lang')"
                    @blur="fv.touch('preferred_lang')"
                  />
                </UiField>

                <UiField :label="t('fieldJobTitle')" show-optional>
                  <input v-model="cus.job_title" class="ui-input" />
                </UiField>

                <UiField :label="t('fieldDefaultPickup')" show-optional>
                  <input v-model="cus.default_pickup_address" class="ui-input" />
                </UiField>
              </div>

              <UiSwitch
                v-model="cus.can_approve_ot"
                :label="t('fieldCanApproveOt')"
              />
            </div>
          </div>

          <!-- Implicit Mobile App Access Card for Customer -->
          <div class="ui-card overflow-hidden border-indigo-200/80">
            <div class="px-6 py-4 bg-indigo-50/60 border-b border-indigo-100 flex items-center justify-between gap-3 flex-wrap">
              <div class="flex items-center gap-3">
                <div class="w-8 h-8 rounded-xl bg-indigo-100 text-indigo-700 flex items-center justify-center">
                  <Smartphone class="w-4 h-4" />
                </div>
                <div>
                  <div class="font-bold text-slate-800 text-xs">
                    {{ trMedia('Quyền đăng nhập Ứng dụng Di động (VnDriveZ Customer)', 'Mobile App Login Access (VnDriveZ Customer)', 'モバイルアプリ専用ログイン権限 (VnDriveZ Customer)') }}
                  </div>
                  <div class="text-[11px] text-indigo-800 mt-0.5">
                    {{
                      trMedia(
                        'Tự động gán ngầm quyền PASSENGER để đăng nhập App Khách hàng — không có quyền đăng nhập Web Quản lý.',
                        'Implicitly granted PASSENGER role for VnDriveZ Customer App only — blocked from Web Admin Console.',
                        'PASSENGER権限が自動付与され、顧客アプリのみログイン可能です（Web管理画面へのアクセス権限なし）。'
                      )
                    }}
                  </div>
                </div>
              </div>
              <span class="px-2.5 py-1 rounded-full bg-indigo-600 text-white text-[10px] font-extrabold tracking-wide">
                📱 APP ONLY • NO WEB ACCESS
              </span>
            </div>
            <div class="p-6 space-y-4">
              <UiField
                :label="trMedia('Mật khẩu đăng nhập App Khách hàng', 'Customer App Password', '顧客アプリ用パスワード')"
                :required="false"
                show-optional
                :error="fieldError('password')"
                :hint="
                  mode === 'create'
                    ? trMedia('Để trống sẽ dùng mật khẩu mặc định: Password@123', 'Leave blank to use default: Password@123', '空欄の場合は初期パスワード Password@123 が設定されます')
                    : t('fieldNewPasswordOpt')
                "
              >
                <div class="relative">
                  <Lock class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="cus.password"
                    type="password"
                    @focusout="fv.touch('password')"
                    @keydown.enter="fv.onEnter('password', $event, handleSubmit)"
                    :class="['ui-input pl-9', fieldError('password') ? 'ui-input-error' : '']"
                    placeholder="Password@123"
                  />
                </div>
              </UiField>

              <UiSwitch
                v-model="cus.is_active"
                :label="trMedia('Cho phép đăng nhập VnDriveZ Customer App', 'Allow VnDriveZ Customer App Login', 'VnDriveZ Customerアプリのログインを許可')"
                :description="cus.is_active ? t('statusActive') : t('statusLocked')"
              />
            </div>
          </div>
        </template>

        <!-- --------------------------------------------------------------- -->
        <!-- 5. COMPANIES                                                    -->
        <!-- --------------------------------------------------------------- -->
        <template v-else-if="resource === 'companies'">
          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
                <Building2 class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secBasicInfo') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <UiField :label="t('fieldCode')" required :error="fieldError('code')">
                <div class="relative">
                  <Hash class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                  <input
                    v-model="comp.code"
                    @focusout="fv.touch('code')"
                    @keydown.enter="fv.onEnter('code', $event, handleSubmit)"
                    :placeholder="t('compCodePh')"
                    :class="['ui-input pl-9 font-mono uppercase', fieldError('code') ? 'ui-input-error' : '']"
                  />
                </div>
              </UiField>

              <UiField :label="t('colCategory')" required :error="fieldError('company_type')">
                <UiSelect
                  v-model="comp.company_type"
                  :options="companyTypeOptions"
                  :invalid="Boolean(fieldError('company_type'))"
                  @change="fv.touch('company_type')"
                  @blur="fv.touch('company_type')"
                />
              </UiField>

              <div class="md:col-span-2">
                <UiField :label="t('compNamePh')" required :error="fieldError('name')">
                  <div class="relative">
                    <Building2 class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                    <input
                      v-model="comp.name"
                      @focusout="fv.touch('name')"
                      @keydown.enter="fv.onEnter('name', $event, handleSubmit)"
                      :class="['ui-input pl-9 font-semibold', fieldError('name') ? 'ui-input-error' : '']"
                    />
                  </div>
                </UiField>
              </div>

              <UiField :label="t('fieldTaxCode')" show-optional>
                <input v-model="comp.tax_code" class="ui-input font-mono" />
              </UiField>

              <UiField :label="t('colLang')" required :error="fieldError('default_lang')">
                <UiSelect
                  v-model="comp.default_lang"
                  :options="langOptions"
                  :invalid="Boolean(fieldError('default_lang'))"
                  @change="fv.touch('default_lang')"
                  @blur="fv.touch('default_lang')"
                />
              </UiField>

              <UiField :label="t('fieldContactPerson')" show-optional>
                <input v-model="comp.contact_person" class="ui-input" />
              </UiField>

              <UiField :label="t('fieldPhone')" show-optional :error="fieldError('contact_phone')">
                <input
                  v-model="comp.contact_phone"
                  @focusout="fv.touch('contact_phone')"
                  @keydown.enter="fv.onEnter('contact_phone', $event, handleSubmit)"
                  :class="['ui-input', fieldError('contact_phone') ? 'ui-input-error' : '']"
                />
              </UiField>

              <div class="md:col-span-2">
                <UiField :label="t('fieldAddress')" show-optional>
                  <input v-model="comp.address" class="ui-input" />
                </UiField>
              </div>
            </div>
          </div>

          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-amber-50 text-amber-600 flex items-center justify-center">
                <CreditCard class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secContractPricing') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-3 gap-4">
              <UiField :label="t('fieldMonthlyQuota')" required :error="fieldError('monthly_km_quota')">
                <input
                  v-model.number="comp.monthly_km_quota"
                  type="number"
                  min="0"
                  step="100"
                  @focusout="fv.touch('monthly_km_quota')"
                  @change="fv.touch('monthly_km_quota')"
                  @keydown.enter="fv.onEnter('monthly_km_quota', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('monthly_km_quota') ? 'ui-input-error' : '']"
                />
              </UiField>
              <UiField :label="t('fieldOverKmRate')" required :error="fieldError('over_km_rate_vnd')">
                <input
                  v-model.number="comp.over_km_rate_vnd"
                  type="number"
                  min="0"
                  step="500"
                  @focusout="fv.touch('over_km_rate_vnd')"
                  @change="fv.touch('over_km_rate_vnd')"
                  @keydown.enter="fv.onEnter('over_km_rate_vnd', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('over_km_rate_vnd') ? 'ui-input-error' : '']"
                />
              </UiField>
              <UiField :label="t('fieldOtHourlyRate')" required :error="fieldError('ot_hourly_rate_vnd')">
                <input
                  v-model.number="comp.ot_hourly_rate_vnd"
                  type="number"
                  min="0"
                  step="5000"
                  @focusout="fv.touch('ot_hourly_rate_vnd')"
                  @change="fv.touch('ot_hourly_rate_vnd')"
                  @keydown.enter="fv.onEnter('ot_hourly_rate_vnd', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('ot_hourly_rate_vnd') ? 'ui-input-error' : '']"
                />
              </UiField>
            </div>
          </div>
        </template>

        <!-- --------------------------------------------------------------- -->
        <!-- 6. LOCATIONS                                                    -->
        <!-- --------------------------------------------------------------- -->
        <template v-else>
          <div class="ui-card overflow-hidden">
            <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center gap-3">
              <div class="w-8 h-8 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
                <MapPin class="w-4 h-4" />
              </div>
              <div class="font-bold text-slate-800 text-xs">{{ t('secBasicInfo') }}</div>
            </div>
            <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
              <div class="md:col-span-2">
                <UiField :label="t('fieldLocNameVi')" required :error="fieldError('name_vi')">
                  <input
                    v-model="loc.name_vi"
                    @focusout="fv.touch('name_vi')"
                    @keydown.enter="fv.onEnter('name_vi', $event, handleSubmit)"
                    :class="['ui-input font-semibold', fieldError('name_vi') ? 'ui-input-error' : '']"
                  />
                </UiField>
              </div>

              <UiField :label="t('fieldLocNameEn')" show-optional>
                <input v-model="loc.name_en" class="ui-input" />
              </UiField>

              <UiField :label="t('fieldLocNameJa')" show-optional>
                <input v-model="loc.name_ja" class="ui-input" />
              </UiField>

              <div class="md:col-span-2">
                <UiField :label="t('fieldAddress')" required :error="fieldError('address')">
                  <div class="relative">
                    <MapPin class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                    <input
                      v-model="loc.address"
                      @focusout="fv.touch('address')"
                      @keydown.enter="fv.onEnter('address', $event, handleSubmit)"
                      :class="['ui-input pl-9', fieldError('address') ? 'ui-input-error' : '']"
                    />
                  </div>
                </UiField>
              </div>

              <UiField :label="t('fieldLocType')" required :error="fieldError('location_type')">
                <UiSelect
                  v-model="loc.location_type"
                  :options="locTypeOptions"
                  :invalid="Boolean(fieldError('location_type'))"
                  @change="fv.touch('location_type')"
                  @blur="fv.touch('location_type')"
                />
              </UiField>

              <UiField :label="t('colCompany')" show-optional>
                <AsyncSelect
                  v-model="loc.company_id"
                  endpoint="/masters/companies"
                  :limit="30"
                  :initial-label="loc.company_name"
                  :empty-option-label="t('centralFleetLabel')"
                  :format-item="fmtCompany"
                />
              </UiField>

              <UiField :label="t('fieldLatitude')" required :error="fieldError('lat')">
                <input
                  v-model.number="loc.lat"
                  type="number"
                  step="0.0001"
                  @focusout="fv.touch('lat')"
                  @change="fv.touch('lat')"
                  @keydown.enter="fv.onEnter('lat', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('lat') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('fieldLongitude')" required :error="fieldError('lng')">
                <input
                  v-model.number="loc.lng"
                  type="number"
                  step="0.0001"
                  @focusout="fv.touch('lng')"
                  @change="fv.touch('lng')"
                  @keydown.enter="fv.onEnter('lng', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('lng') ? 'ui-input-error' : '']"
                />
              </UiField>

              <UiField :label="t('fieldGeofenceRadius')" required :error="fieldError('geofence_radius_m')">
                <input
                  v-model.number="loc.geofence_radius_m"
                  type="number"
                  min="30"
                  max="5000"
                  @focusout="fv.touch('geofence_radius_m')"
                  @change="fv.touch('geofence_radius_m')"
                  @keydown.enter="fv.onEnter('geofence_radius_m', $event, handleSubmit)"
                  :class="['ui-input font-mono', fieldError('geofence_radius_m') ? 'ui-input-error' : '']"
                />
              </UiField>
            </div>
          </div>
        </template>

        <!-- --------------------------------------------------------------- -->
        <!-- SHARED S3 IMAGE & DOCUMENT UPLOADER FOR ALL 6 MASTER MODULES    -->
        <!-- --------------------------------------------------------------- -->
        <S3MediaUploader
          v-if="resource === 'accounts'"
          v-model:image-url="acc.avatar_url"
          v-model:attachments="acc.attachments"
          :primary-image-label="trMedia('Ảnh đại diện tài khoản (Avatar)', 'Account Avatar Photo', 'アカウントプロフィール画像')"
          entity-type="users"
          :entity-id="recordId"
          category="MASTER_DOCUMENT"
        />
        <S3MediaUploader
          v-else-if="resource === 'vehicles'"
          v-model:image-url="veh.image_url"
          v-model:attachments="veh.attachments"
          :primary-image-label="trMedia('Ảnh phương tiện thực tế', 'Vehicle Photo', '車両外観・実車写真')"
          entity-type="vehicles"
          :entity-id="recordId"
          category="MASTER_VEHICLE"
        />
        <S3MediaUploader
          v-else-if="resource === 'drivers'"
          v-model:image-url="drv.avatar_url"
          v-model:secondary-image-url="drv.license_image_url"
          v-model:attachments="drv.attachments"
          show-secondary-image
          :primary-image-label="trMedia('Ảnh chân dung Tài xế', 'Driver Portrait Photo', '運転手顔写真')"
          :secondary-image-label="trMedia('Ảnh Bằng lái xe (GPLX)', 'Driver License Photo', '運転免許証画像')"
          entity-type="drivers"
          :entity-id="recordId"
          category="MASTER_DOCUMENT"
        />
        <S3MediaUploader
          v-else-if="resource === 'customers'"
          v-model:image-url="cus.avatar_url"
          v-model:attachments="cus.attachments"
          :primary-image-label="trMedia('Ảnh đại diện Khách hàng', 'Customer Avatar Photo', '顧客プロフィール画像')"
          entity-type="customers"
          :entity-id="recordId"
          category="MASTER_DOCUMENT"
        />
        <S3MediaUploader
          v-else-if="resource === 'companies'"
          v-model:image-url="comp.logo_url"
          v-model:attachments="comp.attachments"
          :primary-image-label="trMedia('Logo Doanh nghiệp / Đối tác', 'Corporate Logo', '企業・取引先ロゴ')"
          entity-type="companies"
          :entity-id="recordId"
          category="MASTER_DOCUMENT"
        />
        <S3MediaUploader
          v-else
          v-model:image-url="loc.image_url"
          v-model:attachments="loc.attachments"
          :primary-image-label="trMedia('Ảnh Cổng đón / Sảnh tòa nhà / Nhà máy', 'Pickup Gate / Building Photo', '乗車ゲート・建物外観写真')"
          entity-type="locations"
          :entity-id="recordId"
          category="MASTER_DOCUMENT"
        />
      </div>

      <!-- ================================================================= -->
      <!-- RIGHT STICKY SIDEBAR: LIVE PREVIEW + REQUIRED CHECKLIST + SAVE    -->
      <!-- ================================================================= -->
      <aside class="lg:sticky lg:top-20 space-y-4">
        <!-- 1. Live Entity Preview Card -->
        <div class="ui-card overflow-hidden">
          <div class="bg-gradient-to-br from-blue-700 via-indigo-700 to-sky-700 p-4 text-white">
            <div class="text-[10px] uppercase tracking-wider text-cyan-200 font-extrabold">{{ t('livePreviewTitle') }}</div>
            <div class="mt-3 flex items-center gap-3">
              <div class="w-11 h-11 rounded-2xl bg-white/20 border border-white/30 overflow-hidden flex items-center justify-center font-extrabold text-sm text-white shrink-0">
                <img v-if="previewImageUrl" :src="previewImageUrl" class="w-full h-full object-cover" alt="Preview" />
                <span v-else>{{ previewInitials }}</span>
              </div>
              <div class="min-w-0 flex-1">
                <div class="font-extrabold text-sm text-white truncate">{{ previewTitle || '—' }}</div>
                <div class="text-[11px] text-blue-100 truncate mt-0.5">{{ previewSubtitle || '...' }}</div>
              </div>
            </div>
            <div class="mt-3 flex items-center gap-1.5 flex-wrap">
              <span class="px-2 py-0.5 rounded-md bg-white/15 border border-white/25 text-cyan-100 font-mono font-bold text-[10px]">
                {{ previewBadge }}
              </span>
              <span class="px-2 py-0.5 rounded-md bg-emerald-400/25 border border-emerald-300/40 text-emerald-100 font-bold text-[10px]">
                ● {{ previewStatus }}
              </span>
            </div>
          </div>
          <div class="px-4 py-2.5 bg-slate-50 text-[11px] text-slate-500">
            {{ t('livePreviewHint') }}
          </div>
        </div>

        <!-- 2. Required Fields Completion Checklist -->
        <div class="ui-card p-4 space-y-3">
          <div class="flex items-center justify-between">
            <span class="font-bold text-slate-800">{{ t('reqChecklistTitle') }}</span>
            <span :class="['font-mono font-bold text-[11px]', allRequiredFilled ? 'text-emerald-600' : 'text-blue-600']">
              {{ filledRequiredCount }}/{{ requiredChecklist.length }}
            </span>
          </div>

          <div class="w-full h-2 rounded-full bg-slate-100 overflow-hidden">
            <div
              :class="['h-full transition-all duration-300 rounded-full', allRequiredFilled ? 'bg-emerald-500' : 'bg-blue-600']"
              :style="{ width: `${requiredProgressPct}%` }"
            />
          </div>

          <div class="text-[11px] text-slate-500">
            {{ t('reqChecklistProgress', { filled: filledRequiredCount, total: requiredChecklist.length }) }}
          </div>

          <div class="space-y-1.5 pt-1 border-t border-slate-100">
            <div
              v-for="item in requiredChecklist"
              :key="item.key"
              class="flex items-center justify-between gap-2 text-[11px]"
            >
              <span :class="item.ok ? 'text-slate-700 font-medium' : 'text-rose-600 font-semibold'">
                {{ item.label }} *
              </span>
              <CheckCircle2 v-if="item.ok" class="w-4 h-4 text-emerald-500 shrink-0" />
              <span v-else class="w-3.5 h-3.5 rounded-full border-2 border-rose-300 inline-block shrink-0"></span>
            </div>
          </div>
        </div>

        <!-- 3. Primary Submit & Cancel Card -->
        <div class="ui-card p-4 space-y-2.5">
          <button type="submit" :disabled="saving" class="ui-btn-primary w-full">
            <Loader2 v-if="saving" class="w-4 h-4 animate-spin" />
            <Save v-else class="w-4 h-4" />
            <span>{{ saving ? t('savingBtn') : t('saveBtn') }}</span>
          </button>
          <NuxtLink :to="cancelUrl" :class="['ui-btn-secondary w-full', saving ? 'pointer-events-none opacity-60' : '']">
            <X class="w-4 h-4" />
            <span>{{ t('cancelBtn') }}</span>
          </NuxtLink>
        </div>
      </aside>
    </div>
  </form>
</template>

<script setup lang="ts">
import {
  ArrowLeft,
  AlertCircle,
  Check,
  CheckCircle2,
  Loader2,
  Save,
  X,
  User,
  Mail,
  Phone,
  Lock,
  Hash,
  ShieldCheck,
  Car,
  UserCheck,
  Users,
  Building2,
  MapPin,
  Settings2,
  Award,
  CreditCard,
  Smartphone
} from 'lucide-vue-next'
import type { MasterResourceSlug } from '~/components/MasterModuleBar.vue'
import type { FormattedAsyncOption } from '~/components/AsyncSelect.vue'

const props = defineProps<{
  resource: MasterResourceSlug
  mode: 'create' | 'edit'
  recordId?: string
  initialData?: any
  cancelUrl: string
}>()

const emit = defineEmits<{
  (e: 'saved', id?: string): void
}>()

const { apiFetch, locale, resolveMediaUrl, t, te } = useAppState()
const trMedia = (vi: string, en: string, ja: string) =>
  locale.value === 'ja' ? ja : locale.value === 'en' ? en : vi
const toast = useToast()
const saving = ref(false)
const submittedOnce = ref(false)
const errorMsg = ref('')

const moduleIcon = computed(() => {
  switch (props.resource) {
    case 'accounts':
      return ShieldCheck
    case 'vehicles':
      return Car
    case 'drivers':
      return UserCheck
    case 'customers':
      return Users
    case 'companies':
      return Building2
    default:
      return MapPin
  }
})

const roleOptions = computed(() => [
  { value: 'SUPER_ADMIN', label: t('roleSuperAdmin'), dotColor: '#DC2626' },
  { value: 'DISPATCHER', label: t('roleDispatcher'), dotColor: '#2563EB' },
  { value: 'COMPANY_ADMIN', label: t('roleCompanyAdmin'), dotColor: '#7C3AED' }
])

const langOptions = [
  { value: 'vi', label: '🇻🇳 Tiếng Việt (vi)' },
  { value: 'en', label: '🇺🇸 English (en)' },
  { value: 'ja', label: '🇯🇵 日本語 (ja)' }
]

const vehicleCatOptions = computed(() => [
  { value: 'FIXED', label: t('catFixed'), dotColor: '#2563EB' },
  { value: 'POOL', label: t('catPool'), dotColor: '#7C3AED' },
  { value: 'BACKUP', label: t('catBackup'), dotColor: '#D97706' },
  { value: 'OUTSOURCED', label: t('catOutsourced'), dotColor: '#64748B' }
])

const branchOptions = computed(() => [
  { value: 'HANOI', label: t('branchHanoi'), dotColor: '#2563EB' },
  { value: 'HAIPHONG', label: t('branchHaiphong'), dotColor: '#0891B2' }
])

const vehicleStatusOptions = computed(() => [
  { value: 'AVAILABLE', label: t('vehStatusAvailable'), dotColor: '#059669' },
  { value: 'ON_TRIP', label: t('vehStatusOnTrip'), dotColor: '#2563EB' },
  { value: 'PARKED_WATCH', label: t('vehStatusParked'), dotColor: '#D97706' },
  { value: 'MAINTENANCE', label: t('vehStatusMaint'), dotColor: '#DC2626' }
])

const licenseOptions = computed(() => [
  { value: 'B2', label: t('licB2') },
  { value: 'D', label: t('licD') },
  { value: 'E', label: t('licE') }
])

const driverTypeOptions = computed(() => [
  { value: 'FULL_TIME', label: t('drvFullTime') },
  { value: 'SPARE_DRIVER', label: t('drvSpare') }
])

const shiftStatusOptions = [
  { value: 'ON_DUTY', label: 'ON_DUTY', dotColor: '#059669' },
  { value: 'ON_TRIP', label: 'ON_TRIP', dotColor: '#2563EB' },
  { value: 'OFF_DUTY', label: 'OFF_DUTY', dotColor: '#64748B' },
  { value: 'ON_LEAVE', label: 'ON_LEAVE', dotColor: '#DC2626' }
]

const customerTierOptions = computed(() => [
  { value: 'EXECUTIVE_DEDICATED', label: t('tripCatExec') },
  { value: 'SHARED_POOL', label: t('tripCatShared') },
  { value: 'INTERNAL_STAFF', label: t('tripCatStaff') },
  { value: 'EXTERNAL_GUEST', label: t('tripCatGuest') }
])

const companyTypeOptions = computed(() => [
  { value: 'RENTAL_CLIENT', label: t('compTypeClient') },
  { value: 'INTERNAL', label: t('compTypeInternal') }
])

const locTypeOptions = [
  { value: 'OFFICE', label: 'OFFICE' },
  { value: 'FACTORY', label: 'FACTORY' },
  { value: 'AIRPORT', label: 'AIRPORT' },
  { value: 'HOTEL', label: 'HOTEL' },
  { value: 'RESIDENCE', label: 'RESIDENCE' }
]

const acc = reactive({
  full_name: '',
  email: '',
  phone: '',
  previous_phone: '',
  phone_note: '',
  avatar_url: '',
  attachments: [] as any[],
  role: 'DISPATCHER',
  company_id: '',
  company_name: '',
  preferred_lang: 'vi',
  is_active: true,
  password: ''
})

const veh = reactive({
  code: 'CAR-0090',
  plate_number: '',
  brand: 'Toyota',
  model: 'Camry 2.5Q',
  vehicle_category: 'FIXED',
  branch_code: 'HANOI',
  seat_capacity: 4,
  manufacture_year: 2025,
  fixed_driver_id: '',
  fixed_driver_name: '',
  company_id: '',
  company_name: '',
  status: 'AVAILABLE',
  current_odometer_km: 12000,
  color: 'Black',
  old_plate_number: '',
  equipments_csv: 'Wifi, ETC',
  image_url: '',
  attachments: [] as any[]
})

const drv = reactive({
  employee_code: 'DRV-0090',
  full_name: '',
  email: '',
  phone: '',
  previous_phone: '',
  phone_note: '',
  avatar_url: '',
  license_image_url: '',
  attachments: [] as any[],
  license_number: '',
  license_class: 'D',
  license_expiry: '2029-12-31',
  driver_type: 'FULL_TIME',
  branch_code: 'HANOI',
  shift_status: 'ON_DUTY',
  safety_score: 96,
  spoken_csv: 'vi, en',
  personal_constraint_note: '',
  restricted_client_note: '',
  is_active: true,
  password: ''
})

const cus = reactive({
  customer_code: 'CUS-0090',
  full_name: '',
  email: '',
  phone: '',
  previous_phone: '',
  phone_note: '',
  avatar_url: '',
  attachments: [] as any[],
  customer_tier: 'SHARED_POOL',
  company_id: '',
  company_name: '',
  dedicated_vehicle_id: '',
  dedicated_vehicle_plate: '',
  preferred_lang: 'vi',
  job_title: '',
  default_pickup_address: '',
  can_approve_ot: false,
  is_active: true,
  password: ''
})

const comp = reactive({
  code: '',
  name: '',
  company_type: 'RENTAL_CLIENT',
  tax_code: '',
  contact_person: '',
  contact_phone: '',
  default_lang: 'vi',
  monthly_km_quota: 2600,
  over_km_rate_vnd: 8500,
  ot_hourly_rate_vnd: 95000,
  address: '',
  logo_url: '',
  attachments: [] as any[]
})

const loc = reactive({
  name_vi: '',
  name_en: '',
  name_ja: '',
  address: '',
  location_type: 'FACTORY',
  lat: 21.0285,
  lng: 105.8542,
  geofence_radius_m: 150,
  company_id: '',
  company_name: '',
  image_url: '',
  attachments: [] as any[]
})

// Dynamic Required Checklist & Inline Validation
const requiredChecklist = computed(() => {
  if (props.resource === 'accounts') {
    return [
      { key: 'full_name', label: t('fieldFullName'), ok: Boolean(acc.full_name.trim()) },
      { key: 'email', label: t('fieldEmailLogin'), ok: Boolean(acc.email.trim()) }
    ]
  }
  if (props.resource === 'vehicles') {
    return [
      { key: 'code', label: t('fieldCode'), ok: Boolean(veh.code.trim()) },
      { key: 'plate_number', label: t('fieldPlateNumber'), ok: Boolean(veh.plate_number.trim()) },
      { key: 'brand', label: t('fieldBrand'), ok: Boolean(veh.brand.trim()) },
      { key: 'model', label: t('fieldModel'), ok: Boolean(veh.model.trim()) },
      { key: 'fixed_driver_id', label: t('colFixedDriver'), ok: Boolean(veh.fixed_driver_id) }
    ]
  }
  if (props.resource === 'drivers') {
    return [
      { key: 'employee_code', label: t('colEmpCode'), ok: Boolean(drv.employee_code.trim()) },
      { key: 'full_name', label: t('fieldFullName'), ok: Boolean(drv.full_name.trim()) },
      { key: 'email', label: t('fieldEmailLogin'), ok: Boolean(drv.email.trim()) },
      { key: 'phone', label: t('fieldPhone'), ok: Boolean(drv.phone.trim()) },
      { key: 'license_number', label: t('fieldLicenseNo'), ok: Boolean(drv.license_number.trim()) }
    ]
  }
  if (props.resource === 'customers') {
    return [
      { key: 'customer_code', label: t('colCusCode'), ok: Boolean(cus.customer_code.trim()) },
      { key: 'full_name', label: t('fieldFullName'), ok: Boolean(cus.full_name.trim()) },
      { key: 'email', label: t('fieldEmailLogin'), ok: Boolean(cus.email.trim()) }
    ]
  }
  if (props.resource === 'companies') {
    return [
      { key: 'code', label: t('fieldCode'), ok: Boolean(comp.code.trim()) },
      { key: 'name', label: t('compNamePh'), ok: Boolean(comp.name.trim()) }
    ]
  }
  return [
    { key: 'name_vi', label: t('fieldLocNameVi'), ok: Boolean(loc.name_vi.trim()) },
    { key: 'address', label: t('fieldAddress'), ok: Boolean(loc.address.trim()) }
  ]
})

const filledRequiredCount = computed(() => requiredChecklist.value.filter(x => x.ok).length)
const allRequiredFilled = computed(() => filledRequiredCount.value === requiredChecklist.value.length)
const requiredProgressPct = computed(() =>
  requiredChecklist.value.length ? Math.round((filledRequiredCount.value / requiredChecklist.value.length) * 100) : 100
)

const { reqText, reqSelect, emailRule, phoneRule, minLenRule, numberRangeRule, minNumberRule } = useFieldValidators()

const fv = useFormValidation(() => {
  if (props.resource === 'accounts') {
    return {
      full_name: reqText(acc.full_name, t('fieldFullName')),
      email: emailRule(acc.email, t('fieldEmailLogin'), true),
      phone: phoneRule(acc.phone, t('fieldPhone'), false),
      previous_phone: phoneRule(acc.previous_phone, t('fieldPhone'), false),
      preferred_lang: reqSelect(acc.preferred_lang, t('colLang')),
      role: reqSelect(acc.role, t('fieldRole')),
      password: minLenRule(acc.password, t('password'), 6, false)
    }
  }
  if (props.resource === 'vehicles') {
    return {
      code: reqText(veh.code, t('fieldCode')),
      plate_number: reqText(veh.plate_number, t('fieldPlateNumber')),
      brand: reqText(veh.brand, t('fieldBrand')),
      model: reqText(veh.model, t('fieldModel')),
      vehicle_category: reqSelect(veh.vehicle_category, t('colCategory')),
      branch_code: reqSelect(veh.branch_code, t('fieldBranch')),
      fixed_driver_id: reqSelect(veh.fixed_driver_id, t('colFixedDriver')),
      status: reqSelect(veh.status, t('colStatus')),
      seat_capacity: numberRangeRule(veh.seat_capacity, t('fieldSeats'), 2, 60, true),
      manufacture_year: numberRangeRule(veh.manufacture_year, t('fieldManufYear'), 1995, 2035, false),
      current_odometer_km: minNumberRule(veh.current_odometer_km, t('fieldOdometerKm'), 0, false)
    }
  }
  if (props.resource === 'drivers') {
    return {
      employee_code: reqText(drv.employee_code, t('colEmpCode')),
      full_name: reqText(drv.full_name, t('fieldFullName')),
      email: emailRule(drv.email, t('fieldEmailLogin'), true),
      phone: phoneRule(drv.phone, t('fieldPhone'), true),
      previous_phone: phoneRule(drv.previous_phone, t('fieldPhone'), false),
      license_number: minLenRule(drv.license_number, t('fieldLicenseNo'), 6, true),
      license_class: reqSelect(drv.license_class, t('fieldLicenseClass')),
      license_expiry: reqText(drv.license_expiry, t('fieldLicenseExp')),
      driver_type: reqSelect(drv.driver_type, t('colDriverType')),
      branch_code: reqSelect(drv.branch_code, t('fieldBranch')),
      shift_status: reqSelect(drv.shift_status, t('colShiftStatus')),
      safety_score: numberRangeRule(drv.safety_score, t('fieldSafetyScore'), 0, 100, false),
      password: minLenRule(drv.password, t('password'), 6, false)
    }
  }
  if (props.resource === 'customers') {
    return {
      customer_code: reqText(cus.customer_code, t('colCusCode')),
      full_name: reqText(cus.full_name, t('fieldFullName')),
      email: emailRule(cus.email, t('fieldEmailLogin'), true),
      phone: phoneRule(cus.phone, t('fieldPhone'), false),
      previous_phone: phoneRule(cus.previous_phone, t('fieldPhone'), false),
      customer_tier: reqSelect(cus.customer_tier, t('colUsageTier')),
      preferred_lang: reqSelect(cus.preferred_lang, t('colLang')),
      password: minLenRule(cus.password, t('password'), 6, false)
    }
  }
  if (props.resource === 'companies') {
    return {
      code: reqText(comp.code, t('fieldCode')),
      name: reqText(comp.name, t('compNamePh')),
      company_type: reqSelect(comp.company_type, t('colCategory')),
      default_lang: reqSelect(comp.default_lang, t('colLang')),
      contact_phone: phoneRule(comp.contact_phone, t('fieldPhone'), false),
      monthly_km_quota: minNumberRule(comp.monthly_km_quota, t('fieldMonthlyQuota'), 0, true),
      over_km_rate_vnd: minNumberRule(comp.over_km_rate_vnd, t('fieldOverKmRate'), 0, true),
      ot_hourly_rate_vnd: minNumberRule(comp.ot_hourly_rate_vnd, t('fieldOtHourlyRate'), 0, true)
    }
  }
  return {
    name_vi: reqText(loc.name_vi, t('fieldLocNameVi')),
    address: reqText(loc.address, t('fieldAddress')),
    location_type: reqSelect(loc.location_type, t('fieldLocType')),
    lat: numberRangeRule(loc.lat, t('fieldLatitude'), -90, 90, true),
    lng: numberRangeRule(loc.lng, t('fieldLongitude'), -180, 180, true),
    geofence_radius_m: numberRangeRule(loc.geofence_radius_m, t('fieldGeofenceRadius'), 10, 10000, true)
  }
})

const fieldError = (key: string): string => fv.errorOf(key)

// Live Preview Computed Properties
const previewTitle = computed(() => {
  switch (props.resource) {
    case 'accounts':
      return acc.full_name
    case 'vehicles':
      return veh.plate_number
    case 'drivers':
      return drv.full_name
    case 'customers':
      return cus.full_name
    case 'companies':
      return comp.name
    default:
      return loc.name_vi
  }
})

const previewSubtitle = computed(() => {
  switch (props.resource) {
    case 'accounts':
      return acc.email
    case 'vehicles':
      return `${veh.brand} ${veh.model} (${veh.seat_capacity} ${t('seatsUnit')})`
    case 'drivers':
      return `${drv.phone || drv.email}`
    case 'customers':
      return cus.email
    case 'companies':
      return comp.address || `${comp.monthly_km_quota} km/mo`
    default:
      return loc.address
  }
})

const previewBadge = computed(() => {
  switch (props.resource) {
    case 'accounts':
      return te(acc.role)
    case 'vehicles':
      return `${te(veh.branch_code)} • ${te(veh.vehicle_category)}`
    case 'drivers':
      return `${drv.employee_code} • ${drv.license_class}`
    case 'customers':
      return te(cus.customer_tier)
    case 'companies':
      return comp.code || te(comp.company_type)
    default:
      return te(loc.location_type)
  }
})

const previewStatus = computed(() => {
  if (props.resource === 'accounts') return acc.is_active ? t('statusActive') : t('statusLocked')
  if (props.resource === 'vehicles') return te(veh.status)
  if (props.resource === 'drivers') return drv.is_active ? `${te(drv.shift_status)} • App ON` : 'App Locked'
  if (props.resource === 'customers') return cus.is_active ? `${t('statusActive')} • App ON` : 'App Locked'
  return t('statusActive')
})

const previewInitials = computed(() => {
  const s = (previewTitle.value || 'DZ').trim()
  return s.slice(0, 2).toUpperCase()
})

const previewImageUrl = computed(() => {
  const raw =
    props.resource === 'accounts'
      ? acc.avatar_url
      : props.resource === 'vehicles'
      ? veh.image_url
      : props.resource === 'drivers'
      ? drv.avatar_url
      : props.resource === 'customers'
      ? cus.avatar_url
      : props.resource === 'companies'
      ? comp.logo_url
      : loc.image_url
  return resolveMediaUrl(raw)
})

const headerSubtitle = computed(() => {
  switch (props.resource) {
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
      return t('tabMasterCompanies')
  }
})

const fmtCompany = (c: any): FormattedAsyncOption => ({
  badge: c.company_type,
  label: c.name,
  sub: c.address || c.code
})

const fmtDriver = (d: any): FormattedAsyncOption => ({
  badge: `${t('licensePrefix')} ${d.license_class}`,
  label: `${d.full_name} (${d.employee_code})`,
  sub: `${d.branch_code} • ${d.phone || d.email}`
})

const fmtVehicle = (v: any): FormattedAsyncOption => ({
  badge: v.vehicle_category,
  label: `${v.plate_number} (${v.seat_capacity} ${t('seatsUnit')})`,
  sub: `${v.brand} ${v.model}`
})

watch(
  () => props.initialData,
  (d) => {
    if (!d) return
    if (props.resource === 'accounts') {
      Object.assign(acc, {
        full_name: d.full_name || '',
        email: d.email || '',
        phone: d.phone || '',
        previous_phone: d.previous_phone || '',
        phone_note: d.phone_note || '',
        avatar_url: d.avatar_url || '',
        attachments: Array.isArray(d.attachments) ? d.attachments : [],
        role: d.role || 'DISPATCHER',
        company_id: d.company_id || '',
        company_name: d.company_name || '',
        preferred_lang: d.preferred_lang || 'vi',
        is_active: d.is_active !== false,
        password: ''
      })
    } else if (props.resource === 'vehicles') {
      Object.assign(veh, {
        code: d.code || '',
        plate_number: d.plate_number || '',
        brand: d.brand || '',
        model: d.model || '',
        vehicle_category: d.vehicle_category || 'FIXED',
        branch_code: d.branch_code || 'HANOI',
        seat_capacity: d.seat_capacity || 4,
        manufacture_year: d.manufacture_year || 2024,
        fixed_driver_id: d.fixed_driver_id || '',
        fixed_driver_name: d.fixed_driver_name || '',
        company_id: d.company_id || '',
        company_name: d.company_name || '',
        status: d.status || 'AVAILABLE',
        current_odometer_km: d.current_odometer_km || 0,
        color: d.color || 'Black',
        old_plate_number: d.old_plate_number || '',
        equipments_csv: Array.isArray(d.equipments) ? d.equipments.join(', ') : '',
        image_url: d.image_url || '',
        attachments: Array.isArray(d.attachments) ? d.attachments : []
      })
    } else if (props.resource === 'drivers') {
      Object.assign(drv, {
        employee_code: d.employee_code || '',
        full_name: d.full_name || '',
        email: d.email || '',
        phone: d.phone || '',
        previous_phone: d.previous_phone || '',
        phone_note: d.phone_note || '',
        avatar_url: d.avatar_url || '',
        license_image_url: d.license_image_url || '',
        attachments: Array.isArray(d.attachments) ? d.attachments : [],
        license_number: d.license_number || '',
        license_class: d.license_class || 'B2',
        license_expiry: d.license_expiry || '2029-12-31',
        driver_type: d.driver_type || 'FULL_TIME',
        branch_code: d.branch_code || 'HANOI',
        shift_status: d.shift_status || 'ON_DUTY',
        safety_score: d.safety_score ?? 95,
        spoken_csv: Array.isArray(d.spoken_languages) ? d.spoken_languages.join(', ') : 'vi',
        personal_constraint_note: d.personal_constraint_note || '',
        restricted_client_note: d.restricted_client_note || '',
        is_active: d.is_active !== false,
        password: ''
      })
    } else if (props.resource === 'customers') {
      Object.assign(cus, {
        customer_code: d.customer_code || '',
        full_name: d.full_name || '',
        email: d.email || '',
        phone: d.phone || '',
        previous_phone: d.previous_phone || '',
        phone_note: d.phone_note || '',
        avatar_url: d.avatar_url || '',
        attachments: Array.isArray(d.attachments) ? d.attachments : [],
        customer_tier: d.customer_tier || 'SHARED_POOL',
        company_id: d.company_id || '',
        company_name: d.company_name || '',
        dedicated_vehicle_id: d.dedicated_vehicle_id || '',
        dedicated_vehicle_plate: d.dedicated_vehicle_plate || '',
        preferred_lang: d.preferred_lang || 'vi',
        job_title: d.job_title || '',
        default_pickup_address: d.default_pickup_address || '',
        can_approve_ot: Boolean(d.can_approve_ot),
        is_active: d.is_active !== false,
        password: ''
      })
    } else if (props.resource === 'companies') {
      Object.assign(comp, {
        code: d.code || '',
        name: d.name || '',
        company_type: d.company_type || 'RENTAL_CLIENT',
        tax_code: d.tax_code || '',
        contact_person: d.contact_person || '',
        contact_phone: d.contact_phone || '',
        default_lang: d.default_lang || 'vi',
        monthly_km_quota: d.monthly_km_quota ?? 2500,
        over_km_rate_vnd: d.over_km_rate_vnd ?? 8500,
        ot_hourly_rate_vnd: d.ot_hourly_rate_vnd ?? 95000,
        address: d.address || '',
        logo_url: d.logo_url || '',
        attachments: Array.isArray(d.attachments) ? d.attachments : []
      })
    } else if (props.resource === 'locations') {
      Object.assign(loc, {
        name_vi: d.name_vi || '',
        name_en: d.name_en || '',
        name_ja: d.name_ja || '',
        address: d.address || '',
        location_type: d.location_type || 'OFFICE',
        lat: d.lat ?? 21.0285,
        lng: d.lng ?? 105.8542,
        geofence_radius_m: d.geofence_radius_m ?? 150,
        company_id: d.company_id || '',
        company_name: d.company_name || '',
        image_url: d.image_url || '',
        attachments: Array.isArray(d.attachments) ? d.attachments : []
      })
    }
  },
  { immediate: true }
)

const apiEndpointBase = computed(() =>
  props.resource === 'accounts' ? '/masters/users' : `/masters/${props.resource}`
)

const handleSubmit = async () => {
  if (saving.value) return
  submittedOnce.value = true
  errorMsg.value = ''

  if (!fv.validateAll() || !allRequiredFilled.value) {
    const first = fv.firstError.value || t('reqMissingAlert')
    errorMsg.value = first
    toast.error(t('reqMissingAlert'), first)
    return
  }

  saving.value = true
  try {
    let body: any = {}
    if (props.resource === 'accounts') {
      body = {
        full_name: acc.full_name,
        email: acc.email,
        phone: acc.phone || null,
        previous_phone: acc.previous_phone || null,
        phone_note: acc.phone_note || null,
        avatar_url: acc.avatar_url || null,
        attachments: acc.attachments,
        role: acc.role,
        company_id: acc.company_id || null,
        preferred_lang: acc.preferred_lang,
        is_active: acc.is_active,
        password: acc.password.trim() || null
      }
    } else if (props.resource === 'vehicles') {
      body = {
        code: veh.code,
        plate_number: veh.plate_number,
        brand: veh.brand,
        model: veh.model,
        vehicle_category: veh.vehicle_category,
        branch_code: veh.branch_code,
        seat_capacity: veh.seat_capacity,
        manufacture_year: veh.manufacture_year,
        fixed_driver_id: veh.fixed_driver_id || null,
        company_id: veh.company_id || null,
        status: veh.status,
        current_odometer_km: veh.current_odometer_km,
        color: veh.color || 'Black',
        old_plate_number: veh.old_plate_number || null,
        image_url: veh.image_url || null,
        attachments: veh.attachments,
        equipments: veh.equipments_csv
          .split(',')
          .map(s => s.trim())
          .filter(Boolean)
      }
    } else if (props.resource === 'drivers') {
      body = {
        employee_code: drv.employee_code,
        full_name: drv.full_name,
        email: drv.email,
        phone: drv.phone,
        previous_phone: drv.previous_phone || null,
        phone_note: drv.phone_note || null,
        avatar_url: drv.avatar_url || null,
        license_image_url: drv.license_image_url || null,
        attachments: drv.attachments,
        license_number: drv.license_number,
        license_class: drv.license_class,
        license_expiry: drv.license_expiry,
        driver_type: drv.driver_type,
        branch_code: drv.branch_code,
        shift_status: drv.shift_status,
        safety_score: drv.safety_score,
        spoken_languages: drv.spoken_csv
          .split(',')
          .map(s => s.trim().toLowerCase())
          .filter(Boolean),
        personal_constraint_note: drv.personal_constraint_note || null,
        restricted_client_note: drv.restricted_client_note || null,
        is_active: drv.is_active,
        password: drv.password.trim() || null
      }
    } else if (props.resource === 'customers') {
      body = {
        customer_code: cus.customer_code,
        full_name: cus.full_name,
        email: cus.email,
        phone: cus.phone || null,
        previous_phone: cus.previous_phone || null,
        phone_note: cus.phone_note || null,
        avatar_url: cus.avatar_url || null,
        attachments: cus.attachments,
        customer_tier: cus.customer_tier,
        company_id: cus.company_id || null,
        dedicated_vehicle_id: cus.dedicated_vehicle_id || null,
        preferred_lang: cus.preferred_lang,
        job_title: cus.job_title || null,
        default_pickup_address: cus.default_pickup_address || null,
        can_approve_ot: cus.can_approve_ot,
        is_active: cus.is_active,
        password: cus.password.trim() || null
      }
    } else if (props.resource === 'companies') {
      body = {
        ...comp,
        tax_code: comp.tax_code || null,
        contact_person: comp.contact_person || null,
        contact_phone: comp.contact_phone || null,
        address: comp.address || null,
        logo_url: comp.logo_url || null,
        attachments: comp.attachments
      }
    } else {
      body = {
        name_vi: loc.name_vi,
        name_en: loc.name_en || loc.name_vi,
        name_ja: loc.name_ja || loc.name_vi,
        address: loc.address,
        location_type: loc.location_type,
        lat: loc.lat,
        lng: loc.lng,
        geofence_radius_m: loc.geofence_radius_m,
        company_id: loc.company_id || null,
        image_url: loc.image_url || null,
        attachments: loc.attachments
      }
    }

    if (props.mode === 'create') {
      const res = await apiFetch(apiEndpointBase.value, {
        method: 'POST',
        body: JSON.stringify(body)
      })
      toast.success(t('toastSavedSuccess'))
      const createdId = res.data?.id || res.data?.user_id
      emit('saved', createdId)
    } else {
      await apiFetch(`${apiEndpointBase.value}/${props.recordId}`, {
        method: 'PUT',
        body: JSON.stringify(body)
      })
      toast.success(t('toastSavedSuccess'))
      emit('saved', props.recordId)
    }
  } catch (e: any) {
    errorMsg.value = e.message
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    saving.value = false
  }
}
</script>
