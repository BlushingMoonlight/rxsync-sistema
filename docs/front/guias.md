# Guias do site: lista de trabalho

A seção Guias do site (`rxsync.com.br/guias/`) foi instalada sem nenhum texto de guia (DEC-172). Os textos vêm depois,
**um PR por guia**, no `rxsync-website`. Esta página é a lista de trabalho: o que escrever, para qual pesquisa, em qual endereço e
em que situação está.

## Como um guia nasce
1. O assunto sai da lista abaixo. Antes de escrever, confira a pesquisa-alvo e as fontes ([guias-fontes.md](guias-fontes.md)); o guia só usa fontes que estão lá.
2. O texto vai num PR no `rxsync-website`, em `guias/_fonte/<endereço>.md`, com `rascunho: sim`. O Jean confere pelo endereço
   `rxsync.com.br/guias/<endereço>/`, que fica fora do Google (noindex).
3. Para publicar, o mesmo PR, ou outro, troca para `rascunho: não` e roda `node scripts/montar/guias_montar.mjs`. No primeiro guia
   publicado, saem o guia de exemplo (`guias/_fonte/exemplo.md`) e entram a página Guias e o link "Guias" no menu e no
   rodapé do site.
4. Depois do Merge, a situação aqui vira "publicado", com a data. Com o J-25 (Search Console), dá para ver as pesquisas que
   trazem gente a cada guia.

A pesquisa por trás da lista (o que o Google premia, o que as clínicas pesquisam, o que evitar) é a P14 do [`plano.md`](plano.md). Mais detalhes em [mapa/site.md](../mapa/site.md), seção "Guias". Para escrever, veja o `guias/_fonte/LEIA-ME.md` do `rxsync-website`. As fontes de cada guia, conferidas antes do texto, ficam em [guias-fontes.md](guias-fontes.md).

## Regras de todo guia
- Uma pesquisa-alvo por guia; a resposta curta no começo; o texto curto, com as palavras da recepção.
- **Todo número com fonte** no mesmo trecho; o `verificar_site.mjs` confere.
- **Não prometer:** nada de "melhor", "garante" e "100%" (o `verificar_site.mjs` confere); nada que o código não cumpre.
- **Nunca diagnosticar nem orientar tratamento**; o guia é sobre o atendimento e a organização da clínica.
- **Endereço publicado nunca muda.** Para trocar o assunto, escreva outro guia.
- **Concorrente pelo nome** só com as regras da DEC-605: dado do site da própria empresa, com link e data, e a mesma régua para a RXSync.
- "Revisado em" a cada 6 meses; a comparação (guia 17), a cada 3, lendo todos os sites de novo (com mais que isso, o `verificar_site.mjs` avisa).

## Os 17 assuntos

Temas: **Atendimento** (`atendimento`), **Agenda e faltas** (`agenda`), **Regras e dados** (`regras`).

| # | Assunto | Pesquisa-alvo | Endereço | Tema | Situação |
|---|---|---|---|---|---|
| 1 | O paciente que chama no WhatsApp e não é respondido | paciente não respondido no WhatsApp da clínica | `/guias/paciente-sem-resposta-whatsapp/` | atendimento | publicado em 28/10/2026 (`rxsync` #95) |
| 2 | Como reduzir faltas no consultório | como reduzir faltas no consultório | `/guias/reduzir-faltas-consultorio/` | agenda | publicado em 28/10/2026 (`rxsync` #96) |
| 3 | IA no WhatsApp da clínica e as regras do CFM | inteligência artificial no WhatsApp da clínica CFM | `/guias/ia-whatsapp-clinica-cfm/` | regras | publicado em 28/10/2026 (`rxsync` #97) |
| 4 | Separar o WhatsApp pessoal do médico do WhatsApp da clínica | separar WhatsApp pessoal do médico e da clínica | `/guias/whatsapp-pessoal-e-da-clinica/` | atendimento | publicado em 28/10/2026 (`rxsync` #98) |
| 5 | Agendamento pelo WhatsApp | agendamento de consultas pelo WhatsApp | `/guias/agendamento-pelo-whatsapp/` | agenda | publicado em 28/10/2026 (`rxsync` #99) |
| 6 | Mensagens prontas para a recepção | mensagens prontas para recepção de clínica | `/guias/mensagens-prontas-recepcao/` | atendimento | publicado em 28/10/2026 (`rxsync` #100) |
| 7 | Secretária virtual: IA ou pessoa remota? | secretária virtual para consultório | `/guias/secretaria-virtual/` | atendimento | publicado em 05/12/2026 (`rxsync` #168, com o #174) |
| 8 | Pacientes que mandam áudio | paciente manda áudio no WhatsApp da clínica | `/guias/paciente-manda-audio/` | atendimento | publicado em 05/12/2026 (`rxsync` #169, com o #174) |
| 9 | LGPD e dados de pacientes no WhatsApp da recepção | LGPD WhatsApp clínica dados de pacientes | `/guias/lgpd-whatsapp-recepcao/` | regras | publicado em 05/12/2026 (`rxsync` #170, com o #174) |
| 10 | Calculadora de faltas e mensagens sem resposta | calcular prejuízo de faltas no consultório | `/guias/calculadora-faltas/` | agenda | publicado em 05/12/2026 (`rxsync` #171, com o #174) |
| 11 | Lista de espera e encaixe | lista de espera de consultas e encaixe | `/guias/lista-de-espera-e-encaixe/` | agenda | publicado em 05/12/2026 (`rxsync` #172, com o #174) |
| 12 | Como escolher um sistema de atendimento pelo WhatsApp | sistema de atendimento pelo WhatsApp para clínica | `/guias/escolher-sistema-whatsapp/` | atendimento | publicado em 05/12/2026 (`rxsync` #173, com o #174) |
| 13 | Lembrete de consulta | lembrete de consulta | `/guias/lembrete-de-consulta/` | agenda | publicado em 05/12/2026 (`rxsync` #189) |
| 14 | Confirmação de consulta | mensagem de confirmação de consulta | `/guias/confirmacao-de-consulta/` | agenda | publicado em 05/12/2026 (`rxsync` #189) |
| 15 | Agenda de pacientes | agenda de pacientes | `/guias/agenda-de-pacientes/` | agenda | publicado em 05/12/2026 (`rxsync` #189) |
| 16 | CFM e WhatsApp | cfm whatsapp | `/guias/cfm-whatsapp/` | regras | publicado em 05/12/2026 (`rxsync` #189) |
| 17 | Comparação de secretárias virtuais com IA | secretária virtual com IA para clínica preço | `/guias/comparar-secretarias-ia/` | atendimento | publicado em 01/01/2027 (DEC-605) |

Observações:
- O endereço só fica fixo quando o guia é publicado; até lá, pode mudar no PR do guia.
- A **calculadora (10)** é um guia como os outros: uma tabela com a conta à mostra e a fonte de cada número. Uma
  calculadora que faz a conta sozinha pediria JavaScript, e os guias não têm nenhum (DEC-172). Isso fica para outra
  decisão, se o Jean quiser.
- A **origem do clique** de cada guia é `guia_<endereço>`, cortada em 30 letras, que é o que o cadastro aceita (S15).
  Endereços com até 25 letras ficam inteiros na Central (Análise › Crescimento); os mais longos aparecem cortados, e o
  montador recusa dois guias com a mesma origem.
  Por isso, no lote 2, os endereços planejados dos guias 7 (`secretaria-virtual-ia-ou-remota`) e 12
  (`escolher-sistema-atendimento-whatsapp`) ficaram mais curtos: `secretaria-virtual` e `escolher-sistema-whatsapp`.
  Os 6 do lote 2 e os 4 do lote 3 têm até 25 letras e aparecem inteiros.

## Assuntos a evitar
- **Um guia só sobre WhatsApp oficial ou não oficial** (API oficial, coexistência, risco de bloqueio): é uma decisão de produto (DEC-029) e
  um tema que muda com a Meta. O guia pode dizer como a RXSync conecta e o risco, com as palavras do FAQ e dos Termos (10.2), como faz a comparação (DEC-605).
- **Qualquer assunto clínico:** sintomas, tratamento, remédios, doses, triagem de saúde. A IA da RXSync nunca diagnostica
  nem prescreve, e os guias seguem a mesma regra.

## Histórico
- 28/10/2026: seção instalada sem texto (DEC-172); os 12 assuntos planejados.
- 28/10/2026: fontes do lote 1 (guias 1 a 6) em [guias-fontes.md](guias-fontes.md); os 6 guias em PR no `rxsync` (#95 a #100, nessa ordem de Merge), com `rascunho: não`. O guia de exemplo sai com o #95, que também liga a página Guias e o link "Guias". Depois do Merge, a situação de cada um vira "publicado em 28/10/2026" e os endereços ficam fixos.
- 05/12/2026: fontes do lote 2 (guias 7 a 12) em [guias-fontes.md](guias-fontes.md); os 6 guias no `rxsync-website`, um PR por
  guia e em pilha (#168 a #173, com `rascunho: sim`), e o #174 trocou os 6 para `rascunho: não` e os pôs no sitemap e
  na página Guias; publicados em 05/12/2026, com o ok do Jean aos 6 textos. Os endereços dos guias 7 e 12 ficaram mais curtos (origem do clique).
- 05/12/2026: os guias 13 a 16 (lote 3), das buscas do relatório de SEO, com as fontes em [guias-fontes.md](guias-fontes.md),
  antes dos textos; publicados no mesmo dia (`rxsync` #189), com o ok do Jean aos textos (DEC-281).
- 01/01/2027: o guia 17, a comparação de dez empresas, com as fontes em [guias-fontes.md](guias-fontes.md), antes do texto (DEC-605).
