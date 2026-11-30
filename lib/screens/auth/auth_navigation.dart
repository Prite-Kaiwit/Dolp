import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../main_navigation_screen.dart';
import 'location_permission_screen.dart';

/// After sign-in or registration: members without a home area pick one
/// first, everyone else goes straight to the main screen.
void openHomeAfterSignIn(BuildContext context) {
  final user = AppState().currentUser;
  final nextScreen =
      user.homeLat == null || user.homeLng == null || user.homeLabel.isEmpty
      ? const LocationPermissionScreen()
      : const MainNavigationScreen();
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => nextScreen),
    (route) => false,
  );
}

/// Shows [message] in a snack bar that stays visible across navigation.
void showAuthMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
