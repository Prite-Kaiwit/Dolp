import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/widgets/like_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'two clients receive likes and unlikes, switching accounts isolates data',
    () async {
      final db = FakeFirebaseFirestore();
      SharedPreferences.setMockInitialValues({});
      final a = Favorites(), b = Favorites();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      for (final client in [a, b]) {
        await client.initialize();
        client.bind(db, 'alice', 'profile1');
      }
      await a.setLiked('p1', true);
      await pumpEventQueue();
      expect(b.contains('p1'), isTrue);
      expect((await db.doc('favorites/alice/items/p1').get()).data()!.keys, [
        'likedAt',
      ]);
      b.bind(db, 'bob', 'profile2');
      expect(b.contains('p1'), isFalse);
      await b.setLiked('p2', true);
      await pumpEventQueue();
      expect(a.contains('p2'), isFalse);
      b.bind(db, 'alice', 'profile1');
      await pumpEventQueue();
      await b.setLiked('p1', false);
      await pumpEventQueue();
      expect(a.contains('p1'), isFalse);
      expect((await db.doc('favorites/alice/items/p1').get()).exists, isFalse);
    },
  );
  test('local migration runs once and never imports guest likes', () async {
    SharedPreferences.setMockInitialValues({
      'dolp.likes.profile1': <String>['old'],
      'dolp.likes.guest_01': <String>['guest'],
    });
    final db = FakeFirebaseFirestore();
    final client = Favorites();
    addTearDown(client.dispose);
    await client.initialize();
    client.bind(db, 'alice', 'profile1');
    await pumpEventQueue();
    expect(
      (await db.collection('favorites/alice/items').get()).docs.map(
        (doc) => doc.id,
      ),
      ['old'],
    );
    await db.doc('favorites/alice/items/old').delete();
    await pumpEventQueue();
    client.bind(db, null, 'guest_01');
    expect(client.contains('guest'), isTrue);
    client.bind(db, 'alice', 'profile1');
    await pumpEventQueue();
    expect(client.contains('old'), isFalse);
  });
}
