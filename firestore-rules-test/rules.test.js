// Tests for ../firestore.rules against the Firestore emulator.
// Run from the repo root:
//   firebase emulators:exec --only firestore --project demo-dolp "npm --prefix firestore-rules-test test"
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

let env;

const BUYER = { uid: 'uid-buyer', phone: '+66800000001', id: 'user_01' };
const SELLER = { uid: 'uid-seller', phone: '+66800000002', id: 'user_02' };
const ADMIN = { uid: 'uid-admin', phone: '+66800000009', id: 'admin_01' };
const STRANGER = { uid: 'uid-stranger', phone: '+66811111111', id: 'user_x' };
// A buyer whose profile is already claimed by their phone.
const SHOPPER = { uid: 'uid-shopper', phone: '+66822222222', id: 'user_03' };

const local = (phone) => phone.replace('+66', '0');
const member = (who) =>
  env.authenticatedContext(who.uid, { phone_number: who.phone }).firestore();
const guest = () => env.authenticatedContext('uid-anon').firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-dolp',
    firestore: { rules: readFileSync(process.env.DOLP_TEST_RULES || new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const who of [BUYER, SELLER, ADMIN]) {
      await setDoc(doc(db, 'users', who.id), {
        id: who.id,
        name: who.id,
        authUid: who === BUYER ? '' : who.uid, // buyer has not claimed yet
        // The buyer's profile is from an older build: its phone and home
        // are still on it. The others keep theirs in /phoneAccounts.
        ...(who === BUYER ? { phone: local(who.phone), homeLat: 12.6, homeLng: 102.1 } : {}),
        role: who === ADMIN ? 'admin' : 'member',
        isSuspended: false,
        successfulDeals: 3,
        rating: 4.9, // stale derived field from an older app version
      });
      if (who !== BUYER) {
        await setDoc(doc(db, 'phoneAccounts', who.phone), {
          userId: who.id, phoneE164: who.phone, phone: local(who.phone),
          homeLat: 12.61, homeLng: 102.1, homeLabel: 'Chanthaburi',
        });
      }
    }
    await setDoc(doc(db, 'users', SHOPPER.id), {
      id: SHOPPER.id, name: 'Shopper', authUid: SHOPPER.uid, role: 'member', isSuspended: false,
    });
    await setDoc(doc(db, 'admins', ADMIN.phone), { note: 'test' });
    await setDoc(doc(db, 'products', 'p1'), {
      id: 'p1', sellerId: SELLER.id, title: 'Lamp', status: 'active', sellerRating: 4.9,
    });
    await setDoc(doc(db, 'orders', 'o1'), {
      id: 'o1', buyerId: BUYER.id, sellerId: SELLER.id, status: 'pending',
      _readers: [BUYER.uid, SELLER.uid],
    });
    await setDoc(doc(db, 'notifications', 'n1'), {
      id: 'n1', userId: SELLER.id, _readers: [SELLER.uid],
    });
    await setDoc(doc(db, 'reports', 'r1'), {
      id: 'r1', reporterId: BUYER.id, reportedUserId: SELLER.id, status: 'open',
      _readers: [BUYER.uid],
    });
    await setDoc(doc(db, 'privateProductLocations', 'p1'), {
      key: 'p1', value: { exactLat: 1, exactLng: 2 }, _readers: [SELLER.uid],
    });
  });
});

describe('outside the app', () => {
  it('unauthenticated requests are refused', async () => {
    const db = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(db, 'products', 'p1')));
  });
});

describe('private favorites', () => {
  const path = 'favorites/' + BUYER.uid + '/items';
  const favorite = (db) => doc(db, path, 'p1');
  const data = () => ({ likedAt: serverTimestamp() });
  it('lets the owner like, list, repeat and unlike a product', async () => {
    const db = member(BUYER);
    await assertSucceeds(setDoc(favorite(db), data()));
    await assertSucceeds(setDoc(favorite(db), data()));
    await assertSucceeds(getDocs(collection(db, path)));
    await assertSucceeds(deleteDoc(favorite(db)));
  });
  it('keeps likes private even from other members and admins', async () => {
    await assertSucceeds(setDoc(favorite(member(BUYER)), data()));
    for (const db of [guest(), member(SELLER), member(ADMIN), env.unauthenticatedContext().firestore()]) {
      await assertFails(getDoc(favorite(db)));
      await assertFails(getDocs(collection(db, path)));
      await assertFails(setDoc(favorite(db), data()));
      await assertFails(deleteDoc(favorite(db)));
    }
    await assertFails(setDoc(doc(guest(), 'favorites/uid-anon/items/p1'), data()));
  });
  it('rejects invented products, extra fields and client timestamps', async () => {
    const db = member(BUYER);
    await assertFails(setDoc(doc(db, path, 'missing'), data()));
    await assertFails(setDoc(favorite(db), { ...data(), other: true }));
    await assertFails(setDoc(favorite(db), { likedAt: 123 }));
  });
});

describe('guests (anonymous)', () => {
  it('read public listings and profiles', async () => {
    await assertSucceeds(getDocs(collection(guest(), 'products')));
    await assertSucceeds(getDocs(collection(guest(), 'users')));
  });
  it('cannot read private collections or write anything', async () => {
    await assertFails(getDocs(collection(guest(), 'orders')));
    await assertSucceeds(
      getDocs(query(collection(guest(), 'orders'), where('_readers', 'array-contains', 'uid-anon'))),
    );
    await assertFails(setDoc(doc(guest(), 'products', 'p2'), { id: 'p2', sellerId: SELLER.id }));
    await assertFails(setDoc(doc(guest(), 'notifications', 'n2'), { userId: SELLER.id, _readers: [] }));
    await assertFails(setDoc(doc(guest(), 'deals', 'o1'), { key: 'o1', value: {} }));
  });
});

describe('users', () => {
  it('registration stays a member and keeps the phone off the profile', async () => {
    const db = member(STRANGER);
    const user = { id: STRANGER.id, authUid: STRANGER.uid, role: 'member', isSuspended: false };
    const account = {
      userId: STRANGER.id, phoneE164: STRANGER.phone, phone: local(STRANGER.phone),
      homeLat: null, homeLng: null, homeLabel: '',
    };
    await assertFails(setDoc(doc(db, 'users', STRANGER.id), { ...user, role: 'admin' }));
    await assertFails(setDoc(doc(db, 'users', STRANGER.id), { ...user, phone: local(STRANGER.phone) }));
    const batch = writeBatch(db);
    batch.set(doc(db, 'users', STRANGER.id), user);
    batch.set(doc(db, 'phoneAccounts', STRANGER.phone), account);
    await assertSucceeds(batch.commit());
  });

  it('a phone claims its older account, moving the phone off it', async () => {
    const db = member(BUYER);
    await assertFails(updateDoc(doc(db, 'users', BUYER.id), {
      authUid: BUYER.uid, role: 'admin', phone: deleteField(), homeLat: deleteField(), homeLng: deleteField(),
    }));
    await assertFails(updateDoc(doc(db, 'users', BUYER.id), { authUid: BUYER.uid, name: 'Kept phone' }));
    // Dropping the phone without writing it to the phone's account loses it.
    await assertFails(updateDoc(doc(db, 'users', BUYER.id), {
      authUid: BUYER.uid, phone: deleteField(), homeLat: deleteField(), homeLng: deleteField(),
    }));
    const batch = writeBatch(db);
    batch.update(doc(db, 'users', BUYER.id), {
      authUid: BUYER.uid, name: 'New', phone: deleteField(), homeLat: deleteField(), homeLng: deleteField(),
    });
    batch.set(doc(db, 'phoneAccounts', BUYER.phone), {
      userId: BUYER.id, phoneE164: BUYER.phone, phone: local(BUYER.phone),
      homeLat: 12.6, homeLng: 102.1, homeLabel: '',
    });
    await assertSucceeds(batch.commit());
    await assertFails(updateDoc(doc(member(STRANGER), 'users', SELLER.id), { authUid: STRANGER.uid }));
  });

  it('owners edit their profile; nobody else edits it, deal counts included', async () => {
    await assertSucceeds(updateDoc(doc(member(SELLER), 'users', SELLER.id), { name: 'Shop' }));
    await assertFails(updateDoc(doc(member(SELLER), 'users', SELLER.id), { isSuspended: false, suspensionReason: 'x' }));
    await assertFails(updateDoc(doc(member(STRANGER), 'users', SELLER.id), { name: 'Hacked' }));
    await assertFails(updateDoc(doc(member(STRANGER), 'users', SELLER.id), { successfulDeals: 99 }));
    await assertFails(updateDoc(doc(member(STRANGER), 'users', SELLER.id), { successfulDeals: 4 }));
  });

  it('dropping stale derived fields is not a change', async () => {
    const db = member(SELLER);
    const snap = await getDoc(doc(db, 'users', SELLER.id));
    const { rating, successfulDeals, ...rest } = snap.data();
    await assertSucceeds(setDoc(doc(db, 'users', SELLER.id), rest));
  });

  it('only admins suspend', async () => {
    await assertFails(updateDoc(doc(member(BUYER), 'users', SELLER.id), { isSuspended: true }));
    await assertSucceeds(updateDoc(doc(member(ADMIN), 'users', SELLER.id), { isSuspended: true }));
  });
});

describe('phone accounts', () => {
  it('only the phone itself and admins read a phone number and home', async () => {
    await assertSucceeds(getDoc(doc(member(SELLER), 'phoneAccounts', SELLER.phone)));
    await assertFails(getDoc(doc(member(STRANGER), 'phoneAccounts', SELLER.phone)));
    await assertFails(getDoc(doc(guest(), 'phoneAccounts', SELLER.phone)));
    await assertFails(getDocs(collection(member(STRANGER), 'phoneAccounts')));
    await assertSucceeds(getDocs(
      query(collection(member(SELLER), 'phoneAccounts'), where('phoneE164', '==', SELLER.phone)),
    ));
    await assertSucceeds(getDocs(collection(member(ADMIN), 'phoneAccounts')));
  });

  it('a phone cannot describe another phone or point at another account', async () => {
    const db = member(STRANGER);
    await assertFails(setDoc(doc(db, 'phoneAccounts', SELLER.phone), {
      userId: STRANGER.id, phoneE164: SELLER.phone, phone: local(SELLER.phone),
    }));
    await assertFails(setDoc(doc(db, 'phoneAccounts', STRANGER.phone), {
      userId: SELLER.id, phoneE164: STRANGER.phone, phone: local(STRANGER.phone),
    }));
    await assertFails(updateDoc(doc(member(SELLER), 'phoneAccounts', SELLER.phone), { userId: BUYER.id }));
    await assertSucceeds(updateDoc(doc(member(SELLER), 'phoneAccounts', SELLER.phone), { homeLabel: 'Tha Mai' }));
    await assertFails(deleteDoc(doc(member(SELLER), 'phoneAccounts', SELLER.phone)));
  });
});

describe('products', () => {
  it('only the seller lists and edits', async () => {
    const listing = { id: 'p2', sellerId: SELLER.id, title: 'Chair', status: 'active' };
    await assertFails(setDoc(doc(member(STRANGER), 'products', 'p2'), listing));
    await assertSucceeds(setDoc(doc(member(SELLER), 'products', 'p2'), listing));
    await assertFails(updateDoc(doc(member(STRANGER), 'products', 'p1'), { title: 'Mine' }));
    await assertSucceeds(updateDoc(doc(member(SELLER), 'products', 'p1'), { status: 'hidden' }));
    await assertFails(deleteDoc(doc(member(STRANGER), 'products', 'p1')));
    await assertSucceeds(deleteDoc(doc(member(SELLER), 'products', 'p1')));
  });

  it('a stranger cannot mark another member listing sold, reserved or hidden', async () => {
    for (const status of ['sold', 'reserved', 'hidden']) {
      await assertFails(updateDoc(doc(member(STRANGER), 'products', 'p1'), { status }));
    }
  });

  const order = (status, extra = {}) => ({
    id: 'o9', buyerId: SHOPPER.id, sellerId: SELLER.id, status, productIds: ['p1'],
    _readers: [SHOPPER.uid, SELLER.uid], ...extra,
  });

  it('a buyer reserves and completes a listing only through their order', async () => {
    const db = member(SHOPPER);
    const place = writeBatch(db);
    place.set(doc(db, 'orders', 'o9'), order('pending'));
    place.update(doc(db, 'products', 'p1'), { status: 'reserved', reservedOrderId: 'o9' });
    await assertSucceeds(place.commit());
    // Not sold while the order is still pending.
    await assertFails(updateDoc(doc(db, 'products', 'p1'), { status: 'sold' }));
    const done = writeBatch(db);
    done.update(doc(db, 'orders', 'o9'), { status: 'completed' });
    done.update(doc(db, 'products', 'p1'), { status: 'sold' });
    await assertSucceeds(done.commit());
  });

  it('a cancelled order only returns the listing to active', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'orders', 'o9'), order('cancelled'));
      await updateDoc(doc(ctx.firestore(), 'products', 'p1'), { status: 'reserved', reservedOrderId: 'o9' });
    });
    const db = member(SHOPPER);
    await assertFails(updateDoc(doc(db, 'products', 'p1'), { status: 'hidden' }));
    await assertFails(updateDoc(doc(db, 'products', 'p1'), { status: 'sold' }));
    await assertSucceeds(updateDoc(doc(db, 'products', 'p1'), { status: 'active' }));
  });

  it('an order for another listing, someone else order, or no order does not count', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'orders', 'o9'), order('pending', { productIds: ['p-other'] }));
      await setDoc(doc(ctx.firestore(), 'orders', 'o10'), { ...order('pending'), id: 'o10', buyerId: SELLER.id });
    });
    const db = member(SHOPPER);
    await assertFails(updateDoc(doc(db, 'products', 'p1'), { status: 'reserved', reservedOrderId: 'o9' }));
    await assertFails(updateDoc(doc(db, 'products', 'p1'), { status: 'reserved', reservedOrderId: 'o10' }));
    await assertFails(updateDoc(doc(db, 'products', 'p1'), { status: 'reserved', reservedOrderId: 'nope' }));
  });
});

describe('deals', () => {
  const deal = (orderId, buyerId = SHOPPER.id) => ({
    key: orderId, value: { buyerId, sellerId: SELLER.id, completedAt: 'now' },
  });

  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      for (const [id, status] of [['done', 'completed'], ['open', 'pending']]) {
        await setDoc(doc(db, 'orders', id), {
          id, buyerId: SHOPPER.id, sellerId: SELLER.id, status, _readers: [SHOPPER.uid, SELLER.uid],
        });
      }
    });
  });

  it('a party to a completed order records it once; everyone reads deals', async () => {
    await assertSucceeds(setDoc(doc(member(SHOPPER), 'deals', 'done'), deal('done')));
    await assertFails(setDoc(doc(member(SELLER), 'deals', 'done'), deal('done')));
    await assertSucceeds(getDocs(collection(guest(), 'deals')));
  });

  it('no deal for a pending order, a stranger, a wrong party or a missing order', async () => {
    await assertFails(setDoc(doc(member(SHOPPER), 'deals', 'open'), deal('open')));
    await assertFails(setDoc(doc(member(STRANGER), 'deals', 'done'), deal('done')));
    await assertFails(setDoc(doc(member(SHOPPER), 'deals', 'done'), deal('done', STRANGER.id)));
    await assertFails(setDoc(doc(member(SHOPPER), 'deals', 'ghost'), deal('ghost')));
    await assertFails(setDoc(doc(member(SHOPPER), 'deals', 'x'), deal('done')));
  });
});

describe('private records', () => {
  it('orders are visible to their buyer and seller only', async () => {
    await assertSucceeds(getDoc(doc(member(SELLER), 'orders', 'o1')));
    await assertFails(getDoc(doc(member(STRANGER), 'orders', 'o1')));
    await assertFails(getDocs(collection(member(STRANGER), 'orders')));
    const mine = await assertSucceeds(
      getDocs(query(collection(member(SELLER), 'orders'), where('_readers', 'array-contains', SELLER.uid))),
    );
    if (mine.size !== 1) throw new Error(`expected 1 order, got ${mine.size}`);
    await assertSucceeds(getDocs(collection(member(ADMIN), 'orders')));
  });

  it('readers edit; nobody adds or removes readers to sneak in', async () => {
    // o1's buyer has not claimed their profile, so only the seller reads it.
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), 'orders', 'o1'), { _readers: [SELLER.uid] });
    });
    await assertSucceeds(updateDoc(doc(member(SELLER), 'orders', 'o1'), { status: 'cancelled' }));
    await assertFails(updateDoc(doc(member(STRANGER), 'orders', 'o1'), { status: 'disputed' }));
    await assertFails(
      updateDoc(doc(member(SELLER), 'orders', 'o1'), { _readers: [SELLER.uid, STRANGER.uid] }),
    );
    await assertFails(
      setDoc(doc(member(STRANGER), 'orders', 'o2'), { id: 'o2', _readers: [SELLER.uid] }),
    );
    await assertFails(
      setDoc(doc(member(STRANGER), 'orders', 'o2'), { id: 'o2', _readers: [STRANGER.uid, SELLER.uid] }),
    );
  });

  it('only the recipient reads or marks a notification', async () => {
    await assertFails(getDoc(doc(member(BUYER), 'notifications', 'n1')));
    await assertSucceeds(updateDoc(doc(member(SELLER), 'notifications', 'n1'), { readAt: 'now' }));
  });

  describe('sending notifications', () => {
    beforeEach(async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        await setDoc(doc(db, 'orders', 'o9'), {
          id: 'o9', buyerId: SHOPPER.id, sellerId: SELLER.id, status: 'pending',
          _readers: [SHOPPER.uid, SELLER.uid],
        });
        await setDoc(doc(db, 'conversations', 'c9'), {
          id: 'c9', buyerId: SHOPPER.id, sellerId: SELLER.id, _readers: [SHOPPER.uid, SELLER.uid],
        });
        await setDoc(doc(db, 'products', 'p9'), { id: 'p9', sellerId: SHOPPER.id, status: 'active' });
      });
    });
    const note = (extra) => ({
      id: 'n9', userId: SELLER.id, senderId: SHOPPER.id, readAt: null,
      _readers: [SELLER.uid], title: 't', body: 'b', ...extra,
    });
    // A fresh document each time: a second write to one ID is an update.
    let sent = 0;
    const send = (data, who = SHOPPER) => {
      const id = `n9-${sent++}`;
      return setDoc(doc(member(who), 'notifications', id), { ...data, id });
    };
    const aboutOrder = (extra = {}) =>
      note({ type: 'orderStatusChanged', refType: 'order', refId: 'o9', ...extra });

    it('about a shared order, a shared chat or the sender own new listing', async () => {
      await assertSucceeds(send(aboutOrder()));
      await assertSucceeds(send(note({ type: 'newMessage', refType: 'chat', refId: 'c9' })));
      await assertSucceeds(send(note({ type: 'meetupProposed', refType: 'chat', refId: 'c9' })));
      await assertSucceeds(send(note({ type: 'newListingNearby', refType: 'product', refId: 'p9' })));
    });

    it('not unsigned, signed as someone else, or about nothing shared', async () => {
      const { senderId, ...unsigned } = aboutOrder();
      await assertFails(send(unsigned));
      await assertFails(send(aboutOrder({ senderId: SELLER.id })));
      await assertFails(send(aboutOrder(), STRANGER));
      await assertFails(send(note({ type: 'newMessage', refType: 'chat', refId: 'missing' })));
      await assertFails(send(note({ type: 'newListingNearby', refType: 'product', refId: 'p1' })));
    });

    it('not report or system notices, not pre-read, not readable by the sender', async () => {
      await assertFails(send(note({ type: 'system', refType: null, refId: null })));
      await assertFails(send(note({ type: 'reportUpdated', refType: 'report', refId: 'r1' })));
      await assertFails(send(aboutOrder({ readAt: 'now' })));
      await assertFails(send(aboutOrder({ _readers: [SELLER.uid, SHOPPER.uid] })));
      await assertSucceeds(send(note({ type: 'system', refType: null, refId: null, senderId: null }), ADMIN));
    });
  });

  it('reports: the reported user cannot see them, only admins resolve', async () => {
    await assertSucceeds(getDoc(doc(member(BUYER), 'reports', 'r1')));
    await assertFails(getDoc(doc(member(SELLER), 'reports', 'r1')));
    await assertFails(updateDoc(doc(member(BUYER), 'reports', 'r1'), { status: 'dismissed' }));
    await assertSucceeds(updateDoc(doc(member(ADMIN), 'reports', 'r1'), { status: 'actioned' }));
  });

  it('exact addresses stay with the seller', async () => {
    await assertSucceeds(getDoc(doc(member(SELLER), 'privateProductLocations', 'p1')));
    await assertFails(getDoc(doc(member(BUYER), 'privateProductLocations', 'p1')));
  });

  it('suspension reasons are written by admins only', async () => {
    await assertFails(
      setDoc(doc(member(BUYER), 'suspendedUserReasons', SELLER.id), { key: SELLER.id, value: 'x', _readers: [BUYER.uid] }),
    );
    await assertSucceeds(
      setDoc(doc(member(ADMIN), 'suspendedUserReasons', SELLER.id), { key: SELLER.id, value: 'x', _readers: [SELLER.uid] }),
    );
  });
});

describe('reviews', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      for (const [id, status] of [['done', 'completed'], ['open', 'pending']]) {
        await setDoc(doc(db, 'orders', id), {
          id, buyerId: SHOPPER.id, sellerId: SELLER.id, status, _readers: [SHOPPER.uid, SELLER.uid],
        });
      }
    });
  });
  const review = (orderId, reviewer, reviewee, extra = {}) => ({
    id: `review_${orderId}_${reviewer.id}`, orderId, reviewerId: reviewer.id,
    revieweeId: reviewee.id, rating: 5, tags: [], comment: 'ok', createdAt: 'now', ...extra,
  });
  const post = (who, data) => setDoc(doc(member(who), 'reviews', data.id), data);

  it('each party reviews the other once after a completed order', async () => {
    await assertSucceeds(post(SHOPPER, review('done', SHOPPER, SELLER)));
    await assertFails(post(SHOPPER, review('done', SHOPPER, SELLER, { rating: 1 })));
    await assertSucceeds(post(SELLER, review('done', SELLER, SHOPPER, { rating: 3 })));
  });

  it('no review without a completed order between the two', async () => {
    await assertFails(post(SHOPPER, review('open', SHOPPER, SELLER)));
    await assertFails(post(SHOPPER, review('ghost', SHOPPER, SELLER)));
    await assertFails(post(STRANGER, review('done', STRANGER, SELLER)));
    await assertFails(post(SHOPPER, review('done', SHOPPER, SHOPPER)));
    await assertFails(post(SHOPPER, review('done', SHOPPER, STRANGER)));
  });

  it('rating 1–5, short comment, ID fixed by order and reviewer', async () => {
    for (const rating of [0, 6, 4.5, '5']) {
      await assertFails(post(SHOPPER, review('done', SHOPPER, SELLER, { rating })));
    }
    await assertFails(post(SHOPPER, review('done', SHOPPER, SELLER, { comment: 'x'.repeat(501) })));
    await assertFails(post(SHOPPER, review('done', SHOPPER, SELLER, { id: 'review_123' })));
  });
});

describe('orders', () => {
  const order = (extra = {}) => ({
    id: 'o9', buyerId: SHOPPER.id, sellerId: SELLER.id, status: 'pending',
    productIds: ['p1'], items: [{ productId: 'p1', price: 100 }], totalPrice: 100,
    _readers: [SHOPPER.uid, SELLER.uid], ...extra,
  });
  const seed = (extra) => env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'orders', 'o9'), order(extra));
  });
  const change = (who, data) => updateDoc(doc(member(who), 'orders', 'o9'), data);

  it('the buyer places a pending order that both parties can read', async () => {
    const place = (data, who = SHOPPER) => setDoc(doc(member(who), 'orders', 'o9'), data);
    await assertFails(place(order({ status: 'completed' })));
    await assertFails(place(order({ _readers: [SHOPPER.uid] })));
    await assertFails(place(order({ _readers: [SHOPPER.uid, SELLER.uid, STRANGER.uid] })));
    await assertFails(place(order(), STRANGER));
    await assertFails(place(order({ sellerId: SHOPPER.id, _readers: [SHOPPER.uid] })));
    await assertSucceeds(place(order({ _readers: [SELLER.uid, SHOPPER.uid] })));
  });

  it('only the seller hands over; only the buyer confirms receipt', async () => {
    await seed();
    await assertFails(change(SHOPPER, { handedOverAt: 'now' }));
    await assertSucceeds(change(SELLER, { handedOverAt: 'now' }));
    await assertFails(change(SELLER, { status: 'completed' }));
    await assertSucceeds(change(SHOPPER, { status: 'completed', completedAt: 'now' }));
  });

  it('parties cannot rewrite who, what or how much', async () => {
    await seed();
    await assertFails(change(SHOPPER, { totalPrice: 1 }));
    await assertFails(change(SHOPPER, { items: [] }));
    await assertFails(change(SHOPPER, { productIds: ['p2'] }));
    await assertFails(change(SELLER, { buyerId: STRANGER.id }));
  });

  it('finished orders stay finished; disputes are closed by admins', async () => {
    await seed({ status: 'cancelled' });
    await assertFails(change(SHOPPER, { status: 'completed' }));
    await seed({ status: 'completed' });
    await assertFails(change(SHOPPER, { status: 'pending' }));
    await assertFails(change(SELLER, { status: 'disputed', previousStatus: 'pending' }));
    await assertSucceeds(change(SELLER, { status: 'disputed', previousStatus: 'completed' }));
    await assertFails(change(SHOPPER, { status: 'completed', previousStatus: null }));
    await assertSucceeds(change(ADMIN, { status: 'cancelled', previousStatus: null }));
  });

  it('only admins delete orders', async () => {
    await seed();
    await assertFails(deleteDoc(doc(member(SHOPPER), 'orders', 'o9')));
    await assertSucceeds(deleteDoc(doc(member(ADMIN), 'orders', 'o9')));
  });
});

describe('meetup agreements', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'conversations', 'c9'), {
        id: 'c9', buyerId: SHOPPER.id, sellerId: SELLER.id, productId: 'p1',
        _readers: [SHOPPER.uid, SELLER.uid],
      });
      // A chat the stranger set up with an accomplice about the seller's listing.
      await setDoc(doc(db, 'users', STRANGER.id), {
        id: STRANGER.id, authUid: STRANGER.uid, role: 'member', isSuspended: false,
      });
      await setDoc(doc(db, 'conversations', 'cx'), {
        id: 'cx', buyerId: STRANGER.id, sellerId: SHOPPER.id, productId: 'p1',
        _readers: [STRANGER.uid, SHOPPER.uid],
      });
    });
  });
  const meetup = (extra = {}) => ({
    id: 'm9', conversationId: 'c9', productId: 'p1', proposerId: SHOPPER.id,
    responderId: SELLER.id, pickupType: 'sellerHome', status: 'proposed', respondedAt: null,
    _readers: [SHOPPER.uid, SELLER.uid], ...extra,
  });
  const propose = (who, data) => setDoc(doc(member(who), 'meetupAgreements', data.id), data);
  const seed = (extra) => env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'meetupAgreements', 'm9'), meetup(extra));
  });
  const respond = (who, data) => updateDoc(doc(member(who), 'meetupAgreements', 'm9'), data);

  it('a party proposes; it starts as a proposal between the chat parties', async () => {
    await assertFails(propose(SHOPPER, meetup({ status: 'accepted' })));
    await assertFails(propose(SHOPPER, meetup({ proposerId: SELLER.id, responderId: SHOPPER.id })));
    await assertFails(propose(SHOPPER, meetup({ productId: 'p2' })));
    await assertFails(propose(SHOPPER, meetup({ _readers: [SHOPPER.uid] })));
    await assertSucceeds(propose(SHOPPER, meetup()));
  });

  it('only the responder accepts or declines', async () => {
    await seed();
    await assertFails(respond(SHOPPER, { status: 'accepted', respondedAt: 'now' }));
    await assertFails(respond(SELLER, { status: 'accepted', placeLabel: 'elsewhere' }));
    await assertSucceeds(respond(SELLER, { status: 'accepted', respondedAt: 'now' }));
    await assertFails(respond(SELLER, { status: 'declined' }));
  });

  it('either party replaces a pending proposal with a new one', async () => {
    await seed();
    await assertSucceeds(respond(SHOPPER, { status: 'superseded', respondedAt: 'now' }));
    await seed({ status: 'accepted' });
    await assertFails(respond(SHOPPER, { status: 'superseded' }));
  });

  it('no meetup about someone else listing from a staged chat', async () => {
    await assertFails(propose(STRANGER, meetup({
      id: 'mx', conversationId: 'cx', proposerId: STRANGER.id, responderId: SHOPPER.id,
      _readers: [STRANGER.uid, SHOPPER.uid],
    })));
  });
});

describe('images', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'images', 'img_abc.bin'), { size: 1 });
    });
  });

  it('are fetched by key but never listed', async () => {
    await assertSucceeds(getDoc(doc(guest(), 'images', 'img_abc.bin')));
    await assertFails(getDocs(collection(guest(), 'images')));
    await assertFails(getDocs(collection(member(SELLER), 'images')));
  });
});

describe('status a reserved listing returns to', () => {
  const entry = (value) => ({ key: 'p1', value });
  const ref = (who) => doc(member(who), 'reservedListingPreviousStatus', 'p1');
  const reserve = (orderBuyer = SHOPPER) => env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'orders', 'o9'), {
      id: 'o9', buyerId: orderBuyer.id, sellerId: SELLER.id, status: 'pending',
      productIds: ['p1'], _readers: [orderBuyer.uid, SELLER.uid],
    });
    await updateDoc(doc(db, 'products', 'p1'), { status: 'reserved', reservedOrderId: 'o9' });
  });

  it('the buyer records active when ordering, and clears it', async () => {
    await reserve();
    await assertFails(setDoc(ref(SHOPPER), entry('hidden')));
    await assertFails(setDoc(ref(SHOPPER), entry('sold')));
    await assertSucceeds(setDoc(ref(SHOPPER), entry('active')));
    await assertFails(setDoc(ref(SHOPPER), entry('active')), 'no rewriting it later');
    await assertSucceeds(deleteDoc(ref(SHOPPER)));
  });

  it('the seller may set it; nobody else touches it', async () => {
    await reserve();
    await assertSucceeds(setDoc(ref(SELLER), entry('hidden')));
    await assertFails(setDoc(ref(STRANGER), entry('hidden')));
    await assertFails(deleteDoc(ref(STRANGER)));
    await assertFails(setDoc(doc(member(SHOPPER), 'reservedListingPreviousStatus', 'p2'), { key: 'p2', value: 'active' }));
  });
});

describe('chats', () => {
  const msg = (id, senderId, extra = {}) => ({ id, senderId, text: id, type: 'text', ...extra });
  const chat = (extra = {}) => ({
    id: 'c9', buyerId: SHOPPER.id, sellerId: SELLER.id, productId: 'p1',
    messages: [msg('m1', SHOPPER.id), msg('m2', SELLER.id)], lastMessage: 'm2',
    _readers: [SHOPPER.uid, SELLER.uid], ...extra,
  });
  const seed = () => env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'conversations', 'c9'), chat());
  });
  const change = (who, data) => updateDoc(doc(member(who), 'conversations', 'c9'), data);

  it('a party starts a chat that exactly both parties read', async () => {
    const start = (who, data) => setDoc(doc(member(who), 'conversations', 'c9'), data);
    await assertFails(start(STRANGER, chat({ _readers: [STRANGER.uid, SHOPPER.uid, SELLER.uid] })));
    await assertFails(start(SHOPPER, chat({ _readers: [SHOPPER.uid] })));
    await assertSucceeds(start(SHOPPER, chat()));
  });

  it('messages are added, never edited or removed', async () => {
    await seed();
    const [m1, m2] = chat().messages;
    await assertSucceeds(change(SHOPPER, { messages: [m1, m2, msg('m3', SHOPPER.id)], lastMessage: 'm3' }));
    await assertFails(change(SELLER, { messages: [m1, { ...m2, text: 'edited' }, msg('m3', SHOPPER.id)] }));
    await assertFails(change(SELLER, { messages: [m1, msg('m3', SHOPPER.id)] }));
    await assertFails(change(SELLER, { messages: [] }));
    await assertSucceeds(change(SELLER, { unreadByUser: { [SELLER.id]: 0 } }));
  });

  describe('unsending', () => {
    const ago = (minutes) => new Date(Date.now() - minutes * 60000).toISOString();
    const talk = (minutes = 5) => [
      msg('tip', 'system', { type: 'system', timestamp: ago(minutes) }),
      msg('m1', SHOPPER.id, { timestamp: ago(minutes) }),
      msg('m2', SELLER.id, { timestamp: ago(minutes) }),
      msg('m3', SHOPPER.id, { type: 'image', image: { storageKey: 'i' }, timestamp: ago(minutes) }),
      msg('m4', SHOPPER.id, { type: 'meetupProposal', meetupId: 'x', timestamp: ago(minutes) }),
    ];
    const start = (messages) => env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'conversations', 'c9'), chat({ messages }));
    });
    const gone = (m) => ({ ...m, type: 'unsent', text: '', image: null });
    const unsend = (list, i, extra = {}) => ({
      messages: list.map((m, at) => (at === i ? gone(m) : m)), unsentIndex: i, ...extra,
    });

    it('the sender takes back one text or picture, first to last', async () => {
      for (const i of [1, 3]) {
        await start(talk());
        const list = (await getDoc(doc(member(SHOPPER), 'conversations', 'c9'))).data().messages;
        await assertFails(change(SELLER, unsend(list, i)));
        await assertSucceeds(change(SHOPPER, unsend(list, i, { lastMessage: 'x' })));
      }
      const latest = talk().slice(0, 2);
      await start(latest);
      await assertSucceeds(change(SHOPPER, unsend(latest, 1)));
      const alone = [msg('m1', SHOPPER.id, { timestamp: ago(1) })];
      await start(alone);
      await assertSucceeds(change(SHOPPER, unsend(alone, 0)));
      // Later messages are added as before.
      await assertSucceeds(change(SELLER, { messages: [gone(alone[0]), msg('m9', SELLER.id)] }));
    });

    it('and may write a new message in the same save', async () => {
      const list = talk();
      await start(list);
      const change1 = unsend(list, 1);
      await assertSucceeds(change(SHOPPER, { ...change1, messages: [...change1.messages, msg('m5', SHOPPER.id)] }));
    });

    it('not a notice or a meetup, and not after the hour', async () => {
      const list = talk();
      await start(list);
      await assertFails(change(SHOPPER, unsend(list, 0)));
      await assertFails(change(SHOPPER, unsend(list, 4)));
      const late = talk(90);
      await start(late);
      await assertFails(change(SHOPPER, unsend(late, 1)));
      const nearly = talk(59);
      await start(nearly);
      await assertSucceeds(change(SHOPPER, unsend(nearly, 1)));
    });

    it('cannot be used to change anything else', async () => {
      const list = talk();
      await start(list);
      const edit = (i, data, index = i) => ({
        messages: list.map((m, at) => (at === i ? { ...m, ...data } : m)), unsentIndex: index,
      });
      await assertFails(change(SHOPPER, edit(1, { text: 'edited' })));
      await assertFails(change(SHOPPER, edit(1, { type: 'unsent', text: 'edited' })));
      await assertFails(change(SHOPPER, edit(1, { type: 'unsent', text: '', senderId: SELLER.id })));
      await assertFails(change(SHOPPER, edit(1, { type: 'unsent', text: '', note: 'x' })));
      // Another member's message changed along with one's own.
      const both = unsend(list, 1);
      await assertFails(change(SHOPPER, { ...both, messages: both.messages.map((m) => (m.id === 'm2' ? gone(m) : m)) }));
      await assertFails(change(SHOPPER, unsend(list, 1, { unsentIndex: 3 })));
      await assertFails(change(SHOPPER, { ...both, messages: both.messages.slice(0, 4) }));
      for (const unsentIndex of [-1, 99, 'a']) {
        await assertFails(change(SHOPPER, { ...both, unsentIndex }));
      }
    });

    it('not once one has blocked the other', async () => {
      const list = talk();
      await start(list);
      const pair = `${SELLER.id}|${SHOPPER.id}`;
      await env.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'blockedUserPairs', pair), { value: pair });
      });
      await assertFails(change(SHOPPER, unsend(list, 1)));
    });
  });

  it('the safety tip may be put first once', async () => {
    await seed();
    const tip = msg('safety_c9', 'system', { type: 'system' });
    await assertFails(change(SHOPPER, { messages: [msg('fake', SELLER.id), ...chat().messages] }));
    await assertSucceeds(change(SHOPPER, { messages: [tip, ...chat().messages] }));
  });

  it('parties stay the same and chats are never deleted', async () => {
    await seed();
    await assertFails(change(SHOPPER, { sellerId: STRANGER.id }));
    await assertFails(deleteDoc(doc(member(SHOPPER), 'conversations', 'c9')));
  });

  it('a party clears a chat for themselves, never for the other', async () => {
    const cleared = (counts) => ({ clearedByUser: counts });
    await assertFails(setDoc(doc(member(SHOPPER), 'conversations', 'c10'), chat({ id: 'c10', ...cleared({ [SELLER.id]: 99 }) })));
    await seed();
    await assertFails(change(SHOPPER, cleared({ [SELLER.id]: 2 })));
    await assertSucceeds(change(SHOPPER, cleared({ [SHOPPER.id]: 2 })));
    await assertFails(change(SELLER, cleared({ [SHOPPER.id]: 3, [SELLER.id]: 2 })));
    await assertSucceeds(change(SELLER, cleared({ [SHOPPER.id]: 2, [SELLER.id]: 2 })));
    // A phone that has not seen the other's delete yet can still write.
    await assertSucceeds(change(SELLER, {
      ...cleared({}), messages: [...chat().messages, msg('m3', SELLER.id)], lastMessage: 'm3',
    }));
  });
});

// Every chat the app opens starts with this message.
const chatTip = { id: 'tip', senderId: 'system', text: 'tip', type: 'system' };

describe('suspended accounts', () => {
  const seed = (write) => env.withSecurityRulesDisabled((ctx) => write(ctx.firestore()));
  const suspend = (who) => seed((db) => updateDoc(doc(db, 'users', who.id), { isSuspended: true }));
  const both = [SHOPPER.uid, SELLER.uid];

  it('cannot list, or edit their listings', async () => {
    const listing = { id: 'p2', sellerId: SELLER.id, title: 'Chair', status: 'active' };
    await assertSucceeds(setDoc(doc(member(SELLER), 'products', 'p2'), listing));
    await suspend(SELLER);
    await assertFails(setDoc(doc(member(SELLER), 'products', 'p3'), { ...listing, id: 'p3' }));
    await assertFails(updateDoc(doc(member(SELLER), 'products', 'p2'), { title: 'New' }));
  });

  it('cannot start a chat or write in one, but still read it', async () => {
    const chat = {
      id: 'c9', buyerId: SHOPPER.id, sellerId: SELLER.id, productId: 'p1', messages: [chatTip], _readers: both,
    };
    await seed((db) => setDoc(doc(db, 'conversations', 'c9'), chat));
    const db = member(SHOPPER);
    const first = [chatTip, { id: 'm1', senderId: SHOPPER.id, text: 'hi', type: 'text' }];
    await assertSucceeds(updateDoc(doc(db, 'conversations', 'c9'), { messages: first }));
    await suspend(SHOPPER);
    await assertFails(setDoc(doc(db, 'conversations', 'c10'), { ...chat, id: 'c10' }));
    await assertFails(updateDoc(doc(db, 'conversations', 'c9'), {
      messages: [...first, { id: 'm2', senderId: SHOPPER.id, text: 'hi', type: 'text' }],
    }));
    await assertSucceeds(getDoc(doc(db, 'conversations', 'c9')));
  });

  it('cannot order or move an order along; the other party still can', async () => {
    const order = {
      id: 'o9', buyerId: SHOPPER.id, sellerId: SELLER.id, status: 'pending', productIds: ['p1'], _readers: both,
    };
    await seed((db) => setDoc(doc(db, 'orders', 'o9'), order));
    await suspend(SHOPPER);
    await assertFails(setDoc(doc(member(SHOPPER), 'orders', 'o10'), { ...order, id: 'o10' }));
    await assertFails(updateDoc(doc(member(SHOPPER), 'orders', 'o9'), { status: 'cancelled' }));
    await assertSucceeds(updateDoc(doc(member(SELLER), 'orders', 'o9'), { status: 'cancelled' }));
  });

  it('cannot replace a pending meetup', async () => {
    await seed((db) => setDoc(doc(db, 'meetupAgreements', 'm9'), {
      id: 'm9', conversationId: 'c9', productId: 'p1', proposerId: SHOPPER.id, responderId: SELLER.id,
      status: 'proposed', respondedAt: null, _readers: both,
    }));
    await suspend(SHOPPER);
    await assertFails(updateDoc(doc(member(SHOPPER), 'meetupAgreements', 'm9'), { status: 'superseded' }));
  });

  it('cannot come back by registering another profile on the same phone', async () => {
    await suspend(SELLER);
    await assertFails(setDoc(doc(member(SELLER), 'users', 'user_again'), {
      id: 'user_again', authUid: SELLER.uid, role: 'member', isSuspended: false,
    }));
  });

  it('can act again once unsuspended', async () => {
    await suspend(SELLER);
    await assertSucceeds(updateDoc(doc(member(ADMIN), 'users', SELLER.id), { isSuspended: false }));
    await assertSucceeds(updateDoc(doc(member(SELLER), 'products', 'p1'), { title: 'Back' }));
  });
});

describe('blocked pairs', () => {
  const both = [SHOPPER.uid, SELLER.uid];
  const pair = `${SELLER.id}|${SHOPPER.id}`; // the seller blocked the shopper
  const reverse = `${SHOPPER.id}|${SELLER.id}`;
  const block = (extra = {}) => ({ value: pair, _readers: both, ...extra });
  const seed = (write) => env.withSecurityRulesDisabled((ctx) => write(ctx.firestore()));
  const chat = (id = 'c9') => ({
    id, buyerId: SHOPPER.id, sellerId: SELLER.id, productId: 'p1', messages: [chatTip],
    lastMessage: '', unreadByUser: {}, _readers: both,
  });
  const meetup = (id, status = 'proposed') => ({
    id, conversationId: 'c9', productId: 'p1', proposerId: SHOPPER.id, responderId: SELLER.id,
    status, respondedAt: null, _readers: both,
  });
  const seedBlocked = (id = pair) => seed(async (db) => {
    await setDoc(doc(db, 'conversations', 'c9'), chat());
    await setDoc(doc(db, 'meetupAgreements', 'm9'), meetup('m9'));
    await setDoc(doc(db, 'blockedUserPairs', id), block({ value: id }));
  });

  it('a member blocks and unblocks for themselves, whichever ID comes first', async () => {
    for (const [who, id] of [[SELLER, pair], [SHOPPER, reverse]]) {
      const ref = doc(member(who), 'blockedUserPairs', id);
      await assertSucceeds(setDoc(ref, block({ value: id })));
      await assertSucceeds(deleteDoc(ref));
    }
  });

  it('the blocked member cannot undo it, or block in the other name', async () => {
    const ref = doc(member(SHOPPER), 'blockedUserPairs', pair);
    await assertFails(setDoc(ref, block()));
    await seedBlocked();
    await assertSucceeds(getDoc(ref));
    await assertFails(deleteDoc(ref));
    await assertFails(updateDoc(ref, { _readers: [SHOPPER.uid] }));
  });

  it('nobody else can block two members from each other', async () => {
    await seed((db) => setDoc(doc(db, 'users', STRANGER.id), {
      id: STRANGER.id, authUid: STRANGER.uid, role: 'member', isSuspended: false,
    }));
    const ref = doc(member(STRANGER), 'blockedUserPairs', pair);
    await assertFails(setDoc(ref, block({ _readers: [STRANGER.uid] })));
    await assertFails(setDoc(ref, block({ _readers: [...both, STRANGER.uid] })));
  });

  it('the document names exactly the pair in its ID', async () => {
    const db = member(SELLER);
    await assertFails(setDoc(doc(db, 'blockedUserPairs', pair), block({ value: 'user_02|user_x' })));
    await assertFails(setDoc(doc(db, 'blockedUserPairs', pair), block({ _readers: [SELLER.uid] })));
    const self = `${SELLER.id}|${SELLER.id}`;
    await assertFails(setDoc(doc(db, 'blockedUserPairs', self), block({ value: self, _readers: [SELLER.uid] })));
  });

  it('neither starts a chat, whoever blocked', async () => {
    for (const id of [pair, reverse]) {
      await seed(async (db) => {
        await deleteDoc(doc(db, 'blockedUserPairs', pair));
        await setDoc(doc(db, 'blockedUserPairs', id), block({ value: id }));
      });
      await assertFails(setDoc(doc(member(SHOPPER), 'conversations', 'c10'), chat('c10')));
      await assertFails(setDoc(doc(member(SELLER), 'conversations', 'c11'), {
        ...chat('c11'), buyerId: SELLER.id, sellerId: SHOPPER.id,
      }));
    }
  });

  it('neither writes in an open chat, but both can still mark it read', async () => {
    await seedBlocked();
    for (const who of [SHOPPER, SELLER]) {
      const ref = doc(member(who), 'conversations', 'c9');
      const messages = [chatTip, { id: 'm1', senderId: who.id, text: 'hi', type: 'text' }];
      await assertFails(updateDoc(ref, { messages }));
      await assertFails(updateDoc(ref, { lastMessage: 'hi' }));
      await assertSucceeds(updateDoc(ref, { unreadByUser: { [who.id]: 0 }, unreadCount: 0 }));
      await assertSucceeds(updateDoc(ref, { [`clearedByUser.${who.id}`]: 1 }));
    }
    await assertSucceeds(deleteDoc(doc(member(SELLER), 'blockedUserPairs', pair)));
    await assertSucceeds(updateDoc(doc(member(SHOPPER), 'conversations', 'c9'), {
      messages: [chatTip, { id: 'm1', senderId: SHOPPER.id, text: 'hi', type: 'text' }],
    }));
  });

  it('no new order, meetup or accepted meetup between them', async () => {
    await seedBlocked();
    await assertFails(setDoc(doc(member(SHOPPER), 'orders', 'o9'), {
      id: 'o9', buyerId: SHOPPER.id, sellerId: SELLER.id, status: 'pending', productIds: ['p1'], _readers: both,
    }));
    await assertFails(setDoc(doc(member(SHOPPER), 'meetupAgreements', 'm10'), meetup('m10')));
    await assertFails(updateDoc(doc(member(SELLER), 'meetupAgreements', 'm9'), { status: 'accepted' }));
  });

  it('no chat or listing notices; an order they already have still notifies', async () => {
    await seedBlocked();
    await seed(async (db) => {
      await setDoc(doc(db, 'orders', 'o9'), {
        id: 'o9', buyerId: SHOPPER.id, sellerId: SELLER.id, status: 'pending', _readers: both,
      });
      await setDoc(doc(db, 'products', 'p9'), { id: 'p9', sellerId: SHOPPER.id, status: 'active' });
    });
    const send = (id, extra) => setDoc(doc(member(SHOPPER), 'notifications', id), {
      id, userId: SELLER.id, senderId: SHOPPER.id, readAt: null, _readers: [SELLER.uid], ...extra,
    });
    await assertFails(send('n10', { type: 'newMessage', refType: 'chat', refId: 'c9' }));
    await assertFails(send('n11', { type: 'newListingNearby', refType: 'product', refId: 'p9' }));
    await assertSucceeds(send('n12', { type: 'orderStatusChanged', refType: 'order', refId: 'o9' }));
  });
});

describe('filing reports', () => {
  let filed = 0;
  const file = (who, extra = {}) => {
    const id = `REP-${filed++}`;
    return setDoc(doc(member(who), 'reports', id), {
      id, reporterId: who.id, reportedUserId: SELLER.id, reason: 'other', detail: 'late',
      status: 'open', adminId: null, adminNote: null, resolvedAt: null, _readers: [who.uid], ...extra,
    });
  };

  it('a member reports another in their own name', async () => {
    await assertSucceeds(file(SHOPPER));
  });

  it('not in someone else name, about oneself, or shown to the reported user', async () => {
    await assertFails(file(SHOPPER, { reporterId: ADMIN.id }));
    await assertFails(file(SHOPPER, { reportedUserId: SHOPPER.id }));
    await assertFails(file(SHOPPER, { _readers: [SHOPPER.uid, SELLER.uid] }));
  });

  it('starts open, with no admin decision and a bounded detail', async () => {
    await assertFails(file(SHOPPER, { status: 'actioned' }));
    await assertFails(file(SHOPPER, { adminId: ADMIN.id }));
    await assertFails(file(SHOPPER, { adminNote: 'suspend them' }));
    await assertFails(file(SHOPPER, { detail: 'x'.repeat(1001) }));
  });
});

describe('writes the app sends together', () => {
  it('a new meetup: message, replaced proposal, proposal and notice', async () => {
    const both = [SHOPPER.uid, SELLER.uid];
    const meetup = (id) => ({
      id, conversationId: 'c9', productId: 'p1', proposerId: SHOPPER.id, responderId: SELLER.id,
      status: 'proposed', respondedAt: null, _readers: both,
    });
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'conversations', 'c9'), {
        id: 'c9', buyerId: SHOPPER.id, sellerId: SELLER.id, productId: 'p1', messages: [chatTip], _readers: both,
      });
      await setDoc(doc(ctx.firestore(), 'meetupAgreements', 'm1'), meetup('m1'));
    });
    const db = member(SHOPPER);
    const batch = writeBatch(db);
    batch.update(doc(db, 'conversations', 'c9'), {
      messages: [chatTip, { id: 'x', senderId: SHOPPER.id, text: '', type: 'meetupProposal' }], lastMessage: 'x',
    });
    batch.update(doc(db, 'meetupAgreements', 'm1'), { status: 'superseded', respondedAt: 'now' });
    batch.set(doc(db, 'meetupAgreements', 'm2'), meetup('m2'));
    batch.set(doc(db, 'notifications', 'n9'), {
      id: 'n9', userId: SELLER.id, senderId: SHOPPER.id, readAt: null, type: 'meetupProposed',
      refType: 'chat', refId: 'c9', _readers: [SELLER.uid],
    });
    await assertSucceeds(batch.commit());
  });

  it('an order for several listings', async () => {
    const both = [SHOPPER.uid, SELLER.uid];
    const ids = [...Array(10).keys()].map((i) => `many${i}`);
    await env.withSecurityRulesDisabled(async (ctx) => {
      for (const id of ids) {
        await setDoc(doc(ctx.firestore(), 'products', id), { id, sellerId: SELLER.id, status: 'active' });
      }
    });
    const db = member(SHOPPER);
    const batch = writeBatch(db);
    batch.set(doc(db, 'orders', 'o9'), {
      id: 'o9', buyerId: SHOPPER.id, sellerId: SELLER.id, status: 'pending', productIds: ids, _readers: both,
    });
    for (const id of ids) {
      batch.update(doc(db, 'products', id), { status: 'reserved', reservedOrderId: 'o9' });
      batch.set(doc(db, 'reservedListingPreviousStatus', id), { key: id, value: 'active' });
    }
    await assertSucceeds(batch.commit());
  });
});

describe('area alerts', () => {
  it('every member reads them; guests do not; only the owner changes them', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'areaAlertSubscriptions', BUYER.id), {
        key: BUYER.id, value: { enabled: true, radiusKm: 5 }, _readers: [BUYER.uid],
      });
    });
    await assertSucceeds(getDocs(collection(member(SELLER), 'areaAlertSubscriptions')));
    await assertFails(getDocs(collection(guest(), 'areaAlertSubscriptions')));
    await assertSucceeds(
      getDocs(query(collection(guest(), 'areaAlertSubscriptions'), where('_readers', 'array-contains', 'uid-anon'))),
    );
    await assertFails(
      updateDoc(doc(member(SELLER), 'areaAlertSubscriptions', BUYER.id), { value: { enabled: false } }),
    );
    await assertSucceeds(
      updateDoc(doc(member(BUYER), 'areaAlertSubscriptions', BUYER.id), { value: { enabled: false } }),
    );
  });
});

describe('summary reader', () => {
  it('reads private records but writes nothing', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'summaryReaders', 'uid-summary'), {});
    });
    const db = env.authenticatedContext('uid-summary').firestore();
    await assertSucceeds(getDocs(collection(db, 'reports')));
    await assertSucceeds(getDocs(collection(db, 'orders')));
    await assertFails(updateDoc(doc(db, 'reports', 'r1'), { status: 'dismissed' }));
    await assertFails(setDoc(doc(db, 'summaryReaders', 'uid-anon'), {}));
    await assertFails(getDocs(collection(guest(), 'reports')));
  });
});

describe('admins', () => {
  it('cannot be added by clients', async () => {
    await assertFails(setDoc(doc(member(STRANGER), 'admins', STRANGER.phone), {}));
  });
  it('the old credentials collection is closed', async () => {
    await assertFails(getDocs(collection(member(ADMIN), 'credentials')));
  });
});

describe('social features', () => {
  const follow = 'social/' + SHOPPER.uid + '/followedShops/' + SELLER.id;
  const device = 'social/' + SHOPPER.uid + '/devices/installation';
  const activity = 'conversations/c9/activity/' + SHOPPER.id;
  beforeEach(async () => env.withSecurityRulesDisabled(async ctx => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'users', SELLER.id), {accountType:'shop'});
    await setDoc(doc(db,'conversations','c9'),{buyerId:SHOPPER.id,sellerId:SELLER.id,_readers:[SHOPPER.uid,SELLER.uid]});
  }));
  it('only participants read activity and each writes only their own status', async () => {
    const me=member(SHOPPER), peer=member(SELLER), other=member(STRANGER);
    const status={typingAt:serverTimestamp(),readId:'m1'};
    await assertSucceeds(setDoc(doc(me,activity),status));
    await assertSucceeds(getDoc(doc(peer,activity)));
    await assertFails(getDoc(doc(other,activity)));
    await assertFails(setDoc(doc(peer,activity),status));
    await assertFails(setDoc(doc(me,activity),{...status,draft:'secret'}));
    await assertFails(setDoc(doc(me,activity),{typingAt:new Date(0)}));
    await assertSucceeds(updateDoc(doc(me,activity),{typingAt:null}));
    await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'blockedUserPairs',SELLER.id+'|'+SHOPPER.id),{}));
    await assertFails(getDoc(doc(peer,activity)));
    await assertFails(setDoc(doc(me,activity),status));
  });
  it('follows are private, refer to another shop and are removable',async()=>{
    const me=member(SHOPPER), peer=member(SELLER);
    const data={userId:SHOPPER.id,shopId:SELLER.id,followedAt:serverTimestamp()};
    await assertSucceeds(setDoc(doc(me,follow),data));
    await assertSucceeds(getDocs(collection(me,'social',SHOPPER.uid,'followedShops')));
    await assertFails(getDoc(doc(peer,follow)));
    await assertFails(setDoc(doc(peer,follow),data));
    await assertFails(setDoc(doc(me,follow),{...data,userId:BUYER.id}));
    await assertFails(setDoc(doc(me,'social',SHOPPER.uid,'followedShops',BUYER.id),{...data,shopId:BUYER.id}));
    await assertSucceeds(deleteDoc(doc(me,follow)));
  });
  it('device registrations cannot be read by other users or written by guests',async()=>{
    const me=member(SHOPPER), data={token:'a'.repeat(100),updatedAt:serverTimestamp()};
    await assertSucceeds(setDoc(doc(me,device),data));
    await assertFails(getDoc(doc(member(SELLER),device)));
    await assertFails(setDoc(doc(guest(),'social/uid-anon/devices/id'),data));
    await assertFails(setDoc(doc(me,device),{...data,token:''}));
    await assertSucceeds(deleteDoc(doc(me,device)));
  });
});
