const titles = new Map(Object.entries({
  newMessage: 'คุณมีข้อความใหม่',
  meetupProposed: 'มีคำขอนัดหมายใหม่',
  meetupResponded: 'มีการตอบรับนัดหมาย',
  orderStatusChanged: 'สถานะคำสั่งซื้อเปลี่ยนแล้ว',
  newListingNearby: 'มีประกาศสินค้าใหม่',
  reportUpdated: 'มีความคืบหน้าเรื่องที่แจ้ง',
  system: 'มีการแจ้งเตือนใหม่',
}));

function payload(n, uid, id, before) {
  const age = Date.now() - Date.parse(n.createdAt);
  if (!uid || n.readAt || n._readers?.length !== 1 || n._readers[0] !== uid ||
      !titles.has(n.type) || before?.createdAt === n.createdAt ||
      !Number.isFinite(age) || Math.abs(age) > 3600000) return null;
  return {
    notification: {title: 'Dolp', body: titles.get(n.type)},
    data: {uid, id},
    android: {ttl: 3600000, notification: {tag: id}},
  };
}

function eligible(f, seller, publication) {
  return f.shopId === seller && f.userId !== seller &&
    f.followedAt?.toMillis() <= publication;
}
module.exports = {payload, eligible};
