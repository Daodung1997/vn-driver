<template>
  <div class="min-h-screen bg-gradient-to-br from-blue-950 via-blue-900 to-indigo-950 text-white px-4 py-6 sm:py-10">
    <div class="max-w-3xl mx-auto space-y-5">
      <!-- Top Brand & Language Header -->
      <div class="flex flex-wrap items-center justify-between gap-3 bg-white/10 backdrop-blur-md border border-white/15 rounded-2xl px-4 py-3">
        <div class="flex items-center gap-3">
          <BrandLogoAdmin size="sm" />
          <div>
            <div class="text-sm font-extrabold tracking-tight">VnDriveZ Mobile Install Center</div>
            <div class="text-[11px] text-cyan-200 font-medium">
              iOS (iPhone / iPad) &amp; Android • DEV &amp; PRODUCTION
            </div>
          </div>
        </div>

        <div class="flex items-center gap-1.5">
          <button
            v-for="lg in (['vi', 'en', 'ja'] as const)"
            :key="lg"
            type="button"
            @click="setLocale(lg)"
            :class="[
              'px-2.5 py-1 rounded-lg text-[11px] font-extrabold uppercase transition',
              locale === lg ? 'bg-cyan-400 text-slate-950' : 'bg-white/10 text-blue-100 hover:bg-white/20'
            ]"
          >
            {{ lg }}
          </button>
        </div>
      </div>

      <!-- Focused Single Version Card (when opened from QR ?id=...) -->
      <div
        v-if="focusedVersion"
        class="rounded-3xl bg-white text-slate-900 p-5 sm:p-6 shadow-2xl border-2 border-cyan-400 space-y-4"
      >
        <div class="flex flex-wrap items-start justify-between gap-3">
          <div class="flex items-center gap-3">
            <div
              :class="[
                'w-14 h-14 rounded-2xl flex items-center justify-center text-2xl shadow-md shrink-0',
                focusedVersion.app_target === 'DRIVER'
                  ? 'bg-gradient-to-br from-emerald-600 to-teal-700 text-white'
                  : 'bg-gradient-to-br from-blue-600 to-indigo-700 text-white'
              ]"
            >
              {{ focusedVersion.app_target === 'DRIVER' ? '👨‍✈️' : '👤' }}
            </div>
            <div>
              <div class="flex items-center gap-2 flex-wrap">
                <h1 class="text-base sm:text-lg font-extrabold text-slate-950">
                  {{ focusedVersion.app_target === 'DRIVER' ? 'VnDriveZ Driver' : 'VnDriveZ Customer' }}
                </h1>
                <span
                  :class="[
                    'px-2.5 py-0.5 rounded-full text-[10.5px] font-extrabold',
                    focusedVersion.env_status === 'PRODUCTION'
                      ? 'bg-emerald-100 text-emerald-900 border border-emerald-300'
                      : 'bg-amber-100 text-amber-900 border border-amber-300'
                  ]"
                >
                  {{ focusedVersion.env_status === 'PRODUCTION' ? '🚀 PRODUCTION' : '🧪 DEV' }}
                </span>
              </div>
              <div class="text-xs text-slate-500 font-semibold mt-0.5">
                {{ focusedVersion.platform === 'IOS' ? '🍎 Apple iOS (iPhone / iPad)' : '🤖 Google Android (.APK)' }}
                • <span class="font-mono font-bold text-slate-800">v{{ focusedVersion.version_name }} (Build #{{ focusedVersion.build_number }})</span>
              </div>
            </div>
          </div>
        </div>

        <p v-if="localizedNotes(focusedVersion)" class="text-xs text-slate-600 bg-slate-50 p-3 rounded-xl border border-slate-200/80 leading-relaxed">
          {{ localizedNotes(focusedVersion) }}
        </p>

        <!-- iOS Install Options -->
        <div v-if="focusedVersion.platform === 'IOS'" class="space-y-3">
          <!-- Method 1: Instant iPhone Home Screen Profile (.mobileconfig) — Works on ANY iPhone immediately! -->
          <div class="p-4 rounded-2xl bg-gradient-to-br from-blue-50 to-cyan-50/70 border border-blue-200 space-y-2.5">
            <div class="flex items-center justify-between gap-2">
              <span class="text-xs font-extrabold text-blue-950">
                ⚡ {{ L.iosInstantTitle }}
              </span>
              <span class="px-2 py-0.5 rounded-md bg-blue-800 text-white text-[10px] font-extrabold">
                {{ L.recommendedBadge }}
              </span>
            </div>
            <p class="text-[11.5px] text-slate-600 leading-relaxed">
              {{ L.iosInstantDesc }}
            </p>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-1">
              <a
                :href="mobileconfigUrl(focusedVersion)"
                class="py-3 px-4 rounded-xl bg-blue-800 hover:bg-blue-900 text-white font-extrabold text-xs text-center shadow-sm transition flex items-center justify-center gap-2"
              >
                <span>📲</span>
                <span>{{ L.btnInstallProfile }}</span>
              </a>
              <a
                :href="liveWebAppUrl(focusedVersion.app_target)"
                target="_blank"
                rel="noopener"
                class="py-3 px-4 rounded-xl bg-white hover:bg-blue-50 text-blue-800 border border-blue-300 font-extrabold text-xs text-center transition flex items-center justify-center gap-2"
              >
                <span>🌐</span>
                <span>{{ L.btnOpenSafariPwa }}</span>
              </a>
            </div>
            <div class="text-[11px] text-blue-900 bg-white/80 rounded-xl p-2.5 border border-blue-100 leading-relaxed">
              <strong>{{ L.iosStepsLabel }}:</strong> {{ L.iosProfileSteps }}
            </div>
          </div>

          <!-- Method 2: Native .IPA Package (OTA itms-services or Direct .IPA for Sideloadly / AltStore) -->
          <div class="p-4 rounded-2xl bg-slate-50 border border-slate-200 space-y-2.5">
            <div class="text-xs font-extrabold text-slate-900">
              📦 {{ L.iosNativeIpaTitle }}
            </div>
            <template v-if="isIpaUrl(focusedVersion.download_url)">
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                <a
                  :href="otaItmsUrl(focusedVersion)"
                  class="py-2.5 px-4 rounded-xl bg-slate-900 hover:bg-slate-800 text-white font-extrabold text-xs text-center transition flex items-center justify-center gap-2"
                >
                  <span>🍎</span>
                  <span>{{ L.btnOtaInstall }}</span>
                </a>
                <a
                  :href="phoneReachableUrl(focusedVersion.download_url, true)"
                  target="_blank"
                  rel="noopener"
                  class="py-2.5 px-4 rounded-xl bg-white hover:bg-slate-100 text-slate-800 border border-slate-300 font-bold text-xs text-center transition flex items-center justify-center gap-2"
                >
                  <span>⬇️</span>
                  <span>{{ L.btnDownloadRawIpa }}</span>
                </a>
              </div>
            </template>
            <template v-else-if="isAppleStoreOrTestFlight(focusedVersion.download_url)">
              <a
                :href="focusedVersion.download_url"
                target="_blank"
                rel="noopener"
                class="py-2.5 px-4 rounded-xl bg-slate-900 hover:bg-slate-800 text-white font-extrabold text-xs text-center transition inline-flex items-center gap-2"
              >
                <span>🍎</span>
                <span>{{ L.btnOpenTestFlightStore }}</span>
              </a>
            </template>
            <p class="text-[11px] text-slate-500 leading-relaxed">
              {{ L.iosCiHint }}
            </p>
          </div>
        </div>

        <!-- Android Install Options -->
        <div v-else class="space-y-2.5">
          <a
            :href="phoneReachableUrl(focusedVersion.download_url, true)"
            target="_blank"
            rel="noopener"
            class="w-full py-3.5 px-4 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-extrabold text-sm text-center shadow-md transition flex items-center justify-center gap-2"
          >
            <span>🤖</span>
            <span>{{ L.btnDownloadAndroidApk }} (v{{ focusedVersion.version_name }})</span>
          </a>
        </div>
      </div>

      <!-- Full Matrix: Both Apps (VnDriveZ Driver & VnDriveZ Customer) for iOS & Android -->
      <div class="space-y-4">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <h2 class="text-sm sm:text-base font-extrabold text-white">
            {{ L.allAppsHeading }}
          </h2>
          <!-- Status Toggle: PRODUCTION vs DEV -->
          <div class="inline-flex bg-white/10 p-1 rounded-xl border border-white/15 gap-1 text-xs">
            <button
              type="button"
              @click="selectedEnv = 'PRODUCTION'"
              :class="[
                'px-3 py-1 rounded-lg font-extrabold transition',
                selectedEnv === 'PRODUCTION' ? 'bg-emerald-500 text-slate-950' : 'text-blue-100 hover:bg-white/10'
              ]"
            >
              🚀 PRODUCTION
            </button>
            <button
              type="button"
              @click="selectedEnv = 'DEV'"
              :class="[
                'px-3 py-1 rounded-lg font-extrabold transition',
                selectedEnv === 'DEV' ? 'bg-amber-400 text-slate-950' : 'text-blue-100 hover:bg-white/10'
              ]"
            >
              🧪 DEV
            </button>
          </div>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div
            v-for="appCard in appCards"
            :key="appCard.target"
            class="rounded-2xl bg-white/95 text-slate-900 p-5 shadow-xl border border-white/40 flex flex-col justify-between gap-4"
          >
            <div class="flex items-center gap-3">
              <div
                :class="[
                  'w-12 h-12 rounded-2xl flex items-center justify-center text-xl font-extrabold text-white shadow-sm shrink-0',
                  appCard.target === 'DRIVER'
                    ? 'bg-gradient-to-br from-emerald-600 to-teal-700'
                    : 'bg-gradient-to-br from-blue-600 to-indigo-700'
                ]"
              >
                {{ appCard.target === 'DRIVER' ? '👨‍✈️' : '👤' }}
              </div>
              <div>
                <div class="font-extrabold text-base text-slate-950">{{ appCard.name }}</div>
                <div class="text-xs text-slate-500 font-medium">{{ appCard.subtitle }}</div>
              </div>
            </div>

            <!-- iOS Section -->
            <div class="p-3.5 rounded-xl bg-slate-50 border border-slate-200/90 space-y-2.5 text-xs">
              <div class="flex items-center justify-between">
                <span class="font-extrabold text-slate-900">🍎 iOS (iPhone / iPad)</span>
                <span v-if="appCard.ios" class="font-mono font-bold text-slate-700">
                  v{{ appCard.ios.version_name }} (#{{ appCard.ios.build_number }})
                </span>
              </div>

              <div v-if="appCard.ios" class="grid grid-cols-1 gap-2">
                <a
                  :href="mobileconfigUrl(appCard.ios)"
                  class="py-2.5 px-3 rounded-xl bg-slate-900 hover:bg-slate-800 text-white font-extrabold text-center transition flex items-center justify-center gap-1.5"
                >
                  <span>📲</span>
                  <span>{{ L.btnInstallProfile }}</span>
                </a>
                <div class="grid grid-cols-2 gap-2">
                  <a
                    :href="liveWebAppUrl(appCard.target)"
                    target="_blank"
                    rel="noopener"
                    class="py-2 px-2.5 rounded-xl bg-white hover:bg-blue-50 text-blue-700 border border-blue-200 font-bold text-center transition"
                  >
                    🌐 Safari App
                  </a>
                  <a
                    v-if="isIpaUrl(appCard.ios.download_url)"
                    :href="otaItmsUrl(appCard.ios)"
                    class="py-2 px-2.5 rounded-xl bg-indigo-50 hover:bg-indigo-100 text-indigo-800 border border-indigo-200 font-bold text-center transition"
                  >
                    📦 Cài OTA .IPA
                  </a>
                  <a
                    v-else
                    :href="phoneReachableUrl(appCard.ios.download_url)"
                    target="_blank"
                    rel="noopener"
                    class="py-2 px-2.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold text-center transition"
                  >
                    🔗 Link Store / Dev
                  </a>
                </div>
              </div>
            </div>

            <!-- Android Section -->
            <div class="p-3.5 rounded-xl bg-emerald-50/60 border border-emerald-200/80 space-y-2 text-xs">
              <div class="flex items-center justify-between">
                <span class="font-extrabold text-emerald-950">🤖 Android (.APK)</span>
                <span v-if="appCard.android" class="font-mono font-bold text-emerald-800">
                  v{{ appCard.android.version_name }} (#{{ appCard.android.build_number }})
                </span>
              </div>
              <a
                v-if="appCard.android"
                :href="phoneReachableUrl(appCard.android.download_url, true)"
                target="_blank"
                rel="noopener"
                class="w-full py-2.5 px-3 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-extrabold text-center transition flex items-center justify-center gap-1.5"
              >
                <span>⬇️</span>
                <span>{{ L.btnDownloadAndroidApk }}</span>
              </a>
            </div>
          </div>
        </div>
      </div>

      <!-- Back to Admin Link -->
      <div class="text-center pt-2">
        <NuxtLink
          to="/masters/app-versions"
          class="text-xs font-bold text-cyan-200 hover:text-white underline"
        >
          ← {{ L.backToAdmin }}
        </NuxtLink>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
definePageMeta({ layout: false })

const route = useRoute()
const config = useRuntimeConfig()
const { locale, setLocale } = useAppState()

const LAN_FALLBACK_IP = '192.168.100.52'
const allLatest = ref<any[]>([])
const focusedVersion = ref<any | null>(null)
const selectedEnv = ref<'PRODUCTION' | 'DEV'>('PRODUCTION')

const effectiveHost = computed(() => {
  if (import.meta.client) {
    const h = window.location.hostname
    if (h && h !== 'localhost' && h !== '127.0.0.1') return h
  }
  return LAN_FALLBACK_IP
})

const effectiveApiBase = computed(() => {
  const raw = String(config.public.apiBase || 'https://vndrivez-api.onrender.com/api/v1')
  return raw
    .replace('://localhost:', `://${effectiveHost.value}:`)
    .replace('://127.0.0.1:', `://${effectiveHost.value}:`)
})

const effectiveApiOrigin = computed(() =>
  effectiveApiBase.value.replace(/\/api\/v1\/?$/, '')
)

const liveWebAppUrl = (appTarget: string) => {
  const port = appTarget === 'DRIVER' ? 3011 : 3012
  return `http://${effectiveHost.value}:${port}/`
}

const phoneReachableUrl = (rawUrl?: string | null, download = false) => {
  if (!rawUrl) return ''
  let u = rawUrl.trim()
  if (u.startsWith('/api/v1/')) {
    u = `${effectiveApiOrigin.value}${u}`
  } else if (u.startsWith('/')) {
    u = `${effectiveApiBase.value}${u}`
  }
  u = u
    .replace('://localhost:', `://${effectiveHost.value}:`)
    .replace('://127.0.0.1:', `://${effectiveHost.value}:`)
  if (download && u.includes('/api/v1/storage/files/')) {
    u += u.includes('?') ? '&download=true' : '?download=true'
  }
  return u
}

const mobileconfigUrl = (ver: any) => {
  const webUrl = encodeURIComponent(liveWebAppUrl(ver.app_target))
  return `${effectiveApiBase.value}/app-versions/${ver.id}/ios-webclip.mobileconfig?web_url=${webUrl}`
}

const otaItmsUrl = (ver: any) => {
  const plistUrl = `${effectiveApiBase.value}/app-versions/${ver.id}/ios-manifest.plist?public_origin=${encodeURIComponent(effectiveApiOrigin.value)}`
  return `itms-services://?action=download-manifest&url=${encodeURIComponent(plistUrl)}`
}

const isIpaUrl = (url?: string | null) =>
  Boolean(url && url.toLowerCase().split('?')[0].endsWith('.ipa'))

const isAppleStoreOrTestFlight = (url?: string | null) =>
  Boolean(url && (url.includes('testflight.apple.com') || url.includes('apps.apple.com')))

const localizedNotes = (row: any) => {
  if (!row) return ''
  if (locale.value === 'ja') return row.release_notes_ja || row.release_notes_en || row.release_notes_vi
  if (locale.value === 'en') return row.release_notes_en || row.release_notes_vi
  return row.release_notes_vi || row.release_notes_en
}

const findSlot = (target: string, platform: string, env: string) =>
  allLatest.value.find(
    x => x.app_target === target && x.platform === platform && x.env_status === env
  ) || null

const appCards = computed(() => [
  {
    target: 'DRIVER',
    name: 'VnDriveZ Driver',
    subtitle:
      locale.value === 'ja'
        ? 'ドライバー専用アプリ（ナビ・シフト・経費申請）'
        : locale.value === 'en'
          ? 'Chauffeur App (Multi-stop Nav, Shift & Expenses)'
          : 'Ứng dụng Tài xế (Dẫn đường đa chặng, Chấm công & Chi phí)',
    ios: findSlot('DRIVER', 'IOS', selectedEnv.value),
    android: findSlot('DRIVER', 'ANDROID', selectedEnv.value)
  },
  {
    target: 'CUSTOMER',
    name: 'VnDriveZ Customer',
    subtitle:
      locale.value === 'ja'
        ? '法人顧客専用アプリ（配車予約・リアルタイムGPS追跡）'
        : locale.value === 'en'
          ? 'Corporate Customer App (Slot Booking & Live GPS)'
          : 'Ứng dụng Khách hàng (Đặt xe theo ca, Theo dõi GPS & Duyệt OT)',
    ios: findSlot('CUSTOMER', 'IOS', selectedEnv.value),
    android: findSlot('CUSTOMER', 'ANDROID', selectedEnv.value)
  }
])

const L = computed(() => {
  if (locale.value === 'ja') {
    return {
      iosInstantTitle: 'iPhoneホーム画面へワンタップインストール (.mobileconfig)',
      recommendedBadge: 'Mac・証明書不要ですぐ検証可能',
      iosInstantDesc: 'Apple構成プロファイルを使って、分離された専用アプリアイコンとフルスクリーン画面をiPhoneのホーム画面へ即座に追加します。',
      btnInstallProfile: 'iOS構成プロファイル (.mobileconfig) を入れる',
      btnOpenSafariPwa: 'Safariでフルスクリーン起動',
      iosStepsLabel: 'iPhoneでの手順 (15秒)',
      iosProfileSteps: '「許可」をタップ → iPhoneの「設定」アプリを開く → 「プロファイルがダウンロード済み」→「インストール」で完了！',
      iosNativeIpaTitle: 'ネイティブ .IPA パッケージ (OTA / Sideloadly / TestFlight)',
      btnOtaInstall: 'iPhoneへOTA直接インストール',
      btnDownloadRawIpa: '.IPA ファイルをダウンロード',
      btnOpenTestFlightStore: 'TestFlight / App Store を開く',
      iosCiHint: 'GitHub Actions (macos-latest) でビルドした .IPA を S3 にアップロードすると OTA / Sideloadly で実機検証できます。',
      btnDownloadAndroidApk: 'Android .APK をダウンロード',
      allAppsHeading: 'Driver & Customer アプリ一覧 (iOS & Android)',
      backToAdmin: '管理画面のアプリバージョン管理へ戻る'
    }
  }
  if (locale.value === 'en') {
    return {
      iosInstantTitle: '1-Tap iPhone Home Screen Install (.mobileconfig Profile)',
      recommendedBadge: 'Test Immediately • No Mac / $99 Cert Needed',
      iosInstantDesc: 'Installs VnDriveZ Driver or VnDriveZ Customer onto your iPhone Home Screen with its dedicated icon and fullscreen standalone UI.',
      btnInstallProfile: 'Install iOS Profile (.mobileconfig)',
      btnOpenSafariPwa: 'Open Fullscreen in Safari',
      iosStepsLabel: 'iPhone Steps (15 sec)',
      iosProfileSteps: 'Tap "Allow" → Open iPhone Settings → "Profile Downloaded" → Tap "Install"!',
      iosNativeIpaTitle: 'Native .IPA Build (OTA / Sideloadly / TestFlight)',
      btnOtaInstall: '1-Tap OTA Install (.IPA)',
      btnDownloadRawIpa: 'Download Raw .IPA File',
      btnOpenTestFlightStore: 'Open TestFlight / App Store',
      iosCiHint: 'Build native .IPA files automatically via GitHub Actions (macos-latest) and upload to S3 or sideload via Sideloadly / AltStore.',
      btnDownloadAndroidApk: 'Download Android .APK',
      allAppsHeading: 'All Driver & Customer Builds (iOS & Android)',
      backToAdmin: 'Back to Admin App Version Management'
    }
  }
  return {
    iosInstantTitle: 'Cài nhanh lên Màn hình chính iPhone (.mobileconfig)',
    recommendedBadge: 'Test ngay 15 giây • Không cần Mac / Chứng chỉ $99',
    iosInstantDesc: 'Tự động gắn ứng dụng VnDriveZ Driver hoặc VnDriveZ Customer với icon riêng và chế độ Fullscreen gốc lên Màn hình chính iPhone.',
    btnInstallProfile: 'Cài Hồ sơ iOS (.mobileconfig)',
    btnOpenSafariPwa: 'Mở bản Safari Fullscreen',
    iosStepsLabel: 'Thao tác trên iPhone (15 giây)',
    iosProfileSteps: 'Bấm "Cho phép (Allow)" → Mở Cài đặt (Settings) trên iPhone → chọn "Đã tải về hồ sơ" → Bấm "Cài đặt (Install)" là xong!',
    iosNativeIpaTitle: 'Gói .IPA Native (Cài OTA / Sideloadly / TestFlight)',
    btnOtaInstall: 'Cài OTA trực tiếp lên iPhone',
    btnDownloadRawIpa: 'Tải file .IPA gốc',
    btnOpenTestFlightStore: 'Mở TestFlight / App Store',
    iosCiHint: 'File .IPA native được build tự động miễn phí trên GitHub Actions (macos-latest); có thể cài qua Sideloadly / AltStore hoặc upload lên S3 để cài OTA.',
    btnDownloadAndroidApk: 'Tải file cài đặt Android (.APK)',
    allAppsHeading: 'Danh sách Bộ cài Driver & Customer (iOS & Android)',
    backToAdmin: 'Quay lại Quản trị Phiên bản App (/masters/app-versions)'
  }
})

const loadData = async () => {
  try {
    const res = await fetch(`${effectiveApiBase.value}/app-versions/latest`).then(r => r.json())
    allLatest.value = Array.isArray(res?.data) ? res.data : []
  } catch {}

  const qId = typeof route.query.id === 'string' ? route.query.id.trim() : ''
  if (qId) {
    try {
      const single = await fetch(`${effectiveApiBase.value}/app-versions/${qId}/public`).then(r => r.json())
      if (single?.data) {
        focusedVersion.value = single.data
        if (single.data.env_status === 'DEV' || single.data.env_status === 'PRODUCTION') {
          selectedEnv.value = single.data.env_status
        }
      }
    } catch {}
  }
}

onMounted(loadData)
</script>
