<!-- caminhos-antigos: começo (relatório datado de 02/12/2026: os caminhos e nomes citados são os de hoje, para a #265) -->

# #265: levantamento dos nomes e proposta do padrão (etapas 1 e 2)

**O que é:** o relatório das etapas 1 e 2 da Issue #265 (item B-05 do plano de zerar), para o Jean ler e aprovar o
padrão. **Só relatório: nada foi mudado em nenhum repositório.**

**Respondido em 02/12/2026:** o Jean aprovou todas as sugestões da seção 5 (**DEC-239**). O Pacote A (as 6 linhas do
dicionário) saiu com a DEC; o Pacote B saiu em 12/12/2026 (DEC-362); o C em 13/12/2026 (DEC-376) e o D em 14/12/2026 (DEC-377); o E em 14/12/2026 (DEC-390, como "Asaas"); a #265 fechou (DEC-409).

**Refeito em 07/12/2026:** as contas na `main` de depois da Fase 4 e o padrão numa página estão em
[`nomes/levantamento.md`](../nomes/levantamento.md) e [`nomes/proposta.md`](../nomes/proposta.md).

**Base:** a `main` do `rxsync-sistema` (`e56712c`, 02/12/2026) e a `main` do `rxsync` (`4010eba`, 01/12/2026). As
tabelas, colunas e funções foram contadas num banco-modelo montado do zero com todos os `sql/` até o 114 (o mesmo jeito
do `rodar_cenarios.mjs --modelo`): **76 tabelas, 890 colunas e 304 funções `rx_*`**. Os workflows foram lidos dos 27
arquivos de `n8n/`: **1.009 nós** (27 notas, 83 `Notificar (…)`, 27 webhooks, 19 agendamentos).

"Vivo" quer dizer fora dos documentos históricos (`docs/decisoes.md`, `docs/auditorias/`, `docs/planos/`,
`docs/pente-fino/`), fora dos `sql/` já aplicados (que nunca se editam) e fora das versões antigas dos Termos.

---

## 1. Resumo

| Tipo de peça | Regra que vale hoje | Como está | Casos duplos achados |
|---|---|---|---|
| Workflows | `NN - Área - Nome`, faixas 00–49 (o `verificar.mjs` confere) | 27 de 27 no padrão; o arquivo tem o nome do workflow | 4 nomes que não batem com o dicionário (04, 05, 13, 24) |
| Nós | português, começa pelo que faz; `Notificar (assunto)`; `Webhook` ou `Webhook (assunto)` | 83 de 83 `Notificar (…)` no padrão; 20 de 27 webhooks no padrão | 7 webhooks, 5 agendamentos, 8 notas, 3 maiúsculas, 1 nó com nome velho |
| Tabelas | português, minúsculas, `_`, quase sempre no plural | 76, todas em português | o nome `cadastro` para "a clínica" |
| Colunas | português, minúsculas, `_` | `cliente_id` em 47 tabelas; ~20 colunas do `cadastro` em inglês ou da planilha | `cliente_id`, `token_autoedicao`, `conta_id`, `briefing_*`, `status` × `situacao` × `estado` |
| Funções | `rx_` + assunto (+ `rx_central_` na Central, `rx_painel_` no painel) | as 304 `rx_*`, mais 2 sem o prefixo (`feriado_nome` e `pascoa`) | poucos pares parecidos (`mascara` × `mascarar`) |
| SQL | `NNN_assunto.sql` | 114 de 114 no padrão | nenhum (17 nomes citam a prospecção, mas arquivo aplicado não muda) |
| Cenários | `NN_assunto.json`/`.sql` | 759 de 759 no padrão | nenhum |
| Site, páginas | endereço publicado não muda | `.html` na raiz e pastas com `index.html`, os dois | nenhum que valha mudar |
| Site, `scripts/` | `<página>_<assunto>.mjs` | 61 arquivos, quase todos no padrão | `csp_teste.mjs` × `teste_csp.mjs`; `painel_da_clinica.mjs` |
| Documentos | português, `-`, datados quando são plano ou relatório | quase todos | `README.md` × `LEIA-ME.md`; `painel-novo.md` |

**O que mais importa:**

1. **Os restos do que saiu já estão quase todos limpos.** Telegram: nenhum nos workflows nem no banco (o `sql/110`,
   DEC-225, já tirou do banco). Prospecção, AVX e a demonstração do antigo cliente Enterprise: só em notas de "saiu em…" e nas travas
   que impedem a volta. Supabase: só no bloco do `saas-standards` ("Sem Supabase").
2. **Dos 5 casos anotados no B-05, 4 já foram resolvidos** por outros PRs. Sobram a coluna `token_autoedicao` e a nota
   "Sair do sandbox" do 30, que fala em "24 nós" quando são 25 (seção 2.7).
3. **Os casos grandes (`cliente_id`, o `cadastro`, as colunas em inglês) custam milhares de trocas** para nenhum ganho
   para quem usa. A proposta é deixá-los como exceções escritas (seção 3).
4. **Quase tudo que se pode renomear espera o fim da Fase 4**: os PRs da Fase 4 mexem em 26 dos 27 workflows, nos testes
   do site e no banco inteiro (seção 4).

---

## 2. Levantamento (etapa 1)

### 2.1 Workflows do n8n

**Regra que vale:** `NN - Área - Nome`, com as áreas 00–09 Sistema, 10–19 Atendimento, 20–29 Clientes, 30–39
Financeiro e 40–49 Site. O `verificar.mjs` confere (linha 593). **Os 27 estão no padrão**, e o arquivo tem o mesmo nome
do workflow em todos.

| Nº | Nome de hoje | Bate com o dicionário? | Observação |
|---|---|---|---|
| 00 | Sistema - Aplicar SQL (GitHub) | sim | — |
| 01 | Sistema - Alerta de erro | sim | — |
| 02 | Sistema - Avisos | sim | era "Notificações no Telegram" (caso do B-05, **já resolvido**) |
| 03 | Sistema - Limpeza de dados | sim | — |
| 04 | Sistema - **Central do administrador** | **não**: o nome de tudo é "Central RXSync" ou "Central" | `n8n/04 - Sistema - Central do administrador.json:3` |
| 05 | Sistema - **Coleta da central** | quase: "central" em minúscula; no resto é "Central" | `README.md:18` |
| 06 | Sistema - Assistente da Central | sim | — |
| 10 | Atendimento - IA de atendimento | ok: o dicionário chama de "Assistente" | — |
| 11 | Atendimento - Lembretes e fila de espera | quase: o dicionário diz "Lista de espera" | a tabela é `fila_espera` |
| 12 | Atendimento - Integração de agenda | sim | — |
| 13 | Atendimento - **Assistente do dono** | **não**: o dicionário diz "Assistente de gestão" | também o caminho `/assistente-dono` e o nó "Agente IA (dono)" |
| 14 | Atendimento - Relacionamento | sim | — |
| 20 a 23 | Clientes - Cadastro, Liberar onboarding, Receber onboarding, Conexão e go-live | sim | "go-live" é nome interno; para a clínica é "no ar" |
| 24 | Clientes - **Painel do cliente** | **não**: é o "painel da clínica" | `README.md` e `docs/mapa/` |
| 25 a 29 | Controle do teste grátis, API para extensões, Avisos de eventos, Envio de mensagens, Entrada do painel | sim | — |
| 30 | Financeiro - Cobrança Asaas | sim | — |
| 31 | Financeiro - Gestão de assinantes | ok, interno | "assinante" só aparece aqui (31 vezes no sistema) |
| 32 | Financeiro - Pagamento das consultas | sim | — |
| 40, 41 | Site - Mini teste; Site - E-mail e formulário | sim | o formulário da AVX já saiu do 41 (DEC-229) |

O 04, o 10 e o 24 chamam outros workflows **pelo id** (`mode: "id"`), com o nome só guardado ao lado
(`cachedResultName`). Renomear um workflow não quebra a chamada, mas o nome guardado fica velho até ser trocado. E o
`despublicar_n8n.mjs` só arquiva um workflow quando o id **e** o nome somem juntos: trocar só o nome do arquivo é seguro.

### 2.2 Nós

**Regra que vale (`CLAUDE.md`):** em português, começando pelo que faz; avisos internos `Notificar (assunto)`; webhooks
`Webhook` ou `Webhook (assunto)`.

| Grupo | Quantos | No padrão | Fora do padrão |
|---|---|---|---|
| `Notificar (…)` | 83, em 23 workflows | 83 | 0 |
| Webhooks (entrada) | 27 | 20 | 7: `00 Receber do GitHub` (`n8n/00…json:8`), `02 Receber aviso` (`n8n/02…json:8`), `10 Acionar equipe (webhook)`, `10 Avaliação (webhook)`, `30 Cobrar agora`, `30 Link de pagamento`, `41 Formulário do site` |
| Agendamentos | 19 | 14 ("A cada N minutos", "Todo dia às…") | 5: `21 De 10 em 10 minutos`, `23 De 5 em 5 minutos` (`:412`), `23 De 10 em 10 minutos (vigiar conexão)` (`:1403`), `25 De hora em hora`, `23 Uma vez por dia (grupos)` |
| Notas (post-it) | 27 | — | 2 jeitos: `Leia-me` (14), `Nota: assunto` (13); 13 workflows sem `Leia-me` (10, 11, 12, 13, 20 a 24, 30, 31, 40, 41) |
| Ferramentas da IA (10 e 13) | 35 | — | em `minusculas_com_traco` (`horarios_livres`, `ver_grade`…): **exceção certa**, é o nome que a IA lê |
| Perguntas (Se/Escolha) | 176 | terminam com "?" | ok |
| Começam por substantivo | ~100 | — | "Porteiro" (6 workflows), "Config" (`n8n/31…json:53`), "Agenda Postgres", "Indicadores Postgres", "Resultado: …", "Contatos antigos: estado" |

**Mais de um verbo para a mesma coisa** (não é erro; mostra que não há regra):

| Ação | Verbos usados (nº de nós) |
|---|---|
| ler do banco ou de um serviço | Ler (50), Buscar (15), Achar (12), Pegar (10), Reler (5), Procurar (1) [contagens aproximadas] |
| mandar | Enviar (30), Mandar (9) |
| guardar | Gravar (31), Registrar (24), Salvar (1) |
| conferir | Conferir (19), Validar (7), Verificar (1), Checar (1) |

**Maiúsculas no meio:** `30 Marcar Pago` (`:1177`), `41 Filtrar e Extrair ID` (`:26`), `41 Buscar E-mail Completo`
(`:39`).

**Nome velho:** `10 Notificar (Precisam de você)` (`n8n/10…json:3269`), com o texto "🙋 Precisam de você:" (`:3295`). O
nome do bloco virou "Precisa de você" na DEC-187; o site já não tem "Precisam" em lugar nenhum, o sistema ainda tem em
3 workflows (10, 24, 29), no `CLAUDE.md:41`, em 6 documentos vivos e em 3 cenários.

### 2.3 Tabelas, colunas e funções do SQL

**Tabelas (76).** Todas em português, minúsculas, com `_`. Quase todas no plural (`agendamentos`, `pacientes`). Exceções
de número, todas com sentido: `cadastro`, `mini_teste`, `estado_workflows`, `central_acesso`, `central_config`,
`fila_espera`, `clinica_ultimo_envio`. Prefixos por área: `central_*` (17), `painel_*` (7), `api_*` (3), `avisos_*` (3),
`pagamentos_*` (2).

**Colunas (890).**

| Caso | Onde | Comentário |
|---|---|---|
| `cliente_id` em **47 tabelas** | todas as tabelas da clínica | o valor é o código da clínica (`CLI-NNN`, e `RX-TESTE-INTERNA` na clínica de teste) |
| `clinica` | só `mini_teste` e `pedidos_demonstracao` | aqui é o **nome** digitado no site, não o código |
| `conta_id` | `agendamentos`, `fila_espera`, `documentos_recebidos`, `atendimento_chamados` (`sql/historico/01_agendamentos.sql:21`) | é a conta **do Chatwoot**; "Conta" no painel é outra coisa (a tela Conta, `conta_exclusoes`) |
| `token_autoedicao` | `cadastro` (`sql/historico/11_cadastro_faq_nichos.sql:92`) | nome do painel antigo ("autoedição"); hoje é só a chave interna da clínica (DEC-212, DEC-213) |
| `cadastro` com colunas em inglês ou da planilha | `trial_fim` (`:97`), `trial_aviso`, `valor_setup` (`:26`), `data_golive` (`:27`), `website_token` (`:34`), `inbox_id*`, `buffer_min`, `followup_horas`, `row_number` (`:9`), 15 colunas que começam com `_` (`_user_agent` `:80`, `_cep`, `_uf`…) | o `cadastro` nasceu da planilha: 171 colunas, todas texto |
| `status` × `situacao` × `estado` | `status` em 9 tabelas; `situacao` em 4 (`assistente_propostas`, `central_ia_propostas`, `conversas_envios`, `pagamentos_consulta`); `estado` em `central_whatsapp` | três palavras para a mesma ideia |
| `pagamento_link` × `link_pagamento` | `cadastro.pagamento_link`, `cadastro.func_pagamento_link`, `tipos_consulta.link_pagamento` | ordem trocada |
| `criado_em` (32) × `criada_em` (5) | `api_chaves`, `*_sessoes`, `*_propostas` | **não é erro**: concorda com o gênero (a sessão, a chave) |

**Funções (304 `rx_*` + 2 sem prefixo).** O `rx_` vale em todas, menos `feriado_nome` e `pascoa`. A Central tem 97
`rx_central_*` (e 17 `rx_central_ia_*`), o painel 49 `rx_painel_*`. Casos para olhar:

| Caso | Funções |
|---|---|
| verbo × substantivo | `rx_central_mascara` × `rx_painel_mascarar` × `rx_central_ia_mascarar` |
| quase iguais | `rx_central_nivel`, `rx_central_niveis`, `rx_central_conferir_nivel`; `rx_painel_novo_codigo` × `rx_painel_codigo_criar` |
| a versão no nome | `rx_termos_vigente_v7`, `_v8`, `rx_termos_v7_data`, `_v8_data`, `_v9_data`, `rx_central_termos_v9` (fazem sentido: são as regras de cada versão) |
| nome que não diz o que faz | `rx_token_28` (sorteia 28 letras para os tokens) |
| "cliente" × "clínica" | `rx_central_cliente`, `rx_painel_cliente`, `rx_central_tela_clientes` × `rx_clinica_apagar`, `rx_central_clinicas` |
| "teste" | `rx_teste_novo`, `rx_teste_libera` (teste grátis) × `rx_clinica_teste_remover` (clínica de teste) |

No banco não sobrou nenhuma função que cite o Telegram. Só duas notas históricas: `rx_central_extra` ("sql/114
(DEC-229): sem o assunto avx") e o comentário da `rx_limpeza_prazos`.

### 2.4 Arquivos do site (`rxsync`)

| Peça | Regra que vale | Exceções |
|---|---|---|
| Páginas | endereço publicado não muda (regra dos guias) | duas formas convivem: `contratar.html`, `teste.html`, `conta-excluir.html` na raiz e pastas `painel-da-clinica/`, `guias/…/`. **Não mexer**: são endereços públicos e do Google |
| `painel/fonte/`, `central/fonte/` | `NN_assunto.js`, montados pelos `*_montar.mjs` | os dois têm um `10_assistente.js` (com assuntos diferentes); ok, pastas separadas |
| `scripts/` (61) | `<página>_<assunto>.mjs` | `csp_teste.mjs` (o que os testes de CSP têm em comum, usado por 12 arquivos) × `teste_csp.mjs` (o teste da página `teste.html`): nomes espelhados para coisas diferentes. `painel_da_clinica.mjs` testa a **página pública** `/painel-da-clinica/`, não o painel, mas entra na leva `painel_*` que o GitHub também roda no Safari. `painel_precisam.mjs` tem o nome velho do bloco |
| `assets/` | português, `-` | `assets/css/` e `assets/ancora/` para estilos; `termos-2026-10-v1.css` a `v3` (as versões seguintes usam outro estilo); ok |
| caminho do painel no n8n | — | o painel chama `/webhook/autoedicao` (`painel/fonte/01_base.js:4`; nó em `n8n/24…json:18`): o nome do painel antigo |

### 2.5 Documentos

| Peça | Regra que vale | Exceções |
|---|---|---|
| `docs/mapa/` | um arquivo por assunto | `painel.md` (o painel de hoje) × `painel-novo.md` (o rebranding de outubro e o **dicionário de nomes**). O "novo" já não diz nada: só existe um painel. Mas `painel-novo.md` é citado 106 vezes em 27 arquivos do sistema e 15 vezes em 11 do site |
| planos e relatórios | `AAAA-MM-DD-assunto.md` | `docs/projeto-1-gestao-inteligente.md` (sem data) |
| índice da pasta | — | `README.md` (raiz, `docs/mapa/`, `docs/lgpd/`) × `LEIA-ME.md` (`sql/historico/`, `docs/auditorias/`, `docs/pente-fino/`, e no site `guias/_fonte/`). Os outros repositórios do Jean usam `LEIA-ME.md` |

### 2.6 Os casos duplos

**Uma coisa com mais de um nome:**

| Coisa | Nomes de hoje | Onde | Quantos |
|---|---|---|---|
| a Central | "Central RXSync", "Central", "Central do administrador", "painel do administrador", "painel admin" | workflow 04; `sql/027_central.sql:1`; `README.md:17`; `CLAUDE.md:13` (o bloco do `saas-standards`); `docs/mapa/central.md:5`, `sistema.md:7`, `site.md:44`, `README.md:26`, `lgpd/controladora.md:220` | "Central RXSync" 371 vezes (sistema) e 34 (site); os outros 3 nomes, 17 vezes em 14 arquivos do sistema e 0 no site |
| o painel | "painel", "painel da clínica", "Painel RXSync" (e-mails), "Painel do cliente" (workflow 24), "painel novo", "autoedição" | workflow 24; `token_autoedicao`; `/webhook/autoedicao`; `painel-novo.md` | "Painel do cliente" 7 vezes vivas em 7 arquivos; "autoedição" 8 vezes |
| a clínica | "clínica" (tudo que a clínica lê), "cliente" (`cliente_id`, área "Clientes", Central › Clientes), "cadastro" (a tabela), "assinante" (o 31), "conta" | todo lugar | `cliente_id`: 2.492 vezes vivas em 506 arquivos do sistema e 298 em 13 do site |
| a IA do dono | "Assistente de gestão" (dicionário, painel, e-mails) × "Assistente do dono" (workflow 13, nós, colunas `assistente_dono_ativa`, `dono_*`, caminho `/assistente-dono`) | 13; `cadastro` | "Assistente do dono" 12 vezes vivas em 9 arquivos do sistema e 2 do site |
| a taxa de R$ 999 | "Implantação completa" (dicionário) × "taxa de implantação" × "setup" | `cadastro.valor_setup`, `aceites_registro.valor_setup`, `asaas_taxa_id`, `rx_taxa_implantacao`, `precos.plano = 'implantacao'` (`sql/046…:98`), nó "Taxa avulsa criada" | "setup" 126 vezes no sistema |
| o teste grátis | "Teste grátis" × "trial" × "Em teste" | `trial_fim`, `trial_aviso`, workflow 25 | "trial" 176 vezes no sistema, 8 no site (só nome de campo) |
| o resumo do paciente | "Resumo do paciente" (o botão, `painel/fonte/10_assistente.js:131`) × "Resumo da conversa" (a legenda na Agenda, `07_agenda.js:198`) × "briefing" (`func_briefing`, `agendamentos.briefing`) | painel e banco | **o cliente vê os dois primeiros** |
| a Lista de espera | "Lista de espera" (dicionário) × "fila de espera" (workflow 11, `fila_espera`) | — | o painel ainda aceita "Fila de espera" na busca (`11_conta.js:169`) |
| "Precisa de você" | "Precisa de você" (DEC-187) × "Precisam de você" | seção 2.2 | 59 vezes no sistema, 0 no site |
| as credenciais | "Asaas Sandbox" vai guardar a chave **de produção** (C-04, passo 7); "Evolution API" é também a senha do `/notificar` | 25 nós (24, 25, 30, 31); 110 nós em 24 workflows | a da Evolution já tem conserto na etapa 6 da #94 |

**Um nome para mais de uma coisa:**

| Nome | As coisas | Onde |
|---|---|---|
| "aviso" | (1) aviso interno à Central (o `/notificar`, o 02, `central_avisos`, Central › Avisos); (2) aviso de evento ao sistema da clínica, Enterprise (o 27, `avisos_destinos`, `avisos_saida`, `rx_aviso_*`); (3) mensagem ao paciente ("Enviar aviso" no 14, 25 e 27); (4) e-mail do Asaas à clínica (`asaas_sem_avisos`); (5) `avisos_internos_dia` (o teto do 40) | `n8n/`, `sql/` |
| "notificar" / "notificação" | o verbo dos nós `Notificar (…)` = aviso interno; o substantivo "Notificações" = o aviso no aparelho (push, `painel_push`, `central_push`) | os dois juntos no 02 ("A cada hora (chave das notificações)") |
| "teste" | teste grátis; clínica de teste (`interna`); "Atendendo só no teste" (`inbox_id_teste`); mini teste (40); `teste.html`; receptor de teste da API (`avisos_teste_recebidos`); conta do Reservio só de teste; o sandbox do Asaas; os testes automáticos | todo lugar; o dicionário já separa os que a clínica vê |
| "briefing" | o resumo de cada paciente (`func_briefing`, `agendamentos.briefing`) **e** o resumo da agenda do dia para o dono (`briefing_horario`, `briefing_dias`, a nota "Nota: briefing" do 13) | `painel/fonte/04_campos_dados.js:60`, `:65` |
| "nota" | o post-it do n8n; a nota da pesquisa (`pesquisa_nota`, "Nota baixa?"); a nota interna do Chatwoot ("Nota interna (avaliação)"); a nota fiscal ("Nota configurada", "Emitir nota da taxa") | 10, 30 |
| "conta" | a conta do Chatwoot (`conta_id`); a tela Conta do painel; a exclusão da conta (`conta_exclusoes`); a conta do Asaas | banco e painel |
| "cadastro" | a tabela das clínicas; o workflow 20 (a contratação); o cadastro do paciente | `sql/`, `n8n/` |
| "dono" | o papel do dono no painel (dono × equipe) e a IA de gestão ("assistente do dono") | `painel_usuarios.papel`; 13 |
| "chave" | o liga e desliga da Central (`central_config`); a chave da API (`api_chaves`); a chave do Asaas; a chave de cifra (`chave_integracao`) | banco |
| "demonstração" | o pedido de demonstração do site (o 41, `pedidos_demonstracao`, **fica**) × a demonstração por link (saiu, DEC-214) × a demonstração do antigo cliente Enterprise (saiu, DEC-221) | só os documentos históricos citam as que saíram |

**Nomes que citam coisas que saíram:**

| O que saiu | Onde ainda aparece (vivo) | Precisa mudar? |
|---|---|---|
| Telegram | nenhum workflow, nenhuma função; `privacidade.html:368` e `:370` (histórico de versões da Política), `docs/front/plano.md` (9), `docs/mapa/camadas.md:83` (um nome de arquivo SQL), `.github/backup-agora` (registro). Fora dos repositórios: a credencial do mensageiro antigo no n8n (tarefa C-06 do Jean) | não; a credencial sai pela C-06 |
| Prospecção | `n8n/04…json:16` e `:51` e `n8n/20…json` (comentários "saiu, DEC-224"); o `verificar.mjs` (as travas); 5 cenários de trava; `privacidade.html` (histórico); docs do mapa ("saiu em…") | não: são registro e trava |
| AVX | `verificar.mjs` (trava, linha 621); o cenário `04_avx_sql114_teste.sql`; docs do mapa e inventário | não |
| antigo cliente Enterprise, demonstração por link | o cenário `03_prazos_sem_demo.json`; docs do mapa ("saiu") | não |
| Supabase | só o bloco do `saas-standards` nos dois `CLAUDE.md` ("Sem Supabase") | não |

### 2.7 Os casos já anotados no B-05

| Caso | Situação em 02/12/2026 |
|---|---|
| a coluna `cadastro.token_autoedicao` | **aberto**: 67 vezes vivas em 37 arquivos do sistema (6 workflows, 25 cenários, o `verificar.mjs`, 4 páginas do mapa, o `CLAUDE.md`); 15 funções do banco e 1 índice. No site, 0 (o site usa o caminho `/autoedicao`, que é outro caso) |
| o nome do 02, "Notificações no Telegram" | **resolvido**: o 02 se chama "Sistema - Avisos" |
| as notas do 12 que citam o Telegram | **resolvido**: o 12 não cita mais |
| a nota do 50 sobre créditos | **resolvido**: o 50 saiu (DEC-224) |
| a nota "Sair do sandbox" do 30 com "24 nós" | **aberto**: `n8n/30…json:1756` diz "24, em 4 workflows: 24 tem 4, 25 tem 3, 30 tem 8 e 31 tem 9"; contado hoje, o 30 tem 9 e o total é **25** |

---

## 3. Proposta do padrão (etapa 2), para o Jean aprovar

**Princípio:** quanto menos mudar, melhor. Nada que a clínica vê muda sem pedido do Jean. Os nomes grandes e antigos
viram **exceção escrita**, não troca. Uma regra curta por peça:

| Peça | Regra proposta | O que muda | Quanto |
|---|---|---|---|
| **Workflow** | `NN - Área - Nome`; o nome usa o nome do dicionário quando ele existe | 04 → "Central RXSync"; 05 → "Coleta da Central"; 13 → "Assistente de gestão"; 24 → "Painel da clínica". Ficam: as áreas (a área "Clientes" bate com Central › Clientes), o 10, o 11, o 31 | 4 arquivos renomeados e ~32 citações vivas em ~22 arquivos (README, mapa, `CLAUDE.md`, 2 do site) |
| **Nó** | o verbo do que faz, com 4 verbos certos: **Ler** (banco ou serviço), **Enviar**, **Gravar**, **Conferir**; pergunta termina com "?"; minúscula depois da primeira palavra, menos nome próprio | só os nós da linha de baixo; os ~60 "Buscar", "Achar", "Mandar", "Validar" ficam (trocar seria muito para pouco). A regra vale para nó novo | 3 maiúsculas |
| **Webhook** | `Webhook` ou `Webhook (assunto)`, sem exceção | os 7 da seção 2.2 | 7 nós; ~46 citações nos workflows (as `$('…')` e as ligações) e ~42 nos cenários |
| **Agendamento** | "A cada N minutos", "A cada hora", "Todo dia às HhMM" | 5 nós | 5 nós (o "Uma vez por dia (grupos)" do 23 roda às 4h: vira "Todo dia às 4h") |
| **Nota (post-it)** | a nota principal se chama `Leia-me`; as outras, `Nota: assunto` | a nota principal de 8 workflows (10, 11, 12, 13, 23, 30, 31, 40) | 8 nós. Os 5 sem nota (20, 21, 22, 24, 41) ganham `Leia-me` só se o Jean quiser: é escrever, não renomear |
| **Nós de IA** | as ferramentas da IA em `minusculas_com_traco` (é o nome que a IA lê) | nada: exceção escrita | 0 |
| **Tabela** | português, minúsculas, `_`, no plural; prefixo da área (`central_`, `painel_`, `api_`) | nada; `cadastro` fica (exceção: "a tabela das clínicas") | 0 |
| **Coluna** | português, minúsculas, `_`; `*_em` para data e hora (concordando: `criada_em`); `situacao` em tabela nova | só `token_autoedicao` → **`chave_interna`** (sugestão). Ficam como exceção escrita: `cliente_id` ("o código da clínica"), `conta_id` ("a conta do Chatwoot"), as colunas da planilha no `cadastro` e os `status` de hoje | 1 SQL (renomear a coluna, recriar 15 funções e 1 índice, como o `sql/110` fez com o aviso) + 6 workflows + 25 cenários + `verificar.mjs` + 4 do mapa + `CLAUDE.md`: ~67 trocas em 37 arquivos |
| **Função** | `rx_` + área + assunto + verbo (`rx_painel_equipe_convidar`); verbo no infinitivo | nada agora; função nova segue a regra. `rx_central_mascara` só muda se outro PR já recriar a função | 0 |
| **SQL e cenário** | `NNN_assunto.sql`; `NN_assunto.json` | nada | 0 |
| **Página do site** | endereço publicado nunca muda | nada | 0 |
| **Script do site** | `<página>_<assunto>.mjs`; ajudante comum termina em `_comum` | `csp_teste.mjs` → `csp_comum.mjs` (sugestão) | 1 arquivo e 12 `import` |
| **Caminho de webhook** | minúsculas com `-` | `/autoedicao` fica (exceção escrita), salvo decisão do Jean (Q-265-4) | 0 |
| **Documento** | português, `-`; plano e relatório com data; `LEIA-ME.md` para pasta nova (`README.md` fica na raiz, no `docs/mapa/` e no `docs/lgpd/`) | nada; `painel-novo.md` fica (custo de 121 links) | 0 |
| **Credencial do n8n** | o nome diz o serviço e o dono, nunca o ambiente | "Asaas Sandbox" → "Asaas RXSync", no PR da troca para a produção (B-02), quando a chave muda; "Evolution API" como senha do `/notificar` sai na etapa 6 da #94 | 25 nós, junto com o B-02 |

**Palavras (para o dicionário, `docs/mapa/painel-novo.md`, seção 2).** O dicionário de hoje não tem linhas para estas;
a proposta é acrescentar 6:

| Coisa | Nome que vale | Fica como exceção |
|---|---|---|
| o painel do administrador | **Central** (e "Central RXSync" quando precisa do nome inteiro) | "painel admin" no bloco do `saas-standards` (não é deste repositório) |
| a clínica | **clínica** em tudo o que a clínica lê; **cliente** só na Central e no código (`cliente_id`, área "Clientes") | `cadastro`, "assinante" (o 31) |
| o aviso que vai à Central | **aviso interno** (o nó: `Notificar (…)`) | — |
| o aviso no aparelho | **notificação** | — |
| o aviso ao sistema da clínica (Enterprise) | **aviso de evento** | as tabelas `avisos_*` |
| o resumo de cada consulta e o da agenda | **resumo do paciente** e **resumo da agenda** | as colunas `briefing*` |

**Os pacotes (etapa 3), em ordem, depois da Fase 4:**

| Pacote | O que leva | PRs |
|---|---|---|
| A, só documentos | o dicionário com as 6 linhas, a DEC do padrão e a lista de exceções | 1 (pode ir já, seção 4) |
| B, nomes do n8n | os 4 nomes de workflow, os 7 webhooks, os 5 agendamentos, as 8 notas, as 3 maiúsculas, o "Notificar (Precisa de você)", os "24 nós" → "25" | 1 no sistema (com a cópia do n8n antes) e 1 no site (as 2 citações) |
| C, `token_autoedicao` | o SQL, os 6 workflows, os cenários, o mapa | 1 |
| D, site | `csp_teste.mjs` e, se o Jean quiser, o "Resumo da conversa" | 1 |
| E, credencial do Asaas | junto com o B-02 | 0 (vai no B-02) |

Total: **4 ou 5 PRs**, dentro dos "2 a 5" do plano de zerar.

---

## 4. O que depende da Fase 4

**Como a Fase 4 mexe:** o PR 3 troca o endereço do Chatwoot em 10 workflows e o da Evolution em 7; o PR 5 troca o
endereço do n8n em **24 workflows** (o PR 5 da Fase 4; somando os PRs 3, 5 e 6, são 26 dos 27), em 4 cenários, no `verificar.mjs`, nas 5 páginas do
site, no painel, na Central, nos 2 `sw.js`, no `csp.mjs` e em 33 testes do site; o PR 6 mexe de novo no 10 e no
`verificar.mjs`; e o banco `rxsync` é **montado do zero pelos `sql/`** e recebe as linhas do banco antigo **tabela por
tabela, coluna por coluna** (4.4 a 4.7 do plano). Durante as janelas, nada mais é mergeado e nenhuma cópia do n8n roda.

| Renomeação | Espera a Fase 4? | Por quê |
|---|---|---|
| Pacote A (dicionário, DEC do padrão) | **não** | só `docs/mapa/painel-novo.md` e `docs/decisoes.md`; nenhum PR da Fase 4 mexe no `painel-novo.md`. A DEC entra no topo do `decisoes.md`: basta abrir o PR depois do PR 2 da Fase 4 ou rebasear |
| Pacote B (nomes do n8n) | **sim, até o PR 6** | os PRs 3, 5 e 6 mexem em 26 dos 27 workflows; renomear nó antes mudaria as mesmas linhas (as `$('Nome')`, as ligações) e a conferência da 5.4 compara os workflows com a lista guardada antes da janela. E o pacote precisa de uma cópia do n8n antes, que não pode rodar nas janelas |
| Pacote C (`token_autoedicao`) | **sim, até o PR 7** | um SQL que renomeia coluna entre a montagem e a cópia quebraria a cópia (ela casa as colunas pelo nome) e a conferência da 4.7; a volta atrás até o ponto sem volta (6.5 do plano) também copia pelo nome das colunas. Depois da Fase 4, vira um SQL comum aplicado pelo 00 |
| Pacote D (script do site) | **sim, até o PR 5** | o PR 5 mexe nos 33 testes do site, e o `csp_teste.mjs` é importado por 12 deles |
| Pacote E (credencial do Asaas) | **não depende** | vai no B-02 (a troca para a produção), que é da trilha do Jean. Só não pode ser feito durante uma janela |
| Caminho `/autoedicao` (se o Jean quiser mudar) | **sim, até o PR 5, e depois em par** | o PR 5 já troca o endereço do painel e o `sw.js`; trocar o caminho junto misturaria dois assuntos num PR que tem de ser mergeado dentro da janela |
| Tabelas e funções (nenhuma proposta) | — | se o Jean quiser algo aqui, só depois do PR 7 e do snapshot do dia |

**Pela ordem do plano de zerar,** a etapa 9b (os pacotes) já esperava a #223 fechada. Com a Fase 4 no meio, a ordem
sugerida é: Pacote A agora (com a aprovação do padrão, D-09); Pacote E junto com o B-02; B, D e C depois do PR 7 da
Fase 4 e da #223.

---

## 5. Questões para o Jean (respondidas: DEC-239)

Todas respondidas pelo Jean em 02/12/2026, com a sugestão aprovada: Q-265-1 a Q-265-11 → DEC-239. O texto abaixo fica
como registro.

- **Q-265-1. Aprova o padrão da seção 3** (as regras curtas, as exceções escritas e as 6 linhas novas do dicionário)?
  *Sugestão:* sim; é a D-09 do plano de zerar.
- **Q-265-2. `cliente_id` fica?** Mudar para `clinica_id` seria trocar ~2.800 vezes em ~520 arquivos e recriar 157
  funções, com o banco recém-montado. *Sugestão:* fica, como exceção escrita ("o código da clínica").
- **Q-265-3. Que nome para a `token_autoedicao`?** *Sugestão:* `chave_interna` (é o que ela é desde a DEC-212), no
  Pacote C, depois da Fase 4. A outra opção é deixar como está, com uma nota no mapa.
- **Q-265-4. O caminho `/webhook/autoedicao` do painel muda?** A clínica não o vê, mas um painel guardado na Tela de
  Início com a versão velha chamaria o caminho antigo. *Sugestão:* fica, como exceção escrita.
- **Q-265-5. Os 4 nomes de workflow (04, 05, 13 e 24) mudam?** *Sugestão:* sim, no Pacote B ("Central RXSync",
  "Coleta da Central", "Assistente de gestão", "Painel da clínica"). Os caminhos `/assistente-dono` e as colunas
  `dono_*` ficam.
- **Q-265-6. "Resumo do paciente" × "Resumo da conversa":** o painel usa os dois nomes para a mesma coisa (o botão e a
  legenda na Agenda). A clínica vê. *Sugestão:* a legenda passa a "Resumo do paciente", no Pacote D, se o Jean pedir.
- **Q-265-7. O aviso interno "🙋 Precisam de você:" e o nó do 10:** só o Jean vê (Central › Avisos). *Sugestão:* passam
  a "Precisa de você" no Pacote B, com o `CLAUDE.md` e os documentos vivos.
- **Q-265-8. A credencial "Asaas Sandbox"** vai guardar a chave de produção (passo 7 da C-04). *Sugestão:* renomear para
  "Asaas RXSync" no PR do B-02, junto com a troca da chave.
- **Q-265-9. Os verbos dos nós:** fixar 4 verbos (Ler, Enviar, Gravar, Conferir) só para nó novo, sem trocar os ~60 de
  hoje? *Sugestão:* sim, só para nó novo.
- **Q-265-10. `README.md` × `LEIA-ME.md`:** os dois ficam e pasta nova usa `LEIA-ME.md`? O `README.md` aparece sozinho
  quando se abre a pasta no GitHub do iPad; o `LEIA-ME.md` não. *Sugestão:* ficam os dois, como estão hoje.
- **Q-265-11. A nota "Sair do sandbox" do 30** está com a conta velha (24 nós; são 25). *Sugestão:* corrigir no Pacote B,
  ou já no B-02 se ele vier antes, porque a nota é o passo a passo da troca.

**Não tenho certeza de:** se algum painel instalado na Tela de Início ainda guarda a versão que chama `/autoedicao` depois da
troca do `sw.js` no PR 5 da Fase 4 (Q-265-4).
