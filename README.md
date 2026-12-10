# ATELIER VERA — Quiet Luxury Edition 1.0

Sistema de gestão e pré-atendimento para nail studio. React, TypeScript, CSS, GSAP/ScrollTrigger, Supabase/PostgreSQL, Netlify e dois manifests PWA.

## Atualizar a versão 0.2 existente (sem apagar dados)
1. No Supabase, abra SQL Editor, nova consulta. Cole apenas `sql/04_upgrade_1_0.sql` e execute. Deve retornar Success. Não execute novamente 01_schema.sql, 02_admin.sql ou 03_seed_demo.sql. A migração acrescenta colunas, uma tabela privada, funções e políticas de fotos. Não exclui clientes, agendamentos nem contas. Faça backup dos dados existentes antes de alterar o banco; idealmente teste a migração em uma cópia.
2. Extraia o ZIP e copie todo seu conteúdo para a raiz do repositório clonado Atelier-vera, preservando as pastas. Substitua arquivos com mesmo nome. Não apague `.git`, nem inclua arquivos de senhas ou `.env`. O index.html deve estar ao lado do package.json. Não publique dados pessoais ou chaves secretas.
3. GitHub Desktop: Summary `ATELIER VERA 1.0 - Quiet Luxury Edition`, Commit to main, Push origin.
4. Netlify: mantenha as variáveis VITE_SUPABASE_URL e VITE_SUPABASE_PUBLISHABLE_KEY, branch main, comando npm run build, publicação dist. Confira Published e o log de compilação. Se falhar, a publicação anterior permanece disponível; consulte o log antes de alterar o banco.
5. Supabase Auth: Site URL https://atelier-vera-nails.netlify.app e redirect URL https://atelier-vera-nails.netlify.app/admin (já configuradas na conversa anterior). Mantenha o usuário administrativo existente. Use a senha nova, não a compartilhada anteriormente.

## Primeiro uso
- Acesse /admin e entre. Em Serviços, cadastre e ative ao menos um serviço real, com valor e duração. Em Equipe / mesas, cadastre uma profissional e, se necessário, uma mesa. Em Configurações, registre o horário de trabalho.
- Gere um link na tela de Solicitações, copie ou compartilhe pelo WhatsApp. Preencha como uma cliente fictícia em uma janela privada. Confira a solicitação pendente, aprove escolhendo profissional e horário e verifique a agenda. Teste uma segunda reserva sobreposta e confirme que o banco a rejeita. Teste reutilizar o link (deve ser rejeitado). Links valem 72h e são de uso único.
- Cadastre somente fotos autorizadas para publicação no Lookbook: o bucket é público. Desativar uma foto oculta do catálogo, mas não torna sua URL privada. As fotos iniciais são recortes ilustrativos das referências de design enviadas pelo usuário; substitua pelas fotos oficiais antes de comercializar.
- Em Caixa, registre pagamentos manuais; o sistema não realiza Pix, cobrança bancária nem emissão fiscal. A taxa de ocupação é estimada pela jornada registrada, sem descontar bloqueios, e a leitura inicial tem limite de 1000 registros por tabela.
- /cliente: para testar histórico, crie uma conta confirmada em Authentication > Users no Supabase, separada da conta administrativa, verifique a identidade da cliente e vincule por e-mail no painel Clientes / fichas. A cliente vê somente seus próprios atendimentos. Não há cadastro aberto no site. Teste uma conta sem autorização no /admin.
- PWA: abra /admin ou /cliente diretamente no navegador, use Instalar app / Adicionar à tela inicial. No iPhone, Safari > Compartilhar > Adicionar à Tela de Início. Requer conexão para consultas e gravações, não guarda fichas offline.

## Validação e limites
A entrega é uma implementação inicial da versão 1.0, não homologada em produção. O ambiente de geração não conseguiu baixar dependências npm; a compilação completa e os testes no Supabase/Netlify devem ser realizados após a atualização. A ficha privada oferece notas de atendimento, sem diagnóstico. Antes de armazenar informações de saúde ou dados reais, defina bases legais, avisos de privacidade, retenção, acessos, backup e teste RLS com contas de diferentes perfis. O formulário público não coleta informações clínicas. Não inclui upload privado de fotos de referência, lembretes automáticos, notificações push nem cobrança integrada. A gestão é de um único atelier. A recuperação de senha deve ser testada novamente na versão 1.0.

## Rotas
`/` site editorial; `/admin` gestão; `/solicitar#TOKEN` formulário; `/cliente` histórico da cliente. As variáveis VITE são públicas no navegador, nunca coloque uma chave service_role ou sb_secret nelas.
