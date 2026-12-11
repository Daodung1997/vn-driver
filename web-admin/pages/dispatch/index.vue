<template>
  <div class="space-y-3 select-none">
    <!-- ========================================================================= -->
    <!-- TOP MULTI-DIMENSIONAL DISPATCH COMMAND BAR                                -->
    <!-- ========================================================================= -->
    <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-3 flex flex-wrap items-center justify-between gap-2.5">
      <!-- Axis 1: Pivot Entity Dimension -->
      <div class="flex items-center gap-1 bg-slate-100/90 p-1 rounded-xl border border-slate-200/80">
        <button
          v-for="d in dimensions"
          :key="d.id"
          @click="switchDimension(d.id)"
          :class="[
            'px-3 py-1.5 rounded-lg text-xs font-semibold transition-all flex items-center gap-1.5',
            dimension === d.id
              ? 'bg-blue-800 text-white shadow-xs'
              : 'text-slate-600 hover:text-slate-900 hover:bg-white/60'
          ]"
        >
          <span>{{ d.label }}</span>
          <span
            v-if="d.id === 'QUEUE' && actionNeededTrips.length"
            class="px-1.5 py-0.2 rounded-full bg-rose-600 text-white text-[10px] font-bold"
          >
            {{ actionNeededTrips.length }}
          </span>
        </button>
      </div>

      <!-- Axis 2: Time Granularity + Month Sub-Layout + Row Density -->
      <div v-if="dimension !== 'QUEUE'" class="flex items-center gap-1.5 flex-wrap">
        <div class="flex items-center gap-1 bg-blue-50/70 p-1 rounded-xl border border-blue-200/70">
          <button
            v-for="p in periods"
            :key="p.id"
            @click="period = p.id"
            :class="[
              'px-3 py-1.5 rounded-lg text-xs font-semibold transition-all',
              period === p.id
                ? 'bg-blue-800 text-white shadow-xs'
                : 'text-blue-800 hover:bg-blue-100/70'
            ]"
          >
            {{ p.label }}
          </button>
        </div>

        <!-- Month Sub-Layout Switcher: 31-Day Resource Matrix vs 7-Column Calendar Grid (Both 100% Full-Width Zero Horizontal Scroll!) -->
        <div
          v-if="period === 'MONTH'"
          class="flex items-center gap-0.5 bg-slate-100 p-1 rounded-xl border border-slate-200/90"
        >
          <button
            type="button"
            @click="monthLayout = 'MATRIX'"
            :class="[
              'px-2.5 py-1 rounded-lg text-[11px] font-bold transition inline-flex items-center gap-1',
              monthLayout === 'MATRIX'
                ? 'bg-blue-800 text-white shadow-2xs'
                : 'text-slate-600 hover:text-slate-900'
            ]"
          >
            <Table2 class="w-3.5 h-3.5" />
            <span>{{ t('monthViewMatrix') }}</span>
          </button>
          <button
            type="button"
            @click="monthLayout = 'GRID'"
            :class="[
              'px-2.5 py-1 rounded-lg text-[11px] font-bold transition inline-flex items-center gap-1',
              monthLayout === 'GRID'
                ? 'bg-blue-800 text-white shadow-2xs'
                : 'text-slate-600 hover:text-slate-900'
            ]"
          >
            <LayoutGrid class="w-3.5 h-3.5" />
            <span>{{ t('monthViewGrid') }}</span>
          </button>
        </div>

        <button
          v-if="!(period === 'MONTH' && monthLayout === 'GRID')"
          type="button"
          @click="compactRows = !compactRows"
          class="px-2.5 py-1.5 rounded-xl border border-slate-200 bg-white hover:bg-slate-50 text-[11px] font-semibold text-slate-700 shadow-2xs transition hidden lg:inline-flex items-center gap-1"
        >
          <Rows3 class="w-3.5 h-3.5 text-slate-500" />
          <span>{{ compactRows ? t('densityCompact') : t('densityComfort') }}</span>
        </button>
      </div>

      <!-- Labeled Date Navigator, Filters & Search Bar -->
      <div class="w-full pt-2.5 mt-0.5 border-t border-slate-100 flex flex-wrap items-end justify-between gap-3">
        <div class="flex flex-wrap items-end gap-2.5 flex-1">
          <div>
            <label class="ui-filter-label">
              {{ locale === 'ja' ? '期間移動' : locale === 'en' ? 'Quick Step' : 'Điều hướng kỳ' }}
            </label>
            <div class="h-9 inline-flex items-center rounded-xl border border-slate-200/95 bg-white overflow-hidden shadow-2xs">
              <button type="button" @click="shiftPeriod(-1)" class="h-full px-2.5 hover:bg-slate-50 text-xs font-bold text-slate-600 border-r border-slate-200">◀</button>
              <button type="button" @click="resetToday" class="h-full px-3 hover:bg-blue-50 hover:text-blue-700 text-xs font-semibold text-slate-700 border-r border-slate-200 transition">{{ t('todayBtn') }}</button>
              <button type="button" @click="shiftPeriod(1)" class="h-full px-2.5 hover:bg-slate-50 text-xs font-bold text-slate-600">▶</button>
            </div>
          </div>

          <div>
            <label class="ui-filter-label">
              {{ locale === 'ja' ? '基準日' : locale === 'en' ? 'Target Date' : 'Ngày điều phối' }}
            </label>
            <input
              v-model="selectedDate"
              type="date"
              class="ui-filter-input w-[152px] font-semibold"
            />
          </div>

          <div v-if="dimension === 'VEHICLE' || dimension === 'DRIVER'" class="w-44">
            <label class="ui-filter-label">
              {{ locale === 'ja' ? '拠点・エリア' : locale === 'en' ? 'Branch / Region' : 'Chi nhánh / Vùng' }}
            </label>
            <UiSelect v-model="filterBranch" :options="branchOptions" compact />
          </div>

          <div v-if="dimension === 'VEHICLE'" class="w-48">
            <label class="ui-filter-label">
              {{ locale === 'ja' ? '車両区分' : locale === 'en' ? 'Vehicle Category' : 'Phân loại xe' }}
            </label>
            <UiSelect v-model="filterVehicleCat" :options="vehicleCatOptions" compact />
          </div>

          <div class="flex-1 min-w-[200px] max-w-xs">
            <label class="ui-filter-label">
              <Search class="w-3 h-3 text-blue-800" />
              <span>{{ locale === 'ja' ? 'キーワード検索' : locale === 'en' ? 'Quick Search' : 'Tìm kiếm nhanh' }}</span>
            </label>
            <div class="relative">
              <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
              <input
                v-model="searchKeyword"
                @input="onMatrixSearchInput"
                :placeholder="t('dispSearchPlaceholder')"
                :class="['ui-filter-input pl-8 pr-7', searchKeyword.trim() ? 'ui-filter-input-active' : '']"
              />
              <button
                v-if="searchKeyword"
                type="button"
                @click="clearMatrixSearch"
                class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
              >
                ✕
              </button>
            </div>
          </div>
        </div>

        <!-- Primary Dispatch Actions -->
        <div class="flex flex-wrap items-center gap-2 w-full sm:w-auto">
          <NuxtLink
            to="/masters/auto-rules"
            class="flex-1 sm:flex-initial justify-center h-9 px-3 rounded-xl bg-slate-100 hover:bg-slate-200/80 border border-slate-200/90 text-slate-800 text-xs font-bold transition inline-flex items-center gap-1.5 shadow-2xs"
            :title="locale === 'ja' ? '24時間自動ステータス整理設定' : locale === 'en' ? '24h Auto-Reconciliation Rules' : 'Cấu hình tự động đối soát trạng thái 24h'"
          >
            <span>🔄</span>
            <span>{{ locale === 'ja' ? '24h自動整理' : locale === 'en' ? '24h Auto-Rules' : 'Đối soát 24h' }}</span>
          </NuxtLink>
          <button
            type="button"
            @click="openBlockDrawer"
            class="flex-1 sm:flex-initial justify-center h-9 px-3.5 rounded-xl bg-amber-50 hover:bg-amber-100 border border-amber-200 text-amber-900 text-xs font-bold transition inline-flex items-center gap-1.5 shadow-2xs"
          >
            <Wrench class="w-3.5 h-3.5 text-amber-600" />
            <span>{{ t('dispBlockBtn') }}</span>
          </button>
          <button
            type="button"
            @click="openCreateModal()"
            class="flex-1 sm:flex-initial justify-center h-9 px-4 rounded-xl bg-blue-800 hover:bg-blue-900 text-white text-xs font-bold shadow-sm shadow-blue-600/20 transition inline-flex items-center gap-1.5"
          >
            <Plus class="w-3.5 h-3.5" />
            <span>{{ t('dispCreateBtn') }}</span>
          </button>
        </div>
      </div>
    </div>

    <!-- ========================================================================= -->
    <!-- INTERACTIVE 4-COLOR FILTER CHIPS + DRAG/DROP HINT + PAGINATION METRICS    -->
    <!-- ========================================================================= -->
    <div class="bg-white rounded-xl border border-slate-200/80 px-3 py-1.5 flex flex-wrap xl:flex-nowrap items-center justify-between gap-2 text-[11px]">
      <div class="flex flex-wrap items-center gap-1 min-w-0">
        <button
          v-for="chip in colorFilterChips"
          :key="chip.id"
          type="button"
          @click="activeColorFilter = chip.id"
          :class="[
            'px-2 py-0.5 rounded-lg font-semibold transition flex items-center gap-1 border whitespace-nowrap',
            activeColorFilter === chip.id
              ? 'bg-blue-800 text-white border-blue-800 shadow-2xs'
              : 'bg-slate-50/80 hover:bg-slate-100 text-slate-700 border-slate-200/80'
          ]"
        >
          <span v-if="chip.dot" :class="['w-2 h-2 rounded-full shrink-0', chip.dot]"></span>
          <span>{{ chip.label }}</span>
          <span
            :class="[
              'px-1.5 py-0.2 rounded-full text-[10px] font-bold',
              activeColorFilter === chip.id ? 'bg-white/20 text-white' : 'bg-white text-slate-600 border border-slate-200/80'
            ]"
          >
            {{ chip.count }}
          </span>
        </button>

        <button
          v-if="inactiveTripsCount > 0 || showInactiveTrips"
          type="button"
          @click="showInactiveTrips = !showInactiveTrips"
          :class="[
            'px-2 py-0.5 rounded-lg font-semibold transition flex items-center gap-1 border whitespace-nowrap',
            showInactiveTrips
              ? 'bg-slate-800 text-white border-slate-800 shadow-2xs'
              : 'bg-slate-50/80 hover:bg-slate-100 text-slate-600 border-slate-200/80'
          ]"
        >
          <span>{{ locale === 'ja' ? '未実施・取消を表示' : locale === 'en' ? 'Show Unexecuted/Cancelled' : 'Hiện K.Thực hiện / Đã hủy' }}</span>
          <span
            :class="[
              'px-1.5 py-0.2 rounded-full text-[10px] font-bold',
              showInactiveTrips ? 'bg-white/20 text-white' : 'bg-white text-slate-600 border border-slate-200/80'
            ]"
          >
            {{ inactiveTripsCount }}
          </span>
        </button>

        <span
          :title="
            locale === 'ja'
              ? '空き時間セルをドラッグして複数時間を一括選択、または運行バーをドラッグ＆ドロップして時間・車両を変更できます'
              : locale === 'en'
              ? 'Drag across empty hour cells to select a time range, or drag & drop a trip card to reschedule or move'
              : 'Kéo chuột qua nhiều ô giờ trống để chọn nhanh khoảng thời gian, hoặc kéo thả thẻ chuyến để đổi giờ / đổi xe'
          "
          class="hidden xl:inline-flex items-center gap-1 text-slate-400 pl-1.5 min-w-0"
        >
          <Sparkles class="w-3 h-3 text-blue-500 shrink-0" />
          <span class="truncate">{{ t('dragRangeHint') }}</span>
        </span>
      </div>

      <div v-if="dimension !== 'QUEUE'" class="text-slate-500 font-medium flex items-center gap-1.5 ml-auto shrink-0 whitespace-nowrap">
        <span>{{ t('legendLoadedRows', { shown: entityRows.length, total: entityTotal }) }}</span>
        <span class="text-slate-300 hidden sm:inline">|</span>
        <span class="hidden sm:inline">{{ t('legendStamps') }}</span>
      </div>
    </div>

    <!-- ========================================================================= -->
    <!-- VIEW A: UNASSIGNED & ACTION-NEEDED DISPATCH QUEUE                         -->
    <!-- ========================================================================= -->
    <div v-if="dimension === 'QUEUE'" class="bg-white rounded-2xl border border-slate-200 shadow-2xs overflow-hidden">
      <div class="p-4 border-b border-slate-200 flex items-center justify-between bg-slate-50/70">
        <div>
          <h3 class="text-sm font-bold text-slate-900">{{ t('queueTitle') }}</h3>
          <p class="text-xs text-slate-500">{{ t('queueSubtitle') }}</p>
        </div>
        <span class="px-3 py-1 rounded-full bg-rose-50 text-rose-700 border border-rose-200 text-xs font-bold">
          {{ t('queueBadgeCount', { count: filteredQueueTrips.length }) }}
        </span>
      </div>

      <div v-if="filteredQueueTrips.length === 0" class="p-10 text-center text-xs text-slate-500">
        {{ t('queueEmptyGreen') }}
      </div>

      <div v-else class="overflow-x-auto">
        <table class="w-full text-xs text-left">
          <thead class="bg-slate-50 text-slate-600 font-semibold border-b border-slate-200">
            <tr>
              <th class="p-3.5">{{ t('colColorStatus') }}</th>
              <th class="p-3.5">{{ t('colBookingCode') }}</th>
              <th class="p-3.5">{{ t('colTimeSlot') }}</th>
              <th class="p-3.5">{{ t('colRouteContent') }}</th>
              <th class="p-3.5">{{ t('colCurrentCarDriver') }}</th>
              <th class="p-3.5 text-right">{{ t('colActions') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr v-for="tr in filteredQueueTrips" :key="tr.id" class="hover:bg-slate-50/80 transition">
              <td class="p-3.5">
                <span :class="['px-2.5 py-1 rounded-lg font-bold text-[10px] text-white inline-block', tripColorBg(tr)]">
                  {{ te(tr.dispatch_color_status) }}
                </span>
              </td>
              <td class="p-3.5 font-mono font-bold text-slate-800">{{ tr.booking_code || tr.trip_code }}</td>
              <td class="p-3.5 font-mono whitespace-nowrap text-slate-700">
                <div class="text-[11px] text-slate-500">{{ toLocalDateStr(tr.scheduled_start) }}</div>
                <div class="font-bold text-slate-900">{{ fmtTime(tr.scheduled_start) }} → {{ fmtTime(tr.scheduled_end) }}</div>
              </td>
              <td
                class="p-3.5 max-w-md cursor-pointer"
                @mouseenter="showTripTooltip($event, tr)"
                @mousemove="moveFloatingTooltip($event)"
                @mouseleave="hideFloatingTooltip"
                @click="openInspectModal(tr)"
              >
                <div class="flex items-center gap-1.5 flex-wrap">
                  <span class="px-1.5 py-0.2 rounded bg-blue-50 text-blue-700 font-bold text-[10px]">{{ te(tr.trip_category) }}</span>
                  <span class="font-bold text-slate-900">{{ tr.title }}</span>
                </div>
                <div class="text-slate-500 truncate mt-0.5">📍 {{ tr.pickup_address }} → {{ tr.dropoff_address }}</div>
                <div v-if="tr.notes" class="text-[11px] text-amber-700 mt-0.5">💬 {{ tr.notes }}</div>
              </td>
              <td class="p-3.5">
                <div :class="['font-bold', tr.vehicle_plate ? 'text-slate-900' : 'text-rose-600']">
                  {{ tr.vehicle_plate || t('dashUnassignedVehicle') }}
                </div>
                <div :class="['text-[11px]', tr.driver_name ? 'text-slate-500' : 'text-amber-600 font-medium']">
                  {{ tr.driver_name || t('dashUnassignedDriver') }}
                </div>
              </td>
              <td class="p-3.5 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1.5">
                  <button
                    type="button"
                    @click="openQuickTimeModal(tr)"
                    :title="t('quickSetTimeBtn')"
                    class="px-2.5 py-1.5 rounded-xl bg-slate-100 hover:bg-indigo-50 text-slate-700 hover:text-indigo-700 border border-slate-200 font-semibold transition inline-flex items-center gap-1"
                  >
                    <Clock class="w-3.5 h-3.5" />
                    <span class="hidden xl:inline">{{ t('quickSetTimeBtn') }}</span>
                  </button>
                  <button
                    type="button"
                    @click="openEditTripModal(tr)"
                    class="px-3 py-1.5 rounded-xl bg-blue-800 hover:bg-blue-900 text-white font-semibold transition shadow-2xs inline-flex items-center gap-1.5"
                  >
                    <Sparkles class="w-3.5 h-3.5" />
                    <span>{{ t('queueQuickAssignBtn') }}</span>
                  </button>
                  <button
                    type="button"
                    @click="promptDeleteTrip(tr)"
                    :title="t('deleteTripBtn')"
                    class="p-1.5 rounded-xl bg-white hover:bg-rose-50 text-slate-500 hover:text-rose-600 border border-slate-200 transition"
                  >
                    <Trash2 class="w-3.5 h-3.5" />
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ========================================================================= -->
    <!-- SCROLLABLE PROGRESSIVE MATRIX CONTAINER (FULL-WIDTH ZERO-H-SCROLL WEEK/MO) -->
    <!-- ========================================================================= -->
    <div
      v-else
      ref="matrixScrollRef"
      @scroll="onMatrixScroll"
      @mouseup="finishDragRange"
      :class="[
        'bg-white rounded-2xl border border-slate-200 shadow-2xs max-h-[calc(100dvh-174px)] relative w-full',
        period === 'DAY' ? 'overflow-auto' : 'overflow-auto lg:overflow-x-hidden'
      ]"
    >
      <div v-if="entityLoading && entityRows.length === 0" class="p-6 space-y-3">
        <div v-for="n in 8" :key="n" class="animate-pulse flex items-center gap-4">
          <div class="w-56 h-12 rounded-xl bg-slate-200/80 shrink-0"></div>
          <div class="flex-1 h-12 rounded-xl bg-slate-100"></div>
        </div>
      </div>

      <div v-else-if="!entityLoading && entityRows.length === 0 && !(period === 'MONTH' && monthLayout === 'GRID')" class="p-12 text-center text-xs text-slate-500">
        {{ t('noMatchingData') }}
      </div>

      <!-- ===================================================================== -->
      <!-- VIEW B: DAY HOURLY TIMELINE (04:00 -> 22:00) + DRAG SELECT & DND      -->
      <!-- ===================================================================== -->
      <div v-else-if="period === 'DAY'" class="min-w-[880px] lg:min-w-0 w-full relative">
        <div class="grid grid-cols-[164px_1fr] sm:grid-cols-[220px_1fr] lg:grid-cols-[264px_1fr] border-b border-blue-800 bg-blue-950 text-white sticky top-0 z-30">
          <div class="p-2.5 font-extrabold text-xs border-r border-blue-700 sticky left-0 bg-blue-950 z-30 flex items-center justify-between">
            <span>{{ dimensionHeaderLabel }}</span>
            <span class="font-mono text-[10px] text-cyan-200">{{ selectedDate }}</span>
          </div>
          <div class="grid grid-cols-19 relative">
            <div
              v-for="h in dayHours"
              :key="h"
              :class="[
                'py-2.5 text-center text-[10px] font-mono font-bold border-r border-blue-700/70',
                isSelectedToday && h === currentLocalHour ? 'bg-amber-500 text-white font-extrabold' : 'text-blue-100'
              ]"
            >
              {{ String(h).padStart(2, '0') }}:00
            </div>
          </div>
        </div>

        <div
          v-for="row in entityRows"
          :key="row.id"
          class="grid grid-cols-[164px_1fr] sm:grid-cols-[220px_1fr] lg:grid-cols-[264px_1fr] border-b border-slate-100 hover:bg-slate-50/70 transition-colors"
        >
          <div
            :class="[
              'px-3 border-r border-slate-200/90 bg-white sticky left-0 z-20 flex flex-col justify-center',
              compactRows ? 'py-1.5' : 'py-2.5'
            ]"
          >
            <div class="flex items-center justify-between gap-1.5">
              <span class="font-bold text-xs text-slate-900 truncate" :title="row.primaryTitle">{{ row.primaryTitle }}</span>
              <span :class="['text-[9px] px-1.5 py-0.5 rounded-md font-bold shrink-0', row.badgeClass]">
                {{ row.badge }}
              </span>
            </div>
            <div class="text-[11px] text-slate-500 truncate mt-0.5" :title="row.subTitle">{{ row.subTitle }}</div>
            <div v-if="!compactRows && row.metaNote" class="text-[10px] text-amber-700 truncate font-medium mt-0.5" :title="row.metaNote">{{ row.metaNote }}</div>
          </div>

          <div :class="['relative grid grid-cols-19', compactRows ? 'h-13' : 'h-18']">
            <!-- Interactive Hour Cells (Click or Click-and-Drag Multi-Hour Slot + Drop Target!) -->
            <div
              v-for="h in dayHours"
              :key="h"
              @mousedown.left="startDragRange(row, selectedDate, h)"
              @mouseenter="hoverDragRange(row, h)"
              @dragover.prevent="onDragOverCell(row.id, selectedDate, h)"
              @dragleave="onDragLeaveCell(row.id, selectedDate, h)"
              @drop.prevent="onDropOnDayCell(row, selectedDate, h)"
              :class="[
                'border-r border-slate-100/90 cursor-pointer flex items-center justify-center group transition-colors',
                isCellInDragRange(row.id, h)
                  ? 'bg-blue-500/20 ring-1 ring-inset ring-blue-500'
                  : isCellDropHover(row.id, selectedDate, h)
                  ? 'bg-emerald-500/20 ring-2 ring-inset ring-emerald-500'
                  : 'hover:bg-blue-50/60'
              ]"
              :title="t('clickAddSlotTooltip', { name: row.primaryTitle, hour: h })"
            >
              <span
                v-if="isDragRangeStartCell(row.id, h)"
                class="px-1.5 py-0.5 rounded bg-blue-800 text-white font-mono text-[10px] font-bold shadow-xs z-20 whitespace-nowrap"
              >
                {{ dragRangeLabel }}
              </span>
              <span v-else class="opacity-0 group-hover:opacity-100 text-xs font-bold text-blue-800">+</span>
            </div>

            <!-- Resource Blocks -->
            <div
              v-for="blk in getBlocks(row.id, selectedDate)"
              :key="'b-' + blk.id"
              @click.stop="removeResourceBlock(blk)"
              @mouseenter="showBlockTooltip($event, blk)"
              @mousemove="moveFloatingTooltip($event)"
              @mouseleave="hideFloatingTooltip"
              class="absolute top-1.5 bottom-1.5 rounded-xl px-2.5 py-1 text-[10px] font-bold text-white flex items-center justify-between gap-1 overflow-hidden opacity-95 cursor-pointer hover:ring-2 hover:ring-slate-900 shadow-2xs"
              :style="blockDayStyle(blk)"
            >
              <span class="truncate">🔧 {{ blk.title }}</span>
              <span class="text-[9px] bg-black/25 px-1 rounded">✕</span>
            </div>

            <!-- Draggable Positioned Trips -->
            <div
              v-for="tr in getTrips(row.id, selectedDate)"
              :key="tr.id"
              draggable="true"
              @dragstart="onTripDragStart($event, tr)"
              @dragend="onTripDragEnd"
              @mouseenter="showTripTooltip($event, tr)"
              @mousemove="moveFloatingTooltip($event)"
              @mouseleave="hideFloatingTooltip"
              @click.stop="openInspectModal(tr)"
              :class="[
                'group/trip absolute top-1.5 bottom-1.5 rounded-xl px-2.5 py-1 text-white shadow-sm cursor-grab active:cursor-grabbing overflow-hidden hover:ring-2 hover:ring-slate-900 hover:z-20 transition-all',
                tripColorBg(tr),
                draggingTrip?.id === tr.id ? 'opacity-50 scale-[0.98]' : ''
              ]"
              :style="tripDayStyle(tr)"
            >
              <div class="text-[10px] font-mono font-extrabold flex items-center justify-between gap-1">
                <div class="flex items-center gap-1 truncate min-w-0">
                  <span class="truncate">{{ fmtTime(tr.scheduled_start) }}–{{ fmtTime(tr.scheduled_end) }}</span>
                  <span v-if="tr.recurrence_rule_id" class="bg-black/25 px-1 rounded text-[8.5px]">🔁</span>
                  <span v-if="tr.is_backup_vehicle" class="bg-white text-slate-900 px-1 rounded text-[9px]">BU</span>
                  <span v-if="tr.is_backup_driver" class="bg-amber-200 text-amber-950 px-1 rounded text-[9px] font-black">
                    {{ locale === 'ja' ? '代務' : locale === 'en' ? 'Sub TX' : 'Thay TX' }}
                  </span>
                  <span v-if="tr.customer_notified" class="bg-black/25 px-1 rounded text-[9px]">✉️(m)</span>
                </div>
                <!-- Hover Quick Actions: Set Time / Edit / Delete -->
                <div class="hidden group-hover/trip:inline-flex items-center gap-0.5 bg-slate-950/75 rounded-md px-1 py-0.5 shrink-0">
                  <button type="button" @click.stop="openQuickTimeModal(tr)" :title="t('quickSetTimeBtn')" class="hover:text-amber-300 px-0.5">⏰</button>
                  <button type="button" @click.stop="openEditTripModal(tr)" :title="t('editSupplementBtn')" class="hover:text-blue-300 px-0.5">✏️</button>
                  <button type="button" @click.stop="promptDeleteTrip(tr)" :title="t('deleteTripBtn')" class="hover:text-rose-300 px-0.5">🗑️</button>
                </div>
              </div>
              <div v-if="!compactRows" class="text-[11px] font-semibold leading-tight truncate mt-0.5">
                {{ cellCounterpartTitle(tr) }}
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- ===================================================================== -->
      <!-- VIEW C: WEEK 7-DAY FULL-WIDTH MATRIX (ZERO HORIZONTAL SCROLL!)        -->
      <!-- ===================================================================== -->
      <table v-else-if="period === 'WEEK'" class="w-full min-w-[820px] lg:min-w-0 table-fixed text-xs border-collapse">
        <colgroup>
          <col class="w-[140px] sm:w-[164px] lg:w-[196px] xl:w-[224px]" />
          <col v-for="d in weekDays" :key="'wk-col-' + d.dateStr" />
        </colgroup>
        <thead class="sticky top-0 z-30">
          <tr class="bg-blue-950 text-white">
            <th class="px-2.5 py-2 text-left bg-blue-950 border-r border-blue-900 overflow-hidden">
              <div class="truncate font-extrabold">{{ dimensionHeaderLabel }}</div>
              <div class="font-mono text-[10px] text-cyan-200 font-normal truncate">
                {{ weekDays[0]?.dateStr.slice(5) }} → {{ weekDays[6]?.dateStr.slice(5) }}
              </div>
            </th>
            <th
              v-for="d in weekDays"
              :key="d.dateStr"
              @click="drillDownToDay(d.dateStr)"
              :title="t('clickDrillDayTooltip')"
              :class="[
                'px-1.5 py-2 text-center border-r border-blue-700 cursor-pointer transition overflow-hidden',
                d.isToday ? 'bg-sky-500 hover:bg-sky-400 text-white' : 'hover:bg-blue-700'
              ]"
            >
              <div class="flex items-center justify-center gap-1 min-w-0">
                <span class="text-[10px] text-blue-100 font-semibold truncate">{{ d.weekdayLabel }}</span>
                <span
                  v-if="countVisibleTripsOnDate(d.dateStr) > 0"
                  class="px-1.5 py-0.2 rounded-full bg-white/20 text-white text-[9px] font-extrabold shrink-0"
                >
                  {{ countVisibleTripsOnDate(d.dateStr) }}
                </span>
              </div>
              <div class="font-mono font-extrabold text-xs mt-0.5">{{ d.dateStr.slice(5) }}</div>
            </th>
          </tr>
        </thead>
        <tbody class="divide-y divide-slate-100">
          <tr v-for="row in entityRows" :key="row.id" class="hover:bg-slate-50/60 align-top">
            <td :class="['px-2.5 bg-white border-r border-slate-200 overflow-hidden', compactRows ? 'py-1.5' : 'py-2']">
              <div class="flex items-center justify-between gap-1 min-w-0">
                <span class="font-bold text-slate-900 truncate" :title="row.primaryTitle">{{ row.primaryTitle }}</span>
                <span :class="['text-[8.5px] px-1.5 py-0.5 rounded font-bold shrink-0 max-w-[68px] truncate', row.badgeClass]" :title="row.badge">{{ row.badge }}</span>
              </div>
              <div class="text-[10.5px] text-slate-500 truncate mt-0.5" :title="row.subTitle">{{ row.subTitle }}</div>
              <div v-if="!compactRows && row.metaNote" class="text-[10px] text-amber-700 truncate" :title="row.metaNote">{{ row.metaNote }}</div>
            </td>

            <td
              v-for="d in weekDays"
              :key="d.dateStr"
              @click="openCreateFromCell(row, d.dateStr, 8)"
              @dragover.prevent="onDragOverCell(row.id, d.dateStr, -1)"
              @dragleave="onDragLeaveCell(row.id, d.dateStr, -1)"
              @drop.prevent="onDropOnWeekCell(row, d.dateStr)"
              :class="[
                'p-1 lg:p-1.5 border-r border-slate-100 cursor-pointer space-y-1 transition-colors overflow-hidden',
                d.isToday ? 'bg-blue-50/20' : '',
                isCellDropHover(row.id, d.dateStr, -1) ? 'bg-emerald-500/15 ring-2 ring-inset ring-emerald-500' : 'hover:bg-blue-50/45'
              ]"
            >
              <div
                v-for="blk in getBlocks(row.id, d.dateStr)"
                :key="'wb-' + blk.id"
                @click.stop="removeResourceBlock(blk)"
                @mouseenter="showBlockTooltip($event, blk)"
                @mousemove="moveFloatingTooltip($event)"
                @mouseleave="hideFloatingTooltip"
                :class="['w-full min-w-0 px-1.5 py-1 rounded-lg text-[9.5px] font-bold text-white flex items-center justify-between gap-1 overflow-hidden', blockColorBg(blk.block_type)]"
              >
                <span class="truncate">{{ blk.title }}</span>
                <span class="shrink-0">✕</span>
              </div>

              <div
                v-for="tr in getTrips(row.id, d.dateStr)"
                :key="tr.id"
                draggable="true"
                @dragstart="onTripDragStart($event, tr)"
                @dragend="onTripDragEnd"
                @mouseenter="showTripTooltip($event, tr)"
                @mousemove="moveFloatingTooltip($event)"
                @mouseleave="hideFloatingTooltip"
                @click.stop="openInspectModal(tr)"
                :class="[
                  'group/wk w-full min-w-0 overflow-hidden px-1.5 py-1 rounded-lg text-white text-[10.5px] shadow-2xs cursor-grab active:cursor-grabbing hover:ring-2 hover:ring-slate-900 transition relative',
                  tripColorBg(tr)
                ]"
              >
                <div class="font-mono text-[9.5px] font-extrabold flex items-center justify-between gap-1 min-w-0">
                  <span class="truncate">{{ fmtTime(tr.scheduled_start) }}–{{ fmtTime(tr.scheduled_end) }}</span>
                  <span class="shrink-0 flex items-center gap-0.5">
                    <span v-if="tr.recurrence_rule_id" class="text-[8.5px]">🔁</span>
                    <span v-if="tr.is_backup_vehicle" class="bg-white text-slate-900 px-1 rounded text-[8.5px]">BU</span>
                    <span v-if="tr.is_backup_driver" class="bg-amber-200 text-amber-950 px-1 rounded text-[8.5px] font-black">
                      {{ locale === 'ja' ? '代務' : locale === 'en' ? 'Sub' : 'Thay TX' }}
                    </span>
                    <span v-if="tr.customer_notified" class="text-[8.5px]">✉️</span>
                  </span>
                </div>
                <div class="font-bold truncate leading-snug">
                  {{ tr.booking_code ? `[${tr.booking_code}] ` : '' }}{{ tr.title }}
                </div>
                <div v-if="!compactRows" class="text-[9.5px] opacity-90 truncate">
                  {{ cellCompactCounterpart(tr) }}
                </div>
                <div class="hidden group-hover/wk:flex items-center gap-1 absolute top-0.5 right-0.5 bg-slate-950/80 rounded px-1 py-0.5 text-[9px]">
                  <button type="button" @click.stop="openQuickTimeModal(tr)" :title="t('quickSetTimeBtn')">⏰</button>
                  <button type="button" @click.stop="openEditTripModal(tr)" :title="t('editSupplementBtn')">✏️</button>
                  <button type="button" @click.stop="promptDeleteTrip(tr)" :title="t('deleteTripBtn')">🗑️</button>
                </div>
              </div>
            </td>
          </tr>
        </tbody>
      </table>

      <!-- ===================================================================== -->
      <!-- VIEW D1: MONTH 30/31-DAY FULL-WIDTH MATRIX (ZERO HORIZONTAL SCROLL!)  -->
      <!-- ===================================================================== -->
      <table v-else-if="monthLayout === 'MATRIX'" class="w-full min-w-[1060px] lg:min-w-0 table-fixed text-[10.5px] border-collapse">
        <colgroup>
          <col class="w-[140px] sm:w-[148px] lg:w-[176px] xl:w-[204px]" />
          <col v-for="day in monthDays" :key="'mo-col-' + day.dateStr" />
          <col class="w-[42px] lg:w-[48px]" />
        </colgroup>
        <thead class="sticky top-0 z-30">
          <tr class="bg-blue-950 text-white">
            <th class="px-2 py-1.5 text-left bg-blue-950 border-r border-blue-900 overflow-hidden">
              <div class="truncate font-extrabold">{{ dimensionHeaderLabel }}</div>
              <div class="font-mono text-[9.5px] text-cyan-200 font-normal">{{ monthLabel }}</div>
            </th>
            <th
              v-for="day in monthDays"
              :key="day.dateStr"
              @click="drillDownToDay(day.dateStr)"
              :title="`${day.dateStr} — ${t('clickDrillDayTooltip')}`"
              :class="[
                'px-0 py-1.5 text-center border-r border-blue-700/75 cursor-pointer transition overflow-hidden',
                day.isToday ? 'bg-sky-500 text-white hover:bg-sky-400' : day.isWeekend ? 'bg-indigo-700 text-amber-200 hover:bg-indigo-600' : 'hover:bg-blue-700'
              ]"
            >
              <div class="font-mono font-extrabold text-[10.5px] leading-none">{{ day.dayNum }}</div>
              <div class="text-[8.5px] text-blue-100 leading-none mt-0.5 truncate">{{ day.wdShort }}</div>
            </th>
            <th class="px-1 py-1.5 text-center bg-blue-950 border-l border-blue-900 text-[10px] font-bold overflow-hidden">
              {{ t('colMonthSum') }}
            </th>
          </tr>
        </thead>
        <tbody class="divide-y divide-slate-100">
          <tr v-for="row in entityRows" :key="row.id" class="hover:bg-slate-50/70 align-top">
            <td :class="['px-2 bg-white border-r border-slate-200 overflow-hidden', compactRows ? 'py-1' : 'py-1.5']">
              <div class="font-bold text-[11px] text-slate-900 truncate" :title="row.primaryTitle">{{ row.primaryTitle }}</div>
              <div v-if="!compactRows" class="text-[9.5px] text-slate-500 truncate" :title="row.subTitle">{{ row.subTitle }}</div>
            </td>

            <td
              v-for="day in monthDays"
              :key="day.dateStr"
              @click="openCreateFromCell(row, day.dateStr, 8)"
              @dragover.prevent="onDragOverCell(row.id, day.dateStr, -1)"
              @dragleave="onDragLeaveCell(row.id, day.dateStr, -1)"
              @drop.prevent="onDropOnWeekCell(row, day.dateStr)"
              :class="[
                'px-0.5 py-1 border-r border-slate-100/90 cursor-pointer space-y-0.5 overflow-hidden transition-colors',
                day.isToday ? 'bg-blue-50/35' : day.isWeekend ? 'bg-slate-50/80' : '',
                isCellDropHover(row.id, day.dateStr, -1) ? 'bg-emerald-500/20 ring-1 ring-inset ring-emerald-500' : 'hover:bg-blue-50/55'
              ]"
            >
              <div
                v-for="blk in getBlocks(row.id, day.dateStr)"
                :key="'mb-' + blk.id"
                @click.stop="removeResourceBlock(blk)"
                @mouseenter="showBlockTooltip($event, blk)"
                @mousemove="moveFloatingTooltip($event)"
                @mouseleave="hideFloatingTooltip"
                :class="['w-full px-0.5 py-0.5 rounded text-[8.5px] font-extrabold text-white text-center truncate leading-tight', blockColorBg(blk.block_type)]"
              >
                {{ blk.block_type === 'CUSTOMER_NOT_USING' ? '🔓' : '🔧' }}
              </div>

              <div
                v-for="tr in getTrips(row.id, day.dateStr).slice(0, compactRows ? 1 : 2)"
                :key="tr.id"
                draggable="true"
                @dragstart="onTripDragStart($event, tr)"
                @dragend="onTripDragEnd"
                @mouseenter="showTripTooltip($event, tr)"
                @mousemove="moveFloatingTooltip($event)"
                @mouseleave="hideFloatingTooltip"
                @click.stop="openInspectModal(tr)"
                :class="[
                  'w-full px-0.5 py-0.5 rounded text-white text-[8.5px] xl:text-[9px] font-mono font-extrabold text-center truncate leading-tight shadow-2xs cursor-grab active:cursor-grabbing hover:ring-1 hover:ring-slate-900',
                  tripColorBg(tr)
                ]"
              >
                {{ tr.is_backup_vehicle ? 'B•' : '' }}{{ fmtShortHour(tr.scheduled_start) }}
              </div>

              <button
                v-if="getTrips(row.id, day.dateStr).length > (compactRows ? 1 : 2)"
                type="button"
                @click.stop="drillDownToDay(day.dateStr)"
                @mouseenter="showOverflowTripsTooltip($event, day.dateStr, row.primaryTitle, getTrips(row.id, day.dateStr))"
                @mousemove="moveFloatingTooltip($event)"
                @mouseleave="hideFloatingTooltip"
                class="w-full px-0.5 py-0.5 rounded bg-slate-800 hover:bg-blue-700 text-white text-[8.5px] font-extrabold text-center leading-tight transition"
              >
                +{{ getTrips(row.id, day.dateStr).length - (compactRows ? 1 : 2) }}
              </button>
            </td>

            <td class="px-1 py-1.5 bg-slate-50/80 border-l border-slate-200 text-center align-middle overflow-hidden">
              <span
                :class="[
                  'inline-flex items-center justify-center min-w-[22px] px-1.5 py-0.5 rounded-full text-[10px] font-extrabold',
                  getRowMonthTripCount(row.id) > 0 ? 'bg-blue-100 text-blue-800' : 'bg-slate-100 text-slate-400'
                ]"
              >
                {{ getRowMonthTripCount(row.id) }}
              </span>
            </td>
          </tr>
        </tbody>
      </table>

      <!-- ===================================================================== -->
      <!-- VIEW D2: MONTH 7-COLUMN CALENDAR GRID (MON -> SUN, ZERO H-SCROLL!)    -->
      <!-- ===================================================================== -->
      <div v-else class="w-full min-w-[660px] lg:min-w-0">
        <div class="grid grid-cols-7 bg-blue-950 text-white sticky top-0 z-30 border-b border-blue-700">
          <div
            v-for="(wdName, wIdx) in weekHeaderLabels"
            :key="wIdx"
            :class="[
              'py-2 px-2 text-center text-xs font-extrabold border-r border-blue-700 last:border-r-0',
              wIdx >= 5 ? 'text-amber-200 bg-indigo-700/80' : 'text-blue-50'
            ]"
          >
            {{ wdName }}
          </div>
        </div>

        <div class="grid grid-cols-7 w-full divide-x divide-y divide-slate-200/80 border-b border-slate-200">
          <div
            v-for="cell in monthCalendarCells"
            :key="cell.dateStr"
            @click="openCreateOnDate(cell.dateStr, 8)"
            @dragover.prevent="onDragOverCell('MONTH_GRID', cell.dateStr, -1)"
            @dragleave="onDragLeaveCell('MONTH_GRID', cell.dateStr, -1)"
            @drop.prevent="onDropOnMonthGridDate(cell.dateStr)"
            :class="[
              'min-h-[118px] xl:min-h-[132px] p-1.5 flex flex-col gap-1 cursor-pointer transition-colors overflow-hidden group',
              !cell.inCurrentMonth ? 'bg-slate-50/90 opacity-60' : cell.isWeekend ? 'bg-slate-50/45' : 'bg-white',
              cell.isToday ? 'ring-2 ring-inset ring-blue-600 bg-blue-50/20' : '',
              isCellDropHover('MONTH_GRID', cell.dateStr, -1) ? 'bg-emerald-500/15 ring-2 ring-inset ring-emerald-500' : 'hover:bg-blue-50/35'
            ]"
          >
            <div class="flex items-center justify-between gap-1">
              <button
                type="button"
                @click.stop="drillDownToDay(cell.dateStr)"
                :title="t('clickDrillDayTooltip')"
                :class="[
                  'px-1.5 py-0.5 rounded-lg font-mono text-[11px] font-extrabold transition',
                  cell.isToday
                    ? 'bg-blue-800 text-white shadow-2xs'
                    : 'text-slate-700 hover:bg-slate-200/80'
                ]"
              >
                {{ cell.dayNum === 1 ? cell.dateStr.slice(5) : cell.dayNum }}
              </button>

              <div class="flex items-center gap-1">
                <span
                  v-if="getMonthGridTrips(cell.dateStr).length > 0"
                  class="px-1.5 py-0.2 rounded-full bg-slate-100 text-slate-600 text-[9.5px] font-bold"
                >
                  {{ getMonthGridTrips(cell.dateStr).length }}
                </span>
                <span class="opacity-0 group-hover:opacity-100 text-blue-800 font-extrabold text-xs px-1">+</span>
              </div>
            </div>

            <div
              v-for="tr in getMonthGridTrips(cell.dateStr).slice(0, 3)"
              :key="tr.id"
              draggable="true"
              @dragstart="onTripDragStart($event, tr)"
              @dragend="onTripDragEnd"
              @mouseenter="showTripTooltip($event, tr)"
              @mousemove="moveFloatingTooltip($event)"
              @mouseleave="hideFloatingTooltip"
              @click.stop="openInspectModal(tr)"
              :class="[
                'w-full min-w-0 px-1.5 py-1 rounded-lg text-white text-[10px] shadow-2xs cursor-grab active:cursor-grabbing hover:ring-2 hover:ring-slate-900 transition overflow-hidden',
                tripColorBg(tr)
              ]"
            >
              <div class="flex items-center justify-between gap-1 font-mono text-[9.5px] font-extrabold">
                <span class="truncate">{{ fmtTime(tr.scheduled_start) }} • {{ tr.vehicle_plate || '?' }}</span>
                <span v-if="tr.is_backup_vehicle || tr.is_backup_driver" class="shrink-0 flex items-center gap-0.5">
                  <span v-if="tr.is_backup_vehicle" class="bg-white text-slate-900 px-1 rounded text-[8px]">BU</span>
                  <span v-if="tr.is_backup_driver" class="bg-amber-200 text-amber-950 px-1 rounded text-[8px] font-black">
                    {{ locale === 'ja' ? '代務' : locale === 'en' ? 'Sub' : 'Thay TX' }}
                  </span>
                </span>
              </div>
              <div class="font-semibold truncate leading-tight mt-0.5">
                {{ tr.title }}
              </div>
            </div>

            <button
              v-if="getMonthGridTrips(cell.dateStr).length > 3"
              type="button"
              @click.stop="drillDownToDay(cell.dateStr)"
              @mouseenter="showOverflowTripsTooltip($event, cell.dateStr, cell.dateStr, getMonthGridTrips(cell.dateStr))"
              @mousemove="moveFloatingTooltip($event)"
              @mouseleave="hideFloatingTooltip"
              class="w-full py-0.5 px-1.5 rounded-md bg-slate-100 hover:bg-blue-100 text-slate-700 hover:text-blue-800 text-[10px] font-bold text-left truncate transition"
            >
              {{ t('moreTripsDrillBtn', { count: getMonthGridTrips(cell.dateStr).length - 3 }) }}
            </button>
          </div>
        </div>
      </div>

      <!-- Progressive 30-Record Infinite-Scroll Footer inside Matrix -->
      <div
        v-if="entityRows.length > 0 && !(period === 'MONTH' && monthLayout === 'GRID')"
        class="sticky left-0 px-4 py-2.5 bg-slate-50/95 border-t border-slate-200 flex items-center justify-between text-xs"
      >
        <div class="text-slate-600">
          {{ t('showingRecords', { shown: entityRows.length, total: entityTotal }) }}
        </div>
        <button
          v-if="entityHasMore"
          type="button"
          @click="loadMoreEntities"
          :disabled="entityLoadingMore"
          class="px-3.5 py-1.5 rounded-xl bg-white hover:bg-blue-50 border border-slate-200 text-blue-700 font-semibold shadow-2xs transition flex items-center gap-1.5"
        >
          <Loader2 v-if="entityLoadingMore" class="w-3.5 h-3.5 animate-spin" />
          <span>{{ entityLoadingMore ? t('loadingMoreRows', { limit: 30 }) : t('loadMoreRowsBtn', { limit: 30 }) }}</span>
        </button>
        <span v-else class="text-[11px] font-semibold text-emerald-600">{{ t('allLoaded') }}</span>
      </div>
    </div>

    <!-- ========================================================================= -->
    <!-- 1. CREATE / EDIT DISPATCH — RIGHT FULL-HEIGHT SLIDE-OVER DRAWER           -->
    <!-- ========================================================================= -->
    <Transition name="drawer-fade">
      <div v-if="showCreate" @click.self="showCreate = false" class="fixed inset-0 bg-slate-950/35 backdrop-blur-[2px] z-50 flex justify-end select-text">
        <form
          @submit.prevent="submitTripForm"
          novalidate
          class="w-full max-w-[660px] h-[100dvh] bg-slate-100/85 border-l border-slate-200 shadow-2xl flex flex-col text-xs animate-slide-in-right"
        >
          <div class="px-4 py-3 bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 text-white flex items-center justify-between shrink-0">
            <div class="flex items-center gap-2.5 min-w-0">
              <span class="px-2 py-0.5 rounded-md bg-white/15 border border-white/20 text-[10px] uppercase tracking-wider text-cyan-100 font-extrabold shrink-0">
                {{ t('drawerDispatchBadge') }}
              </span>
              <h3 class="text-sm font-extrabold text-white truncate">
                {{ editingTripId ? t('drawerEditTripTitle') : t('drawerCreateTripTitle') }}
              </h3>
            </div>
            <button
              type="button"
              @click="showCreate = false"
              class="w-7 h-7 rounded-lg bg-white/15 hover:bg-white/25 border border-white/25 text-white font-bold flex items-center justify-center transition shrink-0"
            >
              ✕
            </button>
          </div>

          <div class="flex-1 overflow-y-auto p-3.5 space-y-2.5">
            <div v-if="formError" class="p-2.5 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 font-semibold text-xs">
              ⚠️ {{ formError }}
            </div>

            <!-- BOX 1: BASIC TRIP DETAILS -->
            <div class="rounded-xl bg-white border border-slate-200/95 shadow-2xs p-3 space-y-2.5">
              <div class="flex items-center justify-between gap-2 pb-1.5 border-b border-slate-100">
                <div class="flex items-center gap-1.5">
                  <span class="w-4 h-4 rounded-full bg-blue-100 text-blue-700 font-extrabold text-[10px] inline-flex items-center justify-center shrink-0">1</span>
                  <span class="text-xs font-extrabold text-slate-800">
                    {{ locale === 'ja' ? '基本運行情報' : locale === 'en' ? 'Trip Information' : 'Thông tin chuyến đi' }}
                  </span>
                </div>

                <!-- Compact Inline Hold Switch -->
                <button
                  type="button"
                  role="switch"
                  :aria-checked="form.is_hold_keep"
                  @click="form.is_hold_keep = !form.is_hold_keep"
                  :class="[
                    'inline-flex items-center gap-2 px-2.5 py-1 rounded-full border text-[11px] font-bold transition',
                    form.is_hold_keep
                      ? 'bg-amber-50 border-amber-300 text-amber-900'
                      : 'bg-slate-50 border-slate-200 text-slate-600 hover:border-slate-300'
                  ]"
                >
                  <span>{{ t('fieldKeepTemp') }}</span>
                  <span
                    :class="[
                      'relative inline-flex h-4 w-7 shrink-0 rounded-full transition-colors duration-200',
                      form.is_hold_keep ? 'bg-amber-500' : 'bg-slate-300'
                    ]"
                  >
                    <span
                      :class="[
                        'pointer-events-none inline-block h-3 w-3 transform rounded-full bg-white shadow-sm transition duration-200 mt-0.5',
                        form.is_hold_keep ? 'translate-x-3.5' : 'translate-x-0.5'
                      ]"
                    />
                  </span>
                </button>
              </div>

              <div class="grid grid-cols-1 sm:grid-cols-12 gap-2.5">
                <div class="sm:col-span-7">
                  <UiField compact :label="t('fieldTripTitle')" required :error="tripFv.errorOf('title')">
                    <input
                      v-model="form.title"
                      @focusout="tripFv.touch('title')"
                      @keydown.enter="tripFv.onEnter('title', $event, submitTripForm)"
                      :placeholder="t('fieldTripTitlePlaceholder')"
                      :class="['ui-input-sm', tripFv.hasError('title') ? 'ui-input-error' : '']"
                    />
                  </UiField>
                </div>

                <div class="sm:col-span-5">
                  <UiField compact :label="t('fieldCustomerGroup')" required :error="tripFv.errorOf('trip_category')">
                    <UiSelect
                      compact
                      v-model="form.trip_category"
                      :options="tripCategoryOptions"
                      :invalid="tripFv.hasError('trip_category')"
                      @change="tripFv.touch('trip_category')"
                      @blur="tripFv.touch('trip_category')"
                    />
                  </UiField>
                </div>
              </div>

              <div class="grid grid-cols-1 sm:grid-cols-12 gap-2.5">
                <div class="sm:col-span-6">
                  <UiField compact :label="t('fieldBookingCode')">
                    <input
                      v-model="form.booking_code"
                      :placeholder="t('fieldBookingPlaceholder')"
                      class="ui-input-sm font-mono"
                    />
                  </UiField>
                </div>

                <div class="sm:col-span-6">
                  <UiField compact :label="t('fieldReqLang')">
                    <UiSelect compact v-model="form.required_language" :options="reqLangOptions" />
                  </UiField>
                </div>
              </div>
            </div>

            <!-- BOX 2: TIME WINDOW & RECURRENCE -->
            <DispatchTimeRecurrencePicker
              v-model:start-local="form.startLocal"
              v-model:end-local="form.endLocal"
              v-model:recurrence-freq="form.recurrence_freq"
              v-model:days-of-week="form.days_of_week"
              v-model:until-date="form.until_date"
              v-model:skip-holidays="form.skip_holidays"
              v-model:skip-conflicts="form.skip_conflicts"
            >
              <template #conflict-banner>
                <div v-if="recLoading" class="text-[11px] text-slate-500 flex items-center gap-1.5 pt-0.5">
                  <Loader2 class="w-3.5 h-3.5 animate-spin text-blue-800" />
                  <span>{{ t('smartSlotCheckLoading') }}</span>
                </div>
                <div
                  v-else-if="effectiveConflictMessage"
                  class="px-2.5 py-1.5 rounded-lg bg-rose-50 border border-rose-200 text-rose-700 font-semibold text-[11px] flex items-center gap-1.5"
                >
                  <span>⛔</span>
                  <span>{{ effectiveConflictMessage }}</span>
                </div>
                <div
                  v-else-if="form.vehicle_id || form.driver_id || form.primary_passenger_id"
                  class="px-2.5 py-1.5 rounded-lg bg-emerald-50/85 border border-emerald-200 text-emerald-800 font-semibold text-[11px] flex items-center gap-1.5"
                >
                  <span>✓</span>
                  <span>{{ t('smartSlotAllClear') }}</span>
                </div>
              </template>
            </DispatchTimeRecurrencePicker>

            <!-- BOX 3: VEHICLE, DRIVER & CUSTOMER ASSIGNMENT -->
            <div class="rounded-xl bg-white border border-slate-200/95 shadow-2xs p-3 space-y-2.5">
              <div class="flex flex-wrap items-center justify-between gap-2 pb-1.5 border-b border-slate-100">
                <div class="flex items-center gap-1.5">
                  <span class="w-4 h-4 rounded-full bg-blue-100 text-blue-700 font-extrabold text-[10px] inline-flex items-center justify-center shrink-0">3</span>
                  <span class="text-xs font-extrabold text-slate-800">
                    {{ locale === 'ja' ? '車両・運転手・顧客' : locale === 'en' ? 'Vehicle, Driver & Customer' : 'Xe, Lái xe & Khách hàng' }}
                  </span>
                </div>

                <button
                  type="button"
                  @click="showSmartRecs = !showSmartRecs"
                  :class="[
                    'px-2.5 py-1 rounded-lg border text-[10.5px] font-bold inline-flex items-center gap-1 transition',
                    showSmartRecs
                      ? 'bg-blue-800 text-white border-blue-800'
                      : 'bg-blue-50 hover:bg-blue-100 text-blue-700 border-blue-200'
                  ]"
                >
                  <Sparkles class="w-3 h-3" />
                  <span>
                    {{
                      locale === 'ja'
                        ? `空き車両提案 (${recData.available_vehicles.length})`
                        : locale === 'en'
                        ? `Quick Suggest (${recData.available_vehicles.length})`
                        : `Gợi ý xe trống (${recData.available_vehicles.length})`
                    }}
                  </span>
                </button>
              </div>

              <!-- Vehicle & Driver Pickers -->
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <UiField compact :label="t('fieldPickVehicle')">
                  <AsyncSelect
                    compact
                    v-model="form.vehicle_id"
                    endpoint="/masters/vehicles"
                    :limit="30"
                    :placeholder="t('fieldPickVehiclePh')"
                    :empty-option-label="t('fieldPickVehicleEmpty')"
                    :initial-label="formLabels.vehicle"
                    :format-item="formatVehicleOption"
                    @select="onVehicleSelected"
                  />
                </UiField>

                <UiField compact :label="t('fieldPickDriver')">
                  <AsyncSelect
                    compact
                    v-model="form.driver_id"
                    endpoint="/masters/drivers"
                    value-key="user_id"
                    :limit="30"
                    :placeholder="t('fieldPickDriverPh')"
                    :empty-option-label="t('fieldPickDriverEmpty')"
                    :initial-label="formLabels.driver"
                    :format-item="formatDriverOption"
                    @select="onDriverSelected"
                  />
                </UiField>
              </div>

              <!-- Fixed Driver Default / Driver Substitution ("Thay lái xe") Banner -->
              <div v-if="form.vehicle_id && form.vehicle_fixed_driver_id">
                <div
                  v-if="isDriverSubstituted"
                  class="p-2.5 rounded-lg bg-amber-50 border border-amber-300 text-amber-950 space-y-1.5"
                >
                  <div class="flex flex-wrap items-center justify-between gap-2">
                    <div class="text-[11px] font-extrabold flex items-center gap-1.5">
                      <span>🔄</span>
                      <span>
                        {{
                          locale === 'ja'
                            ? '運転手変更（代務）'
                            : locale === 'en'
                            ? 'Driver Substitution'
                            : 'Đang đánh dấu: Thay lái xe'
                        }}
                      </span>
                      <span class="font-normal text-amber-900/90">
                        ({{ locale === 'ja' ? '固定' : locale === 'en' ? 'Fixed' : 'Mặc định' }}: {{ form.vehicle_fixed_driver_name || '—' }})
                      </span>
                    </div>
                    <button
                      type="button"
                      @click="restoreDefaultVehicleDriver"
                      class="px-2 py-0.5 rounded-md bg-white hover:bg-amber-100 border border-amber-300 text-[10.5px] font-bold text-amber-900 transition"
                    >
                      ↩
                      {{
                        locale === 'ja'
                          ? '専属に戻す'
                          : locale === 'en'
                          ? 'Restore fixed'
                          : 'Lấy lại mặc định'
                      }}
                    </button>
                  </div>
                  <input
                    v-model="form.backup_reason"
                    type="text"
                    :placeholder="
                      locale === 'ja'
                        ? '代務理由（任意：休暇、重複シフトなど）'
                        : locale === 'en'
                        ? 'Substitution reason (optional: on leave, overlap...)'
                        : 'Lý do thay lái xe (tùy chọn: nghỉ phép, trùng lịch...)'
                    "
                    class="ui-input-sm !border-amber-300"
                  />
                </div>
                <div
                  v-else-if="form.driver_id === form.vehicle_fixed_driver_id"
                  class="px-2.5 py-1.5 rounded-lg bg-emerald-50 border border-emerald-200 text-emerald-900 text-[11px] font-semibold flex items-center justify-between gap-2"
                >
                  <span>
                    ✓
                    {{
                      locale === 'ja'
                        ? `固定運転手をセット済み: ${form.vehicle_fixed_driver_name || ''}`
                        : locale === 'en'
                        ? `Default fixed driver: ${form.vehicle_fixed_driver_name || ''}`
                        : `Đúng lái xe cố định của xe: ${form.vehicle_fixed_driver_name || ''}`
                    }}
                  </span>
                </div>
                <div
                  v-else
                  class="px-2.5 py-1.5 rounded-lg bg-slate-50 border border-slate-200 text-slate-700 text-[11px] font-medium flex flex-wrap items-center justify-between gap-2"
                >
                  <span>
                    {{
                      locale === 'ja'
                        ? `固定運転手: ${form.vehicle_fixed_driver_name || '—'}`
                        : locale === 'en'
                        ? `Fixed driver: ${form.vehicle_fixed_driver_name || '—'}`
                        : `Lái xe mặc định của xe: ${form.vehicle_fixed_driver_name || '—'}`
                    }}
                  </span>
                  <button
                    type="button"
                    @click="restoreDefaultVehicleDriver"
                    class="px-2 py-0.5 rounded-md bg-white hover:bg-slate-100 border border-slate-300 text-[10.5px] font-bold text-slate-800 transition"
                  >
                    👨‍✈️
                    {{
                      locale === 'ja'
                        ? '固定を適用'
                        : locale === 'en'
                        ? 'Use default'
                        : 'Lấy lái xe mặc định'
                    }}
                  </button>
                </div>
              </div>

              <!-- Compact Selected Vehicle Day Schedule & Free Slots -->
              <div
                v-if="form.vehicle_id && (recData.vehicle_day_slots.length || recData.suggested_free_slots.length)"
                class="px-2.5 py-2 rounded-lg bg-violet-50/70 border border-violet-200/80 space-y-1.5"
              >
                <div class="flex items-center justify-between gap-2 text-[10.5px] font-bold text-violet-950">
                  <span>🗓️ {{ t('vehDayTimelineTitle') }}</span>
                  <span class="font-mono text-violet-700">{{ form.startLocal.slice(0, 10) }}</span>
                </div>
                <div v-if="recData.vehicle_day_slots.length" class="flex flex-wrap gap-1">
                  <span
                    v-for="(sl, idx) in recData.vehicle_day_slots"
                    :key="idx"
                    class="px-1.5 py-0.5 rounded bg-white border border-violet-200 text-[10px] font-medium text-slate-700"
                  >
                    <b class="font-mono text-violet-800">{{ fmtTime(sl.start_time) }}–{{ fmtTime(sl.end_time) }}</b>
                    • {{ sl.label }}
                  </span>
                </div>
                <div v-if="recData.suggested_free_slots.length" class="flex flex-wrap items-center gap-1">
                  <span class="text-[10px] text-violet-800 font-semibold mr-0.5">{{ locale === 'ja' ? '空き:' : locale === 'en' ? 'Free:' : 'Giờ trống:' }}</span>
                  <button
                    v-for="fs in recData.suggested_free_slots"
                    :key="fs.label"
                    type="button"
                    @click="form.startLocal = fs.start_local; form.endLocal = fs.end_local"
                    :class="[
                      'px-2 py-0.5 rounded font-mono text-[10px] font-bold border transition',
                      form.startLocal === fs.start_local && form.endLocal === fs.end_local
                        ? 'bg-violet-700 text-white border-violet-700'
                        : 'bg-white hover:bg-emerald-50 text-emerald-700 border-emerald-200'
                    ]"
                  >
                    + {{ fs.label }}
                  </button>
                </div>
              </div>

              <!-- Collapsible Smart Recommendations -->
              <div v-if="showSmartRecs" class="p-2.5 rounded-lg bg-blue-50/60 border border-blue-200/80 space-y-2">
                <div v-if="!recLoading && recData.available_vehicles.length === 0" class="text-[11px] text-amber-800 font-medium">
                  {{ t('smartNoVehicles') }}
                </div>
                <div v-else class="grid grid-cols-1 sm:grid-cols-2 gap-1.5">
                  <button
                    v-for="rv in recData.available_vehicles.slice(0, 4)"
                    :key="rv.id"
                    type="button"
                    @click="pickRecommendedPair(rv)"
                    :class="[
                      'p-2 rounded-lg border text-left transition flex flex-col gap-0.5',
                      form.vehicle_id === rv.id
                        ? 'bg-blue-800 text-white border-blue-700 shadow-xs'
                        : 'bg-white hover:border-blue-400 border-slate-200/90 text-slate-800'
                    ]"
                  >
                    <div class="flex items-center justify-between gap-1">
                      <span class="font-mono font-extrabold text-[11px]">{{ rv.plate_number }} ({{ rv.seat_capacity }}c)</span>
                      <span
                        v-if="rv.released_by_customer"
                        class="px-1 py-0.2 rounded bg-cyan-500 text-white text-[9px] font-bold"
                      >
                        {{ t('smartReleasedTag') }}
                      </span>
                      <span
                        v-else
                        :class="[
                          'px-1 py-0.2 rounded text-[9px] font-bold',
                          form.vehicle_id === rv.id ? 'bg-white/20 text-white' : 'bg-slate-100 text-slate-700'
                        ]"
                      >
                        {{ te(rv.vehicle_category) }}
                      </span>
                    </div>
                    <div :class="['text-[10px] truncate', form.vehicle_id === rv.id ? 'text-blue-100' : 'text-slate-500']">
                      {{ rv.brand }} {{ rv.model }} •
                      <span v-if="rv.fixed_driver_name" class="font-semibold">
                        👨‍✈️ {{ rv.fixed_driver_name }}
                      </span>
                    </div>
                  </button>
                </div>

                <div v-if="recData.available_drivers.length" class="flex flex-wrap items-center gap-1 pt-0.5">
                  <span class="text-[10px] font-bold text-blue-900 mr-0.5">{{ locale === 'ja' ? '空き運転手:' : locale === 'en' ? 'Free drivers:' : 'Tài xế rảnh:' }}</span>
                  <button
                    v-for="rd in recData.available_drivers.slice(0, 5)"
                    :key="rd.user_id"
                    type="button"
                    @click="pickRecommendedDriver(rd)"
                    :class="[
                      'px-2 py-0.5 rounded-md border text-[10px] font-semibold transition',
                      form.driver_id === rd.user_id
                        ? 'bg-emerald-600 text-white border-emerald-700'
                        : 'bg-white hover:bg-emerald-50 text-slate-700 border-slate-200'
                    ]"
                  >
                    👨‍✈️ {{ rd.full_name }} ({{ rd.license_class }})
                  </button>
                </div>
              </div>

              <!-- Customer & Contact Phone -->
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2.5 pt-2 border-t border-slate-100">
                <UiField compact :label="t('fieldPickCustomer')">
                  <AsyncSelect
                    compact
                    v-model="form.primary_passenger_id"
                    endpoint="/masters/customers"
                    value-key="user_id"
                    :limit="30"
                    :placeholder="t('fieldPickCustomerPh')"
                    :empty-option-label="t('fieldPickCustomerEmpty')"
                    :initial-label="formLabels.customer"
                    :format-item="formatCustomerOption"
                    @select="onCustomerSelected"
                  />
                </UiField>

                <UiField compact :label="t('fieldContactPhone')" :error="tripFv.errorOf('passenger_contact_phone')">
                  <input
                    v-model="form.passenger_contact_phone"
                    @focusout="tripFv.touch('passenger_contact_phone')"
                    @keydown.enter="tripFv.onEnter('passenger_contact_phone', $event, submitTripForm)"
                    :placeholder="t('fieldContactPhonePh')"
                    :class="['ui-input-sm font-mono', tripFv.hasError('passenger_contact_phone') ? 'ui-input-error' : '']"
                  />
                </UiField>
              </div>
            </div>

            <!-- BOX 4: PICKUP & DROPOFF LOCATIONS -->
            <div class="rounded-xl bg-white border border-slate-200/95 shadow-2xs p-3 space-y-2.5">
              <div class="flex items-center gap-1.5 pb-1.5 border-b border-slate-100">
                <span class="w-4 h-4 rounded-full bg-blue-100 text-blue-700 font-extrabold text-[10px] inline-flex items-center justify-center shrink-0">4</span>
                <span class="text-xs font-extrabold text-slate-800">
                  {{ locale === 'ja' ? '乗降場所・ルート' : locale === 'en' ? 'Pickup & Dropoff' : 'Điểm đón & Điểm trả' }}
                </span>
              </div>

              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <UiField compact :label="t('fieldPickupAddr')" required :error="tripFv.errorOf('pickup_address')">
                  <div class="space-y-1">
                    <AsyncSelect
                      :model-value="''"
                      endpoint="/masters/locations"
                      :limit="30"
                      compact
                      :clearable="false"
                      :placeholder="t('quickPickLocationPh')"
                      :format-item="formatLocationOption"
                      @select="(loc) => { if (loc) { form.pickup_address = `${locNameByLocale(loc)} (${loc.address})`; form.pickup_lat = loc.lat; form.pickup_lng = loc.lng; tripFv.touch('pickup_address') } }"
                    />
                    <input
                      v-model="form.pickup_address"
                      @input="form.pickup_lat = null; form.pickup_lng = null"
                      @focusout="tripFv.touch('pickup_address')"
                      @keydown.enter="tripFv.onEnter('pickup_address', $event, submitTripForm)"
                      :placeholder="t('enterPickupPh')"
                      :class="['ui-input-sm', tripFv.hasError('pickup_address') ? 'ui-input-error' : '']"
                    />
                  </div>
                </UiField>

                <UiField compact :label="t('fieldDropoffAddr')" required :error="tripFv.errorOf('dropoff_address')">
                  <div class="space-y-1">
                    <AsyncSelect
                      :model-value="''"
                      endpoint="/masters/locations"
                      :limit="30"
                      compact
                      :clearable="false"
                      :placeholder="t('quickPickLocationPh')"
                      :format-item="formatLocationOption"
                      @select="(loc) => { if (loc) { form.dropoff_address = `${locNameByLocale(loc)} (${loc.address})`; form.dropoff_lat = loc.lat; form.dropoff_lng = loc.lng; tripFv.touch('dropoff_address') } }"
                    />
                    <input
                      v-model="form.dropoff_address"
                      @input="form.dropoff_lat = null; form.dropoff_lng = null"
                      @focusout="tripFv.touch('dropoff_address')"
                      @keydown.enter="tripFv.onEnter('dropoff_address', $event, submitTripForm)"
                      :placeholder="t('enterDropoffPh')"
                      :class="['ui-input-sm', tripFv.hasError('dropoff_address') ? 'ui-input-error' : '']"
                    />
                  </div>
                </UiField>
              </div>
            </div>

            <!-- BOX 5: OPTIONAL ACCORDIONS (VIP/NOTES & MULTI-STOP WAYPOINTS) -->
            <div class="space-y-2">
              <!-- VIP Guest / Airport Flight & Dispatcher Notes -->
              <div class="rounded-xl bg-white border border-slate-200/95 shadow-2xs overflow-hidden">
                <button
                  type="button"
                  @click="showVipSection = !showVipSection"
                  class="w-full px-3 py-2 bg-white hover:bg-slate-50 flex items-center justify-between font-bold text-slate-700 transition"
                >
                  <span class="flex items-center gap-1.5 text-[11.5px]">
                    <span>✈️</span>
                    <span>{{ t('secVipGuestOpt') }}</span>
                  </span>
                  <span class="text-[10px] text-slate-400">{{ showVipSection ? '▲' : '▼' }}</span>
                </button>

                <div v-if="showVipSection" class="p-3 space-y-2 bg-slate-50/40 border-t border-slate-100">
                  <div class="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                    <UiField compact :label="t('fieldGuestName')">
                      <input v-model="form.guest_name" class="ui-input-sm" />
                    </UiField>
                    <UiField compact :label="t('fieldGuestCompany')">
                      <input v-model="form.guest_company" class="ui-input-sm" />
                    </UiField>
                    <UiField compact :label="locale === 'ja' ? 'ゲスト連絡先' : locale === 'en' ? 'Guest Phone' : 'SĐT Khách VIP'" :error="tripFv.errorOf('guest_phone')">
                      <input
                        v-model="form.guest_phone"
                        @focusout="tripFv.touch('guest_phone')"
                        @keydown.enter="tripFv.onEnter('guest_phone', $event, submitTripForm)"
                        placeholder="+81-90-1234-5678 / 090..."
                        :class="['ui-input-sm font-mono', tripFv.hasError('guest_phone') ? 'ui-input-error' : '']"
                      />
                    </UiField>
                    <UiField compact :label="locale === 'ja' ? '確認メール宛先 [M]' : locale === 'en' ? 'Confirm Email [M]' : 'Email gửi xác nhận [M]'" :error="tripFv.errorOf('guest_email')">
                      <input
                        v-model="form.guest_email"
                        type="email"
                        @focusout="tripFv.touch('guest_email')"
                        placeholder="guest@company.com"
                        :class="['ui-input-sm', tripFv.hasError('guest_email') ? 'ui-input-error' : '']"
                      />
                    </UiField>
                    <UiField compact :label="locale === 'ja' ? 'メール言語 [M]' : locale === 'en' ? 'Email Language' : 'Ngôn ngữ Email [M]'">
                      <select v-model="form.guest_lang" class="ui-input-sm">
                        <option value="">{{ locale === 'ja' ? '自動 (VI)' : locale === 'en' ? 'Auto (VI)' : 'Mặc định (VI)' }}</option>
                        <option value="vi">🇻🇳 Tiếng Việt (VI)</option>
                        <option value="ja">🇯🇵 日本語 (JA)</option>
                        <option value="en">🇺🇸 English (EN)</option>
                      </select>
                    </UiField>
                    <UiField compact :label="locale === 'ja' ? '車両設備要望' : locale === 'en' ? 'Vehicle Equipment' : 'Trang bị trên xe'">
                      <input v-model="form.required_equipment" placeholder="VD: Loa mic, Ghế VIP..." class="ui-input-sm" />
                    </UiField>
                    <UiField compact :label="t('fieldFlightCode')">
                      <input v-model="form.flight_code" placeholder="VN214 / NH897" class="ui-input-sm font-mono" />
                    </UiField>
                    <UiField compact :label="t('fieldWelcomeSign')">
                      <input v-model="form.welcome_sign_text" class="ui-input-sm" />
                    </UiField>
                  </div>

                  <UiField compact :label="t('fieldTripNotes')">
                    <textarea
                      v-model="form.notes"
                      rows="2"
                      :placeholder="t('phTripNotes')"
                      class="w-full px-2.5 py-1.5 rounded-lg border border-slate-200/95 bg-white text-xs text-slate-900 placeholder-slate-400 outline-none focus:border-blue-800 focus:ring-4 focus:ring-blue-500/12"
                    ></textarea>
                  </UiField>
                </div>
              </div>

              <!-- Collapsible Multi-Stop Itinerary Builder -->
              <div class="rounded-xl bg-white border border-slate-200/95 shadow-2xs overflow-hidden">
                <div class="px-3 py-2 flex items-center justify-between gap-2">
                  <button
                    type="button"
                    @click="showStopsSection = !showStopsSection"
                    class="flex items-center gap-1.5 font-bold text-[11.5px] text-slate-700 hover:text-slate-900 transition"
                  >
                    <span>🗺️</span>
                    <span>{{ t('itineraryBuilderTitle') }}</span>
                    <span
                      v-if="form.stops.length"
                      class="px-1.5 py-0.2 rounded-full bg-blue-100 text-blue-700 text-[10px] font-extrabold"
                    >
                      {{ form.stops.length }}
                    </span>
                  </button>

                  <div class="flex items-center gap-2">
                    <button
                      type="button"
                      @click="showStopsSection = true; addStopRow()"
                      class="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 border border-blue-200 text-[10.5px] font-bold inline-flex items-center gap-1 transition"
                    >
                      <Plus class="w-3 h-3" />
                      <span>{{ t('addStopBtn') }}</span>
                    </button>
                    <button
                      type="button"
                      @click="showStopsSection = !showStopsSection"
                      class="text-[10px] text-slate-400 px-1"
                    >
                      {{ showStopsSection ? '▲' : '▼' }}
                    </button>
                  </div>
                </div>

                <div v-if="showStopsSection && form.stops.length" class="p-3 pt-2 bg-slate-50/40 border-t border-slate-100 space-y-2">
                  <div v-for="(st, idx) in form.stops" :key="idx" class="space-y-1.5 p-2 rounded-lg bg-white border border-slate-200">
                    <div class="flex items-center gap-1.5">
                      <input v-model="st.time" placeholder="08:30" class="ui-input-sm !w-20 font-mono" />
                      <input v-model="st.location" :placeholder="t('stopLocationPh')" class="ui-input-sm flex-1" />
                      <button type="button" @click="form.stops.splice(idx, 1)" class="text-rose-600 font-bold px-1.5 hover:bg-rose-50 rounded">✕</button>
                    </div>
                    <input v-model="st.map_url" :placeholder="t('stopMapUrlPh')" class="ui-input-sm !h-7 text-[11px]" />
                  </div>
                </div>
              </div>
            </div>

          </div>

          <div class="px-4 py-2.5 bg-white border-t border-slate-200 flex items-center justify-between gap-2 shrink-0">
            <div class="flex items-center gap-2">
              <button
                type="button"
                :disabled="submitting"
                @click="showCreate = false"
                class="ui-btn-secondary !h-9"
              >
                <X class="w-3.5 h-3.5" />
                <span>{{ t('closeBtn') }}</span>
              </button>
              <button
                v-if="editingTripObj"
                type="button"
                :disabled="submitting"
                @click="promptDeleteTrip(editingTripObj)"
                class="ui-btn-danger !h-9 inline-flex items-center gap-1.5"
              >
                <Trash2 class="w-3.5 h-3.5" />
                <span>{{ t('deleteTripBtn') }}</span>
              </button>
            </div>
            <button
              type="submit"
              :disabled="submitting || Boolean(effectiveConflictMessage)"
              class="flex-1 ui-btn-primary !h-9 disabled:opacity-50"
            >
              <Loader2 v-if="submitting" class="w-4 h-4 animate-spin" />
              <Save v-else class="w-4 h-4" />
              <span>{{ submitting ? t('savingBtn') : editingTripId ? t('saveUpdateTripBtn') : t('saveNewTripBtn') }}</span>
            </button>
          </div>
        </form>
      </div>
    </Transition>

    <!-- ========================================================================= -->
    <!-- 2. RESOURCE BLOCK — RIGHT FULL-HEIGHT SLIDE-OVER DRAWER                   -->
    <!-- ========================================================================= -->
    <Transition name="drawer-fade">
      <div v-if="showBlockModal" @click.self="showBlockModal = false" class="fixed inset-0 bg-slate-950/35 backdrop-blur-[2px] z-50 flex justify-end select-text">
        <form
          @submit.prevent="submitResourceBlock"
          novalidate
          class="w-full max-w-md h-screen bg-white border-l border-slate-200 shadow-2xl flex flex-col text-xs animate-slide-in-right"
        >
          <div class="px-5 py-4 bg-gradient-to-r from-amber-600 to-orange-600 text-white flex items-center justify-between shrink-0">
            <div>
              <div class="text-[10px] uppercase tracking-wider text-amber-100 font-extrabold">{{ t('blockDrawerBadge') }}</div>
              <h3 class="text-sm font-extrabold text-white mt-0.5">{{ t('blockDrawerTitle') }}</h3>
            </div>
            <button
              type="button"
              @click="showBlockModal = false"
              class="w-8 h-8 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white font-bold flex items-center justify-center"
            >
              ✕
            </button>
          </div>

          <div class="flex-1 overflow-y-auto p-5 space-y-4">
            <UiField :label="t('blockTypeLabel')" required :error="blockFv.errorOf('block_type')">
              <UiSelect
                v-model="blockForm.block_type"
                :options="blockTypeOptions"
                :invalid="blockFv.hasError('block_type')"
                @change="blockFv.touch('block_type')"
                @blur="blockFv.touch('block_type')"
              />
            </UiField>

            <UiField v-if="blockForm.block_type !== 'DRIVER_LEAVE'" :label="t('blockPickVehicle')" required :error="blockFv.errorOf('vehicle_id')">
              <AsyncSelect
                v-model="blockForm.vehicle_id"
                endpoint="/masters/vehicles"
                :limit="30"
                :clearable="false"
                :invalid="blockFv.hasError('vehicle_id')"
                :format-item="formatVehicleOption"
                @change="blockFv.touch('vehicle_id')"
                @blur="blockFv.touch('vehicle_id')"
              />
            </UiField>

            <UiField v-else :label="t('blockPickDriver')" required :error="blockFv.errorOf('driver_id')">
              <AsyncSelect
                v-model="blockForm.driver_id"
                endpoint="/masters/drivers"
                value-key="user_id"
                :limit="30"
                :clearable="false"
                :invalid="blockFv.hasError('driver_id')"
                :format-item="formatDriverOption"
                @change="blockFv.touch('driver_id')"
                @blur="blockFv.touch('driver_id')"
              />
            </UiField>

            <div class="space-y-3.5">
              <UiField :label="t('blockFromTime')" required :error="blockFv.errorOf('startLocal')">
                <input
                  v-model="blockForm.startLocal"
                  type="datetime-local"
                  @change="blockFv.touch('startLocal')"
                  @focusout="blockFv.touch('startLocal')"
                  :class="['ui-input font-mono', blockFv.hasError('startLocal') ? 'ui-input-error' : '']"
                />
              </UiField>
              <UiField :label="t('blockToTime')" required :error="blockFv.errorOf('endLocal')">
                <input
                  v-model="blockForm.endLocal"
                  type="datetime-local"
                  @change="blockFv.touch('endLocal')"
                  @focusout="blockFv.touch('endLocal')"
                  :class="['ui-input font-mono', blockFv.hasError('endLocal') ? 'ui-input-error' : '']"
                />
              </UiField>
            </div>

            <UiField :label="t('blockTitleLabel')" required :error="blockFv.errorOf('title')">
              <input
                v-model="blockForm.title"
                @focusout="blockFv.touch('title')"
                @keydown.enter="blockFv.onEnter('title', $event, submitResourceBlock)"
                :placeholder="t('blockTitlePh')"
                :class="['ui-input', blockFv.hasError('title') ? 'ui-input-error' : '']"
              />
            </UiField>
          </div>

          <div class="px-5 py-3.5 bg-slate-50 border-t border-slate-200 flex items-center justify-between gap-2.5 shrink-0">
            <button type="button" :disabled="savingBlock" @click="showBlockModal = false" class="ui-btn-secondary">
              <X class="w-3.5 h-3.5" />
              <span>{{ t('closeBtn') }}</span>
            </button>
            <button
              type="submit"
              :disabled="savingBlock"
              class="flex-1 ui-btn-primary"
            >
              <Loader2 v-if="savingBlock" class="w-4 h-4 animate-spin" />
              <Save v-else class="w-4 h-4" />
              <span>{{ t('saveBlockBtn') }}</span>
            </button>
          </div>
        </form>
      </div>
    </Transition>

    <!-- ========================================================================= -->
    <!-- 3. TRIP INSPECTOR, LIFECYCLE, CLONE & `BU` SWAP — FULL-HEIGHT DRAWER      -->
    <!-- ========================================================================= -->
    <Transition name="drawer-fade">
      <div v-if="selectedTrip" @click.self="selectedTrip = null" class="fixed inset-0 bg-slate-950/35 backdrop-blur-[2px] z-50 flex justify-end select-text">
        <div class="w-full max-w-lg h-[100dvh] bg-white border-l border-slate-200 shadow-2xl flex flex-col text-xs animate-slide-in-right">
          <div class="px-4 sm:px-5 py-3.5 sm:py-4 bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 text-white flex items-start justify-between gap-3 shrink-0">
            <div class="min-w-0">
              <div class="flex items-center gap-1.5 flex-wrap">
                <span :class="['px-2 py-0.5 rounded-md text-white font-bold text-[10px] ring-1 ring-white/30', tripColorBg(selectedTrip)]">
                  {{ te(selectedTrip.dispatch_color_status) }}
                </span>
                <span class="px-2 py-0.5 rounded-md bg-white/20 text-white font-bold text-[10px]">
                  {{ te(selectedTrip.status) }}
                </span>
                <span class="font-mono font-bold text-cyan-100">{{ selectedTrip.booking_code || selectedTrip.trip_code }}</span>
                <span
                  v-if="selectedTrip.customer_notified"
                  class="px-2 py-0.5 rounded-md bg-emerald-400/25 text-emerald-100 border border-emerald-300/40 font-bold text-[10px]"
                >
                  {{ t('notifiedBadge') }}
                </span>
                <span
                  v-else
                  class="px-2 py-0.5 rounded-md bg-amber-400/25 text-amber-100 border border-amber-300/40 font-bold text-[10px]"
                >
                  {{ t('unnotifiedBadge') }}
                </span>
              </div>
              <h3 class="text-sm font-extrabold text-white mt-1.5 leading-snug">{{ selectedTrip.title }}</h3>
            </div>
            <button
              @click="selectedTrip = null"
              class="w-8 h-8 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white font-bold flex items-center justify-center shrink-0"
            >
              ✕
            </button>
          </div>

          <div class="flex-1 overflow-y-auto p-3.5 sm:p-5 space-y-4">
            <!-- Quick Set-Time/Repeat, Clone, Return Trip & 1-Click Live Map / Trip Chat Bar -->
            <div class="grid grid-cols-1 sm:grid-cols-3 gap-2">
              <button
                type="button"
                @click="openQuickTimeModal(selectedTrip)"
                class="px-2.5 py-2 rounded-xl bg-blue-50 hover:bg-blue-100 border border-blue-200 text-blue-800 font-bold flex items-center justify-center gap-1.5 transition"
              >
                <Clock class="w-3.5 h-3.5 shrink-0" />
                <span class="truncate">{{ t('quickSetTimeBtn') }}</span>
              </button>
              <button
                type="button"
                @click="createReturnTripFrom(selectedTrip)"
                class="px-2.5 py-2 rounded-xl bg-indigo-50 hover:bg-indigo-100 border border-indigo-200 text-indigo-800 font-bold flex items-center justify-center gap-1.5 transition"
              >
                <ArrowLeftRight class="w-3.5 h-3.5 shrink-0" />
                <span class="truncate">{{ t('btnCreateReturnTrip') }}</span>
              </button>
              <button
                type="button"
                @click="cloneTripNextDay(selectedTrip)"
                class="px-2.5 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 border border-slate-200 text-slate-800 font-bold flex items-center justify-center gap-1.5 transition"
              >
                <Copy class="w-3.5 h-3.5 shrink-0" />
                <span class="truncate">{{ t('btnCloneNextDay') }}</span>
              </button>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
              <NuxtLink
                :to="`/chat?trip_id=${selectedTrip.id}`"
                class="px-3 py-2 rounded-xl bg-emerald-50 hover:bg-emerald-100 border border-emerald-200 text-emerald-800 font-bold flex items-center justify-center gap-1.5 transition"
              >
                <span>💬 {{ locale === 'ja' ? '運行チャットを開く' : locale === 'en' ? 'Open Trip Chat' : 'Mở Phòng Chat chuyến' }}</span>
              </NuxtLink>
              <NuxtLink
                v-if="selectedTrip.vehicle_plate"
                :to="`/fleet?plate=${encodeURIComponent(selectedTrip.vehicle_plate)}`"
                class="px-3 py-2 rounded-xl bg-sky-50 hover:bg-sky-100 border border-sky-200 text-sky-800 font-bold flex items-center justify-center gap-1.5 transition"
              >
                <span>🗺️ {{ locale === 'ja' ? 'ライブ車両位置' : locale === 'en' ? 'Locate on Live Map' : 'Định vị Xe trên Bản đồ' }}</span>
              </NuxtLink>
            </div>

            <!-- 1-Click Trip Lifecycle Status Progression -->
            <div class="p-3.5 rounded-2xl bg-slate-50 border border-slate-200 space-y-2">
              <div class="font-bold text-slate-800">{{ t('inspLifecycleTitle') }}</div>
              <div class="grid grid-cols-2 sm:grid-cols-5 gap-1.5">
                <button
                  v-for="st in lifecycleStatuses"
                  :key="st"
                  type="button"
                  @click="quickSetTripStatus(selectedTrip, st)"
                  :class="[
                    'px-2 py-1.5 rounded-lg text-[10px] font-bold border transition truncate',
                    selectedTrip.status === st
                      ? 'bg-blue-800 text-white border-blue-800 shadow-2xs'
                      : 'bg-white hover:bg-blue-50 text-slate-700 border-slate-200'
                  ]"
                >
                  {{ te(st) }}
                </button>
              </div>
            </div>

            <!-- Trip Summary Card -->
            <div class="space-y-2.5 text-slate-700 bg-slate-50 p-4 rounded-2xl border border-slate-200">
              <div class="flex justify-between border-b border-slate-200/80 pb-2">
                <span class="text-slate-500">{{ t('fieldCustomerGroup') }}</span>
                <span class="font-bold text-blue-700">{{ te(selectedTrip.trip_category) }}</span>
              </div>
              <div class="flex justify-between border-b border-slate-200/80 pb-2">
                <span class="text-slate-500">{{ t('inspTimeSlot') }}</span>
                <span class="font-mono font-bold text-slate-900">
                  {{ fmtTime(selectedTrip.scheduled_start) }} → {{ fmtTime(selectedTrip.scheduled_end) }} ({{ toLocalDateStr(selectedTrip.scheduled_start) }})
                </span>
              </div>
              <div class="flex justify-between border-b border-slate-200/80 pb-2">
                <span class="text-slate-500">{{ t('inspVehicle') }}</span>
                <span class="font-bold text-slate-900">
                  {{ selectedTrip.vehicle_plate || t('dashUnassignedVehicle') }} ({{ selectedTrip.vehicle_seat_capacity || '-' }} {{ t('seatsUnit') }})
                </span>
              </div>
              <div class="flex justify-between border-b border-slate-200/80 pb-2">
                <span class="text-slate-500">{{ t('inspDriver') }}</span>
                <span class="font-bold text-slate-900">
                  {{ selectedTrip.driver_name || t('dashUnassignedDriver') }} {{ selectedTrip.driver_license_class ? `(${t('licensePrefix')} ${selectedTrip.driver_license_class})` : '' }}
                </span>
              </div>
              <div class="flex justify-between border-b border-slate-200/80 pb-2">
                <span class="text-slate-500">{{ t('inspPhone') }}</span>
                <span class="font-semibold">{{ selectedTrip.passenger_contact_phone || selectedTrip.passenger_phone || selectedTrip.guest_phone || t('inspNotUpdated') }}</span>
              </div>
              <div class="pt-0.5">
                <div class="text-slate-500 mb-0.5">{{ t('inspMainRoute') }}</div>
                <div class="font-semibold text-slate-900">{{ selectedTrip.pickup_address }} → {{ selectedTrip.dropoff_address }}</div>
              </div>
              <div v-if="selectedTrip.flight_code || selectedTrip.guest_name" class="p-2.5 rounded-xl bg-blue-50 border border-blue-200/80 text-blue-950 font-medium">
                ✈️ {{ selectedTrip.guest_name || '' }} {{ selectedTrip.flight_code ? `[${selectedTrip.flight_code}]` : '' }}
                {{ selectedTrip.welcome_sign_text ? `• "${selectedTrip.welcome_sign_text}"` : '' }}
              </div>
              <div v-if="selectedTrip.notes" class="p-2.5 rounded-xl bg-slate-100 text-slate-800">
                💬 {{ selectedTrip.notes }}
              </div>
              <div v-if="selectedTrip.replaced_vehicle_plate" class="p-2.5 rounded-xl bg-amber-100/80 text-amber-900 font-semibold">
                {{ t('inspRunningBu') }} <b>{{ selectedTrip.replaced_vehicle_plate }}</b>
                <span v-if="selectedTrip.backup_reason"> ({{ selectedTrip.backup_reason }})</span>
              </div>
              <div v-if="selectedTrip.is_backup_driver" class="p-2.5 rounded-xl bg-orange-100/85 border border-orange-200 text-orange-950 font-semibold">
                🔄
                {{
                  locale === 'ja'
                    ? '代務運転手（交代）:'
                    : locale === 'en'
                    ? 'Driver substitution — replacing:'
                    : 'Thay lái xe — thay cho mặc định:'
                }}
                <b>{{ selectedTrip.replaced_driver_name || selectedTrip.vehicle_fixed_driver_name || '—' }}</b>
                <span v-if="selectedTrip.backup_reason"> ({{ selectedTrip.backup_reason }})</span>
              </div>
            </div>

            <div v-if="Array.isArray(selectedTrip.itinerary_stops) && selectedTrip.itinerary_stops.length" class="space-y-2">
              <div class="font-bold text-slate-800">{{ t('inspStopsTitle') }}</div>
              <div
                v-for="(st, i) in selectedTrip.itinerary_stops"
                :key="i"
                class="p-3 rounded-xl border border-slate-200 bg-white flex items-center justify-between gap-2 shadow-2xs"
              >
                <div>
                  <span class="font-mono font-bold text-blue-700 mr-2">{{ st.time }}</span>
                  <span class="font-semibold text-slate-900">{{ st.location }}</span>
                  <div v-if="st.note" class="text-[11px] text-slate-500 mt-0.5">{{ st.note }}</div>
                </div>
                <a
                  v-if="st.map_url"
                  :href="st.map_url"
                  target="_blank"
                  class="px-2.5 py-1 rounded-lg bg-blue-50 text-blue-700 font-bold hover:bg-blue-100 shrink-0"
                >
                  {{ t('openMapShort') }}
                </a>
              </div>
            </div>

            <button
              type="button"
              :disabled="notifyingCustomer"
              @click="markCustomerNotified(selectedTrip.id)"
              class="w-full py-2.5 px-4 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white font-bold shadow-xs inline-flex items-center justify-center gap-1.5 transition"
            >
              <Loader2 v-if="notifyingCustomer" class="w-4 h-4 animate-spin" />
              <BellRing v-else class="w-4 h-4" />
              <span>{{ t('notifyCustomerBtn') }}</span>
            </button>

            <!-- Direct Custom Notification to Driver / Customer -->
            <div class="p-3.5 rounded-2xl bg-blue-50/75 border border-blue-200 space-y-2.5">
              <div class="font-bold text-blue-950 flex items-center justify-between gap-2">
                <span>📣 {{ locale === 'ja' ? '運転手・顧客へ直接通知送信' : locale === 'en' ? 'Send Direct Alert (Driver / Customer)' : 'Gửi thông báo trực tiếp tới Tài xế / Khách' }}</span>
              </div>
              <div class="grid grid-cols-3 gap-1.5">
                <button
                  v-for="m in [
                    { id: 'TRIP_BOTH', label: locale === 'ja' ? '両方' : locale === 'en' ? 'Both' : 'Cả hai' },
                    { id: 'TRIP_DRIVER', label: locale === 'ja' ? '運転手' : locale === 'en' ? 'Driver' : 'Tài xế' },
                    { id: 'TRIP_CUSTOMER', label: locale === 'ja' ? '顧客' : locale === 'en' ? 'Customer' : 'Khách' }
                  ]"
                  :key="m.id"
                  type="button"
                  @click="directNotifTarget = m.id as any"
                  :class="[
                    'py-1.5 px-2 rounded-lg text-[11px] font-bold border transition',
                    directNotifTarget === m.id
                      ? 'bg-blue-800 text-white border-blue-800'
                      : 'bg-white text-slate-700 border-blue-200 hover:bg-blue-50'
                  ]"
                >
                  {{ m.label }}
                </button>
              </div>
              <div class="flex items-center gap-2">
                <input
                  v-model="directNotifMessage"
                  @keydown.enter.prevent="sendDirectTripNotification"
                  :placeholder="locale === 'ja' ? '例：B2ゲートでお迎えください...' : locale === 'en' ? 'E.g. Pick up at Gate B2 / Wait 10m...' : 'VD: Đón khách tại Cổng B2 / Chờ 10 phút...'"
                  class="ui-input-sm flex-1"
                />
                <button
                  type="button"
                  :disabled="!directNotifMessage.trim() || sendingDirectNotif"
                  @click="sendDirectTripNotification"
                  class="px-3 h-8 rounded-lg bg-blue-800 hover:bg-blue-900 disabled:opacity-50 text-white font-bold text-xs inline-flex items-center gap-1 shrink-0 transition"
                >
                  <Loader2 v-if="sendingDirectNotif" class="w-3.5 h-3.5 animate-spin" />
                  <BellRing v-else class="w-3.5 h-3.5" />
                  <span>{{ locale === 'ja' ? '送信' : locale === 'en' ? 'Send' : 'Gửi' }}</span>
                </button>
              </div>
            </div>

            <div class="p-4 rounded-2xl bg-amber-50/80 border border-amber-200 space-y-3">
              <div class="font-bold text-amber-900">{{ t('buBoxTitle') }}</div>
              <div class="space-y-2.5">
                <div>
                  <label class="text-[11px] font-semibold text-amber-900 block mb-1">{{ t('buPickVehicle') }}</label>
                  <AsyncSelect
                    v-model="swapForm.backup_vehicle_id"
                    endpoint="/masters/vehicles"
                    :limit="30"
                    :format-item="formatVehicleOption"
                    @select="onBackupVehiclePick"
                  />
                </div>
                <div>
                  <label class="text-[11px] font-semibold text-amber-900 block mb-1">{{ t('buPickDriver') }}</label>
                  <AsyncSelect
                    v-model="swapForm.backup_driver_id"
                    endpoint="/masters/drivers"
                    value-key="user_id"
                    :limit="30"
                    :empty-option-label="t('buKeepDriverEmpty')"
                    :initial-label="swapDriverLabel"
                    :format-item="formatDriverOption"
                  />
                </div>
                <input
                  v-model="swapForm.reason"
                  :placeholder="t('buReasonPh')"
                  class="ui-input border-amber-200 focus:border-amber-500"
                />
              </div>
              <button
                type="button"
                @click="executeSwapBackup"
                :disabled="!swapForm.backup_vehicle_id || swappingBackup"
                class="w-full py-2.5 rounded-xl bg-amber-600 hover:bg-amber-700 disabled:opacity-50 text-white font-bold inline-flex items-center justify-center gap-1.5 transition"
              >
                <Loader2 v-if="swappingBackup" class="w-4 h-4 animate-spin" />
                <RefreshCw v-else class="w-4 h-4" />
                <span>{{ t('buConfirmBtn') }}</span>
              </button>
            </div>
          </div>

          <div class="px-5 py-3.5 bg-slate-50 border-t border-slate-200 flex items-center justify-between gap-2 shrink-0">
            <div class="flex items-center gap-1.5">
              <button type="button" @click="promptDeleteTrip(selectedTrip)" class="ui-btn-danger inline-flex items-center gap-1.5">
                <Trash2 class="w-3.5 h-3.5" />
                <span>{{ t('deleteTripBtn') }}</span>
              </button>
              <button
                type="button"
                :disabled="cancellingTrip"
                @click="cancelSelectedTrip"
                class="ui-btn-secondary text-rose-600 border-rose-200 hover:bg-rose-50"
              >
                <Loader2 v-if="cancellingTrip" class="w-3.5 h-3.5 animate-spin" />
                <Ban v-else class="w-3.5 h-3.5" />
                <span>{{ t('cancelTripBtn') }}</span>
              </button>
            </div>
            <div class="flex items-center gap-2">
              <button type="button" @click="openEditTripModal(selectedTrip)" class="ui-btn-primary">
                <Pencil class="w-3.5 h-3.5" />
                <span>{{ t('editSupplementBtn') }}</span>
              </button>
              <button type="button" @click="selectedTrip = null" class="ui-btn-secondary">
                <X class="w-3.5 h-3.5" />
                <span>{{ t('closeBtn') }}</span>
              </button>
            </div>
          </div>
        </div>
      </div>
    </Transition>

    <!-- ========================================================================= -->
    <!-- 4. QUICK SET-TIME & GOOGLE-CALENDAR RECURRENCE MODAL                      -->
    <!-- ========================================================================= -->
    <Transition name="drawer-fade">
      <div
        v-if="quickTimeTrip"
        @click.self="quickTimeTrip = null"
        class="fixed inset-0 bg-slate-950/40 backdrop-blur-[2px] z-[60] flex items-center justify-center p-4 select-text"
      >
        <form
          @submit.prevent="submitQuickTimeModal"
          class="w-full max-w-xl bg-white rounded-2xl border border-slate-200 shadow-2xl overflow-hidden text-xs"
        >
          <div class="px-5 py-4 bg-gradient-to-r from-slate-900 via-blue-900 to-indigo-950 text-white flex items-start justify-between gap-3">
            <div class="min-w-0">
              <div class="text-[10px] uppercase tracking-wider text-cyan-200 font-extrabold">{{ t('quickSetTimeTitle') }}</div>
              <h3 class="text-sm font-extrabold text-white mt-0.5 truncate">{{ quickTimeTrip.title }}</h3>
              <p class="text-[11px] text-blue-100 mt-0.5">
                🚘 {{ quickTimeTrip.vehicle_plate || t('dashUnassignedVehicle') }} •
                👤 {{ quickTimeTrip.passenger_name || quickTimeTrip.guest_name || t('walkInClientLabel') }}
              </p>
            </div>
            <button
              type="button"
              @click="quickTimeTrip = null"
              class="w-8 h-8 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white font-bold flex items-center justify-center shrink-0"
            >
              ✕
            </button>
          </div>

          <div class="p-5 space-y-3.5 max-h-[80vh] overflow-y-auto">
            <DispatchTimeRecurrencePicker
              v-model:start-local="quickTimeForm.startLocal"
              v-model:end-local="quickTimeForm.endLocal"
              v-model:recurrence-freq="quickTimeForm.recurrence_freq"
              v-model:days-of-week="quickTimeForm.days_of_week"
              v-model:until-date="quickTimeForm.until_date"
              v-model:skip-holidays="quickTimeForm.skip_holidays"
              v-model:skip-conflicts="quickTimeForm.skip_conflicts"
            >
              <template #conflict-banner>
                <div
                  v-if="quickTimeConflictMsg"
                  class="p-2.5 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 font-semibold text-[11px] flex items-center gap-2"
                >
                  <span>⛔</span>
                  <span>{{ quickTimeConflictMsg }}</span>
                </div>
                <div
                  v-else
                  class="px-3 py-2 rounded-xl bg-emerald-50/85 border border-emerald-200 text-emerald-800 font-semibold text-[11px] flex items-center gap-1.5"
                >
                  <span>✓</span>
                  <span>{{ t('smartSlotAllClear') }}</span>
                </div>
              </template>
            </DispatchTimeRecurrencePicker>
          </div>

          <div class="px-5 py-3.5 bg-slate-50 border-t border-slate-200 flex items-center justify-end gap-2">
            <button type="button" :disabled="quickTimeSubmitting" @click="quickTimeTrip = null" class="ui-btn-secondary">
              <X class="w-3.5 h-3.5" />
              <span>{{ t('closeBtn') }}</span>
            </button>
            <button
              type="submit"
              :disabled="quickTimeSubmitting || Boolean(quickTimeConflictMsg)"
              class="ui-btn-primary disabled:opacity-50"
            >
              <Loader2 v-if="quickTimeSubmitting" class="w-3.5 h-3.5 animate-spin" />
              <Save v-else class="w-3.5 h-3.5" />
              <span>{{ quickTimeSubmitting ? t('savingBtn') : t('quickSaveTimeBtn') }}</span>
            </button>
          </div>
        </form>
      </div>
    </Transition>

    <!-- ========================================================================= -->
    <!-- 5. DELETE BOOKING / RECURRING SERIES CONFIRMATION MODAL                   -->
    <!-- ========================================================================= -->
    <Transition name="drawer-fade">
      <div
        v-if="deleteTargetTrip"
        @click.self="deleteTargetTrip = null"
        class="fixed inset-0 bg-slate-950/40 backdrop-blur-[2px] z-[65] flex items-center justify-center p-4 select-text"
      >
        <div class="w-full max-w-md bg-white rounded-2xl border border-slate-200 shadow-2xl overflow-hidden text-xs">
          <div class="px-5 py-4 bg-rose-600 text-white flex items-center justify-between">
            <div class="flex items-center gap-2 font-bold text-sm">
              <Trash2 class="w-4 h-4" />
              <span>{{ t('deleteTripModalTitle') }}</span>
            </div>
            <button
              type="button"
              @click="deleteTargetTrip = null"
              class="w-7 h-7 rounded-lg bg-white/15 hover:bg-white/25 text-white font-bold flex items-center justify-center"
            >
              ✕
            </button>
          </div>

          <div class="p-5 space-y-4">
            <p class="text-slate-700 leading-relaxed font-medium">
              {{
                t('deleteTripModalDesc', {
                  title: deleteTargetTrip.title,
                  time: `${toLocalDateStr(deleteTargetTrip.scheduled_start)} ${fmtTime(deleteTargetTrip.scheduled_start)}–${fmtTime(deleteTargetTrip.scheduled_end)}`
                })
              }}
            </p>

            <div
              v-if="deleteTargetTrip.recurrence_rule_id"
              class="p-3.5 rounded-xl bg-slate-50 border border-slate-200 space-y-2"
            >
              <div class="font-bold text-slate-800">{{ t('deleteSeriesPrompt') }}</div>
              <label class="flex items-center gap-2 cursor-pointer font-semibold text-slate-700">
                <input v-model="deleteScope" type="radio" value="single" class="accent-rose-600" />
                <span>{{ t('deleteSingleTripOpt') }}</span>
              </label>
              <label class="flex items-center gap-2 cursor-pointer font-semibold text-rose-700">
                <input v-model="deleteScope" type="radio" value="future_series" class="accent-rose-600" />
                <span>{{ t('deleteFutureSeriesOpt') }}</span>
              </label>
            </div>
          </div>

          <div class="px-5 py-3.5 bg-slate-50 border-t border-slate-200 flex items-center justify-end gap-2">
            <button type="button" :disabled="deletingSubmitting" @click="deleteTargetTrip = null" class="ui-btn-secondary">
              <X class="w-3.5 h-3.5" />
              <span>{{ t('cancelBtn') }}</span>
            </button>
            <button
              type="button"
              :disabled="deletingSubmitting"
              @click="executeDeleteTrip"
              class="ui-btn-danger bg-rose-600 text-white hover:bg-rose-700 border-rose-600 inline-flex items-center gap-1.5"
            >
              <Loader2 v-if="deletingSubmitting" class="w-3.5 h-3.5 animate-spin" />
              <Trash2 v-else class="w-3.5 h-3.5" />
              <span>{{ deletingSubmitting ? t('savingBtn') : t('confirmDeleteTripBtn') }}</span>
            </button>
          </div>
        </div>
      </div>
    </Transition>

    <!-- ========================================================================= -->
    <!-- 6. INSTANT FLOATING RICH HOVER TOOLTIP FOR COMPACT TRIP / BLOCK CELLS     -->
    <!-- ========================================================================= -->
    <Teleport to="body">
      <div
        v-if="hoverTip.visible && !draggingTrip && !dragRange.active"
        ref="tooltipElRef"
        :style="{ left: `${hoverTip.x}px`, top: `${hoverTip.y}px`, backgroundColor: '#ffffff' }"
        class="pointer-events-none fixed z-[95] w-[368px] max-w-[92vw] bg-white rounded-2xl border border-slate-200 ring-1 ring-slate-900/10 shadow-2xl overflow-hidden text-xs text-slate-800 select-none"
      >
        <!-- A) TRIP RICH DETAIL TOOLTIP -->
        <template v-if="hoverTip.kind === 'TRIP' && hoverTip.trip">
          <!-- Crisp 4px status accent bar + calm light header (zero glare, 100% solid) -->
          <div :class="['h-1.5 w-full', tripColorBg(hoverTip.trip)]"></div>
          <div class="px-3.5 py-2.5 bg-slate-50 border-b border-slate-200 flex items-center justify-between gap-2">
            <div class="flex items-center gap-1.5 min-w-0">
              <span :class="['px-2 py-0.5 rounded-md border font-extrabold text-[10px] tracking-wide shrink-0 inline-flex items-center gap-1', tripSoftBadgeClass(hoverTip.trip.dispatch_color_status)]">
                <span :class="['w-1.5 h-1.5 rounded-full', tripColorBg(hoverTip.trip)]"></span>
                <span>{{ te(hoverTip.trip.dispatch_color_status) }}</span>
              </span>
              <span class="px-1.5 py-0.5 rounded-md bg-white border border-slate-200 text-slate-700 font-bold text-[10px] shrink-0">
                {{ te(hoverTip.trip.status) }}
              </span>
              <span class="font-mono font-extrabold text-[11px] text-slate-800 truncate">
                {{ hoverTip.trip.booking_code || hoverTip.trip.trip_code }}
              </span>
            </div>
            <div class="flex items-center gap-1 shrink-0 text-[10px] font-extrabold">
              <span v-if="hoverTip.trip.recurrence_rule_id" class="px-1.5 py-0.5 rounded-md bg-indigo-50 text-indigo-700 border border-indigo-200">🔁</span>
              <span v-if="hoverTip.trip.is_backup_vehicle" class="px-1.5 py-0.5 rounded-md bg-amber-100 text-amber-900 border border-amber-300">BU</span>
              <span v-if="hoverTip.trip.is_backup_driver" class="px-1.5 py-0.5 rounded-md bg-orange-100 text-orange-900 border border-orange-300">
                🔄 {{ locale === 'ja' ? '代務運転手' : locale === 'en' ? 'Driver Sub' : 'Thay TX' }}
              </span>
              <span
                :class="[
                  'px-1.5 py-0.5 rounded-md border',
                  hoverTip.trip.customer_notified
                    ? 'bg-emerald-50 text-emerald-700 border-emerald-200'
                    : 'bg-amber-50 text-amber-700 border-amber-200'
                ]"
              >
                {{ hoverTip.trip.customer_notified ? '✉️(m)' : '⚠️' }}
              </span>
            </div>
          </div>

          <div class="p-3.5 bg-white space-y-2.5">
            <!-- Title & Category -->
            <div>
              <div class="flex items-center gap-1.5 flex-wrap mb-1">
                <span class="px-2 py-0.5 rounded-md bg-blue-50 text-blue-700 border border-blue-200 font-bold text-[10px]">
                  {{ te(hoverTip.trip.trip_category) }}
                </span>
                <span v-if="hoverTip.trip.company_name" class="text-[10.5px] font-semibold text-slate-500 truncate">
                  🏢 {{ hoverTip.trip.company_name }}
                </span>
              </div>
              <div class="text-[12.5px] font-extrabold text-slate-900 leading-snug">
                {{ hoverTip.trip.title }}
              </div>
            </div>

            <!-- Time & Distance Bar -->
            <div class="px-2.5 py-1.5 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between gap-2 text-[11px]">
              <div class="font-mono font-extrabold text-blue-800">
                ⏰ {{ fmtTime(hoverTip.trip.scheduled_start) }} → {{ fmtTime(hoverTip.trip.scheduled_end) }}
                <span class="text-slate-500 font-semibold">({{ toLocalDateStr(hoverTip.trip.scheduled_start) }})</span>
              </div>
              <span v-if="hoverTip.trip.estimated_km" class="font-mono font-bold text-slate-600 shrink-0">
                {{ (hoverTip.trip.actual_km || hoverTip.trip.estimated_km).toFixed(1) }} km
              </span>
            </div>

            <!-- Vehicle & Chauffeur 2-Column Tiles -->
            <div class="grid grid-cols-2 gap-2 text-[11px]">
              <div class="p-2 rounded-xl bg-slate-50 border border-slate-200 min-w-0">
                <div class="text-[10px] font-semibold text-slate-500">
                  {{ locale === 'ja' ? '配車車両' : locale === 'en' ? 'Vehicle' : 'Phương tiện' }}
                </div>
                <div :class="['font-extrabold truncate mt-0.5', hoverTip.trip.vehicle_plate ? 'text-slate-900' : 'text-rose-600']">
                  🚘 {{ hoverTip.trip.vehicle_plate || t('dashUnassignedVehicle') }}
                </div>
                <div v-if="hoverTip.trip.vehicle_model" class="text-[10px] text-slate-500 truncate">
                  {{ hoverTip.trip.vehicle_model }} ({{ hoverTip.trip.vehicle_seat_capacity }} {{ t('seatsUnit') }})
                </div>
              </div>

              <div class="p-2 rounded-xl bg-slate-50 border border-slate-200 min-w-0">
                <div class="text-[10px] font-semibold text-slate-500">
                  {{ locale === 'ja' ? '担当運転手' : locale === 'en' ? 'Chauffeur' : 'Lái xe' }}
                </div>
                <div :class="['font-extrabold truncate mt-0.5', hoverTip.trip.driver_name ? 'text-slate-900' : 'text-amber-600']">
                  👨‍✈️ {{ hoverTip.trip.driver_name || t('dashUnassignedDriver') }}
                </div>
                <div v-if="hoverTip.trip.driver_phone || hoverTip.trip.driver_license_class" class="text-[10px] text-slate-500 truncate font-mono">
                  {{ hoverTip.trip.driver_license_class ? `${t('licensePrefix')} ${hoverTip.trip.driver_license_class}` : '' }}
                  {{ hoverTip.trip.driver_phone ? `• ${hoverTip.trip.driver_phone}` : '' }}
                </div>
              </div>
            </div>

            <!-- BU & Driver Substitution Callouts -->
            <div
              v-if="hoverTip.trip.is_backup_vehicle || hoverTip.trip.replaced_vehicle_plate"
              class="px-2.5 py-1.5 rounded-xl bg-amber-50 border border-amber-200 text-amber-900 text-[10.5px] font-semibold leading-snug"
            >
              🔄 {{ t('inspRunningBu') }} <b>{{ hoverTip.trip.replaced_vehicle_plate || '—' }}</b>
              <span v-if="hoverTip.trip.backup_reason && !hoverTip.trip.is_backup_driver"> • {{ hoverTip.trip.backup_reason }}</span>
            </div>
            <div
              v-if="hoverTip.trip.is_backup_driver"
              class="px-2.5 py-1.5 rounded-xl bg-orange-50 border border-orange-200 text-orange-950 text-[10.5px] font-semibold leading-snug"
            >
              🔄
              {{
                locale === 'ja'
                  ? '代務運転手（固定運転手:'
                  : locale === 'en'
                  ? 'Driver substitution (fixed:'
                  : 'Thay lái xe (mặc định:'
              }}
              <b>{{ hoverTip.trip.replaced_driver_name || hoverTip.trip.vehicle_fixed_driver_name || '—' }}</b>)
              <span v-if="hoverTip.trip.backup_reason"> • {{ hoverTip.trip.backup_reason }}</span>
            </div>

            <!-- Customer / Guest & Contact -->
            <div
              v-if="hoverTip.trip.passenger_name || hoverTip.trip.guest_name || hoverTip.trip.passenger_contact_phone || hoverTip.trip.guest_phone || hoverTip.trip.flight_code"
              class="flex flex-wrap items-center gap-x-2.5 gap-y-1 text-[11px] text-slate-700"
            >
              <span v-if="hoverTip.trip.passenger_name || hoverTip.trip.guest_name" class="font-bold text-slate-900">
                👤 {{ hoverTip.trip.passenger_name || hoverTip.trip.guest_name }}
              </span>
              <span v-if="hoverTip.trip.passenger_contact_phone || hoverTip.trip.passenger_phone || hoverTip.trip.guest_phone" class="font-mono text-blue-700 font-semibold">
                📞 {{ hoverTip.trip.passenger_contact_phone || hoverTip.trip.passenger_phone || hoverTip.trip.guest_phone }}
              </span>
              <span v-if="hoverTip.trip.flight_code" class="px-1.5 py-0.5 rounded bg-sky-50 text-sky-800 border border-sky-200 font-mono font-bold text-[10px]">
                ✈️ {{ hoverTip.trip.flight_code }}
              </span>
            </div>

            <!-- Full Route & Multi-Stop Waypoints -->
            <div class="p-2.5 rounded-xl bg-slate-50 border border-slate-200 space-y-1 text-[11px]">
              <div class="flex items-start gap-1.5">
                <span class="text-emerald-600 font-bold shrink-0">🟢</span>
                <span class="font-semibold text-slate-800 leading-snug">{{ hoverTip.trip.pickup_address }}</span>
              </div>
              <div class="flex items-start gap-1.5">
                <span class="text-rose-600 font-bold shrink-0">🔴</span>
                <span class="font-semibold text-slate-800 leading-snug">{{ hoverTip.trip.dropoff_address }}</span>
              </div>

              <div
                v-if="Array.isArray(hoverTip.trip.itinerary_stops) && hoverTip.trip.itinerary_stops.length"
                class="pt-1.5 mt-1 border-t border-slate-200 space-y-0.5 text-[10.5px]"
              >
                <div class="font-bold text-blue-800">
                  🗺️ {{ locale === 'ja' ? '経由地リスト' : locale === 'en' ? 'Waypoints' : 'Chặng dừng' }} ({{ hoverTip.trip.itinerary_stops.length }}):
                </div>
                <div
                  v-for="(st, sIdx) in hoverTip.trip.itinerary_stops.slice(0, 4)"
                  :key="sIdx"
                  class="text-slate-600 truncate"
                >
                  <b class="font-mono text-slate-800">#{{ st.seq || Number(sIdx) + 1 }} {{ st.time }}</b> — {{ st.location }}
                </div>
              </div>
            </div>

            <!-- Special Requirements / Cash Collect / Notes -->
            <div
              v-if="hoverTip.trip.required_language || hoverTip.trip.required_equipment || hoverTip.trip.cash_collect_vnd > 0"
              class="flex flex-wrap gap-1.5 text-[10px] font-bold"
            >
              <span v-if="hoverTip.trip.required_language" class="px-2 py-0.5 rounded-md bg-indigo-50 text-indigo-700 border border-indigo-200">
                🌐 {{ hoverTip.trip.required_language.toUpperCase() }}
              </span>
              <span v-if="hoverTip.trip.required_equipment" class="px-2 py-0.5 rounded-md bg-violet-50 text-violet-700 border border-violet-200">
                🎤 {{ hoverTip.trip.required_equipment }}
              </span>
              <span v-if="hoverTip.trip.cash_collect_vnd > 0" class="px-2 py-0.5 rounded-md bg-emerald-50 text-emerald-800 border border-emerald-200 font-mono">
                💵 {{ Number(hoverTip.trip.cash_collect_vnd).toLocaleString() }}đ
              </span>
            </div>

            <div v-if="hoverTip.trip.notes" class="text-[10.5px] text-slate-700 bg-amber-50 border border-amber-200 rounded-lg px-2.5 py-1.5 leading-snug line-clamp-2">
              💬 {{ hoverTip.trip.notes }}
            </div>
          </div>

          <div class="px-3.5 py-2 bg-slate-50 border-t border-slate-200 text-[10px] text-slate-500 font-semibold flex items-center justify-between">
            <span>
              {{
                locale === 'ja'
                  ? 'クリックで詳細・BU変更'
                  : locale === 'en'
                  ? 'Click for details & BU swap'
                  : 'Nhấp xem chi tiết / Đổi BU'
              }}
            </span>
            <span>
              {{
                locale === 'ja'
                  ? 'ドラッグで移動'
                  : locale === 'en'
                  ? 'Drag to reschedule'
                  : 'Kéo thả để đổi lịch'
              }}
            </span>
          </div>
        </template>

        <!-- B) RESOURCE BLOCK RICH TOOLTIP -->
        <template v-else-if="hoverTip.kind === 'BLOCK' && hoverTip.block">
          <div :class="['h-1.5 w-full', blockColorBg(hoverTip.block.block_type)]"></div>
          <div class="px-3.5 py-2.5 bg-slate-50 border-b border-slate-200 flex items-center justify-between gap-2">
            <span class="font-extrabold text-[11px] text-slate-800">
              {{ hoverTip.block.block_type === 'CUSTOMER_NOT_USING' ? '🔓' : '🔧' }} {{ te(hoverTip.block.block_type) }}
            </span>
            <span class="font-mono text-[10.5px] font-bold text-blue-700">
              {{ fmtTime(hoverTip.block.start_time) }} → {{ fmtTime(hoverTip.block.end_time) }}
            </span>
          </div>
          <div class="p-3.5 bg-white space-y-2">
            <div class="font-extrabold text-slate-900 text-[12.5px] leading-snug">
              {{ hoverTip.block.title }}
            </div>
            <div class="text-[11px] text-slate-600 flex flex-wrap items-center gap-2 font-semibold">
              <span v-if="hoverTip.block.vehicle_plate">🚘 {{ hoverTip.block.vehicle_plate }}</span>
              <span v-if="hoverTip.block.driver_name">👨‍✈️ {{ hoverTip.block.driver_name }}</span>
              <span class="font-mono text-slate-500">({{ toLocalDateStr(hoverTip.block.start_time) }})</span>
            </div>
            <div v-if="hoverTip.block.note" class="text-[11px] text-slate-700 bg-slate-50 border border-slate-200 rounded-xl p-2 leading-snug">
              📝 {{ hoverTip.block.note }}
            </div>
            <div class="text-[10px] text-rose-600 font-semibold pt-0.5">
              {{ t('clickRemoveBlockTooltip') }}
            </div>
          </div>
        </template>

        <!-- C) MULTI-TRIP DAY OVERFLOW (+N) TOOLTIP -->
        <template v-else-if="hoverTip.kind === 'OVERFLOW' && hoverTip.overflowTrips.length">
          <div class="h-1.5 w-full bg-blue-800"></div>
          <div class="px-3.5 py-2.5 bg-slate-50 border-b border-slate-200 flex items-center justify-between gap-2">
            <span class="font-extrabold text-[11px] text-slate-900 truncate">{{ hoverTip.overflowLabel }}</span>
            <span class="font-mono text-[10.5px] font-bold text-blue-700 shrink-0">
              {{ hoverTip.overflowDate }} ({{ hoverTip.overflowTrips.length }})
            </span>
          </div>
          <div class="p-3 bg-white space-y-1.5">
            <div
              v-for="otr in hoverTip.overflowTrips.slice(0, 6)"
              :key="otr.id"
              class="p-2 rounded-xl bg-slate-50 border border-slate-200 space-y-0.5"
            >
              <div class="flex items-center justify-between gap-1.5">
                <span class="font-mono font-extrabold text-[10.5px] text-slate-900">
                  {{ fmtTime(otr.scheduled_start) }}–{{ fmtTime(otr.scheduled_end) }}
                </span>
                <span :class="['px-1.5 py-0.5 rounded-md border text-[9px] font-bold', tripSoftBadgeClass(otr.dispatch_color_status)]">
                  {{ otr.booking_code || otr.trip_code }}
                </span>
              </div>
              <div class="font-bold text-[11px] text-slate-800 truncate">{{ otr.title }}</div>
              <div class="text-[10px] text-slate-500 truncate">
                🚘 {{ otr.vehicle_plate || t('dashUnassignedVehicle') }} • 👨‍✈️ {{ otr.driver_name || t('dashUnassignedDriver') }}
              </div>
            </div>
          </div>
        </template>
      </div>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import {
  Search,
  Plus,
  Wrench,
  Loader2,
  Sparkles,
  Clock,
  Rows3,
  Copy,
  ArrowLeftRight,
  LayoutGrid,
  Table2,
  Trash2,
  Save,
  X,
  Pencil,
  Ban,
  BellRing,
  RefreshCw
} from 'lucide-vue-next'
import type { FormattedAsyncOption } from '~/components/AsyncSelect.vue'

const route = useRoute()
const { apiFetch, lastEvent, t, te, locale } = useAppState()
const toast = useToast()

type DimensionType = 'VEHICLE' | 'DRIVER' | 'CUSTOMER' | 'QUEUE'
type PeriodType = 'DAY' | 'WEEK' | 'MONTH'
type MonthLayoutType = 'MATRIX' | 'GRID'
type ColorFilterType = 'ALL' | 'ALERT_RED' | 'HOLD_ORANGE' | 'MISSING_YELLOW' | 'READY_GREEN' | 'UNNOTIFIED_M'

const dimension = ref<DimensionType>('VEHICLE')
const period = ref<PeriodType>('DAY')
const monthLayout = ref<MonthLayoutType>('MATRIX')
const selectedDate = ref(new Date().toISOString().slice(0, 10))
const compactRows = ref(false)
const activeColorFilter = ref<ColorFilterType>('ALL')

const filterBranch = ref('')
const filterVehicleCat = ref('')
const searchKeyword = ref((route.query.q as string) || '')

const { branchFilterOptions: branchOptions, branchShortCode, branchLabel } = useBranches()

const vehicleCatOptions = computed(() => [
  { value: '', label: t('catAll') },
  { value: 'FIXED', label: t('catFixed'), dotColor: '#2563EB' },
  { value: 'POOL', label: t('catPool'), dotColor: '#7C3AED' },
  { value: 'BACKUP', label: t('catBackup'), dotColor: '#D97706' }
])

const tripCategoryOptions = computed(() => [
  { value: 'EXECUTIVE_DEDICATED', label: t('tripCatExec'), dotColor: '#2563EB' },
  { value: 'SHARED_POOL', label: t('tripCatShared'), dotColor: '#7C3AED' },
  { value: 'INTERNAL_STAFF', label: t('tripCatStaff'), dotColor: '#059669' },
  { value: 'EXTERNAL_GUEST', label: t('tripCatGuest'), dotColor: '#D97706' }
])

const reqLangOptions = computed(() => [
  { value: '', label: t('langReqNone') },
  { value: 'ja', label: '🇯🇵 日本語 (JA)' },
  { value: 'en', label: '🇺🇸 English (EN)' },
  { value: 'vi', label: '🇻🇳 Tiếng Việt (VI)' }
])

const blockTypeOptions = computed(() => [
  { value: 'REPAIR', label: t('blkRepair'), dotColor: '#E11D48' },
  { value: 'REGISTRY', label: t('blkRegistry'), dotColor: '#E11D48' },
  { value: 'ENGINE_WARMUP', label: t('blkWarmup'), dotColor: '#F59E0B' },
  { value: 'DRIVER_LEAVE', label: t('blkLeave'), dotColor: '#E11D48' },
  { value: 'CUSTOMER_NOT_USING', label: t('blkCustOff'), dotColor: '#0891B2' }
])

const dimensions = computed(() => [
  { id: 'VEHICLE' as const, label: t('dimVehicle') },
  { id: 'DRIVER' as const, label: t('dimDriver') },
  { id: 'CUSTOMER' as const, label: t('dimCustomer') },
  { id: 'QUEUE' as const, label: t('dimQueue') }
])

const periods = computed(() => [
  { id: 'DAY' as const, label: t('perDay') },
  { id: 'WEEK' as const, label: t('perWeek') },
  { id: 'MONTH' as const, label: t('perMonth') }
])

const lifecycleStatuses = ['SCHEDULED', 'DEPARTED', 'IN_PROGRESS', 'COMPLETED', 'NOT_EXECUTED']

const dayHours = Array.from({ length: 19 }, (_, i) => i + 4)

const trips = ref<any[]>([])
const blocks = ref<any[]>([])
const showInactiveTrips = ref(false)
const isInactiveTripStatus = (st?: string) => st === 'CANCELLED' || st === 'NOT_EXECUTED'
const inactiveTripsCount = computed(() => trips.value.filter(tr => isInactiveTripStatus(tr.status)).length)

const activeNonCancelledTrips = computed(() => trips.value.filter(tr => !isInactiveTripStatus(tr.status)))

const colorFilterChips = computed(() => {
  const all = activeNonCancelledTrips.value
  return [
    { id: 'ALL' as const, label: t('fltColorAll'), dot: '', count: all.length },
    { id: 'ALERT_RED' as const, label: t('fltColorRed'), dot: 'bg-rose-600', count: all.filter(x => x.dispatch_color_status === 'ALERT_RED').length },
    { id: 'HOLD_ORANGE' as const, label: t('fltColorOrange'), dot: 'bg-orange-500', count: all.filter(x => x.dispatch_color_status === 'HOLD_ORANGE').length },
    { id: 'MISSING_YELLOW' as const, label: t('fltColorYellow'), dot: 'bg-amber-400', count: all.filter(x => x.dispatch_color_status === 'MISSING_YELLOW').length },
    { id: 'READY_GREEN' as const, label: t('fltColorGreen'), dot: 'bg-emerald-600', count: all.filter(x => x.dispatch_color_status === 'READY_GREEN').length },
    { id: 'UNNOTIFIED_M' as const, label: t('fltUnnotifiedM'), dot: 'bg-indigo-500', count: all.filter(x => !x.customer_notified).length }
  ]
})

const matchesColorFilter = (tr: any) => {
  if (activeColorFilter.value === 'ALL') return true
  if (activeColorFilter.value === 'UNNOTIFIED_M') return !tr.customer_notified
  return tr.dispatch_color_status === activeColorFilter.value
}

// Current-time laser line on Day timeline
const nowTick = ref(new Date())
let nowInterval: ReturnType<typeof setInterval> | null = null

const isSelectedToday = computed(() => {
  const d = nowTick.value
  const todayLocal = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
  return selectedDate.value === todayLocal
})

const currentLocalHour = computed(() => nowTick.value.getHours())

const matrixScrollRef = ref<HTMLElement | null>(null)
const rawEntities = ref<any[]>([])
const entityPage = ref(1)
const entityTotal = ref(0)
const entityHasMore = ref(false)
const entityLoading = ref(false)
const entityLoadingMore = ref(false)
let searchDebounce: ReturnType<typeof setTimeout> | null = null
let recDebounce: ReturnType<typeof setTimeout> | null = null

const showCreate = ref(false)
const showVipSection = ref(false)
const showStopsSection = ref(false)
const showSmartRecs = ref(false)
const showBlockModal = ref(false)
const submitting = ref(false)
const savingBlock = ref(false)
const notifyingCustomer = ref(false)
const swappingBackup = ref(false)
const cancellingTrip = ref(false)
const editingTripId = ref<string | null>(null)
const editingTripObj = computed(() =>
  editingTripId.value ? trips.value.find(x => x.id === editingTripId.value) || null : null
)
const formError = ref('')
const selectedTrip = ref<any>(null)
const swapDriverLabel = ref('')

// Quick Set-Time & Repeat Modal state
const quickTimeTrip = ref<any>(null)
const quickTimeSubmitting = ref(false)
const quickTimeForm = reactive({
  startLocal: '',
  endLocal: '',
  recurrence_freq: 'NONE',
  days_of_week: [1, 2, 3, 4, 5] as number[],
  until_date: '',
  skip_holidays: true,
  skip_conflicts: false
})

// Delete Trip / Series Confirmation Modal state
const deleteTargetTrip = ref<any>(null)
const deleteScope = ref<'single' | 'future_series'>('single')
const deletingSubmitting = ref(false)

// Smart recommendation & conflict state
const recLoading = ref(false)
const recData = reactive<{
  conflict_check: any
  available_vehicles: any[]
  available_drivers: any[]
  vehicle_day_slots: any[]
  suggested_free_slots: any[]
}>({
  conflict_check: { ok: true },
  available_vehicles: [],
  available_drivers: [],
  vehicle_day_slots: [],
  suggested_free_slots: []
})

const conflictMessage = computed(() => {
  const c = recData.conflict_check
  if (!c || c.ok !== false) return ''
  return c[locale.value] || c.vi || c.en || ''
})

// Drag-to-select range state on Day cells
const dragRange = reactive<{
  active: boolean
  row: any | null
  dateStr: string
  startHour: number
  endHour: number
}>({
  active: false,
  row: null,
  dateStr: '',
  startHour: 8,
  endHour: 8
})

const dragRangeBounds = computed(() => ({
  minH: Math.min(dragRange.startHour, dragRange.endHour),
  maxH: Math.max(dragRange.startHour, dragRange.endHour)
}))

const dragRangeLabel = computed(() => {
  const { minH, maxH } = dragRangeBounds.value
  const endH = Math.min(23, maxH + 1)
  return `${String(minH).padStart(2, '0')}:00 → ${String(endH).padStart(2, '0')}:00`
})

const isCellInDragRange = (rowId: string, h: number) => {
  if (!dragRange.active || dragRange.row?.id !== rowId) return false
  const { minH, maxH } = dragRangeBounds.value
  return h >= minH && h <= maxH
}

const isDragRangeStartCell = (rowId: string, h: number) => {
  if (!dragRange.active || dragRange.row?.id !== rowId) return false
  return h === dragRangeBounds.value.minH
}

// Floating instant rich tooltip state for compact Trip / Block / +N cells
const tooltipElRef = ref<HTMLElement | null>(null)
const hoverTip = reactive<{
  visible: boolean
  kind: 'TRIP' | 'BLOCK' | 'OVERFLOW'
  x: number
  y: number
  trip: any | null
  block: any | null
  overflowDate: string
  overflowLabel: string
  overflowTrips: any[]
}>({
  visible: false,
  kind: 'TRIP',
  x: 0,
  y: 0,
  trip: null,
  block: null,
  overflowDate: '',
  overflowLabel: '',
  overflowTrips: []
})

const positionFloatingTooltip = (clientX: number, clientY: number) => {
  if (!import.meta.client) return
  const tipW = 368
  const tipH = tooltipElRef.value?.offsetHeight || (hoverTip.kind === 'TRIP' ? 310 : 190)
  const vw = window.innerWidth
  const vh = window.innerHeight

  let nx = clientX + 16
  let ny = clientY + 16
  if (nx + tipW > vw - 12) {
    nx = Math.max(12, clientX - tipW - 16)
  }
  if (ny + tipH > vh - 12) {
    ny = Math.max(12, clientY - tipH - 12)
  }
  hoverTip.x = nx
  hoverTip.y = ny
}

const showTripTooltip = (ev: MouseEvent, tr: any) => {
  if (draggingTrip.value || dragRange.active) return
  hoverTip.kind = 'TRIP'
  hoverTip.trip = tr
  hoverTip.block = null
  hoverTip.visible = true
  positionFloatingTooltip(ev.clientX, ev.clientY)
  nextTick(() => positionFloatingTooltip(ev.clientX, ev.clientY))
}

const showBlockTooltip = (ev: MouseEvent, blk: any) => {
  if (draggingTrip.value || dragRange.active) return
  hoverTip.kind = 'BLOCK'
  hoverTip.block = blk
  hoverTip.trip = null
  hoverTip.visible = true
  positionFloatingTooltip(ev.clientX, ev.clientY)
  nextTick(() => positionFloatingTooltip(ev.clientX, ev.clientY))
}

const showOverflowTripsTooltip = (ev: MouseEvent, dateStr: string, label: string, list: any[]) => {
  if (draggingTrip.value || dragRange.active) return
  hoverTip.kind = 'OVERFLOW'
  hoverTip.overflowDate = dateStr
  hoverTip.overflowLabel = label
  hoverTip.overflowTrips = list
  hoverTip.trip = null
  hoverTip.block = null
  hoverTip.visible = true
  positionFloatingTooltip(ev.clientX, ev.clientY)
  nextTick(() => positionFloatingTooltip(ev.clientX, ev.clientY))
}

const moveFloatingTooltip = (ev: MouseEvent) => {
  if (!hoverTip.visible) return
  positionFloatingTooltip(ev.clientX, ev.clientY)
}

const hideFloatingTooltip = () => {
  hoverTip.visible = false
}

const tripSoftBadgeClass = (colorStatus?: string) => {
  switch (colorStatus) {
    case 'HOLD_ORANGE':
      return 'bg-orange-50 text-orange-800 border-orange-200'
    case 'MISSING_YELLOW':
      return 'bg-amber-50 text-amber-800 border-amber-200'
    case 'ALERT_RED':
      return 'bg-rose-50 text-rose-700 border-rose-200'
    default:
      return 'bg-emerald-50 text-emerald-700 border-emerald-200'
  }
}

const startDragRange = (row: any, dateStr: string, h: number) => {
  hideFloatingTooltip()
  dragRange.active = true
  dragRange.row = row
  dragRange.dateStr = dateStr
  dragRange.startHour = h
  dragRange.endHour = h
}

const hoverDragRange = (row: any, h: number) => {
  if (!dragRange.active || dragRange.row?.id !== row.id) return
  dragRange.endHour = h
}

const finishDragRange = () => {
  if (!dragRange.active || !dragRange.row) return
  const row = dragRange.row
  const dateStr = dragRange.dateStr
  const { minH, maxH } = dragRangeBounds.value
  dragRange.active = false
  dragRange.row = null
  openCreateFromCell(row, dateStr, minH, Math.min(23, maxH + 1))
}

// Drag-and-Drop Trip Bar state
const draggingTrip = ref<any>(null)
const dropHoverKey = ref('')

const onTripDragStart = (ev: DragEvent, tr: any) => {
  hideFloatingTooltip()
  draggingTrip.value = tr
  if (ev.dataTransfer) {
    ev.dataTransfer.effectAllowed = 'move'
    ev.dataTransfer.setData('text/plain', tr.id)
  }
}

const onTripDragEnd = () => {
  draggingTrip.value = null
  dropHoverKey.value = ''
}

const onDragOverCell = (rowId: string, dateStr: string, hour: number) => {
  if (!draggingTrip.value) return
  dropHoverKey.value = `${rowId}__${dateStr}__${hour}`
}

const onDragLeaveCell = (rowId: string, dateStr: string, hour: number) => {
  const k = `${rowId}__${dateStr}__${hour}`
  if (dropHoverKey.value === k) dropHoverKey.value = ''
}

const isCellDropHover = (rowId: string, dateStr: string, hour: number) =>
  dropHoverKey.value === `${rowId}__${dateStr}__${hour}`

const buildRowAssignmentPatch = (row: any, tr: any) => {
  const patch: Record<string, any> = {}
  if (dimension.value === 'VEHICLE' && row.id !== tr.vehicle_id) {
    patch.vehicle_id = row.id
    if (row.raw?.fixed_driver_id) {
      patch.driver_id = row.raw.fixed_driver_id
    }
  } else if (dimension.value === 'DRIVER' && row.id !== tr.driver_id) {
    patch.driver_id = row.id
    if (row.raw?.fixed_vehicle_id && !tr.vehicle_id) {
      patch.vehicle_id = row.raw.fixed_vehicle_id
    }
  } else if (dimension.value === 'CUSTOMER' && row.id !== tr.primary_passenger_id) {
    patch.primary_passenger_id = row.id
  }
  return patch
}

const onDropOnDayCell = async (row: any, dateStr: string, targetHour: number) => {
  const tr = draggingTrip.value
  onTripDragEnd()
  if (!tr) return

  const oldStart = new Date(tr.scheduled_start)
  const oldEnd = new Date(tr.scheduled_end)
  const durationMs = Math.max(30 * 60_000, oldEnd.getTime() - oldStart.getTime())

  const newStart = new Date(`${dateStr}T${String(targetHour).padStart(2, '0')}:${String(oldStart.getMinutes()).padStart(2, '0')}:00`)
  const newEnd = new Date(newStart.getTime() + durationMs)

  try {
    await apiFetch(`/dispatch/trips/${tr.id}`, {
      method: 'PATCH',
      body: JSON.stringify({
        scheduled_start: newStart.toISOString(),
        scheduled_end: newEnd.toISOString(),
        ...buildRowAssignmentPatch(row, tr)
      })
    })
    toast.success(t('toastTripMoved'), tr.title)
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  }
}

const onDropOnWeekCell = async (row: any, dateStr: string) => {
  const tr = draggingTrip.value
  onTripDragEnd()
  if (!tr) return

  const oldStart = new Date(tr.scheduled_start)
  const oldEnd = new Date(tr.scheduled_end)
  const durationMs = Math.max(30 * 60_000, oldEnd.getTime() - oldStart.getTime())
  const pad = (n: number) => String(n).padStart(2, '0')
  const newStart = new Date(`${dateStr}T${pad(oldStart.getHours())}:${pad(oldStart.getMinutes())}:00`)
  const newEnd = new Date(newStart.getTime() + durationMs)

  try {
    await apiFetch(`/dispatch/trips/${tr.id}`, {
      method: 'PATCH',
      body: JSON.stringify({
        scheduled_start: newStart.toISOString(),
        scheduled_end: newEnd.toISOString(),
        ...buildRowAssignmentPatch(row, tr)
      })
    })
    toast.success(t('toastTripMoved'), tr.title)
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  }
}

const onDropOnMonthGridDate = async (dateStr: string) => {
  const tr = draggingTrip.value
  onTripDragEnd()
  if (!tr) return

  const oldStart = new Date(tr.scheduled_start)
  const oldEnd = new Date(tr.scheduled_end)
  const durationMs = Math.max(30 * 60_000, oldEnd.getTime() - oldStart.getTime())
  const pad = (n: number) => String(n).padStart(2, '0')
  const newStart = new Date(`${dateStr}T${pad(oldStart.getHours())}:${pad(oldStart.getMinutes())}:00`)
  const newEnd = new Date(newStart.getTime() + durationMs)

  try {
    await apiFetch(`/dispatch/trips/${tr.id}`, {
      method: 'PATCH',
      body: JSON.stringify({
        scheduled_start: newStart.toISOString(),
        scheduled_end: newEnd.toISOString()
      })
    })
    toast.success(t('toastTripMoved'), tr.title)
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  }
}

const drillDownToDay = (dateStr: string) => {
  selectedDate.value = dateStr
  period.value = 'DAY'
}

const openCreateOnDate = (dateStr: string, startHour = 8) => {
  openCreateModal()
  form.startLocal = `${dateStr}T${String(startHour).padStart(2, '0')}:00`
  form.endLocal = `${dateStr}T${String(Math.min(23, startHour + 1)).padStart(2, '0')}:00`
}

const formLabels = reactive({
  vehicle: '',
  driver: '',
  customer: ''
})

const swapForm = reactive({
  backup_vehicle_id: '',
  backup_driver_id: '',
  reason: ''
})

const blockForm = reactive({
  block_type: 'REPAIR',
  vehicle_id: '',
  driver_id: '',
  startLocal: '',
  endLocal: '',
  title: ''
})

const form = reactive({
  booking_code: '',
  trip_category: 'SHARED_POOL',
  required_language: '',
  is_hold_keep: false,
  title: '',
  vehicle_id: '',
  vehicle_fixed_driver_id: '',
  vehicle_fixed_driver_name: '',
  driver_id: '',
  backup_reason: '',
  primary_passenger_id: '',
  passenger_contact_phone: '',
  startLocal: '',
  endLocal: '',
  pickup_address: '',
  pickup_lat: null as number | null,
  pickup_lng: null as number | null,
  dropoff_address: '',
  dropoff_lat: null as number | null,
  dropoff_lng: null as number | null,
  guest_name: '',
  guest_company: '',
  guest_phone: '',
  guest_email: '',
  guest_lang: '',
  required_equipment: '',
  flight_code: '',
  welcome_sign_text: '',
  notes: '',
  stops: [] as Array<{ time: string; location: string; map_url: string }>,
  recurrence_freq: 'NONE',
  days_of_week: [1, 2, 3, 4, 5] as number[],
  until_date: '',
  skip_holidays: true,
  skip_conflicts: false
})

watch(
  () => form.trip_category,
  (cat) => {
    if (cat === 'EXTERNAL_GUEST') showVipSection.value = true
  }
)

const pad2 = (n: number) => String(n).padStart(2, '0')
const fmtDateTimeLocal = (d: Date) =>
  `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}T${pad2(d.getHours())}:${pad2(d.getMinutes())}`

// Instant client-side overlap detector across Vehicle, Driver, AND Customer/Passenger
const findOverlappingTripForEntity = (
  startLocalStr: string,
  endLocalStr: string,
  excludeId: string | null,
  predicate: (tr: any) => boolean
) => {
  if (!startLocalStr || !endLocalStr) return null
  const s = new Date(startLocalStr).getTime()
  const e = new Date(endLocalStr).getTime()
  if (Number.isNaN(s) || Number.isNaN(e) || e <= s) return null
  return (
    activeNonCancelledTrips.value.find(tr => {
      if (excludeId && tr.id === excludeId) return false
      if (!predicate(tr)) return false
      const ts = new Date(tr.scheduled_start).getTime()
      const teMs = new Date(tr.scheduled_end).getTime()
      return ts < e && teMs > s
    }) || null
  )
}

const evaluateLocalConflictMsg = (opts: {
  startLocalStr: string
  endLocalStr: string
  excludeId: string | null
  vehicleId?: string
  driverId?: string
  passengerId?: string
  guestName?: string
  passengerPhone?: string
}): string => {
  const s = new Date(opts.startLocalStr).getTime()
  const e = new Date(opts.endLocalStr).getTime()
  if (!Number.isNaN(s) && !Number.isNaN(e) && e <= s) {
    return locale.value === 'ja'
      ? '終了時刻は開始時刻より後に設定してください'
      : locale.value === 'en'
      ? 'End time must be after start time'
      : 'Thời gian kết thúc phải lớn hơn thời gian bắt đầu'
  }

  if (opts.vehicleId) {
    const ov = findOverlappingTripForEntity(opts.startLocalStr, opts.endLocalStr, opts.excludeId, tr => tr.vehicle_id === opts.vehicleId)
    if (ov) {
      const slot = `${fmtTime(ov.scheduled_start)} → ${fmtTime(ov.scheduled_end)}`
      return locale.value === 'ja'
        ? `車両（${ov.vehicle_plate || ''}）が既存の配車 ${ov.trip_code}（${ov.title}）［${slot}］と重複しています`
        : locale.value === 'en'
        ? `Vehicle (${ov.vehicle_plate || ''}) overlaps with ${ov.trip_code} (${ov.title}) [${slot}]`
        : `Xe ${ov.vehicle_plate || ''} bị trùng khung giờ với đơn ${ov.trip_code} (${ov.title}) [${slot}]`
    }
  }

  if (opts.driverId) {
    const ov = findOverlappingTripForEntity(opts.startLocalStr, opts.endLocalStr, opts.excludeId, tr => tr.driver_id === opts.driverId)
    if (ov) {
      const slot = `${fmtTime(ov.scheduled_start)} → ${fmtTime(ov.scheduled_end)}`
      return locale.value === 'ja'
        ? `運転手（${ov.driver_name || ''}）が配車 ${ov.trip_code}（${ov.title}）［${slot}］と重複しています`
        : locale.value === 'en'
        ? `Chauffeur (${ov.driver_name || ''}) overlaps with ${ov.trip_code} (${ov.title}) [${slot}]`
        : `Lái xe ${ov.driver_name || ''} bị trùng ca với đơn ${ov.trip_code} (${ov.title}) [${slot}]`
    }
  }

  if (opts.passengerId) {
    const ov = findOverlappingTripForEntity(opts.startLocalStr, opts.endLocalStr, opts.excludeId, tr => tr.primary_passenger_id === opts.passengerId)
    if (ov) {
      const slot = `${fmtTime(ov.scheduled_start)} → ${fmtTime(ov.scheduled_end)}`
      const cname = ov.passenger_name || ''
      return locale.value === 'ja'
        ? `顧客 ${cname} は同時間帯［${slot}］に別の予約 ${ov.trip_code}（${ov.title}）と重複しています`
        : locale.value === 'en'
        ? `Customer ${cname} already has an overlapping booking ${ov.trip_code} (${ov.title}) [${slot}]`
        : `Khách hàng ${cname} đã có đơn ${ov.trip_code} (${ov.title}) trùng khung giờ [${slot}]`
    }
  } else if (opts.guestName && opts.guestName.trim().length >= 2) {
    const gLow = opts.guestName.trim().toLowerCase()
    const ov = findOverlappingTripForEntity(
      opts.startLocalStr,
      opts.endLocalStr,
      opts.excludeId,
      tr => (tr.guest_name || '').trim().toLowerCase() === gLow
    )
    if (ov) {
      const slot = `${fmtTime(ov.scheduled_start)} → ${fmtTime(ov.scheduled_end)}`
      return locale.value === 'ja'
        ? `ゲスト ${opts.guestName.trim()} は［${slot}］に別の予約 ${ov.trip_code} と重複しています`
        : locale.value === 'en'
        ? `Guest ${opts.guestName.trim()} overlaps with booking ${ov.trip_code} [${slot}]`
        : `Khách ${opts.guestName.trim()} đã có đơn ${ov.trip_code} (${ov.title}) trùng khung giờ [${slot}]`
    }
  } else if (opts.passengerPhone && opts.passengerPhone.trim().length >= 9) {
    const ph = opts.passengerPhone.trim()
    const ov = findOverlappingTripForEntity(
      opts.startLocalStr,
      opts.endLocalStr,
      opts.excludeId,
      tr => !tr.primary_passenger_id && (tr.passenger_contact_phone || '').trim() === ph
    )
    if (ov) {
      const slot = `${fmtTime(ov.scheduled_start)} → ${fmtTime(ov.scheduled_end)}`
      return locale.value === 'ja'
        ? `顧客（${ph}）は［${slot}］に別の予約 ${ov.trip_code} と重複しています`
        : locale.value === 'en'
        ? `Customer (${ph}) overlaps with booking ${ov.trip_code} [${slot}]`
        : `Khách SĐT ${ph} đã có đơn ${ov.trip_code} (${ov.title}) trùng khung giờ [${slot}]`
    }
  }

  return ''
}

const localFormConflictMsg = computed(() =>
  evaluateLocalConflictMsg({
    startLocalStr: form.startLocal,
    endLocalStr: form.endLocal,
    excludeId: editingTripId.value,
    vehicleId: form.vehicle_id,
    driverId: form.driver_id,
    passengerId: form.primary_passenger_id,
    guestName: form.guest_name,
    passengerPhone: form.passenger_contact_phone
  })
)

const effectiveConflictMessage = computed(() => conflictMessage.value || localFormConflictMsg.value)

const quickTimeConflictMsg = computed(() => {
  if (!quickTimeTrip.value) return ''
  return evaluateLocalConflictMsg({
    startLocalStr: quickTimeForm.startLocal,
    endLocalStr: quickTimeForm.endLocal,
    excludeId: quickTimeTrip.value.id,
    vehicleId: quickTimeTrip.value.vehicle_id || '',
    driverId: quickTimeTrip.value.driver_id || '',
    passengerId: quickTimeTrip.value.primary_passenger_id || '',
    guestName: quickTimeTrip.value.guest_name || '',
    passengerPhone: quickTimeTrip.value.passenger_contact_phone || ''
  })
})

const fetchSmartRecommendations = async () => {
  if (!showCreate.value || !form.startLocal || !form.endLocal) return
  const s = new Date(form.startLocal)
  const e = new Date(form.endLocal)
  if (Number.isNaN(s.getTime()) || Number.isNaN(e.getTime())) return

  recLoading.value = true
  try {
    const params = new URLSearchParams()
    params.set('start', s.toISOString())
    params.set('end', e.toISOString())
    if (filterBranch.value) params.set('branch', filterBranch.value)
    if (form.required_language) params.set('required_lang', form.required_language)
    if (form.required_equipment.trim()) params.set('required_equipment', form.required_equipment.trim())
    if (form.is_hold_keep) params.set('is_hold', 'true')
    const clientCtx = `${form.title} ${form.pickup_address} ${form.dropoff_address} ${form.guest_company}`.trim()
    if (clientCtx) params.set('client_context', clientCtx)
    if (editingTripId.value) params.set('exclude_trip_id', editingTripId.value)
    if (form.vehicle_id) params.set('selected_vehicle_id', form.vehicle_id)
    if (form.driver_id) params.set('selected_driver_id', form.driver_id)
    if (form.primary_passenger_id) params.set('selected_passenger_id', form.primary_passenger_id)
    if (form.guest_name.trim()) params.set('guest_name', form.guest_name.trim())
    if (form.passenger_contact_phone.trim()) params.set('passenger_phone', form.passenger_contact_phone.trim())

    const res = await apiFetch(`/dispatch/recommendations?${params.toString()}`)
    const d = res.data || {}
    recData.conflict_check = d.conflict_check || { ok: true }
    recData.available_vehicles = d.available_vehicles || []
    recData.available_drivers = d.available_drivers || []
    recData.vehicle_day_slots = d.vehicle_day_slots || []
    recData.suggested_free_slots = d.suggested_free_slots || []
  } catch {
    // non-blocking helper
  } finally {
    recLoading.value = false
  }
}

watch(
  () => [
    showCreate.value,
    form.startLocal,
    form.endLocal,
    form.vehicle_id,
    form.driver_id,
    form.primary_passenger_id,
    form.guest_name,
    form.passenger_contact_phone,
    form.required_language,
    form.required_equipment,
    form.is_hold_keep,
    form.dropoff_address,
    form.guest_company
  ],
  ([open]) => {
    if (!open) return
    if (recDebounce) clearTimeout(recDebounce)
    recDebounce = setTimeout(() => fetchSmartRecommendations(), 180)
  }
)

const isDriverSubstituted = computed(() =>
  Boolean(
    form.vehicle_id &&
      form.driver_id &&
      form.vehicle_fixed_driver_id &&
      form.driver_id !== form.vehicle_fixed_driver_id
  )
)

const restoreDefaultVehicleDriver = () => {
  if (!form.vehicle_fixed_driver_id) return
  form.driver_id = form.vehicle_fixed_driver_id
  formLabels.driver = form.vehicle_fixed_driver_name || ''
  form.backup_reason = ''
}

const syncVehicleFixedDriverById = async (vehicleId: string, autoFillDriverIfEmpty = true) => {
  if (!vehicleId) return
  try {
    const res = await apiFetch('/masters/vehicles?limit=200')
    const found = (res.data || []).find((item: any) => item.id === vehicleId)
    if (!found || form.vehicle_id !== vehicleId) return
    form.vehicle_fixed_driver_id = found.fixed_driver_id || ''
    form.vehicle_fixed_driver_name = found.fixed_driver_name || ''
    if (autoFillDriverIfEmpty && !form.driver_id && found.fixed_driver_id) {
      form.driver_id = found.fixed_driver_id
      formLabels.driver = found.fixed_driver_name || ''
    }
  } catch {
    // Non-blocking fallback
  }
}

const pickRecommendedPair = (rv: any) => {
  form.vehicle_id = rv.id
  formLabels.vehicle = `${rv.plate_number} (${rv.seat_capacity} ${t('seatsUnit')})`
  form.vehicle_fixed_driver_id = rv.fixed_driver_id || ''
  form.vehicle_fixed_driver_name = rv.fixed_driver_name || ''
  if (rv.fixed_driver_id) {
    form.driver_id = rv.fixed_driver_id
    formLabels.driver = rv.fixed_driver_name || ''
  }
  form.backup_reason = ''
}

const pickRecommendedDriver = (rd: any) => {
  form.driver_id = rd.user_id
  formLabels.driver = `${rd.full_name} (${rd.employee_code})`
}

const locNameByLocale = (loc: any) => {
  if (locale.value === 'ja' && loc.name_ja) return loc.name_ja
  if (locale.value === 'en' && loc.name_en) return loc.name_en
  return loc.name_vi || loc.name_en
}

const formatVehicleOption = (v: any): FormattedAsyncOption => {
  const ov = showCreate.value
    ? findOverlappingTripForEntity(form.startLocal, form.endLocal, editingTripId.value, tr => tr.vehicle_id === v.id)
    : null
  return {
    badge: `${branchShortCode(v.branch_code)} • ${te(v.vehicle_category)}`,
    badgeClass:
      v.vehicle_category === 'FIXED'
        ? 'bg-blue-100 text-blue-800'
        : v.vehicle_category === 'BACKUP'
        ? 'bg-amber-100 text-amber-800'
        : 'bg-violet-100 text-violet-800',
    label: `${v.plate_number} (${v.seat_capacity} ${t('seatsUnit')})`,
    sub: `${v.brand} ${v.model} • ${v.fixed_driver_name || t('flexibleLabel')} • ${v.company_name || t('centralFleetLabel')}`,
    statusBadge: ov ? t('busyBadgeSlot', { time: `${fmtTime(ov.scheduled_start)}–${fmtTime(ov.scheduled_end)}` }) : undefined,
    statusBadgeClass: 'bg-rose-100 text-rose-700 border border-rose-200'
  }
}

const formatDriverOption = (d: any): FormattedAsyncOption => {
  const ov = showCreate.value
    ? findOverlappingTripForEntity(form.startLocal, form.endLocal, editingTripId.value, tr => tr.driver_id === d.user_id)
    : null
  return {
    badge: `${t('licensePrefix')} ${d.license_class}`,
    badgeClass: d.driver_type === 'SPARE_DRIVER' ? 'bg-amber-100 text-amber-800' : 'bg-emerald-100 text-emerald-800',
    label: `${d.full_name} (${d.employee_code})`,
    sub: `${branchLabel(d.branch_code)} • ${d.fixed_vehicle_plate || t('spareDriverLabel')} • ${(d.spoken_languages || []).join('/').toUpperCase()}`,
    statusBadge: ov ? t('busyBadgeSlot', { time: `${fmtTime(ov.scheduled_start)}–${fmtTime(ov.scheduled_end)}` }) : undefined,
    statusBadgeClass: 'bg-rose-100 text-rose-700 border border-rose-200'
  }
}

const formatCustomerOption = (c: any): FormattedAsyncOption => {
  const ov = showCreate.value
    ? findOverlappingTripForEntity(form.startLocal, form.endLocal, editingTripId.value, tr => tr.primary_passenger_id === c.user_id)
    : null
  return {
    badge: te(c.customer_tier),
    badgeClass: 'bg-indigo-100 text-indigo-800',
    label: `${c.full_name} (${c.customer_code})`,
    sub: `${c.company_name || t('walkInClientLabel')} • ${c.phone || c.email}`,
    statusBadge: ov ? t('busyBadgeSlot', { time: `${fmtTime(ov.scheduled_start)}–${fmtTime(ov.scheduled_end)}` }) : undefined,
    statusBadgeClass: 'bg-rose-100 text-rose-700 border border-rose-200'
  }
}

const formatLocationOption = (loc: any): FormattedAsyncOption => ({
  badge: te(loc.location_type || 'OTHER'),
  badgeClass: 'bg-slate-100 text-slate-700',
  label: locNameByLocale(loc),
  sub: loc.address
})

const dimensionHeaderLabel = computed(() => {
  if (dimension.value === 'VEHICLE') return t('headerDimVehicle')
  if (dimension.value === 'DRIVER') return t('headerDimDriver')
  return t('headerDimCustomer')
})

const entityRows = computed(() => {
  if (dimension.value === 'VEHICLE') {
    return rawEntities.value.map(v => ({
      id: v.id,
      primaryTitle: `${v.plate_number} (${v.seat_capacity} ${t('seatsUnit')})`,
      subTitle: `${v.brand} ${v.model} • 👨‍✈️ ${v.fixed_driver_name || t('flexibleLabel')}`,
      metaNote: (v.equipments || []).length ? `✨ ${v.equipments.join(', ')}` : '',
      badge: `${branchShortCode(v.branch_code)} • ${te(v.vehicle_category)}`,
      badgeClass:
        v.vehicle_category === 'FIXED'
          ? 'bg-blue-100 text-blue-800'
          : v.vehicle_category === 'BACKUP'
          ? 'bg-amber-100 text-amber-800'
          : 'bg-violet-100 text-violet-800',
      raw: v
    }))
  }

  if (dimension.value === 'DRIVER') {
    return rawEntities.value.map(d => ({
      id: d.user_id,
      primaryTitle: `${d.full_name} (${d.license_class})`,
      subTitle: `🚘 ${d.fixed_vehicle_plate || t('spareDriverLabel')} • 🌐 ${(d.spoken_languages || []).join('/').toUpperCase()}`,
      metaNote: d.restricted_client_note || d.personal_constraint_note || '',
      badge: d.driver_type === 'SPARE_DRIVER' ? te('SPARE_DRIVER') : branchLabel(d.branch_code),
      badgeClass: d.driver_type === 'SPARE_DRIVER' ? 'bg-amber-100 text-amber-800' : 'bg-emerald-100 text-emerald-800',
      raw: d
    }))
  }

  return rawEntities.value.map(c => ({
    id: c.user_id,
    primaryTitle: c.full_name,
    subTitle: `${c.company_name || t('walkInClientLabel')} • 🚘 ${c.dedicated_vehicle_plate || t('perTripLabel')}`,
    metaNote: c.job_title || '',
    badge: te(c.customer_tier),
    badgeClass: 'bg-indigo-100 text-indigo-800',
    raw: c
  }))
})

const actionNeededTrips = computed(() =>
  trips.value.filter(tr => !isInactiveTripStatus(tr.status) && tr.dispatch_color_status !== 'READY_GREEN')
)

const filteredQueueTrips = computed(() => {
  const kw = searchKeyword.value.trim().toLowerCase()
  return actionNeededTrips.value.filter(tr => {
    if (!matchesColorFilter(tr)) return false
    if (!kw) return true
    return `${tr.booking_code || ''} ${tr.trip_code || ''} ${tr.title} ${tr.vehicle_plate || ''} ${tr.driver_name || ''}`
      .toLowerCase()
      .includes(kw)
  })
})

const fmtTime = (iso: string) =>
  new Date(iso).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit', hour12: false })

const toLocalDateStr = (iso: string) => {
  const d = new Date(iso)
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

const emptyArr: any[] = []

const tripsLookupMap = computed(() => {
  const map = new Map<string, any[]>()
  const dim = dimension.value
  for (const tr of trips.value) {
    if ((!showInactiveTrips.value && isInactiveTripStatus(tr.status)) || !matchesColorFilter(tr)) continue
    const eid =
      dim === 'VEHICLE'
        ? tr.vehicle_id
        : dim === 'DRIVER'
        ? tr.driver_id
        : dim === 'CUSTOMER'
        ? tr.primary_passenger_id
        : null
    if (!eid) continue
    const key = `${eid}__${toLocalDateStr(tr.scheduled_start)}`
    const bucket = map.get(key)
    if (bucket) bucket.push(tr)
    else map.set(key, [tr])
  }
  return map
})

const blocksLookupMap = computed(() => {
  const map = new Map<string, any[]>()
  const dim = dimension.value
  if (dim !== 'VEHICLE' && dim !== 'DRIVER') return map
  for (const b of blocks.value) {
    const eid = dim === 'VEHICLE' ? b.vehicle_id : b.driver_id
    if (!eid) continue
    const cur = new Date(b.start_time)
    cur.setHours(0, 0, 0, 0)
    const end = new Date(b.end_time)
    end.setHours(0, 0, 0, 0)
    while (cur <= end) {
      const ds = `${cur.getFullYear()}-${String(cur.getMonth() + 1).padStart(2, '0')}-${String(cur.getDate()).padStart(2, '0')}`
      const key = `${eid}__${ds}`
      const bucket = map.get(key)
      if (bucket) bucket.push(b)
      else map.set(key, [b])
      cur.setDate(cur.getDate() + 1)
    }
  }
  return map
})

const getTrips = (entityId: string, dateStr: string) => tripsLookupMap.value.get(`${entityId}__${dateStr}`) || emptyArr
const getBlocks = (entityId: string, dateStr: string) => blocksLookupMap.value.get(`${entityId}__${dateStr}`) || emptyArr

const tripColorBg = (tr: any) => {
  switch (tr.dispatch_color_status) {
    case 'HOLD_ORANGE':
      return 'bg-orange-500'
    case 'MISSING_YELLOW':
      return 'bg-amber-500'
    case 'ALERT_RED':
      return 'bg-rose-600'
    default:
      return 'bg-emerald-600'
  }
}

const blockColorBg = (btype: string) => {
  if (btype === 'CUSTOMER_NOT_USING') return 'bg-cyan-600'
  if (btype === 'ENGINE_WARMUP') return 'bg-amber-500'
  return 'bg-rose-600'
}

const cellCounterpartTitle = (tr: any) => {
  if (dimension.value === 'VEHICLE') {
    return `${tr.booking_code ? `[${tr.booking_code}] ` : ''}${tr.title} (${tr.driver_name || t('dashUnassignedDriver')})`
  }
  if (dimension.value === 'DRIVER') {
    return `[${tr.vehicle_plate || t('dashUnassignedVehicle')}] ${tr.title}`
  }
  return `[${tr.vehicle_plate || t('dashUnassignedVehicle')} • ${tr.driver_name || '?'}] ${tr.title}`
}

const cellSubCounterpart = (tr: any) => {
  if (dimension.value === 'VEHICLE') return `👨‍✈️ ${tr.driver_name || t('dashUnassignedDriver')} • 👤 ${tr.passenger_name || tr.guest_name || ''}`
  if (dimension.value === 'DRIVER') return `🚘 ${tr.vehicle_plate || t('dashUnassignedVehicle')} • 👤 ${tr.passenger_name || tr.guest_name || ''}`
  return `🚘 ${tr.vehicle_plate || t('dashUnassignedVehicle')} • 👨‍✈️ ${tr.driver_name || t('dashUnassignedDriver')}`
}

const cellCompactCounterpart = (tr: any) => {
  if (dimension.value === 'VEHICLE') return `👨‍✈️ ${tr.driver_name || t('dashUnassignedDriver')}`
  if (dimension.value === 'DRIVER') return `🚘 ${tr.vehicle_plate || t('dashUnassignedVehicle')}`
  return `🚘 ${tr.vehicle_plate || '?'} • ${tr.driver_name || '?'}`
}

const fmtShortHour = (iso: string) => {
  const d = new Date(iso)
  const h = String(d.getHours()).padStart(2, '0')
  const m = d.getMinutes()
  return m === 0 ? `${h}h` : `${h}:${String(m).padStart(2, '0')}`
}

const formatTripFullTooltip = (tr: any) => {
  const code = tr.booking_code || tr.trip_code || ''
  return `${fmtTime(tr.scheduled_start)} → ${fmtTime(tr.scheduled_end)} | ${code ? `[${code}] ` : ''}${tr.title}\n🚘 ${tr.vehicle_plate || t('dashUnassignedVehicle')} • 👨‍✈️ ${tr.driver_name || t('dashUnassignedDriver')}\n📍 ${tr.pickup_address} → ${tr.dropoff_address}`
}

const visibleEntityIdSet = computed(() => new Set(entityRows.value.map(r => r.id)))

const countVisibleTripsOnDate = (dateStr: string) => {
  let count = 0
  for (const row of entityRows.value) {
    count += getTrips(row.id, dateStr).length
  }
  return count
}

const getRowMonthTripCount = (entityId: string) => {
  let sum = 0
  for (const day of monthDays.value) {
    sum += getTrips(entityId, day.dateStr).length
  }
  return sum
}

const weekHeaderLabels = computed(() => [
  t('wdMon'),
  t('wdTue'),
  t('wdWed'),
  t('wdThu'),
  t('wdFri'),
  t('wdSat'),
  t('wdSun')
])

const monthCalendarCells = computed(() => {
  const [y, m] = selectedDate.value.split('-').map(Number)
  const firstOfMonth = new Date(y, m - 1, 1)
  const startOffset = (firstOfMonth.getDay() || 7) - 1 // Monday = 0 .. Sunday = 6
  const startCellDate = new Date(y, m - 1, 1 - startOffset)
  const daysInMonth = new Date(y, m, 0).getDate()
  const totalCells = Math.ceil((startOffset + daysInMonth) / 7) * 7
  const todayStr = new Date().toISOString().slice(0, 10)

  return Array.from({ length: totalCells }, (_, i) => {
    const d = new Date(startCellDate)
    d.setDate(startCellDate.getDate() + i)
    const cy = d.getFullYear()
    const cm = d.getMonth() + 1
    const cd = d.getDate()
    const ds = `${cy}-${String(cm).padStart(2, '0')}-${String(cd).padStart(2, '0')}`
    const dow = d.getDay()
    return {
      dateStr: ds,
      dayNum: cd,
      inCurrentMonth: cy === y && cm === m,
      isWeekend: dow === 0 || dow === 6,
      isToday: ds === todayStr
    }
  })
})

const monthGridTripsMap = computed(() => {
  const byDate = new Map<string, any[]>()
  const kw = searchKeyword.value.trim().toLowerCase()
  const dim = dimension.value
  const idSet = visibleEntityIdSet.value

  for (const tr of trips.value) {
    if ((!showInactiveTrips.value && isInactiveTripStatus(tr.status)) || !matchesColorFilter(tr)) continue
    // If branch / category / entity search narrowed entityRows, honor it when entity is assigned
    if ((filterBranch.value || filterVehicleCat.value) && idSet.size > 0) {
      const eid = dim === 'VEHICLE' ? tr.vehicle_id : dim === 'DRIVER' ? tr.driver_id : tr.primary_passenger_id
      if (eid && !idSet.has(eid)) continue
    }
    if (kw) {
      const hay = `${tr.booking_code || ''} ${tr.trip_code || ''} ${tr.title} ${tr.vehicle_plate || ''} ${tr.driver_name || ''} ${tr.pickup_address || ''} ${tr.dropoff_address || ''}`.toLowerCase()
      if (!hay.includes(kw)) continue
    }
    const ds = toLocalDateStr(tr.scheduled_start)
    const arr = byDate.get(ds)
    if (arr) arr.push(tr)
    else byDate.set(ds, [tr])
  }
  return byDate
})

const getMonthGridTrips = (dateStr: string) => monthGridTripsMap.value.get(dateStr) || emptyArr

const tripDayStyle = (tr: any) => {
  const s = new Date(tr.scheduled_start)
  const e = new Date(tr.scheduled_end)
  const sh = s.getHours() + s.getMinutes() / 60
  const eh = e.getHours() + e.getMinutes() / 60
  const cs = Math.max(4, Math.min(23, sh))
  const ce = Math.max(cs + 0.5, Math.min(23, eh))
  return {
    left: `${((cs - 4) / 19) * 100}%`,
    width: `calc(${((ce - cs) / 19) * 100}% - 2px)`
  }
}

const blockDayStyle = (blk: any) => {
  const s = new Date(blk.start_time)
  const e = new Date(blk.end_time)
  const sh = s.getHours() + s.getMinutes() / 60
  const eh = Math.max(sh + 1, e.getHours() + e.getMinutes() / 60)
  const cs = Math.max(4, Math.min(23, sh))
  const ce = Math.max(cs + 0.6, Math.min(23, eh))
  const bg = blk.block_type === 'CUSTOMER_NOT_USING' ? '#0891B2' : blk.block_type === 'ENGINE_WARMUP' ? '#D97706' : '#DC2626'
  return {
    left: `${((cs - 4) / 19) * 100}%`,
    width: `calc(${((ce - cs) / 19) * 100}% - 2px)`,
    backgroundColor: bg
  }
}

const weekDays = computed(() => {
  const base = new Date(selectedDate.value + 'T00:00:00')
  const wd = base.getDay() || 7
  const mon = new Date(base)
  mon.setDate(base.getDate() - wd + 1)
  const labels = [t('wdMon'), t('wdTue'), t('wdWed'), t('wdThu'), t('wdFri'), t('wdSat'), t('wdSun')]
  const todayStr = new Date().toISOString().slice(0, 10)
  return Array.from({ length: 7 }, (_, i) => {
    const d = new Date(mon)
    d.setDate(mon.getDate() + i)
    const ds = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
    return { dateStr: ds, weekdayLabel: labels[i], isToday: ds === todayStr }
  })
})

const monthLabel = computed(() => selectedDate.value.slice(0, 7))

const monthDays = computed(() => {
  const [y, m] = selectedDate.value.split('-').map(Number)
  const daysInMonth = new Date(y, m, 0).getDate()
  const shorts = [t('wdsSun'), t('wdsMon'), t('wdsTue'), t('wdsWed'), t('wdsThu'), t('wdsFri'), t('wdsSat')]
  const todayStr = new Date().toISOString().slice(0, 10)
  return Array.from({ length: daysInMonth }, (_, idx) => {
    const dayNum = idx + 1
    const d = new Date(y, m - 1, dayNum)
    const ds = `${y}-${String(m).padStart(2, '0')}-${String(dayNum).padStart(2, '0')}`
    const dow = d.getDay()
    return {
      dayNum,
      dateStr: ds,
      wdShort: shorts[dow],
      isWeekend: dow === 0 || dow === 6,
      isToday: ds === todayStr
    }
  })
})

const shiftPeriod = (dir: number) => {
  const d = new Date(selectedDate.value + 'T00:00:00')
  if (period.value === 'DAY') d.setDate(d.getDate() + dir)
  else if (period.value === 'WEEK') d.setDate(d.getDate() + dir * 7)
  else d.setMonth(d.getMonth() + dir)
  selectedDate.value = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

const resetToday = () => {
  selectedDate.value = new Date().toISOString().slice(0, 10)
}

const addStopRow = () => {
  form.stops.push({ time: '09:00', location: '', map_url: '' })
}

const onVehicleSelected = (v: any | null) => {
  if (!v) {
    formLabels.vehicle = ''
    form.vehicle_fixed_driver_id = ''
    form.vehicle_fixed_driver_name = ''
    form.backup_reason = ''
    return
  }
  formLabels.vehicle = `${v.plate_number} (${v.seat_capacity} ${t('seatsUnit')})`
  form.vehicle_fixed_driver_id = v.fixed_driver_id || ''
  form.vehicle_fixed_driver_name = v.fixed_driver_name || ''
  if (v.fixed_driver_id) {
    form.driver_id = v.fixed_driver_id
    formLabels.driver = v.fixed_driver_name || ''
  }
  form.backup_reason = ''
}

const onDriverSelected = (d: any | null) => {
  formLabels.driver = d ? `${d.full_name} (${d.employee_code})` : ''
  if (!d || d.user_id === form.vehicle_fixed_driver_id) {
    form.backup_reason = ''
  }
}

const onCustomerSelected = (c: any | null) => {
  if (!c) {
    formLabels.customer = ''
    return
  }
  formLabels.customer = c.full_name
  if (c.phone) form.passenger_contact_phone = c.phone
  if (c.default_pickup_address) form.pickup_address = c.default_pickup_address
  if (c.default_dropoff_address) form.dropoff_address = c.default_dropoff_address
  if (c.dedicated_vehicle_id && !form.vehicle_id) {
    form.vehicle_id = c.dedicated_vehicle_id
    formLabels.vehicle = c.dedicated_vehicle_plate || ''
    syncVehicleFixedDriverById(c.dedicated_vehicle_id, true)
  }
}

const onBackupVehiclePick = (v: any | null) => {
  if (v?.fixed_driver_id) {
    swapForm.backup_driver_id = v.fixed_driver_id
    swapDriverLabel.value = v.fixed_driver_name || ''
  }
}

const openBlockDrawer = () => {
  blockForm.startLocal = `${selectedDate.value}T08:00`
  blockForm.endLocal = `${selectedDate.value}T17:00`
  blockForm.title = te(blockForm.block_type)
  showBlockModal.value = true
}

const removeResourceBlock = async (blk: any) => {
  try {
    await apiFetch(`/dispatch/blocks/${blk.id}`, { method: 'DELETE' })
    toast.info(t('toastBlockDeleted'), blk.title)
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  }
}

const resetTripFormForCreate = (baseDateStr: string) => {
  editingTripId.value = null
  formError.value = ''
  form.booking_code = ''
  form.trip_category = 'SHARED_POOL'
  form.required_language = ''
  form.is_hold_keep = false
  form.title = ''
  form.vehicle_id = ''
  form.vehicle_fixed_driver_id = ''
  form.vehicle_fixed_driver_name = ''
  form.driver_id = ''
  form.backup_reason = ''
  form.primary_passenger_id = ''
  form.passenger_contact_phone = ''
  form.pickup_address = ''
  form.pickup_lat = null
  form.pickup_lng = null
  form.dropoff_address = ''
  form.dropoff_lat = null
  form.dropoff_lng = null
  form.guest_name = ''
  form.guest_company = ''
  form.guest_phone = ''
  form.guest_email = ''
  form.guest_lang = ''
  form.required_equipment = ''
  form.flight_code = ''
  form.welcome_sign_text = ''
  form.notes = ''
  form.stops = []
  form.recurrence_freq = 'NONE'
  form.days_of_week = [1, 2, 3, 4, 5]
  form.skip_holidays = true
  form.skip_conflicts = false
  const nextD = new Date(baseDateStr + 'T00:00:00')
  nextD.setDate(nextD.getDate() + 13)
  form.until_date = nextD.toISOString().slice(0, 10)
  formLabels.vehicle = ''
  formLabels.driver = ''
  formLabels.customer = ''
  recData.conflict_check = { ok: true }
  recData.vehicle_day_slots = []
  recData.suggested_free_slots = []
  showVipSection.value = false
  showStopsSection.value = false
  tripFv.reset()
}

const openCreateFromCell = (row: any, dateStr: string, startHour: number, endHour?: number) => {
  resetTripFormForCreate(dateStr)

  if (dimension.value === 'VEHICLE') {
    form.vehicle_id = row.id
    formLabels.vehicle = row.primaryTitle
    form.vehicle_fixed_driver_id = row.raw.fixed_driver_id || ''
    form.vehicle_fixed_driver_name = row.raw.fixed_driver_name || ''
    form.driver_id = row.raw.fixed_driver_id || ''
    formLabels.driver = row.raw.fixed_driver_name || ''
  } else if (dimension.value === 'DRIVER') {
    form.driver_id = row.id
    formLabels.driver = row.primaryTitle
    form.vehicle_id = row.raw.fixed_vehicle_id || ''
    formLabels.vehicle = row.raw.fixed_vehicle_plate || ''
    if (row.raw.fixed_vehicle_id) {
      form.vehicle_fixed_driver_id = row.id
      form.vehicle_fixed_driver_name = row.raw.full_name || row.primaryTitle
    }
  } else if (dimension.value === 'CUSTOMER') {
    form.primary_passenger_id = row.id
    formLabels.customer = row.primaryTitle
    form.vehicle_id = row.raw.dedicated_vehicle_id || ''
    formLabels.vehicle = row.raw.dedicated_vehicle_plate || ''
    form.passenger_contact_phone = row.raw.phone || ''
    if (row.raw.dedicated_vehicle_id) {
      syncVehicleFixedDriverById(row.raw.dedicated_vehicle_id, true)
    }
  }

  const finalEndH = endHour ?? Math.min(23, startHour + 1)
  form.startLocal = `${dateStr}T${pad2(startHour)}:00`
  form.endLocal = `${dateStr}T${pad2(finalEndH)}:00`
  showSmartRecs.value = !form.vehicle_id
  showCreate.value = true
}

const openCreateModal = () => {
  resetTripFormForCreate(selectedDate.value)
  form.startLocal = `${selectedDate.value}T08:00`
  form.endLocal = `${selectedDate.value}T09:00`
  showSmartRecs.value = true
  showCreate.value = true
}

const populateFormFromTrip = (tr: any) => {
  form.booking_code = tr.booking_code || ''
  form.trip_category = tr.trip_category
  form.required_language = tr.required_language || ''
  form.is_hold_keep = tr.dispatch_color_status === 'HOLD_ORANGE'
  form.title = tr.title
  form.vehicle_id = tr.vehicle_id || ''
  form.vehicle_fixed_driver_id = tr.vehicle_fixed_driver_id || ''
  form.vehicle_fixed_driver_name = tr.vehicle_fixed_driver_name || ''
  form.driver_id = tr.driver_id || ''
  form.backup_reason = tr.backup_reason || ''
  form.primary_passenger_id = tr.primary_passenger_id || ''
  if (tr.vehicle_id && !tr.vehicle_fixed_driver_id) {
    syncVehicleFixedDriverById(tr.vehicle_id, false)
  }
  formLabels.vehicle = tr.vehicle_plate ? `${tr.vehicle_plate} (${tr.vehicle_seat_capacity || '-'} ${t('seatsUnit')})` : ''
  formLabels.driver = tr.driver_name || ''
  formLabels.customer = tr.passenger_name || ''
  form.passenger_contact_phone = tr.passenger_contact_phone || tr.passenger_phone || tr.guest_phone || ''
  form.pickup_address = tr.pickup_address
  form.pickup_lat = tr.pickup_lat ?? null
  form.pickup_lng = tr.pickup_lng ?? null
  form.dropoff_address = tr.dropoff_address
  form.dropoff_lat = tr.dropoff_lat ?? null
  form.dropoff_lng = tr.dropoff_lng ?? null
  form.guest_name = tr.guest_name || ''
  form.guest_company = tr.guest_company || ''
  form.guest_phone = tr.guest_phone || ''
  form.guest_email = tr.guest_email || ''
  form.guest_lang = tr.guest_lang || ''
  form.required_equipment = tr.required_equipment || ''
  form.flight_code = tr.flight_code || ''
  form.welcome_sign_text = tr.welcome_sign_text || ''
  form.notes = tr.notes || ''
  form.recurrence_freq = 'NONE'
  form.days_of_week = [1, 2, 3, 4, 5]
  form.skip_conflicts = false
  const baseD = new Date(tr.scheduled_start)
  baseD.setDate(baseD.getDate() + 13)
  form.until_date = baseD.toISOString().slice(0, 10)
  showVipSection.value = Boolean(tr.guest_name || tr.flight_code || tr.notes || tr.trip_category === 'EXTERNAL_GUEST')
  form.stops = Array.isArray(tr.itinerary_stops) ? JSON.parse(JSON.stringify(tr.itinerary_stops)) : []
  showStopsSection.value = form.stops.length > 0
  showSmartRecs.value = false
}

const openEditTripModal = (tr: any) => {
  hideFloatingTooltip()
  selectedTrip.value = null
  editingTripId.value = tr.id
  formError.value = ''
  populateFormFromTrip(tr)
  form.startLocal = fmtDateTimeLocal(new Date(tr.scheduled_start))
  form.endLocal = fmtDateTimeLocal(new Date(tr.scheduled_end))
  showCreate.value = true
}

const cloneTripNextDay = (tr: any) => {
  selectedTrip.value = null
  editingTripId.value = null
  formError.value = ''
  populateFormFromTrip(tr)
  form.booking_code = ''
  form.recurrence_freq = 'NONE'
  const s = new Date(tr.scheduled_start)
  const e = new Date(tr.scheduled_end)
  s.setDate(s.getDate() + 1)
  e.setDate(e.getDate() + 1)
  form.startLocal = fmtDateTimeLocal(s)
  form.endLocal = fmtDateTimeLocal(e)
  showCreate.value = true
  toast.info(t('toastClonedReady'))
}

const createReturnTripFrom = (tr: any) => {
  selectedTrip.value = null
  editingTripId.value = null
  formError.value = ''
  populateFormFromTrip(tr)
  form.booking_code = ''
  form.recurrence_freq = 'NONE'
  form.pickup_address = tr.dropoff_address
  form.pickup_lat = tr.dropoff_lat ?? null
  form.pickup_lng = tr.dropoff_lng ?? null
  form.dropoff_address = tr.pickup_address
  form.dropoff_lat = tr.pickup_lat ?? null
  form.dropoff_lng = tr.pickup_lng ?? null
  const prevEnd = new Date(tr.scheduled_end)
  const durationMs = Math.max(60 * 60_000, prevEnd.getTime() - new Date(tr.scheduled_start).getTime())
  const retStart = new Date(prevEnd.getTime() + 30 * 60_000)
  const retEnd = new Date(retStart.getTime() + durationMs)
  form.startLocal = fmtDateTimeLocal(retStart)
  form.endLocal = fmtDateTimeLocal(retEnd)
  showCreate.value = true
  toast.info(t('toastReturnReady'))
}

const quickSetTripStatus = async (tr: any, nextStatus: string) => {
  try {
    await apiFetch(`/dispatch/trips/${tr.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ status: nextStatus })
    })
    tr.status = nextStatus
    toast.success(t('toastStatusChanged'), te(nextStatus))
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  }
}

const openInspectModal = (tr: any) => {
  hideFloatingTooltip()
  selectedTrip.value = tr
  swapForm.backup_vehicle_id = ''
  swapForm.backup_driver_id = ''
  swapDriverLabel.value = ''
}

const openQuickTimeModal = (tr: any) => {
  hideFloatingTooltip()
  selectedTrip.value = null
  quickTimeTrip.value = tr
  quickTimeForm.startLocal = fmtDateTimeLocal(new Date(tr.scheduled_start))
  quickTimeForm.endLocal = fmtDateTimeLocal(new Date(tr.scheduled_end))
  quickTimeForm.recurrence_freq = 'NONE'
  const sDate = new Date(tr.scheduled_start)
  const isoWd = sDate.getDay() === 0 ? 7 : sDate.getDay()
  quickTimeForm.days_of_week = [isoWd]
  const uDate = new Date(sDate)
  uDate.setDate(uDate.getDate() + 13)
  quickTimeForm.until_date = uDate.toISOString().slice(0, 10)
  quickTimeForm.skip_holidays = true
  quickTimeForm.skip_conflicts = false
}

const submitQuickTimeModal = async () => {
  if (!quickTimeTrip.value) return
  if (quickTimeConflictMsg.value) {
    toast.error(t('toastErrorTitle'), quickTimeConflictMsg.value)
    return
  }
  quickTimeSubmitting.value = true
  const targetId = quickTimeTrip.value.id
  const titleSnap = quickTimeTrip.value.title
  try {
    await apiFetch(`/dispatch/trips/${targetId}`, {
      method: 'PATCH',
      body: JSON.stringify({
        scheduled_start: new Date(quickTimeForm.startLocal).toISOString(),
        scheduled_end: new Date(quickTimeForm.endLocal).toISOString()
      })
    })

    if (quickTimeForm.recurrence_freq !== 'NONE') {
      const repRes = await apiFetch(`/dispatch/trips/${targetId}/repeat`, {
        method: 'POST',
        body: JSON.stringify({
          frequency: quickTimeForm.recurrence_freq,
          days_of_week: quickTimeForm.days_of_week,
          until_date: quickTimeForm.until_date,
          skip_holidays: quickTimeForm.skip_holidays,
          skip_conflicts: quickTimeForm.skip_conflicts
        })
      })
      const cnt = repRes.data?.created_count ?? 0
      toast.success(t('toastSeriesRepeated', { count: cnt }), titleSnap)
    } else {
      toast.success(t('toastTripUpdated'), titleSnap)
    }

    quickTimeTrip.value = null
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    quickTimeSubmitting.value = false
  }
}

const promptDeleteTrip = (tr: any) => {
  hideFloatingTooltip()
  deleteScope.value = 'single'
  deleteTargetTrip.value = tr
}

const executeDeleteTrip = async () => {
  if (!deleteTargetTrip.value) return
  deletingSubmitting.value = true
  const target = deleteTargetTrip.value
  try {
    const scopeParam = target.recurrence_rule_id ? deleteScope.value : 'single'
    const res = await apiFetch(`/dispatch/trips/${target.id}?scope=${scopeParam}`, {
      method: 'DELETE'
    })
    const deletedCount = res.data?.deleted_count ?? 1
    toast.success(t('toastTripDeleted', { count: deletedCount }), target.title)
    deleteTargetTrip.value = null
    if (selectedTrip.value?.id === target.id) selectedTrip.value = null
    if (editingTripId.value === target.id) showCreate.value = false
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    deletingSubmitting.value = false
  }
}

const { reqText: reqDispText, reqSelect: reqDispSelect, phoneRule: dispPhoneRule, emailRule: dispEmailRule, endAfterStartRule: dispEndAfterStartRule } = useFieldValidators()

const tripFv = useFormValidation(() => ({
  trip_category: reqDispSelect(form.trip_category, t('fieldCustomerGroup')),
  title: reqDispText(form.title, t('fieldTripTitle')),
  passenger_contact_phone: dispPhoneRule(form.passenger_contact_phone, t('fieldContactPhone'), false),
  pickup_address: reqDispText(form.pickup_address, t('fieldPickupAddr')),
  dropoff_address: reqDispText(form.dropoff_address, t('fieldDropoffAddr')),
  guest_phone: dispPhoneRule(form.guest_phone, t('fieldPhone'), false),
  guest_email: dispEmailRule(form.guest_email, 'Email [M]', false),
  time_window: dispEndAfterStartRule(form.startLocal, form.endLocal)
}))

const blockFv = useFormValidation(() => ({
  block_type: reqDispSelect(blockForm.block_type, t('blockTypeLabel')),
  vehicle_id: blockForm.block_type !== 'DRIVER_LEAVE' ? reqDispSelect(blockForm.vehicle_id, t('blockPickVehicle')) : '',
  driver_id: blockForm.block_type === 'DRIVER_LEAVE' ? reqDispSelect(blockForm.driver_id, t('blockPickDriver')) : '',
  startLocal: reqDispText(blockForm.startLocal, t('blockFromTime')),
  endLocal: dispEndAfterStartRule(blockForm.startLocal, blockForm.endLocal),
  title: reqDispText(blockForm.title, t('blockTitleLabel'))
}))

watch(showCreate, (open) => {
  if (open) tripFv.reset()
})

watch(showBlockModal, (open) => {
  if (open) blockFv.reset()
})

const submitTripForm = async () => {
  if (submitting.value) return
  if (!tripFv.validateAll()) {
    formError.value = tripFv.firstError.value || t('reqMissingAlert')
    toast.error(t('reqMissingAlert'), formError.value)
    return
  }
  if (effectiveConflictMessage.value) {
    formError.value = effectiveConflictMessage.value
    toast.error(t('toastErrorTitle'), effectiveConflictMessage.value)
    return
  }
  formError.value = ''
  submitting.value = true
  try {
    const commonPayload = {
      booking_code: form.booking_code || null,
      trip_category: form.trip_category,
      required_language: form.required_language || null,
      vehicle_id: form.vehicle_id || null,
      driver_id: form.driver_id || null,
      ...(isDriverSubstituted.value ? { backup_reason: form.backup_reason.trim() || null } : {}),
      primary_passenger_id: form.primary_passenger_id || null,
      passenger_contact_phone: form.passenger_contact_phone || null,
      title: form.title,
      scheduled_start: new Date(form.startLocal).toISOString(),
      scheduled_end: new Date(form.endLocal).toISOString(),
      pickup_address: form.pickup_address,
      pickup_lat: form.pickup_lat,
      pickup_lng: form.pickup_lng,
      dropoff_address: form.dropoff_address,
      dropoff_lat: form.dropoff_lat,
      dropoff_lng: form.dropoff_lng,
      guest_name: form.guest_name || null,
      guest_company: form.guest_company || null,
      guest_phone: form.guest_phone || null,
      guest_email: form.guest_email.trim() || null,
      guest_lang: form.guest_lang || null,
      required_equipment: form.required_equipment || null,
      flight_code: form.flight_code || null,
      welcome_sign_text: form.welcome_sign_text || null,
      notes: form.notes || null,
      itinerary_stops: form.stops.filter(s => String(s.location || '').trim().length > 0)
    }

    const recurrencePayload =
      form.recurrence_freq !== 'NONE'
        ? {
            frequency: form.recurrence_freq,
            days_of_week: form.days_of_week,
            until_date: form.until_date,
            skip_holidays: form.skip_holidays,
            skip_conflicts: form.skip_conflicts
          }
        : null

    if (editingTripId.value) {
      await apiFetch(`/dispatch/trips/${editingTripId.value}`, {
        method: 'PATCH',
        body: JSON.stringify({
          ...commonPayload,
          clear_vehicle: !form.vehicle_id,
          clear_driver: !form.driver_id,
          clear_passenger: !form.primary_passenger_id,
          is_hold_keep: form.is_hold_keep
        })
      })
      if (recurrencePayload) {
        const repRes = await apiFetch(`/dispatch/trips/${editingTripId.value}/repeat`, {
          method: 'POST',
          body: JSON.stringify(recurrencePayload)
        })
        toast.success(t('toastSeriesRepeated', { count: repRes.data?.created_count ?? 0 }), form.title)
      } else {
        toast.success(t('toastTripUpdated'), form.title)
      }
    } else {
      await apiFetch('/dispatch/trips', {
        method: 'POST',
        body: JSON.stringify({
          ...commonPayload,
          is_hold_keep: form.is_hold_keep,
          recurrence: recurrencePayload
        })
      })
      toast.success(t('toastTripCreated'), form.title)
    }
    showCreate.value = false
    await loadSchedule()
  } catch (e: any) {
    formError.value = e.message
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    submitting.value = false
  }
}

const submitResourceBlock = async () => {
  if (savingBlock.value) return
  if (!blockFv.validateAll()) {
    toast.error(t('toastErrorTitle'), blockFv.firstError.value)
    return
  }
  savingBlock.value = true
  try {
    const res = await apiFetch('/dispatch/blocks', {
      method: 'POST',
      body: JSON.stringify({
        block_type: blockForm.block_type,
        vehicle_id: blockForm.block_type !== 'DRIVER_LEAVE' ? blockForm.vehicle_id : null,
        driver_id: blockForm.block_type === 'DRIVER_LEAVE' ? blockForm.driver_id : null,
        start_time: new Date(blockForm.startLocal).toISOString(),
        end_time: new Date(blockForm.endLocal).toISOString(),
        title: blockForm.title
      })
    })
    showBlockModal.value = false
    const affectedCodes: string[] = res.data?.affected_trip_codes || []
    if (affectedCodes.length > 0) {
      toast.info(
        t('toastBlockSaved'),
        `⚠️ Có ${affectedCodes.length} chuyến đang trùng khung giờ khóa (${affectedCodes.join(', ')}) — vui lòng đổi Xe/Tài xế Dự phòng (BU)!`
      )
    } else {
      toast.success(t('toastBlockSaved'), blockForm.title)
    }
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    savingBlock.value = false
  }
}

const markCustomerNotified = async (tripId: string) => {
  if (notifyingCustomer.value) return
  notifyingCustomer.value = true
  try {
    await apiFetch(`/dispatch/trips/${tripId}/notify-customer`, { method: 'POST' })
    toast.success(t('toastNotifiedM'))
    selectedTrip.value = null
    await loadSchedule()
  } finally {
    notifyingCustomer.value = false
  }
}

const directNotifTarget = ref<'TRIP_BOTH' | 'TRIP_DRIVER' | 'TRIP_CUSTOMER'>('TRIP_BOTH')
const directNotifMessage = ref('')
const sendingDirectNotif = ref(false)

const sendDirectTripNotification = async () => {
  if (!selectedTrip.value || !directNotifMessage.value.trim() || sendingDirectNotif.value) return
  sendingDirectNotif.value = true
  try {
    await apiFetch('/notifications/send', {
      method: 'POST',
      body: JSON.stringify({
        target_mode: directNotifTarget.value,
        trip_id: selectedTrip.value.id,
        title: selectedTrip.value.title,
        message: directNotifMessage.value.trim(),
        severity: 'INFO'
      })
    })
    directNotifMessage.value = ''
    toast.success(
      locale.value === 'ja' ? '通知を送信しました' : locale.value === 'en' ? 'Notification sent!' : 'Đã gửi thông báo trực tiếp!'
    )
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    sendingDirectNotif.value = false
  }
}

const executeSwapBackup = async () => {
  if (!selectedTrip.value || !swapForm.backup_vehicle_id || swappingBackup.value) return
  swappingBackup.value = true
  try {
    await apiFetch(`/dispatch/trips/${selectedTrip.value.id}/swap-backup`, {
      method: 'POST',
      body: JSON.stringify({
        backup_vehicle_id: swapForm.backup_vehicle_id,
        backup_driver_id: swapForm.backup_driver_id || null,
        reason: swapForm.reason || te('BACKUP_SWAPPED'),
        notify_customer_now: true
      })
    })
    toast.success(t('toastSwappedBu'))
    selectedTrip.value = null
    await loadSchedule()
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    swappingBackup.value = false
  }
}

const cancelSelectedTrip = async () => {
  if (!selectedTrip.value || cancellingTrip.value) return
  cancellingTrip.value = true
  try {
    await apiFetch(`/dispatch/trips/${selectedTrip.value.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ status: 'CANCELLED' })
    })
    toast.info(t('toastTripCancelled'), selectedTrip.value.title)
    selectedTrip.value = null
    await loadSchedule()
  } finally {
    cancellingTrip.value = false
  }
}

const loadDimensionEntities = async (targetPage = 1, append = false) => {
  if (dimension.value === 'QUEUE') return
  if (append) entityLoadingMore.value = true
  else entityLoading.value = true

  try {
    const params = new URLSearchParams()
    params.set('page', String(targetPage))
    params.set('limit', '30')
    if (searchKeyword.value.trim()) params.set('q', searchKeyword.value.trim())

    let endpoint = '/masters/vehicles'
    if (dimension.value === 'VEHICLE') {
      endpoint = '/masters/vehicles'
      if (filterBranch.value) params.set('branch', filterBranch.value)
      if (filterVehicleCat.value) params.set('category', filterVehicleCat.value)
    } else if (dimension.value === 'DRIVER') {
      endpoint = '/masters/drivers'
      if (filterBranch.value) params.set('branch', filterBranch.value)
    } else if (dimension.value === 'CUSTOMER') {
      endpoint = '/masters/customers'
    }

    const res = await apiFetch(`${endpoint}?${params.toString()}`)
    const rows = Array.isArray(res.data) ? res.data : []
    rawEntities.value = append ? [...rawEntities.value, ...rows] : rows
    entityPage.value = res.meta?.page ?? targetPage
    entityTotal.value = res.meta?.total ?? rawEntities.value.length
    entityHasMore.value = Boolean(res.meta?.has_more)
  } finally {
    entityLoading.value = false
    entityLoadingMore.value = false
  }
}

const loadMoreEntities = () => {
  if (!entityLoading.value && !entityLoadingMore.value && entityHasMore.value) {
    loadDimensionEntities(entityPage.value + 1, true)
  }
}

const onMatrixScroll = () => {
  hideFloatingTooltip()
  const el = matrixScrollRef.value
  if (!el || entityLoading.value || entityLoadingMore.value || !entityHasMore.value) return
  if (el.scrollTop + el.clientHeight >= el.scrollHeight - 80) {
    loadDimensionEntities(entityPage.value + 1, true)
  }
}

const switchDimension = (nextDim: DimensionType) => {
  if (dimension.value === nextDim) return
  dimension.value = nextDim
  if (nextDim !== 'QUEUE') {
    rawEntities.value = []
    loadDimensionEntities(1, false)
  }
}

const onMatrixSearchInput = () => {
  if (searchDebounce) clearTimeout(searchDebounce)
  searchDebounce = setTimeout(() => {
    loadDimensionEntities(1, false)
  }, 250)
}

const clearMatrixSearch = () => {
  searchKeyword.value = ''
  loadDimensionEntities(1, false)
}

const loadSchedule = async () => {
  const [y, m] = selectedDate.value.split('-').map(Number)
  const from = new Date(y, m - 1, -7)
  const to = new Date(y, m, 10)

  const [calRes, blkRes] = await Promise.all([
    apiFetch(`/dispatch/calendar?from=${from.toISOString()}&to=${to.toISOString()}`),
    apiFetch(`/dispatch/blocks?from=${from.toISOString()}&to=${to.toISOString()}`)
  ])
  trips.value = calRes.data
  blocks.value = blkRes.data

  // Deep-link support: ?trip_id=... opens inspector automatically once loaded
  const deepTripId = route.query.trip_id as string | undefined
  if (deepTripId && !selectedTrip.value) {
    const found = trips.value.find(x => x.id === deepTripId)
    if (found) openInspectModal(found)
  }
}

watch([filterBranch, filterVehicleCat], () => {
  loadDimensionEntities(1, false)
})

watch([selectedDate, lastEvent], () => {
  loadSchedule()
})

const onEscClose = (e: KeyboardEvent) => {
  if (e.key === 'Escape') {
    if (deleteTargetTrip.value) {
      deleteTargetTrip.value = null
      return
    }
    if (quickTimeTrip.value) {
      quickTimeTrip.value = null
      return
    }
    showCreate.value = false
    showBlockModal.value = false
    selectedTrip.value = null
    dragRange.active = false
  }
}

onMounted(() => {
  if (route.query.tab === 'QUEUE') {
    dimension.value = 'QUEUE'
  }
  loadSchedule()
  loadDimensionEntities(1, false)
  if (import.meta.client) {
    window.addEventListener('keydown', onEscClose)
    window.addEventListener('mouseup', finishDragRange)
    nowInterval = setInterval(() => {
      nowTick.value = new Date()
    }, 60_000)
  }
})

onBeforeUnmount(() => {
  if (import.meta.client) {
    window.removeEventListener('keydown', onEscClose)
    window.removeEventListener('mouseup', finishDragRange)
    if (nowInterval) clearInterval(nowInterval)
  }
})
</script>

<style scoped>
.grid-cols-19 {
  grid-template-columns: repeat(19, minmax(0, 1fr));
}
.h-18 {
  height: 4.5rem;
}
.h-13 {
  height: 3.25rem;
}
.animate-slide-in-right {
  animation: slideInRight 0.2s cubic-bezier(0.16, 1, 0.3, 1);
}
@keyframes slideInRight {
  from {
    transform: translateX(100%);
  }
  to {
    transform: translateX(0);
  }
}
.drawer-fade-enter-active,
.drawer-fade-leave-active {
  transition: opacity 0.18s ease;
}
.drawer-fade-enter-from,
.drawer-fade-leave-to {
  opacity: 0;
}
</style>
