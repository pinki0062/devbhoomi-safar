import assert from 'node:assert/strict';
import test from 'node:test';
import { createPushRegistration } from '../src/services/pushRegistrationCore.js';

const A = 'user-a', B = 'user-b', first = 'ExpoPushToken[device_one]', second = 'ExpoPushToken[device_two]';
function fixture() {
  let user = A, token = first, granted = false, platform = 'android', clock = 1;
  const storage = new Map(), rows = new Map(), calls = [];
  const native = {
    prepare: async () => { calls.push('channel'); },
    isGranted: async () => granted,
    requestPermission: async () => { calls.push('prompt'); return granted; },
    getToken: async () => { calls.push('token'); return token; }
  };
  const registry = {
    upsert: async (id, value) => {
      calls.push(['upsert', id, value]);
      if (id !== user || (rows.has(value) && rows.get(value) !== id)) throw Error('RLS');
      rows.set(value, id);
    },
    remove: async (id, values) => {
      calls.push(['remove', id, values]);
      if (id !== user) throw Error('RLS');
      for (const value of values) if (rows.get(value) === id) rows.delete(value);
    }
  };
  const manager = createPushRegistration({
    storage: { getItem: async k => storage.get(k), setItem: async (k, v) => storage.set(k, v) },
    native, registry, getUserId: async () => user, platform, projectId:'project-id', now: () => clock
  });
  manager.setActiveUser(A);
  return { manager, native, registry, calls, rows, storage, setUser: v => { user = v; manager.setActiveUser(v); }, grant: v => { granted = v; }, setToken: v => { token = v; }, advance: v => { clock += v; } };
}
const enable = f => f.manager.refresh(A, { requestPermission: true, force: true });

test('signed-out and unopted accounts do not access native token or registry', async () => {
  const f = fixture();
  assert.equal(await f.manager.refresh(A), 'disabled');
  assert.deepEqual(f.calls, []);
  f.setUser(null);
  assert.equal(await enable(f), 'inactive');
  assert.deepEqual(f.calls, []);
});
test('permission denied does not register; channel exists before permission prompt', async () => {
  const f = fixture();
  assert.equal(await enable(f), 'denied');
  assert.deepEqual(f.calls, ['channel', 'prompt']);
  assert.equal(f.rows.size, 0);
});
test('granted opt-in registers once, foreground is throttled and no repeated prompt', async () => {
  const f = fixture(); f.grant(true);
  assert.equal(await enable(f), 'registered');
  assert.equal(f.rows.get(first), A);
  assert.equal(await f.manager.refresh(A), 'registered');
  assert.equal(f.calls.filter(v => Array.isArray(v) && v[0] === 'upsert').length, 1);
  f.advance(300001);
  assert.equal(await f.manager.refresh(A), 'registered');
  assert.equal(f.calls.filter(v => v === 'prompt').length, 0);
});
test('token renewal removes only the previous token on this device', async () => {
  const f = fixture(); f.grant(true);
  await enable(f);
  f.rows.set('ExpoPushToken[another_device]', A);
  f.setToken(second); f.advance(300001);
  assert.equal(await f.manager.refresh(A), 'registered');
  assert.deepEqual([...f.rows], [['ExpoPushToken[another_device]', A], [second, A]]);
});
test('explicit disable removes only local registration and does not silently re-enable', async () => {
  const f = fixture(); f.grant(true); await enable(f);
  f.rows.set(second, A);
  assert.equal(await f.manager.revoke(A), 'disabled');
  assert.equal(f.rows.has(first), false); assert.equal(f.rows.get(second), A);
  assert.equal(await f.manager.refresh(A), 'disabled');
});
test('logout cleanup allows another account to opt in without inheriting old preferences', async () => {
  const f = fixture(); f.grant(true); await enable(f);
  assert.equal(await f.manager.revoke(A, { suspend:true }), 'disabled');
  f.setUser(B);
  assert.equal(await f.manager.refresh(B), 'disabled');
  assert.equal(await f.manager.refresh(B, { requestPermission:true, force:true }), 'registered');
  assert.equal(f.rows.get(first), B);
});
test('account change during token retrieval prevents stale write', async () => {
  const f = fixture(); f.grant(true);
  let release, entered;
  const waiting = new Promise(r => { entered = r; });
  f.native.getToken = async () => { entered(); return new Promise(r => { release = r; }); };
  const pending = enable(f);
  await waiting; f.setUser(B); release(first);
  assert.equal(await pending, 'inactive');
  assert.equal(f.rows.size, 0);
});
test('logout during in-flight token write waits for scoped cleanup', async () => {
  const f = fixture(); f.grant(true);
  let release, entered;
  const waiting = new Promise(r => { entered = r; });
  const write = f.registry.upsert;
  f.registry.upsert = async (...args) => { entered(); await new Promise(r => { release = r; }); return write(...args); };
  const pending = enable(f); await waiting;
  const logout = f.manager.revoke(A, { suspend:true }); release();
  assert.equal(await pending, 'inactive');
  assert.equal(await logout, 'disabled');
  assert.equal(f.rows.size, 0);
});
test('offline cleanup failure retains token for retry and new account cannot take its row', async () => {
  const f = fixture(); f.grant(true); await enable(f);
  const remove = f.registry.remove;
  f.registry.remove = async () => { throw Error('offline'); };
  assert.equal(await f.manager.revoke(A, { suspend:true }), 'retry');
  f.setUser(B);
  assert.equal(await f.manager.refresh(B, { requestPermission:true, force:true }), 'retry');
  assert.equal(f.rows.get(first), A);
  f.registry.remove = remove; f.setUser(A);
  assert.equal(await f.manager.refresh(A), 'disabled');
  assert.equal(f.rows.has(first), false);
});
test('invalid or empty token is never uploaded', async () => {
  const f = fixture(); f.grant(true); f.setToken('invalid');
  assert.equal(await enable(f), 'retry');
  assert.equal(f.rows.size, 0);
});
test('OS permission revoked after opt-in removes device registration', async () => {
  const f = fixture(); f.grant(true); await enable(f);
  f.grant(false); f.advance(300001);
  assert.equal(await f.manager.refresh(A), 'denied');
  assert.equal(f.rows.size, 0);
});
test('failed account switch can restore the old opted-in account', async () => {
  const f = fixture(); f.grant(true); await enable(f);
  assert.equal(await f.manager.revoke(A, { suspend:true, preservePreference:true }), 'disabled');
  f.setUser(A);
  assert.equal(await f.manager.refresh(A, { force:true }), 'registered');
  assert.equal(f.rows.get(first), A);
});

test('initial mobile notification offer registers if granted and never repeats a denied prompt', async () => {
  const f = fixture();
  assert.equal(await f.manager.refresh(A,{offerOnce:true}), 'denied');
  f.advance(60001);
  assert.equal(await f.manager.refresh(A,{offerOnce:true}), 'disabled');
  assert.equal(f.calls.filter(x=>x==='prompt').length,1);
  f.grant(true);
  assert.equal(await enable(f),'registered');
  await f.manager.revoke(A);
  f.advance(60001);
  assert.equal(await f.manager.refresh(A,{offerOnce:true}),'disabled');
});
test('first offer with existing OS permission registers without prompting again', async () => {
  const f=fixture(); f.grant(true);
  assert.equal(await f.manager.refresh(A,{offerOnce:true}),'registered');
  assert.equal(f.calls.filter(x=>x==='prompt').length,0);
});
