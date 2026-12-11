<template>
  <div class="rounded-xl bg-white border border-slate-200/95 shadow-2xs p-3 space-y-2">
    <!-- ===================================================================== -->
    <!-- ROW 1: DATE PICKER + QUICK DATE CHIPS + DURATION PILL                 -->
    <!-- ===================================================================== -->
    <div class="flex flex-wrap items-center justify-between gap-1.5">
      <div class="flex items-center gap-1.5 flex-wrap">
        <span class="w-4 h-4 rounded-full bg-blue-100 text-blue-700 font-extrabold text-[10px] inline-flex items-center justify-center shrink-0">2</span>
        <span class="text-xs font-extrabold text-slate-800 mr-0.5">{{ t('gcalDateLabel') }}</span>

        <div class="inline-flex items-center rounded-lg border border-slate-200 bg-white overflow-hidden h-7">
          <button
            type="button"
            @click="shiftBaseDate(-1)"
            class="px-1.5 h-full hover:bg-slate-50 text-[10px] font-bold text-slate-600 border-r border-slate-200"
          >
            ◀
          </button>
          <input
            :value="startDatePart"
            @change="onStartDateInput(($event.target as HTMLInputElement).value)"
            type="date"
            required
            class="px-2 h-full bg-white text-[11px] font-mono font-bold text-slate-900 outline-none"
          />
          <button
            type="button"
            @click="shiftBaseDate(1)"
            class="px-1.5 h-full hover:bg-slate-50 text-[10px] font-bold text-slate-600 border-l border-slate-200"
          >
            ▶
          </button>
        </div>

        <!-- Quick Date Shortcuts -->
        <button
          type="button"
          @click="setQuickDate('TODAY')"
          :class="[
            'px-2 py-0.5 rounded-md text-[10.5px] font-semibold border transition',
            isStartDateOffset(0)
              ? 'bg-blue-800 text-white border-blue-800 shadow-2xs'
              : 'bg-slate-50 hover:bg-blue-50 text-slate-700 border-slate-200'
          ]"
        >
          {{ t('gcalTodayChip') }}
        </button>
        <button
          type="button"
          @click="setQuickDate('TOMORROW')"
          :class="[
            'px-2 py-0.5 rounded-md text-[10.5px] font-semibold border transition',
            isStartDateOffset(1)
              ? 'bg-blue-800 text-white border-blue-800 shadow-2xs'
              : 'bg-slate-50 hover:bg-blue-50 text-slate-700 border-slate-200'
          ]"
        >
          {{ t('gcalTomorrowChip') }}
        </button>
      </div>

      <!-- Live Duration Pill + Multi-Day Toggle -->
      <div class="flex items-center gap-1.5">
        <span class="px-2 py-0.5 rounded-full bg-blue-50 border border-blue-200/80 text-blue-800 font-mono text-[10.5px] font-extrabold">
          ⏱ {{ formattedDurationBadge }}
        </span>
        <button
          type="button"
          @click="toggleMultiDay"
          :class="[
            'px-2 py-0.5 rounded-md text-[10.5px] font-semibold border transition',
            isMultiDay
              ? 'bg-indigo-600 text-white border-indigo-600'
              : 'bg-slate-50 hover:bg-slate-100 text-slate-600 border-slate-200'
          ]"
        >
          {{ t('gcalMultiDayToggle') }}
        </button>
      </div>
    </div>

    <!-- ===================================================================== -->
    <!-- ROW 2: START TIME -> END TIME SELECTORS + COMPACT QUICK SLOTS         -->
    <!-- ===================================================================== -->
    <div :class="['grid gap-2 items-end', isMultiDay ? 'grid-cols-1 sm:grid-cols-3' : 'grid-cols-1 sm:grid-cols-2']">
      <div>
        <label class="text-[11px] font-semibold text-slate-600 block mb-1">{{ t('gcalStartClock') }} <span class="text-rose-500">*</span></label>
        <UiSelect
          :model-value="startTimePart"
          :options="startClockOptions"
          searchable
          compact
          @update:model-value="onStartClockChange"
        />
      </div>

      <div>
        <label class="text-[11px] font-semibold text-slate-600 block mb-1">{{ t('gcalEndClock') }} <span class="text-rose-500">*</span></label>
        <UiSelect
          :model-value="endTimePart"
          :options="endClockOptions"
          searchable
          compact
          @update:model-value="onEndClockChange"
        />
      </div>

      <div v-if="isMultiDay">
        <label class="text-[11px] font-semibold text-indigo-700 block mb-1">{{ t('gcalEndDateLabel') }} <span class="text-rose-500">*</span></label>
        <input
          :value="endDatePart"
          :min="startDatePart"
          @change="touchedWindow = true; onEndDateInput(($event.target as HTMLInputElement).value)"
          @focusout="touchedWindow = true"
          type="date"
          required
          :class="['ui-input-sm font-mono text-xs', windowError ? 'ui-input-error' : '']"
        />
      </div>
    </div>

    <p v-if="windowError" class="text-[11px] font-semibold text-rose-600 flex items-center gap-1">
      <span>⚠</span>
      <span>{{ windowError }}</span>
    </p>

    <!-- ===================================================================== -->
    <!-- ROW 3: COMPACT 1-LINE SHIFT & DURATION SHORTCUTS                      -->
    <!-- ===================================================================== -->
    <div class="flex flex-wrap items-center gap-1 pt-0.5">
      <button
        v-for="tpl in shiftTemplates"
        :key="tpl.id"
        type="button"
        @click="applyShiftWindow(tpl.start, tpl.end)"
        :class="[
          'px-2 py-0.5 rounded-md text-[10px] font-semibold border transition',
          !isMultiDay && startTimePart === tpl.start && endTimePart === tpl.end
            ? 'bg-blue-800 text-white border-blue-800'
            : 'bg-slate-50 hover:bg-blue-50 hover:text-blue-700 text-slate-600 border-slate-200'
        ]"
      >
        {{ tpl.label }}
      </button>
      <span class="text-slate-200 mx-0.5">|</span>
      <button
        v-for="dur in quickDurations"
        :key="dur.mins"
        type="button"
        @click="applyDurationMins(dur.mins)"
        :class="[
          'px-1.5 py-0.5 rounded-md text-[10px] font-semibold border transition',
          durationMinutes === dur.mins
            ? 'bg-blue-800 text-white border-blue-800'
            : 'bg-slate-50 hover:bg-blue-50 text-slate-600 border-slate-200'
        ]"
      >
        {{ dur.label }}
      </button>
      <button
        type="button"
        @click="nudgeWindow(-30)"
        class="px-1.5 py-0.5 rounded-md bg-slate-50 hover:bg-slate-100 border border-slate-200 text-[10px] font-mono font-bold text-slate-600 transition"
      >
        {{ t('gcalNudgeMinus30') }}
      </button>
      <button
        type="button"
        @click="nudgeWindow(30)"
        class="px-1.5 py-0.5 rounded-md bg-slate-50 hover:bg-slate-100 border border-slate-200 text-[10px] font-mono font-bold text-slate-600 transition"
      >
        {{ t('gcalNudgePlus30') }}
      </button>
    </div>

    <!-- Optional Slot for Live Conflict Pre-Check Banner -->
    <slot name="conflict-banner" />

    <!-- ===================================================================== -->
    <!-- ROW 4: COLLAPSIBLE RECURRENCE BUILDER                                 -->
    <!-- ===================================================================== -->
    <div v-if="showRecurrence" class="pt-2 border-t border-slate-100">
      <button
        type="button"
        @click="expandRecurrence = !expandRecurrence"
        class="w-full flex items-center justify-between gap-2 px-2.5 py-1.5 rounded-lg bg-slate-50 hover:bg-slate-100 border border-slate-200/80 text-[11px] font-semibold text-slate-700 transition"
      >
        <span class="flex items-center gap-1.5">
          <Repeat class="w-3.5 h-3.5 text-blue-800 shrink-0" />
          <span>{{ t('recurrenceTitle') }}</span>
          <span
            v-if="recurrenceFreq !== 'NONE'"
            class="px-1.5 py-0.2 rounded-full bg-emerald-100 text-emerald-800 text-[10px] font-bold"
          >
            {{ t('recPreviewCountBadge', { count: estimatedOccurrenceCount }) }}
          </span>
          <span v-else class="text-[10.5px] text-slate-400 font-normal">
            ({{ locale === 'ja' ? '繰り返しなし' : locale === 'en' ? 'Does not repeat' : 'Chạy 1 lần' }})
          </span>
        </span>
        <span class="text-[10px] text-slate-400">{{ isRecurrenceOpen ? '▲' : '▼' }}</span>
      </button>

      <div v-if="isRecurrenceOpen" class="pt-2.5 space-y-2">
        <div :class="['grid gap-2', recurrenceFreq !== 'NONE' ? 'grid-cols-1 sm:grid-cols-2' : 'grid-cols-1']">
          <UiSelect
            :model-value="recurrenceFreq"
            :options="recurrencePresetOptions"
            :searchable="false"
            compact
            @update:model-value="onRecurrenceFreqChange"
          />

          <div v-if="recurrenceFreq !== 'NONE'" class="space-y-1">
            <div class="flex items-center gap-1.5">
              <span class="text-[11px] font-semibold text-slate-600 whitespace-nowrap">{{ t('recUntilDateLabel') }}</span>
              <input
                :value="untilDate"
                :min="startDatePart"
                @change="touchedUntil = true; emit('update:untilDate', ($event.target as HTMLInputElement).value); emit('change')"
                @focusout="touchedUntil = true"
                type="date"
                required
                :class="['ui-input-sm font-mono text-xs flex-1', untilDateError ? 'ui-input-error' : '']"
              />
            </div>
            <p v-if="untilDateError" class="text-[11px] font-semibold text-rose-600 flex items-center gap-1">
              <span>⚠</span>
              <span>{{ untilDateError }}</span>
            </p>
          </div>
        </div>

        <!-- Google Calendar Circular Weekday Selector (Shown for CUSTOM or WEEKLY) -->
        <div v-if="recurrenceFreq === 'CUSTOM' || recurrenceFreq === 'WEEKLY'" class="space-y-1">
          <div class="text-[11px] font-semibold text-slate-600">{{ t('recPickWeekdaysLabel') }}</div>
          <div class="flex items-center gap-1.5 flex-wrap">
            <button
              v-for="wd in weekdayButtons"
              :key="wd.iso"
              type="button"
              @click="toggleWeekday(wd.iso)"
              :class="[
                'w-7 h-7 rounded-full text-[11px] font-extrabold transition flex items-center justify-center border',
                daysOfWeek.includes(wd.iso)
                  ? 'bg-blue-800 text-white border-blue-800 shadow-xs'
                  : 'bg-white hover:bg-blue-50 text-slate-600 border-slate-200'
              ]"
            >
              {{ wd.short }}
            </button>
          </div>
        </div>

        <!-- Quick Repeat-Until Range Presets + Holiday & Conflict Toggles -->
        <div v-if="recurrenceFreq !== 'NONE'" class="space-y-1.5 pt-0.5">
          <div class="flex flex-wrap items-center gap-1.5">
            <button
              v-for="rng in untilRangeChips"
              :key="rng.id"
              type="button"
              @click="applyUntilPreset(rng.id)"
              class="px-2 py-0.5 rounded-md bg-slate-50 hover:bg-blue-50 text-blue-700 border border-blue-200 text-[10px] font-semibold transition"
            >
              {{ rng.label }}
            </button>
          </div>

          <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <UiSwitch
              compact
              :model-value="skipHolidays"
              :label="t('skipHolidays')"
              @update:model-value="emit('update:skipHolidays', $event)"
            />
            <UiSwitch
              compact
              :model-value="skipConflicts"
              :label="t('recSkipConflictsSwitch')"
              @update:model-value="emit('update:skipConflicts', $event)"
            />
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { CalendarDays, Repeat } from 'lucide-vue-next'
import type { UiOption } from '~/components/UiSelect.vue'

const props = withDefaults(
  defineProps<{
    startLocal: string
    endLocal: string
    recurrenceFreq?: string
    daysOfWeek?: number[]
    untilDate?: string
    skipHolidays?: boolean
    skipConflicts?: boolean
    showRecurrence?: boolean
  }>(),
  {
    recurrenceFreq: 'NONE',
    daysOfWeek: () => [1, 2, 3, 4, 5],
    untilDate: '',
    skipHolidays: true,
    skipConflicts: false,
    showRecurrence: true
  }
)

const emit = defineEmits<{
  (e: 'update:startLocal', val: string): void
  (e: 'update:endLocal', val: string): void
  (e: 'update:recurrenceFreq', val: string): void
  (e: 'update:daysOfWeek', val: number[]): void
  (e: 'update:untilDate', val: string): void
  (e: 'update:skipHolidays', val: boolean): void
  (e: 'update:skipConflicts', val: boolean): void
  (e: 'change'): void
}>()

const { t, locale } = useAppState()
const expandRecurrence = ref(false)
const isRecurrenceOpen = computed(() => expandRecurrence.value || props.recurrenceFreq !== 'NONE')
const touchedWindow = ref(false)
const touchedUntil = ref(false)

const windowError = computed(() => {
  const s = new Date(props.startLocal).getTime()
  const e = new Date(props.endLocal).getTime()
  if (Number.isNaN(s) || Number.isNaN(e)) {
    return locale.value === 'ja'
      ? '開始日時と終了日時を正しく選択してください'
      : locale.value === 'en'
      ? 'Please select valid start and end times'
      : 'Vui lòng chọn đầy đủ ngày giờ bắt đầu và kết thúc hợp lệ'
  }
  if (e <= s) {
    return locale.value === 'ja'
      ? '終了日時は開始日時より後に設定してください'
      : locale.value === 'en'
      ? 'End time must be later than start time'
      : 'Thời gian kết thúc phải sau thời gian bắt đầu'
  }
  return ''
})

const untilDateError = computed(() => {
  if (props.recurrenceFreq === 'NONE') return ''
  if (!props.untilDate) {
    return locale.value === 'ja'
      ? '繰り返し終了日を選択してください'
      : locale.value === 'en'
      ? 'Please choose a repeat until date'
      : 'Vui lòng chọn ngày kết thúc lặp'
  }
  if (props.untilDate < startDatePart.value) {
    return locale.value === 'ja'
      ? '終了日は開始日以降にしてください'
      : locale.value === 'en'
      ? 'Repeat until date must be on or after start date'
      : 'Ngày kết thúc lặp phải từ ngày bắt đầu trở đi'
  }
  return ''
})

const pad2 = (n: number) => String(n).padStart(2, '0')

const toDateStr = (d: Date) =>
  `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`

const fmtLocalIso = (d: Date) =>
  `${toDateStr(d)}T${pad2(d.getHours())}:${pad2(d.getMinutes())}`

const startDatePart = computed(() => (props.startLocal || '').slice(0, 10) || toDateStr(new Date()))
const startTimePart = computed(() => (props.startLocal || '').slice(11, 16) || '08:00')
const endDatePart = computed(() => (props.endLocal || '').slice(0, 10) || startDatePart.value)
const endTimePart = computed(() => (props.endLocal || '').slice(11, 16) || '09:00')

const manualMultiDay = ref(false)
const isMultiDay = computed(() => manualMultiDay.value || endDatePart.value > startDatePart.value)

const durationMinutes = computed(() => {
  const s = new Date(props.startLocal)
  const e = new Date(props.endLocal)
  if (Number.isNaN(s.getTime()) || Number.isNaN(e.getTime())) return 60
  return Math.max(15, Math.round((e.getTime() - s.getTime()) / 60_000))
})

const formatDurationHuman = (mins: number) => {
  if (mins < 60) return t('gcalDurMins', { m: mins })
  const h = Math.floor(mins / 60)
  const m = mins % 60
  if (m === 0) return t('gcalDurHours', { h })
  return t('gcalDurHoursMins', { h, m })
}

const formattedDurationBadge = computed(() => formatDurationHuman(durationMinutes.value))

// Generate 15-minute clock slots (00:00 -> 23:45), ensuring custom minutes are always preserved
const base15MinSlots = Array.from({ length: 96 }, (_, idx) => {
  const totalM = idx * 15
  return `${pad2(Math.floor(totalM / 60))}:${pad2(totalM % 60)}`
})

const timeToMins = (hhmm: string) => {
  const [h, m] = hhmm.split(':').map(Number)
  return (h || 0) * 60 + (m || 0)
}

const startClockOptions = computed<UiOption[]>(() => {
  const set = new Set(base15MinSlots)
  if (startTimePart.value) set.add(startTimePart.value)
  return Array.from(set)
    .sort()
    .map(hm => ({ value: hm, label: hm }))
})

const endClockOptions = computed<UiOption[]>(() => {
  const set = new Set(base15MinSlots)
  if (endTimePart.value) set.add(endTimePart.value)
  const startM = timeToMins(startTimePart.value)
  const sameDay = !isMultiDay.value

  return Array.from(set)
    .sort()
    .filter(hm => !sameDay || timeToMins(hm) > startM)
    .map(hm => {
      const diff = sameDay
        ? timeToMins(hm) - startM
        : (Math.max(1, Math.round((new Date(endDatePart.value).getTime() - new Date(startDatePart.value).getTime()) / 86_400_000)) * 1440) + timeToMins(hm) - startM
      return {
        value: hm,
        label: diff > 0 ? `${hm} (${formatDurationHuman(diff)})` : hm
      }
    })
})

// Google Calendar auto-shift: changing Start Time preserves the current trip duration!
const onStartClockChange = (nextHm: string) => {
  const prevDur = durationMinutes.value
  const nextStart = new Date(`${startDatePart.value}T${nextHm}:00`)
  if (Number.isNaN(nextStart.getTime())) return
  const nextEnd = new Date(nextStart.getTime() + prevDur * 60_000)
  emit('update:startLocal', `${startDatePart.value}T${nextHm}`)
  emit('update:endLocal', fmtLocalIso(nextEnd))
}

const onEndClockChange = (nextHm: string) => {
  const targetEndDate = isMultiDay.value ? endDatePart.value : startDatePart.value
  let candidateEnd = new Date(`${targetEndDate}T${nextHm}:00`)
  const curStart = new Date(`${startDatePart.value}T${startTimePart.value}:00`)
  if (candidateEnd <= curStart) {
    candidateEnd = new Date(curStart.getTime() + 30 * 60_000)
  }
  emit('update:endLocal', fmtLocalIso(candidateEnd))
}

const onStartDateInput = (nextDate: string) => {
  if (!nextDate) return
  const prevDur = durationMinutes.value
  const nextStart = new Date(`${nextDate}T${startTimePart.value}:00`)
  if (Number.isNaN(nextStart.getTime())) return
  const nextEnd = new Date(nextStart.getTime() + prevDur * 60_000)
  emit('update:startLocal', `${nextDate}T${startTimePart.value}`)
  emit('update:endLocal', fmtLocalIso(nextEnd))
  if (props.untilDate && props.untilDate < nextDate) {
    const u = new Date(`${nextDate}T00:00:00`)
    u.setDate(u.getDate() + 14)
    emit('update:untilDate', toDateStr(u))
  }
}

const onEndDateInput = (nextEndDate: string) => {
  if (!nextEndDate || nextEndDate < startDatePart.value) return
  let nextEnd = new Date(`${nextEndDate}T${endTimePart.value}:00`)
  const curStart = new Date(`${startDatePart.value}T${startTimePart.value}:00`)
  if (nextEnd <= curStart) {
    nextEnd = new Date(curStart.getTime() + 60 * 60_000)
  }
  emit('update:endLocal', fmtLocalIso(nextEnd))
}

const toggleMultiDay = () => {
  if (isMultiDay.value) {
    manualMultiDay.value = false
    const startM = timeToMins(startTimePart.value)
    const endM = Math.min(23 * 60 + 45, startM + 60)
    const eh = `${pad2(Math.floor(endM / 60))}:${pad2(endM % 60)}`
    emit('update:endLocal', `${startDatePart.value}T${eh}`)
  } else {
    manualMultiDay.value = true
    const d = new Date(`${startDatePart.value}T00:00:00`)
    d.setDate(d.getDate() + 1)
    emit('update:endLocal', `${toDateStr(d)}T${endTimePart.value}`)
  }
}

const shiftBaseDate = (deltaDays: number) => {
  const d = new Date(`${startDatePart.value}T00:00:00`)
  if (Number.isNaN(d.getTime())) return
  d.setDate(d.getDate() + deltaDays)
  onStartDateInput(toDateStr(d))
}

const isStartDateOffset = (offsetDays: number) => {
  const d = new Date()
  d.setDate(d.getDate() + offsetDays)
  return startDatePart.value === toDateStr(d)
}

const setQuickDate = (kind: 'TODAY' | 'TOMORROW' | 'NEXT_MON') => {
  const d = new Date()
  if (kind === 'TOMORROW') {
    d.setDate(d.getDate() + 1)
  } else if (kind === 'NEXT_MON') {
    const day = d.getDay()
    const add = day === 0 ? 1 : 8 - day
    d.setDate(d.getDate() + add)
  }
  onStartDateInput(toDateStr(d))
}

const shiftTemplates = computed(() => [
  { id: 'am_pick', label: t('gcalShiftMorningPickup'), start: '07:00', end: '08:30' },
  { id: 'am_half', label: t('gcalShiftMorningHalf'), start: '08:00', end: '12:00' },
  { id: 'pm_half', label: t('gcalShiftAfternoonHalf'), start: '13:00', end: '17:30' },
  { id: 'pm_drop', label: t('gcalShiftEveningDrop'), start: '17:00', end: '18:30' },
  { id: 'full_day', label: t('gcalShiftOfficeDay'), start: '08:00', end: '17:00' }
])

const quickDurations = computed(() => [
  { mins: 30, label: t('dur30m') },
  { mins: 60, label: t('dur1h') },
  { mins: 120, label: t('dur2h') },
  { mins: 240, label: t('dur4h') }
])

const applyShiftWindow = (sHm: string, eHm: string) => {
  manualMultiDay.value = false
  emit('update:startLocal', `${startDatePart.value}T${sHm}`)
  emit('update:endLocal', `${startDatePart.value}T${eHm}`)
}

const applyDurationMins = (mins: number) => {
  const s = new Date(`${startDatePart.value}T${startTimePart.value}:00`)
  if (Number.isNaN(s.getTime())) return
  const e = new Date(s.getTime() + mins * 60_000)
  manualMultiDay.value = toDateStr(e) > startDatePart.value
  emit('update:endLocal', fmtLocalIso(e))
}

const nudgeWindow = (deltaMins: number) => {
  const s = new Date(props.startLocal)
  const e = new Date(props.endLocal)
  if (Number.isNaN(s.getTime()) || Number.isNaN(e.getTime())) return
  const ns = new Date(s.getTime() + deltaMins * 60_000)
  const ne = new Date(e.getTime() + deltaMins * 60_000)
  emit('update:startLocal', fmtLocalIso(ns))
  emit('update:endLocal', fmtLocalIso(ne))
}

// =========================================================================
// GOOGLE CALENDAR RECURRENCE LOGIC
// =========================================================================
const weekdayButtons = computed(() => [
  { iso: 1, short: t('wdsMon'), full: t('wdMon') },
  { iso: 2, short: t('wdsTue'), full: t('wdTue') },
  { iso: 3, short: t('wdsWed'), full: t('wdWed') },
  { iso: 4, short: t('wdsThu'), full: t('wdThu') },
  { iso: 5, short: t('wdsFri'), full: t('wdFri') },
  { iso: 6, short: t('wdsSat'), full: t('wdSat') },
  { iso: 7, short: t('wdsSun'), full: t('wdSun') }
])

const currentStartIsoWeekday = computed(() => {
  const d = new Date(`${startDatePart.value}T00:00:00`)
  if (Number.isNaN(d.getTime())) return 1
  return d.getDay() === 0 ? 7 : d.getDay()
})

const currentWeekdayFullName = computed(() => {
  const found = weekdayButtons.value.find(w => w.iso === currentStartIsoWeekday.value)
  return found ? found.full : t('wdMon')
})

const recurrencePresetOptions = computed<UiOption[]>(() => [
  { value: 'NONE', label: t('recNone') },
  { value: 'DAILY', label: t('recDaily') },
  { value: 'WEEKDAYS', label: t('recWeekdays') },
  { value: 'MON_SAT', label: t('recMonSat') },
  { value: 'WEEKLY', label: t('recWeeklyOnDay', { day: currentWeekdayFullName.value }) },
  { value: 'CUSTOM', label: t('recCustomDays') }
])

const onRecurrenceFreqChange = (nextFreq: string) => {
  emit('update:recurrenceFreq', nextFreq)
  if (nextFreq === 'WEEKDAYS') {
    emit('update:daysOfWeek', [1, 2, 3, 4, 5])
  } else if (nextFreq === 'MON_SAT') {
    emit('update:daysOfWeek', [1, 2, 3, 4, 5, 6])
  } else if (nextFreq === 'WEEKLY') {
    emit('update:daysOfWeek', [currentStartIsoWeekday.value])
  } else if (nextFreq === 'CUSTOM' && (!props.daysOfWeek || props.daysOfWeek.length === 0)) {
    emit('update:daysOfWeek', [currentStartIsoWeekday.value])
  }
  if (nextFreq !== 'NONE' && (!props.untilDate || props.untilDate <= startDatePart.value)) {
    applyUntilPreset('2W')
  }
}

const toggleWeekday = (iso: number) => {
  const cur = Array.isArray(props.daysOfWeek) ? [...props.daysOfWeek] : []
  const idx = cur.indexOf(iso)
  if (idx >= 0) {
    if (cur.length <= 1) return // Keep at least 1 day selected
    cur.splice(idx, 1)
  } else {
    cur.push(iso)
    cur.sort((a, b) => a - b)
  }
  emit('update:daysOfWeek', cur)
  if (props.recurrenceFreq === 'WEEKLY' && cur.length > 1) {
    emit('update:recurrenceFreq', 'CUSTOM')
  }
}

const untilRangeChips = computed(() => [
  { id: 'END_WEEK' as const, label: t('recRangeEndWeek') },
  { id: '2W' as const, label: t('recRange2Weeks') },
  { id: 'END_MONTH' as const, label: t('recRangeEndMonth') },
  { id: '1M' as const, label: t('recRange1Month') }
])

const applyUntilPreset = (preset: 'END_WEEK' | '2W' | 'END_MONTH' | '1M') => {
  const base = new Date(`${startDatePart.value}T00:00:00`)
  if (Number.isNaN(base.getTime())) return
  const target = new Date(base)

  if (preset === 'END_WEEK') {
    const wd = target.getDay() === 0 ? 7 : target.getDay()
    target.setDate(target.getDate() + (7 - wd))
  } else if (preset === '2W') {
    target.setDate(target.getDate() + 13)
  } else if (preset === 'END_MONTH') {
    target.setMonth(target.getMonth() + 1, 0)
  } else {
    target.setMonth(target.getMonth() + 1)
  }
  emit('update:untilDate', toDateStr(target))
}

const estimatedOccurrenceCount = computed(() => {
  if (props.recurrenceFreq === 'NONE') return 1
  const sDate = new Date(`${startDatePart.value}T00:00:00`)
  const uDate = new Date(`${(props.untilDate || startDatePart.value)}T00:00:00`)
  if (Number.isNaN(sDate.getTime()) || Number.isNaN(uDate.getTime()) || uDate < sDate) return 1

  let count = 0
  const cur = new Date(sDate)
  let safety = 0
  while (cur <= uDate && safety < 185) {
    safety++
    const iso = cur.getDay() === 0 ? 7 : cur.getDay()
    const ok =
      props.recurrenceFreq === 'DAILY' ||
      (props.recurrenceFreq === 'WEEKDAYS' && iso >= 1 && iso <= 5) ||
      (props.recurrenceFreq === 'MON_SAT' && iso >= 1 && iso <= 6) ||
      ((props.recurrenceFreq === 'WEEKLY' || props.recurrenceFreq === 'CUSTOM') && props.daysOfWeek.includes(iso))
    if (ok) count++
    cur.setDate(cur.getDate() + 1)
  }
  return Math.max(1, count)
})
</script>
