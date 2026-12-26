import test from 'node:test';
import assert from 'node:assert/strict';
import { createLocalEmergencyAlarm } from '../src/services/localEmergencyAlarm.mjs';
function fixture({broken=false} = {}) {
  const calls=[];let fail;
  const alarm=createLocalEmergencyAlarm({ createSound: f => { fail=f; if(broken) throw Error('native unsupported');return { play:()=>calls.push('play'),stop:()=>calls.push('pause'),release:()=>calls.push('release') };}, onChange:k=>calls.push(k), onError:()=>calls.push('soundError') });
  return { alarm,calls,fail:()=>fail(Error('native error')),send:()=>calls.push('SOS') };
}
test('first tap starts local loop and opens one SOS confirmation; second tap only silences',()=>{const {alarm,calls,send}=fixture();assert.equal(alarm.press('customer',send),'started');assert.equal(alarm.press('customer',send),'stopped');assert.deepEqual(calls,['customer','play','SOS','pause','release',null]);});
test('other trip cannot create overlapping alarm',()=>{const {alarm,calls,send}=fixture();alarm.press('driver:a',send);assert.equal(alarm.press('driver:b',send),'other-active');assert.equal(calls.filter(x=>x==='SOS').length,1);alarm.stop();assert.equal(alarm.active(),null);});
test('sound failure does not block emergency confirmation and stop still works',()=>{const {alarm,calls,send}=fixture({broken:true});alarm.press('customer',send);assert.deepEqual(calls,['customer','soundError','SOS']);alarm.press('customer',send);assert.equal(alarm.active(),null);});
test('late player errors after stop do not affect the stopped or next alarm',()=>{const {alarm,calls,send,fail}=fixture();alarm.press('customer',send);alarm.stop();fail();assert.equal(calls.includes('soundError'),false);});
test('native failure releases the player; it never cancels server SOS',()=>{const {alarm,calls,send,fail}=fixture();alarm.press('customer',send);fail();assert.equal(alarm.active(),'customer');assert.deepEqual(calls,['customer','play','SOS','pause','release','soundError']);alarm.stop();assert.equal(calls.filter(x=>x==='SOS').length,1);});
