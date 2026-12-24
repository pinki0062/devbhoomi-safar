export const ROOM_TYPES = [
  ['single','Single'], ['double','Double'], ['triple','Triple'],
  ['family','Family 4 Bed'], ['dormitory','Dormitory'], ['deluxe','Deluxe'], ['super_deluxe','Super Deluxe']
];
export const BED_TYPES = [['single','Single Bed'],['double','Double Bed'],['two_single','2 Single Beds']];
export const ROOM_FACILITIES = ['TV','WiFi','Parking','Food','Room Heater','Balcony','River View'];
export const roomTypeLabel = value => ROOM_TYPES.find(([key]) => key === value)?.[1] || value || 'Room';
export function roomDraft(hotelId, room = {}) {
  return { hotel_id: hotelId, room_id: room.id || null, room_type: room.room_type || '',
    total_inventory: String(room.total_inventory ?? 1), max_adults: String(room.max_adults ?? ''),
    max_children: String(room.max_children ?? ''), bed_type: room.bed_type || '',
    air_conditioned: room.air_conditioned ?? null, attached_bathroom: room.attached_bathroom ?? null,
    hot_water: room.hot_water ?? null, price_per_night: String(room.price_per_night ?? ''),
    gst_included: room.gst_included ?? null, extra_bed_charge: String(room.extra_bed_charge ?? '0'),
    room_facilities: Array.isArray(room.room_facilities) ? room.room_facilities : [], room_photos: [] };
}
export function validateRoomDraft(form) {
  const integer = (key, min, max) => {
    const raw = String(form[key] ?? '').trim(); const n = Number(raw);
    if (!/^\d+$/.test(raw) || !Number.isInteger(n) || n < min || n > max) throw new Error('कमरों और मेहमानों की सही संख्या भरें।');
    return n;
  };
  const money = (key, min) => {
    const raw = String(form[key] ?? '').trim(); const n = Number(raw);
    if (!/^\d+(\.\d{1,2})?$/.test(raw) || !Number.isFinite(n) || n < min || n > 999999) throw new Error('सही किराया और Extra Bed Charge भरें।');
    return n;
  };
  if (!form.hotel_id || !ROOM_TYPES.some(([key]) => key === form.room_type)) throw new Error('अपना होटल और Room Type चुनें।');
  if (!BED_TYPES.some(([key]) => key === form.bed_type)) throw new Error('Bed Type चुनें।');
  for (const key of ['air_conditioned','attached_bathroom','hot_water','gst_included']) {
    if (typeof form[key] !== 'boolean') throw new Error('AC, Bathroom, Hot Water और GST का विकल्प चुनें।');
  }
  const facilities = [...new Set(form.room_facilities || [])];
  if (facilities.some(value => !ROOM_FACILITIES.includes(value))) throw new Error('सही सुविधाएँ चुनें।');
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
