# Método de produto da RXSync (obrigatório)

A fonte única do jeito de mudar qualquer tela, botão, texto ou função da RXSync: o painel da clínica, a Central, o site
e os e-mails. Vale **desde a primeira linha**, para não ser preciso auditar depois (DEC-192, que torna
obrigatório o método da DEC-156). O detalhe de cada regra fica onde já está bem escrito; aqui fica o resumo e o link.

**Primeiro o fluxo, depois o design. O PR mostra a árvore e os toques.**

## O método em 3 passos, nesta ordem

1. **O fluxo das informações, sem design.** Antes de abrir o código ou pensar em cor:
   - quem usa (dono, equipe, Jean, paciente, visitante) e o que a pessoa precisa resolver;
   - em que ordem as informações aparecem (o que precisa de ação vem antes do que é só informação);
   - onde é o **lugar natural** (a tela em que a pessoa já está quando precisa disso, não onde "coube");
   - **quantos toques** do início até lá, no celular, e se é coisa de todo dia, de toda semana ou rara.
   Escreva isso em 3 a 6 linhas no PR. Se a resposta for "num lugar novo", desenhe a árvore antes e depois.
2. **O encaixe.** Só depois do fluxo:
   - a **árvore**: em que seção, grupo e nível a tela ou o botão entra ([painel-novo.md](../mapa/painel-novo.md), seções 1
     e 9; [central.md](../mapa/central.md), seção "Árvore");
   - o **molde** certo, entre os 8 (A Início, B Lista, C Item, D Índice de ajustes, E Página de ajuste, F Passos,
     G Relatório, H Folha), com a ordem fixa: onde estou → estado → o que precisa de mim → conteúdo → o resto → perigo
     no fim ([plano.md](plano.md), "Os 8 moldes de tela");
   - os **nomes do dicionário** ([painel-novo.md](../mapa/painel-novo.md), seção 2). Nome novo entra no dicionário no
     mesmo PR;
   - o **jeito de cada controle** pelo manual de montagem ([painel-novo.md](../mapa/painel-novo.md), seção 7; [plano.md](plano.md),
     "Manual de montagem").
3. **Só então o visual Âncora:** tokens, componentes e estados ([painel-novo.md](../mapa/painel-novo.md), seção 11;
   [plano.md](plano.md), "P12"; [central-design.md](../mapa/central-design.md)).
   Mudança de layout segue o caminho do ADR 0004 do documento Padrões da operação (bloco v9, DEC-231): **pesquisa de design → protótipo
   em HTML → código**, uma prancheta por seção, aprovada pelo Jean antes do código. O redesenho do site e do painel tem o
   fluxo e a pesquisa em [redesenho.md](redesenho.md) e [pesquisa-design.md](pesquisa-design.md).

**Mesmo quando o PR só mexe no visual** (o refino visual, DEC-367, [refino-visual.md](refino-visual.md)), o passo 1
vale: o fluxo de cada tela tocada é conferido de novo contra as diretrizes de simplicidade (uma ação principal, até 3
ações rápidas, um aviso por vez, os toques do início até cada função, o lugar natural) e o resultado vai na seção
"Fluxo e design" do PR. Um ajuste de acabamento não muda texto, seção, nome de botão nem caminho: o que a conferência
achar fora das regras vira pendência da tela (ou pergunta ao Jean, se for texto), nunca uma mudança escondida no
visual.

## As regras

Numeradas para o PR citar ("regra 3"). Onde a regra já está bem escrita, o link manda.

1. **Uma ação principal por tela**, sempre no mesmo lugar do molde (fixa embaixo no celular). O resto é secundário.
   ([plano.md](plano.md), regras de disposição 6 e P13 regra 1.)
2. **O que precisa de ação vem antes da informação.** Em Hoje: o que espera a pessoa, depois o dia, os números por
   último (molde A).
3. **Um aviso por vez.** Uma faixa de estado no alto, só para o que afeta tudo; aviso do bloco fica no bloco; resultado
   de ação em mensagem rápida. Nada de empilhar cartões no primeiro dia (manual de montagem, item 12).
4. **O raro longe do uso diário:** no ⋯ ("Mais") ou no índice de ajustes, perto do que ele afeta; o perigoso no fim e
   separado, nunca ao lado da ação principal.
5. **Até 3 ações rápidas** no item (molde C); o resto fica dentro do item.
6. **No máximo 2 níveis abaixo da seção** até qualquer tela (seção › lista ou índice › item ou página; folha e item
   aberto ao lado não contam). É a regra dos "3 níveis contando a aba" do [plano.md](plano.md) (P13, regra 4).
7. **Nada usado toda semana escondido em "Mais".** Se a pessoa usa toda semana, fica na barra, na aba da seção ou a um
   toque da tela de uso. Exemplos: Clientes e Avisos na barra da Central (DEC-191).
8. **Níveis de confirmação:** 0 com "Desfazer", 1 "Salvar", 2 janela que diz o que acontece, 3 digitar o nome. Nunca
   o `confirm()` do navegador ([painel-novo.md](../mapa/painel-novo.md), seção 7; Central: DEC-066).
9. **Caminho escrito existe como toque.** Todo "Agenda › Ajustes da agenda › Feriados" em tela, resposta, e-mail, aviso, Issue ou
   PR está na `scripts/caminhos_validos.json`; nome de botão vai entre aspas no fim. Mudou um caminho: grave a lista no
   `rxsync-website` e copie para cá no mesmo par de PRs (CLAUDE.md, "Caminhos").
10. **Texto sem jargão.** O nome que a clínica usaria, igual ao botão e ao dicionário; sem nome técnico de campo,
    workflow ou tabela na tela; singular e plural certos; versão escrita igual à do link.
11. **P12:** cores e tamanhos **só** do `assets/ancora/tokens.css`, sem nome próprio por tela; pesos até 600; branco
    predominante, escuro só pela escolha da pessoa ([plano.md](plano.md), "P12"). O Âncora refinado (DEC-367): só a
    Inter; a escala de 8 tamanhos (12, 14, 16, 18, 20, 24, 28 e 32 px, mais o display de 34 a 48 px só no título do
    site); o título numa cor só; os cantos 6 (rótulo e selo de estado), 8 (controle), 12 (cartão, também o avatar), 16
    (janela) e a cápsula só no que é redondo por natureza (contador, chave, barras, o botão flutuante e o estado de
    conexão); a borda suave nas linhas de lista;
    sombra só no que flutua (`--sombra-menu`, `--sombra-janela`, `--sombra-flutua`), nunca no cartão, e nada de
    degradê; os tempos do `tokens.css`; a margem do foco (o que tem foco nunca fica coberto pela barra fixa nem pelo
    botão flutuante).
12. **Celular 390, iPad 820 e 1024 px sem rolar para o lado** (e 360 px com zoom de 200%); iPad em pé com a barra
    própria, iPad deitado com o menu lateral.
13. **Acessibilidade da P1:** contraste de 4,5:1, nada abaixo de 12 px, corpo de 16 px, alvos de 44 px, foco visível,
    estado com cor, ícone e palavra, "Reduzir movimento" ([painel-novo.md](../mapa/painel-novo.md), seção 11).
14. **Abas só para visões do mesmo conteúdo** (Dia, Semana; Todos, Não contatar), nunca para assuntos diferentes;
    assunto diferente é linha num índice ou página própria ([plano.md](plano.md), regras de disposição 5).
15. **Sempre um "‹ Voltar" visível fora do primeiro nível**, para a tela de cima, sem depender do botão do navegador
    ([plano.md](plano.md), regras de disposição 4 e 15; P13 regra 10).
16. **Página de ajuste com um assunto só** e até cerca de 2 telas de rolagem no celular; passou disso, vira índice e
    páginas (molde D e E; [plano.md](plano.md), regras de disposição 9; manual de montagem 5).
17. **Agrupar primeiro por espaço;** cartão só quando o espaço não basta, e **nunca cartão dentro de cartão**
    ([plano.md](plano.md), P13 regras 2 e 3; disposição 11).
18. **Formulário em uma coluna;** só fica na mesma linha o que é parte de uma coisa só, como DDD e telefone
    ([plano.md](plano.md), P13 regra 8; disposição 12).
19. **Um jeito de salvar por seção:** a chave salva na hora, o campo salva ao sair; nunca os dois com um botão "Salvar"
    na mesma seção ([plano.md](plano.md), P13 regra 6; manual de montagem 3; disposição 14).
20. **Densidade igual dentro da mesma tela** (a mesma altura de linha e o mesmo espaço entre blocos)
    ([plano.md](plano.md), P13 regra 9; disposição 13).
21. **O site não usa os moldes:** segue a ordem de página de venda da P7 (promessa, prova, como funciona, preço,
    perguntas, chamada final), com **uma chamada só por página** e cada seção com um título que diz a conclusão
    ([plano.md](plano.md), "P7 · Landing page e planos" e a nota "Site" dos moldes).
22. **Linguagem do CFM (P9) em todo texto do site, do painel e dos e-mails:** nada de "melhor",
    "garante", "100%", "nunca erra", "substitui a secretária", "sem risco de bloqueio", "aprovado pelo CFM" nem promessa
    de resultado ("reduz X% das faltas"); diga o que a clínica pode fazer. Os Termos e a Política ficam de fora (o texto
    jurídico usa "não garante" e "melhores esforços") ([plano.md](plano.md), "P9 · CFM e LGPD aplicadas ao produto" e
    "Nunca prometer", na P6).
23. **P1, os números e o movimento:** números tabulares (largura fixa) e alinhados em horários, valores e indicadores;
    gráficos de barra ou linha, **nunca pizza** nem rosca; estado sempre com cor, ícone e palavra (nunca só cor);
    animação curta, desligada com "Reduzir movimento". Desde o refino (DEC-367), os tempos são os do `tokens.css` por
    função (100 ms no toque e no passar do mouse, 200 ms o padrão, 240 ms o que entra, 160 ms o que sai, o "Salvo" com
    o tempo de entrada) e nada passa de 250 ms ([plano.md](plano.md), P1 itens 4, 6 e 7; P12 "Movimento").

## Lista de conferência (todo PR que muda tela preenche)

A mesma lista está na seção "Fluxo e design" do modelo de PR dos dois repositórios. PR que não muda tela escreve
"Não muda tela".

1. O fluxo em 3 a 6 linhas: quem, o quê, em que ordem, onde é o lugar natural.
2. A árvore antes e depois (só as linhas que mudam).
3. Os toques do início até a função nova ou mudada, no celular (meta: até 3; uso diário: 1 ou 2).
4. O molde usado (A a H) e a ordem dele respeitada.
5. Uma ação principal por tela; o perigoso no fim.
6. No máximo 3 ações rápidas no item; o raro no ⋯.
7. Nada de uso semanal escondido em "Mais"; no máximo 2 níveis abaixo da seção.
8. Nomes novos no dicionário ([painel-novo.md](../mapa/painel-novo.md), seção 2); o texto usa o nome do botão.
9. Caminhos escritos conferidos (lista gravada de novo se a árvore mudou, e copiada para cá).
10. Nível de confirmação de cada ação nova (0 a 3).
11. Um aviso por vez: o que aparece no primeiro dia, junto, foi olhado.
12. Cores, tamanhos e pesos só dos tokens (o `verificar_site.mjs` confere).
13. Fotos a 390, 820 e 1024 px (no PR ou no PR de mapa daqui).
14. Os testes de tela da área passam; o `painel_alcance.mjs` sem aviso novo de "ações principais" ou "ações rápidas".
15. O mapa e o catálogo atualizados no par de PRs.
16. Abas só para visões do mesmo conteúdo; "‹ Voltar" visível fora do primeiro nível.
17. Página de ajuste com um assunto só e até cerca de 2 telas de rolagem no celular.
18. Agrupado por espaço; nenhum cartão dentro de cartão; densidade igual na tela.
19. Formulário em uma coluna; um jeito de salvar por seção.
20. Site: a ordem da P7 e uma chamada só por página.
21. Texto na linguagem do CFM (sem "melhor", "garante", "100%" nem promessa de resultado).
22. Números tabulares; gráfico de barra ou linha; estado com cor, ícone e palavra; animação até 250 ms.
23. Site: o conferidor de SEO "tudo igual" (ou a referência gravada de novo, de propósito, e dito no resumo) e a
    velocidade sem piorar (a Action "SEO e velocidade").
24. Ajuste só visual: o fluxo da tela conferido contra as diretrizes, sem mudar texto, seção, nome de botão nem caminho.

## O que a máquina confere e o que fica na lista

| Regra | Onde | Bloqueia ou avisa |
| --- | --- | --- |
| Seção "Fluxo e design" preenchida quando o PR muda tela | `verificar_site.mjs` (arquivos de tela do `rxsync-website`) e `verificar.mjs` (desenho de tela nos documentos daqui), lendo a descrição do PR no GitHub | avisa (regra nova) |
| Mais de uma ação principal na tela | `painel_alcance.mjs` (visita todas as telas a 360, 820 e 1280 px e conta os botões principais fora das folhas e janelas) | avisa: há casos que a regra admite (a versão do topo e a fixa embaixo nunca aparecem juntas; uma tela vazia com "Começar" e "Importar") |
| Mais de 3 ações rápidas no item | `painel_alcance.mjs` (conta os botões em `.rapidas`) | avisa |
| Caminho escrito que não existe | `verificar_site.mjs` e `verificar.mjs` (já era regra, #219) | bloqueia |
| Cor fora dos tokens | `verificar_site.mjs`: o painel, a Central, os guias, a moldura de celular, o aviso de cookies e as páginas de uso (`conta-excluir.html`, `teste.html`) | bloqueia; não há mais cor antiga com aviso (as da Central saíram na etapa 4 do refino, DEC-367) |
| Tamanho de letra fora dos tokens | `verificar_site.mjs`: o painel, a Central e as páginas de uso, sem nenhum escrito à mão; o `tokens.css` e os estilos do Âncora (`site.css`, `entrada.css`, `moldura.css`, `guias.css`, o aviso de cookies, o painel e a Central) só na escala de 8 tamanhos | bloqueia (os antigos saíram nas etapas 3 e 4 do refino, DEC-367) |
| As regras do Âncora refinado (DEC-367): a Figtree, o canto fora dos tokens, a sombra fora das três de flutuante (e a sombra de cartão), a animação acima de 250 ms, a borda suave das listas do painel e da Central, a margem do foco no `tokens.css` e o título de duas cores | `verificar_site.mjs` (nos estilos do Âncora; o título em todas as páginas; o canto também nas páginas de uso) | bloqueia |
| O que o Google, o Analytics e o Ads leem em cada página (título, descrição, canonical, robots, dados estruturados, títulos h1 a h3, links, Open Graph, as marcas `data-*`, as chamadas do Analytics e do Ads) e o `sitemap.xml` | `scripts/conferir/seo.mjs` do `rxsync-website`, dentro do `verificar_site.mjs`, contra a referência `scripts/dados/seo_referencia.json` (DEC-367) | bloqueia qualquer mudança; a mudança de propósito grava a referência de novo (`node scripts/conferir/seo.mjs --gravar`) no mesmo PR, dita no resumo |
| A velocidade (LCP e CLS) das páginas principais, antes e depois | `scripts/conferir/seo_velocidade.mjs` na Action "SEO e velocidade" do `rxsync-website`, com as capturas de 390, 820 e 1024 px no artefato (DEC-367) | bloqueia o que piorar além da margem e passar do limite "bom" da web.dev (LCP 2,5 s, CLS 0,1), ou o CLS que subir mais de 0,05 |
| Pesos, sombra, degradê, letra mínima, escuro pelo aparelho, "Reduzir movimento" | `verificar_site.mjs` (`conferirP12`, já era regra) | bloqueia |
| Contraste, alvos de 44 px, nada abaixo de 12 px, sem rolar para o lado | `painel_acessibilidade.mjs`, `site_celular.mjs` e os testes de tela (já eram regra) | bloqueia |
| Linguagem do CFM: "melhor", "garante", "100%", "nunca erra", "substitui a secretária", "sem risco de bloqueio", "aprovado pelo CFM" | `verificar_site.mjs`: o texto visível das páginas de venda e de cadastro do site, os textos do painel (os guias já eram conferidos); `verificar.mjs`: as frases fortes ("nunca erra", "substitui a secretária", "sem risco de bloqueio", "aprovado pelo CFM") nos workflows e nos SQL | bloqueia (no site, uma lista curta de exceções conferidas, como o "Qual fica melhor?" da conversa de exemplo) |
| Gráfico de pizza ou rosca | `verificar_site.mjs` (painel e Central) | bloqueia |
| Números tabulares e animação até 250 ms | `verificar_site.mjs` (`conferirP12`, já era regra) | bloqueia |

**Fica só na lista manual, e por quê:**
- **o fluxo e o lugar natural** (passo 1): é julgamento sobre o trabalho de quem usa; a máquina não sabe se a pessoa
  procuraria ali;
- **a árvore antes e depois e os toques**: o `painel_alcance.mjs` mede se tudo é alcançável, mas não sabe se a função
  é de uso diário, semanal ou rara (regras 4 e 7);
- **o molde e a ordem do molde**: a ordem é visual (o que vem antes), e as telas misturam blocos condicionais;
- **um aviso por vez no primeiro dia**: depende do estado da conta; só o teste do primeiro dia com os dados certos mostra;
- **texto sem jargão e o nome igual ao botão**: os nomes do dicionário mudam de frase para frase; a máquina confere os
  caminhos, não o sentido;
- **as fotos**: são para olho humano (hierarquia, peso visual).
- **abas só para visões, "‹ Voltar" e um assunto por página**: o `painel_alcance.mjs` já confere o voltar das telas de
  segundo nível; se uma aba é "visão" ou "assunto" é julgamento;
- **cartão dentro de cartão, uma coluna, densidade e um jeito de salvar**: dependem de como os blocos ficam na tela,
  e as telas montam blocos conforme o estado; vão nas fotos e na lista;
- **a ordem da P7 e uma chamada por página no site**: a ordem é de conteúdo; a chamada repetida no fim é a mesma;
- **"melhor", "garante" e "100%" nos e-mails e nas respostas do servidor**: aparecem com sentido legítimo ("o que
  poderia ter sido melhor" na pesquisa, "100%" da franquia, `width:100%` no HTML), então lá só as frases fortes
  bloqueiam e o resto fica na lista.

## Os erros que já aconteceram e não podem voltar

Das auditorias de [26/10](../auditorias/2026-10-26-pente-fino-rebranding.md),
[01/11 (fluxo e design)](../auditorias/2026-11-01-fluxo-e-design.md) e
[01/11 (pedidos do Jean)](../auditorias/2026-11-01-pedidos-do-jean.md):

1. **Botão importante no fim de uma lista longa, ou longe do que ele afeta.** "Mandar alerta de teste" ficou a 17.000 px do topo, no fim de Avisos
   (FD-23); "Buscar agora" numa aba longe do público que ele busca (PJ-05). Regra 1 e 4: a ação vai no cabeçalho ou no ⋯ do título.
2. **Avisos empilhados no primeiro dia.** Instalar, conectar, Primeiros passos, tour e aviso de privacidade na mesma tela
   (FD-01, FD-26, PJ-20, PJ-22). Regra 3.
3. **Nome no texto diferente do botão.** "Criar a senha" no e-mail e "Primeiro acesso: criar senha" no botão (FD-19);
   "Isentar a implantação" na janela de "Cancelar a cobrança da implantação" (FD-27); "Acrescentar" e "Adicionar"
   (FD-15). Regra 10 e o dicionário.
4. **Versão escrita diferente do link.** "versão 2026-10-v7" com o link para a v8 (FD-18). Regra 10: a versão vem de
   uma constante só.
5. **Função colada onde coube.** Recurso novo posto na primeira tela que tinha espaço, longe do lugar natural (a árvore
   da Central com uma seção de uso diário a 2 toques, PJ-29; seis ações rápidas na consulta, FD-08; a caixa da
   Implantação completa depois dos aceites, FD-33). Passo 1 do método: primeiro o lugar natural.
6. **Documento que descreve a tela velha.** O mapa e o CLAUDE.md citando telas e nomes que já tinham mudado (P-01 a
   P-10). Item 15 da lista: o mapa muda no mesmo par de PRs.
