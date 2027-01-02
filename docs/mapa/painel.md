# Painel da clínica (`/painel/`)

[← Mapa](README.md)

O painel da clínica, no site (`rxsync.com.br/painel/`, montado de `painel/fonte/` pelo `scripts/montar/painel_montar.mjs`).
Cada tela, cada ação e o endpoint do n8n que ela chama, com os nomes e os lugares do painel novo (DEC-156; o desenho,
os moldes e o dicionário de nomes ficam no [painel-novo.md](painel-novo.md)). Desde a DEC-097, a entrada é com **e-mail + senha + código no e-mail** (workflow 29); a sessão vai no cabeçalho
`x-rxsync-painel` de todos os pedidos. Quase tudo vai para o workflow 24 (`/autoedicao`), com `{acao, dados}` e o
cabeçalho `x-rxsync-origem`; a clínica é descoberta só pela sessão, na `rx_painel_token`, nunca por um dado do navegador. O link que entrava
sem senha, com o token no endereço (`?t=`), acabou no `sql/100` (DEC-212): o token não é mais lido em lugar nenhum.

**O painel antigo saiu por inteiro (DEC-213, par 2 da #268):** a página de passagem não existe mais (quem tiver o endereço de antes guardado cai na página "não encontrada" do site, que leva a "Entrar no painel da clínica"); o `?t=` de um link de antes não é lido (a entrada abre normal, sem aviso); e as assinaturas antigas das funções, com o token, foram apagadas no `sql/101`. Continuam, porque são do painel de hoje: o endereço `/webhook/autoedicao` do workflow 24 e a coluna `chave_interna` (a chave interna da clínica).
(os e-mails, os favoritos e o atalho na Tela de Início continuam abrindo; `#agenda/integracao` e `#pacientes/editar`
chegam ao lugar novo). Os endpoints, as ações e o contrato com o servidor são os mesmos do painel antigo; esta página
usa os nomes do painel novo desde o pente fino de 26/10/2026.

| Endpoint | Workflow | Usado em |
|---|---|---|
| `/painel-entrada` | 29 | A entrada: e-mail e senha, código, criar e trocar a senha, aparelho lembrado, sair (DEC-097); desde o `sql/051`, Conta › Pessoas › Equipe (DEC-115), o pedido de exclusão da conta e "Baixar meus dados" (DEC-114), e a página `conta-excluir.html` (o link do e-mail) |
| `/autoedicao` | 24 | Todas as telas (abrir, salvar, agenda, pacientes, resultados, assinatura) |
| `/assistente-dono` | 13 | O chat do assistente de gestão |
| `/integracao-agenda` | 12 | Agenda › Ajustes da agenda › Integração e planilhas › Reservio |
| `/pagamento-clinica` | 32 | Agenda › Ajustes da agenda › Receber dos pacientes › Asaas da clínica (situação, conectar, desconectar; DEC-092) |
| `/conectar` | 23 | "Testar a assistente" (no alto do Assistente) e Conta › Assinatura e WhatsApp › WhatsApp da clínica (testar, voltar ao WhatsApp e, com a sessão, o "Reconectar" com o código na tela; DEC-094 e DEC-097) |

## Áreas e endpoints

```mermaid
flowchart LR
  P([/painel/]) -->|entrar, senha, sair| W29[29 /painel-entrada]
  P --> H[Hoje]
  P --> A[Agenda]
  P --> PA[Pacientes]
  P --> AS[Assistente]
  H --> R[Resultados]
  P --> C[Conta]
  H & A & PA & AS & R & C --> W24[24 /autoedicao]
  A -->|Ajustes da agenda › Integração e planilhas| W12[12 /integracao-agenda]
  A -->|Ajustes da agenda › Receber dos pacientes| W32[32 /pagamento-clinica]
  AS & C -->|testar, WhatsApp, Reconectar| W23[23 /conectar]
  P -->|chat| W13[13 /assistente-dono]
```

| Origem | Destino | O que passa |
|---|---|---|
| Abrir o painel | 24 `abrir` | Os campos editáveis, os dados só de leitura (plano, valor, contrato), os limites do plano e `recursos` (o que vale para a clínica pela `rx_recursos`, com as liberações; DEC-063). A página usa `recursos` para mostrar ou travar cada recurso do Gestão (vitrine, avisos, campos, médicos, perguntas antes de agendar, pacientes, assistente de gestão); sem `recursos`, a tela não trava nada e quem recusa é o servidor (o painel novo não olha o nome do plano). |
| Entrada (sem sessão) | 29 | Ver a seção **Entrada** abaixo. O `reenviar` do 24 (recuperar o link por e-mail), que só o painel de antes chamava, saiu no `sql/100` (DEC-212), com a `rx_painel_reenvio` e a tabela `painel_reenvios`. |
| Resposta com `entrar: true` (12, 13, 23, 24, 32) | — | A sessão venceu: a página apaga a sessão e volta para a entrada. |
| Hoje, Agenda, Pacientes, Resultados, Conta | 24 | As ações abaixo. |
| Agenda › Ajustes da agenda › Integração e planilhas › Reservio | 12 | `status`, `conectar`, `configurar`, `atualizar_opcoes`, `sincronizar`, `desconectar`. |
| "Testar a assistente" e Conta › Assinatura e WhatsApp › WhatsApp da clínica | 23 | `testar` (confirmação se o WhatsApp está no ar) e `whatsapp` (voltar a atender pelo WhatsApp). Antes de testar, salva o que estiver pendente. |
| Chat (o balão no canto de baixo, em todos os planos, DEC-326) | 13 | A mensagem e as 12 últimas do chat, com a sessão de quem conversa (cabeçalho `x-rxsync-painel`). O 13 repassa a sessão ao 24, sem o token (DEC-119): a pessoa da equipe tem no chat o mesmo papel que na tela ("só o dono" em Conta › Plano e pagamento e nos campos do dono), e o registro grava a pessoa (`via: assistente`). Depois da resposta, o painel recarrega a agenda, a grade e os resultados. |

- **Aparência da entrada (DEC-203):** o mesmo layout no painel e na Central (`assets/ancora/entrada.css` do site): logo e
  nome no alto, campos de 48 px com o rótulo em cima, "Mostrar"/"Esconder" na senha, o erro acima do botão (fundo, ícone e
  palavra), o botão "Entrando…" e, no celular, o cartão no alto. A forma de entrar não muda.
- **Peças comuns com a Central (DEC-510):** botão, etiqueta, campo, estado vazio e o passar do mouse vêm do
  `assets/ancora/paineis.css` do site, lido depois do `entrada.css` e antes do estilo do painel, que escreve só a
  diferença. Números de largura fixa só nas colunas e nos números que mudam (hora, valor, contador).

## Hoje

| Ação na tela | Chama | O que faz |
|---|---|---|
| Abrir a área | `agenda_listar`, `agenda_documentos`, `agenda_chamados` (24) | A faixa de estado, os primeiros passos (só no começo), "Precisa de você" (desde o `sql/067`, S3: primeiro os pacientes que pediram uma pessoa ou tiveram urgência nas últimas 48 horas, com "Abrir no WhatsApp" e "Resolvido", `agenda_chamado_resolver`; desde o `sql/074`, também a hora em que a assistente volta a responder a conversa, `volta_em`, ou "a assistente continua respondendo", e o chamado sai sozinho quando a equipe responde o paciente; depois as consultas novas para ver, as não pagas, com o link de pagamento ligado, as consultas futuras sem telefone, DEC-329, as dos próximos 3 dias que ficam sem lembrete, DEC-470, e os documentos dos últimos 7 dias), as consultas de hoje (com "confirmou presença" e quem marcou), "Amanhã: N consultas" e 3 números do mês com "Ver resultados". |
| Estado da assistente (no cabeçalho de todas as telas, tocável, e a faixa abaixo dele) | `abrir` (24, `situacao`, `no_ar`, `dias_restantes`) e 29 `assistente_estado` | Conectado, pausada, em teste grátis, falta conectar, teste encerrado ou suspensa, com a ação certa (Testar, Conectar, Continuar, Pagar agora). |
| Consultas novas para ver | — (leva à Agenda, visão Consultas em lista, filtro Novas) | — |
| Não pagas | `agenda_listar` com `nao_pagas` | Leva à Agenda em lista, filtro "Não pagas". |
| Sem telefone | `agenda_listar` com `sem_telefone` | "N consultas sem telefone" (as futuras confirmadas sem telefone, só quando há alguma; DEC-329). Leva à Agenda em lista, filtro "Sem telefone". |
| Sem lembrete | `agenda_listar` com `sem_lembrete` | "N consultas sem lembrete", "A equipe precisa lembrar": as dos próximos 3 dias de pacientes que nunca conversaram com a clínica no WhatsApp (o lembrete só vai a quem já conversou, Termos 10.5; DEC-470). Só quando há alguma. Leva à Agenda em lista, filtro "Sem lembrete". |
| Amanhã | `agenda_listar` | "Amanhã: N consultas, M sem confirmar" (DEC-597). Leva à Agenda em lista, filtro "Sem confirmar". |
| Documentos recebidos | — (leva à Agenda, visão Documentos) | — |
| Abrir uma consulta de hoje | — (leva à Agenda, visão Dia, com a consulta aberta) | — |
| ~~Retomar~~ (saiu, DEC-334) | — | O painel não retoma; a pausa de propósito só a Central desfaz. |
| Ver resultados | — (leva a Resultados) | — |

## Agenda

```mermaid
flowchart LR
  A[Agenda] --> L[Consultas<br/>lista e calendário]
  A --> E[Lista de espera]
  A --> D[Documentos]
  A --> HO[Ajustes da agenda]
  HO --> G[Horários de<br/>atendimento]
  HO --> RG[Regras da agenda]
  HO --> M[Médicos e tipos]
  HO --> Q[Perguntas antes<br/>de agendar]
  HO --> F[Feriados]
  HO --> PG[Receber dos pacientes<br/>e Asaas da clínica]
  HO --> I[grupo Integração e planilhas, na própria tela]
  HO --> AJ[Pedir ajuda<br/>para configurar]
  I --> RS[Reservio]
  I --> LK[Link de agendamento<br/>do seu sistema]
  I --> IM[Importar agenda<br/>e Importações]
```

A Agenda tem 3 visões do mesmo conteúdo: Consultas, Lista de espera e Documentos. Em Consultas: Lista, Dia, Semana e
Mês, Anterior, Hoje e Próximo, os filtros Todos, Novas, Próximas, Passadas, Canceladas, "Não pagas" e "Sem telefone" (na Lista; este só com alguma, DEC-329), o
filtro por médico (só com a Agenda por médico), "+ Nova consulta" e, no ⋯ Mais, "Bloquear horário" e "Exportar para
Google Agenda, Outlook ou iPhone" (as canceladas ficam no filtro Canceladas, DEC-273). A consulta abre numa folha (celular) ou ao lado da lista (iPad
deitado e computador). **Bloquear horário** é um botão próprio, mas no servidor continua sendo uma consulta com
`BLOQUEIO` no Serviço (no modo médicos, sem médico bloqueia todos), pelo mesmo `agenda_criar`. Os ajustes ficam em
Agenda › Ajustes da agenda (um índice com 7 páginas e o "Pedir ajuda para configurar" no fim).

**Arrastar para remarcar (3.14a, DEC-363, DEC-366, DEC-369):** nas visões Dia e Semana, no computador (clicar e arrastar)
e no iPad (segurar meio segundo), a consulta futura anda de 15 em 15 minutos, com os horários livres marcados
(`agenda_livres`; com o Reservio, o 12 `horarios`); o bloqueio não arrasta. Soltar nunca grava: abre a janela "Remarcar
a consulta de (nome)?" com o "de", o "para" e "Avisar o paciente no WhatsApp" marcado, com o texto
(`agenda_aviso_previa`); "Remarcar" é o `agenda_editar` com `avisar_paciente`, e a mensagem rápida "Remarcada para (dia,
hora)" traz "Desfazer" (`desfazer_aviso`), menos com o Reservio. Fora dos livres, a janela diz o motivo ("Esse horário
já tem consulta", ou "É feriado (nome)" quando o servidor responde `fora_da_grade` com `feriado`) e oferece "Permitir
encaixe" (nunca com o Reservio, que mostra até 3 livres perto). O "Remarcar" da consulta abre, em qualquer tela, a folha
"Remarcar (nome)" com 7 dias e os horários livres a um toque; o formulário de antes fica em "Outro dia ou hora à mão".

```mermaid
flowchart TD
  G[Agenda, Dia ou Semana] -->|arrastar| L[livres marcados<br/>agenda_livres ou 12 horarios]
  F[folha da consulta] -->|Remarcar| H[folha Remarcar<br/>horários livres] -->|toque| J
  L -->|soltar| J[janela: de, para,<br/>Avisar o paciente<br/>agenda_aviso_previa]
  J -->|Remarcar| E[24 agenda_editar<br/>avisar_paciente]
  E --> M[Remarcada para... · Desfazer]
  M -->|Desfazer| V[24 agenda_editar<br/>desfazer_aviso]
```

| Tela | Ação na tela | Chama (workflow 24, salvo indicação) | Tabelas e funções |
|---|---|---|---|
| Consultas | Ver lista e calendário (sem período: de ontem em diante, até 2.000, e as 500 passadas mais novas dos últimos 90 dias, DEC-598) | `agenda_listar` | `agendamentos`, `pacientes`, `respostas_preconsulta` |
| Consultas | Nova consulta / editar | `agenda_criar`, `agenda_editar` (os dois recusam o feriado da clínica como o fora da grade: o erro `fora_da_grade` com o nome em `feriado`; o "Permitir encaixe" passa por cima; o editar desde a DEC-366, o criar desde a DEC-370, também pela API e pelo assistente de gestão) | `agendamentos`, `pacientes` (acha ou cria), `rx_na_grade`, `rx_ocupado`, `rx_medico_agenda`, `rx_tel_conversou_em`, `feriado_nome` |
| Consultas | Remarcar com o aviso ao paciente (arrastar para remarcar, 3.14a, DEC-366) | `agenda_editar` com `avisar_paciente: true` (a resposta traz `aviso_paciente`: `agendado`, `id`, `texto`, `sai_em`, `desfazer`, ou o `motivo`); o "Desfazer" é o `agenda_editar` de volta com `desfazer_aviso` (o `id`). Só pelo painel. Com o Reservio, só entra na fila com a reserva lá no horário novo (o 12 sem resposta não deixa; o "Remarcada também no Reservio" deixa). Depois da resposta, o 24 espera 1 minuto ("Esperar 1 minuto"), confere de novo e manda pela conversa do WhatsApp da clínica (Chatwoot, como o link de pagamento da equipe) | `remarcacao_avisos`, `agendamentos.inicio_anterior` e `inicio_mudou_em` (gatilho), `rx_remarcacao_aviso_agendar`, `rx_remarcacao_aviso_desfazer`, `rx_remarcacao_aviso_pegar`, `rx_remarcacao_aviso_marcar`, `uso_mensagens` (`sql/200`) |
| Consultas | Os horários livres de uma consulta (arrastar para remarcar, DEC-366) | `agenda_livres` (`id`, `de` e `ate`, até 14 dias): `{ok, reservio, duracao_min, livres: [{inicio, fim}]}`, todos os dos dias pedidos (sem teto, `sql/201`, DEC-370), de 15 em 15 minutos, na grade, sem conflito, sem feriado, a mesma duração e o mesmo médico; com o Reservio conectado, só `reservio: true` (os livres vêm do 12, `integracao_horarios`). Só leitura, dono e equipe | `rx_remarcacao_livres`, `rx_na_grade`, `rx_ocupado`, `feriado_nome` (`sql/200`; sem o LIMIT no `sql/201`) |
| Consultas | Os horários livres de uma consulta nova (DEC-599) | `agenda_livres` sem `id` (`medico_id`, `minutos` de 5 a 600, `de` e `ate`, até 14 dias): `{ok, reservio, livres: [{inicio, fim}]}`, com as mesmas regras. Só leitura, dono e equipe | `rx_consulta_nova_livres` (`sql/361`) |
| Consultas | A prévia do aviso ao paciente (DEC-366) | `agenda_aviso_previa` (`id` e `inicio`): `{pode_avisar, texto, desfazer}` ou `{pode_avisar: false, motivo}`, a mesma montagem do aviso, sem gravar nada. Só leitura, dono e equipe | `rx_remarcacao_aviso_previa`, `rx_remarcacao_aviso_texto` (`sql/367`, DEC-615), `rx_remarcacao_aviso_motivo` (`sql/200`) |
| Consultas | Nova consulta: "Enviar link de pagamento ao paciente" (desmarcada por padrão; só com `func_pagamento_link` ligado e médico que não está como "paga no consultório"; DEC-099) | `agenda_criar` com `enviar_link` | `rx_pagamento_equipe`, `rx_pagamento_mensagem`, `rx_pagamento_equipe_marcar` (`sql/044`); Chatwoot (a conversa da consulta ou a achada pelo telefone, como o 11); com o Asaas da clínica, o 32 cria o link. A consulta é criada mesmo se o link não for; a tela mostra `pagamento.mensagem`. |
| Consultas | "Enviar link agora" (enquanto `pagamento_link_enviado_em` estiver vazio e a consulta não estiver paga nem cancelada; DEC-099) | `agenda_pagamento_enviar` | As mesmas funções e o mesmo caminho do envio da nova consulta. Trava contra envio duplo: o banco reserva o envio (`pagamento_link_reservado_em`) e o segundo pedido recebe "já está sendo enviado". Sem conversa no WhatsApp da clínica, nada sai e a tela avisa. |
| Consultas | Marcar como vista (abrir a consulta marca) | `agenda_visto` | `agendamentos.visto` |
| Consultas | Ver a conversa (S5, `sql/077`), só leitura, ao tocar | `agenda_conversa` → o 24 lê as mensagens no Chatwoot na hora ("Ler mensagens no Chatwoot", "Montar linha do tempo") | nada (as últimas 20, sem notas internas, só da caixa da clínica; nada fica guardado) |
| Consultas | Marcar como não vista (S10, `sql/066`, DEC-170) | `agenda_visto_desfazer` | `agendamentos.visto` = false (só consulta confirmada, sem bloqueio) |
| Consultas | Marcar como paga / desmarcar (todos os planos, DEC-091) | `agenda_pago` | `rx_agenda_pago` (`agendamentos.pago_em`, `pago_origem` = painel). Só registro: nada cancela sozinho. A lista mostra "Paga", "Paga (remarcada)" ou "Não paga". |
| Consultas | Filtro "Não pagas" | `agenda_listar` com `nao_pagas` | Confirmadas sem pagamento, passadas e futuras (sem período: dos últimos 180 dias em diante), sem bloqueios. |
| Consultas | Filtro "Sem telefone" | `agenda_listar` com `sem_telefone` | As futuras confirmadas sem telefone (vieram da importação), sem bloqueios, até 2.000; só aparece com alguma, com a dica de abrir a consulta e pôr o telefone em "Remarcar" › "Outro dia ou hora à mão" (DEC-329, DEC-369). |
| Consultas | Filtro "Sem lembrete" | `agenda_listar` com `sem_lembrete` | As confirmadas dos próximos 3 dias (as 75 horas do 11) que ficam sem lembrete porque o paciente nunca conversou; fora quem falou com a clínica depois do horário perdido, as marcadas em cima da hora, as que já confirmaram, as sem telefone, as importadas sem lembrete e a clínica com os lembretes desligados; só aparece com alguma, com o motivo no alto (DEC-470). |
| Consultas | Filtro "Sem confirmar" (DEC-597) | `agenda_listar` | As confirmadas de amanhã em que nem o paciente nem a equipe confirmou a presença, sem bloqueios, com "Abrir no WhatsApp" e "Confirmou" na linha. |
| Consultas | "Confirmou" (DEC-597), só na consulta confirmada que ainda não começou; "Desfazer" só o que a equipe marcou | `agenda_presenca` (`valor`: `true` ou `false`) | `agendamentos.presenca_confirmada`, `presenca_em` e `presenca_equipe_em` (nada vai ao paciente; o 11 não manda mais lembrete dela) |
| Consultas | Cancelar, com o motivo opcional (S4, `sql/075`: lista curta e "outro", até 100 letras); na que ainda vai acontecer, a janela traz "Avisar o paciente no WhatsApp", desmarcada e com o texto (DEC-600), ou diz por que ele não é avisado e traz "Abrir no WhatsApp" (DEC-596) | `agenda_cancelar`, com `avisar_paciente: true` para avisar; a prévia é o `agenda_aviso_previa` com `cancelar: true` | `remarcacao_avisos` (o aviso, 1 minuto depois); `agendamentos` (vira vaga para a fila, no 11); `motivo_cancelamento` e `motivo_cancelamento_outro` |
| Consultas | "Chegou" e "Faltou" (S4, `sql/075`), só na consulta confirmada que já começou; desmarcar | `agenda_comparecimento` | `agendamentos.comparecimento` e `comparecimento_em` (nada vai ao paciente) |
| Hoje | Precisa de você › Resolvido (S3, `sql/067`) | `agenda_chamado_resolver` → `rx_chamado_resolver` | `atendimento_chamados.resolvido_em` e `resolvido_por` (a pessoa da sessão) |
| Consultas | Desfazer o cancelamento (S13, `sql/066`, DEC-170) | `agenda_cancelar_desfazer` → `rx_agenda_cancelamento_desfazer` | `agendamentos.status` volta a `confirmado` só com o horário livre (`rx_ocupado`), no futuro, sem a vaga oferecida à lista de espera, sem bloqueio nem Reservio; lembretes, presença e pagamento ficam como estavam; nenhuma mensagem ao paciente; o aviso "agendou" (Enterprise) sai pelo gatilho; a Central › Avisos (Painel) recebe "↩️ Cancelamento desfeito pela equipe" |
| Consultas | Excluir / excluir todas as canceladas | `agenda_excluir` (o "Excluir todas as canceladas" do painel chama este para cada cancelada da lista, desde o pente fino da camada 3), `agenda_excluir_cancelados` (sem uso no painel novo) | `agendamentos` (apaga as respostas da pré-consulta junto) |
| Consultas | Exportar para Google Agenda, Outlook ou iPhone | `agenda_listar` | O arquivo é montado no próprio navegador |
| Ajustes da agenda › Horários de atendimento | Ver e salvar a grade ("Salvar" fixo embaixo) | `agenda_grade_listar`, `agenda_grade_salvar` | `grade_horarios` (com Reservio ligado e horários importados, mostra o aviso da integração). Sem ler a grade, a tela não deixa salvar; a semana sem nenhum horário só é gravada com `confirmar_vazia: true` (a janela do painel), senão o 24 responde `grade_vazia` e nada é apagado (DEC-480) |
| Ajustes da agenda › Regras da agenda | Duração, intervalo, antecedência, janela, fuso, Agrupar pacientes (`func_empilhamento`) | `salvar` (campo a campo) | `cadastro` |
| (qualquer ajuste, pelo assistente de gestão) | DEC-209: o 13 manda o mesmo `salvar` (ou a ação da agenda) depois da proposta confirmada, com `origem: assistente`. O "Validar e montar" recusa de novo os campos que ficam de fora (`FORA_DO_ASSISTENTE`, a lista do `scripts/ajustes_assistente.json`), e o "Montar consulta agenda" nunca muda o link de pagamento do tipo por esse caminho | `salvar`, `faq_salvar`, `agenda_feriados_salvar`, `agenda_medico_*`, `agenda_tipo_*`, `agenda_grade_medico_salvar`, `agenda_pergunta_*` | as mesmas de cada ação; `painel_registro` com `via = assistente` |
| Ajustes da agenda › Médicos e tipos | A chave "Agenda por médico" no topo; listar, adicionar, renomear, remover, liga/desliga por médico (`agendamento` e, desde a DEC-091, `paga_consultorio`: "paciente paga no consultório", não manda link) | `agenda_medicos_listar`, `agenda_medico_salvar`, `agenda_medico_ativo`, `agenda_medico_funcao` | `medicos`, `funcoes_medico`, `rx_modo_medicos` |
| Ajustes da agenda › Médicos e tipos | Tipos de consulta (com o link de pagamento do tipo, opcional) e grade do médico | `agenda_tipo_salvar`, `agenda_tipo_ativo`, `agenda_grade_medico_salvar` | `tipos_consulta`, `grade_medicos` |
| Ajustes da agenda › Receber dos pacientes | Mandar o link depois de marcar, link geral, frase que vai junto, mandar também no lembrete (todos os planos, tudo desligado por padrão; DEC-091) | `salvar` | `cadastro.func_pagamento_link`, `pagamento_link`, `pagamento_texto`, `pagamento_no_lembrete` |
| Ajustes da agenda › Receber dos pacientes | Valor padrão da consulta (DEC-092) | `salvar` | `cadastro.pagamento_valor_padrao` |
| Ajustes da agenda › Receber dos pacientes | Asaas da clínica: situação, conectar (chave + "li e concordo" dos Termos: a versão marcada segue a regra de quem já é cliente, DEC-150) e desconectar (DEC-092, DEC-097) | 32: `situacao`, `conectar`, `desconectar` | `integracoes_pagamento`, `aceites_documentos` (a chave nunca volta ao navegador) |
| Ajustes da agenda › Médicos e tipos | Valor de cada tipo de consulta (cobrado pelo Asaas; DEC-092) | `agenda_tipo_salvar` | `tipos_consulta.valor` |
| Ajustes da agenda › Perguntas antes de agendar | A chave no topo; listar, criar, editar, ativar/desativar | `agenda_preconsulta_listar`, `agenda_pergunta_salvar`, `agenda_pergunta_ativo` | `perguntas_preconsulta` (só fora do Essencial) |
| Ajustes da agenda › Feriados | A chave "Não atender em feriados" (grava o `func_feriados`, a chave única desde o `sql/072`, S12; decisão 7); estado e cidade, facultativos e exceções | `agenda_feriados_ver`, `agenda_feriados_salvar` | `feriados_config`, `feriados_regras`, `pascoa` (lista de municípios em `assets/municipios/`) |
| Ajustes da agenda › Integração e planilhas › Link de agendamento do seu sistema | Ligar o envio do link e o link | `salvar` | `cadastro.link_agendamento_ativo`, `link_agendamento` (a IA passa a mandar o link em vez de marcar) |
| Ajustes da agenda (fim do índice) | Pedir ajuda para configurar | `salvar` com `pedir_ajuda_agendamento` | Avisa a RXSync em Central › Avisos (Suporte). |
| Lista de espera | Ver a lista de espera | `agenda_fila` | `fila_espera` |
| Documentos | Ver e excluir documentos lidos | `agenda_documentos`, `agenda_documento_excluir` | `documentos_recebidos` |
| Ajustes da agenda › Integração e planilhas › Importar agenda | Prévia e gravação da planilha ou do arquivo .ics do Google Agenda, do Outlook ou do Calendário do Mac (lotes de 500), com a escolha do lembrete das futuras e o relatório de conflitos e erros em CSV gerado no aparelho (todos os planos; DEC-093, DEC-328). Do .ics, as colunas já são conhecidas (com a agenda por médico, escolhe o médico e o tipo de todas) e a prévia diz quantas entram sem telefone, sem lembrete, quantos telefones foram descartados e até 5 nomes de exemplo. Da planilha, a coluna do telefone é opcional e a linha sem telefone também entra (DEC-329) | `agenda_importar` | `rx_agenda_importar`: o arquivo é lido no aparelho; só data, hora, fim ou duração, nome, telefone, serviço, médico, tipo, código de origem, cancelada e paga são enviados (do .ics, a descrição e o local do evento ficam no aparelho; sistema `ics`, `sql/174`) |
| Ajustes da agenda › Integração e planilhas › Importações | Ver e desfazer (até 7 dias) | `agenda_importacoes`, `agenda_importacao_desfazer` | `importacoes_agenda`, `rx_agenda_importacao_desfazer` |
| Ajustes da agenda › Integração e planilhas › Reservio | Conectar o Reservio e escolher serviço e profissional | 12: `status`, `conectar`, `configurar`, `atualizar_opcoes`, `sincronizar`, `desconectar` | `integracoes_agenda`, `agendamentos`, `grade_horarios` |

## Pacientes

| Tela | Ação na tela | Chama (`rx_paciente_painel`, pelo 24) | O que faz |
|---|---|---|---|
| Pacientes | Buscar por nome, telefone ou código | `paciente_listar` | Lista paginada, com "+ Novo paciente" (só fora do Essencial; no Essencial, a vitrine do plano). |
| Paciente | Abrir o paciente | `paciente_ver` | Dados, consultas futuras e passadas, "não contatar", de onde veio. |
| Paciente | Criar e editar | `paciente_salvar` | Recusa duplicado (mesmo telefone + nome sem acento); as consultas futuras passam a usar o nome e o telefone novos. |
| Paciente | Não contatar / voltar a receber | `paciente_nao_contatar` | Voltar a receber exige a frase de confirmação. |
| Paciente | Juntar com outro paciente | `paciente_listar`, `paciente_juntar` | `rx_paciente_juntar`; aviso `paciente_juntado` para o Enterprise. |
| Paciente | Excluir (pedido do paciente) | `paciente_excluir` | `rx_paciente_excluir`: recusa com consulta futura; anonimiza as passadas; aviso `paciente_excluido`; desde o `sql/069`, apaga também os chamados de "Precisa de você" do telefone dele (como os documentos: só se nenhum outro paciente usa o telefone). |
| Pacientes › Organizar › Possíveis duplicados | Ver grupos parecidos | `paciente_duplicados` | Pacientes com o mesmo nome sem acento (até 200 grupos), dizendo se o telefone também é o mesmo. |
| Pacientes › Organizar › Importar pacientes | Prévia e gravação da planilha (lotes de 500) | `paciente_importar` | O arquivo é lido no aparelho; só nome, telefone, e-mail, nascimento e observação são enviados. |
| Pacientes › Organizar › Importações | Ver e desfazer (até 7 dias) | `paciente_importacoes`, `paciente_importacao_desfazer` | `importacoes_pacientes`, `rx_importacao_desfazer`. |

## Assistente

O Assistente é um índice (molde D) com o estado no topo (Conectado, Testar) e três grupos: **O que ela sabe**
(Sua clínica; Valores, convênios e regras; Informações extras; Perguntas frequentes: desde o `sql/076`, S2, a lista
inteira se edita e se salva de uma vez, `faq_listar` e `faq_salvar`, até 20 perguntas com 200 e 800 letras), **Como ela fala** (Jeito de conversar, Mensagens automáticas, Limites) e **O que ela pode
fazer** (Urgência e equipe, O que ela faz).

| Tela | Campos | Chama |
|---|---|---|
| O que ela sabe › Sua clínica | `nome_exibicao`, `descricao_curta`, `servicos`, `nao_oferecemos`, `profissionais`, `endereco_atendimento`, `como_chegar` | `salvar` (24), campo a campo, ao sair do campo |
| Como ela fala › Jeito de conversar | `saudacao`, `tom_de_voz`, `horario_funcionamento`, `horario_humano`, `mensagem_fora_horario`, `link_privacidade` | `salvar` |
| O que ela sabe › Valores, convênios e regras | `politica_precos`, `formas_pagamento`, `convenios_parcerias`, `politica_agendamento` | `salvar` |
| O que ela pode fazer › Urgência e equipe | `gatilhos_urgencia`, `resposta_urgencia`, `telefone_urgencia`, `gatilhos_escalonamento`, `whatsapp_alerta`, `pausa_humano_horas` | `salvar` |
| Como ela fala › Mensagens automáticas | `lembrete_horarios`, `pesquisa_ativa`, `pesquisa_horas`, `link_avaliacao_google` | `salvar` |
| O que ela pode fazer › O que ela faz | os `func_*`, cada um com o estado; os que têm o que configurar levam à página deles (a chave fica lá): `func_empilhamento` em Agenda › Ajustes da agenda › Regras da agenda, `func_pagamento_link` em Ajustes da agenda › Receber dos pacientes, `func_medicos` em Ajustes da agenda › Médicos e tipos, `func_preconsulta` em Perguntas antes de agendar, `func_feriados` em Feriados; `retorno_prazo_dias`, `reativacao_dias`, `relac_limite_dia` | `salvar` (o 24 recusa ligar o que é do Gestão quando o recurso não vale para a clínica pela `rx_recursos`) |
| Como ela fala › Limites | `restricoes`, `nunca_dizer`, `numeros_sem_ia` (até 3.000 letras desde a DEC-220; o 24 guarda só os dígitos, separados por vírgula; linha, ponto e vírgula e barra também separam, e cada número precisa do DDD, DEC-553) | `salvar` |
| O que ela sabe › Informações extras | `catalogo_de_vendas` (500 / 2.000 / 10.000 letras, pelo plano, ou o `limite_info_extra` da clínica) | `salvar` |
| Testar a assistente (no topo do Assistente) | — | `salvar` (pendentes) e 23 `testar` |
| ~~Pausar~~ (saiu com a DEC-334, `sql/180`: o painel não pausa nem retoma; o 29 recusa `assistente_pausar` e `assistente_retomar`) — o texto abaixo é o de antes.  Pausar (no topo do Assistente; desde o PR 1 de 22/10/2026, DEC-136) | — | 29 `assistente_estado`, `assistente_pausar`, `assistente_retomar` (dono e equipe). Pausar = `ativo` NAO, como a pausa da Central (cláusula 8.4): a IA, os lembretes (11) e o relacionamento (14) param; as mensagens chegam à equipe. Grava quem pausou (`pausa_painel_em`, `pausa_painel_por`), o registro (`assistente_pausada`, `assistente_retomada`, com a pessoa) e o aviso interno (Painel, só o papel). O painel retoma a pausa que ele mesmo fez e, desde o `sql/165` (DEC-317), a que a Central fez a pedido da clínica (`pausa_pedido_em`); a regra única é a `rx_painel_pode_retomar` (parada, "Ativo", com uma das marcas, sem o contrato encerrado e sem o teste grátis vencido), e o gatilho `cadastro_pausa_limpar` apaga as marcas sempre que a assistente volta. Suspensão, cobrança, congelamento, cancelamento e fim do teste: só a RXSync desfaz. O 29 devolve o `pausa_motivo` (`painel`, `pedido` ou `rxsync`). No painel: em Hoje e em Conta › WhatsApp da clínica, o cartão "A assistente está pausada" (quem pausou, quando, que reconectar não religa) com "Retomar a assistente"; nas outras telas, a faixa "Assistente pausada" no alto; o estado no cabeçalho e o "Pausar" no topo do Assistente, com a confirmação da cláusula 8.4; ao reconectar o WhatsApp com a assistente pausada, a janela "Retomar a assistente?" (nível 2, DEC-317) quando o painel pode retomar; parada pela RXSync, só o texto de que ela continua pausada pela RXSync. Testes: `rxsync-website/scripts/testes/painel_pausa_acessos.mjs` e `painel_pausa_visivel.mjs`. |

## Resultados

| Ação na tela | Chama | O que faz |
|---|---|---|
| Abrir (por "Ver resultados", em Hoje) / trocar o período | `indicadores` (24) | Conversas (relatório do Chatwoot), consultas pela IA e pela equipe, taxa de agendamento, confirmações (só entre as consultas em que o lembrete saiu, DEC-470; sem nenhuma, o número e o gráfico não aparecem), cancelamentos, taxa de faltas (desde o `sql/075`, S4: "Faltou" ÷ "Chegou" mais "Faltou", só entre as consultas marcadas pela equipe), fila, uso do mês. Desde a DEC-603, a tela abre com 4 respostas (o campo `respostas`: as marcadas fora do horário e quem marcou depois de avisado), e o resto fica em dobras. As consultas importadas não contam como marcadas no período, e as que já tinham passado na importação ficam fora (DEC-093). |
| Avaliações | `agenda_avaliacoes` (24) | Notas e comentários da pesquisa de satisfação. |

## Conta

A Conta é um índice com 4 grupos: **Assinatura e WhatsApp** (Plano e pagamento, WhatsApp da clínica), **Pessoas**
(Equipe, Acessos recentes, Assistente de gestão), **Dados e contrato** (Contato e responsável técnico, Dados do contrato,
Baixar meus dados) e **Ajuda** (O que mudou no painel, Falar com a RXSync, Termos, Privacidade); depois Sair e, no fim,
separado, "Cancelar e excluir a conta".

| Tela | Ação na tela | Chama | O que faz |
|---|---|---|---|
| Plano e pagamento | Abrir | `assinatura_ver` (24) | Plano, valor, situação, cobranças do Asaas e, de quem contratou, a Implantação completa (o valor e até quando vai o suporte no WhatsApp, DEC-182; antes do pente fino da camada 1, B-01, os dois saíam sempre vazios). |
| Plano e pagamento | Trocar de plano | `assinatura_trocar_plano` (24) | Muda `plano`, `valor_mensal` (preços da tabela `precos`, #79) e a assinatura no Asaas; e-mail e aviso em Financeiro. Ao descer para o Essencial, o banco desliga os botões do Gestão (DEC-102). |
| Plano e pagamento | Pagar o teste agora | `assinatura_pagar_teste` (24 → 30 `/cobrar-agora`) | Cria a cobrança na hora. |
| Plano e pagamento › Escolher o plano (só a conta em teste sem plano, já no ar; DEC-283) | Ir para o pagamento | `assinatura_escolher_plano` (24 → `rx_conta_pagar`, `sql/137` → 30 `/cobrar-agora`) | O plano, o ciclo, o CPF ou CNPJ, o nome, o CEP e o endereço de quem paga (o CNPJ e o CEP consultados na BrasilAPI pelo navegador) e a Implantação completa. O banco confere de novo (só o dono, só a conta em teste sem plano), grava o valor da tabela `precos` e o 30 cria a cobrança, com o vencimento no último dia do teste. Na conta sem plano, "Mudar de plano" e "Pagar o teste agora" não aparecem. |
| Plano e pagamento | Pedir mudança de ciclo ou plano | `assinatura_pedido` (24) | Pedido para a equipe (Financeiro). |
| Conta (no fim, separado; leva a Plano e pagamento, onde fica o botão que pede) | Cancelar e excluir a conta | 29 `conta_exclusao_pedir` (só o dono) | Desde o `sql/051` (DEC-114): o banco manda um link (24 horas, uma vez só) para o e-mail de entrada do dono. A confirmação é na página `conta-excluir.html` (ver **Exclusão da conta** abaixo). O `assinatura_cancelar` do 24 só responde "atualize a página" (para quem ainda tinha a página antiga aberta). |
| Plano e pagamento | Desistir do cancelamento | `assinatura_desistir` (24) | Mensal: apaga o `cancelar_em` até a data. |
| WhatsApp da clínica | Reconectar | 23 `qr` e `status`, com a sessão (DEC-097) | O código aparece na própria tela, só com o WhatsApp desconectado; a página confere a situação a cada poucos segundos até conectar. Sem sessão, o 23 pede para entrar no painel antes. O `conexao_pedir` do 24 (link `conectar.html` novo) só vale antes do go-live (`rx_conexao_pedir`, `sql/042`). |
| WhatsApp da clínica | Testar / voltar ao WhatsApp | 23 `testar`, `whatsapp`, com a sessão (DEC-212) | Troca a caixa que a IA atende (teste no site ou WhatsApp). |
| Contato e responsável técnico (Dados e contrato) | `email`, `telefone`, `numero_reserva`, `resp_tecnico_*`, `usuarios_painel`, `sistema_gestao` | `salvar` (24) | Mudar o e-mail atualiza o cliente no Asaas. |
| Assistente de gestão (Pessoas) | `assistente_dono_ativa`, `dono_whatsapp`, `dono_pode_editar`, `briefing_horario`, `briefing_dias` | `salvar` (24) | Liga o assistente do dono e o resumo do dia (só fora do Essencial). Embaixo dos números, "Como chamar pelo WhatsApp" (DEC-498): o nome sai da `saudacao`, pela regra do "Montar" do 10. |
| Dados do contrato (Dados e contrato) | — | (vem no `abrir`) | Só leitura. |
| O que mudou no painel (Ajuda) | — | — | Onde ficou cada coisa do painel antigo; a busca também acha os nomes antigos (entrega 3). |
| Equipe (Pessoas) | Ver, convidar, remover | 29 `equipe_listar`, `equipe_convidar`, `equipe_remover` (só o dono) | Até 3 pessoas além do dono, em todos os planos (DEC-115). O convite vale 7 dias: a pessoa cria a senha pelo "Criar senha" com o e-mail dela. Remover encerra as sessões e esquece os aparelhos dela na hora. |
| Baixar meus dados (Dados e contrato) | Agenda, Pacientes | 29 `dados_exportar` (só o dono) | Páginas de 2.000 linhas (`rx_painel_dados_exportar`); o CSV é montado no aparelho. O histórico de conversas é a pedido: a Central manda ao e-mail do cadastro (DEC-131). Nos 15 dias do fim do contrato, é a única coisa que o painel faz: com a sessão, a página pergunta antes ao 29 (`termos_estado`) e, com `so_baixar`, mostra só "Baixar a agenda", "Baixar os pacientes" e "Sair" (a equipe, só "Sair"), sem chamar o 24 (teste `painel_fim_contrato.mjs`). |
| Acessos recentes (Pessoas; desde o PR 1 de 22/10/2026, DEC-136) | — | 29 `acessos_recentes` (só o dono) | Os 100 eventos mais recentes do `painel_registro` (`rx_painel_acessos`): quando, o quê, quem (papel e e-mail mascarado) e o aparelho, **sem o IP**. A Central vê o mesmo, com o IP, na ficha da clínica › Acessos recentes. Tela: Conta › Pessoas › Acessos recentes. |
| Sair | Sair (e "esquecer este aparelho") | 29 `sair` | Encerra a sessão; com "esquecer", desliga a lembrança do aparelho. |

## Entrada (DEC-097, workflow 29, `sql/042`)

```mermaid
flowchart TD
  A([/painel/]) --> S{Sessão na aba?}
  S -->|sim| P[Painel]
  S -->|não| R{Aparelho lembrado?}
  R -->|sim: retomar| P
  R -->|não| E[E-mail + senha]
  E -->|entrar| C2[Código no e-mail]
  C2 -->|entrar_codigo| P
  E -->|Criar senha / Esqueci| C3[Código no e-mail]
  C3 -->|senha_nova + Termos vigentes| P
  E -->|só um código no e-mail:<br/>entrar_email| C2
  N([contratar.html: conta criada]) -->|a sessão já aberta| P
  P -->|conta nova, sem a assistente no ar| PA1[Primeiro acesso:<br/>Sobre a clínica,<br/>Conectar o WhatsApp]
  P -->|termos_estado| TA{Termos vigentes aceitos?}
  TA -->|não| TT[Termos atualizados:<br/>Li e aceito ou Depois] -->|termos_aceitar| P
```

| Ação | Quem trata | O que faz |
|---|---|---|
| `entrar` | `rx_painel_preparar` | Confere e-mail (sem diferença de maiúsculas) e senha; manda o código de 6 dígitos (10 minutos, uma vez só) para o e-mail da pessoa. Errou: "E-mail, senha ou código não conferem" (não diz qual). |
| `entrar_codigo` | `rx_painel` | Confere o código (5 erros e cai); abre a sessão (8 horas, 2 sem uso) e, com "Lembrar este aparelho", devolve a lembrança. E-mail "Novo acesso". |
| `senha_pedir` | `rx_painel_preparar` | "Criar senha" e "Esqueci a senha" pelo e-mail digitado. Responde igual para e-mail que não existe (com um desafio que não vale). E-mail em duas clínicas: recusa com mensagem. |
| `senha_nova` | `rx_painel` | Senha de 10 caracteres ou mais + o código. Sem os Termos que valem para a clínica (a mais nova ou, nos 30 dias do aviso dela, a que ela aceitou, que a página antiga ainda mostra; `rx_termos_vigente_clinica`, `sql/050` e `sql/142`) aceitos, pede o "li e aceito" antes de gastar o código; grava o aceite (IP e navegador). Encerra as outras sessões e lembranças. A primeira senha troca o token do painel (o link antigo para) e avisa o Jean na Central › Avisos (Painel). |
| `retomar` | `rx_painel` | Aparelho lembrado: entra sem senha e código e a lembrança muda. Folga de 24 horas, só do mesmo tipo de aparelho; fora disso é cópia (desliga e manda e-mail). Conta com 10 senhas erradas na última hora: pede o código. |
| `lembranca_usada` | `rx_painel` | A página guardou a lembrança nova: a anterior deixa de valer. |
| `sair` | `rx_painel` | Encerra a sessão; com `esquecer`, desliga a lembrança. |
| `termos_estado` | `rx_painel` → `rx_painel_termos` | Desde o `sql/050` (DEC-113): o painel pergunta ao abrir se a clínica já aceitou a versão dos Termos mais nova. Desde o `sql/142` (DEC-290), sem chave: a versão mais nova é a de publicação mais nova da `termos_versoes`; quem já a aceitou não fica pendente; quem não aceitou vê a faixa desde a publicação, com o link: sem o aviso por e-mail àquela clínica (à mão, pelo Jean, DEC-501), a versão nova "está disponível para aceite", sem data; depois dele, com a data do aviso mais 30 dias (`rx_termos_vigente_clinica`); depois dessa data, grava o aceite tácito (cláusula 20.4, `uso_apos_vigencia`) uma vez e não pergunta mais. Antes, a data era a da chave de cada versão na Central (da `termos_v7` à `termos_v12`, DEC-150 a DEC-286). |
| `termos_aceitar` | `rx_painel` | "Li e aceito" da tela "Termos atualizados": grava a versão vigente em `aceites_documentos` (`painel_nova_versao`, IP e navegador inteiro) e no `painel_registro` (`termos_aceitos`). Recusa sem a caixa marcada ou com outra versão. |

| `equipe_listar`, `equipe_convidar`, `equipe_remover` | `rx_painel` (só a sessão do dono) | Conta › Pessoas › Equipe (DEC-115, `sql/051`). O convite é recusado para e-mail que já entra em outra clínica ou está no cadastro de outra (uma pessoa, uma clínica), acima de 3 pessoas ou de 10 convites no dia. O e-mail do convite vai para a pessoa convidada. |
| `conta_exclusao_pedir` | `rx_painel` → `rx_conta_exclusao_pedir` (só a sessão do dono) | Manda o link de exclusão (DEC-114). Limites: 3 por clínica e 3 por e-mail em 24 horas, 10 por IP em 1 hora; um pedido novo anula o anterior. |
| `conta_exclusao_ver`, `conta_exclusao_confirmar` | `rx_painel` → `rx_conta_exclusao_ver` e `rx_conta_exclusao_confirmar` (sem sessão, pelo link) | A página `conta-excluir.html`. Ver não confirma; confirmar é uso único, até 24 horas. Link inventado conta como tentativa errada do IP. |
| `dados_exportar` | `rx_painel` → `rx_painel_dados_exportar` (só a sessão do dono) | "Baixar meus dados": `parte` agenda ou pacientes, `pagina` de 2.000 linhas. Registro `dados_exportados` (sem o conteúdo). |

Desde o `sql/051`, `senha_pedir` e `senha_nova` valem também para a pessoa da equipe: a primeira senha dela pede o "li os
Termos" (fica no registro como `termos_ciente`, não em `aceites_documentos`, porque quem contrata é a clínica), não troca
o token do painel e avisa na Central › Avisos "uma pessoa da equipe criou a senha". Para a equipe, `termos_estado` não deixa
nada pendente (nem grava o aceite tácito) e `termos_aceitar` é recusado.

Limites: 5 tentativas erradas do mesmo IP em 15 minutos bloqueiam o IP por 15 minutos; códigos, por pessoa e IP juntos
(DEC-573, `sql/341`): 1 por minuto, 3 por hora e 10 por dia (5 num IP por onde a pessoa nunca entrou); 10 por hora por IP; e, por
pessoa, somando os IPs, 20 por dia, ou 40 com a senha certa ou num IP por onde ela entrou nos últimos 90 dias. O pedido de um IP
não cancela o código mandado a outro. O 29 não guarda execuções; os e-mails vão só para o e-mail que está no banco.
O navegador guarda a sessão só na aba (`sessionStorage`) e a lembrança no aparelho (`localStorage`), nada mais.

**Registro das ações (#102, `sql/045`).** Além das entradas (29), cada ação do painel entra no `painel_registro` pela
`rx_painel_acao`, num ramo à parte que não atrasa a resposta: no 24 (tudo o que abre, muda, exclui ou mostra um paciente;
as listas da agenda, de pacientes, os indicadores e a assinatura não entram), no 12 (`integracao_conectar`,
`integracao_configurar`, `integracao_sincronizar`…), no 23 (`conexao_qr`, `conexao_testar`, `conexao_whatsapp`, só pelo
painel) e no 32 (`asaas_conectar`, `asaas_desconectar`). Fica a clínica, a pessoa (quando entrou com e-mail e senha), por
onde veio (`sessao`, `assistente` ou `api`; as linhas antigas com `link` ficam até completar 12 meses), o papel de quem fez (`dono` ou `equipe`;
desde o `sql/051`, ajuste 3 do Jean), o IP e o navegador. Desde o `sql/231` (DEC-419), também a **tela** (o caminho do
painel, com os nomes da lista dos caminhos: no `salvar`, a de cada campo, pelo catálogo `rx_painel_campos`, gerado da
`scripts/caminhos_validos.json`; nas outras ações, a `rx_painel_acao_tela`) e, no `salvar`, os **campos** que mudaram:
o nome de cada um e o valor só nos ajustes que não são dado pessoal (as chaves, como "ligou" ou "desligou", as
escolhas, os números e os horários dos lembretes); chave que o catálogo não conhece entra só na contagem
(`outros_campos`), nunca pelo nome. Desde o `sql/235` (DEC-426), o `salvar` entra só depois que gravou (o nó "Registrar
salvar (painel)", depois do "Atualizar cadastro"; o recusado não entra), só com os campos que mudaram de valor (o
"Validar e montar" compara com o de antes); o que gravou sem mudar nada diz "Salvou sem mudar nada". O Porteiro do 24
tira o caractere nulo (`\u0000`) dos `dados`, e o registro passa pela `rx_jsonb_seguro`: a linha nunca se perde. Nas outras ações, Acessos recentes diz o que foi feito em palavras de gente
(`rx_painel_acao_rotulo`: "salvou as perguntas", "cancelou uma consulta"). Nada do que foi visto ou digitado (texto, telefone, e-mail,
endereço), nenhum dado de paciente. Acessos recentes mostra "Mudou em (tela): (campos)"; as linhas de antes do
`sql/231` seguem "Mudou: (ação)". O que veio pelo assistente de gestão aparece com "(pelo assistente de gestão)" no fim (`sql/094`, DEC-209). O 03 apaga depois de 12 meses (`rx_painel_limpar`). O dono vê em Conta › Pessoas › Acessos recentes
(DEC-136, sem o IP) e a RXSync na ficha da clínica na Central, em Histórico › Acessos recentes (com o IP).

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
| Conta › Plano e pagamento (`assinatura_*`) e o link de conexão do WhatsApp (`conexao_pedir`) | 24 |
| O código para conectar o WhatsApp (`conexao_qr`, pelo painel) | 23 |
| Conectar e desconectar o Asaas da clínica (`asaas_conectar`, `asaas_desconectar`) | 32 |
| O link de pagamento, o geral (`pagamento_link`) e o de cada tipo de consulta (`agenda_tipo_salvar` com outro `link_pagamento`; DEC-577) | 24 (`rx_painel_pode`) |
| Equipe, cancelar e excluir a conta, "Baixar meus dados", aceitar os Termos | 29 |
| No "Salvar": Conta › Dados e contrato › Contato e responsável técnico (`email`, `telefone`, `numero_reserva`, `resp_tecnico_*`) e Conta › Pessoas › Assistente de gestão (`assistente_dono_ativa`, `dono_whatsapp`, `dono_pode_editar`, `briefing_*`) | 24 (`rx_painel_pode` e, de novo, `rx_painel_cadastro_gravar`) |

Todo o resto (agenda, pacientes, configurações da assistente, resultados, integração da agenda, testar o WhatsApp, a
situação do Asaas) a equipe pode. Vale para todos os planos (nunca pelo nome do plano, DEC-063). O `abrir` devolve
`papel` (`dono` ou `equipe`) para o painel esconder o que é só do dono; quem recusa é o banco. Ação nova do painel
precisa entrar na lista `rx_painel_acao_nivel` (o `verificar.mjs` acusa; fora da lista = só o dono).

## Exclusão da conta (DEC-114, `sql/051`)

```mermaid
flowchart TD
  D([dono: Cancelar e excluir a conta]) -->|29 conta_exclusao_pedir| L[Link no e-mail do dono<br/>24 horas, uma vez só]
  L --> V[conta-excluir.html<br/>conta_exclusao_ver: só mostra]
  V -->|Confirmar: conta_exclusao_confirmar| K{caso}
  K -->|mensal no ar| M[cancelar_em = hoje + 30<br/>o 31 encerra; dados em +15]
  K -->|anual| A[pedido para a equipe<br/>cláusula 18.4]
  K -->|sem go-live| S[encerra hoje; Asaas pela fila do 31<br/>até 7 dias do aceite: devolução<br/>depois: a equipe fala sobre o que foi pago]
  K -->|teste| T[Teste encerrado hoje<br/>o 25 apaga em +15]
  K -->|interna| I[simulado]
```

A prova (`conta_exclusoes`: quem pediu, para onde foi o link, IP e navegador do pedido e da confirmação, o caso e as
datas) fica depois de os dados serem apagados e sai 5 anos depois do fim do contrato (`rx_painel_limpar`). O e-mail de
confirmação vai para o e-mail do cadastro (cláusula 21.4); o aviso vai à Central › Avisos, em Clientes. Desde o `sql/091`
(pente fino da camada 4, T-03), o texto do caso "sem go-live" depois de 7 dias do aceite não diz mais que a taxa de
implantação não é devida antes do go-live: pelos Termos v8 (cláusula 11.1), a Implantação completa é cobrada junto com a
primeira mensalidade. Teste: `scripts/cenarios/29_conta_exclusao_texto_teste.sql`.

## Segurança da página (PR A da #191, `rxsync` #78; painel novo, DEC-156)

- O `/painel/` é uma página só, montada de `painel/fonte/` (com o `assets/ancora/tokens.css`) pelo
  `scripts/montar/painel_montar.mjs`, que recalcula a regra de segurança (CSP) com a impressão digital (`sha256`) do script e do
  estilo, como a Central: nada de fora, só o n8n. O `verificar_site.mjs` acusa se a página não for exatamente o que a
  fonte monta, se passar de 400 KB, se guardar no navegador algo além da sessão e da lembrança, se um pedido ao n8n sair
  sem a sessão, e as regras da P12 (cores, pesos, sombras, Figtree, escuro só por escolha).
- Os testes de tela (`scripts/conferir/testes_tela.mjs`, job "Testes de tela" do `conferir.yml`) rodam em todo PR do site, com
  o n8n simulado e só dados inventados, no Chrome; os do painel (`painel_*`) rodam também no motor do Safari (job
  "Testes do painel no Safari"), incluindo o `painel_acessibilidade.mjs` (as regras da P1 em 42 telas) e o `painel_regra_de_seguranca.mjs` (nada
  bloqueado: o QR, os downloads e a prévia da importação).

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]; as listas do que já saiu não levam. (O antigo ponto 6, "a página decide pelo nome do plano", saiu: o painel trava e destrava cada recurso
pelo `recursos` do `abrir`, DEC-063, e o painel novo nem tem a regra antiga pelo nome do plano. O antigo ponto 8, "o chat do
painel age como dono", saiu com a DEC-119: o 13 passa ao 24 a sessão de quem conversa, sem o token.)

1. **[anotação]** **Médico cadastrado não liga mais a agenda por médico** (DEC-103, #77). A chave "Agenda por médico" (`func_medicos`,
   no topo de Agenda › Ajustes da agenda › Médicos e tipos, Gestão) é quem liga; com médico cadastrado e a chave desligada, a
   página avisa. As
   clínicas que já usavam médicos foram ligadas pelo `sql/047`.
2. **[anotação]** **Nota mínima da pesquisa sem tela.** `pesquisa_nota_minima` (8, 9 ou 10) é lida pelo 10 e aceita pelo 24 e pela
   API, mas o painel não tem o campo: na prática fica sempre 9.
3. **[anotação]** **A chave de cada função mora na página do assunto.** "O que ela faz" lista todas, mas as que têm o que configurar
   (Agrupar pacientes, Receber dos pacientes, Agenda por médico, Perguntas antes de agendar, Feriados) ligam na página
   delas; quem procurar no lugar antigo acha pela busca (nomes antigos são sinônimos).
4. **[anotação]** **Uma tela, vários workflows.** O painel conversa com seis endpoints (29, 24, 13, 12, 23 e 32); quem mexe numa tela
   precisa saber qual workflow responde. Desde a DEC-097, todos (menos o 29) acham a clínica pela `rx_painel_token`
   (só a sessão do cabeçalho `x-rxsync-painel`, DEC-212); um endpoint novo do painel precisa fazer o mesmo
   (o `verificar.mjs` confere os cinco de hoje).
5. **[anotação]** **O assistente de gestão no painel vale em todos os planos** (a chave `assistente_painel` da `rx_recursos`,
   DEC-326), também no Essencial e no teste; só o WhatsApp e o resumo do dia são do Gestão. Quem vale é o 13, no servidor.
6. **[anotação]** **A reserva do link de pagamento.** Desde o PR B da #191, quando a equipe pede o link de pagamento e ele não sai (sem conversa no
   WhatsApp ou o Asaas recusou), o 24 solta a reserva na hora (`rx_pagamento_equipe_soltar`, `sql/062`, item 2 da #139):
   o botão "Enviar link agora" volta a funcionar sem esperar.
7. **[anotação]** **Uma pessoa, uma clínica.** O e-mail de entrada é único em todo o sistema (DEC-115): quem trabalha em duas clínicas
   precisa de um e-mail para cada. O campo `usuarios_painel` ("Quem atende no WhatsApp", em Conta › Dados e contrato › Contato e responsável técnico) continua só um texto (não dá acesso a ninguém).

**Auditoria "pente fino" de 19/10/2026** (cruzamento de 20/10/2026, [`docs/auditorias/`](../auditorias/LEIA-ME.md), DEC-118):
- Saíram em 22/10/2026 (DEC-136): o painel sem botão de pausar (N-11, #183) e o registro sem tela (N-14, #184).
- Desde o `sql/059` (N-03, DEC-134), o 03 apaga quem saiu da equipe 30 dias depois da remoção e o convite 7 dias depois de vencer (com sessões, lembranças e desafios); o `painel_registro` guarda só o número da pessoa.
- Desde o PR 1 de 22/10/2026 (C-05, DEC-139), o "Salvar" recusa e-mail inválido e grava os telefones só com dígitos, como a Central.

### Clínica congelada (10/11/2026, DEC-206)

Com a clínica "Congelado" (pela Central), o painel fecha: a `rx_painel_aberto` recusa, a entrada com e-mail e senha não
passa, a lembrança do aparelho diz "O painel desta conta está fechado" e as sessões acabam no próximo toque. O e-mail do
congelamento avisa a clínica; ela pede os dados (conversas, agenda e pacientes) respondendo o e-mail, e a Central manda.
Ao reativar, o painel abre de novo, e a clínica conecta o WhatsApp em Conta › WhatsApp da clínica.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-617](../decisoes.md#dec-617) · O aviso ao paciente que não saiu: a tela diz na hora, e a falha do envio vira "Precisa de você" (`sql/372`)
- [DEC-615](../decisoes.md#dec-615) · O aviso de que a consulta mudou cumprimenta e diz a clínica
- [DEC-603](../decisoes.md#dec-603) · Resultados abre com 4 respostas; o resto fica em dobras
- [DEC-553](../decisoes.md#dec-553) · Os "Números que ela não responde" aceitam linha, ponto e vírgula e barra, e cada um precisa do DDD
- [DEC-426](../decisoes.md#dec-426) · O registro do painel só com o que gravou e mudou: o `salvar` recusado não entra, só os campos que mudaram de valor, "Salvou sem mudar nada" e o `\u0000` tirado na entrada do 24 (`sql/235`)
- [DEC-419](../decisoes.md#dec-419) · O registro do painel com a tela e os campos do `salvar` (o nome; o valor só nos ajustes que não são dado pessoal); Acessos recentes diz "Mudou em (tela): (campos)" (`sql/231`)
- [DEC-376](../decisoes.md#dec-376) · O Pacote C da #265: a coluna `cadastro.token_autoedicao` passa a `chave_interna` (`sql/203`); os workflows 12 e 24 leem e gravam pelo nome novo
- [DEC-600](../decisoes.md#dec-600) · Avisar o paciente do cancelamento: a caixa, a prévia e o envio 1 minuto depois (`sql/362`)
- [DEC-599](../decisoes.md#dec-599) · Nova consulta com a busca do paciente e os horários livres do dia
- [DEC-598](../decisoes.md#dec-598) · A lista sem período traz sempre as de hoje e as próximas
- [DEC-597](../decisoes.md#dec-597) · Quem não confirmou amanhã, "Confirmou", e "Chegou" e "Faltou" na linha
- [DEC-596](../decisoes.md#dec-596) · Cancelar diz que o paciente não é avisado
- [DEC-370](../decisoes.md#dec-370) · O `agenda_criar` recusa o feriado da clínica como o `agenda_editar` (o "Permitir encaixe" passa por cima); a `rx_remarcacao_livres` sem o LIMIT (`sql/201`)
- [DEC-366](../decisoes.md#dec-366) · O arrastar para remarcar no servidor: `agenda_editar` com `avisar_paciente` e `desfazer_aviso` (o aviso 1 minuto depois, conferido de novo na hora), `agenda_livres` e `agenda_aviso_previa` (`sql/200`)
- [DEC-369](../decisoes.md#dec-369) · O arrastar para remarcar no painel: a janela, o "Desfazer", a folha "Remarcar" com os horários livres e o nome do feriado no erro (3.14a concluída)
- [DEC-012](../decisoes.md#dec-012) · Tudo configurável; função nova entra desligada
- [DEC-023](../decisoes.md#dec-023) · Botões do Lote 6 desligados, só no Gestão, com aviso
- [DEC-024](../decisoes.md#dec-024) · SAIR e "não contatar"
- [DEC-025](../decisoes.md#dec-025) · Pesquisa de satisfação
- [DEC-034](../decisoes.md#dec-034) · Números da equipe
- [DEC-036](../decisoes.md#dec-036) · Juntar e editar pacientes
- [DEC-037](../decisoes.md#dec-037) · Excluir paciente a pedido
- [DEC-040](../decisoes.md#dec-040) · Importação de pacientes por planilha
- [DEC-043](../decisoes.md#dec-043) · Avisos do painel ao Jean (o canal mudou na DEC-184)
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-091](../decisoes.md#dec-091) · Link de pagamento fixo, marcação de "paga" e filtro de não pagas
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-093](../decisoes.md#dec-093) · Importação da agenda por planilha, no molde da DEC-040
- [DEC-470](../decisoes.md#dec-470) · Só conta como lembrada a consulta em que o lembrete saiu; "Sem lembrete" em Hoje e na Agenda
- [DEC-495](../decisoes.md#dec-495) · A consulta do "Sem lembrete" sem o cifrão que o n8n troca ao montar
- [DEC-498](../decisoes.md#dec-498) · "Como chamar pelo WhatsApp", em Conta › Assistente de gestão
- [DEC-329](../decisoes.md#dec-329) · A planilha também aceita a consulta sem telefone; "Sem telefone" em Hoje e na Agenda; o lembrete quando o telefone chega
- [DEC-328](../decisoes.md#dec-328) · A importação da agenda aceita o arquivo .ics (Google Agenda, Outlook, Calendário do Mac), sem integração com o Google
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
- [DEC-159](../decisoes.md#dec-159) · Link antigo do painel (`?t=`): excluído de vez num PR, sem desligar a chave antes
- [DEC-170](../decisoes.md#dec-170) · Desmarcar "vista" e desfazer o cancelamento pelo painel, só com o horário livre e no futuro; nenhuma mensagem ao paciente
- [DEC-171](../decisoes.md#dec-171) · "Atendendo só no teste" ao abrir o painel e "Precisam de você" em Hoje (pedido de pessoa e urgência), com prazo de 30 dias
- [DEC-206](../decisoes.md#dec-206) · Congelar, renovar e reativar; a lista sem as que saíram; o cadastro numa folha só; conversas, agenda e pacientes por e-mail
- [DEC-209](../decisoes.md#dec-209) · O assistente de gestão muda os ajustes do painel com proposta e confirmação; o 24 valida e registra
- [DEC-212](../decisoes.md#dec-212) · O fim do link do painel com token (`?t=`): só a sessão abre o painel
- [DEC-213](../decisoes.md#dec-213) · O painel antigo sai por inteiro (a página de passagem, o aviso do `?t=` e as assinaturas antigas das funções)
- [DEC-219](../decisoes.md#dec-219) · Termos v9 e Política v24 (aplicam a DEC-195, a DEC-216 e a DEC-218); a chave `termos_v9` (`sql/105`); quem contratou numa versão mais nova que a de quem já é cliente segue nela
- [DEC-220](../decisoes.md#dec-220) · "Números que ela não responde" com até 3000 letras (antes, 300): painel, Central (`sql/106`) e workflows 13, 22 e 24; o 10 lê a lista longa (cenários com 200 números)
- [DEC-237](../decisoes.md#dec-237) · Os Termos v10 (a BrasilAPI, o sslip.io e o Reservio no Anexo II); a chave `termos_v10` (`sql/115`); um e-mail só com a v9
- [DEC-276](../decisoes.md#dec-276) · Os Termos v11: o aviso de 30 dias no painel quando o Jean liga a `termos_v11` (`sql/132`); o link da senha e da faixa na v11
- [DEC-286](../decisoes.md#dec-286) · Os Termos v12: o aviso de 30 dias no painel quando o Jean liga a `termos_v12` (`sql/139`); o link da senha e da faixa na v12
- [DEC-290](../decisoes.md#dec-290) · Os Termos sem chave: a faixa e o aceite tácito pela data do aviso de cada clínica (`rx_painel_termos` pela `rx_termos_vigente_clinica`)
- [DEC-283](../decisoes.md#dec-283) · Conta › Plano e pagamento › "Escolher o plano": o pagar da conta em teste sem plano (o cadastro progressivo, `sql/137`); a CSP do painel passa a falar com a BrasilAPI
- [DEC-317](../decisoes.md#dec-317) · A pausa visível: o cartão "A assistente está pausada" com "Retomar a assistente" em Hoje e em Conta › WhatsApp da clínica, a pergunta ao reconectar e o retomar da pausa a pedido da clínica (`sql/165`)
- [DEC-480](../decisoes.md#dec-480) · A grade vazia só com confirmação, e a falha de carga com "Tentar de novo" em Horários de atendimento, em Hoje e na Agenda
- [DEC-481](../decisoes.md#dec-481) · O acabamento do pente fino: os números sem quebra, a semana do iPad com o nome inteiro, as abas a partir de 360 px
- [DEC-482](../decisoes.md#dec-482) · "Conectado" na ajuda e no fim do primeiro acesso, e a frase no lugar dos números da clínica sem conversa
