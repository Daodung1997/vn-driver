import 'package:flutter/material.dart';

class AppI18n extends ChangeNotifier {
  String _lang = 'vi'; // 'vi' | 'en' | 'ja'

  String get lang => _lang;

  void setLang(String code) {
    if (['vi', 'en', 'ja'].contains(code) && _lang != code) {
      _lang = code;
      notifyListeners();
    }
  }

  static const Map<String, Map<String, String>> _dict = {
    'vi': {
      'emailOrPhone': 'Email hoặc Số điện thoại',
      'password': 'Mật khẩu',
      'signIn': 'Đăng nhập Hệ thống',
      'biometricSignIn': 'Mở khóa bằng Vân tay / FaceID',
      'enableBiometric': 'Kích hoạt Vân tay / FaceID cho lần đăng nhập sau',
      'forgotPassword': 'Quên mật khẩu?',
      'resetPassword': 'Đặt lại mật khẩu',
      'sendOtp': 'Gửi mã OTP khôi phục',
      'schedule': 'Lịch trình',
      'liveMap': 'Bản đồ & Km',
      'attendance': 'Chấm công',
      'alerts': 'Cảnh báo',
      'chat': 'Tin nhắn',
      'todayKm': 'Km đi hôm nay',
      'parkedWatch': 'Chế độ Đỗ chờ (Chống tự ý di chuyển)',
      'sharedPoolSlots': 'Khung giờ Xe dùng chung (8-9h, 9-10h...)',
      'bookSlot': 'Đặt lịch xe',
      'checkIn': 'Bắt đầu ca (GPS + Odo + Selfie)',
      'checkOut': 'Kết thúc ca (Chốt Odo cuối)',
      'approve': 'Duyệt ngay',
      'reject': 'Từ chối',
      'logout': 'Đăng xuất',
    },
    'en': {
      'emailOrPhone': 'Email or Phone Number',
      'password': 'Password',
      'signIn': 'Sign In',
      'biometricSignIn': 'Unlock with Fingerprint / FaceID',
      'enableBiometric': 'Enable Fingerprint / FaceID Login',
      'forgotPassword': 'Forgot password?',
      'resetPassword': 'Reset Password',
      'sendOtp': 'Send 6-Digit Reset OTP',
      'schedule': 'Schedule',
      'liveMap': 'Map & Km',
      'attendance': 'Shift & OT',
      'alerts': 'Alerts',
      'chat': 'Chat',
      'todayKm': 'Driven Km Today',
      'parkedWatch': 'Parked Watch Guard',
      'sharedPoolSlots': 'Shared Car Time-Slots (8-9h, 9-10h...)',
      'bookSlot': 'Book Vehicle',
      'checkIn': 'Clock In (GPS + Start Odo + Selfie)',
      'checkOut': 'Clock Out (End Odometer)',
      'approve': 'Approve',
      'reject': 'Reject',
      'logout': 'Sign Out',
    },
    'ja': {
      'emailOrPhone': 'メール または 電話番号',
      'password': 'パスワード',
      'signIn': 'ログイン',
      'biometricSignIn': '指紋・FaceID 生体認証ログイン',
      'enableBiometric': '指紋・FaceIDログインを有効化',
      'forgotPassword': 'パスワードをお忘れの方',
      'resetPassword': 'パスワード再設定',
      'sendOtp': '6桁の認証コードを送信',
      'schedule': '配車予定',
      'liveMap': '車両地図・距離',
      'attendance': '出退勤・残業',
      'alerts': 'アラート',
      'chat': '自動翻訳チャット',
      'todayKm': '本日の走行距離',
      'parkedWatch': '駐車監視モード（無断移動検知）',
      'sharedPoolSlots': '共用車の時間枠予約（8-9時・9-10時…）',
      'bookSlot': '配車予約',
      'checkIn': '出勤打刻（GPS・開始メーター・写真）',
      'checkOut': '退勤打刻（終了メーター入力）',
      'approve': 'ワンタップ承認',
      'reject': '却下',
      'logout': 'ログアウト',
    },
  };

  String t(String key) => _dict[_lang]?[key] ?? _dict['vi']?[key] ?? key;

  String tr(String vi, String en, String ja) {
    switch (_lang) {
      case 'en':
        return en;
      case 'ja':
        return ja;
      default:
        return vi;
    }
  }

  String te(String? code) {
    if (code == null || code.isEmpty) return '';
    return switch ((code, _lang)) {
      ('FIXED', 'en') => 'Fixed',
      ('FIXED', 'ja') => '専属車',
      ('FIXED', _) => 'Xe cố định',
      ('POOL', 'en') => 'Shared Pool',
      ('POOL', 'ja') => '共用車',
      ('POOL', _) => 'Xe dùng chung',
      ('BACKUP', 'en') => 'Backup (BU)',
      ('BACKUP', 'ja') => '予備車 (BU)',
      ('BACKUP', _) => 'Xe dự phòng (BU)',
      ('SCHEDULED', 'en') => 'Scheduled',
      ('SCHEDULED', 'ja') => '配車確定',
      ('SCHEDULED', _) => 'Đã lên lịch',
      ('DEPARTED', 'en') => 'En Route',
      ('DEPARTED', 'ja') => '迎車中',
      ('DEPARTED', _) => 'Đang đi đón',
      ('ARRIVED_PICKUP', 'en') => 'At Pickup',
      ('ARRIVED_PICKUP', 'ja') => '乗車地着',
      ('ARRIVED_PICKUP', _) => 'Đã tới điểm đón',
      ('IN_PROGRESS', 'en') => 'In Progress',
      ('IN_PROGRESS', 'ja') => '実車運行中',
      ('IN_PROGRESS', _) => 'Đang hành trình',
      ('COMPLETED', 'en') => 'Completed',
      ('COMPLETED', 'ja') => '運行完了',
      ('COMPLETED', _) => 'Hoàn thành',
      ('CANCELLED', 'en') => 'Cancelled',
      ('CANCELLED', 'ja') => 'キャンセル',
      ('CANCELLED', _) => 'Đã hủy',
      ('NOT_EXECUTED', 'en') => 'Not Executed',
      ('NOT_EXECUTED', 'ja') => '未実施',
      ('NOT_EXECUTED', _) => 'Không thực hiện',
      ('APPROVED', 'en') => 'Approved',
      ('APPROVED', 'ja') => '承認済',
      ('APPROVED', _) => 'Đã duyệt',
      ('REJECTED', 'en') => 'Rejected',
      ('REJECTED', 'ja') => '却下',
      ('REJECTED', _) => 'Từ chối',
      ('PENDING', 'en') => 'Pending',
      ('PENDING', 'ja') => '承認待ち',
      ('PENDING', _) => 'Chờ duyệt',
      ('EXECUTIVE_DEDICATED', 'en') => 'Executive 1-on-1',
      ('EXECUTIVE_DEDICATED', 'ja') => '役員専属',
      ('EXECUTIVE_DEDICATED', _) => 'Giám đốc 1-1',
      ('SHARED_POOL', 'en') => 'Time-Slot Pool',
      ('SHARED_POOL', 'ja') => '時間枠共用',
      ('SHARED_POOL', _) => 'Dùng chung theo ca',
      ('INTERNAL_STAFF', 'en') => 'Staff Trip',
      ('INTERNAL_STAFF', 'ja') => '社員業務移動',
      ('INTERNAL_STAFF', _) => 'Công tác nhân viên',
      ('EXTERNAL_GUEST', 'en') => 'VIP / Guest',
      ('EXTERNAL_GUEST', 'ja') => '来賓・VIP送迎',
      ('EXTERNAL_GUEST', _) => 'Tiếp khách VIP',
      ('EXPAT_SHUTTLE', 'en') => 'Expert Shuttle',
      ('EXPAT_SHUTTLE', 'ja') => '駐在員送迎',
      ('EXPAT_SHUTTLE', _) => 'Đưa đón Chuyên gia',
      ('TRAFFIC_JAM', 'en') => 'Traffic Jam',
      ('TRAFFIC_JAM', 'ja') => '渋滞区間',
      ('TRAFFIC_JAM', _) => 'Tắc đường',
      ('FLOODING', 'en') => 'Flooding Risk',
      ('FLOODING', 'ja') => '冠水・浸水',
      ('FLOODING', _) => 'Ngập nước',
      ('NARROW_DIFFICULT', 'en') => 'Narrow / Difficult Road',
      ('NARROW_DIFFICULT', 'ja') => '狭路・通行注意',
      ('NARROW_DIFFICULT', _) => 'Đường nhỏ khó đi',
      ('ROUTE_DEVIATION', 'en') => 'Off-Route Alert',
      ('ROUTE_DEVIATION', 'ja') => 'ルート逸脱警告',
      ('ROUTE_DEVIATION', _) => 'Lệch lộ trình',
      ('TOLL_VETC', 'en') => 'VETC/ePass Toll',
      ('TOLL_VETC', 'ja') => '高速代 (VETC)',
      ('TOLL_VETC', _) => 'Cầu đường VETC',
      ('FUEL', 'en') => 'Fuel / Petrol',
      ('FUEL', 'ja') => '燃料・ガソリン',
      ('FUEL', _) => 'Nhiên liệu / Xăng',
      ('PARKING', 'en') => 'Parking Fee',
      ('PARKING', 'ja') => '駐車料金',
      ('PARKING', _) => 'Phí đỗ xe',
      ('AIRPORT_FEE', 'en') => 'Airport Fee',
      ('AIRPORT_FEE', 'ja') => '空港入場料',
      ('AIRPORT_FEE', _) => 'Phí sân bay',
      ('KM_DISCREPANCY', 'en') => 'Odo/GPS Km Drift',
      ('KM_DISCREPANCY', 'ja') => 'メーター/GPS差異',
      ('KM_DISCREPANCY', _) => 'Lệch Km Odo/GPS',
      ('OFF_DUTY_MOVEMENT', 'en') => 'Off-Duty Movement',
      ('OFF_DUTY_MOVEMENT', 'ja') => '勤務外車両移動',
      ('OFF_DUTY_MOVEMENT', _) => 'Di chuyển ngoài ca',
      _ => code,
    };
  }
}

class LanguageSelectorPill extends StatelessWidget {
  final AppI18n i18n;
  final bool darkSurface;
  final bool compact;

  const LanguageSelectorPill({
    super.key,
    required this.i18n,
    this.darkSurface = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final items = compact
        ? const [('vi', 'VI'), ('en', 'EN'), ('ja', 'JA')]
        : const [('vi', 'VI'), ('en', 'EN'), ('ja', '日本語')];
    return AnimatedBuilder(
      animation: i18n,
      builder: (context, _) {
        return Container(
          padding: EdgeInsets.all(compact ? 2 : 3),
          decoration: BoxDecoration(
            color: darkSurface
                ? Colors.white.withValues(alpha: 0.14)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(compact ? 9 : 12),
            border: Border.all(
              color: darkSurface
                  ? Colors.white.withValues(alpha: 0.2)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in items)
                GestureDetector(
                  onTap: () => i18n.setLang(entry.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 5.5 : 8,
                      vertical: compact ? 2.5 : 4,
                    ),
                    decoration: BoxDecoration(
                      color: i18n.lang == entry.$1
                          ? (darkSurface ? Colors.white : primary)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(compact ? 7 : 9),
                    ),
                    child: Text(
                      entry.$2,
                      style: TextStyle(
                        fontSize: compact ? 9.5 : 10.5,
                        fontWeight: FontWeight.w800,
                        color: i18n.lang == entry.$1
                            ? (darkSurface ? const Color(0xFF0F172A) : Colors.white)
                            : (darkSurface
                                ? Colors.white70
                                : const Color(0xFF475569)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
