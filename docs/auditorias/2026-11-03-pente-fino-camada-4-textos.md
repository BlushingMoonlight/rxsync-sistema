# Pente fino da camada 4: textos que saem para as pessoas, 03/11/2026

O prompt é o [`docs/pente-fino/4-textos.md`](../pente-fino/4-textos.md), com as 4 regras do
[`pacotes.md`](../mapa/pacotes.md): só bug, nada novo, não trocar o que funciona, nenhuma Issue.

## Base

- `rxsync-sistema`: `31a37c0` (a `main` de 03/11/2026, com o #247), e depois `e756c3b`, o pedido de cópia nova do n8n
  em `.github/backup-agora`. A Action "Cópia diária do n8n" rodou nesse commit e não trouxe nada: os arquivos de `n8n/`
  são os mesmos do n8n de produção.
- `rxsync`: `12a3e30` (a `main` de 02/11/2026). Esta camada não mexe no site; o painel e a Central foram lidos só para
  conferir os nomes dos botões e os caminhos que os textos citam.
- Testes: Postgres 16 local, banco-modelo montado do zero. **Antes** de qualquer mudança, a bateria inteira
  (`node scripts/rodar_testes.mjs`) e os 45 testes de tela do `rxsync` (`node scripts/testes_tela.mjs`) passaram: nada
  já falhava.

## O que foi lido (por inteiro)

As fontes da verdade, primeiro: os **Termos v8** (`termos/2026-11-v8.html`, do começo ao fim, com os 4 anexos), a
**Política de Privacidade v21** (`privacidade.html`, inteira, com o histórico de versões), o dicionário e os caminhos
do `docs/mapa/painel-novo.md`, o método (`docs/front/metodo.md`), a auditoria dos e-mails de 27/10/2026 e a lista
`scripts/caminhos_validos.json`.

Depois, cada texto, na ordem do `docs/mapa/camadas.md` (seção 4). Nada foi lido por amostragem; a versão do banco é a
que está em vigor no banco-modelo (`pg_get_functiondef`), não a do arquivo antigo.

| Peça | Quantos | Resultado |
| --- | --- | --- |
| E-mails dos workflows (os nós que chamam o Resend) com o nó que monta cada um: 01 (1), 02 (1), 04 (2, o texto vem do banco), 20 (2 modelos), 21 (2), 22 (1), 23 (2), 24 (2), 25 (5, com os textos do "Classificar": aviso, fim, pagamento, contrato parado e a jornada do teste), 29 (2, do banco), 30 (3 nós, 7 textos), 31 (5) e o 41 (só recebe) | 27 nós | **T-02** (30), **T-04** (23) |
| E-mails montados no banco: `rx_email_moldura`, `rx_email_visual`, `rx_email_painel_novo`, `rx_central_email`, `rx_painel_email`, `rx_central_codigo_email`, `rx_painel_preparar`, `rx_painel_equipe_convidar`, `rx_conta_exclusao_pedir`, `rx_conta_exclusao_confirmar`, `rx_conta_exclusao_caso`, `rx_painel` (as partes de e-mail), `rx_central_cliente` e `rx_central_clinicas` (as partes de e-mail) | 14 funções | **T-03** |
| Mensagens ao paciente pelo Chatwoot: 10 (resposta da IA, retomada, nota da equipe, avaliação, documento, assistente do dono, link de pagamento), 11 (lembrete, oferta de vaga, vaga repassada, pesquisa), 13 (recado), 14 (retorno, convite para voltar, convite do Google, nas 3 versões sorteadas), 24 (link de pagamento pela equipe), 28 (mensagem da API, vai como a clínica escreveu) | 16 nós | sem bug |
| Mensagens pela Evolution: 10 (aviso à equipe e avaliação baixa), 12 (avisos do Reservio à clínica), 13 (resumo do dia), 51 e 52 (prospecção) | 7 nós | sem bug |
| Textos fixos do banco: `rx_pagamento_mensagem`, `rx_teste_jornada`, `rx_teste_nao_inclui`, `rx_demonstracao_mensagem_pronta`, `rx_prosp_regras_fixas`, `rx_prosp_prompt_base` | 6 | sem bug |
| Avisos internos (`/notificar`) | 83 chamadas em 24 workflows | sem bug (nenhum leva nome, telefone ou motivo de paciente, token ou link com token; os textos indiretos do 24 levam só contagens e o horário de uma consulta, sem quem é) |
| Prompts: 10 (assistente dos pacientes e a retomada), 13 (assistente de gestão), 40 (mini teste do site), 52 (`rx_prosp_prompt_montado` com as regras fixas), 06 (`rx_central_ia_prompt`) | 5 | **T-01** (10) |

Conferências feitas em todos: destino e permissão (e-mail só para o endereço do banco; nada de paciente nos avisos
internos), verdade (valores, prazos de 7 e 15 dias, plano, nome dos botões, contra os Termos e o código), caminhos e
nomes do dicionário, as palavras proibidas do CFM, variáveis que podem sair vazias e o singular e plural. Os caminhos
escritos ("Conta › WhatsApp da clínica") já são conferidos pelo `verificar.mjs` (#219), que passa na `main`; aqui
conferi também os **nomes de botão** citados, que o `verificar.mjs` não confere.

**Nenhuma peça ficou sem ler.**

## Bugs (4, corrigidos, um teste cada)

### T-01 · A assistente dos pacientes sem a proibição clínica no texto fixo

- **Onde:** workflow 10, nó "Agente IA" (o prompt). Pacote **P03**.
- **O que o sistema promete:** Termos v8, cláusula 6.3, (i): a RXSync parametriza a assistente com barreiras que a
  proíbem de "emitir diagnósticos, prognósticos, prescrições, interpretação de exames ou aconselhamento clínico";
  Política v21, 4.3; `docs/lgpd/promessas.md`, linha 24 ("prompt do 10", marcada como cumprida).
- **O que acontecia:** o texto fixo do prompt só proibia interpretar **anexos** e pôr diagnóstico no **briefing**. A
  proibição geral vinha de dois lugares que não garantem nada: as restrições do nicho (`nichos.restricoes_padrao`, uma
  tabela de produção que não está no repositório; uma clínica com `tipo_negocio` sem nicho não recebe nada) e as
  restrições escritas pela própria clínica (que somem quando ela desliga as "regras de linguagem"). A pergunta "posso
  tomar dipirona com esse remédio?" dependia só do modelo.
- **Correção:** uma linha fixa no "ESTRITAMENTE PROIBIDO" do prompt: não dar diagnóstico, prognóstico, prescrição, nome
  ou dose de remédio, orientação de tratamento ou aconselhamento clínico, nem interpretar sintomas, exames, receitas e
  laudos; dizer que quem avalia é o profissional, na consulta, e oferecer agendar (na urgência, segue a regra de
  urgência). Nada mais muda no prompt.
- **A frase não pode barrar o que a clínica cadastrou (pedido do Jean no PR):** do jeito que ficou na primeira versão
  ("não dar nome ou dose de remédio, orientação de tratamento"), a assistente podia recusar a base de conhecimento da
  própria clínica: o preparo de um exame, o jejum, "quem toma AAS suspende 7 dias antes da colonoscopia", os cuidados
  depois de um procedimento. Isso é texto aprovado pelo responsável técnico (Termos, cláusula 9) e que a assistente deve
  repassar (Anexo I, item 1; Anexo IV, "Orientações de preparo"). Por isso a mesma linha diz que repassar as orientações
  cadastradas pela clínica (na base de conhecimento, nas informações adicionais ou nas regras) continua permitido, com as
  palavras da clínica, sem acrescentar nada, sem adaptar ao caso da pessoa e sem interpretar; o que não estiver
  cadastrado fica para o profissional.
- **Teste:** regra nova no `verificar.mjs` (a proibição e a exceção têm de estar no prompt do "Agente IA") e o cenário
  `10_prompt_orientacoes_da_clinica`, que monta o prompt com uma clínica sem nicho, com as regras de linguagem desligadas
  e com o preparo da colonoscopia na base de conhecimento: o prompt traz a proibição, a exceção e o texto da clínica. Para
  o cenário ver o prompt, o simulador ganhou a opção `mostrar_prompt` (monta as instruções do nó de agente; sem ela, nada
  muda nos outros cenários). O cenário falha com o prompt da `main` (falta a proibição e a exceção) e com o da primeira
  versão deste PR (falta a exceção); passa com o novo.
- **Atenção:** muda as instruções da assistente de todas as clínicas (só acrescenta a barreira que os Termos já
  prometem). Vale conferir uma conversa no ambiente de teste depois do Merge (passo 1 do "O que conferir").

### T-02 · E-mail da primeira mensalidade sem a Implantação completa

- **Onde:** workflow 30, nó "Montar e-mail", tipo `contrato`. Pacote **P11**.
- **O que o sistema promete:** DEC-182 e Termos v8, cláusula 11.1: a Implantação completa, quando contratada, é cobrada
  uma única vez, **junto com** a primeira mensalidade. O próprio 30 cria as duas cobranças no Asaas ("Criar taxa").
- **O que acontecia:** o e-mail do contrato mostrava só a mensalidade e o botão "Pagar primeira mensalidade". A cobrança
  da Implantação completa (R$ 999) era criada, mas o e-mail não dizia o valor, o vencimento nem dava o link. O e-mail do
  fim do teste já mostrava as duas.
- **Correção:** o e-mail do contrato ganha a mesma linha do e-mail do teste: "Implantação completa, uma única vez: R$
  999,00 · vencimento …" e o botão "Pagar a Implantação completa", só quando ela foi contratada.
- **Teste:** cenário `30_contrato_email_com_implantacao` (falha com o workflow de antes, passa agora).

### T-03 · A exclusão da conta citava uma cláusula que diz o contrário

- **Onde:** `rx_conta_exclusao_caso` (versão em vigor: `sql/053`), caso "sem go-live" depois de 7 dias do aceite. O
  texto aparece na tela do painel, no e-mail do pedido e no e-mail da confirmação ("Cancelar e excluir a conta").
  Pacote **P09** (e **P11**).
- **O que o sistema promete:** Termos v8, cláusula 11.1, e DEC-182 (a Implantação completa cobrada junto com a primeira
  mensalidade, antes do go-live); o nome do dicionário é "Implantação completa".
- **O que acontecia:** o texto dizia "A taxa de implantação não é devida antes do go-live (cláusula 11.1)". Era verdade
  na regra antiga (a taxa 7 dias depois do go-live); hoje a cláusula citada diz o contrário, e o código (o 30) cobra antes.
- **Correção:** `sql/091`, a função copiada por inteiro, sem essa frase. O resto do texto fica ("Sobre o que já foi
  pago, a nossa equipe fala com você"; até 7 dias, a devolução integral da cláusula 4.8).
- **Teste:** `scripts/cenarios/29_conta_exclusao_texto_teste.sql` (falha na versão de antes, passa com o `sql/091`).

### T-04 · Nome errado do botão de reconectar o WhatsApp

- **Onde:** workflow 23: e-mail "Sua assistente está no ar" ("Montar corpo do e-mail"), e-mail "Seu ambiente de teste
  está pronto", a resposta do `/conectar` para quem ainda não criou a senha e o aviso interno "WhatsApp DESCONECTADO".
  Pacote **P02**.
- **O que o sistema promete:** o botão do painel é "Reconectar ou trocar o número" (Conta › WhatsApp da clínica;
  `painel/fonte/11_conta.js`, dicionário do `painel-novo.md`). O CLAUDE.md pede o mesmo nome do botão no texto.
- **O que acontecia:** os textos citavam o botão “Reconectar” (e o aviso interno, um link "Reconectar ou trocar este
  WhatsApp"), que não existem com esse nome.
- **Correção:** os 4 textos passam a citar "Reconectar ou trocar o número".
- **Teste:** cenário `23_golive_email_botao_reconectar` (falha com o workflow de antes, passa agora).

## Decisões do Jean (2, sem correção; escolhidas no PR, DEC-195)

**Escolha do Jean (03/11/2026):** D-01, opção C, e A até lá; D-02, opção A, na próxima versão da Política. As duas
ficam registradas na DEC-195; nada muda no código, nos Termos nem na Política neste PR.

**D-01 · "Horário comercial" nos Termos e o horário do código.** O Anexo I e a cláusula 10.5 dizem que lembretes e a
retomada de conversa saem "em horário comercial". O código manda o lembrete das 8h às 20h (11) e a retomada das 9h às
20h (10), no fuso da clínica; as mensagens de relacionamento (14) é que saem das 9h às 18h, como os Termos detalham.
- A) deixar como está (20h ainda é horário de atendimento de muitas clínicas);
- B) mudar o código para terminar às 18h;
- C) na próxima versão dos Termos, escrever o horário de cada mensagem (por exemplo, "das 8h às 20h").
- **Recomendação:** C, quando houver outra mudança nos Termos (a regra de não mudar os Termos só por isso vale; até lá,
  A).

**D-02 · Política v21, seção 7, ainda cita "a mensageria interna".** A lista de fornecedores no exterior fala da
"mensageria interna", que era o Telegram; desde a v20 os avisos internos ficam na própria Central e o Telegram saiu da
seção 6. Texto jurídico: muda só com versão nova da Política.
- A) tirar as palavras na próxima versão da Política;
- B) deixar.
- **Recomendação:** A, junto com a próxima mudança da Política.

## O que eu vi e não é bug desta camada

- O teste grátis usa tudo do Gestão (DEC-166), e os Termos 4.11 dizem "conforme o plano que escolheu": a DEC-166 já
  decidiu que os Termos não mudam por isso (o teste dá mais, não menos).
- O e-mail "Cancelamento concluído" que ficou no nó "E-mail de reativação" do 30 é o texto antigo, mas esse ramo nunca
  roda no 30 (só a reativação chega ali); o 31, que manda de verdade, tem o texto novo. É limpeza (camada 8).
- O aviso interno "Teste encerrado" (25) escreve o valor com "/mês" também no anual à vista, e o resumo do dia do 13
  usa "consulta(s)". Textos internos ou de estilo, sem efeito para a clínica.

## Mudanças

| Arquivo | O que muda |
| --- | --- |
| `n8n/10 - Atendimento - IA de atendimento.json` | T-01: uma linha no prompt do "Agente IA" |
| `n8n/30 - Financeiro - Cobrança Asaas.json` | T-02: o "Montar e-mail" do contrato mostra a Implantação completa |
| `n8n/23 - Clientes - Conexão e go-live.json` | T-04: o nome do botão em 4 textos |
| `sql/091_exclusao_conta_sem_taxa_antes_golive.sql` | T-03 |
| `scripts/verificar.mjs` | T-01: a proibição e a exceção têm de estar no prompt |
| `scripts/simular_workflow.mjs` | T-01: a opção `mostrar_prompt` (o cenário vê as instruções do agente de IA) |
| `scripts/cenarios/10_prompt_orientacoes_da_clinica.json`, `30_contrato_email_com_implantacao.json`, `23_golive_email_botao_reconectar.json`, `29_conta_exclusao_texto_teste.sql` | os testes de T-01, T-02, T-04 e T-03 |
| `docs/mapa/atendimento.md`, `financeiro.md`, `clientes.md`, `painel.md`, `painel-novo.md` | o mapa (e o assunto do e-mail do 21, que estava diferente do código) |

Decisão nova só a DEC-195 (as escolhas de D-01 e D-02). As 4 correções cumprem o que os Termos, a DEC-182 e o dicionário
já dizem.

## Testes depois

- `node scripts/rodar_testes.mjs`: tudo certo (banco-modelo com o `sql/091`, **856 cenários**, 853 antes mais os 3 novos,
  nenhuma falha; os testes avulsos de SQL, com o novo `29_conta_exclusao_texto_teste.sql`; publicação e assinaturas).
- `node scripts/verificar.mjs`: tudo certo (34 workflows), com a regra nova da T-01.
- Cada um dos 4 testes novos foi rodado também contra a versão de antes e falhou, como esperado.
- O site não mudou; os 45 testes de tela do `rxsync` passaram na base.

## Retomada de 2026-11-18

Este relatório ficou desatualizado: desde a base (`31a37c0`), entraram os e-mails do congelar, renovar, reativar, da
exclusão a pedido e do encerramento sem o pedido (`sql/093`), os e-mails do painel com `rxsync.com.br/painel/` e sem "o
link antigo" (`sql/100`), o e-mail do 31 com as três planilhas, os avisos novos do 31 (congelamento, desconectar), do 06
e do 13 (caminho trocado), as regras geradas dos lugares das assistentes e as respostas do assistente de gestão para os
ajustes. Os nós de e-mail são hoje 26 (o "reenviar o link" do 24 saiu) e as chamadas ao `/notificar`, 85. A Política
vigente passou à v23.

Resultado da retomada nos textos: **sem bug** (o e-mail do encerramento prometia os dados apagados em 15 dias também
para a clínica congelada, e isso não acontecia: é o R-01 do n8n, corrigido no 31). Detalhes no
[relatório da retomada](2026-11-18-pente-fino-retomada.md).
