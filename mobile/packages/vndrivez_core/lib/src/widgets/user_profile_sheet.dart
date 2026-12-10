import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/app_i18n.dart';
import '../services/api_client.dart';
import '../services/biometric_auth_helper.dart';
import 'auth_screens.dart';

/// Compact S3-backed circular avatar for Mobile App headers with camera/edit badge.
class UserHeaderAvatar extends StatelessWidget {
  final VnDriveZApiClient api;
  final String fullName;
  final String? avatarUrl;
  final double radius;
  final VoidCallback? onTap;
  final Color badgeColor;

  const UserHeaderAvatar({
    super.key,
    required this.api,
    required this.fullName,
    this.avatarUrl,
    this.radius = 20,
    this.onTap,
    this.badgeColor = const Color(0xFF2563EB),
  });

  String get _initial {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'U';
    return trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final resolved = api.resolveMediaUrl(avatarUrl);
    final badgeSz = (radius * 0.78).clamp(11.5, 16.0);
    final avatarWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: radius * 2,
          height: radius * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: ClipOval(
            child: resolved.isNotEmpty
                ? Image.network(
                    resolved,
                    width: radius * 2,
                    height: radius * 2,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _buildFallback(),
                  )
                : _buildFallback(),
          ),
        ),
        if (onTap != null)
          Positioned(
            right: -1.5,
            bottom: -1.5,
            child: Container(
              width: badgeSz,
              height: badgeSz,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.2),
              ),
              child: Icon(
                Icons.edit_rounded,
                size: badgeSz * 0.58,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return avatarWidget;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius + 6),
      child: avatarWidget,
    );
  }

  Widget _buildFallback() {
    return Center(
      child: Text(
        _initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: radius * 0.76,
        ),
      ),
    );
  }
}

/// Opens the self-service User Profile Editor bottom sheet allowing Drivers & Customers
/// to update their S3 Avatar, Full Name, Phone Number, and Phone Change Note, while
/// viewing their preserved Previous Phone Number(s) and change history.
Future<void> showUserProfileEditorSheet({
  required BuildContext context,
  required VnDriveZApiClient api,
  required AppI18n i18n,
  Color accentColor = const Color(0xFF1D4ED8),
  VoidCallback? onProfileUpdated,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => UserProfileEditorSheet(
      api: api,
      i18n: i18n,
      accentColor: accentColor,
      onProfileUpdated: onProfileUpdated,
    ),
  );
}

class UserProfileEditorSheet extends StatefulWidget {
  final VnDriveZApiClient api;
  final AppI18n i18n;
  final Color accentColor;
  final VoidCallback? onProfileUpdated;

  const UserProfileEditorSheet({
    super.key,
    required this.api,
    required this.i18n,
    this.accentColor = const Color(0xFF1D4ED8),
    this.onProfileUpdated,
  });

  @override
  State<UserProfileEditorSheet> createState() => _UserProfileEditorSheetState();
}

class _UserProfileEditorSheetState extends State<UserProfileEditorSheet> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _phoneNoteCtrl = TextEditingController();
  final _pickupCtrl = TextEditingController();
  final _dropoffCtrl = TextEditingController();
  final _bioHelper = BiometricAuthHelper();

  Map<String, dynamic> _profile = <String, dynamic>{};
  List<Map<String, dynamic>> _appVersions = const [];
  String _avatarUrl = '';
  String _originalPhone = '';
  bool _loadingProfile = true;
  bool _uploadingAvatar = false;
  bool _saving = false;
  bool _bioSupported = false;
  bool _bioEnrolled = false;
  bool _bioAppLock = false;
  bool _updatingBio = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _applyProfileMap(widget.api.currentUser ?? <String, dynamic>{});
    _refreshLatestProfile();
    _loadSecuritySettings();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _phoneNoteCtrl.dispose();
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSecuritySettings() async {
    final supported = await _bioHelper.isSupported();
    final enrolled = await widget.api.hasEnrolledBiometricToken();
    final lockOn = await widget.api.isBiometricAppLockEnabled();
    if (!mounted) return;
    setState(() {
      _bioSupported = supported;
      _bioEnrolled = enrolled;
      _bioAppLock = lockOn;
    });
  }

  Future<void> _toggleBiometricEnroll(bool nextVal) async {
    if (_updatingBio) return;
    setState(() {
      _updatingBio = true;
      _errorMsg = null;
    });
    try {
      if (nextVal) {
        final verified = await _bioHelper.authenticateUser(
          widget.i18n.t('biometricSignIn'),
        );
        if (!verified) {
          throw Exception(
            widget.i18n.tr(
              'Xác thực Vân tay / Face ID đã bị hủy hoặc không khớp.',
              'Fingerprint / Face ID verification cancelled or failed.',
              '指紋・Face ID認証がキャンセルされたか失敗しました。',
            ),
          );
        }
        final role = (_profile['role'] ?? '').toString().toUpperCase();
        final isDriver = role == 'DRIVER';
        final devId = await widget.api.getOrCreateBiometricDeviceId(
          isDriver ? 'flutter_vndrivez_driver' : 'flutter_vndrivez_customer',
        );
        await widget.api.enrollBiometric(
          deviceId: devId,
          deviceName: isDriver ? 'VnDriveZ Driver' : 'VnDriveZ Customer',
        );
        if (!mounted) return;
        setState(() => _bioEnrolled = true);
      } else {
        await widget.api.clearBiometricEnrollment();
        if (!mounted) return;
        setState(() {
          _bioEnrolled = false;
          _bioAppLock = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _updatingBio = false);
    }
  }

  Future<void> _toggleAppLock(bool nextVal) async {
    if (_updatingBio || !_bioEnrolled) return;
    await widget.api.setBiometricAppLockEnabled(nextVal);
    if (mounted) setState(() => _bioAppLock = nextVal);
  }

  void _applyProfileMap(Map<String, dynamic> p) {
    _profile = Map<String, dynamic>.from(p);
    _nameCtrl.text = (p['full_name'] ?? '').toString();
    final ph = (p['phone'] ?? '').toString().trim();
    _phoneCtrl.text = ph;
    _originalPhone = ph;
    _phoneNoteCtrl.text = (p['phone_note'] ?? '').toString();
    _pickupCtrl.text = (p['default_pickup_address'] ?? '').toString();
    _dropoffCtrl.text = (p['default_dropoff_address'] ?? '').toString();
    _avatarUrl = (p['avatar_url'] ?? '').toString();
  }

  Future<void> _refreshLatestProfile() async {
    try {
      final fresh = await widget.api.fetchMyProfile();
      final role = (fresh['role'] ?? _profile['role'] ?? '').toString();
      final target = role == 'DRIVER' ? 'DRIVER' : 'CUSTOMER';
      final versions =
          await widget.api.fetchLatestAppVersions(appTarget: target);
      if (!mounted) return;
      setState(() {
        _applyProfileMap(fresh);
        _appVersions = versions;
        _loadingProfile = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingProfile = false);
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    setState(() {
      _uploadingAvatar = true;
      _errorMsg = null;
    });
    try {
      final uid = _profile['id']?.toString();
      final uploaded = await widget.api.pickAndUploadToS3(
        imagesOnly: true,
        category: 'MASTER_IMAGE',
        entityType: 'users',
        entityId: uid,
      );
      if (!mounted) return;
      if (uploaded != null && uploaded['url'] != null) {
        setState(() {
          _avatarUrl = uploaded['url'].toString();
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = widget.i18n.tr(
          'Không thể tải ảnh đại diện lên S3: $e',
          'Failed to upload avatar to S3: $e',
          'S3へのアバターアップロードに失敗しました: $e',
        );
      });
    } finally {
      if (mounted) {
        setState(() => _uploadingAvatar = false);
      }
    }
  }

  Future<void> _saveProfile() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final note = _phoneNoteCtrl.text.trim();

    if (name.isEmpty) {
      setState(() {
        _errorMsg = widget.i18n.tr(
          'Vui lòng nhập họ và tên.',
          'Please enter your full name.',
          '氏名を入力してください。',
        );
      });
      return;
    }

    setState(() {
      _saving = true;
      _errorMsg = null;
    });

    try {
      final isDriver =
          (_profile['role'] ?? '').toString().toUpperCase() == 'DRIVER';
      final updated = await widget.api.updateMyProfile(
        fullName: name,
        phone: phone,
        phoneNote: note,
        avatarUrl: _avatarUrl,
        preferredLang: widget.i18n.lang,
        defaultPickupAddress: isDriver ? null : _pickupCtrl.text.trim(),
        defaultDropoffAddress: isDriver ? null : _dropoffCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _applyProfileMap(updated);
        _saving = false;
      });
      widget.onProfileUpdated?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: widget.accentColor,
          content: Text(
            widget.i18n.tr(
              '✓ Đã cập nhật thông tin cá nhân & đồng bộ S3 thành công!',
              '✓ Profile & S3 avatar updated successfully!',
              '✓ プロフィールとS3アバターを更新しました！',
            ),
          ),
        ),
      );
      Navigator.of(context).pop();
    } on DioException catch (e) {
      if (!mounted) return;
      final serverMsg = e.response?.data is Map
          ? (e.response?.data['i18n']?[widget.i18n.lang] ??
              e.response?.data['message'])
          : null;
      setState(() {
        _saving = false;
        _errorMsg = serverMsg?.toString() ??
            widget.i18n.tr(
              'Không thể lưu hồ sơ. Vui lòng kiểm tra lại số điện thoại.',
              'Could not update profile. Please verify your phone number.',
              'プロフィールを保存できませんでした。電話番号をご確認ください。',
            );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorMsg = e.toString();
      });
    }
  }

  String _formatIsoDate(dynamic raw) {
    if (raw == null) return '';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return raw.toString();
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year} $hh:$mi';
  }

  @override
  Widget build(BuildContext context) {
    final i18n = widget.i18n;
    final resolvedAvatar = widget.api.resolveMediaUrl(_avatarUrl);
    final typedPhone = _phoneCtrl.text.trim();
    final isPhoneChanged =
        _originalPhone.isNotEmpty && typedPhone != _originalPhone;
    final previousPhone = (_profile['previous_phone'] ?? '').toString().trim();
    final savedPhoneNote = (_profile['phone_note'] ?? '').toString().trim();
    final historyRaw = _profile['phone_history'];
    final historyList = historyRaw is List
        ? historyRaw
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList()
        : const <Map<String, dynamic>>[];

    final email = (_profile['email'] ?? '').toString();
    final role = (_profile['role'] ?? '').toString().toUpperCase();
    final isDriver = role == 'DRIVER';
    final companyName = (_profile['company_name'] ?? '').toString();
    final fixedPlate = (_profile['fixed_vehicle_plate'] ?? '').toString().trim();
    final driverType = (_profile['driver_type'] ?? '').toString().trim();
    final shiftStatus = (_profile['shift_status'] ?? '').toString().trim();
    final customerTier = (_profile['customer_tier'] ?? '').toString().trim();
    final canApproveOt = _profile['can_approve_ot'] == true;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: widget.accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.manage_accounts_rounded,
                    color: widget.accentColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        i18n.tr(
                          'Thông tin cá nhân & Ảnh đại diện',
                          'Personal Profile & Avatar',
                          '個人情報・アバター設定',
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        email.isNotEmpty
                            ? '$email • ${i18n.te(role)}'
                            : i18n.te(role),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (_loadingProfile)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            const SizedBox(height: 16),

            // 1. S3 Avatar Picker Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _uploadingAvatar ? null : _pickAndUploadAvatar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.accentColor.withValues(alpha: 0.12),
                            border: Border.all(
                              color: widget.accentColor.withValues(alpha: 0.35),
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: _uploadingAvatar
                                ? Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: widget.accentColor,
                                      ),
                                    ),
                                  )
                                : resolvedAvatar.isNotEmpty
                                    ? Image.network(
                                        resolvedAvatar,
                                        width: 72,
                                        height: 72,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Center(
                                          child: Icon(
                                            Icons.person_rounded,
                                            size: 34,
                                            color: widget.accentColor,
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          (_nameCtrl.text.trim().isNotEmpty
                                                  ? _nameCtrl.text
                                                      .trim()
                                                      .substring(0, 1)
                                                  : 'U')
                                              .toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 26,
                                            fontWeight: FontWeight.w900,
                                            color: widget.accentColor,
                                          ),
                                        ),
                                      ),
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: widget.accentColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i18n.tr(
                            'Ảnh đại diện (Lưu trữ S3)',
                            'Profile Avatar (S3 Storage)',
                            'プロフィール画像（S3保存）',
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          companyName.isNotEmpty
                              ? '🏢 $companyName'
                              : i18n.tr(
                                  'Hỗ trợ JPG, PNG, WEBP đồng bộ mọi thiết bị',
                                  'Supports JPG, PNG, WEBP synced across devices',
                                  'JPG / PNG / WEBP対応・全端末に即時同期',
                                ),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed:
                                  _uploadingAvatar ? null : _pickAndUploadAvatar,
                              icon: const Icon(
                                Icons.cloud_upload_outlined,
                                size: 15,
                              ),
                              label: Text(
                                i18n.tr(
                                  'Tải ảnh mới',
                                  'Upload Photo',
                                  '写真を変更',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_avatarUrl.trim().isNotEmpty)
                              TextButton(
                                onPressed: () =>
                                    setState(() => _avatarUrl = ''),
                                child: Text(
                                  i18n.tr('Gỡ ảnh', 'Remove', '削除'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFFDC2626),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. Full Name
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: i18n.tr('Họ và tên *', 'Full Name *', '氏名 *'),
                prefixIcon: const Icon(Icons.badge_outlined, size: 19),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
            ),

            const SizedBox(height: 12),

            // 3. Phone Number
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: i18n.tr(
                  'Số điện thoại liên hệ',
                  'Phone Number',
                  '電話番号',
                ),
                hintText: '0912345678',
                prefixIcon: const Icon(Icons.phone_iphone_rounded, size: 19),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
            ),

            if (isPhoneChanged) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.history_edu_rounded,
                      size: 17,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        i18n.tr(
                          'Số điện thoại cũ ($_originalPhone) sẽ được tự động lưu lại vào lịch sử để tiện ghi chú và theo dõi.',
                          'Your previous phone ($_originalPhone) will be automatically archived in history for tracking.',
                          '変更前の電話番号（$_originalPhone）は履歴として自動保存され、メモと一緒に追跡できます。',
                        ),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF92400E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // 4. Phone Note / Reason for Phone Change
            TextField(
              controller: _phoneNoteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: i18n.tr(
                  'Ghi chú số điện thoại / Lý do đổi số',
                  'Phone Note / Change Reason',
                  '電話番号メモ・変更理由',
                ),
                hintText: i18n.tr(
                  'VD: Đổi sang số công ty mới, số cũ vẫn dùng Zalo...',
                  'e.g. Switched to new work SIM, old number still on Zalo...',
                  '例：社用番号へ変更、旧番号は連絡予備として維持...',
                ),
                prefixIcon: const Icon(Icons.edit_note_rounded, size: 20),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
            ),

            // 5. Preserved Previous Phone & Change Audit Timeline
            if (previousPhone.isNotEmpty || historyList.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.history_rounded,
                          size: 16,
                          color: Color(0xFF334155),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            i18n.tr(
                              'Số điện thoại cũ & Lịch sử thay đổi',
                              'Previous Phone & Change History',
                              '旧電話番号・変更履歴',
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        if (previousPhone.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: const Color(0xFF94A3B8)),
                            ),
                            child: Text(
                              '${i18n.tr('Số cũ', 'Prev', '旧番号')}: $previousPhone',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (savedPhoneNote.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        '📝 $savedPhoneNote',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (historyList.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      ...historyList.take(5).map((item) {
                        final oldP = (item['old_phone'] ?? '—').toString();
                        final newP = (item['new_phone'] ?? '—').toString();
                        final itemNote =
                            (item['note'] ?? '').toString().trim();
                        final changedAt = _formatIsoDate(item['changed_at']);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.swap_horiz_rounded,
                                  size: 14,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$oldP → $newP  •  $changedAt',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                    if (itemNote.isNotEmpty)
                                      Text(
                                        itemNote,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ],

            if (isDriver || customerTier.isNotEmpty || fixedPlate.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: widget.accentColor.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: widget.accentColor.withValues(alpha: 0.2),
                  ),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (isDriver && driverType.isNotEmpty)
                      _ProfileInfoBadge(
                        icon: Icons.badge_outlined,
                        label: i18n.te(driverType),
                        color: widget.accentColor,
                      ),
                    if (isDriver && fixedPlate.isNotEmpty)
                      _ProfileInfoBadge(
                        icon: Icons.directions_car_filled_rounded,
                        label:
                            '${i18n.tr('Xe cố định', 'Fixed car', '専属車')}: $fixedPlate',
                        color: const Color(0xFF047857),
                      ),
                    if (isDriver && shiftStatus.isNotEmpty)
                      _ProfileInfoBadge(
                        icon: Icons.schedule_rounded,
                        label:
                            '${i18n.tr('Ca', 'Shift', '勤務')}: $shiftStatus',
                        color: const Color(0xFF334155),
                      ),
                    if (!isDriver && customerTier.isNotEmpty)
                      _ProfileInfoBadge(
                        icon: Icons.workspace_premium_rounded,
                        label: i18n.te(customerTier),
                        color: widget.accentColor,
                      ),
                    if (!isDriver && canApproveOt)
                      _ProfileInfoBadge(
                        icon: Icons.verified_user_outlined,
                        label: i18n.tr(
                          'Quyền duyệt OT',
                          'OT Approver',
                          '残業承認権限',
                        ),
                        color: const Color(0xFF0369A1),
                      ),
                  ],
                ),
              ),
            ],

            if (!isDriver) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _pickupCtrl,
                decoration: InputDecoration(
                  labelText: i18n.tr(
                    'Điểm đón mặc định',
                    'Default Pickup Address',
                    '既定の乗車地',
                  ),
                  hintText: i18n.tr(
                    'VD: Keangnam Landmark 72, Hà Nội',
                    'e.g. Keangnam Landmark 72, Hanoi',
                    '例：Keangnam Landmark 72 ハノイ',
                  ),
                  prefixIcon: const Icon(Icons.my_location_rounded, size: 19),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _dropoffCtrl,
                decoration: InputDecoration(
                  labelText: i18n.tr(
                    'Điểm trả mặc định',
                    'Default Dropoff Address',
                    '既定の降車地',
                  ),
                  hintText: i18n.tr(
                    'VD: KCN Thăng Long, Đông Anh',
                    'e.g. Thang Long Industrial Park',
                    '例：タンロン工業団地',
                  ),
                  prefixIcon: const Icon(Icons.place_outlined, size: 19),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  isDense: true,
                ),
              ),
            ],

            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.fingerprint_rounded,
                        size: 18,
                        color: widget.accentColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          i18n.tr(
                            'Bảo mật & Cài đặt Ứng dụng',
                            'Security & App Settings',
                            'セキュリティ・アプリ設定',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const Text(
                        'v1.4.0+18',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  if (_bioSupported) ...[
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _bioEnrolled,
                      onChanged: _updatingBio ? null : _toggleBiometricEnroll,
                      title: Text(
                        i18n.tr(
                          'Đăng nhập nhanh bằng Vân tay / Face ID',
                          'Quick Sign-In with Fingerprint / Face ID',
                          '指紋・Face ID で素早くログイン',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _bioAppLock,
                      onChanged: (_updatingBio || !_bioEnrolled)
                          ? null
                          : _toggleAppLock,
                      title: Text(
                        i18n.tr(
                          'Yêu cầu Vân tay / Face ID khi mở lại App',
                          'Require Biometrics when reopening App',
                          'アプリ再起動時に生体認証を要求',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Text(
                        i18n.tr(
                          '• Vân tay / Face ID chỉ hoạt động trên app Android & iOS (không hỗ trợ trên trình duyệt Web).',
                          '• Fingerprint / Face ID is active on Android & iOS native apps (not supported on Web browsers).',
                          '・指紋・Face ID は Android / iOS アプリ版のみ対応しています。',
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => showForgotPasswordSheet(
                          context: context,
                          api: widget.api,
                          i18n: i18n,
                          initialEmail: email,
                        ),
                        icon: const Icon(Icons.lock_reset_rounded, size: 15),
                        label: Text(
                          i18n.tr(
                            'Đổi mật khẩu (OTP)',
                            'Reset Password',
                            'パスワード変更',
                          ),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await showServerEndpointConfigSheet(
                            context: context,
                            api: widget.api,
                            i18n: i18n,
                          );
                          if (mounted) setState(() {});
                        },
                        icon: const Icon(Icons.dns_outlined, size: 15),
                        label: Text(
                          'API: ${widget.api.serverOrigin.replaceFirst('https://', '')}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_appVersions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDBEAFE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.install_mobile_rounded,
                          size: 16,
                          color: widget.accentColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            i18n.tr(
                              'Phiên bản Cài đặt iOS & Android (PROD / DEV)',
                              'iOS & Android App Builds (PROD / DEV)',
                              'iOS & Android アプリ版 (PROD / DEV)',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._appVersions.map((ver) {
                      final pf = (ver['platform'] ?? 'IOS').toString();
                      final env = (ver['env_status'] ?? 'DEV').toString();
                      final vName = (ver['version_name'] ?? '1.0.0').toString();
                      final bNum = (ver['build_number'] ?? 1).toString();
                      final rawUrl = (ver['download_url'] ?? '').toString();
                      final resolvedUrl = rawUrl.startsWith('/')
                          ? widget.api.resolveMediaUrl(rawUrl)
                          : rawUrl;
                      final isProd = env == 'PRODUCTION';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isProd
                                  ? const Color(0xFFA7F3D0)
                                  : const Color(0xFFFDE68A),
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                pf == 'IOS' ? '🍎 iOS' : '🤖 Android',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isProd
                                      ? const Color(0xFFD1FAE5)
                                      : const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  env,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    color: isProd
                                        ? const Color(0xFF065F46)
                                        : const Color(0xFF92400E),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'v$vName (#$bNum)',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF334155),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (resolvedUrl.isNotEmpty)
                                InkWell(
                                  onTap: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: resolvedUrl),
                                    );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          i18n.tr(
                                            'Đã chép link tải $pf ($env): $resolvedUrl',
                                            'Copied $pf ($env) link: $resolvedUrl',
                                            '$pf ($env) のリンクをコピーしました',
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: widget.accentColor
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.copy_rounded,
                                          size: 12.5,
                                          color: widget.accentColor,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          'Link',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: widget.accentColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],

            if (_errorMsg != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  _errorMsg!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 18),

            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: widget.accentColor,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: (_saving || _uploadingAvatar) ? null : _saveProfile,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 19),
              label: Text(
                i18n.tr(
                  'Lưu thông tin cá nhân',
                  'Save Profile Changes',
                  'プロフィールを保存',
                ),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileInfoBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ProfileInfoBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
