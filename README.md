# RXSync — sistema

Tudo o que roda por trás da RXSync: os workflows do n8n e as mudanças do banco (Postgres).
O site fica no repositório `rxsync` (público, por causa do GitHub Pages).

## Workflows

Nome sempre no formato **`NN - Área - Nome`**. O número diz a área:

| Nº | Workflow | O que faz |
|---|---|---|
| **00–09 · Sistema** | | |
| 00 | Sistema - Aplicar SQL (GitHub) | recebe do GitHub os arquivos de `sql/` e roda no banco |
| 01 | Sistema - Alerta de erro | quando qualquer workflow falha, anota a falha na Central (Saúde do sistema) e avisa em Avisos pelo 02 (que manda o e-mail dos urgentes); quando a falha é do próprio 02, manda o e-mail direto pelo Resend para contato@rxsync.com.br. Sem Telegram desde a DEC-184. O próprio 01 não tem workflow de erro: se o e-mail também falhar, a falha fica só na lista de execuções do n8n |
| 02 | Sistema - Avisos | grava os avisos internos na Central (Avisos), manda as notificações e o e-mail dos urgentes (até 01/11/2026 se chamava "Notificações no Telegram") |
| 03 | Sistema - Limpeza de dados | todo dia às 3h13, apaga dados com prazo vencido (respostas da pré-consulta 90 dias depois da consulta; registro de uso da API depois de 90 dias; registro de avisos depois de 400 dias; fila de avisos de eventos depois de 30 dias e avisos do receptor de teste depois de 7; pedidos de envio da API depois de 90 dias; Central: registro 12 meses, avisos e falhas 90 dias, pedidos de demonstração 180 dias, indicadores 25 meses; entrada do painel: registro 12 meses, sessões e aparelhos 30 dias depois do fim) |
| 04 | Sistema - Central do administrador | a Central RXSync (`rxsync.com.br/central/`): entrada com e-mail, senha e código no e-mail de cadastro (DEC-186), telas e edições (aba Clientes, DEC-063 a DEC-065); não guarda execuções (`docs/mapa/central.md`) |
| 05 | Sistema - Coleta da central | foto diária dos indicadores, estado do WhatsApp a cada 10 minutos e dados do GitHub (Action `central.yml`) |
| 06 | Sistema - Assistente da Central | a IA da Central (chamada só pelo 04): responde perguntas e prepara propostas que só mudam algo com o Confirmar; não guarda execuções (`docs/mapa/central.md`, DEC-145) |
| **10–19 · Atendimento** | | |
| 10 | Atendimento - IA de atendimento | a assistente que conversa com os pacientes no WhatsApp (e anota quem já conversou com a clínica) |
| 11 | Atendimento - Lembretes e fila de espera | lembretes de consulta, vagas da lista de espera e pesquisa de satisfação (no máximo 1 a cada 30 dias por paciente) |
| 12 | Atendimento - Integração de agenda | sincroniza a agenda com a Reservio |
| 13 | Atendimento - Assistente do dono | assistente de gestão do médico (painel e WhatsApp); consulta pacientes com `ver_paciente`, só leitura |
| 14 | Atendimento - Relacionamento | avisos de retorno vencido e convites para quem sumiu (Gestão, botões no painel) e convite do Google 2 dias depois da pesquisa sem resposta, só para quem já conversou com a clínica |
| **20–29 · Clientes** | | |
| 20 | Clientes - Cadastro | contratação e teste grátis vindos do site |
| 21 | Clientes - Liberar onboarding | manda o link do formulário de implantação |
| 22 | Clientes - Receber onboarding | recebe o formulário de implantação |
| 23 | Clientes - Conexão e go-live | conecta o WhatsApp da clínica e coloca no ar |
| 24 | Clientes - Painel do cliente | o painel da clínica (`rxsync.com.br/painel/`; inclui Pacientes, do Gestão: busca, ficha, juntar, excluir e importação por planilha em lotes de 500; regras em `rx_paciente_painel`, sql/026) |
| 25 | Clientes - Controle do teste grátis | avisos, fim e conversão do teste de 7 dias (apaga todos os dados da clínica 15 dias depois do fim, `rx_clinica_apagar`) |
| 26 | Clientes - API para extensões | API das clínicas Enterprise (chave, paciente, leitura da agenda); ver `docs/api.md` |
| 27 | Clientes - Avisos de eventos | avisa o sistema da clínica Enterprise (agendou, remarcou, cancelou, encaminhado, mensagem da equipe), com assinatura e novas tentativas; ver `docs/api.md` |
| 28 | Clientes - Envio de mensagens | envia as mensagens pedidas pela API (`mensagem_enviar`) da clínica Enterprise, com fila, limites e intervalo entre mensagens; ver `docs/api.md` |
| **30–39 · Financeiro** | | |
| 30 | Financeiro - Cobrança Asaas | cria cobranças e recebe os pagamentos do Asaas |
| 31 | Financeiro - Gestão de assinantes | atrasos, suspensão, cancelamento e resumo do dia (apaga todos os dados da clínica 15 dias depois do fim do contrato, `rx_clinica_apagar`); foto diária das cobranças e, a cada 15 minutos, os pedidos da Central ao Asaas (DEC-064) |
| 32 | Financeiro - Pagamento das consultas | o Asaas DA CLÍNICA (DEC-092): conectar a conta pelo painel, link de pagamento por consulta para a IA, aviso de pagamento conferido pelo token e rotina dos links; separado do Asaas da RXSync (30 e 31) |
| **40–49 · Site** | | |
| 40 | Site - Mini teste | o teste da assistente na página inicial |
| 41 | Site - E-mail e formulário | e-mails de contato e pedidos de demonstração |
| **50–59 · Marketing** | | |
| 50 | Marketing - Busca de leads | busca no Google Maps (SerpAPI) uma página por rodada, só o mínimo de cada negócio, com filtros, exclusões e pontuação no banco (publicado; não faz nada sozinho enquanto as chaves da prospecção estão desligadas, DEC-084; DEC-077) |
| 51 | Marketing - Disparo | uma mensagem por número a cada 2 minutos, com todas as travas no banco e o sorteio do anúncio; envio pelo token da instância (publicado; não faz nada sozinho enquanto as chaves da prospecção estão desligadas, DEC-084; DEC-081) |
| 52 | Marketing - Respostas e IA | webhook dos números `prospec-` (segredo conferido no banco), SAIR, IA com o modelo do 10 e clique no link (publicado; não faz nada sozinho enquanto as chaves da prospecção estão desligadas, DEC-084; DEC-073 a DEC-075) |
| 53 | Marketing - Rotinas e medição | cadastro e pagamento, regras automáticas, classificação das conversas, foto do dia e prazos de guarda (publicado; não faz nada sozinho enquanto as chaves da prospecção estão desligadas, DEC-084; DEC-082) |
| 54 | Marketing - Números de WhatsApp | números de WhatsApp da prospecção ativa (só instâncias `prospec-`), chamado só pelo 04: criar, QR, situação, desconectar, apagar e webhook; vigia a cada 5 minutos e manda os avisos da prospecção ao 02 (`docs/mapa/marketing.md`, DEC-071). Publicado com o relógio de 5 minutos ligado; a vigia só age com uma chave da prospecção ligada (DEC-084) |

Dentro dos workflows, os nós seguem o mesmo jeito: em português, começando pelo que fazem
("Ler cadastro", "Enviar resposta no Chatwoot"). Os avisos internos se chamam **Notificar (assunto)**.
Nos textos, um workflow é citado pelo número ("o workflow 30").

## Pastas

| Pasta | O que tem | O que acontece quando muda na `main` |
|---|---|---|
| `n8n/` | um arquivo por workflow | o workflow é atualizado no n8n e religado |
| `sql/` | mudanças do banco, numeradas (`001_assunto.sql`) | cada arquivo roda **uma vez**, em ordem, inteiro ou nada |
| `sql/historico/` | a estrutura do banco até a criação do repositório, um arquivo por assunto (`01_…` a `11_…`), no mesmo modelo dos novos | nada (registro e instalação do zero) |
| `instalacao/` | o que foi configurado uma única vez | nada |
| `scripts/` | publicação, cópia diária, conferência e simulação local de workflow (`simular_workflow.mjs`, só em banco local; cenários em `scripts/cenarios/`, e os de Pacientes usam os dados de `24_pacientes_dados.sql`; os da Central usam `04_central_dados.sql`; os da prospecção, `54_prospeccao_dados.sql`; `--falhar="Nó"` prova o que acontece quando um nó falha). `rodar_cenarios.mjs` roda os cenários, cada um num banco local novo, e confere o resultado esperado (`_espera`) | — |

Ordem da publicação: o workflow 00 (se mudou), depois o SQL, depois os outros workflows. Se o SQL falhar, nenhum workflow é publicado. Do `sql/054` em diante, todo SQL começa com `SET LOCAL lock_timeout = '5s'` e `SET LOCAL statement_timeout = '60s'`: se outra transação segurar uma tabela, o arquivo falha em segundos (a publicação fica vermelha; é só rodar de novo) em vez de travar a agenda (DEC-122). Hoje cada SQL já aplicado leva cerca de 1 segundo para ser conferido.

**Todo dia às 6h** o GitHub copia os workflows do n8n para a pasta `n8n/` (commits `[backup]`).
Assim, o que for mudado direto na tela do n8n também fica guardado aqui.

## No dia a dia

1. O Claude abre um **pull request** com as mudanças e a explicação.
2. O GitHub confere os arquivos (✓ verde no pull request): JSON válido, nomes no padrão, ligações e referências entre nós, nomes dos SQL.
3. Um revisor independente confere e o orquestrador (a sessão do `saas-standards`) dá o **Merge**, com a CI verde
   (DEC-222). PR que apaga dado em produção espera o seu ok e o snapshot da Hostinger do dia.
4. Em 1 ou 2 minutos está no ar. O resultado aparece na aba **Actions** e na página do commit.

Para desfazer: no pull request, botão **Revert**, e depois Merge do pull request de reversão.

## Documentos

| Documento | O que tem |
|---|---|
| [`docs/mapa/`](docs/mapa/README.md) | o mapa de tudo: workflows, banco, site, painel, jornadas e planos |
| [`docs/decisoes.md`](docs/decisoes.md) | todas as decisões, numeradas (DEC-001…) |
| [`docs/inventario.md`](docs/inventario.md) | os repositórios da conta, quem tem acesso e onde fica cada serviço |
| [`docs/lgpd/`](docs/lgpd/README.md) | registro das operações de tratamento de dados (rascunho para análise do Jean) |
| [`docs/auditorias/`](docs/auditorias/LEIA-ME.md) | auditorias e cruzamentos com o que entrou depois (DEC-118) |
| [`docs/mapa/funcionalidades.md`](docs/mapa/funcionalidades.md) | o catálogo de tudo o que a plataforma faz, por ambiente (DEC-130) |
| [`docs/api.md`](docs/api.md) | a API das clínicas Enterprise |
| [`docs/front/plano.md`](docs/front/plano.md) | o plano do novo front (DEC-156), concluído em 26/10/2026, com o "Fora do escopo" |
| [`docs/projeto-1-gestao-inteligente.md`](docs/projeto-1-gestao-inteligente.md) | o escopo do Projeto 1 |

## Pendências, decisões e andamento

Cada coisa num lugar, sem repetir:

- **Issue:** uma pendência (bug, melhoria, risco, decisão a tomar). Todas ficam **aqui**, inclusive as que são
  corrigidas no site, porque tudo no `rxsync` é público. Modelo: **New issue › Pendência**.
- **#89:** o índice de todas as Issues abertas, por prioridade. Sem caixinhas.
- **Quadro (GitHub Projects):** o andamento de cada Issue, nas colunas A fazer, Esperando decisão, Fazendo (no máximo
  3), Conferir e Feito.
- **Etiquetas:** a natureza da Issue. Uma de prioridade (P1 a P4, no mesmo sentido do Anexo III dos Termos), uma de tipo
  (bug, melhoria, documentação, LGPD e segurança, teste do Jean) e as de área (sistema, atendimento, clientes, painel,
  banco, financeiro, site, termos, api). Mais "decisão do Jean" e "bloqueado" quando for o caso.
- **`docs/decisoes.md`:** o que foi decidido e por quê. A Issue cita o número da decisão (DEC-NNN).

## Rotina da semana (uns 20 minutos)

1. **Conferir:** veja os PRs que o orquestrador deu Merge e responda os que esperam o seu ok (dado apagado em produção).
2. **Esperando decisão:** responda pelo menos uma.
3. **Fazendo:** puxe da coluna A fazer até ficar com no máximo 3.
4. **P1:** veja se há alguma aberta.

## Trocar o DEPLOY_TOKEN

O `DEPLOY_TOKEN` é a senha que o GitHub usa para aplicar os SQL (workflow 00), mandar avisos (`/notificar-github`,
workflow 02) e os dados da Central (`/central-github`). Desde a DEC-106, ele sozinho não aplica SQL (precisa também da
prova do GitHub de que o pedido veio da Action da `main`), e cada tentativa com token errado gera um aviso em Avisos, na Central (assunto Alertas).
Em 26/10/2026 o Jean decidiu **não trocar nem separar o token agora** (#94, seção 2, DEC-161): a prova do GitHub já
segura a porta. O roteiro fica para quando ele quiser trocar (a sugestão é a cada 6 meses) e para quando alguém com
acesso sair:

1. Gere um token novo com pelo menos 40 letras e números (o gerador de senhas do iPad serve).
2. No Adminer, rode: `UPDATE config_segredos SET valor = 'TOKEN_NOVO' WHERE nome = 'deploy_token';`
3. No GitHub: `rxsync-sistema` › Settings › Secrets and variables › Actions › `DEPLOY_TOKEN` › Update, com o mesmo valor.
4. Confira: Actions › "Publicar no banco e no n8n" › Run workflow (sem marcar "todos"). Tem que ficar verde.

Entre o passo 2 e o 3, uma publicação ou a cópia diária pode ser recusada com "token errado" (e chega o aviso na Central): é
esperado. Rode a publicação de novo depois do passo 3.

## Segredo do webhook do Chatwoot

O webhook da conta do Chatwoot assina cada mensagem que manda ao workflow 10 (DEC-119). O 10 confere a assinatura no
banco, com o segredo guardado em `config_segredos`. O segredo **nunca** vai para o n8n, para o GitHub ou para o chat.

1. No Chatwoot: Settings › Integrations › Webhooks › o webhook do `/webhook/chatwoot` › editar › copie o segredo.
2. No Adminer, na aba SQL, cole o segredo no lugar de `COLE_AQUI` e rode:
   `INSERT INTO config_segredos (nome, valor) VALUES ('chatwoot_webhook_segredo', 'COLE_AQUI') ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;`
3. Confira, sem mostrar o segredo: `SELECT nome, length(valor) FROM config_segredos WHERE nome LIKE 'chatwoot_webhook%';`
4. **Modo:** começa em `observar` (confere e conta, não recusa). Contagem do dia:
   `SELECT chave, valor FROM estado_workflows WHERE workflow = '10_assinatura' ORDER BY chave DESC LIMIT 2;`
   Com um dia de mensagens das clínicas, `ok` crescendo e nenhum outro motivo, ligue a recusa:
   `UPDATE config_segredos SET valor = 'recusar' WHERE nome = 'chatwoot_webhook_modo';`
   Para voltar: o mesmo comando com `'observar'`.

**Trocar o segredo** (se vazar): se o formulário do Chatwoot não tiver como gerar outro, apague o webhook e crie de novo
com o mesmo endereço e os mesmos eventos. Antes, volte o modo para `observar`; depois, refaça os passos 1 a 3 e espere
um dia antes de voltar a `recusar`.

## Segredo do webhook do Resend

> **Abandonado em 26/10/2026 (decisão do Jean, DEC-160):** o 41 fica em `observar` e ninguém precisa ligar o `recusar`
> (era o J-40 da #167). O roteiro abaixo fica só como registro, para o caso de um dia mudar de ideia.

O Resend assina cada aviso de e-mail recebido que manda ao workflow 41 (`/email-recebido`, DEC-138). O 41 confere a
assinatura no banco, com o segredo em `config_segredos`, como o do Chatwoot. O segredo **nunca** vai para o n8n, para o
GitHub ou para o chat.

1. No Resend: Webhooks › o webhook do `/webhook/email-recebido` › **Signing secret** › copie (começa com `whsec_`).
2. No Adminer, na aba SQL, cole o segredo no lugar de `COLE_AQUI` e rode:
   `INSERT INTO config_segredos (nome, valor) VALUES ('resend_webhook_segredo', 'COLE_AQUI') ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;`
3. Confira, sem mostrar o segredo: `SELECT nome, length(valor) FROM config_segredos WHERE nome LIKE 'resend_webhook%';`
4. **Modo:** começa em `observar` (confere, conta e avisa na Central 1 vez por dia, mas segue). Contagem do dia:
   `SELECT chave, valor FROM estado_workflows WHERE workflow = '41_assinatura' ORDER BY chave DESC LIMIT 2;`
   Com alguns e-mails de verdade em `ok` e nenhum outro motivo, ligue a recusa:
   `INSERT INTO config_segredos (nome, valor) VALUES ('resend_webhook_modo', 'recusar') ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;`
   Para voltar: o mesmo comando com `'observar'`.

**Trocar o segredo** (se vazar): no Resend, "Rotate secret"; volte o modo para `observar`, refaça os passos 1 a 3 e
espere um e-mail de verdade passar antes de voltar a `recusar`.

## Regras

- Não deixe dois workflows com o mesmo nome no n8n.
- Um SQL já aplicado não roda de novo. Para mudar o banco outra vez, crie um arquivo novo com o próximo número.
- Mudou algo direto na tela do n8n? Avise o Claude antes de pedir mudança no mesmo workflow.
- **Preços dos planos:** no servidor, num lugar só, a tabela `precos` do banco (`sql/046`), lida pelo workflow 20 (contratação), pelo 24 (troca de plano no painel), pela Central e pela trava de preço da prospecção. O site mostra os preços em três páginas (`index.html`, `contratar.html` e o painel, `painel/`), conferidas pelo `verificar_site.mjs` do `rxsync` contra o `scripts/precos_oficiais.json` de lá. Para mudar um preço: um SQL novo que muda a tabela `precos` e, no mesmo dia, o `precos_oficiais.json` e as três páginas do site. Na contratação, quem decide o valor é o servidor; o navegador nunca manda preço.
