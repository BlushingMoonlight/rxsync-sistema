# Painel de autoedição (`autoedicao.html`)

[← Mapa](README.md)

O painel da clínica, no site (`autoedicao.html?t=<token_autoedicao>`). Cada tela, cada ação e o endpoint do n8n que ela
chama. Quase tudo vai para o workflow 24 (`/autoedicao`), sempre com `{acao, token, dados}` e o cabeçalho
`x-rxsync-origem`; a clínica é descoberta pelo token, nunca por um dado do navegador.

| Endpoint | Workflow | Usado em |
|---|---|---|
| `/autoedicao` | 24 | Todas as telas (abrir, salvar, agenda, pacientes, resultados, assinatura, reenviar o link) |
| `/assistente-dono` | 13 | O chat do assistente de gestão |
| `/integracao-agenda` | 12 | Agenda › Integração |
| `/pagamento-clinica` | 32 | Agenda › Horários › Pagamento › Asaas da clínica (situação, conectar, desconectar; DEC-092) |
| `/conectar` | 23 | Assistente › Testar e Conta › WhatsApp (testar e voltar ao WhatsApp), com o token do painel (DEC-094; antes, o `token_conexao` que vinha no `abrir`) |

## Áreas e endpoints

```mermaid
flowchart LR
  P([autoedicao.html]) --> H[Hoje]
  P --> A[Agenda]
  P --> PA[Pacientes]
  P --> AS[Assistente]
  P --> R[Resultados]
  P --> C[Conta]
  H & A & PA & AS & R & C --> W24[24 /autoedicao]
  A -->|Integração| W12[12 /integracao-agenda]
  AS & C -->|testar, WhatsApp| W23[23 /conectar]
  P -->|chat| W13[13 /assistente-dono]
```

| Origem | Destino | O que passa |
|---|---|---|
| Abrir o painel | 24 `abrir` | Os campos editáveis, os dados só de leitura (plano, valor, contrato), os limites do plano e `recursos` (o que vale para a clínica pela `rx_recursos`, com as liberações; DEC-063). A página usa `recursos` para mostrar ou travar cada recurso do Gestão (vitrine, avisos, campos, médicos, pré-consulta, pacientes, assistente de gestão); sem `recursos`, volta à regra antiga pelo nome do plano. |
| Sem token no endereço | 24 `reenviar` | O e-mail digitado; o 24 manda o link do painel para o e-mail do cadastro. Limite (DEC-094, `rx_painel_reenvio`): 1 por minuto, 3 por hora e 10 por dia, por clínica e por IP; passou do limite da clínica, a resposta é a mesma de sempre (o e-mail só não sai); passou do limite do IP, a página pede para esperar. Sem o IP de quem pediu (`sql/041`), só o limite da clínica vale, e sai um aviso por dia em Alertas (nó **Notificar (reenvio sem IP)**). |
| Hoje, Agenda, Pacientes, Resultados, Conta | 24 | As ações abaixo. |
| Agenda › Integração | 12 | `status`, `conectar`, `configurar`, `atualizar_opcoes`, `sincronizar`, `desconectar`. |
| Assistente › Testar e Conta › WhatsApp | 23 | `testar` (confirmação se o WhatsApp está no ar) e `whatsapp` (voltar a atender pelo WhatsApp). Antes de testar, salva o que estiver pendente. |
| Chat (botão do assistente) | 13 | A mensagem e as 12 últimas do chat. Depois da resposta, o painel recarrega a agenda, a grade e os resultados. |

## Hoje

| Ação na tela | Chama | O que faz |
|---|---|---|
| Abrir a área | `agenda_listar`, `agenda_documentos` (24) | Consultas de hoje e documentos recebidos. |
| Pedir ajuda com a agenda | `salvar` com `pedir_ajuda_agendamento` (24) | Avisa a RXSync em Suporte. |

## Agenda

```mermaid
flowchart LR
  A[Agenda] --> L[Consultas<br/>lista e calendário]
  A --> HO[Horários]
  A --> E[Espera]
  A --> D[Documentos]
  A --> I[Integração]
  A --> IM[Importar agenda]
  HO --> G[Grade]
  HO --> M[Médicos e tipos]
  HO --> Q[Perguntas antes<br/>de agendar]
  HO --> F[Feriados]
  HO --> LK[Link de agendamento<br/>e regras]
  HO --> PG[Pagamento]
```

| Tela | Ação na tela | Chama (workflow 24, salvo indicação) | Tabelas e funções |
|---|---|---|---|
| Consultas | Ver lista e calendário | `agenda_listar` | `agendamentos`, `pacientes`, `respostas_preconsulta` |
| Consultas | Nova consulta / editar | `agenda_criar`, `agenda_editar` | `agendamentos`, `pacientes` (acha ou cria), `rx_na_grade`, `rx_ocupado`, `rx_medico_agenda`, `rx_tel_conversou_em` |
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
| Horários › Pagamento | Asaas da clínica: situação, conectar (chave + "li e concordo" dos Termos v4) e desconectar (DEC-092) | 32: `situacao`, `conectar`, `desconectar` | `integracoes_pagamento`, `aceites_documentos` (a chave nunca volta ao navegador) |
| Horários › Médicos | Valor de cada tipo de consulta (cobrado pelo Asaas; DEC-092) | `agenda_tipo_salvar` | `tipos_consulta.valor` |
| Horários › Perguntas | Listar, criar, editar, ativar/desativar | `agenda_preconsulta_listar`, `agenda_pergunta_salvar`, `agenda_pergunta_ativo` | `perguntas_preconsulta` (só fora do Essencial) |
| Horários › Feriados | Ver e salvar cidade, facultativos e exceções | `agenda_feriados_ver`, `agenda_feriados_salvar` | `feriados_config`, `feriados_regras`, `pascoa` (lista de municípios em `assets/municipios/`) |
| Horários › Link | Link de agendamento do sistema da clínica | `salvar` | `cadastro.link_agendamento*` (a IA passa a mandar o link em vez de marcar) |
| Espera | Ver a lista de espera | `agenda_fila` | `fila_espera` |
| Documentos | Ver e excluir documentos lidos | `agenda_documentos`, `agenda_documento_excluir` | `documentos_recebidos` |
| Importar agenda | Prévia e gravação da planilha (lotes de 500), com a escolha do lembrete das futuras e o relatório de conflitos e erros em CSV gerado no aparelho (todos os planos; DEC-093) | `agenda_importar` | `rx_agenda_importar`: o arquivo é lido no aparelho; só data, hora, fim ou duração, nome, telefone, serviço, médico, tipo, código de origem, cancelada e paga são enviados |
| Importações da agenda | Ver e desfazer (até 7 dias) | `agenda_importacoes`, `agenda_importacao_desfazer` | `importacoes_agenda`, `rx_agenda_importacao_desfazer` |
| Integração | Conectar o Reservio e escolher serviço e profissional | 12: `status`, `conectar`, `configurar`, `atualizar_opcoes`, `sincronizar`, `desconectar` | `integracoes_agenda`, `agendamentos`, `grade_horarios` |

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
| Funções da assistente | os `func_*` (menos `func_medicos` e `func_empilhamento`), `retorno_prazo_dias`, `reativacao_dias`, `relac_limite_dia` | `salvar` (o 24 recusa ligar o que é do Gestão quando o recurso não vale para a clínica pela `rx_recursos`) |
| Limites | `restricoes`, `nunca_dizer`, `numeros_sem_ia` | `salvar` |
| Informações extras | `catalogo_de_vendas` (500 / 2.000 / 10.000 letras, pelo plano, ou o `limite_info_extra` da clínica) | `salvar` |
| Testar a assistente | — | `salvar` (pendentes) e 23 `testar` |

## Resultados

| Ação na tela | Chama | O que faz |
|---|---|---|
| Abrir a área / trocar o período | `indicadores` (24) | Conversas (relatório do Chatwoot), consultas pela IA e pela equipe, taxa de agendamento, confirmações, cancelamentos, fila, uso do mês. As consultas importadas não contam como marcadas no período, e as que já tinham passado na importação ficam fora (DEC-093). |
| Avaliações | `agenda_avaliacoes` (24) | Notas e comentários da pesquisa de satisfação. |

## Conta

| Tela | Ação na tela | Chama | O que faz |
|---|---|---|---|
| Plano e pagamento | Abrir | `assinatura_ver` (24) | Plano, valor, situação, cobranças do Asaas. |
| Plano e pagamento | Trocar de plano | `assinatura_trocar_plano` (24) | Muda `plano`, `valor_mensal` e a assinatura no Asaas; e-mail e aviso em Financeiro. |
| Plano e pagamento | Pagar o teste agora | `assinatura_pagar_teste` (24 → 30 `/cobrar-agora`) | Cria a cobrança na hora. |
| Plano e pagamento | Pedir mudança de ciclo ou plano | `assinatura_pedido` (24) | Pedido para a equipe (Financeiro). |
| Plano e pagamento | Cancelar / desistir do cancelamento | `assinatura_cancelar`, `assinatura_desistir` (24) | Mensal: `cancelar_em` com aviso de 30 dias (o 31 executa). Anual: vira pedido para a equipe. |
| WhatsApp da clínica | Reconectar | `conexao_pedir` (24, `rx_conexao_pedir`) | Pede um link de conexão novo (o anterior para), que vale 4 horas, e abre o `conectar.html` com ele (23). O QR só aparece com o WhatsApp desconectado (DEC-094). |
| WhatsApp da clínica | Testar / voltar ao WhatsApp | 23 `testar`, `whatsapp`, com o token do painel | Troca a caixa que a IA atende (teste no site ou WhatsApp). |
| Contato e responsável técnico | `email`, `telefone`, `numero_reserva`, `resp_tecnico_*`, `usuarios_painel`, `sistema_gestao` | `salvar` (24) | Mudar o e-mail atualiza o cliente no Asaas. |
| Assistente de gestão | `assistente_dono_ativa`, `dono_whatsapp`, `dono_pode_editar`, `briefing_horario`, `briefing_dias` | `salvar` (24) | Liga o assistente do dono e o resumo do dia (só fora do Essencial). |
| Dados do contrato | — | (vem no `abrir`) | Só leitura. |

## Pontos de atenção

Só anotações; nada foi corrigido. (O antigo ponto 6, "a página decide pelo nome do plano", saiu: desde o PR #43 do
site, o `autoedicao.html` trava e destrava cada recurso pelo `recursos` do `abrir`, DEC-063.)

1. **O botão "Agenda por médico" não existe e a coluna não é lida.** `func_medicos` foi criada no `sql/010` como
   "entra desligado, só vale no Gestão", e o 24 confere o plano ao salvar, mas nenhuma tela mostra o botão e nenhum
   workflow nem função lê a coluna. Desde o `sql/012`, o modo médicos liga sozinho quando a clínica (fora do Essencial e
   sem Reservio) cadastra o primeiro médico. O `docs/projeto-1-gestao-inteligente.md` diz que "toda função nova entra
   desligada" e "cada item liga e desliga".
2. **Nota mínima da pesquisa sem tela.** `pesquisa_nota_minima` (8, 9 ou 10) é lida pelo 10 e aceita pelo 24 e pela
   API, mas o painel não tem o campo: na prática fica sempre 9.
3. **`func_empilhamento` fica em Horários, não em Funções.** É o único `func_*` fora da tela "Funções da assistente".
4. **Uma tela, vários workflows.** O painel conversa com cinco endpoints (24, 13, 12, 23 e 32); quem mexe numa tela
   precisa saber qual workflow responde. Desde a DEC-094 todos usam o mesmo token (`token_autoedicao`); o `token_conexao`
   só aparece no link de 4 horas que o "Reconectar" pede (desde o `sql/041`, o `abrir` não o devolve mais).
5. **O assistente de gestão no Essencial** é barrado duas vezes: no navegador (aviso) e no 13 (recusa). O servidor é
   quem vale.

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
- [DEC-094](../decisoes.md#dec-094) · Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel
