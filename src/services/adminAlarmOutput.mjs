// Play a single local foreground pulse and release it on completion, failure,
// acknowledgement, logout, or foreground loss. No notification, RPC or push.
export function createAdminAlarmOutput({createPlayer, setTimer=setTimeout, clearTimer=clearTimeout, maxMs=7000}) {
  let active=null;
  function settle(job,error) {
    if(active!==job)return;
    active=null;
    if(job.timer!==null)clearTimer(job.timer);
    for(const listener of job.listeners)try{listener.remove();}catch(_){}
    try{job.player?.pause();}catch(_){}
    try{job.player?.release();}catch(_){}
    if(error)job.reject(error);else job.resolve();
  }
  function clear() {
    if(active)settle(active,new Error('Emergency sound cancelled'));
  }
  function ring() {
    if(active)return active.promise;
    const job={player:null,listeners:[],timer:null,resolve:null,reject:null,promise:null};
    job.promise=new Promise((resolve,reject)=>{job.resolve=resolve;job.reject=reject;});
    active=job;
    try {
      const player=job.player=createPlayer();
      job.listeners.push(player.addListener('statusChange',event=>{
        if(event.status==='error')settle(job,new Error('Emergency sound playback error'));
      }));
      job.listeners.push(player.addListener('playToEnd',()=>settle(job)));
      job.timer=setTimer(()=>settle(job,new Error('Emergency sound playback not confirmed')),maxMs);
      player.play();
    }catch(error){settle(job,error);}
    return job.promise;
  }
  return {ring,clear};
}
