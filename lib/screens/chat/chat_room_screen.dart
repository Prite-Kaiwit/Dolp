import 'package:flutter/material.dart';
import '../../utils/avatar_image.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../constants/chat_limits.dart';
import '../../models/chat.dart';
import '../../models/meetup_agreement.dart';
import '../../models/product.dart';
import '../../screens/review_safety/report_screen.dart';
import '../../state/app_state.dart';
import '../../state/social.dart';
import '../../theme/app_theme.dart';
import '../../utils/distance.dart';
import '../../utils/meetup_sharing.dart';
import '../../widgets/delete_chat_dialog.dart';
import '../../widgets/product_image.dart';
import '../../widgets/safety_tips_sheet.dart';
import '../../widgets/shop_badge.dart';
import 'meetup_options_screen.dart';
import '../profile/public_user_profile_screen.dart';
import '../../utils/thai_format.dart';

class ChatRoomScreen extends StatefulWidget {
  final ChatConversation conversation;

  /// Pre-fills the message box once when the screen opens; never auto-sent.
  final String? initialDraft;

  const ChatRoomScreen({
    super.key,
    required this.conversation,
    this.initialDraft,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen>
    with WidgetsBindingObserver {
  ChatActivity? _activity;
  bool _resumed = true;
  bool _visible = false;
  late final String _viewer;

  void _connect() {
    _activity?.removeListener(_refreshActivity);
    _activity?.dispose();
    _activity = null;
    final c = widget.conversation;
    final peer = c.buyerId == _viewer ? c.sellerId : c.buyerId;
    if (AppState().currentUser.id == _viewer &&
        !AppState().areUsersBlocked(_viewer, peer)) {
      _activity = Social.instance.openRoom(c.id, _viewer, peer)
        ?..addListener(_refreshActivity);
    }
  }

  void _refreshActivity() {
    if (mounted) setState(() {});
  }

  void _readVisible() {
    if (!mounted ||
        !_resumed ||
        !_visible ||
        !_scrollController.hasClients ||
        _scrollController.position.extentAfter > 20) {
      return;
    }
    final app = AppState();
    if (app.currentUser.id != _viewer) return;
    final c = app.conversations
        .where((c) => c.id == widget.conversation.id)
        .firstOrNull;
    if (c == null || app.areUsersBlocked(c.buyerId, c.sellerId)) return;
    final incoming = app
        .visibleMessagesOf(c)
        .where(
          (m) =>
              m.senderId != _viewer &&
              m.type != ChatMessageType.system &&
              m.type != ChatMessageType.unsent &&
              (m.recipientId == null || m.recipientId == _viewer),
        )
        .lastOrNull;
    if (incoming != null) _activity?.markRead(incoming.id);
    if (app.unreadCountFor(c, _viewer) > 0) app.markConversationRead(c.id);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (!_resumed) {
      _activity?.typing(false);
    } else {
      _readVisible();
    }
  }

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  static const _buyerQuestions = [
    'สินค้านี้ยังอยู่ไหมครับ?',
    'สะดวกนัดรับที่จุดสาธารณะในพื้นที่ไหมครับ?',
    'ของแท้ สภาพตามรูปเลยใช่ไหมครับ?',
  ];

  @override
  void initState() {
    super.initState();
    _viewer = AppState().currentUser.id;
    WidgetsBinding.instance.addObserver(this);
    Social.instance.addListener(_connect);
    _connect();
    _scrollController.addListener(_readVisible);
    final draft = widget.initialDraft;
    if (draft != null) _textController.text = draft;
    _textController.addListener(_onTextChanged);
    // Deferred: these notify listeners, which must not happen while the
    // route that opened this screen is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppState().ensureConversationSafetyMessage(widget.conversation.id);
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
      _readVisible();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Social.instance.removeListener(_connect);
    _activity?.dispose();
    _textController
      ..removeListener(_onTextChanged)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  void _sendMessage([String? messageText]) {
    final appState = AppState();
    final error = appState.sendTextMessage(
      widget.conversation.id,
      messageText ?? _textController.text,
    );
    if (error != null) {
      _showMessage(error);
      return;
    }
    _activity?.typing(false);
    if (messageText == null) _textController.clear();
    _scrollToBottom();
  }

  Future<void> _offerUnsend(ChatMessage message) async {
    final appState = AppState();
    final conversation = appState.conversations.firstWhere(
      (item) => item.id == widget.conversation.id,
      orElse: () => widget.conversation,
    );
    if (appState.canUnsend(conversation, message)) {
      final chosen = await showModalBottomSheet<bool>(
        context: context,
        builder: (context) => SafeArea(
          child: ListTile(
            leading: const Icon(Icons.undo_rounded, color: AppColors.error),
            title: const Text('ยกเลิกข้อความ'),
            subtitle: const Text('หายทั้งสองฝั่ง แต่อีกฝ่ายอาจอ่านไปแล้ว'),
            onTap: () => Navigator.pop(context, true),
          ),
        ),
      );
      if (chosen != true || !mounted) return;
    }
    final error = await appState.unsendMessage(conversation.id, message.id);
    if (error != null && mounted) _showMessage(error);
  }

  Future<void> _deleteChat(ChatConversation conversation) async {
    final deleted = await confirmDeleteChat(context, conversation);
    if (deleted && mounted) Navigator.pop(context);
  }

  String? _sentId;
  void _scrollToBottom() {
    _sentId = AppState().conversations
        .firstWhere((c) => c.id == widget.conversation.id)
        .messages
        .last
        .id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    _visible = ModalRoute.isCurrentOf(context) ?? true;
    if (!_visible) _activity?.typing(false);
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final conversation = appState.conversations.firstWhere(
          (item) => item.id == widget.conversation.id,
          orElse: () => widget.conversation,
        );
        final peer = appState.conversationPeer(conversation);
        final peerName = peer?.displayName ?? conversation.peerName;
        final peerAvatar = peer?.avatarUrl ?? conversation.peerAvatar;
        final peerUserId = appState.currentUser.id == conversation.buyerId
            ? conversation.sellerId
            : conversation.buyerId;
        if (!appState.isLoggedIn ||
            (appState.currentUser.id != conversation.buyerId &&
                appState.currentUser.id != conversation.sellerId)) {
          return const Scaffold(
            body: SafeArea(
              child: Center(child: Text('เข้าสู่ระบบเพื่อเปิดบทสนทนานี้')),
            ),
          );
        }
        final product = appState.products
            .where((item) => item.id == conversation.productId)
            .firstOrNull;
        final agreement = appState.activeAgreementFor(conversation.id);
        final blocked = appState.isBlocked(peerUserId);
        final messages = appState.visibleMessagesOf(conversation);
        final me = appState.currentUser;
        final showStatus =
            !appState.areUsersBlocked(me.id, peerUserId) && me.id == _viewer;
        WidgetsBinding.instance.addPostFrameCallback((_) => _readVisible());
        // A shop answers with its own messages; a buyer asks about the goods.
        final shortcuts = me.id == conversation.sellerId
            ? (me.isShop ? me.quickReplies : const <String>[])
            : (conversation.isShopInquiry ? const <String>[] : _buyerQuestions);

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  foregroundImage: avatarImage(peerAvatar),
                  onForegroundImageError: (_, _) {},
                  child: Text(peerName.isNotEmpty ? peerName[0] : 'U'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PublicUserProfileScreen(userId: peerUserId),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                peerName,
                                style: const TextStyle(
                                  fontSize: AppFont.strong,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (peer?.isShop ?? false) ...[
                              const SizedBox(width: 6),
                              const ShopBadge(),
                            ],
                          ],
                        ),
                        if (showStatus && (_activity?.peerTyping ?? false))
                          const Text(
                            'กำลังพิมพ์…',
                            style: TextStyle(
                              fontSize: AppFont.tiny,
                              color: AppColors.oceanBlueDark,
                            ),
                          )
                        else if (conversation.isShopInquiry)
                          const Text(
                            'สอบถามร้านค้า',
                            style: TextStyle(
                              fontSize: AppFont.tiny,
                              color: AppColors.graySecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'ตัวเลือกแชท',
                onSelected: (value) {
                  if (value == 'profile') {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PublicUserProfileScreen(userId: peerUserId),
                      ),
                    );
                  } else if (value == 'report') {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => ReportScreen(
                          targetUserId: peerUserId,
                          targetName: peerName,
                          productId: conversation.isShopInquiry
                              ? null
                              : conversation.productId,
                        ),
                      ),
                    );
                  } else if (value == 'block') {
                    final error = appState.blockUser(peerUserId);
                    _showMessage(error ?? 'บล็อกผู้ใช้แล้ว');
                  } else if (value == 'safety') {
                    showSafetyTipsSheet(context, force: true);
                  } else if (value == 'delete') {
                    _deleteChat(conversation);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'profile',
                    child: Text('ดูโปรไฟล์ผู้ใช้'),
                  ),
                  const PopupMenuItem(
                    value: 'report',
                    child: Text('รายงานผู้ใช้'),
                  ),
                  if (!appState.hasBlocked(peerUserId))
                    const PopupMenuItem(
                      value: 'block',
                      child: Text('บล็อกผู้ใช้'),
                    ),
                  if (!conversation.isShopInquiry)
                    const PopupMenuItem(
                      value: 'safety',
                      child: Text('คำแนะนำก่อนนัดรับ'),
                    ),
                  const PopupMenuItem(value: 'delete', child: Text('ลบแชท')),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (!conversation.isShopInquiry)
                  _buildProductSummary(conversation, product, agreement),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      Widget bubble = _buildMessageBubble(
                        message,
                        peerName,
                        peerAvatar,
                      );
                      if (showStatus &&
                          message.senderId == me.id &&
                          message.type != ChatMessageType.unsent &&
                          message.id == _activity?.readId) {
                        bubble = Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            bubble,
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text(
                                'อ่านแล้ว',
                                style: TextStyle(
                                  color: AppColors.oceanBlueDark,
                                  fontSize: AppFont.tiny,
                                ),
                              ),
                            ),
                          ],
                        );
                      }
                      if (message.id != _sentId ||
                          MediaQuery.disableAnimationsOf(context)) {
                        return bubble;
                      }
                      return TweenAnimationBuilder<double>(
                        key: ValueKey(message.id),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 340),
                        curve: Curves.easeOutCubic,
                        onEnd: () {
                          if (_sentId == message.id) _sentId = null;
                        },
                        builder: (_, t, child) => Opacity(
                          opacity: t,
                          child: Transform.translate(
                            offset: Offset(12, 22) * (1 - t),
                            child: child,
                          ),
                        ),
                        child: bubble,
                      );
                    },
                  ),
                ),
                if (blocked)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'แชทนี้ยังเปิดอ่านได้ แต่ส่งข้อความไม่ได้เนื่องจากผู้ใช้บล็อกกัน',
                      style: TextStyle(color: AppColors.warningDark),
                    ),
                  ),
                if (!blocked && shortcuts.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        for (final text in shortcuts)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              tooltip: text,
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 240,
                                ),
                                child: Text(
                                  text,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: AppFont.small,
                                  ),
                                ),
                              ),
                              onPressed: () => _sendMessage(text),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (!blocked) _buildInputBar(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProductSummary(
    ChatConversation conversation,
    ProductModel? product,
    MeetupAgreement? agreement,
  ) {
    final appState = AppState();
    final distance = product == null
        ? null
        : distanceKm(appState.currentLocation, product.publicLocation);
    final isSeller = product?.sellerId == appState.currentUser.id;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.grayLine)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.small),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: ProductImage(
                    source: conversation.productImage,
                    fallbackUrl: conversation.productImageUrl,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conversation.productTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: AppFont.small,
                      ),
                    ),
                    Text(
                      conversation.productPrice == 0
                          ? 'ฟรี'
                          : formatBaht(conversation.productPrice),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.oceanBlue,
                        fontSize: AppFont.small,
                      ),
                    ),
                    if (distance != null)
                      Text(
                        formatDistance(distance),
                        style: const TextStyle(
                          fontSize: AppFont.tiny,
                          color: AppColors.graySecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (product != null)
                OutlinedButton(
                  onPressed: () => showMeetupOptionsSheet(
                    context,
                    conversation: conversation,
                    product: product,
                  ),
                  child: const Text('นัดรับ'),
                ),
            ],
          ),
          if (agreement != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.successPale,
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${formatMeetingDay(agreement.scheduledAt)} '
                    '${formatThaiClock(agreement.scheduledAt)} น. '
                    'ที่${agreement.placeLabel}',
                    style: const TextStyle(fontSize: AppFont.tiny),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        final appState = AppState();
                        await shareMeetupAgreement(
                          agreement: agreement,
                          partnerName:
                              appState
                                  .userById(conversation.peerId)
                                  ?.displayName ??
                              conversation.peerName,
                          productTitle: conversation.productTitle,
                        );
                      },
                      icon: const Icon(Icons.share_outlined, size: 18),
                      label: const Text('แชร์แผนนัด'),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (isSeller && agreement != null) ...[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('share-exact-address'),
                onPressed: () => _confirmShareAddress(conversation),
                icon: const Icon(Icons.location_on_outlined),
                label: const Text('ส่งที่อยู่จริง'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    final trimmed = _textController.text.trim();
    final remaining = kMaxChatMessageLength - _textController.text.length;
    final showCount = remaining <= 100;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.grayLine)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'แนบรูปภาพ',
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: _showImageSourceOptions,
          ),
          Expanded(
            child: TextField(
              controller: _textController,
              onChanged: (text) => _activity?.typing(
                _visible && _resumed && text.trim().isNotEmpty,
              ),
              minLines: 1,
              maxLines: 4,
              maxLength: kMaxChatMessageLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              buildCounter:
                  (
                    context, {
                    required currentLength,
                    required isFocused,
                    required maxLength,
                  }) => showCount
                  ? Text(
                      'เหลือ $remaining ตัวอักษร',
                      style: TextStyle(
                        fontSize: AppFont.tiny,
                        color: remaining < 0
                            ? AppColors.error
                            : AppColors.graySecondary,
                      ),
                    )
                  : null,
              decoration: const InputDecoration(
                hintText: 'พิมพ์ข้อความ...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(
                    Radius.circular(AppRadius.large),
                  ),
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                isDense: true,
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          IconButton(
            tooltip: 'ส่งข้อความ',
            onPressed: trimmed.isEmpty ? null : () => _sendMessage(),
            icon: const Icon(Icons.send_rounded, color: AppColors.oceanBlue),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(
    ChatMessage message,
    String peerName,
    String peerAvatar,
  ) {
    if (message.recipientId != null &&
        message.recipientId != AppState().currentUser.id &&
        message.senderId != AppState().currentUser.id) {
      return const SizedBox.shrink();
    }
    if (message.type == ChatMessageType.system || message.isSystemPrompt) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.grayBg,
              borderRadius: BorderRadius.circular(AppRadius.medium),
            ),
            child: Text(
              message.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.graySecondary,
                fontSize: AppFont.tiny,
              ),
            ),
          ),
        ),
      );
    }

    final isMe = message.senderId == AppState().currentUser.id;
    if (message.type == ChatMessageType.meetupProposal) {
      return _buildMeetupMessage(message, isMe);
    }

    final unsent = message.type == ChatMessageType.unsent;
    final content = switch (message.type) {
      ChatMessageType.unsent => const Text(
        kUnsentMessageLabel,
        style: TextStyle(
          color: AppColors.graySecondary,
          fontSize: AppFont.small,
        ),
      ),
      ChatMessageType.image => _buildImageMessage(message),
      ChatMessageType.addressShare => _buildAddressMessage(message),
      _ => Text(
        message.text,
        style: TextStyle(
          color: isMe ? Colors.white : AppColors.deepNavy,
          fontSize: AppFont.body,
        ),
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 14,
              foregroundImage: avatarImage(peerAvatar),
              onForegroundImageError: (_, _) {},
              child: Text(
                peerName.isNotEmpty ? peerName[0] : 'U',
                style: const TextStyle(fontSize: AppFont.tiny),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: GestureDetector(
              onLongPress:
                  isMe &&
                      (message.type == ChatMessageType.text ||
                          message.type == ChatMessageType.image)
                  ? () => _offerUnsend(message)
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: unsent
                      ? AppColors.white
                      : message.type == ChatMessageType.addressShare
                      ? AppColors.success
                      : isMe
                      ? AppColors.oceanBlue
                      : AppColors.grayBg,
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                  border: isMe && !unsent
                      ? null
                      : Border.all(color: AppColors.grayLine),
                ),
                child: content,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMeetupMessage(ChatMessage message, bool isMe) {
    final agreement = AppState().meetupAgreements
        .where((item) => item.id == message.meetupId)
        .firstOrNull;
    if (agreement == null) return const SizedBox.shrink();
    final canRespond =
        !isMe &&
        agreement.status == MeetupStatus.proposed &&
        agreement.responderId == AppState().currentUser.id;
    final isFinal = agreement.status != MeetupStatus.proposed;
    return Opacity(
      opacity:
          agreement.status == MeetupStatus.superseded ||
              agreement.status == MeetupStatus.declined
          ? 0.62
          : 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Card(
              color: AppColors.white,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.event_available_outlined),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'ข้อเสนอนัดรับ',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Text(
                          _statusLabel(agreement.status),
                          style: const TextStyle(fontSize: AppFont.tiny),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('วิธีรับ: ${agreement.pickupType.label}'),
                    Text('สถานที่: ${agreement.placeLabel}'),
                    Text('เวลา: ${formatThaiDayTime(agreement.scheduledAt)}'),
                    if (agreement.note.isNotEmpty)
                      Text('หมายเหตุ: ${agreement.note}'),
                    if (canRespond) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () =>
                                  _respondMeetup(agreement, accept: true),
                              child: const Text('ตกลง'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  _respondMeetup(agreement, accept: false),
                              child: const Text('ขอเปลี่ยน'),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (isFinal && agreement.status == MeetupStatus.accepted)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text('นัดหมายนี้ได้รับการยืนยันแล้ว'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageMessage(ChatMessage message) {
    final image = message.image;
    if (image?.bytes == null) return const Text('ไม่สามารถแสดงรูปภาพได้');
    return GestureDetector(
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(),
            body: Center(
              child: InteractiveViewer(child: ProductImage(source: image)),
            ),
          ),
        ),
      ),
      child: SizedBox(
        width: 220,
        height: 180,
        child: ProductImage(source: image),
      ),
    );
  }

  Widget _buildAddressMessage(ChatMessage message) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        message.text,
        style: const TextStyle(color: Colors.white, fontSize: AppFont.body),
      ),
      TextButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: message.text));
          if (mounted) _showMessage('คัดลอกที่อยู่แล้ว');
        },
        icon: const Icon(Icons.copy, color: Colors.white, size: 16),
        label: const Text('คัดลอก', style: TextStyle(color: Colors.white)),
      ),
    ],
  );

  Future<void> _respondMeetup(
    MeetupAgreement agreement, {
    required bool accept,
  }) async {
    final error = AppState().respondMeetup(agreement.id, accept: accept);
    if (error != null) {
      _showMessage(error);
      return;
    }
    if (accept) {
      await showSafetyTipsSheet(context);
    } else {
      final appState = AppState();
      final conversation = appState.conversations.firstWhere(
        (item) => item.id == agreement.conversationId,
      );
      final product = appState.products.firstWhere(
        (item) => item.id == agreement.productId,
      );
      await showMeetupOptionsSheet(
        context,
        conversation: conversation,
        product: product,
      );
    }
  }

  Future<void> _confirmShareAddress(ChatConversation conversation) async {
    final peer = AppState().conversationPeer(conversation);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ส่งที่อยู่จริง?'),
        content: Text(
          'ที่อยู่นี้จะถูกส่งให้ ${peer?.displayName ?? conversation.peerName}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ส่งที่อยู่'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final error = AppState().shareExactAddress(conversation.id);
    if (error != null) _showMessage(error);
  }

  Future<void> _showImageSourceOptions() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('เลือกจากคลังรูป'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('ถ่ายภาพ'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      final error = AppState().sendImageMessage(widget.conversation.id, bytes);
      if (error != null) {
        _showMessage(error);
      } else {
        _scrollToBottom();
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      final code = error.code.toLowerCase();
      _showMessage(
        code.contains('denied') || code.contains('permission')
            ? 'ไม่ได้รับอนุญาตให้เข้าถึงกล้องหรือรูปภาพ'
            : 'ไม่สามารถเลือกรูปภาพได้: ${error.message ?? error.code}',
      );
    }
  }

  String _statusLabel(MeetupStatus status) {
    switch (status) {
      case MeetupStatus.proposed:
        return 'รอตอบรับ';
      case MeetupStatus.accepted:
        return 'ตกลงแล้ว';
      case MeetupStatus.declined:
        return 'ปฏิเสธ';
      case MeetupStatus.superseded:
        return 'มีข้อเสนอใหม่';
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
