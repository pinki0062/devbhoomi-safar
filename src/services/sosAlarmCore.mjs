// Shared foreground SOS monitor. Only authoritative admin summary may trigger
// or clear an alarm; realtime messages are refresh hints, never evidence.
export const SOS_ALARM_CHANNEL = 'dsafar-sos-emergency-v1';
export const SOS_ALARM_SOUND = 'dsafar_emergency.wav';
// New local test channel; existing real push channel stays compatible until
// actual device readiness is verified and delivery explicitly enabled.
export const ESCALATING_TEST_CHANNEL='dsafar-sos-escalating-v2';
export const ESCALATING_TEST_SOUND='dsafar_siren_notification.wav';
export const SOS_POLL_MS = 30000;
export const SOS_REPEAT_MS = 15000;
const untrustedCount = summary => {
  const value = summary?.open;
  if (!Number.isSafeInteger(value) || value < 0) throw new Error('Invalid SOS summary');
  return value;
};
const denied = err => ['42501','PGRST301','PGRST302','PGRST303','401','403'].includes(String(err?.code ?? err?.status ?? ''));
export function createSosAlarmMonitor({
  fetchSummary, ring, clearAlarm = async () => {}, report = () => {},
  now = Date.now, pollMs = SOS_POLL_MS, repeatMs = SOS_REPEAT_MS,
  setTimer = setInterval, clearTimer = clearInterval
}) {
  if (typeof fetchSummary !== 'function' || typeof ring !== 'function' ||
      !Number.isFinite(pollMs) || pollMs < 5000 || !Number.isFinite(repeatMs) || repeatMs < 5000) {
    throw new Error('Invalid SOS monitor configuration');
  }
  let running=false, generation=0, timer=null, pending=null, soundPending=null, activeQuery=null;
  let lastQuery=-Infinity, lastRing=-Infinity, lastSuccess=null, open=null, total=null, silenced=null, status='off', soundError=false;
  const locallySilenced=()=>silenced!==null&&open>0&&open<=silenced.open&&(total===null||silenced.total===total);
  const publish = () => report({running,status,open,lastSuccess,soundError,silenced:locallySilenced()});
  const silence = () => { Promise.resolve().then(clearAlarm).catch(()=>{}); };
  function stop(next='off') {
    running=false; generation++; activeQuery?.abort();activeQuery=null;if(timer!==null) clearTimer(timer);timer=null;
    pending=null;soundPending=null;lastQuery=-Infinity;lastRing=-Infinity;lastSuccess=null;
    open=null;total=null;silenced=null;status=next;soundError=false;silence();publish();
  }
  async function pulse() {
    if (!running || !open || locallySilenced() || soundPending || now()-lastRing<repeatMs) return;
    // A previously confirmed open incident is not silently cleared on network
    // failure. Its state is explicitly stale until another server response.
    const gen=generation;lastRing=now();
    const task=Promise.resolve().then(()=>{if(running&&generation===gen)return ring();});
    soundPending=task;
    try {await task;if(running&&generation===gen){soundError=false;publish();}}
    catch {if(running&&generation===gen){soundError=true;publish();}}
    finally {if(soundPending===task)soundPending=null;}
  }
  async function refresh({hint=false}={}) {
    if(!running)return;
    if(pending)return pending;
    // Frequent or forged client notifications cannot flood the RPC.
    if(hint && now()-lastQuery<3000)return;
    const gen=generation;lastQuery=now();
    const controller=new AbortController();activeQuery=controller;
    let deadline;
    const task=(async()=>{
      try {
        const result=await Promise.race([Promise.resolve().then(()=>fetchSummary({signal:controller.signal})),new Promise((_,reject)=>{deadline=setTimeout(()=>{controller.abort();reject(new Error('SOS summary timeout'));},8000);})]);
        if(!running||generation!==gen)return;
        const count=untrustedCount(result);
        const previous=open;open=count;total=Number.isSafeInteger(result?.total)&&result.total>=count?result.total:null;lastSuccess=now();status='ready';
        if(silenced&&!locallySilenced()){silenced=null;lastRing=-Infinity;}
        if(count===0){lastRing=-Infinity;if(previous) silence();}
        publish();await pulse();
      } catch(err) {
        if(!running||generation!==gen)return;
        if(denied(err)){stop('denied');return;}
        status='stale';publish();await pulse();
      } finally {clearTimeout(deadline);if(activeQuery===controller)activeQuery=null;}
    })();
    pending=task;
    try{await task;}finally{if(pending===task)pending=null;}
  }
  function tick(){
    if(!running)return;
    if(now()-lastQuery>=pollMs)void refresh();
    // Wait for any pending authoritative acknowledgement check before another beep.
    if(!pending)void pulse();
  }
  function start(){
    if(running)return;
    running=true;generation++;status='checking';open=null;total=null;silenced=null;lastQuery=-Infinity;lastRing=-Infinity;lastSuccess=null;soundError=false;
    publish();timer=setTimer(tick,1000);void refresh();
  }
  function silenceLocal(){if(!running||!open)return false;silenced={open,total};silence();publish();return true;}
  return { start,stop,refresh,tick,silenceLocal,state:()=>({running,status,open,lastSuccess,soundError,silenced:locallySilenced()}) };
}
