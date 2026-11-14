# Pente fino por camada

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

O pente fino da RXSync feito **uma camada por vez** (onde a peça mora: n8n, banco, interface, textos, GitHub, serviços
de fora, documentos; e, por último, a limpeza e a organização). Cada arquivo desta pasta é um **prompt completo e
independente**: uma conta do Claude Code que nunca viu a conversa que o criou consegue fazer a camada inteira só com ele
e com os dois repositórios.

- **O que é cada camada e as peças dela:** [`docs/mapa/camadas.md`](../mapa/camadas.md).
- **De que pacote é cada peça (e o peso):** [`docs/mapa/pacotes.md`](../mapa/pacotes.md).
- **As regras:** as 4 do topo do `pacotes.md` (só bug, nada novo, não trocar o que funciona, nenhuma Issue), copiadas
  em cada prompt.

## Para começar (o Jean cola esta frase)

```
Leia docs/pente-fino/LEIA-ME.md e faça a próxima camada
```

## Como a conta que executa trabalha

1. Leia este arquivo e veja no **Andamento** a primeira caixa sem marca: essa é a próxima camada.
2. Abra o arquivo dela e siga do começo ao fim. Ele diz o que ler, o que olhar peça por peça, como provar, como corrigir,
   o que é decisão do Jean e o que entregar.
3. Uma camada por vez. Não comece a seguinte sem a anterior ter o PR do relatório aberto.
4. No PR do relatório, marque a caixa da camada abaixo (de `[ ]` para `[x]`), com a data e o link do relatório.
5. Antes de mexer em qualquer workflow: peça a cópia nova do n8n (uma linha em `.github/backup-agora`, direto na `main`)
   e espere o commit `[backup]`.
6. Se não houver bug, o relatório diz **"sem bug"**. Não invente achado.

## A ordem

Do que segura mais regra para o que descreve as regras. O banco vem primeiro porque é onde fica a regra de dinheiro, de
agenda, de permissão e de prazo que os workflows e as telas chamam; os documentos, por último, porque são conferidos
contra o código já revisado. A limpeza e a organização vêm depois de tudo: só sai o que as outras camadas mostraram que
não tem uso.

| Ordem | Camada | Arquivo | Tamanho |
| --- | --- | --- | --- |
| 1 | 2 · Banco (Postgres) | [2-banco.md](2-banco.md) | grande |
| 2 | 1 · n8n | [1-n8n.md](1-n8n.md) | grande |
| 3 | 4 · Textos que saem para as pessoas | [4-textos.md](4-textos.md) | médio |
| 4 | 3 · Interface | [3-interface.md](3-interface.md) | grande |
| 5 | 6 · Serviços de fora | [6-servicos.md](6-servicos.md) | médio (e a lista do Jean) |
| 6 | 5 · GitHub e automações | [5-github.md](5-github.md) | médio |
| 7 | 7 · Documentos | [7-documentos.md](7-documentos.md) | médio |
| 8 | 8 · Limpeza e organização (a última) | [8-limpeza.md](8-limpeza.md) | médio |

## Etapa 0 · Retomada (antes da camada 6)

As camadas 1 a 4 foram feitas em 03/11/2026. Depois disso entraram as DEC-196 a DEC-214, que mudaram workflows, SQL
(do `sql/092` ao `sql/102`), telas e textos. Antes da camada 6, a próxima conta faz esta etapa, em um PR só:

1. Pegue o commit-base de cada relatório (seção "Base"): no `rxsync-sistema`, `08d368e` (camada 2), `f2704cc` (1),
   `31a37c0` (4) e `9a12d63` (3); no `rxsync`, `12a3e30` (as quatro).
2. Compare cada base com a `main` do dia (`git diff --stat <base> origin/main`, nos dois repositórios). Leia as
   DEC-196 a DEC-214 no `docs/decisoes.md` para saber por que cada peça mudou.
3. Passe as regras de cada camada (o arquivo dela nesta pasta) **só no que mudou** desde a base, peça por peça, com a
   mesma prova e as mesmas 4 regras.
4. Em cada relatório antigo (`docs/auditorias/2026-11-03-pente-fino-camada-*.md`), acrescente no fim uma seção
   "Retomada (DD/MM/AAAA)": a base nova, o que foi olhado e os achados ("sem bug", se não houver). O resto do
   relatório não muda.
5. Atualize o `docs/mapa/camadas.md` (totais e a linha "Conferido em") e o `docs/mapa/pacotes.md` com o que mudou.
6. Marque a caixa "0 · Retomada" no Andamento, no PR dessa etapa.

Depois, siga a ordem: 6, 5, 7 e 8, uma camada por vez.

## Andamento

Marque no PR do relatório de cada camada, com a data e o link.

- [x] 2 · Banco (Postgres): 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-2-banco.md) (3 bugs, corrigidos no `sql/088` e no `sql/089`; 1 decisão do Jean, aplicada no `sql/090`)
- [x] 1 · n8n: 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-1-n8n.md) (3 bugs, corrigidos nos workflows 24, 12 e 20; 1 decisão do Jean, aplicada no workflow 10, DEC-194)
- [x] 4 · Textos que saem para as pessoas: 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-4-textos.md) (4 bugs, corrigidos nos workflows 10, 30 e 23 e no `sql/091`; 2 decisões do Jean, para a próxima versão dos Termos e da Política, DEC-195)
- [x] 3 · Interface: 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-3-interface.md) (12 bugs, corrigidos no workflow 24 e nas telas do `rxsync`, com um teste cada; 5 decisões do Jean)
- [ ] 0 · Retomada das camadas 1 a 4 (o que mudou desde 03/11/2026, DEC-196 a DEC-214; veja a "Etapa 0" acima)
- [ ] 6 · Serviços de fora
- [ ] 5 · GitHub e automações
- [ ] 7 · Documentos
- [ ] 8 · Limpeza e organização
