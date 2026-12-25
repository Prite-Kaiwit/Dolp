import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/constants/app_info.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/screens/auth/login_screen.dart';
import 'package:moor_market/screens/home/home_feed_screen.dart';
import 'package:moor_market/screens/home/product_detail_screen.dart';
import 'package:moor_market/screens/home/search_filter_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/screens/profile/shop_profile_screen.dart';
import 'package:moor_market/utils/thai_format.dart';
import 'package:moor_market/widgets/order_status_badge.dart';
import 'package:moor_market/widgets/product_card.dart';
import 'package:moor_market/widgets/shop_front_card.dart';
import 'package:moor_market/widgets/shop_result_card.dart';

/// Tall enough for whole pages without scrolling, and wide enough for the
/// blocky font that tests use.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  final appState = AppState();

  setUp(() {
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
    appState.updateCurrentUserArea(
      latitude: kDefaultCenter.lat,
      longitude: kDefaultCenter.lng,
      label: 'อำเภอเมืองจันทบุรี',
    );
  });

  tearDown(() {
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
    appState.updateCurrentUserArea(
      latitude: kDefaultCenter.lat,
      longitude: kDefaultCenter.lng,
      label: 'อำเภอเมืองจันทบุรี',
    );
  });

  testWidgets('home shows the area, and distance is changed there', (
    tester,
  ) async {
    useTallScreen(tester);
    await tester.pumpWidget(const MaterialApp(home: HomeFeedScreen()));
    await tester.pumpAndSettle();
    expect(find.text('อำเภอเมืองจันทบุรี'), findsOneWidget);
    expect(find.text('ของในระยะ 5 กม.'), findsOneWidget);

    final before = find.byType(ProductCard).evaluate().length;
    await tester.tap(find.byKey(const ValueKey('home-area')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '1 กม.'));
    await tester.tap(find.text('อำเภอท่าใหม่'));
    await tester.pumpAndSettle();
    // Nothing changes until it is saved.
    expect(appState.currentUser.homeLabel, 'อำเภอเมืองจันทบุรี');
    await tester.tap(find.text('ใช้พื้นที่นี้'));
    await tester.pumpAndSettle();

    expect(find.text('ของในระยะ 1 กม.'), findsOneWidget);
    expect(find.text('อำเภอท่าใหม่'), findsOneWidget);
    expect(find.byType(ProductCard).evaluate().length, lessThan(before));
  });

  testWidgets('a guest can change the distance, and is offered to sign in', (
    tester,
  ) async {
    useTallScreen(tester);
    appState.loginAsGuest();
    await tester.pumpWidget(const MaterialApp(home: HomeFeedScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-area')));
    await tester.pumpAndSettle();
    expect(find.text('อำเภอท่าใหม่'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, '10 กม.'));
    await tester.tap(find.text('ใช้พื้นที่นี้'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ของในระยะ 10 กม.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-area')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('เข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('cards show price and distance, and tag only swaps and gifts', (
    tester,
  ) async {
    useTallScreen(tester);
    await tester.pumpWidget(const MaterialApp(home: HomeFeedScreen()));
    await tester.pumpAndSettle();
    for (final card in tester.widgetList<ProductCard>(
      find.byType(ProductCard),
    )) {
      final onCard = find.byWidget(card);
      final product = card.nearbyProduct.product;
      expect(
        find.descendant(
          of: onCard,
          matching: find.text(
            product.type == ListingType.donate
                ? 'ฟรี'
                : formatBaht(product.price),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: onCard, matching: find.byType(ListingTypeBadge)),
        product.type == ListingType.sell ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('empty nearby state can expand radius to its next option', (
    tester,
  ) async {
    appState.updateCurrentUserArea(
      latitude: 20,
      longitude: 120,
      label: 'พื้นที่ทดสอบ',
    );
    await tester.pumpWidget(const MaterialApp(home: HomeFeedScreen()));
    await tester.pumpAndSettle();

    expect(find.text('ยังไม่มีสินค้าในรัศมี 5 กม.'), findsOneWidget);
    await tester.ensureVisible(find.text('ขยายรัศมี'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ขยายรัศมี'));
    await tester.pumpAndSettle();

    expect(find.text('ไม่มีสินค้าในพื้นที่นี้'), findsOneWidget);
    expect(find.text('ของในระยะ 10 กม.'), findsOneWidget);
  });

  testWidgets('search has one filter button and one row of choices', (
    tester,
  ) async {
    useTallScreen(tester);
    await tester.pumpWidget(const MaterialApp(home: SearchFilterScreen()));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
    expect(find.text('ทั้งหมด'), findsNothing);
    await tester.tap(find.text('ทุกหมวด'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('หนังสือ').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<ProductCard>(find.byType(ProductCard))
          .map((card) => card.nearbyProduct.product.category)
          .toSet(),
      {'หนังสือ'},
    );
  });

  testWidgets('clearing filters restores nearby defaults', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SearchFilterScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'ขาย'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ล้างตัวกรองทั้งหมด'));
    await tester.pumpAndSettle();

    expect(tester.widget<Slider>(find.byType(Slider)).value, kDefaultRadiusKm);
    expect(
      tester.widget<RangeSlider>(find.byType(RangeSlider)).values,
      const RangeValues(0, 1000000),
    );
    expect(
      tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .singleWhere(
            (chip) =>
                chip.label is Text && (chip.label as Text).data == 'ทั้งหมด',
          )
          .selected,
      isTrue,
    );
    await tester.tap(find.text('ใช้ตัวกรองนี้'));
    await tester.pumpAndSettle();
    expect(find.text('ใกล้สุด'), findsOneWidget);
  });

  testWidgets('donate listings remain when price minimum is above zero', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SearchFilterScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'ส่งต่อฟรี'));
    await tester.pumpAndSettle();

    final rangeSlider = find.byType(RangeSlider);
    await tester.ensureVisible(rangeSlider);
    final sliderRect = tester.getRect(rangeSlider);
    await tester.dragFrom(
      Offset(sliderRect.left + 12, sliderRect.center.dy),
      const Offset(30, 0),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<RangeSlider>(rangeSlider).values.start,
      greaterThan(0),
    );

    await tester.tap(find.text('ใช้ตัวกรองนี้'));
    await tester.pumpAndSettle();
    expect(find.text('เสื้อคลุมสีขาว ไซส์ M (ส่งต่อฟรี)'), findsOneWidget);
  });

  Future<void> openShopsMode(
    WidgetTester tester, {
    DateTime Function()? clock,
  }) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      MaterialApp(home: SearchFilterScreen(clock: clock)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search-tab-shops')));
    await tester.pumpAndSettle();
  }

  testWidgets('shops mode finds shop by listing query', (tester) async {
    await openShopsMode(tester);
    await tester.enterText(find.byType(TextField).first, 'สายชาร์จ');
    await tester.pumpAndSettle();

    expect(find.text('ร้านมือถือเจริญ'), findsOneWidget);
    expect(find.text('ทักถามร้าน'), findsWidgets);
  });

  testWidgets('open-now chip hides closed shops on Sunday night', (
    tester,
  ) async {
    await openShopsMode(tester, clock: () => DateTime.utc(2026, 11, 22, 14));
    expect(find.text('ร้านมือถือเจริญ'), findsOneWidget);
    await tester.tap(find.text('เปิดอยู่ตอนนี้'));
    await tester.pumpAndSettle();

    expect(find.text('ร้านมือถือเจริญ'), findsNothing);
    expect(find.text('เครื่องเขียนสมใจ'), findsNothing);
  });

  testWidgets('open-now chip shows both shops on Monday morning', (
    tester,
  ) async {
    await openShopsMode(tester, clock: () => DateTime.utc(2026, 11, 23, 3));
    await tester.tap(find.text('เปิดอยู่ตอนนี้'));
    await tester.pumpAndSettle();

    expect(find.text('ร้านมือถือเจริญ'), findsOneWidget);
    expect(find.text('เครื่องเขียนสมใจ'), findsOneWidget);
    expect(find.text('เปิดถึง 20:00'), findsOneWidget);
    expect(find.text('เปิดถึง 18:00'), findsOneWidget);
  });

  testWidgets('tabs count results and hidden closed shops can be shown', (
    tester,
  ) async {
    // Sunday 21:00 in Thailand: both seed shops are closed.
    await openShopsMode(tester, clock: () => DateTime.utc(2026, 11, 22, 14));
    expect(find.text('ร้านค้า 2'), findsOneWidget);
    expect(find.text('เปิดพรุ่งนี้ 09:00'), findsOneWidget);
    await tester.tap(find.text('เปิดอยู่ตอนนี้'));
    await tester.pumpAndSettle();
    expect(find.text('ร้านค้า 0'), findsOneWidget);
    expect(
      find.text('ตอนนี้ไม่มีร้านเปิด ซ่อนร้านที่ปิดอยู่ 2 ร้าน'),
      findsOneWidget,
    );
    await tester.tap(find.text('แสดง'));
    await tester.pumpAndSettle();
    expect(find.text('ร้านค้า 2'), findsOneWidget);
    expect(find.textContaining('ซ่อนร้านที่ปิดอยู่'), findsNothing);
  });

  testWidgets('shop results show matching goods, or offer to ask for them', (
    tester,
  ) async {
    await openShopsMode(tester, clock: () => DateTime.utc(2026, 11, 23, 3));
    await tester.enterText(find.byType(TextField).first, 'usb-c');
    await tester.pumpAndSettle();
    expect(find.text('สายชาร์จ USB-C ยาว 1 เมตร'), findsOneWidget);
    expect(find.text('ทักถามร้าน'), findsOneWidget);

    // Only the shop's description mentions this; nothing is listed.
    await tester.enterText(find.byType(TextField).first, 'หนังสือเรียน');
    await tester.pumpAndSettle();
    expect(find.text('เครื่องเขียนสมใจ'), findsOneWidget);
    expect(find.text('ถามร้านว่ามีหนังสือเรียนไหม'), findsOneWidget);
    await tester.tap(find.text('ถามร้านว่ามีหนังสือเรียนไหม'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'สวัสดีครับ มี หนังสือเรียน ไหมครับ',
    );
  });

  testWidgets('shops can be narrowed by category and distance', (tester) async {
    await openShopsMode(tester, clock: () => DateTime.utc(2026, 11, 23, 3));
    await tester.tap(find.text('ทุกหมวด'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('อุปกรณ์และเครื่องเขียน').last);
    await tester.pumpAndSettle();
    expect(find.text('ร้านมือถือเจริญ'), findsNothing);
    expect(find.text('เครื่องเขียนสมใจ'), findsOneWidget);

    await tester.tap(find.text('5 กม.'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10 กม.').last);
    await tester.pumpAndSettle();
    expect(find.text('10 กม.'), findsOneWidget);
  });

  testWidgets('the search text can be cleared', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SearchFilterScreen()));
    await tester.pumpAndSettle();
    expect(find.byTooltip('ล้างคำค้นหา'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'usb-c');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ล้างคำค้นหา'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  group('home row of open shops', () {
    Future<void> pumpHome(WidgetTester tester, DateTime now) async {
      useTallScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: HomeFeedScreen(clock: () => now)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('lists shops open now, nearest first', (tester) async {
      await pumpHome(tester, DateTime.utc(2026, 11, 23, 10, 30));
      expect(find.text('ร้านที่เปิดอยู่ตอนนี้'), findsOneWidget);
      final cards = tester
          .widgetList<ShopStripItem>(find.byType(ShopStripItem))
          .toList();
      expect(cards, hasLength(2));
      expect(find.text('เปิดถึง 18:00 ใกล้ปิด'), findsOneWidget);
    });

    testWidgets('disappears when every shop is closed', (tester) async {
      await pumpHome(tester, DateTime.utc(2026, 11, 22, 14));
      expect(find.text('ร้านที่เปิดอยู่ตอนนี้'), findsNothing);
      expect(find.byType(ShopStripItem), findsNothing);
    });

    testWidgets('opens a storefront, and see-all opens the shop search', (
      tester,
    ) async {
      await pumpHome(tester, DateTime.utc(2026, 11, 23, 3));
      await tester.tap(find.text('ร้านมือถือเจริญ').first);
      await tester.pumpAndSettle();
      expect(find.byType(ShopProfileScreen), findsOneWidget);

      Navigator.of(tester.element(find.byType(ShopProfileScreen))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('ดูทั้งหมด'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopResultCard), findsNWidgets(2));
      expect(
        tester
            .widget<FilterChip>(
              find.widgetWithText(FilterChip, 'เปิดอยู่ตอนนี้'),
            )
            .selected,
        isTrue,
      );
    });
  });

  testWidgets('items mode shops-only chip hides person listings', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SearchFilterScreen()));
    await tester.pumpAndSettle();
    bool isShopSeller(ProductCard c) =>
        appState.userById(c.nearbyProduct.product.sellerId)?.isShop ?? false;
    List<ProductCard> cards() =>
        tester.widgetList<ProductCard>(find.byType(ProductCard)).toList();

    await tester.tap(find.text('ผู้ขายทุกแบบ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('เฉพาะบุคคล'));
    await tester.pumpAndSettle();
    expect(cards(), isNotEmpty);
    expect(cards().any(isShopSeller), isFalse);

    await tester.tap(find.text('เฉพาะบุคคล'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('เฉพาะร้านค้า'));
    await tester.pumpAndSettle();
    expect(cards(), isNotEmpty);
    expect(cards().every(isShopSeller), isTrue);
  });

  testWidgets('guest asking a shop is sent to login without a chat', (
    tester,
  ) async {
    appState.loginAsGuest();
    final before = appState.conversations.length;
    await openShopsMode(tester);
    await tester.tap(find.text('ทักถามร้าน').first);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(appState.conversations.length, before);
  });

  testWidgets('shops mode does not overflow at narrow width', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.0)),
          child: child!,
        ),
        home: const SearchFilterScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('search-tab-shops')));
    await tester.pumpAndSettle();
    expect(find.text('ทักถามร้าน'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search defaults to nearest order and detail omits exact coords',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SearchFilterScreen()));
      await tester.pumpAndSettle();

      final visibleCards = tester
          .widgetList<ProductCard>(find.byType(ProductCard))
          .toList();
      expect(visibleCards.length, greaterThan(1));
      for (var index = 1; index < visibleCards.length; index++) {
        expect(
          visibleCards[index - 1].nearbyProduct.distanceKm,
          lessThanOrEqualTo(visibleCards[index].nearbyProduct.distanceKm),
        );
      }

      appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
      final exact = appState.getExactLocationFor('prod_1', 'user_02')!;
      final product = appState.products.firstWhere(
        (item) => item.id == 'prod_1',
      );
      await tester.pumpWidget(
        MaterialApp(home: ProductDetailScreen(product: product)),
      );
      await tester.pump();

      expect(find.textContaining(exact.exactLat.toString()), findsNothing);
      expect(find.textContaining(exact.exactLng.toString()), findsNothing);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    },
  );
}
