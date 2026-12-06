# Pente fino: camada 8, limpeza e organização, 18/11/2026

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

A última camada do pente fino. Remove só o que a busca prova que ninguém usa e arruma a superfície (documentos, índices,
README, CLAUDE.md, Issues e etiquetas), sem mudar código nem a estrutura. Nada de dado de cliente sai.

## Base

- `rxsync-sistema` `fec8d27` (a `main` de 18/11/2026, com o #280).
- `rxsync` `b3e9c7d` (a `main` de 18/11/2026, com o #137).

**Testes antes:** `node scripts/rodar_testes.mjs` passou inteiro; `node scripts/verificar.mjs`, "Tudo certo (33
workflows)"; no `rxsync`, `node scripts/verificar_site.mjs`, "Tudo certo (44 páginas)". Os testes de tela não rodaram
inteiros aqui (o `painel_alcance.mjs` fica parado neste ambiente, como nas camadas anteriores); este PR não muda o site, e
a última rodada do GitHub na `main` (o rxsync#137) passou. **Nada já falhava.**

## Como a busca foi feita

- **Banco:** no banco-modelo com o `sql/103`, para cada função, a busca do nome na versão em vigor de todas as outras
  funções (`pg_get_functiondef`), em todos os `n8n/*.json`, nos scripts, cenários e testes daqui, nas fontes do painel e
  da Central, nos scripts e páginas do site, e nos gatilhos (`pg_trigger`). Para as tabelas, a mesma busca nas funções em
  vigor e nos workflows. Depois, o `sql/104` aplicado numa transação no banco-modelo, **sem `CASCADE`**: os 11 `DROP`
  passaram, nada dependia.
- **Arquivos:** cada arquivo dos dois repositórios procurado pelo nome nos outros arquivos de texto (páginas, estilos,
  scripts, JSON, Markdown); as fotos, também pela pasta e pelos padrões citados (`etapa1-*.png`).
- **Links:** cada `](…)` relativo de todos os `.md` dos dois repositórios: o arquivo existe e, nos `.md`, a âncora existe.

## O que saiu

### `sql/104`: 11 funções que ninguém chama (pacotes P01, P12 e P13)

| Função | Desde quando sem uso | Prova (fora o próprio SQL que a criou) |
| --- | --- | --- |
| `rx_planilha_atualizar`, `rx_planilha_inserir` | a planilha virou tabela (`rx_tabela_*`) | nenhuma função, workflow, script ou tela cita |
| `rx_central_faceid_desafio`, `rx_central_faceid_gastar`, `rx_central_faceid_rp`, `rx_central_faceid_falta`, `rx_central_aparelho_chave` | `sql/048` (DEC-109) | idem |
| `rx_base32`, `rx_central_totp_cifrar` | `sql/083` (DEC-186: o cadastro do app autenticador saiu) | idem; a `rx_central_extra` responde "não usa mais app autenticador" a `totp_iniciar` e `totp_ativar` |
| `rx_clinica_teste_apagar_ja` | `sql/093` (trocada pela `rx_clinica_apagar_ja`) | idem |
| `rx_recursos_cliente` | sempre (todos chamam a `rx_recursos` com a linha do cadastro) | idem |

Busca completa: entre as 449 funções em vigor, só 12 não têm quem chame; 11 saíram e a 12ª, a `rx_central_reiniciar`,
fica: é o desbloqueio de emergência da Central, chamado só por um SQL num PR, como o `CLAUDE.md` e o inventário dizem.
O que estas 11 chamavam (`rx_central_sha`, `rx_central_hoje`, `rx_texto`, `rx_recursos`, `rx_clinica_apagar` e outras)
continua em uso por outras funções. Depois: 438 funções (430 da RXSync e 8 `demo_*`).

**Para quem usa:** nada muda (ninguém chamava). **Testes depois:** `rodar_testes.mjs` passou inteiro (o `sql/104`
aplicado de novo no banco-modelo, os 865 cenários e os 21 testes de SQL); `verificar.mjs`, "Tudo certo (33 workflows)".

### Links quebrados (superfície)

No `docs/decisoes.md`, três links para documentos que saíram com a DEC-214 (`docs/lgpd/demonstracao-balanceamento.md`
e `docs/mapa/demonstracao-dados.md`, duas vezes) viraram texto com "(saiu com a DEC-214)". O texto das decisões não muda.
Nenhum outro link quebrado (os dois do `guias/_fonte/LEIA-ME.md` do site são exemplos de como escrever, de propósito).

## Candidatos olhados que ficam

| Candidato | Fica porque |
| --- | --- |
| `rx_central_totp_ok`, `rx_central_totp_ativo`, `rx_central_totp_abrir`, `rx_totp_codigo`, `rx_central_recuperacao_usar` | ainda são chamadas pela `rx_central_codigo_conferir` e pela `rx_central_novo_codigo` (a entrada da Central). Não fazem nada desde o `sql/083`, mas tirá-las pede mudar essas funções: **D-01** |
| tabela `central_aparelhos` | a `rx_central_limpar` e a `rx_central_aparelhos_desativar`, em vigor, ainda a citam: **D-01** |
| tabela `central_recuperacao` | a `rx_central_recuperacao_usar` ainda a cita: **D-01** |
| `rx_central_reiniciar` | o desbloqueio de emergência (só por SQL num PR) |
| tabela `conferencias_sql` | a prova dos SQL 023 e 026 (lida à mão); não guarda dado de paciente |
| tabelas `avisos_teste_recebidos`, `nichos`, `feriados_regras` | o 27 grava a primeira; o 10 e o 24 leem as outras duas |
| `docs/mapa/painel.md` (o candidato do prompt) | a camada 7 mostrou que ele descreve o `/painel/` de hoje (telas, ações e workflows), não o painel antigo; o índice do mapa foi corrigido lá |
| `scripts/historico/recursos_antes_depois.mjs` | não roda mais, mas é a prova guardada da DEC-063 ("guardado como registro, N-64", na própria decisão): **D-02** |
| arquivos do site sem link | nenhum: os 27 `assets/municipios/*.json` são lidos pelo nome da UF (`painel/fonte/08_horarios.js`), os estilos de `central/fonte/` são lidos pelo montador, as licenças ficam com as bibliotecas e o ícone da demonstração por link do antigo cliente Enterprise nunca sai (DEC-153); o `favicon-rxsync.png.PNG` do prompt já não existe |
| fotos (`docs/front/fotos/`, `docs/auditorias/fotos/`, `docs/planos/fotos/`) | as 762 são citadas pelo nome, pela pasta ou pelo padrão |
| scripts e testes | os do site rodam todos pelo `testes_tela.mjs` (lê a pasta); os daqui são chamados pelo `rodar_testes.mjs`, pelas Actions ou citados no mapa |
| etiquetas | as 20 do `.github/etiquetas.json` estão em uso nas 86 Issues. A "risco alto" (só na #224, fechada) não está no arquivo e fica no GitHub como está |

## Superfície

- **Issues:** das 11 abertas, só a **#219** estava resolvida (os 14 achados no #221 e no `rxsync` #101, completados pela
  DEC-208; o "Pronto quando" conferido de novo na `main` de hoje). Fechada com o comentário e o motivo "completed". As
  outras ficam: #220 (falta o R-14, teste do Jean), #66, #94, #167, #168, #223, #257, #265, #267 e o índice #89. O índice
  da #89 foi atualizado (estado de 18/11, a #219 fechada, os números, o "ficou para depois" e o pente fino concluído).
- **`CLAUDE.md`** daqui: o próximo SQL (105), as `rx_planilha_*` que saíram e o "Onde paramos" de 18/11/2026. O README
  daqui e os dois do site não tinham nada desatualizado depois das camadas 5 e 7.
- **Documentos do pente fino e do mapa:** os totais e as listas mudados pelo `sql/104` (`camadas.md`, `pacotes.md`,
  `banco.md`, `central.md`, `funcionalidades.md` e o `README.md` do mapa).

## Decisões do Jean (respondidas)

Respondidas pelo Jean no plano de zerar (`docs/planos/2026-11-18-zerar.md`, D-04, [comentário no #282](https://github.com/BlushingMoonlight/rxsync-sistema/pull/282#issuecomment-6987251778)): **D-01 = B** e **D-02 = A**. Nada muda no código.

### D-01: o resto do app autenticador e do Face ID da Central

- **Resposta do Jean: B** (deixar como está; D-04 do plano de zerar). O ponto 15 do mapa da Central é uma anotação.

- **O que é:** as funções `rx_central_totp_ok`, `rx_central_totp_ativo`, `rx_central_totp_abrir`, `rx_totp_codigo` e
  `rx_central_recuperacao_usar` e as tabelas `central_aparelhos` e `central_recuperacao` não fazem nada desde o
  `sql/083` (a `rx_central_totp_ativo` devolve sempre falso), mas ainda aparecem dentro de quatro funções em vigor da
  entrada e da limpeza da Central (`rx_central_codigo_conferir`, `rx_central_novo_codigo`, `rx_central_limpar` e
  `rx_central_aparelhos_desativar`). No banco-modelo, as duas tabelas estão vazias; na produção, a `central_aparelhos`
  pode ter os aparelhos antigos do Face ID do Jean, já desativados (nenhum dado de cliente).
- **Opções:**
  - **A:** um SQL novo que copia as quatro funções sem os ramos mortos e depois apaga as cinco funções e as duas tabelas;
  - **B:** deixar como está.
- **Recomendação:** B. Não há ganho para quem usa, e mexer na entrada da Central só para limpar traz risco sem
  necessidade. Se um dia a entrada da Central mudar por outro motivo, a limpeza vai junto.

### D-02: o script de prova da DEC-063

- **Resposta do Jean: A** (o script fica, como registro; D-04 do plano de zerar).

- **O que é:** o `scripts/historico/recursos_antes_depois.mjs` não roda mais (o simulador e o banco mudaram), mas a DEC-063
  o cita como a prova guardada ("guardado como registro, N-64").
- **Opções:**
  - **A:** fica, como registro;
  - **B:** sai (o histórico do git guarda o arquivo) e a DEC-063 passa a citar o commit.
- **Recomendação:** A. Ocupa pouco e é o que a decisão promete.

## Depois

- `node scripts/verificar.mjs`: "Tudo certo (33 workflows)".
- `node scripts/rodar_testes.mjs`: tudo verde, com o `sql/104`.
- Issues: 1 fechada (#219); nenhuma nova. Nenhum PR no `rxsync` (nada a remover lá).
