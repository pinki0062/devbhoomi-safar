import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { BINARY_UPLOAD_BUCKETS, checkedBinary, identifyDocument, matchesFileSignature, isNativeStorageUpload, decodeGeneratedPng } from '../src/services/storageBinary.mjs';
const bytes=(...values)=>Uint8Array.from(values).buffer;
const pdf=Uint8Array.from(Buffer.from('%PDF-1.7')).buffer;
const png=bytes(137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,1,0,0,0,1);
test('all seven bucket uploads use the scoped native POST with raw bytes',()=>{
 const base='https://example.supabase.co';
 for(const bucket of BINARY_UPLOAD_BUCKETS) assert.equal(isNativeStorageUpload(`${base}/storage/v1/object/${bucket}/file`,base,{method:'POST',body:png}),true);
 for(const url of [`${base}/rest/v1/hotels`,`${base}/storage/v1/object/unknown/file`,'https://untrusted.local/storage/v1/object/hotel-images/file']) assert.equal(isNativeStorageUpload(url,base,{method:'POST',body:png}),false);
 assert.equal(isNativeStorageUpload(`${base}/storage/v1/object/hotel-images/file`,base,{method:'GET',body:png}),false);
 assert.equal(isNativeStorageUpload(`${base}/storage/v1/object/hotel-images/file`,base,{method:'POST',body:'text'}),false);
});
test('photo and doc MIME derives from binary, not file name; camera cannot submit PDF',()=>{
 assert.equal(identifyDocument(bytes(255,216,255,224)).contentType,'image/jpeg');assert.equal(identifyDocument(png).extension,'png');assert.equal(identifyDocument(pdf).extension,'pdf');assert.throws(()=>identifyDocument(pdf,{photoOnly:true}));assert.throws(()=>identifyDocument(bytes(65,66,67)));
});
test('empty, oversized, and text masquerading as image rejected',()=>{assert.throws(()=>checkedBinary(bytes(),10));assert.throws(()=>checkedBinary(png,10));assert.throws(()=>checkedBinary('hello',10));assert.equal(matchesFileSignature(pdf,'png'),false);assert.equal(matchesFileSignature(png,'png'),true);assert.equal(matchesFileSignature(pdf,'pdf'),true);});
test('generated ad PNG remains supported but rejects malformed or mislabeled data',()=>{const uri='data:image/png;base64,'+Buffer.from(png).toString('base64');assert.deepEqual(decodeGeneratedPng(uri,100),png);assert.throws(()=>decodeGeneratedPng(uri,4));assert.throws(()=>decodeGeneratedPng('data:image/png;base64,'+Buffer.from(pdf).toString('base64'),100));});
test('all backend upload paths use raw ArrayBuffer rather than RN Blob',()=>{const source=readFileSync(new URL('../src/services/backend.js',import.meta.url),'utf8');assert(!source.includes('.blob()'));for(const bucket of BINARY_UPLOAD_BUCKETS)assert(source.includes(bucket));assert.match(source,/identifyDocument\(blob,\{photoOnly:documentType==='live_photo'\}\)/);});
