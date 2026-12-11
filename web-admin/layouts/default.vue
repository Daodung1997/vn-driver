<template>
  <div class="min-h-screen bg-slate-100/90 flex flex-col">
    <!-- Rich Vibrant Royal-Ocean Blue Top Horizontal Enterprise Navigation Bar -->
    <header class="h-14 bg-gradient-to-r from-slate-900 via-blue-950 to-indigo-950 text-white border-b border-blue-900/50 px-3 sm:px-4 lg:px-5 flex items-center justify-between gap-2 sticky top-0 z-40 shadow-md shadow-blue-900/10">
      <!-- Left: Mobile Hamburger + Brand + Desktop Horizontal Navigation Links -->
      <div class="flex items-center gap-2 sm:gap-2.5 lg:gap-3.5 min-w-0">
        <button
          type="button"
          @click="showMobileMenu = true"
          class="lg:hidden inline-flex items-center justify-center w-8 h-8 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white shrink-0 transition"
          :title="locale === 'ja' ? 'メニュー' : locale === 'en' ? 'Menu' : 'Mở menu điều hướng'"
        >
          <Menu class="w-4 h-4" />
        </button>
        <NuxtLink to="/" class="flex items-center gap-2 shrink-0 group">
          <BrandLogoAdmin size="sm" class="w-8 h-8 group-hover:scale-105 transition-transform shadow-sm rounded-lg ring-1 ring-white/25" />
          <div class="leading-tight hidden sm:block">
            <div class="font-extrabold text-sm tracking-tight text-white flex items-center gap-1.5">
              <span>VnDriveZ</span>
              <span class="px-1.5 py-0.5 rounded bg-cyan-400/20 text-cyan-100 border border-cyan-300/35 text-[9px] font-extrabold tracking-wider">ADMIN</span>
            </div>
            <div class="text-[10px] text-blue-100/85 truncate max-w-[155px] hidden 2xl:block">{{ t('brandSubtitle') }}</div>
          </div>
        </NuxtLink>

        <div class="h-5 w-px bg-white/20 hidden md:block shrink-0"></div>

        <nav class="hidden lg:flex items-center gap-0.5 xl:gap-1 overflow-x-auto no-scrollbar py-1">
          <NuxtLink
            v-for="item in navItems"
            :key="item.to"
            :to="item.to"
            :class="[
              'flex items-center gap-1.5 px-2.5 py-1.5 rounded-xl text-[11.5px] xl:text-xs font-bold whitespace-nowrap transition-all duration-150',
              (item.to === '/' ? route.path === '/' : route.path.startsWith(item.to))
                ? 'bg-white text-blue-800 shadow-sm'
                : 'text-blue-100 hover:bg-white/15 hover:text-white'
            ]"
          >
            <component :is="item.icon" class="w-3.5 h-3.5 shrink-0" />
            <span>{{ t(item.label) }}</span>
          </NuxtLink>
        </nav>
      </div>

      <!-- Right: Quick Search (Ctrl+K) + Landing Link + Realtime Status + Language Switcher + User & Logout -->
      <div class="flex items-center gap-1.5 shrink-0">
        <button
          type="button"
          @click="showQuickSearch = true"
          class="inline-flex items-center gap-1 px-2 py-1.5 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-[11px] font-bold text-white transition"
          :title="locale === 'ja' ? 'クイック検索 (Ctrl+K)' : locale === 'en' ? 'Quick Search (Ctrl+K)' : 'Tìm kiếm nhanh toàn hệ thống (Ctrl+K)'"
        >
          <Search class="w-3.5 h-3.5 text-cyan-200" />
          <span class="hidden 2xl:inline font-mono text-[10px] text-cyan-100">Ctrl+K</span>
        </button>

        <button
          type="button"
          @click="openNotifDrawer"
          class="relative inline-flex items-center justify-center w-8 h-8 rounded-xl bg-white/15 hover:bg-white/25 border border-white/25 text-white transition"
          :title="locale === 'ja' ? '通知センター' : locale === 'en' ? 'Notifications' : 'Trung tâm thông báo'"
        >
          <Bell class="w-4 h-4 text-cyan-100" />
          <span
            v-if="unreadNotificationsCount > 0"
            class="absolute -top-1 -right-1 min-w-[16px] h-4 px-1 rounded-full bg-rose-500 text-white text-[9.5px] font-extrabold flex items-center justify-center shadow ring-2 ring-blue-800"
          >
            {{ unreadNotificationsCount > 99 ? '99+' : unreadNotificationsCount }}
          </span>
        </button>

        <NuxtLink
          to="/welcome"
          class="hidden lg:inline-flex items-center gap-1 px-2 py-1.5 rounded-xl bg-white/15 hover:bg-white/25 border border-white/20 text-[11px] font-bold text-cyan-100 transition"
          :title="locale === 'ja' ? 'サービス紹介ランディングページ' : locale === 'en' ? 'Service Introduction Landing Page' : 'Trang giới thiệu dịch vụ VnDriveZ'"
        >
          <Globe class="w-3.5 h-3.5" />
          <span class="hidden 2xl:inline">{{ locale === 'ja' ? '紹介LP' : locale === 'en' ? 'Landing' : 'Giới thiệu' }}</span>
        </NuxtLink>
        <div
          class="hidden 2xl:flex items-center gap-1.5 px-2 py-1 rounded-full bg-blue-900/40 border border-white/20 text-[11px]"
          :title="wsConnected ? t('wsTooltipOk') : t('wsTooltipSync')"
        >
          <span :class="['w-2 h-2 rounded-full', wsConnected ? 'bg-emerald-400 animate-pulse' : 'bg-amber-300']"></span>
          <span class="text-blue-50 font-semibold">{{ wsConnected ? t('wsOnline') : t('wsOffline') }}</span>
        </div>

        <div class="flex items-center gap-0.5 bg-blue-900/40 p-0.5 rounded-xl border border-white/20 shrink-0">
          <button
            v-for="lang in (['vi', 'en', 'ja'] as const)"
            :key="lang"
            @click="changeLang(lang)"
            :class="[
              'px-1.5 sm:px-2 py-1 rounded-lg text-[10.5px] sm:text-[11px] font-bold transition',
              locale === lang ? 'bg-white text-blue-800 shadow-2xs' : 'text-blue-100 hover:text-white hover:bg-white/10'
            ]"
          >
            {{ lang === 'vi' ? 'VI' : lang === 'en' ? 'EN' : 'JP' }}
          </button>
        </div>

        <button
          v-if="user"
          type="button"
          @click="openSelfProfileModal"
          class="hidden md:flex items-center gap-2 pl-2.5 pr-2 py-1 rounded-xl border-l border-white/20 hover:bg-white/15 transition text-left"
          :title="locale === 'ja' ? 'プロフィール・アバター編集' : locale === 'en' ? 'Edit Profile & Avatar' : 'Cập nhật Avatar, Họ tên & Số điện thoại'"
        >
          <img
            v-if="resolveMediaUrl(user.avatar_url)"
            :src="resolveMediaUrl(user.avatar_url)"
            class="w-7 h-7 rounded-full object-cover border border-cyan-200 shrink-0"
            alt="Avatar"
          />
          <div v-else class="w-7 h-7 rounded-full bg-white/20 border border-white/30 flex items-center justify-center text-[11px] font-bold text-white shrink-0">
            {{ userInitials }}
          </div>
          <div class="hidden xl:block text-left leading-tight">
            <div class="text-xs font-bold text-white max-w-[130px] truncate">{{ user.full_name }}</div>
            <div class="text-[10px] text-cyan-200 font-semibold tracking-wide">{{ user.phone || te(user.role) }}</div>
          </div>
        </button>

        <button
          @click="handleLogout"
          class="hidden sm:flex items-center gap-1 px-2.5 py-1.5 rounded-xl bg-white/15 hover:bg-rose-500 border border-white/20 hover:border-rose-400 text-[11px] font-bold text-white transition"
          :title="t('logout')"
        >
          <LogOut class="w-3.5 h-3.5" />
          <span class="hidden lg:inline">{{ t('logout') }}</span>
        </button>
      </div>
    </header>

    <!-- Full-Bleed Workspace Optimized for Wide Dispatch Matrices & Maps -->
    <main
      :class="[
        'flex-1 w-full overflow-x-hidden',
        route.path.startsWith('/dispatch') || route.path.startsWith('/fleet')
          ? 'px-2 sm:px-3 py-2 sm:py-2.5'
          : 'px-3 sm:px-5 py-3 sm:py-4'
      ]"
    >
      <slot />
    </main>

    <ToastContainer />
    <GlobalQuickCommandModal v-model="showQuickSearch" />

    <!-- Mobile / Tablet Navigation Drawer (< lg) -->
    <div
      v-if="showMobileMenu"
      @click.self="showMobileMenu = false"
      class="fixed inset-0 bg-slate-950/40 backdrop-blur-[2px] z-50 flex lg:hidden"
    >
      <div class="w-[84vw] max-w-[320px] h-[100dvh] bg-white shadow-2xl flex flex-col border-r border-slate-200">
        <div class="px-4 py-3.5 bg-gradient-to-r from-slate-900 via-blue-950 to-indigo-950 text-white flex items-center justify-between shrink-0">
          <div class="flex items-center gap-2">
            <span class="font-extrabold text-sm tracking-tight">VnDriveZ Admin</span>
            <span
              :class="[
                'inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-bold border',
                wsConnected ? 'bg-emerald-500/20 border-emerald-300/40 text-emerald-100' : 'bg-amber-500/20 border-amber-300/40 text-amber-100'
              ]"
            >
              <span :class="['w-1.5 h-1.5 rounded-full', wsConnected ? 'bg-emerald-300' : 'bg-amber-300']"></span>
              {{ wsConnected ? t('wsOnline') : t('wsOffline') }}
            </span>
          </div>
          <button
            type="button"
            @click="showMobileMenu = false"
            class="w-8 h-8 rounded-lg bg-white/15 hover:bg-white/25 border border-white/25 text-white flex items-center justify-center"
          >
            <X class="w-4 h-4" />
          </button>
        </div>

        <!-- Mobile Profile Summary -->
        <button
          v-if="user"
          type="button"
          @click="showMobileMenu = false; openSelfProfileModal()"
          class="mx-3 mt-3 p-3 rounded-xl bg-slate-50 hover:bg-blue-50/60 border border-slate-200 flex items-center gap-3 text-left transition shrink-0"
        >
          <img
            v-if="resolveMediaUrl(user.avatar_url)"
            :src="resolveMediaUrl(user.avatar_url)"
            class="w-10 h-10 rounded-full object-cover border border-blue-200 shrink-0"
            alt="Avatar"
          />
          <div v-else class="w-10 h-10 rounded-full bg-blue-800 text-white flex items-center justify-center text-xs font-extrabold shrink-0">
            {{ userInitials }}
          </div>
          <div class="min-w-0 flex-1">
            <div class="text-xs font-extrabold text-slate-900 truncate">{{ user.full_name }}</div>
            <div class="text-[11px] text-slate-500 truncate">{{ user.phone || te(user.role) }}</div>
          </div>
        </button>

        <!-- Primary Mobile Nav Links -->
        <nav class="flex-1 overflow-y-auto p-3 space-y-1">
          <NuxtLink
            v-for="item in navItems"
            :key="item.to"
            :to="item.to"
            @click="showMobileMenu = false"
            :class="[
              'flex items-center gap-3 px-3.5 py-2.5 rounded-xl text-xs font-bold transition',
              (item.to === '/' ? route.path === '/' : route.path.startsWith(item.to))
                ? 'bg-blue-800 text-white shadow-sm'
                : 'text-slate-700 hover:bg-slate-100'
            ]"
          >
            <component :is="item.icon" class="w-4 h-4 shrink-0" />
            <span>{{ t(item.label) }}</span>
          </NuxtLink>

          <div class="pt-2 mt-2 border-t border-slate-200 space-y-1">
            <NuxtLink
              to="/welcome"
              @click="showMobileMenu = false"
              class="flex items-center gap-3 px-3.5 py-2.5 rounded-xl text-xs font-bold text-slate-700 hover:bg-slate-100 transition"
            >
              <Globe class="w-4 h-4 shrink-0 text-blue-800" />
              <span>{{ locale === 'ja' ? 'サービス紹介ページ' : locale === 'en' ? 'Landing Page' : 'Trang giới thiệu VnDriveZ' }}</span>
            </NuxtLink>
            <button
              type="button"
              @click="showMobileMenu = false; openNotifManagementPage()"
              class="w-full flex items-center gap-3 px-3.5 py-2.5 rounded-xl text-xs font-bold text-slate-700 hover:bg-slate-100 transition text-left"
            >
              <Bell class="w-4 h-4 shrink-0 text-blue-800" />
              <span>{{ locale === 'ja' ? '通知履歴管理' : locale === 'en' ? 'Notification History' : 'Quản lý lịch sử thông báo' }}</span>
            </button>
          </div>
        </nav>

        <div class="p-3 border-t border-slate-200 bg-slate-50 shrink-0">
          <button
            type="button"
            @click="showMobileMenu = false; handleLogout()"
            class="w-full flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-rose-50 hover:bg-rose-100 border border-rose-200 text-rose-700 text-xs font-bold transition"
          >
            <LogOut class="w-4 h-4" />
            <span>{{ t('logout') }}</span>
          </button>
        </div>
      </div>
    </div>

    <!-- Slide-Over Notification Inbox Drawer -->
    <div
      v-if="showNotifDrawer"
      @click.self="showNotifDrawer = false"
      class="fixed inset-0 bg-slate-950/30 backdrop-blur-[2px] z-50 flex justify-end"
    >
      <div class="w-full max-w-md h-[100dvh] bg-slate-50 border-l border-slate-200 shadow-2xl flex flex-col text-xs">
        <div class="px-4 py-3 bg-gradient-to-r from-slate-900 via-blue-950 to-indigo-950 text-white flex items-center justify-between shrink-0">
          <div class="flex items-center gap-2">
            <Bell class="w-4 h-4 text-cyan-200" />
            <div>
              <h3 class="font-extrabold text-sm leading-tight">
                {{ locale === 'ja' ? '通知センター' : locale === 'en' ? 'Notification Center' : 'Trung tâm thông báo' }}
              </h3>
              <p class="text-[10.5px] text-blue-100">
                {{ unreadNotificationsCount }}
                {{ locale === 'ja' ? '件の未読' : locale === 'en' ? 'unread' : 'thông báo chưa đọc' }}
              </p>
            </div>
          </div>
          <div class="flex items-center gap-1.5">
            <button
              v-if="unreadNotificationsCount > 0"
              type="button"
              @click="markAllNotificationsRead"
              class="px-2.5 py-1 rounded-lg bg-white/15 hover:bg-white/25 border border-white/20 text-[11px] font-bold inline-flex items-center gap-1 transition"
            >
              <CheckCheck class="w-3.5 h-3.5" />
              <span>{{ locale === 'ja' ? 'すべて既読' : locale === 'en' ? 'Mark all' : 'Đọc tất cả' }}</span>
            </button>
            <button
              type="button"
              @click="showNotifDrawer = false"
              class="w-7 h-7 rounded-lg bg-white/15 hover:bg-white/25 border border-white/25 text-white font-bold flex items-center justify-center"
            >
              ✕
            </button>
          </div>
        </div>

        <!-- Category Filter Bar with Per-Type Counts -->
        <div class="px-3 py-2 bg-white border-b border-slate-200 flex items-center gap-1.5 overflow-x-auto no-scrollbar shrink-0">
          <button
            v-for="tab in notifFilterTabs"
            :key="tab.id"
            type="button"
            @click="notifFilter = tab.id"
            :class="[
              'px-2.5 py-1 rounded-lg font-bold text-[11px] whitespace-nowrap transition border inline-flex items-center gap-1.5',
              notifFilter === tab.id
                ? 'bg-blue-800 text-white border-blue-800'
                : 'bg-slate-50 hover:bg-slate-100 text-slate-600 border-slate-200'
            ]"
          >
            <span>{{ tab.label }}</span>
            <span
              :class="[
                'px-1.5 py-0.2 rounded-full text-[9.5px] font-extrabold',
                notifFilter === tab.id ? 'bg-white/20 text-white' : 'bg-slate-200/80 text-slate-700'
              ]"
            >
              {{ tab.count }}
            </span>
          </button>
        </div>

        <!-- Per-Category Breakdown Strip -->
        <div
          v-if="notificationCategoryCounts.length > 0"
          class="px-3 py-1.5 bg-slate-100/80 border-b border-slate-200 flex items-center gap-1.5 overflow-x-auto no-scrollbar shrink-0"
        >
          <span
            v-for="cat in notificationCategoryCounts"
            :key="cat.category"
            class="px-2 py-0.5 rounded-md bg-white border border-slate-200 text-[10px] font-bold text-slate-700 whitespace-nowrap inline-flex items-center gap-1"
          >
            <span>{{ cat.category }}</span>
            <span class="text-blue-700">{{ cat.total }}</span>
            <span v-if="cat.unread > 0" class="text-rose-600">({{ cat.unread }}*)</span>
          </span>
        </div>

        <!-- Notification List -->
        <div class="flex-1 overflow-y-auto p-3 space-y-2">
          <div v-if="filteredNotifications.length === 0" class="py-12 text-center text-slate-400 font-medium">
            {{ locale === 'ja' ? '通知はありません' : locale === 'en' ? 'No notifications yet' : 'Chưa có thông báo nào' }}
          </div>
          <button
            v-for="n in filteredNotifications"
            :key="n.id"
            type="button"
            @click="onClickNotificationItem(n)"
            :class="[
              'w-full text-left p-3 rounded-xl border transition space-y-1',
              n.is_read
                ? 'bg-white border-slate-200/80 hover:border-slate-300'
                : 'bg-blue-50/60 border-blue-200 hover:border-blue-400 shadow-2xs'
            ]"
          >
            <div class="flex items-start justify-between gap-2">
              <span
                :class="[
                  'font-extrabold text-[12px] leading-snug',
                  n.severity === 'CRITICAL'
                    ? 'text-rose-700'
                    : n.severity === 'WARNING'
                    ? 'text-amber-800'
                    : n.severity === 'SUCCESS'
                    ? 'text-emerald-800'
                    : 'text-slate-900'
                ]"
              >
                {{ notifTitle(n) }}
              </span>
              <span
                v-if="!n.is_read"
                class="w-2 h-2 rounded-full bg-blue-800 shrink-0 mt-1"
              ></span>
            </div>
            <p class="text-[11px] text-slate-600 leading-relaxed">{{ notifBody(n) }}</p>
            <div class="flex items-center justify-between text-[10px] text-slate-400 pt-0.5">
              <span class="px-1.5 py-0.2 rounded bg-slate-100 text-slate-600 font-semibold">{{ n.category }}</span>
              <span class="font-mono">{{ fmtNotifTime(n.created_at) }}</span>
            </div>
          </button>
        </div>

        <!-- Drawer Footer: Jump to Full Historical List & Management Console -->
        <div class="p-3 bg-white border-t border-slate-200 shrink-0">
          <button
            type="button"
            @click="openNotifManagementPage"
            class="w-full py-2 px-3 rounded-xl bg-blue-800 hover:bg-blue-900 text-white font-bold text-xs flex items-center justify-center gap-1.5 shadow-xs transition"
          >
            <span>{{ locale === 'ja' ? '履歴一覧・通知管理ページを開く →' : locale === 'en' ? 'View Full History & Manage Notifications →' : 'Xem toàn bộ lịch sử & Quản lý thông báo →' }}</span>
          </button>
        </div>
      </div>
    </div>

    <!-- Self-Service Profile & S3 Avatar + Phone History Modal -->
    <UiModal
      v-model="showProfileModal"
      :title="locale === 'ja' ? '個人情報・アバター設定' : locale === 'en' ? 'My Profile & S3 Avatar' : 'Thông tin cá nhân & Ảnh đại diện (S3)'"
      max-width="lg"
    >
      <div class="space-y-4 text-xs">
        <div class="p-4 rounded-2xl bg-slate-50 border border-slate-200/80 flex items-center gap-4">
          <div class="relative shrink-0">
            <img
              v-if="resolveMediaUrl(profileForm.avatar_url)"
              :src="resolveMediaUrl(profileForm.avatar_url)"
              class="w-16 h-16 rounded-2xl object-cover border-2 border-white shadow"
              alt="Avatar"
            />
            <div v-else class="w-16 h-16 rounded-2xl bg-gradient-to-br from-blue-800 to-indigo-900 text-white font-extrabold text-lg flex items-center justify-center shadow">
              {{ userInitials }}
            </div>
          </div>
          <div class="min-w-0 flex-1 space-y-1.5">
            <div class="font-bold text-slate-900 truncate">{{ user?.email }} • {{ te(user?.role) }}</div>
            <div class="flex items-center gap-2 flex-wrap">
              <label class="px-3 py-1.5 rounded-xl bg-blue-800 hover:bg-blue-900 text-white font-bold cursor-pointer transition inline-flex items-center gap-1.5">
                <span>{{ uploadingAvatar ? '...' : (locale === 'ja' ? 'S3へ写真アップロード' : locale === 'en' ? 'Upload S3 Avatar' : 'Tải ảnh đại diện S3') }}</span>
                <input type="file" accept="image/*" class="hidden" :disabled="uploadingAvatar" @change="onPickSelfAvatar" />
              </label>
              <button
                v-if="profileForm.avatar_url"
                type="button"
                @click="profileForm.avatar_url = ''"
                class="px-2.5 py-1.5 rounded-xl bg-rose-50 hover:bg-rose-100 text-rose-700 font-semibold transition"
              >
                {{ locale === 'ja' ? '削除' : locale === 'en' ? 'Remove' : 'Gỡ ảnh' }}
              </button>
            </div>
          </div>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
          <div>
            <label class="block text-[11px] font-bold text-slate-600 mb-1">{{ t('fieldFullName') }} *</label>
            <input v-model="profileForm.full_name" class="ui-input" />
          </div>
          <div>
            <label class="block text-[11px] font-bold text-slate-600 mb-1">{{ t('fieldPhone') }}</label>
            <input v-model="profileForm.phone" class="ui-input font-mono" placeholder="0901234567" />
          </div>
        </div>

        <div
          v-if="profileOriginalPhone && profileForm.phone.trim() !== profileOriginalPhone"
          class="p-3 rounded-xl bg-amber-50 border border-amber-200 text-amber-900 font-medium"
        >
          {{
            locale === 'ja'
              ? `変更前の電話番号 (${profileOriginalPhone}) は履歴に自動保存されます。`
              : locale === 'en'
              ? `Your previous phone (${profileOriginalPhone}) will be automatically archived in phone history.`
              : `Số điện thoại cũ (${profileOriginalPhone}) sẽ được tự động lưu lại vào lịch sử để ghi chú và theo dõi.`
          }}
        </div>

        <div>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ locale === 'ja' ? '電話番号メモ・変更理由' : locale === 'en' ? 'Phone Note / Change Reason' : 'Ghi chú số điện thoại / Lý do thay đổi' }}
          </label>
          <input
            v-model="profileForm.phone_note"
            class="ui-input"
            :placeholder="locale === 'ja' ? '例：社用番号へ変更...' : locale === 'en' ? 'e.g. Switched to new work SIM...' : 'VD: Đổi sang số công ty mới, số cũ vẫn nhận Zalo...'"
          />
        </div>

        <div
          v-if="profileMeta.previous_phone || profileMeta.phone_history.length > 0"
          class="p-3.5 rounded-xl bg-slate-50 border border-slate-200 space-y-2"
        >
          <div class="flex items-center justify-between gap-2 flex-wrap">
            <span class="font-bold text-slate-800">
              {{ locale === 'ja' ? '旧電話番号・変更履歴' : locale === 'en' ? 'Previous Phone & Change History' : 'Số điện thoại cũ & Lịch sử thay đổi' }}
            </span>
            <span v-if="profileMeta.previous_phone" class="px-2 py-0.5 rounded-md bg-amber-100 text-amber-900 font-mono font-bold text-[11px]">
              {{ locale === 'ja' ? '旧番号' : locale === 'en' ? 'Previous' : 'Số cũ gần nhất' }}: {{ profileMeta.previous_phone }}
            </span>
          </div>
          <div v-if="profileMeta.phone_history.length > 0" class="divide-y divide-slate-200/70 max-h-36 overflow-y-auto">
            <div v-for="(h, idx) in profileMeta.phone_history" :key="idx" class="py-1.5 flex items-start justify-between gap-2">
              <div>
                <span class="font-mono font-bold text-slate-800">{{ h.old_phone }} → {{ h.new_phone }}</span>
                <p v-if="h.note" class="text-[11px] text-slate-600 mt-0.5">📝 {{ h.note }}</p>
              </div>
              <span class="text-[10px] font-mono text-slate-400 shrink-0">{{ h.changed_at ? new Date(h.changed_at).toLocaleString() : '' }}</span>
            </div>
          </div>
        </div>

        <!-- SCR_WEB_019: Password Change via 6-Digit Email OTP (60s Cooldown, 8-64 Chars Policy) -->
        <div class="p-3.5 rounded-xl bg-indigo-50/60 border border-indigo-200/80 space-y-2.5">
          <div class="flex items-center justify-between gap-2 flex-wrap">
            <div class="flex items-center gap-2 font-bold text-indigo-950">
              <KeyRound class="w-4 h-4 text-indigo-600" />
              <span>{{ locale === 'ja' ? 'パスワード変更 (メールOTP認証)' : locale === 'en' ? 'Change Password (Email OTP)' : 'Đổi mật khẩu tài khoản (OTP Email)' }}</span>
            </div>
            <button
              type="button"
              :disabled="sendingPwOtp || pwOtpCooldown > 0"
              @click="requestChangePasswordOtp"
              class="px-3 py-1.5 rounded-lg bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white text-[11px] font-bold inline-flex items-center gap-1.5 transition"
            >
              <Loader2 v-if="sendingPwOtp" class="w-3 h-3 animate-spin" />
              <span>
                {{
                  pwOtpCooldown > 0
                    ? `${locale === 'ja' ? '再送信まで' : locale === 'en' ? 'Resend in' : 'Gửi lại sau'} ${pwOtpCooldown}s`
                    : (locale === 'ja' ? '認証コード送信 (5分有効)' : locale === 'en' ? 'Send 6-Digit OTP' : 'Gửi mã OTP 6 số')
                }}
              </span>
            </button>
          </div>

          <div class="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <div>
              <label class="block text-[11px] font-bold text-slate-600 mb-1">
                {{ locale === 'ja' ? 'メールOTP (6桁)' : locale === 'en' ? 'Email OTP (6 digits)' : 'Mã OTP (6 chữ số)' }}
              </label>
              <input
                v-model="pwForm.otp_code"
                maxlength="6"
                placeholder="123456"
                class="ui-input font-mono tracking-widest bg-white"
              />
            </div>
            <div>
              <label class="block text-[11px] font-bold text-slate-600 mb-1">
                {{ locale === 'ja' ? '新しいパスワード (英数字8〜64文字)' : locale === 'en' ? 'New Password (8–64 letters+digits)' : 'Mật khẩu mới (8–64 chữ + số)' }}
              </label>
              <input
                v-model="pwForm.new_password"
                type="password"
                maxlength="64"
                placeholder="Min 8 chars, no spaces"
                class="ui-input bg-white"
              />
            </div>
          </div>

          <div class="flex items-center justify-between gap-2 flex-wrap">
            <span class="text-[10.5px] text-slate-500">
              {{ locale === 'ja' ? '空白なし・英字+数字を含む8〜64文字。' : locale === 'en' ? '8–64 chars, letters + numbers, no spaces.' : 'Chuẩn: 8–64 ký tự gồm chữ & số, không khoảng trắng.' }}
            </span>
            <button
              type="button"
              :disabled="changingPw || !pwForm.otp_code.trim() || !pwForm.new_password"
              @click="submitChangePasswordOtp"
              class="px-3 py-1.5 rounded-lg bg-emerald-600 hover:bg-emerald-700 disabled:opacity-50 text-white text-[11px] font-bold inline-flex items-center gap-1.5 transition"
            >
              <Loader2 v-if="changingPw" class="w-3 h-3 animate-spin" />
              <span>{{ locale === 'ja' ? 'パスワード更新' : locale === 'en' ? 'Update Password' : 'Xác nhận đổi MK' }}</span>
            </button>
          </div>
        </div>

        <div class="flex justify-end gap-2 pt-2">
          <button type="button" :disabled="savingProfile || uploadingAvatar" @click="showProfileModal = false" class="ui-btn-secondary">
            <X class="w-3.5 h-3.5" />
            <span>{{ locale === 'ja' ? 'キャンセル' : locale === 'en' ? 'Cancel' : 'Đóng' }}</span>
          </button>
          <button type="button" :disabled="savingProfile || uploadingAvatar" @click="saveSelfProfile" class="ui-btn-primary">
            <Loader2 v-if="savingProfile" class="w-3.5 h-3.5 animate-spin" />
            <Save v-else class="w-3.5 h-3.5" />
            <span>{{ savingProfile ? '...' : (locale === 'ja' ? '保存する' : locale === 'en' ? 'Save Profile' : 'Lưu thông tin') }}</span>
          </button>
        </div>
      </div>
    </UiModal>
  </div>
</template>

<script setup lang="ts">
import {
  LayoutDashboard,
  CalendarClock,
  MapPin,
  Database,
  CheckCircle2,
  MessageSquareText,
  Globe,
  Search,
  Bell,
  CheckCheck,
  LogOut,
  Save,
  X,
  Loader2,
  Menu,
  KeyRound
} from 'lucide-vue-next'
import type { LocaleCode } from '~/utils/i18n'

const route = useRoute()
const toast = useToast()
const {
  user,
  locale,
  setLocale,
  t,
  te,
  syncUserProfile,
  logoutSession,
  initFromStorage,
  connectRealtime,
  apiFetch,
  resolveMediaUrl,
  uploadToS3,
  wsConnected,
  notifications,
  unreadNotificationsCount,
  notificationsTotal,
  notificationCategoryCounts,
  fetchNotifications,
  markNotificationRead,
  markAllNotificationsRead
} = useAppState()

const showProfileModal = ref(false)
const showQuickSearch = ref(false)
const showNotifDrawer = ref(false)
const showMobileMenu = ref(false)
const notifFilter = ref<'ALL' | 'UNREAD' | 'REQUESTS' | 'PROXIMITY' | 'ALERTS'>('ALL')

const countByCategories = (cats: string[]) =>
  notificationCategoryCounts.value
    .filter(c => cats.includes(c.category))
    .reduce((sum, c) => sum + Number(c.total || 0), 0)

const notifFilterTabs = computed(() => [
  {
    id: 'ALL' as const,
    label: locale.value === 'ja' ? 'すべて' : locale.value === 'en' ? 'All' : 'Tất cả',
    count: notificationsTotal.value || notifications.value.length
  },
  {
    id: 'UNREAD' as const,
    label: locale.value === 'ja' ? '未読' : locale.value === 'en' ? 'Unread' : 'Chưa đọc',
    count: unreadNotificationsCount.value
  },
  {
    id: 'REQUESTS' as const,
    label: locale.value === 'ja' ? '申請・顧客' : locale.value === 'en' ? 'Requests' : 'Yêu cầu / Duyệt',
    count: countByCategories(['CUSTOMER_REQUEST', 'APPROVAL', 'DRIVER_STATUS'])
  },
  {
    id: 'PROXIMITY' as const,
    label: locale.value === 'ja' ? '接近通知' : locale.value === 'en' ? 'Proximity' : 'Xe gần đến',
    count: countByCategories(['PROXIMITY'])
  },
  {
    id: 'ALERTS' as const,
    label: locale.value === 'ja' ? '警告' : locale.value === 'en' ? 'Alerts' : 'Cảnh báo',
    count: countByCategories(['ALERT', 'SAFETY_ALERT'])
  }
])

const filteredNotifications = computed(() => {
  return notifications.value.filter(n => {
    if (notifFilter.value === 'UNREAD') return !n.is_read
    if (notifFilter.value === 'REQUESTS') return ['CUSTOMER_REQUEST', 'APPROVAL', 'DRIVER_STATUS'].includes(n.category)
    if (notifFilter.value === 'PROXIMITY') return n.category === 'PROXIMITY'
    if (notifFilter.value === 'ALERTS') return ['ALERT', 'SAFETY_ALERT'].includes(n.category) || n.severity === 'CRITICAL'
    return true
  })
})

const notifTitle = (n: any) =>
  (locale.value === 'ja' ? n.title_ja : locale.value === 'en' ? n.title_en : n.title_vi) || n.title_vi

const notifBody = (n: any) =>
  (locale.value === 'ja' ? n.body_ja : locale.value === 'en' ? n.body_en : n.body_vi) || n.body_vi

const fmtNotifTime = (iso?: string) => {
  if (!iso) return ''
  try {
    return new Date(iso).toLocaleString(locale.value === 'ja' ? 'ja-JP' : locale.value === 'en' ? 'en-US' : 'vi-VN', {
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit'
    })
  } catch {
    return ''
  }
}

const openNotifDrawer = async () => {
  showNotifDrawer.value = true
  await fetchNotifications()
}

const openNotifManagementPage = () => {
  showNotifDrawer.value = false
  navigateTo('/notifications')
}

const onClickNotificationItem = async (n: any) => {
  await markNotificationRead(n.id)
  if (n.action_url) {
    showNotifDrawer.value = false
    navigateTo(n.action_url)
  }
}
const uploadingAvatar = ref(false)
const savingProfile = ref(false)
const sendingPwOtp = ref(false)
const changingPw = ref(false)
const pwOtpCooldown = ref(0)
let pwOtpTimer: ReturnType<typeof setInterval> | null = null
const pwForm = reactive({ otp_code: '', new_password: '' })
const { otp6Rule, passwordPolicyRule } = useFieldValidators()

const startPwCooldown = (secs = 60) => {
  pwOtpCooldown.value = secs
  if (pwOtpTimer) clearInterval(pwOtpTimer)
  pwOtpTimer = setInterval(() => {
    if (pwOtpCooldown.value <= 1) {
      pwOtpCooldown.value = 0
      if (pwOtpTimer) {
        clearInterval(pwOtpTimer)
        pwOtpTimer = null
      }
    } else {
      pwOtpCooldown.value -= 1
    }
  }, 1000)
}

const requestChangePasswordOtp = async () => {
  if (sendingPwOtp.value || pwOtpCooldown.value > 0) return
  sendingPwOtp.value = true
  try {
    const res = await apiFetch<any>('/auth/change-password/send-otp', {
      method: 'POST',
      body: JSON.stringify({ lang: locale.value })
    })
    startPwCooldown(Number(res?.cooldown_seconds || 60))
    toast.success(t('otpSentSuccess'))
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    sendingPwOtp.value = false
  }
}

const submitChangePasswordOtp = async () => {
  if (changingPw.value) return
  const otpErr = otp6Rule(pwForm.otp_code, 'OTP')
  if (otpErr) {
    toast.error(t('toastErrorTitle'), otpErr)
    return
  }
  const pwErr = passwordPolicyRule(pwForm.new_password, t('newPasswordLabel'), true)
  if (pwErr) {
    toast.error(t('toastErrorTitle'), pwErr)
    return
  }
  changingPw.value = true
  try {
    await apiFetch('/auth/change-password', {
      method: 'POST',
      body: JSON.stringify({
        otp_code: pwForm.otp_code.trim(),
        new_password: pwForm.new_password
      })
    })
    pwForm.otp_code = ''
    pwForm.new_password = ''
    toast.success(t('toastSavedSuccess'))
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    changingPw.value = false
  }
}

const profileOriginalPhone = ref('')
const profileForm = reactive({
  full_name: '',
  phone: '',
  phone_note: '',
  avatar_url: ''
})
const profileMeta = reactive({
  previous_phone: '' as string,
  phone_history: [] as any[]
})

const hydrateSelfProfile = (u: any) => {
  if (!u) return
  profileForm.full_name = u.full_name || ''
  profileForm.phone = u.phone || ''
  profileOriginalPhone.value = (u.phone || '').trim()
  profileForm.phone_note = u.phone_note || ''
  profileForm.avatar_url = u.avatar_url || ''
  profileMeta.previous_phone = u.previous_phone || ''
  profileMeta.phone_history = Array.isArray(u.phone_history) ? u.phone_history : []
}

const openSelfProfileModal = async () => {
  hydrateSelfProfile(user.value)
  showProfileModal.value = true
  try {
    const res = await apiFetch<any>('/auth/profile')
    if (res?.data) {
      syncUserProfile(res.data)
      hydrateSelfProfile(res.data)
    }
  } catch {}
}

const onPickSelfAvatar = async (ev: Event) => {
  const input = ev.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  uploadingAvatar.value = true
  try {
    const uploaded = await uploadToS3(file, {
      category: 'MASTER_IMAGE',
      entityType: 'users',
      entityId: user.value?.id
    })
    profileForm.avatar_url = uploaded.url
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    uploadingAvatar.value = false
    input.value = ''
  }
}

const saveSelfProfile = async () => {
  if (!profileForm.full_name.trim()) {
    toast.error(t('reqMissingAlert'))
    return
  }
  savingProfile.value = true
  try {
    const res = await apiFetch<any>('/auth/profile', {
      method: 'PATCH',
      body: JSON.stringify({
        full_name: profileForm.full_name.trim(),
        phone: profileForm.phone.trim(),
        phone_note: profileForm.phone_note.trim(),
        avatar_url: profileForm.avatar_url
      })
    })
    if (res?.data) {
      syncUserProfile(res.data)
      hydrateSelfProfile(res.data)
    }
    toast.success(t('toastSavedSuccess'))
    showProfileModal.value = false
  } catch (e: any) {
    toast.error(t('toastErrorTitle'), e.message)
  } finally {
    savingProfile.value = false
  }
}

const navItems = [
  { to: '/', label: 'navDashboard', icon: LayoutDashboard },
  { to: '/dispatch', label: 'navDispatch', icon: CalendarClock },
  { to: '/fleet', label: 'navFleet', icon: MapPin },
  { to: '/masters', label: 'navMasters', icon: Database },
  { to: '/approvals', label: 'navApprovals', icon: CheckCircle2 },
  { to: '/chat', label: 'navChat', icon: MessageSquareText }
]

const userInitials = computed(() => {
  const name = user.value?.full_name || 'DZ'
  const parts = name.trim().split(/\s+/)
  if (parts.length >= 2) return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase()
  return name.slice(0, 2).toUpperCase()
})

const changeLang = async (lang: LocaleCode) => {
  setLocale(lang)
  toast.info(t('langSwitched'))
  try {
    await apiFetch('/auth/preferences', {
      method: 'PATCH',
      body: JSON.stringify({ preferred_lang: lang })
    })
  } catch {}
}

const { signOutNeon } = useNeonAuth()

const handleLogout = async () => {
  await Promise.allSettled([logoutSession(), signOutNeon()])
  navigateTo('/auth/login')
}

const onGlobalKeydown = (e: KeyboardEvent) => {
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
    e.preventDefault()
    showQuickSearch.value = !showQuickSearch.value
  }
}

onMounted(() => {
  initFromStorage()
  connectRealtime()
  fetchNotifications()
  window.addEventListener('keydown', onGlobalKeydown)
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', onGlobalKeydown)
  if (pwOtpTimer) clearInterval(pwOtpTimer)
})
</script>
