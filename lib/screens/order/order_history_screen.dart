import 'package:flutter/material.dart';

import '../../models/order.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/order_status_badge.dart';
import '../../widgets/product_image.dart';
import 'order_status_screen.dart';
import '../../utils/thai_format.dart';

class OrderHistoryScreen extends StatefulWidget {
  /// Starts on what this member sold and still has to hand over.
  final bool waitingSales;

  const OrderHistoryScreen({super.key, this.waitingSales = false});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late bool _showingPurchases = !widget.waitingSales;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.waitingSales ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final userId = appState.currentUser.id;
        final orders = appState.orders.where((order) {
          return _showingPurchases
              ? order.buyerId == userId
              : order.sellerId == userId;
        }).toList();
        final pending = orders
            .where((order) => order.status == OrderStatus.pending)
            .toList();
        final completed = orders
            .where((order) => order.status == OrderStatus.completed)
            .toList();
        final closed = orders
            .where(
              (order) =>
                  order.status == OrderStatus.cancelled ||
                  order.status == OrderStatus.disputed,
            )
            .toList();
        final tabs = [
          ('ทั้งหมด', orders),
          ('รอนัดรับ', pending),
          ('สำเร็จ', completed),
          ('ยกเลิก-มีปัญหา', closed),
        ];

        return Scaffold(
          appBar: AppBar(
            title: const Text('ซื้อขายของฉัน'),
            bottom: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final (label, list) in tabs)
                  Tab(text: '$label (${list.length})'),
              ],
            ),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('ที่ฉันซื้อ')),
                    ButtonSegment(value: false, label: Text('ที่ฉันขาย')),
                  ],
                  selected: {_showingPurchases},
                  onSelectionChanged: (value) {
                    setState(() => _showingPurchases = value.first);
                  },
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOrdersList(orders, appState),
                    _buildOrdersList(pending, appState),
                    _buildOrdersList(completed, appState),
                    _buildOrdersList(closed, appState),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOrdersList(List<OrderModel> orders, AppState appState) {
    if (orders.isEmpty) {
      return EmptyNote(
        icon: Icons.receipt_long_outlined,
        title: 'ยังไม่มีรายการ',
        detail: _showingPurchases
            ? 'ของที่คุณนัดซื้อจะอยู่ที่นี่'
            : 'ของที่มีคนนัดซื้อจากคุณจะอยู่ที่นี่',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) => _orderRow(orders[index], appState),
    );
  }

  Widget _orderRow(OrderModel order, AppState appState) {
    final first = order.items.first;
    final otherId = _showingPurchases ? order.sellerId : order.buyerId;
    final otherName = appState.userById(otherId)?.displayName ?? otherId;
    final meeting = order.status == OrderStatus.pending
        ? order.agreedTime
        : null;
    final overdue = order.isMeetupOverdue();
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OrderStatusScreen(orderId: order.id),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: SizedBox.square(
                dimension: 72,
                child: ProductImage(
                  source: first.coverImage,
                  fallbackUrl: first.coverImage?.url ?? '',
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.items.length == 1
                        ? first.title
                        : '${first.title} และอีก ${order.items.length - 1} รายการ',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (meeting != null)
                    Text(
                      overdue
                          ? 'เลยเวลานัด ${formatThaiDay(meeting)} แล้ว'
                          : '${formatMeetingDay(meeting)} '
                                '${formatThaiClock(meeting)} น.',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: overdue
                            ? AppColors.warningDark
                            : AppColors.oceanBlueDark,
                      ),
                    ),
                  Text(
                    '${_showingPurchases ? 'ผู้ขาย' : 'ผู้ซื้อ'} $otherName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppFont.small,
                      color: AppColors.graySecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(
                          order.totalPrice == 0
                              ? 'ฟรี'
                              : formatBaht(order.totalPrice),
                          style: const TextStyle(
                            fontSize: AppFont.strong,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        OrderStatusBadge(status: order.status),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
