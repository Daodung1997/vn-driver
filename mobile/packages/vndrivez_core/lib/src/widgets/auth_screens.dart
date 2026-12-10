import 'dart:async';
import 'package:flutter/material.dart';
import '../config/app_api_config.dart';
import '../i18n/app_i18n.dart';
import '../services/api_client.dart';
import '../services/biometric_auth_helper.dart';
import 'brand_logo.dart';

class DemoCredential {
  final String label;
  final String email;
  const DemoCredential(this.label, this.email);
}

class EnterpriseLoginScreen extends StatefulWidget {
  final String appTitle;
  final String appSubtitle;
  final IconData appIcon;
  final VnDriveZBrandVariant brandVariant;
  final VnDriveZApiClient api;
  final AppI18n i18n;
  final List<DemoCredential> demoCredentials;
  final VoidCallback onAuthenticated;

  const EnterpriseLoginScreen({
    super.key,
    required this.appTitle,
    required this.appSubtitle,
    required this.appIcon,
    this.brandVariant = VnDriveZBrandVariant.customer,
    required this.api,
    required this.i18n,
    required this.demoCredentials,
    required this.onAuthenticated,
  });

  @override
  State<EnterpriseLoginScreen> createState() => _EnterpriseLoginScreenState();
}

class _EnterpriseLoginScreenState extends State<EnterpriseLoginScreen> {
  final _idCtrl = TextEditingController();
  final _pwCtrl = TextEditingController(text: 'Password@123');
  final _bioHelper = BiometricAuthHelper();
  bool _loading = false;
  bool _obscurePw = true;
  bool _enrollBiometricsAfterLogin = true;
  bool _bioSupported = false;
  bool _hasStoredBio = false;
  String? _enrolledBioAccount;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.demoCredentials.isNotEmpty) {
      _idCtrl.text = widget.demoCredentials.first.email;
    }
    _checkBio();
  }

  Future<void> _checkBio() async {
    await widget.api.loadSavedServerOrigin();
    final supported = await _bioHelper.isSupported();
    final enrolled = await widget.api.hasEnrolledBiometricToken();
    final account = await widget.api.enrolledBiometricAccount();
    if (mounted) {
      setState(() {
        _bioSupported = supported;
        _hasStoredBio = enrolled;
        _enrolledBioAccount = account;
      });
    }
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  Future<void> _handlePasswordLogin() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      widget.api.currentLang = widget.i18n.lang;
      await widget.api.login(_idCtrl.text.trim(), _pwCtrl.text);
      if (_bioSupported && _enrollBiometricsAfterLogin) {
        try {
          final devId = await widget.api.getOrCreateBiometricDeviceId(
            'flutter_${widget.appTitle}',
          );
          await widget.api.enrollBiometric(
            deviceId: devId,
            deviceName: widget.appTitle,
          );
        } catch (_) {}
      }
      widget.onAuthenticated();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleBiometricUnlock() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_bioSupported) {
        throw Exception(
          widget.i18n.tr(
            'Thiết bị hoặc trình duyệt hiện tại không hỗ trợ Vân tay / Face ID.',
            'This device or browser does not support Fingerprint / Face ID.',
            'この端末またはブラウザは指紋・Face IDに対応していません。',
          ),
        );
      }
      if (!_hasStoredBio) {
        throw Exception(
          widget.i18n.tr(
            'Vui lòng đăng nhập bằng mật khẩu lần đầu và bật tùy chọn Vân tay / Face ID.',
            'Please sign in with password once with Fingerprint / Face ID enabled.',
            '初回はパスワードでログインし、指紋・Face ID設定を有効にしてください。',
          ),
        );
      }
      final verified = await _bioHelper.authenticateUser(
        widget.i18n.t('biometricSignIn'),
      );
      if (!verified) {
        throw Exception(
          widget.i18n.tr(
            'Xác thực Vân tay / Face ID đã bị hủy hoặc không khớp.',
            'Fingerprint / Face ID verification was cancelled or failed.',
            '指紋・Face ID認証がキャンセルされたか失敗しました。',
          ),
        );
      }
      await widget.api.loginWithStoredBiometric();
      widget.onAuthenticated();
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openForgotPasswordSheet() {
    showForgotPasswordSheet(
      context: context,
      api: widget.api,
      i18n: widget.i18n,
      initialEmail: _idCtrl.text.trim(),
    );
  }

  Future<void> _openServerConfigSheet() async {
    await showServerEndpointConfigSheet(
      context: context,
      api: widget.api,
      i18n: widget.i18n,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: widget.i18n,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF1F5F9),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Premium Curved Hero Header
                Container(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    MediaQuery.of(context).padding.top + 16,
                    24,
                    36,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF0F172A),
                        primary,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(34),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  widget.brandVariant ==
                                          VnDriveZBrandVariant.driver
                                      ? Icons.navigation_rounded
                                      : Icons.workspace_premium_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  widget.brandVariant ==
                                          VnDriveZBrandVariant.driver
                                      ? 'VNDRIVEZ DRIVER • CHAUFFEUR'
                                      : 'VNDRIVEZ CUSTOMER • PASSENGER',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          LanguageSelectorPill(
                            i18n: widget.i18n,
                            darkSurface: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          GestureDetector(
                            onLongPress: _openServerConfigSheet,
                            child: VnDriveZBrandLogo(
                              variant: widget.brandVariant,
                              size: 62,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.appTitle,
                                  style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.appSubtitle,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.white.withValues(alpha: 0.85),
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Elevated Login Card + Biometric Unlock + Quick Demo Switcher
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0A0F172A),
                              blurRadius: 20,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(24),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                            if (_error != null)
                              Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFFECACA),
                                  ),
                                ),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: Color(0xFFB91C1C),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            TextField(
                              controller: _idCtrl,
                              decoration: InputDecoration(
                                labelText: widget.i18n.t('emailOrPhone'),
                                prefixIcon: const Icon(
                                  Icons.alternate_email_rounded,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _pwCtrl,
                              obscureText: _obscurePw,
                              decoration: InputDecoration(
                                labelText: widget.i18n.t('password'),
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _obscurePw = !_obscurePw,
                                  ),
                                  icon: Icon(
                                    _obscurePw
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: _bioSupported
                                      ? CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          dense: true,
                                          controlAffinity:
                                              ListTileControlAffinity.leading,
                                          value: _enrollBiometricsAfterLogin,
                                          onChanged: (v) => setState(
                                            () => _enrollBiometricsAfterLogin =
                                                v ?? true,
                                          ),
                                          title: Text(
                                            widget.i18n.t('enableBiometric'),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        )
                                      : InkWell(
                                          onTap: _openServerConfigSheet,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.dns_outlined,
                                                  size: 14,
                                                  color: Color(0xFF64748B),
                                                ),
                                                const SizedBox(width: 5),
                                                Expanded(
                                                  child: Text(
                                                    widget.api.serverOrigin,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Color(0xFF64748B),
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                ),
                                TextButton(
                                  onPressed: _openForgotPasswordSheet,
                                  child: Text(
                                    widget.i18n.t('forgotPassword'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ElevatedButton.icon(
                              onPressed: _loading ? null : _handlePasswordLogin,
                              icon: const Icon(Icons.login_rounded, size: 19),
                              label: Text(
                                _loading ? '...' : widget.i18n.t('signIn'),
                              ),
                            ),
                            if (_bioSupported) ...[
                              const SizedBox(height: 12),
                              // Biometric FaceID / Fingerprint Card Button
                              InkWell(
                                onTap: _loading ? null : _handleBiometricUnlock,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _hasStoredBio
                                        ? primary.withValues(alpha: 0.07)
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _hasStoredBio
                                          ? primary.withValues(alpha: 0.28)
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.fingerprint_rounded,
                                        color: _hasStoredBio
                                            ? primary
                                            : const Color(0xFF64748B),
                                        size: 22,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              widget.i18n.t('biometricSignIn'),
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: _hasStoredBio
                                                    ? primary
                                                    : const Color(0xFF475569),
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            if (_hasStoredBio &&
                                                _enrolledBioAccount != null)
                                              Text(
                                                _enrolledBioAccount!,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: Color(0xFF64748B),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          widget.i18n.tr(
                            'Tài khoản trải nghiệm nhanh 1 chạm (Password@123):',
                            '1-Tap Quick Demo Accounts (Password@123):',
                            'ワンタップ体験用アカウント (Password@123):',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...widget.demoCredentials.map(
                        (cred) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: _idCtrl.text == cred.email
                                    ? primary
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _idCtrl.text = cred.email;
                                  _pwCtrl.text = 'Password@123';
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor:
                                        primary.withValues(alpha: 0.1),
                                    child: Icon(
                                      Icons.person_rounded,
                                      size: 17,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cred.label,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        Text(
                                          cred.email,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    _idCtrl.text == cred.email
                                        ? Icons.check_circle_rounded
                                        : Icons.chevron_right_rounded,
                                    color: _idCtrl.text == cred.email
                                        ? primary
                                        : const Color(0xFF94A3B8),
                                    size: 19,
                                  ),
                                ],
                              ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Future<void> showForgotPasswordSheet({
  required BuildContext context,
  required VnDriveZApiClient api,
  required AppI18n i18n,
  String? initialEmail,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ForgotAndResetSheet(
      api: api,
      i18n: i18n,
      initialEmail: initialEmail,
    ),
  );
}

Future<void> showServerEndpointConfigSheet({
  required BuildContext context,
  required VnDriveZApiClient api,
  required AppI18n i18n,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ServerEndpointConfigSheet(api: api, i18n: i18n),
  );
}

class _ForgotAndResetSheet extends StatefulWidget {
  final VnDriveZApiClient api;
  final AppI18n i18n;
  final String? initialEmail;
  const _ForgotAndResetSheet({
    required this.api,
    required this.i18n,
    this.initialEmail,
  });

  @override
  State<_ForgotAndResetSheet> createState() => _ForgotAndResetSheetState();
}

class _ForgotAndResetSheetState extends State<_ForgotAndResetSheet> {
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  bool _otpSent = false;
  bool _submitting = false;
  int _cooldownSecs = 0;
  Timer? _cooldownTimer;
  String? _status;
  String? _err;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.isNotEmpty) {
      _emailCtrl.text = widget.initialEmail!;
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newPwCtrl.dispose();
    super.dispose();
  }

  void _startCooldown([int secs = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSecs = secs);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _cooldownSecs <= 1) {
        t.cancel();
        if (mounted) setState(() => _cooldownSecs = 0);
      } else {
        setState(() => _cooldownSecs -= 1);
      }
    });
  }

  String? _validatePasswordPolicy(String raw) {
    final hasSpace = RegExp(r'\s').hasMatch(raw);
    final hasLetter = RegExp(r'[A-Za-zÀ-ỹ]').hasMatch(raw);
    final hasDigit = RegExp(r'\d').hasMatch(raw);
    if (raw.length < 8 ||
        raw.length > 64 ||
        hasSpace ||
        !hasLetter ||
        !hasDigit) {
      return widget.i18n.tr(
        'Mật khẩu phải dài 8–64 ký tự (gồm chữ + số, không khoảng trắng).',
        'Password must be 8–64 chars (letters + numbers, no spaces).',
        'パスワードは空白なし・英数字8〜64文字で入力してください。',
      );
    }
    return null;
  }

  Future<void> _sendOtp() async {
    if (_cooldownSecs > 0 || _submitting) return;
    if (_emailCtrl.text.trim().isEmpty) {
      setState(() {
        _err = widget.i18n.tr(
          'Vui lòng nhập Email tài khoản.',
          'Please enter your account email.',
          '登録メールアドレスを入力してください。',
        );
      });
      return;
    }
    setState(() {
      _submitting = true;
      _err = null;
    });
    try {
      final res = await widget.api.forgotPassword(
        _emailCtrl.text.trim(),
        lang: widget.i18n.lang,
      );
      if (!mounted) return;
      final cd = (res['cooldown_seconds'] as num?)?.toInt() ?? 60;
      _startCooldown(cd);
      setState(() {
        _otpSent = true;
        _submitting = false;
        _status = widget.i18n.tr(
          'Đã gửi mã OTP 6 số tới email (hiệu lực 5 phút)!',
          '6-digit OTP sent to your email (valid for 5 minutes)!',
          '6桁の認証コード (OTP) を送信しました（有効期限5分）！',
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _err = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _resetPw() async {
    final otp = _otpCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() {
        _err = widget.i18n.tr(
          'Mã OTP phải gồm đúng 6 chữ số.',
          'OTP code must be exactly 6 digits.',
          'OTP認証コードは6桁の数字で入力してください。',
        );
      });
      return;
    }
    final pwErr = _validatePasswordPolicy(_newPwCtrl.text);
    if (pwErr != null) {
      setState(() => _err = pwErr);
      return;
    }
    setState(() {
      _submitting = true;
      _err = null;
    });
    try {
      await widget.api.resetPassword(
        email: _emailCtrl.text.trim(),
        resetCode: otp,
        newPassword: _newPwCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              widget.i18n.tr(
                '✓ Cập nhật mật khẩu thành công!',
                '✓ Password updated successfully!',
                '✓ パスワードを更新しました！',
              ),
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _err = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          Text(
            widget.i18n.t('resetPassword'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (_err != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                _err!,
                style: const TextStyle(
                  color: Color(0xFFB91C1C),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (_status != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _status!,
                style: const TextStyle(
                  color: Color(0xFF047857),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          TextField(
            controller: _emailCtrl,
            decoration: InputDecoration(
              labelText: widget.i18n.tr(
                'Email tài khoản',
                'Account Email',
                '登録メールアドレス',
              ),
              prefixIcon: const Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: 12),
          if (!_otpSent)
            ElevatedButton(
              onPressed: _submitting ? null : _sendOtp,
              child: Text(_submitting ? '...' : widget.i18n.t('sendOtp')),
            )
          else ...[
            TextField(
              controller: _otpCtrl,
              maxLength: 6,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                counterText: '',
                labelText: widget.i18n.tr(
                  'Mã OTP (6 chữ số • hiệu lực 5 phút)',
                  '6-Digit OTP Code (valid 5 min)',
                  '6桁の認証コード (有効5分)',
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _newPwCtrl,
              obscureText: true,
              maxLength: 64,
              decoration: InputDecoration(
                counterText: '',
                labelText: widget.i18n.tr(
                  'Mật khẩu mới (8–64 ký tự chữ + số)',
                  'New Password (8–64 letters + numbers)',
                  '新しいパスワード (英数字8〜64文字)',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: (_submitting || _cooldownSecs > 0) ? null : _sendOtp,
                  child: Text(
                    _cooldownSecs > 0
                        ? '${widget.i18n.tr("Gửi lại", "Resend", "再送")} (${_cooldownSecs}s)'
                        : widget.i18n.tr('Gửi lại OTP', 'Resend OTP', 'OTP再送'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _resetPw,
                    child: Text(_submitting ? '...' : widget.i18n.t('resetPassword')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ServerEndpointConfigSheet extends StatefulWidget {
  final VnDriveZApiClient api;
  final AppI18n i18n;

  const _ServerEndpointConfigSheet({
    required this.api,
    required this.i18n,
  });

  @override
  State<_ServerEndpointConfigSheet> createState() =>
      _ServerEndpointConfigSheetState();
}

class _ServerEndpointConfigSheetState
    extends State<_ServerEndpointConfigSheet> {
  late final TextEditingController _urlCtrl;
  bool _testing = false;
  bool? _reachable;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.api.serverOrigin);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _testAndSave({bool closeOnSuccess = false}) async {
    setState(() {
      _testing = true;
      _reachable = null;
    });
    await widget.api.setServerOrigin(_urlCtrl.text.trim());
    _urlCtrl.text = widget.api.serverOrigin;
    final ok = await widget.api.checkServerHealth();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _reachable = ok;
    });
    if (ok && closeOnSuccess) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final presets = [
      (
        widget.i18n.tr(
          'Production API (Render + Neon • Mặc định như Web)',
          'Production API (Render + Neon • Default)',
          '本番API (Render + Neon • デフォルト)',
        ),
        AppApiConfig.defaultServerOrigin,
      ),
      (
        widget.i18n.tr(
          'Local Development API (localhost:8088)',
          'Local Development API (localhost:8088)',
          'ローカル開発API (localhost:8088)',
        ),
        'http://127.0.0.1:8088',
      ),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          Text(
            widget.i18n.tr(
              'Cấu hình Địa chỉ Máy chủ API & WebSocket',
              'Configure Backend API & WebSocket Server',
              'バックエンドAPI・WebSocket接続先設定',
            ),
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            widget.i18n.tr(
              'Chọn nhanh theo thiết bị test (Android APK / iPhone) hoặc nhập IP / tên miền máy chủ:',
              'Quick-select for your test device (Android APK / iPhone) or enter custom IP/domain:',
              'テスト端末に合わせてワンタップ選択、またはIP・ドメインを入力：',
            ),
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          for (final p in presets)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  setState(() {
                    _urlCtrl.text = p.$2;
                    _reachable = null;
                  });
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: _urlCtrl.text.trim() == p.$2
                        ? const Color(0xFFECFDF5)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _urlCtrl.text.trim() == p.$2
                          ? const Color(0xFF10B981)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lan_outlined,
                        size: 17,
                        color: Color(0xFF0F766E),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.$1,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              p.$2,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: widget.i18n.tr(
                'Địa chỉ Máy chủ (HTTP / HTTPS)',
                'Server Origin URL (HTTP / HTTPS)',
                'サーバーURL (HTTP / HTTPS)',
              ),
              hintText: AppApiConfig.defaultServerOrigin,
              prefixIcon: const Icon(Icons.link_rounded),
            ),
          ),
          if (_reachable != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _reachable!
                    ? const Color(0xFFECFDF5)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _reachable!
                    ? widget.i18n.tr(
                        '✓ Kết nối máy chủ thành công! Đã lưu cấu hình.',
                        '✓ Server reachable! Configuration saved.',
                        '✓ サーバー接続成功！設定を保存しました。',
                      )
                    : widget.i18n.tr(
                        '⚠️ Chưa kết nối được tới địa chỉ này (Hãy kiểm tra điện thoại cùng mạng Wi-Fi hoặc tường lửa cổng 8088). Đã lưu địa chỉ.',
                        '⚠️ Could not reach server (Ensure phone is on same Wi-Fi or port 8088 is open). Saved URL.',
                        '⚠️ サーバーに応答がありません（同一Wi-Fi接続またはポート8088をご確認ください）。URLは保存されました。',
                      ),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _reachable!
                      ? const Color(0xFF047857)
                      : const Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _testing ? null : () => _testAndSave(closeOnSuccess: false),
                  icon: _testing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check_rounded, size: 17),
                  label: Text(
                    widget.i18n.tr(
                      'Kiểm tra kết nối',
                      'Test Connection',
                      '接続テスト',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed:
                      _testing ? null : () => _testAndSave(closeOnSuccess: true),
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: Text(
                    widget.i18n.tr(
                      'Lưu & Áp dụng',
                      'Save & Apply',
                      '保存して適用',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BiometricAppLockScreen extends StatelessWidget {
  final String appTitle;
  final VnDriveZBrandVariant brandVariant;
  final AppI18n i18n;
  final String? accountLabel;
  final VoidCallback onUnlock;
  final VoidCallback onLogout;

  const BiometricAppLockScreen({
    super.key,
    required this.appTitle,
    required this.brandVariant,
    required this.i18n,
    this.accountLabel,
    required this.onUnlock,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 380),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D0F172A),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VnDriveZBrandLogo(variant: brandVariant, size: 64),
                const SizedBox(height: 16),
                Text(
                  appTitle,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
                if (accountLabel != null && accountLabel!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    accountLabel!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  i18n.tr(
                    'Ứng dụng đang được khóa bảo mật. Vui lòng xác thực Vân tay / Face ID để tiếp tục.',
                    'App is locked for security. Verify Fingerprint / Face ID to continue.',
                    'セキュリティロック中です。指紋・Face IDで認証してください。',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onUnlock,
                    icon: const Icon(Icons.fingerprint_rounded, size: 20),
                    label: Text(i18n.t('biometricSignIn')),
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: onLogout,
                  icon: const Icon(Icons.logout_rounded, size: 17),
                  label: Text(i18n.t('logout')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
