import 'package:flutter/material.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../theme/app_theme.dart';

class OrderStatusBadge extends StatelessWidget {
  final OrderStatus status;

  const OrderStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      OrderStatus.pending => (AppColors.warningPale, AppColors.warningDark),
      OrderStatus.completed => (AppColors.successPale, AppColors.successDark),
      OrderStatus.cancelled => (AppColors.errorPale, AppColors.error),
      OrderStatus.disputed => (AppColors.errorPale, AppColors.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Text(
        status.title,
        style: TextStyle(
          color: foreground,
          fontSize: AppFont.tiny,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// Tag on a photo saying the listing is a swap or a giveaway.
class ListingTypeBadge extends StatelessWidget {
  final ListingType type;

  const ListingTypeBadge({super.key, required this.type});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppRadius.small),
    ),
    child: Text(
      type.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: switch (type) {
          ListingType.sell => AppColors.listingSale,
          ListingType.trade => AppColors.listingExchange,
          ListingType.donate => AppColors.listingDonate,
        },
        fontSize: AppFont.small,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}
