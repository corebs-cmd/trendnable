-- 2026-12-06: the service key literal was removed from this file. pg_cron reads it
-- from Vault ('cron_service_key'); see supabase/README-cron-auth.md.
-- Schedule Pipeline Health Check at 10:00 UTC (after all other pipelines)

select cron.schedule(
  'pipeline-health-check-daily',
  '0 10 * * *',
  $$
    select net.http_post(
      url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/pipeline-health-check',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
      ),
      body := '{}'::jsonb
    ) as request_id;
  $$
);

-- Verify the cron job was created
select jobid, jobname, schedule from cron.job where jobname = 'pipeline-health-check-daily';
