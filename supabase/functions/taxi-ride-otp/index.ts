import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
async function hash(value: string) { const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value)); return Array.from(new Uint8Array(digest)).map(x => x.toString(16).padStart(2,"0")).join(""); }
function makeOtp() { const a = new Uint32Array(1); crypto.getRandomValues(a); return String(a[0] % 1_000_000).padStart(6,"0"); }

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);
  const url = Deno.env.get("SUPABASE_URL"), anon = Deno.env.get("SUPABASE_ANON_KEY"), service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anon || !service) return json({ error: "Supabase server configuration is incomplete." }, 503);
  const authorization = req.headers.get("Authorization") || "";
  if (!authorization.startsWith("Bearer ")) return json({ error: "Signed-in session required." }, 401);
  const userClient = createClient(url, anon, { auth: { persistSession:false, autoRefreshToken:false }, global:{ headers:{ Authorization:authorization } } });
  const { data:userData, error:userError } = await userClient.auth.getUser(authorization.slice(7).trim());
  if (userError || !userData.user?.id) return json({ error:"Valid signed-in session required." },401);
  const admin = createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  try {
    const body = await req.json(), action = String(body?.action||""), bookingId = String(body?.booking_id||"");
    if (!bookingId) return json({error:"Booking ID required."},400);
    const {data:booking,error:bookingError}=await admin.from("bookings").select("id,customer_id,driver_id,status").eq("id",bookingId).maybeSingle();
    if (bookingError || !booking) return json({error:"Taxi booking not found."},404);
    if (booking.driver_id !== userData.user.id) return json({error:"Only the assigned driver can manage this ride OTP."},403);
    if (action === "send") {
      if (!["accepted","driver_arriving"].includes(booking.status)) return json({error:"OTP can be sent only after driver acceptance and before ride start."},409);
      const sid=Deno.env.get("TWILIO_ACCOUNT_SID"), token=Deno.env.get("TWILIO_AUTH_TOKEN"), from=Deno.env.get("TWILIO_FROM_NUMBER"), serviceSid=Deno.env.get("TWILIO_MESSAGING_SERVICE_SID");
      if (!sid || !token || (!from && !serviceSid)) return json({error:"Twilio SMS secrets are not configured in Supabase."},503);
      const {data:existing}=await admin.from("taxi_ride_start_otps").select("last_sent_at,verified_at").eq("booking_id",bookingId).maybeSingle();
      if(existing?.verified_at) return json({error:"Ride OTP already verified."},409);
      if(existing?.last_sent_at && Date.now()-new Date(existing.last_sent_at).getTime()<60000) return json({error:"Wait 60 seconds before resending OTP."},429);
      const {data:customer}=await admin.auth.admin.getUserById(booking.customer_id), phone=customer?.user?.phone||"";
      if(!phone) return json({error:"Customer mobile number is unavailable."},409);
      const to=phone.startsWith("+")?phone:"+91"+phone.replace(/\D/g,"");
      const otp=makeOtp(), now=new Date();
      const {error:saveError}=await admin.from("taxi_ride_start_otps").upsert({booking_id:bookingId,customer_id:booking.customer_id,driver_id:userData.user.id,otp_hash:await hash(bookingId+":"+otp),expires_at:new Date(now.getTime()+300000).toISOString(),attempts:0,last_sent_at:now.toISOString(),verified_at:null,created_at:now.toISOString()});
      if(saveError) return json({error:"Could not create ride OTP."},500);
      const params=new URLSearchParams({To:to,Body:`D-SAFAR ride start OTP: ${otp}. Share this code with your driver only when you are ready to start the ride. Valid for 5 minutes.`});
      if(serviceSid) params.set("MessagingServiceSid",serviceSid); else params.set("From",from!);
      const response=await fetch(`https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`,{method:"POST",headers:{Authorization:"Basic "+btoa(sid+":"+token),"Content-Type":"application/x-www-form-urlencoded"},body:params.toString()});
      const result=await response.json().catch(()=>({}));
      if(!response.ok){await admin.from("taxi_ride_start_otps").delete().eq("booking_id",bookingId);return json({error:result?.message||"SMS provider rejected OTP."},502);}
      return json({sent:true,expires_in_seconds:300});
    }
    if(action === "verify") {
      const otp=String(body?.otp||"").trim();
      if(!/^\d{6}$/.test(otp)) return json({error:"Enter the 6-digit OTP."},400);
      const {data,error}=await userClient.rpc("driver_verify_taxi_ride_start_otp_atomic",{p_booking_id:bookingId,p_otp_hash:await hash(bookingId+":"+otp)});
      if(error) return json({error:error.message||"Could not verify ride OTP."},409);
      const result=data as {ok?:boolean;code?:string;attempts_remaining?:number;ride_status?:string};
      if(!result?.ok) {
        const messages:Record<string,string>={login_required:"Signed-in session required.",invalid_request:"Invalid OTP request.",otp_not_found:"Send the ride OTP first.",forbidden:"Only the assigned driver can verify this OTP.",otp_already_used:"OTP already used.",otp_expired:"OTP expired. Send a new OTP.",attempt_limit:"Too many attempts. Send a new OTP.",incorrect_otp:"Incorrect customer mobile OTP.",assigned_booking_not_found:"Assigned ride not found.",invalid_ride_status:"Ride is not in a startable status."};
        const status=result?.code==="otp_expired"?410:result?.code==="attempt_limit"?429:result?.code==="otp_not_found"?404:result?.code==="forbidden"?403:result?.code==="incorrect_otp"?400:409;
        return json({error:messages[result?.code||""]||"Could not verify ride OTP.",attempts_remaining:result?.attempts_remaining},status);
      }
      return json({verified:true,ride_status:result.ride_status||"ongoing"});
    }
    return json({error:"Unsupported action."},400);
  } catch(error) { return json({error:error instanceof Error?error.message:"Unexpected OTP error."},500); }
});
