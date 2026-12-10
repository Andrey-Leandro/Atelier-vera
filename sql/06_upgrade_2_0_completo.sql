-- Atelier Vera 2.0 cumulativa. Execute após a migração 04. Preserva registros e usuários.
BEGIN;
ALTER TABLE public.servicos ADD COLUMN IF NOT EXISTS demonstrativo boolean NOT NULL DEFAULT false;
ALTER TABLE public.solicitacoes ADD COLUMN IF NOT EXISTS origem text NOT NULL DEFAULT 'whatsapp';
ALTER TABLE public.solicitacoes ADD COLUMN IF NOT EXISTS hora_preferida time;
LOCK TABLE public.servicos, public.profissionais, public.mesas, public.disponibilidade IN SHARE ROW EXCLUSIVE MODE;
-- Cadastro inicial aprovado: não substitui preços, nomes ou horários existentes.
-- Se o catálogo estiver vazio, cria oito serviços ativos; se só houver serviços
-- inativos, acrescenta os nomes padrão que ainda não existem, sem reativar outros.
INSERT INTO public.servicos(nome,descricao,categoria,duracao_min,preco,ativo,ordem)
SELECT v.* FROM (VALUES
 ('Manicure clássica','Cuidado das cutículas, formato e esmaltação.','Essenciais',45,35.00,true,1),
 ('Pedicure','Cuidado e esmaltação dos pés.','Essenciais',45,45.00,true,2),
 ('Mão e pé','Uma sessão completa de cuidado.','Essenciais',90,70.00,true,3),
 ('Esmaltação em gel','Acabamento uniforme e brilho duradouro.','Gel',60,85.00,true,4),
 ('Bio-Blindagem','Camada de proteção estética da unha natural.','Gel',75,100.00,true,5),
 ('Alongamento Slim Natural','Extensão fina com acabamento delicado.','Slim',120,180.00,true,6),
 ('Manutenção em gel','Renovação do formato e do acabamento.','Gel',90,120.00,true,7),
 ('Micro Nail Art','Detalhes delicados e composições minimalistas.','Arte',30,30.00,true,8)
) AS v(nome,descricao,categoria,duracao_min,preco,ativo,ordem)
WHERE NOT EXISTS(SELECT 1 FROM public.servicos WHERE ativo)
  AND NOT EXISTS(SELECT 1 FROM public.servicos s WHERE lower(trim(s.nome))=lower(v.nome));
DO $$ DECLARE prof uuid; BEGIN
 -- Belle: reutiliza o cadastro existente e mantém seu identificador.
 SELECT id INTO prof FROM public.profissionais WHERE lower(trim(nome))='belle' ORDER BY ativo DESC,id LIMIT 1;
 IF prof IS NULL THEN
  SELECT id INTO prof FROM public.profissionais WHERE nome='Profissional Atelier Vera' ORDER BY ativo DESC,id LIMIT 1;
  IF prof IS NOT NULL THEN
   UPDATE public.profissionais SET nome='Belle', ativo=true WHERE id=prof;
  ELSE
   INSERT INTO public.profissionais(nome,ativo) VALUES('Belle',true) RETURNING id INTO prof;
  END IF;
 ELSE
  UPDATE public.profissionais SET ativo=true WHERE id=prof;
 END IF;
 IF prof IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.disponibilidade WHERE profissional_id=prof) THEN
  INSERT INTO public.disponibilidade(profissional_id,dia_semana,inicio,fim)
  SELECT prof,d,horas.i,horas.f FROM generate_series(1,5) AS dias(d)
  CROSS JOIN (VALUES ('09:00'::time,'12:00'::time),('13:00'::time,'18:00'::time)) AS horas(i,f);
  INSERT INTO public.disponibilidade(profissional_id,dia_semana,inicio,fim) VALUES(prof,6,'09:00','13:00');
 END IF;
 IF NOT EXISTS (SELECT 1 FROM public.mesas) THEN
  INSERT INTO public.mesas(nome,ativo) VALUES('Mesa 01',true);
 END IF;
END $$;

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
 AND EXISTS(SELECT 1 FROM public.mesas m WHERE m.ativo AND NOT EXISTS(SELECT 1 FROM public.agendamentos a WHERE a.mesa_id=m.id AND a.status IN ('confirmado','em_atendimento','concluido') AND a.inicio<slot.inicio+make_interval(mins=>s.duracao_min) AND a.fim>slot.inicio))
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

-- Acompanhamento por token independente (sem expor identidade ou telefone).
ALTER TABLE public.solicitacoes ADD COLUMN IF NOT EXISTS tracking_hash text UNIQUE;
ALTER TABLE public.solicitacoes ADD COLUMN IF NOT EXISTS tracking_expires_at timestamptz;
CREATE OR REPLACE FUNCTION public.agendar_v2(p_token text,p_nome text,p_telefone text,p_servico uuid,p_data date,p_hora time,p_obs text,p_tracking text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE tel text:=regexp_replace(coalesce(p_telefone,''),'[^0-9]','','g'); hoje date:=(now() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
 IF p_tracking IS NULL OR p_tracking !~ '^[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Código de acompanhamento inválido'; END IF;
 IF char_length(tel) IN (12,13) AND left(tel,2)='55' THEN tel:=substring(tel from 3); END IF;
 IF p_nome IS NULL OR char_length(trim(p_nome)) NOT BETWEEN 2 AND 100 OR tel !~ '^[0-9]{10,11}$' OR p_data IS NULL OR p_data NOT BETWEEN hoje AND hoje+90 OR p_hora IS NULL OR extract(second from p_hora)<>0 OR (p_data+p_hora) AT TIME ZONE 'America/Sao_Paulo' <= now() OR char_length(coalesce(p_obs,''))>500 THEN RAISE EXCEPTION 'Confira nome, WhatsApp, data e horário.'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.servicos WHERE id=p_servico AND ativo) THEN RAISE EXCEPTION 'Serviço indisponível'; END IF;
 -- Quando há jornada ativa cadastrada, só aceita horários publicados.
 IF NOT EXISTS(SELECT 1 FROM public.horarios_publicos(p_servico,p_data) h WHERE h.hora=to_char(p_hora,'HH24:MI')) THEN RAISE EXCEPTION 'Horário indisponível. Escolha outro dia ou horário.'; END IF;
 IF p_token IS NOT NULL THEN
   IF p_token !~ '^[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Link inválido'; END IF;
   UPDATE public.solicitacoes SET nome=trim(p_nome),telefone=tel,servico_id=p_servico,data_preferida=p_data,hora_preferida=p_hora,observacoes=nullif(trim(p_obs),''),status='pendente',submitted_at=now(),origem='whatsapp',tracking_hash=encode(sha256(convert_to(p_tracking,'UTF8')),'hex'),tracking_expires_at=now()+interval '180 days' WHERE token_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex') AND expires_at>now() AND status='link_criado';
   IF NOT FOUND THEN RAISE EXCEPTION 'Link inválido, vencido ou já utilizado'; END IF;
 ELSE
   -- Limite básico por telefone, serializado para impedir duplo envio concorrente.
   PERFORM pg_advisory_xact_lock(hashtextextended('atelier-public-site',0));
   IF (SELECT count(*) FROM public.solicitacoes WHERE origem='site' AND created_at>now()-interval '1 hour')>=100 THEN RAISE EXCEPTION 'Muitas solicitações. Converse com o atelier pelo WhatsApp.'; END IF;
   IF EXISTS(SELECT 1 FROM public.solicitacoes WHERE origem='site' AND telefone=tel AND servico_id=p_servico AND data_preferida=p_data AND hora_preferida=p_hora AND status IN ('pendente','aprovada')) THEN RAISE EXCEPTION 'Já existe uma solicitação para este horário.'; END IF;
   IF (SELECT count(*) FROM public.solicitacoes WHERE origem='site' AND telefone=tel AND created_at>now()-interval '1 hour')>=3 THEN RAISE EXCEPTION 'Limite de solicitações. Converse com o atelier.'; END IF;
   INSERT INTO public.solicitacoes(token_hash,expires_at,status,nome,telefone,servico_id,data_preferida,hora_preferida,observacoes,submitted_at,origem,tracking_hash,tracking_expires_at) VALUES(encode(sha256(convert_to(gen_random_uuid()::text,'UTF8')),'hex'),now(),'pendente',trim(p_nome),tel,p_servico,p_data,p_hora,nullif(trim(p_obs),''),now(),'site',encode(sha256(convert_to(p_tracking,'UTF8')),'hex'),now()+interval '180 days');
 END IF;
 RETURN true;
END $$;

CREATE OR REPLACE FUNCTION public.acompanhar_reserva(p_tracking text)
RETURNS TABLE(status text, servico text, data_preferida date, hora_preferida time, inicio timestamptz, fim timestamptz, valor numeric)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(a.status,r.status),s.nome,r.data_preferida,r.hora_preferida,a.inicio,a.fim,coalesce(a.valor,s.preco)
 FROM public.solicitacoes r JOIN public.servicos s ON s.id=r.servico_id LEFT JOIN public.agendamentos a ON a.solicitacao_id=r.id
 WHERE p_tracking ~ '^[a-f0-9]{64}$' AND r.tracking_hash=encode(sha256(convert_to(p_tracking,'UTF8')),'hex') AND r.tracking_expires_at>now();
$$;
REVOKE ALL ON FUNCTION public.agendar_v2(text,text,text,uuid,date,time,text,text),public.acompanhar_reserva(text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.agendar_v2(text,text,text,uuid,date,time,text,text),public.acompanhar_reserva(text) TO anon,authenticated;
-- Endpoints anteriores mantidos para permitir rollback do front-end sem perder atendimento.
-- Materiais, movimentações e despesas (sem dados públicos).
CREATE TABLE IF NOT EXISTS public.materiais (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), nome text NOT NULL CHECK(char_length(trim(nome)) BETWEEN 1 AND 120), unidade text NOT NULL DEFAULT 'un',
 quantidade numeric(12,3) NOT NULL DEFAULT 0 CHECK(quantidade>=0), minimo numeric(12,3) NOT NULL DEFAULT 0 CHECK(minimo>=0), ativo boolean NOT NULL DEFAULT true,
 created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE IF NOT EXISTS public.movimentos_estoque (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), material_id uuid NOT NULL REFERENCES public.materiais(id), tipo text NOT NULL CHECK(tipo IN ('entrada','saida')),
 quantidade numeric(12,3) NOT NULL CHECK(quantidade>0), motivo text NOT NULL DEFAULT '', created_at timestamptz NOT NULL DEFAULT now(), criado_por uuid REFERENCES auth.users(id) ON DELETE SET NULL);
CREATE TABLE IF NOT EXISTS public.despesas (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), descricao text NOT NULL CHECK(char_length(trim(descricao)) BETWEEN 1 AND 180), categoria text NOT NULL DEFAULT 'Outros',
 valor numeric(12,2) NOT NULL CHECK(valor>0), data date NOT NULL DEFAULT ((now() AT TIME ZONE 'America/Sao_Paulo')::date), status text NOT NULL DEFAULT 'pago' CHECK(status IN ('pago','estornado')), created_at timestamptz NOT NULL DEFAULT now());
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['materiais','movimentos_estoque','despesas'] LOOP
  EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
  EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC,anon,authenticated',t);
  EXECUTE format('GRANT SELECT,INSERT,UPDATE,DELETE ON public.%I TO authenticated',t);
  EXECUTE format('DROP POLICY IF EXISTS admin_access ON public.%I',t);
  EXECUTE format('CREATE POLICY admin_access ON public.%I FOR ALL TO authenticated USING ((SELECT public.is_admin())) WITH CHECK ((SELECT public.is_admin()))',t);
 END LOOP;
END $$;
-- Movimentos são imutáveis pelo cliente; a função é a única via de alteração de saldo.
REVOKE INSERT,UPDATE,DELETE ON public.movimentos_estoque FROM authenticated;
REVOKE UPDATE ON public.materiais FROM authenticated;
GRANT UPDATE(nome,unidade,minimo,ativo) ON public.materiais TO authenticated;
REVOKE INSERT ON public.materiais FROM authenticated;
GRANT INSERT(nome,unidade,minimo,ativo) ON public.materiais TO authenticated;
CREATE OR REPLACE FUNCTION public.movimentar_estoque(p_material uuid,p_tipo text,p_quantidade numeric,p_motivo text)
RETURNS numeric LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE saldo numeric;
BEGIN
 IF NOT public.is_admin() THEN RAISE EXCEPTION 'Acesso negado'; END IF;
 IF p_tipo IS NULL OR p_tipo NOT IN ('entrada','saida') OR p_quantidade IS NULL OR p_quantidade<=0 OR p_quantidade>999999 OR p_quantidade<>round(p_quantidade,3) OR char_length(coalesce(p_motivo,''))>300 THEN RAISE EXCEPTION 'Movimento inválido'; END IF;
 UPDATE public.materiais SET quantidade=quantidade+CASE WHEN p_tipo='entrada' THEN p_quantidade ELSE -p_quantidade END
 WHERE id=p_material AND ativo AND quantidade+CASE WHEN p_tipo='entrada' THEN p_quantidade ELSE -p_quantidade END>=0 RETURNING quantidade INTO saldo;
 IF NOT FOUND THEN RAISE EXCEPTION 'Material inativo ou saldo insuficiente'; END IF;
 INSERT INTO public.movimentos_estoque(material_id,tipo,quantidade,motivo,criado_por) VALUES(p_material,p_tipo,p_quantidade,coalesce(p_motivo,''),auth.uid());
 RETURN saldo;
END $$;
REVOKE ALL ON FUNCTION public.movimentar_estoque(uuid,text,numeric,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.movimentar_estoque(uuid,text,numeric,text) TO authenticated;
-- A anamnese permanece privada; campos estruturados de cuidado, sem diagnóstico.
ALTER TABLE public.fichas_anamnese ADD COLUMN IF NOT EXISTS alergias text NOT NULL DEFAULT '';
ALTER TABLE public.fichas_anamnese ADD COLUMN IF NOT EXISTS sensibilidade text NOT NULL DEFAULT '';
ALTER TABLE public.fichas_anamnese ADD COLUMN IF NOT EXISTS consentimento boolean NOT NULL DEFAULT false;
-- Verifica que um bloqueio novo não interrompe uma reserva já confirmada.
CREATE OR REPLACE FUNCTION public.validar_bloqueio_v2() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended(NEW.profissional_id::text, 42));
 IF EXISTS(SELECT 1 FROM public.agendamentos a WHERE a.profissional_id=NEW.profissional_id AND a.status IN ('confirmado','em_atendimento') AND a.inicio<NEW.fim AND a.fim>NEW.inicio) THEN RAISE EXCEPTION 'Há um atendimento confirmado neste intervalo. Reagende antes de bloquear.'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS validar_bloqueio_v2 ON public.bloqueios_agenda;
CREATE TRIGGER validar_bloqueio_v2 BEFORE INSERT OR UPDATE ON public.bloqueios_agenda FOR EACH ROW EXECUTE FUNCTION public.validar_bloqueio_v2();
-- Serializa alteração de bloqueios e inserção de atendimentos da mesma profissional.
CREATE OR REPLACE FUNCTION public.lock_agenda_v2() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended(NEW.profissional_id::text,42));
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS a_lock_agenda_v2 ON public.agendamentos;
CREATE TRIGGER a_lock_agenda_v2 BEFORE INSERT OR UPDATE ON public.agendamentos FOR EACH ROW EXECUTE FUNCTION public.lock_agenda_v2();
REVOKE ALL ON FUNCTION public.validar_bloqueio_v2(),public.lock_agenda_v2() FROM PUBLIC,anon,authenticated;
COMMIT;
