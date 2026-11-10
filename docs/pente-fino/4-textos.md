# Pente fino da camada 4: Textos que saem para as pessoas

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

> Prompt completo para uma conta do Claude Code que **não** viu a conversa que o criou. Ele trabalha sozinho, do
> começo ao fim, com os dois repositórios (`BlushingMoonlight/rxsync-sistema` e `BlushingMoonlight/rxsync`). Comece
> lendo este arquivo inteiro.

Esta camada revisa **o texto** de tudo o que sai para alguém: os e-mails (27 nós em 13 workflows e os montados no
banco), as mensagens do WhatsApp ao paciente e à clínica (31 nós), os avisos internos (83 chamadas), as notificações e
os 5 prompts de IA que geram texto. A lógica de quando sai é da camada 1 ou 2; aqui é o que está escrito.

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
   - `docs/mapa/camadas.md`, seção "4. Textos" (de onde sai cada texto);
   - `docs/mapa/painel-novo.md`, seções 2 (dicionário), 3 (caminhos que o servidor cita) e 4 (os e-mails);
   - `docs/front/metodo.md`, regras 10 e 22 (texto sem jargão e a linguagem do CFM);
   - os Termos vigentes (`rxsync/termos/2026-11-v8.html`) e a Política (`rxsync/privacidade.html`): o texto não pode prometer o que eles não prometem;
   - `docs/auditorias/2026-10-27-emails-escuro-teclado.md` (como os e-mails já foram olhados no Gmail e no Outlook);
3. Prepare o ambiente de testes (o mesmo da camada inteira):
   - `rxsync-sistema`: `service postgresql start`, depois `export PGHOST=127.0.0.1 PGUSER=postgres` e
     `node scripts/rodar_cenarios.mjs --modelo` (monta o banco-modelo); `node scripts/rodar_testes.mjs` roda tudo;
   - `rxsync`: os testes de tela precisam do Playwright com o Chromium;
     `node scripts/testes_tela.mjs` roda todos.
4. Rode os testes **antes** de mexer e guarde o resultado: o que já falha antes não é achado seu, mas entra no
   relatório como "já falhava".
5. **Antes de mexer em qualquer workflow, peça a cópia nova do n8n:** acrescente uma linha com a data e o motivo em
   `.github/backup-agora`, direto na `main` do `rxsync-sistema` (é o único commit permitido na `main`, além dos `[backup]`).
   Espere o commit `[backup] cópia do n8n …` chegar (alguns minutos) e só então crie o ramo do PR a partir da `main`
   atualizada. Nunca edite um workflow em cima de uma cópia velha.

## A lista de conferência (peça por peça)

Olhe **cada** peça da lista abaixo. Para cada uma, a pergunta é sempre a mesma: ela faz o que o próprio sistema
promete (na tela, no texto, nos Termos, no mapa, numa decisão), sem quebrar, perder dado, cobrar errado, mandar
mensagem errada ou expor dado? A lista completa das peças, com os totais, está no `docs/mapa/camadas.md` (seção
"4."). Anote no relatório cada peça olhada, mesmo as sem achado (uma linha basta).

Para **cada** texto, na ordem da tabela do `camadas.md`:

1. **Para quem vai** (paciente, clínica, Jean) e **se pode ir:** nenhum dado de paciente em aviso interno; nenhum
   token, link de painel com token ou endereço do n8n em e-mail; o e-mail só para o endereço do banco.
2. **Diz a verdade:** valores, datas, prazos e nomes batem com o que o sistema faz (o vencimento, os 7 dias, os 15 dias,
   o plano, o nome do botão que a pessoa vai tocar).
3. **Caminhos e nomes:** todo "Agenda › Horários" existe como toque (o `verificar.mjs` confere); o nome é o do dicionário.
4. **CFM e LGPD:** nada de "melhor", "garante", "100%", promessa de resultado, orientação clínica; a assistente se
   apresenta como assistente; a resposta da equipe vai ao paciente citada e sem alteração.
5. **Variáveis:** cada `{{ }}` e cada concatenação tem valor em todos os casos (nada de "Olá, undefined", "R$ NaN",
   data em formato errado, singular e plural trocados).
6. **E-mails:** a moldura da P12, o assunto, o texto alternativo, o link certo (página do `rxsync.com.br`).
7. **Prompts de IA:** as regras fixas que o sistema promete (não diagnosticar, não prescrever, passar para a equipe,
   não inventar preço) estão no prompt em vigor.

## Como provar cada bug

Um achado só vira bug com prova. A prova é **um teste que falha antes da correção e passa depois**, do tipo que o
repositório já usa:
- um **cenário do simulador** que confere o texto que sai (`_espera` com o trecho certo, `_nao_espera` com o errado);
- para o e-mail montado no banco, um teste `scripts/cenarios/NN_assunto_teste.sql` (como os `29_emails_*_teste.sql`);
- para regra que vale em todo texto, uma conferência no `verificar.mjs` (sem pegar o que está certo);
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
- o texto está certo, mas o Jean pode preferir outro tom (é gosto, não bug: não entra nem nas decisões);
- o texto do Termos ou da Política e o da mensagem discordam (qual vale é escolha do Jean);
- o código e o documento discordam e não está claro qual dos dois está certo;
- a correção muda o que a clínica, o paciente ou o visitante vê de um jeito que não é só consertar;
- a correção mexe em dinheiro, em prazo de guarda de dado ou no texto dos Termos e da Política.

## A entrega

1. **Relatório:** `docs/auditorias/AAAA-MM-DD-pente-fino-camada-4-textos.md` (no `rxsync-sistema`, nunca no
   `rxsync`, que é público), com: a base (o commit de cada repositório), as peças olhadas (todas), os bugs (com a prova),
   as decisões do Jean (com as opções), o que já falhava antes e, se for o caso, "sem bug". Acrescente a linha na tabela
   do `docs/auditorias/LEIA-ME.md` (a coluna Issues fica "nenhuma").
2. **Correções** no menor número de PRs (de preferência um por repositório), em português, no modelo de PR de cada
   repositório, com "O que muda" e "O que conferir" (passos que o Jean faz no iPad). Cada PR aponta para a `main`.
3. **Ordem do Merge** escrita em cada PR quando houver mais de um (o `rxsync-sistema` antes do `rxsync` quando o
   site depende do servidor).
4. **Andamento:** no PR do relatório, marque a caixa da camada 4 no `docs/pente-fino/LEIA-ME.md`.
5. Rode `node scripts/verificar.mjs` (e `node scripts/verificar_site.mjs` no `rxsync`, se mexer lá) antes de abrir
   cada PR.
6. Ao terminar, diga ao Jean em até 5 linhas: quantos bugs, quantas decisões dele e os links dos PRs na ordem do Merge.

**Nada de Issue nova.** Nada de lista de melhorias. Se não houver bug: o relatório diz "sem bug" e só o relatório
vai no PR.
