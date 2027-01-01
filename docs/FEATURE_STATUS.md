# dolp feature status

Status snapshot for the current dolp app: shared data on Cloud Firestore
with per-user security rules, sign-in by phone OTP or Google. The repository
has no source SRS document, so FR-01–FR-12 below are a provisional crosswalk
based on the phase requirements and current code, not a reconstruction of
missing SRS wording. The implementation includes the community location
model, handover orders, review/trust features, notifications, admin tools,
and shop accounts.

## Functional requirements

| ID | Requirement / phase change | Status |
|---|---|---|
| FR-01 | Phone-based sign-in, registration, and OTP | Implemented with Firebase phone authentication (Android and web). Tested with Firebase test numbers; real SMS needs the Blaze plan. Builds without Firebase accept the fixed code `123456`. Google sign-in (beyond §1.3) is linked to the phone account: the first Google sign-in asks for the phone's OTP, later ones sign in directly; it can also be linked from settings. Admins sign in by phone only. Verified on the emulator; not yet on a physical phone. |
| FR-02 | Replace campus zones with location, distance, radius, and nearby filters | Implemented. Public listing locations are obfuscated; GPS is not allowed to override a saved home-area reference silently. |
| FR-03 | Buyer–seller chat and meetup proposals | Implemented and shared through Firestore, including text, images, agreement responses, and private address sharing after an accepted agreement. A member can delete a chat for themselves, and take back a text or picture within an hour (needs the current `firestore.rules` deployed). |
| FR-04 | Create, edit, hide, reserve, and browse sale/trade/donation listings | Implemented and shared through Firestore. Uploaded image bytes are stored in the `images` collection (no Cloud Storage) and cached on the device. |
| FR-05 | Cart and one order per seller | Implemented. Items are reserved on order creation and restored or sold on terminal transitions. |
| FR-06 | Replace escrow with cash or transfer at handover | Implemented as order metadata only. The app does not collect, transfer, or verify payments. |
| FR-07 | Review the other party after a completed order | Implemented and shared through Firestore. Displayed ratings are calculated from review records, and deal counts from `deals` records written once per completed order. |
| FR-08 | Replace campus pickup points with flexible meetup agreements | Implemented: seller home, suggested public places, and mutually agreed places. Seller-home agreements do not retain coordinates. |
| FR-09 | Block users, report users/orders, manage disputes, and suspend accounts | Implemented for the prototype. Blocking/suspension do not automatically cancel an existing pending order. |
| FR-10 | In-app notifications and nearby listing subscriptions | Implemented: new messages, meetup proposals/responses, order status changes and new listings inside a followed area are stored in Firestore for the recipient and shown in the app with read state. Push delivery (FCM/APNs) is not implemented, so notifications appear only while the app is open. |
| FR-11 | Admin dashboard, user management, and report/dispute actions | Implemented. The dashboard shows users, open reports, open disputes, active listings, new listings today, and pending and completed orders. Admin screens are guarded in the app, and Firestore rules only accept admin actions (suspensions, resolving reports, editing others' records) from phones listed in the `admins` collection. |
| FR-12 | Shop accounts: register as or convert to a shop, public storefront, shop search, and inquiry chats | Implemented. Shops set name, description, categories, location and weekly hours; opening a shop takes three steps (info and optional photo, location, hours). The storefront is one page: open/closing soon/closed status with a day timeline (shop-stated hours, Thailand time), listings, reviews and description. Home shows a row of shops open now; search has item and shop tabs, the latter with open-now, category and radius filters. Owners get a "My shop" page (`my_shop_screen.dart`) with unread chats, orders waiting for handover, and one entry per part to edit. From there they can close the shop temporarily (optionally until a chosen day), see a sales summary (today, 7 or 30 days, best sellers), and save quick replies for chat. "Ask the shop" opens a product-less inquiry chat (no meetup/order actions). Seed shops `shop_01` and `shop_02`. Conversion is one-way and there is no shop verification. Rollout: devices on a build from before shop accounts rewrite user documents without `accountType`/`shop` when they sync to Firestore, erasing shop data; update every tester device to this build before creating shops. |

## Non-functional requirements

| Area | Status / limitation |
|---|---|
| Privacy | Public product coordinates are offset by about 100–300 m, within a 500 m preview radius. Exact listing location/address is stored in `privateProductLocations`, readable only by the seller and, after an accepted meetup, the meetup partner. No exact-address navigation feature is provided. |
| Security | Per-user Firestore rules (tested in the emulator, `firestore-rules-test/`). Public: profiles, listings, reviews, pickup points, images. Phone numbers and home locations are not on public profiles: they live in `phoneAccounts/{+66…}`, readable only by that phone and admins, so whether a phone has an account is checked after its OTP. Profiles saved by older builds still carry them until their owner (or an admin) opens this build; unclaimed sample accounts keep theirs so they can be claimed. Area-alert centres are stored to about 1 km and readable by members only. Private records carry a `_readers` list of Firebase Auth IDs. Admins are phones in the `admins` collection. If the shared data cannot be read, the app shows sample data and saves nothing. A buyer can change a listing's status only through their own order for it; a member can notify another only about a chat or order they share, or their own new listing in the recipient's alert area; deal counts come from one `deals` record per completed order, written by its buyer or seller. Orders follow the app's flow in the rules (buyer places as pending, only the seller hands over, only the buyer completes, admins settle disputes; parties, items and total are fixed) and must be readable by exactly the buyer and seller. A review needs a completed order between reviewer and reviewee, one per party, rating 1–5. Only a meetup's responder can accept it, and only a chat with the listing's seller can produce one, so a buyer cannot unlock an exact address alone. Chat messages can only be added, not edited or removed, and chats can only be deleted by admins. Images can be fetched by key but the collection cannot be listed, so chat photos are only reachable from chats the reader is in. Only the seller, or the buyer whose order reserved a listing (and then only `active`), sets the status a reserved listing returns to. A suspended account can still read its own records but cannot list, chat, order, review or report, and its phone cannot register a new account. Once either member has blocked the other, neither can start or write in a chat, propose or accept a meetup, or place an order with the other; only the member who blocked can undo it. Reports are filed in the reporter's own name and start open. Remaining limits: who sent a newly added chat message is not checked; upload size is not limited; a phone that never saves its phone record could hold several profiles; one person with two phones can still trade with themselves to raise deal counts and ratings. A web build rewrites chat image fields when saving, which these rules refuse; Android is unaffected. |
| Persistence | Shared data syncs through Cloud Firestore (project `dolp-app-1696-9fd78`), one document per record, via `FirestorePersistenceStore`. The signed-in user, cart and ID sequences stay on-device. Builds without Firebase config (Windows, macOS, Linux, iOS) fall back to local JSON. |
| Auditability | Order status changes record `OrderEvent`; report decisions record the admin and resolution time. Records are stored in Firestore but written by the apps themselves, so there is no separate server-side audit log. |
| Compatibility | 320 Flutter tests pass; `flutter analyze` reports one style hint. Firestore rules have their own emulator tests. Full physical-device validation remains outstanding. |
| Accessibility | Ocean-blue brand theme and contrast tests exist. Screen-reader and physical display validation remain outstanding. |
| Scalability/performance | Each device loads every collection it may read and listens for changes; there is no pagination or load testing. Suited to a pilot-sized community on the Firebase free plan. |
| Notifications | Nearby and transactional notifications are created by the app that caused them and stored in Firestore for the recipient. Delivery while the app is closed is not supported. |

### Storage limitations

Shared data lives in Cloud Firestore; the signed-in user, cart and ID
sequences stay on the device. Images are stored as Firestore documents (each
under Firestore's 1 MiB document limit) and cached on the device. Builds
without Firebase config (Windows, macOS, Linux, iOS) keep everything in local
device storage, which is not synchronized and not encrypted as a whole; their
web image uploads do not survive a reload. There are no passwords; OTP state
is temporary and is not persisted. See `docs/DATA_MODEL.md` for every
collection and who may read or write it.

## Verification

For this snapshot (2026-12-23):
- `flutter test` passes all 320 tests.
- `flutter analyze` reports one info-level hint (missing braces in
  `lib/screens/profile/blocked_users_screen.dart:19`), no warnings or errors.
- Firestore rules are tested against the emulator in `firestore-rules-test/`.
- Physical-phone testing of every §1.3 item, Google sign-in on a physical
  phone, real GPS, permission prompts, real SMS OTP, and push delivery are
  not yet verified.
