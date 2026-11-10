# Pente fino da camada 3: Interface (site, painel, Central e demonstração)

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

> Prompt completo para uma conta do Claude Code que **não** viu a conversa que o criou. Ele trabalha sozinho, do
> começo ao fim, com os dois repositórios (`BlushingMoonlight/rxsync-sistema` e `BlushingMoonlight/rxsync`). Comece
> lendo este arquivo inteiro.

Esta camada revisa **o que a pessoa vê e toca**: as 36 páginas do site (30 e os 6 guias), as 45 telas do painel, as 17
da Central e as 5 páginas da demonstração. A pergunta é dupla: a tela faz o que promete (o botão chama a ação certa,
mostra o resultado certo, não perde o que a pessoa digitou) e segue o `docs/front/metodo.md` naquilo que já é regra?
Lembre a regra 2: não redesenhar; só consertar o que não cumpre o que o sistema já promete.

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
   - `docs/mapa/camadas.md`, seção "3. Interface" (todas as páginas e telas, pelo pacote);
   - `docs/front/metodo.md` inteiro (as regras e a lista de conferência; o que é regra é o que já está escrito ali);
   - `docs/mapa/painel-novo.md` (o dicionário, as ações, os moldes, os estados), `docs/mapa/central.md`, `docs/mapa/central-design.md`, `docs/mapa/site.md` e `docs/mapa/demonstracao-dados.md`;
   - o `CLAUDE.md` do `rxsync` (montadores, caminhos, P12) e o `scripts/central_simulado.mjs` (o servidor fingido);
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
"3."). Anote no relatório cada peça olhada, mesmo as sem achado (uma linha basta).

Para **cada** tela (pela lista do `camadas.md`), no celular de 390 px, no iPad de 820 e no de 1024:

1. **Abre e mostra o que deve:** carregando, vazio, erro e cheio (os estados da seção 8 do `painel-novo.md`).
2. **Cada botão** chama a ação que o mapa diz, com o nível de confirmação certo, e mostra o resultado (nada de beco
   sem saída, nada de "Salvo" sem ter salvo).
3. **O que a pessoa digita** não se perde (sair do campo salva, voltar não apaga, erro do servidor não limpa o campo).
4. **Nomes:** o texto usa o nome do botão e do dicionário; o caminho escrito existe como toque (o `verificar_site.mjs`
   confere); a versão escrita é a do link.
5. **O que já é regra do método e quebra:** mais de uma ação principal, mais de 3 ações rápidas (o `painel_alcance.mjs`
   avisa), aviso empilhado, rolar para o lado, texto abaixo de 12 px, alvo abaixo de 44 px, contraste abaixo de 4,5:1.
6. **Permissão na tela:** a equipe não vê o que é só do dono; plano e papel vêm do servidor.
7. **Site:** o contratar leva até o cadastro com os dados certos (plano, ciclo, origem); os links dos Termos e da
   Política vão à versão vigente; o aviso de cookies não deixa nada ir ao Google sem o aceite.
8. **Demonstração:** nada de preço, prazo, WhatsApp ou dado do médico onde o `verificar_site.mjs` proíbe.

Tire fotos a 390, 820 e 1024 px de cada tela com achado (antes e depois) e ponha no relatório.

## Como provar cada bug

Um achado só vira bug com prova. A prova é **um teste que falha antes da correção e passa depois**, do tipo que o
repositório já usa:
- um **teste de tela** novo ou um caso a mais num que já existe (`rxsync/scripts/painel_*.mjs`, `central_*.mjs`,
  `demo_clinica_telas.mjs`, `contratar_*.mjs`), com o servidor simulado, que falha antes e passa depois;
- ou uma regra a mais no `verificar_site.mjs` quando o bug é do tipo que o código mostra (e não pega o que está certo);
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
- a tela cumpre o que promete, mas o método pede outro arranjo (é redesenho, não conserto);
- um texto da tela promete algo que o servidor não faz (consertar o texto ou o servidor é escolha do Jean);
- o código e o documento discordam e não está claro qual dos dois está certo;
- a correção muda o que a clínica, o paciente ou o visitante vê de um jeito que não é só consertar;
- a correção mexe em dinheiro, em prazo de guarda de dado ou no texto dos Termos e da Política.

## A entrega

1. **Relatório:** `docs/auditorias/AAAA-MM-DD-pente-fino-camada-3-interface.md` (no `rxsync-sistema`, nunca no
   `rxsync`, que é público), com: a base (o commit de cada repositório), as peças olhadas (todas), os bugs (com a prova),
   as decisões do Jean (com as opções), o que já falhava antes e, se for o caso, "sem bug". Acrescente a linha na tabela
   do `docs/auditorias/LEIA-ME.md` (a coluna Issues fica "nenhuma").
2. **Correções** no menor número de PRs (de preferência um por repositório), em português, no modelo de PR de cada
   repositório, com "O que muda" e "O que conferir" (passos que o Jean faz no iPad). Cada PR aponta para a `main`.
3. **Ordem do Merge** escrita em cada PR quando houver mais de um (o `rxsync-sistema` antes do `rxsync` quando o
   site depende do servidor).
4. **Andamento:** no PR do relatório, marque a caixa da camada 3 no `docs/pente-fino/LEIA-ME.md`.
5. Rode `node scripts/verificar.mjs` (e `node scripts/verificar_site.mjs` no `rxsync`, se mexer lá) antes de abrir
   cada PR.
   As fotos vão no PR de mapa do `rxsync-sistema` (`docs/auditorias/fotos/`), nunca no `rxsync`.
6. Ao terminar, diga ao Jean em até 5 linhas: quantos bugs, quantas decisões dele e os links dos PRs na ordem do Merge.

**Nada de Issue nova.** Nada de lista de melhorias. Se não houver bug: o relatório diz "sem bug" e só o relatório
vai no PR.
