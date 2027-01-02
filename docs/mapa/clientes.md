# Clientes (workflows 20 a 29)

[← Mapa](README.md)

A vida da clínica como cliente da RXSync (cadastro, onboarding, conexão do WhatsApp, painel, entrada do painel e teste
grátis) e o plano Enterprise (API, avisos de eventos e envio de mensagens).

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 20 | Clientes - Cadastro | webhook `POST /cadastro` (`contratar.html`) | `cadastro` (inteiro) | `cadastro` | 02 | Resend |
| 21 | Clientes - Liberar onboarding | a cada 10 minutos | `cadastro` | `cadastro` | 02 | Resend |
| 23 | Clientes - Conexão e go-live | webhook `POST /conectar` (`conectar.html` e painel); a cada 5 minutos (go-live); a cada 5 minutos (vigia, DEC-257) | `cadastro`, `faq`, `config_segredos` | `cadastro`, `faq`, `estado_workflows` | 02 | Evolution API, Chatwoot, Resend |
| 24 | Clientes - Painel da clínica | webhook `POST /autoedicao` (painel, workflows 13 e 26) | quase todas as tabelas da clínica | `cadastro`, agenda, médicos, pré-consulta, feriados, documentos e pacientes (`rx_paciente_painel`) | 30 (`/cobrar-agora`), 02 | Asaas, Chatwoot (relatórios), Resend |
| 25 | Clientes - Controle do teste grátis | de hora em hora | `cadastro`, `faq`, `config_segredos` (token do Chatwoot), `termos_versoes` | `cadastro`, `faq`, `termos_avisos` (o aviso de 30 dias dos Termos, DEC-290; desligado, DEC-501); apaga tudo da clínica (`rx_clinica_apagar`: `agendamentos`, `medicos`, `pacientes` e o resto) | 02 | Asaas, Evolution API, Chatwoot, Resend |
| 26 | Clientes - API para extensões | webhook `POST /api` (sistema da clínica Enterprise) | `pacientes`, `agendamentos`, `medicos`, `tipos_consulta`, `respostas_preconsulta`, `cadastro` | `api_uso`, `api_chaves`, `api_envios` (pelas funções) | 24 (`/autoedicao`) | — |
| 27 | Clientes - Avisos de eventos | a cada minuto; webhook `POST /avisos-teste` (receptor de teste) | `avisos_saida`, `avisos_destinos`, `cadastro` | `avisos_saida`, `avisos_teste_recebidos` | 02 | o endereço da clínica (HTTP) |
| 28 | Clientes - Envio de mensagens | a cada minuto | `api_envios`, `cadastro` | `api_envios`, `uso_mensagens`, `clinica_ultimo_envio`, `avisos_saida` | — | Chatwoot |
| 29 | Clientes - Entrada do painel | webhook `POST /painel-entrada` (painel e `conta-excluir.html`) | `painel_*`, `cadastro`, `aceites_documentos`, `conta_exclusoes`, `agendamentos` e `pacientes` ("Baixar meus dados") (pelas funções `rx_painel*` e `rx_conta_exclusao_*`, `sql/042` e `sql/051`) | `painel_usuarios`, `painel_desafios`, `painel_sessoes`, `painel_aparelhos`, `painel_registro`, `aceites_documentos`, `cadastro.chave_interna` (na primeira senha do dono), `conta_exclusoes`, `cadastro` e `central_pedidos_asaas` (na confirmação da exclusão) | 02 | Resend |

## Ciclo de vida da clínica (`cadastro.status`)

```mermaid
stateDiagram-v2
  state "Lead sem aceite" as Lead
  state "Aceite registrado" as Aceite
  state "Em teste" as EmTeste
  state "Aguardando dados" as Aguardando
  state "Em implantação" as Implantacao
  state "Teste encerrado" as TesteEncerrado
  state "Dados apagados" as Apagado
  state "Excluir agora" as ExcluirAgora
  [*] --> Lead: 20 lead
  Lead --> EmTeste: 20 conta_confirmar (criar a conta, DEC-280)
  EmTeste --> Implantacao: 29 conta_minimo (Sobre a clínica)
  Lead --> Aceite: caminho antigo, até a DEC-301
  Aceite --> Pago: 30 1º pagamento
  Aceite --> Cancelado: 25 e 31, 30 dias sem pagar (DEC-121)
  EmTeste --> Pago: 30, pagou antes do go-live
  Implantacao --> Pago: 30, pagou antes do go-live
  Pago --> Aguardando: 21 ou 25, falta Sobre a clínica
  Pago --> Implantacao: 25, falta só conectar
  Aguardando --> Implantacao: 29 conta_minimo (DEC-301)
  Implantacao --> Ativo: 23 go-live (o teste conta daqui)
  Ativo --> Ativo: pagou no teste (30 e 25)
  Ativo --> TesteEncerrado: 25 fim do teste
  Ativo --> TesteEncerrado: 29 exclusão confirmada (teste)
  TesteEncerrado --> Ativo: pagou (30 e 25)
  Ativo --> Suspenso: 31 atraso
  Suspenso --> Ativo: pagou (30 ou 31)
  Ativo --> Cancelado: 31 cancelar_em
  Suspenso --> Cancelado: 31 cancelar_em
  Ativo --> Congelado: Central congelar (DEC-206)
  Congelado --> Ativo: Central reativar
  Ativo --> ExcluirAgora: Central excluir a pedido (DEC-205)
  ExcluirAgora --> Apagado: 31 na hora
  Implantacao --> Cancelado: 31 cancelar_em = hoje (exclusão sem go-live)
  TesteEncerrado --> Apagado: 25 depois de 15 dias
  Cancelado --> Apagado: 31 depois de 15 dias
  EmTeste --> Apagado: 25 parado 30 dias sem conectar
  Aguardando --> Apagado: 25 parado 30 dias sem conectar
  Implantacao --> Apagado: 25 parado 30 dias sem conectar
```

| Origem | Destino | O que passa |
|---|---|---|
| Lead sem aceite | Aceite registrado / Em teste (caminho antigo, até a DEC-301) | 20: o aceite grava `_aceite_termos`, `versao_termos` (pela regra do contrato novo do banco, `aceitas_contrato` da `rx_termos_vigente`, DEC-150: a versão que a pessoa viu, se valer; depois da troca para a v7, a v6 recebe 409 "Os Termos mudaram. Recarregue a página" e nada é gravado; versão inventada vira a vigente), IP e data (`data_aceite` como `AAAA-MM-DD HH:MM:SS`, Brasília, desde a DEC-105; e-mail e aviso mostram `dd/mm/aaaa às hh:mm`), só no aceite: o lead não tem data nem IP de aceite (DEC-254, `sql/119`). `modalidade` = `contratado` ou `teste`. `ativo` começa `NAO`. |
| Lead sem aceite | Em teste (conta nova) | 20, `conta_confirmar` (DEC-280, `sql/136`): o código do e-mail certo cria a conta "Em teste", modalidade `teste`, sem plano nem valores, com o `onboarding_status` "Minimo" (o 21 não manda o formulário longo), o aceite do `conta_pedir` (versão, hora, IP e navegador, no cadastro e em `aceites_documentos`, contexto `cadastro_conta`), o `chave_interna`, o dono do painel e a sessão aberta. O CPF ou CNPJ e o endereço de cobrança ficam para o pagar (CP-4). |
| Lead sem aceite (repetido de uma conta da mesma clínica) | Dados apagados | Central, "Excluir a clínica" (DEC-396, `sql/212` e `sql/213`): com uma conta da mesma clínica (o mesmo telefone, sem o de dígitos todos iguais, ou o mesmo e-mail, pela `rx_cadastro_conta_igual`, que nunca é a clínica interna, DEC-425; o nome não casa sozinho), os dados pessoais saem na hora, como na limpeza do lead parado; a clínica não recebe e-mail e o 31 não pega a linha. Com instância na Evolution, cliente no Asaas ou caixa no Chatwoot, ou sem a conta igual, o lead segue o caminho da clínica de verdade sem o pedido (DEC-205), mas **sem nenhum e-mail**: desde o `sql/233` (DEC-424), quem nunca aceitou os Termos nem criou conta não recebe o "Encerramento da assinatura" (o 04) nem o "Cancelamento concluído" (o 31, pelo nó "Manda e-mail de cancelamento?"). |
| Em teste (conta nova) | Em implantação | 29, `conta_minimo` (DEC-280): o nome da clínica, o que atende, o endereço e os horários gravam o que o formulário antigo gravava (o 22, que saiu na DEC-472: o conteúdo, a `grade_horarios`, o `numero_whatsapp` da conta, a `instancia_evolution` e o `token_conexao`), com o `onboarding_status` "Concluido". Desde a DEC-301 (`sql/151`), pede também o responsável técnico (o nome, o registro no conselho e a declaração) e grava a aprovação do conteúdo (`aprovacao_conteudo`, `data_aprovacao`, `aprovacao_registro`, a cláusula 9.2); vale também para quem está no meio do cadastro antigo ("Em teste" ou "Aguardando dados", sem o onboarding mandado), que dá ali o WhatsApp da clínica quando não o tem. Daí o 23 faz o go-live. Desde a DEC-335 (`sql/180`), o responsável técnico e a declaração são opcionais (dados, a aprovação fica registrada como antes), e o go-live não espera a aprovação. |
| Aceite registrado | Pago | 30: o Asaas confirma o primeiro pagamento (o valor é conferido). Pela Central, "recebido em dinheiro" vai ao Asaas (fila do 31) e o 30 marca quando o aviso chega (DEC-064). |
| Pago / Em teste | Aguardando dados (o pago) / Em teste | 21 (desde a DEC-301): dá a chave do painel (`chave_interna`, se ainda não tem; `rx_token_28`), marca o `onboarding_status` "Minimo" e manda o e-mail "Entrar no painel" (`/painel/#codigo`, a entrada só com o código no e-mail), com os 2 passos: "Sobre a clínica" e "Conectar o WhatsApp" (desde a DEC-338, sem citar a aprovação do responsável técnico, que é opcional, DEC-335). Antes, mandava o link do formulário do `onboarding.html`, que saiu. O "Reenviar o onboarding" da Central manda de novo esse e-mail (`sql/152`). |
| Aguardando dados | Em implantação | 29, `conta_minimo` (desde a DEC-301, o mesmo da conta nova). O formulário antigo e o workflow 22 saíram (DEC-472). O link para conectar vale **7 dias** (o gatilho `rx_conexao_prazo` do `sql/040` dá o prazo, DEC-094). |
| Em implantação | Ativo | 23: o WhatsApp conectou; confere o número conectado (o do Jean e o da Maria não vão ao ar, DEC-314) e grava `inbox_id`, `numero_whatsapp`, `data_golive`, `chave_interna` (se ainda não tem: sorteado no banco, `rx_token_28`, #92), `ativo = 'SIM'` e, no teste, `trial_fim` (go-live + 7 dias ou, com o teste marcado na Central para contar da volta, a volta pela agenda + 7, se for depois; `sql/253`, DEC-451). Liga a FAQ e manda o e-mail "está no ar" com o botão "Entrar no painel" (sem token desde a DEC-097; o primeiro acesso é "Criar senha"; desde a DEC-301, "Entrar só com um código no e-mail", e a conta em teste sem plano escolhe o plano em Conta › Plano e pagamento › "Escolher o plano"). A conta nova só vai ao ar com a aprovação do responsável técnico, no ciclo de 5 minutos e no caminho do link ("Conectou" → "Preparar (link)") (DEC-301; cenários `23_golive_espera_aprovacao_rt`, `23_golive_link_espera_aprovacao_rt` e `23_golive_link_com_aprovacao_rt`). |
| Ativo (teste) | Teste encerrado | 25: depois do `trial_fim`, a partir das 8h, `ativo = 'NAO'` e e-mail de cobrança. Aviso 2 dias antes. Vale igual para a assistente parada só pela desconexão do WhatsApp, com o texto próprio nos e-mails; a pausada de propósito não é avisada nem encerrada (`sql/286`, DEC-502). |
| Teste encerrado | Ativo | 30 marca `Pago`; 25 religa (ou só converte em contrato, se não tinha ido ao ar). Encerrou desconectada: vira contrato e a vigia do 23 liga a assistente quando o WhatsApp reconectar (DEC-502). |
| Pago (em teste, antes do go-live) | Em implantação / Aguardando dados | 25 (desde a DEC-301): pelo `onboarding_status`: "Concluido" vai a Em implantação; "Minimo" (a conta nova que pagou antes do "Sobre a clínica") e o cadastro antigo com o link do 21 vão a Aguardando dados, que o painel abre em "Sobre a clínica"; sem nada disso, fica Pago, para o 21 mandar o "Entrar no painel". Cenários `25_pago_volta_minimo`, `25_pago_volta_concluido` e `25_pago_volta_antigo`. |
| Ativo | Suspenso / Ativo | 31: aviso com 5 dias de antecedência e suspensão com 10 dias de atraso (cláusula 11.7); pagou, volta sozinha. |
| Ativo ou Suspenso | Cancelado | 31: no dia de `cancelar_em` (preenchido pela confirmação da exclusão da conta, DEC-114, ou à mão, inclusive depois de 30 dias de atraso) cancela a assinatura no Asaas, desconecta o WhatsApp e limpa os tokens. |
| Pago, Aguardando dados ou Em implantação (contratado, sem go-live) | Cancelado | Desde o `sql/051` (DEC-114): a confirmação da exclusão grava `cancelar_em` = hoje e `ativo = 'NAO'` e põe o cancelamento da assinatura na fila do Asaas (o 31 faz em até 15 minutos); o 31 conclui na rodada das 8h10. |
| Ativo (teste) | Teste encerrado | Desde o `sql/051` (DEC-114): a confirmação da exclusão encerra o teste no mesmo dia (`trial_fim` = hoje, `ativo = 'NAO'`), com o pagamento do teste em aberto na fila do Asaas; o 25 apaga os dados 15 dias depois. |
| Clínica de teste (interna) | Excluir agora → (linha apagada) | Desde o `sql/086` (DEC-190): Central › Clientes › (a clínica) › Ações › "Excluir a clínica" apaga na hora o que é do banco; desde o `sql/093` (DEC-205), o 04 chama o 31 na hora (antes, às 8h10), apaga a instância e o Chatwoot pelo caminho do "apagar_dados" e tira a linha do cadastro ("Tirar clínica de teste", `rx_clinica_teste_remover`). A clínica de verdade nunca sai do cadastro: o mesmo botão grava `cancelar_em` = hoje. |
| Ativo (contratado, no ar) | Congelado / Ativo | Desde o `sql/093` (DEC-206): Central › Clientes › (a clínica) › Ações, "Congelar" (nível 3, com o combinado): sem cobrança (a assinatura sai do Asaas pela fila), painel fechado (`rx_painel_aberto`), `ativo` = NAO (a IA, os lembretes, o relacionamento, o resumo e a integração param, como na pausa) e o WhatsApp desconectado na hora pelo 31; os dados ficam. 90 dias, renovável; o 31 avisa 7 dias antes, no dia e a cada 7 dias depois, e ela não volta sozinha. "Reativar" volta à situação de antes com uma assinatura nova (fila do Asaas) e o e-mail com o caminho para conectar o WhatsApp no painel. |
| Ativo, Suspenso ou Pago (clínica de verdade) | Excluir agora → Dados apagados | Desde o `sql/093` (DEC-205): "Excluir a clínica" a pedido dela (ela abriu mão dos 15 dias): o banco apaga na hora e o 04 chama o 31 na hora para a Evolution e o Chatwoot; o cadastro e o aceite ficam 5 anos. Sem o pedido, encerra hoje (`cancelar_em` = hoje, `ativo` = NAO) e o 31 desconecta o WhatsApp na hora. |
| Teste encerrado / Cancelado / cadastro parado (Em teste, Aguardando dados ou Em implantação) | Dados apagados | 25 (teste encerrado há 15 dias, contados do encerramento quando ele atrasou, `rx_teste_ultimo_dia`, DEC-502; ou cadastro em teste parado 30 dias depois do aceite sem conectar o WhatsApp; com o teste que conta da volta da clínica, 30 dias depois da volta, DEC-451) e 31 (15 dias depois do cancelamento): aviso na Central (Avisos), depois apagam Asaas, instância, caixas do Chatwoot e todos os dados (`rx_clinica_apagar`). O `cadastro` fica. |

## 20 a 23: do site ao WhatsApp no ar

```mermaid
flowchart LR
  C([aba antiga do contratar]) -.->|409 desde a DEC-301| W20[20 Cadastro]
  C2([criar a conta, CP-3]) -->|conta_pedir e conta_confirmar| W20
  W20 -->|o código de 6 dígitos;<br/>sem a Maria, o e-mail do cadastro novo ao Jean| MAIL[Resend]
  W21[21 a cada 10 min] -->|Entrar no painel| MAIL
  PN([painel: Sobre a clínica]) -->|conta_minimo| W29[29 Painel]
  PC([painel: Conectar o WhatsApp]) -->|QR e estado| W23[23 Conexão e go-live]
  O([onboarding.html e conectar.html<br/>só levam ao painel]) -.-> PN
  W23 <--> EVO[Evolution API]
  W23 --> CWT[Chatwoot<br/>caixas]
  W23 -->|no ar, link do painel| MAIL
  W20 & W21 & W23 --> PG[(cadastro)]
```

| Origem | Destino | O que passa |
|---|---|---|
| `contratar.html` (até a DEC-285) | 20 (`/cadastro`) | O caminho anterior (saiu da página com a DEC-285 e do 20 com a DEC-301: a página antiga aberta recebe 409, "A página de contratar mudou. Recarregue a página para criar a conta.", sem gravar nada; cenário `20_contratar_antigo_recusado`): o lead (etapa 1) e o aceite (`_evento`). Desde a DEC-101 (#70), não há mais a checagem pública do e-mail: pedido com `acao` é recusado, menos as duas do cadastro progressivo (DEC-280); o e-mail repetido é tratado no próprio cadastro. Precisa do cabeçalho `x-rxsync-origem`, do campo-armadilha vazio e de pelo menos 15 s de preenchimento no aceite. |
| `contratar.html` (o criar a conta, desde a DEC-285) | 20 (`/cadastro`), `conta_pedir` e `conta_confirmar` | DEC-280 e DEC-285 (o contratar manda a Política v30, que a `rx_politica_vigente` do `sql/138` aceita, e o `lembrar` falso) (`sql/136`, `rx_conta`): `conta_pedir` com `{nome, email, whatsapp, aceite, versao_termos, versao_politica, aceite_whatsapp, utm_*, origem}` grava o lead como a etapa 1 ("Lead sem aceite"; o e-mail ao Jean e a fila da Maria iguais) e manda o código de 6 dígitos (15 minutos) só ao e-mail digitado; o WhatsApp que já teve teste recebe "Não deu para começar um teste novo com este WhatsApp." (conferido antes do e-mail, igual para qualquer e-mail, e a recusa conta nos limites); o e-mail que já tem conta recebe a mesma resposta na página e um e-mail que diz isso. `conta_confirmar` com `{email, codigo, lembrar}` cria a conta e devolve a sessão do painel. Saem o comprovante, o "Cadastro concluído" ao Jean e o aviso interno (sem dado pessoal). O código só vai no e-mail (`conta_codigos` guarda o bcrypt), e o 20 não guarda as execuções com erro. |
| `contratar.html?indicacao=` (o link de indicação, DEC-299) | 20, `conta_pedir` e `conta_confirmar` (`sql/149`) | O código vai junto nos `dados`; a `rx_conta_pedir` o guarda no lead (`cadastro.indicacao_recebida`, o primeiro fica) e a `rx_conta_confirmar` cria a indicação (Em teste ou Para conferir). Só vale com a `indicacao_ligada` ou, no Asaas de testes, da clínica de teste da cobrança; código errado não muda nada nem dá erro. |
| 20 | `cadastro` | A conta é achada só pelo e-mail. Linha nova recebe `CLI-` + o próximo número, escolhido no banco com trava (`rx_cadastro_novo`, `sql/045`, #72): dois cadastros ao mesmo tempo recebem códigos diferentes. A conta nasce sem plano e sem preço; os dois entram no "Escolher o plano" do painel (24, `rx_conta_pagar`, DEC-283). Linha que já passou da fase inicial não é alterada. |
| 20 | Resend e 02 | O código de 6 dígitos à clínica e o aviso da conta nova em Vendas. |
| 20 | Resend (ao Jean) | Com a Maria configurada, este e-mail não sai mais (DEC-520, `rx_lead_email_cota`): quem conta ao Jean é ela, e o contato que não chegar a ela em 10 minutos vai pelo e-mail de emergência do 01. O teto de 30 por dia saiu. Sem ela: desde a DEC-254, o cadastro novo (o lead da etapa 1, da primeira vez, e o aceite de quem está na fase inicial) manda um e-mail ao endereço dos alertas da Central (`central_acesso`), com o nome, o telefone, o código e o passo. Desde a DEC-261, também o e-mail, o que a pessoa pediu (o plano e o ciclo), a origem (a campanha), a caixa do WhatsApp e o link da Central: o lead em `central/#leads/c-<código>` (desde o `sql/124`) e, no aceite, a ficha em `central/#clientes/<código>`. Só este e-mail interno leva dado pessoal. |
| 21 | `cadastro` e Resend | Para `status` Pago ou Em teste do caminho antigo, ainda sem o "Entrar no painel": dá a `chave_interna`, marca o `onboarding_status` "Minimo" e manda o e-mail (DEC-301); o pago vai a "Aguardando dados", e o teste segue "Em teste". A conta nova já nasce com o painel e não passa por aqui. Pula a clínica interna. |
| `onboarding.html` | nenhum (desde a DEC-301) | A página só leva ao painel (sem script). O workflow 22, que recebia o formulário dela, saiu na DEC-472. |
| painel (e o `conectar.html` até a DEC-301, que hoje só leva ao painel) | 23 (`/conectar`) | A clínica sai da `rx_conexao_achar` (`sql/040`, DEC-094): pelo `token_conexao`, só com o link no prazo (7 dias antes do go-live, 4 horas depois de pedido); pelo token do painel, só `testar` e `whatsapp` (a folga da transição, que aceitava o token da conexão vencido nessas duas, saiu no `sql/041`). Desde a DEC-097: com a sessão do painel (cabeçalho `x-rxsync-painel`, `rx_painel_token`), valem também `qr` e `status` (o botão "Reconectar ou trocar o número" dentro do painel, o nome que os e-mails e avisos do 23 citam desde o pente fino da camada 4, T-04; cenário `23_golive_email_botao_reconectar`); pelo link de conexão, **depois do go-live o código não sai** ("Pode mostrar o código?" → "Responder (só pelo painel)"), só o "conectado". `qr` e `status` (cria a instância na Evolution com o `chatwoot_token`, devolve o QR só com o WhatsApp desconectado), `testar` (ambiente de teste no site) e `whatsapp` (volta a atender pelo WhatsApp; desde a DEC-351, com o WhatsApp fora do ar, a resposta leva `desconectado: true` e diz o caminho: só com o estado real da Evolution, `close` ou `connecting`; o dono reconecta em a tela Hoje, botão "Reconectar" (DEC-352; antes, Conta › WhatsApp da clínica) e, ao conectar, ela volta sozinha; a equipe pede ao dono da conta. O papel vem do `rx_painel_papel` no "Ler cadastros (link)"; cenários `23_voltar_com_whatsapp_caiu`, `23_voltar_com_whatsapp_caiu_equipe` e `23_voltar_evolution_sem_resposta`). O 23 não guarda execuções (nem as que dão certo, nem as com erro). A clínica vem do `token_conexao`. |
| 23 (`qr`, `status` e `qr_nao_veio`, DEC-243) | Evolution API, painel, Alertas | Sem o código ainda (a Evolution responde só `{"count": 0}` enquanto gera, ou dá erro: o "Pegar QR" segue com o erro, em até 20 segundos), o 23 responde `"status": "gerando"`, nunca um código vazio. O painel continua perguntando a cada 4 segundos; depois de uns 45 segundos sem nenhum código, ele manda `qr_nao_veio` (só o dono, `sql/116`, e só pela sessão do painel: o link de conexão recusa): o "Notificar (código não veio)" manda o alerta ao Jean, e o painel diz à clínica que a RXSync foi avisada e que as mensagens dos pacientes continuam no WhatsApp da clínica. O `conectar.html` (antes do go-live) segue perguntando, sem o aviso. Cenários `23_conexao_painel_qr_gerando`, `23_conexao_painel_qr_nao_veio` e `23_conexao_link_qr_nao_veio_recusado`. |
| 23 (`qr` e `status`, DEC-251) | Evolution API, painel | O "Reconectar ou trocar o número" mostra o código direto, sem religar antes. Com a conexão travada (`connecting`), só na ação `qr` (o toque do dono; nunca no `status` de 4 em 4 segundos, que apagaria o código na tela), o "Sessão travada?" leva ao "Desfazer a sessão travada" (o logout da Evolution, e o "Esperar a limpeza da sessão", 3 segundos, antes do código; se ela recusar, só a saída de erro corre (DEC-540): o "Religar para desfazer", o "Esperar a conexão abrir", 5 segundos, e o "Desfazer de novo"; se falhar outra vez, segue para o código e, sem ele, o `qr_nao_veio`). Com `numeros: true` (o painel no celular da clínica), o "Pegar QR" (e o "Criar instância") manda o número da clínica (`numero_whatsapp`, só dígitos, com o 55), e a resposta traz o `codigo_numeros` e o `final_numero`; sem o número no cadastro, `sem_numero` e o QR. O link do onboarding (`conectar.html`) passa pelo mesmo caminho antes do go-live. Cenários `23_conexao_painel_qr_sessao_travada`, `23_conexao_link_qr_sessao_travada`, `23_conexao_painel_status_numeros`, `23_conexao_painel_criar_numeros`, `23_conexao_painel_qr_sessao_travada_recusada`, `23_conexao_painel_status_travada_sem_logout`, `23_conexao_painel_qr_numeros` e `23_conexao_painel_qr_numeros_sem_numero`. |
| 23 (`qr` com o `numero`, DEC-310) | `cadastro`, Evolution API, painel | No "Conectar o WhatsApp" do primeiro acesso, o painel pergunta antes do código "Qual número vai atender os pacientes?" (o WhatsApp do cadastro como sugestão, ou outro) e manda o número escolhido no `qr`. O "Porteiro" aceita o `numero` só no `qr`; o "Ler cadastros (link)" chama a `rx_conexao_numero` (`sql/157`: só o dono, pela sessão, antes do go-live; até 5 pedidos por hora e 10 por dia por clínica; o número e um teste por WhatsApp conferidos) e grava o `numero_whatsapp`; o "Achar cliente" pede o código de números para o número escolhido ou devolve a recusa, com o `campo` ("Responder erro"). O `telefone` (o contato de quem criou a conta) não muda. Cenários `23_conexao_numero_escolhido`, `23_conexao_numero_repetido`, `23_conexao_numero_depois_golive`, `23_conexao_numero_limite`, `23_conexao_numero_equipe` e `23_conexao_numero_sessao_vencida`. |
| 23 (DEC-314) | `cadastro`, `config_segredos`, Evolution API, Central | O número do Jean e o da Maria (a `numeros_reservados` da `config_segredos`, só no banco) nunca viram o WhatsApp de uma clínica (`sql/161`): o "Ler cadastros (link)" recusa no "Conectar o WhatsApp" pela `rx_conexao_numero` ("Este número não pode atender os pacientes."); no go-live, o "Conferir o número" (entre o "Resolver inbox" e o "Dá para ligar?") chama a `rx_golive_numero_reservado` com o número que a Evolution diz estar conectado: reservado, a clínica não vai ao ar e fica um aviso em Alertas da Central, um por dia, sem o número. O gatilho `cadastro_numero_reservado` não grava o número por nenhum outro caminho (fica o de antes, sem erro: o "Sobre a clínica" e o 22 não caem) e recusa ligar uma clínica que já tenha um. Cenários `23_conexao_numero_reservado`, `23_golive_numero_reservado`, `23_golive_numero_comum` e o `23_numero_reservado_teste.sql`. |
| 23 (DEC-315) | `cadastro`, `estado_workflows`, Chatwoot, Central | Conectado não é no ar: o `status` responde `no_ar` (o go-live feito), e o primeiro acesso espera o go-live antes de dizer "A assistente está no ar". No ciclo do go-live, sem a caixa do Chatwoot com o WhatsApp conectado, o "Guardar o go-live parado" (entre o "Dá para ligar?" e o "Ainda não, tenta depois") chama a `rx_golive_parado` (`sql/162`): guarda desde quando e o tipo do motivo (`estado_workflows` 23_golive, nunca o nome das caixas) e, passados 15 minutos, avisa em Alertas da Central, um por dia por clínica; o go-live feito apaga a marca (gatilho `cadastro_golive_limpar`). O 24 lê a marca (`golive_parado`) e o painel diz "A assistente ainda não está no ar" e o que falta. Cenários `23_golive_parado_avisa`, `23_golive_parado_primeira_vez`, `23_golive_nao_conectado_sem_aviso`, `23_conexao_conectado_antes_do_golive`, `23_conexao_conectado_no_ar`, `24_abrir_golive_parado` e `24_abrir_no_ar_sem_golive_parado`. |
| 23 (ciclo de 5 min) | Evolution API, Chatwoot, `cadastro`, `faq` | Para quem está "Em implantação" com instância: conectou → acha a caixa do Chatwoot, liga a clínica e a FAQ, e-mail e aviso em Clientes. **O go-live nunca grava um número diferente do escolhido** (DEC-355): o "Resolver inbox" compara o `ownerJid` com o número escolhido no painel (`numero_cadastro`); outro número, a clínica não vai ao ar, o "Outro número no go-live?" leva ao "Desconectar o outro número (go-live)" e nada é gravado; o mesmo número, vai ao ar com ele; sem ler o número, fica o escolhido. **O dono é avisado uma vez** (DEC-359): depois de desconectar, o "Marcar o aviso (go-live)" cria uma marca por clínica em `estado_workflows` e, só se ela é nova, o "Montar e-mail (outro número no go-live)" e o "Avisar o dono (outro número no go-live)" mandam o mesmo e-mail "Outro número apareceu conectado" do `status`; o aviso corre em série, antes da volta ao laço (Desconectar → Marcar → "Avisar?" → Montar → Avisar → "Ainda não"); o ciclo seguinte, com o outro número ainda conectado, não repete; o "Guardar o go-live parado" apaga a marca quando a conexão fechou e o "Ligar o cliente", quando a clínica vai ao ar; o e-mail do `status`, antes do go-live, cria a mesma marca ("Marcar o aviso (outro número)"; a chave `23_golive_outro_numero` está no `docs/mapa/banco.md`). Cenários `23_golive_outro_numero_nao_liga`, `23_golive_outro_numero_avisa_o_dono`, `23_golive_outro_numero_nao_repete_o_aviso`, `23_golive_outro_numero_aviso_le_o_item_que_chega`, `23_golive_conexao_fechada_apaga_a_marca` e `23_golive_mesmo_numero_grava_o_escolhido`. |
| 23 (`testar`) | Chatwoot, `cadastro` | Cria uma caixa "web widget" de teste, em paralelo: o WhatsApp da clínica continua atendendo (DEC-352). Responde o link do `teste.html` ao painel e, só quando a caixa nasce, manda o e-mail com o link e o aviso à equipe (DEC-620). |
| 23 (`whatsapp`, o antigo "Voltar a atender") | página | Saiu na DEC-398 (15/12/2026): o Porteiro recusa a ação como qualquer outra que não existe ("Ação desconhecida"); cenário `23_whatsapp_saiu`. De 11/12 a 15/12/2026 (DEC-352), não trocava caixa nenhuma: só fechava o teste aberto que sobrasse e devolvia `ok`, para o painel em cache. O `testar` grava só a caixa do teste, o `website_token` e a chave do painel, sem confirmação; nunca o `inbox_id` nem o `ativo`. Antes:  #225, item 22: quem **nunca conectou** o WhatsApp (sem a caixa do WhatsApp e sem go-live) não tem para onde voltar; o "Responder (não voltou)" devolve `ok` e `sem_whatsapp` ("Teste encerrado…"), e o painel deixa de mostrar "Atendendo só no teste". Quem já esteve no ar continua com a resposta de antes (reconectar) |
| 23 (`status` do painel e do link, DEC-352 e DEC-355) | Evolution API, e-mail ao dono | **O número conectado é sempre o da clínica, antes e depois do go-live** (decisões do Jean, 11/12 e 12/12/2026): com o WhatsApp aberto, por qualquer caminho (a sessão do dono ou da equipe, ou o link de conexão do e-mail), o 23 lê o número que leu o código ("Ler o número conectado", o `ownerJid` do `fetchInstances`), o "Conferir o número conectado" compara com o número da clínica (antes do go-live, o escolhido no painel, DEC-310; depois, o do cadastro; DDD e os 8 últimos dígitos) e o "Foi o dono pela sessão?" decide: só o dono **pela sessão do painel** (`_sessao` e o `_papel` dono) e **depois do go-live** troca o número; **sem a sessão (o link de conexão do e-mail, o `_papel` vazio), nunca é dono** (DEC-355). Outro número: "Desconectar o outro número" (o `logout`, na hora), nada do cadastro muda, o "Responder (outro número)" diz que o número se escolhe no painel, antes do código (antes do go-live), ou que trocar o número é só com o dono (depois), e o "Avisar o dono (outro número)" manda o e-mail (moldura da P12; sem a sessão ou antes do go-live, o assunto diz "Outro número apareceu conectado"; o próprio dono pela sessão, antes do go-live, não recebe). Cenários `23_link_sem_sessao_outro_numero_desconecta`, `23_link_sem_sessao_antes_do_golive_outro_numero_desconecta`, `23_link_sem_sessao_antes_do_golive_mesmo_numero_segue`, `23_link_sem_sessao_depois_do_golive_mesmo_numero_reconecta` e `23_dono_antes_do_golive_outro_numero_desconecta`. Sem ler o número, ou sem número no cadastro, não desfaz nada. Para o dono, nada muda. O dono que lê o código com outro número grava o número novo ("Gravar o número novo (dono)"; sem gravar, o "Responder (número não gravado)" diz isso, nunca só "conectado"). A permissão da equipe é a `rx_painel_pode` do `sql/195`. |
| 23 (a vigia, DEC-352) | `cadastro`, aviso ao Jean | **O número antes de religar, sem derrubar ninguém:** o "Mudou a conexão?" lê o `ownerJid` do mesmo `fetchInstances` do motivo e compara com o `numero_whatsapp` (o DDD e os 8 últimos dígitos; sai o `:NN` do aparelho; o `@lid` ou outro formato não compara). Outro número, ou sem ler o número: `numero_duvida`, e a `rx_assistente_conexao_lote` do `sql/195` não religa a assistente parada pela desconexão; a que está respondendo segue. O Jean recebe "Notificar (número diferente)" uma vez (`diferente_avisado`). A vigia nunca desconecta nem para: isso é só do status do painel, quando foi a equipe que leu o código. Sem número no cadastro, não há o que comparar. |
| 23 (vigia de 5 min, DEC-257) | Evolution API, 02, `estado_workflows`, Resend, 24 | WhatsApp de clínica no ar fora há 10 minutos ou mais (3 checagens seguidas; DEC-257: o estado gravado antes, de 10 em 10 minutos, conta 10 minutos por checagem) → Alertas e, desde a DEC-223, o e-mail à clínica "WhatsApp desconectado — (clínica)" (moldura da P12, com o caminho Conta › Assinatura e WhatsApp › WhatsApp da clínica) e a faixa do painel (o 24 lê a marca `clinica` e manda `conta.whatsapp_desconectado`), só com um estado real do WhatsApp (`close` ou `connecting`) e nunca numa queda geral (Evolution sem resposta, ou metade ou mais das clínicas, com pelo menos 3, fora juntas: só o Jean; desde a DEC-385, a conta usa só as clínicas no ar, as que caíram há até 30 minutos e as que caíram numa queda geral (a marca `geral`, refeita a cada checagem): a queda geral longa segue geral, e a clínica que fica fora quando as outras voltam é avisada; cenários `23_vigia_queda_antiga_nao_e_geral`, `23_vigia_queda_presa_ganha_a_marca`, `23_vigia_queda_geral_continua_geral` e `23_vigia_queda_geral_uma_fica`); voltou → Alertas, e a faixa some. O estado de cada clínica fica no banco (`estado_workflows`, #84), não na memória do workflow. Desde a DEC-351, a vigia olha também a clínica no ar com o teste aberto (o `inbox_id` na caixa do teste): antes ela ficava fora e a queda do WhatsApp dela não aparecia (cenário `23_vigia_teste_aberto`). Desde a DEC-386, a vigia deixa de fora a clínica interna (a CLI-000, sem WhatsApp de verdade, e qualquer uma com `interna` = SIM; cenário `23_vigia_sem_a_interna`) e, **enquanto a queda confirmada continuar, manda um lembrete por dia ao Jean** pelo mesmo "Notificar (conexão)" ("⏰ Lembrete: o WhatsApp continua DESCONECTADO"), na primeira checagem entre 9h e 18h de Brasília, todos os dias, nunca no dia do primeiro alerta (o texto diz há quanto tempo, em minutos, horas ou dias; as marcas `avisado_dia` e `lembrete_em`; cenários `23_vigia_lembrete_por_dia`, `23_vigia_lembrete_uma_vez_por_dia` e `23_vigia_lembrete_fora_do_horario`). |
| painel (o "Reconectar ou trocar o número" e o "Conectar") | 23 (`/conectar`, `cadastro`) | Com o WhatsApp aberto, o conectar vai direto ao "Conectou" (a resposta "conectado", sem o `teste_fechado`). O "Fechar o teste ao conectar" (`rx_teste_fechar`, DEC-351) saiu na DEC-398: desde a DEC-352 o teste nunca troca a caixa, e em 15/12/2026 nenhuma clínica tinha o teste aberto. Cenário `23_conectado_sem_fechar_o_teste`. |
| 23 (vigia de 5 min, DEC-331) | `cadastro`, `estado_workflows` | Conectou, responde (`sql/177`): na queda confirmada (a mesma do aviso, só com `close` ou `connecting` e nunca na queda geral), o "Gravar estado da conexão" chama a `rx_assistente_conexao_lote`, que para a assistente (`ativo` NAO, marca `pausa_conexao_em`); na checagem com o WhatsApp aberto, a clínica com essa marca, e só ela, volta (`ativo` SIM). A vigia lê também quem parou pela desconexão. A pausa de propósito (Central, Jean, painel, suspensão, fim do teste, contrato encerrado, a marca `pausa_central_em` do Merge) nunca volta sozinha. Teste `23_conectou_responde_sql177_teste.sql`. |
| 23 (vigia e go-live, DEC-279) | `maria_saida` | Desde o `sql/135`: a queda real da clínica (a mesma do e-mail a ela) põe o `whatsapp.caiu` na fila da Maria, e a volta depois dela, o `whatsapp.voltou`; a `data_golive` gravada põe o `cliente.golive` (com a hora no `conectado_em` desde o `sql/248`, DEC-441). Pelos gatilhos da `estado_workflows` e do `cadastro`, um por queda; o `onboarding.parado` está ligado desde o `sql/191` (DEC-348), e estes três, desde o `sql/251` (DEC-449). |
| 23 (vigia, DEC-252) | Evolution API, 02, `estado_workflows` | Na queda confirmada com a conexão travada (`connecting`), o "Religar a conexão travada" faz o "Restart" da instância (abre de novo pela sessão guardada) **uma vez por queda** (a marca `religou`, zerada quando volta) e o "Notificar (religou)" avisa o Jean; numa queda geral, não religa; com `close`, o "Restart" não serve (a Evolution v2.3.8 o recusa, DEC-386), e desde a DEC-393 vale o connect da linha seguinte; a vigia nunca desconecta. O alerta da queda traz o motivo da última desconexão guardada pela Evolution ("Ler motivo da queda", `/instance/fetchInstances`, só leitura; o "Juntar o motivo" põe o código e a data no texto). A Evolution v2.3.7 só guarda o código quando não volta sozinha (401, 403, 402 e 406); com `connecting`, o texto diz que pode ser de uma queda anterior; sem resposta, o alerta sai sem o motivo. Cenários `23_vigia_travada_religa`, `23_vigia_travada_religa_uma_vez`, `23_vigia_close_nao_religa`, `23_vigia_travada_motivo_antigo`, `23_vigia_motivo_sem_resposta` e `23_vigia_queda_geral_sem_email`. |
| 23 (vigia, DEC-393) | Evolution API, 02, `estado_workflows` | **A queda em `close` sem código desta queda** (nenhum código guardado, ou um de antes dela; a Evolution v2.3.8 desiste de religar depois de uma queda curta de rede e fica em `close` com a sessão guardada): na queda confirmada e não geral, o "Mudou a conexão?" põe a clínica em `retomar` (a marca `retomou`, uma vez por queda); o "Separar quem retomar" pega o `token` da própria instância no `fetchInstances` do "Ler motivo (vigia)" (sem ele, não pede: a marca `retomou_sem_token` e o aviso próprio ao Jean pelo "Separar quem está sem token" e o "Notificar (retomada sem token)", DEC-423); o "Retomar a sessão guardada" faz o `GET /instance/connect` com esse token no cabeçalho `apikey`, sem credencial (**nunca a chave geral**); o "Conferir a retomada" lê só se veio um QR (a resposta não sai dali) e o "Notificar (retomada)" diz ao Jean se ela está abrindo com a sessão guardada, se pediu o QR ou se recusou. O e-mail à clínica e a faixa do painel esperam a checagem seguinte: voltou, sai o "reconectado" ao Jean, que diz que a volta veio depois do connect da vigia (com a hora do pedido; ou que a vigia não pediu o connect por falta do token, e aí a hora não é gravada, DEC-423), e fica a hora em `retomada_voltou_em`; não voltou, a clínica é avisada como antes. O 401 e o 403 desta queda (`precisa_ler`), o 402 e o 406 ficam fora (a sessão foi apagada). Cenários `23_vigia_close_sem_codigo_retoma`, `23_vigia_close_sem_codigo_pede_qr`, `23_vigia_close_retomada_ja_tentada`, `23_vigia_voltou_depois_da_retomada`, `23_vigia_close_sem_token_avisa`, `23_vigia_voltou_sem_token` e `23_vigia_close_nao_religa`. |
| 23 (vigia, DEC-257) | Evolution API, 02, `estado_workflows`, Resend, 24, 05 | A cada rodada, o "Ler motivo (vigia)" (`/instance/fetchInstances`, em texto, um item por clínica) traz o motivo guardado pela Evolution. **O aparelho desfeito pelo WhatsApp** (estado `close` com um 401 ou 403 guardado depois da última vez conectado, a marca `aberto_em`) vira a marca `precisa_ler` e avisa **na primeira checagem**, sem esperar os 10 minutos: o alerta "WhatsApp DESCONECTADO PELO WHATSAPP: precisa reconectar" ao Jean, o e-mail "WhatsApp desconectado pelo WhatsApp: é preciso reconectar — (clínica)" à clínica (também a quem já tinha recebido o e-mail comum da mesma queda) e a faixa do painel com o mesmo texto (o 24 manda `conta.whatsapp_precisa_ler`); nunca religa. A Central mostra o mesmo na ficha (o 05 grava `central_whatsapp.motivo` = `whatsapp`, `sql/120`). O alerta ao Jean traz há quantos minutos está fora. Cenários `23_vigia_desfeito_pelo_whatsapp`, `23_vigia_401_antigo_nao_conta`, `23_vigia_travada_antes_de_10_min` e `24_abrir_whatsapp_desfeito`. |

## 24: painel do cliente

```mermaid
flowchart LR
  PAI([painel/]) --> W24[24 /autoedicao]
  W13([13 assistente]) -->|origem assistente| W24
  W26([26 API]) -->|origem api| W24
  W24 --> P{Porteiro<br/>e token}
  P --> A[abrir e salvar<br/>configurações]
  P --> B[agenda_*]
  P --> C[paciente_*]
  P --> D[indicadores]
  P --> E[assinatura_*]
  A & B & C & D --> PG[(Postgres)]
  D --> CWR[Chatwoot<br/>relatórios]
  E --> ASA[Asaas]
  E -->|pagar o teste ou<br/>escolher o plano| W30[30 /cobrar-agora]
  B -->|link de pagamento| W32[32 Asaas da clínica]
  B -->|com o Reservio| W12[12 Reservio]
  B -->|aviso ao paciente:<br/>remarcou ou cancelou| CWM[Chatwoot<br/>a conversa dele]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel, 13 e 26 | 24 (`/autoedicao`) | `{acao, dados}` com o cabeçalho `x-rxsync-origem`. O Porteiro aceita uma lista fechada de ações e só a sessão do painel (cabeçalho `x-rxsync-painel`; DEC-097 e, desde o `sql/100`, DEC-212: o token que vinha no corpo não é mais lido); o "Ler cadastros" pergunta à `rx_painel_token` qual é a clínica. Desde a DEC-148 (`sql/062`), o 13 e o 26 mandam um código de uso único pedido ao banco (3 minutos, uma vez), com a clínica (`cliente_id`) e quem chama (`origem`: `assistente` = dono, `api`); a `rx_painel_codigo_usar` confere os três. Nada vale: `entrar: true`, e a página volta para a entrada. |
| 24 (`abrir`, `salvar`) | `cadastro` (pela `rx_painel_cadastro_gravar`, `sql/051`) | Abre as configurações (com `papel`: dono ou equipe, DEC-115); salva só os 70 campos editáveis (conteúdo, regras da agenda, `func_*`, pesquisa, relacionamento, assistente do dono), com limite de tamanho e regras de plano (pela `rx_recursos`, que já conta as liberações; a resposta do `abrir` traz `recursos`). Mudou o e-mail: atualiza no Asaas (sem o endereço do Asaas vindo do banco, o cadastro grava igual e só essa troca fica de fora, com a falha na Central, DEC-391). Pedido de ajuda com a agenda vai a Suporte. |
| 24 (`agenda_*`) | `agendamentos`, `grade_horarios`, `grade_medicos`, `medicos`, `tipos_consulta`, `funcoes_medico`, `perguntas_preconsulta`, `feriados_config`, `documentos_recebidos`, `fila_espera` | 36 ações de agenda (lista do Porteiro do 24) (detalhe por tela no [painel.md](painel.md)). Consultas novas ganham paciente; confere grade, conflito e médico com as mesmas funções da IA. Alterações vão a Painel. |
| 24 (`paciente_*`) | `rx_paciente_painel` | 10 ações de Pacientes (painel), só fora do Essencial. |
| 24 (`indicadores`) | Postgres e Chatwoot | Números do período (consultas, cancelamentos, fila, pesquisa, uso) e o resumo de conversas do relatório do Chatwoot. |
| 24 (`assinatura_*`) | Asaas, `cadastro`, Resend, 02 | Só o dono (DEC-115). Ver cobranças, trocar de plano (muda `plano`, `valor_mensal` e a assinatura), desistir do cancelamento (`cancelar_em`), pedidos à equipe e pagar o teste (chama o 30). Cancelar é pelo link por e-mail desde o `sql/051` (DEC-114, workflow 29); o `assinatura_cancelar` só responde "atualize a página". |
| 12, 23, 24, 32 | `rx_painel_pode` | Desde o `sql/051` (DEC-115): antes da ação, o banco diz se a pessoa pode (a equipe não faz o que `rx_painel_acao_nivel` marca como do dono, nem muda os campos de contato e do assistente de gestão no `salvar`). Recusa: a mensagem "Só o dono da conta…". O 24 grava o cadastro só pela `rx_painel_cadastro_gravar`, que confere de novo. |

## 25: controle do teste grátis

```mermaid
flowchart LR
  T([A cada hora]) --> C[Clínicas em teste<br/>menos a interna]
  C --> AV[avisar: 2 dias antes]
  C --> EN[encerrar: passou o trial_fim]
  C --> RE[reativar ou converter:<br/>status Pago]
  C --> PA[parado: 3 dias sem ir ao ar]
  C --> CO[contrato do caminho antigo:<br/>sem pagar, avisa no dia 23 e<br/>confere no Asaas no dia 30;<br/>pago e parado, avisa]
  CO -->|sem pagamento| E31[marca o fim:<br/>o 31 encerra]
  C --> JO[jornada do teste novo:<br/>dia 0 conectar, resumo diário<br/>ou semanal pela clínica]
  C --> AX[avisar exclusão]
  C --> EX[expurgar]
  EX --> FORA[Asaas, Evolution,<br/>Chatwoot, rx_clinica_apagar]
  EX --> CX[sem caixa no cadastro:<br/>a caixa pelo webhook da instância]
  T --> TA[Clínicas com conta sem aviso<br/>da versão nova dos Termos]
  TA --> TE[Resend: aviso de 30 dias, desligado]
  TE --> TG[termos_avisos:<br/>só com o id do envio]
```

| Origem | Destino | O que passa |
|---|---|---|
| 25 | `cadastro` | Só `modalidade = 'teste'` e não interna (fora o aviso dos Termos, abaixo). As ações e e-mails saem a partir das 8h. |
| 25 (aviso dos Termos, DEC-290, `sql/142`) | Resend, `termos_avisos`, 02 | **Desligado** (`termos_aviso_automatico` em NAO, `sql/284`, DEC-501): a reserva volta vazia e nada sai; o Jean avisa à mão. Ligado: "Reservar avisos dos Termos" (`rx_termos_avisos_reservar`): das 8h às 20h, uma rodada por vez, até 40 clínicas com conta por rodada (uma versão aceita, não interna, numa situação de contrato, Q-TSC-2) que ainda não aceitaram a versão mais nova (`termos_versoes`) nem foram avisadas dela, reservadas por 30 minutos, com o e-mail pronto, o dia depois do qual a versão passa a valer (hoje + 30) → "Enviar aviso dos Termos" (Resend, um por vez, com `Idempotency-Key: termos-<versão>-<clínica>-<vale_em>`, a mesma em toda nova tentativa do dia) → "Gravar aviso dos Termos" (`rx_termos_aviso_gravar`: só com o id do Resend a clínica conta como avisada; sem ele, a tentativa e o motivo) → na terceira falha, "Notificar (aviso dos Termos)" em Clientes. A clínica com conta sem e-mail válido vai direto ao "Notificar (aviso dos Termos)", uma vez por versão, só com o código e o motivo. O resto vai na rodada seguinte. |
| 25 (avisar, encerrar, reativar, converter) | `cadastro`, Resend, 02 | Grava `trial_aviso`, `ativo`, `status`, `modalidade = 'contratado'`; e-mails de aviso, de cobrança e de pagamento confirmado; avisos em Clientes. |
| 25 (parado) | 02 | Cadastrou há 3 dias e não foi ao ar: aviso único em Clientes (`parado_aviso`). |
| 25 (e-mails de etapa, DEC-301) | Resend | O contrato parado e o lembrete do dia do cadastro levam ao "Entrar no painel" (`/painel/#codigo`, com o código no e-mail; o painel abre no passo em que a clínica parou), sem o formulário nem o link do e-mail que saíram. |
| 25 (parado, fim do teste) | `maria_saida` | Desde o `sql/135` (DEC-279): o `parado_aviso` e o `trial_aviso` gravados põem o `onboarding.parado` (etapa e dias parado) e o `teste.acabando` (fim do teste e plano) na fila da Maria, pelos gatilhos do `cadastro`; ligados no `sql/191` (o `onboarding.parado`) e no `sql/251` (o `teste.acabando`, DEC-449). |
| 25 (jornada, DEC-166, `sql/068`) | Resend, `estado_workflows` | Só no teste aceito depois do `sql/068` (`_jornada` do "Ler cadastros", `rx_teste_jornada`): no dia 0, às 18h, sem WhatsApp, o e-mail "Conecte o WhatsApp hoje e comece o teste"; do dia seguinte ao go-live até o último dia, depois das 8h, o resumo diário (mensagens, consultas marcadas pela assistente e presenças confirmadas de ontem) ou, na clínica com a frequência semanal (`resumo_teste_frequencia`, DEC-330, `sql/176`, mudada na Central, nas Configurações da ficha), o resumo da semana, quando o período desde o último resumo (ou o go-live) chega a 7 dias, com os números do período e as datas, assunto "Seu teste: o que a assistente fez nesta semana" (a `rx_teste_jornada` devolve a `frequencia` e a `semana`; nenhum código de clínica no 25); um por dia, só quando não há outra ação, gravado depois que o Resend aceita (`rx_teste_jornada_marcar`, `25_jornada`). O aviso do dia 5 e o e-mail do fim ganham os números do teste e o que o plano escolhido não inclui. Durante o teste novo, a `rx_recursos` libera tudo do Gestão (sem o Enterprise). |
| 25 (avisar exclusão, expurgar) | Asaas, Evolution API, Chatwoot, Postgres | Avisa em Sistema; no ciclo seguinte cancela assinatura e taxa, apaga a instância, os contatos da clínica no Chatwoot (menos os protegidos, e só com o token de um administrador do Chatwoot, conferido em `/api/v1/profile`; DEC-149) e as caixas (a do WhatsApp de quem nunca foi ao ar, que não está no cadastro, achada pelo webhook da instância, só quando há uma caixa assim, e nunca a de outra clínica; sem caixa, não chama o Chatwoot; DEC-412; a caixa do teste só com ela no cadastro, sem a `/inboxes/0`; DEC-414), roda `rx_clinica_apagar`, esvazia a FAQ e limpa o cadastro (`status = 'Dados apagados'`). Para adiar, data futura em `expurgo_aviso`. |

## 26 a 28: plano Enterprise

```mermaid
flowchart LR
  SIS([Sistema da clínica]) -->|Bearer rx_...| W26[26 /api]
  W26 -->|rx_api_autorizar| K[(api_chaves<br/>api_uso)]
  W26 -->|paciente_consultar| PG[(pacientes e consultas)]
  W26 -->|agenda e configurações| W24[24 /autoedicao]
  W26 -->|mensagem_enviar| ENV[(api_envios)]
  ENV --> W28[28 a cada min] --> CW[Chatwoot]
  G([gatilho da agenda<br/>10, 24, 28]) --> FILA[(avisos_saida)]
  FILA --> W27[27 a cada min] -->|assinado| SIS
```

| Origem | Destino | O que passa |
|---|---|---|
| Sistema da clínica | 26 (`/api`) | `Authorization: Bearer rx_...` e `{acao, dados}`. O Porteiro confere o formato; `rx_api_autorizar` confere a chave (hash), o plano Enterprise, o cadastro ativo e os limites, e registra o uso. |
| 26 | `pacientes`, `agendamentos` | `paciente_consultar`: por código ou telefone, até 20 pacientes e as 200 consultas mais recentes de cada um. |
| 26 | 24 | 28 ações de agenda e configurações (`configuracoes_ver` = `abrir`, `configuracoes_salvar` = `salvar` com lista fechada de campos, `agenda_*`, `indicadores`), com um código de uso único pedido ao banco a cada chamada ("Pedir código do painel", DEC-148), a clínica da chave e `origem: 'api'`; o 26 não lê mais o token do painel. Conta, assinatura e pagamento nunca. |
| 26 | `api_envios` | `mensagem_enviar` e `mensagem_consultar` (`rx_api_mensagem`): texto até 1.000 letras, paciente pelo código ou telefone, recusa SAIR, 200 por dia (50 nas 2 primeiras semanas), pedido repetido pela `chave` em 24 h. |
| 28 | `api_envios`, Chatwoot, `uso_mensagens`, `avisos_saida` | Das 8h às 20h, 1 por clínica por rodada, até 30 por hora, 90 a 180 s entre mensagens da clínica. Só para quem já tem conversa; enviado pela credencial "Chatwoot - Admin" (a IA pausa como se fosse a equipe). Texto apagado no fim; resultado vira aviso `mensagem_enviada` ou `mensagem_nao_enviada`. |
| Gatilho, 10, 28, 24 | `avisos_saida` | Eventos da agenda, `encaminhado`, `mensagem_equipe`, resultado de envio, `paciente_juntado` e `paciente_excluido`, só para clínica com destino ligado. |
| 27 | endereço da clínica | Até 20 avisos por minuto, corpo assinado no banco (HMAC-SHA256). 2xx = entregue; senão, novas tentativas em 1 min, 5 min, 30 min, 2 h, 6 h e 12 h e desiste com aviso em Alertas. |
| 27 (`/avisos-teste`) | `avisos_teste_recebidos` | Receptor de teste: só aceita aviso da clínica interna, com a assinatura certa e até 5 minutos de diferença. |

## Entrada do painel (workflow 29, DEC-097)

```mermaid
flowchart LR
  PAI([painel/]) -->|entrar, senha, retomar, sair| W29[29 /painel-entrada]
  W29 --> PO{Porteiro}
  PO -->|entrar, senha_pedir, entrar_email| PR[rx_painel_preparar]
  PR -->|código| RE[Resend: código no e-mail do banco] --> EN[rx_painel_envio]
  PO -->|entrar_codigo, senha_nova, retomar, lembranca_usada, sair,<br/>termos_estado, termos_aceitar, equipe_*,<br/>conta_exclusao_*, dados_exportar| RP[rx_painel]
  PO -->|conta_minimo| MI[rx_conta_minimo]
  EX([conta-excluir.html]) -->|conta_exclusao_ver, conta_exclusao_confirmar| W29
  RP -->|exclusão confirmada| TG2[02 Avisos: Clientes]
  RP -->|aviso| RE2[Resend: novo acesso, senha, aparelho bloqueado]
  RP -->|primeira senha| TG[02 Avisos: Painel]
  RP -.sessão.-> PAI
  PAI -.x-rxsync-painel.-> W12[12] & W13[13] & W23[23] & W24[24] & W32[32]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel | 29 (`/painel-entrada`) | `{acao, dados}` com `x-rxsync-origem` e, para sair, a sessão em `x-rxsync-painel`. Lista fechada de 26 ações (desde o `sql/136`, DEC-280, `entrar_email` e `conta_minimo`; desde o `sql/060`, `assistente_estado` e `acessos_recentes`, e o `assistente_pausar` e o `assistente_retomar` saíram com a DEC-338; desde o `sql/081`, `tour_ler` e `tour_marcar`; desde o `sql/082`, `push_chave`, `push_inscrever`, `push_sair` e `push_resumo`; desde o `sql/050`, DEC-113, `termos_estado` e `termos_aceitar`, com a sessão; desde o `sql/051`, `equipe_listar`, `equipe_convidar`, `equipe_remover`, `conta_exclusao_pedir` e `dados_exportar`, com a sessão do dono, e `conta_exclusao_ver` e `conta_exclusao_confirmar`, pelo link do e-mail). O Porteiro tira de `dados` as chaves que começam com "_" e põe o navegador inteiro (`_ua`) no `senha_nova`, no `termos_aceitar` e no `conta_exclusao_confirmar`. |
| 29 | `rx_painel_preparar` | Confere e-mail e senha, os limites e devolve o desafio e o e-mail do código, montado no banco. Desde o `sql/136` (DEC-280), `entrar_email`: só o e-mail e o código, sem senha (a conta nova nasce sem senha); o e-mail sem painel recebe a mesma resposta e conta como tentativa errada; o "Juntar resposta" deixa a resposta do `entrar_email` sempre com as mesmas chaves (`ok`, `desafio`, `mensagem`). |
| 29 | `rx_conta_minimo` (`sql/136`) | `conta_minimo` (DEC-280), pela `rx_painel` e na lista do dono da `rx_painel_acao_nivel`: o mínimo do cadastro progressivo, só o dono, pela sessão, antes do go-live e só na conta que nasceu pelo `conta_confirmar` (o aceite com o contexto `cadastro_conta`); devolve `{ok, proximo: 'conectar'}`. |
| 20, 24, 29 e 04 | `rx_nome_recusa` (`sql/332`) | O nome da clínica que a pessoa escreve ou troca (DEC-569): com endereço de site, e-mail ou o nome da RXSync, a tela mostra o motivo e nada é gravado. O 20 recusa também o e-mail temporário. |
| 29 | Resend | O código e os avisos vão só para `$json.r.email_codigo.para` e `$json.r.email_aviso.para` (o e-mail que está no banco; o `verificar.mjs` confere). Se o código não saiu, `rx_painel_envio` o cancela. |
| 29 | `rx_painel` | Código, senha nova (com os Termos que valem para a clínica, `rx_termos_vigente_clinica`, `sql/050` e `sql/142`), aparelho lembrado, sair e os Termos novos para quem já é cliente (`termos_estado`, `termos_aceitar`, DEC-113). A primeira senha do dono troca o `chave_interna` (a chave interna da clínica) e manda "criou a senha" à Central (Avisos, categoria Painel); a da pessoa da equipe não troca o token. Desde o `sql/051`: a equipe (DEC-115), o pedido e a confirmação da exclusão da conta (DEC-114; o aviso vai na categoria Clientes, pelo campo `categoria` da resposta) e "Baixar meus dados". Ver [painel.md](painel.md). |
| 29 | `rx_painel_tour` (`sql/081`) | O tour do painel por pessoa (`tour_ler`, `tour_marcar`), pela mesma sessão; o "Executar ação" escolhe a função pelo nome da ação (DEC-178) |
| 12, 13, 23, 24, 32 | `rx_painel_token` | Sessão → a chave interna da clínica (`chave_interna`; desde o `sql/100`, DEC-212, só a sessão; as assinaturas com o token saíram no `sql/101`, DEC-213; no 13, pela `rx_painel_cliente`, que devolve só o código da clínica e aceita também o código de uso único do 10, DEC-148). A sessão vale 8 horas, 2 sem uso, e cai quando a pessoa sai, troca a senha, a Central encerra os acessos ou o painel fecha (o 25 e o 31 apagam o token). |

## E-mails no visual novo (entrega 5 do novo front, DEC-156)

Todos os e-mails para a clínica seguem as regras da P12 (onda 6): fonte do sistema (Arial ou Helvetica), 600 px, fundo
branco, o logo em PNG no alto (`assets/email/rxsync-email.png` do site, com "RXSync" ao lado), texto `#15191C`, o
secundário `#4A545A`, o botão feito com tabela na cor da marca (`#0A5148`; o da exclusão da conta, `#B42318`) e o link
na cor da marca. O texto não mudou, só o do e-mail do teste no ar do 23, que citava a "aba Assinatura" (agora "Conta ›
Plano e pagamento"); desde o PR B de 27/10/2026 (S7), a resposta do 23 ao site também diz "Conta › Plano e pagamento".
Os e-mails montados no n8n (20 a 25, 30 e 31) mudaram no próprio workflow; os do banco (o 29 pela `rx_painel_email`, a
Central pela `rx_central_email`) passam pela moldura do `sql/064` (`rx_email_moldura` e `rx_email_visual`, que troca as
cores e faz o botão em tabela sem mudar o texto). Desde o PR B de 27/10/2026 (S14, `sql/065`), os e-mails do 23, do 24, do 31 e os do
banco levam direto a `rxsync.com.br/painel/` (desde o `sql/100`, DEC-212, escrito direto em cada e-mail; a `rx_email_painel_novo` saiu).
O `verificar.mjs` confere todo e-mail (600 px, fonte, logo, cores da lista, sem SVG, sombra ou degradê).

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]. As listas do que já saiu (o histórico) não levam rótulo.

1. **[anotação]** **Três listas de ações do painel.** O Porteiro do 24, o roteamento do 24 e o mapa `PAINEL` do 26 precisam andar
   juntos. O `verificar.mjs` confere as três desde o PR 1 de 22/10/2026 (DEC-140).
2. **[anotação]** **Gatilhos sem intervalo escrito.** "A cada 5 minutos" (23) e "A cada hora" (25) não têm o intervalo no
   parâmetro e dependem do padrão do n8n.
3. ~~**Asaas no sandbox**~~: resolvido no `sql/205` (DEC-388), que passou a chave `asaas_ambiente` a `producao`. O número
   fica, porque outros documentos citam os pontos seguintes pelo número.
4. **[anotação]** **Plano Enterprise da RXSync:** hoje nenhum sistema de fora está ligado à API: o projeto Enterprise que
   usava a API (o do antigo cliente Enterprise) saiu por inteiro em 30/11/2026 (DEC-221). O plano e a API continuam.
5. **[risco aceito, DEC-140]** **Regras de cada campo em dois lugares.** O 24 ("Validar e montar") e a `rx_central_validar` (`sql/029`, Central)
   têm as mesmas regras; mudou uma, muda a outra (decisão I; #82).
6. **[anotação]** **Nos 15 dias do fim do contrato, o painel só baixa e sai** (DEC-131, `sql/059`). O 31 continua apagando o
   `chave_interna` (os workflows 12, 13, 23, 24 e 32 recusam tudo), e a `rx_painel_aberto` aceita a clínica
   "Cancelado" ou "Teste encerrado" só pelo 29: entrar, criar a senha (sem trocar o token nem pedir os Termos), "Baixar
   meus dados" e "Sair". A tela reduzida do painel está no site desde o `rxsync` #76 (22/10/2026): antes dela, a página
   voltava para a entrada sem parar (N-18, corrigido).
7. **[anotação]** **O número do Jean e o da Maria só são conferidos no conectar e no go-live** (DEC-314). A clínica já no ar
   que reconecta outro aparelho pelo "Reconectar ou trocar o número" não passa de novo pelo go-live, e o 23 não lê o
   número conectado nesse caminho; o gatilho do `cadastro` só age quando alguém grava o número. Enquanto ninguém desconecta, o aparelho do número reservado
   continua ligado à instância da clínica parada (a Rúbia não responde, a clínica não está ativa); o aviso em Alertas é o
   que pede a desconexão.
8. ~~**O "Fechar o teste ao conectar" e o `whatsapp` do 23 ficavam por um tempo**~~: saíram em 15/12/2026 (DEC-398), sem
   nenhuma clínica com o teste aberto: o 23 e o 24 não fecham mais o teste, e a `rx_teste_fechar` e a `rx_teste_aberto`
   saíram no `sql/215`.
9. **[anotação, DEC-355]** **A Evolution que não devolve o `ownerJid`:** sem ler o número, a vigia não compara e não religa a
   assistente parada pela desconexão (fechado na dúvida), e o status do painel e o go-live seguem sem comparar; o Jean recebe só o alerta
   de sempre. Os três leem o número do mesmo jeito, no `GET /instance/fetchInstances` da instância: o go-live no "Resolver
   inbox", o status do painel no "Conferir o número conectado" e a vigia no "Mudou a conexão?", todos pelo `ownerJid` (e o
   `owner`, o nome da v1, como reserva), com o `@s.whatsapp.net` e o `:NN` do aparelho tirados; o 24 não lê o número.
   **A documentação oficial não traz o número** (pesquisado de novo em 15/12/2026; a Evolution em uso é a
   `evoapicloud/evolution-api:v2.3.8`, a imagem que a DEC-243 pôs e que o Jean conferiu no Compose da Evolution no Dokploy
   em 04/12/2026, DEC-255; registrada no `docs/inventario.md`): o `GET /instance/connectionState/{instanceName}` devolve só
   o `instanceName` e o `state` (<https://docs.evolutionfoundation.com.br/evolution-api/get-connection-state>); o
   `fetchInstances` está documentado (para a 2.3.7) só com `instanceName`, `status`, `qrcode` e `connectionStatus`, sem
   exemplo (<https://docs.evolutionfoundation.com.br/evolution-api/fetch-all-instances>); a criação da instância recebe o
   `number` e não devolve número conectado (<https://docs.evolutionfoundation.com.br/evolution-api/create-instance>); o
   `CONNECTION_UPDATE` do webhook aparece na lista dos eventos, sem o conteúdo
   (<https://docs.evolutionfoundation.com.br/evolution-api/configuration/webhooks>); as páginas antigas da v2
   (`doc.evolution-api.com/v2/api-reference/...`) seguem fora do ar (404). **O código da versão em uso confirma o
   `ownerJid`** (o repositório oficial, <https://github.com/EvolutionAPI/evolution-api>, a tag `2.3.8`, lido em
   15/12/2026): no `prisma/postgresql-schema.prisma`, a tabela `Instance` tem o `ownerJid` (e o `number`, o `profileName`
   e o `profilePicUrl`; não há `owner`); no `whatsapp.baileys.service.ts`, ao abrir a conexão, a Evolution grava no
   `ownerJid` o número que leu o código (`this.client.user.id`, sem o `:NN`, com o `@s.whatsapp.net`) e manda o mesmo no
   `wuid` do `CONNECTION_UPDATE`; no `instance.controller.ts` e no `monitor.service.ts`, o `fetchInstances` devolve a linha
   inteira da `Instance`, com o `ownerJid`, e o `connectionState`, só o estado. O `number` **não** serve de reserva: é o
   número dado na criação da instância (o do código de números), não o que conectou, e esconderia justamente o outro
   número. Por isso o 23 fica como está. Se o caso aparecer (o `ownerJid` vazio com o WhatsApp aberto), o caminho é
   conferir a resposta do `fetchInstances` daquela clínica (o mesmo nó do 23 que já a lê), sem copiar a chave para fora
   do n8n.
10. **[anotação, DEC-386]** **A clínica interna da RXSync sai da vigia pelo código (`CLI-000`):** ela não tem a marca
   `interna` no cadastro, e marcá-la mudaria a cobrança e os outros workflows que olham a marca. O 23 e o 05 deixam de fora
   a `CLI-000` e qualquer clínica com `interna` = SIM; uma clínica interna nova precisa da marca para ficar fora.

11. ~~**A caixa do WhatsApp nasce antes de ir ao cadastro**~~: resolvido em 16/12/2026 (DEC-412). A caixa continua indo ao
   cadastro só no go-live (DEC-411); na exclusão de quem nunca foi ao ar (o 25, e também o 31: a cancelada e a "Excluir
   agora" que não chegaram ao go-live), sem caixa do WhatsApp no cadastro e com a instância, o "Achar contatos da clínica"
   acha a caixa no Chatwoot só pelo webhook que termina em `/<instância>` (a 1ª regra do "Resolver inbox" do 23, nunca
   pelo nome); só apaga com exatamente uma caixa assim (duas ou mais: nenhuma, e o "Conferir exclusão" diz
   `caixa_ambigua: <ids>`) e recusa a que está no cadastro de outra clínica (o id comparado como número) ou cuja instância
   está também em outro cadastro; o "Tem caixa do WhatsApp?" só chama o "Apagar inbox
   WhatsApp" com uma caixa (antes, `/inboxes/0`); e, desde a DEC-414, o "Tem caixa de teste?" só chama o "Apagar inbox de
   teste" com a caixa do teste no cadastro. O número fica, porque outros documentos citam este ponto.

**Saiu da lista no `sql/100` (DEC-212):** o link antigo do painel (`?t=`), que abria sem senha: o 24, o 12, o 13, o 23 e o 32 só aceitam a sessão (e o código de uso único do 10, do 13 e do 26).

**Saíram da lista no PR B da #191:** a versão dos termos que vinha do navegador (o 20 grava a vigente do banco, N-62).
O dono pelo WhatsApp e a API do Enterprise: desde a DEC-148, o 10 → 13, as
ferramentas do 13 → 24 e o 26 → 24 vão com um código de uso único (N-52).
O link de pagamento que a equipe pede e não sai solta a reserva na hora (item 2 da #139, `rx_pagamento_equipe_soltar`).

**Auditoria "pente fino" de 19/10/2026** (cruzamentos de 20 e 21/10/2026, [`docs/auditorias/`](../auditorias/LEIA-ME.md), DEC-118). A clínica que volta (#159) e o contratado parado (#73) foram resolvidos pela DEC-121: a lista do contrato (`rx_cadastro_campos_contrato`) é zerada ao apagar e ao reaproveitar a linha; o contratado que não pagou recebe e-mail no dia 23 e é encerrado no dia 30 (depois de o 25 conferir no Asaas); quem pagou e parou só recebe avisos. Continua:
- **[risco aceito, DEC-139]** **#160 resolvida no PR 1 de 22/10/2026 (DEC-139):** um aviso e um e-mail por formulário e por go-live (C-03, C-04); o e-mail do link de conexão e o "está no ar" que falham avisam (C-06, C-07); o painel confere o e-mail e guarda os telefones só com dígitos (C-05); a pesquisa pelo recurso dela (C-08); o IP pelo `x-real-ip` no registro do 24 (C-10); o limite da API com trava (C-09); o `/link-pagamento` só aceita o site (N-15). Fica: o `origem` (api, assistente) do 24 ainda vem do corpo, que a página também manda; vale só para a própria clínica marcar uma ação como dela mesma (risco aceito, anotado aqui).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-569](../decisoes.md#dec-569): o nome da clínica é só um nome; o cadastro recusa e-mail temporário; o assunto do convite da equipe é fixo.
- [DEC-567](../decisoes.md#dec-567) · A consulta da equipe sem o "Permitir encaixe" é conferida de novo pelo banco na hora de gravar (o 24 diz se é encaixe)
- [DEC-545](../decisoes.md#dec-545) · O "Conferir exclusão" do 25 roda para cada clínica: as duas do mesmo dia são limpas
- [DEC-548](../decisoes.md#dec-548) · O paciente excluído sai da fila do 28 (`sql/318`)
- [DEC-540](../decisoes.md#dec-540) · Os workflows valem no n8n 2 e no 3; no 23, a saída recusada corre só o caminho de erro
- [DEC-520](../decisoes.md#dec-520) · O e-mail do lead ao Jean só sem a Maria configurada; o teto saiu (`sql/298`)
- [DEC-462](../decisoes.md#dec-462) · O e-mail do contrato parado (25) e o da assinatura mudada no painel (24) saem pelo 33, com a prova do envio; o aviso na Central diz se saiu
- [DEC-451](../decisoes.md#dec-451) · O teste que conta da volta da clínica: o 25 recalcula a volta pela agenda ("Recalcular a volta do teste") e não trata o cadastro como parado, o go-live (23) respeita a data, o painel (24) diz de que dia os 7 dias contam e a retomada (47) espera (`sql/253`)
- [DEC-620](../decisoes.md#dec-620) · Os e-mails do teste (23 e 25): testar de outro celular, e a conversa de teste avisada uma vez só
- [DEC-446](../decisoes.md#dec-446) · O e-mail do go-live (23) diz para testar de um celular que não receba os avisos
- [DEC-443](../decisoes.md#dec-443) · O e-mail do go-live (23) diz para testar de outro celular e a pausa certa, de 12 horas
- [DEC-471](../decisoes.md#dec-471) · Os e-mails do 21, do 23 e do 25 dizem "de" antes do nome da clínica, sem o gênero errado
- [DEC-500](../decisoes.md#dec-500) · Os e-mails do 25 dizem "a assistente da Clínica ...", pela regra única; "WhatsApp de" segue como está
- [DEC-412](../decisoes.md#dec-412) · A exclusão de quem nunca foi ao ar apaga a caixa do WhatsApp achada pelo webhook da instância (o 25 e o 31), nunca a de outra clínica; sem caixa, não chama o Chatwoot
- [DEC-414](../decisoes.md#dec-414) · Sem a caixa do teste no cadastro, o "Apagar inbox de teste" do 25 e do 31 não roda (o "Tem caixa de teste?"; antes, `/inboxes/0`)
- [DEC-411](../decisoes.md#dec-411) · A caixa do WhatsApp só vai ao cadastro no go-live (a CLI-915 fica vazia até lá); saem as caixas de teste que não existem mais (`sql/226`)
- [DEC-376](../decisoes.md#dec-376) · O Pacote C da #265: a coluna `cadastro.token_autoedicao` passa a `chave_interna` (`sql/203`); os workflows 21, 23, 24 e 25 leem e gravam pelo nome novo
- [DEC-019](../decisoes.md#dec-019) · Qual credencial do Chatwoot envia cada mensagem
- [DEC-020](../decisoes.md#dec-020) · Clínica de teste interna dentro da produção
- [DEC-030](../decisoes.md#dec-030) · Campos do Lote 6 entram na API
- [DEC-031](../decisoes.md#dec-031) · Núcleo da API: chave, limites, lista fechada
- [DEC-032](../decisoes.md#dec-032) · Avisos de eventos para o sistema da clínica
- [DEC-033](../decisoes.md#dec-033) · Envio de mensagens pedido pela API
- [DEC-038](../decisoes.md#dec-038) · Fim do teste ou do contrato apaga todos os dados da clínica
- [DEC-039](../decisoes.md#dec-039) · A API não avisa "paciente alterado"
- [DEC-046](../decisoes.md#dec-046) · Token do Chatwoot guardado no banco
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-065](../decisoes.md#dec-065) · Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo
- [DEC-094](../decisoes.md#dec-094) · Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-101](../decisoes.md#dec-101) · Sem checagem pública de e-mail na contratação
- [DEC-105](../decisoes.md#dec-105) · Exclusões do titular ficam no fim do contrato; data do aceite num formato só; vaga da fila limpa
- [DEC-107](../decisoes.md#dec-107) · Termos novos para quem já é cliente: aceite no painel, com data e IP
- [DEC-113](../decisoes.md#dec-113) · Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite
- [DEC-114](../decisoes.md#dec-114) · Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados"
- [DEC-115](../decisoes.md#dec-115) · Equipe no painel: até 3 pessoas, e o que só o dono faz, conferido no banco
- [DEC-121](../decisoes.md#dec-121) · A clínica que volta recomeça limpa; o contratado que para antes do go-live tem destino
- [DEC-149](../decisoes.md#dec-149) · Os contatos da clínica que sai saem do Chatwoot, com proteções; os antigos só com o "pode" do Jean
- [DEC-148](../decisoes.md#dec-148) · Entre os workflows, um código de uso único pedido ao banco; a IA nunca escolhe a clínica; sai a entrada "ações" do 13
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor (os e-mails no visual novo: entrega 5)
- [DEC-159](../decisoes.md#dec-159) · Link antigo do painel (`?t=`): excluído de vez num PR, sem desligar a chave antes
- [DEC-166](../decisoes.md#dec-166) · Teste grátis: libera tudo do Gestão e segue a jornada da P5
- [DEC-170](../decisoes.md#dec-170) · Desmarcar "vista" e desfazer o cancelamento pelo painel, só com o horário livre e no futuro; nenhuma mensagem ao paciente
- [DEC-176](../decisoes.md#dec-176) · O workflow 23 cria a instância ignorando grupos e status (`groupsIgnore`, `readStatus`, `chatwootIgnoreJids`); o ajuste das que já existiam terminou, e a rotina dele saiu (DEC-509)
- [DEC-177](../decisoes.md#dec-177) · Onboarding em listas; o painel fica pronto no fim do onboarding; médicos e tipos criados no Gestão e no teste
- [DEC-178](../decisoes.md#dec-178) · Tour do painel por pessoa no servidor e arquivos à parte no painel
- [DEC-182](../decisoes.md#dec-182) · O 20 grava `implantacao_completa` e só põe `valor_setup` com a caixa marcada (a página antiga continua como era) (a chave de uso único da página saiu na DEC-473)
- [DEC-183](../decisoes.md#dec-183) · O 20 grava o consentimento dos e-mails de novidades (`aceite_novidades`, quando e o texto)
- [DEC-270](../decisoes.md#dec-270) · O cadastro progressivo (CP-1) aprovado: a caixa dos e-mails de novidades sai do cadastro e vai para Conta, desmarcada (substitui em parte a DEC-183)
- [DEC-190](../decisoes.md#dec-190) · O 31 apaga a clínica de teste excluída pela Central ("Excluir agora") e tira a linha; o 20 gravava a origem da campanha (saiu com a DEC-224)
- [DEC-205](../decisoes.md#dec-205) · Excluir a clínica de verdade na hora só a pedido dela; sem o pedido, encerra hoje e desconecta na hora; a Central chama o 31 na hora
- [DEC-396](../decisoes.md#dec-396) · O lead sem aceite repetido de uma conta da mesma clínica sai na hora pela Central, sem e-mail à clínica (`sql/212`); só pelo telefone ou pelo e-mail, e o lead com algo fora do banco segue pelo 31 (`sql/213`)
- [DEC-206](../decisoes.md#dec-206) · Congelar, renovar e reativar; a lista sem as que saíram; o cadastro numa folha só; conversas, agenda e pacientes por e-mail
- [DEC-212](../decisoes.md#dec-212) · O fim do link do painel com token (`?t=`): só a sessão abre o painel; sai o `reenviar` do 24
- [DEC-213](../decisoes.md#dec-213) · O painel antigo sai por inteiro (a página de passagem, o aviso do `?t=` e as assinaturas antigas das funções)
- [DEC-216](../decisoes.md#dec-216) · Os Termos (Anexo II, item 9) passam a citar a agenda e os pacientes no envio pelo Resend, na próxima versão
- [DEC-223](../decisoes.md#dec-223) · Pix fora do Asaas sem atraso nem suspensão (`pagamento_fora_asaas`, `sql/108`; vencimento todo dia 15) e o WhatsApp que cai: faixa no painel e e-mail à clínica
- [DEC-243](../decisoes.md#dec-243) · O código do WhatsApp que não vem no Reconectar: o 23 responde "gerando", o painel espera uns 45 segundos, avisa a RXSync (`qr_nao_veio`, `sql/116`) e diz à clínica o que fazer
- [DEC-251](../decisoes.md#dec-251) · O "Reconectar ou trocar o número" mostra o código direto: com a conexão travada, o 23 desfaz a sessão antes; no celular da clínica, o código de números; o "Reconectar" da faixa já começa
- [DEC-252](../decisoes.md#dec-252) · A vigia religa a conexão travada uma vez por queda (o "Restart"), nunca desconecta; o alerta da queda traz o motivo guardado pela Evolution
- [DEC-261](../decisoes.md#dec-261) · O e-mail do cadastro novo ao Jean com o e-mail, o plano, a origem e o link da ficha
- [DEC-263](../decisoes.md#dec-263) · O cadastro progressivo (o plano) e a retomada de quem parou: e-mail a todos, WhatsApp da Maria a todos
- [DEC-265](../decisoes.md#dec-265) · O plano do cadastro progressivo aprovado: só o código no e-mail no começo, o teste sem cartão (o cadastro parado antes da conta sai aos 12 meses, DEC-539)
- [DEC-257](../decisoes.md#dec-257) · A vigia de 5 em 5 minutos, o alerta com 10 minutos fora e o aparelho desfeito pelo WhatsApp (401 ou 403) avisado na hora, à clínica e ao Jean, na faixa do painel e na Central
- [DEC-254](../decisoes.md#dec-254) · O "Lead sem aceite" sem data nem IP de aceite; o cadastro novo por e-mail ao Jean
- [DEC-267](../decisoes.md#dec-267) · O e-mail do lead ao Jean com o link do lead na Central e o teto de 30 por dia, com um resumo (mudou na DEC-520)
- [DEC-280](../decisoes.md#dec-280) · O cadastro progressivo no servidor (`sql/136`): criar a conta pelo código do e-mail, sem senha e sem plano; um teste por WhatsApp; o mínimo no lugar do onboarding; entrar só com o e-mail e o código
- [DEC-452](../decisoes.md#dec-452) · O limite de 3 avisos à Maria da clínica parada vale depois da entrega (`sql/254`)
- [DEC-450](../decisoes.md#dec-450) · O aviso de clínica parada não se perde quando a primeira entrega à Maria falha (`sql/252`)
- [DEC-348](../decisoes.md#dec-348) · O `onboarding.parado` ligado (`sql/191`): o aviso à Maria de quem parou em "Sobre a clínica" e em "Conectar o WhatsApp"
- [DEC-455](../decisoes.md#dec-455) · O cancelamento pelo painel e a clínica parada vão à Maria (`sql/256`)
- [DEC-279](../decisoes.md#dec-279) · Os avisos das clínicas à Maria (`sql/135`): a implantação parada, o fim do teste, o WhatsApp que cai e volta, o go-live e o cancelamento confirmado pelo painel; hoje, ligados
- [DEC-283](../decisoes.md#dec-283) · O pagar do cadastro progressivo (`sql/137`): a conta em teste sem plano escolhe o plano no painel; o 25 manda escolher o plano no aviso e no fim do teste; o contratar de hoje não muda
- [DEC-472](../decisoes.md#dec-472) · Sai o workflow 22 (Receber onboarding), o do formulário antigo, com a `rx_onboarding_preparar` (`sql/270`)
- [DEC-301](../decisoes.md#dec-301) · O CP-5: quem está no meio do cadastro antigo segue de onde parou (`sql/151`); o 21 libera o painel; o 20 recusa o contratar antigo; o 23 só faz o go-live da conta nova com a aprovação do responsável técnico (também pelo caminho do link); o 25 manda ao "Entrar no painel" e tira do "Pago" pelo `onboarding_status`; o 22 leva a `/painel/#codigo`; o "Reenviar o onboarding" fala do e-mail "Entrar no painel" (`sql/152`)
- [DEC-285](../decisoes.md#dec-285) · O contratar só cria a conta (o D1 e o D2) e o painel abre no primeiro acesso (Sobre a clínica e Conectar o WhatsApp, `sql/138`)
- [DEC-351](../decisoes.md#dec-351) · A vigia da conexão olha também a clínica com o teste aberto; conectou o WhatsApp, o teste fecha; o "Voltar a atender no WhatsApp" com o WhatsApp fora do ar diz o caminho do dono e o da equipe
- [DEC-502](../decisoes.md#dec-502) · O teste que vence com o WhatsApp desconectado encerra na data (`sql/286`); encerrado, sai da vigia do 23 e o lembrete diário para
- [DEC-501](../decisoes.md#dec-501) · O envio automático do aviso dos Termos pelo 25 está desligado: quem avisa é o Jean, à mão
- [DEC-290](../decisoes.md#dec-290) · O 25 manda o aviso de 30 dias dos Termos às clínicas com conta, sozinho, e grava a prova de cada envio (`termos_avisos`); a faixa do painel e o aceite tácito pela data de cada clínica (o envio automático, desligado pela DEC-501)
- [DEC-310](../decisoes.md#dec-310) · O "Conectar o WhatsApp" pergunta qual número vai atender antes do código; o 23 grava o número escolhido (`sql/157`) e pede o código para ele; o teste grátis conta por ele
- [DEC-314](../decisoes.md#dec-314) · O número do Jean e o da Maria nunca viram o WhatsApp de uma clínica: a recusa no conectar, o go-live parado com aviso e o gatilho no `cadastro` (`sql/161`)
- [DEC-315](../decisoes.md#dec-315) · O go-live parado com o WhatsApp conectado avisa em Alertas; o painel só diz "no ar" depois do go-live e diz o que falta (`sql/162`)
- [DEC-330](../decisoes.md#dec-330) · O resumo do teste grátis com frequência por clínica: diário (o padrão) ou semanal, mudada na Central; a CLI-914 no semanal (`sql/176`)
- [DEC-352](../decisoes.md#dec-352) · O WhatsApp da clínica em Hoje e o teste em paralelo: o teste nunca tira a assistente do WhatsApp, e sai o "Voltar a atender no WhatsApp" (o desenho e o código de 11/12/2026: o 23, o 10, o 24, o `sql/195` e o `sql/195`)
- [DEC-355](../decisoes.md#dec-355) · O número conectado é sempre o da clínica, antes e depois do go-live: outro número desconecta e nada é gravado; sem a sessão do painel, nunca é dono; o go-live nunca grava um número diferente do escolhido; a Evolution sem o `ownerJid` fica registrada no ponto de atenção 9
- [DEC-359](../decisoes.md#dec-359) · O ciclo do go-live avisa o dono, uma vez por ocorrência, quando desconecta outro número
- [DEC-402](../decisoes.md#dec-402) · O e-mail do fim do teste (25) mostra o plano com o acento ("Gestão"), pela mesma regra da `rx_plano_nome` (`sql/218`)
- [DEC-398](../decisoes.md#dec-398) · Saem o "Fechar o teste ao conectar" e o `whatsapp` do 23 e o fechar do teste ao abrir o painel no 24 (não há mais teste aberto); as funções saíram no `sql/215`
- [DEC-385](../decisoes.md#dec-385) · A queda de uma clínica só não vira "queda geral": a conta usa só as clínicas no ar ou que caíram há até 30 minutos; a clínica avisada pelo e-mail e pela faixa do painel
- [DEC-386](../decisoes.md#dec-386) · A vigia sem a clínica interna e um lembrete por dia ao Jean, entre 9h e 18h, enquanto a queda continuar
- [DEC-393](../decisoes.md#dec-393) · A vigia pede o connect da Evolution uma vez por queda em `close` sem código, com o token da própria instância (nunca a chave geral), antes de avisar a clínica; a volta fica registrada
- [DEC-423](../decisoes.md#dec-423) · A vigia avisa o Jean quando não pede o connect por falta do token da instância, e o "reconectado" diz se a volta veio depois do connect
- [DEC-391](../decisoes.md#dec-391) · O 24 e o 25 sem a reserva do sandbox do Asaas da RXSync: sem o endereço vindo do banco, o painel abre igual, o salvar grava o cadastro e só a troca do e-mail de cobrança no Asaas fica de fora (a falha vai aos avisos de falha da Central, uma por clínica, com o pedido da troca à mão; o próximo salvar dela com o endereço de volta manda o e-mail ao Asaas de novo e fecha a falha, `sql/208`), a clínica sem cliente no Asaas abre Plano e pagamento, e o resto do 24 que chamaria o Asaas (as cobranças, a troca de plano) para com erro, com o aviso de falha na Central; no 25, só o expurgo e a conferência do contrato ficam para a próxima rodada, a falha vai aos avisos de falha da Central e os e-mails do teste seguem, os do fim do teste (o aviso e o "Seu teste terminou", com ou sem plano) sem a frase do link de pagamento; a `rx_clinica_apagar` limpa a clínica de teste da cobrança apagada (`sql/207`)
