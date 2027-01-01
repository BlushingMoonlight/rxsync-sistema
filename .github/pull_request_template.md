## O que muda

<!-- Em português simples: o que este PR faz e por quê. -->

## O que conferir

<!-- Passos que o Jean faz no iPad depois do Merge (aba Actions, terminal do Postgres, painel). -->
1.

## O que o Jean faz à mão

<!-- Só o obrigatório, passo a passo, ou "Nada". -->

## Fluxo e design

<!-- Só quando o PR muda tela, botão, texto que a pessoa lê, e-mail ou desenho de tela (docs/front/metodo.md).
     Se não muda, escreva "Não muda tela". -->
- [ ] O fluxo em 3 a 6 linhas: quem, o quê, em que ordem, onde é o lugar natural.
- [ ] A árvore antes e depois (só as linhas que mudam).
- [ ] Os toques do início até a função nova, no celular: N.
- [ ] O molde usado (A a H) e a ordem dele.
- [ ] Uma ação principal por tela; o perigoso no fim.
- [ ] No máximo 3 ações rápidas no item; o raro no ⋯.
- [ ] Nada de uso semanal em "Mais"; no máximo 2 níveis abaixo da seção.
- [ ] Nomes novos no dicionário (painel-novo.md, seção 2); o texto usa o nome do botão.
- [ ] Caminhos escritos conferidos (lista copiada do rxsync-website se a árvore mudou).
- [ ] Nível de confirmação de cada ação nova (0 a 3).
- [ ] Um aviso por vez no primeiro dia.
- [ ] Cores, tamanhos e pesos só dos tokens.
- [ ] Fotos a 390, 820 e 1024 px.
- [ ] Testes de tela da área passam, sem aviso novo do painel_alcance.
- [ ] Mapa e catálogo atualizados no par de PRs.
- [ ] Abas só para visões do mesmo conteúdo; "‹ Voltar" visível fora do primeiro nível.
- [ ] Página de ajuste com um assunto só (até cerca de 2 telas de rolagem no celular).
- [ ] Agrupado por espaço; nenhum cartão dentro de cartão; densidade igual na tela.
- [ ] Formulário em uma coluna; um jeito de salvar por seção.
- [ ] Site: a ordem da P7 e uma chamada só por página.
- [ ] Texto na linguagem do CFM: sem "melhor", "garante", "100%" nem promessa de resultado.
- [ ] Números tabulares; gráfico de barra ou linha; estado com cor, ícone e palavra; animação até 250 ms.
- [ ] Site: o conferidor de SEO "tudo igual" (ou a referência gravada de novo, dito no resumo) e a velocidade sem piorar.
- [ ] Ajuste só visual: o fluxo da tela conferido contra as diretrizes, sem mudar texto, seção, nome de botão nem caminho.

## Issue que resolve

<!-- "Resolve #NN" fecha a Issue no Merge. Se só avança, escreva "Parte da #NN". -->
Resolve #

## Pendências

<!-- Só defeito de verdade, cliente, dinheiro, segurança, dado de terceiro, lei ou decisão do Jean. Sem nada, "Nenhuma". -->

## Antes do Merge

- [ ] Rodei `node scripts/verificar.mjs` (✓ verde no PR).
- [ ] Atualizei o mapa (`docs/mapa/`), ou este PR não muda nenhum fluxo.
- [ ] Preenchi "Fluxo e design", ou escrevi "Não muda tela".
- [ ] Registrei as decisões novas em `docs/decisoes.md` (DEC-NNN), ou não houve decisão nova.
- [ ] Se mexe também no site (`rxsync-website`): a ordem do Merge está escrita aqui.
- [ ] Nenhum token, senha ou dado de paciente no PR.
