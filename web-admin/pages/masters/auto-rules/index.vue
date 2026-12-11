<template>
  <div class="space-y-4">
    <MasterModuleBar resource="auto-rules" mode="list" />

    <!-- Hero Banner & Manual 24h Sweep Action -->
    <div class="rounded-2xl bg-gradient-to-r from-slate-900 via-blue-950 to-indigo-950 text-white p-4 sm:p-5 shadow-md border border-blue-900/50">
      <div class="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div class="space-y-1.5">
          <div class="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full bg-white/10 border border-white/20 text-[11px] font-bold text-blue-100">
            <Clock class="w-3.5 h-3.5" />
            <span>{{ tr('Tự động 24h • Chuẩn SPEC-BUS (BR-SALES-01 / BR-KM-01 / BR-FLEET-01)', '24h Daily Reconciliation • SPEC-BUS Rules', '24時間日次自動整理 • SPEC-BUS準拠') }}</span>
          </div>
          <h1 class="text-base sm:text-lg font-extrabold tracking-tight">
            {{ tr('Quản lý & Cấu hình Đối soát Tự động Hàng ngày (24h)', 'Daily 24h Auto-Reconciliation & Overdue Status Engine', '日次自動ステータス整理・期限切れ処理設定') }}
          </h1>
          <p class="text-xs text-blue-100/85 max-w-3xl leading-relaxed">
            {{
              tr(
                'Tự động kiểm tra các chuyến xe trong ngày bị treo trạng thái qua ngày mới (Đang hành trình, Đã lên lịch, Đơn nháp/Keep), ca trực quên bấm tan ca, khoản chờ phê duyệt quá hạn, mở khóa xe hết bảo dưỡng và cảnh báo nổ máy xe đỗ lâu ngày.',
                'Automatically transitions stale past-day trips (In Progress, Scheduled, Draft/Hold), unclosed driver shifts, overdue pending approvals, expired maintenance locks, and idle vehicle warmup alerts.',
                '前日以前に完了されなかった運行（運行中・配車確定・仮押さえ）、未退勤シフト、承認期限切れ申請、整備期間終了車両の自動解除、長期駐車車両の暖機警告を自動実行します。'
              )
            }}
          </p>
        </div>

        <div class="flex flex-wrap items-center gap-2.5 shrink-0">
          <div class="px-3 py-2 rounded-xl bg-white/10 border border-white/15 text-[11px]">
            <div class="text-blue-200/80">{{ tr('Lần chạy gần nhất', 'Last Executed', '最終実行日時') }}</div>
            <div class="font-bold text-white mt-0.5">
              {{ settings.last_run_at ? fmtDateTime(settings.last_run_at) : tr('Chưa chạy', 'Never', '未実行') }}
            </div>
          </div>

          <button
            type="button"
            :disabled="runningNow || loading"
            @click="runNow"
            class="min-w-[168px] h-10 px-4 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-60 text-white text-xs font-extrabold shadow-sm inline-flex items-center justify-center gap-2 transition"
          >
            <Loader2 v-if="runningNow" class="w-4 h-4 animate-spin" />
            <Play v-else class="w-4 h-4" />
            <span>{{ runningNow ? tr('Đang đối soát...', 'Reconciling...', '実行中...') : tr('Chạy đối soát ngay', 'Run Sweep Now', '今すぐ自動整理を実行') }}</span>
          </button>
        </div>
      </div>

      <!-- Live Overdue Preview KPI Strip -->
      <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-2.5 mt-4 pt-4 border-t border-white/15 text-xs">
        <div class="p-2.5 rounded-xl bg-white/10 border border-white/10">
          <div class="text-[10.5px] text-blue-200">{{ tr('Treo Đang chạy quá hạn', 'Stale In-Progress', '前日以前の運行中残') }}</div>
          <div class="text-base font-extrabold mt-0.5" :class="preview.stale_in_progress_trips > 0 ? 'text-amber-300' : 'text-emerald-300'">
            {{ preview.stale_in_progress_trips }}
          </div>
        </div>
        <div class="p-2.5 rounded-xl bg-white/10 border border-white/10">
          <div class="text-[10.5px] text-blue-200">{{ tr('Chuyến chưa chạy quá ngày', 'Stale Scheduled', '期限切れ未出発便') }}</div>
          <div class="text-base font-extrabold mt-0.5" :class="preview.stale_scheduled_trips > 0 ? 'text-amber-300' : 'text-emerald-300'">
            {{ preview.stale_scheduled_trips }}
          </div>
        </div>
        <div class="p-2.5 rounded-xl bg-white/10 border border-white/10">
          <div class="text-[10.5px] text-blue-200">{{ tr('Đơn nháp / Keep quá ngày', 'Stale Draft/Hold', '期限切れ仮押さえ') }}</div>
          <div class="text-base font-extrabold mt-0.5" :class="preview.stale_draft_trips > 0 ? 'text-rose-300' : 'text-emerald-300'">
            {{ preview.stale_draft_trips }}
          </div>
        </div>
        <div class="p-2.5 rounded-xl bg-white/10 border border-white/10">
          <div class="text-[10.5px] text-blue-200">{{ tr('Ca cũ quên bấm Tan ca', 'Open Past Shifts', '前日未退勤シフト') }}</div>
          <div class="text-base font-extrabold mt-0.5" :class="preview.open_past_shifts > 0 ? 'text-amber-300' : 'text-emerald-300'">
            {{ preview.open_past_shifts }}
          </div>
        </div>
        <div class="p-2.5 rounded-xl bg-white/10 border border-white/10">
          <div class="text-[10.5px] text-blue-200">{{ tr('Chấm công/OT quá hạn duyệt', 'Overdue OT Approvals', '期限切れ勤怠承認') }}</div>
          <div class="text-base font-extrabold mt-0.5" :class="preview.stale_pending_attendance > 0 ? 'text-amber-300' : 'text-emerald-300'">
            {{ preview.stale_pending_attendance }}
          </div>
        </div>
        <div class="p-2.5 rounded-xl bg-white/10 border border-white/10">
          <div class="text-[10.5px] text-blue-200">{{ tr('Chi phí quá hạn duyệt', 'Overdue Expenses', '期限切れ経費承認') }}</div>
          <div class="text-base font-extrabold mt-0.5" :class="preview.stale_pending_expenses > 0 ? 'text-amber-300' : 'text-emerald-300'">
            {{ preview.stale_pending_expenses }}
          </div>
        </div>
      </div>
    </div>

    <div class="grid grid-cols-1 xl:grid-cols-12 gap-4">
      <!-- Left: Configurable 24h Rules Form -->
      <form
        @submit.prevent="saveSettings"
        class="xl:col-span-5 bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-4 sm:p-5 space-y-4 text-xs"
      >
        <div class="flex items-center justify-between gap-2 pb-3 border-b border-slate-100">
          <div>
            <h2 class="text-sm font-bold text-slate-900">
              {{ tr('Cấu hình Quy tắc Tự động 24h', '24h Automated Rule Settings', '24時間自動ルール設定') }}
            </h2>
            <p class="text-[11px] text-slate-500 mt-0.5">
              {{ tr('Chạy nền định kỳ trên Server + tự quét bù khi khởi động', 'Runs periodically on Server + catches up on startup', 'サーバー定期実行＋起動時自動キャッチアップ') }}
            </p>
          </div>
          <label class="inline-flex items-center gap-2 cursor-pointer select-none">
            <input type="checkbox" v-model="form.is_enabled" class="w-4 h-4 rounded accent-blue-800" />
            <span class="font-bold text-slate-800">{{ form.is_enabled ? tr('Đang bật', 'Enabled', '有効') : tr('Tạm tắt', 'Paused', '停止中') }}</span>
          </label>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div>
            <label class="ui-filter-label">{{ tr('Chu kỳ quét nền (phút)', 'Check Interval (mins)', 'チェック間隔（分）') }}</label>
            <input type="number" min="5" max="1440" v-model.number="form.run_interval_minutes" class="ui-input h-9 text-xs" />
          </div>
          <div>
            <label class="ui-filter-label">{{ tr('Giờ chốt sổ ngày mới (VN UTC+7)', 'Daily Cutoff Hour (ICT)', '日次締切時刻（ベトナム時間）') }}</label>
            <input type="number" min="0" max="23" v-model.number="form.daily_cutoff_hour_ict" class="ui-input h-9 text-xs" />
          </div>
        </div>

        <div class="p-3 rounded-xl bg-slate-50 border border-slate-200/80 space-y-3">
          <div class="font-bold text-slate-800 flex items-center gap-1.5">
            <span>🚘</span>
            <span>{{ tr('1. Xử lý chuyến xe quá hạn ngày chạy', '1. Overdue Past-Day Dispatch Trips', '1. 運行予定時間を過ぎた未完了便の処理') }}</span>
          </div>

          <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label class="ui-filter-label">{{ tr('Ân hạn chuyến chưa chạy (giờ)', 'Unstarted Grace (hours)', '未出発猶予（時間）') }}</label>
              <input type="number" min="1" max="72" v-model.number="form.scheduled_grace_hours" class="ui-input h-9 text-xs bg-white" />
              <p class="text-[10.5px] text-slate-500 mt-1">
                {{ tr('Đơn nháp/Keep → Đã hủy • Đơn chính thức → Không thực hiện', 'Draft/Hold → Cancelled • Official → Not Executed', '仮押さえ→取消 • 確定便→未実施') }}
              </p>
            </div>
            <div>
              <label class="ui-filter-label">{{ tr('Ân hạn chuyến treo Đang chạy (giờ)', 'In-Progress Grace (hours)', '運行中まま猶予（時間）') }}</label>
              <input type="number" min="1" max="72" v-model.number="form.in_progress_grace_hours" class="ui-input h-9 text-xs bg-white" />
            </div>
          </div>

          <div>
            <label class="ui-filter-label">{{ tr('Trạng thái chuyển cho chuyến treo Đang hành trình quá ngày', 'Target Status for Stuck In-Progress Trips', '日を跨いだ「運行中」便の移行先ステータス') }}</label>
            <select v-model="form.stale_in_progress_action" class="ui-input h-9 text-xs bg-white font-semibold">
              <option value="NOT_EXECUTED">{{ tr('Chuyển sang: Không thực hiện (NOT_EXECUTED)', 'Mark as: Not Executed (NOT_EXECUTED)', '「未実施 (NOT_EXECUTED)」へ変更') }}</option>
              <option value="SMART_AUTO">{{ tr('Thông minh (SPEC BR-KM-01): Có Km GPS > 0.5km → Hoàn thành, 0km → Không thực hiện', 'Smart (BR-KM-01): GPS > 0.5km → Completed, else Not Executed', 'スマート判定: GPS 0.5km超→完了 / 0km→未実施') }}</option>
              <option value="CANCELLED">{{ tr('Chuyển sang: Đã hủy (CANCELLED)', 'Mark as: Cancelled (CANCELLED)', '「キャンセル済 (CANCELLED)」へ変更') }}</option>
              <option value="COMPLETED">{{ tr('Chuyển sang: Tự hoàn thành cuối ngày (COMPLETED)', 'Mark as: Auto-Completed (COMPLETED)', '「運行完了 (COMPLETED)」へ変更') }}</option>
            </select>
          </div>
        </div>

        <div class="p-3 rounded-xl bg-slate-50 border border-slate-200/80 space-y-3">
          <div class="font-bold text-slate-800 flex items-center gap-1.5">
            <span>🧾</span>
            <span>{{ tr('2. Ca trực quên Tan ca & Phê duyệt quá hạn', '2. Unclosed Shifts & Overdue Approvals', '2. 未退勤シフト・承認期限切れ処理') }}</span>
          </div>

          <label class="flex items-center gap-2 cursor-pointer">
            <input type="checkbox" v-model="form.auto_close_open_shifts" class="w-4 h-4 rounded accent-blue-800" />
            <span class="text-slate-700 font-medium">{{ tr('Tự động đóng ca chấm công ngày cũ khi tài xế quên bấm Tan ca', 'Auto check-out past-day shifts when driver forgot to clock out', '前日以前の未退勤シフトを自動クローズ') }}</span>
          </label>

          <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label class="ui-filter-label">{{ tr('Số ngày tối đa chờ phê duyệt', 'Approval Expire Days', '承認待ち有効日数') }}</label>
              <input type="number" min="1" max="30" v-model.number="form.pending_approval_expire_days" class="ui-input h-9 text-xs bg-white" />
            </div>
            <div>
              <label class="ui-filter-label">{{ tr('Xử lý khoản chờ duyệt quá hạn', 'Overdue Approval Action', '期限切れ承認の処理') }}</label>
              <select v-model="form.pending_approval_action" class="ui-input h-9 text-xs bg-white font-semibold">
                <option value="CANCELLED">{{ tr('Chuyển sang: Đã hủy (Quá hạn)', 'Auto-Cancel (Expired)', '自動取消（期限切れ）') }}</option>
                <option value="REJECTED">{{ tr('Chuyển sang: Từ chối tự động', 'Auto-Reject', '自動却下') }}</option>
                <option value="REMIND_ONLY">{{ tr('Chỉ nhắc Chuông thông báo', 'Remind Notification Only', '通知リマインドのみ') }}</option>
              </select>
            </div>
          </div>
        </div>

        <div class="p-3 rounded-xl bg-slate-50 border border-slate-200/80 space-y-3">
          <div class="font-bold text-slate-800 flex items-center gap-1.5">
            <span>🔧</span>
            <span>{{ tr('3. Tự động Đội xe (SPEC BR-FLEET-01 & Q-04)', '3. Fleet Automation (SPEC BR-FLEET-01 & Q-04)', '3. 車両メンテナンス自動解除＆暖機警告') }}</span>
          </div>

          <label class="flex items-center gap-2 cursor-pointer">
            <input type="checkbox" v-model="form.auto_release_expired_blocks" class="w-4 h-4 rounded accent-blue-800" />
            <span class="text-slate-700 font-medium">{{ tr('Tự động mở khóa xe Sẵn sàng khi hết kỳ Bảo dưỡng / Đăng kiểm', 'Auto-release vehicles to Available after Maintenance/Registry ends', '整備・車検期間終了後に車両を自動で稼働可能へ戻す') }}</span>
          </label>

          <div>
            <label class="ui-filter-label">{{ tr('Số ngày xe đỗ bãi không chạy cần cảnh báo Nổ máy (Q-04)', 'Idle Days Before Engine Warmup Alert (Q-04)', '暖機運転アラートを出す連続非稼働日数') }}</label>
            <input type="number" min="2" max="30" v-model.number="form.idle_warmup_alert_days" class="ui-input h-9 text-xs bg-white" />
          </div>
        </div>

        <div class="pt-1 flex items-center justify-end gap-2">
          <button
            type="button"
            :disabled="loading || saving"
            @click="loadOverview"
            class="ui-btn-secondary"
          >
            <RefreshCw class="w-3.5 h-3.5" />
            <span>{{ tr('Tải lại', 'Reload', '再読込') }}</span>
          </button>
          <button
            type="submit"
            :disabled="saving"
            class="ui-btn-primary"
          >
            <Loader2 v-if="saving" class="w-3.5 h-3.5 animate-spin" />
            <Save v-else class="w-3.5 h-3.5" />
            <span>{{ saving ? tr('Đang lưu...', 'Saving...', '保存中...') : tr('Lưu cấu hình 24h', 'Save 24h Rules', '設定を保存') }}</span>
          </button>
        </div>
      </form>

      <!-- Right: Recent 24h Execution History & Affected Records -->
      <div class="xl:col-span-7 bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-4 sm:p-5 space-y-4 text-xs">
        <div class="flex flex-wrap items-center justify-between gap-2 pb-3 border-b border-slate-100">
          <div>
            <h2 class="text-sm font-bold text-slate-900">
              {{ tr('Nhật ký Chạy Đối soát Tự động (Audit Log)', '24h Auto-Reconciliation Audit Log', '日次自動整理の実行履歴ログ') }}
            </h2>
            <p class="text-[11px] text-slate-500 mt-0.5">
              {{ tr('Ghi nhận đầy đủ các chuyến xe, ca trực và phê duyệt đã được hệ thống chuyển trạng thái', 'Detailed history of trips, shifts, and approvals transitioned automatically', '自動変更された運行便・シフト・承認申請の監査履歴') }}
            </p>
          </div>
          <span class="px-2.5 py-1 rounded-full bg-slate-100 text-slate-700 font-bold text-[11px]">
            {{ runs.length }} {{ tr('lần ghi nhận', 'runs logged', '件の履歴') }}
          </span>
        </div>

        <div v-if="loading" class="p-10 text-center text-slate-400">
          {{ tr('Đang tải dữ liệu đối soát...', 'Loading reconciliation history...', '読み込み中...') }}
        </div>
        <div v-else-if="runs.length === 0" class="p-10 text-center text-slate-400">
          {{ tr('Chưa có lịch sử chạy đối soát nào. Bấm "Chạy đối soát ngay" ở góc phải trên để quét toàn hệ thống.', 'No reconciliation runs recorded yet. Click "Run Sweep Now" above to scan.', 'まだ実行履歴がありません。右上の実行ボタンからスキャンできます。') }}
        </div>

        <div v-else class="space-y-3 max-h-[72vh] overflow-y-auto pr-1">
          <div
            v-for="r in runs"
            :key="r.id"
            class="p-3.5 rounded-xl border border-slate-200/90 hover:border-slate-300 transition space-y-2.5"
          >
            <div class="flex flex-wrap items-center justify-between gap-2">
              <div class="flex flex-wrap items-center gap-2">
                <span
                  :class="[
                    'px-2 py-0.5 rounded-md text-[10.5px] font-extrabold border',
                    r.trigger_source === 'MANUAL_ADMIN'
                      ? 'bg-blue-50 text-blue-800 border-blue-200'
                      : r.trigger_source === 'STARTUP_CATCHUP'
                      ? 'bg-indigo-50 text-indigo-800 border-indigo-200'
                      : 'bg-emerald-50 text-emerald-800 border-emerald-200'
                  ]"
                >
                  {{
                    r.trigger_source === 'MANUAL_ADMIN'
                      ? tr('Admin chạy tay', 'Manual Admin', '手動実行')
                      : r.trigger_source === 'STARTUP_CATCHUP'
                      ? tr('Quét bù khởi động', 'Startup Catch-up', '起動時自動整理')
                      : tr('Lịch tự động 24h', '24h Scheduled', '24h定期実行')
                  }}
                </span>
                <span class="font-bold text-slate-800">{{ fmtDateTime(r.created_at) }}</span>
                <span v-if="r.triggered_by_name" class="text-[11px] text-slate-500">• {{ r.triggered_by_name }}</span>
              </div>

              <button
                v-if="Array.isArray(r.details_json) && r.details_json.length > 0"
                type="button"
                @click="toggleExpand(r.id)"
                class="text-[11px] font-bold text-blue-800 hover:underline"
              >
                {{ expandedRunIds[r.id] ? tr('Thu gọn chi tiết ▲', 'Hide details ▲', '詳細を閉じる ▲') : tr(`Xem ${r.details_json.length} bản ghi ▼`, `View ${r.details_json.length} records ▼`, `${r.details_json.length}件の詳細を見る ▼`) }}
              </button>
            </div>

            <!-- Counters Row -->
            <div class="flex flex-wrap gap-1.5 text-[11px]">
              <span class="px-2 py-0.5 rounded-lg bg-slate-100 text-slate-800 font-semibold">
                {{ tr('Không thực hiện', 'Not Executed', '未実施') }}: <b>{{ r.trips_marked_not_executed }}</b>
              </span>
              <span class="px-2 py-0.5 rounded-lg bg-rose-50 text-rose-800 font-semibold">
                {{ tr('Tự động hủy', 'Auto-Cancelled', '自動取消') }}: <b>{{ r.trips_auto_cancelled }}</b>
              </span>
              <span v-if="r.trips_auto_completed > 0" class="px-2 py-0.5 rounded-lg bg-emerald-50 text-emerald-800 font-semibold">
                {{ tr('Tự hoàn thành', 'Auto-Completed', '自動完了') }}: <b>{{ r.trips_auto_completed }}</b>
              </span>
              <span class="px-2 py-0.5 rounded-lg bg-amber-50 text-amber-800 font-semibold">
                {{ tr('Đóng ca cũ', 'Closed Shifts', '未退勤処理') }}: <b>{{ r.shifts_auto_closed }}</b>
              </span>
              <span class="px-2 py-0.5 rounded-lg bg-orange-50 text-orange-800 font-semibold">
                {{ tr('Hủy duyệt quá hạn', 'Expired Approvals', '承認期限切れ') }}: <b>{{ r.approvals_expired_cancelled }}</b>
              </span>
              <span v-if="r.vehicles_released_from_maintenance > 0" class="px-2 py-0.5 rounded-lg bg-teal-50 text-teal-800 font-semibold">
                {{ tr('Mở khóa bảo dưỡng', 'Maint. Released', '整備解除') }}: <b>{{ r.vehicles_released_from_maintenance }}</b>
              </span>
              <span v-if="r.idle_warmup_alerts_created > 0" class="px-2 py-0.5 rounded-lg bg-indigo-50 text-indigo-800 font-semibold">
                {{ tr('Nhắc nổ máy', 'Warmup Alerts', '暖機警告') }}: <b>{{ r.idle_warmup_alerts_created }}</b>
              </span>
            </div>

            <!-- Expandable Details List -->
            <div
              v-if="expandedRunIds[r.id] && Array.isArray(r.details_json) && r.details_json.length > 0"
              class="mt-2 p-2.5 rounded-xl bg-slate-50 border border-slate-200/80 divide-y divide-slate-200/60 max-h-60 overflow-y-auto"
            >
              <div
                v-for="(d, idx) in r.details_json"
                :key="idx"
                class="py-1.5 first:pt-0 last:pb-0 flex flex-wrap items-center justify-between gap-2 text-[11px]"
              >
                <div class="min-w-0 flex-1">
                  <span class="font-mono font-bold text-blue-900 mr-1.5">[{{ d.code }}]</span>
                  <span class="text-slate-700">{{ d.title }}</span>
                  <span v-if="d.date" class="text-slate-400 ml-1.5">({{ d.date }})</span>
                </div>
                <span
                  :class="[
                    'px-2 py-0.5 rounded font-bold text-[10px] shrink-0',
                    d.new_status === 'NOT_EXECUTED'
                      ? 'bg-slate-200 text-slate-800'
                      : d.new_status === 'CANCELLED'
                      ? 'bg-rose-100 text-rose-800'
                      : d.new_status === 'COMPLETED'
                      ? 'bg-emerald-100 text-emerald-800'
                      : 'bg-amber-100 text-amber-800'
                  ]"
                >
                  → {{ te(d.new_status) }}
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { Clock, Play, Save, RefreshCw, Loader2 } from 'lucide-vue-next'

const { locale, te, apiFetch } = useAppState()
const toast = useToast()

const tr = (vi: string, en: string, ja: string) =>
  locale.value === 'ja' ? ja : locale.value === 'en' ? en : vi

const loading = ref(false)
const saving = ref(false)
const runningNow = ref(false)
const expandedRunIds = reactive<Record<string, boolean>>({})

const settings = ref<any>({})
const preview = ref<any>({
  stale_draft_trips: 0,
  stale_scheduled_trips: 0,
  stale_in_progress_trips: 0,
  open_past_shifts: 0,
  stale_pending_attendance: 0,
  stale_pending_expenses: 0,
  total_overdue_items: 0
})
const runs = ref<any[]>([])

const form = reactive({
  is_enabled: true,
  run_interval_minutes: 60,
  daily_cutoff_hour_ict: 0,
  scheduled_grace_hours: 4,
  in_progress_grace_hours: 6,
  stale_in_progress_action: 'NOT_EXECUTED',
  auto_close_open_shifts: true,
  pending_approval_expire_days: 2,
  pending_approval_action: 'CANCELLED',
  auto_release_expired_blocks: true,
  idle_warmup_alert_days: 5
})

const applySettingsToForm = (s: any) => {
  if (!s) return
  settings.value = s
  form.is_enabled = Boolean(s.is_enabled)
  form.run_interval_minutes = Number(s.run_interval_minutes ?? 60)
  form.daily_cutoff_hour_ict = Number(s.daily_cutoff_hour_ict ?? 0)
  form.scheduled_grace_hours = Number(s.scheduled_grace_hours ?? 4)
  form.in_progress_grace_hours = Number(s.in_progress_grace_hours ?? 6)
  form.stale_in_progress_action = s.stale_in_progress_action || 'NOT_EXECUTED'
  form.auto_close_open_shifts = Boolean(s.auto_close_open_shifts)
  form.pending_approval_expire_days = Number(s.pending_approval_expire_days ?? 2)
  form.pending_approval_action = s.pending_approval_action || 'CANCELLED'
  form.auto_release_expired_blocks = Boolean(s.auto_release_expired_blocks)
  form.idle_warmup_alert_days = Number(s.idle_warmup_alert_days ?? 5)
}

const fmtDateTime = (iso?: string | null) => {
  if (!iso) return '—'
  return new Date(iso).toLocaleString(locale.value === 'ja' ? 'ja-JP' : locale.value === 'en' ? 'en-US' : 'vi-VN')
}

const toggleExpand = (id: string) => {
  expandedRunIds[id] = !expandedRunIds[id]
}

const loadOverview = async () => {
  loading.value = true
  try {
    const res = await apiFetch('/masters/housekeeping')
    applySettingsToForm(res.data?.settings)
    if (res.data?.overdue_preview) preview.value = res.data.overdue_preview
    runs.value = res.data?.recent_runs || []
    if (runs.value.length > 0 && Array.isArray(runs.value[0].details_json) && runs.value[0].details_json.length > 0) {
      expandedRunIds[runs.value[0].id] = true
    }
  } catch (e: any) {
    toast.error(tr('Lỗi tải cấu hình 24h', 'Failed to load 24h rules', '設定の取得に失敗しました'), e.message)
  } finally {
    loading.value = false
  }
}

const saveSettings = async () => {
  if (saving.value) return
  saving.value = true
  try {
    const res = await apiFetch('/masters/housekeeping', {
      method: 'PUT',
      body: JSON.stringify({ ...form })
    })
    applySettingsToForm(res.data?.settings)
    if (res.data?.overdue_preview) preview.value = res.data.overdue_preview
    toast.success(
      tr('Đã lưu cấu hình đối soát 24h', 'Saved 24h Auto-Reconciliation rules', '24時間自動整理設定を保存しました')
    )
  } catch (e: any) {
    toast.error(tr('Lưu cấu hình thất bại', 'Save failed', '保存失敗'), e.message)
  } finally {
    saving.value = false
  }
}

const runNow = async () => {
  if (runningNow.value) return
  runningNow.value = true
  try {
    const res = await apiFetch('/masters/housekeeping/run', { method: 'POST', body: '{}' })
    const total = res.data?.summary?.total_changes ?? 0
    toast.success(
      tr('Đã hoàn tất đối soát tự động 24h', '24h Reconciliation Completed', '日次自動整理が完了しました'),
      tr(`Đã chuyển trạng thái ${total} bản ghi quá hạn.`, `Processed ${total} overdue records.`, `${total} 件の期限切れレコードを更新しました。`)
    )
    await loadOverview()
  } catch (e: any) {
    toast.error(tr('Chạy đối soát thất bại', 'Reconciliation failed', '実行失敗'), e.message)
  } finally {
    runningNow.value = false
  }
}

onMounted(() => {
  loadOverview()
})
</script>
