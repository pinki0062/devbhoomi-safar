import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
async function hash(v:string){const d=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(v));return Array.from(new Uint8Array(d)).map(x=>x.toString(16).padStart(2,"0")).join("");}
function makeOtp(){const a=new Uint32Array(1);crypto.getRandomValues(a);return String(a[0]%1000000).padStart(6,"0");}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"POST required"},405);
 const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
 if(!url||!anon||!service)return json({error:"Server configuration incomplete."},503);
 const auth=req.headers.get("Authorization")||"";
 if(!auth.startsWith("Bearer "))return json({error:"Login required."},401);
 const userClient=createClient(url,anon,{auth:{persistSession:false,autoRefreshToken:false},global:{headers:{Authorization:auth}}});
 const {data:userData,error:userError}=await userClient.auth.getUser(auth.slice(7).trim());
 if(userError||!userData.user?.id)return json({error:"Valid login required."},401);
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 try{
  const body=await req.json(),action=String(body?.action||""),id=String(body?.booking_group_id||"");
  if(!id)return json({error:"Hotel booking ID required."},400);
  if(action==="generate"){
   const otp=makeOtp();
   const {data:status,error:save}=await admin.rpc("service_generate_hotel_checkin_otp",{p_booking_group_id:id,p_customer_id:userData.user.id,p_otp_hash:await hash(id+":"+otp)});
   if(save)return json({error:"Could not create check-in OTP."},500);
   if(status!=="generated")return json({error:status==="cooldown"?"कृपया नया OTP बनाने से पहले 60 सेकंड प्रतीक्षा करें।":status==="already_used"?"Check-in has already been verified.":"Check-in OTP is not available."},status==="cooldown"?429:status==="forbidden"?403:409);
   return json({generated:true,otp,expires_in_seconds:300});
  }
  if(action==="verify"){
   const otp=String(body?.otp||"").trim();if(!/^\d{6}$/.test(otp))return json({error:"Enter the 6-digit OTP."},400);
   const {data,error}=await userClient.rpc("hotel_owner_verify_checkin_otp",{p_booking_group_id:id,p_otp_hash:await hash(id+":"+otp)});
   if(error)return json({error:error.message||"OTP verification failed."},409);
   const v=data as {ok?:boolean;code?:string;attempts_remaining?:number};
   if(!v?.ok){
    const messages:Record<string,string>={login_required:"Login required.",invalid_request:"Invalid request.",booking_not_found:"Booking not found.",forbidden:"Only the registered hotel owner can verify this OTP.",booking_not_confirmed:"Only confirmed bookings can check in.",not_checkin_date:"Check-in OTP is valid only on the check-in date.",otp_not_found:"Customer must generate the check-in OTP first.",otp_already_used:"This OTP has already been used.",otp_expired:"OTP expired. Customer can generate a new OTP.",attempt_limit:"Maximum attempts reached. Customer can generate a new OTP.",incorrect_otp:"गलत Check-in OTP है।"};
    const status=v.code==="incorrect_otp"?400:v.code==="forbidden"?403:v.code==="otp_expired"?410:v.code==="attempt_limit"?429:v.code==="otp_not_found"?404:409;
    return json({error:messages[v.code||""]||"OTP verification failed.",attempts_remaining:v.attempts_remaining},status);
   }
   return json({verified:true});
  }
  return json({error:"Unsupported action."},400);
 }catch(e){return json({error:"Unexpected error."},500);}
});