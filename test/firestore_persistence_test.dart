import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/geo_location.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/models/product_image_data.dart';
import 'package:moor_market/persistence/firestore_persistence_store.dart';
import 'package:moor_market/persistence/in_memory_persistence_store.dart';
import 'package:moor_market/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppState> device(FakeFirebaseFirestore db) async {
    final state = AppState.createForTesting(
      store: FirestorePersistenceStore(
        firestore: db,
        local: InMemoryPersistenceStore(),
      ),
    );
    await state.initialize();
    return state;
  }

  ProductModel addListing(AppState state, String title) => state.addListing(
    title: title,
    description: 'Shared through Firestore',
    price: 150,
    tradeFor: '',
    type: ListingType.sell,
    category: 'อื่น ๆ',
    condition: 'สภาพดี',
    exactLocation: GeoLocation(12.6112, 102.1031),
    locationLabel: 'ย่านตัวอย่าง',
    exactAddress: 'บ้านเลขที่ 9',
    pickupType: PickupType.discussInChat,
    imageUrl: '',
    productImages: [
      ProductImageData.memory(Uint8List.fromList([1, 2, 3])),
    ],
  );

  test('first device uploads seed data as one document per record', () async {
    final db = FakeFirebaseFirestore();
    final a = await device(db);

    final users = await db.collection('users').get();
    expect(users.docs.length, a.users.length);
    expect(
      (await db.collection('users').doc('user_02').get()).data()?['id'],
      'user_02',
    );
    final products = await db.collection('products').get();
    expect(products.docs.length, a.products.length);
    a.dispose();
  });

  test('a listing made on one device shows on another device', () async {
    final db = FakeFirebaseFirestore();
    final a = await device(db);
    expect(
      a.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn,
      isTrue,
    );
    final product = addListing(a, 'Shared listing');
    await a.flush();

    final b = await device(db);
    final shared = b.products.where((item) => item.id == product.id);
    expect(shared, hasLength(1));
    expect(shared.single.title, 'Shared listing');
    expect(shared.single.productImages.single.bytes, [1, 2, 3]);
    // The session stays on its own device.
    expect(b.currentUser.role.name, 'guest');
    a.dispose();
    b.dispose();
  });

  test('reloadFromStore picks up changes made elsewhere', () async {
    final db = FakeFirebaseFirestore();
    final a = await device(db);
    final b = await device(db);
    expect(
      a.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn,
      isTrue,
    );
    final product = addListing(a, 'Late listing');
    await a.flush();

    expect(b.products.any((item) => item.id == product.id), isFalse);
    await b.reloadFromStore();
    expect(b.products.any((item) => item.id == product.id), isTrue);
    a.dispose();
    b.dispose();
  });

  test('unchanged data is not written again', () async {
    final db = FakeFirebaseFirestore();
    final store = FirestorePersistenceStore(
      firestore: db,
      local: InMemoryPersistenceStore(),
    );
    const payload =
        '{"schemaVersion":1,"users":[{"id":"u1","name":"A"}],'
        '"blockedUserPairs":["u1|u2"],"suspendedUserReasons":{"u/1":"spam"}}';
    await store.save(payload);
    await db.collection('users').doc('u1').update({'name': 'edited'});
    await store.save(payload);
    // The second save saw no local change, so the edit made elsewhere stays.
    expect(
      (await db.collection('users').doc('u1').get()).data()?['name'],
      'edited',
    );
    expect(
      (await db.collection('suspendedUserReasons').doc('u%2F1').get())
          .data()?['key'],
      'u/1',
    );
  });

  test('private documents list who may read them; derived fields stay out', () {
    final docs = FirestorePersistenceStore.documentsFromEnvelope({
      'users': [
        {'id': 'buyer', 'authUid': 'uid-b', 'rating': 4.5, 'reviewCount': 2},
        {'id': 'seller', 'authUid': 'uid-s'},
        {'id': 'seed', 'authUid': ''},
      ],
      'products': [
        {'id': 'p1', 'sellerId': 'seller', 'sellerRating': 5.0},
      ],
      'orders': [
        {'id': 'o1', 'buyerId': 'buyer', 'sellerId': 'seller'},
        {'id': 'o2', 'buyerId': 'seed', 'sellerId': 'seller'},
      ],
      'meetupAgreements': [
        {
          'id': 'm1',
          'productId': 'p1',
          'proposerId': 'buyer',
          'responderId': 'seller',
          'status': 'accepted',
        },
      ],
      'notifications': [
        {'id': 'n1', 'userId': 'buyer'},
      ],
      'reports': [
        {'id': 'r1', 'reporterId': 'buyer', 'reportedUserId': 'seller'},
      ],
      'privateProductLocations': {
        'p1': {'exactLat': 1, 'exactLng': 2},
      },
      'blockedUserPairs': ['buyer|seller'],
      'areaAlertSubscriptions': {
        'seller': {'enabled': true},
      },
    });
    List<Object?> readers(String collection, String id) =>
        docs[collection]![id]![FirestorePersistenceStore.readersField] as List;

    expect(readers('orders', 'o1'), ['uid-b', 'uid-s']);
    expect(readers('orders', 'o2'), ['uid-s'], reason: 'no auth ID yet');
    expect(readers('meetupAgreements', 'm1'), ['uid-b', 'uid-s']);
    expect(readers('notifications', 'n1'), ['uid-b']);
    expect(readers('reports', 'r1'), [
      'uid-b',
    ], reason: 'not the reported user');
    expect(readers('privateProductLocations', 'p1'), ['uid-b', 'uid-s']);
    expect(readers('blockedUserPairs', 'buyer|seller'), ['uid-b', 'uid-s']);
    expect(readers('areaAlertSubscriptions', 'seller'), ['uid-s']);

    expect(docs['users']!['buyer']!.containsKey('rating'), isFalse);
    expect(docs['users']!['buyer']!.containsKey('reviewCount'), isFalse);
    expect(docs['products']!['p1']!.containsKey('sellerRating'), isFalse);
    expect(
      docs['products']!['p1']!.containsKey(
        FirestorePersistenceStore.readersField,
      ),
      isFalse,
      reason: 'listings are public',
    );
  });

  test('a stored rating that differs is not rewritten', () async {
    final db = FakeFirebaseFirestore();
    final store = FirestorePersistenceStore(
      firestore: db,
      local: InMemoryPersistenceStore(),
    );
    await db.collection('users').doc('u1').set({
      'id': 'u1',
      'name': 'A',
      'rating': 3.0,
    });
    await store.load();
    await store.save(
      '{"schemaVersion":1,"users":[{"id":"u1","name":"A",'
      '"rating":4.0}]}',
    );
    expect((await db.collection('users').doc('u1').get()).data()?['rating'], 3);
  });

  test('state rebuilt after loading is not written back', () async {
    final db = FakeFirebaseFirestore();
    final store = FirestorePersistenceStore(
      firestore: db,
      local: InMemoryPersistenceStore(),
    );
    // Stored by an older app version, without the newer authUid field.
    await db.collection('users').doc('u1').set({'id': 'u1', 'name': 'A'});
    await store.load();

    const rebuilt =
        '{"schemaVersion":1,"users":[{"id":"u1","name":"A","authUid":""},'
        '{"id":"u2","name":"New"}]}';
    await store.saveLoadedState(rebuilt);
    expect(
      (await db.collection('users').doc('u1').get()).data(),
      {'id': 'u1', 'name': 'A'},
      reason: 'someone else\'s record is left as stored',
    );
    expect(
      (await db.collection('users').doc('u2').get()).exists,
      isTrue,
      reason: 'records missing from Firestore are still uploaded',
    );

    await store.save(rebuilt);
    expect((await db.collection('users').doc('u1').get()).data(), {
      'id': 'u1',
      'name': 'A',
    });
    await store.save(
      '{"schemaVersion":1,"users":[{"id":"u1","name":"Edited","authUid":""},'
      '{"id":"u2","name":"New"}]}',
    );
    expect(
      (await db.collection('users').doc('u1').get()).data()?['name'],
      'Edited',
      reason: 'a real edit is still saved',
    );
  });

  test(
    'loaded private records missing readers get them on the next save',
    () async {
      final db = FakeFirebaseFirestore();
      final store = FirestorePersistenceStore(
        firestore: db,
        local: InMemoryPersistenceStore(),
      );
      await db.collection('users').doc('u1').set({
        'id': 'u1',
        'authUid': 'uid-1',
      });
      await db.collection('notifications').doc('n1').set({
        'id': 'n1',
        'userId': 'u1',
      });
      await store.load();
      await store.saveLoadedState(
        '{"schemaVersion":1,"users":[{"id":"u1","authUid":"uid-1"}],'
        '"notifications":[{"id":"n1","userId":"u1"}]}',
      );
      expect(
        (await db.collection('notifications').doc('n1').get())
            .data()?[FirestorePersistenceStore.readersField],
        ['uid-1'],
      );
    },
  );

  test('records deleted locally are deleted remotely', () async {
    final db = FakeFirebaseFirestore();
    final store = FirestorePersistenceStore(
      firestore: db,
      local: InMemoryPersistenceStore(),
    );
    await store.save('{"schemaVersion":1,"users":[{"id":"u1"},{"id":"u2"}]}');
    await store.save('{"schemaVersion":1,"users":[{"id":"u1"}]}');
    final users = await db.collection('users').get();
    expect(users.docs.map((doc) => doc.id), ['u1']);
  });
}
