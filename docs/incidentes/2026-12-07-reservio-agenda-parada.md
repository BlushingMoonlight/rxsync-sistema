# 07/12/2026 · A agenda do Reservio parada: lembretes de consultas que já não existiam (CLI-904)

Para o Jean e para quem mexe no workflow 12: o que aconteceu na clínica CLI-904, por que aconteceu, o que mudou e como
saber que não volta. Decisão: [DEC-311](../decisoes.md#dec-311). Sem dado de paciente: só contagens e códigos.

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
| O que entra (consulta nova no Reservio) | lida pela data de atualização, que podia vir vazia | lida pela data de criação (a ordem da documentação); reserva sem horário não deixa o marco andar e é lida de novo |
| O que sai (cancelada ou remarcada no Reservio) | só se a data de atualização da reserva mudasse | **conferência reserva por reserva**: a cada rodada, até 25 consultas, as das próximas 48 horas de 10 em 10 minutos e as outras (até 60 dias) de 6 em 6 horas. Cancelada ou apagada sai da agenda; remarcada muda de horário, com os lembretes recomeçando |
| Antes do lembrete | mandava pela agenda da RXSync | o 11 pede ao 12 a conferência daquela consulta na hora; só manda se a reserva estiver lá, no mesmo horário |
| Reservio fora do ar | — | não manda; a clínica vê "Confira no Reservio (o lembrete não saiu)" em "Precisa de você" e no WhatsApp de alertas; a tarefa sai sozinha quando a conferência der certo |
| Pesquisa depois da consulta | saía para qualquer consulta "confirmada" | só sai para consulta do Reservio conferida perto do horário |

Duas travas, porque a leitura de uma reserva pelo código (`GET /bookings/{id}`) é o link da própria reserva na API, mas
não tem página na documentação:

- **Nada é cancelado por "não encontrada" até a leitura pelo código ter dado certo pelo menos uma vez** naquela conexão
  (`integracoes_agenda.reserva_individual_ok`). Até lá, "não encontrada" vale como "o Reservio não respondeu": o
  lembrete não sai e a clínica confere.
- **Se 5 ou mais reservas "somem" de uma vez** (mais da metade das conferidas), é o Reservio, não a agenda: nada é
  cancelado, e a RXSync é avisada.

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
| Apagada no Reservio | a consulta sai (com a leitura pelo código provada) | `12_rsv_conf_sumiu`, `12_rsv_lembrete_sumiu` |
| Apagada, sem a prova | nada é cancelado; a clínica confere | `12_rsv_conf_sumiu_sem_prova`, `12_rsv_lembrete_sem_prova` |
| Muitas somem de uma vez | nada é cancelado; a RXSync é avisada | `12_rsv_conf_muitas_somem` |
| Nova no Reservio | entra na agenda, já conferida | `12_rsv_sync_nova` |
| Reserva sem horário | não se perde; lida de novo | `12_rsv_sync_reserva_sem_horario` |
| Conferida e mandada | o lembrete sai | `12_rsv_conf_ok`, `12_rsv_lembrete_conferido_manda`, `11_lembrete_reservio_conferido` |
| Conferida e sumiu | o lembrete não sai | `11_lembrete_reservio_nao_confere` |
| Reservio fora do ar | não manda; tarefa "conferir"; sai sozinha depois | `12_rsv_conf_fora_do_ar`, `12_rsv_lembrete_fora_do_ar`, `12_rsv_lembrete_tarefa_sai` |
| O 12 com erro | o lembrete não sai | `11_lembrete_reservio_12_falhou` |
| Consulta ainda sem reserva | o lembrete espera | `12_rsv_lembrete_sem_reserva` |
| Fim da conferência geral | o aviso só com os números | `12_rsv_conf_relatorio`, `12_reservio_conferir_teste.sql` |

A parte "com conta real" fecha com a primeira conferência geral da CLI-904 depois do Merge: o aviso dela mostra se a
leitura pelo código funcionou no Reservio de verdade ("a leitura de uma reserva pelo código ainda não deu certo" só
aparece se não funcionou) e quantas consultas foram conferidas.

## Os PRs e a ordem do Merge

1. `rxsync`: o painel mostra a tarefa nova "Confira no Reservio (o lembrete não saiu)" (sem ele, a tarefa apareceria com
   o código cru).
2. `rxsync-sistema`: o `sql/158`, os workflows 11 e 12, os cenários, o mapa e este registro.

## Recado para a clínica

> Dra. Regina, encontramos o problema: quando a equipe cancelava ou remarcava no Reservio, a RXSync nem sempre ficava
> sabendo, e as consultas novas de lá podiam não aparecer. Por isso saíram lembretes de consultas que já não existiam. Já
> corrigimos: a RXSync agora confere cada consulta no Reservio, e confere de novo na hora, antes de mandar qualquer
> lembrete. Se não conseguir confirmar, ela não manda e avisa vocês no painel. Também conferimos a agenda inteira de
> novo. Pode religar os lembretes quando quiser. Pedimos desculpas pelo transtorno.
