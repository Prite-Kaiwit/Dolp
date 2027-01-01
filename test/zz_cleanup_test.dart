import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/zz_cleanup.dart';

typedef Docs = Map<String, Map<String, Map<String, dynamic>>>;

Docs sample() => {
  'products': {
    for (final e in listingsToDelete.entries)
      e.key: {
        'title': e.value,
        'productImages': [
          {'storageKey': 'slip_${e.key}'},
        ],
      },
    'prod_1': {'title': 'หนังสือ'},
  },
  'orders': {
    orderToDelete: {
      'status': 'completed',
      'items': [
        {'productId': 'prod_1796026213912368', 'title': 'เกย์'},
      ],
    },
    'ORD-2026-0901': {
      'status': 'pending',
      'items': [
        {'productId': 'prod_1'},
      ],
    },
  },
  'deals': {
    orderToDelete: {'key': orderToDelete},
    'other': {'key': 'other'},
  },
  'conversations': {
    chatToDelete: {'productId': 'prod_1795940113215638'},
    chatToTrim: {
      'lastMessage': rudeText,
      'messages': [
        {'id': 'a', 'text': 'ตกลงครับ', 'timestamp': 't1'},
        {'id': 'b', 'text': rudeText, 'timestamp': 't2'},
      ],
    },
  },
  'reviews': {
    for (final u in ['admin_01', 'user_01'])
      for (var i = 0; i < 9; i++)
        'seed_review_${u}_$i': {'revieweeId': u, 'rating': i < 6 ? 5 : 4},
    'real': {'revieweeId': 'user_01', 'rating': 1},
  },
  'privateProductLocations': {'prod_1796026213912368': {}, 'prod_1': {}},
  'reservedListingPreviousStatus': {'prod_1795936938590410': {}},
};

void main() {
  test('takes only the confirmed records', () {
    final plan = makePlan(sample());
    expect(plan.problems, isEmpty);
    final deletes = plan.deletes.toSet();
    expect(deletes.where((p) => !p.startsWith('reviews/')).toSet(), {
      for (final id in listingsToDelete.keys) 'products/$id',
      for (final id in slipListings) 'images/slip_$id',
      'orders/$orderToDelete',
      'deals/$orderToDelete',
      'conversations/$chatToDelete',
      'privateProductLocations/prod_1796026213912368',
      'reservedListingPreviousStatus/prod_1795936938590410',
    });
  });

  test('keeps three sample reviews per member, none for the admin', () {
    final kept = sample()['reviews']!.keys.toSet()
      ..removeAll(
        makePlan(sample()).deletes
            .where((p) => p.startsWith('reviews/'))
            .map((p) => p.substring(8)),
      );
    expect(kept.where((id) => id.contains('admin')), isEmpty);
    expect(kept.where((id) => id.contains('user_01')), hasLength(3));
    expect(kept, contains('real'));
    // 6 of 9 were five stars, so 2 of the 3 left are.
    expect(
      kept.where((id) => sample()['reviews']![id]!['rating'] == 5),
      hasLength(2),
    );
  });

  test('drops only the rude last message', () {
    final update = makePlan(sample()).chatUpdate!;
    expect((update['messages'] as List).single['id'], 'a');
    expect(update['lastMessage'], 'ตกลงครับ');
    expect(update['lastMessageTime'], 't1');
  });

  test('stops when a listing has an unfinished order', () {
    final docs = sample();
    docs['orders']!['x'] = {
      'status': 'pending',
      'items': [
        {'productId': 'prod_1795936938590410'},
      ],
    };
    expect(makePlan(docs).problems, isNotEmpty);
  });

  test('stops when a record is not what was confirmed', () {
    final docs = sample();
    docs['products']!['prod_1795939882753839']!['title'] = 'กระเป๋า';
    expect(makePlan(docs).problems, isNotEmpty);
  });

  test('stops when a slip picture is used somewhere that stays', () {
    final docs = sample();
    docs['products']!['prod_1']!['productImages'] = [
      {'storageKey': 'slip_prod_1796026213912368'},
    ];
    expect(makePlan(docs).problems, isNotEmpty);
  });
}
