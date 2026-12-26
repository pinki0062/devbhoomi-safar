import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createRequire} from 'node:module';
import vm from 'node:vm';
const require=createRequire(import.meta.url);
const {transformSync}=require('@babel/core');
const source=readFileSync(new URL('../supabase/functions/google-maps-proxy/index.ts',import.meta.url),'utf8').replace(/^import .*;$/gm,'');
const code=transformSync(source,{filename:'index.ts',configFile:false,babelrc:false,plugins:['@babel/plugin-transform-typescript']}).code;
function fixture({signedIn=true,ors=true,verifiedAreas=false}={}){
  let handler, booked;
  const calls=[];
  const env={SUPABASE_URL:'https://skjrjqavyarvvqbuveyn.supabase.co',SUPABASE_ANON_KEY:'anon-fixture',SUPABASE_SERVICE_ROLE_KEY:'service-fixture',GOOGLE_MAPS_API_KEY:'must-not-be-used',...(ors?{ORS_API_KEY:'ors-fixture'}:{})};
  const context={Deno:{env:{get:key=>env[key]},serve:fn=>handler=fn},console:{warn:()=>{}},Request,Response,URL,
    createClient:(_url,key)=>key==='service-fixture'?{from:()=>({select:()=>({eq:()=>({not:async()=>({count:verifiedAreas?2:0,error:null})})})}),rpc:async(name,args)=>{if(name==='resolve_round_trip_service_area')return verifiedAreas?{data:{id:args.p_lat===30?'area-a':'area-b',district:'fixture district',locality:'fixture locality',area_type:'plain'}}:{error:{message:'Area missing'}};booked={name,args};if(name==='publish_sharing_round_trip')return {data:{outbound_trip_id:'fixture-outbound',return_trip_id:'fixture-return'}};if(name==='quote_personal_round_trip_server')return {data:{availability_id:'fixture-availability',total_fare:500,round_trip:{outbound_fare:250,return_fare:250}}};return {data:'fixture-booking-id'}}}:{auth:{getUser:async()=>({data:{user:signedIn?{id:'fixture-user'}:null}})}},
    fetch:async(url,opts)=>{calls.push(String(url));assert.match(String(url),/^https:\/\/api\.openrouteservice\.org\//);
      assert.equal(opts.headers.Authorization,'ors-fixture');
      return Response.json({features:[{properties:{summary:{distance:123000,duration:3600}},geometry:{coordinates:[[78,30],[79,31]]}}]});
    }};
  vm.runInNewContext(code,context);
  const request=body=>handler(new Request('https://test.invalid',{method:'POST',headers:{Authorization:'Bearer fixture-session',apikey:'anon-fixture','Content-Type':'application/json'},body:JSON.stringify({pickup:'Fixture pickup',drop:'Fixture drop',pickup_latitude:30,pickup_longitude:78,drop_latitude:31,drop_longitude:79,...body})}));
  return {request,calls,booked:()=>booked};
}
test('unauthenticated calls cannot access either routing or booking',async()=>{
  const f=fixture({signedIn:false});
  assert.equal((await f.request({action:'route'})).status,401);
  assert.equal(f.calls.length,0);assert.equal(f.booked(),undefined);
});
test('staging with no ORS key fails closed even if Google key exists',async()=>{
  const f=fixture({ors:false});const r=await f.request({action:'route'});
  assert.equal(r.status,503);assert.equal((await r.json()).code,'ROUTE_PROVIDER_NOT_CONFIGURED');assert.equal(f.calls.length,0);
});
test('staging route uses ORS and preserves distance and duration from provider',async()=>{
  const f=fixture();const r=await f.request({action:'route'});assert.equal(r.status,200);
  const data=await r.json();assert.equal(data.distanceKm,123);assert.equal(data.provider,'openrouteservice');assert.equal(data.durationText,'60 min');assert.equal(f.calls.length,1);
});
test('booking recomputes distance with ORS and uses authenticated identity and service-only RPC',async()=>{
  const f=fixture();const r=await f.request({action:'create_taxi_booking',booking_type:'outstation_personal',vehicle_category:'sedan',scheduled_at:new Date(Date.now()+3600000).toISOString(),distance_km:1});
  assert.equal(r.status,200);const saved=f.booked();assert.equal(saved.name,'create_taxi_booking_with_quote_server_multistop');assert.equal(saved.args.p_customer_id,'fixture-user');assert.equal(saved.args.p_distance_km,123);assert.equal(saved.args.p_distance_source,'openrouteservice_server_verified');
});
test('no booking or bypass when pickup service area verification is unavailable',async()=>{
  const f=fixture();const r=await f.request({action:'route',resolve_pickup_area:true});assert.equal(r.status,503);assert.equal(f.booked(),undefined);assert.equal(f.calls.length,0);
});

test('sharing pair route recomputed in both directions; untrusted client distance and identity ignored',async()=>{const f=fixture({verifiedAreas:true});const out=Date.now()+3*3600000;const r=await f.request({action:'publish_sharing_round_trip',vehicle_id:'fixture-vehicle',scheduled_at:new Date(out).toISOString(),return_at:new Date(out+3*3600000).toISOString(),total_seats:4,distance_km:1,driver_id:'forged'});assert.equal(r.status,200);const {name,args}=f.booked();assert.equal(name,'publish_sharing_round_trip');assert.equal(args.p_driver_id,'fixture-user');assert.equal(args.p_outbound_distance,123);assert.equal(args.p_return_distance,123);assert.equal(args.p_outbound_area,'area-a');assert.equal(args.p_return_area,'area-b');assert.equal(f.calls.length,2);});
test('personal quote uses verified both-way routes and fails closed without areas',async()=>{const out=Date.now()+3*3600000;const body={action:'quote_personal_round_trip',vehicle_category:'sedan',scheduled_at:new Date(out).toISOString(),return_at:new Date(out+3*3600000).toISOString()};const missing=fixture();assert.equal((await missing.request(body)).status,503);assert.equal(missing.booked(),undefined);assert.equal(missing.calls.length,0);const f=fixture({verifiedAreas:true});assert.equal((await f.request(body)).status,200);assert.equal(f.booked().name,'quote_personal_round_trip_server');assert.equal(f.booked().args.p_return_distance,123);assert.equal(f.calls.length,2);});
