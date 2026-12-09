export default defineNuxtRouteMiddleware(async (to) => {
  if (!import.meta.client) return

  const { user, accessToken, refreshToken, initFromStorage, refreshSession, clearSession, isWebAdminRole } = useAppState()
  if (!accessToken.value) {
    initFromStorage()
  }

  if (user.value && !isWebAdminRole(user.value.role)) {
    clearSession()
  }

  const isPublicRoute =
    to.path.startsWith('/auth/') ||
    to.path.startsWith('/install') ||
    to.path === '/welcome' ||
    to.path === '/landing'

  if (!accessToken.value && refreshToken.value && !isPublicRoute) {
    await refreshSession()
  }

  if (user.value && !isWebAdminRole(user.value.role)) {
    clearSession()
  }

  if (!accessToken.value && !isPublicRoute) {
    return navigateTo('/auth/login')
  }

  if (accessToken.value && to.path === '/auth/login') {
    return navigateTo('/')
  }
})
