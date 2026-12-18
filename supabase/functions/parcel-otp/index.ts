import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
async function hash(value:string){const d=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(value));return Array.from(new Uint8Array(d)).map(x=>x.toString(16).padStart(2,"0")).join("");}
function makeOtp(){const a=new Uint32Array(1);crypto.getRandomValues(a);return String(a[0]%1_000_000).padStart(6,"0");}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"POST required"},405);
 const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
 if(!url||!anon||!service)return json({error:"Supabase configuration missing"},503);
 const authorization=req.headers.get("Authorization")||"";
 if(!authorization.startsWith("Bearer "))return json({error:"Signed-in driver required"},401);
 const user=createClient(url,anon,{auth:{persistSession:false,autoRefreshToken:false},global:{headers:{Authorization:authorization}}});
 const {data:authData,error:authError}=await user.auth.getUser(authorization.slice(7).trim());
 if(authError||!authData.user?.id)return json({error:"Valid signed-in driver session required"},401);
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 try{
  const body=await req.json(),action=String(body?.action||""),bookingId=String(body?.booking_id||""),type=String(body?.challenge_type||"");
  if(!bookingId||!["pickup","delivery"].includes(type))return json({error:"Booking ID and pickup/delivery challenge type required"},400);
  const {data:booking,error}=await admin.from("parcel_bookings").select("id,status,shared_trip_id,assigned_driver_id,assigned_vehicle_id,assigned_route_type,assigned_route_id,parcel_details,sender_user_id,receiver_user_id,receiver_accepted_at").eq("id",bookingId).maybeSingle();
  if(error||!booking)return json({error:"Parcel booking not found"},404);
  let route:any=null;
  if(booking.assigned_route_type==="personal"&&booking.assigned_route_id){
   const {data}=await admin.from("driver_personal_outstation_routes").select("id,driver_id,vehicle_id,active,departure_at").eq("id",booking.assigned_route_id).maybeSingle();
   if(data&&(!booking.assigned_driver_id||data.driver_id===booking.assigned_driver_id)&&data.active&&new Date(data.departure_at).getTime()>=Date.now()-12*60*60*1000)route=data;
  }else if(booking.assigned_route_type==="sharing"&&booking.assigned_route_id){
   const {data}=await admin.from("shared_taxi_trips").select("id,driver_id,vehicle_id,status,departure_at").eq("id",booking.assigned_route_id).maybeSingle();
   if(data&&(!booking.assigned_driver_id||data.driver_id===booking.assigned_driver_id)&&["scheduled","started"].includes(data.status)&&new Date(data.departure_at).getTime()>=Date.now()-12*60*60*1000)route=data;
  }else if(booking.shared_trip_id){
   const {data}=await admin.from("shared_taxi_trips").select("id,driver_id,vehicle_id,status,departure_at").eq("id",booking.shared_trip_id).maybeSingle();
   if(data&&(!booking.assigned_driver_id||data.driver_id===booking.assigned_driver_id)&&["scheduled","started"].includes(data.status))route=data;
  }
  if(!route)return json({error:"Assigned active Personal or Sharing route not found"},403);
  const assignedDriver=booking.assigned_driver_id||route.driver_id;
  const assignedVehicle=booking.assigned_vehicle_id||route.vehicle_id;

  const {data:vehicle}=await admin.from("vehicles").select("active,verification_status").eq("id",assignedVehicle).maybeSingle();
  if(!vehicle?.active||vehicle.verification_status!=="approved")return json({error:"Admin-approved active vehicle required"},403);
  const expected=type==="pickup"?"accepted":"in_transit";
  if(booking.status!==expected)return json({error:type==="pickup"?"Parcel must be accepted before pickup OTP":"Parcel must be in transit before delivery OTP"},409);
  if(action==="issue"){
   const recipientId=type==="pickup"?booking.sender_user_id:booking.receiver_user_id;
   const requiredStatus=type==="pickup"?"accepted":"in_transit";
   if(!recipientId||recipientId!==authData.user.id)return json({error:type==="pickup"?"Only the verified Sender account can view Pickup OTP":"Receiver must accept the invitation and sign in to view Delivery OTP"},403);
   if(type==="delivery"&&!booking.receiver_accepted_at)return json({error:"Receiver invitation must be accepted first"},409);
   if(booking.status!==requiredStatus)return json({error:type==="pickup"?"Parcel must be accepted before Pickup OTP":"Parcel must be in transit before Delivery OTP"},409);
   const {data:driverProfile}=await admin.from("driver_profiles").select("verification_status").eq("user_id",assignedDriver).maybeSingle();
   if(driverProfile?.verification_status!=="approved")return json({error:"Assigned approved driver not found"},403);
   const {data:old}=await admin.from("parcel_otp_challenges").select("last_sent_at,verified_at").eq("parcel_booking_id",bookingId).eq("challenge_type",type).maybeSingle();
   if(old?.verified_at)return json({error:"This OTP challenge has already been completed"},409);
   if(old?.last_sent_at&&Date.now()-new Date(old.last_sent_at).getTime()<60000)return json({error:"Wait 60 seconds before requesting a new OTP"},429);
   const otp=makeOtp(),now=new Date();
   const {error:saveError}=await admin.from("parcel_otp_challenges").upsert({parcel_booking_id:bookingId,challenge_type:type,driver_id:assignedDriver,otp_hash:await hash(bookingId+":"+type+":"+otp),expires_at:new Date(now.getTime()+300000).toISOString(),attempts:0,last_sent_at:now.toISOString(),verified_at:null,created_at:now.toISOString()},{onConflict:"parcel_booking_id,challenge_type"});
   if(saveError)return json({error:"Could not create parcel OTP"},500);
   return json({issued:true,otp,expires_in_seconds:300});
  }
  if(action==="send")return json({error:"Driver-initiated SMS OTP has been disabled in this version. Recipient must request OTP from their signed-in app."},410);
  if(action==="verify"){
   if(assignedDriver!==authData.user.id)return json({error:"Only the assigned driver can verify this OTP"},403);
   const {data:driverProfile}=await admin.from("driver_profiles").select("verification_status").eq("user_id",authData.user.id).maybeSingle();
   if(driverProfile?.verification_status!=="approved")return json({error:"Admin-approved driver profile required"},403);
   const otp=String(body?.otp||"").trim();if(!/^\d{6}$/.test(otp))return json({error:"Enter the 6-digit OTP"},400);
   const {data,error:rpcError}=await user.rpc("driver_verify_parcel_otp",{p_booking_id:bookingId,p_challenge_type:type,p_otp_hash:await hash(bookingId+":"+type+":"+otp),p_delivery_proof_path:body?.delivery_proof_path||null,p_signature_path:body?.signature_path||null});
   if(rpcError)return json({error:rpcError.message||"Parcel OTP verification failed"},409);
   const result=data as {ok?:boolean;code?:string;attempts_remaining?:number;parcel_status?:string};
   if(!result?.ok){const messages:Record<string,string>={login_required:"Signed-in driver required",driver_not_approved:"Admin-approved driver profile required",assigned_active_parcel_route_not_found:"Assigned active parcel route not found",assigned_active_parcel_trip_not_found:"Assigned active parcel trip not found",invalid_request:"Invalid OTP request",otp_not_found:"Send OTP first",forbidden:"Only assigned driver can verify",otp_already_used:"OTP already used",otp_expired:"OTP expired",attempt_limit:"Too many attempts",incorrect_otp:"Incorrect OTP",assigned_parcel_not_found:"Assigned parcel not found",invalid_parcel_status:"Parcel is not in the required status",delivery_proof_required:"Delivery photo and receiver signature are required",invalid_delivery_proof:"Delivery proof files are invalid"};
    const status=result.code==="otp_expired"?410:result.code==="attempt_limit"?429:result.code==="incorrect_otp"?400:result.code==="forbidden"?403:409;
    return json({error:messages[result.code||""]||"Parcel OTP verification failed",attempts_remaining:result.attempts_remaining},status);
   }
   return json({verified:true,parcel_status:result.parcel_status});
  }
  return json({error:"Unsupported action"},400);
 }catch(e){return json({error:e instanceof Error?e.message:"Unexpected parcel OTP error"},500);}
});
