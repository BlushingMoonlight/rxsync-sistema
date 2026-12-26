# Onde paramos

<!-- caminhos-antigos: começo (resumo histórico do trabalho: os caminhos citados são os da época de cada decisão; não são conferidos, DEC-208) -->

O resumo do estado do trabalho no `rxsync-sistema`, para quem começa uma sessão nova e quer saber o que já saiu e o que
está na fila. Saiu do `CLAUDE.md` pela DEC-308 (o contexto fixo pequeno, ADR 0017 do `saas-standards`). A fonte de
verdade é a #89 (o índice das Issues); tudo o que falta, também as tarefas do Jean, mora na saas-standards#88 (ADR 0024), com o detalhe do RXSync na #167; se
este resumo divergir delas, valem elas. As decisões, uma linha cada, estão no [`decisoes-indice.md`](decisoes-indice.md).

## Em 18/12/2026

- Até a DEC-221 (o registro completo em `docs/decisoes.md`): a fila do Asaas (DEC-205 e 206), os lugares das assistentes
  gerados e os caminhos conferidos (DEC-207 a 209), o painel antigo, o link `?t=` e as demonstrações por link fora
  (DEC-212 a 214), o pente fino de 18/11 (DEC-215 a 218, `sql/103` e `sql/104`), o plano de zerar (`docs/planos/2026-11-18-zerar.md`,
  #283; DEC-219) e o projeto do antigo cliente Enterprise fora (DEC-221, `sql/107`).
- DEC-222, 228, 231 e 232: o bloco do `saas-standards` (Merge do orquestrador com a CI verde, ADR 0008; o design por
  pesquisa, protótipo em HTML e código, ADR 0004); a prova do GitHub no 00 pelo crypto do Node, com o método no resumo.
- DEC-223, 226 e 227: a clínica CLI-904 paga por Pix combinado fora do Asaas (`sql/108`, marcado na Central pelo
  `sql/111`), sem atraso nem suspensão; sem cobrança em 15/12/2026, a próxima em 15/01/2027 (`sql/113`).
- DEC-224 e 229: a prospecção saiu (`sql/109` e `sql/112`, sem guardar os dados) e o formulário da AVX saiu do RXSync
  (`sql/114`); PR que depende de outro tem a base na branch do outro. DEC-230: o e-mail recebido se lê no Resend.
- Fase 4 (ADR 0011 e 0012; plano `docs/planos/2026-12-01-fase4.md`), **concluída em 04/12/2026**: o n8n no modelo
  "n8n with Postgres" (banco `rxsync`), o Chatwoot e a Evolution nos endereços automáticos, o banco e o Redis da
  Evolution dentro do Compose dela; o Postgres antigo, o Adminer, o n8n antigo e os domínios `app.` e `api.` fora; o n8n
  no fuso de Brasília (DEC-256). O WhatsApp que cai (DEC-251, 252 e 257, `sql/120`): o código direto no "Reconectar", a
  vigia de 5 em 5 minutos e o aparelho desfeito avisado na hora.
- DEC-237 a 243: os Termos v10, a credencial única do Postgres (risco aceito), o padrão de nomes da #265, as respostas
  do redesenho (`docs/front/redesenho.md`) e o código do WhatsApp que não vem (`sql/116`). DEC-248: as telas do Reservio
  no padrão do painel (#223, fechada em 05/12, `sql/118`).
- O plano da Maria (DEC-258 a 261, 266 a 269, 278 e 279; `sql/121` a `sql/127`, `sql/134`, `sql/135` e `sql/256`; workflows 44, 45
  e 46): o `maria/conhecimento.md`, a caixa do WhatsApp, a fila `maria_saida`, o lead novo sempre com e-mail ao Jean e à
  Maria, os leads na Central, o chat da Maria no site, a pessoa que saiu e os avisos das clínicas clientes. Tudo o que
  fala com a Maria nasce desligado (J-87).
- DEC-272, 282 e 284 (a assistente das clínicas, a Rúbia, `docs/front/rubia-naturalidade.md`): só mensagem nova, uma vez
  cada (`sql/128`); calada 12 horas depois que a clínica responde; a apresentação como assistente virtual uma vez, até 3
  balões curtos, nunca a mesma pergunta de novo; a retomada saiu do 10 (a `rx_retomada_reservar` saiu no `sql/141`,
  DEC-289).
- DEC-270, 271, 273 a 275 e 277: as Q-CP1 e os 29 achados do ajuste fino aprovados e aplicados no painel e na Central
  (`sql/131` e `sql/133`); o AF-1 e o AF-27 só com a troca do Asaas.
- Cadastro progressivo (DEC-263, 265, 270, 280, 281, 283 a 285, 301, 303 e 304; plano `docs/planos/2026-12-05-cadastro-progressivo.md`):
  o CP-1 (o desenho) e o CP-2 (`sql/136`: a conta pelo código no e-mail, sem senha e sem plano, um teste por WhatsApp, o
  mínimo e o `entrar_email`) saíram; o CP-4 (`sql/137`: Conta › Plano e pagamento › "Escolher o plano", o
  `assinatura_escolher_plano` do 24) saiu antes do CP-3; o CP-3 (`sql/138`, a Política v30): o contratar só cria a conta
  e o painel abre no primeiro acesso ("Sobre a clínica" e "Conectar o WhatsApp"); o CP-5 (`sql/151` e `sql/152`, DEC-301): quem está
  no meio do cadastro antigo entra no primeiro acesso no passo em que parou, "Sobre a clínica" pede o responsável
  técnico (o 23 só faz o go-live da conta nova com a aprovação), o `onboarding.html` e o `conectar.html` só levam ao
  painel, o 21 libera o painel, o 20 recusa o contratar antigo e o Hoje mostra o próximo passo em contexto; o CP-6
  (`sql/153`, o workflow 47, DEC-303): a retomada por e-mail, com o "não quero receber" e a consulta à Maria, desligada
  até as chaves `retomada_email` e `retomada_consulta_maria` (o aviso à Maria da conta sem WhatsApp e o `onboarding.parado` ligaram no `sql/191`,
  DEC-348), e a Política v33 (`sql/154`); o CP-7 (`sql/155`, DEC-304): a medição por semana, com as
  metas, em Central › Crescimento. O cadastro progressivo está completo.
- Os Termos: a v11 com a Política v29 (DEC-262 e 276, `sql/132`) e a **v12** (DEC-286, `sql/139`), que descreve o
  contratar novo (sem CPF nem CNPJ, o aceite único, o registro do aceite com o nome, o e-mail e o WhatsApp, um teste por
  WhatsApp, o painel também só com um código no e-mail); vale nos contratos novos desde o Merge. DEC-290 (`sql/142`): as
  chaves dos Termos saíram da Central; a versão vale sozinha (contrato novo na hora; quem já é cliente, 30 dias depois do
  aviso por e-mail que o 25 manda sozinho a partir da publicação, com a data de cada clínica em `termos_avisos`; o aceite
  antecipado pela faixa "Termos atualizados" fica).
- DEC-291 (`sql/143` e `sql/144`, decisões do Jean de 06/12/2026): o chat do site sem a caixa (`sql/143`: a base legal é
  o pedido do titular, "Pediu resposta" na Central) e ligado do lado da RXSync por último (`sql/144`: o `chat.iniciado`
  na `maria_eventos`, depois de a Maria ler a base legal), sem o nome da Maria na janela ("RXSync" e
  "Atendimento automatizado"), sem o atalho para o chat da equipe e, fora do ar, o formulário de contato; Política v31.
- DEC-293 (`sql/145`, aprovada pelo Jean em 07/12/2026): o chat do site só cai com a fila parada de verdade (2 pedidos
  sem entrega há mais de 10 minutos ou 1 há mais de 30, entre os das últimas 2 horas), e o 44 avisa em Alertas uma vez
  por hora enquanto durar.
- DEC-287 e DEC-297: o programa de indicação (`docs/front/indicacao.md`) foi aprovado pelo Jean em 07/12/2026, com as 19
  sugestões das Q-IND-1 a Q-IND-19 aceitas. O código, em PRs empilhados e desligado (`indicacao_ligada`): a parte 1, o
  banco e a Central (`sql/147`, a tabela `indicacoes`, os códigos e Financeiro › "Ver as indicações"); a parte 2, os 15%
  e o mês grátis pela fila do 31, no 30 e na rodada do dia (`sql/148`, DEC-298); a parte 3, o criar a conta, o pagar,
  Conta › Indicar uma clínica, o contratar, os Termos v13 e a Política v32 (`sql/149`, DEC-299). A parte 4 ligou o
  programa (`sql/236`, DEC-427), depois do Asaas em produção (`sql/205`, DEC-388), com a chave para tirar uma clínica do programa no caso
  de abuso (`sql/237`, DEC-428); a parte 5 avisa por e-mail a clínica que ganhou o mês (`sql/255`, DEC-454).
- DEC-288 (11/12/2026, o item 20 da lista do Jean): o Chatwoot saiu do site (o passo 16 do plano da Maria), com o
  `sql/187` e a Política v38; o chat do site é só o da Maria, pelo `rxsync.chat`. DEC-289: o
  fechamento (o mapa, o índice e este trecho em dia; o pente fino do código, `sql/141`).
- DEC-410 (16/12/2026, o plano `docs/planos/2026-12-16-api-da-rxsync-para-a-maria.md`, aprovado pelo Jean): a Maria
  pergunta à RXSync o estado de uma clínica ou de um lead que ela já conhece (o workflow 49, `sql/225`), só leitura, com
  uma chave separada da de escrita e a lista fixa de campos. Desligado até a chave de leitura, o lado da Maria
  (`rxsync.estado`, no `marialuisa-sistema`) e o SQL que liga a `maria_estado`.
- DEC-411 (16/12/2026): a caixa do WhatsApp da clínica nasce no Chatwoot ao pedir o código e só vai ao cadastro no
  go-live (a CLI-915, em implantação, reaproveita a sua); saíram do cadastro as caixas de teste 40 e 42, que não existiam
  mais (`sql/226`).
- DEC-412 (16/12/2026): a exclusão de quem nunca foi ao ar (o 25, e o 31 na cancelada ou na "Excluir agora" sem
  go-live) apaga também a caixa do WhatsApp que a Evolution criou no Chatwoot, achada só pelo webhook da instância e
  nunca a de outra clínica; sem caixa, não chama mais a `/inboxes/0`. O ponto 11 do mapa de clientes saiu.
- DEC-413 (16/12/2026): a consulta do estado pela Maria ligou (`sql/227`, a `maria_estado` a SIM), depois da chave de
  leitura e do lado da Maria; ela só pergunta quando o Jean ligar o `rxsync.estado`.
- DEC-414 a DEC-416 (16/12/2026): sem a caixa do teste, o "Apagar inbox de teste" do 25 e do 31 não roda mais (sem a
  `/inboxes/0`); o limite da consulta do estado pela Maria conta e grava sob duas travas do banco (`sql/228`); a
  publicação tem 30 s para conectar e tenta de novo por até 8 minutos, sem rodar nada duas vezes.
- DEC-417 (16/12/2026): a origem do lead na Central em palavras, de onde a pessoa veio: a fonte primeiro (ChatGPT,
  Google, Instagram, "outro site: dominio"...), com o meio, a campanha e a página, para todos os tipos de lead; o
  "Leads por fonte" do Crescimento junta pela fonte (`sql/229`; a tela, no `rxsync`).
- DEC-418 a DEC-421 (16/12 a 18/12/2026): a Política v41 (a assistente pode perguntar, uma vez, como a pessoa conheceu
  a RXSync e guarda só a fonte, de uma lista fechada); o registro do painel guarda a tela e os campos do "salvar", sem
  dado pessoal (`sql/231`); a cópia diária do n8n tenta de novo na falha de conexão, como a publicação; a montagem do
  painel tira os espaços que não fazem diferença (41 KB de folga até os 400 KB).

## De 19/12 a 26/12/2026 (DEC-422 a DEC-503)

- **Leads, clientes e receita:** cliente é só quem já pagou e está com o contrato valendo (DEC-458, 463 e 483); a receita
  numa conta só e a previsão (DEC-460 e 484); o CRM dos leads, com a Maria pela API (DEC-459, 485 a 487) e os quadros de
  Leads e Clientes na Central (DEC-496, `sql/285`); o painel e os Leads da Central com os defeitos corrigidos (DEC-422 a
  426 e 452).
- **Indicação:** ligada (DEC-427 e 428), com o e-mail do mês grátis (DEC-454 e 457).
- **IA e atendimento:** o custo em reais (DEC-429 e 430); os modelos de áudio e de leitura trocados (DEC-434 e 435); o
  paciente não fica sem resposta (DEC-436, 437 e 493); os modelos novos por chave (DEC-492); o assistente de gestão pelo
  nome no WhatsApp (DEC-498).
- **Maria:** os avisos do teste, do pagamento, do atraso e da clínica parada (DEC-440 a 450 e 455); o contrato da API num
  arquivo, com o conferidor na CI (DEC-464 a 467).
- **E-mails e cobrança:** os e-mails de dinheiro com a prova do envio (DEC-462); o teste conta da volta da clínica
  (DEC-451), e o que vence com o WhatsApp desconectado encerra na data (DEC-502, `sql/286`).
- **Site e textos:** o teste ao vivo na página inicial (DEC-475); o visual institucional e o corte dos textos (DEC-497 e
  499); "da Clínica", "do Dr." e "de" antes dos nomes (DEC-500).
- **Termos v19 e Política v44** publicados em 24/12 (DEC-494); o aviso às clínicas é do Jean, à mão (DEC-501).
- **Pente fino de 26/12:** o e-mail do próprio sistema não vira aviso e o resumo do dia conta o teste em implantação
  (DEC-503).

## A fila

- A fila (DEC-245; nenhuma Issue sem etapa): #66, o Asaas na produção desde o `sql/205` (DEC-388, #323), com a
  credencial "Asaas" e sem o resto do sandbox nos workflows e no mapa (DEC-390) nem a reserva do sandbox nos nós Code
  (sem o endereço do banco, nada vai ao Asaas, DEC-391), e com o teste de R$ 5 e a nota fiscal ainda abertos. A agenda por médico com o
  Reservio fica na fila até uma clínica precisar (DEC-382). A #89 e a #167 acompanham todas. Tudo o que falta, também o
  que o Jean faz à mão, mora só na saas-standards#88 (ADR 0024), que só o orquestrador escreve.
