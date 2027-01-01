<!-- caminhos-antigos: começo (plano de 16/12/2026; os nomes das telas do Chatwoot e do Dokploy são os da época, DEC-208) -->
# As caixas do Chatwoot que nenhuma clínica usa: como achar e como apagar com segurança (plano, 16/12/2026)

**O que é:** o passo a passo para descobrir quais caixas (inboxes) do Chatwoot não pertencem a nenhuma clínica e, depois
do ok do Jean, tirá-las. **Para quem:** o orquestrador (roda as consultas) e o Jean (dá o ok e, se for pela tela do
Chatwoot, apaga). **Este documento só planeja: nada foi apagado, e apagar é dado de produção (precisa do ok do Jean).**

**Conferido em 31/12/2026:** só a caixa 38, criada em 07/12/2026 e sem nenhuma conversa, não é de clínica nenhuma. Ela não atrapalha e fica; se um
dia sair, é com o ok do Jean, pela tela do Chatwoot. As três perguntas do fim perderam o motivo, e o resto fica como o jeito de conferir de novo.

## 1. Como a RXSync liga a clínica à caixa dela (o código)

Três colunas de texto na linha da clínica (`cadastro`), todas só com o número da caixa no Chatwoot (conta 1):

| Coluna | O que guarda | Quem grava |
|---|---|---|
| `inbox_id_whatsapp` | a caixa do WhatsApp da clínica (a que a Evolution cria ao conectar) | o 23, no go-live ("Ligar o cliente") |
| `inbox_id` | a caixa pela qual o 10 acha a clínica quando uma conversa chega; desde a DEC-352 é sempre a do WhatsApp | o 23, no go-live |
| `inbox_id_teste` | a caixa "web widget" do teste (`teste.html`), nome "Teste Widget - <nome da clínica>" | o 23, na ação `testar` |

A `faq` também guarda `inbox_id` (o mesmo número da clínica). O 10 acha a clínica por `inbox_id` ou `inbox_id_teste`
(DEC-352). Quem **apaga** caixa hoje: o 25 (fim do teste ou cadastro parado) e o 31 (15 dias depois do cancelamento) têm
os nós "Apagar inbox WhatsApp" e "Apagar inbox de teste" (`DELETE /accounts/1/inboxes/{id}`) e depois zeram as três
colunas (`status = 'Dados apagados'`). O Jean apagou à mão a caixa do chat antigo do site em 12/12/2026 (DEC-288, DEC-358).

**De onde nascem as caixas sem dono** (hipóteses, a confirmar pela consulta da seção 2):

1. teste antigo de uma clínica que já saiu por um caminho que não passou pelo 25 nem pelo 31 (limpeza à mão do banco,
   clínicas de teste de antes da DEC-190, a exclusão imediata de lead);
2. a ação `testar` rodada de novo depois de a coluna ser zerada (reaproveita pelo nome, mas, com o nome mudado, cria
   outra caixa);
3. caixa da Evolution de uma instância apagada na mão;
4. o que sobrou do chat antigo do site (a caixa "RXSync"; o Jean já a apagou, e a consulta confirma).

## 2. As consultas (só SELECT, só o id e dados que não identificam ninguém)

**Os dois bancos são separados** (o `rxsync` e o `chatwoot`, no Compose dele; `docs/inventario.md`): não dá para cruzar
numa consulta só. Primeiro a lista do que a RXSync usa, depois a lista do Chatwoot, e a diferença sai comparando.

**A. As caixas em uso (banco `rxsync`).** O orquestrador roda pela "Consultar o banco" do conector de leitura (workflow 07).
No terminal do Postgres (se for pelo Jean), primeiro o login:

```
psql -U "$POSTGRES_USER" -d rxsync
```

```sql
-- Todo número de caixa que alguma linha da RXSync cita (inclui clínica em carência, cancelada e interna).
SELECT DISTINCT i::int AS caixa
FROM (
  SELECT unnest(ARRAY[inbox_id, inbox_id_whatsapp, inbox_id_teste]) AS i FROM cadastro
  UNION ALL
  SELECT inbox_id FROM faq
) t
WHERE i ~ '^[0-9]+$'
ORDER BY caixa;
```

Conferência de sanidade (deve voltar 0 linhas: caixa na `faq` que nenhuma clínica tem):

```sql
SELECT DISTINCT f.inbox_id
FROM faq f
WHERE f.inbox_id ~ '^[0-9]+$'
  AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE f.inbox_id IN (c.inbox_id, c.inbox_id_whatsapp, c.inbox_id_teste));
```

**B. As caixas do Chatwoot (banco `chatwoot`).** Só o Jean consegue (terminal do Postgres do Chatwoot no Dokploy; não há
conector). Primeiro o login:

```
psql -U "$POSTGRES_USER" -d chatwoot
```

Troque a lista pelo resultado da consulta A. Sem nome da caixa (o nome do teste leva o nome da clínica):

```sql
SELECT i.id,
       i.channel_type,
       i.created_at::date AS criada_em,
       (SELECT count(*) FROM conversations c WHERE c.inbox_id = i.id) AS conversas,
       (SELECT max(c.last_activity_at)::date FROM conversations c WHERE c.inbox_id = i.id) AS ultima_atividade
FROM inboxes i
WHERE i.account_id = 1
  AND i.id <> ALL (ARRAY[1, 2, 3]::int[])   -- trocar pela lista da consulta A
ORDER BY i.id;
```

A resposta é a lista dos candidatos: só o id, o tipo, a data e dois números. Sem nome, telefone ou texto.

**C. A mesma lista pela API do Chatwoot** (alternativa, se o terminal não servir): `GET /api/v1/accounts/1/inboxes`
devolve `id`, `name` e `channel_type`; guardar só o `id` e o tipo.

## 3. O que conferir antes de apagar qualquer uma (cada candidato)

1. **Conversas:** com `conversas = 0`, não há dado de paciente. Com conversas, apagar a caixa apaga as conversas dela
   (dado de terceiro, irreversível): só com o ok do Jean por caixa, depois de ver de que clínica era.
2. **Instância viva na Evolution:** a caixa da Evolution tem o nome da instância. Se existe instância ativa com aquele
   nome, a caixa não é órfã (a Evolution a recriaria ou daria erro). Conferir a lista de instâncias na Evolution.
3. **Clínica no meio do caminho:** a consulta A inclui todo `cadastro` com número, mesmo cancelado em carência; o que ela
   inclui é protegido. Candidato só vale se nenhuma linha o cita **hoje**, e a consulta se repete no dia de apagar.
4. **Janela de go-live:** nenhuma clínica "Em implantação" conectando agora (o 23 acha a caixa nova ao conectar); apagar
   fora desse horário e depois de conferir que não há `inicio` recente em `estado_workflows`.
5. **Idade:** nada criado nas últimas 24 horas.
6. **Snapshot do dia da Hostinger** feito antes (apagar caixa com conversa apaga dado de produção, DEC-222, ADR 0008).

## 4. Passo a passo da execução (só depois do ok do Jean)

1. O orquestrador roda a consulta A e passa a lista ao Jean; o Jean roda a B e devolve a lista de candidatos (id, tipo,
   data, conversas).
2. Divida em duas listas: **sem conversa** (conferir 2 a 5) e **com conversa** (cada uma pelo Jean, com a clínica
   identificada à parte, fora do repositório).
3. O Jean dá o ok por escrito, dizendo os ids.
4. Snapshot da Hostinger do dia.
5. Apagar **uma de cada vez**, começando pelas sem conversa, pela tela do Chatwoot (Configurações › Caixas de entrada ›
   a caixa › Excluir), como na caixa do site em 12/12/2026. Não há `DELETE` novo em workflow: a via de escrita normal é
   o git, mas esta é uma limpeza única de um serviço do próprio Jean, sem código novo.
6. Depois de cada lote de 3 a 5: repetir a consulta B (os ids saíram) e confirmar que uma conversa real de uma clínica no
   ar ainda chega ao 10 (ver a execução do 10 na Central ou mandar uma mensagem de teste pela clínica interna).
7. Registrar no PR de fechamento (sem ids de clínica): quantas caixas, quantas com conversa, a data. Atualizar o
   `docs/inventario.md` se o total de caixas estiver lá.

**Não há como desfazer** (o Chatwoot não tem lixeira): o snapshot da VPS é a única volta, e restaurar a VPS por uma
caixa só não compensa. Por isso a ordem "sem conversa primeiro" e "uma de cada vez".

## 5. O que fica para evitar que sobre de novo (proposta, não é para fazer agora)

- Uma consulta de leitura recorrente (a A e a B) na rotina do orquestrador, a cada mês, só avisando se houver candidato.
- Se a origem 1 ou 2 da seção 1 se confirmar, uma DEC para a exclusão à mão de clínica passar sempre pelo 31.

## As questões de 16/12/2026 (sem efeito desde a conferência de 31/12/2026)

- **Q-CX-1.** Posso rodar a consulta B no terminal do Postgres do Chatwoot (ou prefere que eu monte um conector de leitura
  do Chatwoot, como o do banco da RXSync)? *Sugestão:* você roda a B uma vez; conector só se isso virar rotina.
- **Q-CX-2.** Caixa com conversas de uma clínica que já saiu: apagar também (as conversas são dado da clínica que saiu) ou
  guardar até a carência da Política acabar? *Sugestão:* seguir o que o 31 faz (apagar 15 dias depois do cancelamento).
- **Q-CX-3.** Posso apagar pela tela do Chatwoot, uma de cada vez, com você ao lado? *Sugestão:* sim, como em 12/12.
