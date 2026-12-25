import 'package:flutter/material.dart';

import '../../models/product.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/distance.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/product_image.dart';
import 'order_summary_screen.dart';
import '../../utils/thai_format.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final groups = <String, List<ProductModel>>{};
        for (final item in appState.cartItems) {
          groups.putIfAbsent(item.sellerId, () => []).add(item);
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('ตะกร้าของฉัน'),
            actions: [
              if (groups.isNotEmpty)
                TextButton(
                  onPressed: appState.clearCart,
                  child: const Text('ล้างตะกร้า'),
                ),
            ],
          ),
          body: groups.isEmpty
              ? const EmptyNote(
                  icon: Icons.shopping_cart_outlined,
                  title: 'ยังไม่มีของในตะกร้า',
                  detail: 'กดใส่ตะกร้าจากหน้าสินค้าที่อยากได้',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                  children: [
                    if (groups.length > 1) ...[
                      const NoticeBox(
                        icon: Icons.info_outline_rounded,
                        text: 'สินค้าอยู่คนละที่ ต้องนัดรับแยกกัน',
                      ),
                      const SizedBox(height: 14),
                    ],
                    for (final MapEntry(key: sellerId, value: items)
                        in groups.entries) ...[
                      _seller(context, appState, sellerId, items),
                      const SizedBox(height: 14),
                    ],
                  ],
                ),
          bottomNavigationBar: groups.isEmpty
              ? null
              : BottomActionBar(
                  child: _totalRow(
                    'ยอดรวมในตะกร้า',
                    _total(appState, appState.cartItems),
                    size: AppFont.heading,
                  ),
                ),
        );
      },
    );
  }

  /// What would really be paid: goods that can no longer be bought are left
  /// out.
  static double _total(AppState appState, List<ProductModel> items) => items
      .where((item) => appState.cartItemUnavailableReason(item) == null)
      .fold(0, (sum, item) => sum + item.price);

  Widget _seller(
    BuildContext context,
    AppState appState,
    String sellerId,
    List<ProductModel> items,
  ) {
    final blocked = items.any(
      (item) => appState.cartItemUnavailableReason(item) != null,
    );
    final distance = distanceKm(
      appState.currentLocation,
      items.first.publicLocation,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.large),
        border: Border.all(color: AppColors.grayLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            appState.sellerDisplayName(sellerId, items.first.sellerName),
            style: const TextStyle(
              fontSize: AppFont.strong,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'อยู่ห่างจากคุณประมาณ ${formatDistanceShort(distance)}',
            style: const TextStyle(
              fontSize: AppFont.small,
              color: AppColors.graySecondary,
            ),
          ),
          const SizedBox(height: 14),
          for (final item in items) _item(appState, item),
          const Divider(height: 20),
          _totalRow('ยอดรวมผู้ขายนี้', _total(appState, items)),
          const SizedBox(height: 12),
          if (blocked) ...[
            Text(
              appState.isShopClosedByOwner(sellerId)
                  ? 'สั่งซื้อได้เมื่อร้านเปิดอีกครั้ง'
                  : 'นำรายการที่ซื้อไม่ได้ออกก่อน จึงจะสั่งซื้อได้',
              style: const TextStyle(
                fontSize: AppFont.small,
                color: AppColors.graySecondary,
              ),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton(
            onPressed: blocked
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => OrderSummaryScreen(sellerId: sellerId),
                    ),
                  ),
            child: const Text('ตกลงซื้อกับผู้ขายนี้'),
          ),
        ],
      ),
    );
  }

  Widget _item(AppState appState, ProductModel item) {
    final reason = appState.cartItemUnavailableReason(item);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Opacity(
            opacity: reason == null ? 1 : 0.5,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: SizedBox.square(
                dimension: 62,
                child: ProductImage.forProduct(item),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  item.type == ListingType.donate
                      ? 'ฟรี'
                      : formatBaht(item.price),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: reason == null
                        ? AppColors.deepNavy
                        : AppColors.graySecondary,
                    decoration: reason == null
                        ? null
                        : TextDecoration.lineThrough,
                  ),
                ),
                if (reason != null)
                  Text(
                    reason,
                    style: const TextStyle(
                      fontSize: AppFont.small,
                      fontWeight: FontWeight.w600,
                      color: AppColors.error,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'นำออกจากตะกร้า',
            onPressed: () => appState.removeFromCart(item.id),
            icon: const Icon(
              Icons.close_rounded,
              color: AppColors.graySecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(
    String label,
    double amount, {
    double size = AppFont.strong,
  }) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(label),
        Text(
          formatBaht(amount),
          style: TextStyle(fontSize: size, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}
