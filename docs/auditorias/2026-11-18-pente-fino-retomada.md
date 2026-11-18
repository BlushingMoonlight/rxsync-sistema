# Pente fino: retomada das camadas 2, 1, 4 e 3, 18/11/2026

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

O pente fino parou em 03/11/2026, depois das camadas 2 (banco), 1 (n8n), 4 (textos) e 3 (interface). Esta retomada
passa as mesmas regras dessas 4 camadas **só no que mudou ou entrou depois** de cada relatório, para as próximas camadas
(6, 5, 7 e 8) valerem para o sistema de hoje. As regras são as do [`pacotes.md`](../mapa/pacotes.md): só bug com prova,
nada novo, não trocar o que funciona, nenhuma Issue.

## Base

| Camada | Base do relatório antigo | Comparado com |
| --- | --- | --- |
| 2 · Banco | `rxsync-sistema` `08d368e` | `rxsync-sistema` `785a054` (a `main` de 18/11/2026) |
| 1 · n8n | `rxsync-sistema` `f2704cc` | o mesmo |
| 4 · Textos | `rxsync-sistema` `31a37c0` e `e756c3b` | o mesmo |
| 3 · Interface | `rxsync-sistema` `9a12d63` e `876e21d`; `rxsync` `12a3e30` | `rxsync` `69c7861` (a `main` de 18/11/2026) |

Desde as bases: 37 merges no `rxsync-sistema` (o `sql/091` ao `sql/102`, os grupos A a D, a prospecção mais simples, o
fim do `?t=`, o fim do painel antigo e o das demonstrações por link) e 21 no `rxsync`. O que os próprios PRs do pente fino
mudaram (o `sql/088` a `sql/091` e as correções dos workflows 10, 12, 20, 23, 24 e 30) já foi testado por eles e não
entra de novo.

Antes de mexer no workflow 31, a cópia nova do n8n foi pedida em `.github/backup-agora` (commit `3956b0b` na `main`). A
Action "Cópia diária do n8n" rodou nesse commit (sucesso) e não trouxe nada: o `n8n/` do repositório é o mesmo da produção.

**Testes antes de qualquer mudança:** `node scripts/rodar_testes.mjs` passou inteiro (banco-modelo, o `sql/102` de novo,
864 cenários, os 20 testes de SQL, publicação, assinaturas, VAPID e a trava do e-mail); `node scripts/verificar.mjs`,
"Tudo certo (33 workflows)"; no `rxsync`, o `verificar_site.mjs` deu "Tudo certo (44 páginas)" e, aqui, os 21 primeiros testes de tela passaram no
Chrome; o `painel_alcance.mjs` ficou parado mais de 20 minutos neste ambiente e a rodada foi interrompida (os testes
depois dele não rodaram aqui). O "Conferir pull request" do `rxsync` no último PR da `main` de hoje (o #135, commit
`1d7f261`) rodou todos os testes de tela, no Chrome e no Safari, e passou. **Nada já falhava.** Este PR não mexe no site.

## O que foi lido (por inteiro)

| Camada | Peça | Como | Resultado |
| --- | --- | --- | --- |
| 2 | `sql/092` a `sql/102` (11 arquivos, 417 KB) | cada função comparada linha a linha com a versão anterior em vigor (a do SQL de antes), e a nova lida inteira; o que não é função (ALTER, DROP, DELETE, as conferências) lido inteiro | sem bug; **D-R1** |
| 2 | as chamadas que sobraram | no banco-modelo: nenhuma função em vigor chama uma assinatura apagada (`sql/101`), as tabelas e funções das demonstrações, `painel_reenvios`, `rx_email_painel_novo` ou o "Sugerir melhorias"; `creditos_mes` só sobra no público, onde vale | sem bug |
| 1 | workflows 02, 04, 06, 10, 12, 13, 23, 24, 26, 29, 31, 32, 40 e 53 | cada nó que entrou ou mudou, lido inteiro (o código, o SQL, os parâmetros, a credencial, o tratamento de erro e as ligações); o 43 saiu | **R-01** (31) |
| 4 | e-mails do `sql/093` (encerramento, exclusão a pedido, congelar, reativar, e-mail de entrada), do `sql/100` (senha, convite, "Reenviar o endereço do painel", "Encerrar todos os acessos") e o do 31 com as três planilhas; os avisos novos do 31, do 06 e do 13; as regras dos lugares das assistentes (geradas) | lidos contra a Política v23, os Termos v8, o dicionário e a lista dos caminhos (o `verificar.mjs` confere os caminhos e a moldura) | sem bug (o e-mail do encerramento só ficava errado pela falha do R-01) |
| 3 | `painel/fonte/` 01, 02, 03, 04, 08, 10, 11, 12, 99 e `pagina.html`; `central/fonte/` 01 a 05, 07, 08, 10, `pagina.html` e os estilos; `index.html`, `painel-da-clinica/index.html`, `contratar.html`, `onboarding.html`, `privacidade.html`, `assistente-whatsapp-clinica/index.html`, os guias mudados | o diff desde a base, lido inteiro, contra o que o servidor espera (ações e campos) e o mapa | sem bug nas telas |

## Bug

### R-01: a clínica congelada que a Central encerra nunca é encerrada nem tem os dados apagados

- **Onde:** workflow 31 (Gestão de assinantes), nó "Decidir": o ramo `status === 'Congelado'` (do `sql/093`, DEC-206)
  vem antes do cancelamento agendado e termina com `continue`. Pacote: **P11** (o 31), com o P12 e o P19 (os dados).
- **O que o sistema promete:** na Central, a clínica congelada tem "Excluir a clínica" (sem o pedido: o `sql/093` grava
  `cancelar_em` = hoje) e "Agendar o cancelamento" (o `rx_central_cliente` aceita). O e-mail que a clínica recebe diz
  "Nos próximos 15 dias, até …, você pode pedir … Depois disso, os dados de atendimento são apagados"; a cláusula 19.3
  dos Termos e a Política v23 ("Contrato encerrado": 15 dias, depois eliminação segura); DEC-205 ("sem o pedido: encerra
  hoje … os dados saem em 15 dias").
- **O que acontecia:** no dia do `cancelar_em`, o 31 via a situação "Congelado" e pulava a clínica. Ela nunca virava
  "Cancelado", os dados nunca eram apagados (ficavam guardados sem prazo, contra o e-mail, os Termos e a Política) e o 31
  continuava avisando o fim do congelamento a cada 7 dias. Como a lista "Todas" da Central tira quem tem o encerramento
  para hoje ou antes, a clínica ainda sumia da vista.
- **Prova:** `scripts/cenarios/31_congelado_encerrado.json`: uma congelada com `cancelar_em` de hoje e outra com o
  cancelamento só em dezembro. Com o 31 de antes, falha ("faltou: "acao":"cancelar"": a saída do "Decidir" só tinha o
  aviso do congelamento). Depois, passa: a primeira segue para o cancelamento de sempre e a segunda continua só com o
  aviso do prazo.
- **Correção (a menor):** uma linha no "Decidir": o ramo do congelamento vale só enquanto o `cancelar_em` não chegou;
  no dia, a clínica segue o cancelamento de sempre (cancelar no Asaas, que já não tem assinatura e responde como antes,
  desconectar, "Cancelado" e, 15 dias depois, os dados apagados). O `id` dos nós e os nomes não mudam. O mapa
  ([financeiro](../mapa/financeiro.md), "Congelar, reativar e excluir pela Central") diz o caso.

## Decisão do Jean (não corrigida)

### D-R1: reativar uma clínica do plano anual à vista com o vencimento sugerido

- **Onde:** `rx_central_clinicas`, `cliente_descongelar` (`sql/093`), e a folha "Reativar" da Central
  (`central/fonte/05_clientes.js`).
- **O que acontece:** o vencimento sugerido é o vencimento que a clínica tinha mais os dias congelados (DEC-206: "o fim do
  ano contratado anda junto"). No plano anual à vista, a assinatura do Asaas é anual (`YEARLY`), e o próximo vencimento
  pode estar a até 12 meses. Mas o servidor e o campo de data aceitam só **até 90 dias depois de hoje**. Com o sugerido
  além disso, o "Reativar" recusa ("Escolha o próximo vencimento: depois de hoje e em até 90 dias"), e a única saída na
  tela é escolher uma data em até 90 dias, que cobra o ano inteiro de novo antes do fim do ano já pago. No plano mensal
  e no anual em 12 vezes, o sugerido fica dentro dos 90 dias e não há problema.
- **Por que não foi corrigido:** mexe em dinheiro e o código discorda da decisão sem estar claro qual dos dois vale (as
  regras do pente fino). Hoje não há clínica do anual à vista congelada que se saiba; o caso aparece no primeiro uso.
- **Opções:**
  - **A:** o limite de 90 dias passa a valer só para o plano mensal e o anual em 12 vezes; no anual à vista, o limite é o
    sugerido (até 12 meses). Um SQL novo com a `rx_central_clinicas` copiada e o campo da Central.
  - **B:** manter os 90 dias e, no anual à vista, o Jean combina com a clínica e lança a diferença à mão (registrar numa
    decisão).
- **Recomendação:** A, porque é o que a DEC-206 já promete.

## O que mudou nas peças (para as próximas camadas)

| Peça | Nos relatórios de 03/11 | Hoje |
| --- | --- | --- |
| Workflows (sem o 42) | 33 workflows, 1.114 nós | 32 workflows, 1.113 nós (o 43 saiu) |
| SQL | 87 + 11 do histórico + 1 | 102 + 11 do histórico + 1 |
| Tabelas com dono | 109 | 103 |
| Funções com dono | 449 | 441 |
| Gatilhos | 13 | 13 |
| Prazos de limpeza | 28 linhas | 26 |
| Cenários e testes de SQL | 850 e 17 | 865 e 20 |
| Páginas do site | 30 + 6 guias | 25 + 6 guias |
| E-mails nos workflows e avisos internos | 27 nós e 83 chamadas | 26 nós e 85 chamadas |
| Política | v21 | v23 |

O [`camadas.md`](../mapa/camadas.md) e o [`pacotes.md`](../mapa/pacotes.md) foram recontados com esses totais e as
peças novas (P10: `assistente_propostas` e `rx_assistente_ajuste_*`; P12: `rx_dados_clinica_csv` e `rx_csv_celula`; P13:
`rx_clinica_apagar_ja` e `rx_central_ia_caminho_aviso`; P14: a Prospecção em 5 passos e sem o "Sugerir melhorias"). Os
quatro relatórios de 03/11 ganharam a seção "Retomada de 2026-11-18". Para a camada 8: a `rx_clinica_teste_apagar_ja`
ficou sem uso desde o `sql/093` (entrou em "Peças mortas ou sem uso").

## Depois da correção

- `node scripts/rodar_testes.mjs`: tudo verde, com 865 cenários (o novo inclusive).
- `node scripts/verificar.mjs`: "Tudo certo (33 workflows)".
- Nenhuma Issue aberta. Nenhum PR no `rxsync` (a correção é só no workflow 31).
