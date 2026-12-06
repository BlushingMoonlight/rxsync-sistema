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
- `sql/`: próximo número livre (`NNN_assunto.sql`; olhe a pasta: em 06/12/2026, o 140). Um arquivo aplicado nunca é editado; para corrigir, crie outro. Sem `BEGIN/COMMIT` (o arquivo inteiro já roda numa transação). Evite `CREATE INDEX CONCURRENTLY`. Do `sql/054` em diante, os dois primeiros comandos são `SET LOCAL lock_timeout = '5s';` e `SET LOCAL statement_timeout = '60s';` (até 5 minutos): o arquivo falha rápido em vez de travar a agenda ou o cadastro (DEC-122; o `verificar.mjs` confere).
- `sql/historico/`: estrutura do banco até a criação do repositório, idêntica à produção (conferido em 08/10/2026). Ordem e origem de cada tabela no `LEIA-ME.md`. Novos arquivos `sql/` seguem o mesmo modelo: cabeçalho (o que é, quem usa, pode rodar de novo), `IF NOT EXISTS` e um comentário por coluna.
- Banco (Postgres): desde a Fase 4 (concluída em 04/12/2026; plano `docs/planos/2026-12-01-fase4.md`, DEC-233, DEC-244, DEC-249, DEC-253 e DEC-255), os dados do produto ficam no banco `rxsync` do Postgres do modelo "n8n with Postgres" (`rxsync-pg`, com o usuário `rxsync_n8n`, ADR 0012), o banco da Evolution no Postgres dentro do Compose dela (`rxsync-evolution-pg`, DEC-255) e o do Chatwoot no Postgres do próprio Compose do Chatwoot, no mesmo projeto; o Postgres dedicado antigo e o Adminer saíram, e o que se fazia no Adminer passa ao terminal do Postgres (README). 76 tabelas, todas da RXSync (contadas em 01/12/2026 no banco-modelo dos cenários, com todos os `sql/` até o 112). O projeto do antigo cliente Enterprise saiu por inteiro (DEC-221, #267, substitui a DEC-153): a demonstração por link do antigo cliente Enterprise do site, o workflow 42 e, no `sql/107`, as 5 tabelas e as 8 funções `demo_*`; o repositório do antigo cliente Enterprise foi apagado em 30/11/2026. O plano Enterprise e a API (26 a 28, `api_chaves`, `rx_plano_enterprise`) ficam. A prospecção saiu em 01/12/2026 (DEC-224, #295): os workflows 50 a 54 e, no `sql/109`, os trechos dela nas funções da Central; as 27 tabelas `prosp_*`, as 126 funções `rx_prosp_*` e `rx_central_prosp*`, os 3 gatilhos, as 5 sequências `prosp_seq_*` e as colunas `cadastro.origem_clique` e `cadastro.origem_campanha` saíram no `sql/112` (DEC-224), sem guardar os dados. A lista completa, com quem lê e quem grava cada uma, está em `docs/mapa/banco.md` (seção 8).
  - clínica e site: `cadastro` (antes a planilha), `faq`, `nichos`, `uso_mensagens`, `documentos_recebidos`, `mini_teste`, `avisos_internos_dia`, `conversas_envios` (o envio das conversas no fim do contrato, sql/059, DEC-131), `atendimento_chamados` ("Precisam de você" em Hoje: pedido de pessoa e urgência, 30 dias, sql/067, DEC-171);
  - entrada do painel (sql/042, workflow 29, DEC-097): `painel_usuarios` (dono e equipe, sql/051, DEC-115), `painel_desafios`, `painel_sessoes`, `painel_aparelhos`, `painel_registro`; exclusão da conta (sql/051, DEC-114): `conta_exclusoes`; códigos de uso único entre os workflows 10, 13, 24 e 26 (sql/062, DEC-148): `painel_codigos`. O painel só entra pela sessão (sql/100 e sql/101, DEC-212 e DEC-213): nenhum workflow lê token do pedido, e a `token_autoedicao` do cadastro é só a chave interna da clínica; as propostas de ajuste do assistente de gestão (sql/094, DEC-209): `assistente_propostas`;
  - agenda: `agendamentos`, `grade_horarios`, `fila_espera`, `feriados_regras`, `feriados_config`, `integracoes_agenda`, `integracao_pendencias` (o que a equipe faz à mão no Reservio, sql/078, DEC-173), `medicos`, `tipos_consulta`, `grade_medicos`, `funcoes_medico`, `perguntas_preconsulta`, `respostas_preconsulta`;
  - pacientes: `pacientes`, `pacientes_juntados`, `pacientes_exclusoes`, `importacoes_pacientes`, `relacionamento_envios`, `clinica_ultimo_envio`;
  - API e avisos (Enterprise): `api_chaves`, `api_uso`, `api_envios`, `avisos_destinos`, `avisos_saida`, `avisos_teste_recebidos`;
  - pagamento das consultas e importação da agenda (sql/037 a 039, DEC-091 a DEC-093): `integracoes_pagamento`, `pagamentos_consulta`, `aceites_documentos`, `importacoes_agenda`, `pagamentos_reservas` (sql/053);
  - sistema: `config_segredos`, `deploy_sql`, `conferencias_sql`, `precos` (os preços oficiais, sql/046), `estado_workflows` (o que o 13 e o 23 lembram entre rodadas, sql/046; o 10, a contagem das assinaturas, sql/052, e a retomada reservada, sql/054; o 00, o aviso do dia sem Web Crypto, `00_aviso`; o 03, os contatos antigos do Chatwoot, `03_contatos_antigos`, sql/062, DEC-149; a data da troca para os Termos v7, `termos`, sql/063, DEC-150), `asaas_eventos_vistos` (avisos do Asaas já tratados, sql/053);
  - Central RXSync (sql/027 a 030, workflows 04, 05 e 06, `docs/mapa/central.md`): `central_acesso`, `central_desafios`, `central_sessoes`, `central_registro`, `central_config`, `central_avisos`, `central_falhas`, `pedidos_demonstracao`, `central_whatsapp`, `central_github`, `indicadores_dia`, `recursos_liberados`, `aceites_registro`, `combinados_comerciais`, `central_pedidos_asaas`, `asaas_fotos`, `central_lembrancas` (aparelhos lembrados, sql/048, DEC-109), `central_aparelhos` (Face ID, sem uso desde o sql/048), `central_recuperacao` (os códigos de recuperação do app autenticador, vazia e sem uso desde a DEC-186, sql/083); notificações no aparelho (sql/082, DEC-181): `central_push` e `painel_push`; IA da Central (sql/061, workflow 06, DEC-145): `central_ia_pedidos` e `central_ia_propostas`. O 06 só chama as `rx_central_ia_*`, não guarda execuções e o aviso de falha leva só o tipo do erro (o `verificar.mjs` confere);
  - WhatsApp: a credencial "Evolution API" está em muitos workflows porque é também a senha do `/notificar` (#94, seção 4); os que chamam a Evolution de verdade são o 05, 10, 12, 13, 23, 25 e 31.
- Recursos por plano (DEC-063, DEC-102; o teste grátis novo libera o Gestão pela própria `rx_recursos`, DEC-166): nunca confira o nome do plano num workflow; pergunte à `rx_recursos(c)` (ou `rx_plano(c.plano)`, `rx_plano_enterprise`). Plano vazio ou desconhecido = Essencial. O `verificar.mjs` acusa.
- Preços: só na tabela `precos` (`rx_precos`, `rx_preco_oficial`); mudar um preço = SQL novo + a cópia do site (`precos_oficiais.json` do `rxsync`).
- Gravação em `cadastro`/`faq`/`nichos`: `rx_tabela_atualizar(tabela, chave, dados)` e `rx_tabela_inserir(tabela, dados)`. As antigas `rx_planilha_*` saíram no `sql/104`.
- Guarde CPF, CNPJ e telefones só com dígitos (o apóstrofo era coisa da planilha).
- Mapa (DEC-008, #88): todo PR que mudar um fluxo (workflow, SQL, página do site ou do painel) atualiza no mesmo PR a página correspondente de `docs/mapa/` (diagrama, tabela de origem e destino, "Pontos de atenção" e "Decisões"). Se a mudança corrigir um ponto de atenção, tire o ponto da lista. Se o PR for no site (`rxsync`), atualize o mapa num PR aqui no `rxsync-sistema` e diga a ordem do Merge. O `verificar.mjs` avisa (sem bloquear) quando um workflow ou SQL muda sem a página dele.
- Decisões: toda decisão nova entra em `docs/decisoes.md` (próximo `DEC-NNN` no topo do arquivo), no mesmo PR que a aplica. Issues e PRs citam o número. Decisão que muda outra marca a antiga como "substituída por DEC-NNN".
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

## Onde paramos (em 04/12/2026)

- DEC-205 e DEC-206: excluir, congelar, renovar e reativar a clínica pela fila do Asaas.
- DEC-207 a DEC-209: os lugares das assistentes são gerados; caminhos conferidos; o assistente de gestão muda ajuste só por proposta confirmada.
- DEC-210 e DEC-211: GEO (robots e lastmod, sem llms.txt); da DEC-211 ficou só o preço da OpenAI em Métricas (o resto, substituído pela DEC-224).
- DEC-212 a DEC-214: saem o link `?t=` e o painel antigo (sql/100 e sql/101) e as demonstrações por link (sql/102, workflow 43); Política v23.
- Pente fino concluído em 18/11/2026 (`docs/pente-fino/LEIA-ME.md`, relatórios em `docs/auditorias/`): DEC-215 (sql/103), DEC-216 a DEC-218; o sql/104 tirou as funções sem uso.
- Plano de zerar (`docs/planos/2026-11-18-zerar.md`, #283): duas trilhas, a do Jean (#167) e a do Claude (#89). DEC-219: Termos v9 e Política v24 (aplicam a DEC-195, a DEC-216 e a DEC-218), a chave `termos_v9` e as versões novas aceitas no painel (sql/105).
- DEC-220: "Números que ela não responde" com até 3000 letras (sql/106), para a primeira clínica de verdade.
- DEC-221: o projeto do antigo cliente Enterprise saiu por inteiro (#267), sem guardar os dados nem o repositório; Política v25 no site; as `demo_*` saíram no sql/107; concluída em 30/11/2026 (#267 fechada).
- DEC-222: o repositório adota o `saas-standards` (o bloco no topo deste arquivo, hoje a v9: o design por pesquisa, protótipo em HTML e código, ADR 0004); o Merge passa a ser do orquestrador, com a CI verde (ADR 0008).
- DEC-223: a clínica que paga por Pix combinado fora do Asaas (`pagamento_fora_asaas`, sql/108) não recebe atraso nem suspensão e vê "Pagamento por Pix combinado com a RXSync" no painel; o WhatsApp que cai vira faixa no painel e e-mail à clínica (o 23 e o 24).
- DEC-224: a prospecção saiu (#295): os workflows 50 a 54 (ficam 27), o sql/109 (as funções da Central sem ela; o preço do token da OpenAI em 2 chaves da `central_config`) e o sql/112 (as 27 tabelas `prosp_*`, as funções e as origens do cadastro saíram, sem guardar os dados); Política v26 no site; a publicação arquiva no n8n o workflow que saiu da pasta. Concluída com o sql/112.
- DEC-226: o Pix combinado fora do Asaas marcado e desmarcado pela Central (ficha › Cobrança, nível 3, sql/111).
- DEC-227: a clínica CLI-904 fica: sem cobrança em 15/12/2026, a próxima em 15/01/2027, sem cancelamento (sql/113). O bloco do `saas-standards` passou à v7 (ADR 0012).
- DEC-228: a prova do GitHub no 00 pelo crypto do Node (`NODE_FUNCTION_ALLOW_BUILTIN=crypto` no Compose do n8n), com o Web Crypto e o token de reserva.
- DEC-229: o formulário da AVX saiu do RXSync (nada no 41 nem no 02); os avisos dela na Central e o assunto AVX saíram no sql/114, sem exportar. O sql/114 entrou em 01/12/2026 junto com o #305, antes do ok do Jean (a branch do #305 continha a do #304); os dados apagados eram os que o #304 descrevia e que já iam sair. Daqui em diante, PR que depende de outro tem a base na branch do outro, nunca na `main`.
- DEC-230: o e-mail recebido continua só com o aviso no 41; o Jean lê no Resend, inclusive o `contato@` (o canal da Política para os titulares), e responde pelo próprio e-mail.
- DEC-231: bloco v9 (ADR 0004 reescrito): o design segue pesquisa → protótipo em HTML → código; a ferramenta de design de terceiros saiu de tudo.
- DEC-232: o resumo da Action "Publicar" diz por qual método o 00 conferiu a prova do GitHub (crypto do Node, Web Crypto ou só o token).
- DEC-234 a DEC-236 (Fase 4): a clínica CLI-903 fica "Suspenso" e não vem; o Chatwoot e a Evolution nos endereços automáticos e a Política v27; o workflow 07 e a Action "Fase 4" (temporários) montaram, copiaram e conferiram o banco novo e saíram depois da trilha 3, com o 10 aceitando só o endereço novo do Chatwoot.
- DEC-237 a DEC-243: os Termos v10 com a BrasilAPI, o sslip.io e o Reservio no Anexo II; a credencial única do Postgres fica
  (risco aceito); o padrão de nomes da #265 (Q-265-1 a 11); as respostas do redesenho (Q-RD-1 a 8) e o card do CFM sem
  "Pronta para"; a Fase 4 anda de dia, com só as janelas longas à noite; o código do WhatsApp que não vem no Reconectar
  (sql/116, a Evolution na v2.3.8).
- Fase 4 (ADR 0011 e 0012; DEC-233, DEC-244, DEC-246, DEC-249, DEC-250, DEC-253, DEC-255 e DEC-256; plano `docs/planos/2026-12-01-fase4.md`),
  **concluída em 04/12/2026**, toda no mesmo dia a partir da trilha 2 (DEC-253): a trilha 1 em 02/12 (o Chatwoot e a Evolution nos endereços automáticos); a trilha 2 em
  04/12 (o n8n no modelo "n8n with Postgres", no `rxsync-n8nwithpostgres-a30144-…`, com o banco `rxsync`; os workflows e
  as credenciais vieram do SQLite do n8n antigo pela linha de comando, criptografadas e com a mesma chave, DEC-249; #319
  e `rxsync` #153); a trilha 3 em 04/12, antes de a clínica CLI-904 reconectar o WhatsApp (só a Evolution, no `rxsync-evolution-pg`, dentro do Compose dela; o Chatwoot já tinha o Postgres dele); o fim em 04/12 (a
  cópia completa do Postgres antigo, testada e apagada no mesmo dia; o PR 6, sem o 07; o Postgres antigo, o Adminer e o
  n8n antigo, parado desde a janela, fora; a chave geral da Evolution trocada e o Redis dela dentro do Compose; os domínios antigos `app.` e `api.` e o DNS, DEC-250; por último, o PR 7).
  O n8n roda no fuso de Brasília desde o fim (DEC-256): o 23 dos grupos às 4h e o 31 às 8h10. O Redis antigo da Evolution
  já não existia no fim; a falta dele é a causa provável das quedas do WhatsApp da clínica CLI-904 desde 28/11 (DEC-256).
- DEC-251 e DEC-252 (o WhatsApp da clínica CLI-904 que cai, plano `docs/planos/2026-12-04-whatsapp-que-cai.md`): o
  "Reconectar ou trocar o número" mostra o código direto (com a conexão travada, o 23 desfaz a sessão antes; no celular da
  clínica, o código de números; o "Reconectar" da faixa já começa); a vigia religa a conexão travada uma vez por queda,
  nunca desconecta, e o alerta da queda traz o motivo guardado pela Evolution. Entraram em 04/12/2026, logo depois da
  trilha 3 (DEC-253).
- DEC-257: a vigia do 23 de 5 em 5 minutos (alerta com 10 minutos fora); o aparelho desfeito pelo WhatsApp (401 ou 403)
  avisado na hora como "precisa reconectar" ao Jean, à clínica, na faixa do painel e na Central (`sql/120`); o 10 ignora o
  contato-robô `123456`; os registros da Evolution sem o conteúdo das mensagens (`LOG_LEVEL=ERROR,WARN`, J-86).
- DEC-258 (passo 9 do plano da Maria): o `maria/conhecimento.md`, as perguntas, a conferência e a Action "Publicar na
  Maria", desligada (J-87).
- DEC-259 (passo 11 do plano da Maria): a caixa do WhatsApp no cadastro, no teste ao vivo e no pedido de demonstração,
  a campanha (UTM) no cadastro e o cadastro parado há 12 meses apagado pelo 03 (`sql/121`); Política v28 no site; os
  Termos v11 propostos para o passo 17 (questão para o Jean).
- DEC-260 (passo 12 do plano da Maria): a fila `maria_saida` (sql/122), os gatilhos do cadastro, do mini teste e do
  pedido de demonstração e o workflow 44, com os 4 tipos ligados na `maria_eventos`; nada sai antes dos segredos (J-87).
- DEC-261 (lead novo nunca sem resposta, decisão do Jean de 04/12/2026): o pedido de demonstração, o cadastro começado e
  o teste ao vivo mandam na hora um e-mail ao Jean (o 41, o 20 e o 40); com a chave da Maria, o lead novo vai sempre a
  ela (`sql/123`). A visão de leads na Central segue o método.
- DEC-262 (J-89): os Termos v10, v11 e v12 saem numa versão só, com um e-mail de 30 dias e um aceite: saíram como os
  Termos v11, com a Política v29 (DEC-276, `sql/132`, a chave `termos_v11`), sem a retomada da DEC-272.
- DEC-263 e DEC-265 (cadastro progressivo): o plano `docs/planos/2026-12-05-cadastro-progressivo.md` (a conta com 4 coisas, o
  mínimo, conectar, o resto em contexto, o CPF ou CNPJ só no pagar), aprovado pelo Jean em 05/12/2026 (DEC-265: só o código no e-mail no começo, o parado antes da conta apagado em 30 dias, o teste sem cartão; o CP-1 para no ok às fotos); a retomada de quem parou:
  WhatsApp da Maria a todos, na cadência do plano dela, com o risco de bloqueio do número dela aceito pelo Jean, e um
  e-mail a todos.
- DEC-264 e DEC-266: os desenhos dos leads na Central (`docs/front/leads.md`) e do chat da Maria no site (`docs/front/chat-maria.md`, o passo 15) aprovados pelo Jean em 05/12/2026; o código segue cada desenho, e o que fala com a Maria nasce desligado.
- DEC-270 e DEC-271 (05/12/2026): as Q-CP1-1 a Q-CP1-7 do cadastro progressivo e os 29 achados do ajuste fino
  (`docs/auditorias/2026-12-05-ajuste-fino.md`) aprovados com as sugestões; o AF-1 e o AF-27 só com a troca do Asaas.
- DEC-280 (o CP-2 do cadastro progressivo, `sql/136`): a conta nasce pelo código no e-mail (`conta_pedir` e
  `conta_confirmar` no 20), sem senha e sem plano, "Em teste"; um teste por WhatsApp; o mínimo (`conta_minimo`) e o
  `entrar_email` no 29; o contratar de hoje segue igual até o CP-3.
- DEC-286 (a resposta do Jean à Q-CP3-10): os Termos v12 descrevem o contratar novo (sem CPF nem CNPJ e com o aceite
  único, o registro do aceite como o código guarda, um teste por WhatsApp, o painel também só com um código no e-mail);
  valem nos contratos novos desde o Merge e, para quem já é cliente, 30 dias depois de o Jean ligar a chave
  `termos_v12` (`sql/139`), no dia do e-mail; a `termos_v11` não precisa ser ligada.
- DEC-248: as telas do Reservio no padrão do painel (#223), aprovadas pelo Jean em 03/12/2026 (`docs/front/reservio-telas.md`); o código saiu no painel, no 12, no 24 e no `sql/118` (o "Desfazer" do "Já fiz" e a trava do serviço do Reservio).
- A fila depois da Fase 4 (DEC-245; nenhuma Issue sem etapa): 1) #220, o Reservio; 2) #223, as telas do Reservio no padrão
  do painel; 3) #66, o Asaas fora do sandbox, com os passos do Jean; 4) #168, o roteiro final de testes do Jean; 5) #94, a
  senha própria dos avisos internos; 6) #265, a padronização dos nomes. A #89 e a #167 acompanham todas.
- Detalhe das tarefas do Jean no RXSync (#167; a lista única é a saas-standards#2, ADR 0015, que só o orquestrador
  escreve): a #167 tem o passo a passo de cada J-NN. Tarefa nova entra na #167 com o passo a passo e vai ao orquestrador
  para a lista única; feita, sai das duas (a #167 foi auditada em 05/12/2026). As da fila: a conta de teste do Reservio
  (#220 e a parte P da #168), os passos do Asaas da #66, quando o token de produção sair (o Asaas segue no sandbox como se fosse a produção; a troca é o último PR), a senha, o WhatsApp
  e a chave sandbox do Asaas da clínica interna nova (#168). Os Termos novos (a v10, a v11 e a v12 juntas) e o e-mail de 30 dias saem no passo 17 do plano da
  Maria (DEC-262).
- A fonte de verdade é a #89 (índice); as tarefas do Jean ficam na saas-standards#2, com o detalhe do RXSync na #167; se este trecho divergir delas, valem elas.
