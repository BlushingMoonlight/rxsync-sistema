# O padrão dos nomes (a proposta da #265, etapa 2, aprovada)

**O que é:** o padrão de nomes do sistema numa página, que o Jean aprovou de uma vez em 14/12/2026 ("ok no padrão,
Q-NOM-1 a Q-NOM-3 como sugerido"; [DEC-378](../decisoes.md#dec-378)). **Para quem:** quem der nome a qualquer peça nova. As regras são as que o Jean já aprovou na [DEC-239](../decisoes.md#dec-239) (02/12/2026), mais 3
escolhas novas que o [levantamento de 07/12](levantamento.md) mostrou (as Q-NOM, no fim; o que é novo está marcado "(novo)"). Os seis pacotes (A a F) saíram; o E saiu como "Asaas", não "Asaas RXSync" ([DEC-390](../decisoes.md#dec-390)), e a #265 fechou ([DEC-409](../decisoes.md#dec-409)).

## As regras

1. **Workflow:** `NN - Área - Nome`, com o nome do dicionário. *Antes:* "Painel do cliente". *Depois:* "Painel da clínica".
2. **Nó:** começa pelo que faz, em português; depois da primeira palavra, minúscula (menos nome próprio). Nó novo usa
   Ler, Enviar, Gravar ou Conferir; os de hoje ficam. *Antes:* "Marcar Pago". *Depois:* "Marcar pago".
3. **Webhook:** `Webhook` ou `Webhook (assunto)`. *Antes:* "Cobrar agora". *Depois:* "Webhook (cobrar agora)".
4. **Agendamento:** "A cada N minutos", "A cada hora", "Todo dia às 4h". *Antes:* "De hora em hora". *Depois:* "A cada hora".
5. **Nota:** a principal se chama `Leia-me`; as outras, `Nota: assunto`.
6. **Tabela e coluna:** português, minúsculas, `_`; tabela no plural, com o prefixo da área; data e hora de um
   acontecimento em `*_em`; a situação de um registro em `situacao` (Q-NOM-1).
7. **Função:** `rx_` + área + assunto + verbo (`rx_chat_pedido_gravar`). Só função nova; as de hoje ficam.
8. **Arquivos:** SQL `NNN_assunto.sql`; script do site `<página>_<assunto>.mjs`, e o ajudante comum termina em
   `_comum`. Página publicada nunca muda de endereço. Pasta nova usa `LEIA-ME.md`.
9. **Credencial:** diz o serviço e o dono, nunca o ambiente. *Antes:* "Asaas Sandbox". *Depois:* "Asaas RXSync".
10. **Palavras:** a do dicionário (`docs/mapa/painel-novo.md`, seção 2) em tudo que se lê. "Clínica" para quem a
    clínica lê; "cliente" só na Central e no código. (novo, Q-NOM-3) A assistente que atende os pacientes é **a assistente**; o nome
    que cada clínica dá a ela (como a "Rúbia" dos testes) não vira nome do produto.

**Ficam como estão (exceções escritas):** `cliente_id`, `cadastro` e as colunas da planilha, `conta_id` (a conta do
Chatwoot), os `status` de hoje e o `estado` da `maria_saida` e da `leads_marcas` (Q-NOM-1), `utm_*`, o caminho `/webhook/autoedicao`, `painel-novo.md`, os caminhos
`/assistente-dono` e as colunas `dono_*`, os nomes das ferramentas da IA (`ver_grade`) e "Maria" nos nomes internos.

## O que mudou (sem nada do que a clínica vê)

| Pacote | O que leva | Tamanho | Situação |
|---|---|---|---|
| **B. n8n** | 4 nomes de workflow (04, 05, 13, 24), 7 webhooks, 6 agendamentos, 8 notas, 3 maiúsculas, "Precisam de você" → "Precisa de você", a nota "24 nós" → 25; (novo, Q-NOM-3) a linha da "Rúbia" no `CLAUDE.md` | 1 PR; 4 arquivos renomeados, 28 nós com nome novo e cerca de 140 trocas (nos workflows, em uns 50 testes e 37 citações de "Precisam") | saiu em 12/12 ([DEC-362](../decisoes.md#dec-362)); a linha da "Rúbia" já tinha saído do `CLAUDE.md` ([DEC-308](../decisoes.md#dec-308)) |
| **C. `token_autoedicao` → `chave_interna`** | 1 SQL (a coluna, 16 funções, 1 índice), 6 workflows, cenários, mapa | 1 PR; cerca de 70 trocas em 46 arquivos, mais 1 SQL | saiu em 13/12 ([DEC-376](../decisoes.md#dec-376)) |
| **D. site** | `csp_teste.mjs` → `csp_comum.mjs`; (novo, Q-NOM-3) `painel_precisam.mjs` → `painel_precisa.mjs` | 1 PR no site; 2 arquivos renomeados e 13 trocas; par com o sistema só se o mapa citar | o `csp_comum.mjs` saiu em 14/12 ([DEC-377](../decisoes.md#dec-377)); o `painel_precisa.mjs` também, com o mapa aqui ([DEC-380](../decisoes.md#dec-380)) |
| **E. credencial do Asaas** | "Asaas Sandbox" → "Asaas RXSync" | nenhum PR próprio: foi no B-02 (25 nós) | saiu em 14/12 como "Asaas" (o Jean renomeou no n8n; [DEC-390](../decisoes.md#dec-390)) |
| **F. conferência** (Q-NOM-2) | o `verificar.mjs` passa a acusar webhook, agendamento, nota principal e coluna nova fora das regras 3 a 6 | 1 PR; 1 arquivo | saiu em 14/12 ([DEC-379](../decisoes.md#dec-379)) |

**Ordem:** B, C, D, E e F, um PR por pacote (o E, junto com o B-02), cada um com uma DEC e os testes verdes, já saíram; a #265 fechou ([DEC-409](../decisoes.md#dec-409)).

## As escolhas do Jean (respondidas em 14/12/2026, DEC-378)

- **Q-NOM-1. A coluna da situação.** A DEC-239 disse `situacao` para tabela nova, mas duas tabelas da Maria
  (`maria_saida`, `leads_marcas`) usaram `estado`. *Sugestão:* a regra fica `situacao`; as duas ficam como estão
  (renomear recriaria 7 funções e mexeria em 2 workflows, o 44 e o 45, por nenhum ganho para quem usa) e a conferência do Pacote F impede o próximo desvio.
- **Q-NOM-2. Conferir as regras sozinho.** O que o `verificar.mjs` confere ficou no padrão; o que só estava escrito
  escorregou. *Sugestão:* sim, o Pacote F, depois do B (para não acusar os nomes que o B troca).
- **Q-NOM-3. Os 3 acertos novos, fora da DEC-239.** (a) Regra 10: a assistente dos pacientes é "a assistente";
  "Rúbia" é o nome que a clínica inventada dos testes dá a ela, e não vira nome do produto (sai do `CLAUDE.md`; o
  título do `rubia-naturalidade.md` passa a "a assistente das clínicas", o arquivo fica); (b) a linha do `CLAUDE.md`
  no Pacote B; (c) `painel_precisam.mjs` → `painel_precisa.mjs` no Pacote D, o nome do bloco desde a DEC-187.
  *Sugestão:* sim aos três.

**Respostas** (o Jean, 14/12/2026: "ok no padrão, Q-NOM-1 a Q-NOM-3 como sugerido"):

- Q-NOM-1 → [DEC-378](../decisoes.md#dec-378): `situacao` para tabela nova; a `maria_saida` e a `leads_marcas` ficam com
  `estado`, como exceção escrita.
- Q-NOM-2 → [DEC-379](../decisoes.md#dec-379): o Pacote F, o `verificar.mjs` confere as regras 3 a 6.
- Q-NOM-3 → [DEC-378](../decisoes.md#dec-378) e [DEC-380](../decisoes.md#dec-380): a assistente é "a assistente" na
  documentação (o título do `front/rubia-naturalidade.md` mudou, o arquivo ficou); o `painel_precisa.mjs` no site.
