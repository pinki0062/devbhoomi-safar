import test from 'node:test';
import assert from 'node:assert/strict';
import {routeResponseError} from '../src/services/routeResponseError.mjs';
test('503 service-area guard is explained bilingually without exposing raw details',async()=>{
 for(const lang of ['hi','en']){
  const error=await routeResponseError({message:'Edge Function returned a non-2xx status code',context:new Response(JSON.stringify({code:'PICKUP_AREA_VERIFICATION_UNAVAILABLE',error:'private SQL internal ID'}),{status:503})},null,lang);
  assert.equal(error.publicCode,'route_area_unverified');
  assert.match(error.message,lang==='hi'?/सत्यापित नहीं/:/not yet verified/);
  assert.doesNotMatch(error.message,/SQL|non-2xx/);
 }
});
test('provider not configured, expired login, rate limit, invalid return and unknown raw errors map safely',async()=>{
 for(const [status,code,want] of [[503,'ROUTE_PROVIDER_NOT_CONFIGURED','route_provider_unavailable'],[401,'','login'],[429,'','route_quota'],[400,'ROUTE_RETURN_TIME_INVALID','route_return_time'],[500,'UNKNOWN','route_unavailable']]){
  const result=await routeResponseError({context:new Response(JSON.stringify({code,error:'secret token'}),{status})},null,'en');
  assert.equal(result.publicCode,want);assert.doesNotMatch(result.message,/secret|token/);
 }
});
