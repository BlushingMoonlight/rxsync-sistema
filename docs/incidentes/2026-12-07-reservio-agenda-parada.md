# 07/12/2026 · A agenda do Reservio parada: lembretes de consultas que já não existiam (CLI-904)

Para o Jean e para quem mexe no workflow 12: o que aconteceu na clínica CLI-904, por que aconteceu, o que mudou e como
saber que não volta. Decisões: [DEC-311](../decisoes.md#dec-311) (o que sai e o lembrete) e
[DEC-312](../decisoes.md#dec-312) (o que entra, depois que o incidente continuou em 08/12). Sem dado de paciente: só
contagens e códigos.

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

1. `rxsync`: o painel mostra a tarefa nova "Confira no Reservio (o lembrete não saiu)" (sem ele, a tarefa apareceria com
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
| `12_rsv_janela_cancelada_remarcada_volta` | a consulta ficou `cancelado`, no horário velho, com a tarefa aberta |
| `12_rsv_sync_cancelada_remarcada_volta` | a leitura trouxe o horário novo, mas a consulta ficou `cancelado` |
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

## Recado para a clínica

Só depois do aviso da contagem da CLI-904 na Central › Avisos dizendo **"igual"** ("Reservio hoje: N / RXSync hoje:
N"), ou dizendo "confira com a clínica" e a clínica confirmando que os horários "ocupados sem paciente" são bloqueios ou
pausas. "Diferente" (com "filtro ignorado" ou não) ou um erro: nada de "pode religar"; a assistente e os lembretes da
clínica continuam
desligados. O texto, sem termo técnico, para quando a contagem estiver igual:

> Olá, Dra., encontramos o motivo: quando a agenda do Reservio era relida por inteiro, as consultas marcadas depois
> (e algumas que a equipe tinha remarcado) ficavam esperando a leitura terminar. Agora a RXSync confere também, dia a
> dia, todos os horários do Reservio dos próximos 60 dias, e a agenda de hoje já está igual nos dois. Pode religar a
> assistente e os lembretes. Se alguma consulta do Reservio não aparecer na RXSync em até 10 minutos, nos avise que
> olhamos na hora.

> Encontramos o problema: quando a equipe cancelava ou remarcava no Reservio, a RXSync nem sempre ficava
> sabendo, e as consultas novas de lá podiam não aparecer. Por isso saíram lembretes de consultas que já não existiam. Já
> corrigimos: a RXSync agora confere cada consulta no Reservio, e confere de novo na hora, antes de mandar qualquer
> lembrete. Se não conseguir confirmar, ela não manda e avisa vocês no painel. Também conferimos a agenda inteira de
> novo. Pode religar os lembretes quando quiser. Pedimos desculpas pelo transtorno.
