import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../state/favorites.dart';
import 'sea_motion.dart';
export '../state/favorites.dart';

class LikeButton extends StatefulWidget {
  final String productId;
  const LikeButton(this.productId, {super.key});
  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton> {
  int _burst = 0;
  @override
  Widget build(BuildContext context) {
    final favorites = Favorites.instance;
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final liked = favorites.contains(widget.productId);
        final icon = Icon(
          liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 22,
          color: liked ? const Color(0xFFE32E61) : AppColors.deepNavy,
        );
        return Material(
          color: Colors.white,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: liked ? 'เลิกถูกใจ' : 'ถูกใจ',
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            padding: EdgeInsets.zero,
            icon:
                liked && _burst > 0 && !MediaQuery.disableAnimationsOf(context)
                ? HeartBurst(key: ValueKey(_burst), child: icon)
                : icon,
            onPressed: () {
              if (!liked) _burst++;
              HapticFeedback.lightImpact();
              favorites.setLiked(widget.productId, !liked);
            },
          ),
        );
      },
    );
  }
}

/// The explicit button remains the accessible way to like or unlike.
class LikeablePhoto extends StatefulWidget {
  final String productId;
  final Object? heroTag;
  final Widget child;
  const LikeablePhoto({
    super.key,
    required this.productId,
    this.heroTag,
    required this.child,
  });
  @override
  State<LikeablePhoto> createState() => _LikeablePhotoState();
}

class _LikeablePhotoState extends State<LikeablePhoto> {
  int _burst = 0;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final tag = widget.heroTag;
    return GestureDetector(
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      onDoubleTap: () {
        if (!Favorites.instance.contains(widget.productId)) {
          HapticFeedback.lightImpact();
        }
        Favorites.instance.setLiked(widget.productId, true);
        if (!reduced) setState(() => _burst++);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (tag != null && !reduced)
            Hero(tag: tag, child: widget.child)
          else
            widget.child,
          if (_burst > 0 && !reduced)
            IgnorePointer(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_burst),
                  duration: const Duration(milliseconds: 780),
                  tween: Tween(begin: 0, end: 1),
                  onEnd: () => setState(() => _burst = 0),
                  builder: (_, t, child) => Opacity(
                    opacity: ((1 - t) * 3).clamp(0, 1),
                    child: Transform.scale(
                      scale: Curves.easeOutBack.transform((t * 3).clamp(0, 1)),
                      child: child,
                    ),
                  ),
                  child: const HeartBurst(
                    child: Icon(
                      Icons.favorite_rounded,
                      size: 76,
                      color: Color(0xFFFF5069),
                      shadows: [
                        Shadow(color: Colors.white, blurRadius: 10),
                        Shadow(
                          color: Colors.black26,
                          offset: Offset(0, 4),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
