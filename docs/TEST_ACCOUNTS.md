# dolp prototype test accounts

Sign-in uses Firebase phone authentication. The numbers below are registered
as **test phone numbers** in the Firebase console, so no SMS is sent and the
code is always `123456`. Sending SMS to real numbers needs the Firebase Blaze
plan.

## Sign-in accounts

| Role | Phone | Firebase test number | Notes |
|---|---|---|---|
| Member / sample buyer | `0800000001` | `+66 80 000 0001` | `user_01`; seeded with home area and enabled 5 km area alerts. |
| Member / sample seller | `0800000002` | `+66 80 000 0002` | `user_02`; seeded with home area. |
| Admin | `0800000009` | `+66 80 000 0009` | `admin_01`; admin-only screens and AppState actions. |
| Shop | `0800000011` | `+66 80 000 0011` | `shop_01` (ร้านมือถือเจริญ); sample shop, open daily 09:00-20:00. Register as a Firebase test number to sign in by OTP (no debug sample button). Seed shops exist only on a fresh install or after "รีเซ็ตข้อมูลตัวอย่าง" (`resetSampleData`). |
| Shop | `0800000012` | `+66 80 000 0012` | `shop_02` (เครื่องเขียนสมใจ); sample shop, Mon-Sat 08:30-18:00. Register as a Firebase test number to sign in by OTP (no debug sample button). Seed shops exist only on a fresh install or after "รีเซ็ตข้อมูลตัวอย่าง" (`resetSampleData`). |

Debug builds also show sample-account buttons on the login screen that skip
the OTP step, but only for `0800000001` and `0800000009`. The other seeded profiles (`user_03`–`user_07`) provide sample
listings, conversations, reviews, and orders, but have no test number.

## Guest

Choose **guest mode** in the app. A guest can browse prototype listings but
cannot send chat messages, propose meetups, share an address, create an order,
or submit a report.

## Firebase setup the test numbers need

- Authentication > Sign-in method: **Phone** enabled, with +66 80 000 0001,
  +66 80 000 0002 and +66 80 000 0009 under "Phone numbers for testing",
  code 123456. These must match `firebaseTestPhones` in
  `lib/auth/phone_auth_service.dart`, which skips the device check for them.
  Debug builds skip it for every number, so there any number added under
  "Phone numbers for testing" works, and no other number does. Do not write
  real people's numbers in the code: this repository is public.
- Authentication > Settings > SMS region policy: **Allow** with Thailand
  (needs the Identity Platform upgrade). Without it every request, test
  numbers included, fails with `operation-not-allowed`.

## Firebase setup Google sign-in needs

- Authentication > Sign-in method: **Google** enabled.
- Project settings > Your apps > Android app `com.example.moor_market`:
  the SHA-1 of the key the APK is signed with. Debug and release builds
  are both signed with the debug key,
  `B8:0C:CC:9E:F8:DA:01:8F:4E:58:8A:4B:B4:39:97:8E:64:12:0B:18`.
- `android/app/google-services.json` downloaded again after both steps,
  so its `oauth_client` list is not empty. The app reads the web client ID
  from it; without it the Google button fails with a sign-in error.

A Google account is only a second way into a phone account. On first use
the app asks for the phone and its OTP, then links Google to that phone's
Firebase user, so Firestore rules see the same user ID and phone either way.

## Test cautions

- Test numbers are intentionally predictable; remove them before real use.
- Firestore rules are per user. The admin test number works as admin only
  because `admins/+66800000009` exists in Firestore; delete that document
  (and add the real admin's number) before real use.
- Seed chats, orders and other private records list only accounts that have
  signed in with OTP as readers. After a test account signs in for the first
  time, sign in once as admin so the admin device rewrites those reader lists.
- Admin role checks are not a substitute for authenticated server-side access
  control.
- Seed fixtures can be changed by tests during a run. Reinitializing AppState
  restores persisted state rather than reseeding it.

## Resetting local data for QA

- In debug builds without Firebase, open the profile screen and use **Reset
  sample data**. This clears local persistence and returns the app to its
  seeded Guest state. The button is hidden while the app uses Firestore, where
  a reset would delete or overwrite shared records.
- Alternatively, clear the app's storage/data from the device or emulator's
  system app settings, then relaunch to create a fresh seeded state.
- Web image bytes are memory-only and do not survive a reload; structured
  local data persists in browser storage.
