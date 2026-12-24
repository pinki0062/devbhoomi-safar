// REAL Auth + PostgREST, disposable local stack only. No Expo requests, no real emergency.
// Run with the path to a private CLI 'status -o json' file and the generated migration basename.
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { createRpcClient } from '../supabase/functions/sos-push-worker/worker.mjs';

const [statusPath,migrationName] = process.argv.slice(2);
function check(condition,label) { if (!condition) throw Error(label); }
const own = Object.hasOwn;
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const sqlId = v => { check(typeof v==='string' && uuid.test(v),'Invalid test fixture UUID'); return "'" + v + "'::uuid"; };
const localUrl = (value,protocol,port) => {
  check(typeof value==='string','Missing local connection');
  const u=new URL(value);
  check(u.protocol===protocol && ['127.0.0.1','localhost','[::1]'].includes(u.hostname) && u.port===port,
    'Refused non-loopback or unexpected test port');
  return u;
};
const cfg=JSON.parse(readFileSync(statusPath,'utf8'));
check(!cfg.LINKED_PROJECT_REF && !cfg.PROJECT_REF,'Refused linked project');
const api=localUrl(cfg.API_URL,'http:','54321').origin;
const database=localUrl(cfg.DB_URL,'postgresql:','54322').href;
const pub=cfg.PUBLISHABLE_KEY || cfg.ANON_KEY;
const service=cfg.SERVICE_ROLE_KEY;
check(typeof pub==='string' && typeof service==='string','Missing ephemeral CLI keys');
check(typeof migrationName==='string' && /^\d{14}_sos_push_delivery\.sql$/.test(migrationName),'Invalid CLI-generated migration name');
function db(sql) {
  const p=spawnSync('psql',['-X','-q','-v','ON_ERROR_STOP=1','-At',database],{
    input:sql,encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'5'},timeout:15000
  });
  if (p.status!==0) throw Error('Local fixture database SQL failed');
  return p.stdout.trim();
}
const version=migrationName.split('_')[0];
check(db("select count(*) from supabase_migrations.schema_migrations where version='"+version+"';")==='1',
  'CLI-generated delivery migration not applied exactly once');
console.log('PASS: generated migration recorded by real Supabase CLI');

async function request(path,{method='GET',key=pub,access,body,prefer}={}) {
  check(path.startsWith('/auth/v1/') || path.startsWith('/rest/v1/'),'Unexpected local API route');
  const headers={apikey:key,'Content-Type':'application/json'};
  if(access) headers.Authorization='Bearer '+access;
  if(prefer) headers.Prefer=prefer;
  const res=await fetch(api+path,{method,headers,body:body===undefined?undefined:JSON.stringify(body),
    redirect:'error',signal:AbortSignal.timeout(12000)});
  let data=null;
  try { data=await res.json(); } catch (_) {}
  return {ok:res.ok,status:res.status,data};
}
function requireOK(response,label) {
  // Do not print responses, session or API keys. Only a bounded safe error code.
  const code=response.data?.code || response.data?.error_code;
  const safeCode=typeof code==='string' && /^[a-zA-Z0-9_]{1,40}$/.test(code) ? ' '+code : '';
  check(response.ok,label+' HTTP '+response.status+safeCode);
  return response.data;
}
const suffix=randomUUID().slice(0,8);
const password='D-SAFAR-fixture-'+randomUUID()+'-A9!';
const users={};
async function createUser(label) {
  const email=label+'-'+suffix+'@example.test';
  const data=requireOK(await request('/auth/v1/admin/users',{method:'POST',key:service,access:service,
    body:{email,password,email_confirm:true}}),'Create local test account '+label);
  const id=data?.id || data?.user?.id;
  check(uuid.test(id||''),'Local Auth did not create test user');
  users[label]={id,email};
}
async function signIn(label) {
  const u=users[label];
  const data=requireOK(await request('/auth/v1/token?grant_type=password',{method:'POST',
    body:{email:u.email,password}}),'Real Auth password login '+label);
  check(data?.user?.id===u.id && typeof data.access_token==='string' && typeof data.refresh_token==='string','Auth session missing');
  u.access=data.access_token; u.refresh=data.refresh_token;
  u.session=JSON.parse(Buffer.from(u.access.split('.')[1],'base64url').toString('utf8')).session_id;
  check(uuid.test(u.session||''),'Auth session_id missing');
  return u;
}
async function register(user,token,extra={}) {
  return request('/rest/v1/device_push_tokens?on_conflict=expo_push_token',{method:'POST',access:user.access,
    prefer:'resolution=merge-duplicates,return=representation',
    body:{user_id:user.id,expo_push_token:token,platform:'android',last_seen_at:new Date().toISOString(),...extra}});
}
async function ownTokens(user) {
  return requireOK(await request('/rest/v1/device_push_tokens?select=id,user_id,expo_push_token,push_session_id',{access:user.access}),'Own device RLS read');
}
async function deny(path,user,body,label) {
  const response=await request(path,{method:'POST',access:user?.access,body});
  check(!response.ok && response.status>=400 && response.status<500,label+' not denied');
}
const rpc=createRpcClient({url:api,serviceKey:service});
const claim=()=>rpc.rpc('dsafar_sos_push_claim',{p_limit:10});
const authorize=job=>rpc.rpc('dsafar_sos_push_authorize',{p_id:job.id,p_lease:job.lease_id});
const finish=(job,outcome,code=null,ticket=null)=>rpc.rpc('dsafar_sos_push_finish',{
  p_id:job.id,p_lease:job.lease_id,p_outcome:outcome,p_code:code,p_ticket:ticket
});
async function main() {
  for(const name of ['owner','operator','ordinary']) await createUser(name);
  const owner=await signIn('owner'), operator=await signIn('operator'), ordinary=await signIn('ordinary');
  console.log('PASS: real local GoTrue issued three independent authenticated sessions');
  db('insert into public.admin_accounts(user_id,admin_level,active,permission_set) values ('+
    sqlId(owner.id)+",'Owner',true,'[]'),("+sqlId(operator.id)+",'Operator',true,'[\"complaints\"]');");
  const tO='ExpoPushToken[local_owner_'+suffix+']',tP='ExpoPushToken[local_operator_'+suffix+']',
    tU='ExpoPushToken[local_ordinary_'+suffix+']';
  const forged=requireOK(await register(owner,tO,{push_session_id:operator.session,last_seen_at:'2099-01-01T00:00:00Z',created_at:'2000-01-01T00:00:00Z'}),'Owner device upsert');
  check(Array.isArray(forged) && forged.length===1 && forged[0].push_session_id===owner.session,
    'Session binding failed to override client-supplied session');
  check(Date.parse(forged[0].last_seen_at)<Date.now()+60000 && Date.parse(forged[0].created_at)>Date.now()-60000,'Server registration timestamps not enforced');
  requireOK(await register(operator,tP),'Safety Operator upsert');
  requireOK(await register(ordinary,tU),'Ordinary account upsert');
  const owned=await ownTokens(owner);
  check(owned.length===1 && owned.every(x=>x.user_id===owner.id),'RLS exposes other accounts');
  const stolen=await register(ordinary,tO);
  check(!stolen.ok && stolen.status>=400 && stolen.status<500,'Cross-account token takeover allowed');
  check((await ownTokens(owner)).some(x=>x.expo_push_token===tO),'Original owner token lost');
  await deny('/rest/v1/rpc/dsafar_sos_push_claim',ordinary,{p_limit:10},'Ordinary user worker RPC');
  await deny('/rest/v1/rpc/dsafar_sos_push_claim',owner,{p_limit:10},'Admin client worker RPC');
  await deny('/rest/v1/rpc/dsafar_sos_push_claim',null,{p_limit:10},'Anon worker RPC');
  console.log('PASS: real JWT RLS, server session binding, anti-takeover and service-only worker RPC');

  const previousSession=owner.session;
  const refreshed=requireOK(await request('/auth/v1/token?grant_type=refresh_token',{method:'POST',
    body:{refresh_token:owner.refresh}}),'Real GoTrue refresh');
  owner.access=refreshed.access_token; owner.refresh=refreshed.refresh_token;
  owner.session=JSON.parse(Buffer.from(owner.access.split('.')[1],'base64url').toString('utf8')).session_id;
  check(owner.session===previousSession,'Unexpected refresh session identity');
  requireOK(await register(owner,tO),'Registration after Auth refresh');
  check((await ownTokens(owner))[0].push_session_id===owner.session,'Refreshed token lost session binding');
  console.log('PASS: real Auth refresh/session token registration lifecycle');

  db("insert into public.sos_incidents(source,status) values('driver_sos','open');");
  const jobs=await claim();
  check(Array.isArray(jobs) && jobs.length===2,'Expected only Owner and Safety Operator to be claimed');
  const matched=[];
  for(const job of jobs) matched.push({job,token:await authorize(job)});
  const oj=matched.find(x=>x.token===tO)?.job, pj=matched.find(x=>x.token===tP)?.job;
  check(oj && pj && matched.every(x=>[tO,tP].includes(x.token)),'Worker recipient derivation unsafe');
  db('update public.admin_accounts set permission_set=\'[]\' where user_id='+sqlId(operator.id)+';');
  check(await authorize(pj)===null,'Revoked Safety privilege still authorized');
  check(await finish(pj,'skipped','not_authorized')===true,'Safety revocation skip not recorded');

  // Actual sign-out must delete the server session, cascade only that device,
  // invalidate the pending job and reject even a still-unexpired old access JWT.
  const priorAccess=owner.access;
  requireOK(await request('/auth/v1/logout?scope=local',{method:'POST',access:owner.access}),'Real GoTrue local logout');
  check(db('select count(*) from auth.sessions where id='+sqlId(owner.session)+';')==='0','Actual logout did not remove Auth session');
  check(db('select count(*) from public.device_push_tokens where push_session_id='+sqlId(owner.session)+';')==='0','Device row did not cascade on actual Auth logout');
  check(await authorize(oj)===null,'Logged-out Owner device remains authorized');
  check(await finish(oj,'skipped','not_authorized')===true,'Logout skip not recorded');
  const stale=await register({...owner,access:priorAccess},'ExpoPushToken[stale_'+suffix+']');
  check(!stale.ok && stale.status>=400 && stale.status<500,'Revoked session registered a new token');
  requireOK(await register(ordinary,tO),'Same device can opt in for different valid account after logout');
  const after=await ownTokens(ordinary);
  check(after.some(x=>x.expo_push_token===tO && x.push_session_id===ordinary.session),'New account binding failed');
  check((await ownTokens(operator)).some(x=>x.expo_push_token===tP),'Logout deleted unrelated device');
  console.log('PASS: real GoTrue logout, cascade, stale JWT rejection, account switch and current Admin permission recheck');

  db("update public.sos_incidents set status='resolved' where status='open';");
  check((await claim()).length===0,'Resolved or unauthorized incident was claimed');
  console.log('PASS: no real Expo request; isolated Auth/PostgREST/SOS integration completed');
}
main().catch(error=>{
  // All assertions contain fixed labels/status codes; avoid raw fetch stacks or secrets.
  const message=typeof error?.message==='string' ? error.message : 'Unknown local integration failure';
  console.error('FAIL: '+message.replace(/(?:sb_(?:publishable|secret)_[A-Za-z0-9_-]+|eyJ[A-Za-z0-9_.-]+)/g,'[REDACTED]'));
  process.exitCode=1;
});
