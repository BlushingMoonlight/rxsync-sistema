# Os nomes de hoje (levantamento da #265, etapa 1)

**O que é:** a lista dos nomes do sistema como estão na `main` de 07/12/2026, com as inconsistências contadas e
exemplos. **Para quem:** o Jean, antes de aprovar a [proposta do padrão](proposta.md), e quem for fazer os pacotes de
renomeação depois. **Só relatório: nada foi renomeado.**

**De onde parte:** o [relatório de 02/12/2026](../auditorias/2026-12-02-levantamento-nomes-265.md) (as etapas 1 e 2
da primeira vez, aprovadas na [DEC-239](../decisoes.md#dec-239)). Este documento refaz as contas na `main` de hoje,
depois da Fase 4 (concluída em 04/12), da Maria, do cadastro progressivo e do chat do site, e diz o que mudou desde
então. O detalhe de cada caso antigo (onde aparece, linha por linha) continua no relatório de 02/12.

**Base:** `rxsync-sistema` `e45e269` e `rxsync` `f9f1ea7` (07/12/2026). O banco foi contado num banco-modelo montado do
zero com a `instalacao/`, o `sql/historico/` e todos os `sql/` até o 145 (sem o 140), como o
`rodar_cenarios.mjs --modelo`. "Vivo" quer dizer fora dos documentos históricos (`docs/decisoes.md`,
`docs/auditorias/`, `docs/planos/`, `docs/pente-fino/`, `docs/front/plano.md`) e dos `sql/` já aplicados, que nunca se editam.

---

## 1. Resumo

| Peça | Hoje (07/12) | Em 02/12 | No padrão | Fora do padrão |
|---|---|---|---|---|
| Workflows | 30 | 27 | 30 no formato `NN - Área - Nome`, arquivo com o mesmo nome | 4 nomes que não batem com o dicionário (04, 05, 13, 24) |
| Nós | 1.086 | 1.009 | — | ver as linhas de baixo |
| `Notificar (…)` | 98 | 83 | 98 | 0 |
| Webhooks | 29 | 27 | 22 | 7 |
| Agendamentos | 20 | 19 | 14 | 6 (um novo: "Todo minuto", do 44) |
| Notas (post-it) | 30 | 27 | 17 `Leia-me`, 13 `Nota: …` | 13 workflows sem `Leia-me` |
| Tabelas | 84 | 76 | 84 em português, minúsculas, `_` | `cadastro` (exceção escrita) |
| Colunas | 983 | 890 | quase todas | os casos da seção 4 |
| Funções | 364 `rx_*` + 2 sem prefixo | 304 + 2 | 364 com `rx_` | `feriado_nome` e `pascoa`; pares parecidos |
| Arquivos SQL | 143 | 114 | todos `NNN_assunto.sql` | 0 |
| Cenários | 915 | 759 | todos `NN_assunto` | 0 |
| Scripts do site | 69 | 61 | quase todos `<página>_<assunto>.mjs` | `csp_teste.mjs` × `teste_csp.mjs`; `painel_precisam.mjs` |

**O que mais importa:**

1. **O que foi feito com regra automática ficou no padrão.** Os 15 `Notificar (…)` novos, os 3 workflows novos (44 a
   46) e os 29 arquivos SQL novos seguem a regra, porque o `verificar.mjs` confere esses três.
2. **O que a regra só escrevia, sem conferência, escorregou.** A DEC-239 disse `situacao` para tabela nova; duas
   tabelas novas usaram `estado` (`maria_saida`, `leads_marcas`). O 44 trouxe um agendamento "Todo minuto", quando os
   outros dizem "A cada minuto".
3. **Nenhum caso aberto em 02/12 foi renomeado**, como combinado (os Pacotes B, C e D esperavam a Fase 4). Dois se
   resolveram por outros PRs: a legenda "Resumo da conversa" (DEC-273) e as funções dos Termos com a versão no nome
   (DEC-290).
4. **A Fase 4 terminou em 04/12:** o motivo para esperar não existe mais. Os pacotes podem começar com o ok do Jean.

---

## 2. Workflows

Os 30 estão no formato `NN - Área - Nome` e o arquivo tem o mesmo nome (o `verificar.mjs` confere).

| Nº | Nome de hoje | Nome do dicionário (DEC-239) | Citações vivas no sistema |
|---|---|---|---|
| 04 | Sistema - Central do administrador | **Central RXSync** | 6, em 6 arquivos |
| 05 | Sistema - Coleta da central | **Coleta da Central** | 6, em 6 arquivos |
| 13 | Atendimento - Assistente do dono | **Assistente de gestão** | 12, em 9 arquivos (e 2 no site) |
| 24 | Clientes - Painel do cliente | **Painel da clínica** | 7, em 7 arquivos |

Os novos (44 "Avisar a Maria", 45 "Chat da Maria", 46 "Pessoa que saiu da Maria") estão na faixa 40–49 e no formato.
O nome da Maria fica só no nome interno: a janela do site diz "RXSync" e "Atendimento automatizado" (DEC-291). O 04, o
10, o 13 e o 24 chamam outros workflows pelo id, com o nome só guardado ao lado: renomear não quebra a chamada.

## 3. Nós

| Grupo | Quantos | Fora do padrão (exemplos) |
|---|---|---|
| Webhooks | 29 | 7, os mesmos de 02/12: `00 Receber do GitHub`, `02 Receber aviso`, `10 Acionar equipe (webhook)`, `10 Avaliação (webhook)`, `30 Cobrar agora`, `30 Link de pagamento`, `41 Formulário do site` |
| Agendamentos | 20 | 6: `21 De 10 em 10 minutos`, `23 De 5 em 5 minutos`, `23 De 5 em 5 minutos (vigiar conexão)`, `23 Uma vez por dia (grupos)`, `25 De hora em hora`, **`44 Todo minuto`** (novo) |
| Notas | 30 | 13 workflows sem `Leia-me`: 8 com a nota principal como `Nota: …` (10, 11, 12, 13, 23, 30, 31, 40) e 5 sem nota (20, 21, 22, 24, 41) |
| Maiúsculas no meio | 3 | `30 Marcar Pago`, `41 Filtrar e Extrair ID`, `41 Buscar E-mail Completo` |
| Nome velho | 1 | `10 Notificar (Precisam de você)`, com o texto "🙋 Precisam de você:" (o bloco é "Precisa de você" desde a DEC-187) |
| Nota com conta velha | 1 | "Sair do sandbox" do 30 diz "24 nós"; são 25 (24 tem 4, 25 tem 3, 30 tem 9, 31 tem 9) |

**Verbos para a mesma ação** (a DEC-239 fixou os 4 primeiros só para nó novo; os de hoje ficam):

| Ação | Hoje |
|---|---|
| ler | Ler 60, Buscar 16, Achar 12, Pegar 10, Reler 1, Procurar 1, Consultar 1 |
| enviar | Enviar 31, Mandar 12 |
| gravar | Gravar 35, Registrar 24, Guardar 3, Salvar 1 |
| conferir | Conferir 21, Validar 6, Verificar 1, Checar 1 |

## 4. Banco: tabelas, colunas e funções

**Tabelas (84).** As 8 novas desde 02/12 seguem a regra: `chat_pedidos`, `conta_codigos`, `leads_marcas`,
`maria_bloqueados`, `maria_saida`, `maria_saiu_recebidos`, `termos_avisos`, `termos_versoes`.

**Colunas (983).**

| Caso | Hoje | Situação |
|---|---|---|
| `cliente_id` (o código da clínica) | 49 tabelas (eram 47) | exceção escrita (DEC-239) |
| `token_autoedicao` | 1 coluna; 16 funções e 1 índice no banco; 72 citações vivas em 46 arquivos (6 workflows, 32 cenários, `verificar.mjs`, 4 páginas do mapa, `CLAUDE.md`, `docs/testes/` e `scripts/historico/`) | **aberto**: vira `chave_interna` no Pacote C |
| `status` × `situacao` × `estado` | `status` em 9 tabelas, `situacao` em 4, `estado` em 3 (eram 9, 4 e 1) | **novo desvio**: `maria_saida.estado` e `leads_marcas.estado` são de depois da regra |
| `conta_id` (a conta do Chatwoot) | 4 tabelas | exceção escrita; "conta" agora também é a conta da clínica do cadastro progressivo (`conta_codigos`, 15 funções `rx_conta_*`) |
| colunas da planilha no `cadastro` | 177 colunas (eram 171): `trial_fim`, `valor_setup`, `data_golive`, `website_token`, `inbox_id*`, 15 que começam com `_`… | exceção escrita |
| `utm_source`, `utm_medium`, `utm_campaign` | `chat_pedidos` | inglês de propósito: é o nome padrão da marcação de campanha; exceção |
| data e hora sem `_em` | 21 colunas (`inicio`, `fim`, `quando`, `desde`, `vale_ate`…) | ok: o nome diz o que é; a regra `*_em` vale para o momento em que algo aconteceu |
| `criado_em` (38) × `criada_em` (5) | concorda com o gênero | não é erro |

**Funções (364 `rx_*` + `feriado_nome` e `pascoa`).** Os casos de 02/12 continuam (`rx_central_mascara` ×
`rx_painel_mascarar`; `rx_painel_novo_codigo` × `rx_painel_codigo_criar`; `rx_token_28`; `rx_central_cliente` ×
`rx_central_clinicas`). Saíram as funções com a versão dos Termos no nome (DEC-290). Das novas, a maioria segue
`rx_` + área + assunto + verbo (`rx_chat_pedido_gravar`, `rx_conta_pedir`); algumas não terminam em verbo
(`rx_maria_gatilho_cadastro`, `rx_lead_quando`). Nenhuma proposta de renomear função: só função nova segue a regra.

## 5. Uma coisa com mais de um nome (o que mudou desde 02/12)

| Coisa | Nomes de hoje | Mudou? |
|---|---|---|
| a Central | "Central RXSync", "Central do administrador" (04), "Coleta da central" (05) | não |
| o painel | "painel da clínica", "Painel do cliente" (24), "autoedição" (`token_autoedicao`, `/webhook/autoedicao`) | não; o caminho fica (exceção) |
| a IA de gestão | "Assistente de gestão" × "Assistente do dono" (13) | não |
| o bloco de Hoje | "Precisa de você" × "Precisam de você" | 37 citações vivas em 17 arquivos do sistema (10, 24, 29, 7 cenários, `CLAUDE.md`, 6 documentos); 0 no site |
| a assistente das clínicas | "Assistente" (dicionário), "IA de atendimento" (10), "a Rúbia" (`CLAUDE.md`, o título do `docs/front/rubia-naturalidade.md`, `docs/front/plano.md`) | **novo**: nos cenários `10_naturalidade_*`, a clínica inventada é o "consultório da Dra. Ana Teste", e "Rúbia" é o nome que essa clínica dá à assistente na saudação (cada clínica dá o nome da sua); os documentos passaram a usar esse nome como se fosse o da assistente do produto |
| a credencial do Asaas | "Asaas Sandbox", que vai guardar a chave de produção | não; foi no B-02, e o nome ficou "Asaas" (DEC-390) |
| o resumo do paciente | "Resumo do paciente" × "Resumo da conversa" | **resolvido** (DEC-273) |

## 6. Site (`rxsync-website`)

| Caso | Hoje |
|---|---|
| `csp_teste.mjs` (o comum dos testes de CSP) × `teste_csp.mjs` (o teste da página `teste.html`) | aberto; 13 arquivos importam o `csp_teste.mjs` |
| `painel_precisam.mjs` | aberto: o nome velho do bloco |
| `painel_da_clinica.mjs` | testa a página pública, não o painel; fica (entra na leva `painel_*` que o GitHub roda no Safari) |
| `painel-novo.md` citado | 15 vezes em 11 arquivos do site, 40 em 18 do sistema; fica (DEC-239) |
| `/autoedicao` | 2 arquivos do site; fica (DEC-239) |

## 7. Como as contas foram feitas

- Workflows e nós: um script lê os 30 arquivos de `n8n/` e separa os nós pelo tipo (webhook, agendamento, nota) e pela
  primeira palavra do nome.
- Banco: `information_schema` e `pg_proc` no banco-modelo montado do zero (seção "Base").
- Citações: `git grep` fora dos documentos históricos e dos `sql/`, nos dois repositórios.
