import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const source = fs.readFileSync(new URL('../App.js', import.meta.url), 'utf8');
const begin = source.indexOf('  const confirmSharingSearchService =');
const end = source.indexOf('  const renderForm =', begin);
assert(begin >= 0 && end > begin);
const handlers = source.slice(begin,end);
// Execute the actual App handlers with local mocks. No live or staging network calls.
function scenario(options = {}) {
  const state={calls:[],form:{pickup:'Dehradun',drop:'Uttarkashi',date:'2099-01-01',...options.form},remote:null,page:null};
  const args={
    lang:'en',role:options.role || 'customer',form:state.form,
    getPlatformServiceSettings:async()=>{state.calls.push('service');return [{service_key:'sharing_taxi',enabled:options.enabled!==false}];},
    setPlatformServices:()=>{},
    Alert:{alert:()=>state.calls.push('coming-soon')},
    runBusy:work=>work(),
    friendlyError:code=>Object.assign(new Error(code),{publicCode:code}),
    supabase:{auth:{getSession:async()=>{state.calls.push('auth');return {data:{session:options.user?{user:{id:'mock-customer'}}:null},error:options.authError||null};}}},
    getAvailableSharedTrips:async()=>{state.calls.push('authenticated-trip-read');return [{id:'mock-trip'}];},
    getAvailableSharingRoundTrips:async()=>{state.calls.push('authenticated-round-read');return [{outbound:{id:'mock-out'},return:{id:'mock-return'}}];},
    setRemoteItems:rows=>{state.remote=rows;},
    setSharingSeatTrip:()=>{},setSharingSeatMap:()=>{},setSharingReturnSeatMap:()=>{},setSharingReturnSeatCodes:()=>{},setSharingSelectedSeatCodes:()=>{},setSharingPassengerDetails:()=>{},
    go:next=>{state.page=next;},
    setForm:update=>{state.form=update(state.form);}
  };
  const execute=new Function(...Object.keys(args),handlers+'\nreturn {openSharingSearch,searchSharingRoute};');
  return {...execute(...Object.values(args)),state};
}
test('unauthenticated customer opens only the blank search form; no private trip read',async()=>{
  const a=scenario();await a.openSharingSearch();
  assert.equal(a.state.page,'sharingSearch');assert.deepEqual(a.state.remote,[]);assert.deepEqual(a.state.calls,['service']);
});
test('service OFF prevents opening form',async()=>{
  const a=scenario({enabled:false});await a.openSharingSearch();
  assert.equal(a.state.page,null);assert.deepEqual(a.state.calls,['service','coming-soon']);
});
test('empty pickup, destination or date is rejected before auth or data fetch',async()=>{
  for(const form of [{pickup:''},{drop:'  '},{date:''}]){
    const a=scenario({form});await assert.rejects(a.searchSharingRoute,{publicCode:'sharing_search_required'});
    assert.deepEqual(a.state.calls,[]);
  }
});
test('valid route still requires login before any trip read',async()=>{
  const a=scenario();await assert.rejects(a.searchSharingRoute,{publicCode:'login'});assert.deepEqual(a.state.calls,['service','auth']);
});
test('service OFF still blocks authenticated searches',async()=>{
  const a=scenario({enabled:false,user:true});await a.searchSharingRoute();assert.deepEqual(a.state.calls,['service','coming-soon']);assert.equal(a.state.remote,null);
});
test('authenticated customer may search; backend read precedes display',async()=>{
  const a=scenario({user:true});await a.searchSharingRoute();assert.deepEqual(a.state.calls,['service','auth','authenticated-trip-read']);assert.deepEqual(a.state.remote,[{id:'mock-trip'}]);assert.equal(a.state.form.sharing_searched,true);
});
test('noncustomer cannot open or read Sharing search',async()=>{
  const a=scenario({role:'driver',user:true});await assert.rejects(a.openSharingSearch,{publicCode:'denied'});await assert.rejects(a.searchSharingRoute,{publicCode:'denied'});assert.deepEqual(a.state.calls,[]);
});

test('round trip requires a valid return date then reads paired trips only after login',async()=>{const a=scenario({user:true,form:{trip_type:'round',return_date:'2098-12-31'}});await assert.rejects(a.searchSharingRoute,/return date/);assert.deepEqual(a.state.calls,[]);const b=scenario({user:true,form:{trip_type:'round',return_date:'2099-01-02'}});await b.searchSharingRoute();assert.deepEqual(b.state.calls,['service','auth','authenticated-round-read']);assert.equal(b.state.remote[0].return.id,'mock-return');});
