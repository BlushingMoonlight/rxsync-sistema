# Inventário dos repositórios

Os repositórios da RXSync (e o da AVX, que saiu do RXSync pela DEC-229) na conta **BlushingMoonlight** no GitHub, conferidos em 14/10/2026; a lista de todos os repositórios da conta (os outros SaaS) fica no `MANUAL.md` do repositório `saas-standards`; a parte do `rxsync-sistema` (pastas, credenciais, segredos, Actions e webhooks) foi reconferida em 24/10/2026. Atualize esta página quando um
repositório for criado, mudar de visibilidade, ganhar alguém com acesso ou mudar o jeito de ir para o ar.

Como os repositórios se ligam: ver o diagrama em [`docs/mapa/README.md`](mapa/README.md#repositórios).

## Resumo

| Repositório | Visibilidade | Para que serve | Situação | Wiki | Pages | Issues |
|---|---|---|---|---|---|---|
| `rxsync-sistema` | **público** (nunca dado de cliente, telefone, e-mail, senha ou token aqui, nem em Issue ou PR) | n8n, banco, Actions, mapa, decisões e todas as Issues da RXSync | ativo | desligado | não | **ligadas** (é aqui que ficam) |
| `rxsync` | **público** | site rxsync.com.br e painel do cliente | ativo | desligado | **sim** | desligadas |
| `avxautomacao` | **público** | site de outra empresa (AVX); desde a DEC-229, nada dela passa pelo RXSync | ativo | ligado | sim | ligadas |

O repositório do antigo cliente Enterprise, do projeto do antigo cliente Enterprise, foi apagado em 30/11/2026, sem arquivar e sem guardar nada
(DEC-221); a numeração dos itens passou a morar só no `docs/projeto-1-gestao-inteligente.md`.

## `rxsync-sistema` (este repositório)

- **Para que serve:** tudo o que roda por trás da RXSync. Workflows do n8n, mudanças do banco (Postgres), scripts de
  publicação, o mapa do sistema, o registro de decisões e todas as Issues (inclusive as que são corrigidas no site).
- **Pastas principais:**
  - `n8n/`: um arquivo por workflow (quantos são: [Números](mapa/README.md#números));
  - `sql/`: mudanças do banco numeradas (o próximo é o número livre depois do último da pasta);
  - `sql/historico/`: a estrutura do banco até a criação do repositório;
  - `instalacao/`: o que foi configurado uma vez;
  - `scripts/`: publicação, cópia diária, conferência e simulador local;
  - `docs/`: mapa (com o catálogo de funcionalidades), API, decisões, inventário, LGPD, auditorias e o escopo do Projeto 1;
  - `.github/`: Actions, modelos de PR e de Issue, etiquetas.
- **Como vai para o ar:** Merge na `main` → Action **Publicar no banco e no n8n** (`publicar.yml`). Ela roda quando muda
  `n8n/` ou `sql/`: primeiro o workflow 00 (se mudou), depois os SQL novos (pelo `/webhook/aplicar-sql`), depois os
  outros workflows (pela API do n8n); o workflow cujo arquivo saiu da pasta `n8n/` é desligado e arquivado no n8n
  (`scripts/despublicar_n8n.mjs`, DEC-224). Todo dia às 6h a Action **Cópia diária do n8n** (`backup.yml`) traz os workflows de
  volta (commits `[backup]`; a cópia compara o conteúdo do JSON, não o texto, e não regrava o arquivo quando só mudou a ordem das chaves ou o espaço). Documentos (`docs/`, `.github/`, `README.md`) não publicam nada.
- **Dados que o repositório guarda:** só a estrutura do banco, código e dados de teste fictícios
  (`scripts/cenarios/`). Exceções conhecidas:
  - um e-mail pessoal em `sql/005_clinica_teste_interna.sql` (SQL já aplicado; não se edita);
  - o valor antigo do token do Chatwoot no histórico do workflow 23 (não serve mais: o Jean trocou o token em 26/10/2026, J-29, DEC-161).
- **Dados que o sistema trata** (fora do repositório, no n8n e no Postgres): clínicas e seus representantes, pacientes
  (inclusive dados de saúde que o paciente conta na conversa), leads do site e visitantes do mini teste. Detalhe em
  [`docs/lgpd/`](lgpd/README.md).
- **Quem tem acesso:**

  | Quem | Tipo | O que pode |
  |---|---|---|
  | `BlushingMoonlight` (Jean) | pessoa | administrador; único colaborador |
  | App do Claude no GitHub | app | ler, abrir branch e PR, criar e editar Issues |
  | GitHub Actions (`GITHUB_TOKEN`) | robô | `backup.yml` grava na `main` como **rxsync-backup** (`backup@rxsync.com.br`); as outras Actions leem |
  | Segredo `N8N_URL` | segredo das Actions | endereço do n8n |
  | Segredo `N8N_API_KEY` | segredo das Actions | **controle total do n8n** (criar, mudar e ligar workflows; usa todas as credenciais) |
  | Segredo `DEPLOY_TOKEN` | segredo das Actions | aplica SQL no banco pelo `/webhook/aplicar-sql` **só junto da prova do GitHub** (token OIDC da Action `publicar.yml` na `main`, DEC-106) e manda aviso pelo `/notificar-github`; também manda os dados do GitHub à Central (`/webhook/central-github`, Action `central.yml`, DEC-060). Token errado avisa na Central › Avisos. O mesmo token nas três portas fica como está, sem troca agora (decisão do Jean de 26/10/2026, DEC-161); quando quiser trocar: README, "Trocar o DEPLOY_TOKEN" |
  | Segredo `MARIA_URL` | segredo das Actions | o endereço do n8n da Maria, para a Action "Publicar na Maria" (DEC-258); vazio até o Jean ligar |
  | Segredo `MARIA_CHAVE_CONHECIMENTO` | segredo das Actions | a chave do conhecimento da RXSync na Maria: só publica o `maria/conhecimento.md` da marca RXSync (a Maria guarda só o SHA-256); vazio até o Jean ligar (DEC-258) |
  | `config_segredos`: `maria_url` e `maria_eventos_chave` | banco (terminal do Postgres) | o endereço do n8n da Maria e a chave dos eventos da RXSync, para o workflow 44 (DEC-260); vazios até o Jean ligar (J-87); a Maria guarda só o SHA-256 |

- **Actions** (`.github/workflows/`):

  | Action | Quando roda | Permissões | Segredos |
  |---|---|---|---|
  | `publicar.yml` (Publicar no banco e no n8n) | Merge que muda `n8n/` ou `sql/`; à mão, só na `main` (DEC-456) | `contents: read`, `id-token: write` (a prova OIDC do 00, DEC-106) | `N8N_URL`, `N8N_API_KEY`, `DEPLOY_TOKEN` |
  | `backup.yml` (Cópia diária do n8n) | 6h e quando muda `.github/backup-agora`; à mão, só na `main` (DEC-456) | `contents: write` (só ela grava na `main`, como **rxsync-backup**), `actions: read` | `N8N_URL`, `N8N_API_KEY`, `DEPLOY_TOKEN` (aviso) |
  | `central.yml` (Central: dados do GitHub) | a cada 3 horas e depois da publicação e da cópia; à mão, só na `main` (DEC-456) | `contents`, `actions`, `issues` e `pull-requests`: leitura | `N8N_URL`, `DEPLOY_TOKEN` |
  | `conferir.yml` (Conferir pull request) | todo PR (a conferência leve sempre; os cenários e testes só quando o PR mexe em `sql/`, `n8n/`, `scripts/`, `instalacao/`, `maria/` ou nas Actions; um push novo cancela a rodada velha) e às 6h27 na `main`, todos os testes, quando houve Merge nas últimas 24 horas (o `[backup]` não conta); à mão (ADR 0016) | `contents: read` | nenhum |
  | `aviso-testes.yml` (Aviso dos testes do dia) | 9h17; à mão | `contents` e `actions`: leitura; `issues: write` (abre a Issue quando os testes do dia falham aqui ou no `rxsync`, ADR 0016) | nenhum |
  | `etiquetas.yml` (Sincronizar etiquetas) | só pelo botão (Actions › Run workflow) | `contents: read`, `issues: write` | nenhum |
  | `ensaio-ia.yml` (Ensaio dos modelos da IA) | só à mão e só na `main` (Actions › Run workflow), antes de trocar o modelo da IA (DEC-432) | `contents: read` | `ENSAIO_ANTHROPIC_API_KEY`, `ENSAIO_OPENAI_API_KEY` (só no passo que chama a IA; sem eles, para com o aviso) |
  | `maria.yml` (Publicar na Maria) | Merge que muda `maria/` ou a tabela `precos` (DEC-465); todo dia, 6h41, e só manda se algo mudou, como o preço do site (DEC-467); à mão, só na `main` (DEC-456) | `contents: read` | `MARIA_URL`, `MARIA_CHAVE_CONHECIMENTO` (sem eles, desligada) |

- **Credenciais do n8n** (o valor fica só no n8n; aqui, o nome e quem usa). A lista com nome, tipo, id e serviço de cada uma é `scripts/credenciais.json`: todo nó de `n8n/` cita a credencial pelo nome e pelo id, e só no serviço dela (o `verificar.mjs` acusa credencial sem id, fora da lista ou em outro serviço). Credencial nova entra na lista no mesmo PR que a usa:

  | Credencial | Para quê | Workflows |
  |---|---|---|
  | Postgres RXSync | o banco | todos (00 a 41), menos o 07 |
  | Postgres RXSync (leitura) | o banco só de leitura, pelo usuário `rx_leitura` (sem escrita, sem a `config_segredos` e sem as colunas secretas; `sql/194`, DEC-353). Criada pelo Jean no n8n em 12/12/2026 | só o 07, e só no nó que lê ("Ler pelo rx_leitura"); o registro e o limite do 07 gravam pela "Postgres RXSync" (o `verificar.mjs` confere; DEC-357) |
  | Evolution API | a chave geral da Evolution; trocada no fim da Fase 4, em 04/12/2026, junto com a `AUTHENTICATION_API_KEY` da Evolution (DEC-255). Não é senha de nada: os avisos internos e as ferramentas da IA vão por dentro do n8n, sem webhook e sem senha (DEC-296, #94 seção 4) | só os nós que chamam a Evolution de verdade, nos workflows 05, 10, 12, 13, 23, 25 e 31; o `verificar.mjs` confere |
  | Chatwoot - Bot Assistente RXSync | mensagens da IA e dos lembretes | 10, 11, 13, 14, 24, 28 |
  | Chatwoot - Admin | caixas, contatos, relatórios, envios da API | 23, 25, 28, 31 |
  | API do Claude (RXSync) | a IA principal das clínicas, do assistente de gestão e da Central (DEC-321); tipo `anthropicApi` do n8n, só da RXSync | 08 e 09 (o 06, o 10 e o 13 pedem pelo 08) |
  | OpenAI account | a reserva da IA quando o Claude falha ou fica sem crédito (08), os áudios, as fotos e os PDFs (10) e o mini teste (40) (DEC-321) | 08, 10, 40 |
  | Resend | e-mails | 01, 02, 04, 20 a 25, 29, 30, 31, 41 |
  | a do mensageiro antigo dos avisos (o nome está na DEC-062) | sem uso desde a DEC-184 (nenhum nó de mensageiro); o Jean apaga | — |
  | Asaas | Asaas da RXSync (a chave de produção desde o `sql/205`, DEC-388; o nome "Asaas" desde 14/12/2026, antes "Asaas Sandbox", DEC-390) | 24, 25, 30, 31 |
  | Asaas webhook | confere o cabeçalho do aviso do Asaas | 30 |
  | SerpAPI account | sem uso desde a DEC-224 (a prospecção saiu em 01/12/2026); o Jean apaga | — |

- **Segredos guardados só no banco** (`config_segredos`; nunca no n8n nem no GitHub): `deploy_token` (publicação e
  avisos do GitHub), `chave_integracao` (cifra os tokens do Reservio e as chaves do Asaas das clínicas; fica no banco, decisão do Jean de 26/10/2026, DEC-161),
  `chatwoot_token` (cria o WhatsApp no go-live; desde o `sql/062`, também apaga os contatos de quem sai: 03, 25 e 31, DEC-149), `chatwoot_webhook_segredo` e `chatwoot_webhook_modo` (assinatura do
  webhook do Chatwoot, DEC-119), `resend_webhook_segredo` e `resend_webhook_modo` (assinatura do aviso do Resend no 41, `sql/060`; o modo fica em `observar`, DEC-160).
- **Central RXSync** (`rxsync.com.br/central/`, workflow 04, DEC-053 e DEC-062): acesso administrativo do Jean à
  operação (clientes, dinheiro, uso, sistema, avisos e, com as chaves ligadas, edições de limites, onboarding, chaves da
  API e avisos de eventos). E-mail (só o nome de usuário) + senha + código de 6 dígitos no e-mail de cadastro da Central, mandado
  pelo 04 (DEC-186); sessão de 8 horas ou 30 minutos sem uso, registro de 12 meses e
  aviso de toda entrada na Central › Avisos (DEC-184). Depois da senha + código, o aparelho fica lembrado (DEC-109: 30 dias sem uso, 90 no máximo; o nível 3 pede a senha de novo depois de 12 horas). Sem credencial "TOTP Central". Desbloqueio de emergência só por SQL num PR
  (`rx_central_reiniciar`). Desde a DEC-064 e a DEC-065 (aba Clientes, chaves desligadas): o 04 também manda e-mail à
  clínica pela credencial do Resend que já existe (sempre para o e-mail do cadastro), e os pedidos ao Asaas vão para a
  fila `central_pedidos_asaas`, executada pelo 31 com a credencial "Asaas" que já existe. Nenhuma credencial nova.
- **Plano do GitHub: gratuito.** Os dois repositórios são públicos, e a `main` dos dois está protegida (conferido em 23/12/2026). As regras do `CLAUDE.md` (bloco do
  `saas-standards`: tudo por PR com revisor independente, Merge do orquestrador só com a CI verde, e PR que apaga dado
  em produção só com o ok do Jean; DEC-222) valem por cima disso.

## `rxsync` (site, público)

- **Para que serve:** o site rxsync.com.br (página inicial com o mini teste, contratação, onboarding, conexão do
  WhatsApp, painel do cliente, Política de Privacidade e Termos de Uso). A demonstração do projeto do antigo cliente Enterprise
  (a demonstração por link do antigo cliente Enterprise) saiu (DEC-221).
- **Pastas principais:** páginas `.html` na raiz, `termos/` (uma página por versão), `guias/`, `assets/`, `scripts/`
  (`verificar_site.mjs`) e `.github/workflows/conferir.yml`.
- **Como vai para o ar:** GitHub Pages publica a `main` inteira no domínio do `CNAME`. Atenção: o Pages publica **tudo**
  o que está no repositório, inclusive `README.md` e `CLAUDE.md`.
- **Dados que o repositório guarda:** nenhum dado de cliente ou paciente. O que é público de propósito: o código do
  Google Analytics, o `websiteToken` do chat (#7, item 29), o cabeçalho `x-rxsync-origem` e o endereço do n8n.
  O e-mail pessoal do autor aparece nos commits antigos (o Jean deixa o e-mail privado nas configurações do GitHub).
- **Dados que as páginas recebem e mandam ao n8n:** cadastro e CPF/CNPJ (contratação), dados da clínica e do
  responsável técnico (onboarding), dados de pacientes (painel) e dados do visitante (mini teste e formulário).
- **Quem tem acesso:** `BlushingMoonlight` (administrador, único colaborador); app do Claude; a Action de conferência
  (sem segredos).
- **Issues:** ligadas, mas sem nenhuma Issue. Desligar depois do PR de padronização do site (as Issues ficam no
  `rxsync-sistema`, porque tudo no `rxsync` é público). **Wiki:** ligado; desligar.

## `avxautomacao`

Público, com GitHub Pages (`avxautomacao.com.br`). Site de outra empresa (AVX, automação residencial). Desde
22/10/2026 (DEC-128, substitui a DEC-010), no mesmo padrão do `rxsync`: CLAUDE.md, README, SECURITY, modelo de PR e
`scripts/verificar_site.mjs` em todo PR. Desde 30/11/2026, segue o `saas-standards`, do mesmo jeito que a DEC-222
aplicou no `rxsync`: o bloco v6 na variante pública no topo do `CLAUDE.md`, o `.gitignore` do modelo e o Merge do
orquestrador, com a CI verde. Desde a DEC-229 (ADR 0011), nada da AVX passa pelo RXSync. O
formulário de contato vai hoje ao workflow 95 da Maria (o `avxautomacao-sistema` foi apagado em 09/12/2026). Na busca de 14/10/2026, o
histórico não tinha segredos; o que aparece (o formulário antigo do Formspree e o WhatsApp da AVX, nos commits
antigos, e o código do Google Analytics) é público de propósito.

## Onde fica cada serviço

Conferido pelo Jean em 22/10/2026 (#105, J-34), antes do Merge do `rxsync` #76: os serviços estão na **Hostinger, em
São Paulo** (o VPS do IP 187.127.49.110), no mesmo servidor, administrados pelo Dokploy. Bate com a Política v18 (seção 6)
e com os Termos v6 (cláusula 6.2 e Anexo II, item 9).

| Serviço | Endereço | Onde fica | Aberto na internet | Quem administra |
|---|---|---|---|---|
| n8n | `rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io` (o endereço automático do modelo "n8n with Postgres", Fase 4, DEC-233; o anterior, `rxsync-n8n-e38038-…`, saiu na janela da trilha 2 e não pode ser usado; `n8n.rxsync.com.br` é de um n8n antigo e não pode ser usado) | Hostinger, São Paulo (Dokploy) | sim (webhooks e editor, com login) | Jean |
| Postgres do modelo (`rxsync-pg`, dentro do `rxsync-n8nwithpostgres-4goxva`) | sem endereço público | Hostinger, São Paulo (Dokploy) | **não** | Jean. Os bancos `rxsync` (o produto, do usuário `rxsync_n8n`, desde a trilha 2) e o do próprio n8n (ADR 0012) |
| Postgres da Evolution (`rxsync-evolution-pg`, dentro do Compose da Evolution) | sem endereço público | Hostinger, São Paulo (Dokploy) | **não** | Jean. O banco `evolution`, do usuário `evolution`, desde a trilha 3 (04/12/2026, DEC-255); a imagem `pgvector/pgvector` na versão maior do Postgres antigo; o volume `/copias`, vazio desde o fim (a cópia completa foi testada e apagada no mesmo dia, 4.8, DEC-246). Só na rede do próprio Compose desde o fim (7.2) |
| Postgres do Chatwoot (`postgres`, dentro do Compose `rxsync-chatwoot-r9phsz`) | sem endereço público | Hostinger, São Paulo (Dokploy) | **não** | Jean. O banco `chatwoot`, com o `pgvector` (`pgvector/pgvector:pg16`, o volume `chatwoot-postgres-data`); o Chatwoot tem também o Redis dele no mesmo Compose |
| Redis da Evolution (`rxsync-evolution-redis`, dentro do Compose da Evolution) | sem endereço público | Hostinger, São Paulo (Dokploy) | **não** | Jean. Só o cache da Evolution (`CACHE_REDIS_SAVE_INSTANCES=false`), sem volume, com a senha trocada no fim; o Redis avulso de antes (`rxsync-redis-nj5qc1`) saiu (7.2, passo 6, DEC-255) |
| Cópias dos bancos | — | Hostinger | — | Jean. **Backup manual, feito pelo Jean** (DEC-158, 26/10/2026; #100 fechada) e o snapshot da VPS; sem backup diário automático; a Cláusula 6.5 dos Termos v7 diz que não há rotina diária |
| Chatwoot | `rxsync-chatwoot-7680ea-187-127-49-110.sslip.io` (o endereço automático do Dokploy, Fase 4, DEC-233; o `app.rxsync.com.br` saiu no fim, com o registro do DNS: plano 7.3, DEC-250) | Hostinger, São Paulo (Dokploy) | sim (com login) | Jean |
| Evolution API | `rxsync-evolution-93znus-2c5a61-187-127-49-110.sslip.io` (os números das clínicas; o endereço automático do Dokploy, Fase 4, DEC-233; o `api.rxsync.com.br` saiu no fim, com o registro do DNS: plano 7.3, DEC-250) | Hostinger, São Paulo (Dokploy) | sim (com chave) | Jean. A versão é a imagem `evoapicloud/evolution-api:v2.3.8` (a DEC-243 pôs; o Jean conferiu no Compose da Evolution no Dokploy em 04/12/2026, DEC-255); mudar de versão é decisão nova, com o roteiro de volta. Os registros (Logs) só com erros e avisos, sem o conteúdo das mensagens dos pacientes: `LOG_LEVEL=ERROR,WARN`, `LOG_BAILEYS=error` e `LOG_COLOR=false` no Compose (DEC-257). |
| Painel do servidor (Dokploy) | não está no repositório | Hostinger, São Paulo | sim, com dois fatores (conferido em 22/10) | Jean |
| Conta da Hostinger | — | — | dois fatores ligados (conferido em 22/10) | Jean |
| Execuções do n8n | — | no próprio n8n | — | `EXECUTIONS_DATA_PRUNE=true` e `EXECUTIONS_DATA_MAX_AGE=168` (7 dias) no Dokploy, conferido em 22/10 (J-39, #98) |
| Site | GitHub Pages, `rxsync.com.br` | GitHub (exterior) | sim | Jean |

A Fase 4 (ADR 0011 e 0012, plano `docs/planos/2026-12-01-fase4.md`) terminou em 04/12/2026 (DEC-249 e DEC-253): o Chatwoot e a Evolution nos endereços automáticos, o banco da Evolution no Postgres do Compose dela (`rxsync-evolution-pg`; o Chatwoot já tinha o dele, DEC-255), o n8n no modelo "n8n with Postgres" com o banco `rxsync`; o Postgres dedicado antigo, o Adminer, o n8n antigo e o Redis avulso da Evolution saíram, e a chave geral da Evolution foi trocada (DEC-255). A cópia completa do Postgres antigo foi testada e apagada no mesmo dia (4.8, DEC-246). Os domínios `app.` e `api.` e os registros deles no DNS saíram no mesmo dia, depois da 7.2, conferidos pela clínica da clínica CLI-904, sem o registro de acessos do Traefik (7.3, DEC-250).

**TLS (T-6, SSL Labs, 27/10/2026):** os endereços de então do Chatwoot e da Evolution e o do n8n com nota A, só TLS 1.2
e 1.3 (sem 1.0 nem 1.1), certificados da Let's Encrypt que renovam sozinhos; HSTS desligado nos três (não é promessa).
Prova do Anexo II, item 7 (DEC-169).

## Quem chama o n8n de fora

O endereço do n8n é `https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io` (desde a janela da trilha 2 da Fase 4, DEC-233). Ele fica guardado também fora dos repositórios, nos lugares
abaixo. Se algum dia precisar mudar, cada linha é editada à mão. **Edite o endereço; não crie um webhook novo ao lado**
(o aviso chegaria duas vezes). Nunca use `n8n.rxsync.com.br`: é de um n8n antigo.

| Onde | Caminho chamado | Workflow | Onde mudar |
|---|---|---|---|
| Segredo `N8N_URL` das Actions | API do n8n, `/webhook/aplicar-sql` e `/webhook/notificar-github` | 00, 02 e publicação | GitHub › `rxsync-sistema` › Settings › Secrets and variables › Actions |
| Chatwoot (webhook da conta, assinado; DEC-119) | `/webhook/chatwoot` | 10 | Chatwoot › Settings › Integrations › Webhooks. O segredo do formulário fica em `config_segredos` (`chatwoot_webhook_segredo`), colado no terminal do Postgres (README, "Segredo do webhook do Chatwoot") |
| Asaas da RXSync (a produção desde o `sql/205`, DEC-388) | `/webhook/asaas`, com o token no cabeçalho | 30 | Asaas › Integrações › Webhooks |
| Resend (e-mail recebido) | `/webhook/email-recebido` | 41 | Resend › Webhooks |
| Asaas de cada clínica (DEC-092) | `/webhook/asaas-clinica?c=…`, com o token conferido no banco | 32 | o próprio 32 cadastra e apaga, pela chave da clínica |
| Sistema do cliente Enterprise | `/webhook/api` | 26 | quem cuida daquele sistema |
| Receptor de teste dos avisos (só a clínica interna) | `/webhook/avisos-teste` | 27 | `avisos_destinos` (por SQL num PR) |
| Variáveis do n8n no Dokploy (`WEBHOOK_URL`, `N8N_EDITOR_BASE_URL`) | link da execução nos alertas do 01 | 01 | Dokploy › serviço do n8n › Environment |
| Variável `NODE_FUNCTION_ALLOW_BUILTIN=crypto` no **Compose** do n8n (DEC-228) | libera o `require('crypto')` no Code node; o "Conferir origem" (00) confere a prova do GitHub com ela. Num serviço Compose, a aba Environment do Dokploy não chega ao container (a explicação provável de a de 17/10/2026 não ter funcionado); numa Aplicação, a aba vale. Funcionou quando o 00 mostra `sem_webcrypto: false` e o aviso "falta o crypto no n8n" para | 00 | Dokploy › serviço do n8n › editor do Compose (`environment:` do serviço `n8n`) |
| Action `central.yml` (GitHub) | `/webhook/central-github` | 05 | usa o segredo `N8N_URL` |
| Conector personalizado "n8n RXSync" do Claude (MCP do próprio n8n, entrada por OAuth com a conta do Jean; ligado em 30/11/2026, ADR 0005 do `saas-standards`; todo n8n entra como conector personalizado, um por SaaS) | `/mcp-server/http` | nenhum: nenhum workflow tem "Available in MCP" e "Auto-expose new workflows" fica desligado | n8n › Settings › Instance-level MCP (desligar o acesso ou tirar o Claude em "Connected clients") |
| Conector personalizado "n8n RXSync (leitura)" do Claude (o MCP Server Trigger do 07, DEC-353) | o caminho do gatilho, longo e aleatório, só no n8n e no app (no git, o marcador `caminho-guardado-no-n8n`) | 07 | o app do Claude › Conectores; se vazar, o Jean apaga o gatilho e o caminho novo vem na próxima publicação |

**O conector do Claude é para leitura** (ADR 0005): o orquestrador lista e lê os workflows para conferir o que está no ar
contra o `n8n/`. A ferramenta também permite criar, mudar, publicar e arquivar workflows e ler execuções, mas isso não é
usado: a escrita continua só pelo Git (Merge e Action "Publicar no banco e no n8n"), e as execuções não são abertas,
porque guardam por 7 dias o que os pacientes mandam. O Dokploy fica sem conector (ADR 0005).

O site (`rxsync`) chama o n8n direto das páginas (a Central, `central/`, chama `/webhook/central`); a conferência do site aceita só esse endereço. Nenhum e-mail enviado
aos clientes leva o endereço do n8n (os links vão para páginas do `rxsync.com.br`).

## Fornecedores externos

Quem recebe dados da RXSync, de onde, e onde isso está declarado (#104). Detalhe por ligação em
[`docs/mapa/funcionalidades.md`](mapa/funcionalidades.md#comunicações-entre-os-ambientes).

| Fornecedor | O que recebe | Declarado em |
|---|---|---|
| Hostinger (São Paulo) | todos os servidores (n8n, Postgres, Chatwoot, Evolution; conferido em 22/10, #105; o Adminer saiu no fim da Fase 4) | Política 6; Termos, Anexo II 9 |
| Anthropic (Claude) | conversas (10), assistente de gestão (13) e IA da Central (06), pelo 08; a principal desde a DEC-321; e, pelo app do Claude do Jean, o que o orquestrador lê do banco pelo 07 (DEC-353; a declaração está nas Pendências do PR dela) | Política 6 (v34); Anexo II 9 (Termos v14) |
| OpenAI | a reserva das conversas, do assistente de gestão e da IA da Central (pelo 08, DEC-321); áudios, fotos e PDFs (10); mini teste (40) | Política 6 (v18, v34); Anexo II 9 |
| Meta (WhatsApp, pela Evolution, conexão não oficial) | mensagens | Política 6; Anexo II 9; Termos 10.2 |
| Resend | e-mails enviados (inclusive o arquivo das conversas no fim do contrato, 31) e recebidos nas caixas da RXSync (41) | Política 6 (v18); Anexo II 9 |
| ~~Mensageiro antigo dos avisos internos~~ | sem uso desde 01/11/2026 (DEC-184) | Política 6; Anexo II 9 |
| Google (Analytics, com aceite) | navegação no site | Política 6 e 9 |
| Asaas (RXSync e o da clínica) | cobrança | Política 6 |
| GitHub | páginas do site | Política 6 |
| BrasilAPI | CEP e CNPJ digitados na contratação | Política 6 (v18) |
| sslip.io | o nome do n8n (DNS) | Política 6 (v18) |
| Reservio | agenda da clínica que liga a integração | Política 6 (v18), como sistema indicado pela clínica |
