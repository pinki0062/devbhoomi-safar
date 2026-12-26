import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {sirenGain,createSirenRamp,SIREN_RAMP_MS} from '../src/services/sirenRamp.mjs';
import {createSosAlarmMonitor} from '../src/services/sosAlarmCore.mjs';
test('15-second monotonic safe app gain, never exceeds 1; ramp timer ends, playback is independent',()=>{
 assert.equal(SIREN_RAMP_MS,15000);assert.equal(sirenGain(0),.22);
 assert.equal(sirenGain(15000),1);assert.equal(sirenGain(600000),1);
 let now=0,fn,cleared=0,calls=[];
 const r=createSirenRamp({now:()=>now,setGain:g=>calls.push(g),setTimer:f=>{fn=f;return 1},clearTimer:()=>cleared++});
 r.begin();r.begin();now=5000;fn();now=10000;fn();now=15000;fn();
 assert.deepEqual(calls,[.22,.48,.74,1]);assert.equal(cleared,1);assert.ok(r.active());
 r.stop();fn();assert.equal(calls.length,4);assert.equal(r.active(),false);
});
test('local silencing does not acknowledge incident; new authoritative SOS total rearms; no false alarm from hints',async()=>{
 let summary={open:1,total:1},rings=0,clears=0,now=0;
 const m=createSosAlarmMonitor({fetchSummary:async()=>summary,now:()=>now,setTimer:()=>1,clearTimer:()=>{},ring:async()=>{rings++},clearAlarm:()=>{clears++}});
 m.start();await new Promise(r=>setImmediate(r));assert.equal(rings,1);
 assert.equal(m.silenceLocal(),true);await new Promise(r=>setImmediate(r));assert.equal(m.state().open,1);assert.equal(m.state().silenced,true);assert.equal(clears,1);
 now+=16000;await m.refresh();assert.equal(rings,1);
 summary={open:1,total:2};now+=16000;await m.refresh();assert.equal(m.state().silenced,false);assert.equal(rings,2);
 summary={open:0,total:2};await m.refresh();assert.equal(m.state().open,0);m.stop();
});
test('new WAVs are original peak-limited nonclipping samples; finite notification contains 15s ramp',()=>{
 function wave(name){let data=readFileSync(new URL('../assets/'+name,import.meta.url));let off=12,rate=0,a=[];while(off+8<=data.length){let id=data.toString('ascii',off,off+4),n=data.readUInt32LE(off+4),st=off+8;if(id==='fmt ')rate=data.readUInt32LE(st+4);if(id==='data')for(let i=st;i<st+n;i+=2)a.push(data.readInt16LE(i));off=st+n+(n%2);}return {a,rate};}
 const steady=wave('dsafar_siren_steady.wav'),notify=wave('dsafar_siren_notification.wav');
 assert.equal(steady.rate,16000);assert.equal(notify.rate,16000);
 assert.equal(steady.a.length/steady.rate,3.2);assert.equal(notify.a.length/notify.rate,19.2);
 const peak=arr=>Math.max(...arr.map(Math.abs));
 assert.ok(peak(steady.a)<24000&&peak(steady.a)>10000);
 assert.ok(peak(notify.a.slice(0,16000))<peak(notify.a.slice(15*16000,16*16000)));
 assert.ok(peak(notify.a.slice(15*16000,18*16000))<=peak(steady.a));
});
test('SOS first press sends incident without dialing; local siren loop, authorized foreground duty and separate 112 confirmation remain',()=>{
 const app=readFileSync(new URL('../App.js',import.meta.url),'utf8'),mobile=readFileSync(new URL('../src/services/EmergencyButton.js',import.meta.url),'utf8'),admin=readFileSync(new URL('../src/services/SosAlarmDuty.js',import.meta.url),'utf8');
 assert.match(app,/startCustomerEmergency = \(\) => localEmergency\.press\('customer',\(\)=>\{void sendEmergencyIncident\(\);\}\)/);
 assert.match(app,/if \(!actor\)/);assert.match(app,/emergencyRequests\.current\.has\(key\)/);assert.match(app,/const openEmergencyDialer = \(\) => Alert\.alert/);
 assert.match(mobile,/player\.loop = true/);assert.match(mobile,/ramp\.begin\(\)/);assert.match(mobile,/ramp\.stop\(\)/);
 assert.match(admin,/monitor\.current\?\.silenceLocal\(\)/);assert.match(admin,/if\(continuous\)return/);assert.match(admin,/ESCALATING_TEST_CHANNEL/);
});
