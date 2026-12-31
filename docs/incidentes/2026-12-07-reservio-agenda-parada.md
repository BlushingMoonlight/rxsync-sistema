# 07/12/2026 · A agenda do Reservio parada: lembretes de consultas que já não existiam (CLI-904)

Para o Jean e para quem mexe no workflow 12: o que aconteceu na clínica CLI-904, por que aconteceu, o que mudou e como
saber que não volta. Decisões: [DEC-311](../decisoes.md#dec-311) (o que sai e o lembrete) e
[DEC-312](../decisoes.md#dec-312) (o que entra, depois que o incidente continuou em 08/12) e
[DEC-313](../decisoes.md#dec-313) (o que a revisão independente de 08/12 achou nos dois consertos) e
[DEC-318](../decisoes.md#dec-318) (a contagem "diferente" de 09/12) e
[DEC-320](../decisoes.md#dec-320) (os riscos menores da cancelada que a equipe excluiu). Sem dado de paciente:
só contagens e códigos.

## O que a clínica viu

- Em Hoje, "Consultas de hoje", 3 consultas marcadas como vindas do Reservio. Duas já não existiam lá (a equipe tinha
  cancelado ou remarcado) e, mesmo assim, o lembrete pedindo a confirmação saiu para essas pessoas.
- As consultas que estavam de fato no Reservio para o dia não apareciam na RXSync.
- Em "Precisa de você", o aviso "2 consultas novas para ver".
- Os "Lembretes de consulta" da clínica foram desligados até o conserto.

## Diagnóstico (só leitura, em 07 e 08/12/2026)

**Como as mudanças chegam.** O Reservio não tem webhook (a documentação da API v2 não oferece nenhum). A RXSync lê:
o workflow 12, "A cada 2 minutos", lê as reservas de cada clínica conectada e copia para a agenda. No n8n, o 12 está
**ativo**, e a versão publicada é a mesma do repositório (atualizada em 05/12/2026).

**Quando rodou por último: não dá para saber.** O 12 não guarda execução nenhuma, nem as de sucesso nem as de erro
(`saveDataSuccessExecution` e `saveDataErrorExecution` em `none`, por causa do dado de paciente, N-54). A busca de
execuções do 12 e do workflow de erro voltou vazia. Erro calado existe de um jeito: quando a leitura não termina, o 12
grava `erro` na integração e avisa a clínica, mas quando a leitura "dá certo" e simplesmente não traz a mudança, nada
avisa ninguém. Foi o caso.

**A causa, no código (conferida linha a linha).** A suspeita era "leu uma vez na conexão e nunca mais". O 12 roda, mas a
leitura dele não vê as mudanças que a equipe faz no dia a dia:

1. **A leitura dependia da data de atualização da reserva** (`sort=-updatedAt`) e parava na primeira reserva mais velha
   que a última rodada. Essa ordem não está na documentação do Reservio (que mostra só `-createdAt`), e a reserva que
   nunca foi alterada vem com a data de atualização vazia. Com as vazias no fim da lista, a leitura parava antes delas:
   **reserva nova não entrava**.
2. **Remarcar no Reservio muda o horário (o evento), não a reserva.** A data de atualização da reserva pode não mudar, e a
   leitura não via o horário novo: **a consulta ficava no horário antigo**.
3. **Reserva apagada no Reservio some da lista.** Nenhuma leitura por lista percebe o que deixou de existir: **a consulta
   ficava "confirmada" na RXSync para sempre**.
4. **Reserva lida sem o horário** (o evento não veio junto e a busca dele falhou) era pulada, mas o marco da leitura
   andava: **perdida de vez**.
5. **O lembrete (workflow 11) saía pela agenda da RXSync**, sem perguntar ao Reservio se a consulta ainda existia.

Os itens 2, 3 e 5 explicam as duas mensagens que não deviam ter saído; os itens 1 e 4, as consultas que faltavam. Qual
caminho pegou cada consulta só se vê com o banco e a conta do Reservio, e a conferência geral (abaixo) grava isso.

**O "2 consultas novas para ver"** não vem da leitura do Reservio (ela grava as consultas como já vistas): são consultas
marcadas por outro caminho e ainda não abertas no painel. Não é sinal do defeito.

**A comparação com o Reservio agora: impossível daqui.** Não há acesso ao banco de produção nem ao token do Reservio
nesta sessão, e o 12 não guarda execuções. Em vez de inventar números, o `sql/158` manda a RXSync medir sozinha, no
Merge (abaixo).

## O conserto (DEC-311)

O fluxo está no mapa, [atendimento.md, seção 12](../mapa/atendimento.md#12-integração-de-agenda-reservio), antes do código.

| Sentido | Antes | Depois |
|---|---|---|
| O que entra (consulta nova no Reservio) | lida pela data de atualização, que podia vir vazia | lida pela data de criação (a ordem da documentação); reserva sem horário não deixa o marco andar e é lida de novo, até 30 rodadas seguidas: aí o marco anda, a consulta vira a tarefa "conferir" e a RXSync é avisada |
| O que sai (cancelada ou remarcada no Reservio) | só se a data de atualização da reserva mudasse | **conferência reserva por reserva**: a cada rodada, até 25 consultas, as das próximas 48 horas de 10 em 10 minutos e as outras (até 60 dias) de 6 em 6 horas. Cancelada sai da agenda; remarcada muda de horário, com os lembretes recomeçando; apagada (não encontrada) só sai na segunda vez, abaixo. Se o Reservio não responde a uma, a rodada para ali e tenta na próxima |
| Antes do lembrete | mandava pela agenda da RXSync | só manda o lembrete de consulta que o Reservio confirmou há menos de 15 minutos, no mesmo horário. A que não foi conferida vai, num ramo à parte do 11, para a conferência do 12 (até 20 por rodada; espera o Reservio até 5 segundos); se o Reservio confirmar, o lembrete sai na rodada seguinte do 11 (de 10 em 10 minutos). Esse caminho **nunca cancela** nada |
| Reservio fora do ar, consulta sem reserva, reserva não encontrada antes do lembrete ou o 12 com erro | — | não manda; a partir da segunda falha seguida da clínica, ou com o lembrete para se perder (menos de 30 minutos, também o que passou do teto de 20), a clínica vê "Confira no Reservio (o lembrete não saiu)" em "Precisa de você" e no WhatsApp de alertas; a tarefa sai sozinha quando a conferência der certo. Depois de uma falha, o 12 não chama mais o Reservio para aquela clínica por 3 minutos, e as outras clínicas não esperam |
| Duas rodadas do 11 ao mesmo tempo | podiam mandar o mesmo lembrete duas vezes | uma rodada por vez: a primeira reserva a vez por 8 minutos (`rx_rodada_reservar`); a outra não lê nenhuma clínica |
| Pesquisa depois da consulta | saía para qualquer consulta "confirmada" | com o Reservio ligado, só sai para consulta do Reservio conferida perto do horário; desligado, como antes |

Três travas, porque a leitura de uma reserva pelo código (`GET /bookings/{id}`) é o link da própria reserva na API, mas
não tem página na documentação:

- **Nada é cancelado por "não encontrada" até a leitura pelo código ter dado certo pelo menos uma vez** naquela conexão
  (`integracoes_agenda.reserva_individual_ok`, que volta a zero quando a clínica conecta outro negócio ou outro token).
  Até lá, "não encontrada" vale como "o Reservio não respondeu": o lembrete não sai e a clínica confere.
- **Não encontrada só cancela na segunda vez**, numa rodada do 12 pelo menos 10 minutos depois da primeira
  (`agendamentos.externo_sumiu_confirmar_em`), e só se, nessa mesma rodada, alguma reserva foi achada e menos da metade
  não foi encontrada; senão vale como "sem resposta" (uma falha geral da leitura pelo código não cancela a agenda).
  Quando a rodada só confere marcadas, vão junto até 2 reservas sem marca da clínica, como testemunhas. A reserva que
  aparece de novo tira a marca. A lista de eventos
  (`GET /events`) não entrou: o filtro por data dela também não tem página na documentação.
- **Se 5 ou mais reservas "somem" de uma vez** (mais da metade das conferidas), é o Reservio, não a agenda: a primeira
  vez espera 1 hora em vez de 10 minutos, e a RXSync é avisada, no máximo uma vez por dia por clínica. Na segunda vez,
  vale a regra acima: com reservas achadas e menos da metade sumida, saem; senão, ficam (nada fica preso: a rodada
  seguinte confere de novo).

## A agenda da CLI-904 (e a de toda clínica com o Reservio), corrigida no Merge

O `sql/158` (item 10) faz cada integração ativa do Reservio ler todas as reservas de novo, do começo e pela data de
criação, e conferir uma por uma toda consulta dos próximos 60 dias. Não apaga nada. O que estiver errado é corrigido
pelas regras acima, e cada correção fica em `integracao_correcoes`, só com os códigos.

**Os números: a medir depois do Merge.** Quando a conferência geral termina (em geral, poucas rodadas de 2 minutos), o
12 manda à Central › Avisos, uma vez por clínica:

- **sobravam** na RXSync (a reserva não existe mais no Reservio);
- **canceladas** no Reservio e ainda marcadas na RXSync;
- **horário diferente** do Reservio (remarcadas lá);
- **faltavam** na RXSync (no Reservio, de hoje em diante);
- **conferidas sem mudança**.

"Erradas" = canceladas + horário diferente; "sobravam" e "faltavam" são as linhas de mesmo nome. Se em 6 horas a
conferência não terminar (o Reservio fora, ou a leitura pelo código não funcionar lá), o aviso sai assim mesmo, dizendo
quantas faltaram conferir e por quê. Esse aviso da CLI-904 é o número deste incidente; ele entra aqui, num PR de
fechamento, depois do Merge.

## Outras clínicas

Pelo código e pelo que dá para ler daqui (sem o banco), não há como saber quantas clínicas têm o Reservio conectado. O
defeito é do workflow 12, não da conta da CLI-904: **toda clínica conectada tinha o mesmo risco**. Por isso a
conferência geral do `sql/158` vale para todas, e cada uma gera o seu aviso com os números na Central. Clínica sem o
Reservio não muda nada (o lembrete vai direto, como antes; cenário `11_lembrete_sem_reservio_direto`).

## O R-14 da #220, fechado por este caso

O R-14 era "nunca testado com conta real: ler, enviar, conferir e cancelar nunca rodaram contra o Reservio de verdade".
O caso da CLI-904 é esse teste, nos dois sentidos, e cada situação dele virou um cenário com dados inventados:

| Situação | O que sai e o que entra | Cenário |
|---|---|---|
| Cancelada no Reservio | a consulta sai da agenda | `12_rsv_conf_cancelado`, `12_rsv_lembrete_cancelada` |
| Remarcada no Reservio | a consulta muda de horário, os lembretes recomeçam | `12_rsv_conf_remarcado`, `12_rsv_lembrete_mudou` |
| Apagada no Reservio | a primeira vez só marca; a consulta sai na segunda, 10 minutos depois; a que volta tira a marca | `12_rsv_conf_sumiu_primeira`, `12_rsv_conf_sumiu_espera`, `12_rsv_conf_sumiu`, `12_rsv_conf_sumiu_voltou`, `12_reservio_conferir_teste.sql` |
| Não encontrada antes do lembrete | nunca cancela; o lembrete não sai e vira a tarefa "conferir" | `12_rsv_lembrete_404_nao_cancela` |
| Apagada, sem a prova | nada é cancelado; a clínica confere | `12_rsv_conf_sumiu_sem_prova`, `12_rsv_lembrete_sem_prova` |
| Muitas somem de uma vez | nada é cancelado na primeira vez; um aviso por dia | `12_rsv_conf_muitas_somem`, `12_rsv_conf_muitas_aviso_ja_dado` |
| Segunda vez: todas somem, ou metade ou mais | nada é cancelado (vale como "sem resposta") | `12_rsv_conf_muitas_segunda`, `12_rsv_conf_segunda_metade_somem` |
| Segunda vez: uma no meio de achadas | só ela sai; se a rodada só tinha a marcada, vão junto 2 testemunhas | `12_rsv_conf_segunda_uma_entre_achadas`, `12_rsv_conf_sumiu`, `12_reservio_conferir_teste.sql` |
| Outro negócio ou outro token | a prova da leitura pelo código volta a zero | `12_rsv_painel_conectar_outro_negocio_zera_prova`, `12_rsv_painel_conectar_outro_token_zera_prova`, `12_rsv_painel_conectar_mesmo_mantem_prova` |
| Nova no Reservio | entra na agenda, já conferida | `12_rsv_sync_nova` |
| Reserva sem horário | não se perde; lida de novo; depois de 30 rodadas, o marco anda e vira tarefa | `12_rsv_sync_reserva_sem_horario`, `12_rsv_sync_marco_30_rodadas` |
| Conferida e mandada | o lembrete sai | `12_rsv_conf_ok`, `12_rsv_lembrete_conferido_manda`, `11_lembrete_reservio_conferido` |
| Sem conferência recente | o 11 pede ao 12 num ramo à parte; nada sai nesta rodada; até 20 por rodada; tarefa só para o lembrete que se perde em menos de 30 minutos, também os que passaram do teto | `11_lembrete_reservio_nao_confere`, `11_lembrete_reservio_marcada_sumiu`, `11_lembrete_reservio_teto_20`, `11_lembrete_reservio_teto_20_perto` |
| Reservio fora do ar | não manda; tarefa "conferir" na segunda falha seguida da clínica (ou com o lembrete para se perder); a rodada para na primeira falha; 3 minutos sem chamar o Reservio para a clínica; sai sozinha depois | `12_rsv_conf_fora_do_ar`, `12_rsv_conf_para_no_sem_resposta`, `12_rsv_lembrete_primeira_falha_sem_tarefa`, `12_rsv_lembrete_primeira_falha_perto`, `12_rsv_lembrete_fora_do_ar`, `12_rsv_lembrete_parado`, `12_rsv_lembrete_parado_segunda_falha`, `12_rsv_lembrete_tarefa_sai` |
| O 12 com erro | o lembrete não sai; tarefa "conferir" com o lembrete para se perder | `11_lembrete_reservio_12_falhou`, `11_lembrete_reservio_12_falhou_perto` |
| Consulta ainda sem reserva | o lembrete espera; tarefa "conferir" | `12_rsv_lembrete_sem_reserva` |
| Duas rodadas do 11 ao mesmo tempo | a segunda não lê nenhuma clínica | `11_rodada_ja_rodando`, `11_rodada_anterior_vencida` |
| Pesquisa | com o Reservio ligado, só para consulta conferida; desligado, como antes | `11_pesquisa_reservio_sem_conferencia`, `11_pesquisa_reservio_desligado` |
| Fim da conferência geral | o aviso só com os números | `12_rsv_conf_relatorio`, `12_reservio_conferir_teste.sql` |

A parte "com conta real" fecha com a primeira conferência geral da CLI-904 depois do Merge: o aviso dela mostra se a
leitura pelo código funcionou no Reservio de verdade ("a leitura de uma reserva pelo código ainda não deu certo" só
aparece se não funcionou) e quantas consultas foram conferidas.

## Os PRs e a ordem do Merge

1. `rxsync-website`: o painel mostra a tarefa nova "Confira no Reservio (o lembrete não saiu)" (sem ele, a tarefa apareceria com
   o código cru).
2. `rxsync-sistema`: o `sql/158`, os workflows 11 e 12, os cenários, o mapa e este registro.

## O incidente continuou (08/12/2026) e o que falhou no primeiro conserto

**O que a clínica viu.** O `sql/158` e os workflows 11 e 12 entraram às 00h30 de 08/12, e a publicação deu certo. Às
8h10 a CLI-904 disse que tinha **3 consultas no Reservio para o dia e a RXSync mostrava 1** ("Consultas de hoje": uma,
"Do Reservio", às 8h30). A clínica desligou a assistente.

**O que dá para ver daqui (só leitura, em 08/12).** O 12 está ativo e publicado, mas continua sem guardar execuções
(nem a hora da última rodada nem erro calado aparecem), e não há acesso ao banco nem ao token do Reservio. Por isso
**não dá para saber daqui se o aviso da conferência geral chegou à Central**, nem medir "Reservio x RXSync" antes do
Merge deste conserto. Os números deste registro, por enquanto, são os da clínica: 3 no Reservio, 1 na RXSync.

**O que falhou no primeiro conserto (a causa, no código).** A DEC-311 consertou o que **sai** (cancelada, remarcada,
apagada) e o lembrete, mas deixou o que **entra** dependendo de uma leitura só, a da lista de reservas pela data de
criação, e o próprio `sql/158` mandou essa leitura recomeçar do zero:

1. **A releitura geral parada.** Enquanto a releitura de todas as reservas não termina, cada rodada só lê as páginas
   antigas, de onde parou; a primeira página (as reservas novas) não é lida. E cada página com uma reserva antiga cujo
   horário não existe mais segurava a releitura no mesmo lugar por 30 rodadas (1 hora), página após página. Numa agenda
   com anos de reservas, a releitura levava horas: a reserva criada depois do Merge, e a de hoje criada há muito tempo,
   esperavam. A consulta que entrou (8h30) é compatível com isso: estava nas primeiras páginas lidas.
2. **A consulta cancelada na RXSync e remarcada no Reservio ficava cancelada para sempre.** A gravação mantinha cancelada
   a consulta com a tarefa "Cancele no Reservio" mesmo com o Reservio dizendo "ativa, em outro horário"; a leitura pela
   criação não lê essa reserva de novo, e a conferência só olha as confirmadas. Foi o caminho das consultas que a equipe
   corrigiu durante o incidente.
3. **A reserva criada no meio da releitura** nunca era lida: no fim, o marco ficava no começo da última rodada. E uma
   consulta cancelada de outro lugar no mesmo horário e telefone impedia a reserva nova de entrar (ou a prendia, cancelada).
4. **Nada contava.** Sem uma contagem "Reservio hoje / RXSync hoje", só a clínica via a diferença.

**O teste que falhava.** Os cenários abaixo rodaram no código de antes (o de 00h30) e falharam; com o conserto, passam
(912 cenários, nenhuma falha):

| Cenário | No código de antes |
|---|---|
| `12_rsv_janela_releitura_presa_entra` | a releitura ficou na página 7 (`leitura_link` igual) e a consulta de hoje não entrou |
| `12_rsv_janela_cancelada_remarcada_volta` (hoje `_nao_volta`, DEC-313) | a consulta ficou `cancelado`, no horário velho, com a tarefa aberta |
| `12_rsv_sync_cancelada_remarcada_volta` (hoje `_nao_volta`, DEC-313) | a leitura trouxe o horário novo, mas a consulta ficou `cancelado` |
| `12_rsv_sync_nova_com_cancelada_no_horario` | a reserva nova foi ligada à consulta cancelada e não entrou |

**O conserto (DEC-312, `sql/159`, workflow 12).** De 10 em 10 minutos o 12 lê também a **lista de horários** do Reservio
(de 60 dias à frente até o começo de hoje, do mais longe para o mais perto) e casa cada horário com uma consulta; o que
não casa tem a reserva buscada pelo horário e trazida. A releitura geral não para mais numa reserva sem horário, e o
marco volta ao começo dela. A cancelada aqui e remarcada lá volta no horário novo, com a tarefa encerrada. A cancelada de
outro lugar não impede a nova. O fluxo está no mapa, [atendimento.md, seção 12](../mapa/atendimento.md#12-integração-de-agenda-reservio).
A documentação do Reservio não tem filtro por data na lista de horários nem na de reservas; por isso a leitura vai pela
ordem (conferida: fora de ordem, ela para e avisa) e só aceita a reserva cujo horário é o pedido.

**Como medir agora (sem dado de paciente).** Na primeira rodada depois do Merge (em até 2 minutos; a lista longa pode
levar algumas rodadas), o 12 grava em `integracoes_agenda.janela_contagem` e manda à Central › Avisos:
"🔁 Integração (CLI-904): a agenda de hoje está igual ao (ou diferente do) Reservio … Reservio hoje: N / RXSync hoje: M",
com o detalhe do que não bate. A contagem é refeita de 10 em 10 minutos; o aviso sai de novo quando fica diferente (no
máximo a cada 6 horas) e quando volta a ficar igual. Pelo banco: `SELECT cliente_id, janela_contagem FROM
integracoes_agenda WHERE plataforma = 'reservio';`.

**Os números: a medir depois do Merge.** O aviso da CLI-904 é o número deste incidente; ele entra aqui, num PR de
fechamento. Se o aviso trouxer um erro da leitura pela data, o Reservio de verdade não respeita a ordem da lista: o
conserto volta para cá antes de qualquer recado. Se trouxer "filtro ignorado" (a busca pelo horário devolveu só
reservas de outros horários), o filtro da reserva pelo horário não funciona lá: a contagem fica diferente e o recado
também espera. Os horários cuja busca voltou vazia (bloqueio, pausa) aparecem à parte, como "ocupados sem paciente",
não contam, e a contagem pede "confira com a clínica" em vez de "igual".

## A revisão independente (08/12/2026) e o que mudou (DEC-313)

Um revisor independente leu os dois consertos (#415 e #416) e rodou os 912 cenários: **"não religar ainda"**. Três
defeitos, conferidos no código, e os riscos menores:

1. **B1, o cancelamento do paciente revivia.** A consulta cancelada pelo paciente com a tarefa "conferir" aberta (o
   lembrete que não saiu) ficava fora da lista "cancelar"; a leitura pela data achava a reserva ainda ativa no Reservio
   e a gravação a voltava para "confirmado". O lembrete sairia para quem cancelou.
2. **B2, a leitura pela data travava.** Ela só rodava com a leitura pela criação dando certo; uma página com erro, ou
   um 429, parava a leitura por 1 hora.
3. **B3, a contagem não provava a agenda.** "RXSync hoje" não contava a confirmada sem a reserva do Reservio (da
   assistente que não lançou, da planilha, de antes de conectar), e o horário casava com a consulta só pelo início e
   pelo profissional. A consulta de antes de conectar recebia lembrete sem conferência.
4. **Menores:** a gravação e a conferência com listas diferentes de estado cancelado; a página sem tamanho e o teto
   de 100; nenhuma trava contra duas rodadas do 12 juntas.

**O conserto (DEC-313, `sql/160`, workflows 11 e 12).** A consulta cancelada na RXSync nunca volta a confirmada pela
sincronização: com a reserva ativa no Reservio, fica cancelada e abre a tarefa "Cancele no Reservio" (isso substitui a
volta da DEC-312: a consulta cancelada aqui e remarcada lá também fica cancelada, e a tarefa avisa a equipe). A leitura
pela data roda sempre, pula a página com erro e não para 1 hora por um 429 (avisa na terceira falha seguida). O
horário casa pelo código da reserva (`externo_evento_id`), e "RXSync hoje" conta as confirmadas sem código à parte; a
contagem só diz "igual" com tudo casado, nenhuma sem código e nenhuma página pulada. A consulta sem reserva, também a de
antes de conectar, não recebe lembrete. Os estados da reserva seguem os nomes da documentação ("accepted",
"confirmed", "rejected", "canceled"), num lugar só. Uma rodada do 12 por clínica (`rodada_em`). O fluxo está no mapa,
[atendimento.md, seção 12](../mapa/atendimento.md#12-integração-de-agenda-reservio).

**O teste que falhava.** Cada item virou cenário; todos rodaram no código de antes (o da `main` depois do #416) e
falharam, e passam com o conserto:

| Item | Cenário | No código de antes |
|---|---|---|
| B1 | `12_rsv_b1_paciente_cancelou_nao_volta` | a consulta voltou a `confirmado`, sem a tarefa "Cancele no Reservio"; a "conferir" ficou aberta |
| B1 | `12_rsv_b1_paciente_cancelou_criacao_nao_volta` | pela leitura da criação: a consulta voltou a `confirmado` |
| B2 | `12_rsv_b2_criacao_falha_janela_roda` | com a leitura pela criação em erro (500), a leitura pela data nem rodou: a consulta de hoje não entrou |
| B2 | `12_rsv_b2_pagina_com_erro_pula` | a página 2 com erro parou a leitura por 1 hora (`"erro":"HTTP 500"`); a consulta de hoje, na página 3, não entrou |
| B2 | `12_rsv_b2_429_tenta_logo` | o 429 virou erro na contagem e empurrou a leitura 1 hora |
| B3 | `12_rsv_b3_sem_codigo_conta` | uma confirmada sem código hoje e nada no Reservio: "igual", 0 / 0 |
| B3 | `12_rsv_b3_casa_pelo_codigo` | outro paciente no mesmo horário: "igual", 1 / 1, com a consulta errada |
| B3 | `11_lembrete_reservio_antes_de_conectar`, `12_rsv_lembrete_antes_de_conectar` | o lembrete da consulta de antes de conectar saiu sem conferir (o 12 respondia `antes_da_conexao`) |
| Menor | `12_rsv_estado_desconhecido_nao_entra` | a reserva com o estado "declined" (fora da documentação) entrou como confirmada |
| Menor | `12_rsv_janela_pagina_tamanho` | a leitura seguiu com páginas de 1 horário e parou com erro |
| Menor | `12_rsv_rodada_ja_rodando` | não existia a trava (`rodada_em`): a segunda rodada leria a mesma clínica |

Com o conserto: todos os cenários passam (`node scripts/rodar_testes.mjs`). Os
`12_rsv_janela_cancelada_remarcada_volta` e `12_rsv_sync_cancelada_remarcada_volta` viraram `_nao_volta` (a regra
mudou), e os cenários que usavam o estado "cancelled" passaram a "canceled", o nome da documentação.

**A segunda revisão (do conserto, antes do Merge).** Outro revisor independente leu este conserto e rodou os
cenários: ainda não podia sair, pelo item 1. Tudo entrou na DEC-313, com um cenário cada, que falhava na primeira versão
do conserto e passa agora:

| Achado | Cenário | Na primeira versão do conserto |
|---|---|---|
| 1. A cancelada sem a reserva ligada (de antes de conectar, da planilha) e a reserva ativa lá voltava como consulta nova confirmada, com lembrete | `12_rsv_b1_sem_codigo_cancelada_nao_volta` | nasceu uma consulta nova `confirmado` com a reserva; a cancelada ficou sem ela e sem tarefa |
| 2. O estado de reserva desconhecido parava a conferência da clínica inteira (ele fica sempre no começo da fila) | `12_rsv_estado_desconhecido_nao_trava` | a outra consulta não foi conferida, e a tarefa "conferir" não abriu |
| 3. A busca só pelo horário ficara para a cancelada com tarefa: outro paciente no horário liberado não entrava | `12_rsv_janela_horario_reaproveitado` | com a leitura pela criação em erro, a reserva nova não entrou |
| 5. Um link da lista que não responde prendia a leitura pela data para sempre, e o 4xx contava como falha passageira | `12_rsv_janela_pagina_4xx_recomeca`, `12_rsv_janela_terceira_falha_avisa` | o 404 virou falha passageira, e a terceira falha manteve o link |
| 8. O casamento pelo código não conferia o início | `12_rsv_janela_codigo_com_inicio_mudado` | a consulta ficou no horário velho |

Os menores, sem cenário próprio: a rodada solta só a própria marca (`rodada_marca`; antes, a gravação do "Sincronizar
agora" do painel soltava a da rodada automática); a consulta que passa a outra reserva perde o código do horário
antigo; a tarefa "Cancele no Reservio" que a equipe marca como feita sem cancelar lá volta depois de 6 horas (agora
escrito na DEC-313 e no mapa). O item 4 (as consultas que o erro antigo já voltou a confirmar) e o item 9 (o teste de
ponta a ponta) estão no critério abaixo. A reserva criada **depois** do cancelamento é uma consulta nova e entra
(`12_rsv_sync_nova_com_cancelada_no_horario`, da DEC-312, continua passando).

Uma terceira leitura do revisor, só das correções, liberou o PR e achou um caso de borda que já existia antes: duas
reservas ativas no mesmo início e telefone de uma consulta cancelada na RXSync deixavam a segunda entrar como consulta
nova confirmada (`12_rsv_b1_duas_reservas_nao_volta`, que falhava e passa). Foi corrigido, junto com a contagem do dia
(a reserva no início de uma cancelada aqui não conta como trazida) e o 4xx da página calculada depois de pular uma.

## A revisão do orquestrador (N1, 08/12/2026)

O revisor do orquestrador leu o #417 e rodou os 931 cenários: B1, B2 e B3 resolvidos, mas **mais um caminho do B1**, e o
veredito "não religar ainda". O paciente cancela e a equipe toca "Excluir" ou "Excluir todas as canceladas" no painel: a
consulta é apagada, e a tarefa "Cancele no Reservio" cai junto (`ON DELETE CASCADE`, `sql/078`). A reserva segue ativa
no Reservio, e a leitura pela data a grava como consulta nova confirmada, já conferida: o 11 manda o lembrete para quem
cancelou.

**O conserto (DEC-313, `sql/160` e workflow 12).** Antes de apagar uma consulta cancelada na RXSync (não pelo Reservio,
nem bloqueio, nem do passado), um gatilho guarda a reserva dela em `integracao_reservas_excluidas` (o código ou, sem
ele, o início e a chave do telefone, com a hora do cancelamento) e deixa a tarefa "Cancele no Reservio" aberta, sem a
consulta. O 12 não traz de volta a reserva guardada; a sem código, ele liga pelo início e telefone e abre a tarefa. A
reserva criada depois do cancelamento continua sendo consulta nova. O "Desconectar" do painel marca a clínica antes de
apagar as consultas que vieram de lá, e o gatilho não guarda nada.

| Achado | Cenário | Esperado |
|---|---|---|
| A cancelada excluída pela equipe, com a reserva ligada e ativa lá | `12_rsv_n1_excluida_nao_volta` | a reserva não volta como consulta; a tarefa "Cancele no Reservio" fica aberta |
| A cancelada sem a reserva ligada (de antes de conectar), excluída | `12_rsv_n1_excluida_sem_codigo_nao_volta` | a leitura acha a reserva pelo início e telefone, não a traz, guarda pelo código e abre a tarefa |
| A tarefa já resolvida ("Já fiz no Reservio") e depois a consulta excluída (revisão de 09/12) | `12_rsv_n1_excluida_tarefa_resolvida_nao_reabre` | nenhuma tarefa nova: o WhatsApp de alertas não recebe "Cancele no Reservio" de novo (falhava no código de antes) |
| A consulta já ligada, com uma guardada sem código no mesmo horário e telefone (revisão de 09/12) | `12_rsv_ups_ligada_sem_codigo_atualiza` | a remarcação no Reservio chega pela leitura; a guardada sem código só barra a reserva sem consulta ligada |

**A consulta desmarcada no Reservio** não recebe a confirmação que ia sair: o 11 só manda o lembrete da consulta
conferida nos últimos 15 minutos, e a conferência que acha a reserva cancelada, ou que sumiu, cancela a consulta antes
(`12_rsv_lembrete_cancelada`, `11_lembrete_reservio_marcada_sumiu`).

**Os riscos menores da mesma revisão e da de 09/12** ficaram para depois do Merge, para não atrasar o religar. Os
quatro da consulta cancelada que a equipe excluiu saíram no PR seguinte (**DEC-320**, `sql/167` e o workflow 12), cada
um com um teste que falhava no código de antes:

| Risco | O que acontecia | Teste | No código de antes |
|---|---|---|---|
| 1. A hora do cancelamento vazia | A cancelada de linha antiga (sem `alterado_em`), sem a reserva ligada, era guardada sem a hora do cancelamento; o 12 a lia como "cancelada no infinito" e prendia a reserva que o paciente marcava de novo, depois da exclusão, no mesmo horário e telefone | `12_rsv_r1_excluida_sem_hora_nova_entra` | a reserva nova ficou guardada como a antiga, com a tarefa "Cancele no Reservio"; a consulta nova não entrou (`"excl":[{"eid":"bk-nova","cancelado_em":false}]`, `"consultas":null`) |
| 2. A remarcação da excluída para mais à frente | A equipe, em vez de cancelar, remarcou a reserva no Reservio para mais à frente; a guardada saía 2 dias depois do horário antigo, e a leitura seguinte trazia a reserva de volta como consulta nova confirmada, com lembrete | `12_rsv_r2_excluida_remarcada_fica` | a guardada sumiu (`"excl":null`) e a tarefa ficou no horário antigo |
| 3. A limpeza que dependia do 12 ativo | Só o 12 limpava, e só nas clínicas que ele lê: na clínica pausada, ou com o 12 parado, a chave do telefone ficava guardada para sempre | `12_reservio_excluidas_sql167_teste.sql` | não havia limpeza fora do 12 (`rx_integracao_limpar` não existia) |
| 4. A tarefa sem o nome | A tarefa sem a consulta perdia o nome: o WhatsApp de alertas dizia só "consulta", e a equipe não sabia qual reserva cancelar | `12_rsv_r4_excluida_tarefa_com_nome` | "Cancele no Reservio: consulta, ter., 05/01, 09:00." |

O conserto: sem a hora do cancelamento, vale a da exclusão; o 12 guarda o horário novo da reserva remarcada lá (e a
tarefa mostra o horário novo), e a guardada pelo código só sai 400 dias depois da exclusão; a limpeza é do 03, todo dia,
de todas as clínicas (a guardada que ganha o código perde a chave do telefone, e a tarefa aberta sem a consulta com o
horário passado há mais de 30 dias sai como resolvida pelo sistema); a tarefa sem a consulta guarda o nome do paciente
(do painel ou do Reservio), que sai 1 dia depois de resolvida. O risco aceito da DEC-313 (a cancelada **não excluída** sem a hora do cancelamento) continua.

Os outros (a contagem que diz "igual" sem conferir o estado da reserva casada pelo código, o `alterado_por` da cancelada
que fica, a leitura que atravessa a meia-noite, a rodada lenta e a trava de 10 minutos, o 4xx depois de pular uma página,
as buscas dos outros dias pelos horários mais próximos e os estados fora da lista na primeira contagem) não fazem uma
consulta cancelada voltar e seguem para os PRs seguintes.

## A contagem de 09/12/2026: "diferente" (DEC-318)

**Os números.** Às 11h17 de 09/12, já com o #417 no ar, o Jean rodou as consultas do critério abaixo: `status` ok, sem
erro, `reserva_individual_ok` true, `janela_falhas` 0, `sem_reserva_48h` 0, `sem_conferir_48h` 0, nenhuma tarefa
aberta, nenhuma cancelada sem a hora do cancelamento e nenhum paciente com confirmação de consulta que não existia (de
07 a 10/12). Mas a contagem (11h14) deu **"diferente": Reservio hoje 5, RXSync hoje 4**; 3 casadas, 1 só na RXSync e 2
horários com "filtro ignorado", nada trazido, adiado, pulado ou sem código. A conta fecha: 5 = 3 casadas + 2 com filtro
ignorado; 4 = 3 casadas + 1 sobrando.

**A causa, no código e na documentação do Reservio.**

1. **O filtro por horário não funciona no Reservio de verdade.** Os 2 horários sem casamento foram buscados por
   `bookings?filter[booking.event.id]=` e por `filter[event.id]=`, e as duas buscas trouxeram só reservas de outros
   horários: o Reservio ignora o filtro e devolve a lista geral. A documentação pública da API v2 (atualizada em
   17/07/2026) cita `filter[booking.event.id]=10` só como exemplo da sintaxe, sem dizer em que lista ele vale; a lista de
   horários não traz as reservas, e a de reservas não documenta filtro nenhum. Do horário não há caminho documentado
   até a reserva; da reserva até o horário, sim (o `event` da reserva).
2. **A consulta de hoje cedo ficou sem o código do horário.** O código do horário (`externo_evento_id`) nasceu no
   `sql/160`, aplicado no Merge do #417 (10h42). Quem o grava é a leitura pela criação (só as reservas novas) e a
   conferência, que só olha as consultas de 2 horas atrás em diante. A confirmada de hoje que já tinha passado dessa
   janela no Merge (antes de umas 8h40) nunca ganhou o código: o horário dela não casa, a busca pelo filtro não acha a
   reserva, e ela conta duas vezes, como "só na RXSync" (o sobrando 1) e como "filtro ignorado". **A hipótese de que a
   sobrando e um dos horários são a mesma consulta, vista dos dois lados, fica de pé pelo código**; a consulta 1 abaixo
   a confirma (a sobrando aparece com `evt` vazio, `prof` igual e o horário antes das 8h40).
3. **O outro horário com "filtro ignorado"** é um destes três, e só o banco e o Reservio dizem qual: a consulta que o
   próprio Reservio cancelou e cujo horário continua na lista (ela nunca casa pelo código, porque a cancelada lá é
   sempre buscada; com o filtro ignorado, contava em vez de sair da conta); um horário sem paciente (bloqueio, pausa);
   ou uma reserva de hoje que a RXSync não tem. Na consulta 1, uma linha `cancelado` com `externo_aviso` =
   `cancel_plataforma` é o primeiro caso. Sem ela, a clínica confere no Reservio o horário de hoje que não está na
   RXSync (o aviso da Central, depois deste conserto, diz a hora).

**O teste que falhava.** O cenário `12_rsv_janela_filtro_ignorado_conhecida` monta o caso: o filtro ignorado, a
consulta das 8h sem o código do horário e a das 10h cancelada no Reservio. No código de antes (o da `main` com o #417),
deu "diferente", 2 / 1, com 2 "filtro ignorado" e 1 "só na RXSync", o mesmo desenho da CLI-904. Com o conserto, dá
"igual", 1 / 1: a das 8h casa e ganha o código do horário, a das 10h conta como cancelada lá.

**O conserto (DEC-318, workflow 12, sem SQL novo).** O horário que não casa pelo código procura primeiro a reserva que
a RXSync já conhece (até 3: a do mesmo código do horário, ou a do mesmo início e profissional) e a lê pelo código, o
mesmo caminho da conferência, que já deu certo nesta conexão. Achada, ela segue o caminho de sempre, e a gravação
guarda o código do horário (na rodada seguinte, ela casa direto). A cancelada na RXSync continua cancelada (DEC-313).
Só sem nenhuma reserva conhecida vem a busca pelo filtro, como antes; o que sobrar continua contando, e a contagem diz a
hora de cada um, para a equipe conferir no Reservio. Os 2 horários que a CLI-904 tinha guardado como "filtro ignorado"
(por 6 horas) não seguram o caminho novo: a revisão independente pegou isso na primeira versão do conserto, e o cenário
`12_rsv_janela_filtro_ignorado_guardado` prova que, já na primeira rodada depois do Merge, a consulta da manhã casa. A
cancelada na RXSync achada pelo caminho novo fica cancelada e abre a tarefa
(`12_rsv_janela_b1_conhecida_cancelada_aqui`).

**As consultas de leitura** (só leitura, no terminal do Postgres; o resultado tem só números, códigos e horários):

```sql
-- 1) As consultas de hoje da CLI-904 (qualquer estado), com o código da reserva e o do horário. Só números e horários.
SELECT a.id, to_char(a.inicio AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') AS hora, a.status, a.criado_por, a.origem_externa,
       a.externo_id, a.externo_evento_id AS evt, to_char(a.externo_inicio AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') AS hora_reservio,
       a.externo_recurso_id AS prof, a.externo_aviso, a.externo_conferido_em, a.externo_sumiu_confirmar_em,
       a.alterado_por, a.alterado_em, a.criado_em, a.motivo_cancelamento, a.importacao_agenda_id IS NOT NULL AS planilha
  FROM agendamentos a
 WHERE a.cliente_id = 'CLI-904' AND COALESCE(a.servico, '') <> 'BLOQUEIO'
   AND ((a.inicio AT TIME ZONE 'America/Sao_Paulo')::date = (now() AT TIME ZONE 'America/Sao_Paulo')::date
     OR (a.externo_inicio AT TIME ZONE 'America/Sao_Paulo')::date = (now() AT TIME ZONE 'America/Sao_Paulo')::date)
 ORDER BY a.inicio, a.id;

-- 2) O que a leitura pela data tem da CLI-904: a contagem, os horários postos de lado (só os códigos) e o "conhecidos" de hoje.
SELECT i.janela_contagem, i.janela_em, i.janela_aviso_em, i.conectado_em, i.recurso_id FROM integracoes_agenda i WHERE i.cliente_id = 'CLI-904';
SELECT e.key AS horario_reservio, e.value->>'motivo' AS motivo, e.value->>'ate' AS ate
  FROM integracoes_agenda i, jsonb_each(COALESCE(i.janela_ignorar, '{}'::jsonb)) e WHERE i.cliente_id = 'CLI-904' ORDER BY 3;
SELECT a.id, a.externo_id AS eid, a.externo_evento_id AS evt, to_char(COALESCE(a.externo_inicio, a.inicio) AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') AS ini,
       a.externo_recurso_id AS rec, a.status AS st, a.externo_aviso AS aviso
  FROM agendamentos a JOIN integracoes_agenda i ON i.cliente_id = a.cliente_id
 WHERE a.cliente_id = 'CLI-904' AND a.externo_plataforma = i.plataforma AND a.externo_id IS NOT NULL AND COALESCE(a.servico, '') <> 'BLOQUEIO'
   AND (COALESCE(a.externo_inicio, a.inicio) AT TIME ZONE 'America/Sao_Paulo')::date = (now() AT TIME ZONE 'America/Sao_Paulo')::date
 ORDER BY COALESCE(a.externo_inicio, a.inicio), a.id;

-- 3) As consultas 14 e 18: remarcação no Reservio ou cancelada aqui que voltou?
SELECT a.id, to_char(a.inicio AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') AS hora, a.status, a.criado_por, a.origem_externa, a.externo_id,
       a.externo_evento_id AS evt, to_char(a.externo_inicio AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') AS hora_reservio, a.externo_aviso,
       a.externo_conferido_em, a.alterado_por, a.alterado_em, a.criado_em, a.motivo_cancelamento, COALESCE(a.lembretes_enviados, '') <> '' AS lembrete_marcado
  FROM agendamentos a WHERE a.cliente_id = 'CLI-904' AND a.id IN (14, 18) ORDER BY a.id;
SELECT c.agendamento_id, c.tipo, c.origem, c.em FROM integracao_correcoes c
 WHERE c.cliente_id = 'CLI-904' AND c.agendamento_id IN (14, 18) ORDER BY c.agendamento_id, c.em;
SELECT p.id, p.agendamento_id, p.tipo, p.externo_id, to_char(p.inicio AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') AS hora, p.quem,
       p.criado_em, p.avisado_em, p.resolvido_em, p.resolvido_por
  FROM integracao_pendencias p
 WHERE p.cliente_id = 'CLI-904' AND (p.agendamento_id IN (14, 18) OR p.externo_id IN (SELECT externo_id FROM agendamentos WHERE cliente_id = 'CLI-904' AND id IN (14, 18)))
 ORDER BY p.id;
```

**As consultas 14 e 18** (a consulta "voltou" do critério, 4 abaixo: id 18, 14/12, 16h30 UTC; id 14, 15/12, 12h15 UTC)
têm a correção "mudou" da leitura desde 07/12. Isso é uma remarcação feita no Reservio ou, no código entre o #416 e o
#417, a consulta cancelada aqui que voltou. A consulta 3 decide:

| O que a consulta 3 mostra | O que é | O que fazer |
|---|---|---|
| `motivo_cancelamento` preenchido, ou uma tarefa `cancelar` dela resolvida por `reservio` | cancelada na RXSync e de volta indevidamente (a volta da DEC-312, que o #417 tirou) | a clínica confirma com o paciente; se ele cancelou, a equipe cancela de novo pelo painel e no Reservio, antes de religar |
| `motivo_cancelamento` vazio, nenhuma tarefa `cancelar` e `hora_reservio` igual a `hora` | remarcação legítima no Reservio | nada; a consulta está certa |
| qualquer outra combinação | não dá para saber pelo banco | a clínica confere a consulta no Reservio e com o paciente |

A tarefa resolvida sai do banco depois de 30 dias; em 09/12, a de 07 e 08/12 ainda está lá.

**O que a clínica confere no Reservio**, com a lista da consulta 1 ao lado: as consultas de hoje, uma por uma (o horário
e o profissional), e qualquer horário de hoje no Reservio que não está na lista (o aviso da Central diz a hora): é
bloqueio, pausa, consulta cancelada que ainda aparece na agenda, ou uma consulta que a RXSync não tem?

**Religar:** só com a contagem "igual" duas vezes seguidas (pelo menos 10 minutos entre elas) e com a equipe da clínica,
junto, dizendo que o número dela no Reservio é o mesmo. É o critério abaixo, inteiro.

## Recado para a clínica

**O critério de religar** (todos os itens, não só o aviso "igual"):

1. **A contagem, duas vezes, com a clínica.** Dois avisos (ou duas leituras de `janela_contagem`) seguidos, com pelo
   menos 10 minutos entre eles, dizendo "igual", com a equipe da clínica junto (item 2), com `sem_codigo`, `paginas_puladas`, `adiadas`, `cancelar_la` e `sobrando` em 0.
2. **O número da clínica.** A equipe da clínica diz quantas consultas vê hoje no Reservio, e o número é o mesmo do
   "Reservio hoje" e do "RXSync hoje".
3. **Os próximos 2 dias, pelo banco** (só leitura, no terminal do Postgres; o resultado tem só números):

   ```sql
   SELECT i.status, i.ultimo_erro, i.reserva_individual_ok, i.janela_falhas, i.janela_contagem->>'estado' AS contagem,
          (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = i.cliente_id AND a.status = 'confirmado'
             AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND a.inicio BETWEEN now() AND now() + interval '48 hours'
             AND a.externo_id IS NULL) AS sem_reserva_48h,
          (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = i.cliente_id AND a.status = 'confirmado'
             AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND a.inicio BETWEEN now() AND now() + interval '48 hours'
             AND a.externo_id IS NOT NULL AND (a.externo_conferido_em IS NULL OR a.externo_conferido_em < now() - interval '20 minutes')) AS sem_conferir_48h,
          (SELECT count(*) FROM integracao_pendencias p WHERE p.cliente_id = i.cliente_id AND p.resolvido_em IS NULL) AS tarefas_abertas
     FROM integracoes_agenda i WHERE i.cliente_id = 'CLI-904';
   ```

   Religa com `status` = `ok`, `reserva_individual_ok` = `true`, `janela_falhas` = 0, `contagem` = `igual`,
   `sem_reserva_48h` = 0 e `sem_conferir_48h` = 0; cada tarefa aberta conferida com a clínica (ela aparece em Hoje,
   "Precisa de você").
4. **As consultas que o erro antigo já pode ter voltado a confirmar** (só leitura; o resultado tem só o número e o
   horário de cada consulta). O conserto não cancela de novo o que já voltou: a consulta cancelada que a leitura trouxe
   de volta desde o #416 (a correção "mudou" da leitura) e a consulta nova confirmada que nasceu da reserva de uma
   cancelada sem a reserva ligada:

   ```sql
   SELECT 'voltou' AS caso, a.id, a.inicio
     FROM integracao_correcoes c JOIN agendamentos a ON a.id = c.agendamento_id AND a.cliente_id = c.cliente_id
    WHERE c.cliente_id = 'CLI-904' AND c.tipo = 'mudou' AND c.origem = 'leitura' AND c.em >= '2026-12-07'
      AND a.status = 'confirmado' AND a.alterado_por = 'reservio' AND a.inicio > now()
   UNION
   SELECT 'nova_de_cancelada', a.id, a.inicio
     FROM agendamentos a
    WHERE a.cliente_id = 'CLI-904' AND a.status = 'confirmado' AND a.externo_id IS NOT NULL AND a.inicio > now()
      AND EXISTS (SELECT 1 FROM agendamentos b WHERE b.cliente_id = a.cliente_id AND b.id <> a.id AND b.status = 'cancelado'
                    AND b.externo_id IS NULL AND b.inicio = a.inicio AND rx_tel_chave(b.telefone_paciente) = rx_tel_chave(a.telefone_paciente))
    ORDER BY 3;
   ```

   Religa com a lista vazia, ou com cada consulta da lista conferida com a clínica (a lista traz também as que só
   mudaram de horário no Reservio): a que o paciente tinha cancelado é cancelada de novo pelo painel antes de religar.
   As canceladas futuras sem a hora do cancelamento (o risco aceito da DEC-313: cada uma segura também uma reserva nova
   de verdade no mesmo início e telefone, que vira a tarefa "Cancele no Reservio" para a equipe conferir); só o número:

   ```sql
   SELECT count(*) AS canceladas_sem_hora
     FROM agendamentos
    WHERE cliente_id = 'CLI-904' AND status = 'cancelado' AND alterado_em IS NULL AND inicio > now();
   ```

   E, para o Jean decidir se avisa, quantos pacientes receberam em 07/12 e 08/12 a confirmação (o lembrete) de uma
   consulta que não estava mais no Reservio (a conferência a achou cancelada lá, ou sumida); só números:

   ```sql
   SELECT count(DISTINCT rx_tel_chave(a.telefone_paciente)) AS pacientes, count(DISTINCT a.id) AS consultas
     FROM agendamentos a
     JOIN integracao_correcoes c ON c.agendamento_id = a.id AND c.cliente_id = a.cliente_id AND c.tipo IN ('sumiu', 'cancelada')
    WHERE a.cliente_id = 'CLI-904' AND COALESCE(a.lembretes_enviados, '') <> ''
      AND a.inicio >= '2026-12-07' AND a.inicio < '2026-12-11' AND c.em >= '2026-12-07';
   ```

   O número é o de pacientes cuja consulta tinha lembrete marcado e depois foi achada fora do Reservio; o lembrete
   pode ter saído antes ou depois dessa conferência (o banco guarda que saiu, não a hora). A consulta apagada antes da
   conferência não aparece.

5. **O teste de ponta a ponta, com a clínica.** No Reservio, a equipe marca uma consulta de teste para hoje e cancela
   outra de teste: em até 10 minutos, a nova aparece na RXSync e a cancelada sai. Na RXSync, uma consulta de teste
   cancelada não volta depois de 2 leituras pela data (uns 20 minutos: o `janela_em` da clínica mudou duas vezes desde
   o cancelamento), e a tarefa "Cancele no Reservio" aparece.

"Diferente", "confira com a clínica", um erro ou qualquer item acima falhando: nada de "pode religar"; a assistente e
os lembretes da clínica continuam desligados, e o conserto volta para cá.

O texto, sem termo técnico, para quando o critério estiver cumprido:

> Olá, Dra. Revisamos de novo a ligação da RXSync com o Reservio e corrigimos mais três pontos: uma consulta
> cancelada pelo paciente não volta mais para a agenda, as consultas novas do Reservio continuam aparecendo mesmo
> quando o Reservio demora a responder, e a RXSync agora confere a agenda de vocês consulta por consulta. Hoje as duas
> agendas estão iguais. Pode religar a assistente e os lembretes. A consulta que não estiver no Reservio não recebe
> lembrete e aparece para vocês conferirem em "Precisa de você". Se alguma consulta do Reservio não aparecer na RXSync
> em até 10 minutos, nos avise que olhamos na hora.

## O religar (09/12/2026): liberado, e o incidente fecha com a clínica religando

**A contagem deu "igual" duas vezes seguidas** (itens 1 e 3 do critério acima), às 14h14 e às 15h24 de 09/12/2026
(horário de Brasília), com 70 minutos entre elas (o mínimo era 10). Na consulta do item 3, tudo zerado:
`sem_reserva_48h` 0, `sem_conferir_48h` 0 e tarefas abertas 0.

**As consultas 14 e 18** (as da "voltou" do critério, item 4) têm o `motivo_cancelamento` vazio. Pela regra da tabela
da seção "A contagem de 09/12/2026", isso quer dizer que são **remarcações legítimas feitas no Reservio**, e não
consultas canceladas que voltaram: nada a cancelar de novo.

**A CLI-904 está liberada para religar.** O que falta é só o que não é do banco:

1. O Jean faz a conferência com a clínica (o número da clínica no Reservio igual ao "Reservio hoje" e ao "RXSync hoje",
   item 2, e o teste de ponta a ponta, item 5).
2. A clínica toca em "Retomar a assistente" no painel (o cartão "A assistente está pausada", DEC-317); os lembretes
   voltam junto, pela regra da própria assistente.

**O incidente fecha com o religar feito pela clínica.** Nenhum conserto novo e nenhuma DEC nova: o que mudou no
sistema está nas DEC-311, DEC-312, DEC-313, DEC-318 e DEC-320.
