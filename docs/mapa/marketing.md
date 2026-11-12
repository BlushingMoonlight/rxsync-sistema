# Marketing: prospecção ativa (workflows 50 a 54)

[← Mapa](README.md)

Prospecção ativa por campanhas, controlada pela Central: busca negócios no Google Maps (SerpAPI), aborda pelo WhatsApp
com números exclusivos de prospecção e uma IA responde e leva ao teste grátis. Decisões: DEC-069 a DEC-088.

- **Situação (16/10/2026):** chegou em 4 PRs (DEC-069) e um quinto liga os workflows. **PR 1 (#120 e a correção #121):** banco (`sql/031`), workflow
  **54** e o caminho do 04 até ele. **PR 2 (#122):** o motor (`sql/032`, workflows **50 a 53**, todos desligados, e os
  tipos de aviso no 02). **PR 3 (#123 e `rxsync` #46):** a página Marketing › Prospecção da Central, o
  `contratar.html?ref=` e o `sql/033` (custos na tela inicial). **PR 4 (`rxsync` #47 e este):** a Política v10 publicada
  (15/10/2026, escopo "empresas e profissionais que atendem com hora marcada"), o teste de balanceamento assinado
  (revisão jurídica: não feita) e o `sql/034`, com as travas que faltavam e as duas chaves ligadas (DEC-083).
  Depois, os workflows 50 a 54 ligados, com as chaves desligadas (DEC-084), e o `sql/035` (DEC-084 a DEC-087).
  **Públicos (DEC-088):** o `sql/036` (#127) tira a busca do conjunto e cria os Públicos; a aba Públicos da Central
  chegou no `rxsync` #49.
- **Workflows ligados, chaves desligadas (DEC-084):** os workflows 50 a 54 estão publicados e o relógio do 54 está
  ligado. As chaves da Central (`tela_prospeccao`, `editar_prospeccao`, `editar_numeros_prospeccao`, `prosp_busca`,
  `prosp_ia`, `prosp_disparo`) continuam NAO: sem `prosp_busca`, `prosp_ia` e `prosp_disparo`, nada chama o SerpAPI, a
  Evolution ou a OpenAI sozinho (só a confirmação do SAIR a quem já recebeu mensagem, DEC-073). Desde o `sql/034`,
  `prosp_politica_v10` e `prosp_balanceamento` estão SIM (DEC-083): o disparo só depende do Jean ligar `prosp_disparo`
  na Central (nível 3) e do motor vivo (o 52 e o 53 rodando, DEC-087).
- **Demonstrações por link (DEC-125, `sql/056`):** também ficam em Marketing na Central (aba Demonstrações), mas o
  workflow é o **43** (área do site); ver [Demonstrações por link](#demonstrações-por-link-dec-125) e [site](site.md#43-demonstração-por-link).
- **Regra de ouro:** o banco decide, o n8n executa. Travas, tetos, janelas e "não contatar" ficam em funções fixas do
  banco (`rx_prosp_*`); nenhum workflow lê uma tabela `prosp_*` inteira (o `verificar.mjs` confere).

| Nº | Workflow | Dispara | Banco | Serviços externos |
|---|---|---|---|---|
| 50 | Marketing - Busca de leads | a cada 30 segundos (DEC-124) | `rx_prosp_busca_proxima` (agenda dos públicos em uso, créditos por público e teto geral), `rx_prosp_busca_gravar` (contatos do público) | SerpAPI ("SerpAPI account"), uma página por rodada |
| 51 | Marketing - Disparo | a cada 2 minutos | `rx_prosp_lote`, `rx_prosp_envio_resultados` | Evolution: conferir número e enviar texto, com o token da própria instância |
| 52 | Marketing - Respostas e IA | webhooks `/prospeccao-whatsapp` e `/prospeccao-clique`; a cada 15 minutos | `rx_prosp_recebida`, `rx_prosp_ia_preparar`, `rx_prosp_ia_pendentes`, `rx_prosp_ia_resultado`, `rx_prosp_envio_resultados`, `rx_prosp_clique` | Evolution (token da instância), OpenAI ("OpenAI account", modelo do 10) |
| 53 | Marketing - Rotinas e medição | a cada 15 minutos; todo dia às 3h40 (o sub-workflow do "Sugerir melhorias" saiu no `sql/095`, DEC-211) | `rx_prosp_marcar_clientes`, `rx_prosp_regras_rodar`, `rx_prosp_classificar_pendentes`, `rx_prosp_classificacao_gravar`, `rx_prosp_rotina_dia`, `rx_prosp_sugestao_pegar`, `rx_prosp_sugestao_resultado` | OpenAI (classificação e sugestões) |
| 54 | Marketing - Números de WhatsApp | sub-workflow do 04 (sem webhook), publicado; o relógio de 5 minutos está ligado, mas a vigia e o teste do token só devolvem números com uma chave da prospecção ligada (DEC-084) | `rx_prosp_numero_pedido_pegar`, `rx_prosp_numero_pedido_resultado`, `rx_prosp_numeros_vigiar`, `rx_prosp_numeros_estado`, `rx_prosp_tokens_testar`, `rx_prosp_tokens_resultado`, `rx_prosp_avisos_pegar`, `rx_prosp_avisos_enviados` | Evolution (chave geral, 6 ações fixas, só `prospec-`); 02 (avisos, categoria vendas) |

## Como funciona (PR 1)

```mermaid
flowchart LR
  PG_C[Página central/<br/>Marketing] -->|acao prosp_* + sessão| W04[04 Central]
  W04 -->|rx_central → rx_central_prosp<br/>chave e nível no servidor| F[(prosp_* e<br/>rx_prosp_*)]
  F -->|pedido_numero| W04
  W04 -->|só o número do pedido<br/>sub-workflow| W54[54 Números de WhatsApp]
  W54 -->|pega o pedido e confere<br/>o prefixo prospec-| F
  W54 -->|chave geral, 6 ações| EVO[Evolution<br/>a mesma das clínicas]
  W54 -->|QR, só na resposta| W04
  T([A cada 5 minutos<br/>vigia só com uma chave ligada, DEC-084]) --> W54
  W54 -->|situação; queda pausa conjuntos| F
  W54 -->|avisos com códigos| W02[02 Telegram<br/>vendas]
  EVO -. webhook com segredo .-> W52[52 Respostas e IA]
```

## Como funciona: o motor (PR 2)

```mermaid
flowchart LR
  T50([30 s]) --> W50[50 Busca]
  W50 -->|uma página por rodada| SERP[SerpAPI<br/>Google Maps]
  W50 -->|só o mínimo| F[(banco<br/>rx_prosp_*)]
  W50 -.->|banco fora: no máximo<br/>1 alerta por hora| W01[01 Alerta de erro]
  T51([2 min]) --> W51[51 Disparo]
  F -->|lote: 1 por número,<br/>travas e sorteio do anúncio| W51
  W51 -->|conferir número e enviar,<br/>token da instância| EVO[Evolution]
  W51 -->|resultado| F
  EVO -->|eventos + segredo| W52[52 Respostas e IA]
  W52 -->|confere segredo,<br/>SAIR, situação| F
  W52 -->|espera 20 s; pedido do banco| OAI[OpenAI<br/>modelo do 10]
  W52 -->|resposta, token da instância| EVO
  SITE[contratar.html?ref] -->|clique| W52
  SITE -->|cadastro com _origem<br/>prospeccao PX-…| W20[20 Cadastro]
  T53([15 min · 3h40]) --> W53[53 Rotinas e medição]
  W53 -->|clientes, regras, foto do dia, prazos| F
  W53 -->|classificar sem telefone| OAI
  F -->|avisos com códigos<br/>fila prosp_avisos| W54[54] -->|relógio de 5 minutos| W02[02 Telegram]
  F -->|telas e relatório| W04[04 Central]
```

| Origem | Destino | O que passa |
|---|---|---|
| 50 | banco | `rx_prosp_busca_proxima()`: desde o `sql/036`, agenda as buscas dos **públicos** que um conjunto ativo de campanha ativa usa (uma vez ou toda semana, sem repetir antes de "não repetir"), confere os créditos (por busca, no mês do público e o teto geral do mês, `prosp_ajustes`) e devolve UMA página `{busca_id, q, start, hl, gl, ll}`. A página seguinte só sai se a anterior veio cheia (20). |
| 50 | SerpAPI | `engine=google_maps`, credencial "SerpAPI account" (`qEGBVPGp08CfTyeu`). No máximo uma chamada por rodada (até 120 por hora); a página vazia não gasta crédito, e os créditos do público e o teto geral do mês são conferidos antes de cada página. |
| 50 | 01 (alerta de erro) | Desde a DEC-124: se o "Pegar página" ou o "Gravar página" falharem (banco fora do ar), a rodada segue pela saída de erro até o "Limitar alerta (banco)", que deixa sair **no máximo 1 alerta por hora** pelo "Parar com alerta (banco)" (o 01 manda o Telegram e o e-mail, como para qualquer falha). As outras falhas só são contadas, na memória do workflow (`falhas_banco`, `ultimo_alerta_banco`), porque o banco é o que está fora. Duas rodadas ao mesmo tempo agendam e pegam a busca uma depois da outra (`pg_advisory_xact_lock` na `rx_prosp_busca_proxima`, `sql/055`). |
| 50 | banco | O nó **Reduzir resultados** fica só com título, telefone, nota, avaliações, categoria, `place_id`, fechado e, de passagem, o site (link wa.me) e o endereço (bairro e cidade). `rx_prosp_busca_gravar` filtra (fixo, nota, avaliações, categoria, palavras, site, aberto), exclui (órgãos públicos e, desde o `sql/058`, negócios fora da saúde, por listas fixas de nomes e categorias que a Central não tira, DEC-083 e DEC-133; clientes pelos 5 números do cadastro, pedido de demonstração e mini teste, "não contatar", abordado por outra campanha, redes, concorrentes, já na base) e pontua. Desde o `sql/036` (DEC-088), grava o **contato** (um por telefone, número completo, DEC-074; achar de novo não muda a data nem o prazo) e o põe no público, selecionado ou tirado (tirado sempre que um conjunto ativo usa o público); o negócio de outro fuso (pelo estado do endereço) não entra. O lead só nasce no envio. O resultado cru nunca chega ao banco (DEC-077). |
| 51 | banco | `rx_prosp_lote()`: só com as três chaves (`prosp_disparo`, `prosp_politica_v10`, `prosp_balanceamento`) e o motor vivo (sinal do 52 nos últimos 30 minutos e do 53 nas últimas 48 horas, `prosp_sinais`, DEC-083). Por número conectado e ligado: aquecimento e teto (10 por hora), conjunto e campanha ativos, datas, janela e dias úteis no fuso (feriado nacional não), teto do conjunto (ou o reduzido por regra), orçamento e limite da campanha, pausa sorteada, follow-up vencido antes de lead novo, "não contatar", cliente e outra campanha conferidos de novo; sorteio do anúncio na primeira mensagem (DEC-081). Desde o `sql/036`, sem lead na fila, pega um **contato selecionado** dos públicos do conjunto (mesmo fuso, dentro do prazo, sem lead em outro conjunto, pontuação ou sorteio), confere tudo de novo (inclusive órgão público, fora da saúde e 60 dias) e cria o lead nessa hora. Devolve no máximo uma mensagem por número, já reservada ("pendente"). Desde o `sql/058` (DEC-132), **um envio por vez**: o lead com mensagem pendente ou de envio incerto fica de fora, e a reserva que o 51 não devolveu em 15 minutos vira "incerto" (o lead não recebe mais nada sozinho; aviso no Telegram). |
| 51 | Evolution | `POST /chat/whatsappNumbers/{instância}` e `POST /message/sendText/{instância}`, cabeçalho `apikey` = token da própria instância (nunca a chave geral; o `verificar.mjs` confere). |
| 51 | banco | `rx_prosp_envio_resultados`: enviada (com o id e o jid exato), sem WhatsApp, falhou (nova tentativa no dia útil seguinte), token recusado (401/403: número pausa e avisa) ou, desde o `sql/058` (DEC-132), **incerto** (a Evolution não respondeu, tempo esgotado: a mensagem pode ter saído; não se repete, conta como "já recebeu" e o Telegram avisa para conferir no celular do número). Falhas seguidas pausam o conjunto (regra fixa). O primeiro envio que dá certo marca o token como aceito (DEC-081). |
| Evolution | 52 | `/prospeccao-whatsapp` com o cabeçalho `x-rxsync-prospeccao` (o segredo que o 54 configurou). O **Reduzir evento** fica só com o necessário; instância fora de `prospec-` para ali. |
| 52 | banco | `rx_prosp_recebida`: confere instância e segredo (sem isso, nada é gravado). Conexão (queda pausa conjuntos), entrega e leitura (funil), mensagem: só conversa individual de um lead deste número (jid exato ou número completo); estranhos e grupos são ignorados e não gravados. "SAIR" → "não contatar" para sempre e a confirmação; mensagem do Jean pelo celular → a conversa é dele; áudio, imagem → passa para o Jean; IA desligada → aviso. Desde o `sql/058` (DEC-132): o SAIR é a palavra solta numa mensagem curta ou uma frase de saída em qualquer lugar (`rx_prosp_quer_sair`, a regra do "parar" das clínicas); sem IA (desligada, conversa com o Jean, recusada ou cadastrada), o Telegram avisa de **toda** mensagem nova; o número sem lead que já recebeu mensagem (`prosp_abordados`) e manda SAIR vira "não contatar", sem guardar a mensagem. |
| 52 | OpenAI | Depois de 20 s (mensagens seguidas viram uma resposta), `rx_prosp_ia_preparar` monta `{model, reasoning_effort, messages}` (desde o `sql/041`, pela `rx_prosp_ia_pedido`, a mesma do "Testar conversa", DEC-096): o prompt (sem dado do lead, guardado em `prosp_prompts`; a parte editável, que é o prompt do anúncio, o texto da campanha `ia.prompt_texto` ou o texto montado pelos campos, mais as regras fixas, `rx_prosp_regras_fixas`) e, à parte, nome, nicho, cidade e o link `?ref=` (`rx_prosp_contato_texto`); memória das últimas 20 mensagens. Fora do horário da IA, fica pendente e a rodada de 15 minutos responde depois. |
| 52 | banco e Evolution | `rx_prosp_ia_resultado`: marcas `[INTERESSE]`, `[FECHOU]`, `[HUMANO]`, `[RECUSOU]`, `[SAIR]` (situação, funil e aviso), texto sem marca e sem link de fora, no tamanho da campanha; consumo de tokens na mensagem; o envio pelo token da instância. Resposta que diz ou dá a entender que é uma pessoa (`rx_prosp_diz_ser_pessoa`) não sai: a conversa passa para o Jean (DEC-083). Desde o `sql/041` (DEC-096), a limpeza é a `rx_prosp_ia_limpar` (a mesma do "Testar conversa") e a resposta com valor em reais fora dos preços oficiais (`rx_prosp_preco_fora`) também não sai. Desde o `sql/042` (DEC-097), a taxa de implantação oficial (R$ 999, no mensal) também é preço oficial (`rx_prosp_precos_oficiais`). Desde o `sql/049` (DEC-110), as regras fixas também **ensinam** a implantação (uma vez só; quem começa pelo teste só paga se continuar; no anual não há) e a regra do teste (7 dias, sem cartão, a partir do go-live), e mandam citar a implantação junto do preço mensal. Desde o `sql/058` (DEC-132 e DEC-133): o contato que saiu, recusou ou cadastrou, ou a conversa que o Jean assumiu, enquanto a OpenAI respondia, não recebe a resposta (só o consumo fica, sem texto); as regras fixas citam a permanência de 12 meses do anual; o prompt fala só de clínicas, consultórios e profissionais de saúde. |
| site (`contratar.html`) | 52 | Com `?ref=PX-XXXXX` válido (mesmo alfabeto do banco): `POST /prospeccao-clique` `{ref}` com `x-rxsync-origem`, uma vez ao abrir; só a data em que abriu o link. Se a chamada falhar, a página ignora. |
| site (`contratar.html`) | 20 | O cadastro e o aceite levam `_origem: "prospeccao PX-XXXXX"` (no lugar do `document.referrer`); o 53 reconhece o lead pelo código no `_origem`. Desde a DEC-111, o código continua valendo quando o lead volta à página inicial e segue de novo para o `contratar.html` (guardado só na aba). |
| 53 | banco | A cada 15 minutos: `rx_prosp_marcar_clientes` (cadastro pelo número completo, inclusive cada número autorizado do `dono_whatsapp` desde o `sql/089`, ou `?ref=` no `_origem`; pagamento pela foto do Asaas; cliente entra no "não contatar"), `rx_prosp_regras_rodar` (pausar, cortar, reduzir pela metade ou avisar; uma vez por dia por alvo), classificação. Às 3h40: `rx_prosp_rotina_dia` (foto de ontem, prazos, resumo de ontem). |
| 53 | OpenAI | `rx_prosp_classificar_pendentes`: conversa terminada limpa pela `rx_prosp_texto_sem_dados` (sem telefone, e-mail, link com código, código e nome do negócio; desde o `sql/058`, antes só o nome); volta só JSON das listas fixas. Resposta sem etapa válida não vira classificação: o consumo fica, o lead é tentado de novo em 1 hora e, na 3ª falha, fica sem classificação (`estado_workflows`, `53_classificar`; DEC-132). |
| banco | 54 → 02 | Avisos com códigos na fila `prosp_avisos` (categoria vendas). O relógio do 54 manda a cada 5 minutos (DEC-084); o que ainda espera aparece na tela inicial da Central ("avisos na fila"). |

| Origem | Destino | O que passa |
|---|---|---|
| Página | 04 | `{acao, dados}` como as outras ações da Central (sessão no cabeçalho). Ações `prosp_*` (lista fechada no Porteiro). |
| 04 | banco | `rx_central`: confere a sessão e o nível (DEC-066 e DEC-078) e chama a `rx_central_prosp`, que confere a chave de cada parte. Para números, cria um pedido na fila `prosp_numeros_pedidos` e devolve `pedido_numero`. |
| 04 | 52 | **Testar conversa** (DEC-096): nó **Chamar simulador (52)** (Executar workflow), só `{simulacao_id}`; o 52 ("Pedido da Central (simulação)", `callerPolicy` só o 04) pega o pedido (`rx_prosp_simulacao_pegar`), pergunta à OpenAI e grava o resultado (`rx_prosp_simulacao_resultado`: a mesma limpeza da resposta de verdade; o pedido sai do banco). Sem lead, sem WhatsApp, sem gravar a conversa. |
| 04 | 54 | Nó **Chamar números (54)** (Executar workflow): só `{pedido_id}`. Ação, instância e segredo o 54 lê do banco. O arquivo do 04 guarda o 54 pelo nome (`nome:54 - …`) e a publicação troca pelo código real, criando o 54 antes (`n8n_api.mjs`). |
| 54 | banco | `rx_prosp_numero_pedido_pegar`: o pedido vale uma vez, por 2 minutos, e só para instância `prospec-…` que não esteja no `cadastro` de nenhuma clínica. Depois, `rx_prosp_numero_pedido_resultado` grava o resultado **sem o QR**; o token da instância (só ao criar) vai para `prosp_numeros_segredos`; o segredo do webhook vira resumo SHA-256 e sai do pedido. |
| 54 | Evolution | Chave geral ("Evolution API"). Só: `POST /instance/create` (já com o webhook e o segredo), `GET /instance/connect/{instância}` (QR), `GET /instance/connectionState/{instância}`, `DELETE /instance/logout/{instância}`, `DELETE /instance/delete/{instância}`, `POST /webhook/set/{instância}`. Nunca lista instâncias. O nó **Conferir pedido** confere o prefixo e a lista de 6 ações de novo. |
| 54 | 04 → página | `{ok, situacao, qr}`. O QR (imagem PNG) só segue para a resposta da página; não vai para o banco, o registro nem o Telegram. O 04 e o 54 não guardam execuções. |
| 54 (vigia) | Evolution e banco | A cada 5 minutos: situação de cada `prospec-` (`connectionState`); queda pausa sozinha os conjuntos que usam o número e põe o aviso na fila (`rx_prosp_numero_mudar`, regra fixa "número caiu"). Primeira conexão começa o aquecimento. |
| 54 (token) | Evolution e banco | Lê a situação com o **token da própria instância** (sem a chave geral), uma vez por número, para saber se a Evolution instalada aceita o token no envio (PR 2). O resultado aparece na Central e vira aviso. Desde o `sql/058` (DEC-132), só HTTP 401 ou 403 grava "recusado"; tempo esgotado ou erro 5xx fica para a rodada seguinte. |
| 54 (avisos) | 02 | Fila `prosp_avisos` (só códigos), categoria **vendas** (DEC-079). Até 5 tentativas. |

## Públicos (`sql/036`, DEC-088)

Como no Meta Ads: o **público** guarda quem pode receber mensagem; o conjunto escolhe um ou mais públicos do mesmo fuso
e cuida da entrega e dos anúncios.

```mermaid
flowchart LR
  PB[Público PB-NNNN<br/>busca, filtros, qualificação,<br/>fuso, créditos do mês] -->|agenda só se um conjunto<br/>ativo usa| W50[50 Busca]
  W50 -->|uma página| SERP[SerpAPI]
  W50 -->|contato: um por telefone<br/>90 dias da 1ª vez| CT[(prosp_contatos)]
  CT --- PC[(prosp_publico_contatos<br/>selecionado ou tirado)]
  PC --- PB
  CJ[Conjunto<br/>até 10 públicos do mesmo fuso] -->|escolhe| PB
  W51[51 Disparo] -->|lote: pega um contato<br/>selecionado e confere tudo| PC
  W51 -->|lead nasce agora<br/>telefone único| LD[(prosp_leads<br/>com o público)]
  C[Central › Prospecção › Públicos] -->|ver, tirar, pôr de volta,<br/>buscar, duplicar, arquivar| PB
```

| Origem | Destino | O que passa |
|---|---|---|
| Central | banco | `prosp_publico_salvar` (versão N+1, como as camadas), `prosp_publico_buscar` (pula termo e lugar buscados há menos de "não repetir"), `prosp_publico_contato_marcar` e `prosp_publico_contatos_lote` (tirar e pôr de volta; quem está bloqueado para sempre não volta), `prosp_publico_duplicar` (leva só os selecionados, sem buscar), `prosp_publico_arquivar`, `prosp_creditos_teto_salvar`. |
| 50 | `prosp_contatos`, `prosp_publico_contatos` | Contatos novos (`novos`), achados de novo em outro público (`de_outro_publico`, sem mudar a data) e repetidos no mesmo (`ja_no_publico`); de outro fuso não entram (`outro_fuso`). |
| 51 | `prosp_leads` | O contato vira lead com o público (`publico_id`); bloqueado para sempre sai da seleção do público. |
| 53 | `prosp_contatos` | A limpeza apaga o contato que nunca virou lead 90 dias depois de encontrado (sai de todos os públicos). |
| banco | Central | `prosp_publicos` e `prosp_publico`: tamanho, disponíveis, em conjuntos, tirados, quantos expiram em 7 dias, conjuntos que usam, créditos do mês. Telefone só com os 4 últimos dígitos. |

**Quantos negócios uma busca traz (conferido em 01/11/2026, [pedidos do Jean](../auditorias/2026-11-01-pedidos-do-jean.md), A2; `sql/085`, DEC-189):**
- cada página da SerpAPI traz até 20 negócios e gasta 1 crédito; o limite é o menor entre "Páginas por busca" (padrão 3)
  e a trava `paginas_max` (6): no máximo 120 por termo e lugar. "Créditos por busca" não limitava desde o `sql/085` e saiu no `sql/095` (DEC-211);
- a página seguinte é pedida enquanto a SerpAPI disser que há mais (`serpapi_pagination.next`, que o "Reduzir
  resultados" do 50 manda ao banco em `tem_mais`), mesmo com menos de 20 na página. Sem o campo na resposta, vale a
  regra de antes (página cheia). Página vazia sempre para. Antes do `sql/085`, a busca parava com 19 ou menos;
- o zoom só vale com coordenadas preenchidas (sem elas, o `ll` vai vazio e o lugar vai no `q`);
- os filtros padrão do público (`rx_prosp_padrao('publico')`) descartam telefone fixo (a não ser com `wa.me` no site),
  sem nota, nota fora de 4,0 a 5,0 e menos de 10 avaliações, entre outros. O descartado só é contado; a contagem de
  cada busca aparece no bloco "Últimas buscas deste público", na tela do público (a página Buscas saiu, DEC-211);
- **telefone fixo "conferir no WhatsApp"** (`busca.telefone_fixo`, DEC-189): o fixo entra com o número de 10 dígitos e a
  origem `fixo` (conta `fixo_conferir`); o 51 confere o WhatsApp antes da primeira mensagem, como faz com todos (sem
  WhatsApp = nada sai, "sem WhatsApp"). Devagar: no máximo **15 fixos por número de prospecção por dia**
  (`rx_prosp_travas`: `fixos_conferir_dia`), um por rodada do número, dentro dos tetos, das janelas e das pausas de
  sempre. O modelo "Médicos" da Central vem com "conferir".

Situação de cada contato num público (`rx_prosp_contato_situacao`, nesta ordem): bloqueado para sempre ("não contatar",
cliente, demonstração, órgão público), tirado, em conjunto (já é lead), abordado (há menos de 60 dias), disponível.

**Migração (`rx_prosp_migrar_publicos`, roda no fim do `sql/036`):** cada conjunto com busca ganha o público
"<nome> (busca)" e uma versão nova sem a busca; os leads que nunca receberam mensagem viram contatos com a mesma data e
o mesmo prazo (na fila = selecionado; para aprovar e descartado = tirado); os outros leads, as mensagens, a foto do dia
e as buscas ganham o público. Nada é apagado; rodar de novo não faz nada.

## Banco (`sql/031`)

| Tabela | Quem grava | Quem lê | Prazo |
|---|---|---|---|
| `prosp_numeros` | Central (criar, teto, ligar), 54 (situação, token testado) | Central, 54, motor (PR 2) | enquanto existir |
| `prosp_numeros_segredos` | 54 (token ao criar; resumo do segredo) | motor (PR 2: envio e conferência do webhook) | apagado junto com o número |
| `prosp_numeros_pedidos` | Central | 54 | 30 dias |
| `prosp_campanhas`, `prosp_conjuntos`, `prosp_anuncios` | Central | Central, motor | enquanto existir |
| `prosp_versoes`, `prosp_prompts` | Central (salvar, duplicar) | Central, motor | imutáveis (gatilho); saem só com a camada |
| `prosp_buscas`, `prosp_leads`, `prosp_mensagens`, `prosp_classificacoes`, `prosp_indicadores_dia` | motor (PR 2) | Central (as buscas, na tela do público) | ver a seção "Prazos" |
| `prosp_nao_contatar` | motor (PR 2), Central | motor | permanente (só o resumo) |
| `prosp_regras` (4 fixas já gravadas), `prosp_regras_disparos` | Central; 54 (número caiu); motor | Central, motor | regras enquanto existirem; disparos 12 meses |
| `prosp_anotacoes`, `prosp_custos`, `prosp_relatorios` | Central | Central | anotações 25 meses |
| `prosp_avisos` | banco (funções da prospecção) | 54 | enviados ou desistidos: 30 dias |
| `prosp_abordados` (`sql/032`) | 51 (primeiro envio e envio incerto) | 50 e 51 ("abordado por outra campanha"), 52 (SAIR depois do prazo) | 13 meses (só o resumo HMAC do telefone; até o `sql/058`, 400 dias) |
| `prosp_publicos`, `prosp_publico_contatos` (`sql/036`) | Central; 50 (contatos novos no público); 51 (tira da seleção quem está bloqueado) | Central, 50, 51 | enquanto existir; o vínculo sai com o contato |
| `prosp_contatos` (`sql/036`) | 50 | Central, 51 | 90 dias da primeira vez que foi encontrado, se nunca virou lead |
| `prosp_ajustes` (`sql/036`) | Central (teto geral de créditos do mês, nível 2) | 50 | — |
| `prosp_sinais` (`sql/034`) | 52 (`rx_prosp_ia_pendentes`, a cada 15 minutos) e 53 (`rx_prosp_rotina_dia`) | 51 (`rx_prosp_disparo_liberado`), Central (tela inicial: `motor`) | duas linhas, sempre atualizadas |

Colunas novas no `sql/032`: `prosp_mensagens` (`situacao`: pendente, enviada, falhou, recebida, interna; `erro`; `tipo`),
`prosp_leads` (`busca_id`, `anuncio_versao`, `mensagens_enviadas`, `numero_revisar`, `origem_telefone`, `ia_pendente_desde`,
`ia_trabalhando_desde`, `ia_falhas`, `saiu_em`, `recusou_em`, `classificado_em`), `prosp_conjuntos` (`teto_reduzido`,
`rodada_enviadas`), `prosp_numeros` (`proximo_envio_em`) e `prosp_buscas` (`paginas_feitas`, `rodando_desde`). O relógio
da prospecção é `rx_prosp_agora()` (na produção, sempre `now()`; só o banco dos cenários fixa a hora).

Travas num lugar só: `rx_prosp_travas()` (40 por dia por número, aquecimento 10/20/30, 10 por hora, janela 8h–18h de
segunda a sexta, pausa de 2 minutos, lote 3, 2 follow-ups, 3 mensagens por lead com 2 dias úteis entre elas, 60 dias
entre campanhas, 6 páginas por busca, mensagem até 600 letras, IA nunca entre 21h e 7h e até 15 mensagens, "pare" de
regra até 8%). `rx_prosp_validar` confere cada configuração e faz a **revisão automática** dos anúncios (sem "SAIR",
longo demais, campo que não existe, link fora do `rxsync.com.br`, palavra proibida, sem "assistente virtual" ou sem a
marca = recusado).

## Central (página e ações)

**Página (`rxsync`, `central/fonte/08_prospeccao.js`; desde a DEC-211, a prospecção mais simples):** a seção
**Prospecção** (grupo Vendas da Central), **sem abas**, no molde A:

```
Prospecção (molde A) .......... o estado numa linha ("Ligada", "Parada desde…" com "Retomar", ou "Disparo parado"),
│                                 "Para começar" (telas de edição, busca e IA, um número conectado, uma campanha
│                                 ligada) enquanto faltar algo, "Precisa de você", as campanhas (cada uma com o
│                                 interruptor: ligar = "Ligar a campanha", nível 3; pausar = um toque), os números dos
│                                 últimos 7 dias, as linhas Leads, Números, Prompt da IA, Públicos e Relatório, e o
│                                 cartão "Sinal de vida" (DEC-087)
├─ Nova campanha (molde F) ...... 5 passos: quem recebe, a mensagem, o que a IA conta, número e horário, confira e
│                                 ligar ("Ligar a campanha" ou "Salvar sem ligar"; prosp_campanha_nova e prosp_ligar_tudo)
├─ uma campanha (molde C) ....... ligar ou pausar, "Prompt da IA", "Leads", "Duplicar", os números de 7 dias, quem
│                                 recebe, a mensagem, número e horário, o "Avançado" fechado (a campanha, os conjuntos
│                                 com o interruptor, os filtros do público, "Novo conjunto", "Exportar planilha") e,
│                                 no fim, "Apagar o rascunho" e "Encerrar"
├─ Leads (molde B) .............. as visões "Lista" e "Conversas" (abas do mesmo conteúdo); na Lista, a situação e a
│                                 busca, e no fim um "Avançado" fechado com os filtros por conjunto e por público e o
│                                 "Exportar CSV"; o lead (molde C): a conversa, o funil, "Assumir"/"Devolver", "Criar
│                                 demonstração", "Marcar" e, no fim, "Não contatar"
├─ Números (molde B) ............ os números prospec-, o código (folha) e, no fim, as 4 regras de segurança fixas,
│                                 só para leitura
├─ Prompt da IA (molde E) ....... o texto da campanha, "Salvar a versão nova" (exceção registrada na DEC-211),
│                                 "Testar conversa" (folha), as regras fixas, as versões e as conversas de cada versão
│                                 (com o número da versão da campanha em vigor quando o prompt apareceu; o filtro
│                                 "Versão do prompt" das Conversas só aparece com uma campanha escolhida)
├─ Públicos (molde B) ........... o teto geral do mês e os públicos; o público (molde C): os contatos e "Buscar de novo"
└─ Relatório (molde G) .......... 7, 30 ou 90 dias, os 4 números, as enviadas por dia, as campanhas, onde as conversas
                                  pararam e as objeções
```

Os endereços antigos (`#prospeccao/buscas`, `/relatorios`, `/regras`, `/custos`) levam às telas novas. A chave
`prosp_disparo` continua travada enquanto `prosp_politica_v10` ou `prosp_balanceamento` não for SIM. Antes da DEC-211, a
página tinha as abas Início, Públicos, Leads, Conversas e Números e o "Mais" (Relatórios, Buscas, Regras e Custos, DEC-191),
o editor de cada camada no lugar da campanha e o prompt no editor da campanha e do anúncio (DEC-096).

**O QR só na tela (DEC-071):** vem na `resposta` de `prosp_numero_criar` ou `prosp_numero_qr` e vira só uma imagem dentro
da janela; sai ao fechar a janela e quando a página fica escondida (trocar de app). Nunca vai para o `localStorage`, o
`sessionStorage`, o endereço ou o registro. Com a janela aberta, a página pergunta a situação a cada 10 s (até 12
vezes) e fecha sozinha quando o número conecta.


As ações do motor ficam na `rx_central_prosp_motor` (`sql/032`); a `rx_central_prosp` foi copiada do `sql/031` com duas
mudanças (o motor e os resultados da tela inicial). Um SQL futuro que mexer nela precisa partir do `sql/032`.

Todas pela `rx_central`. Chaves: telas → `tela_prospeccao`; números → `editar_numeros_prospeccao`; o resto →
`editar_prospeccao`. Sem a chave: `{ok: false, desligada: true, chave}`.

| Ação | Nível | O que faz |
|---|---|---|
| `prosp_inicio`, `prosp_objeto`, `prosp_historico`, `prosp_numeros`, `prosp_regras` | — (leitura) | Gerenciador (campanhas › conjuntos › anúncios, números, chaves, contagem do "não contatar", travas, e os custos guardados, `sql/033`), uma camada com a configuração e as versões, o antes/depois de uma versão, os números (situação, aquecimento, teto de hoje, token testado, conjuntos que usam), as regras. Nunca token, segredo, telefone ou instância de clínica. |
| `prosp_campanha_salvar`, `prosp_conjunto_salvar`, `prosp_anuncio_salvar` | 1; 2 se a camada está ativa; 3 para trocar o número de um conjunto ou pôr um público num conjunto ativo (nome do conjunto, `sql/036`) | Confere (`rx_prosp_validar`) e cria ou grava a versão N+1. Desde o `sql/036`, o conjunto vindo da página antiga (com a busca) é recusado. |
| `prosp_campanha_nova` | 1 | A campanha em 5 passos (DEC-211, `sql/098`): o público, a campanha, o conjunto e a primeira mensagem nascem juntos, em rascunho, numa transação só (se uma parte não passa na conferência, nada fica gravado). O fuso do público vale para a entrega. Fora do assistente da Central. |
| `prosp_ligar_tudo` | 3 (o nome da campanha e a senha recente) | "Ligar a campanha" (DEC-211, `sql/098`): liga a campanha, os conjuntos e as mensagens que não estão encerrados (a mensagem cortada por regra continua cortada), os números dos conjuntos (só conectados) e as chaves `prosp_busca`, `prosp_ia` e `prosp_disparo` que faltarem, com as travas do `ligar_chave` (o disparo só com a Política v10 e o balanceamento). Fora do assistente da Central. |
| `prosp_duplicar` | 1 | Cópia em rascunho (a campanha leva conjuntos e anúncios). |
| `prosp_ligar` | desligar/pausar = 1 (um toque); ligar campanha = 3 (nome); ligar conjunto, anúncio ou número = 2 | Situação de uma camada ou `ligado` do número (só número conectado). Conjunto sem público não liga (`sql/036`). |
| `prosp_encerrar` | 3 (nome) | Encerra (não volta; a campanha leva tudo junto). |
| `prosp_apagar_rascunho` | 2 | Só rascunho sem nada ligado nem leads. |
| `prosp_numero_criar` | 2 | Cria `prospec-NN` (pula nome usado por clínica) e o pedido "criar"; o 54 devolve o QR. No máximo 5 números. |
| `prosp_numero_qr`, `prosp_numero_desconectar`, `prosp_numero_webhook`, `prosp_numero_teto` | 2 | QR de novo, desconectar (e pausar), reconfigurar o webhook (segredo novo), teto próprio (1 a 40). |
| `prosp_numero_situacao` | 1 | Pergunta a situação agora. |
| `prosp_numero_apagar` | 3 (nome da instância) | Apaga a instância; os conjuntos ficam pausados. |
| `prosp_regra_salvar`, `prosp_regra_ligar` | 1; desligar uma regra sua = 2 | Regras suas (as fixas não mudam nem desligam). |
| `prosp_anotar`, `prosp_custos_salvar`, `prosp_relatorio_salvar` | 1 | Linha do tempo, custos e colunas salvas. |
| `ligar_chave` (`prosp_busca`, `prosp_ia`, `prosp_disparo`) | desligar = um toque; ligar busca e IA = 2; ligar o disparo = 3 ("Disparo de prospecção") | O disparo é recusado sem `prosp_politica_v10` e `prosp_balanceamento` (só por SQL). |
| `prosp_leads`, `prosp_lead` | — (leitura) | Lista (filtros, por situação, 50 por página) e a conversa com o funil. Telefone só com os 4 últimos dígitos; nunca o jid. |
| `prosp_publicos`, `prosp_publico` | — (leitura) | Lista dos públicos e um público com os contatos (50 por página, filtros e busca), versões e buscas (`sql/036`). |
| `prosp_publico_salvar` | 1; 2 se um conjunto ativo usa o público | Confere e grava a versão N+1 do público. |
| `prosp_publico_renomear`, `prosp_publico_duplicar` | 1 | Trocar o nome; copiar (só os contatos selecionados, sem buscar). |
| `prosp_publico_contato_marcar` | tirar = 1 (um toque); pôr de volta = 2 se um conjunto ativo usa o público | Um contato; quem está bloqueado para sempre não volta. |
| `prosp_publico_buscar`, `prosp_publico_contatos_lote`, `prosp_publico_arquivar`, `prosp_creditos_teto_salvar` | 2 | Buscar de novo (só com `prosp_busca`); tirar ou pôr de volta em lote (ou todos); arquivar (recusado se um conjunto usa; desarquivar com NAO); teto geral do mês (0 a 20.000). |
| `prosp_prompt_ver` | — (leitura) | A página Prompt da IA (DEC-096; desde o `sql/097`, DEC-211, um prompt por campanha, sem o prompt próprio do anúncio): a parte editável (o texto da campanha ou o montado pelos campos) com o rascunho da tela por cima, o texto montado ("Começar do texto montado"), as regras fixas travadas, o texto completo, o modelo da 2ª mensagem, o modelo e a memória. Com `versoes` = SIM, as versões do texto da campanha (para "Voltar a esta versão", que salva pela `prosp_campanha_salvar`). Sem dado de lead. |
| `prosp_prompt_texto` | — (leitura) | O prompt que uma resposta da IA usou (pelo `prompt_id` da mensagem). |
| `prosp_conversas` | — (leitura) | "Revisar conversas" (DEC-098): até 20 por página, com o resultado (`rx_prosp_resultado`) e as mensagens; filtros `resultado`, `campanha_id`, `conjunto_id`, `anuncio_id`, `prompt_id`, `dias`; devolve também as versões do prompt usadas e se as sugestões estão liberadas. Nunca o telefone. |
| `prosp_simular` | 1 (chave `editar_prospeccao`; funciona com a IA desligada) | "Testar conversa" (DEC-096): contato de mentira (nome, nicho, cidade), a conversa de teste (até 15 mensagens do contato, 600 letras cada; a última é do contato) e o rascunho do prompt; até 100 respostas por dia (registro `prosp_simulacao`). Devolve o texto, a marca e se seria barrada (`diz_ser_pessoa` ou `preco`). |
| `prosp_relatorio` | — (leitura) | Relatório da DEC-082 (taxas, margem de erro, custos, vencedor por conjunto, classificações e anotações do período). A tela inicial (`prosp_inicio`) traz os últimos 7 dias. |
| `prosp_lead_marcar`, `prosp_lead_assumir` | 1 | Marcar positivo, recusou, cadastrou ou com você; assumir a conversa (a IA e os follow-ups param). |
| `prosp_lead_nao_contatar`, `prosp_lead_devolver`, `prosp_exportar` | 2 | "não contatar" para sempre; devolver à IA; exportar CSV **sem telefone** (DEC-079). |

## Política v10: cada promessa e a trava que a segura (DEC-083)

| Promessa (Política v10, seção) | Trava no banco |
|---|---|
| Assistente virtual e de onde veio o contato (3.1) | `rx_prosp_validar`: abordagem sem "assistente virtual", sem a marca ou sem "Google/Maps" é recusada |
| SAIR (3.1, 11) | texto de saída com SAIR obrigatório e sempre no fim; palavra solta em mensagem curta ou frase de saída em qualquer lugar (`rx_prosp_quer_sair`, `sql/058`); "não contatar" permanente, também para quem já saiu pelo prazo (`prosp_abordados`); a resposta da IA depois do SAIR não sai |
| 3 mensagens por contato, 2 dias úteis, seg a sex fora dos feriados nacionais, 8h–18h no horário local (3.1) | `rx_prosp_travas` + `rx_prosp_validar` (frequência ≤ 3, follow-ups ≤ 2, janelas dentro de 8h–18h, só seg a sex) e `rx_prosp_na_janela` (feriado nacional) no envio; o público tem um fuso só e o conjunto só usa públicos do fuso dele, conferido de novo no envio (`sql/036`) |
| 60 dias entre campanhas (3.1) | `outra_campanha_dias` ≥ 60 ao salvar; `prosp_abordados` conferido na busca e no envio (também no contato do público, `sql/036`) |
| Nunca diz ser pessoa (3.1) | prompt com a regra fixa e `rx_prosp_diz_ser_pessoa` na resposta (barrada → Jean) |
| Preços oficiais, sem desconto nem condição (regra fixa do prompt) | `rx_prosp_preco_fora` na resposta (barrada → Jean, `sql/041`, DEC-096); o texto da campanha não aceitam valor em reais (`rx_prosp_prompt_conferir`) |
| Base de pacientes fora (3.1) | nenhuma função `rx_prosp_*`/`rx_central_prosp*` nem nó dos 50 a 54 cita tabela de pacientes (`verificar.mjs`) |
| Clientes, quem pediu demonstração e órgãos públicos fora (3.1) | `rx_prosp_tel_excluido` (cadastro, com cada um dos números autorizados do `dono_whatsapp` e o telefone fixo no formato do lead de fixo desde o `sql/089`; pedidos de demonstração, mini teste) e `rx_prosp_orgao_publico` (lista fixa) |
| Só saúde (Política v18, DEC-133) | `rx_prosp_fora_da_saude` (lista fixa: salão, barbearia, manicure, estúdio de beleza, tatuagem…) na busca, nos contatos guardados e no envio |
| Prazos que apagam sozinhos (8) | `rx_prosp_limpar` na rotina do 53; sem a rotina em 48 horas, o disparo para |
| SAIR atendido sempre (3.1) | sem a rodada do 52 em 30 minutos, o disparo para |
| Telegram só com códigos (6) | avisos montados só com códigos e números; áudio, imagem e documento dizem só o tipo |

## Prazos

| Dado | Prazo | Quem apaga |
|---|---|---|
| Lead sem resposta | 90 dias do último envio | 53 |
| Lead que respondeu e não fechou | 180 dias da última mensagem (só enquanto a conversa continua; quem saiu ou cadastrou fica com os 30 dias, `sql/058`) | 53 |
| Lead que pediu para sair | 30 dias (o "não contatar" fica, só o resumo) | 53 |
| Lead que cadastrou | 30 dias depois do cadastro (o cadastro tem o prazo dele) | 53 |
| Texto das mensagens | junto com o lead; a linha sem texto e sem lead, 25 meses | 53 |
| Pedido do "Testar conversa" (`prosp_simulacoes`) | quando o 52 responde, ou 1 hora | 52 e 03 (`rx_central_limpar`) |
| Classificações, buscas, foto do dia, anotações | 25 meses | 53 |
| Disparos de regras | 12 meses | 53 |
| Pedidos ao 54, avisos enviados | 30 dias | 53 |
| Achado e nunca abordado (contato, mesmo dentro de um público) | 90 dias da primeira vez que foi encontrado (achar de novo não reinicia, DEC-088) | 53 |
| "Abordado" (para a regra de outra campanha e o SAIR depois do prazo) | 13 meses (só o resumo; até o `sql/058`, 400 dias) | 53 |
| "Não contatar" | permanente (só o resumo HMAC) | — |

Os prazos do lead e da conversa entram na Política v10 e no teste de balanceamento (DEC-072, DEC-076).

## Demonstrações por link (DEC-125)

Na Central › Demonstrações, o Jean cria um link por clínica (`rxsync.com.br/demo/clinica/#CODIGO`), manda
pelo WhatsApp dele e acompanha o uso. O site chama o workflow 43 ([site](site.md#43-demonstração-por-link)); a Central, o
04 (`rx_central` → `rx_central_demonstracoes`). Pode ser ligado a um lead da prospecção pelo código PX- (só o código; o
telefone do lead nunca vai para a demonstração). A página da aba: `rxsync` #68 (`central/fonte/09_demonstracoes.js`; lista, novo link, um link com o uso e a linha do tempo de cada visita).

```mermaid
flowchart LR
  C([Central › Demonstrações]) -->|dem_*| Q[04: rx_central<br/>nível e chaves]
  Q --> F[rx_central_demonstracoes]
  F --> D[(demonstracoes)]
  J([Jean]) -->|link no WhatsApp dele| M([Médico])
  M -->|abre| S[43: rx_demonstracao_site]
  S --> U[(visitas, eventos,<br/>escopo, envios)]
  S -->|clínica e DEM-N| TG[02 Vendas]
  U --> F
```

| Ação | Chave | Nível | O que faz |
|---|---|---|---|
| `dem_lista` | `tela_demonstracoes` | leitura | Links com a situação (nunca abriu, abriu, ativo hoje, desativado, vencido), busca por clínica, médico, cidade ou PX- e as contagens por filtro; 50 por página. Sem o código e a anotação. |
| `dem_link` | `tela_demonstracoes` | leitura | O link inteiro: endereço, mensagem do WhatsApp (a do Jean ou a pronta), anotação e o uso: tempo total, aparelhos por tipo, telas (vezes e segundos), toques, perguntas nos chats, escopo marcado, envios (30 últimos) e visitas (100 últimas, com os 6 primeiros caracteres do código do aparelho). |
| `dem_visita` | `tela_demonstracoes` | leitura | Os eventos de uma visita, em ordem. |
| `dem_criar` | `editar_demonstracoes` | 1 | Clínica, Dr./Dra., médico, especialidade e cor (obrigatórios); cidade, anotação, mensagem e PX- (opcionais); validade em dias (padrão 60, até 365). Devolve o endereço e a mensagem. |
| `dem_editar` | `editar_demonstracoes` | 2 | Muda o que vier (a validade em data, hoje ou depois); o registro guarda o antes e o depois. |
| `dem_desativar`, `dem_reativar` | `editar_demonstracoes` | 1 | Desativado: o link mostra "não está mais ativo". Vencido não reativa sem mudar a validade. |
| `dem_ver` | `editar_demonstracoes` | 1 | "Ver como o médico vê": o endereço com `&ver=` e um código de 15 minutos (guardado só o SHA-256); abre sem registrar nada e sem avisar. |
| `dem_apagar` | `editar_demonstracoes` | 3 (nome da clínica do link) | Apaga o link e todo o uso dele. |

Telas, chaves e prazos: [central](central.md) (chaves `tela_demonstracoes`, `editar_demonstracoes`, `demo_links` e
`demo_politica_v17`) e [site](site.md#43-demonstração-por-link). Teste de balanceamento:
[docs/lgpd/demonstracao-balanceamento.md](../lgpd/demonstracao-balanceamento.md) (aprovado no Merge do `sql/057`).

## Pontos de atenção

Só anotações. Saíram da lista: os nomes dos avisos e o `?ref=` (PR 3), os custos (PR 4), e neste PR o webhook para o 52
desligado, o relógio do 54 desativado, os avisos parados na fila e a origem por lead no Crescimento (DEC-084 e DEC-086),
e depois o sinal de vida só no banco (a página mostra desde o `rxsync` #48, DEC-087) e a página de antes dos Públicos
(a aba Públicos chegou no `rxsync` #49, DEC-088).

1. **Mesmo IP das clínicas** (DEC-071, risco aceito pelo Jean): se o WhatsApp desconfiar do IP por causa da prospecção,
   as clínicas podem sofrer junto.
2. **A chave geral da Evolution é a mesma que autentica o `/notificar`** (ponto 2 do mapa do sistema). O 54 é o único da
   prospecção que a usa; por isso os avisos da prospecção saem pela fila e pelo 54.
3. **Token da instância a confirmar.** O envio usa o token da própria instância. Com uma chave ligada, o relógio do 54
   testa o token antes (DEC-084); o primeiro envio confere de novo (DEC-081): se a Evolution recusar, o número pausa e nada sai por ele até o Jean
   decidir a alternativa (o 54 ganha "enviar" e "conferir número", DEC-071).
4. **"Banido" é provável, não certo.** O WhatsApp não avisa banimento; o 52 marca "banido" quando a conexão cai com o
   código 403 (a conferir no primeiro número real). Outras quedas aparecem como "desconectado".
5. **O 04 chama um serviço de fora na hora do toque** (QR e situação, pelo 54), diferente do Asaas (fila, DEC-064).
   O QR precisa ser na hora.
6. **O código do 54 no 04 é resolvido na publicação** (`nome:54 - …` → código real). Depois da primeira cópia diária,
   o arquivo do 04 passa a ter o código; o `verificar.mjs` aceita os dois.
7. **`rx_central` copiada de novo** (como no `sql/029`, no `sql/030`, no `sql/031` e no `sql/035`): a versão em uso é a do
   `sql/036` (as ações dos públicos). Um SQL futuro que mexer na `rx_central`, na `rx_central_prosp`, na
   `rx_central_prosp_motor` ou nas 17 `rx_prosp_*` copiadas no 036 precisa partir dele (lista no cabeçalho do 036). Exceção:
   a `rx_prosp_busca_proxima`, a `rx_central_prosp_publicos` e a `rx_central_prosp_motor` têm a versão em uso no `sql/055`
   (DEC-124). Desde o `sql/058` (DEC-132 e DEC-133), a versão em uso de 13 funções da prospecção é a dele (lista no
   cabeçalho do 058: recebida, IA, lote, envio, classificação, token, regras fixas, prompt, busca, situação do contato,
   números do público e limpeza).
8. **Formato dos eventos da Evolution e do SerpAPI a conferir no primeiro uso real.** O **Reduzir evento** do 52 lê os
    campos da Evolution v2 (`key.remoteJid`, `remoteJidAlt`/`senderPn` para o "@lid", `keyId` e `status` na entrega) e o
    50 lê `local_results` do SerpAPI (paginação por `start` de 20 em 20). Se algum nome vier diferente, o lead não casa
    (fica de fora, nada vaza) e o ajuste é no nó Code. A paginação para quando a página vem com menos de 20 (achado PJ-13
    da [auditoria de 01/11/2026](../auditorias/2026-11-01-pedidos-do-jean.md); a correção usa o
    `serpapi_pagination.next`, a conferir no primeiro uso real).
9. **Feriado municipal não conta.** `rx_prosp_dia_util` usa só os nacionais (o lead não tem o código IBGE da cidade).
10. **Só um anúncio ativo = sem comparação.** O vencedor (DEC-082) só aparece com dois ou mais anúncios ativos no conjunto.
11. **Revisão jurídica não feita** (DEC-083). A Política v10 e o teste de balanceamento foram publicados e assinados sem
    ela. Em 26/10/2026, o Jean decidiu seguir sem advogado: o ponto jurídico 17 e o legítimo interesse ficam decididos,
    com a RXSync mandando a primeira mensagem (DEC-163 e DEC-167), e a revisão de 27/10/2026 do balanceamento diz o que
    falta (escopo da saúde, risco com a Meta, começar com volume pequeno). Rever com um advogado no futuro. Nenhuma chave
    foi ligada; a assinatura da revisão de 18/10 (J-27) continua com o Jean.
12. **A barreira "diz ser pessoa" é por palavras.** Pega as formas comuns ("sou a Carla, da equipe", "não sou robô") e, na
    dúvida, barra (a conversa vai para o Jean); uma forma muito indireta pode passar. A regra fixa do prompt continua.
13. **Ligado sem chave, mas com a confirmação do SAIR.** Com as chaves desligadas, só a confirmação curta do SAIR sai pela
  Evolution, e só para quem já recebeu mensagem (DEC-073 e DEC-084). Sem disparo, ninguém está nessa situação.
14. **O 50 e o 51 rodam a cada 30 segundos e 2 minutos mesmo sem chave** (uma consulta curta ao banco cada vez, que devolve vazio;
  no 50, são 2.880 rodadas por dia, DEC-124).
  Na aba Executions do n8n elas não aparecem, porque os workflows da prospecção não guardam execuções.
15. **O fuso vem do estado no endereço do Maps.** Endereço sem estado entra (fica com o fuso do público); o Amazonas conta
  como -4 (a pontinha a -5 não é separada).
16. **A migração juntou os leads de cada conjunto no primeiro público dele.** Os que tinham sido aprovados à mão entram
  selecionados; os "para aprovar" entram tirados e precisam ser revistos na aba Públicos.

17. **Texto livre do prompt pode contradizer as regras fixas** (DEC-096). As regras ficam sempre no fim do prompt e as
    travas da resposta (diz ser pessoa, preço, links de fora, tamanho) continuam; o "Testar conversa" mostra o efeito antes. Desde o `sql/097` (DEC-211), o prompt
    é um por campanha (o prompt próprio do anúncio saiu).
18. **"Testar conversa" gasta tokens** (até 100 respostas por dia) e o custo não entra na tela Custos: fica só no
    registro da Central (`prosp_simulacao`).
19. **A trava de preço é por palavras** ("R$ …" e "… reais"). Valor escrito de outro jeito ("duzentos") passa; na
    dúvida, a resposta com um número em reais que não é preço oficial é barrada e vai para o Jean.
20. **"Sugerir melhorias" saiu** (DEC-211, `sql/095`): a chave `prosp_politica_sugestoes` nunca foi ligada. A Política v22
    (seção 3.1) ainda diz que a RXSync "pode pedir" a análise das conversas: a frase fica sem uso, não errada, e só sai numa
    versão nova da Política, se o Jean quiser.

20a. **O que saiu da tela e ficou no banco** (DEC-211): o teste A/B (o sorteio continua na `rx_prosp_lote` quando um
    conjunto antigo tem duas mensagens; a tela mostra as duas só para leitura), os relatórios detalhados, "Anotar", Custos
    (o preço da OpenAI fica em Métricas, no cartão "Custo de IA") e as regras próprias, desligadas pelo `sql/096` para nenhuma
    regra invisível pausar uma campanha. As ações continuam no servidor, e o assistente da Central ainda as alcança.
21. **A memória do alerta do 50 zera ao republicar** (DEC-124). A contagem do "Limitar alerta (banco)" fica na memória do
    workflow, porque o banco é o que está fora: se o n8n reiniciar ou o 50 for publicado de novo, sai, no pior caso, um
    alerta a mais. Falha de outro nó (um nó Code, o SerpAPI tem "continuar se falhar") continua indo direto ao 01, sem limite.
22. **O teto de créditos chega mais cedo no mês** (DEC-124). Com o 50 a cada 30 segundos, uma busca de 5 páginas termina em
    cerca de 2,5 minutos (antes, 25). O gasto do mês continua limitado pelos créditos do público e pelo teto geral; o
    limite de buscas por hora do plano do SerpAPI (até 120 chamadas por hora daqui) é a conferir na conta.

23. **Envio incerto para o lead** (DEC-132). Quando a Evolution não responde, o lead não recebe mais nada sozinho (nem
    follow-up): pode ter recebido a mensagem, e mandar de novo seria a segunda. O Jean confere no celular do número e
    segue a conversa por lá, se for o caso. É raro (o tempo de espera do envio é de 20 segundos).
24. **A lista "fora da saúde" é por palavras.** Pega os nomes e categorias comuns (salão, barbearia, manicure, estúdio de
    beleza, tatuagem, pet shop…); um negócio de nome neutro e categoria vaga pode passar. Estética e depilação ficam
    dentro (muitas são clínicas).

25. **A anotação de abertura do workflow 50 ainda fala em "créditos por busca e por mês da campanha"** (DEC-211): os dois
    saíram no `sql/095`, mas o 50 não mudou neste PR (a regra é a mesma: créditos do público e teto geral). Corrigir o texto
    da anotação na próxima vez que o 50 for editado.

Saíram da lista em 22/10/2026 (`sql/058`, DEC-132 e DEC-133): a auditoria "pente fino" de 19/10 (#157, M-01 a M-04, M-06
e M-08; #162, M-05, M-07, M-09 e M-10) e o escopo amplo (#149). Saiu em 23/10/2026 (`sql/061`, N-27): o "fora da saúde"
no filtro "Bloqueados" e no "pôr de volta" em lote dos públicos (o servidor agora os conhece).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-069](../decisoes.md#dec-069) · Área 50–59 "Marketing" e os workflows 50 a 54 da prospecção
- [DEC-070](../decisoes.md#dec-070) · Prospecção em Campanha › Conjunto › Anúncio, com versões imutáveis
- [DEC-071](../decisoes.md#dec-071) · Números de prospecção na mesma Evolution: só o 54 usa a chave geral; IP compartilhado (risco aceito)
- [DEC-072](../decisoes.md#dec-072) · Travas da prospecção; o disparo só liga com a Política v10 e o teste de balanceamento
- [DEC-073](../decisoes.md#dec-073) · "Não contatar" da prospecção: permanente, para todas as campanhas, só o resumo
- [DEC-074](../decisoes.md#dec-074) · Telefone do lead pelo número completo
- [DEC-075](../decisoes.md#dec-075) · IA de resposta da prospecção: modelo do 10, prompt do banco versionado, memória no banco
- [DEC-076](../decisoes.md#dec-076) · Medição da prospecção: o que cada mensagem guarda, funil e classificação sem telefone
- [DEC-077](../decisoes.md#dec-077) · SerpAPI: só o mínimo, nunca o resultado cru (risco dos Termos do Google aceito)
- [DEC-078](../decisoes.md#dec-078) · Marketing da Central: chaves desligadas e níveis (exceção à DEC-066)
- [DEC-080](../decisoes.md#dec-080) · Sub-workflow publicado (a parte do relógio do 54, substituída pela DEC-084)
- [DEC-079](../decisoes.md#dec-079) · Prospecção: exportar sem telefone; avisos só com códigos, na categoria vendas
- [DEC-081](../decisoes.md#dec-081) · Disparo: uma por número por rodada, sorteio do anúncio em partes iguais, token confirmado no envio
- [DEC-082](../decisoes.md#dec-082) · Medição: foto do dia, relatório com margem de erro, vencedor por teste e atribuição
- [DEC-083](../decisoes.md#dec-083) · Política v10 publicada e balanceamento assinado: cada promessa vira trava, escopo amplo, chaves liberadas, disparo desligado
- [DEC-084](../decisoes.md#dec-084) · Prospecção ligada: workflows 50 a 54 publicados e o relógio do 54 religado, com as chaves desligadas
- [DEC-086](../decisoes.md#dec-086) · Crescimento: as origens da prospecção numa linha só
- [DEC-087](../decisoes.md#dec-087) · Central: sinal de vida do 52 e do 53 e o disparo segurado
- [DEC-088](../decisoes.md#dec-088) · Públicos na prospecção: a busca e os contatos saem do conjunto, como no Meta Ads
- [DEC-096](../decisoes.md#dec-096) · Prompt da prospecção inteiro: ver, editar o texto da campanha, testar a conversa e trava de preço
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha (e a taxa de implantação na trava de preço)
- [DEC-098](../decisoes.md#dec-098) · Revisar conversas e "Sugerir melhorias" da prospecção, com a chave travada até o balanceamento assinado
- [DEC-124](../decisoes.md#dec-124) · Busca de leads a cada 30 segundos, uma rodada por vez e no máximo 1 alerta por hora com o banco fora
- [DEC-110](../decisoes.md#dec-110) · Prompt da prospecção com a implantação de R$ 999 e a regra do teste grátis
- [DEC-125](../decisoes.md#dec-125) · Demonstração por link: uma demonstração genérica com o nome da clínica, o uso registrado e o Telegram com a clínica
- [DEC-132](../decisoes.md#dec-132) · Prospecção: o SAIR que sempre vale, um envio por vez, a IA que não responde depois do SAIR e a classificação sem inventar
- [DEC-133](../decisoes.md#dec-133) · Prospecção só na saúde (sem salões)
- [DEC-147](../decisoes.md#dec-147) · Ficha da clínica: a pausa feita pelo painel e os envios das conversas; "fora da saúde" no filtro e no lote dos públicos
- [DEC-163](../decisoes.md#dec-163) · Prospecção: a RXSync manda a primeira mensagem, como foi construída; o Jean liga as chaves
- [DEC-167](../decisoes.md#dec-167) · Jurídico sem advogado: cada ponto pelo caminho mais cuidadoso que o código já cumpre
- [DEC-176](../decisoes.md#dec-176) · As instâncias `prospec-` nascem ignorando grupos (54) e o 52 descarta mensagem de grupo, status e canal no "Reduzir evento"
- [DEC-189](../decisoes.md#dec-189) · Busca de públicos: paginação pela SerpAPI, telefone fixo conferido no WhatsApp (até 15 por número por dia) e o modelo "Médicos"
- [DEC-211](../decisoes.md#dec-211) · A prospecção mais simples: sem o aprovar, os créditos da campanha e por busca, o "Sugerir melhorias" e a página Buscas
- [DEC-191](../decisoes.md#dec-191) · A Prospecção na Central: as abas na ordem do trabalho, "Para começar" com os interruptores, "Buscar de novo" no topo do público, "por que caiu" nas buscas, "Criar demonstração" no lead e "Ligar os links" em Demonstrações
