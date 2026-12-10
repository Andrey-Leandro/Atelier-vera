-- Atelier Vera 1.1. Execute após a migração 04. Preserva registros e usuários.
BEGIN;
ALTER TABLE public.servicos ADD COLUMN IF NOT EXISTS demonstrativo boolean NOT NULL DEFAULT false;
ALTER TABLE public.solicitacoes ADD COLUMN IF NOT EXISTS origem text NOT NULL DEFAULT 'whatsapp';
ALTER TABLE public.solicitacoes ADD COLUMN IF NOT EXISTS hora_preferida time;
-- Só preenche catálogo vazio; não modifica preços nem cadastros existentes.
INSERT INTO public.servicos(nome,descricao,categoria,duracao_min,preco,ativo,ordem,demonstrativo)
SELECT v.* FROM (VALUES
 ('Manicure clássica','Cuidado das cutículas, formato e esmaltação.','Essenciais',45,35.00,true,1,true),
 ('Pedicure','Cuidado e esmaltação dos pés.','Essenciais',45,45.00,true,2,true),
 ('Mão e pé','Uma sessão completa de cuidado.','Essenciais',90,70.00,true,3,true),
 ('Esmaltação em gel','Acabamento uniforme e brilho duradouro.','Gel',60,85.00,true,4,true),
 ('Bio-Blindagem','Camada de proteção estética da unha natural.','Gel',75,100.00,true,5,true),
 ('Alongamento Slim Natural','Extensão fina com acabamento delicado.','Slim',120,180.00,true,6,true),
 ('Manutenção em gel','Renovação do formato e do acabamento.','Gel',90,120.00,true,7,true),
 ('Micro Nail Art','Detalhes delicados e composições minimalistas.','Arte',30,30.00,true,8,true)
) AS v(nome,descricao,categoria,duracao_min,preco,ativo,ordem,demonstrativo)
WHERE NOT EXISTS(SELECT 1 FROM public.servicos);
-- Retorna somente horários, nunca nomes, clientes ou registros privados.
CREATE OR REPLACE FUNCTION public.horarios_publicos(p_servico uuid,p_data date)
RETURNS TABLE(hora text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT DISTINCT to_char(slot.inicio AT TIME ZONE 'America/Sao_Paulo','HH24:MI') AS hora
 FROM public.servicos s CROSS JOIN public.disponibilidade d JOIN public.profissionais p ON p.id=d.profissional_id AND p.ativo
 CROSS JOIN LATERAL generate_series((p_data+d.inicio) AT TIME ZONE 'America/Sao_Paulo', ((p_data+d.fim) AT TIME ZONE 'America/Sao_Paulo')-make_interval(mins=>s.duracao_min),interval '30 minutes') AS slot(inicio)
 WHERE s.id=p_servico AND s.ativo AND p_data BETWEEN (now() AT TIME ZONE 'America/Sao_Paulo')::date AND (now() AT TIME ZONE 'America/Sao_Paulo')::date+90
 AND d.dia_semana=extract(dow from p_data) AND slot.inicio>now()
 AND NOT EXISTS(SELECT 1 FROM public.agendamentos a WHERE a.profissional_id=p.id AND a.status IN ('confirmado','em_atendimento','concluido') AND a.inicio<slot.inicio+make_interval(mins=>s.duracao_min) AND a.fim>slot.inicio)
 AND NOT EXISTS(SELECT 1 FROM public.bloqueios_agenda b WHERE b.profissional_id=p.id AND b.inicio<slot.inicio+make_interval(mins=>s.duracao_min) AND b.fim>slot.inicio)
 ORDER BY 1;
$$;
CREATE OR REPLACE FUNCTION public.agendar_publico(p_token text,p_nome text,p_telefone text,p_servico uuid,p_data date,p_hora time,p_obs text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE tel text:=regexp_replace(coalesce(p_telefone,''),'[^0-9]','','g'); hoje date:=(now() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
 IF char_length(tel) IN (12,13) AND left(tel,2)='55' THEN tel:=substring(tel from 3); END IF;
 IF p_nome IS NULL OR char_length(trim(p_nome)) NOT BETWEEN 2 AND 100 OR tel !~ '^[0-9]{10,11}$' OR p_data IS NULL OR p_data NOT BETWEEN hoje AND hoje+90 OR p_hora IS NULL OR extract(second from p_hora)<>0 OR (p_data+p_hora) AT TIME ZONE 'America/Sao_Paulo' <= now() OR char_length(coalesce(p_obs,''))>500 THEN RAISE EXCEPTION 'Confira nome, WhatsApp, data e horário.'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.servicos WHERE id=p_servico AND ativo) THEN RAISE EXCEPTION 'Serviço indisponível'; END IF;
 -- Quando há jornada ativa cadastrada, só aceita horários publicados.
 IF EXISTS(SELECT 1 FROM public.disponibilidade d JOIN public.profissionais p ON p.id=d.profissional_id AND p.ativo) AND NOT EXISTS(SELECT 1 FROM public.horarios_publicos(p_servico,p_data) h WHERE h.hora=to_char(p_hora,'HH24:MI')) THEN RAISE EXCEPTION 'Horário indisponível. Escolha outro dia ou horário.'; END IF;
 IF p_token IS NOT NULL THEN
   IF p_token !~ '^[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Link inválido'; END IF;
   UPDATE public.solicitacoes SET nome=trim(p_nome),telefone=tel,servico_id=p_servico,data_preferida=p_data,hora_preferida=p_hora,observacoes=nullif(trim(p_obs),''),status='pendente',submitted_at=now(),origem='whatsapp' WHERE token_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex') AND expires_at>now() AND status='link_criado';
   IF NOT FOUND THEN RAISE EXCEPTION 'Link inválido, vencido ou já utilizado'; END IF;
 ELSE
   -- Limite básico por telefone, serializado para impedir duplo envio concorrente.
   PERFORM pg_advisory_xact_lock(hashtextextended('atelier-public-site',0));
   IF (SELECT count(*) FROM public.solicitacoes WHERE origem='site' AND created_at>now()-interval '1 hour')>=100 THEN RAISE EXCEPTION 'Muitas solicitações. Converse com o atelier pelo WhatsApp.'; END IF;
   IF EXISTS(SELECT 1 FROM public.solicitacoes WHERE origem='site' AND telefone=tel AND servico_id=p_servico AND data_preferida=p_data AND hora_preferida=p_hora AND status IN ('pendente','aprovada')) THEN RAISE EXCEPTION 'Já existe uma solicitação para este horário.'; END IF;
   IF (SELECT count(*) FROM public.solicitacoes WHERE origem='site' AND telefone=tel AND created_at>now()-interval '1 hour')>=3 THEN RAISE EXCEPTION 'Limite de solicitações. Converse com o atelier.'; END IF;
   INSERT INTO public.solicitacoes(token_hash,expires_at,status,nome,telefone,servico_id,data_preferida,hora_preferida,observacoes,submitted_at,origem) VALUES(encode(sha256(convert_to(gen_random_uuid()::text,'UTF8')),'hex'),now(),'pendente',trim(p_nome),tel,p_servico,p_data,p_hora,nullif(trim(p_obs),''),now(),'site');
 END IF;
 RETURN true;
END $$;
-- Permite à interface distinguir agenda sem configuração de dia esgotado.
CREATE OR REPLACE FUNCTION public.agenda_publicada() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$ SELECT EXISTS(SELECT 1 FROM public.disponibilidade d JOIN public.profissionais p ON p.id=d.profissional_id AND p.ativo); $$;
REVOKE ALL ON FUNCTION public.horarios_publicos(uuid,date),public.agendar_publico(text,text,text,uuid,date,time,text),public.agenda_publicada() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.horarios_publicos(uuid,date),public.agendar_publico(text,text,text,uuid,date,time,text),public.agenda_publicada() TO anon,authenticated;
COMMIT;
