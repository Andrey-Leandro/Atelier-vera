# ATELIER VERA 2.2 — Signature Edition

Atualização pontual sobre os arquivos fornecidos da versão 2.1.1. Não contém SQL, segredos, dados de clientes, `node_modules` ou alterações nas regras do Supabase. Não sobrescreva a pasta `src` inteira: mescle o conteúdo do ZIP com o repositório existente.

## Pelo celular, no Codespaces

1. Abra uma branch nova a partir da `main` atual. Garanta que não haja trabalho local pendente antes de trocar de branch.
2. Envie `ATELIER-VERA-2.2.zip` para essa branch pelo GitHub (mensagem `Upload 2.2 [skip netlify]`). Abra um Codespace dessa branch ou sincronize-o com `git pull --ff-only`.
3. Na raiz do repositório, execute `unzip -o ATELIER-VERA-2.2.zip`.
4. Execute `node scripts/baixar-fotos-2.2.mjs`. O script salva até 12 fotos JPEG em `public/media/`. Confira o total; se houver falhas, não considere as fotografias validadas. O site tem fallback para o CDN e, se este falhar, para o monograma. Não há imagens geradas por IA adicionadas por esta atualização.
5. Execute `npm install && npm run build`. Verifique o sucesso antes de publicar. Para prévia, execute `npm run dev -- --host 0.0.0.0` e abra a porta encaminhada de forma privada; não exponha chaves secretas. Se desejar testar com o banco real, configure apenas a URL e a chave publicável já usadas, em arquivo `.env.local` ignorado pelo Git. Nunca utilize service_role ou secret key no front-end.
6. Confira o site público e a reserva nos tamanhos mobile e desktop. Use apenas dados fictícios de teste. Confira fotos, menu, carrossel, seleção de serviço, horários, envio, link de acompanhamento e login administrativo. O WhatsApp continua manual; a automação permanece para versão futura.
7. Antes de commitar, remova apenas o ZIP enviado (`git rm -- ATELIER-VERA-2.2.zip`, se estiver rastreado), e confira `git status --short`. Inclua os arquivos do patch e as fotos locais, sem `.env.local` nem segredos. Faça commit e push da branch de teste com `[skip netlify]`. Só depois de validar integre à main com um commit sem essa marcação, para disparar uma publicação. Não acione deploy manual simultaneamente. Pare o Codespace quando terminar.

## Arquivos e compatibilidade

- `src/public.tsx`: catálogo com fotografias, novo menu, carrossel acessível, textos, formulário e confirmação. As chamadas RPC de reserva e acompanhamento permanecem idênticas à base.
- `src/style.css`: refinamento público e formulário; regras do painel preservadas.
- `src/media.ts`: mapeamento das oito fotografias e fallback local/CDN.
- `src/main.tsx`: manifest instalável apenas no admin. A rota antiga `/cliente` continua disponível para compatibilidade, sem links públicos e sem botão de instalação.
- `src/ui.tsx`: retira a promoção de instalação da tela de login de cliente antiga.
- `src/admin.tsx`: apenas substitui a apresentação nominal na mensagem manual de confirmação por Atelier Vera.
- `index.html`: título da página.
- `scripts/baixar-fotos-2.2.mjs`: download opcional (recomendado antes do deploy).

## Fotografias de referência

Os IDs abaixo são de fotografias de banco de imagens Pexels, não de trabalhos ou instalações comprovadamente pertencentes ao Atelier. Substitua por fotografias próprias quando disponíveis. Verifique a licença e os créditos na origem: https://www.pexels.com/license/ . O ambiente de criação não conseguiu acessar o CDN para verificar ou incluir os arquivos binários.

| Uso | Origem |
|---|---|
| Manicure clássica | https://www.pexels.com/photo/photo-of-a-woman-s-hands-6941115/ |
| Pedicure | https://www.pexels.com/photo/professional-pedicure-at-a-salon-spa-34930117/ |
| Mão e pé | https://www.pexels.com/photo/close-up-of-a-person-getting-pedicure-done-17056221/ |
| Esmaltação em gel | https://www.pexels.com/photo/a-person-applying-nail-polish-on-a-fingernail-6135696/ |
| Bio-blindagem (referência de cuidado) | https://www.pexels.com/photo/professional-nail-technician-performing-manicure-34930140/ |
| Alongamento (referência visual) | https://www.pexels.com/pt-br/foto/maos-mulher-profissional-esmalte-de-unha-17471377/ |
| Manutenção (referência de cuidado) | https://www.pexels.com/photo/professional-manicure-service-at-salon-34930151/ |
| Micro Nail Art | https://www.pexels.com/photo/person-getting-her-nails-done-5484948/ |

Fotografias editoriais anteriores preservadas: IDs 34941684, 5238012, 6135684 e 35491156.

## Validação

Sintaxe TypeScript/TSX via transpileModule, CSS via PostCSS, sintaxe do script Node e integridade do ZIP. As dependências npm não estão disponíveis no ambiente de criação, logo a verificação semântica completa, build Vite, integração real e renderização final ainda precisam ser testados no Codespaces. Nenhuma publicação foi feita por esta atualização.
