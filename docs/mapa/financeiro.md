# Financeiro (workflows 30 e 31)

[← Mapa](README.md)

Cobrança no Asaas (criar cobranças e receber os pagamentos) e a gestão diária dos assinantes (atraso, suspensão,
reativação, cancelamento, troca de valor, resumo do dia e exclusão de dados depois do contrato).

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 30 | Financeiro - Cobrança Asaas | a cada 15 minutos; webhook `POST /cobrar-agora` (`contratar.html` e workflow 24); `POST /link-pagamento` (`contratar.html`); `POST /asaas` (Asaas, com autenticação no cabeçalho) | `cadastro` | `cadastro` | 02 | Asaas, Resend |
| 31 | Financeiro - Gestão de assinantes | todo dia às 8h10 | `cadastro`, `faq` | `cadastro`, `faq`; apaga tudo da clínica (`rx_clinica_apagar`) | 02 | Asaas, Evolution API, Chatwoot, Resend |

## 30: gerar cobranças

```mermaid
flowchart LR
  T([A cada 15 min]) --> Q[Quem cobrar]
  C([contratar.html<br/>ou painel]) -->|/cobrar-agora| Q
  Q -->|contrato, teste ou taxa| ASA[Asaas: cliente,<br/>assinatura e taxa]
  ASA --> G[(cadastro: asaas_*)]
  G --> MAIL[E-mail com o link<br/>de pagamento]
  Q -->|faltam dados| AL[02 Financeiro]
  L([contratar.html]) -->|/link-pagamento| LK[Link pronto?]
```

| Origem | Destino | O que passa |
|---|---|---|
| Relógio, `contratar.html` ou 24 | 30 ("Quem cobrar") | Escolhe quem cobrar: **contrato** (aceite de contratação ainda nas etapas iniciais; o relógio só pega depois de 10 min, para não duplicar com o disparo do site); **teste** (depois do aviso de fim do teste ou do teste encerrado, até 15 dias); **taxa** (implantação do contrato mensal, 7 dias depois do go-live, fora dos 7 dias de arrependimento). Pula a clínica interna e quem tem os dados apagados. |
| 30 | `cadastro` | Antes de começar marca `asaas_cobranca_em` (ou `asaas_taxa_em`), para nunca criar duas vezes. Começou e não terminou em 1 hora: avisa uma vez ("cobrança incompleta"). |
| 30 | Asaas | Procura o cliente pelo CPF/CNPJ ou cria; cria a assinatura (mensal ou anual, descrição "RXSync — Plano ..."); a taxa de implantação vai junto só na cobrança do teste, e no contrato sai sozinha (tipo **taxa**); lê o link da primeira cobrança. Nota fiscal (NFS-e) desligada. |
| 30 | `cadastro`, Resend, 02 | Grava `asaas_cliente_id`, `asaas_assinatura_id`, `asaas_taxa_id`, `asaas_link` e `asaas_valor`; e-mail com os links; aviso em Financeiro. Faltam dados no cadastro: aviso em Financeiro. |
| `contratar.html` | 30 (`/link-pagamento`) | `cliente_id` + e-mail: devolve o link quando a cobrança está pronta, para mostrar o botão "Pagar agora". |

## 30: receber pagamentos

```mermaid
flowchart LR
  ASA([Asaas]) -->|/asaas| E[Entender evento]
  E -->|1º pagamento| P[status Pago]
  E -->|mensalidade| M[asaas_ultimo_pagamento]
  E -->|taxa| TX[aviso]
  E -->|estava suspenso| R[reativar]
  E -->|atrasou| A[aviso]
  E -->|nota com erro<br/>ou não achou| N[aviso]
  P & M & R --> CAD[(cadastro)]
  P & M & TX & A & N & R --> TG[02 Financeiro]
```

| Origem | Destino | O que passa |
|---|---|---|
| Asaas | 30 (`/asaas`) | `PAYMENT_CONFIRMED`, `PAYMENT_RECEIVED` (no cartão só conta o CONFIRMED), `PAYMENT_OVERDUE` e `INVOICE_ERROR`. A clínica é achada pela `externalReference` (`cliente_id` ou `taxa:cliente_id`) e, se não, pelo `asaas_cliente_id`. |
| 30 | `cadastro` | Primeiro pagamento (valor conferido com o da cobrança; diferente → aviso "valor divergente"): `status = 'Pago'`. Mensalidade: `asaas_ultimo_pagamento` e limpa `inadimplencia_aviso`. Estava suspenso: religa (`ativo`, `status`, `suspenso_em`) e manda e-mail de reativação. |
| 30 | 21 e 25 (pelo banco) | O `Pago` é o que o 21 (link do onboarding) e o 25 (fim do teste) procuram a cada rodada. |
| 30 | Resend e 02 | Confirmação de pagamento por e-mail; avisos em Financeiro (pago, mensalidade, taxa, atrasado, não identificado, nota com erro, reativado). |

## 31: gestão diária dos assinantes

```mermaid
flowchart LR
  T([Todo dia 8h10]) --> C[Cadastros e<br/>cobranças vencidas<br/>no Asaas]
  C --> D{Decidir}
  D --> AV[avisar suspensão]
  D --> SU[suspender]
  D --> RE[reativar]
  D --> CA[cancelar]
  D --> VA[atualizar valor]
  D --> EX[apagar dados]
  D --> RS[resumo do dia]
  CA --> ASA[Asaas e Evolution]
  EX --> FORA[Asaas, Evolution,<br/>Chatwoot, rx_clinica_apagar]
```

| Origem | Destino | O que passa |
|---|---|---|
| 31 | `cadastro`, Asaas | Cadastros que não estão com os dados apagados (menos a interna) e as cobranças vencidas no Asaas (`OVERDUE`). |
| 31 (avisar suspensão, suspender) | `cadastro`, Resend, 02 | Cláusula 11.7: aviso com 5 dias de antecedência (`inadimplencia_aviso`) e suspensão a partir de 10 dias de atraso (`ativo = 'NAO'`, `status = 'Suspenso'`, `suspenso_em`). Cliente ainda não no ar: só alerta. 30 dias sem pagar: alerta para preencher `cancelar_em`. |
| 31 (reativar, limpar aviso) | `cadastro`, Resend, 02 | Pagou: volta ao ar e limpa os avisos. |
| 31 (cancelar) | Asaas, Evolution API, `cadastro`, Resend | No dia de `cancelar_em` (preenchido pelo painel ou à mão): cancela a assinatura, desconecta o WhatsApp, `ativo = 'NAO'`, `status = 'Cancelado'` e apaga os tokens do painel e da conexão. |
| 31 (iniciar e atualizar valor) | Asaas, `cadastro` | Troca de plano: se `valor_mensal` mudou em relação a `asaas_valor`, atualiza a assinatura (inclusive cobranças em aberto). |
| 31 (apagar dados) | Asaas, Evolution API, Chatwoot, Postgres | 15 dias depois do cancelamento (cláusula 19.3): apaga instância e caixas, roda `rx_clinica_apagar`, esvazia a FAQ e limpa o cadastro (`status = 'Dados apagados'`). |
| 31 (resumo) | 02 | Pagantes no ar, receita mensal, em teste, em implantação e lista de atrasados, em Financeiro. |

## Onde cada valor de dinheiro é decidido

| Valor | Onde fica | Quem usa |
|---|---|---|
| Preço dos planos (mensal, anual em 12x, à vista) e implantação | `contratar.html` (mostra), nó "Montar linha" do 20 (decide), nó "Preparar assinatura" do 24 (troca de plano) | 20 grava `valor_mensal` e `valor_setup`; 24 regrava na troca |
| Valor cobrado | `cadastro.valor_mensal` / `valor_setup` | 30 cria a cobrança; 31 atualiza o Asaas quando muda |
| Último valor enviado ao Asaas | `cadastro.asaas_valor` | 31 compara para saber se precisa atualizar |

## Pontos de atenção

Só anotações; nada foi corrigido.

1. **Ainda no sandbox do Asaas.** O endereço está fixo em 5 nós (30 "Quem cobrar" e "Entender evento", 31 "Config",
   24 "Achar pelo token", 25 "Classificar") e a credencial se chama "Asaas Sandbox". A nota "Sair do sandbox" do 30
   tem a lista do que trocar.
2. **Preços em três lugares.** O `README.md` do repositório diz que os preços ficam em dois lugares (`contratar.html` e o
   nó "Montar linha" do 20), mas o 24 ("Preparar assinatura") tem uma terceira cópia para a troca de plano.
3. **Comentários desatualizados no 30.** "Quem cobrar" e a nota "1. Gerar cobranças" dizem que o disparo imediato vem
   do workflow 20; ele vem do `contratar.html` (e do 24, ao pagar o teste).
4. **`/cobrar-agora` aberto.** Sem autenticação e com qualquer origem permitida; só antecipa a rodada, mas qualquer um
   pode chamá-lo.
5. **Leitura do cadastro inteiro.** `/link-pagamento` e o webhook do Asaas leem todas as linhas a cada chamada.
6. **Nota fiscal desligada.** `NFSE.ativo` está desligado em "Quem cobrar" e "Entender evento"; ligar exige mexer nos
   dois.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-038](../decisoes.md#dec-038) · Fim do teste ou do contrato apaga todos os dados da clínica
- [DEC-048](../decisoes.md#dec-048) · Quem decide o preço é o servidor
