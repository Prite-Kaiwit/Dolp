import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/main.dart';
import 'package:moor_market/screens/auth/login_screen.dart';
import 'package:moor_market/state/app_state.dart';

void ignoreOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.toString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

void main() {
  testWidgets('a docked keyboard stays open over the onboarding map', (
    tester,
  ) async {
    ignoreOverflow();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    AppState().loginAsGuest();
    await tester.pumpWidget(const DolpApp());
    await tester.pump(const Duration(seconds: 1));
    final login = find.text('เข้าสู่ระบบ (Login)');
    await tester.ensureVisible(login);
    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    final field = find.byType(TextField).first;
    await tester.tap(field);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    // A docked keyboard takes the bottom of the screen.
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.testTextInput.isVisible, isTrue, reason: 'keyboard closed');
    await tester.enterText(field, '0800000002');
    await tester.pump();
    expect(find.text('0800000002'), findsOneWidget);
  });
}

