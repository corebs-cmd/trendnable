-- 2026-12-06: the service key literal was removed from this file. pg_cron reads it
-- from Vault ('cron_service_key'); see supabase/README-cron-auth.md.
-- Schedule discovery, autographed, sold, and detect-insights pipelines
-- These run sequentially after hot-pipeline to ensure fresh data at each stage

-- Discovery Pipeline at 05:00 UTC
-- Processes candidates from funko-pipeline, auto-promotes trackable SKUs
select cron.schedule(
  'discovery-pipeline-daily',
  '0 5 * * *',
  $$
    select net.http_post(
      url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/discovery-pipeline',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
      ),
      body := '{}'::jsonb
    ) as request_id;
  $$
);

-- Autographed Pipeline at 05:30 UTC
-- Discovers signed & autographed collectibles
select cron.schedule(
  'autographed-pipeline-daily',
  '30 5 * * *',
  $$
    select net.http_post(
      url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/autographed-pipeline',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
      ),
      body := '{}'::jsonb
    ) as request_id;
  $$
);

-- Sold Pipeline at 08:30 UTC
-- Enriches daily_snapshots with real sold price data
select cron.schedule(
  'sold-pipeline-daily',
  '30 8 * * *',
  $$
    select net.http_post(
      url := 'https://wmuvigcdazjitzstxqvk.supabase.co/functions/v1/sold-pipeline',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
      ),
      body := '{"new_only": true}'::jsonb
    ) as request_id;
  $$
);

-- Detect Insights at 09:00 UTC
-- Evaluates active SKUs against detection rules, generates insights
select cron.schedule(
  'detect-insights-daily',
  '0 9 * * *',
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

-- Verify all cron jobs
select jobid, jobname, schedule from cron.job
where jobname in ('discovery-pipeline-daily', 'autographed-pipeline-daily', 'sold-pipeline-daily', 'detect-insights-daily')
order by schedule;
