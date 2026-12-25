import 'package:flutter/material.dart';

import '../models/user.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_image.dart';

/// Photo, name, and whether the phone number was verified.
class MemberIdentity extends StatelessWidget {
  final UserModel user;
  final bool isGuest;

  /// A member's area is private: only for their own profile.
  final bool showArea;
  final Widget? trailing;

  const MemberIdentity({
    super.key,
    required this.user,
    this.isGuest = false,
    this.showArea = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CircleAvatar(
        radius: 35,
        backgroundColor: AppColors.aquaPale,
        foregroundImage: avatarImage(user.avatarUrl),
        onForegroundImageError: (_, _) {},
        child: Text(
          user.displayName.isNotEmpty ? user.displayName[0] : '?',
          style: const TextStyle(
            fontSize: AppFont.figure,
            fontWeight: FontWeight.bold,
            color: AppColors.oceanBlue,
          ),
        ),
      ),
      const SizedBox(width: 14),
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
            if (!isGuest) ...[
              if (showArea)
                Text(
                  user.homeLabel.isEmpty
                      ? 'ยังไม่ได้ตั้งพื้นที่'
                      : user.homeLabel,
                  style: const TextStyle(
                    fontSize: AppFont.small,
                    color: AppColors.graySecondary,
                  ),
                ),
              Text(
                user.phoneVerified
                    ? 'ยืนยันเบอร์โทรแล้ว'
                    : 'ยังไม่ได้ยืนยันเบอร์โทร',
                style: TextStyle(
                  fontSize: AppFont.small,
                  fontWeight: FontWeight.w600,
                  color: user.phoneVerified
                      ? AppColors.success
                      : AppColors.graySecondary,
                ),
              ),
            ],
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

/// Rating on one side, finished deals on the other.
class MemberTrackRecord extends StatelessWidget {
  final UserModel user;

  const MemberTrackRecord({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    const quiet = TextStyle(color: AppColors.graySecondary);
    const bold = TextStyle(
      fontWeight: FontWeight.bold,
      color: AppColors.deepNavy,
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 16,
      children: [
        if (user.reviewCount == 0)
          const Text('ยังไม่มีรีวิว', style: quiet)
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.star_rounded,
                size: 20,
                color: AppColors.warning,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    style: quiet,
                    children: [
                      TextSpan(
                        text: user.rating.toStringAsFixed(1),
                        style: bold,
                      ),
                      TextSpan(text: ' จาก ${user.reviewCount} รีวิว'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        Text.rich(
          TextSpan(
            style: quiet,
            children: [
              TextSpan(text: '${user.successfulDeals}', style: bold),
              const TextSpan(text: ' รายการสำเร็จ'),
            ],
          ),
        ),
      ],
    );
  }
}
