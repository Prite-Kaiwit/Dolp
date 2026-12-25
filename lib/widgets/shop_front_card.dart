import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/app_theme.dart';
import '../utils/shop_hours.dart';
import 'product_image.dart';
import 'shop_visuals.dart';

/// A shop drawn as a small shopfront: awning, two goods in the window, name
/// and opening hours.
class ShopFrontCard extends StatelessWidget {
  final String name;
  final ShopHoursStatus status;

  /// Distance or area, under the hours.
  final String place;
  final List<ProductModel> goods;
  final VoidCallback? onTap;

  const ShopFrontCard({
    super.key,
    required this.name,
    required this.status,
    required this.place,
    this.goods = const [],
    this.onTap,
  });

  static const _shape = BorderRadius.vertical(
    top: Radius.circular(AppRadius.small),
    bottom: Radius.circular(AppRadius.large),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.textScalerOf(context).scale(196).clamp(196.0, 260.0),
      decoration: BoxDecoration(
        borderRadius: _shape,
        boxShadow: [
          BoxShadow(
            color: AppColors.deepNavy.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: AppColors.white,
        borderRadius: _shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShopAwning(open: status.isOpen, height: 26),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 66, child: _window()),
                    const SizedBox(height: 9),
                    _line(
                      name,
                      const TextStyle(
                        fontSize: AppFont.strong,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    _line(
                      status.label,
                      TextStyle(
                        fontWeight: FontWeight.w600,
                        color: shopStatusColor(status.state),
                      ),
                    ),
                    _line(
                      place,
                      const TextStyle(
                        fontSize: AppFont.small,
                        color: AppColors.graySecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String text, TextStyle style) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

  Widget _window() {
    if (goods.isEmpty) {
      return Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.aquaPale,
          borderRadius: BorderRadius.circular(AppRadius.medium),
        ),
        child: const Text(
          'ยังไม่มีสินค้า',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppFont.small,
            fontWeight: FontWeight.w600,
            color: AppColors.oceanBlueDark,
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, product) in goods.take(2).indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: ProductImage.forProduct(product),
            ),
          ),
        ],
      ],
    );
  }
}

/// An open shop in one short row: a small shopfront with its goods in the
/// window, then name, hours and distance.
class ShopStripItem extends StatelessWidget {
  final String name;
  final String avatarUrl;
  final ShopHoursStatus status;
  final String place;
  final List<ProductModel> goods;
  final VoidCallback? onTap;

  const ShopStripItem({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.status,
    required this.place,
    this.goods = const [],
    this.onTap,
  });

  static const double _window = 58;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(AppRadius.medium),
    onTap: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _shopfront(),
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _line(name, const TextStyle(fontWeight: FontWeight.bold)),
              _line(
                status.label,
                TextStyle(
                  fontSize: AppFont.small,
                  fontWeight: FontWeight.w600,
                  color: shopStatusColor(status.state),
                ),
              ),
              _line(
                place,
                const TextStyle(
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

  Widget _shopfront() {
    if (goods.isEmpty) {
      return ShopAvatar(avatarUrl: avatarUrl, size: _window, open: true);
    }
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.small),
        bottom: Radius.circular(AppRadius.medium),
      ),
      child: SizedBox.square(
        dimension: _window,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ProductImage.forProduct(goods.first),
            Align(
              alignment: Alignment.topCenter,
              child: ShopAwning(open: status.isOpen, height: 18, stripes: 5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String text, TextStyle style) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
}
