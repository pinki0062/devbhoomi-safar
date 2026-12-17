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

    if (action === "generate") {
      if (booking.customer_id !== userData.user.id) return json({error:"Only the booking customer can generate the ride OTP."},403);
      if (!booking.driver_id || !["accepted","driver_arriving"].includes(booking.status)) return json({error:"Ride OTP becomes available after a driver accepts the booking and starts pickup."},409);
      const {data:existing}=await admin.from("taxi_ride_start_otps").select("last_sent_at,verified_at").eq("booking_id",bookingId).maybeSingle();
      if(existing?.verified_at) return json({error:"Ride OTP has already been used."},409);
      if(existing?.last_sent_at && Date.now()-new Date(existing.last_sent_at).getTime()<60000) return json({error:"OTP नया बनाने से पहले 60 सेकंड प्रतीक्षा करें।"},429);
      const otp=makeOtp(),now=new Date();
      const {error:saveError}=await admin.from("taxi_ride_start_otps").upsert({booking_id:bookingId,customer_id:booking.customer_id,driver_id:booking.driver_id,otp_hash:await hash(bookingId+":"+otp),expires_at:new Date(now.getTime()+300000).toISOString(),attempts:0,last_sent_at:now.toISOString(),verified_at:null,created_at:now.toISOString()});
      if(saveError) return json({error:"Could not create ride OTP."},500);
      return json({generated:true,otp,expires_in_seconds:300});
    }

    if (action === "verify") {
      if (booking.driver_id !== userData.user.id) return json({error:"Only the assigned driver can verify this ride OTP."},403);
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
  } catch(error) { return json({error:error instanceof Error?error.message:"Unexpected OTP error."},500); }
});
