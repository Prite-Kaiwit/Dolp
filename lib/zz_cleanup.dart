// ONE-OFF, never commit: removes the test records the owner confirmed.
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';

const listingsToDelete = {
  'prod_1795940113215638': 'เกม',
  'prod_1796026045399148': 'popla',
  'prod_1796026213912368': 'เกย์',
  'prod_1795936938590410': 'เกม',
  'prod_1795939882753839': 'หมา',
};
const slipListings = [
  'prod_1795940113215638',
  'prod_1796026045399148',
  'prod_1796026213912368',
];
const orderToDelete = 'ORD-1796026301474841-1';
const chatToDelete = 'chat_1795940158468929_0';
const chatToTrim = 'chat_01';
const rudeText = 'ควย';
const reviewsKept = 3;

typedef Docs = Map<String, Map<String, Map<String, dynamic>>>;

class Plan {
  final deletes = <String>[];
  final problems = <String>[];
  final notes = <String>[];
  Map<String, dynamic>? chatUpdate;
}

Plan makePlan(Docs docs) {
  final plan = Plan();
  Map<String, Map<String, dynamic>> all(String name) => docs[name] ?? const {};
  void take(String name, String id) {
    if (all(name).containsKey(id)) {
      plan.deletes.add('$name/$id');
    } else {
      plan.problems.add('missing $name/$id');
    }
  }

  final slipImages = <String>{};
  for (final entry in listingsToDelete.entries) {
    take('products', entry.key);
    final product = all('products')[entry.key];
    if (product == null) continue;
    if (product['title'] != entry.value) {
      plan.problems.add('${entry.key} is now "${product['title']}"');
    }
    if (slipListings.contains(entry.key)) {
      for (final image in product['productImages'] as List? ?? const []) {
        slipImages.add((image as Map)['storageKey'] as String);
      }
    }
    // Belongs to the listing; the app removes it with the listing too.
    for (final name in [
      'privateProductLocations',
      'reservedListingPreviousStatus',
    ]) {
      if (all(name).containsKey(entry.key)) {
        plan.deletes.add('$name/${entry.key}');
      }
    }
  }
  if (slipImages.length != slipListings.length) {
    plan.problems.add('found ${slipImages.length} slip pictures');
  }

  take('orders', orderToDelete);
  take('deals', orderToDelete);
  for (final entry in all('orders').entries) {
    if (entry.key == orderToDelete) continue;
    for (final item in entry.value['items'] as List? ?? const []) {
      final id = (item as Map)['productId'];
      if (!listingsToDelete.containsKey(id)) continue;
      final line = 'order ${entry.key} (${entry.value['status']}) has $id';
      final finished = {
        'completed',
        'cancelled',
      }.contains(entry.value['status']);
      (finished ? plan.notes : plan.problems).add(line);
    }
  }

  take('conversations', chatToDelete);
  final chat = all('conversations')[chatToTrim];
  final messages = [...?chat?['messages'] as List?];
  if (messages.length < 2 || (messages.last as Map)['text'] != rudeText) {
    plan.problems.add('$chatToTrim does not end with the rude message');
  } else {
    messages.removeLast();
    final last = messages.last as Map;
    plan.chatUpdate = {
      'messages': messages,
      'lastMessage': last['text'],
      'lastMessageTime': last['timestamp'],
    };
  }

  final byMember = <String, List<String>>{};
  for (final entry in all('reviews').entries) {
    if (!entry.key.startsWith('seed_review_')) continue;
    (byMember['${entry.value['revieweeId']}'] ??= []).add(entry.key);
  }
  int indexOf(String id) => int.parse(id.split('_').last);
  for (final entry in byMember.entries) {
    final ids = entry.value..sort((a, b) => indexOf(a).compareTo(indexOf(b)));
    final keep = <String>{};
    if (entry.key != 'admin_01') {
      // About the same share of five stars as before.
      bool isFive(String id) => all('reviews')[id]!['rating'] == 5;
      final fives = ids.where(isFive).toList();
      final others = ids.where((id) => !isFive(id)).toList();
      final want = (reviewsKept * fives.length / ids.length).round();
      keep
        ..addAll(fives.take(want))
        ..addAll(others.take(reviewsKept - want));
    }
    plan.deletes.addAll(
      ids.where((id) => !keep.contains(id)).map((id) => 'reviews/$id'),
    );
  }

  plan.deletes.addAll(slipImages.map((key) => 'images/$key'));
  final gone = plan.deletes.toSet();
  for (final collection in docs.entries) {
    for (final doc in collection.value.entries) {
      final path = '${collection.key}/${doc.key}';
      if (gone.contains(path)) continue;
      final text = jsonEncode(encodable(doc.value));
      for (final key in slipImages.where(text.contains)) {
        plan.problems.add('$path still uses picture $key');
      }
      for (final id in [
        ...listingsToDelete.keys,
        chatToDelete,
        orderToDelete,
      ].where(text.contains)) {
        plan.notes.add('$path mentions $id');
      }
    }
  }
  return plan;
}

/// Firestore values as JSON, keeping their type so they can be put back.
Object? encodable(Object? value) => switch (value) {
  Map() => {for (final e in value.entries) '${e.key}': encodable(e.value)},
  List() => value.map(encodable).toList(),
  Blob() => {'__blob': base64Encode(value.bytes)},
  Timestamp() => {'__timestamp': value.toDate().toUtc().toIso8601String()},
  _ => value,
};

const _read = [
  'users',
  'products',
  'orders',
  'deals',
  'reviews',
  'conversations',
  'meetupAgreements',
  'notifications',
  'reports',
  'privateProductLocations',
  'reservedListingPreviousStatus',
];

String checksum(String text) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(text)) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16);
}

final status = ValueNotifier<String>('...');
void say(String line) {
  debugPrint('CLEANUP $line');
  status.value = '${status.value}\n$line';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            child: ValueListenableBuilder(
              valueListenable: status,
              builder: (_, text, _) => Text(text),
            ),
          ),
        ),
      ),
    ),
  );
  try {
    await run();
  } catch (error) {
    say('FAILED $error');
  }
}

Future<void> run() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final db = FirebaseFirestore.instance;
  const server = GetOptions(source: Source.server);
  final phone = FirebaseAuth.instance.currentUser?.phoneNumber;
  if (phone == null ||
      phone.isEmpty ||
      !(await db.collection('admins').doc(phone).get(server)).exists) {
    say('NOT ADMIN');
    return;
  }

  Future<(Plan, String)> prepare() async {
    final snapshots = await Future.wait([
      for (final name in _read) db.collection(name).get(server),
    ]);
    final Docs docs = {
      for (final (i, name) in _read.indexed)
        name: {for (final d in snapshots[i].docs) d.id: d.data()},
    };
    final plan = makePlan(docs);
    final backup = <String, Object?>{
      'conversations/$chatToTrim': encodable(
        docs['conversations']![chatToTrim],
      ),
    };
    for (final path in plan.deletes) {
      final [name, id] = path.split('/');
      if (name == 'images') {
        final image = await db.collection(name).doc(id).get(server);
        if (!image.exists) plan.problems.add('missing $path');
        backup[path] = encodable(image.data());
      } else {
        backup[path] = encodable(docs[name]![id]);
      }
    }
    return (plan, jsonEncode(backup));
  }

  // The app's private files folder, read back over adb.
  final dir = '/data/data/com.example.moor_market/files';
  await Directory(dir).create(recursive: true);
  final (plan, backup) = await prepare();
  final sum = checksum(backup);
  await File('$dir/cleanup_backup.json').writeAsString(backup, flush: true);
  final counts = <String, int>{};
  for (final path in plan.deletes) {
    counts.update(path.split('/').first, (n) => n + 1, ifAbsent: () => 1);
  }
  say('PLAN $counts, chat trimmed: ${plan.chatUpdate != null}');
  for (final path in plan.deletes.where((p) => !p.startsWith('reviews/'))) {
    say('delete $path');
  }
  for (final note in plan.notes) {
    say('note $note');
  }
  for (final problem in plan.problems) {
    say('PROBLEM $problem');
  }
  say('BACKUP ${backup.length} chars, checksum $sum');
  if (plan.problems.isNotEmpty) return;

  final go = File('$dir/cleanup_go');
  say('WAITING');
  while (!await go.exists()) {
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  final wanted = (await go.readAsString()).trim();
  await go.delete();
  final (again, backupNow) = await prepare();
  if (wanted != sum || checksum(backupNow) != sum) {
    say('STOPPED: data changed since the backup');
    return;
  }
  final batch = db.batch();
  for (final path in again.deletes) {
    batch.delete(db.doc(path));
  }
  batch.update(db.doc('conversations/$chatToTrim'), again.chatUpdate!);
  await batch.commit();
  say('DELETED ${again.deletes.length}');

  var left = 0;
  for (final name in {for (final p in again.deletes) p.split('/').first}) {
    if (name == 'images') continue;
    final ids = (await db.collection(name).get(server)).docs.map((d) => d.id);
    left += ids.where((id) => again.deletes.contains('$name/$id')).length;
    say('now $name: ${ids.length}');
  }
  for (final path in again.deletes.where((p) => p.startsWith('images/'))) {
    if ((await db.doc(path).get(server)).exists) left++;
  }
  say('DONE, still there: $left');
}
