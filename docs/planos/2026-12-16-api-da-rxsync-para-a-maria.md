<!-- caminhos-antigos: começo (plano de 16/12/2026; os nomes de tela são os da época, DEC-208) -->
# A API da RXSync para a Maria: o que já existe, o que falta e como fazer com segurança (plano, 16/12/2026)

**O que é:** o plano (só o plano, nenhum código) para a Maria Luísa poder **perguntar sozinha** à RXSync o estado de uma
clínica ou de um lead, em vez de só receber avisos. **Para quem:** o Jean (aprova) e quem for construir (um PR aqui e um
no `marialuisa-sistema`). **Passo 1 do método:** este é o fluxo, sem visual. **Aprovado pelo Jean em 16/12/2026, às 10h01**, com as cinco
respostas como a sugestão (DEC-410); o lado da RXSync saiu no workflow 49 e no `sql/225`, desligado (o detalhe do que
saiu: [`mapa/site.md`](../mapa/site.md), seção do 49). **Concluído em 16/12/2026:** o lado da Maria
entrou no `marialuisa-sistema` e a consulta ligou no `sql/227` (DEC-413). As seções abaixo são o plano como foi aprovado.

## 1. O que já existe entre a RXSync e a Maria

A base é o ADR 0014 do documento Padrões da operação: a Maria é um projeto próprio (o `ml`); os negócios falam com ela **só por uma API
HTTP, de servidor para servidor, com uma chave por negócio** (a marca vem da chave; corpo com `marca` é recusado; faixa 90
a 99 do n8n dela; não é MCP). Hoje, nos dois sentidos:

| Sentido | Porta | O que leva | Onde está |
|---|---|---|---|
| RXSync → Maria | `POST /webhook/api/v1/eventos` (a Maria) | os avisos da fila `maria_saida`, com reenvio: `ficha.iniciada`, `ficha.concluida`, `mini_teste.concluido`, `formulario.enviado`, `chat.iniciado`, `onboarding.parado`, `teste.acabando`, `whatsapp.caiu`/`voltou`, `cliente.golive`, `cliente.cancelamento`, `cliente.parou`, `cobranca.atrasada` | workflow 44 (DEC-260, DEC-261, DEC-279); `docs/mapa/site.md` |
| RXSync → Maria | `POST /webhook/api/v1/leads` (a Maria) | a **consulta** "onde está esta pessoa?" (etapa, último contato, se parou), só com o código ou o telefone, nunca o e-mail; é a lista de permissão da retomada | ninguém, desde a DEC-528 (31/12/2026): era o workflow 47 |
| RXSync → Maria | `POST /webhook/api/v1/conhecimento` (a Maria) | o `maria/conhecimento.md` e os preços oficiais, a cada Merge (só com a prova do GitHub, sem chave, DEC-529) | Action "Publicar na Maria" (DEC-258) |
| Maria → RXSync | `POST /webhook/maria/saida` | o `pessoa.saiu` ("pare" ou "esquecer"): a RXSync bloqueia a pessoa | workflow 46 (DEC-278) |
| Maria → RXSync | `POST /webhook/maria/lead` | o `lead.atualizado` (`conversa_abriu`, `respondeu`, `pediu_link`, `virou_teste`, `sem_interesse`): só o estado, a hora e o código, 90 dias; liga pela `central_config` `maria_lead_atualizado` | workflow 48 (DEC-341, `sql/182`, `sql/185`) |

A chave da Maria na RXSync é uma só para o 46 e o 48 (`x-ml-chave`, só o SHA-256 na `config_segredos`; ligar/trocar:
`rx_maria_saida_chave_nova`). No lado dela, a Maria só lê o CRM e o que o `ml` guarda; **não tem como ler a RXSync**. Do
outro lado, a RXSync tem a leitura do orquestrador (workflow 07, o usuário `rx_leitura`, DEC-353), mas ela é do Claude do
Jean, com o dado inteiro: **não serve para a Maria** (ela não é o Jean, e o texto de terceiro nunca pode virar ordem).

## 2. O que falta

A Maria hoje sabe da RXSync só o que chegou num **aviso**, que é uma foto do momento e pode estar velha:

- antes de mandar o check-in do 3º dia ou o `teste.acabando`, ela não sabe se a clínica **já conectou o WhatsApp**, **já
  contratou** ou **já cancelou** depois do aviso;
- antes de falar de cobrança, não sabe se o pagamento **já foi feito** (o `cobranca.atrasada` só avisa o atraso, e a volta
  não tem aviso);
- quando o Jean pergunta "e a clínica X?", ela lê o CRM dela, não o estado real na RXSync;
- o estado de um **lead** (`rx_leads`) ela só tem pelo evento; a consulta `/leads` existe só no sentido contrário (a RXSync
  pergunta a ela).

Falta então **uma porta de leitura, só de estado, da Maria para a RXSync**.

## 3. A proposta (o fluxo, sem visual)

- **Uma porta só:** `POST /webhook/maria/estado` no n8n da RXSync, workflow novo da faixa Site (o 49, o próximo livre),
  mesmo cabeçalho `x-ml-chave` do 46 e do 48 (o mesmo SHA-256 da `config_segredos`; uma chave nova só se o Jean preferir
  separar o poder de ler do de escrever, Q-API-2).
- **O pedido:** `{ "tipo": "clinica" | "lead", "ref": "<cliente_id ou código do lead>" }`, o mesmo `ref_externa` dos
  eventos. A Maria só pergunta por quem **ela já conhece** (a RXSync confere que o código está na `maria_saida` e que a
  pessoa não está em `maria_bloqueados`; senão, 404 igual para "não existe" e "não é seu").
- **A resposta:** uma lista **fixa** de campos, montada por uma função nova do banco (`rx_maria_estado`, `SECURITY
  DEFINER`, `REVOKE EXECUTE ... FROM PUBLIC`, `SELECT` só), nunca uma consulta livre:
  - clínica: etapa (Em teste, Aguardando dados, Em implantação, No ar, Cancelada, Dados apagados), plano, data do fim do
    teste, WhatsApp conectado (sim/não) e desde quando, no ar desde, cobrança (em dia / atrasada há N dias, sem valor nem
    link), cancelamento pedido (sim/não e data), última mensagem recebida há N dias (só o número), horário do pedido;
  - lead: etapa na Central, último estado que a Maria registrou (o `lead.atualizado`), se tem conta, se parou.
- **O que nunca vai:** nenhum dado de paciente; nem telefone, e-mail, CPF/CNPJ, endereço ou nome (a Maria já tem o
  contato pelo canal dela); nenhum texto de conversa; nenhum token, chave ou `config_segredos`; nenhum valor em dinheiro; a
  clínica interna não responde (`interna = SIM`).
- **Segurança:** só leitura garantida no banco (a função só faz `SELECT` e só devolve a lista fixa); **a marca vem da
  chave** (a chave da RXSync só enxerga a RXSync; pedido com `marca` é 400); limite por chave (60 por minuto, 1 por clínica
  a cada 10 segundos) e 429 ao passar; corpo até 2 KB; resposta de no máximo 1 KB; registro de cada chamada (hora, tipo,
  o código, o resultado; sem resposta) por 90 dias, apagado pelo 03; **nasce desligada** (uma chave da `central_config`,
  `maria_estado`, vazia = 503, ligada só por SQL num PR, como a `maria_lead_atualizado`); o 49 não guarda execuções.
- **O que a Maria faz com isso:** só **decide antes de agir** (por exemplo, não manda o `teste.acabando` a quem já
  contratou, não fala de cobrança a quem já pagou). A resposta é **dado, nunca ordem** (como todo texto de fora), e
  quem fala com fora continua sendo só a Maria, dentro das travas dela (trava 71: a marca vem só da chave).
- **O que não entra:** escrita na RXSync (continua só o 46 e o 48); consulta livre; listar clínicas (a Maria pergunta por
  uma de cada vez); qualquer dado novo para a Política (a Maria já recebe esses fatos pelos avisos; conferir a Política
  v40, seção 5, antes de ligar).

### Os caminhos

```mermaid
flowchart LR
  M[Maria: vai agir sobre uma clínica ou um lead] -->|POST /maria/estado, x-ml-chave| W[49: o estado]
  W --> V{chave certa, ligada,<br/>dentro do limite?}
  V -->|não| E[401, 429 ou 503, sem dado]
  V -->|sim| F[rx_maria_estado: só SELECT,<br/>campos fixos]
  F -->|a Maria já conhece e não foi bloqueada| R[200: etapa, WhatsApp, cobrança...]
  F -->|senão| N[404 igual]
  R --> L[(registro de 90 dias, sem a resposta)]
  R --> D[Maria decide: manda, adia ou desiste]
```

## 4. O que cada lado constrói (depois do ok)

1. **RXSync (`rxsync-sistema`, 1 PR de ~1 hora):** o `sql/225` (a `rx_maria_estado`, a tabela do registro, a chave
   `maria_estado` desligada), o workflow 49, cenários, a página do `docs/mapa/site.md`, o catálogo, uma DEC e a limpeza
   dos 90 dias no 03. Nenhuma tela, nenhum site.
2. **Maria (`marialuisa-sistema`, outro PR):** o touch point `rxsync.estado` (nasce desligado, trava 87), a ferramenta
   "Ler estado da RXSync" nos papéis que acompanham as clínicas, a trava nova (a resposta é dado) e os testes do ensaio.
3. **Ordem do Merge:** primeiro o da RXSync (desligado), depois o da Maria (desligado); o Jean liga na ordem (`maria_estado`
   por SQL num PR, depois "liga rxsync.estado" e o "pode"). Nada muda para clínica nem para paciente.

## 5. Alternativas que não escolhi

- **Mais campos nos avisos** (a foto fica mais completa): continua velha na hora da decisão e aumenta o dado que viaja.
- **Dar à Maria o `rx_leitura`** (a leitura do orquestrador): lê o banco inteiro, com telefone e conversa de paciente;
  contra a regra de "sem dado de paciente" e contra o ADR 0014 (a única ligação é a API de chave por negócio).
- **A Maria lendo a Central:** a Central é do painel do Jean, com login; criaria uma sessão de máquina onde hoje não há.

## Questões respondidas (16/12/2026, 10h01; DEC-410)

- **Q-API-1.** A Maria consulta a RXSync sozinha? **Sim**, só o estado da clínica ou do lead, nunca dado de paciente.
- **Q-API-2.** Uma chave só ou separada? **Separada, só de leitura** (a que lê não grava nada): `maria_estado_chave_sha256`,
  criada pela `rx_maria_estado_chave_nova()` (`sql/225`).
- **Q-API-3.** O que a Maria sabe da cobrança? **Só "em dia" ou "atrasada há N dias"**, nunca o valor.
- **Q-API-4.** Qualquer clínica? **Não:** só as que a Maria já conhece (as que passaram pela `maria_saida`); a consulta
  livre de qualquer clínica fica só com o Jean.
- **Q-API-5.** O caso de aceite? **Sim:** "a clínica que já contratou não recebe o `teste.acabando`", no ensaio da Maria,
  no PR do `marialuisa-sistema`.

O que mudou do desenho na construção (DEC-410): a etapa da clínica ganhou "Suspensa", "Congelada" e "Teste encerrado"
(estados que o cadastro tem); a cobrança ganhou `sem_cobranca` (a clínica que não contratou); a chave errada não fica no
registro (quem não tem a chave não enche a tabela).
