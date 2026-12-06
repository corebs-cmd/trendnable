# pg_cron auth for Edge Functions

The cron jobs that call Edge Functions read the project's secret API key from Supabase Vault:

```sql
(select decrypted_secret from vault.decrypted_secrets where name = 'cron_service_key')
```

Never paste an API key into a migration. To set or change the key (run in the SQL editor, not in a migration):

```sql
select vault.update_secret((select id from vault.secrets where name = 'cron_service_key'), '<sb_secret_...>');
```

History: until 2026-12-06 the legacy service_role JWT was written inline in migrations 052, 053, 055, 057 and 062. It is still in git history and must be treated as leaked until the legacy keys are disabled.
