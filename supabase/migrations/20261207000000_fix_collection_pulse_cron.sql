-- Fix the collection-pulse-daily cron job (security sweep, round 4).
--
-- 049 scheduled it with the placeholders YOUR_PROJECT_REF and
-- YOUR_SERVICE_ROLE_KEY, so every run failed with "Couldn't resolve host
-- name" and the function never ran from cron.
--
-- This uses the real project URL and reads the key from Vault, like every
-- other cron job (see supabase/README-cron-auth.md on the
-- security/remove-service-key-from-repo branch). The key is sent as both
-- Authorization and apikey, which the shared cron-auth check accepts.
--
-- Note: once applied, the job runs nightly at 19:30 UTC for the first time.
-- It calls Claude (capped by the function's own cost limit) and upserts
-- collection_insights for users with more than 10 tracked SKUs.
--
-- cron.schedule with an existing job name updates that job in place.
-- Rollback: supabase/rollbacks/20261207000000_fix_collection_pulse_cron.rollback.sql

select cron.schedule(
  'collection-pulse-daily',
  '30 19 * * *',
  $$select net.http_post(url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/collection-pulse', headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key'), 'apikey', (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')), body := '{}'::jsonb);$$
);
