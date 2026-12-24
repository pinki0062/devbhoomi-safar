import test from 'node:test';
import assert from 'node:assert/strict';
import {roomDraft,validateRoomDraft,allocateRoomGuests,ROOM_TYPES} from '../src/services/hotelRoomDetails.mjs';
const room={id:'r',room_type:'deluxe',total_inventory:5,max_adults:2,max_children:1,bed_type:'double',air_conditioned:false,attached_bathroom:true,hot_water:true,price_per_night:1500,gst_included:true,extra_bed_charge:300,room_facilities:['WiFi']};
test('edit retains ID, values and false choices',()=>{const draft=roomDraft('h',room);assert.equal(draft.room_id,'r');assert.equal(draft.air_conditioned,false);assert.equal(draft.total_inventory,'5');assert.deepEqual(validateRoomDraft(draft),{hotel_id:'h',...Object.fromEntries(Object.entries(room).filter(([k])=>k!=='id'))});});
test('only standardized room types and valid numeric fields',()=>{const f=roomDraft('h',room);assert.equal(ROOM_TYPES.length,7);for(const invalid of [{room_type:'delux'},{max_adults:''},{total_inventory:'0'},{price_per_night:'0'},{gst_included:null},{bed_type:''},{room_facilities:['Bogus']}])assert.throws(()=>validateRoomDraft({...f,...invalid}));});
test('new draft never copies another room ID or photos',()=>{const draft=roomDraft('h');assert.equal(draft.room_id,null);assert.deepEqual(draft.room_photos,[]);assert.equal(draft.room_type,'');});
test('guest allocation uses selected quantities and capacity',()=>{const rooms=[room,{...room,id:'b',max_adults:1,max_children:0}];const items=[{room_id:'r',quantity:2},{room_id:'b',quantity:1}];assert.deepEqual(allocateRoomGuests(items,rooms,7).map(i=>i.guests),[6,1]);assert.throws(()=>allocateRoomGuests(items,rooms,8));assert.throws(()=>allocateRoomGuests(items,rooms,2));});

import {BED_TYPES,roomTypeOptions,bedTypeOptions,roomDetailLabel,roomCapacityLabel,stepRoomCount,roomTypeLabel} from '../src/services/hotelRoomDetails.mjs';
import {readFileSync} from 'node:fs';
test('advertised category is independent of bed arrangement and per-room capacity',()=>{
  assert.equal(roomTypeLabel('deluxe'),'Deluxe Room');
  for(const lang of ['hi','en']) {
    const types=roomTypeOptions(lang);
    assert.equal(types.length,7);
    assert.ok(types.every(([key,label,meaning])=>key&&label&&meaning));
    assert.equal(types.some(([key])=>key==='king'),false);
    assert.ok(bedTypeOptions(lang).some(([key])=>key==='king'));
  }
  const king=validateRoomDraft({...roomDraft('h',room),bed_type:'king'});
  const twin=validateRoomDraft({...roomDraft('h',room),bed_type:'two_single'});
  assert.equal(king.room_type,'deluxe');assert.equal(king.max_adults,2);assert.equal(twin.max_adults,2);
  assert.notEqual(roomDetailLabel(king,'en'),roomDetailLabel(twin,'en'));
  assert.equal(roomCapacityLabel(king,'en'),'2 adults + 1 child per room');
  assert.match(roomDetailLabel(king,'en'),/King-size Bed/);
});
test('new room uses empty input values, not example prices or counts, and steppers start correctly',()=>{
  const draft=roomDraft('h');
  for(const key of ['room_type','bed_type','total_inventory','max_adults','max_children','price_per_night','extra_bed_charge']) assert.equal(draft[key],'',key);
  assert.equal(stepRoomCount('',1,1,500),'1');
  assert.equal(stepRoomCount('',-1,1,500),'1');
  assert.equal(stepRoomCount('',1,0,100),'1');
  assert.equal(stepRoomCount('0',-1,0,100),'0');
  assert.equal(stepRoomCount('500',1,1,500),'500');
  assert.equal(stepRoomCount('2',1,1,500),'3');
  assert.throws(()=>validateRoomDraft({...roomDraft('h',room),extra_bed_charge:''}));
});
test('allowed bed arrangements match the staging SQL and invalid room names cannot become beds',()=>{
  const sql=readFileSync(new URL('../supabase/pending/hotel_bed_arrangement_options.sql',import.meta.url),'utf8');
  const allowed=sql.match(/bed_type in \(([^)]+)\)/)[1].match(/'([^']+)'/g).map(s=>s.slice(1,-1));
  assert.deepEqual(allowed,BED_TYPES.map(([id])=>id));
  for(const [bed_type] of BED_TYPES) assert.equal(validateRoomDraft({...roomDraft('h',room),bed_type}).bed_type,bed_type);
  assert.throws(()=>validateRoomDraft({...roomDraft('h',room),bed_type:'deluxe'}));
});
test('hotel owner and customer listings show separate category, beds and capacity with grey dropdown examples',()=>{
  const app=readFileSync(new URL('../App.js',import.meta.url),'utf8');
  assert.match(app,/roomTypeOptions\(lang\),lang==='hi'\?'जैसे: Deluxe Room':'E.g. Deluxe Room'/);
  assert.match(app,/bedTypeOptions\(lang\),lang==='hi'\?'जैसे: 1 Double Bed':'E.g. 1 Double Bed'/);
  assert.match(app,/color:selected\?'#111318':FORM_HINT_COLOR/);
  assert.match(app,/role !== 'admin' && \['hotel_id','room_id','vehicle_id'\].includes\(field\)\) return null/);
  assert.ok((app.match(/roomDetailLabel\(/g)||[]).length>=4);
});
