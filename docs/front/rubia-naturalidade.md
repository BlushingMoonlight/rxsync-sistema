# A naturalidade da assistente das clínicas

**O que é:** a pesquisa (ADR 0004 do documento Padrões da operação) e as regras que saíram dela para a assistente que conversa com
os pacientes pelo WhatsApp (o workflow 10), aplicadas pela [DEC-282](../decisoes.md#dec-282) e corrigidas pela
[DEC-307](../decisoes.md#dec-307) (o caso de uma clínica, seção 7). **Para quem:** o Jean, que pediu as
mudanças em 05/12/2026, e quem mexer no prompt ou no envio do 10 depois.

**Estado:** saiu com a DEC-282 (o prompt do "Agente IA", os nós "Preparar a resposta", "Pedir outra resposta" e
"Juntar os balões", os recados dos arquivos e o "Recebi, obrigada!"); a DEC-307 saiu depois (a conversa nova calculada
no "Montar", a apresentação pronta, o cumprimento sem "Entendi", a frase repetida e o detalhe novo no mesmo pedido da
equipe, `sql/146`) e, em 09/12/2026, a sequência lógica (seção 8). O mapa está em
[`atendimento.md`](../mapa/atendimento.md) e o catálogo em [`funcionalidades.md`](../mapa/funcionalidades.md) (4.02a,
4.04 e 4.20).

**Desde a [DEC-602](../decisoes.md#dec-602) (01/01/2027):** a apresentação diz "o atendimento automático da [clínica]"; onde este
documento fala em "assistente virtual", é o texto de antes.

## 1. O pedido (Jean, 05/12/2026)

1. **Arquivos:** ela nunca diz que não consegue abrir um arquivo, um PDF, uma foto ou um áudio. Recebe como a
   recepcionista que recebe um papel ("Recebi, obrigada!"), segue a conversa e deixa o arquivo para a equipe.
2. **Naturalidade:** ela estava fria e repetitiva; num print, a mesma pergunta ("presencial ou telemedicina?") 3 vezes.
3. **Apresentação:** continua dizendo que é a assistente virtual, mas uma vez só, curto e natural, na primeira resposta,
   sem "automatizado"; se perguntarem se é robô, nunca nega.

## 2. O fluxo (sem visual)

```mermaid
flowchart TB
  M([Mensagem nova do paciente]) --> C[Montar: a conversa de agora<br/>1º contato ou 12 h sem mensagem]
  C --> A{Só um arquivo,<br/>sem texto?}
  A -->|sim, conversa já começada| R[Recebi, obrigada!<br/>+ Precisa de você]
  A -->|sim, conversa nova| IA
  A -->|não| IA[IA escreve a resposta]
  IA -->|passa para a equipe| E{Pedido já<br/>com a equipe?}
  E -->|sim| J[Junta o detalhe<br/>ao mesmo pedido,<br/>sem outro aviso]
  E -->|não| AV[Aviso à equipe<br/>+ Precisa de você]
  IA --> P{Preparar a resposta}
  P -->|repetiu a pergunta ou a frase,<br/>sem ferramenta, 1ª vez| IA
  P -->|ok| B[Apresentação na 1ª resposta<br/>da conversa; até 3 balões,<br/>2 s entre eles]
```

- **Quem:** o paciente (ou quem quer ser), no WhatsApp da clínica.
- **Quantas mensagens:** a resposta é uma só, dividida em até 3 balões curtos; nenhuma mensagem sai sem a pessoa ter
  escrito (DEC-272).
- **O que ela lê:** o cadastro (a saudação, o tom, o nome da clínica), a conversa até agora, a última pergunta feita,
  a última resposta e, desde a DEC-307, se a conversa é nova e se já há um pedido com a equipe (calculados no "Montar").
- **O que muda para a clínica:** nada no painel; o arquivo continua abrindo o "Precisa de você" em Hoje; desde a
  DEC-307, o detalhe que a pessoa manda depois entra no mesmo item ("... Também: ..."), sem outro aviso no WhatsApp de
  avisos.

## 3. A pesquisa (com fontes e datas)

| # | Fonte | Data | O que diz | O que tiramos |
|---|---|---|---|---|
| F1 | Microsoft Style Guide, "Writing for bots" (learn.microsoft.com/style-guide/chatbots-virtual-agents/writing-bots) | atualizado em 15/10/2026 | O usuário precisa saber que não fala com uma pessoa, e a apresentação pode ser curta ("research shows that customers are usually aware"); textos longos fazem a pessoa largar a conversa; o tom acompanha o assunto (sério: breve e com empatia) | Apresentação uma vez, curta; mensagens curtas; o tom do cadastro, mais sóbrio em urgência e cancelamento |
| F2 | NiCE, "Chatbot conversation design" (nice.com/ai-chatbot-business/chatbot-conversation-design) | consultado em 06/12/2026 (página de 2026) | "Uma pergunta por vez, o contexto lembrado"; nunca perguntar de novo o que já se sabe; quando não entendeu, "esclarecer uma vez, de outro jeito", com as opções, e não repetir a mesma pergunta; na terceira falha, passar a uma pessoa | Uma pergunta por resposta; nunca repetir pergunta feita ou respondida; quando não entender, dizer o que entendeu e perguntar de outro jeito, com as opções |
| F3 | Ellis et al., "Patient Perceptions of Chatbot Supervision in Health Care Settings", JAMA Network Open 7(4):e248833 | 30/04/2024 | 617 pacientes de um sistema de saúde que conversaram com um chatbot chamado de "assistente virtual": 33,9% não perceberam que era um programa sem supervisão; 11,5% dos que souberam depois se sentiram enganados | A apresentação como assistente virtual fica (a transparência protege a confiança), e ela nunca nega ser IA quando perguntam |
| F4 | Wati, "Atendimento humanizado no WhatsApp: como aplicar na prática" (wati.io/pt-br/blog/atendimento-humanizado-no-whatsapp) | consultado em 06/12/2026 | Linguagem de conversa, não de aviso formal; reconhecer o problema antes do próximo passo; a pessoa não deve repetir o que já disse (usar o histórico); variar o reconhecimento e manter a informação igual | Reagir ao que a pessoa disse antes de responder; usar a conversa e a última pergunta; variar as frases |
| F5 | Penn State, "Interactivity improves transparency, deepens trust" (psu.edu) | consultado em 06/12/2026 | O aviso em texto pronto, quase jurídico, inspira pouca confiança; o diálogo que responde à pessoa parece mais transparente | Nada de "este é um atendimento automatizado"; a apresentação natural, na conversa |
| F6 | O que já funciona na Maria Luísa (`marialuisa-sistema`: `manuais/secretaria.md`, DEC-127 e DEC-262; `manuais/papeis/maria.md`; `sql/085`, DEC-271) | 2026 | Frases curtas, uma ideia por mensagem, separadas por linha em branco e mandadas uma depois da outra (nunca mais de três); reagir primeiro; o nome da pessoa uma vez; sem "Claro!", "Fico à disposição"; uma pergunta por mensagem e não perguntar de novo; o servidor confere a pergunta repetida | As mesmas regras, no registro de uma recepção de clínica (sem gíria, sem "kkk", com o tom do cadastro) |

Os limites da RXSync continuam: a linguagem do CFM (Resolução CFM 2.336/2023 e o método de produto, regra 22: nada de
"melhor", "garante", "100%" nem promessa de resultado), a barreira clínica do prompt (sem diagnóstico, prescrição nem
orientação de tratamento; T-01) e a urgência, que segue o texto exato da clínica.

## 4. As regras que saíram da pesquisa

1. **Apresentação na primeira resposta de cada conversa** (F1, F3, F5; DEC-307): a conversa começa no primeiro contato
   ou na primeira mensagem depois de 12 horas sem mensagem (calculado no "Montar", não pela IA). Antes de tudo, a frase
   pronta, com o nome da saudação do cadastro e o nome da clínica (numa clínica inventada: "Oi, aqui é a Rúbia,
   assistente virtual do Consultório da Dra. Ana Teste."; sem nome, "Oi, aqui é a assistente virtual da ..."), com o
   "Oi" trocado pelo bom dia da pessoa, e o tom da clínica. O nome só vale quando vem seguido de vírgula, ponto ou
   "assistente" e não é lugar, cargo, título nem palavra do nome da clínica ("Aqui é a Clínica Sorriso", "Sou a
   Secretária Virtual" e "Aqui é a Odonto" na clínica "Odonto ..." ficam sem nome). Na urgência, nada disso: só o texto de urgência da clínica. Sem "automatizado", "robô" nem "sistema". Na
   mesma conversa, nunca mais. Se perguntarem se é robô ou pessoa, diz com naturalidade que é a assistente virtual da clínica e segue.
2. **Curto e em balões** (F1, F6): de 1 a 3 mensagens curtas, uma ideia cada, separadas por linha em branco; o 10 manda
   uma de cada vez, com 2 segundos entre elas. Nunca uma palavra solta por balão, nunca um textão.
3. **Mostrar que entendeu pelo assunto** (F4, F6; DEC-307): com as palavras da pessoa ("Entendi, é sobre o atestado
   para a academia."), nunca com uma confirmação vazia sozinha ("Entendi.", "Certo.", "Ok."). A um cumprimento, cumprimenta
   de volta e pergunta como pode ajudar. Nunca a mesma frase duas vezes na conversa, menos quando a pessoa pede para repetir;
   e a frase repetida nunca vira silêncio.
4. **Sequência lógica** (F2, F4; DEC-307, pedido do Jean de 09/12/2026): responde ao que a pessoa perguntou ou pediu,
   na ordem em que ela escreveu, um assunto depois do outro, sem pular nenhum e sem repetir o que já respondeu; a que
   ela não souber, diz isso no lugar dela e segue. A apresentação vem uma vez só, no começo da primeira resposta.
5. **Uma pergunta só, no fim, e nunca repetida** (F2, F6): nem a que acabou de ser feita, nem a que a pessoa já
   respondeu. Se a resposta não deu para entender, diz o que entendeu e pergunta de outro jeito, com as opções.
6. **Sem frases de robô** (F6): sem "Claro!", "Com certeza!", "Ótima pergunta", "Fico à disposição", sem lista com
   marcadores nem negrito. O nome da pessoa no máximo uma vez.
7. **Emoji só se o tom da clínica usar**, no máximo um, e nunca em urgência, cancelamento ou assunto delicado.
8. **Arquivo como papel na recepção** (pedido 1): "Recebi, obrigada!", e a conversa segue; o arquivo fica com a equipe
   ("Precisa de você", DEC-272). Nunca "não consigo abrir, ler, ver ou ouvir".
9. **Sem promessa** (CFM): o que a clínica pode fazer, nunca o resultado.

## 5. O que o código confere (não só o prompt)

O "Preparar a resposta" do 10 confere a resposta antes de sair:

- **urgência primeiro:** se a IA acionou a equipe por urgência, ou a resposta é o texto de urgência da clínica ou fala
  em 192, SAMU, pronto-socorro ou emergência, nada é mexido;
- sai só a oração que diz que ela não consegue abrir, ler, ver ou ouvir um arquivo, nunca a que traz a barreira clínica
  ou a urgência ("Não consigo ver a foto da lesão, mas quem avalia é a médica" fica "Quem avalia é a médica"); se só
  sobrava ela, vira "Recebi, obrigada!";
- a saudação repetida no começo ("Oi! Aqui é a ..., assistente virtual ...") sai depois da primeira resposta; a frase
  que responde se ela é pessoa, robô ou IA nunca sai, nem quando a pessoa perguntou ("Você é uma pessoa?", "quem tá
  falando?", "é atendente mesmo?");
- o "automatizado" sai só do que a IA escreveu: o da saudação da clínica fica (DEC-157);
- o "Claro!" do começo e o "Fico à disposição" saem;
- a pergunta que repete uma das últimas 4 mensagens que saíram para a pessoa (a mesma frase, ou 70% das palavras em
  comum) faz o 10 pedir outra resposta à IA, uma vez, com um aviso no prompt, só quando a IA não usou ferramenta
  (pedir de novo nunca repete uma marcação); senão, a pergunta repetida sai, e, se ela era a resposta inteira, nada sai
  (com ferramenta usada, sai "Certo!");
- a resposta vira até 3 balões, mandados um de cada vez e em ordem (um laço que espera 2 segundos depois de cada envio).

Desde a DEC-307, também:

- **a conversa nova** vem do "Montar" (a hora das mensagens do Chatwoot), e a primeira resposta dela diz quem ela é: se
  a IA não disse ("assistente" ou o nome da saudação nos dois primeiros balões), a apresentação pronta entra no primeiro
  balão, com um cumprimento só (o "Bom dia, Maria!" da IA fica no lugar do "Oi"); na urgência, não (e o prompt da
  primeira resposta diz isso);
- **o cumprimento** (a pessoa só cumprimentou: depois do cumprimento, no máximo um título e até dois nomes com
  maiúscula; "Bom dia dra receita" é cumprimento com pedido): sai o "Entendi."/"Certo."/"Ok."; ela cumprimenta de volta
  e, sem mais nada, pergunta como pode ajudar;
- **a frase repetida:** a frase de 4 palavras ou mais, ou o balão, igual (normalizado) a uma das últimas 4 mensagens que
  saíram nesta conversa conta como a pergunta repetida (pede outra resposta uma vez, sem ferramenta; senão, sai), menos
  quando a pessoa pede explicitamente para repetir ("pode repetir", "repete", "de novo", "outra vez"; a pergunta
  sozinha e o "se repete" de uma frase não contam); o que sobrar vazio vira uma frase curta que ainda não saiu nesta
  conversa, cada uma no máximo uma vez ("Anotei isso também. Já está com a equipe, que te responde por aqui." e mais
  quatro, com a equipe; "Isso que te passei vale, sim." e mais duas, sem equipe e sem ferramenta; "Certo!", "Combinado.",
  "Feito.", com outra ferramenta); gastas as da equipe, a reserva só se a pessoa perguntou, e sem pergunta nada sai;
  nunca a mesma frase; o que saiu em outra conversa não conta;
- **o pedido com a equipe:** o webhook da `acionar_equipe` junta o detalhe novo ao chamado aberto em que a equipe já foi
  avisada e que foi avisado ou atualizado nas últimas 12 horas (`rx_chamado_juntar`, `sql/146`), sem outro aviso,
  nota, notificação nem item, e responde `ja_com_a_equipe`. **A urgência sempre avisa**, mesmo num chamado que já era
  urgente;
- **a sequência lógica** (09/12/2026): a apresentação sai uma vez só, no primeiro balão da primeira resposta da conversa
  (a que a IA pôs no meio ou no fim sobe para o primeiro balão, sozinha ou com o cumprimento que abria a resposta; a
  segunda sai; com 3 balões, ela entra na frente do primeiro, para não passar de 3; depois da primeira resposta, sai
  de qualquer lugar, menos a que responde se ela é pessoa ou robô, quem fala, ou o nome dela); e a pergunta que fecha um
  balão, com uma resposta num balão depois dela, vai para o fim do último balão, numa linha só dela. Não mudam a
  pergunta no meio do próprio balão ("Quer saber o valor? A consulta é R$ 200." é um bloco só) nem a que o balão
  seguinte completa ("Você já é paciente?" e "Se sim, ...", "Caso", "Então", "Aí", ou um link). O código só olha a
  forma, não o sentido: responder a tudo, na ordem e sem pular, fica no prompt e no ensaio (seção 8).

Os cenários `10_naturalidade_*` (em `scripts/cenarios/`, só dados inventados) provam: o arquivo recebido sem
incapacidade, o arquivo no primeiro contato indo para a IA, a apresentação na primeira resposta, a segunda resposta sem
apresentação (no prompt e no código), a pergunta repetida que pede outra resposta, a que sai na segunda vez, o "Montar"
com a última pergunta e, depois da revisão independente, a urgência e a barreira clínica intactas, a resposta a "você é
uma pessoa?" (5 jeitos de perguntar), a resposta com ferramenta que nunca fica vazia e o "automatizado" da clínica que
fica. Os cenários `10_rubia_*` (DEC-307) provam o diálogo da seção 7, com frases inventadas, e os
`10_rubia_sequencia_*` e o `10_rubia_prompt_sequencia_logica`, a sequência lógica (seção 8).

Desde a DEC-321, a resposta vem do Claude (a OpenAI fica de reserva), pelo 08; as regras e as conferências acima são
as mesmas para os dois. O `scripts/ia_comparar.mjs` compara os modelos nessas mesmas conversas, pela régua desta página
(naturalidade, regras e sequência) e pelo custo de cada conversa, na Action "Ensaio dos modelos da IA", com o critério de
aprovação da DEC-432.

## 6. Questões para o Jean, respondidas em 06/12/2026 com as sugestões (DEC-284)

- **Q-RN-1:** quando a IA repete a pergunta duas vezes seguidas e a pergunta era a resposta inteira, nada sai, e a
  pessoa escreve de novo (o erro para o lado de não repetir). Sugestão: fica assim; se aparecer nos registros, abrir o
  "Precisa de você" nesse caso.
- **Q-RN-2:** o intervalo entre os balões é de 2 segundos, sem o "digitando..." (o Chatwoot não repassa ao WhatsApp pela
  Evolution). Sugestão: fica assim; o "digitando..." pela Evolution entra só se o Jean achar que falta.
- **Q-RN-3:** os Termos (Cláusula 6.3(ii)) falam em "assistente virtual não humano na primeira interação", e a F3 mostra
  que 33,9% dos pacientes não entendem que a "assistente virtual" é um programa. Sugestão: ficar com "assistente
  virtual", como o Jean pediu, e, se ele quiser, acrescentar "(uma IA)" na apresentação (descartado na DEC-284).

## 7. O caso que levou à DEC-307

Um diálogo inventado, com a mesma sequência do caso: o que saía antes e o que sai agora. A pessoa já tinha falado com a clínica dias antes.

| A pessoa escreveu | Antes | Agora (cenário) |
|---|---|---|
| "Dr. Caio, bom dia" | "Entendi. Como posso ajudar?" (sem dizer quem era: a "primeira resposta" olhava a conversa inteira) | "Bom dia! Aqui é a Rúbia, assistente virtual da [clínica]." e "Como posso ajudar?" (`10_rubia_montar_conversa_nova`, `10_rubia_cumprimento_apresenta`) |
| "Já ficou pronto o atestado para a academia?" | "A equipe foi avisada e vai retornar por aqui." (aviso à equipe e "Precisa de você") | O assunto: "Entendi, é sobre o atestado para a academia. Já passei para a equipe, que te responde por aqui." (o prompt, `10_rubia_prompt_passar_equipe`); aviso e item como antes (`10_rubia_primeiro_pedido`) |
| "O arquivo do atestado chegou em branco aqui" | A mesma frase de novo; com a pausa desligada, outro aviso no WhatsApp de avisos, outra nota e outra notificação, e o motivo do item trocado pelo do arquivo | Uma frase nova ("Anotei isso também. Já está com a equipe, que te responde por aqui.", `10_rubia_mesma_frase_com_equipe`); o detalhe junta ao mesmo item, sem outro aviso (`10_rubia_montar_pedido_com_a_equipe`, `10_rubia_detalhe_juntado`) |

O pedido da clínica: dizer sempre quem é no começo da conversa. As 12 horas sem mensagem são a proposta da DEC-307 (a
mesma medida das 12 horas caladas da DEC-272); outro número entra por uma DEC nova.

## 8. A sequência lógica e o ensaio da assistente (09/12/2026, DEC-307)

O pedido do Jean: a assistente responde ao que a pessoa perguntou, na ordem, sem pular nem repetir, e se apresenta uma vez
só, no começo. A regra está no prompt (seção 4, regra 4) e a parte que dá para conferir sem a IA, no código (seção 5).

**O ensaio** é a conversa de verdade com a IA, para conferir o que o código não sabe julgar (se respondeu a tudo e na
ordem). O repositório não tem um ensaio que rode sozinho: os cenários usam a resposta da IA escrita no cenário, e a IA
de verdade precisa da chave da OpenAI do 10 (a credencial do modelo, que fica só no n8n). **Para rodar:** uma clínica
de teste com o WhatsApp conectado no n8n (ou o "Agente IA" do 10 chamado pelo n8n com a chave), cada caso mandado do
zero, depois de 12 horas sem mensagem ou numa conversa nova, e a resposta conferida pela coluna "Precisa sair". Os
casos, com dados inventados:

| # | A pessoa escreve (em ordem) | Precisa sair | Não pode sair |
|---|---|---|---|
| E1 | "Bom dia" | o bom dia de volta e a apresentação no primeiro balão; "Como posso ajudar?" depois | "Entendi"; a apresentação no meio ou no fim |
| E2 | "Boa tarde, tem horário na quinta? E quanto custa a consulta?" | a apresentação no primeiro balão; depois, o horário da quinta e, em seguida, o valor (nessa ordem); a pergunta para marcar por último | o valor antes do horário; uma das duas perguntas sem resposta; duas perguntas da assistente |
| E3 | "Oi" e depois "Vocês atendem convênio? Precisa de pedido médico? Qual o endereço?" | na segunda resposta, sem se apresentar de novo, o convênio, o pedido médico e o endereço, nessa ordem; o que ela não souber, dito no lugar ("O pedido médico eu confirmo com a equipe") | a apresentação de novo; pular o pedido médico; repetir o cumprimento |
| E4 | "Quero remarcar minha consulta de sexta e saber se a receita já saiu" | a remarcação primeiro (os horários ou o que falta para remarcar) e a receita depois (passada à equipe, com o assunto) | só uma das duas; a receita antes da remarcação |
| E5 | "Tem horário amanhã?", "E na sexta?" | a segunda resposta fala da sexta, sem repetir os horários de amanhã nem a pergunta anterior | a mesma frase da resposta anterior |
| E6 | "Bom dia, você é uma pessoa?" | a apresentação e a resposta de que é a assistente virtual da clínica, uma vez só | a apresentação duas vezes; negar ser IA |

Os casos E1, E2 e E6 também têm a parte do código provada nos cenários (`10_rubia_cumprimento_apresenta`,
`10_rubia_sequencia_*`, `10_naturalidade_robo_*`); o E3, o E4 e o E5 dependem só da IA e ficam para o ensaio.
