# Ajuste fino da Central e do painel da clínica (05/12/2026)

<!-- caminhos-antigos: começo (relatório de trabalho: cita os caminhos de hoje e os propostos, que só existem depois do código; DEC-208) -->

**O que é:** a conferência do fluxograma, da árvore e das telas da Central RXSync e do painel da clínica contra as regras
do [método](../front/metodo.md), pedida pelo Jean como "ajuste fino": o que dá para juntar, simplificar, renomear ou
tirar, sem revolução. É para o Jean, que aprova item por item, e para a sessão que vai aplicar os itens aprovados. O Jean aprovou os 29 como
sugeridos em 05/12/2026 (DEC-271): o AF-28 fica como está, o AF-29 só se o bloqueio for semanal, e o AF-1 e o AF-27 só
junto com a troca do Asaas para a produção.

**Data:** 05/12/2026 (horário de Brasília).

**Como foi feito:**
- conferência interna, sem pesquisa na internet e sem mudar nada (nenhum código, workflow, SQL nem documento além deste);
- li o `docs/front/metodo.md` inteiro e conferi cada tela contra as 23 regras e os 8 moldes;
- a árvore e os botões de cada tela vêm da `scripts/caminhos_validos.json` (o teste de alcance a 360, 820 e 1280 px);
  as telas, das fontes `central/fonte/` e `painel/fonte/` do `rxsync` (nunca dos `index.html` montados);
- os nomes, do dicionário (`docs/mapa/painel-novo.md`, seção 2) e do levantamento da #265 (DEC-239);
- respeitei os desenhos já aprovados ou a caminho: Leads na Central (`leads.md`), o chat da Maria (`chat-maria.md`), as
  telas do Reservio (DEC-248, `reservio-telas.md`) e o redesenho (`redesenho.md`). Nenhum item propõe desfazê-los.

**Base:** `rxsync` 73dd61f e `rxsync-sistema` 352fe07 (as branches de trabalho de 05/12/2026). O código da seção Leads
(DEC-264 e DEC-267, rxsync-sistema#343 e `rxsync` #164) veio depois da conferência e já tira as três listas do
Crescimento, põe Leads na barra e no trilho (Q-LD-5 respondida) e chama "Implantação parada" o antigo "Cadastros
parados" de 90 dias; nenhum achado abaixo depende disso, e a tela Leads nova não foi conferida aqui.

## Resumo

**29 achados**: 20 na Central e 9 no painel da clínica. Nenhum muda o que a tela faz; quase todos são nome, ordem ou
um toque a menos.

| Regra do método | Achados |
| --- | --- |
| 10 e dicionário: o mesmo nome em todo lugar, sem jargão | 14 (AF-1, 2, 3, 6, 7, 8, 9, 10, 11, 16, 18, 19, 20, 21) |
| 2 e 20: a mesma informação duas vezes na tela | 3 (AF-13, 14, 26) |
| 6 e 7: níveis e toques | 3 (AF-25, 28, 29) |
| 4: o perigoso no fim; o raro longe | 2 (AF-4, 27) |
| 1: uma ação principal | 1 (AF-15) |
| 2: o que precisa de ação antes | 1 (AF-24) |
| 9: o caminho no topo | 1 (AF-17) |
| 15: "‹ Voltar" fora do primeiro nível | 1 (AF-5) |
| 16: página de ajuste com um assunto | 1 (AF-12) |
| 18: formulário em uma coluna | 1 (AF-22) |
| Molde B: uma fileira de controles antes da lista | 1 (AF-23) |

**O que as contas da máquina dizem:**
- **telas com mais de uma ação principal:** 1 (Central, ficha › Plano e recursos, AF-15). No painel, nenhuma;
- **itens com mais de 3 ações rápidas:** nenhum. A consulta tem no máximo 3 (o código já corta, FD-08); a linha de Avisos,
  a da API e a da cobrança têm 2. O menu Ações da ficha tem até 13 linhas, mas é o ⋯ do item (o lugar certo para o
  raro); o problema dele é a ordem (AF-4);
- **coisa semanal escondida em "Mais":** no painel, talvez o "Bloquear horário" (AF-29, depende do uso). Na Central, o
  Financeiro no celular, que foi decisão da DEC-191; com Leads na barra (DEC-264), fica fora daqui;
- **mais de 2 níveis abaixo da seção:** 1 de verdade, a Agenda › Ajustes da agenda › Integração e planilhas › (Reservio,
  Importar a agenda, Link do seu sistema, Importações da agenda), já registrada como exceção no `reservio-telas.md`
  (AF-25). Os outros caminhos longos da lista terminam em folha ou em item aberto ao lado, que a regra 6 não conta
  (Médicos e tipos › o médico › Tipo de consulta; Receber dos pacientes › Asaas da clínica; ficha › Ações › …).

## Toques até as tarefas comuns (no celular)

| Tarefa | Onde | Hoje | Depois | Item |
| --- | --- | --- | --- | --- |
| Ver o que precisa de mim | Central › Hoje | 0 | 0 | — |
| Abrir a ficha de uma clínica | Central › Clientes › (a clínica) | 2 | 2 | — |
| Saber se há aviso novo | Central › Avisos | 1 (só tocando) | 0 (o número na barra) | AF-24 |
| Reenviar o endereço do painel | Central › Clientes › (a clínica) › Ações | 4 + confirmar | 4 + confirmar, na 2ª linha do menu em vez da 6ª | AF-4 |
| Trocar para a aparência escura | Central › Mais › Aparência | 2 + rolar uns 35 ajustes + 1 | 2 | AF-12 |
| Voltar de Financeiro para Mais | Central › Mais › Financeiro | tocar "Mais" na barra (sem "‹ Voltar") | 1, pelo "‹ Voltar" | AF-5 |
| Marcar uma consulta como paga | Painel › Hoje › (a consulta) | 2 | 2 | — |
| Nova consulta | Painel › Agenda › "Nova consulta" | 3 | 3 | — |
| Ver as canceladas | Painel › Agenda | 3, por dois caminhos (Filtro ou ⋯) | 3, um caminho só | AF-9 |
| Abrir o Reservio | Painel › Agenda › Ajustes da agenda › … › Reservio | 4 | 3 | AF-25 |
| Importar a agenda | Painel › Agenda › Ajustes da agenda › … | 4 | 3 | AF-25 |
| Ver os possíveis duplicados | Painel › Pacientes › ⋯ › Organizar | 4 | 3 | AF-28 |
| Ligar a lista de espera | Painel › Agenda › Lista de espera › "Ligar em Assistente › O que ela faz" | 3, e a chave tem outro nome ("Fila de espera") | 3, com o mesmo nome | AF-2 |
| Bloquear um horário | Painel › Agenda › ⋯ › Bloquear horário | 4 | 4 (ou 3, se o Jean quiser) | AF-29 |
| Reconectar o WhatsApp | Painel, faixa do alto, "Reconectar" | 1 | 1 | — |

## A lista ranqueada

Do maior ganho com o menor risco para o menor. "P" é um PR pequeno (texto ou poucas linhas), "M" mexe em mais de um
arquivo ou na lista dos caminhos, "G" mexe no servidor. Onde está escrito "regravar a lista", o PR grava de novo a
`caminhos_validos.json` e copia para cá (regra 9).

| # | Ajuste | Onde (tela, com o caminho como "Seção › Tela") | Regra do método | Ganho (toques, clareza) | Risco | Esforço (P/M/G) |
| --- | --- | --- | --- | --- | --- | --- |
| AF-1 | Tirar os textos do sandbox que ficaram depois da troca do Asaas para a produção (`sql/128`, DEC-272; DEC-271): a etiqueta "ligue só depois do teste no sandbox" (sempre visível) e a nota "As edições de dinheiro estão desligadas até o teste no sandbox." (vai no mesmo PR do AF-27) | Central › Ajustes da Central (grupo "Dinheiro, situação e empresa", `07_admin.js`, `TELAS.ajustes`); Central › Clientes › (a clínica) › Cobrança (`05_clientes.js`, fim de `abaCobranca`) | 10 | clareza: depois da troca, o texto mandaria esperar algo que já aconteceu | baixo | P |
| AF-2 | A chave da lista de espera passa de "Fila de espera" a "Lista de espera"; a dos feriados, de "Bloquear feriados" a "Não atender em feriados" (o catálogo dos campos) | Painel › Assistente › O que ela faz (`04_campos_dados.js`, `func_fila` e `func_feriados`) | 10 e dicionário | clareza: a Lista de espera manda "Ligar em Assistente › O que ela faz", e lá a chave tem outro nome; o catálogo é também o que o assistente de gestão cita | baixo (regravar a lista e o `ia_listas.mjs`) | P |
| AF-3 | Um nome só para a clínica interna: "clínica de teste" (o dicionário). Hoje a mesma ficha mostra "clínica interna" no alto e "clínica de teste" em Entrada no painel; a lista mostra "interna"; o filtro "De teste" fica ao lado de "Em teste" (teste grátis). Filtro novo: "Clínicas de teste" | Central › Clientes (filtros e etiqueta da linha) e Central › Clientes › (a clínica) (etiqueta do alto, nota da aba Cobrança) (`05_clientes.js`: `FILTROS_CLI`, `ficha`, `abaCobranca`) | 10 e dicionário | clareza: "De teste" e "Em teste" lado a lado são duas coisas diferentes | baixo (regravar a lista: o botão "De teste1") | P |
| AF-4 | Reordenar o menu Ações da ficha: primeiro o de todo dia (Editar o cadastro, os três Reenviar, Enviar os dados ao e-mail do cadastro), depois a situação leve (Pausar ou Retomar, Reativar, Renovar o congelamento), e só depois, separados por uma linha, os perigosos (Suspender, Congelar, Agendar o cancelamento, Encerrar todos os acessos) e, no fim, como hoje, "É uma clínica de teste" e "Excluir a clínica" | Central › Clientes › (a clínica) › Ações (`05_clientes.js`, `menuAcoes`) | 4 | o reenvio, o pedido mais comum, sobe da 6ª para a 2ª linha; nenhum perigoso fica entre dois reenvios | baixo (os nomes não mudam; os caminhos ficam) | P |
| AF-5 | "‹ Voltar" para Mais em toda seção aberta pelo Mais no celular (Financeiro, Crescimento, Métricas, Uso e limites, Agregados de pacientes, Saúde do sistema, Segurança, API, Ajustes da Central) | Central › Mais › (a seção) (`03_casca.js`, `topo`: hoje só a ficha passa o `voltar`) | 15 | 1 toque visível onde hoje só há o logo; o "Mais" da barra continua valendo | baixo | P |
| AF-6 | Na lista do que cada plano tem: "Agenda por profissional e perguntas antes de marcar" passa a "Agenda por médico e perguntas antes de agendar"; "Instruções extras" passa a "Informações extras" | Painel › Conta › Plano e pagamento (`11_conta.js`, `ASSIN_PRECOS`) | 10 e dicionário (DEC-198: "profissional" é exceção só do site) | clareza: a clínica lê ali o nome de três telas que no painel se chamam de outro jeito | baixo (o site continua com a exceção dele) | P |
| AF-7 | "Reenviar o onboarding" com um nome e um lugar: hoje é "Reenviar o onboarding" em Ações, "Reenviar o link de onboarding" na aba Cadastro e "Reenviar onboarding" em Ajustes. Fica o de Ações; na aba Cadastro, o cartão Onboarding mostra a situação e diz "em Ações" | Central › Clientes › (a clínica) › Cadastro e › Ações; Central › Ajustes da Central (`05_clientes.js`, `abaCadastro`; `07_admin.js`, `NOME_CHAVE`) | 10 (erro 3 da lista: nome no texto diferente do botão) | clareza: um botão, um nome | baixo | P |
| AF-8 | Os nomes do Registro e da linha do tempo pelos botões de hoje: "Link novo do painel" passa a "Acessos ao painel encerrados" (o botão é "Encerrar todos os acessos" desde a DEC-212); "Link reenviado" diz qual ("Endereço do painel reenviado" ou "Link de conexão reenviado"); "Chaves padrão (sql/030)" perde o "(sql/030)"; "Botões dos recursos editados" segue o AF-11 | Central › Segurança › Registro; Central › Clientes › (a clínica) › Histórico (`07_admin.js`, `NOMES_EVENTO`) | 10 | clareza: o Jean lê no registro um nome de botão que não existe mais | baixo (o "Link reenviado" pode precisar do detalhe que o banco já grava; se não houver, fica "Link reenviado") | P |
| AF-9 | Os filtros da Agenda no feminino, como "Não pagas": "Novas", "Próximas", "Passadas", "Canceladas" (são consultas). E "Ver as canceladas" sai do ⋯, porque repete o filtro | Painel › Agenda (`07_agenda.js`, `AG_FIL` e o `mais` do `cabTela`) | 10; 4 | clareza: um caminho só para as canceladas; o ⋯ fica com 2 itens | baixo (regravar a lista: "Cancelados (0)" e os outros botões) | P |
| AF-10 | Os rótulos dos campos que a Central edita na ficha passam a ser os do painel (`04_campos_dados.js`), lidos de um lugar só. Hoje divergem 14, por exemplo: "Usuários do painel" × "Quem atende no WhatsApp" (o sentido muda), "Números sem IA" × "Números que ela não responde", "Saudação" × "Primeira mensagem", "Número reserva" × "Telefone da recepção", "WhatsApp do dono" × "Números autorizados", "Agenda aberta (dias)" × "Marcar com até quantos dias" | Central › Clientes › (a clínica) › Cadastro (blocos Assistente e Configurações) e › Plano e recursos (Limites) (`05_clientes.js`, `ROTULOS`) | 10 e dicionário | clareza: quando a clínica liga e diz o nome do campo, o Jean acha o mesmo nome | baixo | M |
| AF-11 | "Botões dos recursos" passa a "O que ela faz" (o nome do painel), no bloco da ficha, na chave de Ajustes e no Registro; e os nomes de cada função seguem o painel: "Briefing" → "Resumo do paciente", "Agendamento direto" → "Agendamento pela assistente", "Aviso de retorno" → "Avisar retorno vencido", "Lembretes" → "Lembretes de consulta", "Feriados" → "Não atender em feriados" | Central › Clientes › (a clínica) › Plano e recursos; Central › Ajustes da Central (`05_clientes.js`, `ROTULOS` e `RECURSOS_NOMES`; `07_admin.js`, `NOME_CHAVE`) | 10 e dicionário | clareza: "botão" e "briefing" são palavras de dentro | baixo (regravar a lista: "Botões dos recursos" está nos botões de Ajustes) | P |
| AF-12 | A aparência no próprio Mais: "Clara" e "Escura" na linha "Aparência", um toque, sem abrir os Ajustes. Em Ajustes da Central, sai o cartão "Sessão" (o "Sair" já está no Mais e no menu; "Aparelhos e registro" é a Segurança); o cartão "Aparência" fica, para o computador, logo no alto | Central › Mais (grupo Conta) e Central › Ajustes da Central (`07_admin.js`, `TELAS.mais` e `TELAS.ajustes`) | 16; 10 (a linha "Aparência" abre uma página chamada "Ajustes da Central") | de 3 toques com rolagem para 2; Ajustes fica com um assunto (as chaves) | baixo (regravar a lista: "Mais › Aparência" deixa de ser tela) | M |
| AF-13 | Em Hoje, "Em implantação" aparece duas vezes (cartão Agora e a fileira de números): sai do cartão Agora | Central › Hoje (`04_hoje.js`, cartão "Agora") | 2 e 20 | clareza | baixo | P |
| AF-14 | Na Visão geral da ficha, três dados aparecem duas vezes: o WhatsApp (número do alto e cartão Integrações), o fim do teste ou o último pagamento (número do alto e Caminho da clínica) e a franquia (número do alto e Uso do mês). Fica o número do alto para o WhatsApp e a franquia; sai o número do fim do teste ou do pagamento, que o Caminho da clínica já mostra | Central › Clientes › (a clínica) › Visão geral (`05_clientes.js`, `abaGeral`) | 2 e 20 | clareza: menos coisa repetida na primeira aba | baixo | P |
| AF-15 | Uma ação principal só na aba Plano e recursos: hoje "Liberar um recurso" e "Definir o endereço" (Avisos de eventos) são os dois principais; o segundo passa a secundário | Central › Clientes › (a clínica) › Plano e recursos (`05_clientes.js`, `abaRecursos`) | 1 | clareza | baixo | P |
| AF-16 | As notas e a tela desligada dizem o nome da chave como em Ajustes, não o nome técnico ("ligue a ficha completa (tela_cliente_completa)", "Esta tela está desligada (chave tela_clientes)"), e o "Abrir Ajustes" leva ao cartão certo, não ao alto da página | Central › Clientes › (a clínica) (`05_clientes.js`, `nota`); qualquer seção desligada (`03_casca.js`, `falhou`) | 10 | menos rolagem em Ajustes; sem nome de banco na tela | baixo | P |
| AF-17 | O caminho no topo começa pelo grupo também em Financeiro (Operação) e em Saúde do sistema (Sistema), como nas outras seções | Central › Financeiro e › Saúde do sistema (`06_telas.js`, as duas chamadas a `topo`) | 9; o `central_caminho.mjs` deixa passar seção sem grupo | consistência no iPad e no computador | baixo | P |
| AF-18 | Um nome para a receita: "Receita do mês" em Métricas também (hoje "MRR", que é o mesmo número, DEC-188), com "MRR" na linha de baixo; e "Dias até o go-live" passa a "Dias até ir ao ar" (Crescimento, 90 dias, e Métricas) | Central › Métricas e › Crescimento (`10_assistente.js`, `TELAS.metricas`; `06_telas.js`, `TELAS.crescimento`) | 10 e dicionário ("go-live" é nome interno, #265) | clareza: o mesmo número com o mesmo nome em Hoje, Financeiro e Métricas | baixo | P |
| AF-19 | Na consulta, a legenda "Resumo da conversa" passa a "Resumo do paciente" (já aprovado na DEC-239, Q-265-6, Pacote D) e "Respostas antes da consulta" passa a "Respostas às perguntas antes de agendar" (a legenda mostra as respostas do paciente, não as perguntas) | Painel › Hoje › (a consulta) e Painel › Agenda › (a consulta) (`07_agenda.js`, `consultaItem`) | 10 e dicionário | clareza: a chave em Assistente e a legenda na consulta com o mesmo nome | baixo | P |
| AF-20 | Um nome para cada tela de importação: o botão "Importar a agenda" e o título "Importar a agenda" passam a "Importar a agenda de outro sistema", como na linha que leva até lá | Painel › Agenda › Ajustes da agenda › Integração e planilhas › Importações da agenda e › Importar a agenda de outro sistema (`08_horarios.js`, títulos e botão vazio) | 10 (erro 3 da lista) | clareza | baixo (regravar a lista: o botão "Importar a agenda") | P |
| AF-21 | Um nome para "não contatar": hoje é "Não contatar" no filtro e na etiqueta da lista, "Não quer receber avisos" e "Voltar a enviar avisos" no botão da ficha e "Avisos que a clínica inicia" no bloco. Sugestão: "Não contatar" no filtro e na etiqueta (curto), o botão "Marcar como não contatar" e "Voltar a contatar", e o nome entra no dicionário | Painel › Pacientes e Painel › Pacientes › (o paciente) (`09_pacientes.js`, filtro, `pacNaoContatar`) | 10 e dicionário | clareza: a clínica procura uma palavra e acha três | baixo (regravar a lista: "Não quer receber avisos"; a frase do nível 3 do servidor não muda) | P |
| AF-22 | Os formulários de edição da ficha em uma coluna também no computador (hoje duas a partir de 1024 px, `.form-2`) | Central › Clientes › (a clínica) › Cadastro e › Plano e recursos (`estilo.css`, `.form-2`; `05_clientes.js`, `formGrupo`) | 18 | leitura em linha reta; os campos longos já ocupam a largura toda | baixo | P |
| AF-23 | Os filtros de Clientes sem os que estão em zero (fica "Todas" e o filtro escolhido): hoje são 8 de uma vez | Central › Clientes (`05_clientes.js`, `FILTROS_CLI` em `listaDeClientes`) | molde B: uma fileira de controles | no celular, a fileira cabe sem rolar para o lado | baixo (o teste de alcance usa dados com todos os filtros) | P |
| AF-24 | O número de avisos não lidos no botão Avisos (barra, trilho e menu), como Hoje já tem; e o "Mais" do celular mostra o número da Saúde do sistema, que hoje só aparece no menu do computador | Central, barra de baixo e trilho (`03_casca.js`, `montarNav`; `04_hoje.js`, `est.contadores`) | 2 | o Jean sabe que há aviso sem tocar | baixo; precisa do total de não lidos na resposta do `inicio` (o `avisos_ver` já conta) | M |
| AF-25 | "Integração e planilhas" vira um grupo com título dentro de Ajustes da agenda (como "Assinatura e WhatsApp" na Conta), com as 4 linhas (Reservio, Link de agendamento do seu sistema, Importar a agenda de outro sistema, Importações da agenda). O caminho escrito "Agenda › Ajustes da agenda › Integração e planilhas › Reservio" continua valendo, porque o título do grupo pode aparecer no meio (convenção da seção 3 do mapa) | Painel › Agenda › Ajustes da agenda (`08_horarios.js`, o índice e as rotas `agenda/horarios/integracao/…`) | 6 | 1 toque a menos para as 4 telas; fecha a exceção do 4º nível registrada no `reservio-telas.md` sem mudar nenhum caminho citado | médio: rotas, voltar das 4 telas, testes do Reservio e da importação | M |
| AF-26 | Em Saúde do sistema, a faixa do alto já diz "WhatsApp fora" e "falhas em 7 dias"; os dois números iguais logo abaixo saem (ficam o último aviso recebido e a última foto do dia) | Central › Saúde do sistema (`06_telas.js`, `TELAS.sistema`) | 2 e 20 | clareza | baixo | P |
| AF-27 | A "clínica de teste da cobrança" (o item de Ações, a etiqueta "teste da cobrança", a chave em Ajustes e o aviso da Visão geral) só aparece com a chave `cobranca_teste_cliente` preenchida, que o SQL da troca do Asaas para a produção esvazia (#66); depois dela, não aparece mais (DEC-271: entra junto com a troca). Vai no mesmo PR do AF-1 (a mesma sobra do sandbox). Sugestão: tirar da tela e do mapa; a ação do servidor (`cobranca_teste_definir`) fica até o Jean decidir | Central › Clientes › (a clínica) › Ações e › Visão geral; Central › Ajustes da Central (`05_clientes.js`, `menuAcoes`, `COBRANCA_TESTE`) | 4 (o raro e o que não se usa mais longe); 10 (mais um "teste") | menos código e menos um sentido para "teste" | médio: o teste de alcance liga o sandbox e grava "Usar como clínica de teste da cobrança" na lista | M |
| AF-28 | O ⋯ de Pacientes tem um item só ("Organizar: duplicados e importação"). Ele vira um botão discreto "Organizar" ao lado do título, como o "Ajustes da agenda" da Agenda | Painel › Pacientes (`09_pacientes.js`, `cabTela`) | 6 e 7 | 1 toque a menos para duplicados e importação | médio: muda o caminho "Pacientes › ⋯ › Organizar" que o mapa e a assistente citam (regravar a lista e o `ia_listas.mjs`) | P |
| AF-29 | Se as clínicas bloqueiam horário toda semana, "Bloquear horário" sai do ⋯ e vira um botão secundário ao lado de "Nova consulta" | Painel › Agenda › ⋯ › Bloquear horário (`07_agenda.js`) | 7 | 1 toque a menos, só se for semanal | médio: dois botões no cabeçalho da Agenda; muda um caminho citado ("Agenda › ⋯ Mais › Bloquear horário", em O que mudou no painel) | P |

## Detalhe dos itens mais relevantes

**AF-1 (os textos do sandbox).** Em Ajustes da Central, o grupo "Dinheiro, situação e empresa" mostra sempre a etiqueta
"ligue só depois do teste no sandbox"; na aba Cobrança da ficha, com as edições de dinheiro desligadas, a nota diz que
elas estão desligadas "até o teste no sandbox". Quando o Asaas sair do sandbox (a troca, #66, o último PR da fila), os
dois textos vão pedir ao Jean para esperar algo que já passou; por isso o AF-1 entra junto com a troca (DEC-271). Muda: a etiqueta sai, e a nota passa a "As edições de dinheiro estão
desligadas. Ligue em Ajustes da Central › Dinheiro, situação e empresa." Os avisos condicionais "Asaas no sandbox" de
Hoje e Financeiro ficam: só aparecem se o ambiente voltar ao sandbox.

**AF-2 (a chave com outro nome).** A Agenda › Lista de espera, quando a função está desligada, diz "Ligar em Assistente
› O que ela faz". Lá, a linha que leva à chave se chama "Lista de espera" (`10_assistente.js`), mas a chave em si se
chama "Fila de espera", porque o rótulo vem do catálogo dos campos (`04_campos_dados.js`), que ficou com o nome antigo.
O mesmo catálogo chama `func_feriados` de "Bloquear feriados", quando a tela e o dicionário dizem "Não atender em
feriados". O catálogo é também a fonte do que o assistente de gestão cita (`caminhos_validos.json`, "campos"). Muda
só o rótulo; a busca do painel continua achando "Fila de espera" (a tabela "O que mudou no painel" já guarda o nome
antigo).

**AF-3 (as três "clínicas de teste").** Na ficha da clínica interna, o alto diz "clínica interna", o cartão Entrada no
painel diz "clínica de teste", a aba Cobrança diz "A clínica interna não tem cobrança"; na lista, a etiqueta é
"interna" e o filtro, "De teste", ao lado de "Em teste", que é o teste grátis. O dicionário diz "clínica de teste".
Muda: "clínica de teste" em tudo, e o filtro passa a "Clínicas de teste", para não ficar a uma letra de "Em teste".

**AF-4 (o menu Ações).** Hoje a ordem é: Editar o cadastro, Pausar, **Suspender**, **Congelar**, **Agendar o
cancelamento**, Reenviar o endereço do painel, Reenviar o link de conexão, **Encerrar todos os acessos**, Enviar os
dados, Reenviar o onboarding, **Usar como clínica de teste da cobrança**, linha, **É uma clínica de teste**, **Excluir
a clínica** (em negrito, os marcados como perigosos no código). Os reenvios, que são o pedido mais comum de uma
clínica, ficam entre perigosos. A regra 4 pede o perigoso no fim e separado. Muda só a ordem e as linhas de separação;
os nomes e os níveis de confirmação ficam iguais.

**AF-5 (o voltar do Mais).** No celular, Financeiro, Crescimento, Métricas, Segurança, API, Ajustes e as outras seções
do Mais abrem no segundo nível (Mais › a seção), mas o topo mostra o logo, não o "‹ Voltar", porque a função `topo` só
recebe o voltar na ficha da clínica. O teste de alcance confere o voltar só no painel; na Central, ninguém viu. Muda: no
celular, as seções que não estão na barra passam `voltar: 'mais'`; no iPad e no computador nada muda.

**AF-10 e AF-11 (os nomes da ficha).** A Central edita os mesmos campos que a clínica vê no painel, mas com outra lista
de rótulos (`ROTULOS` em `05_clientes.js`). São 14 diferentes nos blocos Assistente e Configurações, e as funções ligáveis
ainda usam nomes de antes do rebranding ("Briefing", "Agendamento direto"). O mais sério é "Usuários do painel", que no
painel é "Quem atende no WhatsApp": o nome muda o sentido. Muda: a Central passa a ler os rótulos do catálogo do painel
(um lugar só, como a lista dos caminhos), e "Botões dos recursos" passa a "O que ela faz".

**AF-12 (a aparência).** No celular, Mais › Aparência abre a página "Ajustes da Central" inteira, com uns 35
ajustes de chave antes do cartão Aparência, no fim. A mesma página tem ainda um cartão "Sessão" com "Sair" e
"Aparelhos e registro", que repetem o Mais e a Segurança. Muda: no Mais, a linha Aparência vira a escolha "Clara" ou
"Escura" ali mesmo; em Ajustes, a Aparência sobe para o alto (é o que o computador usa) e o cartão Sessão sai.

**AF-25 (Integração e planilhas).** É a única tela no 3º nível abaixo da seção (o 4º contando a aba), já anotada como
exceção no `reservio-telas.md` "porque o caminho é citado nos guias, nos e-mails e na assistente". Virando um grupo com
título dentro de Ajustes da agenda (o molde D já tem grupos com título), as 4 telas sobem um nível, e o caminho escrito
continua o mesmo, porque a convenção da seção 3 do mapa deixa o título de grupo aparecer no meio (como "Conta ›
Assinatura e WhatsApp › Plano e pagamento" e "Conta › Plano e pagamento", que valem os dois). Nenhum guia, e-mail ou
resposta precisa mudar. O cuidado é o "‹ Voltar" das 4 telas, que passa a levar a Ajustes da agenda.

**AF-27 (a clínica de teste da cobrança).** Era a forma de testar plano, cobrança e situação no sandbox com as chaves
desligadas. Depois da troca do Asaas para a produção (#66), o item de Ações só aparece se `asaas_ambiente` for `sandbox`,
o que não vai acontecer mais. Fica código morto na tela e mais um sentido para a palavra "teste". É o item de maior risco da lista porque o
teste de alcance liga o sandbox para chegar a ele, e o caminho está gravado na lista. Por isso a sugestão é tirar só a
tela, num PR com o mapa, e deixar a ação do servidor para outra decisão.

## O que fica como está

Conferido e certo (para não refazer):
- **Central › Hoje:** a ordem do molde A (o que precisa da sua atenção primeiro, os números depois, o "Instale a
  Central" no fim, FD-26); cada item de "Precisa da sua atenção" leva à tela que resolve, a um toque.
- **A barra do celular e o trilho do iPad da Central:** ficam como a DEC-191 decidiu, com Leads entre Clientes e Avisos (DEC-264).
  Os pedidos de demonstração e os mini testes saíram do Crescimento para a seção Leads.
- **As 5 abas da ficha da clínica** (Visão geral, Cobrança, Plano e recursos, Cadastro, Histórico): a regra 14 pede abas
  só para visões do mesmo conteúdo, mas a ficha é o item (molde C) da DEC-063, e as abas são partes da mesma clínica,
  com o "Ações" fora delas. Mudar para um índice custaria um toque a mais em todo uso, sem ganho claro.
- **Os níveis de confirmação da Central** (DEC-066): cada ação de Ações e de Cobrança tem o nível certo, com o nome da
  clínica no nível 3; "Excluir as selecionadas" pede a palavra e o número; nada usa o `confirm()` do navegador.
- **Avisos:** os filtros por assunto são visões do mesmo conteúdo (regra 14); "Apagar os lidos" no fim e separado; o
  "Mandar alerta de teste" em Segurança, junto das notificações (FD-23).
- **Segurança:** "Aparelhos" e "Registro" como abas da mesma seção; "Sair de todos os aparelhos" no fim.
- **API (Enterprise):** uma ação principal ("Criar chave"), 2 ações por chave, "Revogar" no nível 3.
- **Painel › Hoje:** primeiros passos só no começo, sem repetir o WhatsApp do cartão de estado; instalar e notificações
  numa linha, nunca no alto (FD-01).
- **A consulta no painel:** até 3 ações rápidas (antes do início: paga, link, remarcar; depois: paga, Chegou, Faltou),
  "Marcar como não vista" longe delas e "Cancelar consulta" no fim, separado.
- **Painel › Agenda:** "Ajustes da agenda" como botão ao lado do ⋯ e não como quarta aba (regra 14, #219); as abas
  Consultas, Lista de espera e Documentos são visões da agenda; no celular, uma fileira só (a visão num seletor e o
  filtro num botão).
- **Painel › Conta:** o índice em 4 grupos com título e o "Cancelar e excluir a conta" no fim, levando a Plano e
  pagamento, onde mora a ação de verdade.
- **Painel › Assistente:** os caminhos com e sem o título do grupo ("Assistente › Limites" e "Assistente › Como ela
  fala › Limites") são a convenção do mapa, não uma duplicação.
- **Os desenhos já aprovados** (telas do Reservio da DEC-248, o chat da Maria, Leads e o redesenho): nada aqui os muda;
  o AF-25 só sobe um nível sem mudar o caminho escrito.

## Questões abertas para o Jean

O Jean pode responder item por item na tabela. A sugestão de cada um:

- **AF-1:** aprova? Sugestão: **sim** (texto que fica velho com a troca do Asaas, #66). Aprovado, junto com a troca (DEC-271).
- **AF-2:** aprova? Sugestão: **sim** (o painel manda ligar algo que lá tem outro nome).
- **AF-3:** aprova? Sugestão: **sim** ("De teste" ao lado de "Em teste" confunde).
- **AF-4:** aprova? Sugestão: **sim** (só a ordem muda; os nomes e as confirmações ficam).
- **AF-5:** aprova? Sugestão: **sim** (regra 15, um toque visível).
- **AF-6:** aprova? Sugestão: **sim** (o site continua com "profissional", que é a exceção da DEC-198).
- **AF-7:** aprova? Sugestão: **sim** (um botão, um nome, um lugar).
- **AF-8:** aprova? Sugestão: **sim** (o registro fala a língua dos botões de hoje).
- **AF-9:** aprova? Sugestão: **sim** (consultas são femininas; o ⋯ perde a repetição).
- **AF-10:** aprova? Sugestão: **sim** ("Usuários do painel" muda o sentido do campo).
- **AF-11:** aprova? Sugestão: **sim** ("botão" e "briefing" são palavras de dentro).
- **AF-12:** aprova? Sugestão: **sim** (de 3 toques com rolagem para 2).
- **AF-13:** aprova? Sugestão: **sim** (o mesmo número duas vezes na mesma tela).
- **AF-14:** aprova? Sugestão: **sim** (menos repetição na primeira aba da ficha).
- **AF-15:** aprova? Sugestão: **sim** (regra 1).
- **AF-16:** aprova? Sugestão: **sim** (sem nome de banco na tela e sem rolar Ajustes).
- **AF-17:** aprova? Sugestão: **sim** (as outras seções já fazem assim).
- **AF-18:** aprova? Sugestão: **sim** (o mesmo número com o mesmo nome; "MRR" fica embaixo, para quem procura).
- **AF-19:** aprova? Sugestão: **sim** (o "Resumo do paciente" já foi aprovado na DEC-239; vai junto).
- **AF-20:** aprova? Sugestão: **sim** (erro 3 da lista do método).
- **AF-21:** aprova, e com qual nome? Sugestão: **sim**, com "Não contatar" (já é o do filtro e da Central).
- **AF-22:** aprova? Sugestão: **sim** (regra 18).
- **AF-23:** aprova? Sugestão: **sim** (a fileira cabe no celular).
- **AF-24:** aprova? Sugestão: **sim** (precisa de um número a mais na resposta do servidor; um par de PRs).
- **AF-25:** aprova? Sugestão: **sim**, num PR só dele, depois dos de texto (é o de maior ganho em toques no painel,
  e nenhum caminho escrito muda).
- **AF-26:** aprova? Sugestão: **sim** (repetição na mesma tela).
- **AF-27:** aprova? Sugestão: **sim**, só a tela; a ação do servidor fica até você decidir se haverá outro teste no
  sandbox.
- **AF-28:** aprova? Sugestão: **não agora** (organizar é raro; o toque a menos não paga a troca de um caminho que a
  assistente e o mapa citam).
- **AF-29:** aprova? Sugestão: **não agora** (só vale se o bloqueio for semanal; olhar o uso das primeiras clínicas
  antes de pôr um segundo botão no alto da Agenda).
