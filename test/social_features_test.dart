import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/screens/chat/chat_room_screen.dart';
import 'package:moor_market/screens/profile/shop_profile_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/state/social.dart';

void main() {
  final state = AppState();
  late FakeFirebaseFirestore db;
  setUp(() {
    state.signInVerifiedPhone('0800000001');
    db = FakeFirebaseFirestore();
    Social.instance.bind(db, 'alice', state.currentUser.id);
  });
  tearDown(() => Social.instance.bind(db, null, 'guest_01'));

  test('follow, unfollow and account switch isolate subscriptions', () async {
    final service = Social.instance;
    await service.follow('shop_01', true);
    await pumpEventQueue();
    expect(service.shops, contains('shop_01'));
    final doc = db.doc('social/alice/followedShops/shop_01');
    expect((await doc.get()).data()!['userId'], state.currentUser.id);
    service.bind(db, 'bob', 'user_02');
    expect(service.shops, isEmpty);
    service.bind(db, 'alice', state.currentUser.id);
    await pumpEventQueue();
    expect(service.shops, contains('shop_01'));
    await service.follow('shop_01', false);
    expect((await doc.get()).exists, isFalse);
  });
  testWidgets('shop button follows then unfollows', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: ShopProfileScreen(shopUserId: 'shop_01')),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('ติดตามร้าน'));
    await t.pumpAndSettle();
    expect(find.text('กำลังติดตาม'), findsOneWidget);
    await t.tap(find.text('กำลังติดตาม'));
    await t.pumpAndSettle();
    expect(find.text('ติดตามร้าน'), findsOneWidget);
  });
  testWidgets(
    'typing expires, no draft is sent, and peer acknowledges exact message',
    (t) async {
      final room = state.openConversationForProduct('prod_1')!;
      final id = state.currentUser.id;
      final peer = room.sellerId;
      final path = 'conversations/${room.id}/activity';
      await t.pumpWidget(MaterialApp(home: ChatRoomScreen(conversation: room)));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'private draft');
      await t.pump();
      final mine = db.doc('$path/$id');
      expect((await mine.get()).data()!['typingAt'], isNotNull);
      expect(
        (await mine.get()).data().toString(),
        isNot(contains('private draft')),
      );
      await t.pump(const Duration(seconds: 5));
      expect((await mine.get()).data()!['typingAt'], isNull);
      await t.testTextInput.receiveAction(TextInputAction.send);
      await t.pumpAndSettle();
      final last = state.conversations
          .firstWhere((c) => c.id == room.id)
          .messages
          .last;
      expect(last.senderId, id);
      expect(find.text('อ่านแล้ว'), findsNothing);
      await db.doc('$path/$peer').set({
        'typingAt': DateTime.now(),
        'readId': last.id,
      });
      await t.pump();
      await t.pump();
      expect(find.text('กำลังพิมพ์…'), findsOneWidget);
      expect(find.text('อ่านแล้ว'), findsOneWidget);
      await t.pump(const Duration(seconds: 8));
      expect(find.text('กำลังพิมพ์…'), findsNothing);
      await t.pumpWidget(const SizedBox());
    },
  );
}
