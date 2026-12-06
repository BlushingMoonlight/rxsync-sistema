# Projeto 1 — RXSync Gestão Inteligente

**Versão do escopo:** 5 · **Atualizado em:** 14/10/2026

O atendimento por IA no WhatsApp que a RXSync já oferece, com os upgrades do plano Gestão Inteligente. **Vale para todos os clientes** cujo plano inclua cada upgrade.

**R$ 999 de implantação · R$ 599 por mês.** A IA de atendimento está **incluída** na mensalidade.

Este arquivo é a fonte da verdade do Projeto 1 e, desde a DEC-221, da numeração dos itens: os números até o 211 já foram usados (aqui ou nos Projetos 2 e 3, que saíram com o projeto do antigo cliente Enterprise) e nunca são reaproveitados. **Próximo número livre: 212.**

## Regras de construção

- **Tudo é configurável:** cada item liga e desliga por clínica e, quando fizer sentido, por médico. As exceções são marcadas com 🔒 (sempre ligado).
- Toda função nova entra **desligada**. Para quem não liga, nada muda.
- Cada upgrade só funciona se o **plano do cliente** o incluir.
- Workflows novos da API: **26 - Clientes - API para extensões**, **27 - Clientes - Avisos de eventos** e **28 - Clientes - Envio de mensagens**.

## Já funciona hoje (itens 1 a 12)

Os itens configuráveis abaixo (3 a 9 e 11) têm liga/desliga por clínica no painel da clínica, e vêm ligados. O 3 (fotos e PDFs) e o 7 (fila de espera) só funcionam no plano Gestão Inteligente; os itens com 🔒 ficam sempre ligados.

- **1 · Atendimento por IA no WhatsApp** 🔒 — A IA responde os pacientes no número da clínica, a qualquer hora, de forma natural e no tom da clínica.
- **2 · Respostas sobre a clínica** 🔒 — Preços, procedimentos, endereço e preparo para consultas, com base nas informações cadastradas pela clínica.
- **3 · Leitura de fotos e PDFs** — A IA entende documentos enviados pelo paciente, como pedidos de exame e receitas.
- **4 · Agendamento direto** — A IA consulta os horários livres e marca a consulta, respeitando antecedência mínima e intervalos, sem marcar dois pacientes no mesmo horário.
- **5 · Briefing do paciente** — A cada agendamento, a clínica recebe um resumo de 2 a 4 frases sobre o motivo da consulta.
- **6 · Lembretes de consulta** — Mensagem automática antes da consulta, para reduzir faltas.
- **7 · Fila de espera** — Quando alguém cancela, o horário é oferecido a quem está na lista.
- **8 · Feriados por cidade** — A agenda bloqueia sozinha os feriados nacionais e municipais da cidade da clínica.
- **9 · Integração com o Reservio** — Os horários ficam sincronizados com a agenda externa da clínica.
- **10 · Passagem para um humano** 🔒 — Em assuntos sensíveis, ou quando o paciente pede, a IA aciona a equipe e avisa o paciente.
- **11 · Regras de linguagem** — A clínica define palavras e assuntos que a IA nunca usa.
- **12 · Autoedição** 🔒 — Página em que a clínica edita informações, horários, regras da IA e o liga/desliga das funções, sem depender da RXSync.

## Lote 0 — Correções

- **13 · Correção dos bugs graves** 🔒 — Proteção do cadastro contra alteração indevida e validação de pagamento no servidor, entre outras correções de segurança. Acompanhamento na issue #7.

## Lote 1 — ID do paciente

- **14 · ID único** 🔒 — Cada paciente ganha um número próprio no primeiro contato.
- **15 · Reconhecimento de quem volta** — A IA reconhece o paciente pelo telefone, chama pelo nome e não pede os dados de novo.
- **16 · Histórico ligado ao ID** 🔒 — Todas as consultas do paciente ficam reunidas num só lugar, inclusive as importadas do Reservio.
- **17 · Primeira consulta ou retorno** — O briefing indica automaticamente se o paciente é novo ou está voltando.

## Lote 2 — Empilhamento

- **18 · Liga/desliga no calendário** — A clínica escolhe se quer agrupar os pacientes ou não.
- **19 · Horários colados primeiro** — Num dia com pacientes, a IA oferece primeiro os horários vizinhos aos já marcados.
- **20 · Dias ocupados primeiro** — A IA prioriza dias que já têm atendimento, para não abrir um período por uma só consulta.
- **21 · Alternativas se o paciente recusar** 🔒 — A prioridade nunca impede o agendamento: se o paciente não quiser, a IA mostra os outros horários.

## Lote 3 — Médicos e tipos de consulta

- **22 · Cadastro de médicos** — Adicionar e remover médicos no painel da clínica. A clínica sem médico cadastrado continua funcionando como hoje.
- **23 · Tipos de consulta por médico** — Cada médico tem suas consultas, com nome, duração e prazo de retorno (por exemplo, primeira consulta de 60 min e retorno de 30 min).
- **24 · A IA identifica a consulta** — Ela entende qual consulta o paciente precisa e confirma com ele antes de agendar.
- **25 · Agenda por médico** — Cada médico tem a própria grade de horários.
- **26 · Empilhamento por médico** — O agrupamento funciona em cada agenda separadamente.
- ~~**27 · Reservio por médico**~~ — **Fora do Projeto 1** (decisão de 11/10/2026): fica para quando um cliente pedir. Com o Reservio ligado, a agenda continua como hoje (sem agenda por médico). O número 27 não é reaproveitado.

## Lote 4 — Pré-consulta

- **28 · Perguntas configuráveis** — A clínica define o que perguntar, para cada tipo de consulta.
- **29 · Coleta antes de confirmar** — A IA faz as perguntas na conversa antes de fechar o agendamento.
- **30 · Respostas guardadas** — As respostas ficam no cadastro do paciente e entram no briefing.

## Lote 5 — API para extensões

Abre dados para fora: chave guardada só embaralhada, registro de cada uso, limite de chamadas e cada chave enxerga só o próprio cliente.

- **31 · Avisos de eventos** — A RXSync avisa os sistemas ligados a ela quando o paciente agenda, remarca, cancela ou é encaminhado, ou quando chega mensagem da equipe.
- **32 · Envio de mensagens** — Outro sistema pede, e a RXSync envia a mensagem pelo WhatsApp da clínica.
- **33 · Consulta de paciente** — Outro sistema lê os dados de um paciente pelo ID.
- **34 · Agenda e configurações** — Outro sistema lê e altera a agenda e as regras da clínica (inclusive o liga/desliga): é o que permite o painel único.
- **35 · Números da equipe** — Mensagens da equipe são reconhecidas e não passam pelo atendimento de paciente.
- **36 · Chave de acesso por cliente** 🔒 — Cada cliente Enterprise tem sua chave; a API só funciona para quem a tiver.

## Lote 6 — Relacionamento

Limite diário de envios e opção de o paciente sair da lista, para não arriscar bloqueio do WhatsApp da clínica.

- **37 · Retorno vencido** — Quando o prazo de retorno do paciente passa, a IA avisa e oferece horários para remarcar.
- **38 · Reativação de inativos** — Mensagem automática para pacientes que sumiram há um tempo definido pela clínica, convidando a voltar.
- **39 · Pesquisa de satisfação** — Depois da consulta, o paciente dá uma nota e um comentário pelo WhatsApp; a clínica vê os resultados. (Já existe; falta ligar ao ID do paciente.)
- **40 · Avaliação no Google** — Convite para avaliar a clínica no Google, enviado a **todos** os pacientes atendidos, independente da nota (como pedem as regras do Google).

## Lote 7 — Cadastro de pacientes

Aba **Pacientes** no painel, para a clínica ver, organizar e trazer os pacientes de outro sistema. A numeração continua a mesma dos Projetos 2 e 3 (que saíram pela DEC-221): o próximo número livre era 210.

- **210 · Cadastro de pacientes no painel** 🔒 — Aba própria, sempre disponível no Gestão Inteligente (no Essencial, só a vitrine do plano). Busca por nome (sem acento), telefone ou código P-, lista paginada, ficha com e-mail, nascimento, observação administrativa curta (nunca conteúdo clínico) e as consultas futuras e passadas. Criar, editar (as consultas futuras passam a usar o nome e o telefone novos), juntar duplicados (o código antigo continua levando ao que ficou), marcar "não contatar" e excluir a pedido do paciente (as consultas passadas ficam anonimizadas e fica um registro só com o código, a data e a origem). *Status:* no ar (servidor no sql/026 e no workflow 24; tela no site). O assistente de gestão consulta o cadastro com a ferramenta `ver_paciente` (workflow 13, só leitura).
- **211 · Importação de pacientes** — Planilha CSV enviada pelo painel, com prévia antes de gravar (novos, já cadastrados, com erro) e sem duplicar; dá para desfazer em até 7 dias. Paciente importado não recebe aviso de retorno, convite para voltar nem convite do Google enquanto não conversar com a clínica no WhatsApp (vale para todos os pacientes: só recebe essas mensagens quem já conversou). *Status:* importação por planilha no ar (Pacientes › Importar e Importações; o arquivo é lido no aparelho e só nome, telefone, e-mail, nascimento e observação são enviados). Fica para depois: trazer os clientes direto da API do Reservio, que não tem lista de clientes (eles só aparecem dentro das consultas; quem nunca teve consulta lá precisa vir pela planilha).

## Histórico

- **Versão 5 (14/10/2026):** status dos itens 210 e 211 (cadastro e importação por planilha no ar; assistente de gestão consulta pacientes, só leitura). Clientes direto da API do Reservio ficam para depois.
- **Versão 4 (14/10/2026):** Lote 7, itens 210 (cadastro de pacientes) e 211 (importação). Mensagens de relacionamento (37, 38 e 40) passam a ir só para quem já conversou com a clínica (decisão do Jean). O fim do teste e do contrato passa a apagar todos os dados da clínica, inclusive pacientes, médicos e chaves da API.

- **Versão 3 (11/10/2026):** o item 27 (Reservio por médico) sai do Projeto 1 e fica para quando um cliente pedir. As consultas importadas do Reservio passam a ficar ligadas ao paciente (item 16). Workflow 28 (envio de mensagens, item 32) incluído na lista.
- **Versão 2 (10/10/2026):** escopo sai do docx e vem para o repositório. Regra "tudo configurável" com 🔒 para o que fica sempre ligado; o item 23 ganha o prazo de retorno; o 34 inclui o liga/desliga; numeração da API definida (26 e 27).
- **Versão 1 (08/10/2026):** docx "RXSync_Projeto_Clinica_Integrada".
