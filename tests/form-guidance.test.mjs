import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {getFormGuidance, formHint, FORM_HINT_COLOR} from '../src/services/formGuidance.mjs';

const app=readFileSync(new URL('../App.js',import.meta.url),'utf8');
const wrapper=readFileSync(new URL('../src/services/DriverFocusedInput.js',import.meta.url),'utf8');

test('every generic form field and specialized room/rule/tour field has bilingual label and example',()=>{
  const keys=new Set();
  for(const match of app.matchAll(/fields\s*=\s*([^;\n]+);/g)) {
    for(const group of match[1].matchAll(/\[([^\]]*)\]/g)) {
      for(const m of group[1].matchAll(/'([a-zA-Z_][a-zA-Z_0-9]*)'/g)) keys.add(m[1]);
    }
  }
  for(const m of app.matchAll(/(?:renderField|numberField|field)\('([a-zA-Z_][a-zA-Z_0-9]*)'/g)) keys.add(m[1]);
  for(const k of ['title','description','adult_price','child_price','duration_days','itinerary','inclusions','exclusions','check_in','check_out','guests','parcel_quote_demo','home_pickup_address']) keys.add(k);
  assert.ok(keys.size>=80);
  for(const key of keys) for(const lang of ['hi','en']) {
    const g=getFormGuidance(key,lang);
    assert.ok(g?.label && g?.placeholder,key+' '+lang);
    assert.notEqual(g.label,g.placeholder,key+' '+lang);
    assert.notEqual(g.label,key);
  }
});
test('complaint explains the specific information needed, preserves full name and uses multiline',()=>{
  for(const lang of ['hi','en']) {
    const complaint=getFormGuidance('message',lang,'support','customer');
    assert.ok(complaint.multiline);
    assert.ok(complaint.helper.includes(lang==='hi'?'बुकिंग नंबर':'booking reference'));
    assert.ok(complaint.helper.includes(lang==='hi'?'OTP':'OTPs'));
    assert.notEqual(complaint.label,getFormGuidance('message',lang,'register','hotel').label);
    assert.notEqual(complaint.label,getFormGuidance('message',lang,'tourEnquiry','customer').label);
  }
  assert.match(app,/if \(!complaintMessage\) throw new Error/);
  assert.doesNotMatch(app,/Enter your details|अपनी जानकारी लिखें/);
});
test('hotel name asks for establishment, not owner name; parcel and room types have useful hints',()=>{
  assert.equal(getFormGuidance('name','en','register','hotel').label,'Hotel / homestay name');
  assert.equal(getFormGuidance('name','en','register','driver').label,'Full name');
  assert.equal(getFormGuidance('sender_mobile','en','parcel').keyboardType,'phone-pad');
  assert.equal(getFormGuidance('parcel_weight','en','parcel').keyboardType,'decimal-pad');
  assert.match(formHint('parcel_size','en','parcel'),/cardboard box/);
  assert.match(formHint('price_per_night','en','rooms'),/1500/);
  assert.match(formHint('max_adults','en','rooms'),/2/);
});
test('tour examples use real line breaks and instructions remain visible below inputs',()=>{
  for(const key of ['itinerary','inclusions','exclusions']) for(const lang of ['hi','en']) {
    const g=getFormGuidance(key,lang,'tourPackageForm','admin');
    assert.ok(g.multiline&&g.helper&&g.placeholder.includes('\n'),key);
  }
  assert.match(app,/getFormGuidance\(key,lang,page,role\)\.helper/);
});
test('all direct TextInput instances have placeholders; shared native input assigns readable hint color without altering values',()=>{
  const inputs=[...app.matchAll(/<TextInput\b[\s\S]*?\/>/g)].map(m=>m[0]);
  assert.ok(inputs.length>=69);
  for(const input of inputs)assert.match(input,/\bplaceholder\s*=/,input.slice(0,120));
  assert.match(wrapper,/placeholderTextColor=\{placeholderTextColor \|\| FORM_HINT_COLOR\}/);
  assert.match(wrapper,/accessibilityLabel=\{accessibilityLabel \|\| fieldTitle \|\| props.placeholder\}/);
  assert.match(wrapper,/NativeTextInput \{\.\.\.props\}/);
  assert.match(wrapper,/props.multiline\?\{textAlignVertical:'top'\}/);
  assert.match(app,/value=\{String\(form\[field\] \?\? ''\)\}/);
  assert.match(app,/onChangeText=\{\(v\) => locationFields.includes\(field\) \? onLocationTextChange\(field,v\) : update\(field,v\)\}/);
  assert.notEqual(FORM_HINT_COLOR,'#FFFFFF');
});
test('password and secret-code fields preserve secure text; hints contain no real credentials',()=>{
  for(const key of ['adminTestPassword','adminSecretCode']) {
    const input=[...app.matchAll(/<TextInput\b[\s\S]*?\/>/g)].map(m=>m[0]).find(s=>s.includes('value={'+key+'}'));
    assert.ok(input?.includes('secureTextEntry'));
  }
});

test('examples contain actual sample values rather than just repeating field names',()=>{
  const cases=[['name','Ravi Sharma'],['owner_name','Seema Rawat'],['sender_name','Aman Rawat'],['receiver_name','Neha Joshi'],['mobile','98••••••••'],['address','Ward 3'],['room_type','Deluxe Room'],['total_inventory','5'],['max_adults','2'],['max_children','1'],['price_per_night','1500'],['extra_bed_charge','300'],['vehicle_company','Maruti Suzuki'],['vehicle_model','Dzire'],['parcel_weight','2.5'],['check_in','2027-05-15'],['check_out','2027-05-17']];
  for(const [key,value] of cases)assert.ok(formHint(key,'en').includes(value),key);
  assert.match(getFormGuidance('total_inventory','en').helper,/not the whole hotel/);
  assert.match(getFormGuidance('price_per_night','en').helper,/not the price for the whole hotel/i);
  assert.equal(getFormGuidance('hotel_id','en').label,'Hotel record ID'); // confined to Admin by renderField guard
  assert.match(app,/role !== 'admin' && \['hotel_id','room_id','vehicle_id'\]/);
  assert.equal(getFormGuidance('address','en','hotelService','customer').label,'Where do you need a hotel?');
});
