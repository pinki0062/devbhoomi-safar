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
  if(!/^[0-9a-f-]{36}$/i.test(bookingId)||!["pickup","delivery"].includes(type))return json({error:"Booking ID and pickup/delivery challenge type required"},400);
  if(action==="generate"){
   const otp=makeOtp();
   const {data:status,error}=await admin.rpc("service_generate_parcel_handover_otp",{p_booking_id:bookingId,p_challenge_type:type,p_user_id:authData.user.id,p_otp_hash:await hash(bookingId+":"+type+":"+otp)});
   if(error)return json({error:"Could not generate parcel OTP"},503);
   if(status!=="generated")return json({error:status==="cooldown_or_used"?"Wait 60 seconds or OTP already used":status==="forbidden"?"Only the verified sender or receiver can generate this code":"Parcel handover is not available"},status==="forbidden"?403:status==="cooldown_or_used"?429:409);
   return json({generated:true,otp,expires_in_seconds:300});
  }
  if(action==="verify"){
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
 }catch(e){return json({error:"Unexpected parcel OTP error"},500);}
});
