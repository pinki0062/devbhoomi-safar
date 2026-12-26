// One per-device preference, independent of authentication and emergency sound.
export const AD_AUDIO_PREF_KEY = 'dsafar_ad_audio_muted_v1';
export function createAdAudioPreference({storage,onChange,onError=()=>{}}) {
  let muted=true, touched=false, disposed=false, pending=Promise.resolve();
  function publish(value) { muted=value; if(!disposed) onChange(value); }
  return {
    async load() {
      try {
        const saved=await storage.getItem(AD_AUDIO_PREF_KEY);
        if(!touched&&!disposed) publish(saved===null?false:saved!=='0');
      } catch(error) { if(!disposed) onError(error); }
    },
    toggle() {
      if(disposed) return;
      touched=true; publish(!muted);
      const value=muted?'1':'0';
      pending=pending.then(()=>storage.setItem(AD_AUDIO_PREF_KEY,value)).catch(error=>{if(!disposed)onError(error);});
    },
    get muted(){return muted;},
    flush:()=>pending,
    dispose(){disposed=true;}
  };
}
