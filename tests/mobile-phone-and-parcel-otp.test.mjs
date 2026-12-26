import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('login unlocks verified session only after missed call or device-bound challenge',()=>{
 const edge=read('supabase/functions/mobile-phone-login/index.ts'),sql=read('supabase/pending/staging_mobile_phone_login.sql'),client=read('src/services/mobilePhoneLogin.js');
 assert.doesNotMatch(edge,/action==="voice"|action==="check"|method:"voice"/);
 assert.match(edge,/upstream\.verified!==true\|\|phone10\(upstream\.phone\)!==phone/);
 assert.match(edge,/service_consume_missed_call_nonce/);
 assert.match(sql,/request_nonce_hash=p_nonce_hash/);
 assert.match(sql,/u\.phone_confirmed_at IS NOT NULL/);
 assert.doesNotMatch(sql,/public\.profiles/);
 assert.match(sql,/c\.attempts>=5/);
 assert.match(sql,/c\.used_at IS NOT NULL/);
 assert.match(client,/SecureStore\.getItemAsync/);
 assert.match(client,/verifyOtp\(\{token_hash:payload\.auth\.token_hash,type:'magiclink'\}\)/);
 assert.doesNotMatch(client,/signInWithOtp/);
});
test('parcel codes are generated only by verified handover participant, never sent by driver',()=>{
 const edge=read('supabase/functions/parcel-otp/index.ts'),sql=read('supabase/pending/staging_parcel_app_otp.sql'),app=read('App.js');
 assert.doesNotMatch(edge,/TWILIO|api\.twilio|action==="send"/);
 assert.match(edge,/service_generate_parcel_handover_otp/);
 assert.match(sql,/phone_confirmed_at IS NOT NULL/);
 assert.match(sql,/b\.assigned_driver_id=p_user_id/);
 assert.match(sql,/o\.verified_at IS NULL AND o\.last_sent_at<=ts-interval '60 seconds'/);
 assert.match(app,/parcelHandover.*role==='customer'/);
 assert.doesNotMatch(app,/sendMyParcelOtp/);
});
