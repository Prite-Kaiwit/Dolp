import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/sales_summary.dart';
import '../../utils/thai_format.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/product_image.dart';

/// What the signed-in shop has sold lately.
class SalesSummaryScreen extends StatefulWidget {
  /// Source of "now"; defaults to [DateTime.now].
  final DateTime Function()? clock;

  const SalesSummaryScreen({super.key, this.clock});

  @override
  State<SalesSummaryScreen> createState() => _SalesSummaryScreenState();
}

class _SalesSummaryScreenState extends State<SalesSummaryScreen> {
  static const _maxBestSellers = 10;

  final _appState = AppState();
  SalesPeriod _period = SalesPeriod.today;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _appState,
    builder: (context, _) {
      final summary = summarizeSales(
        _appState.orders,
        sellerId: _appState.currentUser.id,
        period: _period,
        now: (widget.clock ?? DateTime.now)(),
      );
      return Scaffold(
        appBar: AppBar(title: const Text('สรุปยอดขาย')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final period in SalesPeriod.values)
                  ChoiceChip(
                    label: Text(period.label),
                    selected: _period == period,
                    onSelected: (_) => setState(() => _period = period),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _total(summary),
            const SizedBox(height: 26),
            const SectionHeading('ขายดี'),
            const SizedBox(height: 6),
            if (summary.bestSellers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'ยังไม่มีออเดอร์ที่สำเร็จในช่วงนี้',
                  style: TextStyle(color: AppColors.graySecondary),
                ),
              ),
            for (final (index, sales)
                in summary.bestSellers.take(_maxBestSellers).indexed)
              _bestSeller(index + 1, sales),
            const SizedBox(height: 18),
            const Text(
              'นับเฉพาะออเดอร์ที่ลูกค้ากดยืนยันว่าได้รับของแล้ว',
              style: TextStyle(
                fontSize: AppFont.small,
                color: AppColors.graySecondary,
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _total(SalesSummary summary) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.aquaPale,
      borderRadius: BorderRadius.circular(AppRadius.large),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _period == SalesPeriod.today
              ? 'ยอดขายวันนี้'
              : 'ยอดขาย ${_period.label}ที่ผ่านมา',
        ),
        Text(
          formatBaht(summary.revenue),
          style: const TextStyle(
            fontSize: AppFont.figure,
            height: 1.3,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${summary.orderCount} ออเดอร์',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _bestSeller(int rank, ProductSales sales) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 24),
          child: Text(
            '$rank',
            style: const TextStyle(
              fontSize: AppFont.strong,
              fontWeight: FontWeight.bold,
              color: AppColors.graySecondary,
            ),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          child: SizedBox.square(
            dimension: 52,
            child: ProductImage(
              source: sales.item.coverImage,
              fallbackUrl: sales.item.coverImage?.url ?? '',
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sales.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                'ขายได้ ${sales.count} ครั้ง',
                style: const TextStyle(
                  fontSize: AppFont.small,
                  color: AppColors.graySecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          formatBaht(sales.revenue),
          style: const TextStyle(
            fontSize: AppFont.strong,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}
