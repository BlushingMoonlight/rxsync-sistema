# O Reservio, o último pedaço da parte 2 (#220): o fluxo, sem código

**O que é:** o passo 1 do [método](metodo.md) (o fluxo das informações, sem design e sem código) para os dois itens que
faltam da parte 2 da #220 (DEC-365):

- **(a)** a agenda por médico da RXSync junto com o Reservio;
- **(b)** as perguntas antes de agendar com o Reservio, no atendimento pelo WhatsApp (o workflow 10).

**Estado:** o fluxo saiu, e o Jean aprovou as 9 sugestões da seção 5 em 13/12/2026, como estavam (**DEC-373**, a agenda
por médico com o Reservio; **DEC-374**, as perguntas antes de agendar com o Reservio e a ordem). A ordem (Q-8): primeiro
as perguntas antes de agendar, (b), que entram no código com a chave própria desligada; depois a agenda por médico, (a),
que **não espera mais a resposta do suporte do Reservio** (DEC-382, no lugar da Q-9): fica na fila até uma clínica com
vários médicos no Reservio precisar, e antes de começar confere-se a documentação da API. O servidor do (b) saiu (**DEC-375**: o 10, o 12 e o `sql/202`, com
a chave própria desligada para todas as clínicas). A tela do painel (a chave e o serviço do Reservio na pergunta) tem
o encaixe e a prancheta em [reservio-perguntas-tela.md](reservio-perguntas-tela.md), aprovados pelo Jean (Q-10 a Q-16,
**DEC-381**), e o código do painel e do 24 saiu (**DEC-383**): o item (b) está concluído.

## 1. O que a API do Reservio diz (a pesquisa)

**As fontes:**

- a documentação pública da API v2 do Reservio, no Apiary ([reservioapiv2.docs.apiary.io](https://reservioapiv2.docs.apiary.io/),
  o documento por trás em `jsapi.apiary.io/apis/reservioapiv2/blueprint`), conferida em 28/10/2026 (DEC-173) e em
  09/12/2026 (DEC-318, "atualizada em 17/07/2026"). Em 13/12/2026, o site recusou a leitura automática: o que segue é o
  que foi conferido naquelas datas e o que o 12 já usa de verdade com a clínica que tem o Reservio;
- o artigo de ajuda do Reservio sobre a API ([help.reservio.com, "API"](https://help.reservio.com/en/articles/5113849-api)):
  a API é do plano Pro, não vale no teste grátis de lá, e o acesso é pedido ao suporte do Reservio.

**Profissionais (o que o Reservio chama de "resource"):**

- a lista é `GET /businesses/{id}/resources`, com o nome (`attributes.name`); o 12 já a lê na conexão e guarda em
  `integracoes_agenda.opcoes.recursos`;
- cada profissional tem os horários de atendimento dele (`/businesses/{id}/resources/{id}?include=openingHours`);
- os horários livres são por serviço e, se quiser, por profissional:
  `GET /businesses/{id}/availability/booking-slots?filter[from]=…&filter[to]=…&filter[serviceId]=…&filter[resourceId]=…`.
  Cada horário livre vem com o profissional (`relationships.resource`), que o 12 já usa para dizer "com quem";
- o horário marcado (o "event") traz o profissional em `relationships.resource`; a RXSync guarda em
  `agendamentos.externo_recurso_id` e `externo_recurso_nome` (`sql/078`), e a consulta de um profissional não ocupa o
  horário de outro (R-07).

**Serviços:**

- a lista é `GET /businesses/{id}/services`, com o nome (`attributes.name`) e a duração (`attributes.duration`, em
  segundos); a duração da consulta é a do serviço (R-03);
- **não está no que foi conferido** uma ligação "este serviço é feito por estes profissionais": a RXSync não lê nem
  usa isso. Quem diz se o profissional faz o serviço é o `booking-slots` (sem horário livre do serviço com aquele
  profissional, ele não aparece).

**A reserva:**

- `POST /businesses/{id}/bookings`, com o horário (`event`: início, fim, `eventType: appointment`, o serviço e, se
  escolhido, o profissional em `relationships.resource`), o cliente (nome, telefone e, se ele disser, e-mail) e uma nota
  (`attributes.note`, que a RXSync manda vazia);
- **não está documentado:** se a reserva aceita mesmo o profissional pedido (é a primeira pergunta ao suporte, do
  comentário de 28/10 da #220); cancelar ou mudar uma reserva (não há); perguntas ou formulário próprio da reserva
  (não há campo para respostas, só a nota livre).

**O que isso quer dizer para os dois itens:** os profissionais do Reservio podem ser os médicos da RXSync (há lista,
horários livres por profissional e o profissional em cada horário); as perguntas antes de agendar não têm lugar no
Reservio, e as respostas são dado de saúde, que a DEC-173 já decidiu nunca mandar para lá (só a nota, vazia).

## 2. Como é hoje

- **A agenda por médico desliga com o Reservio.** A `rx_modo_medicos` (o `sql/047`) só é verdadeira sem o Reservio
  conectado. Com ele: o painel não mostra a coluna do médico nem os tipos de consulta; a assistente não pergunta o
  médico; o 13 e a API não mandam o médico; e os lembretes, a lista de espera e os resultados não separam por médico.
  O "com quem" vem só do profissional do Reservio (o nome guardado na consulta).
- **As perguntas antes de agendar ficam de fora com o Reservio.** No 10, com o Reservio ligado, o texto da
  pré-consulta (`pre_txt`) não entra nas instruções (DEC-173: "são da agenda da RXSync"), mesmo com a chave
  "Perguntas antes de agendar" ligada e perguntas cadastradas. As perguntas (`perguntas_preconsulta`) são gerais ou de
  um tipo de consulta, e o tipo de consulta é de um médico: com o Reservio, só as gerais teriam a que se prender.

## 3. (a) A agenda por médico junto com o Reservio

**Fica na fila até uma clínica com vários médicos no Reservio precisar** (DEC-382, no lugar da espera da Q-9): nada do
(a) entra no código antes disso. Antes de começar, confere-se a documentação da API do Reservio: uma conta aceita vários
profissionais (os "Staff", que a API chama de "resources") em todos os planos, e a API é do plano Pro.

**A ideia (Q-1, aprovada, DEC-373):** o médico da RXSync é um profissional do Reservio. Os horários, a duração e a vaga
continuam vindo do Reservio, na hora; o médico da RXSync dá o nome, a separação no painel, nos lembretes, na lista de
espera e nos resultados. A grade do médico e os tipos de consulta da RXSync não valem com o Reservio (o lugar deles é
o serviço e o profissional de lá).

```mermaid
flowchart TD
  A[A clínica liga a Agenda por médico<br>com o Reservio conectado] --> B[Para cada médico, escolhe<br>o profissional do Reservio]
  B -->|todos os médicos ativos ligados| C[Modo médicos com o Reservio]
  B -->|falta algum| D[Continua como hoje:<br>sem o modo médicos]
  C --> E[Paciente pelo WhatsApp: o 10 pede ao Reservio<br>os horários do serviço, do médico citado<br>ou de qualquer um]
  E --> F[Reserva no Reservio com o profissional<br>do médico] --> G[Consulta na RXSync com o medico_id<br>e o profissional de lá]
  H[O 12 lê uma reserva feita direto no Reservio] --> I[O profissional dela diz o médico<br>da consulta na RXSync]
```

**O que entra e o que sai:**

- entra: a escolha, pela clínica, de qual profissional do Reservio é cada médico; o médico que o paciente cita no
  WhatsApp, ou que a equipe escolhe na Nova consulta;
- sai: a reserva no Reservio com o profissional daquele médico; a consulta na RXSync com o `medico_id` e o profissional;
  a consulta lida do Reservio com o médico certo.

**Que dado lê e grava:**

- lê: `integracoes_agenda.opcoes.recursos` (os profissionais, já lidos na conexão), `medicos` e, na hora, o
  `booking-slots` com `filter[resourceId]`;
- grava: o profissional de cada médico (uma coluna nova em `medicos`, num `sql/` novo, vazia para todos);
  `agendamentos.medico_id` junto com o `externo_recurso_id` que já é gravado, também nas consultas que o 12 lê do
  Reservio.

**O que muda para a clínica:** com a ligação feita, o painel volta a separar por médico (a coluna, o filtro, a
lista de espera e os resultados), e a Nova consulta pergunta o médico antes do horário. A grade e os tipos do médico na
RXSync ficam escondidos com o Reservio, com uma frase dizendo que valem os do Reservio. Sem a ligação, nada muda.

**O que muda para o paciente:** quase nada. Como hoje (DEC-173, item 4), a assistente oferece o primeiro horário livre
de qualquer profissional e diz com quem é; só filtra se o paciente citar um nome. O lembrete passa a dizer o nome do
médico como está na RXSync.

**Os riscos para a clínica que já usa:**

1. **A `rx_modo_medicos` muda o 10, o 11, o 13, o 24 e a API ao mesmo tempo.** Hoje ela é falsa para a clínica com
   o Reservio; se passar a ser verdadeira, as instruções da assistente, os lembretes e o painel mudam de uma vez.
   Proteção: só fica verdadeira com a chave "Agenda por médico" ligada **e** todo médico ativo com o profissional
   escolhido; entra desligada e só liga pela clínica (ou pelo Jean).
2. **A consulta antiga sem médico.** As consultas de antes ficam sem `medico_id`; no painel, apareceriam "sem médico".
   Proteção: preencher pelo `externo_recurso_id` que elas já têm, num `sql/` que só preenche o vazio.
3. **Duas regras de ocupação.** Hoje a ocupação com o Reservio é pelo profissional de lá (R-07); no modo médicos é pelo
   `medico_id`. As duas têm de dar o mesmo resultado; a regra fica a do profissional do Reservio, e o médico só
   acompanha.
4. **O profissional na reserva não está confirmado pela documentação.** Se o Reservio ignorar o profissional pedido,
   a reserva sai com outro, e a RXSync gravaria o médico errado. Proteção: gravar o médico pelo profissional que a
   resposta do Reservio devolve (não pelo pedido), e a documentação da API conferida antes de começar (DEC-382).
5. **A grade da RXSync escondida.** Quem tinha a agenda por médico antes de conectar o Reservio tem grade e tipos por
   médico guardados; eles ficam guardados e voltam a valer se o Reservio for desligado.

## 4. (b) As perguntas antes de agendar com o Reservio, pelo WhatsApp (o 10)

**A ideia (Q-5, aprovada, DEC-374):** as perguntas continuam na RXSync (o painel de sempre, em
Agenda › Ajustes da agenda › Perguntas antes de agendar), e as respostas também; nada vai ao Reservio. Com o Reservio,
a pergunta é geral ou de um **serviço do Reservio** (no lugar do tipo de consulta). A ordem segue a de hoje: o
horário escolhido, as perguntas, a reserva no Reservio e só então a consulta e as respostas na RXSync.

```mermaid
flowchart TD
  A[Paciente quer marcar] --> B[A assistente entende o serviço do Reservio<br>e oferece os horários livres de lá]
  B --> C[Paciente escolhe o horário]
  C --> D{Há perguntas gerais<br>ou do serviço?}
  D -->|não| F
  D -->|sim| E[A assistente faz as perguntas, uma ou duas por vez;<br>as obrigatórias precisam de resposta]
  E --> F[Reserva no Reservio<br>sem as respostas; a nota vai vazia]
  F -->|aceitou| G[Consulta confirmada na RXSync<br>e as respostas gravadas nela]
  F -->|recusou o horário| H[A assistente oferece outro horário<br>e guarda as respostas da conversa]
  H --> C
```

**O que entra e o que sai:**

- entra: as perguntas da clínica (gerais ou de um serviço do Reservio) e as respostas do paciente no WhatsApp;
- sai: a mesma reserva de hoje no Reservio (nada de novo vai para lá); a consulta na RXSync com as respostas, que
  aparecem para a equipe como hoje na agenda sem o Reservio.

**Que dado lê e grava:**

- lê: `perguntas_preconsulta` (as ativas, gerais ou do serviço escolhido), o `func_preconsulta` e o recurso do plano;
- grava: `respostas_preconsulta`, ligada à consulta (`agendamento_id`), só depois de a reserva sair no Reservio; para a
  pergunta de um serviço, uma coluna nova em `perguntas_preconsulta` com o código do serviço do Reservio (num `sql/`
  novo, vazia para todas).

**O que muda para a clínica:** com a chave ligada, a pré-consulta passa a valer também com o Reservio, e o cadastro da
pergunta oferece os serviços do Reservio no lugar dos tipos. As respostas aparecem na consulta, como hoje.

**O que muda para o paciente:** depois de escolher o horário, responde às perguntas antes de a consulta ser marcada,
como já acontece nas clínicas sem o Reservio. A conversa fica um pouco mais longa.

**Os riscos para a clínica que já usa:**

1. **Perguntas que já estão lá e voltariam a valer sozinhas.** Se a clínica tem a chave "Perguntas antes de agendar"
   ligada e perguntas cadastradas (hoje ignoradas por causa do Reservio), elas passariam a ser feitas no dia do Merge,
   sem ninguém da clínica saber. Proteção: uma chave própria para o Reservio (ou desligar a chave na clínica antes), e a
   clínica avisada.
2. **O horário que se perde durante as perguntas.** Entre a escolha e a reserva, outra pessoa pode marcar o mesmo
   horário direto no Reservio. Hoje a recusa já volta com os horários livres; as respostas ficam na conversa e não se
   pergunta de novo.
3. **O 10 é o atendimento de verdade da clínica.** A mudança tem de deixar as instruções idênticas às de hoje enquanto
   a pré-consulta com o Reservio estiver desligada. Os cenários `_montar_desligada` conferem isso por trechos (a
   PRÉ-CONSULTA não aparece e os trechos de sempre do Reservio, sim), não o prompt inteiro; o revisor do #490 comparou
   as instruções e as ferramentas da chave desligada com as de antes em 960 combinações, e saíram idênticas.
4. **Dado de saúde.** As respostas nunca vão ao Reservio (nem na nota); ficam só na RXSync, com o prazo de guarda da
   pré-consulta (ainda a decidir, desde o `sql/017`).
5. **Perguntas presas a um tipo de consulta.** Com o Reservio, os tipos não existem; a pergunta presa a um tipo não é
   feita (só as gerais e as do serviço).

## 5. As questões, respondidas pelo Jean

O Jean aceitou as 9 sugestões como estavam, em 13/12/2026. Respondidas: Q-1, Q-2, Q-3, Q-4 e Q-9 → DEC-373; Q-5, Q-6,
Q-7 e Q-8 → DEC-374. O texto de cada uma, com a sugestão que valeu:

1. **Q-1. O médico da RXSync é um profissional do Reservio?** Sugestão: sim, a clínica escolhe, para cada médico, o
   profissional de lá; os horários, a duração e a vaga continuam vindo do Reservio, e o médico dá o nome e a separação
   no painel, nos lembretes, na lista de espera e nos resultados.
2. **Q-2. A grade e os tipos do médico na RXSync, com o Reservio.** Sugestão: escondidos e guardados (valem os do
   Reservio), com uma frase dizendo isso; voltam se o Reservio for desligado.
3. **Q-3. Quando o modo médicos liga para a clínica que já usa o Reservio.** Sugestão: nunca sozinho; só com a chave
   "Agenda por médico" ligada pela clínica e todo médico ativo com o profissional escolhido. Sem isso, tudo como hoje.
4. **Q-4. As consultas antigas sem médico.** Sugestão: preencher o médico pelo profissional que elas já têm, só onde
   estiver vazio, no mesmo PR que liga.
5. **Q-5. As perguntas antes de agendar com o Reservio.** Sugestão: sim, na RXSync, com as respostas só na RXSync
   (nunca no Reservio), feitas depois da escolha do horário e antes da reserva, como sem o Reservio.
6. **Q-6. A pergunta presa a um serviço do Reservio.** Sugestão: sim, no lugar do tipo de consulta (a pergunta é geral
   ou de um serviço de lá).
7. **Q-7. A clínica que já tem perguntas cadastradas e a chave ligada.** Sugestão: uma chave própria, "Perguntas antes
   de agendar também com o Reservio", que entra desligada; a clínica liga quando quiser. Assim, nada muda no dia do
   Merge.
8. **Q-8. A ordem dos dois.** Sugestão: primeiro as perguntas (b): é menor, não mexe na `rx_modo_medicos` e só muda o
   10 com a chave ligada. Depois a agenda por médico (a), que mexe em mais lugares.
9. **Q-9. A pergunta ao suporte do Reservio antes do (a).** Sugestão: perguntar antes de ligar o (a) se a reserva
   aceita o profissional pedido (`relationships.resource`) e se um serviço tem a lista dos profissionais que o fazem;
   até a resposta, a RXSync grava o médico pelo profissional que o Reservio devolve. *Depois:* a espera pela resposta
   saiu (DEC-382); o (a) fica na fila até uma clínica precisar, com a documentação da API conferida antes.

## 6. Depois do ok

- **(b), as perguntas:** o servidor (o 10, o 24 e um `sql/` novo) entra num PR próprio, com a chave própria desligada e
  cenários que conferem que a clínica com o Reservio e a chave desligada fica idêntica à de hoje (saiu, DEC-375). A tela
  da chave e do serviço na pergunta (o painel, no `rxsync-website`): o encaixe e a prancheta saíram
  ([reservio-perguntas-tela.md](reservio-perguntas-tela.md)), o Jean aprovou (DEC-381) e o código saiu (DEC-383).
- **(a), a agenda por médico:** na fila até uma clínica com vários médicos no Reservio precisar (DEC-382); antes de
  começar, a documentação da API conferida; depois, o encaixe, a prancheta e o código.
- A parte P da #168 (o roteiro com a conta de teste do Reservio) ganha um passo para cada item.
