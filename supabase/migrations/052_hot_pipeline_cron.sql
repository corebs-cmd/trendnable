-- 2026-12-06: the service key literal was removed from this file. pg_cron reads it
-- from Vault ('cron_service_key'); see supabase/README-cron-auth.md.
-- Enable pg_cron extension if not already enabled
create extension if not exists pg_cron with schema extensions;

-- Schedule hot-pipeline to run daily at 07:00 UTC
select cron.schedule(
  'hot-pipeline-daily',
  '0 7 * * *',
  $$
    select net.http_post(
      url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/hot-pipeline',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
      ),
      body := '{}'::jsonb
    ) as request_id;
  $$
);

-- Verify the cron job was created
select jobid, jobname, schedule, command from cron.job where jobname = 'hot-pipeline-daily';
