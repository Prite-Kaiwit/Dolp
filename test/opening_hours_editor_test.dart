import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/shop_profile.dart';
import 'package:moor_market/widgets/opening_hours_editor.dart';

void main() {
  const normal = DayHours(openMinute: 9 * 60, closeMinute: 18 * 60);
  const short = DayHours(openMinute: 10 * 60, closeMinute: 15 * 60);
  late OpeningHours value;

  Future<void> pumpEditor(WidgetTester tester, OpeningHours initial) async {
    value = initial;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OpeningHoursEditor(
              initial: initial,
              onChanged: (hours) => value = hours,
            ),
          ),
        ),
      ),
    );
  }

  Finder byKey(String key) => find.byKey(ValueKey(key));

  /// Picks [hour] o'clock in the open time dialog.
  Future<void> pickHour(WidgetTester tester, int hour) async {
    await tester.tap(find.byTooltip('Switch to text input mode'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '$hour');
    await tester.enterText(find.byType(TextField).last, '00');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('a tapped day gets the normal hours; tapped again it closes', (
    tester,
  ) async {
    await pumpEditor(tester, const OpeningHours());
    await tester.tap(byKey('hours-day-1'));
    await tester.tap(byKey('hours-day-6'));
    await tester.pump();
    expect(value.days, {1: normal, 6: normal});
    await tester.tap(byKey('hours-day-1'));
    await tester.pump();
    expect(value.days, {6: normal});
  });

  testWidgets('changing the normal time leaves different days alone', (
    tester,
  ) async {
    await pumpEditor(
      tester,
      const OpeningHours(days: {1: normal, 2: normal, 7: short}),
    );
    expect(find.text('10:00'), findsOneWidget);
    await tester.tap(byKey('hours-normal-open'));
    await tester.pumpAndSettle();
    await pickHour(tester, 8);
    const early = DayHours(openMinute: 8 * 60, closeMinute: 18 * 60);
    expect(value.days, {1: early, 2: early, 7: short});
  });

  testWidgets('a day can get its own hours, and go back to normal', (
    tester,
  ) async {
    await pumpEditor(tester, const OpeningHours(days: {1: normal, 7: normal}));
    await tester.tap(byKey('hours-exception-add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('วันอาทิตย์'));
    await tester.pumpAndSettle();
    await tester.tap(byKey('hours-open-7'));
    await tester.pumpAndSettle();
    await pickHour(tester, 11);
    expect(value.days[1], normal);
    expect(
      value.days[7],
      const DayHours(openMinute: 11 * 60, closeMinute: 18 * 60),
    );
    await tester.tap(byKey('hours-exception-remove-7'));
    await tester.pump();
    expect(value.days, {1: normal, 7: normal});
  });

  testWidgets('closing past midnight is spelled out', (tester) async {
    await pumpEditor(
      tester,
      const OpeningHours(
        days: {5: DayHours(openMinute: 18 * 60, closeMinute: 60)},
      ),
    );
    expect(find.text('ปิด (วันถัดไป)'), findsOneWidget);
  });
}
