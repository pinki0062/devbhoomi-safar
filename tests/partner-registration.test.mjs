import test from 'node:test';
import assert from 'node:assert/strict';
import {REGISTRATION_DOCS,initialDriverRegistration,validateDriverRegistration,driverRegistrationSubmitted,submitDriverRegistrationFlow} from '../src/services/partnerRegistration.mjs';
import {VEHICLE_DOCUMENT_TYPES} from '../src/services/driverDocumentRequirements.mjs';
const today='2026-12-26';
const form={name:'QA Driver',vehicle:'sedan',vehicle_company:'Maruti',vehicle_model:'Dzire',registration_number:'uk07 ab1234',seats:'4',fuel_type:'petrol',facilities:'GPS, AC'};
const docs=()=>Object.fromEntries(REGISTRATION_DOCS.map(type=>[type,{uri:'fixture://'+type,camera:type==='live_photo',expiresAt:'2027-12-31',size:1024}]));
const vehicle={id:'v1',category:'sedan',company:'Maruti',model:'Dzire',registration_number:'UK07AB1234',seats:4,fuel_type:'petrol',facilities:['GPS','AC']};
const row=t=>({id:'doc-'+t,document_type:t,vehicle_id:VEHICLE_DOCUMENT_TYPES.includes(t)?'v1':null,review_status:'pending',created_at:'2026-12-26T00:00:00Z',expires_at:'2027-12-31'});
test('all mandatory documents, vehicle details and expiry are verified before submission',()=>{
 const d=docs();assert.equal(validateDriverRegistration(form,d,[],null,today).vehicle.registration_number,'UK07AB1234');
 for(const t of REGISTRATION_DOCS){const missing=docs();delete missing[t];assert.throws(()=>validateDriverRegistration(form,missing,[],null,today),/Missing/);}
 d.fitness.expiresAt='2026-12-25';assert.throws(()=>validateDriverRegistration(form,d,[],null,today),/expiry/);
 d.fitness.expiresAt='2027-02-30';assert.throws(()=>validateDriverRegistration(form,d,[],null,today),/expiry/);
 d.fitness.expiresAt='2027-12-31';d.live_photo.camera=false;assert.throws(()=>validateDriverRegistration(form,d,[],null,today),/valid document/);
});
test('existing vehicle is prefilled without creating new or reusing another vehicle document',()=>{
 assert.deepEqual(initialDriverRegistration({full_name:'QA Driver'},vehicle),{name:'QA Driver',vehicle:'sedan',vehicle_company:'Maruti',vehicle_model:'Dzire',registration_number:'UK07AB1234',seats:'4',fuel_type:'petrol',facilities:'GPS, AC'});
 assert.equal(driverRegistrationSubmitted(REGISTRATION_DOCS.map(row),[vehicle],today),true);
 assert.equal(driverRegistrationSubmitted(REGISTRATION_DOCS.map(row).map(r=>r.document_type==='rc'?{...r,vehicle_id:'v2'}:r),[vehicle],today),false);
 assert.throws(()=>validateDriverRegistration({...form,seats:'5'},docs(),[],vehicle,today),/identity/);
});
function apiFixture() {
 const state={phone:'+919876543210',profile:{},vehicles:[],documents:[]},events=[];
 let failType=null;
 return {state,events,fail:(v)=>{failType=v;},api:{
  snapshot:async()=>({...state,vehicles:[...state.vehicles],documents:[...state.documents]}),
  validateFile:async(t)=>{events.push('validate:'+t);},
  saveProfile:async()=>events.push('profile'),registerDriver:async()=>events.push('driver'),
  addVehicle:async()=>{events.push('vehicle');state.vehicles.push(vehicle);return vehicle;},
  uploadDocument:async(t,_doc,id)=>{events.push('upload:'+t);assert.equal(id,VEHICLE_DOCUMENT_TYPES.includes(t)?'v1':null);if(t===failType)throw new Error('upload failed');state.documents.push(row(t));}
 }};
}
test('all files checked before writes; interrupted registration resumes without duplicate vehicle or docs',async()=>{
 const f=apiFixture();f.fail('rc');
 await assert.rejects(submitDriverRegistrationFlow({form,documents:docs()},f.api,today),/upload failed/);
 assert.equal(f.events.slice(0,REGISTRATION_DOCS.length).every(e=>e.startsWith('validate:')),true);
 assert.equal(f.state.vehicles.length,1);assert.equal(f.state.documents.length,3);
 f.fail(null);
 const result=await submitDriverRegistrationFlow({form,documents:docs()},f.api,today);
 assert.equal(result.documents.length,8);
 assert.equal(f.events.filter(e=>e==='vehicle').length,1);
 assert.equal(f.events.filter(e=>e==='upload:identity').length,1);
});
test('invalid phone or incomplete payload cannot create any profile, vehicle or document',async()=>{
 const f=apiFixture();f.state.phone='1234';
 await assert.rejects(submitDriverRegistrationFlow({form,documents:docs()},f.api,today),/mobile/);assert.equal(f.events.length,0);
 f.state.phone='+919876543210'; const d=docs();delete d.permit;
 await assert.rejects(submitDriverRegistrationFlow({form,documents:d},f.api,today),/Missing/);assert.equal(f.events.length,0);
});
