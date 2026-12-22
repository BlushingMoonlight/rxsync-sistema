# Auditoria "pente fino" dos workflows do n8n e do banco (19/10/2026)

**Só leitura.** Nada foi corrigido; não houve PR nem Issue nova. Base: `main` do `rxsync-sistema` (10ae9da, depois do #145) e do `rxsync` (104ace5). Seis ajudantes, um por área, com o banco de teste local (todos os SQL até o 048 aplicados; os 383 cenários existentes passam) e o simulador. Antes de acusar, cada um leu o CLAUDE.md, o `docs/decisoes.md`, os mapas e as 26 Issues abertas: o que já tinha Issue, ponto de atenção ou DEC ficou fora da tabela (está na seção "Já conhecidos" de cada anexo).

**Conferência do Claude principal:** reli no código os achados F-01, F-02, F-03, A-01, A-02, A-05 e W-01, e os sete se confirmam. A-01 continua "provável": quem forja o pedido precisa acertar o número da última mensagem da conversa, que é sequencial.

**Totais:** 59 achados novos. P1: 3 · P2: 10 · P3: 27 · P4: 19. Confirmados: 52; prováveis: 7 (A-01, A-09, A-11, A-13, C-09, F-06, F-07).

| Área | P1 | P2 | P3 | P4 |
|---|---|---|---|---|
| Sistema 00–05 (S) | 0 | 1 | 2 | 6 |
| Atendimento 10–14 (A) | 1 | 4 | 6 | 3 |
| Clientes 20–29 (C) | 0 | 1 | 4 | 5 |
| Financeiro 30–32 (F) | 2 | 1 | 4 | 1 |
| Site 40–42 (W) | 0 | 1 | 4 | 3 |
| Marketing 50–54 (M) | 0 | 2 | 7 | 1 |

## 1. Tabela (todos os achados, do mais grave ao mais leve)

As provas completas (trecho exato, caminho de execução e comando com a saída) estão nos anexos, um por área, no fim deste arquivo.

| nº | grav. | confiança | área | onde | problema | prova (curta) | correção sugerida | Issue/DEC |
|---|---|---|---|---|---|---|---|---|
| A-01 | P1 | provável | Atendimento | 10 · "É o dono?" → "Perguntar ao assistente do dono" → "Responder ao dono" | Com o webhook forjado da #91, basta pôr `sender.phone_number` = número do dono para o pedido ir ao assistente de gestão com o token verdadeiro da clínica, e a resposta (agenda com nomes e telefones, resultados; e, com `dono_pode_editar`, cancelar consultas e mandar recados aos pacientes) sai na conversa indicada no próprio pedido | o telefone e a conversa vêm só do `body`; "Responder ao dono" posta em `body.conversation.id` | conferir a origem do webhook (#91) **e** ler o telefone do contato pelo Chatwoot (GET da conversa com a credencial), nunca do `body`, antes de desviar para o 13 | novo dentro da #91 |
| F-01 | P1 | confirmado | Financeiro | 20 "Montar linha" + 31 "Decidir" / "Atualizar valor no Asaas" (+ 30 "Achar link") | Quando a clínica refaz o aceite antes de pagar e troca o **ciclo** (mensal ↔ anual à vista), o cadastro muda o valor e o ciclo, mas a assinatura do Asaas continua com o ciclo antigo. O 31 manda só o valor novo: **R$ 2.990 por mês** numa assinatura MONTHLY (ou R$ 299 por ano numa YEARLY). | Simulado: depois do 2º aceite, o cadastro ficou `anual / avista / 2.990,00` com `asaas_valor=299`, `sub_1`. O 31 "Decidir" gerou `atualizar_valor` com `valor: 2990`. O corpo é só `{value, updatePendingPayments:true}`. | Enquanto `asaas_cobranca_em` estiver preenchido, o 20 não aceita mudar `_ciclo`/`_forma_pagamento`/`plano` (ou trata como "já avançou"). O 31 compara também o ciclo e, se for outro, só avisa e não atualiza. O "Achar link" deve montar o resumo pelo `asaas_valor`. | DEC-048 (o servidor decide o preço; não cobre este caso) |
| F-02 | P1 | confirmado | Financeiro | 31 "Cancelar assinatura no Asaas" (`onError: continueRegularOutput`) → "Marcar cancelado" → "Notificar (cancelado)" | Se o DELETE da assinatura falhar no Asaas, a clínica é marcada `Cancelado`, recebe o e-mail "não haverá novas cobranças" e o Telegram diz "Assinatura cancelada no Asaas". **Nunca tenta de novo**: no dia seguinte o status já é `Cancelado`. O Asaas continua cobrando todo mês. | Simulado com `falhar: ["Cancelar assinatura no Asaas"]`: a execução passa por "✗ FALHOU, seguiu → Desconectar WhatsApp → Marcar cancelado → E-mail de cancelamento → Notificar (cancelado)". O banco ficou `Cancelado/NAO/sub_2`. | Conferir o código da resposta (2xx ou 404 = ok). Se falhar, não marcar `Cancelado` (ou marcar e guardar um "falta cancelar no Asaas" que o 31 tenta de novo) e dizer no Telegram que falhou. | — |
| A-02 | P2 | confirmado | Atendimento | 10 · `cancelar_agendamento` e `remarcar_agendamento` (`rx_agenda_remarcar`, sql/047) | Quem souber o telefone e o horário de outro paciente cancela ou remarca a consulta dele de qualquer conversa: o telefone que localiza a consulta vem da IA (`$fromAI`), contra a DEC-018 | banco: conversa 5009 remarcou e cancelou a consulta da "Bia" (conversa 5002) | localizar só por `conversa_id` ou pelo telefone **do Webhook** (`rx_tel_chave`); telefone dito pela pessoa só para listar e confirmar | DEC-018, DEC-104 |
| A-03 | P2 | confirmado | Atendimento | 10 · Wait "Esperar abertura da janela" → "Redigir follow-up" → "Enviar follow-up" | Retomada duplicada: cada resposta da IA deixa uma espera; à noite todas são remarcadas para 9:05 do dia seguinte e acordam juntas, e nenhuma confere de novo antes de enviar → o paciente recebe 2, 3, 4 retomadas na mesma hora | `followup.js`: 3 esperas → as 3 "seguem para Enviar follow-up" | reconferir a conversa logo antes de enviar (como o "Ainda é a última?") e/ou guardar uma marca por conversa (`estado_workflows`) | — |
| A-04 | P2 | confirmado | Atendimento | 10 · `criar_agendamento` (e `remarcar_agendamento`) | O banco não confere antecedência mínima, limite de dias, horário no passado (só o remarcar confere passado), intervalo entre consultas nem a duração: só o `horarios_livres` confere. Uma data errada da IA vira "agendado" | banco: criou consulta hoje às 07:00 com agora 08:44 (`resultado 1`) e uma de 4 h (`resultado 4`) | repetir no `criar_agendamento`/`rx_agenda_remarcar` as regras do `horarios_livres` (inicio > now() + antecedência, ≤ janela, fim = início + duração/tipo, buffer) | — |
| A-05 | P2 | confirmado | Atendimento | 10 · "Registrar na conversa" / "Responder à IA" (`/acionar-equipe`) | Se o WhatsApp para a equipe não chega (Evolution fora, `whatsapp_alerta` vazio), a ferramenta manda à IA "Equipe acionada. Diga à pessoa que a equipe foi avisada", a nota "🔔 Equipe acionada … aviso enviado para" é gravada e a IA fica muda pela pausa — também na **urgência** | `mensagem` é fixa; a nota sai antes do "Aviso chegou?" | com `aviso_enviado = false`, outra mensagem à IA (passar o telefone da recepção/urgência) e nota sem silenciar | — |
| C-01 | P2 | confirmado | Clientes | 25 "Limpar cadastro" (e 31) + 20 "Montar linha" + 23 "Achar cliente" + gatilho `rx_conexao_prazo` (sql/040) | Clínica que já foi ao ar, teve os dados apagados e volta a contratar com o mesmo e-mail reaproveita a linha com o `data_golive` antigo: o link de conexão nasce com 4 h e o 23 nunca mostra o código ("só pelo painel"), e o painel não abre antes do go-live. A clínica paga e não consegue conectar o WhatsApp. | Simulado: depois do 20 (aceite), `data_golive = 2026-08-01` ficou; token de conexão novo → prazo 4,0 h; 23 `qr` → "Responder (só pelo painel)". | O "Limpar cadastro" do 25 (e o expurgo do 31) zerar `data_golive`, `trial_fim`, `expurgo_aviso`; ou o 20, ao reaproveitar linha "Dados apagados", zerar esses campos. SQL de correção para linhas já apagadas. | nova (o 20 aceita "Dados apagados" de propósito; o 25 tem a regra `reaceitou`) |
| F-03 | P2 | confirmado | Financeiro | 31 "Decidir" (`porCliente[p.customer]`) | As cobranças vencidas são agrupadas pelo **cliente do Asaas**, que o 30 reaproveita pelo CPF/CNPJ ("Procurar cliente"). Duas linhas do cadastro com o mesmo documento (duas unidades, ou um teste antigo com cobrança vencida mais um contrato novo) dividem o atraso: a clínica que está em dia recebe o aviso e é **suspensa** pela dívida da outra, com o link da cobrança da outra. | Simulado: 1 cobrança vencida de `CLI-A` (`externalReference: CLI-A`, `cus_X`). O "Decidir" devolveu `avisar_suspensao` para CLI-A **e** para CLI-B, as duas com `link .../i/a1`. | Agrupar pela `externalReference` (`cliente_id` ou `taxa:cliente_id`), como o 30 já faz desde a auditoria #15, e usar o `customer` só como reserva quando a referência estiver vazia. | — (a #15 corrigiu só o 30) |
| M-01 | P2 | confirmado | Marketing | `rx_prosp_ia_resultado` (sql/041), 52 "Gravar resposta da IA" | Se o contato manda SAIR (ou o Jean assume a conversa) enquanto a OpenAI responde, a resposta da IA sai assim mesmo, depois da confirmação do SAIR. | Teste: preparar → SAIR → resultado = `envio` com o texto da IA; mensagem 6 `ia pendente` depois da 5 `sistema` | No começo da `rx_prosp_ia_resultado`, sem marca SAIR: se `situacao NOT IN ('respondeu','positivo') OR assumido_em IS NOT NULL`, não reservar envio (só gravar o consumo) | DEC-073 |
| M-02 | P2 | confirmado | Marketing | `rx_prosp_recebida` e `rx_prosp_quer_sair` (sql/032/034) | "Pedir para não receber mais, com qualquer palavra" (Política 3.1) só é atendido pelas 6 palavras fixas ou pela IA. Com a IA desligada (o disparo liga sem ela), com o lead em `com_voce`/`recusou`/assumido ou no limite da IA, "Não me mande mais mensagens" só é gravado: sem "não contatar" e sem aviso. Depois da limpeza do lead (180 dias), o número volta a poder ser abordado (a trava de outra campanha é de 60 dias). | Teste com `prosp_ia`=NAO: `{"ok":true,"gravada":"lead"}`, `nao_contatar` 0, `prosp_avisos` 0 | Ampliar as expressões de saída (me tira da lista, não me mande, não envie mais, remove meu número, para de…) e, em qualquer situação sem IA, avisar o Jean de TODA mensagem nova (não só da primeira); ou exigir `prosp_ia` para ligar o disparo | DEC-073, DEC-083 |
| S-01 | P2 | confirmado (leitura) | Sistema | 12 "Executar ação" e "Sincronizar" → 02 (Alertas) | O 12 manda ao Telegram **o nome do paciente e o dia e a hora da consulta** (conflito, falha ao criar e "cancelar lá"). A Política v14 (seção 6, Telegram) só prevê dado de paciente quando falha um aviso de urgência ou de pedido de atendimento (nome, telefone e motivo). | `` texto: `🔁 Integração (${i.cliente_id}): conflito ao enviar para o ${nomePlat}. ${ag.nome_paciente}, ${quando(ag.inicio)}.` `` (e mais 2) | Tirar o nome do aviso do Telegram (só o cliente_id, o código da consulta e a hora), ou incluir o caso na Política. O nome e o telefone já vão para o WhatsApp de alertas da clínica, que é o lugar certo. | nenhuma; o próprio 02 já sabe ("pode ter dado de paciente, como no 10 e no 12") |
| W-01 | P2 | confirmado (o caminho); provável (forçar a resposta vazia de propósito) | Site | 40, nós **Ler resposta** → **Resposta ok?** → **Devolver mensagem** | Resposta da OpenAI que chega (e é cobrada) mas com o texto vazio devolve a mensagem gasta. O limite de 5 mensagens não limita as chamadas à OpenAI, e a chave é a mesma do 10 (pacientes), do 13, do 52 e do 53. | Simulador: 3 chamadas com `{"resposta":""}` simulado; depois de cada uma, `n_msgs=0` e o histórico continua vazio | Devolver a mensagem só quando a OpenAI falhou (sem `choices` ou status diferente de 200). Resposta vazia com status 200 gasta a mensagem. Pôr um teto de chamadas por teste (ex.: coluna `n_chamadas` ≤ 8). Chave (ou projeto) da OpenAI separada para o site, com limite de gasto. | DEC-042 (só fala de testes, não de chamadas) |
| A-06 | P3 | confirmado | Atendimento | 10 · `ver_grade`; `aceitar_vaga` | `ver_grade` lista feriados "sem atendimento" mesmo com `func_feriados` desligado (a IA recusa um dia que `horarios_livres`/`criar` aceitam); `aceitar_vaga` confere feriado sempre (vaga em feriado vira "indisponivel" para quem atende em feriado) | banco: `ver_grade` mostra 02/11 Finados; `horarios_livres` com `NAO` dá horários em 02/11 | passar `func_feriados` às duas | DEC-028 (mesma regra) |
| A-07 | P3 | confirmado | Atendimento | 10 · "Precisa de follow-up?" | Terceira lista de "parar" (além das do 11 e 14, #82): `\bpar[ea]\b` pega "para"/"pare" em qualquer frase ("marcar **para** sexta", "não quero esse horário") e bloqueia a retomada; e não tem "SAIR" | node: "Quero marcar para sexta" → true; "SAIR" → false | usar a mesma regra do 11/14 (`_pediuParar`) | #82 (lista nova) |
| A-08 | P3 | confirmado | Atendimento | 10 · "É o dono?" | Dono reconhecido só pelos 8 últimos dígitos, sem o DDD (o resto do sistema usa DDD + 8, DEC-034): paciente de outro DDD com os mesmos 8 finais cai no assistente de gestão | `donos.some(n => n.slice(-8) === fone.slice(-8))` | comparar DDD + 8 como no "Juntar FAQ" | DEC-034 |
| A-09 | P3 | provável | Atendimento | 10 · `Montar` (prompt) × convite do Google do 14 | A instrução de SAIR → `nao_contatar` só entra no prompt com `func_retorno`/`func_reativacao`; a clínica que só tem a pesquisa recebe o convite do Google do 14 com "responda SAIR" e a IA não tem instrução para isso; com o recurso `pesquisa` liberado sem `relacionamento`, `nao_contatar` responde "desligado" e não grava | `relac_txt` exige `_rec.relacionamento` e um dos botões; `nao_contatar` exige `relacionamento` | pôr a regra do SAIR sempre que o 14 puder enviar (Google incluído) e gravar `nao_contatar` também com `pesquisa` | DEC-024, DEC-026 |
| A-10 | P3 | confirmado | Atendimento | 10 · `cancelar_agendamento` | Cancela consulta que já passou (muda o histórico: "já teve consulta", Resultados); compara telefone por dígitos exatos (o remarcar usa `rx_tel_chave`) | banco: cancelou a consulta das 07:00 já passada (`cancelados 1`) | `inicio > now()` e `rx_tel_chave` | — |
| A-11 | P3 | provável | Atendimento | 12 · "Sincronizar" | Exceção dentro de `sincronizarCliente` (o `catch`) gera `query: null` e o item é pulado (`if (!r.query) continue`): nada grava `status/ultimo_erro` e nenhum aviso sai — falha silenciosa repetida a cada 2 min | trecho na seção 2 | gravar o erro e mandar o aviso também no `catch` | — |
| C-02 | P3 | confirmado | Clientes | 25 "Classificar" | Mesma raiz: no teste repetido depois de "Dados apagados", `jaFoiAoAr` é verdadeiro pelo `data_golive` velho, então nem o aviso "parado" nem a exclusão por abandono (30 dias do aceite, Termos 4.12 e Política seção 8) acontecem. | `motivo = 'abandono'` exige `!jaFoiAoAr`; `jaFoiAoAr = data_golive <> ''`, que o 25 nunca limpa. | A mesma do C-01. | Termos 4.12; parecido com a #73, mas é outro caso (teste) |
| C-03 | P3 | confirmado | Clientes | 22 "Gravar FAQ" → "Notificar (onboarding concluído)" → "Enviar link de conexão" | O formulário com N perguntas na FAQ manda N avisos no Telegram e N e-mails iguais com o link de conexão. | Simulado com 3 perguntas: `Gravar FAQ ×3 → Notificar (onboarding concluído) ×3`. | `executeOnce` no "Notificar (onboarding concluído)" (e no e-mail), ou um nó que junte os itens antes. | nova |
| C-04 | P3 | confirmado | Clientes | 23 "Ligar a FAQ" → "Montar corpo do e-mail" → "Avisar o cliente" → "Notificar (no ar)" | No go-live, o e-mail "Sua assistente está no ar" e o aviso "🚀 No ar" saem uma vez por pergunta da FAQ, e os N itens voltam ao "Um de cada vez". | Simulado: `Ligar a FAQ ×3`; os nós seguintes rodam por item e não têm `executeOnce`. | `executeOnce` em "Montar corpo do e-mail"/"Avisar o cliente"/"Notificar (no ar)", ou juntar os itens antes. | nova |
| C-05 | P3 | confirmado | Clientes | 24 "Validar e montar" (`email`, `telefone`, `numero_reserva`, `telefone_urgencia`) | O painel grava qualquer texto como e-mail da conta e os telefones com máscara. A Central (`rx_central_validar`) recusa e-mail inválido e guarda só dígitos (regra do CLAUDE.md). Com o e-mail inválido, `rx_painel_dono` recusa e a clínica não consegue criar a senha; cobranças e avisos também param. | Simulado: `salvar` com `email: "contato-sem-arroba"`, `telefone: "(41) 99999-0000"` → "Salvo!"; banco: `contato-sem-arroba|(41) 99999-0000|(41) 3333-0000`; `rx_painel_dono` → "O e-mail do cadastro não é válido". | Aplicar no 24 as regras da `rx_central_validar` para `email` e telefones (ou chamar a própria função). O 22 também guarda `telefone_urgencia` com máscara. | #82 cita a duplicação; a divergência é nova |
| F-04 | P3 | confirmado (leitura) | Financeiro | 30 "Webhook (Asaas)" (sem `responseMode`) | O aviso do Asaas recebe 200 na hora, antes de gravar. Se o banco falhar em "Marcar Pago" ou "Registrar pagamento" (depois do retry), o pagamento se perde: o Asaas não manda de novo e o `Pago` nunca chega, o que deixa o onboarding (21) e a religação (25) parados. O 01 avisa o erro, mas ninguém lembra de reprocessar. O 32 já faz do jeito certo (`responseNode` + 503). | `"httpMethod": "POST", "path": "asaas", "authentication": "headerAuth", "options": {}`, sem `responseMode`. | Usar `responseMode: responseNode` e responder 200 só depois de gravar (500/503 em caso de falha, para o Asaas mandar de novo). A lógica já aguenta aviso repetido. | — |
| F-05 | P3 | confirmado | Financeiro | 31 "Atualizar valor no Asaas" (sem `onError`) | Um erro do Asaas na atualização de valor de **uma** clínica para a execução diária inteira: as outras atualizações, o "Guardar valor atual", o resumo do dia e (pela ordem v1) a foto do Asaas da Central não rodam. | Simulado com `falhar`: "❌ Erro: o nó 'Atualizar valor no Asaas' falhou ... a execução para aqui". O resumo (saída 10) não rodou. | `onError: continueRegularOutput` + "Gravar novo valor" só com resposta 2xx + aviso de falha (como a fila da Central). | — |
| F-06 | P3 | provável | Financeiro | 31 "Cobranças vencidas" (`limit=100`) + "Decidir" | Com mais de 100 cobranças vencidas na conta (cobranças antigas de clínicas canceladas ficam OVERDUE para sempre: "Cobranças já vencidas continuam em aberto"), as clínicas fora da página contam como **sem atraso**. A suspensa é **reativada** sem pagar e o aviso de atraso é limpo. O resumo só mostra um alerta. | `if (!minhas.length) { if (suspenso && reativaSozinho) saida.push({... acao: 'reativar' }) ...` e `if (resp.hasMore) resumo.atrasados.push('⚠️ Há mais de 100 ...')`. | Paginar (`offset`) até `hasMore=false`, ou pedir por cliente (`customer=`). Com `hasMore`, não reativar nem limpar o aviso. | — |
| F-07 | P3 | provável | Financeiro | 32 "Montar links (cobrança)" × "Montar pedidos (rotina)"; `rx_pagamento_asaas_preparar` / `rx_pagamento_asaas_rotina` / `rx_pagamento_asaas_links` (sql/038) | Nada impede dois links **abertos** para a mesma consulta. O 10 (ou o 24) e a rotina de 15 min podem criar ao mesmo tempo (o "tem link?" lê antes e grava depois da chamada ao Asaas). O paciente pode receber o link A na conversa e o B no lembrete, e pagar os dois. O `rx_pagamento_asaas_confirmar` marca pago de novo sem avisar que a consulta já estava paga, e o estorno do B desmarca a consulta paga pelo A. | Os índices da tabela são só `(cliente_id, link_id)` único e `(cliente_id, agendamento_id)` não único. O `confirmar` faz `PERFORM rx_agenda_pago(...)` sem conferir `pago_em`. | Trava por consulta (`pg_advisory_xact_lock` ou índice único parcial `(cliente_id, agendamento_id) WHERE situacao='aberto'`, desativando no Asaas o link que sobrar). No `confirmar`, se a consulta já estiver paga por outro link, gravar `situacao='duplicado'` e avisar a clínica. No estorno, só desmarcar se não houver outro link pago. | DEC-092 |
| M-03 | P3 | confirmado | Marketing | `rx_prosp_recebida` | SAIR depois que o lead foi apagado pelo prazo (90 dias sem resposta) é ignorado ("desconhecido"); o número continua abordável. A Política promete "SAIR a qualquer momento". | Teste: lead apagado, `prosp_abordados` com o resumo; SAIR → `ignorado: desconhecido`, `nao_contatar` 0 | Para conversa individual desconhecida com palavra de saída cujo resumo está em `prosp_abordados`, gravar o "não contatar" (sem guardar a mensagem) | DEC-073 |
| M-04 | P3 | confirmado | Marketing | `rx_prosp_quer_sair` + lista fixa `rx_prosp_travas` | "não quero" e "pare" valem em qualquer lugar da frase: "Não quero perder mais pacientes, como funciona o teste?" vira SAIR permanente, com a confirmação "Pronto, não vou mais escrever". Lead interessado perdido para sempre. | Teste: lead `saiu`, `nao_contatar` 1, envio "Pronto, não vou mais escrever…" | Palavras de uma só (SAIR, PARE) só como mensagem curta/inteira; "não quero" só com "mensagem/receber/contato" por perto ou deixar para a IA | DEC-073 (lista fixa; o problema é a comparação por trecho) |
| M-05 | P3 | confirmado | Marketing | `rx_prosp_classificar_pendentes` (sql/032), 53 "Classificar com a IA" | A conversa vai à OpenAI só com `replace(texto, nome)` exato: telefone digitado, e-mail, o link com `?ref=PX-…` (código do contato) e o nome em outra grafia passam. O mapa e o Leia-me do 53 dizem "SEM telefone, nome ou código". A `rx_prosp_texto_sem_dados` (sql/043) já faz essa limpeza e não é usada aqui. | Pedido montado: `…contratar.html?ref=PX-EEEEE` / `CLÍNICA INVENTADA` / `(41) 98888-7777 ou contato@exemplo.com.br` | Usar `rx_prosp_texto_sem_dados(m.texto, l.nome)` na montagem | DEC-076 |
| M-06 | P3 | confirmado | Marketing | `rx_prosp_recebida` (UPDATE `apagar_em = GREATEST(…, hoje + 180)`) | Toda mensagem recebida estende o prazo para 180 dias, inclusive de quem já saiu (30 dias, `rx_prosp_sair`) ou cadastrou (30 dias, `rx_prosp_marcar_clientes`). Política seção 8: "pediu para sair: até 30 dias do pedido". | Teste: SAIR → `apagar_em` 2026-11-18; "ok, obrigado" → 2027-04-17 | Estender só se `situacao IN ('enviado','respondeu','positivo','com_voce','recusou')` | — |
| M-07 | P3 | confirmado | Marketing | `rx_prosp_regras_fixas` (sql/041) × `rx_prosp_prompt_conferir` | O prompt da IA dá só as mensalidades e o anual; não cita a implantação de R$ 999 do mensal (nem a permanência de 12 meses do anual), que o `contratar.html` cobra. E o Jean não consegue escrever isso: a conferência recusa "R$"/"reais" no texto da campanha ("os preços oficiais entram nas regras fixas"). A IA pode dizer "só R$ 299/mês" ou "não tem taxa" sem barreira (a trava de preço só pega valor diferente). | `rx_prosp_regras_fixas` só com `rx_preco_oficial` (6 valores); `rx_taxa_implantacao()` só em `rx_prosp_precos_oficiais` | Incluir nas regras fixas "mensal: + R$ {rx_taxa_implantacao()} de implantação, uma vez; anual: implantação isenta, permanência de 12 meses" | DEC-096, DEC-097 |
| M-08 | P3 | confirmado | Marketing | `rx_prosp_lote` (sql/036) e 51 | A reserva não confere se o lead já tem mensagem `pendente`. Se o resultado não for gravado (o "Gravar resultado" falha ou a execução cai depois do envio), a rodada seguinte reserva o MESMO follow-up/abordagem de novo, a cada rodada, até 15 min; depois a reserva antiga vira `falhou` "sem contar tentativa". Envio que deu tempo esgotado (20 s) mas saiu também conta como `falhou` e é repetido no dia útil seguinte. Pode passar das 3 mensagens da Política. | Teste: lote às 10h30 → msg 4 (PX-DDDDD follow-up); sem gravar, lote às 10h38 → msg 5 do mesmo lead | No lote, pular lead com `prosp_mensagens` pendente/recente (`NOT EXISTS … situacao='pendente'`); para tempo esgotado no envio, gravar "incerto" e não repetir sem o Jean | DEC-081 |
| M-09 | P3 | confirmado | Marketing | 54 "Montar teste do token" + `rx_prosp_tokens_resultado` | Uma falha passageira (tempo esgotado de 10 s ou 5xx) no teste do token grava `token_aceito=false` para sempre e avisa "a Evolution RECUSOU o token". Com isso, o lote (`token_aceito IS DISTINCT FROM false`) e a `rx_prosp_reservar` nunca mais usam o número. Só recriar a instância zera, e aí o aquecimento recomeça. | `ok: r.statusCode === 200 && …` (sem status = false); o único reset fica em `rx_prosp_numero_pedido_resultado` ao criar | Gravar `false` só com 401/403; outro erro deixa NULL (testa de novo na rodada seguinte) | DEC-071, DEC-081 |
| S-02 | P3 | confirmado (simulador) | Sistema | 02 "Bot reserva" (`onError: continueRegularOutput`) | Se o bot da categoria e o Bot reserva falham, o aviso **some sem alerta**: a execução termina "bem" (o 01 não é chamado), não há e-mail (o 01 tem, #84), e `central_avisos` registra o aviso como se tivesse saído. Como todos os bots usam a mesma credencial e o mesmo chat (#80), quando um falha o reserva quase sempre falha junto. | Caminho simulado: `Bot Alertas ✗ → Bot reserva ✗ FALHOU, seguiu → Resumir aviso → Gravar aviso`; banco: `alertas\|outro\|CLI-007` | Mesmo caminho do 01: ligar a saída de erro do Bot reserva a um "Avisar por e-mail (falha)" (Resend) e só gravar em `central_avisos` depois de algum envio dar certo (ou gravar com `entregue=false`). | #80 (causa), #84 (só no 01) |
| S-03 | P3 | confirmado (simulador) | Sistema | 03 "Apagar dados da central" e "Apagar dados do painel" (`onError: continueRegularOutput`) | Se a `rx_central_limpar` ou a `rx_painel_limpar` falham, a execução termina normal e **o 01 não avisa**: a limpeza da Central (registro 12 meses, avisos/falhas 90 dias, pedidos de demonstração 180 dias da Política, códigos, sessões, lembranças, `prosp_simulacoes`) e a do painel (registro 12 meses, códigos, sessões, pessoas de clínica apagada, todos prazos da Política) podem parar por dias sem ninguém saber. Cada função é uma transação só: um erro em qualquer DELETE desfaz todos os prazos dela. | Simulado: `Apagar dados da central ✗ FALHOU, seguiu → Apagar dados do painel ✗ FALHOU, seguiu`, "Resposta: undefined" (sem erro na execução) | Tirar o "continuar se falhar" (o 01 avisa) ou ligar a saída de erro a um `Notificar (limpeza falhou)`. Os pontos 4 a 6 do mapa sistema.md tratam só do contrário (as limpezas antigas sem "continuar"). | mapa sistema.md, pontos 4–6 (lado oposto) |
| W-02 | P3 | confirmado (leitura) | Site | 40, **Montar início** / **Notificar (teste começou)** e **Montar retorno** / **Notificar (teste terminou)** | O WhatsApp, o link `wa.me`, a clínica, os profissionais e a conversa inteira vão para o Telegram de Vendas, onde não se apagam. A Política (seção 8) promete apagar o teste em 90 dias. É o mesmo caso que a DEC-061 corrigiu no pedido de demonstração. | Trechos na seção 2 | Usar o molde da DEC-061: aviso sem dados ("Mini teste começou/terminou, veja na Central") e os dados só em `mini_teste`. Ou registrar a exceção e o prazo do Telegram na Política. Corrigir também a linha 24 de `promessas.md` e o C4 de `controladora.md`. | DEC-061 (molde), #98 (execuções do 02) |
| W-03 | P3 | confirmado (simulador e banco) | Site | 42 (**Ler lote de eventos**, **Ler pedido de salvar**) e `sql/025` (`demo_gravar_eventos`, `demo_salvar`, `demo_ler`) | Qualquer um grava no datalog: a conferência de `origin` é só um cabeçalho, que qualquer programa manda. Os limites deixam o banco de produção crescer sem fim, e com isso o datalog fica ilegível ou perde os eventos de verdade: `demo_ler` devolve NULL passados ~256 MB de escopos; só os 50 mil eventos mais novos aparecem; quem enche o teto de 100 mil eventos por dia faz o site descartar os eventos do antigo cliente Enterprise; `demo_dispositivos` não tem limite. | Simulador: `origin` forjado → `{"ok":true,"gravados":1}`. Banco: 2.800 escopos (264 MB) → `demo_ler(...) IS NULL = t`, com o erro `total size of jsonb array elements exceeds the maximum of 268435455 bytes`. Lote `eventos:[1]` → `gravados:0`, e o aparelho é criado assim mesmo. | Limite por IP ou aparelho, além do teto geral; `demo_dispositivos` só com evento gravado; `demo_ler` com teto também nos escopos e respostas (os N últimos); no site, tratar `ok:false` como falha e tentar de novo; limpeza ou prazo (#99). Corrigir o texto da DEC-050 e da nota do 42 ("Aceita só a origem..."). | #99 (prazo); DEC-050 |
| W-04 | P3 | confirmado (simulador) | Site | 41, **Notificar (pedido de demonstração)** antes de **Gravar pedido (central)** | O formulário manda o aviso ao Telegram antes de conferir o limite de 30 por hora. Cada pedido acima do limite gera 2 mensagens em Vendas (o aviso e o "não foi guardado"), sem teto. O cabeçalho `x-rxsync-origem` é público. Quem abusar enterra os pedidos de verdade e esbarra no limite de envio do Telegram. | Com 30 pedidos na última hora: o caminho passa por `Notificar (pedido de demonstração) (simulado)`, depois `Gravou? [saída 1]` → `Notificar (pedido não gravado) (simulado)`, e a resposta é `{"ok":true}`; a tabela continua com 30 | Avisar "não guardado" no máximo 1 vez por hora ou por dia (`avisos_internos_dia`, como o teto do 40). Acima do limite, não mandar o primeiro aviso. Limite por IP. | DEC-061 (a ordem Telegram→banco é decisão; falta o teto) |
| W-05 | P3 | confirmado (simulador) | Site | 41, **Filtrar e Extrair ID** → **Buscar E-mail Completo** (sem "continuar se falhar") | Novo na #71: o `email_id` não é conferido. (a) Com um id inventado, o Resend devolve erro e a execução para. A cada chamada saem um alerta do 01 no Telegram e uma linha em `central_falhas`, e a execução com erro fica guardada; o 01 não tem limite de alertas. (b) Um id como `../../emails/<id>` monta outro endereço da API do Resend, lido com a chave da RXSync. O resultado vai só para o Telegram de Suporte, não para quem chamou. | `data.email_id = "../../emails/qualquer"` e `to: contato@` passam o filtro; a execução para no **Buscar E-mail Completo** | Aceitar só `email_id` no formato UUID; no **Buscar**, "continuar se falhar" e sair em silêncio; assinatura svix (#71). | #71 |
| A-12 | P4 | confirmado | Atendimento | 11 · "Enviar lembrete", "Enviar oferta" | Falha no envio: o lembrete fica sem marca e é tentado a cada 10 min até 30 min antes; a oferta volta à fila e é oferecida de novo à mesma pessoa a cada 10 min; sem aviso a ninguém | saída de erro do lembrete não ligada; "Devolver à fila" não grava a vaga em `vagas_recusadas` | contar tentativas / avisar Alertas | — |
| A-13 | P4 | provável | Atendimento | 10 · `confirmar_presenca` | Marca a consulta futura mais próxima **da conversa**, não a do lembrete: mãe e filho na mesma conversa → o "confirmo" do lembrete do filho marca a da mãe | `ORDER BY inicio LIMIT 1` por `conversa_id` | receber o início da consulta, como o cancelar | — |
| A-14 | P4 | confirmado | Atendimento | docs/mapa/atendimento.md, tabela "10: ferramentas da IA" | Linha "Remarcar · Não há ferramenta própria: o roteiro manda criar a consulta nova e só depois cancelar a antiga" contradiz a linha `remarcar_agendamento` e a DEC-104 | — | tirar a linha | DEC-104 |
| C-06 | P4 | confirmado | Clientes | 23 "Avisar o cliente" | Se o Resend falha, o e-mail "está no ar" (com as instruções do painel) não sai e ninguém é avisado. O "Notificar (no ar)" diz que está tudo certo. | `onError: continueRegularOutput` e nenhum nó confere `$json.error`. | Acrescentar "⚠️ e-mail não saiu" no aviso, como o 29 faz. | nova |
| C-07 | P4 | confirmado | Clientes | 22 "Enviar link de conexão" | O e-mail falha depois de gravar (`onboarding_status = Concluido`, token apagado): a página recebe erro, o reenvio responde "já foi preenchido" e o link de conexão nunca chega. Só o 01 avisa. | `retryOnFail` sem `onError`, depois de "Atualizar cadastro". | `continueRegularOutput` + aviso no Telegram pedindo para reenviar o link pela Central, e resposta de sucesso à página. | nova |
| C-08 | P4 | confirmado | Clientes | 24 "Juntar indicadores" | A pesquisa de satisfação (NPS) em Resultados depende do recurso `fila`, não do recurso `pesquisa`. Uma clínica com só a `pesquisa` liberada (DEC-063) não vê as notas. | `const pesquisa = base.tem_fila ? {...} : null`, com `tem_fila = recursos.fila === true`. | Usar `recursos.pesquisa`. | DEC-063 |
| C-09 | P4 | provável | Clientes | `rx_api_autorizar` (sql/029:317) | O limite por minuto e por dia é contado e depois gravado, sem trava. Chamadas ao mesmo tempo passam do limite. | `SELECT count(*) ... >= limite_minuto` e depois `INSERT INTO api_uso`, sem `pg_advisory_xact_lock` nem `FOR UPDATE`.|`pg_advisory_xact_lock(hashtext('api_uso|'| | v_k.id))` antes de contar. | DEC-031 |
| C-10 | P4 | confirmado | Clientes | 24 "Registrar ação (painel)", 29 "Porteiro", 20 "Preparar" | O IP é lido de um jeito diferente em cada workflow: o 24 pega primeiro o `x-forwarded-for` (que o navegador pode mandar), o 29 pega primeiro o `x-real-ip` e o 20 pega o último item do XFF. Além disso, o "por onde veio" (`api`/`assistente`) e o `alterado_por` vêm de `body.origem`, que a página também pode mandar. O registro de acesso (#102) pode ficar errado. | Trechos na seção 2. | Uma regra só: `x-real-ip` primeiro. Aceitar `origem` só de chamada interna (por exemplo, um cabeçalho com segredo próprio). | #102, #101 |
| F-08 | P4 | confirmado (leitura) | Financeiro | 30 "Entender evento" | Aviso repetido (o mesmo evento 2×, ou CONFIRMED + RECEIVED com `DEBIT_CARD`, que só filtra `CREDIT_CARD`) não cobra duas vezes, mas o 2º cai em `mensalidade_paga`: Telegram "💰 Mensalidade recebida" falso e regrava `asaas_ultimo_pagamento`. Se os dois chegarem juntos, sai também e-mail "Pagamento confirmado" em dobro. | `if (ev === 'PAYMENT_RECEIVED' && p.billingType === 'CREDIT_CARD') return [];` e não há registro de `payment.id` já tratado. | Guardar o último `payment.id`+evento tratado (ou uma tabela pequena) e ignorar a repetição; filtrar também `DEBIT_CARD`. | — |
| M-10 | P4 | confirmado | Marketing | 53 "Montar classificação" + `rx_prosp_classificacao_gravar` | Se a OpenAI falha, a resposta vira `{}` e a função grava uma classificação de mentira (etapa pelas datas, sem objeções, motivo "outro") e marca o lead como classificado. Os relatórios ficam distorcidos e a falha não aparece. | `j := COALESCE(j,'{}')` … `INSERT INTO prosp_classificacoes` sem conferir erro | Com resposta vazia ou sem `etapa` válida, não gravar e deixar `classificado_em` NULL (tenta de novo) | DEC-076 |
| S-04 | P4 | confirmado (banco) | Sistema | `rx_central_preparar` / `rx_central_senha_limite` / `rx_central_novo_codigo` (sql/028) | Corrida: dois "Esqueci a senha" ao mesmo tempo passam os dois pelo limite (1 por minuto, 3 por hora, 10 por dia) e deixam **dois códigos valendo** ("pedir outro cancela o anterior" não vale entre pedidos simultâneos). O mesmo vale para `entrar` (depois da senha certa). Risco baixo: o bloqueio de 20 erros por hora segue limitando os chutes, mas os limites prometidos no mapa (DEC-062) podem ser furados com pedidos em paralelo, e o Telegram recebe vários códigos. | Duas transações em paralelo: `senha\|t\|t` e `senha\|t\|t` (2 desafios valendo), 2 `codigo_pedido` no mesmo minuto; o 3º pedido já recebe "Espere 1 minuto" | No início da `rx_central_novo_codigo` (ou da `rx_central_preparar`), `SELECT ... FROM central_acesso WHERE id = 1 FOR UPDATE` (ou `pg_advisory_xact_lock`), serializando os pedidos de código. | DEC-062 |
| S-05 | P4 | confirmado (leitura) | Sistema | 04 "Chamar simulador (52)" | Único dos três sub-workflows sem `onError: continueRegularOutput` (o 53 e o 54 têm). Se o 52 falhar (timeout de 60 s da OpenAI, que o `neverError` não cobre, ou banco), a execução do 04 para antes do "Responder": a página recebe o erro genérico do n8n em vez de "A IA não respondeu", e o "Depois da simulação" (feito para tratar `s.error`) nunca roda. | `"name":"Chamar simulador (52)", ... "typeVersion":1.1}` sem `onError`; "Chamar sugestões (53)" e "Chamar números (54)" têm `"onError":"continueRegularOutput"` | Pôr `onError: continueRegularOutput` no nó, como nos outros dois. | DEC-096 |
| S-06 | P4 | confirmado (leitura) | Sistema | `rx_prosp_limpar` (sql/036) | "Quem já recebeu mensagem" sai com **400 dias**; a Política v14 (seção 8) e a DEC-083 dizem **13 meses** (~395 dias): fica de 4 a 5 dias além do prometido. | `DELETE FROM prosp_abordados WHERE ultima < v_hoje - 400;` × Política "Até 13 meses" | `ultima < v_hoje - interval '13 months'` num SQL novo (ou a Política diz 400 dias). | DEC-083 |
| S-07 | P4 | confirmado (leitura) | Sistema | Política v14, seção 8, linha "Cadastro do paciente" × `rx_clinica_apagar` (sql/047) | A Política diz "Tudo é eliminado com os demais dados da clínica ao fim do contrato", mas desde a DEC-105 `pacientes_exclusoes` (código do paciente, data, origem) fica para sempre, sem prazo. A decisão existe; o texto da Política não acompanhou e não há prazo final. | `-- pacientes_exclusoes fica (sql/047, DEC-105)` | Na próxima versão da Política, dizer que o registro da exclusão fica como prova e por quanto tempo; pôr esse prazo no 03. | DEC-105 |
| S-08 | P4 | confirmado (leitura) | Sistema | 05 "Webhook (GitHub)" / "Token do GitHub vale?" | Token errado no `/central-github` não avisa no Telegram (o 00 e o 02 avisam, DEC-106) e responde 200 do mesmo jeito (o webhook responde ao receber). É o mesmo `DEPLOY_TOKEN` do `/aplicar-sql`: tentativas de adivinhar o token por essa porta não aparecem. | `Token do GitHub vale?` só tem a saída `[main#0] -> Gravar dados do GitHub`; a saída falsa está solta | Ligar a saída falsa a um "Montar aviso (token errado)" como no 02, ou resolver junto com a separação de tokens da #95. | #95 (o aviso é novo) |
| S-09 | P4 | confirmado (leitura) | Sistema | `painel_reenvios` (`rx_painel_reenvio`, sql/040) | A limpeza (2 dias) só roda quando chega um pedido novo de "reenviar o link". Sem pedidos, as últimas linhas (IP e cliente) ficam para sempre. Não está no 03. | `DELETE FROM painel_reenvios WHERE quando < now() - interval '2 days';` só dentro da `rx_painel_reenvio` | Repetir esse DELETE no 03 (ou na `rx_painel_limpar`). | mesmo padrão do ponto 3 do sistema.md (mini teste) |
| W-06 | P4 | confirmado (banco) | Site | 40, **Criar teste** | Os limites (3 por WhatsApp, 8 por IP, 300 por dia) contam e gravam sem trava: dois pedidos ao mesmo tempo passam os dois. | WhatsApp com 2 testes e dois `Criar teste` ao mesmo tempo: os dois devolvem `id` (`por_telefone=2`) e ficam 4 testes | `pg_advisory_xact_lock(hashtext($1))` no começo, ou aceitar e registrar ("limite aproximado") | DEC-042 |
| W-07 | P4 | confirmado (leitura) | Site | 40/41/42 e textos: DEC-050, nota do 42, `site.md` ("Precisa do cabeçalho", "Recusado sem o cabeçalho") | O cabeçalho `x-rxsync-origem: rxsync-site-2026` e o `Origin` estão no código público do site e não provam nada. Só barram robôs simples; o `allowedOrigins` do webhook só muda a resposta para o navegador. Nos textos parecem proteção. | `index.html:1666`, `1790` (cabeçalho fixo); `comum.js:79` | Dizer nos textos que é só filtro, e que a proteção real são os limites no banco (DEC-042) e a chave no `/demo-log-ver` | DEC-042, DEC-050 |
| W-08 | P4 | confirmado (leitura) | Site | `rxsync/index.html:912`, `:1627`, `:1782` | Os comentários públicos citam nomes velhos: "11 - Mini teste do site" (hoje é o 40) e "Email e formulário no Telegram" (hoje é o 41). | Trechos na seção 2 | Trocar por "workflow 40" e "workflow 41", ou tirar o comentário (o arquivo é público) | — |

## 2. Os 5 mais graves, em linguagem simples

1. **F-02 · Cancelou no sistema, mas o Asaas continua cobrando (P1, confirmado).** No fim do contrato, o workflow 31 pede ao Asaas para cancelar a assinatura. Se o Asaas der erro naquela hora, o 31 segue como se tivesse dado certo: marca a clínica como cancelada, manda o e-mail "não haverá novas cobranças" e o Telegram diz "assinatura cancelada". Ninguém tenta de novo, e a clínica continua sendo cobrada todo mês por um serviço que já não tem. Correção: conferir a resposta do Asaas e, se falhar, deixar marcado "falta cancelar" para tentar de novo e avisar.
2. **F-01 · Refazer o aceite troca o valor, mas não o ciclo (P1, confirmado).** Se a clínica aceita no plano mensal e, antes de pagar, aceita de novo no anual à vista, o cadastro passa a R$ 2.990 anual, mas a assinatura no Asaas continua mensal. Na manhã seguinte, o 31 copia o valor novo para essa assinatura mensal, e a clínica passa a pagar R$ 2.990 por mês. No sentido contrário, a RXSync recebe R$ 299 por ano. Correção: não deixar trocar ciclo ou forma de pagamento depois de criada a cobrança, e o 31 nunca mexer no valor quando o ciclo for diferente.
3. **A-05 · A IA diz que avisou a equipe, mas o aviso não saiu (P2, confirmado).** Quando o paciente pede atendimento humano, inclusive numa urgência, a IA chama a equipe pelo WhatsApp de alertas. Se o WhatsApp falhar (Evolution fora do ar, número de alerta vazio), a IA responde assim mesmo "a equipe foi avisada e vai retornar" e fica em silêncio. O paciente espera um retorno que não vem. Correção: quando o aviso não sair, a IA passa o telefone da recepção ou da urgência e não silencia.
4. **A-01 · Quem forja o pedido se passa pelo dono da clínica (P1, provável; novo dentro da #91).** O endereço que recebe as mensagens dos pacientes aceita qualquer pedido (#91). Se o pedido falso traz o telefone do dono, o workflow 10 entrega a conversa ao assistente de gestão. A resposta (a agenda com nomes e telefones dos pacientes e, se a edição estiver ligada, cancelar consultas e mandar recados) vai para a conversa que o próprio pedido indicou. A barreira que sobra é acertar o número da última mensagem, que é sequencial. Correção: além da #91, ler o telefone de quem fala no Chatwoot, nunca no pedido. Sugestão: a #91 sobe para P1.
5. **F-03 · Clínica em dia suspensa pela dívida de outra (P2, confirmado).** O 31 junta as cobranças vencidas pelo cliente do Asaas, e o 30 reaproveita esse cliente pelo CPF/CNPJ. Duas clínicas com o mesmo documento (duas unidades do mesmo dono, ou um teste antigo com cobrança vencida e um contrato novo) dividem o atraso: a que pagou recebe o aviso com o link da cobrança da outra e é suspensa. A auditoria da #15 corrigiu isso no 30, mas não no 31. Correção: agrupar pela referência da clínica (`externalReference`), como o 30 já faz.

Logo atrás destes cinco vêm três achados da IA dos pacientes:
- **A-02:** quem souber o telefone e o horário de outro paciente cancela ou remarca a consulta dele, porque o telefone vem da IA e não do WhatsApp, contra a DEC-018.
- **A-04:** o banco aceita marcar consulta no passado, fora da antecedência e com qualquer duração.
- **A-03:** o paciente recebe 2 a 4 mensagens de retomada iguais às 9:05.

## 3. Proposta de Issues e de PRs

**Issues (9 novas e 3 comentários em Issues que já existem):**

| Issue proposta | Prioridade | Achados |
|---|---|---|
| Asaas: cancelamento, troca de ciclo, atraso de outra clínica e falhas silenciosas no 30/31/32 | P1 | F-01, F-02, F-03, F-04, F-05, F-06, F-07, F-08 |
| IA dos pacientes: a agenda aceita o que não devia (telefone da IA, passado, antecedência, duração, feriado, consulta errada) | P2 | A-02, A-04, A-06, A-10, A-13 |
| IA dos pacientes: avisos e retomadas (equipe "avisada" sem aviso, retomada em dobro, listas de "parar", dono só pelos 8 dígitos, SAIR sem instrução) | P2 | A-03, A-05, A-07, A-08, A-09 |
| Prospecção: SAIR e "não contatar" (resposta depois do SAIR, qualquer palavra, lead apagado, "não quero" no meio da frase, prazo de 180 dias, envio repetido) | P2 | M-01, M-02, M-03, M-04, M-06, M-08 |
| Dado pessoal no Telegram e prazos da Política (12 → Telegram, mini teste → Telegram, 400 dias × 13 meses, `pacientes_exclusoes`, `painel_reenvios`, limpeza do 03 que falha calada) | P2 | S-01, W-02, S-03, S-06, S-07, S-09 |
| Clientes: cadastro reaproveitado depois de "Dados apagados", e-mails e avisos repetidos por pergunta da FAQ, validação do painel | P2 | C-01, C-02, C-03, C-04, C-05, C-06, C-07, C-08 |
| Site: custo da OpenAI no mini teste, datalog aberto e sem teto, aviso do formulário sem limite | P3 | W-01, W-03, W-04, W-06, W-07, W-08 |
| Prospecção: IA e classificação (dados na OpenAI, implantação fora do prompt, token travado, classificação inventada) | P3 | M-05, M-07, M-09, M-10 |
| Falhas silenciosas e corridas pequenas (02 sem reserva de verdade, 05 sem aviso, 52 sem "continuar", 12 sem registro de erro, 11 tentando sem parar, limites em paralelo, IP lido de três jeitos) | P4 | S-02, S-04, S-05, S-08, A-11, A-12, C-09, C-10 |
| Comentário na #91 (e subir para P1) | — | A-01 |
| Comentário na #71 | — | W-05 |
| Comentário na #148 | — | A-14 (linha errada no mapa) |

**PRs (5 no `rxsync-sistema` e 1 no `rxsync`), por ordem de urgência:**
1. **Financeiro** (workflows 20, 30, 31 e 32, mais um SQL novo para a trava do link): F-01 a F-08. É o único que mexe com dinheiro hoje; pode ir antes da saída do sandbox (#66).
2. **IA dos pacientes** (workflow 10, mais um SQL novo para as regras de agenda e a remarcação): A-02 a A-10 e A-13, com cenários novos do 10. A-01 entra quando a #91 for resolvida.
3. **Prospecção** (SQL novo, workflows 51 a 54): M-01 a M-10.
4. **Clientes e LGPD** (workflows 02, 03, 12, 22, 23, 24, 25 e 40, mais um SQL novo de correção do `data_golive`): C-01 a C-08, S-01, S-03, S-06, S-09 e W-02.
5. **Miúdos** (workflows 02, 04, 05, 11, 12, 40, 41 e 42, mais SQL novo): S-02, S-04, S-05, S-08, A-11, A-12, C-09, C-10, W-01, W-03, W-04, W-06.
6. **Site (`rxsync`)**: W-08, tratar `ok:false` na demo (W-03) e, se o Jean decidir, a Política (S-07, M-02, W-02). Vai com o PR 4 ou 5, avisando a ordem do Merge.

Cada PR atualiza o mapa e o `docs/decisoes.md` (precisa de DEC nova em F-01, A-05, M-02 e S-07, que mudam regra).


# Anexos: relatórios completos de cada área

---

## Anexo · Auditoria (só leitura): Sistema, workflows 00 a 05

Base: `rxsync-sistema` em 10ae9da, banco-modelo `rx_modelo_cenarios` (funções lidas pela `pg_get_functiondef`, ou seja, a versão que vale), `rxsync/privacidade.html` v14 e `rxsync/central/index.html`. Testes num banco próprio (`aud_sistema_1`, já apagado).

## 1. Tabela de achados

| id | grav. | confiança | onde | problema | prova (curta) | correção sugerida | Issue/DEC |
|---|---|---|---|---|---|---|---|
| S-01 | P2 | confirmado (leitura) | 12 "Executar ação" e "Sincronizar" → 02 (Alertas) | O 12 manda ao Telegram **o nome do paciente e o dia e a hora da consulta** (conflito, falha ao criar e "cancelar lá"). A Política v14 (seção 6, Telegram) só prevê dado de paciente quando falha um aviso de urgência ou de pedido de atendimento (nome, telefone e motivo). | `` texto: `🔁 Integração (${i.cliente_id}): conflito ao enviar para o ${nomePlat}. ${ag.nome_paciente}, ${quando(ag.inicio)}.` `` (e mais 2) | Tirar o nome do aviso do Telegram (só o cliente_id, o código da consulta e a hora), ou incluir o caso na Política. O nome e o telefone já vão para o WhatsApp de alertas da clínica, que é o lugar certo. | nenhuma; o próprio 02 já sabe ("pode ter dado de paciente, como no 10 e no 12") |
| S-02 | P3 | confirmado (simulador) | 02 "Bot reserva" (`onError: continueRegularOutput`) | Se o bot da categoria e o Bot reserva falham, o aviso **some sem alerta**: a execução termina "bem" (o 01 não é chamado), não há e-mail (o 01 tem, #84), e `central_avisos` registra o aviso como se tivesse saído. Como todos os bots usam a mesma credencial e o mesmo chat (#80), quando um falha o reserva quase sempre falha junto. | Caminho simulado: `Bot Alertas ✗ → Bot reserva ✗ FALHOU, seguiu → Resumir aviso → Gravar aviso`; banco: `alertas\|outro\|CLI-007` | Mesmo caminho do 01: ligar a saída de erro do Bot reserva a um "Avisar por e-mail (falha)" (Resend) e só gravar em `central_avisos` depois de algum envio dar certo (ou gravar com `entregue=false`). | #80 (causa), #84 (só no 01) |
| S-03 | P3 | confirmado (simulador) | 03 "Apagar dados da central" e "Apagar dados do painel" (`onError: continueRegularOutput`) | Se a `rx_central_limpar` ou a `rx_painel_limpar` falham, a execução termina normal e **o 01 não avisa**: a limpeza da Central (registro 12 meses, avisos/falhas 90 dias, pedidos de demonstração 180 dias da Política, códigos, sessões, lembranças, `prosp_simulacoes`) e a do painel (registro 12 meses, códigos, sessões, pessoas de clínica apagada, todos prazos da Política) podem parar por dias sem ninguém saber. Cada função é uma transação só: um erro em qualquer DELETE desfaz todos os prazos dela. | Simulado: `Apagar dados da central ✗ FALHOU, seguiu → Apagar dados do painel ✗ FALHOU, seguiu`, "Resposta: undefined" (sem erro na execução) | Tirar o "continuar se falhar" (o 01 avisa) ou ligar a saída de erro a um `Notificar (limpeza falhou)`. Os pontos 4 a 6 do mapa sistema.md tratam só do contrário (as limpezas antigas sem "continuar"). | mapa sistema.md, pontos 4–6 (lado oposto) |
| S-04 | P4 | confirmado (banco) | `rx_central_preparar` / `rx_central_senha_limite` / `rx_central_novo_codigo` (sql/028) | Corrida: dois "Esqueci a senha" ao mesmo tempo passam os dois pelo limite (1 por minuto, 3 por hora, 10 por dia) e deixam **dois códigos valendo** ("pedir outro cancela o anterior" não vale entre pedidos simultâneos). O mesmo vale para `entrar` (depois da senha certa). Risco baixo: o bloqueio de 20 erros por hora segue limitando os chutes, mas os limites prometidos no mapa (DEC-062) podem ser furados com pedidos em paralelo, e o Telegram recebe vários códigos. | Duas transações em paralelo: `senha\|t\|t` e `senha\|t\|t` (2 desafios valendo), 2 `codigo_pedido` no mesmo minuto; o 3º pedido já recebe "Espere 1 minuto" | No início da `rx_central_novo_codigo` (ou da `rx_central_preparar`), `SELECT ... FROM central_acesso WHERE id = 1 FOR UPDATE` (ou `pg_advisory_xact_lock`), serializando os pedidos de código. | DEC-062 |
| S-05 | P4 | confirmado (leitura) | 04 "Chamar simulador (52)" | Único dos três sub-workflows sem `onError: continueRegularOutput` (o 53 e o 54 têm). Se o 52 falhar (timeout de 60 s da OpenAI, que o `neverError` não cobre, ou banco), a execução do 04 para antes do "Responder": a página recebe o erro genérico do n8n em vez de "A IA não respondeu", e o "Depois da simulação" (feito para tratar `s.error`) nunca roda. | `"name":"Chamar simulador (52)", ... "typeVersion":1.1}` sem `onError`; "Chamar sugestões (53)" e "Chamar números (54)" têm `"onError":"continueRegularOutput"` | Pôr `onError: continueRegularOutput` no nó, como nos outros dois. | DEC-096 |
| S-06 | P4 | confirmado (leitura) | `rx_prosp_limpar` (sql/036) | "Quem já recebeu mensagem" sai com **400 dias**; a Política v14 (seção 8) e a DEC-083 dizem **13 meses** (~395 dias): fica de 4 a 5 dias além do prometido. | `DELETE FROM prosp_abordados WHERE ultima < v_hoje - 400;` × Política "Até 13 meses" | `ultima < v_hoje - interval '13 months'` num SQL novo (ou a Política diz 400 dias). | DEC-083 |
| S-07 | P4 | confirmado (leitura) | Política v14, seção 8, linha "Cadastro do paciente" × `rx_clinica_apagar` (sql/047) | A Política diz "Tudo é eliminado com os demais dados da clínica ao fim do contrato", mas desde a DEC-105 `pacientes_exclusoes` (código do paciente, data, origem) fica para sempre, sem prazo. A decisão existe; o texto da Política não acompanhou e não há prazo final. | `-- pacientes_exclusoes fica (sql/047, DEC-105)` | Na próxima versão da Política, dizer que o registro da exclusão fica como prova e por quanto tempo; pôr esse prazo no 03. | DEC-105 |
| S-08 | P4 | confirmado (leitura) | 05 "Webhook (GitHub)" / "Token do GitHub vale?" | Token errado no `/central-github` não avisa no Telegram (o 00 e o 02 avisam, DEC-106) e responde 200 do mesmo jeito (o webhook responde ao receber). É o mesmo `DEPLOY_TOKEN` do `/aplicar-sql`: tentativas de adivinhar o token por essa porta não aparecem. | `Token do GitHub vale?` só tem a saída `[main#0] -> Gravar dados do GitHub`; a saída falsa está solta | Ligar a saída falsa a um "Montar aviso (token errado)" como no 02, ou resolver junto com a separação de tokens da #95. | #95 (o aviso é novo) |
| S-09 | P4 | confirmado (leitura) | `painel_reenvios` (`rx_painel_reenvio`, sql/040) | A limpeza (2 dias) só roda quando chega um pedido novo de "reenviar o link". Sem pedidos, as últimas linhas (IP e cliente) ficam para sempre. Não está no 03. | `DELETE FROM painel_reenvios WHERE quando < now() - interval '2 days';` só dentro da `rx_painel_reenvio` | Repetir esse DELETE no 03 (ou na `rx_painel_limpar`). | mesmo padrão do ponto 3 do sistema.md (mini teste) |

## 2. Detalhes e provas

### S-01: nome do paciente no Telegram pelo 12
- `n8n/12 - Atendimento - Integração de agenda.json`, nós Code "Executar ação" e "Sincronizar" (o mesmo código nos dois):
  ```
  avisos.push({ tipo: 'telegram', texto: `🔁 Integração (${i.cliente_id}): conflito ao enviar para o ${nomePlat}. ${ag.nome_paciente}, ${quando(ag.inicio)}.` });
  tipo: 'telegram', texto: `🔁 Integração (${i.cliente_id}): não consegui criar no ${nomePlat} a consulta de ${ag.nome_paciente}, ${quando(ag.inicio)}.\nErro: ${c.erro}`
  tipo: 'telegram', texto: `🔁 Integração (${i.cliente_id}): cancelar no ${nomePlat} ${ag.nome_paciente}, ${quando(ag.inicio)} (cliente sem WhatsApp de alertas).`
  ```
  Caminho: o 12 → "WhatsApp da clínica?" → "Notificar (integração)" (`texto = {{ $json.texto }}`) → 02 `/notificar` → Bot Alertas. O próprio cenário `scripts/cenarios/02_bot_e_banco_fora.json` usa esse texto ("Maria da Silva, seg 14/10 10:00").
- Política v14, seção 6, linha Telegram: "... em caso de falha na entrega de um aviso de urgência ou de pedido de atendimento, nome, telefone e motivo informados pelo paciente; na prospecção, só códigos ...". Nome mais data e hora da consulta (dado de saúde, por indicar consulta médica) fora desses casos não está previsto. `docs/lgpd/operadora.md:22` repete só o caso da urgência.
- O 02 guarda as execuções que dão certo (#98), então o nome fica também lá.
- Resposta ao foco "02: o que chega no Telegram": os 59 nós `Notificar (...)` dos workflows foram lidos. Com dado de paciente: o 10 "Notificar (aviso não chegou)" (nome, telefone, motivo: previsto na Política) e o 12 (S-01). O 24 (agenda e pacientes) manda só contagens e o nome da clínica ("Nada de dado de paciente"). O 13 manda a mensagem de erro do agente (até 500 letras). O 27 manda o `ultimo_erro` do sistema da clínica. O 41 manda o e-mail recebido inteiro (#71).

### S-02: o aviso some quando os dois bots do 02 falham
- `n8n/02 - Sistema - Notificações no Telegram.json`, nó "Bot reserva": `"onError":"continueRegularOutput"`. Ligações: `Bot reserva [main#0] -> Resumir aviso (central)`. Não há saída de erro nem e-mail.
- Cenário (`tmp_sistema/02_dois_bots_fora.json`): `{"inicio":"Receber aviso","itens":[{"body":{"categoria":"alertas","texto":"⚠️ teste CLI-007"},"headers":{}}],"falhar":["Bot Alertas","Bot reserva"]}`
  ```
  PGDATABASE=aud_sistema_1 node scripts/simular_workflow.mjs "n8n/02 - Sistema - Notificações no Telegram.json" --cenario=.../02_dois_bots_fora.json
  Caminho: Receber aviso → Conferir aviso → Qual bot? [saída 3] → Bot Alertas ✗ FALHOU, seguiu pela saída de erro → Bot reserva ✗ FALHOU, seguiu → Resumir aviso (central) → Gravar aviso (central)
  psql: select categoria,tipo,cliente_id from central_avisos → alertas|outro|CLI-007
  ```
  Nenhum aviso saiu, a execução não tem erro (o 01 não roda) e a Central conta o aviso como recebido. São afetados: o "Web Crypto indisponível" do 00, o "pedido RECUSADO" do 00 e do 02, a "Cópia do n8n parada" e o "aviso de urgência NÃO chegou" do 10, que é o aviso de reserva quando o WhatsApp da clínica falha.

### S-03: limpeza da Central e do painel falha sem aviso
- `n8n/03 - Sistema - Limpeza de dados.json`: "Apagar dados da central" (`SELECT rx_central_limpar()`) e "Apagar dados do painel" (`SELECT rx_painel_limpar()`) com `"onError":"continueRegularOutput"`. O workflow não tem nó de aviso; o único aviso possível é o 01, que só roda quando a execução falha.
- Cenário `{"inicio":"Todo dia às 3h13","itens":[{}],"falhar":["Apagar dados da central","Apagar dados do painel"]}`:
  `… → Apagar dados da central ✗ FALHOU, seguiu → Apagar dados do painel ✗ FALHOU, seguiu` / `Resposta: undefined` (fim normal).
- `rx_central_limpar` (versão do sql/048) faz 14 DELETEs numa função só, e a `rx_painel_limpar` faz 8. Um erro em qualquer um (por exemplo, uma tabela renomeada num SQL futuro) desfaz todos, todo dia, em silêncio.

### S-04: dois códigos ao mesmo tempo
- `rx_central_novo_codigo`: `UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL AND finalidade = p_finalidade; INSERT INTO central_desafios ...`. Antes, a `rx_central_senha_limite` conta `codigo_pedido` em `central_registro`. Nada é travado: a linha que a outra transação ainda não gravou fica invisível.
- Teste (banco próprio): a sessão A faz `BEGIN; SELECT rx_central_preparar('senha_pedir','', '{"email":"jean@rxsync.com.br"}','1.1.1.1','iPad · Safari'); pg_sleep(3); COMMIT` e a sessão B faz o mesmo, com o IP 2.2.2.2, 1 s depois.
  ```
  B: {"desafio": "465d…", "codigo_telegram": "🔐 Central RXSync: código para criar a senha: 240448 …"}   (passou no limite de 1 por minuto)
  central_desafios: senha|t|t  /  senha|t|t     (dois códigos valendo)
  central_registro: 2 × codigo_pedido {"finalidade":"senha"}
  3º pedido em seguida: {"resposta": {"ok": false, "mensagem": "Espere 1 minuto para pedir outro código."}}
  ```
- O código digitado (`rx_central_codigo_conferir`) usa `FOR UPDATE` no desafio: o mesmo código não abre duas sessões e as 5 tentativas valem por desafio. Isso está OK.

### S-05: 52 sem "continuar se falhar" no 04
- `n8n/04 …json`: `{"name":"Chamar simulador (52)","type":"n8n-nodes-base.executeWorkflow","typeVersion":1.1}` (sem `onError`). Comparar com `"Chamar sugestões (53)" … "onError":"continueRegularOutput"` e `"Chamar números (54)" … "onError":"continueRegularOutput"`.
- No 52, "Perguntar à OpenAI (simulação)" tem `neverError: true, timeout: 60000`. O `neverError` cobre status HTTP, não timeout nem erro de rede. Uma falha ali para o 52, depois o 04, e o webhook (`responseMode: responseNode`) fica sem o "Responder". O pedido fica em `prosp_simulacoes` até a limpeza de 1 hora.

### S-06: 400 dias × 13 meses
- `rx_prosp_limpar` (sql/036): `DELETE FROM prosp_abordados WHERE ultima < v_hoje - 400;`
- Política v14, seção 8: "Prospecção: quem já recebeu mensagem: Até 13 meses". DEC-083: "quem já recebeu mensagem: 13 meses". O mapa marketing.md diz "400 dias", a mesma divergência.

### S-07: exclusões do titular sem prazo e Política desatualizada
- `rx_clinica_apagar` (sql/047): `-- pacientes_exclusoes fica (sql/047, DEC-105): é a prova de que o pedido do titular foi atendido, sem dado pessoal.` Nenhuma função nem o 03 apagam `pacientes_exclusoes`.
- Política v14, seção 8, "Cadastro do paciente na área Pacientes": "… fica só um registro com o código do paciente, a data e a origem da exclusão, como prova do atendimento ao pedido. Tudo é eliminado com os demais dados da clínica ao fim do contrato."

### S-08: /central-github sem aviso de token errado
- `n8n/05 …`: ligações `Webhook (GitHub) → Conferir token do GitHub → Token do GitHub vale? [main#0] → Gravar dados do GitHub`, sem `[main#1]`. O webhook não usa `responseNode` e responde 200 sempre. Por isso o `central_github.mjs` não percebe um token errado e escreve "Enviado".

### S-09: painel_reenvios
- Só a `rx_painel_reenvio` apaga (`DELETE FROM painel_reenvios WHERE quando < now() - interval '2 days'`), no começo de cada pedido. A tabela guarda `ip` e `cliente_id`. banco.md (seção 10) diz "2 dias, 24 (a cada pedido)", e isso só vale se houver pedido depois.

## 3. Já conhecidos (uma linha cada)
- #80: todos os bots (01, 02, 04) com a mesma credencial e o mesmo chat; o código da Central chega no mesmo chat.
- #95: mesmo `DEPLOY_TOKEN` no 00, 02 e 05 (S-08 acrescenta que o 05 não avisa token errado).
- #98: 00, 01, 02 e 03 guardam as execuções que dão certo (o 02 com dado de paciente, o 00 com o SQL); o 04 não guarda nenhuma.
- #146: o `/notificar` (02) autentica com a chave geral da Evolution.
- #144: a publicação deixa workflows para trás quando uma etapa falha.
- #101 e central.md, ponto 17: o aparelho lembrado é um fator só (DEC-109).
- central.md, ponto 1: a lembrança fica no `localStorage` do mesmo endereço do Analytics (risco aceito, DEC-109). Conferido: o `central/index.html` guarda só `central_lembranca` e `central_aparencia` no localStorage e a sessão no sessionStorage; a CSP tem `connect-src` só para o n8n.
- sistema.md, ponto 3: o mini teste só é apagado pelo 40, a cada teste novo.
- sistema.md, pontos 4–6: as limpezas antigas do 03 sem "continuar se falhar".
- banco.md, ponto 12: foto do Asaas e liberações saem pelo 03, não pela `rx_clinica_apagar`.
- banco.md, ponto 15: a limpeza da prospecção só roda com o 53 ligado.
- banco.md, ponto 7: a FAQ é esvaziada, não apagada.
- banco.md, seção 10: sem limpeza automática para `uso_mensagens`, `documentos_recebidos`, `avisos_internos_dia`, `conferencias_sql`, `deploy_sql`, `aceites_registro` e `combinados_comerciais`.
- #99: `demo_*` sem prazo. #73: cadastro contratado que nunca vai ao ar.

### Tabela por tabela (foco do 03)
Legenda: **03** = apagada no prazo pelo 03 (direto, `rx_central_limpar` ou `rx_painel_limpar`); **clínica** = apagada pela `rx_clinica_apagar` (25 e 31) no fim do teste ou do contrato; **∞** = cresce sem limite.

| Tabela | Quem limpa / prazo | Política v14 promete? | Situação |
|---|---|---|---|
| respostas_preconsulta | 03, 90 dias após a consulta; clínica | sim, 90 dias | OK |
| api_uso, api_envios | 03, 90 dias; clínica | sim (envios, 90 dias) | OK |
| relacionamento_envios | 03, 400 dias; clínica | sim, 400 dias | OK |
| avisos_saida / avisos_teste_recebidos | 03, 30 / 7 dias | sim, 30 dias | OK |
| central_registro, central_avisos, central_falhas, indicadores_dia, central_pedidos_asaas, central_desafios, central_sessoes, central_lembrancas, central_aparelhos | 03 (`rx_central_limpar`) | não (registro de acesso: "Marco Civil") | OK, mas S-03 |
| pedidos_demonstracao | 03, 180 dias | sim, 180 dias | OK (S-03) |
| asaas_fotos, recursos_liberados | 03, quando a clínica fica "Dados apagados" | — | OK (banco.md, ponto 12) |
| prosp_simulacoes / prosp_sugestoes_pedidos | 03 (1 h) / ao usar ou 1 h (`rx_central_prosp_conversas`) | — | OK |
| painel_usuarios, painel_desafios, painel_sessoes, painel_aparelhos, painel_registro | 03 e 29 (`rx_painel_limpar`) | sim (1 dia, 30 dias, 12 meses) | OK (S-03) |
| painel_reenvios | só a cada pedido novo (2 dias) | não | S-09 |
| mini_teste | 40, a cada teste novo | sim, 90 dias | conhecido (sistema.md, ponto 3) |
| prosp_leads, prosp_contatos, prosp_mensagens, prosp_classificacoes, prosp_indicadores_dia, prosp_anotacoes, prosp_buscas, prosp_regras_disparos, prosp_avisos, prosp_numeros_pedidos | 53 (`rx_prosp_limpar`) | sim (90, 180, 30 dias; 25 meses) | depende do 53 (banco.md, ponto 15) |
| prosp_abordados | 53, 400 dias | sim, 13 meses | S-06 |
| prosp_publico_contatos | em cascata com contatos e públicos | — | OK |
| prosp_nao_contatar | ∞ | sim: "enquanto a RXSync fizer prospecção" | OK (DEC-073) |
| prosp_campanhas, prosp_conjuntos, prosp_anuncios, prosp_versoes, prosp_prompts, prosp_regras, prosp_publicos, prosp_numeros, prosp_numeros_segredos, prosp_relatorios | só pela Central (configuração) | — | ∞ devagar, sem dado pessoal |
| prosp_custos, prosp_ajustes, prosp_sinais, central_config, central_acesso, central_github, config_segredos, precos, estado_workflows | tamanho fixo (chave fixa ou 1 linha) | — | OK |
| central_whatsapp | o 05 apaga as clínicas que saíram do ar (precisa de pelo menos 1 no ar) | — | OK |
| agendamentos, grade_horarios, fila_espera, documentos_recebidos, uso_mensagens, medicos, tipos_consulta, grade_medicos, funcoes_medico, perguntas_preconsulta, feriados_config, integracoes_agenda, integracoes_pagamento, pagamentos_consulta, importacoes_agenda, importacoes_pacientes, pacientes, pacientes_juntados, api_chaves, avisos_destinos, clinica_ultimo_envio | clínica (crescem durante o contrato) | sim, "enquanto durar o contrato" | OK |
| pacientes_exclusoes | ∞ (DEC-105) | a Política diz "eliminado" | S-07 |
| aceites_registro, aceites_documentos, combinados_comerciais | ∞ (prova do contrato) | sim: "registro do aceite mantido como prova" | OK (central.md, ponto 12) |
| cadastro, faq | ∞ (as linhas ficam como "Dados apagados" ou esvaziadas) | — | conhecido (banco.md, ponto 7; #73) |
| avisos_internos_dia, conferencias_sql, deploy_sql | ∞ (sem dado pessoal) | — | conhecido (banco.md, seção 10) |
| feriados_regras, nichos | referência | — | OK |
| demo_* (5) | ∞ | não | #99 |

**Crescem sem limite:** `avisos_internos_dia`, `conferencias_sql`, `deploy_sql`, `pacientes_exclusoes`, `aceites_registro`, `aceites_documentos`, `combinados_comerciais`, `prosp_nao_contatar`, as linhas de `cadastro` e `faq` das clínicas apagadas, as de configuração da prospecção e as `demo_*`.
**A Política promete e o 03 não cumpre sozinho:** mini teste (está no 40), os prazos da prospecção (estão no 53, só com ele ligado), "quem já recebeu mensagem" (400 dias × 13 meses, S-06) e `pacientes_exclusoes` (S-07). Os prazos da Central e do painel dependem de uma limpeza que falha em silêncio (S-03).
**`rx_clinica_apagar` × tabelas com `cliente_id`:** as 41 tabelas com `cliente_id` estão todas cobertas pela função ou por outra regra. As que ela não apaga: `aceites_documentos`, `aceites_registro` e `combinados_comerciais` (prova do contrato); `pacientes_exclusoes` (DEC-105); `asaas_fotos` e `recursos_liberados` (03); `painel_usuarios` e `painel_sessoes` (03/29, pelo status "Dados apagados", que o 25 e o 31 gravam); `painel_registro` e `central_avisos` (12 meses e 90 dias); `central_pedidos_asaas` (12 meses); `central_whatsapp` (05); `painel_reenvios` (S-09); `prosp_leads` (53); `cadastro` (fica).

## 4. Conferido e OK
- **errorWorkflow:** os 31 workflows (00, 02 a 05, 10 a 14, 20 a 32, 40 a 42, 50 a 54) apontam para `lOXNywTs0XXrWmuu`, que é o 01. O 01 não aponta para si mesmo.
- **01:** manda nome do workflow, último nó, `error.message` e link. Nenhum `throw` com dado pessoal nos workflows (só textos fixos no 20, 21, 22 e 23). A mensagem vai sem filtro (um erro de conversão do Postgres repete o valor recusado), mas isso cabe em "falhas" na Política. Falha no gatilho tratada. Fluxo Telegram → reserva → e-mail → `central_falhas` (sem a mensagem, DEC-056).
- **02:** categoria desconhecida vai para Sistema; corte em 4.000 letras (com o prefixo do reserva, fica abaixo de 4.096); `central_avisos` sem o texto (DEC-055); `/notificar-github` com aviso de token errado (DEC-106).
- **00:** token conferido duas vezes (nó e `rx_aplicar_sql`); prova OIDC (iss, aud, exp/nbf, repo, ref, workflow_ref, RS256); caminho sem Web Crypto (DEC-108) com aviso uma vez por dia (dia de Brasília no SQL); `deploy_sql.arquivo` é chave primária e `publicar.yml`/`backup.yml` têm `concurrency: publicar`, então não há aplicação dupla.
- **04:** lista fechada de ações; sessão de 64 hex; "_" tirado de `dados`; limite de 24.000 letras; código de 6 dígitos, bcrypt, 10 min, 5 tentativas com `FOR UPDATE`; bloqueio por IP e geral; sessão de 8 h e 30 min sem uso, guardada em SHA-256; o código e o `email_clinica` nunca voltam para a página; e-mail sempre para o endereço do cadastro; ação sem nível recusada (`rx_central_leituras`, DEC-085); nível 3 com senha recente; lembrança girando a cada uso com folga de 24 h e detecção de cópia; `Cache-Control: no-store`; não guarda execuções.
- **05:** 23h50 em America/Sao_Paulo e `rx_central_hoje()` em Brasília; Evolution só leitura com "continuar se falhar" (estado "erro"); a mesma regra de "no ar" do 23.
- **03:** cron 3h13 em America/Sao_Paulo; o SQL da pré-consulta pode rodar de novo sem mudar nada.
- **Fuso:** 00, 01 e 02 não têm `settings.timezone`, mas não têm relógio e as datas são calculadas no SQL com `AT TIME ZONE`.
- **Actions:** `central.yml` só lê (GITHUB_TOKEN); `backup.yml` confere as publicações antes de copiar.

---

## Anexo · Auditoria (só leitura) — Atendimento, workflows 10 a 14

Base: `rxsync-sistema` main (10ae9da). Banco de teste: `aud_atendimento_1` (cópia do `rx_modelo_cenarios`, já apagado).
Ferramentas de prova (na pasta `tmp_atendimento/`): `tool.mjs` (roda a consulta de um nó Postgres/postgresTool com os
parâmetros na ordem do `queryReplacement`), `followup.js` (roda o código do nó "Precisa de follow-up?").

## 1. Tabela

| id | grav. | confiança | onde | problema | prova (curta) | correção sugerida | Issue/DEC |
|---|---|---|---|---|---|---|---|
| A-01 | P1 | provável | 10 · "É o dono?" → "Perguntar ao assistente do dono" → "Responder ao dono" | Com o webhook forjado da #91, basta pôr `sender.phone_number` = número do dono para o pedido ir ao assistente de gestão com o token verdadeiro da clínica, e a resposta (agenda com nomes e telefones, resultados; e, com `dono_pode_editar`, cancelar consultas e mandar recados aos pacientes) sai na conversa indicada no próprio pedido | o telefone e a conversa vêm só do `body`; "Responder ao dono" posta em `body.conversation.id` | conferir a origem do webhook (#91) **e** ler o telefone do contato pelo Chatwoot (GET da conversa com a credencial), nunca do `body`, antes de desviar para o 13 | novo dentro da #91 |
| A-02 | P2 | confirmado | 10 · `cancelar_agendamento` e `remarcar_agendamento` (`rx_agenda_remarcar`, sql/047) | Quem souber o telefone e o horário de outro paciente cancela ou remarca a consulta dele de qualquer conversa: o telefone que localiza a consulta vem da IA (`$fromAI`), contra a DEC-018 | banco: conversa 5009 remarcou e cancelou a consulta da "Bia" (conversa 5002) | localizar só por `conversa_id` ou pelo telefone **do Webhook** (`rx_tel_chave`); telefone dito pela pessoa só para listar e confirmar | DEC-018, DEC-104 |
| A-03 | P2 | confirmado | 10 · Wait "Esperar abertura da janela" → "Redigir follow-up" → "Enviar follow-up" | Retomada duplicada: cada resposta da IA deixa uma espera; à noite todas são remarcadas para 9:05 do dia seguinte e acordam juntas, e nenhuma confere de novo antes de enviar → o paciente recebe 2, 3, 4 retomadas na mesma hora | `followup.js`: 3 esperas → as 3 "seguem para Enviar follow-up" | reconferir a conversa logo antes de enviar (como o "Ainda é a última?") e/ou guardar uma marca por conversa (`estado_workflows`) | — |
| A-04 | P2 | confirmado | 10 · `criar_agendamento` (e `remarcar_agendamento`) | O banco não confere antecedência mínima, limite de dias, horário no passado (só o remarcar confere passado), intervalo entre consultas nem a duração: só o `horarios_livres` confere. Uma data errada da IA vira "agendado" | banco: criou consulta hoje às 07:00 com agora 08:44 (`resultado 1`) e uma de 4 h (`resultado 4`) | repetir no `criar_agendamento`/`rx_agenda_remarcar` as regras do `horarios_livres` (inicio > now() + antecedência, ≤ janela, fim = início + duração/tipo, buffer) | — |
| A-05 | P2 | confirmado | 10 · "Registrar na conversa" / "Responder à IA" (`/acionar-equipe`) | Se o WhatsApp para a equipe não chega (Evolution fora, `whatsapp_alerta` vazio), a ferramenta manda à IA "Equipe acionada. Diga à pessoa que a equipe foi avisada", a nota "🔔 Equipe acionada … aviso enviado para" é gravada e a IA fica muda pela pausa — também na **urgência** | `mensagem` é fixa; a nota sai antes do "Aviso chegou?" | com `aviso_enviado = false`, outra mensagem à IA (passar o telefone da recepção/urgência) e nota sem silenciar | — |
| A-06 | P3 | confirmado | 10 · `ver_grade`; `aceitar_vaga` | `ver_grade` lista feriados "sem atendimento" mesmo com `func_feriados` desligado (a IA recusa um dia que `horarios_livres`/`criar` aceitam); `aceitar_vaga` confere feriado sempre (vaga em feriado vira "indisponivel" para quem atende em feriado) | banco: `ver_grade` mostra 02/11 Finados; `horarios_livres` com `NAO` dá horários em 02/11 | passar `func_feriados` às duas | DEC-028 (mesma regra) |
| A-07 | P3 | confirmado | 10 · "Precisa de follow-up?" | Terceira lista de "parar" (além das do 11 e 14, #82): `\bpar[ea]\b` pega "para"/"pare" em qualquer frase ("marcar **para** sexta", "não quero esse horário") e bloqueia a retomada; e não tem "SAIR" | node: "Quero marcar para sexta" → true; "SAIR" → false | usar a mesma regra do 11/14 (`_pediuParar`) | #82 (lista nova) |
| A-08 | P3 | confirmado | 10 · "É o dono?" | Dono reconhecido só pelos 8 últimos dígitos, sem o DDD (o resto do sistema usa DDD + 8, DEC-034): paciente de outro DDD com os mesmos 8 finais cai no assistente de gestão | `donos.some(n => n.slice(-8) === fone.slice(-8))` | comparar DDD + 8 como no "Juntar FAQ" | DEC-034 |
| A-09 | P3 | provável | 10 · `Montar` (prompt) × convite do Google do 14 | A instrução de SAIR → `nao_contatar` só entra no prompt com `func_retorno`/`func_reativacao`; a clínica que só tem a pesquisa recebe o convite do Google do 14 com "responda SAIR" e a IA não tem instrução para isso; com o recurso `pesquisa` liberado sem `relacionamento`, `nao_contatar` responde "desligado" e não grava | `relac_txt` exige `_rec.relacionamento` e um dos botões; `nao_contatar` exige `relacionamento` | pôr a regra do SAIR sempre que o 14 puder enviar (Google incluído) e gravar `nao_contatar` também com `pesquisa` | DEC-024, DEC-026 |
| A-10 | P3 | confirmado | 10 · `cancelar_agendamento` | Cancela consulta que já passou (muda o histórico: "já teve consulta", Resultados); compara telefone por dígitos exatos (o remarcar usa `rx_tel_chave`) | banco: cancelou a consulta das 07:00 já passada (`cancelados 1`) | `inicio > now()` e `rx_tel_chave` | — |
| A-11 | P3 | provável | 12 · "Sincronizar" | Exceção dentro de `sincronizarCliente` (o `catch`) gera `query: null` e o item é pulado (`if (!r.query) continue`): nada grava `status/ultimo_erro` e nenhum aviso sai — falha silenciosa repetida a cada 2 min | trecho na seção 2 | gravar o erro e mandar o aviso também no `catch` | — |
| A-12 | P4 | confirmado | 11 · "Enviar lembrete", "Enviar oferta" | Falha no envio: o lembrete fica sem marca e é tentado a cada 10 min até 30 min antes; a oferta volta à fila e é oferecida de novo à mesma pessoa a cada 10 min; sem aviso a ninguém | saída de erro do lembrete não ligada; "Devolver à fila" não grava a vaga em `vagas_recusadas` | contar tentativas / avisar Alertas | — |
| A-13 | P4 | provável | 10 · `confirmar_presenca` | Marca a consulta futura mais próxima **da conversa**, não a do lembrete: mãe e filho na mesma conversa → o "confirmo" do lembrete do filho marca a da mãe | `ORDER BY inicio LIMIT 1` por `conversa_id` | receber o início da consulta, como o cancelar | — |
| A-14 | P4 | confirmado | docs/mapa/atendimento.md, tabela "10: ferramentas da IA" | Linha "Remarcar · Não há ferramenta própria: o roteiro manda criar a consulta nova e só depois cancelar a antiga" contradiz a linha `remarcar_agendamento` e a DEC-104 | — | tirar a linha | DEC-104 |

Contagem: P1 = 1, P2 = 4, P3 = 6, P4 = 3.

## 2. Detalhes e provas

### A-01 (P1, provável) — telefone forjado abre o assistente do dono (novo dentro da #91)
`10 - Atendimento - IA de atendimento.json`, nó **É o dono?**:
```js
const fone = t(b.sender?.phone_number || b.conversation?.meta?.sender?.phone_number).replace(/\D/g, '');
const donos = t(row.dono_whatsapp).split(/[,;\/]/).map(n => n.replace(/\D/g, '')).filter(n => n.length >= 10);
const ativo = (row.recursos || {}).assistente_dono === true && t(row.assistente_dono_ativa).toUpperCase() === 'SIM' && !!t(row.token_autoedicao);
const eh = ativo && fone.length >= 10 && donos.some(n => n.slice(-8) === fone.slice(-8));
```
**Montar pedido do dono**: `corpo: { token: $('Ler cadastro').first().json.token_autoedicao, ... }`; **Responder ao dono**:
`.../conversations/{{ $('Webhook').first().json.body.conversation.id }}/messages`.
Caminho: pedido falso em `/webhook/chatwoot` com `inbox.id` da clínica, `conversation.id` = a conversa do próprio
atacante com a clínica (ele manda uma mensagem pelo WhatsApp), `id` = o número dessa última mensagem (sequencial; cada
erro para no "Ainda vale?" sem custo para ele), `sender.phone_number` = número do dono (`dono_whatsapp`). O "Ainda vale?"
passa (é mesmo a última mensagem dessa conversa), "É o dono?" dá verdadeiro, o 13 recebe o token verdadeiro do banco e o
agente usa `ver_agenda`, `ver_paciente`, `ver_resultados`… (e `cancelar_consulta`, `avisar_pacientes` se
`dono_pode_editar = SIM`). A resposta vai para a conversa do atacante, isto é, para o WhatsApp dele.
A #91 cita o telefone em `criar_agendamento`, `nao_contatar` etc., mas não este desvio. Não testei em produção
(proibido); a leitura do caminho não deixa dúvida, mas depende de acertar o `id` da mensagem.

### A-02 (P2, confirmado) — cancelar/remarcar consulta de outro paciente
`cancelar_agendamento`:
```sql
AND (conversa_id = $4::bigint OR (length(regexp_replace($2, '\D', '', 'g')) >= 8 AND regexp_replace(telefone_paciente, '\D', '', 'g') = regexp_replace($2, '\D', '', 'g')))
```
com `$2 = $fromAI('telefone_paciente', ...)`; `rx_agenda_remarcar` (sql/047:76): `OR (v_tel IS NOT NULL AND rx_tel_chave(g.telefone_paciente) = v_tel)` com `p_telefone` vindo de `$fromAI`. O prompt ainda manda "peça o telefone e o horário marcado". DEC-018: "o telefone do contato vem do Webhook, nunca da IA".
Prova (banco local, consulta 990001 da "Bia Outra", conversa 5002, telefone 5548999990002):
```
node tool.mjs "$W" remarcar_agendamento '["aud","48 99999-0002",5009,"2026-10-27T10:00:00-03:00","2026-10-29T15:00:00-03:00",...]'
[{"resultado":"990001"}]
node tool.mjs "$W" cancelar_agendamento '["aud","5548999990002","2026-10-29T15:00:00-03:00",5009,"SIM"]'
[{"cancelados":1}]
990001|Bia Outra|2026-10-29 15:00:00|...|cancelado|5002|ia
```

### A-03 (P2, confirmado) — retomadas duplicadas às 9:05
Cada "Enviar resposta no Chatwoot" → "Follow-up ligado?" → "Esperar retorno" (N horas). Em "Precisa de follow-up?":
```js
const alvo = d.hour < HORA_INI ? d : d.plus({ days: 1 });
retomar_em = alvo.set({ hour: HORA_INI, minute: 5, second: 0, millisecond: 0 }).toUTC().toISO();
```
A idade é medida pela **última** mensagem da IA, então todas as esperas de uma conversa da noite passam e são
remarcadas para o mesmo 9:05. Ao acordar, "Esperar abertura da janela" → "Reler conversa" → "Precisa de follow-up?"
(estado igual para todas) → "Redigir follow-up" → "Validar follow-up" → "Enviar follow-up", sem nova conferência.
Prova: `node tmp_atendimento/followup.js` (código real do nó, 3 respostas da IA entre 18:35 e 18:50):
```
execução 1 -> segue para Redigir follow-up e Enviar follow-up
execução 2 -> segue para Redigir follow-up e Enviar follow-up
execução 3 -> segue para Redigir follow-up e Enviar follow-up
```
De dia não acontece (a primeira envia e as seguintes veem a retomada recente e param).

### A-04 (P2, confirmado) — criar_agendamento aceita passado, fora da antecedência e qualquer duração
`criar_agendamento`, CTE `chk`: só `rx_na_grade`, `rx_ocupado`, médico, tipo, botão, pré-consulta e feriado; nenhuma
condição sobre `$5` × `now()`, antecedência (`antecedencia_minima_h`), janela (`janela_agendamento_dias`) nem `buffer_min`;
sem tipo, o `fim` é o que a IA mandou. (A restrição `agendamentos_check` só barra `fim <= inicio`, que volta à IA como erro.)
```
--- criar no passado (hoje 07:00 BRT, agora 08:44 BRT)       [{"resultado":"1"}]
--- criar com 4 horas de duração                              [{"resultado":"4"}]
```

### A-05 (P2, confirmado) — "equipe avisada" quando o aviso não chegou
"Responder à IA":
```js
JSON.stringify({ aviso_enviado: !!($('Avisar equipe no WhatsApp').first().json.key || {}).id, mensagem: 'Equipe acionada. Diga à pessoa que a equipe foi avisada e vai retornar.' })
```
"Registrar na conversa" roda antes do "Aviso chegou?" e grava `🔔 Equipe acionada (...) — aviso enviado para ${alerta || 'NENHUM NÚMERO...'}`; o "Verificar silêncio humano" cala a IA com essa nota. Só a RXSync recebe o Telegram (#80).

### A-06 (P3, confirmado) — feriado: ver_grade e aceitar_vaga ignoram func_feriados
`ver_grade`: `feriado_nome($1::text, dd::date)` sem `func_feriados` (e com `CURRENT_DATE` em UTC). `aceitar_vaga`:
`(SELECT feriado_nome($1::text, (f.vaga_inicio AT TIME ZONE $3::text)::date) FROM f) AS feriado` sempre.
```
ver_grade: "feriados_sem_atendimento_proximos_60_dias":[{"data":"02/11/2026","feriado":"Dia de Finados"},...]
horarios_livres(... "NAO" ...) em 02/11: [{"inicio":"2026-11-02T07:00:00-03:00",...
```
O prompt manda a IA dizer que "nesse dia não há atendimento por ser feriado" com base no `ver_grade`.

### A-07 (P3, confirmado) — terceira lista de "parar", frouxa
"Precisa de follow-up?": `const PARAR = /(\bpar[ea]\b|n[aã]o quero|sem interesse|...)/i;`
```
"Quero marcar para sexta" true · "É para minha filha" true · "Não quero esse horário, tem outro?" true · "SAIR" false
```

### A-08 (P3, confirmado) — dono só pelos 8 finais
Trecho em A-01 (`n.slice(-8) === fone.slice(-8)`). O "Juntar FAQ" do mesmo workflow compara DDD + 8 (`_mesmoNumero`).

### A-09 (P3, provável) — SAIR do convite do Google sem instrução
`Montar`: `const relac_txt = (_rec.relacionamento !== true || !(_onf(_p.func_retorno) || _onf(_p.func_reativacao))) ? '' : '... chame nao_contatar ...'`.
14, CTE `cli`: `on_google` depende só de `pesquisa` + `pesquisa_ativa` + link (DEC-026). `nao_contatar`: `WHERE $2::text = 'SIM'` com `$2 = recursos.relacionamento`.

### A-10 (P3, confirmado) — cancelar o passado
`cancelar_agendamento` sem `inicio > now()`; prova: `cancelar ... "2026-10-19T07:00:00-03:00" → [{"cancelados":1}]` (consulta já passada).

### A-11 (P3, provável) — 12: falha interna sem registro
"Sincronizar":
```js
try { r = await sincronizarCliente(http, i, 'completo'); }
catch (e) { r = { res: { cliente_id: i.cliente_id, erro: 'falha interna: ' + ... }, query: null, params: null, avisos: [] }; }
if (!r.query) continue;
```
Erro de leitura do Reservio (caminho normal) grava e avisa (`telegram_erro`); exceção não.

### A-12 (P4) — 11: envio com erro repetido a cada 10 min
"Enviar lembrete" `onError: continueErrorOutput` sem ligação na saída 1; "Devolver à fila" (`status = 'aguardando'`, sem
`vagas_recusadas`) e o "Oferecer vagas" escolhe a mesma pessoa de novo.

### A-13 (P4) — confirmar_presenca
`SELECT id FROM agendamentos WHERE ... AND inicio > now() AND conversa_id = $2::bigint ... ORDER BY inicio LIMIT 1`.

### A-14 (P4) — mapa desatualizado
`docs/mapa/atendimento.md`: "| Remarcar | `agendamentos` | Não há ferramenta própria: o roteiro manda criar a consulta nova e só depois cancelar a antiga. |".

## 3. Já conhecidos
- #91 — `/webhook/chatwoot` sem autenticação (novo dentro: A-01).
- #82 — SAIR em dois lugares (11 × 14) (novo: a terceira lista do 10, A-07); adaptador do Reservio duplicado no 12: as
  linhas do adaptador e de `sincronizarCliente` são iguais nas duas cópias (diff por linha só mostra o código próprio de
  cada nó); **não achei bug concreto causado pela divergência hoje**.
- #82 / banco.md ponto 5 — intervalo 90 s do 14 × 60 s da função.
- #98 — execuções com erro de 10, 11, 13, 14 guardam dados de paciente.
- #146 — `/acionar-equipe`, `/avaliacao`, `/assistente-dono-acao` usam a chave da Evolution.
- #139 — token antigo do painel (`token_autoedicao`) aceito pelo 13.
- #80 — Telegram único para "aviso não chegou".
- atendimento.md ponto 1 / DEC-104 — remarcar não oferece a vaga antiga à fila.
- jornadas.md ponto 6 — dono × `numeros_sem_ia`.

## 4. Conferido e OK
- `queryReplacement` de todas as ferramentas e nós Postgres do 10, 11, 13, 14 batem com `$1..$n` e tipos; todos em lista (sem vírgula partindo valor).
- Ferramentas usam `cliente_id` e `conversation.id` do servidor (Ler cadastro/Webhook), não da IA; botões e recursos vêm do cadastro (DEC-018, DEC-063); nenhum confere nome de plano.
- Erros de `criar_agendamento`/`remarcar` voltam à IA como texto (`conflito`, `fora_da_grade`…) ou erro da restrição; nada de erro vira "agendado".
- Duas mensagens seguidas: "Ainda vale?" e "Ainda é a última?" deixam só a execução da última responder; o segundo `criar` no mesmo horário dá `conflito`.
- Fuso: `horarios_livres`, `criar`, `rx_na_grade`, `rx_agenda_remarcar` usam o fuso da clínica (validado em `pg_timezone_names`); banco em UTC.
- `rx_modo_medicos` (sql/047) exige `func_medicos` (DEC-103); "Ler médicos" e as ferramentas usam a função.
- Link de pagamento: só do banco, marca só com id do Chatwoot (DEC-091/092).
- 11: lembretes 8h–20h no fuso, sem duplicar (marca por chave), presença confirmada não recebe; vaga oferecida a uma pessoa por vez (`NOT EXISTS ... oferecida ... vaga_inicio`), uma vaga por pessoa; expiração limpa médico e tipo (DEC-105); pesquisa 1/30 dias e `nao_contatar`.
- 13: cliente e permissão vêm do banco pelo token (Validar ação, "Ler cadastro (ação)"); `ver_paciente` só leitura (DEC-041).
- 14: dia útil 9h–17h59 no fuso, feriado com `func_feriados` (DEC-028), `conversou_em` (DEC-027), limites 10/30/5 (DEC-022), 2 convites sem resposta, `rx_reservar_envio`.
- 12: falha de leitura do Reservio grava `ultimo_erro` e avisa uma vez; só clínicas ativas (DEC-100).
- `settings.errorWorkflow` = 01 nos cinco workflows.

---

## Anexo · Auditoria (só leitura): Clientes, workflows 20 a 29

Base: `rxsync-sistema` main 10ae9da, `rxsync` main. Banco de teste: `aud_clientes_1` (cópia do `rx_modelo_cenarios`), apagado no fim.
Cenários usados ficam em `tmp_clientes/` (`c20_reaceite.json`, `c23_reaceite.json`, `c22_faq3.json`, `c23_faq3.json`).

## 1. Tabela

| id | grav. | confiança | onde | problema | prova (curta) | correção sugerida | Issue/DEC |
|---|---|---|---|---|---|---|---|
| C-01 | P2 | confirmado | 25 "Limpar cadastro" (e 31) + 20 "Montar linha" + 23 "Achar cliente" + gatilho `rx_conexao_prazo` (sql/040) | Clínica que já foi ao ar, teve os dados apagados e volta a contratar com o mesmo e-mail reaproveita a linha com o `data_golive` antigo: o link de conexão nasce com 4 h e o 23 nunca mostra o código ("só pelo painel"), e o painel não abre antes do go-live. A clínica paga e não consegue conectar o WhatsApp. | Simulado: depois do 20 (aceite), `data_golive = 2026-08-01` ficou; token de conexão novo → prazo 4,0 h; 23 `qr` → "Responder (só pelo painel)". | O "Limpar cadastro" do 25 (e o expurgo do 31) zerar `data_golive`, `trial_fim`, `expurgo_aviso`; ou o 20, ao reaproveitar linha "Dados apagados", zerar esses campos. SQL de correção para linhas já apagadas. | nova (o 20 aceita "Dados apagados" de propósito; o 25 tem a regra `reaceitou`) |
| C-02 | P3 | confirmado | 25 "Classificar" | Mesma raiz: no teste repetido depois de "Dados apagados", `jaFoiAoAr` é verdadeiro pelo `data_golive` velho, então nem o aviso "parado" nem a exclusão por abandono (30 dias do aceite, Termos 4.12 e Política seção 8) acontecem. | `motivo = 'abandono'` exige `!jaFoiAoAr`; `jaFoiAoAr = data_golive <> ''`, que o 25 nunca limpa. | A mesma do C-01. | Termos 4.12; parecido com a #73, mas é outro caso (teste) |
| C-03 | P3 | confirmado | 22 "Gravar FAQ" → "Notificar (onboarding concluído)" → "Enviar link de conexão" | O formulário com N perguntas na FAQ manda N avisos no Telegram e N e-mails iguais com o link de conexão. | Simulado com 3 perguntas: `Gravar FAQ ×3 → Notificar (onboarding concluído) ×3`. | `executeOnce` no "Notificar (onboarding concluído)" (e no e-mail), ou um nó que junte os itens antes. | nova |
| C-04 | P3 | confirmado | 23 "Ligar a FAQ" → "Montar corpo do e-mail" → "Avisar o cliente" → "Notificar (no ar)" | No go-live, o e-mail "Sua assistente está no ar" e o aviso "🚀 No ar" saem uma vez por pergunta da FAQ, e os N itens voltam ao "Um de cada vez". | Simulado: `Ligar a FAQ ×3`; os nós seguintes rodam por item e não têm `executeOnce`. | `executeOnce` em "Montar corpo do e-mail"/"Avisar o cliente"/"Notificar (no ar)", ou juntar os itens antes. | nova |
| C-05 | P3 | confirmado | 24 "Validar e montar" (`email`, `telefone`, `numero_reserva`, `telefone_urgencia`) | O painel grava qualquer texto como e-mail da conta e os telefones com máscara. A Central (`rx_central_validar`) recusa e-mail inválido e guarda só dígitos (regra do CLAUDE.md). Com o e-mail inválido, `rx_painel_dono` recusa e a clínica não consegue criar a senha; cobranças e avisos também param. | Simulado: `salvar` com `email: "contato-sem-arroba"`, `telefone: "(41) 99999-0000"` → "Salvo!"; banco: `contato-sem-arroba|(41) 99999-0000|(41) 3333-0000`; `rx_painel_dono` → "O e-mail do cadastro não é válido". | Aplicar no 24 as regras da `rx_central_validar` para `email` e telefones (ou chamar a própria função). O 22 também guarda `telefone_urgencia` com máscara. | #82 cita a duplicação; a divergência é nova |
| C-06 | P4 | confirmado | 23 "Avisar o cliente" | Se o Resend falha, o e-mail "está no ar" (com as instruções do painel) não sai e ninguém é avisado. O "Notificar (no ar)" diz que está tudo certo. | `onError: continueRegularOutput` e nenhum nó confere `$json.error`. | Acrescentar "⚠️ e-mail não saiu" no aviso, como o 29 faz. | nova |
| C-07 | P4 | confirmado | 22 "Enviar link de conexão" | O e-mail falha depois de gravar (`onboarding_status = Concluido`, token apagado): a página recebe erro, o reenvio responde "já foi preenchido" e o link de conexão nunca chega. Só o 01 avisa. | `retryOnFail` sem `onError`, depois de "Atualizar cadastro". | `continueRegularOutput` + aviso no Telegram pedindo para reenviar o link pela Central, e resposta de sucesso à página. | nova |
| C-08 | P4 | confirmado | 24 "Juntar indicadores" | A pesquisa de satisfação (NPS) em Resultados depende do recurso `fila`, não do recurso `pesquisa`. Uma clínica com só a `pesquisa` liberada (DEC-063) não vê as notas. | `const pesquisa = base.tem_fila ? {...} : null`, com `tem_fila = recursos.fila === true`. | Usar `recursos.pesquisa`. | DEC-063 |
| C-09 | P4 | provável | `rx_api_autorizar` (sql/029:317) | O limite por minuto e por dia é contado e depois gravado, sem trava. Chamadas ao mesmo tempo passam do limite. | `SELECT count(*) ... >= limite_minuto` e depois `INSERT INTO api_uso`, sem `pg_advisory_xact_lock` nem `FOR UPDATE`. | `pg_advisory_xact_lock(hashtext('api_uso|' || v_k.id))` antes de contar. | DEC-031 |
| C-10 | P4 | confirmado | 24 "Registrar ação (painel)", 29 "Porteiro", 20 "Preparar" | O IP é lido de um jeito diferente em cada workflow: o 24 pega primeiro o `x-forwarded-for` (que o navegador pode mandar), o 29 pega primeiro o `x-real-ip` e o 20 pega o último item do XFF. Além disso, o "por onde veio" (`api`/`assistente`) e o `alterado_por` vêm de `body.origem`, que a página também pode mandar. O registro de acesso (#102) pode ficar errado. | Trechos na seção 2. | Uma regra só: `x-real-ip` primeiro. Aceitar `origem` só de chamada interna (por exemplo, um cabeçalho com segredo próprio). | #102, #101 |

Contagem: P1 0 · P2 1 · P3 4 · P4 5.

## 2. Detalhes

### C-01 (P2): linha "Dados apagados" reaproveitada fica com o go-live antigo
- O 20, nó "Montar linha", aceita a linha antiga: `const ETAPAS_INICIAIS = ['', 'Lead sem aceite', 'Aceite registrado', 'Dados apagados'];` e acha a linha pelo e-mail.
- O 25, nó "Limpar cadastro", zera dezenas de campos, mas **não** `data_golive`, `trial_fim` nem `expurgo_aviso`. Ninguém zera esses campos (grep em 20 a 23, 31 e 04).
- O 23, nó "Achar cliente": `const depoisDoGoLive = String(cliente.data_golive || '').trim() !== '';` … `so_conectado: cliente._via === 'conexao' && depoisDoGoLive`.
- O gatilho `rx_conexao_prazo` (sql/040): `WHEN btrim(COALESCE(NEW.data_golive, '')) = '' THEN now() + interval '7 days' ELSE now() + interval '4 hours'`.
- O painel não abre: o `token_autoedicao` foi apagado no expurgo e só volta no go-live (`rx_painel_aberto`). Pela Central, `link_conectar_reenviar` e `rx_conexao_pedir` recusam "depois do go-live".
- Prova:
  ```
  INSERT cadastro CLI-REV status 'Dados apagados', data_golive '2026-08-01 10:00:00', email volta@clinica.test
  simular 20 (aceite contratado, mesmo e-mail) → Resposta {"ok":true,"cliente_id":"CLI-REV"}
  banco: CLI-REV|Aceite registrado|contratado|2026-08-01 10:00:00|2026-08-08|2026-08-24|2026-10-19 08:45:20
  UPDATE ... token_conexao=... RETURNING horas de prazo → 4.0
  simular 23 {acao:qr, token} → ... Pode mostrar o código? [saída 1] → Responder (só pelo painel)
  ```

### C-02 (P3)
Trecho do 25, "Classificar": `else if (etapaAbandono && !jaFoiAoAr && aceite && hoje > somar(aceite, 30) && (!expEm || reaceitou)) motivo = 'abandono';` e o "parado": `if (!acao && !motivo && etapaAbandono && !jaFoiAoAr && ...)`. O `reaceitou` foi feito para esse caso, mas o `jaFoiAoAr` velho anula a regra.

### C-03 (P3)
O "Montar FAQ" devolve um item por pergunta. O "Gravar FAQ" (`queryBatching: independently`) devolve um item por pergunta. O "Notificar (onboarding concluído)", o "Montar corpo do e-mail" e o "Enviar link de conexão" (`to: [$('Montar linha').first().json.email]`) rodam uma vez por item. Saída do simulador:
`… Montar FAQ → Tem FAQ? ×3 [saída 0] → Gravar FAQ ×3 → Notificar (onboarding concluído) ×3 (simulado) → Montar corpo do e-mail`.

### C-04 (P3)
O "Achar FAQ do cliente" devolve `minhas.map(...)` (um item por pergunta) → "Ligar a FAQ" (`independently`) → Set → Resend → Telegram, todos por item. Saída: `Achar FAQ do cliente → Tem FAQ? ×3 [saída 0] → Ligar a FAQ ×3 → Montar corpo do e-mail`.

### C-05 (P3)
O 24, "Validar e montar", não trata `email` nem `telefone`; os dois caem em `linha[chave] = txt(d[chave]);`. `telefone_urgencia` e `numero_reserva` caem em `if (['telefone_urgencia','whatsapp_alerta','numero_reserva'].includes(chave)) { linha[chave] = txt(d[chave]); continue; }`, sem tirar a máscara. A `rx_central_validar` (sql/029:570) faz assim: `WHEN 'email' THEN v := lower(v); IF v !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN ... 'E-mail inválido.'` e `WHEN 'telefone', 'numero_reserva', 'telefone_urgencia' THEN ... v := dig;`. A página (`autoedicao.html`) usa o campo `email` com `"tipo": "text"`.
Prova:
```
simular 24 salvar {email:"contato-sem-arroba", telefone:"(41) 99999-0000", telefone_urgencia:"(41) 3333-0000"} → {"ok":true,"mensagem":"Salvo!"}
banco: contato-sem-arroba|(41) 99999-0000|(41) 3333-0000
SELECT rx_painel_dono('CLI-PNL') → {"motivo": "O e-mail do cadastro não é válido. Fale com a RXSync para corrigir."}
```

### C-06 a C-10
- C-06: "Avisar o cliente" `onError=continueRegularOutput`; o texto do "Notificar (no ar)" diz "Cadastro e FAQ ligados. A assistente já está respondendo." e não olha o resultado do e-mail.
- C-07: no 22, a ordem é Atualizar cadastro (`token_onboarding: ''`, `onboarding_status: 'Concluido'`) → … → "Enviar link de conexão" (`retryOnFail`, sem `onError`) → "Responder sucesso". O "Achar pelo token" do próximo envio responde: "Este link não vale mais…".
- C-08: o "Juntar indicadores" tem `const pesquisa = base.tem_fila ? { ... } : null;`, e o "Montar indicadores" tem `tem_fila: (c.recursos || {}).fila === true`.
- C-09: na sql/029, `ELSIF (SELECT count(*) FROM api_uso u WHERE u.chave_id = v_k.id AND u.resultado = 'ok' AND u.criado_em > now() - interval '1 minute') >= v_k.limite_minuto ...` vem antes do `INSERT INTO api_uso`, sem trava.
- C-10: o 24 tem `String(headers['x-forwarded-for'] || headers['x-real-ip'] || '').split(',')[0]`; o 29 tem `String(h['x-real-ip'] || String(h['x-forwarded-for'] || '').split(',')[0] || '')`; o 20 tem `(h['x-forwarded-for'] || h['x-real-ip'] || '').split(',').pop()`. A origem vem de `['api','assistente'].includes(body.origem) ? body.origem : (sessao ? 'sessao' : 'link')`.

## 3. Já conhecidos
- Link antigo `?t=` do painel (24, 12, 13, 23, 32 e `senha_pedir_link` do 29): #139. O 26 e o 13 dependem do token aceito pelo 24, e a #139 já diz que eles continuam.
- `versao_termos` vem do navegador e o link `termos/<versão>.html` não é conferido: ponto de atenção 1/2 do `clientes.md`.
- Cadastro contratado parado nunca é apagado: #73.
- Três listas de ações do painel (24 × `PAINEL` do 26) e regras de campo em dois lugares (24 × Central): #82. O C-05 traz uma divergência concreta.
- Execuções guardadas no 20, 21, 22 e 25: #98.
- Credencial "Evolution API" como senha do `/notificar` em todos os nós "Notificar": #146.
- Asaas sandbox no 24 e no 25: #66.
- Contatos de pacientes ficam no Chatwoot depois do `rx_clinica_apagar` (apagar a caixa não apaga o contato): `docs/lgpd/operadora.md` (O1) e `promessas.md` item 27.
- Gatilhos "De 5 em 5 minutos" (23) e "De hora em hora" (25) sem intervalo escrito: pontos de atenção do `clientes.md`. Confirmado: o 23 só tem `{"field":"minutes"}`.
- Exportação no fim do teste ou do contrato: #67.

## 4. Conferido e OK
- **29 / sql/042:** a lista fechada de ações; as chaves "_" tiradas de `dados`; os e-mails só para o endereço do banco; o código bcrypt com 5 erros, 10 min e uso único; os limites por IP e por pessoa; a sessão por SHA-256 (8 h, 2 h sem uso); a folga e a cópia do aparelho lembrado; a senha nova encerra sessões e lembranças e troca o token; `rx_painel_envio` cancela o código se o e-mail falhar. O 29 não guarda execuções.
- **24, origem do `cliente_id`:** vem sempre do "Achar pelo token" (sessão ou token conferido no banco). Conferi todas as consultas de `agenda_*` (inclusive editar com médico e tipo, importação, desfazer, perguntas, feriados, grade de médico, `funcoes_medico`), `rx_paciente_painel` (listar, ver, salvar, juntar, excluir, não contatar, importar, desfazer), `rx_paciente_juntar`, `rx_paciente_excluir`, `rx_agenda_importar` (médico e tipo só da clínica), `rx_agenda_importacao_desfazer`, `rx_importacao_desfazer`, o link de pagamento (equipe), a assinatura e o `conexao_pedir`. Todas filtram pela clínica da sessão. Nenhuma ação lê ou altera dado de outra clínica.
- **24, plano:** usa `recursos` (`rx_recursos`) em médicos, pré-consulta, pacientes, pesquisa, assistente do dono e relacionamento. Os `func_*` sem conferência no 24 (documentos, fila, reconhecer, tipo_visita) são barrados no consumo (o 10 confere `recursos`) e desligados pelo gatilho `rx_cadastro_plano_desce`. A troca de plano recusa o Enterprise ("plano personalizado").
- **26:** a chave vale só como Bearer `rx_` + 64 hex, por hash. Confere Enterprise e `ativo` (`rx_plano_enterprise`). O `cliente_id` vem sempre da chave (paciente, mensagem e token do painel). `configuracoes_salvar` aceita só a lista fechada; `configuracoes_ver` tira os campos protegidos; a API não manda link de pagamento (`ORIGEM_AGENDA !== 'api'`).
- **`rx_api_mensagem`:** idempotência pela `chave` em 24 h com trava; SAIR; limite diário com trava; paciente só da clínica; `mensagem_consultar` só da clínica.
- **27:** reserva com `FOR UPDATE SKIP LOCKED` e 5 min; HMAC calculado no banco; 7 tentativas e aviso; descarta o que é de clínica sem destino ou fora do Enterprise; o receptor de teste só aceita a clínica interna, com 5 min de prazo.
- **28:** só Enterprise ativa e conectada; 8h–20h; 30 por hora; `rx_reservar_envio` atômico; SAIR conferido duas vezes; mensagem presa vira erro, sem novo envio; o texto é apagado; o aviso de resultado chega.
- **20:** o `cliente_id` do corpo só vale com o mesmo e-mail; os campos sensíveis vêm do servidor; os preços vêm de `precos`; CPF, CNPJ e telefone só com dígitos; `rx_cadastro_novo` com trava.
- **21:** token de `rx_token_28`; pula a clínica interna.
- **22:** token de uso único e com prazo; grade validada; o token de conexão sai do banco.
- **23:** o go-live só para quem está "Em implantação" (não duplica nem religa suspenso); o estado do vigia fica em `estado_workflows`.
- **25:** prazos de 15 dias (teste encerrado) e 30 dias (abandono) conferidos com os Termos 4.12 e a Política seção 8; aviso antes de apagar; `Conferir exclusão` só marca "Dados apagados" se tudo deu certo.
- **`rx_clinica_apagar` (sql/047):** cobre agenda, pacientes, API, avisos, importações, Asaas da clínica e médicos. As tabelas `painel_*` saem pela `rx_painel_limpar` (03 e cada pedido de código). Fica de propósito: `pacientes_exclusoes` (DEC-105) e `aceites_documentos`.
- `errorWorkflow` é o 01 em todos os workflows de 20 a 29; os fusos conferidos (29, 27 e 28 com `America/Sao_Paulo`; os outros calculam o fuso no código).

---

## Anexo · Auditoria (só leitura): Financeiro, workflows 30, 31 e 32

Base: `rxsync-sistema` main 10ae9da e `rxsync` main. Banco de teste: `aud_financeiro_1`, copiado do `rx_modelo_cenarios` e apagado no fim. Os cenários do simulador estão em `/tmp/claude-0/-home-user/e8c86ac3-8e04-5246-9973-507fddf9180f/scratchpad/auditoria/tmp_financeiro/` (`c20_ciclo.json`, `c31_ciclo.json`, `c31_cancelar.json`, `c31_mesmo_cliente.json`, `c31_valor_falha.json`).

## 1. Tabela

| id | grav. | confiança | onde | problema | prova (curta) | correção sugerida | Issue/DEC |
|---|---|---|---|---|---|---|---|
| F-01 | P1 | confirmado | 20 "Montar linha" + 31 "Decidir" / "Atualizar valor no Asaas" (+ 30 "Achar link") | Quando a clínica refaz o aceite antes de pagar e troca o **ciclo** (mensal ↔ anual à vista), o cadastro muda o valor e o ciclo, mas a assinatura do Asaas continua com o ciclo antigo. O 31 manda só o valor novo: **R$ 2.990 por mês** numa assinatura MONTHLY (ou R$ 299 por ano numa YEARLY). | Simulado: depois do 2º aceite, o cadastro ficou `anual / avista / 2.990,00` com `asaas_valor=299`, `sub_1`. O 31 "Decidir" gerou `atualizar_valor` com `valor: 2990`. O corpo é só `{value, updatePendingPayments:true}`. | Enquanto `asaas_cobranca_em` estiver preenchido, o 20 não aceita mudar `_ciclo`/`_forma_pagamento`/`plano` (ou trata como "já avançou"). O 31 compara também o ciclo e, se for outro, só avisa e não atualiza. O "Achar link" deve montar o resumo pelo `asaas_valor`. | DEC-048 (o servidor decide o preço; não cobre este caso) |
| F-02 | P1 | confirmado | 31 "Cancelar assinatura no Asaas" (`onError: continueRegularOutput`) → "Marcar cancelado" → "Notificar (cancelado)" | Se o DELETE da assinatura falhar no Asaas, a clínica é marcada `Cancelado`, recebe o e-mail "não haverá novas cobranças" e o Telegram diz "Assinatura cancelada no Asaas". **Nunca tenta de novo**: no dia seguinte o status já é `Cancelado`. O Asaas continua cobrando todo mês. | Simulado com `falhar: ["Cancelar assinatura no Asaas"]`: a execução passa por "✗ FALHOU, seguiu → Desconectar WhatsApp → Marcar cancelado → E-mail de cancelamento → Notificar (cancelado)". O banco ficou `Cancelado/NAO/sub_2`. | Conferir o código da resposta (2xx ou 404 = ok). Se falhar, não marcar `Cancelado` (ou marcar e guardar um "falta cancelar no Asaas" que o 31 tenta de novo) e dizer no Telegram que falhou. | — |
| F-03 | P2 | confirmado | 31 "Decidir" (`porCliente[p.customer]`) | As cobranças vencidas são agrupadas pelo **cliente do Asaas**, que o 30 reaproveita pelo CPF/CNPJ ("Procurar cliente"). Duas linhas do cadastro com o mesmo documento (duas unidades, ou um teste antigo com cobrança vencida mais um contrato novo) dividem o atraso: a clínica que está em dia recebe o aviso e é **suspensa** pela dívida da outra, com o link da cobrança da outra. | Simulado: 1 cobrança vencida de `CLI-A` (`externalReference: CLI-A`, `cus_X`). O "Decidir" devolveu `avisar_suspensao` para CLI-A **e** para CLI-B, as duas com `link .../i/a1`. | Agrupar pela `externalReference` (`cliente_id` ou `taxa:cliente_id`), como o 30 já faz desde a auditoria #15, e usar o `customer` só como reserva quando a referência estiver vazia. | — (a #15 corrigiu só o 30) |
| F-04 | P3 | confirmado (leitura) | 30 "Webhook (Asaas)" (sem `responseMode`) | O aviso do Asaas recebe 200 na hora, antes de gravar. Se o banco falhar em "Marcar Pago" ou "Registrar pagamento" (depois do retry), o pagamento se perde: o Asaas não manda de novo e o `Pago` nunca chega, o que deixa o onboarding (21) e a religação (25) parados. O 01 avisa o erro, mas ninguém lembra de reprocessar. O 32 já faz do jeito certo (`responseNode` + 503). | `"httpMethod": "POST", "path": "asaas", "authentication": "headerAuth", "options": {}`, sem `responseMode`. | Usar `responseMode: responseNode` e responder 200 só depois de gravar (500/503 em caso de falha, para o Asaas mandar de novo). A lógica já aguenta aviso repetido. | — |
| F-05 | P3 | confirmado | 31 "Atualizar valor no Asaas" (sem `onError`) | Um erro do Asaas na atualização de valor de **uma** clínica para a execução diária inteira: as outras atualizações, o "Guardar valor atual", o resumo do dia e (pela ordem v1) a foto do Asaas da Central não rodam. | Simulado com `falhar`: "❌ Erro: o nó 'Atualizar valor no Asaas' falhou ... a execução para aqui". O resumo (saída 10) não rodou. | `onError: continueRegularOutput` + "Gravar novo valor" só com resposta 2xx + aviso de falha (como a fila da Central). | — |
| F-06 | P3 | provável | 31 "Cobranças vencidas" (`limit=100`) + "Decidir" | Com mais de 100 cobranças vencidas na conta (cobranças antigas de clínicas canceladas ficam OVERDUE para sempre: "Cobranças já vencidas continuam em aberto"), as clínicas fora da página contam como **sem atraso**. A suspensa é **reativada** sem pagar e o aviso de atraso é limpo. O resumo só mostra um alerta. | `if (!minhas.length) { if (suspenso && reativaSozinho) saida.push({... acao: 'reativar' }) ...` e `if (resp.hasMore) resumo.atrasados.push('⚠️ Há mais de 100 ...')`. | Paginar (`offset`) até `hasMore=false`, ou pedir por cliente (`customer=`). Com `hasMore`, não reativar nem limpar o aviso. | — |
| F-07 | P3 | provável | 32 "Montar links (cobrança)" × "Montar pedidos (rotina)"; `rx_pagamento_asaas_preparar` / `rx_pagamento_asaas_rotina` / `rx_pagamento_asaas_links` (sql/038) | Nada impede dois links **abertos** para a mesma consulta. O 10 (ou o 24) e a rotina de 15 min podem criar ao mesmo tempo (o "tem link?" lê antes e grava depois da chamada ao Asaas). O paciente pode receber o link A na conversa e o B no lembrete, e pagar os dois. O `rx_pagamento_asaas_confirmar` marca pago de novo sem avisar que a consulta já estava paga, e o estorno do B desmarca a consulta paga pelo A. | Os índices da tabela são só `(cliente_id, link_id)` único e `(cliente_id, agendamento_id)` não único. O `confirmar` faz `PERFORM rx_agenda_pago(...)` sem conferir `pago_em`. | Trava por consulta (`pg_advisory_xact_lock` ou índice único parcial `(cliente_id, agendamento_id) WHERE situacao='aberto'`, desativando no Asaas o link que sobrar). No `confirmar`, se a consulta já estiver paga por outro link, gravar `situacao='duplicado'` e avisar a clínica. No estorno, só desmarcar se não houver outro link pago. | DEC-092 |
| F-08 | P4 | confirmado (leitura) | 30 "Entender evento" | Aviso repetido (o mesmo evento 2×, ou CONFIRMED + RECEIVED com `DEBIT_CARD`, que só filtra `CREDIT_CARD`) não cobra duas vezes, mas o 2º cai em `mensalidade_paga`: Telegram "💰 Mensalidade recebida" falso e regrava `asaas_ultimo_pagamento`. Se os dois chegarem juntos, sai também e-mail "Pagamento confirmado" em dobro. | `if (ev === 'PAYMENT_RECEIVED' && p.billingType === 'CREDIT_CARD') return [];` e não há registro de `payment.id` já tratado. | Guardar o último `payment.id`+evento tratado (ou uma tabela pequena) e ignorar a repetição; filtrar também `DEBIT_CARD`. | — |

Contagem: P1: 2 · P2: 1 · P3: 4 · P4: 1.

## 2. Detalhes

### F-01: refazer o aceite troca o ciclo no cadastro, mas não no Asaas (P1)
Trecho, 20 "Montar linha" (grava `_ciclo`, `_forma_pagamento` e `valor_mensal` enquanto o status está nas etapas iniciais, inclusive depois de a cobrança ser criada):
```js
const ETAPAS_INICIAIS = ['', 'Lead sem aceite', 'Aceite registrado', 'Dados apagados'];
...
saida.valor_mensal = ciclo === 'mensal' ? PRECOS[pk].mensal : (formaPg === 'avista' ? PRECOS[pk].avista : PRECOS[pk].anual12);
```
O 30 não cria outra cobrança (o "Marcar início" exige `asaas_cobranca_em` vazio), e o status continua `Aceite registrado`. Trecho, 31 "Decidir":
```js
else if (valor !== valorAsaas) saida.push({ json: { ...base, acao: 'atualizar_valor', asaas_assinatura_id: assinatura, valor, valor_antigo: valorAsaas } });
```
"Atualizar valor no Asaas": `JSON.stringify({ value: $json.valor, updatePendingPayments: true })`, sem `cycle`.

Caminho: aceite mensal → `/cobrar-agora` → assinatura MONTHLY de 299. A clínica recarrega o `contratar.html` (nada impede) e aceita de novo com o mesmo e-mail, agora anual à vista. Resultado: cadastro com 2.990,00, `/link-pagamento` devolve o link antigo de R$ 299 com o resumo "anual à vista: R$ 2.990,00". Às 8h10 o 31 muda a assinatura MONTHLY para 2.990, inclusive a cobrança em aberto (`updatePendingPayments`). O primeiro pagamento confere com o `asaas_valor` novo (2990), vira `Pago` e a clínica passa a pagar 2.990 por mês. No sentido contrário (anual à vista → mensal), a RXSync passa a receber 299 por ano.

Prova:
```
$ PGDATABASE=aud_financeiro_1 node scripts/simular_workflow.mjs "n8n/20 - Clientes - Cadastro.json" --cenario=.../c20_ciclo.json
Caminho: Webhook → Preparar → Ler cadastros → Montar linha → Já avançou? [saída 1] → É novo? [saída 1] → Só o que veio preenchido → Atualizar cadastro → ...
$ psql ... "select status, plano, _ciclo, _forma_pagamento, valor_mensal, valor_setup, asaas_valor, asaas_assinatura_id ..."
Aceite registrado|Essencial|anual|avista|2.990,00|0|299|sub_1
$ node scripts/simular_workflow.mjs "n8n/31 - ...json" --cenario=.../c31_ciclo.json
Saída de "Decidir": [{"cliente_id":"CLI-CIC",...,"acao":"atualizar_valor","asaas_assinatura_id":"sub_1","valor":2990,"valor_antigo":299}, ...]
```
Observação: a Central (sql/029 `plano_trocar`) e o 24 mantêm o ciclo, então só o 20 abre esse caminho. Mas o 31 não tem nenhuma defesa contra ciclo diferente.

### F-02: cancelamento marcado mesmo quando o Asaas não cancelou (P1)
Nó "Cancelar assinatura no Asaas": `{'onError': 'continueRegularOutput'}`, `DELETE {{api}}/subscriptions/{{ asaas_assinatura_id || 'sem-assinatura' }}`. Ligações: `Cancelar assinatura no Asaas → Desconectar WhatsApp → Marcar cancelado → E-mail de cancelamento → Enviar cancelamento → Notificar (cancelado)`. Nenhum nó lê a resposta do DELETE. O texto do Telegram é fixo: "Assinatura cancelada no Asaas e assistente desligada." O e-mail diz: "não haverá novas cobranças". No dia seguinte, o "Decidir" põe o `Cancelado` no primeiro ramo (só o "apagar_dados"), e o DELETE nunca é refeito. Depois de 15 dias, os dados da clínica são apagados e a assinatura continua viva no Asaas.
```
Caminho: Decidir → O que fazer? ×2 [saída 6,10] → Cancelar assinatura no Asaas ✗ FALHOU, seguiu → ... → Desconectar WhatsApp (simulado) → Marcar cancelado → E-mail de cancelamento → Enviar cancelamento (simulado) → Notificar (cancelado) (simulado)
Banco: Cancelado|NAO|sub_2
```
Ligado a isso: a taxa avulsa em aberto (`asaas_taxa_id`) também não é cancelada no fim do contrato. Hoje é aceito ("Cobranças já vencidas continuam em aberto"), mas uma taxa que ainda vai vencer continua sendo cobrada.

### F-03: atraso de uma clínica atribuído a outra com o mesmo CPF/CNPJ (P2)
31 "Decidir":
```js
for (const p of vencidas) (porCliente[p.customer] = porCliente[p.customer] || []).push(p);
...
const minhas = (porCliente[norm(l.asaas_cliente_id)] || []).slice()...
```
O 30 "Entender evento" já trata o `asaas_cliente_id` como compartilhado ("o asaas_cliente_id é só reserva, pois é compartilhado entre linhas com o mesmo CNPJ/CPF ... Auditoria #15"). O 31 não trata. Saída do cenário `c31_mesmo_cliente.json`: `CLI-A ... "acao":"avisar_suspensao"` e `CLI-B ... "acao":"avisar_suspensao"`, os dois com `"link":"https://sandbox.asaas.com/i/a1"`. O resumo lista as duas como atrasadas e soma a receita das duas. Cinco dias depois, a B é suspensa (`ativo=NAO`). O mesmo agrupamento faz a reativação errada no sentido contrário: a A só volta quando a B também não tem nada vencido.

### F-04: aviso de pagamento do Asaas respondido antes de gravar (P3)
`Webhook (Asaas)` sem `responseMode` (o padrão do n8n responde ao receber). O "Marcar Pago" tem `retryOnFail`, mas, se mesmo assim falhar, a execução para e o aviso não volta. Compare com o 32 "Responder ao Asaas": `responseCode: ... status === 200 ? 200 : 503`.

### F-05: uma falha na troca de valor para o 31 inteiro (P3)
"Atualizar valor no Asaas" não tem `onError` (os outros nós HTTP do ramo têm). Simulado:
```
Caminho: Ler cadastros → Config → ... → Decidir → ... → O que fazer? ×2 [saída 8,10] → Resumir foto
❌ Erro: o nó "Atualizar valor no Asaas" falhou ... a execução para aqui
```
O resumo do dia (saída 10) não sai. O 01 avisa o erro, mas a troca de valor das outras clínicas fica para o dia seguinte (e falha de novo se o erro for permanente, como uma assinatura apagada no Asaas).

### F-06: só as 100 primeiras cobranças vencidas (P3)
`url: {{api}}/payments?status=OVERDUE&limit=100`, sem paginação. Trechos em F-01/tabela. Hoje o volume é pequeno, mas as cobranças vencidas de clínicas canceladas nunca saem de OVERDUE, então o número só cresce. Quando passar de 100, a regra `!minhas.length → reativar / limpar_aviso` religa sem pagamento as suspensas que ficaram fora da página.

### F-07: dois links abertos para a mesma consulta (P3)
`rx_pagamento_asaas_preparar` e `rx_pagamento_asaas_rotina` decidem "sem link" por `rx_pagamento_dados` (lê `pagamentos_consulta ... situacao = 'aberto'`). O link só é gravado depois da chamada ao Asaas, em "Falar com o Asaas", e `rx_pagamento_asaas_links` faz `ON CONFLICT (cliente_id, link_id) DO NOTHING` (o conflito é só no código do link). Índices conferidos no banco-modelo:
```
CREATE UNIQUE INDEX pagamentos_consulta_link ON public.pagamentos_consulta USING btree (cliente_id, link_id)
CREATE INDEX pagamentos_consulta_agendamento ON public.pagamentos_consulta USING btree (cliente_id, agendamento_id)
```
`rx_pagamento_asaas_confirmar`: `UPDATE pagamentos_consulta SET situacao = 'pago' ...; PERFORM rx_agenda_pago(p_cliente, pc.agendamento_id, true, 'asaas');`. Não confere se a consulta já foi paga por outro link. No estorno: `IF v_pago THEN PERFORM rx_agenda_pago(..., false, 'asaas')`, o que desmarca mesmo com o outro link pago. Não provei a corrida no simulador (são duas execuções ao mesmo tempo). A janela é de segundos a cada 15 minutos, só com `pagamento_no_lembrete` ligado e consulta nas próximas 75 h. Diferente do ponto de atenção 5 do mapa (valor mudado), que é conhecido.

### F-08: aviso repetido do Asaas no 30 (P4)
Ver tabela. Não move dinheiro e não marca nada errado no cadastro: o `Pago` já está gravado, e o 2º aviso cai em "mensalidade" (`INICIAIS` não inclui `Pago`).

## 3. Já conhecidos
- #66: Asaas da RXSync no sandbox (6 endereços, credencial "Asaas Sandbox").
- #94: chave das clínicas (`chave_integracao`) no mesmo banco que as chaves do Asaas cifradas (32, sql/038).
- #73: contratado que não chega ao go-live nunca é apagado. Nada de novo além do que a Issue já diz: a assinatura continua no Asaas.
- #139, item 2: a reserva do link pela equipe (`rx_pagamento_equipe`, sql/044) só é solta pelo `rx_pagamento_equipe_marcar(..., false)`. Se o envio parar antes do WhatsApp, a reserva segura a consulta por 2 minutos (`pagamento_link_reservado_em < now() - interval '2 minutes'`). Confirmado na leitura, sem nada novo.
- #98: 30 e 31 guardam as execuções que dão certo (o 31 lê `SELECT * FROM cadastro` inteiro, com CPF/CNPJ e tokens).
- #67: o e-mail de cancelamento do 31 promete cópia do histórico (cláusula 19.2) sem exportação.
- #82: regras de assinantes repetidas na tela Dinheiro × resumo do 31.
- #71: `/cobrar-agora` resolvido (cabeçalho + `rx_cobrar_agora_pode`, sql/047). Conferido e OK.
- Mapa financeiro, pontos 1 a 5 (sandbox, NFS-e desligada, `PAYMENT_RECEIVED_IN_CASH`, foto de 20 cobranças, aviso que fica no Asaas da clínica, link com o valor do momento).
- Central, ponto 13: "desfazer" não desfaz o Asaas.

## 4. Conferido e OK
- 30 "Marcar início": UPDATE atômico com `asaas_cobranca_em`/`asaas_taxa_em` vazio. Dois cliques, `/cobrar-agora` com o relógio ao mesmo tempo, ou o 24 com o relógio, não criam duas assinaturas. O relógio espera 10 min depois do aceite ou do pedido do painel. O teste com a taxa junto marca `asaas_taxa_em`, e a taxa do contrato não volta depois da conversão (25).
- 30 Webhook (Asaas): `headerAuth` com a credencial "Asaas webhook" (token conferido). A clínica é achada primeiro pela `externalReference`. O valor do 1º pagamento é conferido com `originalValue`/`asaas_valor`, com tolerância de 1%. `CREDIT_CARD` RECEIVED é ignorado. A suspensão pela equipe não é religada.
- 30 "Quem cobrar": preço do `cadastro` (gravado pelo 20 a partir de `rx_precos`/tabela `precos`). Nada vem do navegador. A taxa só no mensal, 7 dias depois do go-live, fora do arrependimento e de cancelado/suspenso. `valorBR` lê "2.990,00", "269,10" e "299". O anual à vista vira YEARLY e o anual em 12x vira MONTHLY 269,10. Data do aceite nos dois formatos (+3h fixo, sem horário de verão).
- `precos` (sql/046) = `rxsync/scripts/precos_oficiais.json` = `contratar.html` (299/269,10/2.990,00; 599/539,10/5.990,00; 999). `rx_preco_oficial` mantém o ciclo e a forma na troca pela Central.
- 30 `/link-pagamento`: exige `cliente_id` + e-mail + cabeçalho e devolve só o link e o resumo.
- 31 suspensão: aviso com 5 dias de antecedência a partir de 5 dias de atraso; suspensão com atraso ≥ 10 e aviso ≥ 5 dias (cláusula 11.7 dos Termos v5); só `contratado`, `Ativo`, `ativo=SIM`; `hoje` no fuso de São Paulo. O go-live não é mexido. Quem ainda não está no ar só gera alerta. Os textos dos avisos (e-mail e Telegram) não têm dado de paciente, só nome da clínica, `cliente_id`, valor e link da cobrança da própria clínica.
- 31 fila da Central (`rx_asaas_pedidos_pegar` com `FOR UPDATE SKIP LOCKED`, `rx_asaas_pedido_resultado` só aplica com `status='enviando'`): sem efeito em dobro. A lista de caminhos do "Montar pedido (Asaas)" é fechada por expressão regular.
- 32: a clínica vem do token/sessão (`rx_painel_token`) e nunca do navegador. A chave nunca volta ao navegador. A lista fechada de endereços está em "Falar com o Asaas". O valor e o modo são relidos no banco (`rx_pagamento_asaas_preparar`). O aviso é conferido por `?c=` + sha256 do token: link de outra clínica = 200 sem gravar; token errado = 401. O pagamento é relido no Asaas e o `paymentLink` precisa bater com o `pc.link_id`. Valor menor = `valor_diferente`. Aviso repetido é inofensivo (`rx_agenda_pago` usa `COALESCE(pago_em, now())`). `settings` sem execuções guardadas e com `timezone`. `callerIds` = 10 e 24. O `queryReplacement` em lista (sem quebra por vírgula) foi conferido em todos os nós Postgres dos três workflows.
- `errorWorkflow` = 01 nos três.
- Não confirmado: o cron "10 8 * * *" do 31 (e o relógio do 30) seguem o fuso padrão do servidor, porque 30 e 31 não têm `settings.timezone`. O fuso do servidor não está no repositório, por isso não entrou como achado.

---

## Anexo · Auditoria: Site (workflows 40, 41 e 42, SQL e páginas)

Base: `rxsync-sistema` main 10ae9da; `rxsync` main. Só leitura. Banco de teste: `aud_site_1` (cópia de `rx_modelo_cenarios`, apagada no fim).
Lidos antes: CLAUDE.md dos dois repositórios, `docs/decisoes.md` (DEC-009, 042, 050, 051, 053, 055, 061), `docs/mapa/site.md`, `docs/mapa/README.md`, `docs/mapa/banco.md`, `docs/mapa/sistema.md`, `docs/lgpd/controladora.md` (C3, C4, C11), `docs/lgpd/promessas.md`, Issues abertas (#71, #98, #99, #106, #146, #148), `privacidade.html` (v14).

## 1. Tabela

| id | grav. | confiança | onde | problema | prova (curta) | correção sugerida | Issue/DEC |
|---|---|---|---|---|---|---|---|
| W-01 | P2 | confirmado (o caminho); provável (forçar a resposta vazia de propósito) | 40, nós **Ler resposta** → **Resposta ok?** → **Devolver mensagem** | Resposta da OpenAI que chega (e é cobrada) mas com o texto vazio devolve a mensagem gasta. O limite de 5 mensagens não limita as chamadas à OpenAI, e a chave é a mesma do 10 (pacientes), do 13, do 52 e do 53. | Simulador: 3 chamadas com `{"resposta":""}` simulado; depois de cada uma, `n_msgs=0` e o histórico continua vazio | Devolver a mensagem só quando a OpenAI falhou (sem `choices` ou status diferente de 200). Resposta vazia com status 200 gasta a mensagem. Pôr um teto de chamadas por teste (ex.: coluna `n_chamadas` ≤ 8). Chave (ou projeto) da OpenAI separada para o site, com limite de gasto. | DEC-042 (só fala de testes, não de chamadas) |
| W-02 | P3 | confirmado (leitura) | 40, **Montar início** / **Notificar (teste começou)** e **Montar retorno** / **Notificar (teste terminou)** | O WhatsApp, o link `wa.me`, a clínica, os profissionais e a conversa inteira vão para o Telegram de Vendas, onde não se apagam. A Política (seção 8) promete apagar o teste em 90 dias. É o mesmo caso que a DEC-061 corrigiu no pedido de demonstração. | Trechos na seção 2 | Usar o molde da DEC-061: aviso sem dados ("Mini teste começou/terminou, veja na Central") e os dados só em `mini_teste`. Ou registrar a exceção e o prazo do Telegram na Política. Corrigir também a linha 24 de `promessas.md` e o C4 de `controladora.md`. | DEC-061 (molde), #98 (execuções do 02) |
| W-03 | P3 | confirmado (simulador e banco) | 42 (**Ler lote de eventos**, **Ler pedido de salvar**) e `sql/025` (`demo_gravar_eventos`, `demo_salvar`, `demo_ler`) | Qualquer um grava no datalog: a conferência de `origin` é só um cabeçalho, que qualquer programa manda. Os limites deixam o banco de produção crescer sem fim, e com isso o datalog fica ilegível ou perde os eventos de verdade: `demo_ler` devolve NULL passados ~256 MB de escopos; só os 50 mil eventos mais novos aparecem; quem enche o teto de 100 mil eventos por dia faz o site descartar os eventos do antigo cliente Enterprise; `demo_dispositivos` não tem limite. | Simulador: `origin` forjado → `{"ok":true,"gravados":1}`. Banco: 2.800 escopos (264 MB) → `demo_ler(...) IS NULL = t`, com o erro `total size of jsonb array elements exceeds the maximum of 268435455 bytes`. Lote `eventos:[1]` → `gravados:0`, e o aparelho é criado assim mesmo. | Limite por IP ou aparelho, além do teto geral; `demo_dispositivos` só com evento gravado; `demo_ler` com teto também nos escopos e respostas (os N últimos); no site, tratar `ok:false` como falha e tentar de novo; limpeza ou prazo (#99). Corrigir o texto da DEC-050 e da nota do 42 ("Aceita só a origem..."). | #99 (prazo); DEC-050 |
| W-04 | P3 | confirmado (simulador) | 41, **Notificar (pedido de demonstração)** antes de **Gravar pedido (central)** | O formulário manda o aviso ao Telegram antes de conferir o limite de 30 por hora. Cada pedido acima do limite gera 2 mensagens em Vendas (o aviso e o "não foi guardado"), sem teto. O cabeçalho `x-rxsync-origem` é público. Quem abusar enterra os pedidos de verdade e esbarra no limite de envio do Telegram. | Com 30 pedidos na última hora: o caminho passa por `Notificar (pedido de demonstração) (simulado)`, depois `Gravou? [saída 1]` → `Notificar (pedido não gravado) (simulado)`, e a resposta é `{"ok":true}`; a tabela continua com 30 | Avisar "não guardado" no máximo 1 vez por hora ou por dia (`avisos_internos_dia`, como o teto do 40). Acima do limite, não mandar o primeiro aviso. Limite por IP. | DEC-061 (a ordem Telegram→banco é decisão; falta o teto) |
| W-05 | P3 | confirmado (simulador) | 41, **Filtrar e Extrair ID** → **Buscar E-mail Completo** (sem "continuar se falhar") | Novo na #71: o `email_id` não é conferido. (a) Com um id inventado, o Resend devolve erro e a execução para. A cada chamada saem um alerta do 01 no Telegram e uma linha em `central_falhas`, e a execução com erro fica guardada; o 01 não tem limite de alertas. (b) Um id como `../../emails/<id>` monta outro endereço da API do Resend, lido com a chave da RXSync. O resultado vai só para o Telegram de Suporte, não para quem chamou. | `data.email_id = "../../emails/qualquer"` e `to: contato@` passam o filtro; a execução para no **Buscar E-mail Completo** | Aceitar só `email_id` no formato UUID; no **Buscar**, "continuar se falhar" e sair em silêncio; assinatura svix (#71). | #71 |
| W-06 | P4 | confirmado (banco) | 40, **Criar teste** | Os limites (3 por WhatsApp, 8 por IP, 300 por dia) contam e gravam sem trava: dois pedidos ao mesmo tempo passam os dois. | WhatsApp com 2 testes e dois `Criar teste` ao mesmo tempo: os dois devolvem `id` (`por_telefone=2`) e ficam 4 testes | `pg_advisory_xact_lock(hashtext($1))` no começo, ou aceitar e registrar ("limite aproximado") | DEC-042 |
| W-07 | P4 | confirmado (leitura) | 40/41/42 e textos: DEC-050, nota do 42, `site.md` ("Precisa do cabeçalho", "Recusado sem o cabeçalho") | O cabeçalho `x-rxsync-origem: rxsync-site-2026` e o `Origin` estão no código público do site e não provam nada. Só barram robôs simples; o `allowedOrigins` do webhook só muda a resposta para o navegador. Nos textos parecem proteção. | `index.html:1666`, `1790` (cabeçalho fixo); `comum.js:79` | Dizer nos textos que é só filtro, e que a proteção real são os limites no banco (DEC-042) e a chave no `/demo-log-ver` | DEC-042, DEC-050 |
| W-08 | P4 | confirmado (leitura) | `rxsync/index.html:912`, `:1627`, `:1782` | Os comentários públicos citam nomes velhos: "11 - Mini teste do site" (hoje é o 40) e "Email e formulário no Telegram" (hoje é o 41). | Trechos na seção 2 | Trocar por "workflow 40" e "workflow 41", ou tirar o comentário (o arquivo é público) | — |

## 2. Detalhes

### W-01: o limite de 5 mensagens não limita as chamadas à OpenAI
`n8n/40 - Site - Mini teste.json`, nó **Ler resposta**:
```js
const bruto = api.choices && api.choices[0] && api.choices[0].message && api.choices[0].message.content;
if (!bruto) return [{ json: { ok: false, sessao_id: s.id, resposta: { ok: false, mensagem: 'A assistente demorou para responder. Tente mandar de novo.' } } }];
...
let texto = String(o.resposta || '').replace(/\*\*/g, '').trim().slice(0, 1200);
if (!texto) return [{ json: { ok: false, sessao_id: s.id, resposta: { ok: false, mensagem: 'A assistente demorou para responder. Tente mandar de novo.' } } }];
```
O ramo falso vai para o **Devolver mensagem**: `UPDATE mini_teste SET n_msgs = GREATEST(n_msgs - 1, 0) ...`.
Caminho: o **Reservar mensagem** só exige 2 s entre as mensagens. A chamada à OpenAI (com `neverError: true`) volta com status 200, que é cobrado, mas com `content` vazio ou `{"resposta":""}`. Isso acontece em dois casos:
- naturalmente, quando o raciocínio gasta os `max_completion_tokens: 900` (`finish_reason: length`);
- de propósito, com um pedido como "responda exatamente {"resposta":""}".

A mensagem volta, e dá para repetir enquanto o teste estiver aberto (6 horas), com 8 testes por IP. Cada chamada leva de ~3,9 mil letras (1 profissional, medido) a ~8 mil (3 profissionais, com a lista LIVRES) mais o histórico, e até 900 tokens de saída.
A credencial `OpenAI account` (id `k67qvlMn7T67gGpV`) é a mesma nos workflows 10, 13, 40, 52 e 53. Se o abuso esgotar o limite de chamadas ou de gasto da conta, a assistente dos pacientes (10) para.
Prova (simulador, com a resposta da OpenAI simulada):
```
$ node scripts/simular_workflow.mjs "n8n/40 - Site - Mini teste.json" --cenario=tmp_site/40_vazia.json   (3 vezes)
Caminho: ... OpenAI (mini teste) (simulado) → Ler resposta → Resposta ok? [saída 1] → Devolver mensagem → Responder falha da IA
n_msgs=0 historico=0     (nas 3 vezes)
```

### W-02: dados do mini teste no Telegram, sem prazo
**Montar início**:
```js
const telegram = `🧪 Mini teste começou no site\n\n` + `Clínica: ${d.clinica}\nEspecialidade: ${d.rotulo}\nQuem atende: ${d.profissionais.join(', ')}\n` + `WhatsApp: ${foneFmt}\nhttps://wa.me/${f}\n\nOrigem: ${origem}` ...
```
**Montar retorno** (5ª mensagem): `WhatsApp: https://wa.me/${f}` + `Conversa:\n${conversa}` (até 2.800 letras do que o visitante e a IA escreveram).
A Política v14, seção 8, diz: "Teste ao vivo do site: Até 90 dias do teste. Depois, apagamos automaticamente". A seção 6 diz que o Telegram recebe esses dados, mas nenhum prazo vale para eles. Pelo mesmo motivo ("no Telegram ... não há como apagar no prazo"), a DEC-061 tirou os dados do aviso do pedido de demonstração. O mini teste ficou de fora. `docs/lgpd/promessas.md`, linha 24, só fala da tabela.

### W-03: datalog aberto a gravações de qualquer um, que podem quebrar a leitura
**Ler lote de eventos**: `if (h.origin !== 'https://rxsync.com.br') return recusa('origem');`. O cabeçalho é forjável.
```
$ node scripts/simular_workflow.mjs "n8n/42 - Site - Datalog da demo.json" '{"usuario":"cliente","aparelho":"curl-1",...}' --cabecalho='origin:https://rxsync.com.br'
Resposta: {"ok":true,"gravados":1}
```
`sql/025`, `demo_ler`: todos os escopos e respostas entram num jsonb só. `demo_salvar` aceita 500 envios de 100 mil letras por dia (~50 MB por dia).
```
INSERT INTO demo_escopo ... 2.800 linhas (264 MB de texto)
SELECT demo_ler(chave) IS NULL  →  t
-- sem o EXCEPTION: ERROR: total size of jsonb array elements exceeds the maximum of 268435455 bytes
(com 2.400 linhas: f)
```
Na página (`datalog.js`), quando `!j.ok`, aparece "Chave não aceita" e a chave guardada é apagada (`gravarChave('')`).
Ainda na `demo_ler`: `SELECT * FROM demo_eventos ORDER BY quando DESC, id DESC LIMIT 50000`. Lixo novo empurra os eventos de verdade para fora da página.
Em `demo_gravar_eventos`, quando há 100 mil eventos no dia, a resposta é `ok:false`, com status 200. No site, `comum.js:94` só confere `r.ok`, o status HTTP: `.then(function (r) { if (!r.ok) throw new Error(); })`, e com isso o lote é descartado.
`demo_dispositivos`: o `INSERT ... ON CONFLICT` roda mesmo com `v_gravados = 0`. Prova: 3 lotes com `eventos:[1]` → `gravados:0` nos 3, e 3 aparelhos criados.
Eventos com `usuario:'cliente'` também são aceitos de qualquer origem: prova com `pergunta inventada` gravada. Isso suja a leitura de quem é quem, mas as senhas já são públicas (#106).

### W-04: o formulário não tem teto de avisos
Ligações: `Pedido válido?` → `Notificar (pedido de demonstração)` → `Gravar pedido (central)` → `Gravou?` → (não) `Notificar (pedido não gravado)` → `Responder formulário`. O limite (`rx_central_pedido_gravar`, `sql/027:1012`) só existe no banco, depois do primeiro aviso.
```
psql: insert 30 pedidos; simular 41_grava_pedido --seguir
Caminho: ... Notificar (pedido de demonstração) (simulado) → Gravar pedido (central) → Gravou? [saída 1] → Notificar (pedido não gravado) (simulado) → Responder formulário
Resposta: {"ok":true}     pedidos_demonstracao: 30
```

### W-05: `/email-recebido` aceita qualquer `email_id`
**Filtrar e Extrair ID**: `if (!bateu || !dados.email_id) return []; return [{ json: { email_id: dados.email_id } }];`
**Buscar E-mail Completo**: `"url": "=https://api.resend.com/emails/receiving/{{ $json.email_id }}"`. O nó não tem `onError`; o 41 tem `errorWorkflow` = 01, e o 01 (Telegram, depois `rx_central_falha_gravar`) não tem limite de alertas.
```
$ simular 41 '{"data":{"to":["contato@rxsync.com.br"],"email_id":"../../emails/qualquer"}}' --falhar="Buscar E-mail Completo"
Caminho: Webhook → Filtrar e Extrair ID
❌ o nó "Buscar E-mail Completo" falhou ... a execução para aqui
```

### W-06: limites do mini teste sem trava
Com o WhatsApp `5548911112222` já com 2 testes, rodei a consulta do **Criar teste** em duas sessões: a primeira numa transação ainda aberta (pg_sleep 3), a segunda ao mesmo tempo. As duas devolveram id (`...|2|0|3|f`), e depois `count(*) = 4`, acima do limite de 3.

### W-08: comentários velhos no site público
`index.html:912`: `Backend: workflow n8n "11 - Mini teste do site" (/webhook/mini-teste-iniciar ...)`; `:1782`: o mesmo; `:1627`: `vai para o n8n (workflow "Email e formulário no Telegram")`.

## 3. Já conhecidos
- #71: `/email-recebido` sem assinatura do Resend. O que é novo está no W-05.
- #98: as execuções com erro do 40, 41 e 42 guardam dados (o 40 guarda a conversa, o 42 o IP); o 02 guarda os dados do mini teste.
- #99: datalog sem aviso e sem prazo, `demo_*` no banco de produção. O que é novo (crescimento por abuso e a quebra da leitura) está no W-03.
- #106: senhas e preços da demo no site público.
- #109 / DEC-042: sem CAPTCHA no mini teste.
- #146: os nós `Notificar` do 40 e do 41 usam a credencial "Evolution API".
- #148: numeração quebrada dos "Pontos de atenção" de `site.md`.
- `sistema.md`, ponto 3, e `promessas.md`, linha 24: a limpeza de 90 dias do mini teste depende de chegarem testes novos.
- `banco.md`: `avisos_internos_dia` sem limpeza (pequena, sem dado pessoal).
- `controladora.md` C3: e-mail recebido → Telegram de Suporte com o corpo, sem prazo (DEC-055 cita).

## 4. Conferido e OK
- 40: todos os `queryReplacement` em lista (vírgula no nome da clínica não quebra); `$1..$8` batem com `params`; a limpeza de 90 dias (CTE com DELETE) roda mesmo sem ser lida; o aviso do teto sai 1 vez por dia (`ON CONFLICT`); IP pelo último valor do `x-forwarded-for`; os horários usam `America/Sao_Paulo` explícito no Code; os 6 IF com booleano fazem o certo; a resposta ao site não leva telefone nem IP; o `ip_hash` é `md5(ip||':rxsync')`, que a Política descreve certo ("código derivado do IP"), mas dá para recuperar o IP (IPv4), então não é anonimização; `Salvar conversa` e `Montar retorno` estão certos; 5 mensagens e 6 horas valem no banco; a trava de 2 s barra mensagens ao mesmo tempo.
- 41: a resposta do formulário é só `{ok:true}` ou a mensagem de recusa, sem dados; o Telegram leva só o aviso (DEC-061); `rx_central_pedido_gravar` guarda o telefone só com dígitos; os 180 dias são apagados por `rx_central_limpar` (versão mais nova: `sql/048`), chamada pelo 03 (Política v9+, seção 8); `saveDataSuccessExecution: none`. Pedido repetido vira duas linhas, sem trava (o site desliga o botão; impacto pequeno).
- 42: `/demo-log-ver` só com a chave `demo_` + 64 caracteres sorteada no banco (`gen_random_uuid`), que não aparece em nenhum arquivo; as três funções nunca dão erro; `datalog.js` escapa tudo o que vem do banco (`AG.esc` escapa `& < > " '`), sem XSS mesmo com dado forjado; sem chave certa, a resposta é só `{ok:false}`.
- Site: o `index.html` manda os campos esperados, com o campo-isca (`empresa_site`) conferido nos dois lados; aviso de privacidade com link nos dois formulários; o `CNAME` é `rxsync.com.br`, o que bate com o `allowedOrigins` do 42.
- `settings.errorWorkflow` = 01 nos três workflows.

---

## Anexo · Auditoria (só leitura) · Área 6 · Marketing: prospecção ativa (workflows 50 a 54)

Base: `rxsync-sistema` main 10ae9da; funções na versão do banco-modelo (`rx_modelo_cenarios`, conferido com
`pg_get_functiondef`); Política v14 seção 3.1 e seção 8 (prazos); mapa `docs/mapa/marketing.md`; DEC-071 a DEC-098.
Testes num banco próprio (`aud_marketing_*`, cópia do modelo + `04_central_dados.sql`, `04_clientes_dados.sql`,
`54_prospeccao_dados.sql`, `50_motor_dados.sql`), apagados no fim.

## 1. Tabela

| id | grav. | confiança | onde | problema | prova (curta) | correção sugerida | Issue/DEC |
|---|---|---|---|---|---|---|---|
| M-01 | P2 | confirmado | `rx_prosp_ia_resultado` (sql/041), 52 "Gravar resposta da IA" | Se o contato manda SAIR (ou o Jean assume a conversa) enquanto a OpenAI responde, a resposta da IA sai assim mesmo, depois da confirmação do SAIR. | Teste: preparar → SAIR → resultado = `envio` com o texto da IA; mensagem 6 `ia pendente` depois da 5 `sistema` | No começo da `rx_prosp_ia_resultado`, sem marca SAIR: se `situacao NOT IN ('respondeu','positivo') OR assumido_em IS NOT NULL`, não reservar envio (só gravar o consumo) | DEC-073 |
| M-02 | P2 | confirmado | `rx_prosp_recebida` e `rx_prosp_quer_sair` (sql/032/034) | "Pedir para não receber mais, com qualquer palavra" (Política 3.1) só é atendido pelas 6 palavras fixas ou pela IA. Com a IA desligada (o disparo liga sem ela), com o lead em `com_voce`/`recusou`/assumido ou no limite da IA, "Não me mande mais mensagens" só é gravado: sem "não contatar" e sem aviso. Depois da limpeza do lead (180 dias), o número volta a poder ser abordado (a trava de outra campanha é de 60 dias). | Teste com `prosp_ia`=NAO: `{"ok":true,"gravada":"lead"}`, `nao_contatar` 0, `prosp_avisos` 0 | Ampliar as expressões de saída (me tira da lista, não me mande, não envie mais, remove meu número, para de…) e, em qualquer situação sem IA, avisar o Jean de TODA mensagem nova (não só da primeira); ou exigir `prosp_ia` para ligar o disparo | DEC-073, DEC-083 |
| M-03 | P3 | confirmado | `rx_prosp_recebida` | SAIR depois que o lead foi apagado pelo prazo (90 dias sem resposta) é ignorado ("desconhecido"); o número continua abordável. A Política promete "SAIR a qualquer momento". | Teste: lead apagado, `prosp_abordados` com o resumo; SAIR → `ignorado: desconhecido`, `nao_contatar` 0 | Para conversa individual desconhecida com palavra de saída cujo resumo está em `prosp_abordados`, gravar o "não contatar" (sem guardar a mensagem) | DEC-073 |
| M-04 | P3 | confirmado | `rx_prosp_quer_sair` + lista fixa `rx_prosp_travas` | "não quero" e "pare" valem em qualquer lugar da frase: "Não quero perder mais pacientes, como funciona o teste?" vira SAIR permanente, com a confirmação "Pronto, não vou mais escrever". Lead interessado perdido para sempre. | Teste: lead `saiu`, `nao_contatar` 1, envio "Pronto, não vou mais escrever…" | Palavras de uma só (SAIR, PARE) só como mensagem curta/inteira; "não quero" só com "mensagem/receber/contato" por perto ou deixar para a IA | DEC-073 (lista fixa; o problema é a comparação por trecho) |
| M-05 | P3 | confirmado | `rx_prosp_classificar_pendentes` (sql/032), 53 "Classificar com a IA" | A conversa vai à OpenAI só com `replace(texto, nome)` exato: telefone digitado, e-mail, o link com `?ref=PX-…` (código do contato) e o nome em outra grafia passam. O mapa e o Leia-me do 53 dizem "SEM telefone, nome ou código". A `rx_prosp_texto_sem_dados` (sql/043) já faz essa limpeza e não é usada aqui. | Pedido montado: `…contratar.html?ref=PX-EEEEE` / `CLÍNICA INVENTADA` / `(41) 98888-7777 ou contato@exemplo.com.br` | Usar `rx_prosp_texto_sem_dados(m.texto, l.nome)` na montagem | DEC-076 |
| M-06 | P3 | confirmado | `rx_prosp_recebida` (UPDATE `apagar_em = GREATEST(…, hoje + 180)`) | Toda mensagem recebida estende o prazo para 180 dias, inclusive de quem já saiu (30 dias, `rx_prosp_sair`) ou cadastrou (30 dias, `rx_prosp_marcar_clientes`). Política seção 8: "pediu para sair: até 30 dias do pedido". | Teste: SAIR → `apagar_em` 2026-11-18; "ok, obrigado" → 2027-04-17 | Estender só se `situacao IN ('enviado','respondeu','positivo','com_voce','recusou')` | — |
| M-07 | P3 | confirmado | `rx_prosp_regras_fixas` (sql/041) × `rx_prosp_prompt_conferir` | O prompt da IA dá só as mensalidades e o anual; não cita a implantação de R$ 999 do mensal (nem a permanência de 12 meses do anual), que o `contratar.html` cobra. E o Jean não consegue escrever isso: a conferência recusa "R$"/"reais" no texto da campanha ("os preços oficiais entram nas regras fixas"). A IA pode dizer "só R$ 299/mês" ou "não tem taxa" sem barreira (a trava de preço só pega valor diferente). | `rx_prosp_regras_fixas` só com `rx_preco_oficial` (6 valores); `rx_taxa_implantacao()` só em `rx_prosp_precos_oficiais` | Incluir nas regras fixas "mensal: + R$ {rx_taxa_implantacao()} de implantação, uma vez; anual: implantação isenta, permanência de 12 meses" | DEC-096, DEC-097 |
| M-08 | P3 | confirmado | `rx_prosp_lote` (sql/036) e 51 | A reserva não confere se o lead já tem mensagem `pendente`. Se o resultado não for gravado (o "Gravar resultado" falha ou a execução cai depois do envio), a rodada seguinte reserva o MESMO follow-up/abordagem de novo, a cada rodada, até 15 min; depois a reserva antiga vira `falhou` "sem contar tentativa". Envio que deu tempo esgotado (20 s) mas saiu também conta como `falhou` e é repetido no dia útil seguinte. Pode passar das 3 mensagens da Política. | Teste: lote às 10h30 → msg 4 (PX-DDDDD follow-up); sem gravar, lote às 10h38 → msg 5 do mesmo lead | No lote, pular lead com `prosp_mensagens` pendente/recente (`NOT EXISTS … situacao='pendente'`); para tempo esgotado no envio, gravar "incerto" e não repetir sem o Jean | DEC-081 |
| M-09 | P3 | confirmado | 54 "Montar teste do token" + `rx_prosp_tokens_resultado` | Uma falha passageira (tempo esgotado de 10 s ou 5xx) no teste do token grava `token_aceito=false` para sempre e avisa "a Evolution RECUSOU o token". Com isso, o lote (`token_aceito IS DISTINCT FROM false`) e a `rx_prosp_reservar` nunca mais usam o número. Só recriar a instância zera, e aí o aquecimento recomeça. | `ok: r.statusCode === 200 && …` (sem status = false); o único reset fica em `rx_prosp_numero_pedido_resultado` ao criar | Gravar `false` só com 401/403; outro erro deixa NULL (testa de novo na rodada seguinte) | DEC-071, DEC-081 |
| M-10 | P4 | confirmado | 53 "Montar classificação" + `rx_prosp_classificacao_gravar` | Se a OpenAI falha, a resposta vira `{}` e a função grava uma classificação de mentira (etapa pelas datas, sem objeções, motivo "outro") e marca o lead como classificado. Os relatórios ficam distorcidos e a falha não aparece. | `j := COALESCE(j,'{}')` … `INSERT INTO prosp_classificacoes` sem conferir erro | Com resposta vazia ou sem `etapa` válida, não gravar e deixar `classificado_em` NULL (tenta de novo) | DEC-076 |

Contagem: P1 0 · P2 2 · P3 7 · P4 1.

## 2. Detalhes e provas

### M-01: resposta da IA sai depois do SAIR (ou depois que o Jean assumiu)
`rx_prosp_ia_resultado` (sql/041): trava o lead e vai direto para a limpeza e a reserva. A situação (`saiu`, `com_voce`)
e `assumido_em` não são conferidas de novo:
```sql
SELECT * INTO l FROM prosp_leads WHERE id = p_lead FOR UPDATE;
...
v_env := rx_prosp_reservar(l, 'ia', v_txt, p_prompt, v_in, v_out);
```
`rx_prosp_reservar` só confere o número e o token. Caminho: o contato pergunta algo → 52 (espera 20 s) → `rx_prosp_ia_preparar`
(situação `respondeu`) → OpenAI (até 60 s) → nesse meio-tempo chega "SAIR" → `rx_prosp_recebida` → `rx_prosp_sair` e a
confirmação → a OpenAI responde → a resposta é reservada e o 52 envia.
Prova (aud_marketing_2):
```
UPDATE prosp_leads SET ia_pendente_desde = rx_prosp_agora() - interval '30 seconds' WHERE id='PX-EEEEE';
SELECT rx_prosp_ia_preparar('PX-EEEEE', …)            -> prompt_id 1
SELECT rx_prosp_recebida('{… "texto":"SAIR"}')         -> confirmação "Pronto, não vou mais escrever…"; lead = saiu
SELECT rx_prosp_ia_resultado('PX-EEEEE', 1, '{"choices":[{"message":{"content":"Claro! Posso te contar…"}}]}', '')
 -> {"envio": {"texto": "Claro! Posso te contar como a assistente funciona na sua clínica?", "numero": "5541999990004", …}}
prosp_mensagens: 5 | sistema | pendente | Pronto, não vou mais escrever…   6 | ia | pendente | Claro! Posso te contar…
```
O mesmo vale quando o Jean escreve pelo celular (`de_mim` → `com_voce`) ou toca "Assumir" na Central durante a chamada à OpenAI.

### M-02: "com qualquer palavra" depende da IA ligada e da situação do lead
Política 3.1: "basta responder SAIR (ou pedir para não receber mais, com qualquer palavra) para que o número nunca mais
receba mensagens da RXSync, em nenhuma campanha". No banco, a saída por palavras é só a lista fixa
`('sair','pare','parar','remover','descadastrar','não quero')` (`rx_prosp_travas`) com comparação por palavra:
```
 Não me mande mais mensagens | f      Me tira dessa lista | f      Para de me mandar mensagem | f
 Remove meu número           | f      Não envie mais      | f      Descadastra                | f
```
O resto fica com a IA (`rx_prosp_regras_fixas`: "Se a pessoa pedir para não receber mais mensagens, responda só [SAIR]").
Mas em `rx_prosp_recebida` a IA não é chamada quando:
```sql
IF l.situacao NOT IN ('respondeu', 'positivo') OR l.assumido_em IS NOT NULL THEN RETURN …'gravada','lead'; END IF;
...
IF rx_central_cfg('prosp_ia') <> 'SIM' OR NOT COALESCE((camp #>> '{ia,ligada}')::boolean, true) THEN
  IF l.respondeu_em = agora THEN PERFORM rx_prosp_avisar_lead(…'respondeu (a IA está desligada…'); END IF;
```
O disparo não exige `prosp_ia` (`rx_prosp_disparo_liberado` e `rx_central`, `ligar_chave`: só `prosp_politica_v10` e
`prosp_balanceamento`). Prova (prosp_ia = NAO; PX-EEEEE já tinha respondido):
```
rx_prosp_recebida('{… "texto":"Por favor, não me mande mais mensagens. Me tira dessa lista."}')
 -> {"ok": true, "gravada": "lead"};  situacao respondeu, apagar_em 2027-04-17;  prosp_nao_contatar 0;  prosp_avisos 0
```
Depois que o lead sai pela limpeza (180 dias), o telefone pode voltar por uma busca. O lote só barra `prosp_abordados`
com `ultima > hoje - GREATEST(outra_campanha_dias, 60)`, e o contato novo não acha mais o lead. O pedido de parar se perde.

### M-03: SAIR depois que o lead foi apagado
```sql
IF l.id IS NULL THEN RETURN jsonb_build_object('ok', true, 'ignorado', 'desconhecido'); END IF;
```
Prova: `prosp_abordados` com o resumo do 5541999990003 (95 dias); lead PX-DDDDD apagado; SAIR do mesmo jid →
`{"ok": true, "ignorado": "desconhecido"}`, `prosp_nao_contatar` = 0. O resumo de `prosp_abordados` (400 dias) permitiria
reconhecer o número sem guardar a mensagem.

### M-04: "não quero" no meio da frase vira SAIR
`rx_prosp_quer_sair`: `(' ' || texto_normalizado || ' ') LIKE '% nao quero %'`. Prova (PX-EEEEE):
```
rx_prosp_recebida('{… "texto":"Não quero perder mais pacientes, como funciona o teste?"}')->'envio'->>'texto'
 -> "Pronto, não vou mais escrever para este número. Obrigada pela atenção!"
lead: saiu | pediu_na_conversa ;  prosp_nao_contatar: 1
```
"Pare" sofre o mesmo ("não pare de…"). O "não contatar" é permanente e a Central não volta atrás.

### M-05: a classificação manda telefone, e-mail e código à OpenAI
`rx_prosp_classificar_pendentes`:
```sql
|| replace(m.texto, l.nome, '[negócio]'), E'\n' ORDER BY m.id)
```
Leia-me do 53: "A classificação vai SEM telefone, nome ou código". Mapa: "conversa terminada SEM telefone e com o nome
trocado por '[negócio]'". Prova (mensagens de teste no PX-EEEEE, `situacao='recusou'`):
```
Assistente: Aqui está o link da CLÍNICA INVENTADA: https://rxsync.com.br/contratar.html?ref=PX-EEEEE
Contato: Sou o Dr. Inventado, me liga no (41) 98888-7777 ou contato@exemplo.com.br
```
(nome do lead: "Clínica Inventada"; o `replace` diferencia maiúsculas). A `rx_prosp_texto_sem_dados` (sql/043) troca nome sem
acento ou maiúscula, e-mail, link, `PX-…` e números.

### M-06: prazo de 30 dias estendido para 180 por qualquer mensagem nova
`rx_prosp_recebida`, antes da conferência do SAIR e para qualquer situação:
```sql
UPDATE prosp_leads SET respondeu_em = …, apagar_em = GREATEST(COALESCE(apagar_em, rx_prosp_hoje()), rx_prosp_hoje() + 180) WHERE id = l.id
```
Prova: SAIR → `saiu`, `apagar_em` 2026-11-18 (+30); em seguida "ok, obrigado" → `apagar_em` 2027-04-17 (+180).
O mesmo acontece com o lead `cadastrou`/`cliente` (`rx_prosp_marcar_clientes` grava +30). Política seção 8: "contato que pediu
para sair: até 30 dias do pedido"; "contato que contratou: até 30 dias da contratação".

### M-07: a IA não conhece a implantação de R$ 999
`rx_prosp_regras_fixas`: "Preços oficiais (nunca dê outro preço, desconto ou condição): Essencial R$ 299/mês ou, no plano
anual, R$ 269,10/mês (R$ 2.990,00 à vista); Gestão …". A taxa (`precos`: `implantacao | mensal | 999`) e a permanência do
anual não aparecem. `contratar.html`: "+ R$ 999 de implantação, uma única vez" (mensal), "Implantação isenta · permanência
de 12 meses" (anual). `rx_prosp_prompt_conferir` recusa o texto da campanha com `R\$|\d\s*(reais|real)` ("os preços
oficiais entram nas regras fixas"), então o Jean não consegue completar. `rx_prosp_preco_fora` só barra valor diferente
dos oficiais (aceita 999), nunca a omissão nem "não tem taxa".

### M-08: o mesmo lead é reservado de novo enquanto a mensagem anterior está pendente
`rx_prosp_lote`, caminho 1 (follow-up): `x.situacao = 'enviado' AND x.proximo_envio_em <= agora`, sem olhar
`prosp_mensagens` pendentes. O caminho 2 (`na_fila`) também não olha. `proximo_envio_em` e `mensagens_enviadas` só mudam
em `rx_prosp_envio_resultado`. Prova (aud_marketing_3, relógio fixo):
```
SET rx.agora='2026-10-14 10:30-03'; rx_prosp_lote() -> [4]   (PX-DDDDD followup pendente)
SET rx.agora='2026-10-14 10:34-03'; rx_prosp_lote() -> []    (pausa do número)
SET rx.agora='2026-10-14 10:38-03'; rx_prosp_lote() -> [5]
pendentes: 4 | PX-DDDDD | followup ; 5 | PX-DDDDD | followup
```
Quando isso acontece: o "Gravar resultado" do 51 falha depois do envio (o 01 avisa, mas a próxima rodada já reservou de
novo), ou a execução cai entre o envio e a gravação. Além disso, "Montar resultado" trata tempo esgotado (`statusCode`
vazio) como `falhou`, e `rx_prosp_envio_resultado` agenda nova tentativa no dia útil seguinte (`tentativas + 1`), mesmo que
a Evolution tenha entregado. Em todos esses casos, a mesma mensagem vai duas vezes e o limite de 3 por contato da Política
pode ser ultrapassado.

### M-09: falha passageira no teste do token trava o número para sempre
54 "Montar teste do token": `ok: r.statusCode === 200 && !!(b.instance || b.state)`. Tempo esgotado ou 5xx dá `false`.
`rx_prosp_tokens_resultado` grava `token_aceito = false` e o aviso "a Evolution RECUSOU o token". O lote
(`token_aceito IS DISTINCT FROM false`) e a `rx_prosp_reservar` (`n.token_aceito IS FALSE → NULL`) param de usar o
número, e nada volta a testar (`rx_prosp_tokens_testar` só pega `token_aceito IS NULL`). O único reset é ao criar a
instância de novo (`rx_prosp_numero_pedido_resultado`: `token_aceito = NULL`), e aí o aquecimento recomeça.

### M-10: falha da OpenAI grava classificação de mentira
53 "Montar classificação": sem 200, `resposta = '{}'`. `rx_prosp_classificacao_gravar`:
`BEGIN j := (…content)::jsonb; EXCEPTION … j := '{}'; END; j := COALESCE(j,'{}');` e depois um INSERT sem condição
(etapa pelas datas, objeções `{}`, motivo "outro") e `classificado_em = agora`. A conversa nunca é classificada de verdade.

## 3. Já conhecidos
- #146: o 54 usa a chave geral da Evolution no "Notificar (prospecção)" (`/notificar`). Ponto 2 do mapa.
- #98: execuções; os 50 a 54 não guardam execuções (`saveData*: none`), conferido.
- #104: Evolution/Baileys × Meta (o 54 cria `WHATSAPP-BAILEYS`).
- Mapa, pontos 4 ("banido" só pelo código 403), 8 (formato dos eventos e do `@lid`: mensagem sem jid individual é ignorada, inclusive um SAIR), 9 (feriado municipal), 12 e 19 (barreiras por palavras), 13 (confirmação do SAIR com as chaves desligadas), 15 (fuso pelo estado) e 20 ("Sugerir melhorias" pseudonimizado).
- DEC-073: a lista fixa de 6 palavras de saída é decisão (M-04 é a comparação por trecho, não a lista).

## 4. Conferido e OK
- 51: `rx_prosp_disparo_liberado` (3 chaves + sinal do 52 em 30 min e do 53 em 48 h); `FOR UPDATE SKIP LOCKED` nos números, leads e contatos (duas execuções juntas não pegam o mesmo número); 1 por número por rodada; teto por dia (aquecimento 10/20/30/40, teto próprio ≤ 40) e por hora (10), contando pendentes; janela, dias e feriado nacional no fuso da entrega; teto do conjunto e da campanha, limite total e datas; follow-up só com o anúncio ativo e no máximo `frequencia_max` 3; 2 dias úteis (+9h no fuso); nova checagem de "não contatar", cliente (5 telefones do `cadastro`), demonstração (`pedidos_demonstracao`, `mini_teste`), órgão público (lista fixa) e 60 dias no contato do público; número só `conectado`, `ligado`, com token e prefixo `prospec-`; envio pelo token da instância (nunca a chave geral); 401/403 pausam o número; `sem_whatsapp`; falhas seguidas pausam o conjunto.
- 50: SerpAPI só com o mínimo (DEC-077); exclusões na gravação; `queryReplacement` em lista.
- 52: segredo do webhook conferido no banco antes de gravar; instância fora de `prospec-` para no Code; grupos e estranhos não são gravados; eco das nossas mensagens ignorado; mensagem do Jean pelo celular passa a conversa para ele; áudio, imagem e documento passam para o Jean e o Telegram recebe só o tipo; debounce de 20 s e "mais nova"; horário da IA; limite de 15 mensagens; marcas; links de fora retirados; barreiras "diz ser pessoa" e preço fora (valores oficiais conferidos: 299, 269,10, 2.990, 599, 539,10, 5.990, 999); clique só com `x-rxsync-origem` e código válido; simulação só pelo 04 (`callerPolicy`).
- Avisos (`rx_prosp_avisar_lead`, `rx_prosp_aviso`): só códigos (lead, campanha, conjunto, anúncio, instância, cliente_id), sem nome nem telefone.
- 53: marcar clientes (`_origem` com o código ou um dos 5 telefones; pago → "não contatar"); `rx_prosp_limpar` com os prazos da seção 8 (90/180/30 dias, contato 90 dias, `prosp_abordados` 400 dias ≈ 13 meses, mensagens sem texto e com `lead_id` nulo, por ON DELETE SET NULL, 25 meses, avisos e pedidos 30 dias); `prosp_classificacoes` sem lead, telefone ou nome; sugestões com `rx_prosp_texto_sem_dados`; cron 3h40 no fuso de São Paulo.
- 54: pedido de uso único, por 2 minutos, só `prospec-` e fora do `cadastro`; 6 ações fixas com segunda conferência; QR só na resposta; token só em `prosp_numeros_segredos`; segredo do webhook guardado como resumo; vigia e teste do token só com uma chave ligada (DEC-084); queda pausa os conjuntos.
- Central (`central/fonte/08_prospeccao.js`): sem `localStorage`/`sessionStorage`; telas de lead e contato com o telefone só nos 4 últimos dígitos; conversas sem telefone.
- DEC-083: nenhuma função `rx_prosp_*` cita tabela de pacientes (`rx_prosp_tel_excluido` lê `cadastro`, `pedidos_demonstracao` e `mini_teste`).
- `settings` dos 50 a 54: `errorWorkflow` = 01, fuso America/Sao_Paulo, `callerPolicy` do 52, do 53 e do 54 só com o 04.
