# Painel de autoedição (`autoedicao.html`)

[← Mapa](README.md)

O painel da clínica, no site (`autoedicao.html`). Cada tela, cada ação e o endpoint do n8n que ela chama. Desde a
DEC-097, a entrada é com **e-mail + senha + código no e-mail** (workflow 29); a sessão vai no cabeçalho
`x-rxsync-painel` de todos os pedidos. Quase tudo vai para o workflow 24 (`/autoedicao`), com `{acao, dados}` e o
cabeçalho `x-rxsync-origem`; a clínica é descoberta pela sessão (ou, na transição, pelo token do link antigo
`?t=<token_autoedicao>`) na `rx_painel_token`, nunca por um dado do navegador.

**Painel novo (DEC-156): a troca foi feita na entrega 3 (26/10/2026).** O painel das clínicas agora é o `/painel/`
([painel-novo.md](painel-novo.md): telas, moldes, nomes e as 120 ações no lugar novo). O `autoedicao.html` virou a
página de passagem: leva para `/painel/` com o mesmo `?t=` e o mesmo `#` (os e-mails, os favoritos e o atalho na Tela
de Início continuam abrindo; `#agenda/integracao` e `#pacientes/editar` chegam ao lugar novo). Os endpoints, as ações e
o contrato com o servidor desta página continuam valendo, iguais, no painel novo; os nomes das telas daqui são os do
painel antigo.

| Endpoint | Workflow | Usado em |
|---|---|---|
| `/painel-entrada` | 29 | A entrada: e-mail e senha, código, criar e trocar a senha, aparelho lembrado, sair (DEC-097); desde o `sql/051`, Conta › Equipe (DEC-115), o pedido de exclusão da conta e "Baixar meus dados" (DEC-114), e a página `conta-excluir.html` (o link do e-mail) |
| `/autoedicao` | 24 | Todas as telas (abrir, salvar, agenda, pacientes, resultados, assinatura) |
| `/assistente-dono` | 13 | O chat do assistente de gestão |
| `/integracao-agenda` | 12 | Agenda › Integração |
| `/pagamento-clinica` | 32 | Agenda › Horários › Pagamento › Asaas da clínica (situação, conectar, desconectar; DEC-092) |
| `/conectar` | 23 | Assistente › Testar e Conta › WhatsApp (testar, voltar ao WhatsApp e, com a sessão, o "Reconectar" com o código na tela; DEC-094 e DEC-097) |

## Áreas e endpoints

```mermaid
flowchart LR
  P([autoedicao.html]) -->|entrar, senha, sair| W29[29 /painel-entrada]
  P --> H[Hoje]
  P --> A[Agenda]
  P --> PA[Pacientes]
  P --> AS[Assistente]
  P --> R[Resultados]
  P --> C[Conta]
  H & A & PA & AS & R & C --> W24[24 /autoedicao]
  A -->|Integração| W12[12 /integracao-agenda]
  AS & C -->|testar, WhatsApp, Reconectar| W23[23 /conectar]
  P -->|chat| W13[13 /assistente-dono]
```

| Origem | Destino | O que passa |
|---|---|---|
| Abrir o painel | 24 `abrir` | Os campos editáveis, os dados só de leitura (plano, valor, contrato), os limites do plano e `recursos` (o que vale para a clínica pela `rx_recursos`, com as liberações; DEC-063). A página usa `recursos` para mostrar ou travar cada recurso do Gestão (vitrine, avisos, campos, médicos, pré-consulta, pacientes, assistente de gestão); sem `recursos`, volta à regra antiga pelo nome do plano. |
| Entrada (sem sessão) | 29 | Ver a seção **Entrada** abaixo. A página nova não chama mais o `reenviar` do 24; se alguém chamar, o e-mail leva só as instruções para entrar, sem o token (DEC-097), com os limites da DEC-094 (`rx_painel_reenvio`: 1 por minuto, 3 por hora e 10 por dia, por clínica e por IP; sem o IP, só o da clínica e um aviso por dia em Alertas). |
| Resposta com `entrar: true` (12, 13, 23, 24, 32) | — | A sessão venceu ou o link antigo parou: a página apaga a sessão e volta para a entrada. |
| Hoje, Agenda, Pacientes, Resultados, Conta | 24 | As ações abaixo. |
| Agenda › Integração | 12 | `status`, `conectar`, `configurar`, `atualizar_opcoes`, `sincronizar`, `desconectar`. |
| Assistente › Testar e Conta › WhatsApp | 23 | `testar` (confirmação se o WhatsApp está no ar) e `whatsapp` (voltar a atender pelo WhatsApp). Antes de testar, salva o que estiver pendente. |
| Chat (botão do assistente) | 13 | A mensagem e as 12 últimas do chat, com a sessão de quem conversa (cabeçalho `x-rxsync-painel`). O 13 repassa a sessão ao 24, sem o token (DEC-119): a pessoa da equipe tem no chat o mesmo papel que na tela ("só o dono" no Plano e pagamento e nos campos do dono), e o registro grava a pessoa (`via: assistente`). Depois da resposta, o painel recarrega a agenda, a grade e os resultados. |

## Hoje

| Ação na tela | Chama | O que faz |
|---|---|---|
| Abrir a área | `agenda_listar`, `agenda_documentos` (24) | Consultas de hoje (com "confirmou presença" e quem marcou), "Amanhã: N consultas" e o "o que pede atenção": as consultas novas para ver e os documentos recebidos nos últimos 7 dias. |
| Estado da assistente (cartão e topo de todas as telas) | `abrir` (24, `situacao`, `no_ar`, `dias_restantes`) e 29 `assistente_estado` | Atendendo, pausada, em teste grátis, falta conectar, teste encerrado ou suspensa, com a ação certa (Testar, Conectar, Continuar, Pagar agora). |
| Consultas novas para ver | — (leva à Agenda › Consultas, filtro Novos) | — |
| Documentos recebidos | — (leva à Agenda › Documentos) | — |
| Abrir uma consulta de hoje | — (leva à Agenda, visão Dia, com a consulta aberta) | — |
| Retomar (faixa "Assistente pausada") | 29 `assistente_retomar` | Só a pausa feita pelo painel (ver Assistente). |

## Agenda

```mermaid
flowchart LR
  A[Agenda] --> L[Consultas<br/>lista e calendário]
  A --> HO[Horários]
  A --> D[Documentos]
  A --> E[Espera]
  A --> I[Integração]
  HO --> G[Grade]
  HO --> RG[Regras]
  HO --> M[Médicos e tipos]
  HO --> Q[Perguntas antes<br/>de agendar]
  HO --> F[Feriados]
  HO --> PG[Pagamento<br/>e Asaas]
  HO --> AJ[Pedir ajuda<br/>para configurar]
  I --> RS[Reservio]
  I --> LK[Link de agendamento<br/>do seu sistema]
  I --> IM[Importar agenda<br/>e Importações]
```

As 5 abas, nesta ordem: Consultas, Horários, Documentos, Espera, Integração. Em Consultas: 4 visões (Lista, Dia,
Semana, Mês), Anterior, Hoje e Próximo, os filtros Todos, Novos, Próximos, Passados, Cancelados e "Não pagas", o
filtro por médico (só no modo médicos), Exportar e Nova. **Bloqueio:** não há botão próprio; bloqueia-se um horário
criando uma consulta com `BLOQUEIO` no campo Serviço (no modo médicos, com "Sem médico" para bloquear todos), pelo mesmo
`agenda_criar`. O "Pedir ajuda para configurar" fica no fim da aba Horários.

| Tela | Ação na tela | Chama (workflow 24, salvo indicação) | Tabelas e funções |
|---|---|---|---|
| Consultas | Ver lista e calendário | `agenda_listar` | `agendamentos`, `pacientes`, `respostas_preconsulta` |
| Consultas | Nova consulta / editar | `agenda_criar`, `agenda_editar` | `agendamentos`, `pacientes` (acha ou cria), `rx_na_grade`, `rx_ocupado`, `rx_medico_agenda`, `rx_tel_conversou_em` |
| Consultas | Nova consulta: "Enviar link de pagamento ao paciente" (desmarcada por padrão; só com `func_pagamento_link` ligado e médico que não está como "paga no consultório"; DEC-099) | `agenda_criar` com `enviar_link` | `rx_pagamento_equipe`, `rx_pagamento_mensagem`, `rx_pagamento_equipe_marcar` (`sql/044`); Chatwoot (a conversa da consulta ou a achada pelo telefone, como o 11); com o Asaas da clínica, o 32 cria o link. A consulta é criada mesmo se o link não for; a tela mostra `pagamento.mensagem`. |
| Consultas | "Enviar link agora" (enquanto `pagamento_link_enviado_em` estiver vazio e a consulta não estiver paga nem cancelada; DEC-099) | `agenda_pagamento_enviar` | As mesmas funções e o mesmo caminho do envio da nova consulta. Trava contra envio duplo: o banco reserva o envio (`pagamento_link_reservado_em`) e o segundo pedido recebe "já está sendo enviado". Sem conversa no WhatsApp da clínica, nada sai e a tela avisa. |
| Consultas | Marcar como visto | `agenda_visto` | `agendamentos.visto` |
| Consultas | Marcar como paga / desmarcar (todos os planos, DEC-091) | `agenda_pago` | `rx_agenda_pago` (`agendamentos.pago_em`, `pago_origem` = painel). Só registro: nada cancela sozinho. A lista mostra "Paga", "Paga (remarcada)" ou "Não paga". |
| Consultas | Filtro "Só as não pagas" | `agenda_listar` com `nao_pagas` | Confirmadas sem pagamento, passadas e futuras (sem período: dos últimos 180 dias em diante), sem bloqueios. |
| Consultas | Cancelar | `agenda_cancelar` | `agendamentos` (vira vaga para a fila, no 11) |
| Consultas | Excluir / excluir todas as canceladas | `agenda_excluir`, `agenda_excluir_cancelados` | `agendamentos` (apaga as respostas da pré-consulta junto) |
| Consultas | Exportar para Google Agenda, Outlook ou iPhone | `agenda_listar` | O arquivo é montado no próprio navegador |
| Horários › Grade | Ver e salvar a grade | `agenda_grade_listar`, `agenda_grade_salvar` | `grade_horarios` (com Reservio ligado e horários importados, mostra o aviso da integração) |
| Horários › Regras | Duração, intervalo, antecedência, janela, fuso, empilhamento | `salvar` (campo a campo) | `cadastro` |
| Horários › Médicos | Listar, adicionar, renomear, remover, liga/desliga por médico (`agendamento` e, desde a DEC-091, `paga_consultorio`: "paciente paga no consultório", não manda link) | `agenda_medicos_listar`, `agenda_medico_salvar`, `agenda_medico_ativo`, `agenda_medico_funcao` | `medicos`, `funcoes_medico`, `rx_modo_medicos` |
| Horários › Médicos | Tipos de consulta (com o link de pagamento do tipo, opcional) e grade do médico | `agenda_tipo_salvar`, `agenda_tipo_ativo`, `agenda_grade_medico_salvar` | `tipos_consulta`, `grade_medicos` |
| Horários › Pagamento | Mandar o link depois de marcar, link geral, frase que vai junto, mandar também no lembrete (todos os planos, tudo desligado por padrão; DEC-091) | `salvar` | `cadastro.func_pagamento_link`, `pagamento_link`, `pagamento_texto`, `pagamento_no_lembrete` |
| Horários › Pagamento | Valor padrão da consulta (DEC-092) | `salvar` | `cadastro.pagamento_valor_padrao` |
| Horários › Pagamento | Asaas da clínica: situação, conectar (chave + "li e concordo" dos Termos: a versão marcada segue a regra de quem já é cliente, DEC-150) e desconectar (DEC-092, DEC-097) | 32: `situacao`, `conectar`, `desconectar` | `integracoes_pagamento`, `aceites_documentos` (a chave nunca volta ao navegador) |
| Horários › Médicos | Valor de cada tipo de consulta (cobrado pelo Asaas; DEC-092) | `agenda_tipo_salvar` | `tipos_consulta.valor` |
| Horários › Perguntas | Listar, criar, editar, ativar/desativar | `agenda_preconsulta_listar`, `agenda_pergunta_salvar`, `agenda_pergunta_ativo` | `perguntas_preconsulta` (só fora do Essencial) |
| Horários › Feriados | Ver e salvar cidade, facultativos e exceções | `agenda_feriados_ver`, `agenda_feriados_salvar` | `feriados_config`, `feriados_regras`, `pascoa` (lista de municípios em `assets/municipios/`) |
| Integração › Link de agendamento do seu sistema | Ligar o envio do link e o link | `salvar` | `cadastro.link_agendamento_ativo`, `link_agendamento` (a IA passa a mandar o link em vez de marcar) |
| Horários (fim) | Pedir ajuda para configurar | `salvar` com `pedir_ajuda_agendamento` | Avisa a RXSync em Suporte (Telegram). |
| Espera | Ver a lista de espera | `agenda_fila` | `fila_espera` |
| Documentos | Ver e excluir documentos lidos | `agenda_documentos`, `agenda_documento_excluir` | `documentos_recebidos` |
| Integração › Importar agenda | Prévia e gravação da planilha (lotes de 500), com a escolha do lembrete das futuras e o relatório de conflitos e erros em CSV gerado no aparelho (todos os planos; DEC-093) | `agenda_importar` | `rx_agenda_importar`: o arquivo é lido no aparelho; só data, hora, fim ou duração, nome, telefone, serviço, médico, tipo, código de origem, cancelada e paga são enviados |
| Integração › Importações da agenda | Ver e desfazer (até 7 dias) | `agenda_importacoes`, `agenda_importacao_desfazer` | `importacoes_agenda`, `rx_agenda_importacao_desfazer` |
| Integração › Reservio | Conectar o Reservio e escolher serviço e profissional | 12: `status`, `conectar`, `configurar`, `atualizar_opcoes`, `sincronizar`, `desconectar` | `integracoes_agenda`, `agendamentos`, `grade_horarios` |

## Pacientes

| Tela | Ação na tela | Chama (`rx_paciente_painel`, pelo 24) | O que faz |
|---|---|---|---|
| Lista | Buscar por nome, telefone ou código | `paciente_listar` | Lista paginada (só fora do Essencial; no Essencial, a vitrine do plano). |
| Ficha | Abrir a ficha | `paciente_ver` | Dados, consultas futuras e passadas, "não contatar", de onde veio. |
| Ficha | Criar e editar | `paciente_salvar` | Recusa duplicado (mesmo telefone + nome sem acento); as consultas futuras passam a usar o nome e o telefone novos. |
| Ficha | Não contatar / voltar a receber | `paciente_nao_contatar` | Voltar a receber exige a frase de confirmação. |
| Ficha | Juntar com outro paciente | `paciente_listar`, `paciente_juntar` | `rx_paciente_juntar`; aviso `paciente_juntado` para o Enterprise. |
| Ficha | Excluir (pedido do paciente) | `paciente_excluir` | `rx_paciente_excluir`: recusa com consulta futura; anonimiza as passadas; aviso `paciente_excluido`. |
| Possíveis duplicados | Ver grupos parecidos | `paciente_duplicados` | Pacientes com o mesmo nome sem acento (até 200 grupos), dizendo se o telefone também é o mesmo. |
| Importar | Prévia e gravação da planilha (lotes de 500) | `paciente_importar` | O arquivo é lido no aparelho; só nome, telefone, e-mail, nascimento e observação são enviados. |
| Importações | Ver e desfazer (até 7 dias) | `paciente_importacoes`, `paciente_importacao_desfazer` | `importacoes_pacientes`, `rx_importacao_desfazer`. |

## Assistente

| Tela | Campos | Chama |
|---|---|---|
| Sua clínica | `nome_exibicao`, `descricao_curta`, `servicos`, `nao_oferecemos`, `profissionais`, `endereco_atendimento`, `como_chegar` | `salvar` (24), campo a campo, ao sair do campo |
| Jeito de conversar | `saudacao`, `tom_de_voz`, `horario_funcionamento`, `horario_humano`, `mensagem_fora_horario`, `link_privacidade` | `salvar` |
| Valores, convênios e regras | `politica_precos`, `formas_pagamento`, `convenios_parcerias`, `politica_agendamento` | `salvar` |
| Urgência e equipe | `gatilhos_urgencia`, `resposta_urgencia`, `telefone_urgencia`, `gatilhos_escalonamento`, `whatsapp_alerta`, `pausa_humano_horas` | `salvar` |
| Mensagens automáticas | `lembrete_horarios`, `followup_horas`, `pesquisa_ativa`, `pesquisa_horas`, `link_avaliacao_google` | `salvar` |
| Funções da assistente | os `func_*` (menos `func_empilhamento`, que fica em Agenda › Horários › Regras, e `func_pagamento_link`, que fica em Horários › Pagamento), `retorno_prazo_dias`, `reativacao_dias`, `relac_limite_dia` | `salvar` (o 24 recusa ligar o que é do Gestão quando o recurso não vale para a clínica pela `rx_recursos`) |
| Limites | `restricoes`, `nunca_dizer`, `numeros_sem_ia` | `salvar` |
| Informações extras | `catalogo_de_vendas` (500 / 2.000 / 10.000 letras, pelo plano, ou o `limite_info_extra` da clínica) | `salvar` |
| Testar a assistente | — | `salvar` (pendentes) e 23 `testar` |
| Pausar a assistente (desde o PR 1 de 22/10/2026, DEC-136) | — | 29 `assistente_estado`, `assistente_pausar`, `assistente_retomar` (dono e equipe). Pausar = `ativo` NAO, como a pausa da Central (cláusula 8.4): a IA, os lembretes (11) e o relacionamento (14) param; as mensagens chegam à equipe. Grava quem pausou (`pausa_painel_em`, `pausa_painel_por`), o registro (`assistente_pausada`, `assistente_retomada`, com a pessoa) e o Telegram (Painel, só o papel). O painel só retoma a pausa que ele mesmo fez (o gatilho `cadastro_pausa_limpar` apaga a marca sempre que a assistente volta); pausa e suspensão da Central só a Central desfaz. No site (`rxsync` #76, 22/10/2026): a faixa "Assistente pausada" no alto de todas as telas (com "Retomar" só na pausa feita pelo painel), o topo com "Assistente pausada" e o cartão "Pausar a assistente" em Assistente, com a confirmação da cláusula 8.4; pelo link antigo (sem sessão), o cartão pede para criar a senha. Teste: `rxsync/scripts/painel_pausa_acessos.mjs`. |

## Resultados

| Ação na tela | Chama | O que faz |
|---|---|---|
| Abrir a área / trocar o período | `indicadores` (24) | Conversas (relatório do Chatwoot), consultas pela IA e pela equipe, taxa de agendamento, confirmações, cancelamentos, fila, uso do mês. As consultas importadas não contam como marcadas no período, e as que já tinham passado na importação ficam fora (DEC-093). |
| Avaliações | `agenda_avaliacoes` (24) | Notas e comentários da pesquisa de satisfação. |

## Conta

| Tela | Ação na tela | Chama | O que faz |
|---|---|---|---|
| Plano e pagamento | Abrir | `assinatura_ver` (24) | Plano, valor, situação, cobranças do Asaas. |
| Plano e pagamento | Trocar de plano | `assinatura_trocar_plano` (24) | Muda `plano`, `valor_mensal` (preços da tabela `precos`, #79) e a assinatura no Asaas; e-mail e aviso em Financeiro. Ao descer para o Essencial, o banco desliga os botões do Gestão (DEC-102). |
| Plano e pagamento | Pagar o teste agora | `assinatura_pagar_teste` (24 → 30 `/cobrar-agora`) | Cria a cobrança na hora. |
| Plano e pagamento | Pedir mudança de ciclo ou plano | `assinatura_pedido` (24) | Pedido para a equipe (Financeiro). |
| Plano e pagamento | Cancelar e excluir a conta | 29 `conta_exclusao_pedir` (só o dono) | Desde o `sql/051` (DEC-114): o banco manda um link (24 horas, uma vez só) para o e-mail de entrada do dono. A confirmação é na página `conta-excluir.html` (ver **Exclusão da conta** abaixo). O `assinatura_cancelar` do 24 só responde "atualize a página" (para a página antiga). |
| Plano e pagamento | Desistir do cancelamento | `assinatura_desistir` (24) | Mensal: apaga o `cancelar_em` até a data. |
| WhatsApp da clínica | Reconectar | 23 `qr` e `status`, com a sessão (DEC-097) | O código aparece na própria tela, só com o WhatsApp desconectado; a página confere a situação a cada poucos segundos até conectar. Pelo link antigo (sem sessão), o 23 pede para criar a senha antes. O `conexao_pedir` do 24 (link `conectar.html` novo) só vale antes do go-live (`rx_conexao_pedir`, `sql/042`). |
| WhatsApp da clínica | Testar / voltar ao WhatsApp | 23 `testar`, `whatsapp`, com o token do painel | Troca a caixa que a IA atende (teste no site ou WhatsApp). |
| Contato e responsável técnico | `email`, `telefone`, `numero_reserva`, `resp_tecnico_*`, `usuarios_painel`, `sistema_gestao` | `salvar` (24) | Mudar o e-mail atualiza o cliente no Asaas. |
| Assistente de gestão | `assistente_dono_ativa`, `dono_whatsapp`, `dono_pode_editar`, `briefing_horario`, `briefing_dias` | `salvar` (24) | Liga o assistente do dono e o resumo do dia (só fora do Essencial). |
| Dados do contrato | — | (vem no `abrir`) | Só leitura. |
| Equipe | Ver, convidar, remover | 29 `equipe_listar`, `equipe_convidar`, `equipe_remover` (só o dono) | Até 3 pessoas além do dono, em todos os planos (DEC-115). O convite vale 7 dias: a pessoa cria a senha pelo "Criar senha" com o e-mail dela. Remover encerra as sessões e esquece os aparelhos dela na hora. |
| Baixar meus dados | Agenda, Pacientes | 29 `dados_exportar` (só o dono) | Páginas de 2.000 linhas (`rx_painel_dados_exportar`); o CSV é montado no aparelho. O histórico de conversas é a pedido: a Central manda ao e-mail do cadastro (DEC-131). Nos 15 dias do fim do contrato, é a única coisa que o painel faz: com a sessão, a página pergunta antes ao 29 (`termos_estado`) e, com `so_baixar`, mostra só "Baixar a agenda", "Baixar os pacientes" e "Sair" (a equipe, só "Sair"), sem chamar o 24 (`rxsync` #76; teste `painel_fim_contrato.mjs`). |
| Acessos recentes (desde o PR 1 de 22/10/2026, DEC-136) | — | 29 `acessos_recentes` (só o dono) | Os 100 eventos mais recentes do `painel_registro` (`rx_painel_acessos`): quando, o quê, quem (papel e e-mail mascarado) e o aparelho, **sem o IP**. A Central vê o mesmo, com o IP, na ficha da clínica › Histórico do painel. Tela: Conta › Acessos recentes (`rxsync` #76). |
| Sair | Sair (e "esquecer este aparelho") | 29 `sair` | Encerra a sessão; com "esquecer", desliga a lembrança do aparelho. |

## Entrada (DEC-097, workflow 29, `sql/042`)

```mermaid
flowchart TD
  A([autoedicao.html]) --> T{Tem ?t= no endereço?}
  T -->|sim, transição| L[Painel pelo link antigo<br/>+ faixa Crie sua senha]
  L -->|senha_pedir_link| C1[Código no e-mail do cadastro]
  T -->|não| S{Sessão na aba?}
  S -->|sim| P[Painel]
  S -->|não| R{Aparelho lembrado?}
  R -->|sim: retomar| P
  R -->|não| E[E-mail + senha]
  E -->|entrar| C2[Código no e-mail]
  C2 -->|entrar_codigo| P
  E -->|Criar senha / Esqueci| C3[Código no e-mail]
  C1 & C3 -->|senha_nova + Termos vigentes v7| P
  P -->|termos_estado| TA{Termos vigentes aceitos?}
  TA -->|não| TT[Termos atualizados:<br/>Li e aceito ou Depois] -->|termos_aceitar| P
```

| Ação | Quem trata | O que faz |
|---|---|---|
| `entrar` | `rx_painel_preparar` | Confere e-mail (sem diferença de maiúsculas) e senha; manda o código de 6 dígitos (10 minutos, uma vez só) para o e-mail da pessoa. Errou: "E-mail, senha ou código não conferem" (não diz qual). |
| `entrar_codigo` | `rx_painel` | Confere o código (5 erros e cai); abre a sessão (8 horas, 2 sem uso) e, com "Lembrar este aparelho", devolve a lembrança. E-mail "Novo acesso". |
| `senha_pedir` | `rx_painel_preparar` | "Criar senha" e "Esqueci a senha" pelo e-mail digitado. Responde igual para e-mail que não existe (com um desafio que não vale). E-mail em duas clínicas: recusa com mensagem. |
| `senha_pedir_link` | `rx_painel_preparar` | A faixa "Crie sua senha" do link antigo: o código vai para o e-mail do cadastro da clínica do link. |
| `senha_nova` | `rx_painel` | Senha de 10 caracteres ou mais + o código. Sem os Termos vigentes (ou a versão anterior que a página ainda mostra, `rx_termos_vigente`, `sql/050`) aceitos, pede o "li e aceito" antes de gastar o código; grava o aceite (IP e navegador). Encerra as outras sessões e lembranças. A primeira senha troca o token do painel (o link antigo para) e avisa o Jean no Telegram (Painel). |
| `retomar` | `rx_painel` | Aparelho lembrado: entra sem senha e código e a lembrança muda. Folga de 24 horas, só do mesmo tipo de aparelho; fora disso é cópia (desliga e manda e-mail). Conta com 10 senhas erradas na última hora: pede o código. |
| `lembranca_usada` | `rx_painel` | A página guardou a lembrança nova: a anterior deixa de valer. |
| `sair` | `rx_painel` | Encerra a sessão; com `esquecer`, desliga a lembrança. |
| `termos_estado` | `rx_painel` → `rx_painel_termos` | Desde o `sql/050` (DEC-113): o painel pergunta ao abrir se a clínica já aceitou os Termos vigentes (2026-10-v7 desde 24/10/2026, quando o Jean ligou a chave `termos_v7`; antes, a v6; DEC-150). Se não, devolve `pendente`, o link e a data em que passam a valer para quem já é cliente (20/11/2026 para a v6; para a v7, 30 dias depois do dia em que a chave foi ligada); depois dessa data, grava o aceite tácito (cláusula 20.4, `uso_apos_vigencia`) uma vez e não pergunta mais. |
| `termos_aceitar` | `rx_painel` | "Li e aceito" da tela "Termos atualizados": grava a versão vigente em `aceites_documentos` (`painel_nova_versao`, IP e navegador inteiro) e no `painel_registro` (`termos_aceitos`). Recusa sem a caixa marcada ou com outra versão. |

| `equipe_listar`, `equipe_convidar`, `equipe_remover` | `rx_painel` (só a sessão do dono) | Conta › Equipe (DEC-115, `sql/051`). O convite é recusado para e-mail que já entra em outra clínica ou está no cadastro de outra (uma pessoa, uma clínica), acima de 3 pessoas ou de 10 convites no dia. O e-mail do convite vai para a pessoa convidada. |
| `conta_exclusao_pedir` | `rx_painel` → `rx_conta_exclusao_pedir` (só a sessão do dono) | Manda o link de exclusão (DEC-114). Limites: 3 por clínica e 3 por e-mail em 24 horas, 10 por IP em 1 hora; um pedido novo anula o anterior. |
| `conta_exclusao_ver`, `conta_exclusao_confirmar` | `rx_painel` → `rx_conta_exclusao_ver` e `rx_conta_exclusao_confirmar` (sem sessão, pelo link) | A página `conta-excluir.html`. Ver não confirma; confirmar é uso único, até 24 horas. Link inventado conta como tentativa errada do IP. |
| `dados_exportar` | `rx_painel` → `rx_painel_dados_exportar` (só a sessão do dono) | "Baixar meus dados": `parte` agenda ou pacientes, `pagina` de 2.000 linhas. Registro `dados_exportados` (sem o conteúdo). |

Desde o `sql/051`, `senha_pedir` e `senha_nova` valem também para a pessoa da equipe: a primeira senha dela pede o "li os
Termos" (fica no registro como `termos_ciente`, não em `aceites_documentos`, porque quem contrata é a clínica), não troca
o token do painel e avisa no Telegram "uma pessoa da equipe criou a senha". Para a equipe, `termos_estado` não deixa
nada pendente (nem grava o aceite tácito) e `termos_aceitar` é recusado.

Limites: 5 tentativas erradas do mesmo IP em 15 minutos bloqueiam o IP por 15 minutos; códigos: 1 por minuto, 3 por hora
e 10 por dia por pessoa, 10 por hora por IP. O 29 não guarda execuções; os e-mails vão só para o e-mail que está no banco.
O navegador guarda a sessão só na aba (`sessionStorage`) e a lembrança no aparelho (`localStorage`), nada mais.

**Registro das ações (#102, `sql/045`).** Além das entradas (29), cada ação do painel entra no `painel_registro` pela
`rx_painel_acao`, num ramo à parte que não atrasa a resposta: no 24 (tudo o que abre, muda, exclui ou mostra um paciente;
as listas da agenda, de pacientes, os indicadores e a assinatura não entram), no 12 (`integracao_conectar`,
`integracao_configurar`, `integracao_sincronizar`…), no 23 (`conexao_qr`, `conexao_testar`, `conexao_whatsapp`, só pelo
painel) e no 32 (`asaas_conectar`, `asaas_desconectar`). Fica a clínica, a pessoa (quando entrou com e-mail e senha), por
onde veio (`sessao`, `link`, `assistente` ou `api`), o papel de quem fez (`dono` ou `equipe`; pelo link antigo, `dono`;
desde o `sql/051`, ajuste 3 do Jean), o IP e o navegador. Só o nome da ação: nada do que foi visto ou
digitado, nenhum dado de paciente. O 03 apaga depois de 12 meses (`rx_painel_limpar`). O dono vê em Conta › Acessos recentes
(DEC-136, sem o IP) e a RXSync na ficha da Central › Histórico do painel (com o IP).

## Equipe e o que só o dono faz (DEC-115, `sql/051`)

```mermaid
flowchart LR
  E([pessoa da equipe]) --> W[12, 23, 24, 32]
  W -->|rx_painel_pode| B{rx_painel_acao_nivel}
  B -->|todos| OK[faz]
  B -->|dono| NAO[recusa: só o dono]
  W -->|24 salvar| G[rx_painel_cadastro_gravar]
  G -->|campos do dono mudados| NAO
  E --> W29[29] -->|equipe, exclusão, baixar dados, aceitar Termos| NAO
```

| Só o dono | Onde |
|---|---|
| Plano e pagamento (`assinatura_*`) e o link de conexão do WhatsApp (`conexao_pedir`) | 24 |
| O código para conectar o WhatsApp (`conexao_qr`, pelo painel) | 23 |
| Conectar e desconectar o Asaas da clínica (`asaas_conectar`, `asaas_desconectar`) | 32 |
| Equipe, cancelar e excluir a conta, "Baixar meus dados", aceitar os Termos | 29 |
| No "Salvar": Conta › Contato e responsável técnico (`email`, `telefone`, `numero_reserva`, `resp_tecnico_*`) e Conta › Assistente de gestão (`assistente_dono_ativa`, `dono_whatsapp`, `dono_pode_editar`, `briefing_*`) | 24 (`rx_painel_pode` e, de novo, `rx_painel_cadastro_gravar`) |

Todo o resto (agenda, pacientes, configurações da assistente, resultados, integração da agenda, testar o WhatsApp, a
situação do Asaas) a equipe pode. Vale para todos os planos (nunca pelo nome do plano, DEC-063). O `abrir` devolve
`papel` (`dono` ou `equipe`) para a página esconder o que é só do dono; quem recusa é o banco. Ação nova do painel
precisa entrar na lista `rx_painel_acao_nivel` (o `verificar.mjs` acusa; fora da lista = só o dono).

## Exclusão da conta (DEC-114, `sql/051`)

```mermaid
flowchart TD
  D([dono: Cancelar e excluir a conta]) -->|29 conta_exclusao_pedir| L[Link no e-mail do dono<br/>24 horas, uma vez só]
  L --> V[conta-excluir.html<br/>conta_exclusao_ver: só mostra]
  V -->|Confirmar: conta_exclusao_confirmar| K{caso}
  K -->|mensal no ar| M[cancelar_em = hoje + 30<br/>o 31 encerra; dados em +15]
  K -->|anual| A[pedido para a equipe<br/>cláusula 18.4]
  K -->|sem go-live| S[encerra hoje; Asaas pela fila do 31<br/>até 7 dias do aceite: devolução]
  K -->|teste| T[Teste encerrado hoje<br/>o 25 apaga em +15]
  K -->|interna| I[simulado]
```

A prova (`conta_exclusoes`: quem pediu, para onde foi o link, IP e navegador do pedido e da confirmação, o caso e as
datas) fica depois de os dados serem apagados e sai 5 anos depois do fim do contrato (`rx_painel_limpar`). O e-mail de
confirmação vai para o e-mail do cadastro (cláusula 21.4); o aviso vai para o Telegram em Clientes.

## Segurança da página (PR A da #191, `rxsync` #78)

- O `autoedicao.html` tem uma regra de segurança (CSP) que só deixa rodar os scripts do próprio site (conferidos por
  uma impressão digital, `sha256`) e só deixa a página falar com o n8n. Os estilos que estavam escritos em cada
  elemento viraram classes (`ex-*`), para a regra não precisar abrir exceção.
- A regra mora num lugar só, o `scripts/csp.mjs` do `rxsync` (a lista das páginas e a regra de cada uma); o
  `verificar_site.mjs` acusa se a página mudar sem a regra acompanhar.
- O `scripts/painel_csp.mjs` abre o painel num navegador de teste e confere que nada é bloqueado: o QR do WhatsApp
  (inventado), os downloads ("Baixar meus dados", modelos de planilha) e a prévia da importação.
- Os testes de tela (`scripts/testes_tela.mjs`, job "Testes de tela" do `conferir.yml`) rodam em todo PR do site, com
  o n8n simulado e só dados inventados; o tempo de espera da entrada subiu para 30 s, e o botão "Abrir Água" da
  demonstração foi corrigido no mesmo PR.

## Pontos de atenção

Só anotações. (O antigo ponto 6, "a página decide pelo nome do plano", saiu: desde o PR #43 do
site, o `autoedicao.html` trava e destrava cada recurso pelo `recursos` do `abrir`, DEC-063. O antigo ponto 8, "o chat do
painel age como dono", saiu com a DEC-119: o 13 passa ao 24 a sessão de quem conversa, sem o token.)

1. **Médico cadastrado não liga mais a agenda por médico** (DEC-103, #77). O botão "Agenda por médico" (`func_medicos`,
   Funções da assistente, Gestão) é quem liga; com médico cadastrado e o botão desligado, o bloco Médicos avisa. As
   clínicas que já usavam médicos foram ligadas pelo `sql/047`.
2. **Nota mínima da pesquisa sem tela.** `pesquisa_nota_minima` (8, 9 ou 10) é lida pelo 10 e aceita pelo 24 e pela
   API, mas o painel não tem o campo: na prática fica sempre 9.
3. **`func_empilhamento` fica em Horários, não em Funções.** É o único `func_*` fora da tela "Funções da assistente".
4. **Uma tela, vários workflows.** O painel conversa com seis endpoints (29, 24, 13, 12, 23 e 32); quem mexe numa tela
   precisa saber qual workflow responde. Desde a DEC-097, todos (menos o 29) acham a clínica pela `rx_painel_token`
   (a sessão do cabeçalho `x-rxsync-painel`, ou o token do link antigo); um endpoint novo do painel precisa fazer o mesmo
   (o `verificar.mjs` confere os cinco de hoje).
5. **O assistente de gestão no Essencial** é barrado duas vezes: no navegador (aviso) e no 13 (recusa). O servidor é
   quem vale.
6. **O link antigo (`?t=`) ainda abre o painel** (transição da DEC-097) enquanto a chave `painel_link_antigo` estiver
   SIM (DEC-137, `sql/060`). Quando as clínicas que ainda usam o link tiverem criado a senha (o Telegram avisa "criou a
   senha"), o Jean desliga a chave na Central (J-23) e só a sessão abre. Desde o PR B da #191 (DEC-148), desligar não
   para mais o assistente do dono pelo WhatsApp nem a API do Enterprise: os dois usam um código de uso único. A faixa "Crie sua senha" da página sai no PR do
   site seguinte. Desde o PR B da #191, quando a equipe pede o link de pagamento e ele não sai (sem conversa no
   WhatsApp ou o Asaas recusou), o 24 solta a reserva na hora (`rx_pagamento_equipe_soltar`, `sql/062`, item 2 da #139):
   o botão "Enviar link agora" volta a funcionar sem esperar.
7. **Uma pessoa, uma clínica.** O e-mail de entrada é único em todo o sistema (DEC-115): quem trabalha em duas clínicas
   precisa de um e-mail para cada. O campo `usuarios_painel` da Conta continua só um texto (não dá acesso a ninguém).

**Auditoria "pente fino" de 19/10/2026** (cruzamento de 20/10/2026, [`docs/auditorias/`](../auditorias/LEIA-ME.md), DEC-118):
- Saíram em 22/10/2026 (DEC-136): o painel sem botão de pausar (N-11, #183) e o registro sem tela (N-14, #184).
- Desde o `sql/059` (N-03, DEC-134), o 03 apaga quem saiu da equipe 30 dias depois da remoção e o convite 7 dias depois de vencer (com sessões, lembranças e desafios); o `painel_registro` guarda só o número da pessoa.
- Desde o PR 1 de 22/10/2026 (C-05, DEC-139), o "Salvar" recusa e-mail inválido e grava os telefones só com dígitos, como a Central.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-012](../decisoes.md#dec-012) · Tudo configurável; função nova entra desligada
- [DEC-023](../decisoes.md#dec-023) · Botões do Lote 6 desligados, só no Gestão, com aviso
- [DEC-024](../decisoes.md#dec-024) · SAIR e "não contatar"
- [DEC-025](../decisoes.md#dec-025) · Pesquisa de satisfação
- [DEC-034](../decisoes.md#dec-034) · Números da equipe
- [DEC-036](../decisoes.md#dec-036) · Juntar e editar pacientes
- [DEC-037](../decisoes.md#dec-037) · Excluir paciente a pedido
- [DEC-040](../decisoes.md#dec-040) · Importação de pacientes por planilha
- [DEC-043](../decisoes.md#dec-043) · Avisos do painel no Telegram
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-091](../decisoes.md#dec-091) · Link de pagamento fixo, marcação de "paga" e filtro de não pagas
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-093](../decisoes.md#dec-093) · Importação da agenda por planilha, no molde da DEC-040
- [DEC-099](../decisoes.md#dec-099) · Link de pagamento para a consulta marcada pela equipe, só quando ela pede
- [DEC-094](../decisoes.md#dec-094) · Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-102](../decisoes.md#dec-102) · Plano numa regra só (rx_plano): vazio ou desconhecido é Essencial; descer desliga os botões do Gestão
- [DEC-103](../decisoes.md#dec-103) · Botão "Agenda por médico": o modo médicos só liga com ele; quem já usava foi ligado
- [DEC-107](../decisoes.md#dec-107) · Termos novos para quem já é cliente: aceite no painel, com data e IP
- [DEC-113](../decisoes.md#dec-113) · Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite
- [DEC-114](../decisoes.md#dec-114) · Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados"
- [DEC-115](../decisoes.md#dec-115) · Equipe no painel: até 3 pessoas, e o que só o dono faz, conferido no banco
- [DEC-119](../decisoes.md#dec-119) · Webhook do Chatwoot assinado (observar → recusar), dono conferido no Chatwoot e chat do painel com a sessão de quem conversa
- [DEC-148](../decisoes.md#dec-148) · Entre os workflows, um código de uso único pedido ao banco; a IA nunca escolhe a clínica; sai a entrada "ações" do 13
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor
