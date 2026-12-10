# Arquitetura e roadmap

Navegador (React/TS + CSS) → API Supabase (Auth, RLS, RPC) → PostgreSQL. GitHub guarda código; Netlify compila e publica. Node.js é usado no build, não um servidor separado. GSAP para movimento editorial; CSS para admin; ScrollTrigger será adicionado quando houver páginas longas, mantendo rolagem nativa e prefers-reduced-motion. Sem Render.

## Modelo relacional inicial
- auth.users 1:0..1 admin_users: lista de administradores autorizados manualmente.
- serviços 1:N solicitações e agendamentos; clientes 1:N agendamentos.
- solicitação 1:0..1 agendamento; profissional 1:N agendamentos, disponibilidades e bloqueios; mesa 1:N agendamentos (mesa opcional).
- agendamento 1:N pagamentos; portfolio é catálogo independente.
- futuras tabelas: ficha de anamnese privada, referências de imagem privadas, perfis de cliente com auth, despesas, estoque, auditoria e preferências do studio.

## Estados
Link criado → pendente → aprovada ou recusada (cancelada também possível). O link não é mais válido após envio ou expiração; expiração é verificada por expires_at, não por status separado. Aprovação futura: transação única cria/reutiliza cliente, valida serviço ativo, profissional, mesa, expediente e bloqueios, fixa duração/preço, cria agendamento e marca solicitação aprovada; em conflito reverte tudo. Agendamento: confirmado → em_atendimento → concluido; também cancelado/faltou. Pagamento: pendente → pago ou estornado. Estados futuros serão validados em RPCs específicas; atualmente admin tem CRUD e não há máquina de estados completa.

## Telas e fases
1. Base 0.1: home conceitual, login admin, link individual, ficha básica e lista de solicitações; SQL de fundação.
2. Admin operacional: agenda dia/semana/mês, confirmação transacional, clientes, serviços, profissionais/mesas e bloqueios, KPIs com dados reais. Interface fiel ao mockup escuro/claro. 
3. Site público final: hero assimétrico, fotografia 4:5, menu editorial, lookbook filtrável, filosofia, atelier e contato; GSAP/ScrollTrigger, animações suaves, sem travar interação.
4. Gestão ampliada: pagamentos registrados, despesas, relatórios, portfólio editável e fotos privadas com políticas de storage. Ficha de anamnese somente com revisão de privacidade.
5. PWAs: /admin e /cliente com manifests separados, ícones definitivos, instalação e service worker que só cacheia shell/arquivos públicos, nunca respostas privadas nem tokens. Cliente autenticado vê somente o próprio histórico. Offline não promete confirmar horários; rede necessária para gravar no banco.
6. Comercialização futura: multi-tenant com studio_id em tabelas e políticas isolando cada studio. A versão atual é para um único atelier; não reutilizar o mesmo banco para vários negócios sem migração.

## Decisões de design
Paleta oficial em src/style.css, marca em caixa alta, tracking 0.18em; fundo alabastro, espresso nunca preto puro. Microinterações 150–250ms, interface 350–450ms, editorial 700–1000ms, stagger 80ms, curva cubic-bezier(.22,1,.36,1). Meta 60 FPS, não garantia. Sem efeito bounce, glitter ou sombra pesada. Fotografia e símbolo final aguardam assets aprovados.
