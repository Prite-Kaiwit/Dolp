import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'sea_motion.dart';

class LikeButton extends StatefulWidget {
  final String productId;
  const LikeButton(this.productId, {super.key});

  static SharedPreferences? _prefs;
  static final _changes = ValueNotifier<int>(0);
  static final _likes = <String, Set<String>>{};
  static Future<void> initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (error) {
      debugPrint('Likes available in memory only: $error');
    }
  }

  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton> {
  int _burst = 0;
  @override
  Widget build(BuildContext context) {
    final key = 'dolp.likes.${AppState().currentUser.id}';
    final likes = LikeButton._likes.putIfAbsent(
      key,
      () => LikeButton._prefs?.getStringList(key)?.toSet() ?? <String>{},
    );
    return ValueListenableBuilder(
      valueListenable: LikeButton._changes,
      builder: (context, _, _) {
        final liked = likes.contains(widget.productId);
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
            onPressed: () async {
              if (!likes.remove(widget.productId)) {
                likes.add(widget.productId);
                _burst++;
              }
              LikeButton._changes.value++;
              try {
                await LikeButton._prefs?.setStringList(key, likes.toList());
              } catch (error) {
                debugPrint('Could not save likes: $error');
              }
            },
          ),
        );
      },
    );
  }
}
