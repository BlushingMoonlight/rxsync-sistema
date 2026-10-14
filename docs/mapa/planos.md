# Planos

[← Mapa](README.md)

O que cada plano libera e onde o código confere isso. A coluna é `cadastro.plano`, em texto: o site grava `Essencial`
ou `Gestao`; o Enterprise é gravado à mão pela equipe.

**A regra quase sempre é pelo começo do nome:**

- "É Essencial?" = o plano começa com `essencial` (sem diferença de maiúsculas). **Tudo o que não começa com
  `essencial` conta como Gestão Inteligente para cima**, inclusive o Enterprise.
- "É Enterprise?" = o plano começa com `enterprise` (API, avisos de eventos, envio de mensagens).
- Fora dessa regra: o limite de "informações extras", que usa o nome exato (ver Pontos de atenção).

## O que cada plano soma

```mermaid
flowchart LR
  E[Essencial<br/>R$ 299/mês] -->|tudo do Essencial +| G[Gestão Inteligente<br/>R$ 599/mês]
  G -->|tudo do Gestão +| X[Enterprise<br/>sob consulta]
  E --- E1[Atendimento, agenda,<br/>lembretes, retomada,<br/>urgência, painel,<br/>feriados, Reservio]
  G --- G1[Fila de espera, documentos,<br/>pesquisa e Google, pacientes,<br/>assistente de gestão, médicos,<br/>pré-consulta, relacionamento]
  X --- X1[API, avisos de eventos,<br/>envio de mensagens]
```

| Origem | Destino | O que passa |
|---|---|---|
| Essencial | Gestão Inteligente | Tudo do Essencial e os upgrades da tabela abaixo. Mesmo preço de implantação; troca pelo painel (no anual, só para cima). |
| Gestão Inteligente | Enterprise | Tudo do Gestão e a API para extensões (26), os avisos de eventos (27) e o envio de mensagens (28). Contratação e troca só com a equipe. |

## Tabela: recurso × plano × onde o código confere

| Recurso | Essencial | Gestão | Enterprise | Onde o código confere |
|---|---|---|---|---|
| Atendimento por IA, respostas sobre a clínica, passagem para humano, autoedição | sim | sim | sim | — (sempre ligado) |
| Agendamento direto, briefing, lembretes, feriados, Reservio, regras de linguagem | sim (liga/desliga) | sim | sim | botões `func_*` no 10, 11 e 12 |
| Retomada de conversa parada (follow-up) | sim | sim | sim | `followup_horas` no 10 |
| Código do paciente e histórico | sim | sim | sim | 10, 12, 24 (sempre) |
| Leitura de fotos e PDFs | não | sim | sim | 10 "Ler o documento?" |
| Lista de espera | não | sim | sim | 10 `entrar_na_fila`; 11 "Preparar clientes"; 24 indicadores |
| Pesquisa de satisfação e convite do Google | não | sim | sim | 11 "Preparar clientes"; 10 "Montar avaliação"; 14 "Escolher envios"; painel |
| Reconhecer quem volta e 1ª vez/retorno | não | sim (botão) | sim | 10 "Montar" e `criar_agendamento` |
| Empilhamento de horários | não | sim (botão) | sim | 10 `horarios_livres` |
| Agenda por médico e tipos de consulta | não | sim | sim | `rx_modo_medicos` (`sql/012`); 24 "Validar e montar" e "Montar consulta agenda" |
| Perguntas antes de agendar (pré-consulta) | não | sim (botão) | sim | 10 (`perguntas_*`, `criar_agendamento`, `aceitar_vaga`); 11; 24 |
| "Não contatar" | não | sim | sim | 10 `nao_contatar` |
| Aviso de retorno vencido e convite para quem sumiu | não | sim (botões) | sim | 14 "Escolher envios"; 24 "Validar e montar" |
| Assistente de gestão (painel e WhatsApp) e resumo do dia | não | sim | sim | 10 "É o dono?"; 13 "Achar cliente" e "Ler cadastros (briefing)"; painel |
| Aba Pacientes (cadastro e importação) | não (vitrine) | sim | sim | 24 "Montar consulta de pacientes" |
| Informações extras para a assistente | 500 letras | 2.000 | 10.000 | 10 "Agente IA"; 24 "Achar pelo token" (pelo nome exato) |
| Mensagens por mês (franquia) | 5.000 | 5.000 | 5.000 | `cadastro.franquia_mensagens` (vazio = 5.000), por clínica, não por plano; 10 |
| Perguntas ao assistente de gestão por dia | — | 60 | 60 | `cadastro.dono_limite_dia` (vazio = 60); 13 |
| API para extensões | não | não | sim | `rx_api_chave_criar` e `rx_api_autorizar` (`sql/019`); 26 |
| Avisos de eventos | não | não | sim (e a clínica interna) | `rx_aviso_destino_definir` e `rx_aviso_ligado` (`sql/021`); 27 |
| Envio de mensagens pela API | não | não | sim | `rx_api_mensagem` (`sql/022`, pela chave); 28 "Pegar mensagens a enviar" |

## Preços e onde ficam

| | Essencial | Gestão Inteligente | Enterprise |
|---|---|---|---|
| Mensal | R$ 299/mês + R$ 999 de implantação | R$ 599/mês + R$ 999 | sob consulta |
| Anual em 12x | R$ 269,10/mês, implantação isenta | R$ 539,10/mês, isenta | — |
| Anual à vista | R$ 2.990,00, isenta | R$ 5.990,00, isenta | — |

```mermaid
flowchart LR
  CON[contratar.html<br/>mostra] -.mesmo valor.- W20[20 Montar linha<br/>decide e grava]
  W20 -.mesmo valor.- W24[24 Preparar assinatura<br/>troca de plano]
  IDX[index.html<br/>vitrine] -.mesmo valor.- CON
  W20 & W24 --> CAD[(cadastro<br/>valor_mensal e valor_setup)]
  CAD --> W30[30 cria a cobrança]
  CAD --> W31[31 atualiza o Asaas]
```

| Origem | Destino | O que passa |
|---|---|---|
| `index.html`, `contratar.html` | visitante | Mostram os preços. O navegador nunca manda o preço que vale. |
| 20 "Montar linha" | `cadastro` | Decide plano e valores pela escolha (plano, ciclo, forma) e grava `plano`, `valor_mensal`, `valor_setup`. |
| 24 "Preparar assinatura" | `cadastro`, Asaas | Na troca de plano pelo painel, recalcula o valor com a sua própria tabela de preços. |
| `cadastro` | 30 e 31 | O 30 cobra o que está no cadastro; o 31 atualiza a assinatura quando o valor muda. |

## Pontos de atenção

Só anotações; nada foi corrigido.

1. **Plano vazio vale como Gestão.** Como a regra é "não começa com `essencial`", um cadastro com `plano` vazio ou com
   um nome inesperado ganha todos os recursos do Gestão (inclusive no `rx_modo_medicos`).
2. **Limite de "informações extras" por nome exato.** O 10 e o 24 usam `{Essencial: 500, Gestao: 2000, Enterprise:
   10000}` com o nome exato do plano e 500 para qualquer outro. "Gestão Inteligente" (com acento) ou "Enterprise Rede"
   ficariam com 500, ao contrário do resto do sistema.
3. **Preços em quatro lugares.** `index.html`, `contratar.html`, nó "Montar linha" do 20 e nó "Preparar assinatura" do
   24 (o `README.md` do repositório cita só dois). O `docs/projeto-1-gestao-inteligente.md` também repete o do Gestão.
4. **O site e o código não dizem a mesma coisa.**
   - O card do Gestão Inteligente diz "Em breve: agenda integrada ao seu sistema de gestão (com API aberta)"; a API só
     aceita o plano Enterprise.
   - O site não cita, no Gestão, recursos que o código já libera só nele: aviso de retorno, convite para quem sumiu,
     agenda por médico, perguntas antes de agendar, empilhamento e reconhecer quem volta.
5. **A agenda por médico não tem botão.** `func_medicos` é conferida ao salvar, mas ninguém a lê; o modo liga sozinho
   ao cadastrar o primeiro médico (ver [painel.md](painel.md), ponto 1).
6. **Enterprise fora do painel.** Contratação, troca de plano e preço do Enterprise são só com a equipe: o 24 responde
   "plano personalizado" e o 20 nunca grava `Enterprise`.
7. **Botões que ficam ligados ao descer de plano.** O 24 deixa continuar `SIM` o que já estava ligado (pré-consulta,
   retorno, convite) quando a clínica vai para o Essencial; os workflows ignoram por causa do plano, mas o valor
   gravado continua `SIM` (não conferi como o painel mostra esse caso).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-012](../decisoes.md#dec-012) · Tudo configurável; função nova entra desligada
- [DEC-013](../decisoes.md#dec-013) · Que plano libera cada lote
- [DEC-014](../decisoes.md#dec-014) · Liga/desliga por clínica e por médico
- [DEC-023](../decisoes.md#dec-023) · Botões do Lote 6 desligados, só no Gestão, com aviso
- [DEC-048](../decisoes.md#dec-048) · Quem decide o preço é o servidor
