import 'package:flutter/material.dart';
import 'following_screen.dart';

import '../../models/nearby_product.dart';
import '../../models/review.dart';
import '../../models/shop_profile.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/distance.dart';
import '../../utils/shop_hours.dart';
import '../../utils/thai_time.dart';
import '../../widgets/shop_product_tile.dart';
import '../../widgets/shop_visuals.dart';
import '../../widgets/app_parts.dart';
import '../auth/login_screen.dart';
import '../chat/chat_room_screen.dart';
import '../review_safety/report_screen.dart';

const String kDefaultShopInquiryDraft = 'สวัสดีครับ สอบถามสินค้าหน่อยครับ';

/// Starts (or reopens) an inquiry chat with a shop. Guests are sent to login.
void startShopInquiry(
  BuildContext context,
  AppState appState,
  String shopUserId, {
  String? draft,
}) {
  if (!appState.isLoggedIn) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
    return;
  }
  final conversation = appState.openShopInquiry(shopUserId);
  if (conversation == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ไม่สามารถเริ่มบทสนทนานี้ได้')),
    );
    return;
  }
  Navigator.push<void>(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ChatRoomScreen(
        conversation: conversation,
        initialDraft: draft ?? kDefaultShopInquiryDraft,
      ),
    ),
  );
}

const int _firstProducts = 4;
const int _firstReviews = 3;

enum _InfoPanel { hours, map }

/// Public storefront of a shop account: one page to scroll, with the ask
/// button always in reach.
class ShopProfileScreen extends StatefulWidget {
  final String shopUserId;
  final String? inquiryDraft;

  /// Source of "now" (defaults to [DateTime.now]); converted to Thailand time.
  final DateTime Function()? clock;

  const ShopProfileScreen({
    super.key,
    required this.shopUserId,
    this.inquiryDraft,
    this.clock,
  });

  @override
  State<ShopProfileScreen> createState() => _ShopProfileScreenState();
}

class _ShopProfileScreenState extends State<ShopProfileScreen> {
  final _appState = AppState();
  final _scroll = ScrollController();
  final _reviewsKey = GlobalKey();
  _InfoPanel? _panel;
  bool _showAllProducts = false;
  bool _showAllReviews = false;
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // By now the awning and the shop's name have left the top.
      final scrolled = _scroll.offset > 72;
      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        final user = _appState.userById(widget.shopUserId);
        final shop = user?.shop;
        if (user == null || !user.isShop || shop == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('หน้าร้าน')),
            body: const Center(child: Text('ไม่พบข้อมูลร้านค้านี้')),
          );
        }
        final thaiTime = toThaiTime((widget.clock ?? DateTime.now)());
        final status = shopStatus(shop, thaiTime);
        final isOwnShop = _appState.currentUser.id == user.id;
        final canAsk =
            !isOwnShop &&
            !_appState.areUsersBlocked(_appState.currentUser.id, user.id);

        return Scaffold(
          body: CustomScrollView(
            controller: _scroll,
            slivers: [
              _appBar(user, status, isOwnShop: isOwnShop),
              SliverToBoxAdapter(
                child: ShopAwning(open: status.isOpen, height: 38, stripes: 11),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _identity(user, shop, status),
                      if (canAsk && !user.isSuspended) ...[
                        const SizedBox(height: 12),
                        FollowShopButton(user),
                      ],
                      const SizedBox(height: 16),
                      _openingStatus(status),
                      const SizedBox(height: 6),
                      ShopDayTimeline(
                        hours: shop.openingHours,
                        thaiTime: thaiTime,
                        closedByOwner: shop.isClosedByOwnerAt(thaiTime),
                      ),
                      const SizedBox(height: 12),
                      _infoButtons(),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.topCenter,
                        child: _panelContent(shop),
                      ),
                      const SizedBox(height: 22),
                      ..._products(user),
                      const SizedBox(height: 28),
                      ..._reviews(user),
                      const SizedBox(height: 28),
                      ..._about(shop),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: canAsk ? _askBar(user, status) : null,
        );
      },
    );
  }

  Widget _appBar(
    UserModel user,
    ShopHoursStatus status, {
    required bool isOwnShop,
  }) {
    final foreground = _scrolled ? AppColors.deepNavy : AppColors.white;
    return SliverAppBar(
      pinned: true,
      backgroundColor: _scrolled
          ? AppColors.white
          : shopSignColor(open: status.isOpen),
      foregroundColor: foreground,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: foreground),
      actionsIconTheme: IconThemeData(color: foreground),
      title: _scrolled ? Text(user.displayName) : null,
      actions: [if (!isOwnShop) _menu(user)],
    );
  }

  Widget _menu(UserModel user) {
    final blocked = _appState.hasBlocked(user.id);
    return PopupMenuButton<VoidCallback>(
      tooltip: 'ตัวเลือกเพิ่มเติม',
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ReportScreen(
                targetUserId: user.id,
                targetName: user.displayName,
              ),
            ),
          ),
          child: const Text('รายงานผู้ใช้'),
        ),
        PopupMenuItem(
          value: () => _toggleBlock(user, blocked: blocked),
          child: Text(blocked ? 'ปลดบล็อก' : 'บล็อก'),
        ),
      ],
    );
  }

  void _toggleBlock(UserModel user, {required bool blocked}) {
    final error = blocked
        ? _appState.unblockUser(user.id)
        : _appState.blockUser(user.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? (blocked ? 'ปลดบล็อกแล้ว' : 'บล็อกร้านนี้แล้ว')),
      ),
    );
  }

  Widget _identity(UserModel user, ShopProfile shop, ShopHoursStatus status) {
    final distance = formatDistance(
      distanceKm(_appState.currentLocation, shop.location),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.displayName,
                style: const TextStyle(
                  fontSize: AppFont.title,
                  height: 1.3,
                  fontWeight: FontWeight.bold,
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.small),
                onTap: _scrollToReviews,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: _rating(user),
                ),
              ),
              Text(
                shop.locationLabel.isEmpty
                    ? distance
                    : '$distance, ${shop.locationLabel}',
                style: const TextStyle(
                  fontSize: AppFont.small,
                  color: AppColors.graySecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        ShopAvatar(avatarUrl: user.avatarUrl, size: 78, open: status.isOpen),
      ],
    );
  }

  Widget _rating(UserModel user) {
    const muted = TextStyle(
      fontSize: AppFont.small,
      color: AppColors.graySecondary,
    );
    if (user.reviewCount == 0) {
      return const Text('ยังไม่มีรีวิว', style: muted);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 19, color: AppColors.warning),
        const SizedBox(width: 4),
        Text(
          user.rating.toStringAsFixed(1),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text('จาก ${user.reviewCount} รีวิว', style: muted)),
      ],
    );
  }

  void _scrollToReviews() {
    final target = _reviewsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Widget _openingStatus(ShopHoursStatus status) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(
            status.label,
            style: TextStyle(
              fontSize: AppFont.heading,
              fontWeight: FontWeight.bold,
              color: shopStatusColor(status.state),
            ),
          ),
          if (status.detail != null)
            Text(
              status.detail!,
              style: const TextStyle(
                fontSize: AppFont.small,
                color: AppColors.graySecondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _infoButtons() {
    Widget button(_InfoPanel panel, IconData icon, String label) {
      final selected = _panel == panel;
      return Expanded(
        child: Semantics(
          button: true,
          expanded: selected,
          child: Material(
            color: selected ? AppColors.aquaPale : AppColors.grayBg,
            borderRadius: BorderRadius.circular(AppRadius.medium),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              onTap: () => setState(() => _panel = selected ? null : panel),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 19, color: AppColors.oceanBlue),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: AppFont.small,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 19,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        button(_InfoPanel.hours, Icons.schedule_rounded, 'ทั้งสัปดาห์'),
        const SizedBox(width: 10),
        button(_InfoPanel.map, Icons.place_outlined, 'แผนที่ร้าน'),
      ],
    );
  }

  Widget _panelContent(ShopProfile shop) => switch (_panel) {
    null => const SizedBox(width: double.infinity),
    _InfoPanel.map => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: ShopLocationMap(location: shop.location),
    ),
    _InfoPanel.hours => Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (days, hours) in weeklyHours(shop.openingHours))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(days)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hours,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          const Text(
            'ตามเวลาที่ร้านแจ้ง',
            style: TextStyle(
              fontSize: AppFont.tiny,
              color: AppColors.graySecondary,
            ),
          ),
        ],
      ),
    ),
  };

  List<Widget> _products(UserModel user) {
    final listings = [
      for (final product in _appState.activeListingsOf(user.id))
        NearbyProduct(
          product: product,
          distanceKm: distanceKm(
            _appState.currentLocation,
            product.publicLocation,
          ),
        ),
    ];
    final shown = _showAllProducts ? listings : listings.take(_firstProducts);
    return [
      const _Heading('สินค้าของร้าน'),
      const SizedBox(height: 10),
      if (listings.isEmpty)
        const _EmptyNote('ร้านนี้ยังไม่มีสินค้าที่เปิดขาย')
      else
        TwoColumnRows(
          children: [
            for (final nearby in shown)
              ShopProductTile(
                key: ValueKey('shop-product-${nearby.product.id}'),
                nearby: nearby,
              ),
          ],
        ),
      if (shown.length < listings.length) ...[
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: softButtonStyle,
            onPressed: () => setState(() => _showAllProducts = true),
            child: Text('ดูสินค้าทั้งหมด ${listings.length} รายการ'),
          ),
        ),
      ],
    ];
  }

  List<Widget> _reviews(UserModel user) {
    final reviews = _appState.reviewsForUser(user.id);
    final shown = _showAllReviews ? reviews : reviews.take(_firstReviews);
    return [
      _Heading('รีวิวจากลูกค้า', key: _reviewsKey),
      if (reviews.isEmpty) const _EmptyNote('ยังไม่มีรีวิว'),
      for (final review in shown) _review(review),
      if (shown.length < reviews.length)
        TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => setState(() => _showAllReviews = true),
          child: Text('อ่านรีวิวทั้งหมด ${reviews.length} รายการ'),
        ),
    ];
  }

  Widget _review(ReviewModel review) {
    final reviewer = _appState.userById(review.reviewerId);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.grayLine)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                reviewer?.displayName ?? 'ผู้ใช้ชุมชน',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Semantics(
                label: '${review.rating} ดาว',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(
                        Icons.star_rounded,
                        size: 17,
                        color: i <= review.rating
                            ? AppColors.warning
                            : AppColors.grayLine,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            review.comment.isEmpty ? review.tags.join(', ') : review.comment,
          ),
        ],
      ),
    );
  }

  List<Widget> _about(ShopProfile shop) => [
    const _Heading('เกี่ยวกับร้าน'),
    const SizedBox(height: 6),
    if (shop.description.trim().isNotEmpty) ...[
      Text(shop.description),
      const SizedBox(height: 10),
    ],
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final category in shop.categories)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.grayBg,
              borderRadius: BorderRadius.circular(AppRadius.medium),
            ),
            child: Text(
              category,
              style: const TextStyle(fontSize: AppFont.small),
            ),
          ),
      ],
    ),
  ];

  Widget _askBar(UserModel user, ShopHoursStatus status) => BottomActionBar(
    child: FilledButton.icon(
      onPressed: () => startShopInquiry(
        context,
        _appState,
        user.id,
        draft: widget.inquiryDraft,
      ),
      icon: const Icon(Icons.chat_bubble_outline_rounded),
      label: Text(status.isOpen ? 'ทักถามร้าน' : 'ฝากข้อความถึงร้าน'),
    ),
  );
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: const TextStyle(
        fontSize: AppFont.heading,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

class _EmptyNote extends StatelessWidget {
  final String text;

  const _EmptyNote(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(text, style: const TextStyle(color: AppColors.graySecondary)),
  );
}
