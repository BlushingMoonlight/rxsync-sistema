# Pente fino da camada 2: Banco (Postgres)

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

> Prompt completo para uma conta do Claude Code que **não** viu a conversa que o criou. Ele trabalha sozinho, do
> começo ao fim, com os dois repositórios (`BlushingMoonlight/rxsync-sistema` e `BlushingMoonlight/rxsync`). Comece
> lendo este arquivo inteiro.

Esta camada revisa o **banco**: os 87 SQL de `sql/` (mais os 11 do histórico e a instalação), as 109 tabelas, as 449
funções, os 13 gatilhos e os 28 prazos de limpeza. É aqui que mora a maior parte das regras de dinheiro, de agenda, de
permissão e de prazo que os workflows e as telas chamam.

## As 4 regras (copiadas do `docs/mapa/pacotes.md`, sem resumir)

1. **O objetivo é que o que JÁ EXISTE funcione sem bug.** Nada novo: nenhum recurso, nenhuma tela, nenhum serviço.
2. **Não trocar o que funciona por algo "melhor" ou "mais moderno".** Não refatorar, não reorganizar, não renomear, não
   mudar a estrutura.
3. **Bug** = algo que não faz o que o próprio sistema promete (na tela, no texto, nos Termos, no mapa ou numa decisão
   registrada), que quebra, perde dado, cobra errado, manda mensagem errada ou expõe dado. Gosto pessoal, estilo de
   código e "poderia ser assim" **não** são bug.
4. **Nenhuma Issue nova.** Nada de lista de "melhorias" ou de "ideias".

Além delas: **se não houver bug, escreva "sem bug" e não invente achado.** Uma camada sem achado é um resultado bom.

## Antes de começar

1. Leia o `CLAUDE.md` dos dois repositórios: as regras de PR, de SQL, de mapa, de decisões e de caminhos valem aqui.
2. Leia o que é desta camada:
   - `docs/mapa/camadas.md`, seção "2. Banco" (as tabelas, as funções e os gatilhos, pelo pacote dono);
   - `docs/mapa/banco.md` inteiro (o que cada tabela e cada função faz, quem lê e quem grava, os prazos);
   - `docs/mapa/pacotes.md` e o `docs/mapa/planos.md` (o que cada plano libera);
   - a regra dos SQL no `CLAUDE.md` do `rxsync-sistema` (número, cabeçalho, `SET LOCAL`, nunca editar aplicado);
3. Prepare o ambiente de testes (o mesmo da camada inteira):
   - `rxsync-sistema`: `service postgresql start`, depois `export PGHOST=127.0.0.1 PGUSER=postgres` e
     `node scripts/rodar_cenarios.mjs --modelo` (monta o banco-modelo); `node scripts/rodar_testes.mjs` roda tudo;
   - `rxsync`: os testes de tela precisam do Playwright com o Chromium;
     `node scripts/testes_tela.mjs` roda todos.
4. Rode os testes **antes** de mexer e guarde o resultado: o que já falha antes não é achado seu, mas entra no
   relatório como "já falhava".
5. Esta camada não mexe em workflow. Se um achado pedir mudança num workflow, ele vai para a camada 1 (n8n): anote
   no relatório e não corrija aqui. Se mesmo assim precisar mexer, **peça antes a cópia nova do n8n** (uma linha com a
   data e o motivo em `.github/backup-agora`, direto na `main`, e espere o commit `[backup]`).

## A lista de conferência (peça por peça)

Olhe **cada** peça da lista abaixo. Para cada uma, a pergunta é sempre a mesma: ela faz o que o próprio sistema
promete (na tela, no texto, nos Termos, no mapa, numa decisão), sem quebrar, perder dado, cobrar errado, mandar
mensagem errada ou expor dado? A lista completa das peças, com os totais, está no `docs/mapa/camadas.md` (seção
"2."). Anote no relatório cada peça olhada, mesmo as sem achado (uma linha basta).

Para cada função **na versão em vigor** (a do último SQL que a cria; um `grep -l "FUNCTION nome("` em `sql/` mostra
todas; vale a última):

1. **Faz o que o `banco.md` diz:** os argumentos, o que devolve, o que grava e o que nunca devolve (token, segredo, CPF).
2. **Dinheiro:** valores e datas de cobrança (P08, P11), arredondamento, fuso (`America/Sao_Paulo`), o dia que vira.
3. **Permissão:** quem pode o quê (`rx_painel_pode`, `rx_painel_acao_nivel`, `rx_central_niveis`, `rx_recursos`); o
   plano nunca pelo nome; o que a equipe não pode.
4. **Agenda:** sobreposição, grade, feriados, médicos, remarcar e cancelar (`rx_agenda_*`, `rx_ocupado`, `rx_na_grade`).
5. **Cópias:** a função copiada num SQL novo foi copiada por inteiro (uma regra antiga não sumiu na cópia nova).
6. **Gatilhos:** os 13 fazem o que o nome diz (os `*_imutavel` não deixam mudar; o `rx_aviso_agenda_*` gera o aviso
   certo; o `rx_cadastro_plano_desce`, o `cadastro_pausa_limpar` e o `cadastro_conexao_prazo` no momento certo).
7. **Prazos de limpeza:** cada linha da seção 10 do `banco.md` contra o que o 03 e as funções apagam de verdade (nem
   antes, nem depois, nem a mais: o `cadastro` fica 5 anos; os dados de atendimento saem 15 dias depois do fim).
8. **Tabelas:** as colunas e os índices que as funções usam existem; `NOT NULL` e `DEFAULT` batem com o que é gravado;
   nada grava telefone com sinal ou espaço.
9. **Os SQL:** cada um roda duas vezes sem erro (o `rodar_testes.mjs` reaplica o último; aplique os outros no banco de
   teste também).

Comece pelos pacotes de maior peso: P11 (cobrança), P08 (pagamento), P04 (agenda), P09 (permissão do painel), P19
(limpeza), P03, P06, P07; depois os outros.

## Como provar cada bug

Um achado só vira bug com prova. A prova é **um teste que falha antes da correção e passa depois**, do tipo que o
repositório já usa:
- um **teste de SQL** novo (`scripts/cenarios/NN_assunto_teste.sql`, como os 14 que existem: `BEGIN`, os dados, as
  conferências com `pg_temp.ok` e `ROLLBACK`), que falha antes e passa depois, rodado com
  `psql -v ON_ERROR_STOP=1 -d <cópia do banco-modelo> -f scripts/cenarios/NN_assunto_teste.sql`;
- ou um cenário do simulador do workflow que chama a função;
- se não der para provar com teste (só acontece no serviço de verdade), descreva o passo a passo para reproduzir e
  marque como "sem prova automática". Não corrija sem prova; leve para as decisões do Jean.

No relatório, cada bug tem: onde (arquivo e linha, ou workflow e nó, ou tabela e função), o que o sistema promete
(com a fonte: tela, Termos, mapa, DEC), o que acontece, o teste que prova e o pacote do `docs/mapa/pacotes.md`.

## A correção: a menor mudança possível

- Mude só o necessário para o teste que prova passar. Nada de refatorar, renomear, reorganizar ou "aproveitar".
- SQL: um arquivo novo, no próximo número livre (nunca edite um aplicado); os dois `SET LOCAL` no começo; a função
  copiada por inteiro, com o comentário dizendo de onde veio e o que mudou.
- Workflow: mude o nó do bug, mantenha o `id` e os nomes; rode o `verificar.mjs`.
- Tela: siga o `docs/front/metodo.md`; se a correção muda a tela, preencha "Fluxo e design" no PR.
- Todo PR que muda um fluxo atualiza a página do mapa (`docs/mapa/`) e, se for decisão nova, o `docs/decisoes.md`.
- Rode os testes da camada inteira depois de corrigir; nada que passava pode passar a falhar.

## O que é decisão do Jean (não corrigir)

Não corrija; liste no relatório, com as opções e a recomendação, quando:
- um prazo de guarda parece errado (o prazo é promessa dos Termos e da Política);
- um valor de dinheiro parece errado e não há DEC que diga o certo;
- o código e o documento discordam e não está claro qual dos dois está certo;
- a correção muda o que a clínica, o paciente ou o visitante vê de um jeito que não é só consertar;
- a correção mexe em dinheiro, em prazo de guarda de dado ou no texto dos Termos e da Política.

## A entrega

1. **Relatório:** `docs/auditorias/AAAA-MM-DD-pente-fino-camada-2-banco.md` (no `rxsync-sistema`, nunca no
   `rxsync`, que é público), com: a base (o commit de cada repositório), as peças olhadas (todas), os bugs (com a prova),
   as decisões do Jean (com as opções), o que já falhava antes e, se for o caso, "sem bug". Acrescente a linha na tabela
   do `docs/auditorias/LEIA-ME.md` (a coluna Issues fica "nenhuma").
2. **Correções** no menor número de PRs (de preferência um por repositório), em português, no modelo de PR de cada
   repositório, com "O que muda" e "O que conferir" (passos que o Jean faz no iPad). Cada PR aponta para a `main`.
3. **Ordem do Merge** escrita em cada PR quando houver mais de um (o `rxsync-sistema` antes do `rxsync` quando o
   site depende do servidor).
4. **Andamento:** no PR do relatório, marque a caixa da camada 2 no `docs/pente-fino/LEIA-ME.md`.
5. Rode `node scripts/verificar.mjs` (e `node scripts/verificar_site.mjs` no `rxsync`, se mexer lá) antes de abrir
   cada PR.
6. Ao terminar, diga ao Jean em até 5 linhas: quantos bugs, quantas decisões dele e os links dos PRs na ordem do Merge.

**Nada de Issue nova.** Nada de lista de melhorias. Se não houver bug: o relatório diz "sem bug" e só o relatório
vai no PR.
