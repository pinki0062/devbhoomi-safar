import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const sql=readFileSync(new URL('../supabase/pending/staging_booking_otp_atomic_generation.sql',import.meta.url),'utf8');
test('both OTP generators enforce ownership, 5-minute expiry and atomic resend',()=>{
  assert.equal((sql.match(/p_customer_id THEN RETURN 'forbidden'/g)||[]).length,2);
  assert.equal((sql.match(/interval '5 minutes'/g)||[]).length,2);
  assert.equal((sql.match(/WHERE o\.verified_at IS NULL AND o\.last_\w+<=ts-interval '60 seconds'/g)||[]).length,2);
  assert.match(sql,/REVOKE ALL ON FUNCTION .* FROM PUBLIC,anon,authenticated/);
  assert.match(sql,/GRANT EXECUTE ON FUNCTION .* TO service_role/);
});
test('edge uses authenticated user and service-only atomic RPC, never upserts OTP directly',()=>{
  for(const [name,rpc] of [['taxi-ride-otp','service_generate_taxi_ride_otp'],['hotel-checkin-otp','service_generate_hotel_checkin_otp']]){
    const s=readFileSync(new URL('../supabase/functions/'+name+'/index.ts',import.meta.url),'utf8');
    assert(s.includes('admin.rpc("'+rpc+'"'));
    assert.match(s,/p_customer_id:userData\.user\.id/);
    assert.match(s,/auth\.getUser\(/);
    assert.doesNotMatch(s,/\.upsert\(/);
  }
});
