import 'package:flutter/material.dart';

import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/shop_hours.dart';
import '../../utils/thai_time.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/member_header.dart';
import '../../widgets/safety_tips_sheet.dart';
import '../../widgets/shop_visuals.dart';
import '../admin/admin_dashboard_screen.dart';
import '../auth/login_screen.dart';
import '../auth/shop_setup_screen.dart';
import '../auth/splash_onboarding_screen.dart';
import '../home/my_listings_screen.dart';
import '../order/order_history_screen.dart';
import 'area_alert_settings_screen.dart';
import 'blocked_users_screen.dart';
import 'help_screen.dart';
import 'my_reports_screen.dart';
import 'my_shop_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';
import 'following_screen.dart';

/// Who you are, what is waiting for you, then everything else as a list.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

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
        final isGuest = user.role == UserRole.guest;

        return Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MemberIdentity(
                    user: user,
                    isGuest: isGuest,
                    showArea: true,
                    trailing: IconButton(
                      key: const ValueKey('profile-settings'),
                      tooltip: 'ตั้งค่า',
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () => open(const SettingsScreen()),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (isGuest) ...[
                    const Text(
                      'เข้าสู่ระบบเพื่อลงประกาศ แชทกับผู้ขาย และนัดรับของ',
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      onPressed: () => open(const LoginScreen()),
                      child: const Text('เข้าสู่ระบบ'),
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    MemberTrackRecord(user: user),
                    const SizedBox(height: 16),
                    if (user.role == UserRole.admin) ...[
                      FilledButton.icon(
                        style: softButtonStyle,
                        onPressed: () => open(const AdminDashboardScreen()),
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text('หน้าผู้ดูแลระบบ'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _tiles(appState, user, open),
                    const SizedBox(height: 14),
                    _shopCard(user, open),
                    const SizedBox(height: 12),
                    MenuRow(
                      plain: true,
                      icon: Icons.storefront_outlined,
                      title: 'ร้านที่ติดตาม',
                      onTap: () => open(const FollowingScreen()),
                    ),
                    MenuRow(
                      plain: true,
                      icon: Icons.notifications_outlined,
                      title: 'การแจ้งเตือน',
                      value: appState.unreadNotificationCount == 0
                          ? null
                          : 'ใหม่ ${appState.unreadNotificationCount}',
                      onTap: () => open(const NotificationsScreen()),
                    ),
                    MenuRow(
                      plain: true,
                      icon: Icons.near_me_outlined,
                      title: 'แจ้งเตือนในพื้นที่',
                      value: _areaAlert(appState, user),
                      onTap: () => open(const AreaAlertSettingsScreen()),
                    ),
                    const Divider(height: 13),
                  ],
                  MenuRow(
                    plain: true,
                    icon: Icons.shield_outlined,
                    title: 'แนวทางซื้อขายอย่างระมัดระวัง',
                    onTap: () => showSafetyTipsSheet(context, force: true),
                  ),
                  if (!isGuest) ...[
                    MenuRow(
                      plain: true,
                      icon: Icons.flag_outlined,
                      title: 'รายงานของฉัน',
                      onTap: () => open(const MyReportsScreen()),
                    ),
                    MenuRow(
                      plain: true,
                      icon: Icons.block_rounded,
                      title: 'รายชื่อที่บล็อก',
                      onTap: () => open(const BlockedUsersScreen()),
                    ),
                    const Divider(height: 13),
                  ],
                  MenuRow(
                    plain: true,
                    icon: Icons.help_outline_rounded,
                    title: 'ช่วยเหลือ',
                    onTap: () => open(const HelpScreen()),
                  ),
                  if (appState.canResetSampleData)
                    MenuRow(
                      plain: true,
                      icon: Icons.restart_alt_rounded,
                      title: 'รีเซ็ตข้อมูลตัวอย่าง',
                      onTap: () => _resetSampleData(context, appState),
                    ),
                  if (!isGuest)
                    MenuRow(
                      plain: true,
                      danger: true,
                      icon: Icons.logout_rounded,
                      title: 'ออกจากระบบ',
                      onTap: () {
                        appState.loginAsGuest();
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const SplashOnboardingScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tiles(
    AppState appState,
    UserModel user,
    void Function(Widget screen) open,
  ) {
    final waiting = appState.orders
        .where(
          (order) =>
              order.status == OrderStatus.pending &&
              (order.buyerId == user.id || order.sellerId == user.id),
        )
        .length;
    final mine = appState.products.where((p) => p.sellerId == user.id);
    final selling = mine.where((p) => p.status == ListingStatus.active).length;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Tile(
              icon: Icons.shopping_bag_outlined,
              title: 'ซื้อขายของฉัน',
              detail: waiting == 0 ? 'ไม่มีนัดค้างอยู่' : 'รอนัดรับ $waiting',
              color: AppColors.white,
              iconColor: AppColors.white,
              background: AppColors.oceanBlue,
              onTap: () => open(const OrderHistoryScreen()),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Tile(
              icon: Icons.inventory_2_outlined,
              title: 'ประกาศของฉัน',
              detail: mine.isEmpty ? 'ยังไม่มีประกาศ' : 'กำลังลงอยู่ $selling',
              color: AppColors.deepNavy,
              iconColor: AppColors.oceanBlue,
              background: AppColors.aquaPale,
              onTap: () => open(const MyListingsScreen()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shopCard(UserModel user, void Function(Widget screen) open) {
    final shop = user.isShop ? user.shop : null;
    final status = shop == null
        ? null
        : shopStatus(shop, toThaiTime(DateTime.now()));
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.small),
          bottom: Radius.circular(AppRadius.large),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepNavy.withValues(alpha: 0.1),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => open(
            shop == null
                ? const ShopSetupScreen(mode: ShopSetupMode.convert)
                : const MyShopScreen(),
          ),
          child: Column(
            children: [
              ShopAwning(open: status?.isOpen ?? true, height: 24, stripes: 15),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shop == null ? 'เปลี่ยนเป็นร้านค้า' : 'ร้านของฉัน',
                            style: const TextStyle(
                              fontSize: AppFont.strong,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            status == null
                                ? 'ให้คนใกล้ๆ ค้นหาและทักถามร้านคุณได้'
                                : [
                                    status.label,
                                    status.detail,
                                  ].whereType<String>().join(' '),
                            style: const TextStyle(
                              fontSize: AppFont.small,
                              color: AppColors.graySecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.oceanBlue,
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

  static String _areaAlert(AppState appState, UserModel user) {
    final alert = appState.areaAlertSubscriptionFor(user.id);
    return alert.enabled ? 'เปิด ${alert.radiusKm.round()} กม.' : 'ปิดอยู่';
  }

  Future<void> _resetSampleData(BuildContext context, AppState appState) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('รีเซ็ตข้อมูลตัวอย่าง?'),
        content: const Text(
          'ข้อมูลบัญชี ประกาศ แชท และออเดอร์ในเครื่องจะถูกล้าง',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('รีเซ็ต'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final succeeded = await appState.resetSampleData();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          succeeded
              ? 'รีเซ็ตข้อมูลตัวอย่างแล้ว'
              : 'รีเซ็ตไม่สำเร็จ ตรวจสอบข้อผิดพลาดในโหมด debug',
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Color color;
  final Color iconColor;
  final Color background;
  final VoidCallback onTap;

  const _Tile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
    required this.iconColor,
    required this.background,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: background,
    borderRadius: BorderRadius.circular(AppRadius.large),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppRadius.large),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 26, color: iconColor),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: AppFont.strong,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(detail, style: TextStyle(color: color)),
          ],
        ),
      ),
    ),
  );
}
