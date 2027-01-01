import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../../constants/app_info.dart';
import '../../constants/community_areas.dart';
import '../../models/geo_location.dart';
import '../../models/product.dart';
import '../../screens/auth/login_screen.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/distance.dart';
import '../../utils/shop_hours.dart';
import '../../utils/thai_time.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/custom_search_bar.dart';
import '../../widgets/nearby_products_map.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shop_front_card.dart';
import '../order/cart_screen.dart';
import '../profile/notifications_screen.dart';
import '../profile/shop_profile_screen.dart';
import 'search_filter_screen.dart';
import 'favorites_screen.dart';
import '../../widgets/dolphin_refresh.dart';

class HomeFeedScreen extends StatefulWidget {
  /// Source of "now" for shop opening status; defaults to [DateTime.now].
  final DateTime Function()? clock;

  const HomeFeedScreen({super.key, this.clock});

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  static const _filters = ['ทั้งหมด', 'ขาย', 'แลกเปลี่ยน', 'ส่งต่อฟรี'];

  String _selectedFilter = _filters.first;
  double _selectedRadiusKm = kDefaultRadiusKm;
  bool _showMap = false;

  @override
  Widget build(BuildContext context) {
    final appState = AppState();

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final products = appState.productsNearby(
          radiusKm: _selectedRadiusKm,
          type: _listingTypeFor(_selectedFilter),
        );
        final now = (widget.clock ?? DateTime.now)();
        final openShops = appState.shopsNearby(
          radiusKm: _selectedRadiusKm,
          openNowOnly: true,
          now: now,
        );
        final listed = !_showMap && products.isNotEmpty;

        // Back closes the map first, but only while this tab is on screen.
        return PopScope(
          canPop: !_showMap || !Visibility.of(context),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _showMap && Visibility.of(this.context)) {
              setState(() => _showMap = false);
            }
          },
          child: Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              toolbarHeight: MediaQuery.textScalerOf(
                context,
              ).scale(60).clamp(60.0, 88.0),
              titleSpacing: 18,
              title: _areaButton(appState),
              actions: [
                if (appState.isLoggedIn)
                  IconButton(
                    tooltip: appState.unreadNotificationCount > 0
                        ? 'การแจ้งเตือนใหม่ ${appState.unreadNotificationCount}'
                        : 'การแจ้งเตือน',
                    onPressed: () => _open(const NotificationsScreen()),
                    icon: Badge(
                      smallSize: 8,
                      backgroundColor: AppColors.error,
                      isLabelVisible: appState.unreadNotificationCount > 0,
                      child: const Icon(Icons.notifications_outlined),
                    ),
                  ),
                IconButton(
                  tooltip: 'รายการโปรด',
                  icon: const Icon(Icons.favorite_border_rounded),
                  onPressed: () => _open(const FavoritesScreen()),
                ),
                IconButton(
                  tooltip: 'ตะกร้า',
                  onPressed: () => _open(const CartScreen()),
                  icon: Badge.count(
                    count: appState.cartItems.length,
                    backgroundColor: AppColors.oceanBlue,
                    isLabelVisible: appState.cartItems.isNotEmpty,
                    child: const Icon(Icons.shopping_bag_outlined),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                DolphinRefresh(
                  onRefresh: () async {
                    await Future.wait([
                      appState.reloadFromStore(),
                      Future<void>.delayed(const Duration(milliseconds: 700)),
                    ]);
                    if (mounted) setState(() {});
                  },
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                  sliver: SliverToBoxAdapter(
                    child: CustomSearchBar(
                      readOnly: true,
                      onTap: () => _open(const SearchFilterScreen()),
                    ),
                  ),
                ),
                if (openShops.isNotEmpty)
                  SliverToBoxAdapter(child: _buildOpenShops(openShops, now)),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionHeading(
                          'ของใกล้คุณ',
                          actionLabel: _showMap ? 'ดูเป็นรายการ' : 'ดูบนแผนที่',
                          onAction: () => setState(() => _showMap = !_showMap),
                        ),
                        const SizedBox(height: 4),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final filter in _filters)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(filter),
                                    selected: _selectedFilter == filter,
                                    onSelected: (_) => setState(
                                      () => _selectedFilter = filter,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                  sliver: listed
                      ? SliverList.builder(
                          itemCount: productRowCount(products.length),
                          itemBuilder: (_, index) =>
                              ProductRow(products: products, index: index),
                        )
                      : SliverToBoxAdapter(
                          child: _showMap
                              ? NearbyProductsMap(
                                  products: products,
                                  userLocation: appState.currentLocation,
                                  radiusKm: _selectedRadiusKm,
                                )
                              : _buildEmptyState(),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _open(Widget screen) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => screen));

  /// Where the member is looking and how far, in one place. Tap to change.
  Widget _areaButton(AppState appState) {
    final approximate = appState.isLocationApproximate;
    return Row(
      children: [
        const BrandLogo(size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: InkWell(
            key: const ValueKey('home-area'),
            borderRadius: BorderRadius.circular(AppRadius.small),
            onTap: () => _showAreaPicker(appState),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        approximate
                            ? 'ตั้งพื้นที่ของคุณ'
                            : appState.currentUser.homeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: AppFont.strong),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
                  ],
                ),
                Text(
                  'ของในระยะ ${_selectedRadiusKm.toInt()} กม.'
                  '${approximate ? ' จากตำแหน่งโดยประมาณ' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppFont.small,
                    fontWeight: FontWeight.normal,
                    color: AppColors.graySecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOpenShops(List<NearbyShop> shops, DateTime now) {
    final thaiTime = toThaiTime(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
          child: SectionHeading(
            'ร้านที่เปิดอยู่ตอนนี้',
            actionLabel: 'ดูทั้งหมด',
            onAction: () => _open(
              SearchFilterScreen(startWithOpenShops: true, clock: widget.clock),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (final (index, nearby) in shops.take(10).indexed) ...[
                if (index > 0) const SizedBox(width: 22),
                ShopStripItem(
                  name: nearby.shop.displayName,
                  avatarUrl: nearby.shop.avatarUrl,
                  status: shopStatus(nearby.shop.shop!, thaiTime),
                  place: formatDistanceShort(nearby.distanceKm),
                  goods: nearby.matchingListings,
                  onTap: () => _open(
                    ShopProfileScreen(
                      shopUserId: nearby.shop.id,
                      clock: widget.clock,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final nextRadius = kRadiusOptionsKm
        .where((radius) => radius > _selectedRadiusKm)
        .firstOrNull;
    return EmptyNote(
      icon: Icons.location_searching_rounded,
      title: nextRadius == null
          ? 'ไม่มีสินค้าในพื้นที่นี้'
          : 'ยังไม่มีสินค้าในรัศมี ${_selectedRadiusKm.toInt()} กม.',
      action: nextRadius == null
          ? null
          : FilledButton(
              style: softButtonStyle,
              onPressed: () => setState(() => _selectedRadiusKm = nextRadius),
              child: const Text('ขยายรัศมี'),
            ),
    );
  }

  ListingType? _listingTypeFor(String filter) {
    switch (filter) {
      case 'ขาย':
        return ListingType.sell;
      case 'แลกเปลี่ยน':
        return ListingType.trade;
      case 'ส่งต่อฟรี':
        return ListingType.donate;
      default:
        return null;
    }
  }

  Future<void> _showAreaPicker(AppState appState) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _AreaPickerSheet(
        radiusKm: _selectedRadiusKm,
        currentLabel: appState.currentUser.homeLabel,
        // A guest has no account to keep an area on.
        canSetArea: appState.isLoggedIn,
        onLogin: () {
          Navigator.pop(sheetContext);
          _open(const LoginScreen());
        },
        onSave: (radiusKm, area) {
          setState(() => _selectedRadiusKm = radiusKm);
          if (area != null) {
            appState.updateCurrentUserArea(
              latitude: area.location.lat,
              longitude: area.location.lng,
              label: area.label,
            );
          }
          Navigator.pop(sheetContext);
        },
      ),
    );
  }
}

class _AreaPickerSheet extends StatefulWidget {
  final double radiusKm;
  final String currentLabel;
  final bool canSetArea;
  final VoidCallback onLogin;

  /// [area] is null when only the distance changed.
  final void Function(double radiusKm, CommunityArea? area) onSave;

  const _AreaPickerSheet({
    required this.radiusKm,
    required this.currentLabel,
    required this.canSetArea,
    required this.onLogin,
    required this.onSave,
  });

  @override
  State<_AreaPickerSheet> createState() => _AreaPickerSheetState();
}

class _AreaPickerSheetState extends State<_AreaPickerSheet> {
  late double _radiusKm = widget.radiusKm;
  late CommunityArea? _selectedArea = kDemoCommunityAreas
      .where((area) => widget.canSetArea && area.label == widget.currentLabel)
      .firstOrNull;
  bool _isLoading = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: [
                  const SectionHeading('ดูของในระยะ'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final radius in kRadiusOptionsKm)
                        ChoiceChip(
                          label: Text('${radius.toInt()} กม.'),
                          selected: radius == _radiusKm,
                          onSelected: (_) => setState(() => _radiusKm = radius),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const SectionHeading('จากพื้นที่'),
                  const SizedBox(height: 6),
                  if (widget.canSetArea)
                    ..._areaOptions()
                  else ...[
                    const Text(
                      'ตอนนี้ใช้ตำแหน่งโดยประมาณ '
                      'เข้าสู่ระบบเพื่อตั้งพื้นที่ของคุณเอง',
                      style: TextStyle(color: AppColors.graySecondary),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: widget.onLogin,
                        child: const Text('เข้าสู่ระบบ'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                onPressed: () => widget.onSave(
                  _radiusKm,
                  _selectedArea?.label == widget.currentLabel
                      ? null
                      : _selectedArea,
                ),
                child: const Text('ใช้พื้นที่นี้'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _areaOptions() => [
    FilledButton.icon(
      style: softButtonStyle,
      onPressed: _isLoading ? null : _useCurrentLocation,
      icon: _isLoading
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.my_location_rounded),
      label: Text(_isLoading ? 'กำลังค้นหาตำแหน่ง...' : 'ใช้ตำแหน่งปัจจุบัน'),
    ),
    if (_error != null)
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          _error!,
          style: const TextStyle(
            color: AppColors.error,
            fontSize: AppFont.small,
          ),
        ),
      ),
    RadioGroup<CommunityArea>(
      groupValue: _selectedArea,
      onChanged: (value) => setState(() => _selectedArea = value),
      child: Column(
        children: [
          for (final area in kDemoCommunityAreas)
            RadioListTile<CommunityArea>(
              value: area,
              title: Text(area.label),
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.oceanBlue,
            ),
        ],
      ),
    ),
  ];

  Future<void> _useCurrentLocation() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => _error = 'กรุณาเปิดบริการตำแหน่งของอุปกรณ์');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(
          () => _error = 'ไม่ได้รับอนุญาตให้ใช้ตำแหน่ง เลือกพื้นที่เองได้',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      widget.onSave(
        _radiusKm,
        CommunityArea(
          label: 'ตำแหน่งปัจจุบัน',
          location: GeoLocation(position.latitude, position.longitude),
        ),
      );
    } on LocationServiceDisabledException {
      if (mounted) setState(() => _error = 'กรุณาเปิดบริการตำแหน่งของอุปกรณ์');
    } on PermissionDeniedException {
      if (mounted) {
        setState(
          () => _error = 'ไม่ได้รับอนุญาตให้ใช้ตำแหน่ง เลือกพื้นที่เองได้',
        );
      }
    } on PermissionDefinitionsNotFoundException {
      if (mounted) {
        setState(() => _error = 'ยังไม่ได้ตั้งค่าการขอสิทธิ์ตำแหน่งของแอป');
      }
    } on TimeoutException {
      if (mounted) {
        setState(() => _error = 'ค้นหาตำแหน่งไม่สำเร็จ กรุณาลองอีกครั้ง');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? 'ไม่สามารถอ่านตำแหน่งได้');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
