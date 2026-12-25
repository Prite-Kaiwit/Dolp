part of 'app_state.dart';

/// Result of signing in with a phone number whose OTP has been verified.
enum PhoneSignInResult { signedIn, needsRegistration, suspended }

/// Phone OTP sign-in, registration, guest sessions, and suspension checks.
extension AppStateAuth on AppState {
  bool isPhoneRegistered(String phone) =>
      users.any((user) => user.phone == phone);

  /// Signs in the account that owns [phone], after its OTP was verified by
  /// [phoneAuth]. [authUid] is the Firebase user ID for that phone.
  PhoneSignInResult signInVerifiedPhone(String phone, {String authUid = ''}) {
    var userIndex = users.indexWhere((user) => user.phone == phone);
    // A profile already bound to this phone's Firebase ID is this phone's
    // account even if its private phone record is missing.
    if (userIndex == -1 && authUid.isNotEmpty) {
      userIndex = users.indexWhere(
        (user) => user.authUid == authUid && user.phone.isEmpty,
      );
    }
    if (userIndex == -1) {
      lastLoginError = 'ยังไม่มีบัญชีสำหรับเบอร์นี้ กรุณาสมัครสมาชิก';
      return PhoneSignInResult.needsRegistration;
    }
    if (users[userIndex].isSuspended) {
      lastLoginError = 'บัญชีนี้ถูกระงับ ติดต่อผู้ดูแล';
      return PhoneSignInResult.suspended;
    }
    var user = users[userIndex];
    if (!user.phoneVerified ||
        user.phone != phone ||
        (authUid.isNotEmpty && user.authUid != authUid)) {
      user = user.copyWith(
        phone: phone,
        phoneVerified: true,
        authUid: authUid.isEmpty ? null : authUid,
      );
      users[userIndex] = user;
    }
    currentUser = user;
    lastLoginError = null;
    notifyListeners();
    _reloadForSignedInUser();
    return PhoneSignInResult.signedIn;
  }

  /// Private records (chats, orders, notifications) are only readable by the
  /// phone that owns them, so fetch them again once the session changes.
  void _reloadForSignedInUser() {
    if (_initialized && _store is FirestorePersistenceStore) {
      unawaited(reloadFromStore());
    }
  }

  /// Creates an account for [phone] after its OTP was verified.
  /// Returns false when the phone already has an account.
  bool registerVerifiedPhone({
    required String name,
    required String phone,
    String authUid = '',
    AccountType accountType = AccountType.person,
    ShopProfile? shop,
  }) {
    if (isPhoneRegistered(phone)) return false;
    final isShopAccount = accountType == AccountType.shop;
    if (isShopAccount && (shop == null || validateShopProfile(shop) != null)) {
      return false;
    }

    final user = UserModel(
      id: 'user_${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      phone: phone,
      phoneVerified: true,
      role: UserRole.member,
      authUid: authUid,
      accountType: accountType,
      shop: isShopAccount ? shop : null,
      homeLat: isShopAccount ? shop!.location.lat : null,
      homeLng: isShopAccount ? shop!.location.lng : null,
      homeLabel: isShopAccount ? shop!.locationLabel : '',
      rating: 0,
      reviewCount: 0,
      successfulDeals: 0,
    );
    users.add(user);
    currentUser = user;
    lastLoginError = null;
    notifyListeners();
    _reloadForSignedInUser();
    return true;
  }

  /// Turns the signed-in person account into a shop. Listings, orders and
  /// chats stay as they are. Returns a Thai error message, or null on success.
  String? convertCurrentUserToShop(ShopProfile shop) {
    if (!isLoggedIn) return 'กรุณาเข้าสู่ระบบก่อน';
    final suspended = _expireSuspendedSession();
    if (suspended != null) return suspended;
    if (currentUser.isShop) {
      return 'บัญชีนี้เป็นร้านค้าอยู่แล้ว';
    }
    return _applyShopProfile(shop, accountType: AccountType.shop);
  }

  /// Edits the signed-in shop's profile. Returns a Thai error or null.
  String? updateShopProfile(ShopProfile shop) {
    if (!isLoggedIn) return 'กรุณาเข้าสู่ระบบก่อน';
    final suspended = _expireSuspendedSession();
    if (suspended != null) return suspended;
    if (!currentUser.isShop) return 'บัญชีนี้ไม่ใช่ร้านค้า';
    // Closing the shop is its own switch, not part of the profile form.
    final closure = currentUser.shop!.closure;
    return _applyShopProfile(
      shop.copyWith(closure: closure, clearClosure: closure == null),
    );
  }

  /// Closes the signed-in shop for a while, or reopens it when [closure] is
  /// null. Returns a Thai error or null.
  String? setShopClosure(ShopClosure? closure, {DateTime? now}) {
    if (!isLoggedIn) return 'กรุณาเข้าสู่ระบบก่อน';
    final suspended = _expireSuspendedSession();
    if (suspended != null) return suspended;
    if (!currentUser.isShop) return 'บัญชีนี้ไม่ใช่ร้านค้า';
    if (closure != null &&
        !closure.isActiveAt(toThaiTime(now ?? DateTime.now()))) {
      return 'เลือกวันเปิดร้านตั้งแต่พรุ่งนี้เป็นต้นไป';
    }
    return _applyShopProfile(
      currentUser.shop!.copyWith(
        closure: closure,
        clearClosure: closure == null,
      ),
    );
  }

  /// Replaces the shop's saved answers. Returns a Thai error or null.
  String? saveQuickReplies(List<String> replies) {
    if (!isLoggedIn) return 'กรุณาเข้าสู่ระบบก่อน';
    final suspended = _expireSuspendedSession();
    if (suspended != null) return suspended;
    if (!currentUser.isShop) return 'บัญชีนี้ไม่ใช่ร้านค้า';
    final trimmed = [for (final reply in replies) reply.trim()];
    if (trimmed.any((reply) => reply.isEmpty)) return 'พิมพ์ข้อความก่อนบันทึก';
    if (trimmed.any((reply) => reply.length > kMaxQuickReplyLength)) {
      return 'ข้อความยาวเกิน $kMaxQuickReplyLength ตัวอักษร';
    }
    if (trimmed.toSet().length != trimmed.length) return 'มีข้อความนี้อยู่แล้ว';
    if (trimmed.length > kMaxQuickReplies) {
      return 'ตั้งได้ไม่เกิน $kMaxQuickReplies ข้อความ';
    }
    currentUser = currentUser.copyWith(
      quickReplies: List.unmodifiable(trimmed),
    );
    final index = users.indexWhere((user) => user.id == currentUser.id);
    if (index != -1) users[index] = currentUser;
    notifyListeners();
    return null;
  }

  String? _applyShopProfile(ShopProfile shop, {AccountType? accountType}) {
    final error = validateShopProfile(shop);
    if (error != null) return error;
    currentUser = currentUser.copyWith(
      accountType: accountType,
      shop: shop,
      homeLat: shop.location.lat,
      homeLng: shop.location.lng,
      homeLabel: shop.locationLabel,
    );
    final userIndex = users.indexWhere((user) => user.id == currentUser.id);
    if (userIndex != -1) users[userIndex] = currentUser;
    notifyListeners();
    return null;
  }

  static const int maxProfileNameLength = 50;

  /// Largest avatar kept in the profile record (a data URI inside the users
  /// document, which Firestore caps at 1 MB).
  static const int maxAvatarDataUriLength = 300 * 1024;

  /// Edits the signed-in member's display name and, optionally, the avatar.
  /// Returns a Thai error message, or null on success.
  String? updateCurrentUserProfile({required String name, String? avatarUrl}) {
    if (!isLoggedIn) return 'กรุณาเข้าสู่ระบบก่อน';
    final suspended = _expireSuspendedSession();
    if (suspended != null) return suspended;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'กรุณากรอกชื่อ';
    if (trimmed.length > maxProfileNameLength) {
      return 'ชื่อยาวเกิน $maxProfileNameLength ตัวอักษร';
    }
    if (avatarUrl != null && avatarUrl.length > maxAvatarDataUriLength) {
      return 'รูปโปรไฟล์ใหญ่เกินไป กรุณาเลือกรูปอื่น';
    }
    currentUser = currentUser.copyWith(name: trimmed, avatarUrl: avatarUrl);
    final userIndex = users.indexWhere((user) => user.id == currentUser.id);
    if (userIndex != -1) users[userIndex] = currentUser;
    // Listings keep a copy of the seller's name for cards and search.
    products = [
      for (final product in products)
        product.sellerId == currentUser.id
            ? product.copyWith(sellerName: trimmed)
            : product,
    ];
    notifyListeners();
    return null;
  }

  void updateCurrentUserArea({
    required double latitude,
    required double longitude,
    required String label,
  }) {
    if (_expireSuspendedSession() != null) return;
    currentUser = currentUser.copyWith(
      homeLat: latitude,
      homeLng: longitude,
      homeLabel: label,
    );
    final userIndex = users.indexWhere((user) => user.id == currentUser.id);
    if (userIndex != -1) users[userIndex] = currentUser;
    final subscription = _areaAlertSubscriptions[currentUser.id];
    if (subscription != null) {
      _areaAlertSubscriptions[currentUser.id] = subscription.copyWith(
        center: GeoLocation(latitude, longitude),
      );
    }
    notifyListeners();
  }

  void loginAsGuest() {
    final wasLoggedIn = isLoggedIn;
    currentUser = _guestUser();
    lastLoginError = null;
    notifyListeners();
    if (_initialized) unawaited(flush());
    if (wasLoggedIn) {
      unawaited(
        phoneAuth
            .signOut()
            .then((_) => _reloadForSignedInUser())
            .catchError(
              (Object error) => debugPrint('Phone sign-out failed: $error'),
            ),
      );
    }
  }

  bool get isCurrentUserSuspended => currentUser.isSuspended;

  String? _expireSuspendedSession() {
    if (!isLoggedIn || !currentUser.isSuspended) return null;
    final reason = currentUser.suspensionReason ?? 'ติดต่อผู้ดูแลระบบ';
    loginAsGuest();
    return 'บัญชีนี้ถูกระงับ: $reason';
  }
}
