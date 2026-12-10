# WhatsApp automático — configuração opcional

A versão 2.1 não precisa da API para funcionar. A fila fica desativada até concluir esta configuração. O painel avisa sobre novas solicitações enquanto está aberto (consulta a cada 15 s) e a confirmação pode ser enviada manualmente para a cliente que autorizou. A cliente também pode acompanhar pelo link privado. Não há push em segundo plano.

## 1. Meta
Use a plataforma oficial WhatsApp Business Cloud API, com número remetente habilitado, ID do número (não o telefone), token de sistema autorizado e versão Graph API suportada. O destinatário administrador precisa ser um número diferente do remetente e autorizar os avisos. Não se deve assumir que o número comercial existente está habilitado. Verifique custos e limites antes de ativar.
Crie e aguarde aprovação de dois modelos utilitários em português do Brasil (pt_BR), com parâmetros posicionais no corpo, exatamente nesta ordem:

- `vera_nova_reserva`: "Atelier Vera: nova solicitação de {{1}} para {{2}} às {{3}}. Abra o painel para analisar o pedido." (serviço, data, hora).
- `vera_reserva_confirmada`: "Olá, {{1}}! Sua sessão de {{2}} no Atelier Vera foi confirmada para {{3}} às {{4}}. Até breve!" (nome, serviço, data, hora).

## 2. Supabase (separado do deploy Netlify)
Após executar `07_upgrade_2_1.sql`, publique a Edge Function `vera-whatsapp` com o código de `supabase/functions/vera-whatsapp/index.ts`. No Dashboard, desative a verificação JWT **somente nesta função**: ela autentica a chamada por segredo dedicado (`x-vera-worker`). Nunca desative a autenticação das demais funções. O segredo deve ser aleatório, longo, exclusivo (32 bytes ou mais). Configure os segredos via painel Edge Functions → Secrets, nunca em GitHub, VITE_* ou no frontend:

- `VERA_WORKER_SECRET`: segredo aleatório de autenticação da tarefa.
- `WHATSAPP_ACCESS_TOKEN`: token Meta.
- `WHATSAPP_PHONE_NUMBER_ID`: ID do número remetente.
- `WHATSAPP_GRAPH_VERSION`: versão válida, no formato vNN.0.
- `VERA_ADMIN_PHONE`: número destinatário autorizado, formato 55 + DDD + telefone, sem sinais.
- `VERA_NEW_TEMPLATE` e `VERA_CONFIRM_TEMPLATE`: nomes reais dos modelos aprovados.

A função usa `SUPABASE_URL` e `SUPABASE_SERVICE_ROLE_KEY` fornecidos pelo ambiente Supabase. Não coloque essas chaves em arquivos públicos. No Vault, cadastre `vera_worker_secret` com o mesmo segredo da função e `vera_project_url` com a URL do projeto, sem barra final. Use a interface do Vault, não publique comandos que contenham valores reais.

Habilite pg_cron e pg_net nas integrações/extensões do Supabase. Execute `sql/08_whatsapp_agendamento_opcional.sql` **apenas depois** de configurar e testar a função. O script registra uma consulta por minuto que só chama a função quando há mensagens pendentes ou travadas. A ativação da fila é um comando separado, no final do arquivo comentado. Faça primeiro testes com números próprios e modelos aprovados. Ative a fila para eventos novos apenas quando estiver pronto. Antes de habilitar em produção, adicione proteção contra abuso do formulário público (CAPTCHA validado no servidor e limites por origem) e avalie LGPD/custos.

## 3. Diagnóstico e desligamento
O status `accepted` significa aceitação pela API, não confirmação de entrega. Não há webhook de entrega neste pacote. `failed` significa rejeição conhecida; `uncertain` exige verificar antes de tentar novamente. Não há reenvio automático, evitando duplicidade. Eventos antigos ou inconsistentes expiram. Avisos só são gerados para solicitações novas e aprovações posteriores à ativação; não envia histórico. O admin destinatário recebe apenas serviço e horário, sem nome ou telefone da cliente. Para revogar consentimento de uma reserva, execute como proprietário no SQL Editor: `UPDATE public.solicitacoes SET whatsapp_opt_in_at=NULL WHERE id='<UUID da reserva>';` (isso cancela envios ainda não processados; não desfaz envio já aceito). Revise a fila e retenção de dados periodicamente.

Desligar: `UPDATE public.vera_messaging_config SET enabled=false WHERE id;`. Para impedir que pendentes antigos sejam retomados após uma pausa, execute também `UPDATE public.vera_message_queue SET status='expired',processed_at=now() WHERE status='pending';`. Mensagens já em trânsito não podem ser canceladas. Se desejar, remova o job `SELECT cron.unschedule('vera-whatsapp-worker');`.

Referências oficiais: https://developers.facebook.com/documentation/business-messaging/whatsapp/overview/ ; https://business.whatsapp.com/policy/preview?lang=pt_BR ; https://supabase.com/docs/guides/functions/schedule-functions .
