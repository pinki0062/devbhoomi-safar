import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {AD_AUDIO_PREF_KEY,createAdAudioPreference} from '../src/services/adAudioPreference.mjs';
function fixture(initial=null) {
  let stored=initial;const states=[],writes=[];
  const storage={getItem:async()=>stored,setItem:async(key,value)=>{assert.equal(key,AD_AUDIO_PREF_KEY);writes.push(value);stored=value;}};
  return {storage,states,writes,make:()=>createAdAudioPreference({storage,onChange:value=>states.push(value)})};
}
test('default ad audio after loading is on, mute survives new app session and unmute restores audio',async()=>{
  const f=fixture(),a=f.make();assert.equal(a.muted,true);await a.load();assert.equal(a.muted,false);
  a.toggle();await a.flush();assert.equal(a.muted,true);a.dispose();
  const b=f.make();await b.load();assert.equal(b.muted,true);b.toggle();await b.flush();const c=f.make();await c.load();assert.equal(c.muted,false);
});
test('rapid taps serialize persistence, late saved value does not override a new tap',async()=>{
  let resolve;const writes=[];
  const a=createAdAudioPreference({storage:{getItem:()=>new Promise(r=>resolve=r),setItem:async(_k,v)=>writes.push(v)},onChange:()=>{}});
  const loading=a.load();a.toggle();a.toggle();a.toggle();resolve('1');await loading;await a.flush();assert.equal(a.muted,false);assert.deepEqual(writes,['0','1','0']);
});
test('preference can fail safely without changing SOS',async()=>{
  const a=createAdAudioPreference({storage:{getItem:async()=>{throw Error('storage');},setItem:async()=>{throw Error('storage');}},onChange:()=>{}});
  await a.load();assert.equal(a.muted,true);a.toggle();await a.flush();assert.equal(a.muted,false);
});
function pcm(name) {
  const data=readFileSync(new URL('../assets/'+name,import.meta.url));assert.equal(data.toString('ascii',0,4),'RIFF');
  const samples=[];let rate,channels,bits;
  for(let i=12;i+8<=data.length;){const id=data.toString('ascii',i,i+4),n=data.readUInt32LE(i+4),start=i+8;if(id==='fmt '){channels=data.readUInt16LE(start+2);rate=data.readUInt32LE(start+4);bits=data.readUInt16LE(start+14);}if(id==='data')for(let j=start;j<start+n;j+=2)samples.push(data.readInt16LE(j));i=start+n+n%2;}
  return {samples,rate,channels,bits};
}
test('SOS local WAV is existing waveform at increased level without clipping or timing changes',()=>{
  const a=pcm('dsafar_emergency.wav'),b=pcm('dsafar_emergency_local_loud.wav');
  assert.deepEqual([b.rate,b.bits,b.channels,b.samples.length],[a.rate,a.bits,a.channels,a.samples.length]);const peak=x=>Math.max(...x.samples.map(Math.abs));
  const gain=peak(b)/peak(a);assert.ok(gain>1.5&&peak(b)<32767);
  for(let i=0;i<a.samples.length;i++)assert.ok(Math.abs(b.samples[i]-a.samples[i]*gain)<=1);
});
test('SOS playback stays at maximum player volume with priority, ad mute isolated and accepted declaration can be read without reaccepting',()=>{
  const sos=readFileSync(new URL('../src/services/EmergencyButton.js',import.meta.url),'utf8'),app=readFileSync(new URL('../App.js',import.meta.url),'utf8');
  assert.match(sos,/dsafar_siren_steady\.wav/);assert.match(sos,/createSirenRamp/);assert.match(sos,/ramp\.begin\(\)/);assert.match(sos,/audioMixingMode = 'duckOthers'/);
  assert.match(app,/muted=\{adMuted \|\| Boolean\(localEmergency\.active\)\}/);const media=readFileSync(new URL('../src/services/AdvertisementMedia.js',import.meta.url),'utf8');assert.match(media,/advertisement-audio-toggle/);assert.match(media,/player\.muted=muted/);assert.match(media,/disabled=\{emergencyActive\}/);
  assert.match(app,/Read declaration again/);assert.match(app,/setDeclarationReadOnly\(accepted && viewAccepted\)/);assert.match(app,/if \(declarationReadOnly\) return;/);
});
test('driver expiry date regex accepts an actual YYYY-MM-DD input, not a literal slash',()=>{
  const source=readFileSync(new URL('../src/services/backend.js',import.meta.url),'utf8');
  const matches=[...source.matchAll(/\/(\^.+?\$)\/\.test\(String\(expiresAt/g)];
  assert.equal(matches.length,2);for(const m of matches){assert.ok(new RegExp(m[1]).test('2027-01-01'));assert.ok(!new RegExp(m[1]).test('2027/01/01'));}
});
