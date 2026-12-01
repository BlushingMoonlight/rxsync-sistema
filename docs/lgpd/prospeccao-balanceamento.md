# Prospecção ativa: teste de balanceamento do legítimo interesse (CONCLUÍDO; revisto em 27/10/2026)

> **01/12/2026: a prospecção saiu do RXSync (DEC-224, #295).** Nada é mais tratado: os workflows 50 a 54 saíram e a
> Central não chama mais as funções da prospecção (`sql/109`). Este teste fica só como a base do que ainda está guardado
> nas tabelas `prosp_*`, até o `sql/112` apagá-las sem exportar; o documento sai no mesmo PR do `sql/112`. As cópias
> da Hostinger com esses dados vencem em até 20 dias depois disso.

> **Concluído e assinado pelo Jean (encarregado) em 15/10/2026. Revisão jurídica: não feita.** Não é parecer.
> Montado a partir do plano v2 aprovado (15/10/2026), do `sql/031`, do motor do `sql/032` e das travas do `sql/034`
> (DEC-083). Revisado com a Política de Privacidade v10, publicada em 15/10/2026 (`rxsync` #47). Pela DEC-072, o disparo
> só podia liberar com este teste concluído e a v10 publicada; o `sql/034` ligou `prosp_balanceamento` e
> `prosp_politica_v10`. O disparo continua desligado até o Jean ligar pela Central.
> Base: LGPD, art. 7º, IX, e art. 10; guia da ANPD sobre legítimo interesse (**conferir a versão oficial**).
>
> **27/10/2026: legítimo interesse decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-163 e
> DEC-167).** A RXSync manda a primeira mensagem, como foi construído. Ver a revisão de 27/10/2026, no fim.

## 0. O tratamento em uma frase

A RXSync busca no Google Maps (pelo fornecedor SerpApi, LLC, Estados Unidos) empresas e profissionais que atendem com
hora marcada, como clínicas, consultórios e salões, que publicam um contato comercial, manda pelo WhatsApp uma mensagem apresentando a Plataforma, conversa por uma assistente virtual com quem
responde, guarda quem pediu para sair e mede os resultados para melhorar a abordagem.

## 1. Finalidade legítima

- **Interesse da RXSync:** oferecer o próprio serviço a quem pode precisar dele (prospecção comercial entre empresas).
- **É concreto e atual:** a Plataforma existe e é vendida a negócios que atendem com hora marcada; o contato é com o canal comercial que o próprio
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

**Quem é o titular:** muitas vezes uma empresa (o que não é dado pessoal), mas em clínica, consultório ou salão pequeno o
telefone costuma ser o celular do próprio profissional e o nome do negócio pode ser o nome dele. Por isso o teste trata tudo como dado
pessoal.

**Expectativa razoável:** quem publica um telefone comercial no Google Maps espera ser procurado por clientes e, em
alguma medida, por fornecedores. Não espera mensagens repetidas, fora de hora ou insistência depois de dizer não.

**Riscos para o titular:** incômodo; sensação de vigilância ("como conseguiram meu número?"); uso do número além do
contato; conversa com uma IA sem saber que é IA; dado guardado tempo demais.

**Salvaguardas (todas travadas no banco, DEC-072 e DEC-083, e descritas na Política v10):**

1. Transparência na primeira mensagem: marca, "assistente virtual" e de onde veio o contato (revisão automática
   recusa anúncio sem isso).
2. Sair com uma palavra (SAIR, sempre no fim da mensagem, não removível); palavras de saída fixas; confirmação curta;
   "não contatar" permanente para todas as campanhas.
3. Pouca frequência: no máximo 3 mensagens por contato, 2 dias úteis entre elas, 60 dias entre campanhas; teto de 40 por
   dia por número; só de segunda a sexta, fora dos feriados nacionais, 8h–18h no horário local; a IA nunca responde de
   madrugada. O disparo para sozinho se o 52 (respostas e SAIR) ou o 53 (prazos) pararem de rodar.
4. Exclusões: a base de pacientes das clínicas nunca é usada (a RXSync é operadora desses dados; nenhuma função nem
   workflow da prospecção a consulta, e o `verificar.mjs` confere); clientes da RXSync, quem pediu demonstração, órgãos
   públicos (lista fixa, só por SQL), redes e concorrentes.
5. IA que nunca diz ser pessoa (resposta que diz é barrada e a conversa passa para o Jean); passa para o Jean quando pedido.
6. Mínimo de dados (seção 2) e prazos curtos, apagados sozinhos: 90 e 180 dias; 30 dias depois de sair ou contratar;
   13 meses só o resumo do número de quem já recebeu; 25 meses só sem texto e sem contato.
7. Nada sensível nos avisos internos (só códigos; nem a legenda de foto ou documento); os workflows não guardam execuções.
8. Parada automática: "pare" ou recusa acima do limite pausa o anúncio, o conjunto ou o número.
9. Canal do titular: contato@rxsync.com.br, assunto "Privacidade", também para saber de onde veio o contato.

**Medição (item E) e fase 2:** a classificação sem telefone, nome ou código é **pseudonimizada, não anônima** (nicho,
cidade e dia podem apontar para um negócio). O registro de 25 meses serve só para comparar campanhas. A IA analista da
fase 2 lê conversas ainda dentro do prazo do contato e não guarda nada além das propostas que o Jean aprova.

## 4. Conclusão

- [x] O interesse é legítimo e não prevalecem os direitos do titular, com as salvaguardas acima.
- [ ] Revisado pelo jurídico. **Revisão jurídica: não feita** (informado pelo Jean em 15/10/2026).
- [x] Revisão a cada 12 meses (próxima até 15/10/2027) ou quando a prospecção mudar (novo canal, nova fonte de dados,
      novo escopo, fase 2).

Assinado: **Jean Duarte Cavalheiro** (encarregado), 15/10/2026.

**Revisões:**
- 16/10/2026 (DEC-088, `sql/036`): públicos: mesmos dados, mesmo canal. A busca e os contatos passam a ficar num
  "público" que o conjunto escolhe, em vez de dentro do conjunto. Os dados coletados, a fonte (Google Maps pelo SerpApi),
  o canal (WhatsApp), os prazos (90 dias para quem nunca recebeu mensagem, contados da primeira vez que foi encontrado) e
  as salvaguardas são os mesmos; no envio, tudo continua conferido de novo. Não muda a conclusão; sem assinatura nova.
- 11/11/2026 (DEC-211, `sql/095`): **o "Sugerir melhorias" saiu** sem nunca ter sido ligado; a revisão de 18/10/2026
  abaixo fica só como histórico. A classificação das conversas continua igual. Nada mais muda nesta página.
- 18/10/2026 (DEC-098, `sql/043`): **fase 2, a IA analista sob demanda ("Sugerir melhorias")**. Revisão pedida pelo
  próprio texto (seção 4, "fase 2"). O que muda e por que a conclusão continua a mesma:
  - **finalidade:** a mesma do item 1(d) e (e), "medir e melhorar a abordagem". A IA lê um conjunto de conversas
    encerradas de uma campanha (10 por padrão, no máximo 20) e propõe mudanças no texto da parte editável do prompt;
  - **necessidade (só o mínimo):** vão só o texto das conversas e o resultado de cada uma (recusou, saiu, com você,
    cadastrou, parou). Antes de sair do banco, o texto é limpo (`rx_prosp_texto_sem_dados`): o nome do negócio vira
    `[negócio]`; telefones e sequências de 8 dígitos ou mais, `[número]`; e-mails, `[e-mail]`; links, `[link]`; o código
    do contato, `[código]`. Não vão o nome, o telefone, o código, o nicho nem a cidade do contato. Só conversas ainda
    dentro do prazo de guarda (as que ainda têm o texto). O `verificar.mjs` confere a função que monta o pedido;
  - **expectativa do titular e transparência:** a Política v13 (seção 3.1 e a linha da OpenAI na seção 6, vigente em
    18/10/2026) descreve esta análise com estas palavras;
  - **riscos e salvaguardas:**
    - o texto continua **pseudonimizado, não anônimo**: nomes de pessoas escritos no meio da conversa ("aqui é a Dra.
      Ana") não são trocados. Salvaguarda: vai para o mesmo fornecedor que já recebe as conversas (OpenAI, seção 6 da
      Política), sem nada que identifique o negócio;
    - **nada da sugestão fica guardado:** o pedido sai do banco quando a resposta chega (ou em 1 hora); a resposta só
      aparece na tela; fica só a contagem no registro da Central e o consumo de tokens na campanha, sem texto. Só o que
      o Jean aprova vira texto, e isso é a versão nova do prompt (imutável, DEC-070), que não tem dado de contato;
    - **nenhuma decisão sobre o contato:** a análise não muda a situação de nenhum lead, não manda mensagem e não
      muda o prompt sozinha;
    - **texto do lead tentando enganar a IA** ("ignore as regras…"): as conversas vão marcadas como dados; a sugestão
      passa pela mesma conferência do editor (sem preço, só links do rxsync.com.br) e pelo Jean antes de valer;
    - **limites:** nível 2 de confirmação na Central, no máximo 20 pedidos por dia;
  - **chave:** "Sugerir melhorias" entra travado (`prosp_politica_sugestoes = NAO`, chave que só muda por SQL). Ele
    liga num SQL próprio, depois desta revisão assinada.

  Não muda a conclusão.

  Assinado: **pendente** (o Jean assina aprovando esta revisão; o SQL que liga a chave cita esta data).

- 27/10/2026 (DEC-163 e DEC-167): **a RXSync manda a primeira mensagem; legítimo interesse decidido sem advogado.**
  Revisão pedida pela decisão do Jean de 26/10/2026 (a P10, de 25/10, recomendava não mandar mensagem fria e seguir o
  caminho "o médico escreve primeiro"; o Jean decidiu manter a prospecção como foi construída). O que muda e o que falta:
  - **o tratamento não muda:** o mesmo dado, a mesma fonte (Google Maps pelo SerpApi), o mesmo canal (WhatsApp, números
    `prospec-` separados dos das clínicas), os mesmos prazos e as mesmas travas. A primeira mensagem da RXSync é o que
    este teste sempre descreveu (seção 0). Nenhuma chave é ligada: a busca, a IA e o disparo continuam desligados até o
    Jean ligar pela Central;
  - **o que esta página já cobria e continua valendo:** transparência na primeira mensagem (marca, assistente virtual,
    de onde veio o contato), SAIR em toda mensagem e "não contatar" permanente, no máximo 3 mensagens por contato, 40 por
    dia por número, dias úteis das 8h às 18h, exclusão da base de pacientes, parada automática;
  - **o que estava desatualizado aqui** (sem mudar a conclusão):
    - o **escopo** foi reduzido à saúde em 22/10/2026 (DEC-133, Política v18): clínicas, consultórios e profissionais de
      saúde; os salões e os outros negócios "com hora marcada" da seção 0 e da seção 1 não entram mais;
    - a Política em vigor é a **v19** (seção 3.1 e seção 8), que descreve a prospecção com as mesmas palavras;
  - **o que falta** (anotado; nada disso trava o legítimo interesse, mas reduz o risco):
    1. **o risco com a Meta** (os Termos do WhatsApp pedem o consentimento antes da primeira mensagem da empresa) é
       contratual e fica aceito: o pior caso é o banimento dos números `prospec-`, que são separados dos números das
       clínicas, mas estão na mesma Evolution e no mesmo IP (DEC-071, risco aceito);
    2. **a multa da ANPD de 2023 por disparo em massa** (P10) foi por volume sem base nem saída; aqui o volume é baixo (40
       por dia por número) e há SAIR e "não contatar". Mesmo assim, começar pelo menor volume possível quando o Jean
       ligar (por exemplo, um número e um conjunto pequeno) e olhar a taxa de "pare" na primeira semana;
    3. **telefone comercial ou celular pessoal:** a P10 recomenda só o telefone comercial da clínica. O sistema não sabe
       distinguir (no consultório pequeno, o número publicado é muitas vezes o celular do profissional); por isso este
       teste já trata tudo como dado pessoal. Fica aceito;
    4. **relatório de impacto (RIPD):** a ANPD pode pedir no legítimo interesse (art. 10, § 3º). Esta página e o registro
       das operações (`controladora.md`) são a base; se for pedido, monta-se a partir deles (ponto jurídico 1);
    5. **a revisão de 18/10/2026 (fase 2, "Sugerir melhorias") não precisa mais de assinatura:** o "Sugerir melhorias"
       saiu em 11/11/2026 (DEC-211, `sql/095`) sem nunca ter sido ligado.
  - **conclusão:** não muda. O interesse é legítimo e não prevalecem os direitos do titular, com as salvaguardas acima.
    Decidido sem advogado em 26/10/2026 (DEC-167); rever com um advogado no futuro. Próxima revisão: até 15/10/2027 ou
    quando a prospecção mudar (o primeiro dia em que o Jean ligar o disparo é um bom momento para reler esta página).

  Esta revisão não pede assinatura nova (como a de 16/10): o tratamento é o mesmo que o Jean assinou em 15/10/2026.
