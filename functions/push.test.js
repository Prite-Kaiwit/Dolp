const test = require('node:test');
const assert = require('node:assert/strict');
const {payload, eligible} = require('./push');
const n = {type:'newMessage', userId:'buyer', senderId:'seller', _readers:['u'], body:'secret', createdAt:new Date().toISOString()};
test('push contains no private content',()=>{
  const p = payload(n,'u','id');
  assert.equal(p.data.uid,'u');
  assert.ok(!JSON.stringify(p).includes('secret'));
});
test('skip incorrect reader, already read, stale, or unchanged notification',()=>{
  assert.equal(payload(n,'wrong','id'),null);
  assert.equal(payload({...n,readAt:'now'},'u','id'),null);
  assert.equal(payload({...n,createdAt:'2000-01-01'},'u','id'),null);
  assert.equal(payload(n,'u','id',n),null);
});
test('only current followers at publication time are eligible',()=>{
  const f={shopId:'seller',userId:'buyer',followedAt:{toMillis:()=>100}};
  assert.ok(eligible(f,'seller',101));
  assert.ok(!eligible(f,'seller',99));
  assert.ok(!eligible(f,'other',101));
  assert.ok(!eligible({...f,userId:'seller'},'seller',101));
});
