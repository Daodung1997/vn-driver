<template>
  <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs h-[calc(100dvh-6.25rem)] min-h-[500px] grid grid-cols-1 md:grid-cols-[270px_1fr] lg:grid-cols-[340px_1fr] overflow-hidden relative">
    <!-- Left Room List with Search & Create Room Action (Hidden on Mobile when Viewing Active Room) -->
    <div :class="['border-r border-slate-200 flex-col bg-white min-h-0', mobileChatOpen && activeRoom ? 'hidden md:flex' : 'flex']">
      <div class="p-4 border-b border-slate-200 space-y-2.5">
        <div class="flex items-start justify-between gap-2">
          <div>
            <h2 class="text-sm font-bold text-slate-900">{{ t('chatTitle') }}</h2>
            <p class="text-[11px] text-slate-500">{{ t('chatSub') }}</p>
          </div>
          <button
            type="button"
            @click="showNewRoomModal = true"
            class="min-w-[104px] h-8 px-3 rounded-xl bg-blue-800 hover:bg-blue-900 text-white text-[11px] font-bold shrink-0 inline-flex items-center justify-center gap-1.5 transition"
          >
            <Plus class="w-3.5 h-3.5" />
            <span>{{ t('newChatRoomBtn') }}</span>
          </button>
        </div>
        <div class="pt-1">
          <label class="ui-filter-label">
            <Search class="w-3 h-3 text-blue-800" />
            <span>{{ trChat('Tìm kiếm phòng chat / biển số', 'Search Room / Vehicle Plate', 'ルーム・車両番号検索') }}</span>
          </label>
          <div class="relative">
            <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
            <input
              v-model="roomSearch"
              :placeholder="t('chatSearchPh')"
              :class="['ui-filter-input pl-8 pr-7', roomSearch.trim() ? 'ui-filter-input-active' : '']"
            />
            <button
              v-if="roomSearch"
              type="button"
              @click="roomSearch = ''"
              class="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] text-slate-400 hover:text-rose-600 font-bold"
            >
              ✕
            </button>
          </div>
        </div>
      </div>

      <div class="flex-1 overflow-y-auto divide-y divide-slate-100">
        <button
          v-for="r in filteredRooms"
          :key="r.id"
          @click="selectRoom(r)"
          :class="[
            'w-full text-left p-3.5 transition flex items-start gap-3',
            activeRoom?.id === r.id ? 'bg-blue-50/70 border-l-4 border-blue-800' : 'hover:bg-slate-50'
          ]"
        >
          <div class="w-9 h-9 rounded-xl bg-gradient-to-br from-blue-800 to-indigo-900 text-white flex items-center justify-center font-bold text-xs shrink-0">
            {{ (r.vehicle_plate || r.name || 'CH').slice(0, 2).toUpperCase() }}
          </div>
          <div class="min-w-0 flex-1">
            <div class="font-bold text-xs text-slate-900 truncate">{{ r.name }}</div>
            <div class="text-[11px] text-slate-500 truncate mt-0.5">
              {{ locale === 'ja' ? r.last_message_ja : locale === 'en' ? r.last_message_en : r.last_message_vi }}
            </div>
          </div>
        </button>
      </div>
    </div>

    <!-- Right Message Stream -->
    <div
      v-if="activeRoom"
      :class="['flex-col h-full min-h-0 bg-slate-50/60', mobileChatOpen ? 'flex' : 'hidden md:flex']"
      @dragover.prevent
      @drop.prevent="onDropFiles"
    >
      <div class="px-5 py-3.5 bg-white border-b border-slate-200 space-y-2.5">
        <div class="flex items-center justify-between gap-3 flex-wrap">
          <div class="min-w-0">
            <div class="font-bold text-sm text-slate-900 truncate">{{ activeRoom.name }}</div>
            <div class="text-[11px] text-emerald-600 font-semibold">{{ t('chatChannelBadge') }} • AWS S3 Media</div>
          </div>
          <div class="flex items-center gap-1.5 flex-wrap">
            <NuxtLink
              v-if="activeRoom.trip_id"
              :to="`/dispatch?trip_id=${activeRoom.trip_id}`"
              class="px-2.5 py-1 rounded-xl bg-indigo-50 hover:bg-indigo-100 border border-indigo-200 text-indigo-800 text-[11px] font-bold transition"
            >
              📅 {{ trChat('Mở Lịch chuyến', 'Open Schedule', '配車表を開く') }}
            </NuxtLink>
            <NuxtLink
              v-if="activeRoom.vehicle_plate"
              :to="`/fleet?plate=${encodeURIComponent(activeRoom.vehicle_plate)}`"
              class="px-3 py-1 rounded-xl bg-blue-50 hover:bg-blue-100 border border-blue-200 text-blue-800 text-xs font-mono font-bold transition"
            >
              🚘 {{ activeRoom.vehicle_plate }} ↗
            </NuxtLink>
          </div>
        </div>

        <!-- Per-Trip Context Card (Spec §1.1 #3 & BR-CHAT-01) -->
        <div
          v-if="activeRoom.trip_id || activeRoom.pickup_address"
          class="p-2.5 rounded-xl bg-blue-50/70 border border-blue-200/80 text-[11px] flex flex-wrap items-center justify-between gap-2"
        >
          <div class="min-w-0 space-y-0.5">
            <div class="font-bold text-slate-800 truncate">
              <span v-if="activeRoom.trip_code" class="font-mono text-blue-700">[{{ activeRoom.trip_code }}]</span>
              <span v-if="activeRoom.scheduled_start" class="ml-1 font-mono text-slate-600">{{ fmtRoomTime(activeRoom.scheduled_start) }}</span>
              <span v-if="activeRoom.pickup_address" class="ml-1.5 text-slate-700">• 📍 {{ activeRoom.pickup_address }} → {{ activeRoom.dropoff_address }}</span>
            </div>
            <div class="text-slate-600 flex flex-wrap items-center gap-3">
              <span v-if="activeRoom.driver_name">
                👨‍✈️ <b>{{ activeRoom.driver_name }}</b>
                <a v-if="activeRoom.driver_phone" :href="`tel:${activeRoom.driver_phone}`" class="ml-1 font-mono text-blue-700 hover:underline">({{ activeRoom.driver_phone }})</a>
              </span>
              <span v-if="activeRoom.passenger_name">
                👤 <b>{{ activeRoom.passenger_name }}</b>
                <a v-if="activeRoom.passenger_phone" :href="`tel:${activeRoom.passenger_phone}`" class="ml-1 font-mono text-blue-700 hover:underline">({{ activeRoom.passenger_phone }})</a>
              </span>
            </div>
          </div>
        </div>
      </div>

      <!-- Mobile Back-to-Rooms Strip (< md) -->
      <div class="md:hidden px-3 py-2 bg-white border-b border-slate-200 flex items-center justify-between gap-2 shrink-0">
        <button
          type="button"
          @click="mobileChatOpen = false"
          class="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold transition"
        >
          <ArrowLeft class="w-3.5 h-3.5" />
          <span>{{ trChat('Danh sách phòng', 'Rooms', 'ルーム一覧') }}</span>
        </button>
        <span class="text-xs font-bold text-slate-700 truncate">{{ activeRoom.name }}</span>
      </div>

      <div ref="msgScrollRef" class="flex-1 p-3 sm:p-5 overflow-y-auto space-y-3 sm:space-y-3.5">
        <div
          v-for="m in chatMessages"
          :key="m.id"
          :class="['flex flex-col max-w-[88%] sm:max-w-lg', m.sender_id === user?.id ? 'ml-auto items-end' : 'items-start']"
        >
          <div class="text-[11px] text-slate-500 mb-1 px-1">
            <b>{{ m.sender_name }}</b> ({{ te(m.sender_role) }}) • <span class="uppercase font-bold">{{ m.original_lang }}</span>
          </div>

          <div
            :class="[
              'rounded-2xl px-4 py-2.5 shadow-2xs text-xs space-y-2',
              m.sender_id === user?.id ? 'bg-blue-800 text-white rounded-br-sm' : 'bg-white border border-slate-200 text-slate-900 rounded-bl-sm'
            ]"
          >
            <!-- S3 Image Attachment -->
            <div v-if="m.attachment_url && isImageMsg(m)" class="pt-0.5">
              <img
                :src="resolveMediaUrl(m.attachment_url)"
                :alt="m.attachment_name || 'Chat Photo'"
                @click="lightboxUrl = resolveMediaUrl(m.attachment_url)"
                class="max-h-60 rounded-xl object-cover cursor-pointer border border-white/20 hover:opacity-95 transition bg-white"
              />
            </div>

            <!-- S3 Document / File Attachment -->
            <a
              v-else-if="m.attachment_url"
              :href="resolveMediaUrl(m.attachment_url, true)"
              target="_blank"
              rel="noopener"
              :class="[
                'p-2.5 rounded-xl flex items-center gap-2.5 transition',
                m.sender_id === user?.id
                  ? 'bg-blue-700/70 hover:bg-blue-700 text-white border border-blue-400/40'
                  : 'bg-slate-50 hover:bg-slate-100 text-slate-800 border border-slate-200'
              ]"
            >
              <div
                :class="[
                  'w-9 h-9 rounded-lg flex items-center justify-center font-mono font-extrabold text-[10px] shrink-0 uppercase',
                  m.sender_id === user?.id ? 'bg-white/20 text-white' : 'bg-indigo-100 text-indigo-700'
                ]"
              >
                {{ (m.attachment_name || 'FILE').split('.').pop()?.slice(0, 4) }}
              </div>
              <div class="min-w-0 flex-1">
                <div class="font-bold truncate text-xs">{{ m.attachment_name || 'S3 Attachment' }}</div>
                <div :class="['text-[10.5px] font-mono', m.sender_id === user?.id ? 'text-blue-100' : 'text-slate-500']">
                  {{ formatBytes(m.attachment_size) }} • S3
                </div>
              </div>
              <Download class="w-4 h-4 shrink-0" />
            </a>

            <!-- Translated Message Text (shown when non-empty & not pure auto-caption) -->
            <div v-if="shouldShowCaption(m)" class="font-semibold text-sm leading-snug">
              {{ primaryText(m) }}
            </div>
            <div
              v-if="shouldShowCaption(m) && m.original_lang !== locale"
              :class="['text-[11px] pt-1 border-t', m.sender_id === user?.id ? 'border-blue-400/50 text-blue-100' : 'border-slate-100 text-slate-400']"
            >
              🌐 {{ t('chatOrigPrefix') }} ({{ m.original_lang.toUpperCase() }}): {{ m.original_text }}
            </div>
          </div>
        </div>
      </div>

      <!-- Quick Phrases, Pending S3 Attachment Chip & Composer -->
      <div class="p-2.5 sm:p-3.5 bg-white border-t border-slate-200 space-y-2 sm:space-y-2.5">
        <div class="flex gap-1.5 overflow-x-auto pb-0.5 no-scrollbar">
          <button
            v-for="phrase in quickPhrases"
            :key="phrase"
            type="button"
            :disabled="sendingMsg"
            @click="quickSend(phrase)"
            class="px-3 py-1 rounded-full bg-slate-100 hover:bg-blue-50 hover:text-blue-700 disabled:opacity-60 disabled:pointer-events-none text-[11px] font-semibold whitespace-nowrap transition"
          >
            {{ phrase }}
          </button>
        </div>

        <!-- Pending S3 Attachment Preview -->
        <div
          v-if="pendingAttachment"
          class="px-3 py-2 rounded-xl bg-blue-50/80 border border-blue-200 flex items-center justify-between gap-3 text-xs"
        >
          <div class="flex items-center gap-2.5 min-w-0">
            <img
              v-if="pendingAttachment.is_image"
              :src="resolveMediaUrl(pendingAttachment.url)"
              class="w-9 h-9 rounded-lg object-cover border border-blue-200 bg-white shrink-0"
              alt="Pending"
            />
            <div v-else class="w-9 h-9 rounded-lg bg-blue-800 text-white font-mono font-bold text-[10px] flex items-center justify-center shrink-0 uppercase">
              {{ pendingAttachment.name.split('.').pop()?.slice(0, 4) || 'FILE' }}
            </div>
            <div class="min-w-0">
              <div class="font-bold text-slate-900 truncate">{{ pendingAttachment.name }}</div>
              <div class="text-[10.5px] text-blue-700 font-mono">{{ formatBytes(pendingAttachment.size_bytes) }} • Đã lưu S3</div>
            </div>
          </div>
          <button
            type="button"
            @click="pendingAttachment = null"
            class="w-6 h-6 rounded-full bg-white hover:bg-rose-50 text-slate-500 hover:text-rose-600 font-bold flex items-center justify-center shrink-0"
          >
            ✕
          </button>
        </div>

        <form @submit.prevent="sendChat" class="flex items-center gap-1.5 sm:gap-2">
          <label
            :class="[
              'min-w-[44px] sm:min-w-[104px] px-2.5 sm:px-3 py-2.5 rounded-xl border border-slate-200 hover:border-blue-400 hover:bg-blue-50/60 text-slate-600 hover:text-blue-700 cursor-pointer inline-flex items-center justify-center gap-1.5 text-xs font-bold shrink-0 transition',
              uploadingFile ? 'opacity-60 pointer-events-none' : ''
            ]"
            :title="trChat('Đính kèm Ảnh hoặc Tệp (Lưu S3)', 'Attach Image or File (S3)', '画像・ファイルを添付 (S3)')"
          >
            <Loader2 v-if="uploadingFile" class="w-4 h-4 animate-spin" />
            <Paperclip v-else class="w-4 h-4" />
            <span class="hidden sm:inline">{{ uploadingFile ? '...' : trChat('Ảnh / Tệp', 'Media', '添付') }}</span>
            <input
              type="file"
              accept="image/*,.pdf,.doc,.docx,.xls,.xlsx,.csv,.txt,.zip"
              class="hidden"
              :disabled="uploadingFile"
              @change="onPickChatFile"
            />
          </label>

          <input
            v-model="draft"
            @paste="onPasteClipboard"
            :placeholder="pendingAttachment ? trChat('Nhập ghi chú kèm theo (hoặc bấm Gửi ngay)...', 'Add optional caption or press Send...', 'コメントを入力（またはそのまま送信）...') : t('chatInputPh')"
            class="flex-1 min-w-0 px-3 sm:px-4 py-2.5 rounded-xl border border-slate-200 text-xs outline-none focus:border-blue-800 focus:ring-2 focus:ring-blue-500/15"
          />
          <button
            type="submit"
            :disabled="sendingMsg || uploadingFile || (!draft.trim() && !pendingAttachment)"
            class="min-w-[78px] sm:min-w-[108px] px-3 sm:px-4 py-2.5 rounded-xl bg-blue-800 hover:bg-blue-900 disabled:opacity-50 disabled:pointer-events-none text-white text-xs font-bold shadow-2xs inline-flex items-center justify-center gap-1.5 transition shrink-0"
          >
            <Loader2 v-if="sendingMsg" class="w-3.5 h-3.5 animate-spin" />
            <Send v-else class="w-3.5 h-3.5" />
            <span>{{ t('chatSendBtn') }}</span>
          </button>
        </form>
      </div>
    </div>

    <!-- Create New Chat Room Modal -->
    <div v-if="showNewRoomModal" @click.self="!creatingRoom && (showNewRoomModal = false)" class="fixed inset-0 bg-slate-950/45 backdrop-blur-xs z-50 flex items-center justify-center p-2.5 sm:p-4">
      <form @submit.prevent="createChatRoom" novalidate class="bg-white rounded-2xl max-w-md w-full p-4 sm:p-6 shadow-2xl border border-slate-200 space-y-4 text-xs">
        <div class="text-sm font-bold text-slate-900">{{ t('createRoomTitle') }}</div>
        <UiField :label="t('roomNamePh')" required :error="roomFv.errorOf('name')">
          <input
            v-model="newRoom.name"
            @focusout="roomFv.touch('name')"
            @keydown.enter="roomFv.onEnter('name', $event, createChatRoom)"
            :placeholder="t('roomNamePh')"
            :class="['ui-input', roomFv.hasError('name') ? 'ui-input-error' : '']"
          />
        </UiField>
        <UiField :label="t('fieldPickVehicle')" show-optional>
          <AsyncSelect v-model="newRoom.vehicle_id" endpoint="/masters/vehicles" :limit="30" :format-item="fmtVehicle" />
        </UiField>
        <UiField :label="t('fieldPickCustomer')" show-optional>
          <AsyncSelect v-model="newRoom.peer_user_id" endpoint="/masters/users?scope=all" :limit="30" :format-item="fmtUser" />
        </UiField>
        <div class="flex justify-end gap-2 pt-2">
          <button type="button" :disabled="creatingRoom" @click="showNewRoomModal = false" class="ui-btn-secondary">
            <X class="w-3.5 h-3.5" />
            <span>{{ t('cancelBtn') }}</span>
          </button>
          <button type="submit" :disabled="creatingRoom" class="ui-btn-primary">
            <Loader2 v-if="creatingRoom" class="w-3.5 h-3.5 animate-spin" />
            <Plus v-else class="w-3.5 h-3.5" />
            <span>{{ t('createRoomSubmit') }}</span>
          </button>
        </div>
      </form>
    </div>

    <!-- Image Lightbox -->
    <Teleport to="body">
      <div v-if="lightboxUrl" @click="lightboxUrl = ''" class="fixed inset-0 z-[100] bg-slate-950/80 backdrop-blur-xs flex items-center justify-center p-4">
        <img :src="lightboxUrl" class="max-w-4xl max-h-[88vh] rounded-2xl shadow-2xl object-contain bg-white" alt="Chat Preview" />
      </div>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import { Search, Paperclip, Download, Plus, Send, X, Loader2, ArrowLeft } from 'lucide-vue-next'
import type { FormattedAsyncOption } from '~/components/AsyncSelect.vue'
import type { S3UploadedAsset } from '~/composables/useAppState'

const { user, locale, t, te, apiFetch, uploadToS3, resolveMediaUrl, lastEvent } = useAppState()
const route = useRoute()
const toast = useToast()
const rooms = ref<any[]>([])
const activeRoom = ref<any>(null)
const mobileChatOpen = ref(false)
const chatMessages = ref<any[]>([])
const draft = ref('')
const roomSearch = ref('')
const showNewRoomModal = ref(false)
const msgScrollRef = ref<HTMLElement | null>(null)
const uploadingFile = ref(false)
const sendingMsg = ref(false)
const creatingRoom = ref(false)
const pendingAttachment = ref<S3UploadedAsset | null>(null)
const lightboxUrl = ref('')

const trChat = (vi: string, en: string, ja: string) =>
  locale.value === 'ja' ? ja : locale.value === 'en' ? en : vi

const newRoom = reactive({
  name: '',
  vehicle_id: '',
  peer_user_id: ''
})

const fmtVehicle = (v: any): FormattedAsyncOption => ({
  badge: te(v.vehicle_category),
  label: `${v.plate_number} (${v.seat_capacity} ${t('seatsUnit')})`,
  sub: `${v.brand} ${v.model}`
})

const fmtUser = (u: any): FormattedAsyncOption => ({
  badge: te(u.role),
  label: u.full_name,
  sub: u.email
})

const filteredRooms = computed(() => {
  const kw = roomSearch.value.trim().toLowerCase()
  if (!kw) return rooms.value
  return rooms.value.filter(r => `${r.name} ${r.vehicle_plate || ''}`.toLowerCase().includes(kw))
})

const quickPhrases = computed(() => [t('qp1'), t('qp2'), t('qp3'), t('qp4')])

const primaryText = (m: any) => {
  if (locale.value === 'ja') return m.text_ja
  if (locale.value === 'en') return m.text_en
  return m.text_vi
}

const isImageMsg = (m: any) =>
  m.message_type === 'IMAGE' ||
  (m.attachment_mime && String(m.attachment_mime).startsWith('image/')) ||
  /\.(jpg|jpeg|png|webp|gif|svg)$/i.test(m.attachment_name || m.attachment_url || '')

const shouldShowCaption = (m: any) => {
  if (!m.attachment_url) return true
  const orig = String(m.original_text || '').trim()
  if (!orig) return false
  if (orig === `📷 ${m.attachment_name}` || orig === `📎 ${m.attachment_name}`) return false
  return true
}

const formatBytes = (bytes?: number | null) => {
  if (!bytes || bytes <= 0) return 'File'
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`
}

const scrollToBottom = () => {
  nextTick(() => {
    if (msgScrollRef.value) {
      msgScrollRef.value.scrollTop = msgScrollRef.value.scrollHeight
    }
  })
}

const selectRoom = async (room: any) => {
  activeRoom.value = room
  mobileChatOpen.value = true
  const res = await apiFetch(`/chat/rooms/${room.id}/messages`)
  chatMessages.value = res.data
  scrollToBottom()
}

const uploadSingleChatFile = async (file: File) => {
  if (!activeRoom.value) return
  uploadingFile.value = true
  try {
    pendingAttachment.value = await uploadToS3(file, {
      category: 'CHAT_ATTACHMENT',
      entityType: 'chat_rooms',
      entityId: activeRoom.value.id
    })
  } catch (err: any) {
    toast.error('S3 Upload Error', err.message)
  } finally {
    uploadingFile.value = false
  }
}

const onPickChatFile = async (e: Event) => {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (file) await uploadSingleChatFile(file)
  input.value = ''
}

const onDropFiles = async (e: DragEvent) => {
  const file = e.dataTransfer?.files?.[0]
  if (file) await uploadSingleChatFile(file)
}

const onPasteClipboard = async (e: ClipboardEvent) => {
  const items = e.clipboardData?.items
  if (!items) return
  for (const item of items) {
    if (item.kind === 'file') {
      const file = item.getAsFile()
      if (file) {
        e.preventDefault()
        await uploadSingleChatFile(file)
        break
      }
    }
  }
}

const fmtRoomTime = (iso?: string) => {
  if (!iso) return ''
  try {
    return new Date(iso).toLocaleString([], { month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' })
  } catch {
    return ''
  }
}

const appendMessageDedup = (msg: any) => {
  if (!msg?.id) return
  if (!chatMessages.value.some(x => x.id === msg.id)) {
    chatMessages.value.push(msg)
    scrollToBottom()
  }
  const rm = rooms.value.find(r => r.id === msg.room_id)
  if (rm) {
    rm.last_message_vi = msg.text_vi
    rm.last_message_en = msg.text_en
    rm.last_message_ja = msg.text_ja
    rm.last_message_at = msg.created_at
  }
}

const sendChat = async () => {
  if (sendingMsg.value || !activeRoom.value || (!draft.value.trim() && !pendingAttachment.value)) return
  const text = draft.value.trim()
  const att = pendingAttachment.value
  draft.value = ''
  pendingAttachment.value = null
  sendingMsg.value = true
  try {
    const res = await apiFetch(`/chat/rooms/${activeRoom.value.id}/messages`, {
      method: 'POST',
      body: JSON.stringify({
        text,
        message_type: att ? (att.is_image ? 'IMAGE' : 'FILE') : 'TEXT',
        attachment_url: att?.url || null,
        attachment_name: att?.name || null,
        attachment_mime: att?.content_type || null,
        attachment_size: att?.size_bytes || null
      })
    })
    if (res?.data) {
      appendMessageDedup(res.data)
    }
  } finally {
    sendingMsg.value = false
  }
}

const quickSend = async (phrase: string) => {
  if (sendingMsg.value) return
  draft.value = phrase
  await sendChat()
}

const { reqText: reqChatText } = useFieldValidators()
const roomFv = useFormValidation(() => ({
  name: reqChatText(newRoom.name, t('roomNamePh'))
}))

watch(showNewRoomModal, (open) => {
  if (open) roomFv.reset()
})

const createChatRoom = async () => {
  if (creatingRoom.value) return
  if (!roomFv.validateAll()) return
  creatingRoom.value = true
  try {
    const res = await apiFetch('/chat/rooms', {
      method: 'POST',
      body: JSON.stringify({
        name: newRoom.name,
        vehicle_id: newRoom.vehicle_id || null,
        peer_user_id: newRoom.peer_user_id || null
      })
    })
    showNewRoomModal.value = false
    newRoom.name = ''
    toast.success(t('toastSavedSuccess'))
    await loadRooms()
    const created = rooms.value.find(r => r.id === res.data?.id)
    if (created) await selectRoom(created)
  } finally {
    creatingRoom.value = false
  }
}

const loadRooms = async () => {
  const qTripId = String(route.query.trip_id || '').trim()
  let ensuredRoomId = String(route.query.room_id || '').trim()
  if (qTripId) {
    try {
      const ens = await apiFetch(`/chat/rooms/ensure-trip/${encodeURIComponent(qTripId)}`, { method: 'POST' })
      if (ens?.data?.id) ensuredRoomId = ens.data.id
    } catch {}
  }

  const res = await apiFetch('/chat/rooms')
  rooms.value = res.data || []

  if (ensuredRoomId) {
    const target = rooms.value.find(r => r.id === ensuredRoomId)
    if (target) {
      await selectRoom(target)
      return
    }
  }
  if (!activeRoom.value && rooms.value.length) {
    await selectRoom(rooms.value[0])
  }
}

watch(lastEvent, async (evt) => {
  if (evt?.event === 'CHAT_MESSAGE_CREATED') {
    const payload = evt.payload
    if (payload && activeRoom.value && payload.room_id === activeRoom.value.id) {
      appendMessageDedup(payload)
    } else {
      await loadRooms()
    }
  }
})

watch(() => [route.query.trip_id, route.query.room_id], () => loadRooms())

onMounted(() => loadRooms())
</script>
