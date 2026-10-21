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
| Tutorial de primeiro acesso | — (só a página sabe se já mostrou) | App (depois do "Começar") e central (aba Hoje), em balões; o "?" no topo mostra de novo | Na 1ª vez em cada parte, nesta página | Mostrar as partes do produto em 6 passos | "Já viu" fica só na memória da página: nada no armazenamento do navegador, nada ao servidor (os toques contam como qualquer toque, "tocou") |
| Dúvidas de uso ao assistente | Paciente (pergunta) | App: Assistente de dúvidas (resposta com o passo a passo do manual e o botão "Abrir …"; dose, diagnóstico e sintoma forte vão para a equipe) | Na hora | Ajuda sem esperar a equipe | A pergunta vai no registro de uso (evento "pergunta", como antes); a resposta é montada na página |

**Regra do estado** (a mesma na triagem, na lista e na ficha):

- **Alerta:**
  - sintoma marcado pela clínica (enjoo forte) nas últimas 48 h; ou
  - nenhum registro há 3 dias ou mais.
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

## Pontos de atenção

- **Política:** o "Quero conversar" saiu da demonstração (`rxsync` #72). A Política v17 ainda cita o recado do "Quero conversar" como algo que pode ser enviado. Não há dado novo; a Política só descreve uma possibilidade a mais. Ajustar o texto na próxima versão da Política, com a sua aprovação.
- **Manual no registro de uso:** o manual vai como a página "escopo", com as telas `manual-app`, `manual-central`, `manual-fluxos` e `manual-busca`, porque o servidor só conhece entrada, app, central e escopo. Na Central › Marketing › Demonstrações, o tempo no manual aparece junto do escopo. Se um dia quiser separar, é um SQL novo que aceita `manual` no `rx_demonstracao_site`.
- **Recado em campo livre:** o recado digitado na central e as mensagens do chat aparecem no app só enquanto a página está aberta. Não vão ao servidor, exceto as perguntas do chat, que já iam no registro de uso.
