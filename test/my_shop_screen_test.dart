import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/order.dart';
import 'package:moor_market/screens/auth/shop_setup_screen.dart';
import 'package:moor_market/screens/chat/chat_list_screen.dart';
import 'package:moor_market/screens/home/create_listing_screen.dart';
import 'package:moor_market/screens/home/my_listings_screen.dart';
import 'package:moor_market/screens/order/order_history_screen.dart';
import 'package:moor_market/screens/profile/my_shop_screen.dart';
import 'package:moor_market/screens/profile/shop_profile_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/utils/thai_format.dart';

void main() {
  final appState = AppState();
  late List<OrderModel> orders;

  setUp(() {
    orders = List.of(appState.orders);
    // One order this shop sold and still has to hand over.
    appState.orders[0] = orders[0].copyWith(
      sellerId: 'shop_01',
      status: OrderStatus.pending,
    );
    appState.signInVerifiedPhone('0800000001');
    final inquiry = appState.openShopInquiry('shop_01')!;
    appState.sendTextMessage(inquiry.id, 'มีสายชาร์จไหม');
    appState.signInVerifiedPhone('0800000011');
  });

  tearDown(() {
    appState.orders = orders;
    appState.conversations = [
      for (final chat in appState.conversations)
        if (chat.sellerId != 'shop_01') chat,
    ];
    appState.signInVerifiedPhone('0800000001');
  });

  Future<void> pumpHub(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MyShopScreen(clock: () => DateTime.utc(2026, 11, 23, 3)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inTile(String key, String text) =>
      find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

  testWidgets('shows status, waiting work and what is on file', (tester) async {
    await pumpHub(tester);
    expect(find.text('ร้านมือถือเจริญ'), findsOneWidget);
    expect(find.text('เปิดถึง 20:00'), findsOneWidget);
    expect(inTile('my-shop-chats', '1'), findsOneWidget);
    expect(inTile('my-shop-orders', '1'), findsOneWidget);
    expect(find.text('ทุกวัน 09:00 - 20:00'), findsOneWidget);
    expect(find.text('ถนนท่าแฉลบ จันทบุรี'), findsOneWidget);
    expect(find.text('เพิ่มรูปร้านให้ลูกค้าจำได้'), findsOneWidget);
  });

  testWidgets('every entry opens its screen', (tester) async {
    Future<void> opens(Finder entry, Type screen) async {
      await pumpHub(tester);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget, reason: '$screen');
      Navigator.of(tester.element(find.byType(screen))).pop();
      await tester.pumpAndSettle();
    }

    await opens(find.text('ดูหน้าร้าน'), ShopProfileScreen);
    await opens(find.text('แชทยังไม่อ่าน'), ChatListScreen);
    await opens(find.text('สินค้าของร้าน'), MyListingsScreen);
    await opens(find.text('ลงขายสินค้า'), CreateListingScreen);
    await opens(find.text('เวลาเปิดร้าน'), ShopSetupScreen);
  });

  testWidgets('waiting orders open on the sales side', (tester) async {
    await pumpHub(tester);
    await tester.tap(find.text('ออเดอร์รอนัดรับ'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderHistoryScreen), findsOneWidget);
    expect(
      tester
          .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
          .selected,
      {false},
    );
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
  });

  testWidgets('editing one part saves only that part', (tester) async {
    final before = appState.currentUser.shop!;
    addTearDown(() {
      appState.signInVerifiedPhone('0800000011');
      appState.updateShopProfile(before);
    });
    await pumpHub(tester);
    await tester.tap(find.text('ชื่อ รูป และคำอธิบาย'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ขั้นที่'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('shop-name')),
      'ร้านชื่อใหม่',
    );
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopSetupScreen), findsNothing);
    final after = appState.currentUser.shop!;
    expect(after.shopName, 'ร้านชื่อใหม่');
    expect(after.openingHours.days, before.openingHours.days);
    expect(after.locationLabel, before.locationLabel);
  });

  group('temporary closure', () {
    tearDown(() {
      appState.signInVerifiedPhone('0800000011');
      appState.setShopClosure(null);
    });

    testWidgets('closing until further notice, then reopening', (tester) async {
      await pumpHub(tester);
      await tester.tap(find.text('ปิดร้านชั่วคราว'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('ออเดอร์ที่รอนัดรับ 1 รายการ'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'ปิดร้าน'));
      await tester.pumpAndSettle();
      expect(appState.currentUser.shop!.closure!.reopensOn, isNull);
      expect(find.text('ปิดชั่วคราว'), findsOneWidget);
      expect(find.text('ร้านยังไม่ได้แจ้งวันเปิด'), findsOneWidget);

      await tester.tap(find.text('เปิดร้านเลย'));
      await tester.pumpAndSettle();
      expect(appState.currentUser.shop!.closure, isNull);
      expect(find.text('เปิดถึง 20:00'), findsOneWidget);
    });

    testWidgets('closing until a date suggests tomorrow', (tester) async {
      await pumpHub(tester);
      await tester.tap(find.text('ปิดร้านชั่วคราว'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('เปิดเองตามวันที่เลือก'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'ปิดร้าน'));
      await tester.pumpAndSettle();
      expect(
        appState.currentUser.shop!.closure!.reopensOn,
        DateTime.utc(2026, 11, 24),
      );
      expect(find.text('เปิดอีกครั้ง 24 พ.ย.'), findsOneWidget);
    });
  });

  testWidgets('sales summary adds up the chosen days', (tester) async {
    OrderModel sold(DateTime at) => orders[0].copyWith(
      sellerId: 'shop_01',
      status: OrderStatus.completed,
      completedAt: at,
    );
    final price = orders[0].totalPrice;
    appState.orders = [
      sold(DateTime.utc(2026, 11, 23, 2)),
      sold(DateTime.utc(2026, 11, 20, 2)),
    ];
    await pumpHub(tester);
    await tester.tap(find.text('สรุปยอดขาย'));
    await tester.pumpAndSettle();
    // The total, and the one product behind it.
    expect(find.text(formatBaht(price)), findsNWidgets(2));
    expect(find.text('1 ออเดอร์'), findsOneWidget);
    await tester.tap(find.text('7 วัน'));
    await tester.pumpAndSettle();
    expect(find.text(formatBaht(price * 2)), findsNWidgets(2));
    expect(find.text('2 ออเดอร์'), findsOneWidget);
    expect(find.text('ขายได้ 2 ครั้ง'), findsOneWidget);
  });

  testWidgets('a day without sales says so', (tester) async {
    appState.orders = [];
    await pumpHub(tester);
    await tester.tap(find.text('สรุปยอดขาย'));
    await tester.pumpAndSettle();
    expect(find.text('฿0'), findsOneWidget);
    expect(find.text('ยังไม่มีออเดอร์ที่สำเร็จในช่วงนี้'), findsOneWidget);
  });

  testWidgets('quick replies can be added, edited and deleted', (tester) async {
    addTearDown(() {
      appState.signInVerifiedPhone('0800000011');
      appState.saveQuickReplies([]);
    });
    await pumpHub(tester);
    await tester.tap(find.text('ข้อความตอบเร็ว'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('เพิ่มข้อความ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    expect(find.text('พิมพ์ข้อความก่อนบันทึก'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'มีของพร้อมส่งครับ');
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    expect(appState.currentUser.quickReplies, ['มีของพร้อมส่งครับ']);

    await tester.tap(find.text('มีของพร้อมส่งครับ'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'มีของครับ');
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    expect(appState.currentUser.quickReplies, ['มีของครับ']);

    await tester.tap(find.byTooltip('ลบข้อความ'));
    await tester.pumpAndSettle();
    expect(appState.currentUser.quickReplies, isEmpty);
    await tester.tap(find.text('เลิกทำ'));
    await tester.pumpAndSettle();
    expect(appState.currentUser.quickReplies, ['มีของครับ']);
  });
}
