# O assistente de gestão num balão, em todos os planos: o fluxo, o encaixe, a pesquisa e a prancheta

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos de hoje e os da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho da decisão do Jean de 10/12/2026: o assistente de gestão (o workflow 13, no painel da clínica)
fica mais fácil de achar, num balão no canto de baixo com uma apresentação curta na primeira vez, e passa a valer em
todos os planos, inclusive no teste grátis de 7 dias (no Essencial, só no painel). A IA da Central (o workflow 06) ganha
o mesmo balão. O caminho é o do ADR 0004 do documento Padrões da operação e do [método](metodo.md): o fluxo e o encaixe (este
documento), a pesquisa, a prancheta em HTML e, só com o ok do Jean, o código. **Para quem:** a sessão que escreve o
código e quem quiser saber por que o balão é assim.

**Estado: feito.** O Jean aprovou as fotos em 10/12/2026 e respondeu as 8 questões (seção 9;
[DEC-326](../decisoes.md#dec-326)); o código saiu no mesmo dia, como a seção 6 pede: o `sql/173`, os workflows 13 e 24,
o painel, a Central, os Termos v15, a Política v36, a página inicial, os preços, a página do painel e o mapa. O que o
código fez está na DEC-326; este documento fica como o registro do desenho.

**A prancheta** (saiu do repositório do site quando o código ficou pronto): `_pranchetas/assistente-balao.html` no `rxsync-website` (a pasta começa com "_", então o GitHub Pages não a
publica; tem `noindex`). A casca e as telas Hoje e Agenda são as do próprio painel, montadas pelo servidor simulado do
`scripts/fotos/painel_prints.mjs` (a "Clínica Exemplo", com nomes abreviados e inventados); o balão, a apresentação e a
conversa usam só o `tokens.css` e o estilo do painel. As fotos estão na seção 8.

## 0. O desenho em 8 linhas

- **O balão** sai do alto (o ícone de conversa ao lado da busca, que era discreto) e vai para o canto de baixo, à
  direita, em todas as telas do painel. No celular, fica acima da barra de baixo, na mesma linha da ação fixa da tela,
  que encolhe para dar lugar a ele; do iPad em diante, fica no canto com o nome escrito.
- **A primeira vez** que a pessoa toca no balão, a conversa abre com uma apresentação de 3 passos (o que ele faz, os
  exemplos do plano dela, como confirmar e desfazer), que se pode pular. Ela não aparece sozinha.
- **Rever:** "Como funciona", no alto da conversa, abre a apresentação de novo. "Rever o tour", em Conta, também.
- **Os exemplos** vão do simples ao mais completo e mostram a ideia: o que a pessoa teria de achar nos Ajustes, ela só
  pede. Só aparecem os exemplos do que o plano dela tem (`rx_recursos`).
- **Nasce ligado:** o assistente de gestão e o "Pode fazer alterações" vêm ligados nas contas novas, inclusive no teste.
  Nada muda sem o "sim", como hoje (DEC-209); o que entra é o **"Desfazer"**, por 24 horas, no painel e no WhatsApp.
- **Em todos os planos, no painel:** um recurso novo da `rx_recursos`, `assistente_painel`, vale sempre; o
  `assistente_dono` de hoje continua do Gestão e cobre o que fica nele: o assistente **pelo WhatsApp** (os números
  autorizados) e o **resumo do dia**. Nenhum workflow passa a conferir o nome do plano (DEC-063, DEC-102, DEC-166). O que
  cada ajuste exige continua igual (a pesquisa de satisfação, os médicos, as perguntas antes de agendar e o convidar
  quem sumiu seguem do Gestão).
- **O limite:** 20 perguntas por dia no Essencial e no teste; 60 no Gestão e no Enterprise, como hoje.
- **A Central:** o mesmo balão, no lugar do ícone do alto, sem apresentação e sem exemplos. A IA da Central é só do Jean
  e não depende de plano.

## 1. O que existe hoje (levantamento de 10/12/2026)

### 1.1 Onde está o ícone

| Onde | Arquivo e linha | Como é |
| --- | --- | --- |
| Painel, o ícone | `rxsync-website` `painel/fonte/pagina.html:89` | `#btnChat`, um ícone de conversa no cabeçalho, entre a busca e a Conta |
| Painel, quem vê | `rxsync-website` `painel/fonte/03_casca.js:103` | `$('btnChat').hidden = sem('assistente_dono')`: some no Essencial |
| Painel, a conversa | `rxsync-website` `painel/fonte/12_chat.js` (`chatAbrir`, linha 17) | tela cheia até 1.180 px, ao lado depois (`estilo.css:415-417`); no Essencial mostra a trava do plano; desligado, "Ligar em Conta › Assistente de gestão" (só o dono) |
| Painel, o texto do ajuste | `rxsync-website` `painel/fonte/04_campos_dados.js:56` | "Converse com ele aqui no painel, pelo ícone de conversa no alto" |
| Central, o ícone | `rxsync-website` `central/fonte/03_casca.js:68` | `#btn-assistente` no cabeçalho, só com a chave `tela_assistente` ligada |
| Central, a conversa | `rxsync-website` `central/fonte/10_assistente.js` | ao lado a partir de 1.180 px, tela cheia abaixo (`estilo_assistente.css`) |

### 1.2 Como o plano limita hoje

- **A função:** `rx_recursos(c)`; a versão em vigor é a do **`sql/068_teste_gratis_jornada.sql:55-74`** (cópia da do
  `sql/046`). Cada recurso de `rx_recursos_liberaveis()` (`sql/029:144-147`, onde está `assistente_dono`) vale quando o
  plano não é o Essencial, **ou** quando há liberação em vigor (`recursos_liberados`), **ou** quando é um teste novo em
  andamento (`rx_teste_libera`, `sql/068:44-49`).
- **O teste grátis já tem o assistente:** `rx_teste_libera` é verdadeira desde o aceite até "Teste encerrado",
  inclusive antes de conectar o WhatsApp. O painel já diz isso (`03_casca.js:127`, "Durante o teste, tudo do plano
  Gestão está liberado").
- **Quem lê `assistente_dono`:** o 13 ("Achar cliente": `assistente_dono !== true` → "O assistente de gestão faz parte
  do plano Gestão Inteligente…"; e o resumo do dia, "Ler cadastros (briefing)"), o 10 ("É o dono?"), as
  `rx_assistente_ajuste_propor` e `rx_assistente_ajuste_confirmar` (`sql/094:60` e `sql/094:92`) e o painel.
- **Quem desliga ao descer de plano:** o gatilho `rx_cadastro_plano_desce` (`sql/046:66-81`) apaga
  `assistente_dono_ativa` quando o plano muda para o Essencial.
- **O que o teste diz que o Essencial não inclui:** `rx_teste_nao_inclui` (`sql/068:92-96`) lista "assistente de gestão
  pelo seu WhatsApp" (vai no aviso do dia 5 e no do fim, workflow 25).
- **Os dois botões nascem desligados:** `assistente_dono_ativa` e `dono_pode_editar` têm `DEFAULT ''`
  (`sql/historico/11_cadastro_faq_nichos.sql:124-126`). Hoje, quem toca no ícone pela primeira vez vê "O assistente de
  gestão está desligado".
- **O limite:** 60 perguntas por dia (`cadastro.dono_limite_dia`, vazio = 60; [`planos.md`](../mapa/planos.md), linha 90).

### 1.3 O que os textos dizem sobre ser do plano

| Onde | Arquivo:linha | O que diz |
| --- | --- | --- |
| Termos (v14, em vigor) | `rxsync-website` `termos/index.html:961` (e `termos/2026-12-v14.html:958`) | o item "Assistente de gestão para o Cliente…" fica na lista do **3. Plano Gestão Inteligente** (que começa na linha 950), com o limite de 60 perguntas por dia |
| Termos, o teste | `termos/index.html:383-384` | "Durante o Teste, o Cliente utiliza os recursos do Plano Gestão Inteligente" (continua certo) |
| Termos, 7.10 | `termos/index.html:551` | "Quando usar o assistente de gestão…" (sem plano; continua certo) |
| Política (v34, em vigor) | `rxsync-website` `privacidade.html:175` | "no plano Gestão Inteligente, os números autorizados a usar o assistente de gestão e as conversas com ele" |
| Política | `privacidade.html:230` e `:279` | o assistente de gestão, sem plano (continuam certos) |
| Página inicial, planos | `rxsync-website` `index.html:1179` | "Assistente de gestão" com a etiqueta "Gestão" |
| Página inicial, cartão do Gestão | `index.html:1260` | "Assistente de gestão no painel e no seu WhatsApp" na lista do Gestão |
| Página inicial, comparação | `index.html:1298` | "Assistente de gestão no seu WhatsApp": Essencial "—", Gestão "Sim", Enterprise "Sim" |
| Preços, cartão do Gestão | `rxsync-website` `precos/index.html:184` | "Assistente de gestão no painel e no seu WhatsApp" |
| Preços, comparação | `precos/index.html:221` | a mesma linha da comparação, com "—" no Essencial |
| Página do painel | `rxsync-website` `painel-da-clinica/index.html:164-168` e `:248` | a seção "Assistente de gestão" com a etiqueta "Gestão" e a comparação com "—" |
| FAQ | `rxsync-website` `scripts/dados/faq.json` (gerado aqui) | **não cita** o assistente de gestão; a resposta do teste ("tudo do Gestão Inteligente", linha 77) continua certa |
| Mapa | `docs/mapa/planos.md:57` e `:86`; `docs/mapa/funcionalidades.md` 3.59, 3.61 e 4.23; `docs/mapa/painel-novo.md:473`, `:586`, `:591`, `:638` e `:655-656` | "só no Gestão", "ícone no alto" |
| A Maria | `maria/conhecimento.md` | não cita o assistente de gestão |

### 1.4 A IA da Central (06)

É só do Jean (a Central é o painel admin do RXSync) e liga pela chave `tela_assistente` (nível 2, `central/fonte/01_base.js:182`;
[`central.md`](../mapa/central.md), "Chaves de ligar e desligar"). O 06 não lê `rx_recursos` nem o plano de ninguém
(a única palavra "plano" nele é o caminho "Conta › Plano e pagamento" na lista dos lugares que ele cita). **O plano não a
afeta.** Para ela, a decisão é só o balão.

## 2. Os 12 exemplos contra a lista do que ele muda

A lista é o `scripts/ajustes_assistente.json` (DEC-209): entram os campos do catálogo (`scripts/caminhos_validos.json`,
"campos") menos os de "fora", e os assuntos de "outros". O recurso é o do campo no catálogo (ou do assunto em "outros").

| # | Exemplo do Jean | Ajuste (chave) | Recurso do plano | A frase final (no dicionário) |
| --- | --- | --- | --- | --- |
| 1 | "Não responda mais o número que termina em XXXX, é do meu marido." (o final do Jean, aqui escondido) | `numeros_sem_ia` (Números que ela não responde, Assistente › Limites) | nenhum | **trocada:** "Não responda mais o número do meu marido." O campo guarda o número inteiro: com só o final, ele não tem como achar o número, então o assistente pede o número inteiro, com o DDD, antes de mostrar a mudança (nenhum número escrito no exemplo) |
| 2 | "Sábado agora é das 8h às 12h." | `horario_funcionamento` (Horário de funcionamento, Assistente › Jeito de conversar) | nenhum | "Sábado agora atendemos das 8h às 12h." O horário em que ela marca é outro lugar (Agenda › Ajustes da agenda › Horários de atendimento, a grade, que o 13 também muda): a proposta mostra os dois |
| 3 | "A consulta particular passou para R$ 280." | `politica_precos` (Preços, Assistente › Valores, convênios e regras) | nenhum | igual. Se a clínica cobra pelo Asaas com valor padrão, a proposta mostra também o `pagamento_valor_padrao` (está na lista) |
| 4 | "Liga a pesquisa de satisfação depois das consultas." | `pesquisa_ativa` (Pesquisa de satisfação, Assistente › Mensagens automáticas) | `pesquisa` | "Liga a pesquisa de satisfação depois das consultas." Só no Gestão (e no teste). No painel, ligar é nível 2 (diz que ela passa a escrever sem o paciente pedir); a proposta leva o mesmo texto |
| 5 | "Fecha a agenda no dia 24 e no 31 à tarde." | `feriados` (Agenda › Ajustes da agenda › Feriados) | nenhum | **trocada:** "Não vamos atender na véspera de Natal nem na de Ano Novo." Os Feriados só têm o dia inteiro (os pontos facultativos "Véspera de Natal (24/12)" e "Véspera de Ano Novo (31/12)"); meio dia não existe lá. "À tarde" é um bloqueio na agenda, que o 13 também faz, mas não é um ajuste |
| 6 | "Quero os lembretes 1 dia antes e 2 horas antes." | `lembrete_horarios` (Lembretes de consulta, Assistente › Mensagens automáticas) | nenhum | **trocada:** "Quero os lembretes 2 dias antes e 3 horas antes." 1 dia e 2 horas é o padrão de toda clínica nova: o exemplo não mudaria nada. As opções são 48, 24 horas, a manhã do dia, 3, 2 e 1 hora antes |
| 7 | "Deixa 15 minutos entre as consultas e só marca com 4 horas de antecedência." | `buffer_min` (Intervalo entre consultas) e `antecedencia_minima_h` (Antecedência mínima), Agenda › Ajustes da agenda › Regras da agenda | nenhum | igual |
| 8 | "Coloca nas perguntas frequentes que aceitamos Pix e cartão em até 3 vezes." | `faq` (Assistente › Perguntas frequentes) | nenhum | igual. Formas de pagamento (`formas_pagamento`) também está na lista, para quem preferir |
| 9 | "A Dra. Ana agora atende terça e quinta, das 14h às 18h, só retorno de 30 minutos." | `medicos` (Agenda › Ajustes da agenda › Médicos e tipos: a grade da médica e o tipo) | `medicos` | igual (na prancheta, "Dra. Clara", a médica da clínica inventada). Precisa da "Agenda por médico" ligada; desligada, a proposta liga junto |
| 10 | "Antes de marcar a primeira consulta, pergunta se tem convênio e o motivo da consulta." | `perguntas` (Agenda › Ajustes da agenda › Perguntas antes de agendar) | `preconsulta` | **ajustada:** "Antes de marcar, pergunta se a pessoa tem convênio e qual o motivo da consulta." A pergunta vale para todos os tipos ou para um tipo de consulta; "só na primeira consulta" depende de a clínica ter o tipo "Primeira consulta" em Médicos e tipos |
| 11 | "Se alguém falar em sangramento ou dor forte, chama a equipe na hora." | `gatilhos_urgencia` (O que é urgência, Assistente › Urgência e equipe) | nenhum | "Se alguém falar em sangramento ou dor forte, trate como urgência e avise a equipe na hora." É o campo "O que é urgência" (sinais que fazem a assistente parar e avisar a equipe na hora). O telefone de urgência e o WhatsApp dos avisos ficam de fora da lista e não entram |
| 12 | "Convida para voltar quem não aparece há 6 meses, no máximo 10 por dia." | `func_reativacao` (Convidar quem sumiu), `reativacao_dias` (Convidar depois de) e `relac_limite_dia` (Limite de avisos por dia), Assistente › Mensagens automáticas | `relacionamento` | igual (6 meses é o padrão; "10 por dia" existe na lista). O limite vale somando os avisos de retorno e os convites |

**Fora dos exemplos (como pedido):** o link de pagamento, o telefone de urgência, o WhatsApp dos avisos, a equipe e o
plano, que estão em "fora" e "fora_sem_campo" do `ajustes_assistente.json`. Nenhum dos 12 caiu fora: 4 foram trocados
ou ajustados (1, 5, 6 e 10), pelo motivo da tabela.

**As trocas** dos exemplos 1, 5, 6 e 10 foram confirmadas pelo Jean em 10/12/2026 (DEC-326).

**Por plano:** no Essencial ficam 8 (1, 2, 3, 5, 6, 7, 8 e 11); no Gestão, no Enterprise e no teste, os 12. A lista sai
da `rx_recursos` da clínica: o painel já recebe `recursos` no `abrir`, então o filtro é no próprio painel.

**Os níveis na apresentação (um de cada):**

| Nível | Essencial | Com o recurso |
| --- | --- | --- |
| Simples | 2 · "Sábado agora atendemos das 8h às 12h." | 3 · "A consulta particular passou para R$ 280." |
| Médio | 6 · "Quero os lembretes 2 dias antes e 3 horas antes." | 7 · "Deixa 15 minutos entre as consultas e só marca com 4 horas de antecedência." |
| Mais completo | 11 · "Se alguém falar em sangramento ou dor forte, trate como urgência e avise a equipe na hora." | 9 · "A Dra. Ana agora atende terça e quinta, das 14h às 18h, só retorno de 30 minutos." (precisa de `medicos`; sem ele, o 11) |

Os outros viram as sugestões da conversa ("Experimente pedir"), junto das perguntas de hoje ("Quem vem amanhã?").

## 3. O fluxo (sem visual)

### 3.1 Quem usa e o que precisa resolver

| Quem | O que precisa | Lugar natural | Frequência |
| --- | --- | --- | --- |
| **O dono** | mudar um ajuste sem procurar onde ele fica; perguntar da agenda e dos resultados | em qualquer tela, no momento em que lembra ("a consulta subiu") | semanal (perguntas: diária) |
| **A equipe** | perguntar da agenda; mudar o que o dono deixou ("Pode fazer alterações") | na tela em que está | diária |
| **O Jean (Central)** | perguntar sobre as clínicas e pedir ações que ele confirma | em qualquer tela da Central | diária |

### 3.2 Do balão à mudança (painel)

```mermaid
flowchart TD
  A[qualquer tela do painel] --> B[toca no balão]
  B --> C{já viu a apresentação?<br/>painel_usuarios.tour: assistente_gestao}
  C -- não --> D[passo 1: o que ele faz]
  D --> E[passo 2: um exemplo de cada nível, só do que o plano tem]
  E --> F[passo 3: nada muda sem o sim; Desfazer]
  D -- Pular --> G
  E -- Pular --> G
  E -- toca num exemplo --> G2[marca como visto; a conversa abre com o exemplo no campo, sem enviar]
  F -- Começar --> G[marca como visto]
  C -- sim --> L
  G --> L{o assistente está ligado?<br/>nasce ligado; só está desligado se o dono desligou}
  G2 --> L
  L -- não, é o dono --> M[Ligar, nível 0, com Desfazer]
  L -- não, é a equipe --> N[Só o dono da conta liga o assistente]
  L -- sim --> H[a conversa: o oi, as sugestões do plano e o campo]
  M --> H
  H --> I[escreve o pedido]
  I --> J[13: ver_ajuste e propor_ajuste: como está e como fica; Confirma?]
  J --> K{Confirmar ou sim}
  K -- Não --> H
  K -- sim --> O[13: confirmar_ajuste, gravado pelo 24 com as mesmas regras do painel]
  O --> P[O que mudou, com Desfazer; a tela aberta recarrega o que mudou]
  P -- Desfazer, até 24 horas --> Q[volta ao valor de antes, nível 0; mensagem rápida Desfeito]
```

- **A apresentação não aparece sozinha:** só no primeiro toque no balão. Assim ela não disputa a primeira vista com o
  tour de Hoje nem com o cartão de estado (regra 3, um aviso por vez). O próprio balão é o convite.
- **"Pular"** em qualquer passo fecha a apresentação e marca como vista (não volta sozinha); **"Esc"** e o "Fechar"
  fazem o mesmo que "Pular". Fechar no meio não perde nada da conversa.
- **Rever:** "Como funciona", no alto da conversa (1 toque com ela aberta), e "Rever o tour", em Conta, que limpa
  também esta marca.
- **Onde fica a marca:** em `painel_usuarios.tour`, a chave `assistente_gestao` ("visto"), pela `rx_painel_tour` de hoje
  (`sql/081`; o nome passa na regra `^[a-z_/]{2,40}$`): por pessoa, em todos os aparelhos, **sem SQL novo**. Nada no
  armazenamento do navegador.
- **"Começar"** só fecha a apresentação: o assistente e o "Pode fazer alterações" já nascem ligados (DEC-326). O
  "Ligar" aparece só na conta em que o dono desligou.
- **O "Desfazer" é novo:** hoje o cartão "O que mudou" só lista. O "Desfazer" volta o que aquela confirmação mudou para o
  "como está" guardado na proposta (a `rx_assistente_ajuste_propor` já guarda o antes e o depois), sem nova pergunta
  (nível 0, como o "Desfazer" das chaves do painel), **por 24 horas**, no painel (o botão, também depois de fechar e
  abrir a conversa, de recarregar a página e para outra pessoa da equipe: a mudança é da clínica) e no WhatsApp
  ("desfaz", nos planos com o WhatsApp: a última de lá; com uma proposta esperando a confirmação, é um "não" a ela), e
  só se ninguém mudou aquele ajuste depois (se mudou, "Não dá para desfazer: o ajuste mudou depois. Confira em …", com o
  caminho). A criação de um item novo (médico, tipo de consulta, pergunta) não se desfaz. Vale para os ajustes; na
  agenda, o desfazer de hoje (`sql/066`) cobre o cancelamento.
- **O que o Essencial vê:** a mesma apresentação e a mesma conversa, com os exemplos e as sugestões do plano dele, **sem**
  a linha "Também no seu WhatsApp" e sem citar os documentos dos pacientes nem o resumo do dia (prancheta, B5 e B7e). Em
  Conta › Assistente de gestão, ele liga o assistente e o "Pode fazer alterações"; os números autorizados e o resumo do
  dia aparecem com a trava do plano. Se pedir na conversa algo do WhatsApp ou do resumo, a resposta diz que é do Gestão,
  com o caminho Conta › Plano e pagamento.
- **O que não muda:** a confirmação no banco (DEC-209), o registro "pelo assistente de gestão" em Conta › Acessos
  recentes, os ajustes que exigem recurso (no Essencial, pedir a pesquisa de satisfação continua respondendo que é do
  Gestão, com o caminho Conta › Plano e pagamento). O limite passa a vir da `rx_recursos`: 20 perguntas por dia no
  Essencial e no teste, 60 no Gestão e no Enterprise (um limite próprio da clínica, `cadastro.dono_limite_dia`, continua
  valendo por cima).

### 3.3 Os toques (celular)

| Do início até | Hoje | Depois |
| --- | --- | --- |
| Abrir a conversa | 1 (o ícone do alto, pequeno, entre a busca e a Conta) | **1** (o balão, no alcance do polegar) |
| Pedir uma mudança, da primeira vez | 1 + achar o ícone; desligado: + Conta › Assistente de gestão + ligar 2 chaves + voltar (6 ou mais) | **5**: balão, "Continuar", "Continuar", "Começar" e "Enviar", depois de escrever; ou **4** pelo exemplo: balão, "Continuar", tocar num exemplo e "Enviar" (o assistente já nasce ligado) |
| Pedir uma mudança, da segunda vez em diante | 2 (ícone, enviar) | **2**: balão, escrever e "Enviar" (ou 2 tocando numa sugestão) |
| Confirmar | 1 ("Confirmar") | **1** |
| Desfazer | não existe (pedir de novo ou ir ao ajuste) | **1** ("Desfazer", por 24 horas; no WhatsApp, "desfaz") |
| Rever a apresentação | não existe | **2**: balão, "Como funciona" |

### 3.4 A Central (06)

```mermaid
flowchart TD
  A[qualquer tela da Central] --> B[toca no balão]
  B --> C[a conversa de hoje: ao lado a partir de 1.180 px, tela cheia abaixo]
  C --> D[pergunta ou pede; nada muda sem o Confirmar, DEC-145]
```

- O balão só aparece com a chave `tela_assistente` ligada (Ajustes da Central), como o ícone de hoje.
- **Sem apresentação e sem exemplos** na conversa vazia (DEC-326): quem usa é só o Jean, que conhece o assistente. Os
  exemplos são só das clínicas.
- O atalho "Perguntar ao assistente" da ficha da clínica continua (abre a conversa com o nome dela no campo).
- No celular, o balão fica acima da barra de baixo da Central (5 abas); a Central não tem ação fixa embaixo, então
  nada encolhe.

## 4. O encaixe

### 4.1 A árvore (só o que muda)

```mermaid
flowchart LR
  subgraph Antes
    T1[Cabeçalho: estado · busca · chat só no Gestão · Conta]
  end
  subgraph Depois
    T2[Cabeçalho: estado · busca · Conta]
    B2[Balão no canto de baixo, em todas as telas e todos os planos]
    B2 --> AP[Apresentação 3 passos, só no primeiro toque]
    B2 --> CV[Conversa: Como funciona · Fechar]
    CV --> AP
  end
```

- **Sai** o `#btnChat` do cabeçalho do painel e o `#btn-assistente` do cabeçalho da Central. O assistente continua na
  busca (⌘K), como "Assistente de gestão".
- **Não é tela nova nem nível novo:** a conversa é a folha de hoje (molde H, que não conta nível). A apresentação mora
  dentro dela, no lugar da conversa vazia.
- **Conta › Assistente de gestão** continua o lugar de ligar, dos números autorizados, do "Pode fazer alterações" e do
  resumo do dia (os números e o resumo, só nos planos com o WhatsApp); o texto do campo muda de "pelo ícone de conversa
  no alto" para "pelo balão, no canto de baixo".
- **Uma ação principal por tela continua:** o balão é a entrada de uma ferramenta da casca, como a barra e a busca, não
  uma segunda ação da tela. O `painel_alcance.mjs` precisa ignorá-lo na contagem (seção 6).

### 4.2 Onde o balão fica (as regras que a prancheta confere)

No celular, só o desenho do balão; do iPad em diante, com o nome (DEC-326):

| Largura | Lugar | O que ele nunca cobre |
| --- | --- | --- |
| Celular (até 767 px) | canto de baixo, à direita, acima da barra de baixo; só o desenho do balão, com o nome para o leitor de tela | a ação fixa da tela ("Nova consulta", "Salvar horários"): ela encolhe e fica ao lado, na mesma linha; a barra de baixo; as ações rápidas e a ação principal, rolando até o fim (o fim da página já tem folga para os dois) |
| iPad em pé (768 a 1023 px) | canto de baixo, à direita; com o nome "Assistente de gestão" | a ação principal (vai para o alto da tela nesta largura); o fim da página ganha folga para ele |
| iPad deitado e computador (1024 px em diante) | o mesmo | o mesmo; a partir de 1.180 px, a conversa abre ao lado e o balão some enquanto ela está aberta |

- **Some** com o teclado aberto (como a ação fixa) e com a conversa aberta; volta ao fechar, com o foco nele.
- **O cartão do tour e a mensagem rápida ("Desfazer")** ficam por cima enquanto aparecem; no computador, o cartão do
  tour sobe acima do balão, para não ficarem um sobre o outro.
- **Contagem nova:** quando houver mensagem nova do assistente com a conversa fechada (a resposta que chegou depois de
  fechar), o balão ganha o selo com o número, como o da Agenda.

### 4.3 Os nomes

- **"Assistente de gestão"** continua o nome (dicionário, seção 2 do [`painel-novo.md`](../mapa/painel-novo.md)); o
  balão, o título da conversa e a busca usam o mesmo. Nunca "Assistente" sozinho, que é a IA dos pacientes (a aba
  "Assistente" da barra).
- **Nomes novos para o dicionário (no PR do código):** **balão do assistente** (o botão do canto), **apresentação do
  assistente** (os 3 passos; para a pessoa, "Como funciona"), **"Desfazer"** no cartão "O que mudou".
- Os textos da apresentação estão na prancheta (B3 a B6) e seguem a linguagem do CFM (nada de "melhor", "garante",
  "100%"); dizem o que a clínica pode fazer.

## 5. A pesquisa (10/12/2026)

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| O botão flutuante: um por tela, 56 por 56, para a ação mais comum; a 16 da borda no celular e 24 no iPad e no computador | Material Design 1, "Buttons: Floating Action Button" (2014-2016, vista em 10/12/2026); Material 2, "Floating action button" (vista em 10/12/2026) | o balão de 56 px, a 16 px da borda no celular e a 24 px do iPad em diante |
| O botão com nome não deve ficar acima de uma barra de baixo: ocupa tela demais; com rolagem, o com nome encolhe para só o desenho | Material 2 (iOS), "Floating action button" (vista em 10/12/2026); Microsoft Fluent 2, "Button" no Android (vista em 10/12/2026); Material 3 citado por P. Millais, Medium ([sem data], visto em 10/12/2026) | no celular, só o desenho; o nome escrito só do iPad em diante (sem barra de baixo) |
| Os chats de atendimento ficam no canto de baixo, à direita, e no celular não se mexem de lá; a folga mínima da borda é de 20 px | Intercom, "Messenger FAQs" (atualizada em 2026, vista em 10/12/2026; fornecedor) | o lugar que as pessoas já conhecem (é também o do chat da Maria no site, DEC-266) |
| O botão do chat por cima dos botões da página é uma reclamação comum no celular | Intercom Community, "Intercom Messenger overlapping mobile action buttons on iOS Safari" ([sem data], visto em 10/12/2026) | a regra de nunca cobrir a ação fixa: ela encolhe, e a prancheta confere |
| O foco nunca pode ficar escondido atrás de algo fixo | W3C, WCAG 2.2, critério 2.4.11 "Focus Not Obscured (Minimum)" (12/12/2024) | a folga no fim da página e o balão que some com o teclado |
| Tutorial de cartões no começo: quem pulou foi tão bem ou melhor que quem leu; prefira ajuda no contexto | NN/g, "Mobile-App Onboarding" e "Mobile Tutorials" (A. Kendrick, 08/03/2020) | a apresentação só quando a pessoa toca no balão, curta, e já dentro da conversa, com exemplos que se tocam |
| Se houver tutorial, deixe pular; o pulado não volta sozinho, mas fica fácil de achar para rever; ensine fazendo | Apple, Human Interface Guidelines, "Onboarding" (vista em 10/12/2026) | "Pular" em todos os passos, marca por pessoa e "Como funciona" no alto da conversa; o exemplo tocado vira o pedido |
| Tours de 3 a 5 passos; quanto mais passos, mais gente desiste | Appcues, "Build effective product tours" ([sem data], visto em 10/12/2026; fornecedor) | 3 passos |
| Tours aberto pela pessoa terminam mais (67%) que os que abrem sozinhos depois de um tempo (31%); 3 e 4 passos terminam em 72% a 74%, 7 ou mais em 16% | Chameleon, "What 550M data points say about your product tour" ([sem data], visto em 10/12/2026; fornecedor, sem método publicado; o relatório de 2019 da mesma empresa dá 46% para 4 passos) | a apresentação abre pelo toque da pessoa, não sozinha |
| A pesquisa do chat da Maria (NN/g, 24/04/2026): uma entrada de chat só; a primeira mensagem diz o que ele faz; sugestões como botões | [chat-maria.md](chat-maria.md), seção 4.1 | o ícone do alto sai (um lugar só); o oi diz o que ele faz e as sugestões são do plano |

**O que a pesquisa não resolve:** não achei estudo sobre o efeito do balão no uso de um assistente de configuração em
produto B2B; os números de tours são de fornecedores. A medida certa é a nossa: o uso do 13 pelo painel antes e depois
(seção 6, as medidas).

## 6. O que muda quando o código vier (sem o código)

Na ordem do Merge: **1)** `rxsync-sistema` (o SQL, os workflows, o mapa e a DEC); **2)** `rxsync-website` (o painel, a Central,
os Termos, a Política e as páginas de venda).

- **SQL novo** (o próximo número livre na hora; o `sql/172` já é da DEC-325, e 164, 169 e 170 estão vagos na pasta e
  podem ser de PRs abertos):
  - `rx_recursos` (cópia da do `sql/068`) com duas chaves novas, sem nome de plano: **`assistente_painel`**, sempre
    verdadeira (o assistente de gestão no painel, em todos os planos e no teste), e **`assistente_limite_dia`**: 20 no
    Essencial e no teste, 60 nos outros (a regra fica na função, pela `rx_plano` e pela `rx_teste_libera`, como o
    `info_extra`). O **`assistente_dono`** continua como hoje (Gestão, Enterprise, liberação e teste) e passa a querer
    dizer só o WhatsApp pelos números autorizados e o resumo do dia;
  - **nasce ligado:** `assistente_dono_ativa` e `dono_pode_editar` com `'SIM'` nas contas novas, inclusive no teste (o
    `DEFAULT` das duas colunas e a criação da conta). As contas que já existem ficam como estão; quem tem o assistente
    desligado vê o "Ligar" na conversa (só o dono);
  - `rx_cadastro_plano_desce` deixa de apagar `assistente_dono_ativa` e `dono_pode_editar` ao descer para o Essencial
    (o assistente no painel continua; o WhatsApp e o resumo param pelo recurso);
  - `rx_assistente_ajuste_propor` e `rx_assistente_ajuste_confirmar` (`sql/094`) passam a conferir `assistente_painel`
    no pedido do painel e `assistente_dono` no do WhatsApp;
  - o **"Desfazer"**: uma ação nova que volta a proposta confirmada ao "como está", por 24 horas, só se o ajuste não
    mudou depois, com o mesmo registro "pelo assistente de gestão";
  - `rx_teste_nao_inclui` não muda (o Essencial continua sem o assistente pelo WhatsApp).
- **Workflows:** o 13 confere `assistente_painel` quando o pedido vem do painel e `assistente_dono` quando vem do
  WhatsApp (e no resumo do dia, como hoje); o limite do dia vem de `assistente_limite_dia` (com o
  `cadastro.dono_limite_dia` por cima, se houver); a ação "Desfazer" (o botão do painel e o "desfaz" no WhatsApp); a
  frase "faz parte do plano Gestão Inteligente" passa a valer só para o WhatsApp e o resumo. O 10 ("É o dono?") continua
  com `assistente_dono`. O 25 e o 06 não mudam.
- **Painel** (`painel/fonte/`, montado): o balão no lugar do `#btnChat`, visível com `assistente_painel`; a apresentação
  em `12_chat.js` (ou num arquivo à parte, como o `tour.js`, para o painel caber nos 400 KB), com os exemplos filtrados
  pelos `recursos`; a linha "Também no seu WhatsApp" e as sugestões de documentos só com `assistente_dono`; o
  "Desfazer" no "O que mudou", por 24 horas; em Conta › Assistente de gestão, o liga/desliga e o "Pode fazer alterações"
  para todos, e os números autorizados e o resumo do dia com a trava do plano (`CAMPO_RECURSO` em `05_campos.js`); o
  texto do campo em `04_campos_dados.js:56`; o `painel_alcance.mjs` ignora o balão na contagem de ações principais; as
  fotos do `painel_prints.mjs`; `node scripts/testes/painel_alcance.mjs --gravar` e a cópia dos caminhos.
- **Central** (`central/fonte/`, montada): o balão no lugar do `#btn-assistente`; sem apresentação e sem exemplos.
- **Termos v15** (`node scripts/montar/termos_fixo.mjs`): o assistente de gestão **no Painel de Configuração** entra no item "1"
  (todos os planos), com 20 perguntas por dia no Essencial e no Teste e 60 nos outros, e com o "Desfazer" por 24 horas;
  o assistente **pelo Canal de Mensageria** (números autorizados) e o resumo diário ficam no "3. Plano Gestão
  Inteligente"; a cláusula do Teste diz o limite de 20.
- **Política v36** (a v35 é da DEC-325): `privacidade.html:175` passa a dizer as conversas com o assistente de gestão no
  painel, em todos os planos, e, no plano Gestão Inteligente, os números autorizados e as conversas pelo WhatsApp; nada
  novo é coletado (a marca da apresentação é a do tour, já dita).
- **Site:** `index.html:1179` (o assistente no painel para todos; o WhatsApp com a etiqueta "Gestão"), `:1260` (o cartão
  do Gestão fica com "no seu WhatsApp") e `:1298` (a linha do WhatsApp fica igual; entra a linha "Assistente de gestão no
  painel", "Sim" nos três); `precos/index.html:184` e `:221` do mesmo jeito; `painel-da-clinica/index.html:164-168` e
  `:248`; o `lastmod` de cada página no `sitemap.xml`. O FAQ não muda.
- **Mapa:** `docs/mapa/planos.md` (o 57, o 86 e o 90, com os limites de 20 e 60), `docs/mapa/funcionalidades.md` (3.59,
  3.61, 4.23 e uma linha nova para a apresentação), `docs/mapa/painel-novo.md` (o dicionário, as ações 114 a 118, a
  disposição e o "O chat"), `docs/mapa/central.md` (o balão).
- **As medidas:** quantas clínicas usam o 13 pelo painel por semana (antes e depois), quantas propostas viram "sim" e
  quantas são desfeitas (do registro que já existe).

## 7. Os riscos

- **Custo:** o Essencial passa a usar a IA do 13 (a API do Claude, com a OpenAI de reserva, DEC-321). Com o limite de 20
  perguntas por dia no Essencial e no teste, o teto é conhecido.
- **Dois "Assistente" na tela do celular:** a aba "Assistente" (a IA dos pacientes) e o balão do assistente de gestão,
  a poucos centímetros. O nome sempre completo no balão (leitor de tela e iPad) e o título da conversa ajudam.
- **O balão sobre o conteúdo enquanto rola:** é o normal desse padrão; o fim de cada página tem folga e a prancheta
  confere que, parado no alto e no fim, ele não cobre nenhum botão.

## 8. Fotos

Da prancheta, em 390 px (celular, 390 × 844), 820 px (iPad em pé, 820 × 1180) e 1024 px (iPad deitado, 1024 × 768), na
escala 1. Conferido em cada uma, no alto e no fim da página: nada passa da largura, e o balão não cobre a ação principal
(nem a fixa do celular nem a do alto), as ações rápidas ("Abrir no WhatsApp", "Resolvido"), a barra de baixo nem, no fim
da página, nenhum botão ou link (em 1024 px, na última linha da lista, ele fica sobre a etiqueta de estado "Não paga", que
não é botão; o código dá à lista um espaço no fim do tamanho do balão).

| Tela | 390 px | 820 px | 1024 px |
| --- | --- | --- | --- |
| B1 · Hoje com o balão | [foto](fotos/assistente-balao/b1-390.webp) | [foto](fotos/assistente-balao/b1-820.webp) | [foto](fotos/assistente-balao/b1-1024.webp) |
| B2 · Agenda: o balão ao lado de "Nova consulta" | [foto](fotos/assistente-balao/b2-390.webp) | [foto](fotos/assistente-balao/b2-820.webp) | [foto](fotos/assistente-balao/b2-1024.webp) |
| B3 · Apresentação 1 de 3: o que ele faz | [foto](fotos/assistente-balao/b3-390.webp) | [foto](fotos/assistente-balao/b3-820.webp) | [foto](fotos/assistente-balao/b3-1024.webp) |
| B4 · 2 de 3: os exemplos, com Médicos e tipos | [foto](fotos/assistente-balao/b4-390.webp) | [foto](fotos/assistente-balao/b4-820.webp) | [foto](fotos/assistente-balao/b4-1024.webp) |
| B5 · 2 de 3: os exemplos do Essencial | [foto](fotos/assistente-balao/b5-390.webp) | [foto](fotos/assistente-balao/b5-820.webp) | [foto](fotos/assistente-balao/b5-1024.webp) |
| B6 · 3 de 3: nada muda sem o "sim" e o "Desfazer" de 24 horas | [foto](fotos/assistente-balao/b6-390.webp) | [foto](fotos/assistente-balao/b6-820.webp) | [foto](fotos/assistente-balao/b6-1024.webp) |
| B7 · A conversa da segunda vez, plano com WhatsApp: "Como funciona" e as sugestões | [foto](fotos/assistente-balao/b7-390.webp) | [foto](fotos/assistente-balao/b7-820.webp) | [foto](fotos/assistente-balao/b7-1024.webp) |
| B7e · A mesma conversa no Essencial: sem WhatsApp nem documentos | [foto](fotos/assistente-balao/b7e-390.webp) | [foto](fotos/assistente-balao/b7e-820.webp) | [foto](fotos/assistente-balao/b7e-1024.webp) |
| B8 · O pedido vira proposta | [foto](fotos/assistente-balao/b8-390.webp) | [foto](fotos/assistente-balao/b8-820.webp) | [foto](fotos/assistente-balao/b8-1024.webp) |
| B9 · "O que mudou", com "Desfazer" (24 horas) | [foto](fotos/assistente-balao/b9-390.webp) | [foto](fotos/assistente-balao/b9-820.webp) | [foto](fotos/assistente-balao/b9-1024.webp) |
| B10 · Equipe, numa conta em que o dono desligou o assistente | [foto](fotos/assistente-balao/b10-390.webp) | [foto](fotos/assistente-balao/b10-820.webp) | [foto](fotos/assistente-balao/b10-1024.webp) |

## 9. Decisões do Jean (10/12/2026)

O Jean aprovou as fotos e respondeu as 8 questões ([DEC-326](../decisoes.md#dec-326)):

1. **O gênero (Q-AB-1):** "o assistente de gestão", no masculino, como no dicionário e nos Termos.
2. **Ligado de fábrica (Q-AB-2):** o assistente de gestão e o "Pode fazer alterações" já nascem ligados, inclusive no
   teste de 7 dias. O "Começar" só fecha a apresentação.
3. **O limite (Q-AB-3):** 20 perguntas por dia no Essencial e no teste; 60 no Gestão e no Enterprise, como hoje.
4. **O "Desfazer" (Q-AB-4):** vale por 24 horas, no painel e no WhatsApp.
5. **O nome no balão (Q-AB-5):** no celular, só o desenho; do iPad em diante, com o nome.
6. **A Central (Q-AB-6):** sem exemplos na conversa vazia; os exemplos são só das clínicas.
7. **O Essencial (Q-AB-7):** libera só o assistente no painel. O assistente pelo WhatsApp e o resumo do dia continuam
   nos planos acima; o teste de 7 dias segue com o que tem hoje (tudo do Gestão).
8. **Os exemplos trocados (Q-AB-8):** as 4 frases da seção 2 (1, 5, 6 e 10) estão confirmadas.

## Fontes

| Fonte | Endereço | Data |
| --- | --- | --- |
| Material Design 1, "Buttons: Floating Action Button" | https://m1.material.io/components/buttons-floating-action-button.html | vista em 10/12/2026 |
| Material Design 2 (iOS), "Floating action button" | https://m2.material.io/develop/ios/components/fabs | vista em 10/12/2026 |
| Microsoft Fluent 2, "Button" (Android) | https://fluent2.microsoft.design/components/android/core/button/usage | vista em 10/12/2026 |
| P. Millais, "Collapsible Extended Floating Action Buttons with a LazyColumn in Jetpack Compose" (Medium) | https://medium.com/@patrickmillais/collapsible-extended-floating-action-buttons-with-a-lazycolumn-in-jetpack-compose-a5909fada6a1 | [sem data], visto em 10/12/2026 |
| Intercom, "Messenger FAQs" (fornecedor) | https://www.intercom.com/help/en/articles/6612597-messenger-faqs | atualizada em 2026, vista em 10/12/2026 |
| Intercom Community, "Intercom Messenger overlapping mobile action buttons on iOS Safari" | https://community.intercom.com/messenger-8/intercom-messenger-overlapping-mobile-action-buttons-on-ios-safari-15898 | [sem data], visto em 10/12/2026 |
| W3C, WCAG 2.2, 2.4.11 "Focus Not Obscured (Minimum)" | https://www.w3.org/TR/WCAG22/#focus-not-obscured-minimum | 12/12/2024 |
| NN/g, "Mobile Tutorials" (A. Kendrick) | https://www.nngroup.com/articles/mobile-tutorials/ | 08/03/2020 |
| NN/g, "Mobile-App Onboarding" | https://www.nngroup.com/articles/mobile-app-onboarding/ | vista em 10/12/2026 |
| Apple, Human Interface Guidelines, "Onboarding" | https://developer.apple.com/design/human-interface-guidelines/onboarding | vista em 10/12/2026 |
| Appcues, "Build effective product tours" (fornecedor) | https://appcues.com/blog/build-effective-product-tours | [sem data], visto em 10/12/2026 |
| Chameleon, "What 550M data points say about your product tour" (fornecedor) | https://www.chameleon.io/blog/mastering-product-tours | [sem data], visto em 10/12/2026 |
| Chameleon, "Product Tour Benchmarks Report" (fornecedor) | https://www.chameleon.io/assets/chameleon-product-tour-benchmarks-report-2019.pdf | 2019 |
| A pesquisa do chat da Maria ([chat-maria.md](chat-maria.md), seção 4) | no repositório | 05/12/2026 |
