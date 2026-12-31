# Mapa da RXSync

O mapa de tudo o que acontece na RXSync: os workflows do n8n, o banco, o site e o painel, as jornadas de ponta a ponta
e os planos. Serve para planejar coisas novas e achar bugs.

- **Escopo:** só a RXSync, ou seja, este repositório (`rxsync-sistema`) e o site (`rxsync-website`). O que existe só por causa de
  um projeto Enterprise aparece apenas pelo nome, em "Pontos de atenção".
- **Base:** `main` de 14/10/2026 (merge do PR #62 no `rxsync-sistema` e do PR #38 no `rxsync`), mantida em dia PR a PR (DEC-008); os números são gerados por script (seção [Números](#números)).
- **Só documentação:** o mapa descreve o código; ele não muda nada. Quando o código e o mapa discordarem, vale o código.
- **Diagramas:** o GitHub desenha sozinho. No iPad, toque no diagrama para abrir em tela cheia e aproximar com dois dedos.

## Visão geral

```mermaid
flowchart TB
  PAC([Paciente no WhatsApp]) --> EVO[Evolution API<br/>WhatsApp da clínica]
  EVO <--> CW[Chatwoot<br/>conversas]
  CW -->|mensagem nova| N8N{{n8n<br/>workflows}}
  N8N -->|resposta e avisos| CW
  SITE[Site e painel<br/>GitHub Pages] -->|webhooks| N8N
  N8N <--> PG[(Postgres<br/>banco rxsync)]
  N8N --> IA[Claude<br/>OpenAI de reserva]
  N8N --> MAIL[Resend<br/>e-mail]
  N8N <--> ASA[Asaas<br/>cobrança]
  N8N <--> RES[Reservio<br/>agenda externa]
  CEN[Central RXSync<br/>painel do administrador] -->|webhook /central| N8N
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
| Site e painel | n8n | Contratação, teste grátis, onboarding, conexão do WhatsApp, painel da clínica, assistente de gestão, integração de agenda, mini teste e formulário. |
| n8n | Postgres | Toda a informação: cadastro das clínicas, agenda, pacientes, uso de mensagens, filas e registros. |
| n8n | Claude (Anthropic) | Respostas da assistente, do assistente de gestão e do assistente da Central, pelo 08 e pelo 09 (DEC-321). |
| n8n | OpenAI | A reserva do Claude; a transcrição de áudio, a leitura de fotos e PDFs e o mini teste do site. |
| n8n | Resend | E-mails para a clínica (comprovante, links, avisos de teste e de cobrança). O Resend também avisa o n8n quando chega e-mail para a RXSync. |
| n8n | Asaas | Cria cliente, assinatura e taxa; consulta, muda e cancela cobranças. O Asaas avisa o n8n quando um pagamento é confirmado ou atrasa. |
| n8n | Reservio | A cada 2 minutos lê e grava consultas na agenda externa da clínica. |
| n8n | Central RXSync | Avisos internos da RXSync na Central › Avisos (vendas, clientes, financeiro, alertas, suporte, painel, sistema e entradas), e só o que precisa do Jean sai dela, pela Maria, pelo aparelho ou por e-mail (DEC-520). |
| GitHub Actions | n8n | Na `main`, publica os SQL novos e os workflows alterados. Todo dia às 6h copia os workflows do n8n de volta para a pasta `n8n/`. |
| Sistema da clínica Enterprise | n8n | Usa a API (`/webhook/api`) para ler e mudar agenda e configurações e pedir mensagens. Recebe da RXSync os avisos de eventos, assinados. |

**Endereço do n8n:** `https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io` (o endereço automático do modelo "n8n with Postgres", desde a Fase 4, DEC-233; o anterior não pode ser usado). Os webhooks ficam em `/webhook/...`. O nome
`n8n.rxsync.com.br` é de um n8n antigo e não pode ser usado. Além do site e do GitHub, guardam esse endereço fora do
repositório: o Chatwoot, o Asaas, o Resend, o segredo `N8N_URL` das Actions e o sistema do cliente Enterprise. Lista:
[inventário](../inventario.md#quem-chama-o-n8n-de-fora).

## Repositórios

Como os repositórios se ligam e como cada um vai para o ar. Detalhes (acessos, segredos, onde fica cada servidor) no
[inventário](../inventario.md).

```mermaid
flowchart LR
  ORQ([Orquestrador]) -->|confere e faz o Merge, CI verde| SIS
  ORQ -->|confere e faz o Merge, CI verde| SITE
  JEAN([Jean, pelo iPad]) -.->|ok antes, só em PR que apaga dado em produção| ORQ
  CC[Claude Code] -->|abre PR| SIS
  CC -->|abre PR| SITE
  subgraph SIS[rxsync-sistema · público]
    WF[n8n/ · sql/ · docs/ · Issues]
  end
  subgraph SITE[rxsync-website · público]
    PG[páginas · termos/ · guias/]
  end
  SIS -->|Action Publicar: SQL pelo workflow 00| BD[(Postgres)]
  SIS -->|Action Publicar: workflows| N8N{{n8n}}
  N8N -->|Action Cópia diária, 6h| SIS
  SITE -->|GitHub Pages| WEB[rxsync.com.br]
  WEB -->|webhooks| N8N
```

- **`rxsync-sistema`:** um Merge que muda `n8n/` ou `sql/` publica sozinho (Action "Publicar no banco e no n8n").
  Documentos (`docs/`, `.github/`) não publicam nada.
- **`rxsync-website`:** um Merge atualiza o site em 1 ou 2 minutos (GitHub Pages).
- **`avxautomacao`:** site de outra marca (AVX). O formulário vai direto à Maria (ADR 0014); pela RXSync passa só o
  aviso de que chegou e-mail (ADR 0026, item 9).

## Índice

| Página | O que tem | Situação |
|---|---|---|
| [Funcionalidades](funcionalidades.md) | O catálogo de tudo o que a plataforma faz, por ambiente (site, contratação, painel, atendimento, assistente de gestão, Central, backend, Enterprise e integrações), as 48 ligações entre os ambientes (a C-49, do workflow 42, saiu na DEC-221) e o que está fora de ordem (DEC-130). | pronto |
| [Pacotes](pacotes.md) | O SaaS dividido em 19 pacotes de ponta a ponta para o pente fino: o que cada um faz, quem usa, o peso, as peças (cada workflow, tabela, página e tela com um dono só), as fronteiras, os testes e a ordem do pente fino. | pronto |
| [Camadas](camadas.md) | Tudo o que forma a RXSync separado por onde mora (n8n, banco, interface, textos, GitHub, serviços de fora, documentos), com os totais, o pacote de cada peça e o que tem teste; os prompts do pente fino de cada camada, concluído em 18/11/2026, estão no histórico do repositório anterior, em `docs/pente-fino/`. | pronto |
| [Banco](banco.md) | As tabelas e as funções do Postgres, quem lê e quem grava cada uma, as ligações entre elas e os prazos de guarda. | pronto |
| [Sistema](sistema.md) | Workflows 00 a 09: publicação do SQL, alertas de falha, avisos internos (Central › Avisos), limpeza diária, a leitura do orquestrador e a IA (o Claude e a reserva). | pronto |
| [Central](central.md) | Central RXSync (workflows 04, 05 e 06): entrada com dois fatores, telas, ações, a IA da Central, níveis de confirmação, chaves de ligar e desligar, tipos de aviso e prazos. | pronto |
| [Central: sistema de design](central-design.md) | Seções, navegação, tokens, componentes, interação e acessibilidade da Central redesenhada (DEC-068). | no ar; as telas que entraram depois (Métricas, o assistente ao lado, Acessos recentes) e o visual claro (entrega 5, DEC-156) estão na página |
| [Atendimento](atendimento.md) | Workflows 10 a 14: a assistente no WhatsApp, lembretes, fila de espera, pesquisa, agenda externa, assistente do dono e relacionamento. | pronto |
| [Clientes](clientes.md) | Workflows 20 a 29: cadastro, onboarding, conexão e go-live, painel, teste grátis, API, avisos de eventos, envio de mensagens e a entrada do painel. | pronto |
| [Financeiro](financeiro.md) | Workflows 30 e 31: cobrança no Asaas e gestão diária dos assinantes. Workflow 32: o Asaas da clínica (pagamento das consultas). | pronto |
| [Site](site.md) | As páginas públicas do site, o que cada uma chama, e os workflows 40 a 49. | pronto |
| [Painel](painel.md) | O painel da clínica de hoje (`/painel/`): cada tela, cada ação e o workflow que ela chama, a entrada, a equipe e a exclusão da conta. O desenho, os moldes e o dicionário estão no [Painel novo](painel-novo.md); o painel antigo e o link `?t=` saíram nas DEC-212 e DEC-213. | pronto |
| [Jornadas](jornadas.md) | As jornadas de ponta a ponta: do paciente à resposta, agenda, lembretes, contratação, cobrança, aceite, pacientes, assistentes. | pronto |
| [Planos](planos.md) | O que cada plano libera e onde o código confere isso. | pronto |
| [Painel novo](painel-novo.md) | O rebranding do front (DEC-156): o mapa do produto, o dicionário de nomes, os caminhos que o servidor cita, os e-mails, as jornadas de quem usa, as 120 ações do painel no lugar novo, o manual de montagem, os estados, os 8 moldes, as regras de design (P1, P2, P12), o contrato de dados por tela e as medidas de hoje. O plano inteiro, com o andamento, está em [`docs/front/plano.md`](../front/plano.md). | no ar desde 26/10/2026 (as 5 entregas); a página do painel antigo saiu na DEC-213 |

## Números

<!-- numeros: começo (node scripts/numeros_mapa.mjs --gravar) -->
Contados em 31/12/2026 (até o `sql/307`).

| O quê | Quantos |
|---|---|
| Workflows no n8n | 38 (do 00 ao 49, com faixas vagas) |
| Nós dos workflows, sem as notas | 1.286 |
| Tabelas no Postgres | 107 |
| Funções no Postgres, fora as do `pgcrypto` | 611 |
| Gatilhos | 36 |
| SQL numerados em `sql/` | 280 (mais 11 do histórico) |
| Cenários do simulador | 1.468 |
| SQL de cenário | 157 (135 são testes) |
| Scripts daqui | 42 |
| Actions daqui | 7 |
<!-- numeros: fim -->

O bloco acima é gerado (não edite à mão) e leva a data: para o número de hoje, rode o script. O que não é contado ali mora
num lugar só: as páginas do site no [Site](site.md), os serviços de fora na [seção 9 das funcionalidades](funcionalidades.md#9-integrações-externas),
as tabelas e as funções, uma a uma, no [Banco](banco.md).

## Pontos de atenção

Auditorias e o cruzamento com as Issues: [`docs/auditorias/`](../auditorias/LEIA-ME.md) (DEC-118). A de 19/10/2026 está nas #154 a #162.

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]. As listas do que já saiu (o histórico) não levam rótulo.

2. **[anotação]** **Plano Enterprise da RXSync × projeto Enterprise.** Os workflows 26, 27 e 28 (API, avisos de eventos e envio de
   mensagens) e as tabelas `api_*`, `avisos_*` e `clinica_ultimo_envio` são do **plano** Enterprise da RXSync (Projeto 1,
   itens 31 a 36) e estão mapeados por completo. Hoje nenhum sistema usa essa API (o painel do Projeto 2 saiu
   com o projeto do antigo cliente Enterprise, DEC-221); ela fica, porque é do plano.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-008](../decisoes.md#dec-008) · Todo PR que muda um fluxo atualiza o mapa
- [DEC-029](../decisoes.md#dec-029) · API oficial da Meta: decisão adiada
- [DEC-044](../decisoes.md#dec-044) · Domínio próprio do n8n depois do Projeto 1 (substituída por DEC-052)
- [DEC-052](../decisoes.md#dec-052) · n8n fica no sslip.io
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos
- [DEC-118](../decisoes.md#dec-118) · Auditorias em `docs/auditorias/`, Issues por grupo e cruzamento depois de cada pacote
- [DEC-130](../decisoes.md#dec-130) · Catálogo de funcionalidades no mapa, atualizado em todo PR
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor
- [DEC-162](../decisoes.md#dec-162) · API oficial do WhatsApp: não (a DEC-029 fica)
- [DEC-224](../decisoes.md#dec-224) · A prospecção saiu por inteiro (workflows 50 a 54, 27 tabelas e as funções dela), sem guardar os dados
