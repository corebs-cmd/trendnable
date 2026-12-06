-- Rollback for 20261207000000_fix_collection_pulse_cron.sql.
-- Restores the job exactly as it was before (placeholders, never succeeds).
-- Run by hand if needed; this folder is not applied by `supabase db push`.

select cron.schedule(
  'collection-pulse-daily',
  '30 19 * * *',
  $$
    select net.http_post(
      url     := 'https://YOUR_PROJECT_REF.supabase.co/functions/v1/collection-pulse',
      headers := '{"Content-Type":"application/json","Authorization":"Bearer YOUR_SERVICE_ROLE_KEY"}'::jsonb,
      body    := '{}'::jsonb
    );
  $$
);
