import 'package:flutter/material.dart';
import '../../auth/phone_auth_service.dart';
import '../../constants/app_info.dart';
import '../../theme/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/google_mark.dart';
import '../../widgets/phone_number_field.dart';
import '../main_navigation_screen.dart';
import 'auth_navigation.dart';
import 'google_phone_screen.dart';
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
    // Whether the phone has an account is only known after its OTP: phone
    // numbers are private, so this device cannot look them up beforehand.
    final error = RegExp(r'^0\d{9}$').hasMatch(phone)
        ? null
        : 'กรุณากรอกเบอร์โทร 10 หลักขึ้นต้นด้วย 0';
    setState(() => _phoneError = error);
    if (error != null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PhoneOtpScreen(phone: phone)),
    );
  }

  bool _googleBusy = false;

  /// A Google account already linked to a phone signs straight in. On first
  /// use the phone is confirmed by OTP before Google is linked to it.
  Future<void> _signInWithGoogle() async {
    if (_googleBusy) return;
    setState(() => _googleBusy = true);
    final state = AppState();
    try {
      final account = await state.googleAuth.signIn();
      if (!mounted || account == null) return;
      final phone = account.localPhone;
      if (phone == null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GooglePhoneScreen(account: account),
          ),
        );
        return;
      }
      await state.reloadFromStore();
      if (!mounted) return;
      switch (state.signInVerifiedPhone(phone, authUid: account.authUid)) {
        case PhoneSignInResult.signedIn:
          openHomeAfterSignIn(context);
        case PhoneSignInResult.needsRegistration:
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SignUpScreen(
                verifiedPhone: phone,
                authUid: account.authUid,
                initialName: account.name,
                photoUrl: account.photoUrl,
              ),
            ),
          );
        case PhoneSignInResult.suspended:
          showAuthMessage(context, state.lastLoginError ?? 'บัญชีนี้ถูกระงับ');
          await state.phoneAuth.signOut();
      }
    } on PhoneAuthFailure catch (error) {
      if (mounted) showAuthMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  void _browseAsGuest() {
    AppState().loginAsGuest();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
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
              PhoneNumberField(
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
                      borderRadius: BorderRadius.circular(AppRadius.medium),
                    ),
                  ),
                  child: const Text(
                    'ขอรหัส OTP',
                    style: TextStyle(
                      fontSize: AppFont.strong,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const _OrDivider(),
              const SizedBox(height: 16),
              _GoogleButton(busy: _googleBusy, onPressed: _signInWithGoogle),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'ยังไม่มีบัญชี?',
                    style: TextStyle(
                      color: AppColors.graySecondary,
                      fontSize: AppFont.body,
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
                        fontSize: AppFont.body,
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
                    'ยังไม่อยากสมัคร? ดูของก่อนได้',
                    style: TextStyle(fontSize: AppFont.body),
                  ),
                ),
              ),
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
            borderRadius: BorderRadius.circular(AppRadius.large),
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
            fontSize: AppFont.title,
            fontWeight: FontWeight.bold,
            color: AppColors.deepNavy,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'เข้าสู่ระบบเพื่อซื้อ ขาย และแลกของ\nกับคนในละแวกบ้าน',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppFont.body,
            height: 1.5,
            color: AppColors.graySecondary,
          ),
        ),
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
            'หรือ',
            style: TextStyle(
              fontSize: AppFont.small,
              color: AppColors.graySecondary,
            ),
          ),
        ),
        Expanded(child: Divider(color: AppColors.grayLine, height: 1)),
      ],
    );
  }
}

class _GoogleButton extends StatelessWidget {
  final bool busy;
  final VoidCallback onPressed;

  const _GoogleButton({required this.busy, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.deepNavy,
          side: const BorderSide(color: AppColors.grayLine, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            else
              const GoogleMark(),
            const SizedBox(width: 12),
            const Text(
              'เข้าสู่ระบบด้วย Google',
              style: TextStyle(
                fontSize: AppFont.strong,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
