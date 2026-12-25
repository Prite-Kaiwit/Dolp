import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/models/report.dart';
import 'package:moor_market/screens/chat/chat_room_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/widgets/shop_badge.dart';

void main() {
  testWidgets('initialDraft pre-fills the message field without sending', (
    tester,
  ) async {
    final appState = AppState();
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
    final conversation = appState.openConversationForProduct('prod_1')!;
    final before = conversation.messages.length;
    await tester.pumpWidget(
      MaterialApp(
        home: ChatRoomScreen(
          conversation: conversation,
          initialDraft: 'ร่างข้อความ',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'ร่างข้อความ');
    expect(conversation.messages.length, before);
  });

  testWidgets(
    'shop inquiry room shows inquiry header, no meetup, keeps draft',
    (tester) async {
      final appState = AppState();
      appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
      final shop = appState.users.firstWhere((u) => u.phone == '0800000011');
      final conversation = appState.openShopInquiry(shop.id)!;
      await tester.pumpWidget(
        MaterialApp(
          home: ChatRoomScreen(
            conversation: conversation,
            initialDraft: 'ร่าง',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('สอบถามร้านค้า'), findsOneWidget);
      expect(find.text('ร้านมือถือเจริญ'), findsWidgets);
      expect(find.byType(ShopBadge), findsOneWidget);
      expect(find.text('นัดรับ'), findsNothing);
      expect(find.byKey(const ValueKey('share-exact-address')), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'ร่าง');
    },
  );

  testWidgets('reporting a shop from an inquiry room succeeds', (tester) async {
    final appState = AppState();
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
    final shop = appState.users.firstWhere((u) => u.phone == '0800000011');
    final conversation = appState.openShopInquiry(shop.id)!;
    expect(conversation.productId, isEmpty);
    final before = appState.reports.length;
    expect(
      appState.submitReport(
        reportedUserId: shop.id,
        reason: ReportReason.values.first,
        detail: 'ทดสอบรายงานร้านค้า',
        productId: conversation.productId,
      ),
      isNull,
    );
    expect(appState.reports.length, before + 1);
  });

  testWidgets('product chat still shows product strip and meetup button', (
    tester,
  ) async {
    final appState = AppState();
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
    final conversation = appState.openConversationForProduct('prod_1')!;
    await tester.pumpWidget(
      MaterialApp(home: ChatRoomScreen(conversation: conversation)),
    );
    await tester.pumpAndSettle();
    expect(find.text('สอบถามร้านค้า'), findsNothing);
    expect(find.text('นัดรับ'), findsOneWidget);
  });

  testWidgets(
    'meetup response and address sharing are visible to the correct side',
    (tester) async {
      final appState = AppState();
      appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
      appState.conversations.clear();
      appState.meetupAgreements.clear();
      final conversation = appState.openConversationForProduct('prod_1')!;
      expect(
        appState.proposeMeetup(
          conversationId: conversation.id,
          pickupType: PickupType.sellerHome,
          placeLabel: '',
          scheduledAt: DateTime.now().add(const Duration(days: 1)),
        ),
        isNull,
      );
      await tester.pumpWidget(
        MaterialApp(home: ChatRoomScreen(conversation: conversation)),
      );
      await tester.pumpAndSettle();
      expect(find.text('ตกลง'), findsNothing);
      expect(find.text('ขอเปลี่ยน'), findsNothing);
      expect(find.byKey(const ValueKey('share-exact-address')), findsNothing);

      appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
      await tester.pumpAndSettle();
      expect(find.text('ตกลง'), findsOneWidget);
      expect(find.text('ขอเปลี่ยน'), findsOneWidget);
      await tester.tap(find.text('ตกลง'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('share-exact-address')), findsOneWidget);

      appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('share-exact-address')), findsNothing);

      await tester.enterText(find.byType(TextField), 'x' * 900);
      await tester.pump();
      expect(find.text('เหลือ 100 ตัวอักษร'), findsOneWidget);
    },
  );

  group('quick replies', () {
    final appState = AppState();
    const buyerQuestion = 'สินค้านี้ยังอยู่ไหมครับ?';

    Future<void> pumpAs(WidgetTester tester, String phone) async {
      appState.signInVerifiedPhone('0800000001');
      final inquiry = appState.openShopInquiry('shop_01')!;
      appState.sendTextMessage(inquiry.id, 'สวัสดีครับ');
      appState.signInVerifiedPhone('0800000011');
      appState.saveQuickReplies(['แวะมาดูที่ร้านได้เลย']);
      appState.signInVerifiedPhone(phone);
      await tester.pumpWidget(
        MaterialApp(home: ChatRoomScreen(conversation: inquiry)),
      );
      await tester.pumpAndSettle();
    }

    tearDown(() {
      appState.signInVerifiedPhone('0800000011');
      appState.saveQuickReplies([]);
      appState.signInVerifiedPhone('0800000001');
    });

    testWidgets('the shop taps its own answer to send it', (tester) async {
      await pumpAs(tester, '0800000011');
      expect(find.text(buyerQuestion), findsNothing);
      await tester.tap(find.text('แวะมาดูที่ร้านได้เลย'));
      await tester.pumpAndSettle();
      final chat = appState.conversations.firstWhere(
        (c) => c.isShopInquiry && c.sellerId == 'shop_01',
      );
      expect(chat.messages.last.text, 'แวะมาดูที่ร้านได้เลย');
      expect(chat.messages.last.senderId, 'shop_01');
    });

    testWidgets('the customer never sees them', (tester) async {
      await pumpAs(tester, '0800000001');
      expect(find.byType(ActionChip), findsNothing);
    });

    testWidgets('buyers keep their questions in a product chat', (
      tester,
    ) async {
      appState.signInVerifiedPhone('0800000001');
      final chat = appState.openConversationForProduct('prod_shop_01')!;
      await tester.pumpWidget(
        MaterialApp(home: ChatRoomScreen(conversation: chat)),
      );
      await tester.pumpAndSettle();
      expect(find.text(buyerQuestion), findsOneWidget);
    });
  });

  group('unsending from the chat', () {
    final appState = AppState();
    late String id;

    setUp(() {
      appState.signInVerifiedPhone('0800000001');
      appState.conversations.clear();
      id = appState.openConversationForProduct('prod_1')!.id;
      appState.sendTextMessage(id, 'ส่งผิดห้อง');
    });
    tearDown(() => appState.setClockForTesting(DateTime.now));

    Future<void> openRoom(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChatRoomScreen(
            conversation: appState.conversations.firstWhere((c) => c.id == id),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('holding my message offers it, then only a trace is left', (
      tester,
    ) async {
      await openRoom(tester);
      await tester.longPress(find.text('ส่งผิดห้อง'));
      await tester.pumpAndSettle();
      expect(find.textContaining('อาจอ่านไปแล้ว'), findsOneWidget);
      await tester.tap(find.text('ยกเลิกข้อความ'));
      await tester.pumpAndSettle();
      expect(find.text('ส่งผิดห้อง'), findsNothing);
      expect(find.text('ยกเลิกข้อความแล้ว'), findsOneWidget);
      // Nothing more to do with what is left.
      await tester.longPress(find.text('ยกเลิกข้อความแล้ว'));
      await tester.pumpAndSettle();
      expect(find.text('ยกเลิกข้อความ'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('after the hour it says why not', (tester) async {
      appState.setClockForTesting(
        () => DateTime.now().add(const Duration(minutes: 61)),
      );
      await openRoom(tester);
      await tester.longPress(find.text('ส่งผิดห้อง'));
      await tester.pumpAndSettle();
      expect(find.text('ยกเลิกข้อความ'), findsNothing);
      expect(find.textContaining('1 ชั่วโมง'), findsOneWidget);
    });

    testWidgets('the other member cannot take it back', (tester) async {
      appState.signInVerifiedPhone('0800000002');
      await openRoom(tester);
      await tester.longPress(find.text('ส่งผิดห้อง'));
      await tester.pumpAndSettle();
      expect(find.text('ยกเลิกข้อความ'), findsNothing);
      expect(find.text('ส่งผิดห้อง'), findsOneWidget);
    });
  });
}
