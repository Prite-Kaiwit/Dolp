import 'dart:math' as math;
import 'package:flutter/cupertino.dart'
    show CupertinoSliverRefreshControl, RefreshIndicatorMode;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class DolphinRefresh extends StatelessWidget {
  final RefreshCallback onRefresh;
  const DolphinRefresh({super.key, required this.onRefresh});
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return CupertinoSliverRefreshControl(
      refreshTriggerPullDistance: 112,
      refreshIndicatorExtent: 94,
      onRefresh: onRefresh,
      builder: (context, mode, pull, trigger, extent) {
        if (mode == RefreshIndicatorMode.inactive) {
          return const SizedBox.shrink();
        }
        final working = mode == RefreshIndicatorMode.refresh;
        final ready = mode == RefreshIndicatorMode.armed || pull >= trigger;
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: working && !reduced ? 1 : 0),
                duration: const Duration(milliseconds: 630),
                builder: (_, t, _) => CustomPaint(
                  painter: _Jump(reduced ? 1 : (pull / trigger).clamp(0, 1), t),
                ),
              ),
              if (pull > 45)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 5,
                  child: Text(
                    working
                        ? 'กำลังรีเฟรช…'
                        : ready
                        ? 'ปล่อยเพื่อรีเฟรช'
                        : 'ดึงลงเพื่อรีเฟรช',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppFont.body,
                      fontWeight: FontWeight.bold,
                      color: AppColors.deepNavy,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Jump extends CustomPainter {
  final double progress, phase;
  _Jump(this.progress, this.phase);
  @override
  void paint(Canvas canvas, Size size) {
    final jump = math.sin(phase * math.pi);
    final baseline = size.height - 32;
    final brush = Paint();
    for (var layer = 0; layer < 2; layer++) {
      final wave = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width + 4; x += 4) {
        wave.lineTo(
          x,
          baseline + 6 * layer + 5 * math.sin(x / 28 + layer * 2 + phase * 6),
        );
      }
      wave.lineTo(size.width, size.height);
      canvas.drawPath(
        wave,
        brush..color = layer == 0 ? AppColors.aquaPale : AppColors.aquaLight,
      );
    }
    canvas.save();
    canvas.translate(size.width / 2, baseline - 19 * progress - 9 * jump);
    for (var i = 0; i < 6; i++) {
      canvas.drawCircle(
        Offset(
          (i.isEven ? 1 : -1) * (40 + i * 4.0),
          10 - 5 * (i % 3) - 12 * jump,
        ),
        2 + i % 3.0,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = AppColors.aqua,
      );
    }
    canvas.rotate(-.22 * progress + .32 * phase);
    canvas.scale(.7 + .3 * progress);
    final body = Path()
      ..moveTo(-23, 6)
      ..quadraticBezierTo(-20, -7, -8, -12)
      ..quadraticBezierTo(-12, -18, -15, -18)
      ..quadraticBezierTo(-5, -21, 2, -14)
      ..cubicTo(15, -16, 23, -10, 23, -3)
      ..cubicTo(35, -4, 31, 4, 22, 6)
      ..quadraticBezierTo(13, 15, -3, 9)
      ..quadraticBezierTo(-13, 4, -20, 10)
      ..quadraticBezierTo(-18, 17, -27, 20)
      ..lineTo(-27, 12)
      ..quadraticBezierTo(-36, 12, -37, 5)
      ..quadraticBezierTo(-29, 2, -23, 6);
    brush.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.aqua, AppColors.oceanBlue],
    ).createShader(const Rect.fromLTRB(-36, -16, 30, 16));
    canvas.drawPath(body, brush);
    brush.shader = null;
    canvas.drawPath(
      Path()
        ..moveTo(-14, 5)
        ..quadraticBezierTo(-4, 1, 9, 4)
        ..quadraticBezierTo(21, 7, 28, 1)
        ..quadraticBezierTo(19, 14, 3, 10)
        ..lineTo(-14, 5),
      brush..color = Colors.white,
    );
    canvas.drawPath(
      Path()
        ..moveTo(4, 3)
        ..quadraticBezierTo(0, 14, -10, 14)
        ..lineTo(-4, 3),
      brush..color = AppColors.oceanBlueDark,
    );
    canvas.drawCircle(
      const Offset(14, -5),
      2.7,
      brush..color = AppColors.deepNavy,
    );
    canvas.drawCircle(const Offset(15, -6), 1, brush..color = Colors.white);
    canvas.drawPath(
      Path()
        ..moveTo(16, 1)
        ..quadraticBezierTo(20, 5, 25, 1),
      Paint()
        ..color = AppColors.deepNavy
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Jump old) =>
      old.progress != progress || old.phase != phase;
}
