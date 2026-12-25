import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { fetchWithTimeout, readProviderJson, isValidRequestId, readRequestJson, isAllowedOrigin, parseAllowedOrigins } from "./security.ts";
const BASE="https://api.nacaller.com/api/verify";
const secretPattern=/^[0-9a-f]{64}$/;
const uuidPattern=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const phonePattern=/^[6-9][0-9]{9}$/;
const toHex=(x:Uint8Array)=>Array.from(x).map(n=>n.toString(16).padStart(2,"0")).join("");
const randomSecret=()=>toHex(crypto.getRandomValues(new Uint8Array(32)));
const otpCode=()=>{const a=new Uint32Array(1);do{crypto.getRandomValues(a)}while(a[0]>=4294000000);return String(a[0]%1000000).padStart(6,"0")};
function phone10(v:unknown):string|null{
 if(typeof v!=="string")return null;
 const p=v.trim().replace(/^\+91/,"");
 return phonePattern.test(p)?p:null;
}
async function hmac(secret:string,value:string){
 const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]);
 return toHex(new Uint8Array(await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(value))));
}
async function provider(path:string,method:string,body?:unknown){
 const key=Deno.env.get("NACALLER_API_KEY");
 if(!key)throw Object.assign(new Error("Provider unavailable"),{status:503});
 const response=await fetchWithTimeout(BASE+path,{method,headers:{Authorization:"Bearer "+key,"Content-Type":"application/json"},...(body?{body:JSON.stringify(body)}:{})});
 if(!response.ok)throw Object.assign(new Error("Provider failed"),{status:[402,429].includes(response.status)?response.status:503});
 return await readProviderJson(response);
}
async function issueSession(db:any,phone:string,allowCreate:boolean,expectedUser?:string){
 const {data:rows,error}=await db.rpc("service_mobile_login_account",{p_phone:phone});
 if(error||!Array.isArray(rows)||rows.length>1)throw new Error("Account lookup unavailable");
 let account=rows[0], email=`phone-${phone}@login.devbhoomisafar.invalid`,id:string;
 if(account){
   if(account.is_admin|| (expectedUser&&account.user_id!==expectedUser))throw Object.assign(new Error("Account unavailable"),{status:403});
   id=account.user_id;
   if(account.email&&account.confirmed_email)email=account.email;
   else if(account.email&&account.email!==email)throw Object.assign(new Error("Account needs support"),{status:409});
   else{
     const {error:e}=await db.auth.admin.updateUserById(id,{email,email_confirm:true});
     if(e)throw new Error("Account update unavailable");
   }
 }else{
   if(!allowCreate||expectedUser)throw Object.assign(new Error("Account unavailable"),{status:403});
   const {data,error:e}=await db.auth.admin.createUser({email,email_confirm:true,phone:"+91"+phone,phone_confirm:true});
   if(e||!data.user?.id)throw new Error("Account creation unavailable");
   id=data.user.id;
 }
 const {data:link,error:linkError}=await db.auth.admin.generateLink({type:"magiclink",email});
 if(linkError||link?.user?.id!==id||typeof link?.properties?.hashed_token!=="string")throw new Error("Session unavailable");
 return {userId:id,auth:{token_hash:link.properties.hashed_token,type:"magiclink"}};
}
Deno.serve(async(req)=>{
 const origin=req.headers.get("origin"), origins=parseAllowedOrigins(Deno.env.get("NACALLER_ALLOWED_ORIGINS"));
 const headers=new Headers({"Content-Type":"application/json","Cache-Control":"no-store","Vary":"Origin","Access-Control-Allow-Headers":"authorization,x-client-info,apikey,content-type","Access-Control-Allow-Methods":"POST,OPTIONS"});
 if(origin&&isAllowedOrigin(origin,origins))headers.set("Access-Control-Allow-Origin",origin);
 const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers});
 if(!isAllowedOrigin(origin,origins))return json({error:"origin_not_allowed"},403);
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 if(req.method!=="POST")return json({error:"method_not_allowed"},405);
 try{
  const b=await readRequestJson(req),url=Deno.env.get("SUPABASE_URL"),key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!url||!key)return json({error:"service_unavailable"},503);
  if(b.action==="readiness")return json({missed_call_configured:Boolean(Deno.env.get("NACALLER_API_KEY"))});
  const phone=phone10(b.phone);
  if(!phone)return json({error:"invalid_phone"},400);
  const db=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
  const audit=async(event:string,method:string,status?:number)=>{
    const {error}=await db.rpc("service_mobile_login_audit",{p_phone_hash:await hmac(key,"audit:"+phone),p_method:method,p_event:event,p_provider_status:status??null});
    if(error)console.error("Login audit unavailable");
  };
  if(b.action==="start_missed_call"){
   if(!Deno.env.get("NACALLER_API_KEY"))return json({error:"missed_call_unavailable"},503);
   const ip=req.headers.get("cf-connecting-ip")?.trim();
   const {data:allowed,error}=await db.rpc("nacaller_allow_start_v2",{p_phone:phone,p_ip_hash:ip&&ip.length<=64?await hmac(key,"ip:"+ip):null});
   if(error)return json({error:"service_unavailable"},503);
   if(allowed!==true){await audit("rate_limited","missed_call",429);return json({error:"rate_limited"},429)}
   await audit("request_started","missed_call");
   let data:Record<string,unknown>;
   try{data=await provider("/start","POST",{phone,reference:phone})}catch(e){await audit("provider_failed","missed_call",Number((e as any).status)||503);throw e}
   const callNumber=String(data.callNumber??"").replace(/[\s-]/g,"");
   if(!isValidRequestId(data.requestId)||!/^\+?[0-9]{8,15}$/.test(callNumber))return json({error:"provider_unavailable"},503);
   const providerExpiry=typeof data.expiresAt==="string"?Date.parse(data.expiresAt):NaN;
   const expiry=Math.min(Date.now()+300000,Number.isFinite(providerExpiry)?providerExpiry:Infinity);
   if(expiry<=Date.now())return json({error:"expired"},410);
   const requestToken=randomSecret();
   const {error:save}=await db.from("nacaller_verifications").insert({request_id:data.requestId,phone,method:"missed_call",expires_at:new Date(expiry).toISOString(),status:"pending",request_nonce_hash:await hmac(key,"nonce:"+requestToken)});
   if(save)return json({error:"service_unavailable"},503);
   return json({method:"missed_call",requestId:data.requestId,requestToken,callNumber,expiresAt:new Date(expiry).toISOString()});
  }
  if(b.action==="finish_missed_call"){
   if(!isValidRequestId(b.requestId)||typeof b.requestToken!=="string"||!secretPattern.test(b.requestToken))return json({error:"invalid_request"},400);
   const nonce=await hmac(key,"nonce:"+b.requestToken);
   const {data:saved,error}=await db.from("nacaller_verifications").select("request_id,expires_at,used_at").eq("request_id",b.requestId).eq("phone",phone).eq("method","missed_call").eq("request_nonce_hash",nonce).maybeSingle();
   if(error||!saved||saved.used_at||Date.parse(saved.expires_at)<=Date.now())return json({error:"expired"},410);
   let upstream:Record<string,unknown>;
   try{upstream=await provider("/status/"+encodeURIComponent(b.requestId),"GET")}catch(e){await audit("provider_failed","missed_call",Number((e as any).status)||503);throw e}
   if(upstream.status==="expired")return json({error:"expired"},410);
   if(upstream.verified!==true||phone10(upstream.phone)!==phone)return json({pending:true});
   const {data:used,error:consume}=await db.rpc("service_consume_missed_call_nonce",{p_request_id:b.requestId,p_phone:phone,p_nonce_hash:nonce});
   if(consume||used!==true)return json({error:"expired"},409);
   const {userId,auth}=await issueSession(db,phone,true);
   const deviceSecret=randomSecret();
   const {data:enrolled,error:enrollError}=await db.rpc("service_enroll_mobile_login_device",{p_user_id:userId,p_phone:phone,p_device_hash:await hmac(key,"device:"+deviceSecret)});
   if(enrollError||enrolled!==true)return json({error:"service_unavailable"},503);
   await audit("verified","missed_call");
   return json({auth,deviceSecret});
  }
  if(b.action==="start_repeat"||b.action==="finish_repeat"){
   if(typeof b.deviceSecret!=="string"||!secretPattern.test(b.deviceSecret))return json({error:"missed_call_required"},403);
   const deviceHash=await hmac(key,"device:"+b.deviceSecret);
   if(b.action==="start_repeat"){
    const challengeId=crypto.randomUUID(),code=otpCode();
    const {data:status,error}=await db.rpc("service_start_mobile_repeat",{p_phone:phone,p_device_hash:deviceHash,p_challenge_id:challengeId,p_code_hash:await hmac(key,"code:"+challengeId+":"+code)});
    if(error)return json({error:"service_unavailable"},503);
    if(status!=="generated")return json({error:status},status==="cooldown"?429:403);
    await audit("request_started","app_generated");
    return json({method:"app_generated",challengeId,code,expiresIn:300});
   }
   if(typeof b.challengeId!=="string"||!uuidPattern.test(b.challengeId)||typeof b.code!=="string"||!/^\d{6}$/.test(b.code))return json({error:"invalid_request"},400);
   const {data:status,error}=await db.rpc("service_consume_mobile_repeat",{p_phone:phone,p_device_hash:deviceHash,p_challenge_id:b.challengeId,p_code_hash:await hmac(key,"code:"+b.challengeId+":"+b.code)});
   if(error)return json({error:"service_unavailable"},503);
   if(status?.code!=="verified"){
    if(status?.code==="incorrect")await audit("wrong_code","app_generated",400);
    return json({error:status?.code||"service_unavailable",attempts_remaining:status?.attempts_remaining},status?.code==="attempt_limit"?429:400);
   }
   const {auth}=await issueSession(db,phone,false,status.user_id);
   await audit("verified","app_generated");
   return json({auth});
  }
  return json({error:"invalid_request"},400);
 }catch(e){console.error("Mobile phone login failed");const status=Number((e as any)?.status);return json({error:status===402?"provider_credits_unavailable":status===429?"rate_limited":"service_unavailable"},[402,403,409,429,503].includes(status)?status:503)}
});
