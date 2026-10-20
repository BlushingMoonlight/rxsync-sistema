# Cruzamento da auditoria "pente fino" (19/10/2026) com o que entrou depois e com as Issues abertas

**Data:** 20/10/2026. Aprovado pelo Jean em 20/10/2026, com as 7 recomendações da seção 4 (respostas e conferências pedidas na seção 5). As Issues novas são #154 a #162; as atualizações estão na seção 3.3.

**Base da auditoria:** `rxsync-sistema` 10ae9da e `rxsync` 104ace5.
**Hoje:** `rxsync-sistema` 4ea5e83 (Merge do #153) e `rxsync` com o #66 no ar.

**O que entrou depois da auditoria:**
- rxsync-sistema #151: sql/049, prospecção com a implantação no prompt, DEC-110 a DEC-112;
- rxsync-sistema #152: sql/050, Termos v6 e aceite no painel, DEC-113;
- rxsync-sistema #153: sql/051, exclusão da conta, equipe, "Baixar meus dados" e Reservio ligado, workflows 12, 23, 24, 25, 29, 31 e 32, DEC-114 a DEC-116;
- rxsync #66: painel com equipe e exclusão, `conta-excluir.html`, página inicial nova, fontes no próprio site e Política v16, DEC-117.

**Como conferi:**
1. Para cada achado, comparei o nó ou a função citada entre 10ae9da e hoje:
   - nos workflows, nó por nó (JSON idêntico ou não);
   - no SQL, procurei se a função foi redefinida num arquivo novo (049 a 051).
2. Onde o código mudou, li a mudança e, quando ela tocava o achado, refiz o teste no simulador (`scripts/simular_workflow.mjs`) ou no banco local (`rx_cruz`, com o sql/051 e os dados dos cenários 29).
3. Os achados novos (N-01 a N-03) saíram da leitura das áreas novas: equipe, exclusão, exportação, Asaas, importação, Termos v6 e Política v16.

---

## Resumo

| | Quantos |
|---|---|
| Achados da auditoria | 59 (P1 3 · P2 10 · P3 27 · P4 19) |
| Corrigidos | **0** |
| Corrigidos em parte | **1** (M-07) |
| Continuam iguais | **58** |
| Gravidade muda (proposta) | **2** (C-10 P4 → P3; M-07 P3 → P4, pelo que sobra) |
| Gravidade igual, mas mais relevante agora | 4 (F-02, C-01, C-05, S-07) |
| Achados novos | **3** (N-01 P2, N-02 P3, N-03 P3) |
| Issues abertas | 27 (26 pendências + o índice #89) |
| Issues: continuam como estão | 16 |
| Issues: atualizar texto ou etiqueta | 11 (#67, #73, #91, #101, #104, #148, #147, #87, #71, #82, #89) |
| Issues: fechar | **0** (nenhuma foi resolvida pelo que entrou) |
| Issues: juntar | 0 (proposta de ligação, não de junção: #147 e #87 com o roteiro final) |
| Issues novas | **9**, #154 a #162 (os grupos da seção 3 da auditoria, com N-01 a N-03 dentro) |
| Fechadas desde 17/10 sem estarem resolvidas | **nenhuma** (conferi as 26; detalhes na seção 2.3) |

---

## 1. Os 59 achados hoje

**Legenda da situação:** **corrigido** · **em parte** · **continua igual** · **mudou** (o código mudou, o problema não) · **não vale mais**.

**Prova "nó idêntico":** o JSON do nó (ou o corpo da função) é o mesmo em 10ae9da e em 4ea5e83.

### 1.1 P1

| ID | Achado (curto) | Situação | Prova | Gravidade |
|---|---|---|---|---|
| A-01 | Webhook forjado (#91) com o telefone do dono chega ao assistente de gestão | continua igual | 10 "É o dono?", "Perguntar ao assistente do dono" e "Responder ao dono" idênticos; o `/webhook/chatwoot` continua sem conferência (#91 aberta) | P1. Com a DEC-115, o assistente de gestão pelo WhatsApp continua só para o `dono_whatsapp`, então a equipe não muda o risco |
| F-01 | Refazer o aceite trocando o ciclo deixa o Asaas com o valor e o ciclo antigos | continua igual | 20 "Montar linha" e 31 "Decidir"/"Atualizar valor no Asaas" idênticos | P1 |
| F-02 | DELETE da assinatura falha e a clínica é marcada Cancelado mesmo assim | continua igual | 31 "Cancelar assinatura no Asaas" mantém `onError: continueRegularOutput`. O 31 mudou no #153 (fila da exclusão), mas este nó não | P1, **mais relevante**: desde a DEC-114 o cancelamento é pelo próprio dono, e os casos "sem go-live" e "teste" usam a mesma fila do 31 |

### 1.2 P2

| ID | Achado (curto) | Situação | Prova | Gravidade |
|---|---|---|---|---|
| A-02 | Cancelar ou remarcar a consulta de outro paciente sabendo telefone e horário | continua igual | `rx_agenda_remarcar` (sql/047) não foi redefinida; ferramentas do 10 idênticas | P2 |
| A-03 | Follow-up duplicado: várias esperas acordam juntas às 9:05 | continua igual | 10 "Esperar abertura da janela", "Redigir follow-up" e "Enviar follow-up" idênticos | P2 |
| A-04 | O banco não confere antecedência, limite de dias, passado, intervalo nem duração ao criar | continua igual | `criar_agendamento` idêntico; funções da agenda não redefinidas | P2 |
| A-05 | "Equipe acionada" mesmo quando o WhatsApp da equipe não chegou | continua igual | 10 "Registrar na conversa"/"Responder à IA" idênticos | P2 |
| C-01 | Clínica apagada que volta a contratar reaproveita a linha com `data_golive` velho | continua igual | 25 "Limpar cadastro" e 20 "Montar linha" idênticos. O 23 "Achar cliente" mudou só para recusar o código à equipe (DEC-115); `depoisDoGoLive` continua lendo o `data_golive` | P2, **agravado** pela exclusão: ver N-01 |
| F-03 | Cobranças vencidas agrupadas pelo cliente do Asaas (duas linhas com o mesmo CPF/CNPJ se misturam) | continua igual | 31 "Decidir" idêntico | P2 |
| M-01 | SAIR durante a resposta da OpenAI e a resposta sai depois da confirmação | continua igual | `rx_prosp_ia_resultado` não redefinida (o sql/049 só troca `rx_prosp_regras_fixas`) | P2 |
| M-02 | "Qualquer palavra" para sair só vale com 6 palavras fixas ou a IA ligada | continua igual | `rx_prosp_recebida` e `rx_prosp_quer_sair` não redefinidas | P2 |
| S-01 | O 12 manda ao Telegram o nome do paciente e a data da consulta | **mudou** (o 12 mudou no #153; o problema não) | 3 textos do 12 ainda com `${ag.nome_paciente}`. Política v16, seção 6, linha Telegram (`privacidade.html:240`) não cita paciente | P2 |
| W-01 | Resposta vazia da OpenAI gasta a mensagem do mini teste | continua igual | 40 "Ler resposta", "Resposta ok?" e "Devolver mensagem" idênticos | P2 |

### 1.3 P3

| ID | Achado (curto) | Situação | Prova | Gravidade |
|---|---|---|---|---|
| A-06 | `ver_grade` mostra feriado com `func_feriados` desligado; `aceitar_vaga` | continua igual | ferramentas idênticas | P3 |
| A-07 | Terceira lista de "parar" (`\bpar[ea]\b` pega "para") | continua igual | 10 "Precisa de follow-up?" idêntico | P3 |
| A-08 | Dono reconhecido pelos 8 últimos dígitos, sem DDD | continua igual | 10 "É o dono?" idêntico | P3 |
| A-09 | Instrução de SAIR só com `func_retorno`/`func_reativacao` | continua igual | prompt do 10 idêntico | P3 |
| A-10 | Cancela consulta já passada; telefone por dígitos exatos | continua igual | `cancelar_agendamento` idêntico | P3 |
| A-11 | Exceção em `sincronizarCliente` vira `query: null` e some sem erro gravado | **mudou** (o nó mudou no #153; o problema não) | 12 "Sincronizar": `catch` ainda devolve `query: null` e o laço ainda faz `if (!r.query) continue;` | P3 |
| C-02 | Teste repetido depois de "Dados apagados": `jaFoiAoAr` pelo `data_golive` velho | continua igual | 25 "Classificar" idêntico | P3 (mesma raiz de C-01 e N-01) |
| C-03 | N perguntas na FAQ = N avisos e N e-mails | continua igual | 22 idêntico | P3 |
| C-04 | No go-live, e-mail e aviso uma vez por pergunta da FAQ | continua igual | 23 "Ligar a FAQ", "Montar corpo do e-mail" e "Avisar o cliente" idênticos | P3 |
| C-05 | O painel grava qualquer texto como e-mail e os telefones com máscara | continua igual (**reteste**) | Simulador, sessão do dono `abab…`, `salvar` com `email: "contato-sem-arroba"` → "Salvo!". Banco: `contato-sem-arroba \| (41) 99999-0000 \| (41) 3333-0000`. O 24 "Validar e montar" é idêntico; a gravação passou para `rx_painel_cadastro_gravar` (sql/051), que confere o papel, não o formato | P3, **mais relevante**: o e-mail de confirmação da cláusula 21.4 (DEC-114) vai para o e-mail do cadastro e não sai se ele for inválido. O link da exclusão vai ao e-mail de entrada, então a exclusão em si funciona. Agora só o dono muda esses campos (DEC-115), o que reduz quem pode errar |
| F-04 | Webhook do Asaas responde 200 antes de gravar | continua igual | 30 "Webhook (Asaas)" idêntico | P3 |
| F-05 | Erro do Asaas numa clínica para a rodada diária inteira | continua igual | 31 "Atualizar valor no Asaas" idêntico, sem `onError` | P3 |
| F-06 | Mais de 100 cobranças vencidas e o 31 decide errado | continua igual | 31 "Cobranças vencidas" (`limit=100`) idêntico | P3 |
| F-07 | Dois links abertos para a mesma consulta | continua igual | 32 "Montar links (cobrança)" e "Montar pedidos (rotina)" idênticos; nenhum índice novo em `pagamentos_consulta` | P3 |
| M-03 | SAIR depois que o lead foi apagado é ignorado | continua igual | `rx_prosp_recebida` não redefinida | P3 |
| M-04 | "não quero"/"pare" em qualquer lugar da frase vira SAIR | continua igual | `rx_prosp_quer_sair` não redefinida | P3 |
| M-05 | Conversa vai à OpenAI só com o nome trocado (telefone, e-mail, `?ref=` passam) | continua igual | `rx_prosp_classificar_pendentes` não redefinida | P3 |
| M-06 | Toda mensagem recebida estica o prazo para 180 dias | continua igual | `rx_prosp_recebida` não redefinida | P3 |
| M-07 | O prompt não cita a implantação de R$ 999 nem a permanência | **em parte** | sql/049, `rx_prosp_regras_fixas`, linha 29: "Implantação: no plano mensal, R$ ' \|\| rx_taxa_implantacao() \|\| ', uma vez só… No plano anual não há implantação". **Falta:** a permanência de 12 meses do anual | P4 (o que sobra é pequeno) |
| M-08 | Lote reserva de novo um lead que já tem mensagem pendente | continua igual | `rx_prosp_lote` não redefinida | P3 |
| M-09 | Falha passageira no teste do token grava `token_aceito=false` para sempre | continua igual | 54 idêntico | P3 |
| S-02 | Bot da categoria e Bot reserva falham e o aviso some sem alerta | continua igual | 02 "Bot reserva" idêntico | P3 |
| S-03 | Limpeza da Central ou do painel falha e o 01 não avisa | continua igual | 03 idêntico. Pesa mais agora: `rx_painel_limpar` (sql/051) também apaga `conta_exclusoes` com 5 anos | P3 |
| W-02 | WhatsApp, `wa.me`, clínica e conversa do mini teste vão ao Telegram de Vendas | continua igual | 40 "Montar início"/"Notificar (teste começou)" idênticos | P3 |
| W-03 | Qualquer um grava no datalog da demo | continua igual | 42 e sql/025 idênticos | P3 |
| W-04 | Pedido de demonstração avisa o Telegram antes do limite de 30 por hora | continua igual | 41 idêntico | P3 |
| W-05 | `email_id` do /email-recebido não é conferido | continua igual | 41 "Filtrar e Extrair ID" idêntico | P3 (vai para a #71) |

### 1.4 P4

| ID | Achado (curto) | Situação | Prova | Gravidade |
|---|---|---|---|---|
| A-12 | Lembrete que falha é tentado a cada 10 min; oferta volta à fila | continua igual | 11 idêntico | P4 |
| A-13 | `confirmar_presenca` marca a consulta mais próxima da conversa, não a do lembrete | continua igual | 10 idêntico | P4 |
| A-14 | Mapa diz que não há ferramenta de remarcar | continua igual | `docs/mapa/atendimento.md:82`, "Não há ferramenta própria" | P4 |
| C-06 | Resend falha e o "está no ar" não sai, sem aviso | continua igual | 23 "Avisar o cliente" idêntico | P4 |
| C-07 | E-mail do link de conexão falha depois de gravar | continua igual | 22 idêntico | P4 |
| C-08 | NPS em Resultados depende do recurso `fila`, não `pesquisa` | continua igual | 24 "Juntar indicadores" idêntico | P4 |
| C-09 | Limite da API sem trava | continua igual | `rx_api_autorizar` não redefinida | P4 |
| C-10 | IP lido de um jeito em cada workflow (o 24 começa pelo `x-forwarded-for`) | continua igual | 24 "Registrar ação (painel)" idêntico. O 29 "Porteiro" mudou, mas continua lendo `x-real-ip` primeiro: a prova da exclusão (`conta_exclusoes`) usa o IP certo | **P4 → P3**: desde o ajuste 3 e a Política v16, o `painel_registro` promete "quem fez cada ação", e o IP e a origem dele ainda podem ser forjados pelo 24 |
| F-08 | Aviso repetido do Asaas não é descartado | continua igual | 30 "Entender evento" idêntico | P4 |
| M-10 | OpenAI falha e grava classificação de mentira | continua igual | 53 e `rx_prosp_classificacao_gravar` idênticos | P4 |
| S-04 | Dois "Esqueci a senha" ao mesmo tempo passam o limite | continua igual | funções da Central não redefinidas | P4 |
| S-05 | 04 "Chamar simulador (52)" sem `onError` | continua igual | 04 idêntico | P4 |
| S-06 | `prosp_abordados` sai com 400 dias; a Política diz 13 meses | continua igual | sql/036:864, `ultima < v_hoje - 400`, sem redefinição | P4 |
| S-07 | Política diz que tudo é eliminado; `pacientes_exclusoes` fica | continua igual | `privacidade.html:282` sem mudança na v16 | P4, **mais relevante**: agora `conta_exclusoes` também fica (5 anos, DEC-114) e a mesma linha da Política não cita nenhuma das duas |
| S-08 | Token errado no /central-github não avisa | continua igual | 05 idêntico | P4 |
| S-09 | `painel_reenvios` só é limpo quando chega um pedido novo | continua igual | A `rx_painel_limpar` nova (sql/051) não apaga `painel_reenvios` | P4 |
| W-06 | Limites do mini teste sem trava | continua igual | 40 "Criar teste" idêntico | P4 |
| W-07 | Cabeçalho `x-rxsync-origem` está no código público e não prova nada | continua igual | segue no `index.html` e no `comum.js`; texto da DEC-050 e do `site.md` sem mudança | P4 |
| W-08 | Comentários públicos com nomes velhos | continua igual (linhas mudaram) | `rxsync/index.html:910` ("11 - Mini teste do site"), `:1689` ("Email e formulário no Telegram"), `:1844` | P4 |

### 1.5 Achados novos

| ID | Prior. | Área | Onde | O que acontece | Prova |
|---|---|---|---|---|---|
| **N-01** | **P2** | Clientes · Financeiro | `rx_conta_exclusao_caso` (sql/051) + C-01 | O caso da exclusão é decidido por `data_golive <> ''`. A clínica que voltou a contratar com a mesma linha (C-01) e ainda não foi ao ar cai em **"mensal no ar"**: `cancelar_em` = hoje + 30 dias, em vez de encerrar hoje (DEC-114, "contratado sem go-live"). Ela fica mais 30 dias com a assinatura e sem a devolução integral da cláusula 4.8 | Banco local: `UPDATE cadastro SET status='Em implantação', data_golive='2026-08-01 10:00:00', ativo='NAO', modalidade='contratado', _ciclo='mensal' WHERE cliente_id='CLI-EXC-S'; SELECT rx_conta_exclusao_caso('CLI-EXC-S')->>'caso';` → `mensal` (esperado: `sem_golive`) |
| **N-02** | **P3** | Painel · LGPD | 13 "Executar no painel" → `/webhook/autoedicao` | As ações que o assistente do painel (chat) executa vão ao 24 com `origem: 'assistente'` e só o token. No `painel_registro`, elas ficam como ação da clínica, sem dizer **qual pessoa** pediu no chat, o que contraria o ajuste 3 ("cada ação grava a pessoa e o papel"). Falta decidir se a equipe pode usar o chat do painel. Se puder, o chat precisa respeitar a mesma lista "todos/dono" (`rx_painel_pode`) com o papel de quem está conversando | Leitura: 13 posta `Object.assign({}, $json.corpo, { origem: 'assistente' })`; o chat (`autoedicao.html:1516`) manda `{ token, mensagem, historico }`. Conferido a pedido do Jean (seção 5.1): a equipe **não** muda o que é só do dono pelo chat, mas vê o Plano e pagamento, e o banco não confere o papel pelo caminho do token |
| **N-03** | **P3** | LGPD · Painel | `rx_painel_equipe_remover` (sql/051), `rx_painel_limpar` | Quem sai da equipe continua em `painel_usuarios` para sempre: o e-mail vira `email#saiu-ID`, mas segue legível, e o `senha_hash` fica. Convite vencido (7 dias, sem senha) também fica. A Política v16 não dá prazo para os dados da equipe da clínica, e nenhuma limpeza os apaga | Leitura: `UPDATE painel_usuarios SET desativado_em = now(), email = email \|\| '#saiu-' \|\| id`; `rx_painel_limpar` não olha `desativado_em` nem convites vencidos |

**Áreas novas sem achado:**
- **Baixar meus dados:** só o dono; páginas de 2.000 linhas; acentos certos no Numbers (roteiro E1).
- **Importação da agenda (DEC-093/116):** cenários do #153 verdes.
- **Termos v6:** aceite só do dono; equipe registra `termos_ciente`.
- **Asaas da clínica (DEC-092):** nada novo além de F-07.

---

## 2. As 27 Issues abertas

### 2.1 Tabela

| # | Título (curto) | Etiquetas hoje | Proposta | Por quê / prova |
|---|---|---|---|---|
| #66 | P1 · Asaas ainda no sandbox | P1 | **continua** | Nada mudou na conta do Asaas; é do Jean. Primeiro do pacote 1 |
| #67 | P1 · Exportação no fim do contrato | P1 | **atualizar texto** e **baixar para P2** | DEC-114: "Baixar meus dados" (agenda e pacientes, só o dono, em todos os planos) já existe. Fica só **o histórico das conversas** (Chatwoot), que a DEC-114 deixa "a pedido, gerado pela equipe" sem ferramenta. **Ainda falta:** o painel continua aberto nos 15 dias depois do encerramento? O 31 "Marcar cancelado" ainda apaga o `token_autoedicao`, mas a entrada por senha não depende dele (conferir no roteiro). Texto novo na seção 3.3 |
| #71 | P2 · /email-recebido sem autenticação | P2 | **atualizar** (comentário com W-05) | W-05 continua igual |
| #73 | P3 · Contratado sem go-live nunca é apagado | P3 | **atualizar texto** | DEC-114 resolveu o caso "pediu para sair" (encerra hoje). Fica o caso **"parou e sumiu"**, que é o original. Citar N-01, que faz o caso "pediu para sair" cair no mensal quando a linha foi reaproveitada |
| #80 | P3 · Telegram: um bot e um chat para tudo | P3 | continua | — |
| #82 | P4 · Regras repetidas | P4 | **atualizar** (comentário) | Acrescentar A-07 (terceira lista de "parar") e A-08 (dono por 8 dígitos × DDD+8) |
| #87 | P3 · Testar a importação de pacientes no iPad | P3, teste do Jean | **atualizar** (comentário) | Não entrou no roteiro final de 20/10. Proposta: anexar como parte G do roteiro e fechar quando o Jean rodar |
| #89 | Índice | — | **reescrever** | Seção 3.4 |
| #91 | P2 · /webhook/chatwoot aceita qualquer chamada | P2 | **subir para P1** + comentário com A-01 | A-01 (P1) só existe por causa da #91 |
| #94 | P2 · Chave que cifra os tokens no mesmo banco | P2 | continua | — |
| #95 | P2 · /aplicar-sql: separar tokens | P2 | continua | — |
| #98 | P2 · Execuções do n8n guardam dados pessoais | P2 | continua | — |
| #99 | P2 · Datalog da demo | P2 | continua | W-03 é a parte técnica; fica no grupo "Site" (seção 3.1) com link para cá |
| #100 | P1 · Backup do banco | P1 | continua | Nada mudou; é do Jean |
| #101 | P2 · Promessas de segurança sem prova | P2 | **atualizar** (comentário) | "Controle de acesso individualizado": a equipe no painel existe (DEC-115), e cada ação grava a pessoa. Falta o fim do `?t=` (#139) e N-02 (chat sem pessoa). Linha passa a 🟡 em `promessas.md` |
| #104 | P3 · Fornecedores fora da lista | P3 | **atualizar texto** | Google Fonts saiu (DEC-117, fontes no próprio site). Continuam o Cloudflare (Chart.js em `autoedicao.html:2151`), BrasilAPI, sslip.io, Reservio e Meta × Evolution/Baileys. A frase "migração para a API oficial" já não está no site |
| #105 | P3 · Onde ficam os servidores | P3 | continua | — |
| #106 | P3 · Demo no site público | P3 | continua | — |
| #107 | P4 · Item 210/211 duplicado | P4 | continua | — |
| #108 | P2 · Token do Chatwoot no histórico | P2 | continua | — |
| #139 | P2 · Tirar o link antigo `?t=` | P2 | continua | Ainda depende das duas clínicas criarem a senha. Com a equipe, pesa mais: o `?t=` vale como dono |
| #144 | P3 · Publicação deixa workflows para trás | P3 | continua | — |
| #146 | P2 · Chave geral da Evolution como senha | P2 | continua | — |
| #147 | P3 · Roteiro do Projeto 1 (A e B) | P3, bloqueado | **atualizar** (comentário) | O roteiro final de 20/10 cobre o link fixo e o Asaas sandbox (A e B de lá), mas **não** as partes A e B do Projeto 1 (Enterprise). Continua bloqueada no WhatsApp interno. Ligar ao roteiro e dizer o que ele não cobre |
| #148 | P4 · Arrumação | P4 | **atualizar texto** | Item 1 (Política seção 9) **feito** na v15/v16 (`privacidade.html:356`). Continuam:<br>• item 2, numeração dos mapas: listas com "1. 2. 3." colados em `atendimento.md:185`, `clientes.md:204` e `:208`, `financeiro.md:160`, `planos.md:132`, `sistema.md:122`, `site.md:122` e `:123`;<br>• item 3, `promessas.md` ainda diz "Política (v7) e Termos (v3)";<br>• item 4, "Provisório" do 24 em 3 nós ("Aviso de alteração", "Aviso de agenda", "Aviso de pacientes").<br>Acrescentar A-14 (mapa do remarcar) |
| #149 | P3 · Prospecção aborda salões, site só fala de saúde | P3 | continua | A página nova (DEC-117) cita "estética" só na Dúvida e no formulário; nada de salão |
| #150 | P4 · Resolução CFM 2.454/2026 | P4 | continua | — |

### 2.2 Respostas pedidas

- **#67 depois da DEC-114:** fica aberta, só para as conversas. Proposta: **P2** (o resto da promessa já se cumpre pelo painel; as conversas ainda dependem de pedido manual, sem ferramenta).
- **#73 depois da exclusão sem go-live:** fica aberta para o caso "parou e sumiu" (sem pedido). O "pediu para sair" está resolvido, exceto pelo N-01.
- **#91 com A-01:** **subir para P1.** A-01 é P1 e o único caminho dele é o webhook sem autenticação.
- **#147 e #87 depois do roteiro final:** as duas continuam.
  - #87 cabe numa parte G do roteiro (importação de pacientes).
  - #147 é o Enterprise e espera o WhatsApp interno.
  - Não juntar: são testes diferentes, e a #147 está bloqueada.

### 2.3 Fechadas desde 17/10: alguma sem resolver?

Conferi as 26 fechadas:
- **com o PR que as resolveu:** #110, #109, #103, #102, #97, #96, #93, #92, #85, #84, #83, #79, #78 (Merge do rxsync#66, 20/10), #77, #76, #75, #74, #72, #70, #69, #68, #15 e #7;
- **por decisão:** #90 (DEC-052) e #86 (DEC-105);
- **conferida no código:** #81 (as notas do 12 e do 40 citam `sql/historico`, e o README, linha 14, cita o e-mail reserva do 01).

**Nenhuma** foi fechada sem estar resolvida. Duas observações sem reabrir:
- a #102 (registro do painel) ganhou um furo novo, o N-02;
- a #78 (cartões dos planos) está no ar.

---

## 3. Proposta final

### 3.1 Issues novas (9), no modelo `pendencia.md` (abertas em 20/10/2026)

Agrupadas como na seção 3 da auditoria, só com o que continua aberto. Cada uma com:
- **O problema**;
- **Onde** (nó ou função, com a prova acima);
- **Por que importa**;
- **O que decidir antes**;
- **Pronto quando**;
- **Repositório da correção**.

| Issue | Título | Prior. | Tipo | Áreas | Achados | Pacote |
|---|---|---|---|---|---|---|
| #154 | P1 · Asaas: troca de ciclo no novo aceite e cancelamento que falha no Asaas | P1 | bug | financeiro, clientes | F-01, F-02, F-03, F-04, F-05, F-06, F-07, F-08 | 1 |
| #155 | P2 · IA da agenda: o banco não confere quem cancela nem as regras da grade | P2 | bug | atendimento, banco | A-02, A-04, A-06, A-10, A-13 | 5 |
| #156 | P2 · IA: follow-up duplicado, "equipe acionada" sem aviso e o SAIR da clínica | P2 | bug | atendimento | A-03, A-05, A-07, A-08, A-09 | 5 |
| #157 | P2 · Prospecção: o SAIR nem sempre vale (corrida, palavras, lead apagado, prazos) | P2 | bug, LGPD e segurança | sistema, banco | M-01, M-02, M-03, M-04, M-06, M-08 | 6 |
| #158 | P2 · LGPD: dados de paciente no Telegram, limpezas que falham caladas e prazos da Política | P2 | LGPD e segurança | sistema, banco, painel, termos | S-01, W-02, S-03, S-06, S-07, S-09, **N-03** | 6 |
| #159 | P2 · Clínica que volta a contratar herda o `data_golive` (go-live, teste e exclusão errados) | P2 | bug | clientes, financeiro | C-01, C-02, **N-01** | 3 |
| #160 | P3 · Clientes e painel: avisos repetidos por pergunta da FAQ, e-mails que falham, validação e registro | P3 | bug | clientes, painel, api | C-03, C-04, C-05, C-06, C-07, C-08, C-10, **N-02** | 7 |
| #161 | P3 · Site: mini teste, demo e formulário (resposta vazia, datalog, limites, cabeçalho público) | P3 (W-01 é P2: pôr no topo do corpo) | bug | site | W-01, W-03, W-04, W-06, W-07, W-08 | 8 |
| #162 | P3 · Prospecção: o que vai à OpenAI, token e classificação falsa | P3 | bug, LGPD e segurança | sistema, banco | M-05, M-07 (resto), M-09, M-10 | 6 |

**Os miúdos** da auditoria não viram Issue própria:
- S-02, S-04, S-05, S-08, A-11, A-12, C-09 vão para o corpo da #158 (S-*) e da #156 (A-11, A-12), como "menores, no mesmo PR";
- C-09 vai para a #160.

São 9 Issues, como na auditoria, mas com C-01, C-02 e N-01 separados numa Issue própria (#159), porque é a mesma raiz e muda a exclusão.

**Comentários em Issues existentes** (em vez de Issue nova): A-01 → #91; W-05 → #71; A-14 → #148; A-07/A-08 → #82 (só a referência; a correção vai pela #156).

**Mudança em relação à auditoria:**
- C-01 e C-02 saem do grupo "Clientes" e vão para a #159, com o N-01;
- C-05 fica na #160;
- M-07 entra na #162 só com a permanência.

### 3.2 Fechar

**Nenhuma.** O que entrou depois de 19/10 não resolve por inteiro nenhuma Issue aberta.

### 3.3 Atualizar (texto do comentário ou do corpo)

**#67, corpo novo (resumo) e etiqueta P1 → P2:**
> Revisto em 20/10/2026 (DEC-114). "Baixar meus dados" (agenda e pacientes, CSV, só o dono, todos os planos) está no ar. Fica aberto só o **histórico das conversas** do Chatwoot, que a cláusula 19.2 promete em até 15 dias do encerramento: hoje é a pedido, gerado pela equipe, sem ferramenta. Decidir: (a) ferramenta para a equipe gerar o arquivo das conversas de uma clínica; (b) botão no painel. Conferir também se o dono entra no painel durante os 15 dias depois do encerramento (o 31 ainda apaga o `token_autoedicao`; a entrada por senha não depende dele). Pronto quando: as conversas de uma clínica encerrada saem em CSV ou JSON antes de o 31 apagar as caixas.

**#73, corpo novo (resumo):**
> Revisto em 20/10/2026. O caso "pediu para sair" foi resolvido pela DEC-114 (encerra hoje, devolução até 7 dias do aceite). Fica o caso original: o contratado que **para** em Aceite registrado, Pago, Aguardando dados ou Em implantação, sem pedir nada, nunca é apagado. Ver também #159 (N-01: com a linha reaproveitada, o pedido cai no caso mensal).

**#91, comentário + etiqueta P2 → P1:**
> Auditoria de 19/10 (A-01, P1): com o webhook forjado, basta pôr o telefone do dono em `sender.phone_number` para o pedido chegar ao assistente de gestão com o token. Por isso esta Issue sobe para P1.

**Outras atualizações:**
- **#71:** comentário com W-05.
- **#82:** comentário com A-07 e A-08.
- **#101:** comentário com "controle de acesso individualizado 🟡 (DEC-115; faltam #139 e N-02)".
- **#104:** corpo sem Google Fonts.
- **#148:** corpo com o item 1 feito e o A-14.
- **#147 e #87:** comentário ligando ao roteiro final.

### 3.4 Índice da #89 (como fica depois)

**P1 (4)**
- #66 · Asaas ainda no sandbox · financeiro, clientes · decisão do Jean
- #100 · Backup do banco · banco, LGPD · decisão do Jean
- #91 · /webhook/chatwoot aceita qualquer chamada (com A-01) · atendimento, LGPD
- #154 · Asaas: troca de ciclo e cancelamento que falha (F-01 a F-08) · financeiro, clientes

**P2 (15)**
- #67 · Exportação das conversas no fim do contrato · clientes, painel, termos, LGPD
- #159 · Clínica que volta herda o `data_golive` (C-01, C-02, N-01) · clientes, financeiro
- #155 · IA da agenda: o banco não confere quem cancela nem as regras (A-02…) · atendimento, banco
- #156 · IA: follow-up duplicado, "equipe acionada", SAIR (A-03…) · atendimento
- #157 · Prospecção: o SAIR nem sempre vale (M-01…) · marketing, LGPD
- #158 · LGPD: paciente no Telegram, limpezas caladas, prazos (S-01…, N-03) · sistema, LGPD
- #139 · Tirar o link antigo `?t=` · painel, site, LGPD
- #146 · Chave geral da Evolution como senha · sistema, LGPD
- #108 · Token do Chatwoot no histórico · sistema, LGPD
- #95 · /aplicar-sql: separar tokens · sistema, LGPD
- #94 · Chave que cifra os tokens no mesmo banco · financeiro, atendimento, banco, LGPD
- #98 · Execuções do n8n guardam dados pessoais · sistema, LGPD
- #99 · Datalog da demo · site, banco, LGPD
- #101 · Promessas de segurança sem prova · termos, LGPD
- #71 · /email-recebido sem autenticação (com W-05) · site, LGPD

**P3 (12)**
- #160 · Clientes e painel: avisos repetidos, e-mails, validação e registro (C-03…, N-02) · clientes, painel
- #161 · Site: mini teste, demo e formulário (W-01…) · site
- #162 · Prospecção: OpenAI, token e classificação (M-05…) · marketing
- #73 · Contratado parado nunca é apagado · clientes, financeiro, LGPD
- #144 · Publicação deixa workflows para trás · sistema
- #80 · Telegram: um bot e um chat · sistema
- #104 · Fornecedores fora da lista · termos, LGPD
- #105 · Onde ficam os servidores · sistema, LGPD
- #106 · Demo no site público · site, LGPD
- #149 · Prospecção aborda salões, site só saúde · site
- #147 · Teste do Jean: Projeto 1 (A e B) · bloqueado
- #87 · Teste do Jean: importação de pacientes no iPad

**P4 (4)**
- #148 · Arrumação (mapas, `promessas.md`, "Provisório", A-14) · documentação
- #82 · Regras repetidas (com A-07, A-08) · várias
- #107 · Item 210/211 duplicado · documentação
- #150 · Resolução CFM 2.454/2026 · clientes

**Total:** 35 pendências + o índice. Cada linha leva os IDs da auditoria entre parênteses, e o índice ganha no topo um link para `docs/auditorias/`.

### 3.5 Onde guardar (só no `rxsync-sistema`)

| Arquivo | Conteúdo |
|---|---|
| `docs/auditorias/2026-10-19-pente-fino.md` | A auditoria como veio, sem mudança (registro histórico) |
| `docs/auditorias/2026-10-20-cruzamento.md` | Este arquivo, com os números das Issues novas preenchidos depois de abertas |
| `docs/auditorias/LEIA-ME.md` | Uma linha por auditoria: data, base (commits), quantos achados, onde está o cruzamento |

**No mapa (pontos de atenção):**
- `clientes.md`: entram #159 (C-01/C-02/N-01) e #160 (C-03, C-04, C-05); muda o ponto da #73 (só "parou e sumiu").
- `painel.md`: entram N-02 e N-03; o ponto 7 ("só o dono") sai, porque está resolvido pela DEC-115, se ainda estiver lá.
- `jornadas.md`: o ponto "Exportação no fim do contrato" passa a "só as conversas" (#67).
- `financeiro.md`: entra a #154 (F-01, F-02 em destaque).
- `atendimento.md`: entram #155 e #156, e #91 vira P1. A linha 82 (remarcar) fica para o PR da #148.
- `marketing.md`: entram #157 e #162; o ponto da implantação no prompt passa a "falta a permanência".
- `sistema.md` e `site.md`: entram #158 (S-*) e #161 (W-*).
- `banco.md`, seção 8: nota em `painel_usuarios` (quem sai da equipe fica; N-03).

**Em `docs/decisoes.md`:** **DEC-118** (aprovada, pergunta 3): as auditorias ficam em `docs/auditorias/`, os achados viram Issues por grupo, e o cruzamento é refeito depois de cada pacote.

### 3.6 Ordem dos próximos pacotes

| # | Pacote | Issues | Por quê nessa ordem |
|---|---|---|---|
| 0 | **Do Jean, fora do código** | #66 (Asaas em produção), #100 (backup) | São P1 e só o Jean faz. O pacote 1 pode correr junto, porque roda no sandbox |
| 1 | **Financeiro P1** | #154 (F-01, F-02 primeiro; F-03 a F-08 no mesmo PR) | F-02 pesa mais com o cancelamento pelo dono. Precisa estar pronto **antes** de o Asaas ir para produção (#66) |
| 2 | **Webhook do Chatwoot** | #91 + A-01 | P1 de segurança. Depende de saber se o Chatwoot manda um segredo no webhook (pergunta 2) |
| 3 | **Volta da clínica** | #159 (C-01, C-02, N-01) | Pequeno e mexe na exclusão recém-publicada. Bom para logo depois do roteiro E |
| 4 | **Exportação das conversas** | #67 | P2 com promessa nos Termos |
| 5 | **IA** | #155, #156 | Agenda e avisos no 10 e 11; um PR só (o 10 inteiro) |
| 6 | **Prospecção + LGPD + Política v17** | #157, #158, #162 | O SAIR é promessa da Política. Decisão do Jean: tudo o que muda a Política vai num pacote só (v17): S-07, N-03, S-06, M-02 e W-02. Um PR em cada repositório, sistema primeiro |
| 7 | **Clientes e painel** | #160, #139 | Junto com o fim do `?t=`, que o N-02 e a equipe tornam mais urgente |
| 8 | **Site** | #161, #71, #99 | Um PR em cada repositório |
| 9 | **Miúdos e arrumação** | #148, #82, #107 | — |

A ordem pedida (#66, #100, #67, F-01, F-02, A-01) muda num ponto: **F-01/F-02 e A-01 antes da #67**, porque são P1 e a #67 desce para P2. A #66 e a #100 ficam no topo, como "do Jean".

---

## 4. Perguntas (DEC-002), com a resposta do Jean

O Jean aceitou as 7 recomendações em 20/10/2026. As conferências que ele pediu antes do PR estão na seção 5.

1. **#67 desce para P2?** Recomendo **sim**: a parte que a clínica usa sozinha (agenda e pacientes) já existe. Falta só a ferramenta das conversas, que hoje se cumpre por pedido manual.
2. **#91 sobe para P1 agora, antes do pacote?** Recomendo **sim**. Pergunta junto: o Chatwoot da RXSync manda um token no webhook (dá para pôr um segredo na URL ou no cabeçalho)? Isso decide a correção.
3. **DEC-118 para as auditorias?** Recomendo **sim, curta**: as auditorias ficam em `docs/auditorias/`, cada achado vira linha numa Issue de grupo (não uma Issue por achado), e depois de cada pacote o cruzamento é refeito.
4. **#159 separada da Issue "Clientes" da auditoria?** Recomendo **sim**: C-01, C-02 e N-01 têm a mesma raiz (`data_golive` que não é limpo) e uma correção só.
5. **A equipe usa o chat do painel (N-02)?** Recomendo **sim, com a mesma lista "todos/dono" e o registro da pessoa**. O assistente do painel faz o mesmo que a tela; tirar o chat da secretária é pior para a Dra. Regina.
6. **Quanto tempo fica quem saiu da equipe (N-03)?** Recomendo **apagar a linha 30 dias depois da remoção**, e o convite vencido em 7 dias. O `painel_registro` guarda só o `usuario_id`, então a prova de "quem fez" fica pelo prazo do registro. Precisa de uma linha na Política (v17), junto com S-07.
7. **#87 entra no roteiro final como parte G?** Recomendo **sim**: é o mesmo tipo de teste no iPad e tem só 5 passos.

---

## 5. Conferências pedidas pelo Jean antes do PR (20/10/2026)

### 5.1 N-02: a equipe muda o que é "só o dono" pelo chat do painel?

**Não.** O N-02 continua **P3**, e a ordem dos pacotes não muda.

**Como o chat funciona:**
- O chat do painel chama o workflow 13 (`/webhook/assistente-dono`) com a sessão de quem está no painel.
- O 13 ("Ler cadastros", `rx_painel_token`) troca a sessão pelo token da clínica e, a partir daí, a IA só tem as ferramentas fixas do 13.
- As que gravam passam pelo "Validar ação" (`/webhook/assistente-dono-acao`, com cabeçalho secreto), que é uma lista fechada:

| Ferramenta | Ação no 24 | Só o dono? |
|---|---|---|
| `criar_consulta`, `editar_consulta`, `cancelar_consulta`, `bloquear_horario` | `agenda_criar`, `agenda_editar`, `agenda_cancelar` | não ("todos") |
| `salvar_grade` | `agenda_grade_salvar` | não |
| `alterar_informacao` | `salvar`, só com os 13 campos da assistente (`servicos`, `profissionais`, `politica_precos`…); qualquer outro campo é recusado no "Validar ação" | não |
| `avisar_pacientes` | recado pelo WhatsApp a até 30 pacientes (direto no 13, sem o 24) | não está na lista do painel |
| `ver_agenda`, `ver_grade`, `ver_resultados`, `ver_documentos`, `ver_lista_espera`, `ver_avaliacoes`, `ver_paciente` | leituras "todos" | não |
| `ver_assinatura` | `assinatura_ver` (leitura) | **sim** |

Nenhuma ferramenta grava `dono_whatsapp`, o e-mail, o assistente de gestão, o Asaas ou o plano.

**O que a conferência achou** (já está na #160):
- **(a)** pelo chat, a pessoa da equipe **vê** Conta › Plano e pagamento (plano, valor e cobranças), que no painel é só do dono.
- **(b)** o 13 chama o 24 só com o token da clínica, sem a sessão. Sem sessão, a `rx_painel_pode` não sabe quem é a pessoa e deixa passar. Prova no banco local (`rx_cruz`), clínica `CLI-PNL-A`:

| Chamada | Resultado |
|---|---|
| `rx_painel_pode(<sessão da equipe>, NULL, 'assinatura_ver', '{}')` | "Só o dono da conta pode fazer isso…" |
| `rx_painel_pode(NULL, <token>, 'assinatura_ver', '{}')` | pode |
| `rx_painel_pode(NULL, <token>, 'salvar', '{"email":…}')` | pode |
| `rx_painel_pode(<sessão da equipe>, NULL, 'salvar', '{"email":…}')` | "Só o dono da conta pode mudar: E-mail da conta…" |

Hoje, a única barreira entre a equipe e os campos do dono, pelo chat, é a lista fechada do 13. A correção da #160 passa a sessão ao 24, para valer a mesma regra do banco.

### 5.2 #91: o webhook do Chatwoot aceita segredo ou assinatura?

**Sim, mas só o webhook da conta.**

**O que o Chatwoot faz:**
- Os webhooks criados em Settings › Integrations › Webhooks são **assinados**.
- Cada pedido traz dois cabeçalhos:
  - `X-Chatwoot-Signature`: `sha256=` + HMAC-SHA256;
  - `X-Chatwoot-Timestamp`: em segundos.
- A assinatura é calculada sobre `"{timestamp}.{corpo cru}"`, com o segredo do webhook. O corpo tem de ser o recebido, sem montar o JSON de novo.
- O segredo aparece quando o webhook é criado e depois no formulário de edição.
- A documentação recomenda comparar em tempo constante e recusar pedidos com mais de 5 minutos.

**A ressalva:** webhooks de **Agent Bot** e de inbox de API **não são assinados**.
- Isso foi confirmado pelo mantenedor na issue chatwoot/chatwoot#13809, que ainda estava aberta quando conferi.
- Nessa issue também se relata que o "secret" devolvido pela API não confere com a chave que assina. Ele vale para o webhook da conta, criado pela tela.

**O que falta saber, no Chatwoot da RXSync:**
1. O `/webhook/chatwoot` está cadastrado como webhook da conta ou como Agent Bot? O `docs/inventario.md` (linha 123) diz "da conta ou do robô".
2. A versão instalada mostra o segredo no formulário do webhook?

**Recomendação:**
- **Webhook da conta com segredo:**
  - o 10 confere a assinatura, com o "Raw Body" ligado no nó Webhook;
  - recusa pedido com mais de 5 minutos;
  - confere o `account.id`.
- **Agent Bot, ou versão sem assinatura:** segredo no endereço (`/webhook/chatwoot-<segredo>`), cadastrado só no Chatwoot, mais a conferência do `account.id`.
- **Nos dois casos** (fecha o A-01): o telefone de quem fala é lido do Chatwoot com a credencial (GET da conversa), nunca do corpo do pedido.

**Fontes:**
- [Chatwoot · How to use webhooks (Verifying webhooks)](https://www.chatwoot.com/hc/user-guide/articles/1677693021-how-to-use-webhooks)
- [chatwoot/chatwoot#13809](https://github.com/chatwoot/chatwoot/issues/13809)
- [chatwoot/docs#583](https://github.com/chatwoot/docs/pull/583)

### 5.3 Política v17

Decisão do Jean: tudo o que muda a Política vai **num pacote só** (v17), com versão e data novas no documento. Entram:
- S-07: `pacientes_exclusoes` e `conta_exclusoes`, com prazo;
- N-03: quem sai da equipe é apagado 30 dias depois da remoção, e o convite vencido 7 dias depois;
- S-06: 13 meses;
- M-02: o SAIR da prospecção, #157;
- W-02: mini teste no Telegram.

Fica no pacote 6 (#157, #158 e #162), com um PR em cada repositório, sistema primeiro.

