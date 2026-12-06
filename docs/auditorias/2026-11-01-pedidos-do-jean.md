# Pedidos do Jean: prospecção, demonstrações, Central, tour e Google (01/11/2026)

**Pedido do Jean:** quatro grupos de pedidos (A prospecção e demonstrações, que ele usa nesta semana; B a Central; C o
tour do painel; D o site e o Google), com a mesma regra do rebranding: primeiro o fluxo das informações (o que a pessoa
precisa, em que ordem, onde é o lugar natural de cada coisa e quantos toques até chegar) e só depois o visual, que já
está definido (Âncora, `assets/ancora/tokens.css`, os 8 moldes da seção 9 do [`painel-novo.md`](../mapa/painel-novo.md)).

**Nesta etapa nada de código mudou.** Este relatório é o plano; as correções vêm depois da revisão.

**Base:**
- `rxsync` dae0da7 (Merge do #108, a auditoria de fluxo e design);
- `rxsync-sistema` a19ce5b (Merge do #236, a cobrança da clínica paga por Pix).

**Como foi feito:**
1. Li o `CLAUDE.md` dos dois repositórios, o `painel-novo.md` (dicionário, moldes, seção 9), o `central.md`, o
   `central-design.md`, o `marketing.md`, o `site.md`, o `jornadas.md` e as pesquisas P1, P7, P8, P12 e P13 do
   [`docs/front/plano.md`](../front/plano.md) (as regras que saíram delas estão na seção 11 do `painel-novo.md`).
2. Percorri o código: workflows 43 e 50 a 54, as funções da busca (`rx_prosp_busca_proxima` do `sql/055`,
   `rx_prosp_busca_gravar` do `sql/058`, `rx_prosp_padrao` do `sql/036`, `rx_prosp_tel` do `sql/032`), as telas da Central
   (`central/fonte/03_casca.js`, `08_prospeccao.js`, `09_demonstracoes.js`, `05_clientes.js`), o tour (`painel/tour.js`),
   os "Primeiros passos" de Hoje (`painel/fonte/06_hoje.js`), o aviso de cookies (`assets/consentimento.js`), os eventos
   da página inicial e do contratar, o `csp.mjs`, o `sitemap.xml` e o `robots.txt`.
3. Tirei 50 fotos com o n8n simulado dos testes de tela (nada saiu para a internet; dados inventados): a Central a
   820 px (iPad em pé) e 1180 px (iPad deitado) e o app da demonstração a 390, 820 e 1024 px. Pasta:
   [`fotos/2026-11-01-pedidos/`](fotos/2026-11-01-pedidos/).
4. Rodei a função de verdade da busca (`rx_prosp_busca_gravar`) num banco local com páginas no formato da SerpAPI, para
   ter números (A2). A chave da SerpAPI fica só no n8n; nenhuma busca real foi feita daqui.
5. Medi a página inicial num celular simulado (CPU 4 vezes mais lenta, rede 4G).
6. Para o Google, li a documentação oficial atual (as fontes estão em cada achado do D).

**Legenda:** **certo** · **ajustar** (com a correção) · **decisão do Jean** (com a recomendação) · **fora** (com destino).
Os achados vão de PJ-01 a PJ-44.

---

## A. Prospecção e demonstrações (prioridade: o Jean usa nesta semana)

### A1. O fluxo inteiro, do começo ao fim

**O fluxo de hoje (o primeiro uso, na ordem em que o Jean precisa):**

| Passo | O que precisa acontecer | Onde está hoje | Toques no iPad em pé (820 px) |
| --- | --- | --- | --- |
| 1 | Ligar a busca e a IA | Mais › Ajustes da Central (chaves "Busca no Google Maps" e "IA", nível 2) | 2 + rolar |
| 2 | Criar um número `prospec-` e ler o QR | Mais › Prospecção › Números | 3 |
| 3 | Criar o público (termos, cidades, filtros) | Mais › Prospecção › Públicos › "Novo público" | 4 |
| 4 | Buscar e conferir os contatos | público › "Buscar agora" (na aba Buscas) › voltar ao público › Contatos | 5 a 6 |
| 5 | Criar a campanha, o conjunto (público, número, entrega) e o anúncio | Prospecção › Campanhas › "Nova campanha" › … | 4 por camada |
| 6 | Ligar o disparo | Mais › Ajustes da Central ("Disparo de prospecção", nível 3) | 2 + rolar |
| 7 | Acompanhar | Prospecção › Leads, Conversas, Relatórios | 3 |
| 8 | Mandar uma demonstração a um lead | Mais › Demonstrações › "Novo link" (o PX- digitado à mão) | 3 |

**Na produção, as travas legais já estão liberadas:** `prosp_politica_v10`, `prosp_balanceamento` (`sql/034`) e
`demo_politica_v17` (`sql/057`) estão SIM. O que falta para usar nesta semana é só do Jean, pela Central: ligar a
busca, a IA, os links de demonstração e, por último, o disparo (seção "Fora do código").

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-01 | Prospecção e Demonstrações escondidas em "Mais" | **ajustar** | No iPad em pé, a barra da esquerda mostra Hoje, Clientes, Financeiro, Sistema e Mais. Prospecção leva 2 toques, Públicos 3 e a configuração de um público 5 ([foto](fotos/2026-11-01-pedidos/ipad-central-mais.jpg)). **Correção:** a árvore nova (B5) põe Prospecção e Demonstrações na barra: 1 toque. |
| PJ-02 | As 9 abas da Prospecção | **ajustar** | Campanhas, Públicos, Números, Leads, Conversas, Relatórios, Buscas, Regras e Custos. A 820 px, Regras e Custos ficam fora da tela, e é preciso rolar para o lado ([foto](fotos/2026-11-01-pedidos/ipad-prosp-campanhas.jpg)). A ordem não segue o trabalho: Campanhas vem antes de Números e Públicos, que são os passos 2 e 3. **Correção** (fluxo abaixo): 6 abas na ordem do trabalho. Buscas vai para dentro do público; Regras e Custos vão para "Ajustes da prospecção". |
| PJ-03 | Sem "primeiros passos" na Prospecção | **ajustar** | Quem começa não sabe a ordem: chaves em Ajustes, número, público, campanha, disparo. A tela inicial mostra os números de 7 dias zerados e "Precisa da sua atenção". **Correção:** enquanto faltar algo, a tela inicial da Prospecção mostra "Para começar". São 5 linhas, cada uma marcada pelo que o servidor já manda e levando à tela certa: busca e IA ligadas, um número conectado, um público com contatos, uma campanha com conjunto e anúncio, e o disparo ligado. É o mesmo padrão dos "Primeiros passos" de Hoje no painel. |
| PJ-04 | As chaves da prospecção ficam longe | **ajustar** | Ligar a busca, a IA e o disparo é em Mais › Ajustes da Central, numa lista de dezenas de chaves. **Correção:** em "Para começar" e no aviso "disparo travado", o interruptor da própria chave fica ali, com o mesmo nível (2 para busca e IA, 3 para o disparo). A ação do servidor é a mesma `ligar_chave`, e nada muda no banco. |
| PJ-05 | "Buscar agora" fica na aba Buscas, longe do público | **ajustar** | O Jean configura o público, sai dele, vai a Buscas, toca em "Buscar agora", volta ao público e abre Contatos. **Correção:** "Buscar agora" vira a ação principal do público (molde B, no alto). As últimas buscas desse público, com "por que caiu" (PJ-11), ficam num bloco do próprio público. |
| PJ-06 | "Páginas por busca" e "Créditos por busca" | **ajustar** | Os dois campos fazem quase a mesma coisa: o limite é o menor entre eles e a trava de 6. O padrão é 3 páginas e 10 créditos ([foto](fotos/2026-11-01-pedidos/ipad-prosp-publico-config.jpg)). **Correção:** sobra só "Páginas por busca (até 6)". Os créditos são consequência: 1 página = 1 crédito. |
| PJ-07 | O campo "Zoom (10 cidade a 18 quarteirão)" | **ajustar** | O zoom só vale com "Coordenadas" preenchidas: sem coordenadas, o `ll` vai vazio e o zoom não faz nada (`rx_prosp_busca_proxima`). Com coordenadas e zoom alto, a área fica pequena e vêm menos resultados (A2). **Correção:** o zoom só aparece quando há coordenadas, com a ajuda "Deixe 13 ou 14. Mais alto = área menor = menos médicos". |
| PJ-08 | Leads da prospecção e Demonstrações não se falam | **ajustar** | Para mandar uma demonstração a um lead, o Jean copia o PX- e vai a Mais › Demonstrações › Novo link, onde digita de novo a clínica e o médico. **Correção:** na tela do lead, a ação "Criar demonstração" abre o "Novo link" já com a clínica, a cidade e o PX- preenchidos. Na tela do link, o PX- leva de volta ao lead. |
| PJ-09 | "Os links estão desligados" sem o botão de ligar | **ajustar** | O aviso das Demonstrações manda ir a Ajustes ([foto](fotos/2026-11-01-pedidos/ipad-demos-link.jpg)). **Correção:** o aviso traz o interruptor "Ligar os links" (nível 2, a mesma `ligar_chave`). |
| PJ-10 | A tela do link da demonstração | **certo** | Link, "Copiar a mensagem" (principal), "Copiar o link", "Ver como o médico vê", e depois o uso, "Quero conversar" e o escopo: molde B, na ordem do trabalho. |
| PJ-11 | "Por que caiu" das buscas | **ajustar** | As contagens de cada busca existem (achados, telefone fixo, nota, avaliações, rede, repetido…), mas aparecem numa linha de texto corrido na aba Buscas ([foto](fotos/2026-11-01-pedidos/ipad-prosp-buscas.jpg)). **Correção:** no bloco de buscas do público, uma linha por busca: "achados 60 · entraram 18" e, ao tocar, a lista dos motivos com números, do maior para o menor. |
| PJ-12 | Leads, Conversas, Relatórios, Números e o "Sinal de vida" | **certo** | Cada tela no molde certo (A, C, B), com "Precisa da sua atenção" na tela inicial. |

**O fluxo proposto (Prospecção, 6 abas na ordem do trabalho):**

```
Prospecção
├─ Início ........ "Para começar" (até tudo pronto) · Precisa da sua atenção · números de 7 dias · sinal de vida · campanhas
├─ Públicos ...... lista › público (Contatos | Configuração | Buscas, com "Buscar agora" no alto)
├─ Campanhas ..... campanha › conjunto › anúncio
├─ Leads ......... lista › lead ("Criar demonstração")
├─ Conversas
└─ Números ....... os números prospec- e o QR
   ⋯ Mais ......... Relatórios · Regras · Custos (Ajustes da prospecção)
```

Ficam 6 abas visíveis a 820 px, sem rolar. Relatórios, Regras e Custos são de uso semanal ou raro e ficam no "Mais" da
própria Prospecção (o mesmo "Mais ▾" do molde A).

**O design depois:** nada novo no Âncora. "Para começar" é a lista dos "Primeiros passos" do painel, o interruptor é o
mesmo das chaves e o bloco de buscas é uma lista do molde B.

### A2. Por que a busca acha só 15 a 18 médicos

**Como a busca funciona (código de hoje):**
1. O workflow 50 roda a cada 30 segundos e pede **uma página** à SerpAPI (`engine=google_maps`, `type=search`,
   `q="<termo> em <lugar>"`, `start` = 0, 20, 40…; com coordenadas, `ll=@lat,lng,<zoom>z`). Cada página traz até **20**
   negócios, e cada página gasta 1 crédito.
2. **A página seguinte só é pedida se a anterior veio cheia** (20 resultados brutos). Se vierem 19 ou menos, a busca
   acaba ali, mesmo com "Páginas por busca" em 6 (`rx_prosp_busca_gravar`: `v_qtd >= 20`).
3. O limite de páginas é o menor entre "Páginas por busca" (padrão 3), "Créditos por busca" (padrão 10) e a trava
   `paginas_max` (6). Ou seja, no máximo **120 negócios** por termo e lugar, e 60 no padrão. A SerpAPI recomenda parar no
   `start` = 100, a página 6 ([SerpAPI, Google Maps API](https://serpapi.com/google-maps-api)).
4. O banco descarta o que não passa nos filtros (padrão de `rx_prosp_padrao('publico')`, `sql/036`). O negócio
   descartado só é contado, nunca guardado:
   - **telefone fixo** (10 dígitos, sem o 9): sempre descartado, a não ser que o "site" do Maps seja um link `wa.me`;
   - **sem telefone**;
   - **sem nota**: "sem_nota = descartar" no padrão;
   - **nota** fora de 4,0 a 5,0;
   - **menos de 10 avaliações**;
   - **fechado**;
   - **categoria**;
   - **palavras que excluem** ("hospital", "rede", "franquia", "UBS", "SUS", "prefeitura", "laboratório");
   - **rede** (o mesmo nome em 3 endereços ou mais);
   - **concorrente**;
   - **repetido** (o mesmo telefone na página, como num consultório com vários médicos);
   - **outro fuso**;
   - **já abordado** por outra campanha em 60 dias;
   - **pontuação** abaixo de 50.

**O teste (banco local, a função de verdade):**

| Teste | O que entrou | O que a função fez |
| --- | --- | --- |
| 1. Uma página cheia (20 negócios) do jeito que costuma vir numa busca de "médico em Florianópolis": consultórios com celular, com fixo, sem nota, com poucas avaliações, um hospital, um laboratório, uma rede com 3 endereços, dois médicos com o mesmo telefone e um de outra cidade | 20 | **6 entraram no público.** Descartados: telefone fixo 4, rede 3, nota 2 (uma sem nota, outra 3,6), palavra 2 (hospital, laboratório), sem telefone 1, repetido 1, avaliações 1 (4 avaliações). Um fixo com `wa.me` no site entrou pelo `wa.me`. A busca seguiu para a página 2 (veio cheia). |
| 2. Uma página com 17 negócios, todos bons (o que acontece com zoom alto, área pequena) | 17 | **17 entraram, e a busca terminou na página 1**, mesmo com 6 páginas permitidas ("feita", 1 de 6). |

**A explicação dos 15 a 18:**
- **O mais provável é o teste 2:** a primeira página voltou com menos de 20 e o banco entendeu que "acabou". Isso
  acontece com zoom alto (16 a 18, "quarteirão") e coordenadas, e às vezes o Google Maps devolve menos de 20 mesmo havendo
  mais. Por isso, "o máximo de quadras e de páginas" não muda nada: mais zoom = área menor = menos resultados = a
  paginação para na página 1.
- **Quando a primeira página vem cheia**, os filtros do padrão cortam muito em busca de médicos. Telefone fixo, sem
  nota e menos de 10 avaliações são comuns em consultório médico (bem mais que em dentista, o público para o qual os
  padrões foram pensados). No teste 1, de cada 20 entraram 6: 3 páginas (60) dão cerca de 18.
- **Como o Jean confere qual dos dois foi:** em Prospecção › Buscas, cada busca mostra "1 de 3 páginas" e a linha das
  contagens ("achados 17 · novos 17" é o caso 2; "achados 60 · telefone fixo 20 · nota 9 · avaliações 8…" é o caso 1).

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-13 | A paginação para quando a página vem com menos de 20 | **ajustar** | **Correção:** o 50 passa a usar o que a própria SerpAPI diz: a resposta traz `serpapi_pagination.next` quando há mais páginas (conferir no primeiro uso real; o formato fica no ponto de atenção 8 do `marketing.md`). A busca segue enquanto houver próxima e o limite deixar, e para quando a página vier vazia. |
| PJ-14 | Zoom sem coordenadas não faz nada; zoom alto corta resultados | **ajustar** | É o PJ-07. A cidade já vai no `q` ("médico em Florianópolis"), e a SerpAPI diz que o `ll` não garante resultados dentro da área. **Correção:** coordenadas e zoom ficam em "Avançado". Para cobrir uma cidade grande, o caminho é pôr **bairros** em "Cidades ou bairros" (cada bairro é uma busca de até 120) e **especialidades** em "Termos" ("cardiologista", "dermatologista"…), não aumentar o zoom. |
| PJ-15 | Os filtros padrão são de dentista | **decisão do Jean** | Telefone fixo descartado, sem nota descartado e no mínimo 10 avaliações cortam a maioria dos médicos. **Recomendação:** um modelo "Médicos" no "Novo público" com avaliações mínimas 0, sem nota "aceitar (pontua menos)" e nota mínima 4,0 só para quem tem nota. Para o fixo, a decisão 1 (abaixo). |
| PJ-16 | O fixo com WhatsApp Business | **decisão do Jean** | Muitos consultórios usam WhatsApp Business no número fixo. Hoje o fixo é descartado, a não ser que o site seja `wa.me`. **Recomendação:** a opção "Telefone fixo: descartar \| conferir no WhatsApp". "Conferir" usa a Evolution (o 54, pelo número `prospec-` conectado) para perguntar se o número tem WhatsApp, e só entra quem tem. Custo zero, mas depende de um número conectado. |
| PJ-17 | A explicação na tela | **ajustar** | Ao lado de "Páginas por busca": "Cada página traz até 20 negócios do Google Maps e gasta 1 crédito. A busca para quando o Google não tiver mais." É o PJ-11 na prática. |

### A3. O app da clínica de demonstração contra a P1 e a P12

O app do paciente é a "cara" da clínica (a cor e o nome dela). Por isso, ele não usa o Âncora inteiro (o `CLAUDE.md` tira
o app do paciente do `demo/clinica/comum/ancora.css`). As regras da P1 valem: contraste, 16 px no corpo, alvos de 44 px
e nenhum texto abaixo de 12 px. O teste `demo_clinica_telas.mjs` já confere isso em 360, 390, 430, 820 e 1440 px e
passa. Os achados abaixo são de **disposição** (a P13), vistos nas fotos.

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-18 | A barra de cima muda de cor | **ajustar** | Na entrada e na central da demonstração, a barra é branca; no app, ela é preta ([390](fotos/2026-11-01-pedidos/demo-390-app-inicio.jpg), [820 entrada](fotos/2026-11-01-pedidos/demo-820-entrada.jpg)). A P12 diz "branco predominante; escuro só pela escolha da pessoa". **Correção:** a barra da demonstração fica sempre branca (a do `comum/ancora.css`); o app do paciente continua com a cor da clínica dentro da moldura. |
| PJ-19 | No celular, o nome da clínica aparece cortado duas vezes | **ajustar** | A 390 px, a barra da demonstração ocupa duas linhas ("Instituto B…" e as 5 abas), e logo abaixo o cabeçalho do app repete "Instituto Bem Estar Integ…". **Correção:** a 390 px, a barra da demonstração mostra só "Demonstração" e as abas, porque o nome já está no app. |
| PJ-20 | O aviso de privacidade cobre a ação principal | **ajustar** | Na primeira visita, o aviso fica por cima de "Registrar refeição" (390) e de "Você já viu 0 de 3" (390, entrada) até tocar em "Entendi". **Correção:** a 390 px, o aviso vira uma faixa de 2 linhas no rodapé, com "Entendi" à direita, e a página reserva esse espaço (sem cobrir conteúdo). |
| PJ-21 | No iPad e no computador, o app fica numa moldura de celular | **ajustar** | A 820 e a 1024 px, o app aparece num celular de 400 px no meio da tela, com mais da metade vazia ([1024](fotos/2026-11-01-pedidos/demo-1024-app-inicio.jpg)). Dentro da moldura, "kcal" e "mL" quebram para a linha de baixo, e a barra de baixo do app fica por cima dos cartões "Pontos de hoje" e "Sono". **Correção:** a moldura fica (é o celular do paciente, faz sentido mostrar assim), mas com 430 px de largura e com o espaço da barra de baixo reservado (nada por baixo dela). "1.195 de 1.500 kcal" fica numa linha só, com a unidade junto. Ao lado da moldura, a 1024 px, entra uma coluna "O que o paciente faz aqui" com 3 linhas por tela, que hoje só está no Manual. |
| PJ-22 | O tutorial da central e o aviso de privacidade ao mesmo tempo | **ajustar** | Na central da demonstração, o "1 de 7" do tutorial e o aviso de privacidade aparecem juntos ([foto](fotos/2026-11-01-pedidos/demo-1024-demo-central.jpg)). **Correção:** o tutorial espera o "Entendi". |
| PJ-23 | A entrada da demonstração ("Dra. Helena, este app já está com a sua marca") | **certo** | Uma ação principal ("Abrir o app do paciente"), uma secundária e o progresso "Você já viu 0 de 3": molde F. |

---

## B. Central

### B4. Excluir uma clínica e editar tudo

**O fluxo de hoje:**
- Não há "excluir".
- Para uma clínica de verdade, o caminho é Ações › "Agendar cancelamento" (nível 3). O workflow 31 cancela no dia e,
  15 dias depois, chama `rx_clinica_apagar`, que apaga agenda, pacientes, médicos, FAQ, pagamentos, integrações e o
  resto. O cadastro fica com a situação "Dados apagados", e os identificadores saem 5 anos depois (DEC-168). O registro
  do aceite (`aceites_registro`, `aceites_documentos`) fica como prova do contrato.
- Para as clínicas de teste, que são muitas, nada disso faz sentido: elas ficam na lista para sempre.
- Editar: a ficha edita a empresa, a assistente, as configurações e os recursos (nível 1 ou 2), com as mesmas regras
  do painel. Plano, preço, cobrança, situação e teste têm ações próprias, com nível. O que não tem edição na Central:
  o e-mail de login do dono, o `cliente_id`, a modalidade e a marca "interna".

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-24 | Excluir uma clínica de teste (interna) | **ajustar** | **Fluxo proposto:** ficha › Ações › no fim, separado por uma linha, "Excluir a clínica" (cor de perigo). Para a interna: **nível 3** (digitar o nome da clínica e a senha, se a última passou de 12 horas). Apaga na hora, sem esperar o fim do contrato: `rx_clinica_apagar` mais o cadastro, os usuários do painel, as sessões, a fila de pedidos ao Asaas e a foto. O que fica fora do banco sai pelo mesmo caminho que o 31 já usa no "apagar_dados": a instância da Evolution, a caixa do Chatwoot e o cliente no Asaas sandbox. O registro da Central guarda só o código e a data. |
| PJ-25 | Excluir uma clínica de verdade | **decisão do Jean** | A LGPD e os Termos pedem os 15 dias do fim do contrato e a guarda do aceite e do cadastro por 5 anos. **Fluxo proposto:** o mesmo "Excluir a clínica" mostra, para a clínica de verdade, o que vai acontecer ("Encerra o contrato hoje; os dados de atendimento saem em 15 dias; o cadastro e o aceite ficam 5 anos, por lei") e faz o "Encerrar hoje" (o `cancelamento_agendar` com a data de hoje, nível 3). **Recomendação:** não haver "apagar na hora" para clínica de verdade; o pedido do titular continua com a exclusão do painel (DEC-114). |
| PJ-26 | Marcar uma clínica como teste | **decisão do Jean** | As clínicas de teste que o Jean criou pelo site não estão marcadas como internas. **Fluxo proposto:** Ações › "É uma clínica de teste" (nível 3), só para quem **nunca pagou** (sem "Último pagamento", sem combinado de pagamento e sem cobrança paga na foto). Ao marcar, ela sai dos números e passa a poder ser excluída na hora. |
| PJ-27 | Excluir várias de uma vez | **ajustar** | Clientes › filtro "Teste (interna)" › "Selecionar" › "Excluir as selecionadas", com nível 3 digitando "EXCLUIR" e o número de clínicas. Só aparece no filtro de internas. |
| PJ-28 | "Editar tudo" | **ajustar** | Na ficha › Cadastro, entram o e-mail de login do dono (nível 3, com e-mail ao endereço antigo e ao novo) e a modalidade (só para interna). O `cliente_id` continua sem edição: ele está nas consultas, nos avisos e nos links. A interna pode ter todas as edições em nível 1. |

**O design depois:** "Excluir a clínica" é a ação de perigo do molde B (a última do menu Ações, longe da principal, como
a P1 pede para ação destrutiva). A janela é a mesma do nível 3 que a Central já usa.

### B5. A navegação da Central: a árvore nova

**Hoje:** no computador e no iPad deitado (1024 px ou mais), o menu da esquerda mostra tudo, em 4 grupos. No iPad em
pé (768 a 1023 px), o Jean vê Hoje, Clientes, Financeiro, Sistema e Mais; no celular, o mesmo na barra de baixo. Tudo o
mais está numa gaveta "Mais" com 13 linhas (Crescimento, Métricas, Uso, Avisos, Agregados, Prospecção, Demonstrações,
Segurança, API, Ajustes, Aparência e Sair). O que o Jean usa toda semana (Prospecção, Demonstrações, Avisos) fica a 2
toques, e "Saúde do sistema", que é para quando algo quebra, fica a 1 toque.

**Como os bons softwares de administração fazem:**
- **Stripe, Shopify e Linear:** um menu lateral com o que se usa todo dia no alto, as áreas raras agrupadas embaixo e
  os ajustes no fim.
- **iPad (HIG da Apple):** a barra lateral mostra as seções principais (5 a 7), e uma lista "Mais" guarda as raras.
- **P13:** no máximo 2 níveis até qualquer tela.

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-29 | O que fica visível no iPad em pé e no celular | **decisão do Jean** | **Recomendação:** no iPad em pé, 6 itens e Mais (Hoje, Clientes, Prospecção, Demonstrações, Avisos, Financeiro). No celular, 4 e Mais (Hoje, Clientes, Prospecção, Avisos), porque a barra de baixo não comporta 7. |
| PJ-30 | Saúde do sistema na barra | **ajustar** | Ela sai da barra e vai para "Mais › Sistema". O contador de falhas continua no Hoje ("Precisa da sua atenção" já aponta para ela). |
| PJ-31 | A gaveta "Mais" com 13 linhas | **ajustar** | Fica com 3 grupos curtos: **Análise** (Crescimento, Métricas, Uso e limites, Agregados), **Sistema** (Saúde do sistema, Segurança, API Enterprise, Ajustes da Central) e **Conta** (Aparência, Sair). |
| PJ-32 | A ordem do menu lateral (computador e iPad deitado) | **ajustar** | A mesma ordem: Operação (Hoje, Clientes, Financeiro, Avisos), Vendas (Prospecção, Demonstrações), Análise e Sistema. "Marketing" vira **"Vendas"**, que é o que o Jean faz ali. |

**A árvore nova (áreas, telas e caminhos):**

```
Central RXSync
├─ Hoje                               (barra · 1 toque)
├─ Clientes                           (barra · 1)
│  └─ ficha: Visão geral | Cobrança | Plano e recursos | Cadastro | Histórico · Ações ▾ (… · "Excluir a clínica")
├─ Prospecção                         (barra · 1)
│  └─ Início | Públicos | Campanhas | Leads | Conversas | Números · Mais ▾ (Relatórios, Regras, Custos)
├─ Demonstrações                      (barra · 1)
│  └─ lista › link (› visita) · "Novo link"
├─ Avisos                             (barra · 1; no celular também)
├─ Financeiro                         (barra no iPad · 1; no celular, Mais › Financeiro · 2)
└─ Mais
   ├─ Análise:  Crescimento · Métricas · Uso e limites · Agregados de pacientes
   ├─ Sistema:  Saúde do sistema · Segurança · API (Enterprise) · Ajustes da Central
   └─ Conta:    Aparência · Sair
```

| Tela | Toques hoje (iPad em pé) | Toques na árvore nova |
| --- | --- | --- |
| Prospecção | 2 | 1 |
| Um público | 4 | 3 (Prospecção › Públicos › o público) |
| Demonstrações | 2 | 1 |
| Avisos | 2 | 1 |
| Saúde do sistema | 1 | 2 (o Hoje avisa quando há falha) |

**O que muda no código:** só a lista `SECOES` de `central/fonte/03_casca.js` (grupo e um campo novo, "barra": quem fica
visível) e a gaveta "Mais". As rotas (`#prospeccao`, `#demonstracoes`…) não mudam, então os caminhos escritos nos avisos
e na `caminhos_validos.json` continuam valendo. O `painel_alcance.mjs central --gravar` grava a lista de novo no mesmo
PR.

---

## C. O tour da primeira entrada no painel

**Hoje** (`painel/tour.js`, DEC-178): 13 paradas em 6 telas, cada uma explicando **um pedaço da tela** ("Aqui fica o
estado da assistente…", "A lupa acha telas…"). O que falta é o **o que fazer**. O primeiro dia da clínica (jornada 1 do
`painel-novo.md`) tem 4 tarefas que já são os "Primeiros passos" de Hoje: WhatsApp conectado, mandar "oi" do próprio
celular, horários conferidos e lembretes ligados. O tour não fala deles. Faltam também a equipe e "Precisa de você",
que são as primeiras coisas do dia a dia.

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-33 | O tour ensina a tela, não o trabalho | **ajustar** | **Proposta:** um tour **por tarefa**, na ordem do primeiro dia, com no máximo 2 paradas por tela, e que leva de uma tela à outra pelos "Primeiros passos". Cada parada termina com o que fazer ("Toque em…"). |
| PJ-34 | As paradas que explicam o óbvio | **ajustar** | Saem: "A lupa acha telas…", "Os números dos últimos 30 dias…", "Escolha ver o dia, a semana ou a lista…" e "Toque num paciente…". Pela P1 (reconhecimento, não lembrança), o que está escrito no botão não precisa de tour. |
| PJ-35 | O tour e os "Primeiros passos" brigam pelo mesmo espaço | **ajustar** | O tour de Hoje passa a apontar para os "Primeiros passos" e termina ali. Cada passo, ao ser tocado, abre a tela com a parada daquela tarefa. Feito o passo, a linha fica "Feito" (como hoje). |

**Os textos do tour novo** (cada linha é uma parada: onde aparece › o que aponta › o texto; os botões continuam
"Continuar", "Ver depois" e "Pular"):

1. **Hoje** › os "Primeiros passos" › "Bem-vinda ao painel. Faltam 4 coisas para a assistente atender bem os seus
   pacientes. Vamos na ordem: toque na primeira."
2. **Conta › WhatsApp da clínica** › o estado da conexão › "Este é o WhatsApp que a assistente usa. Se aparecer
   'Conectar', leia o QR com o celular da clínica, em Aparelhos conectados."
3. **Hoje** › o estado da assistente › "Agora o teste de verdade: do seu celular, mande 'oi' para o WhatsApp da clínica.
   Em segundos ela responde, e aqui aparece 'Atendendo'."
4. **Agenda › Horários › Horários de atendimento** › a grade › "A assistente só marca dentro destes horários. Confira os
   dias e o intervalo de almoço. Feriados ficam em Agenda › Horários › Feriados."
5. **Assistente › Mensagens automáticas** › os lembretes › "Ligue os lembretes de consulta: o paciente recebe uma
   mensagem 24 horas e 2 horas antes, pedindo a confirmação. Isso ajuda a reduzir faltas."
6. **Assistente** › "O que ela sabe" › "Tudo o que ela responde vem daqui: preços, convênios, endereço e as perguntas
   frequentes do seu formulário. Mudou algo na clínica? Mude aqui; vale na hora." (aponta para o bloco "O que ela sabe"
   da tela Assistente; o caminho completo é Assistente › O que ela sabe › Informações extras)
7. **Hoje** › "Precisa de você" › "Quando um paciente pede para falar com uma pessoa ou tem urgência, aparece aqui e no
   celular de avisos. Toque, resolva no WhatsApp e marque como visto."
8. **Agenda** › "Nova consulta" › "As consultas que ela marca aparecem sozinhas. Paciente ligou na recepção? Marque aqui."
9. **Conta › Pessoas › Equipe** › "Convidar" › "Por último, convide a secretária: ela entra com o e-mail dela e vê a
   agenda e os pacientes, sem a parte de plano e pagamento."

São 9 paradas no total, contra as 13 de hoje. Pacientes não tem parada no primeiro dia: a lista começa vazia e se
enche sozinha. Os caminhos dos textos (Agenda › Horários › Feriados, Conta › Pessoas › Equipe, Assistente ›
Mensagens automáticas) precisam constar na `caminhos_validos.json`; o `verificar_site.mjs` confere no PR. "Rever o
tour" continua em Conta › Ajuda.

**O design depois:** o cartão do tour não muda (o `painel/tour.css` de hoje, no canto, sem bloquear a tela).

---

## D. O site e o Google (Google Ads em breve e SEO)

### D7a. Google Analytics: eventos e conversões

**Hoje:**
- O GA4 (`G-G5ZS8DRHNM`) só carrega depois de "Aceitar" no aviso de cookies. Sem escolha ou com "Só os necessários",
  nada vai ao Google (`assets/consentimento.js`, DEC-112).
- O `?ref=` e o `?t=` nunca vão ao Google; o resto da query vai (as UTMs e o gclid continuam no endereço).
- Os eventos de hoje:
  - página inicial: `click_cta`, `iniciar_teste`, `click_cta_plano`, `trocar_ciclo`, `click_cta_form`, `abrir_chat_demo`,
    `generate_lead` (formulário **e** começo do mini teste), `usar_calculadora`, `scroll_depth`, `mini_teste_inicio`,
    `mini_teste_mensagem`, `mini_teste_limite`, `mini_teste_agendou`;
  - contratar: `checkout_etapa_N`, `link_pagamento_exibido`, `pagamento_confirmado_na_pagina`, `teste_registrado`,
    `contratacao_registrada`.

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-36 | Os nomes dos eventos | **ajustar** | O Google recomenda nomes fixos para o funil, que alimentam os relatórios prontos ([Recommended events](https://developers.google.com/analytics/devguides/collection/ga4/reference/events), [Recommended events, ajuda](https://support.google.com/analytics/answer/9267735)). **Correção** (os eventos de hoje continuam, para não quebrar os relatórios; estes vêm junto): <br>• "Testar a assistente" (o mini teste começou) → só `mini_teste_inicio`; sai o `generate_lead` dele, que hoje infla os leads; <br>• formulário de contato → `generate_lead`; <br>• contratação iniciada (etapa 1 do contratar) → `begin_checkout` com `value` (preço do plano) e `currency: "BRL"`; <br>• teste criado → `sign_up` com `method: "teste_7_dias"`; <br>• contratação concluída (paga) → `purchase` com `value` e `transaction_id` = o código da contratação, sem dado pessoal. |
| PJ-37 | Os eventos-chave (conversões) | **ajustar** (fora do código) | No GA4, marcar como **evento-chave** `sign_up` e `purchase` (e, se quiser, `begin_checkout`). Só eventos-chave podem ir ao Google Ads ([Set up a key event](https://support.google.com/analytics/answer/12966437)). |
| PJ-38 | A origem do clique (gclid e UTMs) se perde | **ajustar** | O GA só lê o endereço da página em que a pessoa tocou em "Aceitar". Quem chega pelo anúncio e aceita na página seguinte perde o gclid e as UTMs. A contratação não guarda a origem (só o `?ref=` da prospecção). **Correção:** ao abrir a página, guardar na aba (sessionStorage, como o `rx_ref`) o `gclid` e as `utm_*` do endereço de chegada. Quando o GA carregar, usar esse endereço de chegada na primeira página vista. Na contratação, mandar ao workflow 20 só a **origem** (`utm_source`, `utm_medium`, `utm_campaign`; nunca o gclid), para a Central mostrar "Google Ads" no Crescimento. O Google pede que o site não perca o gclid ([About auto-tagging](https://support.google.com/google-ads/answer/3095550)). |
| PJ-39 | O aviso de cookies sem o "Consent Mode" do Google | **decisão do Jean** | Hoje, quem não aceita some da medição, e o Google Ads não sabe que a pessoa não aceitou. O Consent Mode v2 tem dois jeitos ([Consent mode overview](https://developers.google.com/tag-platform/security/concepts/consent-mode), [Set up consent mode](https://developers.google.com/tag-platform/security/guides/consent), [Google Ads: About consent mode](https://support.google.com/google-ads/answer/10000067)): <br>• **básico:** nada carrega antes do "Aceitar", como hoje, mais o aviso de consentimento ao Google; <br>• **avançado:** a tag carrega antes e manda sinais sem cookie de quem recusou, e o Google estima as conversões perdidas. <br>**Recomendação:** o **básico** (`gtag('consent', 'default', …)` negado antes de tudo e `update` no "Aceitar"). Fica igual à LGPD de hoje e à Política v20, que diz "só se você aceitar". O avançado manda dado de quem recusou e pediria mudar a Política. |

### D7b. O que falta para medir conversão no Google Ads

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-40 | Tag do Google Ads e CSP | **certo** (com o caminho recomendado) | O caminho mais simples: **importar no Google Ads os eventos-chave do GA4**. Não precisa de tag nova no site, nem de mudar a CSP, nem de serviço pago. Precisa só de vincular o GA4 ao Ads e ligar a codificação automática ([Create conversions from GA key events](https://support.google.com/google-ads/answer/10632359), [Create conversions from GA events](https://support.google.com/google-ads/answer/2375435)). As conversões importadas entram como "secundárias", e para usar nos lances é preciso marcar como principal no Ads. Se um dia o Jean quiser a tag do Ads direto (`AW-…`), a CSP precisa dos endereços da [lista do Google](https://developers.google.com/tag-platform/security/guides/csp) (googleadservices.com, googleads.g.doubleclick.net, google.com e os de cada país); isso fica fora (tabela "O que fica fora"). |

### D7c. A página que vai receber o anúncio

**A medida:** a página inicial num celular simulado (390 px, CPU 4 vezes mais lenta, 4G) teve o maior elemento da
tela (LCP) em **0,78 s**, o primeiro conteúdo em 0,58 s, nada mudando de lugar (CLS 0), 197 KB e 8 pedidos. O Google
avalia a página do anúncio pela relevância, por se é fácil de usar no celular, pela velocidade e por cumprir o que o
anúncio prometeu ([About Quality Score](https://support.google.com/google-ads/answer/6167118), [Optimize your ads and landing pages](https://support.google.com/google-ads/answer/6238826)).

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-41 | Velocidade no celular | **certo** | Sem imagens pesadas e com estilo e script na própria página; está bem abaixo dos 2,5 s que o Google considera bons. |
| PJ-42 | Uma chamada só | **decisão do Jean** | A página inicial tem várias chamadas ao mesmo tempo: "Testar a assistente", "7 dias grátis", os 3 planos, o formulário e o chat. A P7 pede uma chamada principal na página de anúncio. **Recomendação:** uma página de anúncio própria (`/assistente-whatsapp-clinica/`), no mesmo visual. Ela teria o título ligado à busca ("Secretária virtual no WhatsApp para clínicas"), o mini teste, "7 dias grátis, sem cartão" como **a** chamada, 3 provas curtas e as Dúvidas. Sem menu e sem os planos completos (um link "Ver os planos"). Com `noindex`, para não competir com a página inicial no Google. |

### D7d. SEO (P8)

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| PJ-43 | Título, descrição, canônica, dados estruturados, sitemap e robots | **certo** com 2 ajustes | Hoje já existem: o título "Secretária virtual com IA no WhatsApp para clínicas \| RXSync", a descrição com o preço e o teste grátis, a canônica, os dados estruturados (`Organization`, `WebSite` e `SoftwareApplication` com as ofertas), o `sitemap.xml` com os guias e o `robots.txt` apontando para ele. **Ajustes:** (1) o `lastmod` do `sitemap.xml` está em 24/10 para a página inicial, que mudou depois; o `verificar_site.mjs` passa a avisar quando uma página do sitemap muda e o `lastmod` não ([Build and submit a sitemap](https://developers.google.com/search/docs/crawling-indexing/sitemaps/build-sitemap)). (2) O `SoftwareApplication` não tem nota (`aggregateRating`), e por isso não ganha o destaque de estrelas. **Fica assim**: nota inventada vai contra as regras do Google e do CFM. |
| PJ-44 | Search Console | **ajustar** (fora do código) | Não há sinal no repositório de que o domínio está verificado. **Passo do Jean:** a propriedade de **Domínio** `rxsync.com.br`, verificada por um registro TXT no DNS, e o envio do `sitemap.xml` ([Add a property](https://support.google.com/webmasters/answer/34592), [Verify ownership](https://support.google.com/webmasters/answer/9008080), [Sitemaps report](https://support.google.com/webmasters/answer/7451001)). |

**Resumo:** 44 achados: 6 **certos** (PJ-10, 12, 23, 40, 41 e 43), 31 para **ajustar** (2 deles são passos fora do
código: PJ-37 e PJ-44) e 7 com **decisão do Jean** (PJ-15, 16, 25, 26, 29, 39 e 42). O bloco de decisões tem 8 itens:
os 7 e a conversão principal do Google Ads (PJ-36 e PJ-37).

---

## Fim: o plano das correções

Seis PRs depois deste, em ordem. **A primeiro**, porque o Jean usa nesta semana. Mudanças de servidor entram antes da tela
que depende delas.

| Ordem | PR | Repositório | O que entra | O que o Jean confere |
| --- | --- | --- | --- | --- |
| 0 | **Este relatório e o mapa** | `rxsync-sistema` | Este arquivo, as fotos e as correções do mapa (abaixo) | Ler as decisões |
| 1 | **A · A busca que pagina e os filtros de médico** | `rxsync-sistema` | Pede antes a cópia nova do n8n. **Workflow 50:** "Reduzir resultados" lê o `serpapi_pagination.next` (PJ-13). **Um SQL novo:** <br>• a busca segue enquanto houver próxima página; <br>• "Créditos por busca" deixa de limitar a página (PJ-06); <br>• o modelo "Médicos" e a opção do fixo, se o Jean decidir (PJ-15, PJ-16); <br>• "Conferir no WhatsApp" pelo 54 (PJ-16), se aprovado. <br>Mais cenários com uma página de 17 e outra de 20 e o mapa (`marketing.md`). | Em Prospecção › Buscas, uma busca de "médico" em Florianópolis passa da página 1. Achados e entrados mostram de onde vem a diferença. |
| 2 | **A · Prospecção e demonstrações na Central e no app da demonstração** | `rxsync` | **Central:** <br>• as 6 abas na ordem do trabalho e "Mais ▾" (PJ-02); <br>• "Para começar" (PJ-03), com os interruptores (PJ-04); <br>• "Buscar agora" e o bloco de buscas no público, com o "por que caiu" (PJ-05, PJ-11, PJ-17); <br>• o zoom em "Avançado" (PJ-07, PJ-14); <br>• "Criar demonstração" no lead (PJ-08); <br>• "Ligar os links" no aviso (PJ-09). <br>**Demonstração:** PJ-18 a PJ-22. <br>Fotos a 390, 820 e 1024, e a lista de caminhos gravada de novo. | O caminho da tabela A1 de novo, contando toques; o app da demonstração no iPad e no celular. |
| 3 | **B · Excluir e editar clínicas (servidor)** | `rxsync-sistema` | Pede antes a cópia nova do n8n. **Um SQL novo:** <br>• a ação `cliente_excluir` (interna: na hora; de verdade: "Encerrar hoje"); <br>• `cliente_marcar_teste`, só para quem nunca pagou; <br>• o e-mail de login do dono e a modalidade editáveis; <br>• os níveis no `rx_central_niveis`. <br>**Workflow 31:** o "apagar já" da interna reaproveita o "apagar_dados" (Evolution, Chatwoot e Asaas sandbox). <br>Mais o teste de SQL, o mapa (`central.md`, `clientes.md`) e a DEC nova. | — (sem tela ainda) |
| 4 | **B · A Central nova: a árvore e o excluir** | `rxsync` | A lista `SECOES` e a gaveta "Mais" (PJ-29 a PJ-32). "Excluir a clínica" e "É uma clínica de teste" no Ações (PJ-24 a PJ-26). Seleção na lista de internas (PJ-27). Os campos novos do Cadastro (PJ-28). A lista de caminhos gravada e copiada para o `rxsync-sistema` (no PR 3). | No iPad em pé: Prospecção, Demonstrações e Avisos a 1 toque. Excluir uma clínica de teste. |
| 5 | **C · O tour novo** | `rxsync` | `painel/tour.js` com as 9 paradas por tarefa e a ligação com os "Primeiros passos" (PJ-33 a PJ-35). Mais o `painel_tour.mjs` atualizado e o `painel-novo.md` (seção 13), num PR de mapa junto do PR 6. | Uma conta nova: o tour leva pelos 4 primeiros passos, a agenda e a equipe. |
| 6 | **D · Google Analytics e a página do anúncio** | `rxsync` (e o workflow 20, se a origem for gravada) | Os eventos recomendados (PJ-36), o gclid e as UTMs guardados na aba (PJ-38), o Consent Mode básico (PJ-39), a página do anúncio (PJ-42), se aprovada, e o aviso do `lastmod` (PJ-43). A origem na contratação pede o workflow 20 e um SQL (coluna `origem_campanha`), num PR no `rxsync-sistema` antes deste. | No GA4 › Tempo real: `begin_checkout`, `sign_up` e `purchase` aparecem numa contratação de teste (sandbox). |

**Merge:** 0 → 1 → 2 → 3 → 4 → 5 → (o PR do workflow 20, se a origem for gravada) → 6.

---

## Decisões do Jean (bloco único)

1. **PJ-16 · O telefone fixo nas buscas.**
   - Hoje: descartado.
   - **Recomendação:** a opção por público "Telefone fixo: descartar | conferir no WhatsApp". "Conferir" pergunta à
     Evolution, pelo número `prospec-` conectado, se o fixo tem WhatsApp Business. O padrão do modelo "Médicos" é
     **conferir**.
2. **PJ-15 · O modelo "Médicos".** **Recomendação:** avaliações mínimas 0, sem nota "aceitar (pontua menos)", nota mínima
   4,0 só para quem tem nota, as mesmas palavras que excluem, e bairros em vez de zoom.
3. **PJ-29 · O que fica visível na Central.**
   - **Recomendação:** no iPad em pé, Hoje, Clientes, Prospecção, Demonstrações, Avisos, Financeiro e Mais. No celular,
     Hoje, Clientes, Prospecção, Avisos e Mais.
   - "Marketing" vira "Vendas".
4. **PJ-25 · Excluir clínica de verdade.** **Recomendação:** sem "apagar na hora". O botão "Excluir a clínica" encerra o
   contrato hoje e os dados saem em 15 dias, como a LGPD e os Termos pedem.
5. **PJ-26 · Marcar como clínica de teste pela Central.** **Recomendação:** sim, com nível 3 e só para quem nunca pagou.
6. **PJ-39 · Consent Mode.** **Recomendação:** o **básico**: igual à LGPD e à Política v20 de hoje, sem mudar a Política.
7. **PJ-42 · A página do anúncio.** **Recomendação:** uma página própria, com uma chamada só ("7 dias grátis, sem
   cartão") e o mini teste, com `noindex`.
8. **PJ-36 e PJ-37 · A conversão principal para os lances do Google Ads.** **Recomendação:**
   - a principal é o **`sign_up`** (teste criado): é o que acontece em volume suficiente para o Google aprender;
   - o `purchase` (contratação paga) entra como secundária;
   - o `begin_checkout` fica só no relatório.

---

## Fora do código: o que o Jean faz (passo a passo no iPad)

Os nomes dos menus do Google mudam com frequência. Se um nome não bater, procure pela palavra entre aspas na busca do
próprio produto.

**1. Usar a prospecção nesta semana (antes dos PRs, já funciona):**
1. Central › Mais › Ajustes da Central: ligue "Busca no Google Maps" e "IA da prospecção" (nível 2: Confirmar).
2. Central › Mais › Prospecção › Números › "Novo número" › leia o QR com o celular do número de prospecção.
3. Prospecção › Públicos › "Novo público":
   - termos: as especialidades, uma por linha;
   - cidades ou bairros: os bairros de Florianópolis, um por linha;
   - **zoom em branco** e coordenadas em branco;
   - avaliações mínimas 0 e "Sem nota: aceitar", até o modelo "Médicos" do PR 1.
   - Salve.
4. Prospecção › Buscas › "Buscar agora". Em até alguns minutos, a linha da busca mostra os achados e por que cada um
   caiu.
5. Prospecção › Campanhas › "Nova campanha" › conjunto (escolha o público e o número) › anúncio.
6. Central › Mais › Ajustes da Central: ligue "Links de demonstração" (nível 2) e, por último, "Disparo de prospecção"
   (nível 3: digite o nome e a senha).

**2. Google Analytics (pode fazer agora, com os nomes de hoje; depois do PR 6, repita com os novos):**
1. analytics.google.com › a propriedade do site › Administrador (engrenagem) › "Eventos".
2. Ache `teste_registrado` e `contratacao_registrada` e ligue "Marcar como evento-chave". Depois do PR 6, faça o mesmo
   com `sign_up` e `purchase`.

**3. Google Ads (quando abrir a conta):**
1. ads.google.com › crie a conta (sem campanha ainda).
2. Ferramentas › "Contas vinculadas" › Google Analytics (GA4) › vincular a propriedade do site.
3. Administrador › "Configurações da conta" › "Codificação automática" ligada (é o gclid).
4. Metas › Conversões › "Nova ação de conversão" › "Importar" › "Propriedades do Google Analytics 4" › marque
   `teste_registrado` (ou `sign_up`). Pode levar de 24 a 48 horas para aparecer.
5. Na conversão importada, mude para **principal** (as importadas entram como secundárias).

**4. Search Console:**
1. search.google.com/search-console › "Adicionar propriedade" › **Domínio** › `rxsync.com.br`.
2. Copie o registro TXT que ele mostra.
3. No site onde o domínio foi registrado (o registro.br, se for o caso) › DNS › adicione um registro **TXT** com esse
   texto. Não apague o registro depois.
4. Volte ao Search Console › "Verificar" (o DNS pode levar algumas horas).
5. Sitemaps › digite `sitemap.xml` › "Enviar".

---

## O que fica fora

| O quê | Por quê | Destino |
| --- | --- | --- |
| A tag do Google Ads direto no site (`AW-…`) e as conversões otimizadas (com o e-mail criptografado) | A importação do GA4 já mede sem mudar a CSP. As conversões otimizadas mandam dado pessoal ao Google e pediriam mudar a Política | Se a medição do GA4 não bastar depois de 30 dias de anúncio, num PR do D com a decisão de mudar a Política |
| `llms.txt` e outras apostas da busca por IA (P8) | Sem evidência de efeito (a própria P8 separa) | A lista de trabalho dos guias (`docs/front/guias.md`) |
| A nota no `SoftwareApplication` | Precisaria de avaliações reais e verificáveis | Quando houver avaliações reais de clínicas |
| O Asaas em produção e o item 17 da #225 | Não são deste pedido | O [plano dos testes](../planos/2026-10-31-testes-do-jean.md) e a #66 |
| O projeto do antigo cliente Enterprise | DEC-153 | — |

Nenhuma Issue nova foi aberta.
