# Redesenho do site e do painel: o fluxo e a pesquisa (02/12/2026)

<!-- caminhos-antigos: começo (documento de trabalho do redesenho: os caminhos citados são os do painel de 02/12/2026 e são conferidos no PR de cada prancheta, DEC-208) -->

**O que é:** a primeira parte do redesenho do site público e do painel da clínica, pelo caminho do ADR 0004 do documento Padrões da
operação (reescrito em 01/12/2026; bloco v9, DEC-231): **fluxograma → pesquisa de design → protótipo em HTML →
código**. Este documento junta o fluxo de hoje, atualizado, e aponta para a pesquisa
([`pesquisa-design.md`](pesquisa-design.md)). Para o Jean (que aprova) e para a sessão que vai desenhar as pranchetas.

**Estado:** o fluxo e a pesquisa saíram. **Nada de tela, código nem prancheta mudou por este documento.** As pranchetas
em HTML ficaram para depois da Fase 4 (o plano `docs/planos/2026-12-01-fase4.md`), porque a Fase 4 trocava os endereços
do n8n e do chat que as páginas usam; a Fase 4 terminou em 04/12/2026, e a prancheta do contratar saiu pelo cadastro
progressivo (`docs/front/cadastro-progressivo.md`, DEC-270). As do resto do site e do painel continuam por fazer. As perguntas da pesquisa (Q-RD-1 a Q-RD-8) foram respondidas pelo Jean em 02/12/2026 (DEC-240;
o card do CFM saiu já, DEC-241).

**As respostas do Jean** estão na DEC-240 e na DEC-241.

## 1. O caminho

1. **O fluxo, sem visual** (este documento, seção 2): quem usa, o que precisa, em que ordem, onde é o lugar natural,
   quantos toques. Ele vem do que já existe: o [método](metodo.md), o mapa do painel
   ([`painel-novo.md`](../mapa/painel-novo.md): árvore, dicionário, jornadas, as 120 ações, moldes, estados e as medidas
   de hoje) e o [mapa do site](../mapa/site.md).
2. **A pesquisa de design** ([`pesquisa-design.md`](pesquisa-design.md)): concorrentes, sistemas de design públicos,
   acessibilidade (WCAG 2.2), as regras do setor (CFM, CDC, LGPD) e as conclusões, com a fonte e a data de cada coisa.
3. **O protótipo em HTML** (depois da Fase 4): uma prancheta por seção, com todas as telas e estados lado a lado,
   ajustes em lote, capturas na medida (ADR 0004, "Como gastar pouco a cada ajuste").
4. **O código**, só com a prancheta aprovada.

**O fluxo manda (o método, passo 1).** O redesenho decide **como** mostrar, nunca **o quê**: uma tela, uma ação ou um toque
a mais ou a menos entra primeiro neste documento e no mapa, com DEC nova, no mesmo par de PRs. Nada muda calado.

## 2. O fluxo de hoje, por superfície

### 2.1 Quem usa e o que precisa

| Quem | O que precisa resolver | Onde, hoje | Com que frequência |
|---|---|---|---|
| Visitante (médico, secretária) | entender o que a assistente faz, testar, ver o preço, contratar ou pedir demonstração | site (`index.html`) | uma vez |
| Clínica nova | contratar, preencher o onboarding, conectar o WhatsApp, entrar no painel | `contratar`, `onboarding`, `conectar`, `painel/` | uma vez |
| Dono e equipe (até 3 pessoas) | ver o dia, responder o que precisa de alguém, mexer na agenda, ajustar a assistente | painel (`/painel/`) | todo dia |
| Paciente | marcar, remarcar, perguntar | WhatsApp da clínica (fora das telas) | quando precisa |
| Jean | operar o RXSync | Central (`central/`): **fora do redesenho público**, mas com os mesmos tokens e as mesmas regras do método | todo dia |

### 2.2 O site

A ordem de página de venda (a P7 de `docs/front/plano.md`), com uma chamada só (o teste grátis de 7 dias, sem cartão):
o topo (a promessa), a faixa de confiança, o teste da assistente, a calculadora, como funciona (3 passos), o que ela faz,
o painel da clínica, segurança, os planos com o preço visível, as dúvidas e a chamada final. Os depoimentos ficam
fora até haver reais (DEC-167; o molde: [depoimentos.md](depoimentos.md)). A árvore e as páginas estão no [mapa do site](../mapa/site.md).

**O lugar natural de cada coisa:** o teste da assistente fica antes do preço (a prova vem antes do pedido); o "pedir
demonstração" é a segunda saída, nunca a chamada principal; a Política e os Termos ficam no rodapé.

### 2.3 A entrada e a saída da clínica

Site → `contratar` (Quem vamos atender › Dados de faturamento › Termos) → e-mail com o comprovante → `onboarding` (6
etapas) → `conectar` (o QR do WhatsApp) → e-mail "Sua assistente está no ar" → painel (criar a senha, o código no e-mail,
o aceite dos Termos) → Hoje. A jornada inteira, com os e-mails, está no mapa do painel, seção 5, jornada 1. A saída
(cancelar e excluir) vai pelo e-mail com o link de 24 horas (`conta-excluir`), e os 15 dias de "Baixar meus dados" pelo
próprio painel (DEC-114 e DEC-131).

### 2.4 O painel

**A árvore** (mapa do painel, seções 1 e 9): a barra com **Hoje, Agenda, Pacientes e Assistente**, mais **Conta**; no
máximo 2 níveis abaixo da seção; 8 moldes (A a H); uma ação principal por tela; o perigoso no fim.

**Hoje** (molde A), nesta ordem: o estado da conta, os primeiros passos, **"precisa de você"**, as consultas de hoje e de
amanhã, e os 3 números do mês. O que precisa de ação vem antes do que é só informação.

**Os caminhos do que é de todo dia** (no celular; mapa do painel, seção 5, a tabela das tarefas): marcar uma consulta
nova, Agenda › "Nova consulta" → preencher → Salvar (várias vezes por dia); achar um paciente, Pacientes → buscar →
tocar (todo dia); abrir a consulta de hoje, direto do Hoje. Raro e longe do uso diário: pausar a assistente, o estado no
alto › Pausar › confirmar (nível 2). As 120 ações, com a frequência e o nível de confirmação de cada uma, estão no mapa
do painel, seção 6; as medidas de hoje (alvos, contraste, tamanhos), na seção 14. O redesenho **não pode piorar**
nenhum desses caminhos nem dessas medidas.

**O que é do plano:** os recursos do Gestão aparecem travados, com o selo, pelo recurso que o servidor devolve (já com as
liberações da Central); o aviso é o mesmo em todas as telas (conferido em 02/12/2026, B-06 do plano de zerar).

### 2.5 Os e-mails e o que fica fora das telas

Cerca de 30 e-mails na moldura da P12 (mapa do painel, seção 4). As mensagens ao paciente no WhatsApp ficam fora do
redesenho. Os avisos internos ficam na Central (DEC-184), e o e-mail recebido continua só com o aviso de que chegou
(DEC-230).

### 2.6 O que mudou desde o mapa (e o redesenho já leva em conta)

| O quê | Desde | O que muda no redesenho |
|---|---|---|
| O projeto do antigo cliente Enterprise e as demonstrações por link saíram | DEC-214 e DEC-221 | nada a desenhar para eles |
| A prospecção saiu (o rastreio `?ref=` da contratação também) | DEC-224 | a contratação não lê origem de campanha |
| O formulário da AVX saiu do RXSync | DEC-229 | nada no site do RXSync |
| O chat do site e o WhatsApp vão para endereços automáticos (Fase 4, trilha 1) | plano da Fase 4, 6.2 (DEC-235, no PR 3 da Fase 4) | as regras de segurança das páginas mudam; o desenho não |
| O n8n muda de endereço (Fase 4, trilha 2) | DEC-233 | todas as páginas que chamam o n8n mudam o endereço; o desenho não. **Por isso as pranchetas esperam a Fase 4** |
| A Política na v27 | plano da Fase 4, 6.2 (DEC-235, no PR 3 da Fase 4) | a página da Política só muda pelo texto jurídico, não pelo redesenho |

## 3. A pesquisa, em uma página

O detalhe, as fontes e as datas estão em [`pesquisa-design.md`](pesquisa-design.md). O resumo:

- **Manter do Âncora:** o branco predominante com a marca só no que se toca; os tokens como fonte única; alvos de 44 px
  (48 no principal); corpo de 16 px e nada abaixo de 12; a barra embaixo no celular e o trilho no iPad; "o que precisa de
  mim" antes dos números; o molde F com "‹ Voltar" e "Passo N de M"; o preço visível e a chamada única; a linguagem do
  CFM (pesquisa, 5.1).
- **Mudar ou conferir:** testar o site a 320 px (o painel já passa) e o painel no iPad em tela dividida; o foco nunca escondido atrás de barra ou aviso; a
  animação do topo do site parando sozinha; colar o código da entrada; telefone e CPF em qualquer formato; o sumário do
  contrato no fim da contratação; o "Só os necessários" dos cookies com o mesmo peso do "Aceitar"; o card do CFM com o que a
  Resolução nº 2.454/2026 diz de verdade (pesquisa, 5.2).
- **O mercado faz o contrário da regra do CFM** (resultado em porcentagem, "melhor"): é justamente o que o médico não
  pode endossar, e o que o RXSync não faz.

## 4. Os próximos passos (depois da Fase 4)

Pela ordem da pesquisa (5.4), uma prancheta por vez, cada uma com o OK do Jean antes do código:

1. tokens e componentes (o que mudou na 5.2 e nas respostas da 5.3);
2. o site, página inicial;
3. o site, contratar;
4. o painel, Hoje e a casca, a 320, 390, 507 (tela dividida), 820 e 1024 px, claro e escuro;
5. o painel, entrada;
6. o painel, Agenda, Pacientes, Assistente e Conta;
7. os e-mails.

As telas do Reservio (#223) já têm o fluxo e a primeira rodada da prancheta, à parte: [`reservio-telas.md`](reservio-telas.md).

A Central não entra no redesenho público, mas qualquer token ou componente que mudar vale para ela também.

## 5. Questões abertas para o Jean

Nenhuma. As oito da pesquisa (**Q-RD-1 a Q-RD-8**) foram respondidas em 02/12/2026 com as sugestões (DEC-240): o corpo
do site em 18 px e o painel em 16 px (`--t-corpo-site`); a tela Hoje no celular como prova principal; "segue a WCAG 2.2,
nível AA" só depois dos testes; o card do CFM já, fora do redesenho (DEC-241); depoimento de médico sem número; o
sumário do contrato e os 7 dias para desistir, respondidos pelo Jean em 07/12/2026 (DEC-302: o resumo antes de pagar e os 7 dias por escolha da RXSync); a animação do topo para depois
de uma volta. Tudo, menos o card do CFM, entra nas pranchetas depois da Fase 4.
