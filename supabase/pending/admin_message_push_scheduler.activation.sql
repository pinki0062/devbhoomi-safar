-- MANUAL STAGING ACTIVATION ONLY, NOT A MIGRATION.
-- Do not execute until correct FCM/Expo credentials, Edge env gates and a real
-- registered test device are verified. Never put secret values in source.
-- Prerequisites: pg_cron, pg_net and Vault enabled in staging; Vault names below
-- created via secure UI; JWT is a stage-only gateway JWT, separate worker secret.
BEGIN;
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname='pg_cron')
     OR NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname='pg_net')
     OR to_regclass('vault.decrypted_secrets') IS NULL THEN
    RAISE EXCEPTION 'Required staging scheduling extensions are unavailable';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name='dsafar_admin_message_push_url' AND decrypted_secret='https://skjrjqavyarvvqbuveyn.supabase.co/functions/v1/admin-message-push-worker')
     OR NOT EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name='dsafar_admin_message_push_gateway_jwt' AND length(decrypted_secret)>30)
     OR NOT EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name='dsafar_admin_message_push_worker_secret' AND length(decrypted_secret)>=32) THEN
    RAISE EXCEPTION 'Staging worker URL or secure credentials missing';
  END IF;
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname='dsafar-admin-message-push') THEN
    RAISE EXCEPTION 'Worker schedule already exists; inspect before changing it';
  END IF;
END $$;
-- Only invoke when jobs require processing; no paid upgrade or constant idle
-- requests. Secrets remain in Vault; never select/log them. Worker validates
-- JWT and independent secret and only accepts server-derived recipients.
SELECT cron.schedule('dsafar-admin-message-push','* * * * *', $job$
  SELECT net.http_post(
    url:=(SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name='dsafar_admin_message_push_url' AND decrypted_secret='https://skjrjqavyarvvqbuveyn.supabase.co/functions/v1/admin-message-push-worker'),
    headers:=jsonb_build_object(
      'Authorization','Bearer '||(SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name='dsafar_admin_message_push_gateway_jwt'),
      'x-dsafar-worker-secret',(SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name='dsafar_admin_message_push_worker_secret'),
      'Content-Type','application/json'),
    body:='{}'::jsonb, timeout_milliseconds:=30000
  )
  WHERE EXISTS (
    SELECT 1 FROM private.admin_message_push_queue
    WHERE (status IN ('queued','retry','ticketed') AND next_attempt_at<=now())
       OR (status IN ('sending','checking') AND lease_until<=now())
       OR (status IN ('provider_accepted','failed','skipped','unknown') AND updated_at<now()-interval '30 days')
  );
$job$);
COMMIT;
-- Rollback activation if necessary: disable Edge env gate first, then use
-- cron.unschedule('dsafar-admin-message-push') as privileged operator.
