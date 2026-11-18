# Pente fino da camada 6: serviços de fora e configurações fora do código, 18/11/2026

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

O prompt é o [`docs/pente-fino/6-servicos.md`](../pente-fino/6-servicos.md), com as 4 regras do
[`pacotes.md`](../mapa/pacotes.md): só bug, nada novo, não trocar o que funciona, nenhuma Issue. As peças são as do
[`camadas.md`](../mapa/camadas.md), seção 6 (recontado na retomada de 18/11/2026).

## Base

- `rxsync-sistema`: `fec9252` (a `main` de 18/11/2026, com o #274; o #275, da DEC-215, ainda aberto não muda nada desta
  camada).
- `rxsync`: `69c7861` (a `main` de 18/11/2026).
- Testes de antes: os mesmos da retomada, no mesmo dia: `node scripts/rodar_testes.mjs` todo verde (865 cenários, os
  testes de SQL, publicação, assinaturas, VAPID e a trava do e-mail) e `node scripts/verificar.mjs` "Tudo certo (33
  workflows)"; no `rxsync`, o `verificar_site.mjs` "Tudo certo (44 páginas)". **Nada já falhava.** Esta camada não mexe
  em workflow nem em tela.

## Resultado

**Sem bug** no que o repositório mostra. **2 decisões do Jean** (texto dos Termos e da Política, para a próxima versão)
e a **lista de conferência do Jean** (21 itens), que é a parte desta camada que só ele vê. Um item da lista, se der
diferente do esperado, vira bug (o 6, o fuso do n8n).

## O que foi olhado (pelo repositório)

| # | Conferência | Como | Resultado |
| --- | --- | --- | --- |
| 1 | Cada serviço que o código chama está no inventário, na Política (seção 6) e nos Termos (Anexo II, item 9), e o contrário | os endereços de todos os nós dos 32 workflows (`api.openai.com`, `api.resend.com`, `api.asaas.com` e `api-sandbox.asaas.com`, `api.reservio.com`, `serpapi.com`, `api.rxsync.com.br` da Evolution, `app.rxsync.com.br` do Chatwoot, `token.actions.githubusercontent.com` do 00) e os de todas as páginas do site (o n8n, o chat do Chatwoot, `brasilapi.com.br` e `googletagmanager.com`, só com o aceite) | sem bug. A Política v23 (seção 6) tem todos. Os Termos (Anexo II, item 9) listam só quem trata dado de paciente (Hostinger, OpenAI, Meta, Resend e o sistema da clínica), como a cláusula diz. Diferença de texto: **D-01** e **D-02** |
| 2 | O endereço do n8n é o definitivo (DEC-052) em todo lugar; nenhum `n8n.rxsync.com.br`; o site só chama o n8n | busca nos dois repositórios | sem bug (o `verificar_site.mjs` e o `verificar.mjs` também conferem) |
| 3 | As credenciais pelo nome em cada workflow | a credencial de cada nó dos 32 workflows contra a tabela do inventário | sem bug no uso: o Asaas da RXSync é o `Asaas Sandbox` (24, 25, 30 e 31) com o ambiente escolhido pela `rx_asaas_api`; a chave geral da Evolution só chama a Evolution no 05, 10, 12, 13, 23, 25, 31 e 54 (os outros a usam como a senha do `/notificar`). O inventário ficou desatualizado (anotado para a camada 7, abaixo) |
| 4 | Os webhooks que os serviços chamam conferem a assinatura ou o token | os 30 webhooks dos workflows, com o nó seguinte de cada um | sem bug. Chatwoot (10): HMAC de "hora.corpo" sobre o corpo cru, no banco (`rx_chatwoot_assinatura`); Asaas da RXSync (30): o cabeçalho pela credencial `Asaas webhook`; Asaas das clínicas (32): o token pelo resumo no banco; Resend (41): o Svix (`v1,` + HMAC de "id.hora.corpo", o segredo `whsec_`), em modo `observar` (DEC-160); Evolution `prospec-` (52): o segredo `x-rxsync-prospeccao` no banco; GitHub (00, 02 e 05): o token e a prova OIDC do 00 (DEC-106); avisos-teste (27): a assinatura no banco; o site (04, 12, 13, 20, 22 a 24, 26, 29, 30, 32, 40 e 41): a origem `x-rxsync-origem` e a sessão ou o código |
| 5 | O que o código espera de cada serviço bate com o que o simulador finge | as chamadas que entraram depois das camadas 1 e 3: o logout da Evolution (`DELETE /instance/logout/{instância}`, 200 ou 404) do 31, a assinatura nova do Asaas (`POST /subscriptions`, resposta com o `id` `sub_…` e o `status`), o `DELETE /subscriptions/{id}` e os anexos do Resend (`attachments`: `filename` e `content` em base64) | sem bug. As notificações no aparelho vão vazias (VAPID, sem conteúdo para o serviço de push ler) |
| — | Google: o Consent Mode e os eventos | `assets/consentimento.js`, `index.html`, `contratar.html`, `painel-da-clinica/index.html` | sem bug: nada carrega antes do "Aceitar"; `ad_personalization` sempre negado; `begin_checkout`, `sign_up` (teste criado), `purchase` e `generate_lead` saem como a DEC-191 diz |
| — | Search Console e buscadores | `google2b7c7f402d3f3d85.html`, `sitemap.xml` (todas as páginas existem), `robots.txt`, `CNAME` (`rxsync.com.br`) | sem bug |

## Decisões do Jean (não corrigidas)

### D-01: os Termos (Anexo II, item 9) dizem que o Resend envia só o histórico das conversas

- **O que acontece:** desde a DEC-206 (`sql/093`), o envio a pedido leva também a **agenda e os pacientes** em planilha,
  pelo Resend. A Política v22 e a v23 já dizem isso. Os Termos v8 (Anexo II, item 9) descrevem o Resend como "envio, a
  pedido do Cliente no fim do contrato, do arquivo com o histórico das conversas com os pacientes". A DEC-206 decidiu que
  os Termos não mudam.
- **Opções:**
  - **A:** na próxima versão dos Termos, o item 9 passa a dizer "os arquivos com o histórico das conversas, a agenda e os
    pacientes, a pedido do Cliente (no fim do contrato ou com a conta congelada)". Como a DEC-195 fez: esperar a próxima
    versão, sem versão só para isso;
  - **B:** deixar como está ("envio de e-mails operacionais ao Cliente" já cobre o envio).
- **Recomendação:** A, junto da próxima mudança dos Termos.
- **Escolha do Jean (no PR #276): opção A**, na próxima versão dos Termos, sem versão nova só por isso (DEC-216).

### D-02: a Política ainda cita duas coisas que saíram

- **O que acontece:** a Política v23, seção 6, diz que a OpenAI faz "a análise das conversas encerradas da prospecção
  para sugerir melhorias nas mensagens (seção 3.1)". O "Sugerir melhorias" saiu no `sql/095` (DEC-211) e nada mais manda
  essas conversas. A seção 7 ainda cita "a mensageria interna" entre os serviços no exterior, e o Telegram saiu na DEC-184.
  A Política promete **mais** tratamento do que o sistema faz: ninguém é prejudicado, mas o texto não é o do sistema.
- **Opções:**
  - **A:** tirar os dois trechos na próxima versão da Política (com a data e a linha no histórico);
  - **B:** deixar como está.
- **Recomendação:** A, na próxima versão.
- **Escolha do Jean (no PR #276): opção A**, na próxima versão da Política, sem versão nova só por isso (DEC-216; a
  "mensageria interna" já estava na DEC-195).

## Para a camada 7 (documentos): o inventário desatualizado

Não é bug de serviço. Fica anotado para a camada 7, que confere os documentos contra o código:

- `docs/inventario.md`, tabela das credenciais: a `Evolution API` chama a Evolution de verdade também no **12** (os
  avisos do Reservio pelo WhatsApp); como senha, aparece também no **01, 04 e 06**, e o **43** saiu; o `Resend` está
  também no **02** (os e-mails dos avisos urgentes);
- o mesmo arquivo ainda diz "34 workflows" e "`sql/` de `001` a `062`", e a linha do Resend nos fornecedores fala só do
  "arquivo das conversas".

## O que já falhava antes

Nada.

## Lista de conferência do Jean (no iPad)

Responda no PR, item por item, com **"ok"** ou com o que você viu. Não mande valor de senha, token ou chave: só
"tem" ou "não tem". O que estiver diferente do esperado vira um bug (com prova) num PR seguinte.

**Chatwoot (`app.rxsync.com.br`)**

1. Chatwoot › Settings › Integrations › Webhooks: há **um** webhook para
   `https://rxsync-n8n-e38038-187-127-49-110.sslip.io/webhook/chatwoot`, ligado, com o evento de mensagem criada
   marcado. Nenhum outro apontando para `n8n.rxsync.com.br` nem repetido.
2. No Adminer (aba SQL), rode
   `SELECT nome, length(valor) FROM config_segredos WHERE nome LIKE 'chatwoot_webhook%';`. Esperado: o
   `chatwoot_webhook_segredo` com tamanho maior que zero, e o `chatwoot_webhook_modo` com o valor que você escolheu.
   Depois rode `SELECT chave, valor FROM estado_workflows WHERE workflow = '10_assinatura' ORDER BY chave DESC LIMIT 2;`.
   Esperado: só `ok` (nenhum `assinatura_errada` nem `sem_corpo`).

**Asaas da RXSync (hoje o sandbox, #66)**

3. Asaas › Integrações › Webhooks: há **um** webhook, para
   `https://rxsync-n8n-e38038-187-127-49-110.sslip.io/webhook/asaas`, ativo, com o token de autenticação preenchido e a
   **fila de sincronização ativa** (o Asaas pausa a fila depois de muitas falhas; se aparecer "interrompida", anote).
4. Ainda no Asaas, na lista de assinaturas: nenhuma assinatura ativa de clínica cancelada, congelada ou excluída.

**Resend**

5. Resend › Domains: `rxsync.com.br` **Verified** (SPF e DKIM verdes). Resend › Webhooks: **um** webhook para
   `…/webhook/email-recebido`, com o evento de e-mail recebido. O modo fica `observar` (DEC-160).

**n8n e o servidor (Dokploy, na Hostinger)**

6. Dokploy › o serviço do n8n › Environment: `GENERIC_TIMEZONE=America/Sao_Paulo`. **Importante:** o 31 (o das 8h10)
   e o 23 (o das 4h) não têm o fuso no próprio workflow e seguem o fuso do n8n. Se a variável não existir, o n8n usa o
   fuso de Nova York, e as duas rotinas rodam 1 ou 2 horas depois do que o mapa diz.
7. No mesmo lugar: `WEBHOOK_URL` e `N8N_EDITOR_BASE_URL` com `https://rxsync-n8n-e38038-187-127-49-110.sslip.io/`;
   `EXECUTIONS_DATA_PRUNE=true` e `EXECUTIONS_DATA_MAX_AGE=168`.
8. No n8n › Workflows: o **43 não aparece mais** (saiu com a DEC-214), e o 42 é o único workflow fora da RXSync. Os 32
   da RXSync estão ligados (Active), menos os que o mapa diz desligados.
9. No n8n › Credentials: existem só as 9 que o código usa (`Postgres RXSync`, `Evolution API`,
   `Chatwoot - Bot Assistente RXSync`, `Chatwoot - Admin`, `Resend`, `Asaas Sandbox`, `Asaas webhook`, `OpenAI account`
   e `SerpAPI account`). Se a `Telegram account` ainda estiver lá, pode apagar (o inventário já diz).
10. Dokploy: o Postgres e o Adminer **sem porta para fora** (como em 22/10).
11. Dois fatores ligados na conta da Hostinger e no Dokploy.

**Evolution (`api.rxsync.com.br`)**

12. Evolution Manager › Instances: cada clínica no ar com a instância **conectada** (open). As clínicas congeladas,
    canceladas e excluídas, desconectadas ou apagadas.
13. As instâncias `prospec-…`: cada uma com o webhook para `…/webhook/prospeccao-whatsapp` (o 54 configura). Nenhuma
    instância de clínica apontando para lá.

**GitHub**

14. GitHub › `rxsync-sistema` › Settings › Secrets and variables › Actions: existem `N8N_URL`, `N8N_API_KEY` e
    `DEPLOY_TOKEN` (só os nomes). Nenhum outro.
15. GitHub › `rxsync` › Settings › Pages: publicando a `main`, com o domínio `rxsync.com.br` e "Enforce HTTPS" marcado.

**Domínio**

16. No painel do DNS de `rxsync.com.br`: o site aponta para o GitHub Pages; `app` e `api` apontam para o IP do
    servidor (187.127.49.110); os registros do Resend (SPF e DKIM) estão lá.

**Google**

17. Google Analytics (`G-G5ZS8DRHNM`) › Admin › Events: `sign_up`, `purchase` e `generate_lead` marcados como
    **evento-chave**.
18. Google Ads › Metas › Conversões: `sign_up` importado do GA4 como **principal** e `purchase` como **secundária**
    (DEC-191). Nenhuma tag do Google Ads instalada à parte.
19. Search Console › a propriedade `https://rxsync.com.br/`: **verificada**; em Sitemaps, `sitemap.xml` com "Sucesso".

**Asaas das clínicas e Reservio**

20. No Adminer: `SELECT count(*) FROM integracoes_pagamento;` e `SELECT plataforma, status, count(*) FROM integracoes_agenda GROUP BY 1, 2;`.
    Esperado: nenhum `token_recusado` sem aviso na Central.

**OpenAI e SerpAPI**

21. OpenAI › Settings › Limits: um limite de gasto mensal configurado e o aviso por e-mail ligado. SerpAPI › Account:
    o plano com créditos suficientes para o teto do mês da prospecção (Central › Prospecção › Públicos).
