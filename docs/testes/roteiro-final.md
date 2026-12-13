# RXSync: o roteiro final de testes do Jean (#168)

O roteiro único que o Jean roda no iPad, de ponta a ponta, com tudo no ar: o servidor novo da Fase 4, o Reservio (#220 e
#223) e o Asaas da RXSync (#66; no sandbox, que vale como a produção até o token de produção sair). É a **etapa 4 da fila** (DEC-245). Este arquivo é a fonte do roteiro: a
#168 aponta para cá, e os resultados vão nos comentários dela, passo a passo, com ✅ ou ❌.

Cada passo diz o que fazer e o que tem de acontecer. Quando der diferente, anote o passo e o que apareceu, e mande.
Nunca escreva token, senha ou dado de paciente na #168 nem aqui. Nos testes, use só dados inventados.

## O que mudou desde a revisão de 19/11/2026

- **A Fase 4 (DEC-233, DEC-249 e DEC-253), concluída em 04/12/2026:**
  - o n8n tem o endereço novo (`rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io`);
  - o banco é o `rxsync`, montado do zero só com o necessário;
  - o Chatwoot e a Evolution estão nos endereços automáticos, cada um com o Postgres dentro do próprio Compose (a Evolution no `rxsync-evolution-pg`, DEC-255); o `app.` e o `api.` saíram;
  - o Adminer saiu: as conferências de banco passam ao **terminal do Postgres** (logo abaixo).
- **O WhatsApp que cai** (#328 e `rxsync` #156, DEC-251 e DEC-252): o "Reconectar" mostra o código direto, no celular
  é o código de 8 letras e números, e a vigia religa sozinha a conexão travada. A parte Q é nova.
- **A clínica de teste é a `RX-TESTE`** (DEC-333 e DEC-337): a clínica de teste do roteiro e da cobrança, com o e-mail e o dono do painel `jean@rxsync.com.br`. A senha do painel, a chave sandbox do Asaas, o WhatsApp e a chave da API são feitos nela (itens 2, 4 e 5 da parte 0; passo 0.3 da parte M). A `RX-TESTE-INTERNA` antiga não entra mais no roteiro.
- **O Reservio** (#220, DEC-173) e as telas dele no padrão do painel (#223, DEC-248):
  - o que fazer no Reservio aparece em Hoje e no "Filtro" da Agenda, com "Já fiz" e "Desfazer";
  - a Nova consulta mostra só os horários livres do Reservio;
  - a página do Reservio salva cada campo ao sair dele;
  - o conectar tem 2 passos.

  A parte P foi reescrita.
- **A Nova consulta e a Remarcar do painel** voltaram a gravar: o 24 recusava o fim com milissegundos, que é como o painel o manda, e respondia "Confira o nome, o telefone e o horário" (corrigido no #325). Os passos A4, D4, M2 e P6 dependem disso.
- **O Asaas da RXSync segue no sandbox** (#66): o sistema trata o sandbox como se fosse a produção, e a troca é o
  último PR da fila, quando a conta de produção liberar o token. Até lá, nenhuma cobrança é de verdade; mesmo assim, a
  clínica descartável (item 3) não conecta o WhatsApp: sem ir ao ar, o teste não gera cobrança. Se conectar (parte O),
  faça a exclusão (parte E7) antes do fim do teste.
- **O formulário da AVX saiu do RXSync** (DEC-229): a parte L perdeu o passo 2.
- **Política v28 e Termos v10** (parte F).
- **A prospecção saiu** (DEC-224): o cartão de Métricas passa a se chamar "Custo de IA (assistente da Central)" (parte K).

## O terminal do Postgres (no lugar do Adminer)

No Dokploy: projeto rxsync, o serviço do modelo "n8n with Postgres", o contêiner `rxsync-pg`, **Terminal**. Entre com:

```
psql -U rxsync_n8n -d rxsync -v HISTFILE=/dev/null
```

Cada comando termina com `;`. Para sair, `\q`. Onde o roteiro diz "Terminal:", rode o comando ali. O `HISTFILE=/dev/null` não guarda os comandos no histórico do contêiner.

---

## 0. O que deixar pronto antes

| # | O que | Para quê | Como |
|---|---|---|---|
| 1 | **Dois e-mails que você abre no iPad** | O do dono da RX-TESTE (`jean@rxsync.com.br`) e um segundo para fazer o papel da secretária | O segundo não pode estar no cadastro de nenhuma clínica nem entrar no painel de outra (o e-mail é único no sistema) |
| 2 | **Senha do painel da RX-TESTE** (a clínica de teste) | Equipe, Baixar meus dados, o pedido de exclusão, os acessos, a importação (G) e o Projeto 1 (M e N) só funcionam entrando com e-mail, senha e código | rxsync.com.br/painel/, botão "Criar senha", com o e-mail do cadastro da RX-TESTE |
| 3 | **Uma clínica descartável em teste grátis** | Testar a exclusão de verdade (na interna é só "simulado"), o fim do contrato (parte J) e, se quiser, os lembretes e a pesquisa (parte O) | contratar.html, "Começar 7 dias grátis", com um e-mail seu e um CNPJ ou CPF que possa usar. Sem conectar o WhatsApp, o teste não vai ao ar e o Asaas (no sandbox) não cobra nada |
| 4 | **Chave sandbox do Asaas na RX-TESTE** (parte B) | Link por consulta e pagamento | Terminal: `SELECT cliente_id, ativo, ambiente, conta_nome, status, conectado_em FROM integracoes_pagamento WHERE cliente_id = 'RX-TESTE';`. Sem linha (o normal na clínica de teste nova): em Agenda › Ajustes da agenda › Receber dos pacientes, escolha "Asaas da clínica" em "Como a clínica recebe" e toque em "Conectar o Asaas", com uma chave `$aact_hmlg_` (do sandbox, nunca a de produção) |
| 5 | **WhatsApp conectado na RX-TESTE** (partes A, B, H, M, N e P) | O link pela conversa, os lembretes, a pausa, o Projeto 1 (workflow 23, conexão e go-live) e a assistente com o Reservio | Conecte na RX-TESTE. Sem isso, as partes A2, B2, H2, M, N e P3 a P5 ficam para depois. Quando conectar, A2, B2, M e N podem rodar no mesmo dia |
| 6 | **Conta de teste do Reservio** (nunca a de uma clínica) | A integração (DEC-173 e DEC-248) | Uma conta só para teste no Reservio (a API é do plano Pro), com 2 profissionais e 4 serviços. Para conectar, tenha o token e o ID do negócio. Sem ela, a parte P fica só nos testes automáticos |
| 7 | **O terminal do Postgres aberto** | Conferir no banco os passos marcados "Terminal" | Acima |
| 8 | **A Central, em Avisos, aberta** | Os avisos da equipe e de exclusão | — |
| 9 | **O preço da OpenAI e o assistente da Central** (parte K) | O cartão "Custo de IA (assistente da Central)" e o assistente | Confira na própria parte K: com o banco novo, o preço pode precisar ser preenchido de novo no cartão |

---

## A. Link de pagamento fixo (DEC-091 e DEC-099)

1. Painel da interna, Agenda › Ajustes da agenda › Receber dos pacientes, com "Meus links de pagamento" escolhido em "Como a clínica recebe": ligue "Mandar o link de pagamento depois de marcar", cole um link e uma frase curta.
   → Salva sem erro.
2. *(precisa do item 5)* No WhatsApp da interna, como paciente, marque uma consulta.
   → A resposta traz o dia, o horário, o link e a frase.
3. Na Agenda, toque na consulta e em "Marcar como paga"; depois, o filtro "Não pagas" da Agenda.
   → A consulta sai do filtro.
4. Agenda › "Nova consulta" com "Enviar link de pagamento ao paciente" marcado.
   → Chega no WhatsApp do paciente (ou aparece o aviso de que não deu).

## B. Asaas da clínica, sandbox (DEC-092)

1. Agenda › Ajustes da agenda › Receber dos pacientes: escolha "Asaas da clínica" em "Como a clínica recebe" e toque em "Conectar o Asaas"; cole a chave sandbox marcando os Termos.
   → Aparece a etiqueta "Conectado" e "Conta … (conta de testes)".
2. *(precisa do item 5)* Marque uma consulta com valor pelo WhatsApp.
   → O link é do Asaas sandbox, só dessa consulta.
3. No Asaas sandbox, pague a cobrança.
   → Em até 1 minuto, a consulta fica "PAGA (ASAAS)".
4. No Asaas sandbox, estorne.
   → A consulta volta a "não paga".
5. No mesmo lugar, volte para "Meus links de pagamento": pede para desconectar o Asaas (nível 2, só o dono).
   → Volta o link fixo (ou nenhum).

## C. Importação da agenda (DEC-093)

1. Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema: suba um CSV com 3 consultas futuras, 1 passada, 1 cancelada futura e 1 em conflito.
   → A prévia mostra o que entra, o que fica fora e quantos receberiam lembrete. Deixe os lembretes desligados.
2. Grave.
   → As consultas aparecem na agenda, fora de Resultados, e o relatório de conflitos baixa.
3. Em Agenda › Ajustes da agenda › Integração e planilhas › Importações da agenda, desfaça a importação.
   → As consultas somem.
4. e 5. Passaram para a parte P (o Reservio da DEC-173): o cancelamento feito no Reservio chega à RXSync pela leitura de 2 em 2 minutos.

## D. Equipe (DEC-115)

1. Como dono: Conta › Pessoas › Equipe: convide o segundo e-mail.
   → "Convite enviado… vale 7 dias", e a pessoa aparece como "Convite enviado".
2. No segundo e-mail chega "Convite para o painel da RXSync".
   → Em rxsync.com.br/painel/, botão "Criar senha", com esse e-mail: chega o código. Crie a senha marcando os Termos.
   → Entra no painel. A Central avisa em Avisos (assunto Painel): "uma pessoa da equipe … criou a senha".
3. Terminal: `SELECT token_autoedicao FROM cadastro WHERE cliente_id = 'RX-TESTE';` antes e depois do passo 2.
   → **Não muda** (só a primeira senha do dono troca a chave interna, `sql/100`).
4. Como a secretária: abra Agenda, Pacientes e Assistente.
   → Abrem e salvam normalmente.
5. Como a secretária, em Conta:
   → **Não aparecem** Plano e pagamento, Equipe, Baixar meus dados, Acessos recentes nem o Reconectar (em WhatsApp da clínica).
   → Em Contato e responsável técnico e em Assistente de gestão, os campos ficam travados, com o aviso "Só o dono da conta…".
6. Como a secretária, em Agenda › Ajustes da agenda › Receber dos pacientes, com "Asaas da clínica":
   → Só a situação aparece, sem "Conectar o Asaas" nem "Desconectar o Asaas".
7. Terminal: `SELECT quando, detalhe, usuario_id FROM painel_registro WHERE cliente_id = 'RX-TESTE' AND evento = 'acao' ORDER BY quando DESC LIMIT 10;`
   → As ações da secretária têm `"papel": "equipe"`; as suas, `"papel": "dono"`.
8. Como dono: Conta › Pessoas › Equipe: remova a secretária.
   → Na aba dela, o próximo toque leva para a tela de entrada.
9. Convide outro e-mail que já seja do cadastro de outra clínica (por exemplo, o da clínica descartável).
   → É recusado: "Este e-mail está no cadastro de outra clínica".

## E. Baixar meus dados e exclusão da conta (DEC-114)

1. Como dono: Conta › Dados e contrato › Baixar meus dados: Agenda, e depois Pacientes.
   → Baixam dois CSV que abrem no Numbers com os acentos certos.
2. Conta › Assinatura e WhatsApp › Plano e pagamento › "Cancelar e excluir a conta".
   → "Mandamos um link para …".
3. Abra o link do e-mail.
   → A página mostra o que vai acontecer e as datas, e **não confirma sozinha**.
   → Terminal: `SELECT pedido_em, visto_em, confirmado_em, resultado FROM conta_exclusoes WHERE cliente_id = 'RX-TESTE' ORDER BY id DESC LIMIT 1;` mostra `visto_em` preenchido e `confirmado_em` vazio.
4. Toque em "Confirmar o cancelamento".
   → Na interna: "Confirmação registrada (clínica interna: simulado…)". O status, o `ativo` e o `cancelar_em` não mudam.
5. Abra o mesmo link de novo.
   → "Este link já foi usado".
6. Peça mais 3 links seguidos.
   → O quarto pedido em 24 horas é recusado.
7. **Clínica descartável (item 3):**
   - Crie a senha, entre e peça a exclusão. Abra o link e confirme.
     → "Teste encerrado…".
   - Terminal: `SELECT status, ativo, trial_fim FROM cadastro WHERE cliente_id = '<a descartável>';`
     → `Teste encerrado`, `NAO` e a data de hoje.
   - A Central mostra o aviso em Avisos (assunto Clientes).
   - Antes dos 15 dias, faça a parte J com ela.
   - Daqui a 15 dias, os dados somem (workflow 25). A linha em `conta_exclusoes` fica.

## F. Site

1. https://rxsync.com.br numa aba anônima.
   → Confira pelo que está no ar: as Dúvidas, a conversa no topo, sem a barra fixa embaixo, o aviso de cookies e os cartões no mensal e no anual (DEC-174, DEC-198 e DEC-201 a DEC-204).
2. Pelo iPad, toque em "Começar 7 dias grátis" no Essencial e no Gestão.
   → O contratar.html mostra as mesmas listas dos cartões. O botão do chat abre o chat numa aba nova, na página inicial.
3. https://rxsync.com.br/privacidade.html
   → No topo, a Política v28 ("Versão 2026-12-v28").
4. https://rxsync.com.br/termos/2026-12-v10.html
   → O topo mostra a versão, as datas e "O que mudou". No contratar, a caixa diz "versão 2026-12-v10".

## G. Importação de pacientes no iPad (antes #87; roteiro do rxsync#38)

A importação de pacientes por planilha (item 211) está no ar desde o rxsync#38. É a primeira tela que recebe dados de pacientes em lote: um erro aqui cria dezenas de cadastros errados de uma vez. A #76 (texto errado no aviso da Observação) foi resolvida no rxsync#59; o passo 2 já mostra o texto certo.

**Onde:** painel (`rxsync.com.br/painel/`): **Pacientes › Organizar › Importar pacientes** e **Pacientes › Organizar › Importações** (não confundir com **Agenda › Ajustes da agenda › Integração e planilhas › Importações da agenda**, da DEC-093). Servidor: workflow 24 → `rx_paciente_painel` → `rx_paciente_importar` e `rx_importacao_desfazer` (`sql/026`); tabela `importacoes_pacientes`. Mapa: [painel.md · Pacientes](https://github.com/BlushingMoonlight/rxsync-sistema/blob/main/docs/mapa/painel.md#pacientes) e [jornada 7](https://github.com/BlushingMoonlight/rxsync-sistema/blob/main/docs/mapa/jornadas.md#7-pacientes-cadastro-e-importação).

- [ ] **1. Planilha de teste:** no Numbers, uma planilha com 3 pacientes de teste e as colunas Nome, Telefone, Data de nascimento, Observação e CPF. Exportar como CSV (⋯ › Exportar › CSV).
- [ ] **2. Importar:** entrar no painel de uma clínica **Gestão** (de preferência a RX-TESTE) com o e-mail e a senha (DEC-097); se a clínica de teste ainda não tem senha, usar o botão **Criar senha**. Depois, **Pacientes › Organizar › Importar pacientes** e escolher o arquivo.
  - Na etapa Colunas, **Observação começa em "Não importar"**, e CPF e Observação aparecem em "Ficam só no aparelho".
  - Escolher a coluna Observação: aparece o aviso amarelo.
  - Ver a prévia (com a contagem de observações), marcar a caixa e importar.
- [ ] **3. Conferir o resultado:** "Ver pacientes importados" mostra os 3 com "Importado da planilha", e a ficha diz "Ainda não conversou no WhatsApp…".
- [ ] **4. Desfazer:** em **Pacientes › Organizar › Importações**, tocar em **Desfazer**; os 3 somem da lista.
- [ ] **5. No terminal:** `SELECT * FROM importacoes_pacientes ORDER BY id DESC LIMIT 5;`. A importação aparece com `desfeita_em` preenchido.

**Pronta quando:** os 5 passos passaram no iPad, e o resultado foi anotado aqui (o que deu certo e o que estranhou). Se algo der errado: `rxsync` (tela) ou `rxsync-sistema` (servidor).

## H. Conectado e desconectado, sem botão (DEC-331, DEC-334)

1. Painel da RX-TESTE (como dono) › **Assistente**.
   → Diz "Conectado, a assistente está respondendo"; **não** há "Pausar a assistente" nem "Retomar a assistente".
2. *(precisa do item 5)* No WhatsApp da RX-TESTE, em Aparelhos conectados, desconecte o aparelho da RXSync. Espere 15 minutos.
   → O painel diz "Desconectado, a assistente parou"; uma mensagem de paciente **não** é respondida.
3. Conecte de novo pelo painel, sem tocar em mais nada.
   → Em até 5 minutos, volta "Conectado, a assistente está respondendo"; a próxima mensagem é respondida (a do tempo desconectado não, DEC-336).
4. Central › Clientes, a ficha da RX-TESTE, Ações, "Pausar a pedido da clínica".
   → O aviso diz que só a Central retoma; o painel mostra a pausa, sem botão. Desconectar e conectar de novo **não** liga.
5. Central, a mesma ficha, Ações, "Retomar o atendimento".
   → A assistente volta a responder.

## I. Acessos recentes (rxsync #76)

1. Painel da interna, como dono › **Conta › Pessoas › Acessos recentes**.
   → As entradas e as ações da parte D aparecem, com quem fez, **sem IP**.
2. Como a secretária, em Conta.
   → "Acessos recentes" **não** aparece.
3. Central › Clientes, a ficha da interna, aba **Histórico**, cartão "Acessos recentes" (era "Histórico do painel").
   → O mesmo registro, **com o IP**.

## J. Fim do contrato (rxsync #76; Central, rxsync #77)

1. Na clínica descartável (J-16), depois de encerrar o teste (parte E7), entre no painel.
   → Aparecem só os botões de baixar (agenda e pacientes) e "Sair".
2. Central › Clientes, a ficha da descartável, Ações, "Enviar os dados ao e-mail do cadastro" (é nível 2: "Confirmar").
   → O e-mail chega ao endereço do cadastro, com as conversas, a agenda e os pacientes (DEC-206).
3. Ficha › aba Histórico.
   → O cartão "Envios das conversas" mostra o envio.

## K. IA da Central e Métricas (#187; rxsync #77)

1. **Central › Ajustes da Central**.
   → O grupo "IA da Central" com "Assistente (IA da Central)"; "Métricas" com o nome certo.
2. Ligue **Métricas** (em Ajustes da Central) e abra **Central › Métricas** (no iPad em pé e no celular: Central › Mais › Métricas).
   → Os números e o cartão "Custo de IA (assistente da Central)" (a prospecção saiu, DEC-224). Se ele mostrar "sem o preço", preencha o preço da OpenAI no próprio cartão (DEC-211).
3. Ligue "Assistente (IA da Central)" (nível 2: "Confirmar").
   → O botão do assistente aparece no topo.
4. Pergunte: "Quantas clínicas estão no ar?".
   → Aparece "Pensando…", e a resposta diz de que tela veio. Anote se alguma resposta é **cortada perto de 1 minuto** no iPad (N-32; o J-63 da #167).
5. Peça: "estenda o teste da clínica de teste em 7 dias".
   → Aparece o cartão com Agora × Depois. Toque em **Descartar**. Peça de novo e toque em **Confirmar**: ele pede o nome (nível 3). A ficha muda e a Central avisa em Avisos.
6. Central › Clientes, a ficha de uma clínica, "Perguntar ao assistente".
   → O painel abre com o código e o nome já escritos.

## L. Faixa dos Termos

Os passos 1 (o Telegram), 2 (o formulário da AVX) e 4 (os links de demonstração) saíram: não há mais aviso no Telegram
(DEC-184), o formulário da AVX não passa mais pelo RXSync (DEC-229) e não há demonstração por link (DEC-214).

3. **Faixa dos Termos (#152; rxsync #64):** no painel de uma clínica de teste que ainda não aceitou a versão vigente, aparece a faixa "Os Termos de Uso mudaram". Toque **Aceitar** sem marcar: aparece o aviso. Marque, toque **Aceitar** e reabra o painel.
   → A faixa não volta. Terminal: `SELECT cliente_id, documento, versao, contexto, aceito_em FROM aceites_documentos ORDER BY id DESC LIMIT 5;` mostra a versão aceita com o contexto `painel_nova_versao`. (Se a interna já aceitou, use a descartável.)

---

## M e N. Projeto 1 (antes #147; bloqueadas pelo J-14)

O código do Projeto 1 fechou em 11/10/2026 sem o teste final (DEC-049). As Partes A e B do roteiro, escritas na #15, nunca foram feitas. O envio pela API, os avisos de eventos e o workflow 14 mandam mensagem a pacientes sem ninguém pedir na hora; o SAIR e o "não contatar" estão prometidos na Política.

**Depende de:** conectar um WhatsApp à RX-TESTE (item 5; J-14 na #167). Sem isso, a IA não responde, os workflows 14 e 28 não enviam e o "paciente" de teste não tem conversa.

**Onde:**
- **Parte M (= Parte A do Projeto 1):** workflow 26 (`/webhook/api`); workflow 28 (envio de mensagens); workflow 27 (avisos de eventos e o receptor de teste `/webhook/avisos-teste`); workflow 10 (reconhecer quem volta, pré-consulta, resumo, encaminhado, mensagem da equipe); workflow 24 e o painel (`rxsync.com.br/painel/`: Agenda, Agenda › Lista de espera, Assistente › O que ela faz).
- **Parte N (= Parte B do Projeto 1):** workflow 14 (retorno, convite para voltar, convite do Google) e workflow 10 (SAIR).
- **Decisões:** DEC-020, DEC-022 a DEC-028, DEC-032, DEC-033, DEC-043, DEC-049, DEC-097.
- **Roteiros originais:** #15 ([Parte A](https://github.com/BlushingMoonlight/rxsync-sistema/issues/15#issuecomment-6114527243), [Parte B](https://github.com/BlushingMoonlight/rxsync-sistema/issues/15#issuecomment-6114530633)).
- **Mapa:** [atendimento](https://github.com/BlushingMoonlight/rxsync-sistema/blob/main/docs/mapa/atendimento.md), [painel](https://github.com/BlushingMoonlight/rxsync-sistema/blob/main/docs/mapa/painel.md).

**O que mudou em relação ao roteiro da #15:**
- a entrada do painel agora é com e-mail, senha e código (DEC-097);
- na Parte N, os pacientes de teste precisam ter `conversou_em` preenchido (DEC-027): sem isso, nenhum aviso sai;
- a limpeza da Parte M usa a hora em que o teste começou, não uma data fixa.

**Antes de começar:**
- **Painel:** entre com o e-mail e a senha da clínica de teste e o código que chega no e-mail (DEC-097). Se ela ainda não tem senha, use o botão **Criar senha** com o e-mail do cadastro.
- **Em todos os comandos:** troque `99998888` pelos 8 últimos números do seu celular, que faz o papel do "paciente". Todo comando do terminal só mexe na `RX-TESTE`.
- **Médico de teste:** a RX-TESTE nasceu sem médicos. Para os passos 3 a 5, cadastre no painel um médico "Dr. Teste", com um tipo de consulta e horários de atendimento.
- **Anote a hora em que começou** (ex.: `2026-10-20 10:00-03`). Ela é usada na limpeza da Parte M.
- **Como responder:** passo a passo, com ✅ ou ❌. No ❌, mande o print da conversa ou o resultado do terminal.

### M. Projeto 1, Parte A (qualquer dia; o passo 1 até as 20h)
- [ ] **0.1 Como a clínica está hoje.** No terminal, rode e tire um print, que é usado no passo 9:
  ```sql
  SELECT plano, ativo, pausa_humano_horas, numeros_sem_ia, func_agendamento, func_briefing, func_fila, func_reconhecer, func_preconsulta, func_medicos
  FROM cadastro WHERE cliente_id = 'RX-TESTE';
  ```
  ✅ `plano` = Gestao e `ativo` = SIM.
- [ ] **0.2 Enterprise e receptor de teste:**
  ```sql
  UPDATE cadastro SET plano = 'Enterprise' WHERE cliente_id = 'RX-TESTE';
  SELECT rx_aviso_destino_definir('RX-TESTE', 'https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io/webhook/avisos-teste');
  ```
  ✅ "UPDATE 1" e um texto `whsec_...`. Não precisa guardar.
- [ ] **0.3 Chave da API:** a RX-TESTE nasceu sem chave, e a do seu atalho era da antiga. Crie uma e copie na hora para o atalho (ela aparece uma vez só): `SELECT rx_api_chave_criar('RX-TESTE', 'Teste Parte A');`. Confira: `SELECT prefixo, nome, criada_em, revogada_em FROM api_chaves WHERE cliente_id = 'RX-TESTE' ORDER BY id DESC;`
- [ ] **1. Envio pela API (antes das 20h).** No Atalhos, mande:
  - POST para `https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io/webhook/api`;
  - cabeçalho `Authorization: Bearer rx_...`;
  - JSON com `acao` = `mensagem_enviar` e `dados` = { `telefone`: seu celular com DDD, `texto`: `Teste da API: esta mensagem veio do sistema da clínica.`, `chave`: `parteA-1` }.

  Confira:
  1. ✅ A resposta é `{"ok": true, "envio_id": "msg_...", "status": "na_fila"}`.
  2. Rode de novo, igual. ✅ Volta o mesmo `envio_id`, com `"repetido": true`.
  3. Espere de 1 a 4 minutos. ✅ Chega exatamente o texto, sem rodapé.
  4. Mande `acao` = `mensagem_consultar`, `dados` = { `chave`: `parteA-1` }. ✅ `"status": "enviada"`, com `enviado_em`.
  5. Responda "ok" no WhatsApp. ✅ A assistente **não** responde: depois de uma mensagem da clínica, ela fica calada naquela conversa por 12 horas (DEC-272).
- [ ] **2. Avisos de eventos.** No painel, em Agenda: marque uma consulta para "Teste Aviso", telefone `11900000000`, num dia útil; depois mude o horário; depois cancele. Espere 2 minutos e rode:
  ```sql
  SELECT evento, origem, status, tentativas, ultimo_status, ultimo_erro, criado_em FROM avisos_saida WHERE cliente_id = 'RX-TESTE' ORDER BY id DESC LIMIT 10;
  SELECT evento, assinatura_ok, recebido_em FROM avisos_teste_recebidos WHERE recebido_em > now() - interval '2 hours' ORDER BY id DESC LIMIT 10;
  ```
  ✅ Na primeira consulta: `mensagem_enviada · api`, `agendou · painel`, `remarcou · painel` e `cancelou · painel`, todos `enviado` com 200. Na segunda: os mesmos 4, com `assinatura_ok` = true.
- [ ] **3. Reconhecer quem volta, pré-consulta e resumo.** Ligue os dois botões e veja as perguntas:
  ```sql
  UPDATE cadastro SET func_reconhecer = 'SIM', func_preconsulta = 'SIM' WHERE cliente_id = 'RX-TESTE';
  SELECT id, tipo_consulta_id, texto, obrigatoria FROM perguntas_preconsulta WHERE cliente_id = 'RX-TESTE' AND ativo;
  ```
  Se a lista vier vazia, crie no painel a pergunta "Qual o motivo da consulta?" (geral, obrigatória).

  Daqui em diante, use **outro celular** (o do passo 1 fica com a assistente calada por 12 horas, DEC-272):
  1. Mande "Oi, quero marcar uma consulta". ✅ Ela chama você pelo nome, não pede o telefone e faz as perguntas antes de confirmar.
  2. Marque um horário num dia útil.
  3. Peça "quero marcar também para a minha mãe". ✅ Ela pergunta qual telefone usar. Responda "deixa para depois".

  Confira no banco:
  ```sql
  SELECT a.id, a.nome_paciente, a.paciente_id, a.telefone_paciente, a.briefing,
         (SELECT count(*) FROM respostas_preconsulta r WHERE r.agendamento_id = a.id) AS respostas
  FROM agendamentos a WHERE a.cliente_id = 'RX-TESTE' AND a.criado_em > now() - interval '30 minutes' ORDER BY a.id DESC;
  ```
  ✅ Seu telefone, seu código P-, resumo preenchido, `respostas` ≥ 1, e `agendou · ia` no `avisos_saida`.
- [ ] **4. Botões das funções (Assistente › O que ela faz):**
  1. Desligue **Resumo do paciente** e peça outra consulta. ✅ O `briefing` fica vazio.
  2. Desligue **Lista de espera** (o nome do botão em O que ela faz) e peça a lista de espera. ✅ Ela diz que não tem lista de espera.
  3. Desligue **Agendamento pela assistente** e peça para marcar. ✅ Ela orienta a falar com a clínica, com resposta natural, sem citar erro nem "desligado".
  4. Religue os três.
  5. Peça para **remarcar** a consulta. ✅ É a mesma consulta que muda de horário (DEC-104), e aparece `remarcou · ia` no `avisos_saida`.
  6. Peça para cancelar. ✅ Ela cancela, e aparece `cancelou · ia`.
- [ ] **5. Lista de espera.** Peça "me coloca na lista de espera, de preferência com o Dr. Teste, de manhã". Depois finja a oferta da vaga:
  ```sql
  UPDATE fila_espera f SET status = 'oferecida', oferecida_em = now(), expira_em = NULL,
         vaga_inicio = date_trunc('day', now()) + interval '3 days 10 hours',
         vaga_fim    = date_trunc('day', now()) + interval '3 days 10 hours 30 minutes',
         vaga_medico_id = v.medico_id, vaga_tipo_id = v.id
  FROM (SELECT t.id, t.medico_id FROM tipos_consulta t JOIN medicos m ON m.id = t.medico_id
        WHERE t.cliente_id = 'RX-TESTE' AND t.ativo AND m.ativo ORDER BY t.id LIMIT 1) v
  WHERE f.cliente_id = 'RX-TESTE' AND f.status = 'aguardando' AND f.telefone LIKE '%99998888';
  ```
  ✅ Em Agenda › Lista de espera aparecem o médico preferido e, na vaga, o médico e o tipo.
- [ ] **6. Painel:** saia e entre de novo. ✅ **Não** chega "👀 Painel aberto" (DEC-043).
- [ ] **7. Encaminhado:** mande "quero falar com um atendente". ✅ O aviso de atendimento chega, e aparece `encaminhado · ia` no `avisos_saida`.
- [ ] **8. Mensagem da equipe (por 2 minutos).** Ponha seu celular como número da equipe:
  ```sql
  UPDATE cadastro SET numeros_sem_ia = CASE WHEN COALESCE(numeros_sem_ia, '') = '' THEN '<seu celular com DDD>' ELSE numeros_sem_ia || ',<seu celular com DDD>' END WHERE cliente_id = 'RX-TESTE';
  ```
  Mande "teste da equipe". ✅ Ela não responde, e aparece `mensagem_equipe · equipe · enviado`.

  Volte na hora: `UPDATE cadastro SET numeros_sem_ia = '<valor do print 0.1>' WHERE cliente_id = 'RX-TESTE';`
- [ ] **9. Voltar ao normal (obrigatório).** Primeiro desfaça as mudanças e veja as consultas criadas no teste:
  ```sql
  SELECT rx_aviso_destino_desligar('RX-TESTE');
  UPDATE cadastro SET plano = 'Gestao', func_preconsulta = '<print 0.1>', func_reconhecer = '<print 0.1>', pausa_humano_horas = '<print 0.1>' WHERE cliente_id = 'RX-TESTE';
  UPDATE fila_espera SET status = 'removida' WHERE cliente_id = 'RX-TESTE' AND status IN ('aguardando', 'oferecida') AND telefone LIKE '%99998888';
  SELECT rx_api_chave_revogar('<prefixo da chave do 0.3>');
  SELECT id, nome_paciente, inicio, status, criado_em FROM agendamentos WHERE cliente_id = 'RX-TESTE' AND criado_em >= '<hora do início do teste>' ORDER BY id;
  ```
  Se só aparecerem consultas do teste, apague-as e confira o cadastro:
  ```sql
  DELETE FROM respostas_preconsulta WHERE cliente_id = 'RX-TESTE' AND agendamento_id IN (SELECT id FROM agendamentos WHERE cliente_id = 'RX-TESTE' AND criado_em >= '<hora do início do teste>');
  DELETE FROM agendamentos WHERE cliente_id = 'RX-TESTE' AND criado_em >= '<hora do início do teste>';
  DELETE FROM pacientes WHERE cliente_id = 'RX-TESTE' AND nome = 'Teste Aviso';
  SELECT plano, pausa_humano_horas, numeros_sem_ia, func_agendamento, func_briefing, func_fila, func_reconhecer, func_preconsulta, rx_aviso_ligado('RX-TESTE') AS avisos_ligados FROM cadastro WHERE cliente_id = 'RX-TESTE';
  ```
  ✅ Gestao, `avisos_ligados` = false e o resto igual ao print 0.1.

### N. Projeto 1, Parte B (dia útil, das 9h às 18h; clínica no plano Gestao)
Como o workflow 14 funciona:
- roda a cada 10 minutos;
- manda no máximo 1 aviso por clínica em cada rodada, nesta ordem: Google, retorno, convite para voltar;
- só manda para quem já conversou com a clínica (DEC-027).

Conte uns 35 minutos.

- [ ] **0. Preparo.** Os pacientes de teste nascem com `conversou_em` preenchido; sem isso, nenhum aviso sai:
  ```sql
  INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome, conversou_em)
  SELECT rx_novo_paciente_id(), 'RX-TESTE', p.telefone, n, now() - interval '1 day'
  FROM (SELECT telefone FROM pacientes WHERE cliente_id = 'RX-TESTE' AND telefone LIKE '%99998888' LIMIT 1) p,
       unnest(ARRAY['Teste Retorno', 'Teste Google', 'Teste Sumiu']) n;
  INSERT INTO agendamentos (cliente_id, paciente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id, pesquisa_enviada_em)
  SELECT 'RX-TESTE', p.paciente_id, p.nome, p.telefone, 'Consulta de teste',
         now() - x.dias, now() - x.dias + interval '30 minutes', 'confirmado', 'manual',
         (SELECT conversa_id FROM agendamentos WHERE cliente_id = 'RX-TESTE' AND telefone_paciente LIKE '%99998888' AND conversa_id IS NOT NULL ORDER BY criado_em DESC LIMIT 1),
         x.pesquisa
  FROM pacientes p
  JOIN (VALUES ('Teste Retorno', interval '35 days',  NULL::timestamptz),
               ('Teste Google',  interval '3 days',   now() - interval '2 days 5 minutes'),
               ('Teste Sumiu',   interval '200 days', NULL::timestamptz)) x(nome, dias, pesquisa) ON x.nome = p.nome
  WHERE p.cliente_id = 'RX-TESTE' AND p.telefone LIKE '%99998888';
  ```
  ✅ "INSERT 0 3" duas vezes. Se der "INSERT 0 0": mande uma mensagem para o WhatsApp da clínica de teste e rode de novo.
- [ ] **1. Ligar os avisos.**
  - No painel, **Assistente › Como ela fala › Mensagens automáticas**, em "Retorno e convites": confira o aviso amarelo; ligue **Avisar retorno vencido** (prazo `30`) e **Convidar quem sumiu** (`180`); deixe o **Limite de avisos por dia** em 30.
  - No mesmo lugar, em "Pesquisa de satisfação e avaliação no Google": ligue a **Pesquisa de satisfação** e preencha o **Link de avaliação no Google**.
  - Não escreva para a clínica até o passo 3. Se escrever, o convite do Google fica `parado`.
- [ ] **2. Os 3 avisos.** Em até uns 35 minutos chegam os 3, cada um terminando com "…responda SAIR.". Confira:
  ```sql
  SELECT p.nome, e.tipo, e.status, e.motivo, e.enviado_em FROM relacionamento_envios e JOIN pacientes p ON p.paciente_id = e.paciente_id WHERE e.cliente_id = 'RX-TESTE' ORDER BY e.id DESC LIMIT 10;
  ```
  ✅ `google · enviado`, `retorno · enviado` e `reativacao · enviado`, com pelo menos 90 segundos entre eles.
- [ ] **3. Responder e SAIR.**
  1. Mande "quero marcar". ✅ Ela oferece horários.
  2. Mande "SAIR". ✅ Ela confirma em uma frase.
  3. Rode `SELECT nome, nao_contatar_em FROM pacientes WHERE cliente_id = 'RX-TESTE' AND telefone LIKE '%99998888';`. ✅ Todos com data.
  4. Prova: rode `DELETE FROM relacionamento_envios WHERE cliente_id = 'RX-TESTE' AND tipo = 'retorno';` e espere 20 minutos. ✅ Nenhum aviso novo.
- [ ] **4. Limpeza:**
  ```sql
  DELETE FROM relacionamento_envios WHERE cliente_id = 'RX-TESTE';
  DELETE FROM agendamentos WHERE cliente_id = 'RX-TESTE' AND nome_paciente LIKE 'Teste %';
  DELETE FROM pacientes WHERE cliente_id = 'RX-TESTE' AND nome LIKE 'Teste %';
  UPDATE pacientes SET nao_contatar_em = NULL WHERE cliente_id = 'RX-TESTE' AND telefone LIKE '%99998888';
  ```
  No painel (Assistente › Como ela fala › Mensagens automáticas), desligue os dois avisos (e a pesquisa, se quiser).

### Também conferir (sobra da #15)
- [ ] **Termos no celular:** abra os Termos (a versão atual) no iPhone. Antes, a página ficava larga.

As outras sobras (o print do `sql/023`, a grade do Dr. Teste e a limpeza da consulta de teste) eram da interna antiga, que não veio na Fase 4.

## O. Lembretes de consulta e pesquisa de satisfação (workflow 11; escrita em 27/10/2026)

**Por que não na interna:** o workflow 11 pula a RX-TESTE nos lembretes e na pesquisa (`interna = 'SIM'`, decisão do Jean de 11/10 e DEC-020); ela só recebe a oferta da lista de espera. **Não mude o `interna` da interna para testar:** os workflows 25 e 31 passariam a tratá-la como cliente (fim do teste, cobrança).

**Como testar sem mexer em cliente real:** use a **clínica descartável** (item 3 / J-16), em teste grátis **no plano Gestão** (a pesquisa é só do Gestão e do Enterprise), **antes** da parte E7 (a exclusão encerra o teste). Ela não é interna, então recebe lembretes e pesquisa como qualquer clínica. Para isso ela precisa de um WhatsApp conectado (go-live): use o mesmo número de teste do J-14, conectado nela durante este teste (um número só fica numa clínica por vez; depois, reconecte na interna). O "paciente" é o seu celular. Use só dados inventados.

**Como o 11 funciona (conferido no workflow):**
- roda a cada 10 minutos; só manda das 8h às 20h no fuso da clínica;
- **lembretes:** os horários escolhidos (padrão: véspera e 2 horas antes); manda só o mais recente que venceu, só se a consulta foi marcada antes desse horário e se faltam 30 minutos ou mais; não manda para quem já respondeu "confirmo";
- o lembrete de 24 horas (ou 48 e "manhã do dia") pede "*confirmo*"; os de 3, 2 e 1 hora só lembram;
- a consulta precisa ter conversa no WhatsApp; se foi marcada pela equipe, o 11 procura a conversa pelo telefone. Sem conversa, o lembrete não sai;
- **pesquisa:** X horas depois do **fim** da consulta (padrão 3), uma por consulta, no máximo uma a cada 30 dias por paciente, nunca para quem pediu SAIR, e espera se a conversa teve mensagem nas últimas 2 horas.

**Antes de começar:**
- No WhatsApp da descartável, mande "oi" do seu celular (cria a conversa). Anote a hora.
- Terminal: `SELECT cliente_id, plano, ativo, interna, status, func_lembretes, lembrete_horarios, pesquisa_ativa, pesquisa_horas FROM cadastro WHERE cliente_id = '<a descartável>';` ✅ `Gestao`, `SIM`, interna vazia, `Em teste`. Tire um print (é usado no passo 5).

- [ ] **1. Ligar.** Painel da descartável, **Assistente › Como ela fala › Mensagens automáticas**: ligue **Lembretes de consulta** e marque só **"1 hora antes"** e **"3 horas antes"** (para não esperar um dia). Ligue a **Pesquisa de satisfação** com **"Quando perguntar" = 1 hora depois**.
  ✅ Salva sem erro.
- [ ] **2. Lembrete que só lembra (3 horas antes).** Entre 8h e 16h, peça pelo WhatsApp uma consulta para daqui a umas 3h20 (ou, na Agenda, toque em "Nova consulta" com o seu telefone).
  ✅ Uns 20 minutos depois (até 10 minutos de folga), chega: "Olá, … Aqui é a assistente virtual de … Lembrete: sua consulta … é hoje, às …".
  ✅ Terminal: `SELECT id, inicio, lembretes_enviados, lembrete_tentativas, presenca_confirmada FROM agendamentos WHERE cliente_id = '<a descartável>' ORDER BY id DESC LIMIT 3;` mostra `lembretes_enviados` = `3` e `lembrete_tentativas` = 0.
  ✅ Duas horas depois chega o de 1 hora antes, e `lembretes_enviados` vira `3,1`.
- [ ] **3. Lembrete que pede confirmação.** Em Mensagens automáticas, marque também **"Na véspera (24 horas antes)"**. Marque uma consulta para amanhã, num horário entre 9h e 19h, e espere o dia virar até 24 horas antes.
  ✅ Chega "Passando para lembrar … Você consegue comparecer? Se sim, é só responder *confirmo*".
  ✅ Responda "confirmo". Na Agenda, a consulta aparece como **confirmada**, e `presenca_confirmada` fica preenchido. O lembrete de 3 e de 1 hora dessa consulta **não** chega.
- [ ] **4. Pesquisa.** Use a consulta do passo 2: 1 hora depois do fim dela (e antes das 20h), sem mandar mensagem nas 2 horas anteriores.
  ✅ Chega "… Queremos saber como foi o seu atendimento de hoje (…). De 0 a 10, que nota você dá?".
  ✅ Responda "9". A assistente agradece; com o **Link de avaliação no Google** preenchido, ela manda o link.
  ✅ Terminal: `SELECT id, pesquisa_enviada_em, pesquisa_nota, pesquisa_comentario FROM agendamentos WHERE cliente_id = '<a descartável>' ORDER BY id DESC LIMIT 3;` mostra a data e a nota.
  ✅ A consulta do passo 3 **não** recebe outra pesquisa (no máximo uma a cada 30 dias por paciente).
- [ ] **5. Desligar e limpar.** Volte Mensagens automáticas como no print. Apague as consultas de teste pela Agenda. Depois, siga para a parte E7 (exclusão da descartável) e reconecte o número na interna, se for o caso.

Se algo não chegar: anote o passo, a hora e o resultado do terminal. Os testes automáticos do 11 (`scripts/cenarios/11_*`) cobrem a consulta importada sem lembrete e as falhas de envio; este roteiro é o primeiro de ponta a ponta.

## P. Reservio com conta de teste (DEC-173, #220; telas da DEC-248, #223)

**Só com a conta de teste do Reservio (item 6), nunca a de uma clínica.** É o R-14, o último item da #220: depois dele,
a primeira clínica de verdade pode conectar.

**Preparo no Reservio (conta de teste):**
- 2 profissionais (ex.: "Dra. Teste A" e "Dr. Teste B");
- 4 serviços, com durações que não caem de 30 em 30:
  - "Consulta online" (30 min);
  - "Primeira consulta presencial" (40 min);
  - "Retorno" (45 min);
  - "Convênio Teste" (55 min);
- cada serviço com os dois profissionais e horários abertos nos próximos dias;
- o token da API, pedido ao suporte do Reservio, e o ID do negócio anotado.

- [ ] **1. Conectar, passo 1.** Painel da interna, Agenda › Ajustes da agenda › Integração e planilhas › Reservio.
  1. Cole o token e o ID do negócio.
  2. Marque "Esta conta do Reservio é só de teste".
  3. Toque em **Conectar**.
  → Abre o passo 2, "Quais serviços a assistente oferece?", com os 4 serviços e a duração de cada um.
  → Terminal: `SELECT business_id, status, teste_confirmado_em IS NOT NULL AS teste, leitura_completa FROM integracoes_agenda WHERE cliente_id = 'RX-TESTE';` ✅ `teste` = true.
- [ ] **2. Conectar, passo 2, e a página do Reservio.**
  1. Marque os 4 serviços e toque em **Concluir**.
     → "Reservio conectado." e a página do Reservio, sem "Salvar" e sem cartões.
  2. Com 4 serviços marcados, o "quando usar" de cada um fica recolhido. Para cada serviço, toque em **Quando usar e convênio** e escreva o "Quando usar":
     - "consulta online, particular";
     - "primeira vez, presencial";
     - "retorno presencial de quem já consultou";
     - "pacientes Convênio Teste".

     No último, ligue **De convênio**.
  → Cada campo salva ao sair dele: aparece "Salvo." (DEC-248). Saia da página e volte: está tudo lá.
  → Em até 2 minutos, "Última sincronização" muda, e as reservas que já existem no Reservio aparecem na Agenda da interna.
  → No ⋯ do alto da página: **Sincronizar agora** (aparece "Sincronizado.") e **Como funciona**.
- [ ] **3. A assistente escolhe o serviço** *(precisa do item 5)*. Como paciente, no WhatsApp da interna, peça, uma conversa por vez:
  1. "Quero uma consulta online". ✅ Ela confirma "Consulta online" sem perguntar mais, oferece o primeiro horário livre e diz com quem é.
  2. "Quero marcar uma consulta" (sem detalhe). ✅ Ela pergunta uma coisa por vez (online ou presencial; primeira vez ou retorno) e nunca cita o serviço de convênio.
  3. "Sou do Convênio Teste, quero marcar". ✅ Ela oferece o "Convênio Teste" (55 min).
  4. "Quero com o Dr. Teste B". ✅ Só horários do Dr. Teste B.

  → Em cada um, antes de confirmar, ela diz o serviço, o dia, a hora e com quem. Confirme um deles.
  → ✅ No Reservio, a reserva aparece **na hora**, com:
     - o serviço certo;
     - o profissional;
     - a duração do serviço;
     - você como cliente (nome e telefone).

     Na Agenda da interna, a consulta tem o mesmo início e o mesmo fim.
- [ ] **4. Horário tomado no meio.** Peça um horário pela assistente e, antes de dizer "sim", ocupe esse horário direto no Reservio. Depois diga "sim".
  ✅ Ela não confirma e oferece outro horário. Nada novo aparece no Reservio.
- [ ] **5. Remarcar e cancelar pela assistente; o que fazer no Reservio.** Peça para remarcar a consulta do passo 3.
  - ✅ A reserva nova aparece no Reservio na hora.
  - ✅ O WhatsApp de avisos da interna recebe o aviso da reserva antiga, que manda olhar Hoje, em "Precisa de você". Se a RX-TESTE ainda não tem esse número, o aviso vai à Central, em Avisos, sem dado do paciente.
  - ✅ No painel, **Hoje** mostra, em "Precisa de você", "1 para fazer no Reservio". O toque abre a Agenda no "Filtro" **Para fazer no Reservio**, com "Cancele a reserva antiga (remarcada)", feito pelo paciente.
  - Toque em **Já fiz**. ✅ A tarefa sai da lista e aparece "Feito." com **Desfazer**.
  - Toque em **Desfazer** (em poucos segundos). ✅ A tarefa volta.
  - Agora cancele a reserva antiga no Reservio, sem tocar em "Já fiz". ✅ Em até 2 minutos ela sai da lista sozinha.

  Depois peça para cancelar a consulta. ✅ Aparece "Cancele: (seu nome)", feito pelo paciente.
- [ ] **6. Equipe no painel.**
  - **Nova consulta.** Na Agenda, toque em "Nova consulta".
    - ✅ Não há hora à mão nem "Permitir encaixe".
    - Escolha o "Serviço (do Reservio)" e o dia. ✅ Os horários livres aparecem sozinhos, com o profissional.
    - Toque num deles. ✅ O botão vira "Salvar" com a hora.
    - Salve. ✅ "Lançada também no Reservio…" e a reserva no Reservio na hora.
    - Tente salvar sem escolher o serviço. ✅ "Escolha o serviço do Reservio." e nada é gravado.
  - **Remarcar pela folha.** Toque na consulta marcada com o serviço do Reservio e em "Remarcar".
    - ✅ A folha abre com "Marcada para:" (o dia, a hora e o serviço), os 7 dias a partir de hoje e, no dia tocado, os horários livres que vêm do Reservio.
    - Toque noutro dia. ✅ Os livres mudam para aquele dia; num dia sem vaga, "Nenhum horário livre neste dia. Escolha outro dia."
    - Toque num horário livre. ✅ A janela "Remarcar a consulta de …?" mostra o "De" e o "Para" e diz "Livre no Reservio", que a reserva antiga entra em "Para fazer no Reservio" e que depois não há "Desfazer".
    - Toque em "Remarcar". ✅ "Remarcada para …", a reserva nova no Reservio na hora e a tarefa da reserva antiga, **feito pela equipe**; a mensagem rápida vem sem "Desfazer".
  - **Remarcar à mão.** Abra a consulta de novo e vá em Remarcar › "Outro dia ou hora à mão".
    - ✅ Abre o formulário da consulta, com "Manter" o horário escolhido.
    - Corrija só o telefone e salve. ✅ "Salvo.", sem nada novo no Reservio.
    - Se a interna tiver médicos (o "Dr. Teste" da parte M), volte a Remarcar › "Outro dia ou hora à mão" e troque o médico ou o tipo. ✅ O "Manter" sai, e o formulário pede um dos horários livres.
  - **Arrastar na Agenda** (no computador ou no iPad, na grade do dia). Arraste a consulta com o serviço do Reservio para um horário livre.
    - ✅ Nada é gravado ao soltar: abre a mesma janela, com "Livre no Reservio" e o aviso de que não há "Desfazer".
    - Toque em "Voltar ao horário antigo". ✅ A consulta continua onde estava.
    - Arraste de novo e toque em "Remarcar". ✅ Como na folha: a reserva nova no Reservio, a tarefa da antiga e a mensagem rápida sem "Desfazer".
    - Arraste para um horário ocupado no Reservio. ✅ "Esse horário não está livre no Reservio", com até 3 horários livres perto dele e "Deixar como estava"; nada é gravado.
  - **Horário que foi ocupado.** Abra "Nova consulta", escolha um horário livre e, antes de salvar, ocupe esse horário direto no Reservio. Salve.
    ✅ "O Reservio não tem … livre", com outros horários, e a consulta não é criada.
  - **Cancelar consulta.** ✅ "Cancele também no Reservio" e a tarefa com **a equipe** (nunca "o paciente cancelou pelo WhatsApp").
  - **Bloquear horário**, no ⋯ da Agenda. ✅ A tarefa "Bloqueie" aparece, e a assistente não oferece mais esse horário.
- [ ] **7. Marcado direto no Reservio.** Crie, remarque e cancele uma reserva direto no Reservio.
  ✅ Em até 2 minutos, cada mudança aparece na Agenda da interna. Uma consulta do Dr. Teste B não tira o mesmo horário da Dra. Teste A: peça esse horário pela assistente, com a Dra. Teste A.
- [ ] **8. Token recusado.** No Reservio, revogue o token, ou peça ao suporte um token novo (o que invalida o antigo).
  - ✅ Em até 2 minutos, a página do Reservio mostra a faixa "O Reservio recusou o token." com **Conectar de novo**.
  - ✅ A página mantém a linha do que fazer no Reservio e "Desconectar do Reservio".
  - ✅ A Central avisa uma vez, em Avisos.
  - ✅ A assistente, pedida para marcar, passa para a equipe.
  - ✅ A Nova consulta volta à folha de sempre, com a hora à mão.
  - Terminal: `SELECT status FROM integracoes_agenda WHERE cliente_id = 'RX-TESTE';` ✅ `token_recusado`.
  - Toque em **Conectar de novo** e use o token novo. ✅ O passo 2 abre com os serviços que estavam marcados, e **Concluir** volta tudo. O "quando usar" fica; o profissional volta a "Todos".
- [ ] **9. O mesmo negócio em duas clínicas.** Na clínica descartável (item 3), tente conectar o **mesmo** token.
  ✅ "Este negócio do Reservio já está ligado a outra clínica da RXSync", e nada é gravado.
- [ ] **10. Desconectar.** Na interna, no fim da página do Reservio, **Desconectar do Reservio**, e confirme.
  - ✅ As consultas que vieram do Reservio somem da Agenda.
  - ✅ "Para fazer no Reservio" some de Hoje e do "Filtro".
  - ✅ Terminal: `SELECT ativo, token_cripto IS NULL AS sem_token FROM integracoes_agenda WHERE cliente_id = 'RX-TESTE';` mostra `ativo` = false e `sem_token` = true.

**O que este roteiro ainda confirma (perguntas da #220):**
- se a reserva aceita o profissional escolhido (passo 3, item 4);
- se o Reservio aceita ler as reservas pela data de atualização (passo 7);
- se aparece algum limite de chamadas. Anote se surgir "429" no `ultimo_erro`.

---

## Q. O WhatsApp que cai (DEC-251 e DEC-252; #328 e `rxsync` #156)

Com a `RX-TESTE` conectada (item 5 da parte 0) e o celular dela na mão. O código só aparece com o WhatsApp
desconectado: por isso, cada passo começa desconectando.

1. **A queda e o alerta.** No WhatsApp da interna, em Aparelhos conectados, desconecte o aparelho da RXSync.
   → Em até 10 minutos, chega o alerta "📵 WhatsApp DESCONECTADO" em Central › Avisos, com a linha "Última desconexão guardada pela Evolution: …" quando a Evolution guardou o motivo.
   → No painel do dono, aparece a faixa "WhatsApp desconectado", com "Reconectar".
2. **O código de números, pela faixa.** No celular da interna, abra o painel (recarregue a página, se já estava aberta) e toque em "Reconectar" na faixa.
   → Aparece direto um código de 8 letras e números (`XXXX-XXXX`), com o final do número.
3. No WhatsApp da interna: Aparelhos conectados › Conectar um aparelho › "Conectar com número de telefone", e digite o código.
   → Em até 1 minuto, o painel mostra "WhatsApp conectado". Se o WhatsApp recusar, digite o código novo que o painel mostra.
   → Em até 10 minutos, chega o "✅ WhatsApp reconectado" em Central › Avisos, e a faixa some.
4. **O código que vence.** Desconecte de novo (como no passo 1). No celular, vá em Conta › Assinatura e WhatsApp › WhatsApp da clínica, toque em "Reconectar ou trocar o número" e depois em "Mostrar o código QR". Não leia; espere uns 3 minutos.
   → O painel diz "O código venceu sem ser lido".
5. **O QR no iPad.** No iPad, abra o painel da interna, vá em Conta › Assinatura e WhatsApp › WhatsApp da clínica e toque em "Reconectar ou trocar o número".
   → Aparece o QR (no iPad, não o código de números). Leia com o WhatsApp da interna, em Aparelhos conectados › Conectar um aparelho.
   → O painel mostra "WhatsApp conectado".
6. De outro número, mande "oi" ao WhatsApp da interna.
   → Em até 1 minuto, a assistente responde.

## Depois do roteiro

- Compare o Google Analytics de 4 semanas antes e depois da página nova (cliques em "Começar 7 dias grátis", mini teste iniciado e cadastros).

## Pronto quando

Todas as partes (A a Q) rodadas, e o que der diferente anotado na #168 (o passo e o que apareceu); nas partes M e N, cada ❌ vira Issue. Se o teste achar algo: `rxsync-sistema` (workflows e SQL) ou `rxsync` (painel).
