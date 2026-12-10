<template>
  <div class="ui-card p-2 sm:p-2.5 flex flex-col lg:flex-row lg:items-center justify-between gap-2.5 lg:gap-3">
    <!-- Left: Clean Segmented Module Switcher (Scrollable Rail on Mobile/Tablet) -->
    <div class="w-full lg:w-auto flex flex-nowrap lg:flex-wrap items-center gap-1 bg-slate-100/90 p-1 rounded-xl border border-slate-200/70 overflow-x-auto no-scrollbar">
      <NuxtLink
        v-for="m in modulesList"
        :key="m.slug"
        :to="`/masters/${m.slug}`"
        :class="[
          'inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition-all whitespace-nowrap',
          resource === m.slug
            ? 'bg-blue-600 text-white shadow-xs'
            : 'text-slate-600 hover:text-slate-900 hover:bg-white/80'
        ]"
      >
        <component :is="m.icon" :class="['w-3.5 h-3.5 shrink-0', resource === m.slug ? 'text-white' : 'text-slate-400']" />
        <span>{{ m.shortLabel }}</span>
      </NuxtLink>
    </div>

    <!-- Right: Structured Breadcrumb Trail -->
    <nav class="px-2.5 py-1 flex items-center gap-1.5 text-xs text-slate-500 font-medium">
      <Database class="w-3.5 h-3.5 text-slate-400" />
      <span>{{ t('masterBreadcrumbRoot') }}</span>
      <ChevronRight class="w-3.5 h-3.5 text-slate-300" />
      <NuxtLink :to="`/masters/${resource}`" class="hover:text-blue-600 font-semibold text-slate-700 transition">
        {{ currentModuleLabel }}
      </NuxtLink>
      <template v-if="mode !== 'list'">
        <ChevronRight class="w-3.5 h-3.5 text-slate-300" />
        <span class="px-2 py-0.5 rounded-md bg-blue-50 text-blue-700 font-bold text-[11px]">
          {{ mode === 'create' ? t('bcCreate') : mode === 'detail' ? (recordTitle || t('bcDetail')) : t('bcEdit') }}
        </span>
      </template>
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
  Smartphone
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
  }
])

const currentModuleLabel = computed(() => {
  const found = modulesList.value.find(x => x.slug === props.resource)
  return found ? found.shortLabel : props.resource
})
</script>
