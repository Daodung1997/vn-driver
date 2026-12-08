<template>
  <div class="space-y-4">
    <MasterModuleBar :resource="resource" mode="edit" />

    <div v-if="loading" class="bg-white rounded-2xl border border-slate-200 p-10">
      <div class="animate-pulse h-8 w-1/3 bg-slate-200 rounded mb-4"></div>
      <div class="animate-pulse h-40 bg-slate-100 rounded-xl"></div>
    </div>

    <MasterEntityForm
      v-else-if="record"
      :resource="resource"
      mode="edit"
      :record-id="recordId"
      :initial-data="record"
      :cancel-url="`/masters/${resource}/${recordId}`"
      @saved="onUpdated"
    />
  </div>
</template>

<script setup lang="ts">
import type { MasterResourceSlug } from '~/components/MasterModuleBar.vue'

const route = useRoute()
const { apiFetch } = useAppState()

const resource = computed(() => String(route.params.resource || 'accounts') as MasterResourceSlug)
const recordId = computed(() => String(route.params.id || ''))
const apiBase = computed(() => (resource.value === 'accounts' ? '/masters/users' : `/masters/${resource.value}`))

const loading = ref(true)
const record = ref<any>(null)

const loadExisting = async () => {
  loading.value = true
  try {
    const res = await apiFetch(`${apiBase.value}/${recordId.value}`)
    const d = res.data
    record.value = d.account || d.vehicle || d.driver || d.customer || d.company || d
  } finally {
    loading.value = false
  }
}

const onUpdated = () => {
  navigateTo(`/masters/${resource.value}/${recordId.value}`)
}

onMounted(() => loadExisting())
</script>
