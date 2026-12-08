export default defineNuxtRouteMiddleware(async (to) => {
  if (!import.meta.client) return

  const { accessToken, refreshToken, initFromStorage, refreshSession } = useAppState()
  if (!accessToken.value) {
    initFromStorage()
  }

  const isPublicRoute =
    to.path.startsWith('/auth/') ||
    to.path === '/welcome' ||
    to.path === '/landing'

  if (!accessToken.value && refreshToken.value && !isPublicRoute) {
    await refreshSession()
  }

  if (!accessToken.value && !isPublicRoute) {
    return navigateTo('/auth/login')
  }

  if (accessToken.value && to.path === '/auth/login') {
    return navigateTo('/')
  }
})
