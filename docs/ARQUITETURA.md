# Arquitetura

- `src/main.tsx`: rotas, sessão, autorização e recuperação de senha.
- `src/public.tsx`: site editorial, catálogo, formulário e histórico da cliente.
- `src/admin.tsx`: gestão, agenda, equipe, serviços, solicitações, caixa, fichas e lookbook.
- `src/lib.ts`: cliente Supabase, utilitários de moeda, data e erros.
- `src/ui.tsx`: componentes compartilhados e login.
- `src/style.css`: tokens oficiais, responsividade, acessibilidade e movimento.
- `sql/04_upgrade_1_0.sql`: migração não destrutiva do banco existente.
- `public`: imagens, ícones, service worker e manifests.

A autorização administrativa é verificada no banco via is_admin() e políticas RLS. As funções de atendimento validam token e prazo; a aprovação é transacional. O histórico da cliente usa auth.uid() no servidor. O formulário é público apenas por token. Não se deve colocar senha ou chave privilegiada no repositório.
