import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/order.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/models/shop_profile.dart';
import 'package:moor_market/models/user.dart';
import 'package:moor_market/persistence/firestore_persistence_store.dart';
import 'package:moor_market/constants/shop_limits.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/utils/sales_summary.dart';
import 'package:moor_market/utils/shop_hours.dart';
import 'package:moor_market/utils/thai_time.dart';

void main() {
  final appState = AppState();
  late List<ProductModel> products;
  late List<ProductModel> cart;
  late List<OrderModel> orders;
  late List<UserModel> users;

  const buyerPhone = '0800000001';
  const shopPhone = '0800000011';

  setUp(() {
    products = List.of(appState.products);
    cart = List.of(appState.cartItems);
    orders = List.of(appState.orders);
    users = List.of(appState.users);
    appState.cartItems.clear();
    appState.signInVerifiedPhone(shopPhone);
  });

  tearDown(() {
    appState.products = products;
    appState.cartItems = cart;
    appState.orders = orders;
    appState.users = users;
    appState.signInVerifiedPhone(buyerPhone);
  });

  ProductModel shopProduct() =>
      appState.products.firstWhere((p) => p.id == 'prod_shop_01');

  group('temporary closure', () {
    // Monday 23 November 2026, already Thai time.
    final monday = DateTime.utc(2026, 11, 23, 10);
    final hours = OpeningHours(
      days: {
        for (var day = 1; day <= 7; day++)
          day: const DayHours(openMinute: 9 * 60, closeMinute: 20 * 60),
      },
    );

    test('without a date it lasts until the owner reopens', () {
      const closure = ShopClosure();
      expect(closure.isActiveAt(monday), isTrue);
      expect(closure.isActiveAt(DateTime.utc(2030)), isTrue);
      final status = shopHoursStatus(hours, monday, closure: closure);
      expect(status.state, ShopOpenState.closed);
      expect(status.label, 'ปิดชั่วคราว');
      expect(status.detail, 'ร้านยังไม่ได้แจ้งวันเปิด');
    });

    test('with a date it ends by itself at midnight of that day', () {
      final closure = ShopClosure(reopensOn: DateTime.utc(2026, 11, 26));
      expect(closure.isActiveAt(DateTime.utc(2026, 11, 25, 23, 59)), isTrue);
      expect(closure.isActiveAt(DateTime.utc(2026, 11, 26)), isFalse);
      expect(
        shopHoursStatus(hours, monday, closure: closure).detail,
        'เปิดอีกครั้ง 26 พ.ย.',
      );
      expect(
        shopHoursStatus(
          hours,
          DateTime.utc(2026, 11, 26, 10),
          closure: closure,
        ).label,
        'เปิดถึง 20:00',
      );
    });

    test('survives saving, and older profiles read as not closed', () {
      final shop = appState.currentUser.shop!;
      expect(shop.closure, isNull);
      expect(shop.toJson().containsKey('closure'), isFalse);
      final closed = ShopProfile.fromJson(
        shop
            .copyWith(
              closure: ShopClosure(reopensOn: DateTime.utc(2026, 11, 26)),
            )
            .toJson(),
      );
      expect(closed.closure!.reopensOn, DateTime.utc(2026, 11, 26));
      final open = ShopProfile.fromJson(
        shop.copyWith(closure: const ShopClosure()).toJson(),
      );
      expect(open.closure, isNotNull);
      expect(open.closure!.reopensOn, isNull);
    });

    test('customers cannot order while closed, but can still ask', () {
      appState.signInVerifiedPhone(buyerPhone);
      expect(appState.addToCart(shopProduct()), isNull);
      appState.signInVerifiedPhone(shopPhone);
      expect(appState.setShopClosure(const ShopClosure()), isNull);

      appState.signInVerifiedPhone(buyerPhone);
      expect(
        appState.cartItemUnavailableReason(shopProduct()),
        'ร้านปิดชั่วคราว',
      );
      final result = appState.createOrderForSeller(
        'shop_01',
        paymentMethod: PaymentMethod.cashOnHandover,
      );
      expect(result.isSuccess, isFalse);
      expect(result.error, contains('ร้านปิดชั่วคราว'));
      expect(shopProduct().status, ListingStatus.active);

      appState.cartItems.clear();
      expect(appState.addToCart(shopProduct()), contains('ร้านปิดชั่วคราว'));
      expect(appState.openShopInquiry('shop_01'), isNotNull);

      appState.signInVerifiedPhone(shopPhone);
      expect(appState.setShopClosure(null), isNull);
      appState.signInVerifiedPhone(buyerPhone);
      expect(appState.addToCart(shopProduct()), isNull);
    });

    test('a closed shop is not listed as open now', () {
      final now = DateTime.utc(2026, 11, 23, 3);
      appState.setShopClosure(const ShopClosure());
      appState.signInVerifiedPhone(buyerPhone);
      final all = appState.shopsNearby(radiusKm: 50, now: now);
      final shop = all.firstWhere((n) => n.shop.id == 'shop_01');
      expect(shop.isOpenNow, isFalse);
      expect(
        appState
            .shopsNearby(radiusKm: 50, now: now, openNowOnly: true)
            .map((n) => n.shop.id),
        isNot(contains('shop_01')),
      );
    });

    test('editing the profile keeps the shop closed', () {
      appState.setShopClosure(const ShopClosure());
      final shop = appState.currentUser.shop!;
      appState.updateShopProfile(
        ShopProfile(
          shopName: 'ชื่อใหม่',
          categories: shop.categories,
          location: shop.location,
          locationLabel: shop.locationLabel,
          openingHours: shop.openingHours,
        ),
      );
      expect(appState.currentUser.shop!.shopName, 'ชื่อใหม่');
      expect(appState.currentUser.shop!.closure, isNotNull);
    });

    test('rejects a reopening day that is not in the future, and persons', () {
      final today = toThaiTime(DateTime.now());
      expect(
        appState.setShopClosure(ShopClosure(reopensOn: today)),
        'เลือกวันเปิดร้านตั้งแต่พรุ่งนี้เป็นต้นไป',
      );
      appState.signInVerifiedPhone(buyerPhone);
      expect(
        appState.setShopClosure(const ShopClosure()),
        'บัญชีนี้ไม่ใช่ร้านค้า',
      );
    });
  });

  group('sales summary', () {
    // 23 November 2026, 00:30 in Thailand is still the 22nd in UTC.
    final now = DateTime.utc(2026, 11, 22, 17, 30);

    OrderItemSnapshot item(
      String id,
      double price, [
      ListingType type = ListingType.sell,
    ]) => OrderItemSnapshot(
      productId: id,
      title: 'สินค้า $id',
      price: price,
      coverImage: null,
      listingType: type,
    );

    OrderModel sale(
      DateTime at,
      List<OrderItemSnapshot> items, {
      OrderStatus status = OrderStatus.completed,
      String seller = 'shop_01',
    }) => appState.orders.first.copyWith(
      sellerId: seller,
      items: items,
      totalPrice: items.fold<double>(0, (sum, i) => sum + i.price),
      status: status,
      completedAt: at,
    );

    test('counts completed sales inside the chosen Thai days', () {
      final list = [
        sale(DateTime.utc(2026, 11, 22, 17, 5), [item('a', 100)]),
        sale(DateTime.utc(2026, 11, 22, 16, 55), [item('a', 100)]),
        sale(DateTime.utc(2026, 11, 16, 17), [item('b', 250)]),
        sale(DateTime.utc(2026, 11, 16, 16, 59), [item('b', 250)]),
        sale(DateTime.utc(2026, 10, 24, 17), [item('c', 40)]),
        sale(DateTime.utc(2026, 10, 24, 16, 59), [item('c', 40)]),
      ];
      SalesSummary over(SalesPeriod period) =>
          summarizeSales(list, sellerId: 'shop_01', period: period, now: now);
      expect(over(SalesPeriod.today).revenue, 100);
      expect(over(SalesPeriod.today).orderCount, 1);
      expect(over(SalesPeriod.week).revenue, 450);
      expect(over(SalesPeriod.week).orderCount, 3);
      expect(over(SalesPeriod.month).revenue, 740);
      expect(over(SalesPeriod.month).orderCount, 5);
    });

    test('ignores other sellers and orders that did not complete', () {
      final summary = summarizeSales(
        [
          sale(now, [item('a', 100)], seller: 'user_02'),
          sale(now, [item('a', 100)], status: OrderStatus.pending),
          sale(now, [item('a', 100)], status: OrderStatus.cancelled),
          sale(now, [item('a', 100)], status: OrderStatus.disputed),
        ],
        sellerId: 'shop_01',
        period: SalesPeriod.month,
        now: now,
      );
      expect(summary.orderCount, 0);
      expect(summary.revenue, 0);
      expect(summary.bestSellers, isEmpty);
    });

    test('free goods count as handed over but bring in no money', () {
      final summary = summarizeSales(
        [
          sale(now, [
            item('a', 100),
            item('b', 650, ListingType.trade),
            item('c', 40, ListingType.donate),
          ]),
        ],
        sellerId: 'shop_01',
        period: SalesPeriod.today,
        now: now,
      );
      expect(summary.revenue, 750);
      expect(summary.itemCount, 3);
    });

    test('best sellers go by times sold, then by money', () {
      final summary = summarizeSales(
        [
          sale(now, [item('a', 10), item('b', 500)]),
          sale(now, [item('a', 10), item('c', 90)]),
        ],
        sellerId: 'shop_01',
        period: SalesPeriod.today,
        now: now,
      );
      expect(
        [
          for (final s in summary.bestSellers)
            (s.productId, s.count, s.revenue),
        ],
        [('a', 2, 20.0), ('b', 1, 500.0), ('c', 1, 90.0)],
      );
    });
  });

  group('quick replies', () {
    test('are trimmed, limited and kept on the account', () {
      expect(appState.saveQuickReplies(['  มีของครับ ', 'ส่งได้เลย']), isNull);
      expect(appState.currentUser.quickReplies, ['มีของครับ', 'ส่งได้เลย']);
      expect(appState.saveQuickReplies(['  ']), 'พิมพ์ข้อความก่อนบันทึก');
      expect(appState.saveQuickReplies(['ซ้ำ', 'ซ้ำ']), 'มีข้อความนี้อยู่แล้ว');
      expect(
        appState.saveQuickReplies(['ก' * (kMaxQuickReplyLength + 1)]),
        'ข้อความยาวเกิน $kMaxQuickReplyLength ตัวอักษร',
      );
      expect(
        appState.saveQuickReplies([
          for (var i = 0; i <= kMaxQuickReplies; i++) 'ข้อความ $i',
        ]),
        'ตั้งได้ไม่เกิน $kMaxQuickReplies ข้อความ',
      );
      expect(appState.currentUser.quickReplies, ['มีของครับ', 'ส่งได้เลย']);

      appState.signInVerifiedPhone(buyerPhone);
      expect(appState.saveQuickReplies(['x']), 'บัญชีนี้ไม่ใช่ร้านค้า');
    });

    test(
      'are stored with the private account, never on the public profile',
      () {
        appState.saveQuickReplies(['โอนมาที่เลขบัญชีนี้ได้เลย']);
        final user = appState.currentUser;
        final docs = FirestorePersistenceStore.documentsFromEnvelope({
          'users': [user.toJson()],
        });
        expect(
          docs['users']!.values.single.containsKey('quickReplies'),
          isFalse,
        );
        expect(docs['phoneAccounts']!.values.single['quickReplies'], [
          'โอนมาที่เลขบัญชีนี้ได้เลย',
        ]);
        expect(
          UserModel.fromJson(user.toJson()).quickReplies,
          user.quickReplies,
        );
      },
    );

    test('accounts without any write no extra field', () {
      final docs = FirestorePersistenceStore.documentsFromEnvelope({
        'users': [appState.currentUser.toJson()],
      });
      expect(
        docs['phoneAccounts']!.values.single.containsKey('quickReplies'),
        isFalse,
      );
    });
  });
}
