import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// How far an order has come: a filled track with a knob on the step that is
/// happening now, like the opening-hours bar on a shop's page.
class OrderProgress extends StatelessWidget {
  static const steps = ['ตกลงแล้ว', 'นัดรับ', 'รับของ', 'รีวิว'];

  /// Index into [steps]; its length means everything is done.
  final int current;

  const OrderProgress({super.key, required this.current});

  @override
  Widget build(BuildContext context) {
    final last = steps.length - 1;
    return Semantics(
      label: current > last
          ? 'ความคืบหน้า เสร็จครบทุกขั้น'
          : 'ความคืบหน้า ขั้น${steps[current]}',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 20,
            child: CustomPaint(painter: _TrackPainter(current)),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, step) in steps.indexed)
                Expanded(
                  child: Text(
                    step,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppFont.small,
                      fontWeight: index == current ? FontWeight.bold : null,
                      color: index <= current
                          ? AppColors.deepNavy
                          : AppColors.graySecondary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  final int current;

  const _TrackPainter(this.current);

  @override
  void paint(Canvas canvas, Size size) {
    final count = OrderProgress.steps.length;
    final cell = size.width / count;
    final y = size.height / 2;
    // Each dot sits over the middle of its label.
    double x(int index) => cell * (index + 0.5);
    void bar(double to, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(
        x(0),
        y - 4,
        to,
        y + 4,
        const Radius.circular(AppRadius.small),
      ),
      Paint()..color = color,
    );
    bar(x(count - 1), AppColors.grayLine);
    bar(x(current.clamp(0, count - 1)), AppColors.success);
    for (var index = 0; index < count; index++) {
      final center = Offset(x(index), y);
      if (index < current) {
        canvas.drawCircle(center, 8, Paint()..color = AppColors.success);
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - 3.5, y + 0.3)
            ..lineTo(center.dx - 1, y + 2.8)
            ..lineTo(center.dx + 3.8, y - 2.4),
          Paint()
            ..color = AppColors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      } else if (index == current) {
        canvas.drawCircle(center, 9, Paint()..color = AppColors.deepNavy);
        canvas.drawCircle(center, 4, Paint()..color = AppColors.white);
      } else {
        canvas.drawCircle(center, 5, Paint()..color = AppColors.grayLine);
        canvas.drawCircle(center, 3, Paint()..color = AppColors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.current != current;
}
