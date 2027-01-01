import 'package:flutter/material.dart';
import 'like_button.dart';

import '../models/nearby_product.dart';
import '../models/product.dart';
import '../screens/home/product_detail_screen.dart';
import 'product_image.dart';
import '../theme/app_theme.dart';
import '../utils/thai_format.dart';

String listingPriceLabel(ProductModel product) => switch (product.type) {
  ListingType.donate => 'ส่งต่อฟรี',
  ListingType.trade => 'แลก / ${formatBaht(product.price)}',
  ListingType.sell => formatBaht(product.price),
};

/// One item on a shop's shelf: photo, name and price. The shop around it
/// already says who sells it and where.
class ShopProductTile extends StatelessWidget {
  final NearbyProduct nearby;
  final double imageAspectRatio;

  const ShopProductTile({
    super.key,
    required this.nearby,
    this.imageAspectRatio = 1.3,
  });

  @override
  Widget build(BuildContext context) {
    final product = nearby.product;
    final tag = (context, product.id);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.large),
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(
            product: product,
            heroTag: tag,
            nearbyDistanceKm: nearby.distanceKm,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.large),
            child: AspectRatio(
              aspectRatio: imageAspectRatio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LikeablePhoto(
                    productId: product.id,
                    heroTag: tag,
                    child: ProductImage.forProduct(product),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: LikeButton(product.id, key: ValueKey(product.id)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            product.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: AppFont.body, height: 1.35),
          ),
          Text(
            listingPriceLabel(product),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppFont.strong,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lays [children] out two to a row, each row as tall as it needs.
class TwoColumnRows extends StatelessWidget {
  final List<Widget> children;

  const TwoColumnRows({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: children[i]),
            const SizedBox(width: 14),
            Expanded(
              child: i + 1 < children.length
                  ? children[i + 1]
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ],
    ],
  );
}
