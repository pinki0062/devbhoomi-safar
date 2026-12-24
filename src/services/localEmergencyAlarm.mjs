// A local siren is never an SOS acknowledgement or a server cancellation.
// Synchronous state prevents a rapid second tap from sending another incident.
export function createLocalEmergencyAlarm({ createSound, onChange = () => {}, onError = () => {} }) {
  let active = null, sound = null, epoch = 0;
  function release() {
    const old = sound; sound = null;
    if (!old) return;
    try { old.stop(); } catch (_) {}
    try { old.release(); } catch (_) {}
  }
  function stop() {
    if (active === null) return false;
    epoch++; active = null; release(); onChange(null); return true;
  }
  function press(key, onActivate) {
    if (!key) throw Error('Emergency key is required');
    if (active === key) { stop(); return 'stopped'; }
    if (active !== null) return 'other-active';
    const gen = ++epoch;
    active = key; onChange(key);
    const fail = error => { if (epoch === gen && active === key) { release(); onError(error); } };
    try {
      sound = createSound(fail);
      sound.play();
    } catch (error) { fail(error); }
    // Even an unavailable siren must never block independent emergency help.
    onActivate();
    return 'started';
  }
  return { press, stop, active: () => active };
}
