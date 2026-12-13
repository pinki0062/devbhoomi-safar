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

export async function requestOtp(phone) {
  return result(await supabase.auth.signInWithOtp({ phone }));
}
export async function verifyOtp(phone, token) {
  return result(await supabase.auth.verifyOtp({ phone, token, type: 'sms' }));
}
export async function signOut() { return result(await supabase.auth.signOut()); }

export async function upsertMyProfile(profile) {
  const user = await currentUser();
  return result(await supabase.from('profiles').upsert({
    id: user.id, phone: user.phone || profile.phone || null,
    full_name: profile.full_name || null,
    preferred_language: profile.preferred_language || 'hi'
  }, { onConflict: 'id' }).select().single());
}

export async function createTaxiBooking(input) {
  await currentUser();
  if (!input.pickup || !input.drop_location || !input.scheduled_at) throw new Error('Pickup, drop और समय जरूरी हैं।');
  const stops = Array.isArray(input.stops) ? input.stops : [];
  if (stops.length > 2) throw new Error('अधिकतम 2 बीच के Stops जोड़ सकते हैं।');
  const bookingType = input.booking_type === 'local' ? 'local' : 'outstation_personal';
  const { data, error } = await supabase.functions.invoke('google-maps-proxy', {
    body: {
      action: 'create_taxi_booking',
      booking_type: bookingType,
      vehicle_category: input.vehicle_category || null,
      pickup: input.pickup,
      drop: input.drop_location,
      scheduled_at: input.scheduled_at,
      stops,
      language: input.language || 'hi',
      pickup_latitude: input.pickup_latitude ?? null,
      pickup_longitude: input.pickup_longitude ?? null,
      drop_latitude: input.drop_latitude ?? null,
      drop_longitude: input.drop_longitude ?? null,
      pickup_place_id: input.pickup_place_id || null,
      drop_place_id: input.drop_place_id || null
    }
  });
  if (error) throw error;
  if (data?.error) throw new Error(data.error);
  if (!data?.bookingId) throw new Error('बुकिंग ID नहीं मिली। कृपया दोबारा प्रयास करें।');
  return data;
}
export async function listApprovedTourPackages() {
  return result(await supabase.from('tour_packages').select('*')
    .eq('active', true).eq('approval_status', 'approved').order('created_at', { ascending: false }));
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
export async function createParcelBooking({ pickup, drop_location, parcel_details }) {
  const user = await currentUser();
  return result(await supabase.from('parcel_bookings').insert({
    customer_id: user.id, pickup, drop_location, parcel_details, status: 'pending'
  }).select().single());
}
export async function createComplaint({ subject, description, relatedBookingId = null }) {
  const user = await currentUser();
  return result(await supabase.from('complaints').insert({
    submitted_by: user.id, subject, description, related_booking_id: relatedBookingId
  }).select().single());
}
export async function createSharedTaxiTrip(input) {
  await currentUser();
  return result(await supabase.rpc('create_sharing_trip', {
    p_vehicle_id: input.vehicleId, p_pickup: input.pickup,
    p_drop_location: input.dropLocation, p_departure_at: input.departureAt,
    p_total_seats: input.totalSeats, p_fare_per_seat: input.farePerSeat
  }));
}
export async function bookSharingSeats(tripId, seats) {
  await currentUser();
  return result(await supabase.rpc('book_sharing_seats', { p_trip_id: tripId, p_seats: seats }));
}
export async function cancelSharingBooking(bookingId) {
  await currentUser();
  return result(await supabase.rpc('cancel_sharing_booking', { p_booking_id: bookingId }));
}
export async function getMyTaxiBookings() {
  const user = await currentUser();
  return result(await supabase.from('bookings').select('*').eq('customer_id', user.id).order('created_at', { ascending: false }));
}
export async function getMyHotelBookings() {
  const user = await currentUser();
  return result(await supabase.from('hotel_booking_groups').select('*,hotel_booking_items(*)')
    .eq('customer_id', user.id).order('created_at', { ascending: false }));
}
export async function getMyTourBookings() {
  const user = await currentUser();
  return result(await supabase.from('tour_bookings').select('*').eq('customer_id', user.id).order('created_at', { ascending: false }));
}
export async function getMyParcelBookings() {
  const user = await currentUser();
  return result(await supabase.from('parcel_bookings').select('*').eq('customer_id', user.id).order('created_at', { ascending: false }));
}
export async function getAvailableHotels() {
  const hotels = result(await supabase.from('hotels')
    .select('*,hotel_rooms(*),hotel_images(*)')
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
      hotel_images: visibleImages,
      cover_image_url: visibleImages.find(image => image.is_cover)?.image_url || visibleImages[0]?.image_url || null
    };
  }));
}
export async function getAvailableSharedTrips() {
  return result(await supabase.from('shared_taxi_trips').select('*')
    .eq('status', 'open').gt('available_seats', 0).gte('departure_at', new Date().toISOString())
    .order('departure_at', { ascending: true }));
}


// DRIVER: self-registration and vehicle records. Admin approval remains separate.
export async function registerMyDriverProfile({ serviceAreas = [] }) {
  const user = await currentUser();
  const existing = result(await supabase.from('driver_profiles').select('*').eq('user_id', user.id).maybeSingle());
  if (existing) {
    return result(await supabase.from('driver_profiles').update({
      service_areas: serviceAreas
    }).eq('user_id', user.id).select().single());
  }
  return result(await supabase.from('driver_profiles').insert({
    user_id: user.id, verification_status: 'pending', service_areas: serviceAreas, online: false
  }).select().single());
}
export async function addMyVehicle({ category, make_model, registration_number, seats }) {
  const user = await currentUser();
  return result(await supabase.from('vehicles').insert({
    driver_id: user.id, category, make_model: make_model || null,
    registration_number, seats: Number(seats), active: false
  }).select().single());
}
export async function getMyVehicles() {
  const user = await currentUser();
  return result(await supabase.from('vehicles').select('*').eq('driver_id', user.id).order('created_at', { ascending: false }));
}
export async function getMyDriverProfile() {
  const user = await currentUser();
  return result(await supabase.from('driver_profiles').select('*').eq('user_id', user.id).maybeSingle());
}

// HOTEL OWNER: submit a hotel and room records; public listing still requires admin approval.
export async function registerMyHotel({ name, address, description = '' }) {
  const user = await currentUser();
  return result(await supabase.from('hotels').insert({
    owner_id: user.id, name, address, description, approval_status: 'pending'
  }).select().single());
}
export async function addHotelRoom({ hotelId, roomType, totalInventory, pricePerNight }) {
  await currentUser();
  return result(await supabase.from('hotel_rooms').insert({
    hotel_id: hotelId, room_type: roomType, total_inventory: Number(totalInventory),
    price_per_night: Number(pricePerNight), active: true
  }).select().single());
}
export async function getMyHotels() {
  const user = await currentUser();
  return result(await supabase.from('hotels').select('*,hotel_rooms(*)').eq('owner_id', user.id).order('created_at', { ascending: false }));
}

// HOTEL OWNER: upload a photo to the private bucket. The database/storage
// policies keep the file in the owner's folder and create a pending review row.
export async function uploadMyHotelImage({ hotelId, uri, fileName, imageType = 'gallery', isCover = false }) {
  const user = await currentUser();
  if (!hotelId || !uri) throw new Error('होटल और फोटो दोनों चुनना जरूरी है।');

  const hotel = result(await supabase.from('hotels').select('id,owner_id')
    .eq('id', hotelId).eq('owner_id', user.id).single());
  if (!hotel) throw new Error('यह होटल आपके खाते से जुड़ा नहीं है।');

  const cleanName = (fileName || `hotel-${Date.now()}.jpg`).replace(/[^a-zA-Z0-9._-]/g, '_');
  const extension = (cleanName.split('.').pop() || 'jpg').toLowerCase();
  const contentType = extension === 'png' ? 'image/png' : extension === 'webp' ? 'image/webp' : 'image/jpeg';
  const storagePath = `${user.id}/${hotelId}/${Date.now()}-${cleanName}`;
  const response = await fetch(uri);
  if (!response.ok) throw new Error('फोन से फोटो पढ़ी नहीं जा सकी।');
  const fileBody = await response.blob();

  const upload = await supabase.storage.from('hotel-images').upload(storagePath, fileBody, {
    contentType, upsert: false
  });
  if (upload.error) throw upload.error;

  const saved = await supabase.from('hotel_images').insert({
    hotel_id: hotelId,
    owner_id: user.id,
    storage_path: storagePath,
    image_type: imageType,
    is_cover: Boolean(isCover),
    approval_status: 'pending'
  }).select().single();

  if (saved.error) {
    // Avoid leaving an unreferenced private file if metadata insertion fails.
    await supabase.storage.from('hotel-images').remove([storagePath]);
    throw saved.error;
  }
  return saved.data;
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

  const cleanName = (fileName || `hotel-document-${Date.now()}.pdf`).replace(/[^a-zA-Z0-9._-]/g, '_');
  const extension = (cleanName.split('.').pop() || '').toLowerCase();
  const mimeTypes = {
    pdf: 'application/pdf', jpg: 'image/jpeg', jpeg: 'image/jpeg',
    png: 'image/png', webp: 'image/webp'
  };
  const contentType = mimeTypes[extension];
  if (!contentType) throw new Error('कृपया PDF, JPG, PNG या WEBP फाइल अपलोड करें।');

  const storagePath = `${user.id}/${hotelId}/${Date.now()}-${cleanName}`;
  const response = await fetch(uri);
  if (!response.ok) throw new Error('फोन से दस्तावेज़ पढ़ा नहीं जा सका।');
  const fileBody = await response.blob();
  if (fileBody.size > 10 * 1024 * 1024) throw new Error('दस्तावेज़ का आकार 10 MB से कम रखें।');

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
  return result(await supabase.from('hotel_booking_groups').select('*,hotel_booking_items(*)')
    .in('hotel_id', hotels.map(h => h.id)).order('created_at', { ascending: false }));
}
export async function confirmHotelOwnerBooking(groupId) {
  await currentUser();
  return result(await supabase.rpc('hotel_owner_confirm_booking', { p_group_id: groupId }));
}
export async function rejectHotelOwnerBooking(groupId) {
  await currentUser();
  return result(await supabase.rpc('hotel_owner_reject_booking', { p_group_id: groupId }));
}

// ADMIN: existing secured RPCs perform approval changes.
export async function getAdminPendingDrivers() {
  await currentUser();
  return result(await supabase.from('driver_profiles').select('*').eq('verification_status', 'pending'));
}
export async function getAdminPendingHotels() {
  await currentUser();
  return result(await supabase.from('hotels').select('*').eq('approval_status', 'pending'));
}
export async function setAdminDriverStatus(driverId, status) {
  await currentUser();
  return result(await supabase.rpc('admin_set_driver_status', { p_driver_id: driverId, p_status: status }));
}
export async function setAdminHotelStatus(hotelId, status) {
  await currentUser();
  return result(await supabase.rpc('admin_set_hotel_status', { p_hotel_id: hotelId, p_status: status }));
}
export async function getAdminFareRules() {
  await currentUser();
  return result(await supabase.from('fare_rules').select('*').order('created_at', { ascending: false }));
}
export async function getAdminBookings() {
  await currentUser();
  return result(await supabase.from('bookings').select('*').order('created_at', { ascending: false }).limit(100));
}
export async function getAdminComplaints() {
  await currentUser();
  return result(await supabase.from('complaints').select('*').order('created_at', { ascending: false }).limit(100));
}


export async function getMyRoomInventory(roomId, fromDate = new Date().toISOString().slice(0, 10), days = 30) {
  await currentUser();
  if (!roomId) throw new Error('पहले कमरा चुनें।');
  const end = new Date(`${fromDate}T00:00:00`);
  if (Number.isNaN(end.getTime())) throw new Error('तारीख YYYY-MM-DD में भरें।');
  end.setDate(end.getDate() + Math.max(1, Math.min(Number(days) || 30, 90)));
  const toDate = end.toISOString().slice(0, 10);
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
  return result(await supabase.from('fare_rules').insert({
    area_type: input.area_type, vehicle_category: input.vehicle_category,
    base_fare: Number(input.base_fare), per_km: Number(input.per_km),
    waiting_rate: Number(input.waiting_rate || 0), night_rate: Number(input.night_rate || 0),
    active_from: input.active_from, active: true
  }).select().single());
}

// ADMIN: advertisements are created inactive and require approval before display.
export async function getAdminAds() {
  await currentUser();
  return result(await supabase.rpc('admin_list_ads'));
}
export async function createAdminAd(input) {
  await currentUser();
  return result(await supabase.rpc('admin_create_ad', {
    p_advertiser_type: input.advertiser_type, p_title: input.title,
    p_image_path: input.image_path || null, p_message: input.message || null,
    p_start_at: input.start_at, p_end_at: input.end_at
  }));
}
export async function setAdminAdStatus(adId, status) {
  await currentUser();
  return result(await supabase.rpc('admin_set_ad_status', { p_ad_id: adId, p_status: status }));
}

export async function getAdminProfiles() {
  await currentUser();
  return result(await supabase.from('profiles').select('id,full_name,phone,account_status,created_at')
    .order('created_at', { ascending: false }).limit(100));
}

// ADMIN: review private hotel media through server-side admin-checked RPCs.
export async function getAdminPendingHotelImages() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_list_pending_hotel_images'));
  return Promise.all((rows || []).map(async row => {
    const { data, error } = await supabase.storage.from('hotel-images').createSignedUrl(row.storage_path, 15 * 60);
    return { ...row, preview_url: error ? null : data?.signedUrl || null };
  }));
}
export async function setAdminHotelImageStatus(imageId, status) {
  await currentUser();
  return result(await supabase.rpc('admin_set_hotel_image_status', { p_image_id: imageId, p_status: status }));
}
export async function getAdminPendingHotelDocuments() {
  await currentUser();
  const rows = result(await supabase.rpc('admin_list_pending_hotel_documents'));
  return Promise.all((rows || []).map(async row => {
    const { data, error } = await supabase.storage.from('hotel-documents').createSignedUrl(row.storage_path, 15 * 60);
    return { ...row, preview_url: error ? null : data?.signedUrl || null };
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
    attachmentPath = `${user.id}/${thread}/${Date.now()}-${safeName}`;
    const response = await fetch(attachment.uri);
    if (!response.ok) throw new Error('Attachment file पढ़ी नहीं जा सकी।');
    const blob = await response.blob();
    const up = await supabase.storage.from('hotel-chat-private').upload(attachmentPath, blob, {
      contentType: attachment.mimeType || 'application/octet-stream', upsert: false
    });
    if (up.error) throw up.error;
    attachmentName = attachment.name || safeName;
    attachmentType = attachment.mimeType || 'application/octet-stream';
  }
  if (!String(body || '').trim() && !attachmentPath) throw new Error('Message या attachment जरूरी है।');
  const inserted = result(await supabase.from('hotel_support_messages').insert({
    thread_id: thread, sender_id: user.id, body: String(body || '').trim() || null,
    attachment_path: attachmentPath, attachment_name: attachmentName, attachment_mime: attachmentType
  }).select().single());
  await supabase.from('hotel_support_threads').update({ updated_at: new Date().toISOString() }).eq('id', thread);
  return inserted;
}
export async function getHotelChatAttachmentUrl(path) {
  await currentUser();
  const { data, error } = await supabase.storage.from('hotel-chat-private').createSignedUrl(path, 15 * 60);
  if (error) throw error;
  return data.signedUrl;
}

// ADMIN DASHBOARD: compact live counts from existing secured/readable resources.
export async function getAdminDashboardSummary() {
  await currentUser();
  const [drivers, hotels, images, documents, bookings, complaints, profiles] = await Promise.all([
    getAdminPendingDrivers(), getAdminPendingHotels(),
    getAdminPendingHotelImages(), getAdminPendingHotelDocuments(),
    getAdminBookings(), getAdminComplaints(), getAdminProfiles()
  ]);
  return {
    pendingDrivers: (drivers || []).length,
    pendingHotels: (hotels || []).length,
    pendingHotelPhotos: (images || []).length,
    pendingHotelDocuments: (documents || []).length,
    recentBookings: (bookings || []).length,
    openComplaints: (complaints || []).filter(x => !['resolved','closed'].includes(String(x.status || '').toLowerCase())).length,
    recentUsers: (profiles || []).length
  };
}


// OWNER ONLY: manage Admin Operator accounts through database-checked RPCs.
export async function getAdminOperatorAccounts() {
  await currentUser();
  return result(await supabase.rpc('admin_owner_list_accounts'));
}
export async function saveAdminOperator({ userId, permissions, active = true }) {
  await currentUser();
  return result(await supabase.rpc('admin_owner_upsert_operator', {
    p_user_id: userId, p_permission_set: permissions, p_active: active
  }));
}
export async function setAdminOperatorActive(userId, active) {
  await currentUser();
  return result(await supabase.rpc('admin_owner_set_operator_active', { p_user_id: userId, p_active: active }));
}
