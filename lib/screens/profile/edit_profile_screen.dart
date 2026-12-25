import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/avatar_image.dart';
import '../../utils/photo_picker.dart';
import '../auth/location_permission_screen.dart';

/// Edits the signed-in member's name, photo and home area.
class EditProfileScreen extends StatefulWidget {
  final AvatarPicker? pickAvatar;

  const EditProfileScreen({super.key, this.pickAvatar});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _appState = AppState();
  late final TextEditingController _nameController;
  String? _newAvatar;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _appState.currentUser.name);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    try {
      final bytes = await askForAvatarPhoto(context, pick: widget.pickAvatar);
      if (!mounted || bytes == null) return;
      setState(() {
        _newAvatar = avatarDataUri(bytes);
        _error = null;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = 'เลือกรูปไม่สำเร็จ: ${error.message ?? error.code}',
      );
    }
  }

  Future<void> _changeArea() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const LocationPermissionScreen(editing: true),
      ),
    );
    if (mounted) setState(() {});
  }

  void _save() {
    final error = _appState.updateCurrentUserProfile(
      name: _nameController.text,
      avatarUrl: _newAvatar,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('บันทึกโปรไฟล์แล้ว')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final user = _appState.currentUser;
    final avatar = _newAvatar ?? user.avatarUrl;
    return Scaffold(
      appBar: AppBar(title: const Text('แก้ไขโปรไฟล์')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: AppColors.aquaPale,
                    // A broken or offline photo falls back to the initial.
                    onForegroundImageError: (_, _) {},
                    foregroundImage: avatar.isEmpty
                        ? null
                        : avatarImage(avatar),
                    child: Text(
                      user.name.isEmpty ? '?' : user.name.characters.first,
                      style: const TextStyle(fontSize: AppFont.figure),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filled(
                      key: const ValueKey('edit-profile-photo'),
                      tooltip: 'เปลี่ยนรูปโปรไฟล์',
                      onPressed: _changePhoto,
                      icon: const Icon(
                        Icons.photo_camera_outlined,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'ชื่อที่แสดง',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('edit-profile-name'),
              controller: _nameController,
              maxLength: AppStateAuth.maxProfileNameLength,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(hintText: 'ชื่อของคุณ'),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'เบอร์โทรศัพท์',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_iphone_outlined),
              title: Text(user.phone),
              subtitle: const Text('ยืนยันด้วย OTP แล้ว เปลี่ยนเบอร์ไม่ได้'),
            ),
            const SizedBox(height: 8),
            const Text(
              'พื้นที่ของฉัน',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            ListTile(
              key: const ValueKey('edit-profile-area'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on_outlined),
              title: Text(
                user.homeLabel.isEmpty
                    ? 'ยังไม่ได้ตั้งค่าพื้นที่'
                    : user.homeLabel,
              ),
              subtitle: const Text('ใช้คำนวณระยะทางไปยังประกาศ'),
              trailing: const Text(
                'เปลี่ยน',
                style: TextStyle(color: AppColors.oceanBlue),
              ),
              onTap: _changeArea,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                key: const ValueKey('edit-profile-save'),
                onPressed: _save,
                child: const Text('บันทึก'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
