import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/user.dart';
import 'package:moor_market/screens/profile/edit_profile_screen.dart';
import 'package:moor_market/screens/profile/profile_screen.dart';
import 'package:moor_market/screens/profile/settings_screen.dart';
import 'package:moor_market/state/app_state.dart';
import 'package:moor_market/utils/avatar_image.dart';

void main() {
  final appState = AppState();
  late List<UserModel> savedUsers;

  setUp(() {
    savedUsers = List.of(appState.users);
    expect(
      appState.signInVerifiedPhone('0800000002'),
      PhoneSignInResult.signedIn,
    );
  });

  tearDown(() {
    appState.users
      ..clear()
      ..addAll(savedUsers);
    appState.loginAsGuest();
  });

  group('updateCurrentUserProfile', () {
    test('renames the account and the seller name on its listings', () {
      expect(appState.updateCurrentUserProfile(name: '  ชื่อใหม่  '), isNull);
      expect(appState.currentUser.name, 'ชื่อใหม่');
      expect(appState.userById('user_02')!.name, 'ชื่อใหม่');
      final mine = appState.products.where((p) => p.sellerId == 'user_02');
      expect(mine, isNotEmpty);
      expect(mine.every((p) => p.sellerName == 'ชื่อใหม่'), isTrue);
    });

    test('rejects empty, too long and guest edits', () {
      expect(appState.updateCurrentUserProfile(name: '  '), 'กรุณากรอกชื่อ');
      expect(
        appState.updateCurrentUserProfile(name: 'ก' * 51),
        'ชื่อยาวเกิน 50 ตัวอักษร',
      );
      appState.loginAsGuest();
      expect(appState.updateCurrentUserProfile(name: 'x'), isNotNull);
    });

    test('stores a picked photo as a data URI the avatar widget can show', () {
      final uri = avatarDataUri(Uint8List.fromList([1, 2, 3]));
      expect(
        appState.updateCurrentUserProfile(name: 'มีรูป', avatarUrl: uri),
        isNull,
      );
      expect(avatarBytes(appState.currentUser.avatarUrl), [1, 2, 3]);
      expect(avatarImage(appState.currentUser.avatarUrl), isA<MemoryImage>());
      expect(avatarImage('https://example.com/a.png'), isA<NetworkImage>());
    });
  });

  testWidgets('the profile gear opens settings', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.tap(find.byKey(const ValueKey('profile-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('แก้ไขโปรไฟล์'), findsOneWidget);
    expect(find.text('พื้นที่ของฉัน'), findsOneWidget);
  });

  testWidgets('edit profile saves a new name and photo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => EditProfileScreen(
                      pickAvatar: (_) async => Uint8List.fromList([9, 9]),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('edit-profile-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('เลือกจากคลังรูป'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('edit-profile-name')),
      'พีรภัทร ใหม่',
    );
    await tester.tap(find.byKey(const ValueKey('edit-profile-save')));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileScreen), findsNothing);
    expect(appState.currentUser.name, 'พีรภัทร ใหม่');
    expect(avatarBytes(appState.currentUser.avatarUrl), [9, 9]);
  });
}
