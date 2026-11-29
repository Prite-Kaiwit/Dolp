import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../constants/app_info.dart';
import '../../theme/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/brand_logo.dart';
import '../main_navigation_screen.dart';
import 'location_permission_screen.dart';
import 'phone_otp_screen.dart';
import 'sign_up_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  String? _phoneError;

  void _requestOtp() {
    final phone = _phoneController.text.trim();
    String? error;
    if (!RegExp(r'^0\d{9}$').hasMatch(phone)) {
      error = 'กรุณากรอกเบอร์โทร 10 หลักขึ้นต้นด้วย 0';
    } else if (!AppState().isPhoneRegistered(phone)) {
      error = 'ยังไม่มีบัญชีสำหรับเบอร์นี้ กรุณาลงทะเบียนใหม่';
    }
    setState(() => _phoneError = error);
    if (error != null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PhoneOtpScreen(phone: phone)),
    );
  }

  /// Social sign-in is not part of v1; the buttons only say so.
  void _socialComingSoon(String provider) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'เข้าสู่ระบบด้วย $provider จะเปิดให้ใช้เร็วๆ นี้ '
            'ตอนนี้ใช้เบอร์โทรศัพท์ได้เลย',
          ),
        ),
      );
  }

  void _browseAsGuest() {
    AppState().loginAsGuest();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  /// Debug builds only: signs in to a seed account without an SMS code.
  void _debugLogin(String phone) {
    if (AppState().signInVerifiedPhone(phone) != PhoneSignInResult.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppState().lastLoginError ?? 'เข้าสู่ระบบไม่สำเร็จ'),
        ),
      );
      return;
    }
    final user = AppState().currentUser;
    final nextScreen =
        user.homeLat == null || user.homeLng == null || user.homeLabel.isEmpty
        ? const LocationPermissionScreen()
        : const MainNavigationScreen();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('เข้าสู่ระบบ')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Hero(),
              const SizedBox(height: 32),
              _PhoneField(
                controller: _phoneController,
                errorText: _phoneError,
                onChanged: (_) {
                  if (_phoneError != null) setState(() => _phoneError = null);
                },
                onSubmitted: (_) => _requestOtp(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _requestOtp,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'ขอรหัส OTP',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const _OrDivider(),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final (index, provider) in _SocialProvider.all.indexed)
                    ...[
                      if (index > 0) const SizedBox(width: 10),
                      Expanded(
                        child: _SocialButton(
                          provider: provider,
                          onPressed: () => _socialComingSoon(provider.name),
                        ),
                      ),
                    ],
                ],
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'ยังไม่มีบัญชี?',
                    style: TextStyle(
                      color: AppColors.graySecondary,
                      fontSize: 14,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SignUpScreen()),
                    ),
                    child: const Text(
                      'ลงทะเบียนใหม่',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              Center(
                child: TextButton(
                  onPressed: _browseAsGuest,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.graySecondary,
                    minimumSize: const Size(0, 44),
                  ),
                  child: const Text(
                    'ยังไม่อยากสมัคร? เข้าชมแบบ Guest',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 16),
                _DebugAccounts(onLogin: _debugLogin),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(88 * 0.22),
            boxShadow: [
              BoxShadow(
                color: AppColors.oceanBlue.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
                spreadRadius: -8,
              ),
            ],
          ),
          child: const BrandLogo(size: 88),
        ),
        const SizedBox(height: 20),
        const Text(
          'ยินดีต้อนรับสู่ $appName',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.deepNavy,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'เข้าสู่ระบบเพื่อซื้อ ขาย และแลกของ\nกับคนในละแวกบ้าน',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: AppColors.graySecondary,
          ),
        ),
      ],
    );
  }
}

class _PhoneField extends StatelessWidget {
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  const _PhoneField({
    required this.controller,
    required this.errorText,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'เบอร์โทรศัพท์',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: AppColors.deepNavy,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          maxLength: 10,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
            color: AppColors.deepNavy,
          ),
          decoration: InputDecoration(
            hintText: '08XXXXXXXX',
            counterText: '',
            errorText: errorText,
            errorMaxLines: 2,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            prefixIcon: const Icon(
              Icons.phone_outlined,
              color: AppColors.oceanBlue,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(color: AppColors.grayLine),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(
                color: AppColors.oceanBlue,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(color: AppColors.error),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(color: AppColors.error, width: 1.5),
            ),
          ),
        ),
        if (errorText == null) ...[
          const SizedBox(height: 8),
          const Text(
            'เราจะส่งรหัส OTP 6 หลักทาง SMS เพื่อยืนยันตัวตน',
            style: TextStyle(color: AppColors.graySecondary, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: AppColors.grayLine, height: 1)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'หรือเข้าสู่ระบบด้วย',
            style: TextStyle(fontSize: 13, color: AppColors.graySecondary),
          ),
        ),
        Expanded(child: Divider(color: AppColors.grayLine, height: 1)),
      ],
    );
  }
}

class _SocialProvider {
  final String name;
  final Widget icon;

  const _SocialProvider(this.name, this.icon);

  static const all = [
    _SocialProvider(
      'Facebook',
      Icon(Icons.facebook, color: Color(0xFF1877F2), size: 28),
    ),
    _SocialProvider('Google', _GoogleMark()),
    _SocialProvider('Apple', Icon(Icons.apple, color: Colors.black, size: 28)),
    _SocialProvider('LINE', _LineMark()),
  ];
}

class _SocialButton extends StatelessWidget {
  final _SocialProvider provider;
  final VoidCallback onPressed;

  const _SocialButton({required this.provider, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'เข้าสู่ระบบด้วย ${provider.name}',
      excludeSemantics: true,
      child: SizedBox(
        height: 52,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            backgroundColor: AppColors.white,
            side: const BorderSide(color: AppColors.grayLine, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: provider.icon,
        ),
      ),
    );
  }
}

/// A plain "G" in Google blue; the app ships no brand image assets.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'G',
      style: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: Color(0xFF4285F4),
        height: 1,
      ),
    );
  }
}

class _LineMark extends StatelessWidget {
  const _LineMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF06C755),
        borderRadius: BorderRadius.circular(7),
      ),
      child: const Text(
        'LINE',
        style: TextStyle(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

class _DebugAccounts extends StatelessWidget {
  final ValueChanged<String> onLogin;

  const _DebugAccounts({required this.onLogin});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.grayBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.grayLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.touch_app_rounded,
                size: 16,
                color: AppColors.oceanBlue,
              ),
              SizedBox(width: 6),
              Text(
                'บัญชีตัวอย่างสำหรับทดสอบ (Debug only):',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.deepNavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onLogin('0800000001'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    side: const BorderSide(color: AppColors.oceanBlue),
                  ),
                  child: const Text(
                    'สมาชิกตัวอย่าง',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onLogin('0800000009'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    side: const BorderSide(color: AppColors.successDark),
                    foregroundColor: AppColors.successDark,
                  ),
                  child: const Text(
                    'แอดมิน / Admin',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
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
