import 'package:flutter/material.dart';

import '../models/nearby_product.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/distance.dart';
import '../utils/shop_hours.dart';
import 'shop_product_tile.dart';
import 'shop_visuals.dart';
import 'app_parts.dart';

/// Search result for a nearby shop, with up to two goods that fit the search.
class ShopResultCard extends StatelessWidget {
  final NearbyShop nearbyShop;

  /// Now, already in Thailand time.
  final DateTime thaiTime;

  /// What the customer searched for; empty when browsing.
  final String query;
  final VoidCallback onTap;
  final VoidCallback onAsk;

  const ShopResultCard({
    super.key,
    required this.nearbyShop,
    required this.thaiTime,
    required this.onTap,
    required this.onAsk,
    this.query = '',
  });

  @override
  Widget build(BuildContext context) {
    final shop = nearbyShop.shop;
    final goods = nearbyShop.matchingListings.take(2).toList();
    final status = shopStatus(shop.shop!, thaiTime);
    final askForQuery = query.isNotEmpty && goods.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.large),
          onTap: onTap,
          child: Row(
            children: [
              ShopAvatar(
                avatarUrl: shop.avatarUrl,
                size: 66,
                open: status.isOpen,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppFont.strong,
                        height: 1.3,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      status.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: shopStatusColor(status.state),
                      ),
                    ),
                    _ratingAndDistance(shop.rating, shop.reviewCount),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (goods.isNotEmpty) ...[
          const SizedBox(height: 13),
          TwoColumnRows(
            children: [
              for (final product in goods)
                ShopProductTile(
                  nearby: NearbyProduct(
                    product: product,
                    distanceKm: distanceKm(
                      AppState().currentLocation,
                      product.publicLocation,
                    ),
                  ),
                  imageAspectRatio: 1.8,
                ),
            ],
          ),
        ],
        const SizedBox(height: 13),
        FilledButton.icon(
          style: softButtonStyle,
          onPressed: onAsk,
          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
          label: Text(
            askForQuery ? 'ถามร้านว่ามี$queryไหม' : 'ทักถามร้าน',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _ratingAndDistance(double rating, int reviewCount) {
    final distance = formatDistance(nearbyShop.distanceKm);
    return Row(
      children: [
        if (reviewCount > 0) ...[
          const Icon(Icons.star_rounded, size: 16, color: AppColors.warning),
          const SizedBox(width: 3),
        ],
        Flexible(
          child: Text(
            reviewCount > 0
                ? '${rating.toStringAsFixed(1)}, $distance'
                : distance,
            style: const TextStyle(
              fontSize: AppFont.small,
              color: AppColors.graySecondary,
            ),
          ),
        ),
      ],
    );
  }
}
