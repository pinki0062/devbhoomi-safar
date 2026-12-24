import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { identifyPhoto, photoResizePlan, makePhotoUploadKey } from '../src/services/photoBinary.mjs';
import { userErrorMessage, friendlyError } from '../src/services/userFacingErrors.mjs';
import { hotelSubtitle, hotelName } from '../src/services/hotelPresentation.mjs';

const buffer = values => Uint8Array.from(values).buffer;
test('real binary signatures select exact photo MIME; file extensions are not trusted',()=>{
  assert.deepEqual(identifyPhoto(buffer([255,216,255,224])),{extension:'jpg',contentType:'image/jpeg'});
  assert.equal(identifyPhoto(buffer([137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,1,0,0,0,1])).contentType,'image/png');
  for(const chunk of ['VP8 ','VP8L','VP8X']) assert.equal(identifyPhoto(buffer([...Buffer.from('RIFF'),0,0,0,0,...Buffer.from('WEBP'+chunk),0,0,0,0])).contentType,'image/webp');
  for(const input of [[],[0,0,0,0],Array.from(Buffer.from('text/plain'))]) assert.throws(()=>identifyPhoto(buffer(input)));
});
test('large photos request aspect-preserving resize or compression; small originals stay unchanged',()=>{
  assert.equal(photoResizePlan(1200,900,1000000),null);
  assert.deepEqual(photoResizePlan(3000,1000,1000000),{width:1800});
  assert.deepEqual(photoResizePlan(1000,3000,1000000),{height:1800});
  assert.deepEqual(photoResizePlan(800,600,3000000),{});
  assert.deepEqual(photoResizePlan(undefined,undefined,10000),{});
});
test('photo keys avoid names and are unique within the selection flow',()=>{
  const keys=Array.from({length:100},()=>makePhotoUploadKey());assert.equal(new Set(keys).size,100);assert.ok(keys.every(k=>/^[a-f0-9]{32}$/.test(k)));
});
test('raw internal errors cannot reach user and bilingual messages are available',()=>{
  const uuid='89d712c2-9d03-456d-aed0-38400540fbd4';
  for(const lang of ['hi','en']) for(const err of [{message:'new row for relation hotel_rooms violates check constraint hotel_rooms_room_type_check',code:'23514'},{message:'mime type text/plain is not supported'},{message:'Bucket not found'},new Error('Network request failed'),new Error(uuid),friendlyError('room_select')]) {
    const message=userErrorMessage(err,lang);assert.ok(message);assert.doesNotMatch(message,/hotel_rooms|text\/plain|Bucket not found|89d712c2|Network request failed|room_select/i);
    if(lang==='en') assert.doesNotMatch(message,/[\u0900-\u097f]/); else assert.match(message,/[\u0900-\u097f]/);
  }
  assert.match(userErrorMessage(friendlyError('room_type'),'en'),/room category/);
});
test('hotel cards display real address and localized status; UUID-only data never appears',()=>{
  const h={approval_status:'pending',address:'Uttarkashi'};
  assert.equal(hotelSubtitle(h,'en'),'Pending approval · Uttarkashi');
  assert.equal(hotelSubtitle(h,'hi'),'मंजूरी बाकी · Uttarkashi');
  assert.equal(hotelSubtitle({...h,address:'89d712c2-9d03-456d-aed0-38400540fbd4'},'en'),'Pending approval');
  assert.equal(hotelName('89d712c2-9d03-456d-aed0-38400540fbd4','en'),'Hotel');
});
test('both hotel screens share upload, stable keys and synchronous action lock; no editable ID or filename',()=>{
  const app=readFileSync(new URL('../App.js',import.meta.url),'utf8');
  const rooms=app.slice(app.indexOf("if (page === 'rooms' && role === 'hotel')"),app.indexOf("if (page === 'hotelPhotos' && role === 'hotel')"));
  const photos=app.slice(app.indexOf("if (page === 'hotelPhotos' && role === 'hotel')"),app.indexOf('const chooseAdminAdImage'));
  for(const screen of [rooms,photos]) {
    assert.match(screen,/runHotelBusy/);assert.match(screen,/uploadKey:asset.uploadKey/);assert.match(screen,/onProgress:setHotelPhotoPhase/);
    assert.doesNotMatch(screen,/fileName|title=.*Hotel ID|value=\{form.hotel_id\}/);
  }
  assert.match(app,/hotelActionRef.current = true/);assert.match(rooms,/roomTypeOptions\(lang\)/);
  const backend=readFileSync(new URL('../src/services/backend.js',import.meta.url),'utf8');
  const upload=backend.slice(backend.indexOf('export async function uploadMyHotelImage'),backend.indexOf('export async function getMyHotelImages'));
  assert.match(upload,/bucket.upload\(storagePath, buffer, \{contentType,upsert:false\}\)/);
  assert.match(upload,/prepareHotelPhoto/);assert.match(upload,/findSaved/);assert.doesNotMatch(upload,/\.blob\(/);
});
