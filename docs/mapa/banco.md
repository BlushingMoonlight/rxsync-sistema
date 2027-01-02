# Banco (Postgres)

[← Mapa](README.md)

Todas as tabelas e funções do Postgres da RXSync, de onde vem cada uma (`sql/historico/`, `instalacao/` e os
`sql/` numerados), quem lê, quem grava e como elas se ligam.

**Como ler:**

- Quase toda tabela tem `cliente_id` (texto, ex.: `CLI-001`), que é o código da clínica no `cadastro`.
- **Linha cheia** nos diagramas = chave estrangeira de verdade (o banco não deixa apontar para o que não existe).
  **Linha pontilhada** = ligação só pelo valor (mesmo `cliente_id`, código do paciente, telefone ou conversa), sem trava
  no banco. A maior parte das ligações é deste segundo tipo.
- "Workflow 24" quer dizer o painel; quando o assistente do dono (13) ou a API (26) mexem na agenda ou nas
  configurações, eles passam pelo workflow 24.
- Telefone é comparado pelo DDD + 8 últimos dígitos (`rx_tel_chave`), em todo o sistema.

## 1. Visão geral: grupos de tabelas e quem grava

```mermaid
flowchart LR
  subgraph W[Quem grava]
    AT[Atendimento<br/>10 a 14]
    CL[Clientes<br/>20 a 25 e 29]
    FI[Financeiro<br/>30 a 33]
    API[API e envios<br/>26 a 28]
    ADM[Equipe RXSync<br/>no terminal do Postgres]
    SI[Sistema<br/>00 a 09]
    SIT[Site e Maria<br/>40 a 49]
  end
  subgraph T[Grupos de tabelas]
    T2[(Agenda e Precisa de você<br/>16 tabelas)]
    T3[(Pacientes<br/>8 tabelas)]
    T1[(Clínica<br/>cadastro, faq, nichos)]
    T4[(Uso e consumo da IA<br/>4 tabelas)]
    T5[(API e avisos<br/>6 tabelas)]
    T6[(Sistema<br/>6 tabelas)]
    T9[(Painel: entrada e propostas<br/>8 tabelas)]
    T10[(Conta, Termos e contrato<br/>12 tabelas)]
    T11[(Dinheiro e indicação<br/>14 tabelas)]
    T12[(Leads, CRM e Maria<br/>17 tabelas)]
    T7[(Central RXSync<br/>14 tabelas)]
  end
  AT --> T2 & T3 & T4 & T9
  CL --> T2 & T3 & T1 & T9 & T10 & T11
  FI --> T1 & T11
  API --> T4 & T5
  ADM --> T1 & T5
  SI --> T6 & T7 & T4 & T10 & T11 & T12
  SIT --> T12 & T4
```

| Origem | Destino | O que passa |
|---|---|---|
| Atendimento (10 a 14) | Agenda | A IA cria, cancela e confirma consultas; põe e tira da fila de espera; o 11 marca lembretes, ofertas e pesquisas; o 12 importa e exporta consultas e a grade do Reservio. |
| Atendimento (10 a 14) | Pacientes | A IA cria o paciente ao marcar, grava respostas da pré-consulta, documentos lidos, "não contatar" e "já conversou"; o 14 e o 10 registram os avisos de relacionamento. |
| Atendimento (10 a 14) | Uso | Cada mensagem respondida ou enviada é somada em `uso_mensagens` (franquia do mês); o 14 marca a hora do último envio da clínica. |
| Clientes (20 a 25 e 29) | Clínica | O 20 cria e atualiza o cadastro; o 21, o 29 e o 23 avançam as etapas; o 24 grava o que a clínica edita no painel; o 25 controla o teste grátis. O 24 grava a FAQ e o 23 a liga. |
| Clientes (20 a 25 e 29) | Agenda e Pacientes | O 29 grava a grade do primeiro acesso ("Sobre a clínica"); o 24 grava tudo o que a clínica muda na agenda, nos médicos e nos pacientes. O 25 apaga tudo da clínica no fim do teste (`rx_clinica_apagar`). |
| API e envios (26 a 28) | API e avisos | O 26 confere a chave e registra o uso e os pedidos de mensagem; o 27 envia e marca os avisos; o 28 envia os pedidos e grava o resultado. |
| API e envios (26 a 28) | Uso | O 28 soma as mensagens enviadas e marca a hora do último envio da clínica. |
| Financeiro (30 e 31) | Clínica | Dados do Asaas, pagamentos, atraso, suspensão, reativação e cancelamento no `cadastro`. O 31 apaga tudo da clínica 15 dias depois do fim do contrato (`rx_clinica_apagar`). |
| Clientes (20, 25 e 29) | Painel; Conta, Termos e contrato | O 29 cuida das pessoas, dos códigos, das sessões e dos aparelhos do painel, do aceite dos Termos e do pedido de exclusão; o 20 guarda o código de criar a conta; o 25, o aviso da versão nova dos Termos (desligado). |
| Financeiro (30 a 33) | Dinheiro e indicação | O 30 guarda os pagamentos já tratados e as mensalidades; o 31 executa a fila de pedidos ao Asaas, grava a foto das cobranças e os e-mails do mês grátis; o 32, o Asaas da clínica e os links das consultas; o 33, os e-mails de dinheiro. |
| Site e Maria (40 a 49) | Leads, CRM e Maria | O 40 grava o teste do site, o 41 o pedido de demonstração, o 45 o do chat; o 42 e o 43, o CRM dos leads com a Maria; o 44 entrega a fila de avisos a ela; o 46, o 48 e o 49, quem saiu, o lead atualizado e a consulta do estado. |
| Sistema (00 a 09) | Sistema; Uso e consumo da IA | O 00 roda os SQL novos e anota em `deploy_sql`. O 08 soma o consumo da IA em `ia_uso`. O 03 apaga, todo dia, o que passou do prazo em todos os grupos (seção 10). |
| Sistema (01 a 05) e Site (41) | Central RXSync | O 01 anota as falhas e o 02 os avisos (com o texto, 90 dias, DEC-179 e DEC-184); o 41 guarda os pedidos de demonstração; o 04 cuida da entrada, das sessões, do registro e das edições (inclusive as da aba Clientes, que gravam no `cadastro` pela `rx_tabela_atualizar`, em `recursos_liberados`, `aceites_registro`, `combinados_comerciais` e na fila `central_pedidos_asaas`); o 05 anota o WhatsApp; o 31 executa a fila e grava `asaas_fotos`. Detalhe em [central](central.md). |
| Equipe RXSync (terminal do Postgres) | Clínica e API e avisos | Plano Enterprise, franquia, `nichos`, chaves da API (`rx_api_chave_criar`) e destino dos avisos (`rx_aviso_destino_definir`). |
| Agenda | API e avisos | Não aparece no desenho: o gatilho de `agendamentos` põe na fila `avisos_saida` cada consulta marcada, remarcada ou cancelada (só clínica com destino ligado). |

## 2. Agenda da clínica

```mermaid
erDiagram
  cadastro ||..o{ agendamentos : "cliente_id"
  cadastro ||..o{ grade_horarios : "cliente_id"
  cadastro ||..o| feriados_config : "cliente_id"
  feriados_regras }o..o{ feriados_config : "UF e código IBGE"
  cadastro ||..o| integracoes_agenda : "cliente_id"
  integracoes_agenda ||..o{ agendamentos : "externo_id"
  cadastro ||..o{ fila_espera : "cliente_id"
  agendamentos ||..o{ fila_espera : "vaga cancelada"
```

| Origem | Destino | O que passa |
|---|---|---|
| `cadastro` | `agendamentos` | Consultas e bloqueios da clínica (`servico = 'BLOQUEIO'`). Status só `confirmado` ou `cancelado`; `criado_por` só `ia` ou `manual`; `alterado_por` diz quem mexeu por último (ia, painel, api, assistente, reservio). |
| `cadastro` | `grade_horarios` | A grade da clínica: uma linha por faixa (dia da semana, início e fim). Gravada no onboarding (22), no painel (24) e pelo Reservio (12). |
| `cadastro` | `feriados_config` | A cidade (UF e código IBGE), os pontos facultativos em que fecha e os feriados em que decidiu atender. |
| `feriados_regras` | `feriados_config` | Regras de feriado nacionais, estaduais, municipais (5.570 municípios) e facultativos, cruzadas com a cidade da clínica por `feriado_nome`. |
| `cadastro` | `integracoes_agenda` | Uma integração por clínica (hoje só Reservio): token criptografado, os serviços que a assistente oferece (`servicos_ia`), profissional, cursor e página da leitura e situação (`token_recusado` pausa). |
| `integracoes_agenda` | `integracao_pendencias` | O que a API do Reservio não faz e a equipe faz lá (DEC-173); desde o `sql/158`, também `conferir` (o lembrete não saiu: o Reservio não respondeu, a reserva não foi encontrada ou ainda não existe, ou o 12 falhou; DEC-311) e, desde o `sql/322`, `confirmar` (a marcação da assistente ficou sem resposta do Reservio; DEC-568). |
| `integracoes_agenda` | `integracao_correcoes` | O que a RXSync corrigiu na agenda pelo Reservio (sumiu, cancelada, mudou, nova), só com os códigos (`sql/158`, DEC-311). |
| `integracoes_agenda` | `integracao_reservas_excluidas` | A reserva da consulta cancelada que a equipe excluiu, para a leitura não a trazer de volta (`sql/160`, DEC-313); sai com a integração apagada. |
| `integracoes_agenda` | `agendamentos` | Consultas importadas ou enviadas ao Reservio levam `externo_plataforma`, `externo_id`, `origem_externa` e `externo_aviso`; desde o `sql/078`, também o serviço, o profissional e o horário que estão no Reservio (`externo_servico_id`, `externo_recurso_id`, `externo_recurso_nome`, `externo_inicio`, `externo_fim`); desde o `sql/158`, `externo_conferido_em` (a última vez que a reserva foi vista lá) e `externo_sumiu_confirmar_em` (a hora da segunda conferência da reserva não encontrada uma vez, DEC-311); desde o `sql/160`, `externo_evento_id` (o código do horário da reserva no Reservio, para a leitura pela data casar pelo código, DEC-313). |
| `cadastro` | `fila_espera` | Quem espera vaga: nome, telefone, serviço, preferência, situação (aguardando, oferecida, aceita, expirada, removida) e a vaga oferecida. |
| `agendamentos` | `remarcacao_avisos` | O aviso ao paciente da remarcação feita pela equipe no painel com "Avisar o paciente no WhatsApp" (`sql/200`, DEC-366): o "de" (de `agendamentos.inicio_anterior`, gravado por um gatilho a cada mudança de horário, com a hora em `inicio_mudou_em`) e o "para", o texto fixo (apagado no fim) e a situação; só entra na fila logo depois de uma mudança de horário, no máximo um esperando por consulta (a consulta trancada e o índice único `remarcacao_avisos_um_esperando`); com o Reservio, só com a reserva no horário novo; sai 1 minuto depois, pelo 24, se a consulta ainda estiver no horário novo. O `tipo` `cancelamento` (`sql/362`, DEC-600) é o aviso da consulta cancelada pela equipe com a caixa marcada. O que não saiu abre um `atendimento_chamados` (`rx_aviso_nao_saiu`, `sql/372`, DEC-617). |
| `agendamentos` | `fila_espera` | A consulta cancelada vira vaga (`vaga_tratada` marca que já foi tratada) e é oferecida pelo horário; não há código da consulta na fila. |

## 3. Médicos, tipos de consulta e pré-consulta

```mermaid
erDiagram
  medicos ||--o{ tipos_consulta : "medico_id"
  medicos ||--o{ grade_medicos : "medico_id"
  medicos ||--o{ funcoes_medico : "medico_id"
  medicos ||..o{ agendamentos : "medico_id"
  tipos_consulta ||--o{ agendamentos : "tipo_consulta_id"
  tipos_consulta |o--o{ perguntas_preconsulta : "tipo_consulta_id"
  perguntas_preconsulta ||--o{ respostas_preconsulta : "pergunta_id"
  agendamentos ||--o{ respostas_preconsulta : "agendamento_id"
  medicos |o..o{ fila_espera : "vaga e preferência"
```

| Origem | Destino | O que passa |
|---|---|---|
| `medicos` | `tipos_consulta` | Tipos de consulta de cada médico: nome, duração (5 a 480 min), prazo de retorno (1 a 730 dias) e link de pagamento próprio (`sql/037`; vazio = link geral). |
| `medicos` | `grade_medicos` | A grade de cada médico. Grade vazia = sem atendimento (regra de 10/10/2026; o `sql/011` copiou a grade da clínica para quem já existia). |
| `medicos` | `funcoes_medico` | Liga/desliga por médico: `agendamento` (a IA marca com este médico; sem linha = ligado) e `paga_consultorio` (a IA não manda o link de pagamento das consultas deste médico; sem linha = desligado; `sql/037`, DEC-091). |
| `medicos` | `agendamentos` | De qual médico é a consulta ou o bloqueio. Vazio = da clínica inteira. Sem chave estrangeira. |
| `tipos_consulta` | `agendamentos` | O tipo da consulta; a duração dele define o fim. |
| `tipos_consulta` | `perguntas_preconsulta` | Perguntas de um tipo de consulta; sem tipo = pergunta geral da clínica. |
| `perguntas_preconsulta` | `respostas_preconsulta` | A resposta guarda uma cópia do texto da pergunta. |
| `agendamentos` | `respostas_preconsulta` | Respostas dadas antes de marcar. Apagar a consulta apaga as respostas junto. |
| `medicos` | `fila_espera` | `vaga_medico_id` (médico da vaga oferecida) e `medico_pref_id` (médico preferido; vazio = tanto faz). Sem chave estrangeira. |

O "modo médicos" só vale com plano fora do Essencial, pelo menos um médico ativo e Reservio desligado
(`rx_modo_medicos`). Fora dele, a agenda é da clínica inteira.

## 4. Pacientes

```mermaid
erDiagram
  pacientes ||..o{ agendamentos : "paciente_id"
  pacientes ||..o{ respostas_preconsulta : "paciente_id"
  pacientes ||..o{ relacionamento_envios : "paciente_id"
  pacientes ||..o{ api_envios : "paciente_id"
  pacientes ||..o{ pacientes_juntados : "para_id"
  importacoes_pacientes ||..o{ pacientes : "importacao_id"
  pacientes }o..o{ fila_espera : "telefone"
  pacientes }o..o{ documentos_recebidos : "telefone"
  pacientes_exclusoes }o..|| cadastro : "cliente_id"
```

| Origem | Destino | O que passa |
|---|---|---|
| `pacientes` | `agendamentos` | Código do paciente (`P-` + 5 letras) em cada consulta. Achado ou criado pela clínica + telefone + nome. |
| `pacientes` | `respostas_preconsulta` | O paciente que respondeu as perguntas antes de marcar. |
| `pacientes` | `relacionamento_envios` | Registro de cada aviso de retorno, convite para voltar e convite do Google (enviado, erro, pulado, parado, na_resposta). |
| `pacientes` | `api_envios` | Paciente de cada mensagem pedida pela API (plano Enterprise). |
| `pacientes` | `pacientes_juntados` | Ao juntar dois pacientes, o código que saiu continua levando ao que ficou. |
| `importacoes_pacientes` | `pacientes` | Paciente criado por uma importação de planilha (dá para desfazer em até 7 dias). |
| `pacientes` | `fila_espera` | A fila não tem código de paciente: a ligação é pelo telefone (e, na exclusão, pelo nome sem acento). |
| `pacientes` | `documentos_recebidos` | Fotos e PDFs lidos pela IA também ficam pelo telefone, não pelo código. |
| `pacientes_exclusoes` | `cadastro` | Prova de que um pedido de exclusão foi atendido: só o código, a data e a origem (o paciente já foi apagado). |

## 5. API e avisos de eventos (plano Enterprise)

```mermaid
erDiagram
  cadastro ||..o{ api_chaves : "cliente_id"
  api_chaves ||..o{ api_uso : "chave_id"
  cadastro ||..o{ api_envios : "cliente_id"
  cadastro ||..o| avisos_destinos : "cliente_id"
  avisos_destinos ||..o{ avisos_saida : "cliente_id"
  avisos_saida ||..o{ avisos_teste_recebidos : "aviso_id"
  cadastro ||..o| clinica_ultimo_envio : "cliente_id"
```

| Origem | Destino | O que passa |
|---|---|---|
| `cadastro` | `api_chaves` | Até 2 chaves ativas por clínica Enterprise. O banco guarda só o SHA-256 e o começo da chave. Limites por minuto (60) e por dia (5.000). |
| `api_chaves` | `api_uso` | Cada chamada à API, aceita ou recusada (ok, chave, plano, limite, interno). |
| `cadastro` | `api_envios` | Pedidos de mensagem feitos pela API: na_fila, enviando, enviada, erro, expirada ou recusada. O texto sai do banco quando o pedido termina. |
| `cadastro` | `avisos_destinos` | Endereço `https` que recebe os avisos e o segredo da assinatura. Só a equipe RXSync liga e desliga. |
| `avisos_destinos` | `avisos_saida` | Fila dos avisos (agendou, remarcou, cancelou, encaminhado, mensagem_equipe, mensagem_enviada, mensagem_nao_enviada, paciente_juntado, paciente_excluido), com tentativas e o corpo assinado. |
| `avisos_saida` | `avisos_teste_recebidos` | O receptor de teste (workflow 27) guarda o que chegou, só da clínica interna. |
| `cadastro` | `clinica_ultimo_envio` | Hora da última mensagem que a clínica iniciou (avisos do 14 e envios do 28), para manter o intervalo entre elas. |

## 6. Tabelas de apoio

```mermaid
erDiagram
  cadastro ||..o{ faq : "inbox_id ou marcador onb"
  nichos ||..o{ cadastro : "tipo_negocio"
  cadastro ||..o{ uso_mensagens : "cliente_id"
  cadastro ||..o{ documentos_recebidos : "cliente_id"
  config_segredos
  deploy_sql
  mini_teste
  avisos_internos_dia
  cadastro ||..o{ painel_usuarios : "cliente_id"
  painel_usuarios ||..o{ painel_desafios : "usuario_id"
  painel_usuarios ||..o{ painel_sessoes : "usuario_id"
  painel_usuarios ||..o{ painel_aparelhos : "usuario_id"
  painel_usuarios ||..o{ painel_registro : "usuario_id"
  cadastro ||..o{ conta_exclusoes : "cliente_id"
  painel_usuarios ||..o{ conta_exclusoes : "usuario_id (o dono)"
```

| Origem | Destino | O que passa |
|---|---|---|
| `cadastro` | `faq` | Perguntas e respostas da clínica. Ligação pelo `inbox_id` ou pelo marcador `onb-CLI-xxx-N` na `categoria` (gravado no onboarding). |
| `nichos` | `cadastro` | Roteiro e termos padrão por tipo de negócio, lidos pela IA (workflow 10) pelo `tipo_negocio` da clínica. |
| `cadastro` | `uso_mensagens` | Uma linha por clínica por dia: mensagens recebidas, enviadas e perguntas ao assistente do dono (`dono`). |
| `cadastro` | `documentos_recebidos` | Fotos e PDFs que a IA leu (só dados administrativos), com conversa e telefone. |
| — | `config_segredos` | Segredos guardados só no banco: `deploy_token` (publicação; fica como está, DEC-161), `chave_integracao` (criptografa o token do Reservio e a chave do Asaas da clínica; fica no banco, decisão do Jean de 26/10/2026, DEC-161), `chatwoot_token` (criar o WhatsApp no go-live), `chatwoot_webhook_segredo` (confere a assinatura do webhook do Chatwoot no banco, sem sair dele; colado pelo Jean, DEC-119) e `chatwoot_webhook_modo` (`observar` ou `recusar`, `sql/052`); `maria_url` e `maria_eventos_chave` (o aviso à Maria pelo 44, colados pelo Jean quando ligar, `sql/122`, DEC-260). |
| — | `deploy_sql` | Quais arquivos de `sql/` já rodaram e o hash de cada um. |
| — | `mini_teste` | Cada teste da assistente feito na página inicial do site. Desde o `sql/059`, `chamadas_ia` conta as chamadas à IA (até 8 por teste, W-01). |
| — | `avisos_internos_dia` | Marca "este aviso interno já foi mandado hoje" (hoje só o teto do mini teste). |
| `cadastro` | `painel_usuarios` | Quem entra no painel (DEC-097, `sql/042`): uma pessoa por e-mail, presa a uma clínica: o dono (com o e-mail do cadastro) e, desde o `sql/051` (DEC-115), até 3 pessoas da equipe convidadas por ele (`papel = 'equipe'`, `convidado_por`). Mesmo e-mail em duas clínicas é recusado. |
| — | `nfse_config` | Uma linha: a nota fiscal da RXSync, desligada, com os campos do contador vazios (DEC-517, `sql/297`). Muda só por SQL; quem lê é a `rx_nfse`, pelo 30. |
| `cadastro` | `conversas_envios` | Pedidos de envio do histórico das conversas ao e-mail do cadastro (DEC-131, `sql/059`): só a situação, as datas e a contagem. |
| `atendimento_chamados` | "Precisa de você" em Hoje (S3, DEC-171): o pedido de uma pessoa ou a urgência que a assistente passou à equipe: conversa, urgente ou não, nome dito, telefone (só dígitos), motivo (até 300 letras; desde o `sql/146`, os detalhes seguintes juntados com "Também:", até 600), se o aviso chegou, quando e quem resolveu; desde o `sql/074`, se saiu sozinho porque a equipe respondeu (`resolvido_pela_resposta`); desde o `sql/146` (DEC-307), se a equipe já recebeu o aviso da `acionar_equipe` por ele (`equipe_avisada`) | 067, 074, 146 | 10 (`rx_chamado_registrar`, `rx_chamado_juntar`, `rx_chamado_respondido`), 24 (`rx_chamado_resolver`) | 24 (`rx_chamados_painel`) | 30 dias, e na hora em que a clínica fica com os dados apagados (03, `rx_limpeza_prazos`) |
| `cadastro`, `painel_usuarios` | `conta_exclusoes` | Pedidos de exclusão da conta (DEC-114, `sql/051`): a prova do pedido e da confirmação (o link só como SHA-256). Fica depois de os dados da clínica serem apagados. |
| `painel_codigos` | Códigos de uso único entre os workflows (DEC-148): só o SHA-256 do código, a clínica, quem chama (dono ou api), quem recebe (13 ou 24), o prazo de 3 minutos e quando foi usado | 062 | 10, 13 e 26 (`rx_painel_codigo_criar`); 13 e 24 marcam o uso (`rx_painel_codigo_usar`) | 13 e 24 | 1 dia depois de vencer (a própria `rx_painel_codigo_criar`) |
| `painel_usuarios` | `painel_desafios`, `painel_sessoes`, `painel_aparelhos`, `painel_registro` | Códigos de 6 dígitos (só bcrypt, 10 minutos), sessões (só SHA-256, 8 horas, 2 sem uso), aparelhos lembrados (só SHA-256 da lembrança atual e da anterior, folga de 24 horas) e o registro das entradas (12 meses). Tudo pelas funções `rx_painel*` (workflow 29); o 03 limpa todo dia. |
| `cadastro` | `indicacoes` | O programa de indicação (DEC-297): quem indicou quem, o código usado, o estado (em teste, para conferir, pagou, mês ganho, usando, mês usado, não valeu), o motivo, o que bate (só verdadeiro ou falso), o desconto da primeira mensalidade, o pagamento, os 7 dias, o mês e a cobrança removida, e a decisão do Jean | 147 | 04 (`rx_central_indicacoes`) | 04 | 5 anos depois do fim do contrato de quem indicou (Q-IND-12) |
| `cadastro` | `indicacao_fora` | As clínicas fora do programa de indicação (DEC-428), o caso de abuso: desde quando, o motivo e quem tirou; a linha sai quando ela volta | 237 | 04 (`rx_central_indicacoes`) | 04, 20, 24, 31 (`rx_indicacao_fora`) | quando a clínica volta ao programa |
| `indicacoes` | `indicacao_emails` | O e-mail do mês grátis à clínica que indicou (DEC-454), um por mês ganho: o texto usado, as tentativas, o envio e o id do Resend, ou por que não saiu; sem endereço, nome nem valor; desde o `sql/257`, o aviso à equipe ainda não confirmado (`aviso_pendente`) | 255, 257 | 31 (o gatilho `indicacoes_email_trg`, `rx_indicacao_emails_reservar`, `rx_indicacao_email_gravar`, `rx_indicacao_email_avisado`) | 31 | com a indicação |
| `conta_codigos` | O código do e-mail de criar a conta (DEC-280, `sql/136`): só o SHA-256 do e-mail e o bcrypt do código, com a prova do aceite; 15 minutos, 5 erros; sai em 90 dias. |

## 7. As colunas do `cadastro`

O `cadastro` veio da antiga planilha: todas as colunas são texto (vazio = `''`) e a chave é `cliente_id`. As gravações
passam por `rx_tabela_atualizar` e `rx_tabela_inserir`, que só mexem nas colunas enviadas.

| Grupo | Colunas (principais) | Quem grava |
|---|---|---|
| Contrato e aceite | `razao_social`, `cnpj`, `representante_nome`, `representante_cpf`, `email`, `telefone`, endereço (`_cep`, `_logradouro`...), `_ciclo`, `_forma_pagamento`, `data_aceite`, `versao_termos`, `ip_aceite`, `aceite_dpa`, `_aceite_termos` | 20 (site); `email` e `telefone` também no painel (24) |
| Plano e valores | `plano` (`Essencial`, `Gestao` ou Enterprise), `valor_mensal`, `valor_setup` | 20 (o servidor decide o preço); 24 (troca de plano); Central (troca de plano e preço especial, DEC-064) |
| Etapa | `status`, `modalidade` (teste ou contratado), `ativo` (`SIM` = a IA atende), `onboarding_status`, `token_onboarding`, `onboarding_expira` | 20, 21, 23, 25, 29, 30, 31 |
| WhatsApp e acesso | `entrada_bloqueada_em` (desde quando ninguém da clínica entra no painel; Central, `sql/333`, DEC-570); `instancia_evolution` e `token_conexao` (29); `conexao_link_ate` (até quando o link de conexão vale, dado pelo gatilho `rx_conexao_prazo`, `sql/040`, DEC-094); `inbox_id`, `inbox_id_whatsapp`, `inbox_id_teste`, `website_token`, `numero_whatsapp`, `data_golive`, `chave_interna` (a chave interna da clínica, secreta; era `token_autoedicao` até o `sql/203`, DEC-376), `trial_fim` | 23, 29 (e limpos pelo 25 e 31 ao apagar os dados) |
| Conteúdo da assistente | `nome_exibicao`, `servicos`, `profissionais`, `politica_*`, `tom_de_voz`, `restricoes`, `nunca_dizer`, `gatilhos_*`, `mensagem_fora_horario`, `whatsapp_alerta`, `numeros_sem_ia`, `catalogo_de_vendas`, `resp_tecnico_*`, `aprovacao_*` | 29 (o mínimo, `conta_minimo`); 24 (painel, inclusive pelo 13 e pelo 26) |
| Regras da agenda | `fuso_horario`, `duracao_padrao_min`, `antecedencia_minima_h`, `janela_agendamento_dias`, `buffer_min`, `lembrete_horarios`, `followup_horas`, `pausa_humano_horas`, `link_agendamento*` | 24 |
| Liga/desliga das funções | 16 colunas `func_*`: documentos, agendamento, briefing, lembretes, fila, feriados, reservio, regras_linguagem (entram `SIM`); reconhecer, tipo_visita, empilhamento, medicos, preconsulta, retorno, reativacao, pagamento_link (entram vazias) | 24 (criadas em `sql/006`, `008`, `009`, `010`, `017`, `020` e `037`) |
| Link de pagamento (DEC-091, DEC-092) | `pagamento_link` (link geral, só https), `pagamento_texto` (frase que vai junto, até 300 letras), `pagamento_no_lembrete` (`SIM` = o lembrete leva o link), `pagamento_valor_padrao` (valor da consulta sem tipo, para o Asaas da clínica; `sql/038`) | 24 (`sql/037`, `038`) |
| Pesquisa e relacionamento | `pesquisa_ativa`, `pesquisa_horas`, `pesquisa_nota_minima`, `link_avaliacao_google`, `retorno_prazo_dias`, `reativacao_dias`, `relac_limite_dia` | 24 |
| Assistente de gestão | `assistente_dono_ativa`, `dono_whatsapp`, `dono_pode_editar`, `briefing_horario`, `briefing_dias` (desde o `sql/173`, o `assistente_dono_ativa` e o `dono_pode_editar` nascem `SIM`) | 24 |
| Só a equipe RXSync | `dono_limite_dia` (vazio = 60), `franquia_mensagens` (vazio = 5.000), `limitar_franquia`, `limite_info_extra` (vazio = pelo plano), `envio_limite_dia` (vazio = 50/200; `sql/029`), `interna` (`SIM` = clínica de teste interna, `sql/005`) | Central (04) ou SQL num PR ou o terminal do Postgres |
| Cobrança | `asaas_cliente_id`, `asaas_assinatura_id`, `asaas_taxa_id`, `asaas_link`, `asaas_valor`, `asaas_cobranca_em`, `asaas_taxa_em`, `asaas_ultimo_pagamento`, `inadimplencia_aviso`, `suspenso_em`, `suspensao_motivo` (`equipe`, `inadimplencia` ou vazio = inadimplência; `sql/029`), `cancelar_em`, `asaas_cancelar_falta` (o Asaas não confirmou o cancelamento; o 31 tenta de novo todo dia e só apaga os dados depois, `sql/053`, DEC-120) | 30, 31; 24 (`cancelar_em` e troca de valor); 25; Central (04) |
| Teste e exclusão | `teste_encerrado_em` (o dia em que o teste encerrou, pelo gatilho `rx_cadastro_teste_encerrado`, `sql/286`, DEC-502); `trial_aviso`, `parado_aviso`, `expurgo_em`, `expurgo_aviso`; `resumo_teste_frequencia` (`diario`, o padrão, ou `semanal`: a frequência do resumo do teste por e-mail, `sql/176`, DEC-330) | 25, 31; o `resumo_teste_frequencia` muda só pela Central (04) |
| Contato pelo WhatsApp e origem (`sql/121`, DEC-259) | `aceite_whatsapp` (`SIM`/`NAO`), `aceite_whatsapp_em`, `aceite_whatsapp_texto` (a caixa desmarcada do site); `utm_source`, `utm_medium`, `utm_campaign` (a campanha que trouxe a pessoa) | 20 (site) |

## 8. Todas as tabelas

As 5 tabelas temporárias da demonstração do antigo cliente Enterprise (`demo_config`, `demo_dispositivos`, `demo_escopo`, `demo_eventos` e
`demo_respostas`, do `sql/025`) e as 8 funções `demo_*` saíram no `sql/107` (DEC-221, #267), sem exportar os dados. Ficam as
tabelas abaixo (108 em 02/01/2027, contadas no banco-modelo dos cenários, com todos os `sql/` até o 371; as da nota fiscal e da indicação estão na seção 6, e as de aparelhos com notificação, no fim desta; as 3 `retomada_*` entraram no `sql/153`, DEC-303, e a `cadastro_marcos`, no `sql/155`, DEC-304; a `conta_codigos` entrou no `sql/136`, DEC-280; a `termos_versoes` e a `termos_avisos`, no `sql/142`, DEC-290; a `indicacoes`, no `sql/147`, DEC-297; a `integracao_correcoes` entrou no `sql/158`, DEC-311; a `integracao_reservas_excluidas`, no `sql/160`, DEC-313; e a `ia_uso`, no `sql/168`, DEC-321), todas da RXSync. As 27 tabelas da prospecção (`prosp_*`) saíram no `sql/112` (DEC-224, #295), sem
exportar os dados.

| Tabela | O que guarda | Criada em | Grava | Lê | Apagada |
|---|---|---|---|---|---|
| `cadastro` | Uma linha por clínica: contrato, etapa, configuração da assistente e cobrança; as colunas `origem_clique` (`sql/073`) e `origem_campanha` (`sql/086`) saíram no `sql/112` (DEC-224); desde o `sql/108`, se a clínica paga por Pix combinado fora do Asaas (`pagamento_fora_asaas`, DEC-223: o 31 não manda atraso nem suspende, e o painel não mostra cobranças) | historico/11 (+ 005, 006, 008, 009, 010, 017, 020, 073, 086, 108) | 20 a 25, 30, 31 | quase todos os workflows | a linha nunca sai (menos a da clínica de teste excluída pela Central, que o 31 tira depois do "apagar_dados", `sql/086`): no fim fica com `status = 'Dados apagados'` e os dados de operação limpos (25 e 31); **5 anos depois do fim, os dados pessoais saem** (03, `rx_cadastro_cinco_anos`, `sql/065`, DEC-168) e ficam o código, as datas, o plano e o aceite |
| `faq` | Perguntas e respostas da clínica | historico/11 | 23 (liga), 25 e 31 (esvaziam); 24 (a clínica edita no painel, `rx_faq_salvar`, `sql/076`) | 10, 23, 24, 25, 31 | esvaziada no fim (25 e 31), a linha fica |
| `nichos` | Roteiro e termos por tipo de negócio | historico/11 | ninguém (SQL num PR ou o terminal do Postgres) | 10 | — |
| `agendamentos` | Consultas e bloqueios; desde o `sql/037`, também se está paga (`pago_em`, `pago_origem`, `pago_herdado_de`) e quando a IA mandou o link de pagamento; desde o `sql/044`, a reserva do envio pedido pela equipe (`pagamento_link_reservado_em`, trava contra envio duplo, DEC-099); desde o `sql/039`, de qual importação veio e se o lembrete está desligado; desde o `sql/054`, as falhas seguidas do lembrete (`lembrete_tentativas`, até 3, DEC-123); desde o `sql/075` (S4), o "Chegou" ou "Faltou" marcado pela equipe (`comparecimento`, `comparecimento_em`) e o motivo do cancelamento (`motivo_cancelamento`, `motivo_cancelamento_outro`); desde o `sql/279` (DEC-470), o índice do telefone que já conversou (`agendamentos_tel_conversou`) | historico/01, 07, 09 (+ 007, 010, 013, 021, 037, 039, 075, 279) | 10, 11, 12, 24; 03 corta o trecho da pré-consulta do briefing | 03, 10, 11, 12, 13, 14, 24, 26 | fim do teste ou do contrato (`rx_clinica_apagar`); exclusão no painel |
| `grade_horarios` | Grade da clínica | historico/02 | 12, 24, 29 | 10, 24; `rx_na_grade` | fim do teste ou do contrato |
| `fila_espera` | Lista de espera | historico/03 (+ 010, 015, 016) | 10, 11 | 10, 11, 24 | fim do teste ou do contrato; exclusão do paciente |
| `feriados_regras` | Regras de feriado | historico/10 | ninguém (só o próprio SQL) | 24; `feriado_nome` | — |
| `feriados_config` | Feriados de cada clínica (a cidade, os facultativos e as exceções; o `ativo` está sem uso desde o `sql/072`: a chave é o `func_feriados` do cadastro, S12) | historico/10 | 24 | 24; `feriado_nome` | fim do teste ou do contrato |
| `central_lembrancas` | Aparelhos lembrados da Central (DEC-109): só o SHA-256 da lembrança atual e da anterior (folga de 24 horas), o tipo e o nome do aparelho, o último IP e aparelho, quando a senha foi digitada e os prazos | 048 | 04 (`rx_central_lembrar`, `rx_central_retomar`, `rx_central`) | 04 (`rx_central_retomar`, `rx_central_aparelhos_lista`, `rx_central_senha_recente`) | 30 dias depois de vencer (30 dias sem uso ou 90 no máximo) ou ser esquecido (03) |
| `painel_usuarios` | Quem entra no painel (DEC-097): clínica, e-mail de entrada, papel (dono ou, desde o `sql/051`, equipe, DEC-115), quem convidou, bcrypt da senha e quando ela foi criada | 042 (+ 051) | 29 (`rx_painel_dono`, `rx_painel`, `rx_painel_equipe_convidar`, `rx_painel_equipe_remover`) | 29; `rx_painel_token` (12, 13, 23, 24, 32) | 03 e 29 (`rx_painel_limpar`): quando a clínica tem os dados apagados; desde o `sql/059` (N-03, DEC-134), quem sai da equipe 30 dias depois e o convite vencido 7 dias depois de vencer |
| `painel_desafios` | Códigos de entrada e de senha: resumo do desafio, bcrypt do código, prazo de 10 minutos, tentativas e, desde o `sql/341`, o IP que pediu | 042 | 29 | 29 | 1 dia depois de vencer (03 e 29) |
| `painel_sessoes` | Sessões do painel (só o SHA-256), 8 horas, 2 sem uso, e como entraram | 042 | 29; Central (`link_painel_novo` encerra) | 12, 13, 23, 24, 32 (`rx_painel_token`) | 30 dias depois do fim (03 e 29) |
| `painel_aparelhos` | "Lembrar este aparelho": SHA-256 da lembrança atual e da anterior (folga de 24 horas), tipo de aparelho, prazos e último IP | 042 | 29; Central (`link_painel_novo` desativa) | 29 | 30 dias depois de vencer ou ser desativado (03 e 29) |
| `precos` | Os preços oficiais (#79): mensal, anual em 12x e à vista de cada plano e a taxa de implantação | 046 | SQL novo (mudança de preço) | 20, 24, Central e 52 (pelas funções) | — |
| `mensalidades_pagas` | Cada mensalidade que o 30 confirmou e as estornadas (DEC-484): diz se sobrou alguma paga depois de um estorno; sem nome nem contato | 272 | 30 (`rx_mensalidade_paga`, `rx_mensalidade_estornada`) | 30 | — |
| `receita_movimentos` | O que entrou e saiu da receita mensal, por clínica (DEC-484); a última linha de cada uma é quanto ela soma agora | 272 | `rx_receita_movimentar` | Central (`rx_receita_mes`) | 03 (25 meses, menos a última de cada clínica) |
| `estado_workflows` | O que o 13 (resumo do dia já enviado) e o 23 (estado da conexão de cada clínica; desde a DEC-223, a marca `clinica`; desde a DEC-257, `inicio`, `aberto_em` e a marca `precisa_ler`, que o 24 e a `rx_central_whatsapp_gravar` leem, que o 24 lê para o painel mostrar a faixa "WhatsApp desconectado" precisam lembrar entre uma rodada e outra (#84); o 00, o aviso do dia sem Web Crypto (`00_aviso`, DEC-108); e, desde o `sql/052`, a contagem do dia das assinaturas do webhook do Chatwoot (`10_assinatura`: ok e cada motivo, DEC-119); e, desde o `sql/054`, a retomada já reservada de cada conversa (`10_retomada`, conversa:mensagem, 3 dias, DEC-123); e, desde o `sql/128` (DEC-272), cada mensagem do paciente já reservada pelo 10 (`10_mensagem`, caixa|id da mensagem, 7 dias) e a hora da última resposta a um arquivo na conversa (`10_arquivo`, cliente:conversa, 24 horas); desde o `sql/245` (DEC-437), as falhas seguidas da leitura (`10_leitura`, `audio` e `documento`); e, desde o `sql/145` (DEC-293), a hora do último aviso do chat do site fora do ar pela fila parada (`44_chat_queda` / `ultimo`, `{avisado_em}`, uma linha só, gravada pela `rx_chat_queda_aviso` do 44); e, desde o `sql/158` (DEC-311), a vez da rodada do 11 (`11_rodada` / `rodada`, só a hora, gravada pela `rx_rodada_reservar`: uma rodada por vez, a vez vale 8 minutos); e, desde o `sql/166` (DEC-319), a mensagem do WhatsApp que espera o go-live (`10_espera`, caixa|conversa, só o id da mensagem e a hora da chegada, até 2 horas); e, desde o `sql/168` (DEC-321), a reserva da IA (`ia` / `reserva`: ligada, desde quando e o motivo, gravada pela `rx_ia_reserva_ligar` do 08 e apagada pela `rx_ia_reserva_desligar` do 09) | 046 (+ 052, 145, 158, 166, 168) | 13, 23 e 10 (`rx_chatwoot_assinatura`); 44 (`rx_chat_queda_aviso`); 11 (`rx_rodada_reservar`) | 13, 23, 10, 44 (`rx_chat_queda_aviso`) e 11 (`rx_rodada_reservar`); e, desde a DEC-359 (sem SQL novo), a marca do aviso de outro número desconectado antes do go-live (`23_golive_outro_numero`, chave = a clínica, valor `{}`): quem grava é o "Marcar o aviso (go-live)" do ciclo do 23 e o "Marcar o aviso (outro número)" do `status`, só antes do go-live; só quem cria a marca manda o e-mail ao dono; quem apaga é o "Guardar o go-live parado" (a conexão fechou ou não é mais outro número) e o "Ligar o cliente" (a clínica foi ao ar); sem prazo próprio, a marca dura até uma dessas duas saídas | 13: 3 dias; 23: quem sai da vigia; 10: 30 dias; 44 e 11: uma linha só, regravada a cada vez |
| `painel_registro` | Registro das entradas no painel (entradas, erradas, bloqueios, códigos, senhas, aparelhos), sem senha, código ou lembrança; desde o `sql/045` (#102), também as ações do painel (`evento = 'acao'`: o nome da ação, por onde veio, a pessoa e, desde o `sql/051`, o papel dela, o IP e o navegador; desde o `sql/231` (DEC-419), a tela e, no `salvar`, os campos (desde o `sql/235`, DEC-426, só os que mudaram, e só o `salvar` que gravou), pelo nome, com o valor só nos ajustes que não são dado pessoal; nunca o texto digitado nem dado de paciente); desde o `sql/051`, a equipe (`equipe_convite`, `equipe_removida`, `termos_ciente`), a exclusão da conta (`conta_exclusao_pedida`, `conta_exclusao_confirmada`) e `dados_exportados`; desde o `sql/157`, o número escolhido no conectar (`conexao_numero`, só os 4 últimos dígitos, DEC-310) | 042 | 29; 24, 12, 23 e 32 (`rx_painel_acao`); 23 (`rx_conexao_numero`) | 29 (limites e bloqueio por IP); 23 (o limite de pedidos do número, `rx_conexao_numero`) | 12 meses (03 e 29) |
| `painel_codigos` | Códigos de uso único entre os workflows (DEC-148): só o SHA-256 do código, a clínica, quem chama (dono ou api), quem recebe (13 ou 24), o prazo de 3 minutos e quando foi usado | 062 | 10, 13 e 26 (`rx_painel_codigo_criar`); 13 e 24 marcam o uso (`rx_painel_codigo_usar`) | 13 e 24 | 1 dia depois de vencer (a própria `rx_painel_codigo_criar`) |
| `atendimento_chamados` | "Precisa de você" em Hoje (S3, DEC-171): o pedido de uma pessoa ou a urgência que a assistente passou à equipe: conversa, urgente ou não, nome dito, telefone (só dígitos), motivo (até 300 letras; desde o `sql/146`, os detalhes seguintes juntados com "Também:", até 600), se o aviso chegou, quando e quem resolveu; desde o `sql/074`, se saiu sozinho porque a equipe respondeu (`resolvido_pela_resposta`); desde o `sql/146` (DEC-307), se a equipe já recebeu o aviso da `acionar_equipe` por ele (`equipe_avisada`) | 067, 074, 146 | 10 (`rx_chamado_registrar`, `rx_chamado_juntar`, `rx_chamado_respondido`), 24 (`rx_chamado_resolver`) | 24 (`rx_chamados_painel`) | 30 dias, e na hora em que a clínica fica com os dados apagados (03, `rx_limpeza_prazos`) |
| `importacoes_agenda` | Importações da agenda por planilha ou arquivo .ics (só contagens), com a escolha do lembrete e a importação de pacientes ligada; desde o `sql/174`, o sistema `ics` e quantas entraram sem telefone (`sem_telefone`) | 039 (+ 174) | 24 (`rx_agenda_importar`) | 24 | fim do teste ou do contrato |
| `integracoes_pagamento` | Asaas DA CLÍNICA (DEC-092): chave cifrada com `chave_integracao`, ambiente, nome da conta, código do aviso, código público e resumo sha256 do token; desde o `sql/293` (DEC-515), quando a chave foi conferida, a última tentativa e desde quando o Asaas a recusa | 038, 293 | 32 (pelas funções) | 32 (pelas funções); `rx_pagamento_dados` | fim do teste ou do contrato; desconectar no painel |
| `pagamentos_consulta` | Links de pagamento do Asaas da clínica, um por consulta (sem dado do paciente): código, endereço, valor, situação (desde o `sql/053`, também `duplicado`: pago depois de a consulta já estar paga por outro link), cobrança paga | 038 | 32 (pelas funções) | 32; `rx_pagamento_dados` | fim do teste ou do contrato |
| `pagamentos_reservas` | Consulta reservada enquanto o 32 cria o link no Asaas da clínica: dois pedidos ao mesmo tempo não criam dois links (F-07, DEC-120) | 053 | 32 (`rx_pagamento_reservar`, `rx_pagamento_asaas_links`) | 32 | quando o link é gravado; vale 10 minutos; sobra de mais de 1 dia sai |
| `asaas_eventos_vistos` | Pagamentos do Asaas da RXSync já tratados pelo 30 (`pay_...|pago`): o aviso repetido é ignorado (F-08, DEC-120) | 053 | 30 (`rx_asaas_evento_visto`, junto com a gravação) | 30 | 30 dias |
| `emails_saida` | Os e-mails de dinheiro e de contrato à clínica (DEC-462), um por chave: o tipo, as tentativas, o envio e o id do Resend, ou por que não saiu, e o aviso à equipe ainda não confirmado. O endereço e o texto ficam só até ele sair ou ser encerrado (até 23 horas) | 261 | 33 (`rx_email_reservar`, `rx_email_gravar`); 31 (`rx_emails_retomar`, `rx_emails_avisados`); 32 (`rx_pagamento_asaas_chave`, o e-mail da chave recusada, `sql/293`) | 33, 31 | a prova do envio fica, sem dado pessoal |
| `aceites_documentos` | Aceites de documentos depois da contratação (ex.: Termos v4 ao conectar o Asaas; Termos v5 ao criar a senha do painel, DEC-097; desde o `sql/050`, a v6 na senha, no Asaas, na tela "Termos atualizados" `painel_nova_versao` e o aceite tácito `uso_apos_vigencia`, DEC-113), com IP e navegador; desde o `sql/139` (DEC-286, cláusula 1.3 dos Termos v12), no contexto `cadastro_conta` (só nele), também o nome, o e-mail e o WhatsApp de quem aceitou; desde o `sql/169` (DEC-322), o aceite da v14 por WhatsApp, confirmado pelo Jean (contexto "WhatsApp, confirmado pelo Jean", com a hora do ok, sem IP, navegador nem telefone); imutável (gatilho) | 038, 139, 169 | 32 (`rx_pagamento_asaas_conectar`), 29 (`rx_painel`, contexto `painel_senha`); o do WhatsApp, só o `sql/169` | — | nunca (prova do aceite, como o `aceites_registro`) |
| `termos_versoes` | As versões dos Termos (desde a v6) com a data de publicação escrita em cada documento e o que muda, para o e-mail de 30 dias (DEC-290). A versão nova entra num SQL do PR dela; a atual é a de publicação mais nova até hoje (`rx_termos_atual`). Desde o `sql/168` (DEC-321), a `mudou_em`: a hora da entrada ou da última mudança do texto de uma versão; o aviso de 30 dias só sai a partir do dia seguinte a ela, para sair uma vez só, com o texto completo; e, desde o `sql/284` (DEC-501), só com a `termos_aviso_automatico` em SIM (hoje NAO: o aviso é do Jean, à mão). A v14 (a Anthropic) entrou no `sql/168`; a v16 (o go-live sem a aprovação do responsável técnico, DEC-339), no `sql/181`; a v17 (o nome do plano "Gestão", DEC-403), no `sql/219`; a v18 (o item 8 do Anexo V, o uso indevido do programa de indicação, DEC-428), no `sql/238`; a v19 (as cópias de segurança e a aprovação do responsável técnico, DEC-494), no `sql/284` | 142 (+ 168, 181, 219, 238, 284) | SQL do PR de cada versão | 20, 25, 29, 32 (pela `rx_termos_vigente`, a `rx_termos_vigente_clinica` e a `rx_termos_avisos_reservar`) | nunca |
| `termos_avisos` | O aviso de 30 dias de cada versão a cada clínica com conta (DEC-290): o e-mail, a versão que ela tinha, a reserva da rodada, as tentativas e o último erro, quando o Resend aceitou, o id do envio no Resend e o dia em que a versão passa a valer (o mesmo do e-mail); um por clínica e por versão; só conta como avisada com `enviado_em`; a clínica com conta sem e-mail válido tem a linha sem envio (o aviso ao Jean, uma vez). Com o envio automático desligado (DEC-501), só entra o aviso à mão, pela `rx_termos_aviso_manual`. A prova da cláusula 20 | 142 | 25 (`rx_termos_avisos_reservar`, `rx_termos_aviso_gravar`); o `sql/142` (as datas de troca já gravadas viram avisos manuais); `rx_termos_aviso_manual` (só por SQL, Q-TSC-1) | 29 (`rx_painel_termos`, `rx_painel`), 32 (`rx_termos_vigente_clinica`) | a linha fica (prova do aviso, como o registro do aceite); o `email` sai nos 5 anos, com o do cadastro (`rx_cadastro_cinco_anos`, 03) |
| `integracoes_agenda` | Integração com o Reservio (+ os serviços da assistente, a leitura inicial, a confirmação da conta de teste, `sql/078`, DEC-173; um negócio do Reservio, uma clínica: o banco recusa, R-12; `reserva_individual_ok`, `reconferencia_desde`, `conferir_falhou_em`, `conferir_falhas`, `conferencia_aviso_em` e `marco_parado_rodadas`, `sql/158`, DEC-311; a leitura pela data e a contagem do dia, `janela_em`, `janela_link`, `janela_parcial`, `janela_ignorar`, `janela_contagem` e `janela_aviso_em`, e o começo da releitura, `leitura_inicio_em`, `sql/159`, DEC-312; as falhas passageiras da leitura pela data, `janela_falhas`, e a rodada que está lendo a clínica, `rodada_em`, `sql/160`, DEC-313) | historico/09 (+ 078, 158, 159, 160) | 12 | 10 (`rx_reservio_info`), 12, 24; `rx_modo_medicos` | fim do teste ou do contrato; desconectar no painel |
| `integracao_pendencias` | O que a equipe precisa fazer à mão no Reservio (cancelar, cancelar a reserva antiga, lançar, bloquear e, desde o `sql/158`, conferir; desde o `sql/322`, confirmar com o paciente), com quem fez a mudança | 078 (+ 158, 167, 322) | 12 | 12 (painel e avisos) | resolvidas: 30 dias depois (o 03, todo dia, `sql/167`), e o nome da tarefa sem a consulta 1 dia depois; fim do teste ou do contrato (`rx_clinica_apagar`) |
| `integracao_correcoes` | Cada consulta que a RXSync corrigiu pelo Reservio (sumiu, cancelada, mudou, nova), de onde veio (leitura, conferência, lembrete), só com os códigos (DEC-311) | 158 | 12 (`rx_reservio_conferencia_aplicar` e a rodada) | 12 (`rx_reservio_reconferencia_relatorio`, o aviso da conferência geral) | 90 dias, de todas as clínicas (a própria função apaga) |
| `remarcacao_avisos` | O aviso ao paciente do arrastar para remarcar (DEC-366): a clínica, a consulta, o "de" e o "para", o texto fixo (apagado quando o aviso termina), a situação (esperando, enviando, enviada, desfeita, substituida, nao_enviada), o motivo, quando pode sair (1 minuto depois) e a conversa usada | 200 | 24 (`rx_remarcacao_aviso_agendar`, `_desfazer`, `_pegar`, `_marcar`) | 24 | o texto sai quando o aviso termina; a linha (só códigos e horários) ainda não tem prazo (ponto de atenção abaixo) |
| `integracao_reservas_excluidas` | A reserva de uma consulta cancelada na RXSync que a equipe excluiu antes de a reserva sair do Reservio (o código ou, sem ele, o início e a chave do telefone, com a hora do cancelamento), para o 12 não a trazer de volta (N1, DEC-313); só códigos, horários e a chave do telefone; o 12 guarda o horário novo da reserva remarcada lá (DEC-320) | 160 (+ 167) | o gatilho `agendamentos_excluida_guardar` (antes de apagar a consulta) | 12 (a leitura e a gravação) | quando a reserva volta cancelada do Reservio, com a integração apagada ou pelo 03 (`sql/167`): a sem código 2 dias depois do horário, a com código também 400 dias depois da exclusão |
| `medicos` | Médicos da clínica (remover = desativar) | 010 | 24 | 10, 11, 13, 14, 24, 26 | fim do teste ou do contrato |
| `tipos_consulta` | Tipos de consulta por médico (+ link de pagamento, 037; + valor cobrado pelo Asaas da clínica, 038) | 010 (+ 037, 038) | 24 | 10, 11, 13, 14, 24, 26 | fim do teste ou do contrato |
| `grade_medicos` | Grade de cada médico | 010 (+ cópia no 011) | 24 | 10, 13, 24; `rx_na_grade` | fim do teste ou do contrato |
| `funcoes_medico` | Liga/desliga por médico | 010 | 24 | 24; `rx_medico_agenda`; `rx_pagamento_link` | fim do teste ou do contrato |
| `perguntas_preconsulta` | Perguntas antes de agendar | 017 | 24 | 10, 11, 24 | fim do teste ou do contrato |
| `respostas_preconsulta` | Respostas do paciente | 017 (+ 018) | 10 | 24, 26 | 03 (90 dias depois da consulta); junto com a consulta; fim do teste ou do contrato |
| `pacientes` | Cadastro do paciente | 007 (+ 020, 026) | 10, 12, 24 | 10, 11, 14, 24, 26; funções da API | exclusão no painel; fim do teste ou do contrato |
| `pacientes_juntados` | Código antigo → código que ficou | 026 | 24 (`rx_paciente_juntar`) | `rx_paciente_painel` | fim do teste ou do contrato |
| `pacientes_exclusoes` | Prova da exclusão (só código, data e origem) | 026 | 24 (`rx_paciente_excluir`) | ninguém | 5 anos depois do fim do contrato (03, `rx_limpeza_prazos`, desde o `sql/059`, DEC-134; antes, sem prazo) |
| `clinicas_exclusoes` | A clínica com os dados apagados: só o código e a hora, para não voltar com uma cópia (DEC-511) | 289 | `rx_clinica_apagar` (25, 31, Central) | `rx_copia_apagados` | — |
| `copias_banco` | Uma linha: o último sinal da tarefa da cópia, a última cópia boa e a prova da volta que falhou (DEC-511, DEC-512) | 289, 292 | `rx_copia_registrar` (`instalacao/copia.sh`); `rx_copia_aviso` | `rx_copia_atraso`, pelo 44 | — |
| `conversas_envios` | Pedidos de envio das conversas (DEC-131): clínica, datas, situação, quantas mensagens e o motivo da falha (sem dado pessoal) | 059 | 04 (`rx_central_conversas_enviar`), 31 (`rx_conversas_pegar`, `rx_conversas_resultado`) | 31 | 12 meses (03, `rx_limpeza_prazos`) |
| `conta_exclusoes` | Pedidos de exclusão da conta pelo painel (DEC-114): clínica, quem pediu, para onde foi o link (só o SHA-256 do link), IP e navegador do pedido e da confirmação, o caso, o resultado e as datas | 051 | 29 (`rx_conta_exclusao_pedir`, `rx_conta_exclusao_ver`, `rx_conta_exclusao_confirmar`) | 29 (limites, link) | sem confirmação: 12 meses; confirmado: 5 anos depois do fim do contrato, com a clínica já encerrada (03 e 29, `rx_painel_limpar`); fica fora do `rx_clinica_apagar` |
| `importacoes_pacientes` | Contagens de cada importação | 026 | 24 (`rx_paciente_importar`) | 24 | fim do teste ou do contrato |
| `documentos_recebidos` | Fotos e PDFs lidos pela IA | historico/06 | 10; 24 (excluir) | 13 (resumo do dia), 24 | no painel; exclusão do paciente; fim do teste ou do contrato |
| `relacionamento_envios` | Registro dos avisos de relacionamento | 020 | 14; 10 (convite do Google na resposta) | 10, 14 | 03 (400 dias); fim do teste ou do contrato |
| `uso_mensagens` | Mensagens por clínica e dia | historico/04, 05 | 10, 11, 13, 14, 28 | 10, 13, 24 | fim do teste ou do contrato |
| `clinica_ultimo_envio` | Hora do último envio iniciado pela clínica | 022 | 14 e 28 (pelas funções) | as mesmas funções | fim do teste ou do contrato |
| `api_chaves` | Chaves da API | 019 | SQL num PR ou o terminal do Postgres; Central; 26 (último uso) | 26 (`rx_api_autorizar`) | fim do teste ou do contrato |
| `api_uso` | Registro de cada chamada da API | 019 | 26 | 26 (limites) | 03 (90 dias); fim do teste ou do contrato |
| `api_envios` | Pedidos de mensagem pela API | 022 | 26 (pedido), 28 (resultado) | 26, 28 | 03 (90 dias); fim do teste ou do contrato |
| `avisos_destinos` | Endereço e segredo dos avisos | 021 | SQL num PR ou o terminal do Postgres; Central | 27; `rx_aviso_ligado` | fim do teste ou do contrato |
| `avisos_saida` | Fila dos avisos de eventos | 021 | gatilho da agenda; 10, 28 e 24 (pelas funções); 27 (resultado) | 27 | 03 (30 dias); fim do teste ou do contrato |
| `avisos_teste_recebidos` | O que o receptor de teste recebeu | 021 | 27 | ninguém | 03 (7 dias) |
| `config_segredos` | Segredos do sistema | historico/09 e `instalacao/` | ninguém (só SQL num PR ou o terminal do Postgres) | 00 (pela função), 02, 10 (`rx_chatwoot_assinatura`, sem devolver o segredo), 12, 23 | — |
| `deploy_sql` | SQL já aplicados | `instalacao/` | 00 (`rx_aplicar_sql`) | 00 | — |
| `mini_teste` | Testes do site; desde o `sql/121`, a caixa do WhatsApp (`aceite_whatsapp`, a hora e o texto); desde o `sql/156`, o consumo da IA no teste, só números (`tokens_entrada`, `tokens_cache`, `tokens_cache_escrita`, DEC-309); desde o `sql/265`, o `nome` de quem testa e a versão da Política no aceite (`aceite_whatsapp_politica`) | historico/08, 059, 121, 156, 265 | 40 (`rx_mini_teste_criar`, `rx_mini_teste_reservar`; o consumo no "Salvar conversa") | 40, 04 (Central › Leads, desde o `sql/124`; antes, Crescimento) | 40 (90 dias, a cada teste novo) e 03 (`rx_limpeza_prazos`, `sql/062`) |
| `avisos_internos_dia` | Aviso interno já mandado hoje | 024 | 40 | 40 | — |
| `central_acesso` | Usuário (e-mail do administrador), senha (bcrypt) e quando ela mudou (uma linha) | 027 (+ 028) | 04; o usuário só por SQL num PR | 04 | nunca; `rx_central_reiniciar` (SQL num PR) apaga a senha |
| `central_desafios` | Desafio (só o SHA-256) + código de 6 dígitos mandado ao e-mail de cadastro (só o bcrypt; DEC-186), 10 minutos | 027 (+ 028) | 04 | 04 | 03 (1 dia depois de vencer) |
| `central_sessoes` | Sessões da Central (só o SHA-256, IP e aparelho) | 027 | 04 | 04 | 03 (30 dias depois do fim) |
| `central_registro` | Entradas, tentativas, saídas, chaves e edições (antes e depois) | 027 | 04 | 04 | 03 (12 meses) |
| `central_ia_pedidos` | IA da Central (DEC-145): a conversa de uma pergunta (prompt, falas mascaradas e resultados limpos das ferramentas), a sessão, a rodada e os tokens (desde o `sql/156`, também os do cache de prompt, `tokens_cache` e `tokens_cache_escrita`, que a `rx_central_ia_fim` grava no `central_registro.detalhe`, DEC-309) | 061, 156 | 04 (`rx_central_ia`), 06 (`rx_central_ia_passo`) | 06 (`rx_central_ia_pegar`) | no fim da pergunta (`rx_central_ia_fim`); o que sobrar, 10 minutos (`rx_central_ia`) |
| `central_ia_propostas` | IA da Central (DEC-145): cada mudança proposta (ação, dados, resumo, antes e depois já limpos, nível, nome do nível 3, situação) | 061 | 06 (`rx_central_ia_propor`), 04 (`rx_central_ia`: confirmar, descartar, vencer) | 04 | abertas vencem em 30 minutos; a linha sai em 12 meses (`rx_central_ia`) |
| `assistente_propostas` | Assistente de gestão (DEC-209): a proposta de mudança de um ajuste do painel (a ação do 24, os dados, o nome do ajuste, antes e depois em texto, a rodada da conversa, quem conversa pelo resumo da sessão ou "whatsapp", situação) | 094 | 13 (`rx_assistente_ajuste_propor`, `rx_assistente_ajuste_confirmar`) | 13 | vale 10 minutos; desde o `sql/173` (DEC-326), guarda também o retrato do ajuste antes e depois (`foto_antes`, `foto_depois`), a hora da gravação, a do pedido de desfazer e a do desfazer, e quem pediu (`desfeita_por`: a pessoa do painel ou "whatsapp"), para o "Desfazer" de 24 horas; a situação ganha `recusada` (o "desfaz" do WhatsApp com a proposta esperando); a linha sai 2 dias depois da criação, na limpeza de todo dia do workflow 03 (`rx_assistente_propostas_limpar`) ou na proposta seguinte: no máximo 3 dias |
| `central_config` | Chaves de ligar e desligar telas e edições da Central; desde o `sql/109` (DEC-224), também o preço do token da OpenAI do "Custo de IA (assistente da Central)" de Métricas (`preco_mil_tokens_entrada` e `preco_mil_tokens_saida`, só por SQL; mudam pela ação `custo_ia_preco_salvar`, nível 1); desde o `sql/168` (DEC-321), as chaves `ia_claude_interna` e `ia_claude_todas` (sem efeito desde o `sql/376`: o Claude responde sempre) | 027 | 04 (com "CONFIRMAR"; as "só por SQL" não); SQL num PR | 04 | — |
| `central_avisos` | Avisos do 02: categoria, tipo, clínica e, desde o `sql/082` (DEC-179), o texto; desde o `sql/189`, o `falha_id` dos avisos de Falhas (DEC-346); desde o `sql/220`, as `vezes` do repetido, e o gatilho `central_avisos_chegou` faz nascer lido o que não pede o Jean (DEC-404, DEC-520); desde o `sql/298`, o `central_avisos_sair` põe na `aviso_saida` o que sai para ele | 027 (+ 082, 189, 220, 298) | 02 | 04, 05 | 03 (90 dias) |
| `central_falhas` | Falhas do 01: workflow, nó e número da execução e o motivo, de uma lista fechada, sem a mensagem (cada vez) | 027, 319 | 01 | 04 | 03 (90 dias) |
| `central_falhas_estado` | Uma linha por falha (workflow e tipo do erro, sem a mensagem): as vezes, o último aviso de que continua, as rodadas com sucesso seguidas do workflow desde a última falha (`sucessos`, `sucesso_em` e `sucesso_execucao`, uma vez por execução), o `feita_em` (a falha dada por feita, que nada zera, `sql/214`, DEC-397) e quando voltou a funcionar (só com 3 seguidas depois da última falha, pelo nó dela, DEC-349; a do e-mail do 24, quando o e-mail da clínica chega ao Asaas, DEC-391), DEC-346 | 189 (+ 192, 208, 214) | 01 e os workflows (`rx_central_rodada_ok`; o 24, `rx_central_falha_feita`) | 01, 04 | 03 (a fechada, 90 dias depois de fechar; `sql/192`) |
| `pedidos_demonstracao` | Pedidos de demonstração do formulário do site; desde o `sql/121`, a caixa do WhatsApp (`aceite_whatsapp`, a hora e o texto) e a `origem` | 027, 121 | 41 | 04 | 03 (180 dias, Política v9) |
| `maria_saida` | Os avisos do site à Maria, com reenvio (DEC-260); o estado `saiu` desde o `sql/134` (a pessoa pediu à Maria para parar, DEC-278) e `venceu` desde o `sql/246` (perdeu a razão de ser na espera, DEC-438); desde o `sql/135`, também os avisos das clínicas clientes e a coluna `ocorrencia` (um aviso por ocorrência, DEC-279); desde o `sql/254`, a `dias_parado` (o limite de 3 avisos da clínica parada, DEC-452) | 122, 134, 135 | gatilhos do `cadastro`, do `mini_teste` e do `pedidos_demonstracao` (`rx_maria_evento`, refeita no `sql/123`: o lead novo sempre com a chave, DEC-261, no `sql/125`: o `chat.iniciado`, e no `sql/143`: a base legal do pedido do titular, DEC-291); 45 (`rx_chat_pedido_gravar`); 44 (`rx_maria_saida_resultado`) | 44 (`rx_maria_saida_lote`) | o 44: o corpo sai ao terminar; a linha, 30 dias depois |
| `leads_marcas` | As marcas do Jean nos leads: o "Já respondi" (em conversa) e o "Encerrar o lead" (o motivo), com o "Desfazer" (DEC-264, DEC-267) | 124 | 04 (`rx_central_leads`) | 04 (`rx_leads`) | 03 (`rx_leads_marcas_limpar`: 12 meses, ou antes quando o lead sai) |
| `maria_bloqueados` | De quem a RXSync não manda mais nada à Maria: o código e o código do telefone (HMAC-SHA256 com o segredo `maria_bloqueio_segredo` da `config_segredos`, pseudonimizado: não é o número), e o motivo (`pare` ou `esquecer`) (DEC-278) | 134 | 46 (`rx_maria_pessoa_saiu`) | o gatilho `maria_saida_bloqueado` da `maria_saida` (`rx_maria_bloqueado`) | para sempre (o "pare" é para sempre) |
| `maria_lead_eventos` | O que a Maria fez com cada lead (o `lead.atualizado`): o `evento_id`, o SHA-256 do conteúdo, o código do lead, o estado e a hora; nada da conversa (DEC-341) | 182 | 48 (`rx_maria_lead_atualizado`) | 48 (o repetido e o limite de 120 por minuto), 04 (`rx_lead_maria_eventos`, a Central) | 90 dias (a própria `rx_maria_lead_atualizado`) |
| `crm_leads` | O CRM dos leads, uma pessoa por linha: o código `LEAD-`, as fontes do site, a conta, a origem, quem cuida, a próxima ação, o plano provável, o preço combinado (da Maria), o encerrado e o último retrato com a versão. O nome só de quem a Maria registrou; o de quem veio pelo site fica na fonte. A coluna `chave` guarda o telefone (ou o e-mail) de todos e sai com a linha (DEC-485). Desde o 285 (DEC-496): o `quadro` e a `coluna`, a coluna posta à mão, os fatos "a Maria escreveu" e "a proposta foi" e por que precisa do Jean | 273, 285 | 04 (`rx_central_crm`), 42, 46, 44 (a rodada) | 04, 42, 43, 49 | 03 (`rx_crm_limpar`: 6 meses do último contato, ou com a fonte do site); o "pare", na hora |
| `crm_atividades` | O que aconteceu com cada lead: a hora, quem, o quê e o assunto, de lista fechada; texto livre só na nota do Jean; nunca a conversa (DEC-485) | 273 | 42, 04 | 04 | 90 dias o que a Maria contou de quem veio pelo site; o resto, com o lead |
| `crm_recebidos` | Os eventos que a Maria mandou ao 42: o `evento_id` e o SHA-256 do conteúdo, para o repetido e o limite (DEC-486) | 273 | 42 | 42 | 03 (90 dias) |
| `crm_etapas_peso`, `crm_etapas_resultado`, `crm_saidas`, `crm_rodada` | A chance de cada etapa e de onde veio; quantos passaram por ela e fecharam ou se perderam, por mês; quantos pediram para sair, por dia; a hora da última rodada. Só números (DEC-485) | 273 | `rx_crm_publicar`, `rx_crm_esquecer`, 44 | 04 | 13 meses a segunda |
| `crm_marca` | Uma linha: o número da transação da última mudança do CRM, para a tela aberta saber se carrega de novo (DEC-496) | 285 | os gatilhos `crm_leads_mudou`, `crm_leads_entrou` e `crm_atividades_mudou` (`rx_crm_marcar`) | 04 | — |
| `aviso_saida` | O que saiu da Central para o Jean, pela Maria ou pelo e-mail de emergência: o aviso, a clínica, o canal e a situação, sem texto de ninguém (DEC-520) | 298 | `rx_aviso_sair` (gatilho), 02 (`rx_aviso_do_02`), 01 (`rx_emergencia_lote`, `rx_emergencia_mandado`) | 01 | 90 dias |
| `saida_avisos` | As saídas do teste de que o Jean já foi avisado, uma vez cada, e por onde: `maria` (ela avisa), `central` (ela recebeu e não avisa: o aviso fica guardado, e o passo é dela), `email` (ela recusou ou não recebeu: o passo é do Jean) ou `antes`; só códigos e datas (DEC-504) | 287 | 44 (`rx_saida_avisos`) | 44 | 90 dias |
| `maria_estado_registro` | Cada consulta do estado que a Maria fez com a chave de leitura certa (o 49): a hora, o tipo (`clinica` ou `lead`), o código perguntado e o resultado (200, 400, 404, 429 ou 503, quando a resposta passaria de 1 KB); nunca a resposta. É também a conta do limite (60 por minuto; o mesmo código, 1 a cada 10 segundos) (DEC-410) | 225 | 49 (`rx_maria_estado_pedido`) | 49 (o limite) | 90 dias (03, `rx_limpeza_prazos`) |
| `maria_saiu_recebidos` | Os avisos `pessoa.saiu` recebidos da Maria: o `evento_id`, o SHA-256 do conteúdo, o código e o motivo, para o repetido e o 409 (DEC-278) | 134 | 46 (`rx_maria_pessoa_saiu`) | 46 (o repetido e o limite de 60 por minuto) | 90 dias (a própria `rx_maria_pessoa_saiu`) |
| `chat_pedidos` | O pedido do chat da Maria no site (desde o `sql/172`, a página leva `?ref=dominio` quando a pessoa veio de outro site, só o domínio, DEC-325): a dúvida, o nome, o WhatsApp só com dígitos, a base legal (`base_legal` e `base_legal_texto`: o pedido do titular desde o `sql/143`, DEC-291; nos pedidos de antes, a prova da caixa, que fica nas colunas `aceite_whatsapp*`), a página e a campanha, a rota (`maria` ou `equipe`) (DEC-266) e, desde o `sql/188`, a `origem` (`suporte` quando veio do "Fale com o suporte", DEC-344) | 125, 143, 188 | 45 (`rx_chat_pedido_gravar`); 44 (`rx_maria_saida_resultado`: a entrega; `rx_chat_atrasados`: o aviso do atraso) | 04 (`rx_leads_fontes`, a fonte `chat`); 45 (`rx_chat_estado`, o limite) | 03 (`rx_limpeza_prazos`: a dúvida e o nome quando entregues ou em 30 dias; a linha em 6 meses) |
| `central_whatsapp` | Estado do WhatsApp de cada clínica no ar; o `motivo` (`whatsapp`: o próprio WhatsApp desfez o aparelho, pela marca da vigia do 23, DEC-257) | 027, 120 | 05 | 04, 05 | 05 (sai quem deixou de ser vigiado) |
| `recursos_liberados` | Recurso do Gestão liberado para uma clínica (motivo, quem, quando, fim opcional, revogação) | 029 | 04 | `rx_recursos` (10, 11, 13, 14, 24 e funções), 04 | 03, quando a clínica fica com os dados apagados |
| `aceites_registro` | Cópia fixa do registro do aceite (data, IP, versão, acordo de tratamento); nunca editada nem apagada (gatilho) | 029 (cópia de todas as clínicas com aceite) | 029; 04 (antes da 1ª edição da empresa) | 04 (tela sensível) | nunca (prova do contrato; prazo na LGPD, C14) |
| `combinados_comerciais` | O que foi combinado com a clínica: troca de plano, preço especial, isenção, extensão do teste, o Pix combinado fora do Asaas (`pix_fora_asaas` e `pix_fora_asaas_desfeito`, `sql/111`) (motivo e combinado) | 029 | 04 | 04 | — (prova do contrato) |
| `central_pedidos_asaas` | Fila de pedidos da Central ao Asaas (pendente, enviando, feito, falhou) e a resposta | 029 | 04 (pedido), 31 (resultado) | 31, 04 | 03 (12 meses) |
| `asaas_fotos` | Foto diária das cobranças de cada clínica no Asaas (só leitura) | 029 | 31 | 04 | 03, quando a clínica fica com os dados apagados |
| `conta_codigos` | O código de 6 dígitos de criar a conta (o cadastro progressivo, DEC-280): só o SHA-256 do e-mail e o bcrypt do código, o lead, a prova do aceite (versões, hora, IP e navegador; desde o `sql/139`, também o nome, o e-mail e o WhatsApp do pedido), o prazo de 15 minutos, as tentativas e o fim (usado, errado, trocado, não enviado ou e-mail que já tem conta) | 136 | 20 (`rx_conta`, `rx_conta_envio`); 46 e 04 (`rx_crm_esquecer`: tira o nome, o e-mail e o WhatsApp, `sql/307`) | 20 (`rx_conta_confirmar`), 46 (`rx_crm_fontes_novas`) | 20 e, todo dia, o 03 (`rx_conta_limpar`, 90 dias depois de criado; o 03 pela `rx_limpeza_prazos` desde o `sql/138`) |
| `cadastro_marcos` | A primeira vez que cada clínica passa por um marco do cadastro progressivo (DEC-304): `conta`, `agenda` e `codigo` (chegou às consultas já marcadas e viu o código do WhatsApp, `sql/345`), `whatsapp` (o go-live), `plano`, `pago` e `resposta` (a primeira mensagem enviada depois do go-live), com a hora; os de antes do `sql/155` só com o dia (`aproximado`). Sem dado pessoal | 155 | os gatilhos `cadastro_marcos_gatilho` (cadastro) e `uso_marco_resposta_gatilho` (uso_mensagens); 29 (`rx_painel_tour`) | 04 (`rx_central_cadastro_medicao`, `rx_clinica_parou`) | 25 meses (a cada conta nova) |
| `ia_uso` | O consumo da IA por dia, origem (06, 10, 13, 40 ou 09), provedor e modelo (DEC-321, DEC-430): os pedidos, as falhas e os tokens de entrada, de saída, lidos do cache e gravados no cache, e os segundos de áudio (`audio_segundos`, `sql/240`), só números, sem texto nem clínica; desde o `sql/371`, também a parte da gravação de 1 hora (`cache_escrita_1h`) | 168, 240, 371 | 08, 10 (o áudio e o documento), 40 e 09 (`rx_ia_uso_registrar`) | Central (Métricas, pela `rx_ia_custo_mes`, DEC-429), o aviso do mês (`rx_ia_custo_vigiar`) e quem confere o cache | 13 meses (a própria `rx_ia_uso_registrar`, uma vez por dia) |
| `ia_uso_clinica` | O mesmo consumo, por dia e por clínica (DEC-611): os pedidos, as falhas, os tokens e os segundos de áudio do atendimento (10) e do assistente de gestão (13); só números, sem texto nem paciente | 371 | 08 e 10 (`rx_ia_uso_registrar`; no áudio e no documento, a clínica sai da caixa do Chatwoot) | o orquestrador (o custo de cada clínica) | 13 meses; com os dados da clínica (`rx_clinica_apagar`) |
| `leitura_registro` | O registro da leitura do orquestrador (DEC-357): uma linha por consulta do workflow 07, com quando, a ferramenta, a consulta ou o parâmetro (sem as sequências de 8 ou mais dígitos, trocadas por `########`), quantas linhas voltaram (nunca o resultado) e se foi barrada pelo limite de 30 por hora (a barrada não conta no limite) | 199 | 07 (`rx_leitura_registrar`, `rx_leitura_registrar_linhas`, pela credencial que grava; o `rx_leitura` só lê) | 07 (o limite da hora); o orquestrador, pela consulta livre | 30 dias (03, `rx_leitura_registro_limpar`) |

### Tabelas novas do sql/082 (#225)

| Tabela | O que guarda | Quem grava | Quem lê |
|---|---|---|---|
| `central_push` | Os aparelhos da Central com notificação ligada: o endereço do serviço, o SHA-256 da chave da inscrição, os assuntos (DEC-181, `sql/082`) | 04 (inscrever), 02 (anotar) | 02, 04 |
| `painel_push` | Os aparelhos do painel com notificação de "Precisa de você" (DEC-181, `sql/082`); sai com a pessoa | 29 | 02, 29 |

## 9. Funções

| Função | O que faz | Criada em | Quem chama |
|---|---|---|---|
| `rx_leitura_coluna_secreta`, `rx_leitura_liberar`, `rx_leitura_codigo`, `rx_leitura_linhas`, `rx_leitura_clinica`, `rx_leitura_whatsapp`, `rx_leitura_testes`, `rx_leitura_falhas`, `rx_leitura_leads`, `rx_leitura_cadastros_parados`, `rx_leitura_dicionario`, `rx_leitura_consultar` | A leitura do orquestrador (DEC-353): a regra das colunas que ficam fora (a `config_segredos` e as de senha, token, chave cifrada, hash e segredo), o `GRANT` coluna por coluna ao `rx_leitura`, as leituras prontas e a consulta livre conferida (só SELECT, até 1.000 linhas). Com os direitos de quem chama; nenhuma grava | 194 | 07 |
| `rx_leitura_registrar`, `rx_leitura_registrar_linhas`, `rx_leitura_registro_limpar` | O registro e o limite da leitura do orquestrador (DEC-357): grava a consulta (sem as sequências de 8 ou mais dígitos) e dá a vaga (30 por hora, somando as ferramentas; a 31a é gravada como barrada e a resposta diz quando abre a próxima vaga), grava quantas linhas voltaram e apaga o registro com mais de 30 dias. Chamadas pelo n8n; o `rx_leitura` não grava por elas | 199 | 07, 03 |
| `rx_clinica_sinais`, `rx_central_clinicas_parando` | Os sinais de uso da clínica cliente no ar há 14 dias (última entrada no painel, consultas marcadas em 14 dias contra os 14 de antes, WhatsApp fora), e a lista das que têm sinal para Hoje (DEC-604). Só contagens, só leitura | 364 | `rx_central_tela_cliente`, `rx_central_tela_inicio` (refeitas nele, a partir do 285) |
| `rx_consulta_nova_livres` | Os horários livres para marcar uma consulta (o médico, a duração e até 14 dias), de 15 em 15 minutos, na grade, sem conflito e sem feriado; com o Reservio, só diz `reservio` (DEC-599). Só leitura | 361 | 24 (`agenda_livres` sem a consulta) |
| `rx_remarcacao_livres`, `rx_remarcacao_aviso_previa`, `rx_remarcacao_aviso_texto`, `rx_remarcacao_aviso_motivo`, `rx_remarcacao_deslocamento` | Os horários livres de uma consulta (de 15 em 15 minutos, na grade, sem conflito, sem feriado, a mesma duração e o mesmo médico; com o Reservio, só diz `reservio`), a prévia do texto do aviso sem gravar nada, a montagem do texto fixo e a regra de quem pode receber o aviso (as duas usadas também pelo aviso) (DEC-366). Os livres vêm todos, sem teto (no máximo 14 dias × 96 horários; o `sql/201` tirou o "LIMIT 400", que não cortava nada, DEC-370). Só leitura | 200, 201 | 24 (`agenda_livres`, `agenda_aviso_previa`) |
| `rx_cancelamento_aviso_motivo`, `rx_cancelamento_aviso_texto`, `rx_cancelamento_aviso_previa`, `rx_cancelamento_aviso_agendar`, `rx_de_clinica` | O aviso do cancelamento feito pela equipe (`sql/362`, DEC-600): quem pode receber, o texto fixo, a prévia da janela e a entrada na fila de 1 minuto; a última põe "da", "do" ou "de" no nome da clínica | 24 |
| `rx_aviso_nao_saiu` | O aviso ao paciente que o WhatsApp não aceitou vira "Precisa de você", enquanto a consulta estiver como o aviso dizia (`sql/372`, DEC-617); chamada pela `rx_remarcacao_aviso_marcar` | 24 |
| `rx_remarcacao_aviso_agendar`, `rx_remarcacao_aviso_desfazer`, `rx_remarcacao_aviso_pegar`, `rx_remarcacao_aviso_marcar`, `rx_remarcacao_quando`, `rx_agenda_inicio_anterior` | O aviso ao paciente do arrastar para remarcar (DEC-366): põe o aviso para sair em 1 minuto com o texto fixo da prancheta (o "de" que o paciente conhecia; remarcou duas vezes no minuto, um aviso só); o "Desfazer" cancela o que espera; na hora de sair, reserva uma vez e confere de novo (confirmada, futura, no horário novo, sem o "Não contatar"); grava o resultado e conta 1 mensagem na franquia. O gatilho `agendamentos_inicio_anterior` guarda o horário de antes e, na remarcação da equipe, zera os lembretes e a confirmação (guardados em `lembrete_antes` para o "Desfazer", `sql/317`, DEC-547). Nenhuma dá erro para fora | 200 | 24; gatilho |
| `rx_texto` | Converte um valor JSON em texto (nulo vira vazio) | historico/11, 002 | `rx_tabela_*` |
| `rx_pagamento_asaas_confirmar` (cópia do 053) | Pente fino da camada 2: no estorno, o link `duplicado` também conta como pagamento que continua valendo; a consulta paga duas vezes não fica "não paga" quando a clínica devolve o primeiro pagamento | 088 | 32 |
| `rx_central_ia_acoes` (cópia do 061) | As ações que o assistente da Central pode propor, agora sem as 5 da DEC-190 (excluir, marcar como teste, e-mail de entrada e modalidade): só pela tela (DEC-193) | 090 | 04, 06 |
| `rx_painel_codigo_criar`, `rx_painel_codigo_usar`, `rx_painel_cliente` | Código de uso único entre os workflows (DEC-148): pedir (3 minutos, preso à clínica, a quem chama e a quem recebe; só o SHA-256 fica), usar (uma vez; devolve o token da clínica ao 24) e a clínica de quem fala com o 13 (a sessão ou o código do 10; `sql/100`) | 062, 100 | 10, 13, 26 (pedir); 24 e 13 (usar) |
| `rx_conta`, `rx_conta_pedir`, `rx_conta_confirmar` (refeitas no `sql/139`: o nome, o e-mail e o WhatsApp do pedido no aceite do código, e a conta e o aceite com os dados daquele código), `rx_conta_envio`, `rx_conta_email_jean`, `rx_conta_whatsapp_usado`, `rx_conta_ja_existe`, `rx_conta_limpar` | Criar a conta do cadastro progressivo (DEC-280): pedir o código (o lead, os limites, um teste por WhatsApp, o e-mail que já tem conta), confirmar (a conta "Em teste" sem plano, o aceite, o dono e a sessão), cancelar o código que não saiu e o e-mail ao Jean | 136 | 20 |
| `rx_conta_minimo` | O mínimo do cadastro progressivo (DEC-280): o nome da clínica, o que atende, o endereço e os horários no lugar do onboarding; a conta passa a "Em implantação" | 136 | 29 |
| `rx_nome_recusa`, `rx_nome_tem_endereco`, `rx_nome_usa_rxsync`, `rx_nome_plano`, `rx_nome_terminacoes`, `rx_clinica_da_casa` | A regra do nome da clínica (DEC-569): por que um nome não pode, na frase que a pessoa lê (endereço de site, e-mail ou o nome da RXSync); nulo = pode | 332 | 24 ("Ler cadastros"), `rx_conta_pedir`, `rx_conta_minimo`, `rx_central_validar` e o gatilho `rx_cadastro_nome_conferir` |
| `rx_cadastro_nome_conferir` (gatilho `cadastro_nome_conferir`) | Confere no `cadastro` o nome da clínica, o nome fantasia e o de quem representa, só quando mudam (DEC-569) | 332 | todo caminho que grava o `cadastro` |
| `rx_nome_texto` | O nome como texto comum, para e-mail e aviso: um endereço perde os pontos e as barras (DEC-569) | 332 | `rx_central_nome` (e, por ela, a `rx_painel_nome`) |
| `rx_email_temporario` | O e-mail é de um serviço de endereço temporário (DEC-569) | 332 | `rx_conta_pedir` |
| `rx_central_entrada` | Bloquear e liberar a entrada da clínica no painel (`cadastro.entrada_bloqueada_em`; DEC-570) | 333 | 04 (`cliente_bloquear`, `cliente_desbloquear`) |
| `rx_conta_pagar`, `rx_cpf_cnpj_ok`, `rx_dia_texto` | O pagar do cadastro progressivo (DEC-283): a conta em teste sem plano grava o plano, o valor da tabela `precos` e os dados de quem paga (só o dono, pela sessão); o dígito do CPF e do CNPJ; a data em AAAA-MM-DD ou DD/MM/AAAA | 138 | 24 |
| `rx_retomada_etapa`, `rx_retomada_inicio` | O passo em que a clínica parou e o começo da contagem | 153 | `rx_retomada_maria_conectar` |
| `rx_retomada_maria_conectar` | O `onboarding.parado` (a etapa `conectar_whatsapp`) da conta sem WhatsApp à fila da Maria, com a chave `retomada_maria_conectar` (ligada no `sql/191`, DEC-348) | 153, 191 | 47 |
| `rx_cadastro_conta_igual` | A conta da mesma clínica de um lead sem aceite (DEC-396): outro cadastro que passou do lead e não saiu, com o mesmo telefone ou WhatsApp (pela `rx_cadastro_tel_chave`: sem o de dígitos todos iguais) ou o mesmo e-mail (do cadastro ou de entrada do dono); o nome não casa sozinho; o "Excluir a clínica" da Central apaga os dados pessoais do lead repetido na hora, sem e-mail, se ele não tiver nada na Evolution, no Asaas ou no Chatwoot | 212, 213 | 04 (`rx_central_clinicas`) |
| `rx_cadastro_tel_chave` | A chave do telefone (`rx_tel_chave`) para casar dois cadastros, nula também quando os 8 dígitos do fim são todos iguais (o telefone genérico, DEC-396) | 213 | `rx_cadastro_conta_igual`, `rx_central_clinicas` |
| `rx_clinica_nos_totais` (duas formas: pela linha do `cadastro` e pelo código) | Se a clínica conta nos totais da Central (DEC-399): não contam a interna (`interna = SIM`, também a marcada como teste, `sql/212`), a CLI-000 e a clínica de teste da cobrança (`central_config.cobranca_teste_cliente`). Só leitura: lê o `cadastro` e a `central_config`, não grava nada. As listas continuam mostrando todas, com a etiqueta | 216 | `rx_central_tela_inicio_base`, `rx_central_metricas`, `rx_central_funil_dias`, `rx_central_tela_funil_completo`, `rx_central_tela_dinheiro_ind`, `rx_central_cadastro_medicao` e `rx_central_tela_uso` (04) |
| `rx_central_falha_fecha_a_mao`, `rx_central_falhas` (a ação `falha_feita_mao`), `rx_central_extra` (cópia da do `sql/192`) | A falha do e-mail de cobrança que não foi ao Asaas fecha à mão (DEC-401): a regra de qual falha pode (só a aberta do workflow 24 com o tipo "Atualizar e-mail no Asaas (CLI-…)"; só leitura da `central_falhas_estado`); a ação, com a sessão e o Confirmar (nível 2), chama a `rx_central_falha_feita` (`sql/214`) e grava no `central_registro`; o `avisos_ver` da `rx_central_extra` leva o `fecha_a_mao` de cada aviso (só leitura). Quem grava é só a ação; o 01 fecha a falha na hora seguinte | 217 | 04 (a tela das falhas da Central) |
| `rx_plano_nome`, `rx_central_plano`, `rx_central_situacao` | O plano e a situação que a Central mostra (DEC-402): o nome com o acento ("Gestão"), "Teste (Gestão)" no teste grátis em curso (pela `rx_teste_em_curso`, `sql/209`) e "Sem plano" sem plano; "Em teste até dd/mm/aaaa" no teste em curso (a `rx_teste_em_curso` fica de fora nos status "Excluir agora", "Aguardando dados" e "Congelado" desde o `sql/233`, DEC-424) e, fora isso, o status gravado. Só leitura: o `cadastro` fica como está, muda só o que é mostrado (o `plano_nome` e a `situacao_nome`) | 218 | `rx_central_tela_clientes`, `rx_central_tela_cliente_ind`, `rx_central_tela_uso`, `rx_central_tela_dinheiro_ind`, `rx_indicacao_item`, `rx_central_validar` e `rx_central_cliente` (04); `rx_central_ia_antes` (06) |
| `rx_cadastro_marcos`, `rx_uso_marco_resposta`, `rx_central_cadastro_medicao` | A medição do cadastro progressivo (DEC-304): os dois gatilhos que gravam os marcos e a medição por semana do primeiro código pedido, com o resumo das 4 últimas semanas fechadas e as metas; a `rx_central_tela_funil` (cópia da do 124) leva o `cadastro` | 155 | gatilhos; 04 (`funil`) |
| `rx_clinica_parou` | O passo em que está a conta que nunca foi ao ar: `conta`, `cadastro`, `agenda`, `whatsapp` ou `codigo` (DEC-582) | 345 | `rx_crm_pessoas` |
| `rx_ia_escolher`, `rx_ia_reserva_ligada`, `rx_ia_reserva_ligar`, `rx_ia_reserva_desligar`, `rx_ia_falha_avisar`, `rx_ia_uso_registrar` | A IA no Claude (DEC-321, DEC-606): o modelo que responde e o outro, de reserva (as chaves `ia_nova*`); a marca "o Claude parou" (as `rx_ia_reserva_*`, com o nome de antes), um aviso por assunto e dia e o consumo de cada pedido | 168, 282, 371, 376 | 08 e 09 |
| `rx_ia_nova`, `rx_ia_mini_teste_modelo` | Os modelos novos da IA por chave (DEC-492): se a chamada vai a eles (a `ia_nova` e a `ia_nova_todas` da `central_config`; na dúvida, não) e o modelo do mini teste | 282 | `rx_ia_escolher` (08) e 40 |
| `rx_cadastro_sem_token`, `rx_cadastro_painel_aberto` | A linha do cadastro sem o token do painel e se o painel está aberto, para o 10, o 13 e o 26, que não leem mais o token (DEC-148) | 062 | 10, 13 |
| `rx_pagamento_equipe_soltar` | O link de pagamento que a equipe pediu não saiu (sem conversa ou o Asaas recusou): solta a reserva na hora, para o "Enviar link agora" voltar (item 2 da #139) | 062 | 24 |
| `rx_asaas_api` | O endereço do Asaas da RXSync pela chave `asaas_ambiente` (`producao` = `api.asaas.com/v3`; o resto, sandbox) | 062 | 24, 25, 30, 31 |
| `rx_chatwoot_contatos_filtrar` | Dos contatos do Chatwoot de uma clínica que sai, separa os que podem ser apagados dos protegidos (telefone em `pacientes` de outra clínica que não está com os dados apagados, ou no cadastro: dono, equipe, reserva, urgência, alerta) (DEC-149) | 062 | 25, 31 |
| `rx_agenda_remarcar`, `rx_cadastro_pausa_limpar`, `rx_publicacao`, `rx_resend_assinatura` | Remarcar uma consulta pela IA, mudando a mesma linha (DEC-104); o gatilho que limpa a pausa do painel quando a assistente volta a atender; o último commit publicado e os SQL já aplicados (a Action "Publicar", DEC-141); a assinatura do aviso do Resend (DEC-119) | 047 (+ 054), 060 | 10; gatilho; 00; 41 |
| `rx_central_abrir_sessao`, `rx_central_bloqueado_ate`, `rx_central_bloqueado_geral`, `rx_central_cfg`, `rx_central_errou`, `rx_central_funil_dias`, `rx_central_hoje`, `rx_central_msg_codigo`, `rx_central_nav`, `rx_central_pedido_conferir`, `rx_central_quando`, `rx_central_registrar`, `rx_central_resposta_bloqueio`, `rx_central_sessao`, `rx_central_sha`, `rx_central_sorteio` | De apoio da Central: sessão, bloqueio depois de errar, uma chave da `central_config`, data de hoje e "há quanto tempo", o texto do código, o menu, a conferência do pedido de demonstração, o registro e o sorteio do código | 027 a 061 | `rx_central` e as outras da Central |
| `rx_central_ia`, `rx_central_ia_ler`, `rx_central_ia_propor`, `rx_central_ia_antes`, `rx_central_ia_pegar`, `rx_central_ia_passo`, `rx_central_ia_fim`, `rx_central_ia_limite`, `rx_central_ia_prompt`, `rx_central_ia_ferramentas`, `rx_central_ia_modelo`, `rx_central_ia_leituras`, `rx_central_ia_acoes` | IA da Central (DEC-145): entrada das ações (perguntar, ver, confirmar e descartar proposta, a chave `tela_assistente`), as duas ferramentas, a conversa com a IA que o 06 conduz e os limites | 061 | 04, 06 |
| `rx_central_ia_limpar`, `rx_central_ia_fora`, `rx_central_ia_mascarar` | O filtro do "nunca" (DEC-145): tira as chaves da lista e mascara e-mails e números de 8 ou mais dígitos, igual na leitura e na proposta | 061 | `rx_central_ia_*` |
| `rx_central_metricas`, `rx_central_valor_mes` | Análise › Métricas (DEC-146): as 8 métricas; o valor do mês de uma clínica (anual à vista ÷ 12) | 061 | 04 (`rx_central_ia`) |
| `rx_ia_preco`, `rx_ia_custo_mes`, `rx_ia_custo_vigiar`, `rx_reais_texto` | O custo da IA em reais (DEC-429): o preço de um modelo (`central_config`, `ia_preco_*`; o áudio por minuto desde o `sql/240`), o custo do mês da `ia_uso` por origem (10, 13, 06, 40 e 09, DEC-430) e por modelo, o aviso `ia_custo_mes` acima do `ia_custo_aviso_reais` (uma vez por mês) e o valor no jeito brasileiro | 239, 240 | 04 (Métricas), 08, 10, 40 e 09 (pela `rx_ia_uso_registrar`) |
| `rx_email_moldura` (cópia do 064) | A moldura dos e-mails do banco. Desde o `sql/100` (DEC-212), cada e-mail escreve `rxsync.com.br/painel/` direto e a `rx_email_painel_novo` (S14, `sql/065`) saiu | 065, 100 | 04, 29 (pela `rx_central_email` e pela `rx_painel_email`) |
| `rx_cadastro_campos_pessoais`, `rx_cadastro_cinco_anos`, `rx_limpeza_prazos` (cópia do 062) | Os dados pessoais do cadastro 5 anos depois do fim do contrato ou do teste, com a cópia fixa do aceite antes (#190, DEC-168) | 065 | 03 |
| `rx_painel_acao_nivel` (cópia do 067) | A ação `agenda_comparecimento` (S4), para todos | 075 | 24 |
| `rx_painel_acao_nivel` (cópia do 200), `rx_painel_acao_rotulo` (cópia do 231), `rx_teste_numeros` (cópia do 068) | A ação `agenda_presenca`, para todos; e as confirmações do teste só com as do paciente (DEC-597) | 361 | 24, 29, 25 |
| `rx_painel_acao_nivel` (cópia do 076) | A ação `agenda_conversa` (S5: a conversa da consulta, lida no Chatwoot pelo 24, sem cópia no banco), para todos | 077 | 24 |
| `rx_painel_tour` | O tour do painel por pessoa (`tour_ler`, `tour_marcar`; `painel_usuarios.tour`, DEC-178) | 081 | 29 |
| `rx_painel_acao_nivel` (cópia do 078) | As ações `tour_ler` e `tour_marcar`, para todos | 081 | 24, 29 |
| `rx_central_aviso_gravar` (4 argumentos), `rx_central_extra` | O aviso com o texto (DEC-179) e as ações da Central para avisos e notificações | 082 | 02, 04 |
| `rx_central_codigo_email` | O e-mail com o código de entrada ou de criar/trocar a senha, para o e-mail de cadastro da Central (DEC-186). As funções do app autenticador saíram no `sql/288` (DEC-509) | 083 | 04 |
| `rx_central_novo_codigo`, `rx_central_codigo_conferir`, `rx_central_msg_codigo` (cópias do 028), `rx_central_preparar` (cópia do 059) | Com o app ativado, o desafio era do app (sem uso desde a DEC-186) | 082 | 04 |
| `rx_push_destinos`, `rx_push_anotar`, `rx_push_publica_gravar`, `rx_push_endpoint_ok`, `rx_painel_push` | As notificações no aparelho, sem conteúdo (DEC-181; a `rx_push_publica_gravar` com a regra das 87 letras no 083) | 082, 083 | 02, 04, 29 |
| `rx_painel_acao_nivel` (cópia do 081) | `push_chave`, `push_inscrever`, `push_sair` e `push_resumo`, para todos | 082 | 24, 29 |
| `rx_faq_painel`, `rx_faq_salvar` e `rx_painel_acao_nivel` (cópia do 075) | As perguntas frequentes pelo painel (S2): ler as da clínica (marcador `onb-<clínica>-`) e contar as antigas; gravar a lista inteira com os limites (20; 200 e 800 letras), pela `rx_tabela_atualizar` e a `rx_tabela_inserir`; as ações `faq_listar` e `faq_salvar` para todos | 076 | 24 |
| `rx_agenda_cancelamento_desfazer`, `rx_painel_acao_nivel` (cópia do 060) | Desfazer o cancelamento de uma consulta: só da clínica, sem bloqueio nem Reservio, no futuro, com o horário livre e sem a vaga oferecida; lembretes e pagamento como estavam (S13, DEC-170); as ações `agenda_visto_desfazer` e `agenda_cancelar_desfazer` para todos | 066 | 24 |
| `rx_chamado_registrar`, `rx_chamados_painel`, `rx_chamado_resolver`, `rx_painel_acao_nivel` e `rx_limpeza_prazos` (cópias; a versão valendo da `rx_limpeza_prazos` é a do `sql/107`, sem a `demo_limpar`) | "Precisa de você" (S3, DEC-171): gravar ou atualizar o chamado aberto da conversa (nunca dá erro), listar os abertos das últimas 48 horas e resolver; as ações `agenda_chamados` e `agenda_chamado_resolver` para todos; os chamados na limpeza do dia | 067 | 10, 24, 03 |
| `rx_chamado_respondido`, `rx_pausa_minutos` e `rx_chamados_painel` (cópia) | "Precisa de você" (P4 da #203): fechar o chamado aberto da conversa quando a equipe responde o paciente (nunca dá erro); a pausa do `pausa_humano_horas` em minutos, com a mesma conta do 10; `volta_em`, a hora em que a assistente volta a responder | 074 | 10, 24 |
| `rx_teste_novo`, `rx_teste_libera`, `rx_recursos` (cópia do 046), `rx_teste_numeros`, `rx_teste_nao_inclui`, `rx_teste_jornada`, `rx_teste_jornada_marcar` | O teste grátis novo (aceito depois do `sql/068`, data em `estado_workflows` `teste_gestao`/`desde`) libera o Gestão; os números e o que já foi mandado na jornada (`25_jornada`, 60 dias); o que o Essencial não inclui (DEC-166); desde o `sql/176`, a `rx_teste_jornada` devolve também a frequência do resumo e, no semanal, a semana (o período e os números, DEC-330) | 068, 176 | 25 e quem lê a `rx_recursos` |
| `rx_email_reservar`, `rx_email_gravar`, `rx_email_vale`, `rx_emails_retomar`, `rx_emails_avisados` | O envio com prova (DEC-462): guardar pela chave e reservar por 10 minutos; gravar o id do Resend (e, no atraso, a data do aviso e o `cobranca.atrasada`); se ainda faz sentido mandar; o que tentar de novo e o que avisar; confirmar o aviso à equipe | 261 | 33, 31 |
| `rx_tabela_atualizar` | Atualiza `cadastro`, `faq` ou `nichos` só nas colunas enviadas | 002 | 20, 21, 23, 24, 25, 30, 31; `rx_faq_salvar` (076) |
| `rx_tabela_inserir` | Insere (no `cadastro`, atualiza se o `cliente_id` já existe) | 002 | nenhum workflow hoje (o 22, que saiu na DEC-472, era o último); fica: é o caminho para inserir nessas tabelas |
| `rx_cadastro_novo` | Clínica nova do cadastro do site (#72): escolhe o próximo `CLI-` (no mínimo 3 algarismos, mais quando precisar, DEC-537) com a trava `pg_advisory_xact_lock` e insere sem sobrescrever (`ON CONFLICT DO NOTHING`); e-mail que já tem linha devolve a linha | 045, 313 | 20 |
| `rx_cobrar_agora_pode` | O `/cobrar-agora` vale para esta clínica? Aceite há até 15 minutos ou "pagar o teste" pelo painel há até 15 minutos (#71) | 045 | 30 |
| `rx_painel_acao` | Grava a ação do painel no `painel_registro` (#102), sem dado de paciente; desde o `sql/051`, com o papel de quem fez; desde o `sql/231` (DEC-419), com a tela e, no `salvar`, os campos (o nome; o valor só nos ajustes que não são dado pessoal), pelo 7º parâmetro, que só o 24 manda; desde o `sql/235` (DEC-426), o 24 manda o `salvar` só depois que gravou e só com os campos que mudaram, e o que gravou sem mudar nada leva `sem_mudanca` | 045 (+ 051, 100, 231, 235) | 24, 12, 13, 23, 32 |
| `rx_painel_campos` | O catálogo dos campos do painel (nome, tela e se o valor pode ir ao registro), **gerado** da `scripts/caminhos_validos.json` pelo `scripts/ia_listas.mjs --gravar` (DEC-419) | 231 | `rx_painel_acao` |
| `rx_jsonb_seguro` | O texto como `jsonb`, sem nunca dar erro: tira o `\u0000` escrito no JSON, que o `jsonb` não aceita; o que não for JSON vira nulo (DEC-426) | 235 | 24 |
| `rx_central_aviso_lido` | Central › Avisos, o "Lido" de um aviso em "Pede ação" (`aviso_lido`): só aquele aviso fica lido, sem apagar; com `desfazer`, volta se foi lido há até 15 minutos (DEC-426) | 235 | 04 |
| `rx_painel_acao_tela` | A tela de cada ação que não é o `salvar` (vazia no `abrir` e no recado do assistente) | 231 | `rx_painel_acao` |
| `rx_painel_acao_rotulo` | O que cada ação fez, em palavras de gente ("salvou as perguntas"), para Acessos recentes | 231 | `rx_painel_acessos` |
| `rx_painel_acao_nivel` | Lista fechada das ações do painel: "todos" (dono e equipe) ou "dono"; fora da lista = dono (DEC-115) | 051 | `rx_painel_pode`, `rx_painel`; o `verificar.mjs` confere |
| `rx_painel_campos_so_dono`, `rx_painel_campo_norm` | Os campos da Conta que só o dono muda (contato, responsável técnico, assistente de gestão e, desde o `sql/344`, o link de pagamento) e o valor comparável de cada um | 051 | `rx_painel_pode`, `rx_painel_cadastro_gravar` |
| `rx_painel_pessoa`, `rx_painel_papel` | A pessoa da sessão (sem anotar uso) e o papel de quem pede (só pela sessão desde o `sql/100`) | 051, 100 | 24 e as funções do painel |
| `rx_painel_pode` | A equipe pode fazer esta ação (e, no `salvar`, mudar estes campos)? NULL = pode; senão, a recusa | 051 | 12, 23, 24, 32 |
| `rx_painel_cadastro_gravar` | Grava o cadastro pelo painel conferindo de novo quem pede e a clínica da sessão; a equipe nunca grava os campos do dono | 051 | 24 |
| `rx_painel_equipe_listar`, `rx_painel_equipe_convidar`, `rx_painel_equipe_remover`, `rx_painel_equipe_situacao` | Conta › Pessoas › Equipe (DEC-115) | 051 | 29 (`rx_painel`) |
| `rx_conta_exclusao_caso`, `rx_conta_exclusao_pedir`, `rx_conta_exclusao_achar`, `rx_conta_exclusao_ver`, `rx_conta_exclusao_confirmar` | Exclusão da conta pelo painel (DEC-114) | 051 | 29 (`rx_painel`) |
| `rx_painel_dados_exportar` | "Baixar meus dados": agenda ou pacientes, em páginas de 2.000 linhas | 051 | 29 (`rx_painel`) |
| `rx_agenda_regras` | Regras da grade no criar e no remarcar da IA: passado, antecedência, limite de dias, conflito e intervalo; a duração sai do tipo ou da padrão (DEC-122) | 054 | 10 (`criar_agendamento`, `remarcar_agendamento`) |
| `rx_ts_ou_nulo` | Lê um horário ISO escrito pela IA; vazio ou ilegível vira NULL, sem erro | 054 | ferramentas da agenda do 10 |
| `rx_mensagem_reservar` | Só mensagem nova, uma vez cada: reserva a caixa + o id da mensagem (`estado_workflows`, `10_mensagem`, 7 dias) e devolve a instância da Evolution e quantas conversas da caixa chegaram em 3 minutos (DEC-272) | 117 | 10 |
| `rx_espera_guardar`, `rx_espera_conferir` | A mensagem do WhatsApp que chega antes do go-live espera até 1 hora a clínica ir ao ar (`estado_workflows`, `10_espera`, só a última de cada conversa) e é respondida uma vez (DEC-319) | 166 | 10 |
| `rx_arquivo_para_equipe` | O arquivo ou o áudio que a assistente não leu: devolve {primeira, chamado}. `primeira` = a pessoa recebe resposta (falso só no arquivo em sequência: menos de 10 minutos da última resposta, `10_arquivo`, com o chamado aberto); `chamado` = abriu agora o "Precisa de você" (`rx_chamado_registrar`), só quando a conversa não tem um aberto nas últimas 48 horas (DEC-272, DEC-437) | 128, 245 | 10 |
| `rx_ia_sem_resposta`, `rx_chamados_painel` (cópia) | A IA não respondeu o paciente (DEC-493): devolve {chamado, avisar}. `chamado` = abriu agora o "Precisa de você" (`rx_chamado_registrar`); com um aberto nas últimas 48 horas, junta o motivo a ele; `avisar` = manda o sinal à clínica (no máximo um a cada 10 minutos enquanto houver outro desses aberto, `10_sem_resposta`). Nunca no ambiente de teste. A `rx_chamados_painel` só diz a hora da volta (`volta_em`) no chamado em que a assistente parou (`equipe_avisada`) | 283 | 10, 24 |
| `rx_central_pede_senha` | A ação da Central que pede a senha digitada nas últimas 12 horas: o nível 3, o envio das conversas, a chave nova da API e a troca do e-mail do cadastro (DEC-576) | 343 | `rx_central` |
| `rx_conversa_no_limite` | A conversa passou de 150 mensagens em 24 horas? Conta as reservas do `10_mensagem` (DEC-575) | 342 | 10 ("Conferir o limite do dia (áudio)") |
| `rx_conversa_limite_equipe` | A conversa que passou do limite fica com a equipe: devolve {passou, primeira, avisar} e abre o "Precisa de você" (`10_limite`, `10_limite_sinal`; DEC-575) | 342 | 10 ("Conferir o limite do dia") |
| `rx_agenda_no_limite` | A conversa já tem 15 consultas futuras marcadas pela assistente? (DEC-575) | 342 | 10 (`criar_agendamento`) |
| `rx_mensagem_sem_confirmacao` | A Evolution não confirmou quem mandou a mensagem (DEC-557): devolve {chamado, avisar}, com as regras da `rx_ia_sem_resposta`: um "Precisa de você" por conversa, o motivo junta ao que já está aberto, e um sinal a cada 10 minutos por clínica, no máximo (`10_sem_confirmacao`). Nunca no ambiente de teste | 328 | 10 ("Abrir chamado (sem confirmação)") |
| `rx_leitura_vigiar` | Conta as falhas seguidas da transcrição e da leitura de foto e PDF (`10_leitura`); na terceira, grava o aviso `leitura_falhou_seguidas` na Central, uma vez por dia e por tipo (DEC-437) | 245 | 10 |
| `rx_chamado_juntar` e `rx_chamado_registrar` (cópia, com o `p_equipe`) | O detalhe novo no mesmo pedido (DEC-307): junta o motivo novo ao chamado aberto da conversa em que a equipe já foi avisada, avisado ou atualizado nas últimas 12 horas, sem outro aviso (nunca a urgência, nunca no ambiente de teste); o registrar junta o motivo (antes, trocava) e marca `equipe_avisada` e `avisado_em`; as duas seguram a conversa (`pg_advisory_xact_lock`); a `rx_chamados_painel` (cópia) conta as 48 horas da última atualização | 146 | 10, 24 |
| `rx_lembrete_falhou` | Lembrete que o Chatwoot recusou: conta a tentativa; na 3ª, dá como tratado e avisa 1 vez por dia por clínica (DEC-123) | 054 | 11 |
| `rx_cadastro_campos_contrato` | A lista única do que é do contrato (go-live, prazos, avisos, cancelamento, suspensão, cobrança), zerada ao apagar e ao reaproveitar a linha (DEC-121) | 053 | 20, 25, 31 |
| `rx_contrato_parado_encerrar` | Contratado sem go-live que não pagou: encerra no dia 30, como o "sem go-live" da exclusão (DEC-121) | 053 | 25 |
| `rx_agenda_ligar_reserva` | Liga à reserva do Reservio a consulta igual (início e telefone) que ainda não tem código (DEC-116) | 051 | 12 |
| ~~`rx_planilha_atualizar`, `rx_planilha_inserir`~~ | As antigas, aposentadas: saíram no `sql/104` (pente fino da camada 8) | historico/11 (saíram no 104) | — |
| `rx_aplicar_sql` | Roda um arquivo de `sql/` uma vez, se o token vale | `instalacao/` | 00 |
| `pascoa` | Data da Páscoa de um ano | historico/10 | `feriado_nome`; 24 |
| `feriado_nome` | Nome do feriado em que a clínica não atende naquele dia | historico/10 | 10, 14 |
| `rx_tel_chave` | Telefone em DDD + 8 finais | 007 | 10, 11, 12, 14, 24, 26 e várias funções |
| `rx_novo_paciente_id` | Sorteia um código `P-xxxxx` livre | 007 | 10, 24; funções de paciente |
| `rx_json_seguro` | Lê texto como JSON sem dar erro | 017 | 10 |
| `rx_modo_medicos` | O modo médicos está valendo? (desde o 029, pela `rx_recursos`) | 012 (+ 029) | 10, 11, 13, 24 |
| `rx_medico_agenda` | A IA pode marcar com este médico? | 012 | 10, 11, 24 |
| `rx_na_grade` | O horário cabe na grade (da clínica ou do médico)? | 012 | 10, 24 |
| `rx_ocupado` | Já existe consulta nesse horário? | 012 | 10, 11, 24, o gatilho abaixo |
| `rx_agenda_travar`, `rx_agenda_horario_conferir` | A fila das gravações da agenda de uma clínica, e o gatilho de `agendamentos` que confere o horário de novo na hora de gravar: o segundo no mesmo instante não entra (a assistente sempre; a equipe, sem o encaixe; nunca a consulta do Reservio). O que já existe não é conferido (DEC-567) | 321 | gatilho; `rx_agenda_remarcar`, `rx_agenda_importar`, `rx_agenda_cancelamento_desfazer` |
| `rx_link_https` | Link aceito (https, sem espaço nem aspas, até 500 letras) ou vazio | 037 | `rx_pagamento_link` |
| `rx_pagamento_link` | O link de pagamento da consulta (geral, do tipo ou nenhum), pela regra da DEC-091 | 037 | 11; `rx_pagamento_a_enviar` |
| `rx_pagamento_a_enviar` | Consultas que a IA marcou na conversa e que recebem o link agora (herda o "paga" na remarcação antes) | 037 | 10 |
| `rx_pagamento_herdar` | Remarcação pela IA: a consulta nova herda o "paga" (só com um candidato de cada lado) | 037 | `rx_pagamento_a_enviar` |
| `rx_agenda_pago` | Marca e desmarca a consulta como paga | 037 | 24 (`agenda_pago`); `rx_pagamento_asaas_confirmar` |
| `rx_agenda_importar`, `rx_agenda_importacao_desfazer`, `rx_agenda_importacoes` | Importação da agenda (DEC-093): prévia e gravação de até 500 linhas, desfazer em 7 dias, lista. Desde o `sql/174` (DEC-328), o sistema `ics`: a linha sem telefone entra sem paciente e com o lembrete desligado; desde o `sql/175` (DEC-329), de qualquer sistema, também da planilha | 039 (+ 174, 175) | 24 |
| `rx_agenda_telefone_completo` (gatilho `agendamentos_telefone_completo`) | A consulta importada sem telefone que ganha um telefone com DDD passa a receber o lembrete (`lembrete_desligado` = false), se a importação dela foi feita com "Mandar lembrete" (`importacoes_agenda.lembretes`; DEC-329) | 175 | `agendamentos` (antes de mudar o telefone) |
| `rx_pagamento_dados` | O que vale para o pagamento da consulta: `{modo: asaas \| fixo, link, valor}` (DEC-092); a `rx_pagamento_link` passa a ler dela | 038 | `rx_pagamento_link`, `rx_pagamento_a_enviar`, funções do 32 |
| `rx_pagamento_equipe`, `rx_pagamento_mensagem`, `rx_pagamento_equipe_marcar` | Link de pagamento pedido pela equipe (DEC-099): se pode mandar agora (pela `rx_pagamento_dados`, com o motivo quando não pode) e a reserva do envio num UPDATE só (`pagamento_link_reservado_em`; o segundo pedido recebe "já está sendo enviado", reserva com mais de 2 minutos vale de novo; o não aceito pelo WhatsApp limpa a reserva), o texto fixo igual ao do 10 e onde mandar; depois do envio, marca `pagamento_link_enviado_em` só com o aceite do Chatwoot, guarda a conversa e conta 1 enviada em `uso_mensagens` | 044 | 24 (`agenda_criar` com `enviar_link`, `agenda_pagamento_enviar`) |
| `rx_valor_dinheiro` | "350", "350,00" ou "350.00" para número, sem dar erro | 038 | `rx_pagamento_dados` |
| `rx_pagamento_asaas_painel`, `rx_pagamento_asaas_situacao`, `rx_pagamento_asaas_conectar`, `rx_pagamento_asaas_desconectar`, `rx_pagamento_asaas_ambiente` | Painel do Asaas da clínica: achar pelo token, situação (sem a chave), conectar (chave cifrada + aceite), desconectar | 038 | 32 |
| `rx_pagamento_asaas_preparar`, `rx_pagamento_asaas_links`, `rx_pagamento_asaas_erro` | Links das consultas pedidos pelo 10: confere o modo e o valor no banco, grava os links, guarda o erro do Asaas | 038 | 32 |
| `rx_pagamento_asaas_aviso`, `rx_pagamento_asaas_confirmar` | Aviso do Asaas: confere o token (não grava nada) e, depois de reler o pagamento, marca paga, valor diferente, duplicado ou estorno (o estorno só desmarca a consulta quando nenhum outro link dela continua pago ou duplicado, `sql/088`) | 038 (+ 053, 088) | 32 |
| `rx_pagamento_asaas_rotina`, `rx_pagamento_asaas_desativados` | Rotina de 15 minutos: links a desativar e a criar antes do lembrete; desde o `sql/293` (DEC-515), a leitura semanal que confere a chave, uma clínica por rodada | 038, 053, 293 | 32 |
| `rx_pagamento_asaas_chave` | O resultado da chave (`ok` ou `recusada`): a primeira recusa guarda o aviso da Central e, à clínica no ar com o link ligado, o e-mail (`emails_saida`, tipo `chave_asaas`); a resposta de uma chave já trocada não conta; a chave que volta a valer limpa a marca (DEC-515) | 293 | 32 |
| `rx_aceite_documento_imutavel` | Gatilho que impede mudar ou apagar `aceites_documentos` | 038 | gatilho |
| `rx_api_chave_criar`, `rx_api_chave_revogar` | Cria e revoga chave da API | 019 (+ 029: `rx_plano_enterprise`) | equipe no terminal do Postgres; Central |
| `rx_api_autorizar` | Confere a chave, o plano e os limites e registra o uso | 019 (+ 029: `rx_plano_enterprise`) | 26 |
| `rx_hmac_sha256` | Assinatura HMAC-SHA256 sem extensão | 021 | 27 |
| `rx_aviso_destino_definir`, `rx_aviso_destino_desligar` | Liga e desliga o destino dos avisos | 021 | equipe no terminal do Postgres; Central |
| `rx_aviso_ligado` | A clínica pode receber avisos agora? | 021 (+ 029: `rx_plano_enterprise`) | 27; `rx_aviso_registrar`; gatilho |
| `rx_aviso_registrar` | Põe um aviso na fila, nunca dá erro | 021 | 10, 28; `rx_paciente_juntar`, `rx_paciente_excluir` |
| `rx_aviso_iso`, `rx_aviso_consulta` | Data no fuso da clínica e dados mínimos da consulta para o aviso | 021 | gatilho; `rx_api_mensagem` |
| `rx_aviso_agenda` | Função do gatilho de `agendamentos` (desde o 039, ignora a consulta que entra por importação) | 021 (+ 039) | gatilhos `rx_aviso_agenda_insert` e `rx_aviso_agenda_update` |
| `rx_reservar_envio`, `rx_marcar_envio` | Intervalo mínimo entre mensagens que a clínica inicia | 022 | 14, 28 |
| `rx_nao_contatar` | O telefone pediu SAIR? | 022 | 28; `rx_api_mensagem` |
| `rx_api_mensagem` | Pede e consulta mensagem pela API (limite, SAIR, repetição) | 022 (+ 029: `envio_limite_dia`) | 26 |
| `rx_paciente_achar_criar` | Acha ou cria o paciente pela clínica + telefone + nome | 023, refeita no 026 | 12 |
| `rx_texto_busca` | Nome sem acento, minúsculas e espaços simples | 026 | funções de paciente |
| `rx_data_segura` | Lê `AAAA-MM-DD` sem dar erro | 026 | funções de paciente |
| `rx_tel_conversou_em` | Quando o telefone conversou com a clínica pela primeira vez | 026 | 24; funções de paciente |
| `rx_marcar_conversou` | Marca `conversou_em` em quem mandou mensagem | 026 | 10 |
| `rx_paciente_importar` | Importa até 500 linhas (prévia ou gravação) | 026 | `rx_paciente_painel` |
| `rx_importacao_desfazer` | Desfaz uma importação em até 7 dias | 026 | `rx_paciente_painel` |
| `rx_paciente_juntar` | Junta dois pacientes | 026 | `rx_paciente_painel` |
| `rx_paciente_excluir` | Exclui o paciente e anonimiza as consultas passadas; desde o `sql/069`, apaga também os chamados de "Precisa de você" do telefone dele; desde o `sql/318` (DEC-548), a mensagem dele que esperava na fila da API vira `recusada`; desde o `sql/327`, os avisos de remarcação das consultas dele (DEC-555) | 026, 069, 289, 318, 327 | `rx_paciente_painel` |
| `rx_paciente_painel` | Todas as ações de Pacientes, no painel | 026 | 24 (também pelo 13, `ver_paciente`) |
| `rx_clinica_apagar` | Apaga todos os dados da clínica, menos o `cadastro` e a `faq` (e as provas de aceite) | 026 (+ 289: anota a clínica na `clinicas_exclusoes`, DEC-511; + 038: chave e links do Asaas da clínica; + 039: importações da agenda; + 207: a `central_config.cobranca_teste_cliente` volta a vazio quando aponta para a clínica apagada, DEC-391; + 327: os avisos de remarcação, DEC-555) | 25, 31 |
| `rx_central` | Todas as ações da Central que não mandam código (código digitado, senha nova, chaves num toque, telas, edições com o nível de confirmação conferido, sair) | 027 (+ 028, 029, 030) | 04 |
| `rx_central_preparar`, `rx_central_envio` | Entrar (e-mail + senha) e "Esqueci a senha": bloqueio, limites, sorteio do código; depois do e-mail do código (DEC-186), devolve o desafio ou cancela o código | 027 (+ 028) | 04 |
| `rx_central_novo_codigo`, `rx_central_codigo_conferir`, `rx_central_senha_limite` | Sorteia e confere o código de 6 dígitos; limites de "Esqueci a senha" | 028 | funções da Central |
| `rx_central_tela_*` | Uma por tela (início, clientes, ficha, dinheiro, uso, sistema, avisos, funil, sessões, funil completo, registro, chaves da API, agregados) | 027 (ficha + 029) | `rx_central` |
| `rx_central_editar` | Edições da fase 3 (limites, onboarding, chaves da API, avisos de eventos, desfazer) | 027 | `rx_central` |
| `rx_central_aviso_gravar`, `rx_central_falha_registrar`, `rx_central_pedido_gravar` | Gravações do 02, do 01 e do 41 | 027 (a do 01, 189) | 02, 01, 41 |
| `rx_central_whatsapp_gravar` | Coleta (a `rx_central_whatsapp_gravar` de novo no 120, com o motivo) | 027, 120 | 05 |
| `rx_central_limpar` | Prazos da Central (de 056 a 101, também chamava a `rx_demonstracao_limpar`; sem ela desde o `sql/102`, DEC-214) | 027 (+ 028, 029, 041, 048, 056, 102) | 03 |
| `rx_central_reiniciar` | Desbloqueio de emergência (apaga a senha; "Criar senha" de novo pelo código no e-mail de cadastro) | 027 (+ 028) | só um SQL novo num PR |
| `rx_plano` | O plano pela regra única (DEC-102, #75): `essencial`, `gestao` ou `enterprise`; vazio ou desconhecido = `essencial` | 046 | `rx_plano_essencial`, `rx_plano_enterprise`, `rx_recursos`, `rx_preco_oficial`; 24 e 30 |
| `rx_plano_essencial`, `rx_plano_enterprise` | É Essencial / Enterprise? Desde o `sql/046`, pela `rx_plano` (antes, plano vazio contava como Gestão) | 029, 046 | `rx_recursos`; funções da API e dos avisos; 28 |
| `rx_cadastro_plano_desce` | Gatilho do `cadastro`: desceu para o Essencial, os botões do Gestão ficam vazios (menos os de recurso liberado; DEC-102) | 046 | — (gatilho) |
| `rx_recursos`, `rx_recursos_liberaveis` | Quais recursos valem para a clínica (plano + liberações) e quais podem ser liberados (DEC-063). A `rx_recursos_cliente` (pelo código da clínica), sem uso, saiu no `sql/104`. Desde o `sql/173` (DEC-326): `assistente_painel` (sempre verdadeiro) e `assistente_limite_dia` (20 no Essencial e no teste, 60 nos outros) | 029, 068, 173 | 10, 11, 13, 14, 24; `rx_modo_medicos`; Central |
| `rx_assistente_ajuste_foto`, `rx_assistente_ajuste_gravada`, `rx_assistente_ajuste_desfazer`, `rx_assistente_ajuste_desfaziveis`, `rx_assistente_quando` | O "Desfazer" do assistente de gestão (DEC-326): o retrato só do que a ação mexe; o aviso do 13 de que o 24 gravou (o retrato de depois), desfez ou não gravou o desfazer (o pedido sai); o pedido que volta o ajuste (da clínica pelo painel, a última pelo WhatsApp; uma vez, 24 horas, só se ninguém mudou depois, sem outro pedido em 2 minutos; guarda quem pediu); a lista do que ainda dá para desfazer; a hora no fuso da clínica | 173 | 13 |
| `rx_assistente_propostas_limpar` | Apaga as propostas do assistente 2 dias depois da criação (DEC-326) | 173 | 03 (todo dia), `rx_assistente_ajuste_propor` |
| `rx_token_28` | Sorteia o token de 28 caracteres do link de conexão (`gen_random_bytes`) | 029 | `rx_conexao_pedir`, `rx_central_cliente` |
| `rx_conexao_prazo` (gatilho do `cadastro`), `rx_conexao_achar`, `rx_conexao_pedir` | Link de conexão com prazo (DEC-094): token novo = 7 dias antes do go-live ou 4 horas depois; acha a clínica pelo token da conexão (com o prazo) ou pela sessão do painel (a assinatura só com o token saiu no `sql/101`, DEC-213); pede um link novo (desde o `sql/042`, só antes do go-live, DEC-097) | 040, 042 | gatilho; 23; 24 |
| `rx_painel`, `rx_painel_preparar`, `rx_painel_envio`, `rx_painel_token`, `rx_painel_sessao_cliente`, `rx_painel_dono`, `rx_painel_codigo_conferir`, `rx_painel_codigo_limite`, `rx_painel_rede_conhecida`, `rx_painel_novo_codigo`, `rx_painel_abrir_sessao`, `rx_painel_lembrar`, `rx_painel_errou`, `rx_painel_bloqueado_ate`, `rx_painel_conta_presa`, `rx_painel_email`, `rx_painel_limpar` e apoio | Entrada do painel com e-mail, senha e código (DEC-097): entrar, criar e trocar a senha com o aceite dos Termos v5 (a primeira troca o token do painel), aparelho lembrado com folga de 24 horas, limites e bloqueio por IP; `rx_painel_token` dá aos workflows do painel a chave interna da clínica (`chave_interna`) pela sessão (o link antigo saiu no `sql/100`; o comentário com o nome novo da coluna no `sql/204`, DEC-384) | 042 | 29; 12, 13, 23, 24, 32 (`rx_painel_token`); 03 (`rx_painel_limpar`) |
| `rx_termos_vigente`, `rx_termos_vigente_clinica`, `rx_painel_termos`, `rx_termos_atual`, `rx_termos_aceitou`, `rx_termos_ultima_aceita`, `rx_termos_com_conta`, `rx_termos_email_valido`, `rx_termos_num`, `rx_termos_data_texto` | Os Termos sem chave (DEC-290, `sql/142`; antes, a chave de cada versão na Central, DEC-150 a DEC-286): a versão atual é a de publicação mais nova da `termos_versoes`. A `rx_termos_vigente` (o mesmo formato de antes) dá ao contrato novo só a atual (`aceitas_contrato` e `aceitas`; as outras em `recusadas_contrato`). A `rx_termos_vigente_clinica` é a regra de uma clínica: a atual vale se ela aceitou ou depois do `vale_em` do aviso dela (o envio mais 30 dias; a partir do dia seguinte); o `aceitas` dela (a senha nova do painel na `rx_painel` e o conectar do 32) é a que ela aceitou e as mais novas durante os 30 dias e, depois ou numa conta sem aceite, só a atual. A `rx_painel_termos` (o `termos_estado` do painel) usa a regra da clínica: pendente desde a publicação (sem data até o aviso; depois, com a data dele) e o aceite tácito depois do `vale_em` (DEC-113). A `rx_termos_com_conta` (Q-TSC-2): uma versão aceita, não interna e numa situação de contrato; o e-mail é a `rx_termos_email_valido`. As datas de troca antigas (`estado_workflows`, `termos`, `v7_ligada_em` a `v12_ligada_em`) ficam só como registro | 050, 063, 083, 105, 115, 132, 139, 142 | 20, 29, 32 |
| `rx_termos_avisos_reservar`, `rx_termos_aviso_gravar`, `rx_termos_aviso_manual` | O aviso de 30 dias (DEC-290). O automático está desligado (`termos_aviso_automatico` em NAO, DEC-501): a reserva não devolve nem grava nada. Ligado: das 8h às 20h, uma rodada por vez (`pg_try_advisory_xact_lock`), até 40 clínicas com conta e e-mail por rodada, ainda sem aviso nem aceite da atual, com o e-mail pronto (a moldura da P12), a data de cada uma (que entra na chave de idempotência do Resend, a mesma em toda nova tentativa do dia), reservadas por 30 minutos (só a linha que mudou volta); a clínica com conta sem e-mail válido vira um aviso ao Jean, uma vez por versão; o envio só conta com o id do Resend (sem ele, a tentativa, o motivo e, na terceira, o aviso à equipe). A `rx_termos_aviso_manual(versão, dia, clínicas)` registra um aviso mandado à mão, só para a lista (só por SQL, Q-TSC-1): hoje, é o único jeito de os 30 dias contarem | 142 (+ 168, 284) | 25; SQL |
| `rx_central_lembrar`, `rx_central_retomar`, `rx_central_aparelhos_lista`, `rx_central_aparelhos_desativar`, `rx_central_senha_recente` | Aparelho lembrado da Central (DEC-109): lembrar depois da senha + código, entrar pela lembrança (gira a cada uso, folga, cópia, prazos), lista e esquecer, senha das últimas 12 horas para o nível 3 | 048 (as três últimas copiadas do 041) | 04 (pela `rx_central`) |
| ~~`rx_central_faceid_desafio`, `rx_central_faceid_gastar`, `rx_central_aparelho_chave`, `rx_central_faceid_rp`, `rx_central_faceid_falta`~~ | Face ID da Central (DEC-095): sem uso desde o `sql/048` (DEC-109); saíram no `sql/104` (pente fino da camada 8) | 041 (saíram no 104) | — |
| `rx_html`, `rx_valor_txt` | Texto seguro para e-mail e valor em reais | 029 | funções da Central |
| `rx_preco_oficial`, `rx_taxa_implantacao`, `rx_precos` | Os preços oficiais, lidos da tabela `precos` (#79): um valor, a taxa de implantação e tudo junto | 029, 046 | 20 e 24 (`rx_precos`), Central |
| `rx_asaas_id_ok`, `rx_asaas_pedido_criar`, `rx_asaas_pedidos_pegar`, `rx_asaas_pedido_resultado`, `rx_asaas_foto_gravar` | Fila de pedidos ao Asaas e foto diária (DEC-064) | 029 | 04 (pedido), 31 |
| `rx_aceite_imutavel` | Gatilho que impede mudar ou apagar `aceites_registro` | 029 | gatilho |
| `rx_central_niveis`, `rx_central_nivel`, `rx_central_conferir_nivel` | Níveis de confirmação da Central (DEC-066): a tabela de níveis, o nível de uma ação e a conferência (Confirmar ou nome da clínica) | 030 | `rx_central` |
| `rx_central_cliente`, `rx_central_campos`, `rx_central_validar`, `rx_central_limite_campo`, `rx_central_pode_limitar`, `rx_central_mascara`, `rx_central_email`, `rx_central_linha_tempo`, `rx_central_ficha_completa`, `rx_central_ficha_sensivel`, `rx_central_desfaziveis` | Aba Clientes da Central (fase 4): edições, validação (as mesmas regras do 24), ficha completa e sensível, e-mail à clínica. A `rx_central_limite_campo` tem a versão valendo no `sql/106` (DEC-220: `numeros_sem_ia` com 3000) | 029, 106 | `rx_central` |
| `rx_email_moldura`, `rx_email_visual` | A moldura dos e-mails do banco no visual da P12 (600 px, Arial, fundo branco, logo em PNG) e a troca das cores e do botão (vira tabela), sem mudar o texto (DEC-156, entrega 5). A `rx_central_email` e a `rx_painel_email` usam a moldura desde o `sql/064` | 064 | 04, 29 |
| ~~`rx_teste_aberto`, `rx_teste_fechar`~~ | Saíram no `sql/215` (DEC-398): fechavam o teste aberto de antes da DEC-352 (o `inbox_id` voltava à caixa do WhatsApp); em 15/12/2026 nenhuma clínica tinha o teste aberto | 193, 215 | ninguém |
| `rx_central_dia`, `rx_central_valor`, `rx_central_nome` e outras de apoio | Data em dois formatos (#86), valor em reais, nome da clínica, sorteio, resumo, bloqueio, sessão | 027 | funções da Central |


**Gatilhos** (os 3 da prospecção saíram no `sql/112`, DEC-224): `aceites_documentos_imutavel` (o aceite dos documentos não muda nem sai); `cadastro_conexao_prazo` (`rx_conexao_prazo`: o prazo do link de conexão); `rx_cadastro_plano_desce` (plano que desce desliga os botões do Gestão, DEC-102); `cadastro_pausa_limpar` (`rx_cadastro_pausa_limpar`); `rx_aceite_imutavel` (antes de mudar ou apagar em `aceites_registro`: recusa sempre); `rx_aviso_agenda_insert` (depois de inserir em `agendamentos`) e `rx_aviso_agenda_update` (depois de mudar
`status`, `inicio`, `fim`, `medico_id` ou `tipo_consulta_id`). Só registram algo para clínica com destino de avisos
ligado; qualquer erro dentro deles vira só um aviso no log, e a consulta é gravada mesmo assim.

### Gatilhos e auxiliares das funções acima

Ninguém as chama de um workflow: rodam sozinhas (gatilho) ou dentro de outra função. O `verificar.mjs` avisa quando uma função
nova fica fora do mapa.

| Função | O que faz | SQL | Quem usa |
|---|---|---|---|
| `rx_assistente_conexao` | O WhatsApp caiu: a clínica no ar para; voltou: só a parada da desconexão volta (DEC-331) | 177 (+ 195) | `rx_assistente_conexao_lote` (23) |
| `rx_assistente_pode_voltar` | Se a reconexão religa a assistente: só a parada da desconexão, com a clínica no ar (DEC-331) | 177 (+ 180, 203, 209) | `rx_assistente_conexao`, `rx_central_cliente`, `rx_espera_guardar`, `rx_painel_pausa` |
| `rx_aviso_email_marcas` | Separa o remetente e as marcas do assunto e da mensagem no aviso de e-mail recebido (DEC-406) | 223 | `rx_central_aviso_chegou` |
| `rx_aviso_tipos` | A lista única dos tipos de aviso, com a rota e o que decidir (DEC-520) | 298 | as de baixo, `verificar.mjs` |
| `rx_aviso_tipo_base` | O motivo novo da assistente calada vale como `calada` | 298 | as de baixo |
| `rx_aviso_rota` | A rota de um tipo: agora, emergencia, guardar ou tecnico | 298 | `rx_aviso_pede_acao`, `rx_aviso_do_02` |
| `rx_aviso_do_02` | Grava o aviso e diz se toca o aparelho e se manda o e-mail | 298 (+ 302) | 02 |
| `rx_aviso_chave` | O que faz de dois avisos o mesmo em 24 horas: o tipo, a clínica e, na urgência, a conversa; na falha, o workflow e o tipo do erro | 298 | `rx_aviso_sair`, `rx_aviso_do_02` |
| `rx_aviso_do_02_saiu` | Com o e-mail confirmado (ou o sinal aceito, no aviso sem e-mail), o mesmo aviso não chama de novo em 24 horas | 298 | 02 |
| `rx_aviso_sair` | Depois de gravar: o "agora" à Maria (menos o de evento próprio, que fica com o 02), a emergência à fila do e-mail, uma vez em 24 horas | 298 (+ 302, 303) | gatilho em `central_avisos` |
| `rx_maria_recebe`, `rx_aviso_pela_maria` | Se a Maria está configurada; e se a chave `aviso_negocio` está ligada | 298 | `rx_aviso_sair`, `rx_aviso_do_02`, `rx_lead_email_cota`, `rx_emergencia_lote` |
| `rx_emergencia_lote`, `rx_emergencia_mandado` | O e-mail de emergência, num só, e a confirmação do Resend | 298 (a do lote, + 303) | 01 |
| `rx_central_aviso_chegou` | Antes de gravar um aviso da Central: fecha o par aberto, junta o repetido e deixa lido o que não pede o Jean (DEC-404, DEC-406, DEC-520) | 220 (+ 223, 298) | gatilho em `central_avisos` |
| `rx_cadastro_golive_limpar` | Com o go-live feito, tira a marca do go-live parado (DEC-315) | 162 | gatilho em `cadastro` |
| `rx_cadastro_numero_reservado` | Não deixa um número reservado virar o WhatsApp de uma clínica (DEC-314) | 161 | gatilho em `cadastro` |
| `rx_central_lead_repetido` | Diz à ficha se o lead sem aceite repete uma conta que já existe (DEC-422) | 232 | `rx_central_tela_cliente` |
| `rx_central_tela_inicio_ind`, `rx_conta_pagar_ind`, `rx_conta_pedir_ind` | A versão de antes da indicação, com outro nome; a função sem o `_ind` parte dela | 147, 149 (a do pagar, + 219) | `rx_central_tela_inicio`, `rx_conta_pagar`, `rx_conta_pedir` |
| `rx_indicacao_codigo_gatilho`, `rx_indicacao_codigo_sortear` | Dá o código de indicação à clínica que passa a poder indicar, e sorteia o código (DEC-297) | 147 | gatilho em `cadastro` |
| `rx_indicacao_valor_gatilho` | A assinatura mudou de valor antes do primeiro pagamento: pede os 15% de novo (DEC-298) | 148 | gatilho em `cadastro` |
| `rx_indicacao_vale_gatilho` | A indicação passou a valer: pede os 15% ou dá o mês (DEC-298) | 148 (+ 303) | gatilho em `indicacoes` |
| `rx_indicacao_fora_gatilho` | O mês de uma clínica fora do programa não nasce (DEC-428) | 237 | gatilho em `indicacoes` |
| `rx_indicacao_email_gatilho` | O mês ganho cria o e-mail a quem indicou (DEC-454) | 255 | gatilho em `indicacoes` |
| `rx_indicacao_hoje`, `rx_indicacao_num` | A data de hoje em Brasília; um valor em reais escrito como texto, em número | 148 | as outras `rx_indicacao_*` |
| `rx_integracao_excluidas_limpar` | A integração apagada leva junto as reservas excluídas guardadas e as tarefas dela (DEC-313) | 160 | gatilho em `integracoes_agenda` |
| `rx_maria_gatilho_cadastro`, `rx_maria_gatilho_pedido`, `rx_maria_gatilho_conexao` | O lead, o aceite, o pedido de demonstração e a queda do WhatsApp da clínica viram avisos à Maria | 122 (a da conexão, 135) | gatilhos em `cadastro`, `pedidos_demonstracao` e `estado_workflows` |
| `rx_maria_saida_gatilho_bloqueado` | O aviso de um telefone bloqueado não entra na fila da Maria | 134 | gatilho em `maria_saida` |
| `rx_maria_telefone` | O telefone só com dígitos e o 55, para o aviso à Maria | 122 | `rx_maria_evento`, `rx_lead_chave` e outras |

## 10. Prazos de guarda e limpeza automática

| Dado | Quando sai | Quem apaga |
|---|---|---|
| Respostas da pré-consulta e o trecho "Pré-consulta:" do briefing | 90 dias depois da consulta | 03, todo dia às 3h13 |
| Registro de uso da API | 90 dias | 03 |
| Consumo da IA (`ia_uso`, só números) | 13 meses | 08 (`rx_ia_uso_registrar`, uma vez por dia) |
| Registro dos avisos de relacionamento | 400 dias | 03 |
| Fila de avisos de eventos / avisos do receptor de teste | 30 dias / 7 dias | 03 |
| Pedidos de mensagem pela API | 90 dias (o texto sai assim que o pedido termina, no 28) | 03 e 28 |
| Avisos de remarcação ao paciente (`remarcacao_avisos`) | o texto sai quando o aviso termina (o que ficou parado mais de 10 minutos, na próxima remarcação com aviso da clínica); a linha, quando os dados da clínica são apagados ou o paciente é excluído (`sql/327`, DEC-555) | 24, 25 e 31 |
| Mini teste do site | 90 dias | 40, a cada teste novo; e o 03 todo dia (`rx_limpeza_prazos`, desde o `sql/062`: o que sobrava quando ninguém testava) |
| IA da Central: a conversa de uma pergunta / as propostas | no fim da pergunta (ou 10 minutos) / 12 meses (abertas vencem em 30 minutos) | 06 e 04 (`rx_central_ia`) |
| Entrada do painel: registro / códigos / sessões e aparelhos / pessoas | 12 meses / 1 dia depois de vencer / 30 dias depois do fim / quando a clínica tem os dados apagados | 03 e 29 (`rx_painel_limpar`) |
| Códigos de uso único entre os workflows (`painel_codigos`) | 1 dia depois de vencer (valem 3 minutos) | a cada código novo (`rx_painel_codigo_criar`) |
| Códigos de criar a conta (`conta_codigos`, DEC-280) | 90 dias depois de criados (valem 15 minutos) | a cada pedido de código (`rx_conta_limpar`, no `conta_pedir` do 20) |
| O registro das consultas do estado pela Maria (`maria_estado_registro`, sem a resposta, DEC-410) | 90 dias | 03 (`rx_limpeza_prazos`, `sql/225`) |
| Os marcos do cadastro (`cadastro_marcos`) | 25 meses | a cada conta nova (o gatilho `rx_cadastro_marcos`, `sql/155`) |
| Pedidos de exclusão da conta (prova) | sem confirmação: 12 meses; confirmados: 5 anos depois do fim do contrato (DEC-114) | 03 e 29 (`rx_painel_limpar`) |
| Central: aparelhos lembrados (só o SHA-256 da lembrança) | 30 dias depois de vencer ou ser esquecido | 03 (`rx_central_limpar`) |
| Central: aparelhos com Face ID (sem uso desde o `sql/048`) | 30 dias depois de desativado | 03 (`rx_central_limpar`) |
| Os dados pessoais do `cadastro` (nome, CPF ou CNPJ, razão social, telefones, e-mail, endereços, representante, responsável técnico; lista na `rx_cadastro_campos_pessoais`) | 5 anos depois do fim do contrato ou do teste (`expurgo_em` − 15 dias); antes, a cópia fixa do aceite em `aceites_registro`, se faltar (DEC-168, #190) | 03 (`rx_limpeza_prazos` → `rx_cadastro_cinco_anos`, `sql/065`) |
| Todos os dados de uma clínica (menos `cadastro` e `faq`) | Teste encerrado há 15 dias, cadastro parado 30 dias sem conectar, ou 15 dias depois do fim do contrato | 25 e 31 (`rx_clinica_apagar`), depois de um aviso na Central (Avisos) |
| Contatos da clínica no Chatwoot | Junto com os dados da clínica (menos os protegidos, DEC-149) | 25 e 31 |
| Um paciente | A pedido, no painel (Pacientes › (o paciente), Excluir) | 24 (`rx_paciente_excluir`) |
| Central: registro de acessos e edições | 12 meses | 03 (`rx_central_limpar`) |
| Central: avisos (com o texto, DEC-179) e falhas (sem a mensagem) | 90 dias | 03 |
| Pedidos de demonstração | 180 dias (Política v9, seção 8) | 03 |
| As marcas dos leads (`leads_marcas`) | 12 meses, ou antes quando o pedido, o teste e o cadastro da pessoa já saíram | 03 (`rx_leads_marcas_limpar`, pela `rx_limpeza_prazos`, `sql/124`) |
| O pedido do chat da Maria (`chat_pedidos`) | a dúvida e o nome quando a Maria recebe (na hora, pela `rx_maria_saida_resultado`) ou, na reserva, 30 dias depois; a linha, com o telefone e a base legal (nos pedidos de antes, a prova da caixa), 6 meses depois (Política v28, Q-CM-4; v31, DEC-291) | 44 (a entrega) e 03 (`rx_limpeza_prazos`, `sql/125`) |
| Quem saiu da Maria (`maria_bloqueados`) | para sempre: só o código e o código do telefone (pseudonimizado com o segredo do banco), para a RXSync nunca mais mandar avisos dela à Maria (Política v29, seção 5) | — (`sql/134`, DEC-278) |
| Avisos recebidos da Maria (`maria_saiu_recebidos`) | 90 dias | 46 (`rx_maria_pessoa_saiu`, `sql/134`) |
| Avisos à Maria (`maria_saida`) | o corpo (nome, telefone, e-mail), assim que entregue, recusado ou desistido (até 7 dias); a linha, 30 dias depois, menos a do aviso entregue que conta no limite da clínica parada (sem dado pessoal), que sai com os dados da clínica (`sql/254`, DEC-452) | 44 (`rx_maria_saida_lote`, `sql/122`) |
| Cadastro iniciado e não concluído ("Lead sem aceite", fora as internas): os dados pessoais e o aceite do WhatsApp | 12 meses depois da última mudança (`atualizado_em`; Política v47, DEC-539); a linha sem data de mudança fica | 03 (`rx_limpeza_prazos` → `rx_cadastro_parado_doze_meses`, `sql/121`, DEC-259) |
| Correções da agenda pelo Reservio (`integracao_correcoes`, só códigos, DEC-311) | 90 dias, e junto com a consulta (a exclusão do paciente ou a da clínica) | 12 (`rx_reservio_conferencia_aplicar`); a consulta apagada leva junto |
| Reservas de consultas canceladas e excluídas (`integracao_reservas_excluidas`, DEC-313) | até a reserva voltar cancelada do Reservio, ou com a integração apagada; a sem código (com a chave do telefone) 2 dias depois do horário, a com código (só códigos e horários) 2 dias depois do horário e 400 dias depois da exclusão (DEC-320) | 12; 03 (`rx_limpeza_prazos` → `rx_integracao_limpar`, `sql/167`) |
| O nome do paciente na tarefa do Reservio sem a consulta (`integracao_pendencias.nome_paciente`, DEC-320) | 1 dia depois de a tarefa ser resolvida (a aberta com o horário passado há mais de 30 dias é resolvida pelo sistema); a tarefa, 30 dias depois | 03 (`rx_integracao_limpar`, `sql/167`) |
| Chamados de "Precisa de você" (`atendimento_chamados`) | 30 dias, e na hora em que a clínica fica com os dados apagados; os do paciente, na exclusão a pedido dele (`sql/069`) | 03 (`rx_limpeza_prazos`, `sql/067`) |
| O que entrou e saiu da receita mensal (`receita_movimentos`) | 25 meses, menos a última linha de cada clínica | 03 (`rx_crm_limpar`) |
| Pedidos da Central ao Asaas | 12 meses | 03 |
| Foto do Asaas e liberações de recurso | quando a clínica fica com os dados apagados | 03 |
| Sem limpeza automática | `uso_mensagens`, `documentos_recebidos` (enquanto durar o contrato), `avisos_internos_dia`, `deploy_sql`, `aceites_registro` e `combinados_comerciais` (prova do contrato) | — |

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]. As listas do que já saiu (o histórico) não levam rótulo.

1. **[risco aceito, DEC-105]** **Quase nada tem chave estrangeira.** `cliente_id`, `paciente_id`, `medico_id` em `agendamentos` e na fila,
   `chave_id` em `api_uso` e todas as ligações com o `cadastro` são só pelo valor. Dá para gravar um código que não
   existe; quem protege são os workflows e as funções. Fica assim por enquanto (DEC-105): pôr as chaves exige limpar os
   órfãos antes (anotado na #86).
2. **[risco aceito, DEC-140]** **Duas regras de nome de paciente.** O painel (Pacientes) compara nomes sem acento (`rx_texto_busca`); a IA (10), a agenda
   do painel (24) e o Reservio (`rx_paciente_achar_criar`) comparam com acento (`lower(btrim)`). O `sql/026` diz que é de
   propósito (decisão P5): "José" e "Jose" viram dois pacientes, e a clínica junta. Fica como regra que pode divergir.
3. **[risco aceito, DEC-140]** **A regra de feriado está em dois lugares.** O 24 (agenda › Feriados) refaz em SQL a mesma comparação do
   `feriado_nome` (data fixa ou Páscoa, ordem nacional › estadual › municipal › facultativo). Se uma mudar, a outra
   precisa acompanhar.
4. **[anotação]** **Intervalo entre mensagens da clínica: 90 s no mínimo** (DEC-140, `sql/060`). A `rx_reservar_envio` é o único lugar
   do mínimo (antes, 60 s); o 14 pede 90 s e o 28, de 90 a 180 s. O cabeçalho do `sql/022` ("1,5 a 3 minutos") fica como
   estava (arquivo aplicado não muda).
5. **[anotação]** **A FAQ não é apagada, só esvaziada.** No fim do teste ou do contrato, 25 e 31 deixam pergunta e resposta vazias e
   `ativo = 'NAO'`; as linhas ficam. E só as linhas com o marcador `onb-CLI-xxx-` são esvaziadas.
6. **[anotação]** **Tabelas sem workflow que leia ou grave:** `nichos` (ninguém grava) e `avisos_teste_recebidos` (ninguém lê). As seis que ninguém usava saíram no `sql/290` (DEC-513).
   As funções sem uso estão marcadas na seção 9 ("sem uso"); ficam no banco (DEC-015).
7. **[anotação]** **Datas em texto no `cadastro`** (DEC-045). Desde o `sql/047` (DEC-105), todas no formato `AAAA-MM-DD` (a
   `data_aceite` com a hora: `AAAA-MM-DD HH:MM:SS`, Brasília); quem lê a `data_aceite` (25, 30, `rx_central_dia`,
   `rx_cobrar_agora_pode`) ainda aceita o formato antigo `dd/mm/aaaa, hh:mm:ss`.
8. **[anotação]** **`BEGIN`/`COMMIT` no histórico.** O `sql/historico/10_feriados.sql` usa `BEGIN`/`COMMIT`, o que o `CLAUDE.md` pede
   para evitar (a pasta não roda pela publicação, e o `aplicar_sql.mjs` tira essas linhas soltas).
9. ~~**Só por um projeto Enterprise:** as tabelas e funções `demo_*`~~ Saíram no `sql/107` (DEC-221, #267), sem
    exportar os dados; a `rx_limpeza_prazos` não chama mais a `demo_limpar`.
10. **[anotação]** **Funções reescritas pelo `sql/029`.** `rx_modo_medicos` (depois de novo no `sql/047`, com o botão `func_medicos`), `rx_api_chave_criar`, `rx_api_autorizar`,
    `rx_aviso_destino_definir`, `rx_aviso_ligado`, `rx_api_mensagem`, `rx_central`, `rx_central_tela_cliente` e
    `rx_central_limpar` têm a versão valendo no `sql/029`, não no arquivo onde nasceram. Quem for mexer nelas parte do 029.
11. **[anotação]** **`rx_clinica_apagar` (última versão no `sql/047`, que guarda `pacientes_exclusoes`) não conhece as tabelas novas.** A foto do Asaas e as liberações de recurso saem pelo 03
    (`rx_central_limpar`) quando a clínica fica com os dados apagados, não na hora da exclusão (até 1 dia depois).
12. **[anotação]** **`rx_central` e os níveis copiados de novo a cada fase.** `rx_central`, `rx_central_niveis` e `rx_central_leituras`
    têm a versão valendo no `sql/102` (a saída das demonstrações, DEC-214), como a `rx_central_conferir_nivel`; a
    `rx_central_nivel`, no último SQL que a redefiniu. Quem for mexer nelas parte da versão mais nova (procure `CREATE OR REPLACE FUNCTION rx_central(` em
    `sql/`).


### A IA não respondeu o paciente (sql/283, DEC-493)

- Nova: a `rx_ia_sem_resposta`. Refeita: a `rx_chamados_painel` (a partir do 146). Quem for mexer nelas parte do 283.
- Sem tabela nova: a hora do último sinal de cada clínica fica em `estado_workflows` (`10_sem_resposta`, a chave é o
  `cliente_id`), até 24 horas. Nada do paciente nem da conversa.

### A leitura de foto e PDF no GPT-6 Luna (sql/244, DEC-435)

- Uma vez: os 4 preços `ia_preco_gpt-6-luna_*` na `central_config`; os do `gpt-4o-mini` ficam, para as linhas passadas da
  `ia_uso`.

### O áudio no GPT-Transcribe (sql/243, DEC-434)

- Uma vez: o preço `ia_preco_gpt-transcribe_minuto` na `central_config`; o do `whisper-1` fica, para as linhas passadas da
  `ia_uso`. Muda o comentário da `ia_uso.audio_segundos`.

### O segundo arquivo e a falha em série da leitura (sql/245, DEC-437)

- Refeita: a `rx_arquivo_para_equipe` (do 128). Nova: a `rx_leitura_vigiar`. Quem for mexer nelas parte do 245.
- Sem tabela nova: a conta fica em `estado_workflows` (`10_leitura`, chaves `audio` e `documento`, `{seguidas}`), e a marca
  do dia em `avisos_internos_dia` (`leitura_audio` e `leitura_documento`). Só números.

### A Política v41 (sql/230, DEC-418)

- Refeita: a `rx_politica_vigente` (a vigente é a v41, com a pergunta da assistente virtual de como a pessoa conheceu a
  RXSync; a v40 continua aceita). A fonte fica no servidor da Maria, não neste banco. Quem for mexer nela parte do 230.

### O teste ao vivo com a clínica de exemplo e a Política v42 (sql/265, DEC-475)

- Colunas novas: `mini_teste.nome` e `mini_teste.aceite_whatsapp_politica` (a versão da Política no aceite). A `mini_teste.clinica` fica vazia nos testes novos (a de exemplo mora no `config`), e a
  `especialidade` é a que a pessoa pediu na conversa (`nao_disse` até ela dizer).
- Refeitas: a `rx_mini_teste_criar` (do 121) e a `rx_mini_teste_reservar` (do 059), com o nome; a `rx_leads_fontes` (do 229),
  com o nome do lead; a `rx_maria_evento` (do 188), com o nome e sem a clínica de exemplo; a `rx_politica_vigente` (a v42, com
  a v41 ainda aceita); a `rx_central_tela_funil_completo` (do 109), com o nome da especialidade e "Não disse". Quem for mexer nelas parte do 265.

### A Maria pergunta o estado de uma clínica ou de um lead (sql/225, DEC-410)

- Nova: a tabela `maria_estado_registro` (90 dias, sem a resposta) e a chave `maria_estado` da `central_config` (vazia =
  desligada; só por SQL num PR; ligada pelo `sql/227`); o segredo `maria_estado_chave_sha256` na `config_segredos` (a chave de leitura da
  Maria, separada da de escrita `maria_saida_chave_sha256`), criado pela `rx_maria_estado_chave_nova()`.
- Novas: a `rx_maria_estado(tipo, ref)` (a leitura: `STABLE`, `SECURITY DEFINER`, sem `EXECUTE` para `PUBLIC`, a lista
  fixa de campos, sem paciente, contato nem valor) e a `rx_maria_estado_pedido(chave, corpo)` (a entrada do 49: a
  ligação, a chave, o corpo, o limite e o registro).
- Refeita: a `rx_limpeza_prazos` (o 03) tira o registro de mais de 90 dias (a troca de um trecho, como no `sql/218`).

### Quem é cliente e a etapa em código (sql/260, DEC-463)

- Novas: a `rx_clinica_ja_pagou(cadastro)` (teve uma mensalidade confirmada, no Asaas ou por Pix combinado), a
  `rx_relacao(cadastro)` (**a única regra de "cliente"**: já pagou, conta nos totais e o contrato vale; a tela e a Maria
  perguntam a ela) e a `rx_clinica_etapa_codigo(cadastro)` (a etapa em código fixo).
- Refeita: a `rx_maria_estado` (cópia do `sql/256`) responde também a `relacao` e o `etapa_codigo`; o resto não muda.

### Cliente desde quando, a receita e o estorno (sql/272, DEC-483 e DEC-484)

- Novas: a coluna `cadastro.cliente_desde` (o gatilho `cadastro_cliente_desde` grava, pela `rx_cliente_desde_gatilho`), a `mensalidades_pagas` (cada mensalidade que o 30
  confirma, com o `rx_mensalidade_paga`, e as estornadas, com o `rx_mensalidade_estornada`), a `receita_movimentos` (o que entrou e saiu,
  por clínica; grava a `rx_receita_movimentar`, às 23h50, pela `rx_crm_rodada` do 44 desde o `sql/288`, com ou sem as chaves do CRM) e as leituras `rx_receita_da_clinica`, `rx_receita_hoje` e `rx_receita_mes`.
- Refeitas: a `rx_clinica_ja_pagou` (lê a `cliente_desde`), a `rx_central_pagante` (**a única conta de quem entra na receita**), a
  `rx_central_foto_dia`, a `rx_central_tela_clientes` e a `rx_central_tela_cliente` (com a `relacao`). Quem for mexer parte do 272.

### O CRM dos leads (sql/273 a sql/275, DEC-485 e DEC-486)

- `sql/273`: as tabelas; a `rx_crm_pessoas` (**a única conta da etapa do lead**), a `rx_crm_plano`, a `rx_crm_peso`, o `rx_crm_retrato`, a
  `rx_crm_publicar` (a versão), a `rx_crm_avisar_maria` (o `crm.mudou`), a `rx_crm_sincronizar`, a `rx_crm_limpar`, a `rx_crm_rodada` e a `rx_crm_ligado`
  (alguma das duas chaves ligada).
- `sql/274`: a `rx_crm_receber` (o 42), a `rx_crm_agenda` (o 43), com a `rx_crm_campo_a_mais` e a `rx_crm_resposta`; a `rx_crm_esquecer`, com a
  `rx_crm_saiu_pela_maria` (o 46); a `rx_crm_no_estado`, com a `rx_crm_etapa_da_ref`; refeitas a
  `rx_maria_ref_telefone`, a `rx_maria_pessoa_saiu` e a `rx_maria_estado_pedido` (quem for mexer parte do 274).
- `sql/276`: um número por pessoa (o mesmo e-mail com outro número entra "junto de"), a `rx_crm_contas` e a `rx_crm_sem_fonte` (o prazo do pedido leva o lead
  e as anotações); refeitas a `rx_crm_pessoas`, a `rx_crm_sincronizar`, a `rx_crm_limpar`, a `rx_crm_esquecer`, a `rx_crm_saiu_pela_maria` e a
  `rx_maria_ref_telefone`, que valem no lugar das do 273 e do 274 (DEC-487);
- `sql/311` (DEC-535): refeita (quem for mexer parte do 311), a `rx_maria_saida_resultado`: o 400 e o 409 só encerram com o erro do contrato da Maria.
- `sql/307` (DEC-530): a `rx_crm_fontes_novas` (o que a pessoa deixou depois da saída); refeitas (quem for mexer parte do 307), a `rx_crm_esquecer`, a `rx_crm_saiu_pela_maria` e a
  `rx_maria_pessoa_saiu`: a saída atrasada só apaga o que é de antes;
- `sql/275`: a `rx_crm_lista`, a `rx_crm_item`, a `rx_crm_linha`, a `rx_crm_receita` (a previsão) e a `rx_central_crm`; refeita a
  `rx_central_tela_inicio` (o `leads_esperam`).
- `sql/303` (DEC-526): saem o pedido à Maria do mês ganho (`mensagem.pedido`) e o canal `evento` da `aviso_saida`. Refeitas, só no trecho (quem for mexer parte do 303): a
  `rx_indicacao_pedido_resultado`, a `rx_indicacao_vale_gatilho`, a `rx_aviso_sair` e a `rx_emergencia_lote`.
- `sql/297` (DEC-517): a `nfse_config` (a nota fiscal, desligada; ligar com campo faltando dá erro) e a `rx_nfse`, que o 30 lê.
- `sql/296` (DEC-516): refeita (quem for mexer parte do 296), a `rx_asaas_pedido_criar`: a assinatura nova vai sem a oferta do Pix Automático.
- `sql/292` (DEC-512): a `copias_banco.prova_falha_em`; refeitas (quem for mexer parte do 292), a `rx_copia_registrar` (as fases `prova_boa` e `prova_falha`) e a `rx_copia_atraso`
  (a prova da volta que falhou vira aviso, e o contêiner parado aparece como `rxsync-copia`).
- `sql/291`: só o comentário da `cadastro.utm_campaign`, com o que ela guarda hoje.
- `sql/290` (DEC-513): saem as tabelas `indicadores_dia`, `central_github`, `crm_passagem_antes`, `central_aparelhos`, `conferencias_sql` e `central_recuperacao`, sete colunas e as chaves
  `prosp_hmac` e `central_totp_chave`. Refeitas, só no trecho: a `rx_central_limpar` e a `rx_central_aparelhos_desativar` (quem for mexer nelas parte do 290).
- `sql/289` (DEC-511): a cópia do banco ([o documento](../copia-do-banco.md)): a `rx_copia_registrar`, a `rx_copia_atraso` e a `rx_copia_aviso` (o sinal e o aviso do 44), a
  `rx_copia_apagados` e a `rx_copia_tirar` (quem foi apagado não volta). Mudadas só no trecho: a `rx_clinica_apagar` e a `rx_paciente_excluir` (anota também os juntados).
- `sql/288` (DEC-509): saem 16 funções sem uso (a foto do dia, os dados do GitHub, os contatos antigos do Chatwoot, o app autenticador, a `rx_ia_claude_termos_ok`, as
  duas `rx_termos_aceite_whatsapp*` e as formas antigas da `rx_central_aviso_gravar`, da `rx_mensagem_reservar` e da `rx_maria_saida_resultado`) e as chaves `tela_sistema_github` e
  `chatwoot_contatos_antigos`. Refeitas: `rx_crm_rodada` (às 23h50, chama a `rx_receita_movimentar`), `rx_central_tela_sistema`, `rx_central_tela_dinheiro_ind`,
  `rx_central_ia_chaves`, `rx_central_novo_codigo`, `rx_central_codigo_conferir` e `rx_central_extra`. Quem for mexer nelas parte do 288.
- `sql/287` (DEC-504): quem saiu do teste sem pagar: a `rx_clinica_saida` (a única conta) com a `rx_clinica_ate_onde`; a `rx_crm_coluna_saida` (a coluna); a `rx_saida_avisa` e a
  `rx_saida_pode_perguntar` (quem gera aviso e ação); a `rx_crm_saidas_novas` (a ação, uma vez); a `rx_crm_saida_prazo` (o dia em que os dados saem); a `rx_saida_dados` (o que vai
  à Maria); a `rx_maria_jean_avisado` e a `rx_saida_avisos` (o aviso ao Jean pelo 44, quando a Maria não diz que avisa); a `rx_saida_apagar_em` (o dia, na ficha); a `rx_saida_sem_maria` (a Maria recusou ou não recebeu o evento); o gatilho `cadastro_voltou` (`rx_cadastro_voltou`, `rx_clinica_encerrada`), que anula a exclusão confirmada quando a conta volta. Colunas novas na `crm_leads` (`saida_codigo`, `saida_ate`, `saiu_em`, `saida_vista_em`,
  `saida_acao_id`) e na `maria_saida` (`jean_avisado`, `enviando_em`). Mudadas só no trecho: `rx_clinica_coluna`, `rx_crm_pessoas`, `rx_crm_publicar`, `rx_crm_quadro`, `rx_central_crm`, `rx_crm_agenda`, `rx_crm_precisa`,
  `rx_crm_linha`, `rx_crm_lista`, `rx_crm_receita`, `rx_crm_sincronizar`, `rx_crm_limpar`, `rx_maria_saida_lote` e `rx_maria_saida_resultado`; refeitas, `rx_crm_retrato` e `rx_maria_gatilho_cancelamento`.
- `sql/285` (DEC-496): a coluna do quadro, numa conta só: a `rx_clinica_coluna` (quem está em Clientes) e a `rx_crm_coluna` (a mão e o fato, em Leads), com a
  `rx_clinica_selos`; a `rx_crm_precisa` (o motivo do "Precisa de você"); a `rx_crm_quadro` (o quadro numa chamada só); a `rx_crm_marca` e o gatilho
  `rx_crm_marcar`; a `rx_central_sessao_ver` (confere a sessão sem renovar). Refeitas, e quem for mexer parte do 285: `rx_crm_pessoas`, `rx_crm_publicar`,
  `rx_crm_retrato`, `rx_crm_lista`, `rx_crm_item`, `rx_crm_receber`, `rx_central_crm`, `rx_central_tela_inicio`, `rx_central_tela_clientes` e
  `rx_central_tela_cliente`.

### Quando a agenda volta (sql/278, DEC-489)

- Nova: a `rx_agenda_volta_em(cliente)`, o primeiro dia de atendimento da clínica fechada fora do comum, pela `rx_agenda_dia_atende` e
  pela `rx_maria_dias_da_semana`; vazia quando atende hoje, na folga de toda semana e sem agenda.
- Refeita: a `rx_maria_estado` (cópia do `sql/260`) responde também o `agenda_volta_em`; o resto não muda.

### As travas do limite da consulta do estado (sql/228, DEC-415)

- Refeita: a `rx_maria_estado_pedido` (o 49), depois de conferir a chave, pega a trava do limite geral
  (`pg_advisory_xact_lock`) e, depois de ler o código, a do código, sempre nessa ordem, até o fim da transação: a conta
  do limite (60 por minuto; o mesmo código, 1 a cada 10 segundos) e a gravação do registro ficam juntas, e duas chamadas
  ao mesmo tempo não passam juntas. O contrato (os códigos, o corpo e a ordem das conferências) não muda.

### O aviso ao paciente do arrastar para remarcar (sql/200, DEC-366)

- **[anotação]** O aviso espera 1 minuto dentro da execução do 24 (o nó "Esperar 1 minuto", depois da resposta à tela). Se o n8n reiniciar nesse minuto, o aviso não sai: fica esperando e a próxima remarcação da clínica o marca como não enviado ("O envio parou no meio."). Nunca sai atrasado nem em dobro (a reserva é uma vez só).
- **[anotação]** O "Não contatar" da conversa é conferido pelo que o banco sabe dela (as consultas e os chamados com a mesma `conversa_id`); o contato do Chatwoot não é lido de novo na hora de sair.

### A leitura do orquestrador (sql/194, DEC-353)

O usuário `rx_leitura` lê o banco inteiro, menos a `config_segredos` e as colunas secretas (`rx_leitura_coluna_secreta`), sem máscara, e não grava nada. **Tabela nova não entra sozinha:** o `GRANT` é coluna por coluna; o SQL que criar uma tabela termina com `SELECT rx_leitura_liberar();` (ou o Jean roda no terminal). Coluna nova de senha, token ou chave tem de ter `token`, `senha`, `segredo`, `hash`, `cripto`, `sha` ou `totp` no nome, para ficar fora (o `verificar.mjs` acusa, do `sql/194` em diante, coluna com cara de segredo, como `codigo`, `chave`, `pin`, `otp`, `webhook` ou `api`, que a regra não pega). A visão fica fora da leitura (leria a tabela com os direitos do dono). Função `SECURITY DEFINER` nova leva `REVOKE EXECUTE ... FROM PUBLIC` no mesmo SQL (o `verificar.mjs` confere). O `sql/194` tira também do `PUBLIC` a tabela temporária (`REVOKE TEMPORARY`) e, explícito, o criar no esquema `public` (`REVOKE CREATE`): só o dono do banco (`rxsync_n8n`) cria.

Registro e limite (`sql/199`, DEC-357): a `leitura_registro` guarda cada consulta do 07 (sem as sequências de 8 ou mais dígitos e sem o resultado), gravada pelo n8n com a credencial que grava; o `rx_leitura` a lê e não escreve nela, e o limite de 30 consultas por hora sai dela.

### Congelamento e exclusão na hora (sql/093, DEC-205 e DEC-206)

- `cadastro`: `congelado_em`, `congelado_ate`, `congelado_status_antes`, `congelado_proximo_venc` e
  `congelado_dias_total` (dias congelados somados; o fim do ano contratado anda junto).
- `combinados_comerciais`: os tipos novos `congelamento`, `congelamento_renovado`, `congelamento_fim` e
  `exclusao_a_pedido` (o pedido da clínica para apagar na hora, guardado como prova).
- Funções novas: `rx_clinica_apagar_ja` (no lugar da `rx_clinica_teste_apagar_ja`, que saiu no `sql/104`),
  `rx_dados_clinica_csv` e `rx_csv_celula`; copiadas com mudança: `rx_central_clinicas`, `rx_central_niveis`,
  `rx_central_ia_acoes`, `rx_central_tela_clientes`, `rx_central_tela_cliente`, `rx_painel_aberto` e
  `rx_asaas_pedido_resultado`. A `rx_central_clinicas` vale a do `sql/103` (o limite do vencimento ao reativar o plano
  anual à vista, DEC-215).

### Tirar uma clínica do programa de indicação (sql/237, DEC-428)

- Nova: a tabela `indicacao_fora` (a clínica fora do programa, desde quando, o motivo e quem tirou) e a
  `rx_indicacao_fora`; o gatilho `indicacoes_fora_trg` (nenhum mês novo nasce para quem está fora).
- Copiadas com mudança: a `rx_indicacao_quem` e a `rx_indicacao_painel` (do `sql/149`: o link e o painel de quem está
  fora não valem), a `rx_indicacao_pedido` (do `sql/148`: a conferência do pagamento não sai) e a
  `rx_indicacao_da_clinica` (do `sql/147`: o `fora` no bloco da ficha). A `rx_central_indicacoes` de antes fica como
  `rx_central_indicacoes_base`; a nova trata a `indicacao_marcar` com o valor `fora` ou `volta` e passa o resto.

### A clínica de teste antiga sai (sql/186, DEC-343) · apaga dado

- O `sql/186` chama a `rx_clinica_apagar_ja` (o "Excluir" da Central, `sql/093`) só para a `RX-TESTE-INTERNA`, com as
  travas (interna, fora da cobrança de teste, a `RX-TESTE` existe): as linhas dela nas tabelas da exclusão de conta
  saem e o `cadastro` fica "Excluir agora"; o 31, na rodada das 8h10, apaga a Evolution e o Chatwoot dela e tira a
  linha do `cadastro` (`rx_clinica_teste_remover`). Nenhuma tabela nem função nova.

### A entrada do lead da Maria liga (sql/185, DEC-341)

- A chave `maria_lead_atualizado` da `central_config` passa a `SIM` (a descrição diz quando ligou): o 48 deixa de
  responder 503. Nenhuma função muda.

### A Política v37 (sql/183, DEC-341)

- Refeita: a `rx_politica_vigente` (a v37, com a v36 aceita no criar a conta; a v35 sai). Nada é ligado: a
  `maria_lead_atualizado` continua vazia.

### O lead atualizado pela Maria (sql/182, DEC-341)

- Nova: a tabela `maria_lead_eventos` e a chave `maria_lead_atualizado` da `central_config` (vazia = desligada; só por
  SQL; ligada pelo `sql/185`); as funções `rx_maria_lead_atualizado` (a entrada do 48: chave, campos, repetido, lead, limite e a marca da
  Maria na `leads_marcas`) e `rx_lead_maria_eventos` (o que a Maria fez com um lead: os `lead.atualizado` e o
  `pessoa.saiu`).
- Refeitas: a `rx_lead_item` (a partir do 124, com o `maria`: o estado mais novo e a hora) e a `rx_central_leads` (a
  partir do 124: os estados da Maria na linha do tempo, sem a marca da Maria como "Você marcou").
- A `leads_marcas` ganha marcas com `por = 'maria'`: "Em conversa" (a Maria escreveu, a pessoa respondeu, pediu o link
  ou criou o teste) e "encerrado, não quis" (sem interesse), com as regras das marcas do Jean.

### Sem botão e sem a aprovação do responsável técnico (sql/180, DEC-334, DEC-335 e DEC-337)

- Refeitas: a `rx_painel_pausa` (a partir do 177: o estado sempre com `pode_pausar` e `pode_retomar` falsos; o pausar e o
  retomar do painel recusados, sem gravar); a `rx_central_cliente` (a partir do 177: o aviso do "Pausar a pedido da
  clínica" diz que só a Central retoma); a `rx_painel_primeiro` (a partir do 151: sem o caso da aprovação) e a
  `rx_conta_minimo` (a partir do 151: o responsável técnico e a declaração opcionais; dados, a aprovação é registrada
  como antes). Quem for mexer nessas funções parte do 180.
- `central_config.cobranca_teste_cliente` passa a `RX-TESTE` (a clínica de teste da cobrança, DEC-337; até o `sql/205`, que a esvaziou).

### A clínica de teste nova (sql/179, DEC-333)

- O `sql/179` cria a `RX-TESTE` no `cadastro` (interna, zerada, o e-mail `jean@rxsync.com.br`) e o dono dela no
  `painel_usuarios`; nenhuma tabela nem função nova. A `RX-TESTE-INTERNA` (`sql/005`) saiu depois, pelo `sql/186`
  (DEC-343); o inventário do que é de
  teste está em [`auditorias/2026-12-10-dados-de-teste.md`](../auditorias/2026-12-10-dados-de-teste.md).

### A clínica de teste de volta (sql/299, DEC-521)

- O `sql/299` cria de novo a `RX-TESTE`, que tinha saído da produção: o `cadastro` (interna, com o mínimo de "Sobre a clínica" já
  preenchido e sem número), a `grade_horarios` (segunda a sexta) e o dono no `painel_usuarios`. Nenhuma tabela nem função nova. Com ela já
  no cadastro, nada muda. A `central_config.cobranca_teste_cliente` continua vazia.

### O e-mail da clínica de teste (sql/301, DEC-523)

- O `sql/301` troca o e-mail do `cadastro` e o do dono no `painel_usuarios` da `RX-TESTE` por `acesso@rxsync.com.br`, e encerra as
  `painel_sessoes`, os `painel_aparelhos`, os `painel_desafios` e os `painel_codigos` dela. Nenhuma tabela nem função nova. Para com erro,
  sem mudar nada, se o endereço já for de outra conta ou se ela não for interna.

### A saída da prospecção (sql/109 e sql/112, DEC-224)

- `sql/109`: as 15 funções da Central recriadas sem a prospecção (`rx_central`, `rx_central_nivel`, `rx_central_niveis`,
  `rx_central_leituras`, `rx_central_conferir_nivel`, `rx_central_ia_leituras`, `rx_central_ia_chaves`,
  `rx_central_ia_acoes`, `rx_central_ia_ler`, `rx_central_ia_ferramentas`, `rx_central_ia_prompt`,
  `rx_central_ia_propor`, `rx_central_limpar`, `rx_central_metricas` e `rx_central_tela_funil_completo`); saiu a
  `rx_central_origem_grupo`; as chaves `preco_mil_tokens_entrada` e `preco_mil_tokens_saida` entraram na `central_config`.
  Quem for mexer nessas funções parte do 109.
- `sql/112` (o último PR do trabalho, que apagou dado em produção com o ok do Jean e o snapshot do dia): saíram os 3
  gatilhos, as 126 funções `rx_prosp_*` e `rx_central_prosp*`, as 27 tabelas `prosp_*`, as 5 sequências `prosp_seq_*`,
  as colunas `cadastro.origem_clique` e `cadastro.origem_campanha`, as 8 chaves da prospecção na `central_config`, os
  avisos `prosp_*` da `central_avisos` e as linhas `prosp_*` do `central_registro`, sem CASCADE e sem exportar os dados,
  com a conferência no fim. Ficam 76 tabelas e 307 funções (fora as 36 do `pgcrypto`). Os contatos saem também das
  cópias da Hostinger em até 20 dias depois do Merge do sql/112.

### Os leads (sql/124, DEC-264 e DEC-267)

- A tabela `leads_marcas` (a marca guarda as fontes do lead, `p-`, `t-` e `c-` com o código, e vale enquanto uma delas existir, mesmo que o lead ganhe ou perca uma fonte) e as funções `rx_lead_chave` (o telefone só com dígitos, com o 55, ou o e-mail),
  `rx_lead_origem` (a página e a campanha, sem o identificador do clique; desde o `sql/171`, "página inicial" no lugar de "/"; desde o `sql/172`, "veio de" com o domínio de onde a pessoa veio, limpo pela `rx_lead_dominio`, DEC-325; desde o `sql/229`, em palavras: a fonte primeiro, pela `rx_lead_fonte` e pela lista fixa da `rx_lead_fonte_nome`, com o meio, a campanha e a página entre parênteses, e a `rx_lead_origem_utm` monta a origem das colunas `utm_*` do cadastro e do chat, DEC-417), `rx_lead_quando`, `rx_leads_fontes` (o pedido,
  o teste e o cadastro parado, juntados pela pessoa), `rx_leads` (o estado de cada lead), `rx_lead_resolver`,
  `rx_lead_item`, `rx_central_leads` (a seção Leads, pelo 04), `rx_lead_email_cota` (se o lead vai ao Jean por e-mail:
  desde o `sql/298`, só sem a Maria configurada, ou no chat com ela fora; o teto de 30 por dia saiu) e `rx_leads_marcas_limpar`.
- Refeitas: a `rx_central_tela_inicio` (a de antes virou `rx_central_tela_inicio_base`, e a nova soma os leads), a
  `rx_central_tela_funil` (sem as listas, com a medição dos leads) e a `rx_limpeza_prazos` (com as marcas).

### O chat da Maria (sql/125, DEC-266)

- A tabela `chat_pedidos` (e a sequência `chat_pedidos_seq`, o NNN do `CHAT-NNN`) e as funções `rx_chat_estado` (a Maria
  atende: o `chat.iniciado` na `maria_eventos`, a URL e a chave dela e nenhum esperando há mais de 10 minutos; a fila
  parada mudou no `sql/145`, DEC-293),
  `rx_chat_pedido_gravar` (confere, o limite de 3 por WhatsApp por hora, desde o `sql/126` também 30 por hora no total, e, com a Maria atendendo, o `chat.iniciado` na
  `maria_saida` na mesma transação) e `rx_chat_atrasados` (o 44 avisa uma vez o que a Maria não recebeu em 10 minutos).
- Refeitas, a partir do 122, do 123 e do 124: a `rx_maria_evento` (o tipo `chat.iniciado`, que segue a `maria_eventos`),
  a `rx_maria_saida_resultado` (a dúvida e o nome saem na entrega), a `rx_leads_fontes` (a fonte `chat`), a
  `rx_lead_resolver` (o `h-` e o código) e a `rx_limpeza_prazos` (os prazos do pedido do chat). Quem for mexer nessas
  cinco parte do 125.

### Os acertos do chat (sql/126, DEC-268)

- Nova: a `rx_lead_fref(fonte, ref)`, a letra de cada fonte no endereço e na marca do lead (`p`, `t`, `h` do chat e `c`).
- Refeitas, a partir do 124 e do 125: a `rx_leads` e a `rx_leads_marcas_limpar` (a marca do pedido do chat como
  `h-CHAT-NNN`; as `c-CHAT-%` gravadas foram convertidas) e a `rx_chat_pedido_gravar` (o teto geral de 30 pedidos por
  hora, o motivo `ocupado`). Quem for mexer nessas três parte do 126.

### O aviso do teto do chat (sql/127, DEC-269)

- Novo: o índice `chat_pedidos_criado_ix` (`criado_em`), para a contagem da última hora; e a linha `45_teto` / `ultimo`
  da `estado_workflows` (a última hora em que o teto avisou).
- Refeita: a `rx_chat_pedido_gravar` (a partir do 126: o primeiro "ocupado" de cada hora volta com `avisar`, que o 45
  manda ao 02; nada vai à Maria). Quem for mexer nela parte do 127.
- A chave `maria_eventos` não muda aqui: o `chat.iniciado` entrou no `sql/144` (DEC-291), o último PR da ordem do Merge,
  depois do PR da Maria.

### O cadastro progressivo (sql/136, DEC-280)

- Novos: a tabela `conta_codigos` e as funções `rx_conta*` (o 20) e `rx_conta_minimo` (o 29).
- Refeitas: a `rx_painel_preparar` (a partir do 100, mais o `entrar_email`), a `rx_painel` (a partir do 110, o
  `conta_minimo`, o "Lembrar este aparelho" sem exigir senha e o aviso de acesso que fala do código) e a
  `rx_painel_acao_nivel` (a partir do 118, o `conta_minimo` na lista do dono). Quem for mexer nessas três parte do 136.

### O pagar do cadastro progressivo (sql/137, DEC-283)

- Novas: a `rx_conta_pagar` (o 24), a `rx_cpf_cnpj_ok` e a `rx_dia_texto`.
- Refeitas: a `rx_painel_acao_nivel` (a partir do 136, o `assinatura_escolher_plano` na lista do dono) e a
  `rx_central_ia_prompt` (a partir do 133, os lugares do painel com o "Escolher o plano", gerados pelo
  `scripts/ia_listas.mjs`). Quem for mexer nelas parte do 137.

### O chat sem a caixa (sql/143) e ligado (sql/144, DEC-291)

- Novas: as colunas `chat_pedidos.base_legal` (`pedido_do_titular` ou `consentimento`, com a trava
  `chat_pedidos_base_legal_ck`) e `chat_pedidos.base_legal_texto` (a frase "Vamos continuar pelo WhatsApp."; nos pedidos
  de antes, o texto da caixa, copiado pelo próprio `sql/143`). As colunas `aceite_whatsapp*` ficam, para os pedidos de
  antes; nos novos, `aceite_whatsapp` é falso e as outras duas, vazias.
- Refeitas: a `rx_chat_pedido_gravar` (a partir do 127: sem a caixa, com a base legal), a `rx_maria_evento` (a partir do
  135: o `consentimento` do `chat.iniciado` com `base_legal: pedido_do_titular`, o `texto_versao`
  `pedido-chat-2026-12-v1` e a hora do pedido), a `rx_politica_vigente` (a partir do 138: a v31, com a v30 aceita) e
  a `rx_leads_fontes` (a partir do 125: a `base_legal` no detalhe do pedido do chat, para a Central mostrar "Pediu
  resposta"). Quem for mexer nelas parte do 143.
- Dados (o `sql/144`, o último PR da ordem do Merge da DEC-291, depois do PR da Maria): o `chat.iniciado` entrou na
  chave `maria_eventos` da `central_config`, sem tirar os outros tipos, e a descrição da chave passou a listar os tipos
  de hoje. A `rx_chat_estado` (o "fora do ar") não mudou aqui; mudou no `sql/145` (DEC-293).

### O aviso à Maria de quem parou no meio do cadastro, ligado (sql/191, DEC-348)

- Dados, sem tabela nem função nova (no molde do `sql/144`): o `onboarding.parado` entrou na chave `maria_eventos` da
  `central_config` (em "Sobre a clínica", pelo `parado_aviso` do 25, `sql/135`), sem tirar os outros tipos e sem repetir;
  a chave `retomada_maria_conectar` (`sql/153`) passou a `SIM` (em "Conectar o WhatsApp", pela `rx_retomada_maria_conectar`);
  a descrição da `maria_eventos` diz que o tipo está ligado; e a `rx_maria_gatilho_cliente` (a do `sql/135`) ganha o teto do pago parado: no máximo 3 `onboarding.parado` de 15 dias parada ou mais por clínica (o do 3º dia e o do "conectar" não entram na conta). As duas chaves são da `central_config`, nunca da
  `config_segredos` (nenhum valor secreto). O `retomada_email` e o `retomada_consulta_maria` saíram depois, no `sql/305` (DEC-528).

### Os riscos menores da cancelada excluída do Reservio (sql/167, DEC-320)

- `integracao_reservas_excluidas.cancelado_em` não aceita mais vazio: sem a hora do cancelamento, a da exclusão (as
  linhas vazias receberam a própria `excluida_em`).
- Nova coluna: `integracao_pendencias.nome_paciente`, só na tarefa que ficou sem a consulta (a cancelada excluída, ou a
  reserva dela achada pelo 12), para a equipe achar a reserva no Reservio; sai 1 dia depois de resolvida.
- De novo: o gatilho `rx_agenda_excluida_guardar` (a do `sql/160`, com a hora da exclusão e o nome na tarefa), a
  `rx_integracao_pendencias` (a do `sql/078`, com o nome da tarefa sem a consulta) e a `rx_limpeza_prazos` (a do
  `sql/138`, mais a chamada abaixo). Quem for mexer nelas parte do 167.
- Nova: a `rx_integracao_limpar`, chamada todo dia pelo 03: a guardada sem código 2 dias depois do horário, a com código
  (sem a chave do telefone) também 400 dias depois da exclusão, a tarefa sem a consulta ainda aberta com o horário
  passado há mais de 30 dias (resolvida pelo sistema), as tarefas resolvidas há mais de 30 dias e o nome da tarefa
  resolvida há mais de 1 dia, de todas as clínicas (antes, só o 12 limpava, e só nas clínicas com a integração ativa).
- Dados: as guardadas com o código perderam a chave do telefone (o 12 a tira quando liga, DEC-320).

### A mensagem que chega antes do go-live espera (sql/166, DEC-319)

- Nova: a `rx_espera_guardar(caixa, conversa, mensagem, canal)` (volátil, nunca dá erro): o 10 chama na mensagem nova
  do WhatsApp (`WAID:`) numa caixa sem clínica no ar; grava em `estado_workflows` (`10_espera`, `caixa|conversa`) só o
  id da mensagem e a hora da chegada (a mais nova da conversa toma o lugar; nada do paciente vai para o banco da
  RXSync, e a execução do 10 que espera fica no n8n por até 1 hora, com o corpo do webhook, e sai no fim); não espera o chat de site, a caixa de
  clínica pausada, suspensa ou no ar e mais de 20 conversas por caixa; as marcas de mais de 2 horas saem.
- Nova: a `rx_espera_conferir(caixa, conversa, mensagem)` (volátil, nunca dá erro): `responder` (a clínica da caixa no
  ar até 1 hora depois da chegada; a marca sai, uma vez só; com a instância e a hora da chegada), `esperar` ou `parar`
  (mensagem mais nova na conversa, marca já usada, passou 1 hora).

### A regra que cala avisa (sql/163, DEC-316)

- Nova: a `rx_calada_avisar(caixa, tipo, canal)` (volátil, nunca dá erro): acha a clínica pela caixa (a de agora, a do
  WhatsApp ou a do teste) e grava um aviso em `central_avisos` (categoria `alertas`, tipo `calada_<motivo>`: `inativa`,
  `caixa_trocada`, `sem_clinica` ou `atribuida`), um por clínica (sem clínica, `caixa NNN`) e por motivo por dia, com o
  caminho para voltar, sem dado do paciente; nunca a caixa de um chat de site (`Channel::WebWidget`), nem a clínica no
  ar que recebe pela caixa do teste antiga.
- Nova: a `rx_mensagem_reservar` de 4 argumentos (a do `sql/128` com o canal da conversa, que o 10 passa), igual, mais
  a chamada à `rx_calada_avisar` na mensagem nova sem clínica no ar para a caixa. A de 3 argumentos chama esta, com o
  canal vazio.

### O go-live parado avisa (sql/162, DEC-315)

- Nova: a `rx_golive_parado` (volátil), que o 23 chama quando não deu para ligar a clínica: sem o WhatsApp conectado,
  apaga a marca; conectado e sem a caixa, guarda em `estado_workflows` (`23_golive`, a clínica) desde quando e o tipo
  do motivo (`caixa_nao_encontrada` ou `chatwoot_recusou`) e, passados 15 minutos, grava um aviso em `central_avisos`
  (tipo `golive_parado`), um por dia por clínica.
- Novo: o gatilho `cadastro_golive_limpar` (AFTER UPDATE OF `data_golive`): com o go-live feito, a marca sai.
- O 24 lê a marca (`_golive`) para o painel.

### O número do Jean e o da Maria fora das clínicas (sql/161, DEC-314)

- Nova: a `rx_numero_reservado` (estável): o número é um dos da linha `numeros_reservados` da `config_segredos` (o do
  Jean e o da Maria, gravados pelo Jean no terminal; nunca no repositório)? Compara pela `rx_tel_chave`.
- De novo: a `rx_conexao_numero` (a do `sql/157`) recusa o número reservado no campo do número, depois do limite de
  pedidos e antes da regra do teste.
- Nova: a `rx_golive_numero_reservado` (volátil), que o 23 chama no go-live ("Conferir o número") com o número
  conectado: reservado, devolve true e grava um aviso em `central_avisos` (tipo `numero_reservado`), um por dia por
  clínica, sem o número.
- Novo: o gatilho `cadastro_numero_reservado` (BEFORE INSERT OR UPDATE OF `numero_whatsapp`, `ativo`) não grava um
  número reservado como o WhatsApp da clínica (fica o de antes, sem erro) e recusa ligar uma clínica que já tenha um;
  só olha quando o número ou o `ativo` mudam.

### O número que vai atender, escolhido no conectar (sql/157, DEC-310)

- Nova: a `rx_conexao_numero` (volátil), que o 23 chama no pedido do código (`qr`) quando o painel manda o número
  escolhido em "Qual número vai atender os pacientes?": só o dono, pela sessão, e só antes do go-live; confere o
  número (o DDD e o número) e o limite de pedidos (5 por hora e 10 por dia por clínica, no `painel_registro`, evento
  `conexao_numero`, só os 4 últimos dígitos) e, na conta em teste, a regra de um teste por WhatsApp (`rx_conta_whatsapp_usado`, DEC-280,
  agora também pelo número que vai atender); grava o `numero_whatsapp` (com o 55). O `telefone` do cadastro (o contato
  de quem criou a conta) não muda. A `rx_conta_minimo` (`sql/136`) não mudou.

### O detalhe novo no mesmo pedido da equipe (sql/146, DEC-307)

- Novas colunas: `atendimento_chamados.equipe_avisada` (a equipe já recebeu o aviso da `acionar_equipe` por este
  chamado; os chamados abertos na hora do Merge ficam com o `aviso_enviado`, menos os abertos só pelo arquivo, DEC-272) e
  `avisado_em` (o último acionamento; começa com o `atualizado_em`).
- Nova: a `rx_chamado_juntar` (o 10, "Juntar ao chamado aberto"): junta o motivo novo ao chamado aberto da conversa em
  que a equipe já foi avisada e que foi avisado ou atualizado nas últimas 12 horas, atualiza o `atualizado_em` (não o
  `avisado_em`) e devolve `juntou`; a urgência nunca é juntada (sempre avisa, mesmo num chamado já urgente), nem no
  ambiente de teste. Nunca dá erro.
- Refeita: a `rx_chamado_registrar` (a partir do 067, com o `p_equipe`, padrão false; a de 8 parâmetros saiu e o 128
  chama a nova com o padrão): o chamado aberto é o das últimas 48 horas pela última atualização (antes, pela criação);
  o motivo novo se junta ao antigo ("Também:", até 600 letras; a urgência na frente), o `p_equipe` marca
  `equipe_avisada` quando o aviso chegou e o `avisado_em` fica com a hora. Quem for mexer nela parte do 146.
- Refeita: a `rx_chamados_painel` (a partir do 074): os abertos das últimas 48 horas pela última atualização (o detalhe
  juntado não some de Hoje antes do tempo), e o `volta_em` conta do `avisado_em`. Quem for mexer nela parte do 146.
- As duas que gravam seguram a conversa (`pg_advisory_xact_lock`): dois pedidos juntos não abrem duas linhas nem perdem
  um motivo.

### O programa de indicação, parte 3 (sql/149, DEC-299)

- Novas: a `rx_indicacao_vale_para` (a chave ligada ou, no Asaas de testes, só a clínica de teste da cobrança), a
  `rx_indicacao_quem` (a dona de um código que vale), a `rx_indicacao_para_conferir` (Para conferir, com o aviso) e a
  `rx_indicacao_painel` (o que o painel mostra, lida pelo 24). Na `termos_versoes`, a 2026-12-v13; a
  `rx_politica_vigente` passa à v32.
- Refeitas por cima: a `rx_conta_pedir`, a `rx_conta_confirmar` e a `rx_conta_pagar` (as de antes, com o sufixo `_ind`);
  a `rx_central_ia_prompt` (os lugares do painel, com Conta › Indicar uma clínica). Quem for mexer nelas parte das `_ind`.

### O programa de indicação, parte 2 (sql/148, DEC-298)

- Novas: a `rx_indicacao_age` (ligada ou fora da produção do Asaas), a `rx_indicacao_desconto_previsto` e a
  `rx_indicacao_valor_esperado` (lidas pelo 30), a `rx_indicacao_pedir_desconto`, a `rx_indicacao_desconto` (o 30
  "Gravar cobrança"), a `rx_indicacao_pagou` (o 30 "Marcar pago"), a `rx_indicacao_cobranca_alvo`, a
  `rx_indicacao_pedido`, a `rx_indicacao_rodada` e a `rx_indicacao_rodada_do_dia` (uma vez por dia, pelo
  `estado_workflows`), a `rx_indicacao_pedido_resultado`; os gatilhos `indicacoes_vale_trg` (o "Vale" do Jean) e
  `cadastro_indicacao_valor_trg` (o valor que muda antes do pagamento pede os 15% de novo).
- Refeitas por cima: a `rx_asaas_pedidos_pegar` (chama a rodada do dia antes) e a `rx_asaas_pedido_resultado` (encaminha
  os 4 tipos da indicação; a de antes, do `sql/110`, é a `rx_asaas_pedido_resultado_ind`). Quem for mexer nelas parte
  da `_ind`.

### O programa de indicação, parte 1 (sql/147, DEC-297)

- Novas: a tabela `indicacoes`; as colunas `indicacao_codigo` (único, 6 sinais sem 0, O, 1 e I) e `indicacao_recebida`
  do `cadastro`; o gatilho `cadastro_indicacao_codigo_trg` (o código nasce quando a clínica passa a poder indicar, a
  `rx_indicacao_pode_indicar`; as que já podiam ganharam o código no SQL); a chave `indicacao_ligada` (NAO, só por SQL) e
  a `rx_indicacao_ligada`; a `rx_indicacao_bate` e a `rx_indicacao_motivo_bate` (a autoindicação, sem o IP; o WhatsApp com ou sem o 9 desde o `sql/252`, DEC-450); o índice
  único parcial `central_pedidos_asaas_indicacao_uk` (só os tipos da indicação); a `rx_central_indicacoes`, a
  `rx_indicacao_item`, a `rx_indicacao_estado_vale`, a `rx_indicacao_resumo`, a `rx_indicacao_da_clinica` e a
  `rx_central_tela_inicio_indicacoes`.
- Refeitas por cima (a de antes com outro nome, uma vez só): a `rx_central_tela_inicio` (a `_ind` é a do 145), a
  `rx_central_tela_dinheiro` e a `rx_central_tela_cliente` (as `_ind` são as de antes). Quem for mexer nelas parte das
  `_ind`.

### O chat fora do ar só com a fila parada (sql/145, DEC-293)

- Refeita: a `rx_chat_estado` (a partir do 125). O `chat.iniciado` na `maria_eventos`, a URL e a chave da Maria seguem
  iguais; a fila só derruba o chat se, entre os `chat.iniciado` pendentes da `maria_saida` criados nas últimas 2 horas,
  2 ou mais esperam há mais de 10 minutos ou 1 há mais de 30 (os mais velhos não contam). A resposta segue com o
  `maria` e ganha o `motivo` (`no_ar`, `desligado`, `sem_maria` ou `fila_parada`, este com `esperando` e `minutos`),
  só para o servidor: o 45 devolve ao site só o `maria`, e a `rx_chat_pedido_gravar` (sql/143) só lê o `maria`.
- Nova: a `rx_chat_queda_aviso` (volátil), que o 44 chama a cada minuto: uma linha (`esperando`, `minutos`) quando o chat
  está fora pela fila parada e o último aviso foi há 1 hora ou mais, com a hora gravada em `estado_workflows`
  (`44_chat_queda` / `ultimo`); desligado de propósito, nada volta e nada é gravado. Sem dado pessoal.

### Os Termos sem chave (sql/142, DEC-290)

- Novas: as tabelas `termos_versoes` e `termos_avisos`; a `rx_termos_atual`, a `rx_termos_vigente_clinica`, a
  `rx_termos_aceitou`, a `rx_termos_ultima_aceita`, a `rx_termos_com_conta`, a `rx_termos_email_valido`, a `rx_termos_num`,
  a `rx_termos_data_texto`, a `rx_termos_avisos_reservar`, a `rx_termos_aviso_gravar` e a `rx_termos_aviso_manual`.
- Refeitas: a `rx_termos_vigente` (sem chave, o mesmo formato), a `rx_painel_termos` (a partir do 138, pela regra da
  clínica), a `rx_central_extra` (a partir do 114, sem a `termos_v8`) e a `rx_central_conferir_nivel` (a partir do
  109, sem os nomes "Termos v7" e "Termos v8"), a `rx_painel` (a partir do 136, a senha nova pela regra da clínica) e a
  `rx_cadastro_cinco_anos` (a partir do 065, com o e-mail do aviso). Quem for mexer nelas parte do 142.
- Dados: as datas de troca já gravadas (`v11_ligada_em`, `v12_ligada_em`) viram avisos manuais em `termos_avisos`; o da v12 segue valendo, e o da v11 fica só como registro (a clínica avisada
  da v11 passa direto à v12, na data do aviso da v12 dela).
- Saíram: as linhas `termos_v7` a `termos_v12` da `central_config` (configuração), os gatilhos `central_config_termos_v7`
  a `central_config_termos_v12` e as `rx_termos_v7_data` a `rx_termos_v12_data`, as `rx_central_termos_v9` a
  `rx_central_termos_v12` e as `rx_termos_vigente_v7` a `rx_termos_vigente_v11`. Ficam os aceites e as datas de troca
  em `estado_workflows`. O ramo da `termos_v7` dentro da `rx_central` (`sql/111`) fica sem uso.

### O fechamento (sql/141, DEC-289)

- Saiu a `rx_retomada_reservar` (`sql/054`), sem uso desde a DEC-282 (a retomada saiu do 10); as linhas `10_retomada`
  da `estado_workflows` ficam. Fica de propósito, sem quem chame, a `rx_central_reiniciar` (o desbloqueio de
  emergência, só por SQL num PR). O `sql/140` ficou vago: a DEC-288 usou o `sql/187`.

### Os Termos v12 (sql/139, DEC-286)

- Novas: a chave `termos_v12`, a `rx_termos_vigente_v11`, a `rx_termos_v12_data` e a `rx_central_termos_v12`; as
  colunas `nome`, `email` e `whatsapp` da `aceites_documentos` (só no contexto `cadastro_conta`).
- Refeitas: a `rx_termos_vigente` (a v12), a `rx_conta_pedir` (a partir do 138: o nome, o e-mail e o WhatsApp no
  aceite do código) e a `rx_conta_confirmar` (a partir do 136: a conta e o aceite com os dados do pedido daquele
  código, e não com os do lead reescrito). Quem for mexer nelas parte do 139.

### O contratar e o primeiro acesso (sql/138, DEC-285)

- Novas: a `rx_politica_vigente` (a versão da Política que o contratar manda e as aceitas; no 138, a v29 e a v30; desde o
  `sql/210`, DEC-394, a v38 e a v39; desde o `sql/230`, DEC-418, a v40 e a v41; desde o `sql/265`, DEC-475, a v41 e a v42; desde o `sql/276`, DEC-487, a v42 e a v43; desde o `sql/284`, DEC-494, a v43 e a v44; desde o `sql/305`, DEC-528, a v44 e a v45; desde o `sql/310`, DEC-534, da v44 à v46; desde o `sql/315`, DEC-539, da v44 à v47; desde o `sql/330`, DEC-561, da v44 à v48; desde o `sql/366`, DEC-602, da v44 à v49; desde o `sql/368`, DEC-616, da v44 à v50; desde o `sql/377`, DEC-607, da v44 à v51) e a
  `rx_painel_primeiro` (o passo do primeiro acesso: `clinica`, `whatsapp` ou vazio, só para a conta criada pelo
  contratar e antes do go-live).
- Refeitas: a `rx_conta_pedir` (a partir do 136, a Política pela `rx_politica_vigente`) e a `rx_painel_termos` (a
  partir do 105, o `primeiro_acesso` em toda resposta do `termos_estado`) e a `rx_limpeza_prazos` (a partir do 125, a
  `rx_conta_limpar` todo dia pelo 03: o pedido do código sai 90 dias depois de criado, mesmo sem pedidos novos). Quem
  for mexer nelas parte do 138 (na `rx_conta_pedir`, do 139; na `rx_politica_vigente`, do 210).

### A Política v38 (sql/187, DEC-288)

- Refeita: a `rx_politica_vigente` (a vigente é a v38, sem o chat da equipe no Chatwoot; a v37 continua aceita). Quem for
  mexer nela parte do 187.

### O passo da agenda no e-mail e no aviso do teste novo (sql/211, DEC-395)

- Refeita: a `rx_conta_confirmar_ind` (o workflow 20 chama), só no texto do e-mail "Sua conta na RXSync foi criada" e do
  aviso "Teste novo", que passam a dizer lançar as consultas já marcadas antes de conectar o WhatsApp; a assinatura,
  o retorno e a lógica não mudam. Quem for mexer nela parte do 211.

### A Política v39 (sql/210, DEC-394)

- Refeita: a `rx_politica_vigente` (a vigente é a v39, sem o Google Ads; a v38 continua aceita). Quem for mexer nela
  parte do 210.

### Todas as clínicas no Claude sem esperar os Termos v14 (sql/178, DEC-332)

- Refeita: a `rx_ia_escolher` (cópia da do 168): no 10 e no 13, a chave `ia_claude_todas` basta; a
  `rx_ia_claude_termos_ok` ficou fora da escolha (saiu no `sql/288`). Desde o `sql/376` (DEC-606), a função é outra: quem for mexer nela parte do 376.
- Uma vez: a descrição da chave `ia_claude_todas` (o valor não muda).

### O aceite da v14 por WhatsApp (sql/169, DEC-322)

- Nova: a `rx_termos_aceite_whatsapp`. Uma vez: o aceite da v14 das clínicas que deram o ok no WhatsApp, com a hora do
  ok, em `aceites_documentos` (contexto "WhatsApp, confirmado pelo Jean") e no registro da Central; sem telefone (a prova
  da conversa fica com o Jean, em captura de tela). O canal oficial do aviso continua o e-mail de 30 dias.

### A IA no Claude (sql/168, DEC-321)

- Novas: a tabela `ia_uso`; as chaves `ia_claude_interna` e `ia_claude_todas` da `central_config` (NÃO); a coluna
  `termos_versoes.mudou_em`; as funções `rx_ia_*` (o 08 e o 09).
- Refeitas: a `rx_politica_vigente` (a v34, com a v33 aceita) e a `rx_termos_avisos_reservar` (o aviso de uma versão só
  sai a partir do dia seguinte à `mudou_em`).
- Uma vez: os Termos 2026-12-v14 (publicados em 10/12/2026), só com o item da Anthropic (Anexo II, item 9); o aviso de
  30 dias da v14 sai a partir do dia seguinte, com o aceite antecipado. A v13, já avisada na manhã de 10/12, não muda
  (a primeira tentativa do arquivo, que punha a Anthropic na v13, parou com erro e não ficou no banco).

### A medição do cadastro (sql/155, DEC-304)

- Novas: a tabela `cadastro_marcos`, os gatilhos `cadastro_marcos_gatilho` (no `cadastro`: o aceite, o go-live, o plano
  e o pagamento) e `uso_marco_resposta_gatilho` (na `uso_mensagens`: a primeira resposta depois do go-live) e a
  `rx_central_cadastro_medicao`; refeita a `rx_central_tela_funil` (a partir do 124).
- Uma vez: os marcos de quem já existe, pelo que o cadastro guarda (a conta, o go-live e a primeira resposta, estes
  dois só com o dia).

### A retomada do cadastro (sql/153, DEC-303; o e-mail saiu no sql/305, DEC-528)

- Novas: as tabelas `retomada_envios`, `retomada_links` e `retomada_parar`; as funções `rx_retomada_*` (o 47); as
  chaves `retomada_email`, `retomada_consulta_maria` e `retomada_maria_conectar` da `central_config` (só por SQL,
  vazias: tudo desligado; a `retomada_maria_conectar` foi ligada depois, no `sql/191`).
- O `sql/305` tirou o que era do e-mail, que nunca saiu: as 3 tabelas (vazias, com trava), as duas primeiras chaves, 11 funções e o
  gatilho da `maria_bloqueados`. Ficam a `rx_retomada_maria_conectar`, a `_etapa` e a `_inicio`.
- O `sql/154`: a `rx_politica_vigente` com a Política v33 (a v32 ainda aceita no criar a conta; a v31 sai).

### O "Reenviar o onboarding" sem o link (sql/152, DEC-301)

- Refeita: a `rx_central_editar` (a partir do 110): só a mensagem do `reenviar_onboarding`, que fala do e-mail "Entrar
  no painel" do 21. Quem for mexer nela parte do 152.

### O resto em contexto e o fim do cadastro antigo (sql/151, DEC-301)

- Nova: a `rx_painel_primeiro_extra` (o `primeiro_voltar`, se o "Sobre a clínica" pode gravar de novo, e o
  `primeiro_numero`, se ele pede o WhatsApp da clínica ao cadastro antigo sem o número).
- Refeitas: a `rx_painel_primeiro` (a partir do 138: também quem está no meio do cadastro antigo, no passo em que parou;
  a conta nova "Em implantação" sem a aprovação do responsável técnico volta a `clinica`), a `rx_painel_termos` (a
  partir do 142: o `termos_estado` leva o `primeiro_voltar` e o `primeiro_numero`) e a `rx_conta_minimo` (a partir do
  136: o cadastro antigo também; pede e grava a aprovação do responsável técnico no `resp_tecnico_nome`,
  `resp_tecnico_conselho`, `aprovacao_conteudo`, `data_aprovacao` e `aprovacao_registro`, como o formulário antigo gravava). Quem for
  mexer nelas parte do 151.
- Uma vez: a `chave_interna` (a chave do painel) para quem está em "Aguardando dados" ou "Em implantação", sem
  go-live e sem a chave, fora a clínica interna.

### Os avisos das clínicas à Maria (sql/135, DEC-279)

- Novos: a coluna `maria_saida.ocorrencia` e o índice único `maria_saida_tipo_ref_oc_ux` (tipo, código e ocorrência; saiu
  o `maria_saida_tipo_ref_ux`); as funções `rx_maria_telefone_dono` (o WhatsApp do dono, senão o telefone, nunca o da
  assistente), `rx_maria_evento_cliente` (o envelope do aviso da clínica), `rx_maria_data`, `rx_maria_cobranca_atrasada`
  (o 31) e `rx_maria_parados` (a clínica parada, uma vez por dia, a linha `44_parados` da `estado_workflows`); os
  gatilhos `rx_maria_cliente` (o `cadastro`: `parado_aviso`, `trial_aviso`, `data_golive`), `rx_maria_conexao` (a
  `estado_workflows`, `23_conexao`) e `rx_maria_cancelamento` (a `conta_exclusoes`).
- Refeitas: a `rx_maria_evento` (a partir do 125, só com o índice novo) e a `rx_maria_saida_lote` (a partir do 122, com
  a `rx_maria_parados` antes da limpeza). Quem for mexer nessas duas parte do 135.
- A chave `maria_eventos` não muda aqui: os 8 tipos ligam um a um, por SQL (o `onboarding.parado` ligou no `sql/191`, DEC-348; os 3 últimos, o
  cancelamento, a parada e a mensalidade em atraso, no `sql/256`, DEC-455).
- Desde o `sql/256` (DEC-455): a `rx_maria_dias_da_semana` diz em que dias da semana a clínica atende, a `rx_maria_dias_sem_uso` conta os dias sem mensagens fora o feriado e as férias (a `rx_agenda_dia_atende`), e a
  linha `44_parados`, `desde`, guarda de quando a parada vale. Quem for mexer na `rx_maria_saida_lote` e na `rx_maria_estado` parte dele.

### Os avisos não lidos no início da Central (sql/131, DEC-275)

- Refeita: a `rx_central_tela_inicio` (a do `sql/124`, mais `avisos_nao_lidos`: os `central_avisos` sem `lido_em`, ou
  zero com a chave `tela_avisos` desligada). Quem for mexer nela parte do 131.

### O aviso interno com o nome novo (sql/110, DEC-225)

- `sql/110`: 22 funções recriadas só com a troca do nome da chave do texto do aviso interno (do nome antigo, o do mensageiro, para
  `aviso_equipe`, que os workflows 04, 29, 31 e 40 mandam ao 02), o rótulo `email` em `central_sessoes.como` para a
  entrada pela senha + o código e os comentários (de 7 colunas e tabelas também, e a descrição da chave
  `chatwoot_contatos_antigos`). Entre elas estão a `rx_central` e a
  `rx_central_ia`, que também estavam no 109: quem for mexer nessas 22 parte do 110.

### As perguntas antes de agendar com o Reservio (sql/202, DEC-375)

`cadastro.func_preconsulta_reservio` (a chave própria, vazia = desligada para todas), `perguntas_preconsulta.reservio_servico_id`
(a pergunta de um serviço do Reservio), `rx_preconsulta_reservio_ligada` e `rx_preconsulta_reservio_perguntas`. Quem lê: o 10
(`perguntas_preconsulta`) e o 12 ("Ler integração (assistente)"); quem grava as respostas: o 12 (`marcar`), em
`respostas_preconsulta`. A chave e o serviço na pergunta só mudam pelo banco até a tela do painel sair.

### A chave interna com o nome novo (sql/203, DEC-376)

- `sql/203` (o Pacote C da #265): a coluna `cadastro.token_autoedicao` passa a `chave_interna` e o índice a
  `cadastro_chave_interna_idx`; o valor de cada clínica não muda. 16 funções recriadas só com o nome novo
  (`rx_cadastro_campos_pessoais`, `rx_cadastro_painel_aberto`, `rx_cadastro_sem_token`, `rx_central_cliente`,
  `rx_central_ficha_completa`, `rx_conta_confirmar_ind`, `rx_pagamento_asaas_painel`,
  `rx_painel`, `rx_painel_aberto`, `rx_painel_cliente`, `rx_painel_codigo_criar`, `rx_painel_codigo_usar`,
  `rx_painel_preparar`, `rx_painel_so_baixar` e `rx_painel_token`): quem for mexer nelas parte do 203. A chave segue
  secreta pelo nome: a `rx_leitura_coluna_secreta` (a leitura do orquestrador) e a `rx_central_ia_fora` (a IA da
  Central) ganharam a `chave_interna`, que a regra do "token" deixava de pegar.

### O comentário da rx_painel_token (sql/204, DEC-384)

- `sql/204`: só o comentário da `rx_painel_token(text)`, que o `sql/203` deixou citando `token_autoedicao`, passa a citar a
  `chave_interna`. A função não muda.

### A falha do e-mail de cobrança que ficou sem ir ao Asaas (sql/208, DEC-391)

- `sql/208`: a `rx_central_falha_feita(workflow, tipo)` dá a falha aberta como feita quando o trabalho dela foi feito: a
  sequência de sucessos vai a 3 na hora, e o 01 (`rx_central_falhas_vigiar`) fecha a falha na hora seguinte, com o
  "Voltou a funcionar" uma vez (DEC-349). Quem chama: o 24 ("Fechar falha do e-mail (central)"), quando o e-mail de
  cobrança da clínica, que tinha ficado sem ir ao Asaas sem o endereço vindo do banco, chega lá.
- `sql/214` (DEC-397): a falha feita guarda o momento (`central_falhas_estado.feita_em`), que nada zera; o 01 fecha a
  falha cujo `feita_em` vem depois da última vez que ela falhou, mesmo se outra falha do 24 zerou a sequência no meio.
- `sql/215` (DEC-398): saem a `rx_teste_fechar` e a `rx_teste_aberto` (`sql/193`); o 23 e o 24 já não as chamavam, e
  nenhuma clínica tinha o teste aberto. Não apaga dado.

### A clínica de teste da cobrança apagada (sql/207, DEC-391)

- `sql/207`: a `rx_clinica_apagar` (a cópia do `sql/078`; quem for mexer nela parte do 207) deixa a
  `central_config.cobranca_teste_cliente` vazia quando ela aponta para a clínica apagada, com a linha
  `cobranca_teste_cliente` no `central_registro` (o "antes" e o motivo), e devolve `cobranca_teste_limpa`. Quem chama:
  o 25 (a exclusão do fim do teste), o 31 (o fim do contrato) e a Central ("Excluir agora", pela `rx_clinica_apagar_ja`).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-570](../decisoes.md#dec-570) · `sql/333`: a coluna `cadastro.entrada_bloqueada_em` e a `rx_central_entrada`; refeita a `rx_painel_aberto` e, só no trecho, a `rx_central_niveis`, a `rx_central_ia_acoes` e a `rx_central_tela_cliente_ind`
- [DEC-569](../decisoes.md#dec-569) · `sql/332`: a regra do nome da clínica (as `rx_nome_*`, a `rx_clinica_da_casa` e o gatilho `cadastro_nome_conferir`) e a `rx_email_temporario`; refeitas a `rx_central_nome`, a `rx_conta_pedir`, a `rx_conta_minimo`, a `rx_central_validar` e a `rx_painel_equipe_convidar`
- [DEC-568](../decisoes.md#dec-568) · `sql/322`: a tarefa `confirmar` na `integracao_pendencias` e na `rx_integracao_limpar`
- [DEC-567](../decisoes.md#dec-567) · `sql/321`: a `rx_agenda_travar`, o gatilho `agendamentos_horario_conferir` e, só no trecho, a `rx_agenda_remarcar`, a `rx_agenda_importar` e a `rx_agenda_cancelamento_desfazer`
- [DEC-553](../decisoes.md#dec-553) · `sql/320`: a `rx_central_whatsapp_gravar`, a `rx_central_tela_inicio_base` e a `rx_central_validar`, só no trecho
- [DEC-552](../decisoes.md#dec-552) · `sql/319`: a coluna `central_falhas.motivo` e a `rx_central_falha_registrar` com o motivo
- [DEC-557](../decisoes.md#dec-557) · `sql/328`: a `rx_mensagem_sem_confirmacao` (o "Precisa de você" quando o remetente não confere)
- [DEC-555](../decisoes.md#dec-555) · `sql/327`: a linha da `remarcacao_avisos` sai com os dados da clínica e com o paciente excluído
- [DEC-535](../decisoes.md#dec-535) · `sql/311`: a `rx_maria_saida_resultado` só encerra com o corpo da Maria
- [DEC-530](../decisoes.md#dec-530) · `sql/307`: a `rx_crm_fontes_novas`, e a saída da Maria só apaga o que é de antes dela; o `maria_bloqueados.desde` é a hora da saída
- [DEC-538](../decisoes.md#dec-538) · `sql/314`: a `rx_conta_confirmar_ind` com uma trava por WhatsApp e o cadastro travado antes do código
- [DEC-537](../decisoes.md#dec-537) · `sql/313`: a `rx_cadastro_novo` passa do CLI-999 sem cortar
- [DEC-536](../decisoes.md#dec-536) · `sql/312`: a `rx_conta_pedir_ind` trava a linha do cadastro e espera a limpeza
- [DEC-618](../decisoes.md#dec-618) · `sql/373`: a `rx_crm_item` lê a origem do cadastro de quem já criou a conta
- [DEC-617](../decisoes.md#dec-617) · `sql/372`: a `rx_aviso_nao_saiu` e a `rx_remarcacao_aviso_marcar` que a chama
- [DEC-616](../decisoes.md#dec-616) · `sql/368`: a `rx_politica_vigente` na v50
- [DEC-615](../decisoes.md#dec-615) · `sql/367`: a `rx_remarcacao_aviso_texto` recebe também a consulta e diz o paciente e a clínica; a `_agendar`, a `_previa` e a `_pegar` refeitas. Quem for mexer nelas parte do 367
- [DEC-604](../decisoes.md#dec-604) · `sql/364`: a `rx_clinica_sinais` e a `rx_central_clinicas_parando`; a `rx_central_tela_inicio` e a `rx_central_tela_cliente` refeitas. Quem for mexer nelas parte do 364
- [DEC-602](../decisoes.md#dec-602) · `sql/365`: a `rx_aceite_texto` e a `rx_aceite_versao` (o texto da caixa do WhatsApp de cada versão, e o caminho de volta); a `rx_maria_evento` e a `rx_conta_pedir_ind` refeitas. Quem for mexer nelas parte do 365. `sql/366`: a `rx_politica_vigente` na v49
- [DEC-601](../decisoes.md#dec-601) · `sql/363`: a coluna `cadastro.func_falta`, a `rx_painel_campos` com o botão novo, o tipo `falta` da `relacionamento_envios` e o desligar ao descer de plano; a `rx_central_ia_prompt` com os lugares de hoje (quem for mexer nela parte do 363)
- [DEC-600](../decisoes.md#dec-600) · `sql/362`: a coluna `remarcacao_avisos.tipo`, as `rx_cancelamento_aviso_*`, a `rx_de_clinica` e a `rx_remarcacao_aviso_pegar` com o aviso de cancelamento
- [DEC-582](../decisoes.md#dec-582) · `sql/345`: os marcos `agenda` e `codigo`, a `rx_clinica_parou` e o selo `parou` na `rx_crm_pessoas`
- [DEC-599](../decisoes.md#dec-599) · `sql/361`: a `rx_consulta_nova_livres`
- [DEC-597](../decisoes.md#dec-597) · `sql/361`: a coluna `agendamentos.presenca_equipe_em` (igual à `presenca_em` quando quem marcou foi a equipe) e a ação `agenda_presenca`
- [DEC-577](../decisoes.md#dec-577) · `sql/344`: a `rx_painel_campos_so_dono` com o link de pagamento, e a `rx_painel_pode` só no trecho do tipo de consulta
- [DEC-576](../decisoes.md#dec-576) · `sql/343`: a `rx_central_pede_senha`, e a `rx_central` só no trecho da senha
- [DEC-575](../decisoes.md#dec-575) · `sql/342`: o limite do dia por conversa (`rx_conversa_no_limite`, `rx_conversa_limite_equipe`) e o das consultas futuras (`rx_agenda_no_limite`)
- [DEC-573](../decisoes.md#dec-573) · `sql/341`: o limite da entrada por pessoa e IP (`rx_painel_codigo_limite`, `rx_painel_rede_conhecida`, `rx_central_bloqueado_geral`) e a coluna `painel_desafios.ip`
- [DEC-561](../decisoes.md#dec-561) · `sql/330`: os Termos v20 na `termos_versoes` e a Política v48 na `rx_politica_vigente`
- [DEC-547](../decisoes.md#dec-547) · `sql/317`: a coluna `agendamentos.lembrete_antes`, e o gatilho do horário anterior zera os lembretes na remarcação da equipe
- [DEC-548](../decisoes.md#dec-548) · `sql/318`: a `rx_paciente_excluir` tira da fila da API o que esperava
- [DEC-539](../decisoes.md#dec-539) · `sql/315`: a `rx_politica_vigente` na v47; o cadastro não concluído sai aos 12 meses
- [DEC-534](../decisoes.md#dec-534) · `sql/310`: a `rx_politica_vigente` na v46
- [DEC-528](../decisoes.md#dec-528) · `sql/305`: saem as 3 tabelas `retomada_*`, 11 funções e duas chaves do e-mail a quem parou o cadastro; a `rx_politica_vigente` na v45
- [DEC-526](../decisoes.md#dec-526) · `sql/303`: sai o que não é usado na conversa com a Maria (o `mensagem.pedido` e o canal `evento` da `aviso_saida`)
- [DEC-525](../decisoes.md#dec-525) · `sql/302`: a chave `aviso_negocio` passa a `SIM`, e a `rx_aviso_sair` e a `rx_aviso_do_02` deixam o WhatsApp que caiu e o pedido de saída com o 02; o canal `evento` da `aviso_saida` sai de uso
- [DEC-520](../decisoes.md#dec-520) · `sql/298`: a `rx_aviso_tipos`, a `aviso_saida`, a chave `aviso_negocio` e as funções da rota e do e-mail de emergência
- [DEC-410](../decisoes.md#dec-410) · `sql/225`: a `maria_estado_registro`, a chave `maria_estado` (ligada pelo `sql/227`), a chave de leitura da Maria (`rx_maria_estado_chave_nova`), a `rx_maria_estado` (só leitura, campos fixos) e a `rx_maria_estado_pedido` (o 49); a limpeza de 90 dias no 03
- [DEC-415](../decisoes.md#dec-415) · `sql/228`: a `rx_maria_estado_pedido` com a trava do limite geral e a do código (a conta e o registro juntos)
- [DEC-391](../decisoes.md#dec-391) · `sql/207`: a `rx_clinica_apagar` limpa a `central_config.cobranca_teste_cliente` quando ela aponta para a clínica apagada; `sql/208`: a `rx_central_falha_feita`, a falha do e-mail do 24 que fecha quando o e-mail da clínica chega ao Asaas
- [DEC-384](../decisoes.md#dec-384) · `sql/204`: o comentário da `rx_painel_token` com a `chave_interna`
- [DEC-376](../decisoes.md#dec-376) · `sql/203`: a coluna `cadastro.chave_interna` (era `token_autoedicao`, o Pacote C da #265), o índice, as 16 funções e a chave secreta na leitura do orquestrador e na IA da Central
- [DEC-375](../decisoes.md#dec-375) · `sql/202`: a chave `func_preconsulta_reservio` (desligada), a pergunta de um serviço do Reservio e as duas funções
- [DEC-370](../decisoes.md#dec-370) · `sql/201`: a `rx_remarcacao_livres` sem o "LIMIT 400" (que não cortava nada) e sem teto
- [DEC-366](../decisoes.md#dec-366) · `sql/200`: a `remarcacao_avisos`, as colunas `agendamentos.inicio_anterior` e `inicio_mudou_em` (gatilho), o índice único de um aviso esperando por consulta, as `rx_remarcacao_aviso_*` do aviso ao paciente, a `rx_remarcacao_livres` (os horários livres) e a `rx_painel_acao_nivel` com as duas leituras novas
- [DEC-014](../decisoes.md#dec-014) · Liga/desliga por clínica e por médico
- [DEC-015](../decisoes.md#dec-015) · O banco só acrescenta; SQL aplicado nunca é editado
- [DEC-016](../decisoes.md#dec-016) · Código do paciente curto e aleatório
- [DEC-020](../decisoes.md#dec-020) · Clínica de teste interna dentro da produção
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-064](../decisoes.md#dec-064) · Plano e cobrança pela Central: fila do Asaas, foto diária, preço especial com combinado
- [DEC-065](../decisoes.md#dec-065) · Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo
- [DEC-024](../decisoes.md#dec-024) · SAIR e "não contatar"
- [DEC-027](../decisoes.md#dec-027) · Mensagens de relacionamento só para quem já conversou
- [DEC-032](../decisoes.md#dec-032) · Avisos de eventos para o sistema da clínica
- [DEC-033](../decisoes.md#dec-033) · Envio de mensagens pedido pela API
- [DEC-035](../decisoes.md#dec-035) · Nome com e sem acento
- [DEC-036](../decisoes.md#dec-036) · Juntar e editar pacientes
- [DEC-037](../decisoes.md#dec-037) · Excluir paciente a pedido
- [DEC-038](../decisoes.md#dec-038) · Fim do teste ou do contrato apaga todos os dados da clínica
- [DEC-045](../decisoes.md#dec-045) · Datas guardadas como texto: não migrar
- [DEC-050](../decisoes.md#dec-050) · Datalog da demonstração: temporário e separado
- [DEC-051](../decisoes.md#dec-051) · Prazos de guarda que o sistema aplica
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos
- [DEC-054](../decisoes.md#dec-054) · Entrada na Central: senha + código do app Senhas (substituída pela DEC-062)
- [DEC-062](../decisoes.md#dec-062) · Entrada na Central simplificada: e-mail + senha + código (o código vai ao e-mail de cadastro desde a DEC-186)
- [DEC-091](../decisoes.md#dec-091) · Link de pagamento fixo, marcação de "paga" e filtro de não pagas
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-099](../decisoes.md#dec-099) · Link de pagamento para a consulta marcada pela equipe, só quando ela pede
- [DEC-093](../decisoes.md#dec-093) · Importação da agenda por planilha, no molde da DEC-040
- [DEC-472](../decisoes.md#dec-472) · Sai a `rx_onboarding_preparar` (`sql/270`), com o workflow 22; nenhuma coluna nem dado sai
- [DEC-329](../decisoes.md#dec-329) · A planilha também aceita a consulta sem telefone; o gatilho que liga o lembrete quando o telefone chega (`sql/175`)
- [DEC-473](../decisoes.md#dec-473) · Saem a `rx_contratacao_chave_nova`, a `rx_contratacao_link` e a `rx_central_falha_gravar`, que ninguém chama (`sql/271`); as colunas saíram na DEC-490
- [DEC-490](../decisoes.md#dec-490) · `sql/280`: saem do `cadastro` a `contratacao_chave_hash` e a `contratacao_chave_ate`
- [DEC-328](../decisoes.md#dec-328) · A importação da agenda aceita o arquivo .ics; a consulta sem telefone entra sem paciente e sem lembrete (`sql/174`)
- [DEC-095](../decisoes.md#dec-095) · Central com Face ID (passkey): substituída pela DEC-109
- [DEC-109](../decisoes.md#dec-109) · Central sem Face ID: "Lembrar este aparelho" depois da senha + código, como no painel
- [DEC-103](../decisoes.md#dec-103) · Botão "Agenda por médico": o modo médicos só liga com ele; quem já usava foi ligado
- [DEC-104](../decisoes.md#dec-104) · A IA dos pacientes remarca a mesma consulta (remarcar_agendamento)
- [DEC-105](../decisoes.md#dec-105) · Exclusões do titular ficam no fim do contrato; data do aceite num formato só; vaga da fila limpa
- [DEC-113](../decisoes.md#dec-113) · Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite
- [DEC-119](../decisoes.md#dec-119) · Webhook do Chatwoot assinado (observar → recusar), dono conferido no Chatwoot e chat do painel com a sessão de quem conversa
- [DEC-120](../decisoes.md#dec-120) · Asaas da RXSync: ciclo mantido depois da cobrança, cancelamento conferido, atraso por clínica, aviso respondido depois de gravar
- [DEC-121](../decisoes.md#dec-121) · A clínica que volta recomeça limpa; o contratado que para antes do go-live tem destino
- [DEC-122](../decisoes.md#dec-122) · IA da agenda: só a própria consulta, as regras da grade no banco; SQL novo falha rápido (lock_timeout)
- [DEC-123](../decisoes.md#dec-123) · Aviso à equipe que não saiu, uma retomada por mensagem, lembrete com 3 tentativas e a mesma regra do "parar"
- [DEC-125](../decisoes.md#dec-125) · Demonstração por link (substituída pela DEC-214)
- [DEC-145](../decisoes.md#dec-145) · IA da Central: o banco conduz a conversa e roda as ferramentas, filtro do "nunca" na leitura e na proposta, nada muda sem o Confirmar
- [DEC-146](../decisoes.md#dec-146) · Análise › Métricas: as 8 métricas, o MRR com o anual à vista dividido por 12 e o "Custo de IA" (desde a DEC-224, só o do assistente da Central)
- [DEC-147](../decisoes.md#dec-147) · Ficha da clínica: a pausa feita pelo painel e os envios das conversas
- [DEC-148](../decisoes.md#dec-148) · Entre os workflows, um código de uso único pedido ao banco; a IA nunca escolhe a clínica; sai a entrada "ações" do 13
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor (`sql/064`: a moldura dos e-mails do banco)
- [DEC-161](../decisoes.md#dec-161) · Credenciais (#94): chave da cifra no banco, `DEPLOY_TOKEN` como está; a seção 4 fica para depois
- [DEC-168](../decisoes.md#dec-168) · Cadastro da clínica: 5 anos depois do fim, saem os dados pessoais; ficam o código, as datas, o plano e os aceites
- [DEC-171](../decisoes.md#dec-171) · "Atendendo só no teste" ao abrir o painel e "Precisam de você" em Hoje (pedido de pessoa e urgência), com prazo de 30 dias
- [DEC-166](../decisoes.md#dec-166) · Teste grátis: libera tudo do Gestão e segue a jornada da P5
- [DEC-205](../decisoes.md#dec-205) · Excluir a clínica de verdade na hora só a pedido dela; sem o pedido, encerra hoje e desconecta na hora; a Central chama o 31 na hora
- [DEC-206](../decisoes.md#dec-206) · Congelar, renovar e reativar; a lista sem as que saíram; o cadastro numa folha só; conversas, agenda e pacientes por e-mail
- [DEC-209](../decisoes.md#dec-209) · `assistente_propostas`: a proposta de ajuste do assistente de gestão
- [DEC-213](../decisoes.md#dec-213) · O painel antigo sai por inteiro (a página de passagem, o aviso do `?t=` e as assinaturas antigas das funções)
- [DEC-214](../decisoes.md#dec-214) · As demonstrações por link saem: o `sql/102` apaga as 5 tabelas `demonstrac*`, as 10 funções, as 4 chaves e as linhas `43_codigo` e recria as funções da Central sem elas
- [DEC-215](../decisoes.md#dec-215) · `sql/103`: a `rx_central_clinicas` de novo, com o vencimento do anual à vista até o sugerido
- [DEC-219](../decisoes.md#dec-219) · Termos v9 e Política v24 (aplicam a DEC-195, a DEC-216 e a DEC-218); a chave `termos_v9` (`sql/105`); quem contratou numa versão mais nova que a de quem já é cliente segue nela
- [DEC-220](../decisoes.md#dec-220) · "Números que ela não responde" com até 3000 letras (antes, 300): painel, Central (`sql/106`) e workflows 13, 22 e 24; o 10 lê a lista longa (cenários com 200 números)
- [DEC-221](../decisoes.md#dec-221) · O projeto do antigo cliente Enterprise sai por inteiro: o `sql/107` recria a `rx_limpeza_prazos` sem a `demo_limpar` e apaga as 8 funções e as 5 tabelas `demo_*` (sem CASCADE, com conferência no fim)
- [DEC-223](../decisoes.md#dec-223) · Pix fora do Asaas: a coluna `cadastro.pagamento_fora_asaas` (`sql/108`) e a CLI-904 marcada, sem o aviso de atraso de 29/11
- [DEC-425](../decisoes.md#dec-425) · `sql/234`: a `rx_central_leads` com uma linha por clínica, a `rx_cadastro_conta_igual` sem a interna (o pedido do código não muda: o lead antigo do mesmo telefone vira o lead repetido da conta só depois do e-mail confirmado)
- [DEC-226](../decisoes.md#dec-226) · O Pix combinado marcado e desmarcado pela Central: o 04 grava `cadastro.pagamento_fora_asaas` pela `rx_central_pix_combinado` (`sql/111`)
- [DEC-224](../decisoes.md#dec-224) · A prospecção saiu por inteiro: o `sql/109` recria 15 funções da Central sem ela e passa o preço do token da OpenAI a 2 chaves da `central_config`; o `sql/112` (o último PR) apagou as 27 tabelas `prosp_*`, as funções, os 3 gatilhos, as sequências, as origens do cadastro, as 8 chaves, os avisos e o registro dela
- [DEC-225](../decisoes.md#dec-225) · Sem o nome antigo do mensageiro: a chave do aviso interno se chama `aviso_equipe` (`sql/110`), nos workflows, no verificador e nos cenários
- [DEC-237](../decisoes.md#dec-237) · Os Termos v10 (a BrasilAPI, o sslip.io e o Reservio no Anexo II); a chave `termos_v10` (`sql/115`); um e-mail só com a v9
- [DEC-259](../decisoes.md#dec-259) · A caixa do WhatsApp no `cadastro`, no `mini_teste` e no `pedidos_demonstracao`, a campanha (`utm_*`) no cadastro e o cadastro parado há 12 meses com os dados pessoais apagados pelo 03 (`sql/121`)
- [DEC-261](../decisoes.md#dec-261) · A `rx_maria_evento` de novo (`sql/123`): o lead novo entra na `maria_saida` sempre que a chave da Maria existir
- [DEC-276](../decisoes.md#dec-276) · `sql/132`: a chave `termos_v11`, a `rx_termos_vigente` com a v11, a `rx_termos_vigente_v10`, a `rx_termos_v11_data` e a `rx_central_termos_v11`
- [DEC-289](../decisoes.md#dec-289) · `sql/141`: saiu a `rx_retomada_reservar`, sem uso desde a DEC-282; a tabela das tabelas com as 82 de hoje
- [DEC-288](../decisoes.md#dec-288) · `sql/187`: a `rx_politica_vigente` com a v38 (a v37 aceita)
- [DEC-394](../decisoes.md#dec-394) · `sql/210`: a `rx_politica_vigente` com a v39 (a v38 aceita)
- [DEC-286](../decisoes.md#dec-286) · `sql/139`: a chave `termos_v12`, a `rx_termos_vigente` com a v12, a `rx_termos_vigente_v11`, a `rx_termos_v12_data` e a `rx_central_termos_v12`; as colunas `nome`, `email` e `whatsapp` da `aceites_documentos` e a `rx_conta_pedir` e a `rx_conta_confirmar` com os dados do pedido daquele código (a cláusula 1.3)
- [DEC-307](../decisoes.md#dec-307) · `sql/146`: a coluna `equipe_avisada` da `atendimento_chamados`, e `avisado_em` da `atendimento_chamados`, a `rx_chamado_juntar` e a `rx_chamado_registrar` com o motivo juntado (o detalhe novo no mesmo pedido da equipe, sem outro aviso; a urgência sempre avisa) e a `rx_chamados_painel` pela última atualização
- [DEC-310](../decisoes.md#dec-310) · `sql/157`: a `rx_conexao_numero` (o número que vai atender, escolhido no conectar, e o teste grátis por ele)
- [DEC-314](../decisoes.md#dec-314) · `sql/161`: a `rx_numero_reservado`, a `rx_conexao_numero` com a recusa do número reservado, a `rx_golive_numero_reservado` e o gatilho `cadastro_numero_reservado`
- [DEC-315](../decisoes.md#dec-315) · `sql/162`: a `rx_golive_parado` e o gatilho `cadastro_golive_limpar` (o go-live parado com o WhatsApp conectado)
- [DEC-316](../decisoes.md#dec-316) · `sql/163`: a `rx_calada_avisar` e a `rx_mensagem_reservar` de novo (a regra que cala avisa em Alertas)
- [DEC-319](../decisoes.md#dec-319) · `sql/166`: a `rx_espera_guardar` e a `rx_espera_conferir` (a mensagem que chega antes do go-live espera, `10_espera`)
- [DEC-320](../decisoes.md#dec-320) · `sql/167`: a hora do cancelamento nunca vazia, o `nome_paciente` da tarefa sem a consulta, a `rx_integracao_limpar` (pelo 03) e o gatilho, a `rx_integracao_pendencias` e a `rx_limpeza_prazos` de novo
- [DEC-293](../decisoes.md#dec-293) · `sql/145`: a `rx_chat_estado` com a fila parada nova (2 pedidos há mais de 10 minutos ou 1 há mais de 30, entre os das últimas 2 horas) e o `motivo` só para o servidor; a `rx_chat_queda_aviso` e a linha `44_chat_queda` da `estado_workflows` (o alarme do 44, uma vez por hora)
- [DEC-291](../decisoes.md#dec-291) · `sql/143`: a `base_legal` e a `base_legal_texto` do `chat_pedidos`, a `rx_chat_pedido_gravar` sem a caixa, a `rx_maria_evento` com a base legal do pedido do titular, a `rx_politica_vigente` na v31 e a `rx_leads_fontes` com a base legal; `sql/144`: o `chat.iniciado` na `maria_eventos` (o chat ligado do lado da RXSync, por último) e a descrição da chave
- [DEC-290](../decisoes.md#dec-290) · `sql/142`: os Termos sem chave; a `termos_versoes` e a `termos_avisos`, a `rx_termos_vigente` sem chave, a `rx_termos_vigente_clinica`, o aviso de 30 dias automático pelo 25 e a saída das chaves `termos_v7` a `termos_v12`, das funções e dos gatilhos delas (o envio automático, desligado pela DEC-501)
- [DEC-262](../decisoes.md#dec-262) · A chave `termos_v10` não é ligada sozinha: os Termos v10, v11 e v12 saem numa versão só, no passo 17
- [DEC-452](../decisoes.md#dec-452) · `sql/254`: a coluna `dias_parado` da `maria_saida` e refeitas a `rx_maria_gatilho_cliente` e a `rx_maria_saida_lote` (as do 252), a `rx_lead_chave` (a do 124) e a `rx_lead_resolver` (a do 125); quem for mexer parte do 254
- [DEC-451](../decisoes.md#dec-451) · `sql/253`: a linha `teste_volta` da `estado_workflows` (só datas), as `rx_agenda_dia_atende`, `rx_teste_volta_calcular`, `rx_teste_volta_aplicar`, `rx_teste_volta_rodada`, `rx_teste_volta_info`, `rx_fuso_valido`, `rx_teste_fim_marcado` e `rx_teste_espera_inicio` novas e um trecho a mais na `rx_central_cliente` (o `volta_depois_de`), na `rx_central_tela_cliente_ind` (a volta na ficha), na `rx_retomada_lote` e na `rx_retomada_maria_conectar` (remendo sobre a versão valendo)
- [DEC-450](../decisoes.md#dec-450) · `sql/252`: a `rx_maria_parado_vale` e refeitas a `rx_maria_gatilho_cliente` (a do 248), a `rx_maria_saida_lote` (a do 247) e a `rx_indicacao_bate` (a do 147); quem for mexer parte do 252
- [DEC-449](../decisoes.md#dec-449) · `sql/251`: mais 4 tipos na chave `maria_eventos` (só dado, sem função nova)
- [DEC-448](../decisoes.md#dec-448) · `sql/250`: a `rx_maria_telefone_formas` e refeitas a `rx_maria_telefone_dono` (a do 135), a `rx_maria_bloqueado` e a `rx_maria_pessoa_saiu` (as do 134; quem for mexer parte do 250)
- [DEC-447](../decisoes.md#dec-447) · `sql/249`: o `cliente.pagou` na chave `maria_eventos` (só dado, sem função nova)
- [DEC-441](../decisoes.md#dec-441) · `sql/248`: refeitas a `rx_maria_evento_cliente` (a do 135) e a `rx_maria_gatilho_cliente` (a do 191; quem for mexer parte do 248), e o gatilho `rx_maria_cliente` também em `asaas_ultimo_pagamento` e `pagamento_fora_asaas`
- [DEC-440](../decisoes.md#dec-440) · `sql/247`: a `rx_maria_tem_conta` e refeitas a `rx_maria_gatilho_mini_teste` (a do 122) e a `rx_maria_saida_lote` (a do 246; quem for mexer parte do 247)
- [DEC-438](../decisoes.md#dec-438) · `sql/246`: o estado `venceu` da `maria_saida`, a `rx_maria_saida_linha`, a `rx_maria_saida_resultado` de 3 (com o recebido da Maria) e refeitas a `rx_maria_saida_lote` e a `rx_central_leads`
- [DEC-260](../decisoes.md#dec-260) · A fila `maria_saida`, os gatilhos `rx_maria_*` no `cadastro`, no `mini_teste` e no `pedidos_demonstracao` e a chave `maria_eventos` (`sql/122`)
- [DEC-278](../decisoes.md#dec-278) · `sql/134`: a `maria_bloqueados`, a `maria_saiu_recebidos`, o gatilho `maria_saida_bloqueado`, a `rx_maria_pessoa_saiu`, a `rx_maria_saida_chave_nova` e as auxiliares `rx_maria_telefone_sha`, `rx_maria_bloqueado` e `rx_maria_ref_telefone`
- [DEC-266](../decisoes.md#dec-266) · O chat da Maria (`sql/125`): a tabela `chat_pedidos`, a `rx_chat_estado`, a `rx_chat_pedido_gravar` (o limite de 3 por WhatsApp por hora), a `rx_chat_atrasados` e o pedido do chat como lead; a `maria_eventos` não muda
- [DEC-268](../decisoes.md#dec-268) · `sql/126`: a `rx_lead_fref` (a marca do pedido do chat como `h-CHAT-NNN`) e o teto geral de 30 pedidos do chat por hora na `rx_chat_pedido_gravar`
- [DEC-269](../decisoes.md#dec-269) · `sql/127`: o índice `chat_pedidos_criado_ix`, a linha `45_teto` da `estado_workflows` e o `avisar` da `rx_chat_pedido_gravar` (o aviso do teto só na Central, no aparelho e no e-mail)
- [DEC-275](../decisoes.md#dec-275) · `sql/131`: a `rx_central_tela_inicio` com o `avisos_nao_lidos` (o número no botão Avisos da Central)
- [DEC-280](../decisoes.md#dec-280) · `sql/136`: a `conta_codigos`, as `rx_conta*`, a `rx_conta_minimo` e a entrada só com o e-mail e o código (o cadastro progressivo)
- [DEC-279](../decisoes.md#dec-279) · `sql/135`: a coluna `ocorrencia` da `maria_saida`, os gatilhos e as funções dos avisos das clínicas à Maria; hoje, ligados
- [DEC-282](../decisoes.md#dec-282) · A `rx_retomada_reservar` fica sem uso: a retomada saiu do workflow 10 (a função saiu no `sql/141`, DEC-289)
- [DEC-283](../decisoes.md#dec-283) · `sql/137`: a `rx_conta_pagar`, a `rx_cpf_cnpj_ok`, a `rx_dia_texto` e o `assinatura_escolher_plano` na lista do dono (o pagar do cadastro progressivo)
- [DEC-301](../decisoes.md#dec-301) · `sql/151` e `sql/152`: a `rx_painel_primeiro` e a `rx_painel_primeiro_extra` (o cadastro antigo no primeiro acesso), a `rx_conta_minimo` com o responsável técnico e a chave do painel a quem está no meio
- [DEC-285](../decisoes.md#dec-285) · `sql/138`: a `rx_politica_vigente`, a `rx_painel_primeiro`, a `rx_conta_pedir` com a Política v30 e o `primeiro_acesso` no `termos_estado` e a `rx_conta_limpar` na limpeza de todo dia (o contratar e o primeiro acesso)
- [DEC-331](../decisoes.md#dec-331) · Conectou, responde (`sql/177`): `cadastro.pausa_conexao_em` (a parada pela desconexão, a única que a reconexão desfaz) e `cadastro.pausa_central_em` (a pausa de propósito da RXSync; no Merge, a das clínicas no ar paradas); a `rx_assistente_conexao_lote` na vigia do 23; a `rx_painel_pausa` com o motivo "desconectado"; a `rx_espera_guardar` com a mensagem da reconexão.
- [DEC-317](../decisoes.md#dec-317) · A pausa a pedido no `cadastro` (`pausa_pedido_em`, `sql/165`): a clínica retoma pelo painel a pausa que a Central fez a pedido dela; a regra única na `rx_painel_pode_retomar`
- [DEC-606](../decisoes.md#dec-606) · `sql/376`: a `rx_ia_escolher` devolve o modelo do Claude e o outro, de reserva; a marca "o Claude parou" e o texto do aviso
- [DEC-607](../decisoes.md#dec-607) · `sql/377`: o mini teste no Claude Haiku 5.5 e a Política v51 na `rx_politica_vigente`
- [DEC-309](../decisoes.md#dec-309) · `sql/156`: o consumo do cache de prompt da OpenAI na `central_ia_pedidos` (e no `central_registro.detalhe` da pergunta) e no `mini_teste`, só números
- [DEC-303](../decisoes.md#dec-303) · `sql/153`: as `retomada_*` e as `rx_retomada_*` (a retomada do cadastro por e-mail, o CP-6), desligadas
- [DEC-304](../decisoes.md#dec-304) · `sql/155`: a `cadastro_marcos`, os gatilhos e a `rx_central_cadastro_medicao` (a medição do cadastro progressivo em Crescimento, o CP-7)
- [DEC-321](../decisoes.md#dec-321) · `sql/168`: a `ia_uso`, as chaves `ia_claude_*`, as `rx_ia_*`, a `mudou_em` dos Termos, os Termos v14 (a Anthropic) e a Política v34.
- [DEC-322](../decisoes.md#dec-322) · `sql/169`: a `rx_termos_aceite_whatsapp` e o aceite da v14 pelo WhatsApp, confirmado pelo Jean.
- [DEC-297](../decisoes.md#dec-297) · `sql/147`: a `indicacoes`, os códigos no `cadastro` (com o gatilho), a chave `indicacao_ligada`, a autoindicação, o índice único da fila para a indicação e a Central (a `rx_central_indicacoes` e o Hoje, o Financeiro e a ficha por cima das `_ind`)
- [DEC-299](../decisoes.md#dec-299) · `sql/149`: o código no criar a conta, a conferência no pagar, o painel (a `rx_indicacao_painel`), os Termos v13 e a Política v32 (a `rx_conta_pedir`, a `rx_conta_confirmar` e a `rx_conta_pagar` por cima)
- [DEC-298](../decisoes.md#dec-298) · `sql/148`: os 15% e o mês grátis pela fila do 31, o pagamento no 30 e a rodada do dia (a `rx_asaas_pedidos_pegar` e a `rx_asaas_pedido_resultado` por cima)
- [DEC-326](../decisoes.md#dec-326) · `sql/173`: o `assistente_painel` e o `assistente_limite_dia` na `rx_recursos`, o assistente nascendo ligado, a descida sem desligá-lo, o "Desfazer" (`assistente_propostas` com os retratos) e a Política v36
- [DEC-332](../decisoes.md#dec-332) · `sql/178`: a `rx_ia_escolher` sem a `rx_ia_claude_termos_ok` (a `ia_claude_todas` basta para todas as clínicas) e a descrição da chave
- [DEC-330](../decisoes.md#dec-330) · `sql/176`: a coluna `cadastro.resumo_teste_frequencia`, a `rx_teste_jornada` com a frequência e a semana, o campo na Central (`rx_central_campos` e `rx_central_validar` por cima) e a CLI-914 no semanal
- [DEC-398](../decisoes.md#dec-398) · `sql/215`: saem a `rx_teste_fechar` e a `rx_teste_aberto` (não há mais teste aberto; o 23 e o 24 já não as chamavam)
- [DEC-399](../decisoes.md#dec-399) · `sql/216`: a `rx_clinica_nos_totais` (as clínicas de teste fora dos totais da Central)
- [DEC-401](../decisoes.md#dec-401) · `sql/217`: a `rx_central_falha_fecha_a_mao` e a ação `falha_feita_mao` da `rx_central_falhas` ("Já troquei no Asaas")
- [DEC-402](../decisoes.md#dec-402) · `sql/218`: a `rx_plano_nome`, a `rx_central_plano` e a `rx_central_situacao` (o plano e a situação mostrados)
- [DEC-455](../decisoes.md#dec-455) · `sql/256`: a `rx_maria_dias_da_semana`, a `rx_maria_dias_sem_uso`, a linha `44_parados`, `desde`, da `estado_workflows` e, refeitas, a `rx_maria_cobranca_atrasada`, a `rx_maria_gatilho_cancelamento`, a `rx_maria_parados`, a `rx_maria_saida_lote` e a `rx_maria_estado`
- [DEC-487](../decisoes.md#dec-487) · `sql/276`: a Política v43 na `rx_politica_vigente` e as chaves `crm_maria` e `crm_procurados` ligadas; a `crm_leads.do_site`; novas, a `rx_crm_contas` e a `rx_crm_sem_fonte`; refeitas (quem for mexer parte do 276), a `rx_crm_pessoas`, a `rx_crm_sincronizar`, a `rx_crm_limpar`, a `rx_crm_esquecer`, a `rx_crm_saiu_pela_maria` e a `rx_maria_ref_telefone`: um número por pessoa, e as anotações saem com o pedido
- [DEC-489](../decisoes.md#dec-489) · `sql/278`: a `rx_agenda_volta_em` e refeita a `rx_maria_estado` (quem for mexer parte do 278)
- [DEC-502](../decisoes.md#dec-502) · `sql/286`: a `cadastro.teste_encerrado_em` com o gatilho `rx_cadastro_teste_encerrado`, a `rx_parada_pela_conexao` (parada só pela desconexão) e a `rx_teste_ultimo_dia` (de que dia contam os 15 dias); mudadas só no trecho, a `rx_clinica_etapa_codigo`, a `rx_crm_pessoas`, a `rx_indicacao_rodada`, a `rx_central_tela_inicio_base`, a `rx_central_tela_dinheiro_ind` e a `rx_central_cliente`
- [DEC-517](../decisoes.md#dec-517) · `sql/297`: a `nfse_config` e a `rx_nfse`
- [DEC-516](../decisoes.md#dec-516) · `sql/296`: a `rx_asaas_pedido_criar` sem a oferta do Pix Automático
- [DEC-513](../decisoes.md#dec-513) · `sql/290`: saem as tabelas, as colunas e as chaves que ninguém lê
- [DEC-512](../decisoes.md#dec-512) · `sql/292`: a prova da volta que falha vira aviso
- [DEC-511](../decisoes.md#dec-511) · `sql/289`: a cópia do banco a cada 2 dias, a `copias_banco` e a `clinicas_exclusoes`
- [DEC-509](../decisoes.md#dec-509) · `sql/288`: saem a foto do dia, os dados do GitHub, os contatos antigos, o app autenticador e as funções que ninguém chama
- [DEC-504](../decisoes.md#dec-504) · `sql/287`: quem saiu do teste sem pagar é lead, a `saida_avisos` e a chave `maria_teste_acabou`
- [DEC-496](../decisoes.md#dec-496) · `sql/285`: o quadro e a coluna, o "Precisa de você" e a marca de versão
- [DEC-485](../decisoes.md#dec-485) · `sql/273` e `sql/275`: o CRM dos leads e a previsão
- [DEC-486](../decisoes.md#dec-486) · `sql/274`: a API do CRM com a Maria e o "pare" que apaga
- [DEC-483](../decisoes.md#dec-483) · `sql/272`: a `cadastro.cliente_desde` e a relação em Clientes
- [DEC-484](../decisoes.md#dec-484) · `sql/272`: a `rx_central_pagante` refeita, a `mensalidades_pagas` e a `receita_movimentos`
- [DEC-463](../decisoes.md#dec-463) · `sql/260`: a `rx_clinica_ja_pagou`, a `rx_relacao` (a regra única de "cliente"), a `rx_clinica_etapa_codigo` e refeita a `rx_maria_estado`
- [DEC-462](../decisoes.md#dec-462) · `sql/261`: a `emails_saida` e as `rx_email_*` e `rx_emails_*` do envio com prova
- [DEC-475](../decisoes.md#dec-475) · `sql/265`: as colunas `mini_teste.nome` e `aceite_whatsapp_politica` e refeitas a `rx_mini_teste_criar`, a `rx_mini_teste_reservar`, a `rx_leads_fontes`, a `rx_maria_evento`, a `rx_central_tela_funil_completo` e a `rx_politica_vigente` (quem for mexer parte do 265)
- [DEC-457](../decisoes.md#dec-457) · `sql/257`: a coluna `aviso_pendente`, a `rx_indicacao_mes_vale`, a `rx_indicacao_email_avisado` e refeita a `rx_indicacao_emails_reservar` (quem for mexer parte do 257)
- [DEC-454](../decisoes.md#dec-454) · `sql/255`: a `indicacao_emails`, o gatilho `indicacoes_email_trg`, a `rx_indicacao_email_texto`, a `rx_indicacao_emails_reservar` e a `rx_indicacao_email_gravar` (o e-mail do mês grátis)
- [DEC-428](../decisoes.md#dec-428) · `sql/237`: a `indicacao_fora`, a `rx_indicacao_fora`, o gatilho `indicacoes_fora_trg` e as funções da indicação que perguntam por ela
- [DEC-344](../decisoes.md#dec-344) · `sql/188`: a coluna `origem` do `chat_pedidos`, a `rx_chat_pedido_gravar` com a origem e a `rx_maria_evento` com a `origem.canal` `suporte`
- [DEC-429](../decisoes.md#dec-429) · O custo da IA em reais, mostrar e avisar (`sql/239`): Métricas com o custo de toda a IA do 08, cada provedor pelo seu preço (dólar por milhão de tokens por modelo e o `ia_dolar`), e o aviso `ia_custo_mes` quando o mês passa de R$ 300, uma vez por mês; nada é cortado
- [DEC-492](../decisoes.md#dec-492) · `sql/282`: as chaves `ia_nova` e `ia_nova_todas`, a `rx_ia_nova`, a `rx_ia_mini_teste_modelo`, a `rx_ia_escolher` com o modelo pela chave e o preço do Sonnet 5.6
- [DEC-430](../decisoes.md#dec-430) · O custo da IA sem nada de fora (`sql/240`): o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09 gravam na `ia_uso` pela `rx_ia_uso_registrar`; o Whisper pelo preço por minuto (`audio_segundos`)
- [DEC-435](../decisoes.md#dec-435) · A leitura de foto e PDF dos pacientes no `gpt-6-luna` (`sql/244`); se ela falhar, o atendimento segue e a pessoa recebe resposta
- [DEC-434](../decisoes.md#dec-434) · O áudio dos pacientes no `gpt-transcribe` (`sql/243`), com o preço por minuto e a duração lida no arquivo pelo "Medir o áudio"
- [DEC-501](../decisoes.md#dec-501) · `sql/284`: a `termos_aviso_automatico` em NAO; a `rx_termos_avisos_reservar` não reserva nada, e o aviso à mão entra pela `rx_termos_aviso_manual`
- [DEC-494](../decisoes.md#dec-494) · `sql/284`: os Termos v19 na `termos_versoes` e a Política v44 na `rx_politica_vigente`
- [DEC-493](../decisoes.md#dec-493) · `sql/283`: a `rx_ia_sem_resposta` (o "Precisa de você" quando a IA não responde o paciente) e a `rx_chamados_painel` sem a hora da volta quando a assistente não parou
- [DEC-437](../decisoes.md#dec-437) · O segundo arquivo ou áudio que a assistente não leu (`sql/245`): com o "Precisa de você" já resolvido, abre outro e avisa; a pessoa recebe resposta de novo, menos nos arquivos em sequência; e a falha em série da leitura (3 seguidas) avisa a RXSync na Central, uma vez por dia
