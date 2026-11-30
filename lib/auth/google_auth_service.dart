import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'phone_auth_service.dart';

/// The Google account picked on the login screen.
class GoogleAccount {
  const GoogleAccount({
    required this.email,
    this.authUid = '',
    this.name,
    this.photoUrl,
    this.localPhone,
  });

  final String email;

  /// Firebase user ID when [localPhone] is set (already signed in).
  final String authUid;
  final String? name;
  final String? photoUrl;

  /// The phone (`0XXXXXXXXX`) this Google account is already linked to, so
  /// signing in is done. Null on first use: the phone must be confirmed by
  /// OTP, then [GoogleAuthService.linkPending] attaches Google to it.
  final String? localPhone;
}

/// Google sign-in on top of phone accounts. Every member is a phone; Google
/// is only a second way into that same phone's Firebase user.
abstract interface class GoogleAuthService {
  /// Shows the Google account picker. Returns null when the user closes it.
  /// Throws [PhoneAuthFailure] when sign-in fails.
  Future<GoogleAccount?> signIn();

  /// Attaches the Google account from the last [signIn] to the Firebase user
  /// now signed in by phone OTP. Throws [PhoneAuthFailure] on failure.
  Future<void> linkPending();

  /// Picks a Google account and attaches it to the signed-in phone user
  /// (from the settings screen). Returns false when the picker was closed.
  Future<bool> linkCurrentUser();

  /// The Google email linked to the signed-in user, if any.
  String? get linkedEmail;
}

/// `+66812345678` -> `0812345678`.
String? toLocalPhone(String? e164) {
  if (e164 == null || !e164.startsWith('+66')) return null;
  return '0${e164.substring(3)}';
}

class FirebaseGoogleAuthService implements GoogleAuthService {
  FirebaseGoogleAuthService(this._auth);

  final FirebaseAuth _auth;
  Future<void>? _initialized;
  OAuthCredential? _pending;

  static const _provider = 'google.com';

  Future<void> _init() => _initialized ??= GoogleSignIn.instance.initialize();

  /// Opens the picker and returns its credential, or null when closed.
  Future<(GoogleSignInAccount, OAuthCredential)?> _pick() async {
    try {
      await _init();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const PhoneAuthFailure('ไม่ได้รับข้อมูลจาก Google กรุณาลองใหม่');
      }
      return (account, GoogleAuthProvider.credential(idToken: idToken));
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      debugPrint('Google sign-in failed: ${error.code} ${error.description}');
      throw PhoneAuthFailure(
        'เข้าสู่ระบบด้วย Google ไม่สำเร็จ (${error.code.name})',
      );
    }
  }

  @override
  Future<GoogleAccount?> signIn() async {
    final picked = await _pick();
    if (picked == null) return null;
    final (account, credential) = picked;
    try {
      final result = await _auth.signInWithCredential(credential);
      final user = result.user!;
      final localPhone = toLocalPhone(user.phoneNumber);
      if (localPhone == null) {
        // Not linked to a phone yet. A Google-only Firebase user can never
        // own a profile (the rules require a phone), so drop it and keep the
        // credential for linking once the phone is confirmed.
        _pending = credential;
        await user.delete();
        await _auth.signInAnonymously();
      }
      return GoogleAccount(
        email: account.email,
        authUid: localPhone == null ? '' : user.uid,
        name: account.displayName,
        photoUrl: account.photoUrl,
        localPhone: localPhone,
      );
    } on FirebaseAuthException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> linkPending() async {
    final credential = _pending;
    final user = _auth.currentUser;
    if (credential == null || user == null) return;
    try {
      await user.linkWithCredential(credential);
      _pending = null;
    } on FirebaseAuthException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<bool> linkCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null || user.phoneNumber == null) {
      throw const PhoneAuthFailure('กรุณาเข้าสู่ระบบด้วยเบอร์โทรก่อน');
    }
    final picked = await _pick();
    if (picked == null) return false;
    try {
      await user.linkWithCredential(picked.$2);
      return true;
    } on FirebaseAuthException catch (error) {
      throw _failure(error);
    }
  }

  @override
  String? get linkedEmail {
    for (final info in _auth.currentUser?.providerData ?? const <UserInfo>[]) {
      if (info.providerId == _provider) return info.email ?? '';
    }
    return null;
  }

  static PhoneAuthFailure _failure(FirebaseAuthException error) {
    debugPrint('Google link failed: ${error.code} ${error.message}');
    return PhoneAuthFailure(switch (error.code) {
      'provider-already-linked' =>
        'บัญชีของเบอร์นี้เชื่อมกับ Google อื่นอยู่แล้ว',
      'credential-already-in-use' =>
        'บัญชี Google นี้เชื่อมกับเบอร์อื่นอยู่แล้ว',
      'operation-not-allowed' => 'ยังไม่ได้เปิดการเข้าสู่ระบบด้วย Google',
      'invalid-credential' => 'ข้อมูลจาก Google หมดอายุ กรุณาลองใหม่',
      'network-request-failed' => 'เชื่อมต่ออินเทอร์เน็ตไม่ได้',
      _ => 'เข้าสู่ระบบด้วย Google ไม่สำเร็จ (${error.code})',
    });
  }
}

/// Offline stand-in for tests and builds without Firebase: always picks the
/// same account, not yet linked to a phone.
class LocalGoogleAuthService implements GoogleAuthService {
  LocalGoogleAuthService({this.account = defaultAccount});

  static const defaultAccount = GoogleAccount(
    email: 'test.user@gmail.com',
    name: 'Test User',
  );

  final GoogleAccount? account;
  bool _hasPending = false;

  @override
  String? linkedEmail;

  @override
  Future<GoogleAccount?> signIn() async {
    final picked = account;
    if (picked == null) return null;
    if (picked.localPhone == null) {
      _hasPending = true;
    } else {
      linkedEmail = picked.email;
    }
    return picked;
  }

  @override
  Future<void> linkPending() async {
    if (!_hasPending) return;
    _hasPending = false;
    linkedEmail = account?.email;
  }

  @override
  Future<bool> linkCurrentUser() async {
    if (account == null) return false;
    linkedEmail = account!.email;
    return true;
  }
}
