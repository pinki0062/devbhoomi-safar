import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
async function hash(v:string){const d=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(v));return Array.from(new Uint8Array(d)).map(x=>x.toString(16).padStart(2,"0")).join("");}
function makeOtp(){const a=new Uint32Array(1);crypto.getRandomValues(a);return String(a[0]%1000000).padStart(6,"0");}
function indiaDate(){const p=new Intl.DateTimeFormat("en-CA",{timeZone:"Asia/Kolkata",year:"numeric",month:"2-digit",day:"2-digit"}).formatToParts(new Date());const x=Object.fromEntries(p.map(v=>[v.type,v.value]));return `${x.year}-${x.month}-${x.day}`;}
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
  const {data:g,error:e}=await admin.from("hotel_booking_groups").select("id,customer_id,hotel_id,check_in,booking_status").eq("id",id).maybeSingle();
  if(e||!g)return json({error:"Hotel booking not found."},404);
  const {data:h}=await admin.from("hotels").select("owner_id").eq("id",g.hotel_id).maybeSingle();
  if(action==="generate"){
   if(g.customer_id!==userData.user.id)return json({error:"Only the booking customer can generate this OTP."},403);
   if(g.booking_status!=="confirmed")return json({error:"Hotel booking must be confirmed before check-in."},409);
   if(g.check_in!==indiaDate())return json({error:"Check-in OTP can be generated only on the booking check-in date."},409);
   const {data:old}=await admin.from("hotel_checkin_otp_challenges").select("last_generated_at,verified_at").eq("booking_group_id",id).maybeSingle();
   if(old?.verified_at)return json({error:"Check-in has already been verified."},409);
   if(old?.last_generated_at&&Date.now()-new Date(old.last_generated_at).getTime()<60000)return json({error:"कृपया नया OTP बनाने से पहले 60 सेकंड प्रतीक्षा करें।"},429);
   if(!h?.owner_id)return json({error:"Hotel owner not found."},409);
   const otp=makeOtp(),now=new Date();
   const {error:save}=await admin.from("hotel_checkin_otp_challenges").upsert({booking_group_id:id,customer_id:g.customer_id,hotel_owner_id:h.owner_id,otp_hash:await hash(id+":"+otp),expires_at:new Date(now.getTime()+300000).toISOString(),attempts:0,last_generated_at:now.toISOString(),verified_at:null,created_at:now.toISOString()});
   if(save)return json({error:"Could not create check-in OTP."},500);
   return json({generated:true,otp,expires_in_seconds:300});
  }
  if(action==="verify"){
   if(h?.owner_id!==userData.user.id)return json({error:"Only the hotel owner can verify check-in OTP."},403);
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
 }catch(e){return json({error:e instanceof Error?e.message:"Unexpected error."},500);}
});