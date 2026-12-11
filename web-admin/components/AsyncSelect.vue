<template>
  <div ref="rootRef" class="relative" @focusout="onRootFocusOut">
    <!-- Inline Combobox Trigger (Turns directly into instant search input when open!) -->
    <div
      @click="onTriggerClick"
      @keydown="onTriggerKeydown"
      :tabindex="isOpen ? -1 : 0"
      role="combobox"
      :aria-expanded="isOpen"
      :class="[
        'w-full flex items-center justify-between gap-2 border bg-white transition-all duration-150 outline-none',
        compact ? 'rounded-lg px-2.5 min-h-[32px] h-8 py-0.5' : 'rounded-xl px-3.5 min-h-[40px] py-1.5',
        invalid
          ? 'border-rose-500 ring-4 ring-rose-500/12'
          : isOpen
          ? 'border-blue-800 ring-4 ring-blue-500/12 shadow-xs cursor-text'
          : compact && modelValue
          ? 'border-blue-400 bg-blue-50/25 hover:border-blue-500 shadow-2xs cursor-pointer select-none'
          : 'border-slate-200/95 hover:border-blue-300 focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15 shadow-2xs cursor-pointer select-none'
      ]"
    >
      <!-- OPEN STATE: Direct Inline Search Input (0ms focus, zero lost keystrokes!) -->
      <div v-if="isOpen" class="flex items-center gap-2 min-w-0 flex-1">
        <Search class="w-3.5 h-3.5 text-blue-800 shrink-0" />
        <input
          ref="searchInputRef"
          v-model="searchQuery"
          @input="onSearchInput"
          @keydown="onInputKeydown"
          @click.stop
          type="text"
          autocomplete="off"
          :placeholder="selectedDisplay ? selectedDisplay.label : resolvedSearchPlaceholder"
          class="w-full bg-transparent text-xs font-medium text-slate-900 placeholder-slate-400 outline-none"
        />
      </div>

      <!-- CLOSED STATE: Selected Value or Placeholder -->
      <div v-else class="flex items-center gap-2 min-w-0 flex-1">
        <template v-if="selectedDisplay">
          <span
            v-if="selectedDisplay.badge"
            :class="['px-1.5 py-0.5 rounded text-[10px] font-bold shrink-0', selectedDisplay.badgeClass || 'bg-blue-50 text-blue-700']"
          >
            {{ selectedDisplay.badge }}
          </span>
          <div class="min-w-0 flex-1">
            <div class="flex items-center gap-1.5 min-w-0">
              <span class="text-xs font-semibold text-slate-900 truncate">{{ selectedDisplay.label }}</span>
              <span
                v-if="selectedDisplay.statusBadge"
                :class="['px-1.5 py-0.2 rounded text-[9.5px] font-bold shrink-0', selectedDisplay.statusBadgeClass || 'bg-rose-100 text-rose-700']"
              >
                {{ selectedDisplay.statusBadge }}
              </span>
            </div>
            <div v-if="selectedDisplay.sub && !compact" class="text-[10px] text-slate-500 truncate">{{ selectedDisplay.sub }}</div>
          </div>
        </template>
        <span v-else class="text-xs text-slate-400 truncate">{{ resolvedPlaceholder }}</span>
      </div>

      <!-- Right Action Icons -->
      <div class="flex items-center gap-1 shrink-0">
        <Loader2 v-if="loading && isOpen" class="w-3.5 h-3.5 text-blue-800 animate-spin" />
        <button
          v-else-if="isOpen && searchQuery"
          type="button"
          @mousedown.prevent.stop="resetSearch"
          class="p-0.5 rounded-md text-slate-400 hover:text-slate-700 hover:bg-slate-100 transition"
        >
          <X class="w-3.5 h-3.5" />
        </button>
        <button
          v-else-if="clearable && modelValue"
          type="button"
          @mousedown.prevent.stop="clearSelection"
          class="p-0.5 rounded-md text-slate-400 hover:text-rose-600 hover:bg-rose-50 transition"
          :title="t('clearSelection')"
        >
          <X class="w-3.5 h-3.5" />
        </button>
        <button
          type="button"
          tabindex="-1"
          @mousedown.prevent.stop="toggleDropdownButton"
          class="p-0.5 rounded-md text-slate-400 hover:text-slate-700 transition"
        >
          <ChevronDown :class="['w-3.5 h-3.5 transition-transform duration-150', isOpen ? 'rotate-180 text-blue-800' : '']" />
        </button>
      </div>
    </div>

    <!-- Floating Portal Dropdown (Never clipped by overflow-hidden cards or drawer footers!) -->
    <Teleport to="body">
      <Transition name="pop-fade">
        <div
          v-if="isOpen"
          ref="dropdownRef"
          :style="floatingStyle"
          @mousedown.stop
          class="fixed bg-white rounded-2xl border border-slate-200/95 shadow-2xl ring-1 ring-slate-900/5 z-[9999] overflow-hidden flex flex-col select-none"
        >
          <!-- Optional Empty/Default Choice Row -->
          <button
            v-if="emptyOptionLabel && !searchQuery.trim()"
            type="button"
            @click="clearSelection"
            @mouseenter="highlightedIndex = -1"
            :class="[
              'px-3.5 py-2 text-left text-xs border-b border-slate-100 flex items-center justify-between transition shrink-0',
              highlightedIndex === -1
                ? 'bg-blue-50 text-blue-700 font-bold'
                : !modelValue
                ? 'bg-blue-50/50 text-blue-700 font-bold'
                : 'text-slate-500 hover:bg-slate-50'
            ]"
          >
            <span class="truncate">{{ emptyOptionLabel }}</span>
            <Check v-if="!modelValue" class="w-3.5 h-3.5 text-blue-800 shrink-0" />
          </button>

          <!-- Scrollable Results List (Loads 30 items per batch on scroll bottom!) -->
          <div
            ref="listRef"
            @scroll="onListScroll"
            :style="{ maxHeight: `${maxListHeightPx}px` }"
            class="overflow-y-auto overscroll-contain divide-y divide-slate-50"
          >
            <!-- Skeleton Loading on Initial Fetch -->
            <div v-if="loading && visibleEntries.length === 0" class="p-3 space-y-2.5">
              <div v-for="n in 4" :key="n" class="animate-pulse flex items-center gap-2.5">
                <div class="w-10 h-5 rounded bg-slate-200"></div>
                <div class="flex-1 space-y-1.5">
                  <div class="h-3 bg-slate-200 rounded w-3/4"></div>
                  <div class="h-2.5 bg-slate-100 rounded w-1/2"></div>
                </div>
              </div>
            </div>

            <!-- Empty State -->
            <div v-else-if="!loading && visibleEntries.length === 0" class="p-6 text-center text-xs text-slate-400">
              {{ t('noMatchingData') }}
            </div>

            <!-- Option Items -->
            <button
              v-for="(entry, idx) in visibleEntries"
              :key="entry.id"
              :data-opt-idx="idx"
              type="button"
              :disabled="entry.opt.disabled"
              @mouseenter="highlightedIndex = idx"
              @click="selectItem(entry.raw, entry.opt)"
              :class="[
                'w-full px-3.5 py-2 text-left flex items-center justify-between gap-2.5 transition',
                entry.opt.disabled
                  ? 'opacity-55 cursor-not-allowed bg-slate-50/60'
                  : idx === highlightedIndex
                  ? 'bg-blue-50/90'
                  : entry.id === modelValue
                  ? 'bg-blue-50/50'
                  : 'hover:bg-slate-50'
              ]"
            >
              <div class="min-w-0 flex-1">
                <div class="flex items-center gap-1.5 flex-wrap">
                  <span
                    v-if="entry.opt.badge"
                    :class="['px-1.5 py-0.5 rounded text-[10px] font-bold shrink-0', entry.opt.badgeClass || 'bg-slate-100 text-slate-700']"
                  >
                    {{ entry.opt.badge }}
                  </span>
                  <span :class="['text-xs truncate', entry.id === modelValue ? 'font-bold text-blue-700' : 'font-semibold text-slate-800']">
                    {{ entry.opt.label }}
                  </span>
                  <span
                    v-if="entry.opt.statusBadge"
                    :class="['px-1.5 py-0.5 rounded text-[9.5px] font-bold shrink-0', entry.opt.statusBadgeClass || 'bg-rose-100 text-rose-700']"
                  >
                    {{ entry.opt.statusBadge }}
                  </span>
                </div>
                <div v-if="entry.opt.sub" class="text-[11px] text-slate-500 truncate mt-0.5">
                  {{ entry.opt.sub }}
                </div>
              </div>
              <Check v-if="entry.id === modelValue" class="w-4 h-4 text-blue-800 shrink-0" />
            </button>

            <!-- Infinite Scroll Loader Row (Next 30 records) -->
            <div v-if="loadingMore" class="py-2 px-3 flex items-center justify-center gap-2 text-[11px] text-blue-800 font-semibold bg-blue-50/40">
              <Loader2 class="w-3.5 h-3.5 animate-spin" />
              <span>{{ t('loadingMoreBatch', { limit }) }}</span>
            </div>
          </div>

          <!-- Compact Pagination Status Footer -->
          <div class="px-3 py-1.5 bg-slate-50 border-t border-slate-100 flex items-center justify-between text-[10px] text-slate-500 shrink-0">
            <span>{{ t('showingRecords', { shown: visibleEntries.length, total: Math.max(total, visibleEntries.length) }) }}</span>
            <span v-if="hasMore" class="text-blue-800 font-semibold">{{ t('scrollToLoadMore', { limit }) }}</span>
            <span v-else-if="visibleEntries.length > 0" class="text-emerald-600 font-semibold">{{ t('allLoaded') }}</span>
          </div>
        </div>
      </Transition>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import { Search, ChevronDown, Check, X, Loader2 } from 'lucide-vue-next'

export interface FormattedAsyncOption {
  label: string
  sub?: string
  badge?: string
  badgeClass?: string
  statusBadge?: string
  statusBadgeClass?: string
  disabled?: boolean
}

const props = withDefaults(
  defineProps<{
    modelValue: string | null | undefined
    endpoint: string
    valueKey?: string
    limit?: number
    placeholder?: string
    searchPlaceholder?: string
    emptyOptionLabel?: string
    clearable?: boolean
    compact?: boolean
    invalid?: boolean
    initialLabel?: string
    extraParams?: Record<string, string | undefined>
    formatItem?: (raw: any) => FormattedAsyncOption
  }>(),
  {
    valueKey: 'id',
    limit: 30,
    clearable: true,
    compact: false,
    invalid: false
  }
)

const emit = defineEmits<{
  (e: 'update:modelValue', val: string): void
  (e: 'select', rawItem: any | null): void
  (e: 'change', val: string): void
  (e: 'blur'): void
}>()

const { apiFetch, t } = useAppState()

const resolvedPlaceholder = computed(() => props.placeholder || t('selectPlaceholder'))
const resolvedSearchPlaceholder = computed(() => props.searchPlaceholder || t('searchQuickPlaceholder'))

const rootRef = ref<HTMLElement | null>(null)
const dropdownRef = ref<HTMLElement | null>(null)
const searchInputRef = ref<HTMLInputElement | null>(null)
const listRef = ref<HTMLElement | null>(null)

const isOpen = ref(false)
const items = ref<any[]>([])
const cachedSelectedRaw = ref<any | null>(null)
const searchQuery = ref('')
const lastFetchedQuery = ref('')
const page = ref(1)
const total = ref(0)
const hasMore = ref(false)
const loading = ref(false)
const loadingMore = ref(false)
const highlightedIndex = ref(0)

// Floating positioning state
const floatingStyle = ref<Record<string, string>>({})
const maxListHeightPx = ref(256)

let debounceTimer: ReturnType<typeof setTimeout> | null = null
let fetchSeq = 0

const getItemId = (raw: any): string => String(raw?.[props.valueKey] || raw?.id || '')

const formatOption = (raw: any): FormattedAsyncOption => {
  if (props.formatItem) return props.formatItem(raw)
  return {
    label: raw.plate_number || raw.full_name || raw.name || raw.name_vi || String(raw?.[props.valueKey] || ''),
    sub: raw.model || raw.email || raw.address || ''
  }
}

const formattedEntries = computed(() =>
  items.value.map(raw => ({
    raw,
    id: getItemId(raw),
    opt: formatOption(raw)
  }))
)

// Instant client-side filter while debounced server search is still in-flight
const visibleEntries = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  if (!q || q === lastFetchedQuery.value.toLowerCase()) {
    return formattedEntries.value
  }
  return formattedEntries.value.filter(({ opt }) => {
    const hay = `${opt.label} ${opt.sub || ''} ${opt.badge || ''}`.toLowerCase()
    return hay.includes(q)
  })
})

const selectedDisplay = computed<FormattedAsyncOption | null>(() => {
  if (!props.modelValue) return null
  const inList = items.value.find(x => getItemId(x) === props.modelValue)
  if (inList) return formatOption(inList)
  if (cachedSelectedRaw.value && getItemId(cachedSelectedRaw.value) === props.modelValue) {
    return formatOption(cachedSelectedRaw.value)
  }
  if (props.initialLabel) {
    return { label: props.initialLabel }
  }
  return { label: t('loadingItemInfo') }
})

const updateFloatingPosition = () => {
  if (!import.meta.client || !rootRef.value || !isOpen.value) return
  const rect = rootRef.value.getBoundingClientRect()
  const vw = window.innerWidth
  const vh = window.innerHeight

  const width = Math.min(Math.max(rect.width, 290), vw - 16)
  const left = Math.max(8, Math.min(rect.left, vw - width - 8))

  const spaceBelow = vh - rect.bottom - 12
  const spaceAbove = rect.top - 12
  const openUpward = spaceBelow < 240 && spaceAbove > spaceBelow

  const avail = Math.max(160, (openUpward ? spaceAbove : spaceBelow) - 68)
  maxListHeightPx.value = Math.min(272, avail)

  if (openUpward) {
    floatingStyle.value = {
      left: `${left}px`,
      width: `${width}px`,
      bottom: `${vh - rect.top + 6}px`
    }
  } else {
    floatingStyle.value = {
      left: `${left}px`,
      width: `${width}px`,
      top: `${rect.bottom + 6}px`
    }
  }
}

const buildQueryUrl = (targetPage: number, queryStr: string, singleId?: string) => {
  const params = new URLSearchParams()
  if (singleId) {
    params.set('id', singleId)
    params.set('limit', '1')
  } else {
    params.set('page', String(targetPage))
    params.set('limit', String(props.limit))
    if (queryStr) {
      params.set('q', queryStr)
    }
    if (props.extraParams) {
      Object.entries(props.extraParams).forEach(([k, v]) => {
        if (v) params.set(k, v)
      })
    }
  }
  return `${props.endpoint}?${params.toString()}`
}

const syncHighlightToSelected = () => {
  if (props.modelValue) {
    const idx = visibleEntries.value.findIndex(e => e.id === props.modelValue)
    if (idx >= 0) {
      highlightedIndex.value = idx
      return
    }
  }
  highlightedIndex.value = visibleEntries.value.length > 0 ? 0 : -1
}

const scrollHighlightedIntoView = () => {
  nextTick(() => {
    const listEl = listRef.value
    if (!listEl || highlightedIndex.value < 0) return
    const target = listEl.querySelector(`[data-opt-idx="${highlightedIndex.value}"]`) as HTMLElement | null
    target?.scrollIntoView({ block: 'nearest' })
  })
}

const fetchPage = async (targetPage: number, append = false) => {
  const seq = ++fetchSeq
  const qSnap = searchQuery.value.trim()
  if (append) loadingMore.value = true
  else loading.value = true

  try {
    const res = await apiFetch(buildQueryUrl(targetPage, qSnap))
    if (seq !== fetchSeq) return
    const rows = Array.isArray(res.data) ? res.data : []
    if (append) {
      const existingIds = new Set(items.value.map(getItemId))
      items.value = [...items.value, ...rows.filter((r: any) => !existingIds.has(getItemId(r)))]
    } else {
      items.value = rows
    }
    lastFetchedQuery.value = qSnap
    page.value = res.meta?.page ?? targetPage
    total.value = res.meta?.total ?? items.value.length
    hasMore.value = Boolean(res.meta?.has_more)
    if (!append) {
      syncHighlightToSelected()
      scrollHighlightedIntoView()
    }
  } catch {
    if (seq === fetchSeq) {
      if (!append) items.value = []
      hasMore.value = false
    }
  } finally {
    if (seq === fetchSeq) {
      loading.value = false
      loadingMore.value = false
    }
  }
}

const hydrateSelectedLabelIfNeeded = async () => {
  if (!props.modelValue || props.initialLabel) return
  if (items.value.some(x => getItemId(x) === props.modelValue)) return
  if (cachedSelectedRaw.value && getItemId(cachedSelectedRaw.value) === props.modelValue) return
  try {
    const res = await apiFetch(buildQueryUrl(1, '', props.modelValue))
    if (Array.isArray(res.data) && res.data.length > 0) {
      cachedSelectedRaw.value = res.data[0]
    }
  } catch {}
}

const openDropdown = () => {
  if (isOpen.value) {
    searchInputRef.value?.focus()
    return
  }
  isOpen.value = true
  updateFloatingPosition()
  // Focus immediately in 0ms BEFORE awaiting network fetch so user keystrokes are never dropped!
  nextTick(() => {
    updateFloatingPosition()
    searchInputRef.value?.focus()
  })
  if (items.value.length === 0 || lastFetchedQuery.value !== '') {
    searchQuery.value = ''
    fetchPage(1, false)
  } else {
    syncHighlightToSelected()
    scrollHighlightedIntoView()
  }
}

const closeDropdown = () => {
  if (!isOpen.value) return
  isOpen.value = false
  if (debounceTimer) {
    clearTimeout(debounceTimer)
    debounceTimer = null
  }
  // Clean search filter on close so next open starts fresh
  if (searchQuery.value) {
    searchQuery.value = ''
  }
  emit('blur')
}

const onRootFocusOut = (e: FocusEvent) => {
  if (isOpen.value) return
  const nextTarget = e.relatedTarget as Node | null
  if (nextTarget && (rootRef.value?.contains(nextTarget) || dropdownRef.value?.contains(nextTarget))) {
    return
  }
  emit('blur')
}

const onTriggerClick = () => {
  if (!isOpen.value) {
    openDropdown()
  } else {
    searchInputRef.value?.focus()
  }
}

const toggleDropdownButton = () => {
  if (isOpen.value) closeDropdown()
  else openDropdown()
}

const onTriggerKeydown = (e: KeyboardEvent) => {
  if (isOpen.value) return
  if (e.key === 'Enter' || e.key === ' ' || e.key === 'ArrowDown') {
    e.preventDefault()
    openDropdown()
  } else if (e.key.length === 1 && !e.ctrlKey && !e.metaKey && !e.altKey) {
    openDropdown()
  }
}

const onInputKeydown = (e: KeyboardEvent) => {
  const maxIdx = visibleEntries.value.length - 1
  const minIdx = props.emptyOptionLabel && !searchQuery.value.trim() ? -1 : 0

  if (e.key === 'ArrowDown') {
    e.preventDefault()
    if (maxIdx < minIdx) return
    highlightedIndex.value = highlightedIndex.value < maxIdx ? highlightedIndex.value + 1 : minIdx
    scrollHighlightedIntoView()
  } else if (e.key === 'ArrowUp') {
    e.preventDefault()
    if (maxIdx < minIdx) return
    highlightedIndex.value = highlightedIndex.value > minIdx ? highlightedIndex.value - 1 : maxIdx
    scrollHighlightedIntoView()
  } else if (e.key === 'Enter') {
    // Prevent accidental parent <form> submission when pressing Enter in search!
    e.preventDefault()
    e.stopPropagation()
    if (highlightedIndex.value === -1 && props.emptyOptionLabel && !searchQuery.value.trim()) {
      clearSelection()
    } else if (highlightedIndex.value >= 0 && highlightedIndex.value <= maxIdx) {
      const target = visibleEntries.value[highlightedIndex.value]
      if (target && !target.opt.disabled) {
        selectItem(target.raw, target.opt)
      }
    }
  } else if (e.key === 'Escape') {
    e.preventDefault()
    e.stopPropagation()
    closeDropdown()
  } else if (e.key === 'Tab') {
    closeDropdown()
  }
}

const onSearchInput = () => {
  highlightedIndex.value = 0
  if (debounceTimer) clearTimeout(debounceTimer)
  debounceTimer = setTimeout(() => {
    fetchPage(1, false)
  }, 180)
}

const resetSearch = () => {
  searchQuery.value = ''
  fetchPage(1, false)
  nextTick(() => searchInputRef.value?.focus())
}

const onListScroll = () => {
  const el = listRef.value
  if (!el || loading.value || loadingMore.value || !hasMore.value) return
  if (el.scrollTop + el.clientHeight >= el.scrollHeight - 48) {
    fetchPage(page.value + 1, true)
  }
}

const selectItem = (raw: any, opt?: FormattedAsyncOption) => {
  if (opt?.disabled) return
  const nextId = getItemId(raw)
  cachedSelectedRaw.value = raw
  emit('update:modelValue', nextId)
  emit('change', nextId)
  emit('select', raw)
  closeDropdown()
}

const clearSelection = () => {
  cachedSelectedRaw.value = null
  emit('update:modelValue', '')
  emit('change', '')
  emit('select', null)
  closeDropdown()
}

const onOutsideMouseDown = (e: MouseEvent) => {
  if (!isOpen.value) return
  const target = e.target as Node
  if (rootRef.value?.contains(target) || dropdownRef.value?.contains(target)) return
  closeDropdown()
}

const onCaptureKeydown = (e: KeyboardEvent) => {
  if (isOpen.value && e.key === 'Escape') {
    e.preventDefault()
    e.stopPropagation()
    closeDropdown()
  }
}

const onViewportChange = () => {
  if (isOpen.value) updateFloatingPosition()
}

watch(
  () => props.modelValue,
  () => {
    hydrateSelectedLabelIfNeeded()
  },
  { immediate: true }
)

watch(
  () => JSON.stringify(props.extraParams || {}),
  () => {
    items.value = []
    if (isOpen.value) fetchPage(1, false)
  }
)

onMounted(() => {
  if (import.meta.client) {
    document.addEventListener('mousedown', onOutsideMouseDown)
    window.addEventListener('keydown', onCaptureKeydown, true)
    window.addEventListener('resize', onViewportChange)
    window.addEventListener('scroll', onViewportChange, true)
  }
})

onBeforeUnmount(() => {
  if (debounceTimer) clearTimeout(debounceTimer)
  if (import.meta.client) {
    document.removeEventListener('mousedown', onOutsideMouseDown)
    window.removeEventListener('keydown', onCaptureKeydown, true)
    window.removeEventListener('resize', onViewportChange)
    window.removeEventListener('scroll', onViewportChange, true)
  }
})
</script>

<style scoped>
.pop-fade-enter-active,
.pop-fade-leave-active {
  transition: opacity 0.13s ease, transform 0.13s ease;
}
.pop-fade-enter-from,
.pop-fade-leave-to {
  opacity: 0;
  transform: translateY(-4px) scale(0.985);
}
</style>
