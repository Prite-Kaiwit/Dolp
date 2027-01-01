// Admin multicast and the device rules expect FCM tokens. Switching to FID
// requires migrating both the sender and the Android manifest together.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/profile/notifications_screen.dart';

class DeviceRegistry {
  DeviceRegistry(FirebaseFirestore db, String uid, String installation)
    : _doc = db
          .collection('social')
          .doc(uid)
          .collection('devices')
          .doc(installation);
  final DocumentReference<Map<String, dynamic>> _doc;
  Future<void> save(String token) =>
      _doc.set({'token': token, 'updatedAt': FieldValue.serverTimestamp()});
  Future<void> remove() => _doc.delete();
}

class PushNotifications extends ChangeNotifier with WidgetsBindingObserver {
  PushNotifications._();
  static final instance = PushNotifications._();
  final navigator = GlobalKey<NavigatorState>();
  bool enabled = false, busy = false;
  String? error;
  String? _uid;
  FirebaseFirestore? _db;
  Future<void> _queue = Future.value();
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  bool get available => _uid != null;

  void bind(FirebaseFirestore db, String? uid) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final first = _db == null;
    if (!first && uid == _uid) return;
    _db = db;
    _uid = uid;
    enabled = false;
    if (first) {
      WidgetsBinding.instance.addObserver(this);
      FirebaseMessaging.onMessage.listen(_foreground);
      FirebaseMessaging.onMessageOpenedApp.listen(_open);
      _messaging.onTokenRefresh.listen((token) {
        if (enabled) _sync(token: token);
      }, onError: (Object e) => debugPrint('FCM token refresh unavailable'));
      unawaited(_initial());
    }
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy && available) _sync();
  }

  Future<void> _initial() async {
    try {
      final message = await _messaging.getInitialMessage();
      if (message != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _open(message));
        WidgetsBinding.instance.ensureVisualUpdate();
      }
    } on FirebaseException {
      debugPrint('FCM launch unavailable');
    }
  }

  void _open(RemoteMessage message) {
    if (_uid == null || message.data['uid'] != _uid) return;
    navigator.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
  }

  void _foreground(RemoteMessage message) {
    final context = navigator.currentContext;
    if (context == null || !enabled || message.data['uid'] != _uid) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message.notification?.body ?? 'มีการแจ้งเตือนใหม่'),
        action: SnackBarAction(
          label: 'เปิดดู',
          onPressed: () => _open(message),
        ),
      ),
    );
  }

  void toggle(bool value) => _sync(request: value);
  int _version = 0;
  void _sync({bool? request, String? token}) {
    final uid = _uid;
    final version = ++_version;
    busy = true;
    error = null;
    notifyListeners();
    _queue = _queue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final owner = prefs.getString('push.owner');
        if (owner != null && owner != uid) {
          // Auth may already have signed out. Invalidate the token even when
          // Firestore can no longer delete the previous account's document.
          await _messaging.setAutoInitEnabled(false);
          await _messaging.deleteToken();
          await prefs.remove('push.owner');
        }
        if (uid == null || uid != _uid) return;
        final pref = 'push.optIn.$uid';
        final wanted = request ?? prefs.getBool(pref) ?? false;
        if (!wanted && owner != uid) return;
        final installation =
            prefs.getString('push.installation') ??
            _db!.collection('social').doc().id;
        await prefs.setString('push.installation', installation);
        final registry = DeviceRegistry(_db!, uid, installation);
        final allowed =
            wanted &&
            (request == true
                        ? await _messaging.requestPermission()
                        : await _messaging.getNotificationSettings())
                    .authorizationStatus ==
                AuthorizationStatus.authorized;
        if (uid != _uid) return;
        if (!allowed) {
          if (wanted) error = 'กรุณาอนุญาตการแจ้งเตือนในการตั้งค่า Android';
          await prefs.setBool(pref, false);
          if (owner == uid) {
            await _messaging.setAutoInitEnabled(false);
            await _messaging.deleteToken();
            enabled = false;
            await registry.remove().timeout(const Duration(seconds: 10));
            await prefs.remove('push.owner');
          }
          return;
        }
        await prefs.setString('push.owner', uid);
        await _messaging.setAutoInitEnabled(true);
        final current = token ?? await _messaging.getToken();
        if (current == null) throw StateError('Token unavailable');
        if (uid != _uid) return;
        if (request != null || !enabled || token != null) {
          await registry.save(current).timeout(const Duration(seconds: 10));
        }
        await prefs.setBool(pref, true);
        if (uid == _uid) enabled = true;
      } catch (_) {
        if (uid == _uid) {
          error =
              'ตั้งค่าการแจ้งเตือนไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง';
        }
      } finally {
        if (_version == version) {
          busy = false;
          notifyListeners();
        }
      }
    });
  }
}

class PushSwitch extends StatelessWidget {
  const PushSwitch({super.key});
  @override
  Widget build(BuildContext context) {
    final push = PushNotifications.instance;
    return ListenableBuilder(
      listenable: push,
      builder: (_, child) {
        if (!push.available) return const SizedBox.shrink();
        return SwitchListTile(
          secondary: const Icon(Icons.notifications_outlined),
          title: const Text('แจ้งเตือนบนเครื่องนี้'),
          subtitle: Text(
            push.error ?? 'ข้อความ นัดหมาย คำสั่งซื้อ และสินค้าใหม่',
          ),
          value: push.enabled,
          onChanged: push.busy ? null : push.toggle,
        );
      },
    );
  }
}
