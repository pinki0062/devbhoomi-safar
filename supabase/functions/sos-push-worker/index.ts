// Source only. Do not deploy or schedule until the staged database/FCM tests pass.
import { createRpcClient, createSosPushHandler } from './worker.mjs';

const url = Deno.env.get('SUPABASE_URL');
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
const db = url && serviceKey ? createRpcClient({ url, serviceKey }) : null;

Deno.serve(createSosPushHandler({
  enabled: Deno.env.get('DSAFAR_SOS_PUSH_ENABLED') === 'true',
  workerSecret: Deno.env.get('DSAFAR_SOS_PUSH_WORKER_SECRET'),
  accessToken: Deno.env.get('EXPO_ACCESS_TOKEN'),
  db
}));
