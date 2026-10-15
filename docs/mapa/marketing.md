# Marketing: prospecção ativa (workflows 50 a 54)

[← Mapa](README.md)

Prospecção ativa por campanhas, controlada pela Central: busca negócios no Google Maps (SerpAPI), aborda pelo WhatsApp
com números exclusivos de prospecção e uma IA responde e leva ao teste grátis. Decisões: DEC-069 a DEC-079.

- **Situação (15/10/2026):** chega em 4 PRs (DEC-069). **PR 1 (este):** banco (`sql/031`), workflow **54** e o caminho
  do 04 até ele. **PR 2:** o motor (workflows 50 a 53 e os tipos de aviso no 02). **PR 3:** a página da Central e o
  `contratar.html?ref=`. **PR 4:** Política v10, depois da revisão do texto pelo Jean.
- **Tudo começa desligado:** as chaves da Central (`tela_prospeccao`, `editar_prospeccao`, `editar_numeros_prospeccao`,
  `prosp_busca`, `prosp_ia`, `prosp_disparo`) e os workflows (`active: false`). O disparo só liga com a Política v10 e o
  teste de balanceamento (chaves só por SQL, DEC-072).
- **Regra de ouro:** o banco decide, o n8n executa. Travas, tetos, janelas e "não contatar" ficam em funções fixas do
  banco (`rx_prosp_*`); nenhum workflow lê uma tabela `prosp_*` inteira (o `verificar.mjs` confere).

| Nº | Workflow | Dispara | Banco | Serviços externos |
|---|---|---|---|---|
| 50 | Marketing - Busca de leads | PR 2 | `prosp_buscas`, `prosp_leads` | SerpAPI ("SerpAPI account") |
| 51 | Marketing - Disparo | PR 2 | `prosp_leads`, `prosp_mensagens` | Evolution (token da própria instância) |
| 52 | Marketing - Respostas e IA | PR 2 (webhooks `/prospeccao-whatsapp` e `/prospeccao-clique`) | `prosp_mensagens`, `prosp_leads`, `prosp_nao_contatar` | Evolution (token da instância), OpenAI |
| 53 | Marketing - Rotinas e medição | PR 2 | todas as `prosp_*` | OpenAI (classificação) |
| 54 | Marketing - Números de WhatsApp | sub-workflow do 04 (sem webhook), publicado; o relógio de 5 minutos está desativado (DEC-080) | `rx_prosp_numero_pedido_pegar`, `rx_prosp_numero_pedido_resultado`, `rx_prosp_numeros_vigiar`, `rx_prosp_numeros_estado`, `rx_prosp_tokens_testar`, `rx_prosp_tokens_resultado`, `rx_prosp_avisos_pegar`, `rx_prosp_avisos_enviados` | Evolution (chave geral, 6 ações fixas, só `prospec-`); 02 (avisos, categoria vendas) |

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
  T([A cada 5 minutos<br/>desativado, DEC-080]) -.-> W54
  W54 -->|situação; queda pausa conjuntos| F
  W54 -->|avisos com códigos| W02[02 Telegram<br/>vendas]
  EVO -. PR 2: webhook com segredo .-> W52[52 Respostas e IA]
```

| Origem | Destino | O que passa |
|---|---|---|
| Página | 04 | `{acao, dados}` como as outras ações da Central (sessão no cabeçalho). Ações `prosp_*` (lista fechada no Porteiro). |
| 04 | banco | `rx_central`: confere a sessão e o nível (DEC-066 e DEC-078) e chama a `rx_central_prosp`, que confere a chave de cada parte. Para números, cria um pedido na fila `prosp_numeros_pedidos` e devolve `pedido_numero`. |
| 04 | 54 | Nó **Chamar números (54)** (Executar workflow): só `{pedido_id}`. Ação, instância e segredo o 54 lê do banco. O arquivo do 04 guarda o 54 pelo nome (`nome:54 - …`) e a publicação troca pelo código real, criando o 54 antes (`n8n_api.mjs`). |
| 54 | banco | `rx_prosp_numero_pedido_pegar`: o pedido vale uma vez, por 2 minutos, e só para instância `prospec-…` que não esteja no `cadastro` de nenhuma clínica. Depois, `rx_prosp_numero_pedido_resultado` grava o resultado **sem o QR**; o token da instância (só ao criar) vai para `prosp_numeros_segredos`; o segredo do webhook vira resumo SHA-256 e sai do pedido. |
| 54 | Evolution | Chave geral ("Evolution API"). Só: `POST /instance/create` (já com o webhook e o segredo), `GET /instance/connect/{instância}` (QR), `GET /instance/connectionState/{instância}`, `DELETE /instance/logout/{instância}`, `DELETE /instance/delete/{instância}`, `POST /webhook/set/{instância}`. Nunca lista instâncias. O nó **Conferir pedido** confere o prefixo e a lista de 6 ações de novo. |
| 54 | 04 → página | `{ok, situacao, qr}`. O QR (imagem PNG) só segue para a resposta da página; não vai para o banco, o registro nem o Telegram. O 04 e o 54 não guardam execuções. |
| 54 (vigia) | Evolution e banco | A cada 5 minutos: situação de cada `prospec-` (`connectionState`); queda pausa sozinha os conjuntos que usam o número e põe o aviso na fila (`rx_prosp_numero_mudar`, regra fixa "número caiu"). Primeira conexão começa o aquecimento. |
| 54 (token) | Evolution e banco | Lê a situação com o **token da própria instância** (sem a chave geral), uma vez por número, para saber se a Evolution instalada aceita o token no envio (PR 2). O resultado aparece na Central e vira aviso. |
| 54 (avisos) | 02 | Fila `prosp_avisos` (só códigos), categoria **vendas** (DEC-079). Até 5 tentativas. |

## Banco (`sql/031`)

| Tabela | Quem grava | Quem lê | Prazo |
|---|---|---|---|
| `prosp_numeros` | Central (criar, teto, ligar), 54 (situação, token testado) | Central, 54, motor (PR 2) | enquanto existir |
| `prosp_numeros_segredos` | 54 (token ao criar; resumo do segredo) | motor (PR 2: envio e conferência do webhook) | apagado junto com o número |
| `prosp_numeros_pedidos` | Central | 54 | 12 meses (limpeza no PR 2) |
| `prosp_campanhas`, `prosp_conjuntos`, `prosp_anuncios` | Central | Central, motor | enquanto existir |
| `prosp_versoes`, `prosp_prompts` | Central (salvar, duplicar) | Central, motor | imutáveis (gatilho); saem só com a camada |
| `prosp_buscas`, `prosp_leads`, `prosp_mensagens`, `prosp_classificacoes`, `prosp_indicadores_dia` | motor (PR 2) | Central | ver a seção "Prazos" |
| `prosp_nao_contatar` | motor (PR 2), Central | motor | permanente (só o resumo) |
| `prosp_regras` (4 fixas já gravadas), `prosp_regras_disparos` | Central; 54 (número caiu); motor | Central, motor | regras enquanto existirem; disparos 12 meses |
| `prosp_anotacoes`, `prosp_custos`, `prosp_relatorios` | Central | Central | anotações 25 meses |
| `prosp_avisos` | banco (funções da prospecção) | 54 | (limpeza no PR 2) |

Travas num lugar só: `rx_prosp_travas()` (40 por dia por número, aquecimento 10/20/30, 10 por hora, janela 8h–18h de
segunda a sexta, pausa de 2 minutos, lote 3, 2 follow-ups, 3 mensagens por lead com 2 dias úteis entre elas, 60 dias
entre campanhas, 6 páginas por busca, mensagem até 600 letras, IA nunca entre 21h e 7h e até 15 mensagens, "pare" de
regra até 8%). `rx_prosp_validar` confere cada configuração e faz a **revisão automática** dos anúncios (sem "SAIR",
longo demais, campo que não existe, link fora do `rxsync.com.br`, palavra proibida, sem "assistente virtual" ou sem a
marca = recusado).

## Central (ações; a página chega no PR 3)

Todas pela `rx_central`. Chaves: telas → `tela_prospeccao`; números → `editar_numeros_prospeccao`; o resto →
`editar_prospeccao`. Sem a chave: `{ok: false, desligada: true, chave}`.

| Ação | Nível | O que faz |
|---|---|---|
| `prosp_inicio`, `prosp_objeto`, `prosp_historico`, `prosp_numeros`, `prosp_regras` | — (leitura) | Gerenciador (campanhas › conjuntos › anúncios, números, chaves, contagem do "não contatar", travas), uma camada com a configuração e as versões, o antes/depois de uma versão, os números (situação, aquecimento, teto de hoje, token testado, conjuntos que usam), as regras. Nunca token, segredo, telefone ou instância de clínica. |
| `prosp_campanha_salvar`, `prosp_conjunto_salvar`, `prosp_anuncio_salvar` | 1; 2 se a camada está ativa; 3 para trocar o número de um conjunto (nome do conjunto) | Confere (`rx_prosp_validar`) e cria ou grava a versão N+1. |
| `prosp_duplicar` | 1 | Cópia em rascunho (a campanha leva conjuntos e anúncios). |
| `prosp_ligar` | desligar/pausar = 1 (um toque); ligar campanha = 3 (nome); ligar conjunto, anúncio ou número = 2 | Situação de uma camada ou `ligado` do número (só número conectado). |
| `prosp_encerrar` | 3 (nome) | Encerra (não volta; a campanha leva tudo junto). |
| `prosp_apagar_rascunho` | 2 | Só rascunho sem nada ligado nem leads. |
| `prosp_numero_criar` | 2 | Cria `prospec-NN` (pula nome usado por clínica) e o pedido "criar"; o 54 devolve o QR. No máximo 5 números. |
| `prosp_numero_qr`, `prosp_numero_desconectar`, `prosp_numero_webhook`, `prosp_numero_teto` | 2 | QR de novo, desconectar (e pausar), reconfigurar o webhook (segredo novo), teto próprio (1 a 40). |
| `prosp_numero_situacao` | 1 | Pergunta a situação agora. |
| `prosp_numero_apagar` | 3 (nome da instância) | Apaga a instância; os conjuntos ficam pausados. |
| `prosp_regra_salvar`, `prosp_regra_ligar` | 1; desligar uma regra sua = 2 | Regras suas (as fixas não mudam nem desligam). |
| `prosp_anotar`, `prosp_custos_salvar`, `prosp_relatorio_salvar` | 1 | Linha do tempo, custos e colunas salvas. |
| `ligar_chave` (`prosp_busca`, `prosp_ia`, `prosp_disparo`) | desligar = um toque; ligar busca e IA = 2; ligar o disparo = 3 ("Disparo de prospecção") | O disparo é recusado sem `prosp_politica_v10` e `prosp_balanceamento` (só por SQL). |
| `prosp_leads`, `prosp_lead`, `prosp_relatorio`, `prosp_buscas`, `prosp_buscar_agora`, `prosp_lead_aprovar`, `prosp_leads_aprovar_todos`, `prosp_lead_marcar`, `prosp_lead_nao_contatar`, `prosp_lead_assumir`, `prosp_lead_devolver`, `prosp_exportar` | conforme `rx_central_niveis` | Já no Porteiro; respondem "chega com o motor" até o PR 2. |

## Prazos

| Dado | Prazo | Quem apaga |
|---|---|---|
| Lead sem resposta | 90 dias do último envio | 53 (PR 2) |
| Lead que respondeu e não fechou | 180 dias da última mensagem | 53 (PR 2) |
| Lead que cadastrou | 30 dias depois do cadastro (o cadastro tem o prazo dele) | 53 (PR 2) |
| Texto das mensagens | junto com o lead; a linha sem texto e sem lead, 25 meses | 53 (PR 2) |
| Classificações, buscas, foto do dia, anotações | 25 meses | 53 (PR 2) |
| Pedidos ao 54, disparos de regras | 12 meses | 53 (PR 2) |
| "Não contatar" | permanente (só o resumo HMAC) | — |

Os prazos do lead e da conversa entram na Política v10 e no teste de balanceamento (DEC-072, DEC-076).

## Pontos de atenção

Só anotações; nada foi corrigido.

1. **Mesmo IP das clínicas** (DEC-071, risco aceito pelo Jean): se o WhatsApp desconfiar do IP por causa da prospecção,
   as clínicas podem sofrer junto.
2. **A chave geral da Evolution é a mesma que autentica o `/notificar`** (ponto 2 do mapa do sistema). O 54 é o único da
   prospecção que a usa; por isso os avisos da prospecção saem pela fila e pelo 54.
3. **Token da instância a confirmar.** O envio do PR 2 usa o token da própria instância. A versão instalada da Evolution
   só é conferida quando o primeiro número conectar (o 54 testa e avisa). Se recusar, a alternativa é o 54 ganhar
   "enviar" e "conferir número" (decisão do Jean, 15/10/2026).
4. **"Banido" é provável, não certo.** O WhatsApp não avisa banimento; a situação "banido" vem do evento de conexão com
   o código de sessão encerrada (PR 2). No PR 1, uma queda aparece como "desconectado".
5. **O webhook de cada número aponta para o 52, que só chega no PR 2.** Até lá, a Evolution tenta entregar e não acha o
   endereço (nada se perde de importante: ninguém recebeu mensagem da prospecção ainda).
6. **Os avisos da prospecção aparecem como "outro" na Central › Avisos** até o PR 2 pôr os tipos novos no 02.
7. **O 04 chama um serviço de fora na hora do toque** (QR e situação, pelo 54), diferente do Asaas (fila, DEC-064).
   O QR precisa ser na hora.
8. **O código do 54 no 04 é resolvido na publicação** (`nome:54 - …` → código real). Depois da primeira cópia diária,
   o arquivo do 04 passa a ter o código; o `verificar.mjs` aceita os dois.
9. **O 54 fica publicado, com o relógio desativado (DEC-080).** O n8n só deixa o 04 chamar um sub-workflow publicado: no
   Merge do #120, o 04 ficou desligado (Central fora do ar) até o Jean publicar o 54 e o 04 à mão. Agora o 54 fica
   publicado e só roda quando o 04 chama (QR e situação pela Central). A vigia de 5 minutos, o teste do token e os avisos
   só rodam quando um PR próprio reativar o nó "A cada 5 minutos" (o `verificar.mjs` recusa o relógio ativo até lá).
   Enquanto isso, um número conectado pelo QR só muda de situação quando a Central pede a situação.
10. **`rx_central` copiada de novo** (como no `sql/029` e no `sql/030`): o `sql/031` traz a função inteira do `sql/030`
    com as duas mudanças da prospecção. Um SQL futuro que mexer na `rx_central` precisa partir desta versão.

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
- [DEC-078](../decisoes.md#dec-078) · Central › Marketing: chaves desligadas e níveis (exceção à DEC-066)
- [DEC-080](../decisoes.md#dec-080) · Sub-workflow publicado; o 54 com o relógio desativado
- [DEC-079](../decisoes.md#dec-079) · Prospecção: exportar sem telefone; avisos só com códigos, na categoria vendas
