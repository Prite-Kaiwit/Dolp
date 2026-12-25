import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/auth/google_auth_service.dart';
import 'package:moor_market/models/geo_location.dart';
import 'package:moor_market/models/shop_profile.dart';
import 'package:moor_market/models/user.dart';
import 'package:moor_market/screens/auth/google_phone_screen.dart';
import 'package:moor_market/screens/auth/login_screen.dart';
import 'package:moor_market/screens/auth/phone_otp_screen.dart';
import 'package:moor_market/screens/auth/shop_setup_screen.dart';
import 'package:moor_market/utils/avatar_image.dart';
import 'package:moor_market/widgets/shop_front_card.dart';
import 'package:moor_market/screens/auth/sign_up_screen.dart';
import 'package:moor_market/screens/profile/profile_screen.dart';
import 'package:moor_market/state/app_state.dart';

void main() {
  testWidgets('sign-up remains disabled until required fields are valid', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));

    final signUpButton = find.widgetWithText(
      ElevatedButton,
      'ลงทะเบียนและรับรหัส OTP',
    );
    expect(tester.widget<ElevatedButton>(signUpButton).onPressed, isNull);

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2), reason: 'name and phone only');
    await tester.ensureVisible(fields.at(0));
    await tester.enterText(fields.at(0), 'ผู้ใช้ทดสอบ');
    await tester.ensureVisible(fields.at(1));
    await tester.enterText(fields.at(1), '0897654321');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();

    expect(tester.widget<ElevatedButton>(signUpButton).onPressed, isNotNull);
  });

  testWidgets('login asks for a phone number only', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('ขอรหัส OTP'), findsOneWidget);
    expect(find.text('รหัสผ่าน'), findsNothing);
  });

  testWidgets('login shows a bad phone number under the field', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.enterText(find.byType(TextField), '12345');
    await tester.tap(find.text('ขอรหัส OTP'));
    await tester.pump();

    expect(find.text('กรุณากรอกเบอร์โทร 10 หลักขึ้นต้นด้วย 0'), findsOneWidget);
    expect(find.byType(PhoneOtpScreen), findsNothing);
  });

  testWidgets('login offers Google as the only other sign-in', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.text('เข้าสู่ระบบด้วย Google'), findsOneWidget);
    for (final provider in ['Facebook', 'Apple', 'LINE']) {
      expect(find.bySemanticsLabel('เข้าสู่ระบบด้วย $provider'), findsNothing);
      expect(find.textContaining(provider), findsNothing);
    }
  });

  group('first Google sign-in', () {
    final appState = AppState();
    late UserModel original;
    late LocalGoogleAuthService google;
    setUp(() {
      original = appState.currentUser;
      google = LocalGoogleAuthService(
        account: const GoogleAccount(
          email: 'somchai@gmail.com',
          name: 'สมชาย Google',
        ),
      );
      AppState.configureGoogleAuth(google);
    });
    tearDown(() {
      appState.currentUser = original;
      AppState.configureGoogleAuth(LocalGoogleAuthService());
    });

    Future<void> enterOtp(WidgetTester tester) async {
      await tester.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        await tester.enterText(find.byType(TextField).at(i), '123456'[i]);
      }
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      await tester.pump();
    }

    Future<void> pickGoogleAndPhone(WidgetTester tester, String phone) async {
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
      await tester.tap(find.text('เข้าสู่ระบบด้วย Google'));
      await tester.pumpAndSettle();
      expect(find.byType(GooglePhoneScreen), findsOneWidget);
      expect(find.text('somchai@gmail.com'), findsOneWidget);
      await tester.enterText(find.byType(TextField), phone);
      await tester.tap(find.text('ขอรหัส OTP'));
      await enterOtp(tester);
    }

    testWidgets('links Google to the phone account that already exists', (
      tester,
    ) async {
      await pickGoogleAndPhone(tester, '0800000001');

      expect(appState.isLoggedIn, isTrue);
      expect(appState.currentUser.phone, '0800000001');
      expect(google.linkedEmail, 'somchai@gmail.com');
      expect(find.byType(SignUpScreen), findsNothing);
    });

    testWidgets('a new phone registers with the Google name, no second OTP', (
      tester,
    ) async {
      await pickGoogleAndPhone(tester, '0897650001');
      await tester.pumpAndSettle();

      expect(find.byType(SignUpScreen), findsOneWidget);
      expect(find.text('สมชาย Google'), findsOneWidget);
      expect(find.text('ยืนยันเบอร์แล้ว'), findsOneWidget);
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      final register = find.widgetWithText(ElevatedButton, 'ลงทะเบียน');
      await tester.ensureVisible(register);
      await tester.tap(register);
      await tester.pump();

      expect(appState.currentUser.phone, '0897650001');
      expect(appState.currentUser.name, 'สมชาย Google');
      expect(google.linkedEmail, 'somchai@gmail.com');
    });
  });

  testWidgets('OTP screen rejects an incorrect code', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PhoneOtpScreen(name: 'ผู้ใช้ทดสอบ', phone: '0897654321'),
      ),
    );
    await tester.pump();

    for (var i = 0; i < 6; i++) {
      await tester.enterText(find.byType(TextField).at(i), '0');
    }
    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();

    expect(
      find.text('รหัส OTP ไม่ถูกต้อง กรุณาตรวจสอบอีกครั้ง'),
      findsOneWidget,
    );
  });

  testWidgets(
    'sign-up shows account type choice and shop path goes to shop setup',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));

      expect(find.text('บุคคลทั่วไป'), findsOneWidget);
      expect(find.text('ร้านค้า'), findsOneWidget);
      expect(find.text('ลงทะเบียนและรับรหัส OTP'), findsOneWidget);

      await tester.tap(find.text('ร้านค้า'));
      await tester.pump();
      expect(find.text('ลงทะเบียนและรับรหัส OTP'), findsNothing);

      final next = find.widgetWithText(ElevatedButton, 'ถัดไป: ตั้งค่าร้าน');
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'เจ้าของร้าน');
      await tester.enterText(fields.at(1), '0897654322');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(find.byType(ShopSetupScreen), findsOneWidget);
    },
  );

  group('opening a shop', () {
    ShopProfile? submitted;
    String? photo;
    setUp(() => submitted = photo = null);

    Future<void> pumpSetup(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: ShopSetupScreen(
            mode: ShopSetupMode.register,
            initial: ShopProfile(
              shopName: '',
              location: GeoLocation(12.61, 102.10),
              locationLabel: 'ท่าช้าง',
            ),
            pickAvatar: (_) async => Uint8List.fromList([7, 7]),
            // Monday 10:00 in Thailand.
            clock: () => DateTime.utc(2026, 11, 23, 3),
            onSubmitted: (profile, avatar) {
              submitted = profile;
              photo = avatar;
            },
          ),
        ),
      );
    }

    Future<void> next(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('shop-setup-submit')));
      await tester.pumpAndSettle();
    }

    Future<void> fillInfo(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const ValueKey('shop-name')),
        'ร้านทดสอบ',
      );
      await tester.tap(find.widgetWithText(FilterChip, 'หนังสือ'));
      await tester.pump();
    }

    testWidgets('goes through three steps, each checked on the way', (
      tester,
    ) async {
      await pumpSetup(tester);
      expect(find.text('ขั้นที่ 1 จาก 3'), findsOneWidget);
      await next(tester);
      expect(find.text('กรุณากรอกชื่อร้าน'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('shop-name')),
        'ร้านทดสอบ',
      );
      await tester.pump();
      expect(find.text('กรุณากรอกชื่อร้าน'), findsNothing);
      await next(tester);
      expect(find.text('เลือกหมวดสินค้าอย่างน้อย 1 หมวด'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'หนังสือ'));
      await tester.pump();
      expect(find.text('เลือกแล้ว 1 จาก 5'), findsOneWidget);

      await next(tester);
      expect(find.text('ขั้นที่ 2 จาก 3'), findsOneWidget);
      await next(tester);
      expect(find.text('ขั้นที่ 3 จาก 3'), findsOneWidget);
      await next(tester);
      expect(find.text('กรุณาระบุเวลาเปิดอย่างน้อย 1 วัน'), findsOneWidget);
      expect(submitted, isNull);

      await tester.tap(find.byKey(const ValueKey('hours-day-1')));
      await tester.pump();
      final preview = tester.widget<ShopFrontCard>(find.byType(ShopFrontCard));
      expect(preview.name, 'ร้านทดสอบ');
      expect(preview.status.label, 'เปิดถึง 18:00');
      await next(tester);
      expect(submitted?.shopName, 'ร้านทดสอบ');
      expect(submitted?.categories, ['หนังสือ']);
      expect(submitted?.locationLabel, 'ท่าช้าง');
      expect(submitted?.openingHours.days.keys, [1]);
      expect(photo, isNull);
    });

    testWidgets('back returns to the step before and keeps the answers', (
      tester,
    ) async {
      await pumpSetup(tester);
      await fillInfo(tester);
      await next(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('ขั้นที่ 1 จาก 3'), findsOneWidget);
      expect(find.text('ร้านทดสอบ'), findsOneWidget);
      expect(find.text('เลือกแล้ว 1 จาก 5'), findsOneWidget);
    });

    testWidgets('a picked photo is handed over with the shop', (tester) async {
      await pumpSetup(tester);
      await tester.tap(find.text('เพิ่มรูปร้าน'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('เลือกจากคลังรูป'));
      await tester.pumpAndSettle();
      expect(find.text('เปลี่ยนรูปร้าน'), findsOneWidget);
      await fillInfo(tester);
      await next(tester);
      await next(tester);
      await tester.tap(find.text('เลือกทุกวัน'));
      await tester.pump();
      await next(tester);
      expect(submitted?.openingHours.days.keys, hasLength(7));
      expect(avatarBytes(photo!), [7, 7]);
    });
  });

  group('profile account tiles', () {
    final appState = AppState();
    late UserModel original;
    setUp(() => original = appState.currentUser);
    tearDown(() => appState.currentUser = original);

    testWidgets(
      'profile shows convert tile for person and shop tile for shop',
      (tester) async {
        appState.currentUser = UserModel(
          id: 'person_tile',
          name: 'คนทั่วไป',
          avatarUrl: '',
        );
        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        expect(find.text('เปลี่ยนเป็นร้านค้า'), findsOneWidget);
        expect(find.text('ร้านของฉัน'), findsNothing);

        appState.currentUser = UserModel(
          id: 'shop_tile',
          name: 'เจ้าของ',
          avatarUrl: '',
          accountType: AccountType.shop,
          shop: ShopProfile(
            shopName: 'ร้านตัวอย่าง',
            categories: const ['หนังสือ'],
            location: GeoLocation(12.61, 102.10),
            locationLabel: 'ท่าช้าง',
            openingHours: const OpeningHours(
              days: {1: DayHours(openMinute: 540, closeMinute: 1080)},
            ),
          ),
        );
        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        await tester.pump();
        expect(find.text('เปลี่ยนเป็นร้านค้า'), findsNothing);
        expect(find.text('ร้านของฉัน', skipOffstage: false), findsOneWidget);
        expect(find.text('ร้านตัวอย่าง'), findsOneWidget);
      },
    );
  });
}
