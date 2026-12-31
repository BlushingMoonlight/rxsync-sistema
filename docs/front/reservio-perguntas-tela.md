# A tela das perguntas antes de agendar com o Reservio: o encaixe

<!-- caminhos-antigos: começo (documento de trabalho: cita os nomes da proposta, que só existem depois do código; DEC-208) -->

**O que é:** os passos 1 e 2 do [método](metodo.md) (o fluxo e o encaixe) e a prancheta da tela que falta do item (b)
da parte 2 da #220: onde a clínica liga a chave própria das perguntas com o Reservio (`cadastro.func_preconsulta_reservio`)
e escolhe, ao cadastrar uma pergunta, se ela vale para um serviço do Reservio. O fluxo do atendimento e as decisões do
Jean estão em [reservio-parte-2.md](reservio-parte-2.md) (seção 4, [DEC-374](../decisoes.md#dec-374)); o servidor saiu
na [DEC-375](../decisoes.md#dec-375) (o 10, o 12 e o `sql/202`), com a chave desligada para todas as clínicas.

**Estado:** o encaixe e a prancheta saíram, e o Jean aprovou a prancheta e as sugestões da seção 6 como estavam
(Q-10 a Q-16, [DEC-381](../decisoes.md#dec-381)), com a regra para todo o trabalho: o mais simples possível para a
clínica, sem complicar nada para quem usa. **Concluída:** o servidor do 24 (seção 5) e o código do painel, no `rxsync-website`,
saíram ([DEC-383](../decisoes.md#dec-383)). A seção 1 conta como era antes.

**A prancheta** (saiu do repositório do site quando o código ficou pronto): `_pranchetas/reservio-perguntas.html` no `rxsync-website` (a pasta começa com "_": o GitHub Pages não a
publica), com 5 telas (P1 a P5). As fotos a 390, 820 e 1024 px, feitas pelo `scripts/fotos/prancheta_fotos.mjs` de lá, ficam
no artefato "capturas" da Action "SEO e velocidade" do PR da prancheta (pasta `pranchetas/reservio-perguntas`). Os nomes
das pessoas, dos serviços e das perguntas são inventados.

## 1. Como era antes (13/12/2026)

- **Onde:** Agenda › Ajustes da agenda › Perguntas antes de agendar (molde E + C; ações 55, 56 e 57 do
  [painel-novo.md](../mapa/painel-novo.md)). No alto, a chave "Perguntas antes de agendar" (`func_preconsulta`, salva na
  hora); embaixo, a lista das perguntas agrupada em "Gerais (todas as consultas)" e um grupo por tipo de consulta
  ("Dra. Ana Lima · Retorno"), com "N de 10" ativas por grupo; o botão "+ Pergunta" abre a folha "Nova pergunta"
  (Pergunta, "Vale para", Obrigatória, Ordem; na edição, "Remover esta pergunta" no fim).
- **"Vale para"** oferece "Todas as consultas (pergunta geral)" e os tipos de consulta ativos de cada médico.
- **Com o Reservio**, a página é a mesma e nada diz que, desde a DEC-173, a assistente não faz as perguntas. O índice de
  Ajustes da agenda e "O que ela faz" dizem "Ligada" só pela chave de sempre.
- **O servidor** já sabe o que vale (DEC-375): com o Reservio e a chave nova ligada, as gerais e as do serviço escolhido;
  a de um tipo de consulta não é feita; sem o Reservio, a de um serviço não é feita. A chave e o serviço na pergunta só
  mudam pelo banco: o 24 ainda não lê nem grava nenhum dos dois.

## 2. O fluxo (passo 1)

- **Quem:** o dono da clínica que usa o Reservio (a chave e o cadastro são do dono, como hoje). A equipe vê como hoje.
- **O quê, em que ordem:** (1) entender que, com o Reservio, a assistente ainda não pergunta; (2) ligar "Também com o
  Reservio"; (3) se quiser, cadastrar perguntas de um serviço do Reservio; (4) ver, na lista, quais perguntas valem.
- **O lugar natural:** a própria página "Perguntas antes de agendar". É onde a clínica já cadastra as perguntas e liga a
  chave delas; a pessoa que quer "a assistente perguntar antes de marcar" vai lá, não à página do Reservio. A segunda
  chave fica logo abaixo da primeira, no mesmo bloco, porque só vale com ela.
- **Quantos toques (celular):** Agenda (1) › "Ajustes da agenda" (2) › "Perguntas antes de agendar" (3) › a chave nova
  (4). É coisa de uma vez; a nova pergunta de um serviço: "+ Pergunta" (4) › "Vale para" (5) › "Salvar" (6), rara. Os
  mesmos toques de hoje para a pergunta geral: nenhum nível novo.
- **O que a clínica com o Reservio vê:** a chave nova (só com a de sempre ligada), a dica dizendo o que acontece com ela
  desligada, os serviços do Reservio em "Vale para" no lugar dos tipos e, na pergunta de um tipo, a etiqueta "Não é
  feita com o Reservio".
- **O que a clínica sem o Reservio vê:** a página de hoje, igual. A única diferença aparece se ela já teve o Reservio e
  ficou com pergunta de um serviço: essa pergunta fica na lista, com a etiqueta "Só com o Reservio".

## 3. O encaixe (passo 2)

**A árvore:** não muda. Nenhuma tela nova, nenhuma linha nova no índice:

```
Agenda › Ajustes da agenda (D)
  └─ Perguntas antes de agendar (E + C)          ← a mesma página
       ├─ chave "Perguntas antes de agendar"      (hoje)
       ├─ chave "Também com o Reservio"           (nova: só com o Reservio conectado e a chave de cima ligada)
       ├─ lista por grupo                         (grupo novo: "Serviço do Reservio: <nome>")
       └─ "+ Pergunta" › folha "Nova pergunta"     ("Vale para" com os serviços do Reservio, no lugar dos tipos)
```

**O molde:** E + C, como hoje, na ordem dele: onde estou ("‹ Ajustes da agenda" e o título), o estado (as duas chaves,
no mesmo cartão), o conteúdo (a lista), o resto ("+ Pergunta"); o perigo ("Remover esta pergunta") continua no fim da
folha. Uma coisa só na tela: as perguntas. A página não passa de cerca de 2 telas de rolagem no celular com os 3 grupos
da prancheta (regra 16).

**As telas da prancheta:**

| Tela | O que mostra |
| --- | --- |
| P1 | Sem o Reservio: a página de hoje, sem mudança. |
| P2 | Com o Reservio e a chave nova desligada (como ela entra): a dica "Desligada: com o Reservio conectado, a assistente não faz estas perguntas."; a pergunta do tipo com "Não é feita com o Reservio". |
| P3 | Com o Reservio e a chave ligada: as gerais, o grupo "Serviço do Reservio: Consulta online" e a pergunta do tipo marcada. |
| P4 | A folha "Nova pergunta" com o Reservio: "Vale para" com "Todas as consultas (pergunta geral)" e os serviços do Reservio; a dica diz que os tipos não valem. |
| P5 | Ajustes da agenda com o Reservio e a chave nova desligada: a linha "Perguntas antes de agendar" diz "Pausada com o Reservio". |

**Os nomes (do [dicionário](../mapa/painel-novo.md), seção 2, e os novos):**

| Na tela | De onde | No banco |
| --- | --- | --- |
| Perguntas antes de agendar | o dicionário (já existe) | `func_preconsulta`, `perguntas_preconsulta` |
| **Também com o Reservio** (o nome inteiro, onde a chave aparece fora da página: **Perguntas antes de agendar também com o Reservio**, o nome da Q-7 da DEC-374) | novo | `cadastro.func_preconsulta_reservio` |
| **Serviço do Reservio: (nome)**, o grupo da lista e a opção de "Vale para" | o "Serviço (do Reservio)" da Nova consulta (ação 67b) | `perguntas_preconsulta.reservio_servico_id` |
| **Não é feita com o Reservio** (etiqueta da pergunta de um tipo, com o Reservio) | novo | `tipo_consulta_id` preenchido |
| **Só com o Reservio** (etiqueta da pergunta de um serviço, sem o Reservio) | novo | `reservio_servico_id` preenchido |
| **Pausada com o Reservio** (o estado no índice e em "O que ela faz") | o "Pausada enquanto o Reservio estiver ligado" da seção 10 do dicionário | a de sempre ligada e a nova desligada |

Os nomes novos entram no dicionário no PR do código do painel, que é quando passam a existir na tela.

**Os controles e a confirmação:**

- a chave nova salva na hora (nível 0), como a de cima; um jeito de salvar só no cartão (regra 19). Ao ligar, a
  mensagem rápida diz o que passa a acontecer ("Ligada. Quem marcar pelo WhatsApp responde às perguntas antes da
  reserva.");
- "Vale para" continua um campo de escolha, com "Salvar" na folha (nível 1), como hoje;
- uma ação principal por tela: o "Salvar" da folha; a página continua sem botão principal, como hoje (o "+ Pergunta" é
  secundário);
- um aviso por vez: a explicação fica na dica da chave nova, sem faixa nem cartão a mais (regra 3).

**O que a clínica vê em cada estado:**

| Estado | A chave nova | "Vale para" | A lista |
| --- | --- | --- | --- |
| Sem o Reservio | não aparece | gerais e tipos (hoje) | como hoje; a de um serviço, com "Só com o Reservio" |
| Reservio conectado, a chave de sempre desligada | não aparece | gerais e serviços | as de um tipo com "Não é feita com o Reservio" |
| Reservio, a de sempre ligada, a nova desligada (P2) | aparece desligada, com a dica | gerais e serviços | idem |
| Reservio, as duas ligadas (P3) | ligada | gerais e serviços | idem |
| Plano sem o recurso | não aparece | — | a trava do plano, como hoje |

## 4. Fluxo e design (a lista do método)

1. O fluxo: seção 2. 2. A árvore: não muda (seção 3). 3. Toques: 4 até a chave, rara. 4. Molde E + C, na ordem.
5. Uma ação principal (o "Salvar" da folha); o perigo no fim da folha. 6. Sem ações rápidas novas. 7. Nada semanal no
"Mais"; 2 níveis abaixo da seção, como hoje. 8. Os nomes novos: seção 3. 9. Nenhum caminho novo. 10. Nível 0 na chave, 1
na folha. 11. Um aviso por vez: a dica da chave. 12. Só os tokens (a prancheta usa o `tokens.css` e o estilo do painel).
13. As fotos a 390, 820 e 1024 px no artefato do PR da prancheta. 16 a 19: sem abas, "‹ Ajustes da agenda" visível, um
assunto, sem cartão dentro de cartão, formulário em uma coluna.

## 5. O que o código fez (DEC-383)

1. **O servidor (o 24, um PR aqui):** `func_preconsulta_reservio` entre os campos editáveis do `abrir` e do `salvar`; o
   `agenda_preconsulta_listar` devolve o `reservio_servico_id` de cada pergunta, se o Reservio está conectado e os
   serviços que a assistente oferece (os marcados, de `integracoes_agenda.opcoes`); o `agenda_pergunta_salvar` aceita o
   `reservio_servico_id` (ou o tipo, ou nenhum: nunca os dois) e conta o limite de 10 ativas por serviço. É o que a
   DEC-375 deixou "para depois"; nenhum `sql/` novo.
2. **O painel (o `painel/fonte/08_horarios.js` do `rxsync-website`, um PR lá, com a ordem do Merge):** a chave, o "Vale para",
   os grupos, as etiquetas e o estado no índice e em "O que ela faz"; os nomes novos no dicionário e a ação 55 do
   [painel-novo.md](../mapa/painel-novo.md) no PR do mapa daqui.

## 6. Decidido pelo Jean em 13/12/2026

As 7 questões, com a sugestão que valeu (todas aceitas como estavam, [DEC-381](../decisoes.md#dec-381)).

10. **Q-10. Onde fica a chave nova?** Sugestão: na página "Perguntas antes de agendar", logo abaixo da chave de sempre,
    no mesmo cartão (P2 e P3). Não na página do Reservio: lá a clínica não procura as perguntas.
11. **Q-11. O nome na tela.** Sugestão: "Também com o Reservio" debaixo da chave "Perguntas antes de agendar"; fora da
    página ("O que ela faz"), o nome inteiro "Perguntas antes de agendar também com o Reservio".
12. **Q-12. Quando a chave nova aparece.** Sugestão: só com o Reservio conectado e a chave de sempre ligada. Sem o
    Reservio, a página fica como hoje (P1); a única diferença é a pergunta de um serviço que sobrou de quando a clínica
    teve o Reservio, com a etiqueta "Só com o Reservio" (seção 2).
13. **Q-13. Quais serviços aparecem em "Vale para".** Sugestão: só os que a assistente oferece (os marcados na página do
    Reservio), porque as perguntas só são feitas pelo WhatsApp; com o Reservio, os tipos de consulta saem da lista (P4).
14. **Q-14. As perguntas que não valem no momento.** Sugestão: nada é apagado; ficam na lista com a etiqueta "Não é feita
    com o Reservio" (a de um tipo, com o Reservio) ou "Só com o Reservio" (a de um serviço, sem ele). A de um serviço
    que deixou de ser oferecido fica no grupo dele, com o nome seguido de "(não oferecido)".
15. **Q-15. O estado no índice e em "O que ela faz".** Sugestão: "Ligada", "Pausada com o Reservio" (a de sempre ligada
    e a nova desligada, com o Reservio conectado; P5) ou "Desligada", para a clínica não achar que a assistente pergunta
    quando não pergunta.
16. **Q-16. A confirmação ao ligar a chave nova.** Sugestão: nível 0, como a chave de cima (salva na hora, com a
    mensagem rápida e "Desfazer"), sem janela: a clínica escolheu ligar, e as perguntas cadastradas são dela.
