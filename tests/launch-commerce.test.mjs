import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const sql=fs.readFileSync('supabase/migrations/20261226151600_launch_commerce_and_insurance_target.sql','utf8');
const off=fs.readFileSync('supabase/migrations/20261226151500_legacy_subscription_disabled_guard.sql','utf8');
const app=fs.readFileSync('App.js','utf8');
test('proposed insurance target never implies active cover or collects premium',()=>{
 assert.match(sql,/VALUES\(true,500000\)/);
 assert.match(sql,/'insurance_provider_configured',false,'active_coverage',false,'premium_inr',NULL/);
 assert.match(sql,/NOT public\.is_devboomi_owner\(\)/);
 assert.match(app,/Proposed cover per named passenger/);
 assert.match(app,/No active policy has been issued/);
});
test('legacy subscription entry points fail closed and driver plans stay hidden when OFF',()=>{
 assert.equal((off.match(/Partner subscription system is disabled/g)||[]).length,3);
 assert.match(app,/driverSubscriptionData\.enabled===true\?driverSubscriptionData\.plans/);
});
