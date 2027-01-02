# Painel novo e o rebranding do front (DEC-156)

[← Mapa](README.md) · [Painel: telas, ações e endpoints](painel.md) · [Plano completo (`docs/front/plano.md`)](../front/plano.md)

O mapa do rebranding do front da RXSync, **concluído em 26/10/2026** (as 5 entregas: o painel novo em
`rxsync.com.br/painel/`, o site, a entrada e a saída, a Central, a demonstração por link (que saiu em 13/11/2026, DEC-214) e os e-mails; o que mudou em cada
lugar está no [site.md](site.md), no [central-design.md](central-design.md) e no [clientes.md](clientes.md), "E-mails no
visual novo"). O plano, com as pesquisas, o andamento e o
"Fora do escopo", está no [`docs/front/plano.md`](../front/plano.md); esta página traz o que o código precisa seguir.

- **Base:** `rxsync` 2393d79 e `rxsync-sistema` 08ca5f8 (25/10/2026), conferidos no código. Revisto em 01/11/2026 (`rxsync`
  1ef9cfd, `rxsync-sistema` ff11f40) pela [auditoria de fluxo e design](../auditorias/2026-11-01-fluxo-e-design.md): o que
  entrou depois do rebranding (#203 e o plano da #225) contra este mapa; a seção 4 (e-mails), a 8 (estados), a 9 (Hoje) e o
  dicionário foram atualizados.
- **Regra de ouro:** rebranding do que existe. O servidor (n8n, banco, endpoints) não muda; cada botão chama uma ação
  que já existe. O que precisa de servidor está no "Fora do escopo" do plano.
- **A troca (entrega 3, 26/10/2026):** o painel das clínicas é o `/painel/`. A página do painel antigo só levava para lá (saiu na DEC-213), com
  o mesmo `#` (traduz `#agenda/integracao` e `#pacientes/editar`; o `?t=` não abre mais o painel, DEC-212); os links do site vão direto para
  `/painel/`. O piloto foi de 30 minutos na clínica de teste, sem ajustes pedidos (decisão do Jean; o plano previa 1 a 2
  semanas). **Conta › Ajuda › O que mudou no painel** mostra onde ficou cada coisa (a busca também acha). Voltar atrás é
  reverter o PR da troca no `rxsync-website`.
- **Identidade do painel (entrega 3):** favicon de 32 px e ícone da Tela de Início de 180 px (`assets/icones/`, gerados
  do logo, que não muda), `theme-color` branco e manifest próprio (`painel/manifest.webmanifest`: "Painel RXSync", nome curto "RXSync", DEC-400; branco,
  ícones de 192 e 512 px). O `verificar_site.mjs` trava sem favicon, sem ícone da Tela de Início ou sem `theme-color`
  branco (painel e passagem; as entregas 4 e 5 acrescentam as outras páginas).
- **Entrega 2 (26/10/2026):** o painel novo existe em `rxsync.com.br/painel/`, sem link de nenhum e-mail. As fontes ficam
  em `painel/fonte/` do `rxsync-website` e o `scripts/montar/painel_montar.mjs` monta a página (`painel/index.html`) com a regra de
  segurança (CSP), como a Central. As cores e os tamanhos ficam só em `assets/ancora/tokens.css`, que a Central também
  usa (a Central passou ao visual do Âncora na entrega 5). O esqueleto em cinza foi aprovado em 26/10/2026 e a cor da P12 entrou no mesmo PR. Fotos
  com a cor: [390 px](../front/fotos/entrega2-cor-390.webp) e [1024 px](../front/fotos/entrega2-cor-1024.webp) (em cinza:
  [390 px](../front/fotos/entrega2-cinza-390.webp) e [1024 px](../front/fotos/entrega2-cinza-1024.webp)).
- **Como ficou (entrega 2):** no celular, a Agenda tem uma fileira de controles (a visão num seletor e, na Lista, o botão
  "Filtro: …" que abre uma folha, com o médico na agenda por médico; a data vai embaixo, como texto). No iPad deitado e no
  computador, Conta e Assistente mostram a própria tela de entrada como menu de assuntos à esquerda e a página aberta à
  direita (na entrada da área, abre o primeiro assunto: Plano e pagamento, ou WhatsApp da clínica para a equipe, e Sua
  clínica). Lista e consulta lado a lado: a lista com 360 px.

**Índice:** 1. Mapa do produto · 2. Dicionário de nomes · 3. Caminhos que o servidor cita · 4. Os e-mails ·
5. As 5 jornadas de quem usa · 6. As 120 ações · 7. Manual de montagem · 8. Estados da tela · 9. Arquitetura e moldes ·
10. Dependências · 11. Princípios e regras de design · 12. Contrato de dados por tela · 13. Estados da consulta e da
conta · 14. Medidas de hoje · Pontos de atenção · Decisões

## 1. Mapa do produto

Seis categorias. O catálogo tem 269 funcionalidades ([funcionalidades](funcionalidades.md)), mas só cerca de 145 têm
tela; para o painel, a medida é a de 120 ações e 74 campos.

```mermaid
flowchart LR
  V([Visitante]) --> SITE[Site público<br/>index · preços · página do painel · guias · privacidade · termos]
  SITE -->|Planos| CON[Entrada e saída da clínica<br/>contratar · teste · conta-excluir]
  SITE -->|Teste a assistente agora| N40[40 mini teste]
  SITE -->|pedido de demonstração| N41[41]
  CON -->|conta criada: primeiro acesso| PAI[Painel da clínica<br/>/painel/]
  PAI -->|Testar| CON
  PAI -->|Cancelar e excluir| CON
  J([Jean]) --> CEN[Central RXSync<br/>central/]
  CEN -->|ficha: reenviar o Entrar no painel| PAI
  EM[Fora das telas<br/>e-mails · WhatsApp · notificações] -.-> PAI
  EM -.-> CON
  PAI & CON & CEN --> N8N{{n8n · workflows 04, 12, 13, 20, 21, 23, 24, 29, 32}}
```

| Categoria | Páginas | Quem usa | Funções | Onda do rebranding |
| --- | --- | --- | --- | --- |
| Site público | `index`, `privacidade`, `termos/` (v1 a v9) | visitante | 17 | 2 (entrega 4): landing, planos e SEO |
| Entrada e saída da clínica | `contratar`, `onboarding`, `conectar`, `teste.html`, `conta-excluir` | clínica nova; dono saindo | 10 com tela e 8 automáticas | 3 (entrega 4), molde F e os nomes do painel; o `teste.html` é o "Testar" do painel |
| **Painel da clínica** | `painel/` | dono e até 3 da equipe | 120 ações, 74 campos | **1 (entregas 2 e 3)** |
| Central RXSync | `central/` (Operação, Vendas, Análise, Sistema e o assistente; DEC-191) | Jean | 56 com tela | 4 (entrega 5): visual novo e os nomes do painel; as seções da DEC-068 ficam |
| Fora das telas | cerca de 30 e-mails (seção 4), 38 mensagens ao paciente, 7 ao dono e à equipe, avisos na Central (DEC-184) | clínica, paciente, Jean | — | 6 (entrega 5): só os e-mails, no visual e no texto; as mensagens ao paciente não mudam |

| Origem | Destino | O que passa |
| --- | --- | --- |
| Site | Contratar | `?plano=&ciclo=`; o preço vem do servidor (`rx_precos`). |
| Contratar | Painel | Desde a DEC-285, o criar a conta abre o painel no primeiro acesso; o cadastro antigo pago recebe "Entrar no painel" (21, desde a DEC-301; antes, "Falta pouco…" levava ao onboarding). |
| E-mails antigos | Painel | O `onboarding.html` e o `conectar.html` só levam ao painel (`/painel/#codigo`, a entrada só com o código; DEC-301). |
| Conectar | Painel | "Sua assistente está no ar" (23) leva ao painel; a clínica cria a senha (29). |
| Painel | `teste.html` | "Testar a assistente" (23 `testar`). |
| Painel | `conta-excluir.html` | O link de 24 horas do e-mail de exclusão (29). |
| Central | Painel | Ficha › Ações: reenviar o onboarding (desde a DEC-301, o e-mail "Entrar no painel" do 21) e o endereço do painel; o reenvio do link de conexão saiu do menu (DEC-301). |

**Fora do rebranding:** tudo do projeto do antigo cliente Enterprise (a demonstração por link do antigo cliente Enterprise, workflow 42, tabelas `demo_*`, repositório
repositório do antigo cliente Enterprise; DEC-153, substituída pela DEC-221: o projeto saiu por inteiro em 30/11/2026) e as mensagens ao paciente no WhatsApp.

## 2. Dicionário de nomes

A mesma coisa com o mesmo nome em todo lugar (decisão 12). A coluna "Painel novo" é o nome que vale; a coluna "Painel
antigo" guarda o nome que ele usava (a busca do painel acha os dois); as outras dizem onde o nome ainda aparece. A
Central passou aos nomes do painel na entrega 5; "servidor" = só muda por SQL ou workflow (fica no "Fora do escopo" do
plano). Conferido no pente fino de 26/10/2026 e de novo na [auditoria de fluxo e design de 01/11/2026](../auditorias/2026-11-01-fluxo-e-design.md) (as 8 linhas novas no fim). As 4 últimas linhas e os acertos em "Aviso no aparelho" e "Avisos internos" vêm do
padrão de nomes da #265 (DEC-239).

| Coisa | Painel novo | Painel antigo | Onboarding e contratação | Central | E-mails e avisos | Servidor (ação, campo) |
| --- | --- | --- | --- | --- | --- | --- |
| A IA que atende os pacientes | **Assistente** | Assistente | "sua assistente" | Assistente (ficha › Cadastro) | "Sua assistente está no ar" | `cadastro.ativo`, workflow 10 |
| A IA do dono (no painel, todos os planos; no WhatsApp, Gestão) | **Assistente de gestão** | Assistente de gestão; botão "Perguntar" | — | Assistente de gestão | "Assistente de gestão" | `assistente_dono_ativa`, workflow 13 (`assistente_painel`, `assistente_dono`) |
| O botão do canto que abre a conversa (DEC-326) | **balão do assistente** | o ícone de conversa no alto | — | o balão "Assistente" | — | `#btnBalao` (painel), `#btn-assistente` (Central) |
| Os 3 passos da primeira vez (DEC-326) | **apresentação do assistente** (para a pessoa, "Como funciona") | — | — | — | — | `painel_usuarios.tour`, chave `assistente_gestao` |
| Voltar o que o assistente mudou (DEC-326) | **"Desfazer"** (no "O que mudou"); "desfaz" no WhatsApp | — | — | — | — | `rx_assistente_ajuste_desfazer` (`sql/173`) |
| A IA da Central | **Assistente da Central** | — | — | "assistente ao lado" | — | workflow 06, chave `tela_assistente` |
| Teste de 7 dias | **Teste grátis** | Em teste grátis | "7 dias grátis" | Em teste | "Seu teste grátis vai até…" | `status = 'Em teste'`, `trial_fim` |
| O teste da assistente, em paralelo (DEC-352) | **Testar a assistente** e **Abrir o teste** (a folha do teste) | modo teste | — | — | "Seu ambiente de teste está pronto" | 23 `testar` |
| O bloco do WhatsApp em Hoje e os estados entre o "Reconectar" e a volta (DEC-352) | **WhatsApp da clínica**, **Reconectando** ("Esperando o WhatsApp ler o código…"), **Voltando**, **Falta conectar** (o estado do alto de quem nunca conectou), **Estou no celular da clínica**, **Trocar o número** | — | — | — | — | 23 `qr`, `status`; 24 `whatsapp_estado` |
| Botão que abre o teste | **Testar a assistente** | Testar | — | — | — | 23 `testar`, `teste.html` |
| Conversa de exemplo do site | **Teste a assistente** (mini teste) | — | — | Crescimento (bloco Mini testes) | Central › Avisos (Vendas, DEC-184) | workflow 40, `mini_teste` |
| Clínica interna da RXSync | **clínica de teste** | — | — | clínica de teste da cobrança | — | `interna` |
| Lista de quem espera vaga | **Lista de espera** | Espera; "Fila de espera" (Funções, até a DEC-273) | — | Lista de espera | — | `fila_espera`, `func_fila`, `agenda_fila` |
| Histórico de entradas no painel | **Acessos recentes** | Acessos recentes | — | **Acessos recentes** (era "Histórico do painel" até a entrega 5) | "Novo acesso ao painel" | `acessos_recentes`, `cliente_painel_historico` |
| Oferecer horários colados | **Agrupar pacientes** | Agrupar pacientes | — | Agrupar pacientes (era "Empilhamento" até a entrega 5) | — | `func_empilhamento` |
| Marcar uma consulta pela equipe | **Nova consulta** | Nova (Agenda), Lançar consulta (Hoje) | — | — | — | `agenda_criar` |
| Fechar um horário | **Bloquear horário** | escrever "BLOQUEIO" no Serviço | — | — | — | `agenda_criar` com `servico = BLOQUEIO` |
| A equipe viu a consulta nova | **Vista** | Visto | — | — | — | `agenda_visto`, `agendamentos.visto` |
| Pagamento da consulta | **Paga / Não paga** | Paga, Paga (remarcada), NÃO PAGA | — | — | — | `agenda_pago`, `pago_em`, `pago_origem` |
| Ajustes da agenda | **Agenda › Ajustes da agenda** (botão "Ajustes da agenda"; antes "Horários", DEC-197) | aba Horários | "Ajustes da agenda" | — | "Agenda › Ajustes da agenda" | 12, 13, 32, `sql/092` citam; o endereço continua `#agenda/horarios` |
| A grade da semana | **Horários de atendimento** | Dias e horários de atendimento | grade de horários | grade | — | `grade_horarios`, `agenda_grade_*` |
| O horário que ela informa | **Horário de funcionamento** (campo) | Horário de funcionamento | idem | — | — | `horario_funcionamento` |
| Cobrar o paciente | **Receber dos pacientes** (Agenda › Ajustes da agenda); a escolha "Como a clínica recebe": **Meus links de pagamento** ou **Asaas da clínica** (DEC-197) | Pagamento (Horários) | — | — | "Agenda › Ajustes da agenda › Receber dos pacientes" (a busca acha "Pagamento") | `func_pagamento_link`, workflow 32 |
| A assinatura da clínica com a RXSync | **Conta › Plano e pagamento** ("Sua assinatura RXSync") | Plano e pagamento | plano e ciclo | ficha › Cobrança | "Conta › Plano e pagamento" (e-mail do 23, desde a entrega 5, e a resposta do 23 ao site, desde o PR B de 27/10/2026) | `assinatura_*` |
| As funções ligáveis da assistente | **O que ela faz** | Funções da assistente | — | Plano e recursos › botões `func_*` | — | os `func_*` |
| Agenda separada por médico | **Agenda por médico** | Agenda por médico | site e `contratar.html`: "Agenda por profissional" (**exceção**, DEC-198: o site fala também com dentista, psicólogo e fisioterapeuta) | Agenda por médico | — | `func_medicos`, `rx_modo_medicos` |
| Perguntas da pré-consulta | **Perguntas antes de agendar** | idem | site e `contratar.html` desde a DEC-198 (antes "Perguntas antes de marcar") | Perguntas antes de agendar (em Agregados, era "Pré-consulta" até a entrega 5) | Termos: "pré-consulta" | `func_preconsulta`, `perguntas_preconsulta` |
| A chave das perguntas com o Reservio, só com ele conectado e a chave de cima ligada (DEC-381) | **Também com o Reservio**; fora da página ("O que ela faz"), **Perguntas antes de agendar também com o Reservio**; o estado **Pausada com o Reservio** (no índice e em "O que ela faz"; a linha e o estado só com o Reservio ligado e conectado, a `rsvOn()`, e o `status` do 12 só com o Reservio ligado, DEC-384) | — | — | — | — | `func_preconsulta_reservio` (`sql/202`) |
| A pergunta de um serviço do Reservio (DEC-381) | **Serviço do Reservio: (nome)** (o grupo e a opção de "Vale para"; sem o nome, só **Serviço do Reservio**, uma vez, DEC-384; "(não oferecido)" no que a assistente deixou de oferecer); as etiquetas **Não é feita com o Reservio** (a de um tipo, com o Reservio) e **Só com o Reservio** (a de um serviço, sem ele) | — | — | — | — | `perguntas_preconsulta.reservio_servico_id` |
| Feriados (1 chave desde o `sql/072`, S12) | **Não atender em feriados** (um controle, que grava o `func_feriados`) | "Bloquear feriados" (Funções, até a DEC-273) e "Não atender" (Feriados) | — | — | — | `func_feriados` (o `feriados_config` guarda a cidade, os facultativos e as exceções) |
| Lembretes (2 controles no banco) | **Lembretes de consulta** (um controle) | "Lembretes de consulta" (Funções) e os horários (Mensagens automáticas) | — | — | — | `func_lembretes` + `lembrete_horarios` |
| WhatsApp conectado e a assistente no ar (DEC-331) | **"Conectado, a assistente está respondendo"**; desconectado (a queda confirmada): **"Desconectado, a assistente parou"**, e ela volta sozinha ao reconectar, sem botão | Conectado; Desconectado | — | — | — | 29 `assistente_estado` (`pausa_motivo` "desconectado"); `cadastro.pausa_conexao_em` (`sql/177`) |
| Pausa pedida pela clínica | **Pausada** (em palavra: "A assistente está pausada", pela RXSync a pedido da clínica, e quando; sem botão: a volta é com a RXSync, DEC-334) | Assistente pausada | — | "Pausar a pedido da clínica" (só a Central) | — | 29 `assistente_estado` (`pausa_motivo`); `pausa_pedido_em` (`sql/165`); o pausar e o retomar do painel saíram (`sql/180`) |
| Parada por falta de pagamento | **Suspensa** | Assistente suspensa | — | Suspenso | "Assistente suspensa por falta de pagamento" | `status = 'Suspenso'` |
| A clínica que paga por Pix combinado fora do Asaas (DEC-223) | **Pagamento por Pix combinado com a RXSync** (situação em Conta › Assinatura e WhatsApp › Plano e pagamento; sem cobranças nem "Pagar agora") | — | — | ficha › Cobrança ("Recebi em dinheiro") | não recebe "Pagamento em atraso" nem "Assistente suspensa" | `pagamento_fora_asaas`, 24 `pix_combinado`, `sql/108` |
| O WhatsApp da clínica caiu depois do go-live (DEC-223) | **WhatsApp desconectado** (faixa: "WhatsApp desconectado: a assistente não está respondendo.", botão "Reconectar"; quando o próprio WhatsApp desfez o aparelho, DEC-257: "WhatsApp desconectado pelo WhatsApp: precisa reconectar para a assistente voltar a responder.") | — | — | Avisos (Alertas): "WhatsApp DESCONECTADO" | "WhatsApp desconectado — (clínica)" | vigia do 23 (`estado_workflows`, marca `clinica`: só estado real, nunca queda geral), 24 `conta.whatsapp_desconectado` e `conta.whatsapp_precisa_ler` (DEC-257) |
| O perfil | **Conta** | Conta | — | — | "Conta" e o nome da página | — |
| O que espera a equipe em Hoje (pedido de pessoa, urgência, consultas novas, não pagas, sem telefone, sem lembrete, documentos, o que fazer no Reservio) | **Precisa de você** (título do bloco em Hoje) | — | — | assunto "Precisa de você" (era "Precisa de você" até a DEC-187) | notificação "Um paciente precisa de você" | `agenda_chamados`, `atendimento_chamados`, DEC-171 |
| Marcar se o paciente veio | **Chegou / Faltou** (na consulta que já começou) | — | — | — | — | `agenda_comparecimento`, `sql/075` |
| Marcar que o paciente confirmou a presença à equipe | **Confirmou** (na consulta que ainda não começou, DEC-597) | — | — | — | — | `agenda_presenca`, `sql/361` |
| As consultas de amanhã sem confirmação | **Sem confirmar** (filtro da Agenda) | — | — | — | — | `presenca_confirmada`, DEC-597 |
| O serviço opcional de R$ 999 (era a taxa de implantação) | **Implantação completa** | taxa de implantação | "Quero a Implantação completa" (opcional) | ficha › Contato "Implantação completa"; ação "Cancelar a cobrança da implantação" | "Implantação completa — RXSync" | `implantacao_completa`, `implantacao_suporte_ate`, DEC-182 |
| As dicas da primeira vez em cada tela | **Tour**; "Rever o tour" (Conta › Ajuda) | — | — | — | — | `painel_usuarios.tour`, `tour_ler`, `tour_marcar` (29), DEC-178 |
| Pôr o painel ou a Central na Tela de Início | **Instalar** ("Instalar o painel", uma linha em Hoje; "Instale a Central", cartão no fim de Hoje) | — | — | cartão em Hoje; passo a passo também em Mais › Segurança | — | manifest, `painel/app.js`, `central/fonte/11_app.js` |
| Aviso no aparelho | **Notificações** ("Ativar notificações"; uma delas é **notificação**, nunca "aviso", DEC-239) | — | — | Mais › Segurança (bloco Notificações neste aparelho) (por assunto) | — | `painel_push`, `central_push`, DEC-181 |
| Avisos internos da RXSync | **Avisos** (Central › Avisos, a central de avisos); um deles é **aviso interno** (DEC-239) | — | — | Avisos (antes, só o resumo, sem o texto) | "Alerta na Central" (só os urgentes) | `central_avisos.texto`, os nós `Notificar (…)`, DEC-179, DEC-184 |
| Pôr mais um item numa lista | **Adicionar** ("Adicionar médico", "Adicionar tipo de consulta") | — | "Adicionar" (listas do onboarding) | — | — | — (a FAQ também, "Adicionar pergunta", desde a DEC-187) |
| Mandar de novo à clínica onde fica o painel e como entrar | — | — | — | **Reenviar o endereço do painel** (ficha › Ações; antes "Reenviar o link do painel") | "Como entrar no Painel RXSync" | `link_painel_reenviar`, DEC-212 |
| Tirar do painel todo mundo que está dentro | — | — | — | **Encerrar todos os acessos** (ficha › Ações, nível 3; antes "Gerar um link novo do painel") | "Acessos ao Painel RXSync encerrados" | `link_painel_novo`, DEC-212 |
| Não deixar ninguém da clínica entrar no painel | — | — | — | **Bloquear a entrada** e, para desfazer, **Liberar a entrada** (ficha › Ações, nível 2) | nenhum | `cliente_bloquear`, `cliente_desbloquear`, DEC-570 |
| Nome da clínica que o paciente vê | **Nome da clínica** | Nome da clínica | idem | nome de exibição | — | `nome_exibicao` |
| O painel do administrador | — | — | — | **Central** ("Central RXSync" quando precisa do nome inteiro) | "Central RXSync" | exceção: "painel admin" no bloco comum do `CLAUDE.md`; DEC-239 |
| Quem contrata o RXSync | **clínica** (em tudo o que a clínica lê) | — | clínica | **cliente** só na Central (área "Clientes") e no código | clínica | exceções: `cliente_id` ("o código da clínica"), `cadastro`, "assinante" (o 31); DEC-239 |
| O aviso ao sistema da clínica (Enterprise) | **aviso de evento** | — | — | aviso de evento | — | as tabelas `avisos_*`; DEC-239 |
| O resumo de cada consulta e o do dia | **resumo do paciente** e **resumo da agenda** (a legenda "Resumo da conversa" da Agenda passou a "Resumo do paciente", DEC-273) | — | — | — | — | as colunas `briefing*`; DEC-239 |
| A janela do site onde o visitante deixa a dúvida para a Maria (a IA da RXSync) | — | — | — (o botão do canto do site) | — | **chat do site** para o visitante: o título da janela é **"RXSync"**, com a linha "Atendimento automatizado", sem o nome da Maria nem "assistente virtual" (DEC-291); **chat da Maria** só nos documentos e no código (nunca "Assistente" sozinho: "Assistente" é a IA da clínica) | `assets/chat-maria.js`, workflow 45; DEC-266, DEC-291 |
| O que a RXSync grava quando alguém envia pelo chat da Maria | — | — | — | **pedido do chat** (em Leads, "Chat do site") | "Pedido do chat" | `chat_pedidos`, `CHAT-NNN`, `sql/125`; DEC-266 |
| O programa de indicação (DEC-297) | **Indicar uma clínica** (a linha e a página, a partir da parte 3) | — | — | **Indicações** (o bloco do Financeiro e a lista Financeiro › "Ver as indicações", com os filtros Para conferir, Em andamento, Meses ganhos e Não valeram); **Indicação** (o bloco da ficha › Cobrança) | "indicação" | `indicacoes`, `indicacao_ligada`, `sql/147`; DEC-297 |
| O código de quem indica | **Seu link de indicação** (a partir da parte 3) | — | — | **Código dela** | o link do contratar com `?indicacao=` | `cadastro.indicacao_codigo`, `sql/147`; DEC-297 |
| O prêmio de quem indica e o de quem é indicado | **mês grátis** e **15% de desconto na primeira mensalidade** | — | — | **Meses grátis** (ganhos, usados, a usar) e **Descontos de 15%** | "1 mês grátis" e "15% de desconto na primeira mensalidade" | `indicacoes.estado`, `indicacoes.desconto_valor`; DEC-297 |
| O paciente que pediu para não receber o que a clínica inicia (retorno, convite para voltar, convite do Google) | **Não contatar** (filtro e etiqueta; botões "Marcar como não contatar" e "Voltar a contatar", DEC-273) | — (antes da DEC-273, os botões "Não quer receber avisos" e "Voltar a enviar avisos") | — | — | — | `paciente_nao_contatar`, `pacientes.nao_contatar_em` |
| Criar a conta nova pelo site (o D1) | — | — | **Criar a conta** (o botão do `contratar.html`; a página "Comece os 7 dias grátis") | — | "Código para criar a sua conta na RXSync" | 20 `conta_pedir` e `conta_confirmar`, `sql/136`; DEC-285 |
| O mínimo da conta nova, no primeiro acesso (o D3) | **Sobre a clínica** (botão "Continuar"; depois, os campos vivem em Assistente e em Agenda › Ajustes da agenda) | — | — | — | — | 29 `conta_minimo`, `sql/136`; DEC-285 |
| O responsável técnico no D3 (a cláusula 9.2) | a dobra **Responsável técnico (opcional)**, com **Nome do responsável técnico**, **Registro no conselho** e a caixa "Declaro, como responsável técnico (…), que revisei e aprovo o conteúdo acima…" | — | — | — | — | 29 `conta_minimo`, `sql/151`; DEC-301 |
| Quem atende e a duração no D3 (o mínimo para oferecer horário) | **Quem atende** e **Duração da consulta** (depois, em Assistente e em Agenda › Ajustes da agenda) | — | — | — | — | 24 `salvar` (`profissionais`, `duracao_padrao_min`); DEC-395 |
| A conversa de teste no primeiro acesso, entre o D3 e a agenda | **Veja a assistente responder** (botão **Testar a assistente**, depois **Abrir a conversa** e **Continuar**; o link **Agora não**) | — | — | — | — | 23 `testar`; DEC-580 |
| As consultas já marcadas, antes do número (o passo "Agenda" do primeiro acesso, entre o D3 e o D4) | **As consultas já marcadas** ("Sim, preciso lançar as consultas", "Sim, mas quero conectar agora", "Já lancei todas as consultas marcadas" quando o painel já tem, "Não, a agenda está vazia"; botão **Continuar**); **Lance as consultas já marcadas** (**Importar de outro sistema**, **Lançar uma por uma** e **Mandar fotos por e-mail**; os dois primeiros abrem o painel sem conectar, com a faixa "Terminou de lançar as consultas?" e o botão **Conectar o WhatsApp**). Conectou sem lançar: em Hoje, **A assistente ainda não marca consultas**, com **Ligar a marcação** | — | — | — | o e-mail "Sua conta na RXSync foi criada" e o aviso "Teste novo" (`sql/211`) | 24 `agenda_listar` (só conta as futuras) e `salvar` (`func_agendamento`); DEC-395, DEC-579 |
| O WhatsApp no D3 do cadastro antigo sem o número | **WhatsApp da clínica** | — | — | — | — | 29 `conta_minimo` (`primeiro_numero`), `sql/151`; DEC-301 |
| O próximo assunto que falta, no Hoje (o D5) | **Próximo passo** (nos "Primeiros passos") | — | — | — | — | — (só na tela, do que o painel já lê); DEC-301 |
| O que a clínica contrata, antes de pagar (o D6) | **Resumo do contrato** (Prazo e cancelamento, Implantação completa, Limite de mensagens, O que a assistente não faz e o link "Termos de Uso") | — | — | — | — | 24 `assinatura_ver` (a franquia e a Implantação completa); DEC-302 |
| Conectar o WhatsApp no primeiro acesso (o D4) | **Conectar o WhatsApp** (depois, Conta › WhatsApp da clínica) | — | — (o `conectar.html` saiu, DEC-301) | — | — | 23 `qr` e `status`; o passo vem do `primeiro_acesso` do 29, `sql/138` e `sql/151`; no fim, como testar: de outro celular, que não seja o que recebe os avisos, e as 12 horas de silêncio (DEC-443 e DEC-446); DEC-285, DEC-301 |
| Copiar o código de 8 letras e números do D4 | **Copiar o código** | — | — | — | — | — (só na tela); DEC-285 |
| A pergunta do D4, antes do código: o número que a assistente vai atender | **Qual número vai atender os pacientes?** (o WhatsApp do cadastro como sugestão, "Outro número" e o botão **Pedir o código**; na tela do código, **Trocar o número** volta à pergunta) | — | — | — | — | 23 `qr` com o `numero`, `rx_conexao_numero` (`sql/157`); DEC-310 |
| Pedir outro código quando o WhatsApp não conectou | **Pedir um código novo** | — | — | — | — | 23 `qr`; DEC-285 |
| Falar com uma pessoa da RXSync no D4 | **Preciso de ajuda** (abre o chat do site, `/?suporte=1`, noutra aba) | — | — | — | — | — (Q-CP3-2); DEC-285, DEC-580 |
| A caixa da janela de remarcar (arrastar para remarcar, DEC-363) | **Avisar o paciente no WhatsApp** (vem marcada, com o texto que sai em 1 minuto) | — | — | — | o aviso ao paciente | 24 `agenda_editar` (`avisar_paciente`), `agenda_aviso_previa`; DEC-366 |
| O botão secundário da janela, depois de arrastar | **Voltar ao horário antigo** (na folha do celular, "Escolher outro horário") | — | — | — | — | — (só na tela) |
| A lista da folha "Remarcar" | **Horários livres** | — | — | — | — | 24 `agenda_livres`; com o Reservio, 12 `horarios` |
| O formulário de data e hora, na folha "Remarcar" | **Outro dia ou hora à mão** | o formulário "Remarcar" | — | — | — | 24 `agenda_editar` |
| A mensagem rápida depois de remarcar | **Remarcada para (dia, hora)**, com "Desfazer" (sem ele com o Reservio) | — | — | — | — | 24 `agenda_editar` (`desfazer_aviso`) |

## 3. Caminhos que o servidor cita

Desde a #219, todo caminho escrito ("X › Y") no servidor (respostas, e-mails, avisos, as instruções das assistentes) e
nas telas é **o caminho de toque que existe hoje**, e os dois verificadores conferem: o `verificar.mjs` daqui (workflows
e a versão em vigor de cada função do banco) e o `verificar_site.mjs` do `rxsync-website` (site, painel, Central, guias, Termos e
Política). A lista dos caminhos válidos é uma só, gravada pelo `scripts/testes/painel_alcance.mjs --gravar` do `rxsync-website` a
partir do painel e da Central (`scripts/caminhos_validos.json`, copiada para cá). Convenções: o ⋯ pode ser escrito "⋯",
"⋯ Mais" ou "Mais"; um item do ⋯ pode ir só até os dois-pontos ("Organizar"); a ficha de alguém vai entre parênteses
("Clientes › (a clínica)"); o nome de um botão vai entre aspas no fim ("Conta › WhatsApp da clínica, botão
“Reconectar ou trocar o número”").

**Revisão completa (DEC-208, 10/11/2026).** A lista gravada passou a guardar também os **botões de cada tela**
("botoes": botões, links, abas e chaves, também os das folhas), o **catálogo dos campos do painel com o lugar de cada
um** ("campos"), o caminho mais curto de cada tela ("telas") e os nomes inventados do teste ("exemplos"). Com isso:
o nome de botão entre aspas no fim de um caminho é conferido com os botões daquela tela; o `verificar.mjs` confere também
este mapa (`docs/mapa/`), o `docs/lgpd/`, o `README.md`, o `CLAUDE.md` e a descrição do PR; e os documentos históricos
(`docs/decisoes.md`, `docs/front/plano.md` e `docs/planos/`) levam a marca "caminhos-antigos: começo"
no alto e ficam de fora. Num documento atual, a lista do que mudou de nome fica entre "caminhos-antigos: começo" e
"caminhos-antigos: fim" (como a tabela abaixo).

**As assistentes (DEC-207).** Os lugares que o assistente de gestão (13) e o da Central (06) podem citar, com o que
fica em cada um, são gerados desta lista (`scripts/ia_listas.mjs --gravar`), e cada resposta passa pelo "Conferir
caminhos da resposta" antes de sair: caminho que não existe é trocado pelo certo ou por 'procure "…" na lupa do
painel'.

Os caminhos antigos que o servidor citava e o que ficou (PR da #219):

<!-- caminhos-antigos: começo (a tabela guarda os nomes de antes) -->

| Caminho antigo | Quem citava | Agora |
| --- | --- | --- |
| Conta › WhatsApp (› Reconectar) | 23, `sql/040`, `042` | Conta › WhatsApp da clínica, botão "Reconectar ou trocar o número" (23 e `sql/079`); sem o código em uns 45 segundos, a tela diz que a RXSync foi avisada (o 23, `qr_nao_veio`, `sql/116`, DEC-243). O código vem direto, também com a conexão travada (o 23 desfaz a sessão antes); no celular da clínica (tela estreita), o código de números (8 letras e números, que muda a cada poucos segundos), com "Mostrar o código QR" para trocar (DEC-251) |
| Agenda › Ajustes da agenda › Pagamento | 32, `sql/044` | Agenda › Ajustes da agenda › Receber dos pacientes (32 e `sql/079`) |
| Agenda › Integração | 12 | Agenda › Ajustes da agenda › Integração e planilhas › Reservio (12) |
| Central › Marketing (› Leads) e Central › Números de WhatsApp | `sql/031`, `032`, `058` | saíram com a prospecção (DEC-224) |
| Central › Análise › Crescimento | 40, 41 | Central › Leads (desde o `sql/124`, DEC-264; antes, Central › Crescimento) |
| Central › Ajustes | 50, `sql/062` | Central › Ajustes da Central (50 e `sql/079`) |
| Pacientes › Organizar › Importações | painel | Pacientes › Organizar › Importações |
| Conta › Cancelar e excluir a conta | `conta-excluir.html` | Conta › Plano e pagamento › "Cancelar e excluir a conta" |

<!-- caminhos-antigos: fim -->

Os que já batiam continuam: Conta › Plano e pagamento, Conta › Baixar meus dados, Conta › Assistente de gestão, Conta ›
Acessos recentes, Agenda › Ajustes da agenda, Agenda › Documentos, Assistente › Mensagens automáticas, Assistente ›
Informações extras (os títulos de grupo, como "Assinatura e WhatsApp", podem aparecer no meio ou não).

## 4. Os e-mails

Todos saem pelo Resend. A entrega 5 muda só o visual (P12, onda 6) e o texto, com a cópia nova do n8n pedida antes.
"Painel" = o e-mail leva ao painel (`rxsync.com.br/painel/` desde o PR B de 27/10/2026, S14; antes, à página do painel antigo).

| Workflow | Assunto | Quando | Painel |
| --- | --- | --- | --- |
| 20 | Sua contratação foi registrada — RXSync / Seu teste grátis de 7 dias foi registrado — RXSync | aceite no `contratar` | — |
| 30 | Primeira mensalidade da RXSync — seu link de pagamento | contratado, primeira cobrança; com a Implantação completa contratada, o e-mail mostra também a cobrança dela e o botão "Pagar a Implantação completa" (pente fino da camada 4, T-02) | — |
| 30 | Pagamento confirmado — próximos passos da RXSync | primeiro pagamento | — |
| 30 | Continue com a RXSync — seu link de pagamento | teste encerrado, cobrança | — |
| 30, 31 | Pagamento confirmado — sua assistente voltou ao ar | pagou depois de suspensa | — |
| 21 | Falta pouco, (representante) — configure sua assistente (no teste e no contratado; o assunto antigo "Falta pouco para a sua assistente ir ao ar" é o do 25, contrato pago e parado) | link do onboarding | — |
| 24, Central (04) | Seu link para conectar o WhatsApp — RXSync | link de conexão novo (antes do go-live) | — |
| 23 | Sua assistente está no ar — (clínica) | go-live | **sim** (como testar de outro celular e a pausa de 12 horas, DEC-443; "Entrar no painel"; no teste, cita Conta › Plano e pagamento desde a entrega 5; o botão de reconectar com o nome de verdade, "Reconectar ou trocar o número", desde o pente fino da camada 4, T-04) |
| 23 | Seu ambiente de teste está pronto — (clínica) | a primeira vez que a clínica abre o "Testar a assistente" (DEC-620) | — |
| 29 | Código para entrar no painel — (clínica) | entrar, criar ou trocar a senha | — |
| 29 | Senha do painel criada (ou trocada) — (clínica) | criar ou trocar a senha | **sim** |
| 29 | Novo acesso ao painel — (clínica) | entrada nova | — |
| 29 | Acesso bloqueado num aparelho — (clínica) | lembrança copiada | — |
| 29 | Convite para o painel da RXSync — (clínica) | Conta › Pessoas › Equipe, botão Convidar | **sim** ("Criar senha") |
| 29 | Confirme o cancelamento e a exclusão da conta — (clínica) | Cancelar e excluir a conta | — (leva ao `conta-excluir.html`) |
| Central (04) | Encerramento da assinatura RXSync agendado | ficha › Ações › agendar o cancelamento | — |
| 24, Central (04) | Cancelamento desfeito — RXSync | Desistir do cancelamento (painel) ou desfazer (Central) | — |
| 24 | Seu plano mudou para (plano) — RXSync | Conta › Plano e pagamento, ao trocar de plano | — |
| Central (04) | Sua assinatura RXSync mudou | ficha › mudar o plano ou o preço | — |
| 25 | Seu teste grátis vai até (data) — RXSync | 2 dias antes do fim do teste | — |
| 25 | Seu teste terminou… | fim do teste | — |
| 25 | Pagamento confirmado — sua assistente voltou ao ar / continua no ar | pagou o teste | — |
| 25 | Sua assistente ainda não foi ao ar / Seu pedido na RXSync é encerrado em (data) | contratado parado (dias 23 e 30) | — |
| 23 | WhatsApp desconectado — (clínica) | a vigia confirma a queda (10 minutos fora do ar, DEC-223 e DEC-257; com o aparelho desfeito pelo WhatsApp, na hora, com o assunto "WhatsApp desconectado pelo WhatsApp: é preciso reconectar — (clínica)"); cita Conta › Assinatura e WhatsApp › WhatsApp da clínica e o botão de reconectar | **sim** ("Abrir o WhatsApp da clínica no painel") |
| 31 | Pagamento em atraso — RXSync | 5 dias de atraso (nunca para quem paga por Pix combinado, DEC-223) | — |
| 31 | Assistente suspensa por falta de pagamento — RXSync | 10 dias de atraso (nunca para quem paga por Pix combinado, DEC-223) | — |
| 31 | Cancelamento concluído — RXSync | dia do `cancelar_em` | **sim** (15 dias para baixar e sair) |
| 31 (banco) | Você ganhou 1 mês grátis — RXSync | o mês ganho por indicação: no mensal e no anual parcelado, depois que a cobrança sai do Asaas; no anual à vista e no Pix combinado, ao ganhar (DEC-454, `sql/255`) | — |
| 31 | Histórico das conversas — (clínica) | Central › Clientes › (a clínica) › Ações | — |
| Central (04) | Como entrar no Painel RXSync | ficha › Ações, "Reenviar o endereço do painel" | **sim** |
| Central (04) | Acessos ao Painel RXSync encerrados | ficha › Ações, "Encerrar todos os acessos" | **sim** |
| 01 | Falha no n8n (no workflow de avisos) | interno, para a RXSync | — |
| 02 | Alerta na Central | aviso de Alertas ou falha (e o "Mandar alerta de teste"), só ao e-mail de cadastro da Central, sem o texto (DEC-179) | — |
| 04 (banco) | Código de entrada na Central: (código) | entrar, criar ou trocar a senha da Central (DEC-186) | — |
| 30 | Implantação completa — RXSync | quem marcou a Implantação completa, junto com a primeira cobrança (DEC-182; antes, "Taxa de implantação") | — |
| 25 | Conecte o WhatsApp hoje e comece o teste · Seu teste: o que a assistente fez ontem · Seu teste: o que a assistente fez nesta semana (e os outros da jornada do teste) | jornada do dia 0 ao dia 5 do teste grátis (DEC-166, `sql/068`); o da semana na clínica com a frequência semanal (DEC-330, `sql/176`) | — |
| banco (`termos_versoes`, `termos_avisos`) | Termos atualizados (a faixa, com o aceite antecipado) | desde a publicação da versão nova; sem o aviso por e-mail, "A versão nova está disponível para aceite", sem data; com ele, "Valem para a sua clínica depois de" a data do aviso mais 30 dias (DEC-290; antes, a chave de cada versão na Central, da `termos_v8` à `termos_v12`) | — |

Regras da onda 6 (P12): fonte do sistema (Arial ou Helvetica), cores escritas em cada elemento, 600 px de largura,
fundo branco, logo em PNG, botão feito com tabela na cor da marca `#0A5148`, corpo de 16 px, sem SVG, sombra ou fundo
escuro. Feito na entrega 5 (26/10/2026): os e-mails do n8n no próprio workflow e os do banco pela moldura do
`sql/064`; o logo é o `assets/email/rxsync-email.png` do site; o `verificar.mjs` confere (ver `clientes.md`).

## 5. As 5 jornadas de quem usa

Contadas por quem usa, não pelo servidor (as do servidor estão em [jornadas](jornadas.md)). Entre colchetes, onde cada
passo acontece; ⚠ marca um buraco e diz como o rebranding cobre (ou por que fica de fora).

**1. Visitante → primeiro dia**

1. [Site] "Teste a assistente agora" (5 mensagens) → [Central] Avisos (Vendas) → [Central] Crescimento (bloco Mini testes).
2. [Site] "Testar 7 dias grátis" → [Contratar] nome, e-mail, WhatsApp e o aceite → [E-mail] código de 6 dígitos → a conta
   criada abre o painel (DEC-285) → [Central] Leads, "Criou a conta".
3. [Painel] "Sobre a clínica": o nome, o que atende, o endereço e os horários. O resto muda depois em Assistente e em
   Agenda › Ajustes da agenda.
4. [Painel] "Veja a assistente responder" (dá para pular) → [teste.html] (DEC-580).
5. [Painel] "As consultas já marcadas": lançar a agenda, dizer que está vazia ou conectar já, com a marcação desligada
   (DEC-579).
6. [Painel] "Conectar o WhatsApp": o código ou o QR → conectado, e os 7 dias grátis começam.
7. Até o fim do teste: [Painel] Conta › Plano e pagamento, "Escolher o plano" → paga → [E-mail] pagamento confirmado.
8. [E-mail] "Sua assistente está no ar" → "Entrar no painel" (`rxsync.com.br/painel/`). A "aba Assinatura" saiu do e-mail na entrega 5 e da resposta do 23 ao site no PR B de 27/10/2026 (S7).
9. Nas outras vezes, entra só com um código no e-mail ou cria a senha: código → senha → [Central] Avisos (Painel) "criou a
   senha".
10. [Painel] Hoje. ⚠ Hoje a tela abre vazia: o painel novo mostra "Primeiros passos" (seção 8), marcados pelo que o
    servidor já manda.
11. (equipe) [Painel] Conta › Pessoas › Equipe, botão Convidar → [E-mail] convite → [Painel] Criar senha.

**2. Dia a dia da clínica**

- Equipe: abre pelo aparelho lembrado (ou e-mail, senha e código) → Hoje: as consultas de hoje e as novas → toca numa
  consulta → paga, enviar link, remarcar, cancelar (abrir já marca como vista) → paciente ligou: Agenda › Nova consulta
  consulta (ou Bloquear horário) → Documentos e Lista de espera. ⚠ O momento mais importante (o paciente pede uma pessoa
  ou tem urgência) acontece fora das telas, no WhatsApp de avisos (S3).
- Dono: Hoje (a assistente está no ar?) → [WhatsApp] resumo do dia (Gestão) → assistente de gestão no chat ou no
  WhatsApp → de vez em quando Assistente, Agenda › Ajustes da agenda e Resultados; raro, a Conta.

**3. Paciente → agenda → lembrete → pagamento**

1. [WhatsApp] o paciente escreve → a assistente se apresenta → horários livres → (perguntas antes de agendar) → consulta
   confirmada.
2. (se ligado) [WhatsApp] link de pagamento → página do Asaas ou do banco.
3. [Painel] a consulta aparece em "precisa de você" (não vista) → a equipe abre → vista.
4. [WhatsApp] lembretes (com o link, se não pagou) → "vou" → presença confirmada (a linha muda sozinha).
5. Pagou: pelo Asaas da clínica, o painel marca "Paga" sozinho; pelo link fixo, a equipe marca na mão. Agenda ›
   Ajustes da agenda › Receber dos pacientes diz qual vale, na escolha "Como a clínica recebe" (DEC-197).
6. Cancelou → a vaga vai para a Lista de espera → [WhatsApp] oferta ao próximo.
7. Depois: [WhatsApp] pesquisa → nota baixa vai ao WhatsApp de avisos → [Painel] Resultados › Avaliações; convite do
   Google.

**4. Jean: venda → cobrança** (a prospecção saiu em 01/12/2026, DEC-224)

1. [Site] formulário → o e-mail do lead ao Jean e [Central] Avisos (Vendas) "veja na Central › Leads" (era o "Funil" e, até o `sql/124`, o Crescimento) → [Central] Leads, o lead → o Jean chama pelo WhatsApp dele e toca em "Já respondi".
2. Cliente novo: Clientes (filtro Implantação) → ficha, Caminho da clínica → Ações (reenviar onboarding, link de conexão, link
   do painel).
3. Acompanhamento: Hoje → ficha (Acessos recentes, uso, WhatsApp). ⚠ A ficha usa rótulos diferentes do painel: a
   entrega 5 aplica o dicionário (seção 2). O "Pedir ajuda para configurar" chega em Central › Avisos e, desde o `sql/071` (S9), num aviso no alto da ficha da clínica, na Central.
4. Cobrança: Financeiro e ficha › Cobrança → [Central] Avisos (Financeiro; os urgentes também por e-mail e notificação, DEC-179 e DEC-181).

**5. Saída do cliente**

- O dono pede: Conta › Dados e contrato › Baixar meus dados → Conta › Plano e pagamento, botão Cancelar e excluir a conta (no fim) → [E-mail] link de 24
  horas → [conta-excluir] Confirmar. Mensal: segue 30 dias, com "Desistir do cancelamento"; anual: vira pedido. No dia:
  [E-mail] "Cancelamento concluído" → [Painel] 15 dias só para baixar e sair → (se pedir) [Central] Enviar conversas →
  dia 15, dados apagados.
- Teste não pago: "Seu teste grátis vai até…" → "Seu teste terminou" → a assistente para → [Painel] "Pagar o teste
  agora" → pagou: volta ao ar; não pagou: apagado em 15 dias.
- Atraso: "Pagamento em atraso" (5 dias) → "Assistente suspensa" (10 dias) → pagou: volta ao ar.
- Nunca foi ao ar: "Sua assistente ainda não foi ao ar" → "Seu pedido na RXSync é encerrado em…".

**As tarefas principais, passo a passo no painel novo** (meta: cada uma do dia a dia em até 3 toques a partir da aba):

| Tarefa | Quem | Passos |
| --- | --- | --- |
| Ver o dia | equipe, dono | abrir o painel (Hoje) |
| Ver e marcar como vista uma consulta nova | equipe | Hoje, "N consultas novas para ver" → tocar na consulta |
| Marcar paga | equipe | Agenda → selo "Não paga" na linha |
| Nova consulta | equipe | Agenda › "Nova consulta" → preencher → Salvar |
| Bloquear horário | equipe | Agenda › ⋯ › Bloquear horário → Salvar |
| Remarcar | equipe | Agenda (Dia ou Semana) → arrastar a consulta → Remarcar; ou Agenda → consulta → Remarcar → o horário livre → Remarcar (DEC-363) |
| Cancelar | equipe | Agenda → consulta → Cancelar → confirmar |
| Enviar o link de pagamento | equipe | Agenda → consulta → Enviar link → confirmar |
| Achar um paciente | equipe | Pacientes → buscar → tocar |
| Conectado ou desconectado (sem botão, DEC-334) | dono, equipe | estado no alto (só leitura) |
| Testar a assistente | dono | estado no alto › Testar › confirmar |
| Mudar o horário de atendimento | dono | Agenda › Ajustes da agenda › Horários de atendimento → Salvar |
| Mudar um preço | dono | Assistente › O que ela sabe › Valores, convênios e regras → campo (salva ao sair) |
| Ver os resultados do mês | dono | Hoje › Ver resultados |
| Convidar alguém da equipe | dono | Conta › Pessoas › Equipe, botão Convidar |

## 6. As 120 ações

Todas as ações do painel de hoje, no lugar novo. Conferidas no painel antigo (`rxsync` 2393d79): cada ação do
servidor da coluna "Chama" é chamada pela página. "Quem" e "Frequência" são estimados pelas jornadas, pelo código e
pelas medidas de hoje (a conversa com clínicas não vai acontecer, decisão do Jean); o piloto da entrega 3 corrige.
Nível = nível de confirmação (seção 7, regra 8). Workflow 24 quando não diz outro.

**Frequência:** várias/dia · diária · semanal · mensal · rara · uma vez.

| # | Ação | Lugar no painel novo | Controle · como abre | Nível | Chama | Quem | Frequência |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Entrar (e-mail e senha) | Entrada | formulário · página | — | 29 `entrar` | dono, equipe | diária sem aparelho lembrado |
| 2 | Lembrar este aparelho | Entrada | caixa · no lugar | — | 29 `entrar_codigo` | dono, equipe | uma vez por aparelho |
| 3 | Confirmar o código | Entrada › Código | campo · página | — | 29 `entrar_codigo` | dono, equipe | a cada entrada sem lembrança |
| 4 | Criar senha (primeiro acesso) | Entrada | link → formulário | — | 29 `senha_pedir` | dono, equipe | uma vez |
| 5 | Esqueci a senha | Entrada | link → formulário | — | 29 `senha_pedir` | dono, equipe | rara |
| 6 | Salvar a senha nova (com "Li e aceito") | Entrada › Senha nova | formulário · página | caixa de aceite | 29 `senha_nova` | dono, equipe | rara |
| 7 | Voltar | Entrada | link | — | — | dono, equipe | rara |
| 8 | Retomar pelo aparelho lembrado | — | automático | — | 29 `retomar`, `lembranca_usada` | dono, equipe | diária |
| 10 | Aceitar os Termos novos | faixa no alto | caixa + Aceitar | caixa | 29 `termos_aceitar` (`termos_estado` ao abrir) | dono | a cada versão |
| 11 | Ver os Termos depois | faixa no alto | botão | — | — | dono | a cada versão |
| 12 | ~~Retomar a assistente~~ (saiu, DEC-334: reconectou, volta sozinha; a pausa de propósito só a Central desfaz) | — | — | — | — | — | — |
| 12b | ~~Retomar a assistente~~ (saiu, DEC-334) | — | — | — | — | — | — |
| 12c | ~~Retomar ao reconectar (DEC-317)~~ saiu (DEC-331): conectou, responde; reconectar não pergunta nada, e a parada pela desconexão volta sozinha | — | — | 0 | 29 `assistente_estado` (só relê) | dono | — |
| 13 | Ação do estado (Testar, Conectar, Pagar agora, Continuar) | Hoje, cartão de estado | botão → tela | — | `abrir` (`conta`) | dono | rara |
| 14 | Abrir uma consulta de hoje | Hoje, Consultas de hoje | linha → folha (celular) ou ao lado | — | (dados do `agenda_listar`) | equipe, dono | várias/dia |
| 14b | Ver quem pediu uma pessoa ou teve urgência, e a hora em que a assistente volta a responder; "Resolvido" (S3, `sql/067`; a hora e o chamado que sai sozinho quando a equipe responde, `sql/074`; título "Esperando a equipe" quando o paciente não pediu ninguém, DEC-493; também o aviso ao paciente que não saiu, DEC-617) | Hoje › Precisa de você (no alto) | item → "Abrir no WhatsApp"; botão "Resolvido" | 0 | `agenda_chamados`, `agenda_chamado_resolver` | equipe | várias/dia |
| 15 | Ver as consultas novas | Hoje › Precisa de você | item → Agenda, filtro Novas | — | `agenda_listar` | equipe | várias/dia |
| 16 | Ver os documentos recebidos | Hoje › Precisa de você | item → Agenda › Documentos | — | `agenda_documentos` | equipe | semanal |
| 17 | Ver as não pagas | Hoje › Precisa de você | item → Agenda, filtro Não pagas | — | `agenda_listar` (`nao_pagas`) | equipe | diária |
| 17a | Ver as sem telefone e completar (DEC-329) | Hoje › Precisa de você | item → Agenda, filtro Sem telefone → consulta → "Remarcar" → "Outro dia ou hora à mão" (DEC-369) | 5 até salvar | `agenda_listar` (`sem_telefone`), `agenda_editar` | equipe | depois de importar |
| 17a | Ver as sem lembrete e avisar o paciente (DEC-470) | Hoje › Precisa de você | item → Agenda, filtro Sem lembrete → consulta | 2 | `agenda_listar` (`sem_lembrete`) | equipe | quase todo dia |
| 17b | Ver quem não confirmou amanhã (DEC-597) | Hoje, a linha de amanhã | linha → Agenda, filtro Sem confirmar → "Confirmou" | 2 | `agenda_listar`, `agenda_presenca` | equipe | diária |
| 17a | Ver o que fazer no Reservio (DEC-248) | Hoje › Precisa de você | item → Agenda, filtro Para fazer no Reservio | — | 12 `status` (`pendencias`) | equipe | semanal |
| 18 | Ver resultados | Hoje (números do mês) | link → Resultados | — | `indicadores` | dono | semanal |
| 19 | Trocar o período (7/30/90) | Resultados | escolha · no lugar | — | `indicadores` (`dias`) | dono | mensal |
| 20 | Ler as avaliações | Resultados › Avaliações | lista | — | `agenda_avaliacoes` | dono | mensal |
| 21 | Trocar a visão (Lista, Dia, Semana, Mês) | Agenda | botões lado a lado | — | — (no aparelho) | equipe | diária |
| 22 | Anterior, Hoje, Próximo | Agenda | 3 botões | — | `agenda_listar` (`de`, `ate`) | equipe | várias/dia |
| 23 | Filtrar por médico | Agenda (só no modo médicos) | lista → folha | — | — (filtra no aparelho) | equipe | diária |
| 24 | Filtros Todos, Novas, Próximas, Passadas, Canceladas, Não pagas, com o Reservio, Para fazer no Reservio (DEC-248) e, só com alguma, Sem telefone (DEC-329) , Sem lembrete (DEC-470) e Sem confirmar (DEC-597) | Agenda | filtros com contagem | — | `agenda_listar`; 12 `status` | equipe | várias/dia |
| 25 | Nova consulta | Agenda (fixo embaixo no celular) | botão principal → folha | 1 | `agenda_criar` (o fim vai com os milissegundos do navegador; o 24 aceita desde 03/12/2026, antes recusava com `erro: dados`) | equipe | várias/dia |
| 26 | Bloquear horário | Agenda › ⋯ Mais | botão → folha | 1 | `agenda_criar` (`servico = BLOQUEIO`) | equipe, dono | semanal |
| 27 | Abrir uma consulta | Agenda | linha ou calendário → folha ou ao lado | — | (dados do `agenda_listar`) | equipe | várias/dia |
| 28 | Editar ou remarcar | Consulta | formulário · no lugar | 1 | `agenda_editar` | equipe | diária |
| 28a | Arrastar para remarcar (3.14a, DEC-363) | Agenda, nas visões Dia e Semana (computador e iPad; no iPad, segurar meio segundo) | arrastar de 15 em 15 minutos, os livres marcados → janela (nível 2) com "Avisar o paciente no WhatsApp" → "Remarcar" → mensagem rápida com "Desfazer" (sem ele com o Reservio); o bloqueio não arrasta | 1 gesto + 1 | 24 `agenda_livres`, `agenda_aviso_previa`, `agenda_editar` (`avisar_paciente`, `desfazer_aviso`); 12 `horarios` com o Reservio | equipe | diária |
| 28b | Remarcar pelos horários livres (3.14a) | folha da consulta › "Remarcar" (celular e qualquer tela) | folha "Remarcar (nome)": os dias, os horários livres a um toque e "Outro dia ou hora à mão" (o formulário de antes) → a mesma janela | 4 | 24 `agenda_livres`; 12 `horarios` com o Reservio | equipe | diária |
| 29 | Permitir encaixe | Consulta | caixa (depois do erro "conflito" ou "fora da grade"; não aparece com o Reservio conectado, DEC-248) | — | `agenda_criar` / `agenda_editar` | equipe | semanal |
| 30 | Escolher médico e tipo | Consulta | lista de escolha | — | (lista do `agenda_medicos_listar`) | equipe | várias/dia (modo médicos) |
| 31 | Enviar o link ao criar | Nova consulta | caixa desmarcada | — | `agenda_criar` (`enviar_link`) | equipe | diária (com pagamento) |
| 32 | Enviar link agora | Consulta | botão | 2 | `agenda_pagamento_enviar` | equipe | diária (com pagamento) |
| 33 | Marcar ou desmarcar paga | linha da consulta | selo-botão | 0 com Desfazer | `agenda_pago` | equipe | várias/dia |
| 34 | Marcar como vista | Consulta | automático ao abrir; "Marcar como não vista" desfaz (S10, `sql/066`) | 0 | `agenda_visto`, `agenda_visto_desfazer` | equipe | várias/dia |
| 35 | Abrir a conversa no WhatsApp | Consulta | link → app | — | — | equipe | diária |
| 35b | Ver a conversa com a assistente, só leitura (S5, `sql/077`) | Consulta | "Ver a conversa" → balões (paciente de um lado, assistente e equipe do outro), as últimas 20 | 0 | `agenda_conversa` | equipe | diária |
| 36 | Cancelar consulta | Consulta (fim) | botão de perigo → janela, com "Motivo (opcional)" (S4, `sql/075`: "O paciente pediu", "A clínica precisou desmarcar", "Marcada por engano" ou "Outro motivo", com até 100 letras) e a caixa "Avisar o paciente no WhatsApp", desmarcada, com o texto (DEC-600; some com "O paciente pediu"); a cancelada mostra o motivo; na cancelada, "Desfazer o cancelamento" (S13, `sql/066`, nível 2) | 2 | `agenda_cancelar`, `agenda_cancelar_desfazer` | equipe | diária |
| 36b | "Chegou" e "Faltou" (S4, `sql/075`) | Consulta que já começou | botões "Chegou" e "Faltou", também na própria linha (DEC-597); marcado, "Desmarcar" (com "Desfazer" no aviso rápido) | 0 | `agenda_comparecimento` | equipe | várias/dia |
| 37 | Excluir uma cancelada | Consulta (canceladas) | botão de perigo → janela | 2 | `agenda_excluir` | equipe | rara |
| 38 | Excluir todas as canceladas | Agenda, filtro Canceladas | ação em lote → janela | 2 (quantidade no botão) | `agenda_excluir` de cada cancelada que a lista mostra (desde o pente fino da camada 3, I-04; antes, `agenda_excluir_cancelados` apagava todas as da clínica, também as de outro médico e as de fora da lista) | equipe | rara |
| 39 | Exportar para Google, Outlook ou iPhone | Agenda › ⋯ Mais | botão → arquivo | — | `agenda_listar` (o arquivo é montado no aparelho) | dono | rara |
| 40 | Ver e excluir documentos | Agenda › Documentos | lista + excluir | excluir: 2 | `agenda_documentos`, `agenda_documento_excluir` | equipe | semanal |
| 41 | Ver a lista de espera | Agenda › Lista de espera | lista (só leitura) | — | `agenda_fila` | equipe | semanal |
| 42 | Editar a grade e salvar | Agenda › Ajustes da agenda › Horários de atendimento | editor · "Salvar" fixo | 1 | `agenda_grade_listar`, `agenda_grade_salvar` | dono | mensal |
| 43 | Duração, intervalo, antecedência, janela | Agenda › Ajustes da agenda › Regras da agenda | números | salva ao sair | `salvar` | dono | rara |
| 44 | Fuso horário | idem | lista → folha | salva na hora | `salvar` | dono | uma vez |
| 45 | Agrupar pacientes | idem | liga/desliga | 0 | `salvar` (`func_empilhamento`) | dono | rara |
| 46 | Agenda por médico | Agenda › Ajustes da agenda › Médicos e tipos (topo) | liga/desliga | 0 | `salvar` (`func_medicos`) | dono | uma vez |
| 47 | Adicionar médico | Médicos e tipos | campo + botão | o primeiro: 2 | `agenda_medico_salvar` | dono | rara |
| 48 | Renomear médico | Médico (folha) | campo | 1 | `agenda_medico_salvar` | dono | rara |
| 49 | Remover ou reativar médico | Médico | botão | 0 com Desfazer; o último: 2 | `agenda_medico_ativo` | dono | rara |
| 50 | A assistente marca com este médico | Médico | liga/desliga | 0 | `agenda_medico_funcao` (`agendamento`) | dono | rara |
| 51 | Paciente paga no consultório | Médico | liga/desliga | 0 | `agenda_medico_funcao` (`paga_consultorio`) | dono | rara |
| 52 | Novo ou editar tipo (nome, duração, retorno, link, valor) | Médico › Tipos | formulário → folha | 1 | `agenda_tipo_salvar` | dono | rara |
| 53 | Remover ou reativar tipo | idem | botão | 0 com Desfazer | `agenda_tipo_ativo` | dono | rara |
| 54 | Horários do médico | Médico | editor · página | 1 | `agenda_grade_medico_salvar` | dono | mensal |
| 55 | Perguntas antes de agendar e, com o Reservio conectado e ela ligada, "Também com o Reservio" (DEC-381) | Agenda › Ajustes da agenda › Perguntas antes de agendar (topo) | liga/desliga | 0 | `salvar` (`func_preconsulta`, `func_preconsulta_reservio`) | dono | uma vez |
| 56 | Nova ou editar pergunta ("Vale para": geral e os tipos; com o Reservio, geral e os serviços que a assistente oferece, DEC-381) | idem | formulário → folha | 1 | `agenda_preconsulta_listar`, `agenda_pergunta_salvar` (`reservio_servico_id`; com o 12 `status`) | dono | rara |
| 57 | Remover ou reativar pergunta | idem | botão | 0 com Desfazer | `agenda_pergunta_ativo` | dono | rara |
| 58 | Não atender em feriados (um controle) | Agenda › Ajustes da agenda › Feriados | liga/desliga | 0 | `salvar` (`func_feriados`; uma chave só desde o `sql/072`, S12) | dono | uma vez |
| 59 | Estado e cidade, facultativos, "Atendo" | idem | lista com busca e caixas | 1 ("Salvar feriados") | `agenda_feriados_ver`, `agenda_feriados_salvar` | dono | rara |
| 60 | Mandar o link depois de marcar | Agenda › Ajustes da agenda › Receber dos pacientes | liga/desliga | 0 | `salvar` (`func_pagamento_link`) | dono | uma vez |
| 61 | Link, frase e valor padrão | idem | campos | salva ao sair | `salvar` | dono | rara |
| 62 | Mandar também no lembrete | idem | liga/desliga | 0 | `salvar` (`pagamento_no_lembrete`) | dono | rara |
| 63 | Conectar o Asaas (chave + aceite) | idem › Asaas da clínica | formulário (molde F) | 1 com aceite | 32 `conectar` | só o dono | uma vez |
| 64 | Desconectar o Asaas | idem | botão de perigo → janela | 2 | 32 `desconectar` | só o dono | rara |
| 65 | Situação do Asaas | idem | leitura | — | 32 `situacao` | dono, equipe | rara |
| 66 | Conectar o Reservio | Agenda › Ajustes da agenda › Integração e planilhas › Reservio | 2 passos (molde F adaptado, DEC-248): o token e o ID do negócio (opcional), com "Conectar", que testa o token; depois os serviços que a assistente oferece, com "Concluir" (os marcados antes continuam marcados); "token aceito, falta o negócio" em tom neutro (`token_ok`); os outros sistemas ficam na linha "Link de agendamento do seu sistema" (o campo "Plataforma" saiu); na clínica de teste, com a confirmação "esta conta é só de teste" (R-12); token recusado: a faixa com "Conectar de novo" (R-08) | 1 | 12 `conectar` e `configurar` (`status` ao abrir) | dono | uma vez |
| 67 | Serviços que a assistente oferece (marcar, "quando usar", convênio), profissional, horários de lá | idem | página do molde E: cada campo salva ao sair, sem "Salvar" (DEC-248); com mais de 3 serviços marcados, os campos de cada um ficam recolhidos | 1 | 12 `configurar` (DEC-173) | dono | rara |
| 67a | Para fazer no Reservio: "Já fiz" e "Desfazer" | Hoje › "Precisa de você" (a linha "N para fazer no Reservio") e o "Filtro" da Agenda; a página do Reservio e a linha do grupo Integração e planilhas de Ajustes da agenda só contam (DEC-248, DEC-277) | lista com botão; mensagem rápida "Feito" com "Desfazer" | 1 | 12 `pendencia_resolver`, `pendencia_reabrir` | dono, equipe | semanal |
| 67b | Nova consulta e Remarcar com o Reservio: "Serviço (do Reservio)", obrigatório, e os horários livres, que aparecem sozinhos com o serviço e o dia; sem hora à mão (DEC-248; com o token recusado, a folha de sempre). Na Remarcar, "Manter" o horário vem escolhido: corrige o nome, o telefone ou as observações sem ir ao Reservio; trocar o médico ou o tipo pede um horário livre | folha da consulta | escolha + lista de horários | 0 | 12 `horarios`; o 24 recusa sem o serviço (`reservio_servico`), menos na edição que mantém o início e o fim, e leva ao Reservio na hora | dono, equipe | diária |
| 68 | Sincronizar agora (também atualiza a lista dos serviços) e Como funciona | Reservio › ⋯ Mais (DEC-248) | itens do ⋯ | — | 12 `sincronizar`, `atualizar_opcoes` | dono | rara |
| 69 | Desconectar o Reservio | idem | botão de perigo → janela | 2 | 12 `desconectar` (encerra as pendências) | dono | rara |
| 70 | Integração com o Reservio | idem (topo da página) | liga/desliga | 0 | `salvar` (`func_reservio`) | dono | uma vez |
| 71 | Enviar link de agendamento + o link | idem › Link do seu sistema | liga/desliga + campo | 0 / salva ao sair | `salvar` (`link_agendamento_ativo`, `link_agendamento`) | dono | uma vez |
| 72 | Importar agenda (4 passos; planilha CSV ou arquivo .ics, DEC-328: o .ics pula as colunas; a linha sem telefone entra, DEC-329) | idem › Importar agenda | molde F | "Importar N": 2 | `agenda_importar` | dono | uma vez |
| 73 | Desfazer importação da agenda | idem › Importações | botão de perigo → janela | 2 | `agenda_importacoes`, `agenda_importacao_desfazer` | dono | rara |
| 74 | Pedir ajuda para configurar | fim de Agenda › Ajustes da agenda | botão | 1 | `salvar` (`pedir_ajuda_agendamento`) | dono | uma vez |
| 75 | Buscar paciente | Pacientes | busca | — | `paciente_listar` | equipe | diária |
| 76 | Filtros Todos, Sem conversa, Importados, Não contatar | Pacientes | filtros | — | `paciente_listar` | equipe | semanal |
| 77 | Mostrar mais 50 | fim da lista | botão | — | `paciente_listar` | equipe | semanal |
| 78 | Novo paciente | Pacientes (fixo embaixo) | botão principal → folha | 1; duplicado → "Abrir o que já existe" | `paciente_salvar` | equipe | semanal |
| 79 | Abrir a ficha | Pacientes | linha → página ou ao lado | — | `paciente_ver` | equipe | diária |
| 80 | Editar a ficha | Paciente | formulário → folha | 1 | `paciente_salvar` | equipe | semanal |
| 81 | Juntar com outro | Paciente | busca + escolha → folha | 2 | `paciente_listar`, `paciente_juntar` | equipe | rara |
| 82 | Marcar como não contatar | Paciente | botão → janela | 2 | `paciente_nao_contatar` | equipe | rara |
| 83 | Voltar a contatar | Paciente | frase digitada → janela | 3 | `paciente_nao_contatar` | equipe | rara |
| 84 | Excluir paciente (LGPD) | Paciente (fim) | botão de perigo → janela | 3 (digitar o nome) | `paciente_excluir` | equipe, dono | rara |
| 85 | Abrir a Agenda (há consulta futura) | aviso da ficha | link → Agenda | — | — | equipe | rara |
| 86 | Possíveis duplicados → juntar estes dois | Pacientes › Organizar | lista + botão · página | 2 | `paciente_duplicados`, `paciente_juntar` | equipe | mensal |
| 87 | Importar pacientes (4 passos) | Pacientes › Organizar | molde F | 2 | `paciente_importar` | dono | uma vez |
| 88 | Desfazer importação de pacientes | Pacientes › Organizar › Importações | botão de perigo → janela | 2 | `paciente_importacoes`, `paciente_importacao_desfazer` | dono | rara |
| 89 | Conhecer o plano Gestão (vitrine) | onde Pacientes seria usado (Essencial) | cartão do benefício → folha | — | (`recursos` do `abrir`) | dono | uma vez |
| 90 | ~~Pausar a assistente~~ (saiu, DEC-334: a pausa é pedida à RXSync, que pausa pela Central) | — | — | — | — | — | — |
| 91 | ~~Retomar~~ (saiu, DEC-334) | — | — | — | — | — | — |
| 92 | Testar a assistente | estado no alto e Assistente | botão → janela, depois o link | 2 | `salvar` (pendentes) e 23 `testar` | dono | rara |
| 93 | ~~Voltar a atender no WhatsApp~~ (saiu, DEC-352: o teste roda em paralelo; o `whatsapp` do 23 saiu na DEC-398) | — | — | — | 23 `whatsapp` | — | — |
| 94 | Sua clínica (7), Jeito de conversar (6), Valores (4), Urgência (6), Limites (3), Informações extras (1) | Assistente, cada assunto | campos · página | salva ao sair | `salvar` | dono | mensal |
| 94b | Perguntas frequentes (S2, `sql/076`): lista e folha (desde a DEC-187, no arquivo à parte `painel/faq.js`): mudar, remover e adicionar | Assistente › O que ela sabe › Perguntas frequentes | lista · "Salvar as perguntas" | salva a lista inteira, de uma vez | `faq_listar`, `faq_salvar` | dono e equipe | rara |
| 95 | Lembretes | Assistente › Como ela fala › Mensagens automáticas | várias escolhas | salva na hora | `salvar` (`lembrete_horarios`, `func_lembretes`); a retomada da conversa parada saiu (DEC-272) | dono | rara |
| 96 | Pesquisa + quando + link do Google | idem | liga/desliga + campos | ligar: 2 | `salvar` (`pesquisa_*`, `link_avaliacao_google`) | dono | uma vez |
| 97 | Retorno vencido + prazo; Convidar quem sumiu + quando; Convidar quem faltou (DEC-601); limite por dia | idem (sai de Funções) | liga/desliga + campos | ligar: 2 | `salvar` (`func_retorno`, `func_reativacao`, `func_falta`, `retorno_prazo_dias`, `reativacao_dias`, `relac_limite_dia`) | dono | uma vez |
| 98 | Leitura de fotos e PDFs, agendamento, resumo, 1ª vez ou retorno, reconhecer, regras de linguagem, fila | Assistente › O que ela faz (e na página de cada assunto) | liga/desliga | 0 | `salvar` (os `func_*`) | dono | rara |
| 99 | Ver plano, valor e cobranças | Conta › Plano e pagamento | leitura · página | — | `assinatura_ver` | só o dono | mensal |
| 100 | Trocar de plano | idem | botão por plano → janela | 2 (valor antes e depois) | `assinatura_trocar_plano` | só o dono | rara |
| 101 | Pagar o teste agora | idem (e cartão em Hoje) | botão → janela | 2 | `assinatura_pagar_teste` | só o dono | uma vez |
| 101a | Escolher o plano e os dados de quem paga (a conta em teste sem plano, o cadastro progressivo, DEC-283) | Conta › Plano e pagamento › "Escolher o plano" | página (molde F): o plano, o ciclo, o CPF ou CNPJ com a consulta pública, o nome, o CEP, o endereço, o número, a Implantação completa, o resumo do contrato (DEC-302: 4 pontos e o link para os Termos) + "Ir para o pagamento" | 2 de Hoje ("Pagar" na linha da situação e "Escolher o plano") | `assinatura_escolher_plano` (24 → `rx_conta_pagar`, `sql/137` → 30 `/cobrar-agora`) | só o dono | uma vez |
| 101b | Indicar uma clínica: o link, os meses grátis e as indicações (DEC-299) | Conta › Indicar uma clínica | página (molde D): o link e o código + "Compartilhar o link" (principal) e "Copiar o link"; os meses grátis; as indicações; as regras | 2 (Conta, "Indicar uma clínica") | `assinatura_indicacao` (24 → `rx_indicacao_painel`, `sql/149`) | só o dono | às vezes |
| 102 | Pedir mudança de ciclo ou plano | idem | texto longo + Enviar | 1 | `assinatura_pedido` | só o dono | rara |
| 103 | Desistir do cancelamento | idem (e cartão em Hoje) | botão | 1 | `assinatura_desistir` | só o dono | rara |
| 104 | Cancelar e excluir a conta | Conta (fim, separado) | botão de perigo → janela → e-mail | 2 + e-mail | 29 `conta_exclusao_pedir` | só o dono | uma vez |
| 105 | Ver o número / Reconectar (código na tela) | Conta › Assinatura e WhatsApp › WhatsApp da clínica | leitura + botão (molde F) | 1 | 23 `status`, `qr` | Reconectar: só o dono | rara |
| 106 | Contato e responsável técnico (7) | Conta › Dados e contrato › Contato e responsável técnico | campos | salva ao sair | `salvar` | dono (equipe vê travado) | rara |
| 107 | Assistente de gestão (ligar, números, pode alterar, resumo, dias) | Conta › Pessoas › Assistente de gestão | liga/desliga + campos | 0 / salva ao sair | `salvar` | só o dono | uma vez |
| 108 | Ver, convidar e remover pessoas | Conta › Pessoas › Equipe | lista + campo | convidar: 1; remover: 2 | 29 `equipe_listar`, `equipe_convidar`, `equipe_remover` | só o dono | rara |
| 109 | Acessos recentes | Conta › Pessoas › Acessos recentes | lista | — | 29 `acessos_recentes` | só o dono | mensal |
| 110 | Baixar agenda / pacientes | Conta › Dados e contrato › Baixar meus dados | 2 botões → arquivo | — | 29 `dados_exportar` | só o dono | rara |
| 111 | Dados do contrato | Conta › Dados e contrato › Dados do contrato | leitura | — | `abrir` (`somenteLeitura`) | dono, equipe | rara |
| 112 | Termos, Privacidade, Falar com a RXSync | Conta › Ajuda | links → página externa | — | — | dono, equipe | rara |
| 113 | Sair | Conta (fim) | botão | 0 | 29 `sair` | dono, equipe | rara |
| 114b | Confirmar pelo cartão e ver o que mudou (S11, #203) | chat | "Confirmar" e "Não" debaixo da resposta que pergunta "Confirma?"; depois, "O que mudou" | 1 (a confirmação é a mensagem) | 13 `/assistente-dono` | dono, equipe | diária (Gestão) |
| 114 | Abrir e fechar o chat | balão do assistente, no canto de baixo (todos os planos; DEC-326) | balão → ao lado ou tela cheia; a apresentação no primeiro toque | — | 13 `/assistente-dono` | dono, equipe | diária |
| 114c | Rever a apresentação | chat, no alto: "Como funciona" | 3 passos, "Pular" em todos | — | 29 `tour_ler`, `tour_marcar` | dono, equipe | rara |
| 114d | Desfazer um ajuste | chat › "O que mudou" › "Desfazer" (24 horas; ao abrir a conversa, volta o que ainda dá para desfazer, de qualquer pessoa da clínica) | botão | 0 | 13 `/assistente-dono` (`desfazer`: o número; `listar`: a lista) | dono, equipe | rara |
| 115 | Sugestões prontas | chat | chips | — | 13 | dono | semanal |
| 116 | Escrever e enviar | chat | campo + botão | — | 13 (20 por dia no Essencial e no teste, 60 nos outros) | dono | diária |
| 117 | Confirmar uma mudança pedida | chat | responder "sim" | a do assistente | 13 (`dono_pode_editar`) | dono | semanal |
| 118 | Ligar o assistente (quando desligado) | chat | atalho → 107 | — | — | só o dono | uma vez |
| 119 | Buscar | lupa ou ⌘K no alto | tela cheia ou janela | — | — (no aparelho) | dono, equipe | semanal |
| 120 | Baixar agenda, baixar pacientes, sair (fim do contrato) | tela "O contrato terminou" | 3 botões | — | 29 `termos_estado` (`so_baixar`), `dados_exportar`, `sair` | dono (equipe: só Sair) | uma vez |

**Nenhuma ação sem lugar.** As ações do servidor que a página de hoje não chama e o painel novo também não: `assinatura_cancelar` (24, só responde "atualize a página") e `conexao_pedir`
(24, só antes do go-live, pela Central).

## 7. Manual de montagem e níveis de confirmação

Uma regra por tipo de controle, para o painel ter um jeito só de fazer cada coisa (hoje são 3 jeitos de salvar, 3 de
travar recurso de outro plano e 21 janelinhas de confirmação do navegador).

1. **Liga/desliga.** Aplica na hora, com "Ligado · Desfazer" por 6 segundos. Fica no alto do bloco que controla.
   Desligado, o bloco vira uma linha ("Desligada: a assistente não faz isso"); só os campos dependentes somem. Ligar o
   que manda mensagem a quem não pediu (retorno vencido, convidar quem sumiu, pesquisa) é nível 2; desligar é um toque.
2. **"O que ela faz"** (era "Funções da assistente"): resumo com o estado de cada função e o atalho para o lugar dela.
   Só as funções sem nada para configurar continuam ligáveis ali.
3. **Campo de preencher.** Edita no lugar e salva ao sair; sem "modo edição". Ao lado do rótulo: "Salvando…", "Salvo"
   ou "Não foi salvo" com o motivo. Número com a unidade ("30 min"); telefone abre o teclado de números.
4. **Escolha.** Até 5 opções: botões lado a lado. Mais de 5: lista numa folha. Várias: caixas de marcar. Salva na hora.
5. **Configuração longa.** Lista de assuntos e uma página por assunto, no máximo 2 níveis, sem seções que abrem e fecham.
6. **Item de lista** (consulta, paciente, médico, tipo, pergunta). Abre numa folha (celular), numa janela (iPad em pé)
   ou ao lado da lista (iPad deitado e computador), com "Salvar". Fechar com mudança pergunta "Descartar?".
7. **Ação na linha:** no máximo uma, o selo "Paga / Não paga". O resto fica dentro do item.
8. **Níveis de confirmação**, os mesmos da Central (DEC-066):
   - **0:** um toque com "Desfazer", quando dá para voltar (religar, desmarcar paga, retomar, remover médico);
   - **1:** o botão "Salvar";
   - **2:** uma janela dizendo o que vai acontecer, quando não dá para voltar ou sai mensagem para o paciente (cancelar
     consulta, enviar link, desconectar, Testar). "Confirmar" nunca no lugar do botão que abriu, nem pré-selecionado;
     o foco começa no "Cancelar";
   - **3:** digitar algo, só onde o erro custa caro (excluir paciente, voltar a mandar avisos).
9. **Configurações.** Cada aba tem um botão de ajustes com nome claro e, onde o servidor já cita um nome, o mesmo nome
   (seção 3). O que afeta mais de uma aba mora num lugar e aparece como atalho nos outros ("2 médicos recebem no
   consultório · 3 tipos com valor próprio →").
10. **Recurso de outro plano.** Travado no lugar, com o selo "Gestão"; o benefício aparece uma vez por bloco. Nada some
    (hoje Médicos e Perguntas somem).
11. **O que só o dono faz.** O que a equipe não pode ver some (Plano, Equipe, Acessos, Baixar dados, Reconectar,
    conectar o Asaas). O que ela vê mas não muda fica travado, com "Só o dono muda" uma vez no topo. Quem recusa de
    verdade é o banco (`rx_painel_acao_nivel`, DEC-115).
12. **Faixa, aviso e mensagem rápida.** A faixa no alto só para o que afeta tudo, uma por vez. O aviso do bloco fica no
    bloco. O resultado de uma ação vai numa mensagem rápida.
13. **Selos.** Contador só na barra (Agenda: novas) e nos filtros. Etiqueta é palavra e ícone, nunca só cor, no máximo 3
    por linha.
14. **Importar.** Sempre os 4 passos em página própria (Arquivo, Colunas, Prévia, Pronto); "Importar N" é nível 2; a
    lista mostra "Desfazer até dd/mm".
15. **Integração** (Asaas, Reservio, WhatsApp). Cartão com a situação; conectar é formulário com aceite; desconectar é
    nível 2, dizendo o que some.
16. **Busca.** Acha as telas (com os nomes antigos e sinônimos: "preço" leva a Valores, "pagamento" a Receber dos
    pacientes), os pacientes (no Gestão) e as consultas já carregadas. A busca pelos 74 campos e pelas ações fica para
    depois (opcional). Tocar num resultado abre a tela; nunca executa uma ação.

## 8. Estados da tela

| Estado | Chaves e campos | Formulários e botões | Listas | Teste que já existe |
| --- | --- | --- | --- | --- |
| Carregando | travados, com o desenho do conteúdo | travados | o desenho das linhas | — |
| Vazio | — | a ação principal à vista ("Nenhuma consulta hoje · Nova consulta") | o que vai aparecer ali | — |
| Erro ao carregar | escondidos | escondidos | o que houve e "Tentar de novo" | — |
| Salvando | "Salvando…" ao lado do rótulo | o botão vira "Salvando…" e trava | — | — |
| Salvo | "Salvo" some em 3 s; chave: mensagem com "Desfazer" | mensagem rápida; a folha fecha | a linha atualiza | — |
| Sem conexão | faixa no alto; o texto fica com "Não foi salvo · Tentar de novo" (não salva sozinho depois); chaves travadas | travados | o que já estava carregado continua | — |
| Sessão vencida (`entrar: true`) | a entrada abre por cima, sem recarregar e sem perder o texto (só na memória) | o pedido refaz depois de entrar | — | precisa de teste novo (entrega 2) |
| Pausada | em Hoje e em Conta › WhatsApp da clínica, o cartão "A assistente está pausada" (quem pausou, quando, o que para), sem botão: a volta é com a RXSync (DEC-334); a clínica "Em teste" pausada aparece parada, nunca atendendo; nas outras telas, a faixa; tudo continua editável. Desconectado, "Desconectado, a assistente parou"; reconectou, volta sozinha (DEC-331) | Testar avisa que está pausada | normal | `painel_pausa_acessos.mjs`, `painel_pausa_visivel.mjs` |
| Desconectado (DEC-331) | o estado no alto "Desconectado"; em Hoje e em Conta › WhatsApp da clínica, o cartão "Desconectado, a assistente parou" ("Ela volta a responder sozinha quando o WhatsApp da clínica conectar de novo.", com "Reconectar"); a faixa "Desconectado, a assistente parou."; conectado de novo, "Conectado, a assistente está respondendo" (o servidor: `pausa_motivo` "desconectado", `sql/177`) | — | normal | `painel_pausa_visivel.mjs`, `painel_whatsapp_pix.mjs` |
| ~~Atendendo só no teste~~ | saiu (DEC-352): o teste nunca tira a assistente do WhatsApp; o 24 manda o `whatsapp_estado` no lugar do `atendendo_teste` | — | — | — |
| WhatsApp da clínica (DEC-352) | Hoje, sempre no alto: conectado (uma linha: "Conectado, a assistente está respondendo", o número mascarado; leva a Conta › WhatsApp da clínica); caiu ("Desconectado, a assistente parou", "Reconectar", a ação principal, para o dono e a equipe; a equipe lê "Trocar o número é com o dono da conta."); reconectando (os 3 passos e o código no próprio bloco, "Estou no celular da clínica", "Pedir um código novo"); voltou ("Conectado. A assistente volta a responder sozinha em até 5 minutos."; no alto, "Voltando"); nunca conectou ("Falta conectar o WhatsApp", "Conectar o WhatsApp" e "Testar a assistente"). Fora de Hoje, caiu, a faixa "WhatsApp desconectado: a assistente parou." com "Reconectar", que leva ao bloco já pedindo o código | normal | normal | `painel_whatsapp_pix.mjs` |
| WhatsApp desconectado | faixa "WhatsApp desconectado: a assistente não está respondendo. · Reconectar" no alto de todas as telas (DEC-223, `conta.whatsapp_desconectado`); o "Reconectar" abre a tela do WhatsApp da clínica já pedindo o código (1 toque, DEC-251); some quando a conexão volta | normal | normal | `painel_whatsapp_pix.mjs` |
| Link de antes, com `?t=` (DEC-212, DEC-213) | o painel não abre: a entrada normal, sem aviso; o `?t=` não é lido | idem | normal | `painel_entrada.mjs` |
| Termos atualizados | faixa com "Li e aceito" | normal | normal | — |
| Teste grátis, falta conectar, suspensa | cartão de estado em Hoje com a ação certa | normal | normal | — |
| Equipe | o que é do dono some ou fica travado (regra 11) | idem | normal | `painel_equipe.mjs` |
| Essencial | travado com o selo "Gestão" (regra 10); 3 abas, sem Pacientes | idem | o benefício uma vez | — |
| Fim do contrato | só a tela de baixar e sair | — | — | `painel_fim_contrato.mjs` |
| Primeiro dia (tudo vazio) | Hoje mostra "Primeiros passos": WhatsApp conectado, mandar "oi" do próprio celular e ver a IA responder, horários conferidos, lembretes de amanhã ligados; cada um marcado pelo que o servidor já manda e some quando feito | — | — | — |
| Cancelamento agendado (30 dias) | cartão em Hoje com a data e "Desistir do cancelamento" | — | — | — |
| Teste encerrado, falta pagar | cartão em Hoje com "Pagar o teste agora" | — | — | — |
| Nunca conectou o WhatsApp (PR 5 da #225, item 22) | sem a faixa "Atendendo só no teste"; o cartão "Falta conectar o WhatsApp" em Hoje com "Conectar" (principal) e "Testar a assistente" ou "Testar de novo" (secundário) | "Testar a assistente" abre a folha do teste sem confirmação e sem tirar nada do ar | normal | `painel_sem_whatsapp.mjs` |
| A assistente ainda não está no ar (DEC-315) | o cartão de estado e o estado do alto dizem "A assistente ainda não está no ar" e o que falta: "Falta conectar o WhatsApp da clínica" (com "Conectar") ou, com o WhatsApp conectado e o go-live parado (`golive_parado` do 24, só com a clínica ainda indo ao ar), "falta a RXSync terminar de ligar a assistente", sem "Conectar"; nos primeiros passos, "WhatsApp conectado" fica feito. No primeiro acesso, conectado antes do go-live: "A assistente ainda não está no ar" e "WhatsApp conectado. Pondo a assistente no ar…" (de 15 em 15 segundos; passados 10 minutos, o que falta, e a página continua perguntando de minuto em minuto, sem "Ir para o painel", que voltaria a este passo). Em Conta › WhatsApp da clínica e no `conectar.html`, conectado antes do go-live também diz "ainda não está no ar" | normal | normal | `painel_sem_whatsapp.mjs`, `painel_primeiro_acesso.mjs` |
| No navegador, sem o app instalado (PR 7, DEC-178; auditoria de 01/11/2026) | a linha "Instalar o painel" nos primeiros passos ou, sem eles, no bloco "Neste aparelho", no fim de Hoje; abre a folha com o passo a passo do iPad e do iPhone e "Agora não" (30 dias neste aparelho) | — | — | `painel_sem_whatsapp.mjs` |
| App instalado, sem notificações (PR 7, DEC-181; auditoria de 01/11/2026) | a linha "Ativar notificações", no mesmo lugar; a folha explica e tem "Ativar notificações" e "Agora não"; desligar é nos Ajustes do aparelho (não há linha em Conta) | — | — | — |
| Primeira vez numa tela da tarefa (PR 10, DEC-178; por tarefa desde a DEC-191) | o cartão do tour no canto: 9 paradas na ordem do primeiro dia (Hoje com os Primeiros passos, o estado da assistente e "Precisa de você"; Conta › WhatsApp da clínica; Agenda › Ajustes da agenda › Horários de atendimento; Assistente › Mensagens automáticas; Assistente, "O que ela sabe"; Agenda; Conta › Pessoas › Equipe), cada uma com o que fazer, com "Continuar", "Ver depois" e "Pular"; "Rever o tour" em Conta › Ajuda. Com o cartão de estado em Hoje, o tour de Hoje espera Hoje abrir de novo, e o cartão do tour vai para o alto se cobrir a área apontada (auditoria de 01/11/2026) | — | — | `painel_tour.mjs` |

A faixa no alto mostra um estado por vez, nesta ordem: sem conexão › fim ou suspensa › pausada › atendendo só no
teste › Termos › crie sua senha. A faixa da pausa não aparece em Hoje nem em Conta › WhatsApp da clínica, onde o
próprio cartão diz a pausa (DEC-317): assim, a pausa fica à vista mesmo com a faixa do WhatsApp desconectado no alto.

## 9. Arquitetura, os 8 moldes e as regras de disposição

```mermaid
flowchart TB
  TOPO[Cabeçalho fixo: estado da assistente tocável · busca · chat Gestão · Conta]
  TOPO --> H[Hoje · molde A]
  TOPO --> AG[Agenda · molde B<br/>visões Consultas · Espera · Documentos]
  TOPO --> PA[Pacientes · molde B<br/>não aparece no Essencial]
  TOPO --> AS[Assistente · molde D]
  TOPO --> CO[Conta · molde D]
  H --> RE[Resultados · molde G]
  AG --> CQ[Consulta · C ou folha H]
  AG -->|botão Ajustes da agenda, ao lado do ⋯ #219| HO[Agenda › Ajustes da agenda · D]
  HO --> HA[Horários de atendimento · E] & RG[Regras da agenda · E] & MT[Médicos e tipos · D + C] & PQ[Perguntas antes de agendar · E + C] & FE[Feriados · E] & RP[Receber dos pacientes · E] & IP[grupo Integração e planilhas: Reservio · Link do seu sistema · Importar agenda · Importações]
  PA --> FI[Paciente · C]
  PA --> OR[Organizar · D]
  AS --> SA[O que ela sabe · Como ela fala · O que ela pode fazer · páginas E]
  AS --> OF[O que ela faz · D]
  CO --> CS[Assinatura e WhatsApp · Pessoas · Dados e contrato · Ajuda · E ou F]
```

**Navegação por aparelho** (os tamanhos da Central):

|  | Celular | iPad em pé | iPad deitado | Computador |
| --- | --- | --- | --- | --- |
| Navegação | barra de baixo com as abas; no alto, estado, lupa, chat e Conta | trilho lateral estreito | barra lateral que recolhe | barra lateral |
| Item (consulta, paciente) | folha que sobe | janela no meio | lista e item lado a lado | lado a lado |
| Ajustes | página nova com "voltar" | página nova | assuntos à esquerda, página à direita | idem |
| Calendário | começa no Dia | começa na Semana | Semana com a consulta ao lado | Semana |
| Ação principal | botão fixo embaixo | no alto | no alto | no alto |
| Chat | tela cheia | tela cheia | ao lado (a partir de 1.180 px) | ao lado |
| Busca | lupa, tela cheia | lupa, janela | lupa ou ⌘K | ⌘K |

**Os 8 moldes.** Toda tela usa um deles, sempre na mesma ordem de cima para baixo: onde estou → estado → o que precisa
de mim → o conteúdo → o resto → o que é perigoso, no fim.

| Molde | Para quê | Regras fixas | iPad e computador |
| --- | --- | --- | --- |
| A. Início | Hoje | sem saudação grande nem atalhos que repetem o menu; o que precisa de ação antes do que é informação; números por último, com "Ver resultados" | duas colunas |
| B. Lista | Agenda, Pacientes, Documentos, Espera, Equipe, Acessos, Importações | no máximo 1 fileira de controles antes da lista; ação principal sempre no mesmo lugar (fixa embaixo no celular); ações da linha só ao tocar ou no ⋯; raras no ⋯ ao lado do título. A Agenda é uma variante, com o corpo em grade e no celular abrindo na lista do dia | ação principal no topo; lista e item lado a lado |
| C. Item | consulta, paciente, médico | topo com nome, estado e ação principal; até 3 ações rápidas; dados que definem, depois apoio e histórico; perigo no fim | ao lado da lista; duas colunas (dois terços + um terço) |
| D. Índice de ajustes | Assistente, Agenda › Ajustes da agenda, Pacientes › Organizar, Conta | topo com o estado do que a tela controla; grupos com título; linha com nome, valor atual e seta; sair e excluir no fim | barra lateral com a página ao lado |
| E. Página de ajuste | um assunto só | Voltar, título e uma frase; a chave do assunto no topo; campos em uma coluna; salva ao sair (só a grade tem "Salvar" fixo); perigo no fim | "com anotação": título e explicação à esquerda, campos à direita |
| F. Passos | importar, conectar Reservio, Asaas e WhatsApp, entrada, contratação e onboarding | Voltar e "Passo 2 de 4"; uma pergunta por tela; "Continuar" fixo embaixo; termina em "Confira suas respostas" e numa tela de concluído | coluna estreita no centro |
| G. Relatório | Resultados | período no topo, números grandes, um gráfico principal (barra ou linha), lista por item | duas colunas no iPad, três no computador |
| H. Folha | nova consulta, novo paciente, editar um item, convidar, confirmar | Cancelar e título no topo, campos, botão de confirmar; se precisar rolar muito, vira página (E ou F) | janela no centro ou painel lateral |

**Onde fica cada tela:**

| Tela nova | Molde | Ordem dos blocos | Vem de |
| --- | --- | --- | --- |
| Hoje | A | faixa de estado · primeiros passos (só no começo; com o cartão de estado, sem repetir o WhatsApp; com a linha de instalar ou de notificações) · precisa de você (não pagas, não vistas, sem telefone, sem lembrete, documentos) · consultas de hoje · amanhã em uma linha · 3 números do mês + "Ver resultados" · "Neste aparelho" (instalar ou notificações, quando não há primeiros passos; [auditoria de 01/11/2026](../auditorias/2026-11-01-fluxo-e-design.md), FD-01) | Hoje |
| Agenda | B | visão (Dia, Semana) e data na mesma fileira · filtro por médico (só com médicos) · lista ou calendário · "+ Nova consulta" fixo · botão "Ajustes da agenda" ao lado do ⋯ (antes "Horários", DEC-197; #219: antes só pela lupa; não é uma quarta aba porque as abas são visões do mesmo conteúdo, regra 5) · ⋯ Mais: Bloquear horário, Exportar (as canceladas no filtro Canceladas, DEC-273) | aba Consultas da Agenda |
| Consulta | C (folha no celular) | paciente, hora e estado · Paga, Enviar link, Remarcar · dados, perguntas antes de agendar, observações · abrir no WhatsApp · Cancelar (no fim) | linha da agenda |
| Agenda › Lista de espera | B (visão da Agenda) | lista da fila | aba Espera |
| Agenda › Documentos | B (visão da Agenda) | lista dos documentos | aba Documentos |
| Agenda › Ajustes da agenda | D | Horários de atendimento · Regras da agenda · Médicos e tipos · Perguntas antes de agendar · Feriados · Receber dos pacientes · o grupo Integração e planilhas (Reservio, Link de agendamento do seu sistema, Importar a agenda de outro sistema, Importações da agenda; desde o AF-25, DEC-277, sem tela do meio) · Pedir ajuda para configurar | abas Horários e Integração |
| Horários de atendimento | E | a grade, um dia por linha · "Salvar" fixo embaixo | parte da aba Horários |
| Regras da agenda | E | duração, intervalo, antecedência, janela, fuso, agrupar pacientes | parte da aba Horários |
| Médicos e tipos | D + C | chave "Agenda por médico" no topo · lista de médicos · cada médico em C ao lado, ou em folha no celular | parte da aba Horários |
| Perguntas antes de agendar | E + C | chave no topo · lista de perguntas | parte da aba Horários |
| Feriados | E | chave "Não atender em feriados" · estado e cidade · facultativos · exceções | parte da aba Horários |
| Receber dos pacientes | E | chave do link · "Como a clínica recebe": Meus links de pagamento ou Asaas da clínica (o estado do Asaas; escolher o Asaas abre o conectar em F, voltar aos links desconecta, nível 2) · só no Asaas: a situação e o valor da consulta · link geral, frase, no lembrete · por tipo de consulta (com agenda por médico): o link ou "usa o link geral" (no Asaas, o valor), um toque abre "Editar tipo de consulta"; o médico que recebe no consultório (DEC-197) | Pagamento e Asaas |
| Integração e planilhas (um grupo com título dentro de Ajustes da agenda, sem tela própria desde a DEC-277) | — | Reservio (F) · Link do seu sistema (E) · Importar agenda (F) · Importações (B) | aba Integração |
| Pacientes | B | busca · filtros na mesma fileira · lista · "+ Novo paciente" fixo · botão "Organizar" ao lado do título (DEC-273; antes, no ⋯) | Pacientes |
| Paciente | C | nome, telefone, código · consultas · não contatar · juntar · excluir (no fim) | ficha |
| Pacientes › Organizar | D | Possíveis duplicados · Importar pacientes (F) · Importações (B) | links de Pacientes |
| Assistente | D | estado (Conectado · Testar) no topo · O que ela sabe (Sua clínica, Valores, Informações extras, Perguntas frequentes, editáveis desde o `sql/076`) · Como ela fala (Jeito de conversar, Mensagens automáticas, Limites) · O que ela pode fazer (Urgência e equipe, O que ela faz) | Assistente |
| Páginas do Assistente | E | uma por assunto; a chave de cada função fica na página do assunto que ela liga | assuntos e Funções |
| O que ela faz | D | cada função com o estado e a seta para a página dela | Funções |
| Resultados | G | período · 4 respostas · gráfico por dia · dobras (mais números, mais gráficos, mensagens do plano, desde o início) · avaliações (DEC-603) | Resultados |
| Conta | D | **Assinatura e WhatsApp** (Plano e pagamento, WhatsApp da clínica) · **Pessoas** (Equipe, Acessos recentes, Assistente de gestão) · **Dados e contrato** (Contato e responsável técnico, Dados do contrato, Baixar meus dados) · **Ajuda** (Falar com a RXSync, Termos, Privacidade) · Sair · Excluir a conta (no fim, separado) | Conta |
| Subpáginas da Conta | E, ou F para Reconectar | ação principal sempre fixa embaixo | subpáginas da Conta |
| Entrada, Termos, fim do contrato | F | uma coisa por tela | telas de entrada |

**Regras de disposição (todos os moldes):**

1. Cabeçalho do app fixo e igual em todas as telas: o estado da assistente (tocável), a busca, o chat (só no Gestão) e a
   Conta.
2. Uma faixa de estado por vez, logo abaixo do cabeçalho.
3. O título diz onde estou, em tamanho médio (24/32, peso 600).
4. Subpágina sempre com "‹ Voltar" para o nível de cima, nunca abas para o mesmo nível.
5. Abas só para visões do mesmo conteúdo (Consultas, Espera, Documentos; Dia, Semana), nunca para assuntos diferentes.
6. Uma ação principal por tela, sempre no mesmo lugar do molde.
7. O raro fica atrás do ⋯ ou no índice de ajustes, nunca ao lado do uso diário.
8. O perigoso fica no fim e separado.
9. Nenhuma página de ajuste com mais de um assunto, nem com mais de cerca de 2 telas de rolagem no celular.
10. No máximo 3 níveis (aba, lista ou índice, item ou página); folha e item ao lado não contam.
11. Agrupar primeiro por espaço; cartão só quando o espaço não basta, nunca cartão dentro de cartão.
12. Formulário em uma coluna; só junta na mesma linha o que é uma coisa só (DDD e telefone).
13. Densidade igual dentro da mesma tela.
14. Um jeito de salvar por seção: chave salva na hora; campo salva ao sair; nunca os dois com "Salvar" na mesma seção.
15. Sempre um "‹ Voltar" visível fora do primeiro nível.

**O chat (DEC-326):** o balão do assistente, no canto de baixo de todas as telas, em todos os planos (no celular só o
desenho, ao lado da ação fixa, que encolhe; do iPad em diante com o nome; some com a conversa aberta e com o teclado);
ao lado a partir de 1.180 px, tela cheia abaixo. O balão não conta como ação principal da tela (o `painel_alcance.mjs`
o ignora). Ele nunca cobre o fim de uma tela: a página reserva 104 px embaixo (144 no celular), e o painel lateral fixo
(do iPad deitado em diante) também, rolando por dentro (DEC-367, etapa 3). No primeiro toque, a apresentação do assistente (3 passos); "Como funciona" revê. No topo do chat, só com o
`assistente_dono`: "Também no WhatsApp da clínica, pelos números autorizados: comece a mensagem com “Rúbia”." (o nome da clínica, ou "Assistente"; DEC-498); no Essencial, o convite do WhatsApp aparece uma
vez em Hoje (dá para fechar). Depois de uma mudança confirmada com "sim", a tela recarrega a agenda e avisa "A
agenda foi atualizada".

**Os moldes nas outras ondas:** o site segue a ordem de página de venda (promessa, prova, como funciona, preço, perguntas,
contato); contratação e onboarding usam o molde F puro, com "Confira suas respostas"; a Central usa os mesmos moldes,
com o computador como aparelho principal e a lista em tabela de largura total.

## 10. Dependências

```mermaid
flowchart LR
  REC[recursos do abrir<br/>rx_recursos] --> DOC[documentos] --> FD[Leitura de fotos e PDFs] --> ADOC[Agenda › Documentos] --> HDOC[Hoje: documentos]
  REC --> FIL[fila] --> FF[func_fila] --> AESP[Agenda › Lista de espera]
  REC --> PES[pesquisa] --> PA[pesquisa_ativa] --> AV[Resultados › Avaliações]
  REC --> MED[médicos] --> FM[func_medicos + 1 médico ativo + Reservio desligado] --> MM[MODO MÉDICOS:<br/>grade por médico, médico obrigatório,<br/>filtro, tipos, paga no consultório]
  REC --> PRE[pré-consulta] --> FP[func_preconsulta] --> PER[Perguntas<br/>gerais ou por tipo]
  MM -.->|tipos| PER
  REC --> REL[relacionamento] --> RET[retorno + prazo] & REA[reativação + quando] --> LIM[limite por dia]
  REC --> GP[assistente_painel, todos] --> ADA[assistente_dono_ativa] --> CHAT[pode alterar, CHAT, balão]
  REC --> GES[assistente_dono] --> ZAP[números autorizados, resumo do dia]
  REC --> PAC[pacientes] --> APAC[aba Pacientes, importar]
  PL[func_pagamento_link] --> LK[link, frase, valor, no lembrete]
  PL --> NC[nova consulta: Enviar link · consulta: Enviar link agora · Não paga]
  PL --> ASA[Asaas conectado + valor] --> PAUTO[link por consulta · Paga sozinha]
  PL --> PC[médico paga no consultório: não manda link]
  RES[func_reservio + conectado] --> RX[consultas de lá só lá · horários de lá · modo médicos pausado]
  LAG[link_agendamento_ativo] -->|desvia func_agendamento| LKS[ela manda o link]
```

Pares que a tela junta num controle só (decisão 7): `func_feriados` com o "Não atender" de Feriados (no banco, uma chave só
desde o `sql/072`, S12); `func_lembretes`
com os horários de lembrete (≠ "Não enviar"). Outras: `func_tipo_visita` só faz sentido com `func_briefing`;
"Assuntos que ela evita" e "Palavras proibidas" só valem com `func_regras_linguagem`.

**Quem e em que estado:** papel equipe → somem Plano, Equipe, Acessos, Baixar dados, Reconectar e conectar o Asaas;
Contato e Assistente de gestão travados. Sessão → Pausar, Reconectar, Termos, Equipe, Acessos e
Baixar dados. Situação da conta → cartão de estado. Pausa → o cartão em Hoje e em Conta › WhatsApp da clínica e a faixa
nas outras telas; o painel retoma a pausa que ele fez e a que a Central fez a pedido da clínica, nunca a parada da
RXSync (DEC-317). Testar → o WhatsApp para até "Voltar a atender". Fim do contrato → só baixar e sair.

Na tela: a chave fica no alto do bloco que ela libera; o bloco que depende de outra coisa diz a dependência numa linha
com atalho ("Pausada enquanto o Reservio estiver ligado. Ver Integração →"); "O que ela faz" mostra todas as funções
com o estado e o atalho.

## 11. Princípios e regras de design (P1, P2 e P12)

O resumo obrigatório (os 3 passos, as 13 regras, a lista de conferência do PR e os erros que não podem voltar) está no
[método de produto](../front/metodo.md) (DEC-192); esta seção é o detalhe.

**Os 7 princípios:**

1. Cada tela responde uma pergunta; Hoje responde "está tudo bem e o que eu faço agora?".
2. O que se usa todo dia fica na frente; o que se ajusta fica a um toque, nunca a mais de 3 níveis.
3. Cada função tem um lugar só, e a busca acha pelo nome que o médico usaria.
4. Números grandes e calmos; cor só para estado; vermelho só quando há algo a fazer.
5. A assistente mostra o que fez e se está no ar, e pausar está sempre a um toque.
6. Um recurso de outro plano aparece onde seria usado, uma vez, com o benefício, sem atrapalhar.
7. Plano, papel e permissão vêm do servidor; o polegar alcança tudo, com alvos de 44 px.

**Regras com número (P1):** contraste de texto de 4,5:1 ou mais (e Lc 75 ou mais no APCA para o corpo); nada abaixo de
12 px; corpo de 16 px; alvos de 44 px (24 px é o mínimo legal da WCAG 2.2); poucas decisões por tela; números em barras e
linhas, nunca pizza; resposta em menos de 1 s (o que demora diz o que está acontecendo); sem rolagem para o lado em
360 px nem com zoom de 200%.

**Cores do modo claro (padrão)** — branco predominante; a marca só no botão principal, no link, no foco e no selecionado:

| Nome | Cor | Uso | Contraste |
| --- | --- | --- | --- |
| Fundo | `#FFFFFF` | página, cartões, campos | — |
| Fundo 2 | `#F7F8F8` | áreas agrupadas, menu lateral | — |
| Texto | `#15191C` | texto principal | 17,7:1 · Lc 104 |
| Texto 2 | `#4A545A` | secundário, ícones, dica | 7,8:1 · Lc 87 (7,3:1 · Lc 83 no fundo 2) |
| Borda de campo | `#848E93` | campos, caixas de marcar | 3,4:1 |
| Divisória | `#E3E7E8` | só linhas entre itens e borda de cartão | 1,3:1 (enfeite) |
| Marca | `#0A5148` | botão principal, link, foco, selecionado | 9,2:1 · Lc 91 |
| Marca pressionada | `#083F38` | botão ao tocar | 11,8:1 |
| Marca suave | `#E7F1EF` | fundo do selecionado | texto: 15,4:1 |
| Deu certo | `#17653F` sobre `#EAF5EE` | etiqueta e aviso de sucesso | 6,3:1 · Lc 77 |
| Atenção | `#7A4A00` sobre `#FDF4E3` | etiqueta e aviso de atenção | 6,9:1 · Lc 80 |
| Erro | `#962318` sobre `#FCEDEB` | erro de campo, aviso de perigo | 7,2:1 · Lc 78 |
| Botão de perigo | `#B42318`, texto branco | excluir, suspender | 6,6:1 · Lc 86 |
| Toggle desligado | `#6B767C` | trilho | 4,7:1 |
| Desativado | `#8A9499` | texto e borda desativados | 3,1:1 (a WCAG dispensa) |
| Informação | fundo 2 + texto + ícone "i" | avisos neutros | — |

Proibidas nas páginas migradas: `#B4741A` (atenção da P2, 3,9:1) e `#5E676E` (secundário da P2); `#E3E7E8` nunca em
borda de campo.

**Cores do modo escuro (só se a pessoa escolher):**

| Nome | Cor | Contraste na superfície |
| --- | --- | --- |
| Fundo / superfície | `#0E1214` / `#161B1E` | — |
| Texto | `#E8ECED` | 14,6:1 · Lc 94 |
| Texto 2 | `#C9D0D3` | 11,1:1 · Lc 76 |
| Borda de campo | `#9AA4A9` | 6,8:1 |
| Divisória | `#2A3135` | enfeite |
| Marca (link, foco, seleção) | `#A8DDD9` | 11,6:1 · Lc 79 |
| Botão principal | fundo `#A8DDD9`, texto `#0E1214` | 12,6:1 |
| Item selecionado | fundo `#173A36`, texto `#E8ECED` | 10,4:1 |
| Deu certo / Atenção / Erro | `#A3E8BE` em `#12291D` · `#F7D48E` em `#2E2410` · `#FAC2BB` em `#33181A` | acima de Lc 75 |
| Botão de perigo | fundo `#FAC2BB`, texto `#0E1214` | 12,1:1 |

**Tipografia, espaços e medidas:**

| Nível | Tamanho / linha | Peso |
| --- | --- | --- |
| Título da tela | 28 / 34, espaço entre letras -0,015em | 600 |
| Título de bloco | 18 / 26 | 600 |
| Título de seção | 24 / 32 | 600 |
| Destaque | 20 / 28 | 600 |
| Número de destaque | 32 / 40, sem quebra de linha | 600 |
| Corpo | 16 / 24 | 400 |
| Botão / rótulo de campo | 16 / 24 e 14 / 20 | 500 |
| Secundário | 14 / 20 | 400 |
| Pequeno (etiqueta, legenda) | 12 / 16, sem maiúsculas | 500 |
| Título do site (display) | de 34 a 48 px, fluido, espaço entre letras -0,025em, numa cor só | 600 |

- **A escala de 8 tamanhos** (DEC-367): 12, 14, 16, 18, 20, 24, 28 e 32 px, mais o display fluido do site; nenhum outro.
- **Só a Inter** em tudo (pesos 400, 500 e 600), com números de largura fixa só nas colunas e nos números que mudam (DEC-510; no texto corrido eles alargam o hífen); a Figtree saiu com os
  arquivos dela (DEC-367). O título é sempre de uma cor só.
  Texto corrido com até cerca de 70 caracteres por linha.
- Espaços: 4, 8, 12, 16, 20, 24, 32, 40, 48 (o 64 só entre seções do site). Cantos (DEC-367): 6 (caixa
  de marcar, rótulo e selo de estado), 8 (botão, campo), 12 (cartão), 16 (janela e folha); a cápsula só em avatar, chave,
  contador, barra de progresso e no estado de conexão; nenhum canto fora dos tokens.
- Bordas de 1 px (2 px no campo com erro); a divisória das listas é a borda suave (`--borda-suave`), mais leve que o
  contorno do cartão. Foco: anel de 3 px na marca, afastado 2 px, e a margem de rolagem (`--margem-foco`, 104 px) para a
  barra fixa e o botão flutuante não cobrirem o campo. Sombra só no que flutua, em duas camadas leves (menu e busca,
  `--sombra-menu`; janela e folha, `--sombra-janela`; botão flutuante, `--sombra-flutua`); cartão sem sombra; no escuro,
  sem sombra.
- Alvo mínimo de 44 px; botão principal e barra de baixo com 48 px. Ícones Lucide de 16, 20 ou 24 px, traço 1,75, na cor
  do texto 2. Toggle de 52 × 32 px.
- Movimento por função (DEC-367): 100 ms (toque e passar do mouse), 200 ms (o padrão), 240 ms (o que entra) e 160 ms (o
  que sai), nada acima de 250 ms; o "Salvo" com check usa o tempo de entrar; tudo desligado por "Reduzir movimento".
- Aparência: "Claro ou escuro", claro de padrão; o celular em modo escuro não escurece a página sozinho.

**Regras do painel (onda 1):** cabeçalho branco com borda embaixo (sai o escuro); aba ativa na marca; densidade média;
no máximo 4 blocos no topo de cada aba; gráficos com o Chart.js que já está no site, com as cores novas (pizza vira
barras). **Componentes e estados** (botões, campos, toggle, abas, cartão, lista, etiqueta, aviso, janela, mensagem
rápida, busca, indicador, gráfico, estado vazio): a tabela completa está no plano, aba "P12", seção "Componentes e
estados".

**Peças comuns do painel e da Central (DEC-510):** botão, etiqueta, campo, estado vazio e o passar do mouse moram no
`assets/ancora/paineis.css`; o estilo de cada um escreve só a diferença.

**O que muda no Âncora** (a Central adota na entrega 5; o arquivo único de cores e tamanhos nasce na entrega 2 sem mudar
a aparência da Central): Figtree → Inter; números de largura fixa (desde a DEC-510, só em coluna e no número que muda); rótulo de 11 a 12 px em 700 e maiúsculas → 12 px em
500; fundo `#f2f5f7` → branco; cinzas azulados → neutros esverdeados; texto-3 `#5b6676` → texto 2 `#4A545A`; cor
principal `#047857` → `#0A5148`, verde só para "deu certo"; menu lateral escuro → claro (fundo 2, borda à direita,
selecionado na marca suave com barra de 3 px); aviso de informação neutro; borda de campo própria de 3:1; cantos
6/10/14/20 → 6/8/12/16; cartão sem sombra; links do caminho de 32 para 44 px; aparência sem "automático"; escuro
refeito; estado vazio com uma frase e uma ação; espera longa explicada; gráficos só de barra ou linha; "Confirmar" nunca
no lugar do botão que abriu. Lista completa (22 itens) no plano, aba "P12".

**O que vira teste automático (entrega 2):** no `verificar_site.mjs`, lendo o código: toda cor das páginas migradas
está nas tabelas acima; `#B4741A` e `#5E676E` não aparecem; `#E3E7E8` nunca em campo; nada abaixo de 12 px; nenhum peso
acima de 600; a Figtree em qualquer lugar é erro (DEC-367); números de largura fixa só nas colunas e nos números que mudam (DEC-510); sombra só no que flutua; escuro só pela
escolha; "Reduzir movimento" em toda página; nenhuma animação acima de 250 ms; desde a DEC-367 também a escala de 8
tamanhos, os cantos dos tokens, a borda suave das listas, a margem do foco e o título de uma cor só; o limite de tamanho do
painel (proposta: metade dos 405 KB de hoje). Nos testes de tela (Chrome e Safari): todo clicável com 44 px ou mais;
todo texto com 12 px ou mais e contraste medido contra o fundo real; sem rolagem para o lado em 360 px nem com zoom de
200%; anel de foco no Tab; com o celular em modo escuro, a página continua branca; com "Reduzir movimento", nada anima.
Os 9 testes `painel_*.mjs` mudam só os seletores, nunca o que conferem.

## 12. Contrato de dados por tela

O que cada tela chama e o que usa da resposta, como o painel antigo lia (levantamento de antes da troca). Todo pedido leva o cabeçalho
`x-rxsync-origem` e a sessão em `x-rxsync-painel`; qualquer resposta com `entrar: true` manda
para a entrada (estado "Sessão vencida"). O formato completo de cada resposta está no n8n simulado dos testes de tela
(`rxsync-website/scripts/conferir/testes_tela.mjs`), que a entrega 2 usa.

| Tela | Chama | Usa da resposta |
| --- | --- | --- |
| Abertura (todas) | 24 `abrir` | `ok`, `mensagem`, `entrar`, `papel` (`dono` ou `equipe`), `editaveis` (os 74 campos), `somenteLeitura` (`razao_social`, `cnpj`, `representante_nome`, `representante_cpf`, `endereco_faturamento`, `plano`, `valor_mensal`, `numero_whatsapp`), `recursos` (`documentos`, `fila`, `pesquisa`, `reconhecer`, `tipo_visita`, `empilhamento`, `preconsulta`, `medicos`, `relacionamento`, `assistente_dono`, `pacientes`; `teste_gestao`, desde o `sql/068`: a faixa do teste em Hoje diz "Durante o teste, tudo do plano Gestão está liberado.", DEC-166), `conta` (`situacao`: `em_teste`, `teste_aguardando`, `teste_encerrado`, `suspenso`, `cancelado`; `no_ar`, `dias_restantes`, `trial_fim_br`, `cancelar_em` em dd/mm/aaaa enquanto o dia não chegou: o 24 só passou a mandar no pente fino da camada 3, I-03, e até lá o aviso "Cancelamento agendado … Desistir do cancelamento" de Hoje nunca aparecia) e o limite de Informações extras (`limite_catalogo`) |
| Abertura (com sessão) | 29 `termos_estado`, `assistente_estado` | `pendente`, link e data dos Termos; `so_baixar` (fim do contrato); a pausa (`ativo`, `status`, `pausada_em`, `pausa_motivo`: `painel`, `pedido` ou `rxsync`, DEC-317; `pode_pausar`, `pode_retomar`); `sair` |
| Hoje | `agenda_listar`, `agenda_documentos`, `indicadores` (os 3 números, depois) | consulta: `id`, `inicio`, `fim`, `nome_paciente`, `telefone_paciente`, `servico`, `observacoes`, `criado_por` (`ia` ou equipe), `visto`, `presenca_confirmada`, `presenca_equipe` (a equipe marcou "Confirmou", DEC-597), `pago_em`, `pago_origem`, `status`; documento: `recebido_em` |
| Agenda | `agenda_listar` (`de`, `ate`; `nao_pagas`; `sem_telefone`, DEC-329; `sem_lembrete`, DEC-470) | o mesmo da consulta, mais `medico_id`, `tipo_consulta_id`, `pagamento_link_enviado_em`, `origem_externa`, `no_externo`, `externo_plataforma`, `preconsulta` (as respostas), `paciente_id` |
| Consulta | `agenda_criar`, `agenda_editar` (de novo, com o encaixe permitido, depois do erro "conflito" ou "fora da grade"), `agenda_pago`, `agenda_visto`, `agenda_visto_desfazer`, `agenda_pagamento_enviar`, `agenda_cancelar` (com `motivo` e `motivo_outro`, opcionais), `agenda_cancelar_desfazer`, `agenda_presenca` (`valor`), `agenda_comparecimento` (`valor`: `chegou`, `faltou` ou vazio), `agenda_excluir` | `ok`, `mensagem`, `pagamento.mensagem` (o resultado do envio do link) |
| Agenda › Lista de espera, Documentos | `agenda_fila`; `agenda_documentos`, `agenda_documento_excluir` | as linhas da fila; os documentos com `recebido_em` |
| Agenda › Ajustes da agenda (grade) | `agenda_grade_listar`, `agenda_grade_salvar` | a grade por dia (faixas de início e fim); o aviso do Reservio ou do modo médicos |
| Médicos e tipos | `agenda_medicos_listar`, `agenda_medico_salvar`, `agenda_medico_ativo`, `agenda_medico_funcao`, `agenda_tipo_salvar`, `agenda_tipo_ativo`, `agenda_grade_medico_salvar` | `modo_medicos`, os médicos (ativo, `agendamento`, `paga_consultorio`), os tipos (nome, duração, retorno, link, `valor`) e a grade de cada médico |
| Perguntas antes de agendar | `agenda_preconsulta_listar`, `agenda_pergunta_salvar`, `agenda_pergunta_ativo` | as perguntas (texto, vale para, obrigatória, ordem, ativa) |
| Feriados | `agenda_feriados_ver`, `agenda_feriados_salvar` | estado, cidade, facultativos, "Atendo" e "Não atender" (`assets/municipios/` para a lista) |
| Receber dos pacientes | `salvar`; 32 `situacao`, `conectar`, `desconectar`; `agenda_medicos_listar` e `agenda_tipo_salvar` (os tipos) | os campos `func_pagamento_link`, `pagamento_link`, `pagamento_texto`, `pagamento_valor_padrao`, `pagamento_no_lembrete`; a situação do Asaas (a chave nunca volta) |
| Integração e planilhas | 12 `status`, `conectar`, `configurar`, `atualizar_opcoes`, `sincronizar`, `desconectar`, `pendencia_resolver`, `pendencia_reabrir` (também em Hoje e na Agenda, DEC-248); `agenda_importar`, `agenda_importacoes`, `agenda_importacao_desfazer` | a situação do Reservio, os serviços e profissionais; o relatório da importação (o arquivo, CSV ou .ics, é lido no aparelho; do .ics, a prévia diz quantas entram sem telefone e sem lembrete, DEC-328) |
| Pacientes e Paciente | `paciente_listar`, `paciente_ver`, `paciente_salvar`, `paciente_juntar`, `paciente_nao_contatar`, `paciente_excluir`, `paciente_duplicados`, `paciente_importar`, `paciente_importacoes`, `paciente_importacao_desfazer` | a lista paginada (50 por vez) e a ficha: `nome`, `telefone`, `email`, `data_nascimento`, `observacao`, código, consultas futuras e passadas, "não contatar", de onde veio |
| Assistente (páginas) | `salvar` (campo a campo, ao sair) | `ok`, `mensagem` (o motivo quando recusa, por exemplo recurso do Gestão) |
| Assistente › Perguntas frequentes (S2, `sql/076`) | 24 `faq_listar`; `faq_salvar` (`itens`: a lista inteira, cada uma com `id` quando já existe, `pergunta` e `resposta`) | `itens`, `antigas` (as sem o marcador, que só a RXSync muda), `limite` (20), `limite_pergunta` (200), `limite_resposta` (800); ao salvar, `ok` ou `mensagem` |
| Consulta › Ver a conversa (S5, `sql/077`) | 24 `agenda_conversa` (`id`) | `ok`, `mensagens` (`de`: `paciente`, `assistente` ou `equipe`; `texto`; `em`), `sem_conversa` ou `mensagem` |
| Assistente (estado) | 29 `assistente_estado` (o pausar e o retomar saíram do painel, DEC-334, e da lista do 29, DEC-338); 23 `testar`, `whatsapp` | o estado; o link do teste |
| Resultados | `indicadores` (`dias`), `agenda_avaliacoes` | `conversas`, `tempo_resposta_seg`, `agendadas_ia`, `agendadas_manual`, `taxa_agendamento`, `canceladas`, `fila_entradas`, `vagas_repostas` (e os do período anterior); as avaliações (`pesquisa_nota`, `pesquisa_comentario`) |
| Conta › Plano e pagamento | `assinatura_ver`, `assinatura_trocar_plano`, `assinatura_pagar_teste`, `assinatura_escolher_plano` (DEC-283), `assinatura_pedido`, `assinatura_desistir`; 29 `conta_exclusao_pedir` | `plano`, `plano_chave`, `valor`, `situacao`, `proximo_vencimento`, `cancelar_em`, `trial_fim`, as cobranças (`historico`, `abertas`); na conta em teste sem plano, `sem_plano`, `primeira_cobranca`, `implantacao_valor` e `email_cobranca` |
| Conta › Assinatura e WhatsApp › WhatsApp da clínica | 23 `status`, `qr` | a situação da conexão e o código (só na tela) |
| Conta › Pessoas (Equipe, Acessos recentes) e Dados e contrato (Baixar meus dados) | 29 `equipe_listar`, `equipe_convidar`, `equipe_remover`, `acessos_recentes`, `dados_exportar` (`parte`, `pagina`) | as pessoas; os 100 eventos (sem IP); as páginas de 2.000 linhas (o CSV é montado no aparelho) |
| Chat | 13 `/assistente-dono` | o texto da resposta; desde o S11 (#203), também `confirmar` (a resposta pede "Confirma?": o cartão com "Confirmar" e "Não" manda "Sim, confirmo." ou "Não, deixa como está." como a próxima mensagem), `mudou` (o que as ferramentas mudaram e deu certo, no cartão "O que mudou") e `areas` (a página recarrega só a agenda ou a grade que mudou; sem `mudou`, recarrega as duas, como antes) |
| Entrada | 29 `entrar`, `entrar_codigo`, `senha_pedir`, `senha_nova`, `retomar`, `lembranca_usada`, `sair` | a sessão (`sessionStorage`) e a lembrança (`localStorage`); nada mais no navegador |

## 13. Estados da consulta e da conta

**Consulta** (tabela `agendamentos`): dois estados e quatro marcas soltas. Desde o `sql/075` (S4), a equipe marca
"Chegou" ou "Faltou" na consulta que já começou (`comparecimento`), e o cancelamento pode levar um motivo. A "confirmada"
é a do lembrete: o paciente responde e a linha muda sozinha.

```mermaid
stateDiagram-v2
  [*] --> Confirmada: IA, equipe, importação ou Reservio
  Confirmada --> Cancelada: agenda_cancelar (a vaga vai para a lista de espera)
  Cancelada --> Confirmada: agenda_cancelar_desfazer (horário livre, no futuro, vaga não oferecida)
  Cancelada --> [*]: agenda_excluir
  state Confirmada {
    [*] --> Nova
    Nova --> Vista: abrir a consulta (agenda_visto)
    Vista --> Nova: marcar como não vista (agenda_visto_desfazer)
    --
    [*] --> NaoPaga
    NaoPaga --> Paga: agenda_pago ou Asaas
    Paga --> NaoPaga: desmarcar (painel)
    --
    [*] --> SemResposta
    SemResposta --> PresencaConfirmada: o paciente responde ao lembrete, ou Confirmou (equipe)
    PresencaConfirmada --> SemResposta: Desfazer (só o que a equipe marcou)
    --
    [*] --> SemMarca
    SemMarca --> Chegou: agenda_comparecimento (depois do início)
    SemMarca --> Faltou: agenda_comparecimento (depois do início)
    Chegou --> SemMarca: desmarcar
    Faltou --> SemMarca: desmarcar
  }
```

| Marca | Coluna | Quem muda | Na tela |
| --- | --- | --- | --- |
| Estado | `status` (`confirmado`, `cancelado`) | IA, equipe, Reservio; a equipe desfaz o cancelamento (`sql/066`) | Cancelada só no filtro Canceladas |
| Vista | `visto` | equipe (abrir a consulta; "Marcar como não vista" desmarca, desde o `sql/066`) | "Nova" em Hoje e no filtro Novas até abrir |
| Paga | `pago_em`, `pago_origem` | equipe (toque) ou o Asaas da clínica | selo "Paga" / "Não paga" na linha |
| Presença confirmada | `presenca_confirmada` | o paciente, pelo lembrete, ou a equipe, pelo "Confirmou" (DEC-597) | "confirmou presença" na linha |
| Bloqueio | `servico = BLOQUEIO` | equipe | "Horário bloqueado"; sem paga, link nem WhatsApp |

**Conta** (`cadastro.status`; conferido nos workflows 20, 21, 23, 25, 29, 30 e 31 e em [clientes](clientes.md)):

```mermaid
stateDiagram-v2
  state "Aguardando dados" as Aguardando
  state "Em implantação" as Implantacao
  state "Em teste" as EmTeste
  state "Teste encerrado" as TesteEncerrado
  [*] --> EmTeste: criar a conta (20)
  [*] --> Pago: caminho antigo, pagou antes (30)
  EmTeste --> Implantacao: Sobre a clínica (29)
  Pago --> Aguardando: Entrar no painel (21)
  Aguardando --> Implantacao: Sobre a clínica (29)
  Implantacao --> Ativo: WhatsApp conectado (23)
  Ativo --> TesteEncerrado: fim do teste (25)
  TesteEncerrado --> Ativo: pagou (30, 25)
  Ativo --> Suspenso: 10 dias de atraso (31)
  Suspenso --> Ativo: pagou (30, 31)
  Ativo --> Congelado: congelar, pela Central (04, 31)
  Congelado --> Ativo: reativar, pela Central (04)
  Ativo --> Cancelado: cancelar_em (31)
  Suspenso --> Cancelado: cancelar_em (31)
  TesteEncerrado --> [*]: dados apagados em 15 dias (25)
  Cancelado --> [*]: dados apagados em 15 dias (31)
```

| Estado | O que o painel mostra |
| --- | --- |
| Aguardando dados, ou Em teste antes de "Sobre a clínica" | o primeiro acesso: "Sobre a clínica" (DEC-285, DEC-301) |
| Em implantação (falta o WhatsApp) | cartão em Hoje: "Conectar o WhatsApp" (`situacao = teste_aguardando` ou `no_ar = false`) |
| Em teste | cartão em Hoje com os dias que faltam e "Pagar"; primeiros passos |
| Ativo | o painel normal; pausada e "atendendo só no teste" são faixas, não estados da conta |
| Teste encerrado | IA parada; cartão "Pagar o teste agora" (pagou: volta a Ativo); apagado em 15 dias se não pagar |
| Suspenso | faixa no alto: "Assistente suspensa · Pagar" |
| Cancelamento agendado (dentro de Ativo, 30 dias) | cartão com a data e "Desistir do cancelamento" |
| Cancelado | tela "O contrato terminou": só baixar os dados e sair, por 15 dias |

## 14. Medidas de hoje (linha de base)

O painel antigo aberto no tamanho de um iPhone (390 px), com o n8n simulado e dados inventados; 28 telas medidas
(25/10/2026). O painel novo tem de chegar à coluna da direita, e o piloto compara com estes números.

| Medida (28 telas) | Hoje | Meta |
| --- | --- | --- |
| Testes do site e de tela | 26 de 26 passam; conferidor do site OK | continuar passando, também no Safari |
| Tamanho do painel antigo | 405 KB (104 KB comprimido), 4.499 linhas, 860 funções, um arquivo só | metade, dividido em arquivos |
| Textos com contraste abaixo de 4,5:1 | 207 de 762 (27%); a barra de abas de baixo tem 3,1:1 e o horário da agenda 2,6:1 | 0 |
| Textos abaixo de 12 px | 233 de 762 (31%), quase todos de 11 px | 0 |
| Tamanho do texto mais usado | 14 e 15 px; só 28 textos com 16 px | corpo de 16 px |
| Alvos de toque abaixo de 44 px | 117 de 406 (29%): abas da Agenda (38 px), chaves (50 × 30), "Testar" (40 × 21), voltar (33 px) | 0 |
| Alvos abaixo de 24 px | 23 (caixas dos lembretes, 20 × 20, e campos da grade) | 0 |
| Altura de Agenda › Ajustes da agenda no celular | 5.038 px (cerca de 6 telas) | dividir em páginas |
| Botão flutuante "Perguntar" | cobre conteúdo em várias telas | sai do canto (ícone no alto) |
| Botões sem nome para leitor de tela | 0 | 0 |
| Fileiras de controles antes da primeira consulta (Agenda) | 4 (a agenda começa a 360 px de 844) | 1 |
| Cores soltas no arquivo | 43 | só as das tabelas da seção 11 |

**Painel novo (entrega 2, com a cor, medido pelos testes):** 0 alvo abaixo de 44 px, 0 texto abaixo de 12 px e 0
contraste abaixo de 4,5:1 nas 42 telas (`painel_acessibilidade.mjs`, no Chrome e no Safari); sem rolagem para o lado em 360 e 320
px; 369 KB (102 KB comprimido), em 15 arquivos de fonte; nenhuma cor solta fora do `tokens.css`; 27 de 27 testes de
tela passam, e os 10 do painel também no Safari.

**Como medir no piloto (entrega 3):** (1) falhas automáticas (contraste, alvos, textos pequenos, cores fora da lista):
meta zero; (2) tarefas com tempo e toques (mudar o horário de atendimento, achar um paciente, pausar a assistente): igual
ou menor; (3) erros e voltas nessas tarefas: menos; (4) primeira impressão, nota de 1 a 5 para "parece confiável" e
"parece organizado": subir; (5) funil da Central (Análise › Crescimento), 30 dias antes e depois. Ficou melhor se a 1
zerou, a 2 e a 3 não pioraram e a 4 subiu.

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]. As listas do que já saiu (o histórico) não levam rótulo.

**App da Tela de Início no iPhone (27/10/2026, `rxsync` #91; relatório em `docs/auditorias/2026-10-27-emails-escuro-teclado.md`):**
- a conversa do assistente de gestão passa a ficar acima da barra de baixo do iPhone (antes, o campo e o "Enviar" ficavam
  embaixo dela);
- com o celular deitado, o trilho da esquerda e o conteúdo se afastam do entalhe (`env(safe-area-inset-left/right)`);
- o aviso rápido também se afasta dos lados.
- O painel não tem tema escuro para escolher: o `data-tema="escuro"` só existe nele porque vem do `tokens.css`.

1. ~~**"Atendendo só no teste" some ao recarregar.**~~ Desde o PR E de 27/10/2026 (S1, DEC-171), o 24 diz ao abrir
   (`conta.atendendo_teste`: no ar, com a caixa do WhatsApp e a caixa em uso diferente dela) e a faixa aparece logo.
2. ~~**A FAQ do onboarding não muda depois**~~ (S2). Desde o `sql/076` (#203, lote 2), muda em Assistente › O que ela sabe › Perguntas frequentes.
3. ~~**Nomes velhos no servidor**~~: a "aba Assinatura" do 23 e o "Funil" da Central do 40 e do 41 saíram no PR B de
   27/10/2026 (S7 e S8). A busca do painel novo continua achando "Assinatura" e levando a Conta › Plano e pagamento.
4. ~~(saiu em 02/12/2026: o item A-12 do plano de zerar, B-10)~~
5. **[anotação]** **Frequência estimada.** A coluna "Frequência" da seção 6 é estimativa; o piloto corrige.
6. **[anotação]** **A busca do painel novo é menor que a do plano:** acha telas, pacientes e consultas; os 74 campos e as ações ficam
   para depois (regra "nada novo").
7. **[anotação]** **Tamanho:** o painel novo tem **358,9 KB** (367.555 bytes em 18/12/2026, depois da DEC-421, que tira na montagem os espaços que não fazem diferença; 397,8 KB, 407.376 bytes, antes dela; 384,7 KB, 393.951 bytes, em 18/11/2026; 397,5 KB, 407.025 bytes, depois do PR 1 da auditoria, com a FAQ no `painel/faq.js`; 372 KB em 26/10/2026; eram 369 KB na entrega 2): sobram cerca de 41 KB para o limite de 400 KB do `verificar_site.mjs`. O tour, o instalar e as notificações já foram para arquivos à parte (DEC-178); o que crescer além disso vai para um arquivo à parte (DEC-187: o limite continua 400 KB). Antes: abaixo dos 405 KB do painel antigo mas acima da meta "metade" (correção 7 do plano); o
   `verificar_site.mjs` trava em 400 KB.
8. **[anotação]** **Piloto curto:** 30 minutos na clínica de teste, em vez de 1 a 2 semanas (decisão do Jean, 26/10/2026). O que a
   equipe estranhar no uso entra como ajuste num PR do painel; voltar atrás é reverter o PR da troca.
9. ~~**O endereço escrito nos e-mails**~~ passou a `rxsync.com.br/painel/` no PR B de 27/10/2026 (S14: workflows 23, 24 e 31
   e, pelo `sql/065`, os e-mails do banco); o link de antes, com o `?t=`, acabou no `sql/100` (DEC-212), e a página do painel antigo, no par 2 (DEC-213).
10. ~~**O estado do WhatsApp e o reconectar longe de Hoje, e o teste que tirava a assistente do WhatsApp**~~ saíram no
    código de 11/12/2026 (DEC-352, [`docs/front/whatsapp-hoje.md`](../front/whatsapp-hoje.md)): o bloco "WhatsApp da
    clínica" em Hoje, a 1 toque, e o teste em paralelo; o "Atendendo só no teste" e o "Voltar a atender no WhatsApp" saíram.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-384](../decisoes.md#dec-384) · O acabamento da tela das perguntas com o Reservio: o estado e a linha de "O que ela faz" pela `rsvOn()`, o rótulo "Serviço do Reservio" uma vez só e o `status` do 12 só com o Reservio ligado
- [DEC-421](../decisoes.md#dec-421) · O peso do painel: a montagem tira do código e do estilo os espaços que não fazem diferença (de 407.376 para 367.555 bytes), sem mudar a tela nem o limite
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-066](../decisoes.md#dec-066) · Central: liga/desliga num toque e confirmação em 3 níveis conferida no servidor
- [DEC-068](../decisoes.md#dec-068) · Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-115](../decisoes.md#dec-115) · Equipe no painel: até 3 pessoas, e o que só o dono faz, conferido no banco
- [DEC-136](../decisoes.md#dec-136) · Painel: pausar e retomar a assistente (dono e equipe) e os acessos recentes
- [DEC-145](../decisoes.md#dec-145) · IA da Central: o banco conduz a conversa e roda as ferramentas
- [DEC-152](../decisoes.md#dec-152) · CSP em todas as páginas do site
- [DEC-153](../decisoes.md#dec-153) · O projeto do antigo cliente Enterprise não muda mais (substituída por DEC-221)
- [DEC-157](../decisoes.md#dec-157) · A assistente se apresenta pela frase da clínica; sem texto fixo de emergência (o S6 não será feito)
- [DEC-170](../decisoes.md#dec-170) · Desmarcar "vista" e desfazer o cancelamento pelo painel, só com o horário livre e no futuro; nenhuma mensagem ao paciente
- [DEC-171](../decisoes.md#dec-171) · "Atendendo só no teste" ao abrir o painel e "Precisam de você" em Hoje (pedido de pessoa e urgência), com prazo de 30 dias
- [DEC-197](../decisoes.md#dec-197) · Pedidos da clínica CLI-904: "Ajustes da agenda" no lugar de "Horários"; "Como a clínica recebe" com o link de cada tipo num lugar só; token e ID do negócio juntos ao conectar o Reservio; a lista de plataformas com o link de agendamento
- [DEC-173](../decisoes.md#dec-173) · Reservio manda nos horários: serviços marcados, horários e reserva na hora, equipe pelo mesmo caminho, pendências
- [DEC-248](../decisoes.md#dec-248) · As telas do Reservio no padrão do painel: "Ajustes da agenda" sem moldura; o que fazer no Reservio em Hoje e no "Filtro" da Agenda, com "Já fiz" e "Desfazer"; a Nova consulta só com os horários livres e o serviço do Reservio obrigatório; a página no molde E, com o raro no ⋯; o conectar em 2 passos
- [DEC-187](../decisoes.md#dec-187) · Depois da auditoria de fluxo e design: "Precisa de você", o painel em 400 KB com a FAQ à parte, sem "Cobrar a Implantação completa", o 02 renomeado
- [DEC-212](../decisoes.md#dec-212) · O fim do link do painel com token (`?t=`); os nomes novos das duas ações da Central
- [DEC-213](../decisoes.md#dec-213) · O painel antigo sai por inteiro (a página de passagem, o aviso do `?t=` e as assinaturas antigas das funções)
- [DEC-223](../decisoes.md#dec-223) · "Pagamento por Pix combinado com a RXSync" em Plano e pagamento e a faixa "WhatsApp desconectado" (com o e-mail do 23)
- [DEC-239](../decisoes.md#dec-239) · O padrão de nomes da #265: as linhas novas do dicionário (Central, clínica × cliente, aviso de evento, resumo do paciente e da agenda) e as exceções escritas; as renomeações depois da Fase 4
- [DEC-243](../decisoes.md#dec-243) · O código do WhatsApp que não vem: a tela espera uns 45 segundos, avisa a RXSync e diz à clínica o que fazer
- [DEC-283](../decisoes.md#dec-283) · Conta › Plano e pagamento › "Escolher o plano" (o D6 do cadastro progressivo): a conta em teste sem plano escolhe o plano e passa os dados de quem paga; a cobrança pelo 30, como no "pagar o teste"
- [DEC-302](../decisoes.md#dec-302) · O resumo do contrato no "Escolher o plano", antes do "Ir para o pagamento": prazo e cancelamento conforme o ciclo e os 7 dias para desistir, a Implantação completa e a franquia vindas do 24, o que a assistente não faz e o link para os Termos
- [DEC-620](../decisoes.md#dec-620) · O e-mail da conversa de teste sai uma vez, com a entrada pelo código
- [DEC-581](../decisoes.md#dec-581) · Criar a conta: 4 passos, "Lembrar este aparelho" e o código vencido explicado
- [DEC-580](../decisoes.md#dec-580) · A conversa de teste antes de conectar, o que se escreve fica guardado, o opcional numa dobra e a ajuda pelo chat
- [DEC-579](../decisoes.md#dec-579) · Conectar antes de lançar a agenda, com a marcação desligada, e a faixa "Conectar o WhatsApp"
- [DEC-301](../decisoes.md#dec-301) · O cadastro antigo no primeiro acesso, no passo em que parou (`sql/151`); o responsável técnico e, ao cadastro antigo sem o número, o WhatsApp da clínica em "Sobre a clínica"; o "Próximo passo" no Hoje; `/painel/#codigo` abre a entrada só com o código
- [DEC-446](../decisoes.md#dec-446) · "A assistente não responde a este número." na dica do "WhatsApp que recebe os avisos", e o teste de um celular que não o receba
- [DEC-443](../decisoes.md#dec-443) · Testar de outro celular e as 12 horas de silêncio, no fim do primeiro acesso e no e-mail do go-live
- [DEC-285](../decisoes.md#dec-285) · O primeiro acesso da conta nova (o D3 "Sobre a clínica" e o D4 "Conectar o WhatsApp", só o dono, sem o menu, pelo `primeiro_acesso` do termos_estado, `sql/138`), a entrada só com o código no e-mail e os nomes novos do dicionário
- [DEC-317](../decisoes.md#dec-317) · A pausa visível: "A assistente está pausada" com "Retomar a assistente" em Hoje e em Conta › WhatsApp da clínica, a pergunta ao reconectar com a pausa e o retomar da pausa a pedido da clínica (substitui em parte a DEC-136)
- [DEC-352](../decisoes.md#dec-352) · O WhatsApp da clínica em Hoje (o estado e o "Reconectar", 1 toque) e o teste em paralelo, sem "Atendendo só no teste" nem "Voltar a atender no WhatsApp" (o desenho e o código de 11/12/2026)
- [DEC-310](../decisoes.md#dec-310) · O D4 pergunta antes do código "Qual número vai atender os pacientes?" (o do cadastro como sugestão, ou outro; "Pedir o código" e "Trocar o número"), e o código sai para o número escolhido

## 13. Depois dos testes do Jean de 31/10/2026 (#225)

O que mudou no
painel, por PR do site:

- **PR 5 (antes de conectar o WhatsApp, item 22):** quem nunca conectou não vê mais "Atendendo só no teste" nem um
  "Voltar" que não volta. Testar a assistente abre o teste sem tirar nada; Hoje mostra o cartão "Falta conectar o
  WhatsApp" com "Conectar o WhatsApp" (principal, leva a Conta › WhatsApp da clínica) e "Testar de novo"
  (secundário). O 23 responde `sem_whatsapp` ao "Voltar" de quem nunca conectou. Depois do go-live, nada muda.
- **PR 5 (chat do assistente de gestão, item 24):** `*x*` e `**x**` viram negrito e nenhum asterisco aparece solto; o
  servidor (13) também limpa o formato (PR 3).
- **PR 7 (instalar e notificações, itens 27 e 28):** um cartão "Instalar o painel" no alto de Hoje, só no navegador, com
  o passo a passo do iPad e do iPhone; as notificações só para "Precisa de você" (D12), ligadas por um segundo cartão em Hoje no app instalado; não há linha em Conta (desligar é nos Ajustes do aparelho, como o plano registra no item 28). O
  código fica em `painel/app.js` e `painel/sw.js` (DEC-178).
- **PR 10 (tour, item 23):** na primeira vez em cada tela principal (Hoje, Agenda, Agenda › Ajustes da agenda, Assistente,
  Pacientes, Conta), um cartão aponta de 1 a 4 coisas (13 paradas no total), uma de cada vez: "Continuar", "Ver depois"
  e "Pular". "Rever o tour" fica em Conta, ao lado de "O que mudou no painel". O estado é por pessoa no servidor
  (`rx_painel_tour`, `sql/081`) e o código em `painel/tour.js` (DEC-178). A lista de caminhos (com "Rever o tour") é
  copiada para cá no PR 11. O tour **por tarefa** (9 paradas, na ordem do primeiro dia, ligadas aos "Primeiros passos")
  está proposto, com os textos, na [auditoria dos pedidos do Jean](../auditorias/2026-11-01-pedidos-do-jean.md) (C,
  PJ-33 a PJ-35).

**Depois da auditoria de fluxo e design (01/11/2026, [relatório](../auditorias/2026-11-01-fluxo-e-design.md), DEC-187):**

- **Hoje:** nada empilhado no alto. O instalar e as notificações viram uma linha (nos primeiros passos ou no bloco "Neste
  aparelho", no fim), com a folha do passo a passo; "Agora não" vale 30 dias; os primeiros passos não repetem o WhatsApp
  do cartão de estado; o tour de Hoje não cobre o cartão de estado (FD-01, FD-02). O nome da clínica no cabeçalho fica
  afastado do estado (FD-07).
- **Consulta:** até 3 ações rápidas. Antes do início: "Marcar como paga", "Enviar link agora", "Remarcar"; depois:
  "Marcar como paga", "Chegou", "Faltou". "Marcar como não vista" fica embaixo, e a conversa (ver aqui ou no WhatsApp)
  fica num bloco só (FD-08, FD-11).
- **Perguntas frequentes:** lista e folha, como as "Perguntas antes de agendar", no arquivo à parte `painel/faq.js`
  (FD-14, FD-15, FD-21).
- **Entrada:** o botão se chama "Criar senha" (o nome que os e-mails do 23 e do 24 e o `sql/079` já citavam) e a caixa
  dos Termos diz a versão do link (FD-18, FD-19).
- **"Precisa de você"** em tudo o que se vê, também na notificação e na Central (FD-04).
- [DEC-290](../decisoes.md#dec-290) · A faixa "Termos atualizados" pela data do aviso de cada clínica, sem chave na Central
- [DEC-291](../decisoes.md#dec-291) · O dicionário: a janela do chat do site com o título "RXSync" e "Atendimento automatizado", sem o nome da Maria; o "chat da equipe" sem atalho na janela
- [DEC-326](../decisoes.md#dec-326) · O dicionário: o balão do assistente, a apresentação do assistente ("Como funciona") e o "Desfazer" no "O que mudou"; as ações 114 a 116
