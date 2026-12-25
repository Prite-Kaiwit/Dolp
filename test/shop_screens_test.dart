import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/models/review.dart';
import 'package:moor_market/models/user.dart';
import 'package:moor_market/screens/auth/login_screen.dart';
import 'package:moor_market/screens/chat/chat_room_screen.dart';
import 'package:moor_market/screens/home/product_detail_screen.dart';
import 'package:moor_market/screens/order/order_status_screen.dart';
import 'package:moor_market/screens/profile/public_user_profile_screen.dart';
import 'package:moor_market/screens/profile/shop_profile_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/widgets/shop_product_tile.dart';
import 'package:moor_market/widgets/shop_visuals.dart';

void main() {
  final appState = AppState();
  // Monday 2026-11-23 10:00 Thai time (03:00 UTC); shop_01 is open 09:00-20:00.
  DateTime openClock() => DateTime.utc(2026, 11, 23, 3);
  // 00:00 Tuesday Thai time.
  DateTime closedClock() => DateTime.utc(2026, 11, 23, 17);

  setUp(() {
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
  });

  tearDown(() {
    appState.signInVerifiedPhone('0800000011');
    final shop = appState.currentUser.shop!;
    appState.updateShopProfile(shop.copyWith(shopName: 'ร้านมือถือเจริญ'));
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
  });

  Future<void> pumpStorefront(
    WidgetTester tester, {
    DateTime Function()? clock,
  }) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ShopProfileScreen(
          shopUserId: 'shop_01',
          clock: clock ?? openClock,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool awningIsOpen(WidgetTester tester) =>
      tester.widgetList<ShopAwning>(find.byType(ShopAwning)).first.open;

  testWidgets('storefront shows until when the shop is open, and its goods', (
    tester,
  ) async {
    await pumpStorefront(tester);
    expect(find.text('ร้านมือถือเจริญ'), findsWidgets);
    expect(find.text('เปิดถึง 20:00'), findsOneWidget);
    expect(find.text('เหลืออีก 10 ชม.'), findsOneWidget);
    expect(awningIsOpen(tester), isTrue);
    expect(find.text('ทักถามร้าน'), findsOneWidget);
    final active = appState.products.where(
      (p) => p.sellerId == 'shop_01' && p.status == ListingStatus.active,
    );
    expect(find.byType(ShopProductTile), findsNWidgets(active.length));
  });

  testWidgets('closed storefront says when it opens and takes messages', (
    tester,
  ) async {
    await pumpStorefront(tester, clock: closedClock);
    expect(find.text('จะเปิดวันนี้ 09:00'), findsOneWidget);
    expect(awningIsOpen(tester), isFalse);
    expect(find.text('ฝากข้อความถึงร้าน'), findsOneWidget);
    expect(find.text('ทักถามร้าน'), findsNothing);
  });

  testWidgets('weekly hours and the map open one at a time', (tester) async {
    await pumpStorefront(tester);
    expect(find.text('ตามเวลาที่ร้านแจ้ง'), findsNothing);
    await tester.tap(find.text('ทั้งสัปดาห์'));
    await tester.pumpAndSettle();
    expect(find.text('ทุกวัน'), findsOneWidget);
    expect(find.text('09:00 - 20:00'), findsOneWidget);
    expect(find.text('ตามเวลาที่ร้านแจ้ง'), findsOneWidget);

    await tester.tap(find.text('แผนที่ร้าน'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('ตามเวลาที่ร้านแจ้ง'), findsNothing);

    await tester.tap(find.text('แผนที่ร้าน'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsNothing);
  });

  testWidgets('storefront starts with four goods and shows the rest on tap', (
    tester,
  ) async {
    final original = appState.products;
    addTearDown(() => appState.products = original);
    final sample = original.firstWhere((p) => p.sellerId == 'shop_01');
    appState.products = [
      for (var i = 0; i < 6; i++)
        sample.copyWith(id: 'many_$i', title: 'ของชิ้นที่ $i'),
    ];
    await pumpStorefront(tester);
    expect(find.byType(ShopProductTile), findsNWidgets(4));
    await tester.tap(find.text('ดูสินค้าทั้งหมด 6 รายการ'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopProductTile), findsNWidgets(6));
    expect(find.textContaining('ดูสินค้าทั้งหมด'), findsNothing);
  });

  testWidgets('storefront starts with three reviews and shows all on tap', (
    tester,
  ) async {
    final original = appState.reviews;
    addTearDown(() => appState.reviews = original);
    appState.reviews = [
      for (var i = 0; i < 5; i++)
        ReviewModel(
          id: 'r$i',
          orderId: 'o$i',
          reviewerId: 'user_01',
          revieweeId: 'shop_01',
          rating: 5,
          tags: const [],
          comment: 'รีวิวที่ $i',
          createdAt: DateTime(2026, 11, 20 - i),
        ),
    ];
    await pumpStorefront(tester);
    expect(find.textContaining('รีวิวที่ '), findsNWidgets(3));
    await tester.tap(find.text('อ่านรีวิวทั้งหมด 5 รายการ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('รีวิวที่ '), findsNWidgets(5));
  });

  testWidgets('report and block sit in the menu', (tester) async {
    addTearDown(() => appState.unblockUser('shop_01'));
    await pumpStorefront(tester);
    expect(find.text('บล็อก'), findsNothing);
    await tester.tap(find.byTooltip('ตัวเลือกเพิ่มเติม'));
    await tester.pumpAndSettle();
    expect(find.text('รายงานผู้ใช้'), findsOneWidget);
    await tester.tap(find.text('บล็อก'));
    await tester.pumpAndSettle();
    expect(appState.hasBlocked('shop_01'), isTrue);
    expect(find.text('ทักถามร้าน'), findsNothing);

    await tester.tap(find.byTooltip('ตัวเลือกเพิ่มเติม'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ปลดบล็อก'));
    await tester.pumpAndSettle();
    expect(appState.hasBlocked('shop_01'), isFalse);
    expect(find.text('ทักถามร้าน'), findsOneWidget);
  });

  testWidgets('owners see their own storefront without customer actions', (
    tester,
  ) async {
    appState.signInVerifiedPhone('0800000011');
    await pumpStorefront(tester);
    expect(find.text('ทักถามร้าน'), findsNothing);
    expect(find.byTooltip('ตัวเลือกเพิ่มเติม'), findsNothing);
  });

  testWidgets('shop avatar uses the photo a shop picked, not the stock one', (
    tester,
  ) async {
    Future<void> pumpAvatar(String url) => tester.pumpWidget(
      MaterialApp(home: ShopAvatar(avatarUrl: url, size: 60, open: true)),
    );
    await pumpAvatar(kStockAvatarUrl);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.storefront_rounded), findsOneWidget);
    await pumpAvatar(
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('public profile redirects to storefront for shops', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PublicUserProfileScreen(userId: 'shop_01')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ShopProfileScreen), findsOneWidget);
  });

  testWidgets('product detail shows the shop badge and live shop name', (
    tester,
  ) async {
    final product = appState.products.firstWhere(
      (p) => p.sellerId == 'shop_01',
    );
    final storedName = product.sellerName;
    await tester.pumpWidget(
      MaterialApp(home: ProductDetailScreen(product: product)),
    );
    expect(find.text('ร้านค้า'), findsOneWidget);
    expect(find.text('ร้านมือถือเจริญ'), findsOneWidget);

    appState.signInVerifiedPhone('0800000011');
    final error = appState.updateShopProfile(
      appState.currentUser.shop!.copyWith(shopName: 'ร้านชื่อใหม่'),
    );
    expect(error, isNull);
    await tester.pump();
    expect(find.text('ร้านชื่อใหม่'), findsOneWidget);
    expect(product.sellerName, storedName);
  });

  testWidgets('order status shows the shop name for a shop seller', (
    tester,
  ) async {
    final index = appState.orders.indexWhere((o) => o.id == 'ORD-2026-0901');
    final original = appState.orders[index];
    final userIndex = appState.users.indexWhere((u) => u.id == 'shop_01');
    final originalUser = appState.users[userIndex];
    appState.users[userIndex] = originalUser.copyWith(name: 'เจ้าของส่วนตัว');
    addTearDown(() => appState.users[userIndex] = originalUser);
    final owner = appState.userById('shop_01')!;
    appState.orders[index] = original.copyWith(sellerId: 'shop_01');
    addTearDown(() => appState.orders[index] = original);

    await tester.pumpWidget(
      const MaterialApp(home: OrderStatusScreen(orderId: 'ORD-2026-0901')),
    );
    await tester.pumpAndSettle();
    expect(find.text('ผู้ขาย: ${owner.shop!.shopName}'), findsOneWidget);
    expect(owner.name, isNot(owner.shop!.shopName));
    expect(find.textContaining(owner.name), findsNothing);
  });

  testWidgets('shop inquiry chat hides product quick replies and meetup tips', (
    tester,
  ) async {
    final inquiry = appState.openShopInquiry('shop_01')!;
    await tester.pumpWidget(
      MaterialApp(home: ChatRoomScreen(conversation: inquiry)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ActionChip), findsNothing);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('รายงานผู้ใช้'), findsOneWidget);
    expect(find.text('คำแนะนำก่อนนัดรับ'), findsNothing);
  });

  testWidgets('guest tapping inquiry button lands on login', (tester) async {
    appState.loginAsGuest();
    await tester.pumpWidget(
      MaterialApp(
        home: ShopProfileScreen(shopUserId: 'shop_01', clock: openClock),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ทักถามร้าน'));
    await tester.tap(find.text('ทักถามร้าน'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('signed-in inquiry opens chat prefilled with default draft', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ShopProfileScreen(shopUserId: 'shop_01', clock: openClock),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ทักถามร้าน'));
    await tester.tap(find.text('ทักถามร้าน'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatRoomScreen), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'สวัสดีครับ สอบถามสินค้าหน่อยครับ');
  });
}
