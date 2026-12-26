// Device volume and DND are never overridden. The app gain ramps to 1 on a
// peak-limited original non-official siren clip; hardware/OS limits still apply.
export const SIREN_RAMP_MS=15000;
export function sirenGain(elapsedMs){return .22+.78*Math.max(0,Math.min(1,(Number.isFinite(elapsedMs)?elapsedMs:0)/SIREN_RAMP_MS));}
export function createSirenRamp({setGain,now=Date.now,setTimer=setInterval,clearTimer=clearInterval}){
 let start=null,timer=null;
 const clear=()=>{if(timer!==null){clearTimer(timer);timer=null;}};
 const refresh=()=>{if(start===null)return;const gain=sirenGain(now()-start);setGain(gain);if(gain>=1)clear();};
 function begin(){if(start!==null)return;start=now();refresh();timer=setTimer(refresh,250);}
 function stop(){clear();start=null;}
 return {begin,stop,refresh,active:()=>start!==null};
}
