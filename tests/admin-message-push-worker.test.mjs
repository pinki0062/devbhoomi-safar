import test from 'node:test';
import assert from 'node:assert/strict';
import { createAdminMessagePushHandler, createRpcClient, runAdminMessagePushBatch } from '../supabase/functions/admin-message-push-worker/worker.mjs';

const id='00000000-0000-4000-8000-000000000001',lease='00000000-0000-4000-8000-000000000002';
const send={id,lease_id:lease,kind:'send',attempt:1};
const receipt={...send,kind:'receipt',ticket_id:'ticket-123'};
const token='ExpoPushToken[example_device]';
const secret='unit-test-secret-not-a-real-secret-00000000';
const json=(value,status=200) => new Response(JSON.stringify(value),{status,headers:{'Content-Type':'application/json'}});
function fixture({jobs=[send],authorization=token,authorizeError=false,finishResult=true,provider=json({data:[{status:'ok',id:'ticket-123'}]})}={}) {
  const calls=[], outbound=[];
  const db={rpc:async(name,args)=>{
    calls.push({name,args});
    if(name==='dsafar_admin_message_push_claim') return jobs;
    if(name==='dsafar_admin_message_push_authorize') {
      if(authorizeError) throw Error('sensitive database failure');
      return authorization;
    }
    if(name==='dsafar_admin_message_push_finish') return finishResult;
    throw Error('Unexpected RPC');
  }};
  const fetcher=async(url,options)=>{
    outbound.push({url,options,body:JSON.parse(options.body)});
    if(provider instanceof Error) throw provider;
    return provider.clone();
  };
  const run=()=>runAdminMessagePushBatch({db,fetcher,accessToken:'test-expo-access'});
  const outcome=()=>calls.find(c=>c.name==='dsafar_admin_message_push_finish')?.args;
  return {db,fetcher,run,outcome,calls,outbound};
}
test('worker disabled by default, no DB or Expo access',async()=>{
  const f=fixture();
  const handler=createAdminMessagePushHandler({enabled:false,workerSecret:secret,accessToken:'test',db:f.db,fetcher:f.fetcher});
  const response=await handler(new Request('https://test.invalid',{method:'POST',headers:{'x-dsafar-worker-secret':secret}}));
  assert.equal(response.status,503); assert.equal(f.calls.length,0); assert.equal(f.outbound.length,0);
});
test('missing/wrong secret and GET never call the database',async()=>{
  const f=fixture();
  const handler=createAdminMessagePushHandler({enabled:true,workerSecret:secret,accessToken:'test',db:f.db,fetcher:f.fetcher});
  assert.equal((await handler(new Request('https://test.invalid'))).status,405);
  assert.equal((await handler(new Request('https://test.invalid',{method:'POST'}))).status,401);
  assert.equal((await handler(new Request('https://test.invalid',{method:'POST',headers:{'x-dsafar-worker-secret':'wrong'}}))).status,401);
  assert.equal(f.calls.length,0);
});
test('authenticated worker ignores client recipient/body and sends a generic, fixed message',async()=>{
  const f=fixture();
  const handler=createAdminMessagePushHandler({enabled:true,workerSecret:secret,accessToken:'test',db:f.db,fetcher:f.fetcher});
  const response=await handler(new Request('https://test.invalid',{method:'POST',headers:{'x-dsafar-worker-secret':secret},
    body:JSON.stringify({recipient:'attacker',token:'ExpoPushToken[evil]',body:'private location',incident_id:id})}));
  assert.equal(response.status,200);
  assert.deepEqual(await response.json(),{claimed:1,recorded:1,uncertain:0});
  assert.deepEqual(f.outbound[0].body,[{to:token,title:'D-SAFAR',body:'ऐप में नई सूचना है। खोलकर देखें।',channelId:'dsafar-updates',sound:'default',data:{dsafarAdminMessage:true},priority:'high',ttl:604800}]);
  assert.equal(f.outbound[0].url,'https://exp.host/--/api/v2/push/send');
  assert.equal(f.outcome().p_outcome,'ticketed');
  assert.equal(f.outcome().p_ticket,'ticket-123');
  assert.deepEqual(f.calls.map(c=>c.name),['dsafar_admin_message_push_claim','dsafar_admin_message_push_authorize','dsafar_admin_message_push_finish']);
});
test('revoked recipient/session: null authorization skips outbound push',async()=>{
  const f=fixture({authorization:null}); await f.run();
  assert.equal(f.outbound.length,0); assert.equal(f.outcome().p_outcome,'skipped');
  assert.equal(f.outcome().p_code,'not_authorized');
});
test('preflight database failure safe bounded retry without sending',async()=>{
  const f=fixture({authorizeError:true}); await f.run();
  assert.equal(f.outbound.length,0); assert.equal(f.outcome().p_outcome,'retry');
  assert.equal(f.outcome().p_code,'preflight_unavailable');
});
test('invalid authorized token is never transmitted',async()=>{
  const f=fixture({authorization:'invalid-token'}); await f.run();
  assert.equal(f.outbound.length,0); assert.equal(f.outcome().p_code,'invalid_token');
});
test('HTTP 429 explicit rejection can be retried',async()=>{
  const f=fixture({provider:json({errors:[]},429)}); await f.run();
  assert.equal(f.outcome().p_outcome,'retry'); assert.equal(f.outcome().p_code,'rate_limited');
});
test('provider ticket rate limit can be retried',async()=>{
  const f=fixture({provider:json({data:[{status:'error',details:{error:'MessageRateExceeded'}}]})}); await f.run();
  assert.equal(f.outcome().p_outcome,'retry');
});
test('device not registered produces scoped cleanup result',async()=>{
  const f=fixture({provider:json({data:[{status:'error',details:{error:'DeviceNotRegistered'}}]})}); await f.run();
  assert.equal(f.outcome().p_outcome,'failed'); assert.equal(f.outcome().p_code,'device_unregistered');
  assert.deepEqual(Object.keys(f.outcome()).sort(),['p_code','p_id','p_lease','p_outcome','p_ticket']);
});
test('server error and ambiguous network response are not blindly retried',async()=>{
  for(const provider of [json({error:'upstream'},500),new Error('ambiguous timeout'),json({data:[]})]){
    const f=fixture({provider}); await f.run(); assert.equal(f.outcome().p_outcome,'unknown');
    assert.equal(f.outbound.length,1);
  }
});
test('provider auth details remain secret and are not treated as delivered',async()=>{
  const f=fixture({provider:json({error:'secret data'},401)}); await f.run();
  assert.equal(f.outcome().p_outcome,'failed'); assert.equal(f.outcome().p_code,'provider_auth');
  assert.ok(!JSON.stringify(f.outcome()).includes('secret data'));
});
test('receipt OK means provider accepted; receipt job never calls send',async()=>{
  const f=fixture({jobs:[receipt],provider:json({data:{'ticket-123':{status:'ok'}}})}); await f.run();
  assert.equal(f.outbound[0].url,'https://exp.host/--/api/v2/push/getReceipts');
  assert.deepEqual(f.outbound[0].body,{ids:['ticket-123']});
  assert.equal(f.outcome().p_outcome,'provider_accepted');
  assert.ok(!f.calls.some(c=>c.name==='dsafar_admin_message_push_authorize'));
});
test('missing receipt and lookup outage retry receipt only',async()=>{
  for(const provider of [json({data:{}}),json({},503),new Error('offline')]){
    const f=fixture({jobs:[receipt],provider}); await f.run();
    assert.equal(f.outcome().p_outcome,'ticketed');
    assert.equal(f.outbound.length,1); assert.ok(f.outbound[0].url.endsWith('getReceipts'));
  }
});
test('receipt DeviceNotRegistered requests scoped cleanup',async()=>{
  const f=fixture({jobs:[receipt],provider:json({data:{'ticket-123':{status:'error',details:{error:'DeviceNotRegistered'}}}})}); await f.run();
  assert.equal(f.outcome().p_code,'device_unregistered'); assert.equal(f.outcome().p_outcome,'failed');
});
test('stale lease or persistence error is uncertain, not success',async()=>{
  const f=fixture({finishResult:false}); assert.deepEqual(await f.run(),{claimed:1,recorded:0,uncertain:1});
});
test('duplicate or malformed claims cannot trigger multiple sends',async()=>{
  const f=fixture({jobs:[send,send,{...send,id:'not-a-uuid'}]});
  assert.deepEqual(await f.run(),{claimed:3,recorded:1,uncertain:2}); assert.equal(f.outbound.length,1);
});
test('oversized claim fails before sending',async()=>{
  const f=fixture({jobs:Array(11).fill(send)}); await assert.rejects(f.run()); assert.equal(f.outbound.length,0);
});
test('RPC client uses fixed server RPCs and rejects malformed responses',async()=>{
  const calls=[];
  const db=createRpcClient({url:'https://example.supabase.co',serviceKey:'test-server-key',fetcher:async(url,opts)=>{
    calls.push({url,opts}); return new Response('malformed',{status:200});
  }});
  await assert.rejects(db.rpc('arbitrary_rpc',{})); assert.equal(calls.length,0);
  await assert.rejects(db.rpc('dsafar_admin_message_push_authorize',{p_id:id,p_lease:lease}));
  assert.equal(calls[0].opts.headers.Authorization,'Bearer test-server-key');
  assert.equal(calls[0].opts.redirect,'error');
});
