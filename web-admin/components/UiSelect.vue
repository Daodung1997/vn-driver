<template>
  <div ref="rootRef" class="relative" @focusout="onRootFocusOut">
    <div
      @click="onTriggerClick"
      @keydown="onTriggerKeydown"
      :tabindex="isOpen && isSearchEnabled ? -1 : 0"
      role="combobox"
      :aria-expanded="isOpen"
      :class="[
        'w-full flex items-center justify-between gap-2 border bg-white text-left transition-all duration-150 outline-none',
        compact ? 'rounded-lg px-2.5 h-8 text-xs' : 'rounded-xl px-3.5 h-10 text-xs',
        invalid
          ? 'border-rose-500 ring-4 ring-rose-500/12'
          : isOpen
          ? 'border-blue-800 ring-4 ring-blue-500/12 shadow-xs'
          : compact && modelValue !== '' && modelValue !== null && modelValue !== undefined
          ? 'border-blue-400 bg-blue-50/25 hover:border-blue-500 shadow-2xs cursor-pointer select-none'
          : 'border-slate-200/95 hover:border-blue-300 focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15 shadow-2xs cursor-pointer select-none'
      ]"
    >
      <!-- Inline quick search when open & searchable -->
      <div v-if="isOpen && isSearchEnabled" class="flex items-center gap-2 min-w-0 flex-1">
        <Search class="w-3.5 h-3.5 text-blue-800 shrink-0" />
        <input
          ref="searchInputRef"
          v-model="searchQuery"
          @keydown="onMenuKeydown"
          @click.stop
          type="text"
          autocomplete="off"
          :placeholder="selectedOption ? selectedOption.label : (placeholder || t('searchQuickPlaceholder'))"
          class="w-full bg-transparent text-xs font-medium text-slate-900 placeholder-slate-400 outline-none"
        />
      </div>

      <div v-else class="flex items-center gap-2 min-w-0 flex-1">
        <span
          v-if="selectedOption?.dotColor"
          class="w-2.5 h-2.5 rounded-full shrink-0"
          :style="{ backgroundColor: selectedOption.dotColor }"
        ></span>
        <span :class="['truncate font-semibold', selectedOption ? 'text-slate-800' : 'text-slate-400']">
          {{ selectedOption ? selectedOption.label : (placeholder || t('selectPlaceholder')) }}
        </span>
      </div>

      <div class="flex items-center gap-1 shrink-0">
        <button
          v-if="isOpen && searchQuery"
          type="button"
          @mousedown.prevent.stop="searchQuery = ''"
          class="p-0.5 rounded-md text-slate-400 hover:text-slate-700"
        >
          <X class="w-3.5 h-3.5" />
        </button>
        <button
          type="button"
          tabindex="-1"
          @mousedown.prevent.stop="toggleOpenBtn"
          class="p-0.5 rounded-md text-slate-400 hover:text-slate-700"
        >
          <ChevronDown :class="['w-3.5 h-3.5 shrink-0 transition-transform duration-150', isOpen ? 'rotate-180 text-blue-800' : '']" />
        </button>
      </div>
    </div>

    <!-- Floating Portal Dropdown (Never clipped by overflow-hidden cards or modals!) -->
    <Teleport to="body">
      <Transition name="pop-fade">
        <div
          v-if="isOpen"
          ref="dropdownRef"
          :style="floatingStyle"
          @mousedown.stop
          class="fixed bg-white rounded-xl border border-slate-200/95 shadow-2xl ring-1 ring-slate-900/5 z-[9999] py-1 overflow-y-auto overscroll-contain select-none"
        >
          <div v-if="filteredOptions.length === 0" class="px-3 py-4 text-center text-xs text-slate-400">
            {{ t('noMatchingData') }}
          </div>

          <button
            v-for="(opt, idx) in filteredOptions"
            :key="String(opt.value)"
            :data-ui-opt-idx="idx"
            type="button"
            :disabled="opt.disabled"
            @mouseenter="highlightedIndex = idx"
            @click="choose(opt)"
            :class="[
              'w-full px-3 py-2 text-left text-xs flex items-center justify-between gap-2 transition',
              opt.disabled
                ? 'opacity-50 cursor-not-allowed'
                : idx === highlightedIndex
                ? 'bg-blue-50 text-blue-700 font-bold'
                : opt.value === modelValue
                ? 'bg-blue-50/50 text-blue-700 font-bold'
                : 'text-slate-700 hover:bg-slate-50 font-medium'
            ]"
          >
            <div class="flex items-center gap-2 min-w-0">
              <span
                v-if="opt.dotColor"
                class="w-2.5 h-2.5 rounded-full shrink-0"
                :style="{ backgroundColor: opt.dotColor }"
              ></span>
              <div class="truncate">
                <div class="truncate">{{ opt.label }}</div>
                <div v-if="opt.sub" class="text-[10px] text-slate-400 font-normal truncate">{{ opt.sub }}</div>
              </div>
            </div>
            <Check v-if="opt.value === modelValue" class="w-3.5 h-3.5 text-blue-800 shrink-0" />
          </button>
        </div>
      </Transition>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import { ChevronDown, Check, Search, X } from 'lucide-vue-next'

export interface UiOption {
  value: string | number
  label: string
  sub?: string
  dotColor?: string
  disabled?: boolean
}

const props = withDefaults(
  defineProps<{
    modelValue: string | number
    options: UiOption[]
    placeholder?: string
    compact?: boolean
    invalid?: boolean
    searchable?: boolean
  }>(),
  {
    compact: false,
    invalid: false,
    searchable: undefined
  }
)

const emit = defineEmits<{
  (e: 'update:modelValue', val: any): void
  (e: 'change', val: any): void
  (e: 'blur'): void
}>()

const { t } = useAppState()
const isOpen = ref(false)
const searchQuery = ref('')
const highlightedIndex = ref(0)

const rootRef = ref<HTMLElement | null>(null)
const dropdownRef = ref<HTMLElement | null>(null)
const searchInputRef = ref<HTMLInputElement | null>(null)
const floatingStyle = ref<Record<string, string>>({})

const isSearchEnabled = computed(() =>
  props.searchable !== undefined ? props.searchable : props.options.length >= 6
)

const selectedOption = computed(() => props.options.find(o => o.value === props.modelValue))

const filteredOptions = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  if (!q) return props.options
  return props.options.filter(o => `${o.label} ${o.sub || ''}`.toLowerCase().includes(q))
})

watch(searchQuery, () => {
  highlightedIndex.value = 0
})

const updateFloatingPosition = () => {
  if (!import.meta.client || !rootRef.value || !isOpen.value) return
  const rect = rootRef.value.getBoundingClientRect()
  const vw = window.innerWidth
  const vh = window.innerHeight

  const width = Math.min(Math.max(rect.width, 210), vw - 16)
  const left = Math.max(8, Math.min(rect.left, vw - width - 8))

  const spaceBelow = vh - rect.bottom - 12
  const spaceAbove = rect.top - 12
  const openUpward = spaceBelow < 220 && spaceAbove > spaceBelow
  const maxHeight = Math.min(264, Math.max(150, openUpward ? spaceAbove : spaceBelow))

  if (openUpward) {
    floatingStyle.value = {
      left: `${left}px`,
      width: `${width}px`,
      maxHeight: `${maxHeight}px`,
      bottom: `${vh - rect.top + 6}px`
    }
  } else {
    floatingStyle.value = {
      left: `${left}px`,
      width: `${width}px`,
      maxHeight: `${maxHeight}px`,
      top: `${rect.bottom + 6}px`
    }
  }
}

const scrollHighlightedIntoView = () => {
  nextTick(() => {
    const el = dropdownRef.value?.querySelector(`[data-ui-opt-idx="${highlightedIndex.value}"]`) as HTMLElement | null
    el?.scrollIntoView({ block: 'nearest' })
  })
}

const openMenu = () => {
  if (isOpen.value) {
    if (isSearchEnabled.value) searchInputRef.value?.focus()
    return
  }
  searchQuery.value = ''
  isOpen.value = true
  const curIdx = props.options.findIndex(o => o.value === props.modelValue)
  highlightedIndex.value = curIdx >= 0 ? curIdx : 0
  updateFloatingPosition()
  nextTick(() => {
    updateFloatingPosition()
    scrollHighlightedIntoView()
    if (isSearchEnabled.value) searchInputRef.value?.focus()
  })
}

const closeMenu = () => {
  if (!isOpen.value) return
  isOpen.value = false
  searchQuery.value = ''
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
  if (!isOpen.value) openMenu()
  else if (!isSearchEnabled.value) closeMenu()
  else searchInputRef.value?.focus()
}

const toggleOpenBtn = () => {
  if (isOpen.value) closeMenu()
  else openMenu()
}

const choose = (opt: UiOption) => {
  if (opt.disabled) return
  emit('update:modelValue', opt.value)
  emit('change', opt.value)
  closeMenu()
}

const onMenuKeydown = (e: KeyboardEvent) => {
  const maxIdx = filteredOptions.value.length - 1
  if (e.key === 'ArrowDown') {
    e.preventDefault()
    if (maxIdx < 0) return
    highlightedIndex.value = highlightedIndex.value < maxIdx ? highlightedIndex.value + 1 : 0
    scrollHighlightedIntoView()
  } else if (e.key === 'ArrowUp') {
    e.preventDefault()
    if (maxIdx < 0) return
    highlightedIndex.value = highlightedIndex.value > 0 ? highlightedIndex.value - 1 : maxIdx
    scrollHighlightedIntoView()
  } else if (e.key === 'Enter') {
    e.preventDefault()
    e.stopPropagation()
    const opt = filteredOptions.value[highlightedIndex.value]
    if (opt && !opt.disabled) choose(opt)
  } else if (e.key === 'Escape') {
    e.preventDefault()
    e.stopPropagation()
    closeMenu()
  } else if (e.key === 'Tab') {
    closeMenu()
  }
}

const onTriggerKeydown = (e: KeyboardEvent) => {
  if (!isOpen.value) {
    if (e.key === 'Enter' || e.key === ' ' || e.key === 'ArrowDown') {
      e.preventDefault()
      openMenu()
    }
    return
  }
  onMenuKeydown(e)
}

const onDocMouseDown = (e: MouseEvent) => {
  if (!isOpen.value) return
  const target = e.target as Node
  if (rootRef.value?.contains(target) || dropdownRef.value?.contains(target)) return
  closeMenu()
}

const onCaptureKeydown = (e: KeyboardEvent) => {
  if (isOpen.value && e.key === 'Escape') {
    e.preventDefault()
    e.stopPropagation()
    closeMenu()
  }
}

const onViewportChange = () => {
  if (isOpen.value) updateFloatingPosition()
}

onMounted(() => {
  if (import.meta.client) {
    document.addEventListener('mousedown', onDocMouseDown)
    window.addEventListener('keydown', onCaptureKeydown, true)
    window.addEventListener('resize', onViewportChange)
    window.addEventListener('scroll', onViewportChange, true)
  }
})

onBeforeUnmount(() => {
  if (import.meta.client) {
    document.removeEventListener('mousedown', onDocMouseDown)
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
