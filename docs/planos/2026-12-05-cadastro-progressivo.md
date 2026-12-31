# Plano: o cadastro progressivo

<!-- caminhos-antigos: começo (plano: cita os caminhos de hoje e os da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o plano para trocar o cadastro de hoje (15 campos e 5 etapas antes de a clínica ver qualquer coisa) por um
cadastro que pede pouco e conecta o WhatsApp primeiro, e para recuperar quem parou. É para o Jean aprovar o fluxo antes
de qualquer protótipo, e para as sessões que vão fazer cada PR.

**Fonte:** a pesquisa "Peça pouco, conecte o WhatsApp primeiro", na fila do orquestrador do `saas-standards`
(`orquestrador/fila/cadastro-progressivo-rxsync-pesquisa.md`, 04/12/2026), com as fontes dela. Os números e as metas
da seção 6 vêm de lá.

**Estado:** o fluxo e o plano saíram (DEC-263) e o Jean aprovou todas as sugestões em 05/12/2026 (DEC-265, seção 8).
A retomada de quem parou é a decisão dele de 04/12/2026 (seção 5, DEC-263). O CP-1 (a pesquisa de
design e a prancheta, [`docs/front/cadastro-progressivo.md`](../front/cadastro-progressivo.md)) saiu, e o Jean aprovou
as fotos e as Q-CP1-1 a Q-CP1-7 com as sugestões em 05/12/2026 (DEC-270). O CP-2 (o servidor: o `sql/136`, o 20 e
o 29, DEC-280) saiu, com as ações novas que a página de hoje não chama. O Jean respondeu as Q-CP2-1 a Q-CP2-8 com as
sugestões em 05/12/2026 (DEC-281): o CP-4 sai antes de o CP-3 ir ao ar, e quem já está no meio do cadastro antigo
continua por ele até o CP-5 (seção 4). O CP-4 (o pagar, DEC-283,
`sql/137`) saiu antes do CP-3, e o CP-3 (o contratar novo e o primeiro acesso do painel, DEC-285,
`sql/138`) saiu depois dele.

## 1. Hoje

```mermaid
flowchart LR
  P[1. Plano e ciclo] --> Q[2. Quem vamos atender:<br/>nome, clínica, e-mail, WhatsApp]
  Q -->|grava o lead| F[3. Faturamento:<br/>CPF ou CNPJ, razão social,<br/>CEP e endereço, titular]
  F --> T[4. Termos] --> C[5. Confira] --> A[Aceite: teste ou contrato]
  A -->|21| O[Link do onboarding:<br/>o formulário longo]
  O --> W[Conectar o WhatsApp]
  W --> R[Primeira resposta real]
```

- **15 campos** antes de a clínica ver valor; o plano é a primeira pergunta; o faturamento (CPF ou CNPJ e endereço)
  vem antes do aceite, mesmo no teste grátis, que não cobra nada.
- O onboarding (o 21) é um formulário longo, de uma vez, antes de conectar o WhatsApp.
- Quem para depois da etapa 2 vira "Lead sem aceite" (o 20), e hoje ninguém o procura (DEC-261 trata o aviso ao Jean).

## 2. Depois: o fluxo

```mermaid
flowchart TD
  S[Site: Começar 7 dias grátis] --> C1
  subgraph C1[1. Criar a conta, 1 tela]
    N[Nome] --> E[E-mail com código]
    E --> W[WhatsApp que a assistente vai atender]
    W --> T[Li e aceito os Termos e a Política]
    T --> K[Caixa opcional: avisos por WhatsApp]
  end
  C1 -->|conta criada, teste de 7 dias| M[2. O mínimo, 3 perguntas:<br/>nome da clínica; o que atende;<br/>endereço e horários]
  M --> Z[3. Conectar o WhatsApp:<br/>QR mostrado, lido, conectado]
  Z --> R[4. A primeira resposta real]
  R --> X[5. O resto, em contexto, dias 1 a 5:<br/>um assunto por vez, quando a assistente precisa]
  X --> PG[6. Pagar, dia 5 a 7 ou quando quiser:<br/>plano; CPF ou CNPJ; CEP e endereço; titular]
  C1 -. parou .-> RT[Retomada: seção 5]
  M -. parou .-> RT
  Z -. não conectou .-> RT
```

**O que muda de lugar:**

| Dado | Hoje | Depois | Por quê |
| --- | --- | --- | --- |
| Nome, e-mail, WhatsApp | etapa 2 | criar a conta | o mínimo para a conta e para a assistente |
| Senha | não há na criação (como a clínica entra depois é a Q-CP1-1; hoje, e-mail, senha e código, DEC-097) | não há: código no e-mail (o Google num PR depois, Q-CP-2) | a senha é o campo mais abandonado (pesquisa, Zuko) |
| Aceite dos Termos e da Política | etapa 4 | criar a conta, caixa desmarcada | a prova do aceite é de quem coleta (LGPD, art. 8, §2); a `aceites_documentos` e a `aceites_registro` guardam a versão, a hora, o IP e o navegador |
| Caixa do WhatsApp (DEC-259) | etapa 2 | criar a conta | a mesma caixa, opcional e desmarcada |
| Plano e ciclo | etapa 1 | pagar | o teste começa com tudo liberado (o Gestão, DEC-166) |
| Nome da clínica | etapa 2 | o mínimo (pergunta 1) | é o que a assistente diz primeiro |
| O que atende, endereço e horários | onboarding (o 21) | o mínimo (perguntas 2 e 3) | é o que a assistente precisa para a primeira resposta útil |
| CPF ou CNPJ, razão social, endereço, titular | etapa 3 | pagar | o Asaas só exige o nome e o CPF ou CNPJ na cobrança; a NFS-e pede o endereço com CEP |
| Convênios, valores, quem atende, regras, jeito de falar, responsável técnico com CRM, sistema usado | onboarding (o 21) | em contexto, dias 1 a 5 | cada item quando a assistente precisa; o responsável técnico com CRM pronto antes do fim do teste |

**Toques (no celular):** criar a conta, 1 tela (4 campos e a caixa, mais o código do e-mail); o mínimo,
3 perguntas; conectar, 1 tela. Do "Começar" à assistente pronta para responder: 3 telas, contra as 5 etapas e o
formulário do onboarding de hoje.

**Os padrões seguros do começo** (até a clínica ajustar): a assistente não dá orientação clínica; em urgência, indica
o atendimento de emergência; diz que é uma assistente virtual quando perguntam (Res. CFM 2.454/2026, a regra de não
negar ser IA).

## 3. A ordem em contexto (dias 1 a 5)

Atendimentos e valores → convênios → quem atende → regras de agendamento → perguntas frequentes → jeito de falar →
contatos e responsável técnico com CRM → sistema usado. Cada item aparece no painel (e, quando a Maria atender as
clínicas, no WhatsApp) quando a assistente precisa dele: "um paciente perguntou de convênio; quais vocês aceitam?".
A ordem é uma proposta da pesquisa, sem dado que a valide: ela muda com as lacunas que a assistente mais encontrar
(o que ela não soube responder, contado por tipo).

## 4. Os PRs (cada um com a base no anterior)

| # | Repositório | O quê | Depende de |
| --- | --- | --- | --- |
| CP-1 | rxsync-sistema | **saiu** (as fotos e as Q-CP1-1 a Q-CP1-7 aprovadas pelo Jean, DEC-270): a pesquisa de design e a prancheta do criar a conta, do mínimo e do conectar (o ADR 0004); o Jean aprova pelas fotos | o ok deste plano |
| CP-2 | rxsync-sistema | **saiu** (DEC-280, `sql/136`; as ações novas do 20 e do 29 estão na DEC-280): o SQL e o 20: a conta nasce com o nome, o e-mail, o WhatsApp e o aceite (status "Em teste", sem plano, com o Gestão liberado); o código do e-mail (a entrada pelo Google fica para um PR depois do CP-5, com a Política, Q-CP-2); o faturamento sai do aceite e passa ao pagar; o mínimo grava no lugar das respostas do onboarding | CP-1 |
| CP-3 | rxsync e rxsync-sistema | **saiu** (DEC-285, `sql/138`, a Política v30; as questões Q-CP3-1 a Q-CP3-10 estão na DEC-285; a Q-CP3-10, os Termos, foi respondida na DEC-286): o contratar novo (criar a conta) e o painel com o mínimo e o conectar logo depois; a Política (o cadastro parado antes da conta, Q-CP-3, hoje aos 12 meses, DEC-539; a consulta do CNPJ já está, a BrasilAPI; o IP de 90 dias, DEC-281; os dados de quem paga entram pelo painel, que consulta a BrasilAPI, DEC-284) | CP-2 |
| CP-4 | rxsync-sistema e rxsync | **saiu** antes do CP-3, por decisão do Jean (DEC-283, `sql/137`, a ação `assinatura_escolher_plano` do 24 e a tela Conta › Plano e pagamento › "Escolher o plano"): o pagar: uma tela com o plano, o CPF ou CNPJ (com a razão social e o endereço pela consulta do CNPJ), o CEP, o número e o titular; a cobrança no Asaas só daí | CP-3 |
| CP-5 | rxsync-sistema e rxsync | **saiu** (DEC-301, `sql/151`): quem está no meio do cadastro antigo entra no primeiro acesso do painel no passo em que parou (teste `53_cadastro_progressivo_sql151_teste.sql`, estado por estado); "Sobre a clínica" pede o responsável técnico e o 23 só faz o go-live da conta nova com a aprovação; o `onboarding.html` e o `conectar.html` só levam ao painel; o 21 libera o painel; o próximo passo em contexto no Hoje. O pedido da assistente em "Precisa de você" quando ela não soube responder fica para um PR com o 10. O pedido era: o resto em contexto: os pedidos do painel no dia 1 a 5, na ordem da seção 3; o 21 deixa de mandar o formulário longo; a aprovação do conteúdo pelo responsável técnico antes do go-live (Q-CP2-3); o e-mail do go-live (o 23) da conta sem plano manda escolher o plano no painel (DEC-284); **quem está no meio do cadastro antigo continua de onde parou, sem dar de novo o que já deu e sem perder nada, com um teste para isso** (DEC-281) | CP-3 |
| CP-6 | rxsync-sistema e marialuisa-sistema | **saiu** do lado da RXSync (DEC-303, `sql/153`, o workflow 47, a `parar-de-receber.html`, a Política v33); o e-mail e a página foram tirados em 31/12/2026 sem nunca ter sido ligado (DEC-528, `sql/305`); do lado da Maria, o direito "consulta" na chave da RXSync e o texto do conectar. O pedido era: a retomada (seção 5), **primeiro as clínicas que estão no meio do cadastro antigo** (DEC-281): o e-mail com o link (e a cadência por e-mail a quem não tem WhatsApp válido), o teste de balanceamento, o gatilho novo da conta sem WhatsApp conectado na Maria e a Política | CP-2 e a Maria ligada (J-87) |
| CP-7 | rxsync-sistema e rxsync | **saiu** (DEC-304, `sql/155`): a medição (seção 6) em Central › Crescimento, por semana do primeiro código pedido, com as metas; o QR mostrado e lido, o "Escolher o plano" aberto sem concluir e o tempo por campo ficam para um PR com o 24 | CP-2 |

Os Termos: o contratar novo mudou a cláusula da contratação; saíram os Termos v12 (DEC-286, a resposta à Q-CP3-10,
`sql/139`, a chave `termos_v12`): a contratação sem CPF nem CNPJ e com o aceite único (1.1), o registro do aceite como o
código guarda (1.3), um teste por WhatsApp (4.13) e o painel também só com um código no e-mail (Definições, Anexo I e
Anexo II), com o e-mail de 30 dias às clínicas que já têm conta, como na DEC-262 e na DEC-276.

**Quem está no meio do cadastro antigo (DEC-281).** Há clínicas de verdade que começaram pelo `contratar.html` de
hoje e estão no `conectar.html` ou no `onboarding.html`. Elas seguiram por essas páginas até o CP-5. O CP-5 (DEC-301)
diz com todas as letras, e prova com um teste (`53_cadastro_progressivo_sql151_teste.sql`), que quem está no meio
continua de onde parou, no primeiro acesso do painel: sem pedir de novo o
que a clínica já deu (os dados do aceite, o faturamento, as respostas do onboarding, o WhatsApp conectado) e sem perder
nada. Na retomada (CP-6), essas clínicas vêm primeiro.

## 5. Recuperar quem parou (decisão do Jean, DEC-263)

- **O WhatsApp da Maria a todos os que pararam, com ou sem a caixa do aceite:** é a retomada que o plano da Maria já
  tem (seção 7.6 do `docs/planos/maria-funcionaria.md` do `marialuisa-sistema`, DEC-247 e DEC-260 de lá), e que a
  Política v28 já descreve ("ela pode chamar você até 3 vezes, em até 5 dias"). A pesquisa recomendava só a quem marcou
  a caixa, porque a política do WhatsApp Business pede que a pessoa tenha dado o número **e** confirmado que quer
  receber mensagens. O Jean confirmou a retomada para todos e **aceita o risco de bloqueio do número da Maria**. A caixa
  continua no cadastro (DEC-259) e é guardada; a Maria pode usá-la para o tom ("você pediu avisos por aqui").
- **A cadência do WhatsApp é a da Maria, uma só:** o 1º contato 1 hora depois do começo, o 2º no dia útil seguinte e o
  3º, o último, no 4º dia, sempre na janela do contato; no máximo 3 contatos em 5 dias; para na hora quando a pessoa
  responde, recusa ou conclui o cadastro. O lead já vai à Maria na hora (`sql/123`, DEC-261).
- **O e-mail vai a todos** os que pararam e deixaram o e-mail, pelo legítimo interesse (decisão do Jean; há relação
  recente, a pessoa deu o dado e o contexto é o mesmo; guia da ANPD). Ele não soma contatos à cadência: **um e-mail
  só**, com o link que volta ao ponto onde a pessoa parou, junto do 1º contato da Maria; a quem não tem WhatsApp
  válido, o e-mail faz a cadência inteira (1 hora, dia útil seguinte, 4º dia). O teste de balanceamento fica em
  `docs/lgpd/` no PR CP-6; a Política v28 diz, para a retomada, a base dos procedimentos preliminares do contrato (LGPD,
  art. 7º, V), e o CP-6 põe as duas bases na Política: a preliminar do contrato para quem começou o cadastro e o legítimo interesse para o teste ao vivo e o pedido de demonstração (Q-CP-6).
- **O "parar" vale na hora e para sempre:** a resposta "pare" (ou parecida) põe o número em "Números que ela não
  responde" da Maria e volta à RXSync como `pessoa.saiu` (seção 8.4 do plano da Maria); o e-mail tem o "não quero
  receber" no rodapé.
- **Quem criou a conta e não conectou o WhatsApp** (o abandono mais caro) recebe da Maria a oferta de ajuda para
  conectar, não um lembrete genérico. É um gatilho novo no plano da Maria (um evento a mais, no PR CP-6, lá e aqui).
- **Prazos (Q-CP-3, DEC-265):** o cadastro que parou antes de criar a conta (só o nome, o e-mail e o WhatsApp) é
  apagado 12 meses depois da última mudança (DEC-259 e DEC-539; os 30 dias aprovados aqui não entraram, DEC-532); a conta
  criada segue a regra dela.

## 6. Como medir, com metas

| Indicador | Meta inicial | Referência (da pesquisa) |
| --- | --- | --- |
| Começou o cadastro → conta criada | **≥ 60%** | formulários de cadastro: 60,7% (Zuko) |
| Conta criada → WhatsApp conectado em 24 horas | **≥ 50%** | sem referência pública; a primeira coorte calibra |
| Primeira resposta real em até 7 dias (ativação) | **≥ 35%** | média B2B 37,5%; saúde 23,8% (Userpilot) |
| Tempo do cadastro à primeira resposta real | **mediana < 24 horas** | teste de 7 dias; sem referência pública |
| Teste → pago (em 6 meses) | **≥ 6%; ótimo de 10 a 15%** | teste sem cartão (ChartMogul) |
| Parados que voltam e criam a conta | **≥ 10%** | sem referência de SaaS; a meta é da pesquisa |

Também: o abandono e o tempo por campo no formulário; a queda em cada passo do QR (mostrado, lido, conectado); em que
dia o pagamento sai (5, 7 ou depois); e, com os dados, qual comportamento dos primeiros dias separa quem paga de quem
não paga (a ativação "de verdade"). Os números de 18 a 24% de outros estudos usam definições diferentes e não servem
de meta. A medição entra em Central › Crescimento (CP-7), por coorte de semana.

**Os eventos que faltam medir hoje:** o código do e-mail pedido e usado; o QR mostrado, lido e conectado (o 23 já sabe o
conectado); a primeira resposta real (a primeira conversa com paciente que a assistente respondeu); o pagar aberto e
concluído.

## 7. Riscos

- **O bloqueio do número da Maria** pelo WhatsApp, por mensagem a quem não pediu (risco aceito pelo Jean, DEC-263). Se
  o número for bloqueado, a retomada por WhatsApp para até a reserva do número (no plano da Maria) entrar, e o e-mail
  continua.
- **O teste sem o CPF ou CNPJ** perde a trava de hoje contra quem repete o teste grátis com outro e-mail (o alerta de
  "CPF/CNPJ que já testou" do 20). O WhatsApp passa a ser a chave da repetição (um teste por número), conferida no CP-2.
- **A conta sem plano:** a cobrança, os limites e os recursos precisam de um plano; o teste vale como Gestão (DEC-166) e o
  plano só é escolhido no pagar.

## 8. Questões respondidas

O Jean aprovou todas as sugestões em 05/12/2026 ([DEC-265](../decisoes.md#dec-265)):

- Q-CP-1 → DEC-265: o fluxo da seção 2 (a conta com 4 coisas, o mínimo de 3 perguntas, conectar e só no pagar o CPF ou
  CNPJ e o endereço).
- Q-CP-2 → DEC-265: só o código no e-mail no começo; o Google num PR depois, com a Política.
- Q-CP-3 → DEC-265: 30 dias depois do último contato da retomada; substituída pela DEC-539: 12 meses depois da última mudança.
- Q-CP-4 → DEC-265: o teste continua sem cartão.
- Q-CP-5 → DEC-265: a primeira resposta real é a primeira conversa com paciente respondida pela assistente, fora os
  números da própria clínica.
- Q-CP-6 → DEC-265: as duas bases na Política (a preliminar do contrato e o legítimo interesse), com o teste de
  balanceamento em `docs/lgpd/`.
