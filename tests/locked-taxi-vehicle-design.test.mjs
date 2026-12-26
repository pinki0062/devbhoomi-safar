import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {vehicleGridGeometry,vehicleCardGeometry} from '../src/ui/vehicleSelectionGeometry.mjs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('taxi selection keeps a balanced two-column max on ordinary mobile and wide displays; large type stacks when necessary',()=>{
 for(const width of [280,320,360,412,540,768,980]){
  const g=vehicleGridGeometry(width,1);
  assert.equal(g.columns,2);
  assert.ok(g.cellWidth*2+g.gap<=g.width);
  assert.ok(g.width-(g.cellWidth*2+g.gap)<=1);
 }
 assert.equal(vehicleGridGeometry(300,1.6).columns,1);
 assert.equal(vehicleGridGeometry(260,1).columns,1);
 for(const width of [160,260,280,320,360,412,540,980])for(const scale of [1,1.3,1.6,2,2.5]){
  const g=vehicleGridGeometry(width,scale);
  assert.ok(g.columns*g.cellWidth+(g.columns-1)*g.gap<=g.width);
  for(const full of [true,false]){
   const w=full?g.width:g.cellWidth;
   const c=vehicleCardGeometry(w,scale,full);
   assert.ok(c.artWidth>0&&c.artWidth<=w-18);
   assert.ok(c.artHeight>0&&c.artHeight<=Math.round(c.artWidth*.72));
   if(c.horizontal)assert.ok(w-18-c.artWidth-4>0);
  }
 }
});
test('all nine illustrated source assets are distinct, optimized WebP with transparency and bounded dimensions',()=>{
 const names=['bolero','sedan','suv','ertiga','tempo_traveller','innova_crysta','scooter','bike','auto'];
 let total=0;const bytes=[];
 for(const name of names){
  const b=readFileSync(new URL('../assets/vehicles-locked/'+name+'.webp',import.meta.url));
  total+=b.length;bytes.push(b.toString('base64'));
  assert.equal(b.toString('ascii',0,4),'RIFF');assert.equal(b.toString('ascii',8,12),'WEBP');
  assert.equal(b.toString('ascii',12,16),'VP8X');assert.ok(b[20]&0x10);
  const w=1+b.readUIntLE(24,3),h=1+b.readUIntLE(27,3);
  assert.ok(w<=400&&h<=280&&w>=250&&h>=170);
 }
 assert.equal(new Set(bytes).size,names.length);
 assert.ok(total<300000);
});
test('same grid in outstation and local preserves exact permitted category sets, selection callbacks and Tempo full row',()=>{
 const app=read('App.js'),card=read('src/ui/VehicleSelectionCard.js');
 const localMain=app.slice(app.indexOf("gridId={page==='local'"),app.indexOf('gridId="local-car-category-grid"'));
 const localCar=app.slice(app.indexOf('gridId="local-car-category-grid"'),app.indexOf("मेरी वर्तमान Location Pickup में भरें",app.indexOf('gridId="local-car-category-grid"')));
 const ids=s=>[...s.matchAll(/\['([a-z_]+)'\s*,/g)].map(m=>m[1]);
 assert.deepEqual(ids(localMain),['scooter','bike','car','auto','max_bolero','sedan','suv_muv','seven_seater','tempo_traveller']);
 assert.deepEqual(ids(localCar),['max_bolero','sedan','suv_muv','seven_seater','innova_crysta']);
 assert.match(localMain,/onSelect=\{value=>update\('vehicle',value\)\}/);
 assert.match(localCar,/onSelect=\{value=>update\('vehicle',value\)\}/);
 assert.match(app,/page==='local' && form.vehicle==='car'/);
 assert.match(card,/value==='tempo_traveller'\?geometry.width:geometry.cellWidth/);
 assert.match(card,/fullWidth\?\(lang==='hi'\?'समूह यात्रा के लिए':'For group travel'\)/);
 assert.match(card,/resizeMode="contain"/);
 assert.doesNotMatch(card,/numberOfLines|allowFontScaling=\{false\}|overflow:'hidden'/);
 assert.match(card,/style=\{\[s.title,!horizontal&&s.center\]\}/);
 assert.match(card,/accessibilityState=\{\{selected\}\}/);
});
test('next-candidate public visual screenshot flow covers all five actual vehicle cards without test skips',()=>{
 const flow=read('qa/mobile/vehicle-selection/outstation.yaml');
 for(const id of ['max_bolero','sedan','suv_muv','seven_seater','tempo_traveller'])assert.match(flow,new RegExp('assertVisible.*vehicle-card-'+id));
 assert.equal((flow.match(/takeScreenshot/g)||[]).length,5);
 assert.match(flow,/common\/personal.yaml/);
 assert.doesNotMatch(flow,/optional|skip/i);
});
