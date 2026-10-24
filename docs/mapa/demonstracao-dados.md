# Demonstração por link: matriz de dados (DEC-125)

O que cada informação da demonstração (`demo/clinica/` do `rxsync`) é, quem registra, onde aparece, quando e para quê,
e o que acontece do outro lado (app ↔ central). Todos os dados são **de mentira** e saem de **uma fonte só**,
`demo/clinica/comum/dados.js`. O app e a central rodam na mesma página e leem esse mesmo objeto, então o que muda num
aparece no outro na mesma visita, sem guardar nada no aparelho e sem mandar nada novo ao servidor. As datas são
relativas ao momento em que a página abre.

Paciente do app: **Mariana Alves**, em acompanhamento há 113 dias (primeira consulta com bioimpedância). Retorno com
bioimpedância há 29 dias. Próximo retorno daqui a 6 dias, às 14h. Os outros 7 pacientes só aparecem na central.

## Matriz

| Informação | Quem registra | Onde aparece (rótulo de origem) | Quando | Por quê | Do outro lado |
|---|---|---|---|---|---|
| Peso | Paciente (balança de casa, 1 vez por semana, de manhã); clínica (balança, nas consultas) | App: Hoje (cartão Peso) e Evolução (gráfico; "registrado por você" × "medido na clínica"). Central: ficha (bloco Peso com "registrado pelo paciente/medido na clínica" e quando), lista (variação da última pesagem) e gráfico | Semanal. Hoje: a última pesagem foi ontem às 7h10. Conta desde a 1ª consulta | Acompanhar a perda (meta: faixa de 68 a 70 kg, definida pelo médico na 1ª consulta) | Peso registrado no app entra na ficha, na lista e no gráfico da central na hora |
| Medidas (cintura) | Clínica | App: Evolução › Avaliação na clínica. Central: ficha › tabela "Medido na clínica" | Nas consultas com avaliação (1ª e retorno) | Ver se a perda é de gordura (cintura) | Mesmos números e datas nos dois lados |
| Bioimpedância (gordura %, massa muscular) | Clínica (balança de bioimpedância) | App: Evolução › Avaliação na clínica. Central: ficha › tabela | 1ª consulta e retorno (com data) | Ver se a perda preserva massa muscular | Mesmos números e datas |
| Refeições | Paciente (busca, foto do prato ou código de barras) | App: folha "Registrar refeição" (lista "Hoje" com hora). Central: ficha › linha do tempo ("registrado pelo paciente") | Na hora em que registra; o dia começa à meia-noite | Calorias e proteína do dia; padrão alimentar | Refeição do app entra na linha do tempo e no "Hoje, até agora" da ficha |
| Proteína | Calculada das refeições registradas | App: anel e "Faltam N g de proteína hoje"; barras dos 7 dias anteriores; média. Central: ficha › "Hoje, até agora" e "média dos 7 dias anteriores" | Hoje: soma até agora. Semana: os 7 dias completos anteriores | Preservar massa muscular; regra de atenção (abaixo de 70% da meta em 3 dias) | Mesmo número nos dois lados (o teste confere) |
| Calorias | Calculadas das refeições | App: anel. Central: ficha › "Hoje, até agora" | Hoje: soma até agora | Déficit calórico combinado com a nutricionista | Mesmo número nos dois lados |
| Água | Paciente (+250 mL copo, +500 mL garrafa) | App: anel, folha Água, Registrar. Central: ficha › "Hoje, até agora" e linha do tempo (total do dia) | Hoje: soma até agora (em mL) | Hidratação (náusea e intestino) | Mesmo total nos dois lados |
| Sono | Paciente | App: Hoje (cartão Sono, com a hora), Registrar. Central: linha do tempo | 1 por dia (o último vale) | Sono ruim piora fome e adesão | Registro do app entra na linha do tempo |
| Atividade física | Paciente | App: Registrar. Central: linha do tempo | Quando faz | Gasto e preservação muscular | Entra na linha do tempo |
| Humor | Paciente | App: Registrar. Central: linha do tempo | 1 por dia | Bem-estar e adesão | Entra na linha do tempo |
| Fome e saciedade | Paciente | App: Registrar. Central: linha do tempo | Antes e depois do almoço | Efeito do tratamento no apetite | Entra na linha do tempo |
| Intestino | Paciente | App: Registrar (aviso: "preso por 3 dias seguidos avisa a equipe"). Central: linha do tempo e regra de atenção | 1 por dia | Efeito colateral comum | "Preso" 3 dias seguidos vira Atenção na central (Paulo, na demonstração) |
| Outros registros (álcool, tabaco, ciclo) | Paciente | App: Registrar ("só a equipe vê"). Central: linha do tempo | Quando acontece | Contexto clínico | Entra na linha do tempo |
| Remédios e vitaminas | Lista: equipe. "Tomei": paciente | App: folha Remédios ("tomei" com a hora). Central: linha do tempo | No horário de cada um | Adesão aos suplementos | "Tomei" entra na linha do tempo |
| Aplicações | Prescrição: médico cadastra, enfermagem confere. Aplicação: paciente registra local e sintoma | App: Aplicações (próxima com contagem, última com local e sintoma, rodízio). Central: Aplicações (prescrições, conferência) e ficha (última e próxima) | Semanal, às 8h, sempre no mesmo dia da semana. A próxima é 7 dias depois da última | Seguir o esquema e o rodízio do local | Aplicação do app muda a última/próxima na ficha. Conferência na central muda o app ("conferida pela enfermeira … hoje") |
| Sintomas | Paciente (depois da aplicação) | App: Aplicações › Como se sentiu. Central: triagem ("Relatou enjoo forte", com o porquê) e linha do tempo | Depois de cada aplicação | Segurança: os que a clínica marca (enjoo forte) avisam a enfermagem | Enjoo forte no app vira Alerta na triagem da central (por 48 h) |
| Metas (calorias, proteína, água) | Nutricionista (ou o médico, ao editar na central) | App: Hoje ("Metas definidas pela nutricionista Paula Reis em dd/mm"). Central: ficha › Tratamento, Metas e plano, folha Editar metas | Valem desde a data em que foram definidas | Guiar o dia do paciente | Meta editada na central muda os anéis do app na hora, com "por Dra. … hoje" |
| Plano alimentar | Nutricionista | App: folha Plano alimentar ("montado pela nutricionista … em dd/mm"). Central: Metas e plano | Desde o último retorno | Cardápio e substituições | O texto da central é exemplo; o do app mostra a origem |
| Fase do acompanhamento | Médico | App: Perfil ("definida por Dra. … em dd/mm"). Central: ficha e lista | Desde a data da decisão | Orientar metas e frequência de contato | Mesma fase e data nos dois lados |
| Consultas | Recepção (agenda); paciente confirma presença | App: Hoje (Próxima consulta), Consultas, Lembretes. Central: saudação ("Hoje: N consultas"), Agenda de hoje, ficha | Datas relativas (hoje, daqui a 6 dias às 14h…) | Comparecimento e preparo | Presença confirmada no app aparece na ficha. "Hoje: N consultas" é contado da agenda |
| Recados | Recepção ou médico | App: Hoje (último recado, "de … , quando") e Avisos. Central: Avisos e conteúdo › Recados enviados | Quando enviado | Avisar o paciente | Recado enviado na central aparece no app de quem é do grupo |
| Conteúdo da clínica | Equipe | App: Conteúdo da clínica. Central: Avisos e conteúdo | Sempre disponível | Educação do paciente | A mesma lista nos dois lados |
| Chat com a equipe | Paciente e enfermagem | App: Chat (resposta citada, entre aspas, sem alteração). Central: linha do tempo ("Mensagem no chat", sem o texto) | Na hora | Dúvidas sobre aplicação e sintomas | Mensagem do app vira um item na ficha |
| Exames | Paciente envia o arquivo | App: Enviar exames. Central: linha do tempo ("Exame enviado") | Quando envia | Exames antes do retorno | Na demonstração, o arquivo é de exemplo e entra na ficha |
| Alertas (estado) | Calculado pela regra | Central: triagem, lista, ficha (com o porquê e "Como o estado é calculado") | Recalculado a cada mudança | Saber quem precisa de atenção hoje | Registros do app mudam o estado na hora |
| Adesão (dias com registro) | Calculada dos registros | App: Hoje ("7 de 7 dias com registro"). Central: lista ("7/7 dias"), ficha, indicador "Registros" (média) | Os 7 dias completos anteriores a hoje | Medida simples e explicável de adesão | Mesma regra e número nos dois lados |
| Pontos | Calculados dos registros de hoje | App: Hoje e Conquistas (com a regra: refeição 5, copo 2, outro registro 5, remédio 2) | Hoje | Motivação do paciente (não vai para a central) | Só no app |
| Manual de uso e fluxogramas | Escritos à mão em `comum/manual.js` (não são dados do paciente) | Página Manual (`manual/`): App do paciente, Central da equipe e Fluxogramas; "Ver na tela" abre a tela | Sempre disponível | O médico entende cada tela, de onde vem cada dado e o que acontece do outro lado | O manual descreve os dois lados; o teste confere que cada tela citada existe |
| Tutorial de primeiro acesso | — (só a página sabe se já mostrou) | App (depois do "Começar") e central (aba Hoje), em balões; o "?" no topo mostra de novo | Na 1ª vez em cada parte, nesta página | Mostrar as partes do produto em 7 passos | "Já viu" fica só na memória da página: nada no armazenamento do navegador, nada ao servidor (os toques contam como qualquer toque, "tocou") |
| Dúvidas de uso ao assistente | Paciente (pergunta) | App: Assistente de dúvidas (resposta com o passo a passo do manual e o botão "Abrir …"; dose, diagnóstico e sintoma forte vão para a equipe) | Na hora | Ajuda sem esperar a equipe | A pergunta vai no registro de uso (evento "pergunta", como antes); a resposta é montada na página, entra no Registro da IA e gasta créditos de IA |
| IA do paciente ("personal") | A IA simulada (`comum/ia.js`), com o que o médico ligou e o tom; o paciente escolhe silêncio, intensidade (leve, moderada, intensa), pausa e canal | App: "Seu personal" na tela Hoje e a tela do personal (o que vai mandar hoje, a conversa, "Ver um exemplo"). Central: IA › IA do paciente (configuração) e Registro da IA | Check-in 8h, depois da aplicação 10h (só no dia da aplicação e no seguinte), água 15h, proteína 17h, véspera 19h (só na véspera), parabéns 20h; no silêncio, fica para depois | Cobrar com tato, sem a equipe mandar mensagem por mensagem | Configuração da central muda o personal na hora ("definidos por … hoje"); cada lembrete e resposta vão ao Registro da IA e ao Consumo. Depende de parecer jurídico |
| Personal no WhatsApp | Paciente (consentimento com data e hora; SAIR) | App: tela de mensagens (estilo mensageiro, sem número e sem a marca do aplicativo) | Só depois do "Autorizar e ativar" | Muita gente responde mais no WhatsApp | Consentimento, mensagens e SAIR vão ao Registro da IA; as mensagens gastam créditos de "IA do paciente no WhatsApp". Depende de parecer jurídico |
| Sinal de alerta na conversa | Paciente (ex.: "enjoo forte", "dor no peito") | App: "Avisei a enfermagem agora…". Central: triagem (Alerta, "Relatou enjoo forte") e Registro da IA | Na hora | Segurança | Vira o mesmo sintoma da aplicação: Alerta por 48 h |
| Perguntas à IA da central | Médico ou equipe | Central: Assistente (ao lado, em qualquer tela), com "de onde veio" e o link para a ficha. Sobre um paciente, em tópicos curtos: Estado (com o porquê), Peso, Adesão, Hoje, Próximos. A linha "Créditos de IA no mês" fica presa logo acima do campo de digitar | Só quando chamada | Achar quem precisa de atenção sem abrir paciente por paciente | Lê as mesmas fontes da central (registros do app, pesagens, metas, agenda, prescrição, regra do estado) e o manual |
| Ações pela IA da central | Médico (pede e confirma) | Central: proposta com o antes e o depois, "Confirmar" e "Cancelar"; Registro da IA | Só depois do "Confirmar" | Fazer o de rotina sem procurar a tela | Metas, recado, funções e personal aparecem no app na hora; "marcar como visto" tira da triagem. Dose e prescrição: recusa e leva a Aplicações |
| Registro da IA | As duas IAs | Central: IA › Registro da IA (filtro por IA) | Cada resposta, lembrete, alerta, escolha do paciente, mudança (com quem pediu, antes e depois), cancelamento e aviso de consumo | Transparência e auditoria | Mostra também o que aconteceu no app |
| Consumo de IA | Calculado de cada uso: pergunta no app 2, mensagem no WhatsApp 3, foto do prato 5, pergunta à IA da central 4, resumo 6 | Central: IA › Consumo (o mês contra o teto, por função, equipe e pacientes, quem mais usa, meses anteriores) | O mês até hoje começa em 79,9% do teto (10.000 créditos), para o aviso de 80% aparecer quando o médico usa as IAs | Previsibilidade; cobrado à parte, pelo uso, junto com a mensalidade (na tela, só em créditos de IA; nada de "reais" nem de "excedente", e o `verificar_site.mjs` confere) | Os números sobem com o uso no app e na central; 80% avisa; 100% pausa ou continua, como a clínica escolher |

**Regra do estado** (a mesma na triagem, na lista e na ficha):

- **Alerta:**
  - sintoma marcado pela clínica (enjoo forte) nas últimas 48 h; ou
  - nenhum registro há 3 dias ou mais (dias de calendário, os mesmos do "último registro há N dias").
- **Atenção:**
  - proteína abaixo de 70% da meta nos 3 dias anteriores; ou
  - intestino "preso" 3 dias seguidos; ou
  - registros em 4 dias ou menos, dos 7 dias anteriores.
- **Em dia:** nenhuma das anteriores.

## Furos encontrados e corrigidos (`rxsync` #72)

1. **Peso da Mariana:**
   - Antes: o app mostrava 75,4 kg (−3 kg em 3 meses) e a central mostrava 70,9 kg e "−3 kg na semana", com "Em dia" fixo.
   - Agora: uma fonte só. A central mostra o mesmo peso, a variação da última pesagem e o total, e o estado vem da regra.
2. **Proteína e água do dia:**
   - Antes: o app dizia 48 g e 4 copos; a central, 96 g/dia e 7 copos.
   - Agora: a mesma conta nos dois lados. A central separa "Hoje, até agora" da "média dos 7 dias anteriores".
3. **Datas fixas:**
   - Antes: "Sexta, às 8h", "Terça, às 14h", "Daqui a um mês" e "feriado de sexta" não seguiam o dia em que a demo era aberta.
   - Agora: tudo é relativo a esse dia.
4. **Adesão:** era "92%" sem definição. Agora é "dias com registro nos 7 dias anteriores" (n/7), com a regra na tela.
5. **Estado sem regra:** agora o "por quê" aparece na triagem e na ficha, e há a lista "Como o estado é calculado".
6. **Água:** era em "copos" sem volume. Agora é em mL (copo de 250 mL, garrafa de 500 mL, meta de 2.000 mL).
7. **Origem das metas:** era "definidas pela equipe". Agora diz quem e quando ("pela nutricionista Paula Reis em dd/mm"; "por Dra. … hoje", quando editadas na central).
8. **Ciclo app ↔ central:** antes não fechava, porque eram páginas separadas com dados próprios. Agora o app e a central ficam na mesma página e leem a mesma fonte. O que fecha o ciclo:
   - meta editada na central → app;
   - prescrição conferida na central → app;
   - recado enviado na central → app;
   - enjoo forte no app → triagem da central;
   - refeição, água e registros no app → ficha da central;
   - presença confirmada no app → ficha;
   - exame enviado no app → ficha;
   - mensagem no chat → ficha.
9. **Prescrição:**
   - Antes: "Conferida", sem dizer quem nem quando.
   - Agora: "cadastrada por Dra. … em dd/mm e conferida pela enfermeira … em dd/mm". A renovação esperando a conferência aparece no app e muda quando a enfermagem confere na central.
10. **Funções do app:**
    - Antes: uma função desligada na central continuava no app ("Outros registros" vinha desligada por padrão e aparecia).
    - Agora: desligar uma função tira a parte do app na hora. Todas começam ligadas.
11. **Avaliação na clínica:**
    - Antes: 75,8 kg sem data, diferente da curva; o gráfico da central usava outra escala.
    - Agora: a bioimpedância da 1ª consulta e do retorno, com data. O peso da clínica entra na curva no mesmo dia e o ponto é marcado como "medido na clínica".
12. **Faixa da meta:**
    - Antes: "72 a 73 kg, definida pela equipe".
    - Agora: "68 a 70 kg, definida por Dra. … em dd/mm (1ª consulta)".
13. **Pontos:**
    - Antes: um número sem regra.
    - Agora: calculados dos registros de hoje, com a regra na tela.
14. **Sequência de registros:** antes, "5 dias seguidos registrando" convivia com "3 dias completos" no mesmo app. Agora há um número só: 7 de 7 dias.
15. **Aplicações:**
    - Antes: "Sexta que vem" fixo e a última sempre no abdômen direito.
    - Agora: a última e a próxima vêm do histórico semanal, e o rodízio parte da última.
16. **Agenda:**
    - Antes: "Hoje: 3 consultas" sem agenda, e o retorno da Mariana no app não tinha par na central.
    - Agora: uma agenda só. "Hoje: N consultas" é contado dela, e a consulta da Mariana é a mesma nos dois lados.
17. **Linha do tempo:**
    - Antes: a ficha era fixa (café de 380 kcal, enquanto o app registrava 340).
    - Agora: é gerada dos registros, com a origem de cada um.
18. **Pesagem × último registro:** havia paciente com "último registro há 4 dias" e peso "registrado hoje". Agora a pesagem acompanha o último registro.
19. **Terminologia:** "Picadinha" virou "Aplicações" no app, na central, no escopo e na Central RXSync (títulos dos itens 23 e 44).
20. **Unidades:** copos viraram mL, a vírgula decimal está em todos os números e o kg aparece com uma casa.
21. **Boas-vindas:** a tela de primeiro acesso parecia ser de hoje. Agora diz "Primeiro acesso · dd/mm".
22. **Fase:**
    - Antes: "fase de adaptação" no app e "Adaptação" na central, sem data.
    - Agora: "perda de peso, definida por Dra. … em dd/mm", igual nos dois lados.

## Furos encontrados e corrigidos (revisão de 22/10/2026, `rxsync` #75)

1. **Triagem × texto:** o título dizia "Sem registro há 3 dias" e o texto "último registro há 4 dias" (um contava horas, o outro o calendário). Agora os dois contam dias de calendário, e a IA da central também.
2. **Consumo de hoje dos outros pacientes:** era fixo (Fernanda com 910 kcal e 1.250 mL às 7h40). Agora é proporcional à hora do último registro.
3. **Primeira prescrição da Beatriz:** ela já aplicava havia semanas (e relatou enjoo depois da aplicação de ontem). A primeira prescrição esperando a conferência passou para o Paulo (fase Início, ainda sem aplicação); a Beatriz fica com a prescrição conferida.
4. **Peso na manutenção:** o João e a Fernanda perdiam o mesmo tanto por semana do começo ao fim (−5,8 kg e −3,7 kg em 7 a 9 meses). Agora perdem mais antes e pouco nos últimos 28 dias, desde que a fase virou Manutenção (João: 96,2 → 83,3 kg; Fernanda: 79,0 → 67,3 kg).
5. **Personal:** "Como se sentiu depois da aplicação" aparecia 6 dias depois da aplicação. Agora só no dia dela e no seguinte; a "Véspera" só na véspera.
6. **Registro da IA:** um "Check-in da manhã" caía às 15h e um lembrete de água às 20h (o personal diz 8h e 15h). Agora cada lembrete cai na hora do tema; o check-in de hoje da Mariana às 8h aparece no registro depois das 8h.
7. **Consultas:** "Avaliação com a nutricionista com a nutricionista Paula Reis". Agora "Avaliação com a nutricionista Paula Reis".
8. **Quem cadastra a prescrição:** o app dizia "cadastrada por Dra. …", a central "a equipe cadastra" e o fluxograma "o médico cadastra". Agora todos dizem o médico.
9. **Fluxogramas:** o "se sim" estava na seta que chega na pergunta (Aplicação e IA do paciente). Agora fica na seta que sai dela.
10. **Conquistas:** "aplicações registradas desde 01/07", mas a primeira aplicação foi 2 dias depois. Agora usa a data da primeira aplicação.
11. **Assistente da central:** a linha "Créditos de IA no mês" ficava escondida atrás do campo de digitar, e no iPad e no computador a folha ao lado passava da altura da tela (o campo ficava fora dela). Agora a linha fica presa logo acima do campo e a folha cabe na tela.
12. **"Como está a …?":** era um parágrafo, com "Registrou em 7 dos 7 dias" duas vezes e "Hoje: 0 kcal, 0 g, 0 mL" para quem não registrou. Agora vem em tópicos (Estado, Peso, Adesão, Hoje, Próximos) e "Nada registrado ainda".
13. **Cobrança:** "(nunca em reais)" no manual e "o excedente entra na cobrança do mês" no consumo e no Registro da IA soavam estranhos para o médico; o último passo do fluxograma do consumo ("Cobrado à parte…") não era uma etapa. Agora fica só a frase do consumo (DEC-127) e o `verificar_site.mjs` barra "nunca em reais", "excedente" e "entra na cobrança".
14. **Textos desatualizados depois do #74:** o assistente do app dizia que a pergunta ia "para o registro de uso da demonstração" (agora: Registro da IA e créditos); o item 48 do escopo citava só 5 fluxogramas (agora os 8); os itens 14 e 16 prometiam "nota" e "frequência", que a demo não tem.

## Furo encontrado e corrigido (PR A da #191, `rxsync` #78)

1. **"Abrir Água" (e os outros botões do assistente que abrem uma folha):** o botão troca de aba e abre a folha por
   cima. Com a animação de troca de tela (Safari e Chrome), a aba nova era montada depois e apagava a folha. Agora a
   folha só abre quando a aba nova já está na tela. O teste de tela do assistente confere isso em todo PR do site.

## Pontos de atenção

- **Política:** o "Quero conversar" saiu da demonstração (`rxsync` #72). A Política v17 ainda cita o recado do "Quero conversar" como algo que pode ser enviado. Não há dado novo; a Política só descreve uma possibilidade a mais. Ajustar o texto na próxima versão da Política, com a sua aprovação.
- **IA simulada:** nenhuma IA de verdade é chamada; as respostas saem de `dados.js` e do manual. As perguntas das IAs vão no evento "pergunta" que já existia, com `chat` = `ia`, `personal`, `whatsapp` ou `central` (o 43 guarda o detalhe como veio; a Central › Marketing › Demonstrações mostra o nome de cada chat). As respostas, o registro da IA e o consumo ficam só na memória da página.
- **Peso da página:** a página do app carrega só o app, e a da central só a central; o outro produto vem na primeira troca pela faixa. A IA (`ia.js`) e o manual (`manual.js`) também só carregam quando são abertos (o personal, o assistente, a aba IA, a leitura da foto ou o tutorial). Os dados são os mesmos (`dados.js`).
- **Horários relativos:** nada cai de madrugada nem no futuro, a qualquer hora em que a página abrir. As aplicações são às 8h e o sintoma é relatado horas depois (a Beatriz: aplicação ontem às 8h, enjoo forte relatado ontem às 14h); o último registro dos outros pacientes cai num horário de dia (`recente()`), e o que seria "hoje" antes de acontecer passa para ontem (`hojeOuOntem()`). Sem registro hoje, o consumo do dia é zero; com registro hoje, é proporcional à hora do último (café 25% do dia, até o almoço 35%, depois do almoço 65%, lanche 75%, jantar 100%). Os lembretes do Registro da IA caem na hora do tema (check-in às 8h, água às 15h) e os de hoje só aparecem depois da hora. O teste abre a demonstração às 0h30, 7h, 7h50, 13h e 23h.
- **Manual no registro de uso:** o manual vai como a página "escopo", com as telas `manual-app`, `manual-central`, `manual-fluxos` e `manual-busca`, porque o servidor só conhece entrada, app, central e escopo. Na Central › Marketing › Demonstrações, o tempo no manual aparece junto do escopo. Se um dia quiser separar, é um SQL novo que aceita `manual` no `rx_demonstracao_site`.
- **Retorno de hoje sem peso da clínica:** o Ricardo teve retorno presencial hoje às 9h ("atendido"), mas a última pesagem dele é a de casa. Ficou assim porque a demo não simula o atendimento dos outros pacientes (só a Mariana tem avaliação na clínica); se incomodar, o retorno de hoje pode gerar uma pesagem "medida na clínica".
- **Recado em campo livre:** o recado digitado na central e as mensagens do chat aparecem no app só enquanto a página está aberta. Não vão ao servidor, exceto as perguntas do chat, que já iam no registro de uso.
