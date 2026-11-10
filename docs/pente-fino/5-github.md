# Pente fino da camada 5: GitHub e automações

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

> Prompt completo para uma conta do Claude Code que **não** viu a conversa que o criou. Ele trabalha sozinho, do
> começo ao fim, com os dois repositórios (`BlushingMoonlight/rxsync-sistema` e `BlushingMoonlight/rxsync`). Comece
> lendo este arquivo inteiro.

Esta camada revisa **o que automatiza o trabalho**: as 6 Actions (5 no `rxsync-sistema`, 1 no `rxsync` com 3
trabalhos), os scripts dos dois repositórios, os dois verificadores, o simulador e os cenários, os modelos de PR e de
Issue, as listas (`caminhos_validos.json`, `precos_oficiais.json`) e o `backup-agora`. A pergunta: cada automação faz o
que diz, e um erro nela seria percebido?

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
   - `docs/mapa/camadas.md`, seção "5. GitHub e automações";
   - `docs/mapa/sistema.md` ("Publicação: do GitHub ao n8n e ao banco") e o `docs/inventario.md`;
   - os YAML em `.github/workflows/` dos dois repositórios e os scripts que eles chamam;
   - o `scripts/verificar.mjs`, o `rxsync/scripts/verificar_site.mjs`, o `scripts/rodar_testes.mjs` e o `scripts/simular_workflow.mjs`;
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
"5."). Anote no relatório cada peça olhada, mesmo as sem achado (uma linha basta).

1. **`publicar.yml`:** só na `main`; aplica os SQL na ordem e uma vez só; publica só os workflows alterados; para e avisa
   se um falhar; não publica com segredo errado ou faltando.
2. **`backup.yml`:** a cópia do n8n chega como `[backup]`, completa (todos os workflows, sem credencial em texto), na
   hora e quando o `backup-agora` muda; o que acontece se a API do n8n falhar.
3. **`conferir.yml` (os dois):** roda o verificador e os testes em todo PR; um teste que falha deixa o PR vermelho.
4. **`central.yml` e `etiquetas.yml`:** fazem o que o nome diz, sem segredo exposto no log.
5. **Verificadores:** cada regra que eles dizem conferir confere de verdade (prove com um caso que deveria falhar); as
   exceções listadas existem e têm motivo.
6. **Simulador e cenários:** o simulador roda o workflow como o n8n roda (expressões, `$('Nome')`, o banco de teste);
   um cenário que passa sem conferir nada (sem `_espera`) não prova nada.
7. **Listas:** a `caminhos_validos.json` é igual nos dois repositórios; a `precos_oficiais.json` bate com a tabela `precos`.
8. **Modelos:** o modelo de PR e o de Issue têm as seções que o `CLAUDE.md` pede.

## Como provar cada bug

Um achado só vira bug com prova. A prova é **um teste que falha antes da correção e passa depois**, do tipo que o
repositório já usa:
- um caso que o script deveria pegar e não pega (rode o script contra ele e mostre a falha), e depois a correção;
- para Action, o passo a passo do log do GitHub que mostra o problema (as Actions só rodam lá; não rode na `main`);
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
- a Action funciona, mas outra forma seria "mais moderna" (não é bug);
- um segredo ou permissão que só o Jean vê no GitHub precisa mudar (vai para a lista de conferência dele);
- o código e o documento discordam e não está claro qual dos dois está certo;
- a correção muda o que a clínica, o paciente ou o visitante vê de um jeito que não é só consertar;
- a correção mexe em dinheiro, em prazo de guarda de dado ou no texto dos Termos e da Política.

## A entrega

1. **Relatório:** `docs/auditorias/AAAA-MM-DD-pente-fino-camada-5-github.md` (no `rxsync-sistema`, nunca no
   `rxsync`, que é público), com: a base (o commit de cada repositório), as peças olhadas (todas), os bugs (com a prova),
   as decisões do Jean (com as opções), o que já falhava antes e, se for o caso, "sem bug". Acrescente a linha na tabela
   do `docs/auditorias/LEIA-ME.md` (a coluna Issues fica "nenhuma").
2. **Correções** no menor número de PRs (de preferência um por repositório), em português, no modelo de PR de cada
   repositório, com "O que muda" e "O que conferir" (passos que o Jean faz no iPad). Cada PR aponta para a `main`.
3. **Ordem do Merge** escrita em cada PR quando houver mais de um (o `rxsync-sistema` antes do `rxsync` quando o
   site depende do servidor).
4. **Andamento:** no PR do relatório, marque a caixa da camada 5 no `docs/pente-fino/LEIA-ME.md`.
5. Rode `node scripts/verificar.mjs` (e `node scripts/verificar_site.mjs` no `rxsync`, se mexer lá) antes de abrir
   cada PR.
6. Ao terminar, diga ao Jean em até 5 linhas: quantos bugs, quantas decisões dele e os links dos PRs na ordem do Merge.

**Nada de Issue nova.** Nada de lista de melhorias. Se não houver bug: o relatório diz "sem bug" e só o relatório
vai no PR.
