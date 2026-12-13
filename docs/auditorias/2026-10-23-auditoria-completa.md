<!-- Cópia fiel da Issue #189 (o texto da Issue e os 6 comentários, na ordem), guardada aqui pela DEC-118 no PR B da #191. Não editar: o que foi corrigido depois fica no cruzamento seguinte e nas páginas do mapa. -->

# Auditoria completa da RXSync — Parte 1 de 5: o código do `rxsync-sistema` e os testes

**Data:** 23/10/2026 · **Base:** `main` de hoje: `rxsync-sistema` 1d6d585 · `rxsync` 8ba566b · repositório do antigo cliente Enterprise b6696cc
(histórico completo baixado: 438, 359 e 28 commits).
**Regra:** só auditoria. Nenhum branch, commit, PR, Issue ou comentário; a `main` e o `backup-agora` não mudaram.
**Substitui** a `auditoria-2026-10-23.md` (N-33 a N-51). Os números N-33 a N-51 continuam valendo (conferidos de novo,
corrigidos onde precisou); os novos começam no **N-52**.

## As 5 partes

| Parte | O que cobre | Situação |
|---|---|---|
| **1 (esta)** | `rxsync-sistema`: os 34 workflows, os 259 nós que falam com fora, os 34 webhooks, os 73 arquivos SQL, as 394 funções e as 108 tabelas do banco, os scripts, as Actions, os 653 arquivos de cenário e **todos os testes** | entregue |
| 2 | `rxsync-sistema`: os documentos (`docs/mapa/` página por página, `funcionalidades.md` linha por linha, `decisoes.md`, `inventario.md`, `docs/lgpd/`, `docs/auditorias/`, README e CLAUDE.md) | entregue |
| 3 | `rxsync` (site, painel, Central, demonstrações, manuais e tutoriais, preços) e repositório do antigo cliente Enterprise | entregue |
| 4 | Política v18 e Termos v6 (com anexos) frase por frase × código; dado pessoal não declarado; tarefas do Jean no servidor | entregue |
| 5 | Issues (abertas e fechadas) e PRs com Merge, com o conteúdo; #89, #167, #168; totais do inventário; plano de correção e perguntas | entregue |

## Resumo desta parte, em linguagem simples

- **Todos os testes passaram:** a conferência do sistema, os 631 cenários (532 conferem o resultado), os dois testes da
  publicação e das assinaturas, os dois testes avulsos do banco, a conferência do site e os 16 testes de tela. Um teste
  do painel falhou **uma vez** por lentidão (o computador rodava os cenários ao mesmo tempo) e passou nas duas vezes
  seguintes: se ele entrar no GitHub Actions, precisa de mais folga (N-61).
- **O achado mais importante (novo, P2): desligar o link antigo do painel quebra duas coisas** (N-52). A DEC-137 diz que o
  assistente do dono pelo WhatsApp e a API do Enterprise "não mudam" quando o Jean desligar a chave `painel_link_antigo`
  (tarefa J-23, #139). Mas os dois mandam o token antigo para a mesma função que passa a recusá-lo. Provei no simulador:
  com a chave desligada, o dono que escreve no WhatsApp recebe "Link de acesso não encontrado.". **Até a correção, não
  desligue a chave.**
- **Dois riscos novos de segurança (P3):** o workflow 10 baixa o áudio de qualquer endereço que venha no pedido e manda
  para a OpenAI **antes** de saber de qual clínica é (N-53; só é explorável enquanto o webhook do Chatwoot estiver no modo
  "observar", J-02b); e o workflow 12 guarda por 7 dias as execuções com erro, que podem ter o token do Reservio da
  clínica já decifrado (N-54).
- **O resto é arrumação de documento e de nota dentro dos workflows** (N-55 a N-59, N-63, N-64) e o que já estava no
  relatório da manhã (N-33, N-34, N-35, N-37, N-45, N-46, N-47, N-50), conferido de novo.

## Como conferi (o que "✅ conferido" quer dizer nesta parte)

**Workflow (cada um dos 34):**
- W1 configurações: guarda execuções? (certas e com erro), workflow de erro;
- W2 cada webhook: como autentica **de verdade** (código e banco), inclusive o modo "observar";
- W3 cada nó que fala com fora: destino, credencial e o que vai no corpo (os 259 corpos foram lidos, ver 2.2);
- W4 a linha do workflow no mapa (`docs/mapa/`): dispara, lê, grava, chama, serviços (por script: tabelas e funções que o
  código usa × o que a linha cita; e lido à mão);
- W5 a categoria de cada aviso no Telegram e o "tipo" que a Central dá a ele (por script, contra a lista do 02);
- W6 os cenários: quantos, quantos conferem algo, se passaram;
- W7 dado pessoal que sai (Telegram, OpenAI, e-mail, Chatwoot) — o confronto com a Política fica na Parte 4;
- W8 as notas (sticky notes) e comentários: dizem o que o código faz hoje?

**O que NÃO refiz linha a linha:** a lógica interna de cada nó Code e de cada consulta SQL (cerca de 30 mil linhas de
workflow e 25 mil de SQL). Ela foi auditada no "pente fino" de 19/10 e nos cruzamentos de 20 a 22/10, e os 532 cenários
com conferência passam hoje. Onde um achado pediu, li o trecho inteiro (indicado no achado).

**SQL (cada um dos 73 arquivos):** S1 roda inteiro num banco novo (o banco-modelo dos cenários é montado com
`instalacao/`, `sql/historico/` e `sql/` em ordem: os 73 passaram); S2 nunca foi editado depois de ir para a `main`
(`git log --first-parent`); S3 sem `BEGIN`/`COMMIT` e sem `CONCURRENTLY`; S4 as duas linhas `SET LOCAL` do `054` em
diante (o `verificar.mjs` confere); S5 cabeçalho com o que é, quem usa e se pode rodar de novo.

**Banco:** as 394 funções da RXSync (fora as 22 do pgcrypto) e as 108 tabelas, lidas do banco-modelo: quem chama cada
função (workflows, scripts, outras funções e gatilhos), se a página `banco.md` cita, e se toda função que um workflow
chama existe (existe: nenhuma falta).

**Segredos:** busca por padrões de chave (OpenAI, Resend, GitHub, Telegram, Asaas, JWT, chave privada, `api_access_token`,
`Bearer`, `password`) em **todo o histórico** de commits dos três repositórios (não só nos arquivos de hoje).

## 1. Testes (seção 6 do pedido): o que passou e o que falhou

| Teste | Onde | Resultado |
|---|---|---|
| `node scripts/verificar.mjs` | sistema | ✅ "Tudo certo (34 workflows)" |
| `node scripts/rodar_cenarios.mjs` (banco-modelo novo) | sistema | ✅ 631 cenários, 532 com resultado esperado, **nenhuma falha** (os 73 SQL aplicaram no banco-modelo) |
| `node scripts/testar_assinaturas.mjs` | sistema | ✅ "Tudo certo: a conferência do 00 funciona sem require, com assinaturas de verdade" |
| `node scripts/testar_publicacao.mjs` | sistema | ✅ "Tudo certo." |
| `scripts/cenarios/10_agenda_regras_teste.sql` (avulso, `psql`) | sistema | ✅ "sql/054: 18 conferências ok" |
| `scripts/cenarios/10_remarcar_teste.sql` (avulso, `psql`) | sistema | ✅ "sql/047: 30 conferências ok" |
| `scripts/cenarios/recursos_antes_depois.mjs` | sistema | ❌ falha: era a prova de uma vez só da DEC-063 (compara com o commit `f52085f`, de antes do `sql/029`); hoje acusa as mudanças feitas de propósito depois (DEC-102, DEC-103…) e para num erro. Não é um defeito do sistema, é um teste velho (N-64) |
| `node scripts/verificar_site.mjs` | site | ✅ "Tudo certo (35 páginas)" |
| `central_acoes.mjs` | site | ✅ 109 ações testadas pela tela |
| `central_assistente.mjs` | site | ✅ 53 conferências |
| `central_conversas`, `central_lembrar`, `central_telas`, `conta_excluir`, `contratar_termos`, `demo_clinica_telas`, `demo_registro`, `painel_agenda_medico`, `painel_equipe`, `painel_fim_contrato`, `painel_importar_agenda`, `painel_link_pagamento`, `painel_pausa_acessos` | site | ✅ todos |
| `painel_entrada.mjs` | site | ⚠️ falhou na 1ª rodada ("Timeout 8000ms" esperando "Marque que leu e aceita", linha 115), com os cenários rodando ao mesmo tempo; passou nas 2 rodadas seguintes, sozinho (N-61) |

`central_csp.mjs`, `central_montar.mjs` e `central_simulado.mjs` não são testes (são peças usadas pelos testes e pelo
`verificar_site.mjs`). O que o GitHub Actions roda de verdade em cada PR (só os dois `verificar`) está no N-37; o que não
tem teste nenhum, no N-50 (workflows) e na Parte 3 (telas e ações).

## 2. Inventário desta parte, com a prova de cobertura

Legenda: ✅ conferido sem achado · ⚠️ conferido, com achado · ❌ não conferido (e por quê).

### 2.1 Os 34 workflows

As colunas "Execuções", "Webhooks" e "Cenários" saem do próprio arquivo; "(padrão: guarda)" quer dizer que o arquivo não
diz nada e vale o padrão do servidor (as com erro ficam 7 dias, J-39 — a conferir pelo Jean, Parte 4).

| Nº | Workflow | Nós | Execuções (certas / com erro) | Webhooks | Relógio ou gatilho | Cenários (com conferência) | Situação | Achados |
|---|---|---|---|---|---|---|---|---|
| 00 | Sistema - Aplicar SQL (GitHub) | 19 | none / (padrão: guarda) | /aplicar-sql | — | 9 (9 conferem) | ✅ | — |
| 01 | Sistema - Alerta de erro | 6 | none / (padrão: guarda) | — | errorTrigger | 5 (2 conferem) | ⚠️ | N-60 |
| 02 | Sistema - Notificações no Telegram | 22 | none / (padrão: guarda) | /notificar (headerAuth:Evolution API), /notificar-github | — | 10 (7 conferem) | ⚠️ | N-55, N-56 |
| 03 | Sistema - Limpeza de dados | 13 | none / (padrão: guarda) | — | scheduleTrigger {field:cronExpression,expression:13 3 * * *} | 4 (4 conferem) | ⚠️ | N-35, N-56 |
| 04 | Sistema - Central do administrador | 32 | none / none | /central | — | 180 (124 conferem) | ⚠️ | N-57, N-58 |
| 05 | Sistema - Coleta da central | 15 | none / (padrão: guarda) | /central-github | scheduleTrigger {field:cronExpression,expression:50 23 * * *}, scheduleTrigger {field:minutes,minutesInterval:10} | 0 (0 conferem) | ⚠️ | N-50, N-55 |
| 06 | Sistema - Assistente da Central | 23 | none / none | — | executeWorkflowTrigger | 8 (8 conferem) | ⚠️ | N-63 |
| 10 | Atendimento - IA de atendimento | 123 | none / (padrão: guarda) | /chatwoot, /acionar-equipe (headerAuth:Evolution API), /avaliacao (headerAuth:Evolution API) | — | 41 (38 conferem) | ⚠️ | N-53, N-47, N-59 |
| 11 | Atendimento - Lembretes e fila de espera | 36 | none / (padrão: guarda) | — | scheduleTrigger {field:minutes,minutesInterval:10} | 4 (4 conferem) | ⚠️ | N-55 |
| 12 | Atendimento - Integração de agenda | 19 | none / (padrão: guarda) | /integracao-agenda | scheduleTrigger {field:minutes,minutesInterval:2} | 10 (10 conferem) | ⚠️ | N-54, N-59 |
| 13 | Atendimento - Assistente do dono | 60 | none / (padrão: guarda) | /assistente-dono, /assistente-dono-acao (headerAuth:Evolution API) | scheduleTrigger {field:minutes,minutesInterval:15} | 11 (10 conferem) | ⚠️ | N-52, N-59 |
| 14 | Atendimento - Relacionamento | 23 | none / (padrão: guarda) | — | scheduleTrigger {field:minutes,minutesInterval:10} | 0 (0 conferem) | ⚠️ | N-50 |
| 20 | Clientes - Cadastro | 18 | none / (padrão: guarda) | /cadastro | — | 6 (6 conferem) | ⚠️ | N-62 |
| 21 | Clientes - Liberar onboarding | 9 | none / (padrão: guarda) | — | scheduleTrigger {field:minutes,minutesInterval:10} | 0 (0 conferem) | ⚠️ | N-50 |
| 22 | Clientes - Receber onboarding | 23 | none / (padrão: guarda) | /onboarding | — | 3 (2 conferem) | ⚠️ | N-55 |
| 23 | Clientes - Conexão e go-live | 67 | none / none | /conectar | scheduleTrigger {field:minutes}, scheduleTrigger {field:minutes,minutesInterval:10} | 14 (14 conferem) | ⚠️ | N-59 |
| 24 | Clientes - Painel do cliente | 87 | none / (padrão: guarda) | /autoedicao | — | 87 (65 conferem) | ⚠️ | N-52, N-55 |
| 25 | Clientes - Controle do teste grátis | 49 | none / (padrão: guarda) | — | scheduleTrigger {field:hours} | 8 (8 conferem) | ⚠️ | N-33, N-55, N-59 |
| 26 | Clientes - API para extensões | 17 | none / (padrão: guarda) | /api | — | 0 (0 conferem) | ⚠️ | N-52, N-50 |
| 27 | Clientes - Avisos de eventos | 12 | none / (padrão: guarda) | /avisos-teste | scheduleTrigger {field:minutes,minutesInterval:1} | 0 (0 conferem) | ⚠️ | N-50 |
| 28 | Clientes - Envio de mensagens | 18 | none / (padrão: guarda) | — | scheduleTrigger {field:minutes,minutesInterval:1} | 0 (0 conferem) | ⚠️ | N-50 |
| 29 | Clientes - Entrada do painel | 15 | none / none | /painel-entrada | — | 60 (60 conferem) | ⚠️ | N-57 |
| 30 | Financeiro - Cobrança Asaas | 67 | none / (padrão: guarda) | /cobrar-agora, /link-pagamento, /asaas (headerAuth:Asaas webhook) | scheduleTrigger {field:minutes,minutesInterval:15} | 15 (11 conferem) | ⚠️ | N-57, N-59 |
| 31 | Financeiro - Gestão de assinantes | 74 | none / (padrão: guarda) | — | scheduleTrigger {field:cronExpression,expression:10 8 * * *}, scheduleTrigger {field:minutes,minutesInterval:15} | 14 (11 conferem) | ⚠️ | N-33, N-55, N-59 |
| 32 | Financeiro - Pagamento das consultas | 33 | none / none | /pagamento-clinica, /asaas-clinica | executeWorkflowTrigger, scheduleTrigger {field:minutes,minutesInterval:15} | 16 (16 conferem) | ⚠️ | N-55 |
| 40 | Site - Mini teste | 31 | none / (padrão: guarda) | /mini-teste-iniciar, /mini-teste-mensagem | — | 3 (3 conferem) | ⚠️ | N-35, N-57 |
| 41 | Site - E-mail e formulário | 28 | none / (padrão: guarda) | /email-recebido, /formulario-site, /formulario-avx | — | 13 (10 conferem) | ⚠️ | N-34, N-59 |
| 42 | Site - Datalog da demo | 19 | none / (padrão: guarda) | /demo-log, /demo-salvar, /demo-log-ver | — | 2 (2 conferem) | ✅ | — |
| 43 | Site - Demonstração por link | 12 | none / none | /demonstracao | — | 18 (18 conferem) | ✅ | — |
| 50 | Marketing - Busca de leads | 9 | none / none | — | scheduleTrigger {field:seconds,secondsInterval:30} | 14 (14 conferem) | ⚠️ | N-59 |
| 51 | Marketing - Disparo | 12 | none / none | — | scheduleTrigger {field:minutes,minutesInterval:2} | 20 (20 conferem) | ✅ | — |
| 52 | Marketing - Respostas e IA | 32 | none / none | /prospeccao-whatsapp, /prospeccao-clique | scheduleTrigger {field:minutes,minutesInterval:15}, executeWorkflowTrigger | 32 (32 conferem) | ✅ | (N-36 é do site) |
| 53 | Marketing - Rotinas e medição | 17 | none / none | — | scheduleTrigger {field:minutes,minutesInterval:15}, scheduleTrigger {field:cronExpression,expression:40 3 * * *}, executeWorkflowTrigger | 13 (13 conferem) | ✅ | — |
| 54 | Marketing - Números de WhatsApp | 30 | none / none | — | executeWorkflowTrigger, scheduleTrigger {field:minutes,minutesInterval:5} | 11 (11 conferem) | ✅ | — |

### 2.2 Os 259 nós que falam com fora (W3)

Cada linha: o nó, o destino, o endereço (as partes que vêm de dados viram `{…}`) e a credencial. O corpo de todos foi lido (os nós "Notificar" levam ao 02 só `{categoria, texto}`; os textos foram conferidos por script contra a lista de tipos do 02). Todos os nós "Notificar" usam a credencial "Evolution API" como senha do `/notificar`: é a #146 (aberta), não repetida linha a linha. Para caber no comentário, o endereço do n8n (`…sslip.io/webhook/…`) aparece abreviado como `n8n/webhook/…`.

<details><summary>Abrir a lista dos 259 nós</summary>

| Nº | Nó | Destino | Endereço | Credencial | Situação | Achado |
|---|---|---|---|---|---|---|
| 00 | Buscar chaves do GitHub | GitHub | `https://token.actions.githubusercontent.com/.well-known/jwks` | — | ✅ | — |
| 00 | Notificar (pedido recusado) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 00 | Notificar (Web Crypto indisponível) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 01 | Bot Sistema | Telegram | chat de avisos | Telegram account | ⚠️ | N-60 |
| 01 | Bot reserva | Telegram | chat de avisos | Telegram account | ⚠️ | N-60 |
| 01 | Avisar por e-mail (falha) | Resend | `https://api.resend.com/emails` | Resend | ⚠️ | N-60 |
| 02 | Bot Vendas, Bot Clientes, Bot Financeiro, Bot Alertas, Bot Suporte, Bot Painel, Bot Sistema, Bot reserva, Bot AVX, Bot reserva (AVX) (10 nós) | Telegram | chat de avisos | Telegram account | ✅ | — |
| 03 | Apagar chat do site | Chatwoot | `(código) https://app.rxsync.com.br/api/v1/accounts/1` | — | ✅ | — |
| 03 | Notificar (limpeza falhou) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 04 | Mandar código no Telegram | Telegram | chat de avisos | Telegram account | ✅ | — |
| 04 | Avisar no Telegram | Telegram | chat de avisos | Telegram account | ✅ | — |
| 04 | Mandar e-mail à clínica | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 04 | Chamar números (54) | sub-workflow | 54 - Marketing - Números de WhatsApp | — | ✅ | — |
| 04 | Chamar simulador (52) | sub-workflow | 52 - Marketing - Respostas e IA | — | ✅ | — |
| 04 | Chamar sugestões (53) | sub-workflow | 53 - Marketing - Rotinas e medição | — | ✅ | — |
| 04 | Chamar assistente (06) | sub-workflow | nome: 06 - Sistema - Assistente da Central | — | ✅ | — |
| 05 | Estado do WhatsApp | Evolution | `https://api.rxsync.com.br/instance/connectionState/{…}` | Evolution API | ✅ | — |
| 05 | Notificar (token errado) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 06 | Perguntar à OpenAI (1) a (4) (4 nós) | OpenAI | `https://api.openai.com/v1/chat/completions` | OpenAI account | ✅ | — |
| 10 | Enviar resposta no Chatwoot; Buscar histórico; Conferir última; Conferir antes de enviar; Reler conversa; Enviar follow-up; Registrar na conversa; Nota interna (avaliação); Nota do documento; Histórico do dono; Responder ao dono; Enviar link de pagamento; Reler antes da retomada (13 nós) | Chatwoot | `https://app.rxsync.com.br/api/v1/accounts/{…}/conversations/{…}/messages` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 10 | Reler conta; Confirmar dono no Chatwoot | Chatwoot | `https://app.rxsync.com.br/api/v1/accounts/{…}/conversations/{…}` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 10 | Prioridade urgente | Chatwoot | `…/conversations/{…}/toggle_priority` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 10 | Modelo OpenAI; Modelo OpenAI (follow-up) | OpenAI | OpenAI (LangChain) | OpenAI account | ✅ | — |
| 10 | Baixar áudio | outro | `{…}` | — | ⚠️ | N-53 |
| 10 | Transcrever áudio | OpenAI | `https://api.openai.com/v1/audio/transcriptions` | OpenAI account | ⚠️ | N-53 |
| 10 | acionar_equipe | n8n (webhook interno) | `n8n/webhook/acionar-equipe` | Evolution API | ✅ | — |
| 10 | Avisar equipe no WhatsApp; Avisar equipe (avaliação) | Evolution | `https://api.rxsync.com.br/message/sendText/{…}` | Evolution API | ✅ | — |
| 10 | Notificar (aviso não chegou); Notificar (franquia) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 10 | registrar_avaliacao | n8n (webhook interno) | `n8n/webhook/avaliacao` | Evolution API | ✅ | — |
| 10 | Baixar documento | outro | `{…}` | — | ⚠️ | N-53 |
| 10 | Ler documento | OpenAI | `https://api.openai.com/v1/chat/completions` | OpenAI account | ⚠️ | N-47 |
| 10 | Perguntar ao assistente do dono | n8n (webhook interno) | `n8n/webhook/assistente-dono` | — | ⚠️ | N-52 |
| 10 | Gerar cobranças no Asaas (32) | sub-workflow | 32 - Financeiro - Pagamento das consultas | — | ✅ | — |
| 10 | Notificar (assinatura do Chatwoot); Notificar (dono não confirmado) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 11 | Enviar lembrete; Avisar vaga repassada; Enviar oferta; Ler conversa (pesquisa); Enviar pesquisa (5 nós) | Chatwoot | `…/accounts/{…}/conversations/{…}/messages` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 11 | Buscar contato; Buscar conversas do contato | Chatwoot | `…/accounts/1/contacts/search?q={…}`, `…/contacts/{…}/conversations` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 11 | Notificar (lembrete não saiu) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 12 | Executar ação; Sincronizar | Reservio | `(código) https://api.reservio.com/v2` | — | ⚠️ | N-54 |
| 12 | Avisar clínica | Evolution | `https://api.rxsync.com.br/message/sendText/{…}` | Evolution API | ✅ | — |
| 12 | Notificar (integração) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 13 | Modelo OpenAI (dono) | OpenAI | OpenAI (LangChain) | OpenAI account | ✅ | — |
| 13 | ver_agenda, ver_grade, ver_resultados, ver_documentos, ver_lista_espera, ver_avaliacoes, ver_assinatura, ver_paciente, Executar no painel (9 nós) | n8n (webhook interno) | `n8n/webhook/autoedicao` | — | ⚠️ | N-52 |
| 13 | criar_consulta, editar_consulta, cancelar_consulta, bloquear_horario, salvar_grade, alterar_informacao, avisar_pacientes (7 nós) | n8n (webhook interno) | `n8n/webhook/assistente-dono-acao` | Evolution API | ⚠️ | N-52 |
| 13 | Mandar recado | Chatwoot | `…/conversations/{…}/messages` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 13 | Enviar briefing | Evolution | `https://api.rxsync.com.br/message/sendText/{…}` | Evolution API | ✅ | — |
| 13 | Notificar (erro do assistente) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 14 | Buscar contato; Buscar conversas do contato; Ler conversa; Enviar aviso (4 nós) | Chatwoot | `…/contacts/search`, `…/contacts/{…}/conversations`, `…/conversations/{…}/messages` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 20 | Enviar comprovante | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 20 | Notificar (cadastro) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 21 | Notificar (link de onboarding) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 21 | Enviar link por e-mail | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 22 | Notificar (onboarding concluído) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 22 | Enviar link de conexão | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 22 | Notificar (link de conexão não enviado) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 23 | Estado (link); Pegar QR; Criar instância; Estado da instância; Buscar instância; Checar conexão real; Estado p/ voltar ao WhatsApp; Estado (vigia) (8 nós) | Evolution | `https://api.rxsync.com.br/instance/…` | Evolution API | ✅ | — |
| 23 | Buscar inboxes; Criar inbox de teste; Ajustar inbox de teste; Conferir inbox de teste (4 nós) | Chatwoot | `https://app.rxsync.com.br/api/v1/accounts/1/inboxes…` | Chatwoot - Admin | ✅ | — |
| 23 | Avisar o cliente; Enviar e-mail de teste | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 23 | Notificar (no ar); Notificar (teste criado); Notificar (conexão) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 24 | Enviar e-mail de recuperação; Enviar e-mail da assinatura | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 24 | Notificar (ajuda com agenda); Notificar (assinatura); Notificar (pedido de assinatura); Notificar (teste quer pagar); Notificar (alteração); Notificar (agenda); Notificar (pacientes) (7 nós) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 24 | Notificar (reenvio sem IP) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 24 | Ler resumo no Chatwoot | Chatwoot | `https://app.rxsync.com.br/api/v2/accounts/1/reports/summary?…` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 24 | Cobranças do cliente; Assinatura no Asaas; Atualizar assinatura no Asaas; Atualizar e-mail no Asaas (4 nós) | Asaas | `{…}/payments`, `{…}/subscriptions/{…}`, `{…}/customers/{…}` | Asaas Sandbox | ✅ | — |
| 24 | Pedir cobrança ao workflow 30 | n8n (webhook interno) | `n8n/webhook/cobrar-agora` | — | ✅ | — |
| 24 | Criar link no Asaas (32) | sub-workflow | 32 - Financeiro - Pagamento das consultas | — | ✅ | — |
| 24 | Buscar contato (equipe); Buscar conversas do contato (equipe); Enviar link (equipe) | Chatwoot | `…/contacts/search`, `…/contacts/{…}/conversations`, `…/messages` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 25 | Enviar aviso; Enviar cobrança; Enviar confirmação; Enviar e-mail do contrato (4 nós) | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 25 | Notificar (aviso); (encerrado); (reativado); (convertido); (aviso de exclusão); (teste parado); (dados apagados); (falha na exclusão); (contrato encerrado) (9 nós) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 25 | Notificar (contrato parado); Notificar (encerramento adiado) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 25 | Apagar instância Evolution | Evolution | `https://api.rxsync.com.br/instance/delete/{…}` | Evolution API | ✅ | — |
| 25 | Apagar inbox WhatsApp; Apagar inbox de teste | Chatwoot | `https://app.rxsync.com.br/api/v1/accounts/1/inboxes/{…}` | Chatwoot - Admin | ⚠️ | N-33 |
| 25 | Cancelar assinatura no Asaas; Cancelar taxa no Asaas; Cobranças da assinatura (3 nós) | Asaas | `{…}/subscriptions/{…}`, `{…}/payments/{…}`, `{…}/payments?subscription={…}` | Asaas Sandbox | ✅ | — |
| 26 | Chamar o painel | n8n (webhook interno) | `n8n/webhook/autoedicao` | — | ⚠️ | N-52 |
| 27 | Enviar aviso | outro (sistema da clínica) | `{…}` | — | ✅ | — |
| 27 | Notificar (aviso de evento não entregue) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 28 | Buscar contato; Buscar conversas do contato | Chatwoot | `…/contacts/search`, `…/contacts/{…}/conversations` | Chatwoot - Bot Assistente RXSync | ✅ | — |
| 28 | Enviar mensagem | Chatwoot | `…/conversations/{…}/messages` | Chatwoot - Admin | ✅ | — |
| 29 | Mandar código por e-mail; Mandar aviso por e-mail | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 29 | Notificar (entrada do painel) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 30 | Procurar cliente; Criar cliente; Criar taxa avulsa; Criar assinatura; Primeira cobrança; Criar taxa; Configurar nota da assinatura; Emitir nota da taxa (8 nós) | Asaas | `{…}/customers`, `{…}/payments`, `{…}/subscriptions…`, `{…}/invoices` | Asaas Sandbox | ✅ | — |
| 30 | Enviar e-mail; Enviar confirmação de pagamento; Enviar reativação (3 nós) | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 30 | Notificar (cobrança criada); (faltam dados); (cobrança incompleta); (pago); (mensalidade); (taxa paga); (atrasado); (não identificado); (nota com erro); (reativado); (valor divergente) (11 nós) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 31 | Cobranças vencidas; Cancelar assinatura no Asaas; Atualizar valor no Asaas; Ler cobranças do Asaas; Pedir ao Asaas (GET/POST/DELETE); Recancelar no Asaas; Ler assinatura no Asaas (9 nós) | Asaas | `{…}/payments?status=OVERDUE…`, `{…}/subscriptions/{…}`, `{…}` | Asaas Sandbox | ✅ | — |
| 31 | Enviar aviso de atraso; Enviar suspensão; Enviar reativação; Enviar cancelamento; Enviar conversas (5 nós) | Resend | `https://api.resend.com/emails` | Resend | ✅ | — |
| 31 | Notificar (aviso de atraso); (suspenso); (reativado); (atraso na implantação); (30 dias); (cancelado); (valor atualizado); (resumo do dia); (dados apagados); (falha na exclusão) (10 nós) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 31 | Notificar (pedido ao Asaas); (recancelamento); (valor não atualizado); (conversas) (4 nós) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 31 | Desconectar WhatsApp; Apagar instância Evolution | Evolution | `https://api.rxsync.com.br/instance/logout/{…}`, `…/delete/{…}` | Evolution API | ✅ | — |
| 31 | Apagar inbox WhatsApp; Apagar inbox de teste | Chatwoot | `…/accounts/1/inboxes/{…}` | Chatwoot - Admin | ⚠️ | N-33 |
| 31 | Montar arquivo das conversas | Chatwoot | `(código) https://app.rxsync.com.br/api/v1/accounts/1` | — | ✅ | — |
| 32 | Falar com o Asaas | Asaas | `(código) https://api.asaas.com/v3 · https://api-sandbox.asaas.com/v3` | — | ✅ | — |
| 32 | Notificar (pago em dobro) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 40 | Notificar (teto do mini teste); (teste começou); (teste terminou) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 40 | OpenAI (mini teste) | OpenAI | `https://api.openai.com/v1/chat/completions` | OpenAI account | ✅ | — |
| 41 | Buscar E-mail Completo | Resend | `https://api.resend.com/emails/receiving/{…}` | Resend | ✅ | — |
| 41 | Notificar (e-mail recebido) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-34 |
| 41 | Notificar (pedido de demonstração); (pedido não gravado); (contato AVX) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 41 | Notificar (assinatura do Resend) | 02 | `n8n/webhook/notificar` | Evolution API | ⚠️ | N-55 |
| 43 | Notificar (demonstração) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |
| 50 | Buscar no Google Maps | SerpAPI | `https://serpapi.com/search.json?engine=google_maps…` | SerpAPI account | ✅ | — |
| 51 | Conferir número no WhatsApp; Enviar mensagem | Evolution | `https://api.rxsync.com.br/chat/whatsappNumbers/{…}`, `…/message/sendText/{…}` | — (token da instância) | ✅ | — |
| 52 | Enviar confirmação; Enviar resposta | Evolution | `https://api.rxsync.com.br/message/sendText/{…}` | — (token da instância) | ✅ | — |
| 52 | Perguntar à OpenAI; Perguntar à OpenAI (simulação) | OpenAI | `https://api.openai.com/v1/chat/completions` | OpenAI account | ✅ | — |
| 53 | Classificar com a IA; Pedir sugestões à OpenAI | OpenAI | `https://api.openai.com/v1/chat/completions` | OpenAI account | ✅ | — |
| 54 | Criar instância; Pegar QR; Situação; Desconectar; Apagar instância; Configurar webhook; Situação (vigia) (7 nós) | Evolution | `https://api.rxsync.com.br/instance/…`, `…/webhook/set/{…}` | Evolution API | ✅ | — |
| 54 | Testar token da instância | Evolution | `https://api.rxsync.com.br/instance/connectionState/{…}` | — (token da instância) | ✅ | — |
| 54 | Notificar (prospecção) | 02 | `n8n/webhook/notificar` | Evolution API | ✅ | — |

</details>

### 2.3 Os 34 webhooks: como autenticam de verdade hoje

| WF | Endereço | Como autentica (código + banco) | Na prática hoje | Situação |
|---|---|---|---|---|
| 00 | `/aplicar-sql` | `deploy_token` conferido no banco + prova OIDC do GitHub (Web Crypto); sem Web Crypto, só o token e aviso diário (DEC-108) | forte, se o Web Crypto existir no servidor (a conferir: o Jean vê se chega "Web Crypto indisponível" no Telegram) | ✅ (#95 aberta: separar os tokens) |
| 02 | `/notificar` | cabeçalho com a credencial "Evolution API" | a chave geral da Evolution é a senha (#146 aberta) | ✅ (#146) |
| 02 | `/notificar-github` | `deploy_token` no banco; errado avisa | igual ao 00 sem OIDC (#95) | ✅ (#95) |
| 04 | `/central` | `x-rxsync-origem` (público, só filtro) + sessão sorteada no banco; entrada com senha + código no Telegram ou lembrança do aparelho; níveis no banco | forte (pontos 1, 8 e 17 do `central.md`, riscos aceitos) | ✅ |
| 05 | `/central-github` | `deploy_token` no banco; errado → 401 e aviso | como o 02 | ✅ (#95) |
| 10 | `/chatwoot` | assinatura HMAC do Chatwoot conferida no banco (`rx_chatwoot_assinatura`) | **modo `observar`** (padrão do `sql/052`): aceita qualquer pedido e só conta; vira `recusar` quando o Jean fizer o J-02b. Sem segredo cadastrado, segue mesmo em `recusar` (com aviso) | ⚠️ N-53 (J-02b na #167) |
| 10 | `/acionar-equipe`, `/avaliacao` | cabeçalho "Evolution API" | #146 | ✅ (#146) |
| 12 | `/integracao-agenda` | sessão do painel ou token do link antigo (`rx_painel_token`) | ok | ✅ |
| 13 | `/assistente-dono` | sessão do painel ou token de 28 letras (`rx_painel_token`) | o canal WhatsApp usa o token: para quando o link antigo for desligado | ⚠️ N-52 |
| 13 | `/assistente-dono-acao` | cabeçalho "Evolution API" | #146 | ✅ (#146) |
| 20 | `/cadastro` | aberto de propósito: `x-rxsync-origem`, campo-armadilha e 15 s de preenchimento; IP e data do aceite pelo servidor | a versão dos Termos vem do navegador | ⚠️ N-62 |
| 22 | `/onboarding` | `token_onboarding` (uso único, 7 dias) | ok | ✅ |
| 23 | `/conectar` | `token_conexao` (7 dias) ou sessão do painel (`rx_conexao_achar`) | ok | ✅ |
| 24 | `/autoedicao` | sessão do painel ou token do link antigo (`rx_painel_token`); papel no banco (`rx_painel_pode`) | o 13 (WhatsApp) e o 26 entram pelo token | ⚠️ N-52 |
| 26 | `/api` | `Authorization: Bearer rx_…` conferida no banco (`rx_api_autorizar`, com trava) | ok; mas o 26 chama o 24 com o token antigo | ⚠️ N-52 |
| 27 | `/avisos-teste` | só aviso da clínica interna, com a assinatura HMAC certa sobre o corpo enviado (`rx_hmac_sha256`) | ok | ✅ |
| 29 | `/painel-entrada` | e-mail + senha + código no e-mail; lembrança do aparelho; limites no banco | ok | ✅ |
| 30 | `/cobrar-agora` | `x-rxsync-origem` + `rx_cobrar_agora_pode` (aceite ou "pagar o teste" há até 15 minutos) | ok (#71 resolvida neste ponto) | ✅ |
| 30 | `/link-pagamento` | `x-rxsync-origem` + `cliente_id` + e-mail do cadastro | quem souber o e-mail e adivinhar o `CLI-` vê o link de pagamento (só o link do Asaas; risco baixo, já anotado no catálogo §C) | ✅ |
| 30 | `/asaas` | cabeçalho com a credencial "Asaas webhook" | ok; avisos repetidos descartados (`asaas_eventos_vistos`) | ✅ |
| 32 | `/pagamento-clinica` | sessão do painel ou token (`rx_painel_token`) | ok | ✅ |
| 32 | `/asaas-clinica?c=` | token da clínica conferido no banco; aviso que não é de link criado aqui é descartado | ok | ✅ |
| 40 | `/mini-teste-iniciar`, `/mini-teste-mensagem` | aberto de propósito, com limites (5 mensagens, 3 por WhatsApp, 8 por IP, 300 por dia) | ok | ✅ |
| 41 | `/email-recebido` | assinatura do Resend (svix) conferida no banco (`rx_resend_assinatura`) | **modo `observar`** até o J-40; o texto inteiro do e-mail vai ao Telegram | ⚠️ N-34 (#71) |
| 41 | `/formulario-site`, `/formulario-avx` | aberto de propósito (cabeçalho público, limites no banco para o da RXSync; o da AVX sem limite por hora, ponto 7 do `site.md`) | ok, riscos anotados | ✅ |
| 42 | `/demo-log`, `/demo-salvar`, `/demo-log-ver` | os dois primeiros abertos (origem do site, limites do `sql/059`); o de leitura só com a `x-demo-chave` | ok (temporário, DEC-050) | ✅ |
| 43 | `/demonstracao` | o código do link (segredo único) + limites por IP e por link | ponto 6 do `site.md` | ✅ |
| 52 | `/prospeccao-whatsapp` | segredo do webhook conferido no banco (cabeçalho `x-rxsync-prospeccao`) | ok | ✅ |
| 52 | `/prospeccao-clique` | aberto, só aceita um código `PX-…` | o código vai ao Google Analytics pelo site | ✅ aqui (N-36 é do site, Parte 3) |

*(continua no próximo comentário)*

---
_Generated by [Claude Code](https://claude.ai/code)_

---

*(Parte 1, continuação 2 de 3)*

### 2.4 Os 73 arquivos SQL (S1 a S5)

| Arquivo | Linhas | O que é (1ª linha do cabeçalho) | Situação | Achado |
|---|---|---|---|---|
| `sql/001_teste_publicacao.sql` | 2 | Teste da publicação automática: não muda nada no banco | ✅ | editado na main logo depois do 1º commit (07/10, teste da publicação; sem efeito) |
| `sql/002_padronizar_funcoes_e_limpar_apostrofos.sql` | 58 | funções de gravação sem "planilha" (rx_tabela_atualizar e rx_tabela_inserir) | ✅ | — |
| `sql/003_limpar_apostrofos_de_novo.sql` | 10 | tira de novo o apóstrofo de CPF, CNPJ, telefone e WhatsApp | ✅ | — |
| `sql/004_indices_tokens.sql` | 9 | índices para achar o cliente pelo token (auditoria #9 e #25) | ✅ | — |
| `sql/005_clinica_teste_interna.sql` | 36 | clínica de teste interna (Projeto 1 — PASSO 0) | ✅ | — |
| `sql/006_liga_desliga_funcoes.sql` | 19 | liga/desliga das funções da assistente (Lote 1A) | ✅ | — |
| `sql/007_pacientes.sql` | 44 | pacientes com número próprio (itens 14 e 16) | ✅ | — |
| `sql/008_reconhecer_e_backfill.sql` | 58 | reconhecer quem volta (15) e 1ª vez/retorno (17) | ✅ | — |
| `sql/009_empilhamento.sql` | 10 | empilhamento de horários (18 a 21) | ✅ | — |
| `sql/010_medicos.sql` | 68 | médicos, tipos de consulta e agenda por médico (22, 23, 25) | ✅ | — |
| `sql/011_grade_medicos_copia.sql` | 14 | cópia da grade da clínica para os médicos sem grade | ✅ | — |
| `sql/012_regras_agenda_medicos.sql` | 53 | regras da agenda por médico num lugar só (25) | ✅ | — |
| `sql/013_tipo_consulta_agendamentos.sql` | 10 | tipo de consulta em cada agendamento (24) | ✅ | — |
| `sql/014_paciente_consultas_painel.sql` | 65 | liga ao paciente as consultas do painel e do assistente do dono | ✅ | — |
| `sql/015_fila_vaga_tipo.sql` | 9 | tipo de consulta da vaga da lista de espera | ✅ | — |
| `sql/016_fila_preferencia_medico.sql` | 10 | preferência de médico na lista de espera | ✅ | — |
| `sql/017_preconsulta.sql` | 58 | pré-consulta (itens 28 a 30) | ✅ | — |
| `sql/018_preconsulta_indice.sql` | 11 | ajustes pequenos nas respostas da pré-consulta | ✅ | — |
| `sql/019_api_extensoes.sql` | 108 | API para extensões, núcleo (33, 34, 36) | ✅ | — |
| `sql/020_relacionamento.sql` | 36 | relacionamento com o paciente (37, 38) | ✅ | — |
| `sql/021_avisos_eventos.sql` | 202 | avisos de eventos (31; Enterprise) | ✅ | — |
| `sql/022_envio_mensagens.sql` | 157 | envio de mensagens pela API (32; Enterprise) | ✅ | — |
| `sql/023_reservio_pacientes.sql` | 107 | consultas do Reservio ligadas ao paciente | ✅ | — |
| `sql/024_avisos_internos_dia.sql` | 14 | aviso interno no máximo 1 vez por dia | ✅ | — |
| `sql/025_demo_datalog.sql` | 230 | datalog da demonstração do cliente Enterprise (Datalog A) | ✅ | — |
| `sql/026_pacientes_cadastro.sql` | 626 | cadastro e importação de pacientes (210 e 211) | ✅ | — |
| `sql/027_central.sql` | 1084 | Central RXSync, parte do banco (DEC-053 a DEC-060) | ✅ | — |
| `sql/028_central_entrada_telegram.sql` | 409 | Central, entrada simplificada (DEC-062) | ✅ | — |
| `sql/029_central_clientes.sql` | 1418 | Central, aba Clientes (DEC-063 a DEC-065) | ✅ | — |
| `sql/030_central_niveis.sql` | 252 | (cabeçalho só com o nome) | ✅ | — |
| `sql/031_prospeccao_base.sql` | 1413 | (cabeçalho só com o nome) | ✅ | — |
| `sql/032_prospeccao_motor.sql` | 1663 | (cabeçalho só com o nome) | ✅ | — |
| `sql/033_prospeccao_custos_inicio.sql` | 17 | (cabeçalho só com o nome) | ✅ | — |
| `sql/034_prospeccao_politica_v10.sql` | 413 | (cabeçalho só com o nome) | ✅ | — |
| `sql/035_prospeccao_ligada.sql` | 301 | (cabeçalho só com o nome) | ✅ | — |
| `sql/036_prospeccao_publicos.sql` | 1863 | (cabeçalho só com o nome) | ✅ | — |
| `sql/037_link_pagamento.sql` | 152 | link de pagamento da consulta (DEC-091) | ✅ | — |
| `sql/038_asaas_clinica.sql` | 461 | Asaas da clínica, um link por consulta (DEC-092) | ✅ | — |
| `sql/039_importar_agenda.sql` | 302 | importação da agenda por planilha (DEC-093) | ✅ | — |
| `sql/040_conexao_prazo.sql` | 588 | link de conexão com prazo (DEC-094) | ✅ | — |
| `sql/041_central_faceid_e_prompt.sql` | 1030 | Face ID da Central (DEC-095) e prompt da prospecção | ✅ | — |
| `sql/042_painel_entrada.sql` | 991 | entrada do painel com e-mail e senha (DEC-097) | ✅ | — |
| `sql/043_prospeccao_sugestoes.sql` | 525 | "Revisar conversas" e "Sugerir melhorias" (DEC-098) | ✅ | — |
| `sql/044_link_pagamento_equipe.sql` | 111 | link de pagamento pela equipe (DEC-099) | ✅ | — |
| `sql/045_lote_issues_cadastro_cobranca_painel.sql` | 80 | lote #72, #71 e #102 | ✅ | — |
| `sql/046_plano_precos_estado.sql` | 143 | lote #75, #79, #83 e #84 | ✅ | — |
| `sql/047_lote_medicos_remarcar_exclusoes.sql` | 210 | lote #77, #85 e #86 | ✅ | — |
| `sql/048_central_lembrar_aparelho.sql` | 418 | "Lembrar este aparelho" (DEC-109) | ✅ | — |
| `sql/049_prospeccao_implantacao_prompt.sql` | 38 | implantação e teste grátis no prompt (DEC-110) | ✅ | — |
| `sql/050_termos_v6_aceite_painel.sql` | 183 | Termos v6 e aceite pelo painel (DEC-113) | ✅ | — |
| `sql/051_pacote_final_conta_equipe_reservio.sql` | 813 | exclusão da conta, equipe, Reservio (DEC-114 a 116) | ✅ | — |
| `sql/052_chatwoot_assinatura_chat_equipe.sql` | 126 | webhook do Chatwoot assinado e chat com a sessão | ✅ | — |
| `sql/053_financeiro_clinica_que_volta.sql` | 265 | Asaas da RXSync e clínica que volta (DEC-120, 121) | ✅ | — |
| `sql/054_ia_agenda_regras.sql` | 167 | IA dos pacientes (DEC-122, 123) | ✅ | — |
| `sql/055_busca_30_segundos.sql` | 314 | busca de leads a cada 30 s (DEC-124) | ✅ | — |
| `sql/056_demonstracoes_por_link.sql` | 862 | demonstrações por link (DEC-125) | ✅ | — |
| `sql/057_demonstracao_politica_v17.sql` | 12 | Política v17 publicada | ✅ | — |
| `sql/058_prospeccao_sair_e_saude.sql` | 783 | SAIR que sempre vale, só saúde | ✅ | — |
| `sql/059_dados_pessoais_e_prazos.sql` | 966 | dados pessoais e prazos (DEC-131, 134, 135) | ⚠️ | N-35 (mini teste fora da rx_limpeza_prazos) |
| `sql/060_clientes_e_painel.sql` | 824 | clientes e painel (DEC-136 a 141) | ✅ | — |
| `sql/061_ia_central_e_metricas.sql` | 820 | IA da Central, Métricas, pausa e envios na ficha | ✅ | — |
| `sql/historico/01_agendamentos.sql` | 35 | agenda das clínicas | ✅ | — |
| `sql/historico/02_grade_horarios.sql` | 15 | dias e horários de atendimento | ✅ | — |
| `sql/historico/03_fila_espera.sql` | 24 | lista de espera | ✅ | — |
| `sql/historico/04_uso_mensagens.sql` | 12 | contador de mensagens por dia | ✅ | — |
| `sql/historico/05_assistente_dono.sql` | 5 | perguntas do dono contadas à parte | ✅ | — |
| `sql/historico/06_documentos_recebidos.sql` | 18 | fotos e PDFs lidos | ✅ | — |
| `sql/historico/07_pesquisa_satisfacao.sql` | 11 | pesquisa de satisfação | ✅ | — |
| `sql/historico/08_mini_teste.sql` | 26 | mini teste do site | ✅ | — |
| `sql/historico/09_integracao_agenda.sql` | 53 | integração com o Reservio e a chave dos tokens | ✅ | — |
| `sql/historico/10_feriados.sql` | 8681 | feriados (5.570 municípios) | ✅ | BEGIN/COMMIT (já anotado: banco.md ponto 8) |
| `sql/historico/11_cadastro_faq_nichos.sql` | 349 | cadastro, faq e nichos | ✅ | — |
| `sql/historico/LEIA-ME.md` | 40 | estrutura do banco até a criação do repositório | ✅ | — |

### 2.5 As 394 funções do banco (fora as 22 do pgcrypto)

✅ = alguém chama (workflow, script, outra função ou gatilho) e o `banco.md` cita (pelo nome ou pelo grupo).

**Com achado (25):**

| Função | Achado |
|---|---|
| `rx_agenda_remarcar`, `rx_cadastro_pausa_limpar`, `rx_central_abrir_sessao`, `rx_central_bloqueado_ate`, `rx_central_cfg`, `rx_central_errou`, `rx_central_funil_dias`, `rx_central_hoje`, `rx_central_msg_codigo`, `rx_central_nav`, `rx_central_pedido_conferir`, `rx_central_quando`, `rx_central_registrar`, `rx_central_resposta_bloqueio`, `rx_central_sessao`, `rx_central_sha`, `rx_central_sorteio`, `rx_publicacao`, `rx_resend_assinatura` (19) | N-59 (sem linha no `banco.md` §9) |
| `rx_central_aparelho_chave`, `rx_central_faceid_desafio`, `rx_central_faceid_falta`, `rx_central_faceid_gastar`, `rx_central_faceid_rp`, `rx_planilha_atualizar`, `rx_planilha_inserir`, `rx_prosp_creditos_mes`, `rx_recursos_cliente` (9) | N-46 (sem uso) |

(`rx_central_reiniciar` e `rx_prosp_migrar_publicos`: sem uso **de propósito**, emergência e migração única → ✅.)

<details><summary>As outras 369 funções, todas ✅</summary>

`demo_codigo`, `demo_gravar_eventos`, `demo_ip_resumo`, `demo_ler`, `demo_limpar`, `demo_salvar`, `demo_texto`, `demo_usuario`, `feriado_nome`, `pascoa`, `rx_aceite_documento_imutavel`, `rx_aceite_imutavel`, `rx_agenda_importacao_desfazer`, `rx_agenda_importacoes`, `rx_agenda_importar`, `rx_agenda_ligar_reserva`, `rx_agenda_pago`, `rx_agenda_regras`, `rx_api_autorizar`, `rx_api_chave_criar`, `rx_api_chave_revogar`, `rx_api_mensagem`, `rx_aplicar_sql`, `rx_asaas_evento_visto`, `rx_asaas_foto_gravar`, `rx_asaas_id_ok`, `rx_asaas_pedido_criar`, `rx_asaas_pedido_resultado`, `rx_asaas_pedidos_pegar`, `rx_aviso_agenda`, `rx_aviso_consulta`, `rx_aviso_destino_definir`, `rx_aviso_destino_desligar`, `rx_aviso_iso`, `rx_aviso_ligado`, `rx_aviso_registrar`, `rx_cadastro_campos_contrato`, `rx_cadastro_novo`, `rx_cadastro_plano_desce`, `rx_central`, `rx_central_aparelhos_desativar`, `rx_central_aparelhos_lista`, `rx_central_aviso_gravar`, `rx_central_campos`, `rx_central_cliente`, `rx_central_codigo_conferir`, `rx_central_conferir_nivel`, `rx_central_conversas_enviar`, `rx_central_demonstracoes`, `rx_central_desfaziveis`, `rx_central_dia`, `rx_central_editar`, `rx_central_email`, `rx_central_envio`, `rx_central_falha_gravar`, `rx_central_ficha_completa`, `rx_central_ficha_sensivel`, `rx_central_foto_dia`, `rx_central_github_gravar`, `rx_central_ia`, `rx_central_ia_acoes`, `rx_central_ia_antes`, `rx_central_ia_chaves`, `rx_central_ia_ferramentas`, `rx_central_ia_fim`, `rx_central_ia_fora`, `rx_central_ia_leituras`, `rx_central_ia_ler`, `rx_central_ia_limite`, `rx_central_ia_limpar`, `rx_central_ia_mascarar`, `rx_central_ia_modelo`, `rx_central_ia_passo`, `rx_central_ia_pegar`, `rx_central_ia_prompt`, `rx_central_ia_propor`, `rx_central_leituras`, `rx_central_lembrar`, `rx_central_limite_campo`, `rx_central_limpar`, `rx_central_linha_tempo`, `rx_central_mascara`, `rx_central_metricas`, `rx_central_niveis`, `rx_central_nivel`, `rx_central_nome`, `rx_central_novo_codigo`, `rx_central_origem_grupo`, `rx_central_pedido_gravar`, `rx_central_pode_limitar`, `rx_central_preparar`, `rx_central_prosp`, `rx_central_prosp_conversas`, `rx_central_prosp_motor`, `rx_central_prosp_prompt`, `rx_central_prosp_publicos`, `rx_central_reiniciar`, `rx_central_retomar`, `rx_central_senha_limite`, `rx_central_senha_recente`, `rx_central_tela_agregados`, `rx_central_tela_avisos`, `rx_central_tela_chaves_api`, `rx_central_tela_cliente`, `rx_central_tela_clientes`, `rx_central_tela_dinheiro`, `rx_central_tela_funil`, `rx_central_tela_funil_completo`, `rx_central_tela_inicio`, `rx_central_tela_registro`, `rx_central_tela_sessoes`, `rx_central_tela_sistema`, `rx_central_tela_uso`, `rx_central_validar`, `rx_central_valor`, `rx_central_valor_mes`, `rx_central_whatsapp_gravar`, `rx_chatwoot_assinatura`, `rx_clinica_apagar`, `rx_cobrar_agora_pode`, `rx_conexao_achar`, `rx_conexao_pedir`, `rx_conexao_prazo`, `rx_conta_exclusao_achar`, `rx_conta_exclusao_caso`, `rx_conta_exclusao_confirmar`, `rx_conta_exclusao_pedir`, `rx_conta_exclusao_ver`, `rx_contrato_parado_encerrar`, `rx_conversas_pegar`, `rx_conversas_resultado`, `rx_data_segura`, `rx_demonstracao_aparelho`, `rx_demonstracao_codigo`, `rx_demonstracao_limpar`, `rx_demonstracao_link`, `rx_demonstracao_mensagem_pronta`, `rx_demonstracao_publico`, `rx_demonstracao_site`, `rx_demonstracao_situacao`, `rx_demonstracao_texto`, `rx_hmac_sha256`, `rx_html`, `rx_importacao_desfazer`, `rx_json_seguro`, `rx_lembrete_falhou`, `rx_limpeza_prazos`, `rx_link_https`, `rx_marcar_conversou`, `rx_marcar_envio`, `rx_medico_agenda`, `rx_mini_teste_criar`, `rx_mini_teste_reservar`, `rx_modo_medicos`, `rx_na_grade`, `rx_nao_contatar`, `rx_novo_paciente_id`, `rx_ocupado`, `rx_paciente_achar_criar`, `rx_paciente_excluir`, `rx_paciente_importar`, `rx_paciente_juntar`, `rx_paciente_painel`, `rx_pagamento_a_enviar`, `rx_pagamento_asaas_ambiente`, `rx_pagamento_asaas_aviso`, `rx_pagamento_asaas_conectar`, `rx_pagamento_asaas_confirmar`, `rx_pagamento_asaas_desativados`, `rx_pagamento_asaas_desconectar`, `rx_pagamento_asaas_erro`, `rx_pagamento_asaas_links`, `rx_pagamento_asaas_painel`, `rx_pagamento_asaas_preparar`, `rx_pagamento_asaas_rotina`, `rx_pagamento_asaas_situacao`, `rx_pagamento_dados`, `rx_pagamento_equipe`, `rx_pagamento_equipe_marcar`, `rx_pagamento_herdar`, `rx_pagamento_link`, `rx_pagamento_mensagem`, `rx_pagamento_reservar`, `rx_painel`, `rx_painel_aberto`, `rx_painel_abrir_sessao`, `rx_painel_acao`, `rx_painel_acao_nivel`, `rx_painel_acessos`, `rx_painel_bloqueado_ate`, `rx_painel_cadastro_gravar`, `rx_painel_campo_norm`, `rx_painel_campos_so_dono`, `rx_painel_codigo_conferir`, `rx_painel_codigo_limite`, `rx_painel_conta_presa`, `rx_painel_dados_exportar`, `rx_painel_dono`, `rx_painel_email`, `rx_painel_envio`, `rx_painel_equipe_convidar`, `rx_painel_equipe_listar`, `rx_painel_equipe_remover`, `rx_painel_equipe_situacao`, `rx_painel_errou`, `rx_painel_lembrar`, `rx_painel_limpar`, `rx_painel_mascarar`, `rx_painel_nome`, `rx_painel_novo_codigo`, `rx_painel_papel`, `rx_painel_pausa`, `rx_painel_pessoa`, `rx_painel_pode`, `rx_painel_preparar`, `rx_painel_reenvio`, `rx_painel_registrar`, `rx_painel_resposta_bloqueio`, `rx_painel_sessao_cliente`, `rx_painel_so_baixar`, `rx_painel_termos`, `rx_painel_token`, `rx_plano`, `rx_plano_enterprise`, `rx_plano_essencial`, `rx_preco_oficial`, `rx_precos`, as 124 `rx_prosp_*` restantes (de `rx_prosp_acoes_motor` a `rx_prosp_webhook_url`, todas chamadas e citadas no `banco.md`/`marketing.md`), `rx_recursos`, `rx_recursos_liberaveis`, `rx_reservar_envio`, `rx_retomada_reservar`, `rx_tabela_atualizar`, `rx_tabela_inserir`, `rx_taxa_implantacao`, `rx_tel_chave`, `rx_tel_conversou_em`, `rx_termos_vigente`, `rx_texto`, `rx_texto_busca`, `rx_token_28`, `rx_ts_ou_nulo`, `rx_valor_dinheiro`, `rx_valor_txt`.

</details>

### 2.6 As 108 tabelas do banco (103 da RXSync + 5 `demo_*`)

Todas estão no `banco.md` §8 e no CLAUDE.md, e **todas** são usadas por algum workflow ou SQL (✅ nas 108):
`aceites_documentos`, `aceites_registro`, `agendamentos`, `api_chaves`, `api_envios`, `api_uso`, `asaas_eventos_vistos`, `asaas_fotos`, `avisos_destinos`, `avisos_internos_dia`, `avisos_saida`, `avisos_teste_recebidos`, `cadastro`, `central_acesso`, `central_aparelhos`, `central_avisos`, `central_config`, `central_desafios`, `central_falhas`, `central_github`, `central_ia_pedidos`, `central_ia_propostas`, `central_lembrancas`, `central_pedidos_asaas`, `central_registro`, `central_sessoes`, `central_whatsapp`, `clinica_ultimo_envio`, `combinados_comerciais`, `conferencias_sql`, `config_segredos`, `conta_exclusoes`, `conversas_envios`, `demo_config`, `demo_dispositivos`, `demo_escopo`, `demo_eventos`, `demo_respostas`, `demonstracao_envios`, `demonstracao_escopo`, `demonstracao_eventos`, `demonstracao_visitas`, `demonstracoes`, `deploy_sql`, `documentos_recebidos`, `estado_workflows`, `faq`, `feriados_config`, `feriados_regras`, `fila_espera`, `funcoes_medico`, `grade_horarios`, `grade_medicos`, `importacoes_agenda`, `importacoes_pacientes`, `indicadores_dia`, `integracoes_agenda`, `integracoes_pagamento`, `medicos`, `mini_teste`, `nichos`, `pacientes`, `pacientes_exclusoes`, `pacientes_juntados`, `pagamentos_consulta`, `pagamentos_reservas`, `painel_aparelhos`, `painel_desafios`, `painel_reenvios`, `painel_registro`, `painel_sessoes`, `painel_usuarios`, `pedidos_demonstracao`, `perguntas_preconsulta`, `precos`, as 28 `prosp_*` (`prosp_abordados`, `prosp_ajustes`, `prosp_anotacoes`, `prosp_anuncios`, `prosp_avisos`, `prosp_buscas`, `prosp_campanhas`, `prosp_classificacoes`, `prosp_conjuntos`, `prosp_contatos`, `prosp_custos`, `prosp_indicadores_dia`, `prosp_leads`, `prosp_mensagens`, `prosp_nao_contatar`, `prosp_numeros`, `prosp_numeros_pedidos`, `prosp_numeros_segredos`, `prosp_prompts`, `prosp_publico_contatos`, `prosp_publicos`, `prosp_regras`, `prosp_regras_disparos`, `prosp_relatorios`, `prosp_simulacoes`, `prosp_sinais`, `prosp_sugestoes_pedidos`, `prosp_versoes`), `recursos_liberados`, `relacionamento_envios`, `respostas_preconsulta`, `tipos_consulta`, `uso_mensagens`.

### 2.7 Scripts, Actions, instalação e arquivos da raiz do `rxsync-sistema`

| Arquivo | O que é | O que conferi | Situação |
|---|---|---|---|
| `scripts/aplicar_sql.mjs` | manda ao 00 os SQL que faltam | lido; rodou na publicação do #187 ("60 arquivo(s) já aplicados nem foram mandados") | ✅ |
| `scripts/backup_n8n.mjs` | cópia diária do n8n para `n8n/` | lido; última cópia 23/10 01:37 (antes da publicação do 06) | ⚠️ N-63 |
| `scripts/central_github.mjs` | dados do GitHub para o 05 | lido; Action verde a cada 3 h | ✅ |
| `scripts/conferir_publicacao.mjs` | trava a cópia se uma publicação falhou | lido | ✅ |
| `scripts/etiquetas.mjs` | aplica `.github/etiquetas.json` | lido (não rodei: mexe nas etiquetas do GitHub) | ✅ |
| `scripts/n8n_00.mjs`, `n8n_api.mjs`, `publicacao.mjs`, `publicar_n8n.mjs` | publicação | lidos; `testar_publicacao.mjs` passou; publicação acha workflow novo pelo nome | ✅ |
| `scripts/rodar_cenarios.mjs`, `simular_workflow.mjs` | simulador | rodados (631 cenários) | ✅ |
| `scripts/testar_assinaturas.mjs`, `testar_publicacao.mjs` | testes | rodados, passaram | ✅ |
| `scripts/verificar.mjs` | conferência do PR | rodado, passou | ✅ |
| `scripts/cenarios/recursos_antes_depois.mjs` | prova da DEC-063 | rodado: falha (teste velho) | ⚠️ N-64 |
| `scripts/cenarios/*.sql` (21) | dados de teste dos cenários | 19 usados pelos cenários; `10_agenda_regras_teste.sql` e `10_remarcar_teste.sql` são testes avulsos (rodados, passaram) e nenhum script os roda | ✅ (entram no N-37) |
| `.github/workflows/conferir.yml` | conferência do PR | só `verificar.mjs` | ⚠️ N-37 |
| `.github/workflows/publicar.yml` | publicação | lido; `permissions: contents: read` e `id-token: write` | ✅ |
| `.github/workflows/backup.yml` | cópia diária | lido; o GitHub atrasa o relógio (22/10 rodou 5 h depois) | ✅ |
| `.github/workflows/central.yml` | dados do GitHub para a Central | lido; verde | ✅ |
| `.github/workflows/etiquetas.yml` | etiquetas | lido | ✅ |
| `.github/etiquetas.json` | lista de etiquetas | lido; bate com as etiquetas usadas nas Issues | ✅ |
| `.github/ISSUE_TEMPLATE/pendencia.md`, `config.yml` | modelo de Issue | lidos | ✅ |
| `.github/pull_request_template.md` | modelo de PR | lido; não tem a seção "Depois do Merge" (os PRs a escrevem dentro de "O que conferir"); fica como está | ✅ |
| `.github/backup-agora` | pedido de cópia | lido; último pedido 23/10 | ✅ |
| `instalacao/preparar_banco.sql` | o que roda uma vez no Adminer | lido; roda no banco-modelo | ✅ |
| `.gitignore` | `node_modules/` | ✅ | ✅ |
| `README.md` | página do repositório | lido inteiro | ⚠️ N-56 (tabela sem o 06 e o 43) |
| `CLAUDE.md` | instruções | lido; a lista de tabelas bate com o banco | ✅ (o resto na Parte 2) |
| `docs/**` (32 arquivos) | documentos | — | na **Parte 2** |

*(continua no próximo comentário)*

---
_Generated by [Claude Code](https://claude.ai/code)_

---

*(Parte 1, continuação 3 de 3)*

### 2.8 Os 653 arquivos de `scripts/cenarios/`

631 cenários (`.json`), 21 arquivos de dados (`.sql`) e 1 script (`.mjs`). Todos os 631 rodaram num banco novo cada
um, e **todos passaram**. Os workflows que não aparecem não têm cenário nenhum: **05, 14, 21, 26, 27 e 28** (N-50).

| WF | Com conferência (passaram) | Sem conferência (⚠️ N-50) |
|---|---|---|
| 00 | 9 | — |
| 01 | 2 | 3: 01_banco_fora, 01_bot_e_banco_fora, 01_falha_no_gatilho |
| 02 | 7 | 3: 02_banco_fora, 02_bot_e_banco_fora, 02_grava_sem_texto |
| 03 | 4 | — |
| 04 | 124 | 56: 04_acao_invalida, 04_banco_fora, 04_cliente_aceite_nao_editavel, 04_cliente_chave_desligada, 04_cliente_editar_assistente, 04_cliente_editar_empresa, 04_cliente_sem_confirmar, 04_cobranca_teste_ativo_contratado, 04_cobranca_teste_clinica, 04_cobranca_teste_definir_nova, 04_cobranca_teste_ja_pagou, 04_cobranca_teste_limpar, 04_cobranca_teste_nome_errado, 04_cobranca_teste_pago_contratado, 04_cobranca_teste_sem_confirmar, 04_cobranca_teste_suspenso_contratado, 04_codigo_cinco_erros, 04_config_niveis, 04_destino_da_pagina_ignorado, 04_entrar_codigo_certo, 04_entrar_codigo_errado, 04_entrar_codigo_vencido, 04_entrar_email_errado, 04_entrar_senha_certa, 04_entrar_senha_errada, 04_franquia_abaixo_5000, 04_ligar_chave, 04_ligar_chave_agregados, 04_ligar_chave_um_toque, 04_limitar_antes_do_prazo, 04_nivel1_sem_confirmar, 04_nivel2_confirmar, 04_nivel2_limitar_franquia, 04_nivel2_sem_confirmar, 04_nivel3_chave_api_nome_certo, 04_nivel3_chave_api_nome_errado, 04_nivel3_nome_errado, 04_nivel3_nome_sem_acento, 04_nivel3_pagina_antiga, 04_plano_trocar, 04_preco_especial_sem_combinado, 04_receber_dinheiro, 04_receber_dinheiro_fora_da_foto, 04_recurso_enterprise_recusado, 04_recurso_liberar, 04_sem_sessao, 04_senha_nova, 04_senha_nova_curta, 04_senha_pedir, 04_senha_pedir_email_errado, 04_senha_pedir_limite, 04_senha_suspensa, 04_suspender_equipe, 04_telegram_fora, 04_teste_estender, 04_teste_estender_31_dias |
| 06 | 8 | — |
| 10 | 38 | 3: 10_empilhamento_medicos, 10_ler_medicos, 10_tipos_consulta |
| 11 | 4 | — |
| 12 | 10 | — |
| 13 | 10 | 1: 13_editar_so_tipo |
| 20 | 6 | — |
| 22 | 2 | 1: 22_token_seguro |
| 23 | 14 | — |
| 24 | 65 | 22: 24_assistente_ver_paciente_busca_nome, 24_assistente_ver_paciente_busca_telefone, 24_assistente_ver_paciente_codigo, 24_assistente_ver_paciente_essencial, 24_paciente_duplicados, 24_paciente_essencial_recusado, 24_paciente_excluir, 24_paciente_excluir_consulta_futura, 24_paciente_importacao_desfazer, 24_paciente_importacoes, 24_paciente_importar_gravar, 24_paciente_importar_lote_grande, 24_paciente_importar_previa, 24_paciente_juntar, 24_paciente_juntar_telefone_diferente, 24_paciente_listar, 24_paciente_nao_contatar_desmarcar_sem_frase, 24_paciente_nao_contatar_marcar, 24_paciente_salvar_duplicado, 24_paciente_salvar_editar, 24_paciente_salvar_novo, 24_paciente_ver |
| 25 | 8 | — |
| 29 | 60 | — |
| 30 | 11 | 4: 30_dinheiro_nome_errado, 30_dinheiro_nome_exato, 30_reativar_motivo, 30_reativar_motivo_vazio |
| 31 | 11 | 3: 31_fila_um_pedido, 31_fila_vazia, 31_reativar_motivo |
| 32 | 16 | — |
| 40 | 3 | — |
| 41 | 10 | 3: 41_banco_fora, 41_grava_pedido, 41_texto_do_aviso |
| 42 | 2 | — |
| 43 | 18 | — |
| 50 | 14 | — |
| 51 | 20 | — |
| 52 | 32 | — |
| 53 | 13 | — |
| 54 | 11 | — |
| **Total** | **532** | **99** |

<details><summary>Nomes dos 532 cenários com conferência que passaram</summary>

**00:** 00_assinatura_falsa, 00_fora_da_main, 00_origem_aceita, 00_outro_repositorio, 00_publicacao_estado, 00_publicacao_gravada, 00_sem_prova, 00_sem_webcrypto, 00_token_errado
**01:** 01_erro_com_simbolos, 01_reserva_com_simbolos
**02:** 02_aviso_perdido, 02_avx, 02_avx_bot_fora, 02_demonstracao_aberta, 02_reserva_com_simbolos, 02_texto_com_simbolos, 02_token_errado
**03:** 03_chat_do_site_180_dias, 03_demonstracoes_prazo, 03_limpeza_falhou_avisa, 03_prazos_equipe_exclusoes
**04:** 04_acao_inventada_recusada, 04_acao_sem_nivel_recusada, 04_assistente_desligado, 04_assistente_falhou, 04_assistente_limite_dia, 04_assistente_limite_minuto, 04_assistente_perguntar, 04_cliente_painel_historico, 04_cliente_pausa_e_envios, 04_config_sinal_de_vida, 04_conversas_enviar, 04_dem_apagar, 04_dem_apagar_nome_errado, 04_dem_criar, 04_dem_criar_incompleto, 04_dem_desativar, 04_dem_edicoes_desligadas, 04_dem_editar, 04_dem_editar_sem_confirmar, 04_dem_ligar, 04_dem_ligar_sem_confirmar, 04_dem_ligar_sem_politica, 04_dem_link, 04_dem_lista, 04_dem_lista_busca, 04_dem_politica_pela_central, 04_dem_reativar_vencido, 04_dem_tela_desligada, 04_dem_ver, 04_dem_visita, 04_funil_origem_prospeccao, 04_lembranca_copia, 04_lembranca_criada, 04_lembranca_desconhecida, 04_lembranca_estado, 04_lembranca_folga, 04_lembranca_retomar_certo, 04_lembranca_retomar_ip_novo, 04_lembranca_sair, 04_lembranca_sair_todos, 04_lembranca_usada, 04_lembranca_vencida, 04_ligar_assistente, 04_ligar_assistente_sem_politica, 04_link_conectar_reenviar, 04_link_conectar_reenviar_antes, 04_link_painel_novo, 04_link_painel_reenviar, 04_metricas, 04_metricas_desligada, 04_nivel3_pede_senha, 04_proposta_confirmar, 04_proposta_descartar, 04_proposta_nivel3_nome_errado, 04_proposta_outra_sessao, 04_proposta_sem_confirmar, 04_proposta_vencida, 04_proposta_ver_nivel3, 04_prosp_anuncio_salvar, 04_prosp_anuncio_sem_sair, 04_prosp_ativar_campanha, 04_prosp_ativar_campanha_sem_nome, 04_prosp_campanha_invalida, 04_prosp_campanha_salvar, 04_prosp_campanha_texto_com_preco, 04_prosp_conjunto_fora_da_janela, 04_prosp_conjunto_pagina_antiga, 04_prosp_conjunto_publico_nivel3, 04_prosp_conjunto_sem_publico, 04_prosp_conversas, 04_prosp_conversas_filtro, 04_prosp_creditos_teto_nivel2, 04_prosp_disparo_desligar_um_toque, 04_prosp_disparo_sem_nome, 04_prosp_disparo_sem_politica, 04_prosp_duplicar_campanha, 04_prosp_motor_aprovar, 04_prosp_motor_assumir, 04_prosp_motor_buscar_agora, 04_prosp_motor_buscar_desligada, 04_prosp_motor_exportar, 04_prosp_motor_inicio, 04_prosp_motor_lead_conversa, 04_prosp_motor_leads, 04_prosp_motor_nao_contatar, 04_prosp_motor_relatorio, 04_prosp_motor_relatorio_hora, 04_prosp_motor_relatorio_publico, 04_prosp_motor_segurado, 04_prosp_numero_apagar, 04_prosp_numero_apagar_nome_errado, 04_prosp_numero_criar, 04_prosp_numero_criar_sem_confirmar, 04_prosp_numero_qr_id_inexistente, 04_prosp_numero_qr_instancia_da_pagina, 04_prosp_numeros_so_prospec, 04_prosp_pausar_um_toque, 04_prosp_politica_pela_central, 04_prosp_prompt_ver, 04_prosp_prompt_ver_rascunho, 04_prosp_publico_arquivar_em_uso, 04_prosp_publico_buscar_de_novo, 04_prosp_publico_duplicar, 04_prosp_publico_fora_da_saude_filtro, 04_prosp_publico_fora_da_saude_lote, 04_prosp_publico_migracao, 04_prosp_publico_por_de_volta_nivel2, 04_prosp_publico_selecionar_todos, 04_prosp_publico_tirar_um_toque, 04_prosp_publicos_lista, 04_prosp_regra_fixa, 04_prosp_regra_pare_acima, 04_prosp_salvar_conjunto_ativo_nivel2, 04_prosp_simular, 04_prosp_simular_ultima_do_assistente, 04_prosp_sugerir, 04_prosp_sugerir_sem_confirmar, 04_prosp_sugerir_travado, 04_prosp_tela_desligada, 04_prosp_trocar_numero_nivel3, 04_prosp_v10_chaves, 04_senha_reconfirmar, 04_senha_reconfirmar_errada, 04_telegram_com_simbolos
**06:** 06_ler_sem_isca, 06_openai_fora, 06_pedido_vencido, 06_propor_chaves_de_fora, 06_propor_limite, 06_propor_sem_isca, 06_quatro_rodadas, 06_resposta_mascarada
**10:** 10_agenda_cancelar_mesmo_numero, 10_agenda_cancelar_outra_conversa, 10_agenda_cancelar_passada, 10_agenda_confirmar_com_inicio, 10_agenda_confirmar_duas, 10_agenda_criar_alem_do_limite, 10_agenda_criar_duracao, 10_agenda_criar_intervalo, 10_agenda_criar_passado, 10_agenda_remarcar_intervalo, 10_agenda_remarcar_outra_conversa, 10_assinatura_banco_falhou, 10_assinatura_certa, 10_assinatura_errada_observar, 10_assinatura_errada_recusar, 10_assinatura_sem_cabecalho, 10_assinatura_sem_segredo, 10_assinatura_vencida, 10_aviso_equipe_nao_saiu, 10_aviso_equipe_saiu, 10_aviso_equipe_urgencia_nao_saiu, 10_dono_confirmado, 10_dono_forjado_observar, 10_dono_forjado_recusar, 10_dono_outro_ddd, 10_faq_da_clinica, 10_link_pagamento_asaas, 10_link_pagamento_essencial, 10_link_pagamento_nao_saiu, 10_link_pagamento_remarcada, 10_link_pagamento_texto, 10_link_pagamento_tipo_e_consultorio, 10_nao_contatar_so_pesquisa, 10_retomada_ainda_sem_resposta, 10_retomada_primeira, 10_retomada_repetida, 10_retomada_respondeu_no_meio, 10_ver_grade_feriado_desligado
**11:** 11_lembrete_importada_desligado, 11_lembrete_primeira_falha, 11_lembrete_terceira_falha, 11_oferta_falhou_proxima
**12:** 12_cancelar_telegram_sem_paciente, 12_painel_sessao, 12_painel_sessao_vencida, 12_reservio_liga_importada, 12_reservio_liga_importada_painel, 12_reservio_ligada_cancela, 12_reservio_sem_par_cria, 12_sincroniza_so_ativa, 12_sincronizar_falha_interna, 12_sincronizar_painel_inativa
**13:** 13_acao_equipe_sessao, 13_acao_whatsapp_token, 13_criar_com_link, 13_criar_sem_link, 13_equipe_chat_sessao, 13_painel_sessao, 13_recado_equipe, 13_recado_registro, 13_resumo_lido_do_banco, 13_resumo_marcado_no_banco
**20:** 20_cadastro_dois_seguidos, 20_cadastro_mesmo_email, 20_checar_email_recusado, 20_f01_plano_mantido, 20_precos_do_banco, 20_volta_dados_apagados
**22:** 22_email_link_falhou, 22_faq_um_aviso
**23:** 23_conexao_conectado_sem_qr, 23_conexao_depois_golive_sem_codigo, 23_conexao_equipe_qr_recusado, 23_conexao_link_no_prazo, 23_conexao_link_vencido, 23_conexao_painel_qr_recusado, 23_conexao_painel_sessao_qr, 23_conexao_painel_sessao_vencida, 23_conexao_painel_testar, 23_conexao_pedido_5h, 23_conexao_testar_token_vencido, 23_conexao_token_trocado, 23_golive_um_email, 23_vigia_estado_no_banco
**24:** 24_abrir_link_depois_da_senha, 24_abrir_sem_nada, 24_abrir_sem_token_conexao, 24_abrir_sessao, 24_abrir_sessao_vencida, 24_agenda_importacao_desfazer, 24_agenda_importacoes, 24_agenda_importar_com_lembrete, 24_agenda_importar_conflito, 24_agenda_importar_gravar, 24_agenda_importar_previa, 24_agenda_listar_nao_pagas, 24_agenda_pago_marcar, 24_agenda_pago_outra_clinica, 24_assinatura_cancelar_pagina_antiga, 24_assistente_equipe_assinatura, 24_assistente_equipe_salvar_email, 24_assistente_equipe_salvar_info, 24_assistente_sessao_vencida, 24_conexao_pedir, 24_conexao_pedir_antes_golive, 24_dono_salvar_contato, 24_equipe_abrir_papel, 24_equipe_agenda_ok, 24_equipe_assinatura_recusada, 24_equipe_gravar_banco_recusa, 24_equipe_gravar_outra_clinica, 24_equipe_salvar_assistente_recusado, 24_equipe_salvar_contato_recusado, 24_equipe_salvar_ok, 24_indicadores_sem_importadas, 24_link_antigo_desligado, 24_link_antigo_ligado, 24_link_equipe_agora_consultorio, 24_link_equipe_agora_conversa, 24_link_equipe_agora_nao_aceito, 24_link_equipe_api_recusa, 24_link_equipe_asaas, 24_link_equipe_criar, 24_link_equipe_desmarcado, 24_link_equipe_duplo, 24_link_equipe_reserva_velha, 24_link_equipe_sem_conversa, 24_link_equipe_texto, 24_medico_paga_consultorio, 24_medico_paga_consultorio_essencial, 24_plano_desce_desliga_gestao, 24_plano_vazio_essencial, 24_reenviar_clinica_no_limite, 24_reenviar_ip_no_limite, 24_reenviar_primeiro, 24_reenviar_sem_ip, 24_registro_acao, 24_registro_lista_fora, 24_salvar_email_invalido, 24_salvar_frase_com_link, 24_salvar_link_pagamento, 24_salvar_link_pagamento_invalido, 24_salvar_telefone_digitos, 24_salvar_valor_padrao, 24_salvar_valor_padrao_invalido, 24_tipo_link_pagamento, 24_tipo_sem_campo_link, 24_tipo_valor, 24_tipo_valor_invalido
**25:** 25_contrato_aviso_23, 25_contrato_conferir_compensando, 25_contrato_conferir_encerra, 25_contrato_conferir_pago, 25_contrato_pagou_parou_15, 25_contrato_pagou_parou_lembrete, 25_faq_exclusao_filtrada, 25_teste_volta_c02
**29:** 29_acao_invalida, 29_acessos_recentes, 29_acessos_recentes_equipe_recusada, 29_entrar_bloqueio_ip, 29_entrar_codigo_errado, 29_entrar_codigo_lembrar, 29_entrar_email_falhou, 29_entrar_manda_codigo, 29_entrar_senha_errada, 29_equipe_convidar, 29_equipe_convidar_limite, 29_equipe_convidar_outra_clinica, 29_equipe_listar, 29_equipe_pela_equipe_recusada, 29_equipe_remover, 29_equipe_senha_pedir, 29_equipe_senha_primeira, 29_equipe_senha_sem_termos, 29_exclusao_confirmar_anual, 29_exclusao_confirmar_duas_vezes, 29_exclusao_confirmar_interna, 29_exclusao_confirmar_mensal, 29_exclusao_confirmar_sem_golive, 29_exclusao_confirmar_teste, 29_exclusao_link_inventado, 29_exclusao_link_vencido, 29_exclusao_pedir, 29_exclusao_pedir_equipe_recusada, 29_exclusao_pedir_limite, 29_exclusao_prova_fica, 29_exclusao_ver_nao_confirma, 29_exportar_agenda, 29_exportar_agenda_pagina2, 29_exportar_equipe_recusada, 29_fim_contrato_equipe_recusada, 29_fim_contrato_exportar, 29_fim_contrato_so_baixar, 29_origem_errada, 29_pausa_antiga_nao_vale, 29_pausar_pela_equipe, 29_retomar_copia, 29_retomar_folga, 29_retomar_gira, 29_retomar_pausa_da_central_recusado, 29_retomar_pausa_do_painel, 29_sair, 29_senha_nova_curta, 29_senha_nova_primeira, 29_senha_nova_sem_termos, 29_senha_nova_v6, 29_senha_pedir_email_desconhecido, 29_senha_pedir_email_duplicado, 29_senha_pedir_link, 29_senha_termos_v5_recusada, 29_termos_aceitar, 29_termos_aceitar_equipe, 29_termos_aceitar_sem_marcar, 29_termos_estado_equipe, 29_termos_estado_pendente, 29_termos_sem_sessao
**30:** 30_asaas_nao_identificado, 30_cobrar_agora_aceite_antigo, 30_cobrar_agora_aceite_recente, 30_cobrar_agora_pagar_teste, 30_cobrar_agora_sem_cabecalho, 30_f04_banco_fora, 30_f04_responde_depois_de_gravar, 30_f08_aviso_repetido, 30_f08_debito_recebido, 30_link_pagamento_email_errado, 30_link_pagamento_pronto
**31:** 31_conversas_enviar, 31_f01_ciclo_diferente, 31_f01_ciclo_esperado, 31_f01_ciclo_igual, 31_f02_cancelar_404, 31_f02_cancelar_falhou, 31_f02_recancelar, 31_f02_recancelou, 31_f03_mesmo_cliente_asaas, 31_f05_asaas_recusa, 31_f06_paginas
**32:** 32_aviso_asaas_fora, 32_aviso_outro_link, 32_aviso_pago, 32_aviso_token_errado, 32_aviso_valor_menor, 32_cobranca_do_10, 32_painel_chave_formato, 32_painel_chave_recusada, 32_painel_conectar, 32_painel_conectar_sem_aceite, 32_painel_desconectar, 32_painel_equipe_recusada, 32_painel_equipe_situacao, 32_painel_situacao, 32_painel_situacao_sessao, 32_rotina
**40:** 40_fim_telegram_sem_dados, 40_inicio_telegram_sem_dados, 40_teto_de_chamadas
**41:** 41_avx_contato, 41_avx_recusa, 41_avx_robo, 41_avx_sem_cabecalho, 41_dentro_do_limite, 41_email_assinatura_certa, 41_email_assinatura_errada_recusar, 41_email_sem_assinatura_observar, 41_limite_avisa_uma_vez, 41_limite_sem_aviso_repetido
**42:** 42_ip_resumido, 42_limite_por_aparelho
**43:** 43_abrir_de_novo, 43_abrir_primeira_vez, 43_banco_fora_alerta, 43_banco_fora_sem_alerta, 43_chave_desligada, 43_codigo_desconhecido, 43_codigo_errado_demais, 43_codigo_formato, 43_conversar, 43_conversar_repetido, 43_desativado, 43_escopo_enviar, 43_eventos_ao_sair, 43_eventos_sem_abrir, 43_origem_errada, 43_telegram_fora, 43_vencido, 43_ver_como_medico
**50:** 50_banco_fora_alerta, 50_banco_fora_alerta_de_novo, 50_banco_fora_ao_gravar, 50_banco_fora_sem_alerta, 50_busca_desligada, 50_busca_falhou, 50_busca_fora_da_saude, 50_busca_orgao_publico, 50_busca_pagina, 50_busca_pagina_cheia, 50_busca_sem_creditos, 50_busca_teto_geral, 50_publico_busca_repetidos, 50_tudo_ligado_chaves_desligadas
**51:** 51_disparo_feriado, 51_disparo_followup, 51_disparo_fora_da_janela, 51_disparo_fora_da_saude, 51_disparo_nao_contatar, 51_disparo_outra_campanha, 51_disparo_sem_politica, 51_disparo_sem_sinal_52, 51_disparo_sem_sinal_53, 51_disparo_sem_whatsapp, 51_disparo_sorteio_e_cliente, 51_disparo_teto_numero, 51_disparo_token_recusado, 51_envio_incerto, 51_lote_pula_incerto, 51_publico_dois_conjuntos, 51_publico_envio_confere, 51_publico_outro_fuso, 51_sorteio_partes_iguais, 51_tudo_ligado_chaves_desligadas
**52:** 52_audio, 52_clique, 52_clique_sem_origem, 52_com_voce_mensagem_nova, 52_desconhecido_e_grupo, 52_entrega_e_leitura, 52_ia_depois_do_sair, 52_ia_desligada, 52_ia_diz_ser_pessoa, 52_ia_fora_do_horario, 52_ia_humano, 52_ia_interesse, 52_ia_mensagem_mais_nova, 52_ia_nega_ser_pessoa, 52_ia_prompt_so_saude, 52_ia_rodada_da_manha, 52_imagem_com_legenda, 52_instancia_de_clinica, 52_mensagem_do_jean, 52_nao_e_sair, 52_numero_caiu, 52_resposta_tudo_ligado_chaves_desligadas, 52_rodada_deixa_sinal, 52_rodada_tudo_ligado_chaves_desligadas, 52_sair, 52_sair_depois_do_prazo, 52_sair_por_frase, 52_segredo_errado, 52_simulacao_diz_ser_pessoa, 52_simulacao_preco_barrada, 52_simulacao_resposta, 52_simulacao_taxa_implantacao
**53:** 53_classificar_conversa, 53_classificar_fora_do_formato, 53_limpar_abordados_13_meses, 53_publico_expira, 53_regra_pare_anuncio, 53_rotina_deixa_sinal, 53_rotina_do_dia, 53_sugestao_fora_do_formato, 53_sugestao_resposta, 53_sugestao_texto_com_preco, 53_sugestao_vencida, 53_tudo_ligado_chaves_desligadas, 53_virou_cliente
**54:** 54_acao_desconhecida, 54_banco_furado_instancia_de_clinica, 54_criar_guarda_token, 54_instancia_de_clinica, 54_pedido_ja_usado, 54_pedido_vencido, 54_qr, 54_token_recusado_401, 54_token_tempo_esgotado, 54_tudo_ligado_chaves_desligadas, 54_vigia

</details>

**Arquivos de dados (21 `.sql`) e o script (`.mjs`):** os 19 de dados usados pelos cenários ✅; `10_agenda_regras_teste.sql` e `10_remarcar_teste.sql` (testes avulsos) ✅ rodados; `recursos_antes_depois.mjs` ⚠️ N-64.

## 3. Achados desta parte

Prioridade: **P1** urgente · **P2** importante · **P3** normal · **P4** arrumação.

### 3.1 Novos

| ID | Prior. | Onde (arquivo e linha / nó) | O que está errado | Prova | Correção proposta | Issue |
|---|---|---|---|---|---|---|
| **N-52** | **P2** | `docs/decisoes.md:3225` (DEC-137); `sql/060_clientes_e_painel.sql:669` (`rx_painel_token`); `n8n/10` nó "Montar pedido do dono"; `n8n/13` nós "Ler cadastros", `ver_*` e "Executar no painel"; `n8n/26` nó "Chamar o painel" | A DEC-137 diz que o 10, o 13 (WhatsApp) e o 26 "leem o token interno no banco e não mudam" quando a chave `painel_link_antigo` for desligada. Não é assim: os três **mandam** o token antigo ao 13 e ao 24, que perguntam à `rx_painel_token`, e ela devolve vazio para todo token com a chave em NAO. Desligar a chave (J-23) derruba o assistente do dono pelo WhatsApp (e as ferramentas dele) e toda a API do Enterprise (26 → 24) | Simulador, workflow 13, "Webhook (assistente)" com o token, banco-modelo + `29_painel_dados.sql`: chave SIM → `ok: true`; chave NAO → `{"ok":false,"resposta":"Link de acesso não encontrado."}`. O cenário `24_link_antigo_desligado` já prova a recusa no 24 | **Até corrigir: não desligar a chave.** Correção decidida pelo Jean (23/10): o 10, o 13 e o 26 chamam o 24 por dentro do n8n (Executar workflow), sem webhook e sem segredo; plano B: código de uso único gerado pelo banco. Cenários do 13 (WhatsApp) e do 26 com a chave NAO; corrigir a DEC-137 e o ponto 7 do `clientes.md` | **#139** |
| **N-53** | P3 | `n8n/10` nós "Detectar áudio", "Baixar áudio", "Transcrever áudio" (e "Baixar documento") | O áudio é baixado do endereço que vem no corpo do pedido (`data_url`), sem conferir o endereço, e vai ao Whisper **antes** de o 10 achar a clínica. Enquanto o webhook do Chatwoot estiver em `observar`, um pedido forjado faz o n8n baixar qualquer endereço (inclusive da rede interna) e gastar OpenAI. O documento também baixa a URL do corpo, mas só depois do cadastro | Ligações do 10: "Mensagem nova do paciente?" → "Detectar áudio" → "Tem áudio?" → "Baixar áudio" → "Transcrever áudio" → … → "Ler cadastro"; `chatwoot_webhook_modo` = `observar` no `sql/052:23` | Aceitar só `data_url` de `https://app.rxsync.com.br/` (no áudio e no documento); cenário com URL de fora. O J-02b segue como tarefa do Jean | J-02b na #167; resto da #91 (fechada) |
| **N-54** | P3 | `n8n/12` (settings sem `saveDataErrorExecution`); nós "Executar ação" e "Sincronizar" | O 12 decifra o token do Reservio e o usa nos nós Code; as execuções com erro ficam guardadas 7 dias, com o token em claro. O 32 já não guarda nem as com erro | settings do 12: `{"saveDataSuccessExecution":"none"}`; do 32: `none / none` | `saveDataErrorExecution: "none"` no 12 e regra no `verificar.mjs` para workflow que lê `chave_integracao` | **#94** |
| **N-55** | P4 | `n8n/02` nó "Resumir aviso (central)" (lista `TIPOS`); `docs/mapa/central.md:284–297` | 14 avisos entram na Central como `outro`: "Web Crypto indisponível" (00), "limpeza falhou" (03), "token errado" (05), "lembrete não saiu" (11), "link de conexão não saiu" (22), "reenvio sem IP" (24), "Contrato sem pagamento NÃO encerrado" e "Contrato parado" (25), "Valor da assinatura NÃO atualizado", recancelamento, pedido ao Asaas e conversas (31), "Consulta paga duas vezes" (32). A tabela "Tipos de aviso" do mapa não tem `deploy_recusado`, `github_recusado` nem `aviso_perdido` | script: o primeiro texto de cada nó "Notificar" × a lista do 02 | Acrescentar os tipos no 02 e no mapa | — (DEC-055) |
| **N-56** | P4 | `docs/mapa/sistema.md:1, 6, 14–17, 61, 83–92, 96–115`; `README.md:10–48` | `sistema.md`: título "00 a 05" (o 06 está na página), linha 6 só cita 04 e 05, o 06 antes do 05 na tabela; "Quem manda em cada categoria" incompleta (vendas sem 43 e 54; clientes sem 29 e 31; financeiro sem 32; alertas sem 00, 03, 05, 11, 24, 41 e o 10; painel sem 29); diagrama "Workflows 10 a 41"; o 03 sem `conversas_envios`, `conta_exclusoes`, `central_lembrancas`, `prosp_simulacoes`, demonstrações e chat do site. `README.md`: sem o **06** e o **43** | script de categorias e leitura | Corrigir as duas páginas | — |
| **N-57** | P4 | `n8n/29` "Leia-me"; `n8n/30` "Nota: Sair do sandbox"; `n8n/40` "Nota: Mini teste"; `n8n/04` "Porteiro" (comentário); `docs/mapa/atendimento.md:163` | O 29 diz "Termos **v5**" (é a v6); o 30 diz "19 nós, em 4 workflows" (são **24**: 24 tem 4, 25 tem 3, 30 tem 8, 31 tem 9); o 40 diz que o Telegram leva "os dados do lead" (desde a DEC-134 leva só especialidade e origem); o Porteiro do 04 diz "chega no próximo PR até o sql/032"; o mapa do 13 diz "memória do workflow" (é no banco) | leitura; contagem por script | Corrigir no próximo PR que mexer em cada workflow (com cópia nova) e o mapa já | — |
| **N-58** | P4 | `docs/mapa/central.md:35–37, 42, 166–167` | A tabela de ações ainda tem `aparelho_desafio` e `aparelho_ativar` (Face ID saiu, DEC-109); a linha do 04 não cita a `rx_central_ia`; o "Redesenho" diz que a página "chega num PR do site" | Porteiro do 04 × mapa, por script | Tirar as duas linhas, pôr `rx_central_ia`, Redesenho no presente | — |
| **N-59** | P4 | tabelas "Lê/Grava" de `sistema.md`, `atendimento.md`, `clientes.md`, `financeiro.md`, `site.md`, `marketing.md`; `docs/mapa/banco.md` §9 | Faltam tabelas que o código usa: 02 (`cadastro`, `demo_escopo`, `prosp_avisos`), 10 (`avisos_internos_dia`, `config_segredos`), 13 (`estado_workflows`, `pacientes`, `painel_registro`), 23 (`estado_workflows`), 25 (`agendamentos`, `medicos`, `pacientes`), 30 (`asaas_eventos_vistos`), 31 (`agendamentos`, `medicos`, `pacientes`, `config_segredos`), 41 (`config_segredos`), 50 (`estado_workflows`). O §9 não tem as 19 funções listadas na 2.5 | script × mapa | Completar | — |
| **N-60** | P3 | `n8n/01` nós "Bot Sistema", "Bot reserva" e "Avisar por e-mail (falha)" | O 01 manda ao Telegram (e por e-mail, se os bots falharem) a **mensagem de erro inteira** do n8n. Erro do Postgres traz o valor que deu conflito (ex.: `Key (telefone)=(55…)`); erro HTTP pode trazer o corpo. O 06 já manda só o tipo | texto do nó: `'\nErro: ' + (execution.error …).message` | Mandar só o tipo/código e o nó (ou mascarar números e e-mails) | parecido com a #158 (fechada) |
| **N-61** | P4 | `rxsync/scripts/painel_entrada.mjs:115` | Espera fixa de 8 s; falhou uma vez com o computador ocupado | 1ª rodada: `Timeout 8000ms exceeded`; 2ª e 3ª: passou | Esperar a resposta do servidor simulado antes de pôr no Actions | entra no N-37 |
| **N-62** | P3 | `n8n/20` nó "Montar linha" (`COLS_FORM` aceita `versao_termos`); `docs/mapa/clientes.md:204` | A contratação grava a versão dos Termos que o navegador mandou. A DEC-142 ("só a v6") vale para o painel e o 32, não para o 20 | `COLS_FORM` do 20 | Gravar `rx_termos_vigente()` (ou recusar outra) e tirar o ponto 1 do `clientes.md` | — |
| **N-63** | P4 | `n8n/06 - Sistema - Assistente da Central.json` (sem `"id"`) | Criado pelo #187; a última cópia `[backup]` é de antes da publicação | arquivo; backup 23/10 01:37, publicação 04:07 | A próxima cópia (ou o `backup-agora` do próximo PR) grava o `id` | — |
| **N-64** | P4 | `scripts/cenarios/recursos_antes_depois.mjs` | Prova de uma vez só da DEC-063; hoje falha e para com erro | rodado no banco-modelo | Mover para fora dos cenários como "histórico" (ou apagar; a prova está na DEC-063) | — |

### 3.2 Do relatório da manhã (N-33 a N-51), conferidos de novo nesta parte

| ID | Prior. | Onde | Situação hoje | Correção | Issue |
|---|---|---|---|---|---|
| **N-33** | **P2** | `n8n/25` e `n8n/31` nós "Apagar inbox WhatsApp" e "Apagar inbox de teste"; `docs/lgpd/operadora.md:43, 141`; `docs/lgpd/promessas.md` (linha 27) | **Confirmado.** Os dois só fazem `DELETE /api/v1/accounts/1/inboxes/{id}`; os contatos (nome e telefone) ficam na conta do Chatwoot. O mesmo no chat do site (03) | Decisão do Jean: o 25 e o 31 apagam os contatos da clínica que sai; para as que já saíram, primeiro só a contagem e só apagar depois do "pode" dele; **nunca** um contato com conversa em outra caixa | (no plano) |
| **N-34** | P2 | `n8n/41` "Montar mensagem" → "Notificar (e-mail recebido)" | **Confirmado.** Vai ao Telegram: de, para, assunto e até 3.500 letras do corpo | Decisão do Jean: aviso curto **só se o Resend mostrar o e-mail inteiro no iPad** (T-2); senão, perguntar a ele antes | **#71** |
| **N-35** | P3 | `sql/059:59` (`rx_mini_teste_criar`) | **Confirmado.** A limpeza do `mini_teste` só roda dentro da criação de um teste novo | `DELETE … mini_teste` na `rx_limpeza_prazos` (sql/062) + cenário do 03; tirar o ponto 3 do `sistema.md` e do `site.md` | (no plano) |
| **N-37** | P3 | `.github/workflows/conferir.yml` (nos dois repositórios) | **Confirmado.** Ficam de fora: os 631 cenários, os 2 testes avulsos de SQL, os testes da publicação e das assinaturas, e os 16 testes de tela | Decisão do Jean: sim. Job com Postgres no sistema e com Playwright no site (com o N-61 antes) | (no plano) |
| **N-45** | P4 | `docs/mapa/sistema.md:137–139` (ponto 6) | **Resolvido na prática:** o #187 só mandou o `061` ("60 arquivo(s) já aplicados") | Tirar o ponto 6 | — |
| **N-46** | P4 | funções sem uso | **Confirmado:** `rx_central_aparelho_chave`, `rx_central_faceid_desafio`, `_falta`, `_gastar`, `_rp`, `rx_planilha_atualizar`, `rx_planilha_inserir`, `rx_prosp_creditos_mes`, `rx_recursos_cliente`. Sem uso de propósito: `rx_central_reiniciar`, `rx_prosp_migrar_publicos` | Marcar no `banco.md` como "sem uso" (não apagar, DEC-015) | — |
| **N-47** | P4 | `n8n/10` nó "Preparar leitura" (`gpt-4o-mini`); `docs/mapa/atendimento.md:49` | **Confirmado.** O resto do 10 e o 13 usam outro modelo; o Whisper é `whisper-1`; o mapa não diz os modelos | Uma frase no mapa e no catálogo | — |
| **N-50** | P3 | workflows 05, 14, 21, 26, 27 e 28 | **Confirmado:** nenhum cenário. E 99 cenários não conferem nada (lista na 2.8) | Cenários para o 14, 26, 27 e 28 (e o 05 e o 21 no que der); `_espera` aos 99 aos poucos | (no plano) |

Os outros do relatório da manhã (N-36, N-38 a N-44, N-48, N-49, N-51) são de documento, do site, dos textos legais ou das
Issues: conferidos nas Partes 2 a 5.

## 4. O que não conferi nesta parte (e por quê)

- **A lógica de cada nó Code e de cada consulta, linha a linha** — já auditada em 19 a 22/10 e coberta pelos cenários
  que passam hoje; reli só os trechos que os achados pediram.
- **O que está no servidor e não no repositório** (sem acesso): se o n8n tem o Web Crypto; o prazo real das execuções
  com erro (J-39); se `chatwoot_webhook_modo` e `resend_webhook_modo` já estão em `recusar`; se os segredos dos webhooks
  foram cadastrados. Viram tarefas do Jean (Parte 4).
- **A #108:** a busca por padrões em todo o histórico não achou um valor real de `api_access_token` com esse nome; a Parte
  5 confirmou pela Issue que o valor antigo está no histórico do workflow 23 (o valor não é repetido em lugar nenhum).
- **`scripts/etiquetas.mjs` e as Actions de cópia e de dados do GitHub:** lidos, não rodados.

---
_Generated by [Claude Code](https://claude.ai/code)_

---

# Auditoria completa da RXSync — Parte 2 de 5: os documentos do `rxsync-sistema`

**Data:** 23/10/2026 · **Base:** `rxsync-sistema` 1d6d585 (a mesma da Parte 1) · **Regra:** só auditoria, nada mudou.
Continua a numeração da Parte 1 (N-52 a N-64). Os novos desta parte começam no **N-65**; os N-40 a N-44 do relatório da
manhã foram conferidos de novo e **corrigidos** (eles estavam incompletos).

## Resumo em linguagem simples

- **O registro de decisões está em ordem:** 147 decisões, sem número repetido nem pulado, o índice bate com os blocos e
  toda decisão substituída está marcada dos dois lados.
- **Mas quatro decisões "vigentes" o código não cumpre por inteiro** (seção 2): a DEC-137 (link antigo do painel, N-52),
  a DEC-143 (Telegram sem dado de paciente: o e-mail recebido e o alerta de erro levam dados, N-34 e N-60) e a DEC-142
  ("só a v6 dos Termos": o cadastro do site ainda grava a versão que o navegador manda, N-62).
- **Os documentos de LGPD são os que mais envelheceram** (N-41): o registro das operações ainda diz que o Resend **não**
  recebe dado de paciente (recebe: o arquivo das conversas no fim do contrato), que o Reservio sincroniza clínica
  suspensa (já não sincroniza), que a exportação das conversas "não existe" (existe), que o chat do site não tem rotina
  (tem) e que o webhook do Chatwoot não tem autenticação (tem). Esse texto é o que se mostraria a uma clínica que pedir
  provas (Anexo II, item 12).
- **O catálogo de funcionalidades tem 20 linhas velhas ou erradas** (N-42), entre elas: a Política "v17" (é a v18), o
  registro do painel "sem tela" (tem tela), a conferência do PR "roda os cenários" (não roda) e a OpenAI sem o
  workflow 06.
- **O resto é contagem e texto velho** (N-43, N-44, N-65).

## Como conferi

| O quê | Como |
|---|---|
| `decisoes.md` (3.487 linhas) | Por script: numeração, índice × blocos (título e situação), "substituída por" × a decisão que substitui, cada DEC citada nos documentos existe. Lidas à mão: as decisões ligadas aos achados da Parte 1 e as DEC-130 a DEC-147. |
| Todos os documentos | Por script: cada `sql/NNN`, `DEC-NNN`, função e tabela citada existe; cada Issue citada como "aberta", "continua", "segue", "falta", "a conferir" × a situação real dela (72 Issues); cada "Política vNN" e "Termos vN" citado como atual; frases "próximo PR", "a conferir", "ainda não existe" (54 achadas, cada uma conferida). |
| `funcionalidades.md` | Lidas **todas** as 310 linhas do catálogo, as 49 comunicações e as listas A a E, com o ícone de cada linha × o código e as Issues. |
| Páginas do mapa | Lidas inteiras: `sistema.md`, `central.md`, `atendimento.md`, `funcionalidades.md`, `README.md`, `site.md` (páginas e workflows), `painel.md` (até "Resultados"), `inventario.md`, `docs/lgpd/*` (menos os dois balanceamentos e o rascunho da v10, que são registros assinados). Nas outras (`banco.md`, `clientes.md`, `financeiro.md`, `marketing.md`, `jornadas.md`, `planos.md`, `central-design.md`, `demonstracao-dados.md`): os "Pontos de atenção" e as tabelas de cada workflow lidos à mão, o resto pelas conferências por script. As listas de ações do mapa × o código: todas as 51 ações do 24 estão no `painel.md`; todas as do 04 estão no `central.md` ou no `marketing.md`. |
| `docs/auditorias/` | Os quatro arquivos são registro histórico (DEC-118: "a auditoria fica como veio"); conferi só o `LEIA-ME.md`. |
| Chaves da Central | Valores padrão lidos do banco-modelo (`central_config`) × o que as páginas dizem. |

## 1. Inventário dos documentos (34 arquivos)

| Arquivo | Linhas | Como conferi | Situação | Achados |
|---|---|---|---|---|
| `README.md` (raiz) | 170 | inteiro | ⚠️ | N-56 (sem o 06 e o 43) |
| `CLAUDE.md` | 34 | inteiro; lista de tabelas × banco (108 = 103 + 5 `demo_*`) e quem chama a Evolution × código | ✅ | — |
| `docs/api.md` | 237 | partes da chave e do destino (N-16 corrigido) | ✅ | — |
| `docs/projeto-1-gestao-inteligente.md` | 102 | preços (999 e 599 batem com `precos`), itens 210 e 211 | ✅ | a numeração é a #107 (Parte 3) |
| `docs/decisoes.md` | 3.487 | ver "Como conferi" | ⚠️ | N-41 (4 frases velhas); seção 2 |
| `docs/inventario.md` | 189 | inteiro | ⚠️ | N-43 |
| `docs/auditorias/LEIA-ME.md` | 16 | inteiro | ⚠️ | N-65 |
| `docs/auditorias/2026-10-19-pente-fino.md`, `-20-`, `-21-`, `-22-cruzamento.md` | 930, 438, 129, 81 | registro histórico; não se edita (DEC-118) | ✅ | — |
| `docs/lgpd/README.md` | 60 | inteiro | ⚠️ | N-41 |
| `docs/lgpd/operadora.md` | 142 | inteiro | ⚠️ | N-41, N-33 |
| `docs/lgpd/controladora.md` | 308 | linhas de prazo, base, medidas e Issues | ⚠️ | N-41 |
| `docs/lgpd/pontos-juridicos.md` | 57 | inteiro | ⚠️ | N-41 |
| `docs/lgpd/promessas.md` | 62 | — | ⚠️ | N-40 (na **Parte 4**, com a Política e os Termos) |
| `docs/lgpd/politica-v10-rascunho.md`, `prospeccao-balanceamento.md`, `demonstracao-balanceamento.md` | 142, 119, 88 | cabeçalhos; registros do que foi publicado e assinado | ✅ | a prospecção hoje é só saúde (DEC-133): o balanceamento descreve o escopo amplo; anotado no N-41 |
| `docs/mapa/README.md` | 144 | inteiro | ⚠️ | N-43, N-44 |
| `docs/mapa/sistema.md` | 176 | inteiro | ⚠️ | N-56, N-45, N-35 |
| `docs/mapa/central.md` | 429 | inteiro | ⚠️ | N-58, N-44, N-55 |
| `docs/mapa/central-design.md` | 184 | situação e seções | ⚠️ | N-44 |
| `docs/mapa/atendimento.md` | 235 | inteiro | ⚠️ | N-57, N-47, N-59 |
| `docs/mapa/clientes.md` | 249 | tabelas e pontos | ⚠️ | N-59, N-62, N-52 |
| `docs/mapa/painel.md` | 314 | até "Resultados" e pontos; 51 ações × 24 | ✅ | — |
| `docs/mapa/financeiro.md` | 197 | tabelas e pontos | ⚠️ | N-59 |
| `docs/mapa/site.md` | 236 | páginas, workflows e pontos | ⚠️ | N-65, N-44, N-35 |
| `docs/mapa/marketing.md` | 426 | pontos e ações (por script) | ✅ | — |
| `docs/mapa/banco.md` | 571 | §8, §9 e gatilhos por script; pontos | ⚠️ | N-59, N-46 |
| `docs/mapa/jornadas.md` | 324 | seções e pontos | ✅ | (a jornada 11 não fala dos contatos do Chatwoot: entra no N-33) |
| `docs/mapa/planos.md` | 155 | inteiro até "O que cada plano soma"; pontos | ⚠️ | N-65 |
| `docs/mapa/demonstracao-dados.md` | 147 | pontos | ⚠️ | N-41 |
| `docs/mapa/funcionalidades.md` | 620 | **todas as linhas** | ⚠️ | N-42 |

## 2. `decisoes.md`: decisões vigentes que o código não cumpre

| Decisão | O que diz | O que o código faz | Achado |
|---|---|---|---|
| **DEC-137** (vigente) | "Os workflows 10, 13 (WhatsApp) e 26 leem o token interno no banco e não mudam" quando a chave `painel_link_antigo` for desligada | eles mandam o token ao 13 e ao 24, que o recusam com a chave desligada (provado no simulador) | **N-52** (P2) |
| **DEC-143** (vigente) | "Telegram: sem dado de paciente nem do mini teste" | o 41 manda o corpo do e-mail recebido (até 3.500 letras) ao Telegram; o 01 manda a mensagem de erro inteira (pode ter telefone, nome) | **N-34**, **N-60** |
| **DEC-142** (vigente) | "Termos: só a v6 é aceita" | vale no painel e no 32; o cadastro do site (20) grava a versão que o navegador mandar | **N-62** |
| **DEC-015** (vigente) | "o banco só acrescenta" | cumpre; mas 9 funções ficam sem uso e sem marca no `banco.md` | **N-46** |

Sem número repetido, sem salto (001 a 147; o próximo livre é a **DEC-148**, como o arquivo diz) e sem substituição
sem marca.

## 3. Pontos de atenção já corrigidos que continuam na lista

| Página e ponto | O que diz | Hoje | Achado |
|---|---|---|---|
| `sistema.md`, ponto 6 | a primeira publicação manda todos os SQL | resolvido na publicação do #187 | N-45 |
| `demonstracao-dados.md`, "Política" | "A Política v17 ainda cita o Quero conversar" | a v18 tirou (N-13, `rxsync` #76) | N-41 |
| `central.md`, linha 35 e `central-design.md:12` | a página nova da Central "chega num PR do site" | está no ar desde outubro | N-44 |
| `site.md:46` | idem, "no próximo PR do site, depois do `sql/030`" | idem | N-44 |
| `funcionalidades.md`, 3.10 | registro do painel "só a RXSync vê, pelo banco" | tem tela (3.62; D2 diz "feito") | N-42 |
| `funcionalidades.md`, C-02 | com o banco fora na assinatura, "a mensagem fica sem resposta" | desde a DEC-142, segue | N-42 |
| `lgpd/README.md`, itens 1, 3 e 4 | datalog sem prazo, #104 aberta, chat sem rotina | 90 dias e na v18; #104 fechada; 180 dias | N-41 |

E o contrário — **problemas reais que não estavam em lista nenhuma** (nem ponto de atenção, nem Issue): N-52, N-53, N-54,
N-60 e N-62 (Parte 1). O N-33 estava só como "a conferir" no `operadora.md`.

## 4. Achados desta parte

| ID | Prior. | Onde (arquivo:linha) | O que está errado | Prova | Correção | Issue |
|---|---|---|---|---|---|---|
| **N-41** | **P3** | `docs/lgpd/operadora.md:21, 47, 104, 120, 137` | O registro das operações (o que se mostra a uma clínica que pede provas) diz: Resend "só dados da clínica, **não de pacientes**" (o 31 manda o arquivo das conversas pelo Resend, DEC-131, e o 41 recebe e-mails); "o webhook de entrada **não tem autenticação** (#91)"; "a sincronização **continua** com clínica suspensa (#68)" (corrigido pela DEC-100); "o cliente vem do token" (hoje a sessão); "a exportação **ainda não existe** (#67)". Falta a operação "envio das conversas no fim do contrato" | código do 31 ("Enviar conversas" com o anexo), sql/052, DEC-100, DEC-131 | Reescrever as linhas e acrescentar a operação (O12): Chatwoot → CSV → Resend → e-mail do cadastro, 12 meses de registro (`conversas_envios`) | (no plano) |
| (N-41, continuação) | P4 | `docs/lgpd/controladora.md:33, 36, 89, 106, 124, 142, 165, 176, 179, 265`; `docs/lgpd/README.md:3–5, 37–48`; `docs/lgpd/pontos-juridicos.md` itens 3, 6, 7, 12, 15 e 17; `docs/decisoes.md:899, 1166, 2551, 3014`; `docs/mapa/demonstracao-dados.md` (ponto "Política") | Textos que citam como abertas as #74, #84, #92, #93, #98, #99, #104 e #67 (todas fechadas) ou descrevem o que já mudou: unpkg e Tailwind fora da lista, bibliotecas sem versão, chat sem rotina, link do painel "fraco e sem validade", memória do 13 "no workflow", datalog "sem Política e sem prazo" (é o resto da #99), "Política v13" como base, base "Política v7 / Termos v3"; nos pontos jurídicos, "não há fluxo de aceite" (#74), GA "carregado ao abrir o site" (hoje só com aceite, DEC-112) e a prospecção "inclusive fora da saúde" (hoje só saúde, DEC-133) | script de Issues citadas × situação; leitura | Atualizar o `docs/lgpd/` para a Política v18 e os Termos v6 (o que mudou, sem reescrever a análise jurídica); nas decisões, só uma nota de situação, sem mexer no texto decidido | (no plano) |
| **N-42** | P4 | `docs/mapa/funcionalidades.md` (linhas citadas) | **1.12** "Versão 2026-10-v17" (é a v18); **1.21** ❌ diz que a Política "promete backup e ambiente de testes" (a v18 não promete); **3.10** 🧩 "só a RXSync vê" (tem tela, 3.62); **4.01** cita "J-02" (é o J-02b); **5.02** não diz que para com o link antigo desligado (N-52); **6.49** "a conferir no banco" (`tela_demonstracoes` = NAO); título da seção 7 "33 no n8n" (34) e "17 relógios" (são 23; o 50, a cada 30 s, não está em 7.15 nem 7.16); **7.32** "Conferir pull request: `verificar.mjs` e os cenários" (só o `verificar.mjs`); "cerca de 343" funções (394); **9.03** Chatwoot sem o 03 (chat do site); **9.05** OpenAI sem o **06**; **9.13** e **9.14** "fora da lista de fornecedores" (a v18 lista); **9.15** "local a confirmar" (#105 confirmou); diagrama "/email-recebido (sem autenticação)"; **C-02** "fica sem resposta" (DEC-142 mudou); faltam as comunicações 06 → OpenAI, 03 → Chatwoot e **31 → Chatwoot → Resend (🟥 conversas)**; "Comparei com a Política v17"; **E2** #179 como P3 (fechada); N-11, N-12, N-14 e N-15 sem "corrigido"; E4 e E5 já são histórico | leitura linha a linha × código e Issues; contagem por script | Corrigir as linhas | (no plano) |
| **N-43** | P4 | `docs/mapa/README.md:18, 21` e tabela "Números"; `docs/inventario.md` ("n8n/: 33", "sql/: 001 a 057", credenciais, segredos) | Contagens: 33 workflows (são **34**), 106 tabelas (são **108**: 103 + 5), "cerca de 360" funções (**394**); `sql/` "001 a 057" (vai até o **061**). No inventário: a credencial "Evolution API" como senha não lista o **03**; a "OpenAI account" não lista o **06**; os segredos do banco não citam `resend_webhook_segredo` e `resend_webhook_modo` (sql/060) | script | Corrigir os números e as listas | (no plano) |
| **N-44** | P4 | `docs/mapa/central.md:35–37`; `docs/mapa/central-design.md:12`; `docs/mapa/README.md` (linha da "Central: sistema de design"); `docs/mapa/site.md:46` | A Central redesenhada aparece como futura ("plano aprovado", "chega no PR do site"). E o `central-design.md`, que diz que "uma mudança de regra entra aqui no mesmo PR", não tem as telas que entraram depois: Análise › Métricas, o painel da IA da Central, Marketing › Demonstrações, ficha › Histórico do painel e "Enviar conversas" | leitura; `git log` do arquivo (última mudança em 16/10) | Passar para o presente e acrescentar as telas novas | (no plano) |
| **N-65** | P4 | `docs/mapa/site.md` (diagrama "termos v5"; linha do `conta-excluir.html` "entra no ar com o PR do site"); `docs/mapa/planos.md` (`liberar_recursos` "desligada"); `docs/auditorias/LEIA-ME.md` (linha de 22/10: "N-18 a N-28") | Diagrama com a v5 (é a v6); a página de exclusão já está no ar; `liberar_recursos` está **SIM** desde o `sql/030`; o cruzamento de 22/10 vai até o **N-32**. Acréscimo (Parte 5): o `atendimento.md` diz que a nota baixa é "abaixo do mínimo" (o código avisa com nota ≤ 6, como os Termos) e o `banco.md` §9 não declara `demo_tema`/`demo_itens` | banco-modelo (`central_config`); leitura | Corrigir as páginas | (no plano) |
| N-56, N-58, N-59 | P4 | ver a Parte 1 | **acréscimo ao N-59:** a lista de gatilhos do `banco.md` (linha 449) não tem `prosp_mensagens_publico` (`rx_prosp_mensagem_publico`), `aceites_documentos_imutavel`, `cadastro_conexao_prazo` (`rx_conexao_prazo`), `rx_cadastro_plano_desce` e `cadastro_pausa_limpar` (`rx_cadastro_pausa_limpar`) | os 10 gatilhos do banco-modelo × `banco.md` | Completar a lista | — |

**#108 confirmada:** o valor antigo do token do Chatwoot continua no histórico do workflow 23 (o valor **não** está
copiado aqui nem em lugar nenhum). Trocar o token no Chatwoot é tarefa do Jean (J-29).

## 5. O que não conferi nesta parte

- Os quatro arquivos de `docs/auditorias/` (registro histórico, não se edita) e os dois testes de balanceamento e o
  rascunho da v10 (registros assinados ou publicados), além dos cabeçalhos.
- Frase a frase de `banco.md` §1–§7, `marketing.md` (fora os pontos e as ações), `clientes.md` (fora as tabelas dos
  workflows e os pontos), `financeiro.md` (idem), `jornadas.md` e `planos.md` depois da tabela inicial, e `painel.md` de
  "Resultados" em diante: conferidos pelas buscas por script (cada função, tabela, SQL, decisão e Issue citada; versões
  da Política e dos Termos) e pelas listas de ações, não lidos linha a linha.
- `docs/lgpd/promessas.md`: na Parte 4.

---
_Generated by [Claude Code](https://claude.ai/code)_

---

# Auditoria completa da RXSync — Parte 3 de 5: o site (`rxsync`) e o repositório do antigo cliente Enterprise

**Data:** 23/10/2026 · **Base:** `rxsync` 8ba566b · repositório do antigo cliente Enterprise b6696cc · **Regra:** só auditoria.
Novos achados desta parte: **N-66 a N-70**; conferidos de novo: N-36, N-39, N-48 e N-51 (do relatório da manhã).

## Resumo em linguagem simples

- **Toda tela chama só o que o servidor aceita.** O painel usa 77 ações e a Central 122; todas existem no servidor. As
  demonstrações usam os 4 tipos que o workflow 43 aceita. Os 18 endereços do n8n que o site chama existem.
- **Os preços batem** em todo lugar: tabela `precos` do banco = `precos_oficiais.json` = página inicial, contratação e
  painel (R$ 299 / R$ 599, anual R$ 269,10 e R$ 539,10 em 12x ou R$ 2.990 e R$ 5.990 à vista, implantação R$ 999). Os
  outros valores em reais do site são exemplos (calculadora, FAQ) ou a demonstração do cliente Enterprise (aberta de
  propósito, #106).
- **O que precisa de atenção:**
  - o **e-mail pessoal do Jean aparece como autor de todos os Merge** feitos pela tela do GitHub, inclusive o de hoje,
    no repositório público (N-66; o inventário diz que ele fica privado — a configuração não está ligada);
  - o código de prospecção `?ref=` ainda vai ao Google Analytics (N-36);
  - **só a Central tem a proteção CSP**; o painel (com dados de pacientes), a contratação (CPF/CNPJ) e as outras não
    (N-39). A página inicial tem 50 `onclick=` no HTML, que precisam sair antes da CSP dela;
  - **as páginas da contratação, do onboarding, da conexão, do teste e a página inicial não têm teste de tela nenhum**,
    e o painel só tem teste de parte das telas (N-70);
  - as frases "os dados são apagados 15 dias depois" (página inicial e painel) ficam incompletas enquanto os contatos do
    Chatwoot não saírem (N-33).
- **Enterprise:** sem segredo e sem dado de paciente; o gerador continua produzindo exatamente o que está publicado no
  site. Falta só o número do próximo item (#107: o próximo livre é o **212**) e o README não cita a pasta da ferramenta.

## Como conferi

| O quê | Como |
|---|---|
| Ações das telas × servidor | Por script: todas as chamadas `chamar`, `agChamar`, `pacChamar`, `entChamar`, `intChamar`, `pagChamar`, `chamarConectar`, `medAcao`, `preAcao`, `assinAcao` e `pausaAgir` do painel contra o Porteiro do 24 e o código do 29, 12, 32 e 23; as `chamar` e `fazer` da Central contra o Porteiro do 04; os `tipo` da demonstração contra o `sql/056`. |
| Endereços do n8n | Cada `webhook/...` de cada página e script × os 34 workflows. |
| Preços | `precos_oficiais.json` × `precos` (`sql/046`, sem outro SQL que mude) × páginas (o `verificar_site.mjs` confere index, contratar e painel) × todos os "R$" do site e dos documentos do Enterprise. |
| Textos | Todas as frases com prazo, número, preço, plano ou promessa da página inicial (61 frases) e todos os textos com prazo do painel, contra o código. Manual, fluxogramas e tutoriais da demonstração: o teste `demo_clinica_telas` confere tutorial × manual × telas (passou) e eu li as frases com prazo e números. |
| Segurança do repositório público | Busca por chaves e tokens em todo o histórico (nada real); e-mails e telefones em todo o histórico (só os de exemplo e o do autor dos commits); comentários com detalhes internos. |
| CSP, scripts de fora, Analytics, `noindex` | Cada uma das 35 páginas `.html`. |
| Enterprise | README, CLAUDE.md, escopo (número mais alto: 209), gerador rodado e comparado byte a byte com o site, histórico inteiro procurando segredos. |

## 1. Páginas e telas

| Página | Chama | CSP | Analytics | Teste de tela | Situação |
|---|---|---|---|---|---|
| `index.html` | 40 (mini teste), 41 (formulário) | não | sim, com aceite; **manda o `?ref=`** | **nenhum** | ⚠️ N-36, N-39, N-70 |
| `contratar.html` | 20, 30 (`/cobrar-agora`, `/link-pagamento`), 52 (`/prospeccao-clique`) | não | sim, com aceite; **manda o `?ref=`** | só o quadro dos Termos (`contratar_termos`) | ⚠️ N-36, N-39, N-70 |
| `onboarding.html` | 22 | não | sim, sem a query (o token não vai) | **nenhum** | ⚠️ N-39, N-70 |
| `conectar.html` | 23 | não | não (só o chat) | **nenhum** | ⚠️ N-39, N-70 |
| `teste.html` | Chatwoot (widget de teste) | não | não | **nenhum** | ⚠️ N-39, N-70 |
| `autoedicao.html` (painel) | 29, 24, 13, 12, 32, 23 | **não** (dados de pacientes) | não | 7 testes (entrada, equipe, fim do contrato, importar agenda, link de pagamento, pausa e acessos, agenda por médico) | ⚠️ N-39, N-70 |
| `conta-excluir.html` | 29 | não | não | `conta_excluir` | ⚠️ N-39 |
| `central/` | 04 | **sim** (hash, conferida) | não | 6 testes (ações, assistente, conversas, lembrar, telas e CSP) | ✅ (`proposta_ver` existe no servidor e a tela não usa: N-68) |
| `demo/clinica/` (5 páginas) | 43 | não | não | `demo_clinica_telas` (170 fotos) | ✅ |
| a demonstração por link do antigo cliente Enterprise (14 páginas) | 42 | não | não | `demo_registro` | ✅ (#106) |
| `privacidade.html`, `termos/` (7) | — | não | não | `verificar_site` (versão) | Parte 4 |

**Telas e ações sem teste nenhum (N-70):** no painel, Pacientes (lista, ficha, juntar, excluir, importar — a importação
é o teste à mão da #87), Plano e pagamento (`assinatura_*`), o chat do assistente de gestão, a integração com o
Reservio, o Asaas da clínica, Resultados e Avaliações; e as páginas acima marcadas "nenhum". A Central tem as 109 ações
testadas pela tela.

## 2. Textos (manuais, tutoriais, FAQ, ajuda)

Conferidos contra o código, sem divergência: os 7 dias do teste contados do go-live; implantação de R$ 999 só no mensal
e paga só se continuar; anual de 12 meses; 7 dias para desistir; 30 dias de aviso no mensal; silêncio da IA de 2 horas
por padrão; lembretes (48 h, véspera, manhã às 8h, 3, 2 e 1 hora; padrão 24 e 2; até 5); desfazer importação em 7 dias;
senha de 10 caracteres; até 3 pessoas na equipe; link de exclusão de 24 horas; informações extras de 500 e 2.000
letras; "Só as não pagas" dos últimos 180 dias; demonstração apagada 180 dias depois do último acesso.

**Com ressalva:** "os dados são apagados 15 dias depois do fim do contrato ou do teste" (página inicial, seção
"Segurança", e painel, no cancelamento e no fim do teste) — vale para o banco, a Evolution e as caixas do Chatwoot,
**não** para os contatos do Chatwoot (N-33). A afirmação sobre a Resolução CFM nº 2.454/2026 ("em vigor desde agosto de
2026") é fato de fora: não conferi (é a #150).

## 3. Preços

| Onde | Essencial | Gestão | Anual 12x | Anual à vista | Implantação | Situação |
|---|---|---|---|---|---|---|
| Tabela `precos` (`sql/046`; nenhum SQL depois muda) | 299 | 599 | 269,10 / 539,10 | 2.990,00 / 5.990,00 | 999 | ✅ |
| `scripts/precos_oficiais.json` | 299 | 599 | 269,10 / 539,10 | 2.990,00 / 5.990,00 | 999 | ✅ |
| `index.html`, `contratar.html`, `autoedicao.html` (`verificar_site.mjs`) | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| `rxsync-sistema/docs/projeto-1-gestao-inteligente.md` | — | 599 | — | — | 999 | ✅ |
| Documentos do Enterprise (`escopo.md`, `proposta.md`) | — | 599 (Projeto 1) | — | — | 999 | ✅ (os outros valores são do projeto sob medida) |
| a demonstração por link do antigo cliente Enterprise | — | — | — | — | — | preços do projeto do cliente Enterprise, abertos de propósito (#106, decisão de 14/10) |

## 4. repositório do antigo cliente Enterprise (30 arquivos)

| Arquivo | O que conferi | Situação | Achado |
|---|---|---|---|
| `README.md` | inteiro | ⚠️ | N-69 (diz "guarda só o escopo"; não cita `ferramentas/` nem `docs/capturas/`) |
| `CLAUDE.md` | inteiro | ⚠️ | N-69 ("próximo livre: 210"; 210 e 211 já são do Projeto 1) |
| `docs/escopo.md` | numeração (1 a 209, sem o 27) e preços pelo gerador | ✅ | — |
| `docs/decisoes.md`, `docs/proposta.md`, `docs/pacotes-sugeridos.md`, `docs/perguntas.md` | preços e números de item pelo gerador; busca de segredos | ✅ | — |
| `docs/interno/estrategia.md` | não vai a lugar nenhum (o gerador nunca lê) | ✅ | — |
| `docs/capturas/2026-10-16-visual-ag/` (20 imagens e o `LEIA-ME.md`) | `LEIA-ME.md` lido; imagens com dados de exemplo (não abri as 20 uma a uma) | ✅ | — |
| `ferramentas/gerar_dados_demo.mjs` | rodado: `dados.js` e `precos.js` saem idênticos aos do site (208 itens, 39 lotes, R$ 108.000) | ✅ | — |

O escopo diz que o Enterprise terá n8n próprio com workflows na faixa 50–59; no n8n da RXSync essa faixa é o Marketing
(DEC-069). Como são n8n separados, não há conflito hoje; anotado para quando o código do Enterprise começar.

## 5. Achados desta parte

| ID | Prior. | Onde | O que está errado | Prova | Correção | Issue |
|---|---|---|---|---|---|---|
| **N-66** | P3 | histórico dos repositórios `rxsync` (público) e `rxsync-sistema` | O e-mail pessoal do Jean é o autor de todos os Merge feitos pela tela do GitHub, inclusive os de 22 e 23/10, e aparece em 253 commits do repositório público. O `inventario.md` diz que ele "deixa o e-mail privado nas configurações do GitHub" — na prática não está valendo | `git log --format=%ae` (os de hoje) | Tarefa do Jean (T-3): GitHub › Settings › Emails › ligar "Keep my email addresses private" e "Block command line pushes that expose my email". Os commits antigos continuam com o e-mail (reescrever o histórico de um repositório público não é recomendado) | T-3 na #167 |
| **N-36** | P3 | `index.html:44` e `contratar.html:217` (`consentimento.js` sem `data-ga-sem-query`) | Com o aceite de cookies, o Google Analytics recebe o endereço inteiro, com o `?ref=PX-…` do lead da prospecção | `assets/consentimento.js` (`page_location` só sem query com o atributo) | Tirar o `ref` do que vai ao GA (um atributo que tira só o `ref`, para não perder `plano` e `ciclo` na contratação). O registro do clique e a chave `rx_ref` vão para a Política v19 (Parte 4) | (no plano) |
| **N-39** | P3 | 34 das 35 páginas (só a Central tem) | Sem `Content-Security-Policy`. As que mais importam: `autoedicao.html` (pacientes), `contratar.html` (CPF/CNPJ), `onboarding.html`, `conectar.html`, `conta-excluir.html`. A `index.html` tem 50 `onclick=` no HTML (precisam virar `addEventListener` antes da CSP com hash) | tabela da seção 1 | Decisão do Jean: sim, uma página por vez (começar pelo painel), no molde da Central, com a conferência no `verificar_site.mjs` | (no plano) |
| **N-48** | P4 | `rxsync/README.md` (tabela "Páginas") | Faltam `central/`, `conta-excluir.html`, `demo/` e `scripts/` | leitura | Acrescentar só o nome e a função (público: nada interno) | (no plano) |
| **N-51** | P4 | comentários do código público (215 menções a DEC-, 63 ao `rxsync-sistema`, N-05 no painel, "Safari" no teste) e textos de PR | O CLAUDE.md do site pede nada interno no README e no CLAUDE.md; nos outros arquivos, os comentários citam decisões, achados (N-05) e riscos. Nenhum segredo; o risco é dar o mapa do sistema a quem lê | `git grep` | Regra para os PRs do site: texto curto e detalhes no PR do sistema; comentários sem número de achado nem risco aberto | (no plano) |
| **N-67** | P4 | `sitemap.xml` | `lastmod` da Política em 20/10/2026 (a v18 é de 22/10) | leitura | Atualizar a data no próximo PR do site | (no plano) |
| **N-68** | P4 | Porteiro do 04 (`proposta_ver`) × `central/fonte/10_assistente.js` | Ação aceita pelo servidor e nunca chamada pela tela | script de ações | Deixar (útil para um "ver proposta" futuro) ou tirar do Porteiro no próximo PR do 04; registrar a escolha | (no plano) |
| **N-69** | P4 | `repositório do antigo cliente Enterprise/CLAUDE.md:6` e `README.md` | "Próximo livre: 210", mas 210 e 211 são do Projeto 1; o README diz que o repositório "guarda só o escopo" e não cita `ferramentas/` nem `docs/capturas/` | `docs/escopo.md` (maior número: 209) + Projeto 1 (210 e 211) | Próximo livre **212** no CLAUDE.md e no histórico de `docs/decisoes.md`; README com as duas pastas | **#107** |
| **N-70** | P3 | `rxsync/scripts/` | Páginas e telas sem teste: `index.html` (mini teste, formulário, cookies), `onboarding.html`, `conectar.html`, `teste.html`, a contratação inteira (só o quadro dos Termos é testado) e, no painel, Pacientes, Plano e pagamento, chat do assistente, Reservio, Asaas da clínica, Resultados e Avaliações | lista dos 16 testes × telas | Um teste por página/tela no molde do `central_simulado.mjs`, aos poucos (começar pela contratação e pelo painel › Pacientes), e entrar no job do Playwright (N-37) | (no plano) |

**Contagem de páginas:** são 35 arquivos `.html`: 8 na raiz (`index`, `contratar`, `onboarding`, `conectar`, `teste`,
`autoedicao`, `conta-excluir`, `privacidade`), 6 versões dos Termos, 2 da Central (`central/index.html` e a peça de
montagem `central/fonte/pagina.html`), 5 da demonstração por link e 14 da demonstração do cliente Enterprise. O
`docs/mapa/README.md` diz "13 páginas": entra no N-43.

## 6. O que não conferi nesta parte

- O conteúdo de `assets/css/`, `assets/fontes/`, `assets/municipios/`, as imagens e as bibliotecas minificadas
  (`assets/vendor/`): só a existência e os links (pelo `verificar_site.mjs`) e as versões fixas.
- As 20 imagens de `docs/capturas/` do Enterprise, uma a uma.
- Cada frase dos manuais da demonstração do cliente Enterprise (a demonstração por link do antigo cliente Enterprise): é um projeto sob medida, mantido
  pelo Enterprise; conferi endpoints, segredos e preços.
- A `privacidade.html` e os `termos/`: ficam na Parte 4.

## 7. Inventário dos 201 arquivos do `rxsync`

Contagem: 182 ✅ · 12 ⚠️ · 7 ❌ (a Política e as 6 versões dos Termos, que ficam para a Parte 4). Arquivos com o mesmo
tratamento estão agrupados numa linha só.

<details><summary>Abrir a lista dos 201 arquivos</summary>

| Arquivo(s) | O que é | O que conferi | Situação | Achado |
|---|---|---|---|---|
| `.github/pull_request_template.md`, `.gitignore`, `CLAUDE.md`, `CNAME`, `SECURITY.md`, `robots.txt` (6) | raiz e modelo de PR | lidos | ✅ | — |
| `.github/workflows/conferir.yml` | conferência do PR | só `verificar_site` | ⚠️ | N-37 |
| `README.md` | README público | lido | ⚠️ | N-48 |
| `assets/consentimento.js` | aviso de cookies e chat | lido inteiro | ⚠️ | N-36 |
| `assets/css/conectar.css`, `contratar.css`, `onboarding.css`, `privacidade.css`, `termos-2026-10-v1.css`, `-v2.css`, `-v3.css` (7) | estilos | links pelo `verificar_site`; conteúdo não lido | ✅ | — |
| `assets/fontes/OFL-figtree.txt`, `OFL-inter.txt`, `fontes.css`, `figtree-400/500/600/700/800.woff2`, `inter-300/400/500/600/700/800.woff2` (14) | fontes no próprio site | links; conteúdo não lido | ✅ | — |
| `assets/favicon-rxsync.png.PNG`, `assets/logo-rxsync.png`, `assets/og-rxsync.png` (3) | imagens | links | ✅ | — |
| `assets/municipios/AC.json` … `TO.json` (27 UFs) | municípios (feriados) | links; conteúdo não lido | ✅ | — |
| `assets/vendor/chart-4.4.1.umd.js`, `chart-LICENSE.txt`, `lucide-0.468.0.min.js`, `lucide-LICENSE.txt` (4) | bibliotecas no próprio site e licenças | versão fixa, sem CDN | ✅ | — |
| `autoedicao.html` | painel da clínica | 77 ações × servidor (todas existem); textos com prazos; 7 testes | ⚠️ | N-39, N-70 |
| `central/fonte/01_base.js`, `02_entrada.js`, `03_casca.js`, `04_hoje.js`, `05_clientes.js`, `06_telas.js`, `07_admin.js`, `08_prospeccao.js`, `09_demonstracoes.js`, `10_assistente.js`, `99_inicio.js`, `estilo.css`, `estilo_assistente.css`, `estilo_demonstracoes.css`, `estilo_prospeccao.css`, `pagina.html` (16) | fonte da Central | ações × servidor; testes `central_*` | ✅ | — |
| `central/fontes/OFL.txt`, `figtree-400/600/700/800.woff2`, `central/manifest.webmanifest` (6) | Central: manifesto e fontes | — | ✅ | — |
| `central/index.html` | Central (montada de `central/fonte`) | montagem e CSP conferidas; 122 ações × Porteiro do 04 | ✅ | — |
| `conectar.html` | conexão do WhatsApp | endpoint; sem GA | ⚠️ | N-39, N-70 |
| `conta-excluir.html` | confirmar a exclusão da conta | endpoint; teste `conta_excluir` | ⚠️ | N-39 |
| `contratar.html` | contratação e teste grátis | endpoints; preços; termos (`contratar_termos`); GA com a query | ⚠️ | N-36, N-39 |
| `demo/clinica/` — `app/app.css`, `app/app.js`, `app/index.html`, `central/central.css`, `central/central.js`, `central/index.html`, `comum/dados.js`, `comum/demo.css`, `comum/demo.js`, `comum/fluxos.js`, `comum/ia.js`, `comum/icones.js`, `comum/manual.js`, `comum/previa.png`, `comum/produto.js`, `comum/tutorial.js`, `entrada.css`, `entrada.js`, `escopo/escopo.css`, `escopo/escopo.js`, `escopo/index.html`, `escopo/itens.js`, `index.html`, `manual/index.html`, `manual/manual.css`, `manual/pagina.js` (26) | demonstração por link | 4 tipos × 43; manual, tutorial e telas (`demo_clinica_telas`); prazo de 180 dias no texto | ✅ | — |
| a demonstração por link do antigo cliente Enterprise — `app/app.css`, `app/app.js`, `app/clean/index.html`, `app/couro/index.html`, `app/cyber/index.html`, `app/index.html`, `app/manifest.json`, `app/telas-dia.js`, `app/telas-evolucao.js`, `app/telas-mais.js`, `app/telas-registros.js`, `comum/comum.js`, `comum/ds.css`, `comum/ilustracoes.js`, `comum/marca/` (7 imagens), `datalog/datalog.css`, `datalog/datalog.js`, `datalog/index.html`, `escopo/calculo.js`, `escopo/escopo.css`, `escopo/escopo.js`, `escopo/index.html`, `escopo/resumo/index.html`, `escopo/resumo/resumo.css`, `escopo/resumo/resumo.js`, `escopo/telas.js`, `fluxo/fluxo.css`, `fluxo/fluxo.js`, `fluxo/index.html`, `index.html`, `painel/centrais.js`, `painel/clean/index.html`, `painel/couro/index.html`, `painel/crm.js`, `painel/cyber/index.html`, `painel/equipe.js`, `painel/erp.js`, `painel/funcoes.js`, `painel/index.html`, `painel/painel.css`, `painel/painel.js`, `questionario/index.html`, `questionario/questionario.css`, `questionario/questionario.js` (50) | demonstração do cliente Enterprise | endpoints do 42; chave do datalog só digitada; `demo_registro`; preços e escopo públicos por decisão | ✅ | #106 |
| `demonstração por link do antigo cliente Enterprise/escopo/dados.js`, `escopo/precos.js` (2) | escopo do cliente Enterprise (gerado) | gerador do Enterprise refeito: idêntico | ✅ | #106 |
| `index.html` | página inicial | textos com números e preços; endpoints e preços; GA com a query | ⚠️ | N-36, N-39, N-70 |
| `onboarding.html` | formulário de implantação | endpoint; GA sem a query | ⚠️ | N-39, N-70 |
| `privacidade.html` | Política v18 | Parte 4 | ❌ | Parte 4 |
| `scripts/central_acoes.mjs`, `central_assistente.mjs`, `central_conversas.mjs`, `central_csp.mjs`, `central_lembrar.mjs`, `central_montar.mjs`, `central_simulado.mjs`, `central_telas.mjs`, `conta_excluir.mjs`, `contratar_termos.mjs`, `demo_clinica_telas.mjs`, `demo_registro.mjs`, `painel_agenda_medico.mjs`, `painel_equipe.mjs`, `painel_fim_contrato.mjs`, `painel_importar_agenda.mjs`, `painel_link_pagamento.mjs`, `painel_pausa_acessos.mjs`, `verificar_site.mjs` (19) | testes e peças dos testes | rodados (ou usados pelos testes) | ✅ | — |
| `scripts/painel_entrada.mjs` | teste | rodado | ⚠️ | N-61 |
| `scripts/precos_oficiais.json` | cópia dos preços | = tabela `precos` (sql/046) | ✅ | — |
| `sitemap.xml` | sitemap | lido | ⚠️ | N-67 |
| `termos/2026-10-v1.html` … `v6.html` (6) | Termos (versões imutáveis) | v6: Parte 4; v1 a v5: registro, não mudam | ❌ | Parte 4 (v6) |
| `teste.html` | chat de teste da clínica | widget do Chatwoot pelo token do endereço | ⚠️ | N-39, N-70 |

</details>

---
_Generated by [Claude Code](https://claude.ai/code)_

---

# Auditoria completa da RXSync — Parte 4 de 5: Política v18 e Termos v6 × código

**Data:** 23/10/2026 · **Base:** `rxsync` 8ba566b (`privacidade.html` v18, vigente desde 23/10/2026; `termos/2026-10-v6.html`)
e `rxsync-sistema` 1d6d585 · **Regra:** só auditoria. Novos achados: **N-71 e N-72**; corrigidos: N-38 e N-40.

## Resumo em linguagem simples

- **A grande maioria das promessas tem trava no código e passa nos testes**: prazos de guarda, prospecção (3 mensagens,
  2 dias úteis, segunda a sexta, 8h às 18h, 60 dias, só saúde, nunca clientes nem quem pediu demonstração), painel
  (senha de 10, código de 10 minutos, sessão de 8 h / 2 h, aparelho de 90 / 30 dias, e-mail a cada acesso novo), IA da
  Central (o "nunca"), Asaas da clínica, suspensão por atraso, teste grátis, pesquisa (aviso só nas notas de 0 a 6).
- **Quatro promessas o código não cumpre por inteiro hoje:**
  1. "eliminação dos dados 15 dias depois" — os **contatos do Chatwoot** (nome e telefone dos pacientes, e os do chat do
     site) ficam (N-33);
  2. "Telegram sem dados de pacientes, salvo o aviso de urgência" — o **e-mail recebido** vai inteiro ao Telegram (N-34)
     e o **alerta de erro** leva a mensagem crua (N-60);
  3. "teste ao vivo apagado em 90 dias automaticamente" — só quando chega outro teste (N-35);
  4. "cadastro guardado em regra 5 anos depois do contrato" — **nenhuma rotina apaga o cadastro** (N-71).
- **O que o código faz e nenhum texto declara:** o código `?ref=` da prospecção indo ao Google Analytics, o registro do
  clique do lead e a chave `rx_ref` no navegador (N-36); e, no Anexo II dos Termos, o Resend recebendo dados de
  pacientes (o arquivo das conversas) e a lista de medidas de segurança com itens sem prova (N-38, N-72).
- **Promessas que só dá para conferir fora do código** viraram tarefas do Jean (seção 4), com o passo a passo pelo iPad.

## Como conferi

- Li a Política v18 inteira (265 parágrafos) e, dos Termos v6, as cláusulas 4, 8, 10, 11, 13, 18, 19 e 20 e os Anexos
  I e II inteiros. Cada frase que promete algo verificável virou uma linha da tabela abaixo, com a prova no código (ou a
  falta dela). Frases sem promessa verificável (definições, foro, anticorrupção, propriedade intelectual) não entram.
- Os números conferidos no banco-modelo: `rx_prosp_travas()` (prospecção), `central_config` (chaves), as funções de
  limpeza (`rx_central_limpar`, `rx_painel_limpar`, `rx_limpeza_prazos`, `rx_demonstracao_limpar`, `demo_limpar`) e o
  workflow 03.
- **Não li frase a frase:** as cláusulas 1 a 3, 5 a 7, 9, 12, 14 a 17 e 21 dos Termos e os Anexos III e IV — são regras
  comerciais e de responsabilidade, sem trava no código; conferi só o que elas citam de prazo e preço (os preços batem:
  cláusulas 4.2 e 4.3 = tabela `precos`). As versões v1 a v5 dos Termos são registro (não mudam).

## 1. A lista completa de promessas (substitui e corrige o `docs/lgpd/promessas.md`)

Legenda: ✅ existe, com prova · 🟡 em parte · ❌ não existe · ❓ só dá para conferir fora do repositório (tarefa do Jean).
As linhas novas em relação ao `promessas.md` estão marcadas com ★.

### 1.1 Segurança (Anexo II, item 7; Política, seção 10)

| # | Promessa | Onde | Hoje | Prova ou o que falta | Achado / Issue |
|---|---|---|---|---|---|
| 1 | Backup diário, 7 dias | Anexo II 7; Termos 6.5 | ❓ (o catálogo diz ❌) | nada no repositório | #100 |
| 2 | Cópias de segurança cifradas e fora da produção | Anexo II 7 | ❓ | idem | #100 |
| 3 | TLS 1.2 ou superior em todas as conexões externas | Anexo II 7; Política 10 | 🟡 | tudo em `https`; a versão do TLS só se confere no servidor | T-6 |
| 4 | Bancos sem exposição à rede pública | Anexo II 7 | ✅ | conferido pelo Jean em 22/10 (#105) | — |
| 5 | Separação lógica por cliente | Anexo II 7; Política 10 | ✅ | a clínica vem sempre da sessão, do token ou da chave conferidos no banco (`rx_painel_token`, `rx_api_autorizar`), nunca do pedido | — |
| 6 | Acesso individualizado e de **menor privilégio** | Anexo II 7; Política 10 | 🟡 | individual: painel (uma pessoa por e-mail, papéis no banco) e Central (um usuário). **Menor privilégio não:** todos os 34 workflows usam a mesma credencial do Postgres, com acesso a tudo, e a `N8N_API_KEY` dá controle total do n8n | **N-72** |
| 7 | Dois fatores no primeiro acesso administrativo de cada aparelho | Anexo II 7 | ✅ | Central: senha + código no Telegram (DEC-062), aparelho lembrado depois (DEC-109, texto já ajustado na v6); painel: senha + código no e-mail | — |
| 8 | Registro de acessos | Anexo II 7; Política 3 e 10 | 🟡 | Central e painel: 12 meses; servidores (n8n, Chatwoot, Dokploy): fora do código | T-6 |
| 9 | Atualização periódica de imagens e dependências | Anexo II 7 | ❌ | sem rotina escrita | **N-72**, #101 |
| 10 | Produção separada de testes | Anexo II 7 | ❌ | clínica de teste e `demo_*` no banco de produção (DEC-020, DEC-050) | #101 |
| 11 | Termo de confidencialidade | Anexo II 6(vii) | ❓ | sem registro | #101 |
| 12 | Token do Reservio e chave do Asaas da clínica cifrados | Anexo II 9.2; painel | 🟡 | cifrados com `chave_integracao`, que está no mesmo banco; e o 12 guarda execuções com erro com o token decifrado | #94, N-54 |
| 13 ★ | Painel: senha de pelo menos 10, código por e-mail a cada aparelho novo, bloqueio por tentativas, e-mail a cada acesso novo, troca de senha ou aparelho bloqueado | Política 10 | ✅ | `sql/042`, `sql/051`; testes `painel_entrada`, `painel_equipe` | — |

### 1.2 Como operadora (Anexo II) e IA (Política 4 e 5)

| # | Promessa | Onde | Hoje | Prova ou o que falta | Achado / Issue |
|---|---|---|---|---|---|
| 14 | Manter registro das operações de tratamento | Anexo II 6(iii) | 🟡 | `docs/lgpd/` existe, mas desatualizado | **N-41** |
| 15 | Não usar dados de pacientes para treinar modelos de terceiros | Anexo II 6(ii); Política 4.3 | ❓ | depende da configuração da conta da OpenAI (pela API, por padrão, não treina) | T-7 |
| 16 | Ajudar a clínica com pedidos de pacientes em até 5 dias úteis | Anexo II 6(iv) | ❌ | sem rotina escrita | pontos jurídicos, 9 |
| 17 | Avisar a clínica em até 24 h de um incidente | Termos 13.4; Anexo II 11 | ❌ | sem plano de incidente | pontos jurídicos, 8 |
| 18 | Tirar identificadores antes de mandar histórico para "base de conhecimento" | Anexo II 8 | ✅ (vazio) | não existe envio de histórico para base de conhecimento; a única análise de conversas (prospecção) vai sem telefone, nome e código (`sql/043`) | — |
| 19 | Expurgar "dados de contexto em bases transitórias" depois do atendimento | Anexo II 10; Política 8 | 🟡 | a única cópia transitória são as execuções do n8n: as que dão certo não ficam (34 de 34) e as com erro ficam 7 dias (J-39). A memória do 13 (#84) já está no banco, sem dado de paciente | texto vago: **N-72** |
| 20 | Lista de suboperadores completa; novo suboperador avisado com 30 dias | Anexo II 9 | 🟡 | a Política v18 lista todos; o **Anexo II** ainda não diz que o Resend recebe dado de paciente (o CSV das conversas, DEC-131; e e-mails recebidos que podem citar pacientes) | **N-38** |
| 21 | Hospedagem no Brasil | Termos 6.2; Política 6 | ✅ | Hostinger, São Paulo, conferido pelo Jean em 22/10 (#105) | — |
| 22 | Assistente se identifica como virtual na primeira mensagem | Política 5; Anexo I 1 | ✅ | prompt do 10 | — |
| 23 | Link da política da clínica na primeira mensagem | Anexo I 1 | 🟡 | só se a clínica preencher `link_privacidade` (opcional) | — |
| 24 | Sem diagnóstico, prescrição nem interpretação de exames | Política 4.3; Termos 8.6 | ✅ | prompt do 10; leitura de documentos só administrativa | — |
| 25 ★ | No Essencial, a assistente não abre anexos e diz que a equipe vai ver | Anexo I 3 | ✅ | 10 "Ler o documento?" (recurso `documentos`) | — |
| 26 ★ | Pausa a pedido; a resposta da equipe na conversa pausa a IA (padrão 2 h) | Termos 8.4, 10.3(iii); Anexo I 1 | ✅ | 29 `assistente_pausar` (DEC-136); 10 "Verificar silêncio humano" | — |
| 27 ★ | Retomada (padrão 3 h), lembretes (padrão 24 e 2 h), cancelamento pelo paciente na hora | Anexo I 1 | ✅ | 10 e 11; painel (padrões) | — |
| 28 ★ | Fila: uma pessoa por vez, 1 hora; documentos até 8 MB; assistente de gestão 60 perguntas/dia | Anexo I 3 | ✅ | 11; 10; 13 `dono_limite_dia` | — |
| 29 ★ | Pesquisa: 1 a cada 30 dias; convite do Google a todos, 1 por ano; nota de 0 a 6 avisa a equipe | Anexo I 3; Política 4.2 | ✅ | 11, 10 "Classificar avaliação" (`nota <= 6`), 14 | (o `atendimento.md` diz "abaixo do mínimo": N-65) |
| 30 ★ | Relacionamento: dias úteis 9h–18h, limite do dia, 10/dia nas 2 primeiras semanas, 5/hora, só quem já conversou, SAIR | Anexo I 3; Política 4.2; Termos 10.5 | ✅ | 14 (`rx_reservar_envio`, regra do "parar" no 10, 11 e 14) | — |
| 31 ★ | IA da Central nunca recebe CPF, CNPJ, senhas, chaves, dados de pacientes, texto das conversas | Política 3, 5 e 6 | ✅ | `rx_central_ia_fora` e `rx_central_ia_mascarar` (`sql/061`); 8 cenários `06_*` com isca passam | ponto 18 do `central.md` (texto livre) |
| 32 ★ | A IA da Central só sugere: nada muda sem a confirmação de uma pessoa | Política 3 e 5 | ✅ | `proposta_confirmar` pela `rx_central`, com o nível; o 06 nunca executa | — |
| 33 ★ | Asaas da clínica: link sem dado do paciente, só os avisos dos links criados, chave apagada ao desconectar ou no fim | Anexo II 9.2; Política 4.2 e 8 | ✅ | 32 (lista fechada), `rx_pagamento_asaas_*`, `rx_clinica_apagar` | — |

### 1.3 Prazos de guarda (Política, seção 8; Termos 4.12 e 19)

| # | Dado | Prometido | Hoje | Achado |
|---|---|---|---|---|
| 34 | Teste ao vivo do site | 90 dias, "apagamos automaticamente" | 🟡 só quando chega outro teste (`sql/059:59`) | **N-35** |
| 35 | Pedido de demonstração | 180 dias | ✅ `rx_central_limpar` | — |
| 36 | Chat do site | 180 dias da última mensagem | 🟡 as conversas saem (03); os **contatos** do widget ficam | **N-33** |
| 37 ★ | Prospecção: sem resposta 90 d; respondeu 180 d; saiu 30 d (fica só o pedido); contratou 30 d; "já recebeu" 13 meses; registro e classificação 25 meses; pedido para sair enquanto houver prospecção | Política 8 | ✅ 53 (rotina das 3h40), cenário `53_limpar_abordados_13_meses` | — |
| 38 ★ | Demonstração por link: uso 180 d do último acesso; o link, até 180 d depois do último acesso e do vencimento | Política 8 | ✅ `rx_demonstracao_limpar` | — |
| 39 ★ | Demonstração do projeto sob medida: 90 d do último uso por aparelho; IP resumido | Política 8 | ✅ `demo_limpar`, `demo_ip_resumo` (`sql/059`) | — |
| 40 ★ | Perguntas à IA da Central: 12 meses | Política 8 | ✅ `rx_central_limpar` | — |
| 41 | Cadastro, contratação, aceite e cobrança | durante o contrato + em regra 5 anos | ❌ nenhuma rotina apaga o `cadastro` | **N-71** |
| 42 | Teste encerrado sem continuidade | 15 dias, depois eliminados | 🟡 `rx_clinica_apagar` pelo 25; contatos do Chatwoot ficam | **N-33** |
| 43 | Cadastro sem WhatsApp conectado (teste) | pode ser eliminado em 30 dias | ✅ 25 (parado 30 dias) | — |
| 44 | Contrato encerrado: 15 dias só para baixar; conversas a pedido; depois eliminação segura e irreversível | Política 8; Termos 19 | 🟡 painel só baixa e sai (DEC-131), conversas pela Central + 31; eliminação pelo 31 **sem os contatos do Chatwoot** | **N-33** |
| 45 ★ | Pedido de exclusão da conta: não confirmado 12 meses; confirmado 5 anos depois do fim | Política 8 | ✅ `rx_painel_limpar` | — |
| 46 ★ | Pedidos de envio das conversas: 12 meses | Política 8 | ✅ `rx_limpeza_prazos` | — |
| 47 | Pré-consulta: 90 dias depois da consulta | Política 8; Anexo I 3 | ✅ 03 | — |
| 48 | Conversas com pacientes: até o fim do contrato | Política 8; Anexo II 10 | 🟡 as caixas saem; os contatos ficam | **N-33** |
| 49 | Documentos lidos, pagamento, nota da pesquisa, "não contatar", importações: até o fim do contrato | Política 8 | ✅ `rx_clinica_apagar` | — |
| 50 | Relacionamento: 400 dias | Política 8 | ✅ 03 | — |
| 51 ★ | Cadastro do paciente: até o fim; registro da exclusão a pedido do titular: 5 anos depois do fim | Política 8 | ✅ `rx_limpeza_prazos` | — |
| 52 | Avisos de eventos 30 d; pedidos de envio: texto ao terminar, registro 90 d | Política 8 | ✅ 03 e 28 | — |
| 53 ★ | Entrada do painel: e-mail e senha até o fim; equipe removida 30 d; convite 7 d + 7 d; código 10 min (apagado em 1 d); sessão 8 h / 2 h; aparelho 90 / 30 d; registros 30 d depois do fim | Política 8 | ✅ `rx_painel_limpar` | — |
| 54 | Registro do painel: 12 meses | Política 8 | ✅ | — |
| 55 ★ | Execuções com erro: 7 dias; as que dão certo não ficam | Política 8 | ✅ / ❓ as que dão certo: 34 de 34 no código; as com erro: servidor (J-39, conferida pelo Jean em 22/10) | — |
| 56 | Registros de acesso: prazo do Marco Civil | Política 8 | ✅ (Central e painel, 12 meses) | — |
| 57 | Google Analytics: "em regra de poucos meses" | Política 8 | ❓ configuração da conta do GA | T-5 |

### 1.4 Site, cookies e o que fica no navegador (Política 3 e 9)

| # | Promessa | Hoje | Achado |
|---|---|---|---|
| 58 ★ | Google Analytics só depois de "Aceitar"; "Só os necessários" não carrega nada | ✅ `assets/consentimento.js` | — |
| 59 ★ | Nas páginas com link pessoal, o endereço vai ao Google sem o código | 🟡 vale no `onboarding.html`; **o `?ref=` da prospecção vai** (index e contratação) e não está declarado | **N-36** |
| 60 ★ | Chat só carrega no toque ou com `?suporte=1` | ✅ | — |
| 61 ★ | Armazenamento do painel: só a sessão (na aba) e a lembrança; nada de e-mail, senha ou paciente | ✅ (teste `painel_entrada`) | — |
| 62 ★ | Armazenamento da demonstração por link: código do aparelho, aviso visto; código da visita na aba | 🟡 também `demo_tema` e `demo_itens` na aba (sem dado pessoal) | N-65 |
| 63 ★ | Fontes e bibliotecas no próprio site | ✅ (nenhum script de fora nas 35 páginas) | — |
| — | **Não declarado:** a chave `rx_ref` (código da prospecção) no `sessionStorage` do index e da contratação, e o registro do clique do lead (52, `/prospeccao-clique`) | ❌ | **N-36** |

### 1.5 Telegram, Resend e fornecedores (Política 6; Anexo II 9)

| # | Promessa | Hoje | Achado |
|---|---|---|---|
| 64 ★ | Telegram: sem dados de pacientes, salvo nome, telefone e motivo quando o aviso de urgência não chega | 🟡 cumprem: 10, 11, 12, 24, 25, 40, 43, 52, 54 (conferidos todos os nós "Notificar"); **não cumprem**: 41 (corpo do e-mail recebido) e 01 (mensagem de erro crua) | **N-34**, **N-60** |
| 65 ★ | Telegram no teste ao vivo: só especialidade, origem e se marcou | ✅ 40 | — |
| 66 ★ | Telegram na prospecção: só códigos; na demonstração por link: clínica e número do link | ✅ (o `verificar.mjs` confere) | — |
| 67 ★ | Resend: e-mails operacionais, o CSV das conversas e os e-mails recebidos | ✅ na Política; ❌ no Anexo II dos Termos (só "e-mails operacionais ao Cliente") | **N-38** |
| 68 ★ | OpenAI: respostas, áudio, leitura, teste ao vivo, prospecção, Central | ✅ (10, 13, 40, 52, 53, 06) | — |
| 69 ★ | SerpApi, BrasilAPI, sslip.io, GitHub, Google, Asaas na lista | ✅ | — |

### 1.6 Contrato (Termos)

| # | Promessa | Hoje | Achado |
|---|---|---|---|
| 70 ★ | Preços (4.2, 4.3) | ✅ = tabela `precos` | — |
| 71 ★ | Teste de 7 dias contados do go-live; aviso por e-mail antes do fim; suspensão automática no fim; sem cobrança sem confirmação (4.11) | ✅ 23 (`trial_fim`), 25 | — |
| 72 ★ | Um teste por CPF/CNPJ, e-mail e número (4.13) | 🟡 o 20 só **avisa** (Telegram) quando o CPF/CNPJ já testou; a cláusula diz "pode negar", então não é obrigação | — |
| 73 ★ | Suspensão por atraso: 10 dias do vencimento, com aviso de 5 dias; encerrar com 30 dias (11.7) | ✅ 31 | — |
| 74 ★ | Franquia: aviso aos 80%; limitar só depois de 2 meses e 15 dias de aviso (11.4) | ✅ 10 e Central (`editar_limites`) | — |
| 75 ★ | Cancelamento no painel vale como aviso de 30 dias, com e-mail de confirmação (18.1) | ✅ 29 `conta_exclusao_*` | — |
| 76 ★ | Saída: revoga integrações, desconecta o WhatsApp, inativa credenciais (19.1); conversas e contatos em CSV por 15 dias (19.2) | ✅ 31; CSV pela Central + 31 | — |
| 77 ★ | Aceite dos Termos com data, hora, IP e versão (1.3) | 🟡 data e IP pelo servidor; a **versão vem do navegador** no cadastro (20) | **N-62** |
| 78 ★ | Termos novos para quem já é cliente: aviso de 30 dias e aceite (20.2, 20.4) | ✅ painel (`termos_estado`, `sql/050`); o e-mail de 30 dias é do Jean | — |

## 2. Dado pessoal que o código trata e nenhum texto declara

| Para onde vai | O quê | Quanto tempo fica | Quem apaga | Declarado? | Achado |
|---|---|---|---|---|---|
| Telegram (Suporte) | remetente, destinatário, assunto e até 3.500 letras do e-mail recebido (pode citar paciente) | para sempre (até alguém apagar à mão) | ninguém | ❌ (a Política diz "sem dados de pacientes") | N-34 |
| Telegram (Sistema) e, se os bots falharem, e-mail (Resend) para o contato da RXSync | a mensagem de erro do n8n (pode ter telefone, nome, valor que deu conflito) | para sempre | ninguém | ❌ | N-60 |
| Chatwoot (contatos) | nome e telefone dos pacientes de clínicas que saíram; contatos do chat do site | para sempre | ninguém | ❌ (a Política promete eliminar) | N-33 |
| Google Analytics | o código `PX-…` do lead (identifica uma clínica prospectada) | o prazo do GA | o Google | ❌ | N-36 |
| Navegador (`sessionStorage`) | `rx_ref` (o mesmo código) | até fechar a aba | o navegador | ❌ (§9 não cita) | N-36 |
| Banco (`prosp_*`) | o clique do lead no link de contratação | os prazos da prospecção | 53 | ❌ (§3 não cita o clique) | N-36 |
| Banco (`cadastro`) | o cadastro da clínica (CPF/CNPJ, endereço, representante) | para sempre | ninguém | 🟡 (a Política diz "em regra 5 anos") | N-71 |
| Resend | CSV com as conversas dos pacientes | o prazo do Resend | — | ✅ Política; ❌ Anexo II | N-38 |
| Execuções do n8n com erro | o que passava no workflow quando falhou (no 12, o token do Reservio) | 7 dias | o n8n | ✅ (dado); o token não é dado pessoal | N-54 |
| Telegram (AVX) | nome, e-mail, telefone e mensagem de quem preenche o formulário do site da AVX | para sempre | ninguém | fora desta Política (é a AVX; Política dela em rascunho) | #180 |

## 3. Achados novos e corrigidos desta parte

| ID | Prior. | Onde | O que está errado | Prova | Correção | Issue |
|---|---|---|---|---|---|---|
| **N-71** | P3 | Política v18, seção 8 ("Cadastro, contratação, aceite e cobrança"); `rx_clinica_apagar` (mantém o `cadastro`) | A Política diz "durante o contrato e, depois dele, pelo prazo necessário… (em regra, 5 anos)". Nenhuma rotina apaga o `cadastro` (nem depois de 5 anos). Não havia Issue: estava só no `docs/lgpd/README.md` (item 5), no `promessas.md` (linha 26, 🟡) e nos pontos jurídicos (14) | funções de limpeza do banco-modelo; `rx_clinica_apagar` | Decidir o prazo com o jurídico (pontos jurídicos 14) e criar a rotina no 03 (SQL novo): anonimizar o cadastro depois do prazo, mantendo o registro do aceite. **Depende do Jean e do jurídico** | Issue própria (decisão de 23/10) |
| **N-72** | P3 | Termos v6, Anexo II itens 7 e 10; Política v18, seção 10 | Itens sem prova: "menor privilégio" (todos os workflows com a mesma credencial do Postgres; `N8N_API_KEY` com controle total), "atualização periódica de imagens e dependências" (sem rotina) e "bases transitórias expurgadas por rotina automática" (a única cópia transitória são as execuções do n8n: o texto devia dizer isso) | `inventario.md` (credenciais); ponto 5 do `central.md` | Na v7 dos Termos e na v19 da Política (depois da #100): trocar "menor privilégio" pelo que existe, tirar ou provar a atualização periódica (T-8) e dizer que o contexto transitório são os registros de erro de 7 dias | **#101** |
| **N-38** (corrigido) | P3 | Termos v6, Anexo II, item 9 (Resend) | O Resend aparece só como "envio de e-mails operacionais ao Cliente"; desde a DEC-131 ele leva o CSV das conversas dos pacientes e recebe os e-mails das caixas da RXSync (que podem citar pacientes). Como é dado de paciente, é suboperador e precisa estar no Anexo II com o aviso de 30 dias | 31 "Enviar conversas" (anexo); 41 | Termos v7 (com a Política v19, depois da #100), com o aviso de 30 dias às clínicas | **#101** |
| **N-40** (corrigido) | P3 | `docs/lgpd/promessas.md` | A tabela acima (78 linhas) substitui a do arquivo (34 linhas): corrige as linhas 16, 18, 19, 20, 24, 25 e 27 e acrescenta as 44 marcadas com ★ | seção 1 | Copiar a seção 1 para o `promessas.md` | (no plano) |

## 4. Tarefas do Jean fora do código (com o passo a passo pelo iPad)

Na #167, as que não existiam entram como T-1 a T-8 (a T-9 já é o item 3 da #95; a T-10 já é o J-29).

| # | O quê | Passo a passo | Por quê |
|---|---|---|---|
| **T-1** | Ver se os contatos ficam no Chatwoot | Safari › `app.rxsync.com.br` › entre › menu da esquerda **Contatos** › procure o telefone de um paciente de uma clínica que já saiu (ou o nome de alguém que usou o chat do site há mais de 180 dias). Se aparecer, diga "ficam". | confirma o N-33 antes da correção (a correção vale de todo jeito) |
| **T-2** | Ver se o Resend mostra o e-mail recebido inteiro no iPad | Safari › `resend.com` › entre › **Emails** › aba **Received** (ou "Inbound") › toque num e-mail recebido. Se aparecer o texto inteiro, diga "mostra". | decide o N-34 |
| **T-3** | Esconder o seu e-mail nos Merge | GitHub (app ou Safari) › foto › **Settings** › **Emails** › ligue **Keep my email addresses private** e **Block command line pushes that expose my email**. | N-66 (o e-mail continua nos commits antigos) |
| **T-4** | **Não desligar** a chave `painel_link_antigo` (J-23) até o Merge do PR que corrige o N-52 | — | o assistente do dono pelo WhatsApp e a API do Enterprise param |
| **T-5** | Ver o prazo do Google Analytics | Safari › `analytics.google.com` › **Administrador** (engrenagem) › **Coleta e modificação de dados** › **Retenção de dados** › anote o prazo (2 ou 14 meses). | Política 8 diz "em regra de poucos meses" |
| **T-6** | Ver a versão do TLS dos endereços | Safari › `ssllabs.com/ssltest` › teste `app.rxsync.com.br`, `api.rxsync.com.br` e o endereço do n8n › anote se aparece "TLS 1.0" ou "1.1" (não deveria) | Anexo II 7 promete 1.2 ou superior |
| **T-7** | Ver a configuração de dados da OpenAI | Safari › `platform.openai.com` › **Settings** › **Data controls** (ou "Organization › Data") › anote se o compartilhamento para treino está desligado | Anexo II 6(ii), Política 4.3 |
| **T-8** | Combinar uma rotina de atualização dos servidores | No Dokploy, uma vez por mês: atualizar a imagem do n8n, do Chatwoot e da Evolution (anote a data num lugar só) | N-72 (ou tirar a promessa na v7) |
| **T-9** | Confirmar que o n8n tem o Web Crypto | Procure no Telegram (bot Alertas) a mensagem "Aplicar SQL (workflow 00): prova do GitHub não conferida". Se nunca apareceu, está ok. | DEC-108 (= #95, item 3) |
| **T-10** | Trocar o token do Chatwoot | Chatwoot › seu perfil › **Profile Settings** › **Access Token** › **Regenerate**; depois, no Adminer, atualizar o `chatwoot_token` | = J-29 / #108 |

## 5. O que não conferi nesta parte

- As cláusulas dos Termos sem promessa verificável no código (1 a 3, 5 a 7, 9, 12, 14 a 17, 21, Anexos III e IV) e as
  versões v1 a v5.
- Tudo o que depende de servidor ou conta (seção 4): viraram tarefas.
- A análise jurídica (bases legais, pequeno porte, RIPD): é dos pontos jurídicos, não desta auditoria.

---
_Generated by [Claude Code](https://claude.ai/code)_

---

# Auditoria completa da RXSync — Parte 5 de 5: Issues, PRs, totais e o plano de correção

> **Atenção (23/10, depois da entrega):** o **plano** (seção 9) e as **perguntas** (seção 10) desta parte foram
> substituídos pela Issue de passagem de bastão de 23/10 (link no corpo desta Issue): o Jean respondeu às perguntas
> (N-52: chamada por dentro do n8n; Issues atualizadas; N-71 numa Issue própria, esperando o jurídico) e o plano foi
> refeito com menos PRs. O resto desta parte vale como está.

**Data:** 23/10/2026 · **Base:** `rxsync-sistema` 1d6d585 + Merge do #188 (13h16), `rxsync` e repositório do antigo cliente Enterprise
na `main` · **Regra:** só auditoria. Os novos desta parte são **N-73 a N-76**, e o **N-49** foi corrigido (ficou maior).

## Resumo em linguagem simples

- **Nenhuma Issue aberta está resolvida por inteiro; nenhuma pode fechar hoje.** Das 20 abertas, 13 têm o texto velho e
  5 entram nos PRs do plano.
- **A #139 (link antigo do painel) dizia uma coisa que não é verdade:** que o assistente do dono pelo WhatsApp e a API do
  Enterprise "continuam" quando o link antigo for desligado. Não continuam (N-52). **Não desligar a chave
  `painel_link_antigo` antes da correção.**
- **Das 52 Issues fechadas (todas nos últimos 30 dias), 48 fecharam completas.** Quatro fecharam com um resto: a #91
  (o webhook do Chatwoot só fica protegido depois do "recusar", J-02b), a #73 (o prazo final do "pagou e parou", ligado
  ao N-71), a #99 (o registro de LGPD da demonstração continua dizendo "sem prazo", N-41) e a #154 (o F-07 sem cenário
  próprio, N-50). Nenhuma precisa ser reaberta.
- **Dos 204 PRs com Merge, todos os "O que conferir" foram feitos ou viraram tarefa, menos 12 itens** (N-76).
- **A #89 e a #167 diziam "PR 5 aberto"** (teve Merge às 13h16), e a **#168 parou em 21/10** (N-49 e N-73).
- **O Enterprise tem um PR aberto há 9 dias, com conflito:** o #13, que resolve a #107 (N-74).

## Como conferi

| O quê | Como |
|---|---|
| Issues abertas (20) | Corpo e comentários de todas, contra o código de hoje (contagens refeitas por script nos JSON do `n8n/`) |
| Issues fechadas (52) | Corpo inteiro de todas; o "Pronto quando" de cada uma conferido no código, nos cenários, no `decisoes.md` ou na #167. Os comentários das fechadas **não** foram lidos |
| PRs com Merge (114 + 77 + 13 = 204) | Corpo inteiro de todos; cada item de "O que conferir" / "Depois do Merge" contra o código, a #167, a #168, a #147, a #87 ou o `docs/` |
| Publicações | As 60 rodadas mais novas do "Publicar no banco e no n8n" (37 a 96) |
| Outros repositórios | Issues e PRs do `rxsync` (0 Issues, 0 PR aberto) e do repositório do antigo cliente Enterprise (1 Issue, 1 PR aberto); o PR #13 de lá testado contra a `main` com `git merge-tree` |

## 1. As 20 Issues abertas

Legenda: **PR** = entra num PR do plano · **fica** = fica como está · **velha** = texto desatualizado · **fechar** = pode fechar.

| Issue | Classificação | O que o texto diz × o que é hoje |
|---|---|---|
| #66 Asaas no sandbox | fica + velha | Diz 23 nós com a credencial "Asaas Sandbox" (24: 6, 25: 2, 30: 8, 31: 7); são **24** (24: 4, 25: 3, 30: 8, 31: 9). Não cita a credencial "Asaas webhook" do passo 3 |
| #71 `/email-recebido` | velha + PR | O corpo dizia "não confere a assinatura"; desde a DEC-138 confere no banco, em modo observar. Falta o J-40 e o N-34 |
| #80 Telegram | fica + velha | Diz 12 nós; são **14** (01: 2, 02: 10, 04: 2) |
| #87 Importação no iPad | fica | teste do Jean (parte G da #168) |
| #89 Índice | velha | "Aberto: PR 5" (N-49) |
| #94 Chave no mesmo banco | fica + PR (parte) | O "item 31 da #7, já corrigido" voltou em parte (N-54) |
| #95 `/aplicar-sql` | fica | item 3 = T-9 |
| #100 Backup | fica + velha | cita Termos v5 e Política v14; a v18 tirou a promessa, os Termos v6 ainda prometem |
| #101 Promessas sem prova | velha | tabela dos Termos v5; dois fatores e acesso individual já mudaram; faltam N-72 e N-38 |
| #106 Demo no site público | fica + velha | diz 62 PRs públicos; são **77** |
| #107 Item 210/211 | velha + PR | a correção é o PR **#13 do Enterprise**, aberto desde 14/10, com conflito (N-74) |
| #108 Token do Chatwoot | fica | J-29 = T-10 |
| #139 Link antigo `?t=` | velha + PR | o item 1 dizia que o 10, o 13 (WhatsApp) e o 26 "continuam": **falso** (N-52) |
| #146 Chave da Evolution | fica + velha | diz 69 nós em 17 workflows; o `sistema.md:124` diz 104 em 21; são **107 nós (fora os 4 webhooks) em 22 workflows** |
| #147 Projeto 1 (A e B) | fica | bloqueada (J-14) |
| #150 CFM 2.454 | fica | decisão |
| #167 Tarefas do Jean | velha | N-49; J-23 sem o aviso do N-52; faltam T-1 a T-15 |
| #168 Roteiro final | velha | N-73 |
| #180 Formulário da AVX | fica + velha | cita as linhas 505 a 537 do `verificar.mjs`; o bloco começa na 571 |
| #181 Site da AVX | fica | bloqueada |

## 2. As 52 Issues fechadas: fecharam completas?

| Issue(s) | Completa? | Prova |
|---|---|---|
| #186 | ✅ | estado confirmado; PRs 2 a 5 feitos |
| #184 | ✅ | `autoedicao.html` (Acessos recentes); cenários `29_acessos_recentes*`, `24_registro_*` |
| #183 | ✅ | 11 cenários `29_pausar*`/`29_retomar*`; DEC-136 |
| #179 | ✅ (código) | os 14 nós Telegram com `parse_mode: HTML`; `verificar.mjs:599` e `:611`; cenários `*_com_simbolos`. O teste real com `ana_souza@` não estava em roteiro (N-76) |
| #169 | ✅ | 10 "Assinatura vale?" com `onError`; `SIMULAR_AGORA` nos `25_contrato_*`; `sql/060:821` só a v6 |
| #162 | ✅ | `sql/058` (M-05 :492, M-07 :566, M-10 :497); 54 grava "recusado" só com 401/403; cenários |
| #161 | ✅ | `sql/059` (teto de 8 chamadas, trava, limite antes do aviso, 90 dias da demo); `comum.js:96` |
| #160 | ✅ | `22_faq_um_aviso`, `23_golive_um_email`, `22_email_link_falhou`, `24_salvar_email_invalido`, `24_salvar_telefone_digitos`, C-09 no `sql/060`, `13_acao_equipe_sessao` |
| #159 | ✅ | `sql/053:188`, `:228`; DEC-121; cenários `20_volta_dados_apagados`, `25_teste_volta_c02`, `29_exclusao_confirmar_sem_golive` |
| #158 | ✅ | 12 manda o nome do paciente só ao WhatsApp da clínica; 03 "Notificar (limpeza falhou)"; `sql/059:298-304`; `sql/058:778`; `sql/059:315`; S-04 em `sql/059:916` |
| #157, #156, #155 | ✅ | cenários de cada achado; A-07 pelo `verificar.mjs:762` |
| #154 | 🟡 | tudo corrigido, mas o **F-07** (`pagamentos_reservas`) não tem cenário próprio → N-50 |
| #149, #148, #144, #110, #109, #105, #104, #103, #102 | ✅ | DEC-133; 24 sem "Provisório"; `publicar.yml:44` (DEC-141); DEC-043; DEC-042; inventário e v18; Chart.js no próprio site; links da v6; `painel_registro` |
| #99 | 🟡 | código ok (90 dias; aviso na demo), mas o registro C11 do `controladora.md` ainda diz "sem prazo" → N-41 |
| #98 | ✅ | nenhum workflow guarda as execuções que dão certo; J-39 ticado; prazo no `inventario.md:145` (a exceção que sobrou é o N-54) |
| #97, #96, #93, #92 | ✅ | as Actions declaram `permissions`; `publicar.yml:28`; nenhum `@latest`; `rx_token_28` |
| #91 | 🟡 | assinatura existe (DEC-119), mas em modo **observar** até o J-02b; e o áudio do corpo é baixado antes de tudo (N-53) |
| #90, #88, #86, #85 | ✅ | DEC-052; DEC-008; DEC-105; `api.md` com 9 eventos e `sql/047` |
| #84, #83, #82, #81 | ✅ | `estado_workflows`; leituras filtradas; DEC-140; os 11 comentários corrigidos (o `atendimento.md` ainda diz "memória": N-57) |
| #79, #78, #77, #76, #75, #74 | ✅ | `precos`; DEC-117; DEC-103; rxsync#59; DEC-102; `sql/050` |
| #73 | 🟡 | "pagou e parou" nunca encerra e o prazo final não foi fixado → N-71 |
| #72, #70, #69, #68, #67 | ✅ | `rx_cadastro_novo`; DEC-101; `contratar.html:547`; `12_sincroniza_so_ativa`; `conversas_envios` (DEC-131) |
| #15, #7 | ✅ | roteiros na #147; cada item da #7 tem destino (o item 31 voltou em parte: N-54) |

**Resultado:** 48 completas, 4 com resto (#91, #73, #99, #154), todos ligados a achados.

## 3. Os 204 PRs com Merge

**Publicação:** das 60 rodadas mais novas, só duas ficaram vermelhas: a do #120 (corrigida pelo #121) e a do #142
(corrigida pelo #143 e uma rodada manual). As rodadas 1 a 36 não foram abertas uma a uma.

**Sem tarefa nem registro de feito (N-76):**
- **#115:** apagar à mão, no Telegram (Vendas), os pedidos de demonstração antigos com nome, e-mail e WhatsApp (a
  Política promete 180 dias para esses pedidos);
- **`rxsync` #39:** no repositório público, desligar Issues e Wiki, ligar Secret Protection e Push protection, e Actions
  "só leitura" por padrão;
- **#182:** teste real do Telegram com `ana_souza@exemplo.com`;
- **#178:** formulário da AVX com `*`, `_` e `<`; não aparecer na Central;
- **#68, #69, #172:** ligar e testar os links de demonstração (decisão do Jean de quando);
- **#170:** o limite de buscas por hora do plano do SerpAPI cobre 120/h;
- **#116:** apagar a credencial "TOTP Central" do n8n, se existir;
- **#130:** a descrição do repositório do Enterprise ainda diz "antigo cliente Enterprise" (DEC-090);
- **#152 e `rxsync` #64:** a faixa "Os Termos de Uso mudaram" no painel não está na #168;
- testes de tela dos PRs 1 a 4 (`rxsync` #76 itens 2–6; #77 itens 4–7) fora da #168.

Todo o resto foi feito ou está na #167, #168, #147 ou #87 (lista completa no relatório: #141–#188 item a item; #111–#140;
#1–#65 juntados pela #15 → #147; os soltos #62 e #9 viraram cenários).

**Enterprise:** nenhum "O que conferir" pede ação fora do repositório; o PR #13 está aberto e com conflito (N-74).

## 4. #89, #167 e #168 batem?

| Ponto | #89 | #167 | #168 | Situação |
|---|---|---|---|---|
| PR 5 (#188) | "aberto" | "Aberto: PR 5" | — | ❌ N-49 |
| Próximo SQL e DEC | 062 e DEC-148 | — | — | ✅ |
| PRs 1 a 4 no roteiro | — | J-33 | **nada** | ❌ N-73 |
| J-23 | "falta desligar" | "desligar a chave" | — | ❌ sem o aviso do N-52 |
| Tarefas da auditoria | — | — | — | ❌ N-49 |

## 5. Achados novos desta parte (e o N-49 corrigido)

| ID | P | Onde | O que está errado | Correção |
|---|---|---|---|---|
| **N-49** (corrigido) | P4 | #89 e #167 | "Aberto: PR 5"; faltam o aviso do N-52 no J-23 e as tarefas T-1 a T-15 | Atualizar as duas |
| **N-73** | P3 | #168 | Parada em 21/10: não cobre os PRs 1 a 4, manda conferir a v16 e repete o e-mail da v16 (J-01, feito); sem os testes reais do Telegram, da AVX e da faixa dos Termos | Reescrever com as partes H a L |
| **N-74** | P4 | Enterprise PR #13 e Issue #8; #89; #107 | O #13 está aberto desde 14/10 e tem conflito no `docs/decisoes.md`; a #89 e a #107 falam em "próximo PR lá"; a Issue #8 de lá está velha (o `rxsync` #33 teve Merge, os testes são da #147, a reunião de 13/10 passou) | Atualizar o #13 com o README (N-69); atualizar a Issue #8 |
| **N-75** | P4 | corpo das Issues #66, #71, #80, #100, #101, #106, #139, #146, #180 e `docs/mapa/sistema.md:124` | Contagens e citações velhas (seção 1) e a premissa falsa da #139 | Atualizar os textos; o `sistema.md:124` no PR do sistema |
| **N-76** | P3 | "O que conferir" de 9 PRs | 12 itens sem tarefa nem registro (seção 3) | Tarefas T-11 a T-15 na #167; os testes na #168 |

## 6. Tarefas do Jean novas (sem repetir as da #167)

T-1 a T-8 (Parte 4), T-9 (= #95 item 3), T-10 (= J-29), e as desta parte:
- **T-11** segurança do `rxsync` (público): Issues e Wiki desligados, Secret Protection + Push protection, Actions só
  leitura (e a última também no `rxsync-sistema` e no Enterprise);
- **T-12** apagar do Telegram os pedidos de demonstração antigos com dados;
- **T-13** apagar a credencial "TOTP Central", se existir;
- **T-14** descrição do repositório do Enterprise;
- **T-15** limite do SerpAPI.

## 7. Destino de cada achado

Ver a tabela no corpo desta Issue (atualizada com o plano novo).

## 8. Totais do inventário (Partes 1 a 5)

| O quê | Quantos | Conferidos |
|---|---|---|
| Arquivos do `rxsync-sistema` | 820 (34 `n8n/`, 73 `sql/`, 653 `scripts/cenarios/`, 14 `scripts/`, 32 `docs/`, 10 `.github/`, 1 `instalacao/`, 3 na raiz) | 820 |
| Arquivos do `rxsync` | 201 (35 páginas HTML) | 201 |
| Arquivos do repositório do antigo cliente Enterprise | 30 | 30 |
| **Total de arquivos** | **1.051** | **1.051** |
| Workflows | 34 | 34 |
| Nós que falam com fora | 259 | 259 |
| Webhooks (autenticação real) | 34 | 34 |
| Arquivos SQL | 73 | 73 |
| Funções do banco | 394 (+ 22 do pgcrypto) | 394 |
| Tabelas | 108 (103 + 5 `demo_*`); gatilhos: 10 | 108 |
| Cenários do simulador | 631 (532 com conferência), nenhuma falha | 631 |
| Testes do site | 16 (o `painel_entrada` falhou 1 vez sob carga) | 16 |
| Ações do painel e da Central × servidor | 77 + 122 | 199 |
| Decisões | 147 | 147 |
| Promessas da Política v18 e dos Termos v6 | 78 | 78 |
| Fluxos de dado pessoal não declarados | 10 | 10 |
| Issues do `rxsync-sistema` | 72 (20 abertas, 52 fechadas) | 72 |
| Issues dos outros repositórios | 1 (Enterprise #8); 0 no `rxsync` | 1 |
| PRs com Merge | 204 + 2 fechados sem Merge + 1 aberto (Enterprise #13) | 207 |
| Rodadas da publicação | 96 (60 abertas uma a uma) | 60 |
| **Achados** | **44** (N-33 a N-76): **3 P2**, **17 P3**, **24 P4**; nenhum P1 | 44 |

## 9. Plano de correção

**Substituído** pelo plano da Issue de passagem de bastão de 23/10 (ver o aviso no topo).

## 10. Perguntas

**Respondidas pelo Jean em 23/10** (ver a Issue de passagem):
1. N-52: o 10, o 13 e o 26 chamam o 24 por dentro do n8n (Executar workflow), sem webhook e sem segredo viajando; não
   usar a senha dos avisos internos (é a chave da Evolution, #146); plano B: código de uso único gerado pelo banco.
2. Atualizar o texto das Issues: sim (feito em 23/10).
3. N-71: Issue própria, espera o jurídico, fora dos PRs de agora.

## 11. O que não conferi

- Comentários das 52 Issues fechadas e dos 204 PRs (só os corpos).
- Rodadas 1 a 36 da publicação.
- Se o Jean fez as conferências pelo iPad (Adminer, Telegram, Central): marcado "sem registro" quando nada no GitHub
  mostra.
- Configurações dos repositórios (Issues e Wiki, Secret Protection, permissão padrão das Actions): T-11.

---
_Generated by [Claude Code](https://claude.ai/code)_
