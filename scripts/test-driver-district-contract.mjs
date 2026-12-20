import fs from 'node:fs';
import assert from 'node:assert/strict';

const app = fs.readFileSync('App.js', 'utf8');
const migration = fs.readFileSync('supabase/migrations/20261220143000_driver_district_selection_eligibility_v403.sql', 'utf8');
const gps = fs.readFileSync('supabase/functions/driver-gps-district/index.ts', 'utf8');
const backend = fs.readFileSync('src/services/backend.js', 'utf8');
const nacaller = fs.readFileSync('supabase/functions/nacaller-phone-verification/index.ts', 'utf8');
const supabaseClient = fs.readFileSync('src/services/supabase.js', 'utf8');
const charDhamMigration = fs.readFileSync('supabase/migrations/20261220101000_enforce_char_dham_tour_service_switch.sql', 'utf8');
assert.ok(backend.includes("replace(/[^A-Z0-9]/g, '')"), 'Backend must canonicalize registration numbers');
assert.ok(supabaseClient.includes('process.env.EXPO_PUBLIC_SUPABASE_URL') && supabaseClient.includes('process.env.EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY'), 'Testing builds must be able to target an isolated Supabase project through Expo public env vars');
assert.ok(supabaseClient.includes("process.env.EXPO_PUBLIC_APP_ENV === 'testing'") && supabaseClient.includes('https://skjrjqavyarvvqbuveyn.supabase.co') && supabaseClient.includes('Testing APK must connect only to the isolated Free Staging Supabase project.'), 'Testing APK must fail closed unless the exact Free Staging project is configured');

const requiredDriverDocs = ['license','rc','pollution','insurance','live_photo'];
assert.ok(app.includes("const requiredTypes = ['license','rc','pollution','insurance','live_photo']"), 'Driver registration must require all five verification documents');
for (const [type, label] of [['license','Driving Licence'],['rc','Vehicle RC'],['pollution','Pollution Certificate'],['insurance','Insurance'],['live_photo','Live Photo']]) {
  assert.ok(app.includes("['" + type + "','" + label + "']"), 'Driver document upload UI is missing: ' + label);
}
for (const field of ['vehicle_company','vehicle_model','registration_number','fuel_type','seats']) {
  assert.ok(app.includes(field), 'Driver registration field is missing: ' + field);
}
assert.ok(backend.includes('export async function addMyVehicle'), 'Driver vehicle validation service is missing');
assert.ok(backend.includes('export async function registerMyHotel'), 'Hotel Owner registration service is missing');
assert.ok(backend.includes('export async function addHotelRoom'), 'Hotel room management service is missing');
assert.ok(backend.includes('export async function uploadMyHotelImage'), 'Hotel photo upload service is missing');
assert.ok(backend.includes('export async function uploadMyHotelDocument'), 'Hotel document upload service is missing');
assert.ok(backend.includes('export async function getMyRoomInventory'), 'Hotel availability management service is missing');
assert.ok(backend.includes('export async function setAdminDriverStatus'), 'Admin Driver approval service is missing');
assert.ok(backend.includes('export async function setAdminHotelStatus'), 'Admin Hotel approval service is missing');
assert.ok(backend.includes('export async function setAdminPlatformService'), 'Admin service ON/OFF service is missing');
for (const feature of ['createTaxiBooking','createSharedTaxiTrip','createHotelBooking','createTourBooking','createParcelBooking','createCharDhamBooking','createComplaint']) {
  assert.ok(app.includes(feature), 'Existing Customer feature wiring is missing: ' + feature);
}
assert.ok(app.includes('getAdminLocalTaxiDispatchStats') && app.includes('getMyLocalTaxiDispatchStats'), 'Admin and Driver dispatch statistics must remain wired');

assert.ok(backend.includes('export async function getMyProfile()'), 'Saved profile reader is missing');
assert.ok(app.includes('savedProfile?.full_name'), 'Driver/Hotel registration must reuse the saved profile name');
assert.ok(app.includes('owner_phone: old.owner_phone || phoneDigits'), 'Hotel registration must reuse the signed-in mobile number');
assert.ok(app.includes("page !== 'support'"), 'Customer support profile prefill is missing');
const vehicleMigration = fs.readFileSync('supabase/migrations/20261220150000_vehicle_registration_normalization_guard.sql', 'utf8');
assert.ok(vehicleMigration.includes('vehicles_registration_number_normalized_uidx'), 'Normalized global unique vehicle registration index is missing');
assert.ok(vehicleMigration.includes('before insert or update of registration_number on public.vehicles'), 'Vehicle registration normalization trigger is missing');

const districts = ['अल्मोड़ा','बागेश्वर','चमोली','चंपावत','देहरादून','हरिद्वार','नैनीताल','पौड़ी गढ़वाल','पिथौरागढ़','रुद्रप्रयाग','टिहरी गढ़वाल','ऊधम सिंह नगर','उत्तरकाशी'];
for (const district of districts) {
  assert.ok(app.includes("'" + district + "'"), 'App district list missing: ' + district);
  assert.ok(migration.includes("('" + district + "')"), 'Database district allow-list missing: ' + district);
}
assert.ok(app.includes('पूरा उत्तराखंड चुनें (13 जिले)'), 'All-Uttarakhand selector is missing');
assert.ok(app.includes('const PAYMENT_FEATURES_ENABLED = false'), 'Payment features must remain disabled in the testing APK');
assert.ok(app.includes("!['financialManagement','paymentGateway','subscriptionPayments'].includes(k)"), 'Non-payment Admin reports must remain available in the testing APK');
assert.ok(!app.includes('assignAdminDriverServiceAreas('), 'Admin must not assign per-driver service-area restrictions');
assert.ok(!app.includes('adminAreaLimit'), 'Driver UI must not show per-driver Admin district restrictions');

function block(source, start, end) {
  const a = source.indexOf(start);
  const b = source.indexOf(end, a + start.length);
  assert.ok(a >= 0 && b > a, 'Cannot locate source block: ' + start);
  return source.slice(a, b);
}

const hotelSubmitBlock = block(app, "else if (page === 'register' && role === 'hotel')", "else if (page === 'hotelLocation' && role === 'hotel')");
for (const required of ["form.name", "form.address", "form.hotel_category", "form.owner_name", "form.owner_phone", "hasLatitude !== hasLongitude", "upsertMyProfile", "registerMyHotel"]) {
  assert.ok(hotelSubmitBlock.includes(required), 'Hotel registration validation/reuse is missing: ' + required);
}
const hotelRegistrationBlock = block(backend, 'export async function registerMyHotel(', 'export async function updateMyHotelLocation(');
for (const required of ["allowedCategories", "owner_name", "owner_phone", "approval_status: 'pending'"]) {
  assert.ok(hotelRegistrationBlock.includes(required), 'Hotel backend registration guard is missing: ' + required);
}
const roomBlock = block(backend, 'export async function addHotelRoom(', 'export async function getMyHotels(');
assert.ok(roomBlock.includes('inventory < 1') && roomBlock.includes('rate <= 0') && roomBlock.includes('active: false'), 'Hotel room inventory/rate must validate and start inactive');
const imageBlock = block(backend, 'export async function uploadMyHotelImage(', 'export async function getMyHotelImages(');
assert.ok(imageBlock.includes("from('hotel-images')") && imageBlock.includes("owner_id: user.id") && imageBlock.includes("approval_status: 'pending'"), 'Hotel images must remain private/pending and owner-scoped');
const documentBlock = block(backend, 'export async function uploadMyHotelDocument(', 'export async function getMyHotelDocuments(');
assert.ok(documentBlock.includes("from('hotel-documents')") && documentBlock.includes("owner_id: user.id") && documentBlock.includes("review_status: 'pending'"), 'Hotel documents must remain private/pending and owner-scoped');
assert.ok(backend.includes('export async function getMyHotelOwnerBookings()') && backend.includes('export async function confirmHotelOwnerBooking'), 'Hotel Owner booking management is missing');
assert.ok(backend.includes('export async function setAdminDriverStatus') && backend.includes('export async function setAdminHotelStatus'), 'Admin approval services are missing');
assert.ok(backend.includes('export async function saveAdminOperator') && backend.includes('owner_upsert_operator'), 'Owner-only Operator management service is missing');
assert.ok(backend.includes('export async function getAdminLocalTaxiDispatchStats') && backend.includes('admin_list_local_taxi_dispatch_stats'), 'Admin dispatch report RPC is missing');
assert.ok(backend.includes('export async function getMyLocalTaxiDispatchStats') && backend.includes('driver_get_my_local_taxi_dispatch_stats'), 'Driver dispatch stats RPC is missing');
assert.ok(!/parcel_(length|width|height)/i.test(app), 'Obsolete Parcel length/width/height fields must stay removed');
const listFn = block(migration, 'create or replace function public.driver_list_available_districts()', 'create or replace function public.driver_set_my_districts(');
const saveFn = block(migration, 'create or replace function public.driver_set_my_districts(', 'create or replace function public.driver_is_eligible_for_district(');
const eligibilityFn = block(migration, 'create or replace function public.driver_is_eligible_for_district(', 'create or replace function public.driver_set_online(');
const onlineFn = block(migration, 'create or replace function public.driver_set_online(', '-- Sharing pickup must resolve');
const sharingPatch = block(migration, '-- Sharing pickup must resolve', '-- The current Admin approval function');
const dollar = String.fromCharCode(36);
const sharingStart = 'v_new := ' + dollar + 'new' + dollar;
const sharingEnd = dollar + 'new' + dollar + ';';
const sharingReplacement = sharingPatch.split(sharingStart)[1] ? sharingPatch.split(sharingStart)[1].split(sharingEnd)[0] : '';
assert.ok(!listFn.includes('admin_service_areas'), 'District list must not be restricted by Admin per-driver assignments');
assert.ok(!saveFn.includes('admin_service_areas'), 'District selection must not be restricted by Admin per-driver assignments');
assert.ok(!eligibilityFn.includes('admin_service_areas'), 'District eligibility must not use Admin per-driver assignments');
assert.ok(!onlineFn.includes('admin_service_areas') && onlineFn.includes('public.service_areas'), 'Online eligibility must respect active service areas without Admin per-driver restrictions');
assert.ok(sharingReplacement.length > 0, 'Sharing pickup replacement block is missing');
assert.ok(!sharingReplacement.includes('admin_service_areas'), 'Sharing pickup must not use Admin per-driver assignments');
assert.ok(migration.includes('revoke all on function public.admin_assign_driver_service_areas(uuid,uuid[]) from public,anon,authenticated'), 'Legacy Admin per-driver assignment RPC must be disabled');
assert.ok(migration.includes('revoke all on function public.driver_list_available_service_areas() from public,anon,authenticated'), 'Legacy Driver locality-list RPC must be disabled');
assert.ok(migration.includes('revoke all on function public.driver_set_my_service_areas(uuid[]) from public,anon,authenticated'), 'Legacy Driver locality-selection RPC must be disabled');
assert.ok(migration.includes('revoke all on function public.enforce_platform_service_enabled_on_booking() from public,anon,authenticated'), 'Public execution of the service-switch trigger function must be revoked');
assert.ok(gps.includes('accuracyMeters === null'), 'GPS district verification must fail closed when accuracy is missing');
assert.ok(gps.includes('accuracyMeters > 250'), 'GPS district verification must enforce the 250m accuracy ceiling');

assert.ok(nacaller.includes('const method = "missed_call"'), 'NaCaller start must use missed-call verification only');
assert.ok(!nacaller.includes('action === "voice"'), 'NaCaller must not expose a voice-call start action');
assert.ok(nacaller.includes('Voice OTP is disabled. Use missed-call verification.'), 'NaCaller must explicitly reject the legacy voice-code check action');
assert.ok(nacaller.includes('Only missed-call verification is supported.'), 'NaCaller consume must reject non-missed-call methods');
assert.ok(app.includes('startNaCallerMissedCall') && app.includes('getNaCallerMissedCallStatus') && app.includes('completeNaCallerMissedCall'), 'App login must use the NaCaller missed-call session bridge');
assert.ok(app.includes('SMS OTP Backup'), 'SMS must remain an explicit backup, not the primary login path');
const startLoginBlock = block(app, 'const sendLoginOtp =', 'const sendSmsBackup =');
assert.ok(startLoginBlock.includes('startNaCallerMissedCall'), 'Primary login must start NaCaller missed-call verification');
assert.ok(!startLoginBlock.includes('requestOtp('), 'Primary login must not send SMS OTP');
const confirmLoginBlock = block(app, 'const confirmLoginOtp =', 'const loadCharDham =');
assert.ok(confirmLoginBlock.includes('getNaCallerMissedCallStatus') && confirmLoginBlock.includes('completeNaCallerMissedCall'), 'Missed-call login must check provider status and exchange a one-time Supabase Auth session');
assert.ok(backend.includes('supabase.auth.verifyOtp({ token_hash: tokenHash, type: \'magiclink\' })'), 'NaCaller bridge must exchange the one-time token hash for a Supabase Auth session');
assert.ok(nacaller.indexOf('const auth = await issueVerifiedPhoneLoginLink(db, phone);') < nacaller.indexOf('const { data: consumed, error: consumeError }'), 'Auth link creation must succeed before the verified challenge is consumed');

assert.ok(charDhamMigration.includes("v_service_key := 'tour_packages'"), 'Char Dham must obey the Admin Tour Packages service switch');
assert.ok(charDhamMigration.includes('enforce_char_dham_service_on_booking_insert'), 'Char Dham service-switch trigger is missing');
assert.ok(charDhamMigration.includes('revoke all on function private.enforce_platform_service_before_insert() from public, anon, authenticated'), 'Private service-switch trigger function must not be callable by clients');
console.log('Driver District, Admin restriction, GPS accuracy, service-switch security, Char Dham service gate, saved-profile reuse, global vehicle uniqueness, NaCaller missed-call-only and payment-off source contracts: PASS');
