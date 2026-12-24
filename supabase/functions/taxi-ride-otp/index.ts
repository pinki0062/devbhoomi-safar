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
    if (action === "generate") {
      const otp=makeOtp();
      const {data:status,error:saveError}=await admin.rpc("service_generate_taxi_ride_otp",{p_booking_id:bookingId,p_customer_id:userData.user.id,p_otp_hash:await hash(bookingId+":"+otp)});
      if(saveError) return json({error:"Could not create ride OTP."},500);
      if(status!=="generated") return json({error:status==="cooldown"?"OTP नया बनाने से पहले 60 सेकंड प्रतीक्षा करें।":status==="already_used"?"Ride OTP has already been used.":"Ride OTP is not available."},status==="cooldown"?429:status==="forbidden"?403:409);
      return json({generated:true,otp,expires_in_seconds:300});
    }

    if (action === "verify") {
      const otp=String(body?.otp||"").trim();
      if(!/^\d{6}$/.test(otp)) return json({error:"Enter the 6-digit OTP."},400);
      const {data,error}=await userClient.rpc("driver_verify_taxi_ride_start_otp_atomic",{p_booking_id:bookingId,p_otp_hash:await hash(bookingId+":"+otp)});
      if(error) return json({error:error.message||"Could not verify ride OTP."},409);
      const result=data as {ok?:boolean;code?:string;attempts_remaining?:number;ride_status?:string};
      if(!result?.ok) {
        const messages:Record<string,string>={login_required:"Signed-in session required.",invalid_request:"Invalid OTP request.",otp_not_found:"Customer must generate the ride OTP first.",forbidden:"Only the assigned driver can verify this OTP.",otp_already_used:"OTP already used.",otp_expired:"OTP expired. Customer can generate a new OTP.",attempt_limit:"Too many attempts. Customer can generate a new OTP.",incorrect_otp:"गलत Ride OTP है।",assigned_booking_not_found:"Assigned ride not found.",invalid_ride_status:"Ride is not in a startable status."};
        const status=result?.code==="otp_expired"?410:result?.code==="attempt_limit"?429:result?.code==="otp_not_found"?404:result?.code==="forbidden"?403:result?.code==="incorrect_otp"?400:409;
        return json({error:messages[result?.code||""]||"Could not verify ride OTP.",attempts_remaining:result?.attempts_remaining},status);
      }
      return json({verified:true,ride_status:result.ride_status||"ongoing"});
    }
    return json({error:"Unsupported action."},400);
  } catch(error) { return json({error:"Unexpected OTP error."},500); }
});
