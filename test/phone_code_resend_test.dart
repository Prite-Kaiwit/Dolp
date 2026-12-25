import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/auth/phone_auth_service.dart';

/// Answers like Firebase on Android: a number asked for again within a
/// minute gets no new code and no answer, unless the resend token of the
/// earlier code comes with it.
class _FakeAuth implements FirebaseAuth {
  final sentTo = <String, int>{};
  final timeouts = <PhoneCodeAutoRetrievalTimeout>[];

  @override
  Future<void> setSettings({
    bool appVerificationDisabledForTesting = false,
    String? userAccessGroup,
    String? phoneNumber,
    String? smsCode,
    bool? forceRecaptchaFlow,
    bool? migrateCurrentUser,
  }) async {}

  @override
  Future<void> verifyPhoneNumber({
    String? phoneNumber,
    PhoneMultiFactorInfo? multiFactorInfo,
    required PhoneVerificationCompleted verificationCompleted,
    required PhoneVerificationFailed verificationFailed,
    required PhoneCodeSent codeSent,
    required PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout,
    String? autoRetrievedSmsCodeForTesting,
    Duration timeout = const Duration(seconds: 30),
    int? forceResendingToken,
    MultiFactorSession? multiFactorSession,
  }) async {
    timeouts.add(codeAutoRetrievalTimeout);
    final earlier = sentTo[phoneNumber];
    if (earlier != null && forceResendingToken != earlier) return;
    final token = sentTo[phoneNumber!] = (earlier ?? 100) + 1;
    codeSent('$phoneNumber/$token', token);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const wait = Duration(seconds: 1);

  test('the same number can ask for a code again at once', () async {
    final service = FirebasePhoneAuthService(_FakeAuth());
    final first = await service.sendCode('0812345678').timeout(wait);
    // Another number in between does not lose the first one's token.
    await service.sendCode('0812345679').timeout(wait);
    final second = await service.sendCode('0812345678').timeout(wait);
    final third = await service.sendCode('0812345678').timeout(wait);
    expect(
      {first.verificationId, second.verificationId, third.verificationId},
      hasLength(3),
      reason: 'each request brings its own new code',
    );
  });

  test('a code sent before the app restarted can still be typed in', () async {
    final auth = _FakeAuth()..sentTo[toThaiE164('0812345678')] = 7;
    final pending = FirebasePhoneAuthService(auth).sendCode('0812345678');
    await Future<void>.delayed(Duration.zero);
    auth.timeouts.single('earlier-code');
    expect((await pending.timeout(wait)).verificationId, 'earlier-code');
  });
}
