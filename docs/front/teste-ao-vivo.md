# O teste ao vivo da página inicial: o fluxo (DEC-475)

O que é: o fluxo da seção "Faça o papel do paciente e teste a assistente" (`#teste-ao-vivo`) do `index.html`, com as
mensagens e os toques. Para quem: quem for mexer na seção ou no workflow 40. O visual é o da conversa que já existia,
no Âncora.

## O fluxo, sem design

- **Quem:** o visitante, quase sempre médico ou gestor de clínica, no celular, vindo do Google ou de uma indicação.
- **O que precisa:** ver em um minuto como a assistente atende, sem confundir com o suporte da RXSync.
- **A ordem:** onde estou (é um teste, eu sou o paciente) → a pergunta da assistente → a minha resposta → o meu nome e
  WhatsApp, com o motivo → a resposta da IA → a consulta marcada → os 7 dias grátis.
- **O lugar natural:** logo depois do título da página, onde a pessoa cai ao rolar.

```mermaid
flowchart TD
  R[Rola a página] --> A[A conversa já aberta:<br/>a assistente pergunta o que marcar]
  T["'Teste a assistente' (menu, rodapé, guias)<br/>ou o link do título"] -->|1 toque| A
  A -->|toca numa sugestão ou escreve| U{Sinal de<br/>urgência?}
  U -->|sim| S[192 e 188 na hora,<br/>sem pedir contato] --> A
  U -->|não| C[Na conversa: nome, WhatsApp<br/>e a caixa do aceite]
  C -->|falta algo ou número inválido| C1[Diz o que falta] --> C
  C -->|Prefiro não informar| N[Nada foi enviado nem guardado:<br/>voltar atrás ou ver o painel] --> C
  C -->|Continuar o teste| L{Limite<br/>do dia?}
  L -->|sim| F
  L -->|não| I[A IA responde à primeira mensagem,<br/>na especialidade pedida]
  I -->|até 5 mensagens| M[Consulta de exemplo marcada]
  M --> F[Começar 7 dias grátis, falar com<br/>uma pessoa ou fazer outro teste]
  F -->|fazer outro teste| A
  I -->|recarregou a página| I
  I -->|passou de 6 horas| C
```

**A árvore.** Antes: Início › "Monte sua clínica de teste" (especialidade, clínica, quem atende, WhatsApp) › a conversa.
Depois: Início › a conversa › o contato, dentro dela. **Os toques** até a primeira fala da assistente: 0 (antes, 4 campos
e 1 botão); até a primeira resposta da IA: 1 sugestão, 2 campos, a caixa e 1 botão.

## As mensagens fixas

| Quando | Quem | Texto |
|---|---|---|
| Ao chegar | a assistente | Oi! Sou a assistente virtual da Clínica Vila Modelo. O que você quer marcar? Pode ser odontologia, pediatria, fisioterapia ou outra especialidade. |
| Depois da primeira mensagem | a assistente | Certo, já vejo isso para você. Antes, me diz o seu nome e o seu WhatsApp? |
| No pedido | a página | Para que serve: a RXSync fala com você sobre este teste e a RXSync. O teste só continua com o nome, o WhatsApp e o aceite. Para parar depois, responda "pare". |
| Número inválido | a página | Esse número não parece um WhatsApp com DDD. |
| Sem a caixa | a página | Para continuar, marque a caixa do WhatsApp. Se não quiser, toque em "Prefiro não informar". |
| Recusou | a assistente | Tudo bem. Sem o contato, o teste para aqui, e nada do que você escreveu foi enviado nem guardado. |
| Recusou, depois de um teste já feito | a assistente | Tudo bem. Sem o contato, não começa outro teste. A conversa do anterior fica guardada por até 90 dias; para apagar antes, escreva para contato@rxsync.com.br. |
| Urgência | a assistente | Se isso está acontecendo agora, ligue 192 (SAMU) ou vá ao pronto-socorro mais próximo. Se você pensa em se machucar, ligue 188 (CVV), a qualquer hora. Este é um teste: ninguém da saúde acompanha esta conversa. |
| Passou de 6 horas | a página | O teste anterior passou de 6 horas e venceu. Para começar outro, confirme o seu nome e o seu WhatsApp. |

**A urgência** vale para toda mensagem, também no meio do teste: o site confere antes de mandar, e a mensagem nem sai do
navegador; o 40 confere de novo, antes do limite, do teste vencido e da IA, que nem é chamada. A resposta é sempre o texto
fixo. A lista é a mesma nos dois (o trecho "URGÊNCIA" do `index.html` e do "Montar conversa"), e os casos, com as frases
comuns que não podem disparar, estão no `scripts/urgencia_casos.json` dos dois repositórios.

**O aviso de cookies**, na primeira visita, fica à vista sem cobrir a conversa nem o campo de escrever: no celular ele sobe
para cima do cabeçalho enquanto o teste está na tela; no computador, fica embaixo, na coluna do título.

## A clínica de exemplo

A **Clínica Vila Modelo**, inventada: nenhuma clínica com esse nome apareceu na busca de 23/12/2026, e o "Modelo" já diz
que é exemplo. O endereço é a "Rua do Exemplo, 100". Quem atende só tem o primeiro nome, para nunca ser uma pessoa de
verdade. São 14 especialidades, cada uma com quem atende, os dias, os valores, os convênios e uma regra (a caderneta na
pediatria, a avaliação antes do tratamento na odontologia); moram no "Validar cadastro" do 40. O que ela não faz (exame,
vacina, cirurgia, outra especialidade): a IA diz que esta clínica de exemplo não faz, que na clínica da pessoa a assistente
responde com os serviços cadastrados, e oferece a clínica geral.

## A pesquisa (23/12/2026)

- [Navattic](https://www.navattic.com/blog/gate-or-ungate-interactive-demo): o pedido de contato no meio da demonstração
  teve 9,7% mais participação do que no começo; a demonstração aberta, cerca de 10% mais do que a fechada.
- [Guideflow](https://www.guideflow.com/blog/how-to-gate-or-ungate-an-interactive-demo-without-killing-conversion): pedir
  depois do primeiro momento de valor, com poucos campos e um botão que diz o que a pessoa ganha ("Continuar o teste", não
  "Enviar"); telefone, só se o próximo passo for falar com a pessoa (é o caso: a Maria chama no WhatsApp).
- [Hyperleap](https://hyperleap.ai/blog/chatbot-contact-detail-request-examples): dizer o motivo exato do pedido, aceitar a
  recusa sem insistir e não prometer o que não acontece.

A escolha do Jean (pedir logo depois da primeira mensagem, antes da resposta da IA) é mais cedo do que essas fontes
sugerem. O Analytics conta cada passo para comparar: `mini_teste_primeira_mensagem`, `mini_teste_recusou`,
`mini_teste_inicio`, `mini_teste_mensagem`, `mini_teste_agendou`, `mini_teste_limite` e `mini_teste_outro`.
