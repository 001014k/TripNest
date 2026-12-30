-- google-place-maintenance 함수를 배포한 뒤 실행합니다. 매일 새벽에 오래된 좌표를 새로 받습니다.
-- Store project_url and service_role_key in Supabase Vault beforehand.
-- Never put actual secret values into this file or the app.
create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;
do $$
begin
  if not exists(select 1 from vault.decrypted_secrets where name = 'project_url')
    or not exists(select 1 from vault.decrypted_secrets where name = 'service_role_key') then
    raise exception 'Configure project_url and service_role_key in Vault first';
  end if;
  if exists(select 1 from cron.job where jobname = 'tripnest-google-place-refresh') then
    perform cron.unschedule('tripnest-google-place-refresh');
  end if;
  perform cron.schedule('tripnest-google-place-refresh', '17 18 * * *', $job$
    select net.http_post(
      url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url')
        || '/functions/v1/google-place-maintenance',
      headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization',
        'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'service_role_key')),
      body := '{"mode":"refresh"}'::jsonb,
      timeout_milliseconds := 120000
    );
  $job$);
end $$;
