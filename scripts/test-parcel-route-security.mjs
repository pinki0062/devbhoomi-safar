import fs from "node:fs";
import assert from "node:assert/strict";

const migration = fs.readFileSync("supabase/migrations/20261218120000_parcel_personal_sharing_driver_list_v2.sql", "utf8");
const edge = fs.readFileSync("supabase/functions/parcel-otp/index.ts", "utf8");

const section = (source, start, end) => {
  const a = source.indexOf(start);
  assert.notEqual(a, -1, `Missing section: ${start}`);
  const b = source.indexOf(end, a);
  assert.notEqual(b, -1, `Missing section end: ${end}`);
  return source.slice(a, b);
};

const worklist = section(migration, "CREATE OR REPLACE FUNCTION public.driver_list_trip_parcels()", "REVOKE ALL ON FUNCTION public.driver_list_trip_parcels()");
assert.match(worklist, /assigned_route_type='personal'/);
assert.match(worklist, /assigned_route_type='sharing'/);
assert.match(worklist, /pb\.shared_trip_id/);
assert.match(worklist, /assigned_vehicle_id IS NULL OR pb\.assigned_vehicle_id=pr\.vehicle_id/);
assert.match(worklist, /assigned_vehicle_id IS NULL OR pb\.assigned_vehicle_id=st\.vehicle_id/);

const transit = section(migration, "CREATE OR REPLACE FUNCTION public.driver_set_parcel_in_transit", "REVOKE ALL ON FUNCTION public.driver_set_parcel_in_transit");
assert.match(transit, /Active assigned parcel route not found/);
assert.match(transit, /v_route_driver IS DISTINCT FROM v_driver/);
assert.match(transit, /v_row\.assigned_driver_id IS DISTINCT FROM v_route_driver/);
assert.match(transit, /v_row\.assigned_vehicle_id IS DISTINCT FROM v_route_vehicle/);
assert.match(transit, /verification_status='approved'/);
assert.match(transit, /status='in_transit'/);

const verify = section(migration, "CREATE OR REPLACE FUNCTION public.driver_verify_parcel_otp", "REVOKE ALL ON FUNCTION public.driver_verify_parcel_otp");
assert.match(verify, /assigned_route_type='personal'/);
assert.match(verify, /assigned_route_type='sharing'/);
assert.match(verify, /v_row\.assigned_vehicle_id IS DISTINCT FROM v_route_vehicle/);
assert.match(verify, /otp_expired/);
assert.match(verify, /attempt_limit/);
assert.match(verify, /delivery_proof_required/);
assert.match(verify, /delivery_signature_path/);
assert.match(verify, /bucket_id='parcel-private'/);

assert.match(edge, /assignedVehicle!==route\.vehicle_id/);
assert.match(edge, /assigned_route_type==="personal"/);
assert.match(edge, /assigned_route_type==="sharing"/);
assert.match(edge, /Only the assigned active Personal or Sharing route driver can manage this parcel/);

// One-time NaCaller registration is separate; Parcel transaction OTPs are generated in-app.
assert.match(edge, /action==="issue"/);
assert.match(edge, /booking\\.sender_user_id===authData\\.user\\.id/);
assert.match(edge, /booking\\.receiver_user_id===authData\\.user\\.id/);
assert.match(edge, /booking\\.receiver_accepted_at/);
assert.match(edge, /delivery_method:"in_app"/);
assert.match(edge, /action==="verify"/);
assert.match(edge, /authData\\.user\\.id!==assignedDriver/);
assert.doesNotMatch(edge, /TWILIO_|api\\.twilio\\.com|MessagingServiceSid/);
assert.match(edge, /expires_in_seconds:300/);
assert.match(edge, /attempts:0/);

console.log("Parcel route and in-app OTP security source-contract checks passed.");
