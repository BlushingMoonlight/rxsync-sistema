# Mapa da RXSync

O mapa de tudo o que acontece na RXSync: os workflows do n8n, o banco, o site e o painel, as jornadas de ponta a ponta
e os planos. Serve para planejar coisas novas e achar bugs.

- **Escopo:** só a RXSync, ou seja, este repositório (`rxsync-sistema`) e o site (`rxsync`). O que existe só por causa de
  um projeto Enterprise aparece apenas pelo nome, em "Pontos de atenção".
- **Base:** `main` de 14/10/2026 (merge do PR #62 no `rxsync-sistema` e do PR #38 no `rxsync`), mantida em dia PR a PR (DEC-008); números conferidos em 22/10/2026.
- **Só documentação:** o mapa descreve o código; ele não muda nada. Quando o código e o mapa discordarem, vale o código.
- **Diagramas:** o GitHub desenha sozinho. No iPad, toque no diagrama para abrir em tela cheia e aproximar com dois dedos.

## Visão geral

```mermaid
flowchart TB
  PAC([Paciente no WhatsApp]) --> EVO[Evolution API<br/>WhatsApp da clínica]
  EVO <--> CW[Chatwoot<br/>conversas]
  CW -->|mensagem nova| N8N{{n8n<br/>34 workflows}}
  N8N -->|resposta e avisos| CW
  SITE[Site e painel<br/>GitHub Pages] -->|webhooks| N8N
  N8N <--> PG[(Postgres<br/>109 tabelas)]
  N8N --> IA[OpenAI]
  N8N --> MAIL[Resend<br/>e-mail]
  N8N <--> ASA[Asaas<br/>cobrança]
  N8N <--> RES[Reservio<br/>agenda externa]
  N8N --> TG[Telegram<br/>avisos à equipe RXSync]
  CEN[Central RXSync<br/>painel do administrador] -->|webhook /central| N8N
  N8N -->|só instâncias prospec-<br/>workflow 54| EVO
  GH[GitHub Actions] -->|publica SQL e workflows| N8N
  N8N <-->|API e avisos de eventos| ENT[Sistema da clínica<br/>plano Enterprise]
```

| Origem | Destino | O que passa |
|---|---|---|
| Paciente | Evolution API | Mensagens de WhatsApp para o número da clínica (texto, áudio, foto, PDF). |
| Evolution API | Chatwoot | Cada número conectado vira uma caixa de entrada (inbox) no Chatwoot. As mensagens vão e voltam pelas duas. |
| Chatwoot | n8n | Mensagem nova do paciente chega ao workflow 10 (`/webhook/chatwoot`). |
| n8n | Chatwoot | Respostas da assistente, lembretes, ofertas de vaga, pesquisas, avisos de relacionamento, recados do dono e notas internas para a equipe. |
| n8n | Evolution API | Avisos diretos pelo WhatsApp da clínica (urgência, resumo do dia, avisos da agenda externa), criação e conexão do WhatsApp (QR) e exclusão da instância. |
| Site e painel | n8n | Contratação, teste grátis, onboarding, conexão do WhatsApp, painel de autoedição, assistente de gestão, integração de agenda, mini teste e formulário. |
| n8n | Postgres | Toda a informação: cadastro das clínicas, agenda, pacientes, uso de mensagens, filas e registros. |
| n8n | OpenAI | Respostas da assistente e do assistente de gestão, transcrição de áudio, leitura de fotos e PDFs e o mini teste do site. |
| n8n | Resend | E-mails para a clínica (comprovante, links, avisos de teste e de cobrança). O Resend também avisa o n8n quando chega e-mail para a RXSync. |
| n8n | Asaas | Cria cliente, assinatura e taxa; consulta, muda e cancela cobranças. O Asaas avisa o n8n quando um pagamento é confirmado ou atrasa. |
| n8n | Reservio | A cada 2 minutos lê e grava consultas na agenda externa da clínica. |
| n8n | Telegram | Avisos internos da RXSync, separados por bot (vendas, clientes, financeiro, alertas, suporte, painel, sistema) e falhas de workflow. |
| GitHub Actions | n8n | Na `main`, publica os SQL novos e os workflows alterados. Todo dia às 6h copia os workflows do n8n de volta para a pasta `n8n/`. |
| Sistema da clínica Enterprise | n8n | Usa a API (`/webhook/api`) para ler e mudar agenda e configurações e pedir mensagens. Recebe da RXSync os avisos de eventos, assinados. |

**Endereço do n8n:** `https://rxsync-n8n-e38038-187-127-49-110.sslip.io`, em definitivo (DEC-052). Os webhooks ficam em `/webhook/...`. O nome
`n8n.rxsync.com.br` é de um n8n antigo e não pode ser usado. Além do site e do GitHub, guardam esse endereço fora do
repositório: o Chatwoot, o Asaas, o Resend, o segredo `N8N_URL` das Actions e o sistema do cliente Enterprise. Lista:
[inventário](../inventario.md#quem-chama-o-n8n-de-fora).

## Repositórios

Como os repositórios se ligam e como cada um vai para o ar. Detalhes (acessos, segredos, onde fica cada servidor) no
[inventário](../inventario.md).

```mermaid
flowchart LR
  JEAN([Jean, pelo iPad]) -->|revisa e faz o Merge| SIS
  JEAN -->|revisa e faz o Merge| SITE
  CC[Claude Code] -->|abre PR| SIS
  CC -->|abre PR| SITE
  subgraph SIS[rxsync-sistema · privado]
    WF[n8n/ · sql/ · docs/ · Issues]
  end
  subgraph SITE[rxsync · público]
    PG[páginas · termos/ · demo/]
  end
  SIS -->|Action Publicar: SQL pelo workflow 00| BD[(Postgres)]
  SIS -->|Action Publicar: workflows| N8N{{n8n}}
  N8N -->|Action Cópia diária, 6h| SIS
  SITE -->|GitHub Pages| WEB[rxsync.com.br]
  WEB -->|webhooks| N8N
  ENT[rxsync-enterprise-evoluir · privado] -.->|a pasta demo/ do site é dele| SITE
```

- **`rxsync-sistema`:** um Merge que muda `n8n/` ou `sql/` publica sozinho (Action "Publicar no banco e no n8n").
  Documentos (`docs/`, `.github/`) não publicam nada.
- **`rxsync`:** um Merge atualiza o site em 1 ou 2 minutos (GitHub Pages).
- **`rxsync-enterprise-evoluir`:** projeto Enterprise; os arquivos dele ficam fora deste mapa.
- **`avxautomacao`:** site de outra empresa (AVX), no mesmo padrão do `rxsync` desde a DEC-128. Só o formulário de
  contato passa por aqui (workflow 41, categoria `avx` do 02, sem banco nem Central; ver [site](site.md)).

## Índice

| Página | O que tem | Situação |
|---|---|---|
| [Funcionalidades](funcionalidades.md) | O catálogo de tudo o que a plataforma faz, por ambiente (site, contratação, painel, atendimento, assistente de gestão, Central, backend, Enterprise e integrações), as 49 ligações entre os ambientes e o que está fora de ordem (DEC-130). | pronto |
| [Pacotes](pacotes.md) | O SaaS dividido em 19 pacotes de ponta a ponta para o pente fino: o que cada um faz, quem usa, o peso, as peças (cada workflow, tabela, página e tela com um dono só), as fronteiras, os testes e a ordem do pente fino. | pronto |
| [Camadas](camadas.md) | Tudo o que forma a RXSync separado por onde mora (n8n, banco, interface, textos, GitHub, serviços de fora, documentos), com os totais, o pacote de cada peça e o que tem teste; os prompts do pente fino de cada camada estão em [`docs/pente-fino/`](../pente-fino/LEIA-ME.md). | pronto |
| [Banco](banco.md) | As tabelas e as funções do Postgres, quem lê e quem grava cada uma, as ligações entre elas e os prazos de guarda. | pronto |
| [Sistema](sistema.md) | Workflows 00 a 05: publicação do SQL, alertas de falha, avisos no Telegram e limpeza diária. | pronto |
| [Central](central.md) | Central RXSync (workflows 04, 05 e 06): entrada com dois fatores, telas, ações, a IA da Central, níveis de confirmação, chaves de ligar e desligar, tipos de aviso e prazos. | pronto |
| [Central: sistema de design](central-design.md) | Seções, navegação, tokens, componentes, interação e acessibilidade da Central redesenhada (DEC-068). | no ar; as telas que entraram depois (Métricas, o assistente ao lado, Demonstrações, Acessos recentes) e o visual claro (entrega 5, DEC-156) estão na página |
| [Atendimento](atendimento.md) | Workflows 10 a 14: a assistente no WhatsApp, lembretes, fila de espera, pesquisa, agenda externa, assistente do dono e relacionamento. | pronto |
| [Clientes](clientes.md) | Workflows 20 a 29: cadastro, onboarding, conexão e go-live, painel, teste grátis, API, avisos de eventos, envio de mensagens e a entrada do painel. | pronto |
| [Financeiro](financeiro.md) | Workflows 30 e 31: cobrança no Asaas e gestão diária dos assinantes. Workflow 32: o Asaas da clínica (pagamento das consultas). | pronto |
| [Site](site.md) | As páginas públicas do site, o que cada uma chama, e os workflows 40 a 42. | pronto |
| [Demonstração: matriz de dados](demonstracao-dados.md) | Cada informação da demonstração por link: quem registra, onde aparece, quando, por quê e o que acontece do outro lado (app ↔ central). | pronto |
| [Marketing](marketing.md) | Prospecção ativa (workflows 50 a 54): números de WhatsApp na Central, Campanha › Conjunto › Anúncio, busca, disparo com sorteio do anúncio, respostas e IA, medição, travas, ações e níveis, prazos. | Workflows 50 a 54 ligados (DEC-084), chaves da busca, da IA e do disparo desligadas; Política v10 publicada e travas no banco (`sql/034` e `sql/035`) |
| [Painel](painel.md) | Cada tela e cada ação do painel de autoedição e o endpoint que ela chama. | pronto |
| [Jornadas](jornadas.md) | As jornadas de ponta a ponta: do paciente à resposta, agenda, lembretes, contratação, cobrança, aceite, pacientes, assistentes. | pronto |
| [Planos](planos.md) | O que cada plano libera e onde o código confere isso. | pronto |
| [Painel novo](painel-novo.md) | O rebranding do front (DEC-156): o mapa do produto, o dicionário de nomes, os caminhos que o servidor cita, os e-mails, as jornadas de quem usa, as 120 ações do painel no lugar novo, o manual de montagem, os estados, os 8 moldes, as regras de design (P1, P2, P12), o contrato de dados por tela e as medidas de hoje. O plano inteiro, com o andamento, está em [`docs/front/plano.md`](../front/plano.md). | entrega 1 (documento); o painel novo sai na entrega 2 |

## Números (25/10/2026)

| O quê | Quantos | Observação |
|---|---|---|
| Workflows no n8n | 34 | 33 da RXSync (00 a 06, 10 a 14, 20 a 29, 30 a 32, 40, 41, 43 e 50 a 54) e 1 que existe só por um projeto Enterprise (o 42; ver Pontos de atenção). |
| Tabelas no Postgres | 109 | 104 da RXSync (lista no `CLAUDE.md` e no [banco](banco.md), seção 8) e 5 temporárias de um projeto Enterprise (`demo_*`). |
| Funções no Postgres | 405 | Contadas no banco-modelo dos cenários com o `sql/062` (fora as 22 do `pgcrypto`); algumas estão sem uso e marcadas assim no [banco](banco.md) (`rx_planilha_*`, Face ID da Central). Lista das principais no [banco](banco.md), seção 9. |
| Páginas do site | 18 | 10 páginas (`index`, `contratar`, `teste`, `onboarding`, `conectar`, `autoedicao` (passagem para o painel), `painel/` (o painel da clínica, DEC-156), `conta-excluir`, `central/` (Central RXSync) e `privacidade`), a página `404.html` e as 7 versões de `termos/` (v1 a v7; a v7 vale desde 24/10/2026, DEC-150). Mais a pasta `demo/`: a demonstração por link (`demo/clinica/`, DEC-125) e a de um projeto Enterprise. Todas no visual do Âncora desde as entregas 2 a 4 do novo front (DEC-156); a Central e a demonstração entram na entrega 5. |
| Serviços externos | 13 | Evolution API, Chatwoot, OpenAI, Resend, Asaas (RXSync e o das clínicas), Reservio, Telegram, GitHub, Google Analytics, BrasilAPI, SerpAPI, sslip.io (nome do n8n) e Hostinger (servidores). Detalhe em [funcionalidades](funcionalidades.md#9-integrações-externas). |

## Pontos de atenção

Auditorias e o cruzamento com as Issues: [`docs/auditorias/`](../auditorias/LEIA-ME.md) (DEC-118). A de 19/10/2026 está nas #154 a #162.

Só anotações; nada foi corrigido.

1. **Itens que existem só por um projeto Enterprise** (não detalhados no mapa): o workflow **42 - Site - Datalog da demo**;
   as tabelas `demo_config`, `demo_dispositivos`, `demo_escopo`, `demo_eventos` e `demo_respostas`; as funções
   `demo_gravar_eventos`, `demo_salvar`, `demo_ler`, `demo_texto`, `demo_codigo` e `demo_usuario` (`sql/025`); e as
   páginas da pasta `demo/` do site. O próprio `sql/025` diz que são temporários e como removê-los.
2. **Plano Enterprise da RXSync × projeto Enterprise.** Os workflows 26, 27 e 28 (API, avisos de eventos e envio de
   mensagens) e as tabelas `api_*`, `avisos_*` e `clinica_ultimo_envio` são do **plano** Enterprise da RXSync (Projeto 1,
   itens 31 a 36) e estão mapeados por completo. Hoje, segundo o `docs/api.md`, o único sistema que usa essa API é o
   painel de um projeto Enterprise.
3. **O Asaas ainda está no sandbox.** O endereço `api-sandbox.asaas.com` está fixo em 6 nós (24 "Achar pelo token", 25 "Classificar", 30 "Quem cobrar" e "Entender evento", 31 "Config" e "Montar pedido (Asaas)"; #66)
   e a credencial se chama "Asaas Sandbox". A lista do que trocar está na nota "Sair do sandbox" do workflow 30.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-008](../decisoes.md#dec-008) · Todo PR que muda um fluxo atualiza o mapa
- [DEC-029](../decisoes.md#dec-029) · API oficial da Meta: decisão adiada
- [DEC-044](../decisoes.md#dec-044) · Domínio próprio do n8n depois do Projeto 1 (substituída por DEC-052)
- [DEC-052](../decisoes.md#dec-052) · n8n fica no sslip.io
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos
- [DEC-069](../decisoes.md#dec-069) · Área 50–59 "Marketing" e os workflows 50 a 54 da prospecção
- [DEC-118](../decisoes.md#dec-118) · Auditorias em `docs/auditorias/`, Issues por grupo e cruzamento depois de cada pacote
- [DEC-130](../decisoes.md#dec-130) · Catálogo de funcionalidades no mapa, atualizado em todo PR
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor
- [DEC-162](../decisoes.md#dec-162) · API oficial do WhatsApp: não (a DEC-029 fica)
