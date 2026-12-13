import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/area_alert_subscription.dart';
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
        {'id': 'stranger', 'authUid': 'uid-x'},
        {'id': 'accomplice', 'authUid': 'uid-a'},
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
        {
          // Staged between a stranger and an accomplice about p1: not agreed
          // by p1's seller, so it must not open p1's exact address.
          'id': 'm2',
          'productId': 'p1',
          'proposerId': 'stranger',
          'responderId': 'accomplice',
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

  test('phone and home stay out of public profiles', () {
    final docs = FirestorePersistenceStore.documentsFromEnvelope({
      'users': [
        {
          'id': 'user_02',
          'name': 'สมศรี',
          'authUid': 'uid-2',
          'phone': '0812345678',
          'homeLat': 12.6112,
          'homeLng': 102.1031,
          'homeLabel': 'อำเภอเมืองจันทบุรี',
        },
      ],
    });

    final profile = docs['users']!['user_02']!;
    for (final field in FirestorePersistenceStore.privateUserFields) {
      expect(profile.containsKey(field), isFalse, reason: field);
    }
    expect(profile['name'], 'สมศรี');
    expect(docs['phoneAccounts']!['+66812345678'], {
      'userId': 'user_02',
      'phoneE164': '+66812345678',
      'phone': '0812345678',
      'homeLat': 12.6112,
      'homeLng': 102.1031,
      'homeLabel': 'อำเภอเมืองจันทบุรี',
    });
  });

  test(
    'a device gets its own phone and home back from its phone account',
    () async {
      final db = FakeFirebaseFirestore();
      final a = await device(db);
      final seller = a.users.firstWhere((user) => user.homeLat != null);

      final stored = (await db.collection('users').doc(seller.id).get())
          .data()!;
      expect(stored.containsKey('phone'), isFalse);
      expect(stored.containsKey('homeLat'), isFalse);

      final b = await device(db);
      final restored = b.userById(seller.id)!;
      expect(restored.phone, seller.phone);
      expect(restored.homeLat, seller.homeLat);
      expect(restored.homeLabel, seller.homeLabel);
      a.dispose();
      b.dispose();
    },
  );

  test(
    'the owner moves a legacy profile\'s phone into a phone account',
    () async {
      final db = FakeFirebaseFirestore();
      final seed = await device(db);
      final owner = seed.users.firstWhere((user) => user.phone.isNotEmpty);
      seed.dispose();
      // An older build left the phone and home on the public profile.
      await db
          .collection('phoneAccounts')
          .doc(FirestorePersistenceStore.e164(owner.phone))
          .delete();
      await db.collection('users').doc(owner.id).update({
        'authUid': 'uid-owner',
        'phone': owner.phone,
        'homeLat': 12.5,
        'homeLng': 102.5,
        'homeLabel': 'บ้านเก่า',
      });

      final state = AppState.createForTesting(
        store: FirestorePersistenceStore(
          firestore: db,
          local: InMemoryPersistenceStore(),
          authUid: () => 'uid-owner',
          authPhone: () => FirestorePersistenceStore.e164(owner.phone),
        ),
      );
      await state.initialize();
      await state.flush();

      final profile = (await db.collection('users').doc(owner.id).get())
          .data()!;
      expect(profile.containsKey('phone'), isFalse);
      expect(profile.containsKey('homeLat'), isFalse);
      final account =
          (await db
                  .collection('phoneAccounts')
                  .doc(FirestorePersistenceStore.e164(owner.phone))
                  .get())
              .data()!;
      expect(account['userId'], owner.id);
      expect(account['homeLabel'], 'บ้านเก่า');
      state.dispose();
    },
  );

  test(
    'a guest who then signs in does not strip a phone it never read',
    () async {
      final db = FakeFirebaseFirestore();
      final seed = await device(db);
      final owner = seed.users.firstWhere((user) => user.phone.isNotEmpty);
      seed.dispose();
      await db
          .collection('phoneAccounts')
          .doc(FirestorePersistenceStore.e164(owner.phone))
          .delete();
      await db.collection('users').doc(owner.id).update({
        'authUid': 'uid-owner',
        'phone': owner.phone,
      });

      // Loaded as a guest (no phone), then the same session signs in.
      String? uid = 'uid-guest';
      String? phone;
      final state = AppState.createForTesting(
        store: FirestorePersistenceStore(
          firestore: db,
          local: InMemoryPersistenceStore(),
          authUid: () => uid,
          authPhone: () => phone,
        ),
      );
      await state.initialize();
      uid = 'uid-owner';
      phone = FirestorePersistenceStore.e164(owner.phone);
      await state.flush();

      final profile = (await db.collection('users').doc(owner.id).get())
          .data()!;
      expect(profile['phone'], owner.phone, reason: 'not moved: never read');
      state.dispose();
    },
  );

  test(
    'when shared data cannot be read, sample data is not uploaded',
    () async {
      final db = FakeFirebaseFirestore();
      final state = AppState.createForTesting(
        store: _FailingLoadStore(
          firestore: db,
          local: InMemoryPersistenceStore(),
        ),
      );
      await state.initialize();
      await state.flush();

      expect((await db.collection('users').get()).docs, isEmpty);
      expect((await db.collection('products').get()).docs, isEmpty);
      state.dispose();
    },
  );

  test('area alert centres are stored only to about 1 km', () {
    final json = AreaAlertSubscription(
      userId: 'user_02',
      center: GeoLocation(12.61234, 102.10387),
    ).toJson();
    expect(json['center'], {'lat': 12.61, 'lng': 102.1});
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

/// A Firestore store whose first read is refused, as when the rules deny it.
class _FailingLoadStore extends FirestorePersistenceStore {
  _FailingLoadStore({required super.firestore, required super.local});

  @override
  Future<String?> load() async =>
      throw Exception('permission-denied reading phoneAccounts');
}
