# Cruzamento depois do PR 1 (#185) e do PR 2 (`rxsync` #76), de 22 e 23/10/2026

**Data:** 22/10/2026 (depois do #185, antes do PR 2) e 23/10/2026 (depois do `rxsync` #76, antes do PR 3). Aprovado pelo
Jean nas duas datas, junto dos planos do PR 2 e do PR 3 (DEC-118).

**Base:** `rxsync-sistema` 9241756 (Merge do #185) e `rxsync` ed9f3d7; o acréscimo de 23/10 usa o `rxsync` com o #76
(Merge em 22/10/2026, 20h44).

**Como conferi:**
- leitura da Issue de passagem (#186), do índice (#89), das tarefas do Jean (#167), do roteiro final (#168), da
  descrição do #185, do catálogo (`docs/mapa/funcionalidades.md`), das auditorias e das decisões DEC-130 a DEC-143;
- leitura do código (`sql/058` a `060`, workflows 04, 10, 24 e 29, `autoedicao.html`, Central e demonstração);
- `node scripts/verificar.mjs` e os 604 cenários do simulador (verdes);
- sem acesso ao banco de produção.

---

## 1. Os achados antigos depois do #185

| Grupo | Achados | Situação depois do #185 | Falta no PR 2 |
|---|---|---|---|
| #160 | C-03 a C-10, N-15 | **corrigidos** (DEC-139); Issue fechada | — |
| #157 | M-01 a M-04, M-06, M-08 | **corrigidos** no sistema (DEC-132) | texto do SAIR e da saúde na v18 |
| #162 | M-05, M-07, M-09, M-10, N-10 | **corrigidos** (DEC-132) | — |
| #158 | S-01 a S-09, N-03, N-08, N-12, N-13 | **corrigidos** no sistema (DEC-134) | os prazos na v18, o "Quero conversar" fora e a frase dos 30 dias |
| #161 | W-01, W-02, W-04, W-06 | **corrigidos** (DEC-134, DEC-135) | tirar o W-02 da seção 6 da Política |
| #161 | W-03 | **corrigido no sistema** | o site tratar o `ok:false` |
| #161 | W-07, W-08 | **continuam** | comentários do `index.html` e textos do mapa |
| #71 | W-05 | **em observar** até o J-40 (DEC-138) | — |
| #67 | N-05 | **corrigido no sistema**, sem tela (N-18) | tela reduzida do painel e o botão na Central |
| #183, #184 | N-11, N-14 | **prontos no sistema**, sem tela | botão, faixa, Acessos recentes e Histórico do painel |
| #139 | link antigo | chave `painel_link_antigo` = SIM (DEC-137) | nada (com a chave desligada, o painel já mostra "Este link não vale mais") |
| #99, #98, #101, #104, #105 | prazos, promessas, fornecedores e servidores | sistema feito onde cabia | a Política v18 |

**Depois do PR 2 (`rxsync` #76):** fechadas #67, #99, #104, #161, #183 e #184 (pelo Merge) e #157, #158 e #162 (23/10).
Continuam #71 (J-40), #98 (só o registro em `docs/lgpd/`, que este documento acompanha), #101 (Anexo II dos Termos na v7,
depois do #100), #105 (só o inventário, idem) e #139 (J-23 e o item 2).

## 2. Achados novos

| ID | Prior. | O que acontece | Prova | Situação em 23/10 |
|---|---|---|---|---|
| **N-18** | P2 | Desde a publicação do #185, a clínica cancelada não conseguia baixar os dados: o 29 mandava `so_baixar`, mas a página chamava o 24 (que recusa, o token foi apagado) e voltava para "Sua entrada venceu" sem parar | `autoedicao.html` (`entEntrou`, `lerJson`); 24 "Achar pelo token" | **corrigido** (`rxsync` #76, parte 1) |
| **N-19** | P3 | A Política v17 prometia backup também na seção 8 ("rotativas, retenção mínima de 7 dias"); não existe backup (#100), e a DEC-143 só citava a seção 10 | `privacidade.html`, seção 8 | **corrigido** (v18; DEC-144) |
| **N-20** | P3 | A DEC-143 não citava a IA da Central, mas a #186 e o catálogo (B8) diziam que a v18 a declara | `docs/decisoes.md` | **corrigido** (v18; DEC-144) |
| **N-21** | P4 | "Telegram sem dado de paciente" era absoluto demais: o 10 "Notificar (aviso não chegou)" manda nome, telefone e motivo quando o aviso de urgência não chega à clínica (DEC-123) | `n8n/10` | **corrigido** (a v18 escreve a exceção, seção 6; o e-mail do J-35 diz o mesmo) |
| **N-22** | P4 | O Resend também recebe os e-mails das caixas da RXSync (41), e a Política só dizia "envio" | mapa do site, 41 | **corrigido** (v18, seção 6; DEC-144) |
| **N-23** | P4 | A Central não mostra a pausa feita pelo painel nem a situação do envio das conversas (só o Telegram avisa) | `rx_central_tela_cliente` (`sql/029`) | `sql/061` (PR 3, DEC-147) |
| **N-24** | P4 | A Política dizia que as bibliotecas ficam no site, mas o painel carregava o Chart.js do cdnjs (Cloudflare) | `autoedicao.html` | **corrigido** (`rxsync` #76, parte 6) |
| **N-25** | P4 | As Issues não tinham sido atualizadas depois do #185 | comentários | **corrigido** (23/10) |
| **N-26** | P4 | O `CLAUDE.md` dizia "em 22/10/2026, o 058" | `CLAUDE.md` | **corrigido** (PR 3, commit de documentos) |
| **N-27** | P4 | Os públicos mostram "fora da saúde" (#76), mas o servidor não conta esses contatos no filtro "Bloqueados" nem no "pôr de volta em lote" (a `rx_central_prosp_publicos` não foi copiada no `sql/058`) | mapa de marketing, ponto 24 | `sql/061` (PR 3, decisão do Jean de 23/10) |
| **N-28** | — | A Política v18 foi publicada em 22/10 (20h44) com a vigência em 23/10. Não é erro: o e-mail do J-35 diz a data | `privacidade.html` | só registro |

**Áreas que mudaram e não têm achado:** o painel (pausa, acessos e fim do contrato), a Central (enviar conversas,
histórico do painel, mini testes, "fora da saúde") e a demonstração do antigo cliente Enterprise (aviso e `ok:false`), todas com teste no
`rxsync` (17 testes verdes no #76).

## 3. Decisões do Jean

**22/10/2026 (plano do PR 2):** N-18 como parte 1 do PR 2; IA da Central na v18 na forma ampla, com o texto das conversas
do mini teste no "nunca"; N-23 no `sql/061`; o e-mail do J-35 com a exceção do Telegram; os documentos do PR 2 no 1º
commit do PR 3 (um PR aberto por vez); a marca do aviso da demonstração dita no PR. Servidores conferidos (#105).

**23/10/2026 (plano do PR 3):** as 8 métricas; o histórico do painel fora da IA da Central; o N-27 no `sql/061`; o antes
e o depois das propostas pelo mesmo filtro do "nunca"; nome e telefone de paciente de isca nos testes; o aviso de falha
do 06 só com o tipo do erro; a métrica "Custo de IA (Central e prospecção)", dizendo que o atendimento das clínicas não
entra, com o total de mensagens do atendimento ao lado.

**23/10/2026 (revisão do #187 e plano do PR 4):** a IA só propõe as chaves de uma lista do que pode
(`rx_central_ia_chaves`); o mapa do PR 4 num PR 5 só de documentos; o botão "Perguntar ao assistente" na ficha; a página
espera até uns 4 minutos (as 4 rodadas do 06) e só então diz que o assistente não respondeu.

## 4. Depois do PR 3 (#187) e do PR 4 (`rxsync` #77), 23/10/2026

| ID | Prior. | O que é | Onde | Situação |
|---|---|---|---|---|
| **N-29** | P4 | O catálogo marcava a IA e as Métricas (6.61 a 6.64) como "sem tela" | `docs/mapa/funcionalidades.md` | **corrigido** (`rxsync` #77 e o PR 5, documentos) |
| **N-30** | P4 | Ponto 20 do mapa da Central: o risco de o n8n não ligar o 06 não aconteceu (publicação verde) | `docs/mapa/central.md` | **corrigido** (PR 5: saiu da lista) |
| **N-31** | P4 | Em Ajustes, `tela_assistente` e `tela_metricas` apareciam com o nome técnico, no grupo "Telas" | Central › Ajustes | **corrigido** (`rxsync` #77: nomes, grupo "IA da Central" e ligar = nível 2) |
| **N-32** | P3 | O Safari do iPad pode cortar uma pergunta que fica 60 segundos sem resposta; a página diz "não respondeu", mas o 06 termina e as propostas daquela pergunta ficam sem aparecer | Central (assistente) × 04/06 | a conferir no J-38 (ponto 20 do mapa da Central); a correção, se preciso, é no servidor |
