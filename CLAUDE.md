# Instruções para o Claude neste repositório

<!-- bloco-saas-standards v11 — início (copiado do saas-standards; não editar à mão). ADICIONADO no topo do CLAUDE.md do repo; o conteúdo local continua abaixo. -->
Este repositório segue os padrões de `saas-standards` (fonte única da verdade).
**Em conflito entre este bloco e o conteúdo local abaixo, o bloco vence** (ex.: fluxo, PR, revisão, merge).

- **Fluxograma primeiro:** toda feature nova **ou mudança de comportamento** passa pelo fluxograma antes do design. Depois: pesquisa → protótipo em HTML → código. O fluxograma é fluxo/dados/conexões/toques, não visual.
- **Git é a única via de escrita em produção;** MCP é leitura/rascunho.
- **Tudo por PR em português, com revisor independente; nunca push na `main`.** Quem dá o merge é o **orquestrador** (sessão do `saas-standards`), com a CI verde; PR que apaga dado em produção precisa do ok do Jean antes. Esta sessão abre o PR e para; não mergeia.
- **Alinhamento perfeito:** o PR escreve a doc no estado de **depois do merge** ("saiu", "concluída", nunca "aberto" sobre si mesmo); o último PR de um trabalho fecha tudo; Issues e índice são atualizados logo depois do merge.
- **Transversal é ADR; local é DEC; ADR vence DEC.**
- **Banco:** mora no projeto de cada um no Dokploy, no Postgres do modelo "n8n with Postgres", num banco separado do banco do n8n (ADR 0012). **Sem Supabase.** Mudança de banco só por plano aprovado — não migre nem adapte por conta própria.
- **Tarefas do Jean:** a lista única do que o Jean faz à mão é a Issue "Tarefas do Jean" do `saas-standards` (saas-standards#2, ADR 0015); só o orquestrador escreve nela. A sessão não mantém lista própria: termina cada resultado com "O que o Jean faz à mão", só o obrigatório, passo a passo.
- **GitHub Actions econômico (ADR 0016):** todo workflow de PR com `concurrency` e `cancel-in-progress` (a publicação e a cópia não cancelam), `timeout-minutes`, `paths` nos testes pesados (os de tela só quando mexe em tela; PR só de `docs/` roda só a conferência leve), o leve antes do pesado, cache, só `ubuntu-latest` e rotina agendada no mínimo necessário.
- **Recurso compartilhado: pare e pergunte.** A VPS da Hostinger e o Dokploy são de todos os projetos (ADR 0011); dentro deles, cada projeto tem o seu n8n, banco e Evolution, sem nada dividido entre projetos. A "Central RXSync" é o painel admin do RXSync e **fica**.
<!-- bloco-saas-standards v11 — fim -->

## Específico deste SaaS (RXSync, sistema)

O que vem abaixo vale só para este repositório e segue o bloco acima.

## Método de produto (obrigatório)

Antes de qualquer mudança de interface (tela, botão, texto que a pessoa lê, e-mail) ou de função nova, leia o
[`docs/front/metodo.md`](docs/front/metodo.md) e siga os 3 passos, nesta ordem: o fluxo das informações (quem, o quê,
em que ordem, onde é o lugar natural, quantos toques), o encaixe (árvore, molde, nomes do dicionário) e só então o
visual Âncora. **Primeiro o fluxo, depois o design; o PR mostra a árvore e os toques** (seção "Fluxo e design" do
modelo de PR). DEC-192.

## O resto

- O dono (Jean) trabalha só pelo iPad. Toda entrega é um **pull request** em português, com resumo do que muda e o que conferir, e passa por um revisor independente antes do Merge. Nunca faça push direto na `main`, exceto o commit que muda `.github/backup-agora` (pede uma cópia nova do n8n) e os `[backup]` do GitHub Actions. Esta sessão abre o PR e para: quem dá o Merge é o **orquestrador** (a sessão do `saas-standards`), com a CI verde e o revisor sem bloqueio; PR que apaga dado em produção precisa antes do ok do Jean e do snapshot da Hostinger do dia (DEC-222, ADR 0008).
- Antes de editar um workflow, peça uma cópia nova do n8n (mude `.github/backup-agora` na `main`) e trabalhe em cima dela.
- Padrão de nomes (o `verificar.mjs` confere):
  - workflow: `NN - Área - Nome` (00–09 Sistema, 10–19 Atendimento, 20–29 Clientes, 30–39 Financeiro, 40–49 Site); o arquivo tem o mesmo nome;
  - nó: em português, começando pelo que faz ("Ler cadastro"); avisos internos: `Notificar (assunto)`; webhooks: `Webhook` ou `Webhook (assunto)`;
  - nos textos, cite workflows pelo número ("o workflow 30").
- Renomear nó exige atualizar as ligações e todas as referências `$('Nome')`. O `verificar.mjs` acusa referência quebrada.
- `n8n/`: formato da cópia (`id`, `name`, `active`, `nodes`, `connections`, `settings`). Mantenha o `id`. Nunca troque credenciais sem pedido.
- `sql/`: próximo número livre (`NNN_assunto.sql`; olhe a pasta: em 07/12/2026, o 147; o 140 fica para o PR que tira o Chatwoot do site, DEC-288). Um arquivo aplicado nunca é editado; para corrigir, crie outro. Sem `BEGIN/COMMIT` (o arquivo inteiro já roda numa transação). Evite `CREATE INDEX CONCURRENTLY`. Do `sql/054` em diante, os dois primeiros comandos são `SET LOCAL lock_timeout = '5s';` e `SET LOCAL statement_timeout = '60s';` (até 5 minutos): o arquivo falha rápido em vez de travar a agenda ou o cadastro (DEC-122; o `verificar.mjs` confere).
- `sql/historico/`: estrutura do banco até a criação do repositório, idêntica à produção (conferido em 08/10/2026). Ordem e origem de cada tabela no `LEIA-ME.md`. Novos arquivos `sql/` seguem o mesmo modelo: cabeçalho (o que é, quem usa, pode rodar de novo), `IF NOT EXISTS` e um comentário por coluna.
- Banco (Postgres): desde a Fase 4 (concluída em 04/12/2026; plano `docs/planos/2026-12-01-fase4.md`, DEC-233, DEC-244, DEC-249, DEC-253 e DEC-255), os dados do produto ficam no banco `rxsync` do Postgres do modelo "n8n with Postgres" (`rxsync-pg`, com o usuário `rxsync_n8n`, ADR 0012), o banco da Evolution no Postgres dentro do Compose dela (`rxsync-evolution-pg`, DEC-255) e o do Chatwoot no Postgres do próprio Compose do Chatwoot, no mesmo projeto; o Postgres dedicado antigo e o Adminer saíram, e o que se fazia no Adminer passa ao terminal do Postgres (README). 82 tabelas, todas da RXSync (contadas em 06/12/2026 no banco-modelo dos cenários, com todos os `sql/` até o 141, sem o 140). O projeto do antigo cliente Enterprise saiu por inteiro (DEC-221, #267, substitui a DEC-153): a demonstração por link do antigo cliente Enterprise do site, o workflow 42 e, no `sql/107`, as 5 tabelas e as 8 funções `demo_*`; o repositório do antigo cliente Enterprise foi apagado em 30/11/2026. O plano Enterprise e a API (26 a 28, `api_chaves`, `rx_plano_enterprise`) ficam. A prospecção saiu em 01/12/2026 (DEC-224, #295): os workflows 50 a 54 e, no `sql/109`, os trechos dela nas funções da Central; as 27 tabelas `prosp_*`, as 126 funções `rx_prosp_*` e `rx_central_prosp*`, os 3 gatilhos, as 5 sequências `prosp_seq_*` e as colunas `cadastro.origem_clique` e `cadastro.origem_campanha` saíram no `sql/112` (DEC-224), sem guardar os dados. A lista completa, com quem lê e quem grava cada uma, está em `docs/mapa/banco.md` (seção 8).
  - clínica e site: `cadastro` (antes a planilha), `faq`, `nichos`, `uso_mensagens`, `documentos_recebidos`, `mini_teste`, `avisos_internos_dia`, `conversas_envios` (o envio das conversas no fim do contrato, sql/059, DEC-131), `atendimento_chamados` ("Precisam de você" em Hoje: pedido de pessoa e urgência, 30 dias, sql/067, DEC-171);
  - entrada do painel (sql/042, workflow 29, DEC-097): `painel_usuarios` (dono e equipe, sql/051, DEC-115), `painel_desafios`, `painel_sessoes`, `painel_aparelhos`, `painel_registro`; exclusão da conta (sql/051, DEC-114): `conta_exclusoes`; códigos de uso único entre os workflows 10, 13, 24 e 26 (sql/062, DEC-148): `painel_codigos`. O painel só entra pela sessão (sql/100 e sql/101, DEC-212 e DEC-213): nenhum workflow lê token do pedido, e a `token_autoedicao` do cadastro é só a chave interna da clínica; as propostas de ajuste do assistente de gestão (sql/094, DEC-209): `assistente_propostas`;
  - agenda: `agendamentos`, `grade_horarios`, `fila_espera`, `feriados_regras`, `feriados_config`, `integracoes_agenda`, `integracao_pendencias` (o que a equipe faz à mão no Reservio, sql/078, DEC-173), `medicos`, `tipos_consulta`, `grade_medicos`, `funcoes_medico`, `perguntas_preconsulta`, `respostas_preconsulta`;
  - pacientes: `pacientes`, `pacientes_juntados`, `pacientes_exclusoes`, `importacoes_pacientes`, `relacionamento_envios`, `clinica_ultimo_envio`;
  - API e avisos (Enterprise): `api_chaves`, `api_uso`, `api_envios`, `avisos_destinos`, `avisos_saida`, `avisos_teste_recebidos`;
  - pagamento das consultas e importação da agenda (sql/037 a 039, DEC-091 a DEC-093): `integracoes_pagamento`, `pagamentos_consulta`, `aceites_documentos`, `importacoes_agenda`, `pagamentos_reservas` (sql/053);
  - sistema: `config_segredos`, `deploy_sql`, `conferencias_sql`, `precos` (os preços oficiais, sql/046), `estado_workflows` (o que o 13 e o 23 lembram entre rodadas, sql/046; o 10, a contagem das assinaturas, sql/052, e a retomada reservada, sql/054; o 00, o aviso do dia sem Web Crypto, `00_aviso`; o 03, os contatos antigos do Chatwoot, `03_contatos_antigos`, sql/062, DEC-149; a data da troca para os Termos v7, `termos`, sql/063, DEC-150), `asaas_eventos_vistos` (avisos do Asaas já tratados, sql/053);
  - Central RXSync (sql/027 a 030, workflows 04, 05 e 06, `docs/mapa/central.md`): `central_acesso`, `central_desafios`, `central_sessoes`, `central_registro`, `central_config`, `central_avisos`, `central_falhas`, `pedidos_demonstracao`, `central_whatsapp`, `central_github`, `indicadores_dia`, `recursos_liberados`, `aceites_registro`, `combinados_comerciais`, `central_pedidos_asaas`, `asaas_fotos`, `central_lembrancas` (aparelhos lembrados, sql/048, DEC-109), `central_aparelhos` (Face ID, sem uso desde o sql/048), `central_recuperacao` (os códigos de recuperação do app autenticador, vazia e sem uso desde a DEC-186, sql/083); notificações no aparelho (sql/082, DEC-181): `central_push` e `painel_push`; IA da Central (sql/061, workflow 06, DEC-145): `central_ia_pedidos` e `central_ia_propostas`. O 06 só chama as `rx_central_ia_*`, não guarda execuções e o aviso de falha leva só o tipo do erro (o `verificar.mjs` confere);
  - WhatsApp e avisos: a credencial "Evolution API" (a chave geral da Evolution) fica só nos que chamam a Evolution de verdade (05, 10, 12, 13, 23, 25 e 31); os avisos internos vão ao 02 por dentro do n8n, pelos nós "Notificar (assunto)" ("Executar workflow", sem webhook e sem senha, DEC-296), e o `verificar.mjs` confere. As ferramentas da IA do 10 também vão por dentro do n8n ("Call n8n Workflow Tool": a "Ferramenta da IA" do 10 e o "Quando chamado (24 ou IA do 10)" do 12); nenhum webhook usa a credencial como senha.
- Recursos por plano (DEC-063, DEC-102; o teste grátis novo libera o Gestão pela própria `rx_recursos`, DEC-166): nunca confira o nome do plano num workflow; pergunte à `rx_recursos(c)` (ou `rx_plano(c.plano)`, `rx_plano_enterprise`). Plano vazio ou desconhecido = Essencial. O `verificar.mjs` acusa.
- Preços: só na tabela `precos` (`rx_precos`, `rx_preco_oficial`); mudar um preço = SQL novo + a cópia do site (`precos_oficiais.json` do `rxsync`).
- Gravação em `cadastro`/`faq`/`nichos`: `rx_tabela_atualizar(tabela, chave, dados)` e `rx_tabela_inserir(tabela, dados)`. As antigas `rx_planilha_*` saíram no `sql/104`.
- Guarde CPF, CNPJ e telefones só com dígitos (o apóstrofo era coisa da planilha).
- Mapa (DEC-008, #88): todo PR que mudar um fluxo (workflow, SQL, página do site ou do painel) atualiza no mesmo PR a página correspondente de `docs/mapa/` (diagrama, tabela de origem e destino, "Pontos de atenção" e "Decisões"). Se a mudança corrigir um ponto de atenção, tire o ponto da lista. Se o PR for no site (`rxsync`), atualize o mapa num PR aqui no `rxsync-sistema` e diga a ordem do Merge. O `verificar.mjs` avisa (sem bloquear) quando um workflow ou SQL muda sem a página dele.
- Decisões: toda decisão nova entra em `docs/decisoes.md` (próximo `DEC-NNN` no topo do arquivo), no mesmo PR que a aplica. Issues e PRs citam o número. Decisão que muda outra marca a antiga como "substituída por DEC-NNN".
- Ler decisões: leia o `docs/decisoes-indice.md` (só as vigentes, gerado pelo `scripts/decisoes_indice.mjs`, que o `verificar.mjs` roda) e busque o trecho com grep (`grep -n -A30 '^### DEC-NNN' docs/decisoes.md`); nunca leia o `docs/decisoes.md` inteiro (DEC-308).
- Issues: só neste repositório (o `rxsync` é público), no modelo `.github/ISSUE_TEMPLATE/pendencia.md` (o mesmo da #66), com uma etiqueta de prioridade (P1 a P4), uma de tipo e as de área. Toda Issue nova entra no índice da #89. As etiquetas mudam em `.github/etiquetas.json` e são aplicadas pela Action "Sincronizar etiquetas".
- PR: use o modelo `.github/pull_request_template.md`.
- Front (DEC-156, concluído em 26/10/2026): o painel da clínica é o `/painel/` do site (a página do painel antigo saiu, DEC-213), tudo no visual do Âncora (`assets/ancora/` do `rxsync`); o mapa do painel novo, o dicionário de nomes e os caminhos que o servidor cita estão em `docs/mapa/painel-novo.md`, e o que ficou para depois, no "Fora do escopo" do `docs/front/plano.md`. Texto novo (resposta, e-mail, aviso) usa os nomes do dicionário (seção 2), e e-mail novo segue a moldura da P12 (o `verificar.mjs` confere).
- A Maria (ADR 0014, DEC-258): o que ela pode dizer sobre a RXSync fica em `maria/conhecimento.md` (o modelo
  `templates/maria-conhecimento.md` do `saas-standards`), com as perguntas em `maria/perguntas.json`; preço só por
  marcador, nunca "R$" nem desconto; o modelo de alto risco só muda com "travado" no título do PR. O `verificar.mjs`
  confere (`scripts/maria_conhecimento.mjs`), e a Action "Publicar na Maria" manda no Merge, desligada até o Jean gravar
  os segredos. Tudo o que fala com a Maria nasce desligado e sem chave no repositório.
- Outros documentos: `docs/inventario.md` (repositórios, acessos e servidores), `docs/lgpd/` (registro das operações de tratamento, rascunho), `docs/testes/roteiro-final.md` (o roteiro final de testes do Jean, #168; os caminhos dele são conferidos), `docs/auditorias/` (auditorias e cruzamentos, DEC-118) e `docs/mapa/funcionalidades.md` (o catálogo de tudo o que a plataforma faz, atualizado em todo PR que muda uma funcionalidade, DEC-130). Guias do site (DEC-172): a lista de trabalho é o `docs/front/guias.md`; os textos vão no `rxsync`, um PR por guia. Nada de `docs/` vai para o `rxsync`, que é público.
- Caminhos (#219): antes de passar um caminho ao Jean ou a uma clínica ("Agenda › Ajustes da agenda › Feriados"), em resposta, e-mail, aviso, Issue ou PR, confira que ele existe como toque: a lista é a `scripts/caminhos_validos.json` (cópia da do `rxsync`, gravada pelo `painel_alcance.mjs --gravar`, com os botões de cada tela e o catálogo dos campos do painel) e o `verificar.mjs` acusa caminho que não existe nos workflows, nos SQL, em `docs/mapa/`, em `docs/lgpd/`, em `docs/testes/`, no `README.md`, neste arquivo e na descrição do PR (DEC-208). Nome de botão vai entre aspas no fim (`Segurança › "Sair de todos os aparelhos"`) e é conferido com os botões daquela tela. Os documentos históricos (`docs/decisoes.md`, `docs/front/plano.md`, `docs/planos/`, `docs/pente-fino/`) levam a marca "caminhos-antigos: começo" no alto e não são conferidos. Mudou um caminho no painel ou na Central: grave a lista no `rxsync`, copie para cá no mesmo par de PRs e rode `node scripts/ia_listas.mjs --gravar`.
- Assistentes (06 e 13; DEC-207, DEC-209): os lugares que elas citam, o nó "Conferir caminhos da resposta" e a lista dos ajustes que o assistente de gestão muda são **gerados** (`scripts/ia_listas.mjs --gravar`) da lista dos caminhos e do `scripts/ajustes_assistente.json`; não edite esses trechos à mão (o `verificar.mjs` acusa). O assistente de gestão só muda um ajuste por proposta confirmada (`sql/094`); o que fica de fora está no `ajustes_assistente.json` e só muda por decisão do Jean.
- Antes de abrir o PR: `node scripts/verificar.mjs`.
- O site fica em `BlushingMoonlight/rxsync` (GitHub Pages).

## Onde paramos (em 06/12/2026)

- Até a DEC-221 (o registro completo em `docs/decisoes.md`): a fila do Asaas (DEC-205 e 206), os lugares das assistentes
  gerados e os caminhos conferidos (DEC-207 a 209), o painel antigo, o link `?t=` e as demonstrações por link fora
  (DEC-212 a 214), o pente fino de 18/11 (DEC-215 a 218, `sql/103` e `sql/104`), o plano de zerar (`docs/planos/2026-11-18-zerar.md`,
  #283; DEC-219) e o projeto do antigo cliente Enterprise fora (DEC-221, `sql/107`).
- DEC-222, 228, 231 e 232: o bloco do `saas-standards` (Merge do orquestrador com a CI verde, ADR 0008; o design por
  pesquisa, protótipo em HTML e código, ADR 0004); a prova do GitHub no 00 pelo crypto do Node, com o método no resumo.
- DEC-223, 226 e 227: a clínica CLI-904 paga por Pix combinado fora do Asaas (`sql/108`, marcado na Central pelo
  `sql/111`), sem atraso nem suspensão; sem cobrança em 15/12/2026, a próxima em 15/01/2027 (`sql/113`).
- DEC-224 e 229: a prospecção saiu (`sql/109` e `sql/112`, sem guardar os dados) e o formulário da AVX saiu do RXSync
  (`sql/114`); PR que depende de outro tem a base na branch do outro. DEC-230: o e-mail recebido se lê no Resend.
- Fase 4 (ADR 0011 e 0012; plano `docs/planos/2026-12-01-fase4.md`), **concluída em 04/12/2026**: o n8n no modelo
  "n8n with Postgres" (banco `rxsync`), o Chatwoot e a Evolution nos endereços automáticos, o banco e o Redis da
  Evolution dentro do Compose dela; o Postgres antigo, o Adminer, o n8n antigo e os domínios `app.` e `api.` fora; o n8n
  no fuso de Brasília (DEC-256). O WhatsApp que cai (DEC-251, 252 e 257, `sql/120`): o código direto no "Reconectar", a
  vigia de 5 em 5 minutos e o aparelho desfeito avisado na hora.
- DEC-237 a 243: os Termos v10, a credencial única do Postgres (risco aceito), o padrão de nomes da #265, as respostas
  do redesenho (`docs/front/redesenho.md`) e o código do WhatsApp que não vem (`sql/116`). DEC-248: as telas do Reservio
  no padrão do painel (#223, fechada em 05/12, `sql/118`).
- O plano da Maria (DEC-258 a 261, 266 a 269, 278 e 279; `sql/121` a `sql/127`, `sql/134` e `sql/135`; workflows 44, 45
  e 46): o `maria/conhecimento.md`, a caixa do WhatsApp, a fila `maria_saida`, o lead novo sempre com e-mail ao Jean e à
  Maria, os leads na Central, o chat da Maria no site, a pessoa que saiu e os avisos das clínicas clientes. Tudo o que
  fala com a Maria nasce desligado (J-87).
- DEC-272, 282 e 284 (a assistente das clínicas, a Rúbia, `docs/front/rubia-naturalidade.md`): só mensagem nova, uma vez
  cada (`sql/128`); calada 12 horas depois que a clínica responde; a apresentação como assistente virtual uma vez, até 3
  balões curtos, nunca a mesma pergunta de novo; a retomada saiu do 10 (a `rx_retomada_reservar` saiu no `sql/141`,
  DEC-289).
- DEC-270, 271, 273 a 275 e 277: as Q-CP1 e os 29 achados do ajuste fino aprovados e aplicados no painel e na Central
  (`sql/131` e `sql/133`); o AF-1 e o AF-27 só com a troca do Asaas.
- Cadastro progressivo (DEC-263, 265, 270, 280, 281, 283 a 285; plano `docs/planos/2026-12-05-cadastro-progressivo.md`):
  o CP-1 (o desenho) e o CP-2 (`sql/136`: a conta pelo código no e-mail, sem senha e sem plano, um teste por WhatsApp, o
  mínimo e o `entrar_email`) saíram; o CP-4 (`sql/137`: Conta › Plano e pagamento › "Escolher o plano", o
  `assinatura_escolher_plano` do 24) saiu antes do CP-3; o CP-3 (`sql/138`, a Política v30): o contratar só cria a conta
  e o painel abre no primeiro acesso ("Sobre a clínica" e "Conectar o WhatsApp"). Quem está no meio do cadastro antigo
  segue pelos links do e-mail (o `onboarding.html`, o `conectar.html` e o link de pagamento) até o CP-5 (DEC-281);
  faltam o CP-5 (o resto em contexto), o CP-6 (a retomada) e o CP-7 (a medição).
- Os Termos: a v11 com a Política v29 (DEC-262 e 276, `sql/132`) e a **v12** (DEC-286, `sql/139`), que descreve o
  contratar novo (sem CPF nem CNPJ, o aceite único, o registro do aceite com o nome, o e-mail e o WhatsApp, um teste por
  WhatsApp, o painel também só com um código no e-mail); vale nos contratos novos desde o Merge. DEC-290 (`sql/142`): as
  chaves dos Termos saíram da Central; a versão vale sozinha (contrato novo na hora; quem já é cliente, 30 dias depois do
  aviso por e-mail que o 25 manda sozinho a partir da publicação, com a data de cada clínica em `termos_avisos`; o aceite
  antecipado pela faixa "Termos atualizados" fica).
- DEC-291 (`sql/143` e `sql/144`, decisões do Jean de 06/12/2026): o chat do site sem a caixa (`sql/143`: a base legal é
  o pedido do titular, "Pediu resposta" na Central) e ligado do lado da RXSync por último (`sql/144`: o `chat.iniciado`
  na `maria_eventos`, depois de a Maria ler a base legal), sem o nome da Maria na janela ("RXSync" e
  "Atendimento automatizado"), sem o atalho para o chat da equipe e, fora do ar, o formulário de contato; Política v31.
- DEC-293 (`sql/145`, aprovada pelo Jean em 07/12/2026): o chat do site só cai com a fila parada de verdade (2 pedidos
  sem entrega há mais de 10 minutos ou 1 há mais de 30, entre os das últimas 2 horas), e o 44 avisa em Alertas uma vez
  por hora enquanto durar.
- DEC-287: o desenho do programa de indicação (`docs/front/indicacao.md`, as pranchetas no `rxsync`) espera o ok do Jean
  e as respostas às Q-IND-1 a Q-IND-19; o código só depois, desligado (`indicacao_ligada`), com os Termos v13.
- DEC-288 (depois desta pilha, à espera): o Chatwoot sai do site, com o `sql/140` e a Política v31. DEC-289: o
  fechamento (o mapa, o índice e este trecho em dia; o pente fino do código, `sql/141`).
- A fila (DEC-245; nenhuma Issue sem etapa): #220, o Reservio (falta o R-14 da parte P da #168); #66 e #323, o Asaas fora
  do sandbox, quando o token de produção sair (o último PR); #168, o roteiro final de testes do Jean; #94, a senha
  própria dos avisos internos; #265, a padronização dos nomes. A #89 e a #167 acompanham todas. O detalhe das tarefas
  do Jean fica na #167; a lista única é a saas-standards#2 (ADR 0015), que só o orquestrador escreve.
- A fonte de verdade é a #89 (índice); as tarefas do Jean ficam na saas-standards#2, com o detalhe do RXSync na #167; se este trecho divergir delas, valem elas.
