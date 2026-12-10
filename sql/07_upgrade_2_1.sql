-- Execute once after 06. Existing bookings/auth unchanged. WhatsApp automation OFF by default.
BEGIN;
ALTER TABLE public.solicitacoes ADD COLUMN IF NOT EXISTS whatsapp_opt_in_at timestamptz;
CREATE TABLE IF NOT EXISTS public.vera_messaging_config (
 id boolean PRIMARY KEY DEFAULT true CHECK(id), enabled boolean NOT NULL DEFAULT false);
INSERT INTO public.vera_messaging_config(id) VALUES(true) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS public.vera_message_queue (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 solicitacao_id uuid NOT NULL REFERENCES public.solicitacoes(id) ON DELETE CASCADE,
 event text NOT NULL CHECK(event IN ('new_request','confirmed')),
 recipient text, params jsonb NOT NULL,
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','processing','accepted','failed','uncertain','expired')),
 created_at timestamptz NOT NULL DEFAULT now(), processed_at timestamptz, provider_id text,
 UNIQUE(solicitacao_id,event));
ALTER TABLE public.vera_messaging_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vera_message_queue ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.vera_messaging_config,public.vera_message_queue FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.vera_message_queue TO authenticated;
GRANT SELECT,UPDATE ON public.vera_message_queue TO service_role;
DROP POLICY IF EXISTS admin_read ON public.vera_message_queue;
CREATE POLICY admin_read ON public.vera_message_queue FOR SELECT TO authenticated USING ((SELECT public.is_admin()));
-- Wrapper: original validation, limits, tracking and token handling remain authoritative.
CREATE OR REPLACE FUNCTION public.agendar_v21(p_token text,p_nome text,p_telefone text,p_servico uuid,p_data date,p_hora time,p_obs text,p_tracking text,p_whatsapp boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM public.agendar_v2(p_token,p_nome,p_telefone,p_servico,p_data,p_hora,p_obs,p_tracking);
 IF p_whatsapp IS TRUE THEN
   UPDATE public.solicitacoes SET whatsapp_opt_in_at=now() WHERE tracking_hash=encode(sha256(convert_to(p_tracking,'UTF8')),'hex');
 END IF;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.agendar_v21(text,text,text,uuid,date,time,text,text,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.agendar_v21(text,text,text,uuid,date,time,text,text,boolean) TO anon,authenticated;
-- Outbox writes happen in the booking transaction, not in the browser. No secrets here.
CREATE OR REPLACE FUNCTION public.vera_enqueue_message() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE prev text; service_name text; booked timestamptz; clean_phone text;
BEGIN
 IF NOT coalesce((SELECT enabled FROM public.vera_messaging_config WHERE id),false) THEN RETURN NEW; END IF;
 IF TG_OP='UPDATE' THEN prev:=OLD.status; END IF;
 IF NEW.status IS NOT DISTINCT FROM prev THEN RETURN NEW; END IF;
 SELECT nome INTO service_name FROM public.servicos WHERE id=NEW.servico_id;
 IF NEW.status='pendente' THEN
   INSERT INTO public.vera_message_queue(solicitacao_id,event,params)
   VALUES(NEW.id,'new_request',jsonb_build_array(coalesce(service_name,'Atendimento'),to_char(NEW.data_preferida,'DD/MM/YYYY'),to_char(NEW.hora_preferida,'HH24:MI'))) ON CONFLICT DO NOTHING;
 ELSIF NEW.status='aprovada' AND NEW.whatsapp_opt_in_at IS NOT NULL THEN
   SELECT inicio INTO booked FROM public.agendamentos WHERE solicitacao_id=NEW.id AND status='confirmado';
   clean_phone:=regexp_replace(coalesce(NEW.telefone,''),'[^0-9]','','g');
   IF char_length(clean_phone) IN (10,11) THEN clean_phone:='55'||clean_phone; END IF;
   IF booked IS NOT NULL AND clean_phone ~ '^55[0-9]{10,11}$' THEN
     INSERT INTO public.vera_message_queue(solicitacao_id,event,recipient,params)
     VALUES(NEW.id,'confirmed',clean_phone,jsonb_build_array(left(trim(NEW.nome),100),coalesce(service_name,'Atendimento'),to_char(booked AT TIME ZONE 'America/Sao_Paulo','DD/MM/YYYY'),to_char(booked AT TIME ZONE 'America/Sao_Paulo','HH24:MI'))) ON CONFLICT DO NOTHING;
   END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.vera_enqueue_message() FROM PUBLIC,anon,authenticated;
DROP TRIGGER IF EXISTS vera_messaging_outbox ON public.solicitacoes;
CREATE TRIGGER vera_messaging_outbox AFTER INSERT OR UPDATE OF status ON public.solicitacoes FOR EACH ROW EXECUTE FUNCTION public.vera_enqueue_message();
-- Worker claims only recent, still-valid events; no auto retry on ambiguous outcomes.
CREATE OR REPLACE FUNCTION public.vera_claim_messages() RETURNS SETOF public.vera_message_queue LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NOT coalesce((SELECT enabled FROM public.vera_messaging_config WHERE id),false) THEN RETURN; END IF;
 UPDATE public.vera_message_queue SET status='uncertain',processed_at=now() WHERE status='processing' AND processed_at<now()-interval '10 minutes';
 UPDATE public.vera_message_queue q SET status='expired',processed_at=now() WHERE q.status='pending' AND (q.created_at<now()-interval '24 hours' OR NOT EXISTS(SELECT 1 FROM public.solicitacoes r WHERE r.id=q.solicitacao_id AND ((q.event='new_request' AND r.status='pendente') OR (q.event='confirmed' AND r.status='aprovada' AND r.whatsapp_opt_in_at IS NOT NULL AND EXISTS(SELECT 1 FROM public.agendamentos a WHERE a.solicitacao_id=r.id AND a.status='confirmado' AND a.inicio>now() AND to_char(a.inicio AT TIME ZONE 'America/Sao_Paulo','DD/MM/YYYY')=q.params->>2 AND to_char(a.inicio AT TIME ZONE 'America/Sao_Paulo','HH24:MI')=q.params->>3)))));
 RETURN QUERY WITH picked AS (SELECT q.id FROM public.vera_message_queue q WHERE q.status='pending' ORDER BY q.created_at LIMIT 10 FOR UPDATE SKIP LOCKED)
 UPDATE public.vera_message_queue q SET status='processing',processed_at=now() FROM picked WHERE q.id=picked.id RETURNING q.*;
END $$;
REVOKE ALL ON FUNCTION public.vera_claim_messages() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.vera_claim_messages() TO service_role;
COMMIT;
