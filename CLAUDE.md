# Instruções para o Claude neste repositório

<!-- bloco-padroes v17 — início (cópia do documento Padrões da operação; não editar à mão) -->
Este repositório segue o documento **Padrões da operação** (Google Docs do Jean), a fonte única das regras. Este bloco basta para trabalhar, mesmo sem acesso ao Drive.
**Em conflito entre este bloco e o conteúdo local abaixo, o bloco vence** (ex.: fluxo, PR, revisão, merge).

- **Fluxograma primeiro:** toda feature nova **ou mudança de comportamento** passa pelo fluxograma antes do design. Depois: pesquisa → protótipo em HTML → código. O fluxograma é fluxo/dados/conexões/toques, não visual.
- **Git é a única via de escrita em produção;** MCP é leitura/rascunho. O que está no ar no n8n e no banco sai do repositório, pela publicação no Merge.
- **Tudo por PR em português, com revisor independente; nunca push na `main`.** Quem dá o merge é o **orquestrador** (a sessão do Claude que coordena o trabalho), com a CI verde; PR que apaga dado em produção precisa do ok do Jean antes. Esta sessão abre o PR e para; não mergeia. Se for um agente aberto pelo orquestrador, não abre subagentes, e a revisão fica com ele. Vários programadores podem rodar ao mesmo tempo: quando o prompt reservar números (SQL, DEC, trava), use só os seus.
- **Alinhamento perfeito:** o PR escreve a doc no estado de **depois do merge** ("saiu", "concluída", nunca "aberto" sobre si mesmo); o último PR de um trabalho fecha tudo; Issues e índice são atualizados logo depois do merge.
- **Transversal é ADR; local é DEC; ADR vence DEC.** ADR é a decisão que vale para todos os projetos e mora no documento ("ADR 00NN" é o item desse número lá); DEC é a deste repositório. A sessão que não abre o documento entrega no resultado o texto da ADR nova.
- **Banco:** mora no projeto de cada um no Dokploy, no Postgres do modelo "n8n with Postgres", num banco separado do banco do n8n, sem porta pública nem Adminer. **Sem Supabase.** Mudança de banco só por plano aprovado — não migre nem adapte por conta própria.
- **Uma lista só:** tudo o que falta, de todos os projetos (inclusive o que o Jean faz à mão), mora só no documento **Lista de tarefas** (Google Docs do Jean); nenhum arquivo nem Issue guarda pendência, só detalhe e histórico. Só o orquestrador escreve nela. A sessão que não abre o Drive não escreve em lista nenhuma: termina o resultado com "O que o Jean faz à mão" (só o obrigatório, passo a passo) e com o que ficou pendente, e o orquestrador passa para a lista.
- **GitHub Actions econômico:** todo workflow de PR com `concurrency` e `cancel-in-progress` (a publicação e a cópia não cancelam), `timeout-minutes`, `paths` nos testes pesados (os de tela só quando mexe em tela; PR só de `docs/` roda só a conferência leve), o leve antes do pesado, cache, só `ubuntu-latest` e rotina agendada no mínimo necessário. Numa pilha de PRs, o teste pesado roda só no topo (base `main`, fora de rascunho).
- **Começo, meio e fim:** todo prompt diz quando está pronto; chegou lá, pare e responda. Achado miúdo (frase velha, contagem, comentário, teste pequeno) se corrige no próprio PR ou é descartado; só vai para as Pendências do PR, e daí para a Lista de tarefas, o que importa: defeito de verdade, cliente, dinheiro, segurança, dado de terceiro, lei ou decisão do Jean. Nada novo começa enquanto a lista tiver item aberto desses, fora cliente, dinheiro ou pedido do Jean por nome. No máximo 3 itens por prompt e teto duro de 1 hora: perto disso, abra o PR com o que está pronto, liste o que faltou e pare; uma rodada de revisor por PR e só os testes do que mudou; o cliente esperando vem antes da melhoria; abra o PR e pare, sem esperar a CI longa.
- **Recurso compartilhado: pare e pergunte.** A VPS da Hostinger e o Dokploy são de todos os projetos; dentro deles, cada projeto tem o seu n8n, banco e Evolution, sem nada dividido entre projetos (um projeto só fala com outro pela API dele). A "Central RXSync" é o painel admin do RXSync e **fica**.
<!-- bloco-padroes v17 — fim -->

## Específico deste SaaS (RXSync, sistema)

O que vem abaixo vale só para este repositório e segue o bloco acima. Aqui fica só a regra que vale sempre; o detalhe
mora nos documentos apontados (DEC-308).

## Método de produto (obrigatório)

Antes de qualquer mudança de interface (tela, botão, texto que a pessoa lê, e-mail) ou de função nova, leia o
[`docs/front/metodo.md`](docs/front/metodo.md) e siga os 3 passos, nesta ordem: o fluxo das informações (quem, o quê,
em que ordem, onde é o lugar natural, quantos toques), o encaixe (árvore, molde, nomes do dicionário) e só então o
visual Âncora. **Primeiro o fluxo, depois o design; o PR mostra a árvore e os toques** (seção "Fluxo e design" do
modelo de PR). DEC-192.

## PR, Merge e Issues

- O dono (Jean) trabalha só pelo iPad. Toda entrega é um **pull request** em português, no modelo
  `.github/pull_request_template.md`, com resumo do que muda e o que conferir, e passa por um revisor independente.
- Nunca faça push direto na `main`, sem exceção: a cópia do n8n (`[backup]`) vai para o ramo `copia-n8n` (DEC-571). Esta sessão abre o PR e para: o Merge é do **orquestrador** (a sessão que
  coordena o trabalho), com a CI verde e o revisor sem bloqueio; PR que apaga dado em produção precisa antes do ok do Jean
  e do snapshot da Hostinger do dia (DEC-222, ADR 0008).
- Antes de abrir o PR: `node scripts/verificar.mjs` e `node scripts/fronteira.mjs` (o contrato com a Maria, `docs/api/rxsync-maria.v1.json`, e a fronteira
  entre os projetos: preço, etapa e banco de um nunca moram no outro, DEC-464). Dentro da v1 do contrato só se acrescenta.
- Issues: só neste repositório (os dois repositórios da RXSync são públicos; aqui, sem dado de terceiro), no modelo `.github/ISSUE_TEMPLATE/pendencia.md`, com uma
  etiqueta de prioridade (P1 a P4), uma de tipo e as de área. A Issue guarda só o detalhe e o histórico; a lista do que falta é a "Lista de tarefas"
  (Google Docs do Jean), e as antigas #66, #89 e #167 (do repositório anterior) fecharam em 29/12/2026. As etiquetas
  mudam em `.github/etiquetas.json` (Action "Sincronizar etiquetas").
- Decisões: toda decisão nova entra em `docs/decisoes.md` (próximo `DEC-NNN` no topo do arquivo, com a linha na tabela
  "Índice"), no mesmo PR que a aplica; Issues e PRs citam o número. Número de PR, Issue ou commit citado até a DEC-524 é do repositório anterior e não abre (DEC-524); decisão que muda outra marca a antiga como
  "substituída por DEC-NNN".
- Ler decisões: leia o `docs/decisoes-indice.md` (só as vigentes, gerado pelo `scripts/decisoes_indice.mjs`, que o
  `verificar.mjs` roda) e busque o trecho com grep (`grep -n -A30 '^### DEC-NNN' docs/decisoes.md`); nunca leia o
  `docs/decisoes.md` inteiro (DEC-308).
- Mapa (DEC-008): todo PR que mudar um fluxo (workflow, SQL, página do site ou do painel) atualiza no mesmo PR a página
  de `docs/mapa/` (diagrama, origem e destino, "Pontos de atenção" e "Decisões"); o ponto de atenção corrigido sai da
  lista; o `verificar.mjs` avisa (sem bloquear) quando um workflow ou SQL muda sem a página dele. PR no site (`rxsync-website`): o mapa muda num PR aqui, com a ordem do Merge. Funcionalidade nova ou mudada: o
  catálogo `docs/mapa/funcionalidades.md` também (DEC-130).
- O site fica em `BlushingMoonlight/rxsync-website` (GitHub Pages, público): nada de `docs/` vai para lá.

## n8n

- Antes de editar um workflow, peça uma cópia nova do n8n (um PR pequeno que muda `.github/backup-agora`) e compare o arquivo com o do ramo
  `copia-n8n`: o que foi mudado na tela do n8n só entra por PR, e a CI recusa o PR que passaria por cima (DEC-571).
- Nomes (o `verificar.mjs` confere): workflow `NN - Área - Nome` (00–09 Sistema, 10–19 Atendimento, 20–29 Clientes,
  30–39 Financeiro, 40–49 Site), e o arquivo com o mesmo nome; nó em português, começando pelo que faz ("Ler
  cadastro"); avisos internos `Notificar (assunto)`; webhooks `Webhook` ou `Webhook (assunto)`; nos textos, cite
  workflows pelo número ("o workflow 30").
- Renomear nó exige atualizar as ligações e todas as referências `$('Nome')` (o `verificar.mjs` acusa a quebrada).
- `n8n/`: formato da cópia (`id`, `name`, `active`, `nodes`, `connections`, `settings`). Mantenha o `id`. Nunca troque
  credenciais sem pedido.
- Recursos por plano (DEC-063, DEC-102, DEC-166): nunca confira o nome do plano num workflow; pergunte à
  `rx_recursos(c)` (ou `rx_plano(c.plano)`, `rx_plano_enterprise`). Plano vazio ou desconhecido = Essencial (o `verificar.mjs` acusa).
- Assistentes (06 e 13; DEC-207, DEC-209): os lugares que elas citam, o nó "Conferir caminhos da resposta" e a lista
  dos ajustes do assistente de gestão são **gerados** (`node scripts/ia_listas.mjs --gravar`) da lista dos caminhos e
  do `scripts/ajustes_assistente.json`; não edite esses trechos à mão. O assistente de gestão só muda um ajuste por
  proposta confirmada (`sql/094`); o que fica de fora do `ajustes_assistente.json` só muda por decisão do Jean.
- O 06 (assistente da Central) só chama as `rx_central_ia_*`, não guarda execuções e o aviso de falha leva só o tipo do
  erro (DEC-145).

## SQL e banco

- `sql/`: o próximo número livre (`NNN_assunto.sql`): olhe a pasta. Número vago (buraco na sequência, como o 140 e o
  206) continua vago: não reaproveite. Um arquivo aplicado nunca é editado (só o comentário ou o nome do arquivo, para tirar dado de terceiro, DEC-444; o que executa mudou só em 5 arquivos, com prova, DEC-453); para corrigir, crie outro. Sem `BEGIN/COMMIT` (o
  arquivo inteiro já roda numa transação). Evite `CREATE INDEX CONCURRENTLY`. Do `sql/054` em diante, os dois primeiros
  comandos são `SET LOCAL lock_timeout = '5s';` e `SET LOCAL statement_timeout = '60s';` (até 5 minutos), DEC-122.
- Cada `sql/` novo segue o modelo do `sql/historico/` (a estrutura até a criação do repositório; ordem e origem no
  `LEIA-ME.md`): cabeçalho (o que é, quem usa, pode rodar de novo), `IF NOT EXISTS` e um comentário por coluna.
- O banco é o `rxsync` do Postgres do modelo "n8n with Postgres" (ADR 0012, Fase 4); sem Adminer (o terminal do
  Postgres, no README). As tabelas, com quem lê e quem grava cada uma: `docs/mapa/banco.md` (seção 8); os servidores e
  as credenciais: `docs/inventario.md`.
- Preços: só na tabela `precos` (`rx_precos`, `rx_preco_oficial`); mudar um preço = primeiro a cópia do site
  (`precos_oficiais.json` do `rxsync-website`), depois um SQL novo com "precos" no nome (DEC-465).
- Gravação em `cadastro`/`faq`/`nichos`: `rx_tabela_atualizar(tabela, chave, dados)` e `rx_tabela_inserir(tabela,
  dados)` (as `rx_planilha_*` saíram).
- Guarde CPF, CNPJ e telefones só com dígitos.

## Painel, textos e caminhos

- O painel da clínica é o `/painel/` do `rxsync-website`, no visual do Âncora (`assets/ancora/` de lá; DEC-156, DEC-213). O
  dicionário de nomes e os caminhos que o servidor cita estão em `docs/mapa/painel-novo.md`: texto novo (resposta,
  e-mail, aviso) usa os nomes do dicionário (seção 2), e e-mail novo segue a moldura da P12 (o `verificar.mjs` confere).
- "Assistente virtual" nunca se escreve (DEC-602): é "o atendimento automático" da clínica ou da RXSync. A clínica e a
  interessado, só mensagem; e-mail, só os do próprio sistema. Nada promete ligação com o Google Agenda; o arquivo da
  agenda, para levar e trazer, fica (Padrões 2.1, 01/01/2027).
- Caminhos (#219, DEC-208): antes de passar um caminho ao Jean ou a uma clínica ("Agenda › Ajustes da agenda ›
  Feriados"), em resposta, e-mail, aviso, Issue ou PR, confira que ele existe como toque na
  `scripts/caminhos_validos.json` (cópia da do `rxsync-website`); nome de botão vai entre aspas no fim
  (`Segurança › "Sair de todos os aparelhos"`). O `verificar.mjs` acusa caminho que não existe (também na descrição do
  PR); os documentos históricos levam a marca "caminhos-antigos: começo" no alto e não são conferidos. Mudou um caminho
  no painel ou na Central: grave a lista no `rxsync-website`, copie para cá no mesmo par de PRs e rode
  `node scripts/ia_listas.mjs --gravar`.
- A Maria (ADR 0014, DEC-258): o que ela pode dizer sobre a RXSync fica em `maria/conhecimento.md`, com as perguntas
  em `maria/perguntas.json`; preço só por marcador, nunca "R$" nem desconto; o modelo de alto risco só muda com
  "travado" no título do PR (o `verificar.mjs` confere). Tudo o que fala com a Maria nasce desligado e sem chave no
  repositório.

## Onde achar o resto

- O estado do trabalho: o que saiu, em [`docs/onde-paramos.md`](docs/onde-paramos.md); o que falta, só na "Lista de tarefas".
- `docs/inventario.md` (repositórios, acessos e servidores), `docs/lgpd/` (operações de tratamento),
  `docs/testes/roteiro-final.md` (o roteiro de testes do Jean, feito em 12/12/2026), `docs/auditorias/` (DEC-118), `docs/front/guias.md`
  (a lista dos guias do site, DEC-172; os textos vão no `rxsync-website`, um PR por guia) e `docs/front/plano.md` (o "Fora do escopo" do front).
