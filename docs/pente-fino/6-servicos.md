# Pente fino da camada 6: Serviços de fora e configurações fora do código

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

> Prompt completo para uma conta do Claude Code que **não** viu a conversa que o criou. Ele trabalha sozinho, do
> começo ao fim, com os dois repositórios (`BlushingMoonlight/rxsync-sistema` e `BlushingMoonlight/rxsync`). Comece
> lendo este arquivo inteiro.

Esta camada revisa **o que mora fora do código**: Evolution, Chatwoot, Asaas (o da RXSync e o das clínicas), Resend,
OpenAI, SerpAPI, Reservio, Google (Analytics, Ads, Search Console), BrasilAPI, GitHub, o servidor (Hostinger e Dokploy)
e o domínio. Você só confere o que dá pelo repositório; o que só o Jean vê nos painéis vira uma **lista de conferência
para ele, passo a passo no iPad**, dentro do relatório.

## As 4 regras (copiadas do `docs/mapa/pacotes.md`, sem resumir)

1. **O objetivo é que o que JÁ EXISTE funcione sem bug.** Nada novo: nenhum recurso, nenhuma tela, nenhum serviço.
2. **Não trocar o que funciona por algo "melhor" ou "mais moderno".** Não refatorar, não reorganizar, não renomear, não
   mudar a estrutura.
3. **Bug** = algo que não faz o que o próprio sistema promete (na tela, no texto, nos Termos, no mapa ou numa decisão
   registrada), que quebra, perde dado, cobra errado, manda mensagem errada ou expõe dado. Gosto pessoal, estilo de
   código e "poderia ser assim" **não** são bug.
4. **Nenhuma Issue nova.** Nada de lista de "melhorias" ou de "ideias".

Além delas: **se não houver bug, escreva "sem bug" e não invente achado.** Uma camada sem achado é um resultado bom.

## Antes de começar

1. Leia o `CLAUDE.md` dos dois repositórios: as regras de PR, de SQL, de mapa, de decisões e de caminhos valem aqui.
2. Leia o que é desta camada:
   - `docs/mapa/camadas.md`, seção "6. Serviços de fora";
   - `docs/inventario.md` inteiro (onde fica cada serviço, quem chama o n8n de fora, os fornecedores);
   - `docs/mapa/funcionalidades.md`, seção 9 (integrações) e as ligações entre os ambientes;
   - a Política (seção 6, quem trata dados) e os Termos (Anexo II, item 9);
3. Prepare o ambiente de testes (o mesmo da camada inteira):
   - `rxsync-sistema`: `service postgresql start`, depois `export PGHOST=127.0.0.1 PGUSER=postgres` e
     `node scripts/rodar_cenarios.mjs --modelo` (monta o banco-modelo); `node scripts/rodar_testes.mjs` roda tudo;
   - `rxsync`: os testes de tela precisam do Playwright com o Chromium;
     `node scripts/testes_tela.mjs` roda todos.
4. Rode os testes **antes** de mexer e guarde o resultado: o que já falha antes não é achado seu, mas entra no
   relatório como "já falhava".
5. Esta camada não mexe em workflow. Se um achado pedir mudança num workflow, ele vai para a camada 1 (n8n): anote
   no relatório e não corrija aqui. Se mesmo assim precisar mexer, **peça antes a cópia nova do n8n** (uma linha com a
   data e o motivo em `.github/backup-agora`, direto na `main`, e espere o commit `[backup]`).

## A lista de conferência (peça por peça)

Olhe **cada** peça da lista abaixo. Para cada uma, a pergunta é sempre a mesma: ela faz o que o próprio sistema
promete (na tela, no texto, nos Termos, no mapa, numa decisão), sem quebrar, perder dado, cobrar errado, mandar
mensagem errada ou expor dado? A lista completa das peças, com os totais, está no `docs/mapa/camadas.md` (seção
"6."). Anote no relatório cada peça olhada, mesmo as sem achado (uma linha basta).

**Pelo repositório (você confere):**

1. Cada serviço que o código chama está no inventário, na Política (seção 6) e nos Termos (Anexo II), e vice-versa.
2. Os endereços: o do n8n é o definitivo (DEC-052) em todo lugar; nenhum `n8n.rxsync.com.br`; o site só chama o n8n.
3. As credenciais pelo nome em cada workflow são as que o inventário diz (o Asaas sandbox onde o mapa diz sandbox).
4. Os webhooks que os serviços chamam conferem a assinatura ou o token, como o inventário promete.
5. O que o código espera de cada serviço (formato da resposta, códigos de erro) bate com o que o simulador finge.

**Pelo Jean (você escreve a lista, ele confere no iPad):** para cada serviço, os passos exatos, um por linha, com o
que ele deve ver. Exemplos do formato: "Chatwoot › Settings › Integrations › Webhooks: o endereço é
`https://rxsync-n8n-…/webhook/chatwoot` e a assinatura está ligada"; "Asaas › Integrações › Webhooks: um só, para
`/webhook/asaas`, com o token"; "Dokploy › n8n › Environment: `EXECUTIONS_DATA_MAX_AGE=168`". Inclua: o webhook
do Chatwoot, do Asaas, do Resend; as instâncias da Evolution; as variáveis do n8n no Dokploy; o DNS do domínio e o
GitHub Pages; os segredos das Actions (só o nome, nunca o valor); o GA4 (eventos-chave) e o Google Ads (conversões);
o Search Console (verificado e o sitemap enviado); os dois fatores na Hostinger e no Dokploy.

## Como provar cada bug

Um achado só vira bug com prova. A prova é **um teste que falha antes da correção e passa depois**, do tipo que o
repositório já usa:
- para o que está no repositório, um cenário ou uma regra de verificador, como nas outras camadas;
- para o que só o painel do serviço mostra, a lista do Jean; o achado só vira bug quando ele confirmar;
- se não der para provar com teste (só acontece no serviço de verdade), descreva o passo a passo para reproduzir e
  marque como "sem prova automática". Não corrija sem prova; leve para as decisões do Jean.

No relatório, cada bug tem: onde (arquivo e linha, ou workflow e nó, ou tabela e função), o que o sistema promete
(com a fonte: tela, Termos, mapa, DEC), o que acontece, o teste que prova e o pacote do `docs/mapa/pacotes.md`.

## A correção: a menor mudança possível

- Mude só o necessário para o teste que prova passar. Nada de refatorar, renomear, reorganizar ou "aproveitar".
- SQL: um arquivo novo, no próximo número livre (nunca edite um aplicado); os dois `SET LOCAL` no começo; a função
  copiada por inteiro, com o comentário dizendo de onde veio e o que mudou.
- Workflow: mude o nó do bug, mantenha o `id` e os nomes; rode o `verificar.mjs`.
- Tela: siga o `docs/front/metodo.md`; se a correção muda a tela, preencha "Fluxo e design" no PR.
- Todo PR que muda um fluxo atualiza a página do mapa (`docs/mapa/`) e, se for decisão nova, o `docs/decisoes.md`.
- Rode os testes da camada inteira depois de corrigir; nada que passava pode passar a falhar.

## O que é decisão do Jean (não corrigir)

Não corrija; liste no relatório, com as opções e a recomendação, quando:
- um serviço configurado de um jeito que o repositório não diz qual é o certo;
- trocar o Asaas sandbox pela produção ou mudar um plano de serviço (custo);
- o código e o documento discordam e não está claro qual dos dois está certo;
- a correção muda o que a clínica, o paciente ou o visitante vê de um jeito que não é só consertar;
- a correção mexe em dinheiro, em prazo de guarda de dado ou no texto dos Termos e da Política.

## A entrega

1. **Relatório:** `docs/auditorias/AAAA-MM-DD-pente-fino-camada-6-servicos.md` (no `rxsync-sistema`, nunca no
   `rxsync`, que é público), com: a base (o commit de cada repositório), as peças olhadas (todas), os bugs (com a prova),
   as decisões do Jean (com as opções), o que já falhava antes e, se for o caso, "sem bug". Acrescente a linha na tabela
   do `docs/auditorias/LEIA-ME.md` (a coluna Issues fica "nenhuma").
2. **Correções** no menor número de PRs (de preferência um por repositório), em português, no modelo de PR de cada
   repositório, com "O que muda" e "O que conferir" (passos que o Jean faz no iPad). Cada PR aponta para a `main`.
3. **Ordem do Merge** escrita em cada PR quando houver mais de um (o `rxsync-sistema` antes do `rxsync` quando o
   site depende do servidor).
4. **Andamento:** no PR do relatório, marque a caixa da camada 6 no `docs/pente-fino/LEIA-ME.md`.
5. Rode `node scripts/verificar.mjs` (e `node scripts/verificar_site.mjs` no `rxsync`, se mexer lá) antes de abrir
   cada PR.
   A lista de conferência do Jean fica numa seção própria do relatório, numerada, e o PR pede que ele responda cada
   item com "ok" ou com o que viu.
6. Ao terminar, diga ao Jean em até 5 linhas: quantos bugs, quantas decisões dele e os links dos PRs na ordem do Merge.

**Nada de Issue nova.** Nada de lista de melhorias. Se não houver bug: o relatório diz "sem bug" e só o relatório
vai no PR.
