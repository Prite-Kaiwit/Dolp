const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {getMessaging} = require('firebase-admin/messaging');
const {onDocumentWritten, onDocumentCreated} = require('firebase-functions/v2/firestore');
const {payload, eligible} = require('./push');
initializeApp();
const db = getFirestore();
const options = {maxInstances: 5, region: 'asia-southeast1'};
const validId = id => typeof id === 'string' && id.length > 0 && !id.includes('/');

async function recipient(id, sender) {
  if (!validId(id) || (sender != null && (!validId(sender) || sender === id))) return;
  const refs = [db.collection('users').doc(id)];
  if (sender) refs.push(db.collection('users').doc(sender),
    db.collection('blockedUserPairs').doc(sender + '|' + id),
    db.collection('blockedUserPairs').doc(id + '|' + sender));
  const [user, from, a, b] = await db.getAll(...refs);
  if (!user.exists || user.get('isSuspended') || a?.exists || b?.exists ||
      (from && (!from.exists || from.get('isSuspended')))) return;
  return user.get('authUid');
}

exports.deliverNotification = onDocumentWritten(
  {...options, document:'notifications/{id}'}, async event => {
    const n = event.data.after.data();
    if (!n || n.readAt) return;
    const uid = await recipient(n.userId, n.senderId);
    if (!validId(uid)) return;
    const message = payload(n, uid, event.params.id, event.data.before.data());
    if (!message) return;
    const devices = await db.collection('social').doc(uid).collection('devices').get();
    const docs = devices.docs;
    for (let i = 0; i < docs.length; i += 500) {
      const chunk = docs.slice(i, i + 500);
      const result = await getMessaging().sendEachForMulticast({
        ...message, tokens: chunk.map(d => d.get('token')),
      });
      await Promise.all(result.responses.map(async (r, j) => {
        if (r.success) return;
        const code = r.error?.code;
        if (code === 'messaging/registration-token-not-registered' ||
            code === 'messaging/invalid-registration-token') {
          const doc = chunk[j];
          // A refreshed token must survive delayed delivery failures.
          await db.runTransaction(async tx => {
            if ((await tx.get(doc.ref)).get('token') === doc.get('token')) tx.delete(doc.ref);
          });
        } else console.warn('FCM delivery failed', code);
      }));
    }
  });

exports.followedShopListing = onDocumentCreated(
  {...options, document:'products/{id}', timeoutSeconds: 300}, async event => {
    const listing = event.data.data();
    const seller = listing.sellerId;
    if (listing.status !== 'active' || !validId(seller)) return;
    const shop = await db.collection('users').doc(seller).get();
    if (shop.get('accountType') !== 'shop' || shop.get('isSuspended')) return;
    const published = event.data.createTime.toMillis();
    const followers = db.collectionGroup('followedShops').where('shopId','==',seller);
    for await (const doc of followers.stream()) {
      const f = doc.data();
      if (!eligible(f, seller, published)) continue;
      const uid = await recipient(f.userId, seller);
      if (!uid || uid !== doc.ref.parent.parent.id) continue;
      const id = 'follow_' + event.params.id + '_' + uid;
      try {
        await db.collection('notifications').doc(id).create({
          id, userId:f.userId, senderId:seller, _readers:[uid],
          type:'newListingNearby', refType:'product', refId:event.params.id,
          title:'ร้านที่ติดตามลงสินค้าใหม่', body:listing.title || 'แตะเพื่อดูสินค้า',
          createdAt:new Date(published).toISOString(), readAt:null,
        });
      } catch (err) {
        if (err.code !== 6) throw err; // already created on a previous invocation
      }
    }
  });
