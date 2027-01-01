import 'package:flutter/material.dart';
import '../../models/nearby_product.dart';
import '../../models/product.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/distance.dart';
import '../../widgets/like_button.dart';
import '../../widgets/product_card.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  ListingStatus? _filter;
  final _app = AppState();
  final _favorites = Favorites.instance;
  static const _filters = <ListingStatus?, String>{
    null: 'ทั้งหมด',
    ListingStatus.active: 'ยังว่าง',
    ListingStatus.sold: 'ขายแล้ว',
  };

  List<NearbyProduct> _products() {
    final me = _app.currentUser;
    if (me.isSuspended) return [];
    final visible = {
      for (final p in _app.products)
        if (p.status != ListingStatus.hidden &&
            p.sellerId != me.id &&
            (_filter == null || p.status == _filter) &&
            !_app.areUsersBlocked(me.id, p.sellerId) &&
            !(_app.userById(p.sellerId)?.isSuspended ?? false))
          p.id: p,
    };
    return [
      for (final id in _favorites.newestFirst)
        if (visible[id] case final product?)
          NearbyProduct(
            product: product,
            distanceKm: distanceKm(
              _app.currentLocation,
              product.publicLocation,
            ),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('รายการโปรด')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([_app, _favorites]),
        builder: (_, _) {
          final items = _products();
          return CustomScrollView(
            slivers: [
              if (_favorites.syncFailed)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'ซิงก์รายการโปรดไม่สำเร็จ กรุณาตรวจสอบการเชื่อมต่อแล้วเปิดแอปใหม่',
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                sliver: SliverToBoxAdapter(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final entry in _filters.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _filter == entry.key,
                          onSelected: (_) =>
                              setState(() => _filter = entry.key),
                        ),
                    ],
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.favorite_border_rounded,
                            size: 52,
                            color: AppColors.oceanBlue,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _filter == null
                                ? 'ยังไม่มีรายการโปรด'
                                : 'ไม่มีสินค้าที่ตรงกับตัวกรอง',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: AppFont.strong,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_filter == null)
                            const Text(
                              'แตะหัวใจหรือแตะรูปสินค้าสองครั้งเพื่อเก็บไว้ที่นี่',
                              textAlign: TextAlign.center,
                            )
                          else
                            TextButton(
                              onPressed: () => setState(() => _filter = null),
                              child: const Text('ดูทั้งหมด'),
                            ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  sliver: SliverList.builder(
                    itemCount: productRowCount(items.length),
                    itemBuilder: (_, i) =>
                        ProductRow(products: items, index: i),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
