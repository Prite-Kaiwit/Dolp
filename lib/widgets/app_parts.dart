import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Quiet pale-blue button for the second action on a screen.
final ButtonStyle softButtonStyle = FilledButton.styleFrom(
  backgroundColor: AppColors.aquaPale,
  foregroundColor: AppColors.oceanBlueDark,
  minimumSize: const Size(0, 46),
);

/// White bar that keeps a screen's main button in reach.
class BottomActionBar extends StatelessWidget {
  final Widget child;

  const BottomActionBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.white,
      boxShadow: [
        BoxShadow(
          color: AppColors.deepNavy.withValues(alpha: 0.07),
          blurRadius: 18,
          offset: const Offset(0, -6),
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: double.infinity,
            minHeight: 52,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// Heading of one part of a screen, with an optional link at the far end.
class SectionHeading extends StatelessWidget {
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeading(this.text, {super.key, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: AppFont.heading,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    if (actionLabel == null) return heading;
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          heading,
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
        ],
      ),
    );
  }
}

/// One line of a menu: icon, name, what is set now, and a chevron.
class MenuRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;

  /// Short state at the far end, such as "ใหม่ 3".
  final String? value;

  /// Draws [value] in blue because something waits there.
  final bool highlight;

  /// Red, for actions that end something.
  final bool danger;

  /// Leaves out the tinted square behind the icon, for long quiet lists.
  final bool plain;
  final VoidCallback? onTap;

  const MenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    this.value,
    this.highlight = false,
    this.danger = false,
    this.plain = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(AppRadius.medium),
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.symmetric(vertical: plain ? 12 : 10),
      child: Row(
        children: [
          if (plain)
            SizedBox.square(
              dimension: 28,
              child: Icon(
                icon,
                size: 23,
                color: danger ? AppColors.error : AppColors.deepNavy,
              ),
            )
          else
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: danger ? AppColors.errorPale : AppColors.aquaPale,
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              child: Icon(
                icon,
                size: 22,
                color: danger ? AppColors.error : AppColors.oceanBlue,
              ),
            ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: plain ? AppFont.body : AppFont.strong,
                    fontWeight: plain ? FontWeight.w500 : FontWeight.w600,
                    color: danger ? AppColors.error : null,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppFont.small,
                      color: AppColors.graySecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 8),
            Flexible(
              flex: 0,
              child: Text(
                value!,
                style: TextStyle(
                  fontSize: AppFont.small,
                  fontWeight: highlight ? FontWeight.bold : null,
                  color: highlight
                      ? AppColors.oceanBlueDark
                      : AppColors.graySecondary,
                ),
              ),
            ),
          ],
          if (!danger)
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.graySecondary,
            ),
        ],
      ),
    ),
  );
}

/// What an empty list says, and what to do about it.
class EmptyNote extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;
  final Widget? action;

  const EmptyNote({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.aquaPale,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: AppColors.oceanBlue),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: AppFont.strong,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(
              detail!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.graySecondary),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

/// A short message that explains why something is different here.
class NoticeBox extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final Color background;

  const NoticeBox({
    super.key,
    required this.icon,
    required this.text,
    this.color = AppColors.warningDark,
    this.background = AppColors.warningPale,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(AppRadius.medium),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
