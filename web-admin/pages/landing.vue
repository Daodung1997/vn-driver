<template>
  <div class="min-h-screen bg-gradient-to-br from-slate-900 via-blue-900 to-indigo-950 flex items-center justify-center text-white text-sm font-bold">
    Redirecting to VnDriveZ Landing Page...
  </div>
</template>

<script setup lang="ts">
definePageMeta({
  layout: false
})

await navigateTo('/welcome', { replace: true })
</script>
