import 'dart:async';
import 'package:flutter/material.dart';
import '../../auth/google_auth_service.dart';
import '../../auth/phone_auth_service.dart';
import '../../models/shop_profile.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'auth_navigation.dart';
import 'sign_up_screen.dart';

/// Sends an SMS code to [phone] and checks it. With [name] set this
/// registers a new account; without it, it signs in to an existing one.
/// With [google] set, the Google account picked on the login screen is
/// linked to this phone, and a phone without an account goes to sign-up.
class PhoneOtpScreen extends StatefulWidget {
  final String phone;
  final String? name;
  final AccountType accountType;
  final ShopProfile? shop;

  /// Photo picked for a new [shop], as a data URI.
  final String? shopPhoto;
  final GoogleAccount? google;

  const PhoneOtpScreen({
    super.key,
    required this.phone,
    this.name,
    this.accountType = AccountType.person,
    this.shop,
    this.shopPhoto,
    this.google,
  });

  bool get isRegistration => name != null;

  @override
  State<PhoneOtpScreen> createState() => _PhoneOtpScreenState();
}

class _PhoneOtpScreenState extends State<PhoneOtpScreen>
    with WidgetsBindingObserver {
  final List<TextEditingController> _otpControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  Timer? _countdownTimer;
  int _resendSeconds = 60;
  String? _otpError;
  PhoneCodeRequest? _request;
  bool _sending = false;

  /// Ends the wait for a code that is not going to come.
  Completer<PhoneCodeRequest>? _giveUp;
  Timer? _giveUpTimer;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sendCode();
  }

  /// Google may check the device on a page in the browser. Closed unfinished,
  /// it never answers, so do not wait long once the user is back here.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _sending) {
      _giveUpAfter(
        const Duration(seconds: 15),
        'ตรวจสอบไม่เสร็จ จึงยังไม่ได้ส่งรหัส กรุณากดส่งรหัสอีกครั้ง',
      );
    }
  }

  void _giveUpAfter(Duration wait, String message) {
    final giveUp = _giveUp;
    _giveUpTimer?.cancel();
    _giveUpTimer = Timer(wait, () {
      if (giveUp == null || giveUp.isCompleted) return;
      giveUp.completeError(PhoneAuthFailure(message));
    });
  }

  Future<void> _sendCode() async {
    setState(() {
      _sending = true;
      _otpError = null;
    });
    final giveUp = _giveUp = Completer<PhoneCodeRequest>();
    _giveUpAfter(
      const Duration(seconds: 90),
      'ส่งรหัสไม่สำเร็จ กรุณากดส่งรหัสอีกครั้ง',
    );
    try {
      final request = await Future.any([
        AppState().phoneAuth.sendCode(widget.phone),
        giveUp.future,
      ]);
      if (!mounted) return;
      setState(() {
        _request = request;
        _sending = false;
      });
      _startCountdown(notify: true);
      if (request.autoVerifiedUid != null) await _verifyCode();
    } on PhoneAuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _resendSeconds = 0;
        _otpError = error.message;
      });
    } finally {
      _giveUpTimer?.cancel();
    }
  }

  void _startCountdown({bool notify = false}) {
    _countdownTimer?.cancel();
    if (notify) {
      setState(() => _resendSeconds = 60);
    } else {
      _resendSeconds = 60;
    }
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendSeconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendSeconds = 0);
      } else if (mounted) {
        setState(() => _resendSeconds--);
      }
    });
  }

  void _resendCode() {
    if (_resendSeconds > 0 || _sending) return;
    _sendCode();
  }

  Future<void> _verifyCode() async {
    final request = _request;
    if (request == null || _verifying) return;
    final code = _otpControllers.map((controller) => controller.text).join();
    if (request.autoVerifiedUid == null && code.length != 6) {
      setState(() => _otpError = 'กรุณากรอกรหัส OTP ให้ครบ 6 หลัก');
      return;
    }
    setState(() {
      _verifying = true;
      _otpError = null;
    });
    final String authUid;
    try {
      authUid = await AppState().phoneAuth.verifyCode(request, code);
    } on PhoneAuthFailure catch (error) {
      if (mounted) {
        setState(() {
          _verifying = false;
          _otpError = error.message;
        });
      }
      return;
    }
    if (!mounted) return;

    final state = AppState();
    // Phone numbers are private: only now, signed in as this phone, can the
    // app read which account (if any) it belongs to.
    await state.reloadFromStore();
    if (!mounted) return;
    if (widget.isRegistration) {
      final registered = state.registerVerifiedPhone(
        name: widget.name!,
        phone: widget.phone,
        authUid: authUid,
        accountType: widget.accountType,
        shop: widget.shop,
      );
      if (!registered) {
        setState(() {
          _verifying = false;
          _otpError = 'เบอร์โทรนี้มีบัญชีแล้ว กรุณาเข้าสู่ระบบ';
        });
        return;
      }
      final photo = widget.shopPhoto;
      if (photo != null) {
        state.updateCurrentUserProfile(
          name: state.currentUser.name,
          avatarUrl: photo,
        );
      }
    } else {
      final google = widget.google;
      if (google != null) {
        try {
          await state.googleAuth.linkPending();
        } on PhoneAuthFailure catch (error) {
          // The phone is verified, so sign in anyway and say why Google
          // was not linked.
          if (mounted) showAuthMessage(context, error.message);
        }
        if (!mounted) return;
      }
      final result = state.signInVerifiedPhone(widget.phone, authUid: authUid);
      if (result == PhoneSignInResult.needsRegistration && google != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SignUpScreen(
              verifiedPhone: widget.phone,
              authUid: authUid,
              initialName: google.name,
              photoUrl: google.photoUrl,
            ),
          ),
        );
        return;
      }
      if (result != PhoneSignInResult.signedIn) {
        setState(() {
          _verifying = false;
          _otpError = state.lastLoginError;
        });
        return;
      }
    }

    openHomeAfterSignIn(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _giveUpTimer?.cancel();
    _countdownTimer?.cancel();
    for (final controller in _otpControllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ยืนยันเบอร์โทรศัพท์')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 16),
              const Icon(
                Icons.sms_outlined,
                size: 64,
                color: AppColors.oceanBlue,
              ),
              const SizedBox(height: 20),
              const Text(
                'กรอกรหัสยืนยัน 6 หลัก',
                style: TextStyle(
                  fontSize: AppFont.heading,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'ส่งรหัส OTP ไปยังเบอร์โทรศัพท์',
                style: TextStyle(
                  fontSize: AppFont.body,
                  color: AppColors.graySecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.phone,
                style: const TextStyle(
                  fontSize: AppFont.strong,
                  fontWeight: FontWeight.bold,
                  color: AppColors.oceanBlue,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _sending
                    ? 'กำลังส่งรหัส OTP...\n'
                          'ถ้ามีหน้าตรวจสอบเปิดขึ้นมา กรุณาทำให้เสร็จก่อน'
                    : _request == null
                    ? 'ยังไม่ได้ส่งรหัส'
                    : 'รหัสมีอายุ 5 นาที',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: AppFont.tiny,
                  color: AppColors.graySecondary,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(6, (index) {
                  return SizedBox(
                    width: 44,
                    height: 54,
                    child: TextField(
                      controller: _otpControllers[index],
                      focusNode: _focusNodes[index],
                      // No code can be right before one has been sent.
                      enabled: _request != null && !_sending,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 1,
                      style: const TextStyle(
                        fontSize: AppFont.heading,
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        // The theme's 18 px side padding leaves no room for
                        // the digit in a 44 px box.
                        contentPadding: EdgeInsets.zero,
                        filled: true,
                        fillColor: AppColors.grayBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.medium),
                        ),
                      ),
                      onChanged: (value) {
                        // A failed send stays on screen: typing cannot fix it.
                        if (_request != null) {
                          setState(() => _otpError = null);
                        }
                        if (value.isNotEmpty && index < 5) {
                          _focusNodes[index + 1].requestFocus();
                        } else if (value.isEmpty && index > 0) {
                          _focusNodes[index - 1].requestFocus();
                        }
                      },
                    ),
                  );
                }),
              ),
              if (_otpError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _otpError!,
                  style: const TextStyle(
                    color: AppColors.error,
                    fontSize: AppFont.tiny,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (!_sending)
                TextButton(
                  onPressed: _resendSeconds == 0 ? _resendCode : null,
                  child: Text(
                    _resendSeconds == 0
                        ? 'ส่งรหัสอีกครั้ง'
                        : 'ส่งรหัสอีกครั้งใน $_resendSeconds วินาที',
                  ),
                ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _request == null || _verifying
                      ? null
                      : _verifyCode,
                  child: _verifying
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Text(
                          widget.isRegistration
                              ? 'ยืนยันและสมัครสมาชิก'
                              : 'ยืนยันและเข้าสู่ระบบ',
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
