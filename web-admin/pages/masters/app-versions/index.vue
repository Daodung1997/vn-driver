<template>
  <div class="space-y-4">
    <!-- Top Master Module Bar -->
    <MasterModuleBar resource="app-versions" mode="list" />

    <!-- =================================================================== -->
    <!-- 1-CLICK QUICK DOWNLOAD HUB (ANDROID & IOS • PRODUCTION & DEV)       -->
    <!-- =================================================================== -->
    <div class="rounded-2xl overflow-hidden border border-blue-200/80 bg-white shadow-xs">
      <div class="px-5 py-3.5 bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 text-white flex flex-wrap items-center justify-between gap-3">
        <div class="flex items-center gap-2.5">
          <div class="w-8 h-8 rounded-xl bg-white/15 border border-white/25 flex items-center justify-center">
            <Smartphone class="w-4 h-4 text-cyan-200" />
          </div>
          <div>
            <h1 class="text-sm font-extrabold tracking-tight">{{ L.heroTitle }}</h1>
            <p class="text-[11px] text-blue-100">{{ L.heroSub }}</p>
          </div>
        </div>

        <div class="flex flex-wrap items-center gap-2">
          <NuxtLink
            to="/install"
            target="_blank"
            class="px-3.5 py-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/30 text-white font-extrabold text-xs transition inline-flex items-center gap-1.5"
          >
            <span>🍎</span>
            <span>{{ locale === 'ja' ? 'iPhone / Android 配布ページ (/install)' : locale === 'en' ? 'iPhone / Android Install Portal (/install)' : 'Cổng cài iPhone / Android (/install)' }}</span>
          </NuxtLink>
          <button
            type="button"
            @click="openCreateModal()"
            class="px-3.5 py-2 rounded-xl bg-white hover:bg-cyan-50 text-blue-800 font-extrabold text-xs shadow-sm transition inline-flex items-center gap-1.5"
          >
            <Plus class="w-4 h-4" />
            <span>{{ L.btnAddVersion }}</span>
          </button>
        </div>
      </div>

      <!-- 4-Slot Matrix: (Driver Android, Driver iOS, Customer Android, Customer iOS) x (PRODUCTION + DEV) -->
      <div class="p-4 bg-slate-50/70 grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-3 text-xs">
        <div
          v-for="slot in quickMatrixSlots"
          :key="`${slot.app_target}_${slot.platform}`"
          class="bg-white rounded-xl border border-slate-200/90 p-3.5 shadow-2xs flex flex-col justify-between gap-3"
        >
          <div class="flex items-center justify-between gap-2">
            <div class="flex items-center gap-2 min-w-0">
              <span
                :class="[
                  'w-8 h-8 rounded-xl flex items-center justify-center font-extrabold text-sm shrink-0',
                  slot.platform === 'ANDROID'
                    ? 'bg-emerald-50 text-emerald-700 border border-emerald-200'
                    : 'bg-slate-900 text-white'
                ]"
              >
                {{ slot.platform === 'ANDROID' ? '🤖' : '🍎' }}
              </span>
              <div class="min-w-0">
                <div class="font-extrabold text-slate-900 truncate">{{ slot.title }}</div>
                <div class="text-[10.5px] text-slate-500 font-semibold">
                  {{ slot.platform === 'ANDROID' ? 'Android (.APK / Play)' : 'iOS (App Store / TestFlight)' }}
                </div>
              </div>
            </div>
          </div>

          <!-- Dual Environment Download Rows: PRODUCTION & DEV -->
          <div class="space-y-1.5">
            <!-- PRODUCTION Track -->
            <div class="p-2 rounded-lg bg-emerald-50/70 border border-emerald-200/80 flex items-center justify-between gap-2">
              <div class="min-w-0">
                <div class="flex items-center gap-1.5">
                  <span class="px-1.5 py-0.5 rounded bg-emerald-600 text-white text-[9.5px] font-extrabold tracking-wide">
                    PRODUCTION
                  </span>
                  <span v-if="slot.prod" class="font-mono font-extrabold text-emerald-950 text-[11px] truncate">
                    v{{ slot.prod.version_name }} (#{{ slot.prod.build_number }})
                  </span>
                  <span v-else class="text-[10.5px] text-slate-400 italic">{{ L.notReleased }}</span>
                </div>
              </div>
              <div v-if="slot.prod" class="flex items-center gap-1.5 shrink-0">
                <button
                  type="button"
                  :disabled="downloadingId === slot.prod.id"
                  @click="downloadVersion(slot.prod)"
                  class="min-w-[84px] h-7 px-2.5 rounded-lg bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white font-extrabold text-[10.5px] inline-flex items-center justify-center gap-1 transition shadow-2xs"
                  :title="slot.prod.download_url"
                >
                  <Loader2 v-if="downloadingId === slot.prod.id" class="w-3 h-3 animate-spin" />
                  <Download v-else class="w-3 h-3" />
                  <span>{{ L.btnDownloadShort }}</span>
                </button>
                <button
                  type="button"
                  @click="openQrModal(slot.prod)"
                  class="w-7 h-7 rounded-lg bg-white hover:bg-emerald-100 text-emerald-800 border border-emerald-200 inline-flex items-center justify-center transition"
                  :title="L.btnQrTooltip"
                >
                  <QrCode class="w-3.5 h-3.5" />
                </button>
              </div>
              <button
                v-else
                type="button"
                @click="openCreateModal({ app_target: slot.app_target, platform: slot.platform, env_status: 'PRODUCTION' })"
                class="min-w-[78px] h-7 px-2.5 rounded-lg bg-white hover:bg-emerald-100 border border-emerald-200 text-[10.5px] font-bold text-emerald-700 inline-flex items-center justify-center gap-1 transition"
              >
                <Plus class="w-3 h-3" />
                <span>{{ L.btnAddShort }}</span>
              </button>
            </div>

            <!-- DEV Track -->
            <div class="p-2 rounded-lg bg-amber-50/70 border border-amber-200/80 flex items-center justify-between gap-2">
              <div class="min-w-0">
                <div class="flex items-center gap-1.5">
                  <span class="px-1.5 py-0.5 rounded bg-amber-500 text-white text-[9.5px] font-extrabold tracking-wide">
                    DEV
                  </span>
                  <span v-if="slot.dev" class="font-mono font-extrabold text-amber-950 text-[11px] truncate">
                    v{{ slot.dev.version_name }} (#{{ slot.dev.build_number }})
                  </span>
                  <span v-else class="text-[10.5px] text-slate-400 italic">{{ L.notReleased }}</span>
                </div>
              </div>
              <div v-if="slot.dev" class="flex items-center gap-1.5 shrink-0">
                <button
                  type="button"
                  :disabled="downloadingId === slot.dev.id"
                  @click="downloadVersion(slot.dev)"
                  class="min-w-[84px] h-7 px-2.5 rounded-lg bg-amber-600 hover:bg-amber-700 disabled:opacity-60 text-white font-extrabold text-[10.5px] inline-flex items-center justify-center gap-1 transition shadow-2xs"
                  :title="slot.dev.download_url"
                >
                  <Loader2 v-if="downloadingId === slot.dev.id" class="w-3 h-3 animate-spin" />
                  <Download v-else class="w-3 h-3" />
                  <span>{{ L.btnDownloadShort }}</span>
                </button>
                <button
                  type="button"
                  @click="openQrModal(slot.dev)"
                  class="w-7 h-7 rounded-lg bg-white hover:bg-amber-100 text-amber-800 border border-amber-200 inline-flex items-center justify-center transition"
                  :title="L.btnQrTooltip"
                >
                  <QrCode class="w-3.5 h-3.5" />
                </button>
              </div>
              <button
                v-else
                type="button"
                @click="openCreateModal({ app_target: slot.app_target, platform: slot.platform, env_status: 'DEV' })"
                class="min-w-[78px] h-7 px-2.5 rounded-lg bg-white hover:bg-amber-100 border border-amber-200 text-[10.5px] font-bold text-amber-700 inline-flex items-center justify-center gap-1 transition"
              >
                <Plus class="w-3 h-3" />
                <span>{{ L.btnAddShort }}</span>
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- =================================================================== -->
    <!-- VERSION HISTORY & FILTERABLE MANAGEMENT TABLE                       -->
    <!-- =================================================================== -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
      <!-- Labeled Filter & Search Panel -->
      <div class="ui-filter-panel text-xs">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <div class="flex items-center gap-2">
            <span class="w-6 h-6 rounded-lg bg-blue-100/80 text-blue-700 inline-flex items-center justify-center">
              <SlidersHorizontal class="w-3.5 h-3.5" />
            </span>
            <span class="text-xs font-extrabold text-slate-800">{{ L.filterPanelTitle }}</span>
            <span
              v-if="activeFilterCount > 0"
              class="px-2 py-0.5 rounded-full bg-blue-800 text-white text-[10px] font-extrabold"
            >
              {{ activeFilterCount }}
            </span>
          </div>

          <button
            v-if="hasActiveFilters"
            type="button"
            @click="resetFilters"
            class="h-7 px-3 rounded-lg bg-white hover:bg-rose-50 border border-slate-200/90 hover:border-rose-200 text-[11px] font-bold text-slate-600 hover:text-rose-700 inline-flex items-center gap-1.5 shadow-2xs transition"
          >
            <RotateCcw class="w-3 h-3" />
            <span>{{ t('btnResetFilters') }}</span>
          </button>
        </div>

        <div class="flex flex-wrap items-end gap-3.5">
          <!-- 1. Keyword Search -->
          <div class="w-full sm:w-64 lg:w-72">
            <label class="ui-filter-label">
              <Search class="w-3 h-3 text-blue-800" />
              <span>{{ L.filterSearchLabel }}</span>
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
                @click="filters.q = ''; fetchVersions()"
                class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
              >
                ✕
              </button>
            </div>
          </div>

          <!-- 2. OS Platform: ALL | ANDROID | IOS -->
          <div>
            <label class="ui-filter-label">{{ L.fieldPlatform }}</label>
            <div class="h-9 inline-flex items-center bg-white px-1 rounded-xl border border-slate-200/95 shadow-2xs gap-1">
              <button
                v-for="pf in platformTabs"
                :key="pf.value"
                type="button"
                @click="filters.platform = pf.value; fetchVersions()"
                :class="[
                  'h-7 px-2.5 rounded-lg font-bold transition text-[11px] inline-flex items-center',
                  filters.platform === pf.value
                    ? 'bg-blue-800 text-white shadow-2xs'
                    : 'text-slate-600 hover:bg-slate-100'
                ]"
              >
                {{ pf.label }}
              </button>
            </div>
          </div>

          <!-- 3. Environment Status: ALL | PRODUCTION | DEV -->
          <div>
            <label class="ui-filter-label">{{ L.colEnvStatus }}</label>
            <div class="h-9 inline-flex items-center bg-white px-1 rounded-xl border border-slate-200/95 shadow-2xs gap-1">
              <button
                v-for="ef in envStatusTabs"
                :key="ef.value"
                type="button"
                @click="filters.env_status = ef.value; fetchVersions()"
                :class="[
                  'h-7 px-2.5 rounded-lg font-bold transition text-[11px] inline-flex items-center',
                  filters.env_status === ef.value
                    ? ef.activeClass
                    : 'text-slate-600 hover:bg-slate-100'
                ]"
              >
                {{ ef.label }}
              </button>
            </div>
          </div>

          <!-- 4. Target Application: ALL | DRIVER | CUSTOMER -->
          <div>
            <label class="ui-filter-label">{{ L.fieldAppTarget }}</label>
            <div class="h-9 inline-flex items-center bg-white px-1 rounded-xl border border-slate-200/95 shadow-2xs gap-1">
              <button
                v-for="af in appTargetTabs"
                :key="af.value"
                type="button"
                @click="filters.app_target = af.value; fetchVersions()"
                :class="[
                  'h-7 px-2.5 rounded-lg font-bold transition text-[11px] inline-flex items-center',
                  filters.app_target === af.value
                    ? 'bg-indigo-600 text-white shadow-2xs'
                    : 'text-slate-600 hover:bg-slate-100'
                ]"
              >
                {{ af.label }}
              </button>
            </div>
          </div>
        </div>
      </div>

      <!-- Data Table -->
      <div class="overflow-x-auto">
        <div v-if="loading" class="p-6 space-y-2.5">
          <div v-for="n in 5" :key="n" class="animate-pulse h-12 bg-slate-100 rounded-xl"></div>
        </div>

        <div v-else-if="rows.length === 0" class="p-12 text-center text-xs text-slate-400">
          {{ t('noMatchingData') }}
        </div>

        <table v-else class="w-full text-xs text-left">
          <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 font-semibold">
            <tr>
              <th class="p-3.5">{{ L.colAppPlatform }}</th>
              <th class="p-3.5">{{ L.colVersionBuild }}</th>
              <th class="p-3.5">{{ L.colEnvStatus }}</th>
              <th class="p-3.5">{{ L.colNotesSpecs }}</th>
              <th class="p-3.5">{{ L.colDownloadLink }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="row in rows" :key="row.id" class="hover:bg-slate-50/80 transition">
              <!-- 1. App & OS Platform -->
              <td class="p-3.5 whitespace-nowrap">
                <div class="flex items-center gap-2.5">
                  <span
                    :class="[
                      'w-8 h-8 rounded-xl flex items-center justify-center text-sm shrink-0',
                      row.platform === 'ANDROID'
                        ? 'bg-emerald-50 text-emerald-700 border border-emerald-200'
                        : 'bg-slate-900 text-white'
                    ]"
                  >
                    {{ row.platform === 'ANDROID' ? '🤖' : '🍎' }}
                  </span>
                  <div>
                    <div class="font-extrabold text-slate-900">
                      {{ row.app_target === 'DRIVER' ? 'VnDriveZ Driver' : 'VnDriveZ Customer' }}
                    </div>
                    <div class="flex items-center gap-1.5 mt-0.5">
                      <span
                        :class="[
                          'px-1.5 py-0.5 rounded text-[10px] font-extrabold',
                          row.platform === 'ANDROID'
                            ? 'bg-emerald-100 text-emerald-800'
                            : 'bg-slate-200 text-slate-900'
                        ]"
                      >
                        {{ row.platform }}
                      </span>
                      <span
                        :class="[
                          'px-1.5 py-0.5 rounded text-[10px] font-bold',
                          row.app_target === 'DRIVER'
                            ? 'bg-teal-50 text-teal-800'
                            : 'bg-blue-50 text-blue-800'
                        ]"
                      >
                        {{ row.app_target === 'DRIVER' ? L.driverLabel : L.customerLabel }}
                      </span>
                    </div>
                  </div>
                </div>
              </td>

              <!-- 2. Version & Build Number -->
              <td class="p-3.5 whitespace-nowrap">
                <div class="flex items-center gap-1.5 flex-wrap">
                  <span class="font-mono font-extrabold text-sm text-slate-900">v{{ row.version_name }}</span>
                  <span class="px-1.5 py-0.5 rounded bg-slate-100 text-slate-700 font-mono font-bold text-[10.5px]">
                    Build #{{ row.build_number }}
                  </span>
                </div>
                <div class="flex items-center gap-1.5 mt-1 flex-wrap">
                  <span
                    v-if="row.is_latest"
                    class="px-2 py-0.5 rounded-full bg-blue-100 text-blue-800 text-[10px] font-extrabold"
                  >
                    ⭐ {{ L.badgeLatest }}
                  </span>
                  <span
                    v-if="row.is_force_update"
                    class="px-2 py-0.5 rounded-full bg-rose-100 text-rose-800 text-[10px] font-extrabold"
                  >
                    ⚡ {{ L.badgeForce }}
                  </span>
                </div>
              </td>

              <!-- 3. Environment Status (DEV / PRODUCTION) + 1-Click Switch -->
              <td class="p-3.5 whitespace-nowrap">
                <div class="flex flex-col items-start gap-1.5">
                  <span
                    :class="[
                      'inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[10.5px] font-extrabold tracking-wide',
                      row.env_status === 'PRODUCTION'
                        ? 'bg-emerald-100 text-emerald-900 border border-emerald-300'
                        : 'bg-amber-100 text-amber-900 border border-amber-300'
                    ]"
                  >
                    <span>{{ row.env_status === 'PRODUCTION' ? '🚀 PRODUCTION' : '🧪 DEV' }}</span>
                  </span>
                  <button
                    type="button"
                    :disabled="switchingEnvId === row.id"
                    @click="quickSwitchEnv(row)"
                    class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 disabled:opacity-60 text-[10.5px] font-bold text-blue-700 border border-blue-200/80 inline-flex items-center gap-1 transition"
                  >
                    <Loader2 v-if="switchingEnvId === row.id" class="w-3 h-3 animate-spin" />
                    <ArrowLeftRight v-else class="w-3 h-3" />
                    <span>{{ row.env_status === 'DEV' ? L.btnPromoteProd : L.btnMoveToDev }}</span>
                  </button>
                </div>
              </td>

              <!-- 4. Release Notes & Technical Metadata -->
              <td class="p-3.5 max-w-xs">
                <div class="text-slate-800 font-medium line-clamp-2">
                  {{ localizedNotes(row) || '—' }}
                </div>
                <div class="text-[10.5px] text-slate-500 mt-1 flex flex-wrap items-center gap-x-2.5 gap-y-0.5 font-mono">
                  <span v-if="row.file_size_mb">📦 {{ Number(row.file_size_mb).toFixed(1) }} MB</span>
                  <span v-if="row.min_os_version">⚙️ {{ row.min_os_version }}</span>
                  <span>⬇️ {{ row.download_count || 0 }}</span>
                  <span>🕒 {{ fmtDate(row.released_at) }}</span>
                </div>
              </td>

              <!-- 5. Instant Download / Copy Link / QR Code / iOS Profile -->
              <td class="p-3.5 whitespace-nowrap">
                <div class="flex items-center gap-1.5 flex-wrap">
                  <button
                    type="button"
                    :disabled="downloadingId === row.id"
                    @click="downloadVersion(row)"
                    class="min-w-[112px] h-8 px-3 rounded-lg bg-blue-800 hover:bg-blue-900 disabled:opacity-60 text-white font-extrabold text-[11px] inline-flex items-center justify-center gap-1.5 shadow-2xs transition"
                    :title="resolvedLink(row.download_url)"
                  >
                    <Loader2 v-if="downloadingId === row.id" class="w-3.5 h-3.5 animate-spin" />
                    <Download v-else class="w-3.5 h-3.5" />
                    <span>{{ L.btnDownloadNow }}</span>
                  </button>
                  <a
                    v-if="row.platform === 'IOS'"
                    :href="iosProfileUrl(row)"
                    class="min-w-[104px] h-8 px-3 rounded-lg bg-slate-900 hover:bg-slate-800 text-white font-extrabold text-[11px] inline-flex items-center justify-center gap-1.5 shadow-2xs transition"
                    :title="locale === 'en' ? 'Download iOS .mobileconfig Profile for iPhone Home Screen' : 'Tải Hồ sơ cài đặt trực tiếp lên iPhone (.mobileconfig)'"
                  >
                    <Smartphone class="w-3.5 h-3.5" />
                    <span>iOS Profile</span>
                  </a>
                  <button
                    type="button"
                    @click="copyDownloadLink(row)"
                    class="min-w-[82px] h-8 px-2.5 rounded-lg bg-slate-100 hover:bg-slate-200 border border-slate-200/80 text-slate-700 font-bold text-[11px] inline-flex items-center justify-center gap-1.5 transition"
                    :title="resolvedLink(row.download_url)"
                  >
                    <Copy class="w-3.5 h-3.5" />
                    <span>Link</span>
                  </button>
                  <button
                    type="button"
                    @click="openQrModal(row)"
                    class="w-8 h-8 rounded-lg bg-indigo-50 hover:bg-indigo-100 text-indigo-700 border border-indigo-200/80 inline-flex items-center justify-center transition"
                    :title="L.btnQrTooltip"
                  >
                    <QrCode class="w-4 h-4" />
                  </button>
                </div>
                <div class="text-[10px] font-mono text-slate-400 truncate max-w-[260px] mt-1">
                  {{ resolvedLink(row.download_url) }}
                </div>
              </td>

              <!-- 6. Edit / Delete Actions -->
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <button
                    type="button"
                    @click="openEditModal(row)"
                    class="ui-btn-table-edit"
                  >
                    <Pencil class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnEditRecord') }}</span>
                  </button>
                  <button
                    type="button"
                    @click="deleteTarget = row"
                    class="ui-btn-table-delete"
                  >
                    <Trash2 class="w-3.5 h-3.5 shrink-0" />
                    <span>{{ t('btnDeleteRecord') }}</span>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Footer -->
      <div class="px-5 py-3 bg-slate-50 border-t border-slate-200 flex items-center justify-between text-xs text-slate-600">
        <span>{{ t('showingRecords', { shown: rows.length, total: meta.total }) }}</span>
        <span class="text-emerald-700 font-semibold">{{ L.footerReady }}</span>
      </div>
    </div>

    <!-- =================================================================== -->
    <!-- CREATE / EDIT APP VERSION MODAL (WITH DIRECT S3 APK/IPA UPLOAD!)     -->
    <!-- =================================================================== -->
    <UiModal
      v-model="showFormModal"
      :title="editingId ? L.modalEditTitle : L.modalCreateTitle"
      :subtitle="L.modalSub"
      max-width="3xl"
    >
      <form @submit.prevent="saveVersion" novalidate class="space-y-5 text-[13px]">
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <!-- App Target -->
          <UiField :label="L.fieldAppTarget" required :error="verFv.errorOf('app_target')">
            <select
              v-model="form.app_target"
              @change="verFv.touch('app_target')"
              @focusout="verFv.touch('app_target')"
              :class="['ui-input h-11 text-[13px] font-bold', verFv.hasError('app_target') ? 'ui-input-error' : '']"
            >
              <option value="DRIVER">👨‍✈️ VnDriveZ Driver ({{ L.driverLabel }})</option>
              <option value="CUSTOMER">👤 VnDriveZ Customer ({{ L.customerLabel }})</option>
            </select>
          </UiField>

          <!-- OS Platform -->
          <UiField :label="L.fieldPlatform" required :error="verFv.errorOf('platform')">
            <select
              v-model="form.platform"
              @change="verFv.touch('platform')"
              @focusout="verFv.touch('platform')"
              :class="['ui-input h-11 text-[13px] font-bold', verFv.hasError('platform') ? 'ui-input-error' : '']"
            >
              <option value="ANDROID">🤖 Android (.APK / Google Play)</option>
              <option value="IOS">🍎 iOS (.IPA / TestFlight / App Store)</option>
            </select>
          </UiField>

          <!-- Environment Status: DEV vs PRODUCTION -->
          <UiField :label="L.fieldEnvStatus" required :error="verFv.errorOf('env_status')">
            <select
              v-model="form.env_status"
              @change="verFv.touch('env_status')"
              @focusout="verFv.touch('env_status')"
              :class="['ui-input h-11 text-[13px] font-bold', verFv.hasError('env_status') ? 'ui-input-error' : '']"
            >
              <option value="DEV">🧪 DEV (Testing / Internal)</option>
              <option value="PRODUCTION">🚀 PRODUCTION (Official Live)</option>
            </select>
          </UiField>
        </div>

        <div class="grid grid-cols-2 sm:grid-cols-4 gap-4">
          <UiField :label="L.fieldVersionName" required :error="verFv.errorOf('version_name')">
            <input
              v-model="form.version_name"
              type="text"
              @focusout="verFv.touch('version_name')"
              @keydown.enter="verFv.onEnter('version_name', $event, saveVersion)"
              placeholder="1.3.0"
              :class="['ui-input h-11 font-mono font-bold text-[13px]', verFv.hasError('version_name') ? 'ui-input-error' : '']"
            />
          </UiField>

          <UiField :label="L.fieldBuildNumber" required :error="verFv.errorOf('build_number')">
            <input
              v-model.number="form.build_number"
              type="number"
              min="1"
              @focusout="verFv.touch('build_number')"
              @change="verFv.touch('build_number')"
              @keydown.enter="verFv.onEnter('build_number', $event, saveVersion)"
              :class="['ui-input h-11 font-mono font-bold text-[13px]', verFv.hasError('build_number') ? 'ui-input-error' : '']"
            />
          </UiField>

          <UiField :label="L.fieldFileSizeMb" :error="verFv.errorOf('file_size_mb')">
            <input
              v-model.number="form.file_size_mb"
              type="number"
              step="0.1"
              min="0"
              @focusout="verFv.touch('file_size_mb')"
              @change="verFv.touch('file_size_mb')"
              @keydown.enter="verFv.onEnter('file_size_mb', $event, saveVersion)"
              placeholder="54.4"
              :class="['ui-input h-11 font-mono text-[13px]', verFv.hasError('file_size_mb') ? 'ui-input-error' : '']"
            />
          </UiField>

          <UiField :label="L.fieldMinOs">
            <input
              v-model="form.min_os_version"
              type="text"
              :placeholder="form.platform === 'ANDROID' ? 'Android 8.0+' : 'iOS 15.0+'"
              class="ui-input h-11 text-[13px]"
            />
          </UiField>
        </div>

        <!-- Download Link + Direct Upload APK/IPA to Neon Object Storage S3 -->
        <div class="p-4 rounded-2xl bg-blue-50/60 border border-blue-200/80 space-y-2.5">
          <div class="flex flex-wrap items-center justify-between gap-2">
            <label class="text-[13px] font-extrabold text-blue-950">
              🔗 {{ L.fieldDownloadUrl }} *
            </label>
            <label
              :class="[
                'min-w-[180px] px-3.5 py-2 rounded-xl bg-blue-800 hover:bg-blue-900 text-white font-bold text-xs cursor-pointer inline-flex items-center justify-center gap-1.5 shadow-2xs transition',
                uploadingBinary ? 'opacity-60 pointer-events-none' : ''
              ]"
            >
              <Loader2 v-if="uploadingBinary" class="w-4 h-4 animate-spin" />
              <Upload v-else class="w-4 h-4" />
              <span>{{ uploadingBinary ? L.uploadingBin : L.btnUploadBinary }}</span>
              <input
                type="file"
                class="hidden"
                accept=".apk,.ipa,.aab,.zip,application/octet-stream,application/vnd.android.package-archive"
                :disabled="uploadingBinary"
                @change="onPickAppBinary"
              />
            </label>
          </div>

          <input
            v-model="form.download_url"
            type="text"
            @focusout="verFv.touch('download_url')"
            @keydown.enter="verFv.onEnter('download_url', $event, saveVersion)"
            :placeholder="
              form.platform === 'ANDROID'
                ? 'https://.../vndrivez-driver.apk hoặc link Google Play'
                : 'https://testflight.apple.com/join/... hoặc link App Store / IPA'
            "
            :class="['ui-input h-11 font-mono text-[13px] bg-white', verFv.hasError('download_url') ? 'ui-input-error' : '']"
          />
          <p v-if="verFv.errorOf('download_url')" class="text-[11px] font-semibold text-rose-600 flex items-center gap-1">
            <span>⚠</span>
            <span>{{ verFv.errorOf('download_url') }}</span>
          </p>
          <p v-else class="text-xs text-slate-500">{{ L.downloadUrlHint }}</p>
        </div>

        <!-- Flags: Set as Latest & Force Update -->
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <label class="p-3.5 rounded-xl border border-slate-200 bg-slate-50/70 flex items-center gap-3 cursor-pointer">
            <input v-model="form.is_latest" type="checkbox" class="w-4 h-4 rounded accent-blue-600" />
            <div>
              <div class="font-bold text-slate-900 text-[13px]">⭐ {{ L.chkLatestTitle }}</div>
              <div class="text-xs text-slate-500">{{ L.chkLatestSub }}</div>
            </div>
          </label>

          <label class="p-3.5 rounded-xl border border-slate-200 bg-slate-50/70 flex items-center gap-3 cursor-pointer">
            <input v-model="form.is_force_update" type="checkbox" class="w-4 h-4 rounded accent-rose-600" />
            <div>
              <div class="font-bold text-slate-900 text-[13px]">⚡ {{ L.chkForceTitle }}</div>
              <div class="text-xs text-slate-500">{{ L.chkForceSub }}</div>
            </div>
          </label>
        </div>

        <!-- Release Notes (Trilingual friendly) -->
        <div class="space-y-3">
          <UiField :label="`${L.fieldNotes} (Tiếng Việt)`">
            <textarea
              v-model="form.release_notes_vi"
              rows="3"
              :placeholder="L.notesPh"
              class="ui-input py-2.5 text-[13px]"
            ></textarea>
          </UiField>
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
            <UiField :label="`${L.fieldNotes} (English)`">
              <textarea
                v-model="form.release_notes_en"
                rows="3"
                placeholder="Optional English changelog..."
                class="ui-input py-2.5 text-[13px]"
              ></textarea>
            </UiField>
            <UiField :label="`${L.fieldNotes} (日本語)`">
              <textarea
                v-model="form.release_notes_ja"
                rows="3"
                placeholder="任意の日本語リリースノート..."
                class="ui-input py-2.5 text-[13px]"
              ></textarea>
            </UiField>
          </div>
        </div>

        <div class="flex justify-end gap-2.5 pt-3 border-t border-slate-100">
          <button
            type="button"
            :disabled="saving || uploadingBinary"
            @click="showFormModal = false"
            class="ui-btn-secondary"
          >
            <X class="w-4 h-4" />
            <span>{{ t('cancelBtn') }}</span>
          </button>
          <button
            type="submit"
            :disabled="saving || uploadingBinary"
            class="ui-btn-primary min-w-[148px]"
          >
            <Loader2 v-if="saving" class="w-4 h-4 animate-spin" />
            <Save v-else class="w-4 h-4" />
            <span>{{ saving ? t('savingBtn') : L.btnSaveVersion }}</span>
          </button>
        </div>
      </form>
    </UiModal>

    <!-- =================================================================== -->
    <!-- INSTANT QR CODE MOBILE INSTALL MODAL                                -->
    <!-- =================================================================== -->
    <UiModal
      v-model="showQrModal"
      :title="qrTarget ? `${qrTarget.app_target === 'DRIVER' ? 'VnDriveZ Driver' : 'VnDriveZ Customer'} (${qrTarget.platform} • v${qrTarget.version_name})` : 'QR'"
      :subtitle="L.qrSub"
      max-width="md"
    >
      <div v-if="qrTarget" class="flex flex-col items-center text-center space-y-3.5 text-xs">
        <span
          :class="[
            'px-3 py-1 rounded-full font-extrabold text-[11px]',
            qrTarget.env_status === 'PRODUCTION'
              ? 'bg-emerald-100 text-emerald-900 border border-emerald-300'
              : 'bg-amber-100 text-amber-900 border border-amber-300'
          ]"
        >
          {{ qrTarget.env_status === 'PRODUCTION' ? '🚀 PRODUCTION' : '🧪 DEV' }} • Build #{{ qrTarget.build_number }}
        </span>

        <div class="p-3 bg-white rounded-2xl border-2 border-slate-200 shadow-sm">
          <img
            :src="`https://api.qrserver.com/v1/create-qr-code/?size=210x210&data=${encodeURIComponent(qrInstallLink(qrTarget))}`"
            alt="Download QR Code"
            class="w-48 h-48 rounded-lg"
          />
        </div>

        <div class="w-full p-2.5 rounded-xl bg-slate-50 border border-slate-200 font-mono text-[10.5px] text-slate-600 break-all">
          {{ qrInstallLink(qrTarget) }}
        </div>

        <div v-if="qrTarget.platform === 'IOS'" class="w-full p-3 rounded-xl bg-blue-50 border border-blue-200 text-left space-y-2">
          <div class="font-extrabold text-blue-950 text-[11px]">
            🍎 {{ locale === 'en' ? 'Test on real iPhone immediately:' : 'Cài & Test ngay trên iPhone thật:' }}
          </div>
          <div class="grid grid-cols-1 gap-1.5">
            <a
              :href="iosProfileUrl(qrTarget)"
              class="py-2 px-3 rounded-xl bg-slate-900 hover:bg-slate-800 text-white font-extrabold text-[11px] text-center transition"
            >
              📲 {{ locale === 'en' ? 'Download iOS Profile (.mobileconfig)' : 'Tải Hồ sơ Cài đặt iOS (.mobileconfig)' }}
            </a>
            <a
              :href="installPortalLink(qrTarget)"
              target="_blank"
              rel="noopener"
              class="py-2 px-3 rounded-xl bg-white hover:bg-blue-100 text-blue-800 border border-blue-200 font-bold text-[11px] text-center transition"
            >
              🌐 {{ locale === 'en' ? 'Open iPhone Install Portal (/install)' : 'Mở Cổng Cài đặt iPhone (/install)' }}
            </a>
          </div>
        </div>

        <div class="flex items-center gap-2 w-full">
          <button
            type="button"
            @click="copyDownloadLink(qrTarget)"
            class="flex-1 ui-btn-secondary"
          >
            <Copy class="w-3.5 h-3.5" />
            <span>Copy Link</span>
          </button>
          <button
            type="button"
            :disabled="downloadingId === qrTarget.id"
            @click="downloadVersion(qrTarget)"
            class="flex-1 ui-btn-primary"
          >
            <Loader2 v-if="downloadingId === qrTarget.id" class="w-3.5 h-3.5 animate-spin" />
            <Download v-else class="w-3.5 h-3.5" />
            <span>{{ L.btnDownloadNow }}</span>
          </button>
        </div>
      </div>
    </UiModal>

    <!-- Delete Confirmation Modal -->
    <UiModal
      :model-value="Boolean(deleteTarget)"
      @update:model-value="(val) => { if (!val && !deletingVersion) deleteTarget = null }"
      :title="t('confirmDeleteTitle')"
      max-width="sm"
    >
      <div v-if="deleteTarget" class="space-y-4 text-xs">
        <p class="text-slate-600 leading-relaxed">
          {{ t('confirmDeleteDesc', { name: `${deleteTarget.platform} v${deleteTarget.version_name} (${deleteTarget.env_status})` }) }}
        </p>
        <div class="flex justify-end gap-2">
          <button
            type="button"
            :disabled="deletingVersion"
            @click="deleteTarget = null"
            class="ui-btn-secondary"
          >
            <X class="w-3.5 h-3.5" />
            <span>{{ t('cancelBtn') }}</span>
          </button>
          <button
            type="button"
            :disabled="deletingVersion"
            @click="confirmDelete"
            class="ui-btn-danger bg-rose-600 text-white hover:bg-rose-700 border-rose-600"
          >
            <Loader2 v-if="deletingVersion" class="w-3.5 h-3.5 animate-spin" />
            <Trash2 v-else class="w-3.5 h-3.5" />
            <span>{{ t('btnDeleteRecord') }}</span>
          </button>
        </div>
      </div>
    </UiModal>
  </div>
</template>

<script setup lang="ts">
import {
  Smartphone,
  Plus,
  Search,
  Download,
  Copy,
  QrCode,
  Upload,
  RotateCcw,
  ArrowLeftRight,
  Pencil,
  Trash2,
  Save,
  X,
  Loader2,
  SlidersHorizontal
} from 'lucide-vue-next'

const { apiFetch, resolveMediaUrl, t, locale } = useAppState()
const toast = useToast()

const rows = ref<any[]>([])
const latestMatrix = ref<any[]>([])
const meta = reactive({ page: 1, total: 0, hasMore: false })
const loading = ref(false)
const saving = ref(false)
const uploadingBinary = ref(false)
const switchingEnvId = ref<string | null>(null)
const downloadingId = ref<string | null>(null)
const deletingVersion = ref(false)

const showFormModal = ref(false)
const editingId = ref<string | null>(null)
const showQrModal = ref(false)
const qrTarget = ref<any | null>(null)
const deleteTarget = ref<any | null>(null)
let searchDebounce: ReturnType<typeof setTimeout> | null = null

const filters = reactive({
  q: '',
  platform: '',
  env_status: '',
  app_target: ''
})

const form = reactive({
  app_target: 'DRIVER',
  platform: 'ANDROID',
  env_status: 'DEV',
  version_name: '',
  build_number: 1,
  download_url: '',
  file_size_mb: null as number | null,
  min_os_version: 'Android 8.0+',
  is_latest: true,
  is_force_update: false,
  release_notes_vi: '',
  release_notes_en: '',
  release_notes_ja: ''
})

const L = computed(() => {
  if (locale.value === 'ja') {
    return {
      heroTitle: 'モバイルアプリ版管理＆ワンクリック配布センター (Android & iOS)',
      heroSub: 'DEV（検証版）および PRODUCTION（正式版）のビルド管理・即時ダウンロード・QR配布',
      btnAddVersion: '新規バージョン登録',
      btnDownloadShort: 'DL',
      btnDownloadNow: 'ダウンロード',
      btnAddShort: '追加',
      btnQrTooltip: 'スマホインストール用QRコードを表示',
      notReleased: '未登録',
      filterPanelTitle: 'バージョン検索・絞り込みフィルター',
      filterSearchLabel: 'キーワード検索',
      searchPh: 'バージョン番号・ビルド・リリースノートで検索...',
      colAppPlatform: '対象アプリ・OS',
      colVersionBuild: 'バージョン / ビルド',
      colEnvStatus: '環境ステータス',
      colNotesSpecs: 'リリースノート・仕様',
      colDownloadLink: '即時ダウンロード・共有',
      driverLabel: 'ドライバー用',
      customerLabel: '法人顧客用',
      badgeLatest: '最新版',
      badgeForce: '強制更新',
      btnPromoteProd: 'PRODUCTIONへ昇格',
      btnMoveToDev: 'DEVへ切替',
      footerReady: 'Android (.APK) & iOS (App Store / TestFlight) 配布準備完了',
      modalCreateTitle: '新規アプリバージョンの登録',
      modalEditTitle: 'アプリバージョンの編集',
      modalSub: 'DEV または PRODUCTION ステータスとダウンロードリンク（またはS3直接アップロード）を設定',
      fieldAppTarget: '対象アプリ',
      fieldPlatform: 'OSプラットフォーム',
      fieldEnvStatus: '環境ステータス (DEV / PRODUCTION)',
      fieldVersionName: 'バージョン番号',
      fieldBuildNumber: 'ビルド番号',
      fieldFileSizeMb: 'サイズ (MB)',
      fieldMinOs: '最小OS要件',
      fieldDownloadUrl: 'ダウンロードリンク (URL)',
      btnUploadBinary: 'S3へ .APK / .IPA を直接アップロード',
      uploadingBin: 'S3へアップロード中...',
      downloadUrlHint: '外部URL（Google Play / TestFlight / App Store）を入力するか、上からAPK/IPAファイルを直接Neon S3へアップロードできます。',
      chkLatestTitle: 'このトラックの最新版（Latest）に設定',
      chkLatestSub: '上部クイックダウンロードバーに即時反映されます',
      chkForceTitle: '強制アップデート（Force Update）',
      chkForceSub: '旧バージョンの利用者に更新を必須化します',
      fieldNotes: 'リリースノート',
      notesPh: '主な変更点や修正内容を入力...',
      btnSaveVersion: 'バージョンを保存',
      qrSub: 'スマートフォンのカメラでスキャンして直接ダウンロード・インストール',
      copiedToast: 'ダウンロードリンクをコピーしました！'
    }
  }
  if (locale.value === 'en') {
    return {
      heroTitle: 'Mobile App Version & 1-Click Distribution Center (Android & iOS)',
      heroSub: 'Manage DEV & PRODUCTION releases with instant download links, S3 binary hosting & QR install',
      btnAddVersion: 'New App Version',
      btnDownloadShort: 'Get',
      btnDownloadNow: 'Download',
      btnAddShort: 'Add',
      btnQrTooltip: 'Show QR Code for mobile install',
      notReleased: 'None yet',
      filterPanelTitle: 'Filter & Search Releases',
      filterSearchLabel: 'Keyword Search',
      searchPh: 'Search version, build #, changelog...',
      colAppPlatform: 'App & Platform',
      colVersionBuild: 'Version & Build',
      colEnvStatus: 'Status (DEV / PROD)',
      colNotesSpecs: 'Release Notes & Specs',
      colDownloadLink: 'Quick Download & Link',
      driverLabel: 'Driver App',
      customerLabel: 'Customer App',
      badgeLatest: 'Latest',
      badgeForce: 'Force Update',
      btnPromoteProd: 'Promote to PROD',
      btnMoveToDev: 'Switch to DEV',
      footerReady: 'Android (.APK) & iOS (App Store / TestFlight) distribution active',
      modalCreateTitle: 'Register New App Version',
      modalEditTitle: 'Edit App Version',
      modalSub: 'Configure DEV or PRODUCTION status and attach download URL or upload APK/IPA to Neon S3',
      fieldAppTarget: 'Target Application',
      fieldPlatform: 'OS Platform',
      fieldEnvStatus: 'Version Status (DEV / PRODUCTION)',
      fieldVersionName: 'Version Name',
      fieldBuildNumber: 'Build Number',
      fieldFileSizeMb: 'File Size (MB)',
      fieldMinOs: 'Min OS Version',
      fieldDownloadUrl: 'Download Link (URL)',
      btnUploadBinary: 'Upload .APK / .IPA to S3',
      uploadingBin: 'Uploading to S3...',
      downloadUrlHint: 'Paste a direct APK/IPA, Google Play, TestFlight, or App Store link, or upload the binary directly to Neon S3.',
      chkLatestTitle: 'Mark as Latest Active Build',
      chkLatestSub: 'Pinned to the top 1-Click Quick Download bar for this track',
      chkForceTitle: 'Require Force Update',
      chkForceSub: 'Prompts users on older builds to upgrade immediately',
      fieldNotes: 'Release Notes',
      notesPh: 'Key changes, bug fixes, or testing notes...',
      btnSaveVersion: 'Save App Version',
      qrSub: 'Scan with Android or iPhone camera to download & install immediately',
      copiedToast: 'Copied download URL to clipboard!'
    }
  }
  return {
    heroTitle: 'Trung tâm Quản lý & Tải nhanh Phiên bản App (Android & iOS)',
    heroSub: 'Quản lý tập trung các bản build DEV & PRODUCTION kèm link tải 1 chạm, upload S3 và mã QR cài đặt nhanh',
    btnAddVersion: 'Thêm Phiên bản mới',
    btnDownloadShort: 'Tải về',
    btnDownloadNow: 'Tải về ngay',
    btnAddShort: 'Thêm',
    btnQrTooltip: 'Hiện mã QR quét cài đặt trên điện thoại',
    notReleased: 'Chưa có bản build',
    filterPanelTitle: 'Bộ lọc & Tìm kiếm phiên bản',
    filterSearchLabel: 'Tìm kiếm từ khóa',
    searchPh: 'Tìm số version (1.2.0), build, ghi chú...',
    colAppPlatform: 'Ứng dụng & Hệ điều hành',
    colVersionBuild: 'Phiên bản / Build',
    colEnvStatus: 'Trạng thái (DEV / PROD)',
    colNotesSpecs: 'Nội dung cập nhật & Thông số',
    colDownloadLink: 'Tải nhanh & Link cài đặt',
    driverLabel: 'App Tài xế',
    customerLabel: 'App Khách hàng',
    badgeLatest: 'Mới nhất',
    badgeForce: 'Bắt buộc cập nhật',
    btnPromoteProd: 'Chuyển lên PRODUCTION',
    btnMoveToDev: 'Chuyển về DEV',
    footerReady: 'Sẵn sàng phân phối nhanh Android (.APK / Google Play) & iOS (TestFlight / App Store)',
    modalCreateTitle: 'Thêm Phiên bản Ứng dụng Mới',
    modalEditTitle: 'Cập nhật Phiên bản Ứng dụng',
    modalSub: 'Thiết lập trạng thái DEV hoặc PRODUCTION kèm link tải trực tiếp hoặc tải file .APK / .IPA lên Neon S3',
    fieldAppTarget: 'Ứng dụng đích',
    fieldPlatform: 'Hệ điều hành',
    fieldEnvStatus: 'Trạng thái phiên bản',
    fieldVersionName: 'Số phiên bản (Version)',
    fieldBuildNumber: 'Số Build (#)',
    fieldFileSizeMb: 'Dung lượng (MB)',
    fieldMinOs: 'HĐH tối thiểu',
    fieldDownloadUrl: 'Link tải về (Download URL)',
    btnUploadBinary: 'Tải file .APK / .IPA lên S3',
    uploadingBin: 'Đang tải lên S3...',
    downloadUrlHint: 'Dán link tải trực tiếp (.apk / .ipa / Google Play / App Store / TestFlight) hoặc bấm nút bên phải để tải gói cài đặt lên Neon S3.',
    chkLatestTitle: 'Đặt làm bản Mới nhất (Latest) của nhánh này',
    chkLatestSub: 'Hiển thị ngay trên thanh Tải nhanh 1 chạm ở đầu trang',
    chkForceTitle: 'Bắt buộc cập nhật (Force Update)',
    chkForceSub: 'Yêu cầu người dùng đang ở bản cũ nâng cấp lên phiên bản này',
    fieldNotes: 'Ghi chú phiên bản',
    notesPh: 'Mô tả tính năng mới, sửa lỗi hoặc lưu ý kiểm thử...',
    btnSaveVersion: 'Lưu Phiên bản',
    qrSub: 'Dùng camera điện thoại Android hoặc iPhone quét mã để tải về cài đặt ngay',
    copiedToast: 'Đã sao chép link tải phiên bản vào bộ nhớ tạm!'
  }
})

const platformTabs = computed(() => [
  { value: '', label: locale.value === 'ja' ? 'すべて' : locale.value === 'en' ? 'All OS' : 'Tất cả HĐH' },
  { value: 'ANDROID', label: '🤖 Android' },
  { value: 'IOS', label: '🍎 iOS' }
])

const envStatusTabs = computed(() => [
  {
    value: '',
    label: locale.value === 'ja' ? '全環境' : locale.value === 'en' ? 'All Status' : 'Tất cả Trạng thái',
    activeClass: 'bg-blue-800 text-white shadow-2xs'
  },
  {
    value: 'PRODUCTION',
    label: '🚀 PRODUCTION',
    activeClass: 'bg-emerald-600 text-white shadow-2xs'
  },
  {
    value: 'DEV',
    label: '🧪 DEV',
    activeClass: 'bg-amber-500 text-white shadow-2xs'
  }
])

const appTargetTabs = computed(() => [
  { value: '', label: locale.value === 'ja' ? '全アプリ' : locale.value === 'en' ? 'All Apps' : 'Tất cả App' },
  { value: 'DRIVER', label: '👨‍✈️ Driver' },
  { value: 'CUSTOMER', label: '👤 Customer' }
])

const activeFilterCount = computed(() =>
  [filters.q.trim(), filters.platform, filters.env_status, filters.app_target].filter(Boolean).length
)

const hasActiveFilters = computed(() => activeFilterCount.value > 0)

const findLatestSlot = (app_target: string, platform: string, env_status: string) =>
  latestMatrix.value.find(
    x => x.app_target === app_target && x.platform === platform && x.env_status === env_status
  ) || null

const quickMatrixSlots = computed(() => [
  {
    app_target: 'DRIVER',
    platform: 'ANDROID',
    title: 'VnDriveZ Driver • Android',
    prod: findLatestSlot('DRIVER', 'ANDROID', 'PRODUCTION'),
    dev: findLatestSlot('DRIVER', 'ANDROID', 'DEV')
  },
  {
    app_target: 'DRIVER',
    platform: 'IOS',
    title: 'VnDriveZ Driver • iOS',
    prod: findLatestSlot('DRIVER', 'IOS', 'PRODUCTION'),
    dev: findLatestSlot('DRIVER', 'IOS', 'DEV')
  },
  {
    app_target: 'CUSTOMER',
    platform: 'ANDROID',
    title: 'VnDriveZ Customer • Android',
    prod: findLatestSlot('CUSTOMER', 'ANDROID', 'PRODUCTION'),
    dev: findLatestSlot('CUSTOMER', 'ANDROID', 'DEV')
  },
  {
    app_target: 'CUSTOMER',
    platform: 'IOS',
    title: 'VnDriveZ Customer • iOS',
    prod: findLatestSlot('CUSTOMER', 'IOS', 'PRODUCTION'),
    dev: findLatestSlot('CUSTOMER', 'IOS', 'DEV')
  }
])

const runtimeCfg = useRuntimeConfig()
const LAN_HOST = '192.168.100.52'

const phoneHost = computed(() => {
  if (import.meta.client) {
    const h = window.location.hostname
    if (h && h !== 'localhost' && h !== '127.0.0.1') return h
  }
  return LAN_HOST
})

const resolvedLink = (rawUrl?: string | null) => {
  if (!rawUrl) return ''
  const r = resolveMediaUrl(rawUrl)
  return r || rawUrl.trim()
}

const installPortalLink = (row: any) => {
  if (import.meta.client) {
    const proto = window.location.protocol || 'http:'
    const portPart = window.location.port ? `:${window.location.port}` : ':3008'
    return `${proto}//${phoneHost.value}${portPart}/install?id=${row.id}`
  }
  return `http://${LAN_HOST}:3008/install?id=${row.id}`
}

const qrInstallLink = (row: any) => {
  if (!row) return ''
  if (row.platform === 'IOS') {
    return installPortalLink(row)
  }
  return resolvedLink(row.download_url)
    .replace('://localhost:', `://${phoneHost.value}:`)
    .replace('://127.0.0.1:', `://${phoneHost.value}:`)
}

const iosProfileUrl = (row: any) => {
  const apiBase = String(runtimeCfg.public.apiBase || 'http://localhost:8088/api/v1')
    .replace('://localhost:', `://${phoneHost.value}:`)
    .replace('://127.0.0.1:', `://${phoneHost.value}:`)
  const appPort = row.app_target === 'DRIVER' ? 3011 : 3012
  const webUrl = encodeURIComponent(`http://${phoneHost.value}:${appPort}/`)
  return `${apiBase}/app-versions/${row.id}/ios-webclip.mobileconfig?web_url=${webUrl}`
}

const localizedNotes = (row: any) => {
  if (locale.value === 'ja') return row.release_notes_ja || row.release_notes_en || row.release_notes_vi
  if (locale.value === 'en') return row.release_notes_en || row.release_notes_vi
  return row.release_notes_vi || row.release_notes_en
}

const fmtDate = (iso?: string) => {
  if (!iso) return ''
  try {
    return new Date(iso).toLocaleDateString(locale.value === 'ja' ? 'ja-JP' : locale.value === 'en' ? 'en-US' : 'vi-VN', {
      year: 'numeric',
      month: '2-digit',
      day: '2-digit'
    })
  } catch {
    return ''
  }
}

const fetchVersions = async () => {
  loading.value = true
  try {
    const p = new URLSearchParams()
    p.set('limit', '50')
    if (filters.q.trim()) p.set('q', filters.q.trim())
    if (filters.platform) p.set('platform', filters.platform)
    if (filters.env_status) p.set('env_status', filters.env_status)
    if (filters.app_target) p.set('app_target', filters.app_target)

    const res = await apiFetch(`/masters/app-versions?${p.toString()}`)
    rows.value = Array.isArray(res.data) ? res.data : []
    latestMatrix.value = Array.isArray(res.latest_matrix) ? res.latest_matrix : rows.value
    meta.total = res.meta?.total ?? rows.value.length
    meta.hasMore = Boolean(res.meta?.has_more)
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    loading.value = false
  }
}

const onSearchInput = () => {
  if (searchDebounce) clearTimeout(searchDebounce)
  searchDebounce = setTimeout(fetchVersions, 220)
}

const resetFilters = () => {
  filters.q = ''
  filters.platform = ''
  filters.env_status = ''
  filters.app_target = ''
  fetchVersions()
}

const downloadVersion = async (row: any) => {
  if (downloadingId.value === row.id) return
  const url = resolvedLink(row.download_url)
  if (!url) return
  downloadingId.value = row.id
  if (import.meta.client) {
    const dlUrl = url.includes('/api/v1/storage/files/')
      ? resolveMediaUrl(row.download_url, true)
      : url
    window.open(dlUrl, '_blank', 'noopener')
  }
  try {
    await apiFetch(`/masters/app-versions/${row.id}/download`, { method: 'POST' })
    row.download_count = Number(row.download_count || 0) + 1
  } catch {} finally {
    downloadingId.value = null
  }
}

const copyDownloadLink = async (row: any) => {
  const url = resolvedLink(row.download_url)
  if (!url || !import.meta.client) return
  await navigator.clipboard.writeText(url)
  toast.success(L.value.copiedToast, `${row.platform} v${row.version_name} (${row.env_status})`)
}

const openQrModal = (row: any) => {
  qrTarget.value = row
  showQrModal.value = true
}

const openCreateModal = (preset?: Partial<typeof form>) => {
  editingId.value = null
  form.app_target = preset?.app_target || filters.app_target || 'DRIVER'
  form.platform = preset?.platform || filters.platform || 'ANDROID'
  form.env_status = preset?.env_status || filters.env_status || 'DEV'
  form.version_name = ''
  const maxBuild = rows.value
    .filter(r => r.app_target === form.app_target && r.platform === form.platform)
    .reduce((mx, r) => Math.max(mx, Number(r.build_number || 0)), 10)
  form.build_number = maxBuild + 1
  form.download_url = ''
  form.file_size_mb = null
  form.min_os_version = form.platform === 'ANDROID' ? 'Android 8.0+' : 'iOS 15.0+'
  form.is_latest = true
  form.is_force_update = false
  form.release_notes_vi = ''
  form.release_notes_en = ''
  form.release_notes_ja = ''
  verFv.reset()
  showFormModal.value = true
}

const openEditModal = (row: any) => {
  editingId.value = row.id
  form.app_target = row.app_target
  form.platform = row.platform
  form.env_status = row.env_status
  form.version_name = row.version_name
  form.build_number = row.build_number
  form.download_url = row.download_url
  form.file_size_mb = row.file_size_mb
  form.min_os_version = row.min_os_version || ''
  form.is_latest = Boolean(row.is_latest)
  form.is_force_update = Boolean(row.is_force_update)
  form.release_notes_vi = row.release_notes_vi || ''
  form.release_notes_en = row.release_notes_en || ''
  form.release_notes_ja = row.release_notes_ja || ''
  verFv.reset()
  showFormModal.value = true
}

const onPickAppBinary = async (evt: Event) => {
  const input = evt.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  uploadingBinary.value = true
  try {
    const fd = new FormData()
    fd.append('category', 'APP_RELEASE')
    fd.append('entity_type', 'app_versions')
    fd.append('file', file)
    const res = await apiFetch('/storage/upload', {
      method: 'POST',
      body: fd
    })
    if (res?.data?.url) {
      form.download_url = res.data.url
      if (res.data.size_bytes) {
        form.file_size_mb = Number((Number(res.data.size_bytes) / (1024 * 1024)).toFixed(1))
      }
      if (file.name.toLowerCase().endsWith('.apk')) form.platform = 'ANDROID'
      else if (file.name.toLowerCase().endsWith('.ipa')) form.platform = 'IOS'
      toast.success(t('toastSavedSuccess'), file.name)
    }
  } catch (e: any) {
    toast.error('Upload Error', e.message)
  } finally {
    uploadingBinary.value = false
    input.value = ''
  }
}

const { reqText, reqSelect, minNumberRule, urlOrPathRule } = useFieldValidators()

const verFv = useFormValidation(() => ({
  app_target: reqSelect(form.app_target, L.value.fieldAppTarget),
  platform: reqSelect(form.platform, L.value.fieldPlatform),
  env_status: reqSelect(form.env_status, L.value.fieldEnvStatus),
  version_name: reqText(form.version_name, L.value.fieldVersionName),
  build_number: minNumberRule(form.build_number, L.value.fieldBuildNumber, 1, true),
  file_size_mb: minNumberRule(form.file_size_mb, L.value.fieldFileSizeMb, 0, false),
  download_url: urlOrPathRule(form.download_url, L.value.fieldDownloadUrl, true)
}))

const saveVersion = async () => {
  if (saving.value || uploadingBinary.value) return
  if (!verFv.validateAll()) {
    toast.error(t('toastErrorTitle'), verFv.firstError.value)
    return
  }
  saving.value = true
  try {
    const payload = {
      app_target: form.app_target,
      platform: form.platform,
      env_status: form.env_status,
      version_name: form.version_name.trim(),
      build_number: Number(form.build_number) || 1,
      download_url: form.download_url.trim(),
      file_size_mb: form.file_size_mb ? Number(form.file_size_mb) : null,
      min_os_version: form.min_os_version.trim() || null,
      is_latest: form.is_latest,
      is_force_update: form.is_force_update,
      release_notes_vi: form.release_notes_vi.trim() || null,
      release_notes_en: form.release_notes_en.trim() || null,
      release_notes_ja: form.release_notes_ja.trim() || null
    }
    if (editingId.value) {
      await apiFetch(`/masters/app-versions/${editingId.value}`, {
        method: 'PUT',
        body: JSON.stringify(payload)
      })
    } else {
      await apiFetch('/masters/app-versions', {
        method: 'POST',
        body: JSON.stringify(payload)
      })
    }
    toast.success(t('toastSavedSuccess'), `${payload.platform} v${payload.version_name} (${payload.env_status})`)
    showFormModal.value = false
    await fetchVersions()
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    saving.value = false
  }
}

const quickSwitchEnv = async (row: any) => {
  if (switchingEnvId.value) return
  const nextEnv = row.env_status === 'DEV' ? 'PRODUCTION' : 'DEV'
  switchingEnvId.value = row.id
  try {
    await apiFetch(`/masters/app-versions/${row.id}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ env_status: nextEnv, set_latest: true })
    })
    toast.success(t('toastSavedSuccess'), `${row.platform} v${row.version_name} → ${nextEnv}`)
    await fetchVersions()
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    switchingEnvId.value = null
  }
}

const confirmDelete = async () => {
  if (!deleteTarget.value || deletingVersion.value) return
  deletingVersion.value = true
  try {
    await apiFetch(`/masters/app-versions/${deleteTarget.value.id}`, { method: 'DELETE' })
    toast.info(t('toastDeletedSuccess'), `v${deleteTarget.value.version_name}`)
    deleteTarget.value = null
    await fetchVersions()
  } catch (e: any) {
    toast.error('Error', e.message)
  } finally {
    deletingVersion.value = false
  }
}

watch(
  () => form.platform,
  (pf) => {
    if (!editingId.value) {
      form.min_os_version = pf === 'ANDROID' ? 'Android 8.0+' : 'iOS 15.0+'
    }
  }
)

onMounted(fetchVersions)
</script>
