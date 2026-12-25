import 'package:flutter/material.dart';

import '../../models/order.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/sales_summary.dart';
import '../../utils/shop_hours.dart';
import '../../utils/thai_format.dart';
import '../../utils/thai_time.dart';
import '../../widgets/shop_visuals.dart';
import '../../widgets/app_parts.dart';
import '../auth/shop_setup_screen.dart';
import '../chat/chat_list_screen.dart';
import '../home/create_listing_screen.dart';
import '../home/my_listings_screen.dart';
import '../order/order_history_screen.dart';
import 'quick_replies_screen.dart';
import 'sales_summary_screen.dart';
import 'shop_closure_sheet.dart';
import 'shop_profile_screen.dart';

/// The owner's side of a shop: what needs an answer first, then upkeep.
class MyShopScreen extends StatelessWidget {
  /// Source of "now"; defaults to [DateTime.now].
  final DateTime Function()? clock;

  const MyShopScreen({super.key, this.clock});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    void open(Widget screen) => Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final user = appState.currentUser;
        final shop = user.shop;
        if (!user.isShop || shop == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('ร้านของฉัน')),
            body: const Center(child: Text('บัญชีนี้ยังไม่ได้เปิดร้าน')),
          );
        }
        final now = (clock ?? DateTime.now)();
        final closedByOwner = shop.isClosedByOwnerAt(toThaiTime(now));
        final status = shopStatus(shop, toThaiTime(now));
        final weekSales = summarizeSales(
          appState.orders,
          sellerId: user.id,
          period: SalesPeriod.week,
          now: now,
        );
        final unreadChats = appState.conversationsForCurrentUser
            .where((chat) => appState.unreadCountFor(chat, user.id) > 0)
            .length;
        final waitingOrders = appState.orders
            .where(
              (order) =>
                  order.sellerId == user.id &&
                  order.status == OrderStatus.pending,
            )
            .length;
        void close() => showShopClosureSheet(
          context,
          waitingOrders: waitingOrders,
          now: now,
        );
        void edit(ShopSetupStep step) => open(
          ShopSetupScreen(
            mode: ShopSetupMode.edit,
            initial: shop,
            editStep: step,
            clock: clock,
          ),
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'ร้านของฉัน',
              style: TextStyle(color: AppColors.white),
            ),
            backgroundColor: shopSignColor(open: status.isOpen),
            foregroundColor: AppColors.white,
            iconTheme: const IconThemeData(color: AppColors.white),
            scrolledUnderElevation: 0,
            actions: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.white),
                onPressed: () =>
                    open(ShopProfileScreen(shopUserId: user.id, clock: clock)),
                icon: const Icon(Icons.visibility_outlined, size: 20),
                label: const Text('ดูหน้าร้าน'),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              ShopAwning(open: status.isOpen, height: 38, stripes: 11),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName,
                                style: const TextStyle(
                                  fontSize: AppFont.title,
                                  height: 1.3,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                status.label,
                                style: TextStyle(
                                  fontSize: AppFont.strong,
                                  fontWeight: FontWeight.bold,
                                  color: shopStatusColor(status.state),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        ShopAvatar(
                          avatarUrl: user.avatarUrl,
                          size: 66,
                          open: status.isOpen,
                        ),
                      ],
                    ),
                    if (closedByOwner) ...[
                      const SizedBox(height: 16),
                      _ClosedPanel(detail: status.detail, onChangeDate: close),
                    ],
                    const SizedBox(height: 18),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _WaitingTile(
                            key: const ValueKey('my-shop-chats'),
                            count: unreadChats,
                            label: 'แชทยังไม่อ่าน',
                            icon: Icons.chat_bubble_outline_rounded,
                            onTap: () => open(const ChatListScreen()),
                          ),
                          const SizedBox(width: 12),
                          _WaitingTile(
                            key: const ValueKey('my-shop-orders'),
                            count: waitingOrders,
                            label: 'ออเดอร์รอนัดรับ',
                            icon: Icons.handshake_outlined,
                            onTap: () => open(
                              const OrderHistoryScreen(waitingSales: true),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const SectionHeading('งานขาย'),
                    const SizedBox(height: 4),
                    MenuRow(
                      icon: Icons.bar_chart_rounded,
                      title: 'สรุปยอดขาย',
                      detail: weekSales.orderCount == 0
                          ? 'ยังไม่มียอดใน 7 วันที่ผ่านมา'
                          : '7 วันที่ผ่านมา ${formatBaht(weekSales.revenue)}',
                      onTap: () => open(SalesSummaryScreen(clock: clock)),
                    ),
                    MenuRow(
                      icon: Icons.inventory_2_outlined,
                      title: 'สินค้าของร้าน',
                      detail:
                          'เปิดขาย ${appState.activeListingsOf(user.id).length} รายการ',
                      onTap: () => open(const MyListingsScreen()),
                    ),
                    MenuRow(
                      icon: Icons.quickreply_outlined,
                      title: 'ข้อความตอบเร็ว',
                      detail: user.quickReplies.isEmpty
                          ? 'ตั้งคำตอบที่พิมพ์บ่อยไว้แตะส่งในแชท'
                          : 'ตั้งไว้ ${user.quickReplies.length} ข้อความ',
                      onTap: () => open(const QuickRepliesScreen()),
                    ),
                    const SizedBox(height: 18),
                    const SectionHeading('ข้อมูลร้าน'),
                    const SizedBox(height: 4),
                    MenuRow(
                      icon: Icons.schedule_rounded,
                      title: 'เวลาเปิดร้าน',
                      detail: _hoursSummary(weeklyHours(shop.openingHours)),
                      onTap: () => edit(ShopSetupStep.hours),
                    ),
                    if (!closedByOwner)
                      MenuRow(
                        icon: Icons.event_busy_outlined,
                        title: 'ปิดร้านชั่วคราว',
                        detail: 'หยุดรับออเดอร์ช่วงที่ไม่ได้ขาย',
                        onTap: close,
                      ),
                    MenuRow(
                      icon: Icons.edit_outlined,
                      title: 'ชื่อ รูป และคำอธิบาย',
                      detail: ShopAvatar.hasPhoto(user.avatarUrl)
                          ? shop.categories.join(', ')
                          : 'เพิ่มรูปร้านให้ลูกค้าจำได้',
                      onTap: () => edit(ShopSetupStep.info),
                    ),
                    MenuRow(
                      icon: Icons.place_outlined,
                      title: 'ที่ตั้งร้าน',
                      detail: shop.locationLabel,
                      onTap: () => edit(ShopSetupStep.location),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: BottomActionBar(
            child: FilledButton.icon(
              onPressed: () => open(const CreateListingScreen()),
              icon: const Icon(Icons.add_rounded),
              label: const Text('ลงขายสินค้า'),
            ),
          ),
        );
      },
    );
  }

  static String _hoursSummary(List<(String, String)> lines) => lines
      .where((line) => line.$2 != formatDayHours(null))
      .map((line) => '${line.$1} ${line.$2}')
      .join(', ');
}

/// Shown while the owner keeps the shop closed: how long, and the way back.
class _ClosedPanel extends StatelessWidget {
  final String? detail;
  final VoidCallback onChangeDate;

  const _ClosedPanel({required this.detail, required this.onChangeDate});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.grayBg,
      borderRadius: BorderRadius.circular(AppRadius.large),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (detail != null)
          Text(
            detail!,
            style: const TextStyle(
              fontSize: AppFont.strong,
              fontWeight: FontWeight.bold,
            ),
          ),
        const Text(
          'ลูกค้าสั่งซื้อไม่ได้ แต่ยังทักแชทได้',
          style: TextStyle(color: AppColors.graySecondary),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilledButton(
              onPressed: () {
                final error = AppState().setShopClosure(null);
                if (error == null) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(error)));
              },
              child: const Text('เปิดร้านเลย'),
            ),
            TextButton(
              onPressed: onChangeDate,
              child: const Text('เปลี่ยนวันเปิด'),
            ),
          ],
        ),
      ],
    ),
  );
}

class _WaitingTile extends StatelessWidget {
  final int count;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _WaitingTile({
    super.key,
    required this.count,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      // Nothing waiting should not look like a call to act.
      color: count > 0 ? AppColors.aquaPale : AppColors.grayBg,
      borderRadius: BorderRadius.circular(AppRadius.large),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.large),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: AppFont.figure,
                        height: 1.1,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Icon(icon, size: 25, color: AppColors.oceanBlue),
                ],
              ),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    ),
  );
}
