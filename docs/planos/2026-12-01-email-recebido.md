# E-mail de cliente que se perde: o e-mail recebido chega ao Jean (proposta, 01/12/2026)

<!-- caminhos-antigos: começo (plano datado: os nomes de tela do Resend e da Central são os de 01/12/2026, DEC-208) -->

**O que é:** a proposta, pedida pelo Jean em 01/12/2026, para que um e-mail mandado a uma caixa da RXSync
(`contato@rxsync.com.br`) chegue a ele inteiro (quem mandou, o assunto e o texto), em vez de só o aviso "Chegou e-mail
de alguém @dominio" (DEC-154, hoje pela DEC-184). Para o Jean e para a sessão que for construir.

**Estado:** respondida pelo Jean em 01/12/2026 e **concluída sem construção** (DEC-230): ele lê os e-mails
recebidos direto no Resend, inclusive os do canal da Política para os titulares; o 41 continua só com o aviso; ele
responde pelo próprio e-mail; nenhuma chave nova no Resend. Nada mudou no n8n, no banco, no Resend nem no site. As
seções 3 a 6 ficam como registro da proposta que não foi adiante; as respostas estão na seção 7.

## 1. O que aconteceu

A primeira clínica de verdade (CLI-904) contou que escreveu ao `contato@` e ninguém respondeu. Hoje, um e-mail que chega à RXSync vira
só o aviso "📧 Chegou e-mail de alguém @dominio. Leia no Resend" na Central › Avisos (Suporte); o texto só se lê
entrando no Resend (regra da DEC-154, que a DEC-184 levou do Telegram para a Central). Na prática, ninguém abre o Resend todo dia, e o
e-mail fica lá sem resposta.

## 2. O que foi conferido em 01/12/2026

**O MX do `rxsync.com.br`** (consulta pública do DNS): um registro só, `inbound-smtp.sa-east-1.amazonaws.com`
(prioridade 9), que é o recebimento do Resend na região de São Paulo. No Resend, o domínio está verificado, com envio e
recebimento ligados. Não existe outra caixa de e-mail do domínio (nem HostGator, nem Google, nem Microsoft).

**O `contato@` recebe de verdade.** A lista de recebidos do Resend tem, entre 03/11 e 01/12/2026, e-mails de fora
mandados ao `contato@`: os do Asaas (transferências, segurança e propaganda) e dois de remetentes desconhecidos (13/11 e
28/11). Quem escreve ao `contato@` chega ao Resend, e o webhook do Resend chama o workflow 41.

**Nada da clínica chegou.** O recebido mais antigo da lista do Resend é de 03/11/2026: a lista provavelmente guarda só
os últimos 30 dias (o prazo depende do plano do Resend). Nesse intervalo não há e-mail dela para nenhum endereço `@rxsync.com.br` (o recebimento aceita qualquer
nome antes do `@`, então um erro de digitação antes do `@` apareceria na lista). Sobram três explicações, que só a
clínica responde (Q-EM-4):

1. ela escreveu **antes de 03/11/2026**, e o e-mail já saiu da lista do Resend;
2. ela escreveu para **outro domínio** (um erro depois do `@`, ou um endereço antigo guardado no e-mail dela);
3. o e-mail **voltou** para ela com erro (ela teria recebido uma mensagem de "não entregue").

**O filtro do 41:** ele só segue com e-mails mandados ao `contato@` ou ao `jean@`. Um e-mail para qualquer outro nome
`@rxsync.com.br` (por exemplo, o do cadastro na OpenAI) chega ao Resend e para ali, sem aviso.

**Três achados de passagem** (entram nos "Pontos de atenção" do [mapa do site](../mapa/site.md), item 7):

- **O laço dos e-mails da Central.** A Central manda o "Alerta na Central" (o e-mail dos urgentes, DEC-179) e o código
  de entrada para o `jean@rxsync.com.br`. Esse endereço também só existe no Resend: o e-mail dos urgentes, feito para
  quando a notificação não chega, cai num lugar que ninguém lê, e o 41 ainda cria, para cada um, um "Chegou e-mail de
  alguém @rxsync.com.br" em Suporte.
- **O canal da Política.** A Política de Privacidade manda o titular escrever ao `contato@` para exercer os direitos
  dele (LGPD, art. 18). Um pedido perdido ali é um pedido sem resposta no prazo (art. 19).
- **O webhook do Resend é da conta inteira.** A conta do Resend é uma só para os quatro projetos (ADR 0011, item 3), e o
  único webhook de "e-mail recebido" aponta para o 41 do RXSync. O 41 joga fora o que não é do RXSync, mas os avisos de
  e-mail recebido da AVX e do `duartecavalheiro.com` passam por ele. É recurso compartilhado: a troca (um webhook por
  projeto, ou só os eventos do domínio dele) é do orquestrador (Q-EM-3).

## 3. O fluxo proposto (sem visual)

**Quem:** o Jean. **O quê:** ler e responder um e-mail de cliente ou de titular. **Quando:** no mesmo dia. **Onde é o
lugar natural:** onde ele já olha os avisos, e o destino é a pergunta Q-EM-1.

```mermaid
flowchart TD
  RS([Resend: e-mail chegou a @rxsync.com.br]) -->|/email-recebido| A[41: confere a assinatura<br/>e o destinatário]
  A -->|enviado pela própria Central,<br/>SPF e DKIM aprovados| X[Para: sem aviso]
  A -->|qualquer outro| B[41: busca o e-mail<br/>completo no Resend]
  B --> M[Monta: remetente, assunto,<br/>texto até 3.500 letras,<br/>nomes dos anexos]
  M -->|Q-EM-1: Central| C[(Central › Avisos, Suporte:<br/>o e-mail inteiro, 90 dias)]
  M -->|Q-EM-1: e-mail| E[Resend: encaminha ao<br/>e-mail que o Jean lê,<br/>responder vai ao remetente]
  C --> N[Notificação no aparelho:<br/>o sinal vazio de sempre,<br/>'Suporte: 1 aviso novo']
```

**Os passos:**

1. O 41 recebe o aviso do Resend, confere a assinatura (como hoje, DEC-138 e DEC-160) e o destinatário.
2. **Muda:** vale qualquer destinatário `@rxsync.com.br`, em `to`, `cc` ou `bcc` (sem a lista fechada `contato@` e
   `jean@`), para que um nome errado antes do `@` e uma cópia também cheguem.
3. O 41 busca o e-mail completo no Resend pelo `email_id` (como hoje). **Muda:** o e-mail mandado pela própria Central
   (o endereço exato de envio dela, com SPF e DKIM aprovados, lidos do e-mail buscado e não do aviso) não vira aviso:
   acaba o laço da seção 2. Só o remetente `@rxsync.com.br` não basta, porque qualquer um escreve esse remetente, e a
   assinatura do aviso está em `observar` (DEC-160).
4. **Muda:** monta o aviso com o endereço de quem mandou, o assunto, o texto (sem HTML, até 3.500 letras, com "o resto
   está no Resend" quando passar) e só os nomes dos anexos (os anexos ficam no Resend).
5. **Muda, conforme a Q-EM-1:**
   - **(A) Central:** o aviso inteiro fica na Central › Avisos, assunto Suporte, como os outros (90 dias, ou até o Jean
     apagar), com o texto mostrado como texto (o HTML do e-mail é entrada não confiável). Nada do e-mail sai da
     Central: a notificação no aparelho continua sendo o sinal vazio ("Suporte: 1 aviso novo", DEC-181), o Suporte não
     tem e-mail dos urgentes (só Alertas e Falhas têm, DEC-179) e a IA da Central lê os avisos sem o texto (DEC-179);
   - **(B) E-mail do Jean:** o 41 manda pelo Resend uma cópia ao e-mail que o Jean lê, com "Responder" indo direto a
     quem escreveu. Na Central fica só o aviso de hoje;
   - **(C) Os dois.**

**Os toques do Jean:** (A) tocar na notificação → entrar na Central (se a sessão tiver caído) → abrir o aviso: 2 a 3
toques. (B) abrir o e-mail no aplicativo de e-mail: 1 toque. **Responder:** pela Central não existe hoje; em (A), ele
copia o endereço e responde do e-mail dele, o que mostra o endereço pessoal à clínica (Q-EM-2).

**Fora do escopo:** responder pela Central (seria envio pelo Resend em nome do `contato@`, uma função nova, com fluxo
próprio) e a caixa de e-mail completa (pastas, histórico das conversas).

## 4. LGPD

O texto de um e-mail recebido é dado pessoal de quem escreveu e pode citar paciente (um paciente que escreveu à RXSync
em vez da clínica; uma clínica que manda um print). Por isso:

- **Finalidade e base legal:** responder a quem escreveu. Para cliente e quem pede demonstração, a execução do contrato
  e os procedimentos preliminares (art. 7º, V), como a linha "Uso da Plataforma e suporte" da seção 3 da Política; para
  o titular que exerce direitos, o cumprimento de obrigação legal (art. 7º, II, e art. 18); para o remetente
  desconhecido, o legítimo interesse de ler e responder o que chega ao canal público (art. 7º, IX), que a Política ainda
  não diz. **E-mail de paciente** pode ter dado de saúde (art. 11): a base é a tutela da saúde ou o exercício regular de
  direitos, e o passo é o da seção 4 da Política: o pedido do paciente é encaminhado à clínica, que é a controladora, e
  o aviso é apagado depois disso. Nenhum uso a mais: a IA da Central não lê o texto dos avisos (DEC-179) e nada entra em
  métricas.
- **Mínimo necessário:** nada do e-mail sai da Central (passo 5). O texto só aparece depois da entrada na Central (A) ou
  na caixa do Jean (B). Os números longos continuam mascarados pelo 02 (DEC-179), o que pode esconder um CPF ou um
  telefone útil: o original fica no Resend.
- **Prazo:** (A) 90 dias, o mesmo dos avisos da Central (workflow 03); (B) o que o Jean guardar na caixa dele, sob a
  responsabilidade dele. No Resend, o prazo é o do próprio Resend (a lista mostra os últimos 30 dias).
- **Onde fica:** (A) o banco da RXSync na VPS da Hostinger em São Paulo, onde já ficam os avisos; nenhum fornecedor
  novo. O recebimento do Resend é na região de São Paulo, mas a Política diz "Exterior" para o Resend (a empresa e o
  envio): fica como está, porque é o caso mais largo. (B) o provedor do e-mail do Jean passa a receber o texto dos e-mails: é um fornecedor novo na lista da Política
  (seção 6), com transferência internacional se ficar no exterior.
- **A Política muda nos dois casos** (uma versão nova, no PR do site, com a data): a linha do Resend (seção 6) já fala
  dos e-mails recebidos, mas a seção 3 não tem a finalidade para quem não é cliente e a seção 8 (prazos) não tem a
  linha deles. Entra "E-mails recebidos nas caixas da RXSync: remetente, assunto e texto, por 90 dias na Central" (A)
  e, em (B), o fornecedor do e-mail do Jean. O 41 novo só é publicado com a versão nova já vigente.
- **As execuções do 41 que dão erro** podem guardar o e-mail buscado pelo prazo do servidor (7 dias, #98), como hoje.

## 5. A regra do e-mail recebido revista (DEC-154 e DEC-184)

A DEC-154 (24/10/2026) tirou do aviso o endereço, o assunto e o texto **porque o aviso ia ao Telegram**, um terceiro, e
a Política prometia o Telegram sem dados de pacientes (DEC-143). Desde a DEC-184 (31/10/2026), o aviso vai à Central,
que é da própria RXSync, e o Telegram saiu da Política (v20), mas o aviso ficou só com o domínio. O motivo da DEC-154
não vale mais para o que fica dentro da Central, fechada por senha e código, onde os outros avisos já guardam o texto
(DEC-179). Nada do e-mail sai dela (passo 5). A construção, com a resposta da Q-EM-1, cria uma DEC nova que muda a
DEC-184 na parte do e-mail recebido.

O cenário `41_email_so_o_aviso` e a promessa 64 de [`docs/lgpd/promessas.md`](../lgpd/promessas.md) ("avisos internos
sem dados de pacientes", uma regra interna: a Política deixou de prometer isso com o Telegram, na v20) mudam no mesmo
PR: o aviso do e-mail recebido passa a ser a exceção da promessa 64, com o texto só dentro da Central.

## 6. O que cada repositório recebe na construção

- `rxsync-sistema`: o 41 (os passos 2, 4 e 5), um `sql/` novo se a Central precisar mostrar o aviso longo (hoje o
  texto vai até 4.000 letras, `sql/082`), os cenários do 41, o mapa do site e o da Central, a promessa 64 e a DEC nova.
  Antes de editar o 41, a cópia nova do n8n (DEC-005). O 41 lê os recebidos com a credencial "Resend"; o ADR 0011
  (item 3) pede uma chave por projeto **só de envio**, que não lê recebidos: a construção precisa de uma chave que leia
  (Q-EM-3).
- `rxsync`: a Política nova (seção 8 e, em (B), a seção 6) e, em (A), a Central mostrando o aviso longo em parágrafos.
- **Ordem:** o `rxsync` (a Política nova) entra e fica vigente antes de o 41 novo ser publicado; o `rxsync-sistema` em
  seguida (a DEC-003 manda o n8n primeiro, e aqui a Política vem antes, por causa da LGPD).

## 7. Questões respondidas (DEC-230)

- Q-EM-1 → DEC-230: nenhuma das opções; o Jean lê no Resend, e o 41 continua só com o aviso.
- Q-EM-2 → DEC-230: pelo próprio e-mail; o "Responder" na Central fica fora, por ora.
- Q-EM-3 → DEC-230: deixou de existir (nada precisa ler o texto dos recebidos; sem chave nova no Resend).
- Q-EM-4 → DEC-230: o Jean pergunta à clínica.

O texto das questões, como foi feito:

- **Q-EM-1. O destino.** (A) a Central › Avisos, (B) o seu e-mail ou (C) os dois? **Sugestão: (A)**: não põe
  fornecedor novo na Política, o texto fica atrás da entrada da Central e o prazo é o dos avisos. Se for (B) ou (C):
  qual e-mail?
- **Q-EM-2. Responder.** Em (A), você responde do seu e-mail pessoal (a clínica passa a ver o seu endereço) ou quer,
  depois, um "Responder" na Central que manda pelo `contato@` (função nova, com fluxo próprio)? **Sugestão:** por
  enquanto, do seu e-mail; o "Responder" entra na lista de ideias da #89.
- **Q-EM-3. O Resend (com o orquestrador, recurso compartilhado).** (a) Um webhook de e-mail recebido por projeto (o
  do RXSync só com o `rxsync.com.br`) ou fica um só, com cada projeto filtrando o seu? (b) A chave do RXSync: o 41 lê
  os recebidos, e o ADR 0011 pede chave só de envio; uma segunda chave, só para o RXSync ler os recebidos, ou uma
  exceção no ADR? **Sugestão:** (a) um por projeto, se o Resend deixar filtrar por domínio; senão, fica como está,
  porque o 41 já joga fora o que não é do RXSync; (b) uma chave a mais, a de leitura, registrada no ADR.
- **Q-EM-4. A clínica (CLI-904).** Pergunte à clínica: para que endereço escreveu, em que dia, e se recebeu de volta um "não
  entregue". Se foi antes de 03/11, o e-mail não está mais na lista do Resend; se foi para outro domínio, ele nunca
  chegou à RXSync.

Junto com a Q-EM-1: o código de entrada e o e-mail dos urgentes da Central vão para o `jean@rxsync.com.br`, que só se
lê no Resend. Se a resposta for (B) ou (C), o e-mail de cadastro da Central pode passar a ser o mesmo (troca pela
Central, com o código no e-mail novo).
