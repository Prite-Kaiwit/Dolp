import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/auth/phone_auth_service.dart';
import 'package:moor_market/screens/auth/phone_otp_screen.dart';
import 'package:moor_market/state/app_state.dart';

/// Sends codes only when told to, as while Google's check page is open.
class _PendingPhoneAuth extends LocalPhoneAuthService {
  final sends = <Completer<PhoneCodeRequest>>[];

  @override
  Future<PhoneCodeRequest> sendCode(String localPhone) {
    sends.add(Completer());
    return sends.last.future;
  }
}

void main() {
  final auth = _PendingPhoneAuth();
  AppState.configurePhoneAuth(auth);
  const phone = '0897654321';
  setUp(auth.sends.clear);

  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    const MaterialApp(
      home: PhoneOtpScreen(name: 'ผู้ใช้ทดสอบ', phone: phone),
    ),
  );
  TextField firstBox(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField).first);
  Finder resend() => find.text('ส่งรหัสอีกครั้ง');

  void leaveAndReturn(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  testWidgets('no code can be typed before one was sent', (tester) async {
    await open(tester);
    expect(firstBox(tester).enabled, isFalse);
    expect(find.textContaining('หน้าตรวจสอบ'), findsOneWidget);
    expect(find.textContaining('60 วินาที'), findsNothing);

    auth.sends.single.complete(PhoneCodeRequest(localPhone: phone));
    await tester.pump();
    await tester.pump();
    expect(firstBox(tester).enabled, isTrue);
    expect(find.textContaining('60 วินาที'), findsOneWidget);
  });

  testWidgets('leaving the check unfinished offers another try soon', (
    tester,
  ) async {
    await open(tester);
    leaveAndReturn(tester);
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(find.textContaining('ตรวจสอบไม่เสร็จ'), findsOneWidget);
    await tester.tap(resend());
    await tester.pump();
    expect(auth.sends, hasLength(2));
    auth.sends.last.complete(PhoneCodeRequest(localPhone: phone));
    await tester.pump();
    await tester.pump();
    expect(firstBox(tester).enabled, isTrue);
  });

  testWidgets('a check finished in time sends the code as usual', (
    tester,
  ) async {
    await open(tester);
    leaveAndReturn(tester);
    await tester.pump(const Duration(seconds: 5));
    auth.sends.single.complete(PhoneCodeRequest(localPhone: phone));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(find.textContaining('ตรวจสอบไม่เสร็จ'), findsNothing);
    expect(firstBox(tester).enabled, isTrue);
  });

  test('says that real SMS is off, however Firebase words it', () {
    for (final error in [
      FirebaseAuthException(code: 'billing-not-enabled'),
      // What Android really answers.
      FirebaseAuthException(
        code: 'unknown',
        message: 'An internal error has occurred. [ BILLING_NOT_ENABLED ]',
      ),
    ]) {
      expect(
        FirebasePhoneAuthService.failureFor(error).message,
        contains('เบอร์ทดสอบ'),
      );
    }
  });

  test('the device check is skipped in debug builds or for test numbers', () {
    expect(skipsDeviceCheck(phone, debug: true), isTrue);
    expect(skipsDeviceCheck(phone, debug: false), isFalse);
    expect(skipsDeviceCheck('0800000009', debug: false), isTrue);
  });
}
