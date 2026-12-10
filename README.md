# ATELIER VERA 2.0 — atualização candidata

React, TypeScript, GSAP, Supabase e Netlify. Atualização cumulativa para a versão 1.0.1 com SQL 04 já instalado.

## Publicação única
1. Faça backup de dados importantes. Não execute os SQL 01–05 novamente.
2. Extraia o ZIP e copie o conteúdo para a raiz do repositório (inclusive `.github`), preservando `.git` e sem publicar `.env` ou segredos.
3. Antes de publicar, valide com `npm install` e `npm run build` localmente, ou faça commit/push na branch `validacao-2-0` e confira a aba Actions do GitHub. Confirme que a Netlify não publica essa branch nem cria previews antes de enviar.
4. Execute SOMENTE `sql/06_upgrade_2_0_completo.sql` no Supabase; exige SQL 04 já aplicado. Mantém usuários, registros e catálogo já preenchido. Belle, Mesa 01 e jornada existente são reaproveitados.
5. Após validação, envie a atualização para `main` para publicar na Netlify. As variáveis de ambiente existentes permanecem.

## Verificação funcional
- `/agendar`: escolha um serviço e horário disponível, informe nome e telefone fictícios, envie e acompanhe a solicitação pelo link privado.
- `/admin`: confira o pedido, aprove com Belle e Mesa 01, confirme pelo WhatsApp (envio manual). Confira o horário na agenda e teste sobreposição.
- `/solicitar#TOKEN`: gere um novo link no admin, abra em janela privada e teste envio único.
- `/cliente`: histórico com conta vinculada; login e recuperação; instalação PWA.
- Teste estoque, despesas, relatórios/impressão PDF pelo navegador, agenda diária/semanal/mensal, tema e leitura ampliada.
- Antes de utilizar dados reais: teste RLS via API com usuário comum e anônimo, proteção contra abuso (limites básicos não substituem CAPTCHA), conflitos concorrentes, privacidade e backup. Revise preços fictícios e jornada.

## Limitações desta entrega
Checagem sintática local de TypeScript, JS e integridade do pacote, não compilação completa: rede de dependências indisponível. Fotografias Pexels externas com fallback; não foi possível baixar nem verificar o carregamento. Não são trabalhos próprios. Confira no navegador antes de divulgar. Ver docs/FOTOGRAFIA.md. Não há envio automático de WhatsApp, pagamento integrado nem push em segundo plano. Requer internet. Não homologado com o banco real.
