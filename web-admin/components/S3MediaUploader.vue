<template>
  <div class="ui-card overflow-hidden">
    <div class="px-6 py-4 bg-slate-50/80 border-b border-slate-100 flex items-center justify-between gap-3">
      <div class="flex items-center gap-3">
        <div class="w-8 h-8 rounded-xl bg-sky-50 text-sky-600 flex items-center justify-center">
          <CloudUpload class="w-4 h-4" />
        </div>
        <div>
          <div class="font-bold text-slate-800 text-xs">{{ sectionTitle }}</div>
          <div class="text-[11px] text-slate-500">{{ subLabel }}</div>
        </div>
      </div>
      <span class="px-2 py-0.5 rounded-md bg-sky-50 text-sky-700 border border-sky-200/70 font-mono font-bold text-[10px]">
        AWS S3
      </span>
    </div>

    <div class="p-6 space-y-5 text-xs">
      <!-- 1. Primary Image (Avatar / Logo / Vehicle Photo / Location Photo) + Optional Secondary Image (Driver License) -->
      <div :class="showSecondaryImage ? 'grid grid-cols-1 md:grid-cols-2 gap-4' : ''">
        <div v-if="showPrimaryImage" class="space-y-2">
          <label class="block font-bold text-slate-700 text-[11.5px]">{{ primaryImageLabel }}</label>
          <div class="flex items-center gap-3.5 p-3 rounded-2xl border border-dashed border-slate-300 bg-slate-50/50">
            <div
              v-if="resolvedPrimaryUrl"
              class="relative w-16 h-16 rounded-xl overflow-hidden border border-slate-200 bg-white shrink-0 group cursor-pointer"
              @click="lightboxUrl = resolvedPrimaryUrl"
            >
              <img :src="resolvedPrimaryUrl" class="w-full h-full object-cover" alt="S3 Image" />
              <div class="absolute inset-0 bg-slate-900/40 opacity-0 group-hover:opacity-100 transition flex items-center justify-center text-white">
                <Eye class="w-4 h-4" />
              </div>
            </div>
            <div
              v-else
              class="w-16 h-16 rounded-xl border border-slate-200 bg-white flex items-center justify-center text-slate-400 shrink-0"
            >
              <ImageIcon class="w-6 h-6" />
            </div>

            <div class="min-w-0 flex-1 space-y-1.5">
              <div class="flex flex-wrap items-center gap-2">
                <label
                  :class="[
                    'min-w-[132px] px-3 py-1.5 rounded-xl bg-blue-800 hover:bg-blue-900 text-white font-bold text-[11px] cursor-pointer inline-flex items-center justify-center gap-1.5 transition',
                    uploadingPrimary ? 'opacity-60 pointer-events-none' : ''
                  ]"
                >
                  <Loader2 v-if="uploadingPrimary" class="w-3.5 h-3.5 animate-spin" />
                  <Upload v-else class="w-3.5 h-3.5" />
                  <span>{{ uploadingPrimary ? uploadingLabel : chooseImageBtnLabel }}</span>
                  <input
                    type="file"
                    accept="image/*"
                    class="hidden"
                    :disabled="uploadingPrimary"
                    @change="onPickPrimaryImage"
                  />
                </label>
                <button
                  v-if="imageUrl"
                  type="button"
                  @click="$emit('update:imageUrl', '')"
                  class="min-w-[82px] px-2.5 py-1.5 rounded-xl bg-white hover:bg-rose-50 text-rose-600 border border-slate-200 font-bold text-[11px] inline-flex items-center justify-center gap-1 transition"
                >
                  <Trash2 class="w-3.5 h-3.5" />
                  <span>{{ removeLabel }}</span>
                </button>
              </div>
              <div class="text-[10.5px] text-slate-400">JPG, PNG, WEBP • ≤ 25MB (S3 Bucket)</div>
            </div>
          </div>
        </div>

        <!-- Secondary Image (e.g. Driver's License Scan) -->
        <div v-if="showSecondaryImage" class="space-y-2">
          <label class="block font-bold text-slate-700 text-[11.5px]">{{ secondaryImageLabel }}</label>
          <div class="flex items-center gap-3.5 p-3 rounded-2xl border border-dashed border-slate-300 bg-slate-50/50">
            <div
              v-if="resolvedSecondaryUrl"
              class="relative w-16 h-16 rounded-xl overflow-hidden border border-slate-200 bg-white shrink-0 group cursor-pointer"
              @click="lightboxUrl = resolvedSecondaryUrl"
            >
              <img :src="resolvedSecondaryUrl" class="w-full h-full object-cover" alt="License S3" />
              <div class="absolute inset-0 bg-slate-900/40 opacity-0 group-hover:opacity-100 transition flex items-center justify-center text-white">
                <Eye class="w-4 h-4" />
              </div>
            </div>
            <div
              v-else
              class="w-16 h-16 rounded-xl border border-slate-200 bg-white flex items-center justify-center text-slate-400 shrink-0"
            >
              <FileBadge class="w-6 h-6" />
            </div>

            <div class="min-w-0 flex-1 space-y-1.5">
              <div class="flex flex-wrap items-center gap-2">
                <label
                  :class="[
                    'min-w-[132px] px-3 py-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold text-[11px] cursor-pointer inline-flex items-center justify-center gap-1.5 transition',
                    uploadingSecondary ? 'opacity-60 pointer-events-none' : ''
                  ]"
                >
                  <Loader2 v-if="uploadingSecondary" class="w-3.5 h-3.5 animate-spin" />
                  <Upload v-else class="w-3.5 h-3.5" />
                  <span>{{ uploadingSecondary ? uploadingLabel : chooseImageBtnLabel }}</span>
                  <input
                    type="file"
                    accept="image/*"
                    class="hidden"
                    :disabled="uploadingSecondary"
                    @change="onPickSecondaryImage"
                  />
                </label>
                <button
                  v-if="secondaryImageUrl"
                  type="button"
                  @click="$emit('update:secondaryImageUrl', '')"
                  class="min-w-[82px] px-2.5 py-1.5 rounded-xl bg-white hover:bg-rose-50 text-rose-600 border border-slate-200 font-bold text-[11px] inline-flex items-center justify-center gap-1 transition"
                >
                  <Trash2 class="w-3.5 h-3.5" />
                  <span>{{ removeLabel }}</span>
                </button>
              </div>
              <div class="text-[10.5px] text-slate-400">JPG, PNG, WEBP • ≤ 25MB (S3 Bucket)</div>
            </div>
          </div>
        </div>
      </div>

      <!-- 2. Multi-File & Image Gallery Attachments (PDF, Word, Excel, Contracts, Registration, Photos) -->
      <div class="space-y-2.5">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <label class="font-bold text-slate-700 text-[11.5px]">{{ attachmentsLabel }}</label>
          <label
            :class="[
              'min-w-[164px] px-3.5 py-1.5 rounded-xl bg-blue-800 hover:bg-blue-900 text-white font-bold text-[11px] cursor-pointer inline-flex items-center justify-center gap-1.5 transition',
              uploadingAttachment ? 'opacity-60 pointer-events-none' : ''
            ]"
          >
            <Loader2 v-if="uploadingAttachment" class="w-3.5 h-3.5 animate-spin" />
            <Paperclip v-else class="w-3.5 h-3.5" />
            <span>{{ uploadingAttachment ? uploadingLabel : addFilesBtnLabel }}</span>
            <input
              type="file"
              multiple
              accept="image/*,.pdf,.doc,.docx,.xls,.xlsx,.csv,.txt,.zip"
              class="hidden"
              :disabled="uploadingAttachment"
              @change="onPickAttachments"
            />
          </label>
        </div>

        <div
          v-if="!attachments || attachments.length === 0"
          class="p-4 rounded-2xl border border-dashed border-slate-200 bg-slate-50/40 text-center text-[11px] text-slate-400"
        >
          {{ emptyAttachmentsLabel }}
        </div>

        <div v-else class="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
          <div
            v-for="(att, idx) in attachments"
            :key="att.id || att.url || idx"
            class="p-2.5 rounded-xl border border-slate-200 bg-white flex items-center gap-3 hover:border-blue-300 transition"
          >
            <div
              v-if="isImageAttachment(att)"
              class="w-11 h-11 rounded-lg overflow-hidden border border-slate-200 bg-slate-50 shrink-0 cursor-pointer"
              @click="lightboxUrl = resolveMediaUrl(att.url)"
            >
              <img :src="resolveMediaUrl(att.url)" class="w-full h-full object-cover" :alt="att.name" />
            </div>
            <div
              v-else
              class="w-11 h-11 rounded-lg bg-indigo-50 text-indigo-600 flex items-center justify-center font-mono font-extrabold text-[10px] shrink-0 uppercase"
            >
              {{ fileExtBadge(att.name) }}
            </div>

            <div class="min-w-0 flex-1">
              <div class="font-bold text-slate-800 truncate text-[11.5px]" :title="att.name">{{ att.name }}</div>
              <div class="text-[10.5px] text-slate-400 font-mono">
                {{ formatBytes(att.size_bytes) }} • S3
              </div>
            </div>

            <div class="flex items-center gap-1 shrink-0">
              <a
                :href="resolveMediaUrl(att.url, !isImageAttachment(att))"
                target="_blank"
                rel="noopener"
                class="p-1.5 rounded-lg hover:bg-slate-100 text-slate-600 transition"
                :title="downloadLabel"
              >
                <Download class="w-3.5 h-3.5" />
              </a>
              <button
                type="button"
                @click="removeAttachmentAt(idx)"
                class="p-1.5 rounded-lg hover:bg-rose-50 text-rose-600 transition"
                :title="removeLabel"
              >
                <Trash2 class="w-3.5 h-3.5" />
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Full-Screen Image Lightbox Modal -->
    <Teleport to="body">
      <div
        v-if="lightboxUrl"
        @click="lightboxUrl = ''"
        class="fixed inset-0 z-[100] bg-slate-950/80 backdrop-blur-xs flex items-center justify-center p-4"
      >
        <div class="relative max-w-4xl max-h-[90vh]" @click.stop>
          <button
            type="button"
            @click="lightboxUrl = ''"
            class="absolute -top-3 -right-3 w-8 h-8 rounded-full bg-white text-slate-900 font-bold shadow-lg flex items-center justify-center"
          >
            ✕
          </button>
          <img :src="lightboxUrl" class="max-w-full max-h-[85vh] rounded-2xl shadow-2xl object-contain bg-white" alt="Preview" />
        </div>
      </div>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import {
  CloudUpload,
  Upload,
  Image as ImageIcon,
  FileBadge,
  Paperclip,
  Download,
  Trash2,
  Eye,
  Loader2
} from 'lucide-vue-next'
import type { S3UploadedAsset } from '~/composables/useAppState'

const props = withDefaults(
  defineProps<{
    imageUrl?: string | null
    secondaryImageUrl?: string | null
    attachments?: S3UploadedAsset[]
    showPrimaryImage?: boolean
    showSecondaryImage?: boolean
    primaryImageLabel?: string
    secondaryImageLabel?: string
    entityType?: string
    entityId?: string
    category?: string
  }>(),
  {
    imageUrl: '',
    secondaryImageUrl: '',
    attachments: () => [],
    showPrimaryImage: true,
    showSecondaryImage: false,
    primaryImageLabel: '',
    secondaryImageLabel: '',
    entityType: 'masters',
    entityId: '',
    category: 'MASTER_DOCUMENT'
  }
)

const emit = defineEmits<{
  (e: 'update:imageUrl', val: string): void
  (e: 'update:secondaryImageUrl', val: string): void
  (e: 'update:attachments', val: S3UploadedAsset[]): void
}>()

const { locale, uploadToS3, resolveMediaUrl } = useAppState()
const toast = useToast()

const uploadingPrimary = ref(false)
const uploadingSecondary = ref(false)
const uploadingAttachment = ref(false)
const lightboxUrl = ref('')

const resolvedPrimaryUrl = computed(() => resolveMediaUrl(props.imageUrl))
const resolvedSecondaryUrl = computed(() => resolveMediaUrl(props.secondaryImageUrl))

const tr = (vi: string, en: string, ja: string) =>
  locale.value === 'ja' ? ja : locale.value === 'en' ? en : vi

const sectionTitle = computed(() =>
  tr('Hình ảnh & Hồ sơ Tài liệu Đính kèm (Lưu trữ S3)', 'Images & Attached Documents (S3 Storage)', '画像・添付書類管理（S3ストレージ）')
)
const subLabel = computed(() =>
  tr('Tải lên ảnh đại diện, ảnh xe, hợp đồng PDF, đăng kiểm, bằng lái lưu trực tiếp trên S3', 'Upload avatars, vehicle photos, PDF contracts, inspection & licenses directly to S3', 'アバター、車両写真、PDF契約書、車検証、免許証をS3へ直接保存')
)
const chooseImageBtnLabel = computed(() => tr('Tải ảnh lên S3', 'Upload Image', '画像をアップロード'))
const addFilesBtnLabel = computed(() => tr('Đính kèm Ảnh / Tệp lên S3', 'Upload Files / Photos to S3', '画像・ファイルをS3へ追加'))
const uploadingLabel = computed(() => tr('Đang tải lên S3...', 'Uploading to S3...', 'S3へアップロード中...'))
const removeLabel = computed(() => tr('Xóa', 'Remove', '削除'))
const downloadLabel = computed(() => tr('Mở / Tải tệp', 'Open / Download', '開く・ダウンロード'))
const attachmentsLabel = computed(() =>
  tr('Danh sách Tài liệu & Bộ sưu tập Ảnh (PDF, Excel, Word, Ảnh...)', 'Attached Documents & Photo Gallery (PDF, Excel, Word, Images...)', '添付書類・画像ギャラリー（PDF・Excel・Word・写真）')
)
const emptyAttachmentsLabel = computed(() =>
  tr('Chưa có tệp đính kèm nào. Bấm "+ Đính kèm Ảnh / Tệp lên S3" để lưu hồ sơ.', 'No files attached yet. Click "+ Upload Files / Photos to S3" to attach documents.', '添付ファイルはまだありません。「+ 画像・ファイルをS3へ追加」から登録できます。')
)

const isImageAttachment = (att: S3UploadedAsset) => {
  if (att.is_image) return true
  if (att.content_type?.startsWith('image/')) return true
  return /\.(jpg|jpeg|png|webp|gif|svg)$/i.test(att.name || att.url || '')
}

const fileExtBadge = (name?: string) => {
  const ext = (name || '').split('.').pop()?.slice(0, 4)
  return ext ? ext.toUpperCase() : 'FILE'
}

const formatBytes = (bytes?: number) => {
  if (!bytes || bytes <= 0) return 'S3 File'
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`
}

const onPickPrimaryImage = async (e: Event) => {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  uploadingPrimary.value = true
  try {
    const uploaded = await uploadToS3(file, {
      category: 'MASTER_AVATAR',
      entityType: props.entityType,
      entityId: props.entityId || undefined
    })
    emit('update:imageUrl', uploaded.url)
    toast.success(tr('Đã tải hình ảnh lên S3!', 'Image uploaded to S3!', '画像をS3へ保存しました！'))
  } catch (err: any) {
    toast.error('S3 Upload Error', err.message)
  } finally {
    uploadingPrimary.value = false
    input.value = ''
  }
}

const onPickSecondaryImage = async (e: Event) => {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  uploadingSecondary.value = true
  try {
    const uploaded = await uploadToS3(file, {
      category: 'MASTER_DOCUMENT',
      entityType: props.entityType,
      entityId: props.entityId || undefined
    })
    emit('update:secondaryImageUrl', uploaded.url)
    toast.success(tr('Đã tải ảnh giấy tờ lên S3!', 'Document image uploaded to S3!', '書類画像をS3へ保存しました！'))
  } catch (err: any) {
    toast.error('S3 Upload Error', err.message)
  } finally {
    uploadingSecondary.value = false
    input.value = ''
  }
}

const onPickAttachments = async (e: Event) => {
  const input = e.target as HTMLInputElement
  const files = Array.from(input.files || [])
  if (files.length === 0) return
  uploadingAttachment.value = true
  try {
    const nextList = [...(props.attachments || [])]
    for (const file of files) {
      const uploaded = await uploadToS3(file, {
        category: props.category,
        entityType: props.entityType,
        entityId: props.entityId || undefined
      })
      nextList.push(uploaded)
    }
    emit('update:attachments', nextList)
    toast.success(
      tr(
        `Đã tải ${files.length} tệp lên S3 thành công!`,
        `Uploaded ${files.length} file(s) to S3!`,
        `${files.length}件のファイルをS3へ保存しました！`
      )
    )
  } catch (err: any) {
    toast.error('S3 Upload Error', err.message)
  } finally {
    uploadingAttachment.value = false
    input.value = ''
  }
}

const removeAttachmentAt = (idx: number) => {
  const nextList = [...(props.attachments || [])]
  nextList.splice(idx, 1)
  emit('update:attachments', nextList)
}
</script>
