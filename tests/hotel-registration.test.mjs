import test from 'node:test';
import assert from 'node:assert/strict';
import {hotelRegistrationForm,hotelRegistrationRoom,validateHotelRegistration,submitHotelRegistrationFlow,uuidFromHex} from '../src/services/hotelRegistration.mjs';
const hotelId=uuidFromHex('00000000000000000000000000000100');
const roomId=i=>uuidFromHex(String(i).padStart(32,'0'));
const photo=i=>({uri:'fixture://photo-'+i,uploadKey:String(i).padStart(32,'0')});
const room=(id,i)=>({...hotelRegistrationRoom(hotelId,id),room_type:'deluxe',total_inventory:'2',max_adults:'2',max_children:'1',bed_type:'double',air_conditioned:true,attached_bathroom:true,hot_water:true,price_per_night:'1500',gst_included:true,extra_bed_charge:'0',room_facilities:['WiFi'],room_photos:[photo(i),photo(i+1),photo(i+2)]});
const input=()=>({accountId:'owner',hotelId,form:{name:'Fixture Hotel',hotel_category:'Hotel',owner_name:'Owner',address:'Fixture address',hotel_facilities:'WiFi'},documents:{aadhaar:{uri:'fixture://aadhaar'},live_photo:{uri:'fixture://camera',camera:true}},propertyPhotos:[photo(99)],rooms:[room(roomId(1),10),room(roomId(2),20)]});
const empty=()=>({accountId:'owner',phone:'+919876543210',profile:{full_name:'Owner'},hotels:[],documents:[],images:[]});
test('initial hotel registration validates two room categories, required documents and all photos',()=>{
 const d=input();assert.equal(validateHotelRegistration(d,empty()).owner_phone,'9876543210');
 delete d.documents.aadhaar;assert.throws(()=>validateHotelRegistration(d,empty()),/Missing owner document/);
 const a=input();a.documents.live_photo.camera=false;assert.throws(()=>validateHotelRegistration(a,empty()),/Missing owner document/);
 const b=input();b.rooms[0].room_photos.pop();assert.throws(()=>validateHotelRegistration(b,empty()),/three photos/);
 const c=input();c.rooms[1].registration_room_id=c.rooms[0].registration_room_id;assert.throws(()=>validateHotelRegistration(c,empty()),/Duplicate/);
});
test('existing property details and room capacity preserve prefilled values',()=>{
 const h={name:'Hotel A',address:'Full address',category:'Homestay',owner_name:'Owner',latitude:30.2,longitude:78.3,facilities:['WiFi']};
 assert.equal(hotelRegistrationForm({},h).address_latitude,'30.2');
 const r=hotelRegistrationRoom(hotelId,roomId(1),{id:roomId(1),room_type:'double',price_per_night:1500,max_adults:2,bed_type:'two_single',gst_included:false});
 assert.equal(r.price_per_night,'1500');assert.equal(r.gst_included,false);assert.equal(r.room_id,roomId(1));
});
test('one submit pre-validates files, saves multiple rooms, and resumes interrupted upload without duplicate IDs/photos',async()=>{
 const data=empty(),events=[];let fail=photo(21).uploadKey;
 const api={snapshot:async()=>structuredClone(data),validateDocument:async()=>events.push('validate-doc'),validatePhoto:async()=>events.push('validate-photo'),
 saveHotel:async(id,property,existing)=>{events.push('hotel');if(existing)return data.hotels[0]; const h={id,...property,approval_status:'pending',hotel_rooms:[]};data.hotels.push(h);return h;},
 uploadDocument:async(id,type)=>{events.push('doc:'+type);data.documents.push({hotel_id:id,document_type:type,id:type,review_status:'pending',created_at:'2026-12-26T00:00:00Z'});},
 saveRoom:async(id,room,existing)=>{events.push('room:'+room.registration_room_id);if(existing)return existing;const r={id:room.registration_room_id};data.hotels[0].hotel_rooms.push(r);return r;},
 uploadPhoto:async(id,r,file)=>{if(file.uploadKey===fail)throw new Error('upload interruption');events.push('photo:'+file.uploadKey);data.images.push({hotel_id:id,room_id:r,storage_path:'fixture/'+id+'/'+file.uploadKey+'.jpg',approval_status:'pending'});}
 };
 await assert.rejects(submitHotelRegistrationFlow(input(),api),/interruption/);
 assert.equal(data.hotels.length,1);assert.equal(data.documents.length,2);assert.equal(data.hotels[0].hotel_rooms.length,2);
 assert.ok(events.indexOf('hotel')>events.lastIndexOf('validate-photo'));
 fail=null;const final=await submitHotelRegistrationFlow(input(),api);
 assert.equal(final.hotels.length,1);assert.equal(final.hotels[0].hotel_rooms.length,2);assert.equal(final.documents.length,2);assert.equal(final.images.length,7);
 assert.equal(events.filter(e=>e==='doc:aadhaar').length,1);assert.equal(events.filter(e=>e==='photo:'+photo(10).uploadKey).length,1);
});
