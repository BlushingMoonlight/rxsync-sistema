# Atendimento (workflows 10 a 14)

[← Mapa](README.md)

O que fala com o paciente e com o dono da clínica: a assistente no WhatsApp, os lembretes e a fila de espera, a agenda
externa (Reservio), o assistente de gestão e as mensagens de relacionamento.

**"Fora do Essencial"** nesta página quer dizer: o recurso vale para a clínica pela `rx_recursos` (o plano não é
Essencial **ou** o recurso foi liberado para ela pela Central; DEC-063). Os nós "Ler cadastro" (10), "Ler cadastros"
(11 e 13) e "Escolher envios" (14) trazem `recursos` junto com o cadastro; nenhum workflow confere mais o nome do plano.

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 10 | Atendimento - IA de atendimento | webhook `POST /chatwoot` (mensagem nova no Chatwoot); a "Ferramenta da IA" (sub-workflow: o `acionar_equipe` e o `registrar_avaliacao` da própria IA, sem webhook e sem senha, DEC-296; só o próprio 10 chama; outra ferramenta para com erro) | `cadastro`, `faq`, `nichos`, `agendamentos`, `grade_horarios`, `grade_medicos`, `medicos`, `tipos_consulta`, `pacientes`, `perguntas_preconsulta`, `fila_espera`, `uso_mensagens`, `relacionamento_envios`, `config_segredos` (pela função da assinatura) | `agendamentos`, `pacientes`, `respostas_preconsulta`, `fila_espera`, `documentos_recebidos`, `uso_mensagens`, `relacionamento_envios`, `avisos_saida` (pela função), `avisos_internos_dia` | 13 (`/assistente-dono`), 02, 12 e o próprio 10 (ferramentas da IA, DEC-296) | Chatwoot, OpenAI (modelo, Whisper, leitura de documento), Evolution API |
| 11 | Atendimento - Lembretes e fila de espera | a cada 10 minutos | `cadastro`, `agendamentos`, `fila_espera`, `medicos`, `tipos_consulta`, `perguntas_preconsulta`, `pacientes` | `agendamentos`, `fila_espera`, `uso_mensagens` | — | Chatwoot |
| 12 | Atendimento - Integração de agenda | webhook `POST /integracao-agenda` (painel); "Quando chamado (24 ou IA do 10)" (sub-workflow: o 24 e as ferramentas `*_reservio` da IA do 10, com `origem = ia_atendimento`; só eles chamam; DEC-296); a cada 2 minutos | `cadastro`, `integracoes_agenda`, `integracao_pendencias`, `config_segredos`, `agendamentos`, `pacientes`, `feriados_*` | `agendamentos`, `grade_horarios`, `integracoes_agenda`, `integracao_pendencias`, `pacientes` (pela função) | 02 | Reservio, Evolution API |
| 13 | Atendimento - Assistente de gestão | webhook `POST /assistente-dono` (painel e workflow 10); a "Ferramenta do assistente" (por dentro do n8n, só o próprio 13; DEC-148); a cada 15 minutos (resumo do dia) | `cadastro`, `uso_mensagens`, `medicos`, `grade_medicos`, `tipos_consulta`, `agendamentos`, `documentos_recebidos`, `fila_espera`, `pacientes` (pelas funções) | `uso_mensagens` (o resto pelo workflow 24), `estado_workflows`, `painel_registro` (pela `rx_painel_pode`) | 24 (`/autoedicao`), 02, 08 (a IA) | Chatwoot, Evolution API |
| 14 | Atendimento - Relacionamento | a cada 10 minutos (mais 1 a 3 minutos sorteados) | `cadastro`, `agendamentos`, `pacientes`, `medicos`, `tipos_consulta`, `relacionamento_envios` | `relacionamento_envios`, `uso_mensagens`, `clinica_ultimo_envio` (pela função) | — | Chatwoot |

## 10: da mensagem do paciente à resposta

```mermaid
flowchart TB
  CW([Chatwoot: mensagem nova]) --> ASS{Assinatura do<br/>Chatwoot vale?<br/>DEC-119}
  ASS -->|sim, ou modo observar| F{Do paciente e<br/>sem atendente?}
  ASS -->|não, modo recusar| PARA[Para aqui<br/>e avisa 1 vez por dia]
  F -->|sim| ANX[Áudio vira texto<br/>foto ou PDF é lido<br/>se não der, segue como<br/>arquivo para a equipe<br/>DEC-436]
  F -->|do paciente, mas a conversa<br/>está atribuída| ATR[Não responde<br/>e avisa em Alertas<br/>1 vez por dia e motivo<br/>DEC-316]
  ANX --> ESP[Espera um instante<br/>e junta mensagens]
  ESP --> NOVA{Mensagem nova,<br/>uma vez só?<br/>DEC-272}
  NOVA -->|repetida, do histórico,<br/>do aparelho ou robô| PARA2[Para aqui:<br/>não responde]
  NOVA -->|sim| CAD[Ler cadastro<br/>pela caixa do WhatsApp]
  NOVA -->|sim, mas nenhuma clínica no ar<br/>para a caixa| CALADA[Não responde<br/>e avisa em Alertas<br/>1 vez por dia e motivo<br/>DEC-316]
  CALADA -->|do WhatsApp, clínica ainda<br/>em implantação| ESPERA{A clínica foi ao ar<br/>em até 1 hora?<br/>DEC-319}
  ESPERA -->|sim: a última mensagem<br/>da conversa, uma vez| NOVA
  ESPERA -->|não, ou chegou<br/>mensagem mais nova| PARA2
  CAD --> DONO{Número do dono?}
  DONO -->|sim, mas o remetente<br/>não confere na Evolution| PARA2
  DONO -->|sim, sem chamar o assistente<br/>pelo nome: DEC-498| MUDO{Primeiro contato<br/>deste número?}
  MUDO -->|não| PARA2
  MUDO -->|sim| EXPL[Explica o silêncio numa frase fixa,<br/>até 1 a cada 7 dias<br/>DEC-586]
  DONO -->|sim, chamou pelo nome| CONF{Telefone confere<br/>na conversa do Chatwoot?}
  CONF -->|sim| W13[Workflow 13]
  CONF -->|não, modo recusar| REM
  DONO -->|não| REM{O remetente na Evolution<br/>é o contato da conversa?<br/>DEC-557}
  REM -->|não| ABREREM[Não responde: abre o<br/>Precisa de você e avisa a clínica,<br/>no máximo 1 sinal a cada 10 min]
  REM -->|sim, ou é do teste| CONV[Marcar que conversou]
  CONV --> FR{Dentro da<br/>franquia?}
  FR -->|sim| EQ{Número da equipe?}
  EQ -->|sim| AV[Não responde:<br/>aviso mensagem_equipe]
  AV -->|é o número que recebe<br/>os avisos| EXPL
  EQ -->|não| SIL{Está calada?<br/>A equipe respondeu há menos de 12 h,<br/>ou ela chamou a equipe}
  SIL -->|sim| URG{A mensagem é urgência?<br/>um modelo barato lê<br/>DEC-587}
  URG -->|não| QUIETA[Segue calada]
  URG -->|sim, e a clínica já<br/>está na conversa| URGEQ[Só avisa a equipe e abre o<br/>Precisa de você urgente,<br/>até 1 por hora]
  URG -->|sim, e ninguém da<br/>clínica respondeu| LIM
  SIL -->|não| LIM{Mais de 150 mensagens<br/>em 24 horas?<br/>DEC-575}
  LIM -->|sim| LIMEQ[Não responde: diz uma vez que<br/>a equipe continua, e abre o<br/>Precisa de você]
  LIM -->|não| ARQ{Só um arquivo que ela<br/>não lê ou não conseguiu ler?}
  ARQ -->|sim, com a conversa<br/>de agora já começada| REC[Recebi, obrigada!<br/>+ Precisa de você, se não<br/>houver um aberto<br/>DEC-282, DEC-437]
  ARQ -->|sim, em sequência: menos de<br/>10 min da última resposta,<br/>chamado aberto e conversa<br/>já respondida| JAF[Nada de novo: já teve<br/>resposta e aviso]
  ANX -.->|3 falhas seguidas| SER[Aviso na Central<br/>1 vez por dia<br/>DEC-437]
  ARQ -->|"sim, abrindo a conversa<br/>(1º contato ou 12 h sem<br/>mensagem): Precisa de você"| IA
  ARQ -->|não| IA[A IA pelo 08<br/>o Claude, com outro modelo dele de reserva<br/>com ferramentas<br/>apresentação na 1ª resposta<br/>de cada conversa, DEC-307]
  IA -->|não é para a clínica| CALA[Não responde]
  IA -->|o Claude se recusou, ou ele<br/>e a reserva falharam| SEMR{Conversa já com um<br/>Precisa de você aberto?<br/>DEC-493}
  SEMR -->|não| ABRE[Abre o Precisa de você<br/>e avisa a clínica, no máximo<br/>1 sinal a cada 10 min]
  SEMR -->|sim| JUNTA[Junta o motivo a ele,<br/>sem outro aviso]
  ABRE --> FALHA[A execução para com erro:<br/>o 01 avisa a RXSync como antes<br/>o paciente não recebe texto]
  JUNTA --> FALHA
  IA --> PREP[Preparar a resposta<br/>DEC-282, DEC-307]
  PREP -->|repetiu a pergunta ou a frase<br/>e não usou ferramenta<br/>1 vez só| IA
  PREP --> ENV[Enviar no Chatwoot<br/>um balão por vez, até 3<br/>2 s entre eles<br/>e contar uso]
  ENV --> PAG[Link de pagamento<br/>das consultas marcadas]
```

| Origem | Destino | O que passa |
|---|---|---|
| Chatwoot | 10 | Webhook da conta, assinado (DEC-119): o "Conferir assinatura" manda ao banco a hora, a assinatura e o corpo cru ("Raw Body"), e a `rx_chatwoot_assinatura` (`sql/052`) confere com o segredo de `config_segredos`, que nunca passa pelo n8n. Modo `observar` (padrão; em produção, `recusar` desde 24/10/2026, J-02b): conta (`estado_workflows`, `10_assinatura`) e segue; modo `recusar`: sem assinatura certa ou com mais de 5 minutos, para aqui (o Chatwoot recebe 200). Aviso na Central 1 vez por dia por motivo. Depois, segue só mensagem recebida (`incoming`) em conversa sem atendente humano designado. |
| Chatwoot | 10 | **Grupos e status nunca são paciente** (#224, DEC-176): o "Mensagem nova do paciente?" para a conversa cujo contato tem identificador `@g.us`, `@broadcast` ou `@newsletter`, ou o nome terminado em "(GROUP)" (como a Evolution nomeia os grupos no Chatwoot). Segunda trava: a instância já nasce ignorando grupos (workflow 23) Desde a DEC-257, também o contato-robô da Evolution no Chatwoot (o `123456`, que a Evolution usa para os avisos de conexão e lê como comando o que sai na conversa dele): cenário `10_contato_robo_ignorado`. |
| 10 | Chatwoot | Mensagem do número do dono (DDD + 8, DEC-034): antes do 13, o "Confirmar dono no Chatwoot" lê a conversa (credencial do bot) e confere o telefone de lá com o `dono_whatsapp` (A-01). Não bateu: no modo recusar, segue como paciente; no modo observar, segue para o 13 e avisa (1 vez por dia). |
| 10 | OpenAI | Áudio de até 8 MB é transcrito (`gpt-transcribe`, DEC-434; o maior fica com a equipe, DEC-575), com o nome e o tipo da lista da OpenAI ("Nomear o áudio": o .oga e o .opus do WhatsApp vão como .ogg). Foto ou PDF de até 8 MB é lido (`gpt-6-luna`, sem raciocínio, nó "Preparar leitura", DEC-435). Se a leitura falhar, a pessoa não fica sem resposta, e a equipe ganha a nota interna e o "Precisa de você" (DEC-436). O consumo de cada um vai à `ia_uso` (origem 10) pelos nós "Registrar o uso (áudio)" (os segundos de áudio, da resposta ou, se ela trouxer só tokens, do "Medir o áudio", que lê a duração no arquivo) e "Registrar o uso (documento)" (os tokens), que continuam se falhar e não mudam o caminho da mensagem (DEC-430, `sql/240`). A leitura do documento vale só fora do Essencial e com `func_documentos` ligado; o resultado vira nota interna na conversa e linha em `documentos_recebidos`. A conversa com o paciente usa o `gpt-5.6-luna` ("Modelo OpenAI"), o mesmo do 13. Desde o PR B da #191, o 10 só baixa anexo do endereço exato do Chatwoot (desde o PR 6 da Fase 4, só o automático do Dokploy, `https://rxsync-chatwoot-7680ea-187-127-49-110.sslip.io/`, sem usuário, senha nem outra porta); anexo de outro endereço é ignorado (N-53; DEC-236). |
| 10 | Chatwoot | Relê a conversa depois de uma espera curta: se chegou mensagem mais nova, esta execução para e a próxima responde ao conjunto. As três leituras da conversa ("Conferir última", "Buscar histórico" e "Conferir antes de enviar") tentam até 3 vezes; o envio ao paciente nunca tenta de novo, para não sair em dobro (DEC-461). |
| 10 | Chatwoot | **A memória da conversa (DEC-585):** "Buscar as anteriores" e "Buscar as mais antigas" leem até 40 mensagens antes das 20 do "Buscar histórico", e o "Montar" entrega à IA a conversa de agora inteira (até 8 mil letras) e as 6 últimas mensagens de outro dia. Se uma dessas leituras falhar, vale a primeira página. |
| 10 "Reservar mensagem" | `estado_workflows` (`10_mensagem`) | **Só mensagem nova, uma vez cada** (DEC-272, `sql/128`): `rx_mensagem_reservar` reserva a caixa + o id da mensagem no WhatsApp (`WAID:...`, o mesmo em toda reentrega) ou, sem ele, o id do Chatwoot, pela chave única. Já reservada (a Evolution que reentrega na reconexão, o Chatwoot que avisa de novo, duas execuções juntas): para aqui. Reservas de mais de 7 dias saem. |
| 10 "Buscar mensagem na Evolution" | Evolution API | **O carimbo de hora do WhatsApp** (DEC-272): o 10 busca a mensagem pelo id (`/chat/findMessages`, pela instância da clínica) e o "Mensagem é nova?" para a mensagem mais velha que 10 minutos (o histórico que a reconexão despeja, com a hora de agora no Chatwoot), a do próprio aparelho (`fromMe`) e o menu automático de empresa (banco, operadora). Sem o carimbo (a Evolution não guardou a mensagem), para só quando a caixa recebeu mensagens de 4 conversas ou mais em 3 minutos (a reconexão); fora disso, segue. |
| 10 "Achou a mensagem?", "Esperar 3 segundos", "Buscar de novo na Evolution", "Mensagem confirmada?", "Abrir chamado (sem confirmação)" | Evolution API, `atendimento_chamados`, `estado_workflows` (`10_sem_confirmacao`), o 02 | **O remetente conferido** (DEC-557, `sql/328`): a mensagem do WhatsApp só vai à assistente quando o registro dela na Evolution está completo e o remetente é o contato da conversa. Se a Evolution ainda não guardou a mensagem, o 10 busca de novo 3 segundos depois. Sem confirmação, a assistente não responde nem mexe na agenda, e a `rx_mensagem_sem_confirmacao` abre o "Precisa de você"; no número autorizado do assistente de gestão, para sem chamado. O chat de teste não passa por aqui. |
| 10 "Conferir o limite do dia", "Conferir o limite do dia (áudio)", "Avisar a pessoa (limite)", "Notificar (limite do dia)" | `estado_workflows` (`10_mensagem`, `10_limite`, `10_limite_sinal`), `atendimento_chamados`, Chatwoot, o 02 | **O limite do dia por conversa** (DEC-575, `sql/342`): com mais de 150 mensagens da conversa em 24 horas, a assistente não responde nem transcreve; na primeira vez, a pessoa recebe uma frase, abre o "Precisa de você" e a clínica recebe o sinal (um a cada 10 minutos, no máximo). Com o banco em falha, responde. |
| 10 "Buscar conversa na Evolution", "Separar as confirmadas" | Evolution API | **O histórico que a IA lê** (DEC-557): das mensagens recebidas pelo WhatsApp, só as que a Evolution confirma na conversa (guardadas pelo número ou pelo LID). Sem a leitura, o histórico segue inteiro. |
| 10 | `cadastro` | Acha a clínica pelo `inbox_id` da conversa com `ativo = 'SIM'`. Sem linha, a IA não responde. Antes, a `rx_mensagem_reservar` já viu que a caixa não tem clínica no ar e gravou o aviso "calada" (abaixo). |
| 10 "Guardar na espera", "Esperar 2 minutos", "Conferir o go-live" | `estado_workflows` (`10_espera`) | **A mensagem que chega antes do go-live espera** (DEC-319, `sql/166`): a mensagem nova do WhatsApp numa caixa sem clínica no ar (a clínica nova que conectou e mandou um "oi" de teste antes de o 23 a ligar) não se perde: a `rx_espera_guardar` guarda no banco só o id da mensagem e a hora da chegada, por conversa (nada do paciente vai para o banco da RXSync; a execução do 10 que espera fica no n8n por até 1 hora, com o corpo do webhook, e sai no fim) (a mais nova toma o lugar da anterior: só a última de cada contato). O 10 confere de 2 em 2 minutos (`rx_espera_conferir`): com a clínica da caixa no ar até 1 hora depois da chegada, a marca sai (uma vez só) e a mensagem segue pelo caminho de sempre, com a conversa lida de novo no Chatwoot ("Ler a conversa depois da espera": atribuída a alguém da equipe na espera, ou sem a leitura, fica calada, com o aviso da conversa atribuída), a instância da clínica, a idade medida pela chegada no "Mensagem é nova?" e todas as regras depois (o silêncio humano de 12 horas, a conversa atribuída, a franquia, a última mensagem antes de enviar); passou 1 hora ou chegou mensagem mais nova, para. Não espera: o chat de site, a mensagem sem o id do WhatsApp, a caixa de clínica pausada de propósito, suspensa ou no ar, mais de 20 conversas na caixa. Desde a DEC-331 (`sql/177`), a clínica parada só pela desconexão do WhatsApp também espera: a mensagem nova da reconexão, antes de a vigia do 23 religar (até 5 minutos), é respondida quando a assistente volta. A caixa sem cadastro espera: antes do go-live, a caixa do WhatsApp ainda não está no cadastro (risco aceito, DEC-319). O aviso "calada" da chegada (DEC-316) continua. |
| 10 "Reservar mensagem", "Avisar (conversa atribuída)" | `central_avisos` (Alertas) | **A regra que cala avisa** (DEC-316, `sql/163`): a mensagem nova de paciente que a assistente não vai responder por uma regra da clínica (o `ativo` NAO: pausada pelo painel, pela Central, suspensa, em implantação; atendendo só na caixa do teste; a caixa sem clínica; a conversa atribuída a alguém da equipe no Chatwoot, pelo "Conversa atribuída?" na saída "não" do "Resposta da equipe?") grava um aviso "calada" pela `rx_calada_avisar`, um por clínica (sem clínica, por caixa) e por motivo por dia (nunca a caixa de um chat de site; nunca a clínica no ar que recebe pela caixa do teste antiga), com o motivo e o caminho para voltar; nunca o nome, o telefone ou a mensagem do paciente. A regra continua calando. |
| 10 "Ler cadastro", "Cadastro (documento)", "Responder sem gravar (teste)" | `cadastro` | **O teste em paralelo** (DEC-352): a clínica é achada pela caixa do WhatsApp (o `inbox_id`, com o `ativo` SIM) **ou** pela caixa do teste (`inbox_id_teste`), que responde com a assistente no ar, parada só pela desconexão (`pausa_conexao_em`) ou antes do go-live; com a pausa de propósito (`pausa_painel_em`, `pausa_pedido_em`, `pausa_central_em`), a suspensão ou o fim do contrato, o teste fica calado, como antes. No teste, o "Qual ferramenta a IA pediu?" manda criar, cancelar, remarcar, entrar na fila, aceitar vaga e marcar ou remarcar no Reservio ao "Responder sem gravar (teste)": nada é gravado (a vaga continua livre) e a IA recebe `teste_nao_grava`. A mensagem que chega pela caixa do teste nunca gera o aviso "calada" da DEC-316 (a `rx_mensagem_reservar` do `sql/195`). |
| 10 | 13 | Mensagem de um número de `dono_whatsapp` (com o `assistente_dono`, assistente ligado) vai ao assistente do dono com as últimas 12 mensagens; a resposta volta para a mesma conversa. Só a mensagem confirmada na Evolution como vinda do contato (não fromMe, DEC-327); sem a confirmação, a mensagem do número do dono não é respondida nem conta no limite. **E só a que chama o assistente (DEC-498):** o "É o dono?" deixa passar a mensagem que começa com o nome da "Primeira mensagem" da clínica ou com "assistente", e a resposta logo depois de uma pergunta dele, em até 10 minutos; o resto para ali, sem ir ao 13 nem ao atendimento. O nome sai da mensagem, e o histórico leva só o que foi com o assistente. O fluxo: [`assistente-pelo-nome.md`](../front/assistente-pelo-nome.md). |
| 10 | `pacientes` | `rx_marcar_conversou`: todo paciente desse telefone ganha `conversou_em` (vale mesmo se a IA ficar quieta depois). |
| 10 | `uso_mensagens` | Soma do mês contra `franquia_mensagens` (vazio = 5.000). A IA só para se `limitar_franquia = 'SIM'`; passa de 80% e de 100% avisa a RXSync (Alertas). |
| 10 | `avisos_saida` | Mensagem de número em `numeros_sem_ia` ou do `whatsapp_alerta`: a IA não responde e registra `mensagem_equipe` (só clínica com destino de avisos ligado). |
| 10 "Pode explicar agora?" → "Mandar a explicação" | `avisos_internos_dia`, `atendimento_chamados`, Chatwoot | **O silêncio explicado (DEC-586):** uma frase fixa ao `whatsapp_alerta` e ao número de `dono_whatsapp` no primeiro contato sem chamar o assistente, até 1 a cada 7 dias por conversa. Não sai com um "Precisa de você" aberto nas últimas 12 horas nem, no `whatsapp_alerta`, depois de um aviso ou de uma mensagem da clínica nesse tempo. Sem IA e sem contar. |
| 10 "Conferir urgência" → "É urgência?" | Anthropic (Claude Haiku 5.5), `ia_uso`, `atendimento_chamados` | **A urgência no silêncio (DEC-587):** com a assistente calada, a mensagem com texto é lida por um modelo barato. Urgência nova, ou quem já foi mandado ao pronto-socorro e insiste (até 2 vezes): a conversa volta para a assistente. Com a clínica já na conversa, só o "Avisar a equipe (urgência)": o aviso e o "Precisa de você" urgente, até 1 por hora. O resto segue calado. Sem resposta do modelo em 3 tentativas, a execução falha e a falha abre na Central. |
| 10 | Chatwoot | "Silêncio humano" (DEC-272): se a equipe respondeu (pelo celular da clínica ou pelo Chatwoot) há menos de 12 horas, a IA fica quieta naquela conversa. O `pausa_humano_horas` do painel só aumenta a pausa (mais de 12 horas); o "Não pausar" não vale mais para isso. Não há como devolver uma conversa à assistente antes das 12 horas (o painel não tem esse botão, DEC-334). No painel, a pausa é de 12 (padrão), 24 ou 48 horas. Quando é a própria assistente que chama a equipe (pedido de pessoa ou urgência), ela fica calada pelo tempo da pausa escolhida, e no padrão (vazio) são 2 horas, como antes. |
| 10 "Arquivo para a equipe" | `estado_workflows` (`10_arquivo`), `atendimento_chamados`, o 02 (sub-workflow, DEC-296) | **Foto, PDF, áudio sem fala e arquivo que ela não lê** (DEC-272, `sql/128`), e, desde a DEC-436, o áudio que não baixou ou não foi transcrito (30 e 60 segundos de limite; os nós continuam se falhar) e o documento ilegível ou com a leitura que falhou: sem texto junto, sai só "Recebi, obrigada!" (DEC-282: agradece como a recepcionista que recebe um papel, sem anunciar limitação), abre o "Precisa de você" em Hoje (`rx_arquivo_para_equipe` → `rx_chamado_registrar`) e avisa a clínica. **O arquivo seguinte** (DEC-437, `sql/245`): com o chamado já resolvido, abre outro e avisa; com ele aberto (48 horas), sem aviso repetido; a pessoa recebe resposta de novo, menos no que chega a menos de 10 minutos da última resposta com o chamado aberto e a conversa já respondida (no começo dela, a IA responde ao último arquivo, porque a resposta ao anterior foi descartada). Com texto junto, ou com um texto da pessoa sem resposta nos 10 minutos antes (o texto e a foto logo depois: só a última mensagem responde), a IA responde ao texto, sem o "Recebi" fixo e sem pedir que a pessoa escreva o arquivo. No começo da conversa (sem nenhuma resposta ainda, `_pendente.conversa_iniciada` do "Verificar silêncio humano"; desde a DEC-307, a conversa de agora: o primeiro contato ou a primeira mensagem depois de 12 horas sem nenhuma mensagem), o arquivo sem texto também vai para a IA, que se apresenta uma vez e agradece (DEC-282); o chamado abre do mesmo jeito. Os recados dos arquivos para a IA pedem que ela agradeça curto e siga a conversa, nunca dizendo que não consegue abrir, ler, ver ou ouvir (DEC-282). A foto que chegou logo antes do texto também abre o chamado. O ambiente de teste não abre chamado, e o chamado já aberto na conversa (uma urgência, por exemplo) fica como está, sem outro aviso. O plano Gestão com a leitura ligada lê a foto e o PDF como antes; o lido certo não abre chamado. |
| 10 "Contar falhas da leitura" | `estado_workflows` (`10_leitura`), `avisos_internos_dia`, `central_avisos` | A transcrição e a leitura de foto e PDF (`rx_leitura_vigiar`, `sql/245`, DEC-437): conta as falhas seguidas de cada uma, de todas as clínicas juntas; na terceira, o aviso `leitura_falhou_seguidas` na Central, uma vez por dia e por tipo; o acerto zera. Desde a DEC-493, contam como falha também o áudio que voltou sem texto, o documento ilegível e o que não baixou. Roda ao lado e continua se falhar. |
| 10 | 08 → Anthropic | **A IA pelo 08 (DEC-321):** o "Montar as instruções" (o texto fixo primeiro, e o que muda a cada mensagem, como a hora, a conversa, a última resposta, o pedido já com a equipe e a primeira resposta, depois da linha "O QUE VALE SÓ PARA ESTA MENSAGEM") → "Montar o pedido à IA" → "Perguntar à IA" (o 08: o Claude Sonnet 5.5, ou o 5.6 com a `ia_nova`, com o cache; se ele falhar, o outro dos dois responde, DEC-606) → "Ver a resposta da IA"; a ferramenta que a IA pede roda e o resultado volta ao 08, uma por vez, até 10 voltas (na última, sem ferramentas); o "Agente IA" devolve a resposta como antes. A IA recebe: cadastro, nicho, FAQ (só a da clínica, filtrada no banco pelo "Buscar FAQ": marcador `onb-<cliente>-` e caixas dela; #83), histórico (a conversa de agora, até 60 mensagens; DEC-585), pacientes do telefone, médicos e tipos, e decide usar as ferramentas abaixo. |
| 10 "Aguardar" → "Conferir última" → "Ainda vale?" | Chatwoot | **A espera de 10 segundos** (DEC-611): se a pessoa mandou outra mensagem nesse tempo, só a última segue, e a IA responde ao conjunto de uma vez. O texto com sinal de urgência ou de sintoma espera 1 segundo, como a conversa de teste do site. |
| 10 "Falhou no teste?" → "Avisar quem testa" | Chatwoot | No teste do painel, a falha da IA vira uma frase na tela de quem testa (DEC-586). |
| 10 "Abrir chamado (IA sem resposta)" | `atendimento_chamados`, `estado_workflows` (`10_sem_resposta`), o 02 | **A IA não respondeu** (DEC-493, `sql/283`): o Claude se recusou, os dois modelos dele falharam, ou o crédito acabou (DEC-606). O "Perguntar à IA" segue pela saída de erro, e a `rx_ia_sem_resposta` abre o "Precisa de você" em Hoje com o motivo "A assistente não conseguiu responder. Responda por aqui."; o "Avisar a clínica agora?" manda o aviso do painel ("Notificar (IA sem resposta)", `painel_chamado`), como no arquivo que ela não lê. Um chamado por conversa: com um aberto (48 horas), só junta o motivo, sem outro aviso; também quando a própria resposta já tinha acionado a equipe. Na queda geral, cada paciente vira uma linha em Hoje, mas a clínica recebe no máximo um sinal a cada 10 minutos enquanto houver um desses aberto. O paciente não recebe texto, e a assistente não fica calada: a próxima mensagem dele tenta a IA de novo. O ambiente de teste não abre chamado. No fim, o "Ver a resposta da IA" para a execução com erro, e o 01 avisa a RXSync como antes. |
| 10 | Chatwoot | Antes de enviar, confere de novo se ainda é a última mensagem e se a IA não devolveu `[SEM_RESPOSTA]` (a mensagem não é para a clínica: assunto pessoal, banco, fornecedor, propaganda; DEC-272). O "Preparar a resposta" (DEC-282) confere no código o que o prompt pede. Urgência primeiro: se a IA acionou a equipe por urgência, ou a resposta é o texto de urgência da clínica ou fala em 192, SAMU, pronto-socorro ou emergência, nada é mexido. Fora disso: tira só a oração que diz que ela não consegue abrir, ler, ver ou ouvir um arquivo, nunca a que traz a barreira clínica ou a urgência (se só sobrava ela, vira "Recebi, obrigada!"); tira a saudação repetida do começo ("Oi! Aqui é a ..., atendimento automático ...") depois da primeira resposta, nunca a frase que responde se ela é pessoa, robô ou IA, nem quando a pessoa perguntou isso; tira o "automatizado" que a IA escreveu (o da saudação da clínica fica, DEC-157), o "Claro!" do começo e o "Fico à disposição"; compara as perguntas da resposta com as das últimas 4 mensagens que saíram para a pessoa e, se uma se repete, pede outra resposta à IA uma vez ("Pedir outra resposta", com o aviso no fim do prompt), só quando a IA não usou nenhuma ferramenta (nada marcado nem gravado); senão, a pergunta repetida sai, e, se nada sobrar, nada sai (com ferramenta usada, sai "Certo!", para a resposta e o link de pagamento saírem). Desde a DEC-307, também no código: **a conversa nova** (o primeiro contato ou a primeira mensagem depois de 12 horas sem mensagem; o "Montar" calcula pela hora das mensagens do Chatwoot, não a IA) faz a primeira resposta dizer quem ela é antes de tudo: se a IA não disse, entra a apresentação pronta do "Montar" ("Oi, aqui é a Rúbia, do atendimento automático da [clínica]", o nome tirado da saudação do cadastro; sem nome, "a atendimento automático da [clínica]"), menos na urgência; **o cumprimento** (a pessoa só cumprimentou, "Dr. Caio, bom dia") nunca recebe "Entendi" nem outra confirmação vazia: cumprimenta de volta e pergunta como pode ajudar; **a frase repetida** (de 4 palavras ou mais, ou o balão inteiro, igual a uma das últimas 4 mensagens que saíram nesta conversa) conta como a pergunta repetida: pede outra resposta uma vez, sem ferramenta; senão, sai, e o que sobrar vazio vira uma variação curta que ainda não saiu (com a equipe: "Anotei isso também. Já está com a equipe, que te responde por aqui."); nunca a mesma frase duas vezes. A apresentação de outra conversa (ontem) não conta como repetição. **A sequência lógica** (DEC-307, 09/12/2026): o prompt pede responder ao que a pessoa perguntou, na ordem dela, sem pular nem repetir; no código, a apresentação sai uma vez só, no primeiro balão da primeira resposta (a do meio ou do fim sobe, a segunda sai; depois da primeira resposta, sai de qualquer lugar, menos a que responde quem ela é), e a pergunta que fecha um balão com resposta num balão depois dela vai para o fim, numa linha só dela (não a que o balão seguinte completa, como "Se sim, ..." ou um link). Depois, a resposta sai em até 3 balões (as partes separadas por linha em branco), um de cada vez e em ordem: o "Passar um balão por vez" (laço de um item) manda cada um pelo "Enviar resposta no Chatwoot" e espera 2 segundos ("Esperar entre os balões") antes do próximo; se um envio falha, a execução para e o 01 avisa, como antes; o "Juntar os balões" deixa um item só para contar uma resposta na franquia e mandar o link de pagamento uma vez. **A assistente nunca começa conversa nem retoma assunto sozinha** (DEC-272): o caminho antigo da retomada saiu do 10 (DEC-282); o `followup_horas` do cadastro não tem efeito, e a `rx_retomada_reservar` (`sql/054`) saiu do banco no `sql/141` (DEC-289). |
| 10 "Consultas para pagar" | `agendamentos`, `cadastro`, `tipos_consulta`, `funcoes_medico` | Link de pagamento (DEC-091, todos os planos, `func_pagamento_link` desligado por padrão). Depois de enviar a resposta, `rx_pagamento_a_enviar` pega as consultas que a IA marcou nesta conversa nos últimos 30 minutos e que ainda não receberam o link; antes, herda o "paga" na remarcação (`rx_pagamento_herdar`: mesmo paciente, antiga cancelada pela IA na mesma conversa, um candidato de cada lado). O link é o do tipo (modo médicos), senão o geral; médico com "paga no consultório" não recebe. Com o Asaas da clínica conectado e a consulta com valor (DEC-092), a consulta vem no modo `asaas` e o "Tem cobrança do Asaas?" chama o workflow 32 ("Gerar cobranças no Asaas (32)"), que cria o link e devolve a lista; se o 32 falhar, os links fixos saem assim mesmo. |
| 10 "Montar mensagem de pagamento" → "Enviar link de pagamento" → "Marcar link enviado" | Chatwoot, `agendamentos`, `uso_mensagens` | Uma mensagem por consulta, com texto fixo (dia, hora, link, o valor quando é do Asaas e a frase `pagamento_texto`), feita só com o que veio do banco, nunca do Agente IA. Só marca `pagamento_link_enviado_em` (e conta 1 enviada) se o Chatwoot aceitou a mensagem. O prompt ganha a seção PAGAMENTO (não escrever link, valores nem dizer que recebeu) só com o botão ligado. |

**Barreira clínica no prompt (pente fino da camada 4, T-01):** o texto fixo das instruções (o "Montar as instruções", DEC-321) proíbe diagnóstico,
prognóstico, prescrição, nome ou dose de remédio, orientação de tratamento, aconselhamento clínico e interpretar
sintomas, exames, receitas e laudos (Termos v9, cláusula 6.3, (i); Política 4.3). Antes, essa regra geral vinha só das
restrições do nicho (`nichos.restricoes_padrao`, que não está no repositório) e das restrições da clínica (que somem com
"regras de linguagem" desligadas); o texto fixo só falava dos anexos e do briefing. Na mesma linha, repassar as
orientações que a própria clínica cadastrou (preparo de exame, jejum, suspender um remédio antes de um procedimento,
cuidados depois) continua permitido, com as palavras dela e sem acrescentar nada. O `verificar.mjs` confere as duas
partes, e o cenário `10_prompt_orientacoes_da_clinica` monta o prompt (o simulador mostra as instruções do "Montar as instruções"
com `mostrar_prompt`).

**O teste de ponta a ponta (DEC-316):** o cenário `10_ponta_a_ponta_responde` manda ao 10 o webhook assinado do
Chatwoot de uma mensagem de paciente numa clínica ativa, sem celular, e confere que ela passa por todas as regras que
calam e sai no "Enviar resposta no Chatwoot" (a IA, a Evolution e as leituras do Chatwoot simuladas). Os cenários
`10_calada_inativa_avisa` e `10_calada_atribuida_avisa` conferem o contrário: a regra cala e o aviso sai. O
`10_golive_espera_responde` (DEC-319) manda o "oi" antes do go-live, liga a clínica enquanto ele espera e confere que
a resposta sai, uma vez; o `10_golive_espera_atribuida`, que a conversa assumida pela equipe na espera fica calada.

## 10: ferramentas da IA

```mermaid
flowchart LR
  IA[A IA pelo 08] --> AG[horarios_livres · ver_grade<br/>criar_agendamento · remarcar_agendamento<br/>cancelar_agendamento · confirmar_presenca]
  IA -->|clínica com o Reservio| RS[horarios_reservio<br/>marcar_reservio · remarcar_reservio]
  IA --> FI[entrar_na_fila · aceitar_vaga<br/>recusar_vaga · sair_da_fila]
  IA --> PQ[perguntas_preconsulta<br/>perguntas_vaga]
  IA --> NC[nao_contatar]
  IA --> EQ[acionar_equipe]
  IA --> AVL[registrar_avaliacao]
  AG --> T1[(agendamentos<br/>pacientes<br/>respostas_preconsulta)]
  FI --> T2[(fila_espera<br/>agendamentos)]
  PQ --> T3[(perguntas_preconsulta)]
  NC --> T4[(pacientes)]
  RS --> W12[12 Reservio] --> T1
  EQ --> WA[WhatsApp da equipe<br/>e nota no Chatwoot]
  EQ --> T6[(atendimento_chamados:<br/>Precisa de você em Hoje)]
  AVL --> T5[(agendamentos<br/>relacionamento_envios)]
```

| Origem | Destino | O que passa |
|---|---|---|
| `horarios_livres` | `agendamentos`, `grade_horarios` ou `grade_medicos`, `feriado_nome` | Horários livres (até 7 dias por vez) dentro da grade, sem conflito, com antecedência, janela, intervalo e feriados. Com `func_empilhamento` (fora do Essencial), primeiro os dias e horários colados às consultas marcadas. Com médicos, pede `medico_id` e `tipo_id`. |
| `ver_grade` | `grade_horarios` ou `grade_medicos`, feriados | A grade da semana e os feriados dos próximos 60 dias, contados de hoje no fuso da clínica; com `func_feriados` desligado, a lista de feriados vem vazia (DEC-122). |
| `criar_agendamento` | `agendamentos`, `pacientes`, `respostas_preconsulta` | Cria a consulta já confirmada (`criado_por = 'ia'`). Na hora de gravar, o banco confere o horário de novo: de dois pedidos no mesmo instante, o segundo recebe `conflito` (`sql/321`, DEC-567). Com 15 consultas futuras marcadas pela assistente na conversa, responde `limite_consultas` e a equipe marca (DEC-575). Confere grade, feriado, médico e tipo e, pela `rx_agenda_regras` (`sql/054`, DEC-122), as mesmas regras do `horarios_livres`: não no passado, antecedência, limite de dias, conflito e intervalo. A duração sai do tipo ou da duração padrão, nunca da IA. Acha ou cria o paciente (clínica + telefone + nome). Briefing para a equipe, com 1ª vez/retorno se `func_tipo_visita` e o trecho "Pré-consulta:" se houver respostas. Respostas: `conflito`, `intervalo`, `horario_passado`, `antecedencia`, `alem_do_limite`, `fora_da_grade`, `feriado`, `medico_invalido`, `tipo_invalido`, `desligado`. |
| `remarcar_agendamento` | `agendamentos` (pela `rx_agenda_remarcar`, `sql/047` e `sql/054`; com o Reservio, responde `reservio`, DEC-173) | Muda o horário da **mesma** consulta (DEC-104): acha pelo início exato, só na conversa ou no número deste WhatsApp (o do Webhook, nunca o que a IA escreveu; DEC-122), confere grade, feriado e as regras da `rx_agenda_regras` como o criar (a duração é a do tipo ou a da própria consulta), mantém médico, tipo, pagamento e link já enviado e zera lembretes e presença confirmada. O aviso `remarcou` sai pelo gatilho. Respostas: o número da consulta, `conflito`, `intervalo`, `antecedencia`, `alem_do_limite`, `fora_da_grade`, `feriado`, `nao_encontrado`, `mais_de_uma`, `ja_passou`, `horario_passado`, `mesmo_horario`, `integracao` (Reservio: cancela e cria, como antes), `medico_invalido`, `desligado`. |
| `horarios_reservio` | 12 ("Quando chamado (24 ou IA do 10)", `horarios`; DEC-296) | Só com o Reservio pronto (DEC-173, `rx_reservio_estado` em "Ler cadastro"): os horários livres de um serviço marcado, na hora, com a duração e o profissional. As ferramentas `horarios_livres`, `criar_agendamento`, `remarcar_agendamento` e `aceitar_vaga` respondem `reservio` e não gravam nada. |
| `marcar_reservio` | 12 (`marcar`) → Reservio, `agendamentos` | Cria a reserva no Reservio e só então a consulta (já ligada a ela). Respostas: `ok`, ou `ok = false` com `ocupado` (e outros horários), `sem_certeza` (o Reservio não respondeu: a assistente diz que vai confirmar, DEC-568), `convenio`, `servico`, `nome`, `limite_consultas` (DEC-575), `token_recusado`, `erro`. | Com as perguntas antes de agendar ligadas com o Reservio (DEC-375): o 12 confere as obrigatórias **antes** da reserva (`faltam_respostas`, nada vai ao Reservio) e grava as respostas em `respostas_preconsulta` com a consulta; as respostas nunca vão ao Reservio (a nota é a de sempre). A ferramenta só ganha o campo `respostas` (e a `perguntas_preconsulta`, o `servico_id`) com a chave ligada; desligada, o pedido à IA é o de antes.
| `remarcar_reservio` | 12 (`remarcar`) → Reservio, `agendamentos`, `integracao_pendencias` | Reserva nova no Reservio e a mesma consulta muda de horário; a reserva antiga vira pendência `cancelar_antiga`. Sem resposta do Reservio, `sem_certeza`, e a consulta fica no horário dela (DEC-568). |
| `cancelar_agendamento` | `agendamentos` | Cancela pelo início exato só consulta futura desta conversa ou deste número de WhatsApp (DDD + 8, `rx_tel_chave`; o telefone vem do Webhook, nunca da IA; DEC-122). A consulta de outra pessoa com outro número fica com a equipe (a IA aciona a equipe). Desligado se `func_agendamento` estiver desligado. |
| `confirmar_presenca` | `agendamentos` | Marca `presenca_confirmada` na consulta futura desta conversa ou deste número cujo início a IA informou (a do lembrete). Sem o início: com uma consulta, marca essa; com mais de uma, devolve `qual_consulta` com a lista e a IA pergunta (DEC-122). |
| `entrar_na_fila` | `fila_espera` | Só fora do Essencial e com `func_fila`. Com médicos, guarda a preferência (`medico_pref_id`). |
| `aceitar_vaga`, `recusar_vaga`, `sair_da_fila` | `fila_espera`, `agendamentos` | Aceitar marca a consulta da vaga oferecida (com o médico e o tipo da vaga); recusar devolve à fila e guarda a vaga recusada; sair marca `removida`. |
| `perguntas_preconsulta`, `perguntas_vaga` | `perguntas_preconsulta` | Perguntas gerais e do tipo, só fora do Essencial e com `func_preconsulta`. Com o Reservio (DEC-375, `sql/202`): só com a chave própria `func_preconsulta_reservio` (nasce desligada), as gerais e as do serviço do Reservio (`servico_id`, `rx_preconsulta_reservio_perguntas`), sem as de tipo; sem o Reservio, a pergunta de um serviço do Reservio não entra. |
| `nao_contatar` | `pacientes` | Grava `nao_contatar_em` em todos os pacientes do telefone da conversa, com o recurso de relacionamento ou só o de pesquisa (o convite do Google do 14 também pede "responda SAIR"; DEC-123). A instrução do SAIR entra no prompt sempre que o 14 pode mandar algo. Lembretes de consulta continuam. |
| `acionar_equipe` | 10 ("Ferramenta da IA", DEC-296) → Evolution API e Chatwoot | WhatsApp para o `whatsapp_alerta`, pelo número da própria clínica, com nome, telefone e motivo; nota interna "Equipe acionada" (a IA fica em silêncio). Se não chegar (DEC-123): a IA ouve `aviso_enviado = false`, não diz que avisou, passa o telefone da recepção (`numero_reserva`; na urgência, também o `telefone_urgencia`) e continua respondendo; a nota diz "Aviso à equipe NÃO saiu" (não cala a IA) e a RXSync é avisada (Alertas), só com a clínica, o número de aviso, o tipo e a conversa, sem o nome, o telefone e o motivo do paciente (DEC-194). Registra o aviso `encaminhado`. Desde o `sql/067` (S3, DEC-171), grava também o chamado em `atendimento_chamados` ("Registrar chamado no painel", `rx_chamado_registrar`: uma linha aberta por conversa; urgência nunca volta a atendimento; o ambiente de teste não grava), que aparece em Hoje › Precisa de você, no painel. **O detalhe novo vai para o mesmo pedido** (DEC-307, `sql/146`): antes do aviso, o "Juntar ao chamado aberto" (`rx_chamado_juntar`) confere se a conversa já tem um chamado aberto em que a equipe já recebeu o aviso (`equipe_avisada`), avisado ou atualizado nas últimas 12 horas (mais antigo, avisa de novo); se tem, junta o motivo novo ("... Também: ..."), e o "Já com a equipe?" responde à IA `ja_com_a_equipe = true` ("Responder à IA (detalhe juntado)"), sem outro aviso no WhatsApp de avisos, sem outra nota "Equipe acionada", sem outra notificação e sem outro item em Hoje. A urgência sempre avisa, mesmo num chamado que já era urgente (o motivo novo vem na frente quando ele passa a urgente); o chamado aberto só pelo arquivo (DEC-272, sem aviso) não junta: o primeiro pedido de uma pessoa ainda avisa. O "Registrar chamado no painel" passa `p_equipe = true` e o motivo novo se junta ao antigo (antes, trocava). A frase à pessoa mostra o assunto ("Entendi, é sobre o atestado para a academia. Já passei para a equipe, que te responde por aqui."). Desde o `sql/074` (P4 da #203), o chamado sai sozinho quando a equipe responde o paciente: a mensagem do Chatwoot que não é do paciente passa por "Resposta da equipe?" (criada agora, para o paciente, sem ser nota interna nem da assistente: a mesma regra do "Verificar silêncio humano") e "Fechar chamado respondido" (`rx_chamado_respondido`). |
| `registrar_avaliacao` | 10 ("Ferramenta da IA", DEC-296) → `agendamentos`, `relacionamento_envios` | Grava a nota da pesquisa (até 7 dias depois do envio). Nota de 0 a 6 (como nos Termos): nota interna, prioridade urgente e WhatsApp para a equipe. O mínimo (8, 9 ou 10; vazio = 9) só muda a resposta: do mínimo para cima, um agradecimento; entre 7 e o mínimo, a pergunta do que poderia ter sido melhor. Convite do Google para qualquer nota, no máximo 1 por paciente a cada 365 dias. |

## 11: lembretes, fila de espera e pesquisa

```mermaid
flowchart LR
  T([A cada 10 min]) --> CAD[Clínicas ativas]
  CAD --> L[Lembretes<br/>até 75 h antes]
  L -->|clínica com o Reservio:<br/>confere a consulta antes| W12[12 Reservio]
  W12 -->|está lá, mesmo horário| L
  CAD --> X[Expirar ofertas<br/>e filas de 30 dias]
  CAD --> V[Oferecer vagas<br/>de consultas canceladas]
  CAD --> P[Pesquisa de satisfação<br/>depois da consulta]
  L & X & V & P --> CW[Chatwoot<br/>conversa do paciente]
  L & V & P --> U[(uso_mensagens)]
```

| Origem | Destino | O que passa |
|---|---|---|
| 11 | `cadastro` | Clínicas com `ativo = 'SIM'`. A clínica interna só entra na oferta de vagas. |
| 11 | `agendamentos` → Chatwoot | Lembretes nos horários de `lembrete_horarios`, das 8h às 20h no fuso da clínica, com `func_lembretes` ligado. Sem conversa gravada, procura o contato pelo telefone (DDD + 8) e a conversa mais recente da caixa da clínica. Marca `lembretes_enviados`, também quando não há conversa e nada sai (é o que impede tentar de novo a cada 10 minutos): quem quer saber se o lembrete saiu olha também a `conversa_id` e a hora em que a consulta foi criada (24, DEC-470). O que foi agendado, ou remarcado pela assistente, depois da hora do lembrete é pulado em silêncio (DEC-549); a remarcação da equipe zera os lembretes e a confirmação, e o horário novo é lembrado (gatilho do `sql/317`, DEC-547). Se o Chatwoot recusar, até 3 tentativas (uma por rodada, `lembrete_tentativas`); na 3ª, o lembrete é dado como tratado e a RXSync é avisada, 1 vez por dia por clínica (`rx_lembrete_falhou`, DEC-123). Consulta importada com o lembrete desligado (`lembrete_desligado`, DEC-093) fica de fora; a importada sem telefone volta a ser lembrada quando ganha o telefone, se a importação foi com "Mandar lembrete" (gatilho do `sql/175`, DEC-329); a que veio do arquivo .ics sem telefone segue a mesma regra (DEC-328). Com `pagamento_no_lembrete` ligado, a consulta ainda não paga leva o link de pagamento no fim (`rx_pagamento_link`, a mesma regra do 10; DEC-091). Desde a DEC-099, a equipe também pode mandar o link na hora pelo painel ou pelo assistente do dono (workflow 24, com a mesma busca pelo telefone). Clínica com o Reservio conectado (DEC-311): só manda o lembrete de consulta que o Reservio confirmou há menos de 15 minutos (`externo_conferido_em`, sem a marca de "não encontrada"). A consulta sem a reserva do Reservio, também a marcada antes de conectar, não conta como conferida (DEC-313): espera a leitura pela data ligá-la a uma reserva. As outras vão, pelo "Lembrete pronto?" [saída 1], a um ramo à parte, que roda depois dos lembretes das outras clínicas: "Pedir conferência" (até 20 por rodada; o resto fica para a próxima) → "Conferir no Reservio (12)" (`acao: conferir`) → "Abrir tarefas (conferir)" (`rx_reservio_lembrete_sem_conferencia`, pelos números pedidos, sem depender do item de cada resposta do 12). Nesse ramo nada é enviado nem marcado: se o 12 conferiu, o lembrete sai na rodada seguinte; se não (o Reservio sem resposta, consulta sem reserva, reserva não encontrada, o 12 com erro), a clínica vê a tarefa `conferir` na segunda falha seguida da clínica ou quando o lembrete se perde em menos de 30 minutos (`perto`, também o que passou do teto de 20). Uma rodada por vez: "Ler cadastros" só lê as clínicas se `rx_rodada_reservar('11_rodada', 8)` der a vez (`estado_workflows`). |
| 11 | `fila_espera` → Chatwoot | Oferta vencida volta para a fila e a pessoa é avisada de que a vaga foi repassada; quem espera há mais de 30 dias expira. |
| 11 | `agendamentos`, `fila_espera` → Chatwoot | Consulta cancelada vira vaga (fora do Essencial, `func_fila`, das 8h às 19h). Sem o Reservio, só a que ainda dá para marcar: dentro da grade e fora de feriado, as regras do `aceitar_vaga` (DEC-546). No modo médicos, a vaga é do médico e do tipo da consulta cancelada; quem prefere outro médico é pulado sem perder a vez. A oferta que não sai entra em `vagas_recusadas` da pessoa e a próxima rodada oferece à próxima da fila (DEC-123). |
| 11 | `agendamentos` → Chatwoot | Pesquisa de satisfação `pesquisa_horas` depois do fim da consulta (fora do Essencial, `pesquisa_ativa`), das 8h às 20h, uma por paciente a cada 30 dias, nunca para quem pediu para não receber nem para quem a equipe marcou como "Faltou" (DEC-595). Consulta do Reservio só recebe a pesquisa se foi conferida lá a partir de 1 hora antes do início (DEC-311). A nota volta pela IA (`registrar_avaliacao`). |
| 11 | `uso_mensagens` | Cada lembrete, oferta, aviso de vaga e pesquisa conta na franquia. |

## 12: integração com o Reservio

Desde a DEC-173 (#220), **o Reservio manda nos horários**: com ele conectado, a assistente só oferece os serviços que a
clínica marcou, pede ao Reservio os horários livres na hora (com a duração do serviço e o profissional), cria a reserva
lá e só então confirma. A equipe, o assistente de gestão e a API passam pelo mesmo caminho (24 → 12). O que a API do
Reservio não faz (cancelar, mudar, bloquear) vira pendência para a equipe. Sem o Reservio conectado, nada muda.

**O que entra e o que sai do Reservio (DEC-311, incidente de 07/12/2026, [registro](../incidentes/2026-12-07-reservio-agenda-parada.md)).**
O Reservio não tem webhook: a RXSync lê. A leitura da lista (pela data de criação) traz o que é novo; o que muda ou
some lá (a equipe remarca o evento, cancela ou apaga a reserva) só se vê conferindo reserva por reserva. Por isso, a
cada rodada de 2 minutos, o 12 confere até 25 consultas, e o 11 só manda o lembrete de consulta conferida há menos de
15 minutos (a que não foi, ele pede ao 12, num ramo à parte, e manda na rodada seguinte).

**O que entra também pela data da consulta (DEC-312, o incidente continuou em 08/12/2026).** A leitura pela criação
pode passar por cima de uma reserva (a releitura geral no meio, a reserva criada durante ela, a consulta cancelada aqui
e remarcada lá). Por isso, de 10 em 10 minutos, o 12 lê também a lista de horários do Reservio, de 60 dias à frente até
o começo de hoje, e casa cada horário com uma consulta; o que não casa tem a reserva buscada pelo horário. No fim, a
contagem "Reservio hoje / RXSync hoje" fica gravada e vai à Central.

**O que a revisão de 08/12/2026 mudou (DEC-313, `sql/160`).** A consulta cancelada na RXSync nunca volta a confirmada
pela sincronização (também a sem a reserva ligada, de antes de conectar ou da planilha): se o Reservio ainda tem a
reserva ativa, ela fica cancelada e abre a tarefa "Cancele no Reservio". A leitura pela data roda sempre (também com a leitura pela criação falhando), pula a página com erro e não para 1 hora
por um 429. O horário casa com a consulta pelo código da reserva, e "RXSync hoje" conta também as confirmadas sem
código, à parte. A consulta de antes de conectar só recebe lembrete conferida. Uma rodada do 12 por clínica.

**O que a DEC-551 mudou.** Conectar recomeça a leitura do zero (o negócio pode ser outro). A reserva antiga de uma consulta
remarcada não entra como nova, também no "Sincronizar agora". A consulta que a rodada já ligou não é enviada de novo. Os serviços
e os profissionais vêm de até 20 páginas, e as reservas novas além da quinta página ficam para a rodada seguinte.

```mermaid
flowchart TD
  T10([De 10 em 10 min;<br/>a lista longa continua<br/>na rodada seguinte]) --> EV[Ler os horários do Reservio<br/>do mais longe ao mais perto,<br/>de 60 dias até hoje]
  EV -->|fora de ordem ou<br/>mais de 300 páginas| ERR[Para; grava o erro;<br/>aviso na Central uma vez;<br/>tenta de novo em 1 hora]
  EV -->|página com erro| PUL[Pula a página, até 2;<br/>a contagem não diz igual]
  EV -->|429 ou sem resposta| PAS[Continua do mesmo link<br/>na rodada seguinte;<br/>aviso na 3ª falha seguida]
  EV --> CASA{Casa pelo código do horário<br/>da reserva? DEC-313}
  CASA -->|confirmada| OK2[Casada]
  CASA -->|cancelada aqui| CL[Espera a equipe<br/>cancelar lá]
  CASA -->|não, ou sem o código| CONH[Ler pelo código a reserva<br/>que a RXSync já conhece:<br/>mesmo horário, ou mesmo início<br/>e profissional; DEC-318]
  CONH -->|achada| GRAVA
  CONH -->|nenhuma| BUSCA[Buscar a reserva do horário<br/>pelo filtro, que o Reservio<br/>ignora; até 10 para hoje e<br/>10 para os outros dias]
  BUSCA -->|ativa| GRAVA[A mesma gravação da leitura:<br/>nova entra; cancelada aqui<br/>fica cancelada e abre a tarefa;<br/>guarda o código do horário]
  BUSCA -->|só reservas de outros<br/>horários| FI[Filtro ignorado: conta,<br/>com a hora, para a equipe<br/>conferir no Reservio]
  BUSCA -->|cancelada, ou nenhuma:<br/>bloqueio ou pausa| IGN[Não conta; não busca<br/>de novo por 6 horas]
  SC[(Confirmadas sem código<br/>de hoje, à parte)] --> CONT
  OK2 & CL & GRAVA & IGN & FI --> CONT[(janela_contagem:<br/>Reservio hoje / RXSync hoje)]
  CONT -->|primeira vez, diferente<br/>a cada 6 h, voltou a igual| AV[Central › Avisos]
```

```mermaid
flowchart TD
  T([A cada 2 min]) --> LER[Ler as reservas<br/>pela data de criação]
  LER -->|reserva nova| NOVA[Entra na agenda,<br/>já conferida]
  LER -->|reserva sem horário| PARA[O marco não anda:<br/>lida de novo; na 30ª rodada,<br/>anda e vira tarefa conferir]
  T --> CONF[Conferir até 25 consultas:<br/>próximas 48 h de 10 em 10 min,<br/>até 60 dias de 6 em 6 h]
  W11([11, sem conferência<br/>há 15 min; até 20]) --> UMA[Conferir esta consulta<br/>espera 5 s]
  CONF & UMA --> RES{Reservio}
  RES -->|ok| OK[Conferida;<br/>o lembrete sai na rodada do 11]
  RES -->|cancelada| SAI[Sai da agenda;<br/>o lembrete não sai]
  RES -->|não encontrada,<br/>na rodada| NAO{Primeira vez?}
  NAO -->|sim| MARCA[Marca: confere de novo<br/>em 10 min, 1 h se muitas]
  NAO -->|depois da hora| SAI
  RES -->|não encontrada,<br/>antes do lembrete| FORA
  RES -->|outro horário| MUDA[Muda o horário;<br/>lembretes recomeçam]
  RES -->|sem resposta| FORA[Nada muda; o lembrete não sai;<br/>tarefa conferir em Precisa de você;<br/>a clínica sem chamadas por 3 min]
  NOVA & SAI & MUDA --> COR[(integracao_correcoes<br/>só os códigos)]
```

- **"Não existe mais" só cancela com a prova e em duas vezes.** A leitura de uma reserva pelo código
  (`GET /bookings/{id}`, o link da própria reserva) não tem página na documentação: até dar certo uma vez na conexão
  (`reserva_individual_ok`, zerada quando a clínica conecta outro negócio ou outro token), "não encontrada" vale como
  "sem resposta". Com a prova, a primeira "não encontrada" só marca a hora da segunda conferência
  (`externo_sumiu_confirmar_em`, 10 minutos depois); a consulta sai só se a rodada do 12 não a encontrar de novo depois
  dessa hora, com alguma reserva achada na mesma rodada e menos da metade não encontrada (senão, "sem resposta"; se a
  rodada só tem marcadas, a `rx_reservio_a_conferir` manda junto até 2 reservas sem marca, como testemunhas). Com 5 ou mais não encontradas de uma vez (mais da metade das que responderam), a espera é de 1 hora e a
  RXSync é avisada (Central › Avisos), no máximo uma vez por dia por clínica (`conferencia_aviso_em`). A conferência
  antes do lembrete nunca cancela: "não encontrada" ali vira a tarefa `conferir`.
- **A rodada para na primeira falha.** O Reservio sem resposta numa conferência: o 12 não chama mais o Reservio para
  aquela clínica na rodada, e, por 3 minutos (`conferir_falhou_em`), a conferência antes do lembrete não chama o
  Reservio. A tarefa `conferir` antes do lembrete só sai na segunda falha seguida da clínica (`conferir_falhas`) ou
  com o lembrete para se perder (menos de 30 minutos; o 11 manda `perto`, e o "Abrir tarefas (conferir)" abre também
  as que passaram do teto de 20). A conferência antes do lembrete espera o Reservio até 5 segundos.
- **A tarefa `conferir`** ("Confira no Reservio (o lembrete não saiu)") é uma por consulta, avisada como as outras e
  fechada sozinha quando a conferência der certo. Também a abre: consulta sem reserva numa clínica com o Reservio, o 12
  com erro e a reserva sem horário que segurou o marco por 30 rodadas (`marco_parado_rodadas`).
- **A conferência geral do `sql/158`:** todas as integrações leem tudo de novo e conferem toda consulta dos próximos 60
  dias; no fim (ou em 6 horas, dizendo o que faltou), a Central › Avisos recebe os números de cada clínica, sem dado de
  paciente.
- **A releitura geral (DEC-312)** não para numa reserva antiga sem horário (o marco parado vale só para a leitura pela
  criação) e, no fim, o marco volta ao começo dela (`leitura_inicio_em`): a reserva criada no meio é lida.
- **A cancelada na RXSync nunca volta (DEC-313, substitui a volta da DEC-312):** cancelada pelo paciente, pela equipe
  ou pela assistente, a consulta continua cancelada, no horário dela, qualquer que seja o que o Reservio diz (só a que
  o próprio Reservio cancelou segue o Reservio). Se ele ainda tem a reserva ativa (no mesmo horário ou em outro), abre
  a tarefa "Cancele no Reservio", com o horário de lá (sem repetir a aberta nem a feita há menos de 6 horas), e a
  tarefa "conferir" dela sai sozinha. Só a tarefa de cancelar já aberta tira a consulta da lista "cancelar"; a
  "conferir" não (antes, tirava, e a consulta voltava). A equipe que marcar "Já fiz" sem cancelar lá vê a tarefa
  voltar depois de 6 horas, enquanto a reserva estiver ativa. **A cancelada sem a reserva ligada** (de antes de
  conectar, da planilha, a que não entrou no Reservio): a reserva do mesmo início e telefone criada antes do
  cancelamento fica ligada a ela (`ligc`, na gravação), que continua cancelada, e a tarefa abre na rodada seguinte
  (lista "cancelar"); nenhuma consulta nova confirmada nasce dela, nem de uma segunda reserva no mesmo início e
  telefone. Na contagem do dia, a reserva ativa no início de uma cancelada na RXSync (`janela_canceladas`) conta como
  "a equipe cancela lá". Risco aceito: a cancelada sem `alterado_em` (linhas antigas) segura também a reserva nova de
  verdade, que vira a tarefa. A reserva criada depois do cancelamento é uma
  consulta nova e entra (DEC-312; `rx_agenda_ligar_reserva` só liga a confirmada, `sql/159`).
- **A contagem do dia (DEC-312, `janela_contagem`):** "Reservio hoje" são os horários de hoje com reserva ativa (ou
  ainda sem a reserva lida); "RXSync hoje", as consultas confirmadas de hoje: as ligadas a uma reserva, depois da
  rodada, e (DEC-313) as sem o código de uma reserva (de antes de conectar, da planilha, a que não entrou no Reservio),
  à parte (`sem_codigo`, `sem_codigo_de`). O horário casa com a consulta pelo código do horário da reserva
  (`externo_evento_id`) com o mesmo início (até 1 minuto); sem ele, ou com o início mudado lá, a reserva do horário é
  buscada e casa pelo código da reserva, nunca só pelo início e pelo profissional, e a gravação corrige o horário. A
  consulta que passa a outra reserva (remarcada, levada ao Reservio) perde o código do horário antigo. A contagem só diz "igual" com tudo casado pelo código, nenhuma sem código e nenhuma página pulada. O horário
  cuja busca voltou vazia (bloqueio, pausa) não conta e aparece à parte, e a contagem diz "confira com a clínica" em vez
  de "igual" (`estado`: igual, confira ou diferente); o cuja busca trouxe só reservas de outros horários ("filtro
  ignorado") conta, e a contagem fica diferente, com a hora de cada um (`filtro_ignorado_horas`, DEC-318) para a equipe
  conferir no Reservio. **Antes da busca (DEC-318):** o horário que não casa pelo código procura a reserva que a RXSync
  já conhece (até 3: a do mesmo código do horário, como a cancelada lá, ou a do mesmo início e profissional, como a
  consulta ainda sem o código do horário) e a lê pelo código; achada, segue o caminho de sempre e a gravação guarda o
  código do horário. O filtro por horário (`filter[booking.event.id]`, `filter[event.id]`) só vem depois: o Reservio de
  verdade o ignora (CLI-904, 09/12/2026). Depois de um erro, a primeira contagem boa avisa na hora. O detalhe mostra o que não bate: trazidas agora,
  canceladas aqui e ativas lá, adiadas (mais de 10 por rodada, ou depois de uma falha do Reservio), fora da integração e
  só na RXSync (quem tira essa é a conferência, não a contagem).
- **O erro da leitura pela data** (fora de ordem, uma página que responde 4xx, como o link vencido, mais de 300 páginas
  sem chegar a hoje) avisa a Central uma vez, quando aparece, limpa o link e a próxima tentativa é 1 hora depois, do
  começo; a leitura pela criação e a conferência seguem. **A falha passageira** (429, sem resposta, erro do servidor;
  DEC-313) não espera 1 hora: a leitura continua do mesmo link na rodada seguinte (`janela_falhas`); na terceira
  seguida, vale como o erro (o aviso, o link limpo e 1 hora); a página com erro é pulada (até 2 por rodada), se o
  link dela permite saber a seguinte. Até 20 páginas por rodada; quando o link do Reservio traz `page[offset]` e
  `page[limit]`, as próximas pedem 100 por página.
- **A leitura pela data roda sempre (DEC-313):** também quando a leitura pela criação falha; só o token recusado para
  tudo. A conferência de cada consulta e a tarefa "Cancele no Reservio" também seguem.
- **Os estados da reserva (DEC-313):** um lugar só, pelos nomes da documentação ("accepted" e "confirmed" ativas,
  "rejected" e "canceled" canceladas). Estado fora da lista não entra na agenda e, na conferência (como a reserva sem
  horário), é "desconhecido": o lembrete daquela consulta não sai e ela vira a tarefa "conferir", sem parar a
  conferência das outras nem contar como falha do Reservio (`rx_reservio_conferencia_aplicar`, `sql/160`).
- **Uma rodada por clínica (DEC-313):** a rodada marca a clínica (`rodada_em`) antes de ler e, na gravação, solta só a
  própria marca (`rodada_marca`); outra rodada que comece antes, ou nos 10 minutos seguintes se a primeira parou no
  meio, não a lê. O "Sincronizar agora" do painel não olha a marca (risco aceito).

**O Reservio sem resposta (DEC-568).** O pedido de reserva nunca é repetido: a RXSync confere se ele entrou.

```mermaid
flowchart TD
  P[A assistente pede a reserva] --> R{O Reservio respondeu?}
  R -->|sim, criou| M[Marcada: confirma ao paciente]
  R -->|recusou o horário| O[Oferece outro horário]
  R -->|pediu para esperar, 429| T[Não entrou: pode tentar de novo]
  R -->|sem resposta ou erro do servidor| C[Lê as reservas criadas agora,<br/>até 2 vezes]
  C -->|achou a desta pessoa| M
  C -->|não achou ou não leu| S[sem_certeza: a assistente diz<br/>que vai confirmar e chama a equipe]
  S --> TA[(Tarefa confirmar:<br/>Hoje e WhatsApp de alertas)]
  TA -->|o paciente pede de novo| C
```

```mermaid
flowchart LR
  PAI([Painel: Agenda › Ajustes da agenda<br/>› Integração e planilhas › Reservio]) -->|conectar, configurar, horarios,<br/>pendencia_resolver, pendencia_reabrir,<br/>sincronizar, desconectar| W12[12]
  W10[10 assistente] -->|horarios_reservio, marcar_reservio,<br/>remarcar_reservio| W12
  W24[24 painel, 13 e API 26 a 28] -->|depois de criar, mudar<br/>ou cancelar| W12
  T([A cada 2 min]) --> W12
  W12 <-->|token decifrado no banco;<br/>401/403 = pausa| RES[Reservio API]
  W12 --> AG[(agendamentos<br/>integracoes_agenda<br/>integracao_pendencias<br/>grade_horarios)]
  W12 --> PAC[(pacientes)]
  W12 -->|pendências| EVO[WhatsApp de alertas<br/>da clínica]
  W12 -->|sem WhatsApp de alertas;<br/>token recusado| W02[02 Avisos]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel | 12 (`/integracao-agenda`) | `status`, `conectar` (token e ID do negócio opcional, os dois na tela desde o começo, DEC-197; testa com `GET /users/me` e para se não der 200; sem o ID, acha o negócio pelo token: um conecta, mais de um volta a lista `escolher_negocio`, nenhum pede o ID; essas duas respostas vêm com `token_ok` e o painel as mostra em tom neutro; o mesmo negócio não entra em duas clínicas, R-12; a clínica de teste só conecta com a confirmação "esta conta é só de teste"), `configurar` (os serviços que a assistente oferece, com o "quando usar" e o convênio; o profissional; os horários de atendimento), `horarios` (os horários livres de um serviço num dia, para a Nova consulta), `pendencia_resolver` ("Já fiz", em Hoje e no filtro "Para fazer no Reservio" da Agenda, DEC-248), `pendencia_reabrir` (o "Desfazer" do "Já fiz", por até 10 minutos, `sql/118`), `atualizar_opcoes` e `sincronizar` (os dois juntos no "Sincronizar agora" do ⋯), `desconectar` (também encerra as pendências). A página do Reservio salva cada campo ao sair, com o `configurar` de sempre; o conectar tem 2 passos (o token e os serviços), e o passo 2 junta os serviços marcados antes, porque a resposta do `conectar` vem sem eles. A clínica vem da sessão (DEC-097); `rx_painel_pode` decide (todas valem para a equipe). |
| 10 | 12 ("Quando chamado (24 ou IA do 10)", pela ferramenta "Call n8n Workflow Tool", sem webhook e sem senha, DEC-296) | `horarios`, `marcar`, `remarcar`. A clínica, a conversa e o telefone vêm do cadastro e do Webhook, nunca da IA. O 12 confere: serviço marcado (de convênio, só depois de o paciente dizer o convênio), horário livre no Reservio e na RXSync (bloqueios e consultas que o Reservio ainda não sabe, por profissional, R-07), antecedência, limite de dias e feriados. Marcar cria a reserva (com o paciente como cliente: nome, telefone e, se ele disse, e-mail; R-09) e só então grava a consulta, com o início e o fim do Reservio (R-02, R-03). Remarcar cria a reserva nova e muda a mesma consulta; a antiga vira pendência. O briefing nunca vai ao Reservio. |
| 24 | 12 ("Quando chamado (24 ou IA do 10)") | Depois de `agenda_criar`, `agenda_editar` e `agenda_cancelar` com `func_reservio = SIM` (painel, 13 com `origem = assistente`, API com `origem = api`). Criar e remarcar: reserva nova lá, na hora (R-01, R-04); se o Reservio recusar, a mudança é desfeita e o painel recebe o motivo e os horários livres. Cancelar e bloquear: pendência com quem fez (R-05). Com o Reservio conectado (e o token aceito), o pedido do painel sem o serviço do Reservio não é gravado: a `rx_agenda_reservio_exige` (`sql/118`) decide no banco e o 24 responde `erro: reservio_servico` (DEC-248); a edição que mantém o início e o fim da consulta (corrigir o nome, o telefone ou as observações) passa sem o serviço; o 13 e a API não passam por essa trava. O 13 marca com o código do serviço do Reservio (`reservio_servico_id`, conferido pelo nome no "Validar ação", DEC-368), e o "Pedido ao 12" do 24 o passa como `servico_id`, como o da Nova consulta. Sem um serviço do Reservio que dê para usar (o escolhido, o da consulta, o de mesmo nome ou o único marcado), a consulta vira a tarefa `lancar`, e o aviso diz o que fazer da próxima vez conforme quem marcou: escolher o serviço na Nova consulta (painel), dizer o nome do serviço como está no Reservio (assistente de gestão) ou mandá-lo no campo `servico` (API) (DEC-365). A resposta volta ao 24 ("Agenda Postgres") com `aviso_reservio` ou `erro: reservio`: o 24 recebe o que sai do último nó que roda, o "Resposta ao 24" (o "Gravar (24)" passa antes pelo "Token recusado (24)?", sem saída dupla; pente fino da camada 1, B-02; o `verificar.mjs` confere, como no 13, DEC-148). |
| 12 | `integracao_pendencias` (`sql/078`) | `cancelar`, `cancelar_antiga` (de uma remarcação), `lancar`, `bloquear` e, desde o `sql/158`, `conferir` ("Confira no Reservio (o lembrete não saiu)", fechada sozinha quando a conferência der certo, DEC-311) e, desde o `sql/322`, `confirmar` (a marcação da assistente ficou sem resposta: ver no Reservio e responder ao paciente, DEC-568), com `quem` (paciente, equipe, assistente de gestão, API, sistema). Avisadas uma vez (WhatsApp de alertas, com o nome, que manda olhar Hoje, "Precisa de você"; sem ele, Central › Avisos sem dado do paciente, R-11) e mostradas no painel (Hoje e o "Filtro" da Agenda, DEC-248) até "Já fiz" ou até a reserva voltar cancelada do Reservio. |
| Reservio | 12 → `agendamentos`, `pacientes` | A cada 2 minutos: o que é marcado direto no Reservio, pela data de criação (com 10 minutos de folga; a ordem da documentação, DEC-311). Reserva que veio sem o horário não deixa o marco andar e é lida de novo. A primeira leitura traz todas as reservas, página por página, e continua na rodada seguinte de onde parou (`leitura_link`) até a última (R-06); a reserva sem horário não segura essa releitura, e no fim o marco volta ao começo dela (`leitura_inicio_em`, DEC-312). A consulta cancelada na RXSync nunca volta: com a reserva ativa lá, fica cancelada e abre a tarefa "Cancele no Reservio" (DEC-313, substitui a volta da DEC-312). |
| Reservio | 12 → `agendamentos`, `integracoes_agenda` | A leitura pela data da consulta (DEC-312, `sql/159`): de 10 em 10 minutos, a lista de horários (`GET /events?sort=-start`), de 60 dias à frente até o começo de hoje no fuso da clínica, 20 páginas por rodada (`janela_link`, `janela_parcial`; DEC-313: a página com erro é pulada e a falha passageira continua na rodada seguinte, `janela_falhas`); para com erro se a ordem não vier respeitada. Horário sem consulta casada pelo código do horário da reserva (`externo_evento_id`, DEC-313): a reserva buscada pelo horário (`filter[booking.event.id]`, depois `filter[event.id]`; só vale a do horário pedido), até 10 por rodada para hoje e 10 para os outros dias, e gravada como na leitura pela criação; cancelada ou sem reserva, não buscada de novo por 6 horas (`janela_ignorar`). No fim, `janela_contagem` ("Reservio hoje / RXSync hoje", só números) e o aviso na Central (`janela_aviso_em`). |
| Reservio | 12 → `agendamentos`, `integracao_correcoes`, `integracao_pendencias` | A conferência (DEC-311, `sql/158`): a cada rodada, até 25 consultas ligadas a uma reserva, confirmadas, de 2 horas atrás a 60 dias à frente (`rx_reservio_a_conferir`: as das próximas 48 horas de 10 em 10 minutos, as outras de 6 em 6 horas, as mais perto primeiro; a não encontrada uma vez, só depois da hora marcada), menos as que a leitura acabou de trazer; para na primeira sem resposta. Não encontrada (com a prova): a primeira vez marca `externo_sumiu_confirmar_em`; cancelada, ou não encontrada de novo depois da hora: `cancelado`, com `cancel_plataforma`, e as pendências da consulta encerradas; outro horário: o horário do Reservio, com lembretes e presença recomeçando; ok: `externo_conferido_em`. Cada correção fica em `integracao_correcoes` (sumiu, cancelada, mudou, nova), só com os códigos, por 90 dias, de todas as clínicas (`rx_reservio_conferencia_aplicar`). |
| Painel ("Excluir", "Excluir todas as canceladas"), API | `integracao_reservas_excluidas`, `integracao_pendencias` → 12 | **A cancelada excluída não volta** (N1, DEC-313, `sql/160`): o gatilho antes de apagar guarda a reserva da consulta cancelada na RXSync (o código ou o início e a chave do telefone) e deixa a tarefa "Cancele no Reservio" aberta, sem a consulta; a leitura não traz a reserva guardada de volta (a sem código, liga pelo início e telefone e abre a tarefa). A reserva criada depois do cancelamento entra. O "Desconectar" marca a clínica antes de apagar, e o gatilho não guarda nada. **DEC-320 (`sql/167`):** sem a hora do cancelamento (linha antiga), vale a da exclusão (a reserva que o paciente marca de novo depois entra); a reserva guardada que o Reservio ainda tem ativa, remarcada lá, fica guardada com o horário novo (e a tarefa mostra o horário novo); a tarefa sem a consulta guarda o nome do paciente (o aviso e o painel o mostram; sai 1 dia depois de resolvida); o prazo do que fica guardado é do 03, todo dia, de todas as clínicas (`rx_integracao_limpar`: a sem código 2 dias depois do horário, a com código também 400 dias depois da exclusão). |
| 11 | 12 ("Quando chamado (24 ou IA do 10)", `acao: conferir`) | O lembrete de clínica com o Reservio que não foi conferido há 15 minutos (até 20 por rodada): confere aquela consulta (espera o Reservio até 5 segundos) e responde `enviar`. Sem reserva (também a de antes da conexão, DEC-313): não sai, e a tarefa `conferir`. Estado da reserva desconhecido (DEC-313): não sai, a tarefa `conferir` na hora, sem contar como falha da clínica. Sem resposta, não encontrada (aqui nunca cancela) ou token recusado: a tarefa `conferir` (`rx_reservio_conferir_pendencia`) só na segunda falha seguida da clínica (`conferir_falhas`) ou com o lembrete para se perder (`perto`); depois de uma falha, 3 minutos sem chamar o Reservio para a clínica. Mudou ou cancelada: corrige a agenda. O 11 não manda nada nessa rodada; o que ficou conferido sai na próxima, e o que não ficou e está para perder o lembrete (menos de 30 minutos, também o que passou do teto de 20) vira tarefa (`rx_reservio_lembrete_sem_conferencia`). |
| Reservio (antes) | | Até a DEC-311, a leitura era pela data de atualização e parava na primeira reserva antiga: reserva nunca alterada (com a data vazia), remarcação do evento e reserva apagada não chegavam (incidente de 07/12/2026). Consulta nova de lá não é criada quando a RXSync já tem uma confirmada com o mesmo início e telefone (DEC-093, DEC-116; até a DEC-312, também uma cancelada). Os horários de atendimento só trocam a grade com a leitura completa (R-10). |
| 12 | Reservio | Rede de segurança: o que entrou na RXSync depois de conectar por outro caminho e ficou para trás (há mais de 1 minuto, sem pendência; nunca importação por planilha nem bloqueio) é lançado na rodada; se não der, vira pendência `lancar`. |
| 12 | `integracoes_agenda` | O token é criptografado com `chave_integracao` e nunca volta ao navegador; o 12 não guarda execuções (N-54). Token recusado (401 ou 403 em qualquer chamada): `status = token_recusado`, aviso na Central uma vez, e nada mais vai ao Reservio até conectar de novo (R-08); a assistente não marca e passa para a equipe. |
| 12 | `cadastro` | Só roda para `func_reservio = SIM` e, desde a DEC-100, `ativo = SIM`. Com o Reservio ligado, o modo médicos não vale; a ocupação é por profissional do Reservio. |

## 13: assistente do dono (assistente de gestão)

```mermaid
flowchart LR
  PAI([Painel: chat do<br/>assistente de gestão]) --> W13[13 /assistente-dono]
  W10([10: mensagem do dono<br/>no WhatsApp, chamando<br/>pelo nome]) --> W13
  W13 --> IA[A IA do dono pelo 08<br/>o Claude, com outro modelo dele de reserva]
  IA -->|as 17 ferramentas| FER[Ferramenta do assistente<br/>do próprio 13, por dentro]
  FER -->|alterações: confere dono_pode_editar<br/>código de uso único ou a sessão| W24[24 /autoedicao]
  W24 -->|enviar_link = sim do dono<br/>DEC-099| CW
  FER -->|avisar_pacientes| CW[Chatwoot]
  T([A cada 15 min]) --> BR[Resumo do dia] --> EVO[WhatsApp do dono]
```

| Origem | Destino | O que passa |
|---|---|---|
| Painel ou 10 | 13 (`/assistente-dono`) | Pelo painel, a sessão de quem conversa (cabeçalho `x-rxsync-painel`); pelo 10, o código da clínica e um código de uso único que o 10 pede ao banco a cada mensagem (`rx_painel_codigo_criar`: 3 minutos, uma vez, preso à clínica e ao dono; DEC-148). O 13 acha a clínica pela `rx_painel_cliente` (a sessão ou o código; desde o `sql/100`, DEC-212, o token do link não vale) e nunca vê a chave interna do painel. Mais a mensagem e o histórico. Recusa sem o recurso do canal (pelo painel, `assistente_painel`, de todos os planos; pelo WhatsApp, `assistente_dono`, com a frase "pelo WhatsApp faz parte do plano Gestão"; DEC-326), com o assistente desligado ou com a conta pausada (Suspenso, Teste encerrado, Cancelado). |
| 13 | painel (resposta) | Desde o S11 (#203), o "Dizer o que mudou" (depois do agente, com os passos dele, `returnIntermediateSteps`) junta à resposta `confirmar` (o texto pergunta "Confirma?" e nada mudou), `mudou` (as ferramentas que mudam algo e deram certo, até 10, com o paciente e a hora na consulta) e `areas` (agenda, grade, ajustes, recado). Antes de responder, o "Conferir caminhos da resposta" confere cada caminho escrito (DEC-207, linha abaixo). O 10 manda ao WhatsApp só o texto, como antes. |
| 13 | 08 → Anthropic | **A IA pelo 08 (DEC-321):** o "Montar as instruções (dono)" (a linha "AGORA" e os médicos depois da linha "O QUE VALE SÓ PARA ESTA MENSAGEM") → "Montar o pedido à IA (dono)" → "Perguntar à IA (dono)" (o 08) → a ferramenta que a IA pediu, uma por vez, até 12 voltas → o "Agente IA (dono)" devolve a resposta e os passos (`intermediateSteps`) como antes. A falha do 08 segue pela saída de erro, como a do agente. |
| 13 | `uso_mensagens` | Limite diário de perguntas (`dono_limite_dia` da clínica; vazio = o `assistente_limite_dia` da `rx_recursos`: 20 no Essencial e no teste, 60 nos outros, DEC-326); cada resposta soma 1 na coluna `dono`. O "Desfazer" não conta. |
| Painel ou 10 | 13 → Ferramenta do assistente → banco → 24 | **O "Desfazer" (DEC-326, `sql/173`):** o botão do painel manda `desfazer` (o número da proposta) sem mensagem; no WhatsApp, "Rúbia, desfaz" (ou só "desfaz", logo depois da resposta dele, DEC-498) desfaz a última. O "É o Desfazer?" leva ao "Pedir o desfazer", que chama a Ferramenta com a ação `desfazer_ajuste`: o "Desfazer a mudança" (`rx_assistente_ajuste_desfazer`) confere o recurso do canal, o "Pode fazer alterações", a proposta (pelo painel, qualquer mudança do assistente nesta clínica, e fica quem pediu; pelo WhatsApp, a última de lá, e com uma proposta esperando a confirmação o "desfaz" é um "não" a ela), 24 horas da confirmação, uma vez só, sem outro pedido em andamento (2 minutos; sai se o 24 não gravou), que ela não criou algo novo e que o ajuste está como ela deixou (o retrato de depois); aí o "Montar o desfazer" manda ao 24 o retrato de antes, pelo mesmo "Pedir código (painel)" e "Executar no painel" de toda gravação. Depois de gravar (a confirmação e o desfazer), o "Guardar como ficou" (`rx_assistente_ajuste_gravada`) guarda o retrato de depois ou a hora do desfazer. A resposta ao painel leva `desfeito`, `mudou`, `areas`, a hora da mudança e, na recusa, o `erro`; a do "O que mudou" leva `desfazer` (as propostas que dá para desfazer). Ao abrir a conversa, o painel manda `desfazer` = `listar`: o "É a lista do Desfazer?" leva ao "Ler o que dá para desfazer" (`rx_assistente_ajuste_desfaziveis`) e o "Responder a lista do Desfazer" devolve `desfazer_lista` (sem IA e sem o limite). |
| Painel | 13 (Ferramenta do assistente) | **As ferramentas do plano (DEC-326):** no painel do Essencial, o "Achar cliente" tira das instruções e do pedido à IA o `ver_documentos`, o `ver_lista_espera`, o `ver_avaliacoes` e o `avisar_pacientes` (o que falta na `rx_recursos`: `documentos`, `fila`, `pesquisa`, `assistente_dono`), e o "Validar ação" recusa o pedido delas com a frase do plano ("… faz parte do plano Gestão"). |
| Agente do dono | Ferramenta do assistente → 24 (`/autoedicao`) | As 17 ferramentas chamam a "Ferramenta do assistente" do próprio 13 (DEC-148), com a ação fixa e a clínica e a sessão do "Achar cliente" (nunca da IA; o `verificar.mjs` confere). Ela só deixa seguir os campos de cada leitura e, sem a sessão, pede ao banco um código de uso único para o 24 ("Pedir código (painel)"). Pelo painel, com a sessão de quem conversa e sem código (DEC-119): o 24 aplica o papel da pessoa (`rx_painel_pode`) e o registro grava a pessoa (`via: assistente`); a equipe recebe "só o dono" no `ver_assinatura`. Pelo WhatsApp, com o código. Leitura: `ver_agenda`, `ver_grade`, `ver_resultados`, `ver_documentos`, `ver_lista_espera`, `ver_avaliacoes`, `ver_assinatura`, `ver_paciente` (só leitura). |
| Agente do dono | Ferramenta do assistente → 24 | Escrita: `criar_consulta`, `editar_consulta`, `cancelar_consulta`, `bloquear_horario`, `salvar_grade`. O `cancelar_consulta` não avisa o paciente (DEC-600), e o assistente diz isso. A permissão vem do cadastro (`dono_pode_editar`), nunca do pedido; o 24 recebe `origem: 'assistente'`. |
| Agente do dono | Ferramenta do assistente → 24 → 12 | **O serviço do Reservio ao marcar e ao remarcar (DEC-368, DEC-371, DEC-372):** com o Reservio conectado (`rx_agenda_reservio_exige`, a mesma regra do "Ler cadastro (ação)", DEC-372: com o token recusado, nada), o "Ler cadastros" lê os nomes dos serviços do Reservio da clínica (`integracoes_agenda.opcoes`, a lista que o 12 lê) e o "Achar cliente" põe nas instruções a regra "SERVIÇO DO RESERVIO" (só com o "pode fazer alterações"): a IA entende o serviço pelo que a pessoa disse ou pergunta, mostrando os nomes, e diz o serviço antes do "Confirma?". No `criar_consulta`, o "Ler cadastro (ação)" lê a mesma lista (com os códigos) e o "Validar ação" confere o `servico` pelo nome (sem diferença de maiúscula, acento ou espaço; nunca por parecido): bateu, o pedido ao 24 leva o nome como está no Reservio e o `reservio_servico_id`, que o "Pedido ao 12" passa ao 12 (a reserva sai na hora, sem a tarefa `lancar`); não bateu (ou veio vazio), nada é marcado e a ferramenta devolve `erro: servico_reservio` com os nomes (`servicos_reservio`), para a IA perguntar de novo. Com o serviço de lá, o pedido leva também `forcar = true`, como a Nova consulta (DEC-371): o 24 não confere a grade da RXSync, e quem confere o horário é o 12, no Reservio. O "conectado" do "Ler cadastro (ação)" é a regra do painel e do 24 (`rx_agenda_reservio_exige`): com o token recusado, a lista vem vazia e o pedido vai sem o serviço de lá e sem o `forcar`. Como o `forcar` faz o 24 pular também o conflito, o "Ler cadastro (ação)" confere o horário pedido com o `rx_ocupado` (o médico, o fim pelo tipo e a própria consulta, como o 24; coluna `reservio_ocupado`), e o "Validar ação" recusa com `erro: conflito` ("Nada foi marcado" ou "a consulta continua no horário de antes"), sem pedido ao 24: o `forcar` só pula a grade. O pedido que iria com o `forcar` sem essa conferência (o início ou o fim que a conferência do texto não aceita, como "T24:00:00" ou "08:59:60", ou o `reservio_ocupado` vazio) volta com `erro: horario`, sem pedido ao 24; o texto que o Postgres recusaria (o ano fora de 1900 a 2999, o fuso acima de 14 horas) chega vazio ao banco, e o nó não para (DEC-372). **A remarcação sem serviço (DEC-371):** ao editar, o "Ler cadastro (ação)" lê o horário da consulta e se ela está sem um serviço do Reservio que o 12 saiba usar (nem o dela, nem o único marcado; só a confirmada, não bloqueio, ligada a uma reserva ou criada depois da conexão); remarcada (outro início ou outro fim), vale a mesma escolha de quando marca (o nome, o código e o `forcar`, ou `servico_reservio` com os nomes e "Nada foi mudado"). A remarcação da consulta que já tem o serviço e a correção sem mudar o horário ficam como antes (o 12 usa o serviço que a consulta já tem lá). Sem o Reservio, a lista vem vazia e o pedido fica idêntico ao de antes. Nada muda no 10, no 12 nem no 24. Cenários `13_reservio_*`, `24_rsv_criar_assistente*`, `24_rsv_remarcar_assistente_sem_servico`, `12_rsv_24_criar_assistente` e `12_rsv_24_remarcar_assistente_sem_servico`. |
| Agente do dono | Ferramenta do assistente → banco → 24 | **Ajustes do painel (DEC-209, `sql/094`):** `ver_ajuste` lê o valor de hoje direto do banco (`rx_assistente_ajuste_estado`, no "Ler cadastro (ação)"; sem o token do painel e sem o link de pagamento do tipo). `propor_ajuste` confere o valor no "Validar ação" (tipo do campo, opções, limite, plano pela `rx_recursos`) e guarda a proposta ("Guardar proposta", `rx_assistente_ajuste_propor`: o que muda, antes e depois, 10 minutos); **nada é gravado**. `confirmar_ajuste` ("Confirmar proposta", `rx_assistente_ajuste_confirmar`) só entrega a proposta se ela é de **outra rodada** da conversa (a rodada sai do banco, no "Ler cadastros", uma por mensagem, e nunca passa pela IA), está dentro dos 10 minutos e é da mesma conversa (a sessão do painel ou o WhatsApp); aí o "Montar gravação" manda ao 24 a mesma ação e os mesmos dados (`salvar`, `faq_salvar`, `agenda_feriados_salvar`, as dos médicos e tipos e as das perguntas), e o 24 valida de novo e registra "pelo assistente de gestão". O que entra e o que fica de fora vem de uma lista só (`scripts/ajustes_assistente.json` e o catálogo do painel), embutida no "Validar ação" pelo `scripts/ia_listas.mjs` (o `verificar.mjs` confere com o banco e com o 24). **A confirmação (DEC-578):** as ferramentas que mudam a agenda, a grade e os recados só rodam com `perguntou = sim`: o "Achar cliente" olha se a fala anterior do assistente pediu a confirmação, e o "Validar ação" recusa sem ela. |
| 13 | painel e WhatsApp (resposta) | **"Conferir caminhos da resposta" (DEC-207):** depois do "Dizer o que mudou", cada caminho escrito na resposta é conferido com a lista dos caminhos de toque (embutida no nó pelo `scripts/ia_listas.mjs`). Caminho que não existe: troca pelo lugar do campo citado na frase ou pela tela com aquele nome; se não der, por 'procure "…" na lupa do painel'. Com troca, o "Marcar aviso do dia" (`rx_central_ia_caminho_aviso`) deixa sair um aviso por dia ("Notificar (caminho inventado)", Alertas), só com o número de trocas. A regra 12 das instruções (os lugares, com o que fica em cada um) é gerada da mesma lista, regravada sem a prospecção (DEC-224). |
| Agente do dono | 13 → 24 → Chatwoot | Link de pagamento (DEC-099): com `func_pagamento_link` ligado, ao marcar a consulta o assistente pergunta, junto com o "Confirma?", se manda o link ao paciente; `enviar_link = true` só com o sim. O 24 decide no banco (`rx_pagamento_equipe`, as regras do 10), manda o texto fixo e devolve `pagamento.mensagem` (enviado ou o motivo), que o assistente conta ao dono. |
| Agente do dono | Chatwoot | `avisar_pacientes`: recado operacional para até 30 consultas com conversa, contado como mensagem enviada. Antes, a `rx_painel_pode` (`assistente_recado`, "todos": a equipe pode, DEC-119); depois, o `painel_registro` com a pessoa. Até 10 recados por clínica em 24 horas (DEC-578). |
| 13 (a cada 15 min) | Evolution API, `estado_workflows` | O "já enviado hoje" fica no banco (`estado_workflows`, #84), não na memória do workflow. No `briefing_horario` (fuso da clínica), a agenda do dia (ou de amanhã à noite) vai para os números de `dono_whatsapp`; às segundas, com os números da semana. A última linha ensina a chamar o assistente pelo nome (DEC-498). Uma vez por dia (memória do workflow). Fica de fora a clínica interna. |
| 13 | 02 (Alertas) | Falha do agente do dono: "Notificar (erro do assistente)" leva só o tipo do erro (e o código HTTP, se houver), como o 01 (N-60); a mensagem crua não vai, porque um erro ao ler a resposta da IA traz o texto que ela escreveu, que pode citar paciente. O dono recebe "O assistente teve um probleminha…". Cenários `13_erro_assistente_*`. |

## 14: relacionamento

```mermaid
flowchart LR
  T([A cada 10 min<br/>+ 1 a 3 min]) --> ESC[Escolher 1 paciente<br/>por clínica]
  ESC --> G[Convite do Google<br/>sem resposta à pesquisa]
  ESC --> R[Retorno vencido]
  ESC --> RE[Convite para quem sumiu]
  ESC --> F[Convite a quem<br/>faltou ontem]
  G & R & RE & F --> DEC{Pode enviar agora?}
  DEC -->|sim| CW[Chatwoot]
  DEC --> REG[(relacionamento_envios)]
  CW --> U[(uso_mensagens)]
```

| Origem | Destino | O que passa |
|---|---|---|
| 14 | `cadastro`, `agendamentos`, `pacientes` | Clínica ativa, fora do Essencial, com WhatsApp conectado; dia útil das 9h às 18h no fuso dela e fora de feriado. Só pacientes com `conversou_em` e sem `nao_contatar_em`. |
| 14 | `relacionamento_envios` | Limites: o da clínica por dia (`relac_limite_dia`, 10 a 100; vazio = 30), 10 por dia nas 2 primeiras semanas, 5 por hora. Pulado ou erro = 1 dia de fora; 2 convites sem resposta = para. |
| 14 | `clinica_ultimo_envio` | `rx_reservar_envio` com 90 s: duas mensagens iniciadas pela clínica (14 e 28) nunca saem coladas. |
| 14 | Chatwoot | Lê a conversa antes (não manda se está acontecendo agora, nem para quem respondeu SAIR/PARAR depois do último aviso) e envia um texto sorteado entre 3, sempre com "responda SAIR". O de quem faltou (`func_falta`, DEC-601) é um texto só, e vale só no dia seguinte à falta. |

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]. As listas do que já saiu (o histórico) não levam rótulo.

1. **[anotação]** **Uma leitura a mais por mensagem.** A `rx_recursos` roda junto com o "Ler cadastro" do 10 (uma consulta pequena
   em `recursos_liberados`, pelo índice); não muda o número de chamadas ao banco.
2. **[anotação]** **Remarcar não oferece o horário antigo à fila** (DEC-104). A remarcação da IA muda a mesma consulta, e o 11 só
   oferece vaga de consulta cancelada; é o mesmo que já acontece quando a equipe muda o horário pelo painel.
3. **[risco aceito, DEC-140]** **Código do Reservio repetido no 12.** "Executar ação" (painel), "Sincronizar" (a cada 2 min), "Agenda do Reservio"
   (assistente) e "Levar ao Reservio" (24) têm cada um uma cópia inteira do adaptador (cerca de 38 mil letras). O trecho
   termina na marca "fim do código compartilhado" e o `verificar.mjs` recusa cópias diferentes (DEC-140, DEC-173).
4. **[anotação]** **O Reservio não cancela, não muda e não bloqueia pela API** (DEC-173). Remarcar cria uma reserva nova e deixa a
   antiga como pendência; cancelar e bloquear viram pendência. Até a equipe fazer lá, o horário fica ocupado no Reservio.
5. **[anotação]** **Fila de espera com o Reservio:** o 11 continua oferecendo vagas de consultas canceladas na RXSync; a assistente
   marca a vaga pelo `marcar_reservio`, que confere no Reservio (a vaga só existe lá depois que a equipe cancela).
6. **[risco aceito, DEC-142]** **Banco fora na conferência da assinatura = segue** (N-06, DEC-142). Desde o PR 1 de 22/10/2026, o "Assinatura
   vale?" continua se falhar, e a mensagem do paciente segue sem a conferência (mesmo no modo recusar): sem o banco, o
   resto do 10 também falha e o 01 avisa. A escolha é atender o paciente.
7. **[anotação]** **O que conta como "a equipe respondeu"** (`sql/074`, P4 da #203). É a mesma regra do "Verificar silêncio humano": a
   mensagem nova para o paciente que não é nota interna nem da credencial da assistente ("Assistente RXSync"). Uma
   mensagem da API Enterprise (workflow 28, pela credencial "Chatwoot - Admin") também conta: fecha o chamado, como já
   faz a assistente ficar quieta.
8. **[risco aceito, DEC-272]** **Depois de uma reconexão, conversas podem ficar 12 horas caladas.** A Evolution reentrega
   também as mensagens antigas do próprio aparelho da clínica, que entram no Chatwoot como resposta da equipe com a hora
   da importação; o "Verificar silêncio humano" conta isso como a clínica respondendo agora. O erro é para o lado seguro
   (calar), e a clínica vê a conversa no Chatwoot.
9. **[risco aceito, DEC-272]** **O carimbo de hora depende da Evolution guardar as mensagens**
   (`DATABASE_SAVE_DATA_NEW_MESSAGE=true`, conferido `true` pelo Jean em 05/12/2026). Sem o carimbo, a defesa contra o histórico é só a rajada (4 conversas ou mais
   em 3 minutos): uma reconexão que despeja 1 a 3 conversas é respondida, e numa caixa muito movimentada uma mensagem
   nova sem carimbo pode ficar sem resposta. A mensagem de quando o WhatsApp estava fora (mais de 10 minutos) fica sem
   resposta e sem chamado.
10. **[anotação]** **A retomada saiu do 10** (DEC-282): os nós da retomada não existem mais no workflow. Depois da
   publicação da DEC-272 (05/12/2026), não havia nenhuma execução do 10 em espera (conferido pelo conector só de
   leitura e pelo Jean).
11. **[risco aceito, DEC-282]** **A pergunta repetida que sobra sozinha não sai.** Quando a IA repete a pergunta mesmo
   depois do pedido de outra resposta (ou usou uma ferramenta, e pedir de novo poderia repetir uma ação), a pergunta
   sai da resposta; se ela era a resposta inteira, nada sai, e a pessoa escreve de novo. A conferência é por palavras
   parecidas (70% das palavras em comum, ou a mesma frase): uma pergunta legítima parecida com a anterior (oferecer
   outros horários com a mesma frase) também conta como repetida e é reescrita.
12. **[anotação]** **Os balões custam uma resposta só** na franquia (`uso_mensagens`), como antes; cada balão é uma
   mensagem no Chatwoot e no WhatsApp. A pessoa que escreve no meio dos balões recebe o resto deles, e a mensagem dela
   é respondida pela execução seguinte.
13. **[risco aceito, DEC-307]** **O detalhe novo depende de a IA chamar a acionar_equipe de novo.** O prompt manda chamar
   com só o detalhe novo quando o pedido já está com a equipe (o "Montar" diz qual), e o banco junta; se a IA não chamar,
   o detalhe fica só na conversa (a equipe vê no WhatsApp da clínica), sem outro aviso. A conversa nova é medida nas
   mensagens que o Chatwoot devolve (as mais recentes da conversa): a resposta a um lembrete do 11 enviado há menos de
   12 horas conta como a mesma conversa (o lembrete é da assistente), sem nova apresentação.
14. **[risco aceito, DEC-327]** **A mensagem da clínica sem registro na Evolution** (DEC-327). O fromMe chega como "incoming"; sem o registro
   na Evolution, o 10 não sabe que foi a clínica que mandou. Na conversa com um número de `dono_whatsapp`, ela para no
   "É o dono?" (nem responde nem conta): a mensagem de verdade do dono sem o registro (a Evolution fora ou lenta, um áudio
   não gravado) também fica sem resposta. Na conversa com um paciente, segue como antes ao atendimento (DEC-272): se a
   Evolution não achar a mensagem que a clínica mandou ao paciente, a assistente pode responder a ela.
15. **[risco aceito, DEC-498]** **O nome no começo de uma frase sobre ela.** "Rúbia já respondeu a paciente?" começa com o nome e conta
   como chamada. O áudio de um número autorizado é transcrito antes de se saber se ele chama.
16. **[anotação]** **Os avisos do 10 rodam antes do ramo da IA** (DEC-364). Pela ordem do n8n (o ramo de cima no
   desenho roda inteiro antes do de baixo, DEC-360), o "Chamado aberto agora?" fica acima do "Mandar o recebi?" e o
   "Avisar (assinatura)?" acima do "Seguir?": se o "Perguntar à IA" ou o "Enviar resposta no Chatwoot" falham (eles não
   continuam se falhar), o aviso já saiu. O aviso do dono não confirmado passa pelo "Avisar hoje (dono)?": com a marca do
   dia já gravada, o Postgres devolve `{success: true}` e o aviso não sai de novo. Nó novo que só avisa, ao lado de um
   ramo que pode parar a execução, fica acima dele no desenho. Desde a DEC-493, o "Perguntar à IA" tem a saída de erro:
   a equipe é chamada antes, e só então a execução para, no "Ver a resposta da IA" (um nó do caminho de sempre, para a
   falha aberta no 01 fechar sozinha quando a IA volta a responder, DEC-349).

**Auditoria "pente fino" de 19/10/2026** (cruzamentos de 20 e 21/10/2026, [`docs/auditorias/`](../auditorias/LEIA-ME.md), DEC-118):
- #155 e #156 resolvidas no pacote 3 (DEC-122 e DEC-123). A regra do "parar" é a mesma no 11 e no 14 (a do 10 saiu com a retomada, DEC-282) e o
  `verificar.mjs` confere (DEC-123); a cópia dupla do adaptador do Reservio no 12 continua (ponto 3).

- **Formato do assistente de gestão (#225, item 24):** o 13 limpa o Markdown que o modelo às vezes devolve (`**`, `#`, listas com `*`) no "Dizer o que mudou", antes de responder ao painel e ao WhatsApp; o prompt traz os lugares do painel tirados da lista de caminhos (regra 12) e o `verificar.mjs` confere cada caminho. Lugar novo no painel: acrescentar na regra 12.


## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-568](../decisoes.md#dec-568) · O Reservio sem resposta: a RXSync confere na hora, a assistente diz que vai confirmar, e a equipe recebe a tarefa `confirmar` (`sql/322`)
- [DEC-579](../decisoes.md#dec-579) · Com o agendamento desligado, a assistente passa o pedido de consulta para a equipe (`acionar_equipe`)
- [DEC-575](../decisoes.md#dec-575) · O limite do dia por conversa, do áudio e das consultas futuras (`sql/342`)
- [DEC-567](../decisoes.md#dec-567) · O mesmo horário no mesmo instante: o banco confere de novo na hora de gravar (`sql/321`)
- [DEC-586](../decisoes.md#dec-586) · O silêncio que a clínica encontra ao testar se explica
- [DEC-585](../decisoes.md#dec-585) · A assistente da clínica lembra da conversa de agora inteira
- [DEC-578](../decisoes.md#dec-578) · O assistente de gestão só muda algo depois do "Confirma?", conferido pelo sistema, e até 10 recados por dia
- [DEC-554](../decisoes.md#dec-554) · O recado do 13 sai uma vez por conversa
- [DEC-551](../decisoes.md#dec-551) · O 12: reconectar outro negócio recomeça a leitura, a reserva antiga não volta como nova, a rodada não para numa reserva já lida e as listas vêm inteiras
- [DEC-557](../decisoes.md#dec-557) · A assistente só atende a mensagem do WhatsApp com o remetente conferido na Evolution (`sql/328`)
- [DEC-376](../decisoes.md#dec-376) · O Pacote C da #265: a coluna `cadastro.token_autoedicao` passa a `chave_interna` (`sql/203`); os workflows 12 leem e gravam pelo nome novo
- [DEC-017](../decisoes.md#dec-017) · Telefone é contato; como achar o paciente
- [DEC-018](../decisoes.md#dec-018) · Regras de construção do workflow 10
- [DEC-019](../decisoes.md#dec-019) · Qual credencial do Chatwoot envia cada mensagem
- [DEC-021](../decisoes.md#dec-021) · Item 27 (Reservio por médico) fora do Projeto 1
- [DEC-615](../decisoes.md#dec-615) · O convite do Google a quem não respondeu à pesquisa (o 14) perde o "também"
- [DEC-602](../decisoes.md#dec-602) · "Assistente virtual" sai de tudo; o aviso só com o nome da clínica não conta como apresentação
- [DEC-601](../decisoes.md#dec-601) · O 14 convida a remarcar quem faltou ontem (`sql/363`)
- [DEC-022](../decisoes.md#dec-022) · Workflow 14: avisos de retorno e convites, com limites
- [DEC-024](../decisoes.md#dec-024) · SAIR e "não contatar"
- [DEC-025](../decisoes.md#dec-025) · Pesquisa de satisfação
- [DEC-026](../decisoes.md#dec-026) · Convite para avaliar no Google
- [DEC-027](../decisoes.md#dec-027) · Mensagens de relacionamento só para quem já conversou
- [DEC-028](../decisoes.md#dec-028) · Workflow 14 não envia em feriado
- [DEC-034](../decisoes.md#dec-034) · Números da equipe
- [DEC-041](../decisoes.md#dec-041) · O assistente de gestão só lê pacientes
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-065](../decisoes.md#dec-065) · Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo
- [DEC-091](../decisoes.md#dec-091) · Link de pagamento fixo, marcação de "paga" e filtro de não pagas
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-099](../decisoes.md#dec-099) · Link de pagamento para a consulta marcada pela equipe, só quando ela pede
- [DEC-093](../decisoes.md#dec-093) · Importação da agenda por planilha, no molde da DEC-040
- [DEC-471](../decisoes.md#dec-471) · O lembrete (11) não repete "consulta de Consulta" nem diz o nome do paciente no lugar do serviço (o evento do Reservio com o nome do cliente, no 12), e o "Marcar lembrete" tenta 3 vezes
- [DEC-546](../decisoes.md#dec-546) · A fila só oferece a vaga dentro da grade e fora de feriado
- [DEC-547](../decisoes.md#dec-547) · A consulta remarcada pela equipe é lembrada de novo (`sql/317`)
- [DEC-549](../decisoes.md#dec-549) · Quem remarca pela assistente em cima da hora não recebe o lembrete
- [DEC-500](../decisoes.md#dec-500) · "da Clínica ...", "da Dra. ...", "do Dr. ..." e "de" nos outros nomes (na apresentação do 10, "da"), por uma regra só (`scripts/de_clinica.mjs`), na apresentação do 10, nas mensagens do 11 e do 14 e no recado do 13
- [DEC-329](../decisoes.md#dec-329) · A consulta importada sem telefone (também da planilha) volta a ser lembrada quando ganha o telefone, se a importação foi com "Mandar lembrete"
- [DEC-470](../decisoes.md#dec-470) · A marca `lembretes_enviados` não quer dizer que o lembrete saiu: o painel conta só o que saiu
- [DEC-328](../decisoes.md#dec-328) · A importação pelo arquivo .ics: a consulta sem telefone entra com o lembrete desligado (o 11 não a lembra)
- [DEC-100](../decisoes.md#dec-100) · Reservio só sincroniza clínica ativa
- [DEC-116](../decisoes.md#dec-116) · Reservio: a consulta importada fica ligada à reserva
- [DEC-173](../decisoes.md#dec-173) · Reservio manda nos horários: serviços marcados, horários e reserva na hora, equipe pelo mesmo caminho, pendências
- [DEC-119](../decisoes.md#dec-119) · Webhook do Chatwoot assinado (observar → recusar), dono conferido no Chatwoot e chat do painel com a sessão de quem conversa
- [DEC-122](../decisoes.md#dec-122) · IA da agenda: só a própria consulta, as regras da grade no banco; SQL novo falha rápido (lock_timeout)
- [DEC-123](../decisoes.md#dec-123) · Aviso à equipe que não saiu, uma retomada por mensagem, lembrete com 3 tentativas e a mesma regra do "parar"
- [DEC-102](../decisoes.md#dec-102) · Plano numa regra só (rx_plano): vazio ou desconhecido é Essencial; descer desliga os botões do Gestão
- [DEC-103](../decisoes.md#dec-103) · Botão "Agenda por médico": o modo médicos só liga com ele; quem já usava foi ligado
- [DEC-104](../decisoes.md#dec-104) · A IA dos pacientes remarca a mesma consulta (remarcar_agendamento)
- [DEC-105](../decisoes.md#dec-105) · Exclusões do titular ficam no fim do contrato; data do aceite num formato só; vaga da fila limpa
- [DEC-148](../decisoes.md#dec-148) · Entre os workflows, um código de uso único pedido ao banco; a IA nunca escolhe a clínica; sai a entrada "ações" do 13
- [DEC-149](../decisoes.md#dec-149) · Os contatos da clínica que sai saem do Chatwoot, com proteções; os antigos só com o "pode" do Jean
- [DEC-157](../decisoes.md#dec-157) · A assistente se apresenta pela frase da clínica; sem texto fixo de emergência (o S6 não será feito)
- [DEC-171](../decisoes.md#dec-171) · "Atendendo só no teste" ao abrir o painel e "Precisam de você" em Hoje (pedido de pessoa e urgência), com prazo de 30 dias
- [DEC-176](../decisoes.md#dec-176) · Grupos e status nunca são atendidos: na conexão (Evolution) e no atendimento (10; o 52 saiu com a prospecção, DEC-224)
- [DEC-194](../decisoes.md#dec-194) · O aviso interno "Aviso NÃO chegou à clínica" sem o nome, o telefone e o motivo do paciente
- [DEC-195](../decisoes.md#dec-195) · O horário de cada mensagem nos Termos e a "mensageria interna" na Política, na próxima versão de cada um
- [DEC-197](../decisoes.md#dec-197) · "Ajustes da agenda"; "Como a clínica recebe" com o link de cada tipo; token e ID do negócio juntos no Reservio; a lista de plataformas (que saiu da tela do Reservio pela DEC-248)
- [DEC-207](../decisoes.md#dec-207) · Os lugares do assistente de gestão gerados da lista oficial e o "Conferir caminhos da resposta"
- [DEC-209](../decisoes.md#dec-209) · O assistente de gestão muda os ajustes do painel com proposta e confirmação
- [DEC-220](../decisoes.md#dec-220) · "Números que ela não responde" com até 3000 letras (antes, 300): painel, Central (`sql/106`) e workflows 13, 22 e 24; o 10 lê a lista longa (cenários com 200 números)
- [DEC-248](../decisoes.md#dec-248) · as telas do Reservio no padrão do painel: o que fazer no Reservio em Hoje e no "Filtro" da Agenda, com "Já fiz" e "Desfazer" (`pendencia_reabrir`, `sql/118`); a Nova consulta só com os horários livres e o serviço do Reservio obrigatório (`rx_agenda_reservio_exige`, no 24)
- [DEC-257](../decisoes.md#dec-257) · O 10 ignora o contato-robô da Evolution no Chatwoot (`123456`)
- [DEC-272](../decisoes.md#dec-272) · Só mensagem nova, uma vez cada; 12 horas caladas depois da clínica; sem retomada; o arquivo vai para a equipe
- [DEC-282](../decisoes.md#dec-282) · A naturalidade da assistente: o arquivo recebido com "Recebi, obrigada!", sem anunciar limitação; a apresentação uma vez, na primeira resposta; a resposta em até 3 balões, uma pergunta por vez e sem repetir (conferido no "Preparar a resposta"); a retomada fora do 10
- [DEC-296](../decisoes.md#dec-296) · Avisos internos e ferramentas da IA sem senha: os "Notificar (assunto)" chamam o 02, e o `acionar_equipe`, o `registrar_avaliacao` e as `*_reservio` chamam o 10 e o 12 por dentro do n8n; a credencial "Evolution API" só nos nós que chamam a Evolution
- [DEC-588](../decisoes.md#dec-588) · Os acertos do treino: a passagem para a equipe sem pergunta aberta e com a volta dela, "este número" aceito, a agenda que ainda não abriu e a urgência sem telefone repetido
- [DEC-587](../decisoes.md#dec-587) · Com a assistente calada, a urgência continua sendo lida: volta para ela, ou avisa a equipe quando a clínica já está na conversa
- [DEC-307](../decisoes.md#dec-307) · A apresentação na primeira resposta de cada conversa (o primeiro contato ou 12 horas sem mensagem, calculado no "Montar"); sem "Entendi" vazio ao cumprimento; nunca a mesma frase duas vezes (conferido no código); o detalhe novo no mesmo pedido da equipe, sem outro aviso (`sql/146`)
- [DEC-311](../decisoes.md#dec-311) · Reservio (incidente de 07/12/2026 na CLI-904): a leitura pela data de criação, a conferência reserva por reserva a cada rodada, o 11 conferindo antes do lembrete, a tarefa "conferir" quando o Reservio não responde e a conferência geral do `sql/158`, com os números na Central
- [DEC-312](../decisoes.md#dec-312) · Reservio (o incidente continuou em 08/12/2026): a leitura pela data da consulta, a releitura geral que não para e volta o marco ao começo, a cancelada aqui e remarcada lá que volta, a cancelada de outro lugar que não impede a nova e a contagem "Reservio hoje / RXSync hoje" (`sql/159`)
- [DEC-313](../decisoes.md#dec-313) · Reservio (a revisão independente de 08/12/2026): a cancelada na RXSync nunca volta (a reserva ativa lá abre a tarefa "Cancele no Reservio"), a leitura pela data roda sempre e pula a página com erro, a contagem casa pelo código e conta as confirmadas sem código, a consulta de antes de conectar só recebe lembrete conferida, os estados da reserva pela documentação, o 429 sem a espera de 1 hora e uma rodada por clínica (`sql/160`)
- [DEC-316](../decisoes.md#dec-316) · A regra que cala (o `ativo` NAO, a caixa sem clínica no ar, a conversa atribuída) avisa em Alertas, um por clínica por dia, e o teste de ponta a ponta do 10 sem celular (`sql/163`)
- [DEC-318](../decisoes.md#dec-318) · Reservio: o horário que não casa procura primeiro, pelo código, a reserva que a RXSync já conhece (o filtro por horário, que o Reservio ignora, só depois), e a contagem diz as horas dos horários sem reserva achada
- [DEC-319](../decisoes.md#dec-319) · A mensagem do WhatsApp que chega antes do go-live espera até 1 hora a clínica ir ao ar e é respondida uma vez, só a última de cada conversa (`sql/166`)
- [DEC-365](../decisoes.md#dec-365) · A #220 dividida: a parte 1 (o Reservio certo para quem já usa) na `main`; o aviso "Lance também no Reservio" conforme quem marcou; a parte 2 listada
- [DEC-368](../decisoes.md#dec-368) · O assistente de gestão escolhe o serviço do Reservio ao marcar: entende ou pergunta pelo nome dos serviços de lá, confere o nome (nunca por parecido) e passa o código ao 12 pelo 24; nome que não bate não marca e volta com os nomes
- [DEC-371](../decisoes.md#dec-371) · O assistente de gestão com o Reservio segue a Nova consulta: o serviço de lá vai com o `forcar` (quem confere o horário é o Reservio, não a grade da RXSync), e a remarcação da consulta sem serviço do Reservio pede o serviço (entende ou pergunta)
- [DEC-372](../decisoes.md#dec-372) · O assistente de gestão com o Reservio: o horário sem conferência nunca vai com o `forcar` (`erro: horario`), o horário que o Postgres recusa não para o "Ler cadastro (ação)", e as instruções usam o `rx_agenda_reservio_exige`
- [DEC-375](../decisoes.md#dec-375) · As perguntas antes de agendar com o Reservio pelo WhatsApp (o 10 e o 12, `sql/202`): a chave própria nasce desligada; ligada, as gerais e as do serviço do Reservio, depois do horário e antes da reserva, e as respostas só na RXSync
- [DEC-320](../decisoes.md#dec-320) · Reservio, os riscos menores da cancelada que a equipe excluiu: a hora do cancelamento nunca vazia, a reserva remarcada lá guardada com o horário novo, a limpeza pelo 03 e o nome na tarefa sem a consulta (`sql/167`)
- [DEC-326](../decisoes.md#dec-326) · O assistente de gestão no painel em todos os planos (`assistente_painel`), o limite da `rx_recursos` (20 ou 60) e o "Desfazer" de 24 horas no 13
- [DEC-492](../decisoes.md#dec-492) · Os modelos novos por chave no 10 e no 13 (o Sonnet 5.6)
- [DEC-606](../decisoes.md#dec-606) · A reserva do Claude é outro modelo do Claude; a OpenAI fica com o áudio, a foto e o PDF
- [DEC-321](../decisoes.md#dec-321) · A IA do 10 e do 13 pelo 08 (o Claude Sonnet 5.5, esforço baixo, com a OpenAI de reserva), sem o nó de agente; cada clínica passa quando a chave e os Termos v14 deixam (a espera pelos Termos v14 saiu na DEC-332)
- [DEC-327](../decisoes.md#dec-327) · Mensagem da própria clínica nunca é pergunta ao assistente de gestão
- [DEC-498](../decisoes.md#dec-498) · No WhatsApp, o assistente de gestão só responde quando é chamado pelo nome
- [DEC-358](../decisoes.md#dec-358) · A regra `Channel::WebWidget` do 10 (`rx_mensagem_reservar`, `sql/163`) fica depois de a caixa do site sair do Chatwoot: ela protege qualquer caixa de chat de site que não seja de uma clínica; hoje, na prática, o chat de teste (o comentário do "Reservar mensagem")
- [DEC-364](../decisoes.md#dec-364) · O 10 avisa mesmo quando a IA falha (os IF dos avisos acima do ramo da IA) e o aviso do dono não confirmado sai uma vez por dia (o "Avisar hoje (dono)?")
- [DEC-430](../decisoes.md#dec-430) · O custo da IA sem nada de fora (`sql/240`): o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09 gravam na `ia_uso` pela `rx_ia_uso_registrar`; o Whisper pelo preço por minuto (`audio_segundos`)
- [DEC-435](../decisoes.md#dec-435) · A leitura de foto e PDF dos pacientes no `gpt-6-luna` (`sql/244`); se ela falhar, o atendimento segue e a pessoa recebe resposta
- [DEC-434](../decisoes.md#dec-434) · O áudio dos pacientes no `gpt-transcribe` (`sql/243`), com o preço por minuto e a duração lida no arquivo pelo "Medir o áudio"
- [DEC-436](../decisoes.md#dec-436) · O paciente não fica sem resposta quando o áudio não vira texto (o arquivo não baixa, ou a OpenAI recusa ou demora: o 10 continua), e o documento ilegível também avisa a equipe pelo "Precisa de você"
- [DEC-461](../decisoes.md#dec-461) · As três leituras da conversa no Chatwoot tentam 3 vezes; o envio ao paciente, nunca
- [DEC-493](../decisoes.md#dec-493) · A IA não respondeu (a recusa do Claude, ou as duas fora): abre o "Precisa de você" e avisa a clínica (`sql/283`); e a falha em série da leitura conta também o ilegível, o áudio sem texto e o documento que não baixou
- [DEC-437](../decisoes.md#dec-437) · O segundo arquivo ou áudio que a assistente não leu (`sql/245`): com o "Precisa de você" já resolvido, abre outro e avisa; a pessoa recebe resposta de novo, menos nos arquivos em sequência; e a falha em série da leitura (3 seguidas) avisa a RXSync na Central, uma vez por dia
