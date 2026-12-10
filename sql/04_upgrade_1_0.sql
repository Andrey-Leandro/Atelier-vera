-- Executar somente no banco existente. Não repetir 01_schema.
BEGIN;
ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS observacoes text NOT NULL DEFAULT '';
ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS preferencias text NOT NULL DEFAULT '';
ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS auth_user_id uuid UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL;
CREATE TABLE IF NOT EXISTS public.fichas_anamnese (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), cliente_id uuid NOT NULL UNIQUE REFERENCES public.clientes(id) ON DELETE CASCADE, observacoes text NOT NULL DEFAULT '', atualizado_em timestamptz NOT NULL DEFAULT now());
ALTER TABLE public.fichas_anamnese ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.fichas_anamnese FROM PUBLIC, anon, authenticated;
GRANT SELECT,INSERT,UPDATE,DELETE ON public.fichas_anamnese TO authenticated;
DROP POLICY IF EXISTS admin_access ON public.fichas_anamnese;
CREATE POLICY admin_access ON public.fichas_anamnese FOR ALL TO authenticated USING ((SELECT public.is_admin())) WITH CHECK ((SELECT public.is_admin()));
CREATE OR REPLACE FUNCTION public.aprovar_solicitacao(p_id uuid,p_profissional uuid,p_mesa uuid,p_inicio timestamptz) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE r public.solicitacoes%ROWTYPE; s public.servicos%ROWTYPE; c uuid; a uuid;
BEGIN
 IF NOT public.is_admin() THEN RAISE EXCEPTION 'Acesso negado'; END IF;
 SELECT * INTO r FROM public.solicitacoes WHERE id=p_id AND status='pendente' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Solicitação não está pendente'; END IF;
 SELECT * INTO s FROM public.servicos WHERE id=r.servico_id AND ativo;
 IF NOT FOUND THEN RAISE EXCEPTION 'Serviço indisponível'; END IF;
 INSERT INTO public.clientes(nome,telefone) VALUES(r.nome,r.telefone) ON CONFLICT(telefone) DO UPDATE SET telefone=EXCLUDED.telefone RETURNING id INTO c;
 INSERT INTO public.agendamentos(solicitacao_id,cliente_id,servico_id,profissional_id,mesa_id,inicio,fim,valor) VALUES(r.id,c,s.id,p_profissional,p_mesa,p_inicio,p_inicio+make_interval(mins=>s.duracao_min),s.preco) RETURNING id INTO a;
 UPDATE public.solicitacoes SET status='aprovada' WHERE id=r.id;
 RETURN a;
END $$;
CREATE OR REPLACE FUNCTION public.verificar_agenda() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE li timestamp; lf timestamp;
BEGIN
 IF NEW.status NOT IN ('confirmado','em_atendimento') THEN RETURN NEW; END IF;
 IF TG_OP='UPDATE' THEN IF OLD.profissional_id=NEW.profissional_id AND OLD.inicio=NEW.inicio AND OLD.fim=NEW.fim AND OLD.mesa_id IS NOT DISTINCT FROM NEW.mesa_id AND OLD.status IN ('confirmado','em_atendimento') THEN RETURN NEW; END IF; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.profissionais WHERE id=NEW.profissional_id AND ativo) THEN RAISE EXCEPTION 'Profissional inativa'; END IF;
 IF NEW.mesa_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.mesas WHERE id=NEW.mesa_id AND ativo) THEN RAISE EXCEPTION 'Mesa inativa'; END IF;
 IF EXISTS(SELECT 1 FROM public.bloqueios_agenda WHERE profissional_id=NEW.profissional_id AND inicio<NEW.fim AND fim>NEW.inicio) THEN RAISE EXCEPTION 'Horário bloqueado'; END IF;
 li:=NEW.inicio AT TIME ZONE 'America/Sao_Paulo'; lf:=NEW.fim AT TIME ZONE 'America/Sao_Paulo';
 IF EXISTS(SELECT 1 FROM public.disponibilidade WHERE profissional_id=NEW.profissional_id) AND NOT EXISTS(SELECT 1 FROM public.disponibilidade WHERE profissional_id=NEW.profissional_id AND dia_semana=extract(dow from li) AND li::date=lf::date AND inicio<=li::time AND fim>=lf::time) THEN RAISE EXCEPTION 'Fora da disponibilidade cadastrada'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS validar_horario ON public.agendamentos;
CREATE TRIGGER validar_horario BEFORE INSERT OR UPDATE ON public.agendamentos FOR EACH ROW EXECUTE FUNCTION public.verificar_agenda();
CREATE OR REPLACE FUNCTION public.vincular_cliente(p_cliente uuid,p_email text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid;
BEGIN
 IF NOT public.is_admin() THEN RAISE EXCEPTION 'Acesso negado'; END IF;
 SELECT id INTO u FROM auth.users WHERE lower(email)=lower(trim(p_email)) AND email_confirmed_at IS NOT NULL;
 IF u IS NULL THEN RAISE EXCEPTION 'Conta confirmada não encontrada'; END IF;
 IF EXISTS(SELECT 1 FROM public.admin_users WHERE user_id=u) THEN RAISE EXCEPTION 'Não vincule conta de administração'; END IF;
 UPDATE public.clientes SET auth_user_id=u WHERE id=p_cliente;
 RETURN FOUND;
END $$;
CREATE OR REPLACE FUNCTION public.meus_atendimentos() RETURNS TABLE(id uuid,servico text,inicio timestamptz,fim timestamptz,status text,valor numeric) LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT a.id,s.nome,a.inicio,a.fim,a.status,a.valor FROM public.agendamentos a JOIN public.clientes c ON c.id=a.cliente_id JOIN public.servicos s ON s.id=a.servico_id WHERE c.auth_user_id=auth.uid() ORDER BY a.inicio DESC;
$$;
REVOKE ALL ON FUNCTION public.aprovar_solicitacao(uuid,uuid,uuid,timestamptz),public.verificar_agenda(),public.vincular_cliente(uuid,text),public.meus_atendimentos() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.aprovar_solicitacao(uuid,uuid,uuid,timestamptz),public.vincular_cliente(uuid,text),public.meus_atendimentos() TO authenticated;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types) VALUES('lookbook','lookbook',true,5242880,ARRAY['image/jpeg','image/png','image/webp']) ON CONFLICT(id) DO NOTHING;
DROP POLICY IF EXISTS atelier_lookbook_insert ON storage.objects;
DROP POLICY IF EXISTS atelier_lookbook_delete ON storage.objects;
CREATE POLICY atelier_lookbook_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK(bucket_id='lookbook' AND (SELECT public.is_admin()));
CREATE POLICY atelier_lookbook_delete ON storage.objects FOR DELETE TO authenticated USING(bucket_id='lookbook' AND (SELECT public.is_admin()));
COMMIT;
