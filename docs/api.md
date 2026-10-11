# API para extensões (Projeto 1, Lote 5)

API da RXSync para os sistemas ligados a uma clínica **Enterprise** (hoje: o painel do Projeto 2 da Clínica Evoluir).
O Enterprise **nunca** acessa o banco da RXSync: tudo passa por aqui. Workflow **26 - Clientes - API para extensões**.

> Este documento descreve o **núcleo** (itens 33, 34, 35 e 36). Avisos de eventos (31) e envio de mensagens (32)
> entram em PRs seguintes.

## Endereço e formato

```
POST https://rxsync-n8n-e38038-187-127-49-110.sslip.io/webhook/api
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
- Criar e revogar (equipe da RXSync, no Adminer):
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
Chamadas **por dentro** ao painel (workflow 24), pelo mesmo endereço, Porteiro e conferência de token do painel:
as regras e o formato da resposta são os mesmos do painel.

| Ação | `dados` | Devolve |
|---|---|---|
| `configuracoes_ver` | — | `{ ok, plano, configuracoes }`: os campos editáveis do painel **menos os protegidos** (sem tokens, cobrança ou situação da conta) |
| `agenda_listar` | `de`, `ate` (ISO) | consultas e bloqueios do período (`data`) |
| `agenda_grade_listar` | — | grade semanal da clínica |
| `agenda_medicos_listar` | — | médicos, tipos de consulta e grades |
| `agenda_preconsulta_listar` | — | perguntas da pré-consulta |
| `agenda_feriados_ver` | — | feriados e configuração |
| `agenda_fila` | — | lista de espera |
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
| `agenda_grade_salvar`, `agenda_feriados_salvar` | grade da clínica e feriados |
| `agenda_medico_salvar`, `agenda_medico_ativo`, `agenda_grade_medico_salvar`, `agenda_medico_funcao` | médicos, grade e liga/desliga por médico |
| `agenda_tipo_salvar`, `agenda_tipo_ativo` | tipos de consulta |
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
do dono. Pela API: leia em `configuracoes_ver` e grave com `configuracoes_salvar` (`{"numeros_sem_ia": "11999990000,11988880000"}`).
