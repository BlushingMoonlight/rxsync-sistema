# Jornadas de ponta a ponta

[← Mapa](README.md)

As jornadas que cruzam vários workflows, do primeiro clique à última gravação. Os detalhes de cada workflow estão nas
páginas por área ([atendimento](atendimento.md), [clientes](clientes.md), [financeiro](financeiro.md),
[sistema](sistema.md), [site](site.md), [painel](painel.md)).

**Índice:** 1. Paciente → resposta · 2. Agendar, remarcar e cancelar · 3. Lembretes, fila e mensagens automáticas ·
4. Contratação e cobrança · 5. Teste grátis · 6. Aceite dos termos · 7. Pacientes: cadastro e importação ·
8. Assistente de gestão · 9. Urgência · 10. Documento enviado pelo paciente · 11. Fim do teste ou do contrato ·
12. Exclusão de um paciente · 13. Sistema da clínica Enterprise · 14. Visitante do site · 15. Mudança no código

Estas jornadas contam o lado do servidor. As 5 jornadas contadas por quem usa (visitante, equipe, dono, paciente e
Jean), com os buracos de cada uma, estão no [painel novo](painel-novo.md#5-as-5-jornadas-de-quem-usa) (DEC-156).

## 1. Paciente manda mensagem no WhatsApp até a resposta

```mermaid
sequenceDiagram
  participant P as Paciente
  participant E as Evolution + Chatwoot
  participant W as Workflow 10
  participant B as Postgres
  participant O as IA (o Claude, OpenAI de reserva e nos arquivos)
  P->>E: mensagem (texto, áudio, foto)
  E->>W: webhook /chatwoot
  W->>O: áudio vira texto · foto/PDF é lido
  W->>B: cadastro pelo inbox, conversou, franquia
  W->>E: relê a conversa (equipe falou há pouco?)
  Note over W,O: calada: só lê se é urgência (DEC-587)
  W->>O: agente com cadastro, FAQ, histórico e ferramentas
  O->>B: ferramentas (horários, consulta, fila...)
  W->>E: confere se ainda é a última e envia
  E->>P: resposta
  W->>B: soma o uso do mês
```

| Origem | Destino | O que passa |
|---|---|---|
| Paciente | Evolution API → Chatwoot | A mensagem entra na caixa (inbox) da clínica. |
| Chatwoot | 10 | Webhook; segue só mensagem recebida em conversa sem atendente designado. |
| 10 | OpenAI | Áudio (`gpt-transcribe`); foto ou PDF só fora do Essencial (nota interna e `documentos_recebidos`). |
| 10 | Postgres | Clínica pelo `inbox_id` (precisa `ativo = 'SIM'`), `rx_marcar_conversou`, franquia do mês. Número do dono → [jornada 8](#8-assistente-de-gestão-assistente-do-dono); número da equipe → aviso `mensagem_equipe` e silêncio. |
| 10 | Chatwoot | Silêncio se a equipe respondeu há menos de 12 horas (ou mais, pelo `pausa_humano_horas`); calada, um modelo barato ainda lê se a mensagem é urgência (DEC-587); espera um instante para juntar mensagens seguidas. |
| 10 | 08 (o Claude, com a OpenAI de reserva) e Postgres | O agente decide e usa as ferramentas ([lista](atendimento.md#10-ferramentas-da-ia)). |
| 10 | Chatwoot → paciente | Confere de novo se chegou mensagem mais nova; confere a resposta (sem pergunta repetida, sem a apresentação depois da primeira, sem anunciar limitação diante de arquivo) e envia em até 3 balões; soma em `uso_mensagens`. Nunca retoma a conversa sozinha (DEC-272, DEC-282). |

## 2. Agendamento, remarcação e cancelamento

```mermaid
flowchart LR
  IA[10 IA no WhatsApp] --> AG[(agendamentos)]
  PAI[Painel] --> W24[24]
  DONO[13 assistente] --> W24
  API[26 API Enterprise] --> W24
  W24 --> AG
  RES[12 Reservio] <--> AG
  IA -->|com o Reservio: horarios_reservio,<br/>marcar_reservio, remarcar_reservio| RES
  W24 -->|com o Reservio: criar, remarcar,<br/>cancelar, bloquear| RES
  AG -->|gatilho| AV[(avisos_saida)] --> W27[27 sistema da clínica]
  AG -->|cancelada| W11[11 oferece a vaga]
  RES -->|o que a API não faz| PEND[(integracao_pendencias<br/>Para fazer no Reservio)]
```

| Origem | Destino | O que passa |
|---|---|---|
| IA (10) | `agendamentos`, `pacientes` | `horarios_livres` → a pessoa escolhe → `criar_agendamento` (confirmado na hora, `criado_por = 'ia'`, briefing, paciente achado ou criado, respostas da pré-consulta). Regras da grade conferidas no banco (`rx_agenda_regras`: passado, antecedência, limite de dias, conflito, intervalo; duração do tipo ou a padrão). Remarcar = `remarcar_agendamento` (a mesma consulta, DEC-104). Cancelar = `cancelar_agendamento` pelo horário exato, só consulta futura. Remarcar, cancelar e confirmar só mexem na consulta desta conversa ou deste número de WhatsApp; a de outra pessoa fica com a equipe (DEC-122). |
| Painel, assistente do dono, API | 24 → `agendamentos` | `agenda_criar`, `agenda_editar` (remarcar de verdade: muda o horário da mesma consulta), `agenda_cancelar`, `agenda_excluir`, bloqueios de horário. `alterado_por` = painel, assistente ou api. |
| Reservio | 12 → `agendamentos` | A cada 2 min, o que mudou lá entra aqui (`origem_externa = 'reservio'`; a primeira leitura traz todas as reservas). Com o Reservio conectado (DEC-173), a assistente oferece os horários livres do Reservio na hora, só dos serviços que a clínica marcou, e cria a reserva lá antes de confirmar; a equipe, o assistente de gestão e a API passam pelo 24 → 12 e a reserva é criada na hora. |
| `agendamentos` | `avisos_saida` → 27 | Gatilho: `agendou`, `remarcou`, `cancelou` (só para clínica Enterprise com destino ligado). |
| Consulta cancelada | 11 → paciente da fila | Vira vaga oferecida a quem espera (fora do Essencial). |
| Cancelar, remarcar (a reserva antiga) ou bloquear numa clínica com Reservio | 12 → `integracao_pendencias` → WhatsApp de alertas (ou Central › Avisos) e painel | A API do Reservio não faz: vira pendência com quem fez (paciente, equipe, assistente de gestão, API), aparece em Hoje ("Precisa de você") e no "Filtro" da Agenda com "Já fiz" (DEC-248) e some sozinha quando a reserva volta cancelada do Reservio. |

## 3. Lembretes, fila de espera e mensagens automáticas

```mermaid
flowchart LR
  M([Consulta marcada]) --> L[11 lembretes<br/>ex.: 24 h e 2 h antes]
  L --> CP[10 confirmar_presenca]
  M --> C([Consulta])
  C -->|menos quem faltou| PS[11 pesquisa<br/>X horas depois]
  PS --> NT[10 registrar_avaliacao<br/>e convite do Google]
  PS -->|sem resposta 2 a 7 dias| GG[14 convite do Google]
  C -->|prazo de retorno| RT[14 retorno vencido]
  C -->|faltou ontem,<br/>ligado pela clínica| FA[14 convite para<br/>marcar de novo]
  C -->|90, 180 ou 365 dias| RA[14 convite para voltar]
  X([Consulta cancelada]) --> F[11 oferta para a fila] --> AV[10 aceitar ou recusar]
```

| Origem | Destino | O que passa |
|---|---|---|
| 11 | Paciente | Lembretes nos horários de `lembrete_horarios`, das 8h às 20h. A resposta "vou" vira `confirmar_presenca` (10), na consulta do lembrete (com mais de uma, a IA pergunta qual). O lembrete que o Chatwoot recusa tem até 3 tentativas; depois a RXSync é avisada (DEC-123). |
| 11 | Paciente | Pesquisa de satisfação (fora do Essencial, ligada no painel), 1 por paciente a cada 30 dias. A nota volta pelo 10; nota baixa avisa a equipe; convite do Google para qualquer nota (1 a cada 365 dias). |
| 14 | Paciente | Só para quem já conversou com a clínica, fora do Essencial, dia útil das 9h às 18h, 1 por clínica a cada 10 min: convite do Google para quem não respondeu a pesquisa, convite a quem faltou ontem (`func_falta`, DEC-601), retorno vencido e convite para quem sumiu. "SAIR" (ou o `nao_contatar` da IA) para tudo. |
| 11 | Paciente da fila | Oferta da vaga com prazo; aceitou (`aceitar_vaga`) marca a consulta; recusou volta para a fila; venceu, a vaga vai para o próximo e a pessoa é avisada; a oferta que não saiu também passa ao próximo (DEC-123). |
| 10 | Paciente | Retomada: saiu (DEC-272). A assistente nunca puxa conversa parada sozinha; só responde mensagem nova do paciente. |
| Todos | `uso_mensagens` | Cada mensagem enviada conta na franquia do mês. |

## 4. Contratação, onboarding, go-live e cobrança da clínica (contratado)

Desde a DEC-285, o `contratar.html` só cria a conta (o nome, o e-mail, o WhatsApp, o aceite e o código no e-mail); o painel abre no primeiro acesso ("Sobre a clínica" e "Conectar o WhatsApp") e o plano e o pagamento ficam em Conta › Plano e pagamento (DEC-283). Quem contratou pelo caminho anterior (o aceite e o pagamento antes de começar) recebe do 21 o "Entrar no painel" e segue daí; o 25 cuida do contrato que não foi pago ou que parou (DEC-121).

```mermaid
sequenceDiagram
  participant S as Site
  participant N as n8n
  participant A as Asaas
  participant C as Clínica (e-mail)
  S->>N: 20 criar a conta (conta_pedir)
  N->>C: código de 6 dígitos
  S->>N: 20 o código certo (conta_confirmar) → Em teste, painel aberto
  C->>N: 29 Sobre a clínica (conta_minimo) → Em implantação
  C->>N: 23 Testar a assistente (opcional)
  C->>N: 23 Conectar o WhatsApp no painel → Ativo, 7 dias de teste
  N->>C: no ar + link do painel
  C->>N: 24 Escolher o plano, em Conta › Plano e pagamento
  N->>A: 30 cliente e assinatura (e a Implantação completa, se marcada)
  N->>C: link de pagamento
  A->>N: 30 pagamento confirmado → Pago
  N->>N: 25 vira contratado e segue no ar
  N->>A: 31 todo dia: atraso, troca de valor, cancelamento
```

| Origem | Destino | O que passa |
|---|---|---|
| `contratar.html` | 20 | `conta_pedir` e `conta_confirmar`: a conta nasce "Em teste", sem plano, com o aceite dos Termos e da Política. O pedido de contratar de antes é recusado (409) desde a DEC-301. |
| 24 (painel) | 30 | "Escolher o plano" ou pagar o teste pede a cobrança na hora (`/cobrar-agora`); o link vai ao e-mail da conta (o relógio de 15 min cobre se falhar). |
| 30 | Asaas, e-mail | Cliente e assinatura (mensal ou anual); a Implantação completa, se a clínica a marcou, vai junto da primeira cobrança (DEC-182; a cobrança avulsa 7 dias depois do go-live ficou só para quem contratou do jeito antigo). |
| Asaas | 30 | 1º pagamento confirmado (valor conferido) → `status = 'Pago'`. |
| 21 → 29 → 23 | Clínica | O e-mail "Entrar no painel" (21), "Sobre a clínica" com a aprovação do responsável técnico (29, `conta_minimo`, desde a DEC-301) e a conexão do WhatsApp (23); no go-live, `ativo = 'SIM'`, `status = 'Ativo'` e o link do painel. |
| 31 | Clínica | Todo dia: atraso (aviso, suspensão, reativação), troca de valor e cancelamento agendado ([financeiro](financeiro.md)). |

## 5. Teste grátis de 7 dias

Desde a DEC-285, o teste começa pelo criar a conta do `contratar.html` (a conta nasce "Em teste", sem plano e sem cartão, um teste por WhatsApp).

```mermaid
flowchart LR
  A[20 criar a conta:<br/>conta_confirmar<br/>Em teste, sem plano] --> C[29 Sobre a clínica:<br/>conta_minimo<br/>Em implantação]
  C --> V[Ver a assistente responder<br/>23 testar, opcional<br/>DEC-580]
  V --> AG[As consultas já marcadas:<br/>lançar, ou conectar já com<br/>a marcação desligada<br/>DEC-579]
  AG --> D[23 Conectar o WhatsApp<br/>go-live, trial_fim = +7 dias]
  C -.->|parou 30 dias<br/>sem conectar| I
  D --> E[25 aviso 2 dias antes:<br/>escolher o plano]
  E --> PL[Conta › Plano e pagamento:<br/>24 chama o 30, que cobra]
  PL --> F{Pagou?}
  F -->|sim| G[30 Pago → 25 religa<br/>contratado]
  F -->|não| H[25 Teste encerrado<br/>assistente pausada]
  H -->|15 dias| I[25 apaga os dados]
```

| Origem | Destino | O que passa |
|---|---|---|
| Criar a conta (a tela do CP-3) | 20 `conta_pedir` e `conta_confirmar` | O cadastro progressivo (DEC-280, `sql/136`): o nome, o e-mail, o WhatsApp e o aceite; o código no e-mail; a conta nasce "Em teste", sem plano e sem senha, com a sessão do painel. Um teste por WhatsApp (no lugar do "CPF/CNPJ que já testou"); o CPF ou CNPJ só no pagar (CP-4). |
| Painel | 29 `conta_minimo` | O mínimo (o nome da clínica, o que atende, o endereço e os horários) no lugar do 21 e do formulário antigo: a conta passa a "Em implantação" e segue para conectar, pelo 23. |
| Painel | 23 | Conectar o WhatsApp: o teste conta a partir do go-live (`trial_fim`). |
| Painel | 23 `testar` | Antes ou durante o teste, dá para conversar com a assistente no site (`teste.html`). |
| 25 | Clínica | Aviso 2 dias antes; no dia seguinte ao fim, a assistente para e vai o e-mail de cobrança (o 30 cria a cobrança a partir do aviso; se contratada, a Implantação completa vai junto na primeira cobrança). |
| Asaas → 30 → 25 | `cadastro` | Pagou: `Pago`, e o 25 religa e passa para `contratado`. Pode pagar antes pelo painel (`assinatura_pagar_teste`). A conta do cadastro progressivo, sem plano, escolhe o plano e paga em Conta › Plano e pagamento › "Escolher o plano" (`assinatura_escolher_plano`, DEC-283); o 25 manda escolher o plano no aviso e no fim do teste. |
| 25 | Central (Avisos) | Teste parado 3 dias sem ir ao ar; exclusão de dados avisada um dia antes. |

## 6. Aceite dos termos

Desde a DEC-285, o aceite é o do criar a conta: uma caixa única dos Termos (com o Anexo II) e da Política, e a conta nasce
depois do código no e-mail. Desde a DEC-286, a versão é a v12, que descreve esse caminho (cláusulas 1.1, 1.3 e 4.13).
A versão vigente é a v20 (DEC-561). O aceite preenchido com o CPF ou CNPJ, da etapa 3 do contratar antigo, acabou na DEC-301.

```mermaid
flowchart LR
  F[contratar.html<br/>Criar a conta] -->|link| T[termos/ na versão vigente<br/>e a Política]
  F -->|conta_pedir:<br/>a versão e o aceite| W20[20]
  W20 -->|código no e-mail| CF[conta_confirmar]
  CF --> CAD[(cadastro: versao_termos,<br/>data_aceite, ip_aceite)]
  CF --> ACE[(aceites_documentos:<br/>Termos, Anexo II e Política)]
  PN[painel, com versão nova:<br/>Li e aceito] -->|29 termos_aceitar| ACE
  O[painel: Sobre a clínica] -->|responsável técnico aprova, opcional desde a DEC-335| W29[29 conta_minimo] --> AP[(aprovacao_conteudo,<br/>data_aprovacao,<br/>aprovacao_registro)]
```

| Origem | Destino | O que passa |
|---|---|---|
| `contratar.html` | `termos/2026-12-v20.html` e `privacidade.html` | Os links da caixa única do aceite, na versão vigente. |
| Criar a conta (`contratar.html`, DEC-285) | 20 `conta_pedir` e `conta_confirmar` | A versão dos Termos e a da Política que a página mostra; com o link de indicação (`?indicacao=`, DEC-299), também o `indicacao`, que a `rx_conta_pedir` guarda no lead (`cadastro.indicacao_recebida`, o primeiro fica) e a `rx_conta_confirmar` transforma na indicação (Em teste ou Para conferir, `sql/149`); a `rx_conta_pedir` acha o lead de antes só pelo e-mail (nunca aproveita o lead de outro e-mail pelo telefone: o lead antigo do mesmo telefone vira o lead repetido da conta depois do e-mail confirmado, pela DEC-396; DEC-425) e grava a versão da página se ela está nas aceitas do contrato novo (`rx_termos_vigente`, `sql/139`) e, senão, a vigente; o `conta_confirmar` cria a conta com o nome e o WhatsApp do pedido daquele código (`sql/139`), grava no `cadastro` o nome, o e-mail, o WhatsApp, a data, o IP e a versão, e na `aceites_documentos` (`cadastro_conta`) os Termos, o Anexo II (`dpa`, a mesma versão) e a Política, com o nome, o e-mail, o WhatsApp, a hora, o IP e o navegador. Sem CPF, CNPJ nem razão social (cláusula 1.3 dos Termos v12, DEC-286). |
| Painel, a faixa "Termos atualizados" | 29 `termos_aceitar` | O aceite de uma versão nova por quem já tem conta (DEC-113, DEC-290). |
| Painel, "Sobre a clínica" (desde a DEC-301; antes, o `onboarding.html` e o 22) | 29 `conta_minimo` | Aprovação do conteúdo pelo responsável técnico (o nome, o registro no conselho e a declaração), com a data, a hora e a versão do conteúdo (cláusula 9.2). A conta nova só vai ao ar com ela (o 23). |

## 7. Pacientes: cadastro e importação

```mermaid
flowchart LR
  IA[10 IA ao marcar] --> P[(pacientes)]
  AG[24 agenda do painel] --> P
  RS[12 Reservio] --> P
  AB[24 Pacientes no painel<br/>criar e editar] --> P
  IM[24 importação de pacientes<br/>ou da agenda, lotes de 500] --> P
  P --> J[juntar]
  P --> X[excluir]
  P --> NC[não contatar]
  W10[10 cada mensagem] -->|conversou_em| P
```

| Origem | Destino | O que passa |
|---|---|---|
| IA, agenda do painel, Reservio | `pacientes` | Paciente achado pela clínica + telefone (DDD + 8) + nome com acento, ou criado (`P-xxxxx`). |
| Pacientes do painel (Gestão) | `rx_paciente_painel` | Criar e editar (duplicado = mesmo telefone + nome sem acento), ficha, juntar, excluir, não contatar. |
| Importar (Gestão) | `rx_paciente_importar` | O CSV é lido no aparelho; prévia (novos, já cadastrados, parecidos, com erro) e gravação em lotes de 500; desfazer em até 7 dias. |
| 10 | `pacientes.conversou_em` | Quem já conversou no WhatsApp. Paciente importado só recebe mensagens de relacionamento (14) depois de conversar. |
| Assistente de gestão | Pacientes (do painel) | `ver_paciente`, só leitura. |

## 8. Assistente de gestão (assistente do dono)

```mermaid
flowchart LR
  P[Painel: chat] --> W13[13]
  WA[Dono no WhatsApp<br/>da clínica, chamando<br/>pelo nome] --> W10[10 É o dono?] --> W13
  W13 --> IA[Agente do dono]
  IA -->|ler| W24[24]
  IA -->|mudar, com dono_pode_editar| AC[13 ação] --> W24
  IA -->|recado a pacientes| CW[Chatwoot]
  T([Horário do resumo]) --> W13b[13 resumo do dia] --> WD[WhatsApp do dono]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel (chat) ou WhatsApp | 13 | Fora do Essencial e com o assistente ligado; até `dono_limite_dia` perguntas por dia (60). No WhatsApp, só a mensagem que chama o assistente pelo nome (DEC-498). |
| Agente do dono | 24 | Lê agenda, grade, resultados, documentos, fila, avaliações, assinatura e pacientes; muda consultas, bloqueios, grade e textos (se `dono_pode_editar`). |
| Agente do dono | Chatwoot | Recado operacional para até 30 pacientes com conversa. |
| 13 (a cada 15 min) | WhatsApp do dono | Resumo do dia no `briefing_horario`, nos dias de `briefing_dias`; às segundas, números da semana. |

## 9. Urgência e pedido de atendente

| Origem | Destino | O que passa |
|---|---|---|
| Paciente | 10 | Sinal de urgência, pedido de falar com uma pessoa ou assunto em `gatilhos_escalonamento`. |
| IA (`acionar_equipe`) | 10 ("Ferramenta da IA", por dentro do n8n, DEC-296) → Evolution API | WhatsApp para o `whatsapp_alerta`, pelo número da clínica (nome, telefone, motivo). Se não chegar, a IA não diz que avisou: passa o telefone da recepção (e o de urgência) e continua respondendo (DEC-123). |
| 10 | Chatwoot | Nota interna "Equipe acionada": a IA fica em silêncio pelo `pausa_humano_horas`. |
| 10 | Central (Avisos, sem dados do paciente, DEC-194) | Se o WhatsApp não saiu. |
| 10 | `avisos_saida` | Aviso `encaminhado` (Enterprise). |

## 10. Documento enviado pelo paciente

| Origem | Destino | O que passa |
|---|---|---|
| Paciente | 10 | Foto ou PDF (até 8 MB). |
| 10 | OpenAI | Só fora do Essencial e com `func_documentos`: tipo, resumo administrativo e dados (sem conteúdo clínico). |
| 10 | Chatwoot, `documentos_recebidos` | Nota interna para a equipe e registro; a IA responde sabendo o que é. Essencial ou arquivo grande: a IA diz que a equipe vai ver. |
| Painel | 24 | Agenda, visão Documentos (o caminho que o servidor cita continua "Agenda › Documentos"): ver e excluir. |

## 11. Fim do teste ou do contrato e exclusão dos dados

```mermaid
flowchart LR
  D([dono: Cancelar e excluir a conta]) -->|29: link por e-mail,<br/>confirmar em conta-excluir.html| K{caso}
  K -->|teste| A
  K -->|mensal: +30 dias<br/>sem go-live: hoje| B
  K -->|anual| EQ[pedido para a equipe]
  A[Teste encerrado há 15 dias<br/>ou parado 30 dias] --> W25[25]
  B[Contrato cancelado há 15 dias] --> W31[31]
  W25 & W31 --> AV[Aviso na Central<br/>um ciclo antes]
  AV --> X[Asaas · Evolution · Chatwoot<br/>rx_clinica_apagar · FAQ]
  X --> CAD[(cadastro fica:<br/>Dados apagados)]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel (Conta › Plano e pagamento, botão Cancelar e excluir a conta, no fim) | 29 → `conta_exclusoes` | Desde o `sql/051` (DEC-114): o dono pede; o link vai para o e-mail dele (24 horas, uma vez só); confirmar em `conta-excluir.html` grava `cancelar_em` (mensal: hoje + 30; sem go-live: hoje), encerra o teste no mesmo dia ou vira pedido para a equipe (anual). A prova do pedido fica 5 anos depois do fim do contrato. Antes de pedir, o dono baixa a agenda e os pacientes em Conta › Baixar meus dados. |
| 31 (cancelamento) | Asaas, Evolution, `cadastro` | No dia de `cancelar_em`: cancela a assinatura, desconecta o WhatsApp, `status = 'Cancelado'`, apaga os tokens do painel e da conexão. |
| 25 e 31 | Central (Avisos, Sistema) | Aviso de que os dados serão apagados; dá para adiar com `expurgo_aviso`. |
| 25 e 31 | Asaas, Evolution API, Chatwoot, Postgres | Cancela cobranças, apaga a instância e as caixas, `rx_clinica_apagar` (todas as tabelas da clínica), esvazia a FAQ e limpa o cadastro. |

## 12. Exclusão de um paciente (pedido do titular)

| Origem | Destino | O que passa |
|---|---|---|
| Painel (Pacientes) | 24 → `rx_paciente_excluir` | Recusa se houver consulta futura. Anonimiza as consultas passadas; apaga respostas, registro de avisos, avisos de remarcação (`sql/327`), lugar na fila, códigos juntados e (se ninguém mais usa o telefone) os documentos. |
| `rx_paciente_excluir` | `pacientes_exclusoes`, `avisos_saida` | Fica só o código, a data e a origem; aviso `paciente_excluido` (Enterprise). O Chatwoot e o WhatsApp da clínica não são mexidos. |

## 13. Sistema da clínica Enterprise

| Origem | Destino | O que passa |
|---|---|---|
| Equipe RXSync | Central (ou o terminal do Postgres, com a chave da Central desligada) | Cria a chave (`chave_api_criar` → `rx_api_chave_criar`) e liga o destino dos avisos (`aviso_destino_definir` → `rx_aviso_destino_definir`), com a chave inteira e o segredo só na tela, uma vez (DEC-066). |
| Sistema da clínica | 26 | Consulta paciente; lê e muda agenda e configurações (pelo 24); pede mensagens. |
| 28 | Paciente | Envia o que foi pedido, com limites e intervalo, só para quem já tem conversa. |
| 27 | Sistema da clínica | Avisos assinados: agenda, encaminhado, mensagem da equipe, resultado dos envios, paciente juntado ou excluído. |

## 14. Visitante do site

| Origem | Destino | O que passa |
|---|---|---|
| `index.html` | 40 | Mini teste: 5 mensagens só na conversa (a agenda de exemplo fica no servidor, DEC-204); o lead vai para Vendas. |
| `index.html` | 41 | Pedido de demonstração; Vendas recebe só "veja na Central", sem dados (DEC-061); os dados ficam em Central › Leads (desde o `sql/124`). |
| E-mail para a RXSync | Resend → 41 | Vai para Suporte. |
| Painel sem senha | 29 `senha_pedir` | A clínica entra com e-mail, senha e código (DEC-097); quem ainda não tem senha toca em "Criar senha" e recebe o código no e-mail. O `reenviar` do 24 saiu no `sql/100` (DEC-212). |

## 15. Mudança no código (como algo chega ao ar)

| Origem | Destino | O que passa |
|---|---|---|
| Claude | Pull request | Mudança em `n8n/`, `sql/` ou no site, com `verificar.mjs` (ou `verificar_site.mjs`) no GitHub. |
| Orquestrador (CI verde e revisor sem bloqueio; PR que apaga dado em produção, com o ok do Jean; DEC-222) | Merge | Publicação: workflow 00, SQL novos, workflows alterados ([sistema](sistema.md)); o site vai pelo GitHub Pages. |
| n8n | ramo `copia-n8n` | Cópia diária às 6h (ou pedida com `.github/backup-agora`, por PR). |
| Qualquer falha | 01 → Central (Saúde do sistema e Avisos) | Nome do workflow, nó e o tipo do erro. |

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]; as listas do que já saiu não levam.

1. **[anotação]** **Remarcar pela IA não oferece o horário antigo à fila.** Desde a DEC-104, a IA remarca a mesma consulta
   (`remarcou`, como o painel); a vaga antiga não vai para a fila de espera (só a de consulta cancelada vai).
2. **[anotação]** **As conversas saem a pedido** (DEC-131). A agenda e os pacientes o dono baixa no painel (DEC-114), também nos 15
   dias depois do fim do contrato ou do teste (o painel abre só para baixar e sair). As conversas (cláusula 19.2) saem
   quando a clínica pede: o Jean toca em "Enviar conversas" na ficha da clínica (Central, nível 2) e o 31 manda o CSV
   direto para o e-mail do cadastro. Se ninguém pedir em 15 dias, as caixas são apagadas com os dados.
3. **[anotação]** **Termos atualizados (DEC-113, `sql/050`).** Desde a v6, o painel pergunta ao abrir (`termos_estado`) e mostra "Termos
   atualizados" a quem ainda não aceitou; o aceite vai para `aceites_documentos` com data, IP e navegador. Antes da
   vigência (20/11/2026) dá para deixar para depois; depois dela, o uso grava o aceite tácito (cláusula 20.4). Quem não
   abre o painel só tem o aceite tácito registrado quando abrir. O aviso de 30 dias é o
   e-mail que o Jean manda à mão a cada clínica (DEC-501; o automático do 25, da DEC-290, está desligado), e a data de cada
   uma é a desse envio mais 30 dias, registrado em `termos_avisos`. Sem o registro, ela segue na versão que aceitou.
4. **[anotação]** **Quem cuida do que na cobrança do teste.** A cobrança do teste é criada pelo 30 a partir do aviso do 25, o pagamento
   é marcado pelo 30 e a religação é do 25 (de hora em hora): entre pagar e voltar ao ar pode passar até 1 hora.
5. **[risco aceito, DEC-140]** **Duas formas de achar o paciente.** Agenda e IA (nome com acento) e Pacientes do painel (sem acento) podem criar dois
   cadastros para a mesma pessoa ([banco](banco.md), ponto 2).
6. **[anotação]** **Assistente de gestão no WhatsApp × equipe.** O número em `dono_whatsapp` vai para o assistente; o mesmo número em
   `numeros_sem_ia` seria tratado como equipe. A ordem no 10 decide (dono primeiro), mas a configuração permite os dois.
   Desde a DEC-119, o 10 só abre o assistente se o telefone da conversa no Chatwoot for mesmo um dos `dono_whatsapp`
   (DDD + 8); no painel, o chat usa a sessão de quem conversa.

**Auditoria "pente fino" de 19/10/2026** (cruzamentos de 20 e 21/10/2026, [`docs/auditorias/`](../auditorias/LEIA-ME.md), DEC-118): a exportação das conversas (#67) e o painel fechado no cancelamento (N-05) foram resolvidos pela DEC-131 (PR 1 de 22/10/2026). A clínica que volta a contratar recomeça limpa desde a DEC-121 (`sql/053`).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-016](../decisoes.md#dec-016) · Código do paciente curto e aleatório
- [DEC-017](../decisoes.md#dec-017) · Telefone é contato; como achar o paciente
- [DEC-022](../decisoes.md#dec-022) · Workflow 14: avisos de retorno e convites, com limites
- [DEC-026](../decisoes.md#dec-026) · Convite para avaliar no Google
- [DEC-035](../decisoes.md#dec-035) · Nome com e sem acento
- [DEC-047](../decisoes.md#dec-047) · Como mudar a Política e os Termos
- [DEC-104](../decisoes.md#dec-104) · A IA dos pacientes remarca a mesma consulta (remarcar_agendamento)
- [DEC-107](../decisoes.md#dec-107) · Termos novos para quem já é cliente: aceite no painel, com data e IP
- [DEC-113](../decisoes.md#dec-113) · Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite
- [DEC-114](../decisoes.md#dec-114) · Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados"
- [DEC-121](../decisoes.md#dec-121) · A clínica que volta recomeça limpa; o contratado que para antes do go-live tem destino
- [DEC-122](../decisoes.md#dec-122) · IA da agenda: só a própria consulta, as regras da grade no banco; SQL novo falha rápido (lock_timeout)
- [DEC-123](../decisoes.md#dec-123) · Aviso à equipe que não saiu, uma retomada por mensagem, lembrete com 3 tentativas e a mesma regra do "parar"
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor
- [DEC-204](../decisoes.md#dec-204) · O teste ao vivo da página inicial só com a conversa (a agenda de exemplo fica no servidor do 40)
- [DEC-237](../decisoes.md#dec-237) · Os Termos v10 (a BrasilAPI, o sslip.io e o Reservio no Anexo II); a chave `termos_v10` (`sql/115`); um e-mail só com a v9
- [DEC-276](../decisoes.md#dec-276) · Os Termos v11 na contratação (`versao_termos = '2026-12-v11'`); a chave `termos_v11` (`sql/132`)
- [DEC-286](../decisoes.md#dec-286) · Os Termos v12 no criar a conta (`versao_termos = '2026-12-v12'`; 1.1, 1.3 e 4.13 como o código faz); a chave `termos_v12` (`sql/139`)
- [DEC-290](../decisoes.md#dec-290) · Os Termos sem chave: quem contrata aceita a versão mais nova na hora; quem já é cliente passa a ela 30 dias depois do aviso automático do 25
- [DEC-263](../decisoes.md#dec-263) · O cadastro progressivo (o plano) e a retomada de quem parou: e-mail a todos, WhatsApp da Maria a todos
- [DEC-265](../decisoes.md#dec-265) · O plano do cadastro progressivo aprovado: só o código no e-mail no começo, o teste sem cartão (o cadastro parado antes da conta sai aos 12 meses, DEC-539)
- [DEC-280](../decisoes.md#dec-280) · O cadastro progressivo no servidor (`sql/136`): a conta pelo código do e-mail, sem senha e sem plano; um teste por WhatsApp; o mínimo no lugar do onboarding
- [DEC-282](../decisoes.md#dec-282) · A assistente responde como uma recepcionista (apresentação uma vez, balões, sem pergunta repetida) e nunca retoma a conversa sozinha: a retomada saiu do 10
- [DEC-283](../decisoes.md#dec-283) · O pagar do cadastro progressivo (`sql/137`): o plano e os dados de quem paga no painel, a cobrança pelo 30
- [DEC-296](../decisoes.md#dec-296) · As ferramentas da IA (o `acionar_equipe` e as do Reservio) por dentro do n8n, sem webhook e sem senha
