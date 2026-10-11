# API para extensões (Projeto 1, Lote 5)

API da RXSync para os sistemas ligados a uma clínica **Enterprise** (hoje: o painel do Projeto 2 da Clínica Evoluir).
O Enterprise **nunca** acessa o banco da RXSync: tudo passa por aqui. Workflow **26 - Clientes - API para extensões**.

> Este documento descreve o **núcleo** (itens 33, 34 em leitura e 36). Escrita na agenda e números da equipe (34 e 35),
> avisos de eventos (31) e envio de mensagens (32) entram em PRs seguintes.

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
| `configuracoes_ver` | — | `{ ok, plano, configuracoes }`: só os campos editáveis do painel (sem tokens, cobrança ou situação da conta) |
| `agenda_listar` | `de`, `ate` (ISO) | consultas e bloqueios do período (`data`) |
| `agenda_grade_listar` | — | grade semanal da clínica |
| `agenda_medicos_listar` | — | médicos, tipos de consulta e grades |
| `agenda_preconsulta_listar` | — | perguntas da pré-consulta |
| `agenda_feriados_ver` | — | feriados e configuração |
| `agenda_fila` | — | lista de espera |
| `agenda_avaliacoes` | — | respostas da pesquisa de satisfação |
| `agenda_documentos` | — | documentos lidos pela assistente |
| `indicadores` | `dias` (7, 30 ou 90) | números do período |

Nada que grava, nem conta, assinatura ou pagamento, passa pela API neste núcleo.
