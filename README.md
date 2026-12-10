# ATELIER VERA 2.1 — UI/UX e mensagens

Atualização da versão 2.0 publicada. React, TypeScript, GSAP, Supabase e Netlify. Mantém autenticação, dados, catálogo e jornada da Belle. Interface com cantos suaves, galeria com modal acessível, detalhes recolhíveis, navegação e painel com menos informações iniciais. Avisos internos de solicitação e opção de integração oficial de WhatsApp.

## Atualizar sem gastar créditos em testes
1. Faça backup de dados importantes. No Supabase, execute somente `sql/07_upgrade_2_1.sql`, depois de confirmar que o SQL 06 já está instalado. É uma migração aditiva, transacional, não reexecutar 01–06. A fila automática nasce desativada. O 08 é opcional e não deve ser executado agora.
2. No GitHub Desktop, clone ou selecione o repositório e atualize main (Fetch/Pull origin). Crie uma branch de teste `validacao-2-1` localmente. Extraia o ZIP e copie o conteúdo à raiz, incluindo pastas, sem apagar `.git`, `.env` local ou outros arquivos necessários. Não inclua o ZIP, `dist`, `node_modules` ou credenciais no Git.
3. Abra o terminal do projeto e execute `npm install` e `npm run build`. Se não houver Node instalado, use Codespaces como antes. Teste `npm run dev` com as duas variáveis públicas `VITE_SUPABASE_URL` e `VITE_SUPABASE_PUBLISHABLE_KEY` existentes em `.env.local`, nunca publique esse arquivo. Não envie dados de pessoas reais nos testes.
4. Confirme que o site e o admin funcionam; só depois faça commit, integre a main e push para publicar uma vez. Se usar GitHub Actions, confirme que previews e branch deploys Netlify estão desativados ou use `[skip netlify]` nos commits de teste. As variáveis existentes da Netlify continuam válidas.

## Testes de aceitação
- Site: fotos, galeria, menu, mobile, movimento reduzido, fontes e legibilidade.
- `/agendar` e `/solicitar#TOKEN`: escolha serviço e horário, envie com/sem autorização WhatsApp, confira acompanhamento privado. Teste envio repetido e horários ocupados.
- `/admin`: login/recuperação, novo pedido (até 15 s com painel visível), confirmação, link manual de WhatsApp para reserva autorizada, agenda e histórico. Verifique se o agendamento aprovado bloqueia o horário. Confirme estoque, caixa, relatórios, tema e instalação PWA.
- Automação externa: só depois de configurar a API oficial, conforme `docs/WHATSAPP.md`. Verifique com números de teste, opt-in, erros, duplicidade, RLS e ausência de segredos. Aceitação pela API não equivale a entrega.

## Limitações verificadas nesta entrega
A versão 2.0 foi compilada no Codespaces pelo usuário. As mudanças 2.1 foram verificadas sintaticamente, mas npm não conseguiu acessar seu registro neste ambiente (EAI_AGAIN), portanto a nova compilação completa, migração SQL e integração real não foram executadas aqui. Fotos externas existentes permanecem, com fallback; não houve validação visual completa. Não há push em segundo plano, API Meta ativa ou webhook de entrega. Automação oficial requer configuração, autorização de destinatários e pode ter custos. Antes de ativar em produção, implemente proteção antiabuso server-side, revise segurança e privacidade.
