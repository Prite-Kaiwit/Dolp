import 'package:flutter/material.dart';

import '../../auth/phone_auth_service.dart';
import '../../constants/app_info.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../state/push_notifications.dart';
import '../../theme/app_theme.dart';
import '../../widgets/google_mark.dart';
import '../../widgets/safety_tips_sheet.dart';
import '../auth/location_permission_screen.dart';
import '../auth/login_screen.dart';
import '../auth/splash_onboarding_screen.dart';
import 'area_alert_settings_screen.dart';
import 'blocked_users_screen.dart';
import 'edit_profile_screen.dart';

/// App settings: account, notifications, privacy and about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final user = appState.currentUser;
        final isGuest = user.role == UserRole.guest;
        void open(Widget screen) => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => screen),
        );
        return Scaffold(
          appBar: AppBar(title: const Text('ตั้งค่า')),
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              if (isGuest)
                ListTile(
                  leading: const Icon(Icons.login_rounded),
                  title: const Text('เข้าสู่ระบบ'),
                  subtitle: const Text(
                    'เข้าสู่ระบบเพื่อแก้ไขโปรไฟล์และตั้งค่าการแจ้งเตือน',
                  ),
                  onTap: () => open(const LoginScreen()),
                )
              else ...[
                const _SectionHeader('บัญชี'),
                ListTile(
                  key: const ValueKey('settings-edit-profile'),
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('แก้ไขโปรไฟล์'),
                  subtitle: Text(user.name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open(const EditProfileScreen()),
                ),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('พื้นที่ของฉัน'),
                  subtitle: Text(
                    user.homeLabel.isEmpty
                        ? 'ยังไม่ได้ตั้งค่าพื้นที่'
                        : user.homeLabel,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      open(const LocationPermissionScreen(editing: true)),
                ),
                const _SectionHeader('การเข้าสู่ระบบ'),
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: const Text('เบอร์โทรศัพท์'),
                  trailing: Text(
                    user.phone,
                    style: const TextStyle(color: AppColors.graySecondary),
                  ),
                ),
                const _GoogleLinkTile(),
                const _SectionHeader('การแจ้งเตือน'),
                const PushSwitch(),
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: const Text('แจ้งเตือนประกาศใหม่ในพื้นที่'),
                  subtitle: Text(_alertSummary(appState, user.id)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open(const AreaAlertSettingsScreen()),
                ),
                const _SectionHeader('ความเป็นส่วนตัวและความปลอดภัย'),
                ListTile(
                  leading: const Icon(Icons.block_outlined),
                  title: const Text('รายชื่อที่บล็อก'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open(const BlockedUsersScreen()),
                ),
              ],
              if (isGuest) const _SectionHeader('ความปลอดภัย'),
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('แนวทางซื้อขายอย่างระมัดระวัง'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showSafetyTipsSheet(context, force: true),
              ),
              const _SectionHeader('เกี่ยวกับแอป'),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: Text('$appName เวอร์ชัน $appVersion'),
                subtitle: const Text(appTagline),
              ),
              if (!isGuest) ...[
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: OutlinedButton(
                    key: const ValueKey('settings-logout'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () {
                      appState.loginAsGuest();
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SplashOnboardingScreen(),
                        ),
                        (route) => false,
                      );
                    },
                    child: const Text('ออกจากระบบ'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _alertSummary(AppState appState, String userId) {
    final subscription = appState.areaAlertSubscriptionFor(userId);
    if (!subscription.enabled) return 'ปิดอยู่';
    return 'เปิด รัศมี ${subscription.radiusKm.toStringAsFixed(0)} กม.';
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 2),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: AppFont.strong,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// Shows whether Google is linked to this phone account, and links it.
class _GoogleLinkTile extends StatefulWidget {
  const _GoogleLinkTile();

  @override
  State<_GoogleLinkTile> createState() => _GoogleLinkTileState();
}

class _GoogleLinkTileState extends State<_GoogleLinkTile> {
  bool _busy = false;

  Future<void> _link() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final linked = await AppState().googleAuth.linkCurrentUser();
      if (linked) {
        messenger.showSnackBar(
          const SnackBar(content: Text('เชื่อม Google แล้ว')),
        );
      }
    } on PhoneAuthFailure catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = AppState().googleAuth.linkedEmail;
    final linked = email != null;
    return ListTile(
      key: const ValueKey('settings-google'),
      leading: const SizedBox(
        width: 24,
        child: Center(child: GoogleMark(size: 20)),
      ),
      title: const Text('Google'),
      subtitle: Text(
        linked
            ? (email.isEmpty ? 'เข้าสู่ระบบด้วย Google ได้' : email)
            : 'เชื่อมไว้เพื่อเข้าสู่ระบบโดยไม่ต้องรอ OTP',
      ),
      trailing: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : linked
          ? const Text(
              'เชื่อมแล้ว',
              style: TextStyle(
                color: AppColors.success,
                fontWeight: FontWeight.w600,
              ),
            )
          : TextButton(onPressed: _link, child: const Text('เชื่อม')),
    );
  }
}
