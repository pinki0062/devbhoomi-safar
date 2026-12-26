import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import assert from 'node:assert/strict';
const sql=readFileSync(new URL('../supabase/migrations/20261226172500_round_trip_lock_recheck.sql',import.meta.url),'utf8');
test('locked Personal round-trip recheck happens before booking, and publication locks precede row locks',()=>{
 const [book,...publishers]=sql.split('CREATE OR REPLACE FUNCTION ').slice(1);
 const locked=book.indexOf('PERFORM private.round_trip_lock');
 const requote=book.indexOf('v_quote:=public.quote_personal_round_trip_server',locked);
 const create=book.indexOf('v_id:=public.create_taxi_booking_with_quote_server_multistop');
 assert.ok(locked>=0 && requote>locked && create>requote);
 assert.match(book.slice(requote,create),/IS DISTINCT FROM v_locked_driver/);
 assert.match(book.slice(requote,create),/IS DISTINCT FROM v_locked_vehicle/);
 assert.match(book.slice(requote,create),/IS DISTINCT FROM p_expected_availability/);
 assert.match(book.slice(requote,create),/IS DISTINCT FROM p_expected_total/);
 assert.equal(publishers.length,3);
 for(const pub of publishers) {
   assert.ok(pub.indexOf('PERFORM private.round_trip_lock')>=0);
   assert.ok(pub.indexOf('PERFORM private.round_trip_lock')<pub.indexOf('FOR UPDATE'));
 }
});
