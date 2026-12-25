import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'brand_logo.dart';

class DolphinLoading extends StatefulWidget {
  const DolphinLoading({super.key});
  @override
  State<DolphinLoading> createState() => _DolphinLoadingState();
}

class _DolphinLoadingState extends State<DolphinLoading>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.reset();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.aquaPale,
    child: Center(
      child: AnimatedBuilder(
        animation: _wave,
        child: const BrandLogo(size: 84),
        builder: (context, child) {
          final phase = 2 * math.pi * _wave.value;
          return CustomPaint(
            painter: _SeaPainter(_Effect.bubbles, _wave.value),
            child: SizedBox.square(
              dimension: 240,
              child: Center(
                child: Transform.translate(
                  offset: Offset(0, -10 * math.sin(phase)),
                  child: Transform.rotate(
                    angle: 0.09 * math.sin(phase),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class RipplePin extends StatelessWidget {
  final Widget child;
  const RipplePin({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 3200),
      tween: Tween(begin: 0, end: 1),
      builder: (_, t, pin) =>
          CustomPaint(painter: _SeaPainter(_Effect.ripple, t), child: pin),
      child: child,
    );
  }
}

class HeartBurst extends StatelessWidget {
  final Widget child;
  const HeartBurst({super.key, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: const Duration(milliseconds: 480),
    tween: Tween(begin: 0, end: 1),
    builder: (_, t, icon) => CustomPaint(
      painter: _SeaPainter(_Effect.heart, t),
      child: Transform.scale(
        scale: 1 + 0.52 * math.sin(2 * math.pi * t) * (1 - t),
        child: icon,
      ),
    ),
    child: child,
  );
}

void celebrateDeal(BuildContext context) {
  _play(
    context,
    1550,
    (t) => CustomPaint(painter: _SeaPainter(_Effect.confetti, t)),
  );
}

void flyToCart(
  BuildContext context,
  GlobalKey photo,
  GlobalKey cart,
  Widget image,
) {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  Offset center(GlobalKey key) {
    final box = key.currentContext!.findRenderObject() as RenderBox;
    return box.localToGlobal(box.size.center(Offset.zero), ancestor: overlay);
  }

  final end = center(cart);
  final source = photo.currentContext == null ? Offset.zero : center(photo);
  final start = source.dy < 60
      ? Offset(overlay.size.width * .55, end.dy - 150)
      : source;
  final thumbnail = Material(
    elevation: 5,
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: image,
  );
  _play(context, 620, (t) {
    final progress = Curves.easeInOut.transform(t);
    final point =
        Offset.lerp(start, end, progress)! +
        Offset(48, -84) * math.sin(progress * math.pi);
    final radius = 36 * (1 - progress) + 7;
    return Stack(
      children: [
        Positioned.fromRect(
          rect: Rect.fromCircle(center: point, radius: radius),
          child: Opacity(
            opacity: 1 - math.pow(t, 6).toDouble(),
            child: thumbnail,
          ),
        ),
      ],
    );
  });
}

void _play(
  BuildContext context,
  int milliseconds,
  Widget Function(double) frame,
) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final route = ModalRoute.of(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: milliseconds),
            builder: (_, t, _) =>
                route?.isActive == false ? const SizedBox.shrink() : frame(t),
            onEnd: () {
              entry.remove();
              entry.dispose();
            },
          ),
        ),
      ),
    ),
  );
  Overlay.of(context).insert(entry);
}

enum _Effect { bubbles, ripple, heart, confetti }

class _SeaPainter extends CustomPainter {
  final _Effect effect;
  final double t;
  _SeaPainter(this.effect, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;
    final center = size.center(Offset.zero);
    switch (effect) {
      case _Effect.bubbles:
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6;
        for (var i = 0; i < 12; i++) {
          final p = (t + i * .37) % 1;
          final x =
              (i.isEven ? 1 : -1) *
              (62 + i % 4 * 11 + 6 * math.sin(p * 6.28 + i));
          paint.color = AppColors.aqua.withValues(
            alpha: .6 * math.sin(p * math.pi),
          );
          canvas.drawCircle(
            center + Offset(x, 100 - p * 200),
            3 + i % 5 * 1.4,
            paint,
          );
        }
      case _Effect.ripple:
        if (t == 1) return;
        final p = t * 3 % 1;
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.aqua.withValues(alpha: .82 * (1 - p));
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(center.dx, size.height * .88),
            width: size.width * (.25 + 1.1 * p),
            height: 5 + 16 * p,
          ),
          paint,
        );
      case _Effect.heart:
        for (var i = 0; i < 8; i++) {
          paint.color = (i.isEven ? Colors.pinkAccent : Colors.orangeAccent)
              .withValues(alpha: 1 - t);
          canvas.drawCircle(
            center +
                Offset.fromDirection(
                  i * math.pi / 4,
                  10 + 16 * Curves.easeOut.transform(t),
                ),
            2.4 * (1 - t),
            paint,
          );
        }
      case _Effect.confetti:
        const colors = [
          AppColors.aqua,
          Colors.pinkAccent,
          Colors.amber,
          Colors.tealAccent,
          AppColors.oceanBlue,
        ];
        for (var i = 0; i < 64; i++) {
          final side = i.isEven ? 1 : -1;
          final x =
              (side == 1 ? 0 : size.width) +
              side * size.width * t * (.2 + (i * 37 % 71) / 70);
          final y =
              size.height *
              (.74 - (2.1 + (i * 13 % 31) / 27) * t + 2.65 * t * t);
          paint.color = colors[i % 5].withValues(alpha: 1 - t * t);
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(i + t * 10);
          canvas.drawRect(const Rect.fromLTRB(-3, -6, 3, 6), paint);
          canvas.restore();
        }
    }
  }

  @override
  bool shouldRepaint(_SeaPainter old) => old.t != t || old.effect != effect;
}
