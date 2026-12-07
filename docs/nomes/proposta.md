# O padrão dos nomes (proposta da #265, etapa 2)

**O que é:** o padrão de nomes do sistema numa página, para o Jean aprovar de uma vez. **Para quem:** o Jean, e depois
quem for renomear. As regras são as que o Jean já aprovou na [DEC-239](../decisoes.md#dec-239) (02/12/2026), mais 2
escolhas novas que o [levantamento de 07/12](levantamento.md) mostrou. **Nada foi renomeado.**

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
    clínica lê; "cliente" só na Central e no código. A assistente que atende os pacientes é **a assistente**; o nome
    que cada clínica dá a ela (como a "Rúbia" dos testes) não vira nome do produto.

**Ficam como estão (exceções escritas):** `cliente_id`, `cadastro` e as colunas da planilha, `conta_id` (a conta do
Chatwoot), os `status` e `estado` de hoje, `utm_*`, o caminho `/webhook/autoedicao`, `painel-novo.md`, os caminhos
`/assistente-dono` e as colunas `dono_*`, os nomes das ferramentas da IA (`ver_grade`) e "Maria" nos nomes internos.

## O que mudaria, se aprovado (sem nada do que a clínica vê)

| Pacote | O que leva | Tamanho |
|---|---|---|
| **B. n8n** | 4 nomes de workflow (04, 05, 13, 24), 7 webhooks, 6 agendamentos, 8 notas, 3 maiúsculas, "Precisam de você" → "Precisa de você", a nota "24 nós" → 25; a linha da "Rúbia" no `CLAUDE.md` | 28 nós e 4 arquivos; ~55 ligações nos workflows, ~50 cenários, 42 citações de "Precisam" |
| **C. `token_autoedicao` → `chave_interna`** | 1 SQL (a coluna, 16 funções, 1 índice), 6 workflows, cenários, mapa | ~72 trocas em 46 arquivos |
| **D. site** | `csp_teste.mjs` → `csp_comum.mjs`; `painel_precisam.mjs` → `painel_precisa.mjs` | 2 arquivos, 13 `import`; par com o sistema só se o mapa citar |
| **E. credencial do Asaas** | "Asaas Sandbox" → "Asaas RXSync" | vai no PR do B-02 (25 nós) |
| **F. conferência** (Q-NOM-2) | o `verificar.mjs` passa a acusar webhook, agendamento, nota principal e coluna nova fora das regras 3 a 6 | 1 script |

**Ordem:** B, C, D e F, um PR por pacote, cada um com a cópia nova do n8n antes, uma DEC e os testes verdes; E com o
B-02. A Fase 4 terminou em 04/12, então nada mais espera. Ao fim do último, a #265 fecha.

## Escolhas para o Jean

- **Q-NOM-1. A coluna da situação.** A DEC-239 disse `situacao` para tabela nova, mas duas tabelas da Maria
  (`maria_saida`, `leads_marcas`) usaram `estado`. *Sugestão:* a regra fica `situacao`; as duas ficam como estão
  (renomear recriaria 16 funções e mexeria em 3 workflows, por nenhum ganho para quem usa) e a conferência do Pacote F impede o próximo desvio.
- **Q-NOM-2. Conferir as regras sozinho.** O que o `verificar.mjs` confere ficou no padrão; o que só estava escrito
  escorregou. *Sugestão:* sim, o Pacote F, depois do B (para não acusar os nomes que o B troca).

Para aprovar: "ok no padrão, Q-NOM-1 e Q-NOM-2 como sugerido" (ou o que mudar).
