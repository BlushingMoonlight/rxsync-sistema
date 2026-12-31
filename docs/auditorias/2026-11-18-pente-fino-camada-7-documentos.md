# Pente fino: camada 7, documentos, 18/11/2026

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

As regras são as do [`pacotes.md`](../mapa/pacotes.md): só bug com prova, nada novo, não trocar o que funciona, nenhuma
Issue. A camada 7 confere os documentos contra o código já revisado nas camadas 1 a 6 e na retomada. Documento que diz o
que o código não faz é bug do documento (conserto, sem decisão) ou, nos Termos e na Política, decisão do Jean.

## Base

- `rxsync-sistema` `0bb6f66` (a `main` de 18/11/2026, com o #278); a DEC-217 está no #279, ainda aberto.
- `rxsync` `01f8a74` (a `main` de 18/11/2026, com o #136).

**Testes antes de qualquer mudança:** `node scripts/rodar_testes.mjs` passou inteiro (865 cenários, 21 testes de SQL,
publicação, assinaturas, VAPID e a trava do e-mail); `node scripts/verificar.mjs`, "Tudo certo (33 workflows)"; no
`rxsync`, `node scripts/verificar_site.mjs`, "Tudo certo (44 páginas)". **Nada já falhava.** Este PR só muda documentos.

## Como foi conferido

- **Conferência mecânica em todos os documentos atuais** (fora os históricos, abaixo): cada `sql/NNN`, cada arquivo
  citado entre crases, cada número de workflow e cada nome com `_` entre crases (tabela, coluna, função, ação, chave)
  procurados no código de hoje (os 33 workflows, as funções em vigor e as colunas do banco-modelo com o `sql/103`, as
  fontes do painel e da Central, os scripts e as páginas do site). O que só existia em SQL antigo virou achado.
- **Leitura inteira** de cada documento da lista abaixo, com os números conferidos contra o código (contagens de
  workflows, nós, credenciais, ações, tipos de aviso, tamanho do painel, versões dos Termos e da Política).
- Os caminhos escritos já são conferidos pelo `verificar.mjs` (DEC-208); passaram antes e depois.

## O que foi lido

| Peça | Como | Resultado |
| --- | --- | --- |
| Política v23 (`rxsync/privacidade.html`) | inteira, contra o código e o `promessas.md` | **D-01** (seção 3.1); o resto bate (as da DEC-195 e DEC-216 já estão decididas) |
| Termos v8 (`rxsync/termos/2026-11-v8.html`) | inteiros, contra o código | **D-02** (Anexo I, 3.1); o resto bate (o Anexo II, item 9, é da DEC-216) |
| Termos v1 a v7 | o histórico do git (nenhuma mudança desde 26/10/2026, o visual da DEC-156) e os links: as 16 citações do site levam à v8; a `rx_termos_vigente` aceita só a v8 no contrato novo | sem bug |
| `docs/lgpd/promessas.md` | inteira, linha a linha contra o código | 3 números e as versões desatualizados (corrigidos) |
| Mapa: `README.md`, `sistema.md`, `central.md`, `central-design.md`, `atendimento.md`, `clientes.md`, `financeiro.md`, `site.md`, `marketing.md`, `painel-novo.md`, `painel.md`, `banco.md`, `jornadas.md`, `planos.md`, `funcionalidades.md`, `camadas.md` | inteiros | desencontros corrigidos (tabela abaixo); `atendimento.md` sem achado |
| `pacotes.md` | recontado na retomada (18/11/2026); conferido de novo pelo mecânico | sem bug |
| `docs/decisoes.md` | o índice inteiro (217 decisões) e a "Situação" de cada DEC cujo título cita o que mudou depois (Telegram, `?t=`, implantação, demonstrações) | 9 situações sem a DEC que as mudou (corrigidas) |
| `docs/lgpd/`: `README.md`, `operadora.md`, `controladora.md`, `rotinas.md`, `termo-confidencialidade.md`, `pontos-juridicos.md`, `prospeccao-balanceamento.md`, `politica-v10-rascunho.md` | inteiros | desencontros no README, na operadora e na controladora (corrigidos); os outros sem achado (as revisões são datadas) |
| `docs/inventario.md` (o que a camada 6 deixou anotado) | inteiro | 5 desencontros (corrigidos) |
| `docs/api.md`, `docs/geo.md`, `docs/projeto-1-gestao-inteligente.md` | inteiros | `api.md`: 2 (corrigidos); `geo.md` sem achado; o Projeto 1 é o escopo v5 de 14/10/2026, datado (sem mudança) |
| `docs/front/metodo.md`, `docs/front/guias.md` | inteiros | 1 número no método e a situação dos guias (corrigidos) |
| `README.md` e `CLAUDE.md` dos dois repositórios | inteiros; os números e as listas de tabelas do `CLAUDE.md` contra o banco-modelo (103 tabelas da RXSync, próximo SQL 104, as chamadas reais da Evolution) | `README.md` daqui sem o workflow 06 (corrigido); os outros sem achado |

**O que não foi lido linha a linha, e por quê:**
- o corpo do `docs/decisoes.md` (452 KB), o `docs/front/plano.md` (231 KB) e o `docs/planos/2026-10-31-testes-do-jean.md`
  (63 KB): são os documentos históricos do `CLAUDE.md` (marca "caminhos-antigos"); guardam o que foi decidido ou planejado
  na data e não descrevem o código de hoje. Do `decisoes.md`, o índice inteiro e a "Situação" das decisões tocadas
  depois foram conferidos;
- o `docs/front/guias-fontes.md` (42 KB): é a pesquisa das fontes externas dos guias (ciência, textos oficiais); não diz
  nada sobre o código. O texto dos guias é do site (camada 4);
- `docs/auditorias/` e `docs/pente-fino/`: relatórios e prompts datados, que não mudam (DEC-118).

## Bugs de documento (corrigidos neste PR)

A prova de cada um é a citação: o trecho do documento e o que o código faz (o arquivo ou a função que mostra).

| Documento | Dizia | O código | Pacote |
| --- | --- | --- | --- |
| `inventario.md` | 34 workflows; `sql/001` a `062`; a Evolution como senha também no 43 e não no 01, 04 e 06; o Resend sem o 02; `central.yml` sem `pull-requests: read` | 33 arquivos em `n8n/`; o `sql/103`; as credenciais dos nós de cada `n8n/*.json`; `.github/workflows/central.yml` | P17 |
| `banco.md` | `rx_prosp_creditos_mes` "sem uso" (existe); `central_avisos` "sem o texto"; `sql/001` a `061` | o `sql/095` apaga a função (linha 45); o `sql/082` grava o texto (DEC-179) | P13, P14 |
| `marketing.md` | o 53 chama `rx_prosp_sugestao_*` e manda "sugestões" à OpenAI; a implantação "no mensal" e "no anual não há"; a `rx_prosp_migrar_publicos` como se existisse | o 53 não cita nenhuma das duas (saíram no `sql/095`); a `rx_prosp_regras_fixas` em vigor diz "opcional, nos planos mensal e anual" (DEC-182) | P14 |
| `financeiro.md` | os tipos de pedido ao Asaas `assinatura_valor`, `assinatura_data`, `cliente_email`… | a `rx_asaas_pedido_criar` é chamada com `atualizar_email`, `atualizar_valor`, `proxima_cobranca`, `mudar_vencimento`… | P11 |
| `central.md` | o tipo de aviso `aviso_perdido`; o botão "Enviar as conversas…"; "Histórico do painel"; o Anexo II "precisa ser ajustado" | o "Resumir aviso (central)" do 02 não tem esse tipo; o botão é "Enviar os dados ao e-mail do cadastro" e o cartão, "Acessos recentes" (`central/fonte/05_clientes.js`); o Anexo II, item 7, já diz "que pode ser lembrado" | P13 |
| `sistema.md` | o 43 em Vendas; a Evolution em 107 nós de 22 workflows; o 04 sem o 54 e o 31 como sub-workflows | o 43 saiu (DEC-214); 115 nós de 24 workflows; o 04 chama o 52, o 54, o 06 e o 31 | P17 |
| `clientes.md` | a implantação "só no mensal"; 17 ações no 29; 25 ações de agenda | o "Montar linha" do 20 (opcional nos dois); o Porteiro do 29 tem 26; o do 24, 36 | P02, P09 |
| `site.md` | a contratação com os Termos v7; 11 testes `painel_*`; o aviso da AVX pelo Bot do Telegram e fora da Central; a prospecção "aborda salões"; Termos v7 só com "nada" na CSP | o `contratar.html` mostra a `2026-11-v8.html`; 27 testes; o 02 grava na Central (DEC-184); só saúde (DEC-133); a CSP dos Termos v7 e v8 tem o script da página (`scripts/csp.mjs`) | P01 |
| `painel-novo.md`, `painel.md`, `README.md` do mapa | Termos v1 a v7; o nó "Médico convidado" da demonstração; os grupos antigos da Central; o painel com 397,5 KB "a menos de 1 KB do limite"; "Horários ›"; avisos "no Telegram"; o `?t=` como "token do painel" no Testar; o `painel.md` chamado de "registro do painel antigo" | v1 a v8; a demonstração saiu (DEC-214); os grupos da DEC-191; 393.951 bytes; "Ajustes da agenda" (DEC-197); Central › Avisos (DEC-184); a sessão (DEC-212); o `painel.md` descreve o `/painel/` de hoje | P09 |
| `funcionalidades.md` | Política v19 e Termos v7 vigentes; 34 workflows; 24 nós do Asaas; grupos antigos da Central; o "bot reserva" e o `aviso_perdido` | v23 e v8; 33; 25; DEC-191; DEC-184 | todos |
| `jornadas.md`, `planos.md` | a taxa de implantação 7 dias depois do go-live (mensal) e "isenta" no anual; Termos v7 na contratação; o pedido de demonstração "com link de WhatsApp" | a Implantação completa opcional junto da primeira cobrança (DEC-182); a v8; o 41 manda só "veja na Central" (DEC-061) | P01, P11 |
| `central-design.md` | a Prospecção com abas (Buscas, Regras, Custos); Avisos em Análise; o filtro "Saíram" | sem abas (DEC-211); Avisos em Operação (DEC-191); "Canceladas e excluídas" e "Congeladas" (DEC-206) | P13 |
| `camadas.md` | 214 decisões; 18 auditorias; a lista do mapa com `camadas.md` duas vezes | 217 (com a DEC-217, #279); 21 (com este relatório); 17 páginas | — |
| `decisoes.md` | DEC-043, 059, 128, 129, 154 e 161 vigentes falando do Telegram; DEC-097 com o `?t=`; DEC-110 com a implantação no mensal; DEC-131 só com as conversas | DEC-184, DEC-212 e DEC-213, DEC-182 e DEC-206 (anotado na "Situação" e no índice, sem mudar o que foi decidido) | — |
| `lgpd/README.md`, `operadora.md`, `controladora.md`, `promessas.md` | o datalog sem prazo nem Política; o chat do site sem rotina; o Analytics sem aviso de cookies e com Google Fonts, unpkg e Tailwind; o link com token "sem validade"; a prospecção com 400 dias e "hora marcada"; o registro de exclusões "some no fim"; o envio só das conversas; "34 de 34" e "35 páginas" | 90 dias e IP resumido (`sql/059`); 180 dias pelo 03; consentimento (DEC-112) e tudo no site (DEC-117); `rx_token_28` e 7 dias (DEC-094); 13 meses e só saúde (`sql/058`, DEC-133); 5 anos depois do fim (`rx_limpeza_prazos`); três planilhas (DEC-206); 33 workflows | P19 |
| `api.md` | "Administração › API"; a "conferência de token do painel" | API (Enterprise), grupo Sistema; o código de uso único (DEC-148) | P16 |
| `front/metodo.md`, `front/guias.md`, `README.md` | 21 tamanhos antigos; os 6 guias "em PR"; o README sem o 06 | 20 (`TAMANHOS_ANTIGOS`); publicados em 28/10/2026; o 06 existe | — |

Nenhum bug no código: os desencontros eram só nos documentos. **Já falhava:** nada.

## Decisões do Jean (não corrigidas)

### D-01: a Política v23, seção 3.1, ainda descreve o "Sugerir melhorias"

- **Onde:** `rxsync/privacidade.html`, seção 3.1, último parágrafo: "Para melhorar as mensagens da prospecção, a RXSync
  pode pedir a um modelo de inteligência artificial … que leia um conjunto de conversas encerradas e sugira mudanças…".
- **O que acontece:** o "Sugerir melhorias" saiu no `sql/095` (DEC-211) sem nunca ter sido ligado. A DEC-216 tira da
  próxima versão a menção da seção 6 (OpenAI), mas não fala da seção 3.1, que descreve a mesma coisa.
- **Opções:**
  - **A:** acrescentar à DEC-216 que a próxima versão da Política tira também esse parágrafo da seção 3.1, sem versão nova
    só por isso;
  - **B:** deixar a seção 3.1 como está (a frase diz "pode pedir": não promete nada que o sistema faça).
- **Recomendação:** A, para a seção 3.1 e a 6 dizerem o mesmo.
- **Escolha do Jean (no PR #280): opção A**, na próxima versão da Política, sem versão nova só por isso (DEC-218).

### D-02: os Termos v8, Anexo I, item 3.1, ainda falam da "isenção da Taxa de Implantação na modalidade Anual"

- **Onde:** `rxsync/termos/2026-11-v8.html`, Anexo I, item 3.1 ("… sem recomposição da Cláusula 18.4 e sem a perda da
  isenção da Taxa de Implantação na modalidade Anual").
- **O que acontece:** desde a v8 não há taxa obrigatória nem isenção: a Implantação Completa é opcional nas duas
  modalidades e a Cláusula 4.4 diz "Sem isenção a recompor". A frase sobrou da v7 e não muda nada no sistema (nenhum
  código cobra ou isenta taxa no anual).
- **Opções:**
  - **A:** tirar a frase na próxima versão dos Termos, sem versão nova só por isso (como a DEC-195 e a DEC-216);
  - **B:** deixar como está (a Cláusula 4.4 já prevalece na leitura).
- **Recomendação:** A.
- **Escolha do Jean (no PR #280): opção A**, na próxima versão dos Termos, sem versão nova só por isso (DEC-218).

## Depois das correções

- `node scripts/verificar.mjs`: "Tudo certo (33 workflows)".
- `node scripts/rodar_testes.mjs`: tudo verde (865 cenários, 21 testes de SQL).
- Nenhuma Issue aberta. Nenhum PR no `rxsync` (os achados do site são só os das decisões D-01 e D-02, que esperam o Jean).
