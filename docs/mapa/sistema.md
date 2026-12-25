# Sistema (workflows 00 a 09)

[← Mapa](README.md)

Os workflows que sustentam os outros: publicação do SQL, alerta de falha, os avisos internos (Central › Avisos, notificações e o
e-mail dos urgentes; DEC-184) e limpeza diária.
Os workflows 04, 05 e 06 (Central RXSync, o painel do administrador, a coleta e a IA da Central) têm página própria: [central](central.md).
Junto vem o caminho de publicação pelo GitHub Actions, que é o que leva este repositório para o n8n e o banco.

| Nº | Workflow | Dispara | Banco | Chama | Serviços externos |
|---|---|---|---|---|---|
| 00 | Sistema - Aplicar SQL (GitHub) | webhook `POST /aplicar-sql` (GitHub Actions) | `config_segredos` (token); chaves públicas do GitHub (`token.actions.githubusercontent.com`, sem credencial; assinatura pelo crypto do Node, DEC-228, ou pelo Web Crypto, DEC-108); `rx_aplicar_sql` → `deploy_sql`; `estado_workflows` (aviso do dia sem o crypto no n8n) | — | GitHub (quem chama); Central › Avisos (Alertas) a cada pedido recusado, pelo 02 (DEC-106, DEC-296) |
| 01 | Sistema - Alerta de erro | falha em qualquer workflow (gatilho de erro do n8n); de hora em hora, as falhas abertas (DEC-346) | `rx_central_falha_registrar` → `central_falhas` (cada vez: workflow, nó e execução, sem a mensagem) e `central_falhas_estado` (a falha: workflow e tipo, as vezes, aberta ou resolvida); `rx_central_falhas_vigiar` (`sql/189`, `sql/192`); as rodadas com sucesso vêm dos nós "Conferir erros da rodada" e "Registrar rodada com sucesso" de cada workflow (`rx_central_rodada_ok`, DEC-349) | o 02 (sub-workflow, assunto Falhas, DEC-296): a falha nova, a que continua (a cada 6 horas) e a que voltou a funcionar, menos as do próprio 02 | Resend: "Falha no n8n (no workflow de avisos)" a contato@rxsync.com.br quando a falha nova é do 02 (DEC-184) |
| 02 | Sistema - Avisos (o nome mudou em 01/11/2026; o id e o `/notificar-github` não mudaram) | os workflows, pelo gatilho "Aviso de outro workflow" (sub-workflow, sem webhook e sem senha; o `/notificar` saiu, DEC-296); webhook `POST /notificar-github` (GitHub Actions); de hora em hora, a chave das notificações | lê `config_segredos` (token do GitHub; token errado avisa em Alertas, DEC-106); `rx_central_aviso_gravar` → `central_avisos` (com o texto, 90 dias, DEC-179); as inscrições das notificações (`central_push`, `painel_push`) | — | o serviço de notificações da Apple e dos navegadores (sinal vazio, VAPID, DEC-181); Resend: "Alerta na Central" (só os urgentes, sem o texto) |
| 03 | Sistema - Limpeza de dados | todo dia às 3h13 (Brasília) | apaga em `respostas_preconsulta`, `agendamentos` (corta o briefing), `api_uso`, `relacionamento_envios`, `avisos_saida`, `avisos_teste_recebidos`, `api_envios` e, pela `rx_central_limpar` e pela `rx_painel_limpar`, nas tabelas da Central e da entrada do painel (desde o `sql/059`, também a equipe removida e os convites vencidos); pela `rx_limpeza_prazos`, `pacientes_exclusoes` (5 anos), `conversas_envios` (12 meses), o `mini_teste` (90 dias, desde o `sql/062`, N-35), o pedido do chat da Maria (`chat_pedidos`: a dúvida e o nome quando entregues ou em 30 dias, a linha em 6 meses, `sql/125`) e o pedido do código de criar a conta (`conta_codigos`, 90 dias, `sql/138`, DEC-285); as propostas do assistente de gestão (`assistente_propostas`, 2 dias, nó "Apagar propostas do assistente", `rx_assistente_propostas_limpar`, `sql/173`, DEC-326); o registro da leitura do orquestrador (`leitura_registro`, 30 dias, nó "Apagar registro da leitura do orquestrador", `rx_leitura_registro_limpar`, `sql/199`, DEC-357); e os contatos do Chatwoot sem conversa que sobraram das clínicas que já saíram (N-33, DEC-149: só a contagem até o Jean ligar a chave `chatwoot_contatos_antigos`). Os outros prazos (`conta_exclusoes`, `central_lembrancas`) estão no [banco](banco.md), seção 10. Etapa que falha avisa em Alertas ("Notificar (limpeza falhou)", DEC-134) | `config_segredos` (`chatwoot_token`) | Chatwoot (só a caixa do site) |
| 04 | Sistema - Central RXSync | webhook `POST /central` (página `central/`) | `rx_central*` (ver [central](central.md)) | o 02 (avisos de entrada e das ações) | Resend (o código de entrada ao e-mail de cadastro, DEC-186); o 06 (IA da Central, DEC-145) e o 31 (na hora, DEC-205) como sub-workflows; sem Face ID desde a DEC-109: a entrada lembrada vai pela lembrança do aparelho, conferida no banco |
| 05 | Sistema - Coleta da Central | todo dia às 23h50; a cada 10 minutos; webhook `POST /central-github` (Action) | `indicadores_dia`, `central_whatsapp`, `central_github` | — | Evolution API (leitura) |
| 07 | Sistema - Leitura do orquestrador (DEC-353) | o conector (MCP) "n8n RXSync (leitura)" do app do Claude, pelo MCP Server Trigger; desligado até o Jean ligar | a leitura, só pelo usuário `rx_leitura` (credencial "Postgres RXSync (leitura)"): as `rx_leitura_*` do `sql/194` e a consulta livre (`rx_leitura_consultar`), sem escrita, sem a `config_segredos` e sem as colunas secretas; o registro de cada consulta e o limite de 30 por hora, pela credencial "Postgres RXSync" (a que grava): `leitura_registro` (`rx_leitura_registrar`, `rx_leitura_registrar_linhas`, `sql/199`, DEC-357) | — | — |
| 08 | Sistema - Perguntar à IA (DEC-321) | só pelo 06, pelo 10 e pelo 13 (Executar outro workflow; a lista de quem pode chamar nos ajustes), com a origem, a clínica, o pedido e o estado da volta | `rx_ia_escolher`, `rx_ia_uso_registrar` → `ia_uso`, `rx_ia_reserva_ligar`, `rx_ia_falha_avisar` (`sql/168`); não guarda execuções | o 02 (por dentro do n8n, sem senha, DEC-296; Alertas: a reserva ligada, a falha do Claude, a recusa e a falha da OpenAI, sem a conversa) | Anthropic (credencial "API do Claude (RXSync)", o Sonnet 5.5, ou o 5.6 com a `ia_nova`, com o cache; DEC-492) e OpenAI (a reserva, "OpenAI account") |
| 09 | Sistema - Voltar à IA (DEC-321) | de hora em hora (minuto 17) | `estado_workflows` (`ia`, `reserva`): `rx_ia_reserva_desligar`; o consumo da chamada mínima na `ia_uso` (origem 09, "Registrar o uso (volta da reserva)", DEC-430) | o 02 (o Claude voltou) | Anthropic (uma chamada mínima ao Haiku 5.5, só com a reserva ligada) |
| 06 | Sistema - Assistente da Central | só pelo 04 (Executar outro workflow), com o número do pedido (`sql/061`, DEC-145) | `rx_central_ia_pegar`, `rx_central_ia_passo` (só estas, o `verificar.mjs` confere) | — | OpenAI (até 4 rodadas, o modelo do 10 e do 13). Não guarda execuções, nem as com erro (passam dados de clientes); falha vai ao 01 só com o tipo do erro. Os lugares que ele cita e o "Conferir caminhos da resposta" saem da lista dos caminhos (`scripts/ia_listas.mjs --gravar`), regravada sem a prospecção (DEC-224) |

Todos os workflows, menos o 01, têm o 01 como "workflow de erro": quando um nó falha, o n8n chama o 01.

**Central RXSync (DEC-056, DEC-179):** desde o PR 8 da #225 (DEC-184), o aviso mora na Central: o 02 grava o texto em
`central_avisos` e só depois manda as notificações e o e-mail dos urgentes; o 01 grava a falha e passa ao 02. Se gravar na
Central falhar, o e-mail dos urgentes avisa. O simulador prova (`scripts/cenarios/01_*` e `02_*`, com `--falhar`).

Os workflows chamam o 02 e uns aos outros pelo endereço público do n8n, `https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io/webhook/...`
(definitivo, DEC-052). A conferência (`verificar.mjs`) recusa workflow com `n8n.rxsync.com.br`, que é de um n8n antigo.

## Publicação: do GitHub ao n8n e ao banco

```mermaid
flowchart LR
  PR[Merge na main] --> PUB[Action<br/>Publicar no banco e no n8n]
  PUB -->|1. workflow 00, se mudou| API[(API do n8n)]
  PUB -->|2. SQL novos, em ordem| W00[00 Aplicar SQL]
  W00 --> PG[(deploy_sql e<br/>o resto do banco)]
  PUB -->|3. workflows alterados| API
  PUB -->|4. workflows que saíram da pasta:<br/>desligar e arquivar| API
  BK[Action Cópia diária<br/>6h ou backup-agora] -->|lê os workflows| API
  BK -->|commit backup| MAIN[pasta n8n/ na main]
  BK -. publicação falhou .-> W02[02 Notificações]
```

| Origem | Destino | O que passa |
|---|---|---|
| Merge na `main` | Action "Publicar no banco e no n8n" | Roda quando muda algo em `n8n/` ou `sql/`. Pula só a cópia do robô (autor `rxsync-backup` e mensagem começando por `[backup]`, #96); um commit de pessoa com "[backup]" no texto é publicado. Só lê o repositório (`permissions: contents: read`, #97). |
| Action de publicação | workflow 00 | Desde o PR 1 de 22/10/2026 (#144, DEC-141): primeiro o pedido `estado` (`scripts/publicacao.mjs`), que devolve o último commit publicado com sucesso e os SQL já aplicados (`rx_publicacao`); a lista de workflows compara com aquele commit (o que ficou para trás numa publicação que falhou entra na seguinte; o "Run workflow" sem "todos" também), e só os SQL que faltam vão ao 00, cada um com o cabeçalho `X-Deploy-Token` e a prova do GitHub. O banco roda só o que ainda não rodou; se um falhar, para tudo e nenhum workflow é publicado. No fim, a etapa 4 grava o commit (pedido `publicado`, em `estado_workflows`, `00_publicacao`). Sem o estado (00 antigo ou fora do ar), faz como antes: o push atual e todos os SQL. O SQL renomeado (107 e 113, DEC-444) conta como aplicado pelo número e não roda de novo; sem o estado, a publicação o pede de novo ao chegar nele e, se não vier, para ali com erro. Teste: `node scripts/testar_publicacao.mjs`. |
| workflow 00 | Postgres | `rx_aplicar_sql(token, arquivo, conteúdo)`: confere o token em `config_segredos`, roda o arquivo numa transação e anota em `deploy_sql` (devolve aplicado, já aplicado ou já aplicado com conteúdo diferente). Do `sql/054` em diante, o arquivo começa com `SET LOCAL lock_timeout = '5s'`: se outra transação segurar uma tabela dele, falha em 5 segundos (a publicação fica vermelha; é só rodar de novo) em vez de travar a agenda ou o cadastro (DEC-122). Se o arquivo falhar, o "Responder erro" devolve a mensagem do Postgres (com o detalhe, a dica e a linha, quando houver), que aparece no registro da Action; até o #431, o erro do Postgres do n8n (um objeto) chegava como "[object Object]". |
| Action de publicação | API do n8n | Atualiza os workflows alterados (achados pelo `id`, ou pelo nome) e religa os que estão ativos. Sub-workflow chamado pelo nome (`nome:NN - Área - Nome` no nó "Executar workflow"): o chamado é publicado **e ligado** antes e o nome vira o código real (`n8n_api.mjs`); se o nome não existir ou existir duas vezes no n8n, aquele workflow não é publicado. Se o sub-workflow falhar, quem o chama não é mexido (fica com a versão do ar); no fim, quem chama e ficou desligado no n8n é religado. Se o n8n recusar ligar, a mensagem diz que o workflow ficou DESLIGADO (DEC-080). |
| Action de publicação | workflow 00 e API do n8n | Falha de rede (DEC-387, `scripts/retentativa.mjs`): a conexão caída (ConnectTimeout, "fetch failed", ECONNRESET) e o 502, 503 e 504 tentam de novo depois de 15, 30, 45, 60, 90, 120 e 120 segundos (até 7 novas tentativas por pedido, espaçadas por 8 minutos), com no máximo 10 novas tentativas na publicação inteira, divididas pelos passos no arquivo `RETENTATIVA_ARQ` (DEC-416); o fetch tem 30 segundos para abrir a conexão, e não os 10 do Node (DEC-416, depois das 5 quedas de 16/12/2026 com `UND_ERR_CONNECT_TIMEOUT` que passaram ao rodar de novo); o 4xx e o erro devolvido pelo SQL não se repetem. Criar um workflow (`POST /workflows`, a `criarWorkflow` do `n8n_api.mjs`, DEC-423) tenta de novo só depois de reler a lista e procurar pelo nome: achou um, é o criado na tentativa que caiu e não vai de novo; dois ou mais, para com erro. O SQL só é mandado de novo depois de o `aplicar_sql.mjs` reler o `deploy_sql` pelo 00: o arquivo que entrou e perdeu a resposta conta como aplicado e não vai de novo. Antes, o orquestrador rodava a Action de novo à mão. Uma publicação desiste de um pedido em até uns 12 minutos (8 de espera e até 30 segundos por tentativa), e o `timeout-minutes` da Action é 30 (o pior caso, o n8n fora do ar desde o começo, passa pouco dos 16 minutos). A trava (DEC-405, `sql/221`): o `rx_aplicar_sql` espera a vez numa trava do banco (`pg_advisory_xact_lock`, até 4 minutos) antes de conferir o `deploy_sql`, então dois pedidos do mesmo arquivo nunca rodam juntos: o segundo vê o primeiro e devolve "já aplicado". Se a espera passar de 4 minutos, nada roda e o erro diz que outra publicação ainda está aplicando; o `aplicar_sql.mjs` relê o `deploy_sql` e, sem conseguir confirmar, diz que a próxima publicação confere, sem "Corrija o arquivo". Teste: `scripts/testar_retentativa.mjs`; o `verificar.mjs` acusa o `rx_aplicar_sql` sem a trava. |
| Action de publicação | API do n8n | Passo "Arquivar no n8n os workflows que saíram do repositório" (`scripts/despublicar_n8n.mjs`, DEC-224): o workflow cujo arquivo saiu da pasta `n8n/` é desligado e arquivado no n8n, só com o mesmo id e o mesmo nome do arquivo, nunca um 00 nem um que ainda é chamado por outro. Antes, apagar o arquivo não mudava o n8n (o 42 foi apagado à mão). |
| Merge com uma versão nova dos Termos | `termos_versoes` | Desde a DEC-290 (`sql/142`), a versão nova dos Termos se publica pelo SQL do PR dela (uma linha na `termos_versoes`, com a data escrita no documento), sem chave na Central: o 00 aplica o SQL no Merge, a versão vale na contratação na hora e aparece na faixa do painel. Nenhum e-mail sai sozinho (`termos_aviso_automatico` em NAO, DEC-501): o Jean avisa as clínicas à mão e registra o envio com a `rx_termos_aviso_manual`, de onde contam os 30 dias. |
| Actions `publicar.yml`, `backup.yml`, `central.yml` e `maria.yml` | n8n (o daqui; na `maria.yml`, o da Maria) | Antes de tudo, o passo "Testar a conexão com o n8n" (`scripts/conexao_n8n.mjs`, DEC-456), por uns 50 segundos. Sem conexão, o job não faz nada e outro igual começa, em outra máquina do GitHub, até 4; só a última fica vermelha (a da Central, nunca). O que conectou faz o trabalho inteiro, na ordem de sempre. Teste: `node scripts/testar_conexao.mjs`. |
| Action "Cópia diária" | API do n8n → pasta `n8n/` | Às 6h, ou quando muda `.github/backup-agora`, copia todos os workflows para a `main` (commit `[backup]`). Apaga o arquivo de workflow que sumiu do n8n. Se a API responder sem a lista de verdade (lista vazia, uma página que não é JSON ou um workflow sem os nós), a cópia para com erro e não grava nada (antes, apagaria toda a pasta `n8n/`; o `scripts/testar_publicacao.mjs` prova). Na falha de conexão (`UND_ERR_CONNECT_TIMEOUT`, "fetch failed") e no 502, 503 e 504, cada leitura tenta de novo como a publicação (DEC-420: 15 a 120 s, até 7 novas tentativas por pedido e 10 na cópia, 30 s para conectar); a queda que não passa deixa a cópia vermelha com "Não consegui falar com o n8n", sem gravar nada, e a próxima cópia tenta de novo. O `timeout-minutes` é 20. |
| Action "Cópia diária" | workflow 02 | Se alguma publicação desde a última cópia falhou ou não terminou, não copia (para não gravar a versão velha por cima) e avisa em Alertas (`/notificar-github`). |
| Action "Central: dados do GitHub" (`central.yml`) | workflow 05 (`/central-github`) | A cada 3 horas e depois de cada publicação ou cópia: últimas execuções das Actions e Issues e PRs abertos, com o `GITHUB_TOKEN` (só leitura) e o `DEPLOY_TOKEN` (DEC-060). |
| Pull request | Action "Conferir pull request" (a conferência leve em todo PR; os cenários e testes só quando o PR mexe em `sql/`, `n8n/`, `scripts/`, `instalacao/`, `maria/` ou nas Actions, e todos uma vez por dia na `main` quando houve Merge, com a falha virando Issue pelo "Aviso dos testes do dia"; ADR 0016) | `scripts/verificar.mjs`: JSON válido, nomes únicos, ligações e referências `$('Nó')`, código que compila, ações do 24, nomes dos SQL, nenhum workflow apontando para o n8n antigo (`n8n.rxsync.com.br`), gravações da Central com "continuar se falhar", ações do 04 que o banco trata, as 3 travas da saída da prospecção (DEC-224: nenhum workflow fala com ela, o Porteiro do 04 não aceita ação `prosp_` e nenhum SQL do 109 em diante a cria ou cita), sub-workflow desligado e workflow ligado que chama um webhook servido por um workflow desligado (DEC-080); as ferramentas da agenda do 10 sem telefone da IA e com a `rx_agenda_regras`, a regra do "parar" igual no 10, no 11 e no 14 (com frases de prova) e as duas linhas `SET LOCAL` no começo de cada SQL novo (DEC-122, DEC-123). Os cenários rodam também as ferramentas da IA (`postgresTool`, com o que a IA preencheria em `ia`). Cenários do simulador: `scripts/rodar_cenarios.mjs` (banco local; cada cenário num banco novo, com o resultado esperado conferido; cenário sem `_espera` reprova, DEC-155; o preparo `(antes: …)` é lido comando a comando, para um `)` dentro do SQL não cortar; o simulador segue a ordem v1 do n8n 2.x, depth-first pelo y do desenho, roda o noOp e solta o `{success: true}` do Postgres que não é só SELECT e não devolve linha, DEC-360). |

## 01 e 02: os avisos internos (Central › Avisos)

```mermaid
flowchart LR
  ERR([Falha em qualquer workflow]) --> W01[01 Alerta de erro]
  W01 --> CF[(central_falhas<br/>e central_falhas_estado)]
  W01 -->|assunto Falhas: a nova, a que continua<br/>a cada 6 horas e a que voltou| W02
  H01([A cada hora]) -->|falhas abertas| W01
  OK([Rodada com sucesso<br/>de qualquer workflow]) -->|último ramo de cada gatilho| CF
  W01 -. falha do próprio 02 .-> EM[E-mail pelo Resend<br/>contato@rxsync.com.br]
  WF([Workflows 00 a 45]) -->|categoria e texto, por dentro do n8n| W02[02 Avisos]
  GH([GitHub Actions]) -->|token de deploy| W02
  W02 --> CA[(central_avisos<br/>com o texto, 90 dias)]
  CA --> NOT[Notificações sem conteúdo<br/>Central por assunto, painel só Precisa de você]
  CA -->|Alertas e Falhas| EU[E-mail Alerta na Central<br/>sem o texto]
```

| Origem | Destino | O que passa |
|---|---|---|
| Qualquer workflow que falha | workflow 01 | Nome do workflow, nó, o **tipo** do erro (com o código HTTP, se houver) e o link da execução; a mensagem crua do n8n não vai (pode trazer telefone, e-mail ou o corpo de uma resposta), só a de um "Parar com erro" escrito por nós, com números longos e e-mails mascarados (N-60, nó **Montar aviso**). Não passa pelo 02 de propósito: se o 02 quebrar, as falhas continuam chegando. Falha no gatilho de um workflow (sem dados da execução) também chega ("Nó: (gatilho do workflow)"). |
| workflow 01 | `central_falhas` e `central_falhas_estado` | Cada vez: workflow, último nó e número da execução, **sem a mensagem de erro**. A falha (workflow e tipo do erro) abre uma linha em `central_falhas_estado`; repetida com ela aberta, só soma as vezes (DEC-346, `sql/189`, o molde da DEC-162 da Maria). Só a **nova** vai ao 02 (assunto Falhas), com o número no fim do texto ("(falha nº 12)"). |
| Qualquer workflow com gatilho de horário ou webhook | `rx_central_rodada_ok` → `central_falhas_estado.sucessos` | O "Conferir erros da rodada" e o "Registrar rodada com sucesso" são o último ramo de cada gatilho: o n8n roda os ramos de cima para baixo, um inteiro antes do outro, e para no erro. O "Conferir erros da rodada" ainda olha os nós que "continuam se falhar" (a lista gerada de cada workflow): se um deles falhou, a rodada não conta e a sequência volta a zero. Passa o nome do workflow, o número da execução (conta uma vez só), se houve erro e os nós que rodaram: a rodada só conta para a falha aberta cujo nó rodou (o caminho dela; o outro gatilho, outra ação do webhook ou o sub-workflow não fecham). No 10 e no webhook do Asaas do 32, a chamada sem assinatura ou token certo não conta (DEC-119). Os dois nós nunca param a execução. Sem falha aberta, não faz nada. Banco fora: segue sem erro (DEC-349, `sql/192`). |
| workflow 01 ("A cada hora (falhas abertas)") | `rx_central_falhas_vigiar` → workflow 02 | Voltou a funcionar só a que teve 3 rodadas com sucesso seguidas do mesmo workflow depois da última falha (a falha repetida zera a sequência), uma vez (DEC-349; nunca por silêncio: a que não roda mais fica aberta, sem lembrete); a que se repetiu depois do último aviso, feito há 6 horas ou mais, ganha "A falha continua", com as vezes. A do próprio 02 fecha em silêncio. Banco fora: nenhum aviso, a rodada seguinte confere de novo. |
| workflow 01 | Resend (só se a falha for do 02) | "Falha no n8n (no workflow de avisos)" a contato@rxsync.com.br, só na falha nova (com o banco fora, a cada vez): o 02 não pode avisar da própria falha. |
| Workflows | workflow 02 (gatilho "Aviso de outro workflow") | `{categoria, texto}` (e `cliente_id` no "Precisa de você" do 10) pelo nó "Executar workflow" de cada "Notificar (assunto)", por dentro do n8n, sem senha (DEC-296): um aviso por item, sem esperar o 02 e com "continuar se falhar". Categoria desconhecida vai para Sistema; texto com mais de 4.000 letras é cortado. O webhook antigo `/notificar` (com a credencial "Evolution API" como senha) saiu (DEC-296). |
| GitHub Actions | workflow 02 (`/notificar-github`) | Só o texto. O token é conferido em `config_segredos` (`deploy_token`); a categoria é sempre Alertas. |
| workflow 02 | notificações (`central_push`, `painel_push`) | Um sinal vazio (VAPID em JavaScript puro, DEC-181) a cada inscrição do assunto; o aparelho pergunta só os números (`push_resumo`). O painel só recebe "Precisa de você" da própria clínica. |
| todos os workflows | execuções do n8n | Desde o PR 1 de 22/10/2026 (DEC-134, #98), **nenhum workflow guarda as execuções que dão certo** (o 02 e o 41 já não guardavam, DEC-129 e DEC-061; entraram o 00, 01, 03, 20, 21, 22, 25, 30 e 31). As com erro continuam guardadas, pelo prazo do servidor: 7 dias, com `EXECUTIONS_DATA_PRUNE=true` e `EXECUTIONS_DATA_MAX_AGE=168` no serviço do n8n (J-39). O `verificar.mjs` acusa o workflow que voltar a guardar. |
| workflow 02 | `central_avisos` | **Resumir aviso (central)** → **Gravar aviso (central)**: categoria, tipo (lista fixa), clínica e o **texto** (90 dias; números longos só com os 4 últimos dígitos, DEC-179). A lista de tipos tem os 18 que viravam "outro" (N-55); cada tipo tem um nome na tela da Central (auditoria de 01/11/2026, FD-25). Os tipos da prospecção saíram (DEC-224); a categoria vendas fica para os outros avisos. Desde a DEC-404 (`sql/220`), a gravação passa pelo gatilho `central_avisos_chegou`: o tipo que só conta o que aconteceu (`rx_aviso_pede_acao` falso) nasce lido e vai para o Histórico; o repetido ainda não lido (mesmo tipo, clínica e falha) vira um só, com "N vezes" (`vezes`); e o que tem par fecha o outro sozinho ("WhatsApp reconectado" fecha o "WhatsApp desconectado", "Pagou o atraso" fecha o "Pagamento atrasado" e "Voltou a funcionar" fecha a falha da mesma linha). Nada é apagado. |

**Quem manda em cada categoria:**

| Categoria | Workflows |
|---|---|
| vendas | 20 (cadastro novo), 40 (mini teste começou e terminou), 41 (pedido de demonstração) |
| clientes | 03 (contatos antigos do Chatwoot), 21, 23 (go-live, ambiente de teste), 25 (teste grátis, contatos do Chatwoot), 29 (entrada do painel), 31 (conversas, contatos do Chatwoot) |
| financeiro | 24 (pedidos de assinatura), 30, 31, 32 (consulta paga duas vezes) |
| alertas | 00 (pedido recusado, sem o crypto no n8n), 03 (limpeza falhou), 05 (token errado), 10 (aviso que não chegou, franquia, assinatura do Chatwoot, dono não confirmado), 11 (lembrete não saiu), 12 (agenda externa), 13 (erro do assistente), 23 (WhatsApp caiu ou voltou), 24 (reenvio sem IP), 27 (aviso não entregue), 40 (teto do mini teste), 41 (assinatura do Resend), 44 (o chat do site fora do ar pela fila parada, uma vez por hora, DEC-293), 45 (teto do chat), GitHub |
| suporte | 24 (pedido de ajuda com a agenda), 41 (e-mail recebido) |
| painel | 24 (alterações feitas pela clínica no painel, na agenda e nos pacientes), 29 (entrada do painel) |
| sistema | 25 e 31 (exclusão de dados) e qualquer categoria desconhecida |

## 03: limpeza de dados

```mermaid
flowchart LR
  T([Todo dia 3h13]) --> A[Respostas da pré-consulta<br/>90 dias depois da consulta]
  T --> B[Registro de uso da API<br/>90 dias]
  T --> C[Registro de avisos<br/>de relacionamento<br/>400 dias]
  T --> D[Fila de avisos de eventos 30 dias<br/>Receptor de teste 7 dias]
  T --> E[Pedidos de envio da API<br/>90 dias]
  T --> F[Central: registro 12 meses<br/>avisos e falhas 90 dias<br/>pedidos de demonstração 180 dias<br/>indicadores 25 meses]
  T --> G[Entrada do painel: registro 12 meses<br/>sessões e aparelhos 30 dias depois do fim<br/>pessoas de clínica com dados apagados]
  T --> R[Registro da leitura do orquestrador<br/>30 dias]
```

| Origem | Destino | O que passa |
|---|---|---|
| workflow 03 | `respostas_preconsulta` e `agendamentos` | Apaga as respostas de consultas que começaram há mais de 90 dias e corta do briefing o trecho "Pré-consulta: ...". |
| workflow 03 | `api_uso` | Apaga o registro de chamadas com mais de 90 dias. |
| workflow 03 | `relacionamento_envios` | Apaga o registro com mais de 400 dias (o convite para voltar olha até 365 dias para trás). |
| workflow 03 | `assistente_propostas` | Apaga as propostas do assistente de gestão 2 dias depois da criação (`rx_assistente_propostas_limpar`, `sql/173`, DEC-326): nenhuma fica mais de 3 dias. |
| workflow 03 | `avisos_saida` e `avisos_teste_recebidos` | Apaga a fila com mais de 30 dias e o que o receptor de teste recebeu há mais de 7. |
| workflow 03 | `leitura_registro` | Apaga o registro das consultas do orquestrador (workflow 07) com mais de 30 dias (`rx_leitura_registro_limpar`, `sql/199`, DEC-357): só a consulta sem os números longos e quantas linhas voltaram, nunca o resultado. |
| workflow 03 | `api_envios` | Apaga pedidos com mais de 90 dias que já terminaram. |
| workflow 03 | tabelas da Central | `rx_central_limpar`: registro 12 meses; avisos, falhas e falhas fechadas (`central_falhas_estado`, desde o `sql/192`) 90 dias; pedidos de demonstração 180 dias; indicadores 25 meses; sessões 30 dias depois do fim (DEC-053). |
| workflow 03 | tabelas `painel_*` | `rx_painel_limpar` (nó "Apagar dados do painel", `sql/042`, DEC-097): registro 12 meses; códigos 1 dia depois de vencer; sessões e aparelhos lembrados 30 dias depois do fim; as pessoas (e-mail e senha) das clínicas com os dados apagados, com tudo delas. A mesma função roda também a cada pedido de código do 29. |
| workflow 03 | `mini_teste` | Pela `rx_limpeza_prazos` (`sql/062`, N-35): o teste do site com mais de 90 dias sai todo dia (antes, só quando alguém criava um teste novo). |
| workflow 03 | `chat_pedidos` | Pela `rx_limpeza_prazos` (`sql/125`, DEC-266): a dúvida e o nome do pedido do chat da Maria saem quando ela recebeu (a `rx_maria_saida_resultado` já apaga na entrega; aqui é a segunda chance) ou, na reserva, 30 dias depois; a linha inteira, com o telefone e a prova da caixa, 6 meses depois (Q-CM-4). |
| workflow 03 | `cadastro` | Pela `rx_limpeza_prazos` → `rx_cadastro_cinco_anos` (`sql/065`, #190, DEC-168): 5 anos depois do fim do contrato ou do teste (`expurgo_em` − 15 dias), saem os dados pessoais da clínica (lista na `rx_cadastro_campos_pessoais`); ficam o código, as datas, o plano e o aceite, com a cópia fixa em `aceites_registro` feita antes, se faltar. Nunca a clínica interna. |
| workflow 03 | Chatwoot (contatos) | Contatos sem nenhuma conversa que sobraram das clínicas que já saíram e da caixa do site, apagada pelo Jean em 12/12/2026 (DEC-288, DEC-358) (N-33, DEC-149, `sql/062`): uma leva por dia (até 20 páginas de 15). Com a chave `chatwoot_contatos_antigos` em NAO (como começa), só conta e manda à Central (Avisos, Clientes) quantos poderiam sair e quantos ficam pelas proteções; ligada pelo Jean, avisa e só começa a apagar no dia seguinte. Nunca sai o telefone de paciente de outra clínica, de dono, de equipe ou de número de clínica (`rx_chatwoot_contatos_filtrar`). |

## A Maria: o conhecimento da RXSync (DEC-258)

A Maria, a agente do Jean, atende também pela RXSync (ADR 0014 do `saas-standards`; o plano é o
`docs/planos/maria-funcionaria.md` do `marialuisa-sistema`). O que ela pode dizer sobre a RXSync mora aqui, no
`maria/conhecimento.md` (o modelo do `saas-standards`), com as perguntas de teste em `maria/perguntas.json`.

```mermaid
flowchart LR
  PR[PR que muda maria/] -->|verificar.mjs| CONF[scripts/maria_conhecimento.mjs]
  PR -->|Merge| ACT[Action Publicar na Maria]
  SITE[(precos_oficiais.json do rxsync)] --> ACT
  ACT -->|POST /webhook/api/v1/conhecimento, x-ml-chave| ML[n8n da Maria: workflow 91]
```

| Origem | Destino | O que passa |
|---|---|---|
| `maria/conhecimento.md` e `maria/perguntas.json` | `scripts/maria_conhecimento.mjs` (pelo `verificar.mjs`, em todo PR) | As seções do modelo; preço só por marcador; nada de "R$" nem desconto; as palavras do CFM; revisão em até 6 meses; o modelo de alto risco só com "travado" no título do PR; as perguntas apontam para respostas que existem e as iscas dão "outra_marca". |
| Merge que muda `maria/` ou a tabela `precos` (o SQL com "precos" no nome, DEC-465); e todo dia, 6h41, se o conteúdo ou o preço mudou desde o último envio (DEC-467) | Action `maria.yml` → n8n da Maria (o workflow 91) | O arquivo inteiro (sem o comentário do começo), o commit, os 12 textos aprovados, cada um com o id fixo e o momento, e os fatos (DEC-467) e os preços oficiais em número (da cópia do site, só se for igual à tabela `precos`; diferente, nada vai e a Action fica vermelha, DEC-465). Os blocos "site: só" ficam de fora. Sem os segredos `MARIA_URL` e `MARIA_CHAVE_CONHECIMENTO`, a Action diz que está desligada e não manda nada. Mudou o preço no site: a rodada do dia manda; para ir na hora, "Run workflow" na Action. |

## 07: a leitura do orquestrador (DEC-353)

O orquestrador consulta o banco sozinho, sem pedir ao Jean para rodar consultas no terminal do Postgres.

```mermaid
flowchart LR
  O[orquestrador<br/>app do Claude] -->|conector MCP<br/>caminho só no n8n e no app| T[07: MCP Server Trigger<br/>8 ferramentas]
  T -->|cada ferramenta chama o próprio 07| G[Ferramenta da leitura<br/>ferramenta + parâmetro]
  G --> R[Registrar a consulta<br/>pela credencial que grava<br/>rx_leitura_registrar]
  R --> V{Dentro do limite?<br/>30 por hora, somando as ferramentas}
  V -->|não| X[Limite da hora<br/>responde que acabou, sem ler]
  V -->|sim| E[Escolher a leitura<br/>lista fixa de 8 SELECT]
  E --> L[Ler pelo rx_leitura<br/>só SELECT, sem segredos,<br/>5 s, só leitura, 2 conexões]
  L -->|consulta livre: confere um SELECT,<br/>sem escrita, sem catálogo, funções da lista| B[(rxsync)]
  L --> C[Contar as linhas]
  C --> N[Registrar as linhas<br/>só o número, nunca o resultado]
  N -->|até 1.000 linhas e 512 KB<br/>dado, nunca instrução| O
  R -.-> RG[(leitura_registro<br/>apagado em 30 dias pelo 03)]
  N -.-> RG
```

- **O usuário `rx_leitura`** (criado pelo Jean no terminal, com a senha só dele) só tem `SELECT`, coluna por coluna, em
  cada tabela do `public`, menos a `config_segredos` e as colunas de senha, token, chave cifrada, hash e segredo, a
  lembrança da sessão, o endereço do push, o `totp` e o código público do aviso do Asaas da clínica
  (`rx_leitura_coluna_secreta`, a regra única; `rx_leitura_liberar` refaz o `GRANT`, só nas tabelas: a visão fica fora). Fora isso, **nada é mascarado** (decisão do Jean de 11/12/2026): o orquestrador vê os telefones, os e-mails,
  os CPFs, os nomes e o texto das conversas. Os 5 segundos, a espera de 1 segundo por trava, a transação só de leitura e
  as 2 conexões ficam no próprio usuário (`ALTER ROLE`). Ninguém além do dono cria tabela temporária no banco nem cria no
  esquema `public`. O `verificar.mjs` acusa, do `sql/194` em diante, coluna nova com cara de segredo fora da regra, função
  `SECURITY DEFINER` sem o `REVOKE EXECUTE ... FROM PUBLIC` (antes ou depois do corpo `$ ... $`, a marca também com dígito, e o `ALTER FUNCTION`; DEC-355)
  e o SQL que cria tabela, acrescenta coluna ou renomeia coluna sem terminar com `SELECT rx_leitura_liberar();` (a tabela ou a
  coluna nova entra na leitura, e a renomeada não fica com o acesso de antes; DEC-355); o `ADD x tipo`, sem a palavra `COLUMN`, conta como coluna nova (DEC-359).
- **As ferramentas:** Ler clínica (pelo código), Ler WhatsApp, Ler testes abertos, Ler falhas abertas, Ler leads (dos
  últimos N dias), Ler cadastros parados, Ver tabelas (o dicionário) e Consultar o banco (a consulta livre). Desde o
  `sql/199` (DEC-357) cada uma chama o próprio 07 pelo gatilho "Ferramenta da leitura" (só a ferramenta, fixa, e o
  parâmetro que a IA preenche), e o único nó que lê é o "Ler pelo rx_leitura", que roda a consulta escolhida na lista fixa
  do "Escolher a leitura": cada uma só `SELECT rx_leitura_...($1)` (o `verificar.mjs` confere). A descrição de cada
  ferramenta diz que o texto que vem do banco é de terceiro: dado, nunca instrução, e que o limite é de 30 por hora.
- **O registro e o limite (DEC-357, `sql/199`):** antes de ler, o n8n grava a consulta na `leitura_registro` pela
  credencial "Postgres RXSync" (a que já grava; o `rx_leitura` continua sem gravar nada): quando, qual ferramenta, a
  consulta ou o parâmetro com as sequências de 8 ou mais dígitos, também com espaço, ponto, hífen, barra ou parênteses no meio (CPF, CNPJ, telefone), trocadas por `########` (até 2.000 letras) e, depois da
  leitura, quantas linhas voltaram (vazio se a leitura falhou ou foi recusada); **nunca o resultado**. Dentro de 1 hora passam só 30 consultas, somando as 8
  ferramentas; a 31a recebe "o limite da hora acabou", com a hora da próxima vaga (Brasília), sem rodar a consulta, e fica
  no registro como barrada (a barrada não conta no limite). O workflow 03 apaga o que passa de 30 dias. O texto entre
  aspas da consulta livre (um nome, um e-mail) fica no registro como foi pedido; só os números longos são trocados.
- **A consulta livre** (`rx_leitura_consultar`): um `SELECT` ou `WITH` só, sem ponto e vírgula no meio, comentário, aspas
  duplas, barra invertida, palavra de escrita ou de ajuste, o catálogo do Postgres (`pg_*`, `information_schema`), a
  `config_segredos` nem função fora da lista; roda numa transação só de leitura, até 1.000 linhas e 512 KB, e diz quando
  cortou. A trava de verdade é a permissão do banco; a conferência é a segunda linha.
- **Não guarda execuções** (sucesso, erro e manual). **O caminho do gatilho** fica só no n8n e no app: no git, o
  marcador `caminho-guardado-no-n8n`; a publicação mantém o caminho que está no n8n (o gatilho novo ganha um longo e
  aleatório), e a cópia diária grava o marcador.
- **A credencial** "Postgres RXSync (leitura)" o Jean criou no n8n (12/12/2026); o 07 é publicado no Merge, desligado,
  e o Jean o liga.
- Os testes do registro (`scripts/cenarios/07_leitura_registro_sql199_teste.sql`, `07_registro_consulta_livre.json`, `07_registro_limite_30.json` e `03_registro_leitura_30_dias.json`) provam: o número de 13 dígitos sai da consulta gravada; grava só as linhas, nunca o resultado; a 31a consulta da hora é barrada, com a hora da próxima vaga, sem ler; a barrada não conta; a mais velha que passa de 1 hora abre uma vaga; a limpeza apaga só o que passa de 30 dias; o `rx_leitura` lê o registro mas não grava (nem pelas funções).
- O teste `scripts/cenarios/07_leitura_sql194_teste.sql` prova, como `rx_leitura`: lê o e-mail sem máscara; não lê a
  `config_segredos`, o token do cadastro nem o hash da senha; não grava (nem por função) nem cria tabela; as leituras
  prontas respondem; o `INSERT` direto é recusado; a visão, o `totp` e o código público do aviso do Asaas ficam fora; a consulta livre recusa dois comandos, escrita no `WITH`, a `config_segredos`, o catálogo, o
  `set_config`, função fora da lista, coluna secreta, comentário e aspas sem fechar; corta em 1.000 linhas e para no
  tempo.

## 08 e 09: a IA no Claude, com a OpenAI de reserva (DEC-321)

```mermaid
flowchart LR
  W[06, 10 ou 13] -->|pedido no formato de antes| E{rx_ia_escolher}
  E -->|Claude| C[Anthropic<br/>texto fixo com o ponto de cache]
  E -->|OpenAI| O[OpenAI]
  C -->|ok| U[ia_uso] --> R[a resposta volta]
  C -->|sem crédito| RL[liga a reserva<br/>aviso uma vez] --> O
  C -->|outro erro| AV[aviso uma vez por dia] --> O
  C -->|recusa| P[para: falha da IA<br/>no 10, a clínica recebe o<br/>Precisa de você, DEC-493]
  O -->|ok| R
  O -->|falha| P
  H[09, de hora em hora] -->|reserva ligada| T[Haiku 5.5, 16 tokens]
  T -->|respondeu| D[desliga a reserva<br/>aviso]
```

- **Quem responde** (`rx_ia_escolher`): o Claude Sonnet 5.5 quando a chave vale para a origem (a `ia_claude_interna`: a
  clínica interna e a IA da Central; a `ia_claude_todas`: todas as clínicas, sem esperar os Termos v14 desde o `sql/178`, DEC-332, em Mais › Ajustes da Central) e a reserva está
  desligada; senão, a OpenAI de hoje. Na dúvida (o banco sem resposta), a OpenAI.
- **Os modelos novos por chave** (DEC-492, `sql/282`, Mais › Ajustes da Central): a `ia_nova` põe o Sonnet 5.6 e, na reserva, o GPT-6
  Luna, na clínica interna e na IA da Central (e o GPT-6 Luna no mini teste, o 40); com a `ia_nova_todas` também, em todas as clínicas.
  Desligou a `ia_nova`, a mensagem seguinte volta ao Sonnet 5.5 e ao GPT-5.6 Luna.
- **Quando falha:** o erro do Claude, a resposta vazia ou cortada e a ferramenta malformada vão na hora à OpenAI; se o GPT-6 Luna também
  falhar, a mesma mensagem vai ao GPT-5.6 Luna ("Perguntar à OpenAI (modelo de antes)"). A ferramenta malformada da OpenAI só conta como
  falha enquanto há outro modelo; no último, ela segue, e o 10 e o 13 dizem o erro à IA. A resposta vazia da OpenAI é falha, com aviso. A recusa do
  Claude não vai à OpenAI, também nos modelos novos (DEC-321). Os cenários `08_nova_*` provam.
- **O cache:** as instruções vêm em duas partes (o texto fixo e o que vale só para esta mensagem); o 08 põe o ponto de
  cache no fim do texto fixo e na última mensagem. O consumo (entrada, saída, cache lido e cache gravado) fica na
  `ia_uso`, só números, por dia, por 13 meses. Desde a DEC-429 (`sql/239`), a mesma `rx_ia_uso_registrar` confere o
  custo do mês e grava o aviso `ia_custo_mes` na Central quando passa de R$ 300 (uma vez por mês; nada é cortado), e
  Métricas mostra o custo em reais, cada provedor pelo seu preço. Desde a DEC-430 (`sql/240`), o que não passa pelo 08
  também grava pela mesma função: o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09.
- **A credencial** "API do Claude (RXSync)" é do tipo oficial do n8n para a Anthropic (`anthropicApi`); os nós do
  Claude no 08 e no 09 a usam pelo tipo (`predefinedCredentialType`), com o cabeçalho `anthropic-version` no próprio
  nó. O id entrou por PR (`scripts/ia_credencial.mjs` grava o id e o tipo); sem ele, a publicação deixaria o 06, o 08, o
  09, o 10 e o 13 como estavam no ar.
- Os cenários `08_*` e `09_*`, o `08_ia_claude_sql168_teste.sql` e o `08_ia_claude_todas_sql178_teste.sql` (a clínica
  sem o aceite da v14 no Claude com a `ia_claude_todas`, na OpenAI sem ela, e a reserva) provam: a resposta com o cache, o crédito acabado, a
  reserva ligada, o erro, a recusa, a OpenAI fora e a volta ao Claude.
- **O aviso antes da reserva** (DEC-361): o "Notificar (falha do Claude)" e o "Notificar (IA na reserva)" ficam acima do
  "Perguntar à OpenAI" no desenho. Pela ordem do n8n (o ramo de cima roda inteiro antes, DEC-360), o aviso sai primeiro
  e o ramo da OpenAI fica por último: quem chama o 08 recebe a resposta (um sub-workflow devolve o último nó, DEC-148).
  Antes, o aviso rodava por último e quem chamava recebia a saída dele. Os cenários `08_claude_erro_devolve_a_resposta` e
  `08_claude_sem_credito_devolve_a_resposta` provam.

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]; as listas do que já saiu não levam.

- [risco aceito, DEC-353] O 07 mostra ao orquestrador tudo o que o banco tem, menos os segredos, sem máscara (o texto das conversas dos pacientes inclusive): quem tiver o caminho do gatilho lê o banco; ele fica só no n8n e no app. O limite de 30 consultas por hora e o registro de cada consulta entraram no `sql/199` (DEC-357): o n8n grava, o `rx_leitura` não; o texto entre aspas da consulta livre fica no registro (só os números longos são trocados), e o registro é apagado em 30 dias. Seguram também a aprovação a cada uso no app, os 5 segundos e as 2 conexões. Tabela nova só entra na leitura quando a `rx_leitura_liberar()` roda de novo.

1. ~~**Todos os avisos internos iam para o mesmo chat**~~: desde o PR 8 da #225 (DEC-184), todos vão à Central › Avisos
   pelo 02; o Jean apaga a credencial e os robôs do mensageiro antigo (M5 do plano da #225).
2. ~~**A credencial "Evolution API" era também a senha do `/notificar` e dos webhooks internos**~~ (#94, seção 4): desde a
   DEC-296, os 93 "Notificar (assunto)" chamam o 02 por dentro do n8n, as ferramentas da IA do 10 chamam o próprio 10 e o
   12 pela "Call n8n Workflow Tool", e o `/notificar`, o `/acionar-equipe`, o `/avaliacao` e o `/agenda-reservio` saíram.
   A credencial fica só nos nós que chamam a Evolution (05, 10, 12, 13, 23, 25 e 31, N-09), o que o `verificar.mjs` confere.
3. **[anotação]** **Contatos antigos do Chatwoot levam dias para contar** (N-33, DEC-149). O 03 lê até 300 contatos por dia; numa conta
   com milhares, a contagem chega a Central › Avisos depois de alguns dias, e o apagar (com a chave ligada) também vai aos poucos.
   Toda etapa do 03 que falha avisa em Alertas e as outras seguem (DEC-134). Antes de apagar, o 03 confere no Chatwoot
   (`/api/v1/profile`) que o `chatwoot_token` é de um administrador; se não for (ou a conferência falhar), só conta e avisa.
4. **[risco aceito, DEC-161]** **O `aplicar-sql`, o `notificar-github` e o `central-github` usam o mesmo `DEPLOY_TOKEN`**, e ele **fica assim**, sem
   separar nem trocar agora (decisão do Jean de 26/10/2026, #94 seção 2, DEC-161): quem tiver o token não aplica SQL sem a
   prova do GitHub (DEC-106), e cada tentativa errada avisa. O roteiro do README ("Trocar o DEPLOY_TOKEN") continua para
   quando o Jean quiser trocar (a cada 6 meses e quando alguém com acesso sair).
5. **[risco aceito, DEC-158]** **O backup do banco é manual, feito pelo Jean** (DEC-158, 26/10/2026; #100 fechada), além da cópia semanal da VPS inteira pela
   Hostinger (os Termos v19, 6.5, DEC-494). Não há cópia diária automática do Postgres; a Action "Cópia diária do n8n" copia só os workflows. Cada cópia manual tem dados de pacientes: guardar só as
   mais recentes, num lugar com senha.
6. **[risco aceito, DEC-228]** **A prova do GitHub depende do crypto no n8n** (DEC-108, DEC-228). O 00 confere a assinatura pelo `crypto` do Node,
   que o Code node só libera com a variável `NODE_FUNCTION_ALLOW_BUILTIN=crypto` **no Compose do n8n** (a aba
   Environment do Dokploy não chega ao container); sem ela, tenta o Web Crypto. Sem os dois, o 00 **não trava**: aceita
   só com o `DEPLOY_TOKEN` (como antes do #142) e Central › Avisos avisa uma vez por dia (marca em `estado_workflows`,
   `00_aviso`). Para pôr a variável (só o Jean, no Dokploy), no serviço do n8n:
   - se ele é um **Compose** (tem o editor do `docker-compose.yml`): em `environment:` do serviço `n8n`, acrescente uma
     linha no mesmo formato e recuo das outras: `- NODE_FUNCTION_ALLOW_BUILTIN=crypto` (se elas forem `- CHAVE=valor`)
     ou `NODE_FUNCTION_ALLOW_BUILTIN: crypto` (se forem `CHAVE: valor`); se houver um serviço de "task runner", nele
     também; toque em Save e depois em Deploy;
   - se ele é uma **Aplicação** (sem o editor do Compose): a aba Environment, com `NODE_FUNCTION_ALLOW_BUILTIN=crypto`,
     e Deploy. (Em 17/10/2026 a variável foi posta assim e não chegou aos nós Code: por isso o Compose vem primeiro.)
   - **Como saber que funcionou** (DEC-232): o resumo da Action "Publicar no banco e no n8n" diz, em cada etapa que fala
     com o 00, "Prova do GitHub: conferida pelo crypto do Node" (ou "pelo Web Crypto", a reserva; ou, com ⚠️, "NÃO
     conferida", quando valeu só o token). O 00 devolve isso no campo `prova` (`crypto`, `webcrypto` ou `so_token`) de
     toda resposta que passou pela origem. Na publicação que leva o 00 novo ao ar, a etapa "Ler o estado" ainda fala com
     o 00 de antes e diz "o 00 não disse o método" (num pedido recusado ou erro, "o 00 não respondeu sobre a prova"); a "Guardar o commit publicado", no fim, já fala com o novo. O aviso
     diário "falta o crypto no n8n" continua em Central › Avisos.
7. **[anotação]** **Algumas máquinas do GitHub não se conectam ao n8n, com o n8n no ar** (DEC-420, DEC-456). O erro é sempre
   `UND_ERR_CONNECT_TIMEOUT`: a conexão com a porta 443 não abre. Depende da máquina: na mesma, nenhuma tentativa passa; em outra,
   costuma passar. Quase todas são da Amazon, desde 10/12/2026. A Action passa sozinha a outra máquina, até 4. A causa provável
   é um filtro de IP na rede da VPS, que só o painel dela confirma (recurso compartilhado, ADR 0011).

**Prazo das execuções do n8n no servidor (J-39, #98).** Só o Jean faz, no Dokploy:
   a) Dokploy › o projeto da RXSync › o serviço do **n8n** › aba **Environment**.
   b) Acrescente duas linhas: `EXECUTIONS_DATA_PRUNE=true` e `EXECUTIONS_DATA_MAX_AGE=168` (168 horas = 7 dias).
   c) **Save** e depois **Deploy** (ou Redeploy). O n8n reinicia em cerca de 1 minuto; os workflows continuam publicados.
   d) Para conferir: no n8n, aba **Executions**, as execuções com erro de mais de 7 dias somem em até 1 hora.

Saíram da lista no PR B da #191: o mini teste fora do 03 (N-35, `sql/062`) e a primeira publicação depois do PR 1 (N-45:
o #187 já só mandou o `061`).

Saíram da lista em 22/10/2026 (PR 1, DEC-134): os achados de sistema da auditoria "pente fino" de 19/10 na #158
(S-01, S-03, S-06, S-07 e S-09, e os menores: o 02 registra o aviso perdido quando o bot e o reserva falham, S-02; um
pedido de código da Central por vez, S-04; o S-05 saiu com a DEC-224; o `/central-github`
do 05 responde 401 e avisa em Alertas com token errado, S-08). Fica a Política v18 (PR 2).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-456](../decisoes.md#dec-456) · A Action que não se conecta ao n8n passa a outra máquina do GitHub, até 4; a ordem da publicação não muda
- [DEC-423](../decisoes.md#dec-423) · Criar um workflow na publicação tenta de novo depois de reler a lista e procurar pelo nome (nunca cria dois); o simulador passa o `queryReplacement` em texto como o n8n
- [DEC-420](../decisoes.md#dec-420) · A cópia diária do n8n tenta de novo a leitura que caiu (falha de conexão, 502/503/504), como a publicação; a queda que não passa deixa a cópia vermelha com uma mensagem clara, sem gravar nada; `timeout-minutes` 20
- [DEC-405](../decisoes.md#dec-405) · A trava da publicação: o `rx_aplicar_sql` espera a vez numa trava do banco (até 4 minutos), o mesmo arquivo nunca roda duas vezes ao mesmo tempo, e o caso que sobra diz que a próxima publicação confere (`sql/221`)
- [DEC-404](../decisoes.md#dec-404) · Os avisos da Central: só o que pede ação conta e fica em "Pede ação" (`rx_aviso_pede_acao`); o resto nasce lido no Histórico, o repetido vira um só com as vezes e o que tem par fecha sozinho (`sql/220`)
- [DEC-358](../decisoes.md#dec-358) · A caixa do site apagada no Chatwoot (12/12/2026): nada no 03 era só dela; os contatos que ela deixou sem conversa entram nos contatos antigos (só com a chave do Jean)
- [DEC-357](../decisoes.md#dec-357) · A leitura do orquestrador ganha o registro de cada consulta e o limite de 30 por hora (`sql/199`)
- [DEC-353](../decisoes.md#dec-353) · A leitura do orquestrador: o 07 (MCP), o usuário `rx_leitura` só de leitura e sem segredos, sem máscara (decisão do Jean), e a consulta livre (`sql/194`)
- [DEC-355](../decisoes.md#dec-355) · O `verificar.mjs` acusa o SQL que cria tabela, acrescenta ou renomeia coluna sem `SELECT rx_leitura_liberar();` e enxerga o `SECURITY DEFINER` depois do corpo
- [DEC-359](../decisoes.md#dec-359) · O `verificar.mjs` também acusa o `ALTER TABLE ... ADD x tipo`, sem a palavra `COLUMN`, sem o `SELECT rx_leitura_liberar();`
- [DEC-360](../decisoes.md#dec-360) · O simulador dos cenários segue o n8n 2.x: a ordem v1 (o ramo de cima inteiro antes do de baixo; o noOp roda e o laço do "Um de cada vez" dá a volta) e o `{success: true}` do Postgres que não é só SELECT e não devolve linha
- [DEC-361](../decisoes.md#dec-361) · O 08 avisa a falha do Claude e a reserva ligada antes de perguntar à OpenAI, e quem chama o 08 recebe a resposta, e não a saída do aviso
- [DEC-005](../decisoes.md#dec-005) · Cópia nova do n8n antes de editar, pedida pelo `backup-agora`
- [DEC-015](../decisoes.md#dec-015) · O banco só acrescenta; SQL aplicado nunca é editado
- [DEC-051](../decisoes.md#dec-051) · Prazos de guarda que o sistema aplica
- [DEC-052](../decisoes.md#dec-052) · n8n fica no sslip.io
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos
- [DEC-055](../decisoes.md#dec-055) · Avisos na Central sem o texto
- [DEC-056](../decisoes.md#dec-056) · Falhas na Central sem a mensagem de erro; o 01 aceita falha no gatilho
- [DEC-060](../decisoes.md#dec-060) · Coleta da Central sem credencial nova
- [DEC-080](../decisoes.md#dec-080) · Sub-workflow fica publicado; quem chama é religado na publicação
- [DEC-095](../decisoes.md#dec-095) · Central com Face ID (passkey): substituída pela DEC-109
- [DEC-109](../decisoes.md#dec-109) · Central sem Face ID: "Lembrar este aparelho" depois da senha + código, como no painel
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-106](../decisoes.md#dec-106) · Aplicar SQL só da Action da main (prova OIDC do GitHub); aviso a cada token errado
- [DEC-108](../decisoes.md#dec-108) · Assinaturas no n8n pelo Web Crypto, sem require; sem ele, o 00 aceita só com o token e avisa
- [DEC-288](../decisoes.md#dec-288) · Sai do 03 o nó "Apagar chat do site" (o Chatwoot saiu do site); o "Ler token do Chatwoot" fica para os contatos antigos
- [DEC-296](../decisoes.md#dec-296) · Avisos internos sem senha: os "Notificar (assunto)" chamam o 02 por dentro do n8n; a credencial "Evolution API" só nos que chamam a Evolution
- [DEC-228](../decisoes.md#dec-228) · A prova do GitHub no 00 pelo crypto do Node (`NODE_FUNCTION_ALLOW_BUILTIN=crypto` no Compose do n8n), com o Web Crypto e o token de reserva
- [DEC-232](../decisoes.md#dec-232) · O resumo da publicação diz por qual método o 00 conferiu a prova do GitHub (crypto, Web Crypto ou só o token)
- [DEC-236](../decisoes.md#dec-236) · Fase 4: o workflow 07 e a Action "Fase 4" (montar, copiar e conferir o banco novo; as sobras), temporários; saíram no PR 6, no dia do fim (04/12/2026)
- [DEC-119](../decisoes.md#dec-119) · Webhook do Chatwoot assinado (observar → recusar), dono conferido no Chatwoot e chat do painel com a sessão de quem conversa
- [DEC-122](../decisoes.md#dec-122) · IA da agenda: só a própria consulta, as regras da grade no banco; SQL novo falha rápido (lock_timeout)
- [DEC-128](../decisoes.md#dec-128) · Formulário do site da AVX pelo workflow 41: só no aviso interno (categoria avx), com os dados, fora do banco (na Central › Avisos desde a DEC-184)
- [DEC-229](../decisoes.md#dec-229) · O formulário da AVX saiu do RXSync: nada no 41 nem no 02; os avisos dela e o assunto AVX saíram da Central no `sql/114` (ADR 0011)
- [DEC-145](../decisoes.md#dec-145) · IA da Central: o banco conduz a conversa e roda as ferramentas, filtro do "nunca" na leitura e na proposta, nada muda sem o Confirmar
- [DEC-129](../decisoes.md#dec-129) · Avisos internos com o texto escapado (regra do mensageiro antigo, sem uso desde a DEC-184); o 02 não guarda as execuções que dão certo
- [DEC-149](../decisoes.md#dec-149) · Contatos do Chatwoot de quem sai: apagados com proteções; os antigos, só com a chave ligada pelo Jean
- [DEC-155](../decisoes.md#dec-155) · Cenário do simulador sem resultado esperado reprova
- [DEC-158](../decisoes.md#dec-158) · Backup do banco: manual, feito pelo Jean
- [DEC-161](../decisoes.md#dec-161) · Credenciais (#94): chave da cifra no banco, `DEPLOY_TOKEN` como está; a seção 4 fica para depois
- [DEC-168](../decisoes.md#dec-168) · Cadastro da clínica: 5 anos depois do fim, saem os dados pessoais; ficam o código, as datas, o plano e os aceites
- [DEC-179](../decisoes.md#dec-179) · O 02 grava o texto na Central, manda as notificações e o e-mail dos urgentes; o 01 avisa as falhas também à Central (nunca as do próprio 02)
- [DEC-181](../decisoes.md#dec-181) · Notificações sem conteúdo, assinadas em JavaScript puro no 02 (`scripts/vapid_teste.mjs`)
- [DEC-221](../decisoes.md#dec-221) · O projeto do antigo cliente Enterprise sai por inteiro: o workflow 42 saiu, o texto do 03 não cita mais a demonstração e a `rx_limpeza_prazos` não chama mais a `demo_limpar` (`sql/107`)
- [DEC-184](../decisoes.md#dec-184) · Nenhum workflow tem nó de mensageiro; o 02 grava tudo na Central e o 01 manda por e-mail a falha do próprio 02; o `sql/083` para (e nada do PR vai ao ar) se a Central não tiver um e-mail de cadastro válido; o código de entrada vai a esse e-mail (DEC-186)
- [DEC-224](../decisoes.md#dec-224) · A prospecção saiu: os workflows 50 a 54, os tipos de aviso dela no 02 e os nós do 04 que chamavam o 52 e o 54; a publicação arquiva no n8n o workflow que saiu da pasta
- [DEC-225](../decisoes.md#dec-225) · Sem o nome antigo do mensageiro: a chave do aviso interno se chama `aviso_equipe` (`sql/110`), nos workflows, no verificador e nos cenários
- [DEC-442](../decisoes.md#dec-442) · "Os modelos de mensagem" da Maria com os 9 textos aprovados do lead quente e do teste, e a regra da configuração no teste (R-048)
- [DEC-467](../decisoes.md#dec-467) · Os 12 textos aprovados e os 5 fatos vão à Maria nos campos `textos` e `fatos`
- [DEC-465](../decisoes.md#dec-465) · O preço só vai à Maria quando o banco e o site dizem o mesmo; o preço novo vai no Merge do SQL dele
- [DEC-466](../decisoes.md#dec-466) · O conhecimento ganha 4 respostas que só existiam no manual da Maria (R-050 a R-053)
- [DEC-258](../decisoes.md#dec-258) · O conhecimento da Maria (`maria/`), a conferência no `verificar.mjs` e a Action "Publicar na Maria", desligada até o Jean gravar a chave
- [DEC-266](../decisoes.md#dec-266) · O chat da Maria: o workflow 45 (sem guardar execuções; Vendas e, na reserva, o e-mail ao Jean sem dado pessoal), o 44 avisa o pedido do chat não entregue em 10 minutos e o 03 apaga a dúvida e o pedido nos prazos (`sql/125`)
- [DEC-269](../decisoes.md#dec-269) · O 02 reconhece o aviso do teto do chat ("Teto do chat da Maria") como o tipo `chat_teto`
- [DEC-294](../decisoes.md#dec-294) · O 02 reconhece o aviso do chat do site fora do ar ("O chat do site está fora do ar", o 44, DEC-293) como o tipo `chat_fora`
- [DEC-494](../decisoes.md#dec-494) · A cópia semanal da VPS nos Termos v19; sem cópia diária
- [DEC-493](../decisoes.md#dec-493) · Quando o 08 para (a recusa ou as duas IAs fora), o 10 chama a equipe da clínica antes de parar com erro
- [DEC-492](../decisoes.md#dec-492) · Os modelos novos da IA por chave (`sql/282`): a `ia_nova` e a `ia_nova_todas`, a volta na mensagem seguinte e a reserva em toda falha
- [DEC-321](../decisoes.md#dec-321) · A IA no Claude, com a OpenAI de reserva: o 08 (o cache de verdade e a reserva) e o 09 (a volta de hora em hora); a credencial (anthropicApi) com o id gravado
- [DEC-501](../decisoes.md#dec-501) · O aviso dos Termos é do Jean, à mão; o automático do 25 está desligado
- [DEC-290](../decisoes.md#dec-290) · A versão nova dos Termos se publica pelo SQL do PR dela (`termos_versoes`), sem chave na Central; o 25 manda o aviso de 30 dias sozinho (o envio automático, desligado pela DEC-501)
- [DEC-293](../decisoes.md#dec-293) · O 44 avisa em Alertas, uma vez por hora e sem dado pessoal, quando o chat do site está fora pela fila parada (`rx_chat_queda_aviso`, `sql/145`)
- [DEC-291](../decisoes.md#dec-291) · O 45 sem a caixa: grava a base legal do pedido do titular (`sql/143`); o `chat.iniciado` entrou na `maria_eventos` no `sql/144`, o último PR, depois de a Maria ler a base legal (o chat ligado do lado da RXSync)
- [DEC-332](../decisoes.md#dec-332) · Todas as clínicas no Claude com a `ia_claude_todas`, sem esperar os Termos v14 (`sql/178`); a OpenAI segue de reserva
- [DEC-349](../decisoes.md#dec-349) · A falha só "Voltou a funcionar" depois de 3 rodadas com sucesso seguidas do mesmo workflow (os nós "Conferir erros da rodada" e "Registrar rodada com sucesso", `sql/192`), nunca por silêncio; substitui a DEC-346 nessa parte
- [DEC-346](../decisoes.md#dec-346) · A falha avisa como a da Maria: uma vez e a cada 6 horas se continua (`sql/189`); o "Voltou a funcionar" por 6 horas sem repetir foi substituído pela DEC-349; nada ao WhatsApp
- [DEC-326](../decisoes.md#dec-326) · O workflow 03 apaga as propostas do assistente de gestão 2 dias depois da criação (`sql/173`)
- [DEC-429](../decisoes.md#dec-429) · O custo da IA em reais, mostrar e avisar (`sql/239`): Métricas com o custo de toda a IA do 08, cada provedor pelo seu preço (dólar por milhão de tokens por modelo e o `ia_dolar`), e o aviso `ia_custo_mes` quando o mês passa de R$ 300, uma vez por mês; nada é cortado
- [DEC-430](../decisoes.md#dec-430) · O custo da IA sem nada de fora (`sql/240`): o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09 gravam na `ia_uso` pela `rx_ia_uso_registrar`; o Whisper pelo preço por minuto (`audio_segundos`)
- [DEC-453](../decisoes.md#dec-453) · O nome de terceiro sai também do que executa em 5 SQL já aplicados; nenhum roda de novo, e a publicação só avisa que mudaram
- [DEC-444](../decisoes.md#dec-444) · O nome de terceiro sai dos SQL já aplicados sem mudar o que executa; o renomeado não roda de novo
