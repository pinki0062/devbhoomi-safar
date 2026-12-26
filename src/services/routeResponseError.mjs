import {friendlyError,userErrorMessage} from './userFacingErrors.mjs';
// Never display arbitrary Edge/RPC/provider response text. Map explicit safe
// codes and HTTP statuses, including Supabase FunctionsHttpError.context.
const safeCodes={
 PICKUP_AREA_VERIFICATION_UNAVAILABLE:'route_area_unverified',
 ROUTE_AREA_READINESS_UNAVAILABLE:'route_area_unverified',
 ROUTE_PROVIDER_NOT_CONFIGURED:'route_provider_unavailable',
 ROUTE_RETURN_TIME_INVALID:'route_return_time',
 ROUTE_STOP_UNVERIFIED:'route_stop_unverified',
};
export async function routeResponseError(error,data,lang='hi'){
 let payload=data,status=Number(error?.context?.status||error?.status||0);
 if(error?.context&&typeof error.context.json==='function'){
  try{payload=await error.context.json();}catch{}
 }
 const code=(Object.hasOwn(safeCodes,payload?.code)?safeCodes[payload.code]:null)||(status===401?'login':status===403?'denied':status===429?'route_quota':status===400?'route_invalid':status===422?'route_invalid':/fetch|network|timeout/i.test(String(error?.message||''))?'network':'route_unavailable');
 const safe=friendlyError(code);safe.message=userErrorMessage(safe,lang);return safe;
}
