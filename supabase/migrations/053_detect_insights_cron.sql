-- 2026-12-06: the service key literal was removed from this file. pg_cron reads it
-- from Vault ('cron_service_key'); see supabase/README-cron-auth.md.
-- Schedule detect-insights to run daily at 08:00 UTC
-- Runs 1 hour after hot-pipeline so fresh snapshots are available

select cron.schedule(
  'detect-insights-daily',
  '0 8 * * *',
  $$
    select net.http_post(
      url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/detect-insights',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
      ),
      body := '{}'::jsonb
    ) as request_id;
  $$
);

-- Verify the cron job was created
select jobid, jobname, schedule, command from cron.job where jobname = 'detect-insights-daily';
