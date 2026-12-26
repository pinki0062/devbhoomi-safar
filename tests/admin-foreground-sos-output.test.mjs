import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createAdminAlarmOutput} from '../src/services/adminAlarmOutput.mjs';
function fixture({throwOnPlay=false}={}) {
 const events=new Map();let timer,plays=0,releases=0,pauses=0,removed=0,created=0;
 const output=createAdminAlarmOutput({
   createPlayer:()=>{created++;return {addListener:(type,fn)=>{events.set(type,fn);return {remove(){events.delete(type);removed++;}}},play(){plays++;if(throwOnPlay)throw Error('speaker failed');},pause(){pauses++;},release(){releases++;}}},
   setTimer:fn=>{timer=fn;return 1;},clearTimer:()=>{timer=null;}
 });
 return {output,emit:(key,p)=>events.get(key)?.(p),timeout:()=>timer?.(),counts:()=>({plays,releases,pauses,removed,created}),listener:key=>events.get(key)};
}
test('Admin foreground pulse plays exactly once, resolves after source end, releases player',async()=>{
 const f=fixture(),p=f.output.ring();let complete=false;p.then(()=>complete=true);await Promise.resolve();assert.equal(complete,false);
 assert.equal(f.output.ring(),p);assert.equal(f.counts().plays,1);
 f.emit('playToEnd');await p;assert.deepEqual(f.counts(),{plays:1,releases:1,pauses:1,removed:2,created:1});
});
test('admin playback failure rejects and releases the player; no false pass',async()=>{
 const f=fixture(),p=f.output.ring();f.emit('statusChange',{status:'error'});await assert.rejects(p,/playback error/);assert.equal(f.counts().releases,1);
});
test('acknowledgement/logout/foreground loss clear and late callback cannot release next beep',async()=>{
 const f=fixture(),p=f.output.ring(),old=f.listener('playToEnd');f.output.clear();await assert.rejects(p,/cancelled/);
 const next=f.output.ring();old();assert.equal(f.counts().releases,1);f.emit('playToEnd');await next;assert.equal(f.counts().releases,2);
});
test('no playback completion times out safely and releases',async()=>{
 const f=fixture(),p=f.output.ring();f.timeout();await assert.rejects(p,/not confirmed/);assert.equal(f.counts().releases,1);
});
test('synchronous player errors release resources',async()=>{
 const f=fixture({throwOnPlay:true});await assert.rejects(f.output.ring(),/speaker failed/);assert.equal(f.counts().releases,1);
});
test('foreground alarm is continuous with local sound ramp; background remains a separate one-shot notification',()=>{
 const s=readFileSync(new URL('../src/services/SosAlarmDuty.js',import.meta.url),'utf8');
 assert.match(s,/createSound\(/);assert.match(s,/if\(continuous\)return/);assert.match(s,/dsafar_siren_notification\.wav/);
 assert.match(s,/player\.volume=1;player\.muted=false;player\.loop=false/);
 assert.match(s,/await output\.current\.testRing\(\)/);
 assert.match(s,/seconds:15,repeats:false,channelId:ESCALATING_TEST_CHANNEL/);
 assert.match(s,/केवल schedule होना आवाज आने की पुष्टि नहीं है/);
 assert.match(s,/हाँ, ड्यूटी शुरू करें/);
 assert.equal((s.match(/scheduleNotificationAsync\(/g)||[]).length,1);
});
