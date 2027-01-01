# API para extensões (Projeto 1, Lote 5)

API da RXSync para os sistemas ligados a uma clínica **Enterprise** (hoje, nenhum: o painel do Projeto 2 do antigo cliente Enterprise saiu com o projeto do antigo cliente Enterprise, DEC-221).
O Enterprise **nunca** acessa o banco da RXSync: tudo passa por aqui. Workflow **26 - Clientes - API para extensões**.

> Este documento descreve o núcleo (itens 33, 34, 35 e 36), os **avisos de eventos (31)** e o **envio de mensagens (32)**.

## Endereço e formato

```
POST https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io/webhook/api
Authorization: Bearer rx_<64 letras e números>
Content-Type: application/json

{ "acao": "<ação>", "dados": { ... } }
```

- A resposta é sempre JSON com `ok` (verdadeiro ou falso). Quando `ok` é falso, vêm também `erro` (código curto) e `mensagem` (texto em português).
- Datas e horas em ISO 8601 com fuso (ex.: `2026-10-15T10:00:00-03:00`). Telefones só com dígitos.

## Chave de acesso (item 36)

- Só para clínica com plano **Enterprise** e cadastro **ativo**. No máximo **2 chaves ativas** por clínica (para trocar sem parar).
- A chave inteira aparece **uma única vez**, na criação. O banco guarda só a versão embaralhada (SHA-256) e o começo da chave (`rx_` + 7 letras) para reconhecer qual é qual.
- Cada chave só enxerga **a própria clínica**: o cliente vem sempre da chave, nunca do pedido.
- Criar e revogar (equipe da RXSync): pela **Central** (API (Enterprise), no grupo Sistema, e ficha da clínica; chave `editar_chaves_api`; criar é nível 2, revogar é nível 3, e a chave inteira aparece uma vez só na tela, DEC-066). Com a chave da Central desligada, ainda dá no terminal do Postgres (Dokploy, projeto `rxsync`, serviço `n8n`, o contêiner `rxsync-pg`, aba de terminal, com `psql -U rxsync_n8n -d rxsync`):
  ```sql
  SELECT rx_api_chave_criar('CLIENTE-ID', 'Painel Enterprise');   -- devolve a chave inteira (guarde agora)
  SELECT rx_api_chave_revogar('rx_1234567');                      -- pelo começo da chave; devolve quantas revogou
  ```
- **Limites:** 60 chamadas aceitas por minuto e 5.000 por dia, por chave (colunas `limite_minuto` e `limite_dia` em `api_chaves`).
- **Registro:** toda chamada (aceita ou recusada) fica em `api_uso` (chave, ação, resultado, data) por **90 dias** (workflow 03 apaga).
- **Chave vazada (ou suspeita de vazamento): revogue na hora**, sem esperar: `SELECT rx_api_chave_revogar('rx_1234567');`
  (o começo da chave aparece em `SELECT prefixo, nome, ultimo_uso_em FROM api_chaves WHERE revogada_em IS NULL;`).
  A chave para de funcionar na chamada seguinte. Depois crie outra com `rx_api_chave_criar` e confira em `api_uso` o que
  a chave vazada fez.

## Erros

| HTTP | `erro` | Quando |
|---|---|---|
| 401 | `chave` | sem cabeçalho, formato errado, chave que não existe ou revogada |
| 403 | `plano` | clínica fora do plano Enterprise ou com o cadastro inativo |
| 429 | `limite` | passou do limite por minuto ou por dia |
| 400 | `acao` | ação que não existe na API |
| 400 | `dados` | dados faltando ou em formato errado |
| 200 | `painel` | o painel recusou o pedido (a `mensagem` diz o motivo, como no painel) |
| 500 / 502 | `interno` | falha passageira; tente de novo |

## Ações

### `paciente_consultar` (item 33)
Por código **ou** por telefone (compara DDD + 8 últimos dígitos, como todo o sistema; aceita máscara e o 55).
```json
{ "acao": "paciente_consultar", "dados": { "paciente_id": "P-7KQ3A" } }
{ "acao": "paciente_consultar", "dados": { "telefone": "11988887777" } }
```
Resposta: `{ "ok": true, "pacientes": [ ... ] }` (lista vazia se não achar; um telefone pode ter vários pacientes; até 20).
Cada paciente: `paciente_id`, `nome`, `telefone`, `criado_em`, `ultima_consulta` e `consultas` (as 200 mais recentes, sem bloqueios):
`id`, `inicio`, `fim`, `status`, `servico`, `medico_id`, `medico`, `tipo_consulta_id`, `tipo`, `criado_por` (`ia` ou `manual`),
`briefing`, `presenca_confirmada`, `pesquisa_nota`, `pesquisa_comentario` e `preconsulta` (`[{pergunta, resposta}]`, enquanto
existir: as respostas são apagadas 90 dias depois da consulta).

### Leitura da agenda e das configurações (item 34)
Chamadas **por dentro** ao painel (workflow 24), com um código de uso único que o 26 pede ao banco a cada chamada (DEC-148; o 26 não lê o token do painel):
as regras e o formato da resposta são os mesmos do painel.

| Ação | `dados` | Devolve |
|---|---|---|
| `configuracoes_ver` | — | `{ ok, plano, configuracoes }`: os campos editáveis do painel **menos os protegidos** (sem tokens, cobrança ou situação da conta) |
| `agenda_listar` | `de`, `ate` (ISO) | consultas e bloqueios do período (`data`) |
| `agenda_grade_listar` | — | grade semanal da clínica |
| `agenda_medicos_listar` | — | médicos, tipos de consulta e grades |
| `agenda_preconsulta_listar` | — | perguntas da pré-consulta |
| `agenda_feriados_ver` | — | feriados e configuração |
| `agenda_fila` | — | lista de espera (quem está aguardando ou recebeu oferta, até 100, da mais antiga para a mais nova): `nome`, `servico`, `preferencia`, `status` (`aguardando` ou `oferecida`), `criado_em`, `vaga_inicio` e os nomes `medico_preferido` (vazio = tanto faz; só aparece com agenda por médico e o médico ativo na agenda), `vaga_medico` e `vaga_tipo` (médico e tipo de consulta da vaga oferecida) |
| `agenda_avaliacoes` | — | respostas da pesquisa de satisfação, com o código do paciente (`paciente_id`) e as notas anteriores dele (`anteriores`: até 5, `{nota, respondida_em}`) |
| `agenda_documentos` | — | documentos lidos pela assistente |
| `indicadores` | `dias` (7, 30 ou 90) | números do período |

### Escrita na agenda e nas configurações (item 34)
Também pelo painel (workflow 24), com as **mesmas validações** da tela: os `dados` são os mesmos que o painel manda.
Uma recusa do painel volta como `{"ok": true, "data": {"ok": false, "erro": "..."}}` (agenda) ou `{"ok": false, "erro": "painel", "mensagem": "..."}`.

| Ação | O que faz |
|---|---|
| `configuracoes_salvar` | grava campos do painel de uma **lista fechada** (os mesmos que `configuracoes_ver` devolve, inclusive os botões `func_*` e os ajustes do relacionamento: `retorno_prazo_dias`, `reativacao_dias`, `relac_limite_dia`). Campo fora da lista = erro `dados` e **nada** é gravado |
| `agenda_criar`, `agenda_editar`, `agenda_cancelar` | marcar, remarcar e cancelar (a edição leva os campos completos da consulta, como no painel) |
| `agenda_excluir`, `agenda_excluir_cancelados` | excluir consulta cancelada (apaga as respostas da pré-consulta dela) |
| `agenda_visto` | marcar como vistas as consultas novas marcadas pela IA |
| `agenda_documento_excluir` | excluir um documento lido pela assistente |
| `agenda_grade_salvar`, `agenda_feriados_salvar` | grade da clínica e feriados (a grade sem nenhum horário só é gravada com `confirmar_vazia: true`; sem isso, `grade_vazia`) |
| `agenda_medico_salvar`, `agenda_medico_ativo`, `agenda_grade_medico_salvar`, `agenda_medico_funcao` | médicos, grade e liga/desliga por médico |
| `agenda_tipo_salvar`, `agenda_tipo_ativo` | tipos de consulta (o link de pagamento do tipo só muda pelo painel: o pedido com `link_pagamento` é recusado, e sem o campo o link fica como está, DEC-578) |
| `agenda_pergunta_salvar`, `agenda_pergunta_ativo` | perguntas da pré-consulta |

**Nunca passam pela API:** conta, assinatura, pagamento (`assinatura_*`) e o reenvio do link do painel.

**Campos protegidos** (não saem em `configuracoes_ver` e são recusados em `configuracoes_salvar`), porque dão acesso ou
desviam dados — uma chave vazada não pode virar acesso ao painel nem ao assistente do dono:
- **Acesso e dados:** `email` (recebe o link do painel), `telefone` (responsável), `dono_whatsapp`, `dono_pode_editar`,
  `assistente_dono_ativa` (assistente do dono) e `whatsapp_alerta` (recebe avisos com dados de pacientes);
- **Destinos externos dados ao paciente** (uma chave vazada não pode mandar pacientes para um site ou número falso):
  `link_agendamento`, `link_agendamento_ativo`, `telefone_urgencia`, `numero_reserva`, `link_privacidade` e
  `link_avaliacao_google`.

Esses 12 só mudam no painel.

### Números da equipe (item 35)
Já existe para toda clínica: o campo **`numeros_sem_ia`** (números separados por vírgula, só dígitos). Mensagens desses
números (e do `whatsapp_alerta`) **nunca** vão para a IA de pacientes. Os números de `dono_whatsapp` vão para o assistente
do dono quando a mensagem o chama pelo nome; o resto não é respondido. Pela API: leia em `configuracoes_ver` e grave com `configuracoes_salvar` (`{"numeros_sem_ia": "11999990000,11988880000"}`).

## Avisos de eventos (item 31)

A RXSync **avisa o sistema da clínica** (um endereço `https` dele) quando algo acontece. Workflow **27 - Clientes - Avisos
de eventos**. Só para clínica **Enterprise** ativa, com o endereço cadastrado pela equipe da RXSync.

### Eventos

| `evento` | Quando | `dados` |
|---|---|---|
| `agendou` | consulta nova confirmada (ou cancelada que voltou a confirmada) | `consulta` |
| `remarcou` | consulta confirmada mudou de horário, de médico ou de tipo (pelo painel, pela API, pelo assistente do dono ou pela IA, que remarca a mesma consulta desde a DEC-104) | `consulta` e `anterior` (`inicio`, `fim`, `medico_id`, `tipo_consulta_id`) |
| `cancelou` | consulta confirmada foi cancelada | `consulta` |
| `encaminhado` | a IA passou a conversa para a equipe | `conversa_id`, `tipo` (`urgencia` ou `atendimento`), `motivo` (resumo da IA), `paciente_ids` (códigos dos pacientes desse telefone) |
| `mensagem_equipe` | chegou mensagem de um número da equipe (`numeros_sem_ia` ou `whatsapp_alerta`) | `conversa_id`, `telefone_equipe`, `texto` |
| `mensagem_enviada` | uma mensagem pedida por `mensagem_enviar` saiu | `envio_id`, `chave`, `paciente_id`, `status`, `motivo` |
| `mensagem_nao_enviada` | uma mensagem pedida por `mensagem_enviar` não saiu (erro, expirada, pediu SAIR ou sem conversa) | `envio_id`, `chave`, `paciente_id`, `status`, `motivo` |
| `paciente_juntado` | a clínica juntou dois cadastros do mesmo paciente (o de `juntado_de` deixou de existir) | `paciente_id` (o que ficou), `juntado_de` |
| `paciente_excluido` | a clínica excluiu um paciente a pedido dele (LGPD) | `paciente_id` |

- `consulta`: `id`, `paciente_id`, `inicio`, `fim` (ISO 8601 no fuso da clínica), `status`, `medico_id`, `medico`, `tipo_consulta_id`, `tipo`.
  **Sem nome nem telefone do paciente**: busque com `paciente_consultar` (pelo `paciente_id`).
- Bloqueios de horário não geram aviso. Consulta **apagada** (não cancelada) também não.
- `origem` diz quem causou: `ia`, `painel`, `api` (esta API), `assistente` (assistente do dono), `reservio`, `equipe` ou `sistema`
  (não identificado). O que o seu sistema fez pela API volta com `origem: "api"`: ignore se quiser.
- **A `origem` é só informativa. Não serve como garantia de segurança:** ela é um rótulo informado por quem gravou, não uma
  verificação. Não use a `origem` para decidir permissão, autoria ou se um aviso é verdadeiro. **O que garante que o aviso veio
  da RXSync é a assinatura** (abaixo); o resto (quem fez, se a consulta ainda vale) confira pela API.

- **No plano Enterprise com avisos ligados, as mensagens dos números da equipe** (`numeros_sem_ia` e o `whatsapp_alerta`)
  **vão para o sistema da clínica** (`mensagem_equipe`, com o texto). Cadastre nesses campos só números da equipe.

### O que chega

```
POST <endereço da clínica>
Content-Type: application/json
x-rxsync-aviso: av_<32 letras e números>
x-rxsync-evento: agendou
x-rxsync-assinatura: t=<momento em segundos>,v1=<assinatura>

{"dados": {"consulta": {...}}, "evento": "agendou", "origem": "ia", "aviso_id": "av_...", "tentativa": 1, "ocorrido_em": "..."}
```

- **Responda 2xx** (qualquer corpo) em até 10 segundos. Outra resposta, ou nenhuma, = falha.
- **Novas tentativas:** 1 min, 5 min, 30 min, 2 h, 6 h e 12 h depois de cada falha (6 novas tentativas, cerca de 21 horas). Depois
  disso a RXSync desiste e a equipe da RXSync é avisada.
- **Repetição:** o mesmo aviso pode chegar mais de uma vez (ex.: seu sistema gravou e demorou a responder). Use o **`aviso_id`**
  para ignorar o repetido. A ordem de chegada não é garantida: use `ocorrido_em`.

### Conferir a assinatura (obrigatório)

`v1` = HMAC-SHA256, em hexadecimal, com o **segredo** da clínica, sobre `t + "." + corpo cru` (o texto exato que chegou, antes de
ler como JSON). Recuse se não bater ou se `t` tiver mais de 5 minutos. Exemplo (Node.js):

```js
const crypto = require('crypto');
function avisoValido(corpoCru, cabecalho, segredo) {
  const p = Object.fromEntries(String(cabecalho || '').split(',').map(x => x.split('=')));
  const esperado = crypto.createHmac('sha256', segredo).update(p.t + '.' + corpoCru).digest('hex');
  return !!p.v1 && p.v1.length === esperado.length
    && crypto.timingSafeEqual(Buffer.from(esperado), Buffer.from(p.v1))
    && Math.abs(Date.now() / 1000 - Number(p.t)) <= 300;
}
```

### Ligar, trocar e desligar (equipe da RXSync)

Pela **Central** (ficha da clínica, chave `editar_avisos_eventos`, nível 2; o segredo aparece uma vez só na tela). Com a chave desligada, ainda dá no terminal do Postgres (Dokploy, projeto `rxsync`, serviço `n8n`, o contêiner `rxsync-pg`, aba de terminal, com `psql -U rxsync_n8n -d rxsync`):

```sql
SELECT rx_aviso_destino_definir('CLIENTE-ID', 'https://sistema-da-clinica/avisos');  -- devolve o segredo (whsec_...), uma vez só
SELECT rx_aviso_destino_desligar('CLIENTE-ID');                                    -- para de registrar e de enviar
SELECT evento, origem, status, tentativas, ultimo_status, ultimo_erro, criado_em
  FROM avisos_saida WHERE cliente_id = 'CLIENTE-ID' ORDER BY id DESC LIMIT 20;    -- o que saiu e o que falhou
```

- Só `https`, só clínica ativa do Enterprise (ou a clínica interna da RXSync). **Segredo vazado: defina de novo** (gera outro na
  hora; o antigo deixa de valer no próximo aviso).
- O endereço e o segredo **nunca** aparecem no painel nem nesta API.
- A fila é apagada **30 dias** depois do evento (workflow 03).
- **Receptor de teste** (só para a clínica interna, RX-TESTE-INTERNA):
  `SELECT rx_aviso_destino_definir('RX-TESTE-INTERNA', 'https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io/webhook/avisos-teste');`
  Ele confere a assinatura e guarda o que chegou em `avisos_teste_recebidos` (`assinatura_ok`), apagado em 7 dias.
- **À prova de falha:** o gatilho da agenda nunca impede gravar uma consulta. Se o registro do aviso falhar, a consulta é
  gravada e o erro fica só no log do banco.

## Envio de mensagens (item 32)

O sistema da clínica pede, e a RXSync envia a mensagem pelo WhatsApp da clínica. Workflow **28 - Clientes - Envio de
mensagens**.

### `mensagem_enviar`
```json
{ "acao": "mensagem_enviar", "dados": { "paciente_id": "P-7KQ3A", "texto": "Seu exame chegou. Pode retirar na recepção.", "chave": "pedido-123" } }
{ "acao": "mensagem_enviar", "dados": { "telefone": "11988887777", "texto": "..." } }
```
- `paciente_id` **ou** `telefone` (DDD + 8 finais, como no resto do sistema). `texto`: até **1.000 caracteres**, só texto, enviado
  **exatamente** como veio (sem rodapé). `chave`: opcional (até 80 letras, números, `_ . : -`); **o mesmo `chave` em até 24 horas
  não envia de novo** e devolve o mesmo envio, com `"repetido": true`.
- Resposta: `{ "ok": true, "envio_id": "msg_...", "status": "na_fila" }`. A mensagem **entra numa fila**; não sai na hora.
- Recusas: `400 dados` (texto, telefone ou chave); `404 paciente` (código que não é desta clínica); **`409 nao_contatar`**
  (o paciente pediu para não receber mensagens, SAIR); **`429 limite`** (limite do dia, abaixo).

### Regras do envio
- **Só para quem já tem conversa** no WhatsApp da clínica. Sem conversa: `recusada`.
- **Das 8h às 20h** no fuso da clínica, todos os dias (inclusive feriados). Fora disso, espera.
- **Limite: 200 pedidos por dia** (50 por dia nas 2 primeiras semanas de uso), contados no pedido. **No máximo 30 envios por
  hora**, e **1 a 3 minutos** entre as mensagens que a clínica inicia (somando os avisos automáticos de retorno e convites):
  nunca duas com menos de 90 segundos.
- **Quem pediu SAIR** é recusado no pedido e conferido de novo na hora de enviar.
- **Erro no envio não tenta de novo** (a mensagem pode ter chegado; repetir mandaria duas vezes): fica `erro`. **O que não sai
  em 24 horas** fica `expirada`.
- Quando o paciente responde, **a assistente fica em pausa** naquela conversa pelo tempo de "Pausa quando a equipe responde"
  do painel: a mensagem da API conta como mensagem da equipe.
- Conta no uso de mensagens do mês. O texto é apagado do banco assim que o pedido termina; o pedido (sem o texto), em 90 dias.

### `mensagem_consultar`
```json
{ "acao": "mensagem_consultar", "dados": { "envio_id": "msg_..." } }
{ "acao": "mensagem_consultar", "dados": { "chave": "pedido-123" } }
```
Resposta: `{ "ok": true, "envio": { "envio_id", "chave", "paciente_id", "status", "motivo", "criado_em", "enviado_em" } }`, com
`status` = `na_fila`, `enviando`, `enviada`, `erro`, `expirada` ou `recusada`. `404 envio` se não achar. O resultado também chega
pelos avisos de eventos (`mensagem_enviada` / `mensagem_nao_enviada`), se a clínica tiver avisos ligados.
