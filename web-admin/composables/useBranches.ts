export interface BranchRecord {
  id: string
  code: string
  name_vi: string
  name_ja?: string | null
  name_en?: string | null
  operating_region?: string | null
  manager_name?: string | null
  phone?: string | null
  address?: string | null
  dot_color: string
  lat?: number | null
  lng?: number | null
  is_active: boolean
  vehicle_count?: number
  driver_count?: number
}

const FALLBACK_BRANCHES: BranchRecord[] = [
  {
    id: 'fallback-hanoi',
    code: 'HANOI',
    name_vi: 'Chi nhánh Hà Nội',
    name_ja: 'ハノイ拠点',
    name_en: 'Hanoi Headquarters',
    dot_color: '#2563EB',
    lat: 21.0285,
    lng: 105.8542,
    is_active: true
  },
  {
    id: 'fallback-haiphong',
    code: 'HAIPHONG',
    name_vi: 'Đội xe Hải Phòng',
    name_ja: 'ハイフォン車両チーム',
    name_en: 'Haiphong Fleet Team',
    dot_color: '#0891B2',
    lat: 20.8449,
    lng: 106.6881,
    is_active: true
  }
]

let inflightBranchLoad: Promise<void> | null = null

export const useBranches = () => {
  const { apiFetch, accessToken, locale, t } = useAppState()
  const allBranches = useState<BranchRecord[]>('vndz_branches_all', () => [])
  const loadedOnce = useState<boolean>('vndz_branches_loaded', () => false)

  const loadBranches = async (force = false) => {
    if (!accessToken.value) return
    if (loadedOnce.value && !force) return
    if (inflightBranchLoad && !force) return inflightBranchLoad

    inflightBranchLoad = (async () => {
      try {
        const res = await apiFetch<{ success: boolean; data: BranchRecord[] }>(
          '/masters/branches?limit=100'
        )
        if (Array.isArray(res?.data) && res.data.length > 0) {
          allBranches.value = res.data
          loadedOnce.value = true
        }
      } catch {
        // Keep existing or fallback branches cleanly
      } finally {
        inflightBranchLoad = null
      }
    })()

    return inflightBranchLoad
  }

  onMounted(() => {
    if (accessToken.value && !loadedOnce.value) {
      loadBranches(false)
    }
  })

  const effectiveBranches = computed<BranchRecord[]>(() =>
    allBranches.value.length > 0 ? allBranches.value : FALLBACK_BRANCHES
  )

  const activeBranches = computed<BranchRecord[]>(() =>
    effectiveBranches.value.filter(b => b.is_active !== false)
  )

  const localizedName = (b: BranchRecord): string => {
    if (locale.value === 'ja') return b.name_ja || b.name_vi || b.code
    if (locale.value === 'en') return b.name_en || b.name_vi || b.code
    return b.name_vi || b.code
  }

  const branchLabel = (code?: string | null): string => {
    if (!code) return ''
    const norm = code.trim().toUpperCase()
    const found = effectiveBranches.value.find(b => b.code.toUpperCase() === norm)
    return found ? localizedName(found) : norm
  }

  const branchShortCode = (code?: string | null): string => {
    if (!code) return 'HN'
    const c = code.trim().toUpperCase()
    if (c === 'HANOI') return 'HN'
    if (c === 'HAIPHONG') return 'HP'
    if (c === 'BACNINH') return 'BN'
    if (c === 'DANANG') return 'ĐN'
    if (c === 'HCMC') return 'HCM'
    return c.slice(0, 4)
  }

  const branchSelectOptions = computed(() =>
    activeBranches.value.map(b => ({
      value: b.code,
      label: localizedName(b),
      dotColor: b.dot_color || '#2563EB'
    }))
  )

  const branchFilterOptions = computed(() => [
    { value: '', label: t('branchAll') },
    ...effectiveBranches.value.map(b => ({
      value: b.code,
      label: b.is_active ? localizedName(b) : `${localizedName(b)} (${locale.value === 'ja' ? '停止中' : locale.value === 'en' ? 'Paused' : 'Tạm ngưng'})`,
      dotColor: b.dot_color || '#2563EB'
    }))
  ])

  return {
    allBranches,
    activeBranches,
    effectiveBranches,
    loadBranches,
    localizedName,
    branchLabel,
    branchShortCode,
    branchSelectOptions,
    branchFilterOptions
  }
}
