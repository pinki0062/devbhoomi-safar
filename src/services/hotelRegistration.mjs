import {validateRoomDraft,roomDraft} from './hotelRoomDetails.mjs';
import {validIndianMobile} from './partnerRegistration.mjs';
export const HOTEL_CATEGORIES=['Hotel','Homestay','Lodge','Guest House','Resort','Tent / Camp','Bed & Breakfast (B&B)'];
export const HOTEL_REQUIRED_DOCS=['aadhaar','live_photo'];
export function hotelRegistrationForm(profile={},hotel={}){
 return {name:hotel.name||'',hotel_category:hotel.category||'',owner_name:hotel.owner_name||profile.full_name||'',hotel_registration_number:hotel.registration_number||'',address:hotel.address||'',address_latitude:hotel.latitude==null?'':String(hotel.latitude),address_longitude:hotel.longitude==null?'':String(hotel.longitude),address_place_id:hotel.place_id||'',hotel_facilities:Array.isArray(hotel.facilities)?hotel.facilities.join(', '):'',message:hotel.description||''};
}
export const uuidFromHex=hex=>{if(!/^[a-f0-9]{32}$/.test(hex))throw new Error('Invalid draft key');return hex.slice(0,8)+'-'+hex.slice(8,12)+'-4'+hex.slice(13,16)+'-8'+hex.slice(17,20)+'-'+hex.slice(20)};
export function currentHotelDocument(rows,hotelId,type){
 const latest=rows.filter(r=>r.hotel_id===hotelId&&r.document_type===type).sort((a,b)=>Date.parse(b.created_at||0)-Date.parse(a.created_at||0)||String(b.id||'').localeCompare(String(a.id||'')))[0];
 return latest&&['approved','pending'].includes(latest.review_status)?latest:null;
}
export const hotelPhotoRows=(rows,hotelId,roomId)=>rows.filter(r=>r.hotel_id===hotelId&&(r.room_id||null)===(roomId||null)&&r.approval_status!=='rejected');
export const photoAlreadySaved=(rows,hotelId,roomId,file)=>hotelPhotoRows(rows,hotelId,roomId).some(r=>String(r.storage_path||'').split('/').pop()?.split('.')[0]===file.uploadKey);
export const unsavedHotelPhotos=(rows,hotelId,roomId,files)=>files.filter(file=>!photoAlreadySaved(rows,hotelId,roomId,file));
export function hotelRegistrationRoom(hotelId,id,room={}){
 return {...roomDraft(hotelId,room),registration_room_id:id,room_photos:[]};
}
export function validateHotelRegistration({hotelId,form,rooms,documents,propertyPhotos},snapshot){
 if(!validIndianMobile(snapshot.phone))throw new Error('Verify your mobile number before hotel registration.');
 const name=String(form.name||'').trim(),address=String(form.address||'').trim(),owner_name=String(form.owner_name||'').trim();
 if(!name||!address||!owner_name||!HOTEL_CATEGORIES.includes(form.hotel_category))throw new Error('Hotel name, category, owner name and full address are required.');
 const lat=String(form.address_latitude??'').trim(),lng=String(form.address_longitude??'').trim();
 if(Boolean(lat)!==Boolean(lng)|| (lat&&(!Number.isFinite(Number(lat))||Math.abs(Number(lat))>90||!Number.isFinite(Number(lng))||Math.abs(Number(lng))>180)))throw new Error('Invalid hotel map location.');
 if(!rooms.length)throw new Error('Add at least one room category.');
 const existingHotel=snapshot.hotels.find(h=>h.id===hotelId);
 if(existingHotel&&existingHotel.approval_status!=='pending')throw new Error('Use the hotel panel to manage an approved hotel.');
 for(const type of HOTEL_REQUIRED_DOCS){
  if(currentHotelDocument(snapshot.documents,hotelId,type))continue;
  const doc=documents[type];
  if(!doc?.uri || (type==='live_photo'&&doc.camera!==true))throw new Error('Missing owner document: '+type);
 }
 if(!hotelPhotoRows(snapshot.images,hotelId,null).length&&!propertyPhotos.length)throw new Error('Add a property photo.');
 const ids=new Set();
 for(const room of rooms){
  if(ids.has(room.registration_room_id)||!room.registration_room_id)throw new Error('Duplicate room draft.');ids.add(room.registration_room_id);
  validateRoomDraft({...room,hotel_id:hotelId});
  const count=hotelPhotoRows(snapshot.images,hotelId,room.registration_room_id).length;
  if(count+unsavedHotelPhotos(snapshot.images,hotelId,room.registration_room_id,room.room_photos).length!==3)throw new Error('Each room needs three photos.');
 }
 return {name,category:form.hotel_category,owner_name,owner_phone:String(snapshot.phone).replace(/\D/g,'').slice(-10),registration_number:String(form.hotel_registration_number||'').trim(),facilities:form.hotel_facilities,address,description:form.message||'',latitude:lat?Number(lat):null,longitude:lng?Number(lng):null,place_id:form.address_place_id||null};
}
export async function submitHotelRegistrationFlow(input,api){
 const snapshot=await api.snapshot();
 if(snapshot.accountId!==input.accountId)throw new Error('Session changed; reopen registration.');
 const property=validateHotelRegistration(input,snapshot);
 // Validate files before any registration record or upload is created.
 for(const [type,file] of Object.entries(input.documents))if(file?.uri&&!currentHotelDocument(snapshot.documents,input.hotelId,type))await api.validateDocument(type,file);
 for(const file of unsavedHotelPhotos(snapshot.images,input.hotelId,null,input.propertyPhotos))await api.validatePhoto(file);
 for(const room of input.rooms)for(const file of unsavedHotelPhotos(snapshot.images,input.hotelId,room.registration_room_id,room.room_photos))await api.validatePhoto(file);
 const hotel=await api.saveHotel(input.hotelId,property,snapshot.hotels.find(h=>h.id===input.hotelId)||null);
 for(const type of Object.keys(input.documents)){
  if(input.documents[type]?.uri&&!currentHotelDocument(snapshot.documents,hotel.id,type))await api.uploadDocument(hotel.id,type,input.documents[type]);
 }
 for(const file of unsavedHotelPhotos(snapshot.images,hotel.id,null,input.propertyPhotos))await api.uploadPhoto(hotel.id,null,file);
 for(const room of input.rooms){
  const saved=await api.saveRoom(hotel.id,room,hotel.hotel_rooms?.find(r=>r.id===room.registration_room_id)||null);
  for(const file of unsavedHotelPhotos(snapshot.images,hotel.id,saved.id,room.room_photos))await api.uploadPhoto(hotel.id,saved.id,file);
 }
 const final=await api.snapshot();
 if(!HOTEL_REQUIRED_DOCS.every(type=>currentHotelDocument(final.documents,hotel.id,type)))throw new Error('Required hotel documents are not fully submitted.');
 if(!hotelPhotoRows(final.images,hotel.id,null).length||input.rooms.some(room=>hotelPhotoRows(final.images,hotel.id,room.registration_room_id).length<3))throw new Error('Room/property photos not fully submitted.');
 return final;
}
