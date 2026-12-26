import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const backend=readFileSync('src/services/backend.js','utf8');
const app=readFileSync('App.js','utf8');
const sql=readFileSync('supabase/migrations/20261226150800_customer_parcel_booking_rpc.sql','utf8');
test('parcel writes use narrowly scoped RPC instead of revoked direct table insert',()=>{
 const body=backend.slice(backend.indexOf('export async function createParcelBooking'),backend.indexOf('export async function createComplaint'));
 assert.match(body,/rpc\('create_customer_parcel_booking'/);
 assert.doesNotMatch(body,/from\('parcel_bookings'\)\.insert/);
 assert.match(body,/0-\$\{bookingId\.replace/);
 assert.match(app,/form\.parcel_booking_id\|\|uuidFromHex/);
 assert.match(sql,/GRANT EXECUTE ON FUNCTION public\.create_customer_parcel_booking[^;]+ TO authenticated/);
 assert.doesNotMatch(sql,/GRANT\s+INSERT/i);
});
test('server parcel payload rejects unrecognized dimensions and derives coordinates only from trip',()=>{
 assert.match(sql,/jsonb_object_keys\(p_details\)/);
 assert.match(sql,/t\.pickup_latitude,t\.pickup_longitude,t\.drop_latitude,t\.drop_longitude/);
 assert.match(sql,/WHERE id=p_trip_id FOR UPDATE/);
 assert.match(sql,/replacement_vehicle_documents_are_current/);
 assert.match(sql,/customer_id=u FOR UPDATE/);
 assert.match(sql,/status='cancelled'/);
 assert.match(app,/Cancel parcel booking/);
});
