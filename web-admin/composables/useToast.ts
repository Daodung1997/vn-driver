export interface ToastItem {
  id: number
  type: 'success' | 'error' | 'info'
  title: string
  message?: string
}

export const useToast = () => {
  const toasts = useState<ToastItem[]>('vndz_toasts', () => [])

  const push = (type: ToastItem['type'], title: string, message?: string) => {
    const id = Date.now() + Math.floor(Math.random() * 1000)
    toasts.value.push({ id, type, title, message })
    setTimeout(() => {
      toasts.value = toasts.value.filter(t => t.id !== id)
    }, 3800)
  }

  return {
    toasts,
    success: (title: string, message?: string) => push('success', title, message),
    error: (title: string, message?: string) => push('error', title, message),
    info: (title: string, message?: string) => push('info', title, message),
    remove: (id: number) => {
      toasts.value = toasts.value.filter(t => t.id !== id)
    }
  }
}
