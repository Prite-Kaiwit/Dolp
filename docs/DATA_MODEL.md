# dolp data model

The models are typed Dart objects. `AppState` is the in-memory repository
facade; it serializes its state to one JSON envelope and hands it to an
injectable persistence store. On Android and web that store is
`FirestorePersistenceStore`, which splits the envelope into Cloud Firestore
documents (project `dolp-app-1696-9fd78`) so every device shares the same
data. Builds without Firebase config (Windows, macOS, Linux, iOS) keep the
envelope in local storage instead (see *Local persistence format*).

## Identity and trust

- **`UserModel`**: `id`, `name`, `phone`, `phoneVerified`, optional private
  home coordinates and `homeLabel` (the phone and home are stored in
  `phoneAccounts`, not on the public profile), `authUid` (the Firebase Auth
  user ID of the phone that owns the account), avatar, computed `rating`/`reviewCount`,
  `successfulDeals`, `role` (`guest`, `member`, `admin`), `createdAt`,
  `quickReplies` (a shop's own chat answers, private, in `phoneAccounts`),
  `isSuspended`, and optional `suspensionReason`. `accountType`
  (`person` default, or `shop`) and an optional `ShopProfile? shop`. The
  computed `isShop` is true only for a shop account with a complete profile, so
  stored `shop` data without a profile is treated as a person; `displayName` is
  the shop name for shops and `name` otherwise. Old JSON without these fields
  loads as a person.
- **`ShopProfile`**: `shopName`, `description`, `categories`, `location`
  (`GeoLocation`) and `locationLabel`, `openingHours`, and an optional `closure`
  (`ShopClosure`: closed by the owner, with an optional `reopensOn` day; written
  only while set). It lives on the user
  document; there is no separate shop collection. Rollout: devices on a build
  from before shop accounts rewrite user documents without `accountType`/`shop`
  when they sync to Firestore, erasing shop data; update every tester device to
  this build before creating shops.
- **`OpeningHours`** / **`DayHours`**: per-weekday (`DateTime.weekday`, 1–7)
  open/close minutes since midnight; a close at or before the open time means
  the shop closes after midnight. Open-now is computed in Thailand time and
  reflects the hours the shop stated.
- **`ReportModel`**: reporter/reported user IDs, optional order/product IDs,
  typed reason and detail, status (`open`, `dismissed`, `actioned`), creation
  time, optional admin ID/note, and resolution time.
- **`ReviewModel`**: ID `review_<orderId>_<reviewerId>` (one per party per
  order), order, reviewer and reviewee IDs, 1–5 rating, tags,
  comment, and creation time. User ratings and review counts are recalculated
  from these records.

## Listings and locations

- **`ProductModel`**: descriptive listing fields, price/trade type/category/
  condition, `publicLocation`, area label, pickup preference, image data,
  seller ID/name, listing status (`active`, `reserved`, `sold`, `hidden`),
  optional `reservedOrderId` (the order that reserved it), creation time, and
  display counters. It has no exact coordinates/address
  field.
- **`GeoLocation`**: validated latitude/longitude value object.
- **`NearbyProduct`**: product plus calculated distance.
- **`NearbyShop`**: shop user plus distance, open-now status, and its active
  listings matching the search.
- **`SuggestedSpot`** (`PickupPointModel` typedef): public suggested place
  identity, label/description, coordinates, type, active flag, and hours.
- **`ProductImageData`**: either a URL or `Uint8List` memory data.
- Exact listing coordinates/address and observation notes are held separately
  in AppState's private `_exactLocationsByProductId` map. Public listing
  coordinates are obfuscated by roughly 100–300 m (within the 500 m preview
  radius); meetup agreement records do not store a seller's home coordinates.

## Conversations and meetups

- **`ChatConversation`**: one buyer/seller/product thread (an empty
  `productId` marks a shop inquiry chat, `isShopInquiry`, which has no meetup
  or order actions), product snapshot,
  peer display data, last message/time, per-user unread counters, and messages.
  `clearedByUser` counts the messages each member deleted for themselves;
  they stay stored for the other member, and `visibleMessagesOf` skips them.
  `unsentIndex` is the place of the message last taken back; that message
  stays in the list as type `unsent`, without its text or picture.
- **`ChatMessage`**: sender, text, timestamp, type (`text`, `image`,
  `meetupProposal`, `addressShare`, `system`, `unsent`), optional image bytes, meetup ID,
  and optional recipient ID for address sharing.
- **`MeetupAgreement`**: conversation/product and proposer/responder IDs,
  pickup type, place label, optional public agreed-spot location, scheduled
  time, note, status (`proposed`, `accepted`, `declined`, `superseded`), and
  response timestamps. `sellerHome` agreements have no `spotLocation`.

## Orders and notifications

- **`OrderModel`**: buyer/seller IDs, item snapshots and their
  `productIds`, total, handover payment
  method, pickup type, optional agreed place/time/meetup ID, handover and
  completion timestamps, status, cancellation metadata, prior status during a
  dispute, and ordered `OrderEvent` history.
- **`OrderItemSnapshot`**: product ID, title, price, cover image, and listing
  type captured at order creation.
- **`AppNotification`**: recipient (`userId`), optional `senderId` (the
  member who caused it), typed category, title/body, optional reference
  (`refType`, `refId`), creation time, and read time.
- **`AreaAlertSubscription`**: user ID, enabled state, radius (1–20 km),
  categories, and center location rounded to two decimal places (about 1 km).
- **Deal record** (map entry, no model class): keyed by order ID, holding
  `buyerId`, `sellerId` and `completedAt`. Written once when an order is
  completed; profile deal counts are counted from these records.

## AppState collections and private state

`AppState` owns users, products, cart items, orders, deals, reviews, reports,
conversations, meetup agreements, suggested spots, notifications, private
listing locations, prior listing status while reserved,
block pairs, suspension reasons, safety acknowledgments, area-alert
subscriptions, and sequence counters. Mutations and their
authorization/validation checks are centralized in AppState methods, which
are grouped by feature into `part` files under `lib/state/` (auth,
notifications, listings, orders, chat, trust & safety, and seed data). A
logged-in user ID is restored on restart; Guest sessions are not persisted.
OTP state is temporary and is never stored.

## Cloud Firestore collections

`FirestorePersistenceStore` writes one document per record. Only documents
that changed on this device are written; listeners on every collection reload
the app when another device changes something. Rules are in `firestore.rules`
and tested in `firestore-rules-test/`.

Every install signs in to Firebase: anonymously as a guest, or with a verified
phone (OTP) as a member. Google sign-in is linked to the same Firebase user as
the phone, so it adds no separate account record.

| Collection | One document per | Who can read | Who can write |
|---|---|---|---|
| `users` | profile (`UserModel` without phone/home, rating, review or deal counts) | anyone signed in | the owning phone (not `role`, `isSuspended`, `suspensionReason`); admins |
| `phoneAccounts` | phone, ID `+66…`: `userId`, `phoneE164`, `phone`, `homeLat`, `homeLng`, `homeLabel`, `quickReplies` when there are any | that phone; admins | that phone, for its own account; admins |
| `products` | listing (`ProductModel` without seller rating) | anyone signed in | the seller; a buyer only to move status through their own order; admins |
| `privateProductLocations` | listing: exact address and coordinates | `_readers` (seller, and both sides of an accepted meetup) | `_readers`; admins |
| `reservedListingPreviousStatus` | reserved listing: status to restore | anyone signed in | the seller; the buyer whose order reserved it may only create `active` and delete it; admins |
| `orders` | `OrderModel` | `_readers` (buyer, seller) | buyer creates as `pending`; seller records handover; buyer completes; either cancels a pending or disputes a pending/completed order; buyer, seller, items and total never change; admins settle disputes and delete |
| `deals` | completed order, ID = order ID | anyone signed in | buyer or seller, once, after completion; delete by admins |
| `reviews` | `ReviewModel`, ID `review_<orderId>_<reviewerId>` | anyone signed in | buyer or seller of a completed order, about the other party, once, rating 1–5, comment ≤ 500; admins edit/delete |
| `conversations` | `ChatConversation` with its messages | `_readers` (buyer, seller) | a party starts it; parties only add messages at the end (plus the one-time safety tip first), never edit or remove them, except that a sender takes back one own text or picture (`unsentIndex`) within the hour while neither has blocked the other; each may raise only their own `clearedByUser` count; parties and listing fixed; admins delete |
| `meetupAgreements` | `MeetupAgreement` | `_readers` (proposer, responder) | a chat party proposes (about that chat's listing, with its seller); only the responder accepts or declines; either replaces a pending proposal; admins delete |
| `notifications` | `AppNotification` | `_readers` (recipient) | sender about a shared chat, order or own new listing; admins |
| `areaAlertSubscriptions` | user's alert area | members (needed to send area alerts) | `_readers` (owner); admins |
| `reports` | `ReportModel` | `_readers` (reporter); admins | reporter creates, in their own name and open; admins resolve |
| `blockedUserPairs` | `blocker|blocked` pair | `_readers` (both users) | the blocker; admins |
| `safetyTipsAcknowledgedBy` | user who dismissed the safety tips | `_readers` | `_readers`; admins |
| `suspendedUserReasons` | suspended user: reason | `_readers` (that user); admins | admins |
| `pickupPoints` | suggested public meetup spot | anyone signed in | admins |
| `images` | image bytes (`data` as a Blob, `size`), ID = media key (SHA-256 of the bytes) | anyone signed in, one by key; listing the collection is refused | members create; admins edit/delete |
| `admins` | admin phone, ID `+66…` | that phone | Firebase console only |
| `summaryReaders` | Auth user ID allowed read-only access for the daily summary job | that user | Firebase console only |

Notes:

- `_readers` is a list of Firebase Auth user IDs, worked out on each save from
  the app user IDs a record names (via `users.authUid`). For orders,
  meetups and chats the rules check it is exactly the two parties' Auth IDs. An
  accepted meetup adds its parties to the listing's `privateProductLocations`
  readers only when one of them is the listing's seller. Readers may create,
  edit and delete the record and must stay readers after an edit. Users who
  never verified a phone have no Auth ID and so never appear in `_readers`.
- Map entries are stored as `{key, value}`; set entries as `{value}`. Document
  IDs escape `%` and `/`.
- `rating`, `reviewCount` and `successfulDeals` on users, and
  `sellerRating`/`sellerReviewCount` on products, are recomputed on every
  device from `reviews` and `deals`, so they are never stored.
- When a member may not read a whole private collection, only documents whose
  `_readers` contain their Auth ID are loaded (`phoneAccounts`: only their own
  phone).
- A reload replaces the whole state. If anything changed on this device while
  it was reading, what was read is dropped, the change is saved, and the data
  is read again; saves are compared with newly read data only once the app
  holds it.
- If the shared data cannot be read, the app shows sample data and saves
  nothing. If the database is empty, the seed data is uploaded on first save.
- A write the rules refuse is retried once after the rest of the batch (a
  listing or deal is only allowed once its order lands), then skipped.
- The signed-in user ID, cart and ID sequences (`notificationSequence`,
  `orderSequence`, `chatSequence`) stay on the device only.
- Profiles saved by older builds may still hold `phone` and home fields. The
  owner's phone (or an admin) moves them to `phoneAccounts` on the next save;
  unclaimed sample accounts keep them so they can still be claimed by phone.
- There is no push delivery (FCM/APNs): notifications appear when the app is
  open and has loaded them.

## Local persistence format

Used by builds without Firebase config, and on every build for the device-only
keys above.

- The SharedPreferences key is `dolp.persistence.v1`; its JSON envelope has
  `schemaVersion: 1`. Missing schema versions are treated as version 0 and
  migrated through the version-1 migration hook. Unsupported future versions
  are backed up and cause the app to start from seed data.
- The envelope holds the same keys as the Firestore collections above (users
  with their phone and home, products, `privateProductLocations`, orders,
  deals, reviews, conversations, meetups, suggested spots, reports, blocks,
  suspension reasons, safety-tip acknowledgments, notifications, alert
  subscriptions) plus the signed-in user ID, cart product IDs and sequence
  counters.
- Product and chat image bytes are stored separately from the JSON. On
  Android/iOS, image files live under the application-support `dolp_media`
  directory and JSON stores their generated file keys; with Firebase they are
  also uploaded to `images` and fetched from there when missing locally.
  Without Firebase on web, image bytes are memory-only and lost on reload.
- A failed JSON restore backs up the original payload under a
  `dolp.persistence.corrupted.<timestamp>` preference key, then seeds the
  prototype. Writes are debounced and flushed when the app enters the
  background.
- Private exact listing addresses/coordinates are never serialized inside a
  `ProductModel`; they are stored only in the separate private-location map.
- There are no passwords. Accounts are found by phone number after Firebase
  verifies an SMS OTP, and `UserModel.authUid` records the Firebase user ID.
  Local app data is not encrypted as a whole.

## Important relationships

- One conversation is keyed by buyer + seller + product; new opens reuse it.
- One order is created per seller and contains item snapshots for that seller.
- Creating an order reserves its products (`reservedOrderId`). Completion
  marks them sold and writes one `deals` record; cancellation restores them,
  including admin cancellation after a dispute.
- A user's phone account (`phoneAccounts`) points to their profile by
  `userId`; the profile points to the Firebase user by `authUid`.
- An accepted meetup may be copied onto an order at creation time, and one
  accepted later replaces the pending order's agreed time and place.
- Reviews belong to an order and may be submitted once per participant after
  completion; profile ratings are derived from reviews.
- Reports can reference a product or an order. An order dispute records the
  previous order status so an admin can restore it when closing the issue.
- Notifications reference the relevant product, chat, order, or report. Chat
  notifications aggregate while unread; opening the conversation marks its
  pending message notification read.
