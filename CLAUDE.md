# Instruções para o Claude neste repositório

<!-- bloco-saas-standards v16 — início (copiado do saas-standards; não editar à mão). ADICIONADO no topo do CLAUDE.md do repo; o conteúdo local continua abaixo. -->
Este repositório segue os padrões de `saas-standards` (fonte única da verdade).
**Em conflito entre este bloco e o conteúdo local abaixo, o bloco vence** (ex.: fluxo, PR, revisão, merge).

- **Fluxograma primeiro:** toda feature nova **ou mudança de comportamento** passa pelo fluxograma antes do design. Depois: pesquisa → protótipo em HTML → código. O fluxograma é fluxo/dados/conexões/toques, não visual.
- **Git é a única via de escrita em produção;** MCP é leitura/rascunho.
- **Tudo por PR em português, com revisor independente; nunca push na `main`.** Quem dá o merge é o **orquestrador** (sessão do `saas-standards`), com a CI verde; PR que apaga dado em produção precisa do ok do Jean antes. Esta sessão abre o PR e para; não mergeia. A sessão pode ser um agente aberto pelo orquestrador (ADR 0019): ela não abre subagentes, e a revisão independente fica com ele. Vários programadores podem rodar ao mesmo tempo: quando o prompt reservar números (SQL, DEC, trava), use só os seus (ADR 0027).
- **Alinhamento perfeito:** o PR escreve a doc no estado de **depois do merge** ("saiu", "concluída", nunca "aberto" sobre si mesmo); o último PR de um trabalho fecha tudo; Issues e índice são atualizados logo depois do merge.
- **Transversal é ADR; local é DEC; ADR vence DEC.**
- **Banco:** mora no projeto de cada um no Dokploy, no Postgres do modelo "n8n with Postgres", num banco separado do banco do n8n (ADR 0012). **Sem Supabase.** Mudança de banco só por plano aprovado — não migre nem adapte por conta própria.
- **Uma lista só:** tudo o que falta, de todos os projetos (inclusive o que o Jean faz à mão), mora só na Issue saas-standards#88 (ADR 0024); só o orquestrador escreve nela, e nenhum outro arquivo guarda pendência. A sessão não mantém lista própria: termina cada resultado com "O que o Jean faz à mão", só o obrigatório, passo a passo.
- **GitHub Actions econômico (ADR 0016):** todo workflow de PR com `concurrency` e `cancel-in-progress` (a publicação e a cópia não cancelam), `timeout-minutes`, `paths` nos testes pesados (os de tela só quando mexe em tela; PR só de `docs/` roda só a conferência leve), o leve antes do pesado, cache, só `ubuntu-latest` e rotina agendada no mínimo necessário.
- **Começo, meio e fim (ADR 0018):** todo prompt diz quando está pronto; chegou lá, pare e responda. Achado miúdo (frase velha, contagem, comentário, teste pequeno) se corrige no próprio PR ou é descartado; só vai para as Pendências do PR, e daí para a #88, o que importa: defeito de verdade, cliente, dinheiro, segurança, dado de terceiro, lei ou decisão do Jean (ADR 0025). Nada novo começa enquanto a #88 tiver item aberto desses, fora cliente, dinheiro ou pedido do Jean por nome. No máximo 3 itens por prompt e teto duro de 1 hora: perto disso, abra o PR com o que está pronto, liste o que faltou e pare; uma rodada de revisor por PR e só os testes do que mudou; o cliente esperando vem antes da melhoria; abra o PR e pare, sem esperar a CI longa.
- **Recurso compartilhado: pare e pergunte.** A VPS da Hostinger e o Dokploy são de todos os projetos (ADR 0011); dentro deles, cada projeto tem o seu n8n, banco e Evolution, sem nada dividido entre projetos. A "Central RXSync" é o painel admin do RXSync e **fica**.
<!-- bloco-saas-standards v16 — fim -->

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
- Nunca faça push direto na `main`, exceto o commit que muda `.github/backup-agora` (pede uma cópia nova do n8n) e os
  `[backup]` do GitHub Actions. Esta sessão abre o PR e para: o Merge é do **orquestrador** (a sessão do
  `saas-standards`), com a CI verde e o revisor sem bloqueio; PR que apaga dado em produção precisa antes do ok do Jean
  e do snapshot da Hostinger do dia (DEC-222, ADR 0008).
- Antes de abrir o PR: `node scripts/verificar.mjs` e `node scripts/fronteira.mjs` (o contrato com a Maria, `docs/api/rxsync-maria.v1.json`, e a fronteira
  entre os projetos: preço, etapa e banco de um nunca moram no outro, DEC-464). Dentro da v1 do contrato só se acrescenta.
- Issues: só neste repositório (os dois repositórios da RXSync são públicos; aqui, sem dado de terceiro), no modelo `.github/ISSUE_TEMPLATE/pendencia.md`, com uma
  etiqueta de prioridade (P1 a P4), uma de tipo e as de área; toda Issue nova entra no índice da #89. As Issues guardam o detalhe: a lista do que falta é a saas-standards#88
  (ADR 0024). As etiquetas
  mudam em `.github/etiquetas.json` (Action "Sincronizar etiquetas").
- Decisões: toda decisão nova entra em `docs/decisoes.md` (próximo `DEC-NNN` no topo do arquivo, com a linha na tabela
  "Índice"), no mesmo PR que a aplica; Issues e PRs citam o número; decisão que muda outra marca a antiga como
  "substituída por DEC-NNN".
- Ler decisões: leia o `docs/decisoes-indice.md` (só as vigentes, gerado pelo `scripts/decisoes_indice.mjs`, que o
  `verificar.mjs` roda) e busque o trecho com grep (`grep -n -A30 '^### DEC-NNN' docs/decisoes.md`); nunca leia o
  `docs/decisoes.md` inteiro (DEC-308).
- Mapa (DEC-008): todo PR que mudar um fluxo (workflow, SQL, página do site ou do painel) atualiza no mesmo PR a página
  de `docs/mapa/` (diagrama, origem e destino, "Pontos de atenção" e "Decisões"); o ponto de atenção corrigido sai da
  lista; o `verificar.mjs` avisa (sem bloquear) quando um workflow ou SQL muda sem a página dele. PR no site (`rxsync`): o mapa muda num PR aqui, com a ordem do Merge. Funcionalidade nova ou mudada: o
  catálogo `docs/mapa/funcionalidades.md` também (DEC-130).
- O site fica em `BlushingMoonlight/rxsync` (GitHub Pages, público): nada de `docs/` vai para lá.

## n8n

- Antes de editar um workflow, peça uma cópia nova do n8n (mude `.github/backup-agora` na `main`) e trabalhe em cima dela.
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

- `sql/`: próximo número livre (`NNN_assunto.sql`; olhe a pasta: em 26/12/2026, o 287 (o 286 é da DEC-502; o 285 é da DEC-496; o 284 é da DEC-494 e da DEC-501; o 283 é da DEC-493; o 282 é da DEC-492; o 280 é da DEC-490; o 281 está reservado para trabalhos em paralelo; o 279 é da DEC-470; o 271 é da DEC-473; o 270 é da DEC-472; o 261 é da DEC-462; o 260 é da DEC-463; o 278 é da DEC-489; o 274 é da DEC-486; o 273 e o 275 são da DEC-485; o 272 é da DEC-483 e da DEC-484; o 265 é da DEC-475 e o 276 é da DEC-487, cada um com o ok do Jean; o 258, o 259, do 262 ao 264, do 266 ao 269 e o 277 estão reservados para trabalhos em paralelo; o 257 é da DEC-457; o 256 é da DEC-455; o 255 é da DEC-454; o 254 é da DEC-452; o 253 é da DEC-451; o 252 é da DEC-450; o 251 é da DEC-449; o 250 é da DEC-448; o 249 é da DEC-447; o 248 é da DEC-441; o 247 é da DEC-440; o 246 é do PR do "avisada" da Central; o 245 é da DEC-437; o 244 é da DEC-435; o 243 é da DEC-434; o 241 e o 242 ficaram vagos (eram do #554 e do #557, DEC-492); o 240 é da DEC-430; o 239 é da DEC-429; o 236 é da DEC-427; o 237 e o 238 são da DEC-428; o 235 é da DEC-426; o 234 é da DEC-425; o 233 é da DEC-424; o 206 ficou vago: era do #429, que fechou; o 232 é da DEC-422; o 231 é da DEC-419; o 230 é da DEC-418; o 229 é da DEC-417; o 228 é da DEC-415; o 227 é da DEC-413; o 226 é da DEC-411; o 225 é da DEC-410; o 224 é da DEC-407; o 223 é da DEC-406; o 222 é a cópia dos lugares do assistente da Central, gerada; o 221 é da DEC-405; o 220 é da DEC-404; o 219 é da DEC-403; o 218 é da DEC-402; o 217 é da DEC-401; o 216 é da DEC-399; o 215 é da DEC-398; o 214 é da DEC-397; o 212 e o 213 são da DEC-396; o 207 e o 208 são da DEC-391; o 209, da DEC-392; o 210, da DEC-394; o 211, da DEC-395); o 140 ficou vago, DEC-288). Um arquivo aplicado nunca é editado (só o comentário ou o nome do arquivo, para tirar dado de terceiro, DEC-444; o que executa mudou só em 5 arquivos, com prova, DEC-453); para corrigir, crie outro. Sem `BEGIN/COMMIT` (o
  arquivo inteiro já roda numa transação). Evite `CREATE INDEX CONCURRENTLY`. Do `sql/054` em diante, os dois primeiros
  comandos são `SET LOCAL lock_timeout = '5s';` e `SET LOCAL statement_timeout = '60s';` (até 5 minutos), DEC-122.
- Cada `sql/` novo segue o modelo do `sql/historico/` (a estrutura até a criação do repositório; ordem e origem no
  `LEIA-ME.md`): cabeçalho (o que é, quem usa, pode rodar de novo), `IF NOT EXISTS` e um comentário por coluna.
- O banco é o `rxsync` do Postgres do modelo "n8n with Postgres" (ADR 0012, Fase 4); sem Adminer (o terminal do
  Postgres, no README). As tabelas, com quem lê e quem grava cada uma: `docs/mapa/banco.md` (seção 8); os servidores e
  as credenciais: `docs/inventario.md`.
- Preços: só na tabela `precos` (`rx_precos`, `rx_preco_oficial`); mudar um preço = primeiro a cópia do site
  (`precos_oficiais.json` do `rxsync`), depois um SQL novo com "precos" no nome (DEC-465).
- Gravação em `cadastro`/`faq`/`nichos`: `rx_tabela_atualizar(tabela, chave, dados)` e `rx_tabela_inserir(tabela,
  dados)` (as `rx_planilha_*` saíram).
- Guarde CPF, CNPJ e telefones só com dígitos.

## Painel, textos e caminhos

- O painel da clínica é o `/painel/` do `rxsync`, no visual do Âncora (`assets/ancora/` de lá; DEC-156, DEC-213). O
  dicionário de nomes e os caminhos que o servidor cita estão em `docs/mapa/painel-novo.md`: texto novo (resposta,
  e-mail, aviso) usa os nomes do dicionário (seção 2), e e-mail novo segue a moldura da P12 (o `verificar.mjs` confere).
- Caminhos (#219, DEC-208): antes de passar um caminho ao Jean ou a uma clínica ("Agenda › Ajustes da agenda ›
  Feriados"), em resposta, e-mail, aviso, Issue ou PR, confira que ele existe como toque na
  `scripts/caminhos_validos.json` (cópia da do `rxsync`); nome de botão vai entre aspas no fim
  (`Segurança › "Sair de todos os aparelhos"`). O `verificar.mjs` acusa caminho que não existe (também na descrição do
  PR); os documentos históricos levam a marca "caminhos-antigos: começo" no alto e não são conferidos. Mudou um caminho
  no painel ou na Central: grave a lista no `rxsync`, copie para cá no mesmo par de PRs e rode
  `node scripts/ia_listas.mjs --gravar`.
- A Maria (ADR 0014, DEC-258): o que ela pode dizer sobre a RXSync fica em `maria/conhecimento.md`, com as perguntas
  em `maria/perguntas.json`; preço só por marcador, nunca "R$" nem desconto; o modelo de alto risco só muda com
  "travado" no título do PR (o `verificar.mjs` confere). Tudo o que fala com a Maria nasce desligado e sem chave no
  repositório.

## Onde achar o resto

- O estado do trabalho (o que saiu, a fila): [`docs/onde-paramos.md`](docs/onde-paramos.md) e a #89 (a fonte de verdade).
- `docs/inventario.md` (repositórios, acessos e servidores), `docs/lgpd/` (operações de tratamento),
  `docs/testes/roteiro-final.md` (o roteiro de testes do Jean, #168), `docs/auditorias/` (DEC-118), `docs/front/guias.md`
  (a lista dos guias do site, DEC-172; os textos vão no `rxsync`, um PR por guia) e `docs/front/plano.md` (o "Fora do escopo" do front).
