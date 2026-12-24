import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const app = readFileSync(new URL('../App.js',import.meta.url),'utf8');
const screen = app.slice(app.indexOf("    if (page === 'adminMessages') {"),app.indexOf("    if (page === 'notifications') {",app.indexOf("    if (page === 'adminMessages') {")));
test('message center retains all six audiences including customers',()=>{
 for(const key of ['all_drivers','all_hotels','all_customers','driver','hotel','customer']) assert.ok(screen.includes("['"+key+"',"));
 assert.ok(screen.includes("['driver','hotel','customer'].includes(adminMessageAudience)"));
});
test('owner access, broadcast confirmation, duplicate tap protection and correct send feedback',()=>{
 assert.match(screen,/adminMenuAllowed\('adminMessages'\)/);
 assert.match(screen,/audience === 'all_customers'[\s\S]*Alert\.alert/);
 assert.match(screen,/adminMessageSendLock\.current/);
 assert.match(screen,/adminSendPartnerMessage\(audience,phone,title,body\)/);
 assert.match(screen,/count > 0/);
});
test('customer notifications surface exists',()=>{
 assert.match(app,/getMyNotifications/);
 assert.match(app,/if \(page === 'notifications'\)/);
});
