import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync,existsSync} from 'node:fs';
const url=p=>new URL('../'+p,import.meta.url);
const read=p=>readFileSync(url(p),'utf8');
test('public Demo Mode launcher, route, component and demo-only workflow are removed; real Home navigation and languages remain',()=>{
 const app=read('App.js');
 assert.doesNotMatch(app,/DemoMode|demoMode|isDemoPage|🧪 Demo|Demo Testing Centre/);
 assert.equal(existsSync(url('src/screens/DemoMode.js')),false);
 assert.equal(existsSync(url('.github/workflows/demo-taxi-source-validation.yml')),false);
 assert.match(app,/onPress=\{\(\)=>setLang\('hi'\)\}/);
 assert.match(app,/onPress=\{\(\)=>setLang\('en'\)\}/);
 assert.match(app,/VehicleSelectionGrid/);
 assert.match(app,/getPlatformServiceSettings/);
});
test('real notification registration, notification inbox isolation and emergency user cleanup remain',()=>{
 const app=read('App.js'),alarm=read('src/services/EmergencyButton.js');
 assert.match(app,/const userId = sessionUser\?\.id;\s*pushRegistration\.setActiveUser\(userId\);\s*if \(!userId\) return undefined;/);
 assert.match(app,/if \(!userId \|\| !\['android','ios'\]\.includes\(Platform\.OS\)\) return undefined;/);
 assert.match(app,/!active \|\| !isAdminMessageResponse\(response\)/);
 assert.match(app,/pushRegistration\.setActiveUser\(null\)/);
 assert.match(app,/useLocalEmergencyAlarm\(\{ role, userId:sessionUser\?\.id, lang \}\)/);
 assert.match(alarm,/controller\.current\.stop\(\); Vibration\.cancel\(\); \}, \[userId\]\)/);
 assert.match(alarm,/Silencing does not cancel an existing SOS/);
});
