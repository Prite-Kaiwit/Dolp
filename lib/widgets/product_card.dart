import 'package:flutter/material.dart';
import 'like_button.dart';

import '../models/nearby_product.dart';
import '../models/product.dart';
import '../screens/home/product_detail_screen.dart';
import '../theme/app_theme.dart';
import '../utils/distance.dart';
import '../utils/thai_format.dart';
import 'order_status_badge.dart';
import 'product_image.dart';

/// A listing in a two-column list: photo, name, price and how far away it is.
class ProductCard extends StatelessWidget {
  final NearbyProduct nearbyProduct;
  final VoidCallback onTap;

  const ProductCard({
    super.key,
    required this.nearbyProduct,
    required this.onTap,
  });

  ProductModel get product => nearbyProduct.product;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(AppRadius.large),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.large),
          child: AspectRatio(
            aspectRatio: 1.12,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ProductImage.forProduct(product),
                Positioned(
                  top: 4,
                  right: 4,
                  child: LikeButton(product.id, key: ValueKey(product.id)),
                ),
                // Selling is the usual case and needs no tag.
                if (product.type != ListingType.sell)
                  Positioned(
                    top: 8,
                    left: 8,
                    right: 8,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: ListingTypeBadge(type: product.type),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          product.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: AppFont.body),
        ),
        // Side by side, or one above the other when large text needs it.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Text(
                product.type == ListingType.donate
                    ? 'ฟรี'
                    : formatBaht(product.price),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: AppFont.strong,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                formatDistanceShort(nearbyProduct.distanceKm),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: AppFont.small,
                  color: AppColors.graySecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One row of a two-column product list, as tall as its cards need. Lists
/// build row [index] of [productRowCount] on demand.
class ProductRow extends StatelessWidget {
  final List<NearbyProduct> products;
  final int index;

  const ProductRow({super.key, required this.products, required this.index});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _card(context, index * 2)),
        const SizedBox(width: 14),
        Expanded(child: _card(context, index * 2 + 1)),
      ],
    ),
  );

  Widget _card(BuildContext context, int position) {
    if (position >= products.length) return const SizedBox.shrink();
    final nearby = products[position];
    return ProductCard(
      nearbyProduct: nearby,
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(
            product: nearby.product,
            nearbyDistanceKm: nearby.distanceKm,
          ),
        ),
      ),
    );
  }
}

int productRowCount(int products) => (products + 1) ~/ 2;
