import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class CustomSearchBar extends StatelessWidget {
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool readOnly;
  final String hintText;

  /// Shows a clear button when set.
  final VoidCallback? onClear;

  const CustomSearchBar({
    super.key,
    this.controller,
    this.onChanged,
    this.onTap,
    this.readOnly = false,
    this.hintText = 'หาของหรือร้านใกล้คุณ',
    this.onClear,
  });

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    readOnly: readOnly,
    onTap: onTap,
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hintText,
      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.oceanBlue),
      suffixIcon: onClear == null
          ? null
          : IconButton(
              tooltip: 'ล้างคำค้นหา',
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
