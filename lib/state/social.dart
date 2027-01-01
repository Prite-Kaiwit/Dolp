import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'app_state.dart';

/// Private subscriptions are separate from the shared marketplace snapshot.
class Social extends ChangeNotifier {
  static final instance = Social._();
  Social._();
  FirebaseFirestore? _db;
  String? _uid;
  String? _profile;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final _shops = <String>{};
  Set<String> get shops => Set.unmodifiable(_shops);
  bool unavailable = false;
  int _epoch = 0;
  CollectionReference<Map<String, dynamic>> get _follows =>
      _db!.collection('social/$_uid/followedShops');

  void bind(FirebaseFirestore db, String? uid, String profile) {
    if (_uid == uid && _profile == profile && identical(_db, db)) return;
    final epoch = ++_epoch;
    _subscription?.cancel();
    _db = db;
    _uid = uid;
    _profile = profile;
    _shops.clear();
    unavailable = uid == null;
    if (uid != null) {
      _subscription = _follows.snapshots().listen(
        (s) {
          if (epoch != _epoch) return;
          _shops
            ..clear()
            ..addAll(s.docs.map((d) => d.id));
          unavailable = false;
          notifyListeners();
        },
        onError: (Object error) {
          if (epoch != _epoch) return;
          unavailable = true;
          _shops.clear();
          notifyListeners();
        },
      );
    }
    notifyListeners();
  }

  Future<bool> follow(String id, bool value) async {
    final app = AppState();
    if (_uid == null ||
        _profile != app.currentUser.id ||
        !app.isLoggedIn ||
        id == _profile) {
      return false;
    }
    final seller = app.userById(id);
    if (value &&
        (seller == null ||
            !seller.isShop ||
            seller.isSuspended ||
            app.areUsersBlocked(_profile!, id))) {
      return false;
    }
    final ref = _follows.doc(id);
    try {
      if (value) {
        await ref.set({
          'shopId': id,
          'userId': _profile,
          'followedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.delete();
      }
      return true;
    } on FirebaseException {
      return false;
    }
  }

  ChatActivity? openRoom(String id, String me, String peer) {
    if (_uid == null || me != _profile) return null;
    return ChatActivity(
      _db!.collection('conversations/$id/activity'),
      me,
      peer,
    );
  }
}

class ChatActivity extends ChangeNotifier {
  ChatActivity(this._room, this._me, this._peer) {
    _listen();
  }
  final CollectionReference<Map<String, dynamic>> _room;
  final String _me, _peer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _stream;
  Timer? _expiry, _idle, _throttle, _retry;
  bool _closed = false;
  bool _typing = false;
  bool peerTyping = false;
  String? readId;
  String? _sentRead;
  int _retries = 0;

  void _listen() {
    _stream = _room
        .doc(_peer)
        .snapshots()
        .listen(
          (snap) {
            if (_closed) return;
            final data = snap.data();
            readId = data?['readId'] as String?;
            final stamp = data?['typingAt'];
            final time = stamp is Timestamp
                ? stamp.toDate()
                : stamp is DateTime
                ? stamp
                : null;
            _expiry?.cancel();
            final remaining = time
                ?.add(const Duration(seconds: 6))
                .difference(DateTime.now());
            peerTyping =
                remaining != null &&
                remaining.inMilliseconds > 0 &&
                remaining.inSeconds <= 6;
            if (peerTyping) {
              _expiry = Timer(remaining!, () {
                peerTyping = false;
                notifyListeners();
              });
            }
            notifyListeners();
          },
          onError: (Object error) {
            if (_closed) return;
            peerTyping = false;
            readId = null;
            notifyListeners();
            // A new conversation can still be in the app's debounced write queue.
            if (_retries++ < 3) {
              _retry = Timer(Duration(seconds: _retries * 2), _listen);
            }
          },
        );
  }

  Future<void> _write(Map<String, dynamic> data) async {
    try {
      await _room.doc(_me).set(data, SetOptions(merge: true));
    } on FirebaseException {
      if (data['readId'] == _sentRead) _sentRead = null;
      if (data['typingAt'] != null) _typing = false;
    }
  }

  void markRead(String id) {
    if (_closed || id == _sentRead) return;
    _sentRead = id;
    unawaited(
      _write({
        'readId': id,
        'typingAt': _typing ? FieldValue.serverTimestamp() : null,
      }),
    );
  }

  void typing(bool active) {
    if (_closed) return;
    _idle?.cancel();
    if (!active) {
      _throttle?.cancel();
      if (_typing) unawaited(_write({'typingAt': null}));
      _typing = false;
      return;
    }
    _idle = Timer(const Duration(seconds: 3), () => typing(false));
    if (_typing && (_throttle?.isActive ?? false)) return;
    _typing = true;
    _throttle = Timer(const Duration(seconds: 2), () {});
    unawaited(_write({'typingAt': FieldValue.serverTimestamp()}));
  }

  @override
  void dispose() {
    typing(false);
    _closed = true;
    _stream?.cancel();
    _expiry?.cancel();
    _retry?.cancel();
    super.dispose();
  }
}
