# ATELIER VERA — esqueleto técnico 0.1

Base React + TypeScript + Vite + Supabase PostgreSQL + GSAP, projetada para uso pelo navegador. Não é o produto final. Identidade visual conforme briefing: Quiet Luxury, Cormorant Garamond, Plus Jakarta Sans, tokens em CSS. A imagem do hero é um estudo geométrico temporário, não o logotipo final.

## Primeiro: banco de dados
1. Acesse https://supabase.com/dashboard e crie um projeto gratuito novo (São Paulo se disponível). Use senha forte e não a compartilhe.
2. Abra SQL Editor > New query. Copie todo `sql/01_schema.sql` e execute uma vez. Ele cria 11 tabelas, RLS, permissões e 3 RPCs de link, além do helper de admin. Em caso de erro, copie a mensagem (sem segredos) e não execute arquivos seguintes até resolver.
3. Authentication > Users: crie sua conta administrativa com e-mail e senha. Copie o UUID da conta, não a senha. Desabilite cadastro público em Auth para este MVP. Edite o UUID de exemplo de `sql/02_admin.sql` e execute no SQL Editor. Nunca adicione essa autorização pelo front-end.
4. Opcional: `sql/03_seed_demo.sql` insere três serviços fictícios para testar. Não publique os valores como oficiais.
5. Em Settings/API keys (ou Connect), copie Project URL e Publishable key. Nunca use secret key ou service_role no navegador.

## Depois: GitHub e Netlify (sem instalar aplicativos)
1. Extraia este ZIP usando o recurso nativo do computador. Crie um repositório novo `atelier-vera` no GitHub. Envie o conteúdo interno da pasta pelo botão Add file > Upload files. Se a máquina não permitir extração, crie os arquivos pelo editor github.dev.
2. Na Netlify, Add new project > Import an existing project > GitHub. Selecione o repositório.
3. Build command `npm run build`, publish `dist`, Node 22. O netlify.toml contém essas configurações e a regra SPA.
4. Em Environment variables, configure `VITE_SUPABASE_URL` e `VITE_SUPABASE_PUBLISHABLE_KEY`, disponíveis ao build. São valores públicos do cliente. Faça novo deploy após alterar.
5. Acesse `/admin`, entre com a conta autorizada e gere um link. Copie ou compartilhe pelo WhatsApp (abre o seletor de conversa; não envia automaticamente). Abra em uma janela anônima, preencha e envie. Volte ao painel e clique Atualizar.

## Rotas atuais
- `/`: hero conceitual, catálogo lido do banco e contato WhatsApp.
- `/admin`: autenticação, teste de autorização, geração de links e lista de solicitações.
- `/solicitar#TOKEN`: formulário de uso único, sem login; token aleatório com validade de 72 horas, hash no banco. Fragmento evita enviar o token ao servidor web na requisição HTTP inicial.

## Limitações e testes
- Não executado contra uma instância Supabase real; não considere produção antes dos testes. Dependências devem ser resolvidas no primeiro build. Sem dados reais, sem fotos definitivas e sem PWA instalável ainda.
- Solicitação pendente não é agendamento confirmado. Aprovação, disponibilidade/bloqueios, caixa, profissionais, lookbook e gestão de serviços terão UI e transações próprias em fases posteriores. O SQL protege sobreposição de profissional/mesa, mas não valida ainda expediente ou bloqueios. Não faça reservas reais antes de implementar isso.
- Sem anamnese, fotos privadas ou conta de cliente nesta fase. Dados de saúde e imagens privadas exigirão consentimento/base legal, armazenamento privado, política de retenção e acesso restrito; não colocar dados sensíveis em observações.
- O painel não tem atualização em tempo real; use Atualizar. Sem disparo automático de WhatsApp, cobrança, notificações ou agenda final.
- Antes de produção, revisar RLS e funções, adicionar limitação de requisições, política de privacidade, backup/retenção, monitoramento e validar acessibilidade e segurança. Em computador compartilhado, use janela privada e saia das contas.

## Checklist de testes
- Visitante lê somente serviços ativos e portfólio ativo; não consegue ler clientes, solicitações ou pagamentos diretamente.
- Usuário autenticado sem registro admin não entra no painel nem cria link.
- Admin cria link; cliente abre e envia uma vez; segunda tentativa e token inválido/expirado são rejeitados.
- Alterar uma solicitação por API sem autorização é rejeitado.
- Dois agendamentos ativos simultâneos para a mesma profissional ou mesa são rejeitados no banco.
- Testar mobile, teclado, preferência de movimento reduzido e deploy de rotas diretas.

Referências oficiais: https://supabase.com/docs/guides/database/postgres/row-level-security ; https://supabase.com/docs/guides/database/functions ; https://docs.netlify.com/build/frameworks/framework-setup-guides/vite/
