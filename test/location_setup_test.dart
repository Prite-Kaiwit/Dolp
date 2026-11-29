import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/screens/auth/location_permission_screen.dart';
import 'package:moor_market/state/app_state.dart';

void main() {
  testWidgets('first-time area setup turns on area alerts', (tester) async {
    final appState = AppState();
    expect(
      appState.signInVerifiedPhone('0800000001'),
      PhoneSignInResult.signedIn,
    );
    addTearDown(appState.loginAsGuest);

    await tester.pumpWidget(
      const MaterialApp(home: LocationPermissionScreen()),
    );
    expect(find.byKey(const ValueKey('setup-area-alerts')), findsOneWidget);

    await tester.tap(find.text('3 กม.'));
    await tester.pump();
    final area = find.byWidgetPredicate((widget) => widget is RadioListTile);
    await tester.ensureVisible(area.first);
    await tester.tap(area.first);
    await tester.pump();
    final save = find.text('บันทึกพื้นที่');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final subscription = appState.areaAlertSubscriptionFor('user_01');
    expect(subscription.enabled, isTrue);
    expect(subscription.radiusKm, 3);
    expect(subscription.center.lat, appState.currentUser.homeLat);
  });
}
