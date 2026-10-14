# Sistema (workflows 00 a 03)

[← Mapa](README.md)

Os workflows que sustentam os outros: publicação do SQL, alerta de falha, avisos internos no Telegram e limpeza diária.
Junto vem o caminho de publicação pelo GitHub Actions, que é o que leva este repositório para o n8n e o banco.

| Nº | Workflow | Dispara | Banco | Chama | Serviços externos |
|---|---|---|---|---|---|
| 00 | Sistema - Aplicar SQL (GitHub) | webhook `POST /aplicar-sql` (GitHub Actions) | `rx_aplicar_sql` → `deploy_sql`, `config_segredos` | — | GitHub (quem chama) |
| 01 | Sistema - Alerta de erro | falha em qualquer workflow (gatilho de erro do n8n) | — | — | Telegram |
| 02 | Sistema - Notificações no Telegram | webhook `POST /notificar` (os workflows) e `POST /notificar-github` (GitHub Actions) | lê `config_segredos` (token do GitHub) | — | Telegram |
| 03 | Sistema - Limpeza de dados | todo dia às 3h13 (Brasília) | apaga em `respostas_preconsulta`, `agendamentos` (corta o briefing), `api_uso`, `relacionamento_envios`, `avisos_saida`, `avisos_teste_recebidos`, `api_envios` | — | — |

Todos os workflows, menos o 01, têm o 01 como "workflow de erro": quando um nó falha, o n8n chama o 01.

Os workflows chamam o 02 e uns aos outros pelo endereço público do n8n, `https://rxsync-n8n-e38038-187-127-49-110.sslip.io/webhook/...`
(definitivo, DEC-052). A conferência (`verificar.mjs`) recusa workflow com `n8n.rxsync.com.br`, que é de um n8n antigo.

## Publicação: do GitHub ao n8n e ao banco

```mermaid
flowchart LR
  PR[Merge na main] --> PUB[Action<br/>Publicar no banco e no n8n]
  PUB -->|1. workflow 00, se mudou| API[(API do n8n)]
  PUB -->|2. SQL novos, em ordem| W00[00 Aplicar SQL]
  W00 --> PG[(deploy_sql e<br/>o resto do banco)]
  PUB -->|3. workflows alterados| API
  BK[Action Cópia diária<br/>6h ou backup-agora] -->|lê os workflows| API
  BK -->|commit backup| MAIN[pasta n8n/ na main]
  BK -. publicação falhou .-> W02[02 Notificações]
```

| Origem | Destino | O que passa |
|---|---|---|
| Merge na `main` | Action "Publicar no banco e no n8n" | Roda quando muda algo em `n8n/` ou `sql/` (menos commits `[backup]`). |
| Action de publicação | workflow 00 | Cada arquivo de `sql/` com o cabeçalho `X-Deploy-Token`. O banco roda só o que ainda não rodou; se um falhar, para tudo e nenhum workflow é publicado. |
| workflow 00 | Postgres | `rx_aplicar_sql(token, arquivo, conteúdo)`: confere o token em `config_segredos`, roda o arquivo numa transação e anota em `deploy_sql` (devolve aplicado, já aplicado ou já aplicado com conteúdo diferente). |
| Action de publicação | API do n8n | Atualiza os workflows alterados (achados pelo `id`, ou pelo nome) e religa os que estão ativos. |
| Action "Cópia diária" | API do n8n → pasta `n8n/` | Às 6h, ou quando muda `.github/backup-agora`, copia todos os workflows para a `main` (commit `[backup]`). Apaga o arquivo de workflow que sumiu do n8n. |
| Action "Cópia diária" | workflow 02 | Se alguma publicação desde a última cópia falhou ou não terminou, não copia (para não gravar a versão velha por cima) e avisa em Alertas (`/notificar-github`). |
| Pull request | Action "Conferir pull request" | `scripts/verificar.mjs`: JSON válido, nomes únicos, ligações e referências `$('Nó')`, código que compila, ações do 24, nomes dos SQL e nenhum workflow apontando para o n8n antigo (`n8n.rxsync.com.br`). |

## 01 e 02: avisos no Telegram

```mermaid
flowchart LR
  ERR([Falha em qualquer workflow]) --> W01[01 Alerta de erro]
  W01 --> BS[Bot Sistema]
  BS -. falhou .-> BR[Bot reserva]
  WF([Workflows 10 a 41]) -->|categoria e texto| W02[02 Notificações]
  GH([GitHub Actions]) -->|token de deploy| W02
  W02 --> BOTS[Bots: Vendas, Clientes,<br/>Financeiro, Alertas,<br/>Suporte, Painel, Sistema]
  BOTS -. falhou .-> BR
```

| Origem | Destino | O que passa |
|---|---|---|
| Qualquer workflow que falha | workflow 01 | Nome do workflow, nó e mensagem de erro, e o link da execução. Não passa pelo 02 de propósito: se o 02 quebrar, as falhas continuam chegando. |
| workflow 01 | Telegram | Pelo bot Sistema; se ele falhar, pelo bot reserva. |
| Workflows | workflow 02 (`/notificar`) | `{categoria, texto}` com o cabeçalho de autenticação. Categoria desconhecida vai para Sistema; texto com mais de 4.000 letras é cortado. |
| GitHub Actions | workflow 02 (`/notificar-github`) | Só o texto. O token é conferido em `config_segredos` (`deploy_token`); a categoria é sempre Alertas. |
| workflow 02 | Telegram | Um bot por categoria; se o bot falhar, vai pelo bot reserva. |

**Quem manda em cada categoria:**

| Categoria | Workflows |
|---|---|
| vendas | 20 (cadastro novo), 40 (mini teste começou e terminou), 41 (pedido de demonstração) |
| clientes | 21, 22, 23 (go-live, ambiente de teste), 25 (teste grátis) |
| financeiro | 24 (pedidos de assinatura), 30, 31 |
| alertas | 10 (aviso que não chegou, franquia), 12 (agenda externa), 13 (erro do assistente), 23 (WhatsApp caiu ou voltou), 27 (aviso não entregue), 40 (teto do mini teste), GitHub |
| suporte | 24 (pedido de ajuda com a agenda), 41 (e-mail recebido) |
| painel | 24 (alterações feitas pela clínica no painel, na agenda e nos pacientes) |
| sistema | 25 e 31 (exclusão de dados) e qualquer categoria desconhecida |

## 03: limpeza de dados

```mermaid
flowchart LR
  T([Todo dia 3h13]) --> A[Respostas da pré-consulta<br/>90 dias depois da consulta]
  T --> B[Registro de uso da API<br/>90 dias]
  T --> C[Registro de avisos<br/>de relacionamento<br/>400 dias]
  T --> D[Fila de avisos de eventos 30 dias<br/>Receptor de teste 7 dias]
  T --> E[Pedidos de envio da API<br/>90 dias]
```

| Origem | Destino | O que passa |
|---|---|---|
| workflow 03 | `respostas_preconsulta` e `agendamentos` | Apaga as respostas de consultas que começaram há mais de 90 dias e corta do briefing o trecho "Pré-consulta: ...". |
| workflow 03 | `api_uso` | Apaga o registro de chamadas com mais de 90 dias. |
| workflow 03 | `relacionamento_envios` | Apaga o registro com mais de 400 dias (o convite para voltar olha até 365 dias para trás). |
| workflow 03 | `avisos_saida` e `avisos_teste_recebidos` | Apaga a fila com mais de 30 dias e o que o receptor de teste recebeu há mais de 7. |
| workflow 03 | `api_envios` | Apaga pedidos com mais de 90 dias que já terminaram. |

## Pontos de atenção

Só anotações; nada foi corrigido.

1. **Todos os bots do Telegram mandam para o mesmo chat.** Os 8 nós "Bot ..." do 02 e os 2 do 01 usam o mesmo destino
   e, hoje, a mesma credencial "Telegram account". A separação por bot só vale depois que cada nó receber a credencial
   do bot novo (está explicado na nota do 02).
2. **O 02 usa a credencial chamada "Evolution API" para autenticar o `/notificar`.** É só o nome da credencial
   (cabeçalho compartilhado), mas confunde quem procura onde a Evolution é usada.
3. **Limpezas fora do 03.** O mini teste (90 dias) é apagado pelo próprio 40, a cada teste novo, e não pelo 03. Se o
   site parar de receber testes, os antigos não saem.
4. **Memória que não está no repositório.** O 13 (resumo do dia, "uma vez por dia") e o 23 (vigia da conexão) guardam
   estado na memória do próprio workflow no n8n. A cópia diária não guarda essa memória; não está claro se a
   publicação de uma versão nova a apaga (se apagar, o resumo do dia pode sair duas vezes e a vigia "esquece" quem
   estava fora do ar).
5. **O `README.md` diz que o 01 "avisa no Telegram quando qualquer workflow falha".** O próprio 01 não tem workflow de
   erro: se o Telegram falhar nos dois bots, a falha some sem aviso.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-005](../decisoes.md#dec-005) · Cópia nova do n8n antes de editar, pedida pelo `backup-agora`
- [DEC-015](../decisoes.md#dec-015) · O banco só acrescenta; SQL aplicado nunca é editado
- [DEC-051](../decisoes.md#dec-051) · Prazos de guarda que o sistema aplica
- [DEC-052](../decisoes.md#dec-052) · n8n fica no sslip.io
