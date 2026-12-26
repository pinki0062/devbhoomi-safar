// Pure registration helpers; UI and server keep existing RLS and document checks.
import {DRIVER_DOCUMENT_TYPES,VEHICLE_DOCUMENT_TYPES,EXPIRY_DOCUMENT_TYPES,documentApprovalBlock,indiaDate} from './driverDocumentRequirements.mjs';
export const REGISTRATION_DOCS=[...DRIVER_DOCUMENT_TYPES,...VEHICLE_DOCUMENT_TYPES];
export const VEHICLE_CATEGORIES=['scooter','bike','auto','max_bolero','sedan','suv_muv','seven_seater','tempo_traveller'];
export const normalizedRegistration=value=>String(value||'').toUpperCase().replace(/\s+/g,'');
export const validIndianMobile=value=>/^(?:\+?91)?[6-9]\d{9}$/.test(String(value||'').replace(/\s+/g,''));
export const initialDriverRegistration=(profile={},vehicle={})=>({
  name:profile?.full_name||'',vehicle:vehicle?.category||'',vehicle_company:vehicle?.company||'',vehicle_model:vehicle?.model||vehicle?.make_model||'',
  registration_number:vehicle?.registration_number||'',seats:vehicle?.seats==null?'':String(vehicle.seats),fuel_type:vehicle?.fuel_type||'',
  facilities:Array.isArray(vehicle?.facilities)?vehicle.facilities.join(', '):''
});
export function latestRegistrationDocument(rows,type,vehicleId,today=indiaDate()){
  if(VEHICLE_DOCUMENT_TYPES.includes(type)&&!vehicleId)return null;
  const row=rows.filter(d=>d.document_type===type&&(d.vehicle_id||null)===(VEHICLE_DOCUMENT_TYPES.includes(type)?vehicleId:null))
    .sort((a,b)=>Date.parse(b.created_at||0)-Date.parse(a.created_at||0)||String(b.id||'').localeCompare(String(a.id||'')))[0];
  return row&&['pending','approved'].includes(row.review_status)&&!documentApprovalBlock(row,today)?row:null;
}
export function driverRegistrationSubmitted(rows,vehicles,today=indiaDate()){
  return (vehicles||[]).some(v=>REGISTRATION_DOCS.every(t=>latestRegistrationDocument(rows||[],t,v.id,today)));
}
export function validateDriverRegistration(form,documents,existingRows=[],existingVehicle=null,today=indiaDate()){
  const name=String(form.name||'').trim(),company=String(form.vehicle_company||'').trim(),model=String(form.vehicle_model||'').trim();
  const registration_number=normalizedRegistration(form.registration_number),seats=Number(form.seats);
  if(!name||!company||!model)throw new Error('Enter the driver name, vehicle company and model.');
  if(!VEHICLE_CATEGORIES.includes(form.vehicle)||!['petrol','diesel','electric'].includes(form.fuel_type))throw new Error('Select vehicle category and fuel type.');
  if(!/^[A-Z0-9]{6,12}$/.test(registration_number)||!/^\d+$/.test(String(form.seats))||!Number.isInteger(seats)||seats<1||seats>20)throw new Error('Enter valid registration number and seats (1–20).');
  const vehicle={category:form.vehicle,company,model,registration_number,seats,fuel_type:form.fuel_type,facilities:String(form.facilities||'').split(',').map(s=>s.trim()).filter(Boolean),ownerIsSelf:true};
  if(existingVehicle&&!sameRegistrationVehicle(vehicle,existingVehicle))throw new Error('Existing vehicle identity cannot be changed here. Use vehicle review for changes.');
  for(const type of REGISTRATION_DOCS){
    const doc=documents[type];
    if(!doc){if(latestRegistrationDocument(existingRows,type,existingVehicle?.id,today))continue;throw new Error('Missing required document: '+type);}
    if(!doc.uri|| (type==='live_photo'&&doc.camera!==true))throw new Error('Select a valid document: '+type);
    if(doc.size>10*1024*1024)throw new Error('Document exceeds 10 MB: '+type);
    if(EXPIRY_DOCUMENT_TYPES.includes(type)){
      const expiry=doc.expiresAt;
      if(!/^\d{4}-\d{2}-\d{2}$/.test(expiry||'')||!Number.isFinite(Date.parse(expiry))||new Date(expiry).toISOString().slice(0,10)!==expiry||expiry<today)throw new Error('Enter valid current expiry date: '+type);
    }
  }
  return {name,vehicle};
}
export function sameRegistrationVehicle(input,row){
  return normalizedRegistration(input.registration_number)===normalizedRegistration(row.registration_number)&&input.category===row.category&&
   input.company===String(row.company||'').trim()&&input.model===String(row.model||row.make_model||'').trim()&&
   input.seats===Number(row.seats)&&input.fuel_type===row.fuel_type;
}
// Existing pending records are resumed, not duplicated. Any partial failure leaves
// the account pending/offline and no success is shown until all references exist.
export async function submitDriverRegistrationFlow({form,documents,lang='hi'},api,today=indiaDate()){
  const snapshot=await api.snapshot();
  if(!validIndianMobile(snapshot.phone))throw new Error('Verify your Indian mobile number before registration.');
  const target=normalizedRegistration(form.registration_number);
  let existing=snapshot.vehicles.find(v=>normalizedRegistration(v.registration_number)===target)||null;
  if(snapshot.vehicles.length&&!existing)throw new Error('Use Add vehicle to register another vehicle.');
  const {name,vehicle}=validateDriverRegistration(form,documents,snapshot.documents,existing,today);
  // Check every new file before creating any record, not after partial registration.
  for(const type of REGISTRATION_DOCS)if(documents[type])await api.validateFile(type,documents[type]);
  await api.saveProfile({full_name:name,preferred_language:lang});
  await api.registerDriver();
  if(!existing){
    try{existing=await api.addVehicle(vehicle);}
    catch(error){
      const fresh=await api.snapshot();
      existing=fresh.vehicles.find(v=>sameRegistrationVehicle(vehicle,v))||null;
      if(!existing)throw error;
    }
  }
  if(!sameRegistrationVehicle(vehicle,existing))throw new Error('Vehicle details differ from your existing record.');
  const current=await api.snapshot();
  for(const type of REGISTRATION_DOCS){
    // On a retry, already-submitted slots are left alone; rejected/expired slots
    // need replacement. This avoids duplicate uploads and unnecessary review reset.
    if(latestRegistrationDocument(current.documents,type,existing.id,today))continue;
    const doc=documents[type];
    if(!doc)throw new Error('Required document changed; reopen registration: '+type);
    await api.uploadDocument(type,doc,VEHICLE_DOCUMENT_TYPES.includes(type)?existing.id:null);
  }
  const completed=await api.snapshot();
  if(!REGISTRATION_DOCS.every(type=>latestRegistrationDocument(completed.documents,type,existing.id,today)))throw new Error('Registration not fully submitted; please resume.');
  return completed;
}
