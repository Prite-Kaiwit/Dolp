import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_state.dart';

class Favorites extends ChangeNotifier {
  static final instance = Favorites();
  SharedPreferences? _prefs;
  final _local = <String, Set<String>>{};
  String? _profile;
  String? _uid;
  CollectionReference<Map<String, dynamic>>? _items;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final _cloud = <String>{};
  int _session = 0;
  bool syncFailed = false;

  String get _key => 'dolp.likes.${_profile ?? AppState().currentUser.id}';
  Set<String> get _localIds => _local.putIfAbsent(
    _key,
    () => _prefs?.getStringList(_key)?.toSet() ?? <String>{},
  );
  Set<String> get _ids => _items == null ? _localIds : _cloud;
  Iterable<String> get newestFirst => _ids.toList().reversed;
  bool contains(String id) => _ids.contains(id);
  Future<void> initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (error) {
      debugPrint('Likes available in memory only: $error');
    }
  }

  // Always detach the old listener before showing another account.
  void bind(FirebaseFirestore db, String? uid, String profile) {
    if (_profile == profile && _uid == uid) return;
    final session = ++_session;
    _subscription?.cancel();
    _profile = profile;
    _uid = uid;
    _cloud.clear();
    syncFailed = false;
    _items = null;
    if (uid != null) {
      final items = db.collection('favorites').doc(uid).collection('items');
      _items = items;
      final legacy = _localIds;
      _cloud.addAll(legacy);
      _subscription = items
          .orderBy('likedAt')
          .snapshots()
          .listen(
            (snapshot) {
              if (session != _session) return;
              _cloud
                ..clear()
                ..addAll(snapshot.docs.map((d) => d.id));
              notifyListeners();
            },
            onError: (Object error) {
              if (session != _session) return;
              _items = null;
              syncFailed = true;
              notifyListeners();
            },
          );
      // Only the pre-sync member preference is migrated. Cloud snapshots are
      // never copied back to it, so later unlikes cannot be resurrected.
      for (final id in legacy.toList()) {
        if (id.isNotEmpty && !id.contains('/')) {
          unawaited(_save(items, id, true, session, legacy, _key));
        }
      }
    }
    notifyListeners();
  }

  Future<void> setLiked(String id, bool liked) async {
    final ids = _ids;
    if (!(liked ? ids.add(id) : ids.remove(id))) return;
    final items = _items;
    final key = _key;
    final local = _localIds;
    final session = _session;
    notifyListeners();
    if (items != null) {
      await _save(items, id, liked, session, local, key);
    } else {
      await _persist(key, local);
    }
  }

  Future<void> _save(
    CollectionReference<Map<String, dynamic>> items,
    String id,
    bool liked,
    int session,
    Set<String> legacy,
    String key,
  ) async {
    try {
      final document = items.doc(id);
      if (liked) {
        await document.set({'likedAt': FieldValue.serverTimestamp()});
      } else {
        await document.delete();
      }
      if (legacy.remove(id)) await _persist(key, legacy);
    } catch (error) {
      if (session != _session) return;
      // Firestore reverts rejected writes in the query listener.
      syncFailed = true;
      notifyListeners();
      debugPrint('Favorite write failed: $error');
    }
  }

  Future<void> _persist(String key, Set<String> ids) async {
    try {
      await _prefs?.setStringList(key, ids.toList());
    } catch (error) {
      debugPrint('Could not save likes: $error');
    }
  }

  @override
  void dispose() {
    _session++;
    _subscription?.cancel();
    super.dispose();
  }
}
