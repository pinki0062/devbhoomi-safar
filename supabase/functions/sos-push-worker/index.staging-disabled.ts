// Staging-only deployment entrypoint: hard-disabled independently of server secrets.
// The regular index.ts stays source-only until explicit activation approval.
import { createSosPushHandler } from './worker.mjs';

Deno.serve(createSosPushHandler({
  enabled: false,
  workerSecret: undefined,
  accessToken: undefined,
  db: null,
  fetcher: async () => { throw new Error('Staging push transport disabled'); }
}));
