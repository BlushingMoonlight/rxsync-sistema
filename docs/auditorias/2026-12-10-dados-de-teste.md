# Os dados de teste no banco de produção (10/12/2026)

Para o Jean e o orquestrador: o inventário de tudo o que é de teste no banco `rxsync` de produção, pedido pelo Jean em
10/12/2026 (15h55), e a proposta do que apagar depois. **Só a lista: nada foi apagado.** O PR que apaga vem depois,
com o ok do Jean e o snapshot da Hostinger do dia (DEC-222, ADR 0008). A clínica de teste nova, que entra no lugar,
é a DEC-333 (`sql/179`).

Base: `rxsync-sistema` origin/main 66c5d47. Sem acesso ao banco: a parte 1 é o que o repositório mostra; a parte 2 é a
consulta que o orquestrador roda e devolve (só contagens e códigos de clínica de teste, nunca nome, e-mail, telefone
nem conteúdo).

## 1. O que o repositório mostra

| O quê | Onde nasce | O que é | Situação |
|---|---|---|---|
| A clínica `RX-TESTE-INTERNA` | `sql/005` | a clínica interna de teste (`interna = 'SIM'`, DEC-020): Gestão, "Em implantação", contratada, a instância `rx-teste-interna`, os tokens sorteados no banco | no banco novo, nasceu de novo pela montagem da Fase 4 (só a linha do `cadastro`, nenhuma linha antiga, DEC-233, Q-F4-6); o e-mail do cadastro é o e-mail antigo do `sql/005`, que ninguém reconhece (em 22/12/2026 o Jean confirmou que não é dele, ao contrário do que dizia o PR #16; a clínica já não existe na produção, DEC-343), e não tem dono no painel |
| A coluna `cadastro.interna` | `sql/005` | a marca de interna; os workflows 11, 13, 21, 25, 30 e 31 e as funções de leads (`sql/124`), Maria (`sql/135`), retomada (`sql/153`), Termos (`sql/142`), medição (`sql/155`) e o "Reenviar o onboarding" (`sql/152`) deixam a interna de fora | fica (é a marca que a clínica nova usa) |
| A "clínica de teste da cobrança" | `central_config.cobranca_teste_cliente` (`sql/029`) | a clínica em que as edições de plano e cobrança valem no sandbox do Asaas (DEC-185) e o plano de testes da indicação (`sql/149`); muda pela ficha da Central | o valor de hoje sai na consulta (parte 2); não muda aqui |
| O receptor de teste dos avisos | `sql/021`, `avisos_destinos`, workflow 27, `/webhook/avisos-teste` | só a clínica interna; o que chega fica em `avisos_teste_recebidos` (7 dias) | as linhas saem na consulta |
| Códigos fixos da antiga nos workflows | workflow 02 (a notificação do painel aceita `CLI-*` ou `RX-TESTE-INTERNA`), workflow 12 e `sql/078` (a conta de teste do Reservio: interna ou `RX-TESTE-INTERNA`) | o 12 e o 078 também aceitam qualquer interna; o 02, não (pendência 1 da DEC-333) | ficam |
| Os testes do roteiro | `docs/testes/roteiro-final.md` | o roteiro do Jean usa a `RX-TESTE-INTERNA` (senha do painel, Asaas sandbox, WhatsApp, chave da API) | passa para a `RX-TESTE` quando o Jean decidir (decisão 2 da DEC-333) |
| Os dados de domínio de teste | cenários (`*.test`) | só nos bancos locais dos cenários; na produção, a consulta conta quantos existem (o esperado é zero) | — |

## 2. A consulta para o orquestrador (só leitura)

Roda no terminal do Postgres do projeto `rxsync` do Dokploy, no banco `rxsync`, numa transação só de leitura (nada é
gravado; o fim é `ROLLBACK`). Devolve só avisos (`NOTICE`) com códigos de clínica de teste e contagens. Copiar e colar:

```sql
BEGIN TRANSACTION READ ONLY;
DO $$
DECLARE t text; r record; ids text[]; n bigint;
BEGIN
  -- As clínicas de teste: as internas e a clínica de teste da cobrança (só o código).
  SELECT array_agg(DISTINCT x) INTO ids FROM (
    SELECT cliente_id AS x FROM cadastro WHERE upper(btrim(COALESCE(interna, ''))) = 'SIM'
    UNION SELECT NULLIF(valor, '') FROM central_config WHERE chave = 'cobranca_teste_cliente') s WHERE x IS NOT NULL;
  RAISE NOTICE 'clinicas_teste: %', ids;
  FOR r IN SELECT cliente_id, status, plano, modalidade, ativo, (btrim(COALESCE(data_golive, '')) <> '') AS no_ar,
                  (asaas_cliente_id IS NOT NULL AND btrim(asaas_cliente_id) <> '') AS tem_asaas
             FROM cadastro WHERE cliente_id = ANY (ids) LOOP
    RAISE NOTICE 'cadastro|%|status=%|plano=%|modalidade=%|ativo=%|no_ar=%|asaas=%', r.cliente_id, r.status, r.plano, r.modalidade, r.ativo, r.no_ar, r.tem_asaas;
  END LOOP;
  -- Toda tabela com cliente_id: as linhas de cada clínica de teste (só a contagem).
  FOR t IN SELECT c.table_name FROM information_schema.columns c JOIN information_schema.tables x
             ON x.table_schema = c.table_schema AND x.table_name = c.table_name AND x.table_type = 'BASE TABLE'
            WHERE c.table_schema = 'public' AND c.column_name = 'cliente_id' ORDER BY 1 LOOP
    FOR r IN EXECUTE format('SELECT cliente_id, count(*) AS n FROM %I WHERE cliente_id = ANY ($1) GROUP BY 1 ORDER BY 1', t) USING ids LOOP
      RAISE NOTICE 'linhas|%|%|%', t, r.cliente_id, r.n;
    END LOOP;
  END LOOP;
  -- O que aponta para elas sem a coluna cliente_id.
  SELECT count(*) INTO n FROM maria_saida WHERE ref_externa = ANY (ids); RAISE NOTICE 'linhas|maria_saida (ref_externa)|*|%', n;
  -- O e-mail do dono da clínica nova: já está no painel ou num cadastro? (só sim ou não, e de qual clínica de teste)
  SELECT count(*) INTO n FROM painel_usuarios WHERE email = 'jean@rxsync.com.br'; RAISE NOTICE 'email_dono_no_painel|%', n;
  SELECT count(*) INTO n FROM painel_usuarios WHERE email = 'jean@rxsync.com.br' AND NOT (cliente_id = ANY (ids)); RAISE NOTICE 'email_dono_no_painel_de_clinica_real|%', n;
  SELECT count(*) INTO n FROM cadastro WHERE lower(btrim(email)) = 'jean@rxsync.com.br'; RAISE NOTICE 'email_dono_em_cadastro|%', n;
  SELECT count(*) INTO n FROM cadastro WHERE cliente_id = 'RX-TESTE'; RAISE NOTICE 'rx_teste_ja_existe|%', n;
  -- Os dados de teste fora de uma clínica: os de domínio reservado de teste (.test, example.*), só a contagem por tabela.
  FOR t IN SELECT c.table_name FROM information_schema.columns c JOIN information_schema.tables x
             ON x.table_schema = c.table_schema AND x.table_name = c.table_name AND x.table_type = 'BASE TABLE'
            WHERE c.table_schema = 'public' AND c.column_name = 'email' ORDER BY 1 LOOP
    EXECUTE format('SELECT count(*) FROM %I WHERE lower(email::text) ~ ''(\.test|@example\.(com|org|net))$''', t) INTO n;
    IF n > 0 THEN RAISE NOTICE 'email_de_teste|%|%', t, n; END IF;
  END LOOP;
END $$;
ROLLBACK;
```

O que volta, linha a linha:
- `clinicas_teste`: os códigos das clínicas de teste (as internas e a da cobrança);
- `cadastro|...`: a situação de cada uma (status, plano, modalidade, se está no ar, se tem cliente no Asaas);
- `linhas|tabela|clínica|n`: quantas linhas cada tabela com `cliente_id` tem de cada clínica de teste (consultas,
  pacientes, conversas, uso, cobranças, sessões e o resto);
- `linhas|maria_saida (ref_externa)`: os avisos à Maria que citam uma clínica de teste (o esperado é zero);
- `email_dono_*` e `rx_teste_ja_existe`: se o e-mail do dono da clínica nova já está no painel ou num cadastro, e se o
  código `RX-TESTE` já existe (antes do Merge do `sql/179`, o esperado é zero em tudo; se o e-mail já for de uma
  pessoa do painel de outra clínica, o `sql/179` não grava nada e só avisa, sem travar a publicação);
- `email_de_teste|tabela|n`: linhas com e-mail de domínio de teste (`.test`, `example.*`) em qualquer tabela, fora das
  clínicas (pedidos de demonstração, mini teste, chat, leads).

## 3. O que apagar depois (a proposta; os itens 1 a 3 saíram pelo `sql/186`, DEC-343)

> **11/12/2026:** com o ok do Jean (13h55) e o snapshot do dia, o `sql/186` (DEC-343) faz os itens 1 a 3 pelo "Excluir"
> da Central (o banco na hora; a Evolution, o Chatwoot e a linha do `cadastro` pelo 31, às 8h10). O item 4 espera a
> consulta do dia e a decisão do Jean; o item 5 é outro PR.

Num PR próprio, com o ok do Jean e o snapshot do dia, depois que a `RX-TESTE` estiver em uso:

1. as linhas da `RX-TESTE-INTERNA` em cada tabela que a consulta listar (consultas, pacientes, conversas, uso,
   sessões, avisos de teste), pela mesma regra da exclusão de conta (o 31, "Excluir agora");
2. a linha da `RX-TESTE-INTERNA` no `cadastro` (com o e-mail antigo do `sql/005`), só depois de a `RX-TESTE` assumir
   o papel dela no roteiro e, se o Jean quiser, o de clínica de teste da cobrança (decisões 1 e 2 da DEC-333);
3. a instância `rx-teste-interna` na Evolution e as caixas dela no Chatwoot, se existirem (pelo painel, pelo Jean);
4. as linhas com e-mail de domínio de teste que a consulta achar fora das clínicas, se houver;
5. o código fixo `RX-TESTE-INTERNA` nos workflows 02 e 12 e no `docs/api.md` (trocar pela marca de interna).

Antes de apagar: a consulta de novo, para a lista do PR ser a do dia.
