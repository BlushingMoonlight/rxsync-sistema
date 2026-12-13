# Pente fino da camada 8: Limpeza e organização

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

> Prompt completo para uma conta do Claude Code que **não** viu a conversa que o criou. Ele trabalha sozinho, do
> começo ao fim, com os dois repositórios (`BlushingMoonlight/rxsync-sistema` e `BlushingMoonlight/rxsync`). Comece
> lendo este arquivo inteiro.

Esta é a **última camada** da ordem: só comece depois das camadas 1 a 7 terem o relatório (veja o Andamento no
`docs/pente-fino/LEIA-ME.md`). Ela faz duas coisas nos dois repositórios:

- **A) Remover o que não serve mais**, sempre com prova de que nada usa.
- **B) Organizar só a superfície** (documentos, índices, README, CLAUDE.md, Issues e etiquetas), sem mudar código nem a
  estrutura do sistema.

## As 4 regras (copiadas do `docs/mapa/pacotes.md`, sem resumir)

1. **O objetivo é que o que JÁ EXISTE funcione sem bug.** Nada novo: nenhum recurso, nenhuma tela, nenhum serviço.
2. **Não trocar o que funciona por algo "melhor" ou "mais moderno".** Não refatorar, não reorganizar, não renomear, não
   mudar a estrutura.
3. **Bug** = algo que não faz o que o próprio sistema promete (na tela, no texto, nos Termos, no mapa ou numa decisão
   registrada), que quebra, perde dado, cobra errado, manda mensagem errada ou expõe dado. Gosto pessoal, estilo de
   código e "poderia ser assim" **não** são bug.
4. **Nenhuma Issue nova.** Nada de lista de "melhorias" ou de "ideias".

Além delas: **se não houver nada para remover nem para organizar, escreva "sem bug" (nada a limpar) e não invente
achado.** Uma camada sem achado é um resultado bom.

**Como as regras valem nesta camada (pedido do Jean, 02/11/2026):** remover o que não tem uso e arrumar a superfície é o
trabalho desta camada, e não conta como "reorganizar" (regra 2). A regra 2 continua valendo para o **código**: nenhuma
refatoração, nenhum nome trocado, nenhuma pasta de código movida, nenhuma tela mudada. A regra 4 continua valendo: fechar
Issue resolvida pode; abrir Issue nova não.

## O que NUNCA sai

- **Os Termos e a Política antigos** (`rxsync/termos/2026-10-v1.html` a `v7` e as versões anteriores no histórico da
  Política): são o registro do que cada clínica aceitou.
- **As decisões antigas** (`docs/decisoes.md`): ficam, com a situação de cada uma.
- **Os relatórios de auditoria** (`docs/auditorias/*.md`) e as fotos que eles citam.
- **O projeto do antigo cliente Enterprise** (DEC-153): o workflow 42, as tabelas e funções `demo_*`, a pasta da demonstração por link do antigo cliente Enterprise do site.
- **Dado de cliente:** nenhuma linha de clínica, paciente, conversa, cobrança ou aceite é apagada por esta camada.

## Antes de começar

1. Leia o `CLAUDE.md` dos dois repositórios: as regras de PR, de SQL, de mapa, de decisões e de caminhos valem aqui.
2. Leia o que é desta camada:
   - `docs/mapa/camadas.md` inteiro (todas as peças, com os totais) e o `docs/mapa/pacotes.md` (a seção "Peças mortas ou
     sem uso", que é o ponto de partida da parte A);
   - os relatórios das camadas 1 a 7 já feitos (`docs/auditorias/*-pente-fino-camada-*`): o que eles acharam sem uso;
   - `docs/mapa/banco.md` (seções 8 e 9: quem lê e quem grava cada tabela e cada função);
   - `docs/mapa/README.md`, `docs/auditorias/LEIA-ME.md` e a Issue #89 (o índice das Issues);
   - a regra dos SQL no `CLAUDE.md` do `rxsync-sistema` (número, cabeçalho, `SET LOCAL`, nunca editar aplicado).
3. Prepare o ambiente de testes (o mesmo da camada inteira):
   - `rxsync-sistema`: `service postgresql start`, depois `export PGHOST=127.0.0.1 PGUSER=postgres` e
     `node scripts/rodar_cenarios.mjs --modelo` (monta o banco-modelo); `node scripts/rodar_testes.mjs` roda tudo;
   - `rxsync`: os testes de tela precisam do Playwright com o Chromium;
     `node scripts/testes_tela.mjs` roda todos.
4. Rode os testes **antes** de mexer e guarde o resultado: o que já falha antes não é achado seu, mas entra no
   relatório como "já falhava". **Depois de cada remoção, rode tudo de novo: nada que funcionava pode quebrar.**
5. Esta camada não mexe em workflow. Se uma remoção pedir mudança num workflow (um nó que chama uma função morta), não
   remova: anote no relatório. Se mesmo assim precisar mexer, **peça antes a cópia nova do n8n** (uma linha com a data e o
   motivo em `.github/backup-agora`, direto na `main`, e espere o commit `[backup]`).

## A lista de conferência (peça por peça)

### A) Remover o que não serve mais

Para **cada** candidato, a pergunta é: alguma coisa ainda usa isto? A resposta vem da busca, nunca da memória. Anote no
relatório cada candidato olhado, mesmo os que ficam (uma linha basta, com o motivo).

1. **Documentos** que descrevem algo que não existe mais ou que repetem outro documento. Exemplo: `docs/mapa/painel.md`
   (o painel antigo, antes do `/painel/`; o painel de hoje está no `docs/mapa/painel-novo.md`). Antes de remover,
   confira que o que ele tem de único (um ponto de atenção, uma decisão, um caminho) já está no documento que fica; se
   não estiver, leve para lá no mesmo PR. Corrija todo link que apontava para ele.
2. **Arquivos do site sem nenhum link**: imagens, ícones, estilos, scripts. Exemplo:
   `rxsync/assets/favicon-rxsync.png.PNG`, que só o app do paciente da demonstração usa; ele sai **só se** nada que
   fica usar (o app do paciente não muda; se ele ainda aponta para o arquivo, o arquivo fica). Também: rascunhos e fotos
   de PR que nenhum documento cita (`docs/front/fotos/`, `docs/auditorias/fotos/`: a foto citada por um relatório de
   auditoria fica).
3. **Scripts e testes que não rodam mais**: o que nenhum outro script, Action, `package` ou documento chama, ou que
   testa algo que não existe. Um teste que falha porque a peça saiu não é para remover sem entender: pode ser bug.
4. **No banco: tabelas, colunas e funções sem uso.** Pontos de partida: as tabelas `central_aparelhos` e
   `central_recuperacao`; as funções `rx_planilha_*`, `rx_central_faceid_*`, `rx_central_aparelho_chave`,
   `rx_central_totp_*`, `rx_totp_codigo`, `rx_base32`, `rx_central_recuperacao_usar` e `rx_prosp_creditos_mes`.
   Para cada uma:
   - nenhuma função **em vigor** (a do último SQL que a cria) a chama, nenhum workflow a cita, nenhuma tela a usa;
   - nenhum gatilho, visão ou outra função depende dela (`pg_depend` no banco-modelo; um `DROP` sem `CASCADE` que falha
     mostra quem depende);
   - a tabela não guarda dado de cliente (as da Central guardam aparelhos e códigos do Jean, que já não servem; confira
     o que há nelas antes, no banco-modelo, e diga no relatório);
   - a remoção vai **num SQL novo**, no próximo número livre, com o cabeçalho de sempre, os dois `SET LOCAL`,
     `DROP … IF EXISTS` (pode rodar de novo) e **sem `CASCADE`**. Nunca edite um SQL já aplicado.
   - Atualize o `docs/mapa/banco.md` (seções 8, 9 e 10), o `README.md` do mapa (os totais), o `camadas.md` e o
     `pacotes.md` no mesmo PR.
5. **O que sobrar sem uso dos próprios documentos do pente fino** (`docs/mapa/pacotes.md`, `docs/mapa/camadas.md` e
   `docs/pente-fino/`): os totais e as listas que mudaram com as remoções, as seções que não servem mais. Os prompts
   das camadas ficam (podem ser usados de novo) e o Andamento fica como registro.

### B) Organizar só a superfície

6. **A pasta `docs/`**: documentos repetidos viram um só (o outro passa a apontar para ele); os índices
   (`docs/mapa/README.md`, `docs/auditorias/LEIA-ME.md`) listam o que existe, com os totais certos; nenhum link
   quebrado (confira cada `](…)` relativo: o arquivo existe e a âncora existe).
7. **Os README e CLAUDE.md dos dois repositórios**: tirar o que está desatualizado (números, nomes, telas, serviços que
   saíram, como o Telegram). O `rxsync` é público: nada interno entra.
8. **As Issues abertas** (só no `rxsync-sistema`; o `rxsync` não tem Issue): para cada uma, o PR que a resolveu.
   - Resolvida: feche com um comentário que diz o PR (`Resolvida no #NNN.`) e o motivo de fechamento "completed".
   - Em parte: comente o que já entrou e deixe aberta.
   - Não resolvida: deixe como está (não é desta camada resolver).
   - Atualize o índice da **#89**.
   - Todo comentário termina com o rodapé de autoria que o ambiente pede.
9. **As etiquetas sem uso**: a etiqueta que nenhuma Issue aberta ou fechada usa sai do `.github/etiquetas.json`.
   Atenção: a Action "Sincronizar etiquetas" **nunca apaga** etiqueta (só cria, renomeia e acerta cores; a que sobra
   no GitHub aparece listada no fim da execução). Por isso, depois do Merge, a etiqueta ainda precisa ser apagada no
   GitHub: com a ferramenta do GitHub que você tiver, ou num passo para o Jean no PR ("Issues › Labels › a etiqueta ›
   Delete"). Etiqueta de prioridade (P1 a P4) e de tipo ficam sempre.

## Como provar cada remoção

Uma remoção só entra com prova. A prova é **a busca que mostra que nada usa** e **os testes passando depois**:
- a busca, nos dois repositórios: `git grep -n "<nome>"` no `rxsync-sistema` e no `rxsync` (inclui os workflows em
  `n8n/`, os SQL, as telas, os testes e os documentos); cole o resultado (vazio, ou só o histórico que não conta: SQL já
  aplicado, auditorias, decisões antigas);
- no banco: a consulta em `pg_depend` (ou o `DROP` sem `CASCADE` no banco-modelo) mostrando que nada depende;
- os testes: `node scripts/rodar_testes.mjs`, `node scripts/verificar.mjs`, `node scripts/verificar_site.mjs` e
  `node scripts/testes_tela.mjs` passam depois da remoção, como passavam antes;
- para Issue: o PR que resolveu, com o trecho do código ou do documento que mostra que está feito.

No relatório, cada remoção tem: o que sai, a prova (a busca e o teste), o que deixa de existir para quem usa (em geral:
nada) e o pacote do `docs/mapa/pacotes.md`.

## A correção: a menor mudança possível

- Remova só o que a prova mostra que está sem uso. Na dúvida, fica (e entra no relatório como "fica: <motivo>").
- SQL: um arquivo novo, no próximo número livre (nunca edite um aplicado); os dois `SET LOCAL` no começo; `DROP … IF
  EXISTS` sem `CASCADE`.
- Documento que sai: o que ele tinha de único vai para o que fica; os links que apontavam para ele são corrigidos.
- Nenhuma mudança de código, de tela, de nome ou de estrutura, nem "aproveitando".
- Todo PR atualiza o mapa (`docs/mapa/`) e, se for decisão nova, o `docs/decisoes.md`.

## O que é decisão do Jean (não remover)

Não remova; liste no relatório, com as opções e a recomendação, quando:
- a peça parece sem uso, mas é promessa de algum documento (Termos, Política, mapa) ou de uma decisão vigente;
- a peça só é usada por algo que ninguém mais roda, mas não é óbvio que pode sair (por exemplo, um teste de um recurso
  que existe só no papel);
- a tabela tem linhas e não está claro se são dado de cliente;
- juntar dois documentos muda o que o Jean lê no dia a dia (por exemplo, o `painel-novo.md` e o `painel.md`);
- a Issue parece resolvida, mas o código e a Issue discordam sobre o que era pedido.

## A entrega

1. **Relatório:** `docs/auditorias/AAAA-MM-DD-pente-fino-camada-8-limpeza.md` (no `rxsync-sistema`, nunca no
   `rxsync`, que é público), com: a base (o commit de cada repositório), cada candidato olhado (sai ou fica, com o
   motivo), o que saiu (com a prova e o que deixa de existir), as Issues fechadas (com o PR de cada uma), as etiquetas
   que saíram, as decisões do Jean e o que já falhava antes. Acrescente a linha na tabela do
   `docs/auditorias/LEIA-ME.md` (a coluna Issues diz quantas foram fechadas; nenhuma nova).
2. **Remoções** no menor número de PRs (de preferência um por repositório), em português, no modelo de PR de cada
   repositório, com "O que muda" (cada item que sai) e "O que conferir" (passos que o Jean faz no iPad). Cada PR aponta
   para a `main`.
3. **Ordem do Merge** escrita em cada PR quando houver mais de um (o `rxsync-sistema` antes do `rxsync` quando o
   site depende do servidor; o SQL com `DROP` depois de tudo que deixou de usar a peça).
4. **Andamento:** no PR do relatório, marque a caixa da camada 8 no `docs/pente-fino/LEIA-ME.md`.
5. Rode `node scripts/verificar.mjs`, `node scripts/rodar_testes.mjs` e, no `rxsync`, `node scripts/verificar_site.mjs`
   e `node scripts/testes_tela.mjs` antes de abrir cada PR: **nada que funcionava pode quebrar.**
6. Ao terminar, diga ao Jean em até 5 linhas: quanto saiu (por tipo), quantas Issues foram fechadas, as decisões dele e
   os links dos PRs na ordem do Merge.

**Nada de Issue nova.** Nada de lista de melhorias. Se não houver nada a limpar: o relatório diz "sem bug" (nada a
limpar) e só o relatório vai no PR.
