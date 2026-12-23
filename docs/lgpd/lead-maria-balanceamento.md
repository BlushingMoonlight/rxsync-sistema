# Teste de balanceamento: o andamento do contato da Maria com o lead (RASCUNHO)

> **Rascunho para o Jean (encarregado e formado em Direito).** Não é parecer jurídico. É o teste de balanceamento do
> legítimo interesse da operação C17 ([controladora.md](controladora.md); DEC-341), no modelo do guia da ANPD sobre
> legítimo interesse (fev/2024: finalidade, necessidade, balanceamento e salvaguardas), como o da
> [retomada](retomada-balanceamento.md). Escrito em 11/12/2026.

## O tratamento

- **O que é:** a Maria conta à RXSync o que aconteceu no contato com cada lead que a RXSync mandou a ela (o
  `lead.atualizado`: `conversa_abriu`, `respondeu`, `pediu_link`, `virou_teste` ou `sem_interesse`). Workflow 48,
  `sql/182`.
- **De quem:** quem deixou o contato no site e foi mandado à Maria (o cadastro, o teste ao vivo, o pedido de
  demonstração ou o chat do site). Outro código é recusado (404).
- **Dados:** a situação, a hora e o código do pedido; nada da conversa (o corpo recebido fica só como SHA-256, para
  conferir o reenvio). Disso resulta a situação do lead na Central (a marca da Maria na `leads_marcas`: "Em conversa"
  ou encerrado como "Não quis", com os códigos do pedido).
- **Prazos:** o evento, 90 dias; a marca, até 12 meses ou até o pedido ser apagado no prazo dele (Política v37, seção 8).

## 1. Finalidade legítima

- **Base:** o legítimo interesse (LGPD, art. 7º, IX, e art. 10, I): o interesse da RXSync em acompanhar, num lugar só,
  o contato que a própria pessoa pediu pelo site, para a equipe saber em que ponto ele está e não tratar como "Sem
  resposta" quem já está conversando ou já disse que não quer.
- **Situação concreta:** o pedido de contato é recente e feito pela própria pessoa; o tratamento acompanha esse pedido.

## 2. Necessidade

- Só a situação, a hora e o código; nenhum texto da conversa, nome, telefone ou e-mail novo.
- Um tipo de evento só, com cinco situações fechadas; o "saiu" continua pelo `pessoa.saiu`, sem porta dupla.
- Sem o andamento, a equipe teria de perguntar à Maria lead a lead, ou ler as conversas, o que trataria mais dados.

## 3. Balanceamento (a expectativa da pessoa e os riscos)

- **Expectativa legítima:** quem pede contato a uma empresa espera que ela saiba se o contato aconteceu e como terminou.
  Fica dentro do mesmo contexto (a RXSync e a assistente dela).
- **Risco:** baixo. Não há dado sensível, nem decisão automatizada com efeito sobre a pessoa: a marca só muda a lista
  da Central. O "Não quis" não gera nenhum envio; o que para os envios é o "pare" (o `pessoa.saiu`).
- **Ponto de atenção:** a marca fica até 12 meses, mais que o evento (90 dias). É o prazo das marcas do Jean (sql/124);
  some antes se o pedido for apagado no prazo dele.

## 4. Salvaguardas

- **Transparência:** a Política v37 diz o que chega, para quê, a base e os dois prazos (seções 3, 5 e 8).
- **Oposição:** o "pare" à Maria encerra os contatos dela e chega à RXSync; o pedido pelo canal da Política (seção 11)
  vale também para a marca.
- **Segurança:** a chave da Maria só em SHA-256; o limite de 120 eventos por minuto; o 48 não guarda execuções.
- **Nasceu desligado** (a chave `maria_lead_atualizado` vazia, só por SQL num PR) e ligou pelo `sql/185`, depois do
  envio da Maria e com a Política v37 em vigor.

## Conclusão sugerida (a decidir pelo Jean)

O legítimo interesse se sustenta: o dado é mínimo (situação, hora e código), acompanha um contato que a própria pessoa
pediu, não tem a conversa nem dado sensível e não decide nada sobre a pessoa. Ponto para o Jean olhar: se a marca da
Maria deve ficar 12 meses, como as do Jean, ou sair com o evento, em 90 dias (hoje fica 12 meses, e a Política v37 diz
isso).

## O CRM dos leads (DEC-485 e DEC-486, 23/12/2026)

- **O que muda:** além da situação e da hora, entram o assunto (de lista fechada), a próxima ação com a data, por que a pessoa não quis e o preço
  combinado. Nada disso é o texto da conversa.
- **Necessidade:** sem a próxima ação e a data, a pessoa recebe duas mensagens iguais ou nenhuma. O nome de quem veio pelo site não é copiado; o
  telefone fica na coluna `chave`, para juntar a pessoa, e sai com a linha.
- **Expectativa e risco:** é o acompanhamento do contato que a pessoa pediu. O preço e a nota são os pontos sensíveis: ficam na RXSync, e a nota
  nunca vai à Maria.
- **Salvaguardas:** o "pare" passa a apagar os dados, e não só a parar os envios; o prazo de 6 meses do último contato; as chaves separadas.
- **Quem a Maria procurou é outro caso:** a pessoa não pediu o contato. A porta (`crm_procurados`) só abriu com a Política v43, que conta isso, e
  com o teste próprio, abaixo (DEC-487).
- **A `crm_maria` ligou com a Política v43** (`sql/276`), que conta também o assunto, a próxima ação e o motivo. A v42 listava só cinco situações
  (escreveu, respondeu, pediu o link, criou a conta, não quer).

## Quem a RXSync procura (DEC-487, com a Política v43)

- **Finalidade:** oferecer um produto feito para clínicas a uma clínica, pelo número que ela publicou para ser chamada.
- **Necessidade:** só o nome, o número comercial, a cidade, a especialidade, o andamento e a nota curta da equipe, que a Política conta. Nada do que a
  Maria pesquisou sobre a clínica, nada da conversa. Sem guardar o contato feito, a mesma clínica seria chamada duas vezes.
- **Expectativa:** menor que a de quem pediu contato: a clínica publicou o número para os pacientes. Por isso poucas mensagens, a RXSync dita na
  primeira e a saída fácil.
- **Risco:** baixo a médio. O número pode ser de uma pessoa, e receber oferta incomoda. O dado é profissional, não é sensível, e ninguém decide nada
  sobre a pessoa com ele.
- **Salvaguardas:** a Política diz antes; o "pare" apaga na hora e bloqueia para sempre por um código que não deixa ler o número; 6 meses depois do
  último contato, tudo sai; a pausa e os limites de envio são travas da Maria.
- **Conclusão** (o Jean aprovou a Política v43, com esta base legal, em 23/12/2026): o legítimo interesse se sustenta com essas salvaguardas, e não sem elas.
