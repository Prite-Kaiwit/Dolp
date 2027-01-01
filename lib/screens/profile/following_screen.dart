import 'package:flutter/material.dart';
import '../../state/social.dart';
import '../../state/app_state.dart';
import '../../models/user.dart';
import '../../models/product.dart';
import '../../utils/avatar_image.dart';
import '../auth/login_screen.dart';
import 'shop_profile_screen.dart';

class FollowShopButton extends StatelessWidget {
  final UserModel shop;
  const FollowShopButton(this.shop, {super.key});
  @override
  Widget build(BuildContext context) {
    final social = Social.instance;
    return ListenableBuilder(
      listenable: social,
      builder: (context, _) {
        final following = social.shops.contains(shop.id);
        return OutlinedButton.icon(
          onPressed: () async {
            if (!AppState().isLoggedIn) {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
              );
              return;
            }
            final ok = await social.follow(shop.id, !following);
            if (!ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'บันทึกการติดตามไม่ได้ กรุณาตรวจสอบบัญชีและการเชื่อมต่อ',
                  ),
                ),
              );
            }
          },
          icon: Icon(
            following ? Icons.check_circle_rounded : Icons.add_rounded,
          ),
          label: Text(following ? 'กำลังติดตาม' : 'ติดตามร้าน'),
        );
      },
    );
  }
}

class FollowingScreen extends StatelessWidget {
  const FollowingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppState(), social = Social.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('ร้านที่ติดตาม')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([app, social]),
          builder: (_, _) {
            final shops = app.users
                .where(
                  (u) =>
                      social.shops.contains(u.id) &&
                      u.isShop &&
                      !u.isSuspended &&
                      !app.areUsersBlocked(app.currentUser.id, u.id),
                )
                .toList();
            if (shops.isEmpty) {
              return Center(
                child: Text(
                  social.unavailable
                      ? 'ยังเชื่อมต่อรายการติดตามไม่ได้'
                      : 'ยังไม่ได้ติดตามร้านค้า',
                ),
              );
            }
            final latest = <String, ProductModel>{};
            for (final p in app.products) {
              if (p.status == ListingStatus.active &&
                  (latest[p.sellerId] == null ||
                      p.createdAt.isAfter(latest[p.sellerId]!.createdAt))) {
                latest[p.sellerId] = p;
              }
            }
            shops.sort(
              (a, b) => (latest[b.id]?.createdAt.millisecondsSinceEpoch ?? 0)
                  .compareTo(
                    latest[a.id]?.createdAt.millisecondsSinceEpoch ?? 0,
                  ),
            );
            return ListView.builder(
              itemCount: shops.length,
              itemBuilder: (context, i) {
                final s = shops[i];
                return ListTile(
                  leading: CircleAvatar(
                    foregroundImage: avatarImage(s.avatarUrl),
                    onForegroundImageError: (_, _) {},
                    child: const Icon(Icons.storefront_outlined),
                  ),
                  title: Text(s.displayName),
                  subtitle: Text(
                    latest[s.id]?.title ?? 'ยังไม่มีสินค้า',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ShopProfileScreen(shopUserId: s.id),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
