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
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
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
    await assertSucceeds(updateDoc(doc(member(SELLER), 'orders', 'o1'), { status: 'completed' }));
    await assertFails(updateDoc(doc(member(STRANGER), 'orders', 'o1'), { status: 'cancelled' }));
    await assertFails(
      updateDoc(doc(member(SELLER), 'orders', 'o1'), { _readers: [BUYER.uid] }),
    );
    await assertFails(
      setDoc(doc(member(STRANGER), 'orders', 'o2'), { id: 'o2', _readers: [SELLER.uid] }),
    );
    await assertSucceeds(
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
