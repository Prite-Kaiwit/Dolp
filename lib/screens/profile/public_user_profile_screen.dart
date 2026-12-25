import 'package:flutter/material.dart';

import '../../models/review.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/thai_format.dart';
import '../../utils/thai_time.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/member_header.dart';
import '../review_safety/report_screen.dart';
import 'shop_profile_screen.dart';

class PublicUserProfileScreen extends StatelessWidget {
  final String userId;

  const PublicUserProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final user = appState.userById(userId);
        if (user == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('โปรไฟล์ผู้ใช้')),
            body: const Center(child: Text('ไม่พบข้อมูลผู้ใช้นี้')),
          );
        }
        if (user.isShop) return ShopProfileScreen(shopUserId: user.id);
        final reviews = appState.reviewsForUser(user.id).take(10).toList();
        final isOwnProfile = appState.currentUser.id == user.id;
        return Scaffold(
          appBar: AppBar(
            title: const Text('โปรไฟล์ผู้ใช้'),
            actions: [if (!isOwnProfile) _menu(context, appState, user)],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              MemberIdentity(user: user),
              const SizedBox(height: 16),
              MemberTrackRecord(user: user),
              const SizedBox(height: 4),
              Text(
                'สมาชิกตั้งแต่ ${_joinedMonth(user.createdAt)}',
                style: const TextStyle(
                  fontSize: AppFont.small,
                  color: AppColors.graySecondary,
                ),
              ),
              const SizedBox(height: 26),
              const SectionHeading('รีวิวล่าสุด'),
              const SizedBox(height: 6),
              if (reviews.isEmpty)
                const Text(
                  'ยังไม่มีรีวิว',
                  style: TextStyle(color: AppColors.graySecondary),
                ),
              for (final (index, review) in reviews.indexed) ...[
                if (index > 0) const Divider(height: 1),
                _review(
                  appState.userById(review.reviewerId)?.displayName ??
                      'ผู้ใช้ชุมชน',
                  review,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// The same menu as on a shop's page.
  Widget _menu(BuildContext context, AppState appState, UserModel user) {
    final blocked = appState.hasBlocked(user.id);
    return PopupMenuButton<VoidCallback>(
      tooltip: 'ตัวเลือกเพิ่มเติม',
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  ReportScreen(targetUserId: user.id, targetName: user.name),
            ),
          ),
          child: const Text('รายงานผู้ใช้'),
        ),
        PopupMenuItem(
          value: () {
            final error = blocked
                ? appState.unblockUser(user.id)
                : appState.blockUser(user.id);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  error ?? (blocked ? 'ปลดบล็อกแล้ว' : 'บล็อกผู้ใช้นี้แล้ว'),
                ),
              ),
            );
          },
          child: Text(blocked ? 'ปลดบล็อก' : 'บล็อก'),
        ),
      ],
    );
  }

  Widget _review(String reviewer, ReviewModel review) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                reviewer,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.star_rounded, size: 18, color: AppColors.warning),
            const SizedBox(width: 3),
            Text(
              '${review.rating}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        Text(review.comment.isEmpty ? review.tags.join(', ') : review.comment),
      ],
    ),
  );

  static String _joinedMonth(DateTime value) {
    final date = toThaiTime(value);
    return '${kThaiShortMonths[date.month - 1]} ${date.year + 543}';
  }
}
