import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/order.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/models/shop_profile.dart';
import 'package:moor_market/models/user.dart';
import 'package:moor_market/screens/home/my_listings_screen.dart';
import 'package:moor_market/screens/home/product_detail_screen.dart';
import 'package:moor_market/screens/order/cart_screen.dart';
import 'package:moor_market/screens/order/order_history_screen.dart';
import 'package:moor_market/screens/order/order_status_screen.dart';
import 'package:moor_market/screens/profile/help_screen.dart';
import 'package:moor_market/screens/profile/my_shop_screen.dart';
import 'package:moor_market/screens/profile/profile_screen.dart';
import 'package:moor_market/screens/review_safety/report_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/widgets/order_progress.dart';

void main() {
  final appState = AppState();
  late List<ProductModel> products;
  late List<ProductModel> cart;
  late List<OrderModel> orders;
  late List<UserModel> users;

  setUp(() {
    products = List.of(appState.products);
    cart = List.of(appState.cartItems);
    orders = List.of(appState.orders);
    users = List.of(appState.users);
    appState.cartItems.clear();
    appState.signInVerifiedPhone('0800000001');
  });

  tearDown(() {
    appState.products = products;
    appState.cartItems = cart;
    appState.orders = orders;
    appState.users = users;
    appState.signInVerifiedPhone('0800000001');
  });

  ProductModel product(String id) =>
      appState.products.firstWhere((p) => p.id == id);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, String label) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      )
      .enabled;

  group('product detail', () {
    testWidgets('puts the description before the map', (tester) async {
      final item = product('prod_1');
      await pump(tester, ProductDetailScreen(product: item));
      expect(find.text(item.condition), findsOneWidget);
      expect(find.text('ดูของก่อนจ่ายเงินทุกครั้ง'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(item.description)).dy,
        lessThan(tester.getTopLeft(find.text('นัดรับ')).dy),
      );
    });

    testWidgets('reporting lives in the menu', (tester) async {
      await pump(tester, ProductDetailScreen(product: product('prod_1')));
      await tester.tap(find.byTooltip('ตัวเลือกเพิ่มเติม'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('รายงานประกาศนี้'));
      await tester.pumpAndSettle();
      expect(find.byType(ReportScreen), findsOneWidget);
    });

    testWidgets('a closed shop takes no orders but still takes questions', (
      tester,
    ) async {
      appState.signInVerifiedPhone('0800000011');
      appState.setShopClosure(const ShopClosure());
      appState.signInVerifiedPhone('0800000001');
      await pump(tester, ProductDetailScreen(product: product('prod_shop_01')));
      expect(find.textContaining('ร้านปิดชั่วคราว'), findsOneWidget);
      expect(enabled(tester, 'ขอนัดซื้อ'), isFalse);
      expect(enabled(tester, 'ใส่ตะกร้า'), isFalse);
      expect(enabled(tester, 'แชท'), isTrue);
    });

    testWidgets('the owner manages it instead of buying it', (tester) async {
      appState.signInVerifiedPhone('0800000011');
      await pump(tester, ProductDetailScreen(product: product('prod_shop_01')));
      expect(find.text('ขอนัดซื้อ'), findsNothing);
      await tester.tap(find.text('จัดการประกาศของฉัน'));
      await tester.pumpAndSettle();
      expect(find.byType(MyListingsScreen), findsOneWidget);
    });
  });

  group('order status', () {
    const id = 'ORD-2026-0901';
    void change(OrderModel Function(OrderModel) edit) {
      final index = appState.orders.indexWhere((o) => o.id == id);
      appState.orders[index] = edit(appState.orders[index]);
    }

    int step(WidgetTester tester) =>
        tester.widget<OrderProgress>(find.byType(OrderProgress)).current;

    testWidgets('opens with when and where to meet', (tester) async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      change((o) => o.copyWith(agreedTime: tomorrow));
      await pump(tester, const OrderStatusScreen(orderId: id));
      expect(find.text('นัดรับพรุ่งนี้'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\d\d:\d\d น\.$')), findsOneWidget);
      expect(find.text('แชทกับผู้ขาย'), findsOneWidget);
      expect(step(tester), 1);
    });

    testWidgets('asks what happened once the meeting is long past', (
      tester,
    ) async {
      final past = DateTime.now().subtract(const Duration(days: 3));
      change((o) => o.copyWith(agreedTime: past));
      await pump(tester, const OrderStatusScreen(orderId: id));
      expect(find.text('เลยเวลานัดแล้ว'), findsOneWidget);
      expect(find.textContaining('นัดใหม่ในแชท'), findsOneWidget);
      expect(find.text('ได้รับสินค้าแล้ว'), findsOneWidget);

      await pump(tester, const OrderHistoryScreen());
      expect(find.textContaining('เลยเวลานัด'), findsOneWidget);
    });

    testWidgets('running a little late is not overdue', (tester) async {
      final past = DateTime.now().subtract(const Duration(minutes: 30));
      change((o) => o.copyWith(agreedTime: past));
      await pump(tester, const OrderStatusScreen(orderId: id));
      expect(find.text('เลยเวลานัดแล้ว'), findsNothing);
    });

    testWidgets('waits for the buyer once the seller handed over', (
      tester,
    ) async {
      appState.signInVerifiedPhone('0800000002');
      await pump(tester, const OrderStatusScreen(orderId: id));
      await tester.tap(find.text('ยืนยันส่งมอบ'));
      await tester.pumpAndSettle();
      expect(find.text('ยืนยันส่งมอบ'), findsNothing);
      expect(find.text('ส่งมอบแล้ว รอผู้ซื้อยืนยันรับของ'), findsOneWidget);
      expect(step(tester), 2);
    });

    testWidgets('a finished order asks for a review', (tester) async {
      await pump(tester, const OrderStatusScreen(orderId: id));
      await tester.tap(find.text('ได้รับสินค้าแล้ว'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ยืนยัน'));
      await tester.pumpAndSettle();
      expect(find.text('ซื้อขายสำเร็จ'), findsOneWidget);
      expect(find.text('ให้คะแนน'), findsOneWidget);
      expect(find.text('ยกเลิกคำสั่งซื้อ'), findsNothing);
      expect(step(tester), 3);
    });

    testWidgets('a cancelled order says why and shows no progress', (
      tester,
    ) async {
      appState.cancelOrder(id, 'เปลี่ยนใจ');
      await pump(tester, const OrderStatusScreen(orderId: id));
      expect(find.text('ยกเลิกแล้ว'), findsOneWidget);
      expect(find.text('เปลี่ยนใจ'), findsOneWidget);
      expect(find.byType(OrderProgress), findsNothing);
      expect(find.text('ได้รับสินค้าแล้ว'), findsNothing);
    });
  });

  testWidgets('cart leaves goods that are gone out of its totals', (
    tester,
  ) async {
    appState.addToCart(product('prod_2'));
    appState.addToCart(product('prod_7'));
    await pump(tester, const CartScreen());
    expect(find.text('฿900'), findsNWidgets(2));

    final index = appState.products.indexWhere((p) => p.id == 'prod_7');
    final left = 900 - appState.products[index].price;
    appState.products[index] = appState.products[index].copyWith(
      status: ListingStatus.sold,
    );
    await pump(tester, const SizedBox());
    await pump(tester, const CartScreen());
    expect(find.text('฿900'), findsNothing);
    expect(find.text('฿${left.toInt()}'), findsNWidgets(3));
    expect(find.text('ไม่พร้อมขาย'), findsOneWidget);
    expect(enabled(tester, 'ตกลงซื้อกับผู้ขายนี้'), isFalse);
    expect(
      find.text('นำรายการที่ซื้อไม่ได้ออกก่อน จึงจะสั่งซื้อได้'),
      findsOneWidget,
    );
  });

  testWidgets('order history says when the next meeting is', (tester) async {
    final index = appState.orders.indexWhere((o) => o.id == 'ORD-2026-0901');
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    appState.orders[index] = appState.orders[index].copyWith(
      agreedTime: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 14, 30),
    );
    await pump(tester, const OrderHistoryScreen());
    expect(find.text('นัดรับพรุ่งนี้ 14:30 น.'), findsOneWidget);
    expect(find.textContaining('ORD-'), findsNothing);
  });

  testWidgets('my listings opens the listing, and draws no map per item', (
    tester,
  ) async {
    appState.signInVerifiedPhone('0800000011');
    await pump(tester, const MyListingsScreen());
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.textContaining('ถูกใจ'), findsNothing);
    await tester.tap(find.text(product('prod_shop_01').title));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsOneWidget);
  });

  group('profile', () {
    testWidgets('big tiles say what is waiting and open their lists', (
      tester,
    ) async {
      await pump(tester, const ProfileScreen());
      expect(find.text('รอนัดรับ 1'), findsOneWidget);
      await tester.tap(find.text('ซื้อขายของฉัน'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderHistoryScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(OrderHistoryScreen))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('ประกาศของฉัน'));
      await tester.pumpAndSettle();
      expect(find.byType(MyListingsScreen), findsOneWidget);
    });

    testWidgets('a shop gets its own page behind the awning', (tester) async {
      appState.signInVerifiedPhone('0800000011');
      await pump(tester, const ProfileScreen());
      expect(find.text('เปลี่ยนเป็นร้านค้า'), findsNothing);
      await tester.tap(find.text('ร้านของฉัน'));
      await tester.pumpAndSettle();
      expect(find.byType(MyShopScreen), findsOneWidget);
    });

    testWidgets('help answers questions and leads to the right place', (
      tester,
    ) async {
      await pump(tester, const ProfileScreen());
      await tester.tap(find.text('ช่วยเหลือ'));
      await tester.pumpAndSettle();
      expect(find.byType(HelpScreen), findsOneWidget);
      await tester.tap(find.text('มีปัญหากับการซื้อขาย'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('เปิดซื้อขายของฉัน'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderHistoryScreen), findsOneWidget);
    });

    testWidgets('help gives the team email, and copies it', (tester) async {
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await pump(tester, const HelpScreen(teamEmail: 'team@example.com'));
      await tester.tap(find.text('team@example.com'));
      await tester.pump();
      expect(copied, 'team@example.com');
      expect(find.text('คัดลอกอีเมลแล้ว'), findsOneWidget);
    });

    testWidgets('help offers no contact while there is no email', (
      tester,
    ) async {
      await pump(tester, const HelpScreen(teamEmail: ''));
      expect(find.text('ติดต่อทีมงาน'), findsNothing);
    });

    testWidgets('a guest sees a way in, not empty numbers', (tester) async {
      appState.loginAsGuest();
      await pump(tester, const ProfileScreen());
      expect(find.text('เข้าสู่ระบบ'), findsOneWidget);
      expect(find.textContaining('รีวิว'), findsNothing);
      expect(find.text('ออกจากระบบ'), findsNothing);
    });
  });
}
