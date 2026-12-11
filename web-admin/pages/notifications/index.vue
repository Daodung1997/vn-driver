<template>
  <div class="space-y-4">
    <!-- Top Banner & Mode Switcher -->
    <div class="bg-white rounded-2xl border border-slate-200/80 shadow-xs p-4 sm:p-5 flex flex-col lg:flex-row lg:items-center justify-between gap-4">
      <div class="flex items-start gap-3">
        <div class="w-11 h-11 rounded-2xl bg-gradient-to-br from-blue-600 to-indigo-700 text-white flex items-center justify-center shadow-sm shrink-0">
          <Bell class="w-5 h-5" />
        </div>
        <div>
          <h1 class="text-lg sm:text-xl font-extrabold text-slate-900 tracking-tight">
            {{ L('Lịch sử & Quản lý Thông báo', 'Notification History & Management', '通知履歴・配信管理センター') }}
          </h1>
          <p class="text-xs text-slate-500 mt-0.5">
            {{ L(
              'Theo dõi số lượng theo từng phân loại, tra cứu lịch sử thông báo và gửi thông báo realtime tới Tài xế / Khách hàng.',
              'Track per-type counts, search full historical logs, and broadcast real-time alerts to Drivers & Customers.',
              '種別ごとの件数確認、過去の通知履歴検索、ドライバー・顧客へのリアルタイム配信を一元管理します。'
            ) }}
          </p>
        </div>
      </div>

      <div class="flex flex-wrap items-center gap-2">
        <div class="inline-flex p-1 rounded-xl bg-slate-100 border border-slate-200">
          <button
            type="button"
            @click="switchScope('MY_INBOX')"
            :class="[
              'px-3 py-1.5 rounded-lg text-xs font-bold transition',
              scopeMode === 'MY_INBOX'
                ? 'bg-white text-blue-700 shadow-2xs'
                : 'text-slate-600 hover:text-slate-900'
            ]"
          >
            {{ L('Hộp thư của tôi', 'My Inbox', '自分の受信履歴') }}
          </button>
          <button
            v-if="isManager"
            type="button"
            @click="switchScope('SYSTEM_MANAGE')"
            :class="[
              'px-3 py-1.5 rounded-lg text-xs font-bold transition',
              scopeMode === 'SYSTEM_MANAGE'
                ? 'bg-white text-blue-700 shadow-2xs'
                : 'text-slate-600 hover:text-slate-900'
            ]"
          >
            {{ L('Quản lý Toàn hệ thống', 'System-Wide Audit', '全ユーザー履歴管理') }}
          </button>
        </div>

        <button
          v-if="scopeMode === 'MY_INBOX' && unreadCount > 0"
          type="button"
          :disabled="markingAll"
          @click="handleMarkAllRead"
          class="ui-btn-secondary min-w-[120px] inline-flex items-center justify-center gap-1.5"
        >
          <Loader2 v-if="markingAll" class="w-3.5 h-3.5 animate-spin" />
          <CheckCheck v-else class="w-3.5 h-3.5 text-emerald-600" />
          <span>{{ L('Đọc tất cả', 'Mark All Read', 'すべて既読') }}</span>
        </button>

        <button
          v-if="isManager"
          type="button"
          @click="openBroadcastModal"
          class="ui-btn-primary min-w-[145px] inline-flex items-center justify-center gap-1.5"
        >
          <Send class="w-3.5 h-3.5" />
          <span>{{ L('Gửi thông báo mới', 'Send Broadcast', '新規通知を配信') }}</span>
        </button>
      </div>
    </div>

    <!-- Per-Category Count Breakdown Strip -->
    <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 xl:grid-cols-9 gap-2.5">
      <button
        type="button"
        @click="selectCategoryCard('ALL')"
        :class="[
          'p-3 rounded-2xl border text-left transition flex flex-col justify-between gap-1',
          filters.category === 'ALL'
            ? 'bg-blue-800 text-white border-blue-800 shadow-sm'
            : 'bg-white hover:border-blue-300 border-slate-200/90 text-slate-800'
        ]"
      >
        <div class="text-[10.5px] font-bold uppercase tracking-wider opacity-80">
          {{ L('Tất cả loại', 'All Types', '全種別') }}
        </div>
        <div class="flex items-baseline justify-between gap-2">
          <span class="text-xl font-black">{{ allTotal }}</span>
          <span
            v-if="unreadCount > 0"
            :class="[
              'px-1.5 py-0.5 rounded-full text-[10px] font-extrabold',
              filters.category === 'ALL' ? 'bg-white/20 text-white' : 'bg-rose-100 text-rose-700'
            ]"
          >
            {{ unreadCount }} {{ L('chưa đọc', 'new', '未読') }}
          </span>
        </div>
      </button>

      <button
        v-for="cat in mergedCategoryCards"
        :key="cat.category"
        type="button"
        @click="selectCategoryCard(cat.category)"
        :class="[
          'p-3 rounded-2xl border text-left transition flex flex-col justify-between gap-1',
          filters.category === cat.category
            ? 'bg-indigo-600 text-white border-indigo-600 shadow-sm'
            : 'bg-white hover:border-indigo-300 border-slate-200/90 text-slate-800'
        ]"
      >
        <div class="text-[10.5px] font-bold truncate" :title="categoryLabel(cat.category)">
          {{ categoryLabel(cat.category) }}
        </div>
        <div class="flex items-baseline justify-between gap-1.5">
          <span class="text-xl font-black">{{ cat.total }}</span>
          <span
            v-if="cat.unread > 0"
            :class="[
              'px-1.5 py-0.5 rounded-full text-[10px] font-extrabold',
              filters.category === cat.category ? 'bg-white/20 text-white' : 'bg-rose-100 text-rose-700'
            ]"
          >
            {{ cat.unread }}
          </span>
        </div>
      </button>
    </div>

    <!-- Labeled Search & Filter Panel -->
    <div class="bg-white rounded-2xl border border-slate-200/80 shadow-xs p-4 space-y-3">
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 xl:grid-cols-7 gap-3 items-end">
        <div class="sm:col-span-2">
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Tìm kiếm từ khóa', 'Keyword Search', 'キーワード検索') }}
          </label>
          <div class="relative">
            <Search class="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              v-model="filters.search"
              @keyup.enter="applyFiltersResetPage"
              class="ui-input pl-8"
              :placeholder="scopeMode === 'SYSTEM_MANAGE'
                ? L('Tiêu đề, nội dung, tên/email người nhận...', 'Title, content, recipient name/email...', '件名・本文・宛先名/メール...')
                : L('Tìm theo tiêu đề hoặc nội dung...', 'Search title or body...', '件名または本文で検索...')"
            />
          </div>
        </div>

        <div>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Phân loại thông báo', 'Notification Type', '通知種別') }}
          </label>
          <select v-model="filters.category" @change="applyFiltersResetPage" class="ui-input">
            <option value="ALL">{{ L('Tất cả loại', 'All Types', 'すべて') }}</option>
            <option v-for="c in CATEGORY_ORDER" :key="c" :value="c">{{ categoryLabel(c) }}</option>
          </select>
        </div>

        <div>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Mức độ cảnh báo', 'Severity', '重要度') }}
          </label>
          <select v-model="filters.severity" @change="applyFiltersResetPage" class="ui-input">
            <option value="ALL">{{ L('Tất cả mức độ', 'All Severities', 'すべて') }}</option>
            <option value="CRITICAL">CRITICAL ({{ severityCount('CRITICAL') }})</option>
            <option value="WARNING">WARNING ({{ severityCount('WARNING') }})</option>
            <option value="SUCCESS">SUCCESS ({{ severityCount('SUCCESS') }})</option>
            <option value="INFO">INFO ({{ severityCount('INFO') }})</option>
          </select>
        </div>

        <div>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Trạng thái đọc', 'Read Status', '既読状態') }}
          </label>
          <select v-model="filters.read_status" @change="applyFiltersResetPage" class="ui-input">
            <option value="ALL">{{ L('Tất cả trạng thái', 'All Statuses', 'すべて') }}</option>
            <option value="UNREAD">{{ L('Chưa đọc', 'Unread Only', '未読のみ') }}</option>
            <option value="READ">{{ L('Đã đọc', 'Read Only', '既読のみ') }}</option>
          </select>
        </div>

        <div v-if="scopeMode === 'SYSTEM_MANAGE'">
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Nhóm người nhận', 'Recipient Role', '宛先ロール') }}
          </label>
          <select v-model="filters.recipient_role" @change="applyFiltersResetPage" class="ui-input">
            <option value="ALL">{{ L('Tất cả đối tượng', 'All Roles', 'すべて') }}</option>
            <option value="ADMIN">{{ L('Quản lý / Điều phối', 'Admin / Dispatcher', '管理者・配車') }}</option>
            <option value="DRIVER">{{ L('Tài xế (Driver App)', 'Drivers', 'ドライバー') }}</option>
            <option value="PASSENGER">{{ L('Khách hàng (Customer App)', 'Customers', '乗客・顧客') }}</option>
          </select>
        </div>

        <div v-else>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Số dòng / trang', 'Rows / Page', '表示件数') }}
          </label>
          <select v-model.number="pageSize" @change="applyFiltersResetPage" class="ui-input">
            <option :value="20">20 / {{ L('trang', 'page', '件') }}</option>
            <option :value="40">40 / {{ L('trang', 'page', '件') }}</option>
            <option :value="80">80 / {{ L('trang', 'page', '件') }}</option>
          </select>
        </div>

        <div class="flex items-center gap-2">
          <button
            type="button"
            :disabled="loading"
            @click="applyFiltersResetPage"
            class="ui-btn-primary flex-1 inline-flex items-center justify-center gap-1.5"
          >
            <Loader2 v-if="loading" class="w-3.5 h-3.5 animate-spin" />
            <Filter v-else class="w-3.5 h-3.5" />
            <span>{{ L('Lọc', 'Filter', '絞り込む') }}</span>
          </button>
          <button
            type="button"
            :disabled="loading"
            @click="resetFilters"
            class="ui-btn-secondary inline-flex items-center justify-center gap-1"
            :title="L('Đặt lại bộ lọc', 'Reset Filters', 'リセット')"
          >
            <RotateCcw class="w-3.5 h-3.5" />
          </button>
        </div>
      </div>

      <!-- Optional Date Range Row -->
      <div class="flex flex-wrap items-end gap-3 pt-1 border-t border-slate-100">
        <div>
          <label class="block text-[10.5px] font-bold text-slate-500 mb-1">
            {{ L('Từ ngày', 'From Date', '開始日') }}
          </label>
          <input v-model="filters.from_date" @change="applyFiltersResetPage" type="date" class="ui-input text-xs py-1.5" />
        </div>
        <div>
          <label class="block text-[10.5px] font-bold text-slate-500 mb-1">
            {{ L('Đến ngày', 'To Date', '終了日') }}
          </label>
          <input v-model="filters.to_date" @change="applyFiltersResetPage" type="date" class="ui-input text-xs py-1.5" />
        </div>
        <div v-if="scopeMode === 'SYSTEM_MANAGE'">
          <label class="block text-[10.5px] font-bold text-slate-500 mb-1">
            {{ L('Số dòng / trang', 'Rows / Page', '表示件数') }}
          </label>
          <select v-model.number="pageSize" @change="applyFiltersResetPage" class="ui-input text-xs py-1.5">
            <option :value="20">20</option>
            <option :value="40">40</option>
            <option :value="80">80</option>
            <option :value="120">120</option>
          </select>
        </div>
        <div class="ml-auto text-xs text-slate-500 font-semibold py-1.5">
          {{ L('Tìm thấy', 'Matched', '該当件数') }}:
          <span class="font-black text-slate-900">{{ filteredTotal }}</span>
          {{ L('bản ghi lịch sử', 'historical records', '件の履歴') }}
        </div>
      </div>
    </div>

    <!-- Notification History Table -->
    <div class="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
      <div v-if="loading && items.length === 0" class="py-16 text-center text-slate-500 text-xs flex flex-col items-center gap-2">
        <Loader2 class="w-6 h-6 animate-spin text-blue-800" />
        <span>{{ L('Đang tải lịch sử thông báo...', 'Loading notification history...', '通知履歴を読み込み中...') }}</span>
      </div>

      <div v-else-if="items.length === 0" class="py-14 text-center text-slate-400 text-xs">
        {{ L('Không có thông báo nào phù hợp bộ lọc.', 'No notifications match your filters.', '条件に一致する通知はありません。') }}
      </div>

      <div v-else class="overflow-x-auto">
        <table class="w-full min-w-[760px] text-left border-collapse text-xs">
          <thead>
            <tr class="bg-slate-50 border-b border-slate-200 text-[11px] font-extrabold text-slate-600 uppercase tracking-wider">
              <th class="px-4 py-3">{{ L('Thời gian', 'Time', '日時') }}</th>
              <th class="px-3 py-3">{{ L('Loại & Mức độ', 'Type & Severity', '種別・重要度') }}</th>
              <th class="px-3 py-3">{{ L('Nội dung thông báo', 'Message Content', '通知内容') }}</th>
              <th class="px-3 py-3">
                {{ scopeMode === 'SYSTEM_MANAGE' ? L('Người gửi → Người nhận', 'Sender → Recipient', '送信者 → 宛先') : L('Người gửi', 'Sender', '送信者') }}
              </th>
              <th class="px-3 py-3">{{ L('Trạng thái', 'Status', '状態') }}</th>
              <th class="px-4 py-3 text-right">{{ L('Thao tác', 'Actions', '操作') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr
              v-for="n in items"
              :key="n.id"
              :class="[
                'transition hover:bg-slate-50/90',
                !n.is_read ? 'bg-blue-50/35' : ''
              ]"
            >
              <td class="px-4 py-3 whitespace-nowrap font-mono text-[11px] text-slate-500 align-top">
                {{ fmtDateTime(n.created_at) }}
              </td>
              <td class="px-3 py-3 whitespace-nowrap align-top">
                <div class="flex flex-col gap-1 items-start">
                  <span class="px-2 py-0.5 rounded-md bg-slate-100 text-slate-700 font-bold text-[10.5px] border border-slate-200">
                    {{ categoryLabel(n.category) }}
                  </span>
                  <span
                    :class="[
                      'px-1.5 py-0.2 rounded text-[9.5px] font-black',
                      severityBadgeClass(n.severity)
                    ]"
                  >
                    {{ n.severity }}
                  </span>
                </div>
              </td>
              <td class="px-3 py-3 max-w-md align-top">
                <div class="font-extrabold text-slate-900 leading-snug flex items-center gap-1.5">
                  <span v-if="!n.is_read" class="w-2 h-2 rounded-full bg-blue-800 shrink-0"></span>
                  <span>{{ notifTitle(n) }}</span>
                </div>
                <p class="text-[11.5px] text-slate-600 mt-0.5 leading-relaxed">{{ notifBody(n) }}</p>
              </td>
              <td class="px-3 py-3 align-top text-[11px]">
                <div class="text-slate-700 font-semibold">
                  {{ n.sender_name || n.sender_role || 'SYSTEM' }}
                </div>
                <div v-if="scopeMode === 'SYSTEM_MANAGE'" class="mt-0.5 text-slate-500">
                  → <span class="font-bold text-slate-800">{{ n.recipient_name || n.recipient_email || n.recipient_user_id }}</span>
                  <span
                    v-if="n.recipient_role"
                    class="ml-1 px-1.5 py-0.2 rounded bg-indigo-50 text-indigo-700 text-[9.5px] font-bold border border-indigo-200"
                  >
                    {{ n.recipient_role }}
                  </span>
                </div>
              </td>
              <td class="px-3 py-3 whitespace-nowrap align-top">
                <span
                  v-if="n.is_read"
                  class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-emerald-50 text-emerald-700 border border-emerald-200 text-[10.5px] font-bold"
                >
                  {{ L('Đã đọc', 'Read', '既読') }}
                </span>
                <span
                  v-else
                  class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-amber-50 text-amber-800 border border-amber-200 text-[10.5px] font-bold"
                >
                  {{ L('Chưa đọc', 'Unread', '未読') }}
                </span>
                <div v-if="n.read_at" class="text-[10px] font-mono text-slate-400 mt-0.5">
                  {{ fmtDateTime(n.read_at) }}
                </div>
              </td>
              <td class="px-4 py-3 whitespace-nowrap text-right align-top">
                <div class="inline-flex items-center gap-1.5">
                  <button
                    v-if="scopeMode === 'MY_INBOX' && !n.is_read"
                    type="button"
                    :disabled="busyRowId === n.id"
                    @click="handleMarkOneRead(n)"
                    class="px-2 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-bold text-[11px] border border-blue-200 transition"
                    :title="L('Đánh dấu đã đọc', 'Mark read', '既読にする')"
                  >
                    <CheckCheck class="w-3.5 h-3.5" />
                  </button>
                  <button
                    v-if="n.action_url"
                    type="button"
                    @click="navigateTo(n.action_url)"
                    class="px-2 py-1 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold text-[11px] border border-slate-200 transition inline-flex items-center gap-1"
                    :title="L('Mở trang liên quan', 'Open link', '関連画面へ')"
                  >
                    <ExternalLink class="w-3 h-3" />
                  </button>
                  <button
                    type="button"
                    :disabled="busyRowId === n.id"
                    @click="handleDeleteOne(n)"
                    class="px-2 py-1 rounded-lg bg-rose-50 hover:bg-rose-100 text-rose-700 font-bold text-[11px] border border-rose-200 transition"
                    :title="L('Xóa thông báo', 'Delete', '削除')"
                  >
                    <Trash2 class="w-3.5 h-3.5" />
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Pagination Footer -->
      <div
        v-if="filteredTotal > 0"
        class="px-4 py-3 bg-slate-50 border-t border-slate-200 flex flex-wrap items-center justify-between gap-3 text-xs"
      >
        <div class="text-slate-600 font-medium">
          {{ L('Hiển thị', 'Showing', '表示') }}
          <span class="font-bold text-slate-900">{{ pageOffset + 1 }}–{{ Math.min(pageOffset + items.length, filteredTotal) }}</span>
          / <span class="font-bold text-slate-900">{{ filteredTotal }}</span>
        </div>
        <div class="flex items-center gap-2">
          <button
            type="button"
            :disabled="pageOffset === 0 || loading"
            @click="goPage(pageOffset - pageSize)"
            class="ui-btn-secondary py-1 px-3 disabled:opacity-40"
          >
            ← {{ L('Trang trước', 'Prev', '前へ') }}
          </button>
          <span class="font-mono font-bold text-slate-700">
            {{ Math.floor(pageOffset / pageSize) + 1 }} / {{ Math.max(1, Math.ceil(filteredTotal / pageSize)) }}
          </span>
          <button
            type="button"
            :disabled="pageOffset + pageSize >= filteredTotal || loading"
            @click="goPage(pageOffset + pageSize)"
            class="ui-btn-secondary py-1 px-3 disabled:opacity-40"
          >
            {{ L('Trang sau', 'Next', '次へ') }} →
          </button>
        </div>
      </div>
    </div>

    <!-- Broadcast Notification Modal -->
    <UiModal
      v-model="showBroadcastModal"
      :title="L('Gửi Thông báo Hàng loạt / Chỉ định', 'Broadcast / Direct Notification', '一斉・個別通知を配信')"
      max-width="lg"
    >
      <div class="space-y-3 text-xs">
        <div>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Đối tượng nhận thông báo *', 'Recipients *', '配信対象 *') }}
          </label>
          <select v-model="broadcastForm.target_mode" class="ui-input">
            <option value="ALL_DRIVERS">{{ L('Tất cả Tài xế (Driver App)', 'All Drivers (Driver App)', '全ドライバー') }}</option>
            <option value="ALL_CUSTOMERS">{{ L('Tất cả Khách hàng (Customer App)', 'All Customers (Customer App)', '全乗客・顧客') }}</option>
            <option value="ALL_USERS">{{ L('Toàn bộ Hệ thống (Admin + Driver + Customer)', 'Everyone (All Users)', '全ユーザー') }}</option>
            <option value="MANAGERS">{{ L('Đội ngũ Quản lý & Điều phối', 'Managers & Dispatchers', '管理者・配車チーム') }}</option>
            <option value="USER">{{ L('Chỉ định 1 người cụ thể', 'Specific User', '特定ユーザー指定') }}</option>
          </select>
        </div>

        <div v-if="broadcastForm.target_mode === 'USER'">
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Chọn tài khoản nhận *', 'Select User *', '宛先ユーザー *') }}
          </label>
          <select v-model="broadcastForm.recipient_user_id" class="ui-input">
            <option value="">{{ L('-- Chọn người nhận --', '-- Select user --', '-- 選択してください --') }}</option>
            <option v-for="u in userDirectory" :key="u.id" :value="u.id">
              {{ u.full_name }} ({{ u.role }} • {{ u.email }})
            </option>
          </select>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div>
            <label class="block text-[11px] font-bold text-slate-600 mb-1">
              {{ L('Phân loại', 'Category', '通知種別') }}
            </label>
            <select v-model="broadcastForm.category" class="ui-input">
              <option value="CUSTOM">{{ categoryLabel('CUSTOM') }}</option>
              <option value="DISPATCH">{{ categoryLabel('DISPATCH') }}</option>
              <option value="ALERT">{{ categoryLabel('ALERT') }}</option>
              <option value="APPROVAL">{{ categoryLabel('APPROVAL') }}</option>
            </select>
          </div>
          <div>
            <label class="block text-[11px] font-bold text-slate-600 mb-1">
              {{ L('Mức độ', 'Severity', '重要度') }}
            </label>
            <select v-model="broadcastForm.severity" class="ui-input">
              <option value="INFO">INFO</option>
              <option value="SUCCESS">SUCCESS</option>
              <option value="WARNING">WARNING</option>
              <option value="CRITICAL">CRITICAL</option>
            </select>
          </div>
        </div>

        <div>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Tiêu đề (tùy chọn — tự dịch VI/EN/JA)', 'Title (optional — auto-translated)', '件名（任意・自動翻訳）') }}
          </label>
          <input
            v-model="broadcastForm.title"
            class="ui-input"
            :placeholder="L('VD: Thông báo lịch bảo dưỡng xe định kỳ', 'E.g. Scheduled fleet maintenance notice', '例：定期車両点検のお知らせ')"
          />
        </div>

        <div>
          <label class="block text-[11px] font-bold text-slate-600 mb-1">
            {{ L('Nội dung thông báo * (tự động dịch 3 ngôn ngữ)', 'Message * (auto-translated VI/EN/JA)', '本文 *（3言語自動翻訳）') }}
          </label>
          <textarea
            v-model="broadcastForm.message"
            rows="3"
            class="ui-input"
            :placeholder="L('Nhập nội dung chi tiết cần gửi...', 'Write your announcement...', '配信内容を入力してください...')"
          />
          <p v-if="broadcastErr" class="text-rose-600 font-bold text-[11px] mt-1">{{ broadcastErr }}</p>
        </div>

        <div class="flex justify-end gap-2 pt-2">
          <button type="button" :disabled="sendingBroadcast" @click="showBroadcastModal = false" class="ui-btn-secondary">
            {{ L('Hủy', 'Cancel', 'キャンセル') }}
          </button>
          <button
            type="button"
            :disabled="sendingBroadcast"
            @click="submitBroadcast"
            class="ui-btn-primary inline-flex items-center gap-1.5"
          >
            <Loader2 v-if="sendingBroadcast" class="w-3.5 h-3.5 animate-spin" />
            <Send v-else class="w-3.5 h-3.5" />
            <span>{{ sendingBroadcast ? '...' : L('Gửi ngay', 'Send Now', '今すぐ送信') }}</span>
          </button>
        </div>
      </div>
    </UiModal>
  </div>
</template>

<script setup lang="ts">
import {
  Bell,
  CheckCheck,
  Search,
  Filter,
  RotateCcw,
  Send,
  Trash2,
  ExternalLink,
  Loader2
} from 'lucide-vue-next'

const {
  user,
  locale,
  apiFetch,
  lastEvent,
  fetchNotifications,
  markNotificationRead,
  markAllNotificationsRead,
  isWebAdminRole
} = useAppState()
const toast = useToast()

const L = (vi: string, en: string, ja: string) =>
  locale.value === 'ja' ? ja : locale.value === 'en' ? en : vi

const isManager = computed(() => isWebAdminRole(user.value?.role))

const CATEGORY_ORDER = [
  'PROXIMITY',
  'DISPATCH',
  'CUSTOMER_REQUEST',
  'APPROVAL',
  'DRIVER_STATUS',
  'ALERT',
  'CHAT',
  'CUSTOM'
]

const categoryLabel = (cat: string) => {
  switch ((cat || '').toUpperCase()) {
    case 'PROXIMITY':
      return L('Xe gần đến', 'Arriving', '接近通知')
    case 'DISPATCH':
      return L('Điều phối', 'Dispatch', '配車指示')
    case 'CUSTOMER_REQUEST':
      return L('Yêu cầu khách', 'Customer Req', '顧客依頼')
    case 'APPROVAL':
      return L('Duyệt OT / CP', 'Approvals', '残業・経費承認')
    case 'DRIVER_STATUS':
      return L('Trạng thái TX', 'Driver Status', '運転手状況')
    case 'ALERT':
    case 'SAFETY_ALERT':
      return L('Cảnh báo', 'Alerts', '安全・渋滞警告')
    case 'CHAT':
      return L('Tin nhắn Chat', 'Chat', 'チャット')
    case 'CUSTOM':
      return L('Thông báo chung', 'Announcement', '一斉お知らせ')
    default:
      return cat
  }
}

const severityBadgeClass = (sev: string) => {
  switch ((sev || '').toUpperCase()) {
    case 'CRITICAL':
      return 'bg-rose-100 text-rose-800 border border-rose-200'
    case 'WARNING':
      return 'bg-amber-100 text-amber-800 border border-amber-200'
    case 'SUCCESS':
      return 'bg-emerald-100 text-emerald-800 border border-emerald-200'
    default:
      return 'bg-blue-100 text-blue-800 border border-blue-200'
  }
}

const scopeMode = ref<'MY_INBOX' | 'SYSTEM_MANAGE'>('MY_INBOX')
const loading = ref(false)
const markingAll = ref(false)
const busyRowId = ref<string | null>(null)
const items = ref<any[]>([])
const filteredTotal = ref(0)
const allTotal = ref(0)
const unreadCount = ref(0)
const categoryCounts = ref<Array<{ category: string; total: number; unread: number }>>([])
const severityCounts = ref<Array<{ severity: string; total: number; unread: number }>>([])
const pageSize = ref(20)
const pageOffset = ref(0)

const filters = reactive({
  search: '',
  category: 'ALL',
  severity: 'ALL',
  read_status: 'ALL',
  recipient_role: 'ALL',
  from_date: '',
  to_date: ''
})

const mergedCategoryCards = computed(() => {
  const byCat = new Map<string, { category: string; total: number; unread: number }>()
  for (const row of categoryCounts.value) {
    const key = row.category === 'SAFETY_ALERT' ? 'ALERT' : row.category
    const prev = byCat.get(key) || { category: key, total: 0, unread: 0 }
    prev.total += Number(row.total || 0)
    prev.unread += Number(row.unread || 0)
    byCat.set(key, prev)
  }
  const ordered: Array<{ category: string; total: number; unread: number }> = []
  for (const c of CATEGORY_ORDER) {
    ordered.push(byCat.get(c) || { category: c, total: 0, unread: 0 })
    byCat.delete(c)
  }
  for (const extra of byCat.values()) {
    ordered.push(extra)
  }
  return ordered
})

const severityCount = (sev: string) => {
  const found = severityCounts.value.find(s => s.severity === sev)
  return found ? found.total : 0
}

const notifTitle = (n: any) =>
  (locale.value === 'ja' ? n.title_ja : locale.value === 'en' ? n.title_en : n.title_vi) || n.title_vi

const notifBody = (n: any) =>
  (locale.value === 'ja' ? n.body_ja : locale.value === 'en' ? n.body_en : n.body_vi) || n.body_vi

const fmtDateTime = (iso?: string) => {
  if (!iso) return ''
  try {
    return new Date(iso).toLocaleString(locale.value === 'ja' ? 'ja-JP' : locale.value === 'en' ? 'en-US' : 'vi-VN', {
      year: '2-digit',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit'
    })
  } catch {
    return ''
  }
}

const loadList = async () => {
  loading.value = true
  try {
    const params = new URLSearchParams()
    params.set('limit', String(pageSize.value))
    params.set('offset', String(pageOffset.value))
    if (filters.read_status !== 'ALL') params.set('read_status', filters.read_status)
    if (filters.category !== 'ALL') {
      params.set('category', filters.category === 'ALERT' ? 'ALERT,SAFETY_ALERT' : filters.category)
    }
    if (filters.severity !== 'ALL') params.set('severity', filters.severity)
    if (filters.search.trim()) params.set('search', filters.search.trim())
    if (filters.from_date) params.set('from_date', filters.from_date)
    if (filters.to_date) params.set('to_date', filters.to_date)
    if (scopeMode.value === 'SYSTEM_MANAGE' && filters.recipient_role !== 'ALL') {
      params.set('recipient_role', filters.recipient_role)
    }

    const endpoint = scopeMode.value === 'SYSTEM_MANAGE' ? '/notifications/manage' : '/notifications'
    const res = await apiFetch<any>(`${endpoint}?${params.toString()}`)
    items.value = Array.isArray(res?.data) ? res.data : []
    filteredTotal.value = Number(res?.total ?? items.value.length)
    allTotal.value = Number(res?.all_total ?? filteredTotal.value)
    unreadCount.value = Number(res?.unread_count ?? 0)
    categoryCounts.value = Array.isArray(res?.category_counts) ? res.category_counts : []
    severityCounts.value = Array.isArray(res?.severity_counts) ? res.severity_counts : []
  } catch (e: any) {
    toast.error(L('Lỗi tải thông báo', 'Failed to load notifications', '読み込みエラー'), e.message)
  } finally {
    loading.value = false
  }
}

const applyFiltersResetPage = () => {
  pageOffset.value = 0
  loadList()
}

const selectCategoryCard = (cat: string) => {
  filters.category = cat
  applyFiltersResetPage()
}

const resetFilters = () => {
  filters.search = ''
  filters.category = 'ALL'
  filters.severity = 'ALL'
  filters.read_status = 'ALL'
  filters.recipient_role = 'ALL'
  filters.from_date = ''
  filters.to_date = ''
  pageOffset.value = 0
  loadList()
}

const switchScope = (mode: 'MY_INBOX' | 'SYSTEM_MANAGE') => {
  if (scopeMode.value === mode) return
  scopeMode.value = mode
  pageOffset.value = 0
  loadList()
}

const goPage = (nextOffset: number) => {
  pageOffset.value = Math.max(0, nextOffset)
  loadList()
}

const handleMarkOneRead = async (n: any) => {
  busyRowId.value = n.id
  try {
    await markNotificationRead(n.id)
    await loadList()
  } finally {
    busyRowId.value = null
  }
}

const handleMarkAllRead = async () => {
  markingAll.value = true
  try {
    await markAllNotificationsRead()
    await loadList()
  } finally {
    markingAll.value = false
  }
}

const handleDeleteOne = async (n: any) => {
  busyRowId.value = n.id
  try {
    await apiFetch(`/notifications/${n.id}`, { method: 'DELETE' })
    await Promise.all([loadList(), fetchNotifications()])
    toast.success(L('Đã xóa thông báo', 'Notification deleted', '通知を削除しました'))
  } catch (e: any) {
    toast.error(L('Không thể xóa', 'Delete failed', '削除エラー'), e.message)
  } finally {
    busyRowId.value = null
  }
}

// Broadcast modal
const showBroadcastModal = ref(false)
const sendingBroadcast = ref(false)
const broadcastErr = ref('')
const userDirectory = ref<any[]>([])
const broadcastForm = reactive({
  target_mode: 'ALL_DRIVERS',
  recipient_user_id: '',
  category: 'CUSTOM',
  severity: 'INFO',
  title: '',
  message: ''
})

const openBroadcastModal = async () => {
  broadcastErr.value = ''
  showBroadcastModal.value = true
  if (userDirectory.value.length === 0) {
    try {
      const res = await apiFetch<any>('/masters/users?scope=all&limit=150')
      userDirectory.value = Array.isArray(res?.data) ? res.data : []
    } catch {}
  }
}

const submitBroadcast = async () => {
  broadcastErr.value = ''
  if (!broadcastForm.message.trim()) {
    broadcastErr.value = L('Vui lòng nhập nội dung thông báo.', 'Please enter a message.', '本文を入力してください。')
    return
  }
  if (broadcastForm.target_mode === 'USER' && !broadcastForm.recipient_user_id) {
    broadcastErr.value = L('Vui lòng chọn người nhận.', 'Please select a recipient.', '宛先を選択してください。')
    return
  }
  sendingBroadcast.value = true
  try {
    await apiFetch('/notifications/send', {
      method: 'POST',
      body: JSON.stringify({
        target_mode: broadcastForm.target_mode,
        recipient_user_id: broadcastForm.target_mode === 'USER' ? broadcastForm.recipient_user_id : undefined,
        category: broadcastForm.category,
        severity: broadcastForm.severity,
        title: broadcastForm.title.trim() || undefined,
        message: broadcastForm.message.trim()
      })
    })
    broadcastForm.title = ''
    broadcastForm.message = ''
    showBroadcastModal.value = false
    toast.success(L('Đã gửi thông báo thành công!', 'Notification broadcast sent!', '通知を配信しました！'))
    await Promise.all([loadList(), fetchNotifications()])
  } catch (e: any) {
    broadcastErr.value = e.message || 'Error'
  } finally {
    sendingBroadcast.value = false
  }
}

watch(lastEvent, (evt) => {
  if (evt?.event === 'NOTIFICATION_CREATED') {
    loadList()
  }
})

onMounted(() => {
  loadList()
})
</script>
