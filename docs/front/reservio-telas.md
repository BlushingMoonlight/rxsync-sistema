# As telas do Reservio no padrão do painel (#223)

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos do painel de 03/12/2026 e os da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho das telas do Reservio, refeito no padrão do painel. O caminho é o do ADR 0004 do documento Padrões da
operação (bloco v9, DEC-231): o fluxo e o encaixe (este documento), depois a prancheta em HTML e, só com o ok do
Jean, o código. Este documento é para o Jean (que aprova pelas fotos) e para a sessão que vai escrever o código.

**Estado:**
- o fluxo, o encaixe e a prancheta saíram, e o Jean aprovou o desenho em 03/12/2026, sem ajustes (**DEC-248**: as
  respostas das 4 questões estão na seção 4);
- o código saiu: o painel no `rxsync-website`; o 12, o 24 e o `sql/118` aqui (o mapa e o catálogo junto). Entrou depois do fim da
  Fase 4, na ordem da fila (DEC-245), e a #223 fechou em 05/12/2026.

**Não há função nova** (a #223 pede isso): tudo o que existe continua, só que no lugar que os moldes e as regras de
disposição pedem ([`painel-novo.md`](../mapa/painel-novo.md), seção 9; o [método](metodo.md)).

**A prancheta** (saiu do repositório do site quando o código ficou pronto): `_pranchetas/reservio.html` no `rxsync-website`. A pasta começa com "_", então o GitHub Pages não a publica.
As fotos são feitas pelo `scripts/fotos/prancheta_fotos.mjs` de lá e estão em [`fotos/reservio/`](fotos/reservio/), com as
de hoje (`antes-*`) e as da proposta (`depois-r*`). As fotos de hoje foram tiradas com o servidor simulado do
`painel_reservio.mjs`; os nomes e os telefones são inventados.

## 1. O que está fora do padrão hoje

| # | Tela (foto) | O que fere | Regra |
| --- | --- | --- | --- |
| A-1 | Agenda ([antes-01](fotos/reservio/antes-01-agenda.webp)) | O botão "Ajustes da agenda" tem moldura, ao lado do título. É uso raro, e compete com "Nova consulta", a ação principal. O caminho "Agenda › Ajustes da agenda" é citado em guias, e-mails e nas respostas da assistente (#219, DEC-197). | regras 6 e 7 |
| A-2 | Reservio ([antes-04](fotos/reservio/antes-04-reservio.webp)) | **Três telas de rolagem no celular** e **mais de um assunto**: o estado da conexão, a lista do que fazer, os serviços, o profissional, os horários, dois botões de sincronizar, um cartão "Como funciona" e o desconectar. | regra 9 |
| A-3 | Reservio | Cada serviço é um cartão, e o profissional e os horários são outro cartão. São 5 cartões seguidos, dentro do bloco da página. | regra 11 |
| A-4 | Reservio | **Dois jeitos de salvar na mesma página:** a chave da integração salva na hora; os serviços, o profissional e os horários esperam o "Salvar". | regra 14 |
| A-5 | Reservio | **"Para fazer no Reservio" é o que precisa de ação**, mas está numa página de ajuste, a 4 toques de Hoje. É o tipo de coisa que o molde A põe em "Precisa de você". | molde A; regra 7 |
| A-6 | Reservio | "Sincronizar agora" e "Atualizar a lista de serviços" são dois botões para coisas raras, no meio da página. | regra 7 |
| A-7 | Reservio | O texto "feito por a equipe" estava errado; o certo é "feito pela equipe". | texto |
| A-8 | Conectar ([antes-07](fotos/reservio/antes-07-conectar-teste.webp)) | O campo "Plataforma" tem o Reservio, o iClinic, o Doctoralia, o Feegow, o Clinicorp e "Outro" (DEC-197): só o Reservio conecta; os outros mostram o atalho "Link de agendamento do seu sistema". O conectar está num cartão dentro da página, e a tabela do mapa diz que conectar o Reservio é o molde F (passos). | molde F; regra 11 |
| A-9 | Nova consulta ([antes-08](fotos/reservio/antes-08-nova-consulta-horarios.webp)) | **Dois campos de serviço:** o texto livre e o "Serviço do Reservio". **Dois jeitos de escolher o horário:** dia, hora e duração à mão, ou "Ver horários livres no Reservio". A folha precisa de rolagem. | "um jeito só" (P1); molde H |
| A-10 | Nova consulta, recusa ([antes-09](fotos/reservio/antes-09-nova-consulta-recusa.webp)) | Os horários livres aparecem entre o botão e os campos de dia e hora. Os campos continuam com o horário recusado. | molde H |
| A-11 | Consulta do Reservio ([antes-10](fotos/reservio/antes-10-consulta-do-reservio.webp)) | A tela está quase no padrão: 2 ações rápidas e o perigo no fim. Só o aviso tem 3 linhas, em destaque. | molde C |
| A-12 | "Não consegui abrir esta tela." (`rxsync` #102) | Está no padrão da seção 8 (estados da tela): um aviso de perigo, "Tentar de novo" e, pequeno, o nome do erro. **Nada a mudar.** | seção 8 |

## 2. O fluxo depois (quem, o quê, em que ordem, onde)

- **A equipe, todo dia:** abre o Hoje e vê, em "Precisa de você", "2 para fazer no Reservio". Toca e cai na Agenda com o
  filtro "Para fazer no Reservio (2)", uma opção a mais na folha do "Filtro" de hoje (como "Não pagas"). Os itens são
  tarefas, não só consultas (cancelar uma consulta, bloquear um horário, tirar a reserva antiga de uma remarcação, lançar
  uma consulta que não chegou ao Reservio), por isso a lista troca de forma enquanto o filtro está ligado. Faz no
  Reservio o que a integração não conseguiu e toca "Já fiz" em cada item. No celular, o botão do "Filtro" corta o texto
  longo, como hoje ([R3](fotos/reservio/depois-r3.webp)): o número de itens fica à vista em Hoje e na folha do "Filtro". O que voltar cancelado do Reservio sai sozinho, como hoje.
- **A equipe, quando marca:** abre "Nova consulta" e preenche nome, telefone, serviço (do Reservio) e dia. Os horários
  livres daquele serviço aparecem na hora, com o profissional. Ela toca um e salva. Se o Reservio recusar, aparece um
  aviso e os outros horários livres no mesmo lugar.
- **O dono, raramente:** em Agenda › Ajustes da agenda › Integração e planilhas › Reservio, marca os serviços, o "quando
  usar", o convênio, o profissional e os horários. Cada campo salva sozinho ao sair.
- **Ao conectar, uma vez só:** a tela tem 2 passos. No passo 1, cola o token e o ID do negócio, e "Conectar" testa o
  token. No passo 2, marca os serviços que a assistente oferece. "‹ Voltar" no passo 2 volta ao passo 1, com o token
  ainda no campo. Se o token tiver mais de um negócio, o passo 1 pede o ID (o `escolher_negocio` de hoje) antes do
  passo 2. Se houver um serviço só, ele já vem marcado e o passo 2 é só o "Concluir".
- **Os outros sistemas (iClinic, Doctoralia e os outros):** o link de agendamento deles já tem a linha "Link de
  agendamento do seu sistema" no grupo Integração e planilhas de Ajustes da agenda (desde o AF-25, DEC-277). Da tela do Reservio saem só o campo "Plataforma" e o
  atalho para essa linha.
- **Token recusado:** uma faixa no alto da página do Reservio diz o que houve e tem "Conectar de novo". A linha "N para
  fazer no Reservio" e "Desconectar do Reservio" continuam (funcionam com o token parado). Ao conectar de novo o mesmo
  negócio, os serviços marcados ficam (o `conectar` do 12 guarda os `servicos_ia`) e o profissional volta a "Todos" (ele
  zera o `recurso_id`). Por isso o passo 2 abre com os serviços guardados já marcados, e não com a lista que o `conectar`
  devolve (que vem vazia ou só com o serviço único): senão o "Concluir" apagaria o que estava salvo.

### A árvore (só as linhas que mudam)

```
Hoje
  Precisa de você
+   N para fazer no Reservio ............. abre a Agenda com o filtro "Para fazer no Reservio"
Agenda (molde B)
  "Ajustes da agenda" ..................... fica no mesmo lugar, sem moldura (DEC-248)
+ Filtro › "Para fazer no Reservio (N)" ... cada item com "Já fiz"
  Nova consulta (folha H)
-   "Serviço" (texto) e "Serviço do Reservio" → um campo só: "Serviço (do Reservio)"
-   "Ver horários livres no Reservio", hora e duração à mão → os horários livres aparecem sozinhos (DEC-248)
    (ficam: médico, tipo, observações e o link de pagamento; "Remarcar" usa a mesma folha, com "Manter" o horário já
    escolhido, para corrigir o nome, o telefone ou as observações sem mudar o horário, como hoje)
Agenda › Ajustes da agenda › Integração e planilhas › Reservio
  conectado: página E (antes: página com 5 cartões)
-   "Para fazer no Reservio" (a lista) → vai para Hoje e para a Agenda; aqui fica só a linha "N para fazer no Reservio"
-   "Salvar" → cada campo salva ao sair; a chave salva na hora
-   "Sincronizar agora" e "Atualizar a lista de serviços" → um só, "Sincronizar agora", no ⋯ (DEC-248)
-   o cartão "Como funciona" → uma frase sob o título; o resto, no ⋯
  "Plataforma" e o atalho → saem daqui; os outros sistemas já têm a linha "Link de agendamento do seu sistema"
  sem conexão: passos F (antes: um formulário dentro de um cartão)
    Passo 1 de 2: token e ID do negócio ("Conectar")
    Passo 2 de 2: os serviços que a assistente oferece ("Concluir")
```

### Os toques (no celular, a partir de Hoje)

| Tarefa | Frequência | Hoje | Depois |
| --- | --- | --- | --- |
| Resolver um item do que fazer no Reservio | toda semana | 5 (Agenda › Ajustes da agenda › Integração e planilhas › Reservio › "Já fiz") | **2** (a linha em "Precisa de você" › "Já fiz") |
| Marcar uma consulta com o Reservio, a partir da folha aberta | todo dia | serviço do Reservio, dia, "Ver horários livres", horário, Salvar | serviço, dia, horário, Salvar (**1 a menos**, e um campo a menos) |
| Mudar o "quando usar" de um serviço | raro | 4 até a página, mais o campo e "Salvar" | 3 até a página (desde o AF-25, DEC-277), mais o campo (salva sozinho ao sair) |
| Conectar | uma vez | um formulário com 3 campos (Plataforma, token, ID do negócio) e "Conectar"; depois os serviços e "Salvar" na mesma página | passo 1 (2 campos e "Conectar"), passo 2 (os serviços e "Concluir") |
| Token recusado: conectar de novo | raro | 4 até a página, mais "Conectar de novo" | 3 até a página (desde o AF-25, DEC-277), com a faixa no alto |

**Os níveis:**
- a página do Reservio ficava no 4º nível, um a mais que a regra 10 pede; desde o AF-25 (DEC-277), "Integração e
  planilhas" é um grupo com título dentro de Ajustes da agenda, e a página fica no 3º; o caminho escrito (Agenda ›
  Ajustes da agenda › Integração e planilhas › Reservio) continua valendo, com o título do grupo no meio;
- nenhuma tela nova fica mais funda;
- os 2 passos do conectar são do molde F e não contam nível (regra 10).

**O molde F, adaptado:** o molde pede "Continuar", a tela "Confira" e a de concluído. Aqui:
- o "Conectar" do passo 1 faz o papel do "Continuar", porque é ele que testa o token;
- não há "Confira": o passo 2 já mostra o que vai ser salvo, e tudo muda depois na página;
- o concluído é a própria página do Reservio, já conectada (R4).

### O que muda nos dados (para o código, depois)

- **Hoje:** com o Reservio conectado (`func_reservio`), o Hoje precisa da contagem de itens do que fazer no Reservio. Ela
  vem do `status` do workflow 12, que já devolve a lista `pendencias`.
- **O filtro da Agenda:** lista as `pendencias` do mesmo `status`, e o "Já fiz" é o `pendencia_resolver` de hoje. O
  "Já fiz" fica à mostra em cada item, sem confirmação, como o "Resolvido" dos chamados em "Precisa de você". Como o item
  resolvido não volta sozinho (o 12 cria a tarefa uma vez só, e o `pendencia_resolver` a fecha), o toque mostra a
  mensagem rápida "Feito" com "Desfazer" por alguns segundos (nível 1); o "Desfazer" pede ao código uma ação nova do 12
  (reabrir a tarefa), que entra no PR do sistema.
- **A página do Reservio:**
  - cada campo manda o `configurar` de hoje ao sair;
  - "Sincronizar agora" faz o que os dois botões fazem hoje.
- **Conectar:**
  - o passo 1 é o `conectar` de hoje, que testa o token e devolve os serviços;
  - o passo 2 é o `configurar`.
- **Nova consulta:** os horários livres vêm do `horarios` do 12 quando o serviço e o dia estão escolhidos. Sai só a hora à
  mão e o "Permitir encaixe" (DEC-248). Com o token recusado, a folha de hoje já esconde os campos do Reservio e fica
  só a hora à mão: isso continua (sem o Reservio não há horários livres). O `forcar` **fica**: no 24 ele pula a grade e a conferência de conflito da
  própria RXSync, e o horário livre do Reservio pode cair fora da grade da RXSync.
- **Os textos que citam o lugar antigo da lista:** a mensagem do 12 no WhatsApp ("Agenda › Ajustes da agenda ›
  Integração e planilhas › Reservio"), os lugares do `ia_listas.mjs` e a `caminhos_validos.json` mudam no par de PRs do
  código. Por isso o código tem um PR no `rxsync-sistema`.
- **O "Desfazer" do "Já fiz":** pede um SQL novo (uma função que reabre a tarefa, porque a
  `rx_integracao_pendencia_resolver` do sql/078 só fecha, com cuidado com o índice único das tarefas abertas) e a ação
  nova do 12 que a chama.
- **O que não muda:** nenhuma outra regra do 12 e nenhuma tabela. Com a DEC-248, a hora à mão e a consulta sem serviço saem também do 24 para a
  clínica com o Reservio, num PR do servidor.

## 3. A prancheta (rodada final: 390 e 820 px, claro e escuro)

As fotos da proposta (o "depois"). Cada tela tem 4 fotos: `depois-rN.png` (390 px, claro), `depois-rN-escuro.png`,
`depois-rN-820.png` e `depois-rN-820-escuro.png`. O estado vazio de cada tela (nada para fazer no Reservio, nenhum
serviço marcado, nenhum horário livre no dia) sai nas fotos do painel de verdade, no PR do código.

- [R1](fotos/reservio/depois-r1.webp): Agenda, com "Ajustes da agenda" sem moldura e o "Filtro" de hoje;
- [R2](fotos/reservio/depois-r2.webp): Hoje, com o que fazer no Reservio em "Precisa de você";
- [R3](fotos/reservio/depois-r3.webp): a Agenda filtrada, cada item com "Já fiz";
- [R4](fotos/reservio/depois-r4.webp): a página do Reservio, conectada (molde E). Com até 3 serviços marcados, fica em
  cerca de 2 telas no celular; com mais, os campos de cada serviço ("quando usar", convênio) ficam recolhidos sob o nome
  do serviço e abrem num toque;
- [R5](fotos/reservio/depois-r5.webp): token recusado, com a linha do que fazer e "Desconectar do Reservio";
- [R6](fotos/reservio/depois-r6.webp) e [R7](fotos/reservio/depois-r7.webp): os 2 passos do conectar;
- [R8](fotos/reservio/depois-r8.webp) e [R9](fotos/reservio/depois-r9.webp): Nova consulta, normal e com a recusa do Reservio;
- [R10](fotos/reservio/depois-r10.webp): a consulta que veio do Reservio.

**O que a prancheta não mostra:**
- a barra de baixo e o topo aparecem sem os ícones;
- é só a casca, com as mesmas regras do painel;
- os textos são os da proposta: o código usa os nomes do dicionário.

**As rodadas** (ADR 0004): a primeira rodada (390 px, claro) passou por 3 revisões independentes; o Jean aprovou sem
ajustes; a rodada final saiu em 390 e 820 px, claro e escuro. O código saiu num par de PRs: um no `rxsync-website` (o painel e as
telas) e um no `rxsync-sistema` (a mensagem do 12, a ação de reabrir do 12 e o SQL dela, o 24, os lugares da
assistente e a lista dos caminhos). O mapa (`painel-novo.md`, seções 1, 6 e 9; `atendimento.md`) e o catálogo mudaram
nesse par.

## 4. As questões, respondidas pelo Jean em 03/12/2026 (DEC-248)

- **Q-223-1 → DEC-248.** A entrada "Ajustes da agenda" segue o padrão fiel do resto do painel: o mesmo tratamento das
  outras entradas da mesma tela, sem exceção. Ela era a única com moldura no cabeçalho (ao lado do ⋯, que não tem), e a
  moldura sai ([R1](fotos/reservio/depois-r1.webp)). O lugar e o caminho "Agenda › Ajustes da agenda" não mudam.
- **Q-223-2 → DEC-248.** Sim: o que fazer no Reservio entra em Hoje ("Precisa de você") e no "Filtro" da Agenda, com
  "Já fiz" em cada item ([R2](fotos/reservio/depois-r2.webp), [R3](fotos/reservio/depois-r3.webp)).
- **Q-223-3 → DEC-248.** Sim nos dois: com o Reservio conectado, a Nova consulta só oferece os horários livres do
  Reservio (sem hora à mão nem "Permitir encaixe"), e o serviço do Reservio é obrigatório
  ([R8](fotos/reservio/depois-r8.webp)). As sugestões que iam junto também valem: sem resposta do Reservio, a consulta
  fica e vai na rodada seguinte; com o token recusado, fica só a hora à mão.
- **Q-223-4 → DEC-248.** Sim: "Sincronizar agora" (que passa a fazer também o "Atualizar a lista de serviços") e "Como
  funciona" ficam no ⋯ da página do Reservio.
