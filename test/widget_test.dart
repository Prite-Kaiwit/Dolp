import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/constants/app_info.dart';
import 'package:moor_market/main.dart';
import 'package:moor_market/screens/auth/splash_onboarding_screen.dart';
import 'package:moor_market/screens/main_navigation_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/widgets/sea_motion.dart';

void main() {
  testWidgets('app opens with community branding', (WidgetTester tester) async {
    AppState().loginAsGuest();
    await tester.pumpWidget(const DolpApp());

    expect(find.bySemanticsLabel(appName), findsWidgets);
    // Guest browsing starts from the login screen, not the opening screen.
    expect(find.textContaining('Guest'), findsNothing);
    expect(find.text('ยินดีต้อนรับสู่ Dolp'), findsOneWidget);
    expect(find.text('เริ่มต้นใช้งาน / สมัครสมาชิก'), findsOneWidget);
    expect(find.text('เข้าสู่ระบบ'), findsOneWidget);
  });
  testWidgets('returning members skip onboarding on the first frame', (
    tester,
  ) async {
    final state = AppState();
    state.signInVerifiedPhone('0800000001');
    addTearDown(state.loginAsGuest);
    tester.view.physicalSize = const Size(1080, 2400);
    // Use the app's Thai glyph widths instead of the square test font.
    await tester.runAsync(() async {
      final font = FontLoader('Anuphan')
        ..addFont(rootBundle.load('assets/fonts/Anuphan-Regular.ttf'));
      await font.load();
    });
    addTearDown(tester.view.reset);
    final ready = Completer<bool>();
    await tester.pumpWidget(DolpApp(ready: ready.future));
    expect(find.byType(DolphinLoading), findsOneWidget);
    ready.complete(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(DolphinLoading), findsOneWidget);
    expect(find.byType(SplashOnboardingScreen), findsNothing);
    expect(find.byType(MainNavigationScreen), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(DolphinLoading), findsNothing);
  });
}
