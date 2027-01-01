import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/widgets/like_button.dart';
import 'package:moor_market/widgets/sea_motion.dart';

void main() {
  testWidgets('likes sync across views and respect reduced motion', (
    tester,
  ) async {
    Widget views(bool reduced) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Row(
          children: [LikeButton('sample'), LikeButton('sample')],
        ),
      ),
    );
    await tester.pumpWidget(views(false));
    await tester.tap(find.byType(LikeButton).first);
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
    expect(find.byType(HeartBurst), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(LikeButton).last);
    await tester.pumpWidget(views(true));
    expect(find.byIcon(Icons.favorite_border_rounded), findsNWidgets(2));
    await tester.tap(find.byType(LikeButton).first);
    await tester.pump();
    expect(find.byType(HeartBurst), findsNothing);
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
  });
  testWidgets('cart flight and celebration release their overlays', (
    tester,
  ) async {
    final photo = GlobalKey(), cart = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SizedBox.square(key: photo, dimension: 120),
              SizedBox.square(key: cart, dimension: 40),
            ],
          ),
        ),
      ),
    );
    final context = cart.currentContext!;
    final before = find.byType(CustomPaint).evaluate().length;
    flyToCart(context, photo, cart, const Icon(Icons.sailing));
    celebrateDeal(context);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.sailing), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.sailing), findsNothing);
    expect(find.byType(CustomPaint), findsNWidgets(before));
  });
  testWidgets('startup shows the dolphin jump and respects reduced motion', (
    tester,
  ) async {
    Widget loader(bool reduced) => Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const DolphinLoading(),
      ),
    );
    await tester.pumpWidget(loader(false));
    String asset() =>
        (tester.widget<Image>(find.byType(Image)).image as AssetImage)
            .assetName;
    expect(asset(), 'assets/brand/dolphin_jump.gif');
    await tester.pumpWidget(loader(true));
    expect(asset(), 'assets/brand/dolphin_still.png');
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
