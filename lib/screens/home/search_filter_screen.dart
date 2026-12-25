import 'package:flutter/material.dart';

import '../../constants/app_info.dart';
import '../../constants/categories.dart';
import '../../models/nearby_product.dart';
import '../../models/product.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/thai_time.dart';
import '../../widgets/custom_search_bar.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shop_result_card.dart';
import '../profile/shop_profile_screen.dart';
import '../../utils/thai_format.dart';

class SearchFilterScreen extends StatefulWidget {
  /// Source of "now" for shop opening status; defaults to [DateTime.now].
  final DateTime Function()? clock;

  /// Starts on the shops tab, showing only shops that are open now.
  final bool startWithOpenShops;

  const SearchFilterScreen({
    super.key,
    this.clock,
    this.startWithOpenShops = false,
  });

  @override
  State<SearchFilterScreen> createState() => _SearchFilterScreenState();
}

class _SearchFilterScreenState extends State<SearchFilterScreen> {
  static const _all = 'ทั้งหมด';
  static const _fullPriceRange = RangeValues(0, 1000000);
  static const _categories = [_all, ...kListingCategories];
  static const _types = [_all, 'ขาย', 'แลกเปลี่ยน', 'ส่งต่อฟรี'];

  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = _all;
  String _selectedType = _all;
  double _radiusKm = kDefaultRadiusKm;
  RangeValues _priceRange = _fullPriceRange;
  SortBy _sortBy = SortBy.nearest;
  late bool _shopsMode = widget.startWithOpenShops;
  late bool _openNowOnly = widget.startWithOpenShops;
  SellerKind _sellerKind = SellerKind.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) => _buildScreen(appState),
    );
  }

  Widget _buildScreen(AppState appState) {
    final products = appState.productsNearby(
      radiusKm: _radiusKm,
      category: _categoryFilter,
      type: _listingTypeFor(_selectedType),
      minPrice: _priceRange.start > 0 ? _priceRange.start : null,
      maxPrice: _priceRange.end < _fullPriceRange.end ? _priceRange.end : null,
      query: _searchController.text,
      sortBy: _sortBy,
      sellerKind: _sellerKind,
    );
    final allShops = appState.shopsNearby(
      radiusKm: _radiusKm,
      query: _query.isEmpty ? null : _query,
      category: _categoryFilter,
      now: (widget.clock ?? DateTime.now)(),
    );
    final shops = _openNowOnly
        ? allShops.where((shop) => shop.isOpenNow).toList()
        : allShops;

    return Scaffold(
      appBar: AppBar(title: const Text('ค้นหา')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: CustomSearchBar(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                onClear: _searchController.text.isEmpty
                    ? null
                    : () => setState(_searchController.clear),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _buildTabs(products.length, shops.length),
            ),
            if (_shopsMode)
              Align(alignment: Alignment.centerLeft, child: _buildShopFilters())
            else
              Align(
                alignment: Alignment.centerLeft,
                child: _buildProductFilters(),
              ),
            if (!_shopsMode) _buildActiveFilters(),
            const SizedBox(height: 8),
            Expanded(
              child: _shopsMode
                  ? _buildShopResults(
                      appState,
                      shops,
                      hiddenClosed: allShops.length - shops.length,
                    )
                  : _buildProductResults(products),
            ),
          ],
        ),
      ),
    );
  }

  String get _query => _searchController.text.trim();

  String? get _categoryFilter =>
      _selectedCategory == _all ? null : _selectedCategory;

  Widget _buildProductResults(List<NearbyProduct> results) {
    if (results.isEmpty) return _buildEmptyState();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      itemCount: productRowCount(results.length),
      itemBuilder: (_, index) => ProductRow(products: results, index: index),
    );
  }

  Widget _buildTabs(int productCount, int shopCount) {
    Widget tab({required bool shops, required String label}) {
      final selected = _shopsMode == shops;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            key: ValueKey(shops ? 'search-tab-shops' : 'search-tab-products'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _shopsMode = shops),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: selected ? AppColors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.medium),
                boxShadow: [
                  if (selected)
                    BoxShadow(
                      color: AppColors.deepNavy.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                ],
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppFont.strong,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                  color: selected
                      ? AppColors.deepNavy
                      : AppColors.graySecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.grayBg,
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Row(
        children: [
          tab(shops: false, label: 'สินค้า $productCount'),
          tab(shops: true, label: 'ร้านค้า $shopCount'),
        ],
      ),
    );
  }

  Widget _buildShopFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          FilterChip(
            label: const Text('เปิดอยู่ตอนนี้'),
            selected: _openNowOnly,
            onSelected: (value) => setState(() => _openNowOnly = value),
          ),
          const SizedBox(width: 8),
          _categoryMenu(),
          const SizedBox(width: 8),
          _FilterMenu<double>(
            label: '${_radiusKm.toInt()} กม.',
            options: [
              for (final radius in kRadiusOptionsKm)
                (radius, '${radius.toInt()} กม.'),
            ],
            onSelected: (value) => setState(() => _radiusKm = value),
          ),
        ],
      ),
    );
  }

  static const _sortLabels = {
    SortBy.nearest: 'ใกล้สุด',
    SortBy.newest: 'ใหม่สุด',
    SortBy.priceAsc: 'ราคาต่ำไปสูง',
    SortBy.priceDesc: 'ราคาสูงไปต่ำ',
  };

  static const _sellerLabels = {
    SellerKind.all: 'ผู้ขายทุกแบบ',
    SellerKind.shops: 'เฉพาะร้านค้า',
    SellerKind.people: 'เฉพาะบุคคล',
  };

  Widget _buildProductFilters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Row(
      children: [
        ActionChip(
          avatar: const Icon(Icons.tune_rounded, color: AppColors.oceanBlue),
          label: const Text('ตัวกรอง'),
          onPressed: _openFilterModal,
        ),
        const SizedBox(width: 8),
        _FilterMenu<SortBy>(
          label: _sortLabels[_sortBy]!,
          options: [
            for (final entry in _sortLabels.entries) (entry.key, entry.value),
          ],
          onSelected: (value) => setState(() => _sortBy = value),
        ),
        const SizedBox(width: 8),
        _categoryMenu(),
        const SizedBox(width: 8),
        _FilterMenu<SellerKind>(
          label: _sellerLabels[_sellerKind]!,
          active: _sellerKind != SellerKind.all,
          options: [
            for (final entry in _sellerLabels.entries) (entry.key, entry.value),
          ],
          onSelected: (value) => setState(() => _sellerKind = value),
        ),
      ],
    ),
  );

  Widget _categoryMenu() => _FilterMenu<String>(
    label: _selectedCategory == _all ? 'ทุกหมวด' : _selectedCategory,
    active: _selectedCategory != _all,
    options: [
      for (final category in _categories)
        (category, category == _all ? 'ทุกหมวด' : category),
    ],
    onSelected: (value) => setState(() => _selectedCategory = value),
  );

  Widget _buildShopResults(
    AppState appState,
    List<NearbyShop> shops, {
    required int hiddenClosed,
  }) {
    if (shops.isEmpty && hiddenClosed == 0) {
      return _buildEmptyState(shops: true);
    }
    final thaiTime = toThaiTime((widget.clock ?? DateTime.now)());
    final draft = _query.isEmpty ? null : 'สวัสดีครับ มี $_query ไหมครับ';
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: shops.length + (hiddenClosed > 0 ? 1 : 0),
      separatorBuilder: (_, _) => const Divider(height: 40),
      itemBuilder: (context, index) {
        if (index == shops.length) {
          return _buildHiddenClosed(hiddenClosed, noneOpen: shops.isEmpty);
        }
        final nearby = shops[index];
        return ShopResultCard(
          nearbyShop: nearby,
          thaiTime: thaiTime,
          query: _query,
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ShopProfileScreen(
                shopUserId: nearby.shop.id,
                clock: widget.clock,
                inquiryDraft: draft,
              ),
            ),
          ),
          onAsk: () =>
              startShopInquiry(context, appState, nearby.shop.id, draft: draft),
        );
      },
    );
  }

  Widget _buildHiddenClosed(int count, {required bool noneOpen}) => Row(
    children: [
      Expanded(
        child: Text(
          noneOpen
              ? 'ตอนนี้ไม่มีร้านเปิด ซ่อนร้านที่ปิดอยู่ $count ร้าน'
              : 'ซ่อนร้านที่ปิดอยู่ $count ร้าน',
          style: const TextStyle(color: AppColors.graySecondary),
        ),
      ),
      TextButton(
        onPressed: () => setState(() => _openNowOnly = false),
        child: const Text('แสดง'),
      ),
    ],
  );

  Widget _buildActiveFilters() {
    final filters = <Widget>[];
    if (_radiusKm != kDefaultRadiusKm) {
      filters.add(
        _buildActiveBadge(
          'รัศมี ${_radiusKm.toInt()} กม.',
          () => setState(() => _radiusKm = kDefaultRadiusKm),
        ),
      );
    }
    if (_selectedType != _all) {
      filters.add(
        _buildActiveBadge(
          'ประเภท: $_selectedType',
          () => setState(() => _selectedType = _all),
        ),
      );
    }
    if (_priceRange != _fullPriceRange) {
      filters.add(
        _buildActiveBadge(
          '${formatBaht(_priceRange.start.roundToDouble())}–${formatBaht(_priceRange.end.roundToDouble())}',
          () => setState(() => _priceRange = _fullPriceRange),
        ),
      );
    }
    if (filters.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(spacing: 6, runSpacing: 4, children: filters),
      ),
    );
  }

  Widget _buildActiveBadge(String label, VoidCallback onRemove) {
    return InputChip(
      label: Text(
        label,
        style: const TextStyle(
          fontSize: AppFont.tiny,
          color: AppColors.deepNavy,
          fontWeight: FontWeight.w600,
        ),
      ),
      onDeleted: onRemove,
      deleteIconColor: AppColors.deepNavy,
      backgroundColor: AppColors.aquaPale,
      visualDensity: VisualDensity.compact,
      side: BorderSide.none,
    );
  }

  Widget _buildEmptyState({bool shops = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 52,
              color: AppColors.graySecondary,
            ),
            const SizedBox(height: 12),
            Text(
              shops
                  ? 'ไม่พบร้านค้าตามเงื่อนไขที่ค้นหา'
                  : 'ไม่พบสินค้าตามเงื่อนไขที่ค้นหา',
              style: const TextStyle(
                fontSize: AppFont.strong,
                fontWeight: FontWeight.bold,
                color: AppColors.deepNavy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'ลองปรับคำค้นหาหรือเปลี่ยนตัวกรองดูนะครับ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppFont.small,
                color: AppColors.graySecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _resetFilters,
              child: const Text('ล้างตัวกรองทั้งหมด'),
            ),
          ],
        ),
      ),
    );
  }

  void _openFilterModal() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.8,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'ตัวกรองสินค้า',
                    style: TextStyle(
                      fontSize: AppFont.heading,
                      fontWeight: FontWeight.bold,
                      color: AppColors.deepNavy,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(sheetContext),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'รัศมีค้นหา',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: AppFont.body,
                ),
              ),
              Slider(
                value: _radiusKm,
                min: 1,
                max: 20,
                divisions: 19,
                label: '${_radiusKm.toInt()} กม.',
                activeColor: AppColors.aqua,
                onChanged: (value) {
                  setModalState(() => _radiusKm = value);
                  setState(() {});
                },
              ),
              Text(
                '${_radiusKm.toInt()} กม.',
                style: const TextStyle(color: AppColors.graySecondary),
              ),
              const SizedBox(height: 16),
              const Text(
                'ประเภทประกาศ',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: AppFont.body,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _types.map((type) {
                  final selected = _selectedType == type;
                  return ChoiceChip(
                    label: Text(type),
                    selected: selected,
                    onSelected: (_) {
                      setModalState(() => _selectedType = type);
                      setState(() {});
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Text(
                'ช่วงราคา (${formatBaht(_priceRange.start.roundToDouble())} - ${formatBaht(_priceRange.end.roundToDouble())})',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: AppFont.body,
                ),
              ),
              RangeSlider(
                values: _priceRange,
                min: _fullPriceRange.start,
                max: _fullPriceRange.end,
                divisions: 100,
                activeColor: AppColors.aqua,
                inactiveColor: AppColors.grayLine,
                labels: RangeLabels(
                  formatBaht(_priceRange.start.roundToDouble()),
                  formatBaht(_priceRange.end.roundToDouble()),
                ),
                onChanged: (values) {
                  setModalState(() => _priceRange = values);
                  setState(() {});
                },
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () {
                  _resetFilters();
                  setModalState(() {});
                },
                child: const Text('ล้างตัวกรองทั้งหมด'),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('ใช้ตัวกรองนี้'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      _selectedCategory = _all;
      _selectedType = _all;
      _radiusKm = kDefaultRadiusKm;
      _priceRange = _fullPriceRange;
      _sortBy = SortBy.nearest;
      _openNowOnly = false;
      _sellerKind = SellerKind.all;
    });
  }

  ListingType? _listingTypeFor(String type) {
    switch (type) {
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
}

/// A chip that opens a short menu of choices.
class _FilterMenu<T> extends StatelessWidget {
  final String label;
  final List<(T, String)> options;
  final ValueChanged<T> onSelected;

  /// Something other than "everything" is picked.
  final bool active;

  const _FilterMenu({
    required this.label,
    required this.options,
    required this.onSelected,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.white : AppColors.deepNavy;
    return PopupMenuButton<T>(
      tooltip: '',
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final (value, text) in options)
          PopupMenuItem(value: value, child: Text(text)),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: active ? AppColors.deepNavy : AppColors.grayBg,
          borderRadius: BorderRadius.circular(AppRadius.large),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w500, color: color),
            ),
            const SizedBox(width: 3),
            Icon(Icons.expand_more_rounded, size: 18, color: color),
          ],
        ),
      ),
    );
  }
}
