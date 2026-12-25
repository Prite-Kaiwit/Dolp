import 'package:flutter/material.dart';

import '../../auth/google_auth_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/avatar_image.dart';
import '../../widgets/google_mark.dart';
import '../../widgets/phone_number_field.dart';
import 'phone_otp_screen.dart';

/// First Google sign-in: confirm a phone by OTP, then Google is linked to
/// that phone's account (or to a new account registered with it).
class GooglePhoneScreen extends StatefulWidget {
  final GoogleAccount account;

  const GooglePhoneScreen({super.key, required this.account});

  @override
  State<GooglePhoneScreen> createState() => _GooglePhoneScreenState();
}

class _GooglePhoneScreenState extends State<GooglePhoneScreen> {
  final _phoneController = TextEditingController();
  String? _phoneError;

  void _requestOtp() {
    final phone = _phoneController.text.trim();
    final error = RegExp(r'^0\d{9}$').hasMatch(phone)
        ? null
        : 'กรุณากรอกเบอร์โทร 10 หลักขึ้นต้นด้วย 0';
    setState(() => _phoneError = error);
    if (error != null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PhoneOtpScreen(phone: phone, google: widget.account),
      ),
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ยืนยันเบอร์โทรศัพท์')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AccountCard(account: widget.account),
              const SizedBox(height: 24),
              const Text(
                'อีกขั้นเดียว',
                style: TextStyle(
                  fontSize: AppFont.heading,
                  fontWeight: FontWeight.bold,
                  color: AppColors.deepNavy,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'ยืนยันเบอร์โทรเพื่อให้ผู้ซื้อและผู้ขายมั่นใจว่าเป็นคนจริง '
                'ทำแค่ครั้งแรกครั้งเดียว',
                style: TextStyle(
                  fontSize: AppFont.body,
                  height: 1.5,
                  color: AppColors.graySecondary,
                ),
              ),
              const SizedBox(height: 24),
              PhoneNumberField(
                controller: _phoneController,
                errorText: _phoneError,
                onChanged: (_) {
                  if (_phoneError != null) setState(() => _phoneError = null);
                },
                onSubmitted: (_) => _requestOtp(),
              ),
              const SizedBox(height: 12),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.link_rounded,
                    size: 18,
                    color: AppColors.oceanBlue,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'ถ้าเบอร์นี้มีบัญชีอยู่แล้ว เราจะผูก Google เข้ากับบัญชีเดิม',
                      style: TextStyle(
                        fontSize: AppFont.tiny,
                        color: AppColors.graySecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _requestOtp,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.medium),
                    ),
                  ),
                  child: const Text(
                    'ขอรหัส OTP',
                    style: TextStyle(
                      fontSize: AppFont.strong,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final GoogleAccount account;

  const _AccountCard({required this.account});

  @override
  Widget build(BuildContext context) {
    final name = account.name?.trim() ?? '';
    final photo = account.photoUrl;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.grayBg,
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.aquaLight,
            backgroundImage: photo == null ? null : avatarImage(photo),
            child: photo == null
                ? Text(
                    name.isEmpty ? '?' : name.characters.first,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.deepNavy,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name.isNotEmpty)
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.deepNavy,
                    ),
                  ),
                Text(
                  account.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppFont.tiny,
                    color: AppColors.graySecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const GoogleMark(size: 20),
        ],
      ),
    );
  }
}
