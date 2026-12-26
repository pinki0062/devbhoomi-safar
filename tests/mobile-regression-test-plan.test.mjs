import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync,readdirSync,existsSync} from 'node:fs';
import {resolve,dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
const root=fileURLToPath(new URL('../qa/mobile/keyboard/',import.meta.url));
test('all mobile keyboard panel probes are present and draft-only, not certified acceptance',()=>{
 const expected=['admin-hotel-search','admin-login','driver-registration','hotel-booking','hotel-registration','hotel-search','local-taxi','otp-challenge','parcel','parcel-small','personal-stops','public-login','sharing-search'];
 assert.deepEqual(readdirSync(root).filter(n=>n.endsWith('.yaml')).map(n=>n.slice(0,-5)).sort(),expected);
 for(const name of expected){
  const p=resolve(root,name+'.yaml'),lines=readFileSync(p,'utf8').trimEnd().split('\n');
  assert.deepEqual(lines.slice(0,2),['appId: com.devbhoomisafar.app','---']);
  const cmds=lines.slice(2).map(line=>{assert.ok(line.startsWith('- '));return JSON.parse(line.slice(2));});
  assert.ok(cmds.filter(c=>c?.inputText).length>=2,name);
  assert.ok(cmds.includes('hideKeyboard'),name);
  for(const cmd of cmds){
   if(cmd?.runFlow)assert.ok(existsSync(resolve(dirname(p),cmd.runFlow.file)));
   if(cmd?.tapOn?.text)assert.doesNotMatch(cmd.tapOn.text,/submit|verify mobile|book now|save all|admin login & verify|give missed call/i);
  }
 }
 const doc=readFileSync(new URL('../qa/mobile/README.md',import.meta.url),'utf8');
 assert.match(doc,/Do not mark closed before phone verification/);
 assert.match(doc,/physical Hindi and screen bounds must be explicitly observed/);
});

test('small Parcel uses actual in-content keyboard gesture and preserves every default Parcel text assertion',()=>{
 const cmds=name=>readFileSync(resolve(root,name+'.yaml'),'utf8').trimEnd().split('\n').slice(2).map(line=>JSON.parse(line.slice(2)));
 const base=cmds('parcel'),small=cmds('parcel-small');
 const textChecks=xs=>xs.filter(c=>c?.assertVisible?.text||c?.extendedWaitUntil?.visible?.text||c?.inputText||c==='hideKeyboard');
 assert.deepEqual(textChecks(small),textChecks(base));
 assert.ok(small.some(c=>c?.repeat?.times===12&&c.repeat.while?.notVisible?.id==='dsafar-input-receiver_name'));
 assert.ok(small.some(c=>c?.assertVisible?.id==='dsafar-input-receiver_name'));
 assert.ok(small.some(c=>c?.tapOn?.id==='dsafar-input-receiver_name'&&c.tapOn.point==='50%,5%'));
 assert.ok(small.some(c=>c?.assertVisible?.id==='dsafar-input-receiver_name'&&c.assertVisible.focused===true));
 const runner=readFileSync(new URL('../qa/mobile/run_public_keyboard.py',import.meta.url),'utf8');
 assert.match(runner,/--targeted/);
 assert.match(runner,/\['public-login'\] if a.targeted/);
 assert.match(runner,/\['parcel'\] if a.targeted/);
});
