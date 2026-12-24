// Push-token lifecycle, independent of the native SDK for deterministic tests.
// Delivery is intentionally separate. No messages or recipient IDs are accepted here.
const TOKEN_PATTERN = /^(?:ExpoPushToken|ExponentPushToken)\[[A-Za-z0-9_-]+\]$/;
const isToken = value => typeof value === 'string' && value.length <= 512 && TOKEN_PATTERN.test(value);
const emptyState = () => ({ enabled: false, offered: false, tokens: [] });

export function createPushRegistration({ storage, native, registry, getUserId, platform, projectId, now = Date.now }) {
  const supported = ['android', 'ios'].includes(platform) && !!projectId;
  let activeUser = null;
  let generation = 0;
  let queue = Promise.resolve();
  let lastAttempt = 0;
  let lastResult = 'disabled';

  const key = id => 'dsafar.push.v1.' + id;
  const enqueue = work => {
    const result = queue.then(work, work);
    queue = result.catch(() => {});
    return result;
  };

  async function read(id) {
    const raw = await storage.getItem(key(id));
    if (!raw) return emptyState();
    const state = JSON.parse(raw);
    return { enabled: state.enabled === true, offered: state.offered !== false, tokens: Array.isArray(state.tokens) ? [...new Set(state.tokens.filter(isToken))] : [] };
  }
  const save = (id, state) => storage.setItem(key(id), JSON.stringify(state));
  const isCurrent = (id, epoch) => activeUser === id && generation === epoch;
  const hasSession = async (id, epoch) => isCurrent(id, epoch) && await getUserId() === id && isCurrent(id, epoch);

  function setActiveUser(id) {
    const next = id || null;
    if (activeUser === next) return;
    activeUser = next;
    generation++;
    lastAttempt = 0;
    lastResult = 'disabled';
  }

  // Never delete any other device's token, and never transfer another account's row.
  async function removeKnown(id, state) {
    if (!state.tokens.length) return;
    if (await getUserId() !== id) throw new Error('session changed');
    await registry.remove(id, state.tokens);
    state.tokens = [];
    await save(id, state);
  }

  function refresh(id, { requestPermission = false, force = false, offerOnce = false } = {}) {
    const epoch = generation;
    return enqueue(async () => {
      if (!supported) return 'unavailable';
      if (!id || !isCurrent(id, epoch)) return 'inactive';
      if (!force && !requestPermission && lastAttempt && now() - lastAttempt < (lastResult === "registered" ? 300000 : 60000)) return lastResult;
      lastAttempt = now();
      let status = 'retry';
      try {
        if (!await hasSession(id, epoch)) return 'inactive';
        const state = await read(id);
        const canPrompt = requestPermission || (offerOnce && !state.offered);
        if (canPrompt) { state.offered = true; await save(id,state); }
        if (!state.enabled && !canPrompt) {
          // Retry previously failed cleanup without re-enabling notifications.
          await removeKnown(id, state);
          status = 'disabled';
        } else {
          await native.prepare();
          if (!await hasSession(id, epoch)) return 'inactive';
          let granted = await native.isGranted();
          if (!granted && canPrompt && await hasSession(id, epoch)) {
            granted = await native.requestPermission();
          }
          if (!await hasSession(id, epoch)) return 'inactive';
          if (!granted) {
            state.enabled = false;
            await save(id, state);
            await removeKnown(id, state);
            status = 'denied';
          } else {
            state.enabled = true;
            await save(id, state);
            const token = await native.getToken(projectId);
            if (!isToken(token)) throw new Error('invalid push token');
            if (!await hasSession(id, epoch)) return 'inactive';
            // Persist before the write: a network timeout may still commit server-side.
            if (!state.tokens.includes(token)) {
              state.tokens.push(token);
              await save(id, state);
            }
            if (!await hasSession(id, epoch)) return 'inactive';
            await registry.upsert(id, token, platform);
            if (!await hasSession(id, epoch)) return 'inactive';
            const obsolete = state.tokens.filter(t => t !== token);
            if (obsolete.length) await registry.remove(id, obsolete);
            state.tokens = [token];
            await save(id, state);
            status = 'registered';
          }
        }
      } catch (_) {
        // SDK/DB errors may include tokens; never log or display the raw error.
        status = 'retry';
      }
      if (isCurrent(id, epoch)) lastResult = status;
      return isCurrent(id, epoch) ? status : 'inactive';
    });
  }

  function revoke(id, { suspend = false, preservePreference = false } = {}) {
    // Invalidate in-flight work synchronously before queueing cleanup.
    if (activeUser === id && id) {
      if (suspend) setActiveUser(null);
      else { generation++; lastAttempt = 0; lastResult = 'disabled'; }
    }
    return enqueue(async () => {
      if (!id || !supported) return 'disabled';
      try {
        const state = await read(id);
        if (!preservePreference) { state.enabled = false; state.offered = true; }
        await save(id, state);
        await removeKnown(id, state);
        return 'disabled';
      } catch (_) {
        // Keep known tokens for a later retry. Logout must never depend on push.
        return 'retry';
      }
    });
  }
  return { setActiveUser, refresh, revoke };
}
