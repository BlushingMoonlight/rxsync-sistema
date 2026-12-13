# Teste de balanceamento: a retomada do cadastro por e-mail (RASCUNHO)

> **Rascunho para o Jean (encarregado e formado em Direito).** Não é parecer jurídico. É o teste de balanceamento do
> legítimo interesse que o plano do cadastro progressivo pede no CP-6 (`docs/planos/2026-12-05-cadastro-progressivo.md`,
> seção 5; DEC-263, DEC-265 e DEC-303), no modelo do guia da ANPD sobre legítimo interesse (fev/2024: finalidade,
> necessidade, balanceamento e salvaguardas). Escrito em 07/12/2026.

## O tratamento

- **O que é:** o e-mail que lembra o cadastro que parou no meio (o criar a conta do `contratar.html`, "Sobre a clínica"
  ou "Conectar o WhatsApp" no painel), com o link que volta ao ponto onde a pessoa parou. Workflow 47, `sql/153`.
- **Quem recebe:** quem começou o cadastro e deu o e-mail (o código do criar a conta, o aceite ou o cadastro antigo),
  fora a clínica interna, o que já está no ar e quem disse que não quer receber.
- **Quanto:** contado por cadastro, somando antes e depois de criar a conta: a quem tem WhatsApp válido, **um e-mail
  só**, junto do 1º contato da Maria (1 hora depois do começo). A quem não tem, o e-mail faz a cadência: 1 hora; às 9h
  do dia útil seguinte; e às 9h do 4º dia corrido ou, se ele não for dia útil, do dia útil seguinte. No máximo 3, todos
  em até 5 dias do primeiro, com 12 horas entre um e outro; a 2ª e a 3ª só em dia útil, das 9h às 21h (fora disso,
  esperam as 9h do dia útil seguinte). Começo: o último código pedido (antes da conta) ou o aceite (depois); o cadastro
  antigo conta do dia em que a retomada ligou e fica de fora depois de 30 dias.
- **Dados usados:** o e-mail, o nome da clínica (quando há) e o passo em que parou. Nada novo é coletado. Fica gravado:
  cada envio (sem o texto), o resumo (SHA-256) do link e, de quem pediu para parar, só o resumo do e-mail.

## 1. Finalidade legítima

- **Duas bases, como a Política v33 diz (Q-CP-6, DEC-265):** para quem começou o cadastro, os **procedimentos
  preliminares do contrato a pedido do titular** (LGPD, art. 7º, V): a pessoa pediu a conta e o e-mail serve para ela
  terminar o que começou. Para o contexto do teste ao vivo e do pedido de demonstração que levaram ao cadastro, e para a
  2ª e a 3ª vez a quem não tem WhatsApp, o **legítimo interesse** (art. 7º, IX, e art. 10): o interesse da RXSync em
  concluir a contratação que a própria pessoa começou.
- **Situação concreta:** a pessoa deu o e-mail há poucas horas ou dias, dentro do mesmo contexto (o cadastro na RXSync).

## 2. Necessidade

- Só o e-mail que a pessoa já deu e o passo em que parou; nenhum dado de outra fonte.
- Um e-mail só a quem a Maria já vai chamar pelo WhatsApp (não soma contatos à cadência dela, DEC-263).
- Sem o e-mail, quem não tem WhatsApp válido não tem como voltar ao ponto em que parou.

## 3. Balanceamento (a expectativa da pessoa e os riscos)

- **Expectativa legítima:** relação recente e direta (ela mesma começou o cadastro), contexto igual, assunto igual. Um
  lembrete curto do cadastro que ela começou é o que se espera de um serviço que se contrata pela internet.
- **Risco:** incômodo e sensação de insistência. Mitigado pelo teto (no máximo 3 em 5 dias, depois para) e pelo "não
  quero receber" em todo e-mail.
- **Dado sensível:** nenhum. Não há dado de paciente nem de saúde na retomada.
- **Quem está em conversa com a Maria:** antes de cada e-mail, a RXSync pergunta à Maria (a API dela) pelo código do
  cadastro e, se ela não acha e há WhatsApp válido, pelo WhatsApp; o e-mail nunca vai à consulta. O e-mail só sai se a
  Maria não conhece a pessoa, ou se a conhece, a pessoa não parou, ainda está no começo (`a_contatar`, `contatado` ou
  `sem_resposta`) e o último contato tem mais de 72 horas. Qualquer outra etapa, uma etapa nova que a RXSync não
  conhece e a consulta que falha não mandam. **Sem a consulta ligada, nenhum e-mail sai** (DEC-303). Assim, a pessoa
  não recebe o e-mail e a Maria ao mesmo tempo, nem depois de ter dito "pare" a ela.

## 4. Salvaguardas

- **"Não quero receber" em todo e-mail**, de duas formas: o link no rodapé (a página `parar-de-receber.html`, que só
  vale no botão, para um leitor de e-mail não tirar ninguém da lista sozinho) e o cabeçalho `List-Unsubscribe` de um
  toque, que o Gmail e outros mostram ao lado do remetente. Vale **na hora e para sempre**: guarda-se só o resumo
  (SHA-256) do e-mail, nada mais. O "pare" dito à Maria também vale para o e-mail, de dois jeitos: o aviso dela de que
  a pessoa saiu (o 46) grava na hora o resumo do e-mail dela no "não quero receber" (um cadastro novo com o mesmo
  e-mail e outro telefone não recebe nada), e a consulta antes de cada e-mail, que devolve "parou",
  grava o "não quero receber" para sempre.
- **O que vai à Maria:** na conta sem WhatsApp conectado (o `onboarding.parado` da etapa "Conectar o WhatsApp", contrato
  do `sql/135`, sem mudança), o nome, o WhatsApp e o e-mail do responsável e o nome da clínica, como em todo aviso
  `onboarding.parado`; a Política v33 diz isso.
- **Prazos:** o cadastro que parou antes de criar a conta tem os dados pessoais apagados 30 dias depois do último
  contato, pelo e-mail da retomada ou pelo WhatsApp (a Maria), como a seção 8 da Política diz (Q-CP-3, DEC-265; a
  `rx_retomada_limpar`); os links valem 60 dias; o registro dos envios, 12 meses.
- **Transparência:** a Política v33, seção 5 (o que é coletado e para quê), seção 8 (o prazo) e o "não quero receber".
- **Falha avisada:** a consulta ou o Resend que falham 3 vezes numa hora geram o "Notificar (retomada)" (pelo 02, sem
  dado pessoal, um aviso a cada 3 horas).
- **Nasce desligada** (as chaves `retomada_email` e `retomada_consulta_maria`, só por SQL): liga por PR, depois do ok
  do Jean a este teste. O aviso à Maria da conta sem WhatsApp (`retomada_maria_conectar`) foi ligado no `sql/191` (DEC-348).

## Conclusão sugerida (a decidir pelo Jean)

O legítimo interesse se sustenta para a retomada por e-mail como está desenhada: relação recente, contexto igual, um
e-mail só a quem a Maria já chama, a cadência curta só a quem não tem WhatsApp, o teto por cadastro, o "não quero
receber" de um toque e a consulta à Maria antes, sem a qual nada sai. Pontos para o Jean olhar: o texto da Política v33 (seção 5) e se a 2ª e a 3ª vez a quem não tem
WhatsApp ficam (a alternativa é um e-mail só a todos).
