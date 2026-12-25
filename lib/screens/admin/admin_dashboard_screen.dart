import 'package:flutter/material.dart';

import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/report.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/thai_format.dart';
import '../../utils/thai_time.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/admin_route_guard.dart';
import 'admin_disputes_screen.dart';
import 'admin_users_screen.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    if (!appState.isAdmin) {
      return const AdminRouteGuard(child: SizedBox.shrink());
    }
    return Scaffold(
      appBar: AppBar(title: const Text('ผู้ดูแลระบบ')),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final openReports = appState.reports
              .where((report) => report.status == ReportStatus.open)
              .length;
          final disputed = appState.orders
              .where((order) => order.status == OrderStatus.disputed)
              .length;
          final activeListings = appState.products
              .where((product) => product.status == ListingStatus.active)
              .length;
          final newToday = appState.products
              .where((product) => !product.createdAt.isBefore(today))
              .length;
          final counts = List<int>.generate(7, (index) {
            final day = DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(Duration(days: 6 - index));
            final nextDay = day.add(const Duration(days: 1));
            return appState.products
                .where(
                  (product) =>
                      !product.createdAt.isBefore(day) &&
                      product.createdAt.isBefore(nextDay),
                )
                .length;
          });
          final most = counts.fold<int>(0, (a, b) => a > b ? a : b);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              MenuRow(
                icon: Icons.flag_outlined,
                title: 'รายงานและข้อพิพาท',
                detail: '$openReports รายงานรอตรวจ และ $disputed ข้อพิพาท',
                value: openReports == 0 ? null : 'รอ $openReports',
                highlight: true,
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const AdminDisputesScreen(),
                  ),
                ),
              ),
              MenuRow(
                icon: Icons.manage_accounts_outlined,
                title: 'จัดการผู้ใช้',
                detail: 'ค้นหา ระงับ และปลดระงับบัญชี',
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const AdminUsersScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const SectionHeading('ภาพรวมตอนนี้'),
              const SizedBox(height: 4),
              _metric('ผู้ใช้', appState.users.length),
              _metric('ประกาศกำลังขาย', activeListings),
              _metric('ประกาศใหม่วันนี้', newToday),
              _metric('ออเดอร์รอนัดรับ', appState.pendingOrderCount),
              _metric('ออเดอร์สำเร็จ', appState.completedOrderCount),
              const SizedBox(height: 26),
              const SectionHeading('ประกาศใหม่ 7 วันล่าสุด'),
              const SizedBox(height: 10),
              for (final (index, count) in counts.indexed)
                _DailyBar(
                  label: _dayLabel(now.subtract(Duration(days: 6 - index))),
                  count: count,
                  maxCount: most,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _metric(String title, int value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.grayLine)),
    ),
    child: Row(
      children: [
        Expanded(child: Text(title)),
        const SizedBox(width: 12),
        Text(
          '$value',
          style: const TextStyle(
            fontSize: AppFont.heading,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );

  String _dayLabel(DateTime value) => formatThaiDate(toThaiTime(value));
}

class _DailyBar extends StatelessWidget {
  final String label;
  final int count;
  final int maxCount;

  const _DailyBar({
    required this.label,
    required this.count,
    required this.maxCount,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = maxCount == 0 ? 0.0 : count / maxCount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(label, style: const TextStyle(fontSize: AppFont.small)),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: fraction,
              color: AppColors.oceanBlue,
              backgroundColor: AppColors.aquaPale,
            ),
          ),
          SizedBox(width: 26, child: Text('$count', textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
