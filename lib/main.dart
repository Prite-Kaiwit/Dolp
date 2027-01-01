import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'widgets/like_button.dart';
import 'widgets/sea_motion.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'auth/google_auth_service.dart';
import 'auth/phone_auth_service.dart';
import 'firebase_options.dart';
import 'persistence/firestore_persistence_store.dart';
import 'persistence/persistence_store.dart';
import 'persistence/shared_preferences_persistence_store.dart';
import 'constants/app_info.dart';
import 'theme/app_theme.dart';
import 'screens/auth/splash_onboarding_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'state/app_state.dart';
import 'state/social.dart';
import 'state/push_notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Anuphan',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(DolpApp(ready: _initialize()));
}

Future<bool> _initialize() async {
  await Favorites.instance.initialize();
  final store = await _createStore();
  AppState.configurePersistenceStore(store);
  await AppState().initialize();
  if (store is FirestorePersistenceStore) {
    final auth = FirebaseAuth.instance;
    final state = AppState();
    void syncAccount() {
      final user = auth.currentUser;
      final member = state.currentUser;
      final verified =
          state.isLoggedIn &&
          user != null &&
          !user.isAnonymous &&
          user.phoneNumber != null &&
          user.uid == member.authUid;
      Favorites.instance.bind(
        FirebaseFirestore.instance,
        verified ? user.uid : null,
        member.id,
      );
      Social.instance.bind(
        FirebaseFirestore.instance,
        verified ? user.uid : null,
        member.id,
      );
      PushNotifications.instance.bind(
        FirebaseFirestore.instance,
        verified ? user.uid : null,
      );
    }

    state.addListener(syncAccount);
    auth.userChanges().listen((_) => syncAccount());
    syncAccount();
  }
  return AppState().isLoggedIn;
}

Widget _landingPage(bool signedIn) =>
    signedIn ? const MainNavigationScreen() : const SplashOnboardingScreen();

class _Startup extends StatelessWidget {
  final Future<bool> ready;
  const _Startup({required this.ready});

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: ready,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        Error.throwWithStackTrace(snapshot.error!, snapshot.stackTrace!);
      }
      return AnimatedSwitcher(
        // Keep the ocean opaque while the destination fades in above it.
        transitionBuilder: (child, animation) => child is DolphinLoading
            ? child
            : FadeTransition(opacity: animation, child: child),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 300),
        child: snapshot.connectionState == ConnectionState.done
            ? _landingPage(snapshot.requireData)
            : const DolphinLoading(),
      );
    },
  );
}

/// Uses Firestore when Firebase is set up for this platform, otherwise the
/// on-device store, so desktop builds without Firebase config still run.
Future<PersistenceStore> _createStore() async {
  final local = SharedPreferencesPersistenceStore();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Firestore rules only admit signed-in clients. Guests sign in
    // anonymously; members replace that session by verifying their phone.
    final auth = FirebaseAuth.instance;
    if (auth.currentUser == null) await auth.signInAnonymously();
    AppState.configurePhoneAuth(FirebasePhoneAuthService(auth));
    AppState.configureGoogleAuth(FirebaseGoogleAuthService(auth));
    return FirestorePersistenceStore(
      firestore: FirebaseFirestore.instance,
      local: local,
      authUid: () => auth.currentUser?.uid,
      authPhone: () {
        final phone = auth.currentUser?.phoneNumber;
        return phone == null || phone.isEmpty ? null : phone;
      },
    );
  } catch (error) {
    // Without Firebase, sign-in falls back to the fixed test code 123456.
    debugPrint('Firebase unavailable, using local storage: $error');
    return local;
  }
}

class DolpApp extends StatelessWidget {
  final Future<bool>? ready;
  const DolpApp({super.key, this.ready});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: PushNotifications.instance.navigator,
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // Thai date and time pickers, whatever the phone's language.
      locale: const Locale('th'),
      supportedLocales: const [Locale('th')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
      home: ready == null
          ? _landingPage(AppState().isLoggedIn)
          : _Startup(ready: ready!),
    );
  }
}
