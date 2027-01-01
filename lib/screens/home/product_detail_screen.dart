import 'package:flutter/material.dart';
import '../../widgets/like_button.dart';
import '../../widgets/sea_motion.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/product.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/avatar_image.dart';
import '../../utils/distance.dart';
import '../../utils/shop_hours.dart';
import '../../utils/thai_format.dart';
import '../../utils/thai_time.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/nearby_products_map.dart';
import '../../widgets/order_status_badge.dart';
import '../../widgets/product_image.dart';
import '../../widgets/shop_badge.dart';
import '../auth/login_screen.dart';
import '../chat/chat_room_screen.dart';
import '../order/cart_screen.dart';
import '../profile/public_user_profile_screen.dart';
import '../profile/shop_profile_screen.dart';
import '../review_safety/report_screen.dart';
import 'my_listings_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final ProductModel product;
  final double? nearbyDistanceKm;
  final Object? heroTag;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.nearbyDistanceKm,
    this.heroTag,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final _appState = AppState();
  final _scroll = ScrollController();
  int _photo = 0;

  /// The photo has left the top, so the bar needs its own background.
  final _photoKey = GlobalKey();
  final _cartKey = GlobalKey();
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final scrolled = _scroll.offset > _photoHeight - 120;
      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double get _photoHeight => (MediaQuery.sizeOf(context).width / 1.12).clamp(
    0,
    MediaQuery.sizeOf(context).height * 0.6,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _appState,
    builder: (context, _) {
      final product =
          _appState.products
              .where((item) => item.id == widget.product.id)
              .firstOrNull ??
          widget.product;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: Stack(
            children: [
              ListView(
                controller: _scroll,
                padding: EdgeInsets.zero,
                children: [
                  _photos(product),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                    child: _details(product),
                  ),
                ],
              ),
              _topBar(product),
            ],
          ),
          bottomNavigationBar: _footer(product),
        ),
      );
    },
  );

  Widget _photos(ProductModel product) {
    final count = product.productImages.isEmpty
        ? 1
        : product.productImages.length;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        bottom: Radius.circular(AppRadius.sheet),
      ),
      child: SizedBox(
        key: _photoKey,
        height: _photoHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              itemCount: count,
              onPageChanged: (index) => setState(() => _photo = index),
              itemBuilder: (context, index) => LikeablePhoto(
                productId: product.id,
                heroTag: index == 0 ? widget.heroTag : null,
                child: ProductImage.forProduct(product, index: index),
              ),
            ),
            if (product.type != ListingType.sell)
              Positioned(
                left: 18,
                bottom: 18,
                child: ListingTypeBadge(type: product.type),
              ),
            if (count > 1)
              Positioned(
                right: 18,
                bottom: 18,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  child: Text(
                    'รูป ${_photo + 1}/$count',
                    style: const TextStyle(
                      fontSize: AppFont.small,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(ProductModel product) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    color: _scrolled ? AppColors.white : AppColors.white.withValues(alpha: 0),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Row(
          children: [
            if (Navigator.canPop(context))
              _roundButton(
                child: IconButton(
                  tooltip: 'กลับ',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: _scrolled
                  ? Text(
                      product.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppFont.strong,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            LikeButton(product.id),
            const SizedBox(width: 8),
            _roundButton(
              child: IconButton(
                tooltip: 'แชร์ประกาศ',
                onPressed: () => _share(product),
                icon: const Icon(Icons.ios_share_rounded, size: 21),
              ),
            ),
            if (product.sellerId != _appState.currentUser.id) ...[
              const SizedBox(width: 8),
              _roundButton(
                child: PopupMenuButton<void>(
                  tooltip: 'ตัวเลือกเพิ่มเติม',
                  icon: const Icon(Icons.more_vert_rounded),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      onTap: () => _open(
                        ReportScreen(
                          targetUserId: product.sellerId,
                          targetName: _sellerName(product),
                          productId: product.id,
                        ),
                      ),
                      child: const Text('รายงานประกาศนี้'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _roundButton({required Widget child}) => Material(
    color: AppColors.white,
    shape: const CircleBorder(),
    elevation: _scrolled ? 0 : 2,
    shadowColor: AppColors.deepNavy.withValues(alpha: 0.3),
    clipBehavior: Clip.antiAlias,
    child: SizedBox.square(dimension: 44, child: child),
  );

  Future<void> _share(ProductModel product) => SharePlus.instance.share(
    ShareParams(
      text:
          '${product.title}\n'
          '${product.type == ListingType.donate ? 'ส่งต่อฟรี' : formatBaht(product.price)}\n'
          '${product.locationLabel}\n'
          'ดูประกาศนี้ได้ในแอป Dolp',
    ),
  );

  String _sellerName(ProductModel product) =>
      _appState.sellerDisplayName(product.sellerId, product.sellerName);

  Widget _details(ProductModel product) {
    final distance =
        widget.nearbyDistanceKm ??
        distanceKm(_appState.currentLocation, product.publicLocation);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                product.type == ListingType.donate
                    ? 'ส่งต่อฟรี'
                    : formatBaht(product.price),
                style: const TextStyle(
                  fontSize: AppFont.figure,
                  height: 1.3,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                product.condition,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        Text(
          product.title,
          style: const TextStyle(
            fontSize: AppFont.heading,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(
              Icons.place_outlined,
              size: 20,
              color: AppColors.oceanBlue,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: formatDistanceShort(distance),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(
                      text: '  ${product.locationLabel}',
                      style: const TextStyle(color: AppColors.graySecondary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _seller(product),
        if (product.type == ListingType.trade &&
            product.tradeFor.isNotEmpty) ...[
          const SizedBox(height: 12),
          NoticeBox(
            icon: Icons.swap_horiz_rounded,
            text: 'อยากแลกกับ ${product.tradeFor}',
            color: AppColors.listingExchange,
            background: AppColors.listingExchangePale,
          ),
        ],
        if (product.description.trim().isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(product.description, style: const TextStyle(height: 1.6)),
        ],
        const SizedBox(height: 24),
        const SectionHeading('นัดรับ'),
        const SizedBox(height: 6),
        const Row(
          children: [
            Icon(Icons.shield_outlined, size: 20),
            SizedBox(width: 8),
            Expanded(child: Text('ดูของก่อนจ่ายเงินทุกครั้ง')),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.large),
          child: PublicLocationPreview(publicLocation: product.publicLocation),
        ),
        const SizedBox(height: 10),
        Text(
          product.pickupType.label,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const Text(
          'แผนที่แสดงจุดโดยประมาณ ที่อยู่จริงตกลงและแชร์กันในแชท',
          style: TextStyle(
            fontSize: AppFont.small,
            color: AppColors.graySecondary,
          ),
        ),
      ],
    );
  }

  Widget _seller(ProductModel product) {
    final seller = _appState.userById(product.sellerId);
    final name = _sellerName(product);
    final isShop = seller?.isShop ?? false;
    final reviews = seller?.reviewCount ?? product.sellerReviewCount;
    final rating = seller?.rating ?? product.sellerRating;
    return Material(
      color: AppColors.grayBg,
      borderRadius: BorderRadius.circular(AppRadius.large),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.large),
        onTap: () => _open(
          isShop
              ? ShopProfileScreen(shopUserId: product.sellerId)
              : PublicUserProfileScreen(userId: product.sellerId),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: AppColors.aquaPale,
                foregroundImage: seller == null
                    ? null
                    : avatarImage(seller.avatarUrl),
                onForegroundImageError: seller == null ? null : (_, _) {},
                child: Text(
                  name.isNotEmpty ? name[0] : '?',
                  style: const TextStyle(
                    fontSize: AppFont.strong,
                    fontWeight: FontWeight.bold,
                    color: AppColors.oceanBlue,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (seller?.phoneVerified ?? false)
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 17,
                            color: AppColors.success,
                            semanticLabel: 'ยืนยันเบอร์โทรแล้ว',
                          ),
                        if (isShop) const ShopBadge(),
                      ],
                    ),
                    if (reviews == 0)
                      const Text(
                        'ยังไม่มีรีวิว',
                        style: TextStyle(
                          fontSize: AppFont.small,
                          color: AppColors.graySecondary,
                        ),
                      )
                    else
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 17,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            rating.toStringAsFixed(1),
                            style: const TextStyle(
                              fontSize: AppFont.small,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              ' จาก $reviews รีวิว',
                              style: const TextStyle(
                                fontSize: AppFont.small,
                                color: AppColors.graySecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.graySecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Why this cannot be ordered now, or null when it can.
  String? _blockedReason(ProductModel product) {
    if (product.status == ListingStatus.reserved) return 'มีคนนัดซื้อแล้ว';
    if (product.status == ListingStatus.sold) return 'ขายไปแล้ว';
    if (product.status == ListingStatus.hidden) return 'ประกาศนี้ถูกซ่อนอยู่';
    if (!_appState.isShopClosedByOwner(product.sellerId)) return null;
    final shop = _appState.userById(product.sellerId)!.shop!;
    final detail = shopStatus(shop, toThaiTime(DateTime.now())).detail;
    return 'ร้านปิดชั่วคราว${shop.closure?.reopensOn == null ? '' : ' $detail'} '
        'ทักแชทถามไว้ก่อนได้';
  }

  Widget _footer(ProductModel product) {
    if (product.sellerId == _appState.currentUser.id) {
      return BottomActionBar(
        child: FilledButton(
          onPressed: () => _open(const MyListingsScreen()),
          child: const Text('จัดการประกาศของฉัน'),
        ),
      );
    }
    final blocked = _blockedReason(product);
    return BottomActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (blocked != null) ...[
            Text(
              blocked,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.warning,
              ),
            ),
            const SizedBox(height: 10),
          ],
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _smallAction(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'แชท',
                  onPressed: () => _chat(product),
                ),
                const SizedBox(width: 8),
                _smallAction(
                  icon: Icons.add_shopping_cart_rounded,
                  label: 'ใส่ตะกร้า',
                  onPressed: blocked == null
                      ? () {
                          if (_addToCart(product)) {
                            HapticFeedback.lightImpact();
                            flyToCart(
                              context,
                              _photoKey,
                              _cartKey,
                              ProductImage.forProduct(product, index: _photo),
                            );
                            _say('ใส่ตะกร้าแล้ว');
                          }
                        }
                      : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: blocked == null
                        ? () {
                            if (_addToCart(product)) _open(const CartScreen());
                          }
                        : null,
                    child: Text(switch (product.type) {
                      ListingType.donate => 'ขอนัดรับฟรี',
                      ListingType.trade => 'ขอนัดแลกเปลี่ยน',
                      ListingType.sell => 'ขอนัดซื้อ',
                    }, textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallAction({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: AppColors.aquaPale,
      foregroundColor: AppColors.oceanBlueDark,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      minimumSize: const Size(60, 52),
    ),
    onPressed: onPressed,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          key: icon == Icons.add_shopping_cart_rounded ? _cartKey : null,
          size: 21,
        ),
        Text(label, style: const TextStyle(fontSize: AppFont.tiny)),
      ],
    ),
  );

  bool _addToCart(ProductModel product) {
    final error = _appState.addToCart(product);
    if (error != null) _say(error);
    return error == null;
  }

  void _chat(ProductModel product) {
    if (!_appState.isLoggedIn) {
      _open(const LoginScreen());
      return;
    }
    final conversation = _appState.openConversationForProduct(product.id);
    if (conversation == null) {
      _say('ไม่สามารถเริ่มบทสนทนานี้ได้');
      return;
    }
    _open(ChatRoomScreen(conversation: conversation));
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _open(Widget screen) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => screen));
}
