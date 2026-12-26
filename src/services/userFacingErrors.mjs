// Never present raw backend responses, identifiers, signed URLs or technical details.
const messages = {
  generic: ['अभी काम पूरा नहीं हो पाया। जानकारी जाँचें और दोबारा कोशिश करें।','Unable to complete this action. Check your details and try again.'],
  network: ['इंटरनेट कनेक्शन जाँचें और दोबारा कोशिश करें।','Check your internet connection and try again.'],
  login: ['अपनी पहचान की पुष्टि करने के लिए दोबारा लॉगिन करें।','Please sign in again to verify your identity.'],
  denied: ['इस काम की अनुमति आपके खाते में नहीं है।','Your account does not have permission for this action.'],
  duplicate: ['यह जानकारी पहले से सेव है। सूची ताज़ा करके देखें।','This information is already saved. Refresh the list to check.'],
  invalid: ['भरी हुई जानकारी या चुने हुए विकल्प जाँचें।','Check the information and selected options.'],
  route_area_unverified:['इस मार्ग का Pickup/Return सेवा क्षेत्र अभी सत्यापित नहीं है। बुकिंग की पुष्टि नहीं हुई।','Pickup or return service area is not yet verified. No booking has been confirmed.'],
  route_provider_unavailable:['मुफ्त मार्ग सेवा अभी उपलब्ध नहीं है। कृपया बाद में कोशिश करें।','The free route service is not currently available. Please try again later.'],
  route_return_time:['वापसी का समय जाने की यात्रा पूरी होने के बाद रखें।','Choose a return departure after the outbound journey ends.'],
  route_stop_unverified:['बीच के सभी Stop सत्यापित सेवा क्षेत्र में होने चाहिए।','Every intermediate stop must be in a verified service area.'],
  route_invalid:['मार्ग, तारीख और उपलब्ध वाहन की जानकारी जाँचें।','Check the route, dates and available vehicle.'],
  route_quota:['मार्ग सेवा की सीमा अभी पूरी हो गई है। बाद में कोशिश करें।','The route service limit has been reached. Try again later.'],
  route_unavailable:['मार्ग या उपलब्ध वाहन की पुष्टि नहीं हो सकी। बुकिंग की पुष्टि नहीं हुई।','Route or vehicle availability could not be confirmed. No booking has been confirmed.'],
  sharing_search_required: ['Sharing Taxi खोजने के लिए From, To और यात्रा की तारीख भरें।','Enter pickup, destination and travel date to search for sharing taxis.'],
  photo_format: ['JPG, JPEG, PNG या WEBP की सही फोटो चुनें।','Choose a valid JPG, JPEG, PNG or WEBP photo.'],
  photo_large: ['फोटो बहुत बड़ी है। छोटी फोटो चुनें।','The photo is too large. Choose a smaller photo.'],
  photo_read: ['फोटो नहीं पढ़ी जा सकी। दूसरी फोटो चुनें।','Unable to read the photo. Choose another photo.'],
  photo_unavailable: ['फोटो भेजने की सेवा अभी उपलब्ध नहीं है। बाद में कोशिश करें।','Photo upload is temporarily unavailable. Try again later.'],
  permission: ['फोटो लेने या चुनने के लिए फोन की अनुमति दें।','Allow camera or photo library access in your phone settings.'],
  hotel_select: ['पहले अपना होटल चुनें।','Select your hotel first.'],
  room_select: ['फोटो के लिए सही कमरा चुनें।','Select the correct room for this photo.'],
  photo_select: ['पहले फोटो चुनें।','Choose a photo first.'],
  photo_limit: ['एक कमरे की अधिकतम 3 फोटो जोड़ सकते हैं।','You can add up to 3 photos per room.'],
  room_type: ['कमरे की श्रेणी चुनें, जैसे डीलक्स।','Choose a room category, for example Deluxe.'],
  bed_type: ['बिस्तरों की वास्तविक व्यवस्था चुनें।','Choose the actual bed arrangement.'],
  room_choices: ['एसी, संलग्न बाथरूम, गर्म पानी और जीएसटी के विकल्प चुनें।','Select AC, attached bathroom, hot water and GST options.'],
  room_total: ['इस श्रेणी के कमरों की संख्या 1 से 500 भरें।','Enter the number of rooms in this category (1–500).'],
  room_adults: ['प्रति कमरे वयस्कों की संख्या 1 से 100 भरें।','Enter adults per room (1–100).'],
  room_children: ['प्रति कमरे बच्चों की संख्या 0 से 100 भरें।','Enter children per room (0–100).'],
  room_rate: ['प्रति रात का सही किराया भरें।','Enter a valid nightly room rate.'],
  extra_bed: ['अतिरिक्त बिस्तर का शुल्क भरें; शुल्क नहीं है तो 0 भरें।','Enter the extra-bed charge, or 0 if there is no charge.'],
};
export function friendlyError(publicCode) {
  const error = new Error(publicCode);
  error.publicCode = publicCode;
  return error;
}
export function userErrorMessage(error, lang = 'hi') {
  const s = String(error?.message || '');
  const code = String(error?.code || error?.statusCode || error?.status || '');
  let key = Object.hasOwn(messages, error?.publicCode) ? error.publicCode : null;
  if (!key) {
    if (/network request failed|failed to fetch|network error|timeout|timed out|offline|connection|fetch failed/i.test(s)) key='network';
    else if (/session.*missing|jwt.*expir|not authenticated|पहले.*लॉगिन/i.test(s) || code==='401') key='login';
    else if (/mime type|unsupported.*(?:image|media)|invalid.*image/i.test(s)) key='photo_format';
    else if (/bucket not found|storage.*unavailable/i.test(s)) key='photo_unavailable';
    else if (/too large|payload too large/i.test(s) || code==='413') key='photo_large';
    else if (code==='23505' || /duplicate key|already exists/i.test(s)) key='duplicate';
    else if (code==='42501' || code==='403' || /row.level security|permission denied/i.test(s)) key='denied';
    else if (code==='23514' || code==='22P02' || code==='23502' || /check constraint|invalid input syntax/i.test(s)) key='invalid';
  }
  // Preserve existing deliberate local validation text in its own language only.
  // Database/server Error objects (code/details/hint/status) never qualify.
  if (!key && error instanceof Error && !error.code && !error.status && !error.statusCode && !error.details && !error.hint &&
      /^[\p{L}\p{N}\p{M}\s,.!?।()–—₹%+/:-]{1,240}$/u.test(s) &&
      !/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b|https?:|\.\w{2,5}\b|\b(?:uuid|sql|supabase|rpc|schema|constraint|storage|bucket|token|server|column|table|exception|error|undefined|null|function|relation|failed|invalid input)\b/i.test(s) &&
      (lang==='hi' ? /[\u0900-\u097f]/.test(s) : !/[\u0900-\u097f]/.test(s) && /^(please|enter|select|choose|add|provide|check|you |at least|at most|only |try )/i.test(s))) return s;
  return messages[key || 'generic'][lang==='hi'?0:1];
}
