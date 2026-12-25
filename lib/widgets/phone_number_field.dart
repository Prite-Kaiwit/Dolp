import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// The 10-digit Thai phone input used on the login screens.
class PhoneNumberField extends StatelessWidget {
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  const PhoneNumberField({
    super.key,
    required this.controller,
    required this.errorText,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.medium);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'เบอร์โทรศัพท์',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: AppFont.body,
            color: AppColors.deepNavy,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          maxLength: 10,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: const TextStyle(
            fontSize: AppFont.strong,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
            color: AppColors.deepNavy,
          ),
          decoration: InputDecoration(
            hintText: '08XXXXXXXX',
            counterText: '',
            errorText: errorText,
            errorMaxLines: 2,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            prefixIcon: const Icon(
              Icons.phone_outlined,
              color: AppColors.oceanBlue,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(color: AppColors.grayLine),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(
                color: AppColors.oceanBlue,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(color: AppColors.error),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(color: AppColors.error, width: 1.5),
            ),
          ),
        ),
        if (errorText == null) ...[
          const SizedBox(height: 8),
          const Text(
            'เราจะส่งรหัส OTP 6 หลักทาง SMS เพื่อยืนยันตัวตน',
            style: TextStyle(
              color: AppColors.graySecondary,
              fontSize: AppFont.tiny,
            ),
          ),
        ],
      ],
    );
  }
}
