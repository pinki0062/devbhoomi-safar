import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { adAssetKind, mergeAdPickerSelection } from '../src/services/adPosterSelection.mjs';
const photo = { uri:'file:///cache/p.png', name:'p.png', mimeType:'image/png' };
const video = { uri:'file:///cache/v.mp4', name:'v.mp4', mimeType:'video/mp4' };
const pick = assets => ({ canceled:false, assets });
const opts = {limit:4, visualOnly:true};
test('mixed photo and video register immediately even without video duration metadata', () => {
  const result=mergeAdPickerSelection([],pick([photo,video]),opts);
  assert.deepEqual(result.assets,[photo,video]); assert.equal(result.firstImage,photo);
});
test('video-only records selection without requiring an image', () => {
  assert.deepEqual(mergeAdPickerSelection([],pick([video]),opts),{assets:[video],firstImage:null});
});
test('photo-only still works', () => {
  assert.deepEqual(mergeAdPickerSelection([],pick([photo]),opts),{assets:[photo],firstImage:photo});
});
test('cancel preserves prior selection', () => {
  assert.equal(mergeAdPickerSelection([photo],{canceled:true,assets:null},opts),null);
});
test('separate selections append and deduplicate identical cache URIs', () => {
  assert.deepEqual(mergeAdPickerSelection([photo],pick([photo,video]),opts).assets,[photo,video]);
});
test('limit is enforced without changing previous selection', () => {
  const prev=[photo,video];
  assert.throws(()=>mergeAdPickerSelection(prev,pick([1,2,3].map(i=>({uri:'file:///'+i+'.png',name:i+'.png'}))),opts),/4/);
  assert.deepEqual(prev,[photo,video]);
});
test('empty result and missing URI are explicit errors', () => {
  assert.throws(()=>mergeAdPickerSelection([],pick([]),opts));
  assert.throws(()=>mergeAdPickerSelection([],pick([{name:'p.png'}]),opts));
});
test('generic MIME with a supported video extension is correctly treated as video', () => {
  assert.equal(adAssetKind({...video,mimeType:'application/octet-stream'}),'video');
});
test('nonvisual file rejected only in poster mode', () => {
  const pdf={uri:'file:///d.pdf',name:'d.pdf',mimeType:'application/pdf'};
  assert.throws(()=>mergeAdPickerSelection([],pick([pdf]),opts));
  assert.deepEqual(mergeAdPickerSelection([],pick([pdf]),{limit:12}).assets,[pdf]);
});
test('both picker paths capture selection before upload validation; save retains duration gate', () => {
  const app=readFileSync(new URL('../App.js',import.meta.url),'utf8');
  for (const name of ['chooseAdPhoto','chooseAdminAdImage']) {
    const block=app.slice(app.indexOf('const '+name+' = async () => {')).split('\n    };')[0].split('\n      };')[0];
    assert.match(block,/mergeAdPickerSelection/);
    assert.match(block,/setSelectedAdMedia\(selection.assets\)/);
    assert.match(block,/catch \(error\)/);
    assert.doesNotMatch(block,/validateAdVideoDuration/);
  }
  assert.match(app,/await validateAdVideoDuration\(selectedAdMedia\);\s*for \(const asset/);
  assert.match(app,/duration > 20/);
});
