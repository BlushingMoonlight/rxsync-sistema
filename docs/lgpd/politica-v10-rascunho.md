# Política de Privacidade v10: registro do que foi publicado

> **PUBLICADA em 15/10/2026** (`rxsync` #47, vigente a partir de 15/10/2026), com o escopo amplo e os ajustes da revisão
> do Jean e do revisor (DEC-083). Revisão jurídica: não feita. O texto oficial é o da `privacidade.html` do site; este
> arquivo guarda o que mudou e por quê. Abaixo, o rascunho de antes da revisão, como estava, com as diferenças em
> "Revisão de 15/10/2026".

## Revisão de 15/10/2026 (o que mudou do rascunho para o publicado)

1. **Escopo amplo** em todas as seções (resumo, 2, 3, 3.1, 5 e 12, e o subtítulo da página): "empresas e profissionais
   que atendem com hora marcada, como clínicas, consultórios e salões" no lugar de "clínicas e profissionais de saúde".
2. **3.1:** "não usamos números de pacientes" virou "não usamos a base de pacientes das clínicas para prospecção: a
   RXSync guarda esses dados só em nome das clínicas (seção 4), e o sistema de prospecção não os consulta".
3. **3.1, frequência:** "no máximo três mensagens para cada contato (a primeira e até dois lembretes, com pelo menos
   dois dias úteis entre elas), só de segunda a sexta, fora dos feriados nacionais, entre 8h e 18h no horário local da
   região buscada" (o banco não conhece feriado municipal; o horário é o do fuso do conjunto).
4. **3.1, IA:** "A assistente é programada para nunca dizer que é uma pessoa" (e o banco barra a resposta que diz).
5. **6:** SerpApi, LLC (Texas, Estados Unidos, conferido na página legal deles); Telegram "sem nome, telefone nem o
   texto das mensagens".
6. **8:** três prazos que o banco já aplicava: quem pediu para sair (30 dias), quem já recebeu mensagem (13 meses, só o
   resumo do número) e o achado que nunca recebeu mensagem (90 dias de quando foi achado).
7. **Encarregado:** o mesmo da v9 (Jean Duarte Cavalheiro, contato@rxsync.com.br).

## Rascunho de antes da revisão (histórico)

### O que muda (antes → depois)

Só o que está abaixo muda. O resto da v9 fica igual, palavra por palavra.

### Topo

- **Antes:** "Versão 2026-10-v9 · Vigente a partir de 14 de outubro de 2026"
- **Depois:** "Versão 2026-10-v10 · Vigente a partir de [DATA DA PUBLICAÇÃO]"

### Em resumo (acrescenta uma frase no fim)

- **Depois:** "Para oferecer o serviço, a RXSync também pode entrar em contato, pelo WhatsApp, com clínicas e
  profissionais de saúde cujo contato comercial está publicado na internet (como no Google Maps). Nesses contatos,
  dizemos quem somos e de onde veio o número, e basta responder SAIR para nunca mais receber (seção 3.1)."

### Seção 2. Em que papel tratamos os dados (linha nova na tabela)

| Quem | Dados | Papel da RXSync |
|---|---|---|
| Clínicas e profissionais de saúde que a RXSync procura para oferecer o serviço (prospecção) | Nome do negócio, telefone comercial, cidade e bairro, categoria e avaliação públicas, conversa pelo WhatsApp | Controladora |

### Seção 3. Dados que tratamos como controladora

**Linha nova na tabela:**

| Situação | Dados | Finalidade | Base legal |
|---|---|---|---|
| Prospecção comercial (contato que a RXSync inicia) | Do negócio, como publicado no Google Maps e coletado por meio do fornecedor SerpAPI: nome, telefone comercial, cidade, bairro, categoria, nota e número de avaliações, e o identificador do local no Google. Da conversa pelo WhatsApp: as mensagens trocadas, as datas de entrega, leitura e resposta e o que a pessoa decidiu (interesse, recusa, pedido para sair). | Oferecer a Plataforma a clínicas e profissionais de saúde, responder às perguntas, medir e melhorar a abordagem, e respeitar o pedido de não receber mais mensagens | Legítimo interesse (art. 7º, IX, e art. 10), com teste de balanceamento documentado; para o registro de quem pediu para sair, também o cumprimento desse pedido |

**Frase da v9 que muda:**

- **Antes:** "Usamos o e-mail e o WhatsApp informados por você para falar sobre o seu pedido, a sua contratação e o serviço
  (avisos de implantação, de fim de teste, de cobrança e de alterações importantes). Não enviamos boletim promocional
  sem que você peça."
- **Depois:** "Usamos o e-mail e o WhatsApp informados por você para falar sobre o seu pedido, a sua contratação e o
  serviço (avisos de implantação, de fim de teste, de cobrança e de alterações importantes). Não enviamos boletim
  promocional a clientes nem a quem nos procurou sem que peça. A única mensagem que a RXSync inicia sem pedido é a de
  prospecção, descrita na seção 3.1, com as limitações de lá."

**Seção nova 3.1. Prospecção pelo WhatsApp**

> A RXSync procura clínicas e profissionais de saúde que publicam um contato comercial na internet (por exemplo, no
> Google Maps) e envia, pelo WhatsApp, uma mensagem apresentando a Plataforma. Nessa mensagem:
>
> - dizemos que quem escreve é a assistente virtual da RXSync e de onde veio o contato;
> - basta responder **SAIR** (ou pedir para não receber mais, com qualquer palavra) para que o número nunca mais receba
>   mensagens da RXSync, em nenhuma campanha. Para cumprir esse pedido, guardamos só um código gerado a partir do
>   número (um resumo que não permite ver o número), a data e a origem do pedido;
> - mandamos no máximo três mensagens por número (a primeira e até dois lembretes), só em dias úteis, em horário
>   comercial, e não voltamos a procurar o mesmo número por pelo menos 60 dias;
> - quando a pessoa responde, uma assistente virtual (inteligência artificial) conversa com ela sobre a Plataforma e,
>   quando pedido ou quando a conversa pede, passa a conversa para uma pessoa da RXSync. A assistente nunca diz que é uma
>   pessoa;
> - não usamos números de pacientes, de clientes da RXSync nem de quem nos pediu uma demonstração, e não contatamos
>   órgãos públicos.
>
> Para medir e melhorar a abordagem, cada mensagem fica registrada com a campanha, a versão da mensagem, o dia e a hora,
> o nicho e a cidade; quando a conversa termina, ela é classificada (em que etapa parou e os motivos, numa lista fixa),
> sem o telefone, o nome ou o código do contato. Não vendemos esses dados e não os usamos para publicidade de terceiros.

### Seção 5. Assistente virtual e inteligência artificial (frase nova no fim)

- **Depois:** "Na prospecção (seção 3.1), a assistente virtual também conversa com clínicas e profissionais de saúde que
  responderam à nossa mensagem, usando o mesmo fornecedor de modelo de linguagem."

### Seção 6. Com quem compartilhamos

**Linha nova na tabela:**

| Fornecedor | Para quê | Dados | Onde |
|---|---|---|---|
| SerpApi, LLC | Busca de negócios no Google Maps para a prospecção (seção 3.1) | Termos de busca e cidade; recebemos dele os dados públicos dos negócios | Exterior |

**Linhas da v9 que mudam:**

- **OpenAI, "Para quê"**, acrescenta: "e as respostas da assistente na prospecção (seção 3.1)".
- **Meta Platforms, Inc. (WhatsApp), "Para quê"**, acrescenta: "e com os negócios contatados na prospecção".
- **Telegram, "Dados"**, acrescenta: "na prospecção, só códigos internos (de campanha, de contato e de número), sem nome
  nem telefone".

### Seção 7. Transferência internacional

- Acrescenta "a busca de negócios para a prospecção" à lista entre parênteses.

### Seção 8. Por quanto tempo guardamos (linhas novas na tabela)

| Dado | Prazo |
|---|---|
| Prospecção: contato que não respondeu | Até 90 dias da última mensagem enviada. Depois, apagamos automaticamente. |
| Prospecção: contato que respondeu e não contratou | Até 180 dias da última mensagem. Depois, apagamos automaticamente. |
| Prospecção: contato que contratou | Até 30 dias da contratação; os dados da contratação seguem o prazo do cadastro. |
| Prospecção: registro das mensagens, sem o texto e sem o contato, e classificação das conversas, sem telefone, nome ou código | Até 25 meses, para medir e comparar as campanhas. |
| Prospecção: pedido para não receber mais mensagens | Enquanto a RXSync fizer prospecção, para que o pedido seja respeitado: só o código gerado a partir do número, a data e a origem. |

### Seção 11. Seus direitos (frase nova antes de "Pacientes:")

- **Depois:** "Se você recebeu uma mensagem de prospecção da RXSync, pode responder SAIR a qualquer momento (o número
  nunca mais recebe) ou escrever para contato@rxsync.com.br para saber de onde veio o seu contato, pedir os dados que
  temos ou se opor ao tratamento."

### Seção 13. Histórico de versões (linha nova no topo)

- "2026-10-v10, vigente a partir de [DATA]: entra a prospecção comercial pelo WhatsApp (seções 2, 3, 3.1, 5, 6, 7, 8 e
  11): de onde vêm os dados (Google Maps, por meio da SerpApi), a base legal (legítimo interesse), como sair (SAIR),
  os limites de mensagens, o uso da assistente virtual, o registro para medir as campanhas e os prazos de guarda."

## Para o Jean decidir antes de publicar

1. **Base legal:** o texto usa legítimo interesse (art. 7º, IX, e art. 10) com o teste de balanceamento. Conferir com o
   jurídico (ponto jurídico 17).
2. **"Contato comercial publicado":** a Política diz que só procuramos contatos publicados. O conjunto de busca
   precisa continuar fiel a isso (Google Maps).
3. **SerpApi como fornecedor:** a razão social e o país (Estados Unidos) a conferir no site do SerpApi.
4. **Termos de Uso:** não mudam (os contatos da prospecção não são clientes). Quando um contato contrata, valem os
   Termos de sempre.
5. **Data de vigência:** a do Merge do PR 4. Não há aviso de 30 dias (isso vale para mudança nos Termos, cláusula 20.2,
   e esta mudança não afeta clientes).
