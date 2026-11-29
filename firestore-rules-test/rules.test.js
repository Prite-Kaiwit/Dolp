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

  it('owners edit their profile; others only count a deal', async () => {
    await assertSucceeds(updateDoc(doc(member(SELLER), 'users', SELLER.id), { name: 'Shop' }));
    await assertFails(updateDoc(doc(member(SELLER), 'users', SELLER.id), { isSuspended: false, suspensionReason: 'x' }));
    await assertFails(updateDoc(doc(member(STRANGER), 'users', SELLER.id), { name: 'Hacked' }));
    await assertFails(updateDoc(doc(member(STRANGER), 'users', SELLER.id), { successfulDeals: 99 }));
    await assertSucceeds(updateDoc(doc(member(STRANGER), 'users', SELLER.id), { successfulDeals: 4 }));
  });

  it('dropping a stale derived rating is not a change', async () => {
    const db = member(STRANGER);
    const snap = await getDoc(doc(db, 'users', SELLER.id));
    const { rating, ...rest } = snap.data();
    await assertSucceeds(setDoc(doc(db, 'users', SELLER.id), { ...rest, successfulDeals: 4 }));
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
  it('only the seller lists and edits; buyers may change the status', async () => {
    const listing = { id: 'p2', sellerId: SELLER.id, title: 'Chair', status: 'active' };
    await assertFails(setDoc(doc(member(STRANGER), 'products', 'p2'), listing));
    await assertSucceeds(setDoc(doc(member(SELLER), 'products', 'p2'), listing));
    await assertFails(updateDoc(doc(member(STRANGER), 'products', 'p1'), { title: 'Mine' }));
    await assertSucceeds(updateDoc(doc(member(STRANGER), 'products', 'p1'), { status: 'reserved' }));
    await assertFails(deleteDoc(doc(member(STRANGER), 'products', 'p1')));
    await assertSucceeds(deleteDoc(doc(member(SELLER), 'products', 'p1')));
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

  it('members notify each other but only the recipient reads', async () => {
    await assertSucceeds(
      setDoc(doc(member(BUYER), 'notifications', 'n2'), { id: 'n2', userId: SELLER.id, _readers: [SELLER.uid] }),
    );
    await assertFails(getDoc(doc(member(BUYER), 'notifications', 'n1')));
    await assertSucceeds(updateDoc(doc(member(SELLER), 'notifications', 'n1'), { readAt: 'now' }));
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
