import { prepareHotelPhoto } from './hotelPhotoMedia';
import { makePhotoUploadKey, identifyPhoto } from './photoBinary.mjs';
import { identifyDocument, matchesFileSignature, decodeGeneratedPng } from './storageBinary.mjs';
import { readStorageFile } from './storageFile';
import { friendlyError } from './userFacingErrors.mjs';
import { validateRoomDraft } from './hotelRoomDetails.mjs';
// Devbhoomi Safar backend service layer.
// Configure src/services/supabase.js before using these methods.
// All writes run through the signed-in user's session and existing RLS/RPC rules.
import { supabase } from './supabase';

async function currentUser() {
  const { data, error } = await supabase.auth.getUser();
  if (error) throw error;
  if (!data.user) throw new Error('पहले मोबाइल OTP से लॉगिन करें।');
  return data.user;
}
const result = ({ data, error }) => { if (error) throw error; return data; };



export async function getAdminCustomerBookingAnalytics(from, to) {
  await currentUser();
  if (!from || !to || new Date(to) <= new Date(from)) throw new Error('रिपोर्ट की तारीख सही चुनें।');
  return result(await supabase.rpc('admin_get_customer_booking_analytics', {
    p_from: new Date(from).toISOString(), p_to: new Date(to).toISOString()
  }));
}

export async function getPlatformServiceSettings() {
  return result(await supabase.rpc('get_platform_service_settings'));
}
export async function setAdminPlatformService(serviceKey, enabled, customerMessage = '') {
  await currentUser();
  return result(await supabase.rpc('admin_set_platform_service', {
    p_service_key: serviceKey, p_enabled: !!enabled, p_customer_message: customerMessage
  }));
}


export async function getLaunchCommerceSettings() {
  await currentUser(); return result(await supabase.rpc('get_launch_commerce_settings'));
}
export async function updatePassengerInsuranceTarget(value) {
  await currentUser(); const amount=Number(value); if(!Number.isInteger(amount)||amount<1||amount>100000000)throw new Error('Valid proposed cover required');
  return result(await supabase.rpc('set_passenger_insurance_target',{p_target_inr:amount}));
}
export async function getDriverSubscriptionOverview() {
  const user = await currentUser();
  const commerce=await getLaunchCommerceSettings().catch(()=>null);
  const enabled=commerce?.subscriptions_enabled===true;
  const [plans, subscription, payments] = await Promise.all([
    enabled?supabase.from('subscription_plans').select('id,name,duration_days,price_inr').eq('active', true).order('duration_days'):Promise.resolve({data:[],error:null}),
    supabase.from('driver_subscriptions').select('*').eq('driver_id', user.id).maybeSingle(),
    supabase.from('subscription_payments').select('id,plan_id,amount_inr,status,created_at,paid_at').eq('driver_id', user.id).order('created_at', { ascending: false }).limit(20)
  ]);
  if (plans.error) throw plans.error; if (subscription.error) throw subscription.error; if (payments.error) throw payments.error;
  return { enabled, plans: plans.data || [], subscription: subscription.data || null, payments: payments.data || [] };
}
export async function requestDriverSubscription(planId) {
  await currentUser();
  return result(await supabase.rpc('driver_request_subscription', { p_plan_id: planId }));
}
export async function startAdminDriverSubscriptionTrial(driverId) {
  await currentUser();
  return result(await supabase.rpc('admin_start_driver_subscription_trial', { p_driver_id: driverId }));
}
export async function getAdminDriverSubscriptionPayments() {
  await currentUser();
  return result(await supabase.rpc('admin_list_driver_subscription_payments'));
}
export async function reviewAdminDriverSubscriptionPayment(paymentId, decision, note = '') {
  await currentUser();
  return result(await supabase.rpc('admin_review_driver_subscription_payment', { p_payment_id: paymentId, p_decision: decision, p_admin_note: note || null }));
}


export async function getAdminPartnerSubscriptionSettings() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_get_partner_subscription_settings'));
  return Array.isArray(rows) ? (rows[0] || null) : rows;
}
export async function setAdminPartnerSubscriptionEnabled(enabled) {
  await currentUser();
  if (typeof enabled !== 'boolean') throw new Error('Subscription setting must be explicitly ON or OFF.');
  return result(await supabase.rpc('admin_set_partner_subscription_enabled', { p_enabled: enabled }));
}
export async function getAdminPartnerSubscriptions() {
  await currentUser();
  return result(await supabase.rpc('admin_list_partner_subscriptions'));
}
export async function getAdminPartnerSubscriptionPlans() {
  await currentUser();
  return result(await supabase.from('partner_subscription_plans').select('*').order('partner_type').order('duration_days'));
}
export async function upsertAdminPartnerSubscriptionPlan(plan) {
  await currentUser();
  return result(await supabase.rpc('admin_upsert_partner_subscription_plan', {
    p_id: plan.id, p_partner_type: plan.partner_type, p_name: plan.name,
    p_duration_days: Number(plan.duration_days), p_price_inr: Number(plan.price_inr),
    p_trial_days: Number(plan.trial_days), p_active: plan.active === true, p_metadata: plan.metadata || {}
  }));
}
export async function startAdminPartnerSubscriptionTrial(userId, partnerType) {
  await currentUser();
  return result(await supabase.rpc('admin_start_partner_subscription_trial', { p_partner_user_id: userId, p_partner_type: partnerType }));
}
export async function activateAdminPartnerSubscription(userId, partnerType, planId, note = '') {
  await currentUser();
  return result(await supabase.rpc('admin_activate_partner_subscription', { p_partner_user_id: userId, p_partner_type: partnerType, p_plan_id: planId, p_admin_note: note || null }));
}

export async function requestOtp(phone) {
  return result(await supabase.auth.signInWithOtp({ phone }));
}
export async function verifyOtp(phone, token) {
  return result(await supabase.auth.verifyOtp({ phone, token, type: 'sms' }));
}
export async function signOut() { return result(await supabase.auth.signOut()); }

export async function upsertMyProfile(profile) {
  const user = await currentUser();
  const saved = result(await supabase.from('profiles').upsert({
    id: user.id, phone: user.phone || profile.phone || null,
    full_name: profile.full_name || null,
    preferred_language: profile.preferred_language || 'hi'
  }, { onConflict: 'id' }).select().single());
  await result(await supabase.rpc('ensure_my_customer_role'));
  return saved;
}

export async function createTaxiBooking(input) {
  await currentUser();
  if (!input.pickup || !input.drop_location || !input.scheduled_at) throw new Error('Pickup, drop और समय जरूरी हैं।');
  const scheduledAtMs = Date.parse(input.scheduled_at);
  if (!Number.isFinite(scheduledAtMs) || scheduledAtMs < Date.now() - 5 * 60 * 1000) {
    throw new Error('Taxi booking का समय वर्तमान या भविष्य का रखें।');
  }
  if (!input.vehicle_category) throw new Error('वाहन श्रेणी चुनें।');
  const { data, error } = await supabase.functions.invoke('google-maps-proxy', {
    body: {
      action: 'create_taxi_booking',
      booking_type: input.booking_type,
      vehicle_category: input.vehicle_category,
      pickup: input.pickup,
      drop: input.drop_location,
      scheduled_at: input.scheduled_at,
      pickup_place_id: input.pickup_place_id || null,
      drop_place_id: input.drop_place_id || null,
      pickup_latitude: input.pickup_latitude ?? null,
      pickup_longitude: input.pickup_longitude ?? null,
      drop_latitude: input.drop_latitude ?? null,
      drop_longitude: input.drop_longitude ?? null,
      stops: Array.isArray(input.stops) ? input.stops : [],
      language: input.language || 'hi'
    }
  });
  if (error) throw new Error(error.message || 'Server-side Google Maps route verification failed.');
  if (data?.error) throw new Error(data.error);
  if (!data?.bookingId) throw new Error('Server ने Taxi Booking ID नहीं लौटाई।');
  return data;
}
export async function getAdminTaxiRouteFares() {
  await currentUser();
  return result(await supabase.rpc('admin_list_taxi_route_fares'));
}
export async function saveAdminTaxiRouteFare({ pickupServiceAreaId, dropServiceAreaId, vehicleCategory, fixedFare, active = true }) {
  await currentUser();
  return result(await supabase.rpc('admin_save_taxi_route_fare', {
    p_pickup_service_area_id: pickupServiceAreaId, p_drop_service_area_id: dropServiceAreaId,
    p_vehicle_category: vehicleCategory, p_fixed_fare: Number(fixedFare), p_active: !!active
  }));
}

export async function getAdminPublishedDriverRoutes() {
  await currentUser();
  return result(await supabase.rpc('admin_list_published_driver_routes'));
}
export async function quoteTaxiRouteFare(pickup, dropLocation, vehicleCategory) {
  await currentUser();
  if (!pickup || !dropLocation || !vehicleCategory) throw new Error('Pickup, Drop और Vehicle जरूरी हैं।');
  return result(await supabase.rpc('quote_taxi_route_fare', {
    p_pickup: pickup, p_drop_location: dropLocation, p_vehicle_category: vehicleCategory
  }));
}

// Outstation Personal: server selects the nearest fresh, approved online driver and quotes that vehicle's terrain rate.
export async function publishMyPersonalOutstationRoute(input) {
  await currentUser();
  return result(await supabase.rpc('driver_publish_personal_outstation_route', {
    p_vehicle_id: input.vehicleId, p_pickup: input.pickup, p_drop_location: input.drop,
    p_pickup_place_id: input.pickupPlaceId, p_drop_place_id: input.dropPlaceId,
    p_pickup_latitude: Number(input.pickupLatitude), p_pickup_longitude: Number(input.pickupLongitude),
    p_drop_latitude: Number(input.dropLatitude), p_drop_longitude: Number(input.dropLongitude),
    p_departure_at: input.departureAt, p_distance_km: Number(input.distanceKm),
    p_route_duration_minutes: Number(input.routeDurationMinutes)
  }));
}
export async function getMyPersonalOutstationRoutes() {
  await currentUser();
  return result(await supabase.rpc('driver_list_my_personal_outstation_routes'));
}
export async function deactivateMyPersonalOutstationRoute(routeId) {
  await currentUser();
  return result(await supabase.rpc('driver_deactivate_personal_outstation_route', { p_route_id: routeId }));
}

export async function quoteNearestDriverTaxiFare({ latitude, longitude, dropLatitude, dropLongitude, pickup, vehicleCategory, distanceKm, scheduledAt, terrain = 'auto' }) {
  await currentUser();
  if (![latitude,longitude,dropLatitude,dropLongitude].every(value => Number.isFinite(Number(value)))) throw new Error('Pickup और Drop की सही GPS location चुनें।');
  if (!pickup || !vehicleCategory || !scheduledAt || !Number.isFinite(Number(distanceKm)) || Number(distanceKm) <= 0) throw new Error('Pickup, Drop, समय, vehicle और verified route distance जरूरी हैं।');
  return result(await supabase.rpc('customer_quote_personal_outstation_route_fare', {
    p_pickup_latitude: Number(latitude), p_pickup_longitude: Number(longitude),
    p_drop_latitude: Number(dropLatitude), p_drop_longitude: Number(dropLongitude),
    p_pickup: pickup, p_vehicle_category: vehicleCategory, p_distance_km: Number(distanceKm),
    p_scheduled_at: scheduledAt, p_terrain: terrain
  }));
}

// Local Car estimates use the nearest approved Driver's Admin RTO class.
export async function quoteLocalTaxiFareEstimate({ latitude, longitude, pickup, vehicleCategory, distanceKm, scheduledAt = new Date().toISOString() }) {
  await currentUser();
  if (['scooter','bike','auto'].includes(String(vehicleCategory || '').toLowerCase())) {
    return quoteTaxiFare({ vehicleCategory, bookingType:'local', pickup, distanceKm, scheduledAt });
  }
  if (!Number.isFinite(Number(latitude)) || !Number.isFinite(Number(longitude))) throw new Error('Local Car Fare Estimate के लिए Pickup GPS जरूरी है।');
  if (!pickup || !vehicleCategory || !Number.isFinite(Number(distanceKm)) || Number(distanceKm) <= 0) throw new Error('Pickup, vehicle और सही route distance जरूरी है।');
  return result(await supabase.rpc('customer_quote_nearest_local_taxi_driver_fare', {
    p_pickup_latitude:Number(latitude), p_pickup_longitude:Number(longitude),
    p_pickup:pickup, p_vehicle_category:String(vehicleCategory).toLowerCase()==='innova_crysta'?'suv_muv':vehicleCategory,
    p_distance_km:Number(distanceKm), p_terrain:'auto'
  }));
}

// Server-side local taxi fare estimate. Terrain and per-km rules are validated in Supabase.
export async function quoteTaxiFare({ vehicleCategory, bookingType = 'local', pickup, distanceKm, waitingMinutes = 0, scheduledAt = new Date().toISOString(), durationMinutes = 0, toll = 0, parking = 0, permit = 0 }) {
  await currentUser();
  if (!vehicleCategory) throw new Error('वाहन श्रेणी जरूरी है।');
  if (!pickup) throw new Error('Pickup locality जरूरी है।');
  if (!['local', 'outstation_personal'].includes(bookingType)) throw new Error('Taxi booking type सही नहीं है।');
  if (!Number.isFinite(Number(distanceKm)) || Number(distanceKm) <= 0) throw new Error('सही route distance जरूरी है।');
  return result(await supabase.rpc('quote_taxi_fare_for_pickup', {
    p_vehicle_category: vehicleCategory,
    p_booking_type: bookingType,
    p_pickup: pickup,
    p_distance_km: Number(distanceKm),
    p_waiting_minutes: Number(waitingMinutes || 0),
    p_scheduled_at: scheduledAt,
    p_trip_minutes: Number(durationMinutes || 0),
    p_toll: Number(toll || 0),
    p_parking: Number(parking || 0),
    p_permit: Number(permit || 0)
  }));
}

async function attachTourPackageImageUrls(rows) {
  return Promise.all((rows || []).map(async row => {
    if (!row.image_path) return row;
    const signed = await supabase.storage.from('tour-package-images').createSignedUrl(row.image_path, 15 * 60);
    return { ...row, image_url: signed.error ? null : signed.data?.signedUrl || null };
  }));
}
export async function listApprovedTourPackages() {
  const rows = result(await supabase.from('tour_packages').select('*')
    .eq('active', true).eq('approval_status', 'approved').order('created_at', { ascending: false }));
  return attachTourPackageImageUrls(rows);
}
export async function getAdminTourPackages() { await currentUser(); return attachTourPackageImageUrls(result(await supabase.rpc('admin_list_tour_packages'))); }
export async function uploadAdminTourPackageImage({ uri, fileName }) {
  const user = await currentUser();
  if (!uri) throw new Error('टूर पैकेज की फोटो चुनें।');
  const body = await readStorageFile(uri, 5 * 1024 * 1024);
  const {extension,contentType}=identifyPhoto(body);
  const path = `${user.id}/${makePhotoUploadKey()}.${extension}`;
  const uploaded = await supabase.storage.from('tour-package-images').upload(path, body, { contentType, upsert: false });
  if (uploaded.error) throw uploaded.error;
  return path;
}
export async function setAdminTourPackageImage(packageId, imagePath) {
  await currentUser();
  return result(await supabase.rpc('admin_set_tour_package_image', { p_package_id:packageId, p_image_path:imagePath }));
}

export async function saveAdminTourPackage(input) {
  await currentUser();
  const toArray = (v) => Array.isArray(v) ? v : String(v || '').split('\n').map(x => x.trim()).filter(Boolean);
  return result(await supabase.rpc('admin_save_tour_package', {
    p_package_id: input.id || null, p_title: input.title, p_description: input.description || null,
    p_adult_price: Number(input.adult_price), p_child_price: Number(input.child_price),
    p_duration_days: Number(input.duration_days), p_itinerary: toArray(input.itinerary),
    p_inclusions: toArray(input.inclusions), p_exclusions: toArray(input.exclusions)
  }));
}
export async function setAdminTourPackageStatus(id, status, active) {
  await currentUser(); return result(await supabase.rpc('admin_set_tour_package_status', { p_package_id:id, p_approval_status:status, p_active:!!active }));
}

export async function getPublishedTourismDestinations() {
  return result(await supabase.from('tourism_destinations').select('id,name,slug,mandal,district,locality,category,terrain,description,altitude_m,road_access,trek_distance_km,latitude,longitude,image_path,status').eq('status', 'published').order('mandal').order('district').order('name'));
}

export async function importAdminTourismDestinations(records) {
  const user = await currentUser();
  if (!Array.isArray(records) || records.length === 0) throw new Error('Import के लिए पर्यटन डेटा उपलब्ध नहीं है।');
  const allowedCategories = new Set(['temple','religious','lake','waterfall','trek','glacier','valley','wildlife','heritage','village','viewpoint','adventure','other']);
  const payload = records.map((item) => {
    const category = item.category === 'temple' ? 'religious' : item.category;
    if (!item.name || !item.slug || !item.district || !['garhwal','kumaon'].includes(item.mandal) || !allowedCategories.has(category) || !['plain','hilly'].includes(item.terrain)) {
      throw new Error(`पर्यटन रिकॉर्ड अमान्य है: ${item.name || item.slug || 'अज्ञात रिकॉर्ड'}`);
    }
    return {
      name: String(item.name).trim(), slug: String(item.slug).trim(), mandal: item.mandal,
      district: String(item.district).trim(), locality: item.locality || null, category,
      terrain: item.terrain, description: item.description || null,
      altitude_m: item.altitude_m == null ? null : Number(item.altitude_m),
      road_access: item.road_access || null,
      trek_distance_km: item.trek_distance_km == null ? null : Number(item.trek_distance_km),
      latitude: item.latitude == null ? null : Number(item.latitude),
      longitude: item.longitude == null ? null : Number(item.longitude),
      image_path: item.image_path || null, source_url: item.source_url || null,
      status: 'draft', created_by: user.id
    };
  });
  let inserted = 0;
  for (let offset = 0; offset < payload.length; offset += 15) {
    const batch = payload.slice(offset, offset + 15);
    const { data, error } = await supabase.from('tourism_destinations')
      .upsert(batch, { onConflict: 'district,slug', ignoreDuplicates: true })
      .select('id');
    if (error) throw error;
    inserted += (data || []).length;
  }
  return { total: payload.length, inserted, skipped: payload.length - inserted };
}

export async function getAdminTourismDestinations() {
  await currentUser();
  return result(await supabase.from('tourism_destinations').select('*').order('mandal').order('district').order('name'));
}
export async function saveAdminTourismDestination(input) {
  await currentUser();
  const payload = {
    name: String(input.name || '').trim(), slug: String(input.slug || '').trim(),
    mandal: input.mandal, district: String(input.district || '').trim(), locality: String(input.locality || '').trim() || null,
    category: input.category, terrain: input.terrain, description: String(input.description || '').trim() || null,
    altitude_m: input.altitude_m === '' || input.altitude_m == null ? null : Number(input.altitude_m),
    road_access: String(input.road_access || '').trim() || null,
    trek_distance_km: input.trek_distance_km === '' || input.trek_distance_km == null ? null : Number(input.trek_distance_km),
    source_url: String(input.source_url || '').trim() || null,
    status: input.status || 'draft'
  };
  if (!payload.name || !payload.slug || !payload.district) throw new Error('नाम, Slug और जिला जरूरी हैं।');
  const query = input.id
    ? supabase.from('tourism_destinations').update(payload).eq('id', input.id).select().single()
    : supabase.from('tourism_destinations').insert(payload).select().single();
  return result(await query);
}
export async function setAdminTourismDestinationStatus(id, status) {
  await currentUser();
  return result(await supabase.from('tourism_destinations').update({ status, updated_at: new Date().toISOString() }).eq('id', id).select().single());
}

export async function getAdminParcelBookings() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_list_parcel_bookings')) || [];
  return Promise.all(rows.map(async row => {
    const [proof, signature] = await Promise.all([
      row.delivery_proof_path ? supabase.storage.from('parcel-private').createSignedUrl(row.delivery_proof_path, 1800) : Promise.resolve({ data:null }),
      row.delivery_signature_path ? supabase.storage.from('parcel-private').createSignedUrl(row.delivery_signature_path, 1800) : Promise.resolve({ data:null })
    ]);
    return { ...row, delivery_proof_url:proof.data?.signedUrl || null, delivery_signature_url:signature.data?.signedUrl || null };
  }));
}
export async function updateAdminParcelBooking(id, status, price) {
  await currentUser(); return result(await supabase.rpc('admin_update_parcel_booking', { p_booking_id:id, p_status:status, p_quoted_price:price === '' || price == null ? null : Number(price) }));
}

export async function getAdminParcelOtpStatus() {
  await currentUser();
  return result(await supabase.rpc('admin_list_parcel_otp_status'));
}
// Char Dham uses whole-vehicle pricing, separate from legacy per-person tour packages.
export async function getCharDhamRates() {
  await currentUser();
  return result(await supabase.from('char_dham_rates').select('dham_option,vehicle_price,duration_days,active').order('dham_option'));
}
export async function createCharDhamBooking({ dhamOption, travelDate, passengerCount }) {
  await currentUser();
  if (!['one_dham','two_dham','four_dham'].includes(dhamOption)) throw new Error('चारधाम पैकेज चुनें।');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(String(travelDate || ''))) throw new Error('यात्रा तारीख YYYY-MM-DD में भरें।');
  const count = Number(passengerCount);
  if (!Number.isInteger(count) || count < 1 || count > 20) throw new Error('यात्रियों की संख्या 1 से 20 रखें।');
  return result(await supabase.rpc('create_char_dham_booking', {
    p_dham_option: dhamOption, p_travel_date: travelDate, p_passenger_count: count
  }));
}
export async function adminSetCharDhamRate({ dhamOption, vehiclePrice, durationDays, active = true }) {
  await currentUser();
  return result(await supabase.rpc('admin_set_char_dham_rate', {
    p_dham_option: dhamOption, p_vehicle_price: Number(vehiclePrice),
    p_duration_days: Number(durationDays), p_active: !!active
  }));
}
export async function getAdminEligibleCharDhamDrivers() {
  await currentUser();
  return result(await supabase.rpc('admin_list_char_dham_eligible_drivers'));
}
export async function getAdminCharDhamBookings() {
  await currentUser();
  return result(await supabase.from('char_dham_bookings').select('*').order('created_at', { ascending: false }).limit(200));
}
export async function getMyCharDhamBookings() {
  const user = await currentUser();
  return result(await supabase.from('char_dham_bookings').select('*').eq('customer_id', user.id).order('created_at', { ascending: false }));
}
export async function getDriverCharDhamBookings() {
  const user = await currentUser();
  return result(await supabase.from('char_dham_bookings').select('*').eq('assigned_driver_id', user.id).order('travel_date'));
}
export async function adminAssignCharDhamDriver({ bookingId, driverId, vehicleId }) {
  await currentUser();
  return result(await supabase.rpc('admin_assign_char_dham_driver', {
    p_booking_id: bookingId, p_driver_id: driverId, p_vehicle_id: vehicleId
  }));
}

export async function createTourBooking({ packageId, travelDate, adults = 1, children = 0, paymentMethod = 'pay_at_hotel' }) {
  await currentUser();
  return result(await supabase.rpc('create_tour_booking', {
    p_package_id: packageId, p_travel_date: travelDate,
    p_adults: adults, p_children: children, p_payment_method: paymentMethod
  }));
}
export async function createHotelBooking({ hotelId, checkIn, checkOut, guests, paymentMethod, items }) {
  await currentUser();
  // Keep the existing multi-room hotel booking RPC; do not write inventory directly from the app.
  return result(await supabase.rpc('create_hotel_booking', {
    p_hotel_id: hotelId, p_check_in: checkIn, p_check_out: checkOut,
    p_guests: guests, p_payment_method: paymentMethod, p_items: items
  }));
}
export async function cancelHotelBooking(groupId) {
  await currentUser();
  return result(await supabase.rpc('cancel_hotel_booking', { p_group_id: groupId }));
}
export async function createParcelBooking({ bookingId, pickup, drop_location, parcel_details, parcel_photo_uri, shared_trip_id }) {
  const user = await currentUser();
  if(!bookingId||!shared_trip_id)throw new Error('Selected trip and unique parcel request required.');
  let photoPath = null;
  if (parcel_photo_uri) {
    const body=await readStorageFile(parcel_photo_uri,5 * 1024 * 1024);
    const {extension,contentType}=identifyPhoto(body);
    // Staging private-bucket RLS accepts a numeric prefix for customer photos.
    // Immutable booking-specific key lets an interrupted request resume without duplicates.
    const path=`${user.id}/0-${bookingId.replace(/-/g,'')}.${extension}`;
    const bucket=supabase.storage.from('parcel-private');
    const uploaded=await bucket.upload(path,body,{contentType,upsert:false});
    if(uploaded.error){
      const duplicate=String(uploaded.error.statusCode)==='409'||Number(uploaded.error.status)===409||/already exists|duplicate/i.test(String(uploaded.error.message));
      if(!duplicate)throw uploaded.error;
      const existing=await bucket.createSignedUrl(path,60);
      if(existing.error||!existing.data?.signedUrl)throw uploaded.error;
    }
    photoPath=path;
  }
  return result(await supabase.rpc('create_customer_parcel_booking',{
    p_booking_id:bookingId,p_trip_id:shared_trip_id,p_pickup:pickup,p_drop:drop_location,p_details:parcel_details,p_photo_path:photoPath
  }));
}
export async function cancelPendingParcelBooking(bookingId) {
  await currentUser();
  if(!bookingId)throw new Error('Parcel booking required.');
  return result(await supabase.rpc('customer_cancel_pending_parcel',{p_booking_id:bookingId}));
}

export async function createComplaint({ subject, description, relatedBookingId = null }) {
  const user = await currentUser();
  const cleanSubject = String(subject || '').trim();
  const cleanDescription = String(description || '').trim();
  if (!cleanSubject || cleanSubject.length > 160) throw new Error('शिकायत का विषय 1 से 160 अक्षरों के बीच होना चाहिए।');
  if (!cleanDescription || cleanDescription.length > 4000) throw new Error('शिकायत का विवरण 1 से 4000 अक्षरों के बीच होना चाहिए।');
  return result(await supabase.from('complaints').insert({
    submitted_by: user.id, subject: cleanSubject, description: cleanDescription,
    status: 'pending', assigned_to: null, related_booking_id: relatedBookingId
  }).select().single());
}
async function resolveSharingPickupArea(input) {
  let pickupServiceAreaId = input.pickupServiceAreaId || null;
  if (!pickupServiceAreaId) {
    const area = input.pickupArea || {};
    if (!area.locality || !area.district) {
      throw new Error('Map से Pickup का Admin Service Area verify नहीं हुआ। कृपया Pickup location दोबारा चुनें।');
    }
    const resolvedArea = result(await supabase.from('service_areas')
      .select('id,area_type')
      .eq('active', true)
      .eq('district', area.district)
      .eq('locality', area.locality)
      .maybeSingle());
    if (!resolvedArea?.id || !['hilly','plain'].includes(String(resolvedArea.area_type || '').toLowerCase())) {
      throw new Error('इस Pickup Locality का Hilly/Plain Service Area Admin सूची में नहीं मिला।');
    }
    pickupServiceAreaId = resolvedArea.id;
  }
  return pickupServiceAreaId;
}
export async function createSharedTaxiTrip(input) {
  await currentUser();
  const pickupServiceAreaId = await resolveSharingPickupArea(input);
  return result(await supabase.rpc('create_sharing_trip_from_approved_seat_layout', {
    p_vehicle_id: input.vehicleId, p_pickup: input.pickup,
    p_drop_location: input.dropLocation, p_departure_at: input.departureAt,
    p_total_seats: input.totalSeats, p_distance_km: input.distanceKm,
    p_pickup_latitude: input.pickup_latitude ?? null, p_pickup_longitude: input.pickup_longitude ?? null,
    p_drop_latitude: input.drop_latitude ?? null, p_drop_longitude: input.drop_longitude ?? null,
    p_pickup_place_id: input.pickup_place_id || null, p_drop_place_id: input.drop_place_id || null,
    p_pickup_service_area_id: pickupServiceAreaId
  }));
}
// Both directional departures are published in one database transaction.
export async function createSharedTaxiRoundTrip(input, returning) {
  await currentUser();
  const {data,error}=await supabase.functions.invoke('google-maps-proxy',{body:{
    action:'publish_sharing_round_trip',vehicle_id:input.vehicleId,pickup:input.pickup,drop:input.dropLocation,
    scheduled_at:input.departureAt,return_at:returning.departureAt,total_seats:input.totalSeats,
    pickup_latitude:input.pickup_latitude,pickup_longitude:input.pickup_longitude,drop_latitude:input.drop_latitude,drop_longitude:input.drop_longitude,
    pickup_place_id:input.pickup_place_id,drop_place_id:input.drop_place_id,language:input.language||'hi'
  }});
  if(error||data?.error||!data?.outbound_trip_id||!data?.return_trip_id) throw new Error(data?.error||error?.message||'Round-trip publication failed.');
  return data;
}
export async function quotePersonalRoundTrip(input) {
  await currentUser();
  const {data,error}=await supabase.functions.invoke('google-maps-proxy',{body:{...input,action:'quote_personal_round_trip'}});
  if(error||data?.error||!data?.round_trip||!data?.availability_id) throw new Error(data?.error||error?.message||'Round-trip fare unavailable.');
  return data;
}
export async function bookPersonalRoundTrip(input,quote) {
  await currentUser();
  const {data,error}=await supabase.functions.invoke('google-maps-proxy',{body:{...input,action:'book_personal_round_trip',expected_availability:quote.availability_id,expected_total:Number(quote.total_fare)}});
  if(error||data?.error||!data?.bookingId||!data?.fareQuote?.round_trip) throw new Error(data?.error||error?.message||'Round-trip booking failed.');
  return data;
}
export async function getAvailableSharingRoundTrips() {
  await currentUser();
  return result(await supabase.rpc('list_available_sharing_round_trips'));
}
export async function bookSharingRoundTrip(outboundId,returnId,outboundSeats,returnSeats,passengers,pickupOption='self',address=null,distance=null) {
  await currentUser();
  if (!Array.isArray(outboundSeats)||!Array.isArray(returnSeats)||!outboundSeats.length||outboundSeats.length!==returnSeats.length) throw new Error('Select equal seat counts in both directions.');
  return result(await supabase.rpc('book_sharing_round_trip',{
    p_outbound_id:outboundId,p_return_id:returnId,p_outbound_seats:outboundSeats,p_return_seats:returnSeats,
    p_passengers:passengers,p_pickup_option:pickupOption,p_home_pickup_address:address,p_home_pickup_distance:distance
  }));
}
export async function bookSharingSeats(tripId, seats, pickupOption = 'self', homePickupAddress = null) {
  await currentUser();
  return result(await supabase.rpc('book_sharing_seats', { p_trip_id: tripId, p_seats: seats, p_pickup_option: pickupOption, p_home_pickup_address: homePickupAddress }));
}
export async function bookSharingSeatNumbers(tripId, seatCodes, pickupOption = 'self', homePickupAddress = null) {
  await currentUser();
  const normalized = Array.isArray(seatCodes) ? seatCodes.map(code => String(code).trim()).filter(Boolean) : [];
  if (!normalized.length) throw new Error('कम-से-कम एक सीट चुनें।');
  if (new Set(normalized).size !== normalized.length) throw new Error('एक ही सीट दो बार चुनी गई है।');
  return result(await supabase.rpc('book_sharing_seat_numbers', { p_trip_id: tripId, p_seat_codes: normalized, p_pickup_option: pickupOption, p_home_pickup_address: homePickupAddress }));
}
export async function bookSharingSeatNumbersWithPassengers(tripId, seatCodes, passengers, pickupOption = 'self', homePickupAddress = null, homePickupDistanceKm = null) {
  await currentUser();
  const normalizedSeats = Array.isArray(seatCodes) ? seatCodes.map(code => String(code).trim()).filter(Boolean) : [];
  if (!normalizedSeats.length || new Set(normalizedSeats).size !== normalizedSeats.length) throw new Error('सही और अलग-अलग सीटें चुनें।');
  if (!Array.isArray(passengers) || passengers.length !== normalizedSeats.length) throw new Error('हर चुनी हुई सीट के लिए यात्री का विवरण भरें।');
  const normalizedPassengers = passengers.map(passenger => ({
    seat_code: String(passenger.seat_code || '').trim(),
    full_name: String(passenger.full_name || '').trim(),
    age: Number(passenger.age),
    gender: String(passenger.gender || ''),
    phone: String(passenger.phone || '').replace(/[^0-9]/g, ''),
    insurance_consent: passenger.insurance_consent === true
  }));
  const distance = homePickupDistanceKm == null ? null : Number(homePickupDistanceKm);
  if (pickupOption === 'home' && (!Number.isFinite(distance) || distance <= 0 || distance > 100)) throw new Error('Home Pickup की सही दूरी जरूरी है।');
  if (pickupOption !== 'home' && distance !== null) throw new Error('Self Pickup में Home Pickup दूरी नहीं भेजी जा सकती।');
  return result(await supabase.rpc('book_sharing_seat_numbers_with_passengers', {
    p_trip_id: tripId, p_seat_codes: normalizedSeats, p_passengers: normalizedPassengers,
    p_pickup_option: pickupOption, p_home_pickup_address: homePickupAddress,
    p_home_pickup_distance_km: distance
  }));
}
export async function getMySharingHomePickupAdvances() {
  await currentUser();
  return result(await supabase.rpc('driver_list_sharing_home_pickup_advances'));
}
export async function getMyPendingHomePickupRequests() {
  await currentUser();
  return result(await supabase.rpc('driver_list_pending_home_pickups'));
}
export async function decideMySharingHomePickup(bookingId, accept) {
  await currentUser();
  return result(await supabase.rpc('driver_decide_sharing_home_pickup', { p_booking_id: bookingId, p_accept: Boolean(accept) }));
}
export async function setMySharingHomePickupDistance(bookingId, oneWayDistanceKm) {
  await currentUser();
  return result(await supabase.rpc('customer_set_sharing_home_pickup_distance', { p_booking_id: bookingId, p_one_way_distance_km: Number(oneWayDistanceKm) }));
}
export async function confirmSharingHomePickupAdvance(bookingId, paymentMode = 'cash') {
  await currentUser();
  return result(await supabase.rpc('driver_confirm_sharing_home_pickup_advance', { p_booking_id: bookingId, p_payment_mode: paymentMode }));
}
export async function cancelSharingBooking(bookingId) {
  await currentUser();
  return result(await supabase.rpc('cancel_sharing_booking', { p_booking_id: bookingId }));
}
export async function getMySharingBookings() {
  await currentUser();
  return result(await supabase.rpc('get_my_sharing_bookings'));
}
export async function getMySharingPassengerInsurance() {
  await currentUser();
  return result(await supabase.rpc('get_my_sharing_passenger_insurance'));
}
export async function getMySharingTrips() {
  await currentUser();
  const trips = result(await supabase.rpc('driver_list_my_sharing_trips'));
  // Keep existing driver list available if the optional round-trip migration is not installed.
  const {data: links, error} = await supabase.rpc('list_my_sharing_round_trip_links');
  if (error) return trips;
  return (trips || []).map(trip => {
    const link = (links || []).find(x => x.outbound_trip_id === trip.trip_id || x.return_trip_id === trip.trip_id);
    return link ? {...trip, round_trip_link: link, round_trip_leg: link.outbound_trip_id === trip.trip_id ? 'outbound' : 'return'} : trip;
  });
}
export async function getMyPendingSharingRequests() {
  await currentUser();
  return result(await supabase.rpc('driver_list_pending_sharing_bookings'));
}
export async function reviewMySharingBooking(bookingId, accept) {
  await currentUser();
  if (!bookingId) throw new Error('Sharing booking ID जरूरी है।');
  return result(await supabase.rpc('driver_review_sharing_booking', { p_booking_id: bookingId, p_accept: !!accept }));
}
export async function updateMySharingTripStatus(tripId, status) {
  await currentUser();
  if (status === 'cancelled') throw new Error('Driver cancellation के लिए Emergency reason और penalty flow जरूरी है।');
  return result(await supabase.rpc('driver_update_sharing_trip_status', { p_trip_id: tripId, p_new_status: status }));
}
export async function markMySharingDriverArrived(tripId) {
  await currentUser();
  return result(await supabase.rpc('driver_mark_shared_taxi_arrived', { p_trip_id: tripId }));
}
export async function cancelMySharingTripEmergency(tripId, emergencyReason) {
  await currentUser();
  if (!tripId || !String(emergencyReason || '').trim()) throw new Error('Emergency reason जरूरी है।');
  return result(await supabase.rpc('driver_cancel_sharing_trip_emergency', { p_trip_id: tripId, p_emergency_reason: String(emergencyReason).trim() }));
}
export async function getAdminPaymentGatewaySettings() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_get_payment_gateway_settings'));
  return rows?.[0] || null;
}
export async function saveAdminPaymentGatewaySettings(input) {
  await currentUser();
  return result(await supabase.rpc('admin_save_payment_gateway_settings', {
    p_provider: input.provider, p_environment: input.environment,
    p_connection_status: input.connection_status, p_merchant_id: input.merchant_id || null,
    p_key_id: input.key_id || null, p_collect_security_deposits: false,
    p_driver_deposit_enabled: false,
    p_hotel_owner_deposit_enabled: false,
    p_vehicle_owner_deposit_enabled: false, p_notes: input.notes || null
  }));
}
export async function getAdminSecurityDepositSettings() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_get_security_deposit_settings'));
  return rows?.[0] || null;
}
export async function saveAdminSecurityDepositSettings({ enabled, driverAmount, hotelAmount, vehicleOwnerAmount = 0 }) {
  await currentUser();
  if (typeof enabled !== 'boolean' || ![driverAmount, hotelAmount, vehicleOwnerAmount].every(value => Number.isFinite(Number(value)) && Number(value) >= 0)) {
    throw new Error('Security Money settings सही भरें।');
  }
  return result(await supabase.rpc('admin_set_security_deposit_settings', {
    p_enabled: enabled,
    p_driver_amount: Number(driverAmount),
    p_hotel_owner_amount: Number(hotelAmount),
    p_vehicle_owner_amount: Number(vehicleOwnerAmount)
  }));
}
export async function getAdminPaymentTransactions({ limit = 100, offset = 0 } = {}) {
  await currentUser();
  return result(await supabase.rpc('admin_list_payment_transactions', { p_limit: limit, p_offset: offset }));
}

export async function getAdminPartnerFinancialSummary() {
  await currentUser();
  return result(await supabase.rpc('admin_get_partner_financial_summary'));
}
export async function getAdminPartnerFinancialLedger({ partnerType = null, userId = null, limit = 200, offset = 0 } = {}) {
  await currentUser();
  return result(await supabase.rpc('admin_get_partner_financial_ledger', { p_partner_type: partnerType, p_user_id: userId, p_limit: limit, p_offset: offset }));
}
export async function applyAdminPartnerPenalty({ userId, partnerType, amount, reason, referenceId = null }) {
  await currentUser();
  return result(await supabase.rpc('admin_apply_partner_penalty', { p_user_id: userId, p_partner_type: partnerType, p_amount: Number(amount), p_reason: reason, p_reference_id: referenceId }));
}
export async function applyPartnerPenaltyToPayout({ userId, partnerType, payoutReference, grossPayout }) {
  await currentUser();
  return result(await supabase.rpc('apply_partner_penalty_to_payout', { p_user_id: userId, p_partner_type: partnerType, p_payout_reference: payoutReference, p_gross_payout: Number(grossPayout) }));
}
export async function getMyPartnerFinancialHistory(limit = 100) {
  await currentUser();
  return result(await supabase.rpc('get_my_partner_financial_history', { p_limit: limit }));
}
export async function getMyPartnerDeclarationStatus() {
  await currentUser();
  return result(await supabase.rpc('get_my_partner_declaration_status'));
}
export async function acceptMyPartnerDeclaration(partnerType, language, version) {
  await currentUser();
  return result(await supabase.rpc('accept_partner_self_declaration', { p_partner_type: partnerType, p_language: language, p_version: version }));
}
export async function getPartnerDeclarationDocument(partnerType) {
  await currentUser();
  return result(await supabase.from('partner_declaration_documents').select('*').eq('partner_type', partnerType).eq('active', true).single());
}

export async function getAdminPartnerRuleDocuments() {
  await currentUser();
  return result(await supabase.rpc('owner_list_partner_declaration_documents'));
}

export async function saveAdminPartnerRuleDocument({ partnerType, version, titleHi, bodyHi, titleEn, bodyEn, active = false }) {
  await currentUser();
  if (!partnerType || !version || !String(titleHi || '').trim() || !String(bodyHi || '').trim() || !String(titleEn || '').trim() || !String(bodyEn || '').trim()) {
    throw new Error('Hindi और English दोनों में Version, Title और पूरा नियम जरूरी है।');
  }
  return result(await supabase.rpc('owner_save_partner_declaration_document', {
    p_partner_type: partnerType,
    p_version: String(version).trim(),
    p_title_hi: String(titleHi).trim(),
    p_body_hi: String(bodyHi),
    p_title_en: String(titleEn).trim(),
    p_body_en: String(bodyEn),
    p_active: active === true
  }));
}
export async function registerMyVehicleOwner(fullName) {
  const user = await currentUser();
  if (!String(fullName || '').trim()) throw new Error('वाहन मालिक का नाम जरूरी है।');
  const existing = result(await supabase.from('vehicle_owner_profiles').select('*').eq('user_id', user.id).maybeSingle());
  if (existing) return existing;
  return result(await supabase.from('vehicle_owner_profiles').insert({ user_id: user.id, full_name: String(fullName).trim(), phone: user.phone || null }).select().single());
}
export async function getMyTaxiBookings() {
  const user = await currentUser();
  return result(await supabase.from('bookings').select('*').eq('customer_id', user.id).order('created_at', { ascending: false }));
}

export async function cancelMyTaxiBooking(bookingId) {
  await currentUser();
  if (!bookingId) throw new Error('टैक्सी बुकिंग ID जरूरी है।');
  return result(await supabase.rpc('customer_cancel_taxi_booking', { p_booking_id: bookingId }));
}
export async function getMyHotelBookings() {
  const user = await currentUser();
  return result(await supabase.from('hotel_booking_groups').select('*,hotel_booking_items(*),hotels(id,name,owner_id)')
    .eq('customer_id', user.id).order('created_at', { ascending: false }));
}
export async function getMyTourBookings() {
  const user = await currentUser();
  return result(await supabase.from('tour_bookings').select('*').eq('customer_id', user.id).order('created_at', { ascending: false }));
}
export async function getMyParcelBookings() {
  const user = await currentUser();
  const rows = result(await supabase.from('parcel_bookings').select('*').eq('customer_id', user.id).order('created_at', { ascending: false })) || [];
  return Promise.all(rows.map(async row => {
    const [proof, signature] = await Promise.all([
      row.delivery_proof_path ? supabase.storage.from('parcel-private').createSignedUrl(row.delivery_proof_path, 1800) : Promise.resolve({ data:null }),
      row.delivery_signature_path ? supabase.storage.from('parcel-private').createSignedUrl(row.delivery_signature_path, 1800) : Promise.resolve({ data:null })
    ]);
    return { ...row, delivery_proof_url:proof.data?.signedUrl || null, delivery_signature_url:signature.data?.signedUrl || null };
  }));
}
export async function getMyTripParcels() { await currentUser(); return result(await supabase.rpc('driver_list_trip_parcels')); }
export async function setMyParcelInTransit(bookingId) { await currentUser(); return result(await supabase.rpc('driver_set_parcel_in_transit', { p_booking_id: bookingId })); }
export async function listMyParcelHandoverCodes() {
  await currentUser();
  return result(await supabase.rpc('list_my_parcel_handover_codes'));
}
export async function generateParcelHandoverOtp(bookingId, challengeType) {
  await currentUser();
  const response=await supabase.functions.invoke('parcel-otp',{body:{action:'generate',booking_id:bookingId,challenge_type:challengeType}});
  if(response.error){
    let info;try{info=await response.error.context?.json()}catch{}
    throw new Error(info?.error||'पार्सल OTP अभी उपलब्ध नहीं है।');
  }
  if(response.data?.generated!==true||!/^\d{6}$/.test(response.data.otp))throw new Error('पार्सल OTP बनाने की पुष्टि नहीं हुई।');
  return response.data;
}
async function uploadParcelDriverProof(userId, bookingId, uri, label) {
  if (!uri) throw new Error('डिलीवरी फोटो और Receiver Signature दोनों जरूरी हैं।');
  const body=await readStorageFile(uri,5 * 1024 * 1024);
  const {extension,contentType}=identifyPhoto(body);
  const path=`${userId}/parcel-${label}-${bookingId}-${makePhotoUploadKey()}.${extension}`;
  const uploaded = await supabase.storage.from('parcel-private').upload(path, body, { contentType, upsert: false });
  if (uploaded.error) throw uploaded.error;
  return path;
}
export async function verifyMyParcelOtp(bookingId, challengeType, otp, proofUri, signatureUri) {
  const user = await currentUser();
  let proofPath = null, signaturePath = null, verificationStarted=false, rejected=false;
  try {
    if (!/^\d{6}$/.test(String(otp||''))) throw new Error('छह अंकों का पार्सल OTP लिखें।');
    if (challengeType === 'delivery') {
      proofPath = await uploadParcelDriverProof(user.id, bookingId, proofUri, 'delivery');
      signaturePath = await uploadParcelDriverProof(user.id, bookingId, signatureUri, 'signature');
    }
    verificationStarted=true;
    const response = await supabase.functions.invoke('parcel-otp', { body: {
      action: 'verify', booking_id: bookingId, challenge_type: challengeType, otp,
      delivery_proof_path: proofPath, signature_path: signaturePath
    }});
    if (response.error) {
      const status=response.error.context?.status;
      rejected=Number.isInteger(status)&&status>=400&&status<500;
      let detail;try{detail=await response.error.context?.json()}catch{}
      throw new Error(rejected?(detail?.error||'पार्सल OTP सत्यापित नहीं हुआ।'):'सर्वर से पुष्टि नहीं मिली। दोबारा कोशिश करने से पहले पार्सल की स्थिति ताज़ा करें।');
    }
    if (response.data?.error) { rejected=true; throw new Error(response.data.error); }
    if (challengeType === 'pickup' && response.data?.parcel_status !== 'picked_up') throw new Error('Pickup OTP verification was not confirmed.');
    if (challengeType === 'delivery' && response.data?.parcel_status !== 'delivered') throw new Error('Delivery OTP verification was not confirmed.');
    return response.data;
  } catch (error) {
    const paths = [proofPath, signaturePath].filter(Boolean);
    // Do not delete proof after an ambiguous network failure: verification may have committed.
    if (paths.length && (!verificationStarted || rejected)) await supabase.storage.from('parcel-private').remove(paths);
    throw error;
  }
}
export async function getAvailableHotels() {
  // Never fetch owner contact, owner identity or registration number into the
  // public customer listing. Contact details require a separate confirmed-booking RPC.
  const hotels = result(await supabase.from('hotels')
    .select('id,name,address,description,category,facilities,amenities,latitude,longitude,place_id,approval_status,created_at,hotel_rooms(id,hotel_id,room_type,total_inventory,price_per_night,active,max_adults,max_children,bed_type,air_conditioned,attached_bathroom,hot_water,gst_included,extra_bed_charge,room_facilities,archived_at),hotel_images(id,hotel_id,room_id,storage_path,image_type,is_cover,approval_status,created_at)')
    .eq('approval_status', 'approved')
    .order('created_at', { ascending: false }));

  // Hotel photos stay in a private bucket. Only approved photos of approved
  // hotels receive short-lived signed URLs for customer display.
  return Promise.all((hotels || []).map(async hotel => {
    const approvedImages = (hotel.hotel_images || [])
      .filter(image => image.approval_status === 'approved')
      .sort((a, b) => Number(Boolean(b.is_cover)) - Number(Boolean(a.is_cover)));
    const imagesWithUrls = await Promise.all(approvedImages.map(async image => {
      const { data, error } = await supabase.storage
        .from('hotel-images')
        .createSignedUrl(image.storage_path, 60 * 60);
      return { ...image, image_url: error ? null : (data?.signedUrl || null) };
    }));
    const visibleImages = imagesWithUrls.filter(image => image.image_url);
    return {
      ...hotel,
      hotel_images: visibleImages.map(({ id, hotel_id, room_id, image_type, is_cover, approval_status, created_at, image_url }) => ({ id, hotel_id, room_id, image_type, is_cover, approval_status, created_at, image_url })),
      cover_image_url: visibleImages.find(image => !image.room_id && image.is_cover)?.image_url || visibleImages.find(image => !image.room_id)?.image_url || null
    };
  }));
}
export async function getAvailableSharedTrips() {
  await currentUser();
  return result(await supabase.rpc('customer_list_available_sharing_trips'));
}

// Returns only Admin-approved physical seats from the immutable trip inventory snapshot.
// The RPC is intentionally required; the app never invents seat positions from passenger capacity.
export async function getSharingTripSeatMap(tripId) {
  await currentUser();
  if (!tripId) throw new Error('Sharing Trip ID जरूरी है।');
  return result(await supabase.rpc('customer_get_sharing_trip_seat_map', { p_trip_id: tripId }));
}

export async function getAdminVehiclesForSeatLayout() {
  await currentUser();
  return result(await supabase.rpc('admin_list_vehicles_for_seat_layout'));
}

export async function saveAdminVehicleSeatLayout(vehicleId, seats) {
  await currentUser();
  if (!vehicleId || !Array.isArray(seats) || !seats.length) throw new Error('Vehicle और वास्तविक passenger seat layout जरूरी है।');
  return result(await supabase.rpc('admin_save_vehicle_seat_layout', { p_vehicle_id: vehicleId, p_seats: seats }));
}


// DRIVER: self-registration and vehicle records. Service-area IDs are intentionally left empty until the driver area-picker is implemented; never write free-text names into the UUID[] column.
export async function registerMyDriverProfile({ serviceAreas = [] }) {
  const user = await currentUser();
  const existing = result(await supabase.from('driver_profiles').select('*').eq('user_id', user.id).maybeSingle());
  if (existing) return existing;
  return result(await supabase.from('driver_profiles').insert({
    user_id: user.id, verification_status: 'pending', service_areas: [], online: false
  }).select().single());
}
export async function addMyVehicle({ category, company, model, make_model, registration_number, seats, fuel_type, facilities = [], ownerIsSelf = true }) {
  const user = await currentUser();
  const profile = result(await supabase.from('driver_profiles').select('user_id').eq('user_id', user.id).maybeSingle());
  if (!profile) throw new Error('पहले Driver Registration पूरा करें, फिर Vehicle जोड़ें।');
  const normalizedCategory = String(category || '').trim().toLowerCase();
  const normalizedRegistration = String(registration_number || '').toUpperCase().replace(/\s+/g, '');
  const normalizedSeats = Number(seats);
  if (!['scooter','bike','auto','max_bolero','sedan','suv_muv','seven_seater','tempo_traveller'].includes(normalizedCategory)) throw new Error('सही Vehicle Category चुनें।');
  if (!/^[A-Z0-9]{6,12}$/.test(normalizedRegistration)) throw new Error('Vehicle Registration Number सही भरें।');
  if (!Number.isInteger(normalizedSeats) || normalizedSeats < 1 || normalizedSeats > 20) throw new Error('Seats 1 से 20 के बीच पूरी संख्या होनी चाहिए।');
  if (!String(company || '').trim() || !String(model || make_model || '').trim()) throw new Error('Vehicle Company और Model जरूरी हैं।');
  if (!['petrol','diesel','electric'].includes(fuel_type)) throw new Error('Fuel Type चुनें।');
  return result(await supabase.from('vehicles').insert({
    driver_id: user.id, category: normalizedCategory, make_model: String(model || make_model || '').trim() || null,
    registration_number: normalizedRegistration, seats: normalizedSeats, fuel_type,
    company: String(company || '').trim(), model: String(model || make_model || '').trim(),
    facilities: Array.isArray(facilities) ? facilities.map(x=>String(x).trim()).filter(Boolean) : [], owner_id: ownerIsSelf ? user.id : null, active: false, verification_status: 'pending'
  }).select().single());
}
export async function getDriverAvailableServiceAreas() {
  await currentUser();
  return result(await supabase.rpc('driver_list_available_service_areas'));
}
export async function setMyDriverServiceAreas(areaIds = []) {
  await currentUser();
  return result(await supabase.rpc('driver_set_my_service_areas', { p_area_ids: areaIds }));
}
export async function assignAdminDriverServiceAreas(driverId, areaIds = []) {
  await currentUser();
  if (!driverId) throw new Error('Driver ID जरूरी है।');
  return result(await supabase.rpc('admin_assign_driver_service_areas', { p_driver_id: driverId, p_area_ids: areaIds }));
}
export async function getMyVehicles() {
  const user = await currentUser();
  return result(await supabase.from('vehicles').select('*').eq('driver_id', user.id).order('created_at', { ascending: false }));
}

export async function requestVehicleReplacementDriver({ vehicleId, replacementDriverId, absenceReason, startsAt, endsAt }) {
  await currentUser();
  if (!vehicleId || !replacementDriverId) throw new Error('Vehicle और Replacement Driver चुनें।');
  if (!String(absenceReason || '').trim()) throw new Error('अनुपस्थिति का कारण लिखें।');
  if (!startsAt || !endsAt || new Date(endsAt) <= new Date(startsAt)) throw new Error('Replacement की सही अवधि चुनें।');
  return result(await supabase.rpc('driver_request_vehicle_replacement', {
    p_vehicle_id: vehicleId,
    p_replacement_driver_id: replacementDriverId,
    p_absence_reason: String(absenceReason).trim(),
    p_starts_at: new Date(startsAt).toISOString(),
    p_ends_at: new Date(endsAt).toISOString()
  }));
}
export async function approveVehicleReplacementAsOwner(requestId) {
  await currentUser();
  if (!requestId) throw new Error('Replacement request जरूरी है।');
  return result(await supabase.rpc('vehicle_owner_approve_driver_change', { p_request_id: requestId }));
}
export async function reviewAdminVehicleReplacement(requestId, decision, insuranceConditionsVerified, adminNote = null) {
  await currentUser();
  if (!requestId || !['approved','rejected'].includes(decision)) throw new Error('सही Replacement request और निर्णय जरूरी हैं।');
  if (decision === 'approved' && insuranceConditionsVerified !== true) throw new Error('Insurance conditions verify करना जरूरी है।');
  return result(await supabase.rpc('admin_review_vehicle_driver_change', {
    p_request_id: requestId,
    p_decision: decision,
    p_insurance_conditions_verified: insuranceConditionsVerified === true,
    p_admin_note: adminNote || null
  }));
}
export async function getMyVehicleDriverChanges() {
  await currentUser();
  return result(await supabase.rpc('driver_list_my_vehicle_driver_changes'));
}
export async function getAdminPendingDriverVehicles() {
  await currentUser();
  return result(await supabase.rpc('admin_list_pending_driver_vehicles'));
}
export async function assignAdminVehicleOwner(vehicleId, ownerId) {
  await currentUser();
  if (!vehicleId || !ownerId) throw new Error('Vehicle और Car Owner User ID जरूरी है।');
  return result(await supabase.rpc('admin_assign_vehicle_owner', { p_vehicle_id: vehicleId, p_owner_id: ownerId }));
}
export async function reviewAdminDriverVehicle(vehicleId, status, reviewNote = null) {
  await currentUser();
  if (!vehicleId || !['approved','rejected'].includes(status)) throw new Error('वाहन और सही approval status जरूरी है।');
  if (status === 'rejected' && !String(reviewNote || '').trim()) throw new Error('वाहन Reject करने का कारण लिखें।');
  return result(await supabase.rpc('admin_review_driver_vehicle', { p_vehicle_id: vehicleId, p_status: status, p_review_note: reviewNote || null }));
}
export async function setAdminVehicleFareClass(vehicleId, fareCategory, acType) {
  await currentUser();
  const allowed = ['sadharan','deluxe','luxury','super_luxury'];
  if (!vehicleId || !allowed.includes(fareCategory) || !['ac','non_ac','not_applicable'].includes(acType)) throw new Error('Vehicle की RTO श्रेणी और AC प्रकार सही चुनें।');
  return result(await supabase.rpc('admin_set_vehicle_fare_class', { p_vehicle_id: vehicleId, p_fare_category: fareCategory, p_ac_type: acType }));
}
export async function verifyAdminVehicleRcCapacity(vehicleId, passengerCapacity) {
  await currentUser();
  const capacity = Number(passengerCapacity);
  if (!vehicleId || !Number.isInteger(capacity) || capacity < 1 || capacity > 20) throw new Error('RC में दर्ज Passenger Capacity 1 से 20 के बीच पूरी संख्या होनी चाहिए।');
  return result(await supabase.rpc('admin_verify_driver_vehicle_rc_capacity', { p_vehicle_id: vehicleId, p_passenger_capacity: capacity }));
}
export async function getMyDriverProfile() {
  const user = await currentUser();
  return result(await supabase.from('driver_profiles').select('*').eq('user_id', user.id).maybeSingle());
}
export async function setMyDriverOnline(online) {
  await currentUser();
  return result(await supabase.rpc('driver_set_online', { p_online: Boolean(online) }));
}

export async function updateMyPrebookingPresence({ latitude, longitude, accuracyMeters = null }) {
  await currentUser();
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) throw new Error('Valid GPS coordinates जरूरी हैं।');
  if (accuracyMeters !== null && (!Number.isFinite(accuracyMeters) || accuracyMeters < 0 || accuracyMeters > 250)) throw new Error('GPS accuracy सत्यापन के लिए पर्याप्त नहीं है।');
  const { data, error } = await supabase.functions.invoke('driver-gps-district', { body:{ latitude, longitude, accuracyMeters } });
  if (error) throw error;
  if (data?.error) throw new Error(data.error);
  if (!data?.district || data.verified !== true || data.saved !== true) throw new Error('Google Reverse Geocoding से Driver का जिला सत्यापित नहीं हुआ।');
  return data;
}
export async function clearMyPrebookingPresence() {
  await currentUser();
  return result(await supabase.rpc('driver_clear_prebooking_presence'));
}
export async function findNearestTaxiDrivers({ latitude, longitude, vehicleCategory, terrain }) {
  await currentUser();
  return result(await supabase.rpc('customer_find_nearest_taxi_drivers', {
    p_pickup_latitude: latitude, p_pickup_longitude: longitude,
    p_vehicle_category: vehicleCategory, p_terrain: terrain
  }));
}

export async function getOpenTaxiBookings() {
  await currentUser();
  const rides = result(await supabase.rpc('driver_list_open_taxi_bookings')) || [];
  const offers = result(await supabase.rpc('driver_get_my_local_taxi_offer_details')) || [];
  const offerByBooking = new Map(offers.map(item => [item.booking_id,item]));
  return rides.map(ride => {
    const offer = offerByBooking.get(ride.id);
    return offer ? { ...ride, offer_started_at:offer.offer_started_at, offer_expires_at:offer.offer_expires_at, pickup_district:offer.pickup_district } : ride;
  });
}
export async function acceptTaxiBooking(bookingId) {
  await currentUser();
  if (!bookingId) throw new Error('Ride booking ID जरूरी है।');
  result(await supabase.rpc('driver_accept_taxi_booking', { p_booking_id: bookingId }));
  return result(await supabase.rpc('driver_get_my_local_taxi_acceptance_status', { p_booking_id:bookingId }));
}
export async function passTaxiBooking(bookingId) {
  await currentUser();
  if (!bookingId) throw new Error('Ride booking ID जरूरी है।');
  return result(await supabase.rpc('driver_pass_taxi_booking', { p_booking_id:bookingId }));
}
export async function getMyLocalTaxiDispatchStats() {
  await currentUser();
  const rows = result(await supabase.rpc('driver_get_my_local_taxi_dispatch_stats'));
  return Array.isArray(rows) ? rows[0] || { accepted_rides:0,passed_offers:0,timed_out_offers:0,total_offers:0 } : rows;
}
export async function respondToLocalTaxiFare(bookingId, accept) {
  await currentUser();
  if (!bookingId || typeof accept !== 'boolean') throw new Error('Fare confirmation choice जरूरी है।');
  return result(await supabase.rpc('customer_respond_local_taxi_fare', { p_booking_id:bookingId, p_accept:accept }));
}
export async function getMyActiveTaxiRides() {
  await currentUser();
  return result(await supabase.rpc('driver_list_my_active_taxi_rides'));
}
export async function updateTaxiRideStatus(bookingId, status) {
  await currentUser();
  if (!bookingId || !status) throw new Error('Ride और नया status जरूरी है।');
  return result(await supabase.rpc('driver_update_taxi_booking_status', { p_booking_id: bookingId, p_new_status: status }));
}
export async function generateTaxiRideStartOtp(bookingId) {
  await currentUser();
  if (!bookingId) throw new Error('Ride booking ID जरूरी है।');
  const { data, error } = await supabase.functions.invoke('taxi-ride-otp', { body: { action: 'generate', booking_id: bookingId } });
  if (error) throw error;
  if (data?.error) throw new Error(data.error);
  return data;
}
export async function verifyTaxiRideStartOtp(bookingId, otp) {
  await currentUser();
  const { data, error } = await supabase.functions.invoke('taxi-ride-otp', { body: { action: 'verify', booking_id: bookingId, otp: String(otp || '').trim() } });
  if (error) throw error;
  if (data?.error) throw new Error(data.error);
  return data;
}

export async function updateTaxiLiveLocation({ bookingId, latitude, longitude, accuracyMeters = null, heading = null, speedMps = null }) {
  await currentUser();
  if (!bookingId || !Number.isFinite(latitude) || !Number.isFinite(longitude)) throw new Error('Valid Ride और GPS coordinates जरूरी हैं।');
  const regular = await supabase.rpc('driver_update_taxi_live_location', { p_booking_id: bookingId, p_latitude: latitude, p_longitude: longitude, p_accuracy_meters: accuracyMeters, p_heading: heading, p_speed_mps: speedMps });
  if (!regular.error) return regular.data;
  return result(await supabase.rpc('driver_update_shared_taxi_live_location', { p_trip_id: bookingId, p_latitude: latitude, p_longitude: longitude, p_accuracy_meters: accuracyMeters, p_heading: heading, p_speed_mps: speedMps }));
}

export async function stopTaxiLiveLocationSharing(bookingId) {
  await currentUser();
  if (!bookingId) throw new Error('Booking ID जरूरी है।');
  const regular = await supabase.rpc('driver_stop_taxi_location_sharing', { p_booking_id: bookingId });
  const shared = await supabase.rpc('driver_stop_shared_taxi_live_location', { p_trip_id: bookingId });
  if (regular.error && shared.error) throw regular.error;
  return regular.data ?? shared.data;
}

export async function getTaxiDriverLiveLocation(bookingId) {
  await currentUser();
  if (!bookingId) throw new Error('Booking ID जरूरी है।');
  const regular = await supabase.rpc('customer_get_taxi_driver_location', { p_booking_id: bookingId });
  const rows = regular.error ? null : regular.data;
  const location = Array.isArray(rows) ? rows[0] || null : rows;
  if (location) return location;
  const sharedRows = result(await supabase.rpc('customer_get_shared_taxi_driver_live_location', { p_trip_id: bookingId }));
  return Array.isArray(sharedRows) ? sharedRows[0] || null : sharedRows;
}

export async function getAdminTaxiFinanceReport() {
  await currentUser();
  return result(await supabase.rpc('admin_list_taxi_finance_report'));
}

export async function getAdminLocalTaxiDispatchStats() {
  await currentUser();
  return result(await supabase.rpc('admin_list_local_taxi_dispatch_stats'));
}

export async function getAdminTaxiDriverLiveLocation(bookingId) {
  await currentUser();
  if (!bookingId) throw new Error('Booking ID जरूरी है।');
  const rows = result(await supabase.rpc('admin_get_taxi_driver_location', { p_booking_id: bookingId }));
  return Array.isArray(rows) ? rows[0] || null : rows;
}

// Explicit projection: phone is only exposed through authorized owner/admin RPCs.
const HOTEL_NON_CONTACT_COLUMNS = 'id,owner_id,name,address,description,amenities,approval_status,created_at,latitude,longitude,place_id,category,owner_name,registration_number,facilities';

// HOTEL OWNER: submit a hotel and room records; public listing still requires admin approval.
export async function registerMyHotel({ registrationId = null, name, category, owner_name, owner_phone, registration_number, facilities = [], address, description = '', latitude = null, longitude = null, place_id = null }) {
  const user = await currentUser();
  const allowedCategories = ['Hotel','Homestay','Lodge','Guest House','Resort','Tent / Camp','Bed & Breakfast (B&B)'];
  if (!String(name || '').trim() || !String(address || '').trim()) throw new Error('होटल का नाम और पूरा पता जरूरी है।');
  if (!allowedCategories.includes(category)) throw new Error('होटल की सही Category चुनें।');
  if (!String(owner_name || '').trim()) throw new Error('मालिक का नाम जरूरी है।');
  if (!/^\d{10}$/.test(String(owner_phone || '').replace(/\D/g,''))) throw new Error('मालिक का 10 अंकों का मोबाइल नंबर भरें।');
  const cleanFacilities = Array.isArray(facilities) ? facilities.map(x => String(x).trim()).filter(Boolean) : String(facilities || '').split(',').map(x => x.trim()).filter(Boolean);
  return result(await supabase.from('hotels').insert({
    ...(registrationId?{id:registrationId}:{}), owner_id: user.id, name: name.trim(), category, owner_name: owner_name.trim(),
    owner_phone: String(owner_phone).replace(/\D/g,''), registration_number: String(registration_number || '').trim() || null,
    facilities: cleanFacilities, amenities: cleanFacilities, address: address.trim(), description,
    latitude, longitude, place_id, approval_status: 'pending'
  }).select(HOTEL_NON_CONTACT_COLUMNS).single());
}
export async function updateMyHotelLocation({ hotelId, address, latitude = null, longitude = null, placeId = null }) {
  await currentUser();
  if (!hotelId || !address?.trim()) throw new Error('होटल और पूरा पता जरूरी है।');
  return result(await supabase.rpc('update_my_hotel_location', {
    p_hotel_id: hotelId, p_address: address.trim(), p_latitude: latitude,
    p_longitude: longitude, p_place_id: placeId
  }));
}

export async function addHotelRoom({ hotelId, roomType, totalInventory, pricePerNight }) {
  const user = await currentUser();
  const inventory = Number(totalInventory);
  const rate = Number(pricePerNight);
  if (!hotelId || !String(roomType || '').trim()) throw new Error('होटल और कमरे का प्रकार जरूरी है।');
  if (!Number.isInteger(inventory) || inventory < 1 || inventory > 500) throw new Error('कमरों की कुल संख्या 1 से 500 के बीच रखें।');
  if (!Number.isFinite(rate) || rate <= 0) throw new Error('प्रति रात का किराया शून्य से अधिक सही संख्या में भरें।');

  // A new room must start inactive under the owner INSERT RLS policy.
  // The database trigger creates date-wise inventory for the next 730 days.
  return result(await supabase.from('hotel_rooms').insert({
    hotel_id: hotelId, room_type: String(roomType).trim(), total_inventory: inventory,
    price_per_night: rate, active: false
  }).select().single());
}
export async function saveMyHotelRoom(form) {
  const user = await currentUser();
  const values = validateRoomDraft(form);
  const hotel = result(await supabase.from('hotels').select('id').eq('id',values.hotel_id).eq('owner_id',user.id).single());
  if (!hotel) throw new Error('यह होटल आपके खाते से जुड़ा नहीं है।');
  if (form.room_id) {
    const {hotel_id, ...changes} = values;
    return result(await supabase.from('hotel_rooms').update(changes).eq('id',form.room_id).eq('hotel_id',hotel_id).is('archived_at',null).select().single());
  }
  return result(await supabase.from('hotel_rooms').insert({...values,...(form.registration_room_id?{id:form.registration_room_id}:{}),active:false}).select().single());
}
export async function archiveMyHotelRoom(hotelId, roomId) {
  await currentUser();
  return result(await supabase.from('hotel_rooms').update({active:false,archived_at:new Date().toISOString()})
    .eq('id',roomId).eq('hotel_id',hotelId).is('archived_at',null).select().single());
}
export async function getMyHotels() {
  const user = await currentUser();
  return result(await supabase.from('hotels').select(HOTEL_NON_CONTACT_COLUMNS + ',hotel_rooms(*)').eq('owner_id', user.id).order('created_at', { ascending: false }));
}
export async function setMyHotelRoomActive(roomId, active) {
  const user = await currentUser();
  if (!roomId || typeof active !== 'boolean') throw new Error('कमरा और सही Active स्थिति जरूरी है।');
  const hotels = result(await supabase.from('hotels').select('id').eq('owner_id', user.id));
  const hotelIds = (hotels || []).map(hotel => hotel.id);
  if (!hotelIds.length) throw new Error('आपके खाते में कोई होटल उपलब्ध नहीं है।');
  return result(await supabase.from('hotel_rooms').update({ active })
    .eq('id', roomId).in('hotel_id', hotelIds).select().single());
}

// HOTEL OWNER: upload a photo to the private bucket. The database/storage
// policies keep the file in the owner's folder and create a pending review row.
export async function uploadMyHotelImage({ hotelId, roomId = null, uri, width, height, fileSize, uploadKey, imageType = 'gallery', isCover = false, onProgress = () => {} }) {
  const user = await currentUser();
  if (!hotelId) throw friendlyError('hotel_select');
  if (!uri) throw friendlyError('photo_select');
  const hotel = result(await supabase.from('hotels').select('id,owner_id')
    .eq('id', hotelId).eq('owner_id', user.id).single());
  if (!hotel) throw friendlyError('hotel_select');
  if (!['exterior','room','gallery'].includes(imageType)) throw friendlyError('invalid');
  if (imageType === 'room') {
    if (!roomId) throw friendlyError('room_select');
    const room = result(await supabase.from('hotel_rooms').select('id').eq('id',roomId).eq('hotel_id',hotelId).is('archived_at',null).maybeSingle());
    if (!room) throw friendlyError('room_select');
  } else if (roomId) throw friendlyError('invalid');

  const key = uploadKey || makePhotoUploadKey();
  if (!/^[a-f0-9]{32}$/.test(key)) throw friendlyError('invalid');
  const {buffer,extension,contentType} = await prepareHotelPhoto({uri,width,height,fileSize,onProgress});
  const storagePath = `${user.id}/${hotelId}/${key}.${extension}`;
  const bucket = supabase.storage.from('hotel-images');
  const findSaved = async () => result(await supabase.from('hotel_images').select('*')
    .eq('storage_path',storagePath).eq('hotel_id',hotelId).eq('owner_id',user.id).maybeSingle());
  const checked = row => {
    if ((row.room_id || null) !== roomId || row.image_type !== imageType) throw friendlyError('invalid');
    return row;
  };
  const withPreview = async row => {
    try {
      const signed = await bucket.createSignedUrl(storagePath,60*60);
      return {...row,image_url:signed.data?.signedUrl || uri};
    } catch { return {...row,image_url:uri}; }
  };
  const existing = await findSaved();
  if (existing) return withPreview(checked(existing));

  onProgress('uploading');
  const upload = await bucket.upload(storagePath, buffer, {contentType,upsert:false});
  if (upload.error) {
    // The same immutable key is deliberately reused after an interrupted attempt.
    // No overwrite and no new metadata unless this owner's object really exists.
    const duplicate = String(upload.error.statusCode)==='409' || Number(upload.error.status)===409 ||
      /already exists|duplicate/i.test(String(upload.error.message));
    if (!duplicate) throw upload.error;
    const existingFile = await bucket.createSignedUrl(storagePath,60);
    if (existingFile.error || !existingFile.data?.signedUrl) throw upload.error;
  }
  onProgress('saving');
  const saved = await supabase.from('hotel_images').insert({
    hotel_id:hotelId, owner_id:user.id, storage_path:storagePath,
    image_type:imageType, ...(roomId ? {room_id:roomId} : {}),
    is_cover:Boolean(isCover) && !roomId, approval_status:'pending'
  }).select().single();
  if (saved.error) {
    // A connection may drop after commit. Recover the existing row before
    // considering cleanup; never delete a file that might already be referenced.
    const recovered = await findSaved();
    if (recovered) return withPreview(checked(recovered));
    // Definitive validation failures can remove our unreferenced object (RLS checks).
    if (['23514','23503','23502','42501','P0001'].includes(String(saved.error.code))) {
      await bucket.remove([storagePath]).catch(()=>{});
    }
    throw saved.error;
  }
  return withPreview(saved.data);
}

export async function getMyHotelImages(hotelId) {
  const user = await currentUser();
  let query = supabase.from('hotel_images').select('*').eq('owner_id', user.id)
    .order('created_at', { ascending: false });
  if (hotelId) query = query.eq('hotel_id', hotelId);
  const rows = result(await query);
  return Promise.all((rows || []).map(async image => {
    const { data, error } = await supabase.storage.from('hotel-images')
      .createSignedUrl(image.storage_path, 60 * 60);
    return { ...image, image_url: error ? null : (data?.signedUrl || null) };
  }));
}


// HOTEL OWNER: upload private verification documents. Admin review remains manual;
// AI analysis will be added as a separate server-side workflow, never as auto-approval.
export async function uploadMyHotelDocument({ hotelId, uri, fileName, documentType }) {
  const user = await currentUser();
  if (!hotelId || !uri || !documentType) throw new Error('होटल, दस्तावेज़ और दस्तावेज़ का प्रकार जरूरी हैं।');

  const hotel = result(await supabase.from('hotels').select('id,owner_id')
    .eq('id', hotelId).eq('owner_id', user.id).single());
  if (!hotel) throw new Error('यह होटल आपके खाते से जुड़ा नहीं है।');

  const fileBody=await readStorageFile(uri,10 * 1024 * 1024);
  const {extension,contentType}=identifyDocument(fileBody,{photoOnly:documentType==='live_photo'});
  const storagePath=`${user.id}/${hotelId}/${makePhotoUploadKey()}.${extension}`;

  const upload = await supabase.storage.from('hotel-documents').upload(storagePath, fileBody, {
    contentType, upsert: false
  });
  if (upload.error) throw upload.error;

  const saved = await supabase.from('hotel_documents').insert({
    hotel_id: hotelId, owner_id: user.id, document_type: documentType,
    storage_path: storagePath, review_status: 'pending'
  }).select().single();

  if (saved.error) {
    await supabase.storage.from('hotel-documents').remove([storagePath]);
    throw saved.error;
  }
  return saved.data;
}

export async function getMyHotelDocuments(hotelId) {
  const user = await currentUser();
  let query = supabase.from('hotel_documents').select('*').eq('owner_id', user.id)
    .order('created_at', { ascending: false });
  if (hotelId) query = query.eq('hotel_id', hotelId);
  return result(await query);
}

export async function getMyHotelOwnerBookings() {
  const user = await currentUser();
  const hotels = result(await supabase.from('hotels').select('id').eq('owner_id', user.id));
  if (!hotels?.length) return [];
  return result(await supabase.from('hotel_booking_groups').select('*,hotel_booking_items(*),hotels(id,name,owner_id)')
    .in('hotel_id', hotels.map(h => h.id)).order('created_at', { ascending: false }));
}
export async function confirmHotelOwnerBooking(groupId) {
  await currentUser();
  return result(await supabase.rpc('hotel_owner_confirm_booking', { p_group_id: groupId }));
}

export async function generateHotelCheckinOtp(bookingGroupId) {
  await currentUser();
  if (!bookingGroupId) throw new Error('Hotel booking ID जरूरी है।');
  const { data, error } = await supabase.functions.invoke('hotel-checkin-otp', { body: { action: 'generate', booking_group_id: bookingGroupId } });
  if (error) throw error;
  if (data?.error) throw new Error(data.error);
  return data;
}
export async function verifyHotelCheckinOtp(bookingGroupId, otp) {
  await currentUser();
  if (!bookingGroupId || !/^\\d{6}$/.test(String(otp || '').trim())) throw new Error('6 अंकों का Check-in OTP दर्ज करें।');
  const { data, error } = await supabase.functions.invoke('hotel-checkin-otp', { body: { action: 'verify', booking_group_id: bookingGroupId, otp: String(otp).trim() } });
  if (error) throw error;
  if (data?.error) throw new Error(data.error);
  return data;
}

// Customer ↔ Hotel Owner booking chat. The database RPC verifies booking participation.
export async function getOrCreateHotelBookingChat(groupId) {
  await currentUser();
  if (!groupId) throw new Error('Hotel booking ID जरूरी है।');
  return result(await supabase.rpc('get_or_create_hotel_booking_chat', { p_booking_group_id: groupId }));
}

export async function getHotelBookingChatMessages(threadId) {
  await currentUser();
  if (!threadId) throw new Error('Chat thread उपलब्ध नहीं है।');
  return result(await supabase.from('hotel_booking_chat_messages').select('id,thread_id,sender_id,body,created_at')
    .eq('thread_id', threadId).order('created_at', { ascending: true }).limit(300));
}

export async function sendHotelBookingChatMessage(threadId, body) {
  const user = await currentUser();
  const cleanBody = String(body || '').trim();
  if (!threadId || !cleanBody) throw new Error('मैसेज खाली नहीं हो सकता।');
  if (cleanBody.length > 4000) throw new Error('मैसेज 4000 अक्षरों से छोटा रखें।');
  return result(await supabase.from('hotel_booking_chat_messages').insert({
    thread_id: threadId, sender_id: user.id, body: cleanBody
  }).select('id,thread_id,sender_id,body,created_at').single());
}

export async function subscribeToHotelBookingChat(threadId, onMessage) {
  const user = await currentUser();
  const channel = supabase.channel(`hotel-booking-chat-${threadId}-${user.id}`)
    .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'hotel_booking_chat_messages', filter: `thread_id=eq.${threadId}` }, event => onMessage?.(event.new))
    .subscribe();
  return () => supabase.removeChannel(channel);
}
export async function rejectHotelOwnerBooking(groupId) {
  await currentUser();
  return result(await supabase.rpc('hotel_owner_reject_booking', { p_group_id: groupId }));
}

// Hotel booking in-app voice call signaling. Media transport (WebRTC) is a separate native layer.
export async function startHotelBookingCall(groupId, otherParticipantId) {
  const user = await currentUser();
  if (!groupId || !otherParticipantId || otherParticipantId === user.id) throw new Error('कॉल के लिए सही बुकिंग और दूसरा प्रतिभागी चुनें।');
  return result(await supabase.from('hotel_booking_calls').insert({
    booking_group_id: groupId, caller_id: user.id, callee_id: otherParticipantId, status: 'ringing'
  }).select().single());
}

export async function getIncomingHotelBookingCalls() {
  const user = await currentUser();
  return result(await supabase.from('hotel_booking_calls').select('*').eq('callee_id', user.id)
    .eq('status', 'ringing').order('created_at', { ascending: false }));
}

export async function updateHotelBookingCallStatus(callId, status) {
  await currentUser();
  if (!['accepted','rejected','ended','missed','failed'].includes(status)) throw new Error('कॉल स्थिति सही नहीं है।');
  const patch = { status };
  if (status === 'accepted') patch.answered_at = new Date().toISOString();
  if (['rejected','ended','missed','failed'].includes(status)) patch.ended_at = new Date().toISOString();
  return result(await supabase.from('hotel_booking_calls').update(patch).eq('id', callId).select().single());
}

export async function sendHotelBookingCallSignal(callId, recipientId, signalType, payload = {}) {
  const user = await currentUser();
  if (!['offer','answer','ice_candidate','hangup'].includes(signalType)) throw new Error('कॉल सिग्नल सही नहीं है।');
  return result(await supabase.from('hotel_booking_call_signals').insert({
    call_id: callId, sender_id: user.id, recipient_id: recipientId, signal_type: signalType, payload
  }).select().single());
}

export async function subscribeToHotelBookingCall(callId, onSignal, onCallChange) {
  const user = await currentUser();
  const channel = supabase.channel(`hotel-call-${callId}-${user.id}`)
    .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'hotel_booking_call_signals', filter: `call_id=eq.${callId}` }, event => {
      if (event.new?.recipient_id === user.id) onSignal?.(event.new);
    })
    .on('postgres_changes', { event: 'UPDATE', schema: 'public', table: 'hotel_booking_calls', filter: `id=eq.${callId}` }, event => onCallChange?.(event.new))
    .subscribe();
  return () => supabase.removeChannel(channel);
}

export async function subscribeToIncomingHotelBookingCalls(onIncoming) {
  const user = await currentUser();
  const channel = supabase.channel(`hotel-incoming-calls-${user.id}`)
    .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'hotel_booking_calls', filter: `callee_id=eq.${user.id}` }, event => onIncoming?.(event.new))
    .subscribe();
  return () => supabase.removeChannel(channel);
}

// ADMIN: existing secured RPCs perform approval changes.
export async function getAdminPendingDrivers() {
  await currentUser();
  return result(await supabase.from('driver_profiles').select('*').eq('verification_status', 'pending'));
}

export async function getAdminDriverManagementList() {
  await currentUser();
  return result(await supabase.rpc('admin_list_driver_management'));
}

export async function getAdminVehicleManagementList() {
  await currentUser();
  return result(await supabase.rpc('admin_list_vehicle_management'));
}

export async function getAdminHotelManagementList() {
  await currentUser();
  return result(await supabase.rpc('admin_list_hotel_management'));
}
export async function getAdminDriverApprovalChecklist(driverId) {
  await currentUser();
  if (!driverId) throw new Error('Driver ID जरूरी है।');
  return result(await supabase.rpc('admin_get_driver_approval_checklist', { p_driver_id: driverId }));
}
export async function getAdminPendingHotels() {
  await currentUser();
  return result(await supabase.from('hotels').select(HOTEL_NON_CONTACT_COLUMNS).eq('approval_status', 'pending'));
}
export async function setAdminDriverStatus(driverId, status, reviewNote = null) {
  await currentUser();
  if (!driverId || !['approved','rejected','suspended'].includes(status)) throw new Error('Driver और सही status जरूरी है।');
  if (['rejected','suspended'].includes(status) && !String(reviewNote || '').trim()) {
    throw new Error(status === 'suspended' ? 'Driver Suspend करने का कारण लिखें।' : 'Driver Reject करने का कारण लिखें।');
  }
  return result(await supabase.rpc('admin_set_driver_status', { p_driver_id: driverId, p_status: status, p_review_note: reviewNote || null }));
}
export async function setAdminHotelStatus(hotelId, status, reviewNote = null) {
  await currentUser();
  if (!hotelId || !['approved','rejected','suspended'].includes(status)) throw new Error('Hotel और सही status जरूरी है।');
  if (['rejected','suspended'].includes(status) && !String(reviewNote || '').trim()) {
    throw new Error(status === 'suspended' ? 'Hotel Suspend करने का कारण लिखें।' : 'Hotel Reject करने का कारण लिखें।');
  }
  return result(await supabase.rpc('admin_set_hotel_status', { p_hotel_id: hotelId, p_status: status, p_review_note: reviewNote || null }));
}
export async function getAdminBookings() {
  await currentUser();
  return result(await supabase.rpc('admin_list_taxi_bookings'));
}

export async function getAdminSharingPassengerInsurance() {
  await currentUser();
  return result(await supabase.rpc('admin_list_sharing_passenger_insurance'));
}
export async function getAdminSharingTaxiBookings() {
  await currentUser();
  return result(await supabase.rpc('admin_list_sharing_taxi_bookings'));
}
export async function getAdminComplaints() {
  await currentUser();
  return result(await supabase.rpc('admin_list_complaints'));
}

export async function createCustomerSosIncident({ bookingId = null, note = null, latitude = null, longitude = null, accuracyMeters = null } = {}) {
  await currentUser();
  const hasLat = Number.isFinite(Number(latitude)) && latitude !== null;
  const hasLng = Number.isFinite(Number(longitude)) && longitude !== null;
  const safeLatitude = hasLat && Number(latitude) >= -90 && Number(latitude) <= 90 ? Number(latitude) : null;
  const safeLongitude = hasLng && Number(longitude) >= -180 && Number(longitude) <= 180 ? Number(longitude) : null;
  const safeAccuracy = Number.isFinite(Number(accuracyMeters)) && accuracyMeters !== null && Number(accuracyMeters) >= 0 ? Number(accuracyMeters) : null;
  return result(await supabase.rpc('create_customer_sos_incident', {
    p_booking_id: bookingId,
    p_latitude: safeLatitude !== null && safeLongitude !== null ? safeLatitude : null,
    p_longitude: safeLatitude !== null && safeLongitude !== null ? safeLongitude : null,
    p_accuracy_meters: safeLatitude !== null && safeLongitude !== null ? safeAccuracy : null,
    p_user_note: note
  }));
}

export async function createDriverSosIncident({ tripId, latitude = null, longitude = null, accuracyMeters = null, note = null, idempotencyKey = null } = {}) {
  await currentUser();
  if (!tripId) throw new Error('Active Sharing Trip ID जरूरी है।');
  const hasLat = latitude !== null && Number.isFinite(Number(latitude)) && Number(latitude) >= -90 && Number(latitude) <= 90;
  const hasLng = longitude !== null && Number.isFinite(Number(longitude)) && Number(longitude) >= -180 && Number(longitude) <= 180;
  const safeAccuracy = accuracyMeters !== null && Number.isFinite(Number(accuracyMeters)) && Number(accuracyMeters) >= 0 ? Number(accuracyMeters) : null;
  return result(await supabase.rpc('create_driver_sos_incident', {
    p_trip_id: tripId,
    p_latitude: hasLat && hasLng ? Number(latitude) : null,
    p_longitude: hasLat && hasLng ? Number(longitude) : null,
    p_accuracy_meters: hasLat && hasLng ? safeAccuracy : null,
    p_user_note: String(note || '').trim() || null,
    p_idempotency_key: idempotencyKey
  }));
}

export async function getAdminSosIncidents(limit = 100) {
  await currentUser();
  return result(await supabase.rpc('admin_list_sos_incidents', { p_limit: limit }));
}

export async function getAdminSosIncidentSummary() {
  await currentUser();
  return result(await supabase.rpc('admin_get_sos_incident_summary'));
}

export async function getAdminDocumentExpiryAlerts(days = 30) {
  await currentUser();
  return result(await supabase.rpc('admin_list_partner_document_expiry_alerts', { p_days: days }));
}

export async function setAdminPartnerDocumentExpiry(partnerType, documentId, expiryApplicable, expiresOn) {
  await currentUser();
  if (!['driver','hotel_owner'].includes(partnerType) || !documentId) throw new Error('सही Partner Document चुनें।');
  const applicable = expiryApplicable === true;
  const date = expiresOn == null || String(expiresOn).trim() === '' ? null : String(expiresOn).trim();
  if (applicable && !date) throw new Error('Expiry लागू करने के लिए मूल दस्तावेज़ की Expiry Date दर्ज करें।');
  if (applicable && !/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new Error('Expiry Date YYYY-MM-DD format में भरें।');
  return result(await supabase.rpc('admin_set_partner_document_expiry', {
    p_partner_type: partnerType,
    p_document_id: documentId,
    p_expiry_applicable: applicable,
    p_expires_on: applicable ? date : null
  }));
}

export async function updateAdminSosIncident(incidentId, status, adminNote = '') {
  await currentUser();
  if (!incidentId || !['acknowledged','resolved','false_alarm'].includes(status)) throw new Error('सही SOS incident और status जरूरी है।');
  return result(await supabase.rpc('admin_update_sos_incident', {
    p_incident_id: incidentId,
    p_status: status,
    p_admin_note: String(adminNote || '').trim() || null
  }));
}
export async function updateAdminComplaintStatus(complaintId, status) {
  await currentUser();
  if (!complaintId) throw new Error('शिकायत ID जरूरी है।');
  return result(await supabase.rpc('admin_update_complaint_status', { p_complaint_id: complaintId, p_status: status }));
}


export async function getMyRoomInventory(roomId, fromDate = (() => {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
})(), days = 30) {
  await currentUser();
  if (!roomId) throw new Error('पहले कमरा चुनें।');

  // Treat YYYY-MM-DD as a calendar date, not a local-midnight timestamp.
  // Local midnight converted with toISOString() can shift the date in UTC+ zones
  // and silently shorten the requested inventory window by one day.
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(fromDate || ''));
  if (!match) throw new Error('तारीख YYYY-MM-DD में भरें।');
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const startUtc = new Date(Date.UTC(year, month - 1, day));
  if (startUtc.getUTCFullYear() !== year || startUtc.getUTCMonth() !== month - 1 || startUtc.getUTCDate() !== day) {
    throw new Error('सही कैलेंडर तारीख YYYY-MM-DD में भरें।');
  }
  const requestedDays = Number(days);
  const safeDays = Number.isFinite(requestedDays) ? Math.max(1, Math.min(Math.floor(requestedDays), 90)) : 30;
  const toDate = new Date(Date.UTC(year, month - 1, day + safeDays)).toISOString().slice(0, 10);
  return result(await supabase.from('room_inventory').select('*')
    .eq('room_id', roomId).gte('stay_date', fromDate).lt('stay_date', toDate)
    .order('stay_date', { ascending: true }));
}

export async function updateMyRoomInventory({ roomId, stayDate, availableCount, priceOverride = null }) {
  await currentUser();
  return result(await supabase.rpc('owner_update_room_inventory', {
    p_room_id: roomId, p_stay_date: stayDate,
    p_new_available_count: Number(availableCount), p_price_override: priceOverride === '' ? null : priceOverride
  }));
}
export async function createAdminFareRule(input) {
  await currentUser();
  return result(await supabase.rpc('admin_save_fare_rule_v3', {
    p_rule_id: input.id || null,
    p_area_type: input.area_type,
    p_vehicle_category: input.vehicle_category,
    p_base_fare: Number(input.base_fare),
    p_minimum_fare: Number(input.minimum_fare || 0),
    p_per_km: Number(input.per_km),
    p_waiting_rate: Number(input.waiting_rate || 0),
    p_night_rate: Number(input.night_rate || 0),
    p_night_surcharge_percent: Number(input.night_surcharge_percent || 0),
    p_included_km: Number(input.included_km || 0),
    p_included_fare: Number(input.included_fare || 0),
    p_discount_percent: Number(input.discount_percent || 0),
    p_active_from: input.active_from ? new Date(input.active_from).toISOString() : new Date().toISOString(),
    p_active: input.active !== false
  }));
}

// ADMIN: these list RPCs return inactive records only after checking the caller's permission.
export async function getAdminFareRules() {
  await currentUser();
  return result(await supabase.rpc('admin_list_fare_rules'));
}

export async function getAdminAds() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_list_ads')) || [];
  // The advertisement-images bucket is public by design: approved campaign
  // media must render for anonymous home-screen visitors. Use the same stable
  // public object URLs in Admin previews; signed-URL requests were returning
  // HTTP 400 on Android and left uploaded posters blank in the Admin list.
  const publicObjectUrl = storagePath => {
    if (!storagePath) return null;
    const { data } = supabase.storage.from('advertisement-images').getPublicUrl(storagePath);
    return data?.publicUrl || null;
  };
  return Promise.all(rows.map(async row => {
    let media = [];
    try {
      const records = result(await supabase.rpc('get_advertisement_media', { p_ad_id: row.id })) || [];
      media = records.map(item => ({ ...item, media_url: publicObjectUrl(item.storage_path) }));
    } catch (error) {
      // Existing ads remain manageable before the optional media migration is deployed.
      console.warn('Admin advertisement media unavailable:', error?.message || error);
    }
    return { ...row, image_url: publicObjectUrl(row.image_path), media };
  }));
}

// Approved campaign feed is intentionally public. The advertisement-images bucket is
// configured as public, so use stable public object URLs here rather than signed URLs.
// Signed URL creation can fail for anonymous home-screen visitors even when the object
// is publicly readable, which previously left the poster area showing its empty fallback.
export async function getActiveAdvertisements() {
  const rows = result(await supabase.rpc('get_active_advertisements')) || [];
  const publicObjectUrl = storagePath => {
    if (!storagePath) return null;
    const { data } = supabase.storage.from('advertisement-images').getPublicUrl(storagePath);
    return data?.publicUrl || null;
  };
  return Promise.all(rows.map(async row => {
    let media = [];
    try {
      const records = result(await supabase.rpc('get_advertisement_media', { p_ad_id: row.id })) || [];
      media = records.map(item => ({
        ...item,
        media_url: publicObjectUrl(item.storage_path)
      }));
    } catch (error) {
      // Keep legacy ads visible if the optional multi-media migration is not deployed yet.
      console.warn('Advertisement media list unavailable:', error?.message || error);
    }
    return { ...row, image_url: publicObjectUrl(row.image_path), media };
  }));
}

const ADMIN_AD_FILE_TYPES = {
  jpg: { mime: 'image/jpeg', kind: 'image' }, jpeg: { mime: 'image/jpeg', kind: 'image' },
  png: { mime: 'image/png', kind: 'image' }, webp: { mime: 'image/webp', kind: 'image' },
  heic: { mime: 'image/heic', kind: 'image' }, heif: { mime: 'image/heif', kind: 'image' },
  bmp: { mime: 'image/bmp', kind: 'image' }, gif: { mime: 'image/gif', kind: 'image' },
  mp4: { mime: 'video/mp4', kind: 'video' }, mov: { mime: 'video/quicktime', kind: 'video' },
  webm: { mime: 'video/webm', kind: 'video' }, m4v: { mime: 'video/mp4', kind: 'video' }, '3gp': { mime: 'video/3gpp', kind: 'video' },
  pdf: { mime: 'application/pdf', kind: 'document' }, doc: { mime: 'application/msword', kind: 'document' },
  docx: { mime: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', kind: 'document' },
  txt: { mime: 'text/plain', kind: 'document' }, mp3: { mime: 'audio/mpeg', kind: 'audio' },
  m4a: { mime: 'audio/mp4', kind: 'audio' }, wav: { mime: 'audio/wav', kind: 'audio' }
};

export async function uploadAdminAdMedia({ uri, fileName, mimeType, size }) {
  const user = await currentUser();
  if (!uri) throw new Error('विज्ञापन की फाइल चुनें।');
  const originalName = String(fileName || `advertisement-${Date.now()}`).split('/').pop();
  const cleanName = originalName.replace(/[^a-zA-Z0-9._-]/g, '_');
  const ext = (cleanName.includes('.') ? cleanName.split('.').pop() : '').toLowerCase();
  const spec = ADMIN_AD_FILE_TYPES[ext];
  if (!spec) throw new Error(`यह फाइल प्रकार समर्थित नहीं है: .${ext || 'unknown'}। JPG, PNG, WEBP, HEIC, BMP, GIF, MP4, MOV, WEBM, 3GP, PDF, DOC, DOCX, TXT, MP3, M4A या WAV चुनें।`);
  // Use the detected extension's canonical MIME, not the URI/blob's often-generic text/plain value.
  // If the picker provides a meaningful MIME that conflicts with the extension, reject the file.
  const suppliedMime = String(mimeType || '').toLowerCase().split(';')[0].trim();
  const genericMime = ['', 'application/octet-stream', 'text/plain'].includes(suppliedMime);
  const mimeAliases = { 'image/jpg': 'image/jpeg', 'audio/x-wav': 'audio/wav', 'video/3gpp2': 'video/3gpp' };
  const normalizedMime = mimeAliases[suppliedMime] || suppliedMime;
  if (suppliedMime && !genericMime && normalizedMime !== spec.mime) {
    throw new Error(`फाइल का प्रकार (${suppliedMime}) और नाम (.${ext}) मेल नहीं खाते। सही फाइल चुनें।`);
  }
  const maxBytes = spec.kind === 'video' ? 50 : spec.kind === 'audio' ? 20 : 15;
  const body=uri.startsWith('data:image/png;base64,') && ext==='png' ? decodeGeneratedPng(uri,maxBytes * 1024 * 1024) : await readStorageFile(uri,maxBytes * 1024 * 1024,size);
  if (!matchesFileSignature(body,ext)) throw friendlyError('photo_format');
  if (size && Number(size) > 0 && Math.abs(Number(size) - body.byteLength) > Math.max(1024 * 1024, Number(size) * 0.15)) {
    throw new Error('फाइल का आकार पढ़ने में अंतर मिला। कृपया फाइल दोबारा चुनें।');
  }
  const path = `${user.id}/${Date.now()}-${Math.random().toString(36).slice(2, 8)}-${cleanName}`;
  const uploaded = await supabase.storage.from('advertisement-images').upload(path, body, { contentType: spec.mime, upsert: false });
  if (uploaded.error) throw uploaded.error;
  return { path, mime_type: spec.mime, media_type: spec.kind, file_name: cleanName, size_bytes: body.byteLength };
}

export async function uploadAdminAdImage(input) {
  const uploaded = await uploadAdminAdMedia(input);
  if (uploaded.media_type !== 'image') throw new Error('इस जगह केवल फोटो स्वीकार की जाती है।');
  return uploaded.path;
}
export async function attachAdminAdMedia(adId, media, sortOrder = 0) {
  await currentUser();
  return result(await supabase.rpc('admin_attach_advertisement_media', {
    p_ad_id: adId, p_storage_path: media.path, p_media_type: media.media_type,
    p_mime_type: media.mime_type, p_file_name: media.file_name,
    p_size_bytes: media.size_bytes, p_sort_order: sortOrder
  }));
}
export async function createAdminAd(input) {
  await currentUser();
  return result(await supabase.rpc('admin_save_ad', {
    p_ad_id: input.id || null,
    p_advertiser_type: input.advertiser_type,
    p_title: input.title,
    p_image_path: input.image_path || null,
    p_message: input.message || null,
    p_start_at: input.start_at || null,
    p_end_at: input.end_at || null,
    p_placement: input.placement || 'poster'
  }));
}
export async function deleteAdminAd(adId) {
  await currentUser();
  const paths = result(await supabase.rpc('admin_delete_advertisement', { p_ad_id: adId })) || [];
  if (paths.length) {
    const removed = await supabase.storage.from('advertisement-images').remove(paths);
    if (removed.error) console.warn('Advertisement storage cleanup incomplete:', removed.error.message);
  }
  return true;
}

export async function setAdminAdStatus(adId, status, active = status === 'approved') {
  await currentUser();
  return result(await supabase.rpc('admin_set_ad_status', {
    p_ad_id: adId, p_status: status === 'rejected' ? 'rejected' : 'approved',
    p_active: !!active
  }));
}

export async function getAdminProfiles(search = '') {
  await currentUser();
  return result(await supabase.rpc('admin_list_customer_profiles', {
    p_search: String(search || '').trim() || null,
    p_limit: 200
  }));
}

export async function setAdminCustomerAccountStatus(userId, status) {
  await currentUser();
  if (!userId || !['active', 'blocked', 'suspended'].includes(status)) {
    throw new Error('ग्राहक खाता स्थिति सही नहीं है।');
  }
  return result(await supabase.rpc('admin_set_customer_account_status', {
    p_user_id: userId,
    p_status: status
  }));
}

async function hotelMediaNames(rows) {
  const ids=[...new Set((rows || []).map(row=>row.hotel_id).filter(Boolean))];
  if (!ids.length) return new Map();
  const {data,error}=await supabase.from('hotels').select('id,name,address').in('id',ids);
  if (error) { if (__DEV__) console.log('Hotel media names:',error); return new Map(); }
  return new Map((data || []).map(h=>[h.id,h]));
}
// ADMIN: review private hotel media through server-side admin-checked RPCs.
export async function getAdminPendingHotelImages() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_list_pending_hotel_images'));
  const hotels = await hotelMediaNames(rows);
  return Promise.all((rows || []).map(async row => {
    const { data, error } = await supabase.storage.from('hotel-images').createSignedUrl(row.storage_path, 15 * 60);
    return { ...row, hotel_name:hotels.get(row.hotel_id)?.name, hotel_address:hotels.get(row.hotel_id)?.address, preview_url: error ? null : data?.signedUrl || null };
  }));
}
export async function setAdminHotelImageStatus(imageId, status) {
  await currentUser();
  return result(await supabase.rpc('admin_set_hotel_image_status', { p_image_id: imageId, p_status: status }));
}
export async function getAdminPendingHotelDocuments() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_list_pending_hotel_documents'));
  const hotels = await hotelMediaNames(rows);
  return Promise.all((rows || []).map(async row => {
    const { data, error } = await supabase.storage.from('hotel-documents').createSignedUrl(row.storage_path, 15 * 60);
    return { ...row, hotel_name:hotels.get(row.hotel_id)?.name, hotel_address:hotels.get(row.hotel_id)?.address, preview_url: error ? null : data?.signedUrl || null };
  }));
}
export async function setAdminHotelDocumentStatus(documentId, status) {
  await currentUser();
  return result(await supabase.rpc('admin_set_hotel_document_status', { p_document_id: documentId, p_status: status }));
}


// HOTEL SUPPORT CHAT: one support thread per hotel, visible to its owner and active admins.
export async function getHotelSupportThreads(hotelId = null) {
  const user = await currentUser();
  let q = supabase.from('hotel_support_threads').select('*,hotels(name)').order('updated_at', { ascending: false });
  if (hotelId) q = q.eq('hotel_id', hotelId);
  const { data, error } = await q;
  if (error) throw error;
  return data || [];
}
export async function getHotelSupportMessages(threadId) {
  await currentUser();
  return result(await supabase.from('hotel_support_messages').select('*')
    .eq('thread_id', threadId).order('created_at', { ascending: true }));
}
export async function sendHotelSupportMessage({ threadId, hotelId, body = '', attachment = null }) {
  const user = await currentUser();
  let thread = threadId;
  if (!thread) {
    const existing = result(await supabase.from('hotel_support_threads').select('id').eq('hotel_id', hotelId).maybeSingle());
    if (existing?.id) thread = existing.id;
    else {
      const created = result(await supabase.from('hotel_support_threads').insert({ hotel_id: hotelId, owner_id: user.id, status: 'open' }).select('id').single());
      thread = created.id;
    }
  }
  let attachmentPath = null, attachmentName = null, attachmentType = null;
  if (attachment?.uri) {
    const safeName = (attachment.name || `attachment-${Date.now()}`).replace(/[^a-zA-Z0-9._-]/g, '_');
    // Storage policy expects thread_id/uid/file so ownership is checked against folder 2.
    attachmentPath = `${thread}/${user.id}/${Date.now()}-${safeName}`;
    const blob=await readStorageFile(attachment.uri,10 * 1024 * 1024);
    const ext=safeName.split('.').pop().toLowerCase();
    const allowed=new Set(['jpg','jpeg','png','webp','pdf','txt','doc','docx']);
    if(!allowed.has(ext) || !matchesFileSignature(blob,ext)) throw friendlyError('photo_format');
    const contentType=ADMIN_AD_FILE_TYPES[ext].mime;
    const up = await supabase.storage.from('hotel-chat-private').upload(attachmentPath, blob, {
      contentType, upsert: false
    });
    if (up.error) throw up.error;
    attachmentName = attachment.name || safeName;
    attachmentType = contentType;
  }
  if (!String(body || '').trim() && !attachmentPath) throw new Error('Message या attachment जरूरी है।');
  const inserted = result(await supabase.from('hotel_support_messages').insert({
    thread_id: thread, sender_id: user.id, body: String(body || '').trim() || null,
    attachment_path: attachmentPath, attachment_name: attachmentName, attachment_mime: attachmentType
  }).select().single());
  // updated_at is maintained by a database trigger after message insert.
  return inserted;
}
export async function getHotelChatAttachmentUrl(path) {
  await currentUser();
  const { data, error } = await supabase.storage.from('hotel-chat-private').createSignedUrl(path, 15 * 60);
  if (error) throw error;
  return data.signedUrl;
}

// ADMIN DASHBOARD: compact live counts from existing secured/readable resources.
export async function getAdminOtpVerificationReport() {
  await currentUser();
  return result(await supabase.rpc('admin_get_otp_verification_report'));
}

export async function getAdminDashboardSummary() {
  await currentUser();
  return result(await supabase.rpc('admin_get_dashboard_summary'));
}


// OWNER ONLY: manage Admin Operator accounts through the live Owner RPC contract.
export async function getAdminOperatorAccounts() {
  await currentUser();
  return result(await supabase.rpc('owner_list_operator_accounts'));
}
export async function saveAdminOperator({ userId, permissions, active = true }) {
  await currentUser();
  return result(await supabase.rpc('owner_upsert_operator', {
    p_operator_id: userId, p_permissions: permissions, p_active: active
  }));
}
export async function setAdminOperatorActive(userId, active) {
  await currentUser();
  if (!userId || typeof active !== 'boolean') throw new Error('Valid Operator ID और active status जरूरी है।');
  return result(await supabase.rpc('owner_set_operator_active', { p_operator_id: userId, p_active: active }));
}


// OWNER ONLY: immutable audit trail for Admin activity review.
export async function getOwnerAuditLogs(limit = 200) {
  await currentUser();
  return result(await supabase.rpc('owner_list_audit_logs', { p_limit: limit }));
}

// ADMIN: list and save service areas through permission-checked RPCs.
export async function getAdminServiceAreas() {
  await currentUser();
  return result(await supabase.rpc('admin_list_service_areas'));
}
export async function setAdminHillDrivingWindow({ serviceAreaId, areaType = 'hilly', morningStartTime, nightCloseTime }) {
  await currentUser();
  return result(await supabase.rpc('admin_set_hill_driving_window', {
    p_service_area_id: serviceAreaId,
    p_area_type: areaType,
    p_morning_start_time: morningStartTime || null,
    p_night_close_time: nightCloseTime || null
  }));
}
export async function setAdminTwoWheelerDistanceLimit(serviceAreaId, maxDistanceKm) {
  await currentUser();
  return result(await supabase.rpc('admin_set_two_wheeler_distance_limit', {
    p_service_area_id: serviceAreaId,
    p_max_distance_km: Number(maxDistanceKm)
  }));
}
export async function getAdminTaxiSetupReadiness() {
  await currentUser();
  return result(await supabase.rpc('admin_get_taxi_setup_readiness'));
}
export async function saveAdminServiceArea({ id = null, district, locality, localAutoEnabled, active, areaType = null }) {
  await currentUser();
  return result(await supabase.rpc('admin_save_service_area', {
    p_area_id: id, p_district: district, p_locality: locality,
    p_local_auto_enabled: !!localAutoEnabled, p_active: !!active, p_area_type: areaType
  }));
}
export async function saveAdminServiceAreaBoundary(areaId, boundaryJson) {
  await currentUser();
  if (!areaId) throw new Error('Service area ID जरूरी है।');
  let boundary;
  try { boundary = typeof boundaryJson === 'string' ? JSON.parse(boundaryJson) : boundaryJson; }
  catch { throw new Error('GeoJSON JSON सही नहीं है।'); }
  if (!boundary || boundary.type !== 'Polygon' || !Array.isArray(boundary.coordinates) || !boundary.coordinates.length) {
    throw new Error('GeoJSON में Polygon और coordinates जरूरी हैं।');
  }
  return result(await supabase.rpc('admin_owner_set_service_area_boundary', {
    p_area_id: areaId, p_boundary_geojson: boundary
  }));
}

export async function bulkSetAdminServiceAreaTerrain(areaIds, areaType) {
  await currentUser();
  if (!Array.isArray(areaIds) || areaIds.length === 0) throw new Error('कम से कम एक Service Area चुनें।');
  if (!['hilly', 'plain'].includes(areaType)) throw new Error('Hilly या Plain चुनें।');
  return result(await supabase.rpc('admin_bulk_set_service_area_terrain', {
    p_area_ids: areaIds,
    p_area_type: areaType
  }));
}

export async function setAdminServiceAreaStatus(id, active) {
  await currentUser();
  const rows = await getAdminServiceAreas();
  const area = (rows || []).find(item => item.id === id);
  if (!area) throw new Error('Service area नहीं मिला।');
  return saveAdminServiceArea({ id, district: area.district, locality: area.locality,
    localAutoEnabled: area.local_auto_enabled, active, areaType: area.area_type || null });
}


// DRIVER: read-only work history and gross completed-ride totals. These are
// booking totals, not a payout ledger or proof of money settled to a bank.
export async function getMyDriverDocuments() {
  const user = await currentUser();
  return result(await supabase.from('driver_documents')
    .select('id,document_type,vehicle_id,storage_path,review_status,expires_at,created_at')
    .eq('driver_id', user.id).order('created_at', { ascending: false }));
}
export async function getMyDriverBookingHistory() {
  const user = await currentUser();
  return result(await supabase.from('bookings')
    .select('id,booking_type,pickup,drop_location,scheduled_at,status,fare_quote,final_fare,vehicle_category,created_at')
    .eq('driver_id', user.id).order('scheduled_at', { ascending: false }).limit(100));
}
export async function getMyDriverEarnings() {
  const rows = await getMyDriverBookingHistory();
  const completed = (rows || []).filter(row => row.status === 'completed');
  const total = completed.reduce((sum, row) => sum + Number(row.final_fare ?? row.fare_quote ?? 0), 0);
  return { completedRides: completed.length, grossCompletedFare: Number(total.toFixed(2)), rows: completed };
}

export async function uploadMyDriverDocument({ uri, fileName, documentType, vehicleId = null, expiresAt = null, ocrData = null }) {
  const user = await currentUser();
  const profile = result(await supabase.from('driver_profiles').select('user_id').eq('user_id', user.id).maybeSingle());
  if (!profile) throw new Error('पहले Driver Registration पूरा करें, फिर दस्तावेज़ जमा करें।');
  if (!uri || !['identity','license','rc','pollution','insurance','fitness','permit','live_photo'].includes(documentType)) throw new Error('दस्तावेज़ और सही प्रकार चुनें।');
  const vehicleDocument = ['rc','pollution','insurance','fitness','permit'].includes(documentType);
  if (vehicleDocument && !vehicleId) throw new Error('इस दस्तावेज़ के लिए संबंधित वाहन चुनना जरूरी है।');
  if (!vehicleDocument && vehicleId) throw new Error('Aadhaar, Licence और Live Photo Driver-level documents हैं; इनके लिए वाहन न चुनें।');
  if (vehicleDocument) {
    const owned = result(await supabase.from('vehicles').select('id').eq('id', vehicleId).eq('driver_id', user.id).maybeSingle());
    if (!owned) throw new Error('चुना गया वाहन आपके खाते से संबंधित नहीं है।');
  }
  if (['license','insurance','pollution','fitness','permit'].includes(documentType) && !/^\d{4}-\d{2}-\d{2}$/.test(String(expiresAt || ''))) throw new Error('License, Insurance, Pollution, Fitness और Commercial Permit की expiry date YYYY-MM-DD में भरना जरूरी है।');
  if (expiresAt && (!/^\d{4}-\d{2}-\d{2}$/.test(String(expiresAt)) || (!Number.isFinite(Date.parse(expiresAt)) || new Date(expiresAt).toISOString().slice(0,10)!==expiresAt) || expiresAt < new Date(Date.now()+330*60000).toISOString().slice(0,10))) throw new Error('Document की expiry date सही और भविष्य की होनी चाहिए।');
  const blob=await readStorageFile(uri,10 * 1024 * 1024);
  const {extension,contentType}=identifyDocument(blob,{photoOnly:documentType==='live_photo'});
  const path=`${user.id}/${makePhotoUploadKey()}.${extension}`;
  const uploaded = await supabase.storage.from('driver-documents').upload(path, blob, { contentType, upsert:false });
  if (uploaded.error) throw uploaded.error;
  const saved = await supabase.from('driver_documents').insert({ driver_id:user.id, vehicle_id:vehicleId || null, document_type:documentType, storage_path:path, review_status:'pending', expires_at:expiresAt || null }).select().single();
  if (saved.error) { await supabase.storage.from('driver-documents').remove([path]); throw saved.error; }
  const safeOcr = documentType === 'rc' && ocrData && !ocrData.error ? ocrData : null;
  if (safeOcr && String(safeOcr.rawText || '').trim()) {
    const metadata = await supabase.rpc('driver_save_rc_ocr_metadata', {
      p_document_id:saved.data.id,
      p_ocr_text:String(safeOcr.rawText || '').slice(0,20000),
      p_registration_number:safeOcr.registrationNumber || null,
      p_passenger_capacity:Number.isInteger(safeOcr.passengerCapacity) ? safeOcr.passengerCapacity : null
    });
    if (metadata.error) {
      console.warn('RC OCR unavailable; saved document remains pending for manual review.', metadata.error.message);
    }
  }
  return saved.data;
}
export async function getAdminPendingDriverDocuments() {
  await currentUser();
  return result(await supabase.rpc('admin_list_pending_driver_documents_v2'));
}
export async function reviewAdminDriverDocument(id,status,reviewNote = null) {
  await currentUser();
  if (!id || !['approved','rejected'].includes(status)) throw new Error('दस्तावेज़ और सही review status जरूरी है।');
  if (status === 'rejected' && !String(reviewNote || '').trim()) throw new Error('दस्तावेज़ Reject करने का कारण लिखें।');
  return result(await supabase.rpc('admin_review_driver_document',{p_document_id:id,p_status:status,p_review_note:reviewNote || null}));
}
export async function getDriverDocumentSignedUrl(path) {
  await currentUser();
  const response = await supabase.storage.from('driver-documents').createSignedUrl(path,300);
  if (response.error) throw response.error;
  return response.data.signedUrl;
}
export async function getAdminDriverRcDocumentUrl(driverId, vehicleId) {
  await currentUser();
  if (!driverId || !vehicleId) throw new Error('संबंधित Driver और वाहन जरूरी हैं।');
  const row = result(await supabase.from('driver_documents').select('storage_path,review_status,created_at')
    .eq('driver_id',driverId).eq('vehicle_id',vehicleId).eq('document_type','rc').order('created_at',{ascending:false}).order('id',{ascending:false}).limit(1).maybeSingle());
  if (!row?.storage_path) throw new Error('इस वाहन की RC फोटो अभी जमा नहीं हुई है।');
  const response = await supabase.storage.from('driver-documents').createSignedUrl(row.storage_path,300);
  if (response.error) throw response.error;
  return { url:response.data.signedUrl, review_status:row.review_status };
}


// Hidden Admin entry: secret is verified only by the Edge Function; Admin role is checked server-side too.
export async function verifyAdminSecretEntry(code) {
  await currentUser();
  const { data, error } = await supabase.functions.invoke('admin-secret-entry', { body: { code } });
  if (error) {
    let details = null;
    try {
      if (error.context && typeof error.context.json === 'function') details = await error.context.json();
    } catch (_ignored) {}
    const reason = typeof details?.reason === 'string' ? details.reason : 'edge_function_request_failed';
    const safeReasons = {
      auth_user_invalid: 'Auth session was not accepted by the Admin verification function.',
      secret_code_invalid: 'Admin Secret Code was rejected.',
      admin_access_rpc_error: 'Server-side Admin permission lookup failed.',
      admin_access_not_granted: 'This Auth account does not have active Owner/Operator permission.',
      request_processing_error: 'Admin verification request could not be processed.',
      edge_function_request_failed: 'Admin verification function returned an error.'
    };
    const diagnostic = new Error(safeReasons[reason] || safeReasons.edge_function_request_failed);
    diagnostic.code = details?.error_code || reason;
    throw diagnostic;
  }
  if (data?.authorized !== true) throw new Error('Admin verification was not authorized.');
  return data;
}

// Returns the current signed-in admin's own menu permissions; server remains authoritative.
export async function getMyAdminAccess() {
  await currentUser();
  return result(await supabase.rpc('get_my_admin_access'));
}


// User-scoped in-app notifications. RLS restricts both reads and updates to auth.uid().
export async function adminSendPartnerMessage(audience, recipientPhone, title, body) {
  await currentUser();
  return result(await supabase.rpc('admin_send_partner_message', {
    p_audience: audience,
    p_recipient_phone: recipientPhone || null,
    p_title: String(title || '').trim(),
    p_body: String(body || '').trim()
  }));
}

export async function getMyNotifications() {
  const user = await currentUser();
  return result(await supabase.from('notifications')
    .select('id,title,body,read_at,created_at,entity_type,entity_id,metadata')
    .eq('user_id', user.id)
    .order('created_at', { ascending: false })
    .limit(50));
}

export async function getMyUnreadNotificationCount() {
  const user = await currentUser();
  const { count, error } = await supabase.from('notifications')
    .select('id', { count: 'exact', head: true })
    .eq('user_id', user.id)
    .is('read_at', null);
  if (error) throw error;
  return count || 0;
}

export async function markMyNotificationRead(notificationId) {
  const user = await currentUser();
  if (!notificationId) throw new Error('Notification ID जरूरी है।');
  return result(await supabase.from('notifications')
    .update({ read_at: new Date().toISOString() })
    .eq('id', notificationId)
    .eq('user_id', user.id)
    .select('id')
    .single());
}

export async function getAdminPendingVehicleOwners() { await currentUser(); return result(await supabase.rpc('admin_list_pending_vehicle_owners')); }
export async function reviewAdminVehicleOwner(userId, status, note = null) { await currentUser(); return result(await supabase.rpc('admin_review_vehicle_owner', { p_user_id: userId, p_status: status, p_note: note })); }


// UNIFIED SUPPORT INBOX: private customer, driver and hotel-owner conversations with Admin.
export async function getUnifiedSupportThreads() {
  await currentUser();
  return result(await supabase.from('support_threads').select('*').order('last_message_at', { ascending: false, nullsFirst: false }).order('created_at', { ascending: false }));
}
export async function createUnifiedSupportThread({ subject, body, userRole = 'customer' }) {
  const user = await currentUser();
  const cleanSubject = String(subject || '').trim();
  const cleanBody = String(body || '').trim();
  if (!cleanSubject || !cleanBody) throw new Error('विषय और संदेश दोनों लिखें।');
  const created = result(await supabase.from('support_threads').insert({
    user_id: user.id, user_role: userRole === 'hotel' ? 'hotel' : userRole === 'driver' ? 'driver' : 'customer', subject: cleanSubject, status: 'pending'
  }).select('id').single());
  const message = await supabase.from('support_messages').insert({
    thread_id: created.id, sender_id: user.id, sender_role: userRole === 'hotel' ? 'hotel' : userRole === 'driver' ? 'driver' : 'customer', body: cleanBody
  });
  if (message.error) {
    await supabase.from('support_threads').delete().eq('id', created.id);
    throw message.error;
  }
  return created;
}
export async function getUnifiedSupportMessages(threadId) {
  await currentUser();
  if (!threadId) throw new Error('Support conversation चुनें।');
  return result(await supabase.from('support_messages').select('*').eq('thread_id', threadId).order('created_at', { ascending: true }));
}
export async function sendUnifiedSupportMessage({ threadId, body, senderRole = 'customer' }) {
  const user = await currentUser();
  const cleanBody = String(body || '').trim();
  if (!threadId || !cleanBody) throw new Error('संदेश लिखें।');
  const safeRole = senderRole === 'admin' ? 'admin' : senderRole === 'hotel' ? 'hotel' : senderRole === 'driver' ? 'driver' : 'customer';
  return result(await supabase.from('support_messages').insert({
    thread_id: threadId, sender_id: user.id, sender_role: safeRole, body: cleanBody
  }).select().single());
}

// Ask the first-line AI assistant to answer the latest customer/partner support message.
export async function requestSupportAiAnswer(threadId) {
  await currentUser();
  if (!threadId) throw new Error('Support conversation चुनें।');
  const { data, error } = await supabase.functions.invoke('support-ai-answer', { body: { thread_id: threadId } });
  if (error) throw error;
  if (data?.error) throw new Error(data.error);
  return data;
}


export async function searchApprovedReplacementDrivers(phone) {
  await currentUser();
  return result(await supabase.rpc('driver_search_approved_replacement_candidates', { p_phone: String(phone || '') }));
}
export async function getAdminVehicleDriverChangeRequests() {
  await currentUser();
  return result(await supabase.rpc('admin_list_vehicle_driver_change_requests'));
}


export async function createSharingTripPublicLiveMapLink(tripId) {
  await currentUser();
  if (!tripId) throw new Error('Sharing Trip ID जरूरी है।');
  const { data, error } = await supabase.functions.invoke('shared-trip-live-map', {
    body: { action: 'create', trip_id: tripId }
  });
  if (error) throw error;
  if (!data?.link) throw new Error(data?.error || 'Live Map link नहीं बन पाया।');
  return data;
}

export async function revokeSharingTripPublicLiveMapLink(tripId) {
  await currentUser();
  if (!tripId) throw new Error('Sharing Trip ID जरूरी है।');
  const { data, error } = await supabase.functions.invoke('shared-trip-live-map', {
    body: { action: 'revoke', trip_id: tripId }
  });
  if (error) throw error;
  if (data?.revoked !== true) throw new Error(data?.error || 'Live Map link बंद नहीं हो पाया।');
  return true;
}

// Registration uses only existing session-scoped services and private storage.
// It never marks a driver as approved; a retry resumes a pending partial record.
export async function getMyDriverRegistrationSnapshot() {
  const user=await currentUser();
  const [profile,driver,vehicles,documents]=await Promise.all([
    supabase.from('profiles').select('full_name').eq('id',user.id).maybeSingle().then(result),
    supabase.from('driver_profiles').select('*').eq('user_id',user.id).maybeSingle().then(result),
    supabase.from('vehicles').select('*').eq('driver_id',user.id).order('created_at',{ascending:false}).then(result),
    supabase.from('driver_documents').select('id,document_type,vehicle_id,storage_path,review_status,expires_at,created_at').eq('driver_id',user.id).order('created_at',{ascending:false}).then(result)
  ]);
  return {accountId:user.id,phone:user.phone||'',profile:profile||{},driver,vehicles:vehicles||[],documents:documents||[]};
}
export async function submitMyCompleteDriverRegistration(input,extractRcOcrFields) {
  const {submitDriverRegistrationFlow}=await import('./partnerRegistration.mjs');
  const original=await currentUser();
  if(input.accountId!==original.id)throw new Error('Session changed; reopen registration.');
  const guard=async()=>{if((await currentUser()).id!==original.id)throw new Error('Session changed; reopen registration.');};
  return submitDriverRegistrationFlow(input,{
    snapshot:async()=>{const s=await getMyDriverRegistrationSnapshot();if(s.accountId!==original.id)throw new Error('Session changed; reopen registration.');return s;},
    validateFile:async(type,doc)=>identifyDocument(await readStorageFile(doc.uri,10*1024*1024),{photoOnly:type==='live_photo'}),
    saveProfile:async profile=>{await guard();return upsertMyProfile(profile);},
    registerDriver:async()=>{await guard();return registerMyDriverProfile({serviceAreas:[]});},
    addVehicle:async vehicle=>{await guard();return addMyVehicle(vehicle);},
    uploadDocument:async(type,doc,vehicleId)=>{
      let ocrData=null;
      // Preserve RC OCR suggestions; manual review is still the authority.
      if(type==='rc'){
        try{
          const {default:TextRecognition}=await import('@react-native-ml-kit/text-recognition');
          const recognized=await TextRecognition.recognize(doc.uri);
          const rawText=String(recognized?.text||'').slice(0,20000);
          if(extractRcOcrFields)ocrData={rawText,...extractRcOcrFields(rawText),engine:'google_mlkit_on_device'};
        }catch(_){ /* Manual approval remains required. */ }
      }
      await guard();
      return uploadMyDriverDocument({uri:doc.uri,fileName:doc.name,documentType:type,vehicleId,expiresAt:doc.expiresAt||null,ocrData});
    }
  });
}

export async function getMyHotelRegistrationSnapshot({previews=false}={}) {
  const user=await currentUser();
  const [profile,hotels,documents,images]=await Promise.all([
    supabase.from('profiles').select('full_name').eq('id',user.id).maybeSingle().then(result),
    getMyHotels(),getMyHotelDocuments(),
    previews?getMyHotelImages():supabase.from('hotel_images').select('id,hotel_id,room_id,storage_path,image_type,approval_status').eq('owner_id',user.id).then(result)
  ]);
  return {accountId:user.id,phone:user.phone||'',profile:profile||{},hotels:hotels||[],documents:documents||[],images:images||[]};
}
export async function submitMyCompleteHotelRegistration(input) {
  const {submitHotelRegistrationFlow}=await import('./hotelRegistration.mjs');
  const original=await currentUser();
  if(original.id!==input.accountId)throw new Error('Session changed; reopen registration.');
  const guard=async()=>{if((await currentUser()).id!==original.id)throw new Error('Session changed; reopen registration.');};
  const snapshot=async()=>{const s=await getMyHotelRegistrationSnapshot();if(s.accountId!==original.id)throw new Error('Session changed; reopen registration.');return s;};
  return submitHotelRegistrationFlow(input,{
    snapshot,
    validateDocument:async(type,doc)=>identifyDocument(await readStorageFile(doc.uri,10*1024*1024),{photoOnly:type==='live_photo'}),
    validatePhoto:async file=>{if(!file?.uri||!/^[a-f0-9]{32}$/.test(file.uploadKey||''))throw friendlyError('photo_select');await prepareHotelPhoto(file);},
    saveHotel:async(id,property,existing)=>{
      await guard();
      if(!existing){
        try{return await registerMyHotel({...property,registrationId:id});}
        catch(error){const s=await snapshot();const row=s.hotels.find(h=>h.id===id&&h.approval_status==='pending');if(row)return row;throw error;}
      }
      // Only pending/rejected registrations can be edited, never an approved hotel.
      const {owner_phone,...changes}=property;
      const cleanFacilities=Array.isArray(changes.facilities)?changes.facilities:String(changes.facilities||'').split(',').map(x=>x.trim()).filter(Boolean);
      return result(await supabase.from('hotels').update({...changes,facilities:cleanFacilities,amenities:cleanFacilities,approval_status:'pending'}).eq('id',id).eq('owner_id',original.id).eq('approval_status',existing.approval_status).select(HOTEL_NON_CONTACT_COLUMNS+',hotel_rooms(*)').single());
    },
    saveRoom:async(hotelId,room,existing)=>{
      await guard();
      if(existing){
        const values=validateRoomDraft({...room,hotel_id:hotelId});
        if(Object.entries(values).every(([k,v])=>JSON.stringify(existing[k])===JSON.stringify(v)))return existing;
        if(existing.active)throw new Error('Use the hotel panel to edit an active room.');
      }
      try{return await saveMyHotelRoom({...room,hotel_id:hotelId,room_id:existing?.id||null});}
      catch(error){const s=await snapshot();const r=s.hotels.find(h=>h.id===hotelId)?.hotel_rooms?.find(r=>r.id===room.registration_room_id);if(!existing&&r)return r;throw error;}
    },
    uploadDocument:async(hotelId,type,doc)=>{await guard();return uploadMyHotelDocument({hotelId,uri:doc.uri,fileName:doc.name,documentType:type});},
    uploadPhoto:async(hotelId,roomId,file)=>{await guard();return uploadMyHotelImage({...file,hotelId,roomId,imageType:roomId?'room':'exterior',isCover:!roomId});}
  });
}
