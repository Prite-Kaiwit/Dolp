import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/screens/main_navigation_screen.dart';

void main() {
  late int exits;

  setUp(() {
    exits = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('back closes the map before it leaves the app', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ดูบนแผนที่'));
    await tester.pumpAndSettle();

    await back(tester);
    expect(find.text('ดูบนแผนที่'), findsOneWidget);
    expect(exits, 0);

    await back(tester);
    expect(exits, 1);
  });

  testWidgets('back on another tab returns to home as it was left', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ดูบนแผนที่'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('โปรไฟล์'));
    await tester.pumpAndSettle();
    expect(find.text('ดูเป็นรายการ'), findsNothing);

    await back(tester);
    expect(find.text('ดูเป็นรายการ'), findsOneWidget);
    expect(exits, 0);
  });
}
