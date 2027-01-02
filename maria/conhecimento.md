<!--
O arquivo padrão da Maria para a RXSync (ADR 0014; o modelo está no documento Padrões da operação;
seção 9 do docs/planos/maria-funcionaria.md do marialuisa-sistema; DEC-258). Para o Jean e para quem muda as respostas.
Só entra o que pode ser dito ao cliente. A Maria lê este arquivo quando atende pela RXSync (o papel 2), e o FAQ do site
sai das respostas com "site: sim" ou "site: só": o assunto é a pergunta do FAQ, com o mesmo texto do site.

Os textos aprovados e os fatos (DEC-467): o modelo com "momentos" vai também no campo "textos", um por momento, cada um com o id
fixo dele (T-001; nunca muda de momento nem se reaproveita: texto novo leva o próximo número), e "Os fatos" vão no campo "fatos". Aqui eles moram e aqui são aprovados: mudou um texto, muda a data do "aprovado", com o ok do Jean e "travado"
no título do PR. O "só nos textos: sim" (as aberturas) e "Os fatos" não vão no arquivo.

Os fatos são 18, todos obrigatórios (DEC-527; a lista está no scripts/maria_conhecimento.mjs), cada um numa linha, sem ponto no
fim (a frase da Maria continua depois dele) e com as palavras já publicadas: mudou a R-0NN ou o site, muda o fato no mesmo PR.
De onde vem cada um: preco e oferta_*, o site e a R-003, a R-021 e a R-053; agenda e outros_sistemas, a R-011, a R-025 e o
site; lembrete_do_sistema, a R-052; cadastro_parado, a R-022; conexao, a R-046.

Como mudar: por PR, como qualquer outro arquivo; a Action "Publicar na Maria" manda o arquivo inteiro e os preços a ela
no Merge (DEC-258). O `node scripts/verificar.mjs` confere tudo (scripts/maria_conhecimento.mjs):
- uma resposta por assunto, cada uma com id, "site" e "revisar em" de até 6 meses (vencida, o verificar avisa);
- nenhum "R$", "desconto", "condição especial" nem "só pra você" fora de "O que ela nunca diz": preço só pelo marcador
  {{preco:plano.forma}}, que vira o valor com o "R$" (R$ 299; R$ 269,10; R$ 2.990), da tabela oficial (a cópia do site,
  scripts/precos_oficiais.json do rxsync);
- as palavras que o CFM não deixa dizer;
- o modelo de "risco: alto" só muda com "travado" no título do PR;
- as perguntas de maria/perguntas.json apontam para respostas que existem, e as iscas (de outra marca) dão "outra_marca".

"site: só" (uma extensão do modelo, DEC-258): a resposta vai ao FAQ do site, mas a Maria não a usa na conversa (o risco
do número, que ela não comenta; ela segue "O que ela nunca diz"). O fato de a conexão não ser pela API oficial ela pode
dizer a quem pergunta: a R-046 (DEC-439).
-->

# Conhecimento da Maria: RXSync

Versão do modelo: 1. Quem muda: só o Jean, por PR (ou o PR automático da resposta dele).

## A marca
- RXSync: uma assistente com inteligência artificial que atende o WhatsApp da clínica, a qualquer hora: agenda,
  informa horário, valor e convênio e passa para a equipe tudo o que é clínico. A equipe assume qualquer conversa.
- Para clínicas e consultórios com hora marcada que recebem pacientes pelo WhatsApp: médicos, dentistas, psicólogos,
  fisioterapeutas e clínicas de estética, entre outros; para quem atende sozinho e para quem tem recepção.
- O link oficial: https://rxsync.com.br/contratar.html (o teste grátis: a conta pelo código no e-mail, sem plano e sem
  cartão; o plano é escolhido depois, no painel).

## O jeito
Os fatos da venda. A conduta na conversa (as perguntas, os sinais para o link e a reunião, o registro, a escalada e o
suporte) é do manual da Maria, que vale sobre este arquivo (DEC-535).

- Tipo de venda: direta, de SaaS; fecha pelo link de contratar, com os 7 dias grátis. A reunião com a equipe é opção, não
  o caminho.
- Onde fecha: o link oficial (https://rxsync.com.br/contratar.html).
- A agenda da clínica, conforme onde ela fica hoje: a da RXSync e o Reservio conectam direto; o Google Agenda, o Outlook
  e o Calendário do Mac entram e saem por arquivo .ics, sem ligar a conta; com os outros sistemas a RXSync não sincroniza,
  mas a agenda pode ser trazida para a da RXSync, R-051 (o ControleODONTO, a R-054), e quem não quer trocar usa o link de
  agendamento da própria clínica; a de papel não se importa: a clínica lança as consultas já marcadas no painel, de preferência
  antes de conectar o WhatsApp; se conectar antes, a assistente só marca depois do "Ligar a marcação", R-042.
- A configuração no teste (DEC-442): quem configura é a própria clínica, com o passo a passo pelo WhatsApp (R-048). A
  equipe configurar no teste é exceção, decidida caso a caso. A equipe fazer tudo é a Implantação completa (R-021).
- O "Fale com o suporte" da página de teste da clínica (DEC-344): quem chega por ele é uma clínica cliente pedindo ajuda, não
  um lead. As respostas de suporte são o fim do teste, cancelar, as mensagens contadas, o cadastro parado, trazer a agenda
  de outro sistema e a Implantação; a R-026 a R-041 trazem o que cada guia publicado do site ensina, com os caminhos do
  painel e o link do guia.

## Os preços
Nunca escritos aqui. Só marcadores, que vêm da tabela oficial no Merge:
- {{preco:essencial.mensal}}, {{preco:essencial.parcelado}}, {{preco:essencial.avista}}
- {{preco:gestao.mensal}}, {{preco:gestao.parcelado}}, {{preco:gestao.avista}}
- {{preco:implantacao}}

## As respostas
### O que é a RXSync?
- id: R-001
- resposta: A RXSync é uma assistente com inteligência artificial que atende os pacientes da clínica pelo WhatsApp, a qualquer hora. Ela responde valores, convênios e horários, marca e remarca consultas na agenda inclusa, manda lembretes com confirmação de presença e passa para a equipe quem pede uma pessoa.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Para quem é?
- id: R-002
- resposta: É para clínicas e consultórios com hora marcada que recebem pacientes pelo WhatsApp: médicos, dentistas, psicólogos, fisioterapeutas e clínicas de estética, entre outros. Serve para quem atende sozinho e para clínicas com recepção.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Quanto custa?
- id: R-003
- resposta: O Essencial custa {{preco:essencial.mensal}} por mês, e o Gestão, {{preco:gestao.mensal}} por mês. No anual, o Essencial sai por 12x de {{preco:essencial.parcelado}} ou {{preco:essencial.avista}} à vista, e o Gestão, por 12x de {{preco:gestao.parcelado}} ou {{preco:gestao.avista}} à vista. A Implantação completa, opcional, custa {{preco:implantacao}}, uma vez só. Os primeiros 7 dias são grátis, sem cartão.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Como funciona?
- id: R-004
- resposta: Você cria a conta em https://rxsync.com.br/contratar.html com o seu nome, o e-mail e o WhatsApp da clínica, confirmados por um código no e-mail, sem senha, sem cartão e sem plano para escolher agora. No painel, conta como a clínica funciona em "Sobre a clínica", pode testar uma conversa com a assistente, diz se já tem consultas marcadas e conecta o WhatsApp da clínica pelo código que o painel mostra (ou por um QR Code). A partir daí, a assistente responde os pacientes com o que você cadastrou, marca na agenda da RXSync e avisa a equipe quando o paciente precisa de uma pessoa. Pelo painel, você acompanha tudo e muda o que ela responde. O plano é escolhido depois, no painel.
- site: sim
- revisar em: 2027-07-01
- origem: o FAQ do site, 05/12/2026 (DEC-258); o contratar novo, 06/12/2026 (DEC-285), e o cadastro que continua no painel ("Sobre a clínica"), conferido no site em 15/12/2026; o teste antes de conectar e a pergunta da agenda, 02/01/2027 (DEC-579 e DEC-580)

### O paciente percebe que fala com uma inteligência artificial?
- id: R-005
- resposta: Sim, de propósito: ela avisa, na primeira mensagem, que o atendimento é automático. O que o paciente nota, na prática, é a resposta rápida, a qualquer hora.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### E se ela responder algo errado para um paciente?
- id: R-006
- resposta: Ela só responde com o que você cadastrou e aprovou. Antes de entrar no ar, você conversa com ela num ambiente de teste. Depois, sua equipe pode assumir qualquer conversa na hora, e você corrige a informação no painel, que vale para a próxima resposta. O que for clínico ou delicado, ela passa para a equipe.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### O que ela faz quando chega uma urgência?
- id: R-007
- resposta: Na configuração, você define o que é urgência para a sua clínica (por exemplo, sangramento ou falta de ar). Quando isso aparece, ela para, manda ao paciente a orientação que você cadastrou e avisa a equipe na hora pelo WhatsApp. Ela não substitui um serviço de emergência.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Ela responde dúvidas médicas?
- id: R-008
- resposta: Não. Ela cuida de agendamento, valores, convênios, horários e pedidos para a equipe. Não interpreta exames, não orienta tratamento e não responde dúvidas clínicas: avisa o paciente que a equipe vai responder.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Minha secretária vai ficar sem função?
- id: R-009
- resposta: Não. A assistente tira da secretária as perguntas que se repetem o dia todo e as mensagens fora do horário. O atendimento de quem está na clínica, os casos delicados e as decisões continuam com a equipe, que assume qualquer conversa quando quiser.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### E quem prefere falar com uma pessoa?
- id: R-010
- resposta: Quando o paciente pede uma pessoa, ou o assunto está na lista que você definiu, ela avisa a equipe e para de responder naquela conversa.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Preciso trocar de sistema?
- id: R-011
- resposta: Não precisa. A agenda da RXSync vem com todos os planos: a assistente marca ali, e a recepção acompanha e marca também. Das agendas de fora, só o Reservio conecta direto. Com os outros sistemas a RXSync não sincroniza, mas a agenda da clínica pode ser trazida para a agenda da RXSync, por planilha ou arquivo .ics, em Agenda › Ajustes da agenda › Integração e planilhas, e a equipe ajuda; depois de trazida, a agenda que vale é a da RXSync. Para quem não quer trocar, ela pode enviar ao paciente o link de agendamento da própria clínica.
- site: sim
- revisar em: 2027-06-22
- origem: o FAQ do site, 05/12/2026 (DEC-258); só o Reservio conecta direto, 22/12/2026 (DEC-439 e DEC-446); a agenda trazida primeiro, o pedido do Jean de 27/12/2026 (DEC-505)

### Preciso entender de inteligência artificial?
- id: R-012
- resposta: Não. Você responde um formulário guiado sobre a clínica, de cerca de 10 minutos, e a assistente sai configurada. Se travar em alguma parte, a gente te ajuda no passo a passo.
- site: sim
- revisar em: 2027-06-22
- origem: o FAQ do site, 05/12/2026 (DEC-258); a ajuda no passo a passo, 22/12/2026 (DEC-443)

### Posso testar antes de colocar no WhatsApp da clínica?
- id: R-013
- resposta: Sim, de três jeitos: aqui na página, com 5 mensagens; no ambiente de teste, antes de conectar; e por 7 dias no WhatsApp da clínica, sem cartão, contados a partir do dia em que ela entra no ar.
- site: só
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Serve para dentista, psicólogo, fisioterapeuta ou estética?
- id: R-014
- resposta: Serve: ela cuida do atendimento administrativo de qualquer clínica ou consultório com hora marcada. As regras de IA do CFM valem para médicos; nas outras áreas, valem também as regras do seu conselho. Você define o que ela responde, e ela passa para a equipe quando o paciente pede uma pessoa.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### O que acontece no fim dos 7 dias?
- id: R-015
- resposta: Durante o teste, você usa tudo do Gestão. No fim, nada é cobrado sozinho: avisamos antes por e-mail. Para continuar, você escolhe o plano no painel e paga a primeira mensalidade (e a Implantação completa, se você a contratou). Se não continuar, a assistente para e o atendimento volta a ser só da equipe; seus dados ficam guardados por 15 dias, para você voltar se quiser, e depois são apagados.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258)

### Como cancelo?
- id: R-016
- resposta: No plano mensal, pelo painel, a qualquer momento e sem multa, com 30 dias de aviso. No mensal, se a assistente ainda não entrou no ar, o contrato termina no dia em que você confirma. No anual, o contrato é de 12 meses; se sair antes, paga a diferença para o preço do mensal nos meses usados. Em qualquer plano, a RXSync dá 7 dias depois do primeiro pagamento para desistir, com devolução do que você pagou: basta pedir por qualquer canal de atendimento.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258); os 7 dias por escolha da RXSync, 07/12/2026 (DEC-302)

### Como as mensagens são contadas?
- id: R-017
- resposta: Conta cada mensagem enviada ou recebida pela assistente. As 5.000 do mês dão cerca de 166 por dia. O consumo aparece no painel; podemos avisar perto do limite e, se passar, só cobramos a mais com o seu aceite por escrito.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258); "podemos avisar", pela cláusula 11.4 dos Termos, 07/12/2026 (DEC-302)

### Posso perder o meu número?
- id: R-018
- resposta: Existe risco. A conexão do número à RXSync não é a oficial do WhatsApp, e o WhatsApp pode restringir ou bloquear números conectados assim, mesmo seguindo as boas práticas. Para reduzir o risco, nunca fazemos disparo em massa e as mensagens automáticas vão só para quem já conversou com a clínica, entre 8h e 20h, no fuso da clínica. Recomendamos um número reserva: se houver bloqueio, começamos a reconexão nele em até 1 dia útil depois de termos acesso ao aparelho.
- site: só
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258); a Maria não comenta o risco do número na conversa (DEC-245 do marialuisa-sistema)

### A assistente segue as regras do CFM?
- id: R-019
- resposta: Ela foi feita para elas: avisa na primeira resposta que é o atendimento automático da clínica e, se perguntarem, diz que não é uma pessoa; cuida só do administrativo e passa para a equipe tudo o que exige o profissional. A Resolução CFM nº 2.454/2026 cita a IA de agendamento de consultas como exemplo de baixo risco (Anexo II). O que a clínica divulga continua sendo responsabilidade do médico.
- site: sim
- revisar em: 2027-06-04
- origem: o FAQ do site, 05/12/2026 (DEC-258); o aviso de atendimento automático, 06/12/2026 (DEC-282)

### Consulta duplicada e a recepção que não consegue usar
- id: R-020
- resposta: Pode ficar tranquilo(a), é simples. A assistente atende o WhatsApp e, com a agenda conectada, só oferece os horários que estão livres nela. A recepção acompanha tudo e continua marcando também, como hoje. Onde fica a agenda de vocês hoje: no papel ou em algum sistema?
- site: não
- revisar em: 2027-06-04
- origem: o manual negocio_rxsync.md da Maria (DEC-245 de lá), 05/12/2026 (DEC-258); a pergunta de onde fica a agenda, 15/12/2026 (DEC-395)

### A Implantação completa
- id: R-021
- resposta: É opcional, de {{preco:implantacao}}, uma vez só, cobrada junto com a primeira mensalidade. A equipe faz as perguntas, configura a assistente, conecta o WhatsApp e dá 1 ano de suporte para ajustes; a clínica só faz o cadastro inicial e responde às perguntas. Sem ela, a clínica configura pelo formulário e pelo painel.
- site: não
- revisar em: 2027-06-04
- origem: o manual negocio_rxsync.md da Maria, 05/12/2026 (DEC-258)

### O cadastro que parou no meio
- id: R-022
- resposta: Você não perde nada: o que já foi preenchido fica guardado. Se você já recebeu um link por e-mail, ele leva ao painel, e o cadastro continua lá: entre com o código que chega no seu e-mail. Se ainda não criou a conta, é só começar em https://rxsync.com.br/contratar.html: ela nasce com um código no e-mail, sem plano e sem cartão. Os 7 dias grátis contam de quando a assistente entra no ar; depois, o plano é escolhido no painel, por mês, sem fidelidade.
- site: não
- revisar em: 2027-06-04
- origem: o manual negocio_rxsync.md da Maria, 05/12/2026 (DEC-258); o contratar novo, 06/12/2026 (DEC-285); o link antigo leva ao painel (DEC-301), 23/12/2026 (DEC-466)

### Falar com uma pessoa da RXSync
- id: R-023
- resposta: Claro. A equipe da RXSync, que cuida da implantação, conversa por vídeo ou ligação para tirar as dúvidas. Qual dia e horário ficam bons para você?
- site: não
- revisar em: 2027-06-15
- origem: o manual negocio_rxsync.md da Maria, 05/12/2026 (DEC-258); para fora, sempre "a equipe", 15/12/2026 (marialuisa-sistema, trava 101)

### Testar antes de contratar
- id: R-024
- resposta: Sim, de três jeitos: no site, com 5 mensagens (https://rxsync.com.br); no ambiente de teste, antes de conectar; e por 7 dias no WhatsApp da clínica, sem cartão, contados a partir do dia em que ela entra no ar.
- site: não
- revisar em: 2027-06-04
- origem: a R-013 do FAQ do site, dita pela Maria fora da página, 05/12/2026 (DEC-258)

### Trazer a agenda do Google Agenda, do Outlook ou do iPhone
- id: R-025
- resposta: Dá, sim. No Google Agenda, no Outlook ou no Calendário do Mac, você exporta a agenda como um arquivo .ics (o Google baixa um .zip: abra e escolha o .ics de dentro; o Calendário do iPhone não exporta, use o do Mac) e importa esse arquivo no painel da RXSync, em Agenda › Ajustes da agenda › Integração e planilhas › "Importar a agenda de outro sistema". A RXSync não se conecta à sua conta do Google: o arquivo é lido no seu aparelho, e só a data, a hora, o título do evento (como o nome do paciente), o telefone e o código do evento vão para a RXSync. Antes de gravar, o painel mostra uma prévia; a consulta sem telefone no evento entra sem lembrete enquanto estiver sem telefone (o painel mostra quantas faltam); quando a equipe põe o telefone, o lembrete passa a valer se a importação foi feita com "Mandar lembrete" e se o paciente já conversou com a clínica pelo WhatsApp, e a importação pode ser desfeita em até 7 dias. Vale em todos os planos.
- site: não
- revisar em: 2027-07-01
- origem: a decisão do Jean de 10/12/2026 (DEC-328); quem recebe o lembrete, 02/01/2027 (DEC-470)

### Guia: organizar a agenda de pacientes
- id: R-026
- resposta: O guia ensina a escrever as regras da agenda (quem atende, dias e horários, tipos e duração da consulta, intervalo, feriados e bloqueios), ter lembrete antes da consulta e conferir a agenda toda semana. Na RXSync, a agenda vem em todos os planos. Os horários ficam em Agenda › Ajustes da agenda › Horários de atendimento; a duração, o intervalo, a antecedência e até quantos dias à frente se marca, em Agenda › Ajustes da agenda › Regras da agenda; e os feriados, em Agenda › Ajustes da agenda › Feriados. Para fechar um horário: Agenda › Mais › Bloquear horário. No plano Gestão, cada médico tem os tipos de consulta e a grade dele em Agenda › Ajustes da agenda › Médicos e tipos, e a lista de espera fica em Agenda › Lista de espera. A assistente não faz encaixe: não marca duas consultas no mesmo horário do mesmo médico. Quem decide o encaixe é a clínica: na agenda da RXSync, a equipe pode marcar no horário ocupado com "Permitir encaixe", que aparece quando o painel avisa do conflito. O guia publicado: https://rxsync.com.br/guias/agenda-de-pacientes/
- site: não
- revisar em: 2027-07-01
- origem: o guia publicado agenda-de-pacientes, 11/12/2026 (DEC-345); o encaixe marcado pela equipe, conferido no painel em 02/01/2027

### Guia: agendamento de consultas pelo WhatsApp
- id: R-027
- resposta: O guia ensina o que a clínica precisa para marcar pelo WhatsApp sem confusão: uma agenda só, uma lista curta do que perguntar, uma confirmação com dia, hora, médico e endereço, e remarcar e desmarcar tão fáceis quanto marcar. Na RXSync, a assistente vê os horários livres na agenda da clínica, com as regras e os feriados, marca e confirma na hora; remarca a mesma consulta e desmarca só a consulta do próprio paciente. A agenda pode começar com uma planilha importada, ou com o arquivo .ics exportado do Google Agenda, do Outlook ou do Calendário do Mac. Das agendas de fora, só o Reservio conecta direto. Com os outros sistemas a RXSync não sincroniza, mas a agenda pode ser trazida para a da RXSync, por planilha ou arquivo .ics; para quem não quer trocar, a assistente pode enviar ao paciente o link de agendamento da própria clínica. O guia publicado: https://rxsync.com.br/guias/agendamento-pelo-whatsapp/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado agendamento-pelo-whatsapp, 11/12/2026 (DEC-345); só o Reservio conecta direto, 22/12/2026 (DEC-446)

### Guia: calculadora de faltas
- id: R-028
- resposta: O guia ensina a conta de quanto a agenda deixa de receber: a taxa de faltas (faltas sem aviso ÷ consultas marcadas), o valor perdido (faltas × valor médio da consulta) e as consultas que não entraram por mensagem sem resposta, usando os números de um mês inteiro da própria clínica. Na RXSync, a equipe marca "Chegou" ou "Faltou" em cada consulta, e a taxa de faltas aparece em Hoje › "Ver resultados": é o primeiro número da conta. Os lembretes vêm ligados, e no plano Gestão a assistente oferece a vaga que abre para quem está na lista de espera. O guia publicado: https://rxsync.com.br/guias/calculadora-faltas/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado calculadora-faltas, 11/12/2026 (DEC-345)

### Guia: CFM e WhatsApp
- id: R-029
- resposta: O guia explica que o CFM não proíbe o WhatsApp entre médico e paciente: o Parecer CFM nº 14/2017 permite a conversa privativa e confidencial, para tirar dúvidas de quem já está em atendimento, e ela não substitui a consulta presencial. Na RXSync, a assistente atende no número da clínica e cuida só do administrativo: marca, remarca, desmarca e confirma consultas e informa valores, convênios e horários. Ela não diagnostica nem indica tratamento, avisa na primeira mensagem que é o atendimento automático da clínica e passa a conversa para a equipe quando o paciente pede uma pessoa ou fala de urgência. Isso é o que a ferramenta faz; não é um aval do CFM nem de um conselho regional. O guia publicado: https://rxsync.com.br/guias/cfm-whatsapp/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado cfm-whatsapp, 11/12/2026 (DEC-345)

### Guia: mensagem de confirmação de consulta
- id: R-030
- resposta: O guia ensina a mandar duas mensagens: uma logo depois de marcar, com dia, hora, médico e endereço, e outra na véspera, pedindo para o paciente confirmar, remarcar ou desmarcar respondendo ali mesmo; traz também modelos para copiar. Na RXSync, a assistente confirma na hora quando o paciente marca pela conversa e, no lembrete da véspera, pede para responder "confirmo". A consulta aparece como "Confirmou presença" na Agenda, e quem confirmou não recebe os lembretes seguintes. Hoje › "Ver resultados" mostra quantos confirmaram entre os que receberam lembrete. No plano Gestão, a vaga desmarcada é oferecida para a lista de espera, uma pessoa de cada vez. Em Hoje, a equipe vê quantas consultas de amanhã estão sem confirmar e, quando confirma por conta própria, toca em "Confirmou". A RXSync não desmarca sozinha quem não respondeu. O guia publicado: https://rxsync.com.br/guias/confirmacao-de-consulta/
- site: não
- revisar em: 2027-07-01
- origem: o guia publicado confirmacao-de-consulta, 11/12/2026 (DEC-345); o "Sem confirmar" e o "Confirmou", 02/01/2027 (DEC-597)

### Guia: como escolher um sistema de atendimento pelo WhatsApp
- id: R-031
- resposta: O guia lista oito pontos para conferir antes do preço: se o sistema se apresenta como atendimento automático, se passa para uma pessoa no pedido e na urgência, se fica longe de diagnóstico, se marca na agenda, quem é controlador e operador dos dados, se dá para levar os dados embora, se cada pessoa tem a própria conta e se dá para testar antes. Na RXSync, a assistente avisa na primeira mensagem que é o atendimento automático da clínica, não responde sobre sintomas, remédios ou exames e passa a conversa para a equipe quando o paciente pede uma pessoa ou fala de urgência; essa passagem não se desliga. Ela marca, remarca e desmarca na agenda do painel; com o Reservio conectado, marca direto nele, e cancelar ou mudar lá fica com a equipe, com aviso no painel. A clínica é a controladora e a RXSync, a operadora; a clínica baixa a agenda e os pacientes em planilha e, no fim do contrato, pode receber as conversas por e-mail. O dono e a equipe têm contas próprias. O teste grátis não pede cartão. O guia publicado: https://rxsync.com.br/guias/escolher-sistema-whatsapp/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado escolher-sistema-whatsapp, 11/12/2026 (DEC-345)

### Guia: IA no WhatsApp da clínica e a resolução do CFM
- id: R-032
- resposta: O guia explica que o CFM não proíbe a IA no atendimento: desde 26/08/2026, a Resolução CFM nº 2.454/2026 pede que o paciente seja informado quando a IA é usada, proíbe deixar a IA comunicar diagnóstico ou decisão de tratamento e deixa o médico responsável pelo que acontece. Uma IA que marca consultas aparece na resolução como exemplo de baixo risco. Na RXSync, a assistente avisa na primeira resposta que é o atendimento automático da clínica, a partir da primeira mensagem que a clínica escreve no painel. Se o paciente perguntar se fala com uma pessoa ou com um robô, ela não finge ser uma pessoa. Ela não diagnostica nem indica tratamento e passa a conversa para a equipe quando o paciente pede uma pessoa ou fala de urgência. A avaliação de risco é da clínica. O guia publicado: https://rxsync.com.br/guias/ia-whatsapp-clinica-cfm/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado ia-whatsapp-clinica-cfm, 11/12/2026 (DEC-345)

### Guia: lembrete de consulta
- id: R-033
- resposta: O guia ensina a mandar o lembrete na véspera e mais um perto da hora, com dia, hora, profissional, endereço e um jeito simples de responder; nenhuma pesquisa fecha um horário exato, o importante é mandar com tempo para o paciente avisar. Na RXSync, os lembretes vêm ligados em todos os planos. A clínica escolhe os horários em Assistente › Como ela fala › Mensagens automáticas, entre dois dias antes, a véspera, a manhã do dia (às oito horas) e três, duas ou uma hora antes; o padrão é a véspera e duas horas antes. O texto do lembrete é fixo: a clínica escolhe os horários, não escreve a mensagem. O lembrete só sai das oito da manhã às oito da noite, no horário da clínica, e quem já confirmou não recebe os seguintes. Ele só vai para o paciente que já conversou com a clínica pelo WhatsApp; os outros aparecem em Hoje, em "Precisa de você", como consultas sem lembrete, para a equipe avisar. O guia publicado: https://rxsync.com.br/guias/lembrete-de-consulta/
- site: não
- revisar em: 2027-07-01
- origem: o guia publicado lembrete-de-consulta, 11/12/2026 (DEC-345); quem recebe o lembrete, 02/01/2027 (DEC-470)

### Guia: LGPD no WhatsApp da recepção
- id: R-034
- resposta: O guia explica que a LGPD não proíbe o WhatsApp na recepção: pede que a clínica trate só o necessário, proteja os dados e diga ao paciente o que faz com eles; como dado de saúde é sensível, o cuidado é maior (conta e senha que não se dividem, celular da clínica separado do pessoal, fornecedores com contrato e um plano para quando algo vazar). Na RXSync, a clínica é a controladora e a RXSync, a operadora; as outras empresas que tratam os dados estão listadas nos Termos de Uso. O dono e as pessoas da equipe entram no painel cada um com a própria conta. A clínica baixa a agenda e os pacientes em planilha quando quiser e, no fim do contrato, pode receber as conversas, a agenda e os pacientes por e-mail. O guia publicado: https://rxsync.com.br/guias/lgpd-whatsapp-recepcao/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado lgpd-whatsapp-recepcao, 11/12/2026 (DEC-345)

### Guia: lista de espera e encaixe de consultas
- id: R-035
- resposta: O guia explica a diferença: a lista de espera guarda quem quer uma vaga e a oferece quando alguém desmarca; o encaixe põe uma consulta a mais na agenda, por decisão do médico, e atrasa quem está marcado. Na RXSync, no plano Gestão, a assistente põe o paciente na lista de espera pelo WhatsApp, e a equipe vê a lista em Agenda › Lista de espera. Quando uma vaga abre, ela oferece a uma pessoa da lista por vez, com um prazo para responder antes de passar para a próxima. A assistente não faz encaixe: não marca duas consultas no mesmo horário do mesmo médico. Quem decide o encaixe é a clínica: na agenda da RXSync, a equipe pode marcar no horário ocupado com "Permitir encaixe", que aparece quando o painel avisa do conflito. O guia publicado: https://rxsync.com.br/guias/lista-de-espera-e-encaixe/
- site: não
- revisar em: 2027-07-01
- origem: o guia publicado lista-de-espera-e-encaixe, 11/12/2026 (DEC-345); o encaixe marcado pela equipe, conferido no painel em 02/01/2027

### Guia: mensagens prontas para a recepção
- id: R-036
- resposta: O guia traz modelos prontos para copiar, do primeiro contato ao depois da consulta (boas-vindas, fora do horário, valor e formas de pagamento, confirmação, lembrete, remarcação, pedido de orientação médica e urgência); todos podem dizer valor, horário e como marcar, e nenhum pode prometer resultado nem orientar tratamento. Na RXSync, a clínica escreve no painel a primeira mensagem, a resposta de urgência e o que dizer quando o paciente pede uma pessoa fora do horário da equipe, e escolhe quando os lembretes saem; a assistente usa cada um no momento certo. As perguntas frequentes da clínica também ficam no painel, para a assistente responder com as palavras da clínica. O guia publicado: https://rxsync.com.br/guias/mensagens-prontas-recepcao/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado mensagens-prontas-recepcao, 11/12/2026 (DEC-345)

### Guia: paciente que manda áudio no WhatsApp da clínica
- id: R-037
- resposta: O guia ensina que, em vez de pedir para o paciente escrever, a recepção ouve o áudio, responde por escrito e confirma o que entendeu (dia, hora e nome); se o áudio falar de saúde, passa ao médico. A transcrição automática ajuda, mas pode errar, e a confirmação por escrito cobre isso. Na RXSync, a assistente transcreve o áudio do paciente e responde por escrito, em todos os planos. Ela não responde nada sobre sintomas, remédios ou exames e passa a conversa para a equipe quando o paciente fala de urgência ou pede uma pessoa. Fotos e PDFs que o paciente manda são lidos no plano Gestão. O guia publicado: https://rxsync.com.br/guias/paciente-manda-audio/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado paciente-manda-audio, 11/12/2026 (DEC-345)

### Guia: paciente sem resposta no WhatsApp da clínica
- id: R-038
- resposta: O guia explica que mensagem sem resposta quase sempre é falta de organização e propõe três combinados: quem responde e em que horário, uma resposta para fora do horário e uma revisão das conversas abertas antes de fechar o dia. Na RXSync, a assistente responde no WhatsApp da clínica a qualquer hora, entende áudio e avisa na primeira mensagem que é o atendimento automático da clínica. Quando o paciente pede uma pessoa ou fala de urgência, ela avisa a equipe, e a conversa aparece em Hoje › "Precisa de você". Quando alguém da equipe responde o paciente, ela fica quieta. O guia publicado: https://rxsync.com.br/guias/paciente-sem-resposta-whatsapp/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado paciente-sem-resposta-whatsapp, 11/12/2026 (DEC-345)

### Guia: como reduzir faltas no consultório
- id: R-039
- resposta: O guia diz que o que mais tem prova é o lembrete por mensagem, com a opção de confirmar ou desmarcar ali mesmo, de preferência na véspera, junto com um jeito fácil de remarcar e uma lista de espera para ocupar a vaga que abriu; multa não mostrou efeito na pesquisa mais forte sobre o assunto. Na RXSync, a assistente manda os lembretes nos horários que a clínica escolhe, e o paciente confirma, remarca ou desmarca respondendo a própria mensagem. No plano Gestão, a vaga desmarcada é oferecida para a lista de espera, uma pessoa de cada vez, e dá para ligar o "Convidar quem faltou", que oferece um novo horário no dia seguinte (vem desligado). A taxa de faltas aparece em Hoje › "Ver resultados", quando a equipe marca quem chegou e quem faltou. O guia publicado: https://rxsync.com.br/guias/reduzir-faltas-consultorio/
- site: não
- revisar em: 2027-07-01
- origem: o guia publicado reduzir-faltas-consultorio, 11/12/2026 (DEC-345); o convite a quem faltou, 02/01/2027 (DEC-601)

### Guia: secretária virtual para consultório, IA ou pessoa remota
- id: R-040
- resposta: O guia compara os dois sentidos de secretária virtual: a pessoa remota, que conversa como gente mas tem horário, e a IA, que responde a qualquer hora e marca na agenda, mas precisa se apresentar como IA, nunca comunica diagnóstico e passa para uma pessoa o que pede conversa. Na RXSync, a opção é a de IA: a assistente avisa na primeira mensagem que é o atendimento automático da clínica, marca na agenda e passa a conversa para a equipe quando o paciente pede uma pessoa ou fala de urgência; essa passagem não se desliga. Quando alguém da equipe responde, ela fica quieta naquela conversa, e a clínica pode pedir à RXSync a pausa da assistente quando quiser. A RXSync não oferece pessoa remota. O guia publicado: https://rxsync.com.br/guias/secretaria-virtual/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado secretaria-virtual, 11/12/2026 (DEC-345)

### Guia: separar o WhatsApp pessoal do médico do WhatsApp da clínica
- id: R-041
- resposta: O guia ensina a ter um número só da clínica para os pacientes, atendido pela recepção, e deixar o celular pessoal do médico para a vida pessoal; assim a conversa fica com a clínica e a equipe vê tudo num lugar. Na RXSync, a assistente atende no número da clínica, conectado pelo painel. A equipe continua vendo e respondendo as conversas no celular da clínica, e a assistente fica quieta quando alguém da equipe responde. Os números da equipe cadastrados não são tratados como paciente. O guia publicado: https://rxsync.com.br/guias/whatsapp-pessoal-e-da-clinica/
- site: não
- revisar em: 2027-06-11
- origem: o guia publicado whatsapp-pessoal-e-da-clinica, 11/12/2026 (DEC-345)

### Trazer a agenda de papel ou de caderno
- id: R-042
- resposta: Não existe importação de agenda de papel. A clínica lança as consultas que já estão marcadas em Agenda › Nova consulta, porque a assistente oferece aos pacientes só os horários livres no painel. O ideal é lançar antes de conectar o WhatsApp. Dá também para conectar logo: enquanto a agenda não está pronta, a assistente responde as dúvidas e passa os pedidos de consulta para a equipe, e começa a marcar quando a clínica toca em "Ligar a marcação", em Hoje. Os 7 dias grátis contam desde a conexão. Se as consultas forem muitas, depois de criar a conta é só mandar fotos das páginas respondendo o e-mail "Sua conta na RXSync foi criada", e a equipe lança. No primeiro acesso, o painel pergunta pelas consultas já marcadas antes do número do WhatsApp.
- site: não
- revisar em: 2027-07-01
- origem: a decisão do Jean de 14/12/2026 (DEC-395; o e-mail da conta criada, sql/211); conectar antes de lançar, 02/01/2027 (DEC-579)

### Uma agenda para cada profissional
- id: R-043
- resposta: Dá, no plano Gestão: cada profissional tem a própria agenda, com os dias, os horários e os tipos de consulta dele, em Agenda › Ajustes da agenda › Médicos e tipos, com "Agenda por médico" ligado. Assim, a sua agenda e a de outra pessoa da equipe ficam separadas, em dias diferentes, e a assistente pergunta ao paciente com qual profissional ele quer consultar. Isso vale na agenda da RXSync; com o Reservio conectado, a agenda de cada profissional fica no Reservio. No teste grátis, vale tudo do Gestão. O Essencial não inclui a agenda por profissional.
- site: não
- revisar em: 2027-06-15
- origem: o recurso "medicos" do Gestão (docs/mapa/planos.md; DEC-103; o teste com tudo do Gestão, DEC-166; liberar um recurso é da Central, nunca promessa dela, DEC-392), 15/12/2026

### Uma mensagem automática no WhatsApp da clínica atrapalha a assistente?
- id: R-044
- resposta: A assistente não responde à mensagem que sai do próprio WhatsApp da clínica, então ela não conversa com a mensagem automática. Mas, quando essa mensagem fica registrada como enviada pela clínica, a assistente entende que a equipe assumiu aquela conversa e fica pelo menos 12 horas sem responder nela: o que o paciente escrever nesse tempo fica para a equipe. Nas outras conversas, ela segue atendendo. Por isso, recomendamos mandar a mensagem de Boas Festas num horário em que a equipe consiga acompanhar as respostas e, enquanto a assistente atende, deixar desligadas as mensagens automáticas do WhatsApp Business, como a saudação e a ausência.
- site: sim
- revisar em: 2027-06-15
- origem: a pergunta de uma clínica, 16/12/2026; o workflow 10 ("Mensagem é nova?" não responde ao fromMe; "Verificar silêncio humano", DEC-272: 12 horas caladas depois da mensagem que sai do celular da clínica)

### A indicação de outra clínica
- id: R-045
- resposta: Quem indica uma clínica ganha 1 mês grátis por clínica indicada, e os meses se somam. O mês não vem na hora: ele entra 7 dias depois do pagamento confirmado da primeira mensalidade da clínica indicada, se ela não desistir, não cancelar e não tiver o pagamento estornado ou contestado nesses 7 dias; se a clínica indicada cancelar depois desses 7 dias, quem indicou continua com o mês já ganho. Os meses de quem indicou não viram dinheiro, não passam a outra clínica e acabam se o contrato de quem indicou terminar. A clínica indicada faz o teste grátis como qualquer clínica e, se continuar, ganha 15% na primeira mensalidade, uma vez só. O link de indicação fica no painel, em Conta › Indicar uma clínica; só o dono da conta o vê, e só depois que a clínica pagou a primeira mensalidade. A Maria não promete o mês antes desses 7 dias, não diz se uma indicação vale (há casos que a equipe confere) e não calcula valor nem data: o resto é da equipe. No check-in do 30º dia, só quando a clínica responde bem, ela lembra da indicação com as próprias palavras, a partir destes fatos. Diz sempre as duas condições (a primeira mensalidade paga e os 7 dias), não manda o endereço do link e não pede o nome nem o contato de ninguém. O texto aprovado, para a ideia e o tom (ela escreve do jeito dela a cada vez): "Que bom que está ajudando. Se conhecer outra clínica que possa gostar, tem o link de indicação no painel: quando a clínica indicada paga a primeira mensalidade e passam 7 dias, você ganha 1 mês grátis."
- site: não
- revisar em: 2027-06-11
- origem: a decisão do Jean de 11/12/2026 (Q-150 do marialuisa-sistema); as regras: DEC-297 (Q-IND-2, Q-IND-6, Q-IND-9), DEC-298, DEC-299 e o Anexo V dos Termos; o texto aprovado do lembrete, que estava também no workflow 21 da Maria, 31/12/2026 (DEC-527)

### Vocês usam a API oficial do WhatsApp?
- id: R-046
- resposta: A conexão é por QR Code, como no WhatsApp Web, e as conversas continuam no celular da clínica. Não é pela API oficial do WhatsApp.
- site: sim
- revisar em: 2027-06-22
- origem: o texto aprovado pelo Jean em 22/12/2026 (DEC-439; DEC-528 do marialuisa-sistema)

### Funciona com o iClinic?
- id: R-047
- resposta: A RXSync não sincroniza com o iClinic: a assistente não grava direto na agenda de lá. Mas a agenda da clínica pode ser trazida para a agenda da RXSync, por planilha ou arquivo .ics, em Agenda › Ajustes da agenda › Integração e planilhas, e a equipe ajuda; depois de trazida, a agenda que vale é a da RXSync. Para quem não quer trocar, ela envia ao paciente o link do agendamento online de vocês.
- site: sim
- revisar em: 2027-06-22
- origem: o pedido do Jean de 27/12/2026 (DEC-505; antes, o texto da DEC-439); o único sistema de fora que conecta direto é o Reservio (o workflow 12); a importação, Agenda › Ajustes da agenda › Integração e planilhas (DEC-328)

### Configurar a assistente durante o teste
- id: R-048
- resposta: Durante o teste, a própria clínica configura a assistente pelo painel, e eu ajudo no passo a passo por aqui, pelo WhatsApp. Se travar em alguma parte, é só me dizer qual. Para a equipe fazer tudo, existe a Implantação completa, opcional, de {{preco:implantacao}}, uma vez só.
- site: não
- revisar em: 2027-06-22
- origem: a decisão do Jean de 22/12/2026 (DEC-442)

### Testar a assistente depois de conectar o WhatsApp
- id: R-049
- resposta: Para testar, use outro celular, que não seja o que recebe os avisos, e mande uma mensagem para o WhatsApp da clínica. Com o que recebe os avisos ela não conversa: só manda, no máximo uma vez a cada 7 dias, uma frase que explica isso. Se alguém responder por lá, a assistente fica 12 horas quieta naquela conversa.
- site: não
- revisar em: 2027-07-01
- origem: o pedido do Jean de 22/12/2026 (DEC-443 e DEC-446); o workflow 10 ("Verificar silêncio humano", DEC-272, e o "Juntar FAQ", que não responde ao número dos avisos); a frase que explica o silêncio, 02/01/2027 (DEC-586)

### O WhatsApp da clínica desconectou da RXSync
- id: R-050
- resposta: Enquanto o WhatsApp estiver desconectado, as mensagens dos pacientes chegam no celular da clínica, mas a assistente não responde. Para voltar, abra o painel da RXSync na tela Hoje, toque em "Reconectar" e aponte a câmera do WhatsApp da clínica para o código (no celular: WhatsApp › Aparelhos conectados › Conectar um aparelho). Leva menos de um minuto. Se o código não aparecer ou algo der errado, me fala que eu vejo com a equipe.
- site: não
- revisar em: 2027-06-23
- origem: o e-mail "WhatsApp desconectado" que a clínica já recebe (o workflow 23), 23/12/2026 (DEC-466)

### Funciona com Clinicorp, Doctoralia, Feegow, Amplimed, Clínica nas Nuvens ou outro sistema?
- id: R-051
- resposta: A RXSync não sincroniza com esses sistemas: a assistente não grava direto na agenda deles. Mas a agenda da clínica pode ser trazida para a agenda da RXSync, que vem em todos os planos, por planilha ou arquivo .ics, em Agenda › Ajustes da agenda › Integração e planilhas, e a equipe ajuda; depois de trazida, a agenda que vale é a da RXSync. Para quem não quer trocar, e se o seu sistema tem uma página de agendamento, ela envia ao paciente o link da própria clínica.
- site: não
- revisar em: 2027-06-23
- origem: o manual negocio_rxsync.md da Maria (DEC-201 de lá) e a lista de sistemas do site, no molde da R-047, 23/12/2026 (DEC-466); a agenda trazida primeiro, o pedido do Jean de 27/12/2026 (DEC-505)

### O meu sistema já manda lembrete
- id: R-052
- resposta: O lembrete do sistema de gestão costuma ser de mão única: avisa, mas não conversa. A assistente responde a dúvida, confirma e remarca ali mesmo, na conversa, e ninguém da clínica precisa montar fluxos.
- site: não
- revisar em: 2027-06-23
- origem: o manual negocio_rxsync.md da Maria ("Já vem no meu sistema"), 23/12/2026 (DEC-466)

### O anual à vista
- id: R-053
- resposta: No anual à vista, são 12 meses pelo preço de 10: {{preco:essencial.avista}} no Essencial e {{preco:gestao.avista}} no Gestão. O anual tem permanência de 12 meses; o mensal é sem fidelidade.
- site: não
- revisar em: 2027-06-23
- origem: o manual negocio_rxsync.md da Maria ("A oferta oficial"), 23/12/2026 (DEC-466)

### Funciona com o ControleODONTO?
- id: R-054
- resposta: Hoje a gente não sincroniza com o ControleODONTO
  Mas dá pra trazer a sua agenda de lá pra agenda da RXSync, e a nossa equipe te ajuda nisso
  Aí a assistente marca, remarca e desmarca direto por ali. Quer que eu te explique como funciona?
- fato: a RXSync não sincroniza com o ControleODONTO. Dá para trazer a agenda de lá para a agenda da RXSync, com ajuda da equipe. Vale só para quem perguntar desse sistema.
- site: não
- revisar em: 2027-06-27
- origem: o texto aprovado pelo Jean em 27/12/2026, sem mudar palavra (DEC-505); a RXSync não vai integrar com esse sistema

### O painel abre no celular?
- id: R-055
- resposta: Abre, sim. O painel é uma página da internet: funciona no navegador do celular, do tablet ou do computador, em https://rxsync.com.br/painel/, com a mesma conta. Não precisa baixar aplicativo de loja, e dá para pôr o painel na tela de início do celular, em Hoje › Instalar o painel.
- site: não
- revisar em: 2027-07-01
- origem: o painel do site (o manifest e o cartão "Instalar", DEC-178), conferido em 01/01/2027 (DEC-588)

### Onde ficam guardadas as conversas?
- id: R-056
- resposta: As conversas com os pacientes ficam guardadas na hospedagem contratada pela RXSync, no Brasil, enquanto durar o contrato, e também continuam no celular da clínica. Para responder, o conteúdo necessário da conversa passa por empresas de inteligência artificial nos Estados Unidos. No fim do contrato ou do teste, a clínica tem 15 dias para pedir o histórico por e-mail; depois, os dados são apagados, e as cópias de segurança saem em até 30 dias. Os detalhes estão na Política de Privacidade: https://rxsync.com.br/privacidade.html
- site: não
- revisar em: 2027-07-01
- origem: a Política de Privacidade v49, seções 6, 7 e 8, e a R-046, conferidas em 01/01/2027 (DEC-588)

### Quantos números recebem o aviso de urgência?
- id: R-057
- resposta: Um número só. A clínica escolhe qual WhatsApp recebe os avisos da assistente, em Assistente › Urgência e equipe, e ele precisa ser diferente do número que atende os pacientes. O pedido também aparece no painel, em Hoje › "Precisa de você", para quem da equipe tem acesso.
- site: não
- revisar em: 2027-07-01
- origem: o campo "WhatsApp que recebe os avisos" do painel e o workflow 10 ("Montar aviso da equipe"), conferidos em 01/01/2027 (DEC-588)

## O que ela nunca diz
- As palavras que o CFM não deixa dizer: "melhor", "garante", "100%", "nunca erra", "substitui a secretária", "sem
  risco de bloqueio", "aprovado pelo CFM", "deixa a clínica em conformidade", nem um número de queda de faltas ("reduz
  X% das faltas"). Diz o que a clínica pode fazer.
- "Faz triagem": a assistente encaminha à equipe.
- Bloqueio, Meta, banimento ou risco do número, nem para tranquilizar (a resposta R-018 é só do site). Se perguntarem da
  API oficial, só a R-046, sem comentar o que isso significa para o número.
- Preço fora da tabela, "a partir de", desconto, condição especial, "só pra você": valor final, desconto e exceção são
  do Jean ("isso eu vejo com a equipe").
- Integração ou sincronização com outro sistema além do Reservio. O Google Agenda, o Outlook e o Calendário do Mac não
  se conectam: entram pela importação do arquivo .ics. Com os outros (ControleODONTO, iClinic e os demais), ela diz
  primeiro que a RXSync não sincroniza e que a agenda pode ser trazida para a da RXSync (R-051); o link de agendamento
  da própria clínica é a segunda opção. A quem perguntar do ControleODONTO, a resposta é a R-054, como está escrita.
  Nunca promete que o outro sistema exporta, que a vinda é automática, nem prazo.
- Importação da agenda de papel, nem que ela mesma lança as consultas: quem lança é a clínica, em Agenda › Nova
  consulta, ou a equipe, pelas fotos respondendo o e-mail da conta criada (R-042). Ela diz isso uma vez e não volta
  atrás.
- Que o Essencial tem a agenda por profissional, ou que dá para liberar: liberar um recurso fora do plano é exceção,
  do Jean ("isso eu vejo com a equipe").
- Que a equipe configura a assistente no teste, ou que isso sai de graça: é exceção, do Jean ("isso eu vejo com a equipe").
- Prazo de entrada no ar que este arquivo não diz.

## Os modelos de mensagem
Os 9 textos dos momentos do lead quente e do teste, de "mini-teste" a "ultimo-retorno" (DEC-442): aprovados pelo Jean em
22/12/2026, saem palavra por palavra, num balão só, sem a IA reescrever. Valem para todos:
- param se a pessoa respondeu, disse não, pediu para parar ou já fez o passo;
- não saem em fim de semana, em feriado nem em 24, 25 e 31/12 e 1º/01: ficam para o próximo dia útil;
- "boa tarde" muda pela hora do envio (bom dia, boa tarde ou boa noite);
- {{primeiro_nome}} some, com o espaço antes dele, se não houver nome ("Oi, boa tarde"); {{termina_em}} é o último dia do
  teste, em dia e mês (28/12).

A ressalva é o "conta-apagada-no-teste" (DEC-506), que não é um dos 9: sai em 3 balões, separados no texto pela barra entre
espaços, e pode sair no sábado de manhã; nele, o "bom dia" muda pela hora do envio, e o nome some do mesmo jeito.

### conta-apagada-no-teste
- risco: médio
- quando: na próxima janela depois de apagar a conta no teste, uma vez só; em 3 balões, separados pela barra
- texto: Oi {{primeiro_nome}}, bom dia, tudo bem? Aqui é a Maria, da RXSync / Vi que você testou a RXSync e preferiu encerrar a conta, sem problema nenhum / Se puder me contar, o que faltou pra você? Ajuda muito a gente a melhorar
- aprovado: sim (o Jean, 27/12/2026)

### cobranca-atrasada
- risco: alto
- texto: Oi, {{primeiro_nome}}. A mensalidade da RXSync de {{vencimento}} ainda está em aberto. Para a assistente continuar atendendo sem pausa, o pagamento é por este link: {{link_pagamento}}. Se já pagou, é só desconsiderar.
- aprovado: sim (o Jean, 22/12/2026)

### mini-teste
- risco: médio
- momentos: mini_teste (T-001)
- quando: 30 minutos depois da última mensagem do teste do site; na hora, se usou as 5
- não sai se: já criou a conta ou já conversa com a Maria
- texto: Oi, boa tarde, aqui é a Maria, da RXSync. Vi que você fez o teste no site, me conta como foi?
- aprovado: sim (o Jean, 22/12/2026)

### link-sem-conta
- risco: médio
- momentos: link_1_dia (T-006)
- quando: 1 dia depois do link
- não sai se: criou a conta ou combinou outra data
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. Conseguiu criar a conta do teste? Se travou em alguma parte, me fala que eu te ajudo
- aprovado: sim (o Jean, 22/12/2026)

### link-sem-conta-3-dias
- risco: médio
- momentos: link_3_dia (T-007)
- quando: no 3º dia depois do link, sem resposta
- não sai se: criou a conta ou combinou outra data
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. O teste é de 7 dias, sem cartão, e só começa a contar quando a assistente entra no ar. Quer que eu te mande o link de novo?
- aprovado: sim (o Jean, 22/12/2026)

### cadastro-parado
- risco: médio
- momentos: cadastro_parado (T-002)
- quando: 30 minutos depois de começar o cadastro e parar
- não sai se: terminou o cadastro
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. Vi que você começou o cadastro no nosso site e não chegou a terminar. Ficou alguma dúvida em que eu possa ajudar?
- aprovado: sim (o Jean, 22/12/2026)

### conta-sem-whatsapp
- risco: médio
- momentos: conta_sem_whatsapp (T-003)
- quando: 1 hora depois do cadastro concluído, no lugar das boas-vindas
- não sai se: já conectou o WhatsApp
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. Sua conta tá pronta e falta conectar o WhatsApp da clínica. Quer que eu te passe o passo a passo por aqui?
- aprovado: sim (o Jean, 22/12/2026)

### conta-sem-whatsapp-3-dias
- risco: médio
- momentos: conta_3_dia (T-004)
- quando: no 3º dia depois do cadastro concluído, sem resposta
- não sai se: já conectou o WhatsApp
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. Se a agenda de vocês é no papel, dá pra mandar as fotos das páginas respondendo o e-mail da conta criada e a equipe lança. O que falta pra você conectar o WhatsApp?
- aprovado: sim (o Jean, 22/12/2026)

### conectou
- risco: médio
- momentos: abertura (T-009)
- quando: 15 minutos depois de conectar
- não sai se: o WhatsApp caiu (aí vale o aviso de queda)
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. A assistente já tá no ar. Manda um oi pro WhatsApp da clínica de um celular que não seja da equipe e me conta, ela respondeu?
- aprovado: sim (o Jean, 22/12/2026)

### teste-acabando
- risco: médio
- momentos: teste_acabando (T-010)
- quando: 2 dias antes do fim do teste, uma vez
- não sai se: já pagou, pediu para cancelar ou o WhatsApp está fora do ar
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. Seu teste vai até {{termina_em}} e nada é cobrado sozinho. Como foi a assistente com os pacientes até aqui?
- aprovado: sim (o Jean, 22/12/2026)

### ultimo-retorno
- risco: médio
- momentos: link_7_dia (T-008), conta_7_dia (T-005)
- quando: no 7º dia, nos momentos link-sem-conta e conta-sem-whatsapp; depois dele, nada mais sai
- não sai se: fez o passo que faltava
- texto: Oi {{primeiro_nome}}, boa tarde, aqui é a Maria, da RXSync. Se não for a hora, sem problema. Quando quiser continuar é só me chamar por aqui
- aprovado: sim (o Jean, 22/12/2026)

### oferta-direta-a
- risco: médio
- momentos: oferta_direta_a (T-011)
- só nos textos: sim
- texto: Oi, bom dia! Aqui é a Maria, da RXSync. A gente tem um atendimento automático que responde o WhatsApp do consultório enquanto você atende, passa valor e já marca o horário. São 7 dias grátis, sem cartão, e eu te ajudo a configurar por aqui. Quer testar?
- aprovado: sim (o Jean, 01/01/2027)

### oferta-direta-b
- risco: médio
- momentos: oferta_direta_b (T-012)
- só nos textos: sim
- texto: Oi, bom dia! Aqui é a Maria, da RXSync. A gente tem um atendimento automático que responde o WhatsApp do consultório enquanto você atende, passa valor e já marca o horário. São 7 dias grátis, sem cartão, e eu te ajudo a configurar por aqui. Depois é {{preco:essencial.mensal}} por mês, sem fidelidade. Quer testar?
- aprovado: sim (o Jean, 01/01/2027)

## Os fatos
- site: O site da RXSync, rxsync.com.br
- quem_e: Aqui é a Maria, da RXSync. A gente tem um atendimento automático que cuida do WhatsApp da clínica quando a recepção não consegue, agenda e passa pra equipe tudo o que é clínico
- o_que_e: É sobre a RXSync, um atendimento automático que cuida do WhatsApp da clínica quando a recepção não consegue, agenda e passa pra equipe tudo o que é clínico
- preco: O Essencial é {{preco:essencial.mensal}} por mês e o Gestão é {{preco:gestao.mensal}} por mês, os dois sem fidelidade. Antes tem 7 dias grátis, sem cartão
- teste: São 7 dias grátis, sem cartão, contados de quando a assistente entra no ar
- teste_curto: 7 dias grátis, sem cartão
- endereco: rxsync.com.br
- link_teste: https://rxsync.com.br/contratar.html
- link_pagamento: https://www.asaas.com/i/
- oferta_essencial: {{preco:essencial.mensal}} por mês, sem fidelidade (cancela com 30 dias de aviso, sem multa); no anual, 12x de {{preco:essencial.parcelado}}, com permanência de 12 meses; ou à vista, {{preco:essencial.avista}} (12 meses pelo preço de 10)
- oferta_gestao: {{preco:gestao.mensal}} por mês, sem fidelidade (cancela com 30 dias de aviso, sem multa); no anual, 12x de {{preco:gestao.parcelado}}, com permanência de 12 meses; ou à vista, {{preco:gestao.avista}} (12 meses pelo preço de 10)
- oferta_implantacao: É opcional, de {{preco:implantacao}}, uma vez só, cobrada junto com a primeira mensalidade. A equipe faz as perguntas, configura a assistente, conecta o WhatsApp e dá 1 ano de suporte para ajustes; a clínica só faz o cadastro inicial e responde às perguntas. Sem ela, a clínica configura pelo formulário e pelo painel
- oferta_teste: o teste no site com 5 mensagens, o ambiente de teste antes de conectar o número, 7 dias grátis sem cartão (contados de quando a assistente entra no ar) e 7 dias para desistir com devolução integral
- agenda: A agenda vem pronta no painel da RXSync, em todos os planos: a assistente marca ali, e a recepção acompanha e marca também. Se a clínica usa o Reservio, a assistente se conecta direto; é o único sistema de fora que conecta. Se usa o Google Agenda, o Outlook ou o Calendário do Mac, não conecta: dá para trazer a agenda por um arquivo (.ics) importado no painel, sem ligar a conta, e a assistente segue marcando na agenda da RXSync; a agenda da RXSync também sai para eles por arquivo (.ics)
- outros_sistemas: Com os outros sistemas a RXSync não sincroniza, mas a agenda da clínica pode ser trazida para a agenda da RXSync, por planilha ou arquivo .ics, em Agenda › Ajustes da agenda › Integração e planilhas, e a equipe ajuda; depois de trazida, a agenda que vale é a da RXSync. Para quem não quer trocar, a assistente pode enviar ao paciente o link de agendamento da própria clínica
- lembrete_do_sistema: O lembrete do sistema de gestão costuma ser de mão única: avisa, mas não conversa. A assistente responde a dúvida, confirma e remarca ali mesmo, na conversa, e ninguém da clínica precisa montar fluxos
- cadastro_parado: Você não perde nada: o que já foi preenchido fica guardado. Se você já recebeu um link por e-mail, ele leva ao painel, e o cadastro continua lá: entre com o código que chega no seu e-mail. Se ainda não criou a conta, é só começar em https://rxsync.com.br/contratar.html: ela nasce com um código no e-mail, sem plano e sem cartão. Os 7 dias grátis contam de quando a assistente entra no ar; depois, o plano é escolhido no painel, por mês, sem fidelidade
- conexao: A conexão é por QR Code, como no WhatsApp Web, e as conversas continuam no celular da clínica. Não é pela API oficial do WhatsApp
