// Normal messages only. No SOS alarm or emergency delivery.
// Enable only after staging credential configuration and real device tests.
import { createRpcClient, createAdminMessagePushHandler } from './worker.mjs';
const url = Deno.env.get('SUPABASE_URL');
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
const db = url && serviceKey ? createRpcClient({url,serviceKey}) : null;
Deno.serve(createAdminMessagePushHandler({
  enabled:Deno.env.get('DSAFAR_ADMIN_MESSAGE_PUSH_ENABLED') === 'true',
  workerSecret:Deno.env.get('DSAFAR_ADMIN_MESSAGE_PUSH_WORKER_SECRET'),
  accessToken:Deno.env.get('EXPO_ACCESS_TOKEN'),
  db
}));
