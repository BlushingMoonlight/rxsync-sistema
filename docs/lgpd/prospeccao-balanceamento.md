# Prospecção ativa: teste de balanceamento do legítimo interesse (RASCUNHO)

> **Rascunho para análise do Jean (encarregado) e do jurídico.** Não é parecer. Montado a partir do plano v2 aprovado
> (15/10/2026), do `sql/031` e do motor do `sql/032` (PR 2, desligado). Pela DEC-072, o disparo só liga depois que este teste estiver
> **concluído e assinado** e a Política v10 publicada; aí um SQL num PR liga a chave `prosp_balanceamento`.
> Base: LGPD, art. 7º, IX, e art. 10; guia da ANPD sobre legítimo interesse (**conferir a versão oficial**).

## 0. O tratamento em uma frase

A RXSync busca no Google Maps (pelo fornecedor SerpApi) clínicas e profissionais de saúde que publicam um contato
comercial, manda pelo WhatsApp uma mensagem apresentando a Plataforma, conversa por uma assistente virtual com quem
responde, guarda quem pediu para sair e mede os resultados para melhorar a abordagem.

## 1. Finalidade legítima

- **Interesse da RXSync:** oferecer o próprio serviço a quem pode precisar dele (prospecção comercial entre empresas).
- **É concreto e atual:** a Plataforma existe e é vendida a clínicas; o contato é com o canal comercial que o próprio
  negócio publicou.
- **É lícito:** não há proibição legal de contato comercial entre empresas. **A conferir:** regras do Código de Defesa do
  Consumidor e normas do setor sobre oferta ativa; as regras de mensagens do WhatsApp (que pedem consentimento antes da
  primeira mensagem da empresa: risco contratual com a Meta, não legal; ver DEC-071 e ponto jurídico 17).
- **Finalidades incluídas:** (a) abordar; (b) responder e vender; (c) cumprir o pedido de sair; (d) medir e melhorar a
  abordagem (registro das mensagens e classificação das conversas, item E do Jean); (e) na fase 2, uma IA analista que
  lê as classificações e as conversas da semana para propor hipóteses ao Jean.

## 2. Necessidade (só o mínimo)

| Dado | Por que é necessário | O que NÃO guardamos |
|---|---|---|
| Nome do negócio | Para a mensagem e para a pessoa saber de quem estamos falando | — |
| Telefone comercial (completo) e o identificador do WhatsApp | Para mandar a mensagem e reconhecer a resposta sem confundir números (DEC-074) | — |
| Cidade e bairro | Mensagem personalizada e relatórios por região | Endereço completo |
| Categoria, nota e nº de avaliações (no dia da busca) | Escolher a quem vale escrever (pontuação) | O texto das avaliações, fotos, horários, site |
| `place_id` do Google | Não procurar o mesmo negócio duas vezes | O resultado cru da busca |
| Conversa (texto) | Responder, a IA lembrar do que foi dito, o Jean assumir a conversa | Nada além do prazo do contato |
| Datas do funil (entregue, lida, respondeu…) | Medir a abordagem | — |
| Registro das mensagens sem texto e sem contato; classificação sem telefone, nome ou código | Comparar campanhas e versões ao longo do tempo | O texto e o contato |
| "Não contatar": resumo HMAC do telefone | Cumprir o pedido de sair para sempre | O número |

## 3. Balanceamento (expectativa do titular, riscos e salvaguardas)

**Quem é o titular:** muitas vezes uma empresa (o que não é dado pessoal), mas em clínica pequena o telefone costuma
ser o celular do próprio profissional e o nome do negócio pode ser o nome dele. Por isso o teste trata tudo como dado
pessoal.

**Expectativa razoável:** quem publica um telefone comercial no Google Maps espera ser procurado por clientes e, em
alguma medida, por fornecedores. Não espera mensagens repetidas, fora de hora ou insistência depois de dizer não.

**Riscos para o titular:** incômodo; sensação de vigilância ("como conseguiram meu número?"); uso do número além do
contato; conversa com uma IA sem saber que é IA; dado guardado tempo demais.

**Salvaguardas (todas já travadas no banco, DEC-072, ou no texto da Política v10):**

1. Transparência na primeira mensagem: marca, "assistente virtual" e de onde veio o contato (revisão automática
   recusa anúncio sem isso).
2. Sair com uma palavra (SAIR, sempre no fim da mensagem, não removível); palavras de saída fixas; confirmação curta;
   "não contatar" permanente para todas as campanhas.
3. Pouca frequência: no máximo 3 mensagens por número, 2 dias úteis entre elas, 60 dias entre campanhas; teto de 40 por
   dia por número; só dias úteis, 8h–18h; a IA nunca responde de madrugada.
4. Exclusões: clientes da RXSync, quem pediu demonstração, órgãos públicos, redes e concorrentes.
5. IA que nunca diz ser pessoa; passa para o Jean quando pedido.
6. Mínimo de dados (seção 2) e prazos curtos (90 e 180 dias; 25 meses só sem texto e sem contato).
7. Nada sensível no Telegram (só códigos); os workflows não guardam execuções.
8. Parada automática: "pare" ou recusa acima do limite pausa o anúncio, o conjunto ou o número.
9. Canal do titular: contato@rxsync.com.br, assunto "Privacidade", também para saber de onde veio o contato.

**Medição (item E) e fase 2:** a classificação sem telefone, nome ou código é **pseudonimizada, não anônima** (nicho,
cidade e dia podem apontar para um negócio). O registro de 25 meses serve só para comparar campanhas. A IA analista da
fase 2 lê conversas ainda dentro do prazo do contato e não guarda nada além das propostas que o Jean aprova.

## 4. Conclusão (a preencher pelo Jean)

- [ ] O interesse é legítimo e não prevalecem os direitos do titular, com as salvaguardas acima.
- [ ] Revisado pelo jurídico em ____/____/______.
- [ ] Revisão a cada 12 meses ou quando a prospecção mudar (novo canal, nova fonte de dados, fase 2).

Assinado: ______________________ (encarregado), ____/____/______.
