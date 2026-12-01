# E-mail de cliente que se perde: o e-mail recebido chega ao Jean (proposta, 01/12/2026)

<!-- caminhos-antigos: começo (plano datado: os nomes de tela do Resend e da Central são os de 01/12/2026, DEC-208) -->

**O que é:** a proposta, pedida pelo Jean em 01/12/2026, para que um e-mail mandado a uma caixa da RXSync
(`contato@rxsync.com.br`) chegue a ele inteiro (quem mandou, o assunto e o texto), em vez de só o aviso "Chegou e-mail
de alguém @dominio" (DEC-154). Para o Jean e para a sessão que for construir.

**Estado:** a proposta saiu. **Nada mudou** no n8n, no banco, no Resend nem no site. A construção espera a resposta do
Jean às questões da seção 7 (Q-EM-1 a Q-EM-4). A resposta vira DEC no PR que a aplicar, com o fluxo desta página.

**Não cria DEC.** Revisa a DEC-154 (seção 5) sem mudá-la: ela muda no PR da construção.

## 1. O que aconteceu

A Dra. Regina (CLI-904) contou que escreveu ao `contato@` e ninguém respondeu. Hoje, um e-mail que chega à RXSync vira
só o aviso "📧 Chegou e-mail de alguém @dominio. Leia no Resend" na Central › Avisos (Suporte); o texto só se lê
entrando no Resend (DEC-154, mantida pela DEC-184 sem o Telegram). Na prática, ninguém abre o Resend todo dia, e o
e-mail fica lá sem resposta.

## 2. O que foi conferido em 01/12/2026

**O MX do `rxsync.com.br`** (consulta pública do DNS): um registro só, `inbound-smtp.sa-east-1.amazonaws.com`
(prioridade 9), que é o recebimento do Resend na região de São Paulo. No Resend, o domínio está verificado, com envio e
recebimento ligados. Não existe outra caixa de e-mail do domínio (nem HostGator, nem Google, nem Microsoft).

**O `contato@` recebe de verdade.** A lista de recebidos do Resend tem, entre 03/11 e 01/12/2026, e-mails de fora
mandados ao `contato@`: os do Asaas (transferências, segurança e propaganda) e dois de remetentes desconhecidos (13/11 e
28/11). Quem escreve ao `contato@` chega ao Resend, e o webhook do Resend chama o workflow 41.

**Nada da Dra. Regina chegou.** A lista do Resend só guarda os últimos 30 dias: o recebido mais antigo é de
03/11/2026. Nesse intervalo não há e-mail dela para nenhum endereço `@rxsync.com.br` (o recebimento aceita qualquer
nome antes do `@`, então um erro de digitação antes do `@` apareceria na lista). Sobram três explicações, que só a
clínica responde (Q-EM-4):

1. ela escreveu **antes de 03/11/2026**, e o e-mail já saiu da lista do Resend;
2. ela escreveu para **outro domínio** (um erro depois do `@`, ou um endereço antigo guardado no e-mail dela);
3. o e-mail **voltou** para ela com erro (ela teria recebido uma mensagem de "não entregue").

**O filtro do 41:** ele só segue com e-mails mandados ao `contato@` ou ao `jean@`. Um e-mail para qualquer outro nome
`@rxsync.com.br` (por exemplo, o do cadastro na OpenAI) chega ao Resend e para ali, sem aviso.

**Três achados de passagem** (entram nos "Pontos de atenção" do [mapa do site](../mapa/site.md), item 7):

- **O laço dos e-mails da Central.** A Central manda o "Alerta na Central" (o e-mail dos urgentes, DEC-181) e o código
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
  A -->|remetente @rxsync.com.br| X[Para: e-mail da própria Central,<br/>sem aviso]
  A -->|qualquer outro| B[41: busca o e-mail<br/>completo no Resend]
  B --> M[Monta: remetente, assunto,<br/>texto até 3.500 letras,<br/>nomes dos anexos]
  M -->|Q-EM-1: Central| C[(Central › Avisos, Suporte:<br/>o e-mail inteiro, 90 dias)]
  M -->|Q-EM-1: e-mail| E[Resend: encaminha ao<br/>e-mail que o Jean lê,<br/>responder vai ao remetente]
  C --> N[Notificação no aparelho:<br/>só 'Chegou e-mail de alguém @dominio']
```

**Os passos:**

1. O 41 recebe o aviso do Resend, confere a assinatura (como hoje, DEC-138 e DEC-160) e o destinatário.
2. **Muda:** vale qualquer destinatário `@rxsync.com.br` (sem a lista fechada `contato@` e `jean@`), para que um nome
   errado antes do `@` também chegue. **Muda:** e-mail mandado pela própria RXSync (remetente `@rxsync.com.br`) não
   vira aviso (acaba o laço da seção 2).
3. O 41 busca o e-mail completo no Resend pelo `email_id` (como hoje).
4. **Muda:** monta o aviso com o endereço de quem mandou, o assunto, o texto (sem HTML, até 3.500 letras, com "o resto
   está no Resend" quando passar) e só os nomes dos anexos (os anexos ficam no Resend).
5. **Muda, conforme a Q-EM-1:**
   - **(A) Central:** o aviso inteiro fica na Central › Avisos, assunto Suporte, como os outros (90 dias, ou até o Jean
     apagar). A notificação no aparelho e o e-mail dos urgentes continuam levando só "Chegou e-mail de alguém @dominio":
     o texto só aparece com a Central aberta, depois da entrada;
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

- **Finalidade e base legal:** responder a quem escreveu (art. 7º, V, procedimentos preliminares e contrato) e atender
  o titular (art. 18). Nenhum uso a mais: não vai à IA da Central (a Política já diz que ela nunca recebe dados de
  pacientes) e não entra em métricas.
- **Mínimo necessário:** na notificação do aparelho e no e-mail dos urgentes, só o domínio (como hoje). O texto só
  aparece depois da entrada na Central (A) ou na caixa do Jean (B). Os números longos continuam mascarados pelo 02
  (DEC-179), o que pode esconder um CPF ou um telefone útil: o original fica no Resend.
- **Prazo:** (A) 90 dias, o mesmo dos avisos da Central (workflow 03); (B) o que o Jean guardar na caixa dele, sob a
  responsabilidade dele. No Resend, o prazo é o do próprio Resend (a lista mostra os últimos 30 dias).
- **Onde fica:** (A) o banco da RXSync na VPS da Hostinger em São Paulo, onde já ficam os avisos; nenhum fornecedor
  novo. (B) o provedor do e-mail do Jean passa a receber o texto dos e-mails: é um fornecedor novo na lista da Política
  (seção 6), com transferência internacional se ficar no exterior.
- **A Política muda nos dois casos** (uma versão nova, no PR do site, com a data): a linha do Resend (seção 6) já fala
  dos e-mails recebidos, mas a seção 8 (prazos) não tem a linha deles. Entra "E-mails recebidos nas caixas da RXSync:
  remetente, assunto e texto, por 90 dias na Central" (A) e, em (B), o fornecedor do e-mail do Jean.
- **As execuções do 41 que dão erro** podem guardar o e-mail buscado pelo prazo do servidor (7 dias, #98), como hoje.

## 5. A DEC-154 revista

A DEC-154 (24/10/2026) tirou do aviso o endereço, o assunto e o texto **porque o aviso ia ao Telegram**, um terceiro, e
a Política prometia o Telegram sem dados de pacientes (DEC-143). Desde a DEC-184 (31/10/2026), o aviso vai à Central,
que é da própria RXSync, e o Telegram saiu da Política (v20). O motivo da DEC-154 não vale mais para o que fica dentro
da Central; continua valendo para o que sai dela (a notificação no aparelho, que passa pelo serviço de notificação do
navegador, e o e-mail dos urgentes). A construção, com a resposta da Q-EM-1, cria uma DEC nova que substitui a DEC-154.

O cenário `41_email_so_o_aviso` e a promessa 64 de [`docs/lgpd/promessas.md`](../lgpd/promessas.md) ("avisos internos
sem dados de pacientes") mudam no mesmo PR: o aviso do e-mail recebido passa a ser a exceção declarada na Política,
com o texto só dentro da Central.

## 6. O que cada repositório recebe na construção

- `rxsync-sistema`: o 41 (os passos 2, 4 e 5), um `sql/` novo se a Central precisar mostrar o aviso longo (hoje o
  texto vai até 4.000 letras, `sql/082`), os cenários do 41, o mapa do site e o da Central, a promessa 64 e a DEC nova.
  Antes de editar o 41, a cópia nova do n8n (DEC-005).
- `rxsync`: a Política nova (seção 8 e, em (B), a seção 6) e, em (A), a Central mostrando o aviso longo em parágrafos.
- **Ordem do Merge:** o `rxsync-sistema` primeiro (a DEC-003), o `rxsync` em seguida, no mesmo dia.

## 7. Questões abertas para o Jean

- **Q-EM-1. O destino.** (A) a Central › Avisos, (B) o seu e-mail ou (C) os dois? **Sugestão: (A)**: não põe
  fornecedor novo na Política, o texto fica atrás da entrada da Central e o prazo é o dos avisos. Se for (B) ou (C):
  qual e-mail?
- **Q-EM-2. Responder.** Em (A), você responde do seu e-mail pessoal (a clínica passa a ver o seu endereço) ou quer,
  depois, um "Responder" na Central que manda pelo `contato@` (função nova, com fluxo próprio)? **Sugestão:** por
  enquanto, do seu e-mail; o "Responder" entra na lista de ideias da #89.
- **Q-EM-3. O webhook do Resend.** Um webhook de e-mail recebido por projeto (o do RXSync só com o `rxsync.com.br`) ou
  fica um só, com cada projeto filtrando o seu? É do orquestrador (recurso compartilhado). **Sugestão:** um por projeto,
  se o Resend deixar filtrar por domínio; senão, fica como está, porque o 41 já joga fora o que não é do RXSync.
- **Q-EM-4. A Dra. Regina.** Pergunte a ela: para que endereço escreveu, em que dia, e se recebeu de volta um "não
  entregue". Se foi antes de 03/11, o e-mail não está mais na lista do Resend; se foi para outro domínio, ele nunca
  chegou à RXSync.

Junto com a Q-EM-1: o código de entrada e o e-mail dos urgentes da Central vão para o `jean@rxsync.com.br`, que só se
lê no Resend. Se a resposta for (B) ou (C), o e-mail de cadastro da Central pode passar a ser o mesmo (troca pela
Central, com o código no e-mail novo).
