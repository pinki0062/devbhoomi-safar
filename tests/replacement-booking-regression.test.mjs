import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('replacement is vehicle-specific, time-bound, approved and current',()=>{
 const sql=read('supabase/pending/staging_replacement_driver_authorization.sql');
 assert.match(sql,/replacement_vehicle_documents_are_current/);
 assert.match(sql,/'fitness','permit'/);
 assert.match(sql,/owner_approved_by IS DISTINCT FROM v.owner_id/);
 assert.match(sql,/p_insurance_conditions_verified IS DISTINCT FROM true/);
 assert.match(sql,/private\.replacement_operator_covers_ride/);
 assert.match(sql,/Vehicle already assigned to an overlapping ride/);
 assert.match(sql,/actual_driver_snapshot=.*jsonb_build_object\('driver_id'/);
 assert.doesNotMatch(sql,/actual_driver_snapshot=.*'phone'/);
 assert.match(sql,/mandatory document|Mandatory document resubmitted/);
});
test('sharing category guard supports approved taxi categories and hotel capacity is server checked',()=>{
 const sql=read('supabase/pending/staging_booking_capacity_and_sharing_categories.sql');
 assert.match(sql,/'sedan','max_bolero','suv_muv','seven_seater','tempo_traveller'/);
 assert.doesNotMatch(sql,/'scooter'|'bike'|'auto'/);
 assert.match(sql,/x\.guests::bigint>x\.quantity::bigint\*\(hr\.max_adults\+hr\.max_children\)/);
 assert.match(sql,/hr\.gst_included IS DISTINCT FROM true/);
});
test('customer history always includes taxi, sharing, hotel, tour and parcel',()=>{
 const app=read('App.js');
 assert.match(app,/\['Taxi',getMyTaxiBookings\],\['Sharing Taxi',getMySharingBookings\],\['Hotel',getMyHotelBookings\],\['Tour',getMyTourBookings\],\['Parcel',getMyParcelBookings\]/);
 assert.match(app,/r\.actual_driver_snapshot\.full_name/);
 assert.match(app,/r\.total_amount\?\?r\.amount/);
});
