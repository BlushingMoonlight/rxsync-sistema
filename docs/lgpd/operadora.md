# RXSync como operadora (RASCUNHO)

Operações com dados de **pacientes e potenciais pacientes** das clínicas. A clínica é a controladora: decide, responde
pela base legal e atende os pedidos dos pacientes. A RXSync trata só conforme as instruções do Anexo II dos Termos v6
(item 1). Revisto em 24/10/2026 (PR B da #191, N-41) contra o código e a Política v18. Ver o [README](README.md) para o que é este documento.

**Em todas as operações abaixo:**
- **Controladora:** a clínica.
- **Base legal:** da clínica (Anexo II, item 1). Para dado de saúde, art. 11 da LGPD. **A analisar**: se e como a RXSync
  precisa registrar a base de cada clínica.
- **Instrução da clínica:** Anexo II, item 2 (objeto e finalidade) e o que a clínica liga no painel (DEC-012).
- **Categorias de dados declaradas às clínicas:** Anexo II, item 4.

Suboperadores (Anexo II, item 9; o Resend entra no Anexo II da v7, DEC-151) × o que o código usa:

| Suboperador | Para quê | Onde | No código |
|---|---|---|---|
| Hostinger | hospedagem da plataforma e dos bancos | Brasil (São Paulo, conferido em 22/10/2026, #105) | n8n, Postgres, Chatwoot (`rxsync-chatwoot-7680ea-187-127-49-110.sslip.io`), Evolution (`rxsync-evolution-93znus-2c5a61-187-127-49-110.sslip.io`), nos endereços automáticos do Dokploy (Fase 4) |
| Anthropic | as respostas da assistente das clínicas, do assistente de gestão e da IA da Central (o Claude, DEC-321): com a chave `ia_claude_todas` ligada, todas as clínicas, também as que ainda não aceitaram os Termos v14, que são os primeiros a citar a Anthropic no Anexo II (DEC-332, com o risco escrito lá) | exterior (Estados Unidos) | workflow 08, chamado pelo 06, pelo 10 e pelo 13; o 09 (só a conferência, sem conversa) |
| OpenAI | a reserva da Anthropic nas respostas (DEC-321); a transcrição de áudio, a leitura de fotos e PDFs; o teste ao vivo do site | exterior | workflows 08 (reserva, chamado pelo 06, pelo 10 e pelo 13), 10 (áudio, fotos e PDFs) e 40 |
| Meta (WhatsApp) | canal de mensagens | exterior | **via Evolution API em modo não oficial (Baileys)**, sem contrato com a Meta (DEC-029, #104) |
| Resend | e-mails à clínica; o arquivo das conversas no fim do contrato; os e-mails que chegam a contato@ | exterior | **com dado de paciente** em dois casos: o CSV das conversas que o 31 manda ao e-mail do cadastro (O12, DEC-131) e os e-mails recebidos pelo 41, que podem citar pacientes |
| ~~Mensageiro antigo dos avisos internos~~ | não é mais usado desde 01/11/2026 (DEC-184): os avisos internos ficam na Central RXSync (Avisos, no Postgres, 90 dias) | — | — |
| Sistema de gestão da clínica / sistema Enterprise | agendamento; no Enterprise, API e avisos | conforme a clínica | Reservio (workflow 12); API (26 a 28) |

Chatwoot e Evolution são instalações próprias da RXSync na Hostinger, não fornecedores à parte (Política, seção 6).

---

## O1. Atendimento pelo WhatsApp (IA)

- **Titulares:** pacientes e potenciais pacientes que escrevem para o WhatsApp da clínica.
- **Dados:** nome, telefone, mensagens (inclusive áudio transcrito), dados que o paciente decide contar (inclusive de
  saúde, de forma incidental); CPF, nascimento e convênio quando a clínica pede; data da primeira conversa
  (`conversou_em`).
- **Finalidade:** atendimento, triagem administrativa e passagem para a equipe.
- **Onde fica:**
  - Chatwoot: conversas;
  - Evolution: a sessão do WhatsApp;
  - Postgres: `pacientes`, `uso_mensagens`;
  - Anthropic (o Claude, pelo workflow 08; DEC-321, DEC-332) e, na reserva, a OpenAI: o conteúdo necessário para cada
    resposta; a OpenAI também na transcrição do áudio;
  - execuções do n8n com erro, por 7 dias (#98; Política v18, seção 8).
- **Prazo:** Política: conversas enquanto durar o contrato. Código: no fim do teste ou do contrato, os workflows 25 e
  31 apagam a caixa de entrada no Chatwoot, a instância na Evolution e, desde o PR B da #191, os **contatos** da
  clínica no Chatwoot (nome e telefone), menos os protegidos: o telefone que também é paciente de outra clínica ativa,
  do dono, da equipe ou de outro número do cadastro (DEC-149). Os que sobraram de clínicas que saíram antes
  foram apagados em novembro de 2026.
- **Fora do Brasil:** sim (Anthropic e OpenAI; Meta pelo WhatsApp).
- **Medidas:** bloco de segurança contra manipulação da IA no prompt (#7, item 10); ferramentas ligadas pelo cadastro,
  nunca pela IA (DEC-018); execuções que dão certo não são gravadas. O webhook de entrada é assinado pelo Chatwoot e
  conferido no banco (DEC-119; modo `recusar` desde 24/10/2026, J-02b). O 10 só baixa anexo do endereço exato do
  Chatwoot da RXSync (PR B da #191).
- **No painel da clínica (desde o `sql/077`, S5):** na consulta, "Ver a conversa" mostra à equipe as últimas 20
  mensagens daquela conversa, lidas no Chatwoot na hora (o workflow 24 confere que é de uma caixa da clínica e tira as
  notas internas). Nada é copiado para o banco nem guardado; o registro do painel guarda só o nome da ação e a tela.

## O2. Leitura de fotos e PDFs (plano Gestão)

- **Dados:** a imagem ou o PDF (pedido de exame, guia, carteirinha, documento de identidade) e os dados administrativos
  extraídos.
- **Finalidade:** passar à equipe só os dados administrativos.
- **Onde fica:** OpenAI (leitura); `documentos_recebidos` (dados extraídos).
- **Prazo:** Política: enquanto durar o contrato; a clínica pode excluir no painel; tudo sai no fim do contrato. Código:
  confere (`rx_clinica_apagar`; exclusão no workflow 24).
- **Fora do Brasil:** sim (OpenAI).
- **Medidas:** a IA não interpreta conteúdo clínico (Política, seção 4.3; regra do produto).

## O3. Agendamento, lembretes, lista de espera e pesquisa

- **Dados:** consultas (nome, telefone, serviço, médico, tipo), resumo do paciente (briefing), lista de espera, nota e
  comentário da pesquisa.
- **Finalidade:** marcar, lembrar, oferecer vaga e medir satisfação.
- **Onde fica:** `agendamentos`, `fila_espera`, `pacientes` (workflows 10, 11 e 24).
- **Prazo:** Política: enquanto durar o contrato. Código: confere (`rx_clinica_apagar`).
- **Fora do Brasil:** só o que passa pela OpenAI na conversa.
- **Medidas:** pesquisa no máximo 1 a cada 30 dias (DEC-025); SAIR respeitado (DEC-024).

## O4. Perguntas antes de agendar (pré-consulta)

- **Dados:** as respostas do paciente às perguntas que a clínica cadastrou.
- **Onde fica:** `respostas_preconsulta`; trecho no briefing.
- **Prazo:** Política: 90 dias depois da consulta. Código: confere (workflow 03).
- **Medidas:** só liga se a clínica ligar (DEC-012).

## O5. Mensagens de relacionamento (plano Gestão)

- **Dados:** registro de cada aviso de retorno, convite para voltar, convite a quem faltou e convite do Google (data, tipo, situação, sem o
  texto); marca de "não contatar".
- **Onde fica:** `relacionamento_envios`; `pacientes.nao_contatar_em`.
- **Prazo:** Política: registro apagado em 400 dias; "não contatar" enquanto durar o contrato. Código: confere
  (workflow 03; `rx_clinica_apagar`).
- **Medidas:** só para quem já conversou (DEC-027); limites e SAIR (DEC-022, DEC-024); não envia em feriado (DEC-028).

## O6. Cadastro e importação de pacientes no painel (plano Gestão)

- **Dados:** nome, telefone, e-mail, nascimento, observação administrativa (nunca clínica), origem e data da
  importação; registro de exclusão só com código, data e origem.
- **Onde fica:** `pacientes`, `pacientes_juntados`, `importacoes_pacientes`, `pacientes_exclusoes` (workflow 24,
  `sql/026`).
- **Prazo:** Política: enquanto durar o contrato. Código: confere. O registro de cada exclusão a pedido do paciente (só o código, a data e a origem) fica até 5 anos depois do fim do contrato, como prova (`rx_limpeza_prazos`, DEC-134; Política, seção 8).
- **Medidas:** a planilha é lida no aparelho; só os 5 campos vão ao servidor; desfazer em 7 dias (DEC-040); exclusão
  anonimiza (DEC-037).

## O7. Integração com a agenda externa (Reservio)

- **Dados:** consultas da clínica no Reservio (nome e telefone do paciente, horários). Desde a DEC-173 (28/10/2026), a
  RXSync também **envia** ao Reservio, ao criar a reserva: o nome, o telefone e, se o paciente disser à assistente, o
  e-mail, como cliente da reserva, com o serviço, o horário e o profissional. O briefing, o motivo da consulta e qualquer
  dado de saúde nunca vão ao Reservio.
- **Onde fica:** `agendamentos` (com `origem_externa`); token da clínica cifrado em `integracoes_agenda` (a chave está no
  mesmo banco, #94).
- **Prazo:** como O3.
- **Compartilhamento:** Reservio (escolhido e contratado pela clínica).
- **Fora do Brasil:** a analisar (Reservio é uma empresa europeia; a conferir onde ficam os dados).
- **Medidas:** a sincronização só roda com a clínica ativa (DEC-100, #68). Um negócio do Reservio só fica ligado a uma
  clínica (o banco recusa o segundo, R-12), e a clínica de teste só conecta uma conta confirmada como de teste (DEC-173).
  Token recusado: nada mais vai ao Reservio até conectar de novo. O 12 não guarda execuções, nem as com
  erro, porque elas levariam a chave (PR B da #191).

## O8. Avisos à equipe da clínica

- **Dados:** pedido de atendimento, urgência, resumo do dia: nome, telefone e motivo do paciente.
- **Onde fica:** WhatsApp de avisos da clínica (`whatsapp_alerta`, pela Evolution). Se esse envio falha, a Central da
  RXSync recebe o aviso "Aviso NÃO chegou à clínica" **sem** o nome, o telefone e o motivo do paciente: só a clínica, o
  número de aviso, o tipo e o número da conversa (DEC-194; até 01/11/2026 ia ao mensageiro antigo, com os dados).
- **Prazo:** o do WhatsApp da clínica (fica com ela); o aviso interno, 90 dias na Central.
- **No painel da clínica (desde o `sql/067`, S3, DEC-171):** o pedido de uma pessoa ou a urgência (nome que o paciente
  disse, telefone só com dígitos, motivo em 1 ou 2 frases sem diagnóstico, se o aviso chegou) fica em
  `atendimento_chamados`, para a equipe ver em Hoje › Precisa de você e marcar "Resolvido" (desde o `sql/074`, sai também sozinho quando a equipe responde o paciente; nenhum dado novo). Sai em 30 dias (03), na exclusão do paciente a pedido dele (`sql/069`) e na hora
  em que a clínica fica com os dados apagados.
- **Fora do Brasil:** sim (Meta).
- **Medidas:** nenhum dado de paciente em aviso interno (DEC-194).

## O9. Assistente de gestão (dono da clínica)

- **Dados:** consultas, resumo do dia e cadastro de pacientes mostrados ao dono, só leitura.
- **Onde fica:** OpenAI (para montar a resposta); WhatsApp do dono.
- **Fora do Brasil:** sim (OpenAI).
- **Medidas:** só lê pacientes (DEC-041); a clínica vem da sessão de quem conversa no painel, conferida no banco
  (`rx_painel_token`, DEC-097 e DEC-119); pelo WhatsApp do dono, de um código de uso único que o 10 pede ao banco, preso à clínica (DEC-148); a IA nunca escolhe
  a clínica (#7, itens 4 e 5).

## O10. API, avisos de eventos e envio de mensagens (plano Enterprise)

- **Dados:** os dados que o sistema da clínica consulta; avisos com códigos, horários, motivo do encaminhamento e texto
  das mensagens da equipe; mensagens pedidas pela API.
- **Onde fica:** `api_uso`, `avisos_saida`, `api_envios`; o que chega ao sistema da clínica fica com ela (Anexo II,
  item 9.1).
- **Prazo:** Política: avisos 30 dias; pedidos de envio 90 dias, com o texto apagado ao terminar; uso da API 90 dias.
  Código: confere (workflow 03; DEC-051).
- **Compartilhamento:** o sistema indicado pela clínica (não é suboperador; a clínica responde por ele).
- **Medidas:** chave só como resumo SHA-256, limites, lista fechada (DEC-031); avisos assinados, só para `https`
  (DEC-032).

## O11. Fim do contrato e pedidos dos pacientes

- **Fim do contrato:** nos 15 dias, o painel só baixa os dados e sai ("Baixar meus dados", DEC-114 e DEC-131) e as
  conversas vão a pedido (O12). Depois, `rx_clinica_apagar` apaga todos os dados da clínica (DEC-038), e o 31 apaga
  a instância, as caixas e os contatos do Chatwoot (DEC-149).
- **Pedidos dos pacientes:** a Política manda o paciente à clínica; a RXSync encaminha e ajuda em até 5 dias úteis
  (Anexo II, item 6(iv)). A exclusão no painel atende o pedido de eliminação (DEC-037). Como a RXSync recebe e
  encaminha um pedido que chegue em contato@rxsync.com.br: [`rotinas.md`](rotinas.md), seção 2 (27/10/2026).
- **Cópias fora do banco:** execuções do n8n com erro (7 dias, #98), as mensagens antigas do mensageiro de avisos de antes de 01/11/2026 (O8, DEC-184), contatos do Chatwoot (O1) e as cópias
  do banco (8 dias no servidor e até 20 nas da Hostinger, DEC-511) não entram no `rx_clinica_apagar`; numa volta, quem foi apagado sai de novo.

## O12. Envio das conversas, da agenda e dos pacientes no fim do contrato (cláusula 19.2) e na clínica congelada

- **Dados:** três planilhas (DEC-206, `sql/093`): as mensagens das conversas da clínica com os pacientes (data, quem
  falou, texto), uma linha por mensagem; a agenda e os pacientes (as colunas do "Baixar meus dados", `rx_dados_clinica_csv`).
- **Onde fica:** o arquivo é montado na hora pelo 31, a partir do Chatwoot, e vai como anexo ao e-mail do cadastro da
  clínica; não fica guardado na RXSync. O pedido fica em `conversas_envios` (sem dado pessoal), 12 meses.
- **Quem pede:** a clínica, nos 15 dias depois do fim do contrato ou com a conta congelada; o Jean toca em "Enviar os dados ao
  e-mail do cadastro" na Central (DEC-131, DEC-206).
- **Compartilhamento:** Resend (envio do e-mail).
- **Fora do Brasil:** sim (Resend).
- **Medidas:** só para o e-mail do cadastro; a Central (Avisos) recebe só o aviso de que saiu ou falhou, sem o conteúdo.
