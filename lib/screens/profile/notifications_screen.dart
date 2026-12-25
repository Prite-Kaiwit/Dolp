import 'package:flutter/material.dart';

import '../../models/notification.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_parts.dart';
import '../chat/chat_room_screen.dart';
import '../home/product_detail_screen.dart';
import '../order/order_status_screen.dart';
import 'my_reports_screen.dart';
import 'area_alert_settings_screen.dart';
import '../../utils/thai_format.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return Scaffold(
      appBar: AppBar(
        title: const Text('การแจ้งเตือน'),
        actions: [
          IconButton(
            tooltip: 'ตั้งค่าแจ้งเตือนในพื้นที่',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const AreaAlertSettingsScreen(),
              ),
            ),
            icon: const Icon(Icons.tune_rounded),
          ),
          TextButton(
            onPressed: appState.markAllNotificationsRead,
            child: const Text('อ่านทั้งหมด'),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final notifications = appState.notificationsForCurrentUser();
          if (notifications.isEmpty) {
            return const EmptyNote(
              icon: Icons.notifications_none_rounded,
              title: 'ยังไม่มีการแจ้งเตือน',
              detail: 'แชท นัดรับ และคำสั่งซื้อใหม่จะแจ้งที่นี่',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: notifications.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 74),
            itemBuilder: (context, index) {
              final notification = notifications[index];
              final (icon, color) = _styleFor(notification.type);
              return Dismissible(
                key: ValueKey(notification.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  color: AppColors.error,
                  child: const Icon(
                    Icons.delete_outline,
                    color: AppColors.white,
                  ),
                ),
                onDismissed: (_) =>
                    appState.deleteNotification(notification.id),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  onTap: () async {
                    appState.markNotificationRead(notification.id);
                    await _openReference(context, appState, notification);
                  },
                  leading: CircleAvatar(
                    backgroundColor: AppColors.grayBg,
                    child: Icon(icon, size: 21, color: color),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: TextStyle(
                            fontWeight: notification.isRead
                                ? FontWeight.w500
                                : FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: Text(
                          formatThaiAgo(notification.createdAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: AppFont.small,
                            color: AppColors.graySecondary,
                          ),
                        ),
                      ),
                      if (!notification.isRead) ...[
                        const SizedBox(width: 7),
                        Semantics(
                          label: 'ยังไม่อ่าน',
                          child: const CircleAvatar(
                            radius: 4,
                            backgroundColor: AppColors.oceanBlue,
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    notification.body,
                    style: const TextStyle(color: AppColors.graySecondary),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  (IconData, Color) _styleFor(AppNotificationType type) => switch (type) {
    AppNotificationType.newListingNearby => (
      Icons.storefront_outlined,
      AppColors.oceanBlue,
    ),
    AppNotificationType.newMessage => (
      Icons.chat_bubble_outline_rounded,
      AppColors.info,
    ),
    AppNotificationType.meetupProposed || AppNotificationType.meetupResponded =>
      (Icons.handshake_outlined, AppColors.warningDark),
    AppNotificationType.orderStatusChanged => (
      Icons.receipt_long_outlined,
      AppColors.oceanBlue,
    ),
    AppNotificationType.reportUpdated => (Icons.flag_outlined, AppColors.error),
    AppNotificationType.system => (
      Icons.notifications_outlined,
      AppColors.deepNavy,
    ),
  };

  Future<void> _openReference(
    BuildContext context,
    AppState appState,
    AppNotification notification,
  ) async {
    final referenceId = notification.refId;
    if (referenceId == null) return;
    switch (notification.refType) {
      case 'product':
        final product = appState.products
            .where((item) => item.id == referenceId)
            .firstOrNull;
        if (product != null && context.mounted) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ProductDetailScreen(product: product),
            ),
          );
        }
      case 'chat':
        final conversation = appState.conversations
            .where((item) => item.id == referenceId)
            .firstOrNull;
        if (conversation != null && context.mounted) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ChatRoomScreen(conversation: conversation),
            ),
          );
        }
      case 'order':
        if (context.mounted) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => OrderStatusScreen(orderId: referenceId),
            ),
          );
        }
      case 'report':
        if (context.mounted) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => const MyReportsScreen()),
          );
        }
      default:
        return;
    }
  }
}
