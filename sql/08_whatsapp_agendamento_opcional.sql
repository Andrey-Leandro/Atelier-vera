-- OPCIONAL: executar somente após Edge Function, Vault, pg_cron, pg_net e Meta configurados.
-- Não contém segredos. Não habilita a automação por si só.
SELECT cron.schedule('vera-whatsapp-worker','* * * * *',$job$
  SELECT net.http_post(
    url := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name='vera_project_url') || '/functions/v1/vera-whatsapp',
    headers := jsonb_build_object('Content-Type','application/json','x-vera-worker',(SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name='vera_worker_secret')),
    body := '{}'::jsonb,
    timeout_milliseconds := 110000
  ) WHERE EXISTS (SELECT 1 FROM public.vera_messaging_config WHERE id AND enabled)
    AND EXISTS (SELECT 1 FROM public.vera_message_queue WHERE status='pending' OR (status='processing' AND processed_at<now()-interval '10 minutes'));
$job$);
-- Ative somente quando estiver preparado (remova os dois traços da próxima linha):
-- UPDATE public.vera_messaging_config SET enabled=true WHERE id;
