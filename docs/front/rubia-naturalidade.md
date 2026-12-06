# A naturalidade da assistente das clínicas (a Rúbia)

**O que é:** a pesquisa (ADR 0004 do `saas-standards`) e as regras que saíram dela para a assistente que conversa com
os pacientes pelo WhatsApp (o workflow 10), aplicadas pela [DEC-282](../decisoes.md#dec-282). **Para quem:** o Jean, que
pediu as mudanças em 05/12/2026, e quem mexer no prompt ou no envio do 10 depois.

**Estado:** saiu com a DEC-282 (o prompt do "Agente IA", os nós "Preparar a resposta", "Pedir outra resposta" e
"Juntar os balões", os recados dos arquivos e o "Recebi, obrigada!"). O mapa está em
[`atendimento.md`](../mapa/atendimento.md) e o catálogo em [`funcionalidades.md`](../mapa/funcionalidades.md) (4.02a,
4.04 e 4.20).

## 1. O pedido (Jean, 05/12/2026)

1. **Arquivos:** ela nunca diz que não consegue abrir um arquivo, um PDF, uma foto ou um áudio. Recebe como a
   recepcionista que recebe um papel ("Recebi, obrigada!"), segue a conversa e deixa o arquivo para a equipe.
2. **Naturalidade:** ela estava fria e repetitiva; num print, a mesma pergunta ("presencial ou telemedicina?") 3 vezes.
3. **Apresentação:** continua dizendo que é a assistente virtual, mas uma vez só, curto e natural, na primeira resposta,
   sem "automatizado"; se perguntarem se é robô, nunca nega.

## 2. O fluxo (sem visual)

```mermaid
flowchart TB
  M([Mensagem nova do paciente]) --> A{Só um arquivo,<br/>sem texto?}
  A -->|sim, conversa já começada| R[Recebi, obrigada!<br/>+ Precisam de você]
  A -->|sim, primeiro contato| IA
  A -->|não| IA[IA escreve a resposta]
  IA --> P{Preparar a resposta}
  P -->|repetiu a pergunta,<br/>sem ferramenta, 1ª vez| IA
  P -->|ok| B[Até 3 balões,<br/>2 s entre eles]
```

- **Quem:** o paciente (ou quem quer ser), no WhatsApp da clínica.
- **Quantas mensagens:** a resposta é uma só, dividida em até 3 balões curtos; nenhuma mensagem sai sem a pessoa ter
  escrito (DEC-272).
- **O que ela lê:** o cadastro (a saudação, o tom, o nome da clínica), a conversa até agora e a última pergunta feita.
- **O que muda para a clínica:** nada no painel; o arquivo continua abrindo o "Precisam de você" em Hoje.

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

1. **Apresentação uma vez, na primeira resposta** (F1, F3, F5): a partir da saudação do cadastro, com o nome e o tom da
   clínica (por exemplo, numa clínica inventada: "Oi! Aqui é a Rúbia, assistente virtual do consultório da Dra. Ana
   Teste 😊 Como posso ajudar?"). Sem "automatizado", "robô" nem "sistema". Depois, nunca mais. Se perguntarem se é robô
   ou pessoa, diz com naturalidade que é a assistente virtual da clínica e segue.
2. **Curto e em balões** (F1, F6): de 1 a 3 mensagens curtas, uma ideia cada, separadas por linha em branco; o 10 manda
   uma de cada vez, com 2 segundos entre elas. Nunca uma palavra solta por balão, nunca um textão.
3. **Reagir primeiro** (F4, F6): "Entendi", "Certo", "Que bom", sem exagero, e então a resposta.
4. **Uma pergunta só, no fim, e nunca repetida** (F2, F6): nem a que acabou de ser feita, nem a que a pessoa já
   respondeu. Se a resposta não deu para entender, diz o que entendeu e pergunta de outro jeito, com as opções.
5. **Sem frases de robô** (F6): sem "Claro!", "Com certeza!", "Ótima pergunta", "Fico à disposição", sem lista com
   marcadores nem negrito. O nome da pessoa no máximo uma vez.
6. **Emoji só se o tom da clínica usar**, no máximo um, e nunca em urgência, cancelamento ou assunto delicado.
7. **Arquivo como papel na recepção** (pedido 1): "Recebi, obrigada!", e a conversa segue; o arquivo fica com a equipe
   ("Precisam de você", DEC-272). Nunca "não consigo abrir, ler, ver ou ouvir".
8. **Sem promessa** (CFM): o que a clínica pode fazer, nunca o resultado.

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

Os cenários `10_naturalidade_*` (em `scripts/cenarios/`, só dados inventados) provam: o arquivo recebido sem
incapacidade, o arquivo no primeiro contato indo para a IA, a apresentação na primeira resposta, a segunda resposta sem
apresentação (no prompt e no código), a pergunta repetida que pede outra resposta, a que sai na segunda vez, o "Montar"
com a última pergunta e, depois da revisão independente, a urgência e a barreira clínica intactas, a resposta a "você é
uma pessoa?" (5 jeitos de perguntar), a resposta com ferramenta que nunca fica vazia e o "automatizado" da clínica que
fica.

## 6. Questões para o Jean, respondidas em 06/12/2026 com as sugestões (DEC-284)

- **Q-RN-1:** quando a IA repete a pergunta duas vezes seguidas e a pergunta era a resposta inteira, nada sai, e a
  pessoa escreve de novo (o erro para o lado de não repetir). Sugestão: fica assim; se aparecer nos registros, abrir o
  "Precisam de você" nesse caso.
- **Q-RN-2:** o intervalo entre os balões é de 2 segundos, sem o "digitando..." (o Chatwoot não repassa ao WhatsApp pela
  Evolution). Sugestão: fica assim; o "digitando..." pela Evolution entra só se o Jean achar que falta.
- **Q-RN-3:** os Termos (Cláusula 6.3(ii)) falam em "assistente virtual não humano na primeira interação", e a F3 mostra
  que 33,9% dos pacientes não entendem que a "assistente virtual" é um programa. Sugestão: ficar com "assistente
  virtual", como o Jean pediu, e, se ele quiser, acrescentar "(uma IA)" na apresentação (descartado na DEC-284).
