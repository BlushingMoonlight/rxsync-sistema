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

## Andamento

Marque no PR do relatório de cada camada, com a data e o link.

- [x] 2 · Banco (Postgres): 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-2-banco.md) (3 bugs, corrigidos no `sql/088` e no `sql/089`; 1 decisão do Jean, aplicada no `sql/090`)
- [x] 1 · n8n: 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-1-n8n.md) (3 bugs, corrigidos nos workflows 24, 12 e 20; 1 decisão do Jean, aplicada no workflow 10, DEC-194)
- [x] 4 · Textos que saem para as pessoas: 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-4-textos.md) (4 bugs, corrigidos nos workflows 10, 30 e 23 e no `sql/091`; 2 decisões do Jean, para a próxima versão dos Termos e da Política, DEC-195)
- [x] 3 · Interface: 03/11/2026, [relatório](../auditorias/2026-11-03-pente-fino-camada-3-interface.md) (12 bugs, corrigidos no workflow 24 e nas telas do `rxsync`, com um teste cada; 5 decisões do Jean)
- Retomada das camadas 2, 1, 4 e 3 (só o que mudou desde 03/11/2026): 18/11/2026, [relatório](../auditorias/2026-11-18-pente-fino-retomada.md) (1 bug, corrigido no workflow 31; 1 decisão do Jean)
- [x] 6 · Serviços de fora: 18/11/2026, [relatório](../auditorias/2026-11-18-pente-fino-camada-6-servicos.md) (sem bug no repositório; 2 decisões do Jean, para a próxima versão dos Termos e da Política; a lista de conferência do Jean, 21 itens)
- [x] 5 · GitHub e automações: 18/11/2026, [relatório](../auditorias/2026-11-18-pente-fino-camada-5-github.md) (1 bug, corrigido no `scripts/rodar_cenarios.mjs`; 1 decisão do Jean, o tempo dos testes no Safari)
- [x] 7 · Documentos: 18/11/2026, [relatório](../auditorias/2026-11-18-pente-fino-camada-7-documentos.md) (sem bug no código; os desencontros de 25 documentos corrigidos; 2 decisões do Jean, para a próxima versão da Política e dos Termos)
- [x] 8 · Limpeza e organização: 18/11/2026, [relatório](../auditorias/2026-11-18-pente-fino-camada-8-limpeza.md) (11 funções sem uso fora no `sql/104`; 3 links quebrados; a #219 fechada; 2 decisões do Jean). **O pente fino terminou.**
