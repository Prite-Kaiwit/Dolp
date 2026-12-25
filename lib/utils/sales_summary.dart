import '../models/order.dart';
import '../models/product.dart';
import 'thai_time.dart';

/// Whole Thai calendar days, today included.
enum SalesPeriod {
  today(1, 'วันนี้'),
  week(7, '7 วัน'),
  month(30, '30 วัน');

  final int days;
  final String label;
  const SalesPeriod(this.days, this.label);
}

class ProductSales {
  final String productId;
  final String title;

  /// Snapshot of the listing from its latest sale, for the photo.
  final OrderItemSnapshot item;
  final int count;
  final double revenue;

  const ProductSales({
    required this.productId,
    required this.title,
    required this.item,
    required this.count,
    required this.revenue,
  });
}

class SalesSummary {
  /// The orders' totals added up; free goods bring in nothing.
  final double revenue;
  final int orderCount;
  final int itemCount;
  final List<ProductSales> bestSellers;

  const SalesSummary({
    required this.revenue,
    required this.orderCount,
    required this.itemCount,
    required this.bestSellers,
  });
}

/// Adds up what [sellerId] completed during [period], up to [now].
SalesSummary summarizeSales(
  Iterable<OrderModel> orders, {
  required String sellerId,
  required SalesPeriod period,
  required DateTime now,
}) {
  final today = toThaiTime(now);
  final firstDay = DateTime.utc(
    today.year,
    today.month,
    today.day - (period.days - 1),
  );
  final completed = [
    for (final order in orders)
      if (order.sellerId == sellerId &&
          order.status == OrderStatus.completed &&
          order.completedAt != null &&
          !toThaiTime(order.completedAt!).isBefore(firstDay))
        order,
  ]..sort((a, b) => a.completedAt!.compareTo(b.completedAt!));

  var revenue = 0.0;
  var itemCount = 0;
  final byProduct = <String, ProductSales>{};
  for (final item in completed.expand((order) => order.items)) {
    final money = item.listingType == ListingType.donate ? 0.0 : item.price;
    revenue += money;
    itemCount++;
    final before = byProduct[item.productId];
    byProduct[item.productId] = ProductSales(
      productId: item.productId,
      title: item.title,
      item: item,
      count: (before?.count ?? 0) + 1,
      revenue: (before?.revenue ?? 0) + money,
    );
  }
  return SalesSummary(
    revenue: revenue,
    orderCount: completed.length,
    itemCount: itemCount,
    bestSellers: byProduct.values.toList()
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : b.revenue.compareTo(a.revenue);
      }),
  );
}
