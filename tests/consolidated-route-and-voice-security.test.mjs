import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import assert from 'node:assert/strict';
const read = p => readFileSync(new URL('../'+p, import.meta.url),'utf8');
const backend=read('src/services/backend.js');
const edge=read('supabase/functions/google-maps-proxy/index.ts');
test('verified one-way sharing and personal publication require the trusted server',()=>{
 for(const action of ['publish_verified_sharing_one_way','publish_verified_personal']) {
   assert.ok(backend.includes(action),action);
   assert.ok(edge.includes(action),action);
 }
});
test('voice access derives booking participants server-side; raw client table access absent',()=>{
 const sql=read('supabase/migrations/20261226153400_hotel_voice_authorized_signaling.sql');
 assert.match(sql,/private\.hotel_call_other_party/);
 assert.match(sql,/recipient:=private\.hotel_call_other_party/);
 assert.match(sql,/u<>c\.callee_id/);
 assert.match(sql,/pg_advisory_xact_lock/);
 assert.match(sql,/REVOKE ALL ON FUNCTION public\.start_hotel_voice_call/);
 assert.doesNotMatch(backend,/\.from\(['"]hotel_booking_call/);
 for(const rpc of ['start_hotel_voice_call','update_hotel_voice_call','send_hotel_voice_signal','read_hotel_voice_signals','read_hotel_voice_call','list_incoming_hotel_voice_calls']) assert.ok(backend.includes("rpc('"+rpc+"'"),rpc);
});
test('separate approved fare charts and mode-specific edit RPC retained',()=>{
 const sql=read('supabase/migrations/20261226152500_approved_mode_master_fare_chart.sql');
 assert.match(sql,/sharing_/);
 assert.match(sql,/personal_/);
 assert.match(backend,/p_personal_booking_charge/);
});
