import test from 'node:test';
import assert from 'node:assert/strict';
import {createSecureSessionStorage} from '../src/services/secureSessionStorage.mjs';
function fixture(){
 const old=new Map(),vault=new Map();let count=0;let fail=false;
 const storage=createSecureSessionStorage({legacy:{getItem:async k=>old.get(k)??null,removeItem:async k=>old.delete(k)},secure:{
  getItemAsync:async k=>vault.get(k)??null,setItemAsync:async(k,v)=>{if(fail&&k.endsWith('.manifest'))throw new Error('write failed');assert.ok(Buffer.byteLength(v)<=1800);vault.set(k,v);},
  deleteItemAsync:async k=>vault.delete(k)
 },randomGeneration:()=>String(++count).padStart(32,'0')});
 return {old,vault,storage,fail:v=>{fail=v}};
}
const k='sb-staging-auth-token';
test('large Unicode session is transferred to secure storage and removed from legacy storage',async()=>{
 const f=fixture(),session='प्रवेश🔒'.repeat(700);f.old.set(k,session);
 assert.equal(await f.storage.getItem(k),session);assert.equal(f.old.has(k),false);assert.equal(await f.storage.getItem(k),session);
});
test('failed refresh retains previous valid secure session',async()=>{
 const f=fixture();await f.storage.setItem(k,'old-secret');f.fail(true);
 await assert.rejects(f.storage.setItem(k,'new-secret'),/write failed/);
 assert.equal(await f.storage.getItem(k),'old-secret');
});
test('logout cannot resurrect legacy token after deletion; subsequent login works',async()=>{
 const f=fixture();await f.storage.setItem(k,'secret');
 f.old.set(k,'stale-secret');await f.storage.removeItem(k);f.old.set(k,'stale-secret');
 assert.equal(await f.storage.getItem(k),null);await f.storage.setItem(k,'fresh');assert.equal(await f.storage.getItem(k),'fresh');
});
test('missing secure chunk fails closed, never falls back to legacy storage',async()=>{
 const f=fixture();await f.storage.setItem(k,'secret');f.old.set(k,'stale');
 for(const key of f.vault.keys())if(!key.endsWith('.manifest'))f.vault.delete(key);
 await assert.rejects(f.storage.getItem(k),/incomplete/);
});
