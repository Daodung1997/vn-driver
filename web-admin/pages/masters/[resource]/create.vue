<template>
  <div class="space-y-4">
    <MasterModuleBar :resource="resource" mode="create" />

    <MasterEntityForm
      :resource="resource"
      mode="create"
      :cancel-url="`/masters/${resource}`"
      @saved="onCreated"
    />
  </div>
</template>

<script setup lang="ts">
import type { MasterResourceSlug } from '~/components/MasterModuleBar.vue'

const route = useRoute()
const validSlugs: MasterResourceSlug[] = ['accounts', 'vehicles', 'drivers', 'customers', 'companies', 'locations']
const resource = computed<MasterResourceSlug>(() => {
  const s = String(route.params.resource || 'accounts') as MasterResourceSlug
  return validSlugs.includes(s) ? s : 'accounts'
})

const onCreated = (createdId?: string) => {
  if (createdId) {
    navigateTo(`/masters/${resource.value}/${createdId}`)
  } else {
    navigateTo(`/masters/${resource.value}`)
  }
}
</script>
