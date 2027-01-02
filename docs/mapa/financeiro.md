# Financeiro (workflows 30 a 33)

[← Mapa](README.md)

Cobrança no Asaas (criar cobranças e receber os pagamentos) e a gestão diária dos assinantes (atraso, suspensão,
reativação, cancelamento, troca de valor e exclusão de dados depois do contrato). O workflow 32 é outra
coisa: o Asaas **da clínica**, para o paciente pagar a consulta (DEC-092); ele não usa nada do 30 e do 31.

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 30 | Financeiro - Cobrança Asaas | a cada 15 minutos; webhook `POST /cobrar-agora` (workflow 24, no "pagar o teste" e no "Escolher o plano" da conta sem plano, DEC-283, com o cabeçalho do site e só para quem aceitou ou pediu para pagar há até 15 minutos, `rx_cobrar_agora_pode`, #71); `POST /asaas` (Asaas, com autenticação no cabeçalho) | `cadastro`, `asaas_eventos_vistos` | `cadastro` | 02, 33 | Asaas |
| 33 | Financeiro - Enviar e-mail (DEC-462) | chamado pelo 24, 25, 30 e 31 | `emails_saida`, `cadastro` | `emails_saida`; no aviso de atraso, `inadimplencia_aviso` e `maria_saida` | Resend |
| 32 | Financeiro - Pagamento das consultas | webhook `POST /pagamento-clinica` (painel, Agenda › Ajustes da agenda › Receber dos pacientes); `POST /asaas-clinica?c=` (Asaas da clínica, token conferido no banco); chamado pelo 10 (sub-workflow); a cada 15 minutos | `integracoes_pagamento`, `pagamentos_consulta`, `agendamentos`, `cadastro`, `tipos_consulta`, `config_segredos` (pelas funções) | `integracoes_pagamento`, `pagamentos_consulta`, `aceites_documentos`, `agendamentos.pago_em`, e, com a chave recusada, `emails_saida` e `central_avisos` (pelas funções `rx_pagamento_asaas_*`) | — | Asaas da clínica (lista fechada) |
| 31 | Financeiro - Gestão de assinantes | todo dia às 8h10; a cada 15 minutos (pedidos da Central) | `cadastro`, `faq`, `central_pedidos_asaas`, `config_segredos` (token do Chatwoot), `indicacao_emails` | `cadastro`, `faq`, `asaas_fotos`, `central_pedidos_asaas`, `indicacao_emails`; apaga tudo da clínica (`rx_clinica_apagar`) | 02 | Asaas, Evolution API, Chatwoot, Resend, Central (Avisos, pelo 02) |

## 30: gerar cobranças

```mermaid
flowchart LR
  T([A cada 15 min]) --> Q[Quem cobrar]
  C([painel, pelo 24]) -->|/cobrar-agora| Q
  Q -->|contrato, teste ou taxa| ASA[Asaas: cliente,<br/>assinatura e taxa]
  ASA --> G[(cadastro: asaas_*)]
  G --> MAIL[33: e-mail com o link<br/>de pagamento]
  Q -->|faltam dados| AL[02 Financeiro]
```

| Origem | Destino | O que passa |
|---|---|---|
| Relógio ou 24 | 30 ("Quem cobrar") | Escolhe quem cobrar: **contrato** (aceite de contratação ainda nas etapas iniciais; o relógio só pega depois de 10 min, para não duplicar com o disparo do site); **teste** (depois do aviso de fim do teste ou do teste encerrado, até 15 dias, contados do encerramento quando ele atrasou, DEC-502); **taxa** (implantação do contrato mensal, 7 dias depois do go-live, fora dos 7 dias de arrependimento). Pula a clínica interna e quem tem os dados apagados. |
| `cadastro` | 30 ("Ler cadastros") | Nunca as clínicas internas. Na produção (a chave `asaas_ambiente` em `producao` desde o `sql/205`, DEC-388), também nunca a clínica de teste da cobrança (`cobranca_teste_cliente`: desde a troca, a CLI-914, o teste encerrado que guardava os números do sandbox): nenhuma clínica de teste é cobrada de verdade. No sandbox, ela era cobrada, que é para isso que ela existia (DEC-185; cenários `30_teste_cobranca_*`). |
| `cadastro` | 30 ("Quem cobrar") | **Pix fora do Asaas (DEC-188, `sql/084`):** `cobranca_inicio` é o primeiro vencimento combinado (o 30 cria a assinatura com ele mesmo em implantação, se ainda não houver assinatura e a data não passou); `implantacao_paga_em` impede a taxa; `asaas_sem_avisos` = SIM cria o cliente com `notificationDisabled` (ou desliga no que já existe: "Desligar avisos do cliente?" › "Desligar avisos do Asaas" › "Seguir com a cobrança") e não manda o e-mail do link ("Mandar e-mail do link?"). Cenários `30_pix_*`. |
| 30 | `cadastro` | Lê a `data_aceite` nos dois formatos (`AAAA-MM-DD HH:MM:SS` desde a DEC-105, ou `dd/mm/aaaa, hh:mm` antes). Antes de começar marca `asaas_cobranca_em` (ou `asaas_taxa_em`), para nunca criar duas vezes. Começou e não terminou em 1 hora: avisa uma vez ("cobrança incompleta"). |
| 30 | Asaas | Procura o cliente pelo CPF/CNPJ ou cria; cria a assinatura (mensal ou anual, descrição "RXSync — Plano ..."); a Implantação completa, quando contratada, vai junto na primeira cobrança, no contrato e no teste (DEC-182; o tipo **taxa** só pega quem ficou do jeito antigo); lê o link da primeira cobrança. O e-mail da primeira mensalidade mostra as duas cobranças, com o botão "Pagar a Implantação completa" (pente fino da camada 4, T-02; cenário `30_contrato_email_com_implantacao`). A assinatura vai sem a oferta do Pix Automático (DEC-516). Nota fiscal (NFS-e) desligada (DEC-517). |
| 30 | `cadastro`, Resend, 02 | Grava `asaas_cliente_id`, `asaas_assinatura_id`, `asaas_taxa_id`, `asaas_link` e `asaas_valor`; e-mail com os links, pelo 33 (DEC-462); aviso em Financeiro, que diz se o e-mail saiu. Faltam dados no cadastro: aviso em Financeiro. |
| 30 ("Gravar cobrança") | `indicacoes`, `central_pedidos_asaas` | **Indicação (DEC-298, `sql/148`; ligada pela DEC-427):** a primeira cobrança da assinatura de uma clínica indicada vai à `rx_indicacao_desconto`, que grava o pedido `desconto_primeira` (os 15%, `POST /payments/{id}`) na fila do 31; o valor com desconto fica em `indicacoes.valor_primeira`, nunca no `asaas_valor`. O "Montar e-mail" diz os 15% (`rx_indicacao_desconto_previsto`, lida no "Ler cadastros"). Na taxa, nada muda. |

## 30: receber pagamentos

```mermaid
flowchart LR
  ASA([Asaas]) -->|/asaas| E[Entender evento]
  E -->|1º pagamento| P[status Pago]
  E -->|mensalidade| M[asaas_ultimo_pagamento]
  E -->|taxa| TX[aviso e marca<br/>como tratada]
  E -->|estava suspenso<br/>por atraso| R[reativar]
  E -->|estorno inteiro| ES[era a única paga?<br/>volta a ser lead]
  E -->|atrasou| A[aviso]
  E -->|nota com erro, valor<br/>diferente ou não achou| N[aviso]
  P & M & R & ES --> CAD[(cadastro)]
  P & M & TX & ES & A & N & R --> TG[02 Financeiro]
  P & R --> M33[33: e-mail à clínica]
```

| Origem | Destino | O que passa |
|---|---|---|
| Asaas | 30 (`/asaas`) | `PAYMENT_CONFIRMED`, `PAYMENT_RECEIVED` (no cartão só conta o CONFIRMED), `PAYMENT_RECEIVED_IN_CASH` (recebido em dinheiro, pedido pela Central; aceito **só por esse nome exato**, DEC-064), `PAYMENT_OVERDUE`, `INVOICE_ERROR` e, desde a DEC-484, o estorno inteiro (`PAYMENT_REFUNDED` e `PAYMENT_RECEIVED_IN_CASH_UNDONE`; o parcial é ignorado). A clínica é achada pela `externalReference` (`cliente_id` ou `taxa:cliente_id`) e, se não, pelo `asaas_cliente_id`. |
| 30 | `cadastro` | Primeiro pagamento (valor conferido com o da cobrança; diferente → aviso "valor divergente"): `status = 'Pago'`. Mensalidade: `asaas_ultimo_pagamento` e limpa `inadimplencia_aviso`. Estava suspenso **por inadimplência** (`suspensao_motivo` vazio ou `inadimplencia`): religa (`ativo`, `status`, `suspenso_em`, limpa `suspensao_motivo`) e manda e-mail de reativação. Suspenso pela equipe: não religa (só a Central). |
| 30 ("Entender evento" e "Marcar pago") | `indicacoes` | **Indicação (DEC-298):** o primeiro pagamento vale pelo valor cheio ou pelo valor com desconto (`rx_indicacao_valor_esperado`, Q-IND-19); o "Marcar Pago" chama a `rx_indicacao_pagou` (Pagou, o mês 7 dias depois; pago antes de os 15% entrarem no Asaas, para conferir, com o aviso para devolver os 15%), e um desconto ainda na fila não sai mais. |
| 30 | 21 e 25 (pelo banco) | O `Pago` é o que o 21 (link do onboarding) e o 25 (fim do teste) procuram a cada rodada. |
| 30 | 33 e 02 | Confirmação de pagamento e reativação por e-mail, pelo 33 (DEC-462); avisos em Financeiro (pago, mensalidade, taxa, atrasado, não identificado, nota com erro, reativado). |

## 31: gestão diária dos assinantes

```mermaid
flowchart LR
  T([Todo dia 8h10]) --> C[Cadastros e<br/>cobranças vencidas<br/>no Asaas]
  T --> FO[(asaas_fotos:<br/>as 20 últimas cobranças)]
  C --> D{Decidir}
  C04([Central: congelar ou<br/>excluir agora, pelo 04]) -->|na hora| D
  D --> AV[avisar suspensão]
  D --> SU[suspender]
  D --> RE[reativar]
  D --> CA[cancelar]
  D --> VA[atualizar valor]
  D --> AL[só avisar: 30 dias de atraso,<br/>atraso na implantação]
  D --> DE[desconectar o WhatsApp:<br/>congelada ou excluída]
  D --> EX[apagar dados]
  CA --> ASA[Asaas e Evolution]
  VA --> ASA2[Asaas]
  DE --> EVO[Evolution]
  AV & SU & RE & CA --> R33[33: e-mail à clínica]
  EX --> FORA[Asaas, Evolution,<br/>Chatwoot, rx_clinica_apagar]
```

| Origem | Destino | O que passa |
|---|---|---|
| 31 | `cadastro`, Asaas | Cadastros que não estão com os dados apagados (menos a interna) e as cobranças vencidas no Asaas (`OVERDUE`). Sem o endereço do Asaas vindo do banco (DEC-391), o "Tem o endereço do Asaas?" pula a leitura e a rotina segue sem o que chama o Asaas (o atraso, o cancelar, o recancelar, a troca de valor e a foto), com a falha na Central. |
| 31 (avisar suspensão, suspender) | `cadastro`, Resend, 02 | Nunca para quem paga por Pix combinado fora do Asaas (`pagamento_fora_asaas`, DEC-223, `sql/108`): o atraso dela só gera o alerta ao Jean, e um aviso antigo é limpo. Cláusula 11.7: aviso com 5 dias de antecedência e suspensão a partir de 10 dias de atraso (`ativo = 'NAO'`, `status = 'Suspenso'`, `suspenso_em`). **A data do aviso (`inadimplencia_aviso`) só nasce quando o Resend confirma o e-mail** (`rx_email_gravar`, `sql/261`, DEC-462): sem aviso, sem suspensão. Cliente ainda não no ar: só alerta. 30 dias sem pagar: alerta para preencher `cancelar_em`. |
| 31 (reativar, limpar aviso) | `cadastro`, Resend, 02 | Pagou: volta ao ar e limpa os avisos, **só se** `suspensao_motivo` está vazio ou é `inadimplencia` (vazio conta como inadimplência: as clínicas já suspensas continuam voltando sozinhas). Suspensão pela equipe aparece no resumo como "(pela equipe)". O 31 grava `suspensao_motivo = 'inadimplencia'` ao suspender. |
| 31 (cancelar) | Asaas, Evolution API, `cadastro`, Resend | No dia de `cancelar_em` (preenchido pela confirmação da exclusão da conta, DEC-114, ou à mão): cancela a assinatura, desconecta o WhatsApp, `ativo = 'NAO'`, `status = 'Cancelado'`, `cancelar_em` = o dia em que o cancelamento saiu de fato (o mesmo, no dia agendado; o atrasado, sem o endereço do Asaas, DEC-391) e apaga os tokens do painel e da conexão. Contratado sem go-live que confirmou a exclusão: `cancelar_em` = hoje, e o 31 conclui na rodada das 8h10 (a assinatura já saiu pela fila). O e-mail de cancelamento ("Cancelamento concluído") não vai ao lead que nunca aceitou os Termos (`sem_email` no "Decidir" e o nó "Manda e-mail de cancelamento?", DEC-424). O e-mail de cancelamento oferece o histórico de conversas a pedido, em até 15 dias (cláusula 19.2); a agenda e os pacientes o dono baixa no painel antes de pedir (DEC-114). |
| 31 (iniciar e atualizar valor) | Asaas, `cadastro` | Troca de plano: se `valor_mensal` mudou em relação a `asaas_valor`, atualiza a assinatura (inclusive cobranças em aberto). |
| 31 (conversas, a cada 15 minutos) | `conversas_envios`, Chatwoot, Resend, 02 | Desde o `sql/059` (#67, DEC-131): pega um pedido da Central (`rx_conversas_pegar`), lê as caixas da clínica no Chatwoot (`chatwoot_token`), monta o CSV (uma linha por mensagem, sem notas internas) e manda pelo Resend, anexo, ao e-mail do cadastro; grava só a situação e a contagem (`rx_conversas_resultado`) e avisa em Clientes sem dados. O 31 não guarda mais as execuções que dão certo. O e-mail de cancelamento diz como baixar a agenda e os pacientes no painel (15 dias) e como pedir as conversas. |
| 31 (apagar dados) | Asaas, Evolution API, Chatwoot, Postgres | 15 dias depois do cancelamento (cláusula 19.3), contados do `cancelar_em`, o dia em que ele saiu (nunca antes da data do e-mail de cancelamento, DEC-391): apaga a instância, os contatos da clínica no Chatwoot (menos os protegidos, e só com o token de um administrador do Chatwoot, conferido em `/api/v1/profile`; DEC-149) e as caixas (a do WhatsApp de quem nunca foi ao ar, que não está no cadastro, achada pelo webhook da instância, só quando há uma caixa assim, e nunca a de outra clínica; sem caixa, não chama o Chatwoot; DEC-412; a caixa do teste só com ela no cadastro, sem a `/inboxes/0`; DEC-414), roda `rx_clinica_apagar`, esvazia a FAQ e limpa o cadastro (`status = 'Dados apagados'`). |
| 30 (primeiro pagamento, DEC-441) | `maria_saida` | Desde o `sql/248`: o primeiro `asaas_ultimo_pagamento` gravado (ou o Pix combinado marcado na Central) põe o `cliente.pagou` na fila da Maria, pelo gatilho do `cadastro`, uma vez, com a hora e o plano, sem valor; na `maria_eventos` desde o `sql/249` (DEC-447), só para a Maria parar. |
| 31 (aviso de atraso, DEC-279) | `maria_saida` | Desde o `sql/261` (DEC-462), quando o e-mail de atraso sai: a `rx_email_gravar` chama a `rx_maria_cobranca_atrasada` (antes, era o 31, com ou sem o e-mail), que põe o `cobranca.atrasada` na fila da Maria. Desde o `sql/256` (DEC-455): os dias, o vencimento e o link da cobrança (só o do Asaas), um por cobrança, na `maria_eventos`; o pago por fora do Asaas e a taxa de implantação não geram, e o pago na espera não vai. O e-mail de atraso sai na mesma hora; a Maria só escreve no dia útil seguinte, e com o `rxsync.cobranca` dela ligado (ligado desde 23/12/2026). |
| 30 "Gravar estorno" (DEC-484, `sql/272`) | `mensalidades_pagas`, `cadastro.cliente_desde`, 02 | A mensalidade estornada por inteiro: havia outra paga, segue cliente; era a única, volta a ser lead, sem suspender nada. O aviso vai a Financeiro; o repetido, não. |
| 31 (resumo) | 02 | Pagantes no ar, receita mensal (a conta da Central, `rx_receita_da_clinica`, DEC-484), "Em teste, no ar", "Em teste, em implantação", "Contratadas em implantação" e lista de atrasados, em Financeiro. O teste é o em curso (`rx_teste_em_curso`, com a assistente ligada ou não), fora o lead sem aceite e o aceite sem conta terminada; no ar ou não, pelo go-live (DEC-503). |
| 31 (foto do Asaas) | Asaas (só leitura), `asaas_fotos` | Todo dia, depois do "Config": para cada clínica com cliente no Asaas, lê as últimas 20 cobranças (`GET /payments`) e grava a foto (`rx_asaas_foto_gravar`). A Central só mexe em cobrança que está na foto. |

## 31: pedidos da Central ao Asaas (DEC-064)

```mermaid
flowchart LR
  C04[Central 04] -->|rx_asaas_pedido_criar| FILA[(central_pedidos_asaas<br/>pendente)]
  W29[29 exclusão da conta<br/>sem go-live ou teste] -->|rx_asaas_pedido_criar| FILA
  T([A cada 15 min]) --> P[Pegar pedidos<br/>ao Asaas]
  FILA --> P
  P -->|nenhum| FIM([para: nenhuma chamada])
  P -->|até 10| M[Montar pedido]
  M --> ASA[Asaas: GET, POST<br/>ou DELETE]
  ASA --> R[Registrar resultado]
  R --> CAD[(cadastro, asaas_fotos,<br/>pedido feito/falhou)]
  R --> TG[Notificar<br/>Central › Avisos]
  D([1 vez por dia,<br/>depois das 8h10]) -->|rx_indicacao_rodada| FILA
  T --> IE[Reservar e-mails<br/>do mês grátis]
  IND[(indicacao_emails)] --> IE
  IE -->|e-mail pronto| RES[Resend: a clínica<br/>que indicou]
  RES -->|id do envio| IND
  IE -->|não pode sair| TG
  AC([24, 25, 30 e 31:<br/>e-mail de dinheiro<br/>ou de contrato]) --> R33[33: guardar<br/>pela chave]
  R33 --> ES[(emails_saida)]
  R33 -->|uma vez por chave| RE33[Resend: a clínica]
  RE33 -->|id do envio| ES
  ES -->|atraso confirmado:<br/>começam os 5 dias| CAD
  T --> RT[Pegar e-mails<br/>que não saíram]
  ES --> RT
  RT -->|tentar de novo,<br/>até 23 horas| R33
  RT -->|falhou, saiu<br/>ou acabou o prazo| TG
```

| Origem | Destino | O que passa |
|---|---|---|
| Central (04) | `central_pedidos_asaas` | Pedido com tipo (os que a `rx_central` e a `rx_central_clinicas` gravam pela `rx_asaas_pedido_criar`: `atualizar_email`, `atualizar_valor`, `proxima_cobranca`, `mudar_vencimento`, `receber_dinheiro`, `cancelar_cobranca`, `foto`, `cancelar_assinatura`, `assinatura_recriar` e `apagar_cliente`), o endereço do Asaas, o corpo e o efeito no cadastro depois do sucesso. A Central não chama o Asaas. |
| 29 (confirmação da exclusão da conta, `sql/051`) | `central_pedidos_asaas` | Desde a DEC-114: contratado sem go-live, `assinatura_cancelar` (`DELETE /subscriptions/…`); teste grátis com o pagamento gerado, `assinatura_cancelar` e `cobranca_cancelar` (`DELETE /payments/…` da taxa). Sem efeito no cadastro (a confirmação já gravou). |
| Rodada do dia da indicação (DEC-298, `sql/148`) | `central_pedidos_asaas`, `indicacoes`, `central_avisos` | A `rx_asaas_pedidos_pegar` roda a `rx_indicacao_rodada` uma vez por dia, depois das 8h10, antes de pegar a fila (sem nó novo; ligada pela `indicacao_ligada` desde o `sql/236`, DEC-427): o teste encerrado há mais de 15 dias e a indicada cancelada viram Não valeu; depois dos 7 dias, o `GET /payments/{id}` do pagamento do indicado (`indicacao_conferir`); o mês ganho escolhe a próxima mensalidade pendente de quem indicou na foto do Asaas, confere (`indicacao_mes_conferir`, `GET`) e remove (`indicacao_mes`, `DELETE`, na rodada seguinte da fila). O Pix combinado e o anual à vista de quem indicou vão para conferir. Mais de 3 indicações pagas em 30 dias da mesma clínica: aviso, sem bloquear. A clínica que o Jean tirou do programa (`indicacao_fora`, `sql/237`, DEC-428) não ganha mês novo: a conferência do pagamento não sai e a indicação vira Não valeu (`fora_do_programa`); os meses que ela já ganhou seguem. Os 4 tipos voltam pela `rx_indicacao_pedido_resultado` (a `rx_asaas_pedido_resultado` encaminha; a de antes é a `_ind`). |
| 31 "Reservar e-mails do mês grátis" (DEC-454, `sql/255`) | Resend, `indicacao_emails`, 02 | A cada 15 minutos, das 8h às 20h, um e-mail por mês ganho à clínica que indicou, com a chave de idempotência `mes-gratis-<indicação>`: no mensal e no anual parcelado, só depois que a próxima cobrança saiu do Asaas; no anual à vista e no Pix combinado, ao ganhar. Nada com estorno, cancelada, saída marcada ou fora do programa. Tenta por até 23 horas; o que não pode sair vira aviso em Financeiro, que só conta como dado depois de sair ("Confirmar aviso do mês grátis", `sql/257`, DEC-457). A falha não mexe no mês. |
| 24, 25, 30, 31 → 33 (DEC-462, `sql/261`) | `emails_saida`, Resend | Os nove e-mails de dinheiro e de contrato. O 33 guarda o e-mail pela chave (`rx_email_reservar`), manda com a chave de idempotência e só conta como enviado com o id do Resend (`rx_email_gravar`); a mesma chave nunca manda dois. Devolve a quem chamou se saiu, e o aviso em Financeiro diz isso. |
| 31 "Pegar e-mails que não saíram" (DEC-462) | 33, 02 | A cada 15 minutos (`rx_emails_retomar`): pede ao 33 a nova tentativa, só com a chave, por até 23 horas; encerra o que deixou de fazer sentido (a clínica pagou, a situação mudou); e avisa em Financeiro a segunda falha, o que saiu atrasado e o que não saiu. O aviso só conta depois de sair (`rx_emails_avisados`). |
| 31 "Pegar pedidos ao Asaas" | 31 | Até 10 pedidos `pendente` passam a `enviando`; um `enviando` parado há mais de 30 minutos vira `falhou`. **Fila vazia: o workflow para ali, sem nenhuma chamada ao Asaas.** |
| 31 "Pedir ao Asaas" | Asaas | A chamada pedida, com a credencial que já existe ("Asaas"). |
| 31 "Registrar resultado (Asaas)" | `cadastro`, `asaas_fotos`, `central_pedidos_asaas` | Deu certo: aplica o efeito (pela `rx_tabela_atualizar`) e marca `feito`; deu errado: `falhou`, com a resposta. Aviso na Central (Avisos, pelo 02) com o resultado. |

## 32: pagamento das consultas pelo Asaas da clínica (DEC-092)

```mermaid
flowchart LR
  P([Painel: Ajustes da agenda ›<br/>Receber dos pacientes]) -->|/pagamento-clinica| V[Validar pedido]
  W10([Workflow 10: consulta marcada]) -->|sub-workflow| C[Ler chave]
  W24([Workflow 24: link pedido<br/>pela equipe, DEC-099]) -->|sub-workflow| C
  A([Asaas da clínica]) -->|/asaas-clinica?c=| T[Conferir token]
  R([A cada 15 min]) --> RO[Ler rotina]
  V --> L[Ler clínica] --> M1[Montar pedido]
  C --> M2[Montar links]
  T -->|link nosso| M3[Montar confirmação]
  T -->|não| IG[200 sem gravar<br/>ou 401]
  RO --> M4[Montar pedidos]
  M1 & M2 & M3 & M4 --> F[Falar com o Asaas<br/>lista fechada]
  F --> S{Voltar para<br/>quem pediu}
  S --> G1[(integracoes_pagamento<br/>aceites_documentos)]
  S --> G2[(pagamentos_consulta<br/>a lista volta ao 10)]
  S --> G3[(agendamentos.pago_em<br/>origem asaas)]
  S --> G4[(links desativados<br/>e criados)]
  S -->|chave recusada,<br/>uma vez| G5[(emails_saida e<br/>central_avisos)]
  G5 -->|até 15 min| W31([31 → 33: e-mail à clínica])
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel | 32 (`/pagamento-clinica`) | `situacao`, `conectar` (a chave, o "li e concordo" dos Termos e a versão, conferida pela regra da clínica, `rx_termos_vigente_clinica`, DEC-290) e `desconectar`. A clínica vem do `chave_interna`, pela `rx_pagamento_asaas_painel`. A chave nunca volta ao navegador. |
| 32 "Falar com o Asaas" | Asaas da clínica | O único nó que chama o Asaas, com a lista fechada: `GET /myAccount/commercialInfo/` (só o nome da conta segue), `POST /paymentLinks`, `DELETE /paymentLinks/{id}`, `GET /payments/{id}`, `POST /webhooks`, `DELETE /webhooks/{id}`. O endereço (produção ou sandbox) sai do começo da chave. |
| 32 (conectar) | `integracoes_pagamento`, `aceites_documentos` | Chave cifrada (`chave_integracao`), nome da conta, código do aviso, código público sorteado e o resumo sha256 do token; o aceite dos Termos v4 com IP e navegador. |
| 24 | 32 (sub-workflow) | Desde a DEC-099, o link pedido pela equipe (nova consulta com a opção marcada, "Enviar link agora" ou o sim do dono ao assistente): o 24 manda `{cliente_id, lista: [{id, modo: 'asaas'}]}` pelo mesmo caminho do 10 e relê o link no banco (`rx_pagamento_equipe`). O 32 aceita só o 10 e o 24 (`callerIds`; o `verificar.mjs` confere). |
| 10 | 32 (sub-workflow) | A lista do "Consultas para pagar". O 32 confere de novo no banco quais consultas são do modo Asaas e o valor (`rx_pagamento_asaas_preparar`), cria os links e devolve a lista com eles; grava em `pagamentos_consulta` (sem nome, telefone nem CPF). |
| Asaas da clínica | 32 (`/asaas-clinica?c=`) | O aviso. "Conferir token" (`rx_pagamento_asaas_aviso`) não grava nada: token errado = 401; evento que não é de pagamento de um link nosso = 200 e descartado. Link nosso: o 32 relê o pagamento no Asaas e `rx_pagamento_asaas_confirmar` marca a consulta como paga (`pago_origem = 'asaas'`), ou `valor_diferente`, ou `duplicado` (a consulta já paga por outro link), ou desfaz no estorno; desde o `sql/088`, o estorno só desfaz quando nenhum outro link da consulta continua `pago` ou `duplicado` (a clínica pode devolver o primeiro pagamento, e o segundo continua valendo). Asaas fora do ar ao reler = 503 (o Asaas manda de novo). |
| Relógio (15 min) | 32, Asaas da clínica | `rx_pagamento_asaas_rotina`: desativa links de consulta cancelada, paga por outro meio ou que já começou; cria antes o link das consultas das próximas 75 h que vão receber lembrete com link. Grava o resultado de cada clínica da rodada. |
| Relógio (15 min), a chave (DEC-515, `sql/293`) | 32, Asaas da clínica, `emails_saida`, `central_avisos` | O Asaas desativa a chave parada há 3 meses e a apaga aos 6. A mesma rotina pede, de uma clínica por rodada (a que está há 7 dias sem conferência; com a chave recusada, há 1 dia), uma leitura leve: `GET /myAccount/commercialInfo/`, sem criar nada e sem guardar a resposta. Aceitou: fica a data. Recusou (401, ali ou num link): `status = erro`, um aviso em Alertas e, só à clínica no ar e com o link de pagamento ligado, um e-mail (o 31 o manda pelo 33), uma vez só, até a chave voltar ou a clínica conectar outra. A resposta de uma chave trocada no meio da rodada não conta. Sem resposta: nada muda, e tenta no dia seguinte. |
| 25 e 31 | `rx_clinica_apagar` | Apaga a chave e os links junto com o resto da clínica. O aviso no Asaas da clínica fica lá e passa a ser recusado (sem a linha, o token não confere). |

## O endereço do Asaas da RXSync (#66, DEC-391)

Os nós que falam com o Asaas da RXSync (24, 25, 30 e 31) leem o endereço do banco (`_asaas_api`, pela `rx_asaas_api`, que
segue a `asaas_ambiente`, `producao` desde o `sql/205`). Não há reserva: sem o endereço, nenhuma chamada ao Asaas sai e
nada vai à clínica. No 24, o salvar grava o cadastro e só a troca do e-mail de cobrança no Asaas fica de fora (o aviso
pede a troca à mão no Asaas; a falha é uma por clínica, e o próximo salvar dela com o endereço de volta manda o e-mail ao
Asaas de novo e dá a falha por feita, `rx_central_falha_feita`, `sql/208`: o 01 a fecha na hora seguinte, sem esperar 3
rodadas, mesmo se outra falha do 24 entrar no meio, pelo `feita_em`, `sql/214`, DEC-397); a clínica sem cliente no Asaas abre Conta › Plano e pagamento sem ir ao Asaas; o resto que
chamaria o Asaas (as cobranças de quem tem cliente lá, a troca de plano) para com erro e o 01 deixa o aviso de falha na
Central, como o pedido da fila do 31 (que fica "enviando" e, em 30 minutos, vira falhou). No 25, no 30 e na rotina do
dia do 31, a rodada segue: param só os itens que chamam o Asaas (o expurgo e a conferência do contrato no 25; a clínica
a cobrar no 30; no webhook do 30, só a nota da taxa; no 31, a leitura do atraso, o cancelamento do dia, o recancelamento,
a troca de valor e a foto do dia), que ficam para a próxima rodada, e os nós "Gravar falha do Asaas (central)", "A falha
do Asaas é nova?" e "Notificar (falha do Asaas)" registram a falha nos avisos de falha da Central, como as do 01 (só a
nova avisa; ela volta a funcionar depois de 3 rodadas com o nó do Asaas rodando, menos a do e-mail do 24, que fecha
quando o e-mail da clínica chega ao Asaas). Os e-mails do teste, os avisos à
equipe, o aviso de pagamento e, no 31, a exclusão do fim do contrato (Evolution, Chatwoot e `rx_clinica_apagar`), os
avisos de congelamento seguem iguais (o resumo do dia saiu, DEC-520); os e-mails do fim do teste do 25 (o aviso dos 2 dias e o "Seu
teste terminou", com ou sem o plano escolhido) saem sem a frase do link de pagamento (o 30 gera o link quando o endereço
volta), e o aviso à equipe do teste encerrado ("Notificar (encerrado)") diz que a cobrança não saiu agora e que a falha
está na Central. O cancelamento que atrasou não encurta o prazo do apagar: o "Marcar cancelado" do 31 grava no `cancelar_em` o dia
em que o cancelamento saiu de fato, e os 15 dias contam dali, como no e-mail de cancelamento.

```mermaid
flowchart LR
  A[24 salvar, 25 Classificar, 30 Quem cobrar ou 31 Decidir] -->|com o endereço| B[chamadas ao Asaas]
  A -->|sem o endereço: o item do Asaas| C[Gravar falha do Asaas]
  C --> D{nova?} -->|sim| E[Notificar em Falhas]
  A -->|o resto: cadastro, e-mails, avisos e exclusão| F[segue igual]
```

A clínica de teste da cobrança (`central_config.cobranca_teste_cliente`) volta a vazio quando a `rx_clinica_apagar` apaga
essa clínica (`sql/207`), com a linha no registro da Central.

## Onde cada valor de dinheiro é decidido

| Valor | Onde fica | Quem usa |
|---|---|---|
| Preço dos planos (mensal, anual em 12x, à vista) e implantação | `index.html` e `precos/` (mostram), nó "Preparar assinatura" do 24 (troca de plano), `rx_conta_pagar` (o pagar da conta sem plano, pela `rx_precos`, DEC-283), `rx_preco_oficial` (troca pela Central) | a `rx_conta_pagar` grava `valor_mensal` e `valor_setup` no pagar da conta sem plano; 24 e a Central regravam na troca |
| Preço especial e condições combinadas | `combinados_comerciais` (motivo e combinado obrigatórios) | Central (04); o valor vai para `valor_mensal` e o 31/fila atualiza o Asaas |
| Valor cobrado | `cadastro.valor_mensal` / `valor_setup` | 30 cria a cobrança; 31 atualiza o Asaas quando muda |
| Último valor enviado ao Asaas | `cadastro.asaas_valor` | 31 compara para saber se precisa atualizar |
| Valor da consulta cobrado pelo Asaas da clínica (DEC-092) | `tipos_consulta.valor` (modo médicos) ou `cadastro.pagamento_valor_padrao` | 32 (`rx_pagamento_dados`); a clínica define no painel |

## E-mails no visual novo (entrega 5 do novo front, DEC-156)

Todos os e-mails para a clínica seguem as regras da P12 (onda 6): fonte do sistema (Arial ou Helvetica), 600 px, fundo
branco, o logo em PNG no alto (`assets/email/rxsync-email.png` do site, com "RXSync" ao lado), texto `#15191C`, o
secundário `#4A545A`, o botão feito com tabela na cor da marca (`#0A5148`; o da exclusão da conta, `#B42318`) e o link
na cor da marca. O texto não mudou, só o do e-mail do teste no ar do 23, que citava a "aba Assinatura" (agora "Conta ›
Plano e pagamento"); desde o PR B de 27/10/2026 (S7), a resposta do 23 ao site também diz "Conta › Plano e pagamento".
Os e-mails montados no n8n (20 a 25, 30 e 31) mudaram no próprio workflow; os do banco (o 29 pela `rx_painel_email`, a
Central pela `rx_central_email`) passam pela moldura do `sql/064` (`rx_email_moldura` e `rx_email_visual`, que troca as
cores e faz o botão em tabela sem mudar o texto). Desde o PR B de 27/10/2026 (S14, `sql/065`), os e-mails do 23, do 24, do 31 e os do
banco levam direto a `rxsync.com.br/painel/` (desde o `sql/100`, DEC-212, escrito direto em cada e-mail; a `rx_email_painel_novo` saiu).
O `verificar.mjs` confere todo e-mail (600 px, fonte, logo, cores da lista, sem SVG, sombra ou degradê).

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]; as listas do que já saiu não levam. Os preços em vários lugares (#79) e a leitura do cadastro inteiro (#83) saíram em 18/10/2026.

1. **[pendência, Lista de tarefas]** **Nota fiscal desligada.** Tudo mora na `nfse_config` (`sql/297`, DEC-517), com os campos do contador vazios: ela não
   liga enquanto faltar um. Ligar é um SQL novo, que também leva a configuração da nota às assinaturas que já existem.
2. **[pendência, Lista de tarefas]** **Nome do aviso de dinheiro ainda não visto.** O 30 aceita `PAYMENT_RECEIVED_IN_CASH` pelo nome exato; se o Asaas
   mandar outro nome, nada é marcado como pago pelo aviso (o `PAYMENT_RECEIVED`, se vier, continua
   marcando como antes). A `editar_cobranca` está ligada na produção desde
   03/11/2026: o teste com cobrança avulsa (DEC-388) saiu por decisão do Jean de 31/12/2026, e quem prova é o primeiro
   pagamento de verdade.
3. **[anotação]** **Foto de até 20 cobranças.** A foto lê as 20 últimas cobranças de cada clínica; cobrança mais antiga não aparece na
   Central.
4. **[anotação]** **Aviso do Asaas da clínica fica lá depois do fim do contrato.** O `rx_clinica_apagar` apaga a chave; sem ela, o 32
   não consegue apagar o aviso no Asaas da clínica. Os avisos que chegarem são recusados (401). A clínica pode apagar em
   Asaas › Integrações › Webhooks.
5. **[anotação]** **Link do Asaas criado com o valor do momento.** Se a clínica muda o valor do tipo depois de o link ser criado, o
    link antigo continua com o valor antigo até a rotina ou a próxima consulta (o `rx_pagamento_dados` só reaproveita o
    link com o mesmo valor).

**Auditoria "pente fino" de 19/10/2026:** os oito achados do Asaas da RXSync (#154, F-01 a F-08) foram corrigidos pela
DEC-120 (`sql/053`), e a clínica que volta e o contratado parado (#159, #73), pela DEC-121. O que muda no dia a dia:
- **o ciclo não muda depois da cobrança:** o 20 mantém o primeiro pedido; o 31 lê a assinatura no Asaas antes de trocar o
  valor e só troca se o ciclo bater. A Implantação completa também fica como no primeiro pedido: vazio no cadastro é
  "não quis" (só a linha de antes do `sql/083` com `valor_setup` maior que zero conta como contratada). Antes do pente
  fino da camada 1 (B-03, 03/11/2026), o aceite repetido no mensal gravava a Implantação completa de quem a recusou, e o
  30 cobraria a taxa 7 dias depois do go-live;
- **cancelamento que falha no Asaas:** a clínica fica com "falta cancelar" (`asaas_cancelar_falta`), o 31 tenta de novo
  todo dia e só apaga os dados depois;
- **o 30 responde ao Asaas só depois de gravar** (erro no banco = o Asaas manda de novo). Se a fila de avisos do Asaas pausar
  depois de muitas falhas seguidas, reative em Integrações › Webhooks.

### Congelar, reativar e excluir pela Central (10/11/2026, DEC-205 e DEC-206)

- **O 31 na hora:** além das rodadas das 8h10 e de 15 em 15 minutos, o 31 tem o gatilho "Pedido da Central (agora)": o
  04 o chama sem esperar, com o código da clínica e o pedido. "apagar" (a clínica já está "Excluir agora") segue pelo
  mesmo apagar_dados da rodada das 8h10 (a Evolution, o Chatwoot, a FAQ e o cadastro); "desconectar" só faz o logout da
  instância (encerrada hoje ou congelada) e avisa em Clientes se a Evolution falhar.
- **Congelar:** a assinatura sai do Asaas pela fila da Central (`cancelar_assinatura`, que limpa o `asaas_assinatura_id`
  quando dá certo). A congelada não é cobrada nem suspensa (o "Decidir" pula a situação "Congelado") e o 31 avisa em
  Clientes 7 dias antes do fim dos 90 dias, no dia e a cada 7 dias depois. A congelada que a Central encerrou ("Excluir a
  clínica" sem o pedido, ou "Agendar o cancelamento") não é pulada no dia do `cancelar_em`: segue o cancelamento de
  sempre (o "Cancelado" e, 15 dias depois, os dados apagados; pente fino de 18/11/2026, R-01).
- **Reativar:** a assinatura nova vai pela mesma fila (`assinatura_recriar`, POST `/subscriptions`, com o valor, o ciclo e
  o vencimento escolhido); a `rx_asaas_pedido_resultado` grava o código `sub_…` da resposta no cadastro. O fim do ano
  contratado anda os dias congelados (`congelado_dias_total`). O vencimento vai até 90 dias; no plano anual à vista
  (assinatura anual), até o sugerido, que pode passar disso (até 12 meses; `sql/103`, DEC-215).
- **Excluir a pedido:** só a assinatura é cancelada; o cliente do Asaas e as cobranças pagas ficam (registro fiscal).
- **Os dados por e-mail:** o envio da Central ("Enviar os dados ao e-mail do cadastro") leva três planilhas: as conversas,
  a agenda e os pacientes (`rx_dados_clinica_csv`, nó "Ler pacientes e agenda").

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-578](../decisoes.md#dec-578) · A planilha das conversas (31) leva só texto, nunca fórmula
- [DEC-554](../decisoes.md#dec-554) · A clínica pausada a pedido que paga o atraso continua pausada
- [DEC-545](../decisoes.md#dec-545) · O "Conferir exclusão" do 31 roda para cada clínica
- [DEC-550](../decisoes.md#dec-550) · A taxa paga fica marcada como tratada ("Marcar taxa tratada")
- [DEC-520](../decisoes.md#dec-520) · O resumo do dia do 31 saiu; os avisos de dinheiro pela rota do tipo (`sql/298`)
- [DEC-412](../decisoes.md#dec-412) · A exclusão de quem nunca foi ao ar apaga a caixa do WhatsApp achada pelo webhook da instância (o 25 e o 31), nunca a de outra clínica; sem caixa, não chama o Chatwoot
- [DEC-414](../decisoes.md#dec-414) · Sem a caixa do teste no cadastro, o "Apagar inbox de teste" do 25 e do 31 não roda (o "Tem caixa de teste?"; antes, `/inboxes/0`)
- [DEC-376](../decisoes.md#dec-376) · O Pacote C da #265: a coluna `cadastro.token_autoedicao` passa a `chave_interna` (`sql/203`); os workflows 31 leem e gravam pelo nome novo
- [DEC-038](../decisoes.md#dec-038) · Fim do teste ou do contrato apaga todos os dados da clínica
- [DEC-048](../decisoes.md#dec-048) · Quem decide o preço é o servidor
- [DEC-064](../decisoes.md#dec-064) · Plano e cobrança pela Central: fila do Asaas, foto diária, preço especial com combinado
- [DEC-065](../decisoes.md#dec-065) · Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-099](../decisoes.md#dec-099) · Link de pagamento para a consulta marcada pela equipe, só quando ela pede
- [DEC-105](../decisoes.md#dec-105) · Exclusões do titular ficam no fim do contrato; data do aceite num formato só; vaga da fila limpa
- [DEC-114](../decisoes.md#dec-114) · Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados"
- [DEC-120](../decisoes.md#dec-120) · Asaas da RXSync: ciclo mantido depois da cobrança, cancelamento conferido, atraso por clínica, aviso respondido depois de gravar
- [DEC-121](../decisoes.md#dec-121) · A clínica que volta recomeça limpa; o contratado que para antes do go-live tem destino
- [DEC-149](../decisoes.md#dec-149) · Os contatos da clínica que sai saem do Chatwoot, com proteções; os antigos só com o "pode" do Jean
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor (os e-mails no visual novo: entrega 5)
- [DEC-182](../decisoes.md#dec-182) · Implantação completa opcional (R$ 999, nos dois planos), cobrada junto com a primeira cobrança; o 30 só cria a cobrança avulsa de quem contratou (`valor_setup`), com o nome "Implantação completa"
- [DEC-473](../decisoes.md#dec-473) · Sai o caminho `/link-pagamento` do 30, que só a página de contratação antiga chamava; o `/cobrar-agora` fica (o 24 chama)
- [DEC-185](../decisoes.md#dec-185) · Asaas da RXSync na produção: o que ficou pronto para o dia da troca (o 30 não cobra a clínica de teste da cobrança na produção); aplicada pela DEC-388
- [DEC-388](../decisoes.md#dec-388) · O Asaas da RXSync sai do sandbox (`sql/205`): a chave em `producao`, as clínicas de teste sem os números do sandbox, a CLI-904 com a assinatura de produção a partir de 15/01/2027, a CLI-914 sem os números do sandbox e como a clínica de teste da cobrança (sem cobrança) e o aviso de quem sobrar
- [DEC-390](../decisoes.md#dec-390) · A credencial do Asaas da RXSync se chama "Asaas" (antes "Asaas Sandbox"), só com o `api.asaas.com`; os textos do sandbox nos workflows e no mapa passam a valer para a produção, sem mudar o que os workflows fazem
- [DEC-397](../decisoes.md#dec-397) · A falha dada por feita (a do e-mail de cobrança do 24) guarda o `feita_em`, que nada zera: o 01 a fecha mesmo se outra falha do 24 entrar no meio (`sql/214`)
- [DEC-391](../decisoes.md#dec-391) · Sem a reserva do sandbox nos nós Code do Asaas da RXSync: sem o endereço vindo do banco, nenhuma chamada ao Asaas sai e a falha fica na Central (no 25, no 30 e na rotina do dia do 31, param só os itens do Asaas e a rodada segue; o salvar do 24 grava o cadastro, e a falha do e-mail, uma por clínica, fecha quando o e-mail dela chega ao Asaas, `sql/208`; os e-mails do fim do teste saem sem a frase do link; o 31 grava no `cancelar_em` o dia em que o cancelamento saiu, e a clínica nunca é apagada antes da data informada a ela); com ele, tudo igual; a clínica de teste da cobrança apagada sai da `cobranca_teste_cliente` (`sql/207`)
- [DEC-485](../decisoes.md#dec-485) · A previsão ("se todos os leads fecharem" e "o mais provável"), a `rx_crm_receita`, com a chave `tela_leads_crm`
- [DEC-483](../decisoes.md#dec-483) · Cliente é só quem já paga: a `cadastro.cliente_desde`
- [DEC-484](../decisoes.md#dec-484) · A receita numa conta só (a pausada a pedido conta, a que nunca pagou não), a `receita_movimentos` e o estorno no 30
- [DEC-500](../decisoes.md#dec-500) · Os e-mails do 30 e do 31 dizem "a assistente da Clínica ...", pela regra única do nome da clínica
- [DEC-188](../decisoes.md#dec-188) · Pix fora do Asaas: primeiro vencimento combinado, Implantação paga, sem avisos do Asaas; quem conta na receita mensal mudou na DEC-484
- [DEC-197](../decisoes.md#dec-197) · "Ajustes da agenda"; "Como a clínica recebe" com o link de cada tipo; token e ID do negócio juntos no Reservio; a lista de plataformas
- [DEC-205](../decisoes.md#dec-205) · Excluir a clínica de verdade na hora só a pedido dela; sem o pedido, encerra hoje e desconecta na hora; a Central chama o 31 na hora
- [DEC-206](../decisoes.md#dec-206) · Congelar, renovar e reativar; a lista sem as que saíram; o cadastro numa folha só; conversas, agenda e pacientes por e-mail
- [DEC-215](../decisoes.md#dec-215) · Reativar a clínica do plano anual à vista até o vencimento sugerido (`sql/103`)
- [DEC-223](../decisoes.md#dec-223) · Pix fora do Asaas sem atraso nem suspensão (`pagamento_fora_asaas`, `sql/108`; vencimento todo dia 15) e o WhatsApp que cai: faixa no painel e e-mail à clínica
- [DEC-227](../decisoes.md#dec-227) · A clínica CLI-904 fica: sem cobrança em 15/12/2026, a próxima em 15/01/2027, sem cancelamento (`sql/113`)
- [DEC-455](../decisoes.md#dec-455) · O `cobranca.atrasada` com o vencimento, um por cobrança, na `maria_eventos` (`sql/256`)
- [DEC-279](../decisoes.md#dec-279) · O 31 põe a mensalidade em atraso na fila da Maria (`cobranca.atrasada`, `sql/135`); hoje, ligada
- [DEC-283](../decisoes.md#dec-283) · O pagar da conta em teste sem plano (`sql/137`): a `rx_conta_pagar` grava o plano, o valor da tabela `precos` e os dados de quem paga, e o 24 pede a cobrança ao 30 como no "pagar o teste"; o 30 não muda
- [DEC-290](../decisoes.md#dec-290) · O conectar do Asaas confere a versão dos Termos pela regra da clínica (`rx_termos_vigente_clinica`), não mais pela geral
- [DEC-297](../decisoes.md#dec-297) · O programa de indicação, parte 1 (`sql/147`): a tabela `indicacoes`, o código de cada clínica que já pagou e a chave `indicacao_ligada` (ligada pelo `sql/236`); os tipos da fila `desconto_primeira`, `indicacao_conferir`, `indicacao_mes_conferir` e `indicacao_mes` com o índice único parcial (um pedido por cobrança)
- [DEC-298](../decisoes.md#dec-298) · O programa de indicação, parte 2 (`sql/148`): os 15% na primeira mensalidade pela fila, o pagamento no 30 (cheio ou com desconto) e a rodada do dia que confere o pagamento e remove a mensalidade do mês grátis; o Pix combinado e o anual à vista de quem indicou para conferir; ligado pelo `sql/236`
- [DEC-462](../decisoes.md#dec-462) · Os e-mails de dinheiro e de contrato pelo 33, com a prova do envio; a suspensão só conta de um aviso que saiu (`sql/261`)
- [DEC-457](../decisoes.md#dec-457) · O aviso à equipe do e-mail do mês grátis só conta depois de sair (`sql/257`)
- [DEC-454](../decisoes.md#dec-454) · O e-mail à clínica que ganhou 1 mês grátis por indicar outra, pelo 31 (`sql/255`)
- [DEC-450](../decisoes.md#dec-450) · A conferência da indicação reconhece o mesmo celular com ou sem o 9 (`sql/252`)
- [DEC-428](../decisoes.md#dec-428) · Tirar uma clínica do programa de indicação (`sql/237`): o link não vale e nenhum mês novo nasce na rodada; o que já ganhou fica
- [DEC-427](../decisoes.md#dec-427) · O programa de indicação ligado: a chave `indicacao_ligada` a SIM (`sql/236`); o 30 dá os 15% e o 31 roda o mês grátis, com o Asaas em produção
- [DEC-502](../decisoes.md#dec-502) · A cobrança do teste encerrado com atraso conta os 15 dias do encerramento (`sql/286`)
- [DEC-302](../decisoes.md#dec-302) · O resumo do contrato no "Escolher o plano" (o 24 manda a franquia no `assinatura_ver` da conta sem plano) e os 7 dias para desistir por escolha da RXSync; a devolução é à mão: o Jean confere o primeiro pagamento, estorna no Asaas, cancela a assinatura lá e agenda o cancelamento na Central
- [DEC-503](../decisoes.md#dec-503) · O resumo do dia do 31: o teste em curso no ar e em implantação, e a contratada em implantação (mudou na DEC-520)
- [DEC-516](../decisoes.md#dec-516) · A assinatura nova sem a oferta do Pix Automático (30 e fila do 31, `sql/296`); os eventos dele são ignorados pelo 30
- [DEC-517](../decisoes.md#dec-517) · A nota fiscal na `nfse_config`, com os campos de 2027, desligada (`sql/297`)
