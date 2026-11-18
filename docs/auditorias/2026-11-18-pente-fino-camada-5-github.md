# Pente fino: camada 5, GitHub e automações, 18/11/2026

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

As regras são as do [`pacotes.md`](../mapa/pacotes.md): só bug com prova, nada novo, não trocar o que funciona, nenhuma
Issue. A camada 5 é o que roda no GitHub (as Actions dos dois repositórios) e os scripts que elas chamam: a publicação,
a cópia diária, as conferências e os testes.

## Base

- `rxsync-sistema` `a8d4413` (a `main` de 18/11/2026, com o #277).
- `rxsync` `69c7861` (a `main` de 18/11/2026). O rxsync#136 (o campo "Reativar" da DEC-215) **ainda está aberto**: o
  "conferir" ficou verde depois da descrição nova e os testes de tela estavam rodando quando este relatório foi escrito.

**Testes antes de qualquer mudança:** `node scripts/rodar_testes.mjs` passou inteiro (865 cenários, 21 testes de SQL,
publicação, assinaturas, VAPID e a trava do e-mail) e o `node scripts/verificar.mjs` deu "Tudo certo (33 workflows)".
No `rxsync`, o `verificar_site.mjs` deu "Tudo certo (44 páginas)". Os testes de tela não rodaram inteiros aqui: o
`painel_alcance.mjs` fica parado neste ambiente (como na retomada); no GitHub, a última rodada da `main` (o #135, commit
`1d7f261`, run 43604829990) passou todos, no Chrome (29 min) e no Safari (17 min). **Nada já falhava.**

## O que foi lido (por inteiro)

| Peça | Como | Resultado |
| --- | --- | --- |
| `.github/workflows/publicar.yml` e os scripts `publicacao.mjs`, `aplicar_sql.mjs`, `n8n_00.mjs`, `n8n_api.mjs`, `publicar_n8n.mjs`, `testar_publicacao.mjs` | a ordem (o 00 primeiro, depois o SQL, depois o resto), a parada no primeiro erro, o `id-token` só onde é usado, o que vai para o registro | sem bug |
| `.github/workflows/backup.yml`, `backup_n8n.mjs`, `conferir_publicacao.mjs` | a cópia para quando a lista vem vazia ou a resposta não é JSON; nenhum valor de credencial sai do n8n (a API devolve só a referência); "Nada mudou" não grava commit | sem bug |
| `.github/workflows/conferir.yml` (dos dois repositórios), `verificar.mjs` (1.065 linhas), `verificar_site.mjs` (724 linhas), `caminhos_conferir.mjs`, `rodar_testes.mjs`, `rodar_cenarios.mjs`, `simular_workflow.mjs`, `testar_assinaturas.mjs`, `trava_email_teste.mjs`, `vapid_teste.mjs`, `ia_listas.mjs`, `ia_conferir_caminhos.js` | lidos inteiros; cada regra dos dois verificadores provada com uma mudança de propósito (abaixo) | **G-01** |
| `.github/workflows/central.yml` e `central_github.mjs` | lê só com o `GITHUB_TOKEN`, nada de segredo no registro | sem bug |
| `.github/workflows/etiquetas.yml`, `etiquetas.mjs`, `etiquetas.json` (20 etiquetas) | nunca apaga etiqueta; cria e acerta cor e descrição | sem bug |
| Modelos de PR dos dois repositórios, `.github/ISSUE_TEMPLATE/` | contra o CLAUDE.md e o método | sem bug |
| Cópias entre os repositórios | `caminhos_validos.json` e `caminhos_conferir.mjs` iguais nos dois; `precos_oficiais.json` do site igual à tabela `precos` do banco-modelo | sem bug |
| No `rxsync`: `painel_montar.mjs`, `central_montar.mjs`, `central_csp.mjs`, `csp.mjs`, `testes_tela.mjs`, `csp_teste.mjs` (ajudante, de fora dos testes de propósito) | lidos inteiros | sem bug |

**As regras dos verificadores, provadas:** 33 mudanças de propósito no `rxsync-sistema` (referência `$()` quebrada,
plano conferido pelo nome, endereço antigo do n8n, `require`, código que não compila, o 23 guardando execuções, token
do pedido, nome de arquivo e de SQL, SQL sem o `SET LOCAL`, caminho que não existe num workflow e no mapa, frase
proibida do CFM, cor fora da moldura no e-mail, listas das assistentes editadas à mão, `continue-on-error`, `id-token`
a mais, a Evolution geral fora do 54, prospecção citando pacientes, entre outras) e 26 no `rxsync` (link quebrado,
painel, Central e guia editados à mão, cor e tamanho fora dos tokens, peso 700, letra de 10 px, painel acima de 400 KB,
preço diferente, Google Fonts, CDN, palavra proibida, `confirm()`, gráfico de pizza, `innerHTML`, caminho que não
existe, sitemap e robots, atributo repetido, `style=`). **Todas foram acusadas.**

**O que não foi lido linha a linha:** os cerca de 45 testes de tela do `rxsync` (`painel_*.mjs`, `central_*.mjs`,
`contratar_*`, `*_csp.mjs`, `guias_telas.mjs`, cerca de 570 KB). Eles são os testes que a camada 3 usa e confere; aqui
foi conferido, em cada um, que a falha termina com código de saída diferente de zero e que o `testes_tela.mjs` conta
isso como falha (ou seja, um teste que falha deixa o PR vermelho). O `scripts/historico/recursos_antes_depois.mjs` é
histórico e não roda em nenhuma Action (fica para a camada 8).

## Bug

### G-01: o cenário de um workflow que não existe passava como "nenhuma falha"

- **Onde:** `scripts/rodar_cenarios.mjs` (chamado pelo `rodar_testes.mjs` no "Conferir pull request" e na publicação).
- **O que o sistema promete:** cada cenário em `scripts/cenarios/` roda o workflow do número dele e confere o resultado
  esperado; um cenário que não confere deixa o PR vermelho.
- **O que acontecia:** se o workflow do cenário não existe (saiu, como o 43, ou mudou de número), o cenário era pulado
  com uma linha "sem workflow NN" e a rodada terminava "nenhuma falha", com sucesso. Um PR que apaga ou renumera um
  workflow ficava verde sem conferir os cenários dele.
- **Prova:** um cenário de teste `99_sem_workflow.json` com um resultado esperado. Antes: "- 99_sem_workflow.json: sem
  workflow 99 / 1 cenário(s); 0 com resultado esperado; nenhuma falha." e saída 0. Depois: "✗ 99_sem_workflow.json …
  1 falha(s)." e saída 1. (O arquivo de teste foi apagado; hoje todo cenário tem o workflow dele.)
- **Correção (a menor):** uma linha: sem o workflow, o cenário conta como falha, com a explicação (apagar o cenário junto
  com o workflow ou corrigir o número).

## Decisão do Jean (não corrigida)

### D-01: o tempo dos testes no Safari no GitHub

- **Onde:** `rxsync`, `.github/workflows/conferir.yml`, o trabalho "Testes do painel no Safari" (`timeout-minutes: 30`).
- **O que acontece:** na primeira tentativa do rxsync#136 (run 44233537842), a instalação do Safari de teste
  (`playwright install --with-deps webkit`) levou 25 minutos, e o trabalho foi cancelado aos 30, sem rodar os testes. Numa
  rodada normal, a instalação leva menos de 1 minuto e os testes cerca de 17. Rodando de novo, passou.
- **Por que não foi corrigido:** não é um bug do sistema (é a lentidão do GitHub naquele dia), e mudar o tempo é escolha.
- **Opções:**
  - **A:** subir o limite do Safari para 45 minutos, igual ao dos testes no Chrome. Um PR de uma linha no `rxsync`.
  - **B:** manter os 30 e rodar de novo quando acontecer.
- **Recomendação:** A, porque evita uma rodada perdida sem esconder falha (um teste que falha continua vermelho).
- **Escolha do Jean (no PR #278): opção A**, no `rxsync` (DEC-217).

## Para a camada 7 (documentos, não é bug)

- `docs/inventario.md`: a tabela das credenciais (a Evolution também é chamada de verdade no 12; como senha do
  `/notificar`, também no 01, 04 e 06; o 43 saiu; o Resend também no 02), o total de workflows (diz 34) e a faixa dos SQL
  (diz até o 062); as permissões do `central.yml` não citam `pull-requests: read`.
- `rxsync`, `verificar_site.mjs`: a lista dos níveis de confirmação ainda cita a ação `prosp_lead_aprovar`, que saiu (não
  atrapalha: a Central não a usa).
- `scripts/conferir_publicacao.mjs`: os comentários falam do Telegram; o aviso hoje vai para os Avisos da Central.

## Depois da correção

- `node scripts/rodar_testes.mjs`: tudo verde (865 cenários, 21 testes de SQL).
- `node scripts/verificar.mjs`: "Tudo certo (33 workflows)".
- Nenhuma Issue aberta. Nenhum PR no `rxsync` (a D-01 espera a decisão).
