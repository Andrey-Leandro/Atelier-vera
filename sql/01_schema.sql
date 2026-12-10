-- Executar UMA VEZ em um projeto Supabase novo. Não contém dados reais.
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA extensions;
SET LOCAL search_path = public, extensions;
CREATE TABLE public.admin_users (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.servicos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nome text NOT NULL CHECK (char_length(nome) BETWEEN 1 AND 100),
  descricao text NOT NULL DEFAULT '', categoria text NOT NULL DEFAULT '',
  duracao_min integer NOT NULL CHECK (duracao_min BETWEEN 5 AND 480),
  preco numeric(10,2) NOT NULL CHECK (preco >= 0), ativo boolean NOT NULL DEFAULT false,
  ordem integer NOT NULL DEFAULT 0
);
CREATE TABLE public.clientes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), nome text NOT NULL,
  telefone text NOT NULL UNIQUE CHECK (telefone ~ '^[0-9]{10,13}$'),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.profissionais (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), nome text NOT NULL, ativo boolean NOT NULL DEFAULT true
);
CREATE TABLE public.mesas (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), nome text NOT NULL, ativo boolean NOT NULL DEFAULT true
);
CREATE TABLE public.solicitacoes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  token_hash text NOT NULL UNIQUE, expires_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'link_criado' CHECK(status IN ('link_criado','pendente','aprovada','recusada','cancelada')),
  nome text, telefone text, servico_id uuid REFERENCES public.servicos(id),
  data_preferida date, observacoes text, submitted_at timestamptz,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.agendamentos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  solicitacao_id uuid UNIQUE REFERENCES public.solicitacoes(id),
  cliente_id uuid NOT NULL REFERENCES public.clientes(id),
  servico_id uuid NOT NULL REFERENCES public.servicos(id),
  profissional_id uuid NOT NULL REFERENCES public.profissionais(id),
  mesa_id uuid REFERENCES public.mesas(id),
  inicio timestamptz NOT NULL, fim timestamptz NOT NULL CHECK(fim > inicio),
  valor numeric(10,2) NOT NULL CHECK(valor >= 0),
  status text NOT NULL DEFAULT 'confirmado' CHECK(status IN ('confirmado','em_atendimento','concluido','cancelado','faltou')),
  created_at timestamptz NOT NULL DEFAULT now(),
  EXCLUDE USING gist (profissional_id WITH =, tstzrange(inicio,fim,'[)') WITH &&) WHERE (status IN ('confirmado','em_atendimento','concluido')),
  EXCLUDE USING gist (mesa_id WITH =, tstzrange(inicio,fim,'[)') WITH &&) WHERE (mesa_id IS NOT NULL AND status IN ('confirmado','em_atendimento','concluido'))
);
CREATE TABLE public.disponibilidade (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), profissional_id uuid NOT NULL REFERENCES public.profissionais(id),
  dia_semana integer NOT NULL CHECK(dia_semana BETWEEN 0 AND 6),
  inicio time NOT NULL, fim time NOT NULL CHECK(fim > inicio)
);
CREATE TABLE public.bloqueios_agenda (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), profissional_id uuid NOT NULL REFERENCES public.profissionais(id),
  inicio timestamptz NOT NULL, fim timestamptz NOT NULL CHECK(fim > inicio), motivo text
);
CREATE TABLE public.portfolio (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), titulo text NOT NULL, tecnica text NOT NULL,
  imagem_url text NOT NULL, ativo boolean NOT NULL DEFAULT false, ordem integer NOT NULL DEFAULT 0
);
CREATE TABLE public.pagamentos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), agendamento_id uuid NOT NULL REFERENCES public.agendamentos(id),
  valor numeric(10,2) NOT NULL CHECK(valor > 0), metodo text NOT NULL CHECK(metodo IN ('pix','dinheiro','cartao','outro')),
  status text NOT NULL DEFAULT 'pendente' CHECK(status IN ('pendente','pago','estornado')),
  pago_em timestamptz, CHECK(status <> 'pago' OR pago_em IS NOT NULL)
);
CREATE INDEX ON public.solicitacoes(status, created_at);
CREATE INDEX ON public.agendamentos(inicio);
CREATE INDEX ON public.agendamentos(cliente_id);
CREATE INDEX ON public.pagamentos(agendamento_id);
-- RLS e permissões são aplicadas na mesma transação que cria as tabelas.
CREATE FUNCTION public.is_admin() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (SELECT 1 FROM public.admin_users WHERE user_id = auth.uid());
$$;
REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['admin_users','servicos','clientes','profissionais','mesas','solicitacoes','agendamentos','disponibilidade','bloqueios_agenda','portfolio','pagamentos'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, anon, authenticated', t);
    IF t <> 'admin_users' THEN
      EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON public.%I TO authenticated',t);
      EXECUTE format('CREATE POLICY admin_access ON public.%I FOR ALL TO authenticated USING ((SELECT public.is_admin())) WITH CHECK ((SELECT public.is_admin()))',t);
    END IF;
  END LOOP;
END $$;
GRANT SELECT ON public.servicos, public.portfolio TO anon;
CREATE POLICY catalogo_publico ON public.servicos FOR SELECT TO anon,authenticated USING (ativo);
CREATE POLICY portfolio_publico ON public.portfolio FOR SELECT TO anon,authenticated USING (ativo);
-- Link de uso único: hash no banco, token aleatório de dois UUIDs na URL fragment.
CREATE FUNCTION public.criar_link() RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE token text := replace(gen_random_uuid()::text,'-','') || replace(gen_random_uuid()::text,'-','');
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'Acesso negado'; END IF;
  INSERT INTO public.solicitacoes(token_hash,expires_at,created_by)
    VALUES(encode(sha256(convert_to(token,'UTF8')),'hex'),now()+interval '72 hours',auth.uid());
  RETURN token;
END $$;
CREATE FUNCTION public.validar_link(p_token text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS(SELECT 1 FROM public.solicitacoes WHERE char_length(p_token)=64 AND token_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex') AND expires_at>now() AND status='link_criado');
$$;
CREATE FUNCTION public.enviar_solicitacao(p_token text,p_nome text,p_telefone text,p_servico uuid,p_data date,p_obs text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE tel text := regexp_replace(coalesce(p_telefone,''),'[^0-9]','','g');
BEGIN
  IF p_token IS NULL OR char_length(p_token)<>64 OR p_nome IS NULL OR char_length(trim(p_nome)) NOT BETWEEN 2 AND 100 OR tel !~ '^[0-9]{10,13}$' OR p_data IS NULL OR p_data < (now() AT TIME ZONE 'America/Sao_Paulo')::date OR p_data > (now() AT TIME ZONE 'America/Sao_Paulo')::date+365 OR char_length(coalesce(p_obs,''))>500 THEN
    RAISE EXCEPTION 'Dados inválidos';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.servicos WHERE id=p_servico AND ativo) THEN RAISE EXCEPTION 'Serviço indisponível'; END IF;
  UPDATE public.solicitacoes SET nome=trim(p_nome),telefone=tel,servico_id=p_servico,data_preferida=p_data,observacoes=nullif(trim(p_obs),''),status='pendente',submitted_at=now()
    WHERE token_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex') AND expires_at>now() AND status='link_criado';
  IF NOT FOUND THEN RAISE EXCEPTION 'Link inválido, vencido ou já utilizado'; END IF;
  RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.criar_link() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.validar_link(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enviar_solicitacao(text,text,text,uuid,date,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.criar_link() TO authenticated;
GRANT EXECUTE ON FUNCTION public.validar_link(text),public.enviar_solicitacao(text,text,text,uuid,date,text) TO anon,authenticated;
COMMIT;
