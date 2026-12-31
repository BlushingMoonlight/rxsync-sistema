# Cruzamento depois dos pacotes 1 a 3 (21/10/2026) e catálogo de funcionalidades (22/10/2026)

**Data:** 21/10/2026, com o acréscimo de 22/10/2026 (seção 5). Aprovado pelo Jean nas duas datas. Guardado primeiro como
comentário na #89; aqui sem a seção "Tarefas do Jean", que virou a #167 (DEC-118).

**Base:** `rxsync-sistema` e819b4e (Merge do #166) e `rxsync` def6ed8 (Merge do #66). O acréscimo de 22/10 usa
`rxsync-sistema` b319696 e `rxsync` ed9f3d7.

**Como conferi:**
- leitura de todas as Issues abertas (corpo e comentários);
- leitura das descrições e dos comentários dos PRs mesclados #151, #152, #153, #163, #164, #165 e #166 (`rxsync-sistema`)
  e #44 a #66 (`rxsync`);
- leitura do código e dos documentos e `node scripts/verificar.mjs` (verde);
- sem acesso ao banco de produção: o que depende dele virou uma consulta para o Adminer (na #167).

---

## Resumo

| | Quantos |
|---|---|
| Achados da auditoria (59) | **24 corrigidos** (A-01 a A-14, F-01 a F-08, C-01, C-02) · **1 em parte** (M-07) · **34 continuam** (C-03 a C-10, M-01 a M-10 menos o M-07, S-01 a S-09, W-01 a W-08) |
| Achados do cruzamento de 20/10 (N-01 a N-03) | N-01 e N-02 corrigidos; o N-03 continua (#158) |
| Achados novos de 21/10 | 6 (N-05 a N-10). O mais sério é o **N-05 (P2)**: o painel fecha no dia do cancelamento e o "Baixar meus dados" some nos 15 dias |
| Achados novos de 22/10 (catálogo) | 7 (N-11 a N-17; seção 5) |
| Issues fechadas desde 20/10 | 6: #91 (#164); #154, #159 e #73 (#165); #155 e #156 (#166) |
| Issues novas | #167 (Tarefas do Jean), #168 (roteiro final), #169 (Miúdos), #183 (N-11), #184 (N-14) |

**Correção sobre a publicação do #165:** ela levou 4 min 42 s, a 2–21 s por arquivo. A do #166 mandou os 54 SQL em
**50 s** (cerca de 1 s por arquivo). A lentidão do #165 foi do n8n naquele momento, não da regra. Mandar só os SQL que
faltam continua valendo (#144), mas não é urgente.

---

## 1. Os 59 achados da auditoria de 19/10 hoje

**Legenda:** corrigido · em parte · continua · mudou (o código mudou, o problema não).

| Grupo | Achados | Situação | Prova |
|---|---|---|---|
| **#91** | A-01 | **corrigido no código; a proteção só vale depois do "recusar"** | 10 "Conferir assinatura", "Assinatura vale?" (`rx_chatwoot_assinatura`, sql/052), "Confirmar dono no Chatwoot", "É mesmo o dono?". O `sql/052` cria `chatwoot_webhook_modo = 'observar'`: até o Jean mudar para `recusar`, o pedido forjado segue, só com aviso (DEC-119). Tarefa J-02b (#167) |
| **#154** | F-01 a F-08 | **corrigidos** | 31 "Ler assinatura no Asaas" → "Ciclo confere?" (F-01); "Marcar cancelado" grava `asaas_cancelar_falta` e "Recancelar no Asaas" (F-02); "Decidir" pela `externalReference` (F-03); 30 `responseNode` com os "Responder ao Asaas (…)" (F-04); "Atualizar valor no Asaas" com `continueRegularOutput` (F-05); paginação até 20 páginas (F-06); `rx_pagamento_reservar`, sql/053:61 (F-07); `asaas_eventos_vistos`, sql/053:33 (F-08) |
| **#159** | C-01, C-02 | **corrigidos** | `rx_cadastro_campos_contrato` (sql/053:187); 25 "Limpar cadastro"; 20 `_recomecar` |
| **#155** | A-02, A-04, A-06, A-10, A-13 | **corrigidos** | `rx_agenda_regras` e `rx_agenda_remarcar` (sql/054); ferramentas do 10; cenários `10_agenda_*` e `10_ver_grade_feriado_desligado` |
| **#156** | A-03, A-05, A-07, A-08, A-09, A-11, A-12 | **corrigidos** | `rx_retomada_reservar` e `rx_lembrete_falhou` (sql/054); 10 "Responder à IA" com `aviso_enviado`; regra do "parar" conferida pelo `verificar.mjs`; 12 `catch` grava `ultimo_erro`; A-08 no "Juntar FAQ" (`_mesmoNumero`, DDD + 8, #164) |
| (mapa) | A-14 | **corrigido** | linha "Remarcar · Não há ferramenta própria" tirada no 79c8aa5 (#166) |
| **#160** | C-03 a C-10 | **continuam** | 22 e 23 sem `executeOnce` (C-03, C-04); 23 "Avisar o cliente" (C-06); 22 "Enviar link de conexão" sem `onError` (C-07); `rx_painel_cadastro_gravar` (sql/051:178) sem validar (C-05); 24 `base.tem_fila` (C-08); `rx_api_autorizar` (sql/029:317) (C-09). C-10: **também no 12** "Registrar ação (painel)" (`x-forwarded-for` primeiro) |
| **#157** | M-01, M-02, M-03, M-04, M-06, M-08 | **continuam** | Nenhuma função redefinida depois do sql/049: `rx_prosp_ia_resultado` (sql/041:561), `rx_prosp_recebida` (sql/034:201), `rx_prosp_quer_sair` (sql/032:567), `rx_prosp_lote` e `rx_prosp_limpar` (sql/036) |
| **#162** | M-05, M-09, M-10 | **continuam** | `rx_prosp_classificar_pendentes` (sql/032:1005) só troca o nome; 54 "Montar teste do token"; 53 "Montar classificação" manda `{}` |
| **#162** | M-07 | **em parte** | `rx_prosp_regras_fixas` (sql/049) cita a implantação, não a permanência |
| **#158** | S-01 a S-09 | **continuam** (S-07 pela metade) | S-01: 12 "Sincronizar"/"Executar ação" com `${ag.nome_paciente}`. S-07: a `conta_exclusoes` já tem prazo na Política v16; falta a `pacientes_exclusoes`. S-06: sql/036:864 (400 dias). S-09: `rx_painel_limpar` (sql/051:799) não apaga `painel_reenvios` |
| **#158 / #161** | W-02 | **continua, com escopo menor** | A Política v16 já declara o mini teste no Telegram. O conflito que sobra é o prazo de 90 dias, que o Telegram não cumpre |
| **#161** | W-01, W-03, W-04, W-06, W-07, W-08 | **continuam** | 40, 41 e 42 e sql/025 sem mudança desde antes dos pacotes 1 a 3; `rxsync/index.html` |
| **#71** | W-05 | **continua** | 41 "Filtrar e Extrair ID" só confere `!dados.email_id` |

## 2. N-01 a N-10

| ID | Situação | Prova |
|---|---|---|
| N-01 | corrigido | `rx_conta_exclusao_caso` decide pelo status (sql/053:203) |
| N-02 | corrigido | 13 passa a sessão; 24 aplica `rx_painel_pode`; `assistente_recado` (sql/052); DEC-119 |
| N-03 | **continua** | `rx_painel_equipe_remover` (sql/051:297) mantém `senha_hash` e o e-mail `#saiu-ID` para sempre (#158) |
| N-04 | corrigido | achado no pacote 2 e corrigido nele (DEC-121) |

| ID | Prior. | Onde | O que acontece | Prova | Vai para |
|---|---|---|---|---|---|
| **N-05** | **P2** | 31 "Marcar cancelado" + `rx_painel_aberto` | No cancelamento, o 31 apaga o `token_autoedicao`, e a `rx_painel_aberto` exige esse token. A entrada por senha e a sessão recusam, e o "Baixar meus dados" fica inacessível nos 15 dias antes de apagar. Vale para a exclusão "sem go-live", para o contratado parado (DEC-121) e para o atraso do 31 | `rx_painel_aberto` (sql/042:198-200); `rx_painel_preparar` (sql/051); `rx_painel_sessao_cliente` (sql/042:277). O teste encerrado (25 "Suspender") não apaga o token | #67 |
| **N-06** | P3 | 10 "Assinatura vale?" | Postgres com `retryOnFail` e sem "continuar se falhar". Se o banco falhar depois das novas tentativas, a mensagem do paciente fica sem resposta, mesmo no modo observar | nó "Assinatura vale?" (sem `onError`) | #169 |
| **N-07** | P3 | Política v16, seção 10 | Promete o que a DEC-111 tirou da página inicial por falta de prova: cópias de segurança criptografadas fora da produção, bases sem exposição à rede pública, produção separada de testes, termo de confidencialidade | `privacidade.html`; DEC-111 | #101, texto na Política v18 |
| **N-08** | P3 | Resto da #73 sem Issue | O prazo final de "pagou e parou" ficou para a Política (DEC-121), a #73 fechou, e a #158 não cita isso. A Política diz que em 30 dias "a configuração preenchida pode ser eliminada", o que nunca acontece para quem pagou | 25 "Classificar" | #158 |
| **N-09** | P3 (documento) | `CLAUDE.md` e `sistema.md` | "Só o workflow 54 usa a chave geral da Evolution" está errado fora da prospecção. A credencial "Evolution API" está em 104 nós de 21 workflows (é a senha do `/notificar`), e 23 nós chamam a Evolution de verdade (05, 10, 12, 13, 23, 25, 31 e 54) | contagem nos JSON de `n8n/` | documentos + #146 |
| **N-10** | P4 | 53 "Conversas a classificar" / "Gravar classificação" | Os comentários dizem "sem telefone nem nome", mas o pedido leva telefone, e-mail e `?ref=` (é o M-05) | comentários dos nós | #162 |

**Áreas que mudaram e não têm achado:** sql/052, sql/053, sql/054 e o simulador com `postgresTool`.

## 3. Notas "para depois" de PRs fechados

| # | Nota | De onde | Vai para |
|---|---|---|---|
| 1 | Cenários do 25 que dependem da hora (simular o "agora") | #165 | #169 |
| 2 | `aplicar_sql` manda todos os SQL; mandar só os que faltam no `deploy_sql` | #166 | #144 |
| 3 | 10 "Assinatura vale?" sem "continuar se falhar" | — | #169 (N-06) |
| 4 | Consulta importada ligada à reserva do Reservio | #153 | feita (DEC-116); teste na parte C da #168 |
| 5 | Roteiro com a interna e a clínica descartável (partes D e E) | #153 | #168 |
| 6 | `rx_termos_vigente` ainda aceita a v5 | #152 | #169 |
| 7 | Search Console: a meta continua comentada | rxsync#66 | #167 (J-25) |
| 8 | Lighthouse no ar depois do rxsync#66 | rxsync#66 | #167 (J-26) |
| 9 | Prazo final de "pagou e parou" | #165 (DEC-121) | #158 (N-08) |

## 4. Consistência dos documentos (corrigida no PR de documentos de 22/10)

- **`decisoes.md`:** títulos diferentes entre o índice e o bloco nas DEC-120, 121 e 122; faltavam marcas de "completada
  pela" (DEC-018, 034, 063, 075, 096, 104, 107, 114, 115); a DEC-038 dizia que a exportação não existe; a DEC-111 e a
  DEC-117 diziam "no PR seguinte"; a linha "Mapa" das DEC-121 a 123 não citava o `banco.md`; a DEC-122 trazia o "2 a 21 s
  por arquivo" como se fosse sempre.
- **Mapa:** pontos resolvidos ainda na lista (`planos` 1, `site` "5. 6."); pontos desatualizados (`jornadas` 6, `central`
  4, README com 5 nós no sandbox); `banco.md` sem a coluna `asaas_cancelar_falta` e sem 6 funções; listas numeradas
  quebradas em 8 páginas; "Só anotações; nada foi corrigido." contradizendo o texto; números velhos no README.
- **`CLAUDE.md`:** a frase da Evolution (N-09); o exemplo `003_assunto.sql`; o `estado_workflows` sem o 00; "Outros
  documentos" sem `docs/auditorias/`.
- **`README.md`:** 50 a 54 "desligados" e o relógio do 54 "desativado" (DEC-084 mudou); sem a limpeza do painel no 03, o
  `lock_timeout` e `docs/auditorias/`.
- **`inventario.md`:** conferido em 14/10; sem 6 credenciais do n8n, os segredos do `config_segredos`, 2 Actions, os
  webhooks do Asaas da clínica e da prospecção, os fornecedores e o "Lembrar este aparelho" da Central.

## 5. Acréscimo de 22/10/2026: catálogo de funcionalidades

O catálogo de tudo o que a plataforma faz, por ambiente, está em [`docs/mapa/funcionalidades.md`](../mapa/funcionalidades.md)
(263 funcionalidades, 49 ligações entre os ambientes). Achados novos:

| ID | Prior. | Onde | O que acontece | Vai para |
|---|---|---|---|---|
| **N-11** | P2 | Termos v6, Anexo I item 1 × painel | Os Termos dizem que o painel serve para a "suspensão do Assistente Virtual"; o painel não tem botão de pausar (só a Central, com a chave `editar_situacao` desligada) | #183 |
| **N-12** | P3 | Política, seção 8 × Chatwoot da RXSync | "Conversas do chat do site: depois, apagamos ou anonimizamos"; nenhuma rotina apaga | #158 |
| **N-13** | P4 | Política v17, seções 3, 3.2 e 8 | Cita o "Quero conversar", que saiu da demonstração (`rxsync` #72) | #158 |
| **N-14** | P4 | `painel_registro` | Quem entrou no painel e o que fez está guardado, mas ninguém vê | #184 |
| **N-15** | P4 | 30 "Link de pagamento" | CORS `*`; os outros webhooks do site aceitam só `rxsync.com.br` | #160 |
| **N-16** | P4 | `docs/api.md`, `jornadas.md` (13) | Mandavam criar a chave da API e o destino dos avisos pelo Adminer; a Central faz isso desde o `sql/029` | documentos (corrigido) |
| **N-17** | P4 | Índice da #89 | O pacote 4a citava o `sql/055`, que já é da DEC-124; os SQL novos começam no 058 | #89 (corrigido) |

## 6. Decisões do Jean

**21/10/2026:** as 7 recomendações (e-mail dos Termos v6 e da Política v16 em 21/10; pacote 4 dividido em 4a e 4b; N-05
na #67; Tarefas do Jean e roteiro final em Issues próprias; #148 fechada depois deste PR, com o "Provisório" do 24 na
#160; N-06 nos Miúdos; PR de documentos antes do 4a).

**22/10/2026:** o catálogo e o plano da IA da Central aprovados; os pacotes 4a, 4b e 5 e os documentos num PR só no
`rxsync-sistema` (PR 1), o site e a Política v18 num PR só no `rxsync` (PR 2), a IA da Central no PR 3 (sistema) e no PR
4 (site). As respostas às 23 perguntas do pacote estão na descrição do PR 1 e nas decisões DEC-130 em diante.
