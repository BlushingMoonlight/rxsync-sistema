# Planos

[← Mapa](README.md)

O que cada plano libera e onde o código confere isso. A coluna é `cadastro.plano`, em texto: o site grava `Essencial`
ou `Gestao`; o Enterprise é gravado à mão pela equipe.

**Desde a DEC-063, quem responde é o banco:** a função `rx_recursos(cadastro)` (`sql/029`) devolve, para cada
clínica, quais recursos estão liberados. Os workflows e as funções do banco perguntam a ela (ou à `rx_plano_enterprise`)
e não conferem mais o nome do plano; o `verificar.mjs` acusa um workflow que voltar a conferir o nome.

**Desde a DEC-102 (#75, `sql/046`), o plano tem uma regra só, a `rx_plano`:** devolve `essencial`, `gestao` ou
`enterprise` pelo começo do nome gravado (`gest…` = Gestão, `enterprise…` = Enterprise) e **qualquer outra coisa,
inclusive plano vazio ou desconhecido, vale como Essencial** (o mais restrito). A `rx_plano_essencial`, a
`rx_plano_enterprise`, a `rx_recursos`, a `rx_preco_oficial` e os workflows 24 e 30 (nome do plano na tela e nos
e-mails) perguntam a ela.

- Gestão e Enterprise somam todos os recursos do Gestão; o Enterprise soma API, avisos de eventos e envio de mensagens.
- O limite de "informações extras" segue a mesma regra (Essencial 500, Gestão 2.000, Enterprise 10.000 letras), a não
  ser que a clínica tenha um limite próprio (`limite_info_extra`, pela Central).
- **Ao descer para o Essencial** (painel, Central ou à mão), o gatilho `rx_cadastro_plano_desce` desliga os botões do
  Gestão (`func_documentos`, `func_fila`, `pesquisa_ativa`, `func_reconhecer`, `func_tipo_visita`, `func_empilhamento`,
  `func_preconsulta`, `func_medicos`, `func_retorno`, `func_reativacao` e `func_falta`), menos os de recurso liberado em vigor. Desde
  o `sql/173` (DEC-326), o `assistente_dono_ativa` fica: o assistente no painel é de todos os planos, e o WhatsApp e o
  resumo do dia param pelo recurso.
- **Liberação por clínica:** um recurso do Gestão pode ser liberado para uma clínica do Essencial pela Central
  (`recursos_liberados`, com motivo e data de fim opcional). Os do Enterprise (API, avisos de eventos, envio de
  mensagens) **não se liberam**: troca-se o plano. O botão `func_*` de cada recurso continua valendo por cima. Desde o
  `sql/209` (DEC-392), a Central libera também na clínica no teste grátis em curso, qualquer que seja o plano escolhido:
  a liberação fica marcada e, quando a clínica fica num plano sem o recurso, ele continua valendo, sem passo à mão; o
  aviso do dia 5 e o e-mail do fim do teste (`rx_teste_nao_inclui`) não o contam no que o plano "não inclui".

```mermaid
flowchart LR
  CAD[(cadastro.plano)] --> PL[rx_plano<br/>vazio = essencial]
  PL --> REC[rx_recursos]
  PL --> DESCE[gatilho: desceu para o Essencial<br/>desliga os botões do Gestão]
  LIB[(recursos_liberados<br/>em vigor)] --> REC
  TES[(teste grátis em curso)] -->|tudo do Gestão| REC
  REC --> W[10, 11, 13, 14, 24]
  ENT[rx_plano_enterprise] --> F[rx_api_*, rx_aviso_*, 28]
  C04[Central 04<br/>recurso_liberar] --> LIB
```

| Origem | Destino | O que passa |
|---|---|---|
| `cadastro.plano` | `rx_plano` → `rx_recursos` | Gestão ou Enterprise: todos os recursos do Gestão. Vazio ou desconhecido: Essencial. |
| `cadastro.plano` (mudou para o Essencial) | `rx_cadastro_plano_desce` | Os botões do Gestão ficam vazios, menos os de recurso liberado. |
| `recursos_liberados` | `rx_recursos` | Os recursos liberados para a clínica, enquanto não passar a data de fim nem forem revogados. |
| `cadastro.modalidade = 'teste'` (teste aceito depois do `sql/068`) | `rx_teste_libera` → `rx_recursos` | Durante o teste grátis novo, todos os recursos do Gestão e 2.000 nas informações extras, qualquer que seja o plano escolhido; nunca o Enterprise. No "Teste encerrado" (ou suspenso, cancelado, dados apagados), volta ao plano escolhido. Quem já estava em teste no dia do `sql/068` segue com o plano escolhido (DEC-166). |
| `rx_recursos` | 10, 11, 13, 14, 24 | Um `true`/`false` por recurso e o tamanho das informações extras (`info_extra`). |
| `rx_plano_enterprise` | `rx_api_chave_criar`, `rx_api_autorizar`, `rx_aviso_*`, 28 | Se a `rx_plano` diz `enterprise`. |
| Central (04) | `recursos_liberados` | Liberar ou revogar, com motivo, quem e quando (chave `liberar_recursos`, ligada desde o `sql/030`). |

## O que cada plano soma

```mermaid
flowchart LR
  E[Essencial<br/>R$ 299/mês] -->|tudo do Essencial +| G[Gestão<br/>R$ 599/mês]
  G -->|tudo do Gestão +| X[Enterprise<br/>sob consulta]
  E --- E1[Atendimento, agenda,<br/>lembretes, retomada,<br/>urgência, painel,<br/>assistente de gestão no painel,<br/>feriados, Reservio]
  G --- G1[Lista de espera, documentos,<br/>pesquisa e Google, pacientes,<br/>assistente de gestão no WhatsApp,<br/>médicos, pré-consulta, relacionamento]
  X --- X1[API, avisos de eventos,<br/>envio de mensagens]
```

| Origem | Destino | O que passa |
|---|---|---|
| Essencial | Gestão | Tudo do Essencial e os upgrades da tabela abaixo. Mesmo preço de implantação; troca pelo painel (no anual, só para cima). |
| Gestão | Enterprise | Tudo do Gestão e a API para extensões (26), os avisos de eventos (27) e o envio de mensagens (28). Contratação e troca só com a equipe. |

## Tabela: recurso × plano × onde o código confere

| Recurso | Essencial | Gestão | Enterprise | Onde o código confere |
|---|---|---|---|---|
| Atendimento por IA, respostas sobre a clínica, passagem para humano, autoedição | sim | sim | sim | — (sempre ligado) |
| Agendamento direto, briefing, lembretes, feriados, Reservio, regras de linguagem | sim (liga/desliga) | sim | sim | botões `func_*` no 10, 11 e 12 |
| Retomada de conversa parada (follow-up) | não | não | não | saiu para todas (DEC-272): a assistente só responde mensagem nova do paciente |
| Código do paciente e histórico | sim | sim | sim | 10, 12, 24 (sempre) |
| Link de pagamento geral e marcação de "paga" (DEC-091) | sim (botão, desligado) | sim | sim | `func_pagamento_link`: `rx_pagamento_link` (`sql/037`), 10, 11, 24 |
| Cobrança pelo Asaas da clínica, link por consulta (DEC-092) | sim (valor padrão) | sim (valor por tipo no modo médicos) | sim | `rx_pagamento_dados` (`sql/038`), workflow 32 |
| Link de pagamento por tipo e "paga no consultório" por médico | não (só com médicos liberado) | sim (modo médicos, sem Reservio) | sim | `rx_modo_medicos` dentro da `rx_pagamento_link` |
| Leitura de fotos e PDFs | não | sim | sim | `documentos`: 10 "Ler o documento?" |
| Lista de espera | não | sim | sim | `fila`: 10 `entrar_na_fila`; 11 "Preparar clientes"; 24 indicadores |
| Pesquisa de satisfação e convite do Google | não | sim | sim | `pesquisa`: 11 "Preparar clientes"; 10 "Montar avaliação"; 14 "Escolher envios"; painel |
| Reconhecer quem volta e 1ª vez/retorno | não | sim (botão) | sim | `reconhecer`, `tipo_visita`: 10 "Montar" e `criar_agendamento` |
| Agrupar pacientes (antes "Empilhamento de horários") | não | sim (botão) | sim | `empilhamento`: 10 `horarios_livres` |
| Agenda por médico e tipos de consulta | não | sim | sim | `medicos`: `rx_modo_medicos` (`sql/029`); 24 "Validar e montar" e "Montar consulta agenda" |
| Perguntas antes de agendar (pré-consulta) | não | sim (botão) | sim | `preconsulta`: 10 (`perguntas_*`, `criar_agendamento`, `aceitar_vaga`); 11; 24 |
| "Não contatar" | não | sim | sim | `relacionamento`: 10 `nao_contatar` |
| Aviso de retorno vencido e convite para quem sumiu | não | sim (botões) | sim | `relacionamento`: 14 "Escolher envios"; 24 "Validar e montar" |
| Assistente de gestão no painel (o balão) | sim | sim | sim | `assistente_painel` (sempre verdadeiro, DEC-326): 13 "Achar cliente" (pedido do painel); 24 (ligar o assistente); painel (o balão) |
| Assistente de gestão pelo WhatsApp (números autorizados) e resumo do dia | não | sim | sim | `assistente_dono`: 10 "É o dono?"; 13 "Achar cliente" (pedido do WhatsApp) e "Ler cadastros (briefing)"; painel (os números e o resumo) |
| No assistente de gestão do painel: documentos, lista de espera, pesquisas e recado aos pacientes | não | sim | sim | `documentos`, `fila`, `pesquisa` e `assistente_dono` (DEC-326): 13 "Achar cliente" (as ferramentas de fora das instruções e do pedido à IA) e "Validar ação" (a recusa com a frase do plano) |
| Aba Pacientes (cadastro e importação) | não (vitrine) | sim | sim | `pacientes`: 24 "Montar consulta de pacientes" |
| Informações extras para a assistente | 500 letras | 2.000 | 10.000 | `info_extra`: 10 "Agente IA"; 24 "Achar pelo token" (pelo nome exato, ou `limite_info_extra` da clínica) |
| Mensagens por mês (franquia) | 5.000 | 5.000 | 5.000 | `cadastro.franquia_mensagens` (vazio = 5.000), por clínica, não por plano; 10 |
| Perguntas ao assistente de gestão por dia | 20 (e no teste) | 60 | 60 | `assistente_limite_dia` (DEC-326), com o `cadastro.dono_limite_dia` da clínica por cima; 13; 24 (Resultados) |
| API para extensões | não | não | sim (não se libera) | `rx_plano_enterprise`: `rx_api_chave_criar` e `rx_api_autorizar` (`sql/029`); 26 |
| Avisos de eventos | não | não | sim (e a clínica interna; não se libera) | `rx_plano_enterprise`: `rx_aviso_destino_definir` e `rx_aviso_ligado` (`sql/029`); 27 |
| Envio de mensagens pela API | não | não | sim (não se libera) | `rx_api_mensagem` (`sql/029`, pela chave; limite por dia em `envio_limite_dia`, vazio = 50/200); 28 "Pegar mensagens a enviar" (`rx_plano_enterprise`) |

## Preços e onde ficam

| | Essencial | Gestão | Enterprise |
|---|---|---|---|
| Mensal | R$ 299/mês | R$ 599/mês | sob consulta |
| Anual em 12x | R$ 269,10/mês | R$ 539,10/mês | — |
| Anual à vista | R$ 2.990,00 | R$ 5.990,00 | — |
| Implantação completa (opcional, DEC-182) | R$ 999, uma vez, em qualquer modalidade | R$ 999 | — |

Desde a #79 (`sql/046`), **o servidor tem os preços num lugar só: a tabela `precos`**, lida pela `rx_preco_oficial`,
pela `rx_taxa_implantacao` e pela `rx_precos`. O 24 e a Central (04) leem
dela. O site mostra os preços em três páginas (`index.html`, `precos/` e o painel `painel/`, em Conta › Plano e pagamento); o
`verificar_site.mjs` do rxsync-website acusa quando uma delas difere da cópia oficial (`scripts/precos_oficiais.json` do site).
Mudar um preço = um SQL novo que muda a `precos` + a cópia do site, no mesmo dia.

```mermaid
flowchart LR
  P[(precos<br/>sql/046)] --> CP[24 Escolher o plano<br/>rx_conta_pagar]
  P --> W24[24 Preparar assinatura<br/>troca de plano]
  P --> C04[Central 04<br/>rx_preco_oficial]
  OF[site: precos_oficiais.json] -. verificar_site .- CON[index.html, precos/<br/>e painel/]
  CP & W24 --> CAD[(cadastro<br/>valor_mensal e valor_setup)]
  CAD --> W30[30 cria a cobrança]
  CAD --> W31[31 atualiza o Asaas]
```

| Origem | Destino | O que passa |
|---|---|---|
| `index.html`, `precos/` | visitante | Mostram os preços. O navegador nunca manda o preço que vale. |
| `precos` (`rx_precos`) | 24, "Escolher o plano" (`rx_conta_pagar`, DEC-283) → `cadastro` | A conta em teste escolhe o plano, o ciclo e a forma; o banco grava `plano`, `valor_mensal` e `valor_setup` com os valores da tabela. |
| `precos` (`rx_precos`) | 24 "Preparar assinatura" → `cadastro`, Asaas | Na troca de plano pelo painel, recalcula o valor com os preços da tabela. |
| `cadastro` | 30 e 31 | O 30 cobra o que está no cadastro; o 31 atualiza a assinatura quando o valor muda. |
| `rx_preco_oficial` (`sql/046`, lê a `precos`) | Central (04) | Na troca de plano pela Central (Essencial e Gestão), o valor oficial; no Enterprise, o valor da proposta (DEC-064). Preço especial, com motivo e combinado, fica em `combinados_comerciais`. |

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]; as listas do que já saiu não levam. O plano vazio, o limite por nome exato, os botões ao descer de plano (DEC-102) e os preços em vários lugares (#79) saíram desta lista em 18/10/2026; a agenda por médico sem botão (DEC-103, #77) saiu no lote seguinte; os cartões do site diferentes do código saíram com a DEC-117 (rxsync#66).

1. **[anotação]** **Enterprise fora do painel.** Contratação, troca de plano e preço do Enterprise são só com a equipe: o 24 responde
   "plano personalizado" e o 20 nunca grava `Enterprise`. Desde a DEC-064, a equipe troca pela Central (chave
   `editar_plano`, ligada desde 03/11/2026), com o valor da proposta e o combinado registrados.
2. ~~**Liberação não aparece no painel.**~~ Conferido em 02/12/2026 (B-06 do plano de zerar): todo aviso "Plano Gestão"
   do painel (a trava dos 20 campos do Gestão, o convite de Pacientes, o assistente de gestão, Médicos e tipos, Perguntas
   antes de agendar, a lista de espera e a leitura de documentos) depende do recurso que o servidor devolve (`sem(k)`,
   pela `rx_recursos`, que já soma o recurso liberado), e cada campo do Gestão tem o seu recurso no `CAMPO_RECURSO`.
   Nenhum aviso aparece para um recurso liberado. (A regra antiga pelo nome do plano, em `painel/fonte/99_inicio.js`,
   só vale se o servidor não mandar `recursos`, e o 24 sempre manda.) Fica só uma **[anotação]**: a lista do que o plano não inclui, nos
   e-mails do teste grátis (o 25, `rx_teste_nao_inclui`), segue o plano escolhido e não olha as liberações; na prática,
   não há liberação durante o teste (o teste já libera o Gestão inteiro).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-012](../decisoes.md#dec-012) · Tudo configurável; função nova entra desligada
- [DEC-013](../decisoes.md#dec-013) · Que plano libera cada lote
- [DEC-014](../decisoes.md#dec-014) · Liga/desliga por clínica e por médico
- [DEC-023](../decisoes.md#dec-023) · Botões do Lote 6 desligados, só no Gestão, com aviso
- [DEC-048](../decisoes.md#dec-048) · Quem decide o preço é o servidor
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-064](../decisoes.md#dec-064) · Plano e cobrança pela Central: fila do Asaas, foto diária, preço especial com combinado
- [DEC-091](../decisoes.md#dec-091) · Link de pagamento fixo, marcação de "paga" e filtro de não pagas
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-102](../decisoes.md#dec-102) · Plano numa regra só (rx_plano): vazio ou desconhecido é Essencial; descer desliga os botões do Gestão
- [DEC-103](../decisoes.md#dec-103) · Botão "Agenda por médico": o modo médicos só liga com ele; quem já usava foi ligado
- [DEC-115](../decisoes.md#dec-115) · Equipe no painel: até 3 pessoas, e o que só o dono faz, conferido no banco (todos os planos)
- [DEC-117](../decisoes.md#dec-117) · Site: SEO, fonte no próprio site, página inicial nova, cartões dos planos (#78) e Política v16
- [DEC-166](../decisoes.md#dec-166) · Teste grátis: libera tudo do Gestão e segue a jornada da P5
- [DEC-182](../decisoes.md#dec-182) · A taxa de implantação obrigatória sai; entra a Implantação completa opcional (R$ 999, a mesma chave `implantacao` da tabela `precos`), com 1 ano de suporte no WhatsApp
- [DEC-218](../decisoes.md#dec-218) · Os Termos (Anexo I, 3.1) deixam de citar a "isenção da Taxa de Implantação" no anual, na próxima versão
- [DEC-326](../decisoes.md#dec-326) · O assistente de gestão no painel em todos os planos (`assistente_painel`); o WhatsApp e o resumo do dia continuam do Gestão (`assistente_dono`); 20 ou 60 perguntas por dia
- [DEC-392](../decisoes.md#dec-392) · Liberar um recurso durante o teste grátis: a liberação fica marcada e vale sozinha quando a clínica fica num plano sem o recurso
