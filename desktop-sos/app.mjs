import {createSosAlarmMonitor} from './sosAlarmCore.mjs';
import {createSirenRamp} from './sirenRamp.mjs';
const $=id=>document.getElementById(id);
const demo=new URL(location.href).searchParams.get('demo')==='1';
const config=globalThis.DSAFAR_SOS_CONFIG;
const stageURL='https://skjrjqavyarvvqbuveyn.supabase.co';
const key=config?.publishableKey;
const validConfig=config?.url===stageURL&&typeof key==='string'&&/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)&&globalThis.supabase?.createClient;
const client=!demo&&validConfig?globalThis.supabase.createClient(stageURL,key,{auth:{persistSession:false,autoRefreshToken:true,detectSessionInUrl:false}}):null;
const audio=new Audio('./dsafar_siren_steady.wav');audio.preload='auto';
const ramp=createSirenRamp({setGain:gain=>{audio.volume=gain;}});
let continuous=false;
let confirmedUser=null,monitor=null,channel=null,failed=false,demoOpen=0,loginEpoch=0,incidentsEpoch=0;
function clearSound(){continuous=false;ramp.stop();audio.pause();audio.currentTime=0;}
async function ring(){if(continuous&&!audio.paused)return;clearSound();continuous=true;audio.loop=true;ramp.begin();try{await audio.play();}catch(error){clearSound();throw error;}}
async function soundTest(){clearSound();audio.loop=false;audio.volume=.38;await audio.play();}
function display(s){
  $('alarmPanel').classList.toggle('urgent',s.open>0);
  $('alarmPanel').classList.toggle('stale',s.status==='stale'||s.status==='denied');
  $('openCount').textContent=s.open===null?'—':String(s.open);
  $('alarmTitle').textContent=s.open>0?'🚨 SOS — स्वीकार करना बाकी':s.status==='ready'?'कोई Pending SOS नहीं':s.status==='off'?'Duty शुरू नहीं हुई':'SOS स्थिति अज्ञात';
  $('connection').textContent={ready:'SERVER VERIFIED',checking:'CHECKING',stale:'CONNECTION STALE',denied:'ACCESS DENIED',off:'NOT READY'}[s.status]||'NOT READY';
  $('lastSync').textContent=s.lastSuccess?'Last verified: '+new Date(s.lastSuccess).toLocaleTimeString():'Server से जाँच बाकी है।';
  $('warning').textContent=s.soundError?'Emergency audio नहीं चला। Sound Test और Backup Monitor जाँचें।':s.status==='stale'?'Server स्थिति पुरानी है। इस स्क्रीन को all clear न मानें।':s.status==='denied'?'Safety permission उपलब्ध नहीं है। दोबारा लॉगिन करें।':'';
  $('stopDuty').hidden=!s.running;
  $('silenceLocal').hidden=!(s.open>0);$('silenceLocal').disabled=Boolean(s.silenced);
  if(s.silenced)$('soundMessage').textContent='इस console की आवाज बंद है; SOS incident खुला है।';
  if(s.status==='denied'){failed=true;$('heard').hidden=true;void logout(true);}
}
async function rpc(name,args={},signal){
  if(demo){if(name==='admin_get_sos_incident_summary')return {open:demoOpen};throw Error('Demo does not access server');}
  if(!confirmedUser||!client)throw Object.assign(Error('Not authorized'),{code:'42501'});
  let req=client.rpc(name,args);if(signal)req=req.abortSignal(signal);
  const {data,error}=await req;if(error)throw error;return data;
}
function startDuty(){
  if(!confirmedUser&&!demo||failed)return;
  if(monitor)return;
  clearSound();
  monitor=createSosAlarmMonitor({fetchSummary:({signal})=>rpc('admin_get_sos_incident_summary',{},signal),ring,clearAlarm:clearSound,report:display});
  monitor.start();$('heard').hidden=true;$('soundMessage').textContent='Duty शुरू। Server की पुष्टि होने तक SOS Pending रहेगा।';
  if(client&&confirmedUser){channel=client.channel('desktop-sos-'+confirmedUser).on('postgres_changes',{event:'INSERT',schema:'public',table:'notifications',filter:'user_id=eq.'+confirmedUser},p=>{if(p?.new?.entity_type==='sos_incident'){void monitor?.refresh({hint:true});void loadIncidents();}}).subscribe();}
}
function stopDuty(){monitor?.stop();monitor=null;clearSound();if(channel&&client){void client.removeChannel(channel);channel=null;} }
async function logout(denied=false){
  ++loginEpoch;++incidentsEpoch;stopDuty();confirmedUser=null;$('incidents').replaceChildren();$('monitor').hidden=true;$('heard').hidden=true;$('loginCard').hidden=false;$('password').value='';$('code').value='';
  if(client){try{await client.auth.signOut({scope:'local'});}catch{}}
  if(denied)$('loginMessage').textContent='Safety permission या session समाप्त। दोबारा लॉगिन करें।';
}
async function login(event){
  event.preventDefault();if(!client||demo)return;
  const epoch=++loginEpoch;failed=false;$('loginBtn').disabled=true;$('loginMessage').textContent='Verifying…';
  const email=$('email').value.trim(),password=$('password').value,code=$('code').value.trim();$('password').value='';$('code').value='';
  try{
    const {data,error}=await client.auth.signInWithPassword({email,password});if(error||!data?.session?.user)throw Error('Authentication failed');
    const {data:verified,error:verifyError}=await client.functions.invoke('admin-secret-entry',{body:{code}});
    if(verifyError||verified?.authorized!==true)throw Error('Security code rejected');
    const {data:access,error:accessError}=await client.rpc('get_my_admin_access');
    const allowed=access?.active===true&&(access.admin_level==='owner'||(access.admin_level==='operator'&&Array.isArray(access.permissions)&&access.permissions.includes('complaints')));
    if(accessError||!allowed||epoch!==loginEpoch)throw Error('Safety permission required');
    confirmedUser=data.session.user.id;$('loginCard').hidden=true;$('monitor').hidden=false;$('loginMessage').textContent='';void loadIncidents();
  } catch {if(epoch===loginEpoch){await logout();$('loginMessage').textContent='Login या Safety verification असफल। Email, password, security code और अनुमति जाँचें।';}}
  finally{$('loginBtn').disabled=false;}
}
function textEl(tag,value){const e=document.createElement(tag);e.textContent=String(value??'—');return e;}
function action(label,fn,kind='secondary'){const b=textEl('button',label);b.className=kind;b.addEventListener('click',fn);return b;}
async function loadIncidents(){
  if(demo){$('incidentMessage').textContent='Demo में कोई वास्तविक incident या संपर्क जानकारी नहीं है।';return;}
  const epoch=++incidentsEpoch;if(!confirmedUser)return;
  try{
    const rows=await rpc('admin_list_sos_incidents',{p_limit:100});
    if(epoch!==incidentsEpoch||!confirmedUser)return;
    $('incidents').replaceChildren();$('incidentMessage').textContent=rows?.length?'Server record · नवीनतम 100':'कोई SOS record नहीं।';
    for(const item of Array.isArray(rows)?rows:[]){
      if(!item?.incident_id)continue;
      const card=document.createElement('article');card.className='incident';
      card.append(textEl('strong',String(item.status||'').toUpperCase()+' · '+(item.actor_role==='driver'?'Driver':'Customer')),textEl('p',(item.driver_name||item.customer_name||'—')+' · '+(item.vehicle_registration||'—')),textEl('p',(item.trip_pickup||'—')+' → '+(item.trip_drop_location||'—')));
      const phone=String(item.driver_phone||item.customer_phone||'');
      if(/^\+?[0-9]{10,15}$/.test(phone))card.append(action('संवाद करें',()=>{if(confirm('इस व्यक्ति से संपर्क करने के लिए फोन डायलर खोलें?'))location.href='tel:'+phone;}));
      if(Number.isFinite(item.location_latitude)&&Number.isFinite(item.location_longitude))card.append(textEl('p','GPS: '+item.location_latitude+', '+item.location_longitude));
      if(item.status==='open')card.append(action('SOS स्वीकार करें',async()=>{
        if(!confirm('क्या आप इस SOS की जिम्मेदारी स्वीकार करते हैं?'))return;
        try{await rpc('admin_update_sos_incident',{p_incident_id:item.incident_id,p_status:'acknowledged',p_admin_note:null});await monitor?.refresh();await loadIncidents();}
        catch{ $('incidentMessage').textContent='स्थिति बदल नहीं सकी; संभव है किसी अन्य Admin ने स्वीकार किया हो। Refresh करें।';void monitor?.refresh(); }
      },'danger'));
      if(item.status==='acknowledged')card.append(action('112 पर संपर्क',()=>{
        if(confirm('Emergency की पुष्टि पर 112 का डायलर खोलें। Desktop में फोन सेवा न हो तो सीधे फोन से 112 डायल करें।'))location.href='tel:112';
      },'danger'));
      $('incidents').append(card);
    }
  }catch(err){if(epoch===incidentsEpoch){$('incidents').replaceChildren();$('incidentMessage').textContent='Safety record load नहीं हुआ।';if(['42501','PGRST301','PGRST302','PGRST303'].includes(String(err?.code)))void logout(true);}}
}
$('loginForm').addEventListener('submit',login);
$('soundTest').addEventListener('click',async()=>{
  $('heard').hidden=true;
  try{await soundTest();$('soundMessage').textContent='क्या Emergency बीप सुनाई दी? सुनने पर ही Duty शुरू करें।';$('heard').hidden=false;}
  catch{$('soundMessage').textContent='आवाज नहीं चली। Browser और speaker permission जाँचें।';}
});
$('heard').addEventListener('click',startDuty);
$('silenceLocal').addEventListener('click',()=>monitor?.silenceLocal());
$('stopDuty').addEventListener('click',()=>{if(confirm('क्या दूसरा अधिकृत monitoring device तैयार है?')){stopDuty();$('soundMessage').textContent='Duty बंद है।';}});
$('logout').addEventListener('click',()=>void logout());
$('refresh').addEventListener('click',()=>{void monitor?.refresh({hint:true});void loadIncidents();});
$('simulate').addEventListener('click',()=>{if(demo){demoOpen++;void monitor?.refresh();}});
$('demoAck').addEventListener('click',()=>{if(demo){demoOpen=Math.max(0,demoOpen-1);void monitor?.refresh();}});
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible'&&monitor){ramp.refresh();void monitor.refresh({hint:true});}});
if(demo){$('mode').textContent='DEMO · NO LIVE DATA';$('loginCard').hidden=true;$('monitor').hidden=false;$('demoControls').hidden=false;$('logout').hidden=true;void loadIncidents();}
else if(!client){$('loginBtn').disabled=true;$('loginMessage').textContent='Staging build configuration उपलब्ध नहीं है।';}
else client.auth.onAuthStateChange((event,session)=>{if(confirmedUser&&(!session?.user||session.user.id!==confirmedUser||event==='SIGNED_OUT')){setTimeout(()=>void logout(true),0);}});
