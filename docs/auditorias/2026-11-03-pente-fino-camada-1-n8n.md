# Pente fino da camada 1: n8n (os workflows), 03/11/2026

O prompt é o [`docs/pente-fino/1-n8n.md`](../pente-fino/1-n8n.md), com as 4 regras do
[`pacotes.md`](../mapa/pacotes.md): só bug, nada novo, não trocar o que funciona, nenhuma Issue.

## Base

- `rxsync-sistema`: `f2704cc` (a `main` de 03/11/2026, logo depois do pedido de cópia nova do n8n em
  `.github/backup-agora`). A Action "Cópia diária do n8n" rodou nesse commit e respondeu "Nada mudou no n8n": os
  arquivos de `n8n/` são os mesmos do n8n de produção.
- `rxsync`: `12a3e30` (a `main` de 02/11/2026). Esta camada não mexe no site; o painel foi lido só para conferir o que
  ele espera do workflow 24 (`painel/fonte/11_conta.js`).
- Testes: Postgres 16 local, banco-modelo montado do zero. A bateria inteira (`node scripts/rodar_testes.mjs`) passou
  **antes** de qualquer mudança (nada já falhava).

## Como foi a leitura

Os **33 workflows** (o 42 fica de fora, DEC-153), com os **1.114 nós**, foram lidos **por inteiro**, nó por nó, na ordem
de peso do roteiro (10, 30, 31, 24, 11, 32, 12, 25, 23, 03 e depois os outros). Cada arquivo foi convertido num texto
legível (nome, tipo, credencial, tratamento de erro, o código ou o SQL inteiro, os parâmetros e as ligações) e lido do
começo ao fim. Nada foi lido por amostragem.

Uma observação sobre o 12: o mesmo bloco de código compartilhado (o adaptador do Reservio, com cerca de 36 mil letras)
aparece em 4 nós ("Executar ação", "Sincronizar", "Agenda do Reservio" e "Levar ao Reservio"). Ele foi lido por inteiro
uma vez; nas outras 3 cópias, conferi por comparação exata que o texto é idêntico (o `verificar.mjs` também confere, #82)
e li por inteiro o que vem depois do bloco em cada nó.

Uma dúvida tirada no código do próprio n8n: o "Esperar 20 segundos" do 52 e o "Aguardar" do 10 guardam só o número, sem a
unidade. No nó Wait 1.1 (o que eles usam), a unidade padrão é **segundos** (o `Wait.node.ts` do n8n), então os dois esperam
20 s e 1 s, como o mapa diz. Não é bug.

**Nenhuma peça ficou sem ler.**

| Workflow | Nós | Resultado |
| --- | --- | --- |
| 00 Aplicar SQL | 19 | sem bug |
| 01 Alerta de erro | 7 | sem bug |
| 02 Avisos | 16 | sem bug |
| 03 Limpeza de dados | 20 | sem bug |
| 04 Central do administrador | 32 | sem bug |
| 05 Coleta da central | 15 | sem bug |
| 06 Assistente da Central | 23 | sem bug |
| 10 IA de atendimento | 132 | sem bug; D-01 (aviso interno com dado do paciente: opção A, DEC-194) |
| 11 Lembretes e fila de espera | 36 | sem bug |
| 12 Integração de agenda | 33 | **B-02** |
| 13 Assistente do dono | 61 | sem bug próprio (o B-02 também o atingia) |
| 14 Relacionamento | 23 | sem bug |
| 20 Cadastro | 21 | **B-03** |
| 21 Liberar onboarding | 9 | sem bug |
| 22 Receber onboarding | 24 | sem bug |
| 23 Conexão e go-live | 71 | sem bug |
| 24 Painel do cliente | 96 | **B-01** |
| 25 Controle do teste grátis | 58 | sem bug |
| 26 API para extensões | 17 | sem bug (o B-02 também o atingia) |
| 27 Avisos de eventos | 12 | sem bug |
| 28 Envio de mensagens | 18 | sem bug |
| 29 Entrada do painel | 15 | sem bug |
| 30 Cobrança Asaas | 71 | sem bug |
| 31 Gestão de assinantes | 81 | sem bug |
| 32 Pagamento das consultas | 33 | sem bug |
| 40 Mini teste | 31 | sem bug |
| 41 E-mail e formulário | 28 | sem bug |
| 43 Demonstração por link | 12 | sem bug |
| 50 Busca de leads | 9 | sem bug |
| 51 Disparo | 12 | sem bug |
| 52 Respostas e IA | 32 | sem bug |
| 53 Rotinas e medição | 17 | sem bug |
| 54 Números de WhatsApp | 30 | sem bug |
| **Total** | **1.114** | 3 bugs, 1 decisão |

Em todos: o `errorWorkflow` aponta para o 01 (o 01 não tem, por ser ele mesmo); os webhooks abertos conferem a origem, a
assinatura ou o token como o mapa diz; as credenciais pelo nome estão nos lugares certos (`Asaas Sandbox` só no Asaas da
RXSync, no 24, 25, 30 e 31; a `Evolution API` geral só onde o `CLAUDE.md` permite, incluindo a senha do `/notificar`;
`Chatwoot - Admin` no 23, 25, 31 e 28, este de propósito e documentado); toda `$('Nome')` aponta para um nó que roda
antes; as rotinas por horário guardam no banco o que já fizeram (`estado_workflows`, reservas e marcas de envio).

## Resultado

**3 bugs**, todos provados por um teste que falha antes e passa depois, e corrigidos com a menor mudança possível (o
`id` e os nomes dos nós não mudam). **1 decisão do Jean** (D-01): ele escolheu a opção A no PR, aplicada no workflow 10
(DEC-194), também com teste.

| # | Onde | Pacote | O que acontecia | Correção | Prova |
| --- | --- | --- | --- | --- | --- |
| B-01 | 24, nó "Achar pelo token" | P09 Painel da clínica | Conta › Plano e pagamento nunca mostrava a Implantação completa (o valor e até quando vai o suporte) | 3 campos na lista do `assin` | cenário `24_assinatura_implantacao_completa` |
| B-02 | 12, ligações do "Gravar (24)" | P05 Integração de agenda | Com o Reservio ligado, o 24 não recebia a resposta do 12 ao criar, mudar ou cancelar uma consulta | ligações do "Gravar (24)", do "Token recusado (24)?" e do "Notificar (token recusado, 24)" | regra nova no `verificar.mjs` |
| B-03 | 20, nó "Montar linha" | P11 Cobrança e assinatura da RXSync | Aceite repetido no mensal, com a cobrança já criada, gravava a Implantação completa de quem a recusou; o 30 cobraria R$ 999 | a escolha gravada no cadastro vale (vazio = não quis) | cenário `20_f01_sem_implantacao_mantida` |

### B-01: Conta › Plano e pagamento nunca mostrava a Implantação completa

- **Onde:** workflow 24, nó "Achar pelo token". Ele monta o `assin` (os dados da assinatura que só o servidor usa) com uma
  lista fechada de campos do cadastro, e essa lista não tinha `implantacao_completa`, `valor_setup` nem
  `implantacao_suporte_ate`. O "Preparar assinatura" (`assinatura_ver`) lê esses três campos do `assin`: saíam sempre
  vazios.
- **O que o sistema promete:** a DEC-182 (o serviço com 1 ano de suporte no WhatsApp, guardado em `implantacao_completa`
  e `implantacao_suporte_ate`, `sql/083`) e o próprio painel: `painel/fonte/11_conta.js` mostra "Implantação completa:
  suporte no WhatsApp até …" e, no teste grátis, "Geramos o pagamento do plano … mais a Implantação completa de R$ …,
  uma única vez" (o comentário diz "o servidor manda quando a clínica tem").
- **O que acontecia:** as duas frases nunca apareciam. No teste grátis, a tela dizia só o valor do plano, e o 30 cobra a
  Implantação completa junto (`taxa_valor`): a clínica via um valor menor do que o cobrado.
- **Prova:** `scripts/cenarios/24_assinatura_implantacao_completa.json` (a clínica com a Implantação completa abre
  Plano e pagamento). Antes: `"valor_setup":""` e `"implantacao_suporte_ate":""`. Depois: os dois com o valor do cadastro.
- **Correção:** os três campos entram na lista do `assin` (um comentário diz por quê).

### B-02: com o Reservio ligado, o 24 não recebia a resposta do 12

- **Onde:** workflow 12, caminho "Quando chamado (24 ou IA do 10)": o "Gravar (24)" mandava para dois nós ao mesmo tempo, o
  "Token recusado (24)?" e o "Resposta ao 24".
- **O que o sistema promete:** o `atendimento.md` (linha do 24 → 12): a resposta volta ao 24 ("Agenda Postgres") com o
  `aviso_reservio` ou com `erro: reservio` e os horários livres, para a tela mostrar o motivo. A regra do próprio
  repositório (DEC-148, testada num n8n 2.44.6, e o `verificar.mjs` no 13): **um sub-workflow devolve o que sai do último
  nó que roda**; por isso, nenhum nó desse caminho pode mandar para dois nós ao mesmo tempo.
- **O que acontecia:** na ordem do n8n (`executionOrder v1`, de cima para baixo no desenho), o "Resposta ao 24" rodava
  primeiro e o "Token recusado (24)?" por último. O 24 recebia a saída do IF (ou, no token recusado, a do "Notificar"),
  não a resposta. Com o Reservio ligado, toda consulta criada, mudada ou cancelada pelo painel, pelo assistente de gestão
  (13) ou pela API (26) ficava sem a resposta do 12: o "Agenda Postgres" do 24 não recebia nada para seguir (a tela
  ficava sem resposta) ou perdia o aviso ("Cancele também no Reservio", "Lançada também no Reservio") e, no horário
  recusado, o motivo e os horários livres.
- **Prova:** uma regra nova no `verificar.mjs`, igual à do 13 (DEC-148), para o caminho do "Quando chamado (24 ou IA do 10)":
  nenhum nó manda para dois nós ao mesmo tempo, nenhum responde a webhook e o caminho termina no "Resposta ao 24". Antes,
  a regra acusa o "Gravar (24)" e o fim no "Notificar (token recusado, 24)"; depois, "Tudo certo". O simulador do
  repositório segue as ligações por largura e não reproduz a ordem do n8n; por isso a prova é a regra (como no 13).
- **Correção:** só as ligações: "Gravar (24)" → "Token recusado (24)?"; no sim, "Notificar (token recusado, 24)" →
  "Resposta ao 24"; no não, "Resposta ao 24". O "Notificar" continua com "continuar se der erro", então o "Resposta ao
  24" roda sempre e é o último. Nenhum nó novo, nenhum nome mudou.
- **Para confirmar no n8n de verdade (camada 6):** numa clínica com o Reservio ligado, criar uma consulta pelo painel e
  ver a mensagem "Lançada também no Reservio".

### B-03: o aceite repetido gravava a Implantação completa de quem a recusou

- **Onde:** workflow 20, nó "Montar linha". Depois de a cobrança ser criada no Asaas (F-01, DEC-120), um aceite novo não
  troca o pedido: o nó lê o plano e o ciclo do **cadastro** (`fonte = existente`). A Implantação completa também era lida
  daí, mas com a regra da página antiga ("campo vazio = mensal com implantação", DEC-003): no cadastro, vazio quer dizer
  "não quis".
- **O que o sistema promete:** a DEC-182 (opcional, escolhida numa caixa desmarcada; "o workflow 20 só põe `valor_setup`
  quando a caixa vem marcada") e a F-01 (o aceite novo mantém o primeiro pedido).
- **O que acontecia:** a clínica contrata o mensal **sem** a Implantação completa; o 30 cria a assinatura (sem a taxa);
  antes de pagar, ela aceita de novo (abriu a página outra vez). O 20 gravava `valor_setup = 999` e
  `implantacao_completa = SIM`. O e-mail de comprovante passava a dizer "Implantação completa: R$ 999", e 7 dias depois do
  go-live o 30 criaria a cobrança avulsa da taxa ("tipo taxa": contratado, `valor_setup` maior que zero, sem
  `asaas_taxa_em`).
- **Prova:** `scripts/cenarios/20_f01_sem_implantacao_mantida.json` (contrato mensal sem a Implantação completa, cobrança
  criada, aceite de novo). Antes: o cadastro fica com `valor_setup` 999 e `SIM`. Depois: continua 0 e vazio.
- **Correção:** com a cobrança já criada, vale a escolha gravada no cadastro: `SIM`, ou a linha de antes do `sql/083`
  com `valor_setup` maior que zero; vazio é "não quis". Sem a cobrança criada, nada muda.

## Decisões do Jean

### D-01: o aviso "Aviso de urgência NÃO chegou à clínica" leva o nome do paciente e o motivo

- **Onde:** workflow 10, nó "Notificar (aviso não chegou)". Quando o WhatsApp de avisos da clínica não recebe o
  pedido de urgência ou de atendimento, o aviso interno (Central › Avisos, guardado 90 dias) leva a clínica, o número de
  aviso, **o nome do paciente, o telefone e o motivo** (o resumo da IA, que pode descrever a urgência). O 02 mascara o
  telefone (só os 4 finais), mas o nome e o motivo ficam.
- **Por que é decisão e não bug:** a regra desta camada diz "nenhum dado de paciente em aviso interno", e o 12 já tira o
  dado do paciente do aviso dele (R-11). Mas a DEC-123 manteve este aviso "como antes" de propósito: ele pede ao Jean
  para "avisar a clínica por outro meio", e para isso o nome ajuda.
- **Opções:**
  - **A (recomendada):** tirar o nome e o motivo do aviso; ficam a clínica, o número de aviso, o tipo (urgência ou
    atendimento) e o número da conversa. A clínica já tem o mesmo pedido em Hoje › Precisa de você e a nota na conversa.
    Muda um texto do 10 e o mapa.
  - **B:** manter como está e registrar a exceção numa decisão (o aviso fica 90 dias na Central).
- **Recomendação:** A. O Jean só precisa saber qual clínica avisar e onde ela acha o paciente.
- **Escolha do Jean (no PR): opção A.** Aplicada no mesmo PR, registrada na DEC-194: o nó "Notificar (aviso não chegou)"
  leva a clínica, o número de aviso, o tipo e a conversa ("Conversa: N"), e diz onde a clínica acha o pedido (em Hoje, no
  painel dela, e na nota interna da conversa). O WhatsApp de aviso da clínica e a nota na conversa não mudam (são da
  clínica). Prova: `scripts/cenarios/10_aviso_equipe_nao_saiu_sem_paciente.json`; com o workflow 10 de antes, falha (o
  aviso trazia "Paciente", "Telefone" e "Motivo" e não trazia a conversa); depois, passa. Os outros 6 cenários do
  acionar_equipe continuam passando.

## O que já falhava antes

Nada. A bateria inteira passou antes das mudanças.

## Depois das correções

- `node scripts/verificar.mjs`: "Tudo certo (34 workflows)".
- Os dois cenários novos passam; a bateria inteira (`node scripts/rodar_testes.mjs`) passou: 851 cenários sem falha, os testes avulsos, a publicação, as assinaturas, o VAPID e a trava do e-mail ("Tudo certo"). O cenário do 20 nasceu durante a bateria e foi rodado à parte, com os outros 17 do 20: todos passam; com o workflow 20 de antes, ele falha.
- Nenhuma Issue aberta. O mapa foi atualizado: `painel.md` (Plano e pagamento), `atendimento.md` (24 → 12) e
  `financeiro.md` (a Implantação completa no aceite repetido).

## Retomada de 2026-11-18

Este relatório ficou desatualizado: desde a base (`f2704cc`), mudaram os workflows 02, 04, 06, 10, 12, 13, 23, 24, 26,
29, 31, 32, 40 e 53, e o **43 saiu** (DEC-214). Hoje são **32 workflows com 1.113 nós** (sem o 42). Os nós que entraram
ou mudaram foram lidos por inteiro.

Resultado da retomada no n8n: **1 bug, R-01** (workflow 31: a clínica congelada que a Central encerra nunca era
encerrada nem tinha os dados apagados), corrigido com o cenário `31_congelado_encerrado.json`. Detalhes no
[relatório da retomada](2026-11-18-pente-fino-retomada.md).
