import test from 'node:test';
import assert from 'node:assert/strict';
import {createSosAlarmMonitor,SOS_ALARM_CHANNEL,SOS_ALARM_SOUND} from '../src/services/sosAlarmCore.mjs';
const flush=()=>new Promise(resolve=>setImmediate(resolve));
function fixture(){
  let time=0, count=0, error=null, reads=0,rings=0,clears=0,ringError=false;
  const states=[];
  const m=createSosAlarmMonitor({fetchSummary:async()=>{reads++;if(error)throw error;return {open:count}},ring:async()=>{rings++;if(ringError)throw Error('speaker failed')},clearAlarm:async()=>{clears++},report:s=>states.push(s),now:()=>time,setTimer:()=>1,clearTimer:()=>{}});
  return {m,states,setCount:v=>count=v,setError:e=>error=e,setRingError:e=>ringError=e,advance:ms=>time+=ms,read:()=>({reads,rings,clears})};
}
test('initial open SOS immediately rings; 15 second repeat; zero only from server clears',async()=>{
 const f=fixture();f.setCount(1);f.m.start();await flush();assert.equal(f.read().rings,1);
 f.advance(14999);f.m.tick();await flush();assert.equal(f.read().rings,1);
 f.advance(1);f.m.tick();await flush();assert.equal(f.read().rings,2);
 f.setCount(0);f.advance(15000);f.m.tick();await flush();assert.equal(f.read().rings,2);assert.equal(f.m.state().open,0);assert.equal(f.read().clears,1);
 f.m.stop();
});
test('one acknowledgement stops both independently polling monitors',async()=>{
 let count=2, time=0;const counters=[0,0];
 const make=i=>createSosAlarmMonitor({fetchSummary:async()=>({open:count}),ring:async()=>{counters[i]++},now:()=>time,setTimer:()=>1,clearTimer:()=>{}});
 const a=make(0),b=make(1);a.start();b.start();await flush();assert.deepEqual(counters,[1,1]);
 count=1;time+=15000;await Promise.all([a.refresh(),b.refresh()]);assert.deepEqual(counters,[2,2]);
 count=0;time+=15000;await Promise.all([a.refresh(),b.refresh()]);assert.deepEqual(counters,[2,2]);
 assert.equal(a.state().open,0);assert.equal(b.state().open,0);a.stop();b.stop();
});
test('unknown or forged summary never clears prior open state',async()=>{
 const f=fixture();f.setCount(2);f.m.start();await flush();
 f.setCount('0');f.advance(15000);await f.m.refresh();assert.equal(f.m.state().status,'stale');assert.equal(f.m.state().open,2);assert.equal(f.read().rings,2);
 f.setCount(0);f.setError(Error('offline'));f.advance(15000);await f.m.refresh();assert.equal(f.m.state().open,2);assert.equal(f.read().rings,3);
 f.setError(null);await f.m.refresh();assert.equal(f.m.state().open,0);f.m.stop();
});
test('permission revocation stops and clears; logout ignores delayed old results',async()=>{
 const f=fixture();f.setCount(1);f.m.start();await flush();f.setError({code:'42501'});f.advance(15000);await f.m.refresh();assert.equal(f.m.state().status,'denied');assert.equal(f.m.state().running,false);assert.equal(f.m.state().open,null);assert.equal(f.read().rings,1);
 let complete;let called=0;const m=createSosAlarmMonitor({fetchSummary:()=>new Promise(r=>complete=r),ring:async()=>{called++},setTimer:()=>1,clearTimer:()=>{}});
 m.start();await flush();m.stop();complete({open:3});await flush();assert.equal(called,0);assert.equal(m.state().open,null);
});
test('realtime hints are rate limited and cannot themselves create SOS alarm',async()=>{
 const f=fixture();f.m.start();await flush();for(let i=0;i<20;i++)await f.m.refresh({hint:true});
 assert.equal(f.read().reads,1);assert.equal(f.read().rings,0);
 f.advance(3000);f.setCount(1);await f.m.refresh({hint:true});assert.equal(f.read().reads,2);assert.equal(f.read().rings,1);f.m.stop();
});
test('speaker failure visible; never misreports successful silence',async()=>{
 const f=fixture();f.setCount(1);f.setRingError(true);f.m.start();await flush();assert.equal(f.m.state().soundError,true);assert.equal(f.m.state().open,1);
 f.setRingError(false);f.advance(15000);f.m.tick();await flush();assert.equal(f.m.state().soundError,false);f.m.stop();
});
test('dedicated channel and sound stable',()=>{assert.equal(SOS_ALARM_CHANNEL,'dsafar-sos-emergency-v1');assert.equal(SOS_ALARM_SOUND,'dsafar_emergency.wav')});
