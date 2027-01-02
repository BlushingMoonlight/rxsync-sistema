# RXSync — sistema

Tudo o que roda por trás da RXSync: os workflows do n8n e as mudanças do banco (Postgres).
O site fica no repositório `rxsync-website` (público, por causa do GitHub Pages).

## Workflows

Nome sempre no formato **`NN - Área - Nome`**. O número diz a área:

| Nº | Workflow | O que faz |
|---|---|---|
| **00–09 · Sistema** | | |
| 00 | Sistema - Aplicar SQL (GitHub) | recebe do GitHub os arquivos de `sql/` e roda no banco |
| 01 | Sistema - Alerta de erro | quando qualquer workflow falha, anota a falha na Central (Saúde do sistema) e avisa em Avisos pelo 02; quando a falha é do próprio 02, manda o e-mail direto pelo Resend para a caixa dos alertas; a cada 2 minutos, manda o e-mail de emergência (o que a Maria não pôde avisar, DEC-520). O próprio 01 não tem workflow de erro: se o e-mail também falhar, a falha fica só na lista de execuções do n8n |
| 02 | Sistema - Avisos | grava os avisos internos na Central (Avisos), manda as notificações e o e-mail pela rota de cada tipo (DEC-520) |
| 03 | Sistema - Limpeza de dados | todo dia às 3h13, apaga dados com prazo vencido (respostas da pré-consulta 90 dias depois da consulta; registro de uso da API depois de 90 dias; registro de avisos depois de 400 dias; fila de avisos de eventos depois de 30 dias e avisos do receptor de teste depois de 7; pedidos de envio da API depois de 90 dias; Central: registro 12 meses, avisos e falhas 90 dias, pedidos de demonstração 180 dias, indicadores 25 meses; entrada do painel: registro 12 meses, sessões e aparelhos 30 dias depois do fim) |
| 04 | Sistema - Central RXSync | a Central RXSync (`rxsync.com.br/central/`): entrada com e-mail, senha e código no e-mail de cadastro (DEC-186), telas e edições (aba Clientes, DEC-063 a DEC-065); não guarda execuções (`docs/mapa/central.md`) |
| 05 | Sistema - Coleta da Central | estado do WhatsApp das clínicas a cada 10 minutos |
| 06 | Sistema - Assistente da Central | a IA da Central (chamada só pelo 04): responde perguntas e prepara propostas que só mudam algo com o Confirmar; não guarda execuções (`docs/mapa/central.md`, DEC-145) |
| 07 | Sistema - Leitura do orquestrador | a leitura do banco pelo conector "n8n RXSync (leitura)" do Claude, só leitura e com limite por hora (`docs/mapa/sistema.md`, DEC-353) |
| 08 | Sistema - Perguntar à IA | faz o pedido à IA para o 06, o 10 e o 13: o Claude, com outro modelo dele de reserva, e anota o consumo (DEC-321, DEC-606) |
| 09 | Sistema - Voltar à IA | de hora em hora, com a reserva ligada, confere se o Claude voltou e desliga a reserva (DEC-321) |
| **10–19 · Atendimento** | | |
| 10 | Atendimento - IA de atendimento | a assistente que conversa com os pacientes no WhatsApp (e anota quem já conversou com a clínica) |
| 11 | Atendimento - Lembretes e fila de espera | lembretes de consulta, vagas da lista de espera e pesquisa de satisfação (no máximo 1 a cada 30 dias por paciente) |
| 12 | Atendimento - Integração de agenda | sincroniza a agenda com a Reservio |
| 13 | Atendimento - Assistente de gestão | assistente de gestão do médico (painel e WhatsApp); consulta pacientes com `ver_paciente`, só leitura |
| 14 | Atendimento - Relacionamento | avisos de retorno vencido e convites para quem sumiu (Gestão, botões no painel) e convite do Google 2 dias depois da pesquisa sem resposta, só para quem já conversou com a clínica |
| **20–29 · Clientes** | | |
| 20 | Clientes - Cadastro | contratação e teste grátis vindos do site |
| 21 | Clientes - Liberar onboarding | manda o link do formulário de implantação |
| 23 | Clientes - Conexão e go-live | conecta o WhatsApp da clínica e coloca no ar |
| 24 | Clientes - Painel da clínica | o painel da clínica (`rxsync.com.br/painel/`; inclui Pacientes, do Gestão: busca, ficha, juntar, excluir e importação por planilha em lotes de 500; regras em `rx_paciente_painel`, sql/026) |
| 25 | Clientes - Controle do teste grátis | avisos, fim e conversão do teste de 7 dias (apaga todos os dados da clínica 15 dias depois do fim, `rx_clinica_apagar`) |
| 26 | Clientes - API para extensões | API das clínicas Enterprise (chave, paciente, leitura da agenda); ver `docs/api.md` |
| 27 | Clientes - Avisos de eventos | avisa o sistema da clínica Enterprise (agendou, remarcou, cancelou, encaminhado, mensagem da equipe), com assinatura e novas tentativas; ver `docs/api.md` |
| 28 | Clientes - Envio de mensagens | envia as mensagens pedidas pela API (`mensagem_enviar`) da clínica Enterprise, com fila, limites e intervalo entre mensagens; ver `docs/api.md` |
| 29 | Clientes - Entrada do painel | a entrada no painel: e-mail, senha e código, o aparelho lembrado, a equipe e a exclusão da conta (DEC-114, DEC-115) |
| **30–39 · Financeiro** | | |
| 30 | Financeiro - Cobrança Asaas | cria cobranças e recebe os pagamentos do Asaas |
| 31 | Financeiro - Gestão de assinantes | atrasos, suspensão e cancelamento (apaga todos os dados da clínica 15 dias depois do fim do contrato, `rx_clinica_apagar`); foto diária das cobranças e, a cada 15 minutos, os pedidos da Central ao Asaas (DEC-064) |
| 32 | Financeiro - Pagamento das consultas | o Asaas DA CLÍNICA (DEC-092): conectar a conta pelo painel, link de pagamento por consulta para a IA, aviso de pagamento conferido pelo token e rotina dos links; separado do Asaas da RXSync (30 e 31) |
| 33 | Financeiro - Enviar e-mail | manda os e-mails de dinheiro e de contrato para o 24, o 25, o 30 e o 31, e só conta o que saiu com a prova do Resend (DEC-462) |
| **40–49 · Site** | | |
| 40 | Site - Mini teste | o teste da assistente na página inicial |
| 41 | Site - E-mail e formulário | e-mails de contato e pedidos de demonstração |
| 42 | Site - CRM escrito pela Maria | recebe da Maria o que muda no CRM dos leads (DEC-486; a chave `crm_maria`, ligada pela DEC-487) |
| 43 | Site - Agenda do CRM para a Maria | responde à Maria a agenda do CRM dos leads (DEC-486; a chave `crm_maria`, ligada pela DEC-487) |
| 44 | Site - Avisar a Maria | todo minuto, entrega à Maria os avisos da fila `maria_saida`, com reenvio (DEC-260) |
| 45 | Site - Chat da Maria | recebe o pedido do chat do site e passa à Maria ou, na reserva, à equipe (DEC-266) |
| 46 | Site - Pessoa que saiu da Maria | recebe da Maria quem pediu para parar ou para ser esquecido, e nada mais vai a ela sobre essa pessoa (DEC-278) |
| 47 | Site - Retomada do cadastro | os e-mails a quem parou no meio do cadastro ou da conta, e o "não quero receber" (DEC-303) |
| 48 | Site - Lead atualizado pela Maria | recebe da Maria o que aconteceu com cada lead (DEC-341) |
| 49 | Site - Estado para a Maria | responde à Maria o estado de uma clínica ou de um lead, só leitura (DEC-410) |

Dentro dos workflows, os nós seguem o mesmo jeito: em português, começando pelo que fazem
("Ler cadastro", "Enviar resposta no Chatwoot"). Os avisos internos se chamam **Notificar (assunto)**.
Nos textos, um workflow é citado pelo número ("o workflow 30").

## Pastas

| Pasta | O que tem | O que acontece quando muda na `main` |
|---|---|---|
| `n8n/` | um arquivo por workflow | o workflow é atualizado no n8n e religado; o que saiu da pasta é desligado e arquivado no n8n (`scripts/despublicar_n8n.mjs`, DEC-224) |
| `sql/` | mudanças do banco, numeradas (`001_assunto.sql`) | cada arquivo roda **uma vez**, em ordem, inteiro ou nada |
| `sql/historico/` | a estrutura do banco até a criação do repositório, um arquivo por assunto (`01_…` a `11_…`), no mesmo modelo dos novos | nada (registro e instalação do zero) |
| `instalacao/` | o que foi configurado uma única vez | nada |
| `scripts/` | publicação, cópia diária, conferência e simulação local de workflow (`simular_workflow.mjs`, só em banco local; cenários em `scripts/cenarios/`, e os de Pacientes usam os dados de `24_pacientes_dados.sql`; os da Central usam `04_central_dados.sql`; `--falhar="Nó"` prova o que acontece quando um nó falha). `rodar_cenarios.mjs` roda os cenários, cada um num banco local novo, e confere o resultado esperado (`_espera`) | — |

Ordem da publicação: o workflow 00 (se mudou), depois o SQL, depois os outros workflows. Se o SQL falhar, nenhum workflow é publicado. Do `sql/054` em diante, todo SQL começa com `SET LOCAL lock_timeout = '5s'` e `SET LOCAL statement_timeout = '60s'`: se outra transação segurar uma tabela, o arquivo falha em segundos (a publicação fica vermelha; é só rodar de novo) em vez de travar a agenda (DEC-122). Hoje cada SQL já aplicado leva cerca de 1 segundo para ser conferido.

**Todo dia às 6h** o GitHub copia os workflows do n8n para o ramo `copia-n8n` (commits `[backup]`, DEC-571), nunca para a `main`.
Assim, o que for mudado direto na tela do n8n também fica guardado aqui e entra na `main` só por pull request.

## No dia a dia

1. O Claude abre um **pull request** com as mudanças e a explicação.
2. O GitHub confere os arquivos (✓ verde no pull request): JSON válido, nomes no padrão, ligações e referências entre nós, nomes dos SQL.
3. Um revisor independente confere e o orquestrador (a sessão que coordena o trabalho) dá o **Merge**, com a CI verde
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
| [`docs/api/`](docs/api/rxsync-maria.v1.json) | o contrato da API entre a RXSync e a Maria (DEC-464) |
| [`docs/front/plano.md`](docs/front/plano.md) | o plano do novo front (DEC-156), concluído em 26/10/2026, com o "Fora do escopo" |
| [`docs/planos/`](docs/planos/) | os planos datados que ainda servem |
| [`docs/nomes/proposta.md`](docs/nomes/proposta.md) | o padrão dos nomes (workflow, nó, tabela, arquivo) |
| [`docs/onde-paramos.md`](docs/onde-paramos.md) | o resumo do que já saiu |
| [`docs/copia-do-banco.md`](docs/copia-do-banco.md) | a cópia do banco e a volta |
| [`docs/incidentes/`](docs/incidentes/LEIA-ME.md) | os incidentes, com a causa e o conserto |
| [`docs/testes/roteiro-final.md`](docs/testes/roteiro-final.md) | o roteiro de testes do Jean |
| [`docs/geo.md`](docs/geo.md) | aparecer nas respostas do ChatGPT, do Gemini e do Perplexity |
| [`docs/projeto-1-gestao-inteligente.md`](docs/projeto-1-gestao-inteligente.md) | o escopo do Projeto 1 |

## Pendências, decisões e andamento

Cada coisa num lugar, sem repetir:

- **Issue:** o detalhe de uma pendência (bug, melhoria, risco, decisão a tomar); a lista do que falta, uma só, é a
  "Lista de tarefas (uso exclusivo de IA)" (Google Docs do Jean), e só o orquestrador escreve nela. Todas ficam **aqui**, inclusive as que são
  corrigidas no site, porque tudo no `rxsync-website` é público. Modelo: **New issue › Pendência**.
- **Etiquetas:** a natureza da Issue. Uma de prioridade (P1 a P4, no mesmo sentido do Anexo III dos Termos), uma de tipo
  (bug, melhoria, documentação, LGPD e segurança, teste do Jean) e as de área (sistema, atendimento, clientes, painel,
  banco, financeiro, site, termos, api). Mais "decisão do Jean" e "bloqueado" quando for o caso.
- **`docs/decisoes.md`:** o que foi decidido e por quê. A Issue cita o número da decisão (DEC-NNN).

## Trocar o DEPLOY_TOKEN

O `DEPLOY_TOKEN` é a senha que o GitHub usa para aplicar os SQL (workflow 00), e mandar avisos (`/notificar-github`,
workflow 02). Desde a DEC-106, ele sozinho não aplica SQL (precisa também da
prova do GitHub de que o pedido veio da Action da `main`), e cada tentativa com token errado gera um aviso em Avisos, na Central (assunto Alertas).
Em 26/10/2026 o Jean decidiu **não trocar nem separar o token agora** (#94, seção 2, DEC-161): a prova do GitHub já
segura a porta. O roteiro fica para quando ele quiser trocar (a sugestão é a cada 6 meses) e para quando alguém com
acesso sair:

1. Gere um token novo com pelo menos 40 letras e números (o gerador de senhas do iPad serve).
2. No terminal do Postgres (Dokploy, projeto `rxsync`, serviço `n8n`, o contêiner `rxsync-pg`, aba de terminal, com `psql -U rxsync_n8n -d rxsync -v HISTFILE=/dev/null`, para o segredo não ficar no histórico do contêiner), rode: `UPDATE config_segredos SET valor = 'TOKEN_NOVO' WHERE nome = 'deploy_token';`
3. No GitHub: `rxsync-sistema` › Settings › Secrets and variables › Actions › `DEPLOY_TOKEN` › Update, com o mesmo valor.
4. Confira: Actions › "Publicar no banco e no n8n" › Run workflow (sem marcar "todos"). Tem que ficar verde.

Entre o passo 2 e o 3, uma publicação ou a cópia diária pode ser recusada com "token errado" (e chega o aviso na Central): é
esperado. Rode a publicação de novo depois do passo 3.

## Segredo do webhook do Chatwoot

O webhook da conta do Chatwoot assina cada mensagem que manda ao workflow 10 (DEC-119). O 10 confere a assinatura no
banco, com o segredo guardado em `config_segredos`. O segredo **nunca** vai para o n8n, para o GitHub ou para o chat.

1. No Chatwoot: Settings › Integrations › Webhooks › o webhook do `/webhook/chatwoot` › editar › copie o segredo.
2. No terminal do Postgres (Dokploy, projeto `rxsync`, serviço `n8n`, o contêiner `rxsync-pg`, aba de terminal, com `psql -U rxsync_n8n -d rxsync -v HISTFILE=/dev/null`, para o segredo não ficar no histórico do contêiner), cole o segredo no lugar de `COLE_AQUI` e rode:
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
2. No terminal do Postgres (Dokploy, projeto `rxsync`, serviço `n8n`, o contêiner `rxsync-pg`, aba de terminal, com `psql -U rxsync_n8n -d rxsync -v HISTFILE=/dev/null`, para o segredo não ficar no histórico do contêiner), cole o segredo no lugar de `COLE_AQUI` e rode:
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
- **Preços dos planos:** no servidor, num lugar só, a tabela `precos` do banco (`sql/046`), lida pelo workflow 20 (contratação), pelo 24 (troca de plano no painel) e pela Central. O site mostra os preços em três páginas (`index.html`, `contratar.html` e o painel, `painel/`), conferidas pelo `verificar_site.mjs` do `rxsync-website` contra o `scripts/precos_oficiais.json` de lá. Para mudar um preço: primeiro o `precos_oficiais.json` e as três páginas do site, depois, no mesmo dia, um SQL novo com "precos" no nome, que muda a tabela `precos` (DEC-465). Na contratação, quem decide o valor é o servidor; o navegador nunca manda preço.
