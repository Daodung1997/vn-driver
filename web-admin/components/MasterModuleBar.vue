<template>
  <div class="ui-card overflow-hidden">
    <!-- Top Row: Full-Width Module Menu -->
    <div class="p-2 sm:p-2.5 bg-white">
      <div class="w-full flex flex-nowrap lg:flex-wrap items-center gap-1 bg-slate-100/90 p-1 rounded-xl border border-slate-200/70 overflow-x-auto no-scrollbar">
        <NuxtLink
          v-for="m in modulesList"
          :key="m.slug"
          :to="`/masters/${m.slug}`"
          :class="[
            'inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition-all whitespace-nowrap shrink-0',
            resource === m.slug
              ? 'bg-blue-800 text-white shadow-xs'
              : 'text-slate-600 hover:text-slate-900 hover:bg-white/80'
          ]"
        >
          <component :is="m.icon" :class="['w-3.5 h-3.5 shrink-0', resource === m.slug ? 'text-white' : 'text-slate-400']" />
          <span>{{ m.shortLabel }}</span>
        </NuxtLink>
      </div>
    </div>

    <!-- Bottom Row: Dedicated Structured Breadcrumb Strip -->
    <nav
      aria-label="Breadcrumb"
      class="px-3 sm:px-4 py-2 bg-slate-50/90 border-t border-slate-200/80 flex flex-wrap items-center justify-between gap-2 text-xs text-slate-500 font-medium"
    >
      <div class="flex flex-wrap items-center gap-1.5 min-w-0">
        <NuxtLink
          to="/masters/accounts"
          class="inline-flex items-center gap-1.5 hover:text-blue-800 transition shrink-0"
        >
          <Database class="w-3.5 h-3.5 text-blue-800 shrink-0" />
          <span>{{ t('masterBreadcrumbRoot') }}</span>
        </NuxtLink>
        <ChevronRight class="w-3.5 h-3.5 text-slate-300 shrink-0" />
        <NuxtLink
          :to="`/masters/${resource}`"
          :class="[
            'transition truncate',
            mode === 'list' ? 'font-bold text-blue-700' : 'hover:text-blue-800 font-semibold text-slate-700'
          ]"
        >
          {{ currentModuleLabel }}
        </NuxtLink>
        <template v-if="mode !== 'list'">
          <ChevronRight class="w-3.5 h-3.5 text-slate-300 shrink-0" />
          <span class="px-2 py-0.5 rounded-md bg-blue-50 border border-blue-200/70 text-blue-700 font-bold text-[11px] truncate max-w-[240px] sm:max-w-none">
            {{ mode === 'create' ? t('bcCreate') : mode === 'detail' ? (recordTitle || t('bcDetail')) : t('bcEdit') }}
          </span>
        </template>
      </div>

      <NuxtLink
        v-if="mode !== 'list'"
        :to="`/masters/${resource}`"
        class="text-[11px] font-bold text-slate-600 hover:text-blue-700 inline-flex items-center gap-1 shrink-0 transition"
      >
        <span>← {{ locale === 'ja' ? '一覧へ戻る' : locale === 'en' ? 'Back to List' : 'Quay lại danh sách' }}</span>
      </NuxtLink>
    </nav>
  </div>
</template>

<script setup lang="ts">
import {
  ChevronRight,
  Database,
  ShieldCheck,
  Car,
  UserCheck,
  Users,
  Building2,
  MapPin,
  GitBranch,
  Smartphone,
  Clock
} from 'lucide-vue-next'

export type MasterResourceSlug =
  | 'accounts'
  | 'vehicles'
  | 'drivers'
  | 'customers'
  | 'companies'
  | 'locations'
  | 'branches'
  | 'app-versions'
  | 'auto-rules'

const props = withDefaults(
  defineProps<{
    resource: MasterResourceSlug
    mode?: 'list' | 'create' | 'detail' | 'edit'
    recordTitle?: string
  }>(),
  {
    mode: 'list'
  }
)

const { t, locale } = useAppState()

const stripLeadingEmoji = (s: string) => s.replace(/^[^\p{L}\p{N}]+\s*/u, '')

const modulesList = computed(() => [
  { slug: 'accounts' as const, icon: ShieldCheck, shortLabel: stripLeadingEmoji(t('tabMasterAccounts')) },
  { slug: 'vehicles' as const, icon: Car, shortLabel: stripLeadingEmoji(t('tabMasterVehicles')) },
  { slug: 'drivers' as const, icon: UserCheck, shortLabel: stripLeadingEmoji(t('tabMasterDrivers')) },
  { slug: 'customers' as const, icon: Users, shortLabel: stripLeadingEmoji(t('tabMasterCustomers')) },
  { slug: 'companies' as const, icon: Building2, shortLabel: stripLeadingEmoji(t('masterCompTitle')) },
  { slug: 'locations' as const, icon: MapPin, shortLabel: stripLeadingEmoji(t('tabMasterCompanies')) },
  {
    slug: 'branches' as const,
    icon: GitBranch,
    shortLabel:
      locale.value === 'ja'
        ? '拠点・チーム'
        : locale.value === 'en'
        ? 'Branches'
        : 'Chi nhánh'
  },
  {
    slug: 'app-versions' as const,
    icon: Smartphone,
    shortLabel:
      locale.value === 'ja'
        ? 'アプリ版管理'
        : locale.value === 'en'
        ? 'App Versions'
        : 'Phiên bản App'
  },
  {
    slug: 'auto-rules' as const,
    icon: Clock,
    shortLabel:
      locale.value === 'ja'
        ? '24h自動処理'
        : locale.value === 'en'
        ? '24h Auto-Rules'
        : 'Đối soát 24h'
  }
])

const currentModuleLabel = computed(() => {
  const found = modulesList.value.find(x => x.slug === props.resource)
  return found ? found.shortLabel : props.resource
})
</script>
