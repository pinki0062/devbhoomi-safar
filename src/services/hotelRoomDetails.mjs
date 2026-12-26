import { friendlyError } from './userFacingErrors.mjs';
// Stored room type is the advertised listing category, not the bed arrangement
// or exact capacity. Keep the seven approved IDs compatible with existing rows.
export const ROOM_TYPES = [
  ['single','Single Room'], ['double','Double Room'], ['triple','Triple Room'],
  ['family','Family 4 Bed Room'], ['dormitory','Dormitory'], ['deluxe','Deluxe Room'], ['super_deluxe','Super Deluxe Room']
];
export const BED_TYPES = [
  ['single','1 Single Bed'],['double','1 Double Bed'],['two_single','2 Single Beds'],
  ['king','1 King-size Bed'],['queen','1 Queen-size Bed'],['three_single','3 Single Beds'],
  ['four_single','4 Single Beds'],['two_double','2 Double Beds'],['double_two_single','1 Double + 2 Single Beds'],['bunk','Bunk Beds']
];
const roomMeaning = {
  single:['साधारण कमरा, आम तौर पर एक व्यक्ति के लिए।','Standard listing, typically for one guest.'],
  double:['साधारण कमरा, आम तौर पर दो लोगों के लिए; बिस्तर अलग चुनें।','Standard listing, typically for two guests; choose the actual beds separately.'],
  triple:['साधारण कमरा, आम तौर पर तीन लोगों के लिए।','Standard listing, typically for three guests.'],
  family:['परिवार के लिए 4-bed श्रेणी; वास्तविक क्षमता और बेड नीचे चुनें।','Family 4-bed category; select actual capacity and beds below.'],
  dormitory:['साझा छात्रावास जैसा कमरा; क्षमता और बेड व्यवस्था अलग दर्ज करें।','Shared dormitory-style room; specify capacity and beds separately.'],
  deluxe:['होटल का Deluxe श्रेणी वाला कमरा; कितने लोग और कौन-सा बेड है, नीचे चुनें।','Your hotel’s Deluxe category; set the actual capacity and bed type below.'],
  super_deluxe:['होटल की Super Deluxe श्रेणी; क्षमता अपने आप तय नहीं होती।','Your hotel’s Super Deluxe category; does not automatically set capacity.']
};
const bedHindi = {single:'1 सिंगल बेड',double:'1 डबल बेड',two_single:'2 अलग सिंगल बेड',king:'1 किंग-साइज़ बेड',queen:'1 क्वीन-साइज़ बेड',three_single:'3 अलग सिंगल बेड',four_single:'4 अलग सिंगल बेड',two_double:'2 डबल बेड',double_two_single:'1 डबल + 2 सिंगल बेड',bunk:'बंक बेड (ऊपर-नीचे)'};
export const ROOM_FACILITIES = ['TV','WiFi','Parking','Food','Room Heater','Balcony','River View'];
const roomHindi={single:'सिंगल कमरा',double:'डबल कमरा',triple:'ट्रिपल कमरा',family:'परिवार का 4-बेड कमरा',dormitory:'साझा डॉरमिटरी',deluxe:'डीलक्स कमरा',super_deluxe:'सुपर डीलक्स कमरा',extra_bed:'अतिरिक्त बिस्तर (पुरानी श्रेणी)'};
export const roomTypeLabel = (value,lang='en') => lang==='hi'?(roomHindi[value]||'कमरा'):(ROOM_TYPES.find(([key])=>key===value)?.[1]||(value==='extra_bed'?'Extra Bed (legacy)':'Room'));
export const bedTypeLabel = (value,lang='en') => (lang==='hi'?bedHindi[value]:BED_TYPES.find(([key])=>key===value)?.[1]) || null;
export function roomTypeOptions(lang='hi') {return ROOM_TYPES.map(([key,name])=>[key,lang==='hi'?roomHindi[key]:name,roomMeaning[key][lang==='hi'?0:1]]);}
export function bedTypeOptions(lang='hi') {return BED_TYPES.map(([key,name])=>[key,lang==='hi'?bedHindi[key]:name]);}
export function roomCapacityLabel(room,lang='hi') {
  if(room.max_adults==null||room.max_children==null)return '';
  return lang==='hi'?`${room.max_adults} वयस्क + ${room.max_children} बच्चे प्रति कमरा`:`${room.max_adults} ${Number(room.max_adults)===1?'adult':'adults'} + ${room.max_children} ${Number(room.max_children)===1?'child':'children'} per room`;
}
export function roomDetailLabel(room,lang='hi') {
  return [roomCapacityLabel(room,lang),bedTypeLabel(room.bed_type,lang)].filter(Boolean).join(' · ');
}
export function stepRoomCount(raw,delta,min,max) {
  const text=String(raw??'').trim(), current=/^\d+$/.test(text)?Number(text):null;
  return String(Math.max(min,Math.min(max,current===null?(delta>0?Math.max(1,min):min):current+delta)));
}
export function roomDraft(hotelId, room = {}) {
  return { hotel_id: hotelId, room_id: room.id || null, room_type: room.room_type || '',
    total_inventory: String(room.total_inventory ?? ''), max_adults: String(room.max_adults ?? ''),
    max_children: String(room.max_children ?? ''), bed_type: room.bed_type || '',
    air_conditioned: room.air_conditioned ?? null, attached_bathroom: room.attached_bathroom ?? null,
    hot_water: room.hot_water ?? null, price_per_night: String(room.price_per_night ?? ''),
    gst_included: room.gst_included ?? null, extra_bed_charge: String(room.extra_bed_charge ?? ''),
    room_facilities: Array.isArray(room.room_facilities) ? room.room_facilities : [], room_photos: [] };
}
export function validateRoomDraft(form) {
  const integer = (key, min, max) => {
    const raw = String(form[key] ?? '').trim(); const n = Number(raw);
    if (!/^\d+$/.test(raw) || !Number.isInteger(n) || n < min || n > max) throw friendlyError(({total_inventory:'room_total',max_adults:'room_adults',max_children:'room_children'}[key]||'invalid'));
    return n;
  };
  const money = (key, min) => {
    const raw = String(form[key] ?? '').trim(); const n = Number(raw);
    if (!/^\d+(\.\d{1,2})?$/.test(raw) || !Number.isFinite(n) || n < min || n > 999999) throw friendlyError(key==='price_per_night'?'room_rate':'extra_bed');
    return n;
  };
  if (!form.hotel_id) throw friendlyError('hotel_select');
  if (!ROOM_TYPES.some(([key]) => key === form.room_type)) throw friendlyError('room_type');
  if (!BED_TYPES.some(([key]) => key === form.bed_type)) throw friendlyError('bed_type');
  for (const key of ['air_conditioned','attached_bathroom','hot_water','gst_included']) {
    if (typeof form[key] !== 'boolean') throw friendlyError('room_choices');
  }
  const facilities = [...new Set(form.room_facilities || [])];
  if (facilities.some(value => !ROOM_FACILITIES.includes(value))) throw friendlyError('invalid');
  return { hotel_id:form.hotel_id,room_type:form.room_type,total_inventory:integer('total_inventory',1,500),
    max_adults:integer('max_adults',1,100),max_children:integer('max_children',0,100),bed_type:form.bed_type,
    air_conditioned:form.air_conditioned,attached_bathroom:form.attached_bathroom,hot_water:form.hot_water,
    price_per_night:money('price_per_night',0.01),gst_included:form.gst_included,extra_bed_charge:money('extra_bed_charge',0),
    room_facilities:facilities };
}
export function allocateRoomGuests(items, rooms, guests) {
  if (!Number.isInteger(guests) || guests < 1 || !items.length) throw new Error('मेहमान और कमरे चुनें।');
  const allocation = items.map(item => {
    const quantity = Number(item.quantity);
    const room = rooms.find(r => r.id === item.room_id);
    if (!room || !Number.isInteger(quantity) || quantity < 1 || quantity > Number(room.total_inventory)) throw new Error('कमरों की संख्या सही चुनें।');
    const capacity = room.max_adults == null ? Infinity : quantity * (Number(room.max_adults) + Number(room.max_children || 0));
    return { ...item, quantity, guests:quantity, capacity };
  });
  let remaining = guests - allocation.reduce((sum,item)=>sum+item.guests,0);
  if (remaining < 0) throw new Error('हर कमरे के लिए कम से कम एक मेहमान होना चाहिए।');
  for (const item of allocation) { const extra = Math.min(item.capacity-item.guests,remaining); item.guests += extra; remaining -= extra; }
  if (remaining) throw new Error('चुने कमरों में इतने मेहमान नहीं रुक सकते।');
  return allocation.map(({capacity,...item})=>item);
}
