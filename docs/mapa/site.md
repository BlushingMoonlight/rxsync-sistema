# Site (workflows 40 a 42)

[← Mapa](README.md)

Os workflows que atendem só o site público. As páginas do site e o que cada uma chama entram nesta mesma página no
PR 3; o painel de autoedição terá página própria (`painel.md`).

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 40 | Site - Mini teste | webhooks `POST /mini-teste-iniciar` e `POST /mini-teste-mensagem` (`index.html`) | `mini_teste`, `avisos_internos_dia` | `mini_teste`, `avisos_internos_dia` | 02 | OpenAI |
| 41 | Site - E-mail e formulário | webhooks `POST /email-recebido` (Resend) e `POST /formulario-site` (`index.html`) | — | — | 02 | Resend |
| 42 | Site - Datalog da demo | — | — | — | — | — |

O 42 existe só por causa de um projeto Enterprise e não é detalhado (ver Pontos de atenção).

## 40: mini teste da assistente

```mermaid
flowchart LR
  IDX([index.html:<br/>Teste a assistente]) -->|iniciar| I[Validar e<br/>conferir limites]
  I --> MT[(mini_teste)]
  I -->|teto do dia| AD[(avisos_internos_dia)]
  IDX -->|mensagem| M[Gastar 1 de 5<br/>mensagens]
  M --> IA[OpenAI]
  IA --> MT
  I & M --> TG[02 Vendas e Alertas]
```

| Origem | Destino | O que passa |
|---|---|---|
| `index.html` | 40 (`/mini-teste-iniciar`) | Especialidade (modelo pronto: serviços, valores e convênios de exemplo), nome da clínica, até 3 profissionais, WhatsApp, página de origem. Precisa do cabeçalho `x-rxsync-origem`. |
| 40 | `mini_teste` | Cria o teste com uma agenda de exemplo. Limites: 3 testes por WhatsApp e 8 por IP em 24 h, 300 no total por dia. Apaga testes com mais de 90 dias. |
| 40 | `avisos_internos_dia` e 02 | Bateu o teto de 300: aviso em Alertas, uma vez por dia. Teste começou: os dados do lead em Vendas. |
| `index.html` | 40 (`/mini-teste-mensagem`) | Código da sessão e a mensagem. Reserva 1 das 5 mensagens (teste de até 6 horas, uma mensagem por vez). |
| 40 | OpenAI → `mini_teste` | A IA responde e, se marcar, devolve o agendamento para a agenda do site. Falhou: devolve a mensagem gasta. Na 5ª mensagem, o resumo vai para Vendas. |

## 41: e-mail recebido e formulário do site

```mermaid
flowchart LR
  RS([Resend: e-mail chegou]) -->|/email-recebido| F[Só as caixas<br/>da RXSync]
  F --> B[Buscar o e-mail<br/>completo no Resend]
  B --> SUP[02 Suporte]
  IDX([index.html:<br/>formulário]) -->|/formulario-site| P[Montar pedido<br/>de demonstração]
  P --> VEN[02 Vendas]
```

| Origem | Destino | O que passa |
|---|---|---|
| Resend | 41 (`/email-recebido`) | Aviso de e-mail recebido. Segue só se o destinatário for uma das duas caixas da RXSync e vier o `email_id`. |
| 41 | Resend → 02 | Busca o e-mail completo e manda remetente, assunto e texto para Suporte. |
| `index.html` | 41 (`/formulario-site`) | Pedido de demonstração (plano escolhido, contato). Recusado sem o cabeçalho do site. |
| 41 | 02 | O pedido, com um link `wa.me` para responder, em Vendas. Nada é gravado no banco. |

## Pontos de atenção

Só anotações; nada foi corrigido.

1. **Só por um projeto Enterprise:** o workflow **42 - Site - Datalog da demo** (webhooks `/demo-log`, `/demo-salvar` e
   `/demo-log-ver`, tabelas `demo_*` e funções `demo_*` do `sql/025`). Não detalhado.
2. **`/email-recebido` sem autenticação.** Qualquer um pode chamar, mas o 41 só confia no que busca no próprio Resend
   pelo `email_id`.
3. **Nota desatualizada no 40.** Manda rodar `mini_teste.sql` antes de ativar (hoje `sql/historico/08`).
4. **A limpeza de 90 dias do mini teste depende de chegarem testes novos** (ver [sistema.md](sistema.md), ponto 3).
