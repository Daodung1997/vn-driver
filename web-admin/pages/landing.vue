<template>
  <div class="min-h-screen bg-gradient-to-br from-blue-800 via-indigo-700 to-sky-600 flex items-center justify-center text-white text-sm font-bold">
    Redirecting to VnDriveZ Landing Page...
  </div>
</template>

<script setup lang="ts">
definePageMeta({
  layout: false
})

await navigateTo('/welcome', { replace: true })
</script>
