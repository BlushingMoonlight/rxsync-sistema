# Clientes (workflows 20 a 29)

[← Mapa](README.md)

A vida da clínica como cliente da RXSync (cadastro, onboarding, conexão do WhatsApp, painel, entrada do painel e teste
grátis) e o plano Enterprise (API, avisos de eventos e envio de mensagens).

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 20 | Clientes - Cadastro | webhook `POST /cadastro` (`contratar.html`) | `cadastro` (inteiro) | `cadastro` | 02 | Resend |
| 21 | Clientes - Liberar onboarding | a cada 10 minutos | `cadastro` | `cadastro` | 02 | Resend |
| 22 | Clientes - Receber onboarding | webhook `POST /onboarding` (`onboarding.html`) | `cadastro` | `cadastro`, `grade_horarios`, `faq` | 02 | Resend |
| 23 | Clientes - Conexão e go-live | webhook `POST /conectar` (`conectar.html` e painel); a cada 5 minutos (go-live); a cada 10 minutos (vigia) | `cadastro`, `faq`, `config_segredos` | `cadastro`, `faq` | 02 | Evolution API, Chatwoot, Resend |
| 24 | Clientes - Painel do cliente | webhook `POST /autoedicao` (painel, workflows 13 e 26) | quase todas as tabelas da clínica | `cadastro`, agenda, médicos, pré-consulta, feriados, documentos e pacientes (`rx_paciente_painel`) | 30 (`/cobrar-agora`), 02 | Asaas, Chatwoot (relatórios), Resend |
| 25 | Clientes - Controle do teste grátis | de hora em hora | `cadastro`, `faq` | `cadastro`, `faq`; apaga tudo da clínica (`rx_clinica_apagar`) | 02 | Asaas, Evolution API, Chatwoot, Resend |
| 26 | Clientes - API para extensões | webhook `POST /api` (sistema da clínica Enterprise) | `pacientes`, `agendamentos`, `medicos`, `tipos_consulta`, `respostas_preconsulta`, `cadastro` | `api_uso`, `api_chaves`, `api_envios` (pelas funções) | 24 (`/autoedicao`) | — |
| 27 | Clientes - Avisos de eventos | a cada minuto; webhook `POST /avisos-teste` (receptor de teste) | `avisos_saida`, `avisos_destinos`, `cadastro` | `avisos_saida`, `avisos_teste_recebidos` | 02 | o endereço da clínica (HTTP) |
| 28 | Clientes - Envio de mensagens | a cada minuto | `api_envios`, `cadastro` | `api_envios`, `uso_mensagens`, `clinica_ultimo_envio`, `avisos_saida` | — | Chatwoot |
| 29 | Clientes - Entrada do painel | webhook `POST /painel-entrada` (painel) | `painel_*`, `cadastro`, `aceites_documentos` (pelas funções `rx_painel*`, `sql/042`) | `painel_usuarios`, `painel_desafios`, `painel_sessoes`, `painel_aparelhos`, `painel_registro`, `aceites_documentos`, `cadastro.token_autoedicao` (na primeira senha) | 02 | Resend |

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
  [*] --> Lead: 20 lead
  Lead --> Aceite: 20 aceite contratado
  Lead --> EmTeste: 20 aceite teste
  Aceite --> Pago: 30 1º pagamento
  Pago --> Aguardando: 21 manda o link
  EmTeste --> Aguardando: 21 manda o link
  Aguardando --> Implantacao: 22 formulário
  Implantacao --> Ativo: 23 go-live
  Ativo --> TesteEncerrado: 25 fim do teste
  TesteEncerrado --> Ativo: pagou (30 e 25)
  Ativo --> Suspenso: 31 atraso
  Suspenso --> Ativo: pagou (30 ou 31)
  Ativo --> Cancelado: 31 cancelar_em
  Suspenso --> Cancelado: 31 cancelar_em
  TesteEncerrado --> Apagado: 25 depois de 15 dias
  Cancelado --> Apagado: 31 depois de 15 dias
  EmTeste --> Apagado: 25 parado 30 dias sem conectar
  Aguardando --> Apagado: 25 parado 30 dias sem conectar
  Implantacao --> Apagado: 25 parado 30 dias sem conectar
```

| Origem | Destino | O que passa |
|---|---|---|
| Lead sem aceite | Aceite registrado / Em teste | 20: o aceite grava `_aceite_termos`, `versao_termos`, IP e data. `modalidade` = `contratado` ou `teste`. `ativo` começa `NAO`. |
| Aceite registrado | Pago | 30: o Asaas confirma o primeiro pagamento (o valor é conferido). Pela Central, "recebido em dinheiro" vai ao Asaas (fila do 31) e o 30 marca quando o aviso chega (DEC-064). |
| Pago / Em teste | Aguardando dados | 21: gera o `token_onboarding` (vale 7 dias) e manda o link do `onboarding.html` por e-mail. |
| Aguardando dados | Em implantação | 22: grava o conteúdo da assistente, a grade e a FAQ, cria `instancia_evolution` e `token_conexao` (28 caracteres sorteados no banco, nó "Sortear token de conexão", `rx_token_28`; antes `Math.random`) e manda o link do `conectar.html`, que vale **7 dias** (o gatilho `rx_conexao_prazo` do `sql/040` dá o prazo, DEC-094). |
| Em implantação | Ativo | 23: o WhatsApp conectou; grava `inbox_id`, `numero_whatsapp`, `data_golive`, `token_autoedicao`, `ativo = 'SIM'` e, no teste, `trial_fim` (go-live + 7 dias). Liga a FAQ e manda o e-mail "está no ar" com o botão "Entrar no painel" (sem token desde a DEC-097; o primeiro acesso é "Criar senha"). |
| Ativo (teste) | Teste encerrado | 25: depois do `trial_fim`, a partir das 8h, `ativo = 'NAO'` e e-mail de cobrança. Aviso 2 dias antes. |
| Teste encerrado | Ativo | 30 marca `Pago`; 25 religa (ou só converte em contrato, se não tinha ido ao ar). |
| Ativo | Suspenso / Ativo | 31: aviso com 5 dias de antecedência e suspensão com 10 dias de atraso (cláusula 11.7); pagou, volta sozinha. |
| Ativo ou Suspenso | Cancelado | 31: no dia de `cancelar_em` (preenchido pelo painel ou à mão, inclusive depois de 30 dias de atraso) cancela a assinatura no Asaas, desconecta o WhatsApp e limpa os tokens. |
| Teste encerrado / Cancelado / cadastro parado (Em teste, Aguardando dados ou Em implantação) | Dados apagados | 25 (teste encerrado há 15 dias, ou cadastro em teste parado 30 dias depois do aceite sem conectar o WhatsApp) e 31 (15 dias depois do cancelamento): aviso no Telegram, depois apagam Asaas, instância, caixas do Chatwoot e todos os dados (`rx_clinica_apagar`). O `cadastro` fica. |

## 20 a 23: do site ao WhatsApp no ar

```mermaid
flowchart LR
  C([contratar.html]) -->|lead e aceite| W20[20 Cadastro]
  W20 -->|comprovante| MAIL[Resend]
  W21[21 a cada 10 min] -->|link do onboarding| MAIL
  O([onboarding.html]) -->|abrir e salvar| W22[22 Receber onboarding]
  W22 -->|link de conexão| MAIL
  K([conectar.html]) -->|QR e estado| W23[23 Conexão e go-live]
  W23 <--> EVO[Evolution API]
  W23 --> CWT[Chatwoot<br/>caixas]
  W23 -->|no ar, link do painel| MAIL
  W20 & W21 & W22 & W23 --> PG[(cadastro)]
```

| Origem | Destino | O que passa |
|---|---|---|
| `contratar.html` | 20 (`/cadastro`) | `acao = 'checar_email'` (o e-mail já existe?), o lead (etapa 1) e o aceite (`_evento`). Precisa do cabeçalho `x-rxsync-origem`, do campo-armadilha vazio e de pelo menos 15 s de preenchimento no aceite. |
| 20 | `cadastro` | A linha é achada pelo e-mail (o `cliente_id` do navegador só vale se o e-mail bater). Linha nova recebe `CLI-` + o próximo número. Plano e preço saem do servidor (`Essencial` 299 / `Gestao` 599 por mês; anual em 12x ou à vista; implantação 999 só no mensal). Campos sensíveis nunca vêm do navegador; linha que já passou da fase inicial não é alterada. |
| 20 | Resend e 02 | Comprovante da contratação ou do teste e aviso em Vendas (com alerta de CPF/CNPJ que já testou ou documento inválido). |
| 21 | `cadastro` e Resend | Para `status` Pago ou Em teste, sem token: `token_onboarding`, `onboarding_status = 'Enviado'`, `onboarding_expira` (+7 dias), `status = 'Aguardando dados'` e e-mail. Pula a clínica interna. |
| `onboarding.html` | 22 (`/onboarding`) | `abrir` devolve nome, tipo de negócio e plano; `salvar` manda o formulário. O token é de uso único. |
| 22 | `cadastro`, `grade_horarios`, `faq` | Conteúdo da assistente e aprovação do responsável técnico; a grade (várias faixas por dia); a FAQ com o marcador `onb-CLI-xxx-N`. |
| `conectar.html` e painel | 23 (`/conectar`) | A clínica sai da `rx_conexao_achar` (`sql/040`, DEC-094): pelo `token_conexao`, só com o link no prazo (7 dias antes do go-live, 4 horas depois de pedido); pelo token do painel, só `testar` e `whatsapp` (a folga da transição, que aceitava o token da conexão vencido nessas duas, saiu no `sql/041`). Desde a DEC-097: com a sessão do painel (cabeçalho `x-rxsync-painel`, `rx_painel_token`), valem também `qr` e `status` (o "Reconectar" dentro do painel); pelo link de conexão, **depois do go-live o código não sai** ("Pode mostrar o código?" → "Responder (só pelo painel)"), só o "conectado". `qr` e `status` (cria a instância na Evolution com o `chatwoot_token`, devolve o QR só com o WhatsApp desconectado), `testar` (ambiente de teste no site) e `whatsapp` (volta a atender pelo WhatsApp). O 23 não guarda execuções (nem as que dão certo, nem as com erro). A clínica vem do `token_conexao`. |
| 23 (ciclo de 5 min) | Evolution API, Chatwoot, `cadastro`, `faq` | Para quem está "Em implantação" com instância: conectou → acha a caixa do Chatwoot, liga a clínica e a FAQ, e-mail e aviso em Clientes. |
| 23 (`testar`) | Chatwoot, `cadastro` | Cria uma caixa "web widget" de teste e passa `inbox_id` para ela (a IA para de atender no WhatsApp até voltar); e-mail com o link do `teste.html`. |
| 23 (vigia de 10 min) | Evolution API, 02 | WhatsApp de clínica no ar fora em 2 checagens seguidas → Alertas; voltou → Alertas. |

## 24: painel do cliente

```mermaid
flowchart LR
  PAI([autoedicao.html]) --> W24[24 /autoedicao]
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
  E -->|pagar o teste| W30[30 /cobrar-agora]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel, 13 e 26 | 24 (`/autoedicao`) | `{acao, token, dados}` com o cabeçalho `x-rxsync-origem`. O Porteiro aceita uma lista fechada de ações e, desde a DEC-097, a sessão do painel (cabeçalho `x-rxsync-painel`) ou um token de 28 letras; o "Ler cadastros" pergunta à `rx_painel_token` qual é a clínica (o 13 e o 26 mandam o token lido do banco). Nada vale: `entrar: true`, e a página volta para a entrada. |
| 24 (`reenviar`) | `cadastro`, Resend | "Como entrar no painel" pelo e-mail: só o endereço do painel e as instruções (e-mail e senha; "Criar senha" no primeiro acesso), sem o token (DEC-097). |
| 24 (`abrir`, `salvar`) | `cadastro` | Abre as configurações; salva só os 70 campos editáveis (conteúdo, regras da agenda, `func_*`, pesquisa, relacionamento, assistente do dono), com limite de tamanho e regras de plano (pela `rx_recursos`, que já conta as liberações; a resposta do `abrir` traz `recursos`). Mudou o e-mail: atualiza no Asaas. Pedido de ajuda com a agenda vai a Suporte. |
| 24 (`agenda_*`) | `agendamentos`, `grade_horarios`, `grade_medicos`, `medicos`, `tipos_consulta`, `funcoes_medico`, `perguntas_preconsulta`, `feriados_config`, `documentos_recebidos`, `fila_espera` | 25 ações de agenda (detalhe por tela no [painel.md](painel.md)). Consultas novas ganham paciente; confere grade, conflito e médico com as mesmas funções da IA. Alterações vão a Painel. |
| 24 (`paciente_*`) | `rx_paciente_painel` | 10 ações da aba Pacientes, só fora do Essencial. |
| 24 (`indicadores`) | Postgres e Chatwoot | Números do período (consultas, cancelamentos, fila, pesquisa, uso) e o resumo de conversas do relatório do Chatwoot. |
| 24 (`assinatura_*`) | Asaas, `cadastro`, Resend, 02 | Ver cobranças, trocar de plano (muda `plano`, `valor_mensal` e a assinatura), agendar e desistir do cancelamento (`cancelar_em`, aviso de 30 dias), pedidos à equipe e pagar o teste (chama o 30). |

## 25: controle do teste grátis

```mermaid
flowchart LR
  T([De hora em hora]) --> C[Clínicas em teste<br/>menos a interna]
  C --> AV[avisar: 2 dias antes]
  C --> EN[encerrar: passou o trial_fim]
  C --> RE[reativar ou converter:<br/>status Pago]
  C --> PA[parado: 3 dias sem ir ao ar]
  C --> AX[avisar exclusão]
  C --> EX[expurgar]
  EX --> FORA[Asaas, Evolution,<br/>Chatwoot, rx_clinica_apagar]
```

| Origem | Destino | O que passa |
|---|---|---|
| 25 | `cadastro` | Só `modalidade = 'teste'` e não interna. As ações e e-mails saem a partir das 8h. |
| 25 (avisar, encerrar, reativar, converter) | `cadastro`, Resend, 02 | Grava `trial_aviso`, `ativo`, `status`, `modalidade = 'contratado'`; e-mails de aviso, de cobrança e de pagamento confirmado; avisos em Clientes. |
| 25 (parado) | 02 | Cadastrou há 3 dias e não foi ao ar: aviso único em Clientes (`parado_aviso`). |
| 25 (avisar exclusão, expurgar) | Asaas, Evolution API, Chatwoot, Postgres | Avisa em Sistema; no ciclo seguinte cancela assinatura e taxa, apaga a instância e as caixas, roda `rx_clinica_apagar`, esvazia a FAQ e limpa o cadastro (`status = 'Dados apagados'`). Para adiar, data futura em `expurgo_aviso`. |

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
| 26 | 24 | 28 ações de agenda e configurações (`configuracoes_ver` = `abrir`, `configuracoes_salvar` = `salvar` com lista fechada de campos, `agenda_*`, `indicadores`), com o `token_autoedicao` da clínica da chave e `origem: 'api'`. Conta, assinatura e pagamento nunca. |
| 26 | `api_envios` | `mensagem_enviar` e `mensagem_consultar` (`rx_api_mensagem`): texto até 1.000 letras, paciente pelo código ou telefone, recusa SAIR, 200 por dia (50 nas 2 primeiras semanas), pedido repetido pela `chave` em 24 h. |
| 28 | `api_envios`, Chatwoot, `uso_mensagens`, `avisos_saida` | Das 8h às 20h, 1 por clínica por rodada, até 30 por hora, 90 a 180 s entre mensagens da clínica. Só para quem já tem conversa; enviado pela credencial "Chatwoot - Admin" (a IA pausa como se fosse a equipe). Texto apagado no fim; resultado vira aviso `mensagem_enviada` ou `mensagem_nao_enviada`. |
| Gatilho, 10, 28, 24 | `avisos_saida` | Eventos da agenda, `encaminhado`, `mensagem_equipe`, resultado de envio, `paciente_juntado` e `paciente_excluido`, só para clínica com destino ligado. |
| 27 | endereço da clínica | Até 20 avisos por minuto, corpo assinado no banco (HMAC-SHA256). 2xx = entregue; senão, novas tentativas em 1 min, 5 min, 30 min, 2 h, 6 h e 12 h e desiste com aviso em Alertas. |
| 27 (`/avisos-teste`) | `avisos_teste_recebidos` | Receptor de teste: só aceita aviso da clínica interna, com a assinatura certa e até 5 minutos de diferença. |

## Entrada do painel (workflow 29, DEC-097)

```mermaid
flowchart LR
  PAI([autoedicao.html]) -->|entrar, senha, retomar, sair| W29[29 /painel-entrada]
  W29 --> PO{Porteiro}
  PO -->|entrar, senha_pedir, senha_pedir_link| PR[rx_painel_preparar]
  PR -->|código| RE[Resend: código no e-mail do banco] --> EN[rx_painel_envio]
  PO -->|entrar_codigo, senha_nova, retomar, lembranca_usada, sair| RP[rx_painel]
  RP -->|aviso| RE2[Resend: novo acesso, senha, aparelho bloqueado]
  RP -->|primeira senha| TG[02 Telegram: Painel]
  RP -.sessão.-> PAI
  PAI -.x-rxsync-painel.-> W12[12] & W13[13] & W23[23] & W24[24] & W32[32]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel | 29 (`/painel-entrada`) | `{acao, dados}` com `x-rxsync-origem` e, para sair, a sessão em `x-rxsync-painel`. Lista fechada de 8 ações. O Porteiro tira de `dados` as chaves que começam com "_" e põe o navegador inteiro (`_ua`) só no `senha_nova`, para o aceite. |
| 29 | `rx_painel_preparar` | Confere e-mail e senha (ou o token do link antigo, na faixa "Crie sua senha"), os limites e devolve o desafio e o e-mail do código, montado no banco. |
| 29 | Resend | O código e os avisos vão só para `$json.r.email_codigo.para` e `$json.r.email_aviso.para` (o e-mail que está no banco; o `verificar.mjs` confere). Se o código não saiu, `rx_painel_envio` o cancela. |
| 29 | `rx_painel` | Código, senha nova (com os Termos v5), aparelho lembrado e sair. A primeira senha troca o `token_autoedicao` (o link antigo para) e manda "criou a senha" ao Telegram (categoria Painel). |
| 12, 13, 23, 24, 32 | `rx_painel_token` | Sessão (ou token do link antigo) → o token da clínica. A sessão vale 8 horas, 2 sem uso, e cai quando a pessoa sai, troca a senha, a Central encerra os acessos ou o painel fecha (o 25 e o 31 apagam o token). |

## Pontos de atenção

Só anotações; nada foi corrigido.

1. **Dois cadastros ao mesmo tempo podem pegar o mesmo número.** O 20 lê o `cadastro` inteiro e usa o maior `CLI-` + 1.
   Se dois leads chegarem juntos, os dois podem receber o mesmo `cliente_id`; como `rx_tabela_inserir` faz
   `ON CONFLICT ... UPDATE`, o segundo sobrescreveria o primeiro. (Leitura do código; não testado.)
2. **O site diz se um e-mail já é cliente.** `checar_email` do 20 responde `existe: true/false` para qualquer e-mail, a
   quem mandar o cabeçalho público do site.
3. **Leituras da tabela inteira.** 20 (cada chamada), 30 (`/link-pagamento` e webhook do Asaas) e 23 e 25 (FAQ) leem
   todas as linhas e filtram no código. Funciona hoje; fica lento com muitas clínicas.
4. **A versão dos termos vem do navegador.** O 20 grava `versao_termos` como veio e monta o link `termos/<versão>.html`
   sem conferir se o arquivo existe.
5. **Nota errada no 30.** "Gerar cobranças" diz que o `/cobrar-agora` é chamado pelo workflow 20; quem chama é o
   `contratar.html` (logo depois do aceite) e o 24 (pagar o teste). O webhook não tem autenticação e aceita qualquer
   origem; ele só antecipa a rodada de cobrança.
6. **Três listas de ações do painel.** O Porteiro do 24, o roteamento do 24 e o mapa `PAINEL` do 26 precisam andar
   juntos. O `verificar.mjs` confere os dois primeiros; o do 26 não.
7. **Nomes antigos e enganosos.** O "Montar FAQ" do 22 fala do workflow "Onboarding - Go-live" (hoje 23). No 31, a saída
   que apaga os dados se chama `lembrar_exclusao`. A nota do 25 diz que a exclusão apaga "agenda e horários"; desde o
   `sql/026` apaga tudo da clínica.
8. **Gatilhos sem intervalo escrito.** "De 5 em 5 minutos" (23) e "De hora em hora" (25) não têm o intervalo no
   parâmetro e dependem do padrão do n8n.
9. **Asaas no sandbox** em 24 e 25 (ver [README](README.md), ponto 3).
10. **Plano Enterprise da RXSync:** hoje o único sistema ligado à API, segundo o `docs/api.md`, é o painel de um projeto
    Enterprise.
11. **Token do painel ainda com `Math.random`.** O 22 passou a sortear o `token_conexao` no banco (DEC-065), mas o 23
    ainda gera o `token_autoedicao` com `Math.random`. O "token novo do painel" pela Central já usa o banco.
12. **Regras de cada campo em dois lugares.** O 24 ("Validar e montar") e a `rx_central_validar` (`sql/029`, Central)
    têm as mesmas regras; mudou uma, muda a outra (decisão I).
13. **O link antigo do painel ainda abre** até a clínica criar a senha (transição da DEC-097, 2 clínicas). O fim do
    `?t=` (o 24, o 12, o 13 e o 32 aceitando só a sessão do painel) vem num PR pequeno quando o Jean confirmar.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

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
