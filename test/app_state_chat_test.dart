import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/constants/chat_limits.dart';
import 'package:moor_market/models/chat.dart';
import 'package:moor_market/models/geo_location.dart';
import 'package:moor_market/models/meetup_agreement.dart';
import 'package:moor_market/models/product.dart';
import 'package:moor_market/models/shop_profile.dart';
import 'package:moor_market/models/user.dart';
import 'package:moor_market/state/app_state.dart';

void main() {
  final appState = AppState();
  late String conversationId;

  setUp(() {
    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
    appState.conversations.clear();
    appState.meetupAgreements.clear();
    conversationId = appState.openConversationForProduct('prod_1')!.id;
  });

  test(
    'inbox moves the latest conversation first without reordering storage',
    () {
      final productChat = appState.conversations.single;
      final inquiry = appState.openShopInquiry('shop_01')!;
      appState.conversations
        ..clear()
        ..add(productChat.copyWith(lastMessageTime: DateTime(2024, 1, 1)))
        ..add(inquiry.copyWith(lastMessageTime: DateTime(2024, 1, 2)));

      expect(appState.conversationsForCurrentUser.first.id, inquiry.id);
      expect(appState.conversations.first.id, productChat.id);
      expect(
        appState.sendTextMessage(productChat.id, 'ยังอยู่ไหมครับ'),
        isNull,
      );
      expect(appState.conversationsForCurrentUser.first.id, productChat.id);
    },
  );

  String? propose({
    required PickupType pickupType,
    required DateTime scheduledAt,
    String placeLabel = 'จุดแนะนำในย่านเมือง',
    GeoLocation? spotLocation,
  }) => appState.proposeMeetup(
    conversationId: conversationId,
    pickupType: pickupType,
    placeLabel: placeLabel,
    scheduledAt: scheduledAt,
    spotLocation: spotLocation,
  );

  test('text messages reject blank and over-limit text without truncating', () {
    expect(appState.sendTextMessage(conversationId, ' \t\n '), isNotNull);
    expect(
      appState.sendTextMessage(conversationId, 'x' * kMaxChatMessageLength),
      isNull,
    );
    expect(
      appState.sendTextMessage(
        conversationId,
        'x' * (kMaxChatMessageLength + 1),
      ),
      isNotNull,
    );
    expect(
      appState.conversations.single.messages.last.text.length,
      kMaxChatMessageLength,
    );
  });

  test('a buyer reuses one conversation and cannot chat with own listing', () {
    final existing = appState.conversations.single;
    expect(appState.openConversationForProduct('prod_1')?.id, existing.id);
    expect(appState.conversations, hasLength(1));

    appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
    expect(appState.openConversationForProduct('prod_1'), isNull);
  });

  test('images enforce byte limit and guests cannot use chat actions', () {
    expect(
      appState.sendImageMessage(
        conversationId,
        Uint8List(kMaxChatImageBytes + 1),
      ),
      isNotNull,
    );
    expect(
      appState.sendImageMessage(conversationId, Uint8List.fromList([1, 2])),
      isNull,
    );

    appState.currentUser = UserModel(
      id: 'guest_01',
      name: 'ผู้เยี่ยมชม',
      role: UserRole.guest,
    );
    expect(appState.sendTextMessage(conversationId, 'สวัสดี'), isNotNull);
    expect(
      appState.sendImageMessage(conversationId, Uint8List.fromList([1])),
      isNotNull,
    );
    expect(
      appState.proposeMeetup(
        conversationId: conversationId,
        pickupType: PickupType.sellerHome,
        placeLabel: '',
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
      ),
      isNotNull,
    );
    expect(appState.respondMeetup('missing', accept: true), isNotNull);
    expect(appState.shareExactAddress(conversationId), isNotNull);
  });

  test('meetup proposals validate fields and supersede pending proposals', () {
    final past = DateTime.now().subtract(const Duration(minutes: 1));
    final tooFar = DateTime.now().add(
      const Duration(days: kMeetupMaxDaysAhead + 1),
    );
    expect(
      propose(pickupType: PickupType.sellerHome, scheduledAt: past),
      isNotNull,
    );
    expect(
      propose(pickupType: PickupType.sellerHome, scheduledAt: tooFar),
      isNotNull,
    );
    expect(
      propose(
        pickupType: PickupType.suggestedSpot,
        placeLabel: '',
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
      ),
      isNotNull,
    );
    expect(
      propose(
        pickupType: PickupType.agreedSpot,
        placeLabel: 'ลานสาธารณะ',
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
      ),
      isNotNull,
    );

    expect(
      propose(
        pickupType: PickupType.sellerHome,
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
      ),
      isNull,
    );
    final old = appState.meetupAgreements.single;
    expect(old.placeLabel, contains('บ้านผู้ขาย'));
    expect(old.spotLocation, isNull);
    expect(
      propose(
        pickupType: PickupType.agreedSpot,
        placeLabel: 'ลานสาธารณะ',
        spotLocation: GeoLocation(12.61, 102.10),
        scheduledAt: DateTime.now().add(const Duration(days: 2)),
      ),
      isNull,
    );
    expect(
      appState.meetupAgreements
          .firstWhere((agreement) => agreement.id == old.id)
          .status,
      MeetupStatus.superseded,
    );
    expect(appState.meetupAgreements.last.spotLocation, isNotNull);
  });

  test('only responder can respond and stale proposals cannot be accepted', () {
    propose(
      pickupType: PickupType.sellerHome,
      scheduledAt: DateTime.now().add(const Duration(days: 1)),
    );
    final proposal = appState.meetupAgreements.single;
    expect(
      appState.respondMeetup(proposal.id, accept: true),
      contains('ผู้เสนอนัด'),
    );

    propose(
      pickupType: PickupType.suggestedSpot,
      placeLabel: 'ร้านสะดวกซื้อในย่านเมือง',
      spotLocation: appState.pickupPoints.first.location,
      scheduledAt: DateTime.now().add(const Duration(days: 2)),
    );
    expect(
      appState.respondMeetup(proposal.id, accept: true),
      contains('ถูกตอบหรือเปลี่ยน'),
    );
    final latest = appState.meetupAgreements.last;
    appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
    expect(appState.respondMeetup(latest.id, accept: true), isNull);
    expect(
      appState.respondMeetup(latest.id, accept: false),
      contains('ถูกตอบหรือเปลี่ยน'),
    );
  });

  test('accepted meetup unlocks exact location only for that buyer', () {
    expect(appState.getExactLocationFor('prod_1', 'user_01'), isNull);
    expect(appState.shareExactAddress(conversationId), isNotNull);
    propose(
      pickupType: PickupType.sellerHome,
      scheduledAt: DateTime.now().add(const Duration(days: 1)),
    );
    final proposal = appState.meetupAgreements.single;
    expect(proposal.spotLocation, isNull);
    appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
    expect(appState.shareExactAddress(conversationId), isNotNull);
    expect(appState.respondMeetup(proposal.id, accept: true), isNull);
    expect(
      appState.activeAgreementFor(conversationId)?.status,
      MeetupStatus.accepted,
    );
    expect(appState.meetupAgreements.single.spotLocation, isNull);
    expect(appState.shareExactAddress(conversationId), isNull);
    expect(
      appState.conversations.single.messages.last.type.name,
      'addressShare',
    );

    appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
    expect(appState.getExactLocationFor('prod_1', 'user_01'), isNotNull);
    expect(appState.getExactLocationFor('prod_2', 'user_01'), isNull);
    appState.signInVerifiedPhone('0800000003') == PhoneSignInResult.signedIn;
    expect(appState.getExactLocationFor('prod_1', 'user_03'), isNull);
  });

  test(
    'missing seller address asks for manual chat entry without sharing coords',
    () {
      appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
      final product = appState.addListing(
        title: 'Address omitted listing',
        description: '',
        price: 10,
        tradeFor: '',
        type: ListingType.sell,
        category: 'ของใช้ในบ้าน',
        condition: 'สภาพดี',
        exactLocation: appState.currentLocation,
        locationLabel: 'ย่านตัวอย่าง',
        exactAddress: '',
        pickupType: PickupType.sellerHome,
        imageUrl: '',
        productImages: [],
      );
      appState.signInVerifiedPhone('0800000001') == PhoneSignInResult.signedIn;
      final conversation = appState.openConversationForProduct(product.id)!;
      expect(
        appState.proposeMeetup(
          conversationId: conversation.id,
          pickupType: PickupType.sellerHome,
          placeLabel: '',
          scheduledAt: DateTime.now().add(const Duration(days: 1)),
        ),
        isNull,
      );
      final agreement = appState.meetupAgreements.last;
      appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
      expect(appState.respondMeetup(agreement.id, accept: true), isNull);
      final before = appState.conversations
          .firstWhere((item) => item.id == conversation.id)
          .messages
          .length;
      expect(
        appState.shareExactAddress(conversation.id),
        contains('พิมพ์ที่อยู่ในแชทด้วยตนเอง'),
      );
      final after = appState.conversations
          .firstWhere((item) => item.id == conversation.id)
          .messages;
      expect(after.length, before);
      expect(
        after.any((message) => message.type.name == 'addressShare'),
        isFalse,
      );
    },
  );

  group('shop inquiry chats', () {
    final addedUserIds = <String>[];

    UserModel addShop(String id, {bool suspended = false, bool shop = true}) {
      final user = UserModel(
        id: id,
        name: 'owner $id',
        phone: '09${id.hashCode.abs() % 100000000}',
        isSuspended: suspended,
        accountType: shop ? AccountType.shop : AccountType.person,
        shop: shop
            ? ShopProfile(
                shopName: 'ร้าน $id',
                categories: const ['ของใช้ในบ้าน'],
                location: GeoLocation(12.61, 102.10),
                openingHours: const OpeningHours(
                  days: {1: DayHours(openMinute: 540, closeMinute: 1080)},
                ),
              )
            : null,
      );
      appState.users.add(user);
      addedUserIds.add(id);
      return user;
    }

    tearDown(() {
      appState.users.removeWhere((user) => addedUserIds.contains(user.id));
      addedUserIds.clear();
      appState.unblockUser('shop_t1');
    });

    test('opens and reuses a shop inquiry', () {
      final shop = addShop('shop_t1');
      final first = appState.openShopInquiry(shop.id)!;
      expect(first.isShopInquiry, isTrue);
      expect(first.productId, '');
      expect(first.sellerId, shop.id);
      expect(first.buyerId, 'user_01');
      expect(first.peerName, 'ร้าน shop_t1');
      expect(first.messages.single.type.name, 'system');
      expect(appState.openShopInquiry(shop.id)!.id, first.id);
      expect(appState.conversations, hasLength(2));
      expect(appState.conversations.first.id, first.id);
    });

    test(
      'refuses inquiry to self, non-shop, blocked, suspended shop, and guest',
      () {
        final shop = addShop('shop_t1');
        final person = addShop('person_t1', shop: false);
        final suspended = addShop('shop_t2', suspended: true);
        expect(appState.openShopInquiry('user_01'), isNull);
        expect(appState.openShopInquiry(person.id), isNull);
        expect(appState.openShopInquiry('missing'), isNull);
        expect(appState.openShopInquiry(suspended.id), isNull);
        appState.blockUser(shop.id);
        expect(appState.openShopInquiry(shop.id), isNull);
        appState.unblockUser(shop.id);
        appState.currentUser = UserModel(
          id: 'guest_01',
          name: 'ผู้เยี่ยมชม',
          role: UserRole.guest,
        );
        expect(appState.openShopInquiry('user_02'), isNull);
        expect(appState.openShopInquiry(shop.id), isNull);
        expect(appState.conversations, hasLength(1));
      },
    );

    test('a shop cannot open an inquiry with itself', () {
      final shop = addShop('shop_t1');
      appState.currentUser = shop;
      expect(appState.openShopInquiry(shop.id), isNull);
    });

    test('meetup and address sharing are refused in inquiry chats', () {
      final shop = addShop('shop_t1');
      final chat = appState.openShopInquiry(shop.id)!;
      const message = 'แชทสอบถามร้านยังไม่มีสินค้าสำหรับนัดรับ';
      expect(
        appState.proposeMeetup(
          conversationId: chat.id,
          pickupType: PickupType.sellerHome,
          placeLabel: '',
          scheduledAt: DateTime.now().add(const Duration(days: 1)),
        ),
        message,
      );
      expect(appState.shareExactAddress(chat.id), message);
      expect(appState.meetupAgreements, isEmpty);
    });

    test('inquiry chat appears in conversationsForCurrentUser for both', () {
      final shop = addShop('shop_t1');
      final chat = appState.openShopInquiry(shop.id)!;
      expect(
        appState.conversationsForCurrentUser.map((c) => c.id),
        contains(chat.id),
      );
      appState.currentUser = shop;
      expect(
        appState.conversationsForCurrentUser.map((c) => c.id),
        contains(chat.id),
      );
      expect(appState.sendTextMessage(chat.id, 'มีของใหม่ไหม'), isNull);
    });
  });

  test('unread count tracks all message types and clears when opened', () {
    final conversation = appState.conversations.single;
    expect(appState.unreadCountFor(conversation, 'user_02'), 0);
    appState.sendTextMessage(conversationId, 'สอบถามรายละเอียด');
    appState.sendImageMessage(conversationId, Uint8List.fromList([1, 2]));
    propose(
      pickupType: PickupType.sellerHome,
      scheduledAt: DateTime.now().add(const Duration(days: 1)),
    );
    final updated = appState.conversations.single;
    expect(appState.unreadCountFor(updated, 'user_02'), 3);
    appState.signInVerifiedPhone('0800000002') == PhoneSignInResult.signedIn;
    appState.markConversationRead(conversationId);
    expect(
      appState.unreadCountFor(appState.conversations.single, 'user_02'),
      0,
    );
  });

  group('deleting a chat', () {
    ChatConversation chat() =>
        appState.conversations.firstWhere((c) => c.id == conversationId);
    List<String> visibleTexts() => [
      for (final message in appState.visibleMessagesOf(chat()))
        if (message.type != ChatMessageType.system) message.text,
    ];
    void asBuyer() => appState.signInVerifiedPhone('0800000001');
    void asSeller() => appState.signInVerifiedPhone('0800000002');

    setUp(() {
      appState.sendTextMessage(conversationId, 'ยังอยู่ไหม');
      asSeller();
      appState.sendTextMessage(conversationId, 'ยังอยู่');
      asBuyer();
    });

    test('removes it for the member who deleted, not for the other', () {
      expect(appState.deleteConversation(conversationId), isNull);
      expect(appState.conversationsForCurrentUser, isEmpty);
      expect(visibleTexts(), isEmpty);
      asSeller();
      expect(appState.conversationsForCurrentUser, hasLength(1));
      expect(visibleTexts(), ['ยังอยู่ไหม', 'ยังอยู่']);
    });

    test('leaves nothing unread behind', () {
      expect(
        appState.unreadCountFor(chat(), appState.currentUser.id),
        greaterThan(0),
      );
      appState.deleteConversation(conversationId);
      expect(appState.unreadCountFor(chat(), appState.currentUser.id), 0);
      expect(
        appState.notifications.where(
          (n) =>
              n.userId == appState.currentUser.id &&
              n.refId == conversationId &&
              !n.isRead,
        ),
        isEmpty,
      );
    });

    test('a new message brings it back without the old ones', () {
      appState.deleteConversation(conversationId);
      asSeller();
      appState.sendTextMessage(conversationId, 'ลดให้ 50 บาท');
      asBuyer();
      expect(appState.conversationsForCurrentUser, hasLength(1));
      expect(visibleTexts(), ['ลดให้ 50 บาท']);
      expect(appState.unreadCountFor(chat(), appState.currentUser.id), 1);
    });

    test('opening the listing chat again starts clean in the same chat', () {
      appState.deleteConversation(conversationId);
      expect(appState.openConversationForProduct('prod_1')?.id, conversationId);
      // The safety tip stays; an empty chat is not listed until used.
      expect(appState.visibleMessagesOf(chat()), hasLength(1));
      expect(appState.conversationsForCurrentUser, isEmpty);
      appState.sendTextMessage(conversationId, 'สนใจอีกรอบ');
      expect(appState.conversationsForCurrentUser, hasLength(1));
      expect(visibleTexts(), ['สนใจอีกรอบ']);
    });

    test('works on a chat with a blocked member', () {
      final sellerId = chat().sellerId;
      appState.blockUser(sellerId);
      addTearDown(() {
        asBuyer();
        appState.unblockUser(sellerId);
      });
      expect(appState.deleteConversation(conversationId), isNull);
      expect(appState.conversationsForCurrentUser, isEmpty);
    });

    test('is refused to anyone outside the chat', () {
      appState.signInVerifiedPhone('0800000011');
      expect(appState.deleteConversation(conversationId), isNotNull);
      asBuyer();
      expect(visibleTexts(), hasLength(2));
    });

    test('survives saving and loading; other chats store nothing extra', () {
      expect(chat().toJson().containsKey('clearedByUser'), isFalse);
      appState.deleteConversation(conversationId);
      final restored = ChatConversation.fromJson(
        jsonDecode(jsonEncode(chat().toJson())) as Map<String, dynamic>,
      );
      expect(appState.visibleMessagesOf(restored), hasLength(1));
    });
  });

  group('unsending a message', () {
    ChatConversation chat() => appState.conversations.single;
    ChatMessage last() => chat().messages.last;
    Future<String?> unsend(ChatMessage message) =>
        appState.unsendMessage(conversationId, message.id);

    setUp(() => appState.sendTextMessage(conversationId, 'ส่งผิดห้อง'));
    tearDown(() => appState.setClockForTesting(DateTime.now));

    test('removes the words for both members and leaves a trace', () async {
      expect(await unsend(last()), isNull);
      expect(last().type, ChatMessageType.unsent);
      expect(last().text, isEmpty);
      expect(jsonEncode(chat().toJson()), isNot(contains('ส่งผิดห้อง')));
      expect(chat().lastMessage, 'ยกเลิกข้อความแล้ว');
      appState.signInVerifiedPhone('0800000002');
      expect(appState.visibleMessagesOf(chat()).last.text, isEmpty);
    });

    test('removes a picture from the message', () async {
      appState.sendImageMessage(conversationId, Uint8List.fromList([1, 2]));
      expect(await unsend(last()), isNull);
      expect(last().image, isNull);
      expect(last().type, ChatMessageType.unsent);
    });

    test('an older message leaves the chat preview alone', () async {
      final older = last();
      appState.sendTextMessage(conversationId, 'ข้อความใหม่');
      expect(await unsend(older), isNull);
      expect(chat().lastMessage, 'ข้อความใหม่');
      expect(last().text, 'ข้อความใหม่');
    });

    test('works for one hour, not after', () async {
      final sent = last().timestamp;
      appState.setClockForTesting(() => sent.add(const Duration(minutes: 59)));
      expect(appState.canUnsend(chat(), last()), isTrue);
      appState.setClockForTesting(() => sent.add(const Duration(minutes: 61)));
      expect(appState.canUnsend(chat(), last()), isFalse);
      expect(await unsend(last()), contains('1 ชั่วโมง'));
      expect(last().text, 'ส่งผิดห้อง');
    });

    test('is only for the sender, and not for meetups or notices', () async {
      final mine = last();
      expect(await unsend(chat().messages.first), isNotNull);
      propose(
        pickupType: PickupType.suggestedSpot,
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
      );
      expect(last().type, ChatMessageType.meetupProposal);
      expect(await unsend(last()), isNotNull);
      appState.signInVerifiedPhone('0800000002');
      expect(await unsend(mine), isNotNull);
      expect(
        chat().messages.where((m) => m.type == ChatMessageType.unsent),
        isEmpty,
      );
    });

    test('is refused once either member has blocked the other', () async {
      final sellerId = chat().sellerId;
      appState.blockUser(sellerId);
      addTearDown(() => appState.unblockUser(sellerId));
      expect(await unsend(last()), isNotNull);
      expect(last().text, 'ส่งผิดห้อง');
    });

    test('does not bring back messages a member deleted', () async {
      appState.sendTextMessage(conversationId, 'สอง');
      final second = last();
      appState.deleteConversation(conversationId);
      appState.sendTextMessage(conversationId, 'สาม');
      await unsend(second);
      expect(
        [
          for (final m in appState.visibleMessagesOf(chat()))
            if (m.type != ChatMessageType.system) m.text,
        ],
        ['สาม'],
      );
    });
  });
}
