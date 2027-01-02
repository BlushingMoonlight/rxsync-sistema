# O assistente de gestão no WhatsApp só responde quando é chamado pelo nome: o fluxo

**O que é e para quem:** o passo 1 do método (só o fluxo, sem visual) da decisão do Jean de 23/12/2026 ([DEC-498](../decisoes.md#dec-498)),
para quem mexer nos workflows 10 e 13 ou em Conta › Assistente de gestão. Os exemplos são inventados.

## Por que

O número autorizado (`dono_whatsapp`) também conversa com a clínica como pessoa: a secretária fala com a médica pelo mesmo WhatsApp.
Antes, cada mensagem dela virava pergunta ao assistente, que respondia no meio e gastava o limite do dia.

## Quem, o quê, em que ordem

```mermaid
flowchart TD
  M([Mensagem de um número autorizado<br/>confirmada como vinda dele, DEC-327]) --> C{Começa com o nome<br/>ou com 'assistente'?}
  C -->|sim| F{É só um pare<br/>ou um obrigada?}
  C -->|não| J{Vem logo depois de uma pergunta dele,<br/>em até 10 minutos?}
  J -->|sim| F
  J -->|não| S([Silêncio: nada responde, nada vai à IA<br/>que responde, nada conta no limite.<br/>No primeiro contato, uma frase<br/>diz como chamar: DEC-586])
  F -->|sim| S
  F -->|não| G[13: o assistente de gestão responde]
  G --> M
  R([Resumo da agenda]) -.->|continua chegando, e ensina a chamar| M
```

- **O nome:** o da "Primeira mensagem" da clínica (`cadastro.saudacao`, "Aqui é a Rúbia, ..."), pela mesma regra com que a assistente se
  apresenta aos pacientes (DEC-307). Não há campo próprio. Sem um nome claro ali, nenhum é adivinhado: vale só "assistente", que
  funciona sempre, em todas as clínicas.
- **Chamar:** o nome no começo, com ou sem cumprimento antes ("oi", "bom dia", "ei"), sem ligar para acento, maiúscula, vírgula ou uma
  letra trocada. O nome no meio da frase não chama, nem o nome de outra pessoa parecido ("Mara" não chama a "Maria").
- **Duas mensagens seguidas:** "Rúbia" e, em até 30 segundos, o resto do pedido: as duas são com ele. Um "sim", "ok", "pode" ou "não"
  sozinho só vale por essa janela se a mensagem anterior foi só o nome.
- **A continuação:** a mensagem logo depois de uma pergunta dele vale sem o nome por 10 minutos (a validade da proposta, DEC-209); "desfaz"
  vale do mesmo jeito. Só a primeira mensagem conta: a que a médica escreve no celular da clínica também chega como recebida. Se outra mensagem entrou na conversa antes, é preciso chamar de novo: assim o "sim" dito à médica nunca confirma
  uma mudança. Depois de 6 respostas seguidas sem o nome, também.
- **Encerrar:** "para", "pare", "pare por duas horas", "obrigada, Rúbia" ("para agora" é resposta, não é encerrar). Ele não responde, e a continuação acaba.
- **O áudio:** só se sabe se ele chama depois de transcrito. O áudio de um número autorizado continua sendo transcrito, como o de todo
  mundo; sem o nome, para ali. A foto e o PDF de um número autorizado não vão mais à leitura por IA.
- **O que a IA lê:** a conversa que vai ao 13 leva só o que foi com ele, sem o que a pessoa falou com a clínica.
- **Paciente:** nada muda. O nome dito por um paciente não abre nada.

## Onde a clínica fica sabendo

| Lugar | O que aparece | Toques |
|---|---|---|
| Conta › Assistente de gestão, embaixo de "Números autorizados" | "Como chamar pelo WhatsApp": o nome que vale, um exemplo com ele, o que é ignorado | 2, a partir de Conta |
| O balão do assistente, no painel | "Também no WhatsApp da clínica" e como começar a mensagem | 1 |
| O resumo da agenda | a última linha, com o exemplo | 0 |
| O próprio assistente | explica quando perguntam como usar | — |

No plano sem o assistente no WhatsApp, a tela fica como era: os números e o resumo travados, com o convite do plano Gestão.
O e-mail do go-live, o FAQ e o conhecimento da Maria não falam do assistente de gestão, e continuam sem falar.
