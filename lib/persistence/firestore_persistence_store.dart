import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'persistence_store.dart';

/// Stores AppState's shared data in Cloud Firestore, one document per record,
/// so every device sees the same users, listings, chats and orders.
///
/// Device-only state (the signed-in user, cart and ID sequences) stays in the
/// wrapped [local] store. Writes are diffed against the last data seen from
/// Firestore, so only records that changed on this device are written.
///
/// Private records carry a `_readers` field listing the Firebase Auth user IDs
/// allowed to see them; firestore.rules enforces it. When a full collection
/// read is refused, only the documents readable by [authUid] are loaded.
class FirestorePersistenceStore implements PersistenceStore {
  FirestorePersistenceStore({
    required FirebaseFirestore firestore,
    required PersistenceStore local,
    String? Function()? authUid,
  }) : _db = firestore,
       _localStore = local,
       _authUid = authUid ?? (() => null);

  final FirebaseFirestore _db;
  final PersistenceStore _localStore;
  final String? Function() _authUid;

  /// Field holding the auth user IDs allowed to read a private document.
  static const readersField = '_readers';

  /// Collections whose documents are only readable by their `_readers`.
  static const privateCollections = {
    'orders',
    'conversations',
    'meetupAgreements',
    'notifications',
    'reports',
    'privateProductLocations',
    'suspendedUserReasons',
    'areaAlertSubscriptions',
    'blockedUserPairs',
    'safetyTipsAcknowledgedBy',
  };

  /// Fields every device recomputes from public data; storing them would make
  /// each device rewrite other people's documents.
  static const derivedFields = {
    'users': ['rating', 'reviewCount'],
    'products': ['sellerRating', 'sellerReviewCount'],
  };

  /// Private collections this device may only read through a `_readers`
  /// query, for [_restrictedUid].
  final Set<String> _restricted = {};
  String? _restrictedUid;
  String? _listeningUid;

  /// `_readers` of each private document as last read: collection -> doc id
  /// -> canonical JSON.
  final Map<String, Map<String, String>> _remoteReaders = {};

  /// Writes the rules refused: document path -> the JSON that was refused
  /// (null for a delete). The same write is not tried again.
  final Map<String, String?> _refused = {};

  /// Envelope keys that hold lists of records with an `id` field.
  static const recordCollections = [
    'users',
    'products',
    'orders',
    'reviews',
    'conversations',
    'meetupAgreements',
    'pickupPoints',
    'reports',
    'notifications',
  ];

  /// Envelope keys that hold maps; each entry becomes one document.
  static const mapCollections = [
    'privateProductLocations',
    'reservedListingPreviousStatus',
    'suspendedUserReasons',
    'areaAlertSubscriptions',
  ];

  /// Envelope keys that hold lists of strings; each string is one document.
  static const setCollections = [
    'blockedUserPairs',
    'safetyTipsAcknowledgedBy',
  ];

  /// Envelope keys kept only on this device.
  static const localOnlyKeys = [
    'currentUserId',
    'cartItems',
    'notificationSequence',
    'orderSequence',
    'chatSequence',
  ];

  static const imagesCollection = 'images';
  static const _maxBatchWrites = 450;

  /// What this device last saved or adopted for each document: collection ->
  /// doc id -> canonical JSON. Saves only write documents that differ.
  final Map<String, Map<String, String>> _synced = {};

  /// What the server held when last read or written, in the same form; the
  /// listeners compare against this to spot changes made elsewhere.
  final Map<String, Map<String, String>> _seen = {};
  final _remoteChanges = StreamController<void>.broadcast();
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  _subscriptions = [];

  static List<String> get _allCollections => [
    ...recordCollections,
    ...mapCollections,
    ...setCollections,
  ];

  @override
  Stream<void> get remoteChanges {
    if (_subscriptions.isEmpty) _listen();
    return _remoteChanges.stream;
  }

  void _listen() {
    _listeningUid = _authUid();
    for (final name in _allCollections) {
      _subscriptions.add(
        _query(name).snapshots().listen((snapshot) {
          if (snapshot.metadata.hasPendingWrites) return;
          final known = _seen[name] ?? const {};
          final changed = snapshot.docChanges.any((change) {
            final id = change.doc.id;
            if (change.type == DocumentChangeType.removed) {
              return known.containsKey(id);
            }
            return known[id] != _comparable(name, change.doc.data());
          });
          if (changed) _remoteChanges.add(null);
        }, onError: (Object error) => debugPrint('Firestore listen: $error')),
      );
    }
  }

  /// Restarts the listeners when the signed-in user or the readable
  /// collections changed, so they follow what this user may read.
  Future<void> _relistenIfNeeded(Set<String> restrictedBefore) async {
    if (_subscriptions.isEmpty) return;
    if (_listeningUid == _authUid() &&
        setEquals(restrictedBefore, _restricted)) {
      return;
    }
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _listen();
  }

  Query<Map<String, dynamic>> _query(String name) {
    final collection = _db.collection(name);
    if (!_restricted.contains(name)) return collection;
    return collection.where(
      readersField,
      arrayContains: _authUid() ?? '-signed-out-',
    );
  }

  /// Reads a whole collection, or only this user's documents when the rules
  /// refuse the full read.
  Future<Map<String, Map<String, dynamic>>> _readCollection(String name) async {
    Future<Map<String, Map<String, dynamic>>> read() async {
      final snapshot = await _query(name).get();
      return {for (final doc in snapshot.docs) doc.id: doc.data()};
    }

    if (_restricted.contains(name)) {
      return _authUid() == null ? {} : read();
    }
    if (!privateCollections.contains(name)) return read();
    try {
      return await read();
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      _restricted.add(name);
      return read();
    }
  }

  @override
  Future<String?> load() async {
    debugPrint('Firestore load as ${_authUid() ?? 'signed out'}');
    final localRaw = await _localStore.load();
    final localData = localRaw == null
        ? <String, dynamic>{}
        : jsonDecode(localRaw) as Map<String, dynamic>;

    final restrictedBefore = Set.of(_restricted);
    if (_restrictedUid != _authUid()) {
      // A different user (or an admin) may read more: try full reads again.
      _restricted.clear();
      _restrictedUid = _authUid();
    }
    final remote = <String, Map<String, Map<String, dynamic>>>{};
    for (final name in _allCollections) {
      remote[name] = await _readCollection(name);
    }
    await _relistenIfNeeded(restrictedBefore);

    // Empty database: keep local data (or seed data) and upload it on save.
    if (remote.values.every((docs) => docs.isEmpty)) {
      _synced.clear();
      _seen.clear();
      // A local payload holding only device keys cannot rebuild the data.
      return localData.containsKey('users') ? localRaw : null;
    }

    _synced
      ..clear()
      ..addAll({
        for (final entry in remote.entries)
          entry.key: {
            for (final doc in entry.value.entries)
              doc.key: _comparable(entry.key, doc.value),
          },
      });
    _seen
      ..clear()
      ..addAll({
        for (final entry in _synced.entries) entry.key: Map.of(entry.value),
      });
    _remoteReaders
      ..clear()
      ..addAll({
        for (final name in privateCollections)
          name: {
            for (final doc in remote[name]!.entries)
              doc.key: canonicalJson(doc.value[readersField]),
          },
      });

    final data = <String, dynamic>{
      'schemaVersion': localData['schemaVersion'] ?? 1,
      for (final key in localOnlyKeys)
        if (localData.containsKey(key)) key: localData[key],
      for (final name in recordCollections) name: remote[name]!.values.toList(),
      for (final name in mapCollections)
        name: {
          for (final doc in remote[name]!.values) doc['key']: doc['value'],
        },
      for (final name in setCollections)
        name: [for (final doc in remote[name]!.values) doc['value']],
    };
    return jsonEncode(data);
  }

  @override
  Future<void> save(String payload) => _save(payload, baseline: false);

  /// Saves the state just rebuilt from [load] without rewriting documents
  /// that already exist in Firestore. Restoring fills in defaults (fields
  /// added in newer app versions, recomputed values), so the rebuilt copy of
  /// someone else's record can differ from the stored one; writing it back
  /// would be refused by the rules and start a reload loop. Records that are
  /// not in Firestore yet are still uploaded.
  Future<void> saveLoadedState(String payload) =>
      _save(payload, baseline: true);

  Future<void> _save(String payload, {required bool baseline}) async {
    final data = jsonDecode(payload) as Map<String, dynamic>;
    await _localStore.save(
      jsonEncode({
        'schemaVersion': data['schemaVersion'],
        for (final key in localOnlyKeys) key: data[key],
      }),
    );

    final writes =
        <({String path, String? json, void Function(WriteBatch) apply})>[];
    final pending = <String, Map<String, String?>>{};
    for (final entry in documentsFromEnvelope(data).entries) {
      final name = entry.key;
      final desired = entry.value;
      final known = _synced[name] ?? const {};
      final collection = _db.collection(name);
      if (baseline) {
        // Adopt the rebuilt form of stored records as the synced version,
        // and forget stored records this device does not hold.
        _synced[name] = {
          for (final doc in desired.entries)
            if (known.containsKey(doc.key)) doc.key: canonicalJson(doc.value),
        };
      }
      for (final doc in desired.entries) {
        final json = canonicalJson(doc.value);
        if (baseline &&
            known.containsKey(doc.key) &&
            !_readersChanged(name, doc.key, doc.value)) {
          continue;
        }
        if (known[doc.key] == json) continue;
        final path = '$name/${doc.key}';
        if (_refused[path] == json) continue;
        writes.add((
          path: path,
          json: json,
          apply: (batch) => batch.set(collection.doc(doc.key), doc.value),
        ));
        (pending[name] ??= {})[doc.key] = json;
      }
      for (final id in known.keys) {
        if (baseline || desired.containsKey(id)) continue;
        final path = '$name/$id';
        if (_refused[path] == null && _refused.containsKey(path)) continue;
        writes.add((
          path: path,
          json: null,
          apply: (batch) => batch.delete(collection.doc(id)),
        ));
        (pending[name] ??= {})[id] = null;
      }
    }

    if (writes.isNotEmpty || baseline) {
      debugPrint(
        'Firestore ${baseline ? 'saving loaded state' : 'saving'}: '
        '${writes.length} documents (${writes.take(5).map((w) => w.path).join(', ')}'
        '${writes.length > 5 ? ', …' : ''})',
      );
    }
    for (var start = 0; start < writes.length; start += _maxBatchWrites) {
      final chunk = writes.skip(start).take(_maxBatchWrites).toList();
      final batch = _db.batch();
      for (final write in chunk) {
        write.apply(batch);
      }
      try {
        await batch.commit();
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') rethrow;
        // One refused document fails the whole batch: write the rest alone.
        for (final write in chunk) {
          final single = _db.batch();
          write.apply(single);
          try {
            await single.commit();
          } on FirebaseException catch (error) {
            if (error.code != 'permission-denied') rethrow;
            // Remembered so the same write is not retried after every reload
            // (a refused write rolls back, which itself triggers a reload).
            _refused[write.path] = write.json;
            debugPrint('Firestore refused ${write.path}');
          }
        }
      }
    }

    for (final entry in pending.entries) {
      final known = _synced[entry.key] ??= {};
      final seen = _seen[entry.key] ??= {};
      for (final doc in entry.value.entries) {
        final refused =
            _refused.containsKey('${entry.key}/${doc.key}') &&
            _refused['${entry.key}/${doc.key}'] == doc.value;
        if (doc.value == null) {
          known.remove(doc.key);
          if (!refused) seen.remove(doc.key);
        } else {
          known[doc.key] = doc.value!;
          if (!refused) seen[doc.key] = doc.value!;
        }
      }
    }
  }

  bool _readersChanged(String name, String id, Map<String, dynamic> doc) =>
      privateCollections.contains(name) &&
      _remoteReaders[name]?[id] != canonicalJson(doc[readersField]);

  /// Splits an AppState envelope into collection -> doc id -> document.
  @visibleForTesting
  static Map<String, Map<String, Map<String, dynamic>>> documentsFromEnvelope(
    Map<String, dynamic> data,
  ) {
    final readers = _ReaderIndex(data);
    final result = <String, Map<String, Map<String, dynamic>>>{};
    for (final name in recordCollections) {
      result[name] = {
        for (final item in (data[name] as List? ?? const []))
          docId((item as Map)['id'] as String): _withoutDerived(
            name,
            Map<String, dynamic>.from(item),
          ),
      };
    }
    for (final name in mapCollections) {
      final map = data[name] as Map? ?? const {};
      result[name] = {
        for (final entry in map.entries)
          docId(entry.key as String): {'key': entry.key, 'value': entry.value},
      };
    }
    for (final name in setCollections) {
      result[name] = {
        for (final value in (data[name] as List? ?? const []))
          docId(value as String): {'value': value},
      };
    }
    for (final name in privateCollections) {
      for (final doc in result[name]!.values) {
        doc[readersField] = readers.forDocument(name, doc);
      }
    }
    return result;
  }

  static Map<String, dynamic> _withoutDerived(
    String collection,
    Map<String, dynamic> doc,
  ) {
    final fields = derivedFields[collection];
    if (fields == null) return doc;
    return Map.of(doc)..removeWhere((key, _) => fields.contains(key));
  }

  /// Canonical JSON of a document as read from Firestore, comparable with
  /// what [documentsFromEnvelope] produces.
  static String _comparable(String collection, Map<String, dynamic>? doc) =>
      canonicalJson(doc == null ? null : _withoutDerived(collection, doc));

  /// Firestore doc IDs cannot contain `/` or be `.`/`..`.
  @visibleForTesting
  static String docId(String key) {
    final encoded = key.replaceAll('%', '%25').replaceAll('/', '%2F');
    return encoded == '.' || encoded == '..' ? '%$encoded' : encoded;
  }

  /// JSON with sorted keys, so equal documents compare equal.
  @visibleForTesting
  static String canonicalJson(Object? value) => jsonEncode(_sorted(value));

  static Object? _sorted(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => '$key').toList()..sort();
      return {for (final key in keys) key: _sorted(value[key])};
    }
    if (value is List) return value.map(_sorted).toList();
    if (value is Blob) return base64Encode(value.bytes);
    return value;
  }

  @override
  Future<void> clear() async {
    await _localStore.clear();
  }

  @override
  Future<void> backupCorrupted(String payload) =>
      _localStore.backupCorrupted(payload);

  @override
  Future<void> saveImage(String key, Uint8List bytes) async {
    await _localStore.saveImage(key, bytes);
    final doc = _db.collection(imagesCollection).doc(docId(key));
    if ((await doc.get()).exists) return;
    await doc.set({'data': Blob(bytes), 'size': bytes.length});
  }

  @override
  Future<Uint8List?> loadImage(String key) async {
    final cached = await _localStore.loadImage(key);
    if (cached != null) return cached;
    final doc = await _db.collection(imagesCollection).doc(docId(key)).get();
    final blob = doc.data()?['data'];
    if (blob is! Blob) return null;
    await _localStore.saveImage(key, blob.bytes);
    return blob.bytes;
  }

  /// Only the local cache is pruned. Another device may reference an image
  /// this device has not seen yet, so shared images are never deleted here.
  @override
  Future<void> deleteUnreferencedImages(Set<String> referencedKeys) =>
      _localStore.deleteUnreferencedImages(referencedKeys);

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _remoteChanges.close();
  }
}

/// Works out which signed-in phones may read each private document, from the
/// app user IDs it names. Users who never verified a phone have no auth ID
/// and are left out.
class _ReaderIndex {
  _ReaderIndex(Map<String, dynamic> data) {
    for (final user in (data['users'] as List? ?? const [])) {
      final map = user as Map;
      final authUid = map['authUid'];
      if (authUid is String && authUid.isNotEmpty) {
        _authUidByUserId[map['id'] as String] = authUid;
      }
    }
    for (final product in (data['products'] as List? ?? const [])) {
      final map = product as Map;
      _sellerByProductId[map['id'] as String] = '${map['sellerId']}';
    }
    for (final meetup in (data['meetupAgreements'] as List? ?? const [])) {
      final map = meetup as Map;
      if (map['status'] != 'accepted') continue;
      (_acceptedMeetupUsersByProductId['${map['productId']}'] ??= {}).addAll([
        '${map['proposerId']}',
        '${map['responderId']}',
      ]);
    }
  }

  final _authUidByUserId = <String, String>{};
  final _sellerByProductId = <String, String>{};
  final _acceptedMeetupUsersByProductId = <String, Set<String>>{};

  List<String> forDocument(String collection, Map<String, dynamic> doc) {
    final userIds = switch (collection) {
      'orders' || 'conversations' => [doc['buyerId'], doc['sellerId']],
      'meetupAgreements' => [doc['proposerId'], doc['responderId']],
      'notifications' => [doc['userId']],
      'reports' => [doc['reporterId']],
      'privateProductLocations' => [
        _sellerByProductId[doc['key']],
        ...?_acceptedMeetupUsersByProductId[doc['key']],
      ],
      'suspendedUserReasons' || 'areaAlertSubscriptions' => [doc['key']],
      'blockedUserPairs' => '${doc['value']}'.split('|'),
      'safetyTipsAcknowledgedBy' => [doc['value']],
      _ => const <Object?>[],
    };
    final authUids = <String>{
      for (final userId in userIds) ?_authUidByUserId[userId],
    };
    return authUids.toList()..sort();
  }
}
