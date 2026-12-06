-- 2026-12-06: the service key literal was removed from this file. pg_cron reads it
-- from Vault ('cron_service_key'); see supabase/README-cron-auth.md.
-- Nightly cron to sweep deferred_consensus entries — runs at 02:00 UTC daily
SELECT cron.schedule(
  'resolve-consensus-nightly',
  '0 2 * * *',
  $$
    SELECT net.http_post(
      url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/resolve-consensus',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
      ),
      body := '{}'::jsonb
    ) as request_id;
  $$
);
