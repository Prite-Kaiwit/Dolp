import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/screens/home/home_feed_screen.dart';
import 'package:moor_market/screens/home/product_detail_screen.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/widgets/product_image.dart';
import 'package:moor_market/widgets/product_card.dart';
import 'package:moor_market/state/app_state.dart';

void main() {
  final state = AppState();
  Future<void> home(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: HomeFeedScreen()));
    await tester.pumpAndSettle();
  }

  final card = find.byType(ProductCard).first;
  final photo = find
      .descendant(of: card, matching: find.byType(ProductImage))
      .first;
  testWidgets('product photo keeps its Hero tag when opened', (tester) async {
    await home(tester);
    final tag = tester
        .widget<Hero>(find.ancestor(of: photo, matching: find.byType(Hero)))
        .tag;
    await tester.tap(photo);
    // Let Flutter rule out a second tap before the navigation animation.
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Hero && w.tag == tag),
      findsOneWidget,
    );
  });
  testWidgets(
    'double tap likes once and sends light feedback without opening',
    (tester) async {
      await home(tester);
      final events = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            events.add(call.arguments);
          }
          return null;
        },
      );
      for (var i = 0; i < 2; i++) {
        await tester.tap(photo);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tap(photo);
        await tester.pumpAndSettle();
        expect(find.byType(ProductDetailScreen), findsNothing);
        expect(
          find.descendant(of: card, matching: find.byTooltip('เลิกถูกใจ')),
          findsOneWidget,
        );
      }
      expect(events, contains('HapticFeedbackType.lightImpact'));
      await tester.tap(find.byTooltip('เลิกถูกใจ').first);
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'favorites can filter sold items and never expose hidden listings',
    (tester) async {
      await home(tester);
      final item = tester.widget<ProductCard>(card).product;
      final index = state.products.indexOf(item);
      addTearDown(() => state.products[index] = item);
      await tester.tap(
        find.descendant(of: card, matching: find.byTooltip('ถูกใจ')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('รายการโปรด'));
      await tester.pumpAndSettle();
      expect(find.text(item.title), findsOneWidget);
      await tester.tap(find.text('ขายแล้ว'));
      await tester.pumpAndSettle();
      expect(find.text(item.title), findsNothing);
      state.products[index] = item.copyWith(status: ListingStatus.sold);
      state.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text(item.title), findsOneWidget);
      state.products[index] = item.copyWith(status: ListingStatus.hidden);
      state.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text(item.title), findsNothing);
    },
  );
  testWidgets('pull shows refresh prompt and releases on short feeds', (
    tester,
  ) async {
    await home(tester);
    final gesture = await tester.startGesture(const Offset(220, 320));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 360));
    await tester.pump();
    expect(find.text('ปล่อยเพื่อรีเฟรช'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('ปล่อยเพื่อรีเฟรช'), findsNothing);
  });
}
