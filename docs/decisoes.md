# Registro de decisões

<!-- caminhos-antigos: começo (documento histórico: cada decisão guarda os caminhos da época em que foi escrita; não são conferidos, DEC-208) -->

Todas as decisões da RXSync num lugar só. Antes estavam espalhadas pela #15 (e seus comentários), pela #7, pelo
`sql/026`, pelo `docs/projeto-1-gestao-inteligente.md` e pela descrição dos PRs. A partir de agora, **decisão nova entra
aqui** (no mesmo PR que a aplica, ou num PR só de documento) e a Issue ou o PR só aponta para o número dela.

**Como ler:**
- Cada decisão tem um número **DEC-NNN** que nunca muda nem é reaproveitado.
- Decisões parecidas foram **agrupadas por assunto** (decisão do Jean, 14/10/2026). A linha "Código antigo" diz quais
  códigos de antes (D1, B3, P7…) estão dentro de cada uma.
- **Situação:**
  - **vigente**: vale hoje;
  - **substituída por DEC-NNN**: valeu até outra decisão tomar o lugar;
  - **cancelada**: não vale mais e nada tomou o lugar;
  - **adiada**: está escrita e pronta, mas o Jean deixou para depois; ainda não vale (o texto diz o que falta);
  - **em conflito, decidir**: as fontes dizem coisas diferentes; o Jean decide.
- "Por quê" e "Descartado" só trazem o que estava escrito nas fontes. Quando a fonte não diz, está escrito
  "não registrado". Nada foi inventado.
- Quando o registro passar de cerca de 50 decisões **novas**, ele vira uma pasta `docs/decisoes/` com um arquivo por
  decisão (DEC-006).

**Como acrescentar uma decisão:** copie o bloco do fim deste arquivo, use o próximo número livre (hoje: **DEC-362**; estão reservadas a DEC-354 (do #450, tirar uma clínica do programa de indicação) e a DEC-356; a DEC-355, a DEC-357 (do #470, o registro e o limite da leitura do orquestrador), a DEC-358, a DEC-359, a DEC-360 e a DEC-361 já entraram; a DEC-347 está reservada para outro PR; a DEC-342 é do #450 (indicação); as DEC-295 a DEC-310 são dos PRs da pilha aberta em 08/12/2026, e as DEC-311 a DEC-313, dos consertos do Reservio),
correspondente.

## Índice

| Nº | Assunto | Situação | Código antigo |
|---|---|---|---|
| **Jeito de trabalhar** | | | |
| [DEC-001](#dec-001) | Toda entrega é um PR; o Jean faz o Merge | vigente, menos o Merge, que passou ao orquestrador (substituída em parte por DEC-222) | — |
| [DEC-002](#dec-002) | Trabalho por pacote: perguntas no começo, um PR aberto por vez, roteiro único no fim | vigente | B11, B12 |
| [DEC-003](#dec-003) | Mudança no site e no n8n: um PR em cada, n8n primeiro | vigente | — |
| [DEC-004](#dec-004) | O dono é o Jean; o nome do CNPJ não muda | vigente (o nome no site e nos documentos novos: DEC-175; o Merge: DEC-222) | — |
| [DEC-005](#dec-005) | Cópia nova do n8n antes de editar, pedida pelo `backup-agora` | vigente | — |
| [DEC-006](#dec-006) | Um registro de decisões, um índice de Issues e um quadro | vigente | — |
| [DEC-007](#dec-007) | Etiquetas: prioridade separada do assunto | vigente | — |
| [DEC-008](#dec-008) | Todo PR que muda um fluxo atualiza o mapa | vigente (completada pela DEC-130) | — |
| [DEC-009](#dec-009) | A demonstração do Enterprise continua no site público | vigente | — |
| [DEC-010](#dec-010) | O repositório `avxautomacao` fica fora da organização | substituída por DEC-128 | — |
| [DEC-011](#dec-011) | Política v8: só o link para os Termos | vigente | — |
| [DEC-118](#dec-118) | Auditorias em `docs/auditorias/`, Issues por grupo e cruzamento depois de cada pacote | vigente | — |
| [DEC-130](#dec-130) | Catálogo de funcionalidades no mapa, atualizado em todo PR | vigente | — |
| **Regras do produto** | | | |
| [DEC-012](#dec-012) | Tudo configurável; função nova entra desligada | vigente | — |
| [DEC-013](#dec-013) | Que plano libera cada lote | vigente | — |
| [DEC-014](#dec-014) | Liga/desliga por clínica e por médico | vigente | — |
| [DEC-015](#dec-015) | O banco só acrescenta; SQL aplicado nunca é editado | vigente | — |
| [DEC-016](#dec-016) | Código do paciente curto e aleatório | vigente | — |
| [DEC-017](#dec-017) | Telefone é contato; como achar o paciente | vigente | — |
| [DEC-018](#dec-018) | Regras de construção do workflow 10 | vigente (completada pelas DEC-122 e DEC-123) | — |
| [DEC-019](#dec-019) | Qual credencial do Chatwoot envia cada mensagem | vigente | E8 |
| [DEC-020](#dec-020) | Clínica de teste interna dentro da produção | vigente | — |
| [DEC-021](#dec-021) | Item 27 (Reservio por médico) fora do Projeto 1 | vigente (a ocupação por profissional do Reservio entrou pela DEC-173) | P1 e P5 (pequenos) |
| [DEC-103](#dec-103) | Botão "Agenda por médico": o modo médicos só liga com ele; quem já usava foi ligado | vigente | #77 |
| [DEC-104](#dec-104) | A IA dos pacientes remarca a mesma consulta (remarcar_agendamento) | vigente (completada pela DEC-122; com o Reservio, substituída em parte pela DEC-173) | #85 |
| [DEC-122](#dec-122) | IA da agenda: só a própria consulta, as regras da grade no banco; SQL novo falha rápido (lock_timeout) | vigente | #155 |
| [DEC-123](#dec-123) | Aviso à equipe que não saiu, uma retomada por mensagem, lembrete com 3 tentativas e a mesma regra do "parar" | vigente | #156 |
| **Relacionamento (Lote 6)** | | | |
| [DEC-022](#dec-022) | Workflow 14: avisos de retorno e convites, com limites | vigente | B1, B2, B4, B5, W1 |
| [DEC-023](#dec-023) | Botões do Lote 6 desligados, só no Gestão, com aviso | vigente | B6, W2 |
| [DEC-024](#dec-024) | SAIR e "não contatar" | vigente | B3, D6, D7, D21, E7, P8 (Pacientes) |
| [DEC-025](#dec-025) | Pesquisa de satisfação | vigente | B7, D3, D8 |
| [DEC-026](#dec-026) | Convite para avaliar no Google | vigente | B8, B9, D1, D2, D4, D5 |
| [DEC-027](#dec-027) | Mensagens de relacionamento só para quem já conversou | vigente | P7 (Pacientes, parte) |
| [DEC-028](#dec-028) | Workflow 14 não envia em feriado | vigente | — |
| [DEC-029](#dec-029) | API oficial da Meta: decisão adiada | vigente (em 26/10/2026, "não" para a migração agora, DEC-162) | W3 |
| [DEC-030](#dec-030) | Campos do Lote 6 entram na API | vigente | D9 |
| **API para extensões (Lote 5, plano Enterprise)** | | | |
| [DEC-031](#dec-031) | Núcleo da API: chave, limites, lista fechada | vigente | A1 a A13 |
| [DEC-032](#dec-032) | Avisos de eventos para o sistema da clínica | vigente | D10 a D15 |
| [DEC-033](#dec-033) | Envio de mensagens pedido pela API | vigente | D16 a D22, E1 a E11 |
| [DEC-034](#dec-034) | Números da equipe | vigente (completada pela DEC-119: DDD + 8) | P4 (pequenos) |
| **Pacientes (Lote 7)** | | | |
| [DEC-035](#dec-035) | Nome com e sem acento | vigente | P5 (Pacientes) |
| [DEC-036](#dec-036) | Juntar e editar pacientes | vigente | P4 (Pacientes) |
| [DEC-037](#dec-037) | Excluir paciente a pedido | vigente | P3, P6 (Pacientes) |
| [DEC-038](#dec-038) | Fim do teste ou do contrato apaga todos os dados da clínica | vigente (as exclusões ficam, DEC-105; pedido pelo painel, DEC-114) | P7 (Pacientes, parte) |
| [DEC-114](#dec-114) | Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados" | vigente (completada pela DEC-121) | #67 (parte), #73 (parte) |
| [DEC-039](#dec-039) | A API não avisa "paciente alterado" | vigente | P11 (Pacientes) |
| [DEC-040](#dec-040) | Importação de pacientes por planilha | vigente | — |
| [DEC-041](#dec-041) | O assistente de gestão só lê pacientes | vigente | — |
| [DEC-105](#dec-105) | Exclusões do titular ficam no fim do contrato; data do aceite num formato só; vaga da fila limpa | vigente | #86 |
| **Auditoria e segurança** | | | |
| [DEC-042](#dec-042) | Mini teste sem CAPTCHA, com limites | vigente | P2 (pequenos), #7 item 7 |
| [DEC-043](#dec-043) | Avisos do painel no Telegram | substituída por DEC-184 | P3 (pequenos), #7 item 19 |
| [DEC-044](#dec-044) | Domínio próprio do n8n depois do Projeto 1 | substituída por DEC-052 | #7 item 22 |
| [DEC-045](#dec-045) | Datas guardadas como texto: não migrar | vigente | #7 item 26 |
| [DEC-046](#dec-046) | Token do Chatwoot guardado no banco | vigente | #7 item 6 |
| [DEC-052](#dec-052) | n8n fica no sslip.io | vigente | — |
| [DEC-094](#dec-094) | Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel | vigente (completada pela DEC-097: o código só antes do go-live) | — |
| [DEC-097](#dec-097) | Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha | vigente (a equipe entra pela DEC-115; a página é o `/painel/` desde a DEC-156; o link antigo acabou na DEC-212) | — |
| [DEC-115](#dec-115) | Equipe no painel: até 3 pessoas, e o que só o dono faz, conferido no banco | vigente (completada pela DEC-119) | — |
| [DEC-100](#dec-100) | Reservio só sincroniza clínica ativa | vigente | #68 |
| [DEC-101](#dec-101) | Sem checagem pública de e-mail na contratação | vigente | #70 |
| [DEC-106](#dec-106) | Aplicar SQL só da Action da main (prova OIDC do GitHub); aviso a cada token errado | vigente (completada pela DEC-108) | #95 |
| [DEC-108](#dec-108) | Assinaturas no n8n pelo Web Crypto, sem require; sem ele, o 00 aceita só com o token e avisa | vigente (a parte do 04 saiu com a DEC-109; o require do crypto no 00, DEC-228) | #95 |
| [DEC-119](#dec-119) | Webhook do Chatwoot assinado (observar → recusar), dono conferido no Chatwoot e chat do painel com a sessão de quem conversa | vigente | #91, #160 (N-02), #156 (A-08) |
| [DEC-120](#dec-120) | Asaas da RXSync: ciclo mantido depois da cobrança, cancelamento conferido, atraso por clínica, aviso respondido depois de gravar | vigente | #154 |
| [DEC-121](#dec-121) | A clínica que volta recomeça limpa; o contratado que para antes do go-live tem destino | vigente | #159, #73 |
| [DEC-129](#dec-129) | Telegram em HTML com o texto escapado em todos os bots (01, 02 e 04); o 02 não guarda as execuções que dão certo | vigente (a parte do Telegram saiu na DEC-184; o 02 continua sem guardar as execuções que dão certo) | #179, #98 (parte) |
| [DEC-134](#dec-134) | Dados pessoais fora do Telegram e os prazos que faltavam (limpezas que avisam, equipe, exclusões, chat do site, demo e execuções do n8n) | vigente (em parte substituída pela DEC-254) | — |
| [DEC-135](#dec-135) | Site: teto de chamadas à IA no mini teste, limites com trava, aviso do formulário só dentro do limite e limites do registro da demonstração | vigente | — |
| [DEC-136](#dec-136) | Painel: pausar e retomar a assistente (dono e equipe) e os acessos recentes; a Central vê o histórico com o IP | vigente, menos o "só retoma a pausa que ele mesmo fez" (substituída em parte por DEC-317) | #183, #184 |
| [DEC-137](#dec-137) | Painel: o fim do link antigo (`?t=`) por uma chave na Central, `painel_link_antigo` | substituída por DEC-212 (o `?t=` e a chave saíram no `sql/100`; antes, em parte, pela DEC-159; corrigida pela DEC-148) | #139 |
| [DEC-138](#dec-138) | `/email-recebido` (41): a assinatura do Resend conferida no banco, como a do Chatwoot | vigente (o `recusar` foi abandonado pela DEC-160; fica em `observar`) | #71 |
| [DEC-139](#dec-139) | Clientes e painel: um aviso por formulário e go-live, e-mails que falham avisam, e-mail e telefones conferidos, IP pelo proxy e limites com trava | vigente | #160 |
| [DEC-140](#dec-140) | Regras repetidas: nome com acento continua (P5), intervalo de 90 s num lugar só e as cópias conferidas pelo `verificar.mjs` | vigente (o código do 12 em quatro nós desde a DEC-173) | #82 |
| [DEC-141](#dec-141) | Publicação: o último commit publicado com sucesso no banco e só os SQL que faltam | vigente | #144 |
| [DEC-142](#dec-142) | Miúdos: o 10 segue com o banco fora na assinatura, o "agora" fixo nos cenários do 25 e só a v6 dos Termos | vigente | #169 |
| [DEC-143](#dec-143) | Política de Privacidade v18: o que muda (prospecção só na saúde, prazos novos, Telegram sem dados, fornecedores e só promessas com prova) e quando vale | vigente (completada pela DEC-144) | #158, #149, #99, #98, #101 |
| [DEC-144](#dec-144) | Política v18 também declara a IA da Central, tira o backup da seção 8 e cita o recebimento de e-mails pelo Resend | vigente | — |
| [DEC-145](#dec-145) | IA da Central: o banco conduz a conversa e roda as ferramentas, filtro do "nunca" na leitura e na proposta, nada muda sem o Confirmar | vigente | #186 |
| [DEC-146](#dec-146) | Análise › Métricas: as 8 métricas, o MRR com o anual à vista dividido por 12 e o "Custo de IA (Central e prospecção)" | vigente (o custo de IA, só da Central: DEC-224) | — |
| [DEC-147](#dec-147) | Ficha da clínica na Central: a pausa feita pelo painel e os envios das conversas; "fora da saúde" no filtro e no lote dos públicos | vigente (a parte dos públicos saiu: DEC-224) | N-23, N-27 |
| [DEC-148](#dec-148) | Entre os workflows, um código de uso único pedido ao banco (10 → 13, ferramentas do 13 → 24, 26 → 24); a IA nunca escolhe a clínica; sai a entrada "ações" do 13 | vigente | N-52 |
| [DEC-149](#dec-149) | Contatos do Chatwoot: saem com a clínica que sai, menos os protegidos; os que sobraram de antes, só com o "pode" do Jean | vigente | N-33 |
| [DEC-150](#dec-150) | Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente) | vigente | — |
| [DEC-151](#dec-151) | Política v19 e Termos v7: sem promessa de backup diário nem de atualização periódica; o resto do texto como está | vigente | N-38, N-72 |
| [DEC-152](#dec-152) | CSP em todas as páginas do site; estilos livres só no chat e nos Termos v1 a v6; a demonstração do antigo cliente Enterprise fica de fora | vigente | N-39 |
| [DEC-153](#dec-153) | O projeto do antigo cliente Enterprise não muda mais (o repositório vai ser excluído) | substituída por DEC-221 | — |
| [DEC-154](#dec-154) | E-mail recebido: o Telegram leva só o aviso e o domínio do remetente; o e-mail se lê no Resend | substituída por DEC-184 | N-34 |
| [DEC-155](#dec-155) | Cenário do simulador sem resultado esperado reprova; os que estavam assim ganharam o que conferir | vigente | — |
| [DEC-158](#dec-158) | Backup do banco: manual, feito pelo Jean | vigente | J-04 |
| [DEC-159](#dec-159) | Link antigo do painel (`?t=`): excluído de vez num PR, sem desligar a chave antes | concluída pela DEC-212 (o PR é o par 1 da #268) | J-23 |
| [DEC-160](#dec-160) | Resend: a recusa do `/email-recebido` foi abandonada; o 41 fica em `observar` | vigente | J-40 |
| [DEC-161](#dec-161) | Credenciais (#94): chave da cifra no banco, `DEPLOY_TOKEN` como está, Telegram num bot; a seção 4 fica para depois | vigente (a parte do Telegram saiu na DEC-184; a seção 4: DEC-296) | J-28 a J-30 |
| [DEC-162](#dec-162) | API oficial do WhatsApp: não (a DEC-029 fica) | vigente | — |
| **Documentos legais, preços e projetos** | | | |
| [DEC-047](#dec-047) | Como mudar a Política e os Termos | vigente (completada pela DEC-107) | L1, L2, L3, A13 |
| [DEC-107](#dec-107) | Termos novos para quem já é cliente: aceite no painel, com data e IP | vigente (completada pela DEC-113) | #74 |
| [DEC-113](#dec-113) | Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite | vigente | — |
| [DEC-048](#dec-048) | Quem decide o preço é o servidor | vigente | — |
| [DEC-049](#dec-049) | Projeto 1: código fechado, testes pendentes | vigente | — |
| [DEC-050](#dec-050) | Datalog da demonstração: temporário e separado | vigente | — |
| [DEC-051](#dec-051) | Prazos de guarda que o sistema aplica | vigente | A5, D14 |
| [DEC-111](#dec-111) | Página inicial só com promessas que têm prova (auditoria de 20/10/2026) | vigente | — |
| [DEC-112](#dec-112) | Google Analytics e chat do site só depois do aceite | vigente | — |
| [DEC-117](#dec-117) | Site: SEO, fonte no próprio site, página inicial nova, cartões dos planos (#78) e Política v16 | vigente (no ar desde o rxsync#66) | #78 |
| [DEC-156](#dec-156) | Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor | vigente (concluída em 26/10/2026) | — |
| [DEC-157](#dec-157) | A assistente se apresenta pela frase da clínica; sem texto fixo de emergência (o S6 não será feito) | substituída em parte pela DEC-282 (o prompt já não acrescenta "um atendimento automatizado e não uma pessoa": ela se apresenta como assistente virtual uma vez; a frase da clínica continua decidindo) | S6 |
| [DEC-164](#dec-164) | Taxa de implantação de R$ 999 mantida e explicada no site | substituída por DEC-182 | — |
| [DEC-165](#dec-165) | Plano Gestão: o selo continua "Recomendado" | vigente | — |
| [DEC-166](#dec-166) | Teste grátis: libera tudo do Gestão e segue a jornada da P5 | vigente (a frequência do resumo, diária ou semanal, entrou na DEC-330) | — |
| [DEC-167](#dec-167) | Jurídico sem advogado: cada ponto pelo caminho mais cuidadoso que o código já cumpre | vigente | J-47 |
| [DEC-168](#dec-168) | Cadastro da clínica: 5 anos depois do fim, saem os dados pessoais; ficam o código, as datas, o plano e os aceites | vigente | N-71 |
| [DEC-169](#dec-169) | Promessas de segurança (#101): TLS e OpenAI com prova; termo de confidencialidade pronto; a #101 fecha | vigente | T-6, T-7 |
| [DEC-170](#dec-170) | Desmarcar "vista" e desfazer o cancelamento pelo painel, só com o horário livre e no futuro; nenhuma mensagem ao paciente | vigente | S10, S13 |
| [DEC-171](#dec-171) | "Atendendo só no teste" ao abrir o painel e "Precisam de você" em Hoje (pedido de pessoa e urgência), 30 dias | vigente | S1, S3 |
| [DEC-172](#dec-172) | Guias do site: poucos guias úteis, um PR por guia, fonte em Markdown, montador, rascunho, endereço fixo e nenhum JavaScript | vigente | — |
| **Central RXSync** | | | |
| [DEC-053](#dec-053) | Central RXSync: o que é, o que fica fora, fases e prazos | vigente | — |
| [DEC-054](#dec-054) | Entrada na Central: senha + código do app Senhas, primeiro acesso pelo Telegram | substituída por DEC-062 | — |
| [DEC-055](#dec-055) | Avisos na Central sem o texto | substituída por DEC-179 | — |
| [DEC-056](#dec-056) | Falhas na Central sem a mensagem de erro; o 01 aceita falha no gatilho | vigente | — |
| [DEC-057](#dec-057) | Agregados de pacientes desligados até a análise jurídica | vigente | — |
| [DEC-058](#dec-058) | Bloqueio por tentativas erradas na Central | vigente | — |
| [DEC-059](#dec-059) | Aviso de toda entrada na Central no Telegram | substituída por DEC-184 | — |
| [DEC-060](#dec-060) | Coleta da Central sem credencial nova (GitHub pela Action, WhatsApp pelo 05) | vigente | — |
| [DEC-061](#dec-061) | Pedido de demonstração: Telegram sem dados; o 41 não guarda execuções que dão certo | vigente (completada pela DEC-129: o 02 também; em parte substituída pela DEC-254) | — |
| [DEC-062](#dec-062) | Entrada na Central simplificada: e-mail + senha + código no Telegram particular | substituída por DEC-180 | — |
| [DEC-063](#dec-063) | Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera | vigente (completada pela DEC-102 e pela DEC-166: o teste grátis libera o Gestão) | — |
| [DEC-102](#dec-102) | Plano numa regra só (rx_plano): vazio ou desconhecido é Essencial; descer desliga os botões do Gestão | vigente | #75 |
| [DEC-064](#dec-064) | Plano e cobrança pela Central: fila do Asaas, foto diária, preço especial com combinado | vigente | — |
| [DEC-065](#dec-065) | Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo | vigente | — |
| [DEC-066](#dec-066) | Central: liga/desliga num toque e confirmação em 3 níveis conferida no servidor | vigente | — |
| [DEC-067](#dec-067) | Central: chaves padrão (telas de leitura e edições de baixo risco ligadas) | vigente | — |
| [DEC-068](#dec-068) | Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP | vigente (o visual muda pela DEC-156) | — |
| [DEC-095](#dec-095) | Central com Face ID (passkey): dois fatores sem digitar, senha de novo no nível 3 depois de 12 horas | substituída por DEC-109 | — |
| [DEC-109](#dec-109) | Central sem Face ID: "Lembrar este aparelho" depois da senha + código, como no painel | vigente | — |
| **Prospecção ativa (Marketing)** | | | |
| [DEC-069](#dec-069) | Área 50–59 "Marketing" e os workflows 50 a 54 da prospecção | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-070](#dec-070) | Prospecção em Campanha › Conjunto › Anúncio, com versões imutáveis | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-071](#dec-071) | Números de prospecção na mesma Evolution: só o 54 usa a chave geral; IP compartilhado (risco aceito) | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-072](#dec-072) | Travas da prospecção; o disparo só liga com a Política v10 e o teste de balanceamento | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-073](#dec-073) | "Não contatar" da prospecção: permanente, para todas as campanhas, só o resumo | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-074](#dec-074) | Telefone do lead pelo número completo | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-075](#dec-075) | IA de resposta da prospecção: modelo do 10, prompt do banco versionado, memória no banco | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-076](#dec-076) | Medição da prospecção: o que cada mensagem guarda, funil e classificação sem telefone | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-077](#dec-077) | SerpAPI: só o mínimo, nunca o resultado cru (risco dos Termos do Google aceito) | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-078](#dec-078) | Central › Marketing: chaves desligadas e níveis (exceção à DEC-066) | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-079](#dec-079) | Prospecção: exportar sem telefone; avisos só com códigos, na categoria vendas | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-080](#dec-080) | Sub-workflow fica publicado; o 54 publicado com o relógio desativado | vigente na parte do sub-workflow publicado (a do 54 saiu com a DEC-224) | — |
| [DEC-081](#dec-081) | Disparo da prospecção: uma mensagem por número por rodada, sorteio do anúncio em partes iguais, token confirmado no envio | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-082](#dec-082) | Medição da prospecção: foto do dia, relatório com margem de erro, vencedor por teste e atribuição | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-083](#dec-083) | Política v10 publicada e balanceamento assinado: cada promessa vira trava no banco, escopo amplo, chaves liberadas e disparo desligado | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-084](#dec-084) | Prospecção ligada: workflows 50 a 54 publicados e o relógio do 54 religado, com as chaves desligadas e sem chamada de fora | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-085](#dec-085) | Central: ação de edição sem nível é recusada | vigente | — |
| [DEC-086](#dec-086) | Crescimento: as origens da prospecção numa linha só, "Prospecção" | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-087](#dec-087) | Central: sinal de vida do 52 e do 53 e o disparo segurado | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-088](#dec-088) | Públicos na prospecção: a busca e os contatos saem do conjunto, como no Meta Ads | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-089](#dec-089) | Demonstração: Pacote V1 pós-reunião na página do escopo, sem mudar o escopo | vigente | — |
| [DEC-090](#dec-090) | Demonstração do antigo cliente Enterprise: nome antigo cliente Enterprise e identidade visual dele | vigente | — |
| [DEC-096](#dec-096) | Prompt da prospecção inteiro: ver, editar o texto da campanha, testar a conversa e trava de preço | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-098](#dec-098) | Revisar conversas e "Sugerir melhorias" da prospecção, com a chave travada até o balanceamento assinado | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-110](#dec-110) | Prompt da prospecção com a implantação de R$ 999 e a regra do teste grátis | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-124](#dec-124) | Busca de leads a cada 30 segundos, uma rodada por vez e no máximo 1 alerta por hora com o banco fora | substituída por DEC-224 (a busca de leads do 50 saiu) | — |
| [DEC-125](#dec-125) | Demonstração por link: uma demonstração genérica com o nome da clínica, o uso registrado e o Telegram com a clínica | substituída por DEC-214 | — |
| [DEC-126](#dec-126) | Demonstração: manual, fluxogramas e tutorial saem de uma fonte só (`manual.js`); o uso do manual vai como "escopo" | substituída por DEC-214 | — |
| [DEC-127](#dec-127) | Demonstração: IA do paciente, IA da central e consumo de IA, simulados e com as regras fixas | substituída por DEC-214 | — |
| [DEC-128](#dec-128) | Formulário do site da AVX pelo workflow 41: só no Telegram (categoria avx), com os dados, fora do banco e da Central | substituída por DEC-229 (o formulário da AVX saiu do RXSync) | — |
| [DEC-131](#dec-131) | Fim do contrato: o painel abre nos 15 dias só para baixar e sair, e as conversas vão por e-mail a pedido | vigente (completada pela DEC-206: também a agenda e os pacientes) | #67 |
| [DEC-132](#dec-132) | Prospecção: o SAIR que sempre vale, um envio por vez, a IA que não responde depois do SAIR e a classificação sem inventar | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-133](#dec-133) | Prospecção só na saúde: clínicas, consultórios e profissionais de saúde (sem salões) | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-163](#dec-163) | Prospecção: a RXSync manda a primeira mensagem, como foi construída; o Jean liga as chaves | substituída por DEC-224 (a prospecção saiu) | — |
| **Pagamento das consultas** | | | |
| [DEC-091](#dec-091) | Link de pagamento fixo, marcação de "paga" e filtro de não pagas | vigente (completada pela DEC-099) | — |
| [DEC-092](#dec-092) | Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31 | vigente | — |
| [DEC-093](#dec-093) | Importação da agenda por planilha, no molde da DEC-040 | vigente (o ponto em aberto fechou na DEC-116; o arquivo .ics entrou na DEC-328) | — |
| [DEC-116](#dec-116) | Reservio: a consulta importada fica ligada à reserva | vigente | — |
| [DEC-173](#dec-173) | Reservio manda nos horários: serviços marcados pela clínica, horários e duração do Reservio na hora, reserva criada antes de confirmar, equipe pelo mesmo caminho, pendências para o que a API não faz | vigente | R-01 a R-14 (#220) |
| [DEC-174](#dec-174) | Página inicial no celular: a conversa volta abaixo dos botões, sem a barra fixa de baixo, topo com movimento leve e o botão do chat igual ao do Chatwoot | vigente | — |
| [DEC-175](#dec-175) | O nome civil do CNPJ (MEI) sai do site; fica "RXSync Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78" (risco do Decreto 7.962/2013 aceito) | vigente | — |
| [DEC-176](#dec-176) | Grupos, status e canais do WhatsApp nunca são atendidos: na conexão (Evolution) e no atendimento (10 e 52) | vigente | #224 |
| [DEC-177](#dec-177) | Onboarding em listas (tipos com duração e valor, formas de pagamento, convênios); o painel fica pronto no fim do onboarding; médicos e tipos criados no Gestão e no teste | vigente | #225 |
| [DEC-178](#dec-178) | Tour guiado do painel por pessoa (guardado no servidor) e arquivos à parte no painel (tour, app e service worker) em vez de subir o limite de 400 KB | vigente (as paradas do tour: substituídas por DEC-191) | #225 |
| [DEC-179](#dec-179) | Central de avisos com o texto (90 dias), e-mail dos urgentes e categorias que nunca vão ao Telegram (entradas, falhas, Precisam de você); substitui a DEC-055 | vigente | #225 |
| [DEC-180](#dec-180) | Entrada da Central pelo app autenticador (TOTP no banco, app Senhas do iPad) e 10 códigos de recuperação; o código pelo Telegram só até a ativação; substitui a DEC-062 | substituída por DEC-186 | #225 |
| [DEC-181](#dec-181) | Notificações no aparelho sem conteúdo (VAPID em JavaScript puro no 02, sem Web Crypto): Central (assuntos escolhidos) e painel (só "Precisam de você") | vigente | #225 |
| [DEC-182](#dec-182) | Implantação completa: serviço opcional de R$ 999 nos dois planos, cobrado junto com a primeira cobrança, com 1 ano de suporte no WhatsApp; substitui a DEC-164 | vigente | #225 |
| [DEC-183](#dec-183) | Consentimento separado para e-mails de novidades e promoções na contratação (caixa desmarcada), gravado e visível na Central | vigente; o lugar da caixa (Conta, fora do cadastro), substituído em parte pela DEC-270 | #225 |
| [DEC-184](#dec-184) | Nada mais vai ao Telegram: os workflows 01, 02 e 04 sem nós de Telegram; os avisos (inclusive os da AVX) vão à central de avisos | vigente (completada pela DEC-230 no e-mail recebido) | #225 |
| [DEC-185](#dec-185) | Asaas da RXSync na produção: adiada, continua no sandbox até o Jean decidir; pronto: o 30 não cobra a clínica de teste da cobrança na produção; nota fiscal desligada até o código do contador | adiada | #66 |
| [DEC-186](#dec-186) | Entrada da Central pelo código no e-mail de cadastro (workflow 04, "Mandar código por e-mail"); o app autenticador sai; trava do e-mail no `sql/083`; substitui a DEC-180 | vigente | #225 |
| [DEC-187](#dec-187) | Depois da auditoria de fluxo e design: "Precisa de você" em tudo o que se vê; o painel fica em 400 KB e a FAQ vai para um arquivo à parte; "Cobrar a Implantação completa" sai do plano; o workflow 02 passa a se chamar "02 - Sistema - Avisos" | vigente | auditoria de 01/11/2026 |
| [DEC-188](#dec-188) | Pix fora do Asaas: `cobranca_inicio` (primeiro vencimento combinado), `implantacao_paga_em`, `asaas_sem_avisos` no 30; a clínica da CLI-904; a receita mensal conta quem já pagou em implantação (muda a DEC-146) | vigente, menos o vencimento (dia 15) e o atraso depois do go-live (substituídos pela DEC-223) | — |
| [DEC-189](#dec-189) | Busca de públicos: paginação pela SerpAPI (`serpapi_pagination.next`), telefone fixo conferido no WhatsApp (até 15 por número por dia) e o modelo "Médicos" | substituída por DEC-224 (a prospecção saiu) | — |
| [DEC-190](#dec-190) | Excluir a clínica pela Central (de teste: na hora; de verdade: encerra hoje e os dados saem em 15 dias), marcar como teste só quem nunca pagou, o e-mail de entrada do dono e a origem da campanha | vigente | — |
| [DEC-191](#dec-191) | A árvore nova da Central (Vendas; barras do iPad e do celular), o tour do painel por tarefa, a demonstração com a faixa branca, o Consent Mode básico, os eventos recomendados (sign_up principal) e a página do anúncio com noindex | vigente (em parte: DEC-211) | — |
| [DEC-192](#dec-192) | O método de produto obrigatório (docs/front/metodo.md): primeiro o fluxo, depois o design; o PR mostra a árvore e os toques; o que a máquina confere | vigente | — |
| [DEC-193](#dec-193) | O assistente da Central não propõe as ações da DEC-190 (excluir clínica, marcar como teste, e-mail de entrada e modalidade): só pela tela | vigente | — |
| [DEC-194](#dec-194) | O aviso interno "Aviso NÃO chegou à clínica" sem o nome, o telefone e o motivo do paciente | vigente | — |
| [DEC-195](#dec-195) | Termos e Política: o horário de cada mensagem e a "mensageria interna" acertados na próxima versão de cada um | vigente (aplicada pela DEC-219) | — |
| [DEC-196](#dec-196) | Pente fino da camada 3 (interface): o texto de "Cancelar e excluir a conta" sem go-live, o cartão "Pedido anual em análise" fora do mapa, sem o campo "Plano alimentar" na demonstração; o visual do site e da demonstração e a janela da Central ficam como estão | vigente | — |
| [DEC-197](#dec-197) | "Ajustes da agenda" no lugar do botão "Horários"; "Como a clínica recebe" (Meus links de pagamento ou Asaas da clínica) com o link de cada tipo num lugar só; token e ID do negócio juntos ao conectar o Reservio, "falta o negócio" em tom neutro; a lista de plataformas leva ao link de agendamento | vigente | — |
| [DEC-198](#dec-198) | Revisão de texto da página inicial: sai "Sua equipe no controle", o problema entra na calculadora, 15 Dúvidas, nenhuma marca de sistema na inicial e no contratar, o teste aparece como Gestão, lembretes "entre 8h e 20h" e o FAQPage conferido | vigente | — |
| [DEC-199](#dec-199) | A página do painel (/painel-da-clinica/): prints do próprio painel com uma clínica inventada e telefones mascarados, o chat do assistente de gestão só com o texto fixo, o que é do Gestão marcado, sem preço, link só no rodapé | vigente (completada pela DEC-200) | — |
| [DEC-200](#dec-200) | A página do painel com o topo e o rodapé dos guias (montados pelo molde), o link no menu do celular e no rodapé dos guias, o caminho nos dados estruturados, o scroll_depth e "Preferências de cookies" (também na página do anúncio) | vigente | — |
| [DEC-201](#dec-201) | A seção "O painel da clínica" (#gestao) da página inicial: o print da tela Resultados, sem os desenhos e a conversa de WhatsApp com botões, os 4 pontos alinhados à página do painel e o link "Ver o painel por dentro" | vigente | — |
| [DEC-202](#dec-202) | A moldura de celular da página inicial (a conversa do topo inteira no celular e o print do painel), a seção do painel com o texto mais largo, o "R$" com espaço fixo, a Implantação, o rodapé dos planos e a nota das mensagens mais curtos, e os ícones com margem e maskable | vigente | — |
| [DEC-203](#dec-203) | A moldura de celular comum do site e uma escala só para os celulares (página inicial e /painel-da-clinica/), os prints do painel na moldura e na altura da tela, o "R$" com espaço fixo no app do painel e a entrada igual no painel e na Central | vigente | — |
| [DEC-204](#dec-204) | Página inicial: a retomada sem "uma vez só", a pausa da equipe sem o "(o padrão é 2 horas)" e o teste ao vivo só com a conversa (a agenda de exemplo sai do site e da resposta do workflow 40) | vigente | — |
| [DEC-205](#dec-205) | Excluir a clínica de verdade na hora só a pedido dela (abrindo mão dos 15 dias), guardando o mínimo; sem o pedido, encerra hoje e desconecta o WhatsApp na hora; a Central chama o 31 na hora | vigente | — |
| [DEC-206](#dec-206) | Congelar, renovar e reativar a clínica; a lista sem as que saíram; o cadastro numa folha só; conversas, agenda e pacientes por e-mail, também congelada; Política v22 | vigente | — |
| [DEC-207](#dec-207) | Os lugares das assistentes (06 e 13) gerados da lista oficial, com o que fica em cada lugar; o passo "Conferir caminhos da resposta" antes de enviar; o aviso em Alertas uma vez por dia, sem a conversa; o 06 conhece os lugares do painel da clínica | vigente | — |
| [DEC-208](#dec-208) | Revisão completa dos caminhos (#219): a lista gravada guarda os botões de cada tela e o nome de botão entre aspas é conferido; o mapa, a LGPD, o README, o CLAUDE.md e a descrição do PR entram na conferência; os documentos históricos ganham a marca "caminhos-antigos" | vigente | — |
| [DEC-209](#dec-209) | O assistente de gestão muda os ajustes do painel com proposta (antes e depois, 10 minutos) e confirmação posterior; a gravação pelo workflow 24; uma lista só do que entra e do que fica de fora | vigente | — |
| [DEC-210](#dec-210) | GEO: os robôs de busca e de treino pelo nome no `robots.txt` (Bytespider barrado) e as páginas de uso fora; o `lastmod` do sitemap conferido; uma oferta por preço nos dados estruturados; as 4 perguntas diretas nas Dúvidas; um PR por guia; sem `llms.txt` | vigente | — |
| [DEC-211](#dec-211) | A prospecção mais simples: sai o que não funciona, o raro sai da tela e fica no banco, um prompt por campanha, a campanha em 5 passos com "Ligar a campanha" e a Prospecção sem abas, com "Retomar" | substituída por DEC-224, menos o preço da OpenAI preenchido em Métricas, que fica (`sql/109`) | — |
| [DEC-212](#dec-212) | O fim do link do painel com token (`?t=`): só a sessão abre o painel; saem a chave `painel_link_antigo`, o `reenviar` do 24, o `senha_pedir_link` e a `rx_email_painel_novo`; as ações da Central passam a "Reenviar o endereço do painel" e "Encerrar todos os acessos" | vigente | J-23 |
| [DEC-213](#dec-213) | O painel antigo sai por inteiro: a página `autoedicao.html`, o aviso do `?t=` e as assinaturas antigas das funções (`sql/101`) | vigente | J-23 |
| [DEC-214](#dec-214) | As demonstrações por link saem do sistema inteiro (`demo/clinica/`, Central › Demonstrações, workflow 43 e `sql/102`); o formulário "Pedir demonstração" e a demonstração do antigo cliente Enterprise ficam | vigente | — |
| [DEC-215](#dec-215) | Reativar a clínica do plano anual à vista até o vencimento sugerido (`sql/103`); os relatórios do pente fino podem ganhar uma seção de retomada (exceção à DEC-118) | vigente | — |
| [DEC-216](#dec-216) | Termos e Política: o Resend com a agenda e os pacientes, e o "Sugerir melhorias" fora da Política, acertados na próxima versão de cada um | vigente (aplicada pela DEC-219) | — |
| [DEC-217](#dec-217) | Os testes do painel no Safari, no GitHub, com o limite de 45 minutos (como o Chrome) | vigente | — |
| [DEC-218](#dec-218) | Política e Termos: a seção 3.1 da Política sem o "Sugerir melhorias" e o Anexo I, 3.1, dos Termos sem a "isenção da Taxa de Implantação", acertados na próxima versão de cada um | vigente (aplicada pela DEC-219) | — |
| [DEC-219](#dec-219) | Os Termos v9 e a Política v24 (aplicam a DEC-195, a DEC-216, a DEC-218 e o J-50; fecham a #257), a chave `termos_v9` e as versões novas aceitas no painel enquanto a chave não é ligada (`sql/105`) | vigente | — |
| [DEC-220](#dec-220) | "Números que ela não responde" com até 3000 letras (antes, 300), no painel, na Central (`sql/106`) e nos workflows 13, 22 e 24 | vigente | — |
| [DEC-221](#dec-221) | O projeto do antigo cliente Enterprise sai por inteiro (a demonstração por link do antigo cliente Enterprise, workflow 42, tabelas e funções `demo_*`, Política v25; o repositório do antigo cliente Enterprise é apagado); o plano Enterprise e a API ficam | vigente | — |
| [DEC-222](#dec-222) | O repositório adota o `saas-standards` (bloco v6 no `CLAUDE.md`, `.gitignore` do modelo); o Merge passa a ser do orquestrador, com a CI verde; PR que apaga dado em produção, só com o ok do Jean | vigente | — |
| [DEC-223](#dec-223) | Pix fora do Asaas sem atraso nem suspensão (`pagamento_fora_asaas`, `sql/108`; vencimento todo dia 15) e o WhatsApp que cai: faixa no painel e e-mail à clínica | vigente (a marca muda pela Central: DEC-226); as 2 checagens, pela DEC-257 | — |
| [DEC-224](#dec-224) | A prospecção sai do RXSync sem sobrar nada: workflows 50 a 54, tabelas `prosp_*`, Central, assistente, site, Política v26, verificadores e documentos; o preço do token da IA fica em Métricas | vigente (concluída) | — |
| [DEC-225](#dec-225) | Sem Telegram em nenhum lugar: a chave do aviso interno passa a se chamar `aviso_equipe` (`sql/110`, workflows, verificador, cenários e documentos) | vigente | — |
| [DEC-226](#dec-226) | O Pix combinado fora do Asaas marcado e desmarcado pela Central (ficha › Cobrança, nível 3, `sql/111`) | vigente | — |
| [DEC-227](#dec-227) | A clínica CLI-904 fica: sem cobrança em 15/12/2026, a próxima em 15/01/2027, sem cancelamento; o plano não muda (`sql/113`) | vigente | — |
| [DEC-228](#dec-228) | A prova do GitHub no 00 pelo crypto do Node (`NODE_FUNCTION_ALLOW_BUILTIN=crypto` no Compose do n8n), com o Web Crypto e o token como reserva | vigente (o método no resumo da publicação: DEC-232) | — |
| [DEC-229](#dec-229) | O formulário da AVX sai do RXSync: nada no 41 nem no 02; os avisos dela e o assunto AVX saíram da Central no `sql/114` (ADR 0011) | vigente | — |
| [DEC-230](#dec-230) | E-mail recebido: o Jean lê no Resend (o `contato@`, canal da Política para os titulares, inclusive); o 41 continua só com o aviso; ele responde pelo próprio e-mail; nenhuma chave nova no Resend | vigente | — |
| [DEC-231](#dec-231) | Design pelo caminho do ADR 0004 reescrito (pesquisa → protótipo em HTML → código, bloco v9); a ferramenta de design de terceiros sai de tudo, inclusive o ícone dela da cópia do Lucide do site | vigente | — |
| [DEC-232](#dec-232) | O resumo da Action "Publicar" diz por qual método o 00 conferiu a prova do GitHub (crypto do Node, Web Crypto ou só o token) | vigente | — |
| [DEC-233](#dec-233) | Fase 4: as respostas do Jean às Q-F4-1 a Q-F4-16 (a CLI-903 não vem, o Chatwoot e a Evolution num Postgres dedicado novo, o n8n num endereço novo trocado em tudo, a clínica de teste nova, Métricas do zero, janelas o quanto antes) | vigente; o Postgres dedicado novo, substituído pela DEC-255 | — |
| [DEC-234](#dec-234) | A clínica CLI-903 fica "Suspenso", não passa pelo fim de contrato pelo 31 e não vem para o banco novo; some com o Postgres dedicado (Q-F4-17) | vigente | — |
| [DEC-235](#dec-235) | Fase 4, trilha 1: o Chatwoot e a Evolution nos endereços automáticos do Dokploy (os 12 workflows, os cenários, o site e os documentos) e a Política v27 (o sslip.io também no chat e no WhatsApp) | vigente | — |
| [DEC-236](#dec-236) | Fase 4: o workflow 07 e a Action "Fase 4" montam, copiam e conferem o banco novo, sem as linhas saírem do n8n; temporários (saem no PR 6) | vigente | — |
| [DEC-237](#dec-237) | Os Termos v10 com a Fase 4 (a BrasilAPI, o sslip.io e o Reservio no Anexo II; `sql/115`, a chave `termos_v10`; um e-mail só com a v9) | vigente (a chave e o e-mail: substituídos em parte pela DEC-262; a chave e o e-mail à mão, pela DEC-290) | — |
| [DEC-238](#dec-238) | A credencial única do Postgres nos workflows fica (risco aceito; ponto 5 da Central) | vigente | — |
| [DEC-239](#dec-239) | O padrão de nomes da #265: a seção 3 do relatório, as 6 linhas do dicionário, `cliente_id` e `/webhook/autoedicao` como exceção, os pacotes B a D depois da Fase 4 | vigente | D-09 |
| [DEC-240](#dec-240) | Redesenho: corpo do site em 18 px (`--t-corpo-site`), a tela Hoje como prova, WCAG 2.2 AA só depois dos testes, depoimento sem número, animação que para; sumário do contrato e arrependimento viram tarefas jurídicas do Jean | vigente | — |
| [DEC-241](#dec-241) | O card do CFM no site sem "Pronta para", conferido com a resolução | vigente | — |
| [DEC-242](#dec-242) | A Fase 4 anda de dia: cada passo que só tira o Chatwoot ou a Evolution do ar pelo "Deploy" (1 a 2 minutos) acontece assim que estiver pronto; as janelas maiores seguem à noite (DEC-233); o calendário da seção 10.2 do plano refeito | vigente | — |
| [DEC-243](#dec-243) | O código do WhatsApp que não vem no Reconectar: o 23 responde "gerando" (nunca um código vazio), o painel espera uns 45 segundos, avisa a RXSync (`qr_nao_veio`, `sql/116`) e diz à clínica o que fazer; a Evolution passa à v2.3.8 pelo Jean (o roteiro na descrição do PR) | vigente; o "Descartado" (o Restart e o Logout), substituído pelas DEC-251 e DEC-252 | — |
| [DEC-244](#dec-244) | O ritmo rápido da Fase 4: o ensaio 2 e a janela da trilha 2 na mesma noite (03/12), a trilha 3 no dia seguinte (04/12) e, sem dias de olho, o fim com a cópia completa testada em 05/12; os domínios antigos e o DNS, depois, sem data | vigente; as datas, substituídas pela DEC-249 e pela DEC-253; os domínios e o DNS, pela DEC-250 | — |
| [DEC-245](#dec-245) | A fila do RXSync depois da Fase 4: nenhuma Issue sem etapa (etapa 0, a Fase 4; depois #220, #223, #66, #168, #94 e #265) | vigente | — |
| [DEC-246](#dec-246) | A cópia completa do Postgres antigo é apagada logo depois do teste de restauração, no mesmo dia do fim (Q-F4-18) | vigente | — |
| [DEC-248](#dec-248) | As telas do Reservio no padrão do painel (#223): "Ajustes da agenda" sem moldura, como as outras entradas da tela; o que fazer no Reservio em Hoje e no "Filtro" da Agenda, com "Já fiz"; a Nova consulta só com os horários livres do Reservio e o serviço obrigatório; "Sincronizar agora" e "Como funciona" no ⋯ | vigente | — |
| [DEC-249](#dec-249) | O n8n de hoje usa SQLite: os workflows e as credenciais (criptografadas, com a mesma chave) passam pela linha de comando do n8n; o fuso fica `Europe/Berlin`; o ensaio 2 e a janela em 04/12, a trilha 3 em 05/12 e o fim em 06/12 | vigente; as datas da trilha 3 e do fim, substituídas pela DEC-253; o fuso, pela DEC-256 | — |
| [DEC-250](#dec-250) | Os domínios antigos (`app.` e `api.`) e o DNS saem no dia do fim, depois da 7.2, sem o registro de acessos do Traefik: tirar do Dokploy, conferir a clínica CLI-904 e apagar o DNS; se algo quebrar, o domínio volta | vigente | — |
| [DEC-251](#dec-251) | O "Reconectar ou trocar o número" mostra o código direto, sem religar antes: com a conexão travada (`connecting`), o 23 desfaz a sessão (o logout da Evolution) antes de pedir o código; no celular da clínica, o código de números; o "Reconectar" da faixa já começa | vigente | — |
| [DEC-252](#dec-252) | A vigia religa sozinha a conexão travada (`connecting`), uma vez por queda (o "Restart" da Evolution), e nunca desconecta ninguém; o alerta da queda traz o motivo guardado pela Evolution | vigente; as 2 checagens, pela DEC-257 | — |
| [DEC-253](#dec-253) | Tudo do RXSync fecha em 04/12/2026: a trilha 3 logo depois da trilha 2 e antes de a clínica CLI-904 reconectar o WhatsApp (ela lê o código uma vez só), depois o conserto do WhatsApp, o fim, o Asaas e a fila | vigente; a parada do Chatwoot na trilha 3, substituída pela DEC-255 | — |
| [DEC-254](#dec-254) | O "Lead sem aceite" não tem data nem IP de aceite (o 20 grava os dois só no aceite; o `sql/119` limpa os que ficaram); o cadastro novo, lead e aceite, vai ao Jean por e-mail com o nome, o telefone, o código e o passo | vigente | — |
| [DEC-255](#dec-255) | A trilha 3 só da Evolution, num Postgres dentro do Compose dela (`rxsync-evolution-pg`); o Chatwoot fica no Postgres do próprio Compose; a importação do Chatwoot sai; a chave geral da Evolution e o Redis trocados no fim | vigente | — |
| [DEC-256](#dec-256) | O registro do fim da Fase 4 (04/12/2026): o n8n no fuso de Brasília, o Redis antigo da Evolution que já não existia e a causa provável das quedas do WhatsApp da clínica CLI-904 | vigente | — |
| [DEC-257](#dec-257) | A vigia do WhatsApp de 5 em 5 minutos, com o alerta aos 10 minutos fora; o aparelho desfeito pelo próprio WhatsApp (401 ou 403) avisado na hora, como "precisa reconectar", ao Jean, à clínica, na faixa do painel e na Central; o 10 ignora o contato-robô; os registros da Evolution sem o conteúdo das mensagens | vigente | — |
| [DEC-258](#dec-258) | O conhecimento da Maria para a RXSync (`maria/conhecimento.md` e `maria/perguntas.json`), conferido em todo PR, e a Action "Publicar na Maria", desligada até o Jean gravar a chave | vigente | — |
| [DEC-259](#dec-259) | A caixa do WhatsApp (cadastro, mini teste e pedido de demonstração), a campanha (UTM) no cadastro e o cadastro parado há 12 meses apagado; os Termos v11 vão para o passo 17 | vigente (os Termos v11 sozinhos: substituída em parte pela DEC-262; o prazo do cadastro parado antes da conta, pela DEC-265) | — |
| [DEC-260](#dec-260) | O aviso à Maria: a fila `maria_saida`, os gatilhos do cadastro, do mini teste e do pedido de demonstração e o workflow 44, com os 4 tipos ligados no PR 12; nada sai antes da chave do Jean (J-87) | vigente (o lead novo vai sempre com a chave: DEC-261) | — |
| [DEC-261](#dec-261) | Lead novo nunca fica sem resposta: o e-mail ao Jean na hora (pedido de demonstração, cadastro começado e teste ao vivo) e o lead novo sempre à Maria com a chave dela (`sql/123`) | vigente | — |
| [DEC-262](#dec-262) | Os Termos v10, v11 e v12 numa versão só, no passo 17 do plano da Maria, com um e-mail de 30 dias e um aceite | vigente (saiu como os Termos v11, DEC-276; a chave e o e-mail à mão: substituída em parte pela DEC-290) | — |
| [DEC-263](#dec-263) | O cadastro progressivo: o plano (a conta com 4 coisas, o mínimo, conectar, o resto em contexto, o CPF ou CNPJ só no pagar) e a retomada de quem parou (e-mail a todos; WhatsApp da Maria a todos, com o risco de bloqueio aceito) | vigente (o plano, aprovado pela DEC-265) | — |
| [DEC-264](#dec-264) | Os leads na Central: as respostas do Jean às Q-LD-1 a Q-LD-6 (as listas saem do Crescimento; a Maria devolve o que fez num evento só; a primeira mensagem dela conta como "Em conversa"; um lead por pessoa; Leads na barra e no trilho; as metas da medição) | vigente (o código saiu com a DEC-267) | — |
| [DEC-265](#dec-265) | O cadastro progressivo: as respostas do Jean às Q-CP-1 a Q-CP-6 (o fluxo aprovado; só o código no e-mail no começo; o cadastro parado antes da conta apagado em 30 dias; o teste sem cartão; a primeira resposta real; as duas bases na Política) | vigente | — |
| [DEC-266](#dec-266) | O chat da Maria no site, no lugar do Chatwoot (o passo 15): a janela pede a dúvida, o nome, o WhatsApp e a caixa, e a conversa segue no WhatsApp; a reserva na Central; as respostas do Jean às Q-CM-1 a Q-CM-8 | vigente (o código saiu: `sql/125`, o 45, o 44 e a janela no site; a caixa, a reserva ao abrir, o nome na janela e o chat da equipe: substituída em parte pela DEC-291; o "um pedido parado há 10 minutos": substituída em parte pela DEC-293) | — |
| [DEC-267](#dec-267) | O código dos leads (`sql/124`, o 04 e a seção Leads da Central) e o teto de 30 e-mails de lead por dia ao Jean, com um resumo quando passa | vigente | — |
| [DEC-268](#dec-268) | O pedido do chat em Leads com o próprio prefixo (`h-`) também nas marcas, e o teto geral de 30 pedidos do chat por hora (`sql/126`) | vigente | — |
| [DEC-269](#dec-269) | O teto geral do chat avisa o Jean uma vez por hora, só na Central, no aparelho e no e-mail (pelo 02; não pela Maria, decisão do Jean), e o índice da contagem por hora (`sql/127`) | vigente | — |
| [DEC-270](#dec-270) | As Q-CP1-1 a Q-CP1-7 do cadastro progressivo respondidas pelo Jean com as sugestões: o e-mail e o código sem senha, só o código no começo, o WhatsApp da clínica, um aceite só e a caixa de novidades em Conta, o mínimo numa tela, a primeira cobrança no fim do teste e a recusa sem confirmar o número | vigente | — |
| [DEC-271](#dec-271) | Os 29 achados do ajuste fino (AF-1 a AF-29) aprovados pelo Jean como sugeridos: o AF-28 fica como está (substituído pela DEC-273); o AF-1 e o AF-27 só junto com a troca do Asaas para a produção; o AF-29 só se o bloqueio for semanal | vigente (o AF-28, substituído em parte pela DEC-273) | — |
| [DEC-272](#dec-272) | A assistente só responde mensagem nova do paciente, uma vez cada (nada do histórico que a reconexão reentrega, do próprio aparelho nem de robô de empresa); fica calada 12 horas depois que a clínica responde; nunca retoma conversa sozinha (a retomada sai para todas); assunto que não é da clínica não vira oferta de consulta; o arquivo que ela não lê vai para a equipe com um "Recebi" só | vigente (substituída em parte pela DEC-307: a conversa do arquivo é a de agora, 12 horas sem mensagem abrem outra; o chamado do arquivo junta o motivo do pedido) | — |
| [DEC-273](#dec-273) | O ajuste fino do painel no código (AF-2, AF-6, AF-9, AF-19, AF-20, AF-21 e AF-28): os nomes do dicionário, os filtros da Agenda no feminino sem o "Ver as canceladas" no ⋯, e o "Organizar" ao lado do título de Pacientes (o AF-28 entra agora, por escolha da sessão, que o Jean deixou decidir); o AF-25 saiu com a DEC-277 | vigente | — |
| [DEC-274](#dec-274) | O ajuste fino da Central no código (AF-3 a AF-5, AF-7, AF-8, AF-10 a AF-18, AF-22, AF-23 e AF-26): os nomes do painel na ficha, a ordem do menu Ações, o "‹ Voltar" para o Mais, a aparência no Mais, as notas com o nome da chave, sem números repetidos; o AF-24 saiu com a DEC-275 | vigente | — |
| [DEC-275](#dec-275) | O número de avisos não lidos no botão Avisos (barra, trilho e menu) e no "Mais" o total das seções que ficaram nele (AF-24, `sql/131`) | vigente | — |
| [DEC-276](#dec-276) | Os Termos v11 e a Política v29: a versão única da DEC-262, sem a retomada (DEC-272), com a pausa de 12, 24 ou 48 horas, o suporte pelo WhatsApp de atendimento e as mensagens da assistente da RXSync ao responsável pela conta; a chave `termos_v11` (`sql/132`) | vigente (a chave e o e-mail à mão: substituída em parte pela DEC-290) | — |
| [DEC-277](#dec-277) | O AF-25: "Integração e planilhas" vira um grupo com título dentro de Ajustes da agenda, sem a tela do meio; o Reservio, o link, a importação e as importações ficam a um toque a menos | vigente | — |
| [DEC-278](#dec-278) | O webhook da pessoa que saiu da Maria (`pessoa.saiu`, workflow 46, `sql/134`): a chave pelo SHA-256, os campos exatos, o repetido ignorado e o 409; a pessoa achada pelo código, bloqueada pelo código e pelo código do telefone (HMAC com o segredo do banco), sem apagar o cadastro; nasce desligado | vigente | — |
| [DEC-279](#dec-279) | Os avisos das clínicas clientes à Maria pela `maria_saida` (o PR 17, `sql/135`): a implantação parada, o fim do teste, o WhatsApp que cai e volta, o começo da operação, o cancelamento, a clínica parada e a mensalidade em atraso; sempre o responsável pela conta; um por ocorrência; nasce desligado | vigente | — |
| [DEC-280](#dec-280) | O cadastro progressivo no servidor (o CP-2, `sql/136`): a conta nasce com o nome, o e-mail, o WhatsApp e o aceite, pelo código no e-mail, sem senha, "Em teste" e sem plano; um teste por WhatsApp; o faturamento passa ao pagar; o mínimo no lugar do onboarding; entrar só com o e-mail e o código | vigente (o número que atende e o teste por esse número: substituída em parte pela DEC-310) | — |
| [DEC-281](#dec-281) | As respostas do Jean de 05/12/2026: as páginas de uso fora do índice; o endereço fixo `/termos/`; a página `/precos/`; os guias 13 a 16 publicados (lembrete e confirmação em dois); as Q-CP2-1 a Q-CP2-8 com as sugestões (o CP-4 antes de o CP-3 ir ao ar; o IP de 90 dias na Política no CP-3); quem está no meio do cadastro antigo continua de onde parou até o CP-5 e vem primeiro na retomada | vigente | — |
| [DEC-282](#dec-282) | A assistente das clínicas mais natural (pedidos do Jean de 05/12/2026): o arquivo recebido com "Recebi, obrigada!", sem anunciar limitação; a apresentação como assistente virtual uma vez, na primeira resposta, sem "automatizado"; até 3 balões curtos, uma pergunta por vez e nunca a mesma pergunta de novo (conferido no código, "Preparar a resposta"); o caminho da retomada sai do workflow 10 | vigente (substituída em parte pela DEC-307: a apresentação na primeira resposta de cada conversa, sem o "reagir primeiro" com "Entendi", e a frase repetida também conferida) | — |
| [DEC-283](#dec-283) | O pagar do cadastro progressivo (o CP-4, `sql/137`): a conta em teste sem plano escolhe o plano e passa os dados de quem paga em Conta › Plano e pagamento › "Escolher o plano"; o valor da tabela `precos`; a cobrança pelo mesmo pedido ao 30 do "pagar o teste"; o caminho de hoje igual | vigente | — |
| [DEC-284](#dec-284) | As respostas do Jean de 06/12/2026: as Q-RN-1 a Q-RN-3 da assistente das clínicas (DEC-282) e as Q-CP4-1 a Q-CP4-5 do pagar (DEC-283) ficam com as sugestões | vigente (substituída em parte pela DEC-307: com a equipe, a resposta repetida vira uma variação curta em vez de nada) | — |
| [DEC-285](#dec-285) | O CP-3 do cadastro progressivo: o contratar só cria a conta (o D1 e o D2), o painel abre no primeiro acesso ("Sobre a clínica" e "Conectar o WhatsApp", `sql/138`), os links sem o plano e a Política v30 | vigente | — |
| [DEC-286](#dec-286) | Os Termos v12 (a resposta do Jean à Q-CP3-10): o contratar novo como ele é (1.1 sem CPF nem CNPJ e com o aceite único, 1.3 o registro que o código guarda, 4.13 um teste por WhatsApp, o painel também só com um código no e-mail; o topo, 1.2, 1.6, 4.5, 4.9, 4.11 e 7.8 sem o contratar anterior); a chave `termos_v12` (`sql/139`) e o e-mail de 30 dias às clínicas | vigente (a chave e o e-mail à mão: substituída em parte pela DEC-290) | — |
| [DEC-287](#dec-287) | O desenho do programa de indicação (a linha 17c do plano da Maria): o código e o link por clínica, os 15% na primeira mensalidade, o mês grátis depois do pagamento e dos 7 dias, a Central, o painel e a Maria, para o Jean aprovar; o código só depois do ok | vigente (o desenho foi aprovado e as questões respondidas: substituída no "o código espera o ok" pela DEC-297) | — |
| [DEC-288](#dec-288) | O Chatwoot sai do site (o passo 16 do plano da Maria): o chat da equipe e o `?suporte=1` pelo Chatwoot, o nó "Apagar chat do site" do 03 e a Política v38 (`sql/187`); o chat do site é só o da Maria, que já recebe pelo `rxsync.chat` | vigente | — |
| [DEC-289](#dec-289) | O fechamento da pilha do cadastro progressivo: o mapa, o índice (#89) e o "Onde paramos" em dia; o pente fino do código (sai a `rx_retomada_reservar`, `sql/141`; o 140 fica para a DEC-288) e o que ficou listado para depois | vigente | — |
| [DEC-290](#dec-290) | Os Termos sem chave na Central: a versão nova vale sozinha (na contratação, na hora; para quem já é cliente, 30 dias depois do aviso àquela clínica), com o e-mail de 30 dias automático pelo 25 e o registro de cada envio (`sql/142`) | vigente | — |
| [DEC-291](#dec-291) | O chat do site sem a caixa (`sql/143`: a base legal do pedido do titular, "Pediu resposta" na Central) e ligado do lado da RXSync só depois de a Maria ler a base (`sql/144`: o `chat.iniciado` na `maria_eventos`), sem o nome da Maria na janela ("RXSync" e "Atendimento automatizado"), sem o atalho para o chat da equipe e, fora do ar, o formulário de contato; a Política v31 | vigente | — |
| [DEC-292](#dec-292) | O chat do site sem texto fixo que elogia ou adivinha a mensagem: "Recebi. Para onde eu mando a resposta?" no lugar de "Boa pergunta…", sem o "Claro." no pedido de uma pessoa e o aviso do limite sem "dúvidas" nem a promessa "Respondemos todas" | vigente | — |
| [DEC-293](#dec-293) | O chat do site só cai com a fila parada de verdade (entre os `chat.iniciado` pendentes das últimas 2 horas, 2 ou mais há mais de 10 minutos ou 1 há mais de 30, `sql/145`) e a queda avisa em Alertas uma vez por hora, pelo 44, sem dado pessoal | vigente | — |
| [DEC-294](#dec-294) | O aviso do chat do site fora do ar (DEC-293) com o tipo próprio `chat_fora` em Central › Avisos, pelo 02 | vigente | — |
| [DEC-296](#dec-296) | Avisos internos e ferramentas da IA sem senha (#94, seção 4): os "Notificar (assunto)" chamam o 02 e as ferramentas da IA do 10 chamam o próprio 10 e o 12 por dentro do n8n, sem webhook e sem senha, e cada um só aceita quem deve chamar; o `/notificar`, o `/acionar-equipe`, o `/avaliacao` e o `/agenda-reservio` saíram; a credencial "Evolution API" só nos nós que chamam a Evolution | vigente | — |
| [DEC-297](#dec-297) | O programa de indicação aprovado (as respostas às Q-IND-1 a Q-IND-19) e a parte 1 do código: a tabela `indicacoes`, o código de cada clínica, a chave `indicacao_ligada` desligada e a Central (Financeiro › Indicações, o "Vale" e o "Não vale", o Hoje e a ficha; `sql/147`) | vigente | — |
| [DEC-298](#dec-298) | O programa de indicação, parte 2: os 15% na primeira mensalidade pela fila do 31, o pagamento no 30 e a rodada do dia (o mês grátis: a cobrança removida no Asaas), tudo desligado; o Pix combinado e o anual à vista de quem indicou para conferir (`sql/148`) | vigente | — |
| [DEC-299](#dec-299) | O programa de indicação, parte 3: o código no criar a conta e a conferência no pagar (o 20 e o 24 pelo banco), Conta › Indicar uma clínica e o mês grátis em Plano e pagamento, a linha do contratar, os Termos v13 (o Anexo V, a desistência em 7 dias por liberalidade e o "Sobre a clínica" na 9.2, DEC-302) e a Política v32 (`sql/149`); desligado | vigente | — |
| [DEC-301](#dec-301) | O CP-5 do cadastro progressivo: quem está no meio do cadastro antigo segue de onde parou, estado por estado (`sql/151`); "Sobre a clínica" pede o responsável técnico (a cláusula 9.2) e o 23 só faz o go-live da conta nova com a aprovação; o `onboarding.html` e o `conectar.html` levam ao painel; o 21 libera o painel; o próximo passo em contexto no Hoje | vigente (em parte pela DEC-335) | — |
| [DEC-302](#dec-302) | O resumo do contrato antes de pagar (J-77, Q-RD-6) e os 7 dias para desistir com devolução, por escolha da RXSync (J-78, Q-RD-7): em Conta › Plano e pagamento › "Escolher o plano", 4 pontos com os números do servidor e o link para os Termos; o FAQ e as páginas de preço dizem os 7 dias sem citar o CDC | vigente | — |
| [DEC-303](#dec-303) | O CP-6 do cadastro progressivo: a retomada por e-mail (workflow 47, `sql/153`), primeiro o cadastro antigo, um e-mail só a quem tem WhatsApp e a cadência a quem não tem; o "não quero receber" (`parar-de-receber.html` e o `List-Unsubscribe`) para sempre; a consulta à Maria antes de mandar; o gatilho da conta sem WhatsApp à Maria; a limpeza do cadastro parado 30 dias depois do último e-mail; a Política v33. Tudo nasce desligado | vigente (desligada até as chaves) | — |
| [DEC-304](#dec-304) | O CP-7 do cadastro progressivo: a medição em Central › Crescimento (30 dias), por semana do primeiro código pedido, com o resumo das 4 últimas semanas fechadas e as metas do plano; os marcos de cada clínica gravados por gatilhos (`sql/155`) | vigente | — |
| [DEC-307](#dec-307) | O caso da CLI-904 de 07/12/2026: a assistente das clínicas se apresenta na primeira resposta de cada conversa (o primeiro contato ou 12 horas sem mensagem, calculado no fluxo, com a frase pronta), não responde "Entendi" a um cumprimento, nunca manda a mesma frase duas vezes (conferido no código) e, ao passar para a equipe, diz o assunto; o detalhe novo vai para o mesmo pedido, sem outro aviso nem outro item, e a urgência sempre avisa (`sql/146`) | vigente | — |
| [DEC-308](#dec-308) | O índice das decisões vigentes (`docs/decisoes-indice.md`, gerado pelo `scripts/decisoes_indice.mjs` e conferido pelo `verificar.mjs`) e o `CLAUDE.md` enxuto, só com a regra que vale sempre, provado com 12 tarefas fixas antes e depois (ADR 0017, itens 8 e 9) | vigente | — |
| [DEC-309](#dec-309) | A medição do cache de prompt da OpenAI (ADR 0017, item 10), sem mudar o texto que o modelo vê: o 06 soma o `cached_tokens` e o `cache_write_tokens` no registro da pergunta e o 40 grava o consumo no teste, só números (`sql/156`); o 10 e o 13 medem-se pelo painel da OpenAI | vigente | — |
| [DEC-310](#dec-310) | "Conectar o WhatsApp" pergunta antes do código qual número vai atender (o do cadastro como sugestão, ou outro); o código sai para o número escolhido, que vira o WhatsApp da clínica e conta para o teste grátis; o do cadastro fica como o contato de quem criou a conta (`sql/157`) | vigente | — |
| [DEC-311](#dec-311) | Reservio (incidente de 07/12/2026 na CLI-904): a leitura pela data de criação, a conferência reserva por reserva a cada rodada (a reserva não encontrada sai só na segunda vez), nenhum lembrete sem a conferência no Reservio (sem ela, não manda e a clínica vê a tarefa "conferir"), a pesquisa só para consulta conferida e a conferência geral de todas as clínicas no Merge (`sql/158`), com os números na Central | vigente | — |
| [DEC-312](#dec-312) | Reservio (o incidente da CLI-904 continuou em 08/12/2026): a consulta nova entra também pela data da consulta (a lista de horários de hoje a 60 dias, e a reserva do horário que a RXSync não tem); a releitura geral não para numa reserva antiga sem horário e, no fim, o marco volta ao começo dela; a cancelada na RXSync e remarcada no Reservio volta no horário novo; a cancelada de outro lugar não impede a reserva nova; a contagem "Reservio hoje / RXSync hoje" de cada clínica, gravada e na Central (`sql/159`) | vigente (a volta da cancelada na RXSync: substituída pela DEC-313) | — |
| [DEC-313](#dec-313) | Reservio (a revisão independente de 08/12/2026, "não religar ainda"): a consulta cancelada na RXSync nunca volta a confirmada pela sincronização (a reserva ativa lá abre a tarefa "Cancele no Reservio"); a leitura pela data roda sempre e a página com erro é pulada; a cancelada sem a reserva ligada não vira consulta nova; a contagem casa pelo código da reserva e conta à parte as confirmadas sem código; a consulta de antes de conectar só recebe lembrete conferida; os estados da reserva num lugar só, pela documentação, e o desconhecido vira a tarefa "conferir"; o 429 não desliga a leitura por 1 hora; uma rodada por clínica (`sql/160`) | vigente | — |
| [DEC-314](#dec-314) | O número do Jean e o da Maria nunca viram o WhatsApp de uma clínica: a lista só no banco (`numeros_reservados` da `config_segredos`), a recusa no "Conectar o WhatsApp", o go-live parado com aviso em Alertas e o gatilho no `cadastro` (`sql/161`) | vigente | — |
| [DEC-315](#dec-315) | O go-live que não acontece com o WhatsApp conectado deixa de ser calado: o painel só diz "A assistente está no ar" depois do go-live, diz "A assistente ainda não está no ar" e o que falta, e o 23 avisa em Alertas (`sql/162`) | vigente | — |
| [DEC-316](#dec-316) | A mensagem de paciente que cai numa regra que cala (o `ativo` NAO, a caixa sem clínica no ar, a caixa do teste no lugar da do WhatsApp, a conversa atribuída) vira aviso em Alertas, um por clínica e por motivo por dia, e o 10 tem o teste de ponta a ponta sem celular (`sql/163`) | vigente | — |
| [DEC-317](#dec-317) | A pausa visível: o painel diz "A assistente está pausada", com quem pausou, quando e "Retomar a assistente" ao lado, em Hoje e em Conta › WhatsApp da clínica, e pergunta se quer retomar ao reconectar o WhatsApp; a clínica retoma pelo painel também a pausa que a Central fez a pedido dela (`sql/165`) | vigente (em parte pela DEC-334) | — |
| [DEC-318](#dec-318) | Reservio (a contagem "diferente" da CLI-904 em 09/12/2026): o horário do Reservio que não casa pelo código procura primeiro a reserva que a RXSync já conhece (o mesmo código do horário, ou o mesmo início e profissional), lida pelo código, antes do filtro por horário, que o Reservio ignora; a contagem diz as horas dos horários sem reserva achada | vigente | — |
| [DEC-319](#dec-319) | A primeira mensagem não se perde no go-live: a mensagem do WhatsApp que chega antes de a clínica ir ao ar espera até 1 hora e, quando ela vai, a assistente responde à última de cada conversa, uma vez, com as regras de sempre (`sql/166`) | vigente | — |
| [DEC-320](#dec-320) | Reservio, os riscos menores da cancelada que a equipe excluiu (DEC-313): a hora do cancelamento nunca vazia (a da exclusão, e a reserva marcada de novo pelo paciente entra); a reserva remarcada lá fica guardada com o horário novo; a limpeza pelo 03, todo dia, de todas as clínicas (a guardada pelo código, 400 dias); a tarefa sem a consulta com o nome do paciente (`sql/167`) | vigente | — |
| [DEC-321](#dec-321) | A IA das clínicas e da Central no Claude (o Sonnet 5.5), com a OpenAI de reserva automática: o 08 pergunta com o cache de verdade e a falta de crédito liga a reserva com aviso; o 09 volta ao Claude de hora em hora; o 10 e o 13 sem o nó de agente; duas chaves na Central (a clínica interna primeiro, depois todas, cada uma quando os Termos v14 valem para ela); a Anthropic nos Termos v14 (o aviso de 30 dias no dia seguinte; a v13 avisada não muda) e na Política v34 (`sql/168`) | vigente (desligada até as chaves; a espera pelos Termos v14 substituída pela DEC-332) | — |
| [DEC-322](#dec-322) | O aceite dos Termos v14 por WhatsApp: o Jean avisa as clínicas pela conversa, e o "ok" de cada uma vale como aceite, gravado com a hora verdadeira do ok e o canal "WhatsApp, confirmado pelo Jean" (`sql/169`); com ele, a clínica passa ao Claude na hora (com a `ia_claude_todas`) e não recebe o aviso de 30 dias | vigente | — |
| [DEC-324](#dec-324) | O mini teste: os valores são de exemplo e a assistente diz isso quando fala de um, só fala de valor se perguntarem e termina cada resposta oferecendo o horário do serviço principal (o clínico fica com o profissional); a origem do lead diz "página inicial" em vez de "/" (`sql/171`) | vigente | — |
| [DEC-325](#dec-325) | De onde a pessoa veio: o site guarda na aba só o domínio do endereço de referência (como google.com, nunca o endereço completo) e o manda com o teste ao vivo, o chat e o pedido de demonstração; a Central › Leads mostra "veio de google.com"; Política v35 (`sql/172`) | vigente | — |
| [DEC-326](#dec-326) | O assistente de gestão num balão no canto de baixo, com a apresentação de 3 passos na primeira vez, e no painel em todos os planos (o WhatsApp e o resumo do dia seguem do Gestão): nasce ligado, 20 perguntas por dia no Essencial e no teste, "Desfazer" por 24 horas; a Central com o mesmo balão, sem exemplos (desenho em `docs/front/assistente-balao.md`; o código vem depois) | vigente | — |
| [DEC-327](#dec-327) | Mensagem que a própria clínica manda do celular (fromMe) nunca é pergunta ao assistente de gestão: o 10 só abre o 13 com a mensagem confirmada na Evolution como vinda do contato; sem a confirmação, a mensagem do número do dono não é respondida nem conta no limite | vigente | — |
| [DEC-328](#dec-328) | A importação da agenda aceita o arquivo .ics do Google Agenda, do Outlook e do Calendário do Mac (RFC 5545), em todos os planos, no molde da DEC-093: lido no aparelho, sem escolher colunas, o título vira o nome, o telefone vem do título (ou o celular da descrição e do local), e o número repetido em nomes diferentes é descartado; a consulta sem telefone entra sem paciente e sem lembrete, e a prévia diz quantas; eventos repetidos só de 12 meses atrás a 12 à frente; nenhuma integração com o Google (`sql/174`) | vigente (as questões responderam na DEC-329) | — |
| [DEC-329](#dec-329) | As respostas do Jean às questões da DEC-328: a planilha CSV também aceita a consulta sem telefone (sem lembrete); Hoje ("Precisa de você") e o filtro "Sem telefone" da Agenda mostram quantas e onde completar; quando o telefone chega, o lembrete passa a valer se a importação foi feita com "Mandar lembrete" (gatilho no banco, `sql/175`); os eventos que não são consultas ficam como estão | vigente | — |
| [DEC-330](#dec-330) | O resumo do teste grátis por e-mail tem frequência por clínica: diária (o padrão de todas) ou semanal (a semana toda, quando o período desde o último resumo, ou o go-live, chega a 7 dias), mudada na Central (Configurações da clínica), sem código de clínica no workflow 25; a CLI-914 fica no semanal (`sql/176`) | vigente | — |
| [DEC-331](#dec-331) | Conectou, responde: o WhatsApp conectado é a assistente funcionando; desconectou (queda confirmada), para; reconectou, volta sozinha, sem botão; a pausa de propósito (Central, Jean, painel, suspensão, cobrança, fim do teste, contrato) nunca liga com a reconexão; no Merge, as clínicas conectadas com a assistente parada ficam paradas, com a marca da RXSync (`sql/177`) | vigente (em parte pela DEC-334) | — |
| [DEC-332](#dec-332) | Todas as clínicas no Claude com a chave `ia_claude_todas`, sem esperar os Termos v14 (a `rx_ia_claude_termos_ok` sai da escolha); a OpenAI fica só de reserva; a Política em vigor já cita a Anthropic, sem versão nova nem aviso; o risco jurídico escrito (`sql/178`) | vigente | — |
| [DEC-333](#dec-333) | A clínica de teste nova, do zero: a `RX-TESTE`, interna, zerada, com o e-mail e o dono do painel `jean@rxsync.com.br` (`sql/179`); a marca de interna a deixa fora de leads, Maria, retomada, Termos, cobrança, teste e resumo; a `RX-TESTE-INTERNA` antiga fica até o PR que apaga os dados de teste | vigente | — |
| [DEC-334](#dec-334) | Sem botão no painel: saem o "Pausar a assistente" e o "Retomar a assistente"; conectou, responde; desconectou, para; reconectou, volta sozinha; a pausa de propósito é só da Central (`sql/180`) | vigente | — |
| [DEC-335](#dec-335) | A assistente começa sem a aprovação do responsável técnico: o go-live não espera a declaração, que fica opcional no "Sobre a clínica" (`sql/180`, workflow 23); os Termos pedem a v16, não publicada | vigente | — |
| [DEC-336](#dec-336) | As mensagens que chegam com o WhatsApp desconectado não são respondidas na reconexão (fica a DEC-272) | vigente | — |
| [DEC-337](#dec-337) | A `RX-TESTE` é a clínica de teste da cobrança (`sql/180`) e do roteiro de testes; o workflow 02 aceita a `RX-TESTE` | vigente | — |
| [DEC-343](#dec-343) | APAGA DADO: a clínica de teste antiga, `RX-TESTE-INTERNA`, sai do banco de produção pelo "Excluir" da Central (`sql/186`), com o ok do Jean e o snapshot do dia | vigente | — |
| [DEC-361](#dec-361) | O 08 avisa a falha do Claude e a reserva ligada antes de perguntar à OpenAI (os dois "Notificar" acima no desenho): quem chama o 08 recebe a resposta da OpenAI, e não a saída do aviso; os cenários que dependiam da ordem antiga foram ajustados | vigente | — |
| [DEC-360](#dec-360) | O simulador dos cenários segue o n8n 2.x: a ordem v1 (o ramo de cima no desenho roda inteiro antes do de baixo, depth-first; o noOp roda e o laço do "Um de cada vez" dá a volta) e o `{success: true}` do Postgres que roda uma consulta que não é só SELECT e não devolve linha | vigente | — |
| [DEC-359](#dec-359) | O aviso ao dono, uma vez por ocorrência, quando o ciclo de 5 minutos do go-live desconecta outro número; o conferidor pega o `ADD x tipo` sem a palavra `COLUMN` | vigente | — |
| [DEC-358](#dec-358) | O que sobrou do chat antigo do site no Chatwoot, depois de o Jean apagar a caixa do site (12/12/2026): nenhum nó, workflow, SQL nem configuração era só dela; saem as menções nos comentários do 10, do 25 e do 31 e nos mapas; fica tudo o que serve às clínicas (o chat de teste, o `website_token`, a regra do `Channel::WebWidget` e os contatos antigos do 03) | vigente | — |
| [DEC-357](#dec-357) | A leitura do orquestrador ganha o registro de cada consulta (a consulta sem os números de 8 ou mais dígitos e quantas linhas voltaram, nunca o resultado; 30 dias) e o limite de 30 consultas por hora, somando as ferramentas do 07; quem grava é o n8n, o `rx_leitura` continua sem gravar (`sql/199`, o 07 e o 03) | vigente | — |
| [DEC-355](#dec-355) | O número conectado é sempre o da clínica, antes e depois do go-live (decisão do Jean): outro número desconecta na hora e nada é gravado; só o dono, pela sessão, troca; o go-live nunca grava um número diferente do escolhido; a Evolution sem o `ownerJid` fica sem reserva (a documentação não traz outro caminho); o `verificar.mjs` acusa o SQL que cria tabela, acrescenta ou renomeia coluna sem `SELECT rx_leitura_liberar();` e enxerga o `SECURITY DEFINER` depois do corpo (também `$f1$`) | vigente | — |
| [DEC-353](#dec-353) | A leitura do orquestrador: o workflow 07 (MCP Server Trigger) e o usuário `rx_leitura`, só de leitura, sem a `config_segredos` e as colunas de senha, token, chave e hash, sem máscara (decisão do Jean); as leituras prontas e a consulta livre conferida, até 1.000 linhas (`sql/194`) | vigente (o registro e o limite de 30 por hora entraram pela DEC-357) | — |
| [DEC-352](#dec-352) | O WhatsApp da clínica (o estado e o "Reconectar") em Hoje, a 1 toque; o "Testar a assistente" roda em paralelo e nunca tira a assistente do WhatsApp; sai o "Voltar a atender no WhatsApp" (o fluxo, o encaixe, a prancheta e o código: o 23, o 10, o 24, o `sql/195`, o `sql/196` e o painel) | vigente | — |
| [DEC-351](#dec-351) | A vigia da conexão (workflow 23) olha também a clínica no ar com o teste aberto, que antes ficava de fora e não tinha a queda do WhatsApp detectada; conectou ou reconectou o WhatsApp, o teste aberto fecha sozinho (`sql/193`); o "Voltar a atender no WhatsApp" com o WhatsApp fora do ar diz o caminho (o dono reconecta, a equipe pede ao dono) e o painel liga a faixa "Desconectado" | vigente | — |
| [DEC-350](#dec-350) | A página inicial com imagens e o painel como software: o print do passo 2 em "Como funciona", o tour de 4 telas em `#gestao` (abre em Hoje, com "Precisa de você" no alto; sem JavaScript, as 4 empilhadas), uma foto de banco gratuita, sem pessoa e com "Imagem ilustrativa", nas Perguntas (de 1024 px em diante) e na chamada final; títulos, textos e dados estruturados iguais | vigente | — |
| [DEC-349](#dec-349) | A falha só "Voltou a funcionar" depois de 3 rodadas com sucesso seguidas do mesmo workflow, sem falha no meio nem erro de nó que "continua se falhar" (os nós "Conferir erros da rodada" e "Registrar rodada com sucesso", último ramo de cada gatilho, e a `rx_central_rodada_ok`, `sql/192`), nunca por silêncio; só pelo caminho da falha (o nó dela) e nunca pela chamada sem assinatura (DEC-119); a que não roda mais fica aberta, sem lembrete; na Central, "Voltou a funcionar" ou "Fechada" (as do `sql/189`) no lugar de "Resolvida sozinha"; a fechada sai em 90 dias | vigente | — |
| [DEC-348](#dec-348) | O aviso à Maria de quem criou a conta e parou no meio do cadastro está ligado (`sql/191`): o `onboarding.parado` entra na `maria_eventos` (o teste parado no 3º dia e o pago parado, no máximo 3 vezes por clínica) e a chave `retomada_maria_conectar` passa a `SIM` (parou em "Conectar o WhatsApp"); o e-mail da retomada segue desligado | vigente | — |
| [DEC-346](#dec-346) | A falha avisa como a da Maria: uma vez por e-mail, de novo a cada 6 horas se continua (juntando as repetidas) e "Voltou a funcionar" quando se resolve sozinha (6 horas sem repetir); a Central mostra o estado em palavra ("Aberta", "Resolvida sozinha") e o "lido" das falhas é só "Já vi" (`sql/189`, o 01 e o 02); nada vai ao WhatsApp | vigente, menos o "resolvida sozinha" por 6 horas sem repetir (substituída em parte por DEC-349) | — |
| [DEC-345](#dec-345) | O conhecimento da Maria para o suporte ganha as respostas dos guias já publicados do site (R-026 a R-041; `site: não`, fora do FAQ) | vigente | — |
| [DEC-344](#dec-344) | O chat que vem do "Fale com o suporte" (o `?suporte=1` da `teste.html`) é suporte: a janela manda a origem `suporte`, o 45 deixa passar só esse valor, o `chat_pedidos` guarda a `origem` e o `chat.iniciado` sai com a `origem.canal` `suporte` (`sql/188`); a Maria atende com o manual de clientes e o que não souber vai ao Jean (marialuisa-sistema DEC-399) | vigente | — |
| [DEC-341](#dec-341) | A Central sabe o que a Maria fez com cada lead: o `lead.atualizado` (workflow 48, `sql/182`), com o lead a "Em conversa" ou "Não quis" e o estado da Maria no lead; nasce desligado | vigente | — |
| [DEC-338](#dec-338) | O que ficou da DEC-334 e da DEC-335: o pausar e o retomar saem da lista fechada do workflow 29 ("Ação inválida."), e o e-mail do 21 não cita mais a aprovação do responsável técnico | vigente | — |
| [DEC-339](#dec-339) | Os Termos 2026-12-v16: a aprovação do responsável técnico deixa de ser condição para o go-live (5.4, 5.5, 9.1 a 9.4); o aviso de 30 dias pelo `termos_versoes` (`sql/181`) e o 25 | vigente | — |
| [DEC-340](#dec-340) | A cópia diária do n8n não trava mais por uma publicação antiga que falhou, quando uma publicação verde mais nova, que leu o estado, já cobriu a falha | vigente | — |
| [DEC-099](#dec-099) | Link de pagamento para a consulta marcada pela equipe, só quando ela pede | vigente | — |

## Códigos antigos

Onde foi parar cada código usado antes deste registro.

| Código | Onde aparecia | Agora |
|---|---|---|
| D1, D2, D4, D5 | #15 | DEC-026 |
| D3, D8 | #15 | DEC-025 |
| D6, D7, D21 | #15 | DEC-024 |
| D9 | #15 | DEC-030 |
| D10 a D15 | #15 | DEC-032 (D14 também em DEC-051) |
| D16 a D20, D22 | #15 | DEC-033 |
| A1 a A13 | #15 ("A1–A13 ok"), PR #50 | DEC-031 (A5 também em DEC-051; A13 em DEC-047) |
| B1, B2, B4, B5 | #15 | DEC-022 |
| B3 | #15 | DEC-024 |
| B6 | #15 | DEC-023 |
| B7 | #15 | DEC-025 |
| B8, B9 | #15 | DEC-026 |
| B10 | #15 (privacidade v5) | DEC-047 |
| B11, B12 | #15 | DEC-002 |
| W1 / W2 / W3 | #15 | DEC-022 / DEC-023 / DEC-029 |
| E1 a E7, E9 a E11 | #15, comentário de 11/10 | DEC-033 (E7 também em DEC-024) |
| E8 | #15, comentário de 11/10 | DEC-019 e DEC-033 |
| L1 a L3 | #15, comentário de 11/10 | DEC-047 |
| P1 a P5 **(pequenos, 11/10)** | #15, comentário de 11/10 | P1 e P5 → DEC-021; P2 → DEC-042; P3 → DEC-043; P4 → DEC-034 |
| P3 a P8 e P11 **(aba Pacientes, 14/10)** | PR #60, `sql/026` | P3, P6 → DEC-037; P4 → DEC-036; P5 → DEC-035; P7 → DEC-027 e DEC-038; P8 → DEC-024; P11 → DEC-039 |

**Atenção aos códigos repetidos:**
- Existem **duas séries "P"** diferentes: os "pequenos" de 11/10 (P1 a P5, #15) e as decisões da aba Pacientes de 14/10
  (P3 a P11, PR #60 e `sql/026`). Por isso a tabela diz de qual série é cada uma.
- O **P7 da aba Pacientes** foi usado para duas coisas no PR #60 e no `sql/026`: "relacionamento só para quem conversou"
  (com o preenchimento de `conversou_em`) e "fim do contrato apaga tudo". Aqui viraram DEC-027 e DEC-038.
- **Não estão escritos em nenhum repositório:** o texto de cada A1 a A13 (a #15 só diz "A1–A13 ok"; o PR #50 cita A4 a
  A7, A11 e A12), a pergunta E12 (a #15 cita E1–E12 e responde E1–E11) e os P1, P2, P9 e P10 da série da aba Pacientes.
  Ficaram no chat em que foram decididos.

---

## Jeito de trabalhar

### DEC-001
**Toda entrega é um PR; o Jean faz o Merge**
- **Data:** 08/10/2026 (criação do repositório).
- **Decisão:** toda mudança entra por pull request em português, com o que muda e o que conferir. Nunca push direto na
  `main`. Exceções: o commit que muda `.github/backup-agora` (DEC-005) e os commits `[backup]` da Action de cópia.
- **Por quê:** o Jean trabalha só pelo iPad e confere cada mudança antes de ela ir para o ar.
- **Descartado:** não registrado.
- **Situação:** vigente, menos a parte do Merge: desde 30/11/2026 quem dá o Merge é o orquestrador, com a CI verde (substituída em parte por DEC-222).
- **Origem:** `CLAUDE.md` (PR #1).
- **Mapa:** —

### DEC-002
**Trabalho por pacote: perguntas no começo, um PR aberto por vez, roteiro único no fim**
- **Data:** 11/10/2026.
- **Decisão:**
  - cada pedido é um pacote: todas as perguntas de uma vez, no começo, com uma recomendação em cada; depois das
    respostas, os PRs saem em sequência sem parar para perguntar;
  - um PR aberto por vez: o próximo só abre depois do Merge e da publicação verde do anterior (enquanto o revisor
    confere um PR, o próximo já pode ser preparado);
  - antes de cada PR, conferir e mostrar no PR as regras do `CLAUDE.md` e da #15;
  - juntar no mesmo PR o que mexe no mesmo lugar e faz sentido junto;
  - no fim de cada pacote, um roteiro de teste único na RX-TESTE-INTERNA;
  - teste com consulta antiga pode ser montado pelo Adminer (B12);
  - mensagem do Jean com campo entre colchetes sem preencher: conferir o fato no GitHub e pedir o resto; nunca supor
    resultado de teste.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** B11, B12.
- **Origem:** #15, "Jeito de trabalhar (decisão do Jean, 11/10)" e "Pacote 3".
- **Mapa:** —

### DEC-003
**Mudança no site e no n8n: um PR em cada, n8n primeiro**
- **Data:** 10/10/2026.
- **Decisão:** quando uma mudança mexe no site e no n8n, abre-se um PR em cada repositório. O Merge é primeiro o do
  n8n, que aceita o jeito novo e o antigo, e depois o do site.
- **Por quê:** não registrado. A regra diz que o n8n entra primeiro aceitando o jeito novo e o antigo.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** #7 ("Ordem de Merge"); #15 ("Site e n8n separados, n8n primeiro"); `CLAUDE.md` do `rxsync`.
- **Mapa:** [site](mapa/site.md)

### DEC-004
**O dono é o Jean; o nome do CNPJ não muda**
- **Data:** 11/10/2026; completada em 14/10/2026.
- **Decisão:**
  - quem decide e faz o Merge é o Jean (Jean Duarte Cavalheiro, também encarregado de dados);
  - a razão social do CNPJ ("52.970.673 LUAN DUARTE CAVALHEIRO") continua como está na Política e nos Termos;
  - em 14/10/2026: no texto da #7, "Luan" virou "Jean"; o nome do CNPJ na Política e nos Termos e o e-mail do
    `sql/005` não mudam.
- **Por quê:** não registrado. Observação: o `sql/005` já foi aplicado e, pela DEC-015, não é editado.
- **Descartado:** trocar o nome do CNPJ nos documentos legais.
- **Situação:** vigente, menos a parte do nome do CNPJ no site e nos documentos novos (Política v20, Termos v8 em diante), substituída pela DEC-175 (31/10/2026), e a parte do Merge, substituída pela DEC-222 (30/11/2026): o Jean continua decidindo, e o Merge é do orquestrador.
- **Origem:** #15 ("Dono = Jean… Razão social do CNPJ fica."); PR #37 e rxsync#11 (`CLAUDE.md`); decisão do Jean em
  14/10/2026 (força-tarefa de organização).
- **Mapa:** —

### DEC-005
**Cópia nova do n8n antes de editar, pedida pelo `backup-agora`**
- **Data:** 08/10/2026; confirmada em 14/10/2026.
- **Decisão:**
  - antes de editar um workflow, pedir uma cópia nova do n8n mudando `.github/backup-agora` num commit direto na `main`;
  - depois de cada Merge, esperar a publicação verde antes do `backup-agora`;
  - nunca usar "Re-run jobs" numa publicação antiga (#34);
  - 14/10/2026: **não** trocar o `backup-agora` pelo botão Actions › Cópia diária do n8n › Run workflow.
- **Por quê:** o que foi mudado direto na tela do n8n não pode ser apagado por um PR feito em cima de uma cópia velha.
- **Descartado:** o botão Run workflow no lugar do commit (14/10/2026). Consequência: a `main` deste repositório não
  pode ter proteção que bloqueie esse commit. No plano gratuito do GitHub ela nem existe em repositório privado.
- **Situação:** vigente.
- **Origem:** `CLAUDE.md`; #15 ("Regras (decididas)"); PR #34; decisão do Jean em 14/10/2026.
- **Mapa:** [sistema](mapa/sistema.md)

### DEC-006
**Um registro de decisões, um índice de Issues e um quadro**
- **Data:** 14/10/2026.
- **Decisão:**
  - as decisões ficam só aqui, agrupadas por assunto, num arquivo só (pasta só depois de cerca de 50 decisões novas);
  - as Issues ficam só no `rxsync-sistema` (no `rxsync`, público, as Issues são desligadas);
  - a #89 é o índice por prioridade, sem caixinhas;
  - o andamento fica no quadro do GitHub Projects (A fazer, Esperando decisão, Fazendo, Conferir, Feito), com no
    máximo 3 em "Fazendo";
  - rotina semanal de uns 20 minutos (README).
- **Por quê:** as decisões estavam em 5 lugares, com contradições (DEC-021).
- **Descartado:** um arquivo por decisão desde já.
- **Situação:** vigente.
- **Origem:** força-tarefa de organização, 14/10/2026 (plano aprovado pelo Jean).
- **Mapa:** —

### DEC-007
**Etiquetas: prioridade separada do assunto**
- **Data:** 14/10/2026.
- **Decisão:**
  - prioridade pura, P1 a P4, no mesmo sentido do Anexo III dos Termos (P1 crítica, P2 alta, P3 média, P4 baixa);
  - "LGPD e segurança" vira etiqueta de tipo;
  - entram as etiquetas "api" (workflows 26 a 28) e "bloqueado";
  - "decisão do Jean" continua por enquanto, mesmo com a coluna "Esperando decisão" no quadro.
- **Por quê:** "P2 LGPD e segurança" misturava prioridade com assunto, e uma Issue de segurança P3 ficava sem a marca.
- **Descartado:** tirar "decisão do Jean" já.
- **Situação:** vigente.
- **Origem:** força-tarefa de organização, 14/10/2026. Lista em `.github/etiquetas.json`.
- **Mapa:** —

### DEC-008
**Todo PR que muda um fluxo atualiza o mapa**
- **Data:** 14/10/2026.
- **Decisão:** todo PR que muda um fluxo (workflow, SQL, página do site ou do painel) atualiza no mesmo PR a página
  correspondente de `docs/mapa/`. Se o PR for no site, o mapa é atualizado num PR aqui, com a ordem do Merge. O
  `verificar.mjs` avisa quando um workflow muda sem a página dele (só avisa, não bloqueia).
- **Por quê:** sem a regra, o mapa envelhece em poucas semanas, como as notas antigas dos workflows (#81).
- **Descartado:** bloquear o PR quando o mapa não muda.
- **Situação:** vigente.
- **Origem:** #88; o Jean deixou o texto a critério do Claude ("o que for certo"), 14/10/2026.
- **Mapa:** [README do mapa](mapa/README.md)

### DEC-009
**A demonstração do Enterprise continua no site público**
- **Data:** 14/10/2026.
- **Decisão:** a pasta da demonstração por link do antigo cliente Enterprise do `rxsync` continua no ar.
- **Por quê:** não registrado.
- **Descartado:** tirar a demo do site público.
- **Situação:** vigente. O que fica exposto está na #106; o registro de uso, na #99.
- **Origem:** decisão do Jean em 14/10/2026.
- **Mapa:** [site](mapa/site.md)

### DEC-010
**O repositório `avxautomacao` fica fora da organização**
- **Data:** 14/10/2026.
- **Decisão:** o `avxautomacao` (site de outra empresa) não é mexido. Ele aparece só no inventário.
- **Por quê:** não registrado.
- **Descartado:** padronizar o `avxautomacao` junto com os outros.
- **Situação:** substituída por DEC-128 (22/10/2026: o `avxautomacao` ganha o padrão de organização dos outros repositórios e o formulário dele passa pelo workflow 41).
- **Origem:** decisão do Jean em 14/10/2026.
- **Mapa:** —

### DEC-011
**Política v8: só o link para os Termos**
- **Data:** 14/10/2026.
- **Decisão:** a Política de Privacidade ganha a versão 2026-10-v8, que só corrige o link da seção 1 (levava aos Termos
  v1) e o que toda versão nova exige (número, data e linha no histórico). Nenhuma outra mudança de texto.
- **Por quê:** o link levava a uma versão antiga dos Termos (#103).
- **Descartado:** aproveitar a versão nova para outras mudanças.
- **Situação:** vigente.
- **Origem:** #103; decisão do Jean em 14/10/2026.
- **Mapa:** [site](mapa/site.md)

## Regras do produto

### DEC-012
**Tudo configurável; função nova entra desligada**
- **Data:** 10/10/2026.
- **Decisão:**
  - cada item liga e desliga por clínica e, quando faz sentido, por médico; os marcados 🔒 ficam sempre ligados;
  - função nova entra **desligada**; função que já existia (itens 3 a 9 e 11) ganhou liga/desliga e entrou **ligada**;
  - cada upgrade só funciona se o plano do cliente o incluir.
- **Por quê:** para quem não liga, nada muda.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** `docs/projeto-1-gestao-inteligente.md` (versão 2); #15, "Regras (decididas)".
- **Mapa:** [planos](mapa/planos.md), [painel](mapa/painel.md)

### DEC-013
**Que plano libera cada lote**
- **Data:** 10/10/2026; Lote 7 em 14/10/2026.
- **Decisão:**
  - Lotes 1, 2, 3a, 3b, 4 e 6 → Gestão Inteligente (plano `Gestao`);
  - Lote 5 (API) → Enterprise, ligado à mão pela equipe;
  - liga/desliga dos itens 3 a 9 e 11: todos os planos, ligado;
  - paciente (itens 14 e 16, 🔒): todos os planos;
  - Lote 7: cadastro de pacientes (210, 🔒) sempre disponível no Gestão; no Essencial só a vitrine.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** #15, "Planos por lote (DECIDIDO)"; `docs/projeto-1-gestao-inteligente.md` (versão 4).
- **Mapa:** [planos](mapa/planos.md)

### DEC-014
**Liga/desliga por clínica e por médico**
- **Data:** 10/10/2026.
- **Decisão:** por clínica, colunas `func_*` no `cadastro` (`SIM` ou vazio). Por médico, a tabela `funcoes_medico`.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** #15, "Decisões de arquitetura".
- **Mapa:** [banco](mapa/banco.md), [planos](mapa/planos.md)

### DEC-015
**O banco só acrescenta; SQL aplicado nunca é editado**
- **Data:** 08/10/2026.
- **Decisão:**
  - mudança no banco só acrescenta (coluna ou tabela com `IF NOT EXISTS`); nada é apagado nem renomeado;
  - SQL aplicado nunca é editado; para corrigir, cria-se outro com o próximo número;
  - sem `BEGIN/COMMIT` (o arquivo inteiro já roda numa transação) e sem `CREATE INDEX CONCURRENTLY`;
  - telefone, CPF e CNPJ só com dígitos.
- **Por quê:** a publicação roda cada arquivo uma vez, em ordem; editar um arquivo aplicado não muda o banco.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** `CLAUDE.md`; #15, "Regras (decididas)".
- **Mapa:** [banco](mapa/banco.md), [sistema](mapa/sistema.md)

### DEC-016
**Código do paciente curto e aleatório**
- **Data:** 10/10/2026.
- **Decisão:** o ID do paciente é um código curto e aleatório (exemplo: `P-7KQ3`), único no sistema.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** #15, "Regras (decididas)"; itens 14 e 16 do Projeto 1.
- **Mapa:** [banco](mapa/banco.md), [jornadas](mapa/jornadas.md)

### DEC-017
**Telefone é contato; como achar o paciente**
- **Data:** 10/10/2026 a 11/10/2026.
- **Decisão:**
  - o telefone é o contato, não o paciente; a chave do telefone é DDD + 8 últimos dígitos (`rx_tel_chave`);
  - achar o paciente = clínica + telefone + nome;
  - o telefone da conversa no WhatsApp é o padrão (#46);
  - o nome salvo manda;
  - "já teve consulta" = só consulta confirmada que já aconteceu.
- **Por quê:** mãe e filho podem usar o mesmo telefone; números com e sem o 9.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** #15, "Decisões de arquitetura"; PR #46.
- **Mapa:** [jornadas](mapa/jornadas.md), [atendimento](mapa/atendimento.md)

### DEC-018
**Regras de construção do workflow 10**
- **Data:** 10/10/2026 a 11/10/2026.
- **Decisão:**
  - as ferramentas da IA ligam e desligam pelo `queryReplacement` calculado em "Ler cadastro", **nunca** por `$fromAI`;
  - o telefone do contato vem do Webhook, nunca da IA;
  - nó novo que roda em toda mensagem (workflows 10 e 13) tem `onError: continueRegularOutput` e `alwaysOutputData`
    (e `executeOnce` quando é consulta ao banco);
  - no nó "Montar", as variáveis nunca são declaradas de novo.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente. Completada pela DEC-122 (o telefone das ferramentas vem do WhatsApp; regras da grade no banco) e pela DEC-123 (aviso à equipe que não saiu, uma retomada por mensagem).
- **Origem:** #15, "Decisões de arquitetura".
- **Mapa:** [atendimento](mapa/atendimento.md)

### DEC-019
**Qual credencial do Chatwoot envia cada mensagem**
- **Data:** 11/10/2026.
- **Decisão:**
  - mensagens dos workflows 11 e 14 saem com a credencial "Assistente RXSync": o workflow 10 as trata como da IA (não
    silencia);
  - mensagens do workflow 28 (pedidas pela API) saem com "Chatwoot - Admin": o workflow 10 as trata como da equipe, e a
    IA pausa quando o paciente responde (E8).
- **Por quê:** a resposta do paciente a uma mensagem da API deve ir para a equipe, não para a IA.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** E8.
- **Origem:** #15 ("Decisões de arquitetura" e comentário de 11/10 com E1–E11).
- **Mapa:** [atendimento](mapa/atendimento.md), [clientes](mapa/clientes.md)

### DEC-020
**Clínica de teste interna dentro da produção**
- **Data:** 10/10/2026; ajustes em 11/10/2026.
- **Decisão:**
  - a clínica `RX-TESTE-INTERNA` (`interna = 'SIM'`) fica no banco de produção;
  - cobrança, teste grátis, avisos de cobrança e resumo a ignoram; go-live e vigia de conexão valem;
  - não recebe a pesquisa automática do workflow 11 (11/10);
  - recebe a oferta da fila (#49) e é a única que pode usar o receptor de teste dos avisos de eventos (D15).
- **Por quê:** testar o atendimento e os upgrades sem risco para os clientes.
- **Descartado:** não registrado. Observação: os Termos prometem "ambiente de produção separado do de testes"
  (Anexo II, item 7); ver #101.
- **Situação:** vigente.
- **Origem:** `sql/005`; PR #16; #15.
- **Mapa:** [clientes](mapa/clientes.md), [banco](mapa/banco.md)

### DEC-021
**Item 27 (Reservio por médico) fora do Projeto 1**
- **Data:** 11/10/2026; confirmada em 14/10/2026.
- **Decisão:**
  - o item 27 sai do Projeto 1 e fica para quando um cliente pedir; o número 27 não é reaproveitado;
  - mesmo assim, as consultas que vêm do Reservio passam a ganhar `paciente_id`, novas e antigas (P1 dos "pequenos");
  - escopo do Projeto 1 versão 3 e um PR só de documentos no Enterprise (P5 dos "pequenos").
- **Por quê:** o antigo cliente Enterprise não usa Reservio.
- **Descartado:** fazer o item 27 agora.
- **Situação:** vigente (a ocupação por profissional do Reservio entrou pela DEC-173). Confirmada pelo Jean em 14/10/2026. O conflito vinha do corpo da #15, desatualizado, que
  ainda diz "27 Reservio por médico ⏸️ em espera (antigo cliente Enterprise)"; o comentário de 11/10 (21:04) e o
  `docs/projeto-1-gestao-inteligente.md` (versões 3 a 5) já diziam que ele saiu.
- **Código antigo:** P1 e P5 (pequenos, 11/10).
- **Origem:** #15 (corpo e comentário de 11/10); `docs/projeto-1-gestao-inteligente.md`, item 27 e histórico;
  confirmação do Jean em 14/10/2026.
- **Mapa:** [atendimento](mapa/atendimento.md) (workflow 12)

## Relacionamento (Lote 6)

### DEC-022
**Workflow 14: avisos de retorno e convites, com limites**
- **Data:** 11/10/2026.
- **Decisão:**
  - workflow novo **14 - Atendimento - Relacionamento** (B1);
  - limite de 30 por dia e 5 por hora por clínica, configurável de 10 a 100 no painel (B2); nas 2 primeiras semanas, no
    máximo 10 por dia, com intervalo aleatório e variação de texto (W1);
  - retorno vencido: 1 aviso por consulta, só se venceu nos últimos 30 dias, com o prazo padrão da clínica quando não há
    tipos; a IA oferece o tipo Retorno (B4);
  - convite para quem sumiu: 90, 180 ou 365 dias (padrão 180), 1 por período, no máximo 2 sem resposta, só para quem já
    consultou (B5);
  - roda a cada 10 minutos, com espera sorteada de 1 a 3 minutos e no máximo 1 aviso por clínica por rodada; enviados e
    erros contam no limite;
  - ordem na rodada: Google → retorno → convite (aprovada pelo Jean em 11/10).
- **Por quê:** mensagens iniciadas pela clínica aumentam o risco de o WhatsApp restringir o número (Evolution/Baileys,
  não oficial).
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** B1, B2, B4, B5, W1.
- **Origem:** #15 (Pacote 3); PRs #52 e #53; comentário de 11/10 na #15.
- **Mapa:** [atendimento](mapa/atendimento.md), [jornadas](mapa/jornadas.md)

### DEC-023
**Botões do Lote 6 desligados, só no Gestão, com aviso**
- **Data:** 11/10/2026.
- **Decisão:** os botões do Lote 6 entram desligados, só para o Gestão, com o aviso: "Mensagens que a clínica inicia
  podem aumentar o risco de o WhatsApp restringir o número; use com moderação" (W2).
- **Por quê:** o mesmo risco de bloqueio da DEC-022.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** B6, W2.
- **Origem:** #15 (Pacote 3).
- **Mapa:** [painel](mapa/painel.md), [planos](mapa/planos.md)

### DEC-024
**SAIR e "não contatar"**
- **Data:** 11/10/2026; desmarcar em 14/10/2026.
- **Decisão:**
  - coluna `pacientes.nao_contatar_em`, frase "responda SAIR" nos avisos e ferramenta `nao_contatar` na IA (aparece
    para todos, grava só no Gestão) (B3);
  - a pesquisa e o convite do Google respeitam o SAIR (D6); o workflow 11 usa a mesma regra de PARAR do #52 (D7);
  - o envio pedido pela API confere o SAIR no pedido e de novo no envio (E7) e vai sem o rodapé "responda SAIR" (D21);
  - marcar ou desmarcar vale para todos os pacientes do mesmo telefone; desmarcar no painel só com a frase exata "O
    paciente pediu para voltar a receber os avisos" (P8 da aba Pacientes);
  - os lembretes das consultas já marcadas continuam.
- **Por quê:** o paciente decide se quer receber mensagens que ele não pediu.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** B3, D6, D7, D21, E7, P8 (Pacientes).
- **Origem:** #15; PRs #52, #53, #56 e #60; `sql/026`.
- **Mapa:** [atendimento](mapa/atendimento.md), [painel](mapa/painel.md), [banco](mapa/banco.md)

### DEC-025
**Pesquisa de satisfação**
- **Data:** 11/10/2026.
- **Decisão:**
  - no máximo 1 pesquisa a cada 30 dias por paciente; o painel mostra o código do paciente e as notas anteriores (B7);
  - paciente sem código: o limite de 30 dias é pelo telefone (D8);
  - o campo "nota para o convite do Google" sai do painel; a coluna `pesquisa_nota_minima` fica e o valor gravado
    continua valendo para separar promotor e neutro (D3).
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** B7, D3, D8.
- **Origem:** #15; PR #53; #89 ("Não virou Issue").
- **Mapa:** [atendimento](mapa/atendimento.md), [painel](mapa/painel.md)

### DEC-026
**Convite para avaliar no Google**
- **Data:** 11/10/2026.
- **Decisão:**
  - o convite vai para **todos**, qualquer que seja a nota (B8); nota baixa continua como antes, e o convite vai na
    mesma resposta, depois das desculpas (B9, D1);
  - texto: "Se quiser, você também pode deixar sua opinião sobre a clínica no Google. Leva 1 minuto: [link]" (D2);
  - quem não respondeu à pesquisa recebe um convite 2 dias depois, pelo workflow 14 (9h–18h em dia útil, com limites,
    SAIR e registro, só com link); nenhuma clínica que já recebia o convite pode deixar de receber por não ter os
    botões do Lote 6 (D4);
  - no máximo 1 convite a cada 365 dias por paciente, contando o da resposta (D5);
  - o convite de 2 dias exige WhatsApp conectado, como os outros avisos (revisor do #53, 11/10).
- **Por quê:** as regras do Google pedem o convite para todos os pacientes, independente da nota.
- **Descartado:** convidar só quem deu nota alta.
- **Situação:** vigente.
- **Código antigo:** B8, B9, D1, D2, D4, D5.
- **Origem:** #15 e comentário de 11/10; PR #53; `docs/projeto-1-gestao-inteligente.md`, item 40.
- **Mapa:** [atendimento](mapa/atendimento.md), [jornadas](mapa/jornadas.md)

### DEC-027
**Mensagens de relacionamento só para quem já conversou**
- **Data:** 14/10/2026.
- **Decisão:** aviso de retorno, convite para voltar e convite do Google só vão a quem já conversou com a clínica pelo
  WhatsApp (`pacientes.conversou_em`). Quem foi cadastrado ou importado e nunca escreveu não recebe. O `sql/026`
  preencheu `conversou_em` dos pacientes que já existiam.
- **Por quê:** não mandar mensagem a quem nunca falou com a clínica pelo WhatsApp.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** P7 (Pacientes), na parte "relacionamento".
- **Origem:** `docs/projeto-1-gestao-inteligente.md` (versão 4); PR #60; `sql/026`.
- **Mapa:** [atendimento](mapa/atendimento.md), [banco](mapa/banco.md)

### DEC-028
**Workflow 14 não envia em feriado**
- **Data:** 11/10/2026.
- **Decisão:** o workflow 14 pula os feriados nacionais e os da cidade de cada clínica, com a mesma regra da agenda
  (`feriado_nome`, respeitando `func_feriados` e os dias marcados como "atendo").
- **Por quê:** 12/10 é feriado nacional, e o 14 mandaria avisos.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Origem:** #15, comentário de 11/10; PR #55.
- **Mapa:** [atendimento](mapa/atendimento.md)

### DEC-029
**API oficial da Meta: decisão adiada**
- **Data:** 11/10/2026.
- **Decisão:** a troca da Evolution API (`WHATSAPP-BAILEYS`, não oficial) pela API oficial da Meta fica só anotada,
  como decisão futura.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente (adiada). Relacionada à #104 (Meta listada como suboperador). Em 26/10/2026, com os custos da P10, o Jean decidiu não migrar agora (DEC-162).
- **Código antigo:** W3.
- **Origem:** #15 (Pacote 3).
- **Mapa:** [README do mapa](mapa/README.md)

### DEC-030
**Campos do Lote 6 entram na API**
- **Data:** 11/10/2026.
- **Decisão:** os campos dos botões do Lote 6 entram na lista fechada de configurações da API (58 campos).
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** D9.
- **Origem:** #15; PR #53.
- **Mapa:** [clientes](mapa/clientes.md)

## API para extensões (Lote 5, plano Enterprise)

### DEC-031
**Núcleo da API: chave, limites, lista fechada**
- **Data:** 11/10/2026.
- **Decisão:**
  - só para clínica Enterprise, com chave criada à mão pela equipe; no máximo 2 chaves ativas;
  - a chave (`rx_` + 64 letras) aparece uma vez só; o banco guarda só o resumo SHA-256;
  - limites de 60 chamadas por minuto e 5.000 por dia; registro de cada uso, apagado em 90 dias (A5);
  - ações numa lista fechada; a leitura do painel passa pelo Porteiro do workflow 24, com o token da própria clínica,
    e a ação mandada ao 24 nunca vem do pedido (A7);
  - segredos e dados de cobrança nunca saem pela API; chave vazada = revogar na hora;
  - documentos legais: a seção 6 da Política já cobre; Termos só quando o contrato Enterprise for assinado (A13).
- **Por quê:** abrir dados para fora sem deixar uma clínica ver a outra.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** A1 a A13. O texto de cada código não está nos repositórios (ver "Códigos antigos"); o PR #50 cita
  A4 a A7, A11 e A12.
- **Origem:** #15 ("A1–A13 ok"); PRs #50 e #51; `sql/019`; `docs/api.md`.
- **Mapa:** [clientes](mapa/clientes.md)

### DEC-032
**Avisos de eventos para o sistema da clínica**
- **Data:** 11/10/2026.
- **Decisão:**
  - 5 eventos: agendou, remarcou, cancelou, encaminhado para a equipe e mensagem da equipe (D10);
  - todas as origens (IA, painel, API, Reservio), com o campo `origem` (D11); também `equipe` e `sistema`;
  - aviso mínimo: tipo, códigos, horários, médico, tipo de consulta e origem; texto só na mensagem da equipe e no motivo
    do encaminhamento (D12);
  - endereço e segredo só pela equipe RXSync, no Adminer; segredo gerado no banco e mostrado uma vez; fora do painel e
    da API (D13);
  - 6 tentativas em cerca de 24 h (1 min, 5 min, 30 min, 2 h, 6 h, 12 h), depois desiste e avisa no Telegram; registro
    apagado em 30 dias; cada aviso com código único (D14);
  - receptor de teste no próprio n8n, só para a RX-TESTE-INTERNA e com limpeza (D15);
  - consulta **apagada** não gera aviso, só a cancelada; a origem é só um rótulo; a garantia é a assinatura;
  - a "mensagem da equipe" vale para os números de `numeros_sem_ia` e para o `whatsapp_alerta`;
  - nenhuma clínica real recebe avisos antes da Política v6 (cumprido: rxsync#16).
- **Por quê:** avisar o sistema da clínica Enterprise sem nunca impedir a gravação de uma consulta (gatilho à prova de
  falha).
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** D10 a D15.
- **Origem:** #15 e comentários de 11/10; PR #54; `sql/021`; `docs/api.md`.
- **Mapa:** [clientes](mapa/clientes.md), [banco](mapa/banco.md)

### DEC-033
**Envio de mensagens pedido pela API**
- **Data:** 11/10/2026.
- **Decisão:**
  - fila: o pedido responde "na fila" com um código; a situação sai pela API e pelos avisos (D16, E6);
  - das 8h às 20h, todos os dias (inclusive feriados), no fuso da clínica (D17, E10);
  - 30 por hora e 200 por dia; 50 por dia nas 2 primeiras semanas; o limite conta no pedido (D18, E2);
  - limites separados dos do Lote 6, mas o intervalo entre mensagens que a clínica inicia vale para o workflow 14 e a
    API somados (D19, E9);
  - para qualquer conversa já existente no WhatsApp da clínica, pelo código ou pelo telefone (D20, E1);
  - só texto, exatamente como a clínica escreveu, até 1.000 caracteres (D22);
  - não enviado em 24 h vira "expirada" (E3); erro não tenta de novo (E4); chave opcional contra pedido repetido (E5);
    conta no uso de mensagens (E11);
  - o texto da mensagem é apagado do banco quando o pedido termina.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente. Atenção: o intervalo mínimo aparece com números diferentes. D19 diz "nunca menos de 1 minuto",
  E9 diz "1 a 3 minutos" e o código do #56 usa 90 a 180 segundos. Ver [banco, "Intervalo entre mensagens da clínica"](mapa/banco.md#pontos-de-atenção)
  e #82.
- **Código antigo:** D16 a D22, E1 a E11 (E8 em DEC-019).
- **Origem:** #15 e comentário de 11/10; PR #56; `sql/022`.
- **Mapa:** [clientes](mapa/clientes.md), [banco](mapa/banco.md)

### DEC-034
**Números da equipe**
- **Data:** 11/10/2026.
- **Decisão:** os números em `numeros_sem_ia` são comparados por DDD + 8 últimos dígitos, sem zeros na frente.
  Mensagens desses números nunca são tratadas como de paciente. O texto do campo no painel avisa que, no Enterprise com
  avisos ligados, elas vão para o sistema da clínica (P4 dos "pequenos").
- **Por quê:** a equipe da clínica não pode ser atendida pela IA como paciente.
- **Descartado:** não registrado.
- **Situação:** vigente. Completada pela DEC-119 (o dono é reconhecido pelo DDD e os 8 finais e conferido no Chatwoot).
- **Código antigo:** P4 (pequenos, 11/10).
- **Origem:** #15; PRs #51, #52 e #57.
- **Mapa:** [atendimento](mapa/atendimento.md), [painel](mapa/painel.md)

## Pacientes (Lote 7)

### DEC-035
**Nome com e sem acento**
- **Data:** 14/10/2026.
- **Decisão:** na aba Pacientes ("já cadastrado" na importação, "duplicado" ao salvar, possíveis duplicados), o nome é
  comparado **sem acento**. Na IA, na agenda do painel e no Reservio, a busca **não muda** (com acento). Se nascer um
  paciente duplicado, ele aparece em "possíveis duplicados" e a clínica junta.
- **Por quê:** não registrado.
- **Descartado:** mudar a busca da IA para sem acento.
- **Situação:** vigente.
- **Código antigo:** P5 (Pacientes).
- **Origem:** PR #60; `sql/026` (cabeçalho).
- **Mapa:** [banco](mapa/banco.md), [jornadas](mapa/jornadas.md)

### DEC-036
**Juntar e editar pacientes**
- **Data:** 14/10/2026.
- **Decisão:** ao editar ou juntar, as consultas **futuras** confirmadas passam a usar o nome e o telefone novos; as
  passadas ficam como estão. O código do paciente que saiu continua levando ao que ficou. Com telefones diferentes, o do
  paciente que saiu deixa de ser reconhecido.
- **Por quê:** não registrado.
- **Descartado:** não registrado.
- **Situação:** vigente.
- **Código antigo:** P4 (Pacientes).
- **Origem:** PR #60; `sql/026` (`rx_paciente_juntar` e `rx_paciente_painel`).
- **Mapa:** [painel](mapa/painel.md), [banco](mapa/banco.md)

### DEC-037
**Excluir paciente a pedido**
- **Data:** 14/10/2026.
- **Decisão:**
  - a exclusão é recusada se houver consulta futura;
  - as consultas passadas ficam na agenda sem nome, telefone, resumo nem comentário;
  - fica um registro só com o código, a data e a origem da exclusão (P3);
  - nada é apagado no Chatwoot nem no WhatsApp da clínica (P6).
- **Por quê:** provar que o pedido do paciente foi atendido sem guardar os dados dele.
- **Descartado:** não registrado.
- **Situação:** vigente. Observação: o registro de exclusões some no fim do contrato (DEC-038; #86).
- **Código antigo:** P3, P6 (Pacientes).
- **Origem:** PR #60; `sql/026` (`rx_paciente_excluir`).
- **Mapa:** [painel](mapa/painel.md), [banco](mapa/banco.md)

### DEC-038
**Fim do teste ou do contrato apaga todos os dados da clínica**
- **Data:** 14/10/2026.
- **Decisão:** 15 dias depois do fim do teste (workflow 25) ou do contrato (workflow 31), `rx_clinica_apagar` apaga
  todos os dados da clínica: agenda, pacientes, médicos, tipos, grades, pré-consulta, fila, documentos, uso,
  integração, feriados, chaves e registros da API, avisos, importações e exclusões. Ficam o cadastro (contrato e aceite)
  e a FAQ, que os workflows apagam à parte.
- **Por quê:** não registrado. A Política (seção 8) promete eliminação depois do prazo de exportação.
- **Descartado:** apagar só a agenda (como era antes).
- **Situação:** vigente, menos as exclusões: desde a DEC-105 (`sql/047`), `pacientes_exclusoes` fica (só o código, a
  data e a origem). A agenda e os pacientes saem pelo "Baixar meus dados" desde a DEC-114; as conversas, pela DEC-131 (#67).
- **Código antigo:** P7 (Pacientes), na parte "fim do contrato".
- **Origem:** `docs/projeto-1-gestao-inteligente.md` (versão 4); PR #60; `sql/026`.
- **Mapa:** [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-039
**A API não avisa "paciente alterado"**
- **Data:** 14/10/2026.
- **Decisão:** juntar e excluir paciente geram os avisos `paciente_juntado` e `paciente_excluido` (só com códigos).
  Nada novo na API e nenhum aviso `paciente_alterado`.
- **Por quê:** não registrado.
- **Descartado:** aviso `paciente_alterado`.
- **Situação:** vigente.
- **Código antigo:** P11 (Pacientes).
- **Origem:** PR #60.
- **Mapa:** [clientes](mapa/clientes.md)

### DEC-040
**Importação de pacientes por planilha**
- **Data:** 14/10/2026.
- **Decisão:**
  - planilha CSV lida no próprio aparelho; só nome, telefone, e-mail, nascimento e observação são enviados;
  - lotes de até 500 linhas, prévia antes de gravar, sem duplicar, desfazer em até 7 dias;
  - paciente importado só recebe mensagens de relacionamento depois de conversar (DEC-027);
  - trazer os clientes direto da API do Reservio fica para depois (a API do Reservio não tem lista de clientes).
- **Por quê:** não registrado.
- **Descartado:** importar direto do Reservio agora.
- **Situação:** vigente.
- **Origem:** `docs/projeto-1-gestao-inteligente.md` (versões 4 e 5); PR #60.
- **Mapa:** [painel](mapa/painel.md)

### DEC-041
**O assistente de gestão só lê pacientes**
- **Data:** 14/10/2026.
- **Decisão:** o assistente de gestão (workflow 13) consulta pacientes com a ferramenta `ver_paciente`, que só pode
  usar `paciente_listar` e `paciente_ver`. O `verificar.mjs` recusa qualquer outra ação de paciente no 13.
- **Por quê:** não registrado.
- **Descartado:** o assistente salvar, juntar ou excluir pacientes.
- **Situação:** vigente.
- **Origem:** PR #62; `scripts/verificar.mjs`.
- **Mapa:** [atendimento](mapa/atendimento.md)

## Auditoria e segurança

### DEC-042
**Mini teste sem CAPTCHA, com limites**
- **Data:** 11/10/2026.
- **Decisão:** sem CAPTCHA. Continuam os limites de 3 testes por WhatsApp, 8 por IP e 300 no total, em 24 horas, com
  aviso no Telegram no máximo 1 vez por dia quando bate o teto.
- **Por quê:** não registrado.
- **Descartado:** CAPTCHA.
- **Situação:** vigente. A #109 foi aberta antes de esta decisão ser encontrada.
- **Código antigo:** P2 (pequenos, 11/10); #7, item 7.
- **Origem:** comentários de 11/10 na #7 e na #15; PR #57; `sql/024`.
- **Mapa:** [site](mapa/site.md)

### DEC-043
**Avisos do painel no Telegram**
- **Data:** 11/10/2026.
- **Decisão:** sai o aviso "👀 Painel aberto"; continua o "✏️ Alteração no painel".
- **Por quê:** não registrado.
- **Descartado:** tirar todos os avisos do painel.
- **Situação:** substituída por DEC-184: os avisos do painel vão à Central › Avisos (assunto Painel), sem Telegram. A #110 foi aberta antes de esta decisão ser encontrada.
- **Código antigo:** P3 (pequenos, 11/10); #7, item 19.
- **Origem:** comentários de 11/10 na #7 e na #15; PR #57.
- **Mapa:** [painel](mapa/painel.md)

### DEC-044
**Domínio próprio do n8n depois do Projeto 1**
- **Data:** 11/10/2026.
- **Decisão:** trocar o endereço do n8n por um domínio próprio, depois do Projeto 1, num pacote separado.
- **Por quê:** não registrado.
- **Descartado:** fazer dentro do Projeto 1.
- **Situação:** substituída por DEC-052 (14/10/2026): não haverá domínio próprio; o n8n fica no sslip.io.
- **Código antigo:** #7, item 22.
- **Origem:** comentários de 11/10 na #7 e na #15.
- **Mapa:** [README do mapa](mapa/README.md)

### DEC-045
**Datas guardadas como texto: não migrar**
- **Data:** 11/10/2026.
- **Decisão:** não migrar as datas guardadas como texto para o tipo data.
- **Por quê:** não registrado (a auditoria marcava "não urgente").
- **Descartado:** a migração.
- **Situação:** vigente. A #86 tratou de outra coisa, datas gravadas em **dois formatos**: a DEC-105 deixou a
  `data_aceite` no formato das outras (`AAAA-MM-DD HH:MM:SS`), ainda como texto.
- **Código antigo:** #7, item 26.
- **Origem:** comentários de 11/10 na #7 e na #15.
- **Mapa:** [banco](mapa/banco.md)

### DEC-046
**Token do Chatwoot guardado no banco**
- **Data:** 10/10/2026.
- **Decisão:** o token do Chatwoot sai de dentro do workflow 23 e fica em `config_segredos` (`chatwoot_token`), inserido
  pelo Jean no Adminer (opção b).
- **Por quê:** o token aparecia nas cópias do n8n e nas execuções.
- **Descartado:** não registrado.
- **Situação:** vigente. O valor antigo ainda está no histórico; trocar o token no Chatwoot (#108).
- **Código antigo:** #7, item 6.
- **Origem:** #7; PR #14.
- **Mapa:** [clientes](mapa/clientes.md)

### DEC-052
**n8n fica no sslip.io**
- **Data:** 14/10/2026.
- **Decisão:**
  - o endereço definitivo do n8n é `https://rxsync-n8n-e38038-187-127-49-110.sslip.io`;
  - `n8n.rxsync.com.br` é de um n8n **antigo** do Jean e é **proibido** em qualquer lugar (workflows, site, documentos,
    segredos e webhooks de fora); a conferência (`verificar.mjs`) recusa workflow que use esse nome.
- **Por quê:** decisão do Jean.
- **Descartado:** domínio próprio para o n8n (DEC-044; PR #113, fechado sem Merge).
- **Riscos aceitos pelo Jean:**
  - o sslip.io é um serviço de terceiro, gratuito e sem contrato: se ele cair, o nome do n8n deixa de funcionar e o
    sistema para (site, painel, avisos, cobrança e publicação);
  - quem controlar o DNS do sslip.io pode apontar o nome para outro servidor, tirar um certificado válido e receber o que
    o site e o GitHub mandam ao n8n (tokens do painel, cadastro, CPF/CNPJ, onboarding e o `DEPLOY_TOKEN`) (#90);
  - LGPD: o sslip.io continua fora da lista de fornecedores (#104, que segue aberta).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean em 14/10/2026; #90; PR #113 (fechado sem Merge).
- **Mapa:** [README do mapa](mapa/README.md), [sistema](mapa/sistema.md)

### DEC-094
**Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel**
- **Data:** 17/10/2026.
- **Decisão:**
  - o link de conexão (`conectar.html?t=<token_conexao>`) passa a ter prazo (`cadastro.conexao_link_ate`, `sql/040`):
    **7 dias** antes do go-live (o link do e-mail do fim do onboarding, workflow 22) e **4 horas** depois de pedido
    para quem já está no ar. No go-live, o prazo que sobrava encolhe para no máximo 4 horas. Quem dá o prazo é um gatilho
    no cadastro: todo token de conexão novo ganha o prazo certo, venha de onde vier;
  - **cada pedido sorteia um token novo** e o link anterior para na hora. Pedem: o painel (Conta › WhatsApp ›
    Reconectar, ação `conexao_pedir` do 24) e a Central (`link_conectar_reenviar`, que antes reenviava o mesmo token);
  - o QR continua saindo **só com o WhatsApp desconectado** (o 23 já conferia) e agora só com o link no prazo
    (`rx_conexao_achar`); o 23 deixa de guardar as execuções que dão certo (passam o QR e o token);
  - "Testar" e "Voltar ao WhatsApp" do painel passam a usar o **token do painel**, como o 12, o 13 e o 32. Até o PR do
    site, o 23 aceitava também o token da conexão nessas duas ações; o `sql/041` (PR 0.3) tirou essa folga, o
    `token_conexao` saiu do `abrir` do 24 e o 23 deixou de guardar também as execuções com erro;
  - o "reenviar o link do painel" (24) ganha os limites de "Esqueci a senha" da Central (DEC-062): **1 por minuto, 3 por
    hora e 10 por dia, por clínica e por IP** (`painel_reenvios`, que se apaga sozinha em 2 dias). Por IP conta todo
    pedido (inclusive de e-mail que não existe); por clínica, só os e-mails que saíram. Passou do limite da clínica, a
    resposta é a mesma de sempre (não revela se o e-mail é de cliente); passou do limite do IP, a página pede para esperar;
  - migração: quem ainda não foi ao ar e já tem link ganha 7 dias a partir da publicação; os links antigos das clínicas
    no ar param (o "Reconectar" do painel pede um novo).
- **Por quê:** o link de conexão valia para sempre. Com o WhatsApp da clínica desconectado, quem tivesse o link (um
  e-mail antigo encaminhado, por exemplo) podia ler o QR com outro celular e passar a receber as mensagens dos
  pacientes. E o "reenviar" não tinha limite. É o PR 0 do plano de login (antes da entrada nova do painel e da Central).
- **Descartado:** tirar o `conectar.html` depois do go-live já agora (fica para quando o "Reconectar" existir dentro do
  painel, na entrada nova); prazo sem trocar o token (um link antigo voltaria a valer a cada pedido); contar no limite da
  clínica os pedidos recusados (alguém de fora conseguiria segurar o e-mail da clínica).
- **Situação:** vigente. Desde o `sql/041` (PR 0.3): sem o IP de quem pediu ("sem-ip"), o "reenviar" fica só com o limite
  da clínica e sai um aviso por dia (Alertas).
  Desde o `sql/042` (DEC-097): depois do go-live, o link de conexão só diz se o WhatsApp está conectado (o código sai
  pelo "Reconectar" dentro do painel), o painel e a Central não pedem mais link de conexão para quem está no ar e o
  "reenviar" manda as instruções para entrar, sem o token.
- **Código antigo:** —
- **Origem:** revisão do plano de login pelo Claude do chat e aprovação do Jean, 17/10/2026 (ajuste 3).
- **Mapa:** [painel](mapa/painel.md), [site](mapa/site.md), [clientes](mapa/clientes.md), [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-097
**Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha**
- **Data:** 18/10/2026.
- **Decisão:**
  - quem entra no painel é uma **pessoa** (`painel_usuarios`, `sql/042`), presa a uma clínica. Por enquanto só o dono,
    com o e-mail do cadastro; convidar outras pessoas fica para depois, sem mudar o banco. O e-mail de entrada fica
    separado do e-mail do cadastro (o da cobrança). O mesmo e-mail em duas clínicas é **recusado, com mensagem** ("fale
    com a RXSync para separar"), sem tela de "escolha a clínica";
  - **entrar = e-mail + senha + código de 6 dígitos no e-mail** (senha de 10 caracteres ou mais, guardada em bcrypt;
    código de 10 minutos, uma vez só, 5 erros). "Criar senha" (primeiro acesso) e "Esqueci a senha" usam o mesmo código.
    Quem atende é o workflow novo **29** (`/webhook/painel-entrada`), que não guarda execuções; o código vai só no
    e-mail, sempre para o e-mail que está no banco;
  - **"Lembrar este aparelho"**: o aparelho guarda uma lembrança que muda a cada uso (no banco, só o resumo SHA-256),
    30 dias sem uso e 90 no máximo; com ela, o aparelho entra sem o código (e sem a senha). **Folga de 24 horas** para
    falha de rede: enquanto a lembrança nova nunca foi usada, a anterior ainda vale, só do mesmo tipo de aparelho, e
    devolve a mesma nova. Fora disso é cópia: o aparelho é desligado e o dono recebe um e-mail;
  - **sessão** sorteada no banco, guardada só como SHA-256, 8 horas no máximo e 2 horas sem uso; vai no cabeçalho
    `x-rxsync-painel`, nunca no endereço. Os workflows 12, 13, 23, 24 e 32 acham a clínica pela `rx_painel_token` (a
    sessão, ou o token do link antigo enquanto ele valer). O token do painel continua existindo por dentro (os workflows
    10, 13 e 26 o leem do banco);
  - **limites**: 5 tentativas erradas do mesmo IP em 15 minutos bloqueiam o IP por 15 minutos; 10 senhas erradas numa
    conta em 1 hora fazem o aparelho lembrado também pedir o código; códigos: 1 por minuto, 3 por hora e 10 por dia por
    pessoa, e 10 por hora por IP. E-mail de aviso a cada entrada com código, senha criada ou trocada e aparelho
    bloqueado;
  - **transição** (são só 2 clínicas com painel, e o Jean avisa as duas pessoalmente): o link antigo (`?t=`) continua
    abrindo, com a faixa **"Crie sua senha"**; ao criar a senha, o token do painel muda e o link daquela clínica para
    na hora (o Telegram, em Painel, avisa "criou a senha"). Sem e-mail em massa, sem lembretes e sem corte por data. O
    fim do `?t=` vem num PR pequeno quando o Jean disser que as duas criaram a senha;
  - **Termos v5 aceitos na criação da senha** ("li e aceito", gravado em `aceites_documentos` com IP e navegador, contexto
    `painel_senha`), em vez de esperar os 30 dias da DEC-047. Até o site publicar a v5, o aceite do Asaas da clínica
    (32) aceita a v4 e a v5;
  - **clínica nova**: os e-mails do ambiente de teste e do go-live (23), o "reenviar" do painel (24) e os da Central (04)
    mandam "Entrar no painel" **sem token**; o primeiro acesso é "Criar senha", com o código no e-mail do cadastro e o
    aceite dos Termos v5. Nenhum e-mail novo leva `autoedicao.html?t=` (o `verificar.mjs` confere nos workflows e nas
    funções do banco). Na Central, "link novo do painel" passa a **encerrar os acessos** (token novo, e as sessões e os
    aparelhos lembrados saem);
  - **WhatsApp**: o link `conectar.html` só mostra o código **antes do go-live**; depois, só diz se o WhatsApp está
    conectado. O **"Reconectar" fica dentro do painel** e mostra o código na própria tela, só com a sessão (pelo link
    antigo, o painel pede para criar a senha antes). Para quem está no ar, nem o painel nem a Central pedem link de
    conexão;
  - **trava de preço da prospecção** (DEC-096): a taxa de implantação oficial (R$ 999, no plano mensal; zero no anual)
    entra na lista de preços oficiais (`rx_prosp_precos_oficiais`).
- **Por quê:** o link com o token era a única porta do painel e valia para sempre: um e-mail encaminhado ou um link
  salvo num computador emprestado davam acesso a tudo (agenda, pacientes, assinatura). A conexão do WhatsApp pelo link,
  depois do go-live, era o mesmo risco (DEC-094).
- **Descartado:** e-mail em massa, lembretes de 30 e 45 dias e corte no dia 60 (são só 2 clínicas, avisadas
  pessoalmente); a tela "escolha a clínica" para o e-mail repetido; senha sem código no aparelho novo; passkey no painel
  (fica para depois; o Face ID é da Central, DEC-095); manter o `conectar.html` depois do go-live.
- **Situação:** vigente. Desde a DEC-156 (entrega 3, 26/10/2026), a entrada é a do painel novo (`/painel/`); o `autoedicao.html` só leva para lá, com o mesmo `?t=`. Completa a DEC-094 (o código só antes do go-live) e muda os links da DEC-065 (sem token). (Atualizado no pente fino da camada 7: o link antigo, com o `?t=`, acabou no `sql/100`, DEC-212, e a página `autoedicao.html` saiu no `sql/101`, DEC-213.)
- **Código antigo:** —
- **Origem:** plano de login revisado pelo Claude do chat e aprovado pelo Jean, 17/10/2026 (Tarefa 2; respostas 2, 7, 8
  e 9), e o Lote B simplificado pelo Jean, 18/10/2026.
- **Mapa:** [painel](mapa/painel.md), [clientes](mapa/clientes.md), [site](mapa/site.md), [central](mapa/central.md), [banco](mapa/banco.md), [marketing](mapa/marketing.md)

### DEC-100
**Reservio só sincroniza clínica ativa**
- **Data:** 18/10/2026.
- **Decisão:** o workflow 12 só lê e grava consultas no Reservio (o relógio de 2 minutos e o "Sincronizar agora" do
  painel) para clínica com `ativo = 'SIM'`. Clínica suspensa, com teste encerrado, com contrato cancelado ou ainda antes
  do go-live não sincroniza. Conectar e configurar (token, serviço, profissional e horários) continuam valendo antes do
  go-live, porque não trazem consulta nem paciente.
- **Por quê:** não continuar coletando dados de pacientes de uma clínica sem contrato vigente ou suspensa (LGPD), nem
  gastar chamadas ao Reservio sem motivo.
- **Descartado:** opção b, sincronizar também durante a suspensão para a agenda estar certa quando a clínica pagar.
- **Situação:** vigente.
- **Código antigo:** #68.
- **Origem:** decisão do Jean de 18/10/2026 (opção a da #68).
- **Mapa:** [atendimento](mapa/atendimento.md)

### DEC-101
**Sem checagem pública de e-mail na contratação**
- **Data:** 18/10/2026.
- **Decisão:** sai a checagem do e-mail ao sair do campo na contratação (`checar_email` do workflow 20 e o aviso do
  `contratar.html`). O e-mail repetido é tratado no próprio cadastro: o 20 acha a linha pelo e-mail e não deixa
  sobrescrever quem já avançou. Pedido ao `/cadastro` com `acao` é recusado.
- **Por quê:** a checagem respondia a qualquer um se um e-mail era (ou foi) cliente da RXSync, o que facilita golpes
  direcionados.
- **Descartado:** opção b, manter com limite por IP e resposta genérica; opção c, mandar o aviso por e-mail ao dono do
  endereço.
- **Situação:** vigente.
- **Código antigo:** #70.
- **Origem:** decisão do Jean de 18/10/2026 (opção a da #70).
- **Mapa:** [clientes](mapa/clientes.md), [site](mapa/site.md)

## Documentos legais, preços e projetos

### DEC-047
**Como mudar a Política e os Termos**
- **Data:** 11/10/2026.
- **Decisão:**
  - documento legal novo = versão nova, com a data de vigência no topo e uma linha no histórico de versões; o PR
    mostra o antes e o depois;
  - os pequenos do site entram junto do PR legal (L1);
  - Termos novos valem na hora para novas contratações e 30 dias depois do Merge para quem já é cliente (cláusula
    20.2), com o texto do e-mail aos clientes no PR (L2);
  - o Anexo II dos Termos sem o Google, com o Telegram e com o envio ao sistema indicado pela clínica Enterprise (L3);
  - a Política é atualizada a cada função nova que trata dados de paciente (v3 a v7; v5 é a B10);
  - API (A13): a seção 6 da Política já cobre; Termos do Enterprise só quando o contrato for assinado.
- **Por quê:** a cláusula 20.2 dos Termos exige aviso de 30 dias.
- **Descartado:** não registrado.
- **Situação:** vigente. O aceite da versão nova por quem já é cliente segue a DEC-107 (#74).
- **Código antigo:** L1, L2, L3, A13, B10.
- **Origem:** #15 ("Regras (decididas)" e comentário de 11/10); `CLAUDE.md` do `rxsync`.
- **Mapa:** [site](mapa/site.md), [jornadas](mapa/jornadas.md)

### DEC-113
**Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite**
- **Data:** 20/10/2026.
- **Decisão:**
  - **Termos 2026-10-v6** (`termos/2026-10-v6.html`, PR do site): a Cláusula 10.3(iii) deixa de proibir o uso do aparelho
    em paralelo: a equipe pode responder pelo mesmo número, e a assistente pausa naquela conversa pelo tempo do painel
    (`pausa_humano_horas`, padrão 2 horas); o Anexo IV troca "número de WhatsApp dedicado" por "o número que a Plataforma
    vai atender (pode ser o mesmo que a equipe usa)"; a importação de pacientes por planilha sai de "em implantação"
    (Anexo I, item 3; a partir do Sistema de Gestão continua em implantação); o item 7 do Anexo II passa a descrever os
    dois fatores como são hoje (no primeiro acesso de cada aparelho, que pode ser lembrado por tempo limitado; DEC-109);
  - **Política 2026-10-v15:** o Google Analytics depende do aceite no aviso de cookies (base: consentimento) e o chat
    só carrega no toque (DEC-112); a seção 9 deixa de citar Tailwind e Lucide (#148); a sede continua "Florianópolis/SC"
    (DEC-111);
  - **vigência:** a v6 vale no Merge para as novas contratações; para quem já é cliente, em **20/11/2026**, 30 dias
    depois do e-mail (cláusula 20.2), ou antes, no aceite pelo painel;
  - **aceite no painel (DEC-107, item 3), `sql/050`:** a versão vigente fica numa função só (`rx_termos_vigente`). O
    painel pergunta ao abrir (`termos_estado`, workflow 29) e, se a clínica ainda não aceitou, mostra "Termos
    atualizados" com o link, o que mudou e o "Li e aceito" (`termos_aceitar`, contexto `painel_nova_versao`, com IP e
    navegador). Até a vigência dá para deixar para depois. A partir da vigência, quem ainda não aceitou e usa o painel
    tem o aceite tácito da cláusula 20.4 gravado uma vez (contexto `uso_apos_vigencia`). Conta como aceita uma linha em
    `aceites_documentos` ou o cadastro feito já na v6 (`cadastro.versao_termos`);
  - a criação da senha e a conexão do Asaas da clínica (workflow 32) aceitam a v6 e a v5 enquanto o site troca de
    versão, e gravam a versão que a pessoa viu;
  - **e-mail aos clientes:** o texto vai no PR do site; o Jean manda no dia do Merge.
- **Por quê:** decisões do Jean de 20/10/2026 sobre a auditoria da página inicial (a equipe responde pelo mesmo
  número; GA e chat só com aceite) e os ajustes que a auditoria e a #101 apontaram nos Termos.
- **Descartado:** obrigar o aceite antes da vigência (a cláusula 20.2 dá 30 dias); guardar a versão vigente numa coluna
  do cadastro (DEC-107).
- **Situação:** vigente. Completa a DEC-107.
- **Código antigo:** —
- **Origem:** decisões do Jean de 20/10/2026.
- **Mapa:** [painel](mapa/painel.md), [clientes](mapa/clientes.md), [jornadas](mapa/jornadas.md), [site](mapa/site.md), [banco](mapa/banco.md)

### DEC-048
**Quem decide o preço é o servidor**
- **Data:** 10/10/2026.
- **Decisão:** na contratação, quem decide o valor é o servidor (workflow 20). O navegador nunca manda preço. Mudou um
  preço, muda em todos os lugares onde ele aparece.
- **Por quê:** a auditoria achou status e valores aceitos do navegador (#7, itens 1 e 2).
- **Descartado:** preço vindo da página.
- **Situação:** vigente. O README diz "dois lugares"; a #79 achou quatro.
- **Origem:** `README.md`; PR #9.
- **Mapa:** [planos](mapa/planos.md), [financeiro](mapa/financeiro.md)

### DEC-049
**Projeto 1: código fechado, testes pendentes**
- **Data:** 11/10/2026.
- **Decisão:** o código do Projeto 1 está fechado sem o teste final. Ficam pendentes as Partes A e B do roteiro e, antes
  delas, conectar um WhatsApp à clínica de teste.
- **Por quê:** não registrado.
- **Descartado:** esperar os testes para fechar.
- **Situação:** vigente.
- **Origem:** #15, comentário "Projeto 1: código fechado".
- **Mapa:** —

### DEC-050
**Datalog da demonstração: temporário e separado**
- **Data:** 12/10/2026.
- **Decisão:**
  - o registro de uso da demonstração do antigo cliente Enterprise fica em tabelas e funções com o prefixo `demo_` (`sql/025`) e num
    workflow separado (42), sem tocar em nenhum outro;
  - a chave de leitura é sorteada no banco; os webhooks só aceitam a origem `https://rxsync.com.br` (um filtro de robôs
    simples: a origem não prova nada, W-07; a proteção são os limites no banco, `sql/059`);
  - tudo pode ser removido de uma vez (passo a passo no PR #59).
- **Por quê:** a demonstração é temporária e de outro projeto.
- **Descartado:** não registrado.
- **Situação:** vigente. Aviso a quem usa e prazo de guarda: #99.
- **Origem:** PR #59; `sql/025`.
- **Mapa:** [site](mapa/site.md), [banco](mapa/banco.md)

### DEC-051
**Prazos de guarda que o sistema aplica**
- **Data:** 11/10/2026 a 14/10/2026.
- **Decisão:**
  - respostas da pré-consulta: 90 dias depois da consulta;
  - registro de uso da API: 90 dias (A5);
  - registro das mensagens de relacionamento: 400 dias;
  - fila de avisos de eventos: 30 dias; avisos do receptor de teste: 7 dias (D14, D15);
  - pedidos de envio da API: texto apagado quando o pedido termina; o registro, em 90 dias;
  - mini teste: 90 dias (apagado pelo workflow 40 a cada teste novo);
  - dados da clínica: 15 dias depois do fim do teste ou do contrato (DEC-038).
- **Por quê:** a Política (seção 8) promete esses prazos.
- **Descartado:** não registrado.
- **Situação:** vigente. Sem prazo hoje: as execuções do n8n (#98) e o datalog da demo (#99).
- **Código antigo:** A5, D14.
- **Origem:** `README.md` (workflow 03); Política v7, seção 8; PRs #49, #50, #52, #54 e #56.
- **Mapa:** [sistema](mapa/sistema.md), [banco](mapa/banco.md)

### DEC-111
**Página inicial só com promessas que têm prova (auditoria de 20/10/2026)**
- **Data:** 20/10/2026.
- **Decisão:**
  - **convite do Google:** a página diz que o convite vai para todos, qualquer que seja a nota (DEC-026), e não "para
    quem dá nota alta";
  - **ajustes:** a página segue os Termos (Anexo I, item 1): uma rodada de ajustes com a equipe no 1º mês; depois, a
    clínica ajusta pelo painel. Os Termos não mudam nisso; sai o "ajustes sem limite";
  - **WhatsApp:** a página não diz nem dá a entender que a conexão é a oficial e não oferece migração para a API oficial
    (adiada, DEC-029); o risco de bloqueio é explicado como nos Termos (10.2 e Anexo III, item 7: a reconexão do número
    reserva **começa** em até 1 dia útil depois do acesso ao aparelho);
  - **segurança:** nada é afirmado como fato sem prova. O que o `docs/lgpd/promessas.md` marca "a conferir" ou "em
    parte" (hospedagem no Brasil, banco sem exposição, dois fatores, cópias cifradas, provedor de IA sem treino,
    cláusulas-padrão da ANPD nos contratos) sai da página ou fica dito como está nos Termos e na Política, até a prova
    (#100, #101, #105);
  - **números:** sai o "7x" (HBR 2011, contexto distante e original não lido); ficam o "8 em cada 10 consumidores
    brasileiros" (Meta e BCG) e o "25% menos faltas" (BMJ Open 2016, lembretes por mensagem de texto, faltas de 21% para
    15%), com o texto fiel às fontes;
  - **rodapé:** razão social, CNPJ, e-mail e a cidade da sede como está hoje no site e na Política ("Florianópolis/SC"),
    sem rua nem número (decisão do Jean). O Decreto 7.962/2013 (art. 2º) pede endereço físico; o cadastro público do CNPJ
    diz Canoinhas/SC e não mostra a rua (MEI). Fica anotado no mapa do site como risco aceito;
  - **público:** a página inicial fica só na saúde; os salões que a prospecção aborda vão para a #149;
  - **origem da prospecção:** o código `?ref=PX-…` não se perde quando o lead volta do `contratar.html` para a página
    inicial ("Voltar aos planos") e segue de novo para o `contratar.html` (guardado só na aba, `sessionStorage`, sem dado
    pessoal);
  - **anual:** "12 meses pelo preço de 10" no `contratar.html` (a frase estava invertida; Termos 4.3);
  - **acessibilidade e desempenho:** "Pular para o conteúdo" visível no foco, botão verde com contraste de pelo menos
    4,5:1, ícone da aba leve e o chat carregado só quando a pessoa pede (DEC-112).
- **Por quê:** a auditoria da página inicial (20/10/2026) achou frases que contradiziam as decisões e os Termos e
  garantias que o registro interno ainda não comprova; pelo Código de Defesa do Consumidor (art. 30), a oferta publicada
  obriga.
- **Descartado:** mudar os Termos para "ajustes sem limite"; página própria para salões agora (#149); a avaliação de
  risco do CFM como serviço (#150); reescrever os cartões dos planos neste lote (#78 continua aberta).
- **Situação:** vigente. Os Termos (v6) e a Política (v15) mudaram no PR seguinte, com o celular da clínica, o número
  dedicado e o Google Analytics com aceite (DEC-113). A cidade da sede continua "Florianópolis/SC" em todos eles.
- **Código antigo:** —
- **Origem:** auditoria da página inicial de 20/10/2026 e decisões do Jean do mesmo dia.
- **Mapa:** [site](mapa/site.md)

### DEC-112
**Google Analytics e chat do site só depois do aceite**
- **Data:** 20/10/2026.
- **Decisão:**
  - as páginas públicas que carregam o Google Analytics ou o chat da RXSync (`index.html`, `contratar.html`,
    `onboarding.html` e `conectar.html`) mostram um aviso de cookies com **Aceitar** e **Só os necessários**;
  - o Google Analytics só carrega depois de "Aceitar"; sem escolha ou com "Só os necessários", nenhum script do Google
    roda e nenhum cookie `_ga` é gravado;
  - o chat (Chatwoot) não carrega sozinho: aparece um botão leve, e o widget só carrega quando a pessoa toca nele (o
    toque é o pedido do chat) ou quando abre o link de suporte (`?suporte=1`);
  - a escolha fica no aparelho (`localStorage`, `rx_cookies`), e o rodapé tem "Preferências de cookies" para mudar;
  - a Política de Privacidade (seção 9) passa a dizer isso na versão seguinte, no PR dos Termos.
- **Por quê:** a auditoria (achado L-07) viu cookies do Google Analytics e do chat gravados ao abrir a página, sem aviso;
  ponto jurídico 12. Decisão do Jean: Google Analytics e chat só depois do aceite.
- **Descartado:** manter o Google Analytics por legítimo interesse sem aviso; carregar o chat ao abrir a página.
- **Situação:** vigente. Até a versão nova da Política, ela diz "legítimo interesse" para a medição; o site passa a pedir
  o aceite, que protege mais do que a Política promete.
- **Código antigo:** —
- **Origem:** decisão do Jean de 20/10/2026 sobre a auditoria da página inicial.
- **Mapa:** [site](mapa/site.md)

## Central RXSync

### DEC-053
**Central RXSync: o que é, o que fica fora, fases e prazos**
- **Data:** 14/10/2026.
- **Decisão:**
  - painel do administrador em `rxsync.com.br/central/`, nome "Central RXSync", mesmo visual do painel do cliente, feito
    para iPad (em pé e deitado) e celular, sem nenhum script de terceiros;
  - por dentro: workflow 04 (Central) e 05 (coleta), `sql/027_central.sql`, gravações nos workflows 01, 02 e 41 e limpeza
    no 03; cada ação do 04 chama uma função fixa do banco (`rx_central*`), nunca SQL montado com o pedido;
  - entregue em 3 PRs: Política v9 (rxsync#40), toda a parte de trás das fases 1, 2 e 3 num PR só (rxsync-sistema) e a
    página inteira com a correção da #93 (rxsync);
  - telas da fase 1 começam ligadas; telas da fase 2, todas as edições (fase 3) e a de agregados de pacientes começam
    **desligadas** (`central_config`); o Jean liga cada uma depois de testar;
  - prazos: registro de acessos e edições 12 meses; avisos e falhas 90 dias; pedidos de demonstração 180 dias (Política
    v9, seção 8); indicadores diários 25 meses; sessão 8 horas ou 30 minutos sem uso;
  - fica fora: conversas, nomes e telefones de pacientes; conteúdo das execuções do n8n; credenciais e segredos; SQL
    livre; apagar clínica; ligar ou desligar workflow; modo suporte (ver dado de paciente); mudar plano Enterprise e
    `cancelar_em` (só com aprovação do Jean à parte);
  - reenviar onboarding = voltar a clínica em "Aguardando dados" ao estado que o 20 ou o 30 deixam ("Em teste" ou
    "Pago", sem token), para o 21 mandar o link novo.
- **Por quê:** acompanhar e, aos poucos, editar a RXSync num lugar só, pelo iPad, sem abrir o n8n ou o Adminer.
- **Descartado:** domínio próprio antes da Central (DEC-052); um PR por fase (troca do Jean em 14/10/2026: no máximo 3
  PRs); gravar o pedido de demonstração antes da Política v9.
- **Situação:** vigente. Em 15/10/2026, a DEC-064 liberou pela Central a troca de plano (inclusive Enterprise) e o
  `cancelar_em` (decisão A do Jean); apagar clínica e ver dado de paciente continuam fora. Em 17/10/2026, a DEC-095 acrescentou a entrada pelo Face ID; a sessão de 8 horas e 30 minutos sem uso continua (a entrada nova é sem digitar). Em 15/10/2026, a DEC-071 e a DEC-078 acrescentaram a seção Marketing (prospecção): a Central mostra as conversas dos leads (não de pacientes) e, só para o QR e a situação dos números `prospec-`, o 04 chama na hora o workflow 54, que fala com a Evolution.
- **Código antigo:** —
- **Origem:** plano da Central aprovado pelo Jean em 14/10/2026 (segunda pesquisa e ajustes).
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md), [site](mapa/site.md)

### DEC-054
**Entrada na Central: senha + código do app Senhas, primeiro acesso pelo Telegram**
- **Data:** 14/10/2026.
- **Decisão:**
  - senha (bcrypt pelo `crypt` do pgcrypto, mínimo 12 caracteres) + código de 6 dígitos do app Senhas (TOTP); 10 códigos
    de recuperação mostrados uma vez só; passkey só no futuro;
  - o código é conferido pelo **nó TOTP do workflow 04**, com o segredo na **credencial "TOTP Central" do n8n**. O segredo
    nunca entra no banco da RXSync nem no repositório: fica cifrado pelo n8n, com a chave do próprio n8n;
  - o banco guarda o último intervalo de 30 s aceito (o mesmo código não vale duas vezes) e um desafio entre a senha e o
    código (prova que a senha foi conferida antes);
  - primeiro acesso: código de 8 dígitos pelo Telegram (10 minutos, uso único), senha nova, chave do autenticador
    sorteada no próprio iPad (colada pelo Jean no app Senhas e na credencial do n8n), confirmação com o código; depois
    disso ele se desliga e só volta por um SQL novo num PR (`SELECT rx_central_reiniciar();`, sem senha nem código no
    arquivo);
  - sessão sorteada no banco (`gen_random_bytes`), guardada só como SHA-256, mandada num cabeçalho (nunca no endereço);
    na página, só na memória e no `sessionStorage` da aba.
- **Por quê:** os Termos (Anexo II, item 7) prometem dois fatores e registro de acesso nos acessos administrativos.
  Conferir o código no banco exigiria passar ao banco uma chave guardada fora dele; no n8n 2.0 o acesso a variáveis do
  servidor vem bloqueado e liberar abriria todas as variáveis a todos os workflows. A credencial do n8n resolve sem isso
  e não repete a #94.
- **Descartado:** conferir o código no banco com pgcrypto e a chave numa variável do servidor; código pelo Telegram em
  toda entrada; sessão no `localStorage`.
- **Situação:** substituída por DEC-062 (15/10/2026). A entrada da DEC-054 nunca foi usada: o workflow 04 ficou
  desligado, sem senha nem sessão criada.
- **Código antigo:** —
- **Origem:** plano da Central (seção 4); segunda pesquisa, 14/10/2026.
- **Mapa:** [central](mapa/central.md)

### DEC-055
**Avisos na Central sem o texto**
- **Data:** 14/10/2026.
- **Decisão:** o 02 grava na Central só a categoria, o tipo (reconhecido pelo começo do aviso, numa lista fixa) e a
  clínica (`CLI-...`). O texto do aviso fica só no Telegram. A gravação vem **depois** do Telegram, com "continuar se
  falhar": se o banco falhar, o aviso já saiu.
- **Por quê:** avisos do 10 e do 12 levam nome e telefone de paciente (o 12 já na primeira linha) e o 41 leva o corpo do
  e-mail. Na Central, "houve falha no aviso de urgência da clínica X" basta.
- **Descartado:** guardar o texto ou a primeira linha; mudar os 52 nós "Notificar" para mandarem o tipo.
- **Situação:** substituída por DEC-179 (31/10/2026).
- **Código antigo:** —
- **Origem:** plano da Central (decisão 5); segunda pesquisa, 14/10/2026.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md)

### DEC-056
**Falhas na Central sem a mensagem de erro; o 01 aceita falha no gatilho**
- **Data:** 14/10/2026.
- **Decisão:**
  - o 01 grava na Central só o workflow, o último nó e o número da execução, depois do Telegram e com "continuar se
    falhar";
  - os textos dos dois bots do 01 passam a aceitar falha no gatilho do workflow (o n8n não manda os dados da execução
    nesse caso; antes, os dois bots quebravam e o aviso sumia).
- **Por quê:** a mensagem de erro pode trazer dado (por exemplo, de paciente). O defeito no gatilho apareceu no
  simulador (cenário `01_falha_no_gatilho`, reproduzido também no 01 da `main`).
- **Descartado:** guardar a mensagem de erro.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** segunda pesquisa da Central, 14/10/2026; #84.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md)

### DEC-057
**Agregados de pacientes desligados até a análise jurídica**
- **Data:** 14/10/2026.
- **Decisão:** a tela de agregados de pacientes (contagens e médias por clínica: pacientes, consultas pela IA e pela
  equipe, lista de espera, documentos, pré-consulta, nota média da pesquisa, mensagens de relacionamento) e o número de
  pacientes na ficha da clínica ficam prontos e **desligados** (`tela_agregados_pacientes = NAO`). Essa chave não muda
  pela Central: só por SQL num PR, depois da análise jurídica do Jean. Sem modo suporte.
- **Por quê:** dado agregado de paciente para a gestão da RXSync pode ser tratamento de dado da clínica (controladora)
  para finalidade própria. Pista: dado anonimizado, LGPD art. 12 (A CONFIRMAR).
- **Descartado:** ligar já; poder ligar pela Central.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano da Central (decisões 7 e 8), 14/10/2026.
- **Mapa:** [central](mapa/central.md)

### DEC-058
**Bloqueio por tentativas erradas na Central**
- **Data:** 14/10/2026.
- **Decisão:** 5 tentativas erradas (e-mail, senha, código de entrada ou código de troca de senha; texto ajustado pela
  DEC-062, que tirou os códigos de recuperação e o de primeiro acesso) do mesmo IP em 15 minutos bloqueiam esse IP
  por 15 minutos; 20 erradas no total em 1 hora bloqueiam todo mundo por 15 minutos. Um aviso no Telegram por bloqueio.
- **Por quê:** o plano pedia 5 tentativas e 15 minutos com aviso. Contar por IP evita que alguém de fora trave o Jean; o
  limite geral segura tentativas espalhadas por muitos IPs.
- **Descartado:** bloqueio só geral (qualquer um travaria o Jean); um aviso por tentativa (enche o Telegram).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano da Central (seção 4); segunda pesquisa, 14/10/2026.
- **Mapa:** [central](mapa/central.md)

### DEC-059
**Aviso de toda entrada na Central no Telegram**
- **Data:** 14/10/2026.
- **Decisão:** toda entrada na Central avisa no Telegram (hora, aparelho e IP), direto pelo 04. Também avisam: bloqueio,
  "Sair de todos os aparelhos", chave ligada ou desligada e cada edição.
- **Por quê:** o nome do n8n fica no sslip.io (DEC-052): se alguém desviar esse DNS, pode capturar uma entrada. O aviso
  mostra na hora uma entrada que não foi do Jean.
- **Descartado:** —
- **Situação:** substituída por DEC-184: o aviso de toda entrada continua, na Central › Avisos (assunto Entradas), sem Telegram.
- **Código antigo:** D15 do plano da Central.
- **Origem:** aprovação do Jean em 14/10/2026.
- **Mapa:** [central](mapa/central.md)

### DEC-060
**Coleta da Central sem credencial nova (GitHub pela Action, WhatsApp pelo 05)**
- **Data:** 14/10/2026.
- **Decisão:**
  - os dados do GitHub (últimas execuções das Actions, Issues abertas por prioridade e PRs abertos) vêm da Action
    `central.yml`, com o `GITHUB_TOKEN` da própria Action (só leitura) e o `DEPLOY_TOKEN` que já existe; nenhum token novo;
  - as execuções com erro do n8n vêm da `central_falhas` (gravada pelo 01): sem a chave da API do n8n;
  - o estado do WhatsApp vem do 05, que pergunta à Evolution (só leitura) a cada 10 minutos; o 23 não muda.
- **Por quê:** menos credenciais para criar e guardar, e nenhum workflow de atendimento mexido.
- **Descartado:** token do GitHub criado pelo Jean; chave da API do n8n dentro do n8n; o 23 gravar o estado.
- **Situação:** vigente. O `DEPLOY_TOKEN` passa a ser usado em mais um lugar (#95).
- **Código antigo:** —
- **Origem:** segunda pesquisa da Central, 14/10/2026.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md)

### DEC-061
**Pedido de demonstração: Telegram sem dados; o 41 não guarda execuções que dão certo**
- **Data:** 14/10/2026.
- **Decisão:**
  - o aviso do pedido de demonstração no Telegram passa a ser só "📋 Novo pedido de demonstração, veja na Central ›
    Funil", sem nome, clínica, e-mail, WhatsApp nem link `wa.me`; os dados ficam só em `pedidos_demonstracao` (180 dias);
  - se a gravação falhar (banco fora ou mais de 30 pedidos na hora), sai um segundo aviso, também sem dados: "o pedido
    de demonstração anterior não foi guardado";
  - o workflow 41 deixa de guardar as execuções que dão certo (`saveDataSuccessExecution: none`, como o 24);
  - os pedidos antigos que já estão no chat de Vendas do Telegram são apagados à mão pelo Jean, uma vez.
- **Por quê:** a Política v9 (já no ar) promete apagar o pedido em 180 dias; no Telegram e nas execuções do n8n não há
  como apagar no prazo (#98).
- **Descartado:** manter os dados no Telegram; gravar antes do Telegram (a gravação nunca pode atrasar o aviso).
- **Situação:** vigente (completada pela DEC-129: o 02 também não guarda as execuções que dão certo).
- **Código antigo:** —
- **Origem:** pedido do Jean em 14/10/2026, antes do Merge do PR #115.
- **Mapa:** [site](mapa/site.md), [central](mapa/central.md)

### DEC-062
**Entrada na Central simplificada: e-mail + senha + código no Telegram particular**
- **Data:** 15/10/2026.
- **Decisão:**
  - entrada: **e-mail + senha + código de 6 dígitos no Telegram**. O e-mail é só o nome de usuário: aceita apenas o
    jean@rxsync.com.br, guardado e comparado no banco (`central_acesso.usuario`, muda só por SQL num PR); o e-mail da
    página nunca decide para onde algo vai;
  - o código é sorteado no banco (`gen_random_bytes`), guardado só como bcrypt e mandado pelo **workflow 04 direto** no
    chat particular do Jean com o bot (o mesmo chat e a mesma credencial "Telegram account" do aviso de entrada,
    DEC-059; chat fixo no nó), **nunca em grupo e nunca pelo 02** (que guarda execuções). O 04 continua sem guardar
    execuções. O código nunca volta para a página;
  - o código vale **10 minutos**, uma vez só, aceita **5 erros** (no 5º ele se perde) e só funciona junto com o desafio
    que fica na aba que pediu; para entrar, ele só sai depois do e-mail e da senha certos. Código errado conta para o
    bloqueio da DEC-058;
  - **primeira senha e "Esqueci a senha"**: o mesmo código no Telegram + senha nova (bcrypt, mínimo 12 caracteres). Ao
    salvar, avisa no Telegram, encerra **todas** as sessões e já entra. **Nesse caminho o Telegram vira um fator só**:
    quem tem o Telegram do Jean troca a senha. Por isso valem os limites: 1 pedido por minuto, 3 por hora e 10 por dia;
    suspenso por 24 horas depois de 3 códigos perdidos (5 erros cada) em 24 horas. "Esqueci a senha" com outro e-mail
    responde igual ao e-mail certo e conta como tentativa errada;
  - **ligar ou desligar uma chave**: só digitar "CONFIRMAR" (como nas edições), sem código, com aviso no Telegram. A
    chave `tela_agregados_pacientes` (e qualquer chave "só por SQL") continua **recusada** pela Central (DEC-057);
  - saem: nó TOTP do 04, credencial "TOTP Central", chave sorteada na página, link `otpauth`, os 10 códigos de
    recuperação, o código de 8 dígitos do primeiro acesso e os textos sobre o app Senhas (`sql/028`: saem as tabelas
    `central_primeiro_codigo` e `central_recuperacao`, vazias);
  - ficam como estavam: sessão sorteada no banco, guardada só como SHA-256, mandada em cabeçalho e, na página, só na
    memória e no `sessionStorage`; bloqueio (DEC-058); aviso de toda entrada (DEC-059); desbloqueio de emergência só por
    SQL num PR (`rx_central_reiniciar`);
  - **exceção à DEC-003**: o PR do n8n não aceita o jeito antigo junto com o novo. O jeito antigo sai de vez porque o
    04 nunca foi usado (desligado, sem senha nem sessão); o 04 só é ligado depois do PR da página;
  - os Termos não mudam: senha + código no Telegram são os dois fatores do Anexo II, item 7. A Política também não muda.
- **Por quê:** a entrada da DEC-054 (app Senhas, credencial no n8n, chave colada à mão, códigos de recuperação) era
  complicada demais para o Jean, que trabalha só pelo iPad. O "código pelo Telegram em toda entrada", descartado na
  DEC-054, passa a ser aceito porque o Jean não tem caixa de e-mail fora do Telegram (o jean@ chega pelo Resend e o
  workflow 41 encaminha ao Telegram) e quer uma entrada simples. O código vai direto pelo 04, e não pelo 02, para não
  ficar guardado nas execuções do n8n.
- **Descartado:** código por e-mail pelo Resend (na prática chegaria pelo Telegram, passando pelo 41 e pelo 02, que
  guarda execuções); manter o app Senhas; pedir o código também para ligar chaves; troca de senha só por SQL num PR.
- **Situação:** substituída por DEC-180 (31/10/2026); o código pelo Telegram vale só até a ativação do app autenticador.
  a chave muda num toque (com registro, aviso no Telegram e "Desfazer"). O resto da entrada não muda. Em 17/10/2026, a DEC-095
  acrescentou a entrada pelo Face ID (passkey), ativada depois de uma entrada com senha + código.
- **Código antigo:** —
- **Origem:** pedido do Jean e do revisor, 15/10/2026 (plano revisado, pontos A a H; acréscimo da chave de agregados).
- **Mapa:** [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-102
**Plano numa regra só (rx_plano): vazio ou desconhecido é Essencial; descer desliga os botões do Gestão**
- **Data:** 18/10/2026.
- **Decisão:**
  - uma função no banco, `rx_plano`, diz o plano da clínica: `essencial`, `gestao` ou `enterprise` (pelo começo do nome
    gravado). **Plano vazio ou desconhecido = Essencial**, o mais restrito. A `rx_recursos` (inclusive o limite das
    informações extras), a `rx_plano_essencial`, a `rx_plano_enterprise`, a `rx_preco_oficial` e os workflows que
    mostram o nome do plano (24 e 30) usam ela (`sql/046`);
  - **ao descer para o Essencial** (pelo painel, pela Central ou à mão), os botões do Gestão são desligados na troca de
    plano, pelo gatilho `rx_cadastro_plano_desce`, menos os de recurso liberado em vigor para a clínica.
- **Por quê:** plano vazio (ex.: digitado à mão) ganhava de graça os recursos do Gestão; "Gestão Inteligente" ou
  "Enterprise Rede" ficavam com 500 letras de informações extras; e os botões ligados continuavam `SIM` depois de
  descer, enganando quem olha o cadastro.
- **Descartado:** aceitar só os nomes exatos `Essencial`, `Gestao` e `Enterprise` (quebraria cadastros antigos com
  acento ou sufixo); deixar os botões como estavam ao descer.
- **Situação:** vigente. Completa a DEC-063 (recursos pela `rx_recursos`).
- **Código antigo:** #75.
- **Origem:** decisões do Jean de 18/10/2026 (itens 1 e 2 da #75).
- **Mapa:** [planos](mapa/planos.md), [atendimento](mapa/atendimento.md), [painel](mapa/painel.md), [banco](mapa/banco.md)

### DEC-063
**Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera**
- **Data:** 15/10/2026.
- **Decisão:**
  - o que o plano libera passa a vir de um lugar só, a função `rx_recursos` do banco (`sql/029`): cada recurso do
    Gestão Inteligente (documentos, fila, pesquisa, reconhecer, tipo de visita, empilhamento, pré-consulta, médicos,
    relacionamento, assistente de gestão, pacientes) vale quando o plano não é Essencial **ou** quando há uma
    liberação em vigor para a clínica (tabela `recursos_liberados`, com motivo, quem e quando, e data de fim opcional);
  - os 38 pontos que conferiam o nome do plano (33 nos workflows 10, 11, 13, 14, 24 e 28 e 5 nas funções
    `rx_modo_medicos`, `rx_api_chave_criar`, `rx_api_autorizar`, `rx_aviso_destino_definir` e `rx_aviso_ligado`)
    passam a perguntar à `rx_recursos` (ou à `rx_plano_enterprise`). **Sem liberação, nada muda para nenhuma
    clínica**: provado por `scripts/historico/recursos_antes_depois.mjs` (guardado como registro, N-64) (22 clínicas de teste, versão antiga × nova);
  - os recursos do Enterprise (API, avisos de eventos, envio de mensagens) **nunca** são liberados: para isso,
    troca-se o plano (decisão D do Jean);
  - o botão `func_*` de cada recurso continua valendo por cima (recurso liberado + botão ligado);
  - o `verificar.mjs` passa a acusar qualquer workflow que confira o plano pelo nome;
  - o tamanho das informações extras passa a ter limite por clínica (`limite_info_extra`; vazio = pelo plano, pelo
    nome exato, como antes);
  - o `sql/029` para se algum plano começar com espaço (a única forma de a regra antiga dos workflows, que não tirava o
    espaço, e a do banco darem resultados diferentes).
- **Por quê:** liberar um recurso para uma clínica específica (decisão B do Jean) só funciona se todos os lugares
  perguntarem a mesma coisa; antes, cada workflow repetia a regra "não começa com essencial".
- **Descartado:** liberar também os recursos do Enterprise; trocar o plano de mentira para liberar um recurso.
- **Situação:** vigente. Completada pela DEC-102 (o plano numa regra só, `rx_plano`); e pela DEC-166 (durante o teste grátis, a `rx_recursos` libera o que o Gestão libera).
- **Código antigo:** —
- **Origem:** pedido do Jean e do revisor, 15/10/2026 (aba Clientes, decisões B e D).
- **Mapa:** [planos](mapa/planos.md), [central](mapa/central.md), [atendimento](mapa/atendimento.md), [clientes](mapa/clientes.md), [banco](mapa/banco.md)

### DEC-064
**Plano e cobrança pela Central: fila do Asaas, foto diária, preço especial com combinado**
- **Data:** 15/10/2026.
- **Decisão:**
  - a Central **nunca** chama o Asaas: grava um pedido na fila `central_pedidos_asaas` e o workflow 31 o executa a cada
    15 minutos, com a credencial que já existe (sem credencial nova, DEC-060). **Fila vazia = nenhuma chamada**;
  - o 31 também tira todo dia, às 8h10, uma foto das cobranças de cada clínica (`asaas_fotos`, só leitura); a Central
    só mexe em cobrança que está na foto;
  - trocar o plano (Essencial, Gestão ou Enterprise; decisão A do Jean): no Essencial e no Gestão, o valor vem da
    tabela oficial (`rx_preco_oficial`, o mesmo do site, do 20 e do 24); no Enterprise, o valor da proposta, com o
    combinado obrigatório. A assinatura do Asaas é atualizada pela fila;
  - preço especial: permitido, com motivo e registro do combinado com a clínica obrigatórios (decisão E do Jean);
  - tudo o que muda o preço ou as condições fica em `combinados_comerciais` (troca de plano, preço especial, isenção da
    implantação, extensão do teste), com motivo e combinado;
  - data da próxima cobrança, vencimento de uma cobrança em aberto e isenção da implantação (com o cancelamento da taxa
    no Asaas, se ainda estiver em aberto; taxa paga fica fora: estorno não entra na Central);
  - "marcar pago" é feito pelo Asaas ("recebido em dinheiro", pela fila). O 30 aceita esse aviso **só pelo nome exato**
    `PAYMENT_RECEIVED_IN_CASH`; outro nome não marca nada como pago (o teste no sandbox confirma o nome);
  - estender o teste: até 30 dias a mais no total por clínica, com aviso no Telegram (decisão H do Jean); se a cobrança
    do fim do teste já existe, o vencimento dela vai junto (pela fila);
  - uma clínica de teste da cobrança (`cobranca_teste_cliente`, criada pelo Jean no `contratar.html` do sandbox) pode
    usar essas edições mesmo com as chaves desligadas, para o teste no sandbox antes de ligar qualquer chave. Para
    escolhê-la: "CONFIRMAR" e o nome da clínica digitado, com aviso no Telegram; só clínica **nova** de teste (nunca a
    interna, nem a que já teve pagamento confirmado, nem a que está Ativo, Pago ou Suspenso como contratado), para um
    toque errado não mexer na cobrança de um cliente de verdade (revisão do PR #117);
  - a clínica interna (DEC-020) não tem edição de cobrança.
- **Por quê:** a Central não pode ter credencial do Asaas nem chamar o Asaas na hora do toque; a fila deixa o registro
  de cada pedido e o resultado, e a foto evita mexer numa cobrança que não existe.
- **Descartado:** chamar o Asaas direto pelo 04; marcar "Pago" só no cadastro (a cobrança continuaria aberta no Asaas e
  o 31 suspenderia a clínica depois); aceitar o aviso de dinheiro por um nome parecido.
- **Situação:** vigente. Muda a DEC-053 no item "mudar plano Enterprise e `cancelar_em`", agora permitidos.
- **Código antigo:** —
- **Origem:** pedido do Jean e do revisor, 15/10/2026 (aba Clientes, decisões A, C, E e H).
- **Mapa:** [central](mapa/central.md), [financeiro](mapa/financeiro.md), [planos](mapa/planos.md), [banco](mapa/banco.md)

### DEC-065
**Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo**
- **Data:** 15/10/2026.
- **Decisão:**
  - edições do cadastro em grupos (empresa, assistente, configurações, recursos, limites), com as mesmas regras do
    painel (workflow 24), pela `rx_tabela_atualizar` (decisão J); o registro do aceite (data, IP, versão, aceite do
    acordo de tratamento) **nunca** é editável;
  - antes da primeira edição dos dados da empresa, uma **cópia fixa do registro do aceite** (`aceites_registro`, nunca
    editada nem apagada; Termos, cláusula 1.3). O `sql/029` já faz a cópia de todas as clínicas com aceite (decisão A);
  - CPF, CNPJ, faturamento e IP do aceite aparecem só numa tela à parte, com chave própria desligada; no registro de
    edições, CPF e CNPJ vão mascarados (decisão B);
  - franquia abaixo de 5.000 é recusada (Anexo I); "limitar franquia" só depois de 2 meses seguidos acima da franquia
    e de 15 dias do aviso registrado (cláusula 11.4) (decisão G);
  - suspensão à mão com motivo (`suspensao_motivo`: equipe ou inadimplência). **Vazio conta como inadimplência**: as
    clínicas já suspensas continuam sendo reativadas pelo 31 e pelo 30 quando pagarem; a de motivo "equipe" só volta
    pela Central;
  - pausa a pedido da clínica (cláusula 8.4) = o mesmo desligar de sempre (`ativo = NAO`), sem mudar o status nem a
    cobrança (decisão F);
  - cancelamento agendado e desfeito pela Central (decisão A), com e-mail à clínica;
  - reenviar o link do painel e o da conexão e gerar um token novo do painel: o e-mail vai sempre para o e-mail do
    cadastro, pelo workflow 04 (Resend, credencial que já existe); o token nunca volta para a página;
  - o token do link de conexão (workflow 22) passa a ser sorteado no banco (`rx_token_28`, `gen_random_bytes`), no
    lugar do `Math.random`;
  - tudo novo começa **desligado** nas chaves da Central (`central_config`, fase 4).
- **Por quê:** gerenciar cada clínica por completo pela Central sem perder a prova do aceite, sem expor CPF e CNPJ na
  ficha comum e sem que a reativação automática desfaça uma suspensão da equipe.
- **Descartado:** proibir editar os dados da empresa; pausa nova só da assistente; mostrar CPF e CNPJ na ficha comum.
- **Situação:** vigente. Em 18/10/2026, a DEC-097 tirou o token dos e-mails do painel: "reenviar" manda as instruções para entrar (e-mail e senha) e "link novo" encerra os acessos (token novo, sessões e aparelhos lembrados); o reenvio do link de conexão é recusado depois do go-live. Em 15/10/2026, a DEC-066 trocou o "código da clínica digitado" de suspender e agendar
  cancelamento pelo nome da clínica (nível 3).
- **Código antigo:** —
- **Origem:** pedido do Jean e do revisor, 15/10/2026 (aba Clientes, decisões A, B, F, G e J e os acréscimos).
- **Mapa:** [central](mapa/central.md), [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-066
**Central: liga/desliga num toque e confirmação em 3 níveis conferida no servidor**
- **Data:** 15/10/2026.
- **Decisão:**
  - **liga/desliga num toque:** a ação `ligar_chave` deixa de pedir CONFIRMAR (substitui esse item da DEC-062). Continua
    o registro e o aviso no Telegram; "Desfazer" é mudar de novo. As chaves "só por SQL" continuam recusadas (DEC-057);
  - **confirmação em 3 níveis pelo risco**, conferida no servidor (`rx_central_nivel` e `rx_central_conferir_nivel`,
    `sql/030`) antes de qualquer edição; a página só mostra:
    - nível 1 (só o botão Salvar): assistente, configurações, botões dos recursos, limites, aviso de limitação, limites
      da chave da API, atualizar a foto do Asaas;
    - nível 2 (antes/depois e o botão Confirmar; a página manda `confirmacao = 'CONFIRMAR'` sem o Jean digitar): pausar,
      retomar, reativar, desfazer cancelamento, reenviar links e onboarding, liberar e revogar recurso, dados da empresa,
      criar chave da API, avisos de eventos, desfazer, limpar a clínica de teste da cobrança e "limitar na franquia" = SIM;
    - nível 3 (além disso, o nome da clínica digitado, sem diferença de maiúsculas e acentos): trocar o plano (resposta 3
      do Jean), suspender, agendar cancelamento, preço especial, datas e vencimento da cobrança, isentar a implantação,
      recebido em dinheiro, estender o teste, link novo do painel, revogar chave da API (o nome da clínica dona da chave)
      e escolher a clínica de teste da cobrança;
  - a tabela de níveis é uma só (`rx_central_niveis`): a ação `config` a devolve para a página, e o `verificar.mjs`
    acusa uma ação do 04 que mude algo sem nível;
  - "Sair de todos os aparelhos" e "encerrar sessão" continuam sem conferência no servidor (sair é sempre seguro); na
    página, sair de todos é nível 2;
  - entre o Merge do `sql/030` e o da página nova, as ações de nível 3 da página antiga são recusadas (resposta 6 do
    Jean; as chaves delas estão desligadas, menos para a clínica de teste).
- **Por quê:** o CONFIRMAR digitado nunca foi uma senha (quem protege é a sessão com dois fatores); o que evita o toque
  errado é pedir mais esforço só onde o erro custa caro, e o servidor precisa conferir isso, não só a página.
- **Descartado:** CONFIRMAR digitado em tudo; conferir o nível só na página; aceitar o código da clínica no nível 3 até
  a página nova (pediria um terceiro PR para tirar).
- **Situação:** vigente. Em 15/10/2026, a DEC-078 abriu uma exceção para as chaves da prospecção: ligar o disparo é nível 3 (e só com a Política v10 e o balanceamento, DEC-072); ligar a busca e a IA, nível 2; desligar continua num toque. Em 16/10/2026, a DEC-085 fechou a brecha da ação sem nível: ela é recusada (antes seguia como nível 1).
- **Código antigo:** —
- **Origem:** redesenho da Central, aprovado pelo Jean e pelo revisor em 15/10/2026 (respostas 1, 3, 4, 5, 6 e 7).
- **Mapa:** [central](mapa/central.md), [central-design](mapa/central-design.md), [banco](mapa/banco.md)

### DEC-067
**Central: chaves padrão (telas de leitura e edições de baixo risco ligadas)**
- **Data:** 15/10/2026.
- **Decisão:**
  - o `sql/030` liga, se estiverem desligadas, as telas só de leitura (`tela_funil_completo`, `tela_sistema_github`,
    `tela_registro`, `tela_chaves_api`, `tela_cliente_completa`, `tela_cliente_asaas` e as da fase 1) e as edições de
    baixo risco (`editar_assistente`, `editar_configuracoes`, `editar_recursos`, `editar_limites`, `editar_onboarding`,
    `editar_links`, `liberar_recursos`);
  - ficam desligadas até o Jean ligar: `tela_cliente_sensivel`; `editar_plano`, `editar_preco`, `editar_cobranca`,
    `editar_teste`, `editar_situacao`, `editar_empresa` (até o teste no sandbox); `editar_chaves_api` e
    `editar_avisos_eventos` (resposta 5 do Jean);
  - continuam só por SQL: `tela_agregados_pacientes` (DEC-057), `cobranca_teste_cliente`, `asaas_ambiente`;
  - o SQL **só liga, nunca desliga**, e roda uma vez só (marca `chaves_padrao` no registro): rodar de novo não religa o
    que o Jean desligou depois. Cada chave ligada fica no registro (como "sql/030").
- **Por quê:** com o liga/desliga num toque e os níveis no servidor, deixar desligado o que só mostra dados ou se
  desfaz sozinho só atrapalha. Muda a trava "tudo novo começa desligado" (DEC-065) para esses grupos.
- **Descartado:** ligar tudo; ligar também os dados sensíveis; ligar as chaves de dinheiro antes do teste no sandbox.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** redesenho da Central, respostas 2 e 5 do Jean (15/10/2026).
- **Mapa:** [central](mapa/central.md)

### DEC-068
**Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP**
- **Data:** 15/10/2026.
- **Decisão:**
  - seções: Hoje, Clientes (lista e ficha com 5 abas e o menu Ações), Financeiro, Saúde do sistema, Análise (Crescimento,
    Uso e limites, Avisos, Agregados) e Administração (Segurança com Aparelhos e Registro, API, Ajustes da Central);
  - navegação: barra de baixo no celular (Hoje, Clientes, Financeiro, Sistema, Mais), trilho no iPad em pé, menu lateral
    recolhível no iPad deitado e no computador, com lista + detalhe em Clientes e no Registro; busca global (nome ou
    código da clínica e telas) e o caminho de onde estou;
  - sistema de design próprio ("Âncora", [central-design](mapa/central-design.md)): tokens de cor claro e escuro com
    contraste AA medido, tipografia Figtree guardada no site, espaços em grade de 4 px, componentes e ícones desenhados
    na página. Botão primário em `#047857` (o verde de hoje, `#059669`, reprova no AA com texto branco);
  - acessibilidade WCAG 2.2 AA: foco visível, alvos de 44 px, leitor de tela, claro/escuro e "reduzir movimento";
  - CSP: continua com o resumo sha256 do `<script>` e do `<style>` dentro da página (opção A). O código fica em partes
    (`central/fonte/`), juntadas por `scripts/central_montar.mjs`, e o `verificar_site.mjs` confere que a página é a
    junção exata das partes;
  - só a aparência (claro, escuro ou automático) vai para o `localStorage`; a sessão continua só no `sessionStorage` e
    nada sensível fica no navegador nem no endereço. A entrada (DEC-062) não muda.
- **Por quê:** a Central cresceu tela por tela (11 telas e edições em "ganchos"); com a aba Clientes completa, ela
  precisa de uma organização pensada para o celular e o iPad.
- **Descartado:** JS e CSS em arquivos à parte com `script-src 'self'` (liberaria qualquer script publicado no site);
  arquivos à parte com hash e `integrity` (suporte irregular no Safari).
- **Situação:** vigente (o visual muda pela DEC-156: Inter, cor principal `#0A5148`, menu lateral claro e aparência "claro ou escuro"; as seções, a navegação e a CSP continuam).
- **Código antigo:** —
- **Origem:** plano de redesenho aprovado pelo Jean e pelo revisor (15/10/2026, respostas 7 e 8 e a escolha da CSP).
- **Mapa:** [central-design](mapa/central-design.md), [central](mapa/central.md), [site](mapa/site.md)

### DEC-095
**Central com Face ID (passkey): dois fatores sem digitar, senha de novo no nível 3 depois de 12 horas**
- **Data:** 17/10/2026.
- **Decisão:**
  - depois de entrar com **senha + código no Telegram** (DEC-062), o Jean pode **ativar o Face ID** no aparelho. É uma
    passkey (WebAuthn) do domínio `rxsync.com.br`: a chave privada fica no chip do aparelho (e nas Chaves do iCloud do
    Jean); o banco guarda só a chave **pública** (`central_aparelhos`, `sql/041`);
  - daí em diante, abrir a Central pede **só o rosto**: o workflow 04 confere a assinatura no nó **"Conferir Face ID"**
    (o `crypto` do Node, liberado por `NODE_FUNCTION_ALLOW_BUILTIN=crypto` no Dokploy) e o banco confere o desafio (2
    minutos, uma vez só), o contador da passkey e os prazos: **30 dias sem uso** ou **90 dias desde a ativação**, depois
    senha + código de novo. São dois fatores em toda entrada (o aparelho e o rosto), como pede o Anexo II, item 7, dos
    Termos: **os Termos não mudam**;
  - a Central continua em `rxsync.com.br/central/`. O 04 confere o endereço `https://rxsync.com.br` e o domínio
    `rxsync.com.br`; o caminho `/central/` não vai na assinatura (o navegador não manda). **Risco aceito:** um script de
    outra página do site poderia abrir um pedido de Face ID; o pedido mostra "Central RXSync" e o Jean recusa fora da
    Central;
  - sem o `crypto` no n8n, nada quebra: o Face ID some da tela, a Central segue com senha + código e sai um aviso no
    Telegram por dia. Se o n8n roda os nós Code num serviço à parte (task runner externo), a variável vai também nele;
  - **nível 3** pede a senha de novo (só a senha, `senha_reconfirmar`) quando a última senha digitada passou de **12
    horas**; o Face ID não conta como senha. Ativar o Face ID também pede a senha das últimas 12 horas;
  - aviso no Telegram da entrada pelo Face ID **só quando o IP ou o aparelho mudam** (a entrada com código avisa sempre,
    DEC-059); ativar e esquecer um aparelho avisam;
  - "Sair de todos os aparelhos", senha nova e `rx_central_reiniciar` desativam também os aparelhos com Face ID; a
    tela Segurança lista os aparelhos e tem "Esquecer";
  - o `localStorage` continua só com a aparência (DEC-068): a passkey é "descoberta" pelo próprio aparelho e nada do
    Face ID fica no navegador; a sessão continua no `sessionStorage`.
- **Por quê:** o Jean não aguentava fazer login a cada vez (a sessão caía com 30 minutos sem uso e o app da Tela de
  Início apagava a sessão ao fechar). A lembrança do aparelho, que muda a cada uso, seria um fator só (fora do Anexo II).
- **Descartado:** lembrança do aparelho no `localStorage` (um fator só; os Termos teriam de mudar); endereço próprio
  `central.rxsync.com.br` num repositório à parte (mais trabalho manual: DNS e repositório; com a passkey, o
  `localStorage` não guarda nada); conferir a assinatura no Postgres (não confere ECDSA); o nó "Crypto" do n8n (assina,
  mas não confere).
- **Situação:** substituída por DEC-109 (18/10/2026): o Face ID saiu da Central.
- **Código antigo:** —
- **Origem:** plano de login revisado pelo Claude do chat e aprovado pelo Jean, 17/10/2026 (Tarefa 1; ajustes 1, 2 e 4).
- **Mapa:** [central](mapa/central.md), [banco](mapa/banco.md), [sistema](mapa/sistema.md)

## Prospecção ativa (Marketing)

Plano v2 aprovado pelo Jean e pelo revisor em 15/10/2026 (respostas A a D, estrutura F, configurações G e medição E;
respostas finais sobre os PRs, o rascunho da Política, o bairro e o `place_id`, o envio pelo token da instância e a
credencial do SerpAPI). A prospecção chega em 4 PRs: 1) sistema: banco, workflow 54 e 04 (`sql/031`); 2) sistema: o
motor (50 a 53 e o 02); 3) site: Central e `contratar.html`; 4) site: Política v10, depois da revisão do texto pelo Jean.

### DEC-069
**Área 50–59 "Marketing" e os workflows 50 a 54 da prospecção**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - área nova **50–59 · Marketing** no padrão `NN - Área - Nome` (o `verificar.mjs` aceita a área);
  - 50 Busca de leads (SerpAPI), 51 Disparo, 52 Respostas e IA, 53 Rotinas e medição, 54 Números de WhatsApp;
  - nenhum workflow da área guarda execuções (passam telefone, conversa ou QR) e nenhum lê uma tabela `prosp_*` inteira
    (só funções fixas do banco); o `verificar.mjs` confere;
  - todos chegam ao n8n **desligados** (`active: false`).
- **Por quê:** a prospecção é uma área nova (vender a RXSync), separada do atendimento das clínicas.
- **Descartado:** encaixar na área Site (40–49) ou em Análise.
- **Situação:** vigente. O 54 entra no PR 1; o 50 a 53, no PR 2.
- **Código antigo:** —
- **Origem:** plano v2 da prospecção, aprovado em 15/10/2026.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-070
**Prospecção em Campanha › Conjunto › Anúncio, com versões imutáveis**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - **campanha** (marca, produto, objetivo da otimização, links, IA de resposta, orçamento, datas, limite total),
    **conjunto** (busca, qualificação, exclusões, número de WhatsApp, entrega, frequência por lead, fase de aprendizado)
    e **anúncio** (abordagem, follow-ups, prompt próprio opcional);
  - salvar cria a versão N+1 (`prosp_versoes`); nenhuma versão é editada (gatilho no banco). O texto de cada prompt da
    IA também é imutável (`prosp_prompts`);
  - cada lead novo é sorteado entre os anúncios ativos do conjunto e fica preso ao anúncio (follow-ups e conversa);
  - vencedor só entre anúncios do mesmo conjunto (teste de verdade); entre conjuntos e campanhas, só lado a lado, com o
    aviso de que não é teste controlado;
  - pausar e ligar em qualquer nível; o teto do **número** vale acima de tudo; duplicar em qualquer nível (a cópia nasce
    em rascunho, sem leads).
- **Por quê:** o mesmo jeito do Gerenciador de Anúncios da Meta, que o Jean conhece; versões imutáveis deixam saber
  qual configuração gerou cada mensagem.
- **Descartado:** campanha única com tudo dentro (plano v1).
- **Situação:** vigente. Estrutura e Central no PR 1 (`sql/031`); sorteio, envio e resultados no PR 2. Em 16/10/2026, a DEC-088 tirou do conjunto a busca, a qualificação, as redes e os concorrentes: ficam no **Público**, que o conjunto escolhe (`sql/036`).
- **Código antigo:** —
- **Origem:** plano v2 (item F), aprovado em 15/10/2026.
- **Mapa:** [marketing](mapa/marketing.md), [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-071
**Números de prospecção na mesma Evolution: só o 54 usa a chave geral; IP compartilhado (risco aceito)**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - os números de prospecção ficam na **mesma** Evolution das clínicas (`api.rxsync.com.br`, credencial "Evolution
    API"), em instâncias com o prefixo **`prospec-`**, criadas e conectadas pela Central (QR na tela);
  - **só o workflow 54** usa a chave geral, com **6 ações fixas** (criar, QR, situação, desconectar, apagar,
    configurar o webhook da própria instância) e **nunca** lista instâncias. O prefixo é conferido no banco (CHECK em
    `prosp_numeros`, recusa de nome usado por clínica) e de novo no 54. O 54 não tem webhook: só o 04 o chama, como
    sub-workflow (`callerPolicy` com o código do 04), passando só o número do pedido;
  - a Central nunca lista, vê ou mexe em instâncias das clínicas (só nas linhas de `prosp_numeros`). Cenários
    `04_prosp_numeros_so_prospec`, `04_prosp_numero_qr_instancia_da_pagina`, `54_banco_furado_instancia_de_clinica`,
    `54_instancia_de_clinica` e `54_acao_desconhecida`, e as conferências do `verificar.mjs`, provam isso;
  - o QR só aparece na tela: não vai para o banco, o registro nem o Telegram, e o 04 e o 54 não guardam execuções;
  - o webhook de cada instância aponta para o workflow 52 (PR 2), com segredo próprio (o banco guarda só o resumo);
  - teto diário e aquecimento **por número**, somando tudo o que usa o número; número desconectado ou banido pausa
    sozinho todos os conjuntos que o usam e avisa no Telegram;
  - para enviar, o 51 e o 52 (PR 2) usam o **token da própria instância** (guardado em `prosp_numeros_segredos`, nunca
    na tela). O 54 testa o token numa leitura e mostra o resultado na Central; se a Evolution instalada recusar, o Jean
    é avisado antes do PR 2 e a alternativa é o 54 ganhar "enviar" e "conferir número", só para `prospec-`;
  - **o IP do servidor da Evolution é o mesmo das clínicas: risco aceito pelo Jean.**
- **Por quê:** decisão do Jean (resposta A), para não manter outro servidor; as travas diminuem o risco de um erro na
  prospecção mexer numa clínica.
- **Riscos aceitos pelo Jean:** se o WhatsApp passar a desconfiar do IP por causa da prospecção, os números das clínicas
  podem sofrer junto; a chave geral (a mesma que autentica o `/notificar`, ponto 2 do mapa do sistema) passa a ser usada
  por mais um workflow.
- **Descartado:** outro servidor ou outro serviço Evolution para a prospecção (plano v1).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** resposta A do Jean ao plano v1; plano v2; respostas finais de 15/10/2026.
- **Mapa:** [marketing](mapa/marketing.md), [central](mapa/central.md), [sistema](mapa/sistema.md)

### DEC-072
**Travas da prospecção; o disparo só liga com a Política v10 e o teste de balanceamento**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:** limites que a Central não deixa passar, num lugar só (`rx_prosp_travas`, `sql/031`):
  - teto do número: **40 por dia** (aquecimento de 3 semanas: 10, 20, 30; recomeça se o número ficar 7 dias fora) e
    10 por hora;
  - janela dentro de **8h–18h, de segunda a sexta**, sem feriado; pausa sorteada de pelo menos 2 minutos; lote de até 3;
  - **"SAIR" sempre presente** no fim de toda abordagem e follow-up; no máximo 2 follow-ups e 3 mensagens por lead, com
    2 dias úteis entre elas; abordado por outra campanha há pelo menos 60 dias;
  - IA: nunca entre 21h e 7h, até 15 mensagens por lead antes de passar para o Jean, resposta de até 600 letras;
  - regras automáticas só pausam, reduzem ou avisam; as **fixas** não desligam ("pare" do anúncio acima de 5% depois de
    20 envios; "pare" do número acima de 3% em 7 dias; número caiu; falhas seguidas); "pare" nunca configurável acima de
    8%;
  - **ligar o disparo é recusado pelo banco** enquanto `prosp_politica_v10` e `prosp_balanceamento` não forem SIM. Essas
    duas chaves só mudam por SQL num PR, depois da Política v10 publicada e do teste de balanceamento escrito em
    `docs/lgpd`.
- **Por quê:** mensagem fria é a de maior risco no WhatsApp (DEC-022 e DEC-023 já falam do risco das mensagens que a
  clínica inicia, para quem já conversou); a Política v9 não cobre a prospecção (resposta B).
- **Descartado:** teto por campanha sem teto do número; deixar a trava só na página.
- **Situação:** vigente. Em 15/10/2026, a DEC-083 cumpriu as duas condições (Política v10 publicada e teste de balanceamento assinado) e ligou `prosp_politica_v10` e `prosp_balanceamento` (`sql/034`); o disparo continua desligado até o Jean ligar pela Central.
- **Código antigo:** —
- **Origem:** plano v1 (limites) e v2; resposta B do Jean.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-073
**"Não contatar" da prospecção: permanente, para todas as campanhas, só o resumo**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:** quem pede para sair (ou é marcado na Central) entra em `prosp_nao_contatar` para sempre, valendo para
  todas as campanhas e buscas futuras. Guarda só o resumo HMAC-SHA256 do telefone (chave `prosp_hmac` em
  `config_segredos`, sorteada pelo `sql/031`), a data, a origem e o código da campanha. A Central não tira ninguém da
  lista (só SQL num PR).
- **Por quê:** quem pediu para sair nunca mais pode receber por engano; guardar o mínimo.
- **Descartado:** resumo SHA-256 sem chave (com menos de 7 bilhões de celulares possíveis, um computador comum volta ao
  número em minutos).
- **Situação:** vigente; completada pela DEC-132 (o SAIR por frase e depois do prazo). Observação: a chave fica no mesmo banco; quem leva o banco inteiro leva a chave junto.
- **Código antigo:** —
- **Origem:** plano v1 e v2.
- **Mapa:** [marketing](mapa/marketing.md), [banco](mapa/banco.md)

### DEC-074
**Telefone do lead pelo número completo**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:** o lead guarda o número completo, só dígitos (55 + DDD + 9 + 8), e o identificador exato do WhatsApp
  devolvido no envio (`jid`). A resposta casa primeiro pelo `jid` e depois pelo número completo; nunca pelos 8 últimos
  dígitos. A DEC-017 (chave de 8 dígitos) continua valendo para pacientes.
- **Por quê:** dois números de DDDs diferentes com o mesmo final virariam o mesmo lead (defeito dos modelos).
- **Descartado:** a chave `rx_tel_chave` da DEC-017 na prospecção.
- **Situação:** vigente. Comportamento no PR 2 (workflow 52).
- **Código antigo:** —
- **Origem:** pedido do Jean (plano v1); plano v2.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-075
**IA de resposta da prospecção: modelo do 10, prompt do banco versionado, memória no banco**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:** o mesmo modelo e a mesma credencial do workflow 10 (não editáveis na Central); prompt montado no banco
  com os campos da campanha (ou o prompt próprio do anúncio), os preços de `rx_preco_oficial` (DEC-048) e as últimas 20
  mensagens do lead (`prosp_mensagens`), sem `cliente_id`, e-mail, agenda ou marca fixos no código; cada resposta grava a
  versão do prompt; marcas `[HUMANO]`, `[FECHOU]`, `[RECUSOU]` e `[SAIR]`; sempre se apresenta como assistente virtual e
  nunca diz que é pessoa; assumir a conversa para a IA naquele lead.
  (Acrescentada pela DEC-082: a marca `[INTERESSE]`, para a "resposta positiva" do funil.)
- **Por quê:** os modelos usavam a memória do n8n (some ao reiniciar) e dados fixos no código.
- **Descartado:** o nó de memória do n8n.
- **Situação:** vigente. Tabelas no PR 1; comportamento no PR 2. Completada pela DEC-096 (prompt inteiro, texto da campanha, testar a conversa).
- **Código antigo:** —
- **Origem:** plano v1 e v2.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-076
**Medição da prospecção: o que cada mensagem guarda, funil e classificação sem telefone**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - cada mensagem guarda campanha, conjunto, anúncio, versão da abordagem, versão do prompt, número, dia, hora, nicho e
    cidade; o texto sai junto com o lead, e a linha sem texto e sem lead fica **25 meses** (relatórios);
  - funil por lead com a data de cada etapa: enviada, entregue, lida (quando o WhatsApp informa), respondeu, resposta
    positiva, pediu link ou humano, abriu o link (`?ref=`, sem dado pessoal), cadastrou (pelo `_origem` do workflow 20,
    que não muda) e pagou;
  - classificação de cada conversa encerrada (etapa, objeções e motivo da recusa, numa lista fixa), **sem telefone, nome
    ou código do lead**, por 25 meses (pseudonimizada: nicho, cidade e dia podem apontar para um negócio);
  - fase 2 (só descrita): IA analista semanal que propõe uma hipótese por vez para o Jean aprovar, e o envio
    automático para o anúncio melhor.
- **Por quê:** otimizar a abordagem com dados (item E do Jean).
- **Descartado:** guardar a conversa inteira além do prazo do lead.
- **Situação:** vigente. Tabelas no PR 1; gravação no PR 2. Entra na Política v10 e no teste de balanceamento. Em 18/10/2026, a DEC-098 trouxe a IA analista da fase 2 sob demanda ("Sugerir melhorias", com a chave travada até o balanceamento revisado e assinado); a leitura automática da semana continua só descrita.
- **Código antigo:** —
- **Origem:** plano v2 (item E).
- **Mapa:** [marketing](mapa/marketing.md), [banco](mapa/banco.md)

### DEC-077
**SerpAPI: só o mínimo, nunca o resultado cru (risco dos Termos do Google aceito)**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:** do SerpAPI (credencial "SerpAPI account" que já existe no n8n) guarda-se só nome, telefone, cidade,
  bairro, nicho, nota, nº de avaliações, categoria e o `place_id` (para não duplicar o mesmo negócio). Nunca o resultado
  cru, avaliações, fotos, horário, endereço completo ou site. As buscas guardam só contagens.
- **Por quê:** resposta C do Jean; o bairro serve à mensagem e aos relatórios, o `place_id` evita duplicar (respostas
  finais de 15/10/2026).
- **Riscos aceitos pelo Jean:** o SerpAPI raspa o Google, cujos Termos proíbem acesso automatizado, e o Google processou
  o SerpAPI em dezembro de 2025.
- **Descartado:** API oficial do Google Places; lista comprada.
- **Situação:** vigente. Comportamento no PR 2 (workflow 50). Completada pela DEC-124 (a cada 30 segundos).
- **Código antigo:** —
- **Origem:** resposta C do Jean; respostas finais de 15/10/2026.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-078
**Central › Marketing: chaves desligadas e níveis (exceção à DEC-066)**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - seção nova **Marketing** na Central (Prospecção, Números de WhatsApp, Regras automáticas, Relatórios), no padrão
    nativo da DEC-068;
  - chaves novas, **todas desligadas**: `tela_prospeccao`, `editar_prospeccao`, `editar_numeros_prospeccao`,
    `prosp_busca`, `prosp_ia`, `prosp_disparo`; e só por SQL: `prosp_politica_v10`, `prosp_balanceamento`;
  - **desligar ou pausar é sempre um toque**; ligar a busca e a IA, conectar, desconectar e ligar conjunto, anúncio ou
    número é nível 2; **ligar o disparo** (digitar "Disparo de prospecção"), **ativar campanha** (o nome dela),
    **apagar número** (o nome da instância), encerrar e trocar o número de um conjunto são **nível 3**. Isso é uma
    **exceção à DEC-066** (que liga e desliga todas as chaves num toque);
  - salvar uma camada ativa sobe para o nível 2; tirar alguém do "não contatar" não existe na Central.
- **Por quê:** ligar o disparo manda mensagem para quem não pediu; desligar é sempre seguro.
- **Descartado:** um toque também para ligar o disparo.
- **Situação:** vigente. Servidor no PR 1 (`sql/031`); página no PR 3.
- **Código antigo:** —
- **Origem:** resposta "Níveis" do Jean ao plano v1; plano v2.
- **Mapa:** [central](mapa/central.md), [marketing](mapa/marketing.md)

### DEC-079
**Prospecção: exportar sem telefone; avisos só com códigos, na categoria vendas**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:** o CSV de leads sai sem telefone; os avisos da prospecção no Telegram vão na categoria **vendas**, só com
  códigos (`CMP-`, `CJ-`, `AN-`, `PX-`, `prospec-`), nunca nome nem telefone. Eles passam por uma fila no banco
  (`prosp_avisos`) e quem manda ao 02 é o 54 (o único da prospecção com a credencial que autentica o `/notificar`).
- **Por quê:** o 02 guarda execuções (DEC-061, #98); nada sensível no Telegram.
- **Descartado:** aviso por e-mail com nome e telefone (modelo).
- **Situação:** vigente. A lista de tipos do 02 entra no PR 2; até lá, os avisos da prospecção aparecem como "outro" na
  Central › Avisos.
- **Código antigo:** —
- **Origem:** respostas do Jean ao plano v1 (Telegram, exportar).
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-080
**Sub-workflow fica publicado; o 54 publicado com o relógio desativado**
- **Em parte, DEC-224** (01/12/2026): a parte do 54 saiu com a prospecção; a do sub-workflow publicado continua.
- **Data:** 15/10/2026.
- **Decisão:** todo workflow chamado por outro (nó "Executar workflow") fica publicado (`"active": true`). O 54 fica
  publicado com o nó "A cada 5 minutos" desativado (`"disabled": true`): ele só roda quando o 04 chama, e o 04 só chama
  com as chaves da prospecção ligadas na Central. A publicação pelo GitHub publica e liga o sub-workflow antes de quem
  chama, não mexe em quem chama se o sub-workflow falhar e, no fim, religa quem chama e ficou desligado. O `verificar.mjs`
  recusa sub-workflow com `"active": false` e o 54 com o relógio ativo; o PR que religar o relógio muda essa regra.
- **Por quê:** no Merge do #120 (15/10/2026), a publicação desligou o 04 para gravar a versão nova e o n8n recusou
  religá-lo, porque o 54 (chamado pelo 04) estava desligado: "Please publish all referenced sub-workflows first". A
  Central ficou fora do ar até o Jean publicar o 54 e o 04 à mão (opção A). O ponto 9 do mapa (PR 1) dizia que o 54
  rodaria desligado como sub-workflow; esta versão do n8n não aceita isso. A cópia diária travou junto, como deveria
  (ela não copia enquanto houver publicação vermelha; `conferir_publicacao.mjs`).
- **Descartado:** tirar do 04 o caminho para o 54 até a prospecção ligar (opção B: os botões de número não
  funcionariam); deixar o relógio do 54 ativo (rodaria sozinho a cada 5 minutos com a prospecção desligada).
- **Situação:** vigente. Substitui o ponto 9 do mapa de marketing (PR 1). A parte do relógio do 54 (desativado e recusado
  pelo `verificar.mjs`) foi **substituída por DEC-084** em 16/10/2026; a do sub-workflow publicado continua.
- **Código antigo:** —
- **Origem:** falha da publicação do #120; escolha do Jean (opção A).
- **Mapa:** [marketing](mapa/marketing.md), [sistema](mapa/sistema.md)

### DEC-081
**Disparo da prospecção: uma mensagem por número por rodada, sorteio do anúncio em partes iguais, token confirmado no envio**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - o banco monta o lote (`rx_prosp_lote`): no máximo uma mensagem por número a cada rodada do workflow 51 (2 minutos),
    com todas as travas da DEC-072 conferidas lá, e reserva a mensagem antes de ela sair (linha "pendente");
  - follow-up vencido sai antes de lead novo; follow-up usa o mesmo número, anúncio e versão do primeiro envio e para
    quando o lead responde, sai, recusa ou o anúncio é pausado;
  - na primeira mensagem de cada lead, o anúncio é **sorteado em partes iguais** entre os anúncios ATIVOS do conjunto, e o
    lead fica preso a ele e à versão (follow-ups, IA e medição usam os mesmos). Não há redistribuição automática para o
    anúncio que vai melhor: o Jean decide com o relatório (DEC-082) e as regras só cortam (DEC-072);
  - antes do primeiro envio, o 51 confere o número no WhatsApp com o token da instância (jid exato, DEC-074);
  - como o relógio do 54 está desativado (DEC-080), o teste do token da instância passa a ser o **primeiro envio**: deu
    certo, o token fica aceito; a Evolution recusou (401/403), o número pausa, nada sai por ele e o aviso pede a decisão
    (a alternativa da DEC-071: o 54 envia).
- **Por quê:** partes iguais deixam a comparação entre anúncios justa; uma por número por rodada mais a pausa sorteada
  imitam um envio humano; reservar antes de enviar evita mandar duas vezes se o 51 cair no meio.
- **Descartado:** mandar mais para o anúncio que vai melhor desde o começo (a fase 2 da DEC-076 descreve isso, com
  aprovação do Jean); pedir ao 54 para testar o token antes (o relógio dele está desativado).
- **Situação:** vigente. No PR 2 (`sql/032`, workflow 51).
- **Código antigo:** —
- **Origem:** pedido do Jean para o PR 2 ("estrutura Campanha › Conjunto › Anúncio com sorteio dos leads entre anúncios").
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-082
**Medição da prospecção: foto do dia, relatório com margem de erro, vencedor por teste e atribuição**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - **foto do dia** (workflow 53, 3h40): as contagens de ontem por campanha, conjunto, anúncio e número, com
    detalhamento por hora e dia da semana da primeira mensagem, nicho, cidade, faixa da nota e categoria
    (`prosp_indicadores_dia`, 25 meses). Cada evento conta no dia em que aconteceu e vai para o anúncio do lead. O dia de
    hoje (e dia sem foto) é contado na hora;
  - **relatório** na Central: por campanha, conjunto, anúncio ou número, com período e detalhamento; taxas de entrega,
    leitura, resposta, resposta positiva, cadastro, saída e recusa; **margem de erro** de 95% (Wilson) na resposta e na
    positiva; custos (créditos do SerpAPI rateados pelos envios da campanha, tokens da IA e o fixo mensal rateado) e
    custo por resposta, positiva e cadastro;
  - **vencedor de cada conjunto**: o melhor anúncio contra o segundo, pelo objetivo da campanha, teste de duas proporções;
    "aprendendo" até os dois terem a fase de aprendizado do conjunto, "vencedor" com p < 0,05, senão "empate" com
    quantos envios faltam (95% de confiança, 80% de poder);
  - **atribuição**: cadastro e pagamento só contam se vierem dentro da janela da campanha (dias depois da primeira
    mensagem). O lead vira cadastro pelo número completo (os cinco números do cadastro) ou pelo código `?ref=` no
    `_origem`, quando o site o mandar (PR 3); pagamento pela foto do Asaas;
  - marca nova da IA: `[INTERESSE]` (resposta positiva). As outras continuam (DEC-075);
  - classificação das conversas pela OpenAI só com as listas fixas (o que vier fora vira "outro") e só com a chave
    `prosp_ia` ligada (gasta tokens).
- **Por quê:** item E do Jean (medição completa): saber o que funciona sem se enganar com amostra pequena.
- **Descartado:** taxa sem margem de erro; vencedor pela taxa simples; guardar a conversa para a medição.
- **Situação:** vigente, substituída em parte pela DEC-211 (o vencedor e o relatório detalhado saem da tela e ficam no banco). No PR 2 (`sql/032`, workflows 52 e 53); as telas no PR 3.
- **Código antigo:** —
- **Origem:** plano v2 (item E) e pedido do Jean para o PR 2.
- **Mapa:** [marketing](mapa/marketing.md), [banco](mapa/banco.md)

### DEC-083
**Política v10 publicada e balanceamento assinado: cada promessa vira trava no banco, escopo amplo, chaves liberadas e disparo desligado**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 15/10/2026.
- **Decisão:**
  - a Política de Privacidade **v10** foi publicada no site (`rxsync` #47, vigente a partir de 15/10/2026), com o
    escopo **amplo**: a prospecção procura "empresas e profissionais que atendem com hora marcada, como clínicas,
    consultórios e salões" (resumo e seções 2, 3, 3.1, 5 e 12, o subtítulo da página e o teste de balanceamento). O
    prompt da IA da prospecção usa o mesmo escopo;
  - a prospecção **não usa a base de pacientes das clínicas** (a RXSync é operadora desses dados e não pode usá-los para
    fim próprio): nenhuma função `rx_prosp_*` ou `rx_central_prosp*` e nenhum nó dos workflows 50 a 54 cita uma tabela de
    pacientes (o `verificar.mjs` confere);
  - toda promessa da v10 é trava no banco, e as que faltavam entraram no `sql/034`:
    - **órgãos públicos**: lista fixa (`rx_prosp_orgao_publico`, nome e categoria do Maps), conferida em toda busca, que a
      Central não tira; muda só por SQL;
    - **a IA nunca diz ser uma pessoa**: a resposta que diz ou dá a entender (`rx_prosp_diz_ser_pessoa`) não sai e a
      conversa passa para o Jean, com aviso só de códigos. A negação honesta ("não sou uma pessoa") passa;
    - **sinal de vida** do 52 (rodada de 15 minutos: respostas, SAIR e IA) e do 53 (rotina do dia: prazos de guarda) em
      `prosp_sinais`: sem sinal do 52 em 30 minutos ou do 53 em 48 horas, o disparo para sozinho (`rx_prosp_motor_vivo`
      dentro de `rx_prosp_disparo_liberado`);
    - **Telegram só com códigos**: o aviso de áudio, imagem ou documento diz só o tipo (a legenda e o nome do arquivo
      ficam só na conversa);
  - o texto da v10 foi ajustado onde o banco faz menos do que o rascunho dizia: dias úteis = segunda a sexta fora dos
    feriados **nacionais**; 8h–18h no horário local da região buscada (fuso do conjunto); a assistente é "programada
    para" nunca dizer que é pessoa; a seção 8 ganhou três prazos que o banco já aplicava (quem pediu para sair: 30 dias;
    quem já recebeu mensagem: 13 meses, só o resumo do número; o lead nunca abordado: 90 dias de quando foi achado);
  - o teste de balanceamento ([docs/lgpd/prospeccao-balanceamento.md](lgpd/prospeccao-balanceamento.md)) foi concluído e
    assinado pelo Jean (encarregado) em 15/10/2026, com **revisão jurídica: não feita**;
  - com as duas condições da DEC-072 cumpridas, o `sql/034` liga `prosp_politica_v10` e `prosp_balanceamento`. O
    **disparo continua desligado**: só o Jean liga, pela Central (nível 3). Os workflows 50 a 53 continuam desligados.
- **Por quê:** o Jean e o revisor pediram que nenhuma promessa da Política dependesse de configuração ou de um workflow
  ligado, e que a base de pacientes ficasse de fora de forma verificável.
- **Descartado:** escopo só de saúde, com uma lista fixa de nichos (o Jean escolheu o amplo); deixar os órgãos públicos
  nas palavras editáveis do conjunto; confiar só no prompt para a IA não dizer que é pessoa; publicar sem a conferência
  promessa por promessa.
- **Situação:** vigente; o escopo amplo foi substituído pela DEC-133 (só saúde, 22/10/2026).
- **Código antigo:** —
- **Origem:** revisão da v10 pelo Jean e pelo revisor (15/10/2026); `rxsync` #47; PR B no `rxsync-sistema`.
- **Mapa:** [marketing](mapa/marketing.md), [site](mapa/site.md), [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-084
**Prospecção ligada: workflows 50 a 54 publicados e o relógio do 54 religado, com as chaves desligadas e sem chamada de fora**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 16/10/2026.
- **Decisão:**
  - os workflows **50, 51, 52 e 53** ficam publicados (`"active": true`) e o nó "A cada 5 minutos" do **54** volta a ficar
    ativo. As chaves `prosp_busca`, `prosp_ia` e `prosp_disparo` continuam **NAO**: o Jean liga pela Central;
  - com as três chaves desligadas, nenhum workflow da prospecção chama o SerpAPI, a Evolution ou a OpenAI sozinho: a
    busca (50), o lote (51), a IA pendente (52), a classificação (53) já esperavam a chave; agora a vigia e o teste do
    token do 54 também (`rx_prosp_chaves_ligadas`, `sql/035`). Os avisos da fila vão para o 02 (Telegram, só códigos);
  - exceção de propósito: um lead que já recebeu mensagem e responde SAIR recebe a confirmação curta pela Evolution,
    com ou sem chave (DEC-073); sem disparo, não há lead nessa situação;
  - o `verificar.mjs` troca a regra do relógio (DEC-080): o relógio do 54 pode ficar ativo, mas logo depois dele só pode vir
    um nó Postgres com uma das três funções fixas (vigia, teste do token, avisos), e a vigia e o teste do token precisam
    conferir as chaves na última versão do SQL;
  - com o relógio ligado e uma chave ligada, o teste do token volta a ser feito pelo 54 antes do primeiro envio (a DEC-081
    continua valendo como segunda conferência);
  - a publicação foi simulada antes num n8n de mentira com o estado da `main` (o que recusa ligar quem chama sub-workflow
    desligado e, num segundo modo, recusa desligar sub-workflow em uso): os 5 sobem ligados e o 04 não é mexido.
- **Por quê:** fechar a parte de código: deixar o motor pronto para o Jean ligar pela Central, sem nada rodando à toa.
- **Descartado:** ligar as chaves junto; deixar o relógio do 54 desativado (os avisos ficariam na fila e um número que
  cai não pausaria os conjuntos sozinho).
- **Situação:** vigente. Substitui a parte do relógio da DEC-080.
- **Código antigo:** —
- **Origem:** pedido do Jean (16/10/2026, "PR 1: ligar a prospecção, só os workflows").
- **Mapa:** [marketing](mapa/marketing.md), [sistema](mapa/sistema.md)

### DEC-085
**Central: ação de edição sem nível é recusada**
- **Data:** 16/10/2026.
- **Decisão:** a `rx_central` recusa (`sem_nivel: true`) qualquer ação que não tenha nível em `rx_central_niveis()` e não
  esteja na lista fixa de leituras (`rx_central_leituras()`: as telas, a ficha sensível e as leituras da prospecção). Antes,
  uma edição sem nível seguia como nível 1 (sem confirmação). Uma ação nova de edição precisa de nível no SQL.
- **Por quê:** o nível é a proteção da DEC-066; esquecer o nível de uma ação nova não pode virar "sem confirmação".
- **Descartado:** tratar a ação sem nível como nível 3 (esconderia o esquecimento); conferir só no `verificar.mjs`.
- **Situação:** vigente. Completa a DEC-066.
- **Código antigo:** —
- **Origem:** pedido do Jean (16/10/2026).
- **Mapa:** [central](mapa/central.md)

### DEC-086
**Crescimento: as origens da prospecção numa linha só, "Prospecção"**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 16/10/2026.
- **Decisão:** em Análise › Crescimento (funil completo), toda origem que começa com "prospeccao" vira uma linha só,
  "Prospecção" (`rx_central_origem_grupo`). O cadastro continua com o código no `_origem` ("prospeccao PX-XXXXX"),
  usado pelo 53 para saber de qual lead veio.
- **Por quê:** ponto de atenção do mapa de marketing: uma linha por lead deixaria a contagem ilegível.
- **Descartado:** gravar só "prospeccao" no cadastro (o 53 perderia o lead).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** pedido do Jean (16/10/2026).
- **Mapa:** [central](mapa/central.md), [marketing](mapa/marketing.md)

### DEC-087
**Central: sinal de vida do 52 e do 53 e o disparo segurado**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 16/10/2026.
- **Decisão:** a tela inicial da prospecção (`prosp_inicio`, em `resultados.motor`) e os Ajustes (`config`, em
  `prosp_motor`) devolvem `rx_prosp_motor()`: quando o 52 e o 53 rodaram pela última vez, se o disparo está ligado (as
  três chaves) e se está **segurado** por falta de sinal, com quem parou e desde quando (52: 30 minutos; 53: 48 horas,
  como a DEC-083). A página mostra isso no PR do site que vem depois.
- **Por quê:** com o disparo ligado e o 52 ou o 53 parados, a Central dizia "disparo ligado" e nada saía.
- **Descartado:** avisar só no Telegram.
- **Situação:** vigente. O site mostra desde o `rxsync` #48 (16/10/2026): cartão Sinal de vida na prospecção e nos Ajustes.
- **Código antigo:** —
- **Origem:** pedido do Jean (16/10/2026).
- **Mapa:** [central](mapa/central.md), [marketing](mapa/marketing.md)

### DEC-088
**Públicos na prospecção: a busca e os contatos saem do conjunto, como no Meta Ads**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 16/10/2026.
- **Decisão:**
  - **Público** (`PB-NNNN`, `prosp_publicos`), independente da campanha: guarda a busca no Google Maps, os filtros, a
    qualificação, as redes e os concorrentes (antes no conjunto), o fuso, os créditos do SerpAPI no mês e se os contatos
    novos entram selecionados ou tirados. Salvar cria a versão N+1, como as outras camadas (DEC-070);
  - **contato** (`prosp_contatos`): um por telefone, mesmo em vários públicos. Quem nunca recebeu mensagem é apagado 90
    dias depois de **encontrado**, mesmo dentro de um público; achar de novo **não** reinicia a data (decisão 2 do plano);
  - o **conjunto** escolhe até 10 públicos do **mesmo fuso** da entrega; o público tem um fuso só e só junta cidades dele
    (opção A; o negócio de outro estado/fuso não entra). Conjunto sem público não liga;
  - o **lead** nasce quando o conjunto pega o contato para mandar mensagem (`rx_prosp_lote`). O telefone continua único
    nos leads: o mesmo contato nunca fica em dois conjuntos. No envio tudo é conferido de novo ("não contatar", clientes,
    demonstração e mini teste, órgão público, 60 dias entre campanhas, prazo e fuso);
  - só busca sozinho o público que um conjunto ativo (de campanha ativa) usa; os outros, quando o Jean pede;
  - créditos: limite por público no mês **e** um teto geral do mês (`prosp_ajustes`, 300 no começo), editável na Central
    em nível 2 (decisão 3);
  - contatos novos: opção no público; entram **tirados** sempre que um conjunto ativo usa o público (decisão 4);
  - níveis: tirar um contato é um toque; pôr de volta num público em uso, nível 2; selecionar todos, buscar e arquivar,
    nível 2; **pôr um público num conjunto ativo, nível 3** (o nome do conjunto; decisão 5); arquivar um público que um
    conjunto usa é recusado;
  - medição por público (leads, mensagens, foto do dia e relatório);
  - migração no `sql/036`: cada conjunto com busca ganha o público "<nome> (busca)" e uma versão nova sem a busca; os
    leads que nunca receberam mensagem viram contatos com a mesma data e o mesmo prazo (na fila = selecionado; para
    aprovar e descartado = tirado); nada é apagado; rodar de novo não faz nada;
  - a página antiga da Central (conjunto com busca) é recusada ao salvar.
- **Por quê:** o Jean quer o mesmo jeito do Gerenciador de Anúncios da Meta: o público é reaproveitado entre campanhas e
  conjuntos, e dá para ver e tirar contatos antes de receberem mensagem.
- **Descartado:** público com vários fusos, e o conjunto entregando em cada fuso (opção B); reiniciar os 90 dias ao
  achar de novo; tabela própria para a lista de públicos do conjunto (fica na versão do conjunto).
- **Situação:** vigente (completada pela DEC-124). Banco e workflows no `sql/036` (#127); a aba Públicos da Central desde o `rxsync` #49 (16/10/2026). Não muda
  a DEC-072 (as travas valem igual), a DEC-076 e a DEC-082 (a medição ganha o público) nem a DEC-083 (os dados e o canal
  são os mesmos: o teste de balanceamento só ganha uma linha de revisão, sem assinatura nova, decisão 6).
- **Código antigo:** —
- **Origem:** pedido do Jean e plano "Plano: Públicos na prospecção", aprovado pelo Jean e pelo revisor (16/10/2026).
- **Mapa:** [marketing](mapa/marketing.md), [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-089
**Demonstração: Pacote V1 pós-reunião na página do escopo, sem mudar o escopo**
- **Data:** 16/10/2026.
- **Decisão:**
  - a página "Escopo do projeto" da demonstração do antigo cliente Enterprise ganha o botão "Aplicar Pacote V1 · pós-reunião", visível a
    todos os usuários: deixa todos os itens em "incluir" e os 41 do pacote em "tirar" (caixinhas e anotações ficam), com o
    motivo de cada corte, um aviso no topo ("com ajustes" quando ele muda alguma marcação) e o pacote no resumo copiado,
    no resumo em PDF e no "Salvar e enviar". "Limpar marcações" volta ao escopo completo;
  - o pacote é uma sugestão aplicada por cima: numeração, preços, lotes e a versão do escopo (8) não mudam. A lista e os
    motivos vêm do projeto Enterprise (gerador do `dados.js`, sem valores); os valores seguem a cortina de sempre;
  - o `/demo-salvar` (workflow 42) recebe o pacote dentro de `marcacoes` e de `total`, que a `demo_salvar` já guarda
    inteiros: nenhuma mudança no 42 nem no SQL.
- **Por quê:** mostrar ao antigo cliente Enterprise o pacote sugerido depois da reunião de 13/10/2026, com os valores recalculados, e
  deixar comparar com o escopo completo.
- **Descartado:** um campo `pacote` solto no envio (a `demo_salvar` não guarda campos fora dos quatro que conhece).
- **Situação:** vigente. Site no PR do `rxsync` de 16/10/2026.
- **Código antigo:** —
- **Origem:** pedido do Jean (16/10/2026).
- **Mapa:** [site](mapa/site.md)

### DEC-090
**Demonstração do antigo cliente Enterprise: nome antigo cliente Enterprise e identidade visual dele**
- **Data:** 16/10/2026.
- **Decisão:**
  - o cliente do projeto Enterprise passa a ser chamado **antigo cliente Enterprise** em todo texto atual (site, documentos do
    repositório do antigo cliente Enterprise e deste repositório). "antigo cliente Enterprise" só fica nas entradas antigas do histórico e em
    nomes técnicos que quebrariam links ou dados salvos: o repositório do antigo cliente Enterprise, a pasta
    a demonstração por link do antigo cliente Enterprise, as chaves de armazenamento, os webhooks e as tabelas `demo_*`;
  - a demonstração inteira (app do paciente, painel, home, escopo, resumo em PDF, fluxo e questionário) segue a
    identidade dos prints e do logo enviados pelo antigo cliente Enterprise: estilo padrão "AG claro" (id `clean-claro`) e "AG escuro"
    (id `clean-escuro`), com Couro e Cyber como opção. Logo em `demonstração por link do antigo cliente Enterprise/comum/marca/` e ilustrações próprias em
    SVG em `comum/ilustracoes.js` (os desenhos dos prints não foram copiados);
  - o app do paciente passa a ter 3 abas (Início, Evolução e Equipe); Picadinha e Perfil abrem pelo Início. As regras
    fixas continuam: o app não calcula dose, o paciente registra só o peso, e os contatos levam ao WhatsApp da clínica
    por área;
  - nada muda no n8n nem no banco: o workflow 42 e as tabelas `demo_*` recebem os mesmos dados.
- **Por quê:** pedido do antigo cliente Enterprise, para o sistema ficar com a cara da marca dele.
- **Descartado:** renomear o repositório e a pasta do site (quebraria links e marcações salvas).
- **Situação:** vigente. Site no PR do `rxsync` de 16/10/2026; documentos no PR do repositório do antigo cliente Enterprise.
- **Código antigo:** —
- **Origem:** pedido do antigo cliente Enterprise, repassado pelo Jean (16/10/2026).
- **Mapa:** [site](mapa/site.md)

### DEC-096
**Prompt da prospecção inteiro: ver, editar o texto da campanha, testar a conversa e trava de preço**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 17/10/2026.
- **Decisão:**
  - o prompt passa a ser montado em partes (`sql/041`): a **parte editável** (nesta ordem: o prompt próprio do anúncio,
    o **texto inteiro da campanha** `ia.prompt_texto`, que é novo, ou o texto montado pelos campos) mais as **regras que
    nunca mudam** (Política v10). Para quem não mexeu, o texto é o mesmo, letra por letra (o resumo SHA não muda e a
    medição por versão continua);
  - **"Ver prompt completo"** na campanha e no anúncio (`prosp_prompt_ver`): o texto exato que vai para a OpenAI, com as
    regras fixas marcadas e travadas, o modelo da 2ª mensagem ("Dados do contato", com marcas no lugar dos dados), o
    modelo e a memória. Sem dado de lead. A conversa do lead mostra o prompt que cada resposta usou
    (`prosp_prompt_texto`, pelo `prompt_id`);
  - **editar o texto inteiro** na campanha, com versões imutáveis e antes/depois (DEC-070), no nível da DEC-078 (1 em
    rascunho, **2 numa campanha ativa**). As regras fixas ficam fora do alcance da página (o banco põe sempre). O texto
    da campanha e o prompt do anúncio não podem citar valor em reais nem link fora do `rxsync.com.br`;
  - **"Testar conversa"** (`prosp_simular`, nível 1, chave `editar_prospeccao`, funciona com a IA desligada): o 04 chama o
    workflow 52 como sub-workflow só com o número do pedido (`prosp_simulacoes`, apagado ao responder ou em 1 hora); a
    montagem do pedido (`rx_prosp_ia_pedido`) e a limpeza da resposta (`rx_prosp_ia_limpar`) são **as mesmas** da
    resposta de verdade. Sem WhatsApp, sem lead, sem gravar a conversa. Até **100 respostas por dia** e 15 mensagens do
    contato por conversa;
  - **trava de preço:** a resposta da IA que cita valor em reais fora dos preços oficiais (`rx_preco_oficial`) **não
    sai**; a conversa passa para o Jean, como a que diz ser pessoa (DEC-083). No "Testar conversa", aparece "seria
    barrada (preço)".
- **Por quê:** o Jean quer ver e afiar o prompt inteiro antes de ligar o disparo; o simulador é o único jeito de testar
  antes de existir conversa real.
- **Descartado:** editar as regras fixas pela Central (são promessas da Política v10); um simulador com montagem própria
  (poderia divergir da resposta de verdade); nível 3 para mudar o texto da campanha ativa.
- **Situação:** vigente, substituída em parte pela DEC-211 (sai o prompt próprio do anúncio; ver e testar o prompt ficam na página Prompt da IA) (completada pela DEC-098, "Sugerir melhorias", e pela DEC-110, a implantação no prompt). Completa a DEC-075 (prompt do banco versionado). A IA analista ("Sugerir melhorias", a fase 2
  da DEC-076) vem no Lote C, com a Política nova.
- **Código antigo:** —
- **Origem:** plano de login revisado pelo Claude do chat e aprovado pelo Jean, 17/10/2026 (Tarefa 3, itens a, b e c;
  respostas 10, 11 e 13).
- **Mapa:** [marketing](mapa/marketing.md), [central](mapa/central.md), [banco](mapa/banco.md)


### DEC-098
**Revisar conversas e "Sugerir melhorias" da prospecção, com a chave travada até o balanceamento assinado**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 18/10/2026.
- **Decisão:**
  - **"Revisar conversas"** (Central › Marketing, `prosp_conversas`, leitura): as conversas que o contato respondeu, com
    filtros por resultado (recusou, saiu, com você, cadastrou, parou = respondeu e ficou 7 dias sem mensagem), campanha,
    conjunto, anúncio, período (7, 30 ou 90 dias) e versão do prompt. Cada conversa aparece inteira, com o resultado. O
    telefone nunca vai para a página (o `verificar.mjs` confere);
  - **"Sugerir melhorias"** (`prosp_sugerir`, nível 2, chave `editar_prospeccao`): as N últimas conversas encerradas do
    filtro (10 por padrão, no máximo 20) vão para a IA **limpas** (`rx_prosp_texto_sem_dados`: o nome do negócio vira
    `[negócio]`; telefones e sequências de 8 dígitos ou mais, `[número]`; e-mails, `[e-mail]`; links, `[link]`; o código
    do contato, `[código]`) e sem o nome, o telefone, o código, o nicho ou a cidade do contato: só o texto e o resultado
    de cada conversa, com a parte editável do prompt da campanha e as regras fixas como contexto. A IA devolve o
    diagnóstico, até 8 sugestões (onde, antes, depois, por quê) e o texto novo. O 04 chama o 53 como sub-workflow só com
    o número do pedido (como o 52 no "Testar conversa", DEC-096);
  - **nada muda sozinho:** "Usar este texto" abre o editor da campanha com o texto novo; o Jean revisa e salva, e isso
    vira uma versão nova (DEC-070), no nível de sempre (DEC-078). O texto novo passa pela mesma conferência do editor (sem
    valor em reais, só links do `rxsync.com.br`); se não passar, a tela avisa;
  - **nada da sugestão fica guardado:** o pedido (`prosp_sugestoes_pedidos`) sai do banco quando o 53 responde (ou em 1
    hora); fica só a contagem no registro da Central e o consumo de tokens na campanha, sem texto. No máximo 20 pedidos
    por dia;
  - **chave travada:** "Sugerir melhorias" só funciona com `prosp_politica_sugestoes = SIM`, chave que só muda por SQL
    (DEC-057), como a `prosp_politica_v10` (DEC-072). Entra em `NAO`. A Política v13 já cobre (seção 3.1 e a linha da
    OpenAI); falta a revisão do teste de balanceamento (`docs/lgpd/prospeccao-balanceamento.md`, revisão de 18/10/2026)
    assinada pelo Jean. Depois disso, um SQL pequeno liga a chave. "Revisar conversas" não depende dela.
- **Por quê:** o Jean quer ver as conversas e afiar o prompt com elas (Tarefa 3d do plano de login). A análise usa só o
  mínimo, e quem decide é sempre o Jean.
- **Descartado:** guardar as sugestões (o balanceamento diz que só se guarda o que o Jean aprova); aplicar a sugestão
  direto, sem passar pelo editor; mandar o nicho e a cidade (não melhoram a sugestão e ajudariam a identificar o negócio);
  ligar já, antes da revisão assinada; revisão jurídica (o Jean dispensou, resposta 12 do plano).
- **Situação:** vigente, substituída em parte pela DEC-211 (o "Sugerir melhorias" sai). Completa a DEC-076 (a "IA analista" da fase 2, agora sob demanda) e a DEC-096.
- **Código antigo:** —
- **Origem:** plano de login revisado pelo Claude do chat e aprovado pelo Jean, 17/10/2026 (Tarefa 3d; resposta 12), e o
  Lote C, 18/10/2026.
- **Mapa:** [marketing](mapa/marketing.md), [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-110
**Prompt da prospecção com a implantação de R$ 999 e a regra do teste grátis**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 20/10/2026.
- **Decisão:**
  - as regras que nunca mudam do prompt da prospecção (`rx_prosp_regras_fixas`, `sql/049`) passam a dizer a
    implantação do plano mensal (R$ 999, lida de `rx_taxa_implantacao()`, uma vez só; quem começa pelo teste só paga se
    continuar, junto com a primeira mensalidade; no anual não há) e a regra do teste (7 dias, sem cartão, contados a
    partir do go-live; nada é cobrado sem o cliente confirmar), e mandam citar a implantação junto do preço mensal;
  - o texto muda para todas as campanhas: o resumo (sha) do prompt muda e as respostas novas gravam o prompt novo em
    `prosp_prompts`. As versões das campanhas e dos anúncios não mudam.
- **Por quê:** a auditoria da página inicial (20/10/2026, achado L-06) viu que a IA só conhecia as mensalidades: o lead
  conversava sobre R$ 299 e encontrava "+ R$ 999" no site. A trava de preço já aceitava os R$ 999 desde o `sql/042`.
- **Descartado:** deixar a implantação só para o site; escrever o valor fixo no prompt (o preço fica só na tabela
  `precos`, DEC-048).
- **Situação:** vigente. Completa a DEC-096. (Atualizado no pente fino da camada 7: desde o `sql/083`, DEC-182, as regras fixas ensinam a Implantação completa opcional, nos planos mensal e anual.)
- **Código antigo:** —
- **Origem:** decisão do Jean de 20/10/2026 sobre a auditoria da página inicial.
- **Mapa:** [marketing](mapa/marketing.md)

## Pagamento das consultas

### DEC-091
**Link de pagamento fixo, marcação de "paga" e filtro de não pagas**
- **Data:** 16/10/2026.
- **Decisão:**
  - a IA (workflow 10) manda o link de pagamento da consulta logo **depois** de responder, numa mensagem própria, para
    as consultas que ela marcou na conversa (inclusive pelo aceite de uma vaga). O link e o texto vêm do banco
    (`rx_pagamento_a_enviar`), nunca do modelo; o texto é fixo (dia, hora, link) e a clínica pode pôr uma frase junto
    (`pagamento_texto`, até 300 letras, sem link);
  - vale para **todos os planos**, desligado por padrão (`func_pagamento_link`, DEC-012). Há um link geral da clínica e,
    por cima, um link por tipo de consulta (`tipos_consulta.link_pagamento`) e o liga/desliga por médico "paciente paga
    no consultório" (`funcoes_medico`, função `paga_consultorio`; sem linha = manda o link). Tipo e médico só valem no
    **modo médicos** (`rx_modo_medicos`): no Essencial sem liberação de médicos e com o Reservio ligado, vale só o link
    geral. Nenhuma regra olha o nome do plano (DEC-063). A regra fica num lugar só, a `rx_pagamento_link` (`sql/037`);
  - a consulta ganha a marcação "paga" (`pago_em`, `pago_origem`), feita pela secretária no painel (`agenda_pago`), e o
    filtro "Só as não pagas". **Nada cancela sozinho**; a RXSync não confere o pagamento feito pelo link fixo;
  - o lembrete (workflow 11) leva o link da consulta ainda não paga só se a clínica ligar "mandar também no lembrete"
    (`pagamento_no_lembrete`, desligado). É o único caminho do link para consulta marcada fora da conversa (painel,
    Reservio, importação);
  - remarcação pela IA (cria a nova e cancela a antiga): a nova herda o "paga" (`pago_origem = 'remarcada'`) só com o
    mesmo `paciente_id`, a antiga cancelada pela IA na mesma conversa nos últimos 30 minutos e **exatamente um**
    candidato de cada lado (`rx_pagamento_herdar`); senão, fica para a secretária. A ferramenta de remarcar (#85) fica
    fora deste pacote;
  - "paga" não entra na API nem nos avisos do Enterprise, por enquanto;
  - a mensagem do link conta 1 mensagem enviada na franquia e só é marcada como enviada quando o Chatwoot a aceita.
- **Por quê:** pedido de uma clínica do Essencial (clínica CLI-904): a secretária gerava à mão um link da maquininha para
  cada paciente.
- **Descartado:** o link dentro da resposta da IA (o modelo poderia mudar o endereço); mandar o link para consultas
  marcadas por fora sem a clínica pedir; cancelar sozinho consulta não paga.
- **Situação:** vigente. Pacote "pagamento, agenda e exclusão" (PR 1 de 4; o Asaas da clínica vem no PR 2). Em 18/10/2026,
  a DEC-099 abriu um segundo caminho para a consulta marcada fora da conversa: a equipe pede o envio na hora (painel ou
  assistente do dono); o lembrete continua como estava.
- **Código antigo:** —
- **Origem:** decisões do Jean de 16/10/2026 (itens A, 1, 2, 3 e 6 do plano do pacote e ajuste C).
- **Mapa:** [atendimento](mapa/atendimento.md), [painel](mapa/painel.md), [planos](mapa/planos.md), [banco](mapa/banco.md)

### DEC-092
**Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31**
- **Data:** 16/10/2026.
- **Decisão:**
  - a clínica pode conectar a conta Asaas **dela** no painel (Agenda › Horários › Pagamento), em qualquer plano. Com o
    Asaas conectado e a consulta com valor (o do tipo, no modo médicos, senão o valor padrão da clínica), a IA manda um
    **link de pagamento do Asaas por consulta**, criado na hora pelo workflow novo **32 - Financeiro - Pagamento das
    consultas**; sem Asaas ou sem valor, vale o link fixo da DEC-091;
  - é **link de pagamento**, não cobrança com cliente: o Asaas exige CPF para criar cliente, e a RXSync não pede CPF ao
    paciente (resposta 4 do Jean). O link leva só valor, data e o código da consulta (`externalReference = rx-ag-<id>`);
    o paciente preenche os dados dele na página do Asaas. O aviso de pagamento traz `payment.paymentLink`, e é por ele
    que a consulta é achada;
  - a chave da API fica **cifrada** (`pgp_sym_encrypt` com a mesma `chave_integracao` do Reservio) em
    `integracoes_pagamento`, nunca volta ao navegador e só é lida pelo 32, que **não guarda execuções**. O ambiente
    (produção ou sandbox) sai do começo da chave e só aparece como informação na tela: o código é o mesmo;
  - o 32 fala com o Asaas num nó só ("Falar com o Asaas"), com uma **lista fechada** de endereços: criar e desativar link
    de pagamento, ler uma cobrança, criar e apagar o aviso (webhook) e ler o nome da conta. Nada que mova dinheiro
    (ajuste A do Jean). Da resposta do Asaas só seguem os campos necessários (o CPF/CNPJ da conta não passa adiante);
  - o aviso do Asaas chega em `/asaas-clinica?c=<código público sorteado>` com o token sorteado na conexão, conferido
    pelo resumo sha256 guardado no banco. Aviso que não é de pagamento de um link criado pela RXSync é **descartado sem
    gravar** e responde 200 (ajuste B). Antes de marcar a consulta como paga (`pago_origem = 'asaas'`, a mesma marcação
    da secretária), o 32 **relê o pagamento no Asaas**; valor menor que o cobrado não marca; estorno desmarca (só se a
    origem era o Asaas). Nada cancela sozinho;
  - a cada 15 minutos o 32 desativa os links de consulta cancelada, paga por outro meio ou que já começou, e cria antes
    o link das consultas das próximas 75 horas que vão receber lembrete com link;
  - na remarcação pela IA, o link pago passa para a consulta nova (regras da DEC-091, ajuste C);
  - **não se mistura com o Asaas da RXSync** (workflows 30 e 31): o `verificar.mjs` recusa o 30 e o 31 citando as
    tabelas do Asaas da clínica, e qualquer workflow que não seja o 32 lendo a chave;
  - conectar exige o "li e concordo" dos **Termos v4** (Anexo II, item 9.2 novo: o Asaas da clínica é contratado e
    controlado por ela e não é suboperador da RXSync). O aceite fica em `aceites_documentos` (tabela nova, imutável),
    para quem já é cliente poder usar antes dos 30 dias da cláusula 20.2. **Diferença do pedido:** o Jean pediu o aceite
    em `aceites_registro`, mas ela guarda a cópia fixa do aceite da contratação, uma linha por clínica e imutável
    (DEC-065); por isso a tabela nova, com a mesma trava;
  - `rx_clinica_apagar` passa a apagar a chave e os links; o aviso criado no Asaas da clínica fica lá, mas sem a chave e
    a linha os avisos são recusados pelo token.
- **Por quê:** a cliente quer que o pagamento seja conferido sozinho, consulta por consulta, sem a secretária casar o
  pagamento pelo nome de quem pagou.
- **Descartado:** cobrança com cliente no Asaas (exige o CPF do paciente); o link fixo casado pelo nome; usar a
  credencial ou os workflows do Asaas da RXSync; mandar a chave ao chat para testar (o Jean conecta a chave sandbox pelo
  painel depois da publicação; os testes daqui são simulados).
- **Situação:** vigente. Pacote "pagamento, agenda e exclusão" (PR 2 de 4).
- **Código antigo:** —
- **Origem:** decisões do Jean de 16/10/2026 (item B e respostas 4, 5, 11 e 12; ajustes A, B e C).
- **Mapa:** [financeiro](mapa/financeiro.md), [atendimento](mapa/atendimento.md), [painel](mapa/painel.md), [planos](mapa/planos.md), [banco](mapa/banco.md), [site](mapa/site.md)

### DEC-093
**Importação da agenda por planilha, no molde da DEC-040**
- **Data:** 16/10/2026.
- **Decisão:**
  - a clínica importa a agenda de qualquer sistema (Reservio, iClinic, planilha própria) em Agenda › Importar agenda,
    em **todos os planos**. Entram consultas passadas, atuais e futuras, o que a clínica quiser;
  - molde da DEC-040: o arquivo é lido no aparelho e a clínica escolhe as colunas; só saem do aparelho data, hora, fim
    ou duração, nome, telefone, serviço, médico e tipo (escolhidos no aparelho, só no modo médicos), código no sistema
    de origem, cancelada e paga. **Nada clínico**: anotações e observações do outro sistema não entram, e o 24 só passa
    à função a lista fechada de colunas (o `verificar.mjs` confere). Prévia antes de gravar, lotes de até 500 linhas,
    sem duplicar (mesmo início e mesmo telefone, ou o mesmo código de origem) e **desfazer em até 7 dias** (só o que
    ninguém mexeu depois; os pacientes criados saem pela regra da DEC-040);
  - o paciente é ligado por `rx_paciente_achar_criar`; os criados ficam numa importação de pacientes de origem `agenda`;
  - horário em **conflito** com outra consulta fica fora e entra no relatório (CSV gerado no aparelho, com o motivo de
    cada linha);
  - consulta **futura cancelada fica fora**; consulta **passada cancelada entra como histórico**, já tratada para a
    fila de espera (o workflow 11 só oferece vaga de consulta cancelada com mais de 2 horas pela frente; conferido, e
    a importação ainda marca `vaga_tratada`) (ajuste E);
  - **lembretes das futuras importadas:** a clínica escolhe na tela da importação, começando desligado
    (`agendamentos.lembrete_desligado`; o 11 respeita). A prévia mostra quantos pacientes receberiam lembrete se a opção
    for ligada (ajuste E);
  - as importadas ficam **fora de Resultados**: não contam como marcadas no período, e as que já tinham passado na
    importação ficam fora dos números por data (resposta 7);
  - as passadas importadas **contam para o workflow 14** (aviso de retorno e convite). A importação **não muda a
    DEC-027** (só recebe mensagem de relacionamento quem já conversou com a clínica) e o `relac_limite_dia` continua
    valendo;
  - a importação **não gera avisos de eventos** do Enterprise (o gatilho `rx_aviso_agenda` ignora a consulta que entra
    por importação; o que mudar depois avisa normalmente) e nunca é enviada ao Reservio (o 12 só envia o que a IA marcou);
  - **com o Reservio conectado** (resposta 13): a coluna "código no sistema de origem" é opcional. Sem ela, as futuras
    não são recusadas: a prévia avisa do risco de duplicar, e o **workflow 12 não cria** a consulta quando a RXSync já tem
    uma com o mesmo início e o mesmo telefone. Com o código e o sistema de origem "Reservio", a consulta importada fica
    ligada à reserva e o 12 a atualiza no lugar.
- **Por quê:** a cliente quer migrar a agenda do Reservio para a RXSync; a importação é genérica para servir a qualquer
  sistema.
- **Descartado:** depender do formato de um sistema; recusar as futuras sem código com o Reservio conectado; mandar
  lembrete das importadas sem a clínica escolher.
- **Situação:** vigente. Pacote "pagamento, agenda e exclusão" (PR 3 de 4). O ponto em aberto (a consulta importada sem
  código que o 12 deixou de criar não acompanhava um cancelamento feito depois no Reservio) fechou na DEC-116.
- **Código antigo:** —
- **Origem:** decisões do Jean de 16/10/2026 (item C e respostas 7 e 13; ajuste E).
- **Mapa:** [painel](mapa/painel.md), [atendimento](mapa/atendimento.md), [banco](mapa/banco.md), [site](mapa/site.md)

### DEC-099
**Link de pagamento para a consulta marcada pela equipe, só quando ela pede**
- **Data:** 18/10/2026.
- **Decisão:**
  - **painel, nova consulta** (`agenda_criar` do workflow 24): opção "Enviar link de pagamento ao paciente",
    **desmarcada por padrão**. Só aparece com `func_pagamento_link` ligado e quando o médico escolhido não está como "paga
    no consultório"; nunca no bloqueio;
  - **painel, consulta já marcada:** botão "Enviar link agora" (`agenda_pagamento_enviar`, ação nova do 24) enquanto
    `pagamento_link_enviado_em` estiver vazio e a consulta não estiver paga nem cancelada;
  - **assistente do dono** (workflow 13): ao marcar a consulta, junto com o "Confirma?", pergunta se quer mandar o link;
    `enviar_link` só vai ao painel com o sim. A resposta da ferramenta diz se o link foi ou por que não foi;
  - **as mesmas regras do workflow 10** (DEC-091 e DEC-092), decididas no banco pela `rx_pagamento_equipe` (`sql/044`),
    que usa a mesma `rx_pagamento_dados`: o link do tipo ou o geral; o do Asaas da clínica quando ela conectou e a consulta
    tem valor (o 24 pede o link ao workflow 32, que passa a aceitar o 24 além do 10, e relê no banco); o texto fixo
    montado no banco, igual ao do 10 (`rx_pagamento_mensagem`: dia, hora, link, o valor só no Asaas e a frase da clínica);
    marca `pagamento_link_enviado_em` **só se o Chatwoot aceitar** e conta 1 mensagem na franquia
    (`rx_pagamento_equipe_marcar`). Nada do texto ou do link vem da página;
  - **paciente sem conversa no WhatsApp:** o 24 procura o contato pelo telefone (DDD + 8 finais) e a conversa mais nova
    na caixa do WhatsApp da clínica, como o lembrete do workflow 11, e guarda a conversa achada na consulta. Se não achar,
    nada sai e a tela avisa que não deu para enviar;
  - **trava contra envio duplo:** antes de mandar, o banco reserva o envio num UPDATE só
    (`agendamentos.pagamento_link_reservado_em`): só consegue se o link não foi enviado e não há reserva, ou se a reserva
    tem mais de 2 minutos (pedido que caiu no meio). O segundo pedido recebe "O link desta consulta já está sendo
    enviado." Se o WhatsApp não aceitar, a reserva é limpa e dá para tentar de novo na hora;
  - a consulta continua criada mesmo quando o link não vai; o resultado volta em `pagamento: {enviado, mensagem}`;
  - **a importação da agenda** (DEC-093) continua sem envio na hora; a API do Enterprise (origem `api`) não manda link;
  - o lembrete (workflow 11, `pagamento_no_lembrete`) não muda: consulta que já recebeu o link pela equipe segue a regra
    de hoje do lembrete.
- **Por quê:** a secretária marca consultas pelo painel (telefone, balcão) e queria mandar o link sem copiar e colar,
  com o mesmo texto e o mesmo controle do link que a IA manda.
- **Descartado:** mandar sempre (o padrão é desmarcado: a clínica decide consulta por consulta); mandar na importação;
  deixar o assistente do dono escrever o link (vem sempre do banco); abrir conversa nova no WhatsApp quando o paciente
  nunca escreveu (fica o aviso na tela).
- **Situação:** vigente. Completa a DEC-091 (o lembrete deixa de ser o único caminho do link para consulta marcada fora
  da conversa) e a DEC-092 (o 32 passa a aceitar o 24).
- **Código antigo:** —
- **Origem:** pedido do Jean de 18/10/2026 (link de pagamento para a consulta marcada pela equipe).
- **Mapa:** [painel](mapa/painel.md), [atendimento](mapa/atendimento.md), [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-103
**Botão "Agenda por médico": o modo médicos só liga com ele; quem já usava foi ligado**
- **Data:** 18/10/2026.
- **Decisão:**
  - o botão `func_medicos` ("Agenda por médico") entra em Funções da assistente no painel, só no Gestão e **desligado
    por padrão**. A `rx_modo_medicos` passa a exigir `func_medicos = 'SIM'`, além do recurso "medicos", de um médico
    ativo e do Reservio desligado (`sql/047`);
  - no mesmo SQL, antes da troca, o botão foi ligado para as clínicas com o recurso "medicos" e pelo menos um médico
    ativo, para nada mudar para elas (inclusive as com Reservio, em que o modo continua pausado como antes);
  - no bloco Médicos (Agenda › Horários), um aviso diz quando há médico cadastrado com o botão desligado.
- **Por quê:** cadastrar um médico "só para testar" mudava a agenda da IA na hora, contra a regra "função nova entra
  desligada" (DEC-012); a coluna existia desde o `sql/010`, mas nada a lia.
- **Descartado:** aceitar o comportamento de antes e tirar `func_medicos` do 24 e do 26 (opção b da #77).
- **Situação:** vigente. No painel novo (DEC-156), a chave fica no alto de Agenda › Horários › Médicos e tipos (e aparece em Assistente › O que ela faz).
- **Código antigo:** #77.
- **Origem:** decisão do Jean de 18/10/2026 (opção a da #77).
- **Mapa:** [painel](mapa/painel.md), [atendimento](mapa/atendimento.md), [planos](mapa/planos.md), [banco](mapa/banco.md)

### DEC-104
**A IA dos pacientes remarca a mesma consulta (remarcar_agendamento)**
- **Data:** 18/10/2026.
- **Decisão:**
  - o workflow 10 ganha a ferramenta `remarcar_agendamento`, que chama a `rx_agenda_remarcar` (`sql/047`): muda o
    horário da **mesma** consulta, sem cancelar e criar outra;
  - confere o botão Agendamento, o feriado, a grade (a do médico no modo médicos) e o conflito como o
    `criar_agendamento`; o médico e o tipo continuam os da consulta (com tipo, o fim sai da duração dele);
  - mantém o pagamento (`pago_em`) e o link já enviado (`pagamento_link_enviado_em`); zera os lembretes enviados e a
    presença confirmada (eram do horário antigo); o aviso "remarcou" (Enterprise) sai pelo gatilho de sempre;
  - não remarca consulta que já passou, consulta ligada ao Reservio (a mudança não iria para lá) nem quando acha mais
    de uma consulta no mesmo horário: nesses casos a IA segue o caminho de antes (criar e depois cancelar) ou confirma
    com a pessoa;
  - o roteiro do prompt troca "crie o novo e só depois cancele o antigo" pela ferramenta nova.
- **Por quê:** cancelar e criar outra perdia o pagamento (só voltava pela herança de 30 minutos, DEC-091), gerava os
  avisos "cancelou" e "agendou" no lugar de "remarcou" e não zerava os lembretes.
- **Descartado:** continuar com cancelar + criar; mexer no Reservio por aqui.
- **Situação:** vigente (completada pela DEC-122: só a consulta desta conversa ou deste número, com as regras da grade no banco). Com o Reservio conectado, substituída em parte pela DEC-173: a assistente remarca pelo `remarcar_reservio` (reserva nova lá; a antiga vira pendência), e o `remarcar_agendamento` responde "reservio". A vaga do horário antigo não é oferecida à fila de espera (o 11 só oferece vaga de consulta
  cancelada), como já acontece quando a equipe muda o horário pelo painel.
- **Código antigo:** #85.
- **Origem:** decisão do Jean de 18/10/2026 (#85).
- **Mapa:** [atendimento](mapa/atendimento.md), [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-105
**Exclusões do titular ficam no fim do contrato; data do aceite num formato só; vaga da fila limpa**
- **Data:** 18/10/2026.
- **Decisão:**
  - `rx_clinica_apagar` deixa de apagar `pacientes_exclusoes` (`sql/047`): fica a prova de que o pedido do titular
    foi atendido, só com o código do paciente, a data e a origem (nada que identifique a pessoa);
  - `data_aceite` do cadastro passa a ser gravada pelo workflow 20 como `AAAA-MM-DD HH:MM:SS` (horário de Brasília),
    como as outras datas; o `sql/047` converteu as linhas antigas (`dd/mm/aaaa, hh:mm:ss`); o 30 e a
    `rx_cobrar_agora_pode` aceitam os dois; os e-mails e o Telegram do 20 mostram `dd/mm/aaaa às hh:mm`;
  - o workflow 11 limpa `vaga_medico_id` e `vaga_tipo_id` ao expirar a oferta e ao devolver à fila, como o
    `recusar_vaga` do 10;
  - chaves estrangeiras ficam fora por enquanto (exigem limpar órfãos antes; anotado na #86).
- **Por quê:** LGPD (prova do atendimento ao titular depois do fim do contrato); código novo errava ao ler a data em
  dois formatos; os três caminhos da fila faziam coisas diferentes.
- **Descartado:** apagar as exclusões como antes; migrar as datas para o tipo data (DEC-045 continua).
- **Situação:** vigente. Muda a DEC-038 só na parte das exclusões.
- **Código antigo:** #86.
- **Origem:** decisão do Jean de 18/10/2026 (#86).
- **Mapa:** [banco](mapa/banco.md), [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md), [atendimento](mapa/atendimento.md)

### DEC-106
**Aplicar SQL só da Action da main (prova OIDC do GitHub); aviso a cada token errado**
- **Data:** 18/10/2026.
- **Decisão:**
  - o `/webhook/aplicar-sql` (workflow 00) só aplica SQL com o `DEPLOY_TOKEN` certo **e** a prova do GitHub (token OIDC
    no cabeçalho `X-GitHub-OIDC`) de que o pedido vem da Action "Publicar no banco e no n8n" (`publicar.yml`) rodando
    na `main` deste repositório. O nó "Conferir origem" confere a assinatura com as chaves públicas do GitHub, o
    emissor, o destino (`rxsync-aplicar-sql`), o prazo, o repositório, o ramo e a Action. O `aplicar_sql.mjs` pede a
    prova (`permissions: id-token: write`). Sem credencial nova: nada disso é segredo;
  - arquivo já aplicado continua sem rodar de novo (`deploy_sql`, como antes);
  - todo pedido recusado (token errado, sem prova, fora da main, outro repositório ou outra Action, assinatura falsa)
    não roda nada, responde 403 e avisa no Telegram (Alertas), sem o token nem o SQL;
  - o `/notificar-github` (workflow 02) também avisa no Telegram a cada token errado;
  - o `DEPLOY_TOKEN` não foi trocado agora (passo manual do Jean, anotado na #95), e o `aplicar-sql` e o
    `notificar-github` ainda usam o mesmo token.
- **Por quê:** o `aplicar-sql` roda qualquer SQL no banco de produção; com o token sozinho, quem o tivesse teria o banco
  inteiro, sem ninguém saber.
- **Descartado:** conferir o arquivo na API do GitHub pelo n8n (precisaria de credencial nova); restringir por IP no
  proxy (passo manual no servidor).
- **Situação:** vigente. A conferência da assinatura passou para o Web Crypto, com o caminho de reserva da DEC-108.
- **Código antigo:** #95.
- **Origem:** decisão do Jean de 18/10/2026 (#95, itens 2a e 2b).
- **Mapa:** [sistema](mapa/sistema.md)

### DEC-107
**Termos novos para quem já é cliente: aceite no painel, com data e IP**
- **Data:** 18/10/2026.
- **Decisão:** o caminho para as próximas versões dos Termos é o da v5 (DEC-097), que já registra o aceite explícito na
  criação da senha do painel em `aceites_documentos` (documento, versão, onde, IP, navegador e data; a tabela não aceita
  edição nem exclusão). Para uma versão nova (ex.: v6):
  1. PR no `rxsync` com `termos/AAAA-MM-v6.html` e os links trocados (o `verificar_site.mjs` avisa página que ainda
     cita a versão antiga), mais o texto do e-mail aos clientes (DEC-047);
  2. e-mail a todas as clínicas com 30 dias de antecedência (cláusula 20.2), com o que muda e o link;
  3. SQL novo que troca a versão exigida (hoje `2026-10-v5`, escrita na função de criar a senha, `sql/042`) e faz o
     painel mostrar, na entrada, "Termos atualizados" com o "li e concordo" para quem ainda não tem o aceite daquela
     versão em `aceites_documentos` (contexto `painel_nova_versao`, com IP e navegador);
  4. quem não aceitar no prazo e continuar usando: aceite tácito da cláusula 20.4, registrado na mesma tabela
     (contexto `uso_apos_vigencia`) no primeiro uso depois da vigência; quem recusar (20.3) fala com a RXSync, que
     trata pelo cancelamento sem ônus;
  5. a versão que vale para cada clínica é a última linha dela em `aceites_documentos` (a Central mostra).
- **Por quê:** a cláusula 20 dos Termos exige aviso de 30 dias e registro do aceite; a v5 já tem o registro com data e
  IP, só faltava o caminho escrito.
- **Descartado:** coluna nova `versao_termos_vigente` no cadastro (opção a da #74): o cadastro guarda só o aceite da
  contratação; o histórico fica em `aceites_documentos`.
- **Situação:** vigente (completada pela DEC-113: a tela "Termos atualizados" entrou com os Termos v6). A tela "Termos atualizados" do item 3 é feita junto da primeira versão nova (v6).
- **Código antigo:** #74.
- **Origem:** decisão do Jean de 18/10/2026 (#74, opção b).
- **Mapa:** [painel](mapa/painel.md), [jornadas](mapa/jornadas.md)

### DEC-108
**Assinaturas no n8n pelo Web Crypto, sem require; sem ele, o 00 aceita só com o token e avisa**
- **Em parte, DEC-228** (01/12/2026): o 00 usa o `require('crypto')` (liberado pela variável no Compose do n8n); o Web Crypto fica de reserva.
- **Data:** 18/10/2026.
- **Decisão:**
  - nenhum nó Code usa `require` (o `verificar.mjs` acusa em todos). Assinaturas e resumos vão pelo Web Crypto
    (`globalThis.crypto.subtle`): o "Conferir origem" do 00 confere o JWT RS256 do GitHub (`RSASSA-PKCS1-v1_5`, SHA-256,
    chave JWK) e o "Conferir Face ID" do 04 confere o WebAuthn ES256 (ECDSA P-256, assinatura DER convertida para r||s,
    SHA-256 também pelo `subtle`);
  - **sem o Web Crypto no n8n, o 00 não trava a publicação:** aceita só com o `DEPLOY_TOKEN` (como antes do #142) e
    avisa no Telegram uma vez por dia ("prova do GitHub não conferida: Web Crypto indisponível"; a marca do dia fica em
    `estado_workflows`, `00_aviso`). O 04 segue como antes (senha + código e o aviso diário);
  - o simulador passa a recusar `require` como o n8n, e `SIMULAR_SEM_CRYPTO=1` tira o Web Crypto;
    `scripts/testar_assinaturas.mjs` roda o código dos dois nós num contexto sem `require`, com assinaturas de verdade.
- **Por quê:** a publicação do #142 parou na etapa 2 com "Module 'crypto' is disallowed" no 00: o n8n não libera o
  módulo (a variável `NODE_FUNCTION_ALLOW_BUILTIN` não chega ao executor dos nós Code). O 00 recusava todo SQL e o Face ID
  da Central estava sempre desligado.
- **Descartado:** pedir ao Jean para configurar o executor dos nós Code (passo manual); recusar todo SQL quando o Web
  Crypto faltar (travaria a publicação de novo).
- **Situação:** vigente para o 00. A parte do 04 (Face ID) saiu com a DEC-109. Completa a DEC-106.
- **Código antigo:** #95.
- **Origem:** pedido do Jean de 18/10/2026 (correção urgente da publicação do #142).
- **Mapa:** [sistema](mapa/sistema.md), [central](mapa/central.md)

### DEC-109
**Central sem Face ID: "Lembrar este aparelho" depois da senha + código, como no painel**
- **Data:** 18/10/2026.
- **Decisão:**
  - o Face ID (passkey) sai da Central inteiro: página, workflow 04 (nós "Precisa do Face ID?", "Ler chave do aparelho"
    e "Conferir Face ID") e as ações `retomar_desafio`, `aparelho_desafio` e `aparelho_ativar`. Os aparelhos com Face ID
    ativos foram desativados (`sql/048`);
  - no lugar, "Lembrar este aparelho", no mesmo esquema do painel das clínicas (`sql/042`, DEC-097): a lembrança muda a
    cada uso e o banco guarda só o SHA-256 (`central_lembrancas`); folga de 24 horas para falha de rede (só do mesmo
    tipo de aparelho, devolvendo a mesma nova); lembrança antiga usada depois é cópia (esquece e avisa); 30 dias sem uso e
    90 no máximo;
  - a entrada com senha + código no Telegram (e a senha nova) continua e já lembra o aparelho, **sem perguntar**; abrir
    a Central de novo nele entra direto;
  - o nível 3 continua pedindo a senha depois de 12 horas; "Sair" esquece este aparelho; "Sair de todos", senha nova e
    `rx_central_reiniciar` esquecem todos; aviso no Telegram só quando o IP ou o aparelho mudam;
  - no navegador, o `localStorage` só guarda a aparência e a lembrança (o `verificar_site.mjs` confere);
  - **riscos aceitos** (anotados no [mapa da Central](mapa/central.md), pontos 1 e 17): a lembrança fica no mesmo endereço
    das páginas com o Google Analytics; e a entrada pelo aparelho lembrado é um fator só, contra o texto do Anexo II,
    item 7, dos Termos, que será ajustado na próxima versão (anotado na #101).
- **Por quê:** decisão do Jean: o Face ID dependia do Web Crypto no n8n (a publicação do #142 parou pelo `crypto`) e
  pedia ativação em cada aparelho; o "Lembrar este aparelho" do painel já funciona, sem nada no n8n.
- **Descartado:** manter o Face ID pelo Web Crypto (DEC-108); perguntar "lembrar este aparelho?" a cada entrada.
- **Situação:** vigente. Substitui a DEC-095.
- **Código antigo:** —
- **Origem:** decisão do Jean de 18/10/2026.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md)

### DEC-114
**Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados"**
- **Data:** 20/10/2026.
- **Decisão:**
  - **um caminho só** (pergunta 1): Conta › Plano e pagamento › "Cancelar e excluir a conta" substitui o "Cancelar a
    assinatura". O dono pede no painel; o banco manda um link para o e-mail de entrada do dono (o do banco, nunca um da
    página). O link vale **24 horas, uma vez só**; abrir o link (página `conta-excluir.html`) só mostra o que vai
    acontecer, e **confirmar é outro pedido** (POST). "Desistir do cancelamento" continua no mensal;
  - **só o dono** pede (DEC-115). **Limites:** 3 pedidos por clínica e 3 por e-mail em 24 horas, 10 por IP em 1 hora; um
    pedido novo anula o anterior; link inventado conta como tentativa errada do IP (o bloqueio do painel, DEC-097);
  - **o que a confirmação faz** (decidido no banco na hora de confirmar, `rx_conta_exclusao_caso`):
    - **mensal no ar:** `cancelar_em` = hoje + 30 dias (cláusula 18.1); o 31 encerra e apaga os dados 15 dias depois, como
      já fazia;
    - **anual:** pedido para a equipe (cláusula 18.4), como antes;
    - **contratado sem go-live** (pergunta 3; a #73 no caso "pediu para sair"): encerra hoje (`cancelar_em` = hoje e a
      assistente desligada). A assinatura no Asaas é cancelada pela fila do 31 (em até 15 minutos) e o 31 conclui na
      rodada das 8h10. Até 7 dias do aceite, devolução integral (cláusula 4.8, a equipe estorna no Asaas); depois, a
      equipe decide caso a caso (aviso no Telegram). Dados apagados 15 dias depois;
    - **teste grátis** (pergunta 4): encerra hoje (cláusula 4.11), com o pagamento do teste em aberto cancelado pela fila
      do Asaas; o 25 apaga os dados 15 dias depois;
    - **clínica interna** (pergunta 14, DEC-020): só registra e responde "simulado"; nada é cancelado;
  - **os Termos não mudam** (pergunta 2): o painel continua sendo o lugar do pedido (cláusula 18.1) e o clique no link é
    a confirmação; o e-mail de confirmação vai para o e-mail do cadastro (cláusula 21.4);
  - **prova do pedido** (`conta_exclusoes`, pergunta 5): quem pediu, para onde foi o link, IP e navegador do pedido e da
    confirmação, o caso e as datas (o link não é guardado, só o SHA-256). Fica fora do `rx_clinica_apagar` (como a
    `pacientes_exclusoes`, DEC-105) e sai **5 anos depois do fim do contrato** (`rx_painel_limpar`, workflow 03); pedido
    nunca confirmado sai em 12 meses;
  - **"Baixar meus dados"** (pergunta 6, opção a): Conta › Baixar meus dados, só o dono, em todos os planos: a agenda
    (todas as consultas, com situação e "paga") e os pacientes, em páginas de 2.000 linhas, CSV montado no aparelho. O
    histórico de conversas continua **a pedido**, em até 15 dias do encerramento (cláusula 19.2), gerado pela equipe; a
    #67 fica aberta só para a ferramenta das conversas.
- **Por quê:** pedido da clínica CLI-904 (exclusão pelo painel) e o pacote final de 20/10/2026: confirmar por e-mail evita o
  cancelamento sem querer ou por quem não é o dono, e deixa prova do pedido.
- **Descartado:** cancelar direto no botão, como antes; mudar a cláusula 18.1 (v7 dos Termos logo depois da v6);
  exportar as conversas do Chatwoot neste pacote (opção b da pergunta 6); guardar a prova "pelo prazo do cadastro", que
  não tem fim.
- **Situação:** vigente. Completa a DEC-038 e a DEC-105. Completada pela DEC-121 (o contratado que para antes do go-live).
- **Código antigo:** —
- **Origem:** pacote final de 20/10/2026 (plano aprovado pelo Jean, perguntas 1 a 6 e 14).
- **Mapa:** [painel](mapa/painel.md), [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md), [jornadas](mapa/jornadas.md), [banco](mapa/banco.md), [site](mapa/site.md)

### DEC-115
**Equipe no painel: até 3 pessoas, e o que só o dono faz, conferido no banco**
- **Data:** 20/10/2026.
- **Decisão:**
  - **em todos os planos** (ajuste 2 do Jean; a clínica CLI-904 está no Essencial): o dono convida **até 3 pessoas** (papel
    `equipe`) em Conta › Equipe (pergunta 8). O convite é a pessoa na lista, ainda sem senha, por **7 dias**: ela cria a
    senha pelo "Criar senha" do painel, com o código no e-mail dela (o mesmo caminho do dono), e marca que leu os Termos
    (registro `termos_ciente`; não é o aceite da clínica, que é do dono). O dono remove: as sessões e os aparelhos
    lembrados dela acabam na hora;
  - **o e-mail continua único em todo o sistema** (uma pessoa, uma clínica): convite para e-mail que já entra em outra
    clínica, ou que está no cadastro de outra, é recusado;
  - **o que só o dono faz** (pergunta 7 e ajuste 1): Conta › Plano e pagamento; cancelar e excluir a conta; Equipe;
    "Baixar meus dados"; conectar ou desconectar o Asaas; o código para conectar o WhatsApp e o link de conexão; aceitar
    os Termos; e, no "Salvar", os campos de **Conta › Contato e responsável técnico** (`email`, `telefone`,
    `numero_reserva`, `resp_tecnico_*`) e de **Conta › Assistente de gestão** (`assistente_dono_ativa`,
    `dono_whatsapp`, `dono_pode_editar`, `briefing_*`): trocar o e-mail do cadastro ou o `dono_whatsapp` daria a conta à
    pessoa da equipe. O resto (agenda, pacientes, configurações da assistente, resultados, integração da agenda) a equipe
    pode;
  - **o banco recusa, não só a tela:** `rx_painel_acao_nivel` é a lista fechada das ações do painel (12, 23, 24, 29 e
    32), cada uma "todos" ou "dono" (ação fora da lista = só o dono; o `verificar.mjs` acusa ação sem classificação);
    `rx_painel_pode` decide antes da ação; `rx_painel_cadastro_gravar` recusa de novo na gravação do cadastro (o 24 não
    grava mais o cadastro direto). **Nunca pelo nome do plano** (DEC-063);
  - **registro por pessoa** (ajuste 3): cada ação do painel grava a pessoa (`usuario_id`) e o papel (dono ou equipe) no
    `painel_registro`. Pelo link antigo, o papel é dono (o link só vale antes da primeira senha do dono, e só o dono
    convida);
  - o assistente de gestão pelo WhatsApp continua só nos números autorizados (`dono_whatsapp`, que só o dono muda).
- **Por quê:** a secretária da clínica CLI-904 precisa do painel sem usar a senha do dono; a lista fechada no banco segue o
  molde dos níveis da Central (DEC-066, DEC-085).
- **Descartado:** uma pessoa em mais de uma clínica (exige escolher a clínica na entrada; fica para quando houver o
  caso); conferir só na tela; liberar a Equipe só a partir de um plano.
- **Situação:** vigente. Completa a DEC-097. Completada pela DEC-119 (o chat do painel com a sessão de quem conversa).
- **Código antigo:** —
- **Origem:** pacote final de 20/10/2026 (perguntas 7 e 8; ajustes 1 a 3 do Jean).
- **Mapa:** [painel](mapa/painel.md), [clientes](mapa/clientes.md), [banco](mapa/banco.md)

### DEC-116
**Reservio: a consulta importada fica ligada à reserva**
- **Data:** 20/10/2026.
- **Decisão:** quando o workflow 12 deixa de criar uma consulta do Reservio porque a RXSync já tem uma com o mesmo início e
  o mesmo telefone (DDD + 8) e sem código de plataforma (importada, marcada pelo painel ou pela IA), ele grava nela o
  código da reserva (`rx_agenda_ligar_reserva`, só se ainda estiver vazio; uma reserva para uma consulta). Daí em diante,
  cancelar ou remarcar no Reservio acompanha. Vale nas duas cópias do adaptador (rodada automática e "Sincronizar
  agora").
- **Por quê:** fecha o ponto em aberto da DEC-093.
- **Descartado:** criar a consulta do Reservio de novo (duplicaria); trocar o nome e o telefone da consulta pelos do
  Reservio (a consulta continua com os da RXSync).
- **Situação:** vigente. Completa a DEC-093.
- **Código antigo:** —
- **Origem:** pacote final de 20/10/2026.
- **Mapa:** [atendimento](mapa/atendimento.md), [banco](mapa/banco.md)

### DEC-117
**Site: SEO, fonte no próprio site, página inicial nova, cartões dos planos (#78) e Política v16**
- **Data:** 20/10/2026.
- **Decisão:**
  - **SEO:** título e descrição novos, dados estruturados com `SoftwareApplication`, `sitemap.xml` com as páginas
    públicas, `noindex` em `conectar.html` e `conta-excluir.html`. A meta do Search Console fica **comentada** até o
    Jean ter o código (ajuste 5);
  - **fonte no próprio site:** Figtree e Inter servidas do `rxsync.com.br` (`.woff2`), sem `fonts.googleapis.com` nem
    `fonts.gstatic.com`. Nos Termos v1 a v6 só o `<head>` muda (pergunta 9): o texto não muda e **não é versão nova**;
  - **página inicial:** a ordem e o texto da seção 3 da auditoria de 20/10/2026, com as decisões já tomadas (pergunta
    13), medida 4 semanas antes e depois;
  - **cartões dos planos (#78):** o Reservio em todos os planos (pergunta 10); "acompanhamento de orçamentos" como "em
    implantação", igual ao Anexo I (pergunta 11); o Enterprise com API, avisos de eventos e envio de mensagens, sem
    "atendimento distribuído entre unidades" e "gerente de conta" (pergunta 12);
  - **Política v16:** as fontes deixam de ir ao Google; a equipe no painel (DEC-115), a exclusão da conta pelo painel e o
    "Baixar meus dados" (DEC-114). O Jean manda o e-mail curto aos clientes junto com a Política v16 (ajuste 4);
  - página nova `conta-excluir.html` (sem Google Analytics nem chat), a do link da DEC-114.
- **Por quê:** auditoria da página inicial de 20/10/2026 e o pacote final.
- **Descartado:** tirar "acompanhamento de orçamentos" do site e manter nos Termos (criaria outra diferença); manter
  os Termos antigos com o Google Fonts.
- **Situação:** vigente; no ar desde o rxsync#66. O visual do site passou ao Âncora na DEC-156 (entrega 4: Figtree só nos títulos, Inter no resto).
- **Código antigo:** —
- **Origem:** pacote final de 20/10/2026 (perguntas 9 a 13; ajustes 4 e 5).
- **Mapa:** [site](mapa/site.md), [planos](mapa/planos.md)

### DEC-118
**Auditorias em `docs/auditorias/`, Issues por grupo e cruzamento depois de cada pacote**
- **Data:** 20/10/2026.
- **Decisão:**
  - **onde ficam:**
    - cada auditoria entra em `docs/auditorias/AAAA-MM-DD-assunto.md` como veio, sem mudança (registro histórico);
    - o `LEIA-ME.md` da pasta tem uma linha por auditoria: data, base (commits), achados, cruzamento e Issues.
    - Nada da pasta vai para o `rxsync` (público);
  - **como viram Issues:** os achados entram em Issues **por grupo** (área e correção juntas, no modelo
    `pendencia.md`), não uma Issue por achado. Cada achado mantém o seu código (F-01, A-02…) no título ou no corpo, e cada
    Issue nova entra no índice da #89. Achado que cabe numa Issue que já existe vira comentário nela;
  - **cruzamento:** depois de cada pacote que mexe nas áreas auditadas, o cruzamento é refeito, num arquivo
    `docs/auditorias/AAAA-MM-DD-cruzamento.md`. Ele diz, para cada achado:
    - a situação (corrigido, em parte, continua, mudou ou não vale mais);
    - a prova (o nó ou a função comparados, ou o reteste);
    - se a gravidade mudou.

    Achados novos ganham códigos `N-NN`. As Issues abertas são revistas ao mesmo tempo (continua, atualizar, fechar com
    prova ou juntar);
  - **mapa:** os pontos de atenção de cada página citam a Issue do grupo e apontam para `docs/auditorias/`.
- **Por quê:** a auditoria "pente fino" de 19/10/2026 (59 achados) chegou no meio do pacote final. Sem um lugar e uma
  regra, o que foi corrigido e o que continua se perde entre a auditoria, as Issues e o mapa.
- **Descartado:**
  - uma Issue por achado (59 Issues e um índice ilegível);
  - guardar a auditoria só no PR ou fora do repositório.
- **Situação:** vigente (com a exceção da DEC-215: os relatórios do pente fino ganham uma seção de retomada).
- **Código antigo:** —
- **Origem:** cruzamento de 20/10/2026 (pergunta 3, aprovada pelo Jean); Issues #154 a #162.
- **Mapa:** [README](mapa/README.md) (pontos de atenção)

### DEC-119
**Webhook do Chatwoot assinado (observar → recusar), dono conferido no Chatwoot e chat do painel com a sessão de quem conversa**
- **Data:** 20/10/2026.
- **Decisão:**
  - **assinatura do webhook (#91):** o `/webhook/chatwoot` é o webhook da conta (Settings › Integrations › Webhooks,
    conferido pelo Jean), que assina cada pedido: `X-Chatwoot-Timestamp` e `X-Chatwoot-Signature` (`sha256=` +
    HMAC-SHA256 de `"timestamp.corpo cru"`). O workflow 10 recebe o corpo cru (opção "Raw Body" do Webhook) e a conta é
    feita **no banco** (`rx_chatwoot_assinatura`, `sql/052`, pgcrypto): o segredo fica em `config_segredos`
    (`chatwoot_webhook_segredo`), colado pelo Jean no Adminer, e nunca passa pelo n8n (nem pela cópia diária, nem pelas
    execuções guardadas). Por isso não se usa o Web Crypto do n8n aqui (DEC-108): ele exigiria o segredo dentro do n8n;
  - **duas etapas (pergunta 2):** `chatwoot_webhook_modo` começa em `observar` (confere e conta, não recusa nada; a
    contagem do dia fica em `estado_workflows`, `10_assinatura`). Depois de 24 horas sem falha, o Jean muda para `recusar`
    no Adminer: pedido sem assinatura, com assinatura errada ou de mais de 5 minutos para no primeiro nó. Sem o segredo
    cadastrado, o 10 segue como antes e avisa. Voltar é uma linha no Adminer;
  - **pedido recusado (pergunta 1):** o Chatwoot recebe **200**, como hoje (o Webhook responde na hora). Nada vai à IA e
    quem forjou não fica sabendo;
  - **aviso (pergunta 5):** no Telegram (Alertas), **1 vez por dia por motivo** (`avisos_internos_dia`);
  - **dono conferido no Chatwoot (A-01):** quando o pedido diz que é o dono, o 10 lê a conversa no Chatwoot (com a
    credencial do bot) e só abre o assistente de gestão se o telefone de lá for um dos `dono_whatsapp`. No modo recusar,
    sem conferir segue como paciente; no modo observar, segue como antes e avisa;
  - **DDD + 8 (A-08, pergunta 3):** o dono é reconhecido pelo DDD e os 8 finais, a mesma chave da `rx_tel_chave`
    (DEC-034), não só pelos 8 finais;
  - **chat do painel com a sessão (N-02):** o 13 passa ao 24 a sessão de quem conversa (cabeçalho `x-rxsync-painel`) e,
    com ela, **não manda o token**: o banco aplica o papel da pessoa (`rx_painel_pode`, DEC-115), o registro grava a pessoa
    (`via: assistente`), e uma sessão vencida dá "entre de novo", nunca "dono". Pelo WhatsApp (sem sessão), como antes;
  - **recado aos pacientes pelo chat (pergunta 4):** a equipe pode (`assistente_recado`, nível "todos"), conferido pela
    `rx_painel_pode` e registrado no `painel_registro` com a pessoa.
- **Por quê:** auditoria "pente fino" de 19/10/2026 (A-01, P1; A-08) e o cruzamento de 20/10/2026 (N-02). O webhook sem
  conferência deixava qualquer um inventar mensagens de paciente e, com o número do dono, falar com o assistente de gestão.
- **Descartado:**
  - responder 401 ao pedido recusado: o Chatwoot esperaria o 10 a cada mensagem, e o 401 avisa quem forja;
  - recusar desde o Merge: é a primeira vez que o 10 usa o corpo cru, e um erro calaria todas as clínicas;
  - segredo no endereço do webhook: o webhook da conta já assina;
  - o segredo numa credencial ou num nó do n8n: um nó Code não lê credenciais, e um nó iria para a cópia diária no GitHub;
  - tirar o chat da equipe.
- **Situação:** vigente. Completa a DEC-115 (o chat do painel) e a DEC-034 (DDD + 8 no 10).
- **Código antigo:** —
- **Origem:** plano do pacote 1 de 20/10/2026 (perguntas 1 a 5, aprovadas pelo Jean); #91, #160 (N-02), #156 (A-08).
- **Mapa:** [atendimento](mapa/atendimento.md), [painel](mapa/painel.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md)

### DEC-120
**Asaas da RXSync: ciclo mantido depois da cobrança, cancelamento conferido, atraso por clínica, aviso respondido depois de gravar**
- **Data:** 20/10/2026.
- **Decisão:**
  - **F-01 (pergunta 1, opção a):** depois de a cobrança ser criada no Asaas (status "Aceite registrado" com o
    `asaas_cobranca_em`), um aceite novo **não troca** o plano, o ciclo nem a forma de pagamento. O e-mail de comprovante
    explica: pague esta cobrança e troque pelo painel, ou responda o e-mail. O 31, antes de mudar o valor de uma assinatura,
    lê a assinatura no Asaas e só muda se o ciclo for o do cadastro (mensal e anual em 12x = MONTHLY; anual à vista = YEARLY);
    senão, não muda nada e avisa;
  - **F-02 (pergunta 2):** o 31 confere a resposta do Asaas ao cancelar (2xx, ou 404 = já cancelada). Se falhar, a clínica
    fica "Cancelado" (a assistente desliga e o e-mail sai) com `asaas_cancelar_falta`; o 31 tenta de novo todo dia, avisa, e
    os dados só são apagados depois que o Asaas cancelar;
  - **taxa de implantação em aberto no fim do contrato (pergunta 3):** só avisa no Telegram; não cancela sozinha;
  - **F-03:** o atraso é de cada clínica pela referência da cobrança (`externalReference`), como o 30 já fazia; o cliente
    do Asaas é só reserva;
  - **F-04 (pergunta 4):** o aviso de pagamento do Asaas só recebe 200 depois de gravar; se o banco falhar, o n8n devolve
    erro e o Asaas manda de novo. Se o Asaas pausar a fila de avisos depois de muitas falhas seguidas, o Jean reativa em
    Integrações › Webhooks;
  - **F-05:** uma falha ao trocar o valor de uma clínica não para a rodada do 31; vira aviso;
  - **F-06:** o 31 lê até 20 páginas de cobranças vencidas; se ainda sobrar, ninguém é reativado nem tem o aviso limpo
    naquele dia;
  - **F-07:** a consulta é reservada enquanto o 32 cria o link (`pagamentos_reservas`, 10 minutos): um link por consulta.
    Link pago de consulta já paga vira "duplicado" (aviso para a clínica devolver); o estorno só desmarca a consulta se
    nenhum outro link dela estiver pago;
  - **F-08:** o 30 guarda o pagamento já tratado (`asaas_eventos_vistos`, 30 dias, marcado junto com a gravação) e ignora a
    repetição; o RECEIVED de cartão de débito é ignorado como o de crédito.
- **Por quê:** auditoria "pente fino" de 19/10/2026 (#154: F-01 e F-02 eram P1). Precisa estar pronto antes de o Asaas
  sair do sandbox (#66).
- **Descartado:** trocar a cobrança quando a clínica refaz o aceite (opção b: risco de pagar duas cobranças); cancelar a
  taxa em aberto sozinho; índice único em `pagamentos_consulta` (falharia se já houvesse links duplicados; a reserva resolve
  sem isso).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano do pacote 2 de 20/10/2026 (perguntas 1 a 4, aprovadas pelo Jean); #154.
- **Mapa:** [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-121
**A clínica que volta recomeça limpa; o contratado que para antes do go-live tem destino**
- **Data:** 20/10/2026.
- **Decisão:**
  - **o que é do contrato (C-01, C-02, N-01, N-04):** `rx_cadastro_campos_contrato()` é a lista única (go-live, prazos,
    avisos, cancelamento, suspensão e a cobrança no Asaas). O 25 e o 31 zeram essa lista ao apagar os dados; o 20, ao
    reaproveitar uma linha "Dados apagados". O `asaas_cliente_id` e o `expurgo_em` ficam (a regra "um teste por cliente",
    cláusula 4.13, passa a olhar também o `expurgo_em`). O `sql/053` corrigiu as linhas que já estavam assim. A exclusão
    decide "sem go-live" pelo status;
  - **contratado que não pagou (#73, pergunta 5):** e-mail à clínica no dia 23 do aceite; no dia 30, o 25 **confere no
    Asaas** antes de encerrar (cuidado pedido pelo Jean): com pagamento confirmado, em análise, ou cobrança em aberto que
    possa estar em compensação (vencimento até 3 dias atrás ou no futuro), não encerra, avisa a equipe e confere de novo no
    dia seguinte. Sem nada disso, encerra como o "sem go-live" da exclusão (DEC-114): `cancelar_em` = hoje, a assinatura
    cancelada pela fila do 31, os dados apagados 15 dias depois;
  - **pagou e parou (#73, pergunta 6):** nunca encerra sozinho. E-mail à clínica aos 15 e aos 30 dias do aceite (com o
    próximo passo) e aviso à equipe aos 30 dias e depois a cada 30. O prazo final fica para a Política v17 (pacote 4).
- **Por quê:** auditoria "pente fino" de 19/10/2026 e o cruzamento de 20/10/2026 (#159, #73). A linha reaproveitada
  levava o contrato antigo junto: a clínica que voltava não recebia cobrança nova e era cancelada de novo no dia seguinte.
- **Descartado:** encerrar quem pagou e parou; encerrar no dia 30 sem conferir o Asaas.
- **Situação:** vigente. Completa a DEC-114 (exclusão) e a DEC-038 (fim do teste ou do contrato).
- **Código antigo:** —
- **Origem:** plano do pacote 2 de 20/10/2026 (perguntas 5 e 6, aprovadas pelo Jean, com o cuidado da pergunta 5); #159 e #73.
- **Mapa:** [clientes](mapa/clientes.md), [jornadas](mapa/jornadas.md), [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-122
**IA da agenda: só a própria consulta, as regras da grade no banco; SQL novo falha rápido (lock_timeout)**
- **Data:** 20/10/2026.
- **Decisão:**
  - **só a própria consulta (A-02, A-10, pergunta 2):** `cancelar_agendamento`, `remarcar_agendamento` e
    `confirmar_presenca` acham a consulta só pela conversa ou pelo número deste WhatsApp (o do Webhook, DDD + 8 com a
    `rx_tel_chave`), nunca pelo telefone que a IA escreveu, como já valia no criar (DEC-018). O cancelar só cancela consulta
    futura. A consulta de outra pessoa com outro número (um familiar) fica com a equipe: a IA aciona a equipe;
  - **regras da grade no banco (A-04, pergunta 3):** `rx_agenda_regras` (`sql/054`) aplica no criar e no remarcar as regras
    do `horarios_livres`: não no passado, antecedência mínima, limite de dias, conflito e intervalo entre consultas. A duração
    sai do tipo de consulta ou da duração padrão; na remarcação sem tipo, a da própria consulta (encaixe que a equipe marcou
    continua do mesmo tamanho). O fim mandado pela IA é ignorado. Encaixe e duração diferente continuam pelo painel;
  - **feriados (A-06):** o `ver_grade` e o `aceitar_vaga` seguem o botão `func_feriados`, e o `ver_grade` conta os 60 dias a
    partir de hoje no fuso da clínica;
  - **qual consulta (A-13, pergunta 4):** o `confirmar_presenca` recebe o início da consulta; com mais de uma consulta
    futura e sem o início, devolve a lista e a IA pergunta qual. Com uma só, confirma direto, como antes;
  - **SQL novo falha rápido (pedido do Jean de 20/10/2026, depois do #165):** do `sql/054` em diante, os dois primeiros
    comandos de cada arquivo são `SET LOCAL lock_timeout = '5s';` e `SET LOCAL statement_timeout = '60s';` (até 5 minutos).
    Se outra transação segurar uma tabela que o arquivo muda, o arquivo falha em 5 segundos e a publicação fica vermelha
    (é só rodar de novo), em vez de deixar o cadastro ou a agenda esperando. `SET LOCAL` porque o arquivo roda dentro da
    transação do `rx_aplicar_sql`: o valor vale só até o fim dela. Limite do Postgres: dentro do `rx_aplicar_sql`, o
    `statement_timeout` não corta o comando que já está rodando (ele vale quando o arquivo roda direto, no `psql`); quem
    protege a agenda é o `lock_timeout`, conferido num banco local (o `ALTER TABLE` esperou 3 segundos e falhou). O
    `verificar.mjs` confere as duas linhas;
  - **o que segurava a tabela no #165:** nada. A publicação levou 4 min 42 s porque o `scripts/aplicar_sql.mjs` manda ao
    n8n, um por um, todos os SQL de 001 a 053 (naquele dia, cada "já estava aplicado" levou de 2 a 21 segundos, por lentidão do n8n; na publicação do #166, os 54
    arquivos levaram 50 s, cerca de 1 s cada); o `sql/053` aplicou em cerca de 4 segundos. Melhoria possível (pacote 5): mandar só os arquivos que ainda não estão no `deploy_sql`.
- **Por quê:** auditoria "pente fino" de 19/10/2026 (#155: A-02 e A-04 eram P2). Quem sabia o telefone e o horário de
  outro paciente cancelava ou remarcava a consulta dele, e o banco aceitava marcar no passado, colado em outra consulta e
  com qualquer duração.
- **Descartado:** aceitar o telefone escrito pela IA quando a pessoa diz que a consulta é de outra pessoa (qualquer um
  mexeria na consulta de qualquer um); a duração da IA; `SET` sem `LOCAL` (ficaria valendo na conexão do n8n depois do
  arquivo).
- **Situação:** vigente. Completa a DEC-018 (o telefone vem do WhatsApp) e a DEC-104 (remarcação).
- **Código antigo:** —
- **Origem:** plano do pacote 3 de 20/10/2026 (perguntas 2 a 4, aprovadas pelo Jean); #155; pedido do Jean sobre o #165.
- **Mapa:** [atendimento](mapa/atendimento.md), [jornadas](mapa/jornadas.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md)

### DEC-123
**Aviso à equipe que não saiu, uma retomada por mensagem, lembrete com 3 tentativas e a mesma regra do "parar"**
- **Data:** 20/10/2026.
- **Decisão:**
  - **aviso que não saiu (A-05, pergunta 1):** quando o WhatsApp de aviso da clínica não recebe, a IA **não** diz que a
    equipe foi avisada: passa o telefone da recepção (`numero_reserva`, o mesmo que o prompt já usa para "falar com uma
    pessoa") e, na urgência, também o de urgência, e continua respondendo. Sem nenhum dos dois, diz que a equipe vai ver a
    conversa, sem prazo. A nota na conversa diz que o aviso não saiu (e não cala a IA), e o Telegram avisa, como antes.
    Usamos o `numero_reserva` e não o `telefone` do cadastro, que é o contato do contrato;
  - **uma retomada por mensagem (A-03):** antes de redigir, a retomada reserva a conversa e a última mensagem da IA no banco
    (`rx_retomada_reservar`, `estado_workflows` `10_retomada`, 3 dias): só a primeira segue. Antes de enviar, confere de novo
    que a última mensagem ainda é a mesma;
  - **lembrete (A-12, pergunta 5):** até 3 tentativas (uma por rodada de 10 minutos, `agendamentos.lembrete_tentativas`); na
    3ª, o lembrete é dado como tratado e o Telegram avisa, 1 vez por dia por clínica. A oferta de vaga que não sai entra em
    `vagas_recusadas` da pessoa e vai para a próxima da fila;
  - **a mesma regra do "parar" (A-07, pergunta 6):** a retomada do 10 usa a regra do 11 e do 14 (palavra solta só como
    mensagem curta; "marcar para sexta" não para). O `verificar.mjs` confere que as três são iguais e testa frases dos dois
    lados (parte da #82);
  - **SAIR com só a pesquisa (A-09):** a instrução do SAIR entra no prompt sempre que o 14 pode mandar algo (retorno,
    reativação ou o convite do Google), e o `nao_contatar` grava também com só o recurso de pesquisa;
  - **erro interno do Reservio (A-11):** a falha interna da rodada do 12 fica gravada na integração (`status` e
    `ultimo_erro`, que o painel mostra) e avisa o Telegram quando a integração passa a "erro", como os outros erros.
- **Por quê:** auditoria "pente fino" de 19/10/2026 (#156: A-05 e A-03 eram P2). A IA dizia "a equipe foi avisada" com o
  aviso perdido e ficava muda; retomadas repetidas à noite chegavam juntas às 9:05.
- **Descartado:** o `telefone` do cadastro como telefone da clínica (é o do contrato); tentar o lembrete sem fim.
- **Situação:** vigente. Completa a DEC-018.
- **Código antigo:** —
- **Origem:** plano do pacote 3 de 20/10/2026 (perguntas 1, 5 e 6, aprovadas pelo Jean); #156.
- **Mapa:** [atendimento](mapa/atendimento.md), [jornadas](mapa/jornadas.md), [banco](mapa/banco.md)


### DEC-124
**Busca de leads a cada 30 segundos, uma rodada por vez e no máximo 1 alerta por hora com o banco fora**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 21/10/2026.
- **Decisão:**
  - **intervalo:** o workflow 50 (busca de leads no Google Maps) roda a cada **30 segundos** (antes, 5 minutos). Continua
    trazendo uma página do SerpAPI por rodada, e só quando há busca na fila e créditos (do público no mês e o teto geral);
  - **uma rodada por vez:** a `rx_prosp_busca_proxima` (`sql/055`) começa com `pg_advisory_xact_lock`. Duas rodadas ao mesmo
    tempo (uma atrasada) agendam e pegam a busca uma depois da outra: a mesma busca termo × lugar não entra duas vezes na
    fila (o que gastaria créditos em dobro; reproduzido num banco local sem a trava). A página em andamento já ficava de fora
    (`rodando_desde` e `FOR UPDATE SKIP LOCKED`, `sql/036`) e o contato repetido já era recusado (índices únicos);
  - **alertas:** com o banco fora do ar, o "Pegar página" e o "Gravar página" seguem pela saída de erro até o "Limitar
    alerta (banco)", que deixa sair **no máximo 1 alerta por hora** (com a contagem das falhas) pelo "Parar com alerta
    (banco)": o alerta vai pelo workflow 01, como qualquer falha. Sem isso, seriam até 120 por hora (Telegram e e-mail). A
    contagem fica na memória do workflow (`$getWorkflowStaticData`), e não em `estado_workflows` (#84), porque o banco é
    justamente o que está fora; republicar o 50 zera a memória (no pior caso, um alerta a mais). O 01 não muda;
  - **texto da Central:** a mensagem do "Buscar agora" (`rx_central_prosp_publicos` e `rx_central_prosp_motor`, `sql/055`, e
    a página da Central no `rxsync`) diz "traz uma página por rodada", sem o intervalo, para não precisar mudar de novo.
- **Por quê:** pedido do Jean (21/10/2026): a busca responder mais rápido, principalmente o "Buscar agora" da Central.
- **Descartado:** 1 minuto (metade do risco de sobreposição, quase o mesmo efeito; o Jean preferiu 30 segundos); mudar o
  workflow 01 para limitar todos os alertas (o problema é só do 50); avisar pelo `/notificar` (o 50 não usa outra credencial
  além do Postgres e do SerpAPI, DEC-075; o `verificar.mjs` confere); contar as falhas no banco (está fora).
- **Situação:** vigente. Completa a DEC-077 (busca de leads) e a DEC-088 (públicos).
- **Código antigo:** —
- **Origem:** pedido do Jean de 21/10/2026; PR deste repositório e o PR do `rxsync` com o texto da Central.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-125
**Demonstração por link: uma demonstração genérica com o nome da clínica, o uso registrado e o Telegram com a clínica**
- **Data:** 21/10/2026.
- **Decisão:**
  - **o link:** `rxsync.com.br/demo/clinica/#CODIGO`, criado na Central › Marketing › Demonstrações. O código (16 letras
    do alfabeto do PX-, `rx_demonstracao_codigo`) vai depois do `#`, então não chega ao servidor do site; a página o
    manda ao workflow 43. Sem código: a página convida a pedir uma demonstração;
  - **o que o link guarda** (`demonstracoes`, `sql/056`): clínica, "Dr./Dra.", médico, especialidade, cidade (opcional),
    uma das 6 cores prontas, anotação e mensagem do WhatsApp (só a Central vê), o lead PX- (opcional) e a validade
    (60 dias por padrão, até 365). Sem logo: só o nome e as iniciais na cor escolhida;
  - **o que a demonstração mostra:** o app e a central de exemplo, com pacientes fictícios. Ficam de fora pagamentos,
    comunidade, lojas, integrações, IA de verdade, relatório em PDF e agendamento pelo app. Sem preço, prazo nem valor;
    sem botão de WhatsApp e sem telefone: o "Quero conversar" só avisa o Jean no Telegram e mostra ao médico "Pronto, o
    Jean vai te chamar";
  - **o uso registrado:** visitas (códigos aleatórios do aparelho e da aba, tipo de aparelho, família do navegador,
    resumo do IP), eventos (telas, toques, perguntas nos chats), o escopo marcado e os envios ("Enviar para a RXSync" e
    "Quero conversar"). Tudo pelo workflow 43 (`POST /demonstracao`, um só webhook, `rx_demonstracao_site`), que não
    guarda execuções;
  - **Telegram (vendas):** a primeira abertura, o "Quero conversar" (no máximo 1 a cada 6 horas) e o escopo enviado (1 a
    cada 10 minutos), com o **nome da clínica** e o número do link (DEM-N), nunca o nome do médico, o código nem o texto
    escrito. É uma exceção à DEC-061 (o pedido de demonstração do site continua sem dados no Telegram): aqui a clínica
    foi escolhida pelo Jean, e o aviso sem ela não serviria para responder na hora. O `verificar.mjs` confere;
  - **base legal e prazos:** legítimo interesse (LGPD, art. 7º, IX), com o teste de balanceamento em
    `docs/lgpd/demonstracao-balanceamento.md` (saiu com a DEC-214). O uso sai 180 dias depois do último
    acesso; o link inteiro, quando também já venceu há 180 dias (workflow 03, `rx_demonstracao_limpar`). A Política v17
    descreve só a demonstração (o pacote 4b passa a ser a v18);
  - **chaves (começam desligadas, DEC-067):** `tela_demonstracoes`, `editar_demonstracoes` e `demo_links` (os links
    abrem). Ligar a `demo_links` é nível 2 e só depois da `demo_politica_v17` = SIM, chave que só muda por SQL, depois
    da Política v17 publicada e do teste de balanceamento assinado (como a prospecção, DEC-072). Com a `demo_links`
    desligada, todo link mostra "não está mais ativo";
  - **níveis:** criar, desativar, reativar e "Ver como o médico vê" = 1; editar = 2; apagar = 3 (o nome da clínica do
    link), que apaga o link e todo o uso dele;
  - **banco fora do ar:** o workflow 43 responde na hora `{ok:false, motivo:"indisponivel"}` (a página mostra "A demonstração
    está fora do ar por alguns minutos. Tente de novo daqui a pouco.") e o alerta do workflow 01 sai no máximo 1 vez por
    hora, com a contagem na memória do workflow (o mesmo limitador do 50, DEC-124). Pedido do Jean na revisão do PR 1;
  - **separada da demonstração do antigo cliente Enterprise** (DEC-050, DEC-089, DEC-090): o `sql/025`, as tabelas `demo_*` e o workflow
    42 não mudam.
- **Por quê:** pedido do Jean (21/10/2026): mandar a cada clínica uma demonstração com o nome dela e saber, sem
  perguntar, se ela abriu e o que interessou.
- **Descartado:** reaproveitar o datalog do antigo cliente Enterprise (temporário, de uma pessoa só e sem prazo, DEC-050); código no
  endereço (`?c=`), que iria para os registros do servidor e para quem recebe o link encaminhado com a prévia do
  WhatsApp; prévia do WhatsApp com o nome da clínica (o site é estático e não monta a prévia por link); o nome do médico
  no Telegram; botão "Chamar no WhatsApp agora" na demonstração; logo da clínica; consentimento como base legal (o
  médico ainda não é cliente e a demonstração não depende dele aceitar nada).
- **Situação:** substituída por DEC-214 (13/11/2026: as demonstrações por link saíram). Antes: vigente. A entrada, a central da demo, o escopo e o manual passaram ao visual do Âncora pela DEC-156 (entrega 5); o app do paciente não mudou. Banco e workflows no `sql/056` (workflow 43, #171); a aba da Central no `rxsync` #68; a demonstração
  (`demo/clinica/`) e a Política v17 no `rxsync` #69; a `demo_politica_v17` liga no `sql/057`, depois da v17 no ar. A
  `demo_links` continua desligada até o Jean ligar pela Central (nível 2).
- **Código antigo:** —
- **Origem:** plano aprovado pelo Jean em 21/10/2026 (respostas 1 a 10 e ajustes A a C).
- **Mapa:** [site](mapa/site.md), [central](mapa/central.md), [marketing](mapa/marketing.md), [banco](mapa/banco.md)

### DEC-126
**Demonstração: manual, fluxogramas e tutorial saem de uma fonte só (`manual.js`); o uso do manual vai como "escopo"**
- **Data:** 21/10/2026.
- **Decisão:**
  - **uma fonte só:** `demo/clinica/comum/manual.js` (no `rxsync`) é o mapa completo da demonstração: cada tela do app e
    da central (o que é, para quem, o passo a passo, de onde vêm os dados, o que acontece do outro lado, os itens do
    escopo, o porquê, os elementos e os estados), as regras, os fluxos e os passos do tutorial. Dele saem a página Manual
    (ao lado do escopo), os fluxogramas em SVG (sem biblioteca) e o tutorial; o assistente do app responde dúvidas de
    uso com os passos dele;
  - **tutorial:** balões no primeiro acesso do app e da central, separados, com o "?" no topo do produto para ver de
    novo. "Já viu" fica só na memória da página (nada no armazenamento do navegador, nada novo ao servidor). Não abre
    sozinho quando o link já leva a uma tela;
  - **registro de uso:** o manual vai como a página "escopo" (telas `manual-*`), porque o workflow 43 só aceita entrada,
    app, central e escopo. Nada muda no servidor;
  - **escopo:** itens 47 a 51 (manual de uso, fluxogramas, ajuda pela IA, primeiro acesso guiado no app e na central),
    iguais na Central; o `verificar_site.mjs` passa a aceitar de 46 a 99 itens numerados sem buraco (o 43 aceita até 99).
- **Por quê:** o Jean pediu o mapa completo, sem exceção, e um manual, os fluxogramas e o tutorial que não desatualizem
  um do outro. Separar o manual no servidor exigiria um SQL novo só para o registro de uso.
- **Descartado:** biblioteca de diagramas (peso e CDN); guardar o "já viu" no navegador (a Política v17 lista o que fica
  no aparelho); uma página nova no servidor para o manual.
- **Situação:** substituída por DEC-214 (as demonstrações por link saíram). No `rxsync` #73; o mapa neste PR.
- **Código antigo:** —
- **Origem:** pedido do Jean em 21/10/2026 ("Próxima fase da demo", PR 1).
- **Mapa:** [site](mapa/site.md), demonstração: dados (`docs/mapa/demonstracao-dados.md`, saiu com a DEC-214)

### DEC-127
**Demonstração: IA do paciente, IA da central e consumo de IA, simulados e com as regras fixas**
- **Data:** 22/10/2026.
- **Decisão:**
  - **IA simulada** (`demo/clinica/comum/ia.js`): as respostas saem dos dados de mentira e do manual (DEC-126); nenhum
    serviço de IA é chamado. Regras fixas nas duas IAs: nunca diagnostica, nunca prescreve, nunca fala de dose (recusa e
    leva à tela certa); sinal de alerta vai para a equipe; toda resposta e ação entram no Registro da IA;
  - **IA do paciente ("personal"):** cobra com tato (check-in da manhã, proteína no fim da tarde, água, véspera e depois
    da aplicação, 2 dias sem registro, parabéns); o paciente escolhe silêncio, intensidade, pausa e canal (app ou
    WhatsApp simulado, sem número e sem marca, com consentimento e "SAIR"); o médico escolhe o que ela cobra e o tom, por
    paciente ou para todos. Marcada "depende de parecer jurídico", como na outra demonstração;
  - **IA da central:** assistente lateral em qualquer tela, só quando chamado; responde com "de onde veio" e o link para
    a ficha; muda metas, recado, "visto", funções do app e a IA do paciente só depois do "Confirmar", mostrando o antes e
    o depois; dose e prescrição: "isso é decisão sua; abra a prescrição";
  - **consumo:** em créditos de IA, nunca em reais; mês, função, equipe × pacientes, quem mais usa e meses anteriores;
    teto com avisos em 80% e 100% e a escolha de pausar ou continuar; "cobrado à parte, pelo uso, junto com a
    mensalidade" (a única frase com "mensalidade" que o `verificar_site.mjs` aceita na demonstração);
  - **nada novo ao servidor:** as perguntas vão no evento "pergunta" que já existia (`chat` = `ia`, `personal`,
    `whatsapp` ou `central`); o resto fica na memória da página;
  - **peso:** cada página carrega só o seu produto; o outro vem na primeira troca pela faixa. A IA e o manual só
    carregam quando são abertos;
  - **horários:** aplicação às 8h e sintoma horas depois; nada de madrugada nem no futuro, a qualquer hora (teste às
    0h30, 7h e 23h);
  - **escopo:** itens 52 a 57 (IA do paciente, personal no WhatsApp, IA da central, ações pela IA com confirmação,
    Registro da IA e consumo de IA), iguais na Central.
- **Por quê:** pedido do Jean (PR 2 da próxima fase da demonstração), reaproveitando as ideias da outra demonstração sem
  os nomes, o visual nem os valores.
- **Descartado:** chamar uma IA de verdade (custo, dados e "nada novo ao servidor"); mostrar valores em reais; logo,
  marca ou número de WhatsApp.
- **Situação:** substituída por DEC-214 (as demonstrações por link saíram). No `rxsync` #74; o mapa neste PR.
- **Código antigo:** —
- **Origem:** pedido do Jean em 21/10/2026 ("Próxima fase da demo", PR 2).
- **Mapa:** [site](mapa/site.md), demonstração: dados (`docs/mapa/demonstracao-dados.md`, saiu com a DEC-214)

### DEC-128
**Formulário do site da AVX pelo workflow 41: só no Telegram (categoria avx), com os dados, fora do banco e da Central**
- **Substituída por DEC-229** (01/12/2026: o formulário da AVX fala com o n8n dela, ADR 0011).
- **Data:** 22/10/2026.
- **Decisão:**
  - o `avxautomacao` (site da AVX, outra empresa) entra no mesmo padrão de organização do `rxsync` (CLAUDE.md,
    README, SECURITY, modelo de PR e `scripts/verificar_site.mjs` em todo PR). Substitui a DEC-010;
  - o formulário de contato da AVX sai do Formspree e passa a chamar o workflow 41, numa entrada própria
    (`Webhook (formulário AVX)`, `POST /formulario-avx`, só para `avxautomacao.com.br` e `www.`), com o cabeçalho
    `x-avx-origem: avx-site-2026` e um campo escondido (`website`): preenchido, responde "ok" e não avisa;
  - valida nome, e-mail, telefone (**opcional nos dois lados**: vazio passa; preenchido, de 10 a 13 dígitos, guardado só
    com dígitos) e mensagem; corta cada campo (mensagem em 3.000 letras, com "… (cortado)", para caber o resumo do
    catálogo); recusa com uma mensagem em português que o site mostra;
  - o aviso vai ao Telegram **com os dados** ("🔴 AVX · Novo contato pelo site", nome, e-mail, telefone, cidade/UF,
    assunto e mensagem), numa categoria nova do 02, `avx`, com bot e reserva próprios (`Bot AVX` e `Bot reserva (AVX)`,
    mesmo chat e credencial por enquanto), em HTML com o texto escapado. É uma **exceção à DEC-061**;
  - **nada da AVX vai para o banco nem para a Central**: nenhum nó de banco na entrada do 41, e o `Bot AVX` não passa pelo
    Resumir/Gravar aviso (central). O `verificar.mjs` confere.
- **Por quê:** a AVX não tem Central, e os dados dela não podem se misturar ao banco da RXSync; sem os dados, o aviso não
  serviria para responder. A categoria própria (e não "vendas" com prefixo) porque tudo o que passa pelos bots da RXSync
  vira uma linha em `central_avisos`. HTML porque o n8n manda em Markdown quando o nó não escolhe, e um `*` ou `_` do
  visitante quebraria o aviso.
- **Descartado:** categoria "vendas" com o prefixo AVX (entraria na Central); guardar o contato no banco da RXSync; manter
  o Formspree; mensagem de até 1.500 letras (cortaria o resumo do catálogo); recusar o robô do campo escondido (ele
  saberia que foi barrado).
- **Situação:** vigente. Riscos aceitos (ponto de atenção 11 do [mapa do site](mapa/site.md)): os dados ficam no Telegram
  sem prazo para apagar; o site da AVX ainda não tem Política de Privacidade; o cabeçalho não prova nada e não há limite
  por hora; se o Telegram falhar no bot e no reserva, o aviso se perde sem alerta. (Atualizado no pente fino da camada 7: desde o `sql/083`, DEC-184, o aviso da AVX vai à Central › Avisos, assunto AVX, 90 dias; o Telegram saiu.)
- **Código antigo:** —
- **Origem:** pedido do Jean em 22/10/2026 (padronizar o `avxautomacao` e tirar o Formspree). PR no `rxsync-sistema` e PR
  no `avxautomacao`; o do `rxsync-sistema` entra primeiro.
- **Mapa:** [site](mapa/site.md), [sistema](mapa/sistema.md)

### DEC-129
**Telegram em HTML com o texto escapado em todos os bots (01, 02 e 04); o 02 não guarda as execuções que dão certo**
- **Data:** 22/10/2026.
- **Decisão:**
  - todos os nós Telegram do 01, do 02 e do 04 mandam com `parse_mode: HTML`, como o Bot AVX (DEC-128): o texto que
    vem de fora tem `&`, `<` e `>` escapados e é cortado em 4.000 letras (3.900 no reserva, que tem a frase do começo), sem
    deixar uma entidade pela metade. Nenhum aviso usava formatação de propósito; se um dia usar, é com tags HTML;
  - o 02 deixa de guardar as execuções que dão certo (`saveDataSuccessExecution: none`, como o 41 na DEC-061): o
    histórico do n8n deixa de guardar o texto dos avisos (inclusive os contatos da AVX, DEC-128). As com erro continuam
    guardadas, para corrigir a falha, pelo prazo do servidor (ainda não registrado; #98);
  - o `verificar.mjs` acusa nó Telegram (em qualquer workflow) sem `parse_mode: HTML` ou sem o escape, e o 02 ou o 41 que
    voltarem a guardar as execuções que dão certo;
  - o simulador passa a recusar, como o Telegram, texto em Markdown com `_`, `*`, `` ` `` ou `[` sem par e texto em HTML
    com `<`, `>` ou `&` solto; os cenários `01_*_com_simbolos`, `02_*_com_simbolos` e `04_telegram_com_simbolos` mostram o
    aviso chegando (com os workflows antigos, eles falham).
- **Por quê:** sem `parse_mode`, o nó do Telegram do n8n (versão 1.2) manda em Markdown, e um `_` ou `*` sem par (um
  e-mail como `ana_souza@…`, a mensagem de erro do n8n, o nome de uma clínica) fazia o Telegram recusar o aviso no bot e
  no reserva, que se perdia sem alerta (#179). As execuções do 02 guardavam o texto de todos os avisos, sem prazo (#98).
- **Descartado:** MarkdownV2 (precisa escapar 18 símbolos e quebra com qualquer um esquecido); escapar o Markdown antigo
  (não tem como escapar o `_` dentro de uma palavra); desligar também as execuções com erro do 02 (ajudam a corrigir a
  falha, e o 01 avisa no Telegram).
- **Situação:** vigente. Completa a DEC-061 (agora o 02 também) e a DEC-128 (o padrão do Bot AVX vale para todos). (Atualizado no pente fino da camada 7: os bots do Telegram saíram na DEC-184; vale a parte do 02 sem guardar as execuções que dão certo.)
- **Código antigo:** —
- **Origem:** pedido do Jean em 22/10/2026 (#179 e o histórico do n8n na Política da AVX). PR no `rxsync-sistema`, antes
  do PR #4 do `avxautomacao`.
- **Mapa:** [sistema](mapa/sistema.md), [site](mapa/site.md)

### DEC-130
**Catálogo de funcionalidades no mapa (`docs/mapa/funcionalidades.md`), atualizado em todo PR**
- **Data:** 22/10/2026.
- **Decisão:**
  - o catálogo de tudo o que a plataforma faz, separado por ambiente (site, contratação, painel, atendimento, assistente
    de gestão, Central, backend, Enterprise e integrações), com o que faz, onde está, quem usa, o plano, a situação e as
    DEC e Issues, mais as ligações entre os ambientes (endereço, autenticação, dados pessoais, o que acontece se falhar) e
    o que está fora de ordem, fica em `docs/mapa/funcionalidades.md`;
  - todo PR que acrescenta, tira ou muda uma funcionalidade (ou a situação dela) atualiza o catálogo no mesmo PR, como
    as outras páginas do mapa (DEC-008);
  - os achados do catálogo de 22/10 (N-11 a N-17) seguem a DEC-118: entram no cruzamento de 21/10
    (`docs/auditorias/2026-10-21-cruzamento.md`, seção 5) e nas Issues (#183, #184 e comentários na #158 e na #160).
- **Por quê:** pedido do Jean (22/10/2026): mapear todas as funcionalidades antes de planejar a IA da Central, que só
  pode fazer o que a Central já faz.
- **Descartado:** guardar o catálogo só no chat ou num comentário de Issue (desatualiza no primeiro PR).
- **Situação:** vigente. Completa a DEC-008.
- **Código antigo:** —
- **Origem:** catálogo e plano da IA da Central aprovados pelo Jean em 22/10/2026 (perguntas 8 e 9).
- **Mapa:** [README](mapa/README.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-131
**Fim do contrato: o painel abre nos 15 dias só para baixar e sair, e as conversas vão por e-mail a pedido**
- **Data:** 22/10/2026.
- **Decisão (`sql/059`, workflows 04, 29 e 31):**
  - **painel nos 15 dias (N-05)**: depois do fim do contrato (31, "Cancelado") ou do teste (25, "Teste encerrado"), até
    os dados serem apagados, o dono entra no painel com o e-mail e a senha só para o "Baixar meus dados" e o "Sair"
    (`rx_painel_so_baixar`). O 31 continua apagando o token interno do painel, e os workflows 12, 13, 23, 24 e 32 recusam
    tudo; o 29 deixa criar a senha (sem pedir os Termos nem trocar o token). O e-mail de cancelamento explica o caminho;
  - **conversas (#67)**: a pedido da clínica (respondendo ao e-mail), o Jean toca em "Enviar conversas" na ficha da
    clínica (Central, nível 2); o 31 monta o arquivo, CSV com uma linha por mensagem (conversa, data e hora, quem
    escreveu, contato, telefone e texto; sem as notas internas), e manda pelo Resend direto ao e-mail do cadastro. O
    arquivo não passa pela Central, pelo banco nem pelo Telegram; o banco guarda só a situação e a contagem
    (`conversas_envios`, 12 meses). Vale também para o teste encerrado e para o contrato ativo;
  - o 31 deixa de guardar as execuções que dão certo (o arquivo passaria por elas).
- **Por quê:** a cláusula 19.2 dos Termos promete o histórico das conversas em formato estruturado por 15 dias depois do
  encerramento, e o painel fechava no dia do cancelamento (#67, N-05).
- **Descartado:** um botão no painel para a clínica baixar as conversas (mais uma tela, poucos pedidos); JSON por
  conversa (o CSV abre no Excel e no Numbers); o Jean baixar o arquivo e encaminhar (ele veria os dados dos pacientes).
- **Situação:** vigente. Completa a DEC-114 ("Baixar meus dados") e a DEC-038. (Atualizado no pente fino da camada 7: desde o `sql/093`, DEC-206, o envio leva também a agenda e os pacientes, inclusive com a clínica congelada.)
- **Código antigo:** —
- **Origem:** #67 e N-05; respostas do Jean de 22/10/2026 (pergunta 7). PR 1 de 22/10/2026; os botões e a tela reduzida
  do painel vêm no PR 2 (site).
- **Mapa:** [jornadas](mapa/jornadas.md), [clientes](mapa/clientes.md), [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-132
**Prospecção: o SAIR que sempre vale, um envio por vez, a IA que não responde depois do SAIR e a classificação sem inventar**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 22/10/2026.
- **Decisão (`sql/058`, workflows 51 a 54):**
  - **o SAIR** (`rx_prosp_quer_sair`): a palavra solta (SAIR, PARE, PARAR, STOP, REMOVER, DESCADASTRAR, CHEGA, "não
    quero") só vale como mensagem curta ("quero sair, por favor"); as frases de saída valem em qualquer lugar da
    mensagem ("não quero mais receber", "não me mande mais", "para de me mandar", "me tira da lista", "remove meu
    número", "não entre mais em contato"…). É a regra do "parar" das clínicas (11, 14 e retomada do 10, DEC-123), com as
    frases da prospecção a mais. "Não quero perder mais pacientes" deixa de tirar o contato;
  - **sem IA, o Jean vê tudo**: com a IA desligada, a conversa com o Jean, recusada ou cadastrada, o Telegram avisa de
    **toda** mensagem nova (só os códigos, DEC-079), para um pedido de saída escrito de outro jeito não passar sem ninguém
    ver;
  - **SAIR depois do prazo**: o número sem lead (apagado pelo prazo) que já recebeu mensagem (`prosp_abordados`) e manda
    SAIR vira "não contatar" para sempre, sem guardar a mensagem nem o número;
  - **a IA não responde depois do SAIR**: se o contato saiu, recusou ou cadastrou, ou o Jean assumiu, enquanto a OpenAI
    respondia, a resposta é descartada; só o consumo fica (linha interna sem texto);
  - **um envio por vez**: o lote pula o lead que tem mensagem pendente ou de envio incerto; o envio sem resposta da
    Evolution (tempo esgotado) ou que o 51 não devolveu em 15 minutos vira "incerto": não se repete sozinho, conta como
    "já recebeu" e o Telegram avisa o Jean para conferir no celular do número;
  - **classificação**: a conversa vai à OpenAI pela `rx_prosp_texto_sem_dados` (sem telefone, e-mail, link com código,
    código e nome do negócio); resposta sem etapa válida não vira classificação (antes, uma era inventada pelas datas):
    tenta de novo em 1 hora e, na 3ª falha, desiste (contagem em `estado_workflows`, `53_classificar`);
  - **token**: o teste do 54 só grava "recusado" com HTTP 401 ou 403; falha passageira fica para a rodada seguinte;
  - **prazo**: só quem continua na conversa ganha os 180 dias de guarda; quem saiu ou cadastrou fica com os 30 dias. O
    resumo de "quem já recebeu" sai com 13 meses, como diz a Política (antes, 400 dias);
  - **prompt**: as regras fixas citam a permanência de 12 meses do plano anual e a recomposição dos Termos.
- **Por quê:** auditoria de 21/10 (#157 e #162, M-01 a M-10; #158, S-06): um SAIR podia passar sem efeito ou tirar quem
  não pediu, a IA podia responder a quem já tinha saído, um envio com tempo esgotado podia sair duas vezes, a
  classificação mandava o texto com dados e inventava etapa, e um tempo esgotado marcava o token como recusado.
- **Descartado:** qualquer "sair" no meio da frase (tirava quem não pediu); classificar o SAIR pela IA (o SAIR não pode
  depender da OpenAI); repetir sozinho o envio incerto (pode mandar duas vezes a mesma mensagem).
- **Situação:** vigente. Completa a DEC-073 (o "não contatar") e a DEC-076 (a classificação).
- **Código antigo:** —
- **Origem:** #157, #162 e #158 (S-06); respostas do Jean de 22/10/2026 (perguntas 1 e 2). PR 1 de 22/10/2026.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-133
**Prospecção só na saúde: clínicas, consultórios e profissionais de saúde (sem salões)**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 22/10/2026.
- **Decisão:**
  - a prospecção procura só **clínicas, consultórios e profissionais de saúde** que atendem com hora marcada. Salões,
    barbearias, manicure, estúdios de beleza, tatuagem e outros negócios fora da saúde ficam de fora;
  - trava no banco, como a dos órgãos públicos: lista fixa `rx_prosp_fora_da_saude` (nome e categoria do Maps), que a
    Central não tira e só muda por SQL. Conferida na busca (o contato nem entra, "fora_da_saude"), nos contatos já
    guardados (aparecem como bloqueados) e de novo no lote (o lead já no conjunto é descartado). Estética e depilação
    ficam fora da lista (muitas são clínicas);
  - o prompt da IA (`rx_prosp_prompt_montado`) fala de "clínicas, consultórios e profissionais de saúde";
  - a Política v18 (PR 2 de 22/10/2026, no `rxsync`) diz o escopo menor.
- **Por quê:** decisão do Jean (22/10/2026, pergunta 3): o produto é para a saúde, e o escopo amplo da v10 trazia
  contatos que nunca virariam clientes (#149).
- **Descartado:** só tirar as palavras do prompt (a busca continuaria trazendo salões); filtrar só pela Central (uma
  configuração esquecida traria salões de volta).
- **Situação:** vigente. Substitui o "escopo amplo" da DEC-083 (o resto dela continua).
- **Código antigo:** —
- **Origem:** #149; respostas do Jean de 22/10/2026 (pergunta 3). PR 1 de 22/10/2026.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-134
**Dados pessoais fora do Telegram e os prazos que faltavam (limpezas que avisam, equipe, exclusões, chat do site, demo e execuções do n8n)**
- **Data:** 22/10/2026.
- **Decisão (`sql/059`, workflows 00 a 03, 12, 20 a 22, 25, 30, 31, 40 e 42):**
  - **Telegram sem dado pessoal**, no molde da DEC-061: o 12 (integração de agenda) avisa só a clínica e o número da
    consulta, sem o nome nem o horário do paciente (S-01); o mini teste (40) avisa só a especialidade, a origem e se
    agendou, e a clínica, o WhatsApp e a conversa ficam no banco (90 dias) e na Central › Funil (W-02);
  - **limpeza que falha avisa**: todas as etapas do 03 seguem pela saída de erro até o "Notificar (limpeza falhou)", em
    Alertas (S-03);
  - **prazos que faltavam**, todos no 03: `painel_reenvios` 30 dias (S-09); quem sai da equipe do painel, 30 dias depois
    da remoção, e o convite vencido, 7 dias depois de vencer (N-03, decidido em 20/10); `pacientes_exclusoes`, 5 anos
    depois do fim do contrato, como a `conta_exclusoes` (S-07); as conversas do chat do site (caixa do site no Chatwoot da
    RXSync), 180 dias depois da última mensagem (N-12);
  - **demonstração do antigo cliente Enterprise (#99)**: o registro (`demo_*`) é apagado 90 dias depois do último uso de cada aparelho; o
    IP é guardado só resumido (os dois primeiros blocos, o que diz a região, não a pessoa), e os IPs antigos foram
    resumidos; a entrada da demonstração mostra um aviso curto (PR 2, no site);
  - **execuções do n8n (#98)**: o 00, 01, 02, 03, 20, 21, 22, 25, 30 e 31 deixam de guardar as execuções que dão certo
    (`saveDataSuccessExecution: none`); as com erro continuam (ajudam a corrigir) e o prazo geral do servidor é 7 dias
    (`EXECUTIONS_DATA_PRUNE=true`, `EXECUTIONS_DATA_MAX_AGE=168`, no Dokploy, pelo Jean);
  - a Política v18 (PR 2) diz cada um desses prazos.
- **Por quê:** auditoria de 19/10 e cruzamentos de 20 e 21/10 (#158, #99, #98, N-12): dado de paciente e do visitante no
  Telegram, que nunca apaga; limpezas que falhavam sem ninguém saber; dados sem prazo, ou com prazo diferente do da
  Política.
- **Descartado:** declarar o Telegram na Política em vez de tirar os dados (o Telegram não apaga); desligar também as
  execuções com erro (a falha fica sem rastro); apagar o registro da demonstração quando a proposta fechar (depende de
  alguém lembrar).
- **Situação:** vigente. Completa a DEC-061 (o molde do Telegram) e a DEC-114 (os 5 anos da `conta_exclusoes`).
- **Código antigo:** —
- **Origem:** #158 (S-01, S-03, S-07, S-09, N-03, W-02), #99, #98 e N-12; respostas do Jean de 22/10/2026 (perguntas 4, 5,
  9, 10 e 11). PR 1 de 22/10/2026.
- **Mapa:** [sistema](mapa/sistema.md), [site](mapa/site.md), [atendimento](mapa/atendimento.md), [painel](mapa/painel.md), [banco](mapa/banco.md)

### DEC-135
**Site: teto de chamadas à IA no mini teste, limites com trava, aviso do formulário só dentro do limite e limites do registro da demonstração**
- **Data:** 22/10/2026.
- **Decisão (`sql/059`, workflows 40 e 41; o 42 só pelo banco):**
  - **mini teste (40)**: cada teste tem até 8 chamadas à OpenAI (5 mensagens e 3 novas tentativas); a mensagem que a
    OpenAI não respondeu continua voltando para a pessoa, mas a chamada conta (W-01). A criação do teste e os limites (3
    por WhatsApp, 8 por IP e 300 por dia) passam a ser uma função com trava (`rx_mini_teste_criar`), e a reserva da
    mensagem, outra (`rx_mini_teste_reservar`) (W-06);
  - **chave da OpenAI só do site**: o Jean cria uma chave (ou projeto) com limite de gasto e troca a credencial do 40
    depois (J-41; nada muda no repositório até lá);
  - **formulário de demonstração (41)**: o limite de 30 pedidos por hora é conferido **antes** do aviso
    (`rx_central_pedido_conferir`); fora dele, o pedido não é gravado e o "não foi guardado" sai no máximo uma vez por
    hora (W-04). A ordem da DEC-055 continua: gravar vem depois do aviso e nunca o impede;
  - **registro da demonstração (42)**: limites por aparelho (5 mil eventos e 50 envios por dia), de aparelhos novos (200
    por dia) e do total guardado (500 mil eventos); o `demo_ler` devolve no máximo 20 mil eventos, 500 aparelhos e 300
    versões. Acima de um limite, a resposta é `ok: false`, que o site trata (PR 2) (W-03).
- **Por quê:** auditoria de 19/10/2026 (#161): a OpenAI cobrava por respostas vazias sem teto, pedidos ao mesmo tempo
  passavam pelos limites, cada pedido acima do limite gerava 2 mensagens em Vendas e qualquer um podia encher o banco de
  produção pelo registro da demonstração.
- **Descartado:** tirar a devolução da mensagem (a pessoa perderia a mensagem por falha nossa); exigir captcha no site
  (mais um serviço de fora, com dados do visitante).
- **Situação:** vigente. Completa a DEC-042 (mini teste) e a DEC-061 (formulário).
- **Código antigo:** —
- **Origem:** #161 (W-01, W-03, W-04 e W-06); respostas do Jean de 22/10/2026 (pergunta 6). PR 1 de 22/10/2026. O W-07 e
  o W-08 ficam no PR 2 (site).
- **Mapa:** [site](mapa/site.md), [banco](mapa/banco.md)

### DEC-136
**Painel: pausar e retomar a assistente (dono e equipe) e os acessos recentes; a Central vê o histórico com o IP**
- **Data:** 22/10/2026.
- **Decisão (`sql/060`, workflows 04 e 29):**
  - **pausar (N-11, #183)**: o dono e a equipe pausam e retomam a assistente pelo painel (Termos, Anexo I, item 1). Pausar
    é o mesmo que a pausa da Central (cláusula 8.4): `ativo` NAO; a IA, os lembretes e o relacionamento param, as
    mensagens chegam à equipe e a mensalidade continua. Fica registrado quem fez (`painel_registro`, com a pessoa) e o
    Telegram avisa em Painel (só o papel, sem nome nem e-mail);
  - o painel **só retoma a pausa que ele mesmo fez** (marca `pausa_painel_em`/`pausa_painel_por`, que um gatilho apaga
    sempre que a assistente volta a atender, por qualquer caminho). Pausa e suspensão da Central só a Central desfaz; o
    painel só pausa com a clínica "Ativo" (no ar);
  - a faixa "Assistente pausada" no topo do painel e o botão em Assistente vêm no PR 2 (site);
  - **acessos (N-14, #184)**: o dono vê Conta › Acessos recentes (os 100 eventos mais recentes: quando, o quê, quem e o
    aparelho, **sem o IP**); a Central vê o mesmo na ficha da clínica › Histórico do painel, com o IP e o e-mail (chave
    `tela_cliente_completa`).
- **Por quê:** os Termos v6 prometem a suspensão pelo painel, e a Política promete dizer quem fez cada ação; os dois
  existiam só no banco ou na Central (cruzamento de 22/10, N-11 e N-14).
- **Descartado:** só o dono pausar (decisão do Jean: dono e equipe, com registro); o painel retomar qualquer pausa (uma
  suspensão por falta de pagamento ou um pedido à Central seriam desfeitos pelo painel); mostrar o IP ao dono (dado de
  quem entrou, inclusive da equipe, sem necessidade para a clínica).
- **Situação:** vigente, menos o "o painel **só retoma a pausa que ele mesmo fez**": **substituída em parte pela [DEC-317](#dec-317)** (09/12/2026): o painel retoma também a pausa que a Central fez a pedido da clínica; a parada por suspensão, cobrança, congelamento, cancelamento ou fim do teste continua só pela RXSync. Pela DEC-156, a tela da Central se chama "Acessos recentes" (era "Histórico do painel"), como no painel (Conta › Pessoas › Acessos recentes). Completa a DEC-065 (situação pela Central) e a DEC-115 (equipe).
- **Código antigo:** —
- **Origem:** #183 e #184 (achados N-11 e N-14 do catálogo de 22/10); respostas do Jean de 22/10/2026 (pergunta 15 e
  ajuste N-11 da segunda mensagem). PR 1 de 22/10/2026.
- **Mapa:** [painel](mapa/painel.md), [central](mapa/central.md)

### DEC-137
**Painel: o fim do link antigo (`?t=`) por uma chave na Central, `painel_link_antigo`**
- **Data:** 22/10/2026.
- **Decisão (`sql/060`):** a `rx_painel_token` só aceita o token do link antigo com a chave `painel_link_antigo` = SIM
  (começa SIM: nada muda no dia do Merge). Quando as clínicas que ainda entram pelo link tiverem criado a senha, o Jean
  desliga a chave em Central › Ajustes (um toque; ligar de novo também é um toque) e, daí em diante, só a sessão do
  painel (e-mail, senha e código) abre o 24, o 12, o 13, o 23 e o 32. O "criar a senha pelo link" do 29 continua (o
  código vai para o e-mail do cadastro). Os workflows 10, 13 (WhatsApp) e 26 leem o token interno no banco e não mudam.
- **Por quê:** a #139 esperava um PR só para o dia em que as duas clínicas criassem a senha; com a chave, o Jean decide
  o dia sem precisar de outro PR (pergunta 14).
- **Descartado:** tirar o `?t=` já (as clínicas sem senha ficariam sem painel); um prazo fixo no código.
- **Situação:** **substituída pela DEC-212** (12/11/2026: o `?t=` e a chave `painel_link_antigo` saíram no `sql/100`). Antes, **substituída em parte pela DEC-159** (26/10/2026): o Jean não vai desligar a chave; quando as clínicas tiverem a senha, um PR exclui o `?t=` de vez, com a chave. Completa a DEC-097. **Corrigida pela DEC-148:** a frase "os workflows 10, 13 (WhatsApp) e 26
  leem o token interno no banco e não mudam" estava errada (eles passavam pelo token e paravam com a chave em NAO, N-52);
  desde a DEC-148, eles usam um código de uso único, que não depende da chave.
- **Código antigo:** —
- **Origem:** #139 (item 1; o item 2, a reserva do link de pagamento, continua na Issue); respostas do Jean de 22/10/2026
  (pergunta 14). PR 1 de 22/10/2026.
- **Mapa:** [painel](mapa/painel.md), [clientes](mapa/clientes.md), [central](mapa/central.md)

### DEC-138
**`/email-recebido` (41): a assinatura do Resend conferida no banco, como a do Chatwoot**
- **Data:** 22/10/2026.
- **Decisão (`sql/060`, workflow 41):** o Webhook do `/email-recebido` guarda o corpo cru ("Raw Body") e responde 200 na
  hora, sempre; a assinatura svix do Resend (`svix-id`, `svix-timestamp`, `svix-signature`) é conferida no banco
  (`rx_resend_assinatura`), com o segredo e o modo em `config_segredos` (`resend_webhook_segredo`,
  `resend_webhook_modo`), no molde da DEC-119: começa em `observar` (conta, avisa 1 vez por dia e segue); o Jean cola o
  segredo (J-40, roteiro no README) e muda para `recusar` depois de ver os e-mails de verdade passarem. Contagem do dia
  em `estado_workflows` (`41_assinatura`, 30 dias).
- **Por quê:** o `/email-recebido` aceitava chamada de qualquer um (#71); o risco era baixo (o 41 busca o e-mail no
  próprio Resend), mas a porta ficava aberta para uma mudança futura.
- **Descartado:** conferir no n8n (o segredo ficaria numa credencial e nas execuções); recusar já, sem o modo observar
  (um erro de formato pararia os e-mails de Suporte sem ninguém ver).
- **Situação:** vigente, com a etapa do `recusar` abandonada pela **DEC-160** (26/10/2026): o 41 fica em `observar`. Completa a DEC-119 (o mesmo molde).
- **Código antigo:** —
- **Origem:** #71; respostas do Jean de 22/10/2026 (pergunta 17). PR 1 de 22/10/2026.
- **Mapa:** [site](mapa/site.md)

### DEC-139
**Clientes e painel: um aviso por formulário e go-live, e-mails que falham avisam, e-mail e telefones conferidos, IP pelo proxy e limites com trava**
- **Data:** 22/10/2026.
- **Decisão (`sql/060`, workflows 22, 23, 24 e 30):**
  - **um por vez**: o "Onboarding concluído" e o e-mail do link de conexão (22) e o "está no ar" e o "🚀 No ar" (23) saem
    uma vez por formulário e por go-live, não uma vez por pergunta da FAQ (C-03, C-04);
  - **e-mail que falha avisa**: o e-mail do link de conexão que não sai não trava a resposta (a página mostra o botão de
    conectar) e avisa em Clientes, sem o link (C-07); o "🚀 No ar" diz se o e-mail "está no ar" saiu (C-06);
  - **painel**: o "Salvar" confere o e-mail da conta e grava os telefones só com dígitos, como a Central (C-05); a
    pesquisa de satisfação em Resultados segue o recurso `pesquisa` (C-08); o registro do 24 lê o IP pelo `x-real-ip`
    (o proxy), como o 29 (C-10);
  - **trava**: o limite por minuto e por dia da API conta com a chave travada (C-09);
  - **`/link-pagamento`** (30) aceita só o site (`rxsync.com.br`), como os outros webhooks do site (N-15).
- **Por quê:** auditoria de 19/10 e cruzamento de 22/10 (#160, N-15).
- **Descartado:** conferir o `origem` (api, assistente) do 24 por um cabeçalho interno: o corpo só marca a ação da própria
  clínica, e mudar exigiria mexer no 13 e no 26 (risco aceito, anotado no mapa de clientes).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** #160 (C-03 a C-10) e N-15; respostas do Jean de 22/10/2026. PR 1 de 22/10/2026. (O N-02 já tinha saído com a
  DEC-119.)
- **Mapa:** [clientes](mapa/clientes.md), [painel](mapa/painel.md), [financeiro](mapa/financeiro.md)

### DEC-140
**Regras repetidas: nome com acento continua (P5), intervalo de 90 s num lugar só e as cópias conferidas pelo `verificar.mjs`**
- **Data:** 22/10/2026.
- **Decisão:**
  - **nome do paciente**: continua a decisão P5 do `sql/026` ("José" e "Jose" viram dois pacientes, e a clínica junta);
  - **intervalo**: o mínimo oficial entre mensagens iniciadas pela clínica é **90 s**, numa função só
    (`rx_reservar_envio`, `sql/060`; antes, 60 s); o 14 pede 90 s e o 28 sorteia de 90 a 180 s;
  - **cópias conferidas**: o `verificar.mjs` recusa o adaptador do Reservio diferente no "Executar ação" e no
    "Sincronizar" do 12 (até a marca "fim do código compartilhado") e uma ação do mapa `PAINEL` do 26 que o Porteiro do
    24 não aceita;
  - as outras regras repetidas da #82 (feriado no 24, assinantes na Central, campos na Central e no 24) ficam anotadas
    nos mapas, como antes; o SAIR do 11 e do 14 já é uma regra só desde a DEC-123.
- **Por quê:** a #82 lista regras escritas em dois lugares; as que podem divergir sem ninguém ver passam a ser
  conferidas.
- **Descartado:** tirar o acento de tudo (mudaria quem já está cadastrado); um sub-workflow só para o adaptador (mais uma
  chamada a cada 2 minutos).
- **Situação:** vigente. Completada pela DEC-173: o código compartilhado do 12 fica igual em quatro nós ("Executar ação", "Sincronizar", "Agenda do Reservio" e "Levar ao Reservio").
- **Código antigo:** P5 (decisão do `sql/026`).
- **Origem:** #82; respostas do Jean de 22/10/2026 (pergunta 18). PR 1 de 22/10/2026.
- **Mapa:** [atendimento](mapa/atendimento.md), [banco](mapa/banco.md), [clientes](mapa/clientes.md)

### DEC-141
**Publicação: o último commit publicado com sucesso no banco e só os SQL que faltam**
- **Data:** 22/10/2026.
- **Decisão (`sql/060`, workflow 00, `publicar.yml`, `scripts/publicacao.mjs`, `scripts/n8n_00.mjs`, `scripts/aplicar_sql.mjs`):**
  - o workflow 00, só com o `DEPLOY_TOKEN` e a prova do GitHub de que vem da `main` (DEC-106), responde também a dois
    pedidos da Action: `estado` (o último commit publicado com sucesso e os SQL já aplicados, nome e md5) e `publicado`
    (grava o commit; `rx_publicacao`, em `estado_workflows`, `00_publicacao`);
  - a Action lê o estado no começo, lista os workflows que mudaram **desde o último commit publicado** (o que ficou
    para trás numa publicação que falhou entra na seguinte; o "Run workflow" sem "todos" também passa a publicar) e manda
    ao 00 **só os SQL que faltam** (o que mudou depois de aplicado só avisa); a etapa 4, a última, grava o commit;
  - sem o estado (o 00 antigo, na primeira publicação depois deste PR, ou fora do ar), tudo continua como antes.
- **Por quê:** a publicação usava só o push atual: uma etapa que falhava deixava workflows para trás (18/10/2026, #142 e
  #143), e cada publicação mandava todos os SQL de novo (DEC-122) (#144).
- **Descartado:** uma tag no GitHub (a Action só lê o repositório, #97); guardar no próprio repositório (um commit do
  robô a cada publicação).
- **Situação:** vigente. Completa a DEC-106 e a DEC-122.
- **Código antigo:** —
- **Origem:** #144; respostas do Jean de 22/10/2026 (pergunta 20). PR 1 de 22/10/2026.
- **Mapa:** [sistema](mapa/sistema.md)

### DEC-142
**Miúdos: o 10 segue com o banco fora na assinatura, o "agora" fixo nos cenários do 25 e só a v6 dos Termos**
- **Data:** 22/10/2026.
- **Decisão:**
  - **N-06**: o "Assinatura vale?" do 10 continua se falhar; com o banco fora (depois das novas tentativas), a mensagem do
    paciente segue sem a conferência e nenhum aviso de assinatura sai (antes, ficava sem resposta);
  - **cenários do 25**: o simulador ganha `SIMULAR_AGORA` (só no teste: "12:00" = hoje ao meio-dia de Brasília), e os
    cenários que dependiam de rodar depois das 8h passam a qualquer hora;
  - **Termos**: só a v6 é aceita (`rx_termos_vigente`, `sql/060`, e o workflow 32); os aceites já gravados com a v5
    continuam valendo como prova do que a clínica viu.
- **Por quê:** sobras dos pacotes 1 a 3 (#169).
- **Descartado:** recusar a mensagem com o banco fora no modo recusar (o paciente ficaria sem resposta por uma falha
  nossa).
- **Situação:** vigente. Completa a DEC-119 e a DEC-113.
- **Código antigo:** —
- **Origem:** #169. PR 1 de 22/10/2026.
- **Mapa:** [atendimento](mapa/atendimento.md), [painel](mapa/painel.md)

### DEC-143
**Política de Privacidade v18: o que muda (prospecção só na saúde, prazos novos, Telegram sem dados, fornecedores e só promessas com prova) e quando vale**
- **Data:** 22/10/2026.
- **Decisão:** a Política v18 (`privacidade.html` do `rxsync`, PR 2 da ordem de 22/10/2026) diz o que o PR 1 aplicou e
  corrige o que não tinha prova:
  - **prospecção**: só clínicas, consultórios e profissionais de saúde (DEC-133); o SAIR vale por palavra solta ou por
    frase de saída (DEC-132); "quem já recebeu": 13 meses;
  - **prazos novos ou ajustados** (DEC-131, DEC-134): pedidos de exclusão do titular (`pacientes_exclusoes`) e da conta,
    5 anos depois do fim do contrato; quem sai da equipe do painel, 30 dias; convite vencido, 7 dias; chat do site, 180
    dias depois da última mensagem; registro da demonstração do antigo cliente Enterprise, 90 dias depois do último uso, com o IP só
    resumido; execuções do n8n com erro, 7 dias (as que dão certo não ficam); conversas no fim do contrato, enviadas a
    pedido ao e-mail do cadastro; painel aberto 15 dias depois do fim só para baixar os dados;
  - **Telegram**: sem dado de paciente nem do mini teste (DEC-134);
  - **contrato pago e parado**: a frase dos 30 dias vale só para o teste; quem pagou não é encerrado por prazo enquanto
    o contrato estiver pago (DEC-121);
  - **fornecedores** (seção 9): entram BrasilAPI (CEP e CNPJ), sslip.io (endereço do n8n) e Reservio (integração da
    agenda, por escolha da clínica); o Chart.js passa a ser servido pelo próprio site (sai o Cloudflare); o WhatsApp é
    "pela Evolution, conexão não oficial"; os quatro serviços (n8n, Postgres, Evolution e Chatwoot) na Hostinger, em
    São Paulo (J-34 confere antes do Merge do PR 2);
  - **só o que tem prova** (N-07): saem as promessas de cópia de segurança cifrada fora da produção, bases sem exposição
    à rede pública, produção separada de testes e termo de confidencialidade; voltam quando existirem (#100, #101);
  - sai o recado do "Quero conversar" da demonstração (N-13);
  - **vigência**: no dia da publicação; e-mail curto às clínicas (J-35, o texto vem no PR 2). Os Termos continuam na v6.
- **Por quê:** cada mudança do PR 1 que toca dado pessoal precisa estar na Política (DEC-083: cada promessa vira trava, e
  cada trava nova vira texto).
- **Descartado:** uma v18 só depois da IA da Central (os prazos novos já valem com o Merge do PR 1).
- **Situação:** vigente; aplicada no PR 2 (`rxsync` #76, Merge em 22/10/2026, vigente em 23/10/2026). Completada pela DEC-144.
- **Código antigo:** —
- **Origem:** respostas do Jean de 22/10/2026 (perguntas 3, 8, 9, 10, 11, 12, 13 e 21); #158 (N-13), #149, #99, #98, #101.
- **Mapa:** [site](mapa/site.md)

### DEC-144
**Política v18 também declara a IA da Central, tira o backup da seção 8 e cita o recebimento de e-mails pelo Resend**
- **Data:** 22/10/2026 (aplicada no `rxsync` #76); registrada em 23/10/2026.
- **Decisão:** a Política v18 (`rxsync` #76) diz, além do que a DEC-143 lista:
  - **IA da Central** (seções 3, 5, 6 e 8): a assistente de IA da Central RXSync, ferramenta interna da equipe, lê o que a
    Central já mostra sobre as clínicas clientes, os pedidos de demonstração e os contatos da prospecção (forma ampla);
    **nunca** CPF, CNPJ, senhas, chaves de acesso, dados de pacientes, nem o texto das conversas da prospecção e do teste ao
    vivo do site; só sugere e prepara (toda mudança depende da confirmação de uma pessoa); cada pergunta (até 500
    caracteres, sem a resposta) fica 12 meses. Base legal: legítimo interesse e execução de contrato. A IA em si é a DEC-145;
  - **backup** (N-19): sai também a linha "Cópias de segurança (backup)" da seção 8, como as promessas da seção 10 (N-07);
  - **Resend** (N-22): também recebe os e-mails enviados às caixas da RXSync (workflow 41);
  - **Telegram** (N-21): a exceção da DEC-123 (nome, telefone e motivo do paciente quando o aviso de urgência não chega à
    clínica) fica escrita na seção 6 e no e-mail aos clientes (J-35);
  - **demonstração do projeto sob medida** (a do antigo cliente Enterprise): descrita sem o nome do cliente (seções 3, 8 e 9).
- **Por quê:** cruzamento de 22/10/2026 (N-19 a N-22): a v18 precisava cobrir a IA da Central antes de ela ligar (#186,
  seção 3) e só dizer o que existe.
- **Descartado:** uma v19 só para a IA da Central (a v18 já estava aberta).
- **Situação:** vigente. Completa a DEC-143.
- **Código antigo:** —
- **Origem:** respostas do Jean de 22/10/2026 (plano do PR 2); [cruzamento de 22/10](auditorias/2026-10-22-cruzamento.md).
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

---

### DEC-145
**IA da Central: o banco conduz a conversa e roda as ferramentas, filtro do "nunca" na leitura e na proposta, nada muda sem o Confirmar**
- **Data:** 23/10/2026.
- **Decisão:**
  - **Onde roda:** workflow 06 (novo), chamado só pelo 04 com o número do pedido. O banco monta cada pedido à OpenAI
    (`rx_central_ia_pegar`: o modelo do 10 e do 13, o prompt e as duas ferramentas) e roda as ferramentas
    (`rx_central_ia_passo`) com a sessão guardada no pedido, nunca vinda da IA. Até 4 rodadas; na 4ª, sem ferramentas.
  - **Ferramentas:** `ler` (as telas da lista `rx_central_ia_leituras`, com as mesmas chaves `tela_*`) e `propor` (as
    ações da `rx_central_niveis`, menos as de fora). Ficam de fora: segurança (sessões, aparelhos, registro de acessos,
    senha), os números da prospecção, as chaves da API e os destinos de aviso, os dados da empresa (CPF, CNPJ, e-mail), os
    links do painel, a clínica de teste da cobrança, exportar, o que já é IA (simular e sugerir) e o histórico do painel.
  - **Filtro do "nunca"** (`rx_central_ia_limpar`), igual na leitura e na proposta: saem as chaves de CPF, CNPJ, senhas,
    tokens, segredos, IP, sessões, erros, textos de conversa, links e anotações; em todo texto que sobra, e-mail vira
    `a•••@dominio` e sequência de 8 ou mais dígitos (telefone, CPF, CNPJ) vira `[número oculto]`. O antes e o depois de
    uma proposta passam pelo mesmo filtro, e é assim que ficam guardados. A pergunta, o histórico e a resposta da IA
    também saem mascarados.
  - **Proposta nunca executa:** o banco calcula o antes, guarda a proposta (vence em 30 minutos) e só a roda pelo
    `proposta_confirmar`, que chama a `rx_central` como o botão (mesmo nível e mesmas chaves, DEC-085), com o Confirmar
    (no nível 3, o nome). Proposta com uma chave do "nunca" ou com um valor mascarado é recusada. O registro da ação
    leva `via: assistente` e o número da proposta.
  - **Chaves:** a IA só propõe ligar ou desligar as chaves de uma lista do que pode (`rx_central_ia_chaves`: as telas
    comuns, as edições cujas ações ela pode propor e as da prospecção e da demonstração). Ficam fora as de segurança, dos
    dados protegidos, dos pacientes e da clínica de teste da cobrança (`tela_cliente_sensivel`, `tela_cliente_completa`,
    `tela_cliente_asaas`, `tela_registro`, `tela_sessoes`, `tela_chaves_api`, `tela_agregados_pacientes`,
    `painel_link_antigo`, `chatwoot_webhook_modo`, `asaas_ambiente`, `cobranca_teste_cliente`), as do próprio assistente,
    a `prosp_ia`, as "só por SQL" e toda chave nova até um SQL a pôr na lista (ajuste do Jean na revisão do #187).
  - **Limites:** 100 perguntas por dia, 10 por minuto, 5 propostas por pergunta e 30 por dia.
  - **Registro:** cada pergunta (até 500 letras, mascarada, sem a resposta), os tokens e as rodadas no `central_registro`
    (`assistente_pergunta`), 12 meses.
  - **Falha:** a página recebe "não respondeu agora"; o 06 para pelo 01 com **só o tipo do erro** (ex.: "openai 500"),
    nunca a pergunta. O 06 não guarda execuções.
  - **Chaves:** `assistente_politica` = SIM (só por SQL, a v18 no ar); `tela_assistente` = NAO até o Jean ligar (nível 2,
    J-38), e só liga com a `assistente_politica`.
- **Por quê:** #186, seção 3, e os ajustes do Jean de 23/10/2026 (nada do "nunca" volta à IA por uma proposta; o aviso de
  falha só com o tipo do erro).
- **Descartado:** o nó "Agente" do n8n com ferramentas de Postgres (a sessão e a lista de ações ficariam no workflow, e o
  `verificar.mjs` não teria como conferir o filtro); copiar a `rx_central` inteira para a IA.
- **Situação:** vigente. A tela (o assistente ao lado e as propostas com "Confirmar") entrou no `rxsync` #77 (23/10/2026),
  com a página esperando até 4 min 30 s pela resposta (as 4 rodadas do 06).
- **Código antigo:** —
- **Origem:** #186; plano do PR 3 (23/10/2026); `sql/061`.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

---

### DEC-146
**Análise › Métricas: as 8 métricas, o MRR com o anual à vista dividido por 12 e o "Custo de IA (Central e prospecção)"**
- **Em parte, DEC-224** (01/12/2026): o custo de IA passa a ser só o do assistente da Central, "Custo de IA (assistente da Central)".
- **Data:** 23/10/2026.
- **Decisão:** a leitura `metricas` (chave `tela_metricas`, começa NAO) devolve:
  - MRR (mensal, anual parcelado e anual à vista dividido por 12; clínicas contratadas e no ar, sem a interna), pela
    `rx_central_valor_mes`;
  - pagantes no ar e ticket médio;
  - cancelamentos do mês (clínicas e receita perdida);
  - conversão de teste em contrato (90 dias) e dias até o go-live (média de 90 dias);
  - **"Custo de IA (Central e prospecção)"**: tokens da Central e da prospecção vezes o preço por mil tokens de
    Prospecção › Custos (J-37). A tela diz que o atendimento das clínicas não entra, porque o banco só conta as
    mensagens, e mostra ao lado o total de mensagens do atendimento no mês (`uso_mensagens`);
  - uso da IA da Central (perguntas, propostas e confirmadas no mês).
- **Por quê:** resposta do Jean de 23/10/2026 (pergunta 1 do plano do PR 3).
- **Descartado:** CAC e LTV (o banco não tem os custos de marketing).
- **Situação:** vigente. A tela entrou no `rxsync` #77 (23/10/2026). A receita mensal (MRR) passou a contar também a clínica contratada que já pagou e está em implantação: muda nessa parte pela DEC-188.
- **Código antigo:** —
- **Origem:** plano do PR 3 (23/10/2026); `sql/061`.
- **Mapa:** [central](mapa/central.md), [funcionalidades](mapa/funcionalidades.md)

---

### DEC-147
**Ficha da clínica na Central: a pausa feita pelo painel e os envios das conversas; "fora da saúde" no filtro e no lote dos públicos**
- **Em parte, DEC-224** (01/12/2026): a parte dos públicos da prospecção saiu.
- **Data:** 23/10/2026.
- **Decisão:**
  - a ficha da clínica (`rx_central_tela_cliente`) passa a trazer `pausa_painel` (quando e o papel de quem pausou pelo
    painel, dono ou equipe, sem o e-mail) e `conversas_envios` (os 5 pedidos mais recentes: data, situação, quantidade
    de mensagens e erro) (N-23);
  - nos públicos da prospecção, o filtro "Bloqueados" e o "pôr de volta" em lote conhecem o "fora da saúde" (N-27), como
    já conheciam o "não contatar", os clientes, as demonstrações e os órgãos públicos.
- **Por quê:** cruzamentos de 22 e 23/10/2026; o Jean decidiu pôr os dois no `sql/061`.
- **Descartado:** um PR só para cada um.
- **Situação:** vigente. A ficha mostra os dois campos desde o `rxsync` #77 (23/10/2026).
- **Código antigo:** N-23, N-27
- **Origem:** [cruzamento de 22/10](auditorias/2026-10-22-cruzamento.md); `sql/061`.
- **Mapa:** [central](mapa/central.md), [marketing](mapa/marketing.md)

---

### DEC-148
**Entre os workflows, um código de uso único pedido ao banco; a IA nunca escolhe a clínica; sai a entrada "ações" do 13**
- **Data:** 24/10/2026.
- **Decisão (`sql/062`, workflows 10, 13, 24 e 26):**
  - quando o 10 passa a pergunta do dono ao 13, quando uma ferramenta do assistente do dono (13) chama o painel (24) e
    quando a API do Enterprise (26) chama o painel (24), quem chama pede antes um código ao banco
    (`rx_painel_codigo_criar`): vale uma vez só, por 3 minutos, preso à clínica, a quem chama (dono ou api) e a quem
    recebe (13 ou 24). O banco guarda só o resumo (SHA-256), na tabela `painel_codigos`. O 13 e o 24 aceitam o código
    (`rx_painel_cliente`, `rx_painel_codigo_usar`) com a chave `painel_link_antigo` ligada ou desligada;
  - o código e a clínica nunca passam pela IA: nenhum `$fromAI` neles, nem no prompt. As 15 ferramentas do 13 chamam a
    "Ferramenta do assistente" do próprio 13 (por dentro do n8n; só o 13 pode chamar), com a ação fixa e a clínica do
    "Achar cliente"; ela confere o pedido, pede o código e chama o 24. Nas leituras, só os campos de cada uma seguem;
  - o 10, o 13 e o 26 não leem mais o token do painel (`token_autoedicao`), nem na linha inteira do cadastro, que vem
    pela `rx_cadastro_sem_token`;
  - sai a entrada "ações" do 13 pela internet (`/webhook/assistente-dono-acao`), que só o próprio 13 usava;
  - o `verificar.mjs` recusa: `$fromAI` na clínica, no código, no token ou na sessão; o token do painel no 10, no 13 e no
    26; a ferramenta do 13 com a clínica de outro lugar; o 10, o 13 e o 26 sem o código; a "Ferramenta do assistente"
    com duas saídas ao mesmo tempo ou com resposta de webhook (o último nó é a resposta).
- **Por quê:** com a chave `painel_link_antigo` em NAO, o token deixa de valer, e o dono pelo WhatsApp e a API do
  Enterprise parariam (N-52, auditoria de 23/10/2026). O plano A (chamar o 24 por dentro do n8n) foi testado num n8n
  2.44.6: o sub-workflow devolve a entrada do nó de resposta, não a resposta, e o 24 tem 14 respostas e vários caminhos
  em paralelo. O Jean escolheu o plano B (o código pelos webhooks de hoje) em 24/10/2026, com os requisitos acima.
- **Descartado:** chamar o 24 por dentro do n8n, refazendo o fim de cada caminho (frágil); deixar o token passar entre
  os workflows; um código que vale várias vezes.
- **Situação:** vigente. Corrige a DEC-137 (o trecho sobre o 10, o 13 e o 26). Com este PR no ar, o Jean pode desligar
  a chave `painel_link_antigo` (J-23) quando as clínicas tiverem criado a senha.
- **Código antigo:** N-52
- **Origem:** [auditoria de 23/10/2026](auditorias/2026-10-23-auditoria-completa.md) (#189); plano do PR B da #191;
  decisão do Jean de 24/10/2026; `sql/062`.
- **Mapa:** [atendimento](mapa/atendimento.md), [clientes](mapa/clientes.md), [painel](mapa/painel.md),
  [banco](mapa/banco.md)

---

### DEC-149
**Contatos do Chatwoot: saem com a clínica que sai, menos os protegidos; os que sobraram de antes, só com o "pode" do Jean**
- **Data:** 24/10/2026.
- **Decisão:**
  - no fim do teste ou do contrato, o 25 e o 31 apagam, junto com a instância e a caixa, os contatos da clínica no
    Chatwoot (os que só têm conversa na caixa dela). Nunca apagam um contato cujo telefone (DDD + 8 finais) seja de
    paciente de outra clínica que ainda não teve os dados apagados, nem um número de clínica (telefone, WhatsApp,
    reserva, urgência, alerta, dono e equipe), inclusive da própria clínica que sai (`rx_chatwoot_contatos_filtrar`,
    `sql/062`). Contato que não saiu vira aviso em Clientes;
  - os contatos sem nenhuma conversa que sobraram das clínicas que já saíram (e os do chat do site) ficam com o 03, pela
    chave `chatwoot_contatos_antigos`, que começa **NAO**: o 03 só conta, até 300 por dia, e manda ao Telegram uma vez
    quantos poderiam sair e quantos ficariam de fora por serem protegidos (paciente de outra clínica; dono, equipe ou
    número de clínica). Nada é apagado sem o "pode" do Jean (ligar a chave em Central › Ajustes). Ligada, o 03 avisa e
    só começa a apagar na limpeza do dia seguinte (20 horas depois), para dar tempo de desligar; termina com um aviso.
- **Por quê:** a Política (seção 8) e os Termos (19) prometem apagar os dados no fim; os contatos (nome e telefone de
  pacientes) ficavam no Chatwoot (N-33, auditoria de 23/10/2026). As proteções e a chave foram pedidas pelo Jean na
  revisão do plano do PR B (24/10/2026): o mesmo telefone pode ser paciente de duas clínicas, e um apagão errado no
  Chatwoot não tem volta.
- **Descartado:** apagar os antigos de uma vez, sem contagem; apagar também os contatos com conversa em outra caixa.
- **Situação:** vigente. A chave dos antigos está em NAO. **Completada na revisão de 24/10/2026:** antes de apagar
  qualquer contato, o 25, o 31 e o 03 conferem no Chatwoot (`/api/v1/profile`) que o `chatwoot_token` é de um
  administrador da conta. Se não for, ou se a conferência falhar, nada é apagado (o 03 só conta) e o Telegram avisa:
  com um token sem acesso a todas as caixas, a lista de conversas de um contato vem incompleta, e um contato com
  conversa pareceria sem conversa.
- **Código antigo:** N-33
- **Origem:** [auditoria de 23/10/2026](auditorias/2026-10-23-auditoria-completa.md) (#189); plano do PR B da #191;
  `sql/062`; workflows 03, 25 e 31.
- **Mapa:** [sistema](mapa/sistema.md), [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md),
  [central](mapa/central.md), [banco](mapa/banco.md)

---

### DEC-150
**Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras**
- **Data:** 24/10/2026.
- **Decisão (`sql/063`, workflows 20 e 32):**
  - o banco passa a conhecer a v7 antes de o site publicá-la (PR D antes do PR C: "Merge do C logo depois do Publicar
    verde do D"), sem mudar nada para as clínicas;
  - a chave `termos_v7` da Central começa NAO; ligar pede o nível 3 ("Termos v7" e a senha das últimas 12 horas). Na
    primeira vez que ela fica SIM, a data da troca é gravada uma vez (`estado_workflows`, `termos` / `v7_ligada_em`);
    mexer na chave depois não muda a data nem volta a vigente para a v6;
  - duas regras na `rx_termos_vigente`:
    - **contrato novo** (`aceitas_contrato`, o 20): antes da troca, a v6 ou a v7 que a pessoa viu; depois, só a v7. A v6
      que chega depois da troca (página antiga aberta) recebe 409 com "Os Termos mudaram. Recarregue a página para ver
      a versão nova", e nada é gravado. Versão inventada continua virando a vigente (N-62);
    - **quem já é cliente** (`aceitas`: o painel, a primeira senha do dono e o Asaas da clínica no 32): a v6 continua
      valendo durante os 30 dias do aviso (cláusula 20.2) e depois vira o aceite tácito da v7 (20.4);
  - o 32 só confere os Termos ao conectar o Asaas da clínica; criar o link, o aviso do Asaas e a rotina não conferem;
  - nenhum workflow tem lista de versões dos Termos escrita no código (o `verificar.mjs` confere).
- **Por quê:** o banco decide qual versão foi aceita; se o site e o banco virassem em momentos diferentes, alguém
  aceitaria uma versão e ficaria gravada outra. Pontos do revisor (24/10/2026) e respostas do Jean às perguntas dos
  planos do C e do D.
- **Descartado:** uma data fixa no SQL; usar o `atualizado_em` da chave; manter o C antes do D com uma janela errada.
- **Situação:** vigente. Depois de ligada a chave, não desfazer o PR D (o 32 antigo só aceitava a v6).
- **Código antigo:** —
- **Origem:** planos do PR C e do PR D da #191 (24/10/2026); `sql/063`.
- **Mapa:** [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md), [painel](mapa/painel.md),
  [central](mapa/central.md), [banco](mapa/banco.md)

---

### DEC-151
**Política v19 e Termos v7: sem promessa de backup diário nem de atualização periódica**
- **Data:** 24/10/2026.
- **Decisão:** o Jean decidiu seguir sem esperar a #100 (backup), a T-2 e as T-5 a T-8:
  - a v19 e a v7 **não prometem backup diário** (a promessa dos Termos 6.5 e do Anexo II, item 7, sai) e a
    "atualização periódica de imagens e dependências" sai (N-72);
  - o texto do Google Analytics, do TLS e da OpenAI fica como está; o N-34 fica fora (a v19 fica como a v18 no ponto do
    Telegram);
  - entram: o Resend no Anexo II (N-38), o clique e o `rx_ref` da prospecção (N-36), o "menor privilégio" e as bases
    transitórias como são hoje (N-72);
  - o e-mail de 30 dias às clínicas lista as mudanças em linguagem simples, inclusive que a promessa de backup saiu;
  - nos documentos, o backup aparece como "sem backup diário; promessa retirada na v7".
- **Por quê:** o backup diário (#100) ainda não está pronto; prometer o que não existe é pior do que não prometer.
- **Descartado:** esperar a #100; deixar o trecho em aberto.
- **Situação:** vigente. Quando o backup diário existir (#100), uma versão nova pode voltar a prometê-lo.
- **Código antigo:** N-38, N-72
- **Origem:** decisão do Jean de 24/10/2026; PR C da #191.
- **Mapa:** [site](mapa/site.md); `docs/lgpd/promessas.md`

---

### DEC-152
**CSP em todas as páginas do site; estilos livres só no chat e nos Termos v1 a v6; a demonstração do antigo cliente Enterprise fica de fora**
- **Data:** 24/10/2026.
- **Decisão (PR C da #191):** toda página publicada tem a regra de segurança do navegador (CSP), um commit e um teste
  por página; o `verificar_site.mjs` recusa página sem regra. Exceções escritas:
  - a página inicial e o `teste.html`: a regra segue o que o widget real do Chatwoot precisa (o script, a janela e a
    conexão `wss` em `app.rxsync.com.br`) e deixa os estilos livres, porque o widget põe os dele; os scripts continuam
    presos;
  - os Termos v1 a v6: só a regra, sem converter os `style=` (scripts presos ao resumo e ao próprio site; estilos
    livres); o texto fica idêntico, letra por letra, e nada guarda o resumo desses arquivos;
  - `central/fonte/pagina.html`: `default-src 'none'`;
  - a demonstração do antigo cliente Enterprise (a demonstração por link do antigo cliente Enterprise): fora da trava, porque não muda mais (DEC-153).
- **Por quê:** decisões do Jean de 23 e 24/10/2026 e pontos do revisor.
- **Descartado:** um PR extra só de CSP; trocar os 702 `style=` da demonstração do antigo cliente Enterprise.
- **Situação:** vigente. Completa a DEC-068 (a CSP da Central).
- **Código antigo:** N-39
- **Origem:** plano do PR C da #191 (24/10/2026).
- **Mapa:** [site](mapa/site.md)

---

### DEC-153
**O projeto do antigo cliente Enterprise não muda mais (o repositório vai ser excluído)**
- **Data:** 24/10/2026.
- **Decisão:** nada ligado ao projeto do antigo cliente Enterprise muda daqui em diante:
  - no repositório do antigo cliente Enterprise, nenhum PR, commit nem edição de Issue; o repositório vai ser excluído em breve;
  - no site, a demonstração dele (a demonstração por link do antigo cliente Enterprise) não muda;
  - no sistema, o workflow 42 e as tabelas `demo_*` não mudam;
  - continuam normais: a API do plano Enterprise (workflows 26 a 28) e os itens 210 e 211 do Projeto 1.
- **Por quê:** decisão do Jean de 24/10/2026.
- **Descartado:** —
- **Situação:** substituída por DEC-221 (30/11/2026: o projeto sai por inteiro). Antes: vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 24/10/2026; #191 (seção 3) e #89.
- **Mapa:** [site](mapa/site.md), [sistema](mapa/sistema.md)

---

### DEC-154
**E-mail recebido: o Telegram leva só o aviso e o domínio do remetente; o e-mail se lê no Resend**
- **Data:** 24/10/2026.
- **Decisão:** o workflow 41 manda ao Telegram (Suporte) só "📧 Chegou e-mail de alguém @dominio. Leia no Resend (Emails ›
  Received).", com só o domínio de quem mandou, em minúsculas (sem domínio reconhecível: "(remetente desconhecido)"). Não
  vão mais o endereço nem o nome do remetente, o destinatário, o assunto nem o texto. O 41 continua buscando o e-mail no Resend pelo `email_id`, para confirmar o remetente enquanto a
  assinatura está em `observar` (J-40).
- **Por quê:** um e-mail recebido pode citar paciente, e a Política promete o Telegram sem dados de pacientes (DEC-143).
  O Jean decidiu em 23/10/2026 fazer isso se o Resend mostrasse o e-mail inteiro no iPad; a resposta da T-2, em
  24/10/2026, foi "mostra".
- **Descartado:** tirar a busca no Resend (sem ela, o remetente viria só do aviso, que ainda não é recusado sem
  assinatura); mandar o assunto (pode citar paciente); mandar o endereço completo (pode ser de paciente).
- **Situação:** substituída por DEC-184: o aviso do e-mail recebido, com só o domínio do remetente, vai à Central › Avisos (Suporte), sem Telegram; o e-mail continua sendo lido no Resend.
- **Código antigo:** N-34.
- **Origem:** #71; auditoria de 23/10/2026 (#189, N-34); #167 (T-2); PR 2 da #89.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-155
**Cenário do simulador sem resultado esperado reprova; os que estavam assim ganharam o que conferir**
- **Data:** 25/10/2026.
- **Decisão:** o `scripts/rodar_cenarios.mjs` reprova o cenário sem `_espera` (o que precisa aparecer na saída), mesmo
  que tenha `_nao_espera`. Os 100 cenários que estavam sem `_espera` ganharam o que conferir, a partir do que cada um diz
  no `_sobre`. Os que dependiam de dados criados à mão ou de outro cenário rodar antes passaram a preparar os próprios
  dados no `(antes: …)` (o `scripts/cenarios/10_medicos_dados.sql` é novo, para a agenda por médico). Os textos que
  ficaram para trás (níveis de confirmação da DEC-066; a importação de pacientes que completa a ficha mais antiga)
  foram corrigidos para o que o código faz.
- **Por quê:** no pente fino de 25/10/2026, 100 dos 721 cenários rodavam sem conferir nada e passavam sempre; 25 deles
  nem chegavam ao que diziam testar (sem os dados, paravam em "link não vale" ou "clínica não encontrada").
- **Descartado:** só avisar (sem reprovar): o aviso não impede um cenário novo de entrar sem conferir nada.
- **Situação:** vigente.
- **Código antigo:** —.
- **Origem:** pente fino 2 (Parte 3: testes que passam sem testar).
- **Mapa:** [sistema](mapa/sistema.md)

### DEC-156
**Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor**
- **Data:** 25/10/2026.
- **Decisão:** as 13 decisões do Jean no plano do novo front ([`docs/front/plano.md`](front/plano.md), versão 7):
  - **escopo:** rebranding de todo o front, em ondas: o painel da clínica, o site (início, planos, privacidade, Termos
    vigentes e SEO), a entrada e a saída da clínica (contratar, onboarding, conectar, teste da assistente, excluir a
    conta), a Central, a demonstração por link (menos o app do paciente dentro dela) e os e-mails do n8n (só visual e
    texto). Fica de fora tudo do projeto do antigo cliente Enterprise (DEC-153) e as mensagens ao paciente no WhatsApp;
  - **nada novo:** muda a cara e a organização do que existe; no máximo botões ou organizações simples (o botão
    "Bloquear horário", que usa o mesmo `agenda_criar`; os primeiros passos em Hoje; Agenda › Horários em páginas).
    Ficam para depois (opcional): a busca por ações e campos, o "próximo horário livre", as estimativas em Resultados e
    o arrastar para remarcar. O que precisa de servidor vai para a seção "Fora do escopo" do `plano.md`, sem Issue;
  - **painel novo:** nasce em `rxsync.com.br/painel/`, montado de `painel/fonte/` por um script `montar` que recalcula a
    CSP, como a Central; 4 abas (Hoje, Agenda, Pacientes, Assistente; 3 no Essencial, sem Pacientes) e a Conta no
    perfil, com os 8 moldes de tela e o manual de montagem de [painel-novo](mapa/painel-novo.md). O
    `autoedicao.html` não muda até a troca (entrega 3); depois vira a página mínima que leva para `/painel/` com o mesmo
    `?t=`. Os caminhos que o servidor cita continuam com o mesmo nome; o único que muda de lugar é "Agenda › Integração" (workflow 12), que passa a ser Agenda › Horários › Integração e planilhas, e a busca do painel novo acha o nome antigo (lista em painel-novo.md, seção 3);
  - **o Âncora vira o sistema único** (o painel, o site, a Central e os e-mails), com as cores, a tipografia e as regras
    da P12: branco predominante, sem área grande em cor escura (o cabeçalho do painel e o menu lateral da Central ficam
    claros), a cor do logo `#0A5148` só em botão principal, link, foco e item selecionado, o verde só para "deu certo",
    Inter em tudo (Figtree só nos títulos do site) e a aparência "claro ou escuro", com claro de padrão (sai o
    "automático"). As cores e os tamanhos ficam num arquivo só, usado pela Central, pelo painel e pelo site;
  - **nomes:** "Assistente" (a dos pacientes), "Assistente de gestão" e "Assistente da Central"; a mesma coisa tem o
    mesmo nome no painel, no onboarding, na Central e nos e-mails (o dicionário está em
    [painel-novo](mapa/painel-novo.md#2-dicionário-de-nomes));
  - **comportamentos:** feriados e lembretes viram um controle só na tela; abrir a consulta já marca como vista; o
    "modo teste" passa a se chamar "Atendendo só no teste"; salvar ao sair de cada campo continua (só a grade de
    horários e as folhas têm botão "Salvar"); a FAQ editável pelo painel é sim, mas precisa de servidor ("Fora do
    escopo"), e o painel novo reserva o lugar em Assistente › O que ela sabe;
  - **como chega ao ar:** 9 PRs em 5 entregas, número fechado: (1) documentos, aqui; (2) o painel novo (`rxsync`) e o
    mapa, com o esqueleto em cinza aprovado pelo Jean antes da cor; (3) o piloto de 1 a 2 semanas na clínica de teste
    da RXSync e a troca; (4) a parte pública; (5) a Central, a demonstração e os e-mails. Nenhuma Issue nova e nenhum PR
    de correção: o andamento e o "Fora do escopo" ficam no `plano.md`; a correção pedida entra no PR aberto;
  - **medida:** as medidas do painel de hoje (aba "Pente fino") são a linha de base; as regras da P1 e da P12 viram teste
    automático no `verificar_site.mjs` e nos testes de tela (entrega 2).
- **Por quê:** o painel de hoje é um arquivo só (405 KB, 860 funções, 43 cores soltas), com 27% dos textos abaixo do
  contraste mínimo e 29% dos alvos de toque abaixo de 44 px, e cada tela foi montada de um jeito; pedir a uma IA para
  "redesenhar o layout" em cima dele só tapa buraco. O plano parte das tarefas de quem usa, depois do lugar de cada
  coisa e só no fim da aparência.
- **Descartado:** redesenhar em cima do `autoedicao.html`; trocar o painel de uma vez, sem piloto; dividir a Central em
  CRM, financeiro e marketing; o chat num balão flutuante ou numa aba própria (fica um ícone no alto, como na Central);
  a conversa com uma clínica real antes do design (o Jean aceitou o risco; o piloto faz esse papel); os valores escuros
  da P2 (passam na WCAG e falham no APCA); a barra "Salvar · Descartar" da P13 nas páginas de ajuste.
- **Situação:** vigente; **concluída em 26/10/2026** (as 5 entregas e os 9 PRs: #198; rxsync#81 e #199; rxsync#82 e #200; rxsync#83 e #201; rxsync#84 e #202). No caminho, duas mudanças do Jean registradas no `plano.md`: o piloto foi de 30 minutos na clínica de teste, sem as 1 a 2 semanas (26/10/2026), e entrou a identidade em todas as páginas (ícones, `theme-color` e prévia). Muda o visual da DEC-068 (fonte, cor principal, menu lateral claro, cantos, aparência sem
  "automático"); as seções da Central, a navegação, os níveis de confirmação (DEC-066) e a CSP continuam. Ajusta, sem mudar a regra delas: a DEC-097 (a página da entrada é o `/painel/`), a DEC-103 (o lugar da chave "Agenda por médico"), a DEC-117 e a DEC-125 (o visual do site e da demonstração) e a DEC-136 (a tela da Central passa a "Acessos recentes").
- **Código antigo:** —
- **Origem:** plano do novo front, versão 7 (25/10/2026), guardado em `docs/front/plano.md` no PR da entrega 1.
- **Mapa:** [painel novo](mapa/painel-novo.md), [painel](mapa/painel.md), [Central: sistema de design](mapa/central-design.md), [site](mapa/site.md), [clientes](mapa/clientes.md) (e-mails)

---

### DEC-157
**A assistente se apresenta pela frase que a clínica configura; sem texto fixo de emergência (o S6 não será feito)**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** o item S6 da #203 ("inteligência artificial" dito na apresentação e um texto fixo de emergência) **não
  será feito**. Quem decide como a assistente se apresenta continua sendo a frase que a clínica escreve em Assistente ›
  Como ela fala › Jeito de conversar › "Primeira mensagem" (`saudacao`), e a resposta de urgência continua sendo a que a
  clínica escreve em Assistente › O que ela pode fazer › Urgência e equipe. Nada muda no workflow 10 nem no 14:
  - o prompt do 10 continua acrescentando, na primeira resposta, que ela é "a assistente virtual da clínica, um
    atendimento automatizado e não uma pessoa" (se a frase da clínica já disser isso, não repete), como pedem a
    Cláusula 6.3(ii) dos Termos e a seção 5 da Política;
  - o pedido de falar com uma pessoa e as palavras de urgência continuam passando a conversa para a equipe (Termos,
    "Transbordo").
- **Por quê:** decisão do Jean (26/10/2026). A Resolução CFM nº 2.454/2026 (P9) pede que a IA se identifique como IA e
  ofereça atendimento humano; hoje ela já se identifica como atendimento automatizado e passa para a equipe, e o texto
  exato fica com a clínica, que responde pelo que divulga (Termos, Cláusula 7.1).
- **Descartado:** trocar "assistente virtual" por "inteligência artificial" no 10 e nos convites do 14; um texto mínimo
  fixo de emergência quando a clínica deixa o campo vazio (P9 e P4).
- **Situação:** substituída em parte pela [DEC-282](#dec-282) (06/12/2026): o prompt do 10 já não acrescenta "um
  atendimento automatizado e não uma pessoa"; na primeira resposta, ela se apresenta uma vez como a assistente virtual
  da clínica, sem "automatizado", e, se perguntarem se é pessoa ou robô, diz que é a assistente virtual (nunca nega ser
  IA). Continua valendo: a frase da clínica (`saudacao`) decide como ela se apresenta (o "automatizado" escrito pela
  clínica fica) e não há texto fixo de emergência. A FAQ da página inicial passou a dizer "se apresenta na primeira
  resposta como a assistente virtual da clínica e, se perguntarem, diz que não é uma pessoa" (`maria/conhecimento.md`,
  R-019). O modelo de avaliação de risco da 2.454 para as
  clínicas continua nas ideias para depois (#150).
- **Código antigo:** S6 (#203).
- **Origem:** #203, seção 1; `docs/front/plano.md`, "Fora do escopo" (S6) e P9.
- **Mapa:** [atendimento](mapa/atendimento.md), [painel novo](mapa/painel-novo.md)

### DEC-158
**Backup do banco: manual, feito pelo Jean**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** o backup do banco da RXSync fica **manual, feito pelo Jean** (a cópia manual como a de 24/10/2026, antes
  dos SQL de maior risco). Não haverá backup diário automático por enquanto. Nada muda nos Termos v7 nem na Política v19:
  a Cláusula 6.5 já diz que a RXSync não mantém rotina de backup diário e que comunicará o Cliente (Cláusula 20) se
  passar a manter cópias de segurança, com o prazo de guarda.
- **Por quê:** decisão do Jean (26/10/2026), que fechou a #100. A promessa de backup diário já tinha saído na v7
  (DEC-151), então nada mais depende disso.
- **Descartado:** ligar o backup automático do Postgres fora do servidor com teste de restauração (o "pronto quando" da
  #100).
- **Situação:** vigente. Recomendação (sem regra no código): cada cópia manual tem dados de pacientes; guardar só as
  mais recentes, num lugar com senha, e apagar as antigas. Voltar a ter backup automático e prometê-lo exige o aviso da
  Cláusula 20.
- **Código antigo:** J-04 (#167).
- **Origem:** #100 (fechada em 26/10/2026); #167 (J-04).
- **Mapa:** [sistema](mapa/sistema.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-159
**Link antigo do painel (`?t=`): excluído de vez num PR quando as clínicas tiverem a senha, sem a etapa de desligar a chave**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** o link antigo do painel não vai ser só desligado pela chave `painel_link_antigo` (DEC-137). Quando as
  clínicas que ainda entram por ele tiverem criado a senha (o sinal continua sendo o passo 1 do J-23: a lista das
  clínicas ativas sem a senha do dono vazia), um PR **exclui o `?t=` de vez**: os workflows 24, 12, 13 (pela página),
  23 e 32 passam a aceitar só a sessão do painel; o `/painel/` e o `autoedicao.html` param de ler o `?t=` e de mostrar
  a faixa "Crie sua senha"; a ação `senha_pedir_link` do 29 sai; a chave `painel_link_antigo` sai da Central e do banco.
  Ordem: o PR do sistema primeiro; o do site só depois da publicação verde. Até lá, nada muda: a chave continua SIM e o
  `?t=` continua valendo como dono.
- **Por quê:** decisão do Jean (26/10/2026): uma etapa a menos (desligar e, depois, ainda tirar o código) e nada de
  código morto esperando.
- **Descartado:** desligar a chave primeiro e excluir o código depois (o caminho da DEC-137).
- **Situação:** **concluída pela DEC-212** (12/11/2026, par 1 da #268). **Substitui em parte a DEC-137** (o "Jean desliga a chave" não vai acontecer; a chave existe
  até o PR que exclui o `?t=`). A DEC-148 (código de uso único do 10, 13 e 26) continua e é o que deixa o assistente
  do dono pelo WhatsApp e a API funcionando depois da exclusão.
- **Código antigo:** J-23, T-4 (#167); #139.
- **Origem:** #167 (J-23).
- **Mapa:** [painel](mapa/painel.md), [clientes](mapa/clientes.md), [central](mapa/central.md)

### DEC-160
**Resend: a recusa do `/email-recebido` (J-40) foi abandonada; o 41 continua em `observar`**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** o workflow 41 continua com a conferência da assinatura do Resend em `observar` (`resend_webhook_modo`):
  confere, conta e segue. Ninguém precisa ligar o `recusar`. O roteiro do README ("Segredo do webhook do Resend") fica
  como registro, para o caso de um dia mudar de ideia.
- **Por quê:** decisão do Jean (26/10/2026). O risco é baixo: o 41 busca o e-mail no próprio Resend pelo `email_id`
  (quem chamar o endereço sem ser o Resend não consegue inventar um e-mail), e o Telegram leva só o aviso e o domínio
  do remetente desde a DEC-154.
- **Descartado:** colar o segredo e ligar o `recusar` (J-40).
- **Situação:** vigente. **Substitui em parte a DEC-138** (a etapa "o Jean muda para `recusar`"); o resto da DEC-138
  (a conferência no banco, a contagem e o aviso de 1 vez por dia) continua. Se o segredo nunca foi colado, o 41 avisa
  no Telegram 1 vez por dia que ele "ainda não foi cadastrado" (motivo `sem_segredo`). **Desde o `sql/070` (S16 da
  #203), esse motivo só entra na contagem do dia, sem aviso**; os outros motivos continuam avisando.
- **Código antigo:** J-40 (#167); #71.
- **Origem:** #167 (J-40).
- **Mapa:** [site](mapa/site.md)

### DEC-161
**Credenciais (#94): a chave da cifra fica no banco, o `DEPLOY_TOKEN` fica como está, o Telegram num bot e num chat; a senha dos avisos internos fica para depois**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão (seção por seção da #94):**
  - **1. A chave que cifra os tokens do Reservio e as chaves do Asaas das clínicas** (`config_segredos`,
    `chave_integracao`) **fica no banco, como está**;
  - **2. O `DEPLOY_TOKEN`** não vai ser separado (um para o `/aplicar-sql`, outro para o `/notificar-github` e o
    `/central-github`) nem trocado agora: a porta que roda SQL já exige a prova do GitHub (token OIDC da Action da
    `main`, DEC-106) e avisa cada tentativa errada;
  - **3. O token do Chatwoot** foi trocado pelo Jean em 26/10/2026, com um usuário administrador (J-29, DEC-149);
  - **5. O Telegram** continua com um bot e um chat ("Telegram account");
  - **4. A senha própria para os avisos internos** (separar a chave geral da Evolution do cabeçalho do `/notificar`,
    `/acionar-equipe` e `/avaliacao`) **fica para depois**: é o único item que mantém a #94 aberta. Nada muda nela.
- **Por quê:** decisão do Jean (26/10/2026), seção por seção. Os riscos de cada uma estão escritos na #94 e nos pontos
  de atenção do mapa e ficam aceitos como estão.
- **Descartado:** levar a chave da cifra para uma credencial do n8n ou variável do servidor; separar e trocar o
  `DEPLOY_TOKEN` (J-28); um bot e uma credencial por categoria no Telegram.
- **Situação:** vigente. A rotina do README ("Trocar o DEPLOY_TOKEN", a cada 6 meses e quando alguém com acesso sair)
  continua escrita para quando o Jean quiser. (Atualizado no pente fino da camada 7: o Telegram saiu na DEC-184; o resto vale.)
- **Código antigo:** J-28, J-29, J-30, T-9, T-10 (#167); #80, #95, #108, #146 (fechadas na #94).
- **Origem:** #94 (decisões do Jean de 26/10/2026 no topo da Issue).
- **Mapa:** [sistema](mapa/sistema.md), [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-162
**API oficial do WhatsApp: não (a DEC-029 fica)**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** a RXSync não vai migrar as clínicas para a API oficial da Meta agora. Continua a Evolution com o
  WhatsApp não oficial (`WHATSAPP-BAILEYS`). O site continua sem prometer "API oficial" nem "sem risco de bloqueio"
  (P6).
- **Por quê:** decisão do Jean (26/10/2026), com os custos da P10 à vista (cerca de R$ 90 a 110 por mês para uma clínica
  média, modelos aprovados para os lembretes).
- **Descartado:** migrar as pagantes primeiro e as novas pela "coexistência" (P10).
- **Situação:** vigente. A DEC-029 continua como está (a troca fica só anotada como decisão futura). O risco de
  banimento do número da clínica continua escrito nos Termos e na P10.
- **Código antigo:** —
- **Origem:** #203, seção 4; `docs/front/plano.md`, P10.
- **Mapa:** [README do mapa](mapa/README.md)

### DEC-163
**Prospecção: a RXSync manda a primeira mensagem, como foi construída; quem liga as chaves é o Jean**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** o caminho "o médico escreve primeiro" (P10) não será seguido. A prospecção continua **como foi
  construída**: a RXSync manda a primeira mensagem pelos números `prospec-` separados dos números das clínicas
  (DEC-071), com SAIR em toda mensagem e o "não contatar" permanente (DEC-073, DEC-132), os limites por dia, horário e
  contato (DEC-072), só clínicas, consultórios e profissionais de saúde (DEC-133). **Nenhuma chave é ligada nesta
  decisão:** a busca, a IA e o disparo continuam desligados até o Jean ligar pela Central. A base legal (legítimo
  interesse) fica decidida sem advogado pela DEC-167, com a revisão de 27/10/2026 do
  `docs/lgpd/prospeccao-balanceamento.md`.
- **Por quê:** decisão do Jean (26/10/2026). As travas do banco já cumprem as regras 4 a 6 da P10 (transparência, SAIR,
  lista de bloqueio, número separado, poucas mensagens).
- **Descartado:** anúncio que leva ao WhatsApp ou e-mail pedindo autorização antes da primeira mensagem (P10, regras 1 e
  2).
- **Situação:** vigente. Riscos aceitos e escritos: os Termos do WhatsApp pedem o consentimento antes da mensagem da
  empresa (risco contratual com a Meta, de banimento dos números `prospec-`), e a ANPD já multou disparo em massa
  (P10). A assinatura da revisão de 18/10 (J-27) e a chave do "Sugerir melhorias" continuam com o Jean.
- **Código antigo:** —
- **Origem:** #203, seção 4; `docs/front/plano.md`, P10.
- **Mapa:** [marketing](mapa/marketing.md)

### DEC-164
**Taxa de implantação de R$ 999: mantida e explicada no site**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** a taxa de implantação continua R$ 999, uma única vez, no plano mensal, cobrada só depois da implantação
  aprovada pela clínica (Termos, Cláusula 11.1), e isenta no anual (Cláusula 4.3). O site passa a explicar em poucas
  palavras o que ela inclui, onde o visitante decide (nos planos e numa pergunta das Dúvidas), sem prometer nada que
  não aconteça.
- **Por quê:** decisão do Jean (26/10/2026). A P6 mostrou que a taxa está acima da concorrência (a Cloudia cobra a
  partir de R$ 700; a PixelJarbas, nada) e que a maior reclamação contra os concorrentes é a implantação lenta: o que
  a taxa paga precisa estar claro.
- **Descartado:** baixar ou tirar a taxa (P6).
- **Situação:** substituída por DEC-182 (31/10/2026): a implantação vira o serviço opcional "Implantação completa".
  correção de "no plano anual, não há implantação" para "isenta"). Preço continua só na tabela `precos`.
- **Código antigo:** —
- **Origem:** #203, seção 4; `docs/front/plano.md`, P6.
- **Mapa:** [site](mapa/site.md)

### DEC-165
**Plano Gestão: o selo continua "Recomendado"**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:** o selo do Gestão na página inicial e na contratação continua "Recomendado". Não vai virar "Mais
  escolhido".
- **Por quê:** decisão do Jean (26/10/2026). "Mais escolhido" só seria verdade com um número real (a recomendação da
  #203 era esperar pelo menos 10 clínicas pagantes com a maioria no Gestão); "Recomendado" é a opinião da RXSync e não
  precisa de prova (DEC-111).
- **Descartado:** "Mais escolhido" quando houver o número.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** #203, seção 4; `docs/front/plano.md`, P7.
- **Mapa:** [site](mapa/site.md)

### DEC-166
**Teste grátis: libera tudo do Gestão e segue a jornada da P5 (QR no dia 0, resumo diário, pagamento no dia 5)**
- **Data:** 26/10/2026 (registrada em 27/10/2026).
- **Decisão:**
  - durante o teste grátis, a clínica usa **tudo o que o plano Gestão libera**, qualquer que seja o plano escolhido no
    cadastro; o Enterprise fica de fora (DEC-063: o Enterprise não se libera). A liberação vem da `rx_recursos` (nunca do
    nome do plano, DEC-063 e DEC-102). No fim do teste, a clínica é avisada do que o plano escolhido não inclui;
  - a jornada do teste segue a P5: o QR e o teste da assistente no dia 0 (o resto do onboarding depois), um resumo
    diário do que a assistente fez e o pedido de pagamento no dia 5, com os números da clínica;
  - as regras do teste nos Termos (Cláusula 4.11: 7 dias do go-live, aviso por e-mail antes do fim, sem cobrança sem
    confirmação) não mudam.
- **Por quê:** decisão do Jean (26/10/2026), que deixou a jornada com o Claude. A P5 mostra que a clínica decide quando
  vê números da própria agenda; a P7 recomenda liberar tudo no teste e avisar no fim o que o plano não inclui.
- **Descartado:** o teste com o plano escolhido (como era até aqui).
- **Situação:** vigente. Aplicada no `sql/068` e no workflow 25 (PR F de 27/10/2026; o 22 e o 23 não precisaram mudar):
  - **quem já está em teste no dia do Merge não muda nada:** o teste "novo" é o aceito depois do `sql/068` (a hora fica
    em `estado_workflows`, `teste_gestao`/`desde`); para os outros, o plano escolhido e os e-mails de sempre até o fim;
  - **liberar o Gestão:** `rx_teste_libera` dentro da `rx_recursos`, enquanto o teste não termina (no "Teste encerrado",
    suspenso, cancelado ou com os dados apagados, volta ao plano escolhido); 2.000 nas informações extras; a clínica
    interna fica de fora;
  - **QR no dia 0:** o teste de 7 dias já começa no go-live (Cláusula 4.11); o 25 manda, no fim do dia do cadastro (às
    18h), se o WhatsApp ainda não foi conectado, o e-mail "Conecte o WhatsApp hoje e comece o teste" com o próximo
    passo. O formulário de configuração continua antes do QR (mudar a ordem mexeria no site e nos workflows 21 e 22);
  - **resumo diário:** do dia seguinte ao go-live até o último dia, depois das 8h, por e-mail, com as mensagens de
    pacientes, as consultas marcadas pela assistente e as presenças confirmadas de ontem; um por dia e só quando não há
    outra ação; sem nenhum dado de paciente;
  - **pagamento no dia 5:** é o aviso de 2 dias antes do fim, que já existia (o workflow 30 manda o link de pagamento);
    no teste novo ele ganha os números do teste e, no Essencial, a lista do que o plano não inclui (também no e-mail do
    fim). WhatsApp antes de e-mail (P5) ficou de fora: a RXSync não tem um número para escrever às clínicas.
  Completa a DEC-063.
- **Código antigo:** —
- **Origem:** #203, seção 4; `docs/front/plano.md`, P5 e P7.
- **Mapa:** [clientes](mapa/clientes.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-167
**Jurídico sem advogado: cada ponto decidido pelo caminho mais cuidadoso que o código já cumpre; rever com um advogado no futuro**
- **Data:** 26/10/2026 (decisão do Jean); pontos definidos em 27/10/2026.
- **Decisão:** a RXSync não contrata advogado por enquanto. Cada ponto que esperava o advogado foi decidido pelo caminho
  mais cuidadoso que o código já cumpre ou que dá para cumprir **sem mudar a Política v19 nem os Termos v7**, e fica
  marcado "decidido sem advogado em 26/10/2026; rever com um advogado no futuro". Os pontos e o caminho de cada um:
  - **os 17 pontos do `docs/lgpd/pontos-juridicos.md`:** a decisão de cada um está no próprio arquivo;
  - **depoimentos:** o bloco do site continua escondido. Quando houver, sóbrios, sobre a agenda e o tempo da equipe,
    sem resultado clínico, com autorização por escrito, primeiro de uma secretária ou gestora (Res. CFM nº 2.336/2023 e
    2.454/2026, P9);
  - **contrato de operador LGPD:** o Anexo II dos Termos v7 já faz esse papel, aceito em ato próprio e distinto (Cláusula
    1.1): papéis (item 1), instruções documentadas do controlador (item 1; art. 39 da LGPD), obrigações da operadora
    (item 6), segurança (item 7), suboperadores (item 9), retenção (item 10) e incidentes (Cláusula 13.4 e item 11). Quem
    já é cliente aceita as versões novas pelo painel (DEC-113);
  - **documento de governança da IA para as clínicas** (Anexo III da Res. 2.454): fica nas ideias para depois (#150);
  - **devolução junto do link de pagamento:** quem responde pela devolução ao paciente é a clínica. O Anexo II, item 9.2,
    diz que o Asaas é escolhido e controlado pela clínica, "que responde (…) pela relação com os seus pacientes nos
    pagamentos", e que a RXSync não recebe nem movimenta valores; o painel diz o mesmo (Agenda › Horários › Receber dos
    pacientes: "O dinheiro cai direto na conta da clínica") e que nada é cancelado sozinho. A clínica pode pôr a sua regra
    de cancelamento e devolução na "Frase que vai junto" do link. Os textos estão certos; nada muda;
  - **legítimo interesse da prospecção** com a primeira mensagem da RXSync (DEC-163): decidido, com a revisão de
    27/10/2026 do balanceamento (o que falta está escrito lá). A assinatura do J-27 e a chave do "Sugerir melhorias"
    continuam com o Jean;
  - **prazo do cadastro da clínica (#190):** DEC-168;
  - **confidencialidade e as provas da #101:** DEC-169.
- **Por quê:** decisão do Jean (26/10/2026). Escolher sempre o caminho mais cuidadoso que já existe deixa a RXSync
  cumprindo o que a Política e os Termos dizem hoje, sem promessa nova.
- **Descartado:** esperar um advogado para cada ponto (a #190 e o item "Advogado" da #203 estavam parados por isso).
- **Situação:** vigente. Os pontos que só se resolveriam mudando a Política ou os Termos ficaram listados no PR que
  registrou esta decisão (nenhum texto foi mudado).
- **Código antigo:** J-47 (#167); item "Advogado" da #203, seção 4.
- **Origem:** #203, seção 4; #190; #101; `docs/lgpd/pontos-juridicos.md`; `docs/lgpd/prospeccao-balanceamento.md`.
- **Mapa:** [funcionalidades](mapa/funcionalidades.md), [marketing](mapa/marketing.md)

### DEC-168
**Cadastro da clínica: 5 anos depois do fim do contrato (ou do teste), saem os dados pessoais; ficam o código, as datas, o plano e os aceites**
- **Data:** 27/10/2026 (decidido sem advogado em 26/10/2026; rever com um advogado no futuro).
- **Decisão:**
  - **prazo:** 5 anos contados do fim do contrato ou do encerramento do teste. O contratado que "pagou e parou" (#73)
    conta do dia em que o contrato foi encerrado;
  - **o que sai:** os dados pessoais do `cadastro`: nome, CPF ou CNPJ, razão social, telefones, e-mail, endereço e os
    dados do representante e do responsável técnico (o que identifica uma pessoa ou a empresa dela);
  - **o que fica:** o código da clínica, as datas, o plano, a situação e o registro dos aceites (em `aceites_registro`,
    a cópia fixa do aceite, feita antes da limpeza se ainda não existir, e em `aceites_documentos`; como a
    `conta_exclusoes` já faz com os pedidos de exclusão), como prova (Termos, Cláusula 1.3: o registro do aceite por no
    mínimo 5 anos). O registro do aceite guarda o nome, o CPF e o IP de quem aceitou: rever com um advogado se ele
    também deve sair depois de um prazo (prescrição);
  - a rotina roda sozinha no workflow 03 (ou na `rx_limpeza_prazos`), por um SQL novo, com cenário no simulador.
- **Por quê:** é o que a Política v19 já diz (seção 8: "durante o contrato e, depois dele, (…) em regra, 5 anos"; "o
  registro do aceite dos Termos é mantido como prova"), sem mudar o texto. Fecha o achado N-71.
- **Descartado:** apagar a linha inteira do `cadastro` (o código da clínica é a chave das provas que ficam); esperar o
  jurídico (J-47).
- **Situação:** vigente. Aplicada no `sql/065` (PR B de 27/10/2026): `rx_cadastro_cinco_anos`, chamada pela
  `rx_limpeza_prazos` no workflow 03; o fim é o `expurgo_em` menos 15 dias (o 25 e o 31 gravam o `expurgo_em` 15 dias
  depois do fim e zeram as outras datas do contrato); cenário `03_cadastro_5_anos`.
- **Código antigo:** N-71 (#189); ponto jurídico 14.
- **Origem:** #190; #203, seção 4.
- **Mapa:** [sistema](mapa/sistema.md), [banco](mapa/banco.md)

### DEC-169
**Promessas de segurança (#101): TLS e OpenAI com prova; termo de confidencialidade pronto para quando houver colaborador; a #101 fecha**
- **Data:** 27/10/2026.
- **Decisão:**
  - **TLS 1.2 ou superior (Anexo II, item 7):** prova do T-6 (SSL Labs, 27/10/2026): nota A em `app.rxsync.com.br`,
    `api.rxsync.com.br` e no endereço do n8n, só TLS 1.2 e 1.3;
  - **não treinar modelos de terceiros (Anexo II, item 6(ii); Política 4.3):** prova do T-7 (o Jean conferiu em
    26/10/2026 que o compartilhamento para treino está desligado na conta da OpenAI);
  - **registros de acesso dos servidores (n8n, Chatwoot, Dokploy):** não dá para provar de fora; fica anotado como está
    no `docs/lgpd/promessas.md` (Central e painel: 12 meses, com prova no código);
  - **termo de confidencialidade (Anexo II, item 6(vii)):** hoje só o Jean trata os dados (registrado no
    `docs/lgpd/promessas.md`). O modelo do termo fica em `docs/lgpd/termo-confidencialidade.md`, para assinar quando
    houver colaborador, antes de qualquer acesso;
  - a #101 fecha por decisão do Jean.
- **Por quê:** era o que faltava na tabela da #101 que dava para provar ou registrar daqui.
- **Descartado:** manter a #101 aberta até conferir os registros dos servidores.
- **Situação:** vigente. Decidido sem advogado em 26/10/2026 (DEC-167); rever com um advogado no futuro.
- **Código antigo:** T-6, T-7 (#167).
- **Origem:** #101; #167.
- **Mapa:** [funcionalidades](mapa/funcionalidades.md)


### DEC-170
**Desmarcar "vista" e desfazer o cancelamento pelo painel: só com o horário livre e no futuro; nenhuma mensagem ao paciente**
- **Data:** 27/10/2026.
- **Decisão (`sql/066`, workflow 24, `rxsync` painel):**
  - **desmarcar "vista" (S10):** na consulta confirmada (não bloqueio), "Marcar como não vista" volta a mostrar a consulta
    como nova em Hoje e no filtro Novos (`agenda_visto_desfazer`);
  - **desfazer o cancelamento (S13):** na consulta cancelada, "Desfazer o cancelamento" (nível 2, com confirmação) volta a
    consulta a confirmada só se: for da clínica; não for bloqueio (para fechar o horário de novo, "Bloquear horário"); não
    tiver vindo do Reservio nem estar ligada a ele; ainda for no futuro; o horário continuar livre (a mesma conta de
    conflito da agenda, `rx_ocupado`, por médico no modo médicos); e a vaga não estiver oferecida agora a alguém da lista
    de espera (`agenda_cancelar_desfazer` → `rx_agenda_cancelamento_desfazer`);
  - **o que volta como estava:** os lembretes já enviados, a presença confirmada, o pagamento e o link (é como se o
    cancelamento não tivesse acontecido). **Nenhuma mensagem vai ao paciente** na hora; os lembretes que ainda faltam
    seguem a regra de sempre;
  - **registro:** as duas ações entram no `painel_registro` (nó "Registrar ação (painel)" do 24, com a pessoa e o papel);
    a equipe também pode (como "vista" e "cancelar"); o Telegram (Painel) recebe "↩️ Cancelamento desfeito pela
    equipe"; no Enterprise com avisos ligados, o sistema da clínica recebe "agendou" pelo gatilho de sempre.
- **Por quê:** S10 e S13 da #203 (as ações 34 e 36 do painel novo não tinham volta). Onde a regra não estava escrita,
  ficou o caminho mais conservador: recusar quando há qualquer dúvida sobre a vaga (oferecida, ocupada, passada, do
  Reservio) e não mandar nada ao paciente.
- **Descartado:** desfazer com o horário ocupado (encaixe), como o "forçar" da nova consulta; mandar ao paciente uma
  mensagem "sua consulta voltou"; desligar os lembretes da consulta desfeita (ficariam diferentes do que eram antes do
  cancelamento, que a equipe faz sem avisar o paciente).
- **Situação:** vigente.
- **Código antigo:** S10, S13 (#203).
- **Origem:** #203, seção 1; `docs/front/plano.md`, "Fora do escopo".
- **Mapa:** [painel](mapa/painel.md), [painel novo](mapa/painel-novo.md), [banco](mapa/banco.md)


### DEC-171
**"Atendendo só no teste" ao abrir o painel e "Precisam de você" em Hoje (pedido de pessoa e urgência), com prazo de 30 dias**
- **Data:** 27/10/2026.
- **Decisão:**
  - **S1:** o `abrir` do workflow 24 diz se a assistente está "Atendendo só no teste" (`conta.atendendo_teste`): a clínica
    está no ar, tem a caixa do WhatsApp e a caixa em uso é outra (a do teste, que o 23 pôs ao tocar em "Testar"). O
    painel mostra a faixa logo ao abrir, com o "Voltar a atender no WhatsApp" de sempre;
  - **S3 (`sql/067`):** cada vez que a assistente aciona a equipe (ferramenta `acionar_equipe` do 10), além do aviso no
    WhatsApp de avisos, grava um chamado em `atendimento_chamados` (o nome que o paciente disse, o telefone só com
    dígitos, o motivo em 1 ou 2 frases, o mesmo do aviso, sem diagnóstico, e se o aviso chegou). Uma linha aberta por
    conversa (o paciente que chama de novo atualiza a mesma; urgência nunca volta a atendimento); o ambiente de teste do
    painel não grava. Em Hoje › Precisa de você, no alto, aparecem os abertos das últimas 48 horas, a urgência
    primeiro, com "Abrir no WhatsApp" e "Resolvido" (equipe e dono; o "Resolvido" grava quem e quando, e vai para o
    `painel_registro`). Os chamados saem em 30 dias e na hora em que a clínica fica com os dados apagados (03);
  - nada muda no aviso pelo WhatsApp nem no silêncio da IA; o Telegram não recebe nada novo.
- **Por quê:** S1 e S3 da #203 (P4: o pedido de uma pessoa precisa de um lugar na tela onde nada se perde; a clínica
  podia ficar sem atendimento no WhatsApp sem perceber depois de recarregar o painel).
- **Descartado:** o segundo aviso se ninguém assumir, o "Devolver para a IA" e a linha do tempo da conversa (P4; ficam
  na #203); tirar o chamado sozinho quando a equipe responde no WhatsApp (o 10 não tem esse sinal com segurança);
  guardar o chamado até o fim do contrato (30 dias bastam para a tela de Hoje).
- **Situação:** vigente.
- **Código antigo:** S1, S3 (#203).
- **Origem:** #203, seção 1; `docs/front/plano.md`, "Fora do escopo" e P4.
- **Mapa:** [painel](mapa/painel.md), [atendimento](mapa/atendimento.md), [banco](mapa/banco.md), [painel novo](mapa/painel-novo.md)

---

### DEC-172
**Guias do site: poucos guias úteis, publicados aos poucos, um PR por guia, com fonte em Markdown, montador, rascunho, endereço fixo e nenhum JavaScript**
- **Data:** 28/10/2026.
- **Decisão:**
  - **estratégia de conteúdo:** a seção Guias (`rxsync.com.br/guias/`) responde dúvidas reais da recepção e do dono da
    clínica sobre o atendimento pelo WhatsApp, a agenda e as regras. São poucos guias, escritos um a um e publicados aos
    poucos; nada de páginas em escala nem de texto gerado em lote. Cada guia tem uma pesquisa-alvo, uma resposta curta no
    começo, fonte para todo número e uma chamada para o teste grátis com a origem do clique (`guia-<endereço>`, S15). Não
    entram: "melhor", "garante", "100%", assunto clínico e o tema "WhatsApp oficial ou não oficial" (DEC-029). A lista de
    trabalho, com os 12 assuntos, fica em `docs/front/guias.md`;
  - **jeito de publicar (no `rxsync`):**
    - a fonte de cada guia é um Markdown em `guias/_fonte/<endereço>.md`, com um cabeçalho (título, descrição, endereço,
      tema, pesquisa-alvo, datas, perguntas frequentes, relacionados, rascunho) e o texto com as 10 peças do molde. A
      pasta começa com "_", e o GitHub Pages (Jekyll) não publica pasta assim (conferido com o Jekyll do GitHub Pages);
    - o `scripts/guias_montar.mjs` gera as páginas com o `guias/_fonte/molde.html` (o topo e o rodapé do site e as 10
      peças) e o `assets/ancora/guias.css` (o Âncora), o `sitemap.xml` e o link "Guias" do site. A página Guias e esse
      link só existem com pelo menos um guia publicado;
    - **rascunho:** a página é gerada com noindex e fica fora do sitemap, da página Guias e dos relacionados;
    - **endereço fixo:** depois de publicado, o endereço nunca muda; o `verificar_site.mjs` compara com o sitemap da `main`;
    - **nenhum JavaScript:** o índice do celular e o menu usam `<details>`; a regra de segurança dos guias não deixa
      rodar script nenhum, e não há Google Analytics nem chat nos guias;
    - **um PR por guia**, com o mapa no `rxsync-sistema` só quando muda o molde ou o montador; o primeiro guia de verdade
      tira o guia de exemplo.
- **Por quê:** a página inicial não responde as perguntas que as clínicas fazem no Google antes de conhecer a RXSync; um
  guia útil por vez, com fonte e sem promessa, segue o que o site já cumpre (DEC-111) e cabe no jeito de publicar do site
  (GitHub Pages, sem servidor). A medição depende do J-25 (Search Console).
- **Descartado:** um gerador de site (Jekyll com tema, Eleventy): mais uma ferramenta e páginas fora do Âncora e da regra
  de segurança; JavaScript para o índice; publicar vários guias de uma vez.
- **Situação:** vigente.
- **Código antigo:** —.
- **Origem:** pedido do Jean em 28/10/2026 (desenho aprovado: a página de guia, a página Guias e as 10 peças); "Guias da
  RXSync: pesquisa de conteúdo e SEO" (documento do Jean); índice da #89.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-173
**Reservio manda nos horários: serviços marcados pela clínica, horários e duração do Reservio na hora, reserva criada antes de confirmar, equipe pelo mesmo caminho, pendências para o que a API não faz**
- **Data:** 28/10/2026.
- **Decisão:** as 5 recomendações da #220, aceitas pelo Jean em 28/10/2026, e como a integração passa a funcionar.
  1. **Serviços:** a assistente só oferece os serviços do Reservio que a clínica marcou na tela da integração (Agenda ›
     Horários › Integração e planilhas › Reservio), cada um com um "quando usar" curto (até 200 letras) e a marca de
     convênio. Os de convênio só aparecem depois que o paciente diz o convênio. Fica no banco (`integracoes_agenda.servicos_ia`,
     `sql/078`). Some a escolha de "um serviço só" (a coluna `servico_id` antiga entrou na lista e não é mais usada).
  2. **Escolha:** a assistente deduz o serviço pela conversa e confirma; se não der, pergunta o mínimo, uma coisa por vez
     (online ou presencial, primeira vez ou retorno, particular ou convênio). Antes de confirmar, diz o serviço, o dia, a
     hora e com quem.
  3. **Equipe:** com o Reservio conectado, a equipe continua criando, remarcando, cancelando e bloqueando pelo painel, e o
     assistente de gestão (workflow 13) e a API (26 a 28) também, pelo mesmo caminho (workflow 24 → workflow 12, "Quando
     chamado pelo 24"). A Nova consulta pede ao Reservio os horários livres do serviço e mostra o profissional.
  4. **Profissional:** com mais de um, a assistente oferece o primeiro horário livre de qualquer um e diz com quem é; só
     pergunta ou filtra se o paciente citar um nome. A ocupação é por profissional: a consulta de um não bloqueia o outro.
  5. **Conta de teste:** o teste é com uma conta do Reservio só para teste, nunca a de uma clínica. A clínica de teste
     interna só conecta com a confirmação "esta conta do Reservio é só de teste" (`teste_confirmado_em`).
  Como funciona, conferido na documentação da API v2 do Reservio em 28/10/2026:
  - **Horários e duração vêm do Reservio, na hora** (`availability/booking-slots` por serviço e, se houver, por
    profissional). A grade copiada e a duração das regras da RXSync não servem para isso. Da RXSync, valem só a
    antecedência mínima, o limite de dias, os feriados em que a clínica não atende e o que a RXSync ocupa e o Reservio
    ainda não sabe (bloqueios e consultas que ainda não estão lá).
  - **Marcar** cria a reserva no Reservio (com o serviço, o profissional e o paciente como cliente: nome, telefone e, se
    ele disser, e-mail) e só então a consulta entra na RXSync e é confirmada, com o início e o fim que o Reservio deu. Se o
    Reservio recusar, a assistente oferece outro horário. O texto do briefing nunca vai ao Reservio.
  - **O que a API não faz** (não há como mudar, cancelar nem bloquear uma reserva pela API): remarcar = reserva nova lá e
    a mesma consulta muda aqui; a reserva antiga vira pendência "cancelar a reserva antiga". Cancelar e bloquear viram
    pendência "cancelar" e "bloquear". As pendências (`integracao_pendencias`) aparecem na tela da integração, com "Já fiz
    no Reservio", e vão para o WhatsApp de alertas da clínica (sem ele, para o Telegram da RXSync, sem dado do paciente).
    O aviso diz quem fez a mudança de verdade (paciente, equipe, assistente de gestão, API ou sistema). A reserva que
    volta cancelada do Reservio resolve a pendência sozinha.
  - **Se o Reservio recusar o horário escolhido pela equipe**, a mudança é desfeita na RXSync (a consulta nova sai; a
    remarcada volta ao horário que está no Reservio) e o painel mostra o motivo e os horários livres.
  - **Sincronização de 2 em 2 minutos** (continua): traz o que é marcado direto no Reservio; a primeira leitura traz
    todas as reservas, página por página, continuando de onde parou (`leitura_link`), até a última; depois, só o que
    mudou (pela data de atualização, com 10 minutos de folga). Lança no Reservio o que entrou na RXSync por outro caminho
    e ficou para trás (menos importação por planilha e bloqueio). A grade só é trocada com a leitura completa dos horários
    de atendimento.
  - **Token recusado** (401 ou 403, em qualquer chamada): a integração pausa (`status = token_recusado`), o painel pede
    para conectar de novo, o Telegram é avisado uma vez, e nada mais vai ao Reservio até conectar de novo. A assistente
    não marca: passa o pedido para a equipe. O mesmo vale sem nenhum serviço marcado.
  - **Um negócio do Reservio, uma clínica:** o banco recusa ligar o mesmo negócio a duas clínicas
    (`rx_integracao_negocio_unico`), e o painel explica antes. A clínica de teste que estava ligada ao negócio de outra
    clínica foi desligada pelo `sql/078`.
  - **Sem o Reservio conectado, nada muda** no que a assistente e o painel fazem.
- **Por quê:** a auditoria de 27/10 (#220) achou consulta marcada duas vezes, horário diferente na RXSync e no Reservio
  e conflito em quase toda consulta (R-01 a R-07), e dados de pacientes reais na clínica de teste (R-12). Com o Reservio
  respondendo na hora, a assistente não promete horário que não existe lá.
- **Descartado:** oferecer pela grade copiada e conferir depois (era o R-02); cancelar ou mudar a reserva pela API (a
  documentação não tem); mandar o briefing ou o motivo da consulta ao Reservio (dado de saúde que lá não serve); a
  assistente perguntar sempre o serviço e o profissional; deixar a equipe só pelo Reservio.
- **Situação:** vigente. Substitui em parte a DEC-104 (com o Reservio, a remarcação é pelo `remarcar_reservio`) e
  completa a DEC-140 (o código compartilhado do 12 agora em quatro nós), a DEC-116 e a DEC-021 (ocupação por profissional
  do Reservio). Perguntas abertas sobre a documentação do Reservio (se a reserva aceita o profissional, limites de
  chamadas, se a ordem por atualização vale) ficam na #220 e no roteiro da #168 (parte "Reservio com conta de teste").
- **Código antigo:** R-01 a R-14 (#220).
- **Origem:** #220 (decisões do Jean de 28/10/2026); #219 (R-13).
- **Mapa:** [atendimento](mapa/atendimento.md), [painel-novo](mapa/painel-novo.md), [jornadas](mapa/jornadas.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)


### DEC-174
**Página inicial no celular: a conversa volta, sem barra fixa, topo com movimento leve e o botão do chat igual ao do Chatwoot**
- **Data:** 31/10/2026.
- **Decisão:**
  - o celular ilustrativo com a conversa volta no celular, **abaixo** dos botões (a primeira tela continua com uma
    chamada só), mais baixo (440 px), com as 4 mensagens uma embaixo da outra e o "digitando…" antes de cada resposta,
    tudo em menos de 3 s; os cartões flutuantes ficam só a partir do tablet;
  - sai a barra fixa de baixo ("Começar 7 dias grátis"); o "Começar grátis" do topo continua aparecendo depois que o
    botão do título sai da tela;
  - o topo ganha a digitação da parte verde do título (até 1,5 s, o texto inteiro para o leitor de tela) e uma grade de
    pontos que reage ao dedo ou ao mouse, sem degradê; com "reduzir movimento", nada anima;
  - o botão do chat fica igual ao do Chatwoot (64 px, redondo, o balão cheio, a cor `#0A5148`), com um ponto discreto e
    um balão "Dúvidas? Fale com a gente" uma vez por visita; o script do chat é baixado sem rodar quando a página fica
    parada e começa a carregar no toque (a DEC-112 continua: nada roda nem grava antes do pedido).
- **Por quê:** testes do Jean de 31/10/2026 (#225, itens 1 a 11; D1).
- **Descartado:** manter o celular escondido no celular (P7, 26/10/2026).
- **Situação:** vigente. Muda o que a revisão da P7 decidiu sobre o celular ilustrativo e a barra fixa.
- **Código antigo:** —
- **Origem:** #225; `rxsync` PR da etapa 1 do plano `docs/planos/2026-10-31-testes-do-jean.md`.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)


### DEC-175
**O nome civil do CNPJ sai do site; fica o nome fantasia com o CNPJ**
- **Data:** 31/10/2026.
- **Decisão:**
  - "52.970.673 LUAN DUARTE CAVALHEIRO" sai de todo lugar visível e dos dados estruturados (o `legalName` da página
    inicial). No lugar, sempre "RXSync Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78". Sem endereço no
    rodapé;
  - lugares: rodapé e dados do Google da página inicial, o molde dos guias e os guias (etapa 1); a Política v20 e os
    Termos a partir da v8 (etapa 5). Os Termos v1 a v7 não mudam (registro do que cada clínica aceitou);
  - o nome na conta do Asaas só muda quando o CNPJ mudar ("O que fica fora" do plano).
- **Por quê:** decisão do Jean (31/10/2026, #225, item 12, D2).
- **Risco aceito (Decreto 7.962/2013, art. 2º; conferir no texto oficial):** o site que vende pela internet mostra o
  nome empresarial, o CNPJ e o endereço físico e eletrônico. Para o MEI, o nome empresarial é o número do CNPJ com o
  nome civil. Sem ele e sem o endereço físico, o site fica fora do que o decreto pede; o risco é de fiscalização do
  consumidor (Procon). O CNPJ e o e-mail de contato continuam visíveis.
- **Descartado:** manter o nome numa linha própria com o endereço (opção A do plano); sair do MEI agora (opção B, fica
  para quando o Jean mudar o CNPJ).
- **Situação:** vigente. Substitui a parte da DEC-004 sobre o nome do CNPJ no site e nos documentos novos.
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [site](mapa/site.md)


### DEC-176
**Grupos, status e canais do WhatsApp nunca são atendidos**
- **Data:** 31/10/2026.
- **Decisão:**
  - **na conexão:** o workflow 23 cria a instância da clínica com `groupsIgnore: true`, `readStatus: false` e
    `chatwootIgnoreJids` (grupos e status); o 54 cria as `prospec-` com `groupsIgnore: true`. As instâncias que já
    existem recebem o mesmo ajuste uma vez (`POST /settings/set`, rotina "Uma vez por dia (grupos)" do 23, até 50 por
    dia, marca em `estado_workflows`, workflow `23_grupos`, só com resposta 2xx);
  - **no atendimento (segunda trava):** o 10 para, em "Mensagem nova do paciente?", a conversa cujo contato tem
    identificador `@g.us`, `@broadcast` ou `@newsletter` ou nome terminado em "(GROUP)"; o 52 descarta, no "Reduzir
    evento", a mensagem com `remoteJid` desses tipos;
  - cenários: `10_grupo_ignorado`, `10_status_ignorado`, `52_grupo_ignorado`.
- **Por quê:** a assistente falaria em nome da clínica com quem não é paciente, num grupo (#224; testes do Jean de
  31/10/2026, #225, item 25).
- **Descartado:** confiar só na configuração da Evolution (uma instância antiga ou uma versão nova poderia deixar passar).
- **Situação:** vigente. A DEC-071 não muda (só o 54 usa a chave geral na prospecção).
- **Código antigo:** —
- **Origem:** #224, #225.
- **Mapa:** [atendimento](mapa/atendimento.md), [clientes](mapa/clientes.md), [marketing](mapa/marketing.md)


### DEC-177
**Onboarding em listas; o painel pronto no fim do onboarding; médicos e tipos no Gestão e no teste**
- **Data:** 31/10/2026.
- **Decisão:**
  - o formulário de configuração (`onboarding.html`) troca os textos corridos por listas: tipos de consulta (nome,
    duração em hh:mm, valor em R$ ou "sem custo" ou "pelo convênio"), formas de pagamento por opções (com as parcelas
    do crédito), convênios, quem atende, o que atendem e o que não fazem, no modelo escrever › Adicionar › próximo;
  - o workflow 22 monta das listas os mesmos textos de antes (a assistente não muda; um texto escrito à mão vale mais),
    guarda as listas em `cadastro.onboarding_listas` e usa o primeiro tipo como a duração padrão. O formulário antigo
    continua valendo (DEC-003);
  - com a Agenda por médico liberada (Gestão e o teste grátis, `rx_recursos`), o 22 cria os médicos de "Quem atende" e os
    tipos para cada um, sem repetir, e liga a `func_medicos` (decisão do Jean D8); no Essencial, só o texto;
  - **o painel fica pronto no fim do onboarding** (`rx_onboarding_preparar`, `sql/081`): o token do painel e o dono.
    Antes, o token só nascia no 23 (teste ou go-live), e a clínica que não conectava o WhatsApp não conseguia criar a
    senha (o banco respondia como a um e-mail desconhecido, sem mandar código). O e-mail do link de conexão diz como
    criar a senha;
  - o "O que ela diz fora do horário" do onboarding passa a ter o nome do painel ("Quando pedem uma pessoa fora do
    horário da equipe") e fica ao lado de "Quando ela deve chamar uma pessoa".
- **Por quê:** testes do Jean de 31/10/2026 (#225, itens 18, 19 e 21).
- **Descartado:** tirar o texto do "fora do horário" (o 10 usa quando o paciente pede uma pessoa).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [clientes](mapa/clientes.md), [banco](mapa/banco.md), [painel-novo](mapa/painel-novo.md)


### DEC-178
**Tour do painel por pessoa e arquivos à parte no painel**
- **Data:** 31/10/2026.
- **Decisão:**
  - o tour guiado do painel (Continuar, Ver depois, Pular e "Rever o tour") guarda, por pessoa, o que ela já viu
    (`painel_usuarios.tour`, `rx_painel_tour`, ações `tour_ler` e `tour_marcar` do workflow 29, `sql/081`), para valer em
    todos os aparelhos;
  - o painel ganha arquivos à parte, carregados só quando precisam (`painel/tour.js`, `painel/app.js` e `painel/sw.js`),
    com limite próprio no `verificar_site.mjs`; o `index.html` do painel continua abaixo de 400 KB (decisão do Jean D9);
  - os textos do tour são escritos pelo Claude e conferidos pelo revisor (decisão do Jean, 31/10/2026).
- **Por quê:** testes do Jean de 31/10/2026 (#225, itens 23 e 28); o painel estava em 396 KB.
- **Descartado:** subir o limite de 400 KB; guardar o tour só no aparelho.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [painel-novo](mapa/painel-novo.md), [clientes](mapa/clientes.md), [banco](mapa/banco.md)


### DEC-179
**Central de avisos com o texto e e-mail dos urgentes**
- **Data:** 31/10/2026.
- **Decisão:**
  - o 02 grava na Central o **texto** do aviso (o mesmo que ia ao Telegram), além da categoria, do tipo e da clínica
    (`central_avisos.texto`, `sql/082`). Números longos (telefone, CPF) ficam só com os 4 últimos dígitos. Guardado 90
    dias (o 03 já apaga `central_avisos` em 90 dias) ou até o Jean apagar. O "lido" fica em `lido_em`;
  - a tela Avisos da Central (PR 7) mostra o texto, os não lidos, a busca, "Marcar todos como lidos", "Apagar" e "Apagar
    os lidos" (nível 2), pelas ações da `rx_central_extra`. A leitura da IA da Central (`avisos`) continua sem o texto;
  - categorias novas que **nunca** vão ao Telegram: `entradas` (avisos de entrada e de segurança do 04, que também
    continuam no Telegram até o PR 8), `falhas` (01, sem a mensagem de erro, DEC-056) e `painel_chamado` ("Precisam de
    você", do 10, só para a notificação do painel);
  - **reserva por e-mail, só dos urgentes:** `alertas` e `falhas` também saem por e-mail (Resend) para o e-mail do Jean
    guardado no banco (`central_acesso.usuario`), só com o assunto, a clínica (código) e o link para Avisos, sem o texto;
  - o 01 nunca avisa ao 02 uma falha do próprio 02 (não entra em laço).
- **Por quê:** testes do Jean de 31/10/2026 (#225, item 26; D10): tirar o Telegram de tudo, com os avisos organizados
  na Central. O texto já ia para um servidor de terceiro (Telegram); no banco da RXSync, com a Central fechada por senha e
  código, fica mais protegido.
- **Descartado:** continuar sem o texto (DEC-055): sem ele, a Central não substitui o Telegram.
- **Situação:** vigente. Substitui a DEC-055.
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md)


### DEC-180
**Entrada da Central pelo app autenticador**
- **Data:** 31/10/2026.
- **Decisão:**
  - a entrada continua e-mail + senha + código de 6 dígitos, mas o código passa a vir do **app autenticador** (o app
    Senhas do iPad, iPadOS 17 ou mais novo, ou outro), conferido **no banco**: RFC 6238 (HMAC-SHA1 do `pgcrypto`, passos de
    30 s, um antes e um depois, o mesmo nunca duas vezes, `ultimo_passo_totp`). O segredo é sorteado no banco
    (`gen_random_bytes`) e guardado cifrado (`pgp_sym_encrypt`, chave `central_totp_chave` da `config_segredos`);
  - ativação em Mais › Segurança: a senha, o QR (link `otpauth`) ou o segredo para digitar, e o primeiro código; na
    ativação, **10 códigos de recuperação** de uso único (só o bcrypt fica no banco), mostrados uma vez; "Gerar códigos
    novos" pede a senha;
  - "Esqueci a senha" também pede o código do app (ou um de recuperação);
  - **transição:** enquanto o app não for ativado, o código continua indo pelo Telegram (como na DEC-062); depois da
    ativação, o banco nunca mais sorteia código para o Telegram. O PR 8 tira o Telegram de vez (parada 1);
  - "Lembrar este aparelho" (DEC-109), o bloqueio por tentativas (DEC-058) e o nível 3 continuam iguais.
- **Por quê:** testes do Jean de 31/10/2026 (#225, item 26; D11): nada mais pelo Telegram.
- **Descartado:** código por e-mail (um e-mail invadido abriria a Central); a volta do Face ID (DEC-109).
- **Situação:** substituída por DEC-186 (o app autenticador saiu; o código vai para o e-mail de cadastro). Substituía a DEC-062 (a parte do código pelo Telegram) e a parte de Telegram da DEC-059 (os avisos
  de entrada vão à Central, assunto "entradas"). Os Termos (Anexo II, item 7) mudam na v8 (PR 9).
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [central](mapa/central.md)


### DEC-181
**Notificações no aparelho, sem conteúdo**
- **Data:** 31/10/2026.
- **Decisão:**
  - Web Push no app instalado (no iPad, iPadOS 16.4 ou mais novo, pelo ícone da Tela de Início): o servidor manda só o
    **sinal, vazio** (nada para cifrar); o service worker pergunta o que há de novo (`push_resumo`, só números, com a
    chave da inscrição, nunca a sessão) e mostra a notificação ("Clientes: 1 aviso novo"; no painel, "Um paciente precisa
    de você"). Se a pergunta falhar, mostra uma frase geral;
  - a assinatura VAPID (ES256) é feita no nó "Mandar notificações" do 02 em **JavaScript puro** (P-256, SHA-256, HMAC e o
    k determinístico da RFC 6979, com BigInt), sem `require` e sem Web Crypto (que o n8n do servidor não tem, DEC-108). O
    teste `scripts/vapid_teste.mjs` confere a chave pública e a assinatura com o `crypto` do Node;
  - a chave privada é sorteada uma vez pelo banco (`config_segredos`, `push_vapid_privada`); a pública é calculada pelo 02
    (rotina de hora em hora) e guardada na `central_config` (`push_vapid_publica`). **Correção (sql/083):** a regra da
    `rx_push_publica_gravar` pedia 86 letras e a chave tem 87 (65 bytes em base64url), então nunca era gravada; o
    `vapid_teste.mjs` passou a conferir a chave calculada pelo 02 contra a regra do banco;
  - só endereços dos serviços conhecidos (Apple, Google, Mozilla, Microsoft), conferidos no banco e no 02; 404/410 e 5
    falhas seguidas apagam a inscrição;
  - Central: o Jean escolhe os assuntos em Mais › Segurança; painel: só "Precisam de você" (decisão D12), por pessoa, em
    Conta.
- **Por quê:** testes do Jean de 31/10/2026 (#225, itens 27 e 28): avisos no iPad sem Telegram, sem serviço novo.
- **Descartado:** mensagem cifrada (precisa do Web Crypto ou de um pacote no n8n); um serviço de notificação de fora.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md), [painel-novo](mapa/painel-novo.md)


### DEC-182
**Implantação completa opcional**
- **Data:** 31/10/2026.
- **Decisão:**
  - a taxa de implantação obrigatória (R$ 999 no mensal) deixa de existir e vira o serviço opcional **Implantação
    completa**, por R$ 999 (o mesmo preço da tabela `precos`, chave `implantacao`), nos planos mensal e anual: fazemos as
    perguntas, configuramos a assistente com o médico, conectamos o WhatsApp, deixamos o painel pronto e acompanhamos a
    criação da senha (a RXSync nunca conhece a senha da clínica) e damos **1 ano de suporte no WhatsApp** para mudanças na
    configuração da assistente (não inclui recurso novo);
  - escolhido numa caixa desmarcada na contratação; guardado em `cadastro.implantacao_completa` e
    `implantacao_suporte_ate` (`sql/083`); o workflow 20 só põe `valor_setup` quando a caixa vem marcada (a página antiga,
    sem a caixa, continua como era até o `rxsync` PR 9);
  - **cobrança (D5):** junto com a primeira cobrança; no teste grátis, no fim do teste, se continuar (workflow 30);
  - **saída do anual (D4):** sem taxa isentada, a saída antes do fim do anual cobra só a diferença para o mensal;
  - **quem já tem a taxa (D6):** quem tem a taxa criada no Asaas passa a ter a Implantação completa com 1 ano de suporte a
    partir de 31/10/2026; a taxa em aberto de quem não quer o serviço é cancelada pela Central (a ação de antes,
    `implantacao_isentar`, agora "Cancelar a cobrança da implantação");
  - a prospecção diz que a Implantação completa é opcional (`rx_prosp_regras_fixas`);
  - os Termos v8 (o `rxsync` PR 9 e a chave `termos_v8`) trazem a cláusula do serviço.
- **Por quê:** decisão do Jean (31/10/2026, #225, item 13; D3 a D6).
- **Descartado:** manter a taxa obrigatória (DEC-164).
- **Situação:** vigente. Substitui a DEC-164.
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [financeiro](mapa/financeiro.md), [clientes](mapa/clientes.md), [planos](mapa/planos.md)


### DEC-183
**Consentimento para e-mails de novidades**
- **Data:** 31/10/2026.
- **Decisão:** na contratação, uma caixa **desmarcada** e separada do aceite dos Termos: "Aceito receber e-mails com
  novidades e promoções". O workflow 20 grava `aceite_novidades` (SIM ou vazio), `aceite_novidades_em` e
  `aceite_novidades_texto` (o texto exato que a pessoa viu, `sql/083`); a Central mostra na ficha. Para tirar o aceite, a
  clínica escreve à RXSync (e todo e-mail de novidade, quando houver, terá o link para sair). A Política v20 troca "não
  enviamos boletim promocional" por "só a quem aceitou".
- **Por quê:** decisão do Jean (31/10/2026, #225, item 14). LGPD, consentimento livre, informado e destacado (art. 8º;
  conferir no texto oficial).
- **Descartado:** a caixa já marcada; o aceite junto com os Termos.
- **Situação:** vigente; a caixa sai do cadastro e vai para Conta, desmarcada, com o CP-2 (substituída em parte pela DEC-270).
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [clientes](mapa/clientes.md)


### DEC-184
**Fim do Telegram**
- **Data:** 31/10/2026.
- **Decisão:**
  - nenhum workflow tem nó de Telegram (o `verificar.mjs` confere): o 02 grava tudo na central de avisos, manda as
    notificações e o e-mail dos urgentes (DEC-179 e DEC-181); o 01 avisa as falhas à Central (as do próprio 02, por
    e-mail); o 04 manda os avisos de entrada e de segurança à Central e o código de entrada vem do app autenticador
    (DEC-180). Se o banco ainda sortear um código (o app não foi ativado), o "Código sem Telegram" o cancela e a página
    diz para usar o app ou um código de recuperação;
  - o aviso do formulário da AVX (DEC-128) também vai à Central, assunto AVX (muda a DEC-128 nessa parte);
  - o Merge só depois da **parada 1** do plano: uma notificação de teste chegou no iPad e o e-mail dos urgentes chegou.
    Depois, o Jean apaga as credenciais e os robôs do Telegram (M5). O código de entrada vai para o e-mail de cadastro
    (DEC-186, que tirou o app autenticador da DEC-180);
  - **trava** (revisão do #231; DEC-186): o `sql/083` para, e nada dele fica no banco, se a Central não tiver um e-mail
    de cadastro válido. Como o "Publicar" aplica o SQL antes dos workflows (menos o 00) e para no primeiro erro, os
    workflows sem Telegram também não vão ao ar. O `verificar.mjs` confere a ordem do `publicar.yml` e a trava; o
    `trava_email_teste.mjs` testa os dois casos;
  - os cenários que testavam só os robôs (reserva, símbolos no HTML do Telegram, robô fora) saíram; os outros passaram a
    esperar a central de avisos.
- **Por quê:** decisão do Jean (31/10/2026, #225, item 26).
- **Descartado:** manter o Telegram como reserva.
- **Situação:** vigente. Muda a DEC-059 (os avisos de entrada vão à Central) e a DEC-128 (o aviso da AVX vai à Central). Completada pela DEC-230 (o e-mail recebido continua só com o aviso; o Jean lê no Resend).
- **Código antigo:** —
- **Origem:** #225.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md)

### DEC-185
**Asaas da RXSync na produção (adiada)**
- **Data:** 01/11/2026.
- **Decisão:** **o Asaas continua no sandbox até o Jean decidir** (decisão do Jean de 01/11/2026). O que fica pronto para o
  dia da troca:
  - **nenhuma clínica de teste é cobrada na produção:** o "Ler cadastros" do workflow 30, quando a chave
    `asaas_ambiente` estiver em `producao`, deixa de fora a clínica que estiver em `cobranca_teste_cliente` (as internas
    já ficavam de fora). No sandbox, ela continua sendo cobrada, que é para isso que ela existe (cenários
    `30_teste_cobranca_*`);
  - **o PR da troca é só o SQL de ligar a produção**, no mesmo arquivo:
    - `asaas_ambiente` para `producao`;
    - as clínicas de teste (`interna` = SIM) e a clínica de teste da cobrança sem os números do sandbox;
    - a clínica de teste da cobrança como interna e a `cobranca_teste_cliente` vazia;
    - um aviso em Financeiro se sobrar clínica de verdade com número do sandbox (quantas, sem nome; nada apagado).
    Os passos do Jean antes desse PR (conta de produção, chave no n8n, webhook) estão no item 16 do
    `docs/planos/2026-10-31-testes-do-jean.md`;
  - **nota fiscal** (D7): pelo Asaas, sim, mas desligada até o contador passar o código de serviço. Ligar é cadastrar no
    Asaas a inscrição municipal e o código e mudar `NFSE.ativo` nos nós "Quem cobrar" e "Entender evento" do 30, num PR.
- **Por quê:** decisão do Jean (31/10/2026, #225, item 16; D7) e o adiamento de 01/11/2026. O código do endereço está
  pronto desde o `sql/062`.
- **Descartado:** apagar os números do sandbox de todas as clínicas (cobraria de novo quem já é cliente sem o Jean ver).
- **Situação:** adiada. A #66 continua aberta.
- **Código antigo:** —
- **Origem:** #225, #66.
- **Mapa:** [financeiro](mapa/financeiro.md)

### DEC-186
**Entrada da Central pelo código no e-mail de cadastro; o app autenticador sai**
- **Data:** 01/11/2026.
- **Decisão:**
  - o código de 6 dígitos para entrar, criar e trocar a senha da Central vai **só para o e-mail de cadastro da Central**
    (`central_acesso.usuario`), pelo nó "Mandar código por e-mail" do workflow 04 (Resend). O destino vem sempre do banco
    (`rx_central_codigo_email`), nunca da página (o `verificar.mjs` confere). O e-mail tem a moldura da P12, o código, o
    aparelho e o IP do pedido;
  - nada vai ao Telegram (DEC-184) e o **app autenticador sai**: `rx_central_totp_ativo()` é sempre falso, o segredo e os
    códigos de recuperação são apagados e as ações `totp_*` são recusadas (`sql/083`). As funções do app (`sql/082`)
    ficam sem uso, até um SQL futuro tirá-las;
  - se o e-mail do código não sair, o código é cancelado (sem contar tentativa errada), a página diz "Não consegui mandar
    o código por e-mail" e a Central ganha um aviso;
  - **trava**: o `sql/083` para, e nada do PR vai ao ar, se a Central não tiver um e-mail de cadastro válido;
  - continuam: a senha (bcrypt), o código de 10 minutos e uso único, o limite de tentativas, o bloqueio, o "lembrar este
    aparelho" (DEC-109) e o aviso de toda entrada na central de avisos.
- **Por quê:** decisão do Jean na parada 1 (01/11/2026): não quer app autenticador nem Telegram.
- **Risco aceito:** quem entrar no e-mail de cadastro consegue trocar a senha da Central pelo "Esqueci a senha" (o código
  é o único fator nesse caminho, como era o Telegram na DEC-062). Segura: a verificação em duas etapas da própria conta de
  e-mail, os limites de "Esqueci a senha", o aviso na central de avisos e o fim de todas as sessões na troca.
- **Descartado:** o app autenticador (DEC-180) e o Telegram (DEC-184).
- **Situação:** vigente. Substitui a DEC-180.
- **Código antigo:** o desafio do app (`sql/082`).
- **Origem:** #225 (item 26, parada 1).
- **Mapa:** [central](mapa/central.md)


### DEC-187
**Depois da auditoria de fluxo e design: o nome "Precisa de você", o peso do painel, a ação de cobrar a Implantação completa e o nome do workflow 02**
- **Data:** 01/11/2026.
- **Decisão:**
  - **FD-04:** o bloco de Hoje e tudo o que se vê (o painel, o assunto da Central, a notificação) se chamam **"Precisa de
    você"**. A DEC-171 fica como registro (ela escreveu "Precisam de você");
  - **FD-21:** o limite do painel continua **400 KB** (`verificar_site.mjs`). O que crescer vai para um arquivo à parte,
    carregado só quando precisa, como o tour (DEC-178): as perguntas frequentes passam ao `painel/faq.js`;
  - **FD-28:** a ação "Cobrar a Implantação completa" na ficha da Central **sai do plano** da #225 até uma clínica pedir
    (o serviço é opcional e a contratação já oferece);
  - **o workflow 02** passa a se chamar **"02 - Sistema - Avisos"** (arquivo `n8n/02 - Sistema - Avisos.json`): nada mais
    vai ao Telegram desde a DEC-184. O id e os endereços (`/notificar`, `/notificar-github`) não mudam; a publicação
    atualiza pelo id e a cópia diária grava pelo nome novo. O Leia-me do 04 passa a descrever a entrada pelo e-mail
    (DEC-186) e explica o campo `telegram` que ainda vem do banco;
  - **o botão do painel** para criar a primeira senha passa de "Primeiro acesso: criar senha" para **"Criar senha"**, o nome
    que os e-mails do 22, 23 e 24 e a função de e-mail do `sql/079` já citam (FD-19: um botão muda no lugar de quatro
    textos do servidor e de um SQL novo).
- **Por quê:** decisões do Jean na revisão da auditoria de fluxo e design (#234), todas como recomendado; o 02 por pedido do
  Jean no mesmo dia ("nada pode ficar para depois").
- **Descartado:** subir o limite do painel; fazer agora a ação de cobrar a Implantação completa (pedia uma ação nova no 04
  e um SQL); renomear o campo `telegram` das funções `rx_central*` (pedia um SQL novo e não muda nada para quem usa).
- **Situação:** vigente.
- **Código antigo:** "Precisam de você"; "02 - Sistema - Notificações no Telegram".
- **Origem:** [`docs/auditorias/2026-11-01-fluxo-e-design.md`](auditorias/2026-11-01-fluxo-e-design.md) e a revisão do #234.
- **Mapa:** [painel novo](mapa/painel-novo.md), [sistema](mapa/sistema.md), [central](mapa/central.md)


### DEC-188
**Pagamento por Pix fora do Asaas: primeiro vencimento combinado, Implantação paga, sem avisos no sandbox e a receita de quem já pagou**
- **Data:** 01/11/2026.
- **Decisão:**
  - **o caso:** a clínica da CLI-904 pagou por Pix, fora do Asaas, em 14/10/2026, R$ 299,00 (a 1ª mensalidade
    do Essencial mensal) e R$ 999,00 (a Implantação completa, com suporte de 14/10/2026 a 14/10/2027). As mensalidades
    vencem todo dia 18, a primeira em 18/11/2026 (substituído pela DEC-223: todo dia 15). Ela está "Em implantação" e a situação não muda;
  - **três colunas no cadastro, para qualquer clínica** (`sql/084`):
    - `cobranca_inicio`: o primeiro vencimento combinado. O workflow 30 cria a assinatura com essa data, mesmo com a
      clínica em implantação, desde que ainda não exista assinatura e a data não tenha passado;
    - `implantacao_paga_em`: a Implantação completa já foi paga fora do Asaas e o 30 nunca cria a taxa;
    - `asaas_sem_avisos` = SIM: o cliente no Asaas fica com `notificationDisabled` (o 30 cria assim ou desliga no
      cliente que já existe, no nó "Desligar avisos do Asaas") e o 30 não manda o e-mail com o link de pagamento;
  - **os Pix:** registrados como "Combinados com a clínica" (tipo `pagamento_fora_asaas`, com valor, data e forma), como
    "Último pagamento" (14/10/2026) e no registro da Central;
  - **o sandbox, pela fila da Central** (o 31): primeiro os avisos do cliente desligados; depois as cobranças em aberto da
    foto (outubro e a taxa) apagadas; por último a assinatura antiga apagada, que limpa o cadastro ao dar certo. Só então
    o 30 cria a nova (18/11/2026, todo dia 18). Nunca duas assinaturas ao mesmo tempo;
  - **a receita mensal** (Hoje, Financeiro, Métricas e o resumo do 31) passa a contar a clínica contratada que já pagou e
    ainda está em implantação (`rx_central_pagante`), além das que estão no ar. "Pagantes no ar" continua só quem está no
    ar. Muda a DEC-146 nessa parte;
  - **o atraso** não muda: enquanto ela estiver em implantação, uma mensalidade vencida há 5 dias só gera um alerta para o
    Jean; depois do go-live, gera o aviso de suspensão para a clínica (5 dias) e a suspensão (10 dias) (substituído pela
    DEC-223: quem paga por Pix combinado nunca recebe o aviso nem é suspenso; só o alerta ao Jean). Como ela paga por
    Pix, o Jean marca cada mês em ficha › Cobranças no Asaas › "Recebi em dinheiro".
- **Por quê:** pedido do Jean (01/11/2026): deixar a cobrança dela certa no sandbox, sem cobrar de novo outubro nem a
  Implantação completa.
- **Descartado:** marcar outubro como recebido no próprio Asaas (a fila não consegue criar a cobrança e depois usar o
  número dela); mudar a situação dela.
- **Situação:** vigente, menos o vencimento (todo dia 15) e o atraso depois do go-live, substituídos pela DEC-223 (01/12/2026). Muda a DEC-146 (a receita mensal).
- **Código antigo:** —
- **Origem:** #225 (o fechamento do plano), DEC-185 (o Asaas no sandbox).
- **Mapa:** [financeiro](mapa/financeiro.md), [central](mapa/central.md)


### DEC-189
**Busca de públicos: paginação pela SerpAPI, telefone fixo conferido no WhatsApp e o modelo "Médicos"**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync).
- **Data:** 01/11/2026.
- **Decisão:**
  - a busca pede a página seguinte enquanto a SerpAPI disser que há mais (`serpapi_pagination.next`), até as páginas do
    público e a trava de 6; antes, parava quando a página vinha com menos de 20 (achado PJ-13 dos pedidos do Jean). "Créditos
    por busca" não limita mais (1 página = 1 crédito);
  - **telefone fixo** (`busca.telefone_fixo`): "descartar" (padrão, como sempre) ou "conferir no WhatsApp". Conferir: o fixo
    entra com o número de 10 dígitos e a origem `fixo`, e o 51 confere o WhatsApp antes da primeira mensagem (sem WhatsApp,
    nada sai). **Devagar, para não arriscar o número de prospecção:** no máximo **15 fixos por número por dia**
    (`fixos_conferir_dia`), um por rodada, dentro dos tetos (40 por dia, 10 por hora), das janelas e das pausas de 3 a 9
    minutos de sempre. Conferir um número é uma consulta, não uma mensagem, mas o WhatsApp vê o volume; 15 por dia é menos
    da metade do teto de mensagens do número;
  - **modelo "Médicos"** no "Novo público" da Central: avaliações mínimas 0, sem nota "aceitar (pontua menos)", nota mínima
    4,0 só para quem tem nota, as palavras que excluem de sempre, telefone fixo "conferir" e a dica de pôr bairros em vez de
    zoom (o zoom fica em "Avançado", só com coordenadas).
- **Por quê:** decisão do Jean (01/11/2026, pedidos do Jean, PJ-13, PJ-15 e PJ-16): a busca achava só 15 a 18 médicos.
- **Descartado:** aceitar o fixo sem conferir (mensagem para número sem WhatsApp); conferir sem limite (risco de banimento).
- **Situação:** vigente, substituída em parte pela DEC-211 ("Créditos por busca" sai).
- **Código antigo:** —
- **Origem:** [auditoria dos pedidos do Jean](auditorias/2026-11-01-pedidos-do-jean.md).
- **Mapa:** [marketing](mapa/marketing.md)


### DEC-190
**Excluir e marcar clínicas pela Central, o e-mail de entrada do dono e a origem da campanha**
- **Data:** 01/11/2026.
- **Decisão:**
  - **Excluir a clínica** (Ações, nível 3, o nome da clínica):
    - **clínica de teste** (`interna = SIM`): apaga na hora o que é do banco (`rx_clinica_apagar`, a FAQ do onboarding, a
      conta do painel, a foto e os pedidos ao Asaas) e marca o cadastro como "Excluir agora". O workflow 31, na rodada das
      8h10, apaga a instância da Evolution e o Chatwoot pelo mesmo caminho do "apagar_dados" e tira a linha do cadastro.
      O cliente do Asaas (sandbox), se houver, sai pela fila da Central;
    - **clínica de verdade**: **não há "apagar na hora"**. O botão encerra o contrato hoje (`cancelar_em` = hoje, o 31
      executa) e os dados de atendimento saem 15 dias depois (cláusula 19.3). O cadastro e o aceite ficam 5 anos
      (DEC-168). O pedido do titular continua com a exclusão do painel (DEC-114);
  - **várias de uma vez**: só clínicas de teste, até 50, digitando "EXCLUIR" e o número de clínicas;
  - **"É uma clínica de teste"** (nível 3): só para quem **nunca pagou** (sem "Último pagamento", sem pagamento fora do
    Asaas, sem cobrança paga na foto e sem "recebido em dinheiro"). Ela sai dos números e passa a poder ser excluída na hora;
  - **o e-mail de entrada do dono** muda pela Central (nível 3): as sessões e os aparelhos lembrados saem; o aviso vai ao
    e-mail antigo e, em cópia, ao novo. A **modalidade** (teste ou contratado) só muda na clínica de teste (nível 1). O
    `cliente_id` continua sem edição;
  - **origem da campanha** (`cadastro.origem_campanha`): o workflow 20 grava "utm_source / utm_medium / utm_campaign" (ou
    "google / cpc" com o gclid), em minúsculas e até 120 letras; nunca o gclid nem o endereço.
- **Por quê:** decisão do Jean (01/11/2026, pedidos do Jean, PJ-24 a PJ-28 e PJ-38).
- **Descartado:** apagar na hora a clínica de verdade (LGPD e Termos pedem os 15 dias e a guarda de 5 anos); marcar como
  teste quem já pagou (tiraria receita dos números).
- **Situação:** vigente; substituída em parte por DEC-205 (a clínica de verdade a pedido dela sai na hora; o WhatsApp e o Chatwoot saem na hora) e por DEC-206 (o e-mail de entrada do dono e a modalidade passam pela folha "Editar o cadastro").
- **Código antigo:** —
- **Origem:** [auditoria dos pedidos do Jean](auditorias/2026-11-01-pedidos-do-jean.md).
- **Mapa:** [central](mapa/central.md), [clientes](mapa/clientes.md)


### DEC-191
**A árvore nova da Central, o tour por tarefa, o Consent Mode básico e a página do anúncio**
- **Data:** 02/11/2026.
- **Decisão:**
  - **Central (árvore):**
    - o menu lateral tem 4 grupos, na ordem do trabalho: Operação (Hoje, Clientes, Financeiro, Avisos), **Vendas**
      (Prospecção, Demonstrações; antes "Marketing"), Análise (Crescimento, Métricas, Uso e limites, Agregados) e Sistema
      (Saúde do sistema, Segurança, API, Ajustes);
    - no iPad em pé: Hoje, Clientes, Prospecção, Demonstrações, Avisos, Financeiro e Mais;
    - no celular: Hoje, Clientes, Prospecção, Avisos e Mais. Saúde do sistema sai da barra (o Hoje já aponta as falhas);
    - Mais tem 3 grupos (Análise, Sistema e Conta) e, no celular, o que não cabe na barra (Financeiro e Demonstrações);
    - na Prospecção: as abas Início, Públicos, Leads, Conversas, Números e "Mais" (Relatórios, Buscas, Regras, Custos),
      "Para começar" com os interruptores, "Criar demonstração" no lead e "Ligar os links" no aviso das demonstrações;
    - o assistente da Central cita os lugares da árvore nova (`sql/087`), tirados da lista dos caminhos de toque;
  - **o tour do painel ensina o trabalho, não a tela:** 9 paradas na ordem do primeiro dia, ligadas aos "Primeiros
    passos" (Hoje, WhatsApp da clínica, o "oi" de teste, Horários de atendimento, Mensagens automáticas, "O que ela sabe",
    "Precisa de você", Agenda e Equipe). Saem as paradas que repetiam o nome do botão. Substitui em parte a DEC-178 (o
    estado por pessoa no servidor e o cartão no canto continuam);
  - **demonstração por link:**
    - a faixa de cima é branca (escuro só pela escolha da pessoa);
    - o aviso de privacidade vira uma faixa no rodapé que reserva o espaço;
    - o celular na tela tem 430 px, e a barra de baixo não cobre os cartões;
    - a 1024 px, "O que o paciente faz aqui" fica ao lado;
    - o tutorial espera o "Entendi";
  - **Google Analytics:**
    - **Consent Mode básico**: nada carrega antes do "Aceitar", como antes; o consentimento é negado por padrão, e o
      "Aceitar" libera só o necessário para medir as visitas e as conversões dos anúncios (`analytics_storage`,
      `ad_storage` e `ad_user_data`). **`ad_personalization` fica sempre negado: sem anúncio personalizado nem
      remarketing** (revisão do rxsync #110);
    - o aviso de cookies diz "Usamos cookies do Google Analytics e do Google Ads para medir as visitas e os anúncios, só
      se você aceitar"; a **Política v21** (vigente em 02/11/2026) cita o Google Ads só para medir os anúncios da RXSync,
      sem anúncio personalizado (seções 6, 8 e 9), e a origem do anúncio guardada só na aba (seção 9);
    - os eventos recomendados entram junto dos de sempre: `begin_checkout` (ao sair do passo 1 do contratar), `sign_up`
      (teste criado), `purchase` (pagamento confirmado na página) e `generate_lead` só no formulário;
    - **conversão principal do Google Ads: `sign_up`; `purchase` é secundária**;
    - o gclid e as UTMs de chegada ficam na aba e vão na primeira página vista depois do "Aceitar"; ao cadastro vai só a
      origem curta (`origem_campanha`, DEC-190);
  - **a página do anúncio** `/assistente-whatsapp-clinica/`: uma chamada só ("Testar 7 dias grátis, sem cartão"), 3 provas,
    as Dúvidas e "Ver os planos", com **noindex** e fora do sitemap;
  - **Search Console sem DNS:** propriedade "Prefixo do URL" `https://rxsync.com.br/`, verificada pelo arquivo HTML na raiz
    do site (o `verificar_site.mjs` aceita só a linha do Google); o `sitemap.xml` é enviado ali. O `verificar_site.mjs`
    avisa quando uma página do sitemap muda e o `lastmod` não muda.
- **Por quê:** decisões do Jean de 01/11/2026 (revisão do relatório dos pedidos, PJ-02 a PJ-44).
- **Descartado:** Consent Mode avançado (manda sinais de quem recusou); liberar o `ad_personalization` (remarketing e anúncio personalizado, contra a Política); a tag do Google Ads no
  site (a importação dos eventos-chave do GA4 basta e não muda a CSP); verificação por DNS.
- **Situação:** vigente, substituída em parte pela DEC-211 (a Prospecção perde as abas e o "Mais").
- **Código antigo:** —
- **Origem:** [auditoria dos pedidos do Jean](auditorias/2026-11-01-pedidos-do-jean.md).
- **Mapa:** [central](mapa/central.md), [painel novo](mapa/painel-novo.md), [site](mapa/site.md), [marketing](mapa/marketing.md)


### DEC-192
**O método de produto passa a valer sempre: primeiro o fluxo, depois o design**
- **Data:** 02/11/2026.
- **Decisão:**
  - toda mudança de tela, botão, texto que a pessoa lê, e-mail ou função nova segue o
    [`docs/front/metodo.md`](front/metodo.md) desde a primeira linha, nos 3 passos e nesta ordem: o fluxo das informações
    (quem, o quê, em que ordem, o lugar natural, quantos toques), o encaixe (árvore, molde, dicionário) e só então o
    visual Âncora. É o método da DEC-156 (painel novo, P1 a P13, moldes, manual de montagem e P12), que deixa de ser só
    do rebranding;
  - o `metodo.md` é a fonte única: 13 regras numeradas, a lista de conferência de 15 itens e os erros que já aconteceram
    (das auditorias de 26/10 e de 01/11). O detalhe continua onde está (plano.md, painel-novo.md, central-design.md);
  - o CLAUDE.md dos dois repositórios abre com o bloco "Método de produto (obrigatório)"; no `rxsync` (público), só as
    regras de fluxo e de design, com o aviso de onde está o método completo;
  - o modelo de PR dos dois repositórios ganha a seção "Fluxo e design" com a lista de conferência, ou "Não muda tela";
  - a máquina confere o que dá:
    - **avisa:** PR que muda tela sem a seção "Fluxo e design" preenchida (os dois verificadores, lendo a descrição do
      PR no GitHub); mais de uma ação principal na tela e mais de 3 ações rápidas no item (`painel_alcance.mjs`, que
      visita todas as telas); as cores e os tamanhos antigos fora dos tokens;
    - **bloqueia:** caminho escrito que não existe (já era); cor solta nova no painel, nos guias e agora na Central; mais
      tamanhos de letra escritos à mão do que os de hoje; o resto da P12 (já era);
  - fica só na lista manual: o fluxo e o lugar natural, a frequência de uso (diário, semanal, raro), o molde e a ordem
    dele, um aviso por vez no primeiro dia, o sentido dos textos e as fotos.
  - **ampliada na revisão do Jean (02/11/2026):** as regras 14 a 23 do método trazem o que estava só no plano.md (abas só
    para visões, "‹ Voltar", um assunto por página de ajuste, agrupar por espaço sem cartão dentro de cartão, uma coluna,
    um jeito de salvar, densidade igual, o site na ordem da P7 com uma chamada só, a linguagem do CFM da P9 e os números,
    gráficos, estados e movimento da P1). A máquina passa a bloquear as palavras da P9 no site, no painel e na
    demonstração (`verificar_site.mjs`), as frases fortes da P9 nos workflows e SQL daqui (`verificar.mjs`) e o gráfico
    de pizza ou rosca no painel e na Central.
- **Por quê:** pedido do Jean (02/11/2026): o método valendo sempre, para não ser preciso auditar depois. As três últimas
  auditorias acharam os mesmos tipos de erro (botão longe do que afeta, avisos empilhados, nome diferente do botão,
  versão diferente do link, função colada onde coube).
- **Descartado:** bloquear já a ação principal única e as 3 ações rápidas (a contagem na tela tem casos que a regra
  admite; vira bloqueio quando o painel_alcance não tiver mais aviso); bloquear as cores e tamanhos antigos (sair deles
  pede mudar telas, fora deste PR).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** [auditoria de 26/10](auditorias/2026-10-26-pente-fino-rebranding.md), [fluxo e design de 01/11](auditorias/2026-11-01-fluxo-e-design.md), [pedidos do Jean](auditorias/2026-11-01-pedidos-do-jean.md).
- **Mapa:** [método](front/metodo.md), [painel novo](mapa/painel-novo.md), [central-design](mapa/central-design.md)

### DEC-193
**O assistente da Central não propõe as ações da DEC-190: só pela tela**
- **Data:** 03/11/2026.
- **Decisão:** as 5 ações da DEC-190 (`cliente_excluir`, `cliente_excluir_lote`, `cliente_marcar_teste`,
  `cliente_editar_login` e `cliente_editar_modalidade`) saem da lista do que o assistente da Central (DEC-145) pode
  propor, como já ficavam fora as chaves da API, os links e o "exportar". Pedidas ao assistente, ele diz que o Jean faz
  pela tela (Clientes › a clínica). `sql/090` (a `rx_central_ia_acoes`).
- **Por quê:** o pente fino da camada 2 (D-01) achou que essas ações entravam na lista do assistente (ela sai da tabela
  de níveis) mas o Confirmar da proposta não as rodava ("Ação inválida"). Excluir uma clínica é nível 3 e não tem volta:
  fica só na tela.
- **Descartado:** fazer o Confirmar da proposta rodar também pela `rx_central_clinicas` (opção B: o assistente poderia
  propor excluir uma clínica).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** [pente fino da camada 2](auditorias/2026-11-03-pente-fino-camada-2-banco.md), D-01; escolha do Jean no PR.
- **Mapa:** [central](mapa/central.md), [banco](mapa/banco.md)

### DEC-194
**O aviso interno "Aviso NÃO chegou à clínica" sem dado do paciente**
- **Data:** 03/11/2026.
- **Decisão:** quando o WhatsApp de avisos da clínica não recebe um pedido de urgência ou de atendimento (A-05, DEC-123),
  o aviso interno do workflow 10 ("Notificar (aviso não chegou)", Central › Avisos) leva só a clínica, o número de aviso,
  o tipo (urgência ou atendimento) e o número da conversa. O nome, o telefone e o motivo do paciente saem. O pedido
  continua com a clínica, em Hoje, no painel dela, e na nota interna da conversa; o WhatsApp de aviso da clínica continua
  com o nome, o telefone e o motivo (é dela).
- **Por quê:** o pente fino da camada 1 (D-01): a regra é nenhum dado de paciente em aviso interno, e o 12 já seguia
  assim (R-11). O aviso fica 90 dias na Central, e o motivo é o resumo da IA, que pode descrever a urgência. Para avisar a
  clínica por outro meio, basta saber qual clínica e onde ela acha o paciente.
- **Descartado:** manter o nome e o motivo e registrar a exceção (opção B).
- **Situação:** vigente. Completa a DEC-123 (o aviso que antes saía "como antes").
- **Código antigo:** o aviso levava "Paciente", "Telefone" e "Motivo".
- **Origem:** [pente fino da camada 1](auditorias/2026-11-03-pente-fino-camada-1-n8n.md), D-01; escolha do Jean no PR.
- **Mapa:** [atendimento](mapa/atendimento.md)

### DEC-195
**Termos e Política: o horário de cada mensagem e a "mensageria interna" acertados na próxima versão de cada um**
- **Data:** 03/11/2026.
- **Decisão:**
  - **horário das mensagens (D-01 da camada 4):** o código continua como está (o lembrete das 8h às 20h, a retomada das
    9h às 20h, o relacionamento das 9h às 18h, no fuso da clínica). Na próxima versão dos Termos, a cláusula 10.5 e o
    Anexo I passam a dizer o horário de cada mensagem no lugar de "em horário comercial". Os Termos não ganham versão
    nova só por isso;
  - **"mensageria interna" (D-02 da camada 4):** na próxima versão da Política de Privacidade, a seção 7 deixa de citar
    "a mensageria interna" (era o Telegram, que saiu na v20). A Política não ganha versão nova só por isso.
- **Por quê:** o pente fino da camada 4 achou os dois desencontros entre o texto jurídico e o sistema; nenhum muda o que
  a clínica ou o paciente recebe hoje, e o texto jurídico só muda com versão nova.
- **Descartado:** mudar o código para terminar às 18h (D-01, B); deixar a Política como está (D-02, B).
- **Situação:** vigente; aplicada pela DEC-219 (Termos v9 e Política v24).
- **Código antigo:** —
- **Origem:** [pente fino da camada 4](auditorias/2026-11-03-pente-fino-camada-4-textos.md), D-01 e D-02; escolha do
  Jean no PR.
- **Mapa:** [atendimento](mapa/atendimento.md)

### DEC-196
**Pente fino da camada 3 (interface): as 5 decisões**
- **Data:** 03/11/2026.
- **Decisão:**
  - **D-01 (A):** em Conta › Plano e pagamento, "Cancelar e excluir a conta", a clínica que ainda não foi ao ar lê que o
    contrato termina no dia em que ela confirmar, sem novas cobranças (é o que o `rx_conta_exclusao_caso` faz, caso
    `sem_golive`), em vez do "aviso de 30 dias". O painel decide pelo `conta.no_ar` (o `data_golive`) que o 24 já manda;
  - **D-02 (A):** o cartão "Pedido anual em análise" sai do `docs/mapa/painel-novo.md`: o painel não tem esse cartão, e
    o pedido de ciclo anual segue pelo "Pedir mudança de ciclo ou plano", com a resposta por e-mail;
  - **D-03 (B):** o visual do site e da demonstração fica como está (animações acima de 300 ms, letra abaixo de 12 px na
    demonstração e o degradê do ícone da marca); o `conferirP12` continua só no painel e na Central;
  - **D-04 (A):** a central da demonstração perde o campo "Plano alimentar" em Metas e plano, porque o "Enviar ao app"
    só manda as metas (o app do paciente não muda);
  - **D-05 (B):** na Central, a janela de confirmação continua fechando antes da resposta do servidor; se ele recusa, o
    motivo aparece na mensagem rápida.
- **Por quê:** o pente fino da camada 3 achou os 5 pontos e eles eram escolha do Jean (texto que promete o que o
  servidor não faz, mapa contra código, visual e redesenho), não conserto.
- **Descartado:** D-01 B, D-02 B, D-03 A, D-04 B, D-05 A (ver o relatório).
- **Situação:** vigente; D-01 e D-04 aplicados no `rxsync` (PR da camada 3), D-02 neste PR.
- **Código antigo:** —
- **Origem:** [pente fino da camada 3](auditorias/2026-11-03-pente-fino-camada-3-interface.md), D-01 a D-05; escolha do
  Jean no PR.
- **Mapa:** [painel novo](mapa/painel-novo.md), [central](mapa/central.md)

### DEC-197
**Pedidos da clínica CLI-904: "Ajustes da agenda", o link de cada tipo em "Receber dos pacientes", o Reservio com token e ID juntos e a lista de plataformas**
- **Data:** 03/11/2026.
- **Decisão:**
  - **o nome:** o botão "Horários" da Agenda e a página dele passam a se chamar **"Ajustes da agenda"** (o nome do conceito
    no dicionário). O endereço continua `#agenda/horarios`, para os links antigos abrirem. Mudam junto os textos do
    servidor que citam o caminho (workflows 12, 13 e 32; `rx_pagamento_equipe` no `sql/092`), o tour, o onboarding e a
    lista `caminhos_validos.json` dos dois repositórios;
  - **Receber dos pacientes:** no alto, "Como a clínica recebe": **Meus links de pagamento** ou **Asaas da clínica**. A
    escolha é o próprio estado do Asaas (opção A): escolher o Asaas abre o "Conectar o Asaas"; voltar aos links com o Asaas
    conectado pede para desconectar (nível 2); só o dono troca. Nada novo no servidor (`rx_pagamento_dados` já decide
    assim). O bloco do Asaas, o "Valor da consulta" e o "Valor deste tipo, para o Asaas" só aparecem com o Asaas. Com agenda
    por médico, a página mostra cada tipo de consulta com o link dele ou "usa o link geral" (no Asaas, o valor), e um toque
    abre o mesmo "Editar tipo de consulta";
  - **Conectar o Reservio:** a plataforma, o token e o **ID do negócio (opcional)** na mesma tela desde o começo. Vazio, o
    servidor procura pelo token (um negócio: conecta; mais de um: a lista para escolher). "O token foi aceito, falta o
    negócio" volta com `token_ok` e aparece em tom neutro; vermelho só para erro de verdade (token recusado, ID que não
    existe, sem conexão). A confirmação "esta conta do Reservio é só de teste" da clínica de teste (R-12) **continua**;
  - **a lista de plataformas:** Reservio, iClinic, Doctoralia, Feegow, Clinicorp e Outro, sem o "Por enquanto, a
    integração funciona com o Reservio". Só o Reservio conecta por token; os outros não pedem token nem ID: o painel diz
    que a assistente pode enviar o link de agendamento do sistema e leva a "Link de agendamento do seu sistema". Nenhuma
    integração nova; a lista dos outros fica só no painel.
- **Por quê:** a clínica CLI-904 não achava o link por tipo (ficava em Médicos e tipos › o médico › o tipo), "Horários" se
  confundia com "Horários de atendimento", o ID do negócio só aparecia depois de um erro vermelho, e a lista dava a entender
  que só o Reservio servia.
- **Descartado:** gravar a escolha do Asaas numa coluna nova (opção B: o estado gravado podia dizer uma coisa e o servidor
  fazer outra); "Configurar a agenda" e "Regras e horários" (o nome); tirar a confirmação "só de teste" da R-12 (o Jean
  manteve: o que estava errado era a marca de teste na clínica dela, não a regra); o ID do negócio obrigatório (o servidor
  já acha pelo token).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** pedidos do Jean de 03/11/2026 (clínica CLI-904), itens 1 a 4; plano aprovado no chat.
- **Mapa:** [painel novo](mapa/painel-novo.md), [atendimento](mapa/atendimento.md), [financeiro](mapa/financeiro.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-198
**Revisão de texto da página inicial: afinar, não revolucionar**
- **Data:** 03/11/2026.
- **Decisão:** o design, a ordem das seções, os botões, os ids e os atributos `data-*` ficam; muda o texto:
  - **"Sua equipe no controle" sai.** Os cartões vão para "O que a assistente faz", em todos os planos: "A equipe assume
    quando quiser" (o silêncio de 2 horas, o WhatsApp da clínica com o histórico de sempre e os números que ela não
    responde) e "Sua agenda ou a nossa" (a agenda pronta no painel; com integração com a RXSync, ela se conecta à agenda
    online da clínica; sem, envia o link de agendamento do sistema). A secretária fica na pergunta das Dúvidas;
  - **"O problema" entra na calculadora:** os 2 números com a fonte ficam dentro dela, antes da conta; `#problema` e
    `#dores` ficam como marcadores; o botão vira "Começar 7 dias grátis" e continua levando ao Essencial;
  - **nenhuma marca de sistema** na página inicial e no `contratar.html` (não há exclusividade com o Reservio): sai
    "Integração com o Reservio" das listas do Essencial. O formulário de demonstração continua com os nomes (é uma
    pergunta), agora em ordem alfabética, com Clinicorp e Reservio, e o rótulo "Sistema de agenda ou de gestão". O guia
    "Agendamento pelo WhatsApp" segue num PR à parte. A Política continua citando o Reservio (texto jurídico);
  - **o teste aparece como é (DEC-166):** "No teste, você usa tudo do Gestão Inteligente", nos Planos, no grupo do Gestão
    em Recursos e na pergunta do fim dos 7 dias;
  - **o que não batia com o sistema:** os lembretes não saem "de noite" (o topo diz que ela responde e marca a qualquer
    hora e manda os lembretes); "em horário comercial" vira "entre 8h e 20h, no fuso da clínica" (DEC-195); o indicador
    "Fora do horário comercial", que o painel não tem, vira "Tempo da 1ª resposta";
  - **CFM:** o cartão diz que a resolução pede que o paciente saiba que não fala com uma pessoa e que a assistente se
    apresenta como assistente virtual (DEC-157), sem "fala com uma IA";
  - **planos:** as listas de "Ver tudo o que inclui" continuam completas (sem o Reservio); "até 3 pessoas" e "até 5.000
    mensagens" viram uma linha abaixo dos cartões ("Em todos os planos" e "No Essencial e no Gestão", porque no
    Enterprise o escopo é a proposta). A Implantação completa diz "em dias úteis" e que, no teste, ela é feita durante o
    teste e só é cobrada se a clínica continuar (Termos v8, 4.5 e 4.11);
  - **Dúvidas: 15** (eram 24), as que tiram objeção de compra. Ficam: as 6 de Atendimento; "Preciso trocar de sistema?";
    "Preciso entender de IA?", "Posso testar…?", "Serve para dentista…?"; o fim dos 7 dias, cancelar e as mensagens;
    o número e o CFM. Saem: tempos de consulta, lembrete, trazer os pacientes, ajustes, dividir o consultório, o que é a
    Implantação completa, mudar de plano, dono dos dados e por onde os dados passam (cada uma tem a resposta em outro
    lugar da página ou num guia). "Como cancelo?" ganha "No mensal, se a assistente ainda não entrou no ar, o contrato
    termina no dia em que você confirma" (DEC-196, `sql/091`);
  - **dicionário:** "Perguntas antes de agendar" no site e no `contratar.html`; "Agenda por profissional" fica no site como
    exceção anotada (o site fala também com dentista, psicólogo e fisioterapeuta);
  - **conferências novas no `verificar_site.mjs`:** as Dúvidas e o FAQPage iguais, pergunta a pergunta; e o preço do texto
    da calculadora ("mensalidade do Essencial (R$ NNN)"), no lugar da regra que procurava uma frase que não existia mais.
- **Por quê:** o levantamento de 03/11/2026 (`auditorias/2026-11-03-levantamento-pagina-inicial.md`): 3 afirmações contra
  o sistema ou os Termos, 27 ideias repetidas e 24 perguntas. A pessoa lê pouco de uma página (NN/g), e o Google só
  mostra o FAQ no resultado para sites de governo e de saúde reconhecidos (desde agosto de 2023).
- **Descartado:** cortar as listas de "Ver tudo o que inclui" (ficariam incompletas e não encurtam a página, porque ficam
  fechadas); "fala com uma IA" no cartão do CFM (a assistente se apresenta como assistente virtual, DEC-157); "até 5.000
  mensagens em todos os planos" (o Enterprise é por proposta); esperar os Termos v9 para o cartão "Sua agenda ou a nossa"
  (a clínica recebe mais do que o Anexo I promete, nunca menos).
- **Para a próxima versão dos Termos:** dizer que todos os planos podem se conectar às agendas online com integração
  disponível (hoje o Anexo I, item 2, diz que o Essencial é "sem integração com Sistema de Gestão de terceiros").
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** proposta de texto do Jean de 03/11/2026, com as 8 escolhas e as correções aprovadas no chat.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md), [painel novo](mapa/painel-novo.md)

### DEC-199
**A página do painel (/painel-da-clinica/), com prints do próprio painel e o chat do assistente de gestão**
- **Data:** 03/11/2026.
- **Decisão:** uma página nova no site, a etapa 2 de 3 (a seção da página inicial vem depois):
  - **endereço** `/painel-da-clinica/` (não colide com o `/painel/`: o service worker e o manifest do painel valem só para
    `/painel/`); indexada, no `sitemap.xml`; nesta etapa, o link fica só no rodapé da página inicial;
  - **ordem:** abertura ("A agenda, os pacientes e a assistente da clínica, num lugar só."; no celular, 1 print, a Hoje;
    do iPad em diante, a Agenda ao lado), o assistente de gestão (Gestão), um dia na clínica (Hoje, Agenda, Assistente ›
    Valores, convênios e regras, Resultados), a clínica inteira (Pacientes, Equipe, Receber dos pacientes), o que vem em
    cada plano (sem preço; "No teste grátis, você usa tudo do Gestão Inteligente" e o link para os planos) e a chamada final;
  - **prints vivos:** gerados pelo `scripts/painel_prints.mjs` a partir do próprio painel, com o servidor simulado e a
    "Clínica Exemplo" inventada (nomes abreviados, e-mails `@clinica.exemplo`, que não existe, e **todo telefone mascarado**
    na tela antes da foto, "(48) 9••••-1234"; nenhum documento), no dia fixo de 04/11/2026, em WebP 1x e 2x, carregados
    sob demanda. O `verificar_site.mjs` confere os arquivos, o texto alternativo, a largura e a altura, e **avisa** quando
    o painel mudou depois dos prints (o resumo do `painel/index.html` no `prints.json`): aí roda o script de novo;
  - **o chat do assistente de gestão** é texto (não imagem), se escreve sozinho quando aparece na tela e para com
    "reduzir movimento". Só entra o que tem texto fixo no sistema: o pedido, a confirmação como **toque no botão
    "Confirmar"** do painel (nunca uma mensagem digitada), o cartão "O que mudou" ("Horário bloqueado: 06/11 às 08:00",
    workflow 13) e o resumo da agenda no WhatsApp (o modelo do workflow 13); as falas do assistente seguem o formato das
    instruções dele, com a legenda "Conversa ilustrativa." Os pontos dizem que ele pede a confirmação antes de mudar e só
    muda com "Pode fazer alterações" ligado, e que o resumo chega "no horário que você escolher";
  - **plano:** o que é do Gestão aparece marcado (pela `rx_recursos`: `assistente_dono`, `pacientes`, `medicos`, `fila`);
  - **Analytics:** os botões levam `origem=painel_pagina_topo` e `painel_pagina_final` ao contratar (cadastro.origem_clique,
    Central › Crescimento, sem mudar o servidor) e o `iniciar_teste` só depois do "Aceitar".
- **Por quê:** o projeto do Jean de 03/11/2026 (mostrar a tela de verdade a quem está decidindo), com as 8 escolhas e os 3
  ajustes dele (o título, nenhum telefone completo nos prints, a confirmação como toque).
- **Descartado:** `/conheca-o-painel/`; preço na página (fica só nos planos da página inicial, que o `verificar_site.mjs`
  confere); "Ajustes da agenda" no bloco de mudar o que a assistente responde (é a tela Assistente › Valores, convênios e
  regras); a troca de preço no chat (o assistente mostra o texto inteiro do campo); uma Action que refaz os prints sozinha;
  o link também no rodapé dos guias; os 2 prints empilhados na abertura do celular; o painel rodando na página e o vídeo
  (uma versão 2, se os números mostrarem que vale).
- **Situação:** vigente; completada pela DEC-200 (o topo e o rodapé dos guias e os links fora da página inicial).
- **Código antigo:** —
- **Origem:** projeto "Página do Painel" do Jean de 03/11/2026, aprovado no chat.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-200
**A página do painel integrada como os guias, e "Preferências de cookies" também na página do anúncio**
- **Data:** 04/11/2026.
- **Decisão:** sem mudar o texto nem os prints da página do painel (`/painel-da-clinica/`):
  - **topo e rodapé:** os mesmos dos guias, **montados pelo `scripts/guias_montar.mjs` a partir do `guias/_fonte/molde.html`**
    (entre as marcas "topo do site" e "rodapé do site"), com o `guias.css`. O "Começar grátis" do topo leva a origem
    `painel_pagina_menu` (a Central separa os cadastros vindos dali); os guias continuam com `topo`;
  - **o link "O painel da clínica"** no rodapé e no menu do celular do molde (os 6 guias, a página Guias e a página do
    painel) e no menu do celular da página inicial (o rodapé dela já tinha). **No menu do computador, não:** não cabe
    (1.078 px numa tela de 1024 na página inicial; 1.215 e 1.169 px no topo de 1.160 px em 1280, na inicial e nos guias);
  - **dados estruturados:** Organization (a mesma `@id` da página inicial), WebPage e o caminho Início › Painel da clínica
    (BreadcrumbList), sem FAQ e sem caminho visível na página; o `verificar_site.mjs` confere;
  - **`scroll_depth`** como na página inicial (25, 50, 75 e 90%), só depois do "Aceitar";
  - **"Preferências de cookies"** no rodapé da página do painel e da página do anúncio (as duas têm Google Analytics e não
    tinham como reabrir o aviso). O clique fica no `assets/consentimento.js` (qualquer `[data-cookies]`), então a página do
    anúncio ganha só o botão, sem script novo. O `verificar_site.mjs` exige o botão na página inicial, na do painel e na do
    anúncio. **Nota de 04/11/2026:** o `contratar.html` (um rodapé só com o botão, no fim da página) e o `onboarding.html`
    (ao lado da Política, no rodapé) também ganharam o botão, no mesmo estilo discreto, e entraram na regra do
    `verificar_site.mjs`: agora são as 5 páginas com Google Analytics.
- **Por quê:** pedido do Jean de 04/11/2026: a página ficou fora do padrão das outras do site.
- **Descartado:** "Painel" curto no menu (fica ao lado de "Entrar no painel" e confunde); o item no menu do computador; o
  caminho visível na página; a origem `topo` como nos guias; o topo e o rodapé copiados à mão.
- **Situação:** vigente. Completa a DEC-199 (que dizia "link só no rodapé da página inicial").
- **Código antigo:** —
- **Origem:** pedido do Jean de 04/11/2026, decisões 1-A, 2-A, 3-A e 4-A no chat.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-201
**A seção do painel na página inicial (etapa 3 de 3)**
- **Data:** 04/11/2026.
- **Decisão:** a seção `#gestao` da página inicial apresenta o painel e leva à página dele, sem mudar o lugar, o id e o título:
  - **rótulo** "O painel da clínica" (era "Para você"), o mesmo texto do link do menu e do rodapé (DEC-200);
  - **um print, a tela Resultados** da "Clínica Exemplo" (os mesmos arquivos da página do painel, `loading="lazy"`), com a
    legenda "A tela Resultados de uma clínica de exemplo."; saem os desenhos em código e os estilos deles;
  - **a conversa de WhatsApp sai:** ela mostrava "Confirmar" e "Cancelar" num balão de WhatsApp, mas lá o assistente de
    gestão só manda texto (workflow 13: "No WhatsApp nada muda (o 10 manda só o texto)") e a confirmação é a resposta "sim"
    na mensagem seguinte; e o "Bom dia, Dra. Ana! …" não era o modelo do resumo. A conversa real está na página do painel;
  - **os 4 pontos** iguais à página do painel: "tempo da 1ª resposta" (o nome do painel); "O que a assistente responde" no
    lugar de "Ajustes na hora" (que se confundia com "Ajustes da agenda"); o resumo da agenda "no horário que você escolher";
    e "Antes de mudar algo, ele mostra o que vai mudar e pede a sua confirmação" no lugar de "Ele sempre pede a sua
    confirmação antes de agir" (a confirmação é uma instrução à IA, regra 3 do workflow 13, não uma trava);
  - **o link "Ver o painel por dentro"** para `/painel-da-clinica/`, com `data-cta="painel_ver_por_dentro"` (o `click_cta`
    dos outros links da página); o `scroll_depth` da página inicial continua igual;
  - o `verificar_site.mjs` confere o print (arquivo, texto alternativo, tamanho e `loading="lazy"`) e o link; o teste
    `painel_da_clinica.mjs` confere a seção em 390, 820 e 1280 px, o print só ao chegar, o `click_cta` e o `scroll_depth`.
- **Por quê:** a etapa 3 do projeto do painel (DEC-198 deixou a seção para "a etapa do Painel"); pedido do Jean de
  04/11/2026, decisões 1-A, 2-A, 3-B e 4-A.
- **Descartado:** "Painel da clínica" como rótulo; 2 prints (Resultados e Hoje) a partir do iPad; "Ajustes na hora" como
  estava; a conversa de WhatsApp sem os botões, com o "sim" digitado.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** pedido do Jean de 04/11/2026, aprovado no chat.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-202
**A moldura de celular, os preços com espaço fixo, os planos mais curtos e os ícones**
- **Data:** 04/11/2026.
- **Decisão:**
  - **A conversa do topo inteira no celular:** a tela do mockup tinha 440 px de altura no celular e a última mensagem
    ("Pronto, consulta marcada…") ficava cortada em 168 px. Agora a altura vem da moldura (a seguir) e a conversa cabe
    inteira a 360, 390 e 430 px, com a mesma animação.
  - **Uma moldura de celular** (`.moldura` no `index.html` do site) para os mockups de celular da página inicial: as
    proporções do iPhone 18 Pro Max (tela de 440×956 pt), cantos arredondados e a ilha no alto, sem logo nem marca; um valor
    só (`--mw`, a largura) define o tamanho. Usam a moldura a conversa do topo (360 px; 320 px no celular, o menor tamanho em
    que a conversa cabe) e o print da seção do painel (260 px; 340 px no computador), com uma faixa branca no alto do print,
    no lugar da barra de status, para a ilha não cobrir a tela. O "Teste a assistente agora" fica sem moldura: é um chat em
    que a pessoa digita, não a imagem de um celular.
  - **A seção "O painel da clínica" no computador (opção A):** o texto mais largo (colunas de 1,15 e 0,85, espaço de 80 px)
    e a moldura de 340 px centrada na altura do texto. Nenhum texto nem print muda.
  - **"R$" com espaço fixo** em todos os preços do site (página inicial, contratar, página do anúncio e onboarding):
    `R$&nbsp;299` no texto e `'R$\u00a0'` nos scripts, para o valor não quebrar a linha longe do "R$". Os guias e a página do
    painel não têm preço em texto. Nenhum valor muda. O `verificar_site.mjs` acusa "R$ " com espaço comum nas páginas do
    site (fora o app do painel, a Central, os Termos e as demonstrações) e as conferências de preço aceitam o espaço fixo.
  - **A caixa da Implantação completa** fica com o mesmo título, 2 itens ("Configuramos a assistente com você e deixamos
    o WhatsApp e o painel prontos." e o "1 ano de suporte…" de antes) e a frase "No teste grátis, só é cobrada se você
    continuar. Sem ela, você configura pelo formulário e pelo painel." (Termos v8, 4.5 e 4.11).
  - **O rodapé dos planos** passa de 5 para 4 itens: "Troca de plano pelo painel" e "Ajustes a qualquer hora, pelo
    painel" viram "Troca de plano e ajustes pelo painel".
  - **A nota das mensagens e a Dúvida "Como as mensagens são contadas?"** dizem o mesmo: "avisamos perto do limite e, se
    passar, só cobramos a mais com o seu aceite por escrito" (antes, uma dizia "perto do limite" e a outra "se passar"; o
    workflow 10 avisa nos dois, em 80% e em 100%).
  - **Ícones**, da mesma arte (`assets/logo-rxsync.png`): o favicon de 32 e o de 512 com margem interna; o 180 da Tela de
    Início do iPhone quadrado, com fundo inteiro e o traço dentro da área segura; e dois novos, `rxsync-maskable-192.png` e
    `rxsync-maskable-512.png`, com fundo inteiro e o traço nos 80% centrais. Os manifests do painel e da Central levam o 192
    e o 512 com `"purpose": "any"` e os maskable com `"purpose": "maskable"`, e o `verificar_site.mjs` confere. O antigo
    `assets/favicon-rxsync.png.PNG` fica (o app do paciente da demonstração aponta para ele).
- **Por quê:** pedido do Jean de 04/11/2026: a conversa cortada no celular, um padrão para os mockups de celular, a seção
  do painel no computador, preços que não quebram a linha, a caixa da Implantação mais curta sem duas versões do mesmo
  texto, e ícones que não ficam cortados nas máscaras redonda e do iPhone.
- **Medidas:** a página fica 57 a 81 px mais alta no celular (360: 20.710 → 20.767; 390: 19.868 → 19.927; 430: 19.050 →
  19.131), 56 px a 820 e 217 px a 1280 e 1440 (11.718 → 11.935); a abertura não ganha arquivo novo (só CSS). Fotos em
  `docs/auditorias/fotos/2026-11-04-moldura-precos-icones/`.
- **Descartado:** a opção B da seção do painel (moldura de 360 px sobre um fundo cinza, 119 px mais alta e perto de um
  cartão); moldura de 300 px no celular (ainda cortava 20 px); moldura no "Teste a assistente agora"; o espaço fixo no app
  do painel (fica para depois) e nos Termos (texto jurídico, com versão própria).
- **Para depois (proposta, não feita):** a página `/painel-da-clinica/` usar a mesma moldura nos prints de celular, num PR
  próprio.
- **Achado:** a Dúvida "O que acontece no fim dos 7 dias?" ("tudo do Gestão Inteligente") e a cláusula 4.11 dos Termos v8
  ("o plano que escolheu") dizem coisas diferentes sobre o teste grátis; virou a #257, para decisão do Jean.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** pedido do Jean de 04/11/2026, decisões 1-A, 2-sim, 3-depois e 4-sim no chat.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-203
**A moldura comum, uma escala para os celulares, o "R$" no painel e a entrada do painel e da Central**
- **Data:** 04/11/2026.
- **Decisão:** só aparência; nenhum texto, regra ou lógica muda.
  - **Moldura comum:** a `.moldura` (DEC-202) sai do `index.html` e vai para o `assets/ancora/moldura.css` do site, usado
    pela página inicial e pela `/painel-da-clinica/`. A cor é a do `--texto` do Âncora.
  - **Uma escala** (`--mw-escala`, a largura da moldura): 320 px até 767 px de largura (o menor tamanho em que a conversa do
    topo cabe inteira); de 768 px em diante, até 340 px, sem passar da altura da tela visível menos 80 px e nunca abaixo
    de 320 px; numa coluna mais estreita (as 3 colunas de "Para a clínica inteira"), a largura da coluna. No computador, a
    coluna do celular tem o tamanho da moldura e o texto ocupa o resto (o topo e "O painel da clínica" da página inicial,
    "Um dia na clínica" da `/painel-da-clinica/`). O cartão "Resposta em segundos" vai para o canto de cima da moldura.
  - **Os prints de celular da `/painel-da-clinica/`** (8) entram na moldura; os 4 que não tinham a altura da tela
    ("Precisa de você", Pacientes, Equipe e Receber dos pacientes) foram gerados de novo em 390×844. O print do iPad fica
    como está.
  - **"R$" com espaço fixo no app do painel** (12 lugares: 9 na Conta, 2 na Agenda e a dica do campo "Preços"), com
    `\u00a0`; nenhum valor muda; o `verificar_site.mjs` passa a conferir o painel.
  - **A entrada do painel e da Central com o mesmo layout** (`assets/ancora/entrada.css`, montado no estilo de cada uma):
    a logo nova e o nome no alto; campos de 48 px com o rótulo em cima; "Mostrar"/"Esconder" dentro do campo da senha;
    o erro logo acima do botão, com fundo, ícone e palavra; o botão "Entrando…" enquanto confere; foco visível; os links
    "Esqueci a senha" e "Voltar" como link; no celular, o cartão no alto (o teclado não cobre o botão); do iPad em diante,
    no meio da tela. O e-mail continua com `autocomplete="username"` (é o que o iPhone liga à senha salva, com o
    `current-password`). A forma de entrar, a sessão e o que vem depois não mudam.
- **Por quê:** pedido do Jean de 04/11/2026: os celulares ocupavam espaço demais e tinham tamanhos diferentes, a página do
  painel usava prints soltos, o painel ainda quebrava "R$" longe do número e as duas entradas eram diferentes.
- **Medidas** (largura da moldura; altura da seção antes → depois): página inicial a 1280 px (tela de 800 de altura):
  moldura 331 px (eram 360 e 340), topo 984 → 922, "O painel da clínica" 998 → 959; a 1440: 340 px, 984 → 941 e 998 →
  978; no celular (390): 320 px, topo igual (1.487), "O painel da clínica" 1.574 → 1.688. `/painel-da-clinica/`: a página
  fica mais longa (390: 10.354 → 11.365; 1280: 7.803 → 8.246), porque os prints eram de 260 a 300 px sem moldura. A
  conversa do topo continua inteira em todas as larguras. A abertura ganha o `moldura.css` (0,6 KB comprimido): +0,3 KB
  na página inicial e +0,6 KB na do painel, aceitos pelo Jean. Fotos em
  `docs/auditorias/fotos/2026-11-04-moldura-escala-entrada/`.
- **Descartado:** escala de 300 px (cortava a conversa do topo); uma cópia da moldura em cada página (sem o arquivo
  comum); `autocomplete="email"`; moldura de iPad.
- **Nota (05/11/2026):** borda fina no lugar da moldura de iPhone, pedido do Jean em 04/11/2026: o visual do celular
  antigo da página inicial (borda de 10 px e cantos de 44 e 36 px a 360 px de largura, escalados; sem a ilha e sem a faixa
  da barra de status), com a tela na proporção dos prints (390×844). A escala e o componente único continuam.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** pedido do Jean de 04/11/2026, decisões 1-sim, 2-sim e 3-sim no chat.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md), [painel](mapa/painel.md), [central](mapa/central.md)

### DEC-204
**Página inicial: a retomada e a pausa da equipe sem detalhe que envelhece, e o teste ao vivo só com a conversa**
- **Data:** 10/11/2026.
- **Decisão:**
  - **cartões de "O que ela faz"**: "Retoma conversas paradas" diz "Se o paciente para antes de marcar, ela retoma."
    (sai o "uma vez só": desde a DEC-123 a retomada é uma por mensagem do paciente, não uma por conversa); "A equipe assume
    quando quiser" perde o "(o padrão é 2 horas)" (o tempo é escolhido no painel, em Assistente › Urgência e equipe, e
    os Termos, 10.3, já dizem o padrão). A frase não aparecia em mais nenhum lugar (Dúvidas, FAQPage, guias, página do
    painel, painel, prompts e e-mails conferidos);
  - **teste ao vivo (#teste-ao-vivo)**: sai o bloco "Agenda da clínica" (a grade, os dias, a legenda, o aviso que some
    sozinho, o CSS e o JS dele) e o balão "Consulta marcada na agenda". Fica só a conversa, num cartão de até 760 px, com
    a área das mensagens de até 560 px de altura (64% da tela no celular). A consulta marcada aparece na resposta da
    assistente; o site só conta (`mini_teste_agendou`) para a medição e o funil;
  - **workflow 40**: o `/mini-teste-iniciar` deixa de devolver a `agenda` e os `profissionais` (o site não usa mais); a
    agenda de exemplo continua no servidor, para a IA oferecer e marcar os horários. Cenário `40_inicio_sem_agenda`.
- **Por quê:** pedido do Jean (plano de 10/11/2026, grupo A, itens 1 e 2): os textos prometiam um detalhe que não é
  regra, e a agenda dividia a atenção e o espaço da conversa, que é o que o visitante quer testar.
- **Descartado:** deixar o 40 mandando a agenda sem uso (dado a mais na resposta, sem leitor).
- **Situação:** vigente. **Ordem do Merge:** primeiro o PR do `rxsync` (o site antigo desenha a agenda com o que o 40
  manda), depois o deste repositório.
- **Código antigo:** —
- **Origem:** plano de 10/11/2026, aprovado pelo Jean (grupo A).
- **Mapa:** [site](mapa/site.md), [jornadas](mapa/jornadas.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-205
**Excluir a clínica na hora: a de verdade só a pedido dela, guardando o mínimo; o WhatsApp e o Chatwoot saem na hora**
- **Data:** 10/11/2026.
- **Decisão (`sql/093`, workflows 04 e 31; Central):**
  - **a pedido da clínica** (Opção 1 do plano de 10/11/2026): "Excluir a clínica" numa clínica de verdade apaga tudo na
    hora (agenda, pacientes, conversas, FAQ, o painel e a conta, e, pelo 31, a instância da Evolution e o Chatwoot) só
    quando ela pediu e abriu mão dos 15 dias da cláusula 19.2. O pedido fica escrito (o motivo e como ela pediu, em
    `combinados_comerciais`, tipo `exclusao_a_pedido`) e é prova por 5 anos. Fica guardado só o mínimo que a lei e os
    Termos pedem: o cadastro e o aceite (5 anos, DEC-168; o fim conta do dia do pedido) e o registro da Central. No Asaas,
    só a assinatura é cancelada (o cliente e as cobranças pagas ficam, registro fiscal);
  - **sem o pedido:** encerra hoje, como antes, mas a assistente para e o WhatsApp é desconectado na hora (cláusula 19.1);
    os dados saem em 15 dias; a clínica pode pedir os dados nesse prazo (o e-mail diz como);
  - **na hora:** o 04 chama o 31 (gatilho "Pedido da Central (agora)", sem esperar) para apagar ou desconectar; a rodada
    das 8h10 continua como segunda chance. Vale também para a clínica de teste (antes, só às 8h10);
  - nos três casos, ela sai da lista "Todas" da Central na hora (DEC-206);
  - **Termos:** não mudam (a clínica pode abrir mão de um direito dela). **Política v22** (DEC-206): a linha "Contrato
    encerrado" ganha a eliminação na hora a pedido, e a nova linha do pedido (5 anos).
- **Por quê:** pedido do Jean (plano de 10/11/2026, grupo B, item 3): excluir tem de apagar e sumir na hora, dentro do que
  os Termos e a lei permitem.
- **Descartado:** Termos v9 sem os 15 dias (30 dias de aviso, direito de recusa e só para quem aceitar a v9); apagar
  sempre na hora sem o pedido (descumpre a cláusula 19.2); um workflow novo só para apagar (o 31 já tem o caminho).
- **Situação:** vigente. Substitui em parte a DEC-190.
- **Código antigo:** —
- **Origem:** plano de 10/11/2026, aprovado pelo Jean (decisão 1: Opção 1).
- **Mapa:** [central](mapa/central.md), [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-206
**Congelar, renovar e reativar a clínica; a lista sem as que saíram; o cadastro numa folha só; os dados por e-mail; Política v22**
- **Data:** 10/11/2026.
- **Decisão (`sql/093`, workflows 04 e 31; Central; `privacidade.html`):**
  - **Congelar** (Ações, nível 3, com o motivo e o combinado; só contratada e no ar, sem cobrança vencida): situação
    "Congelado". A assinatura do Asaas é cancelada (pela fila) e **recriada** ao reativar (decisão 3, testar antes no
    sandbox); o painel fecha (`rx_painel_aberto`); a assistente, os lembretes, o relacionamento, o resumo e a integração
    param (`ativo` = NAO, como na pausa); o WhatsApp é **desconectado** na hora (decisão 4; a instância fica); os dados
    ficam. Vale **90 dias, renovável** (decisão 5): o 31 avisa em Clientes 7 dias antes, no dia e a cada 7 dias depois, e
    ela não volta sozinha;
  - **Reativar:** volta à situação de antes, com o próximo vencimento escolhido (o sugerido é o antigo mais os dias
    congelados); os dias congelados somam em `congelado_dias_total`, e o fim do ano contratado anda junto (decisão 6). A
    clínica conecta o WhatsApp de novo em Conta › WhatsApp da clínica;
  - **diferença para a pausa (8.4) e a suspensão (11.7):** nas duas, a mensalidade continua e o painel abre; no
    congelamento, não há cobrança e o painel fecha. É um combinado comercial (a RXSync abre mão da mensalidade), registrado
    em `combinados_comerciais`: os Termos não mudam;
  - **os dados com a clínica congelada** (ajuste do Jean): o envio da Central ("Enviar os dados ao e-mail do cadastro")
    vale congelada e passa a levar a agenda e os pacientes em planilha, além das conversas (cláusula 19.2);
  - **a lista** (item 5): "Todas" sem as canceladas, com os dados apagados, sendo excluídas ou com o encerramento para
    hoje ou antes (filtro "Canceladas e excluídas"); pausadas e congeladas continuam, com selo; filtro "Congeladas"; a
    busca em "Todas" acha também as que saíram; o teste encerrado (nos 15 dias) continua em "Todas" (decisão 7);
  - **o cadastro numa folha só** (item 6): Ações › "Editar o cadastro" (contato, empresa, e-mail de entrada do dono e, na
    de teste, a modalidade), nível 2, ou 3 quando o e-mail de entrada muda, com o aviso ao antigo e ao novo. Saem o
    botão "Trocar o e-mail de entrada do dono" e as ações `cliente_editar_login` e `cliente_editar_modalidade`;
  - **Política v22** (decisão 2: sem os 30 dias, vigente na publicação, com o e-mail curto às clínicas): a eliminação na
    hora a pedido, o contrato congelado e o envio da agenda e dos pacientes (seção 8).
- **Por quê:** pedido do Jean (plano de 10/11/2026, grupo B, itens 4 a 6) e as decisões 2 a 7.
- **Descartado:** pausar a assinatura no Asaas em vez de cancelar e recriar (o Asaas não tem uma pausa documentada; o
  sandbox confirma antes do uso); manter o WhatsApp conectado congelado (os dados dos pacientes continuariam chegando).
- **Situação:** vigente. Substitui em parte a DEC-190.
- **Código antigo:** —
- **Origem:** plano de 10/11/2026, aprovado pelo Jean (decisões 2 a 7 e o ajuste da exportação com a clínica congelada).
- **Mapa:** [central](mapa/central.md), [clientes](mapa/clientes.md), [financeiro](mapa/financeiro.md), [painel](mapa/painel.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-207
**Os lugares das assistentes saem da lista oficial, e a resposta tem os caminhos conferidos antes de enviar**
- **Data:** 10/11/2026.
- **Decisão (`sql/094`, workflows 06 e 13; `scripts/ia_listas.mjs`):**
  - **o caso:** no chat do painel, o assistente de gestão mandou o Jean para "Agenda › Ajustes da agenda › Limites" para
    cadastrar os números que a assistente não atende; o campo fica em Assistente › Limites. A regra 12 das instruções do
    13 listava só os nomes dos lugares, sem dizer o que há em cada um;
  - **a lista dos lugares é gerada:** a regra 12 do 13 e a regra "Lugares" da `rx_central_ia_prompt` (06) saem da lista
    oficial dos caminhos de toque (`scripts/caminhos_validos.json`), com o que fica em cada lugar entre parênteses (o
    catálogo de campos do painel, que a lista gravada passou a trazer). O `scripts/ia_listas.mjs --gravar` escreve nos
    workflows e no SQL, e o `verificar.mjs` confere que o texto bate com a lista;
  - **o passo "Conferir caminhos da resposta"** (13 e 06, antes de responder): cada caminho escrito na resposta é
    conferido com a lista. Se não existir e a frase citar um campo conhecido, ou o último nome for o de uma tela
    conhecida, troca pelo caminho certo; se não der, troca por 'procure "…" na lupa do painel' (na Central, 'na busca
    da Central'). O que existe não muda;
  - **o aviso:** quando há troca, sai um aviso em Alertas, no máximo um por dia por assistente
    (`rx_central_ia_caminho_aviso`, `avisos_internos_dia`), só com o número de trocas, sem o texto da conversa;
  - **o 06 conhece os lugares do painel da clínica**, além dos da Central.
- **Por quê:** a IA não pode mandar a clínica (nem o Jean) para um lugar que não existe; a lista escrita à mão ficava
  velha e não dizia o que há em cada tela.
- **Descartado:** só melhorar o texto da regra (a IA ainda pode inventar); barrar a resposta inteira quando há um caminho
  errado (a pessoa ficaria sem resposta); mandar o texto da conversa no aviso (pode citar paciente).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano de 10/11/2026, aprovado pelo Jean (grupo C, item 7).
- **Mapa:** [atendimento](mapa/atendimento.md), [central](mapa/central.md), [painel-novo](mapa/painel-novo.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-208
**Revisão completa dos caminhos: botões gravados, documentos atuais conferidos e históricos marcados**
- **Data:** 10/11/2026.
- **Decisão (#219; `scripts/painel_alcance.mjs` do `rxsync`, `scripts/caminhos_conferir.mjs`, `scripts/verificar.mjs`):**
  - a lista gravada (`painel_alcance.mjs --gravar`) passa a guardar também **os botões de cada tela** ("botoes"), o
    catálogo dos campos com o lugar de cada um ("campos"), o caminho mais curto de cada tela ("telas") e os nomes
    inventados do teste ("exemplos");
  - **o nome de botão entre aspas no fim de um caminho passa a ser conferido**: tem de ser um botão, um link, uma aba
    ou uma chave daquela tela;
  - o `verificar.mjs` passa a conferir também `docs/mapa/`, `docs/lgpd/`, o `README.md`, o `CLAUDE.md` e **a descrição
    do PR** (o `verificar_site.mjs` do `rxsync`, a descrição do PR de lá);
  - **os documentos históricos** (`docs/decisoes.md`, `docs/front/plano.md`, `docs/planos/` e `docs/pente-fino/`) ganham
    no alto a marca "caminhos-antigos: começo": guardam os caminhos da época e não são conferidos; sem a marca, o
    `verificar.mjs` acusa;
  - os caminhos quebrados dos documentos atuais foram corrigidos (cerca de 100: `painel-novo.md`, `funcionalidades.md`,
    `central.md`, `site.md` e os outros).
- **Por quê:** o documento que descreve a tela velha é um dos erros que não podem voltar (método de produto, erro 6).
- **Descartado:** corrigir os caminhos dos documentos históricos (eles contam o que foi decidido na época).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano de 10/11/2026, aprovado pelo Jean (grupo C, item 8); #219.
- **Mapa:** [README do mapa](mapa/README.md), [painel-novo](mapa/painel-novo.md)

### DEC-209
**O assistente de gestão muda os ajustes do painel, com proposta e confirmação**
- **Data:** 10/11/2026.
- **Decisão (`sql/094`, workflows 13 e 24; `scripts/ajustes_assistente.json`):**
  - **o fluxo:** o dono pede; `ver_ajuste` lê o valor de hoje; `propor_ajuste` guarda uma proposta (o que muda, antes e
    depois), válida por 10 minutos, e nada é gravado; o assistente mostra "Vai mudar… Confirma?"; `confirmar_ajuste` só
    funciona se a resposta da pessoa veio **depois** da proposta (outra rodada da conversa, conferida no banco: a IA não
    consegue pular a confirmação); a gravação passa pelo workflow 24, com as mesmas validações do painel (`rx_recursos`,
    formato, limites, só o dono) e fica no registro como "pelo assistente de gestão" (Conta › Acessos recentes);
  - **só com "O assistente pode fazer alterações" ligado** (Termos, 7.10);
  - **entra:** os campos do painel (65 dos 74), as perguntas frequentes, os feriados, os médicos e tipos de consulta e
    as perguntas antes de agendar;
  - **fica de fora (decisão do Jean):** o próprio assistente de gestão (ligar e desligar, os números autorizados e o que
    ele pode fazer); o que leva dinheiro ou socorro para outro lugar (o link de pagamento, inclusive o do tipo de
    consulta, a chave do Asaas, o telefone de urgência e o WhatsApp que recebe os avisos); e o que é do contrato ou da
    segurança (o e-mail da conta, o responsável técnico, a equipe do painel, o plano, a cobrança, o WhatsApp da clínica
    e a exclusão da conta);
  - **uma lista só:** o `scripts/ajustes_assistente.json` diz o que fica de fora e os assuntos além dos campos; o
    catálogo vem da lista dos caminhos. O `verificar.mjs` confere que o 13, o 24 e o banco batem com ela;
  - a ferramenta `alterar_informacao` (13 campos, sem proposta guardada) sai: tudo passa pelo fluxo novo;
  - o resumo do dia (horário e dias) entra, porque não é ligar, número autorizado nem permissão.
- **Por quê:** pedido do Jean: mudar qualquer ajuste pela conversa, sem a IA poder gravar sem a confirmação.
- **Descartado:** confiar só na regra "pergunte Confirma?" das instruções (a IA pode pular); gravar direto no banco pelo
  13 (o 24 já tem as validações e o registro).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano de 10/11/2026, aprovado pelo Jean (grupo C, item 9).
- **Mapa:** [atendimento](mapa/atendimento.md), [painel](mapa/painel.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-210
**GEO: aparecer nos assistentes de IA sem truque**
- **Data:** 10/11/2026.
- **Decisão (`rxsync`: `robots.txt`, `sitemap.xml`, `index.html`, `scripts/verificar_site.mjs`; aqui: `docs/geo.md`):**
  - **`robots.txt`:** cada robô escrito pelo nome. Liberados: os buscadores (Googlebot, Bingbot, Applebot), as buscas dos
    assistentes (OAI-SearchBot, ChatGPT-User, PerplexityBot, Perplexity-User, Claude-SearchBot, Claude-User) e os robôs
    de treino GPTBot, ClaudeBot, Google-Extended, Applebot-Extended, CCBot e Meta-ExternalAgent. Barrado: Bytespider.
    Fora para todos (antes só tinham "não indexar"): `/painel/`, `/central/`, `/demo/`, `autoedicao.html`,
    `onboarding.html`, `conectar.html`, `contratar.html`, `conta-excluir.html` e `teste.html`. A página do anúncio e os
    Termos continuam abertos ao robô, com "não indexar" (o robô precisa ler a página para ver o aviso);
  - **`sitemap.xml`:** o `verificar_site.mjs` trava (antes só avisava) o PR que muda uma página do sitemap sem mudar o
    `lastmod`, a data no futuro e a página com "indexar" fora do sitemap; os guias seguem pelo `revisado-em`;
  - **dados estruturados:** sete ofertas, uma por preço (mensal, anual em 12 vezes e anual à vista do Essencial e do
    Gestão Inteligente, e a Implantação completa como oferta própria, não mais dentro da mensalidade), conferidas pelo
    nome e pelo valor com o `precos_oficiais.json`;
  - **Dúvidas e FAQPage:** uma aba nova, a primeira, "A RXSync", com "O que é a RXSync?", "Para quem é?", "Quanto custa?"
    e "Como funciona?", cada uma com a resposta na primeira frase (19 perguntas);
  - **guias:** o PR do site não muda texto de guia; a primeira frase que responde ao título vai num PR por guia, só nos
    que não começam assim (em 10/11/2026, só "Mensagens prontas para a recepção");
  - **o `verificar_site.mjs` também trava:** um robô da lista fora do nome ou barrado, o Bytespider liberado, uma página
    de uso aberta, uma página barrada sem "não indexar" ou no sitemap, e o `llms.txt`;
  - **para o Jean (`docs/geo.md`):** o Bing Webmaster Tools importado do Search Console, as 8 perguntas para testar
    todo mês e o canal "IA" no Analytics.
- **Por quê:** os assistentes de IA buscam pelo próprio robô (e o ChatGPT e o Copilot também pelo Bing); com cada um
  escrito pelo nome, a escolha fica explícita e conferida. As perguntas diretas e as ofertas completas dão a resposta
  pronta, com o preço certo.
- **Descartado:** `llms.txt` (nenhum desses assistentes o usa hoje); texto escondido ou página só para robô; barrar os
  robôs de treino (ajudam a RXSync a ser conhecida).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano de 10/11/2026, aprovado pelo Jean (grupo D, itens 10 e 11).
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-211
**A prospecção mais simples (E1 a E5)**
- **Substituída por DEC-224** (01/12/2026: a prospecção saiu do RXSync), menos o preço da OpenAI preenchido em Métricas, que fica (`sql/109`).
- **Data:** 11/11/2026.
- **Decisão** (`sql/095` a `sql/099`; workflows 04, 53 e 06; `rxsync`: `central/fonte/08_prospeccao.js`):
  - **sai de verdade** (tela, ações, SQL, nós, cenários e docs):
    - o "Aprovar", o "Descartar", o "Aprovar todos" e o filtro "Para aprovar" (`prosp_lead_aprovar`,
      `prosp_leads_aprovar_todos`): desde o `sql/036` nenhum lead nascia "para aprovar". Os que restassem viram
      "descartado", e a situação sai da regra de `prosp_leads`;
    - os créditos do mês da campanha e os créditos por busca (sem efeito desde o `sql/036` e o `sql/085`);
    - o "Sugerir melhorias" (a ação, a chave `prosp_politica_sugestoes`, a tabela `prosp_sugestoes_pedidos`, o caminho
      no 53 e os 4 nós do 04), que nunca foi ligado;
    - a página Buscas e o "Buscar agora": buscar fica no público; o teto geral fica em Públicos;
  - **sai da tela e fica no banco, com o padrão valendo:** o teste A/B (sorteio, vencedor, objetivo, atribuição,
    aprendizado: a campanha antiga com duas mensagens aparece só para leitura e continua sorteando); os relatórios
    detalhados, "Anotar" e Custos (o preço da OpenAI passa a ser preenchido em Métricas, no cartão "Custo de IA"); as
    regras próprias, que ficam **desligadas** (`sql/096`), com as 4 fixas só para leitura no fim de Números. Fica um
    relatório simples: enviadas, responderam, positivas, cadastros, onde as conversas pararam e as objeções;
  - **continua:** a classificação das conversas (53); a Política e o teste de balanceamento não mudam (a frase da
    Política v22 sobre a análise das conversas é um "pode" e fica sem uso);
  - **no "Avançado" da campanha (fechado):** mais públicos e conjuntos, os filtros finos do público e "Exportar planilha".
    Os avisos por campanha ficam com o padrão, fora da tela;
  - **um prompt por campanha, num lugar só** (Prospecção › Prompt da IA): o texto, as regras fixas travadas, "Testar
    conversa" em folha, as versões com "Voltar a esta versão" e as conversas de cada versão. O prompt próprio do anúncio
    sai (`sql/097`, que para se algum anúncio não encerrado tiver um);
  - **a campanha em 5 passos** (molde F): quem recebe, a mensagem, o que a IA conta, número e horário, confira e ligar.
    "Ligar a campanha" (`prosp_ligar_tudo`, nível 3 com a senha recente) liga numa confirmação só a campanha, os
    conjuntos, as mensagens, o número e as chaves de busca, IA e disparo que faltarem, com as mesmas travas do
    `ligar_chave` (o disparo só com a Política v10 e o balanceamento). O número continua nascendo pausado. As duas ações
    novas (`prosp_campanha_nova` e `prosp_ligar_tudo`) ficam fora do assistente da Central;
  - **a Prospecção sem abas** (molde A): o estado numa linha, "Retomar" quando parada, "Para começar" com as 3 chaves das
    telas, "Precisa de você", as campanhas, os números da semana e as linhas para Leads, Números, Prompt da IA e Públicos.
    Leads junta Leads e Conversas (o nome "Leads" fica, porque os avisos do banco citam "Prospecção › Leads");
  - **exceção ao molde E registrada aqui:** o Prompt da IA salva com o botão "Salvar a versão nova" (como a grade de
    horários), porque cada versão é imutável (DEC-070). Os filtros finos do público ficam fechados para a página não
    passar de 2 telas; as regras fixas ficam no fim de Números (não há molde de página só de leitura).
- **A segurança não muda:** SAIR, "não contatar", janelas, tetos, barreiras de pessoa e de preço, aquecimento e os 60 dias
  entre campanhas; os workflows 50, 51, 52 e 54 não mudam.
- **Por quê:** pedido do Jean: usar a prospecção depois de meses parada sem manual e sem pedir explicação a uma IA.
- **Descartado:** renomear Leads para "Conversas" (exigiria copiar a `rx_prosp_lote`, o coração do disparo); o número
  ligar sozinho ao conectar; manter as regras próprias ligadas fora da tela.
- **Substitui em parte:** DEC-082 (o vencedor e o relatório na tela), DEC-096 (o prompt próprio do anúncio e o lugar do
  "Testar conversa"), DEC-098 (o "Sugerir melhorias"), DEC-189 (os créditos por busca) e DEC-191 (as abas da Prospecção).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** plano de 11/11/2026, aprovado pelo Jean.
- **Mapa:** [marketing](mapa/marketing.md), [central](mapa/central.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-212
**O fim do link do painel com token (`?t=`): só a sessão abre o painel**
- **Data:** 12/11/2026.
- **Decisão (`sql/100`; workflows 10, 12, 13, 23, 24, 26, 29 e 32; `/painel/` e a Central; par 1 da #268):**
  - **só a sessão:** o painel da clínica só abre com e-mail, senha e código. O token que vinha no endereço (`?t=`) não é
    mais lido em lugar nenhum: os workflows 12, 13, 24 e 32 só aceitam a sessão (o 13 e o 24, também o código de uso
    único da DEC-148), o 23 aceita a sessão ou o token do link de conexão (o do painel não vale mais lá), e o `/painel/`
    para de mandar o token nos pedidos. A coluna `cadastro.token_autoedicao` fica, só como chave interna da clínica (o
    nome é assunto da #265);
  - **o aviso:** quem abre um link de antes, com `?t=`, vê a entrada com "Este link não vale mais. Entre com o e-mail e
    a senha", e o `?t=` sai do endereço (o painel só nota que ele veio; não lê o valor). O aviso sai no par 2;
  - **em dois tempos:** o `sql/100` cria as funções sem o token (`rx_painel_token`, `rx_painel_papel`, `rx_painel_pode`,
    `rx_painel_cadastro_gravar`, `rx_painel_cliente` e `rx_conexao_achar` com a sessão) e mantém as assinaturas antigas
    até os workflows novos subirem; elas saem no SQL do par 2;
  - **o que sai junto:** a chave `painel_link_antigo` (banco e Central); a faixa "Crie sua senha" e a ação
    `senha_pedir_link` do 29; o `reenviar` do 24 (9 nós, órfão do painel antigo), com a `rx_painel_reenvio` e a tabela
    `painel_reenvios`; a `rx_email_painel_novo` (os e-mails do banco escrevem `rxsync.com.br/painel/` direto); os textos
    "o link antigo parou" e "deixou de funcionar"; a via `link` no registro (as linhas antigas ficam, 12 meses);
  - **a Central:** as ações passam a se chamar **"Reenviar o endereço do painel"** e **"Encerrar todos os acessos"**
    (nível 3: troca a chave interna e tira as sessões e os aparelhos lembrados; a senha continua). Os identificadores
    `link_painel_reenviar` e `link_painel_novo` não mudam: o registro da Central guarda o histórico por eles;
  - **os testes:** os cenários que entravam pelo token passam a entrar pela sessão do dono (`_sessao`, no
    `rodar_cenarios.mjs`), e há um cenário de "token recusado" por workflow;
  - **fica como está:** os campos do período atual no topo da resposta `indicadores` do 24. O plano dizia que eles eram
    só do painel antigo, mas é o formato que a API das extensões (workflow 26) entrega; só o comentário foi corrigido.
- **Por quê:** enquanto o link valia, quem o tivesse entrava no painel sem senha, com um link que nunca vencia; os
  Termos dizem que o painel abre com e-mail, senha e código. Decisão do Jean (#268), com os três pontos aprovados:
  os identificadores ficam, o aviso no `?t=` e as funções em dois tempos.
- **Descartado:** só desligar a chave (DEC-137); apagar a coluna `token_autoedicao` (a sessão acha a clínica por ela, e
  "painel aberto" é "token preenchido"); trocar os identificadores das ações da Central.
- **Situação:** vigente. **Conclui a DEC-159 e substitui a DEC-137.** O par 2 da #268 tira o `autoedicao.html`, o aviso
  do `?t=` e as assinaturas antigas das funções (**feito na DEC-213**).
- **Código antigo:** J-23 (#167); #139.
- **Origem:** #268 (plano do par 1, aprovado pelo Jean em 12/11/2026).
- **Mapa:** [painel](mapa/painel.md), [painel-novo](mapa/painel-novo.md), [clientes](mapa/clientes.md), [central](mapa/central.md), [atendimento](mapa/atendimento.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-213
**O painel antigo sai por inteiro: a página de passagem, o aviso do `?t=` e as assinaturas antigas das funções**
- **Data:** 12/11/2026.
- **Decisão (`sql/101`; `rxsync`; par 2 da #268):**
  - **a página:** o `autoedicao.html` do site é apagado, com a linha dele no `robots.txt`, a CSP dele e as conferências
    do `verificar_site.mjs`. Quem tiver o endereço de antes guardado cai na página "não encontrada" do site, que já tem
    o "Entrar no painel da clínica";
  - **o aviso:** sai o "Este link não vale mais" da entrada do painel. Um link de antes, com `?t=`, abre a entrada
    normal; o `?t=` não é lido nem notado;
  - **as funções:** o `sql/101` apaga as seis assinaturas com o token que o `sql/100` deixou de propósito
    (`rx_painel_token`, `rx_painel_papel`, `rx_painel_pode`, `rx_painel_cadastro_gravar` e `rx_painel_cliente` com o
    token, e a `rx_conexao_achar(token)` do `sql/040`). Nenhum workflow muda: todos chamam as do `sql/100` desde o par 1;
  - **o que fica, porque é do painel de hoje:** o endereço `/webhook/autoedicao` do workflow 24, a coluna
    `cadastro.token_autoedicao` (a chave interna; o nome é assunto da #265), a `rx_cadastro_sem_token`, a
    `rx_painel_aberto`, as `rx_painel_codigo_*` e o `painel_registro`;
  - **a guarda:** o `verificar.mjs` acusa se um workflow, um SQL novo ou um documento de hoje voltar a citar a página
    ou a chamar uma assinatura com o token; o `verificar_site.mjs` acusa se o arquivo voltar.
- **Por quê:** depois do par 1 nada mais usava essas sobras; cada uma era um caminho a mais para manter e para explicar.
  Pedido do Jean (#268).
- **Descartado:** manter a página de passagem por mais um tempo (os e-mails já levam ao `/painel/` desde o `sql/065`);
  uma página nova só para avisar do endereço antigo (a "não encontrada" já leva à entrada).
- **Situação:** vigente. **Conclui a DEC-212** (e, com ela, a DEC-159 e a DEC-156 no que tocava ao painel antigo).
- **Código antigo:** J-23 (#167); #139.
- **Origem:** #268 (plano do par 2, aprovado pelo Jean em 12/11/2026).
- **Mapa:** [painel](mapa/painel.md), [painel-novo](mapa/painel-novo.md), [site](mapa/site.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

---

### DEC-214
**As demonstrações por link saem do sistema inteiro**
- **Data:** 13/11/2026.
- **Decisão (`sql/102`; `rxsync`; #266):**
  - **o site:** sai a pasta `demo/clinica/` (a entrada, o app, a central de exemplo, o escopo e o manual), com os testes
    dela (`demo_clinica_telas.mjs` e `demo_tema.mjs`), as conferências no `verificar_site.mjs` e o ícone antigo
    `favicon-rxsync.png.PNG`, que só o app dela usava. Um link antigo cai na página "não encontrada";
  - **a Central:** sai a seção Demonstrações (menu, trilho do iPad em pé, ficha e "Novo link"), o botão "Criar
    demonstração" do lead da prospecção, os 3 tipos de aviso, os nomes do registro e o grupo "Demonstrações" dos Ajustes
    da Central;
  - **o banco (`sql/102`):** as funções da Central são copiadas sem as ações `dem_*`, a chave `demo_links` e a leitura
    `dem_lista` do assistente; a `rx_central_limpar` sem a `rx_demonstracao_limpar`; saem as 10 funções próprias e as 5
    tabelas, as 4 chaves, as linhas `43_codigo`, os avisos, as ações `dem_*` do registro e as propostas `dem_*` do
    assistente. **Nada foi guardado** (decisão do Jean, 13/11/2026);
  - **o n8n:** sai o workflow 43 (o arquivo e, depois do "Publicar", o workflow no n8n); o 02 perde os 3 tipos de aviso; o
    04 perde as 9 ações no Porteiro; o 06 recebe os lugares sem "Demonstrações" (`ia_listas.mjs --gravar`);
  - **a Política de Privacidade v23:** sai a demonstração por link (seções 3, 3.2, 8 e 9);
  - **a ordem do Merge:** o site primeiro e o sistema depois, ao contrário da DEC-003. Numa remoção, o site deixa de
    chamar o `/demonstracao` e as ações `dem_*` antes de o banco apagar o que elas usam;
  - **o que fica, porque é outra função:** o formulário "Pedir demonstração" (workflow 41, `pedidos_demonstracao`, o
    motivo "pediu demonstração" que tira o contato da prospecção) e a demonstração do antigo cliente Enterprise (a demonstração por link do antigo cliente Enterprise,
    workflow 42, `demo_*`; #267).
- **Por quê:** pedido do Jean (#266): a função não é mais usada; cada peça no ar era superfície a mais (um webhook
  público, 5 tabelas com uso registrado) e texto a mais na Política.
- **Descartado:** desligar só a chave `demo_links` e deixar o resto (peça desligada é peça a manter); 4 pares de PRs
  (o plano de 11/11): num par só, o banco e os workflows saem na mesma publicação.
- **Situação:** vigente. **Substitui a DEC-125, a DEC-126 e a DEC-127.**
- **Código antigo:** —
- **Origem:** #266 (plano definitivo de 13/11/2026, aprovado pelo Jean).
- **Mapa:** [site](mapa/site.md), [central](mapa/central.md), [central-design](mapa/central-design.md), [marketing](mapa/marketing.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md), [pacotes](mapa/pacotes.md), [camadas](mapa/camadas.md), [painel-novo](mapa/painel-novo.md)

### DEC-215
**Reativar a clínica do plano anual à vista até o vencimento sugerido; a seção de retomada nos relatórios do pente fino**
- **Data:** 18/11/2026.
- **Decisão:**
  - **reativar (`sql/103`; Central, "Reativar"):** no plano anual à vista (a assinatura do Asaas é anual), o próximo
    vencimento pode ir até o sugerido, que é o vencimento que a clínica tinha mais os dias congelados (DEC-206), até 12
    meses. Nos outros planos (mensal e anual em 12 vezes), continua até 90 dias. O campo da data na Central usa o mesmo
    limite;
  - **a seção de retomada (exceção à DEC-118):** os relatórios do pente fino (`docs/auditorias/*-pente-fino-camada-*`)
    podem ganhar, no fim, uma seção "Retomada de AAAA-MM-DD" que diz o que mudou nas peças desde a base e aponta para o
    relatório da retomada. O que estava escrito não muda nem é apagado. As outras auditorias continuam como vieram.
- **Por quê:** a D-R1 da retomada do pente fino (18/11/2026): com o limite de 90 dias, o sugerido do anual à vista era
  recusado, e a única data possível cobrava o ano inteiro de novo antes do fim do ano já pago, contra a DEC-206 ("o fim
  do ano contratado anda junto"). A seção de retomada mantém cada relatório certo para as próximas camadas sem perder o
  registro de 03/11.
- **Descartado:** manter os 90 dias e acertar a diferença à mão (opção B da D-R1); reescrever os relatórios antigos.
- **Situação:** vigente. Completa a DEC-206 e abre uma exceção na DEC-118.
- **Código antigo:** —
- **Origem:** retomada do pente fino (#274, D-R1, opção A escolhida pelo Jean no PR).
- **Mapa:** [central](mapa/central.md), [financeiro](mapa/financeiro.md), [banco](mapa/banco.md)

### DEC-216
**Termos e Política: o Resend com a agenda e os pacientes, e o "Sugerir melhorias" fora da Política, acertados na próxima versão de cada um**
- **Data:** 18/11/2026.
- **Decisão:**
  - **o Resend nos Termos (D-01 da camada 6):** na próxima versão dos Termos, o Anexo II, item 9, passa a dizer que o
    Resend envia, a pedido do Cliente (no fim do contrato ou com a conta congelada), os arquivos com o histórico das
    conversas, a agenda e os pacientes, como o sistema faz desde a DEC-206 e a Política já diz desde a v22. O código não
    muda. Os Termos não ganham versão nova só por isso;
  - **a Política (D-02 da camada 6):** na próxima versão da Política, a seção 6 deixa de citar a análise das conversas
    encerradas da prospecção pela OpenAI "para sugerir melhorias" (o "Sugerir melhorias" saiu no `sql/095`, DEC-211), e
    a seção 7 deixa de citar "a mensageria interna" (já decidido na DEC-195 e ainda não aplicado: a v22 e a v23 saíram
    sem isso). A Política não ganha versão nova só por isso.
- **Por quê:** o pente fino da camada 6 achou os dois desencontros entre o texto jurídico e o sistema; nenhum muda o que
  a clínica ou o paciente recebe hoje (nos dois, o texto diz mais do que o sistema faz, ou menos do que a Política já
  diz), e o texto jurídico só muda com versão nova.
- **Descartado:** deixar os Termos como estão, porque "e-mails operacionais" já cobriria o envio (D-01, B); deixar a
  Política como está (D-02, B); uma versão nova só por isso.
- **Situação:** vigente; aplicada pela DEC-219 (Termos v9 e Política v24).
- **Código antigo:** —
- **Origem:** [pente fino da camada 6](auditorias/2026-11-18-pente-fino-camada-6-servicos.md), D-01 e D-02; escolha do
  Jean (opção A nas duas).
- **Mapa:** [clientes](mapa/clientes.md), [marketing](mapa/marketing.md)

---

### DEC-217
**Os testes do painel no Safari, no GitHub, com o limite de 45 minutos**
- **Data:** 18/11/2026.
- **Decisão:** no "Conferir pull request" do `rxsync` (`.github/workflows/conferir.yml`), o trabalho "Testes do painel
  no Safari" passa a ter o limite de 45 minutos, igual ao dos testes de tela no Chrome (antes, 30).
- **Por quê:** numa rodada do rxsync#136, a instalação do Safari de teste levou 25 minutos e o trabalho foi cancelado
  aos 30, sem rodar os testes (numa rodada normal, a instalação leva menos de 1 minuto e os testes cerca de 17). Com 45,
  a demora do GitHub não faz perder a rodada, e um teste que falha continua deixando o PR vermelho.
- **Descartado:** manter os 30 e rodar de novo quando acontecer (D-01, B).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** [pente fino da camada 5](auditorias/2026-11-18-pente-fino-camada-5-github.md), D-01; escolha do Jean
  (opção A).
- **Mapa:** —

---

### DEC-218
**Política e Termos: a seção 3.1 da Política sem o "Sugerir melhorias" e o Anexo I, 3.1, dos Termos sem a "isenção da Taxa de Implantação", acertados na próxima versão de cada um**
- **Data:** 18/11/2026.
- **Decisão:**
  - **a Política (D-01 da camada 7):** na próxima versão da Política, sai o último parágrafo da seção 3.1 ("Para melhorar
    as mensagens da prospecção, a RXSync pode pedir a um modelo de inteligência artificial…"), que descreve o "Sugerir
    melhorias", junto com a linha da seção 6 já decidida na DEC-216 (o "Sugerir melhorias" saiu no `sql/095`, DEC-211,
    sem nunca ter sido ligado). O código não muda. A Política não ganha versão nova só por isso;
  - **os Termos (D-02 da camada 7):** na próxima versão dos Termos, o Anexo I, item 3.1, deixa de dizer "e sem a perda
    da isenção da Taxa de Implantação na modalidade Anual", que sobrou da v7: desde a v8, a Implantação Completa é
    opcional nas duas modalidades e a Cláusula 4.4 diz que não há isenção a recompor. O código não muda (nenhum código
    cobra ou isenta taxa no anual). Os Termos não ganham versão nova só por isso.
- **Por quê:** o pente fino da camada 7 achou os dois trechos que não descrevem mais o sistema; nenhum muda o que a
  clínica, o paciente ou o contato da prospecção recebe hoje, e o texto jurídico só muda com versão nova.
- **Descartado:** deixar a seção 3.1 como está (D-01, B); deixar o Anexo I, 3.1, como está (D-02, B); uma versão nova
  só por isso.
- **Situação:** vigente; aplicada pela DEC-219 (Termos v9 e Política v24).
- **Código antigo:** —
- **Origem:** [pente fino da camada 7](auditorias/2026-11-18-pente-fino-camada-7-documentos.md), D-01 e D-02; escolha do
  Jean (opção A nas duas).
- **Mapa:** [marketing](mapa/marketing.md), [planos](mapa/planos.md)

### DEC-219
**Os Termos v9 e a Política v24, a chave `termos_v9` e as versões novas aceitas no painel enquanto a chave não é ligada**
- **Data:** 19/11/2026.
- **Decisão:**
  - **Termos v9** (`termos/2026-11-v9.html` no `rxsync`), com o texto das decisões que esperavam a próxima versão:
    - a cláusula 4.11, "Escopo": durante o Teste, os recursos do Plano Gestão Inteligente, qualquer que seja o plano
      escolhido, exceto os exclusivos do Enterprise, e o aviso por e-mail do que o plano escolhido não inclui (o texto do
      J-50, item 1, da #167; a regra da DEC-166, que o site já dizia; fecha a #257);
    - a cláusula 10.5 e o Anexo I dizem o horário de cada mensagem no lugar de "horário comercial": lembretes e pesquisa
      de satisfação das 8h às 20h, retomada das 9h às 20h, aviso de vaga da lista de espera das 8h às 19h e
      relacionamento em dias úteis, das 9h às 18h, no fuso do Cliente, como o código faz (workflows 10, 11 e 14; DEC-195);
    - o Anexo I, item 3.1, sem "a perda da isenção da Taxa de Implantação na modalidade Anual" (DEC-218);
    - o Anexo II, item 9: o Resend envia, a pedido, também a agenda e os pacientes, no fim do contrato ou com o contrato
      congelado (DEC-216);
    - "Painel de Configuração" continua o nome nos Termos e na Política (decisão 2 do pente fino do rebranding de
      26/10/2026, respondida no #283).
  - **Política v24** (`privacidade.html`): saem o último parágrafo da seção 3.1 e a análise das conversas da prospecção
    na seção 6 (DEC-216 e DEC-218); sai "a mensageria interna" da seção 7 (DEC-195); a linha "Cadastro, contratação,
    aceite e cobrança" da seção 8 passa a dizer os 5 anos contados do fim do contrato ou do encerramento do teste e o que
    fica depois deles (o texto do J-50, item 2; a regra da DEC-168).
  - **Para quem já é cliente**, como a v7 e a v8: a v9 vale nas contratações novas desde a publicação; para quem já é
    cliente, 30 dias depois de o Jean ligar a chave `termos_v9` na Central (nível 3, "Termos v9"), no dia em que mandar o
    e-mail de aviso às clínicas (o texto vai no PR). O e-mail serve também de aviso da Política v24; o e-mail da Política
    v18 (J-35) deixa de existir.
  - **Conserto, com prova** (`sql/105`, teste `scripts/cenarios/04_termos_v9_teste.sql`): enquanto a chave de uma
    versão nova não é ligada, a clínica que contratou nessa versão (a v8 desde 01/11/2026 e a v9 desde hoje) não
    conseguia criar a senha do painel (a versão que a página manda não estava entre as aceitas) e, passada a data de
    vigência da versão de quem já é cliente, ganhava o aceite tácito de uma versão mais velha que a que aceitou. Agora a
    `rx_termos_vigente` diz também as versões mais novas que já valem nos contratos (`novas`), elas entram nas aceitas, e
    a `rx_painel_termos` não deixa pendente quem aceitou uma delas.
  - A chave `termos_v9` liga pela `rx_central_termos_v9` (o workflow 04 manda para ela o "ligar_chave" da `termos_v9`).
- **Por quê:** decisão do Jean no #283 (D-01 = A, 19/11/2026): fazer agora a versão nova, em vez de esperar outro motivo,
  porque o site e os Termos se contradiziam (#257) e três decisões e o J-50 esperavam por ela.
- **Descartado:** esperar outro motivo para a versão nova (D-01, B); trocar "Painel de Configuração" por "painel da
  clínica"; mandar à parte o e-mail da Política v18.
- **Situação:** vigente. Aplica a DEC-195, a DEC-216 e a DEC-218 (que deixam de esperar a "próxima versão").
- **Código antigo:** —
- **Origem:** #283 (plano de zerar, `docs/planos/2026-11-18-zerar.md`, B-01); #257; #167 (J-50).
- **Mapa:** [site](mapa/site.md), [painel](mapa/painel.md), [central](mapa/central.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-220
**"Números que ela não responde" com até 3000 letras (antes, 300)**
- **Data:** 19/11/2026.
- **Decisão:** o limite do campo `numeros_sem_ia` (Assistente › Limites, "Números que ela não responde") passa de 300 para
  3000 letras em todos os lugares que o conferem:
  - o painel (`rxsync`, `painel/fonte/04_campos_dados.js`, o `maxlength` e a contagem);
  - os workflows 22 ("Montar linha") e 24 ("Validar e montar");
  - a Central (`rx_central_limite_campo`, copiada do `sql/029` no `sql/106`);
  - o workflow 13 (o "Validar ação" do assistente de gestão), pela lista dos campos (`painel_alcance.mjs --gravar` no
    `rxsync`, copiada para cá, e `ia_listas.mjs --gravar`).

  Com 3000 letras cabem uns 200 números só com dígitos (o 24 e a Central guardam só os dígitos, separados por vírgula).
  O workflow 10 lê a lista longa sem mudança: os cenários `10_numeros_sem_ia_200_equipe` e `10_numeros_sem_ia_200_paciente`
  conferem que, com 200 números, o último é tratado como equipe e um paciente fora da lista é atendido.
- **Por quê:** pedido do Jean (19/11/2026): a primeira clínica de verdade não cabia os números dos médicos em 300 letras
  (uns 25 números).
- **Descartado:** limite sem teto (o campo vai inteiro para a conferência de cada mensagem no 10 e para a ficha da
  Central; 3000 é o mesmo teto do maior campo de texto do cadastro, `servicos`).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** pedido do Jean de 19/11/2026.
- **Mapa:** [painel](mapa/painel.md), [atendimento](mapa/atendimento.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

---

### DEC-221
**O projeto do antigo cliente Enterprise sai por inteiro (o plano Enterprise e a API ficam)**
- **Data:** 30/11/2026.
- **Decisão:** o projeto do antigo cliente Enterprise (a demonstração sob medida do antigo cliente Enterprise) sai por inteiro, pelo plano da
  #267, em 3 pares de PRs:
  - **par 1** (este): no `rxsync`, saem a pasta da demonstração por link do antigo cliente Enterprise e o teste `scripts/demo_registro.mjs`, as exceções
    dela no `verificar_site.mjs` e, como a pasta `demo/` fica vazia (a parte A saiu na DEC-214), o `Disallow: /demo/` do
    `robots.txt`; entra a Política v25, sem a demonstração sob medida (seções 3, 8 e 9), **sem novo aceite** (só deixa de
    existir um tratamento). Aqui, o mapa, a LGPD e os documentos;
  - **par 2**: sai o workflow 42 (e os 2 cenários `42_*`); os textos do 03;
  - **par 3**: um SQL novo recria a `rx_limpeza_prazos` sem a `demo_limpar` e apaga as 8 funções e as 5 tabelas `demo_*`.

  **Nada é guardado:** os dados das tabelas `demo_*` (escopos salvos, respostas do questionário e registro de uso) são
  apagados sem exportar, e o repositório do antigo cliente Enterprise é **apagado direto**, sem arquivar (decisões do
  Jean de 30/11/2026, que mudam as de 13/11/2026 na #267). A numeração dos itens passa a morar só no
  `docs/projeto-1-gestao-inteligente.md` (o próximo número livre é o 212).

  **Ficam** (são do plano, não do projeto): o plano Enterprise, a API para extensões (workflows 26 a 28, `api_chaves`,
  `rx_plano_enterprise`, Central › API (Enterprise)) e os itens 210 e 211 do Projeto 1.
- **Por quê:** decisão do Jean de 30/11/2026 (o antigo cliente Enterprise não fechou); peça sem uso no ar é superfície a mais (3
  webhooks públicos e 5 tabelas no banco de produção).
- **Descartado:** arquivar o repositório (decisão de 13/11/2026 na #267) e arquivar por 30 dias antes de apagar (o
  padrão de desativação do `saas-standards`): o Jean preferiu apagar direto; guardar os escopos e as respostas do
  questionário.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 30/11/2026; #267.
- **Mapa:** [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md)

### DEC-222
**O repositório adota o `saas-standards`; o Merge passa a ser do orquestrador**
- **Data:** 30/11/2026.
- **Decisão:**
  - o `rxsync-sistema` e o `rxsync` seguem os padrões do repositório `saas-standards`: o bloco v6 fica no topo do
    `CLAUDE.md` de cada um (no `rxsync`, a variante para repositório público, sem detalhes da infraestrutura), e o
    `.gitignore` segue o modelo de lá. Em conflito, o bloco vence o conteúdo local; ADR vence DEC;
  - **quem dá o Merge é o orquestrador** (a sessão do `saas-standards`), na ordem certa, depois de conferir o PR, com o
    revisor independente sem bloqueio e a **CI verde**. CI vermelha é corrigida no próprio PR, nunca na `main`;
  - **exceção:** PR que apaga dado em produção (`DROP`, exclusão de dados, `sql/` destrutivo) só entra com o ok do Jean e
    com o snapshot da Hostinger do dia;
  - continua igual: tudo por PR em português, nunca push na `main` (fora o `backup-agora` e os `[backup]`), o
    `verificar.mjs` e a bateria de testes antes de abrir o PR.
- **Por quê:** decisão do Jean de 30/11/2026 (ADR 0008 e `standards/workflow.md` do `saas-standards`): o mínimo de
  tarefas para ele; o Merge delegado e conferido faz o papel da trava humana, que fica só para o dado apagado.
- **Descartado:** continuar com o Merge só do Jean (DEC-001 e DEC-004, na parte do Merge).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** ADR 0008 e `standards/workflow.md` do `saas-standards`; Fase 2 (padronização).
- **Mapa:** —

### DEC-223
**Pix fora do Asaas sem atraso nem suspensão (vencimento todo dia 15) e o WhatsApp que cai avisado à clínica na hora**
- **Data:** 01/12/2026.
- **Decisão:**
  - **o caso:** a primeira clínica de verdade, o Consultório CLI-904 (Essencial mensal, paga por
    Pix fora do Asaas desde a DEC-188), foi ao ar em 28/11/2026, 09:06. Uma hora depois o WhatsApp dela ficou em
    "connecting" e não voltou; a vigia do 23 avisou só o Jean, e os pacientes ficaram 3 dias sem resposta. Em 29/11 o 31
    tratou como atraso de verdade a mensalidade de 18/11 do sandbox e mandou à clínica "Pagamento em atraso", com a
    suspensão em 04/12, e o painel dela passou a mostrar "Pagamento em atraso" e "Pagar agora" com o link do sandbox;
  - **Pix fora do Asaas (decisão do Jean, 01/12/2026):** coluna nova `cadastro.pagamento_fora_asaas` (SIM; `sql/108`), para
    qualquer clínica. Com ela:
    - o 31 nunca manda o e-mail de atraso, o aviso de suspensão nem a suspensão, e nunca suspende sozinho; a mensalidade
      vencida só gera o alerta para o Jean na Central (Financeiro, no 5º dia), e um aviso de atraso que já existia é limpo;
    - o painel (Conta › Assinatura e WhatsApp › Plano e pagamento) mostra "Pagamento por Pix combinado com a RXSync", sem
      as cobranças do Asaas, sem "Pagar agora" e sem "Pagamento em atraso" (o 24 manda a situação `pix_combinado`);
    - os avisos do próprio Asaas também ficam desligados: o 30 trata a marca nova como a `asaas_sem_avisos` da DEC-188
      (`notificationDisabled` no cliente do Asaas e sem o e-mail do link). A `asaas_sem_avisos` não foi usada no lugar da
      marca nova porque pode valer para quem paga pelo Asaas, e tirar a suspensão de quem deve de verdade seria um erro;
    - o alerta de atraso ao Jean (o 30 e o 31) diz que a clínica paga por Pix e não é suspensa;
    - a CLI-904 fica marcada no `sql/108`, que também limpa o aviso de atraso de 29/11 (sem suspensão em 04/12). O Jean
      já marcou o mês como "Recebi em dinheiro" e mudou o vencimento para **todo dia 15** pela Central;
  - **WhatsApp que cai depois do go-live:** quando a vigia do 23 confirma a queda (2 checagens seguidas fora do ar, como
    antes), além do alerta ao Jean, e só com um estado real do WhatsApp (`close` ou `connecting`; nunca quando a Evolution
    não responde nem quando metade ou mais das clínicas vigiadas, com pelo menos 3, caem juntas, que é queda do nosso lado
    e só o Jean resolve; a vigia guarda essa marca como `clinica`, separada da `avisado` do Jean):
    - o painel mostra, no alto de todas as telas, a faixa "WhatsApp desconectado: a assistente não está respondendo."
      com o botão "Reconectar", que leva a Conta › Assinatura e WhatsApp › WhatsApp da clínica (o 24 manda
      `conta.whatsapp_desconectado`, lido da marca `clinica` em `estado_workflows`); quando a conexão volta, a faixa some.
      Para a equipe, a faixa pede para avisar o dono (só o dono reconecta);
    - a clínica recebe o e-mail "WhatsApp desconectado — (clínica)", na moldura da P12, com o mesmo caminho. Quando a
      conexão volta, só o Jean é avisado, como antes;
  - **a causa da queda de 28/11:** nenhum passo dos nossos workflows mexe sozinho na sessão de uma clínica no ar. A vigia
    do 23, o go-live e o 05 só leem o estado; o "Ignorar grupos" (04h) não roda às 10h; os logouts e o apagar instância
    do 31 e do 25 só rodam na suspensão, no cancelamento e no fim do teste. O único passo que pede um código novo à
    Evolution (`/instance/connect`, no 23) só roda quando alguém pede o código (a página de conexão ou o "Reconectar ou
    trocar o número"). O n8n não guarda as execuções que dão certo, então não há como provar o que houve às 10h; a causa
    provável é do lado do WhatsApp ou da Evolution (a sessão do aparelho caiu e a Evolution ficou tentando reconectar).
    Nada da configuração geral da Evolution mudou (VPS compartilhada).
- **Por quê:** pedido do Jean (01/12/2026), depois do que aconteceu com a primeira clínica de verdade.
- **Descartado:** usar a `asaas_sem_avisos` para o Pix; mexer na configuração global da Evolution ou reiniciá-la; avisar a
  clínica também quando a conexão volta (a faixa sumir basta).
- **Situação:** vigente; as "2 checagens seguidas" da vigia, substituídas pela DEC-257. Muda em parte a DEC-188 (o vencimento passa a todo dia 15; o atraso depois do go-live não gera o
  aviso de suspensão nem a suspensão para quem paga por Pix combinado).
- **Código antigo:** —
- **Origem:** pedido do Jean de 01/12/2026; a clínica CLI-904.
- **Mapa:** [financeiro](mapa/financeiro.md), [clientes](mapa/clientes.md), [painel novo](mapa/painel-novo.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

---

## Modelo para decisão nova

```markdown
### DEC-NNN
**Título curto**
- **Data:** dd/mm/aaaa.
- **Decisão:** o que foi decidido, em uma ou mais linhas.
- **Por quê:** o motivo (ou "não registrado").
- **Descartado:** o que foi considerado e não escolhido (ou "não registrado").
- **Situação:** vigente | substituída por DEC-NNN | cancelada | em conflito, decidir.
- **Código antigo:** — (ou o código usado antes).
- **Origem:** Issue, PR ou documento.
- **Mapa:** [página](mapa/pagina.md) (ou —).
```

### DEC-224
**A prospecção sai do RXSync sem sobrar nada**
- **Data:** 01/12/2026.
- **Decisão** (decisão do Jean de 01/12/2026, #295): o sistema de prospecção (o módulo Marketing, que procurava clínicas e
  mandava mensagem a quem não é cliente) sai inteiro, como saiu o projeto do antigo cliente Enterprise (DEC-221). A prospecção de
  clientes passa a ser da Maria Luísa (`marialuisa-sistema`), que nasce do zero e não copia nada daqui.
  - **workflows:** saem o 50 (busca de leads), o 51 (disparo), o 52 (respostas e IA, com os webhooks
    `/prospeccao-whatsapp` e `/prospeccao-clique`), o 53 (rotinas e medição) e o 54 (números de WhatsApp). Saem também
    os trechos da prospecção no 02 (os tipos de aviso dela na categoria vendas, que fica para os outros avisos), no 04
    (as ações `prosp_*` e os 8 nós que chamavam o 52 e o 54), no 06 (os lugares e as ações), no 20 (a origem do clique e
    a da campanha) e no 22 (um comentário). Ficam 27 workflows;
  - **a publicação arquiva o que saiu:** a Action "Publicar no banco e no n8n" ganhou o passo "Arquivar no n8n os
    workflows que saíram do repositório" (`scripts/despublicar_n8n.mjs`): o workflow cujo arquivo saiu da pasta `n8n/`
    é desligado e arquivado no n8n, só com o mesmo id e o mesmo nome do arquivo, nunca um 00 nem um que ainda é chamado
    por outro. Antes, apagar o arquivo não mudava o n8n (o 42 foi apagado à mão);
  - **banco, em dois arquivos** (o `sql/112` é o último do trabalho: o 110, sem Telegram, DEC-225, e o 111, o Pix
    combinado pela Central, entram antes, e o que apaga dado fica por último, com o ok do Jean): o `sql/109` recria 15 funções da Central sem nada da prospecção (telas, ações,
    níveis, regras, o assistente, a limpeza, o sinal de vida do 52 e do 53, o custo de IA da prospecção e as origens no
    funil completo), tira a `rx_central_origem_grupo` e deixa as 8 chaves da prospecção desligadas e só por SQL, sem
    apagar dado; o `sql/112` (PR à parte, que apaga dado em produção) apaga as 27 tabelas `prosp_*`, as funções
    `rx_prosp_*` e `rx_central_prosp*`, os 3 gatilhos, as colunas `cadastro.origem_clique` e `cadastro.origem_campanha`
    (decisão do Jean: saem também) e as 8 linhas da `central_config`, sem CASCADE e com conferência no fim. Os dados não
    são exportados (como na DEC-221). Os contatos saem também das cópias da Hostinger quando elas vencem: o snapshot
    do dia vence em 20 dias e as cópias semanais se renovam em 2 semanas (o PR do `sql/112` traz a data);
  - **o preço do token da OpenAI** (o cartão "Custo de IA" de Métricas, DEC-211) fica: sai da tabela de custos da
    prospecção para 2 chaves da `central_config` só por SQL (`preco_mil_tokens_entrada` e `preco_mil_tokens_saida`, com
    o valor de hoje copiado), mudadas pela ação nova `custo_ia_preco_salvar` (nível 1, só com a tela Métricas ligada,
    fora do assistente). O cartão passa a se chamar "Custo de IA (assistente da Central)";
  - **site (`rxsync`):** sai a página Marketing › Prospecção da Central e o item do menu, o rastreio de campanha do
    `contratar.html` e os testes de tela dela; a lista dos caminhos é gravada de novo; a Política de Privacidade vai à
    v26, sem a prospecção;
  - **verificadores e testes:** saem as regras da prospecção do `verificar.mjs` (DEC-071, DEC-075, DEC-083, DEC-084,
    DEC-096 e DEC-211), e entram 3 travas: nenhum workflow fala com a prospecção, o Porteiro do 04 não aceita ação
    `prosp_` e nenhum SQL do 109 em diante cria ou cita a prospecção. Saem os cenários dela (e os do 20 com as origens);
  - **o que fica:** o atendimento e as mensagens das clínicas aos pacientes delas (10, 11, 13 e 14), o envio da API
    Enterprise (28), os avisos internos e a categoria vendas dos avisos. As credenciais da OpenAI e da Evolution ficam
    (outros workflows usam); a da SerpAPI só a prospecção usava;
  - **depende do Jean:** apagar as instâncias `prospec-` pelo painel da Evolution e a credencial da SerpAPI no n8n,
    depois do Merge, com o passo a passo dos PRs; o ok e o snapshot do dia antes do PR do `sql/112`.
- **Por quê:** decisão do Jean (01/12/2026). A Política descrevia um tratamento que deixa de existir; contatos de
  terceiros guardados sem finalidade precisam sair (LGPD); código e dado sem uso só trazem manutenção e risco.
- **Descartado:** guardar os dados `prosp_*` ou o código num lugar à parte; deixar a área 50–59 com workflows
  desligados.
- **Situação:** vigente. Substitui da DEC-069 à DEC-088 (menos a DEC-085, que vale para toda a Central, e a parte do
  sub-workflow publicado da DEC-080), a DEC-096, a DEC-098, a DEC-110, a DEC-124, a DEC-132, a DEC-133, a DEC-163, a DEC-189 e a DEC-211 (menos o
  preço da OpenAI em Métricas); e em parte a DEC-146 (o custo de IA, só da Central) e a DEC-147 (os públicos).
- **Concluída:** com o `sql/112` (o último PR do trabalho). O teste de balanceamento da prospecção
  (`docs/lgpd/prospeccao-balanceamento.md`) saiu dos documentos vivos e continua no histórico do git, como registro da
  prestação de contas do tratamento que existiu.
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026; #295.
- **Mapa:** [central](mapa/central.md), [banco](mapa/banco.md), [sistema](mapa/sistema.md), [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-225
**Sem Telegram em nenhum lugar: a chave do aviso interno passa a se chamar `aviso_equipe`**
- **Data:** 01/12/2026.
- **Decisão** (decisão do Jean de 01/12/2026, ADR 0011 do `saas-standards`, item 5: "sem Telegram em nenhum lugar"): o
  Telegram não é usado desde o PR 8 da #225 (DEC-179 a DEC-184): todo aviso interno vai pelo `/notificar` (workflow 02)
  para a Central › Avisos. Saem as sobras, só nomes e textos, sem mudar o que o sistema faz:
  - **banco (`sql/110`):** 22 funções são recriadas (cópia da versão valendo) com a chave do texto do aviso interno
    renomeada de `telegram` para `aviso_equipe`; a sessão aberta pela senha + o código passa a ter o rótulo `email` em
    `central_sessoes.como` (o código vai por e-mail desde a DEC-186; as sessões e o registro de antes ficam como estão);
    os comentários das funções, 7 comentários de tabela e coluna e a descrição da chave `chatwoot_contatos_antigos`
    falam do aviso interno. Uma conferência no fim para o arquivo se sobrar função (fora das da prospecção, que saem no
    `sql/112`, DEC-224), comentário ou chave da Central com o nome antigo;
  - **workflows (00, 01, 02, 03, 04, 10, 12, 20, 23, 24, 25, 27, 29, 30, 31, 40 e 41):** leem `aviso_equipe` do banco e
    usam o mesmo nome nos campos que montam; no 12, os tipos internos de aviso passam a `equipe` e `equipe_erro`; os
    Leia-me, notas e comentários falam do aviso interno (o Leia-me do 01, que ainda descrevia os bots, foi reescrito
    pelo caminho de hoje);
  - **verificador, simulador e testes:** o `verificar.mjs` troca a regra "nenhum nó de Telegram" por "nenhum nó de
    mensageiro" e perde a regra do HTML dos bots (não há mais nó desse tipo); o `simular_workflow.mjs` deixa de simular
    o nó do Telegram; os cenários conferem o nó "Notificar (aviso na Central)" no lugar da lista do Telegram, e 5 deles
    mudam de nome (sem "telegram" no nome);
  - **documentos vivos** (`README.md`, `docs/mapa/`, `docs/lgpd/`, `docs/inventario.md`): sem o nome; onde a história
    importa (as mensagens antigas que o Jean apaga à mão, a credencial que ele apaga no n8n), "o mensageiro antigo dos
    avisos" e a DEC que o cita. Os documentos históricos (este registro, `docs/auditorias/`, `docs/planos/`,
    `docs/pente-fino/`, `docs/front/plano.md`) e os `sql/` já aplicados não mudam.
- **Por quê:** decisão do Jean (ADR 0011, item 5). O nome antigo confundia quem lê o código e o banco ("o campo ainda se
  chama `telegram`"), e o `/notificar` é o único caminho dos avisos internos desde a DEC-184.
- **Descartado:** deixar o nome antigo no banco (precisaria de explicação em cada leitor); trocar a chave sem SQL novo
  (os aplicados nunca se editam).
- **Situação:** vigente. Completa a DEC-179 a DEC-184.
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026; ADR 0011 do `saas-standards`.
- **Mapa:** [central](mapa/central.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md)

### DEC-226
**O Pix combinado fora do Asaas marcado e desmarcado pela Central**
- **Data:** 01/12/2026.
- **Decisão** (pedido do Jean de 01/12/2026, a pendência pequena da #295):
  - na Central, ficha da clínica › Cobrança, cartão "Plano e preço": a linha "Pagamento" diz "Pix combinado fora do
    Asaas" ou "Pelo Asaas", e o botão "Marcar Pix combinado" (ou "Voltar a cobrar pelo Asaas") muda a marca
    `cadastro.pagamento_fora_asaas` da DEC-223, no lugar de um SQL a cada clínica;
  - **nível 3** (o nome da clínica e, com a última senha de mais de 12 horas, a senha de novo), para marcar e para
    desmarcar, com o motivo; para marcar, também como foi combinado com a clínica. Só com a chave `editar_cobranca`
    ligada; marcar só em clínica contratada (a de teste não paga mensalidade), nunca na interna nem na de dados apagados;
  - cada troca grava uma linha em `combinados_comerciais` (`pix_fora_asaas` ou `pix_fora_asaas_desfeito`), o registro da
    Central (`cobranca_pix_combinado`) e o aviso interno; fica fora do assistente da Central (só pela tela);
  - o que a marca faz não muda (DEC-223). Ao desmarcar, a clínica volta ao atraso e à suspensão de sempre no 31; os avisos
    do próprio Asaas para ela seguem como estavam no cliente do Asaas (o 30 só os desliga ao criar o cliente);
  - `sql/111`: a função nova `rx_central_pix_combinado`, a `rx_central` (manda a ação a ela), a `rx_central_niveis`, a
    `rx_central_ia_acoes` e a `rx_central_tela_cliente` (devolve `pagamento_fora_asaas`); o Porteiro do 04 aceita a ação.
- **Por quê:** a marca só mudava por SQL num PR (`sql/108`, a CLI-904); a próxima clínica que pagar por Pix precisaria de
  outro PR.
- **Descartado:** nível 2 (é dinheiro: desmarcar por engano suspende quem paga em dia, marcar por engano deixa de cobrar);
  marcar também a clínica em teste.
- **Situação:** vigente. Completa a DEC-223.
- **Código antigo:** —
- **Origem:** pedido do Jean de 01/12/2026 (#295, "pendência pequena para o fim").
- **Mapa:** [central](mapa/central.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-227
**A clínica CLI-904 fica: 30 dias sem cobrança e não cancela mais**
- **Data:** 01/12/2026.
- **Decisão** (o Jean, 01/12/2026; registrada no `BACKLOG.md` do `saas-standards`):
  - a clínica CLI-904 (a primeira clínica de verdade, Essencial mensal, Pix combinado fora do
    Asaas, DEC-223) aceitou em 01/12/2026 a proposta para ficar, depois dos 3 dias com o WhatsApp fora do ar (DEC-223):
    **30 dias sem cobrança** e ela **não cancela mais**. O plano não muda;
  - a mensalidade de **15/12/2026 não é cobrada**; a próxima é em **15/01/2027**, e o vencimento continua todo dia 15;
  - `sql/113`, pelos mesmos caminhos da Central: o cancelamento agendado (`cancelar_em`), se houver, é desfeito e fica no
    registro da Central; uma linha nos combinados comerciais (tipo `retencao`); no Asaas, pela fila, as cobranças em
    aberto **da assinatura dela** de 02/12/2026 a 14/01/2027 são canceladas (uma vencida de antes fica: é o alerta de
    atraso do Jean, DEC-223) e a próxima cobrança da assinatura passa a 15/01/2027, a não ser que a assinatura já esteja
    nessa data ou depois (aí a data não volta, para não cobrar em dobro, e o aviso pede para conferir), com uma foto nova;
    um aviso em Financeiro, que pede para conferir na próxima foto do Asaas que não ficou cobrança em aberto antes de
    15/01/2027. A clínica não recebe e-mail por este arquivo (o combinado foi feito com ela pelo Jean);
  - feito por SQL e não pela Central porque a Central não tem um lugar para registrar um combinado sem uma ação de
    cobrança, e o desfazer do cancelamento, a cobrança cancelada e a data nova seriam três confirmações de nível 3.
- **Por quê:** decisão do Jean (01/12/2026).
- **Descartado:** contar os 30 dias do aceite (vencimento em 31/12/2026); mudar o dia do vencimento.
- **Situação:** vigente. Completa a DEC-223.
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026 (`BACKLOG.md` do `saas-standards`).
- **Mapa:** [financeiro](mapa/financeiro.md)

### DEC-228
**A prova do GitHub no workflow 00 pelo crypto do Node**
- **Data:** 01/12/2026.
- **Decisão** (o Jean, 01/12/2026; como o Toada fez no `toada-sistema#94`, DEC-108 de lá):
  - o "Conferir origem" do 00 confere a assinatura RS256 da prova do GitHub (OIDC) pelo **módulo `crypto` do Node**
    (`crypto.verify` com a chave pública do GitHub em JWK), além do `DEPLOY_TOKEN`. O Code node do n8n só libera o
    `require('crypto')` com a variável **`NODE_FUNCTION_ALLOW_BUILTIN=crypto`** no serviço do n8n;
  - **a variável vai no próprio Compose do n8n** (o `docker-compose.yml` do serviço, em `environment:`): no Toada, a
    aba Environment do Dokploy não chegava ao container num serviço Compose, e é a explicação provável de a variável
    posta em 17/10/2026 não ter funcionado (DEC-108). Se o serviço for uma Aplicação, vale a aba Environment. O passo a
    passo, e como saber que funcionou, estão no PR e em `docs/mapa/sistema.md`;
  - a variável vale para todos os workflows do n8n, mas só o "Conferir origem" do 00 usa o `crypto` (o `verificar.mjs`
    acusa qualquer outro `require`);
  - **reserva:** sem a variável, o 00 tenta o Web Crypto (`globalThis.crypto.subtle`); sem os dois, não trava a
    publicação: vale só o token, e o aviso interno sai uma vez por dia ("falta o crypto no n8n");
  - o `verificar.mjs` só aceita o `require('crypto')` no "Conferir origem" do 00 (nenhum outro nó usa `require`); o
    simulador libera o `crypto` como o n8n com a variável (`SIMULAR_SO_WEBCRYPTO=1` e `SIMULAR_SEM_CRYPTO=1` testam as
    reservas); o `testar_assinaturas.mjs` roda o nó nos três jeitos com assinaturas de verdade.
- **Por quê:** decisão do Jean; o Toada mostrou que a variável no Compose resolve. Sem ela, os SQL entram só com o token.
- **Descartado:** exigir a prova sem a reserva (um n8n sem a variável pararia todas as publicações).
- **Situação:** vigente. Substitui em parte a DEC-108 (o `require` no 00).
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026; `toada-sistema#94`.
- **Nota (11/12/2026):** o Toada foi encerrado (ADR 0020 do `saas-standards`); o `toada-sistema#94` deixa de abrir
  quando o Jean apagar o repositório, e o que ele ensinou (a variável no Compose) fica registrado acima.
- **Mapa:** [sistema](mapa/sistema.md)

### DEC-229
**O formulário da AVX sai do RXSync**
- **Data:** 01/12/2026.
- **Decisão** (o Jean, 01/12/2026; ADR 0011 do `saas-standards`, projetos independentes):
  - o formulário de contato do site da AVX já fala com o n8n da própria AVX (`avxautomacao#9` e
    `avxautomacao-sistema#15`, mergeados; o teste chegou ao e-mail de contato da AVX). Saem do RXSync, sem apagar dado:
    - do workflow 41: o webhook `/formulario-avx` e os 5 nós da cadeia dele ("Montar contato AVX", "Qual resposta?",
      "Notificar (contato AVX)", "Responder (contato AVX)" e "Recusar (contato AVX)"); o 41 fica com 22 nós;
    - do workflow 02: a categoria `avx` (um aviso com ela, agora, vai para Sistema, como qualquer categoria desconhecida);
    - os 5 cenários da AVX, e a regra do `verificar.mjs` se inverte: nenhum workflow recebe o formulário da AVX nem manda
      aviso na categoria `avx`;
  - **num PR à parte, que apaga dado em produção** (com o ok do Jean e o snapshot do dia), o `sql/114`: os avisos da AVX
    guardados na Central (`central_avisos`, categoria `avx`, com nome, e-mail e telefone de quem escreveu, e um contato
    dela que tenha caído em Sistema no intervalo da publicação), sem exportar; o assunto AVX das preferências de
    notificação (o aparelho que só recebia a AVX perde a inscrição, porque a lista vazia quer dizer "todos"), da
    `rx_central_extra` e da Central no site (`rxsync`);
  - a linha "Recurso compartilhado" do bloco do `saas-standards` (que ainda cita o formulário da AVX no workflow 41) muda
    no próprio `saas-standards` (ADR 0011, item 4); aqui o bloco não se edita à mão.
- **Por quê:** decisão do Jean: nada de ligação entre projetos (ADR 0011).
- **Descartado:** manter o 41 recebendo a AVX como reserva.
- **Registro do Merge do `sql/114`** (01/12/2026): o `sql/114` (#304) entrou na `main` às 18h12 de 01/12/2026,
  **junto com o #305** (o plano da Fase 4), e foi aplicado no banco pela publicação desse Merge, **antes do ok do Jean**
  que a DEC-222 pede para o PR que apaga dado em produção. A causa: a branch do #305 tinha sido montada em cima da do
  #304 (que estava em cima da do #303 e da do #302), mas o #305 foi aberto com a base na `main`; o Merge dele levou
  junto os commits do #304. A parte do site (`rxsync#147`) entrou às 18h17, pelo próprio PR. O que saiu é exatamente o
  que o #304 descrevia e que já ia sair, nada fora da AVX: os avisos da AVX na Central (`central_avisos`, categoria
  `avx`, e um "AVX · Novo contato pelo site" que tenha caído em Sistema), a inscrição de notificação do aparelho que só
  recebia a AVX e o assunto AVX das preferências e da `rx_central_extra`. Se houver um snapshot da Hostinger de
  01/12/2026 tirado antes das 18h12, ele guarda o estado de antes até expirar. **Regra a partir daqui** (o Jean,
  01/12/2026): nenhum PR é empilhado com a base na `main`; se um PR depende de outro, a base dele é a branch do outro,
  e o orquestrador dá o Merge na ordem.
- **Situação:** vigente. Substitui a DEC-128.
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026 (ADR 0011); o registro do Merge, pedido do Jean na sessão seguinte.
- **Mapa:** [site](mapa/site.md), [sistema](mapa/sistema.md)

### DEC-230
**E-mail recebido: o Jean lê no Resend; nada muda no caminho**
- **Data:** 01/12/2026.
- **Decisão** (o Jean, 01/12/2026, respostas às Q-EM-1 a Q-EM-4 de `docs/planos/2026-12-01-email-recebido.md`, #307):
  - **o Jean lê os e-mails recebidos direto no Resend**. O `contato@` e o `jean@` seguem recebendo
    no Resend, e o workflow 41 segue só com o aviso "Chegou e-mail de alguém @dominio" em Suporte (DEC-154, levada à
    Central pela DEC-184). O texto não vai à Central nem a outro e-mail;
  - **o canal da Política para os titulares** (`contato@rxsync.com.br`, assunto "Privacidade"; Política, seção 11) é lido
    pelo Jean no Resend (`docs/lgpd/rotinas.md`, seção 2);
  - **responder:** o Jean responde pelo próprio e-mail. O "Responder" na Central fica fora, por ora;
  - **sem chave nova no Resend:** nada passa a ler o texto dos e-mails recebidos além do que o 41 já faz para confirmar o
    remetente (a Q-EM-3 deixou de existir);
  - a clínica CLI-904: o Jean pergunta a ela para que endereço escreveu (Q-EM-4).
- **Por quê:** decisão do Jean (respostas às Q-EM-1 a Q-EM-4).
- **Descartado:** o e-mail inteiro na Central › Avisos; a cópia para o e-mail do Jean; os dois (Q-EM-1, opções A a C).
- **Situação:** vigente. Completa a DEC-184 na parte do e-mail recebido (nada muda no 41).
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026; #307.
- **Mapa:** [site](mapa/site.md)

### DEC-231
**Design: pesquisa, protótipo em HTML e código; a ferramenta de design de terceiros sai de tudo**
- **Data:** 01/12/2026.
- **Decisão** (o Jean, 01/12/2026; ADR 0004 do `saas-standards`, reescrito, e o bloco v9):
  - toda tela ou mudança visual segue fluxograma → pesquisa de design → protótipo em HTML (as idas e vindas, com
    capturas para o Jean aprovar no iPad) → código. O bloco v9 entra no topo dos dois `CLAUDE.md` (no `rxsync`, a
    variante pública);
  - a ferramenta de design de terceiros que o caminho antigo citava sai de tudo, sem deixar o nome em nenhum arquivo:
    a linha do bloco v8 nos dois `CLAUDE.md` e o ícone dela (o nome e o desenho) na cópia do Lucide do
    site (`assets/vendor/lucide-0.468.0.min.js`, sem uso em nenhuma página; o arquivo diz no topo que foi mexido).
- **Por quê:** decisão do Jean: uma fonte só (o código), sem ferramenta paga nem limite de terceiros (ADR 0004).
- **Descartado:** manter a ferramenta para os desenhos.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026; ADR 0004 do `saas-standards`.
- **Mapa:** —

### DEC-232
**O resumo da publicação diz por qual método o 00 conferiu a prova do GitHub**
- **Data:** 02/12/2026.
- **Decisão** (pedido do Jean, 01/12/2026, item 3 da sessão do #307):
  - o "Conferir origem" do workflow 00 devolve `prova`: `crypto` (o crypto do Node, DEC-228), `webcrypto` (a reserva) ou
    `so_token` (nenhum dos dois; vale só o `DEPLOY_TOKEN`). O "Responder ok" e o "Responder erro" mandam o campo na
    resposta (o pedido recusado não precisa: nada rodou);
  - os scripts da Action "Publicar no banco e no n8n" (`publicacao.mjs` e `aplicar_sql.mjs`, pelo `anotarProva` do
    `n8n_00.mjs`) escrevem uma linha por etapa no log e no resumo da Action: "Prova do GitHub: conferida pelo crypto do
    Node", "pelo Web Crypto" ou, como aviso, "NÃO conferida"; o 00 antigo, que não manda o campo, aparece como "o 00
    não disse o método";
  - o `verificar.mjs` exige o campo no 00; o `testar_assinaturas.mjs` e os cenários `00_origem_aceita`,
    `00_origem_aceita_so_webcrypto` e `00_sem_webcrypto` conferem os três valores.
- **Por quê:** na publicação de 01/12/2026 (a do `sql/114`), o resumo só dizia "aplicado": não dava para saber se a
  variável do crypto, posta pelo Jean no Compose do n8n, estava valendo (#307).
- **Descartado:** ler a execução do 00 pelo conector do n8n (o 00 não fica disponível para o MCP).
- **Situação:** vigente. Completa a DEC-228.
- **Código antigo:** —
- **Origem:** pedido do Jean de 01/12/2026; #307.
- **Mapa:** [sistema](mapa/sistema.md)

### DEC-233
**Fase 4: as respostas do Jean às questões do plano**
- **Data:** 01/12/2026.
- **Decisão** (o Jean, 01/12/2026, respostas às Q-F4-1 a Q-F4-16 de `docs/planos/2026-12-01-fase4.md`; o plano, na
  segunda versão, aplica cada uma):
  - **a clínica CLI-903** teve o contrato encerrado: não vem para o banco `rxsync` novo, em nada, e some quando o
    Postgres dedicado de hoje sair. A sessão confere se o fim de contrato dos Termos (o aviso, os 15 dias, as conversas)
    já aconteceu (seção 4.10 do plano); não aconteceu, e a DEC-234 decidiu que não acontece (Q-F4-1 e Q-F4-17);
  - **os bancos:** o Postgres dedicado de hoje (`rxsync-postgres-uuzzsh`) sai; **um Postgres dedicado novo, no projeto
    RXSync** do Dokploy, recebe os bancos do Chatwoot e da Evolution juntos, cada um com o seu usuário, sem porta
    pública (Q-F4-2; item 2 do ADR 0012);
  - **o painel do Dokploy** fica em `dokploy.duartecavalheiro.com` (Q-F4-3; a exceção está no item 6 do ADR 0011, no
    `saas-standards`);
  - **o n8n novo não fica no endereço de hoje:** nasce no endereço automático que o Dokploy der ao modelo "n8n with
    Postgres", e o endereço novo é trocado em tudo, sem manter o antigo nem redirecionar: os workflows, o site, o painel e
    a Central, o Asaas, o Resend, o Chatwoot, os segredos do GitHub, o conector do Claude e os documentos (Q-F4-4; a lista
    na seção 3.4 do plano, e a ordem dentro da janela na 6.3);
  - **o histórico de Métricas** (`indicadores_dia`) não vem (Q-F4-5); **nasce uma clínica de teste nova**, a que a montagem
    cria (Q-F4-6); **só o Jean** entra no Chatwoot (Q-F4-7); as sobras no Chatwoot e na Evolution, a sessão levanta (Q-F4-8;
    a lista completa sai pelo 07 antes do ensaio 1);
  - **a clínica CLI-904 não é avisada** das janelas (Q-F4-9); a clínica cuida do QR, se for pedido, e das mensagens paradas,
    pelo próprio WhatsApp; o Jean tem pronto um aviso curto de reserva, só para o caso do QR (Q-F4-11 e Q-F4-13);
  - **a `N8N_ENCRYPTION_KEY`** não está fora da VPS: o Jean a lê no Dokploy e a guarda no Bitwarden antes de tudo (Q-F4-10).
    A versão do n8n de hoje foi conferida: 2.40.5, a mesma dos outros três;
  - **as janelas:** o quanto antes, à noite, sem esperar domingo (Q-F4-12; o calendário na seção 10.2 do plano); os passos
    que só pedem um "Deploy" passaram a ser de dia, assim que prontos (DEC-242);
  - Q-F4-14, Q-F4-15 e Q-F4-16, como o plano propunha: o Jean religa a fila de avisos do Asaas, e o orquestrador avisa pelo
    e-mail do Jean a clínica com o Asaas dela ligado; o registro `n8n` do `rxsync.com.br`, se existir, sai com o `app` e o
    `api`; o teste de restauração do banco novo é do Jean, no terminal, com o comando pronto, num domingo depois da
    trilha 3.
- **Por quê:** decisão do Jean (ADR 0011 e 0012).
- **Descartado:** o Chatwoot e a Evolution cada um no seu Postgres, ou no Postgres do modelo, ou no dedicado de hoje
  (opções A a C da Q-F4-2); manter o endereço do n8n; o painel do Dokploy no endereço automático; trazer a CLI-903, a
  clínica de teste de hoje ou o histórico de Métricas; avisar a clínica CLI-904.
- **Situação:** vigente; os "7 dias" de olho e o "uma semana depois" do DNS, substituídos pela DEC-244 (03/12/2026: sem dias de olho, o fim no dia seguinte à trilha 3).
- **Código antigo:** —
- **Origem:** decisão do Jean de 01/12/2026; #305.
- **Mapa:** — (o mapa muda nos PRs que executam o plano)

### DEC-234
**A CLI-903 fica "Suspenso" e não vem para o banco novo, sem o fim de contrato pelo 31**
- **Data:** 02/12/2026.
- **Decisão** (o Jean, 02/12/2026, resposta à Q-F4-17 do plano da Fase 4):
  - a clínica CLI-903 **não passa pelo "Excluir a clínica"** da Central nem pelo fim de contrato do
    workflow 31 (o e-mail "Encerramento da assinatura", os 15 dias para baixar os dados, o envio das conversas e o
    "Cancelamento concluído");
  - ela fica **"Suspenso"**, como está, e **não vem** para o banco `rxsync` novo, em nenhuma tabela; as caixas dela no
    Chatwoot e a instância dela na Evolution entram na lista de sobras e saem antes da cópia do Chatwoot (seções 4.9 e
    4.10 do plano);
  - os dados dela somem quando o Postgres dedicado de hoje sair (o fim da Fase 4, seção 7.2 do plano).
- **Nota:** os Termos de Uso previam, no fim do contrato, o aviso do encerramento e os 15 dias para a clínica baixar os
  dados (DEC-114, DEC-131 e DEC-205). **O Jean, ciente disso, decidiu assim.**
- **Por quê:** decisão do Jean.
- **Descartado:** o fim de contrato pelo 31 antes da janela (atrasaria a Fase 4 em até 15 dias); trazer a CLI-903 só
  enquanto os 15 dias corressem (opções (a) e (b) da Q-F4-17).
- **Situação:** vigente. Completa a DEC-233 (Q-F4-1).
- **Código antigo:** —
- **Origem:** decisão do Jean de 02/12/2026; #310.
- **Mapa:** —

### DEC-235
**Fase 4, trilha 1: o Chatwoot e a Evolution nos endereços automáticos; Política v27**
- **Data:** 02/12/2026.
- **Decisão** (aplica a DEC-233 e o item 6 do ADR 0011; plano da Fase 4, seções 3.1, 3.2 e 6.2):
  - os workflows 03, 05, 10, 11, 12, 13, 14, 23, 24, 25, 28 e 31, os cenários, os documentos vivos e o site (o chat do
    site, a página de teste do chat e as regras de segurança) passam a chamar o Chatwoot e a Evolution nos endereços
    automáticos que o Dokploy deu a eles; o `app.rxsync.com.br` e o `api.rxsync.com.br` ficam nos serviços até o fim da
    Fase 4 (seção 7 do plano), e o "Detectar áudio" do 10 aceita os dois endereços do Chatwoot até o PR 6;
  - a **Política v27**: a linha do sslip.io, na lista de quem trata dados (seção 6), passa a citar o servidor de
    automação, o do chat do site e o do WhatsApp. Nada muda no que é coletado nem no lugar dos dados (o mesmo servidor, em
    São Paulo). A versão e a data mudam no próprio documento (DEC-047);
  - os endereços são os que o Jean pediu no Dokploy em 02/12/2026 (J-71): o Chatwoot em
    `rxsync-chatwoot-7680ea-187-127-49-110.sslip.io` e a Evolution em
    `rxsync-evolution-93znus-2c5a61-187-127-49-110.sslip.io`, postos pelo `scripts/fase4_enderecos.mjs` no lugar das
    marcas `PREENCHER-…-NOVO` com que o PR foi aberto; o `verificar.mjs` e o `verificar_site.mjs` não deixam nada com a
    marca entrar na `main`.
- **Por quê:** decisão do Jean (DEC-233, ADR 0011).
- **Descartado:** manter o `app.` e o `api.` (contraria o item 6 do ADR 0011).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** DEC-233; plano da Fase 4.
- **Mapa:** [site](mapa/site.md), [atendimento](mapa/atendimento.md), [camadas](mapa/camadas.md)

### DEC-236
**Fase 4: o workflow 07 e a Action "Fase 4"**
- **Data:** 02/12/2026.
- **Decisão** (aplica a DEC-233 e a DEC-234; plano da Fase 4, seções 4.3 a 4.9 e 6.3):
  - **o workflow 07 ("Sistema - Mudança do banco"), temporário**, só aceita a Action "Fase 4" (`.github/workflows/fase4.yml`)
    rodando na `main`, com o `DEPLOY_TOKEN` e a prova do GitHub, conferida como no 00 (DEC-106, DEC-228), mas **sem a
    reserva do token só**: sem o crypto no n8n, o 07 recusa. Ele lê o banco de hoje só com uma credencial de leitura;
  - **a montagem** do banco novo vai pelos mesmos arquivos e na mesma ordem do banco-modelo dos cenários, um de cada vez,
    inteiro ou nada, e grava no `deploy_sql` o nome e o resumo de cada `sql/` como o 00 grava;
  - **a cópia** é uma chamada só à função `rx_fase4_gravar` no banco novo, numa transação: esvazia, grava na ordem das
    ligações, acerta os contadores, guarda a clínica interna da montagem, confere a contagem, a impressão digital e o zero
    da CLI-903 e da interna de hoje (também no registro da Central, pelo `detalhe`, e no estado dos workflows); se algo
    não bater, nada fica. **As linhas não saem do n8n:** a Action recebe só números e nomes, o 07 não guarda execuções, e
    um erro numa linha volta só com a tabela e o código do erro, sem o valor;
  - **a regra das tabelas** (`scripts/fase4/tabelas.mjs`): vem tudo o que está no banco de hoje, menos as clínicas que não
    vêm, as temporárias e o histórico de Métricas; toda tabela precisa de uma regra, senão a cópia para;
  - **as sobras** do Chatwoot e da Evolution saem da ação "sobras", só com nomes, números e o código da clínica;
  - **a volta atrás depois da janela** não está no 07: se o Jean decidir voltar, ela vem num PR próprio;
  - o 07, a Action, as funções `rx_fase4*` e as credenciais temporárias saem no PR 6 do plano.
- **Por quê:** a cópia precisa ser conferível e reversível dentro da janela, sem tirar dado de paciente do servidor
  (LGPD) e sem escrever no banco de hoje.
- **Descartado:** copiar pela própria Action (os dados passariam pelo GitHub); copiar tabela por tabela em transações
  separadas (uma falha no meio deixaria o banco novo pela metade); o `postgres_fdw` entre os dois Postgres (pede uma
  ligação de rede entre eles que o plano não tem).
- **Situação:** vigente (temporária).
- **Código antigo:** —
- **Origem:** DEC-233; plano da Fase 4.
- **Mapa:** [sistema](mapa/sistema.md)
### DEC-237
**Os Termos v10 com a Fase 4: a BrasilAPI, o sslip.io e o Reservio no Anexo II**
- **Data:** 02/12/2026.
- **Decisão** (o Jean, 02/12/2026, ponto 2 do J-76; entra com a trilha 1 da Fase 4, no mesmo par de PRs da Política v27):
  - **os Termos v10** (`termos/2026-12-v10.html` no site): o Anexo II, item 9, ganha a **BrasilAPI** (o CEP e o CNPJ
    digitados na contratação, direto do navegador de quem contrata; dados do próprio Cliente, cláusula 13.5) e o
    **sslip.io** (o nome dos endereços do servidor de automação, do chat do site e do WhatsApp, que continuam no
    `sslip.io` depois da Fase 4; só a consulta do nome, sem o conteúdo), e a linha do Sistema de Gestão do Cliente cita
    o **Reservio**, na integração da agenda, como exemplo (como a Política já fazia). O resto do texto é o da v9. A
    versão e a data mudam no próprio documento;
  - **o banco (`sql/115`):** a chave `termos_v10` (NAO; nível 3, "Termos v10"), o gatilho da data
    (`v10_ligada_em`), a `rx_termos_vigente_v9` (a regra até a v9, sem mudança) e a `rx_termos_vigente` nova: a v10 vale
    nos contratos novos desde o Merge e, com a chave ligada, para todos, com os 30 dias para quem já é cliente, em
    qualquer versão anterior; **a `termos_v9` não precisa ser ligada antes**. O workflow 04 manda o "ligar_chave" da
    `termos_v10` à `rx_central_termos_v10`. O `sql/115` entra no banco de hoje pelo próprio Merge (a publicação) e no
    banco novo pela montagem; a chave e a data vêm na cópia da `central_config` e da `estado_workflows`;
  - **o site:** o contratar, o painel, os links do rodapé e dos guias, a Política (o link) e os testes passam à v10;
  - **o e-mail às clínicas:** precisa, como em toda versão nova (os 30 dias da cláusula 20, DEC-150). Como a `termos_v9`
    ainda não foi ligada nem o e-mail dela foi mandado, **um e-mail só** cobre a v9 e a v10 (e a Política v27), e o
    Jean liga **só a `termos_v10`** no mesmo dia (#167).
- **Por quê:** a contratação já consultava a BrasilAPI e as páginas já usavam o `sslip.io` sem estarem no Anexo II; a
  Fase 4 põe o chat e o WhatsApp também no `sslip.io` (DEC-235). Decisão do Jean.
- **Descartado:** dois e-mails (um da v9, outro da v10); ligar a `termos_v9` antes da `termos_v10`; esperar o fim da
  Fase 4 para os Termos.
- **Situação:** vigente. A chave `termos_v10` fica desligada até o Jean mandar o e-mail; a chave e o e-mail foram substituídos em parte pela DEC-262 (a v10 não é ligada sozinha: sai junto com a v11 e a v12, no passo 17). A chave e o e-mail à mão: substituída em parte pela DEC-290 (sem chave; o e-mail de 30 dias sai sozinho pelo 25).
- **Código antigo:** —
- **Origem:** J-76 da #167, ponto 2; #312.
- **Mapa:** [banco](mapa/banco.md), [central](mapa/central.md), [painel](mapa/painel.md), [site](mapa/site.md), [jornadas](mapa/jornadas.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-238
**A credencial única do Postgres nos workflows fica (risco aceito)**
- **Data:** 02/12/2026.
- **Decisão** (o Jean, 02/12/2026, ponto 1 do J-76): todos os workflows continuam entrando no banco pela mesma
  credencial do Postgres, inclusive os da Central (04, 05 e 06). As funções `rx_central_*` seguem chamáveis por qualquer
  workflow; as ações da página (`rx_central`, `rx_central_ia`) conferem a sessão da Central, e as de coleta do 05
  gravam sem ela. O ponto 5 da Central passa de
  "pendência" a "risco aceito".
- **Por quê:** um usuário do banco só para a Central seria mais uma credencial para trocar e guardar, e a Fase 4 já
  remonta o banco do zero; o ganho não paga a manutenção hoje (decisão do Jean).
- **Descartado:** um usuário próprio do banco para a Central, com acesso só às `rx_central_*`.
- **Situação:** vigente (risco aceito). Se um dia o RXSync tiver alguém além do Jean mexendo nos workflows, a questão
  volta.
- **Código antigo:** —
- **Origem:** J-76 da #167, ponto 1; ponto 5 dos "Pontos de atenção" do mapa da Central.
- **Mapa:** [central](mapa/central.md)

### DEC-239
**O padrão de nomes da #265 (respostas às Q-265-1 a Q-265-11)**
- **Data:** 02/12/2026.
- **Decisão** (o Jean, 02/12/2026; todas as sugestões do relatório
  [`auditorias/2026-12-02-levantamento-nomes-265.md`](auditorias/2026-12-02-levantamento-nomes-265.md) aprovadas):
  - **o padrão da seção 3 do relatório vale** (Q-265-1): uma regra curta por peça (workflow, nó, webhook, agendamento,
    nota, tabela, coluna, função, script, documento, credencial), com as exceções escritas lá;
  - **o dicionário ganha 6 linhas** (Pacote A, já neste PR): Central, clínica × cliente, aviso interno, notificação,
    aviso de evento, resumo do paciente e resumo da agenda (`mapa/painel-novo.md`, seção 2);
  - **exceções escritas:** `cliente_id` fica ("o código da clínica"; Q-265-2) e o caminho `/webhook/autoedicao` fica
    (Q-265-4);
  - **`token_autoedicao` → `chave_interna`** no Pacote C (Q-265-3);
  - **os workflows 04, 05, 13 e 24** passam a "Central RXSync", "Coleta da Central", "Assistente de gestão" e "Painel da
    clínica" no Pacote B (Q-265-5); os caminhos `/assistente-dono` e as colunas `dono_*` ficam;
  - **a legenda da Agenda** passa a "Resumo do paciente" no Pacote D (Q-265-6);
  - **o aviso interno "Precisam de você"** e o nó do 10 passam a "Precisa de você" no Pacote B (Q-265-7);
  - **a credencial "Asaas Sandbox"** passa a "Asaas RXSync" no PR do B-02, junto com a troca da chave (Q-265-8);
  - **os 4 verbos** (Ler, Enviar, Gravar, Conferir) valem só para nó novo; os de hoje ficam (Q-265-9);
  - **`README.md` e `LEIA-ME.md` ficam os dois**, como estão; pasta nova usa `LEIA-ME.md` (Q-265-10);
  - **a nota "Sair do sandbox" do 30** passa a dizer 25 nós, no Pacote B ou no B-02, o que vier antes (Q-265-11).
  As renomeações (Pacotes B, C e D) esperam o fim da Fase 4, na ordem da seção 4 do relatório; o Pacote E vai no B-02.
- **Por quê:** quanto menos mudar, melhor; os nomes grandes e antigos viram exceção escrita, não troca (relatório da
  #265, seção 3).
- **Descartado:** `cliente_id` → `clinica_id` (~2.800 trocas e 157 funções recriadas); mudar o caminho
  `/webhook/autoedicao`; trocar os ~60 verbos de nós de hoje.
- **Situação:** vigente. O Pacote A saiu com esta decisão; B, C e D depois da Fase 4; E com o B-02.
- **Código antigo:** D-09 do plano de zerar.
- **Origem:** #265; relatório de 02/12/2026.
- **Mapa:** [painel-novo](mapa/painel-novo.md)

### DEC-240
**O redesenho: as respostas do Jean às Q-RD-1 a Q-RD-8**
- **Data:** 02/12/2026.
- **Decisão** (o Jean, 02/12/2026; as sugestões da seção 5.3 de
  [`front/pesquisa-design.md`](front/pesquisa-design.md) aprovadas):
  - **o corpo do texto corrido do site em 18 px; o painel em 16 px**, com um token novo, `--t-corpo-site` (Q-RD-1);
  - **a prova principal do site é a tela Hoje no celular**; a tela Resultados vem em segundo (Q-RD-2);
  - **"segue a WCAG 2.2, nível AA"** só é declarado, numa página de acessibilidade, depois dos testes automáticos e de
    uma conferência manual; a ABNT NBR 17225 fica para quando o texto for lido por inteiro (Q-RD-3);
  - **o card do CFM** sai já, fora do redesenho (DEC-241) (Q-RD-4);
  - **depoimento de médico:** a DEC-167 continua; quando houver, uma frase sem número e sem adjetivo, nunca resultado de
    faturamento, com a autorização por escrito guardada (Q-RD-5);
  - **o sumário do contrato no contratar** (Q-RD-6) e **o direito de arrependimento de 7 dias para a clínica** (Q-RD-7)
    viram tarefas jurídicas do Jean (#167); até a resposta da Q-RD-7, o site diz como cancelar, sem prometer o
    arrependimento;
  - **a animação do topo do site** fica e para sozinha depois de uma volta (WCAG 2.2.2) (Q-RD-8).
  Tudo entra nas pranchetas em HTML, depois da Fase 4, na ordem da seção 5.4 da pesquisa; só o card do CFM sai antes.
- **Por quê:** as sugestões da pesquisa de 02/12/2026 (GOV.UK, NN/g, WCAG 2.2, CFM, CDC).
- **Descartado:** 16 px no site; manter a tela Resultados como prova principal; declarar a NBR 17225 já; a animação
  sem fim.
- **Situação:** vigente. As pranchetas ainda não começaram. As Q-RD-6 e Q-RD-7 foram respondidas em 07/12/2026: o resumo
  do contrato e os 7 dias para desistir, por escolha da RXSync, estão na DEC-302.
- **Código antigo:** —
- **Origem:** `front/pesquisa-design.md`, seção 5.3; `front/redesenho.md`.
- **Mapa:** —

### DEC-241
**O card do CFM no site sem "Pronta para"**
- **Data:** 02/12/2026.
- **Decisão** (o Jean, 02/12/2026, Q-RD-4): o card "Pronta para a Resolução CFM nº 2.454/2026" da página inicial do site
  sai e entra, no lugar, "A Resolução CFM nº 2.454/2026 classifica a IA de agendamento como de baixo risco (Anexo II). A
  assistente se apresenta como atendimento automatizado e cuida só do administrativo." A resposta da pergunta frequente
  sobre o CFM e o JSON-LD da mesma página passam a dizer que a resolução cita a IA de agendamento de consultas como
  exemplo de baixo risco (Anexo II), no mesmo PR do site. O guia `ia-whatsapp-clinica-cfm` foi conferido com o texto
  oficial e ficou como estava.
- **Por quê:** "Pronta para" soa como certificação, e o resumo do card não seguia a letra da resolução (o art. 11 pede
  que todo uso de IA seja comunicado e explicado ao paciente, e o art. 13, que o nível de risco seja informado a quem
  usa). A frase nova só diz o que a resolução classifica e o que a assistente faz (a apresentação como
  "atendimento automatizado e não uma pessoa" é a do workflow 10).
- **Descartado:** esperar a prancheta do site, depois da Fase 4.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** Q-RD-4 de `front/pesquisa-design.md`; PR do `rxsync`.
- **Mapa:** [site](mapa/site.md)

### DEC-242
**A Fase 4 anda de dia: cada passo curto acontece assim que estiver pronto**
- **Data:** 02/12/2026.
- **Decisão** (o Jean, 02/12/2026): cada passo da Fase 4 acontece assim que estiver pronto, de dia, aceitando que o
  Chatwoot ou a Evolution fiquem de 1 a 2 minutos fora em cada "Deploy". Foi o que aconteceu com a trilha 1 inteira, em
  02/12/2026, por volta das 18h30: o Merge do #311, do #312 e do `rxsync` #150, o `FRONTEND_URL` e o `SERVER_URL` novos
  e o "Webhook URL" da caixa da clínica CLI-904 no Chatwoot (a caixa "RXSync", a do site, não tem webhook). Os passos 1 e 2
  do roteiro não precisaram: os domínios novos já respondiam com HTTPS. O mesmo vale daqui em diante para os passos de
  preparação da trilha 2 (A1 a A7, a montagem e o ensaio 1) e da trilha 3 (o Postgres dedicado novo e o ensaio dela).
- **O que continua à noite (DEC-233):** as janelas em que a assistente fica parada por mais que um "Deploy": o ensaio 2
  (uns 20 minutos), a janela da trilha 2 (até 2 horas) e a janela da trilha 3. Elas acontecem na primeira noite depois
  de o passo anterior ficar limpo, sem esperar data marcada.
- **Por quê:** os passos curtos não param a assistente de verdade (o WhatsApp segura as mensagens e a Evolution
  reconecta pela sessão guardada), e esperar a noite só atrasava a fase.
- **Descartado:** esperar as 21h para cada passo (o roteiro de 02/12/2026, que previa as 21h, ficou para trás).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 02/12/2026, junto com o relato da trilha 1.
- **Mapa:** — (o calendário está na seção 10.2 de `planos/2026-12-01-fase4.md`)

### DEC-243
**O código do WhatsApp que não vem no Reconectar**
- **Data:** 02/12/2026.
- **O que aconteceu:** em 02/12/2026, às 10h30, o WhatsApp da clínica CLI-904 estava desconectado, e o "Reconectar ou trocar o
  número" do painel dela deu "Não consegui gerar o código. Tente de novo". Duas causas somadas:
  - **a nossa:** quando a Evolution ainda não tem o código, o `/instance/connect` responde só `{"count": 0}` (ela gera o
    código alguns segundos depois); o 23 devolvia ao painel um código vazio, e o painel desistia já na primeira resposta,
    com "tente de novo" e nada mais. A mesma coisa quando a Evolution dava erro (o "Pegar QR" parava a execução);
  - **a da Evolution:** o RXSync roda a v2.3.7 (de 05/12/2025). O `{"count": 0}` que não sai disso é um defeito conhecido
    da Evolution (a issue #2437 do repositório `evolution-foundation/evolution-api`, aberta em 02/2026, sem correção
    publicada); a correção do laço de reconexão antes do primeiro código (PR #2365, 24/02/2026) entrou só no ramo de
    desenvolvimento e **não está em nenhuma versão publicada**, nem na v2.3.8. A v2.3.8 (23/11/2026) corrige outra coisa,
    que pode ter causado a queda dela: desde novembro de 2026 o WhatsApp manda avisos de status que a v2.3.7 não confirma,
    e a instância cai a cada uns 50 minutos ou fica "open" sem receber mensagens.
- **Decisão** (pedido do Jean, 02/12/2026, de que o painel diga à clínica o que fazer quando o código não vem):
  - o 23 responde `"status": "gerando"` enquanto não há código (nunca um código vazio), e o "Pegar QR" segue com o erro,
    em até 20 segundos, em vez de parar;
  - o painel continua perguntando a cada 4 segundos e diz "Gerando o código… pode levar até 1 minuto."; depois de uns 45
    segundos sem nenhum código, ele manda `qr_nao_veio` ao 23, que manda o alerta ao Jean ("Notificar (código não veio)"),
    e diz à clínica que a RXSync já recebeu um aviso e fala com ela pelo e-mail, que as mensagens dos pacientes continuam
    chegando no WhatsApp da clínica e que ela pode tocar no botão de novo daqui a alguns minutos. Se o aviso não sair,
    a tela dá o `contato@rxsync.com.br`. O `qr_nao_veio` é só do dono, como o código (`sql/116`, DEC-115), e só pela sessão do painel (o link de conexão recusa);
  - a Evolution do RXSync passa à **v2.3.8**, a mesma da Maria Luísa (DEC-048 de lá), pelo Jean, no Dokploy, com o
    roteiro do PR (a imagem `evoapicloud/evolution-api:v2.3.8`, a volta para a `v2.3.7` se der errado). A 2.4.0 continua
    fora: pede a ativação num servidor de licença.
- **Descartado:** o 23 fazer sozinho o "Restart" ou o "Logout" da instância quando o código não vem (mexe na sessão da
  clínica sem ninguém olhando; fica com o Jean, depois do alerta); trocar a Baileys por uma cópia de terceiros.
- **Situação:** vigente; o "Descartado" (o 23 fazer o "Restart" ou o "Logout"), substituído pela DEC-251 (o logout no toque do dono) e pela DEC-252 (o "Restart" pela vigia).
- **Código antigo:** —
- **Origem:** relato do Jean de 02/12/2026; o painel e o workflow 23.
- **Mapa:** [clientes](mapa/clientes.md), [painel-novo](mapa/painel-novo.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-244
**O ritmo rápido da Fase 4**
- **Data:** 03/12/2026.
- **Decisão** (o Jean, 03/12/2026, 12h50; muda o calendário da seção 10.2 do plano `planos/2026-12-01-fase4.md`):
  - **03/12/2026:** o ensaio 2 às 21h. Se ele sair **100% limpo** (o E3 com as 55 tabelas iguais, o E4 com 1 workflow ligado
    e o C2 certo), a janela da trilha 2 é na **mesma noite, das 22h à meia-noite**; senão, numa noite seguinte;
  - **04/12/2026:** a trilha 3 (o ensaio de dia e a janela à noite);
  - **sem dias de olho** (o ajuste do Jean, 03/12/2026, 12h55; antes eram 7, e no primeiro texto desta decisão, 3);
  - **05/12/2026, o dia seguinte à trilha 3: o fim**, nesta ordem: o snapshot da VPS do dia; uma cópia completa do
    Postgres antigo, guardada fora dele; o teste de restauração (4.8) dessa cópia, que precisa passar; o Merge do PR 6;
    e só então a 7.2, com o ok do Jean: saem o Postgres antigo, o Adminer, as credenciais, o papel, os bancos e
    a rede temporários;
  - na 7.2 sai também o n8n de hoje (`rxsync-n8n-e38038-…`, parado desde a janela), com o próprio serviço; por último, o Merge do PR 7. O roteiro do dia está na
    descrição do PR 7;
  - **os domínios antigos (o `app.rxsync.com.br` no Chatwoot e o `api.rxsync.com.br` na Evolution) e o DNS (7.3) ficam
    para depois, sem data, fora do fim** (o ajuste do Jean, 03/12/2026, 13h20): o registro de acessos do Traefik, que
    mostraria que ninguém os chama mais, **não é ligado** (o Traefik é de todos os projetos da VPS).
- **Por quê:** o ensaio 1 e a montagem saíram sem diferença, e cada dia com dois servidores (o n8n antigo e o novo, o
  Postgres de hoje e o do modelo) é um dia a mais de risco e de custo de atenção. O ensaio 2 continua sendo a trava: a
  janela só acontece com ele limpo; no fim, a trava é a cópia completa testada antes de apagar.
- **Substitui:** os "7 dias" de olho e o "uma semana depois" do DNS, da DEC-233 (o resto da DEC-233 fica).
- **A cópia completa:** a Q-F4-18 foi respondida pelo Jean em 03/12/2026, às 13h20 (apagada logo depois do teste); vira decisão própria no PR da trilha 3 (#321).
- **Situação:** vigente; as datas, substituídas pela DEC-249 (o ensaio 2 e a janela em 04/12, a trilha 3 em 05/12 e o fim
  em 06/12; o ritmo fica o mesmo) e, depois, pela DEC-253 (a trilha 3 e o fim em 04/12/2026); os domínios antigos e o DNS "sem data", substituídos pela DEC-250 (saem no dia do fim).
- **Código antigo:** —
- **Origem:** decisão do Jean de 03/12/2026, às 12h50, com os ajustes das 12h55 e das 13h20.
- **Mapa:** —

### DEC-245
**A fila do RXSync depois da Fase 4: nenhuma Issue sem etapa**
- **Data:** 03/12/2026.
- **Decisão** (o orquestrador com o Jean, 03/12/2026): toda Issue aberta tem uma etapa. A **etapa 0** é a Fase 4, até o PR 7
  e o fim (plano `planos/2026-12-01-fase4.md`). Depois dela, a fila é, nesta ordem:
  1. **#220** (P1): a integração com o Reservio;
  2. **#223**: as telas do Reservio no padrão do painel (depende da #220);
  3. **#66** (P1): o Asaas fora do sandbox, com os passos do Jean no Asaas;
  4. **#168**: o roteiro final de testes do Jean, com tudo isso no ar;
  5. **#94** (P4): a senha própria dos avisos internos (a seção 4);
  6. **#265**: a padronização dos nomes (os pacotes do 9b, pelo padrão da DEC-239).

  A **#89** (o índice) e a **#167** (as tarefas do Jean) acompanham todas as etapas. A ordem do "plano de zerar"
  (`planos/2026-11-18-zerar.md`) vale como registro; a ordem de trabalho é esta.
- **Por quê:** a Fase 4 muda o servidor, o banco e os endereços de tudo; o Reservio (#220) é o que falta para a primeira
  clínica de verdade, e as telas dele (#223) vêm logo depois; o Asaas (#66) depende dos passos do Jean; o teste final
  (#168) só faz sentido com tudo isso no ar; a senha dos avisos (#94) e os nomes (#265) não mudam nada para a clínica.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** organização das Issues de 03/12/2026.
- **Mapa:** —

### DEC-246
**A cópia completa do Postgres antigo é apagada no mesmo dia do teste**
- **Data:** 03/12/2026.
- **Decisão** (o Jean, 03/12/2026, 13h20; responde a Q-F4-18 do plano `planos/2026-12-01-fase4.md`): a cópia completa
  do Postgres antigo (4.8), feita no dia do fim (04/12/2026, DEC-253) na pasta `/copias` do `rxsync-evolution-pg` (DEC-255), é **apagada logo
  depois do teste de restauração**, no mesmo dia, antes do fim do dia. Daí em diante, a volta é o snapshot da VPS do dia.
- **Por quê:** a cópia só existe para provar que o Postgres antigo restaura antes de ele sair. Guardada, ela manteria os
  dados que não vieram, inclusive os da CLI-903, que a DEC-234 diz que somem com o Postgres antigo.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** resposta do Jean de 03/12/2026, às 13h20.

### DEC-248
**As telas do Reservio no padrão do painel**
- **Data:** 03/12/2026.
- **Decisão** (o Jean, 03/12/2026, respostas às Q-223-1 a Q-223-4 do `docs/front/reservio-telas.md`; o desenho aprovado
  sem ajustes):
  - **Q-223-1:** a entrada "Ajustes da agenda" segue o padrão fiel do resto do painel, com o mesmo tratamento das outras
    entradas da mesma tela, sem exceção. Ela era a única com moldura no cabeçalho da Agenda, e a moldura sai; o lugar e
    o caminho "Agenda › Ajustes da agenda" não mudam;
  - **Q-223-2:** o que fazer no Reservio (cancelar, bloquear, tirar a reserva antiga, lançar) entra em Hoje, em
    "Precisa de você", e no "Filtro" da Agenda, com "Já fiz" em cada item; a página do Reservio fica só com a linha de
    contagem;
  - **Q-223-3:** com o Reservio conectado, a Nova consulta só oferece os horários livres do Reservio (sem hora à mão nem
    "Permitir encaixe") e o serviço do Reservio é obrigatório; vale também no servidor (o 24). Com o token recusado, fica
    a hora à mão; sem resposta do Reservio, a consulta fica e vai na rodada seguinte, como hoje;
  - **Q-223-4:** "Sincronizar agora" (que passa a fazer também o "Atualizar a lista de serviços") e "Como funciona" ficam
    no ⋯ da página do Reservio.
- **Junto, do desenho aprovado:** a página do Reservio com um assunto só e cada campo salvando ao sair; o conectar em 2
  passos (molde F adaptado); a faixa do token recusado com "Conectar de novo"; o "Já fiz" com "Feito" e "Desfazer"
  (nível 1), que pede uma ação nova do 12 e um SQL que reabre a tarefa; o "Plataforma" sai da tela do Reservio (os outros
  sistemas seguem pela linha "Link de agendamento do seu sistema", DEC-197).
- **Por quê:** as telas do Reservio eram as últimas fora dos moldes e das regras de disposição (`painel-novo.md`, seção 9;
  a auditoria A-1 a A-12 do documento); resolver um item do que fazer no Reservio cai de 5 toques para 2.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 03/12/2026, sobre o desenho do #324 e do `rxsync` #154.
- **Aplicação:** o painel (Hoje, a Agenda, a Nova consulta e a página do Reservio), o 12 (`pendencia_reabrir` e o texto do aviso, que manda olhar Hoje), o 24 (a trava `reservio_servico`, só para o painel; corrigir o nome, o telefone ou as observações sem mudar o início e o fim da consulta não pede o serviço, pelo "Manter" da Remarcar) e o `sql/118` (`rx_integracao_pendencia_reabrir` e `rx_agenda_reservio_exige`).
- **Mapa:** `painel-novo.md` (itens 17a, 24, 29 e 66 a 68), `atendimento.md` (seção 12), `jornadas.md`, `funcionalidades.md` (3.34) e `camadas.md` (P05).

### DEC-249
**O n8n de hoje passa pela linha de comando, no mesmo fuso, um dia depois**
- **Data:** 03/12/2026.
- **O achado** (o P3 do ensaio 2, 03/12/2026, 21h): o n8n de hoje não usa o Postgres. Ele guarda tudo num SQLite, no
  volume `n8n_data_2`, e a chave de criptografia fica no arquivo `config` do mesmo volume. Sem `DB_POSTGRESDB_*`, a cópia
  do banco do n8n por `pg_dump` não serve. O ensaio parou ali, com o snapshot feito e sem parar a clínica.
- **Decisão** (o Jean, 03/12/2026, 21h25; muda as seções 4.1, 5, 6.3, 7.2 e 10.2 do plano `planos/2026-12-01-fase4.md`):
  - **A passagem:** os workflows e as credenciais passam pela linha de comando oficial do n8n.
    - No n8n de hoje, `export:credentials` e `export:workflow`, com `--all --backup` e **sem `--decrypted`**: as
      credenciais saem criptografadas e nunca são abertas fora do servidor.
    - O volume de hoje entra só para leitura no n8n novo.
    - No n8n novo, `import:credentials` e depois `import:workflow`.
  - **A chave e a versão:** o n8n novo usa a mesma `N8N_ENCRYPTION_KEY` (do Bitwarden, posta no editor do Compose, com
    cada `$` escrito `$$`) e a versão fixa 2.40.5, a mesma de hoje. Nunca `latest`.
  - **O que o Jean refaz no n8n novo:** a conta e os dois fatores, a chave da API (o segredo `N8N_API_KEY`), o MCP da
    instância e o conector do Claude. A linha de comando não os carrega.
  - **O fuso:** o n8n novo fica com o de hoje, `Europe/Berlin`. Com `America/Sao_Paulo`, o 23 passaria de 0h a 4h e o
    31 de 4h10 a 8h10 (hora de Brasília), calados. A troca fica para depois da Fase 4, num PR próprio, com a decisão do
    Jean.
  - **O calendário anda um dia:** o ensaio 2 e a janela da trilha 2 em 04/12/2026 (às 21h e das 22h à meia-noite), a
    trilha 3 em 05/12/2026 e o fim em 06/12/2026.
- **Por quê:**
  - é o caminho que o próprio n8n documenta para trocar de banco;
  - as credenciais não saem abertas;
  - nenhum horário muda calado;
  - mudar o roteiro, revisar e ensaiar não cabia até a meia-noite de 03/12.
- **Substitui:** as datas da DEC-244 (o ritmo fica) e, no plano, a cópia do banco `n8n` e o fuso de Brasília da 5.2.
- **Situação:** vigente; as datas da trilha 3 e do fim, substituídas pela DEC-253; o fuso, pela DEC-256.
- **Código antigo:** —
- **Origem:** o achado do ensaio 2 e a resposta do Jean de 03/12/2026, às 21h25.
- **Mapa:** —

### DEC-250
**Os domínios antigos e o DNS saem no dia do fim**
- **Data:** 03/12/2026.
- **Decisão** (o Jean, 03/12/2026, 15h45; muda a 7.3 e a 10.2 do plano `planos/2026-12-01-fase4.md`): o `app.rxsync.com.br`
  (Chatwoot), o `api.rxsync.com.br` (Evolution) e os registros `app`, `api` e, se existir, `n8n` do `rxsync.com.br` saem no
  dia do fim, depois da 7.2 e antes do Merge do PR 7, **sem o registro de acessos do Traefik** (ele continua desligado):
  1. o Jean tira os dois domínios no Dokploy;
  2. confere a clínica da clínica CLI-904 (o teste da 6.5);
  3. apaga os registros na HostGator.

  Se algo quebrar, o Jean recoloca o domínio (e, se já tiver apagado, recria o registro), e o orquestrador procura quem
  ainda chamava o endereço antigo.
- **Por quê:** nada do RXSync chama mais esses endereços (3.4 do plano), e a volta é simples (recolocar). Deixar sem data
  manteria dois endereços para o mesmo serviço sem prazo.
- **Substitui:** o "sem data, fora do fim" dos domínios e do DNS, da DEC-244.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** combinado do Jean com o orquestrador de 03/12/2026, às 15h45.
- **Mapa:** —

### DEC-251
**O "Reconectar ou trocar o número" mostra o código direto**
- **Data:** 04/12/2026.
- **O que aconteceu:** o WhatsApp da clínica CLI-904 cai, e o "Reconectar" sempre pede o código de novo (o
  diagnóstico no plano `planos/2026-12-04-whatsapp-que-cai.md`, #327). Na Evolution v2.3.7 e v2.3.8, com a conexão travada
  em `connecting`, o `/instance/connect` só devolve o código guardado e nunca gera outro: às vezes nenhum, para sempre
  (o `{"count": 0}` da DEC-243).
- **Decisão** (o Jean, 04/12/2026, 15h05, a Q-WA-1, a Q-WA-3 e a Q-WA-4 do plano):
  - o botão "Reconectar ou trocar o número" mostra o código **direto**, sem tentar religar antes (o Jean prefere assim,
    para não ter erro), e fica com o nome;
  - com a conexão em `connecting`, o 23 **desfaz a sessão travada** (o logout da Evolution, `DELETE /instance/logout`)
    antes de pedir o código, e espera 3 segundos (a Evolution apaga a sessão antiga sem esperar, e o código novo não pode
    nascer antes disso). Só no toque do dono (a ação `qr`), nunca no `status` que o painel pergunta a cada 4
    segundos, que apagaria o código na tela. Se a Evolution recusar a saída (a Baileys não sai com a conexão fechada), o
    23 religa (o "Restart"), espera 5 segundos e tenta a saída de novo; se falhar outra vez, segue: o painel espera e,
    sem código, avisa o Jean (o `qr_nao_veio` da DEC-243). Se o "Restart" trouxer a conexão de volta, a segunda saída a
    desfaz mesmo assim: é o "código direto" que o Jean escolheu, e a clínica lê o código. Vale também para o link do
    onboarding (`conectar.html`), antes do go-live;
  - com o painel aberto no **celular da clínica** (a tela estreita), o painel pede o **código de números**: o 23 manda o
    número da clínica (o `numero_whatsapp` do cadastro, só com dígitos e o 55) ao `/instance/connect`, e a tela mostra os
    8 caracteres (letras e números; o nome "código de números" fica) para digitar em Aparelhos conectados, "Conectar com
    número de telefone". O código muda a cada QR novo da Evolution (a cada poucos segundos), e a tela diz para digitar o
    novo se o WhatsApp recusar. Vale só para o número do cadastro: sem ele, ou para trocar de número, o QR em outro
    aparelho. Um número antigo registrado sem o 9 pode não aceitar o código: o Jean confere com um celular de verdade antes
    de anunciar;
  - o "Reconectar" da faixa "WhatsApp desconectado" já começa a reconectar (1 toque), em vez de só abrir a tela.
- **Por quê:** o QR é o único caminho quando o WhatsApp desfez o aparelho (`close`) e, com a sessão travada, religar
  pode não voltar; o código direto é previsível para a clínica. O código de números resolve a dona que só tem o celular
  da clínica, que não lê o QR da própria tela.
- **Substitui:** o "Descartado" da DEC-243, na parte do "Logout" (agora só no toque do dono).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** relato da clínica CLI-904 de 04/12/2026; o plano do #327; o workflow 23 e o painel (`painel/fonte/11_conta.js` e
  `03_casca.js` do `rxsync`).
- **Mapa:** [clientes](mapa/clientes.md), [painel-novo](mapa/painel-novo.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-252
**A vigia religa a conexão travada e diz o motivo da queda**
- **Data:** 04/12/2026.
- **Decisão** (o Jean, 04/12/2026, 15h05, a Q-WA-2 do plano `planos/2026-12-04-whatsapp-que-cai.md`):
  - na queda confirmada (2 checagens seguidas fora, 20 minutos) com a conexão em `connecting`, a vigia do 23 faz o
    **"Restart"** da instância na Evolution (`POST /instance/restart`): a Evolution fecha a conexão e abre de novo pela
    sessão guardada, sem desfazer o aparelho. **Uma vez por queda** (a marca `religou` na `estado_workflows`, zerada quando
    volta), com o alerta "🔁 A vigia religou o WhatsApp travado" ao Jean. Cobre o caso da queda de 28/11/2026, em
    `connecting` por 3 dias (DEC-223). Numa queda geral (a mesma da DEC-223: metade ou mais das clínicas fora, com pelo
    menos 3), não religa ninguém: o problema é da Evolution ou da VPS, e o Jean é avisado;
  - a vigia **nunca desconecta** ninguém: o logout é só do toque do dono (DEC-251). Com `close`, não religa (sem sessão,
    religar não adianta);
  - o alerta "📵 WhatsApp DESCONECTADO" traz o **motivo** da última desconexão que a Evolution guardou
    (`/instance/fetchInstances`, só leitura: o código da Baileys, como `401`, o WhatsApp desfez o aparelho, e a data). A
    Evolution v2.3.7 só guarda o código quando não volta a ligar sozinha (401, 403, 402 e 406): ele confirma ou descarta a
    H1 do plano, mas não separa a H2 a H4, que seguem pelos registros da Evolution. Com a conexão em `connecting`, o
    código guardado pode ser de uma queda anterior, e o alerta diz isso.
- **Por quê:** o "Restart" não mexe na sessão da clínica; o que a DEC-243 temia ("sem ninguém olhando") era desfazer a
  sessão, e isso continua proibido para a vigia. O motivo no alerta encurta o diagnóstico da próxima queda.
- **Substitui:** o "Descartado" da DEC-243, na parte do "Restart" sozinho.
- **Situação:** vigente; as "2 checagens seguidas" (20 minutos), substituídas pela DEC-257 (10 minutos, com 3 checagens de 5 em 5).
- **Código antigo:** —
- **Origem:** o plano do #327; o workflow 23.
- **Mapa:** [clientes](mapa/clientes.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-253
**Tudo do RXSync fecha em 04/12/2026, com a trilha 3 antes de a clínica CLI-904 reconectar**
- **Data:** 04/12/2026.
- **O que aconteceu:** a janela da trilha 2 terminou em 04/12/2026, à tarde, adiantada da noite (o n8n novo e o banco
  `rxsync` no ar, os 28 workflows ativos). O WhatsApp da clínica CLI-904, a única clínica, e o da RXSync (CLI-000)
  estavam fora.
- **Decisão** (o Jean, 04/12/2026; muda a 10.2 do plano `planos/2026-12-01-fase4.md`):
  - o resto do RXSync fecha no mesmo dia, nesta ordem: a fila (#320); **a trilha 3** (#321); o conserto do WhatsApp
    (#328 e `rxsync` #156) e a reconexão da clínica CLI-904 e da RXSync; o fim (#322, com o ok do Jean e o snapshot do dia);
    o Asaas fora do sandbox (#323, com o ok do Jean e o snapshot); as telas do Reservio e o roteiro de testes (#324 a #326,
    `rxsync` #154 e #155);
  - a trilha 3 vai **antes** de a clínica CLI-904 reconectar: com o WhatsApp já fora, a parada do Chatwoot e da Evolution não
    tira nada da clínica, e ela lê o código uma vez só, com a Evolution já no banco final;
  - sem o ensaio separado da trilha 3: a cópia vai com os dois parados, a contagem tem de sair igual em tudo, e a volta é
    só recolocar a ligação antiga (os bancos antigos não mudam).
- **Por quê:** a clínica CLI-904 é a única clínica e estava sem WhatsApp; reconectar antes da trilha 3 arriscaria pedir o
  código duas vezes no mesmo dia. Deixar a cadeia para os dias seguintes manteria dois Postgres e o n8n antigo sem
  necessidade.
- **Substitui:** as datas da trilha 3 (05/12) e do fim (06/12) da DEC-249.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o pedido do Jean ao orquestrador, em 04/12/2026, depois da janela.
- **Mapa:** —

### DEC-254
**O "Lead sem aceite" sem data nem IP de aceite, e o cadastro novo por e-mail ao Jean**
- **Data:** 04/12/2026.
- **O que aconteceu:** o nó "Preparar" do workflow 20 gravava `data_aceite` e `ip_aceite` em toda chamada, inclusive no
  lead da etapa 1. A Central mostrava, na mesma clínica, "Lead sem aceite" na etiqueta (o `status`, certo) e "Aceite
  dos Termos ✓" no "Caminho da clínica" (a `data_aceite`, errado); o mesmo erro aparecia no "Registro do aceite" da
  ficha e na contagem do funil. E o lead da etapa 1 não avisava ninguém: o Jean só sabia do cadastro no aceite, pela
  Central.
- **Decisão** (o Jean, 04/12/2026, no plano da Maria do `marialuisa-sistema`, passo 0.2, e na decisão 247 de lá):
  - o 20 grava a data e o IP do aceite **só no aceite de verdade**; o que o navegador mandar com esses nomes no lead
    nunca é gravado;
  - o `sql/119` apaga a data e o IP que ficaram nas linhas que continuam "Lead sem aceite" (apaga dado em produção: com
    o ok do Jean e o snapshot do dia); a `aceites_registro` não muda;
  - o cadastro novo (o lead da etapa 1, da primeira vez, e todo aceite de quem ainda está na fase inicial) manda um
    e-mail ao Jean, ao mesmo endereço dos alertas da Central, com o nome, o telefone, o código e o passo em que parou.
    É a exceção à regra dos e-mails internos sem dado pessoal (DEC-061, DEC-134), só neste e-mail; a Central (que já
    mostra o aviso de venda do aceite) e as notificações nos aparelhos continuam como estão. O lead que reabre uma
    linha "Dados apagados" é uma atualização, não um cadastro novo: só o aceite dele avisa;
- **Por quê:** a ficha não pode dizer que alguém aceitou os Termos sem ter aceitado; e o lead parado só vira conversa
  se o Jean souber dele na hora, com o nome e o telefone (depois, a Maria também avisa no WhatsApp, pelo plano dela).
- **Substitui:** em parte, a DEC-061 e a DEC-134 (só este e-mail interno leva o nome e o telefone do lead).
- **Pendência:** a cópia fixa do aceite (`aceites_registro`), feita pela Central ao editar a empresa (`sql/110`), também
  é feita para um lead; fazer a cópia só com `data_aceite` preenchida fica para um SQL próprio. As cópias de lead que já
  existem não mudam (o `sql/119` só conta).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o plano `docs/planos/maria-funcionaria.md` do `marialuisa-sistema` (seção 13.4 e 13.5); o workflow 20; o `sql/119`.
- **Mapa:** [clientes](mapa/clientes.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-255
**A trilha 3 só da Evolution, num Postgres dentro do Compose dela, e as chaves trocadas no fim**
- **Data:** 04/12/2026.
- **O que aconteceu:** às 20h10, antes de executar a trilha 3, o Jean conferiu no Dokploy: o Chatwoot é um Compose
  (`rxsync-chatwoot-r9phsz`) com o Postgres dele dentro (o serviço `postgres`, `pgvector/pgvector:pg16`, o volume
  `chatwoot-postgres-data`) e o Redis dele, e **não usa** o Postgres antigo; a Evolution é um Compose
  (`evoapicloud/evolution-api:v2.3.8`), com a configuração escrita no próprio Compose, o banco `evolution` no Postgres
  antigo e o cache no Redis `rxsync-redis-nj5qc1`; e a linha `CHATWOOT_IMPORT_DATABASE_CONNECTION_URI` dela apontava para
  um banco `chatwoot` no Postgres antigo, que é sobra. Para mostrar isso, colou a configuração inteira numa conversa do
  Claude, com a chave geral da Evolution, a senha do Postgres antigo e a do Redis.
- **Decisão** (o Jean, com o orquestrador, 04/12/2026; muda a 4.1, a 4.8, a 6.4 e a 7.2 do plano
  `planos/2026-12-01-fase4.md`):
  - o **Chatwoot fica como está**, no Postgres do próprio Compose;
  - a **Evolution ganha um Postgres dentro do Compose dela**, o `rxsync-evolution-pg` (a imagem `pgvector/pgvector` na
    mesma versão maior do Postgres antigo, os volumes `rxsync-evolution-pg-dados` e `rxsync-evolution-copias`), no padrão do
    Chatwoot; o `atendimento-pg` não é criado, e a cópia completa do fim (4.8) e o teste de restauração rodam no `rxsync-evolution-pg`;
  - a trilha 3 é só da Evolution: parada do começo ao fim, o primeiro "Deploy" sobe só o Postgres novo
    (`profiles: ["parado"]` na Evolution), a cópia e a contagem `IGUAIS`, e o último "Deploy" a sobe; sem snapshot próprio
    e sem parar o Chatwoot, porque as instâncias já estavam desconectadas e o banco antigo só é lido;
  - a linha `CHATWOOT_IMPORT_DATABASE_CONNECTION_URI` sai do Compose: a importação está desligada em todas as instâncias
    (o 23), e apontá-la ao Postgres do Chatwoot pediria pôr um serviço chamado `postgres` na `dokploy-network`; o banco
    `chatwoot` antigo sai com o Postgres antigo, depois da cópia completa;
  - no fim (7.2, passo 6), numa parada só da Evolution: a **chave geral da Evolution** troca (ela manda em todos os
    WhatsApp, num endereço aberto, e é também a senha do `/notificar`: a credencial "Evolution API" do n8n troca junto), e
    o **Redis** passa para dentro do Compose da Evolution, com senha nova, e o `rxsync-redis-nj5qc1` sai; a senha do
    Postgres antigo morre com ele.
- **Por quê:** cada banco junto do serviço que o usa (ADR 0012, item 2) e um Postgres a menos para cuidar; a troca do banco
  da Evolution fica numa janela curta, sem tocar no Chatwoot; segredo que passou por uma conversa não fica em uso.
- **Substitui:** em parte a DEC-233 (Q-F4-2: os dois bancos juntos num Postgres dedicado novo) e a DEC-253 (a parada do
  Chatwoot na trilha 3).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** a conferência do Jean no Dokploy, em 04/12/2026, às 20h10, levada pelo orquestrador.
- **Mapa:** —

### DEC-256
**O fim da Fase 4: o fuso de Brasília, o Redis que já não existia e a causa provável das quedas da clínica CLI-904**
- **Data:** 04/12/2026.
- **O que aconteceu** (o fim, #322, passos 8 a 13, feitos pelo Jean em 04/12/2026, à noite; o passo 14, o Bitwarden, fica
  com ele, J-85):
  - **o Redis:** no passo 12, o `CACHE_REDIS_URI` da Evolution apontava para o `rxsync-redis-nj5qc1`, que **já não
    existia** (nenhum contêiner, em nenhum estado, nem no projeto do RXSync). O Redis novo, `rxsync-evolution-redis`,
    entrou dentro do Compose da Evolution, com senha nova e sem disco; o passo 6 do 7.2 (o Delete do Redis antigo) não
    teve o que apagar;
  - **o fuso:** no Compose do n8n, o Jean pôs `GENERIC_TIMEZONE=America/Sao_Paulo` e `TZ=America/Sao_Paulo` (antes,
    `Europe/Berlin`, sem `TZ`), junto com a saída do volume `n8n_hoje`, da `dokploy-network` e do apelido
    `rxsync-pg-modelo`;
  - **a clínica CLI-904:** desde as 20h07 ela dizia que "fica desconectando"; a Evolution estava num ciclo de "error in sending
    keep alive" a cada 60 a 90 segundos, sem nunca abrir a conexão, e a Central mostrava `connecting`. Às 22h30, logo
    depois do passo 12, **a conexão voltou sozinha, sem ler código**, com as mensagens entrando.
- **Decisão:**
  - **o fuso de Brasília fica** (decisão do Jean, aplicada no fim). Conferido no `n8n/` em 04/12/2026: só dois horários
    seguiam o fuso da instância e mudam, para melhor: o 23 "Uma vez por dia (grupos)" passa da 0h às **4h**, e o 31
    "Todo dia às 8h10" passa das 4h10 às **8h10**, a hora que o nome e o mapa sempre disseram. O 03 (3h13) e o 05
    (23h50) têm o fuso de Brasília gravado no workflow e não mudam; os outros rodam a cada 1 a 15 minutos ou de hora em
    hora. Nenhum Code depende do fuso da instância (todos passam o fuso da clínica ou o de Brasília), e as consultas
    que leem hora local devolvem texto (`to_char`), não um horário sem fuso. **Nada rodou fora de hora** entre a janela da
    trilha 2 e as 22h15: em Berlim, o 23 rodava à 0h e o 31 às 4h10, fora da janela. **Nada a refazer:** o 23 e o 31
    rodaram de madrugada em 04/12 no n8n antigo e, a partir de 05/12, rodam às 4h (o 23) e às 8h10 (o 31);
  - **a causa provável das quedas é o Redis que faltava:** com o Redis do `CACHE_REDIS_URI` fora do ar, a Evolution abre
    uma conexão nova (o código lido) mas não consegue retomar uma sessão que já existe: toda queda comum da conexão vira
    um `connecting` sem fim, e a clínica tinha de ler o código de novo. Isso explica o "cai a cada poucas horas e precisa
    ler o código" e a volta sem código às 22h30. O `401` gravado às 17h07:32 vem 30 segundos antes do `open` das 17h08
    (as duas horas no relógio da Evolution): é a sessão velha fechada quando ela leu um código novo, e não um aparelho
    tirado pelo WhatsApp;
  - **28/11 e 02/12** têm a mesma assinatura (`connecting`, não `close`: a de 28/11 durou 3 dias, DEC-223), o que combina
    com o Redis já faltando desde então. **Não dá para provar a data:** os registros da Evolution não sobrevivem a um
    "Deploy", e o Dokploy não guarda o serviço apagado. A prova é daqui para a frente: **7 dias sem queda** confirmam a
    causa; a vigia nova (DEC-257) grava o motivo de cada queda;
  - **descartados:** um logout automático nosso (só o 31, ao cancelar ou a pedido da Central, e o 23, no toque em
    "Reconectar ou trocar o número" com a conexão travada, chamam o logout); o contato-robô `123456` do Chatwoot
    (`CHATWOOT_BOT_CONTACT=false` no Compose da Evolution, conferido pelo Jean); uma segunda Evolution ou outro programa
    no mesmo Redis (só há uma Evolution no projeto do RXSync, e o Redis antigo não existia);
  - **se ela cair de novo, a próxima suspeita** é a Baileys `7.0.0-rc.9` da Evolution v2.3.8 (há relatos de `401
    device_removed` sem ninguém tirar o aparelho; a v2.3.8 ainda é a versão estável da Evolution, e a 2.4.0, com a Baileys
    `rc13`, não saiu) e o celular dela (o número num só celular, o app atualizado, os aparelhos conectados bem abaixo de
    4, o WhatsApp sem economia de bateria).
- **Por quê:** o fuso de Brasília é o das clínicas e o que os documentos sempre disseram; registrar o Redis que faltava e a
  causa provável evita repetir a busca na próxima queda.
- **Substitui:** o fuso da DEC-249 (`Europe/Berlin`).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o fim da Fase 4, feito pelo Jean em 04/12/2026, à noite, e o diagnóstico do WhatsApp da clínica CLI-904 na
  mesma noite, levados pelo orquestrador.
- **Mapa:** —

### DEC-257
**A vigia do WhatsApp mais perto: 10 minutos, o aparelho desfeito pelo WhatsApp na hora, e os registros da Evolution sem as mensagens**
- **Data:** 04/12/2026.
- **O que aconteceu:** no WhatsApp da clínica CLI-904 (DEC-256), a Central mostrava só "desconectado", sem dizer se a
  clínica precisava ler o código de novo; o alerta ao Jean só saía com 2 checagens de 10 minutos (até 20 minutos fora) e
  uma vez por queda; e os registros (Logs) da Evolution mostravam o conteúdo das mensagens dos pacientes, que é dado de
  saúde.
- **Decisão** (o Jean, 04/12/2026, levada pelo orquestrador):
  - **a vigia do 23 roda de 5 em 5 minutos** e confirma a queda com **10 minutos fora do ar** (3 checagens seguidas). O
    alerta ao Jean diz há quantos minutos está fora e traz o motivo guardado pela Evolution (DEC-252). A conexão travada
    (`connecting`) é religada uma vez por queda, como antes;
  - **o aparelho desfeito pelo próprio WhatsApp:** a cada rodada, a vigia lê o motivo guardado pela Evolution; com o
    estado `close` e um 401 ou 403 guardado depois da última vez em que a clínica estava conectada, é a marca
    `precisa_ler`. Ela avisa **na hora**, sem esperar os 10 minutos, e nunca religa (não adianta):
    - o Jean, nos Alertas: "WhatsApp DESCONECTADO PELO WHATSAPP: precisa reconectar";
    - a clínica, por e-mail: "WhatsApp desconectado pelo WhatsApp: é preciso reconectar — (clínica)", também quando
      ela já tinha recebido o e-mail comum da mesma queda;
    - a faixa do painel: "WhatsApp desconectado pelo WhatsApp: precisa reconectar para a assistente voltar a responder."
      (o 24 manda `conta.whatsapp_precisa_ler`);
    - a Central, na ficha: "desconectado pelo WhatsApp, precisa reconectar" (a coluna `central_whatsapp.motivo`, gravada
      pelo 05 a partir da marca da vigia, `sql/120`);
  - **o 10 ignora o contato-robô da Evolution no Chatwoot** (o `123456`): a Evolution lê como comando o que sai na
    conversa dele ("iniciar" abre uma conexão; "desconectar" faz o logout). Hoje o contato-robô está desligado
    (`CHATWOOT_BOT_CONTACT=false`), e a trava fica de graça;
  - **os registros da Evolution sem o conteúdo das mensagens:** no Compose da Evolution, `LOG_LEVEL=ERROR,WARN`,
    `LOG_BAILEYS=error` e `LOG_COLOR=false` (o padrão da v2.3.8 liga todos os níveis, inclusive os que mostram as
    mensagens). Os erros de conexão, como o "error in sending keep alive", continuam aparecendo. O Jean muda no Compose
    (J-86).
- **Por quê:** a clínica e o Jean precisam saber logo quando só a leitura do código resolve; 20 minutos sem resposta é
  tempo demais para a primeira clínica de verdade; e dado de saúde não fica em registro de servidor.
- **Substitui:** a regra das "2 checagens seguidas" da DEC-223 e da DEC-252 (a vigia de 10 em 10 minutos).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o diagnóstico do WhatsApp da clínica CLI-904, em 04/12/2026, à noite (DEC-256), e o pedido do Jean.
- **Mapa:** [clientes](mapa/clientes.md), [central](mapa/central.md), [atendimento](mapa/atendimento.md), [banco](mapa/banco.md), [painel novo](mapa/painel-novo.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-258
**O conhecimento da Maria para a RXSync: o arquivo padrão, as perguntas, a conferência e a publicação, desligada**
- **Data:** 05/12/2026.
- **Contexto:** a Maria, a agente do Jean, passa a atender também pela RXSync (ADR 0014 do `saas-standards`; o passo 9
  do `docs/planos/maria-funcionaria.md` do `marialuisa-sistema`). O lado dela (a API, o workflow 91 que recebe o
  conhecimento) entrou desligado na onda 1 de lá (DEC-256 do `marialuisa-sistema`).
- **Decisão:**
  - **o arquivo:** `maria/conhecimento.md`, no modelo `templates/maria-conhecimento.md` do `saas-standards`: a marca, o
    jeito (venda direta pelo link; até 2 perguntas; a reunião com o Jean quando a pessoa pede ou nos sinais do manual),
    os marcadores de preço, 24 respostas (as 19 do FAQ do site, com o mesmo texto, 4 do manual `negocio_rxsync.md` da
    Maria, entre elas a da agenda duplicada: "com a agenda conectada, só oferece os horários que estão livres nela. A
    recepção acompanha tudo e continua marcando também", e a R-024, o teste dito fora da página), o que ela nunca diz e o modelo `cobranca-atrasada`, de alto
    risco, com o texto ainda não aprovado (o Jean aprova no passo 17 do plano, antes de ligar a cobrança);
  - **preço só por marcador** (`{{preco:essencial.mensal}}` e os outros 6 da tabela `precos`), que vira o valor com o
    "R$"; os números vêm da cópia do site (`scripts/precos_oficiais.json` do `rxsync`) no Merge;
  - **"site: só"**, uma extensão do modelo: a resposta vai ao FAQ do site, mas a Maria não a usa na conversa. Vale para
    o risco do número (R-018), que o site explica e a Maria não comenta (DEC-245 do `marialuisa-sistema`). O orquestrador
    leva a extensão ao modelo do `saas-standards`. Vale também para o "aqui na página" do teste (R-013), que na conversa
    é a R-024. O bloco "site: só" não vai à Maria: a Action tira antes de publicar, e as perguntas não apontam para ele;
  - **o FAQ do site** sai das respostas com "site: sim" ou "site: só": o assunto é a pergunta do site, com o mesmo texto,
    e o `node scripts/maria_conhecimento.mjs --faq` grava o FAQ pronto (com os preços) para a cópia do `rxsync` (o passo 10).
    O plano dizia "por um script no repositório do site"; como o arquivo é privado, o JSON sai daqui e a cópia vai para lá,
    como a lista dos caminhos (o orquestrador leva a diferença ao plano);
  - **as perguntas:** `maria/perguntas.json`, 24 perguntas que apontam para a resposta certa e 4 iscas da AVX, que dão
    "outra_marca"; as reais entram anonimizadas quando a Maria atender pela RXSync;
  - **a conferência:** o `scripts/maria_conhecimento.mjs`, pelo `verificar.mjs` em todo PR, com as regras que a Maria
    confere ao receber (seções, um assunto e um id por resposta, nada de "R$" nem desconto, marcador que existe) e as
    deste negócio (as palavras do CFM, a revisão em até 6 meses, o modelo de alto risco só com "travado" no título do PR,
    as perguntas);
  - **a publicação:** a Action "Publicar na Maria" (`maria.yml`), no Merge que muda `maria/`, manda o arquivo e os preços
    ao workflow 91 da Maria e tenta até 3 vezes. **Mudou o preço** (um SQL aqui e a cópia do site): depois do Merge do
    `rxsync`, roda-se a "Publicar na Maria" pelo "Run workflow", para a Maria ficar com o preço novo. **Nasce desligada:** sem os segredos `MARIA_URL` e
    `MARIA_CHAVE_CONHECIMENTO`, só diz que está desligada. A chave nunca entra no repositório; o Jean grava quando ligar
    o conhecimento da RXSync (J-87).
- **Por quê:** uma fonte só para o que a Maria diz e para o FAQ do site, conferida antes do Merge, sem preço escrito à mão.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o plano da Maria (passo 9) e o pedido do Jean de 04/12/2026.
- **Mapa:** [sistema](mapa/sistema.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-259
**A caixa do WhatsApp, a campanha no cadastro e o cadastro parado há 12 meses**
- **Data:** 05/12/2026.
- **Contexto:** o passo 11 do `docs/planos/maria-funcionaria.md` do `marialuisa-sistema` (ADR 0014): antes de a Maria
  falar com quem deixou o WhatsApp no site, a pessoa precisa ter autorizado, e a Política precisa dizer o que acontece
  de verdade (seção 11.1 do plano). O plano também fixa 12 meses para o cadastro parado na RXSync.
- **Decisão:**
  - **a caixa:** "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.", desmarcada e
    opcional, separada do aceite dos Termos, perto do campo do WhatsApp, no passo 1 do `contratar.html`, no teste ao vivo
    e no pedido de demonstração da página inicial. O servidor grava o sim ou o não, a hora (Brasília) e o texto aceito:
    no `cadastro` (`aceite_whatsapp` `SIM`/`NAO`, `aceite_whatsapp_em`, `aceite_whatsapp_texto`, pelo 20; sem o campo no
    pedido, nada muda, e desmarcada depois de marcada grava `NAO`, com a hora e o texto `NAO`, porque o 20 não grava vazio por cima do que já veio), no `mini_teste` (pelo 40, `rx_mini_teste_criar` com o
    9º parâmetro) e no `pedidos_demonstracao` (pelo 41, `rx_central_pedido_gravar`); o texto gravado é o do servidor,
    nunca o que o navegador manda;
  - **a campanha:** o `cadastro` ganha `utm_source`, `utm_medium` e `utm_campaign` (só letras, números e `. _ - +`, até
    80; vazio não apaga a que já veio), e o pedido de demonstração, a `origem` (a página de onde veio, até 300). É a
    origem de cada lead que o plano pede; a frente da Maria vai na `utm_campaign`;
  - **o cadastro parado há 12 meses:** o lead que nunca aceitou os Termos ("Lead sem aceite", fora as clínicas
    internas, em maiúsculas ou minúsculas, e sem data de aceite) e ficou 12 meses sem mudar tem os dados pessoais
    apagados pelo 03 (`rx_cadastro_parado_doze_meses`, pela `rx_limpeza_prazos`), com o status "Dados apagados"; a
    linha fica, sem nome, telefone nem e-mail, para a contagem. O prazo conta da última mudança no cadastro (o
    `atualizado_em`), e a Política v28 diz assim ("depois da última mudança no cadastro"; o plano dizia "do último
    contato", que o banco não registra; o orquestrador leva a diferença ao plano). A linha sem data de mudança (vazia
    ou da época da planilha) fica; o `sql/121` diz ao ser aplicado quantas saem no primeiro 03 e quantas ficam;
  - **a Política v28** (seção 11.1 do plano) sai no `rxsync` no mesmo par de PRs, com o texto do plano;
  - **os Termos v11 vão para o passo 17**, junto com os v12: o texto do suporte "pelo WhatsApp de atendimento, que pode
    ser respondido primeiro pela assistente virtual" só vale quando a Maria atender o suporte das clínicas, e os v10 ainda
    não foram ligados (a `termos_v10`, J-tarefa da #167). Trocar de versão duas vezes sem mudança de fato pediria dois
    e-mails de 30 dias às clínicas. Fica como questão para o Jean (Q-259-1): se ele preferir os v11 agora, entram num PR
    só deles.
- **Apaga dado em produção:** o `sql/121` apaga, no primeiro 03 depois do Merge, os dados pessoais dos leads parados há
  12 meses. O Jean deu o ok em 05/12/2026; o Merge espera só o snapshot da Hostinger do dia (DEC-222, ADR 0008).
- **Por quê:** a Maria só escreve a quem autorizou (LGPD, art. 7º, I e art. 8º), com a prova de quando e do quê; a
  origem diz o que trouxe cada lead; e o cadastro que não andou não fica guardado sem prazo.
- **Descartado:** a caixa marcada por padrão (não vale como consentimento); guardar o texto que o navegador manda.
- **Situação:** vigente. Os Termos v11 não saem sozinhos: juntos com a v10 e a v12, no passo 17 (substituída em parte pela DEC-262). A Política v28 saiu no `rxsync` (#166) com o ok do Jean de 05/12/2026.
- **Código antigo:** —
- **Origem:** o plano da Maria (passo 11) e o pedido do Jean de 04/12/2026.
- **Mapa:** [banco](mapa/banco.md), [site](mapa/site.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-260
**O aviso à Maria: a fila, os gatilhos e o workflow 44, ligados no PR 12**
- **Data:** 05/12/2026.
- **Contexto:** o passo 12 do `docs/planos/maria-funcionaria.md` do `marialuisa-sistema` (seções 8.3 a 8.6, ADR 0014):
  o site grava primeiro e avisa a Maria depois, por uma fila com reenvio, para ela retomar o cadastro parado, falar com
  quem fez o teste ao vivo e com quem pediu a demonstração.
- **Decisão:**
  - **a fila:** a tabela `maria_saida` (`sql/122`), com o envelope da seção 8.3 (o `evento_id` gerado aqui e o mesmo em
    todo reenvio, o telefone com o 55, a caixa do WhatsApp da DEC-259, a campanha), um evento por tipo e código;
  - **quem grava:** gatilhos do banco na mesma gravação do 20 (o lead novo vira `ficha.iniciada`; a `data_aceite`
    preenchida, `ficha.concluida`), do 40 (a 5ª mensagem vira `mini_teste.concluido`; o teste que acaba pelo tempo, 6
    horas depois com pelo menos 1 mensagem e até 12 horas, entra pelo lote do 44, para não chamar quem testou há dias) e do 41 (o pedido vira `formulario.enviado`). O
    gatilho em vez de um nó em cada workflow: o aviso entra na mesma transação do dado, sem passo a mais no caminho do
    visitante, e nunca derruba a gravação. A clínica interna não entra;
  - **quem manda:** o workflow 44 "Site - Avisar a Maria", todo minuto (no lugar do "tenta uma vez na hora" do plano: a
    espera é de até 1 minuto, e o envio fica num lugar só), com o cabeçalho `x-ml-chave`; 2xx entregue (o corpo sai),
    400, 401, 403 e 409 erro (sem tentar de novo), o resto com a espera dobrada (1, 2, 4... minutos, até 24 horas), por
    até 7 dias (o vencido vai a uma última tentativa, que decide a desistência); erro e desistência avisam a Central
    (Sistema) só com o tipo e o código, sem dado pessoal; sem a chave, o vencido desiste sem aviso, porque nada foi
    tentado; o 44 não guarda execuções, nem as manuais;
  - **o PR 12 liga, e a chave do Jean solta:** a chave `maria_eventos` da `central_config` (a lista dos tipos que entram
    na fila, só por SQL num PR) entra com os 4 tipos (`ficha.iniciada`, `ficha.concluida`, `mini_teste.concluido` e
    `formulario.enviado`), no mesmo par em que a Maria liga as entradas `rxsync.ficha`, `rxsync.demonstracao` e
    `rxsync.mini_teste` (DEC-281 do `marialuisa-sistema`; pedido do orquestrador de 05/12/2026, no lugar do "a ficha
    primeiro e as outras dois dias depois" do plano); a `maria_url` e a `maria_eventos_chave` ficam na `config_segredos`,
    coladas pelo Jean no terminal do Postgres (J-87), nunca no repositório: sem elas, nada sai. A chave
    fica no banco, e não numa credencial do n8n, porque o arquivo do workflow precisa do id de uma credencial que ainda
    não existe; o banco já guarda os outros segredos do sistema (DEC-161);
  - **prazos:** o corpo (nome, telefone e e-mail) sai assim que o evento termina; a linha, 30 dias depois. A Política v28
    (DEC-259) já diz que a assistente recebe esses dados.
- **Por quê:** a Maria recebe o lead na hora certa sem o site depender dela: se ela estiver fora, o site grava igual e
  o 44 tenta de novo.
- **Descartado:** chamar a Maria direto do 20, do 40 e do 41 (o visitante esperaria a resposta dela, e a falha dela
  viraria falha do site).
- **Situação:** vigente. O lead novo (`ficha.iniciada`, `mini_teste.concluido` e `formulario.enviado`) não depende mais da `maria_eventos`: vai sempre que a URL e a chave da Maria existirem (DEC-261, `sql/123`). Com os 4 tipos na lista desde o PR 12, o lead também entra na fila antes da URL e da chave (J-87): fica guardado até 7 dias e, se o Jean colar os segredos nesse meio-tempo, segue para a Maria; depois, o 44 desiste sem aviso, como em toda falha da fila. A descrição da chave, regravada pelo `sql/123`, ainda diz "ficha.concluida e os futuros" e é acertada no próximo SQL que mexer nela.
- **Código antigo:** —
- **Origem:** o plano da Maria (passo 12) e o pedido do Jean de 04/12/2026.
- **Mapa:** [site](mapa/site.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-261
**Lead novo nunca fica sem resposta: o e-mail ao Jean na hora e o lead sempre à Maria**
- **Data:** 05/12/2026.
- **Contexto:** dois pedidos de demonstração (13/11 e 03/12/2026) ficaram semanas sem contato, porque só apareciam na
  Central (Crescimento) e o aviso interno não trazia os dados (DEC-061). Decisão do Jean de 04/12/2026, 23h33:
  prioridade máxima.
- **Decisão:**
  - **a ponte, até a Maria ligar:** cada pedido de demonstração (o 41), cada cadastro começado (o 20, o lead da etapa 1;
    o e-mail da DEC-254 já saía) e cada teste ao vivo que começa (o 40) manda na hora um e-mail ao Jean, pelo Resend, ao
    endereço dos alertas da Central (`central_acesso`), com o nome, a clínica, o e-mail, o WhatsApp, a origem (só a
    campanha, `utm_source`, `utm_medium` e `utm_campaign`: o identificador do clique não entra), o que a pessoa pediu
    (o plano e o ciclo; o plano de interesse e o sistema de agenda; a especialidade e quem atende), a caixa do WhatsApp
    (DEC-259) e o link: a ficha (`central/#clientes/<código>`) no cadastro, a Central › Crescimento no pedido e no teste.
    É a mesma exceção da DEC-254 à regra dos avisos internos sem dado pessoal: só o e-mail do Jean leva os dados; os
    avisos da Central e as notificações nos aparelhos continuam sem eles. O pedido fora do limite de 30 por hora não
    manda e-mail (o aviso de abuso já sai). O e-mail sai depois da resposta ao visitante, com "continuar se falhar", e
    os três workflows não guardam as execuções que dão certo;
  - **quando a Maria ligar:** o `sql/123` muda a trava da `rx_maria_evento`: o cadastro começado (`ficha.iniciada`), o
    pedido de demonstração (`formulario.enviado`) e o teste ao vivo (`mini_teste.concluido`) entram na fila sempre que a
    `maria_url` e a `maria_eventos_chave` estiverem na `config_segredos`, sem depender da lista `maria_eventos`, que
    passa a valer só para o aceite (`ficha.concluida`) e para os tipos futuros. O lado da Maria avisa o Jean na hora a
    cada lead novo (no plano dela, no `marialuisa-sistema`). O e-mail ao Jean continua mesmo depois de a Maria ligar,
    até o Jean decidir tirar. A origem vai sem o identificador do clique também à Maria (o `referrer` sem a parte depois do
    "?") e a URL e a chave seguem a mesma regra do lote (https e pelo menos 32 letras);
  - **a visão de leads na Central** (os pedidos, os cadastros parados e os testes ao vivo juntos, com a origem, a data,
    o estado e o que a Maria já fez) segue o método: o fluxo, o encaixe e a prancheta estão em
    [`docs/front/leads.md`](front/leads.md), à espera do ok do Jean (Q-LD-1 a Q-LD-6); o código vem depois.
- **Por quê:** o lead esfria em horas; o e-mail chega no celular do Jean na hora, sem depender de ele abrir a Central.
- **Descartado:** pôr os dados no aviso da Central (a regra da DEC-061 continua: as notificações aparecem na tela
  bloqueada); esperar a Maria ligar para avisar o Jean.
- **Situação:** vigente. Substitui em parte a DEC-260 (a ordem de ligar o lead novo pela `maria_eventos`).
- **Código antigo:** —
- **Origem:** decisão do Jean de 04/12/2026, 23h33.
- **Mapa:** [site](mapa/site.md), [clientes](mapa/clientes.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-262
**Os Termos v10, v11 e v12 numa versão só, no passo 17**
- **Data:** 05/12/2026.
- **Contexto:** a DEC-237 deixou a chave `termos_v10` para o Jean ligar com um e-mail de 30 dias às clínicas; a DEC-259
  propôs os Termos v11 (o suporte pela assistente) para o passo 17 do plano da Maria, junto com a v12 (a cobrança da
  assistente). Três versões em sequência seriam três e-mails e três aceites (J-89 da #167).
- **Decisão** (o Jean, resposta à J-89, 04/12/2026): o que a v10, a v11 e a v12 mudam sai **numa versão só**, no passo
  17 do plano da Maria, com **um e-mail só de 30 dias** às clínicas e **um aceite só**. A chave `termos_v10` não é
  ligada sozinha: o PR do passo 17 junta os textos, cria a versão e a chave dela e diz como ligar. Até lá, as clínicas
  de hoje seguem na versão que aceitaram, e o contrato novo segue a regra da DEC-237.
- **Por quê:** um aviso e um aceite incomodam menos a clínica e dão menos trabalho ao Jean.
- **Descartado:** ligar a `termos_v10` agora e a v11 e a v12 depois.
- **Situação:** vigente; a versão única saiu como os Termos v11 (DEC-276). Substitui em parte a DEC-237 (a chave e o e-mail) e a DEC-259 (os Termos v11 sozinhos). A chave e o e-mail à mão: substituída em parte pela DEC-290.
- **Código antigo:** —
- **Origem:** J-89 da #167, respondida pelo Jean em 04/12/2026.
- **Mapa:** [banco](mapa/banco.md)

### DEC-263
**O cadastro progressivo: o plano e a retomada de quem parou**
- **Data:** 05/12/2026.
- **Contexto:** o cadastro pede 15 campos em 5 etapas antes de a clínica ver qualquer valor, e o onboarding é um
  formulário longo antes de conectar o WhatsApp. A pesquisa do orquestrador ("Peça pouco, conecte o WhatsApp
  primeiro", 04/12/2026) propõe a conta com 4 coisas, o mínimo de 3 perguntas, conectar o WhatsApp e o resto em
  contexto, com o CPF ou CNPJ e o endereço só no pagar. Pedido do Jean de 04/12/2026.
- **Decisão:**
  - **o plano** ([`docs/planos/2026-12-05-cadastro-progressivo.md`](planos/2026-12-05-cadastro-progressivo.md)): o
    fluxo da seção 2, os 7 PRs da seção 4 e as metas de medição da seção 6 (da pesquisa). Nada de protótipo nem de código
    antes do ok do Jean ao fluxo (Q-CP-1 a Q-CP-6);
  - **a retomada (decisão do Jean, 04/12/2026):** **a Maria manda WhatsApp a todos os que pararam, com ou sem a caixa
    do aceite (DEC-259)**, na cadência que o plano dela já tem (seção 7.6 do `docs/planos/maria-funcionaria.md` do
    `marialuisa-sistema`: 1 hora, o dia útil seguinte e o 4º dia, no máximo 3 contatos), com o "parar" na hora e para
    sempre; a Política v28 já diz isso. O Jean **aceita o risco de bloqueio do número da Maria** pelo WhatsApp, cuja
    política pede que a pessoa tenha confirmado que quer receber mensagens; a pesquisa recomendava só a quem marcou a
    caixa. A caixa continua e é guardada. **O e-mail vai a todos** pelo legítimo interesse, um só, com o link de volta,
    junto do 1º contato da Maria (a quem não tem WhatsApp válido, a cadência inteira por e-mail), com o teste de
    balanceamento em `docs/lgpd/` no PR da retomada (CP-6).
- **Por quê:** a lista longa de "complete seu perfil" quase ninguém termina (mediana de 10,1% de conclusão, na pesquisa),
  e a lei pede o mínimo necessário em cada momento (LGPD, art. 6, III); quem para é o lead mais barato de recuperar.
- **Descartado:** WhatsApp só a quem marcou a caixa (a recomendação da pesquisa; o Jean escolheu o alcance, com o
  risco); o cartão no teste (o padrão das clínicas no Brasil é sem cartão, Q-CP-4).
- **Situação:** vigente; o fluxo e os PRs do plano, aprovados pela DEC-265.
- **Código antigo:** —
- **Origem:** pedido do Jean de 04/12/2026 e a pesquisa do orquestrador.
- **Mapa:** [jornadas](mapa/jornadas.md), [clientes](mapa/clientes.md)

### DEC-264
**Os leads na Central: as respostas do Jean ao desenho**
- **Data:** 05/12/2026.
- **Contexto:** o desenho da visão de leads ([`docs/front/leads.md`](front/leads.md), DEC-261) saiu com as questões
  Q-LD-1 a Q-LD-6 e as fotos (J-91 da #167).
- **Decisão** (o Jean, 05/12/2026, todas as sugestões):
  - **Q-LD-1:** as listas de pedidos de demonstração, testes ao vivo e cadastros parados saem do Crescimento e ficam só
    em Leads; o Crescimento fica com os números;
  - **Q-LD-2:** a Maria devolve o que fez com cada lead num evento só, `lead.atualizado`, com o estado; muda a seção 8.4
    do plano dela, num PR no `marialuisa-sistema`, e o que fala com a Maria nasce desligado;
  - **Q-LD-3:** a primeira mensagem da Maria conta como "Em conversa" (o lead sai de "Sem resposta");
  - **Q-LD-4:** a mesma pessoa (o mesmo telefone ou e-mail) é um lead só, com tudo o que fez na linha do tempo;
  - **Q-LD-5:** "Leads" entra na barra do celular e no trilho do iPad, entre Clientes e Avisos;
  - **Q-LD-6:** as metas: a mediana até a primeira resposta abaixo de 2 horas no horário comercial e todos os leads
    respondidos em 24 horas, revistas depois de um mês de dados.
- **Por quê:** um lugar só para o que precisa de ação, com estado, e a análise separada.
- **Descartado:** —
- **Situação:** vigente; o código saiu com a DEC-267 (`sql/124`, o 04 e a seção Leads da Central). O `lead.atualizado`
  da Maria (Q-LD-2): o lado da RXSync saiu com a DEC-341 (o workflow 48) e ligou com o `sql/185`; o envio da Maria saiu
  no marialuisa-sistema#223 e liga pelo "liga rxsync.lead".
- **Código antigo:** —
- **Origem:** J-91 da #167, respondida pelo Jean em 05/12/2026.
- **Mapa:** [central](mapa/central.md)

### DEC-265
**O cadastro progressivo: as respostas do Jean ao plano**
- **Data:** 05/12/2026.
- **Contexto:** o plano do cadastro progressivo
  ([`docs/planos/2026-12-05-cadastro-progressivo.md`](planos/2026-12-05-cadastro-progressivo.md), DEC-263) saiu com as
  questões Q-CP-1 a Q-CP-6 (J-92 da #167).
- **Decisão** (o Jean, 05/12/2026, todas as sugestões):
  - **Q-CP-1:** o fluxo da seção 2 do plano: a conta com 4 coisas (o nome, o e-mail, o WhatsApp e o aceite), o mínimo
    de 3 perguntas, conectar o WhatsApp e, só no pagar, o CPF ou CNPJ e o endereço;
  - **Q-CP-2:** só o código no e-mail no começo; a entrada pelo Google vem num PR depois do CP-5, com a Política;
  - **Q-CP-3:** o cadastro que parou antes de criar a conta é apagado 30 dias depois do último contato da retomada; a
    Política muda junto, no CP-3;
  - **Q-CP-4:** o teste continua sem cartão;
  - **Q-CP-5:** a primeira resposta real é a primeira conversa com paciente respondida pela assistente, fora os números
    da própria clínica;
  - **Q-CP-6:** as duas bases na Política: a dos procedimentos preliminares do contrato para quem começou o cadastro e o
    legítimo interesse para o teste ao vivo e o pedido de demonstração, com o teste de balanceamento em `docs/lgpd/`
    (CP-6).
- **Por quê:** pedir pouco no começo e o mínimo necessário em cada momento (LGPD, art. 6º, III); um serviço de terceiro
  a menos até o fluxo novo estar medido.
- **Descartado:** o Google já no CP-2; os 12 meses da DEC-259 para o cadastro que nem criou a conta; o cartão no teste.
- **Situação:** vigente; os PRs seguem a ordem do plano. O CP-1 saiu, e o Jean aprovou as fotos e as Q-CP1-1 a Q-CP1-7
  em 05/12/2026 (DEC-270); o CP-2 segue.
  Substitui em parte a DEC-259 (o prazo do cadastro parado antes da conta, quando o CP-3 entrar).
- **Código antigo:** —
- **Origem:** J-92 da #167, respondida pelo Jean em 05/12/2026.
- **Mapa:** [jornadas](mapa/jornadas.md), [clientes](mapa/clientes.md)

### DEC-266
**O chat da Maria no site, no lugar do Chatwoot (o passo 15 do plano da Maria)**
- **Data:** 05/12/2026.
- **Contexto:** o passo 15 do `docs/planos/maria-funcionaria.md` do `marialuisa-sistema` (seções 7.3, 8 e 11.4; ADR
  0014): o chat do site sai do Chatwoot e passa à Maria, que responde no WhatsApp; os dois convivem 2 semanas e o
  Chatwoot sai no passo 16. O fluxo, o encaixe, a pesquisa e a prancheta estão em
  [`docs/front/chat-maria.md`](front/chat-maria.md), aprovados pelo Jean em 05/12/2026 com todas as sugestões (J-93 da
  #167).
- **Decisão:**
  - **a janela:** um botão só, no canto de hoje, em todas as páginas de venda e de cadastro do site (o contratar, o
    onboarding e o conectar com a janela na própria página); ela diz no começo que a Maria é uma IA e que a resposta
    chega no WhatsApp; pede a dúvida, o nome, o WhatsApp e a caixa da DEC-259, aqui obrigatória; nada é guardado no
    navegador;
  - **a conversa é no WhatsApp** (o navegador nunca chama a Maria): o novo workflow 45 grava o pedido do chat com a
    prova da caixa e o `chat.iniciado` na `maria_saida`, na mesma transação, e o 44 entrega; nenhum campo novo na API; o
    pedido de uma pessoa é uma dúvida como as outras;
  - **a reserva:** com o `chat.iniciado` fora da `maria_eventos`, ou um esperando há mais de 10 minutos, a janela manda
    a dúvida à equipe (Central, Avisos, Vendas); sem internet, "Tentar de novo";
  - **os prazos:** a dúvida e o nome saem quando a Maria recebe (30 dias na reserva); a prova da caixa fica 6 meses;
  - **as 2 semanas:** o Chatwoot sem botão próprio, só no "Abrir o chat da equipe" e no `?suporte=1`; ligar é, nesta
    ordem, o touch point `rxsync.chat` na Maria e depois o SQL que põe o `chat.iniciado` na `maria_eventos`; voltar é
    tirar o `chat.iniciado` da lista;
  - **a Política** diz o pedido do chat e a reserva no mesmo PR que liga a janela.
- **Por quê:** um jeito só de perguntar, a qualquer hora, com a resposta de quem conhece o arquivo oficial; o aviso de
  IA no começo, como pede a regra da Maria de nunca negar; sem script de terceiro no site.
- **Descartado:** a Maria respondendo dentro do site (o navegador chamaria a Maria, contra o ADR 0014); dois botões nas 2
  semanas (NN/g: confunde); guardar a conversa no navegador; a caixa opcional no chat (sem ela, não há resposta).
- **Respostas do Jean** (Q-CM-1 a Q-CM-8, todas as sugestões): "Maria" no título da janela e "a Maria Luísa" na
  Política; a conversa só no WhatsApp, medida nas 2 semanas; "em poucos minutos"; os prazos acima numa Política nova no
  passo 15 (ou na v28, se o passo 11 não tiver entrado); até 3 pedidos por WhatsApp por hora, sem guardar o IP, mais o
  campo-isca, sem captcha de terceiro; até o passo 17, o "Fale com o suporte" da `teste.html` abre a janela e a Maria
  passa ao Jean quem é cliente; a reserva na Central (Avisos, Vendas) com um e-mail sem dado pessoal ao Jean; a Política
  e os Termos sem o botão.
- **Situação:** vigente; o código saiu pela seção 6 do desenho: o `sql/125` (a tabela `chat_pedidos`, a
  `rx_chat_estado`, a `rx_chat_pedido_gravar` com o limite de 3 por WhatsApp por hora, a `rx_chat_atrasados`, o pedido do
  chat como lead na Central, com o código `h-CHAT-NNN`, e os prazos na `rx_limpeza_prazos`), o workflow 45 ("Site - Chat
  da Maria", sem guardar execuções, com o campo-isca), o 44 com o aviso do pedido não entregue em 10 minutos, e no
  `rxsync` a janela (`assets/chat-maria.js`), a CSP e a Política v28 com o pedido do chat. O que fala com a Maria nasce
  desligado: o `chat.iniciado` fica fora da `maria_eventos` até o Jean ligar, num SQL próprio (seção 2.6 do desenho).
  Substituída em parte pela [DEC-291](#dec-291): o SQL próprio é o `sql/144`; saem a caixa obrigatória, a reserva à
  equipe ao abrir a janela (fora do ar, o formulário de contato), o nome "Maria" e o selo na janela e o "Abrir o chat da
  equipe". Substituída em parte pela [DEC-293](#dec-293): o chat não cai mais por um pedido parado há 10 minutos (só
  com 2 há mais de 10 minutos ou 1 há mais de 30, entre os das últimas 2 horas, `sql/145`).
- **Código antigo:** —
- **Origem:** o plano da Maria (passo 15), o pedido do Jean de 04/12/2026 e a J-93 da #167, respondida em 05/12/2026.
- **Mapa:** [site](mapa/site.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md), [central](mapa/central.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-267
**O código dos leads e o teto de e-mails de lead ao Jean**
- **Data:** 05/12/2026.
- **Contexto:** o desenho dos leads aprovado (DEC-264) e o pedido do Jean e do orquestrador de 05/12/2026: "não espere um
  abuso; ponha um teto de e-mails por dia ao Jean, com um resumo quando passar do teto". Hoje, cada pedido de
  demonstração, cadastro começado e teste ao vivo manda um e-mail ao Jean na hora (DEC-261), sem limite: um robô que
  enchesse o formulário encheria a caixa dele.
- **Decisão:**
  - **o banco (`sql/124`):** a tabela `leads_marcas` (o "Já respondi" e o "Encerrar o lead", com quem, quando e o
    "Desfazer"; some com o lead), as funções `rx_leads_fontes()` e `rx_leads()` (um lead por pessoa, juntado pelo
    telefone ou pelo e-mail, com o estado: sem resposta, em conversa ou encerrado; vira cliente sozinho quando o mesmo
    telefone ou e-mail aceita os Termos; a marca vale até a pessoa voltar pelo site, menos "pediu para parar") e a
    `rx_central_leads` (a lista, o lead com a linha do tempo da `maria_saida`, marcar, encerrar e desfazer). A chave
    `tela_leads` nasce ligada. O Hoje ganha os leads sem resposta (atenção depois de 24 horas) no lugar da linha dos
    pedidos de demonstração, e o Crescimento fica com os números e a medição dos leads (o total, os respondidos em 24
    horas, a mediana até a resposta, os que viraram cliente e por origem);
  - **o 04:** as ações `leads`, `lead`, `lead_marcar` e `lead_encerrar` (nível 1; o "Já respondi" sem janela, com
    "Desfazer") e o `desfazer` delas vão à `rx_central_leads`; a IA da Central não as usa;
  - **a Central (`rxsync`):** a seção Leads entre Clientes e Financeiro, na barra do celular e no trilho do iPad, com
    as visões Sem resposta, Em conversa e Encerrados e o lead em `#leads/<id>`; o e-mail do lead leva direto a ele
    (`#leads/w-<telefone>` no pedido e no teste, `#leads/c-<código>` no cadastro);
  - **o teto (chave `leads_email_teto`, 30 por dia, no dia de Brasília):** o 20, o 40 e o 41 perguntam à
    `rx_lead_email_cota` antes de mandar. Até o teto, o e-mail de cada lead; no primeiro que passa, um e-mail só, "Mais
    de 30 leads hoje: os próximos só na Central", com o link para Leads; depois, nada até o dia seguinte. O lead
    continua guardado, na Central e na fila da Maria; o teto é só do e-mail. O aceite dos Termos (o cliente novo) não
    conta e sempre sai.
- **Por quê:** o e-mail é a garantia de que o lead não fica sem resposta (DEC-261), mas não pode virar o canal de um
  abuso; 30 por dia é mais do que o dobro do maior dia até hoje, e a Central mostra todos.
- **Descartado:** esperar um abuso para limitar (o pedido foi o contrário); o teto por tipo de lead (um só é mais simples
  de ler e de mudar); cortar o lead acima do teto (o dado é de uma pessoa de verdade até prova em contrário).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** DEC-264 e o pedido do Jean e do orquestrador de 05/12/2026.
- **Mapa:** [central](mapa/central.md), [banco](mapa/banco.md), [site](mapa/site.md), [clientes](mapa/clientes.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-268
**O prefixo do pedido do chat nas marcas dos leads e o teto geral do chat por hora**
- **Data:** 05/12/2026.
- **Contexto:** duas pendências que ficaram do código do chat da Maria (DEC-266), pedidas pelo orquestrador em
  05/12/2026. (1) A `rx_leads` e a `rx_leads_marcas_limpar` montavam a marca do lead com a primeira letra da fonte
  (`left(fonte,1)`): o pedido do chat (fonte `chat`) ficava `c-CHAT-NNN`, a mesma letra do cadastro, enquanto o endereço
  da Central e o e-mail ao Jean usam `h-CHAT-NNN`. O "Já respondi" funcionava, mas a marca e o endereço tinham nomes
  diferentes para o mesmo lead. (2) O limite do chat era só de 3 pedidos por WhatsApp por hora: um robô que trocasse o
  número a cada pedido passava.
- **Decisão (`sql/126`):**
  - a função `rx_lead_fref(fonte, ref)` é o único lugar da letra de cada fonte: `p` (pedido de demonstração), `t`
    (teste), `h` (chat) e `c` (cadastro); a `rx_leads` e a `rx_leads_marcas_limpar` passam a usá-la, e as marcas
    `c-CHAT-%` já gravadas viram `h-CHAT-%` (o lead continua no mesmo estado);
  - a `rx_chat_pedido_gravar` ganha um teto geral: com 30 pedidos do chat gravados na última hora, o próximo volta
    `ocupado` e não é gravado (uma trava do banco faz a conta valer com dois pedidos ao mesmo tempo); o 45 responde 503,
    e o site mostra "Não consegui enviar. Chegaram muitos pedidos agora", com "Tentar de novo" (sem pedir para conferir a
    internet). O limite de 3 por WhatsApp por hora continua.
- **Por quê:** um nome só por lead evita que uma marca se perca numa mudança futura; 30 por hora é muito mais do que o
  site recebe num dia e ainda segura um robô antes de encher a fila da Maria e a Central.
- **Descartado:** um teto por endereço de IP (o webhook do n8n não guarda o IP do visitante, e guardar seria um dado novo
  na Política); mandar o excesso para a reserva (o robô encheria Vendas no lugar da Maria).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** DEC-266 e o pedido do orquestrador de 05/12/2026.
- **Mapa:** [banco](mapa/banco.md), [site](mapa/site.md), [central](mapa/central.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-269
**O aviso do teto geral do chat ao Jean e o índice da contagem por hora**
- **Data:** 05/12/2026.
- **Contexto:** o teto geral de 30 pedidos do chat por hora (DEC-268) barrava sem ninguém saber: uma pessoa de verdade podia
  receber "Não consegui enviar" sem o Jean ficar sabendo. O orquestrador pediu, em 05/12/2026, que a Maria avise o Jean
  no WhatsApp na hora, como os leads (um aviso por hora no máximo, sem dado pessoal), com um registro na Central, e o
  índice da contagem por hora que a revisão da DEC-268 sugeriu.
- **Decisão (`sql/127`, o 45 e o 02; o Jean, 05/12/2026):**
  - **uma vez por hora:** a linha `45_teto` da `estado_workflows` guarda a última hora (de Brasília) em que o teto avisou;
    só o primeiro "ocupado" de cada hora do relógio volta com `avisar` da `rx_chat_pedido_gravar` (a contagem do teto é a
    da última hora corrida: num ataque que cruza a virada da hora, chegam dois avisos com poucos minutos entre eles); se a
    linha sumir, o primeiro aviso a recria;
  - **a Central e o aparelho, já:** com o `avisar`, o 45 manda ao 02, em Alertas, "Teto do chat da Maria: 30 pedidos na
    última hora (às HHh)…", sem nome, telefone nem dúvida. O 02 grava em Central › Avisos (o tipo `chat_teto`), manda a
    notificação aos aparelhos do Jean e, por ser alerta, o e-mail sem o texto;
  - **não vai ao WhatsApp pela Maria:** o Jean decidiu em 05/12/2026 não abrir a exceção. A Maria só manda ao WhatsApp
    dele o que vem de uma pessoa (um lead, uma pergunta, um pedido); o teto do chat não vem de ninguém e fica só na
    Central, no aparelho e no e-mail. Nada muda no `marialuisa-sistema`;
  - **o índice `chat_pedidos_criado_ix`** (`criado_em`): a contagem da última hora deixa de ler a tabela inteira; sem
    CONCURRENTLY (o arquivo roda numa transação, e a tabela é pequena).
- **Por quê:** o Jean precisa saber na hora quando pessoas de verdade podem estar sendo barradas; uma vez por hora basta
  para agir e não vira enxurrada num ataque. A Central, o aparelho e o e-mail já chegam a ele na hora.
- **Descartado:** um aviso a cada pedido barrado (encheria a Central num ataque); o aviso pela Maria no WhatsApp do Jean
  (pedido do orquestrador em 05/12/2026; o Jean decidiu não abrir a exceção, porque a Maria só manda ao WhatsApp dele o
  que vem de uma pessoa); o WhatsApp da RXSync direto ao Jean (os avisos internos saíram do WhatsApp e do Telegram,
  DEC-179).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** DEC-268, o pedido do orquestrador e a decisão do Jean (o aviso não vai pela Maria), de 05/12/2026.
- **Mapa:** [site](mapa/site.md), [banco](mapa/banco.md), [central](mapa/central.md), [sistema](mapa/sistema.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-270
**As questões do CP-1 do cadastro progressivo, respondidas com as sugestões**
- **Data:** 05/12/2026.
- **Contexto:** o CP-1 (a pesquisa de design e a prancheta, `docs/front/cadastro-progressivo.md`, #344) parou no ok do
  Jean às fotos, com 7 questões (seção 7 de lá). O Jean respondeu todas com as sugestões, em 05/12/2026.
- **Decisão:**
  - **Q-CP1-1:** sem senha na criação, a clínica entra no painel pelo e-mail e pelo código, sem senha, com "Lembrar este
    aparelho" como hoje; criar uma senha fica opcional, numa linha nova em Conta;
  - **Q-CP1-2:** o e-mail leva só o código no começo; o link que confirma sozinho fica para um PR depois, se o código
    pedido e não usado for alto;
  - **Q-CP1-3:** o WhatsApp do D1 é o da clínica (o que a assistente vai atender e o da trava de um teste por número); o
    celular do dono entra em contexto, nos contatos;
  - **Q-CP1-4:** o D1 tem um aceite só (os Termos, o Acordo de Tratamento de Dados do Anexo II e a Política, com a versão
    de cada um na prova do aceite), e a caixa dos e-mails de novidades sai do cadastro e vai para Conta, desmarcada
    (substitui em parte a DEC-183: o lugar da caixa);
  - **Q-CP1-5:** o mínimo (D3) é uma tela com as 3 perguntas;
  - **Q-CP1-6:** quem escolhe o plano e paga antes do fim do teste tem a primeira cobrança no fim dos 7 dias, e o D6 diz a
    data antes do botão;
  - **Q-CP1-7:** o WhatsApp que já fez um teste recebe só "Não deu para começar um teste novo com este WhatsApp", sem
    confirmar que o número é de cliente; o texto final entra no CP-2.
- **Por quê:** as sugestões vieram da pesquisa do CP-1 (seção 4 de lá) e mantêm o fluxo aprovado na DEC-265.
- **Descartado:** a senha obrigatória na criação; o link no primeiro e-mail; uma pergunta por tela no mínimo; a cobrança
  na hora para quem paga antes do fim do teste.
- **Situação:** vigente. Substitui em parte a DEC-183 (a caixa de novidades sai do cadastro e vai para Conta, quando o
  CP-2 entrar).
- **Código antigo:** —
- **Origem:** a resposta do Jean de 05/12/2026, trazida pelo orquestrador.
- **Mapa:** [funcionalidades](mapa/funcionalidades.md), [clientes](mapa/clientes.md)

### DEC-271
**O ajuste fino da Central e do painel: os 29 achados aprovados**
- **Data:** 05/12/2026.
- **Contexto:** o relatório `docs/auditorias/2026-12-05-ajuste-fino.md` (#345) conferiu a Central e o painel contra o
  método e trouxe 29 achados (AF-1 a AF-29), quase todos nome, ordem ou um toque a menos. O Jean aprovou todos como
  sugeridos, em 05/12/2026.
- **Decisão:**
  - **os 29 entram como o relatório sugere**, em PRs pequenos por tela, cada um com o fluxo e o encaixe (o método) e, onde
    um caminho muda (AF-5, AF-7, AF-20, AF-25, o AF-29 se entrar, e os nomes), a lista dos caminhos regravada e o
    `ia_listas.mjs` no mesmo par;
  - ~~**o AF-28 fica como está**~~ (substituído pela DEC-273: o AF-28 entrou, com o "Organizar" ao lado do título);
  - **o AF-1 e o AF-27 só junto com a troca do Asaas para a produção** (#66, o último PR da fila): enquanto o Asaas da
    RXSync segue no sandbox, a etiqueta "ligue só depois do teste no sandbox", a nota das edições de dinheiro e a clínica
    de teste da cobrança continuam valendo; os dois entram no PR do `rxsync` logo depois do Merge da troca;
  - **o AF-29** ("Bloquear horário" ao lado de "Nova consulta") só entra se o uso mostrar o bloqueio toda semana; até lá,
    fica no ⋯, como o relatório condiciona;
  - na ação do servidor `cobranca_teste_definir` (AF-27), nada muda até o Jean decidir.
- **Por quê:** são ajustes sem revolução, que tiram nomes duplicados e toques a mais.
- **Descartado:** aplicar o AF-1 e o AF-27 já (o Asaas segue no sandbox, e os dois textos passariam a mentir).
- **Situação:** vigente (o AF-28, substituído em parte pela DEC-273).
- **Código antigo:** —
- **Origem:** a resposta do Jean de 05/12/2026, trazida pelo orquestrador.
- **Mapa:** [central](mapa/central.md), [funcionalidades](mapa/funcionalidades.md)
### DEC-272
**Só mensagem nova, uma vez cada; 12 horas caladas depois da clínica; sem retomada; o arquivo vai para a equipe**
- **Data:** 05/12/2026.
- **O que aconteceu** (P1, a clínica CLI-904, CLI-904, em 04/12/2026 à noite, depois da volta do WhatsApp): na reconexão, a
  Evolution reentregou ao Chatwoot mensagens antigas, que entraram como novas, com a hora da importação; o workflow 10
  respondeu a elas (inclusive a números que não escreviam havia dias: um robô de banco, uma conta comercial). Respondeu
  também a mesma mensagem 2 e 3 vezes (o 10 não lembrava das mensagens já respondidas, e a reentrega vira outra mensagem
  no Chatwoot), com o "não consigo abrir esse tipo de arquivo" a cada foto. E mandou mensagem, horas depois, a uma pessoa
  com quem a Dra. tinha conversado pelo celular sobre um assunto pessoal: a pausa depois da resposta da clínica era de 2
  horas (e o "Não pausar" desligava), e a retomada automática (`followup_horas`, padrão 3 horas) "voltava ao assunto"
  para marcar. O n8n só guarda as execuções com erro, então não dá para ler mensagem por mensagem; a única execução
  guardada da noite (uma conversa de robô de banco criada no Chatwoot às 22h25 e respondida 9 segundos depois) bate com
  a reentrega.
- **Decisão** (`sql/128`, workflow 10):
  - **só mensagem nova, uma vez cada:** o 10 reserva cada mensagem no banco (`rx_mensagem_reservar`, a caixa + o id da
    mensagem no WhatsApp, `estado_workflows` `10_mensagem`, chave única) e para na segunda chegada da mesma; depois,
    busca na Evolution o carimbo de hora do WhatsApp e não responde mensagem mais velha que 10 minutos, a do próprio
    aparelho nem o menu automático de empresa; sem o carimbo, para só quando a caixa recebe mensagens de 4 conversas ou
    mais em 3 minutos (a reconexão);
  - **12 horas caladas:** quando a clínica responde (pelo celular ou pelo Chatwoot), a assistente fica calada naquela
    conversa por pelo menos 12 horas depois da última mensagem da clínica; o `pausa_humano_horas` só aumenta, e o "Não
    pausar" não vale para isso; devolver uma conversa antes das 12 horas fica para um "Devolver à assistente" por
    conversa no painel (fluxo primeiro);
  - **nunca começa nem retoma conversa:** a retomada automática sai para todas as clínicas (o `followup_horas` fica sem
    efeito); a assistente só responde mensagem nova do paciente;
  - **assunto que não é da clínica:** a IA devolve `[SEM_RESPOSTA]` (assunto pessoal, banco, fornecedor, propaganda,
    robô) e nada sai; nunca oferece consulta a quem não pediu;
  - **foto, PDF, áudio sem fala e arquivo que ela não lê:** sem texto junto, sai só "Recebi, vou deixar para a equipe
    ver.", uma vez por conversa em 24 horas, e abre o "Precisa de você" em Hoje (`rx_arquivo_para_equipe`); com texto
    junto, ou com um texto da pessoa sem resposta nos 10 minutos antes, a IA responde ao texto, sem pedir que a pessoa
    escreva o arquivo; a foto logo antes do texto também abre o chamado; o chamado já aberto na conversa fica como está,
    sem outro aviso. O plano Gestão com a leitura ligada lê a foto e o PDF como antes.
- **Riscos aceitos:** depois de uma reconexão, a Evolution reentrega também as mensagens antigas do aparelho da clínica,
  e a conversa pode ficar 12 horas calada (o erro para o lado seguro); sem o carimbo de hora na Evolution
  (`DATABASE_SAVE_DATA_NEW_MESSAGE`), a defesa contra o histórico é só a rajada; a mensagem de quando o WhatsApp estava
  fora fica sem resposta. As retomadas que já esperavam no n8n na publicação são paradas à mão.
- **Por quê:** a assistente falou com pacientes reais sobre mensagens velhas, repetiu respostas e entrou numa conversa
  pessoal da Dra.; cada trava fecha uma das causas, e o dedupe no banco vale mesmo com execuções em paralelo.
- **Descartado:** confiar só na hora do Chatwoot (na reentrega, ela é a hora da importação); ligar o
  `chatwootImportMessages` (traria o histórico para o Chatwoot como antigo, mas a Evolution ainda reentrega pelo
  `messages.upsert`).
- **Substitui:** a pausa de 2 horas e o "Não pausar" do silêncio humano (o `pausa_humano_horas` no "Verificar silêncio humano" do 10) e a retomada automática da DEC-123
  (a reserva dela segue no 10, sem uso).
- **Situação:** vigente; substituída em parte pela [DEC-307](#dec-307) (07/12/2026): a "conversa" do arquivo é a
  de agora (12 horas sem mensagem abrem outra), e o chamado aberto pelo arquivo junta o motivo do pedido de uma pessoa.
- **Código antigo:** —
- **Origem:** o P1 do Jean de 05/12/2026, pelos prints e por um áudio da clínica CLI-904.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-273
**O ajuste fino do painel no código: os nomes, os filtros da Agenda e o "Organizar" de Pacientes**
- **Data:** 05/12/2026.
- **Contexto:** a DEC-271 aprovou os 29 achados do ajuste fino (`docs/auditorias/2026-12-05-ajuste-fino.md`) e deixou o
  AF-28 "não agora". Em 05/12/2026, o Jean pediu o AF-28 "se fizer sentido agora", deixando a escolha para a sessão.
- **Decisão:** entram no painel, num par de PRs (`rxsync` e este), os achados do painel que só mudam nome, ordem ou um
  toque:
  - **AF-2:** em Assistente › O que ela faz, a chave "Fila de espera" passa a "Lista de espera", e em Agenda › Ajustes da
    agenda › Feriados, "Bloquear feriados" passa a "Não atender em feriados" (o nome do catálogo dos campos);
  - **AF-6:** na lista do que cada plano tem (Conta › Plano e pagamento), "Agenda por médico e perguntas antes de agendar"
    e "Informações extras" (o site segue com a exceção da DEC-198);
  - **AF-9:** os filtros da Agenda no feminino ("Novas", "Próximas", "Passadas", "Canceladas", "Não pagas"), e o "Ver as
    canceladas" sai do ⋯, porque repete o filtro;
  - **AF-19:** na consulta, as legendas "Resumo do paciente" e "Respostas às perguntas antes de agendar";
  - **AF-20:** o título e o botão "Importar a agenda de outro sistema", como na linha que leva até lá;
  - **AF-21:** na ficha do paciente, os botões "Marcar como não contatar" e "Voltar a contatar" (o filtro e a etiqueta
    seguem "Não contatar"; a frase do nível 3 do servidor não muda); "Não contatar" entra no dicionário;
  - **AF-28:** o ⋯ de Pacientes, que tinha um item só, dá lugar a um "Organizar" ao lado do título, sem moldura, como o
    "Ajustes da agenda" da Agenda: o caminho passa a ser Pacientes › Organizar (1 toque a menos para os duplicados e as
    importações de pacientes).
- **Por quê (AF-28):** um ⋯ com um item só é um toque a mais sem nada para escolher; o padrão já existe na Agenda, e a
  lista dos caminhos e as listas das assistentes são gravadas de novo no mesmo par, então o caminho novo não fica sem
  conferência.
- **Fica para depois:** o AF-25 ("Integração e planilhas" como grupo dentro de Ajustes da agenda), que mudava rotas e o
  voltar de 4 telas, saiu num PR próprio (DEC-277); os achados da Central, num lote próprio; o AF-1 e o AF-27 seguem com a troca do Asaas,
  e o AF-29 segue condicionado (DEC-271).
- **Descartado:** manter o ⋯ de Pacientes com um item só.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o pedido do Jean de 05/12/2026 ("o AF-28 se fizer sentido agora"), trazido pelo orquestrador.
- **Mapa:** [`painel-novo.md`](mapa/painel-novo.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-274
**O ajuste fino da Central no código**
- **Data:** 05/12/2026.
- **Contexto:** a DEC-271 aprovou os 29 achados do ajuste fino (`docs/auditorias/2026-12-05-ajuste-fino.md`); a DEC-273
  levou os do painel ao código. Esta leva os da Central, num par de PRs (`rxsync` e este).
- **Decisão:** entram como o relatório sugere:
  - **AF-3:** um nome só, "clínica de teste" (a etiqueta da lista e a da ficha); o filtro "De teste" passa a "Clínicas de
    teste", longe do "Em teste" (teste grátis);
  - **AF-4:** o menu Ações da ficha na ordem do uso: o de todo dia (Editar o cadastro, os três Reenviar, Enviar os dados
    ao e-mail do cadastro), a situação leve, uma linha, os perigosos e, no fim, "É uma clínica de teste" e "Excluir a
    clínica";
  - **AF-5:** toda seção aberta pelo Mais, no celular, tem "‹ Voltar" para o Mais;
  - **AF-7:** "Reenviar o onboarding" só em Ações (a aba Cadastro diz onde fica), com o mesmo nome na chave de Ajustes;
  - **AF-8:** o Registro com os nomes dos botões de hoje ("Acessos ao painel encerrados"; "Endereço do painel reenviado"
    ou "Link de conexão reenviado", pelo detalhe que o banco já grava; na linha do tempo da ficha, que não traz o
    detalhe, fica "Link reenviado"; "Chaves padrão" sem o número do SQL);
  - **AF-10 e AF-11:** os rótulos dos campos que a ficha edita são os do painel, lidos do catálogo
    (`painel/fonte/04_campos_dados.js`) pela chave, na montagem da Central; "Botões dos recursos" passa a "O que ela faz";
  - **AF-12:** "Clara" e "Escura" na linha "Aparência" do Mais; em Ajustes da Central, a Aparência no alto e sem o
    cartão "Sessão";
  - **AF-13, AF-14 e AF-26:** sem os números repetidos em Hoje, na Visão geral da ficha e em Saúde do sistema;
  - **AF-15:** "Definir o endereço" (Avisos de eventos) passa a botão secundário;
  - **AF-16:** as notas e a tela desligada citam a chave pelo nome de Ajustes, e o "Abrir Ajustes" leva à linha dela;
  - **AF-17:** o caminho no alto de Financeiro e de Saúde do sistema começa pelo grupo;
  - **AF-18:** "Receita do mês" também em Métricas (com "MRR" embaixo) e "Dias até ir ao ar" no lugar de "go-live";
  - **AF-22:** os formulários da ficha em uma coluna em qualquer largura;
  - **AF-23:** os filtros de Clientes sem os que estão em zero.
- **Por quê:** os mesmos da DEC-271: o mesmo nome em todo lugar, menos toques e nada repetido.
- **Fica para depois:** o AF-24 (o número de avisos não lidos na barra), que precisava do total na resposta do `inicio`,
  saiu com a DEC-275; o AF-1 e o AF-27 seguem com a troca do Asaas, e o AF-29 segue condicionado (DEC-271).
- **Descartado:** copiar os rótulos do painel à mão na Central (voltariam a divergir).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** a aprovação do Jean de 05/12/2026 (DEC-271).
- **Mapa:** [`central.md`](mapa/central.md).

### DEC-275
**O número de avisos não lidos no botão Avisos**
- **Data:** 05/12/2026.
- **Contexto:** o AF-24 (DEC-271): para saber se há aviso novo, o Jean precisava tocar em Avisos; Hoje já mostra o número
  dele no botão. E, no celular e no iPad em pé, o número da Saúde do sistema só aparecia no menu do computador.
- **Decisão:**
  - a resposta do `inicio` (`rx_central_tela_inicio`, `sql/131`) traz `avisos_nao_lidos`: o total de avisos sem
    "lido", o mesmo que a tela Avisos conta; com a tela Avisos desligada em Ajustes, zero;
  - a Central mostra esse número no botão Avisos (barra, trilho e menu), como já faz com Hoje, e o atualiza quando a
    tela Avisos abre ou marca como lido;
  - o "Mais" (barra e trilho) mostra a soma dos números das seções que ficaram dentro dele (como a Saúde do sistema).
- **Por quê:** o que precisa de ação antes da informação (P2): o Jean sabe que há aviso sem tocar.
- **Descartado:** uma chamada a mais ao servidor só para o número (o `inicio` já roda ao abrir a Central).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** a aprovação do Jean de 05/12/2026 (DEC-271).
- **Mapa:** [`central.md`](mapa/central.md), [`banco.md`](mapa/banco.md).

### DEC-276
**Os Termos v11 e a Política v29: a versão única, sem a retomada**
- **Data:** 05/12/2026.
- **Contexto:** a DEC-262 juntou numa versão só o que a v10, a v11 e a v12 dos Termos mudam (um e-mail de 30 dias e um
  aceite); a DEC-272 tirou a retomada da conversa parada e fixou a pausa de pelo menos 12 horas depois da resposta da
  clínica, e os Termos ainda prometiam a retomada e a pausa de 2 horas, que podia ser desligada. O pedido do Jean de
  05/12/2026 junta também o texto que o plano da Maria guardava para a Política v30 e os Termos v12 (as mensagens dela ao
  responsável pela conta, o PR 17), para ele aprovar uma vez só.
- **Decisão:**
  - **os Termos v11** (`termos/2026-12-v11.html`; a v10 continua publicada, como as anteriores): sai a retomada
    (Definições, 7.9, 10.5, Anexo I e Anexo II, item 2); a pausa depois da resposta da equipe é de 12, 24 ou 48 horas
    (padrão: 12) e não pode ser desligada (Definições, 10.3 e Anexo I); o Anexo I diz o que a assistente responde (só
    mensagem nova, uma vez; nada de mensagem antiga reentregue, do próprio aparelho, automática de empresa nem de assunto
    que não é da clínica; o arquivo que ela não lê recebe só um aviso e vai à equipe); o suporte é pelo WhatsApp de
    atendimento da RXSync, que a assistente da RXSync pode responder primeiro, só para dúvidas de uso (5.2 e Anexo I, a
    v11 do plano); e a nova 5.2.1, as mensagens da assistente da RXSync ao responsável pela conta durante o contrato (a
    v12 do plano), que não substituem as comunicações da 21.4;
  - **a Política v29**: a finalidade nova (as mensagens da assistente ao responsável pela conta, com os dados que a
    RXSync manda a ela; a base é a execução do contrato na implantação, no fim do teste, na conexão e na mensalidade em atraso, e o legítimo interesse no acompanhamento do uso e no pedido de cancelamento), o suporte respondido primeiro por ela e o "pare" que ela
    avisa à RXSync, que deixa de mandar os avisos sem apagar o cadastro (seções 3 e 5);
  - **os números:** a versão única é a **v11** dos Termos e a **v29** da Política, os próximos números (o plano da Maria
    as chamava de v12 e v30, contando com versões no meio que a DEC-262 juntou); o PR 16, que tira o Chatwoot, passa a
    ser a Política v30 (passou a ser a v31, porque a v30 saiu com o CP-3, [DEC-285](#dec-285));
  - **a chave `termos_v11`** (`sql/132`, como a `termos_v10` do `sql/115`): a v11 vale nos contratos novos desde o Merge
    e, para quem já é cliente, 30 dias depois de o Jean ligar a chave, no dia do e-mail às clínicas, em qualquer versão
    anterior; a `termos_v10` não precisa ser ligada; o workflow 04 manda o "ligar_chave" da `termos_v11` à
    `rx_central_termos_v11`;
  - **o site:** todos os links dos Termos (a página inicial, o contratar, o painel, os guias, a Política) passam à v11.
- **Por quê:** os Termos precisam dizer o que o sistema faz de verdade (a retomada saiu e a pausa mudou), e um e-mail e um
  aceite incomodam menos a clínica.
- **Descartado:** publicar como v12 e v30 (deixaria um buraco na numeração e no histórico); uma versão só para a retomada
  e outra para as mensagens da assistente (dois e-mails).
- **Situação:** vigente. As mensagens da assistente ao responsável só saem quando o Jean ligar os eventos do PR 17. A chave `termos_v11` e o e-mail à mão: substituída em parte pela DEC-290.
- **Código antigo:** —
- **Origem:** o pedido do Jean de 05/12/2026, trazido pelo orquestrador (DEC-262, DEC-272).
- **Mapa:** [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md), [`central.md`](mapa/central.md),
  [`funcionalidades.md`](mapa/funcionalidades.md), [`jornadas.md`](mapa/jornadas.md), [`painel.md`](mapa/painel.md).

### DEC-277
**"Integração e planilhas" vira um grupo dentro de Ajustes da agenda (AF-25)**
- **Data:** 05/12/2026.
- **Contexto:** o AF-25 do ajuste fino (DEC-271): a página do Reservio, a do link do sistema da clínica, a da importação
  da agenda e a das importações ficavam no 4º nível (Agenda › Ajustes da agenda › Integração e planilhas › …), uma tela
  a mais que a regra 10, uma exceção anotada no `docs/front/reservio-telas.md`.
- **Decisão:** a tela do meio sai. As 4 linhas ficam num grupo com o título "Integração e planilhas", logo abaixo das
  outras de Ajustes da agenda (como "Assinatura e WhatsApp" na Conta), com o mesmo resumo de cada uma (o Reservio com o
  que há para fazer lá). As 4 telas voltam direto a Ajustes da agenda. Os caminhos escritos não mudam (o título do grupo
  aparece no meio, como em Conta › Assinatura e WhatsApp › WhatsApp da clínica), e o endereço antigo
  `#agenda/horarios/integracao` abre Ajustes da agenda.
- **As assistentes:** a lista dos caminhos foi gravada de novo, e as listas do 06 e do 13 também; o 06 leva os lugares
  novos pela `rx_central_ia_prompt` do `sql/133` (o `sql/130`, já aplicado, não muda).
- **Por quê:** um toque a menos para as 4 telas, sem mudar nenhum caminho citado nos guias, nos e-mails e nas assistentes.
- **Descartado:** levar as 4 linhas para fora de Ajustes da agenda (mudaria os caminhos escritos).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** a aprovação do Jean de 05/12/2026 (DEC-271).
- **Mapa:** [`painel-novo.md`](mapa/painel-novo.md), [`painel.md`](mapa/painel.md), [`central.md`](mapa/central.md).

### DEC-278
**O webhook da pessoa que saiu da Maria: a RXSync para de mandar os avisos dela (`sql/134`, workflow 46)**
- **Data:** 05/12/2026.
- **Contexto:** quando a pessoa responde "pare" à Maria ou o Jean manda esquecê-la, a Maria avisa o negócio de origem
  pelo `pessoa.saiu` (o contrato da seção 3.16 do `docs/fluxo/negocios.md` do marialuisa-sistema, DEC-279 de lá), para
  ele parar de pedir mensagens a ela. A Política v29 (DEC-276) promete que a RXSync deixa de mandar os avisos sobre a
  pessoa, sem apagar o cadastro; faltava o lado da RXSync.
- **Decisão:**
  - o workflow 46 ("Site - Pessoa que saiu da Maria") recebe `POST /webhook/maria/saida` e chama a
    `rx_maria_pessoa_saiu` (`sql/134`), que confere, nesta ordem: a chave do cabeçalho `x-ml-chave` (o banco guarda só o
    SHA-256, em `config_segredos`, `maria_saida_chave_sha256`; 401), o limite de 60 por minuto (429), os campos exatos do
    contrato (`versao` 1, `evento_id` uuid, `tipo`, `ocorrido_em`, `ref_externa`, `pessoa.telefone_hmac` e `dados.motivo`
    `pare` ou `esquecer`; faltando, a mais ou fora do formato, 400 com o nome do campo), o tipo (`pessoa.saiu`; outro,
    403) e o repetido (o mesmo `evento_id` com o mesmo conteúdo, 200 com `duplicado`; com outro, 409); o resto, 202;
  - a pessoa é achada pelo código que a RXSync mandou à Maria (o `CLI-NNN` do cadastro, o número do mini teste ou do
    pedido de demonstração, o `CHAT-NNN`, sem espaço em volta); o código e o código do telefone dela (um HMAC-SHA256 com
    o segredo `maria_bloqueio_segredo`, gerado no próprio banco pelo `sql/134`, que não se desfaz por tentativa sem ele)
    entram na `maria_bloqueados`, para sempre, e o que ainda ia à Maria sobre ela sai da fila no estado próprio `saiu`
    (nem falha nem desistência; o pedido do chat dela ganha a marca do alerta, para não virar o "a Maria não recebeu"); o gatilho `maria_saida_bloqueado` não deixa entrar aviso novo
    dela, de nenhum tipo (os de hoje e os do PR 17); o cadastro não é apagado; o código desconhecido recebe 202 e nada
    muda;
  - o `telefone_hmac` não serve para achar a pessoa (é feito com a chave da Maria, que a RXSync não tem) e não é
    guardado; o telefone também não: só o código dele, pseudonimizado com o segredo do banco;
  - nasce desligado: sem o SHA-256 da chave, tudo recebe 503 (a Maria tenta de novo depois); o Jean liga rodando
    `SELECT rx_maria_saida_chave_nova();` no terminal do Postgres, que guarda só o SHA-256 e devolve a chave uma vez,
    para ele colar na credencial do n8n da Maria; para desligar, apaga a linha `maria_saida_chave_sha256`;
  - o 46 não guarda execuções; os avisos recebidos (só o `evento_id`, o SHA-256 do conteúdo, o código e o motivo) saem em
    90 dias.
- **Por quê:** o "pare" é para sempre e não pode depender de a Maria lembrar sozinha; o bloqueio pelo telefone cobre a
  mesma pessoa que volta por outra entrada (o pedido de demonstração e depois o cadastro). O chat do site não perde a
  pessoa: com o aviso fora da fila, o pedido vai à equipe (a regra do `sql/125`).
- **Descartado:** apagar o cadastro (a Política diz que fica); guardar o HMAC (o contrato diz para nunca guardar junto
  do telefone, e ele não serve à RXSync); responder 404 desligado (o 503 diz o mesmo à Maria e não parece rota errada).
- **Fica para depois:** na ficha do lead da Central, o aviso que saiu da fila pelo "pare" aparece como "a Maria não
  recebeu" (a `rx_central_leads` só conhece o entregue), e a pessoa continua como lead comum em Leads (sem a marca
  `parou`); os dois pedem uma mudança de tela, que passa primeiro pelo fluxo.
- **Situação:** vigente (desligado até o Jean gerar a chave).
- **Código antigo:** —
- **Origem:** o pedido do Jean de 05/12/2026, trazido pelo orquestrador (o item 3).
- **Mapa:** [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md),
  [`camadas.md`](mapa/camadas.md).

### DEC-279
**Os avisos das clínicas clientes à Maria pela fila `maria_saida`, desligados (`sql/135`, o PR 17)**
- **Data:** 05/12/2026.
- **Contexto:** o PR 17 do plano da Maria (`docs/planos/maria-funcionaria.md` do marialuisa-sistema, seção 8.4) leva à
  Maria o que acontece com a clínica cliente, para ela acompanhar o responsável pela conta pelo WhatsApp. Os Termos v11
  (cláusula 5.2.1) e a Política v29 (DEC-276) já dizem que a assistente da RXSync fala com o responsável durante o
  contrato; faltava a RXSync mandar os avisos.
- **Decisão:**
  - 8 tipos novos entram na `maria_saida` na mesma transação em que o dado muda, pelos gatilhos do banco:
    - `onboarding.parado` (o 25 grava `cadastro.parado_aviso`; só nas etapas de implantação, sem go-live): `etapa` e
      `dias_parado`;
    - `teste.acabando` (o 25 grava `cadastro.trial_aviso` com a data; o `painel …` que o 24 grava quando a clínica pede
      para pagar o teste não conta): `termina_em` e `plano`;
    - `whatsapp.caiu` e `whatsapp.voltou` (a vigia do 23 marca a queda real da clínica, com o e-mail a ela, na
      `estado_workflows`: vale a primeira vez que o `avisado` e a marca `clinica` estão ligados, também quando a
      marca chega numa checagem depois; a volta só depois de uma queda avisada): `caiu_em` e `voltou_em`;
    - `cliente.golive` (o 23 grava `cadastro.data_golive`): `golive_em` e `plano`;
    - `cliente.cancelamento` (a exclusão da conta confirmada pelo painel, `conta_exclusoes`): `motivo_escolhido`,
      vazio por enquanto (o painel ainda não pergunta o motivo);
    - `cliente.parou` (uma vez por dia, pelo 44, a `rx_maria_parados`: a clínica no ar há 7 dias ou mais, sem
      mensagens de 7 a 30 dias): `dias_sem_uso`;
    - `cobranca.atrasada` (o 31, no "Gravar aviso de atraso", chama a `rx_maria_cobranca_atrasada`): `dias` e
      `link_pagamento`, só o link oficial do Asaas (outro endereço não entra);
  - a pessoa é sempre o responsável pela conta: o WhatsApp do dono e, sem ele, o telefone do cadastro, nunca o número
    da assistente da clínica nem um paciente; o consentimento vai como os Termos aceitos (a v11 em diante) ou, antes, a
    caixa do WhatsApp; a clínica interna (de teste) e quem saiu da Maria (DEC-278) nunca geram aviso;
  - um aviso por ocorrência: a coluna nova `maria_saida.ocorrencia` (a data, o começo da queda ou o número do pedido de
    cancelamento) entra no índice único com o tipo e o código; os tipos de lead continuam um por código;
  - nasce desligado: nenhum dos 8 tipos entra na chave `maria_eventos`; cada um liga por SQL num PR, quando o touch
    point dele estiver pronto do lado da Maria;
  - o aviso nunca derruba a gravação da clínica (falhou, fica só o aviso no registro do Postgres).
- **Por quê:** o mesmo caminho dos avisos de lead (a fila com reenvio, o 44 e a chave da Maria), sem workflow novo e
  sem mandar nada que a Maria ainda não saiba tratar.
- **Descartado:** um tipo para a pessoa que não é o responsável (a equipe ou a assistente: os Termos falam só do
  responsável); mandar o motivo do cancelamento em texto livre (só o motivo escolhido numa lista, quando o painel
  perguntar).
- **Fica para depois:** a pergunta do motivo no cancelamento do painel (uma mudança de tela, que passa primeiro pelo
  fluxo).
- **Situação:** vigente (desligado até cada tipo entrar na `maria_eventos`).
- **Código antigo:** —
- **Origem:** o pedido do Jean de 05/12/2026, trazido pelo orquestrador (o item 4, o PR 17 do plano da Maria).
- **Mapa:** [`site.md`](mapa/site.md), [`clientes.md`](mapa/clientes.md), [`financeiro.md`](mapa/financeiro.md),
  [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-280
- **Contexto:** o CP-2 do plano do cadastro progressivo (`docs/planos/2026-12-05-cadastro-progressivo.md`, seção 4;
  DEC-263, DEC-265 e DEC-270): o servidor da conta que nasce com 4 coisas, do código no e-mail e do mínimo, antes de a
  página nova (o CP-3, no `rxsync`) existir. O contratar de hoje precisa continuar funcionando até o CP-3 sair.
- **Decisão:**
  - ações novas, ao lado das de hoje (nenhuma muda): no 20, `conta_pedir` e `conta_confirmar`, que vão à `rx_conta`
    (`sql/136`); no 29, `entrar_email` (entrar só com o e-mail e o código) e `conta_minimo` (o mínimo, só o dono, pela
    sessão). O contratar de hoje não manda `acao` e segue pelo caminho antigo; qualquer outra ação continua recusada;
  - **criar a conta, passo 1 (`conta_pedir`):** o nome, o e-mail, o WhatsApp da clínica e o aceite único (os Termos, o
    Anexo II e a Política). Grava o lead como a etapa 1 de hoje ("Lead sem aceite", a caixa do WhatsApp, a campanha e a
    origem sem o que vem depois do `?`), com o mesmo e-mail ao Jean e a mesma fila da Maria, e manda o código de 6
    dígitos só ao e-mail digitado. O código vale 15 minutos e só serve uma vez; o anterior vale até vencer; limites de 1
    por minuto, 5 por hora e 10 por dia por e-mail e 10 por hora por IP. A tabela nova `conta_codigos` guarda só o
    SHA-256 do e-mail e o bcrypt do código, com a prova do aceite, e cada linha sai 90 dias depois;
  - **um teste por WhatsApp (Q-CP1-7, DEC-270):** o número (o DDD e os 8 últimos dígitos, a `rx_tel_chave`) que já
    está num teste, numa clínica que já foi ao ar, num cadastro apagado ou num cliente recebe só "Não deu para começar
    um teste novo com este WhatsApp.", sem dizer de quem é. A conferência vem antes da do e-mail e é igual para qualquer
    e-mail (o que já é cliente também recebe a recusa), e a recusa fica gravada sem código, para contar nos limites por
    e-mail e por IP;
  - **o e-mail que já tem conta** recebe a mesma resposta na página (ninguém descobre pela tela se um e-mail é cliente),
    e o e-mail que sai diz que ele já tem cadastro e mostra onde entrar, sem código. O caminho faz o mesmo bcrypt do
    código (de enfeite) e, se o Resend falhar, dá a mesma mensagem do e-mail com código;
  - **criar a conta, passo 2 (`conta_confirmar`):** com o código certo, a conta nasce "Em teste", modalidade teste,
    sem plano e sem valores (o Gestão liberado pela `rx_recursos`, DEC-166), com o aceite gravado no cadastro (a versão,
    a hora, o IP e o navegador) e em `aceites_documentos` (os Termos, o DPA e a Política, contexto `cadastro_conta`), o
    dono do painel, a chave interna e a sessão já aberta (com o "Lembrar este aparelho", se pedido). Saem o comprovante
    à clínica, o "Cadastro concluído" ao Jean e o aviso interno, sem dado pessoal. 5 códigos errados perdem o código; 10
    errados do mesmo IP em 15 minutos bloqueiam o IP por 15 minutos;
  - **sem senha (Q-CP1-1, DEC-270):** a conta nasce sem senha, e o `entrar_email` manda o código de entrar ao e-mail do
    banco (o dono nasce pela `rx_painel_dono`, como no "criar a senha"); o e-mail sem painel recebe uma resposta com as
    mesmas chaves (`ok`, `desafio` e `mensagem`, sem o `primeira`); o "Lembrar este aparelho" deixa de exigir senha, e
    os textos que mandavam entrar "com o e-mail e a senha" ficam neutros; quem tem senha continua entrando como hoje;
  - **o faturamento sai do aceite:** a conta nasce sem CPF ou CNPJ, razão social nem endereço de cobrança; eles entram no
    pagar (o CP-4). O contratar de hoje continua pedindo, até o CP-3;
  - **o mínimo (`conta_minimo`, só a conta que nasceu pelo `conta_confirmar`, marcada pelo aceite com o contexto
    `cadastro_conta`, "Em teste" com o onboarding "Minimo" ou já "Em implantação"; a conta do contratar de hoje segue
    pelo 21 e pelo 22):** o nome da clínica, o que atende, o endereço e os horários (por dia, no formato do
    onboarding, ou em texto) gravam o que o 22 grava no fim do onboarding: o conteúdo, a grade, o número do WhatsApp (o
    da conta), a instância e o token da conexão (a grade recomeça do que veio, e só o texto dos horários a deixa vazia);
    a conta passa a "Em implantação", e o 23 faz o go-live quando o WhatsApp
    conectar, como hoje. A conta nova nasce com o `onboarding_status` "Minimo", e o 21 não manda o formulário longo a
    ela;
  - o 20 deixa de guardar as execuções com erro (o código passa pelos nós).
- **Por quê:** o caminho mais conservador: tudo o que é novo fica atrás de ações novas que a página de hoje não chama, e
  a conta nova cai nos mesmos estados que o 21, o 22, o 23 e o 25 já conhecem, sem mexer neles; o lead continua
  nascendo no primeiro passo, para a retomada, o e-mail ao Jean e a Maria valerem do mesmo jeito.
- **Descartado:** criar a conta já no `conta_pedir` (sem o código, qualquer um criaria conta com o e-mail de outro);
  dizer na tela que o e-mail já tem conta (contaria a qualquer um quem é cliente, #70); a senha na criação (DEC-270);
  um status novo para a conta sem o mínimo (os workflows de hoje não o conheceriam).
- **Questões para o Jean, respondidas em 05/12/2026 com as sugestões (DEC-281)** (o código já seguia a sugestão de
  cada uma):
  - Q-CP2-1: a versão da Política aceita vem da página (o banco não guarda a versão vigente da Política, só a dos
    Termos). Sugestão: fica assim, e uma chave da Política vigente entra junto com a próxima versão dela;
  - Q-CP2-2: o aceite do DPA (o Anexo II) é gravado com a versão dos Termos, porque ele é parte deles. Sugestão: fica;
  - Q-CP2-3: o mínimo não marca a aprovação do conteúdo da assistente (a do responsável técnico, cláusula 9.2 dos
    Termos); o go-live segue a regra de hoje. Sugestão: a aprovação entra no CP-5, como um pedido do painel antes do
    go-live;
  - Q-CP2-4: a conta que chegar ao fim do teste sem plano (se o CP-4 ainda não tiver saído) é tratada como Essencial pela
    `rx_plano`, como hoje com o plano vazio. Sugestão: o CP-4 sai antes de o CP-3 ir ao ar;
  - Q-CP2-5: a pessoa da equipe convidada que ainda não criou a senha entra pelo convite, como hoje (não pelo
    `entrar_email`). Sugestão: fica;
  - Q-CP2-6: o WhatsApp é digitado sem conferência, então o número de um terceiro, digitado por engano ou de propósito,
    pode bloquear o teste da clínica dona dele. Sugestão: contar só o número que conectou (o go-live) ou liberar o
    número quando o cadastro anterior nunca conectou;
  - Q-CP2-7: a conta com os dados apagados (`expurgo_em`) recebe o e-mail "já tem cadastro, entre no painel", mas o
    painel dela está fechado. Sugestão: decidir junto com a DEC-121 (a clínica que volta recomeça limpa) e ajustar o
    texto desse caso;
  - Q-CP2-8: a Política precisa dizer que o IP fica 90 dias na `conta_codigos` e que o aceite guarda o IP e o
    navegador. Sugestão: entra no CP-3, junto com a Política do cadastro parado.
- **Situação:** vigente (as ações novas só são chamadas quando o CP-3 sair). O número do WhatsApp no mínimo (o da conta) e o teste
  grátis contado só pelo número do criar a conta: substituída em parte pela [DEC-310](#dec-310) (o número que atende é
  escolhido no "Conectar o WhatsApp" e conta para o teste).
- **Código antigo:** —
- **Origem:** o plano do cadastro progressivo aprovado pelo Jean em 05/12/2026 (DEC-265) e as respostas das Q-CP1
  (DEC-270), trazidos pelo orquestrador (o CP-2).
- **Mapa:** [`clientes.md`](mapa/clientes.md), [`jornadas.md`](mapa/jornadas.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-281
- **Contexto:** as respostas do Jean de 05/12/2026 (22h17, "ok em tudo") às questões do SEO (`rxsync` #184), dos guias
  13 a 16 (#383) e do CP-2 (DEC-280), e o pedido dele para as clínicas que já estão no meio do cadastro antigo.
- **Decisão:**
  - busca: as páginas de uso (o painel, a Central, o contratar, o conectar, o onboarding, a exclusão da conta e o teste)
    continuam fora do índice (`robots.txt`); os Termos ganham o endereço fixo `/termos/`, a cópia indexável da versão
    mais nova (`scripts/termos_fixo.mjs`; as versões numeradas seguem no ar com noindex, porque o contrato cita a versão
    aceita); entra a página `/precos/`, no padrão do site, com os preços da tabela `precos` (a busca "rxsync preço");
  - guias: lembrete e confirmação ficam em dois guias; os guias 13 a 16 foram publicados, com os links do Planalto
    conferidos (`rxsync` #189);
  - cadastro progressivo: as Q-CP2-1 a Q-CP2-8 ficam com as sugestões (DEC-280); o IP de 90 dias da `conta_codigos` e o
    IP e o navegador do aceite entram na Política no CP-3; o CP-4 sai antes de o CP-3 ir ao ar;
  - quem já começou pelo cadastro antigo (há clínicas de verdade no `conectar.html` e no `onboarding.html`) segue por
    ele até o CP-5; o CP-5 diz com todas as letras, e prova com um teste, que essas clínicas continuam de onde pararam,
    sem dar de novo o que já deram e sem perder nada; a retomada (CP-6) trata essas clínicas primeiro.
- **Descartado:** um guia só para lembrete e confirmação (são buscas diferentes); redirecionar as versões numeradas dos
  Termos para o `/termos/` (cada contrato cita a sua versão); mudar o caminho das clínicas no meio do cadastro antes do
  CP-5.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** as respostas do Jean de 05/12/2026, trazidas pelo orquestrador.
- **Mapa:** [`site.md`](mapa/site.md); o plano [`2026-12-05-cadastro-progressivo.md`](planos/2026-12-05-cadastro-progressivo.md);
  os guias em [`front/guias.md`](front/guias.md).

### DEC-282
**A assistente das clínicas como uma recepcionista: o arquivo sem limitação, a apresentação uma vez, balões e sem
pergunta repetida; a retomada sai do 10**
- **Data:** 06/12/2026.
- **Contexto:** três pedidos do Jean de 05/12/2026, trazidos pelo orquestrador: (1) a assistente dizia que não
  conseguia abrir o arquivo, o PDF, a foto ou o áudio ("mostra incapacidade"); (2) estava fria e repetitiva (num print,
  a mesma pergunta "presencial ou telemedicina?" 3 vezes); (3) a apresentação dizia "atendimento automatizado". O
  prompt exigia "não devolver a palavra sem uma pergunta que avance", o que empurrava a IA a perguntar de novo quando
  não tinha o que dizer. A pesquisa (ADR 0004) está em [`docs/front/rubia-naturalidade.md`](front/rubia-naturalidade.md).
- **Decisão** (workflow 10; sem SQL, porque o prompt não mora no banco):
  - **arquivo:** o "Recebi" fixo da DEC-272 passa a "Recebi, obrigada!"; no primeiro contato (a conversa sem nenhuma
    resposta), o arquivo sem texto vai para a IA, que se apresenta e agradece; os recados dos arquivos para a IA (foto,
    PDF, áudio sem fala, vídeo, figurinha, o documento ilegível do Gestão) pedem que ela agradeça curto e siga a
    conversa, nunca dizendo que não consegue abrir, ler, ver ou ouvir; o "Precisam de você" em Hoje continua como na
    DEC-272;
  - **apresentação:** uma vez, curta, na primeira resposta, a partir da saudação do cadastro, com o nome e o tom da
    clínica, sem "automatizado", "robô" nem "sistema"; o "Recebi" fixo não conta como apresentação; depois, nunca mais;
    se perguntarem se é robô ou pessoa, diz que é a assistente virtual da clínica (nunca nega ser IA);
  - **naturalidade:** a seção "COMO VOCÊ ESCREVE" do prompt (de 1 a 3 mensagens curtas separadas por linha em branco,
    reagir primeiro, uma pergunta por resposta, nunca repetir pergunta feita ou respondida, variar, sem "Claro!" nem
    "Fico à disposição", emoji só se o tom da clínica usar, sem promessa), a última pergunta feita à pessoa no prompt
    ("Montar"), a abertura que aceita "como posso ajudar?" quando a pessoa só cumprimentou, e a regra "devolver a
    palavra sem uma pergunta que avance" trocada por "fazer de novo uma pergunta já feita ou respondida, ou mais de uma
    pergunta";
  - **conferência no código** (nó "Preparar a resposta"): tira a frase de incapacidade, a apresentação depois da
    primeira resposta, o "Claro!" do começo e o "Fico à disposição"; a pergunta que repete uma das últimas 4 mensagens
    que saíram para a pessoa (a mesma frase ou 70% das palavras em comum) faz o 10 pedir outra resposta à IA uma vez
    ("Pedir outra resposta"), só quando a IA não usou ferramenta; senão, a pergunta repetida sai, e, se nada sobrar,
    nada sai;
  - **a urgência e a barreira clínica primeiro** (revisão independente): se a IA acionou a equipe por urgência, ou a
    resposta é o texto de urgência da clínica ou fala em 192, SAMU, pronto-socorro ou emergência, nenhum filtro mexe na
    resposta; a incapacidade sai só como oração, e a oração com a barreira clínica ou a urgência (médico, profissional,
    consulta, avaliar) fica;
  - **"é uma pessoa?":** a apresentação só sai quando é a saudação repetida no começo ("Oi! Aqui é a ..., assistente
    virtual ..."), nunca quando responde se ela é pessoa, robô ou IA, nem quando a pessoa perguntou isso (pessoa, gente,
    atendente, humano, de verdade, real, robô, IA, "quem está falando?"); o "automatizado" sai só do que a IA escreveu,
    nunca do que veio da saudação da clínica (DEC-157, substituída em parte);
  - **com ferramenta, nunca vazio:** se a IA usou uma ferramenta (uma consulta marcada) e a resposta ficou vazia depois
    dos filtros, sai "Certo!", para a resposta e o link de pagamento saírem;
  - **balões:** a resposta sai em até 3 balões, um de cada vez e em ordem ("Passar um balão por vez", um laço de um item,
    com "Esperar entre os balões" de 2 segundos depois de cada envio); se um envio falha, a execução para e o 01 avisa,
    como antes; o "Juntar os balões" deixa um item só, para a franquia contar uma resposta e o link de pagamento sair
    uma vez;
  - **a retomada sai do 10:** os nós "Follow-up ligado?", "Esperar retorno", "Reler conversa", "Reler conta",
    "Precisa de follow-up?", "Dentro da janela?", "Esperar abertura da janela", "Reler cadastro", "Já agendou?", "Sem
    agendamento?", "Reservar retomada", "Retomada reservada?", "Redigir follow-up", "Modelo OpenAI (follow-up)",
    "Validar follow-up", "Reler antes da retomada", "Ainda sem resposta?", "Enviar follow-up" e "Registrar uso
    (retomada)" saíram; a assistente nunca puxa conversa sozinha (DEC-272). A `rx_retomada_reservar` (`sql/054`) fica no
    banco, sem uso, e o `followup_horas` não tem efeito.
- **Riscos aceitos:** a pergunta repetida que era a resposta inteira, na segunda vez, não sai (a pessoa escreve de
  novo); uma pergunta legítima parecida com a anterior também é reescrita; os balões saem mesmo se a pessoa escrever no
  meio (a execução seguinte responde a ela); pedir outra resposta custa uma chamada a mais à OpenAI, só nesse caso.
- **Por quê:** a recepção de verdade agradece o papel e segue; a transparência de ser IA fica, mas sem aviso de texto
  pronto (a pesquisa mostra que o aviso curto basta e que o texto jurídico não gera confiança); repetir a pergunta é o
  que mais faz a conversa parecer de robô, e o prompt sozinho não segurava.
- **Descartado:** pedir outra resposta também quando a IA usou ferramenta (poderia marcar duas vezes); o "digitando..."
  entre os balões (o Chatwoot não repassa ao WhatsApp pela Evolution); um SQL (o prompt mora no workflow); os lotes do
  próprio nó HTTP (não esperam a resposta do balão anterior, então a ordem não é garantida).
- **Substitui em parte:** a [DEC-157](#dec-157) (o "um atendimento automatizado e não uma pessoa" do prompt).
- **Questões para o Jean, respondidas em 06/12/2026 com as sugestões (DEC-284)** (o código já seguia a sugestão):
  - Q-RN-1: quando a pergunta repetida era a resposta inteira, na segunda vez, nada sai. Sugestão: fica assim; se
    aparecer nos registros, abrir o "Precisam de você" nesse caso;
  - Q-RN-2: 2 segundos entre os balões, sem o "digitando...". Sugestão: fica assim;
  - Q-RN-3: os Termos (Cláusula 6.3(ii)) falam em "assistente virtual não humano na primeira interação", e a pesquisa
    (Ellis et al., JAMA Network Open, 2024) mostra que 33,9% dos pacientes não entendem que a "assistente virtual" é um
    programa. Sugestão: ficar com "assistente virtual", como o Jean pediu, e, se ele quiser, acrescentar "(uma IA)" na
    apresentação (o "(uma IA)" foi descartado na DEC-284).
- **Situação:** vigente; substituída em parte pela [DEC-307](#dec-307) (07/12/2026): a apresentação vai na primeira
  resposta de cada conversa (o primeiro contato ou 12 horas sem mensagem, calculado no fluxo), sem o "reagir primeiro"
  com "Entendi", e a conferência da repetição vale também para a frase.
- **Código antigo:** —
- **Origem:** os pedidos do Jean de 05/12/2026, trazidos pelo orquestrador.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md), [`jornadas.md`](mapa/jornadas.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md). A FAQ: `maria/conhecimento.md` (R-019), com a cópia no `rxsync`
  (`scripts/faq.json`).

### DEC-283
- **Contexto:** o CP-4 do plano do cadastro progressivo (`docs/planos/2026-12-05-cadastro-progressivo.md`, seção 9; o
  desenho D6 de `docs/front/cadastro-progressivo.md`, aprovado na DEC-270). A conta que nasce pela DEC-280 fica "Em
  teste" sem plano e sem os dados da cobrança, e precisa de um lugar para escolher o plano e pagar. Decisão do Jean: o
  CP-4 sai antes do CP-3, para a Q-CP2-4 não chegar a valer.
- **Decisão:**
  - **onde:** Conta › Plano e pagamento › "Escolher o plano" (o D6, uma página, uma ação principal "Ir para o
    pagamento"). O botão aparece só na conta em teste sem plano e já no ar; antes do go-live, a página diz que o plano
    é escolhido depois de a assistente entrar no ar (o teste começa nesse dia). De Hoje até o pagar são 2 toques, como
    no desenho;
  - **o que pede:** o plano (Essencial ou Gestão Inteligente), o ciclo (mensal, anual em 12x ou anual à vista, os
    mesmos do contratar de hoje), o CPF ou CNPJ de quem paga (com o dígito conferido), o nome de quem paga (com o
    CNPJ, a razão social), o CEP, o endereço, o número e o complemento, e a Implantação completa (opcional). O CNPJ e o
    CEP são consultados na BrasilAPI pelo navegador, como no contratar de hoje, e preenchem a razão social e o
    endereço; se a consulta falhar, a pessoa digita;
  - **quem grava:** a ação nova `assinatura_escolher_plano` do 24 vai à `rx_conta_pagar` (`sql/137`), que confere de
    novo tudo pela sessão: só o dono, só a conta em teste sem plano, nem paga, nem cancelada, nem suspensa, sem pedido
    de pagamento em andamento, já no ar e até 15 dias depois do fim do teste. O valor vem só da tabela `precos`
    (`rx_precos`), nunca da página; os documentos e o CEP ficam só com dígitos. Grava o plano, o valor, a Implantação,
    o ciclo, o documento, o nome, o endereço de cobrança e o `trial_aviso` do "pagar o teste";
  - **a cobrança:** o mesmo pedido ao 30 (`/cobrar-agora`) do "pagar o teste" de hoje, sem mudar o 30, o 31 nem o
    21/22: o primeiro vencimento é o último dia do teste (ou daqui a 2 dias, se ele já passou), com a Implantação junto,
    e o link vai ao e-mail da conta;
  - **o 25:** na conta sem plano, o aviso de 2 dias antes e o e-mail do fim do teste mandam escolher o plano no painel,
    sem o resumo do plano nem o "link de pagamento"; a conta com plano recebe o mesmo texto de antes;
  - **as assistentes (o 06 e o 13)** conhecem o lugar novo, pela lista dos caminhos gravada de novo (o 06 pela
    `rx_central_ia_prompt`, copiada do `sql/133` para o `sql/137`);
  - **o "Mudar de plano" e o "pagar o teste" de hoje** recusam a conta sem plano e apontam para "Escolher o plano";
  - **o caminho de hoje não muda:** o contratar (o faturamento no aceite), o `conectar.html`, o `onboarding.html`, o
    "pagar o teste" e o "Mudar de plano" da conta com plano seguem iguais, com cenários que provam isso.
- **Por quê:** reaproveita a cobrança que já existe (o 30 decide o vencimento e cria o cliente e a assinatura no Asaas),
  sem uma segunda lógica de cobrança; o banco confere tudo de novo, para a página não decidir preço nem dono.
- **Descartado:** cobrar já no dia seguinte ao fim do teste (o 30 vence no último dia, e mudar isso mexeria no contratar
  de hoje); deixar escolher o plano antes do go-live (sem o `trial_fim`, o 30 cobraria em 2 dias); só dois ciclos,
  como na prancheta (o contratar de hoje tem três).
- **Questões para o Jean, respondidas em 06/12/2026 com as sugestões (DEC-284)** (o código já seguia a sugestão de cada uma):
  - Q-CP4-1: a prancheta mostra a primeira cobrança "no dia seguinte ao fim do teste"; o 30 vence no último dia do
    teste. Sugestão: fica o último dia, como no contratar de hoje;
  - Q-CP4-2: o plano só pode ser escolhido depois do go-live. Sugestão: fica (o teste de 7 dias começa no go-live);
  - Q-CP4-3: três ciclos (mensal, anual em 12x e anual à vista), não dois. Sugestão: fica, como no contratar;
  - Q-CP4-4: o e-mail do go-live (o 23) diz que o link de pagamento chega por e-mail; na conta sem plano, ele chega
    depois de "Escolher o plano". Sugestão: ajustar o texto no CP-5, com os pedidos do painel;
  - Q-CP4-5: a Política precisa dizer que o CPF ou CNPJ, o nome e o endereço de quem paga entram pelo painel, e que o
    painel consulta a BrasilAPI. Sugestão: entra no CP-3, junto com a Q-CP2-8.
- **Situação:** vigente. A Q-CP2-4 (DEC-280) deixa de valer quando a conta sem plano escolher o plano; a que não
  escolher segue tratada como Essencial pela `rx_plano` e pausada no fim do teste, como hoje.
- **Código antigo:** —
- **Origem:** o plano do cadastro progressivo (DEC-265), o desenho D6 (DEC-270) e a decisão do Jean de fazer o CP-4
  antes do CP-3, trazidos pelo orquestrador (o CP-4).
- **Mapa:** [`painel-novo.md`](mapa/painel-novo.md), [`painel.md`](mapa/painel.md), [`financeiro.md`](mapa/financeiro.md),
  [`clientes.md`](mapa/clientes.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-284
- **Contexto:** as respostas do Jean de 06/12/2026, trazidas pelo orquestrador, às questões da assistente das clínicas
  ([DEC-282](#dec-282)) e do pagar do cadastro progressivo ([DEC-283](#dec-283)).
- **Decisão:** todas ficam com as sugestões, que o código já seguia:
  - Q-RN-1: quando a pergunta repetida era a resposta inteira, na segunda vez nada sai; se isso aparecer nos registros,
    o caso passa a abrir o "Precisam de você";
  - Q-RN-2: 2 segundos entre os balões, sem o "digitando...";
  - Q-RN-3: a apresentação continua com "assistente virtual", como o Jean pediu, sem o "(uma IA)"; os Termos
    (Cláusula 6.3(ii)) não mudam;
  - Q-CP4-1: a primeira cobrança vence no último dia do teste, como no contratar de hoje;
  - Q-CP4-2: o plano só é escolhido depois do go-live;
  - Q-CP4-3: três ciclos (mensal, anual em 12x e anual à vista);
  - Q-CP4-4: o texto do e-mail do go-live (o 23) para a conta sem plano é ajustado no CP-5, com os pedidos do painel;
  - Q-CP4-5: a Política passa a dizer que o CPF ou CNPJ, o nome e o endereço de quem paga entram pelo painel e que o
    painel consulta a BrasilAPI; entra no CP-3, junto com a Q-CP2-8 (o IP de 90 dias, [DEC-281](#dec-281)).
- **Descartado:** acrescentar "(uma IA)" na apresentação; cobrar no dia seguinte ao fim do teste; escolher o plano antes
  do go-live; só dois ciclos.
- **Situação:** vigente; substituída em parte pela [DEC-307](#dec-307) (07/12/2026): na Q-RN-1, com a equipe acionada
  ou o pedido com a equipe, sai uma variação curta em vez de nada; o "Certo!" com ferramenta varia.
- **Código antigo:** —
- **Origem:** as respostas do Jean de 06/12/2026, trazidas pelo orquestrador.
- **Mapa:** a assistente em [`front/rubia-naturalidade.md`](front/rubia-naturalidade.md); o plano
  [`2026-12-05-cadastro-progressivo.md`](planos/2026-12-05-cadastro-progressivo.md) e o desenho
  [`front/cadastro-progressivo.md`](front/cadastro-progressivo.md).

### DEC-285
- **Contexto:** o CP-3 do plano do cadastro progressivo (`docs/planos/2026-12-05-cadastro-progressivo.md`, seção 9; os
  desenhos D1 a D4 de `docs/front/cadastro-progressivo.md`, aprovados na DEC-270). O servidor do criar a conta, do
  mínimo e da entrada só com o código saiu na DEC-280, e o pagar, na DEC-283; faltavam as telas e a Política.
- **Decisão:**
  - **o contratar só cria a conta** (`rxsync`, `contratar.html`, molde F): o D1 "Comece os 7 dias grátis" pede o
    nome, o e-mail, o WhatsApp da clínica, o aceite único dos Termos v11 (com o Anexo II) e da Política v30 e a caixa do
    WhatsApp (DEC-259), com a ação principal **"Criar a conta"** (o `conta_pedir` do 20); o D2 pede o código de 6
    dígitos (o `conta_confirmar`), com "Reenviar" depois da espera que o servidor manda e "Corrigir o e-mail". Com o
    código certo, a sessão do painel fica só na aba e o `/painel/` abre. O WhatsApp que já fez o teste mostra "Este
    número já tem uma conta", com "Entrar na conta" e "‹ Usar outro número". Sem plano, preço, CPF, CNPJ, endereço,
    Termos num quadro nem pagamento: isso fica em Conta › Plano e pagamento (DEC-283). O Google Analytics recebe o
    `begin_checkout` sem valor e o `sign_up` com o método `codigo_email`, só depois do "Aceitar";
  - **o plano sai dos links:** os botões do site, dos guias, da página de preços e das páginas de anúncio e do painel
    levam ao `contratar.html` sem `?plano=` nem `?ciclo=` (o `verificar_site.mjs` acusa o link com o plano);
  - **o primeiro acesso do painel:** o dono da conta criada pelo contratar, antes do go-live, vê só o passo que falta,
    sem o resto do painel e com "Sair" no topo: o D3 **"Sobre a clínica"** (o nome, o que atende, o endereço ou "Atendo
    só online" e os horários por dia; o `conta_minimo` do 29) e o D4 **"Conectar o WhatsApp"** (no celular, o código de
    8 letras e números com **"Copiar o código"**; no computador, o código QR; **"Pedir um código novo"** quando não
    conectou; **"Preciso de ajuda"**; com o WhatsApp conectado, "A assistente está no ar" e "Ir para o painel"). O
    passo vem do servidor: a `rx_painel_primeiro` (`sql/138`) responde `clinica`, `whatsapp` ou vazio no
    `primeiro_acesso` do `termos_estado`, só para a conta com o aceite do criar a conta (`cadastro_conta`) e sem
    go-live. A equipe, a conta do caminho anterior e a conta já no ar entram no painel de sempre;
  - **a entrada só com o código** (o `entrar_email` da DEC-280) ganha o link "Entrar só com um código no e-mail" na
    entrada do painel;
  - **a Política vigente no banco** (a Q-CP2-1): a `rx_politica_vigente` (`sql/138`) diz a versão (a v30) e as aceitas
    (a v29 e a v30); a `rx_conta_pedir` grava a vigente quando a página manda uma versão que não está na lista;
  - **a Política v30** (vigente a partir de 06/12/2026): a conta pelo código no e-mail, sem senha e sem plano, com o
    aceite único guardado com a data, a hora, o IP, o navegador e a versão; o IP de quem pede o código, 90 dias com o
    pedido (a Q-CP2-8, DEC-281); o CPF ou CNPJ, o nome e o endereço de quem paga pelo painel, com a BrasilAPI no painel
    (a Q-CP4-5, DEC-284); o cadastro iniciado antes da conta guardado até 30 dias depois do último contato da retomada
    ou, sem esse contato, até 12 meses (a Q-CP-3); a sessão que o contratar abre fica só na aba; o painel abre com o
    e-mail e a senha confirmados por um código ou só com um código de uso único no e-mail, e a conta criada pelo
    contratar não tem senha (seções de armazenamento e de segurança);
  - **o dicionário** ganha "Criar a conta", "Sobre a clínica", "Conectar o WhatsApp", "Copiar o código", "Pedir um
    código novo" e "Preciso de ajuda" (`mapa/painel-novo.md`, seção 2), e a lista dos caminhos foi gravada de novo;
  - **o pedido do código sai em 90 dias todo dia:** a `rx_limpeza_prazos` (`sql/138`, copiada do `sql/125`) chama a
    `rx_conta_limpar` pelo 03, como a Política v30 diz, mesmo sem pedidos novos;
  - **os textos que citavam o contratar anterior:** o `maria/conhecimento.md` (o link oficial e a R-022: a conta pelo
    código no e-mail, sem plano) e as notas do workflow 30 (o "Cobrar agora" e o link de pagamento, que só uma página
    antiga aberta ainda chama);
  - **não mudam:** a lógica dos workflows do n8n (o 20, o 23 e o 29 já tinham as ações; no 30 mudam só as notas), o
    `conectar.html`, o `onboarding.html` e o pagar; o 20 continua aceitando o caminho anterior de uma página antiga
    aberta; os Termos (a Q-CP3-10, respondida na [DEC-286](#dec-286): os Termos v12).
- **Por quê:** é o fluxo aprovado (D1 a D4, DEC-270): 4 coisas para criar a conta e o resto em contexto; o passo do
  primeiro acesso decidido pelo banco, para o navegador não decidir o que a conta já fez.
- **Descartado:** manter o contratar antigo ao lado do novo (dois caminhos para a mesma coisa); o D3 e o D4 como telas
  dentro do menu do painel (com o resto do painel em volta, a pessoa se perde antes de a assistente ir ao ar); guardar o
  passo do primeiro acesso no navegador.
- **Questões abertas para o Jean** (o código segue a sugestão de cada uma):
  - Q-CP3-1: o contratar antigo saiu inteiro da página. Quem está no meio dele continua pelos links do e-mail (o
    `onboarding.html`, o `conectar.html` e o link de pagamento), como a DEC-281 pede até o CP-5. Sugestão: fica;
  - Q-CP3-2: o "Preciso de ajuda" do D4 abre um e-mail ao `contato@`, com o assunto pronto. Sugestão: fica assim até o
    CP-5; depois, um pedido pelo 23 que avisa o Jean na hora;
  - Q-CP3-3: o servidor não diz quando o código foi digitado no WhatsApp; o "Conectando…" aparece quando a pessoa volta
    ao navegador depois de copiar o código e, se não conectar em cerca de 30 segundos, o código volta à tela. Sugestão:
    fica;
  - Q-CP3-4: a conta criada não marca "Lembrar este aparelho" (o `lembrar` vai falso); a pessoa volta pelo "Entrar só
    com um código no e-mail". Sugestão: fica, e esse link passa a ser a entrada principal quando todas as contas
    estiverem sem senha;
  - Q-CP3-5: o `begin_checkout` vai sem valor (a página não tem mais plano nem preço). Sugestão: fica, e o valor vai no
    `purchase` do pagar;
  - Q-CP3-6: a Política v30 já diz o prazo do cadastro parado (30 dias depois do último contato da retomada; sem ele,
    12 meses, como o 03 já apaga). O apagar em 30 dias depende da retomada, que é do CP-6, e apaga dado em produção.
    Sugestão: o código entra no CP-6, com o ok do Jean;
  - Q-CP3-7: o D3 exige o endereço ou o "Atendo só online", que grava "Atendimento só online" no endereço. Sugestão:
    fica;
  - Q-CP3-8: o PR que tira o Chatwoot (a DEC-276 o chamava de Política v30) passa a ser a Política v31. Sugestão: fica;
  - Q-CP3-9: a ficha da Central não mostra em que passo do primeiro acesso a conta está. Sugestão: entra no CP-5, com
    os pedidos do painel.
  - **Q-CP3-10 (os Termos v11 e o contratar novo; respondida na [DEC-286](#dec-286)):** o D1 grava o aceite da v11, mas a v11 foi escrita para o contratar anterior em 4 pontos: a cláusula 1.1
    fecha o contrato com o CPF ou CNPJ e duas caixas; a 1.3 guarda a razão social, o CNPJ e o nome e o CPF de quem
    aceitou; a 4.13 conta um teste por CNPJ ou CPF (o cadastro progressivo conta um por WhatsApp, DEC-280); e o Anexo II,
    na segurança, diz que a entrada é "e-mail, senha e código" (a conta nova entra só com o código no e-mail). Os Termos
    não mudam neste PR. Sugestão: os Termos v12 com essas 4 partes ajustadas, num PR próprio, com o texto para o Jean
    revisar, e o aviso de 30 dias aos clientes atuais, como na DEC-262; até lá, o aceite fica registrado como o da v11.
- **Respondidas:**
  - Q-CP3-10 → [DEC-286](#dec-286)
- **Situação:** vigente. O plano e o desenho marcam o CP-3 como "saiu". O PR do site do CP-3 entra no Merge junto com
  o par dos Termos v12 ([DEC-286](#dec-286)), a resposta do Jean à Q-CP3-10.
- **Código antigo:** —
- **Origem:** o plano do cadastro progressivo (DEC-265), os desenhos D1 a D4 (DEC-270) e a ordem do orquestrador (o
  CP-3).
- **Mapa:** [`site.md`](mapa/site.md), [`painel-novo.md`](mapa/painel-novo.md), [`clientes.md`](mapa/clientes.md),
  [`jornadas.md`](mapa/jornadas.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-286
- **Contexto:** a resposta do Jean à Q-CP3-10 ([DEC-285](#dec-285)), em 06/12/2026, trazida pelo orquestrador. O
  contratar novo (o CP-3) grava o aceite dos Termos v11, mas a v11 foi escrita para o contratar anterior: a cláusula 1.1
  fecha o contrato com o CPF ou CNPJ e duas caixas; a 1.3 guarda a razão social, o CNPJ e o CPF de quem aceitou; a 4.13
  conta um teste por CNPJ ou CPF; e o painel, nas Definições e nos Anexos I e II, abre só com o e-mail, a senha e o
  código.
- **Decisão:** os **Termos v12** (`termos/2026-12-v12.html`, publicados em 06/12/2026; a v11 continua publicada, como as
  anteriores; se o Merge sair outro dia, a data no topo da v12 e no "O que mudou" passa a ser a do Merge, e quem dá o
  Merge confere) descrevem o contratar novo como ele é, mudando só o necessário:
  - **1.1 (como se contrata):** a contratação se fecha com o nome de quem contrata, o e-mail e o WhatsApp da clínica, a
    caixa de aceite única (os Termos, com o Anexo II, e a Política) e a confirmação do e-mail pelo código de uso único;
    sem CPF, CNPJ, endereço nem pagamento nesse momento: os dados de quem paga entram pelo painel, ao escolher o plano
    ([DEC-283](#dec-283)); o aceite fecha a contratação, "que começa no Teste Gratuito" (saiu "seja na contratação
    direta, seja na modalidade de Teste Gratuito": a página só cria a conta no Teste);
  - **1.3 (o registro do aceite):** o nome, o e-mail e o WhatsApp informados, a data e a hora, o IP, o navegador e a
    versão dos Termos e do Anexo II, sem a razão social, o CNPJ nem o CPF de quem aceitou. Para isso ser verdade, o
    código muda no `sql/139`: a `aceites_documentos` ganha as colunas `nome`, `email` e `whatsapp` (só no contexto
    `cadastro_conta`, com uma restrição); a `rx_conta_pedir` (copiada do `sql/138`) guarda os três no aceite do
    `conta_codigos`; a `rx_conta_confirmar` (copiada do `sql/136`) grava esses mesmos na `aceites_documentos` e cria a
    conta com o nome e o WhatsApp do pedido daquele código. Antes, cada pedido reescrevia o nome e o telefone do lead,
    e confirmar o primeiro código criava a conta com os dados do segundo pedido;
  - **4.13 (um teste):** um teste por número de WhatsApp, como a `rx_conta_whatsapp_usado` faz ([DEC-280](#dec-280)): o
    número que já testou ou já é de um cliente não recebe um teste novo, e o e-mail que já tem conta não abre outra;
  - **o painel sem senha** (Definições, Anexo I e Anexo II, item 7): o painel abre com o e-mail, a senha e o código, ou
    só com um código de uso único no e-mail (o `entrar_email`, [DEC-280](#dec-280)); a conta criada pelo contratar não
    tem senha;
  - **a BrasilAPI** (Anexo II, item 9): a busca do CEP e do CNPJ passa da página de contratação ao painel, ao escolher o
    plano, como a Política v30 já diz (consequência da 1.1);
  - **a versão e a data** no topo, com o "O que mudou" em relação à v11 e o resumo da v11 para quem está numa versão
    anterior;
  - **o que muda para cada um:** o `contratar.html` (o `conta_pedir`) e o painel (a primeira senha) gravam a v12; quem
    contratar a partir do Merge aceita a v12 na hora; as clínicas que já têm conta recebem o e-mail de 30 dias, pelo
    mesmo mecanismo da [DEC-262](#dec-262) e da [DEC-276](#dec-276): a chave **`termos_v12`** (`sql/139`, como a
    `termos_v11` do `sql/132`), que o Jean liga na Central no dia do e-mail (nível 3, "Termos v12"); a v12 vale nos
    contratos novos desde o Merge (com a v11 ainda aceita de quem abriu a página antes, até a chave ser ligada) e, para
    quem já é cliente, 30 dias depois da chave, em qualquer versão anterior; a `termos_v11` não precisa ser ligada; o
    workflow 04 manda o "ligar_chave" da `termos_v12` à `rx_central_termos_v12`; na Central, a `termos_v8` a
    `termos_v12` ficam sem o "Desfazer" depois de ligadas, como a `termos_v7` (desligar não desfaz a troca);
  - **o e-mail de 30 dias:** nenhum workflow manda esse e-mail (na v10 e na v11 também não). É **tarefa do Jean**: mandar
    o e-mail às clínicas que já têm conta e ligar a chave `termos_v12` na Central **no mesmo dia**; o texto pronto vai
    na descrição do PR;
  - **a Política** continua a v30 (ela já descrevia o contratar novo, [DEC-285](#dec-285)); só o link dos Termos passa
    à v12, anotado no histórico da v30, como foi feito na v27 com a v10. A v31 continua prometida ao PR que tira o
    Chatwoot;
  - **o site:** todos os links dos Termos (a página inicial, o contratar, o painel, os guias, a página de preços e a do
    painel da clínica, a Política) e o endereço fixo `/termos/` passam à v12.
  - **o que dependia do contratar anterior** (a mesma ordem do Jean, "descrever o contratar novo como ele é"; o Jean
    aprova o texto no PR): o topo diz que o Cliente é o identificado no cadastro e, para a cobrança, no painel, que o
    representante é quem aceita e que o plano é o escolhido no painel (saiu o trecho da página que preenchia esses
    campos com os dados do endereço); a 1.2 obriga a clínica, o profissional ou a pessoa jurídica que contrata,
    inclusive a indicada depois no painel; a 1.6 traz no e-mail a data do aceite e o link da versão, e o plano e os
    valores ficam no painel e na cobrança; a 4.5 abre o painel pelo e-mail, com um código de uso único ou com a senha
    que o Cliente criar; a 4.9 e a 4.11 dizem que a conta criada começa no Teste, que o plano, a modalidade e a forma
    de pagamento são escolhidos no painel depois do go-live ([DEC-283](#dec-283), Q-CP4-2) e que, antes do fim do
    Teste, a RXSync avisa que é preciso escolher o plano; a 7.8 pede também o sigilo do acesso ao e-mail, porque a
    conta sem senha entra pelo código enviado a ele.
- **Por quê:** os Termos precisam dizer o que o sistema faz de verdade, e o aceite do contratar novo precisa valer como
  prova do que a pessoa viu.
- **Descartado:** seguir gravando a v11 no contratar novo; escrever cláusula nova além do que o contratar novo exige; uma
  Política v31 só para o link.
- **Questões para o Jean, respondidas em 06/12/2026 com a sugestão:**
  - Q-T12-1 (a Implantação Completa na conta nova; o Jean aprovou a sugestão em 06/12/2026): a v11 dizia, na 4.5, que ela é "contratada na adesão" e, na 4.11,
    que ela já foi feita e usada durante o Teste; na conta nova, ela só é escolhida no "Escolher o plano", depois do
    go-live. Sugestão, já escrita na v12 para o Jean aprovar no PR: a 4.5 diz que ela é contratada ao escolher o plano
    no painel e que cobre a revisão e o ajuste do que a clínica já configurou no primeiro acesso, mais o resto do que a
    4.5 já descrevia; a 4.11 diz que ela é devida na continuidade, junto com a Primeira Mensalidade, e que os trabalhos
    são feitos a partir dessa contratação (sem a frase de que a implantação já foi concluída no Teste).
- **Respondidas:**
  - Q-T12-1 → aprovada a sugestão (06/12/2026), registrada na [DEC-290](#dec-290)
- **Situação:** vigente. A chave `termos_v12` e o e-mail de 30 dias à mão: substituída em parte pela [DEC-290](#dec-290) (sem chave; o 25 manda o aviso sozinho).
- **Código antigo:** —
- **Origem:** a resposta do Jean à Q-CP3-10, de 06/12/2026, trazida pelo orquestrador.
- **Mapa:** [`site.md`](mapa/site.md), [`jornadas.md`](mapa/jornadas.md), [`painel.md`](mapa/painel.md),
  [`painel-novo.md`](mapa/painel-novo.md), [`central.md`](mapa/central.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md), [`pacotes.md`](mapa/pacotes.md); o plano
  [`2026-12-05-cadastro-progressivo.md`](planos/2026-12-05-cadastro-progressivo.md).

### DEC-287
- **Contexto:** a linha 17c do plano da Maria (`docs/planos/maria-funcionaria.md` do `marialuisa-sistema`, seção 7.14,
  DEC-249 de lá): quem indica ganha 1 mês grátis quando o indicado paga a primeira mensalidade, acumulando sem limite;
  quem é indicado ganha 15% no primeiro mês. É dinheiro (alto risco), e o plano pede o ok do Jean no PR.
- **Decisão:** o desenho do programa de indicação sai para o Jean aprovar, em
  [`front/indicacao.md`](front/indicacao.md), com a prancheta (`_pranchetas/indicacao-painel.html` e
  `_pranchetas/indicacao-central.html` no `rxsync`) e as fotos em `front/fotos/indicacao/`. **O código só depois do ok
  do Jean** às fotos e das respostas às questões Q-IND-1 a Q-IND-19; nenhuma sugestão vale como decidida antes disso. O
  que o desenho propõe:
  - **o código e o link por clínica pagante**, sorteados no banco (`cadastro.indicacao_codigo`), e o link do contratar
    com `?indicacao=`; sem consulta pública do código;
  - **o cadastro pelo link** no contratar novo do CP-3: o código vai no `conta_pedir` do 20 (`rx_conta_pedir`) e fica
    no lead; a indicação nasce no `conta_confirmar`, numa tabela nova `indicacoes`;
  - **os 15% só na primeira mensalidade**, pelo 30: a assinatura é criada como hoje e o valor da primeira cobrança muda
    no Asaas, por um tipo novo da fila (`desconto_primeira`), porque o Asaas não tem desconto só na primeira cobrança (o
    `discount` da assinatura é desconto de pontualidade, em todas as cobranças). O valor com desconto fica só na
    `indicacoes` (`valor_primeira`), **nunca no `cadastro.asaas_valor`**: o "Decidir" do 31 compara esse campo com o
    `valor_mensal` e pediria o `atualizar_valor` (com `updatePendingPayments`), que desfaria o desconto; o mesmo vale para
    a troca de plano antes do primeiro pagamento, depois da qual o 31 pede o desconto de novo. O "Entender evento" do 30
    lê o esperado da `indicacoes`. A fila aceita hoje `GET`, `POST` e `DELETE`; o `mudar_vencimento` usa
    `POST /payments/{id}` só com o `dueDate`, e a documentação descreve o `PUT` com campos obrigatórios: os dois ficam
    para conferir no sandbox. A `rx_indicacao_desconto` recusa o desconto que já existe (a assinatura recriada ao
    congelar e reativar ou ao trocar o ciclo);
  - **o mês grátis** 7 dias depois do pagamento confirmado do indicado, se ele não desistiu, pelo 31, com o
    `GET /payments/{id}` do pagamento do indicado na hora (os `REFUND_*` e `CHARGEBACK_*`): a próxima mensalidade
    pendente **da assinatura** de quem indicou (a `asaas_assinatura_id` dela e `taxa = false`, como no `sql/113`; nunca
    pelo `asaas_cliente_id`, que é o mesmo para as clínicas do mesmo CNPJ) é removida no Asaas (`DELETE /payments/{id}`,
    com um `GET` logo antes) pela fila `central_pedidos_asaas`, porque o Asaas não tem crédito do cliente; o índice
    único parcial da fila e o estado "Usando" evitam dois pedidos para a mesma cobrança; acumula, um mês por cobrança;
  - **a autoindicação** (o mesmo CPF ou CNPJ, WhatsApp, e-mail ou cliente do Asaas) vai para conferir, sem desconto nem
    mês até o Jean dizer "Vale" ou "Não vale" na Central; "Para conferir" nunca vira "Não valeu" sozinha, e uma falha
    técnica (a mudança de valor, o `GET` ou o `DELETE` recusados) também vai para conferir, sem tirar o mês de quem
    indicou;
  - **o painel** (só o dono): "Indicar uma clínica" em Conta, com o link, os meses e cada indicação, e o mês grátis em
    Plano e pagamento; **a Central**: o Hoje, o bloco "Indicações" no Financeiro, a lista com os filtros, a indicação e o
    bloco na ficha › Cobrança;
  - **a Maria** fica sabendo do mês ganho pela `maria_saida` (`mensagem.pedido`, modelo `indicacao-mes-ganho`), pelo
    44; o código dela nunca entra aqui;
  - **tudo nasce desligado** (a chave `indicacao_ligada`), e as regras entram nos Termos v13 e na Política seguinte antes
    de ligar.
- **Por quê:** o dinheiro só sai de regra gravada e conferida (trava 85 do plano da Maria); o Asaas não tem desconto da
  primeira cobrança nem crédito, então a regra fica no n8n, e o prêmio só depois do prazo de desistência é o que os
  programas de indicação fazem contra fraude (seção 7 do desenho).
- **Descartado:** o `discount` da assinatura (vale em toda cobrança e só com pagamento antecipado); mudar o valor da
  assinatura e voltar depois (pega as pendentes com o `updatePendingPayments`); zerar a cobrança (sem valor zero na
  documentação); a assinatura começando no mês 2 com uma cobrança avulsa de 85% (fica de reserva, se o sandbox mostrar
  problema); rejeitar a autoindicação sozinho (há o mesmo dono com duas clínicas).
- **Questões abertas para o Jean** (o código espera as respostas; o detalhe está na seção 9 do desenho):
  - Q-IND-1: autoindicação (o mesmo CPF ou CNPJ, WhatsApp, e-mail ou cliente do Asaas). Sugestão: vai para conferir,
    e só o Jean decide; o "Vale" antes do pagamento aplica os 15% na cobrança em aberto; depois de o indicado pagar o
    valor cheio, não devolve nada a ele e só libera o mês de quem indicou; o "Vale" se desfaz até a primeira cobrança
    ser paga;
  - Q-IND-2: a desistência nos 7 dias não gera o mês. Hoje o 30 conta o arrependimento da `data_aceite`. Sugestão: para
    a indicação, os 7 dias contam do pagamento confirmado; quem cancela depois não tira o mês já ganho;
  - Q-IND-3: o anual ganha mais um mês no fim. Sugestão: à vista, a próxima anuidade vence 1 mês depois por mês ganho;
    em 12x, a próxima parcela não sai;
  - Q-IND-4: os 15% no Asaas. Sugestão: o valor da primeira cobrança muda depois de criar a assinatura; no anual à
    vista, 15% de 1/12 da anuidade; nunca na Implantação completa;
  - Q-IND-5: o mês grátis no Asaas. Sugestão: remover a próxima mensalidade pendente que vence daqui a 3 dias ou mais;
  - Q-IND-6: quem pode indicar. Sugestão: só a clínica que já pagou a primeira mensalidade, não interna, não cancelada
    nem suspensa; a do Pix combinado pode, e o mês dela vai para conferir;
  - Q-IND-7: o que a clínica que indicou vê (a prancheta mostra o nome, a data do pagamento e o estado da indicada).
    Sugestão: o nome e a data só depois que ela paga; antes, "Uma clínica em teste";
  - Q-IND-8: o contratar pelo link. Sugestão: só a linha da indicação, sem o nome de quem indicou e sem consulta do
    código;
  - Q-IND-9: os meses a usar ao cancelar. Sugestão: acabam com o contrato, sem virar dinheiro;
  - Q-IND-10: volume. Sugestão: sem limite, com um alerta para conferir acima de 3 indicações pagas em 30 dias;
  - Q-IND-11: os Termos e a Política. Sugestão: os Termos v13 (os v12 são os do contratar novo) e a Política seguinte à
    vigente, com o aviso de 30 dias como na DEC-262; a indicação só liga depois;
  - Q-IND-12: o prazo de guarda. Sugestão: 5 anos depois do fim do contrato de quem indicou;
  - Q-IND-13: o link. Sugestão: direto ao contratar, com a página das regras ligada;
  - Q-IND-14: estorno ou chargeback depois do mês lançado. Sugestão: os 7 dias também no cartão; depois, o mês fica, a
    cobrança removida não é restaurada, e o Jean decide caso a caso;
  - Q-IND-15: a cobrança removida que foi paga. Sugestão: vira pagamento antecipado da próxima mensalidade, e o mês
    continua;
  - Q-IND-16: o lead com dois códigos. Sugestão: fica o primeiro;
  - Q-IND-17: o código. Sugestão: 6 letras e números, sorteados no banco;
  - Q-IND-18: o IP. Sugestão: não usar, para não guardar dado novo;
  - Q-IND-19: o valor divergente (`pago_verificar`). Sugestão: segue o caminho de hoje, e a indicação espera o Jean
    marcar o pagamento.
- **Situação:** vigente. O desenho saiu; o código espera o ok do Jean, em PRs pequenos (o banco e a Central desligados; o
  30 e o 31 no sandbox; o painel, o contratar, os Termos e a Política; ligar; o touch point da Maria). O Jean aprovou o
  desenho e respondeu as questões em 07/12/2026: substituída no "o código espera o ok" pela [DEC-297](#dec-297).
- **Código antigo:** —
- **Origem:** o plano da Maria (seção 7.14 e linha 17c, DEC-249 do `marialuisa-sistema`) e a ordem do orquestrador.
- **Mapa:** o desenho [`front/indicacao.md`](front/indicacao.md) e a linha 2.26 de
  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-288
**O Chatwoot sai do site: o chat do site é só o da Maria**
- **Data:** 11/12/2026.
- **Contexto:** o passo 16 do plano da Maria (`docs/front/chat-maria.md`): depois de o chat da Maria estar no ar, o
  Chatwoot sai do site. O chat do site já fala com a Maria: a janela grava o pedido pelo workflow 45, o
  `chat.iniciado` vai à fila `maria_saida` (o `sql/144`, DEC-291) e o 44 entrega à entrada da Maria, com a mesma URL e a
  mesma chave da ficha, do mini teste e da demonstração (a `config_segredos`); do lado da Maria, a entrada é o touch
  point `rxsync.chat` (DEC-284 do `marialuisa-sistema`). Desde a DEC-291, o Chatwoot do site só abria pelo
  `?suporte=1`. O Jean decidiu em 11/12/2026 (o item 20 da lista dele): o chat do site com a Maria, seguindo o roteiro a
  partir do que a pessoa já disse, e o Chatwoot fora do site. Os PRs desta decisão eram de 06/12/2026 e esperavam.
- **Decisão:**
  - **o site:** sai o chat da equipe (o widget, o endereço, o código público da caixa "RXSync" e o
    `window.rxChat.equipe()`); o `?suporte=1` (o "Fale com o suporte" da `teste.html`) abre a janela do chat do site;
    a página inicial perde o Chatwoot e o estilo livre da regra de segurança; o `verificar_site.mjs` acusa a volta do
    widget ou do chat da equipe fora da `teste.html`;
  - **fica o Chatwoot das clínicas:** o atendimento da assistente, as caixas das clínicas, a `teste.html` (o chat de
    teste da própria clínica) e a rotina dos contatos antigos do 03;
  - **o workflow 03:** sai o nó "Apagar chat do site" (as conversas da caixa do site, 180 dias); o "Ler token do
    Chatwoot" fica, para os contatos antigos. As conversas antigas da caixa do site saem com ela, apagada pelo Jean no
    Chatwoot no dia do Merge;
  - **a Política v38** (`sql/187`: a `rx_politica_vigente` com a v38 e a v37 aceita): saem a "Conversa no chat da
    equipe" (seção 3) e o prazo dela (seção 8); o cookie do Chatwoot passa a ser só o do chat de teste da clínica
    (seção 9); a linha do sslip.io sem o chat da equipe (seção 6). A v31 que esta decisão tinha reservado foi usada pela
    DEC-291;
  - **o número do SQL:** o `sql/140` estava reservado, mas um arquivo com número abaixo do último aplicado rodaria antes
    dos `sql/143` a `sql/183` no banco dos testes (que aplica tudo em ordem) e depois deles na produção (que aplica só
    o que falta), e a Política vigente seria uma em cada lugar. Por isso é o próximo número livre, o `sql/187` (o 184 e o
    186 são de PRs abertos), e o 140 fica vago.
- **O código (saiu):** o `sql/187`, o 03 e os cenários `03_*` (sai o `03_chat_do_site_180_dias`); no `rxsync`, o
  `consentimento.js`, a regra de segurança (`csp.mjs`), o `verificar_site.mjs`, os testes e a `privacidade.html` v38.
- **Por quê:** um chat só no site, o da Maria (NN/g, guideline 1, em `front/chat-maria.md`); o Chatwoot do site já não
  tinha atalho desde a DEC-291 e guardava conversas que a Maria não vê.
- **Situação:** vigente. Depois do Merge, o Jean manda à Maria `liga rxsync.chat` e `pode` (o estado da Maria, lido em
  11/12/2026, já mostra o `rxsync.chat` ligado pelo Jean em 06/12/2026, 20h14; se ela disser que já está ligado, nada
  muda) e apaga a caixa do site no Chatwoot.
- **Código antigo:** —
- **Origem:** o plano da Maria (passo 16) e a decisão do Jean de 11/12/2026, trazida pelo orquestrador.
- **Mapa:** [site](mapa/site.md), [sistema](mapa/sistema.md), [banco](mapa/banco.md),
  [funcionalidades](mapa/funcionalidades.md), [painel-novo](mapa/painel-novo.md).

### DEC-289
**O fechamento da pilha do cadastro progressivo: o mapa, o índice e o pente fino**
- **Data:** 06/12/2026.
- **Contexto:** o fim da pilha que trouxe a Rúbia (DEC-282), o CP-4 (DEC-283), o CP-3 (DEC-285), os Termos v12
  (DEC-286) e o desenho da indicação (DEC-287). A ordem do orquestrador: o mapa, o índice (#89) e o "Onde paramos" do
  `CLAUDE.md` batendo com o código, e um pente fino de código morto, configurações sem uso e documentos velhos, tirando
  só o que tem certeza de não ser usado.
- **Decisão:**
  - **saiu do banco:** a `rx_retomada_reservar` (`sql/054`), no `sql/141`, sem CASCADE. Desde a DEC-282 (a retomada saiu
    do 10), nenhum workflow, nenhuma função em vigor, nenhum gatilho e nenhuma página do site a chama; só o teste avulso
    `10_agenda_regras_teste.sql` a usava, e o trecho dele saiu junto. As linhas `10_retomada` da `estado_workflows`
    ficam (nenhum dado sai). A busca: as 371 funções do banco-modelo (fora as do `pgcrypto`), cada uma procurada nos
    workflows (fora as notas), nas outras funções, nos gatilhos, nas dependências do banco, nas Actions e no site, com o
    que é alcançável a partir delas; sobraram só a `rx_retomada_reservar` e a `rx_central_reiniciar`;
  - **ficam de propósito, sem quem chame:** a `rx_central_reiniciar` (o desbloqueio de emergência, só por SQL num PR,
    DEC-062, como no `sql/104`) e a `rx_maria_saida_chave_nova` (o Jean roda no terminal do Postgres quando for ligar a
    Maria, DEC-278); as ações `assinatura_cancelar` e `conexao_pedir` do 24, que o painel não chama (anotações D9 e D10
    do catálogo: de propósito, e mudar o 24 não é indispensável); o caminho do contratar anterior no 20, no 21, no 22, no
    23 e no 30 (o `onboarding.html`, o `conectar.html` e o link de pagamento dos e-mails já mandados, DEC-281, até o
    CP-5); o `scripts/historico/recursos_antes_depois.mjs` (a prova da DEC-063, guardada como registro);
  - **o `sql/140` fica para o PR que tira o Chatwoot do site (DEC-288)**, que vem depois desta pilha; por isso este
    fechamento usa o 141, e o próximo livre passa a ser o 142;
  - **o mapa em dia:** a tabela de todas as tabelas do `banco.md` com as 82 de hoje (faltavam a `atendimento_chamados` e
    a `painel_codigos`, que estavam só na seção 6) e o README do mapa com 30 workflows e 82 tabelas; no `site.md`, os
    eventos do Google Analytics do contratar (só o `begin_checkout` e o `sign_up`), o molde F (o contratar com 2
    passos), a regra do navegador do contratar (sem a BrasilAPI nem o quadro dos Termos) e a das versões dos Termos; no
    catálogo, as linhas 1.09, 2.01, 2.04 a 2.06 e 2.19 a 2.21 no estado de depois do CP-3; a `rx_retomada_reservar` fora
    do `pacotes.md` e do `camadas.md`;
  - **documentos velhos:** o CP-1 marcado como "saiu" no plano do cadastro progressivo; o `front/redesenho.md` sem o
    "ficam para depois da Fase 4" (a Fase 4 terminou; a prancheta do contratar saiu pelo cadastro progressivo); o
    `front/reservio-telas.md` com a #223 fechada; o "Onde paramos" do `CLAUDE.md` resumido até esta decisão, com o
    próximo SQL livre e as 82 tabelas;
  - **no site (`rxsync`, o PR par):** a página `precos/` na lista do `README.md` e o link dos Termos v12 na prancheta da
    indicação (o `verificar_site.mjs` avisava da v11); nenhum arquivo do site saiu: os scripts sem citação são os testes
    de tela que o `testes_tela.mjs` acha sozinho, e os `assets/municipios/` são lidos pelo painel;
  - **ficou para depois (listado, sem tirar):** a linha `prosp_hmac` da `config_segredos` (sobra da prospecção, que
    nenhuma função lê desde o `sql/112`; tirar é apagar dado, e só com o ok do Jean); a coluna `followup_horas` do
    `cadastro` (sem efeito desde a DEC-282; o 24, o 25, o 26 e o 31 ainda a leem ou copiam, e coluna não sai); a caixa
    dos e-mails de novidades em Conta (DEC-270), que saiu com o contratar anterior e ainda não tem lugar novo (o
    catálogo, linha 2.20); o `sql/128` do #323 (o Asaas fora do sandbox), que precisa de outro número no dia do Merge,
    porque o 128 já é o da assistente (DEC-272).
- **Por quê:** o fechamento deixa o mapa, o índice e o `CLAUDE.md` iguais ao código, para a próxima sessão partir de um
  retrato certo; o pente fino só tira o que tem prova de não ser usado, e o resto fica escrito para alguém decidir.
- **Descartado:** tirar as ações `assinatura_cancelar` e `conexao_pedir` do 24 (mudaria um workflow sem necessidade);
  apagar a linha `prosp_hmac` neste PR (apaga dado em produção sem o ok do Jean); usar o `sql/140` (é do PR do Chatwoot).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** a ordem do orquestrador de 06/12/2026 (o fechamento).
- **Mapa:** [`banco.md`](mapa/banco.md), [`README.md`](mapa/README.md), [`site.md`](mapa/site.md),
  [`funcionalidades.md`](mapa/funcionalidades.md), [`pacotes.md`](mapa/pacotes.md), [`camadas.md`](mapa/camadas.md).

### DEC-290
**Os Termos sem chave na Central: a versão nova vale sozinha, com o e-mail de 30 dias automático**
- **Data:** 06/12/2026.
- **Contexto:** desde a DEC-150, cada versão nova dos Termos tinha uma chave na Central (`termos_v7` a `termos_v12`): o
  Jean mandava à mão o e-mail de 30 dias às clínicas e, no mesmo dia, ligava a chave (nível 3, digitando o nome); os 30
  dias contavam da chave, igual para todas. Seis chaves, seis funções, seis gatilhos e um toque do Jean que, se
  esquecido, deixava todas as clínicas na versão anterior. Decisão do Jean de 06/12/2026; os ajustes da revisão
  independente entraram no mesmo PR.
- **Decisão:**
  - **saem da Central as chaves dos Termos**, da `termos_v7` à `termos_v12`, com as telas e as ações delas: as linhas da
    `central_config` (são configuração, não dado de cliente, e por isso podem sair), os gatilhos e as funções que
    gravavam a data (`rx_termos_v7_data` a `rx_termos_v12_data`), as `rx_central_termos_v9` a `rx_central_termos_v12`,
    a parte da `termos_v8` na `rx_central_extra` e os nomes "Termos v7" e "Termos v8" na `rx_central_conferir_nivel`
    (`sql/142`); os ramos delas no workflow 04; na Central do site, a `termos_v7` do `NIVEL_CHAVE`, do
    `NOME_NIVEL3_CHAVE`, do `TEXTO_CHAVE`, do `ROTULO_CHAVE` e do `NOME_CHAVE` e a lista `SEM_DESFAZER`. O ramo da
    `termos_v7` que fica dentro da `rx_central` (`sql/111`) não roda mais (ele só vale para a linha que saiu) e não foi
    copiado só por isso;
  - **nada se apaga dos registros:** os aceites (`aceites_documentos`, `cadastro.versao_termos`) e as datas de troca já
    guardadas em `estado_workflows` (`termos`, `v7_ligada_em` a `v12_ligada_em`) ficam como estão, como registro;
  - **as datas de troca já gravadas viram avisos:** se a chave `termos_v11` ou `termos_v12` chegou a ser ligada (a
    `v11_ligada_em` ou a `v12_ligada_em` existe), o Jean mandou o e-mail naquele dia (DEC-276, DEC-286). O `sql/142`
    grava, para cada clínica com conta e e-mail que ainda não aceitou aquela versão, um aviso manual em
    `termos_avisos` (`enviado_em` na data gravada, `vale_em` na data mais 30, sem id do Resend); quem já tem aviso fica
    como está. O aviso da v12 convertido segue valendo; o da v11 fica só como registro de que o aviso saiu, e a data
    da v11 deixa de ser aplicada: a clínica avisada da v11 passa direto à v12, na data do aviso da v12 dela, o que é
    mais tarde do que o prometido e não prejudica a clínica;
  - **a versão passa a valer sozinha** (`sql/142`): a tabela `termos_versoes` guarda cada versão com a data de publicação
    escrita no próprio documento ("Publicada em") e o que muda, para o e-mail (a v10, a v11 e a v12 com a lista do topo
    dos Termos v12, "O que mudou"); a versão nova entra ali num SQL do PR dela, com a mesma data do documento, e é isso
    que a publica. A versão atual é a de data de publicação mais nova até hoje. **Quem contrata depois da publicação**
    aceita a atual na hora (as anteriores são recusadas no contrato novo, e a página antiga pede para recarregar), como
    já era; **quem já é cliente** passa à atual depois do `vale_em` do aviso mandado àquela clínica (o dia do envio
    mais 30, a data escrita no e-mail): **a partir do dia seguinte**, coerente com o e-mail ("continuar usando depois de
    [DATA]") e com a recusa sem custo "até essa data" (cláusulas 20.3 e 20.4), com o aceite tácito no primeiro uso do
    painel desse dia em diante; **o aceite antecipado** pela faixa "Termos atualizados" do painel continua, e a faixa
    aparece desde a publicação: sem aviso ainda, ela diz que a versão nova está disponível para aceite, sem prometer
    data; com o aviso, a data dele;
  - **a regra de cada clínica** é a `rx_termos_vigente_clinica`: a faixa e o tácito (`rx_painel_termos`), a senha nova
    do painel (a `rx_painel`, workflow 29, recriada no `sql/142` só com essa troca) e o conectar do Asaas (workflow 32,
    "Ler clínica (painel)") usam as versões que ela aceita: a que a clínica aceitou por último e as mais novas, durante
    os 30 dias dela (a página antiga aberta ainda passa); depois, ou numa conta sem aceite nenhum (contrato novo), só a
    atual. A `rx_termos_vigente` foi reescrita sem chave, no mesmo formato de resposta; ela é a regra do contrato novo
    (o 20 e a `rx_conta_pedir`), e o `aceitas` dela é só a atual. A cadeia antiga (`rx_termos_vigente_v7` a
    `rx_termos_vigente_v11`) saiu;
  - **o e-mail de 30 dias passa a ser automático:** o workflow 25, que já roda de hora em hora e já manda e-mails às
    clínicas pelo Resend, ganha o aviso dos Termos (nenhum workflow novo): das 8h às 20h, a partir do dia da publicação
    (o Merge), até 40 clínicas por rodada recebem o e-mail com a data calculada para cada uma (o dia do envio mais 30);
    o que passar de 40 vai na rodada seguinte. O texto é o do e-mail da v12 que o Jean aprovou, com a lista do que muda
    vinda da `termos_versoes` e, para quem está numa versão anterior a uma versão do meio, as mudanças dela;
  - **um aviso por clínica e por versão, mesmo com duas rodadas ao mesmo tempo:** a linha única de `termos_avisos`; a
    reserva de 30 minutos, que só muda a linha ainda sem envio e livre há 30 minutos e só devolve a linha que de fato
    mudou; e a trava de transação (`pg_try_advisory_xact_lock`) no começo da `rx_termos_avisos_reservar`: a segunda
    rodada ao mesmo tempo sai vazia. No Resend, o envio leva o cabeçalho `Idempotency-Key:
    termos-<versão>-<clínica>-<vale_em>` (o `vale_em` é a data escrita no e-mail, que a reserva devolve): a chave é a
    mesma em todas as novas tentativas do mesmo dia, e, com um timeout depois de o Resend já ter aceitado, a clínica não
    recebe duas vezes; no dia seguinte, a data do e-mail muda e a chave também;
  - **o envio que falha não conta:** a clínica segue na versão anterior, a tentativa e o motivo ficam gravados, o 25
    tenta de novo na rodada seguinte e, na terceira falha, avisa o Jean ("Notificar (aviso dos Termos)");
  - **a clínica com conta sem e-mail válido** não recebe o aviso: o 25 avisa o Jean uma vez por versão, só com o código
    da clínica e o motivo (sem dado pessoal); ela segue na versão anterior e, corrigido o e-mail, o aviso sai na rodada
    seguinte;
  - **o registro de cada envio** (`termos_avisos`): a clínica, o e-mail para onde foi, a versão, a versão que ela tinha
    aceitado, quando o Resend aceitou o envio, o id do envio no Resend e o dia em que a versão passa a valer. É a prova
    da cláusula 20 dos Termos e fica pelo prazo do registro do aceite ("Cadastro, contratação, aceite e cobrança" da
    Política). **O e-mail guardado segue o do cadastro:** no "Dados apagados" o e-mail do cadastro fica (é a prova do
    contrato e do aceite), e o do aviso também; nos 5 anos, a `rx_cadastro_cinco_anos` (a rotina que apaga o e-mail do
    cadastro, o 03) apaga também o do aviso, e o registro do envio fica sem ele. Assim a Política v30 continua
    verdadeira;
  - **clínica com conta**, para o aviso: uma versão dos Termos aceita (`aceites_documentos` ou
    `cadastro.versao_termos`), fora das clínicas internas (`interna = SIM`) e numa situação de contrato: Ativo, Em
    teste, Atrasado, Suspenso, Congelado, Aceite registrado, Pago, Aguardando dados e Em implantação (Q-TSC-2,
    respondida pelo Jean). Ficam de fora "Teste encerrado" (a clínica testou, não contratou e o contrato terminou; não
    recebe e-mail de mudança de contrato), "Dados apagados", "Excluir agora", "Cancelado" e qualquer situação fora da lista. Quem volta
    (reativada) entra na rodada seguinte;
  - **a publicação:** a Action "Publicar" aplica os SQL (o passo 2, pelo 00) antes de publicar os outros workflows (o
    passo 3), e para se o SQL falhar; o 25 novo nunca roda antes do `sql/142`. Entre os dois passos, o 04 antigo ainda
    tem os ramos das chaves (as funções deles já saíram): só uma ação da Central nessas chaves, nesses segundos, daria
    erro, e as chaves já não aparecem;
  - **os Termos v12:** o Jean não mandou o e-mail da v12 à mão (Q-TSC-1): a contagem começa no envio automático do 25,
    a partir do dia do Merge deste PR (ou na data gravada pela chave `termos_v12`, se ela chegou a ser ligada). A
    `rx_termos_aviso_manual(versão, dia, clínicas)` fica pronta para um aviso à mão no futuro e só grava para a lista de
    clínicas que de fato receberam o e-mail; ela não é chamada no `sql/142`;
  - **a Política e os Termos não mudam:** a Política v30 não cita as chaves nem o e-mail à mão, já diz que o e-mail serve
    aos avisos de alterações importantes, pelo Resend, e o e-mail guardado no aviso segue o prazo e a anonimização do
    cadastro; o topo dos Termos v12 ("30 dias depois da comunicação por e-mail, na data informada nessa comunicação, ou
    antes, no aceite pelo painel") e a cláusula 20 (o aviso ao e-mail cadastrado com 30 dias, o direito de recusa até a
    data e o aceite pela continuidade do uso) continuam verdadeiros, agora com a data de cada clínica. A próxima versão
    livre da Política é a v32 (a v31 está reservada à DEC-288);
  - **a Q-T12-1 da [DEC-286](#dec-286) (a Implantação Completa na conta nova) está respondida:** o Jean aprovou a
    sugestão em 06/12/2026; a 4.5 e a 4.11 dos Termos v12 ficam como foram publicadas.
- **Por quê:** o aviso de 30 dias passa a sair sempre, no dia da publicação, com a prova de cada envio, sem depender de
  um toque do Jean; a data de cada clínica é a do e-mail que ela recebeu.
- **Descartado:** um workflow novo só para o aviso (o 25 já faz a rotina e os e-mails às clínicas); uma data igual para
  todas (a do primeiro envio), porque o e-mail que falhou não avisou ninguém; o `aceitas` geral para a senha e o Asaas
  (uma clínica atrasada deixaria a página antiga passar para todas); a chave de idempotência com o número da tentativa (com
  um timeout depois de o Resend já ter aceitado, a tentativa seguinte mudaria a chave e a clínica receberia duas vezes); reescrever a `rx_central` só para tirar o
  ramo sem uso; mudar os Termos v12 já publicados.
- **Respondidas:**
  - Q-TSC-1 → o Jean não mandou o e-mail da v12 à mão (06/12/2026): nada muda no `sql/142`, e o aviso sai pelo 25 no dia
    do Merge.
  - Q-TSC-2 → a lista aprovada pelo Jean (06/12/2026), sem o "Teste encerrado": Ativo, Em teste, Atrasado, Suspenso,
    Congelado, Aceite registrado, Pago, Aguardando dados e Em implantação, sem as clínicas internas.
- **Situação:** vigente. Substitui em parte a DEC-237, a DEC-262, a DEC-276 e a DEC-286 (a chave e o e-mail à mão).
- **Código antigo:** —
- **Origem:** a decisão do Jean de 06/12/2026, trazida pelo orquestrador, e a revisão independente do PR.
- **Mapa:** [`banco.md`](mapa/banco.md), [`central.md`](mapa/central.md), [`sistema.md`](mapa/sistema.md),
  [`clientes.md`](mapa/clientes.md), [`painel.md`](mapa/painel.md), [`painel-novo.md`](mapa/painel-novo.md),
  [`financeiro.md`](mapa/financeiro.md), [`funcionalidades.md`](mapa/funcionalidades.md),
  [`jornadas.md`](mapa/jornadas.md).

### DEC-291
**O chat do site sem a caixa, sem o nome da Maria e, fora do ar, o formulário de contato; ligado do lado da RXSync depois da Maria**
- **Data:** 06/12/2026.
- **Contexto:** o Jean ligou o touch point `rxsync.chat` do lado da Maria em 06/12/2026, às 20h14, e a janela do chat
  continuou dizendo "A Maria não está respondendo agora.". **A causa:** o lado da RXSync nunca foi ligado. A DEC-266
  previa "um SQL próprio" para pôr o `chat.iniciado` na chave `maria_eventos` depois do touch point, e nenhum SQL fez
  isso; sem ele na lista, a `rx_chat_estado()` responde `{maria: false}` (conferido: o webhook do 45 respondeu
  `{"maria":false}` em cerca de 1 segundo), a janela abria na reserva e o pedido ia à equipe. Não tinha nada a ver com a
  Maria estar na IA de reserva: o estado não olha isso, e não deve olhar. No mesmo dia, o Jean decidiu mudar a janela
  (as decisões a a f abaixo, todas aprovadas em 06/12/2026).
- **Decisão:**
  - **a) ligar o lado da RXSync:** o `sql/144` põe o `chat.iniciado` na `maria_eventos`, sem tirar os outros tipos
    (idempotente), e atualiza a descrição da chave com os tipos de hoje. Ele vem num PR à parte, o último da ordem do
    Merge abaixo: hoje a Maria lê só o `consentimento.whatsapp` e gravaria "consentimento: a caixa…" para todo pedido
    novo, o que seria falso; o chat só liga depois que ela ler a `base_legal`. Até o `sql/144`, a janela fica fora do ar
    e mostra o formulário de contato, e nenhum lead fica sem caminho. O "fora do ar" continua o da `rx_chat_estado` (`sql/125`), sem mudança: o `chat.iniciado` fora da
    lista, a URL ou a chave da Maria faltando, ou um `chat.iniciado` sem entrega há mais de 10 minutos. **A IA de
    reserva não é fora do ar:** nenhuma das três regras olha qual IA a Maria usa; com a Maria na reserva, a API dela
    continua recebendo e a entrega continua. No site, a pergunta do estado espera até **5 segundos** (antes, 3), para uma
    rede lenta não cair à toa no fora do ar. Sem o "sim", a janela pergunta de novo a cada vez que é aberta (uma espera
    longa não deixa o chat fora até recarregar a página); depois do "sim", não pergunta mais. Enquanto o estado não
    chega, a janela mostra só "Abrindo o chat…", sem campo para escrever: nada digitado some quando o estado volta "não";
  - **b) sem nome e sem "assistente virtual" na janela:** saem o nome "Maria", o avatar "M", o selo "IA", a linha
    "Assistente virtual da RXSync · responde no WhatsApp", a mensagem "Oi, eu sou a Maria…", o nome "Conversa com a
    Maria" do leitor de tela, o "Tirar uma dúvida com a Maria, assistente virtual da RXSync" do botão do canto e a dica
    "Dúvidas? Pergunte à Maria". O título é **"RXSync"**, com a linha pequena e discreta **"Atendimento automatizado"**
    embaixo (o aviso de IA que o Jean manteve); o botão se chama "Tirar uma dúvida com a RXSync" e a dica é "Dúvidas?
    Fale com a gente". A primeira mensagem fica "Escreva sua dúvida aqui. A resposta chega no seu WhatsApp, em poucos
    minutos."; as frases em primeira pessoa ("Boa pergunta. Para onde eu mando a resposta?", "Eu combino com você…",
    "Vou responder no seu WhatsApp…") ficam, sem o nome. O código interno (`assets/chat-maria.js`, `rxChatMaria`, o 45)
    não muda; nos documentos, "chat da Maria" continua o nome interno, e "chat do site" é o que o visitante vê;
  - **c) sem o atalho para o chat da equipe:** sai o "Prefere agora? Abrir o chat da equipe" da janela (na reserva e no
    pedido de uma pessoa). O Chatwoot do site continua só escondido, pelo `?suporte=1`, até a faxina dele (DEC-288);
  - **d) o WhatsApp fica:** a resposta chega no WhatsApp, e o "Quero falar com uma pessoa" fica como está;
  - **e) sem a caixa "aceito que falem comigo":** quem pede contato no chat pede para ser respondido, e responder pelo
    WhatsApp cumpre o pedido (procedimentos preliminares a pedido do titular, LGPD art. 7º, V). No lugar da caixa, a
    frase **"Vamos continuar pelo WhatsApp."**, sem nada para marcar (nada de caixa já marcada). No site saem a caixa, o
    erro dela e o `aceite_whatsapp` do envio; a linha miúda do "pare" e da Política fica. No servidor, o 45 não exige mais
    a caixa (o `aceite_whatsapp` da página antiga é ignorado) e a `rx_chat_pedido_gravar` (`sql/143`) grava a base legal
    numa coluna nova, `chat_pedidos.base_legal` (`pedido_do_titular`), com a frase em `base_legal_texto`; as colunas
    `aceite_whatsapp*` ficam, para os pedidos de antes (que recebem `base_legal = consentimento` e o texto da caixa). Na
    Central, o lead do chat sem a caixa mostra a etiqueta **"Pediu resposta"** no lugar de "Aceitou o WhatsApp" (a
    `rx_leads_fontes`, recriada no `sql/143`, leva a `base_legal` no detalhe; "Aceitou o WhatsApp" fica para quem marcou
    uma caixa de verdade). O
    `chat.iniciado` à Maria (`rx_maria_evento`, recriada inteira a partir do `sql/135`) mantém a forma do
    `consentimento`, com `whatsapp: true` (pode responder pelo WhatsApp), e acrescenta `base_legal: pedido_do_titular`; o
    `texto_versao` passa a ser o da frase (`pedido-chat-2026-12-v1`) e o `marcado_em`, a hora do pedido. Os pedidos de
    antes seguem como eram. **O lado da Maria** precisa aceitar e guardar essa base legal (origem "chat", base "pedido do
    titular", não consentimento) e usar esse contato só para responder ao pedido; isso vai à sessão dela pelo
    orquestrador. A Política passa à **v31** (vigente a partir de 7 de dezembro de 2026): a dúvida do chat é respondida no
    WhatsApp porque a pessoa pediu; o contato só para responder ao pedido; fora do ar, o formulário de contato; sem o nome
    "Maria Luísa" no trecho do chat; os dois tratamentos com nomes distintos, cada um com o seu prazo: o **"pedido no chat
    do site"** (o botão do canto) e o **"chat da equipe"** (o Chatwoot, que só abre pelo link de suporte); a prova da
    caixa fica para os "pedidos feitos antes da versão 2026-12-v31 desta Política".
    A `rx_politica_vigente` (`sql/143`) passa à v31, com a v30 ainda aceita, e o
    contratar manda a v31. Esta v31 é a do chat; a DEC-288 (o PR que tira o Chatwoot do site, que entra depois) passa à
    v32, no lugar da reserva escrita na DEC-290. O `maria/conhecimento.md` não fala da caixa nem do chat e não muda;
  - **f) fora do ar de verdade, o formulário de contato:** quando o estado diz fora do ar (`maria: false` ou sem resposta
    em 5 segundos), a janela não recebe mais a dúvida: mostra "**Para falar com a RXSync agora,** use o formulário de
    contato." e o botão principal **"Abrir o formulário de contato"**, que fecha a janela e leva ao formulário de
    demonstração da página inicial (o `#contato`, que vai ao workflow 41): na página inicial, rola até ele e põe o foco no
    primeiro campo; nas páginas com `data-chat-fora` (todas as outras: criar a conta, conectar, o começo do painel, preços,
    as páginas de produto), abre `/#contato` numa aba nova (`noopener`), como o suporte já fazia (DEC-152), para a
    pessoa não perder o que preencheu; numa página sem a marca, navega a `/#contato`. O formulário não é copiado dentro do chat. Se o servidor decidir
    fora do ar entre abrir a janela e enviar (rota `equipe`), o pedido é gravado como antes (nunca se perde), a janela diz
    que a equipe responde no WhatsApp, e o aviso de Vendas e o e-mail ao Jean do 45 continuam.
- **A ordem do Merge:** 1) o PR do `rxsync-sistema` com o `sql/143` (sem a caixa, a base legal, a Política v31 aceita;
  o chat continua desligado); 2) o PR do site (`rxsync`); 3) o PR da Maria (`marialuisa-sistema`: ler o
  `consentimento.base_legal` do `chat.iniciado`); 4) por último, o PR do `rxsync-sistema` com o `sql/144`, que liga o
  chat.
- **Os toques até enviar:** antes, o botão, a dúvida (ou uma sugestão), "Continuar", o nome, o WhatsApp, a caixa e
  "Receber a resposta no WhatsApp"; depois, o mesmo sem a caixa (um toque a menos). Fora do ar: o botão e "Abrir o
  formulário de contato" (2 toques até o formulário).
- **Por quê:** o chat ficou ligado de verdade; a janela não promete uma pessoa nem um nome, e o aviso de IA continua; a
  caixa pedia um consentimento para o que a própria pessoa estava pedindo (a resposta); fora do ar, o formulário é o
  caminho que já existe, em vez de uma fila que só a equipe lê.
- **Descartado:** olhar a IA de reserva da Maria no estado (reserva de IA não é fora do ar); a caixa já marcada (não
  vale como consentimento e não é preciso); copiar o formulário dentro da janela (dois formulários iguais); tirar as
  colunas `aceite_whatsapp*` (são a prova dos pedidos de antes, por 6 meses).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. Substitui em parte a [DEC-266](#dec-266) (a caixa obrigatória no chat, a reserva à equipe ao
  abrir a janela, o nome "Maria" e o selo na janela, o "Abrir o chat da equipe" e o SQL próprio, que é o `sql/144`) e a
  reserva da Política v31 escrita na [DEC-290](#dec-290). A [DEC-259](#dec-259) não muda: a caixa continua desmarcada e
  opcional no cadastro, no teste ao vivo e no pedido de demonstração.
- **Código antigo:** —
- **Origem:** as decisões do Jean de 06/12/2026, trazidas pelo orquestrador.
- **Mapa:** [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md), [`sistema.md`](mapa/sistema.md),
  [`funcionalidades.md`](mapa/funcionalidades.md), [`painel-novo.md`](mapa/painel-novo.md); o desenho em
  [`docs/front/chat-maria.md`](front/chat-maria.md).

### DEC-292
**O chat do site sem texto fixo que elogia ou adivinha a mensagem**
- **Data:** 07/12/2026.
- **Contexto:** com o chat ligado (DEC-291, `sql/144`), a frase fixa depois da primeira mensagem da pessoa era "Boa
  pergunta. Para onde eu mando a resposta?", que aparecia até para um "Oi" e soava falsa.
- **Decisão (do Jean, pelo orquestrador, 07/12/2026):** a frase passa a ser **"Recebi. Para onde eu mando a resposta?"**:
  neutra, serve para qualquer mensagem, sem elogio e sem adivinhar o que a pessoa escreveu. Na mesma conferência dos
  textos fixos do chat, o aviso do limite por WhatsApp (seção 6.2 do `docs/front/chat-maria.md`) deixa de supor
  "dúvidas" e de prometer "Respondemos todas": passa a "**Recebemos várias mensagens deste WhatsApp agora há pouco.** A
  conversa segue por lá." O pedido de falar com uma pessoa perde o "Claro." e fica "Eu combino com você pelo WhatsApp um horário
  para conversar com o Jean, da RXSync. Para onde eu mando?". Os outros textos fixos já servem para qualquer mensagem e
  não elogiam: a abertura ("Escreva sua dúvida aqui…"), os erros, o enviado e o fora do ar.
- **Por quê:** a janela não finge ter lido a mensagem; a resposta de verdade vem no WhatsApp.
- **Descartado:** variar a frase pelo conteúdo da mensagem (a janela não lê a dúvida; quem responde é a Maria, no
  WhatsApp).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. Muda só o texto da janela (`assets/chat-maria.js` do `rxsync`); nada no banco nem nos workflows.
- **Código antigo:** —
- **Origem:** o pedido do Jean de 07/12/2026, trazido pelo orquestrador.
- **Mapa:** o desenho em [`docs/front/chat-maria.md`](front/chat-maria.md) e [`funcionalidades.md`](mapa/funcionalidades.md)
  (7.39).

### DEC-293
**O chat do site só cai com a fila parada de verdade, e a queda avisa**
- **Data:** 07/12/2026.
- **Contexto:** a `rx_chat_estado` (`sql/125`, DEC-266) derrubava o chat do site para todo mundo com **um**
  `chat.iniciado` pendente há mais de 10 minutos. Como o 44 tenta de novo um erro da Maria (5xx ou sem resposta) por até
  7 dias (DEC-260), um único pedido preso podia deixar a janela no formulário de contato por dias, e a queda não avisava
  ninguém (só o aviso de cada pedido atrasado, em Vendas).
- **Decisão (proposta aprovada pelo Jean em 07/12/2026):**
  - **a regra do fora do ar** (`sql/145`, a `rx_chat_estado` refeita): o `chat.iniciado` na `maria_eventos`, a
    `maria_url` em https e a `maria_eventos_chave` com 32 caracteres ou mais seguem iguais; a fila só derruba o chat
    se, entre os `chat.iniciado` pendentes **criados nas últimas 2 horas**, houver **2 ou mais com mais de 10
    minutos, ou 1 com mais de 30 minutos**. Os pendentes com mais de 2 horas não contam (o 44 segue tentando, e cada um
    já foi a Vendas aos 10 minutos). A resposta segue `{maria: bool}` e ganha o `motivo` (`no_ar`, `desligado`,
    `sem_maria` ou `fila_parada`), só para o servidor: o 45 responde ao site só o `maria`, e a `rx_chat_pedido_gravar`
    só lê o `maria`;
  - **o alarme:** quando o chat está fora **pela fila** (não desligado de propósito), o 44 avisa **uma vez por hora** em
    Alertas (o `/notificar` do 02: a Central, o aparelho e o e-mail do Jean), pelo ramo novo "Ler a queda do chat" →
    "Notificar (chat fora do ar)" e a `rx_chat_queda_aviso` (a hora do aviso em `estado_workflows`, `44_chat_queda`).
    O texto, sem dado pessoal: "⚠️ O chat do site está fora do ar: N pedidos esperam a entrega à Maria, o mais antigo
    há M minutos. Enquanto isso, a janela do chat mostra o formulário de contato do site. Sem dado pessoal aqui; a fila
    é a maria_saida. O aviso se repete a cada hora enquanto a fila não andar.";
  - o aviso de cada pedido atrasado (Vendas, aos 10 minutos) fica, e deixa de dizer que o chat "passou à reserva": diz
    que, se a fila não andar, o chat passa ao formulário de contato e Alertas avisa.
- **Por quê:** um pedido preso (um erro de um pedido só) não é a Maria fora do ar; dois parados, ou um parado por meia
  hora, já são. A janela de 2 horas evita que um pedido esquecido na fila derrube o chat por dias. A queda de verdade
  precisa chegar ao Jean, sem esperar alguém abrir a Central.
- **Descartado:** tirar a quarta condição (a Maria caída deixaria os pedidos parados sem a reserva do formulário);
  avisar a cada minuto (o alarme vira ruído); avisar também quando foi desligado de propósito (quem desligou já sabe).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. Substitui em parte a [DEC-266](#dec-266) no "um pedido parado há 10 minutos". O código: o
  `sql/145` (a `rx_chat_estado` e a `rx_chat_queda_aviso`), o 44 (o ramo do alarme e o texto do atraso) e a nota do 45;
  os testes: o `52_chat_queda_sql145_teste.sql` e o cenário `44_chat_fora_do_ar.json`.
- **Código antigo:** —
- **Origem:** a proposta do orquestrador, aprovada pelo Jean em 07/12/2026.
- **Mapa:** [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md), [`sistema.md`](mapa/sistema.md),
  [`funcionalidades.md`](mapa/funcionalidades.md); o desenho em [`docs/front/chat-maria.md`](front/chat-maria.md)
  (seção 9).

### DEC-294
**O aviso "o chat caiu" com o tipo próprio na Central**
- **Data:** 07/12/2026.
- **Contexto:** o aviso do chat do site fora do ar pela fila parada (DEC-293, o 44) chegava a Alertas como o tipo
  `outro` ("Outro aviso" na Central), porque o 02 não o reconhecia (a sugestão do revisor do PR da DEC-293).
- **Decisão:** o "Resumir aviso (central)" do 02 reconhece o começo "O chat do site está fora do ar" como o tipo
  `chat_fora`, e a Central o mostra como "Chat do site fora do ar" (o `central/fonte/04_hoje.js` do `rxsync`), como o
  `chat_teto` da DEC-269.
- **Por quê:** o Jean vê de relance, na lista de Avisos, que é o chat que caiu, sem abrir o aviso.
- **Descartado:** —
- **Questões abertas:** nenhuma.
- **Situação:** vigente. O código: o 02 (a lista dos tipos) e a Central do `rxsync` (o nome do tipo e o teste
  `central_avisos_app.mjs`); o cenário `02_tipo_chat_fora.json`. A ordem do Merge foi o `rxsync` primeiro (a Central sem o
  nome mostraria o tipo cru, "chat_fora"), depois o `rxsync-sistema`.
- **Código antigo:** —
- **Origem:** o pedido do Jean de 07/12/2026, trazido pelo orquestrador.
- **Mapa:** [`central.md`](mapa/central.md), [`sistema.md`](mapa/sistema.md), [`site.md`](mapa/site.md).

### DEC-296
**Avisos internos e ferramentas da IA sem senha: tudo por dentro do n8n**
- **Data:** 07/12/2026.
- **Contexto:** a #94, seção 4 (antes #146): a credencial "Evolution API" do n8n guarda a chave geral da Evolution (cria,
  conecta, apaga e manda mensagem por qualquer número de WhatsApp) e era também a senha do `/notificar` (o webhook do
  02): 93 nós "Notificar (assunto)" em 25 workflows a levavam só para avisar a Central. A DEC-161 deixou a seção para
  depois; a proposta antiga era uma senha nova, criada e guardada pelo Jean.
- **Decisão (do Jean, 07/12/2026):** nenhuma senha nova para o Jean criar nem guardar.
  - Os 93 nós "Notificar (assunto)" de 25 workflows (00, 01, 03 a 06, 10 a 13, 20 a 25, 27, 29 a 32, 40, 41, 44 e 45) passam a ser
    nós "Executar workflow" que chamam o 02 pelo id (`h3mha5Vz9UKKlWZM`), com o mesmo nome e o mesmo corpo
    (`categoria`, `texto` e, no "Precisa de você" do 10, `cliente_id`): um aviso por item, sem esperar o 02 (como o
    webhook, que respondia na hora) e com "continuar se falhar" (o aviso nunca derruba quem chama).
  - O 02 ganha o gatilho "Aviso de outro workflow" (sub-workflow, sem webhook e sem senha), ligado ao mesmo "Conferir
    aviso"; o "Conferir aviso" lê o aviso do gatilho ou, no `/notificar-github`, do corpo. O gatilho recebe só os campos
    `categoria`, `texto` e `cliente_id` (nunca "passar tudo", que traria o item inteiro de quem chama, com token e dado
    de paciente).
  - O 02 só aceita ser chamado pelos workflows que têm um "Notificar (assunto)" (a lista de quem pode chamar, nos
    ajustes do 02: "workflowsFromAList" com os ids deles), o mais perto da antiga senha. O 00 entrou na lista já no
    primeiro PR, porque no segundo ele foi publicado antes do 02, e o 02 no ar precisava aceitá-lo.
  - A credencial "Evolution API" sai dos arquivos de 18 workflows que só a usavam como senha (00, 01, 03, 04, 06, 11,
    20 a 22, 24, 27, 29, 30, 32, 40, 41, 44 e 45); fica só nos que chamam a Evolution de verdade (05, 10, 12, 13, 23,
    25 e 31). Nenhuma credencial foi trocada nem apagada no n8n.
  - **A troca sem aviso perdido, em dois PRs:** a publicação manda o 02 antes de quem o chama (o sub-workflow vai
    primeiro, e quem chama não é publicado se o 02 falhar). No primeiro PR, o webhook antigo `/notificar` ("Receber
    aviso", com a credencial) ficou no ar durante a troca, para quem ainda não tinha sido publicado; no segundo, depois
    da Action verde do primeiro, ele saiu. **A exceção do 00:** ele é publicado no passo `--infra` da Action, antes do 02
    com o gatilho novo; nessa janela (ou se o 02 falhasse), os avisos dele se perderiam calados. Por isso os 2
    "Notificar" do 00 ficaram no webhook antigo no primeiro PR e passaram ao 02 no segundo, quando o 02 com o gatilho já
    estava no ar.
  - **As ferramentas da IA do 10 (o segundo PR):** o `acionar_equipe` e o `registrar_avaliacao` viram "Call n8n Workflow
    Tool" do próprio 10 (o gatilho novo "Ferramenta da IA", com o campo `ferramenta`; o "Qual ferramenta?" separa os dois
    caminhos), e o `horarios_reservio`, o `marcar_reservio` e o `remarcar_reservio` chamam o 12 pelo gatilho que já era do
    24, agora "Quando chamado (24 ou IA do 10)", com `origem = ia_atendimento` (o "Pedido da IA do 10?" separa os dois
    caminhos). Os mesmos campos de antes; a clínica, a conversa e o telefone vêm do 10, nunca da IA. Os webhooks
    `/acionar-equipe`, `/avaliacao` e `/agenda-reservio` saíram. Quem chama recebe o que sai do último nó que roda, então
    os registros do `acionar_equipe` (o encaminhamento, o "Precisa de você" e os avisos) rodam **antes** da resposta à IA
    ("Responder à IA", "Responder avaliação" e "Responder assistente" viram nós de código no fim do caminho). Só o 10
    chama o 10, e só o 10 e o 24 chamam o 12 (`callerPolicy`). O "Qual ferramenta?" é um caminho fechado: o
    `acionar_equipe` e o `registrar_avaliacao` pelo nome, e qualquer outra para com erro, sem avisar ninguém. O tempo-limite
    que o HTTP das ferramentas tinha (15 s e 20 s) passa aos nós de dentro: 15 s em cada chamada à Evolution e ao Chatwoot
    do 10, e 20 s no total na "Agenda do Reservio" do 12 (a leitura usa o que sobra; nada novo começa depois do prazo; a
    gravação que já começou tem os 20 s dela, para não cortar uma reserva no meio). A publicação conta também essas ferramentas como chamada
    de sub-workflow (`n8n_api.mjs`): o 12 vai antes do 10.
  - O `/notificar-github` (GitHub Actions, de fora do n8n) não muda: já usa o `deploy_token` do `config_segredos`
    (DEC-106, DEC-161), sem a chave da Evolution e sem senha nova.
  - O `verificar.mjs` acusa: um "Notificar (assunto)" de aviso interno que não chama o 02 desse jeito, outro nó que
    chame o 02, qualquer chamada ao `/webhook/notificar` e a credencial "Evolution API" fora do 05, 10, 12, 13, 23, 25
    e 31, e a credencial em qualquer nó que não seja um HTTP para a Evolution (webhook ou chamada interna com a chave como
    senha); as ferramentas do 10 e os caminhos dos dois gatilhos (sem resposta a webhook, sem dois nós ao mesmo tempo,
    terminando na resposta, `callerPolicy`); o gatilho do 02 com outros campos, com "passar tudo" ou ligado a outro nó;
    e a lista de quem pode chamar o 02 diferente dos workflows que têm um "Notificar". O simulador dos cenários entende o "Executar workflow" ("Sub-workflow
    simulado", com o corpo quando o cenário pede; no começo por um gatilho de sub-workflow, mostra o que sai do último nó), e o cenário `02_aviso_de_outro_workflow.json` prova o gatilho novo.
- **Por quê:** quem descobrisse a senha de um aviso interno (ou de uma ferramenta da IA) tinha a chave geral da Evolution, e o contrário também. Por
  dentro do n8n, o aviso não passa pela internet nem precisa de senha; o Jean não guarda nada.
- **Descartado:** uma credencial nova só para os avisos (é uma senha nova para o Jean criar e guardar); uma chave gerada
  no `config_segredos` (só faz falta para quem chama de fora do n8n, e nenhum chamador do `/notificar` é de fora);
  tirar o webhook antigo no mesmo PR (o aviso de quem ainda não foi publicado cairia durante a troca).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. Completa a [DEC-161](#dec-161) (a seção 4 da #94, que ela deixava para depois) e fecha a #94;
  a troca da chave geral da Evolution, já feita no fim da Fase 4 (DEC-255), não precisa repetir.
- **Código antigo:** — (a #146, fechada na #94).
- **Origem:** decisão do Jean de 07/12/2026 ("avisos internos sem senha"); #94, seção 4.
- **Mapa:** [`sistema.md`](mapa/sistema.md), [`central.md`](mapa/central.md), [`camadas.md`](mapa/camadas.md),
  [`atendimento.md`](mapa/atendimento.md), [`jornadas.md`](mapa/jornadas.md), [`funcionalidades.md`](mapa/funcionalidades.md); o
  [`inventario.md`](inventario.md).

### DEC-297
**O programa de indicação aprovado (as respostas às Q-IND-1 a Q-IND-19) e a parte 1 do código: o banco e a Central, desligados**
- **Data:** 07/12/2026.
- **Contexto:** o desenho da [DEC-287](#dec-287) ([`front/indicacao.md`](front/indicacao.md), com as pranchetas e as
  fotos) esperava o ok do Jean às fotos e as respostas às questões Q-IND-1 a Q-IND-19. Em 07/12/2026, o Jean aprovou o
  desenho e aceitou as 19 sugestões como estão no documento. O código vem na ordem do plano (seção 5 do desenho), em
  PRs empilhados, tudo desligado pela chave `indicacao_ligada`.
- **Decisão:**
  - **o desenho está aprovado** como está em [`front/indicacao.md`](front/indicacao.md) (o fluxo, a árvore, os toques,
    os nomes e as fotos da seção 10), e as sugestões da seção 9 viram as regras (a lista em "Respondidas", abaixo);
  - **a ordem do código** (os PRs empilhados, cada um com base no anterior): 1) o banco e a Central (esta decisão,
    `sql/147` e o 04); 2) os 15% e o mês grátis no 30 e no 31 (DEC-298, `sql/148`), no sandbox; 3) o
    painel, o contratar, os Termos v13 e a Política v32 (DEC-299, `sql/149`, com o par no `rxsync`); 4) ligar a `indicacao_ligada` (e, no `rxsync`, a linha dos 15% do contratar), num PR próprio, só depois do aviso de 30 dias dos
    Termos v13 aos clientes (pela [DEC-290](#dec-290), o 25 manda o aviso sozinho a partir da publicação); 5) o touch
    point `rxsync.indicacao` da Maria, quando o Jean ligar do lado dela;
  - **a parte 1** (`sql/147`): a tabela `indicacoes` (uma indicação por clínica indicada; guardada 5 anos depois do fim
    do contrato de quem indicou); no `cadastro`, o `indicacao_codigo` (6 letras e números sem 0, O, 1 e I, sorteado no
    banco e único; nasce sozinho, por um gatilho, quando a clínica passa a poder indicar, e as que já podem ganham o
    código no próprio SQL) e o `indicacao_recebida` (o código com que o lead chegou); a chave `indicacao_ligada`
    (desligada, só por SQL); a `rx_indicacao_bate` (o mesmo CPF ou CNPJ, WhatsApp, e-mail ou cliente do Asaas, só
    verdadeiro ou falso, sem o IP); o índice único parcial da `central_pedidos_asaas` para os pedidos da indicação (só
    os tipos dela, para não esbarrar nos pedidos que já estão na fila);
  - **a Central** (o 04 manda as ações `indicacoes`, `indicacao` e `indicacao_marcar` e o desfazer delas à
    `rx_central_indicacoes`; a tela segue a chave `tela_dinheiro`): Financeiro › Indicações, com os filtros Para conferir
    (o mais antigo primeiro), Em andamento, Meses ganhos e Não valeram, e o filtro pela clínica; a indicação, com quem
    indicou, quem foi indicada, o código, o que bate e a linha do tempo; o **"Vale"** e o **"Não vale"**, só numa
    indicação para conferir, nível 1 com o motivo obrigatório (fica no registro). O "Vale" volta a indicação ao ponto que
    ela já alcançou (Em teste, Pagou, com o mês 7 dias depois do pagamento, Mês ganho ou Mês usado); o "Não vale" a leva
    a Não valeu (e é recusado depois de o mês já usado: a cobrança removida só volta por pedido do Jean ao Asaas). O
    desfazer vale até a primeira cobrança do indicado ser paga ou mudar no Asaas. O Hoje ganha "N indicações para
    conferir" (atenção), o Financeiro o bloco Indicações e a ficha › Cobrança o bloco Indicação;
  - **nada muda para as clínicas** com a chave desligada: o código existe no banco, mas nenhuma tela das clínicas, nenhum
    workflow e nenhum e-mail o usa até a parte 3; a Central mostra a lista e o bloco (vazios) e diz que o programa está
    desligado.
- **Respondidas** (o Jean aceitou a sugestão de cada uma, em 07/12/2026; o detalhe está na seção 9 do desenho):
  - Q-IND-1 → a autoindicação vai para conferir e só o Jean decide; o "Vale" antes do pagamento aplica os 15% na
    cobrança em aberto; depois do pagamento cheio, não devolve nada ao indicado e só libera o mês de quem indicou; o
    "Vale" se desfaz até a primeira cobrança ser paga.
  - Q-IND-2 → os 7 dias contam do pagamento confirmado; quem cancela depois não tira o mês já ganho.
  - Q-IND-3 → no anual à vista, a próxima anuidade vence 1 mês depois por mês ganho (sem voltar a data); no anual em 12x,
    a próxima parcela não sai.
  - Q-IND-4 → o valor da primeira cobrança muda depois de criar a assinatura; o valor com desconto só na `indicacoes`; no
    anual à vista, 15% de 1/12 da anuidade; nunca na Implantação completa.
  - Q-IND-5 → o 31 remove a próxima mensalidade pendente da assinatura de quem indicou (sem taxa) que vence daqui a 3 dias
    ou mais, conferida na hora antes do `DELETE`.
  - Q-IND-6 → só indica a clínica que já pagou a primeira mensalidade, não interna, não cancelada nem suspensa; a do Pix
    combinado pode, e o mês dela vai para conferir.
  - Q-IND-7 → a clínica que indicou vê o nome e a data só depois que a indicada paga; antes, "Uma clínica em teste"; o
    motivo do "Não valeu" nunca.
  - Q-IND-8 → o contratar pelo link mostra só a linha da indicação, sem o nome de quem indicou e sem consulta do código
    pelo navegador.
  - Q-IND-9 → os meses a usar acabam com o contrato, sem virar dinheiro nem passar a outra clínica.
  - Q-IND-10 → sem limite; um alerta para conferir quando uma clínica tiver mais de 3 indicações pagas em 30 dias, sem
    bloquear.
  - Q-IND-11 → as regras num anexo dos Termos v13 e o dado novo na Política seguinte à vigente (a v32), com o aviso de 30
    dias aos clientes; a indicação só liga depois.
  - Q-IND-12 → as indicações ficam 5 anos depois do fim do contrato de quem indicou.
  - Q-IND-13 → o link vai direto ao contratar; as regras ficam ligadas na linha da indicação e no painel.
  - Q-IND-14 → os 7 dias valem também no cartão; depois do mês lançado, o mês fica, a cobrança removida não é restaurada e
    o Jean decide caso a caso (o "restaurar" do Asaas só por pedido dele).
  - Q-IND-15 → a cobrança removida que foi paga vira pagamento antecipado da próxima mensalidade (o Jean lança), e o mês
    continua.
  - Q-IND-16 → o lead com dois códigos fica com o primeiro.
  - Q-IND-17 → o código tem 6 letras e números, sem 0, O, 1 e I, sorteados no banco.
  - Q-IND-18 → o IP não é usado.
  - Q-IND-19 → o pagamento que não é nem o cheio nem o com desconto segue o `pago_verificar`, e a indicação espera o Jean
    marcar o pagamento.
- **Por quê:** o banco e a Central primeiro, desligados, deixam o Jean conferir à mão antes de qualquer dinheiro mudar; a
  regra fica gravada no banco (trava 85 do plano da Maria).
- **Descartado:** um código mais curto (com a consulta fechada e os limites do `conta_pedir`, 6 sinais bastam); o índice
  único em todos os tipos da fila (pegaria pedidos antigos iguais que já existem); uma chave de tela própria (a lista é
  parte do Financeiro, `tela_dinheiro`).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. Substitui a [DEC-287](#dec-287) no "o código espera o ok do Jean" (o desenho dela está aprovado).
  O código da parte 1: o `sql/147` e o 04; o teste `58_indicacao_sql147_teste.sql`.
- **Código antigo:** —
- **Origem:** a decisão do Jean de 07/12/2026, trazida pelo orquestrador.
- **Mapa:** [`banco.md`](mapa/banco.md), [`central.md`](mapa/central.md), [`financeiro.md`](mapa/financeiro.md),
  [`funcionalidades.md`](mapa/funcionalidades.md) (2.26); o desenho em [`front/indicacao.md`](front/indicacao.md).

### DEC-298
**O programa de indicação, parte 2: os 15% na primeira mensalidade e o mês grátis, no 30 e no 31 (desligados)**
- **Data:** 07/12/2026.
- **Contexto:** a parte 2 da ordem da [DEC-297](#dec-297): o dinheiro das indicações, como o desenho
  ([`front/indicacao.md`](front/indicacao.md), seções 2.2, 2.3 e 6) descreve, testado no Asaas de testes antes de ligar.
- **Decisão:**
  - **os 15%** (`sql/148`): o 30 ("Gravar cobrança") manda a primeira cobrança da assinatura à `rx_indicacao_desconto`,
    que guarda a cobrança e grava o pedido `desconto_primeira` na fila do 31 (`POST /payments/{id}` com o valor, o
    vencimento e a forma; o valor com desconto em `indicacoes.valor_primeira`, nunca no `cadastro.asaas_valor`); no
    anual à vista, 15% de 1/12 da anuidade. O cliente do Asaas igual ao de quem indicou manda para conferir, com a
    cobrança cheia. O Asaas aceitou: o `desconto_valor` fica gravado; recusou: para conferir (`desconto_recusado`). O
    "Vale" do Jean antes do pagamento pede os 15% de novo; a troca de valor antes do pagamento (o `atualizar_valor` do
    31, que volta a cobrança ao cheio) também. O e-mail com o link diz os 15% (entram no link em até 15 minutos);
  - **o pagamento**: o "Entender evento" aceita o cheio ou o valor com desconto (`rx_indicacao_valor_esperado`,
    Q-IND-19); o "Marcar Pago" passa a indicação a Pagou (`rx_indicacao_pagou`), com o mês 7 dias depois do pagamento;
    um desconto ainda na fila não sai mais. Pagou antes de os 15% entrarem no Asaas (o desconto não foi gravado): a
    indicação vai para conferir (`pago_sem_desconto`), com o aviso para o Jean devolver os 15% (Anexo V, item 2); o "Vale"
    volta a Pagou, com o mesmo prazo do mês;
  - **a rodada do dia** (`rx_indicacao_rodada`, uma vez por dia depois das 8h10, chamada pela `rx_asaas_pedidos_pegar`
    do 31, sem nó novo): o teste encerrado há mais de 15 dias, a clínica indicada cancelada ou com o cancelamento
    pedido viram Não valeu; depois dos 7 dias, o `GET /payments/{id}` do pagamento do indicado na hora (estorno ou
    chargeback: Não valeu; pago: Mês ganho, com o aviso e o pedido à Maria; 3 dias sem resposta: para conferir); o mês
    ganho escolhe a próxima mensalidade pendente da assinatura de quem indicou na foto do Asaas (sem taxa, vencendo
    daqui a 3 dias ou mais, uma por mês ganho), faz o `GET` dela e, ainda pendente, o `DELETE` (Mês usado, com a
    cobrança e o vencimento); já paga, pula para a seguinte; recusado, para conferir com o mês ainda ganho; mais de 3
    indicações pagas em 30 dias da mesma clínica dão um aviso, sem bloquear;
  - **o Pix combinado e o anual à vista** de quem indicou vão para conferir: o Jean lança o mês à mão (no anual à vista,
    a "Data da próxima cobrança" da ficha) e diz "Vale", que marca o mês como usado. O adiamento automático da anuidade
    (Q-IND-3) fica para quando o sandbox mostrar como o Asaas muda a próxima anuidade de uma assinatura à frente;
  - **o "Vale" depois da parte 2**: num pagamento que o Asaas não confirmou, dá o mês; no desconto recusado, pede os
    15% de novo; na remoção recusada, o mês volta a ganho e a rodada tenta a mensalidade seguinte (a recusada fica entre
    as puladas, sem nova tentativa todo dia);
  - **desligado**: nada age sem a `indicacao_ligada`, menos no Asaas de testes (`asaas_ambiente` diferente de
    `producao`), para o plano de testes com a clínica de teste da cobrança. O pedido à Maria (`mensagem.pedido`, modelo
    `indicacao-mes-ganho`) só sai quando o tipo entrar na `maria_eventos` (a parte 5);
  - **o 31 não muda**: os 4 tipos novos da fila (`desconto_primeira`, `indicacao_conferir`, `indicacao_mes_conferir` e
    `indicacao_mes`) passam pelos nós de hoje, e a `rx_asaas_pedido_resultado` os trata (a de antes ficou com o nome
    `rx_asaas_pedido_resultado_ind`); o aviso volta pelo "Notificar (pedido ao Asaas)" de hoje. O 30 muda 7 nós, sem
    nó novo.
- **Por quê:** a regra no banco e o Asaas só pela fila (a Central nunca chama o Asaas); o 31 sem nó novo não esbarra na
  troca dos "Notificar" (DEC-296).
- **Descartado:** o `discount` da assinatura (vale em todas as cobranças); a chamada ao Asaas direto do 30 (a fila já
  confere e registra); o `GET` e o `DELETE` no mesmo pedido (a fila só tem um método por pedido: o `DELETE` sai na
  rodada seguinte, até 15 minutos depois do `GET`).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. O código: o `sql/148`, o 30 e o teste `54_indicacao_sql148_teste.sql`. Conferir no sandbox (o
  plano de testes da seção 5 do desenho) antes de ligar.
- **Código antigo:** a `rx_asaas_pedido_resultado` do `sql/110` (agora `rx_asaas_pedido_resultado_ind`).
- **Origem:** a ordem do plano da [DEC-297](#dec-297).
- **Mapa:** [`financeiro.md`](mapa/financeiro.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md) (2.26).

### DEC-299
**O programa de indicação, parte 3: o criar a conta, o pagar, o painel, o contratar, os Termos v13 e a Política v32 (desligados)**
- **Data:** 07/12/2026.
- **Contexto:** a parte 3 da ordem da [DEC-297](#dec-297), depois do dinheiro ([DEC-298](#dec-298)); as regras são as
  respostas às Q-IND-1 a Q-IND-19 ([`front/indicacao.md`](front/indicacao.md), seção 9).
- **Decisão:**
  - **quem vale** (`sql/149`, `rx_indicacao_vale_para`): só com a chave `indicacao_ligada` ou, no Asaas de testes, para a
    clínica de teste da cobrança (o plano de testes do sandbox). Nenhuma clínica de verdade ganha indicação antes de
    ligar, mesmo com o Asaas ainda no sandbox;
  - **o criar a conta** (o 20 não muda: ele já repassa os `dados` ao banco): a `rx_conta_pedir` guarda o código do link
    (`dados.indicacao`) no lead (`cadastro.indicacao_recebida`), se é de uma clínica que pode indicar; fica o primeiro
    (Q-IND-16); o código errado não dá erro e a resposta da página é a mesma (Q-IND-8). A `rx_conta_confirmar` cria a
    indicação Em teste ou, se o WhatsApp ou o e-mail batem com os de quem indicou, Para conferir, com o aviso na Central;
  - **o pagar** (`assinatura_escolher_plano` do 24): a `rx_conta_pagar` confere o CPF ou CNPJ de quem paga com o de quem
    indicou (Para conferir, com o aviso); o pagar segue igual;
  - **o painel** (o 24, sem nó novo: "Porteiro", "Ler cadastros", "Achar pelo token", "Preparar assinatura" e "Resumo da
    assinatura"): a ação `assinatura_indicacao` (só o dono; o desenho a chamava de `indicacao_ver`, e o nome com
    `assinatura_` usa o caminho de Plano e pagamento, sem chamar o Asaas) lê a `rx_indicacao_painel`; Conta ›
    Assinatura e WhatsApp › Indicar uma clínica (o link, "Compartilhar o link" e "Copiar o link", os meses grátis, as
    indicações com o nome só depois do pagamento e sem o motivo do Não valeu, Q-IND-7, e as regras); Plano e pagamento
    mostra o mês grátis por indicação e a linha "Indicar uma clínica";
  - **o contratar**: o `?indicacao=` repassa o código, sem consultar nada; a linha "Você chegou pela indicação de uma
    clínica cliente: 15% de desconto na primeira mensalidade, se continuar depois do teste." fica pronta e escondida
    (`INDICACAO_LIGADA` do `contratar.html`) até o PR que liga o programa, para não prometer o desconto antes;
  - **os Termos v13** (`termos_versoes`, 09/12/2026: o 25 avisa os clientes 30 dias antes de valer, [DEC-290](#dec-290)):
    o Anexo V (o programa de indicação; no item 2, a devolução do desconto a quem pagar antes de ele entrar na cobrança;
    com a 20.1 dizendo que ele pode mudar ou acabar preservando os meses ganhos) e,
    pela decisão do Jean de 07/12/2026 registrada na DEC-302 (J-78), a 4.8 como desistência em 7 dias por liberalidade da
    RXSync, inclusive para pessoa jurídica ou atividade profissional, sem citar o CDC; a 3.4 com as normas do consumidor
    só quando a legislação assim determinar; e a 9.2 com o "Sobre a clínica" do painel no lugar do formulário de coleta;
    pela decisão do Jean de 09/12/2026, o topo aceita a nova versão também por mensagem escrita do Cliente à RXSync, no
    WhatsApp, em resposta à comunicação, e a 1.3 diz que esse registro guarda a data e a hora da mensagem e o canal no
    lugar do IP e do navegador (a lista "O que mudou" fica como estava);
  - **a Política v32** (`rx_politica_vigente`, v31 e v32 aceitas): o programa de indicação nas seções 3 (os dados, a
    finalidade e a base legal: execução do contrato e legítimo interesse contra fraude) e 8 (5 anos depois do fim do
    contrato de quem indicou, Q-IND-12).
- **Por quê:** o código entra todo antes de ligar, para o aviso de 30 dias dos Termos v13 sair com o texto pronto; a
  chave continua desligada, e ligar é o PR 4.
- **Descartado:** um nó novo no 24 para a página (a saída "erro" do "Operação da assinatura" já só devolve a resposta);
  mostrar o nome da indicada antes do pagamento.
- **Questões abertas:** nenhuma. A Política v32 usa o número que a DEC-288 tinha reservado para tirar o Chatwoot do
  site, que passa a usar a seguinte livre; a v33 (a retomada do cadastro, o CP-6) vem depois desta.
- **Situação:** vigente. O código: o `sql/149`, o 24, o teste `55_indicacao_sql149_teste.sql` e o par no `rxsync`
  (o painel, o contratar, os Termos v13, a Política v32 e o teste `painel_indicacao.mjs`). A DEC-300 e o `sql/150`
  ficam para o PR 4 (ligar).
- **Código antigo:** a `rx_conta_pedir` e a `rx_conta_confirmar` do `sql/139` e a `rx_conta_pagar` do `sql/137` (agora
  com o sufixo `_ind`).
- **Origem:** a ordem do plano da [DEC-297](#dec-297); a DEC-302 (J-78) para a 3.4, a 4.8 e a 9.2.
- **Mapa:** [`clientes.md`](mapa/clientes.md), [`painel-novo.md`](mapa/painel-novo.md), [`banco.md`](mapa/banco.md),
  [`site.md`](mapa/site.md), [`jornadas.md`](mapa/jornadas.md), [`funcionalidades.md`](mapa/funcionalidades.md) (1.12,
  1.13 e 2.26).

### DEC-301
**O CP-5 do cadastro progressivo: o resto em contexto, a aprovação do responsável técnico no painel e o fim do cadastro antigo**
- **Data:** 07/12/2026.
- **Contexto:** o CP-5 do [plano](planos/2026-12-05-cadastro-progressivo.md) (seção 4), decidido pelo Jean em
  07/12/2026: o `onboarding.html`, o `conectar.html` e o link de pagamento do e-mail saem; quem está no meio do cadastro
  antigo continua de onde parou, sem dar de novo o que já deu (DEC-281); a aprovação do conteúdo pelo responsável
  técnico entra antes do go-live (a Q-CP2-3; a cláusula 9.2 dos Termos: não há go-live sem o registro); o e-mail do
  go-live da conta sem plano manda escolher o plano no painel (DEC-284).
- **Decisão:**
  - **quem está no meio, estado por estado** (a `rx_painel_primeiro` refeita no `sql/151`; o teste
    `53_cadastro_progressivo_sql151_teste.sql` prova cada um):
    - "Lead sem aceite": refaz o criar a conta no contratar novo (nada foi aceito; a retomada é do CP-6);
    - "Aceite registrado" (o link do Asaas mandado, sem pagar): o link continua valendo; quando paga, o 21 libera o
      painel no lugar do link do onboarding;
    - "Pago" e "Em teste" do cadastro antigo: o 21 manda o e-mail "Entrar no painel" (sem formulário), e o painel abre
      em **"Sobre a clínica"**; "Aguardando dados" (o link do onboarding já mandado) também abre ali;
    - "Em implantação" (mandou o formulário do onboarding e parou no conectar): o painel abre em **"Conectar o
      WhatsApp"**, sem o "‹ Sobre a clínica" (o que ele deu no formulário fica como está, sem virar um resumo);
    - no ar, encerrada ou suspensa: o painel de sempre;
    - o `sql/151` dá a chave interna do painel a quem está em "Aguardando dados" ou "Em implantação", sem go-live e sem a
      chave (fora a clínica interna), para a entrada só com o código no e-mail achar a clínica; nada mais muda nessas
      linhas. O dono do painel nasce na primeira entrada, como na conta nova;
  - **"Sobre a clínica" pede o responsável técnico** (o `conta_minimo` do 29, `rx_conta_minimo` refeita): o nome, o
    registro no conselho e a declaração, desmarcada, com o texto do formulário do onboarding ("Declaro, como
    responsável técnico (ou em nome dele, com a autorização dele), que revisei e aprovo o conteúdo acima para uso pela
    assistente virtual, conforme a cláusula 9 dos Termos de Uso…"); grava o `aprovacao_conteudo` "SIM", a data e a
    hora e o registro com a versão do conteúdo (os 8 primeiros caracteres do md5 do que foi dado), como o 22 gravava no fim do onboarding. Ao cadastro antigo sem o
    número, pede também o WhatsApp da clínica (o contratar antigo pedia o celular pessoal, que não é o número que a
    assistente atende; o `primeiro_numero` do `termos_estado`);
  - **a conta nova que fez o mínimo antes do `sql/151`** (sem a aprovação) volta a "Sobre a clínica" com o que já deu,
    marca a declaração e segue "Em implantação" com a mesma conexão; o 23 só faz o go-live da conta nova com a aprovação
    (o cadastro antigo aprovou no formulário do onboarding);
  - **as páginas antigas saem:** o `onboarding.html` e o `conectar.html` viram páginas sem script, com noindex, que só
    dizem que o cadastro continua no painel e levam a **"Entrar no painel"** (`/painel/#codigo`, que abre direto a
    entrada só com o código no e-mail); os e-mails antigos chegam ali, nunca a um 404. O 20 recusa o contratar antigo
    (uma aba aberta de antes) com "A página de contratar mudou. Recarregue a página para criar a conta.", sem gravar nada,
    e o caminho antigo inteiro sai dele (23 nós, com o "Notificar (cadastro)" e o "Notificar (e-mail do cadastro)"); o
    item "Reenviar o link de conexão" sai do menu da Central (o painel conecta). O 22 fica: uma aba antiga do
    formulário ainda aberta salva sem perder nada, e o e-mail dele leva direto a `/painel/#codigo` (sem o `conectar.html`);
  - **o "Reenviar o onboarding" da Central** manda de novo o e-mail "Entrar no painel" (a mensagem do `sql/152` e a
    confirmação da tela não falam mais de link novo nem antigo);
  - **o 21 libera o painel:** o e-mail diz "Entrar no painel", com os 2 passos ("Sobre a clínica", com a aprovação do
    responsável técnico, e "Conectar o WhatsApp"); o aviso "Notificar (link de onboarding)" muda o texto para "📨 Painel
    liberado";
  - **o e-mail do go-live (o 23):** a conta em teste sem plano escolhe o plano em Conta › Plano e pagamento › "Escolher o
    plano" (o link de pagamento chega por e-mail depois); a entrada no painel é "Entrar só com um código no e-mail", sem
    "Criar senha". O go-live pelo caminho do link (o "Conectou" → "Preparar (link)") tem a mesma trava do ciclo de 5
    minutos: a conta nova só vai ao ar com a aprovação do responsável técnico;
  - **o 25 (o controle do teste grátis):** os e-mails do contrato parado e do lembrete do dia do cadastro dizem "Entrar
    no painel" (`/painel/#codigo`, com o código no e-mail), sem o formulário nem o link que saíram. A clínica em teste
    marcada "Pago" antes do go-live volta à etapa pelo `onboarding_status`: "Concluido" vai a "Em implantação";
    "Minimo" (a conta nova que pagou antes do "Sobre a clínica") vai a "Aguardando dados", que o painel abre em "Sobre a
    clínica" (o 21 não manda nada a ela, e "Pago" ficaria preso); o cadastro antigo com o link do 21 vai a "Aguardando
    dados"; sem nada disso, fica "Pago", para o 21 mandar o "Entrar no painel";
  - **o resto em contexto (o D5):** os "Primeiros passos" do Hoje ganham uma linha "Próximo passo", com o primeiro
    assunto que falta, na ordem da seção 3 do plano: atendimentos e valores, convênios, quem atende, regras de
    agendamento, perguntas frequentes, jeito de falar, contatos de urgência e, só para o dono, o sistema que vocês usam.
    Um toque leva à tela onde o assunto já vive (Assistente ou Conta). O responsável técnico já veio no D3.
- **Por quê:** ninguém no meio fica sem caminho nem perde o que deu; o formulário longo some sem quebrar link de e-mail;
  a cláusula 9.2 continua valendo na conta nova (o "formulário de coleta" passa a ser "Sobre a clínica"); um assunto por
  vez, sem formulário novo.
- **Descartado:** redirecionar as páginas antigas por script (o GitHub Pages não redireciona, e a página sem script não
  precisa de CSP com exceção); pedir de novo, a quem mandou o onboarding, o que já está no cadastro; tirar o 22 agora
  (uma aba aberta perderia o que a clínica digitou); o pedido da assistente em "Precisa de você" quando ela não soube
  responder (a lacuna do D5): precisa do 10 contar as lacunas por tipo e fica para um PR depois, com o 10.
- **Questões abertas:** a cláusula 9.2 dos Termos diz "formulário de coleta de informações operacionais"; "Sobre a
  clínica" cumpre isso, mas a próxima versão dos Termos (a v13, da indicação) pode citar o painel pelo nome. Sugestão:
  entra na v13, sem e-mail próprio.
- **Situação:** vigente; substituída em parte pela [DEC-335](#dec-335) (a aprovação do responsável técnico deixou de ser condição do go-live). Responde à Q-CP2-3. O código: o `sql/151` e o `sql/152` (o "Reenviar o onboarding"), os
  workflows 20, 21, 22, 23 e 25; no `rxsync`, o
  `painel/primeiro.js`, o Hoje e a entrada do painel, as duas páginas antigas e o menu da Central. Os testes: o
  `53_cadastro_progressivo_sql151_teste.sql` e os cenários `20_contratar_antigo_recusado.json`,
  `22_token_seguro.json`, `23_golive_espera_aprovacao_rt.json`, `23_golive_link_espera_aprovacao_rt.json`,
  `23_golive_link_com_aprovacao_rt.json`, `25_pago_volta_minimo.json`, `25_pago_volta_concluido.json`,
  `25_pago_volta_antigo.json`, `25_jornada_conectar_dia0.json` e `29_conta_minimo.json`; no `rxsync`, o `onboarding_csp.mjs` e o
  `painel_primeiro_acesso.mjs`.
- **Código antigo:** —
- **Origem:** o pedido do Jean de 07/12/2026 (o CP-5, o CP-6 e o CP-7).
- **Mapa:** [`clientes.md`](mapa/clientes.md), [`painel-novo.md`](mapa/painel-novo.md), [`site.md`](mapa/site.md),
  [`central.md`](mapa/central.md), [`jornadas.md`](mapa/jornadas.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md); o desenho em
  [`docs/front/cadastro-progressivo.md`](front/cadastro-progressivo.md) (seções 1, 2 e 5).

### DEC-302
**O resumo do contrato antes de pagar e os 7 dias para desistir, por escolha da RXSync**
- **Data:** 07/12/2026.
- **Contexto:** as respostas do Jean de 07/12/2026 às Q-RD-6 e Q-RD-7 (J-77 e J-78), que a DEC-240 tinha deixado como
  tarefas jurídicas dele. Desde o CP-3 (DEC-284), o contratar só cria a conta; o passo em que a clínica escolhe o plano,
  a Implantação completa e paga é Conta › Plano e pagamento › "Escolher o plano" (o D6, DEC-283). Em geral, o
  arrependimento do CDC não vale para a clínica que contrata para o próprio negócio; os Termos v12 já dão os 7 dias a todo
  cliente (cláusula 4.8), contados da confirmação do primeiro pagamento no teste grátis.
- **Decisão:**
  - **o resumo do contrato** fica no "Escolher o plano", antes do "Ir para o pagamento", com 4 pontos curtos, na
    linguagem do CFM: **prazo e cancelamento** (segue o ciclo escolhido: no mensal, sem fidelidade, cancela pelo painel
    sem multa, com 30 dias de aviso; no anual, contrato de 12 meses e a diferença para o mensal se sair antes; e os 7
    dias para desistir); **a Implantação completa** (opcional, uma vez só, com a primeira mensalidade, com o valor da
    tabela `precos` que o 24 já manda); **o limite de mensagens** (a franquia desta clínica, que o 24 passa a mandar no
    `assinatura_ver` da conta sem plano, com a regra do "Achar pelo token": a do cadastro ou, vazia, a do Anexo I; contam
    as enviadas e as recebidas, e o que passar só é cobrado com o aceite por escrito); **o que a assistente não faz**
    (diagnóstico, exame, tratamento ou remédio; ela passa à equipe o que é de saúde ou urgente). No fim, o link para os
    Termos de Uso (`/termos/`). Nenhum número escrito à mão: sem a franquia do servidor, o resumo cita o Anexo I;
  - **os 7 dias para desistir:** o site diz que a RXSync devolve o que a clínica pagou se ela desistir em até 7 dias
    depois do primeiro pagamento, por escolha da RXSync, sem citar o CDC: a resposta R-016 ("Como cancelo?") do
    `maria/conhecimento.md` (o FAQ do site e o que a Maria responde) e as condições da página inicial e de `/precos/`;
  - **a devolução continua à mão** (nada muda no Asaas nem nos workflows): a clínica pede por qualquer canal; o Jean
    confere na Central que o primeiro pagamento foi há 7 dias ou menos, estorna no Asaas o que foi pago (a mensalidade e,
    se houver, a Implantação completa), cancela a assinatura lá e, na Central, agenda o cancelamento da clínica para o
    dia; o 30 e o 31 seguem como em qualquer cancelamento;
  - **os Termos não mudam aqui:** a frase sugerida para a v13 vai ao orquestrador (a cláusula 4.8 passa a dizer que os 7
    dias valem por liberalidade da RXSync, também para quem contrata como pessoa jurídica ou para a sua atividade
    profissional, e a cláusula 3 deixa de chamá-los de "direito de arrependimento" das normas de consumo).
  - **o aviso perto do limite** (a cláusula 11.4 dos Termos diz que a RXSync pode avisar): o "Resumo do contrato", a
    resposta R-017 do `maria/conhecimento.md` (a Dúvida "Como as mensagens são contadas?") e a nota das mensagens do site
    dizem "podemos avisar perto do limite", sem prometer o aviso.
- **Por quê:** o resumo antes de pagar, com destaque para o que limita direitos (a pesquisa de 02/12/2026, seção 5.3
  de [`front/pesquisa-design.md`](front/pesquisa-design.md)); os números do servidor não ficam velhos quando o preço
  ou a franquia mudam; prometer o direito do CDC a quem não o tem confundiria a clínica, e a devolução em 7 dias continua
  igual para todas.
- **Descartado:** o resumo no criar a conta do contratar (ali nada é cobrado e não há plano); a franquia escrita no
  `painel/` (mudaria sem o servidor saber); o estorno automático (raro, e mexe no Asaas; fica para quando o Asaas sair do
  sandbox, se o Jean pedir).
- **Situação:** vigente. Substitui, na DEC-240, o "até a resposta da Q-RD-7, o site diz como cancelar, sem prometer o
  arrependimento"; responde às Q-RD-6 e Q-RD-7. O código: o "Preparar assinatura" e o "Resumo da assinatura" do 24; no
  `rxsync`, o `painel/plano.js`, o FAQ (copiado do `maria/conhecimento.md`) e as condições do `index.html` e de
  `precos/index.html`. Os testes: o cenário `24_pagar_ver_sem_plano.json`; no `rxsync`, o `painel_escolher_plano.mjs`.
- **Código antigo:** —
- **Origem:** as respostas do Jean de 07/12/2026 (J-77 e J-78).
- **Mapa:** [`painel-novo.md`](mapa/painel-novo.md), [`financeiro.md`](mapa/financeiro.md),

### DEC-307
**A assistente das clínicas se apresenta em cada conversa nova, não responde "Entendi" a um cumprimento, nunca manda a
mesma frase duas vezes e junta o detalhe novo ao mesmo pedido da equipe**
- **Data:** 07/12/2026.
- **O que aconteceu** (a clínica CLI-904, 07/12/2026, 12h10, com um contato que já tinha conversado com a clínica dias
  antes): ao "Dra. [médica] bom dia", a assistente respondeu "Entendi. Como posso ajudar?", sem dizer quem era; ao
  "A senhora enviou para o Sr. [paciente] as receitas e pedidos médicos on line", "A equipe foi avisada e vai retornar
  por aqui."; e ao "O link da memed não conseguimos abrir", a mesma frase de novo. As execuções de sucesso do 10 não
  ficam guardadas; pelo código, as causas: (1) a "primeira resposta" (DEC-282) olhava a conversa inteira do Chatwoot, e
  como a clínica já tinha respondido àquele contato antes, o prompt dizia "você já se apresentou" e mandava "retomar de
  onde pararam"; (2) o prompt mandava "reagir primeiro" com "Entendi", "Certo", "Que bom", também a um cumprimento; (3)
  mandava, literalmente, "diga que a equipe foi avisada e vai retornar por aqui, e encerre", e o código só conferia a
  pergunta repetida, não a frase; (4) a assistente seguiu
  respondendo depois de acionar a equipe. Pelo código, a terceira resposta só sai depois de um aviso que chegou se a
  pausa estiver desligada ("Não pausar"); nesse caso, a IA chamou a `acionar_equipe` de novo (a frase "A equipe foi
  avisada" vem da ferramenta): **a equipe recebeu 2 avisos no WhatsApp de avisos, a conversa ganhou 2 notas "🔔 Equipe
  acionada", o painel recebeu 2 notificações "Precisam de você" e o chamado de Hoje ficou um só, mas com o motivo
  trocado pelo do link** (o da receita sumiu). A outra explicação possível, sem a execução guardada, é a IA ter dito a
  frase na segunda resposta sem chamar a ferramenta (aí, um aviso só, na terceira). A clínica pediu que a assistente
  sempre diga quem é no começo da conversa.
- **Decisão** (workflow 10 e `sql/146`):
  - **a conversa nova, calculada no fluxo, não pela IA:** o "Montar" lê a hora das mensagens que o Chatwoot devolve; a
    conversa de agora começa no primeiro contato da pessoa ou na primeira mensagem depois de **12 horas sem nenhuma
    mensagem** (proposta: a mesma medida das 12 horas caladas da DEC-272, para a pessoa que volta no dia seguinte ser
    recebida de novo). "Primeira resposta" é a primeira resposta dessa conversa (o "Recebi" fixo continua sem contar). O
    "Verificar silêncio humano" usa a mesma conta para a foto que abre a conversa (ela vai para a IA, que se apresenta);
  - **a apresentação antes de tudo:** na primeira resposta de cada conversa, o prompt traz a frase pronta, montada no
    "Montar" com o nome da assistente tirado da saudação do cadastro e o nome da clínica ("Oi, aqui é a Rúbia, assistente
    virtual da Clínica X."; sem nome na saudação, "Oi, aqui é a assistente virtual da Clínica X."; "do" para consultório,
    instituto, centro e parecidos), com o "Oi" trocado pelo bom dia da pessoa. O nome só conta quando vem seguido de
    vírgula, ponto ou "assistente" ("Aqui é a Rúbia, ...") e não é lugar, cargo nem título ("Aqui é a Clínica Sorriso",
    "Sou a Secretária Virtual" ficam sem nome), nem palavra do nome da clínica ("Aqui é a Odonto, tudo bem?" na clínica
    "Odonto ..." fica sem nome). Se a IA não disser quem é nos dois primeiros balões, o "Preparar a
    resposta" põe essa frase no primeiro balão, com um cumprimento só (o "Bom dia, Maria!" da IA fica no lugar do "Oi").
    Na urgência, o texto da clínica sai sozinho, como antes (o prompt da primeira resposta diz isso);
  - **o cumprimento:** sai do prompt o "reaja primeiro (Entendi, Certo, Que bom)"; entra "mostre que entendeu dizendo o
    assunto com as palavras da pessoa, nunca com uma confirmação vazia sozinha". Quando a pessoa só cumprimentou (o
    cumprimento e, no máximo, um título e até dois nomes com maiúscula, conferido no código; "Bom dia dra receita" não é
    só cumprimento), o "Preparar a
    resposta" tira o "Entendi."/"Certo."/"Ok." e cumprimenta de volta; sem mais nada, "Bom dia! Como posso ajudar?". Na
    mesma conversa, ela pode cumprimentar de volta quem cumprimentou (antes, era proibido), sem se apresentar de novo;
  - **nunca a mesma frase duas vezes:** o prompt traz a última resposta da conversa ("SUA ÚLTIMA RESPOSTA...") e pede
    para não repetir nenhuma frase dela. No código, além da pergunta repetida (DEC-282), a frase de 4 palavras ou mais
    igual (normalizada) a uma das últimas 4 mensagens que saíram nesta conversa, ou o balão igual a uma delas, conta
    como repetição, menos quando a pessoa pede explicitamente para repetir ("pode repetir", "repete", "repita", "de
    novo", "manda outra vez", "qual era mesmo"; a pergunta sozinha, como "Alguém vai me responder?", e o "se repete" de
    uma frase, como "a receita se repete todo mês", não contam): sem ferramenta, pede outra resposta uma vez ("Pedir
    outra resposta", com o aviso da frase); senão, a frase sai, e, se nada sobrar, sai uma frase curta que ainda não saiu
    nesta conversa, **cada uma no máximo uma vez por conversa**: com a equipe acionada ou o pedido com a equipe, "Anotei
    isso também. Já está com a equipe, que te responde por aqui.", "Certo, juntei isso ao seu pedido. A equipe te
    responde por aqui.", "Ficou anotado junto com o seu pedido.", "Pode deixar, está anotado." e "A equipe já tem tudo
    isso e te responde por aqui."; gastas todas, só se a pessoa perguntou ("?"), "Sim, o seu pedido está com a equipe,
    que te responde por aqui." ou "Está com a equipe, sim. A resposta vem por aqui."; sem pergunta, nada sai (o pedido
    já está com a equipe e ela não pediu nada). Sem ferramenta e sem pedido com a equipe, a resposta inteira que era a
    frase igual vira uma confirmação curta que ainda não saiu ("Isso que te passei vale, sim.", "Segue valendo o que te
    passei.", "É isso mesmo, como te passei."). Com outra ferramenta: "Certo!", "Combinado.", "Feito.". **A frase
    repetida nunca sai igual e nunca vira silêncio** (o silêncio só quando todas as frases já saíram e a pessoa não
    perguntou nada). O que saiu em outra conversa (ontem) não conta;
  - **ao passar para a equipe, o assunto:** com `aviso_enviado = true`, a frase diz o assunto com as palavras da pessoa
    ("Entendi, é sobre a receita pela Memed. Já passei para a equipe, que te responde por aqui."), sem nenhum dado de
    saúde além do que ela escreveu (o prompt e o "Responder à IA");
  - **o detalhe novo vai para o mesmo pedido** (`sql/146`): o "Montar" diz ao prompt quando a conversa já tem um pedido
    com a equipe (a nota "🔔 Equipe acionada" das últimas 48 horas, sem resposta da clínica depois), e a IA chama a
    `acionar_equipe` de novo só com o detalhe novo (a descrição da ferramenta deixa de dizer "uma vez por conversa").
    No webhook da ferramenta, antes do aviso, o "Juntar ao chamado aberto" (`rx_chamado_juntar`) junta o motivo ao
    chamado aberto em que a equipe já recebeu o aviso (a coluna nova `equipe_avisada`), e o "Já com a equipe?" responde à
    IA `ja_com_a_equipe = true` ("Responder à IA (detalhe juntado)"): **nenhum outro aviso no WhatsApp de avisos, nenhuma
    outra nota, nenhuma outra notificação e nenhum outro item em Hoje**; o "Precisam de você" mostra os dois assuntos
    juntos ("... Também: ..."). Só junta no chamado avisado ou atualizado na conversa de agora (nas últimas 12 horas, a
    mesma medida); mais antigo, avisa de novo. Juntar atualiza a hora do chamado (ele fica em Hoje 48 horas desde a
    última atualização; a hora em que a assistente volta segue do último aviso, a coluna nova `avisado_em`). **A
    urgência sempre avisa:** nunca é juntada, nem num chamado que já era urgente (o motivo novo vem na frente quando o
    chamado passa a urgente); o chamado aberto só pelo arquivo (DEC-272, sem aviso) não junta, e o primeiro pedido de
    uma pessoa ainda avisa. A `rx_chamado_registrar` passa a juntar o motivo em vez de trocá-lo (completa a DEC-171), e
    ela e a `rx_chamado_juntar` seguram a conversa (`pg_advisory_xact_lock`), para dois pedidos juntos não abrirem duas
    linhas nem perderem um motivo;
  - **a sequência lógica** (pedido do Jean de 09/12/2026, no mesmo PR): a Rúbia responde ao que a pessoa perguntou ou
    pediu, na ordem em que ela escreveu, sem pular nenhum assunto e sem repetir o que já respondeu (a que não souber,
    diz no lugar dela), e se apresenta uma vez só, no começo da primeira resposta da conversa. É regra do prompt
    ("Sequência lógica", em "COMO VOCÊ ESCREVE") e, no que dá para conferir sem a IA, do "Preparar a resposta": a
    apresentação que a IA pôs no meio ou no fim sobe para o primeiro balão, a segunda sai e, depois da primeira resposta,
    sai de qualquer lugar (menos a que responde se ela é pessoa ou robô, quem fala ou o nome dela); a pergunta que fecha
    um balão, com resposta num balão depois dela, vai para o fim, numa linha só dela (não a que o balão seguinte completa,
    como "Se sim, ..." ou um link, nem a do meio do balão: o código olha só a forma). Se respondeu a tudo e na ordem, o código não sabe julgar: fica no prompt e no
    ensaio da Rúbia (seção 8 da `docs/front/rubia-naturalidade.md`), que roda com a chave da OpenAI do 10, numa clínica
    de teste. Os cenários `10_rubia_sequencia_*` e `10_rubia_prompt_sequencia_logica` provam a parte do código e do
    prompt.
- **O que muda nas decisões de antes:**
  - [DEC-272](#dec-272): a "conversa" do arquivo passa a ser a de agora (a foto que chega depois de 12 horas sem
    mensagem vai para a IA, que se apresenta, e não ao "Recebi" fixo); o chamado aberto pelo arquivo, quando a pessoa
    pede uma pessoa depois, fica com os dois motivos (antes, o motivo do pedido trocava o do arquivo). As 12 horas
    caladas depois da clínica não mudam;
  - [DEC-282](#dec-282): a apresentação "uma vez, na primeira resposta" passa a "na primeira resposta de cada conversa"
    (o primeiro contato ou 12 horas sem mensagem), com a frase pronta e a conferência no código; o "reagir primeiro"
    com "Entendi", "Certo", "Que bom" sai; o "proibido cumprimentar de novo" vira "só cumprimentar de volta quem
    cumprimentou"; a conferência da repetição vale também para a frase, não só para a pergunta;
  - [DEC-284](#dec-284): a Q-RN-1 ("na segunda vez, nada sai") continua valendo para a pergunta solta, mas, com a equipe
    acionada ou o pedido com a equipe, sai uma frase curta que ainda não saiu em vez de nada, e a frase
    igual sem equipe vira uma confirmação curta (o silêncio só com todas gastas e sem pergunta da pessoa); o "Certo!" fixo com ferramenta passa a
    variar ("Certo!", "Combinado.", "Feito.") para nunca repetir. A Q-RN-3 ("assistente virtual", sem "(uma IA)") fica.
- **Riscos aceitos:** o detalhe novo só vai para o chamado se a IA chamar a ferramenta de novo (o prompt pede; sem a
  chamada, o detalhe fica só na conversa, que a equipe vê no WhatsApp, e nenhum aviso repetido sai); a conversa nova é
  medida nas mensagens que o Chatwoot devolve (as mais recentes), e a resposta a um lembrete do 11 de menos de 12 horas
  conta como a mesma conversa (sem nova apresentação); uma frase igual de propósito (o mesmo endereço, por exemplo), sem
  a pessoa pedir para repetir, é reescrita ou sai (se sobrar só ela, vira "Isso que te passei vale, sim."); um nome de assistente sem vírgula depois
  ("Aqui é a Rúbia da clínica") fica de fora, e a apresentação sai sem nome; a apresentação pronta pode ficar com o artigo errado num nome de clínica que não começa por uma
  palavra conhecida ("da" é o padrão).
- **Por quê:** a pessoa precisa saber com quem fala no começo de cada conversa (o pedido da cliente e a cláusula 6.3(ii)
  dos Termos, "na primeira interação"), e o prompt sozinho não segurava; "Entendi" para um bom dia e a mesma frase duas
  vezes são o que faz a conversa parecer de robô; e a equipe precisa de um pedido com os detalhes juntos, não de dois
  avisos.
- **Descartado:** deixar a conversa nova para a IA decidir (foi o que falhou); outro número de horas (24 horas deixaria
  sem apresentação quem volta na manhã seguinte; 12 já é a medida da DEC-272); juntar no chamado toda mensagem que
  chega com o pedido aberto, sem a IA (entrariam "obrigada" e "ok" no motivo); mandar um aviso por detalhe (o caso real).
- **Questões abertas:** nenhuma; as 12 horas são proposta e mudam por uma DEC nova, se o Jean preferir outro número.
- **Situação:** vigente. O código: o 10 ("Montar", "Verificar silêncio humano", "Agente IA", "Preparar a resposta",
  "Pedir outra resposta", a descrição da `acionar_equipe`, os nós novos "Juntar ao chamado aberto", "Já com a equipe?"
  e "Responder à IA (detalhe juntado)", o "Avisar equipe no WhatsApp", o "Responder à IA" e o "Registrar chamado no
  painel") e o `sql/146`; os testes: os cenários `10_rubia_*` (o diálogo do caso, com nomes inventados) e o
  `10_chamado_juntar_teste.sql`.
- **Código antigo:** —
- **Origem:** o caso da clínica CLI-904 de 07/12/2026 e o pedido da clínica, trazidos pelo orquestrador.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md) (4.02a e 4.18); a pesquisa e as regras em
  [`docs/front/rubia-naturalidade.md`](front/rubia-naturalidade.md).

### DEC-308
**O índice das decisões vigentes e o `CLAUDE.md` enxuto**
- **Data:** 07/12/2026.
- **Contexto:** o `docs/decisoes.md` passou de 700 KB, e uma sessão que o lê inteiro gasta perto de 200 mil tokens e
  ainda vê as decisões substituídas como se valessem; o `CLAUDE.md` tinha 22 KB (o "Onde paramos", a lista das
  tabelas), lidos em toda mensagem. O ADR 0017 do `saas-standards` (itens 8 e 9, aprovados pelo Jean em 07/12/2026)
  pede o contexto fixo pequeno e as decisões lidas por índice.
- **Decisão:** o `scripts/decisoes_indice.mjs` gera o `docs/decisoes-indice.md` da tabela "Índice" deste registro: só
  as decisões vigentes, uma por linha (o número com a âncora, o assunto, as DEC que a situação cita e as páginas do
  mapa); as substituídas, canceladas, adiadas e concluídas ficam só aqui. O `verificar.mjs` grava o índice quando roda
  na máquina e acusa na CI quando o arquivo não bate com o gerado ("Rode: node scripts/decisoes_indice.mjs"), o que
  também resolve um conflito de Merge no índice. As sessões leem o índice e buscam o trecho da DEC com grep, nunca este
  arquivo inteiro (a regra está no `CLAUDE.md`). O `CLAUDE.md` fica só com a regra que vale sempre, em seções curtas:
  o "Onde paramos" saiu para o `docs/onde-paramos.md`, a lista das tabelas fica só no `docs/mapa/banco.md` (seção 8), e
  os servidores e as credenciais, no `docs/inventario.md`, cada um com um ponteiro de uma linha. O `CLAUDE.md` do
  `rxsync` (público) saiu enxuto no mesmo par, com o detalhe apontado para os documentos de lá.
- **Por quê:** o índice tem cerca de 7% do tamanho do registro e só o que vale; o registro continua inteiro e igual. O
  `CLAUDE.md` caiu de 22 KB para cerca de 10 KB. A prova com 12 tarefas fixas (o próximo SQL, o push na `main`, a
  Issue, o workflow citado, o preço, o plano no workflow, a cópia antes de editar, o caminho do painel, o CFM, o
  `index.html` do painel, o Merge e a Política), respondidas com o arquivo antigo e com o novo, deu as mesmas decisões;
  o que mudava a resposta voltou ao `CLAUDE.md`.
- **Descartado:** o número da linha no índice (muda a cada DEC nova e criaria conflito em todo PR); o índice escrito à
  mão; `@import` no `CLAUDE.md` (carrega junto e não economiza).
- **Questões abertas:** nenhuma.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o ADR 0017 do `saas-standards` (itens 8 e 9), pedido pelo orquestrador.
- **Mapa:** —

### DEC-309
**A medição do cache de prompt da OpenAI, sem mudar o que o modelo vê**
- **Data:** 07/12/2026.
- **Contexto:** o ADR 0017 do `saas-standards` (item 10, aprovado pelo Jean) pede o cache de prompt na IA do produto,
  com uma condição absoluta: nada pode mudar a forma como a Rúbia, as assistentes e as sessões respondem. A IA do RXSync
  é a OpenAI (`gpt-5.6-luna`), em 4 chamadas: o 10 (a Rúbia) e o 13 (a assistente de gestão), pelo nó do agente do n8n, e
  o 06 (a IA da Central) e o 40 (o mini teste), por pedido HTTP. Na família GPT-5.6 o cache é automático (modo
  `implicit`): ler do cache custa 0,1× a entrada e **gravar custa 1,25×**, e o consumo vem em
  `usage.prompt_tokens_details.cached_tokens` e `.cache_write_tokens` (documentação da OpenAI lida em 07/12/2026). Hoje
  nenhum desses números é guardado: o 06 soma só o `prompt_tokens`, e as execuções que dão certo não ficam no n8n.
- **Decisão:** primeiro medir, sem mudar o texto que o modelo vê (`sql/156`):
  - o 06: a `rx_central_ia_passo` soma também o `cached_tokens` e o `cache_write_tokens` (as colunas `tokens_cache` e
    `tokens_cache_escrita` da `central_ia_pedidos`), e a `rx_central_ia_fim` grava os dois no `central_registro.detalhe` da
    pergunta, ao lado do `tokens_entrada` e do `tokens_saida`. O que volta à Central não muda; Métricas fica como está;
  - o 40: o "Ler resposta" lê os três números do usage e o "Salvar conversa" soma na linha do `mini_teste`
    (`tokens_entrada`, `tokens_cache` e `tokens_cache_escrita`), só números, apagados em 90 dias com o teste;
  - o 10 e o 13 não mudam: o nó do agente não entrega o usage ao workflow; medem-se pelo painel de uso da OpenAI (o
    `gpt-5.6-luna` inteiro, menos o que o 06 e o 40 passam a gravar).
  Os cenários `06_medir_cache_pedido_igual.json` e `40_medir_cache_pedido_igual.json` conferem que o corpo do pedido à
  OpenAI (as mensagens e as ferramentas) fica igual, byte a byte, ao de antes (no 06, menos a data do dia, que já muda
  sozinha).
- **Por quê:** a condição do ADR: nada que o modelo lê muda. Com os números, dá para decidir com dado se o cache
  automático economiza ou custa mais (a gravação a 1,25× sem leitura depois) em cada chamada.
- **Descartado (fica para depois, só com a medição e as respostas do Jean):** o `prompt_cache_options` com o modo
  `explicit` sem ponto de corte, que desliga a gravação onde ela não se paga (não muda o texto, mas muda o custo; decidir
  com os números); o `prompt_cache_key` (no GPT-5.6 não muda o acerto, só separa a contabilidade); e qualquer mudança
  na ordem do texto (as partes que mudam, como o nome da clínica, a primeira resposta e a hora com minuto, para o fim
  das instruções), que poderia mudar a resposta e por isso só entra com fluxograma e um conjunto de comparação de
  respostas.
- **Questões abertas:** as do Jean na descrição do PR (o painel de uso da OpenAI como o "antes"; uma chave por
  workflow para separar o 10 e o 13; o modo `explicit` onde a gravação não se paga).
- **Situação:** vigente. O código: o `sql/156` e o 40 ("Ler resposta" e "Salvar conversa"); os cenários
  `06_medir_cache_pedido_igual.json` e `40_medir_cache_pedido_igual.json`.
- **Código antigo:** —
- **Origem:** o pedido do orquestrador, aprovado pelo Jean pelo ADR 0017 (item 10).
- **Mapa:** [`central.md`](mapa/central.md), [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md),

  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-303
**A retomada do cadastro por e-mail (o CP-6 do cadastro progressivo)**
- **Data:** 07/12/2026.
- **Contexto:** a seção 5 do plano do cadastro progressivo (DEC-263 e DEC-265): o e-mail a todos os que pararam, um só
  junto do 1º contato da Maria e a cadência inteira a quem não tem WhatsApp válido; o "parar" na hora e para sempre; a
  conta sem WhatsApp conectado com a oferta de ajuda da Maria; o cadastro parado antes da conta apagado 30 dias depois
  do último contato; primeiro as clínicas do meio do cadastro antigo (DEC-281). O CP-5 (DEC-301) deixou o painel abrir
  no ponto em que cada uma parou.
- **Decisão:**
  - **o workflow 47** ("Site - Retomada do cadastro"), de 15 em 15 minutos, pede ao banco as vezes a mandar
    (`rx_retomada_lote`, até 30 por rodada), já reservadas e com o e-mail pronto, e grava o envio (`rx_retomada_gravar`,
    só com o id do Resend). Os três passos: o criar a conta (o link do `contratar.html`), "Sobre a clínica" e "Conectar
    o WhatsApp" (o link do painel, que abre no passo, DEC-301). O começo é o último código pedido (antes da conta) ou o
    aceite (depois); o cadastro antigo conta do dia em que a retomada ligou, vem primeiro e fica de fora depois de 30
    dias. A 1ª vez 1 hora depois do começo; a quem não tem WhatsApp válido, também a 2ª (às 9h do dia útil seguinte) e a
    3ª (às 9h do 4º dia corrido ou, se ele não for dia útil, do dia útil seguinte). A 2ª e a 3ª só saem em dia útil, das
    9h às 21h (fora disso, esperam as 9h do dia útil seguinte), com 12 horas depois da anterior. **O teto é do
    cadastro**, somando antes e depois da conta (o e-mail mandado, o reservado e o lembrete do 25): um e-mail a quem tem
    WhatsApp válido e até 3 a quem não tem, todos em até 5 dias do primeiro, como a Política v33 promete (mudou o código,
    não o texto). O lembrete do conectar do 25 já mandado conta como a 1ª vez, e o envio da retomada marca o do 25 (nada
    em dobro). Fora: a clínica interna, o que já está no ar, quem disse que não quer e quem a Maria bloqueou (o 46, a
    pessoa que saiu dela: o "pare" dito à Maria chega por ali);
  - **o "não quero receber"** em todo e-mail: o link do rodapé leva à página `parar-de-receber.html` (do `rxsync`), que
    só manda no botão (um leitor de e-mail que abre o link sozinho não tira ninguém), e o cabeçalho `List-Unsubscribe`
    com o `List-Unsubscribe-Post` (um toque no Gmail). Os dois chamam o `POST /webhook/retomada/parar` do 47
    (`rx_retomada_parar`), que responde sempre a mesma coisa. Fica só o SHA-256 do e-mail, para sempre
    (`retomada_parar`); os links valem 60 dias;
  - **a consulta à Maria, uma lista de permissão** (a API dela, `POST /webhook/api/v1/leads`, com a mesma chave dos
    eventos): cada e-mail pergunta antes, pelo código do cadastro (`ref_externa`); se ela não acha por ele e há WhatsApp
    válido, o 47 pergunta de novo pelo `telefone`. O e-mail nunca vai à consulta. A `rx_retomada_decidir` só manda se a
    Maria não achou a pessoa, ou se achou, a pessoa não parou, a etapa é `a_contatar`, `contatado` ou `sem_resposta` e o
    último contato tem mais de 72 horas (na `a_contatar`, também sem contato nenhum). Qualquer outra etapa
    (`interessado`, `lead`, `agora_nao`, `sem_interesse`, as de conversa e a que a função não conhece) não manda; a
    consulta que falha (sem resposta, fora de 2xx ou com a hora ilegível) não manda; quem parou com ela não recebe mais,
    para sempre (o "parar" do e-mail é gravado). **Sem a consulta, nada sai:** sem a URL ou a chave da Maria na
    `config_segredos`, ou com a `retomada_consulta_maria` desligada, a decisão é não mandar, nunca mandar;
  - **o "pare" dito à Maria:** vale para o e-mail de dois jeitos, sem mudar o contrato com ela: o aviso da pessoa que
    saiu (o 46, `maria_bloqueados`) grava na hora o resumo do e-mail do cadastro dela no "parar" da retomada (o gatilho
    `rx_retomada_maria_saiu`, pelo código e pelo telefone), para sempre, e um cadastro novo com o mesmo e-mail e outro
    telefone não recebe nada; e a consulta que devolve `parou: true` grava o "parar" do e-mail para sempre. O que a Maria não contou ainda (o "pare" entre o aviso dela e a
    consulta seguinte) é pego pela própria consulta, antes de cada e-mail;
  - **a conta sem WhatsApp conectado:** a chave `retomada_maria_conectar` põe na fila da Maria o `onboarding.parado`,
    com a etapa `conectar_whatsapp` e os dias parados, uma vez por conta (a conta nova "Em implantação", entre 1 hora e
    5 dias depois do aceite). Sem campo novo na API da Maria (o contrato do `sql/135`): o evento leva, como todo
    `onboarding.parado`, o nome, o WhatsApp e o e-mail do responsável (`pessoa.email`) e o nome da clínica, e a
    Política v33 diz isso; o texto da oferta de ajuda é dela;
  - **a limpeza** (uma vez por dia, na `rx_retomada_lote`): os dados pessoais do "Lead sem aceite" que a retomada
    alcançou saem 30 dias depois do último contato que a RXSync conhece, pelo e-mail (o último da retomada que saiu) ou
    pelo WhatsApp (o último aviso à Maria, na `maria_saida`, e o último contato que a consulta dela contou,
    `maria_contato_em`), como a seção 8 da Política diz (o status vira "Dados apagados"); o registro dos envios, em 12
    meses;
  - **o aviso interno:** o "Notificar (retomada)" do 47, pelo 02, em Alertas, quando a consulta à Maria ou o Resend
    falham 3 vezes numa hora (`rx_retomada_alerta`), no máximo um aviso a cada 3 horas, sem dado pessoal;
  - **a Política v33** (`sql/154`: a `rx_politica_vigente` com a v33, aceitando a v32; a v31 sai das aceitas) diz o e-mail da retomada com as duas bases (a preliminar do contrato e o legítimo interesse, a
    Q-CP-6), o "não quero receber" guardado para sempre, a consulta à Maria (pelo código e, se preciso, pelo WhatsApp;
    nunca pelo e-mail; sem ela, nenhum e-mail), o "pare" e o que vai no aviso à Maria; o teste de balanceamento está em
    [`lgpd/retomada-balanceamento.md`](lgpd/retomada-balanceamento.md);
  - **tudo nasce desligado:** as chaves `retomada_email`, `retomada_consulta_maria` e `retomada_maria_conectar` da
    `central_config` (só por SQL), vazias. Liga por um PR de SQL, depois do ok do Jean ao teste de balanceamento e, para
    a consulta, depois de a Maria confirmar o direito "consulta" na chave da RXSync e a regra acima.
- **Por quê:** o e-mail devolve à pessoa o link do ponto em que parou, sem somar contatos à cadência da Maria; a
  consulta evita o e-mail a quem já está falando com ela ou disse "pare"; na dúvida, não manda; o "não quero receber"
  só no botão e o resumo do e-mail não guardam nada além do necessário.
- **Descartado:** a lista de bloqueio (só as etapas de conversa não mandavam; uma etapa nova da Maria mandaria e-mail a
  quem conversa com ela); mandar sem a consulta, com a fila da Maria desligada; o teto por fase (um e-mail antes e
  outro depois da conta passaria do que a Política promete); um campo
  novo na API da Maria para o conectar (o `onboarding.parado` com a etapa basta); o "não quero receber" ao abrir a
  página (os leitores de e-mail abrem links sozinhos); mandar quando a consulta à Maria falha.
- **Situação:** vigente, desligada até as chaves; a espera pelos Termos v14 por clínica foi substituída pela DEC-332 (a `ia_claude_todas` basta, `sql/178`). O código: o workflow 47, o `sql/153`; no `rxsync`, a
  `parar-de-receber.html` e a Política v33. Os testes: o `47_retomada_teste.sql` e os cenários `47_*.json`; no `rxsync`,
  o `parar_de_receber.mjs`.
- **Código antigo:** —
- **Origem:** o plano do cadastro progressivo (CP-6); a regra do Jean de nunca mandar e-mail a quem conversa com a Maria,
  e os bloqueios da revisão independente de 07/12/2026 (a lista de permissão, a segunda consulta pelo WhatsApp e nada
  sem a consulta).
- **Mapa:** [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-304
**A medição do cadastro progressivo em Central › Crescimento (o CP-7)**
- **Data:** 07/12/2026.
- **Contexto:** a seção 6 do plano do cadastro progressivo: os indicadores com as metas iniciais, por coorte de semana, em
  Central › Crescimento. Até aqui, o banco não guardava a hora em que a clínica conectava o WhatsApp, pagava pela
  primeira vez ou recebia a primeira resposta da assistente (o `data_golive` é só o dia, e o `asaas_ultimo_pagamento`
  é o último).
- **Decisão:**
  - **os marcos** (`cadastro_marcos`, `sql/155`): a primeira vez que cada clínica passa pela conta criada, pelo
    WhatsApp conectado (o go-live do 23, que só acontece com o WhatsApp conectado), pelo plano escolhido, pelo primeiro
    pagamento (pelo Asaas ou combinado fora dele) e pela primeira resposta real (a primeira mensagem enviada a um
    paciente depois do go-live, pela `uso_mensagens`), com a hora; gravados por gatilhos, só na primeira vez, nunca da
    clínica interna. Sem dado pessoal; saem em 25 meses. Os de quem já existe entram uma vez, pelo que o cadastro
    guarda, marcados como aproximados;
  - **a coorte** é a semana (segunda a domingo) do primeiro código pedido no e-mail (a `conta_codigos`, que guarda 90
    dias: até 12 semanas), fora quem já tinha conta;
  - **a tela:** no Crescimento de 30 dias, depois dos leads, o resumo das 4 últimas semanas fechadas (fechada = 14 dias
    depois do começo dela, para a primeira resposta ter os 7 dias): começou → conta (meta 60%), conta → WhatsApp em 24
    horas (50%), primeira resposta em 7 dias (35%), conta → pagou (6%), parados que receberam a retomada e voltaram
    (10%) e a mediana da conta à primeira resposta (menos de 24 horas), cada um com "na meta" ou "abaixo da meta"; e
    "Cadastro por semana", uma linha por semana, com os códigos pedidos e usados, a retomada e a mediana do dia do
    pagamento; a semana atual fica "em andamento". Sem botão novo e sem chave nova (a `tela_funil`);
  - **o que fica para depois** (um PR com o 24): o QR mostrado e lido, o "Escolher o plano" aberto sem concluir; o tempo
    por campo do formulário seria o Google Analytics (só com o aceite dos cookies), fora daqui.
- **Por quê:** a hora de cada marco é o que permite medir "em 24 horas" e "em 7 dias"; o gatilho grava sem mudar
  nenhum workflow; a coorte pela semana do código é o começo de verdade do cadastro novo; o resumo só com semanas
  fechadas não mostra uma queda falsa na semana que ainda corre.
- **Descartado:** medir pelo `data_golive` e pela `uso_mensagens` (só o dia); a coorte pela semana da conta criada
  (esconderia quem parou antes da conta); um gráfico (poucas semanas ainda; a lista basta).
- **Situação:** vigente. O código: o `sql/155`; no `rxsync`, o `central/fonte/06_telas.js` (a `medicaoCadastro`). Os
  testes: o `56_medicao_sql155_teste.sql`; no `rxsync`, o `central_acoes.mjs` e o `central_telas.mjs`.
- **Código antigo:** —
- **Origem:** o plano do cadastro progressivo (CP-7, seção 6).
- **Mapa:** [`central.md`](mapa/central.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-310
**"Conectar o WhatsApp" pergunta qual número vai atender, antes do código**
- **Data:** 08/12/2026.
- **Contexto:** um caso real de 07/12/2026. Uma clínica criou a conta e, no primeiro acesso do painel, no "Conectar o
  WhatsApp", o painel pediu o código de pareamento para o WhatsApp do cadastro, que era o celular pessoal da dona, não o
  da clínica; ela precisou mandar e-mail. A causa, no código: o criar a conta pede um WhatsApp só (o `telefone`), o
  mínimo (`rx_conta_minimo`, `sql/136`, DEC-280) copia esse número para o WhatsApp da clínica (`numero_whatsapp`), e o
  workflow 23 pede à Evolution o código de números para o `numero_whatsapp`, sem perguntar. O QR não tinha o problema
  (conecta o celular que lê), mas no celular da clínica o painel mostra o código de números (DEC-251). E a regra de um
  teste por WhatsApp (DEC-280) só conferia o número do criar a conta: o número que de fato ia atender só passava a contar
  depois do go-live, e nada o conferia antes.
- **Decisão (pedido do Jean de 08/12/2026, trazido pelo orquestrador):**
  - **a pergunta:** no "Conectar o WhatsApp" do primeiro acesso, antes do código, "Qual número vai atender os
    pacientes?", com o WhatsApp do cadastro como sugestão e "Outro número" com o campo para digitar; a ação principal é
    "Pedir o código". O código de números sai para o número escolhido, e o QR continua como alternativa ("Mostrar o
    código QR"). Na tela do código, "Trocar o número" volta à pergunta;
  - **o número escolhido vira o WhatsApp da clínica** (`numero_whatsapp`, com o 55): o painel manda o número ao 23 no
    pedido do código (`qr`), e a `rx_conexao_numero` (`sql/157`) confere o número (o DDD sem zero e o número; com 11
    dígitos, o 9 na frente), só aceita o dono, pela sessão, e só antes do go-live, e grava. No go-live, o 23 continua gravando o número que conectou de fato. O
    WhatsApp do cadastro (`telefone`, o "Telefone do responsável" em Conta › Contato e responsável técnico) não muda:
    fica como o contato de quem criou a conta;
  - **o teste grátis conta pelo número que vai atender:** na conta em teste, o número escolhido que já está noutro
    cadastro que testou, foi ao ar, teve os dados apagados ou passou do lead é recusado com a mesma frase do criar a conta
    ("Não deu para começar um teste novo com este WhatsApp."), sem dizer de quem é, e a tela volta à pergunta. Gravado, o
    número escolhido passa a contar para o criar a conta de outra pessoa (a `rx_conta_whatsapp_usado` já olha o
    `numero_whatsapp`). O contratado do cadastro antigo, que não tem teste, escolhe sem essa regra;
  - **o limite de pedidos:** cada número escolhido é um pedido de código que sai à Evolution. Até 5 por hora e 10 por
    dia por clínica, contados no `painel_registro` (evento `conexao_numero`, só os 4 últimos dígitos), antes da regra do
    teste, para a recusa do número repetido também contar. Passado o limite, a recusa curta no campo do número ("Muitas
    tentativas. Tente de novo daqui a uma hora." ou "Muitas tentativas hoje. Tente de novo amanhã."), sem conferir o
    número nem pedir código. Assim a pergunta não serve para descobrir quais números já testaram (o criar a conta já tem
    o limite dele, no `sql/136`) nem para mandar código sem parar a números de terceiros, o que poderia fazer o WhatsApp
    marcar o número da RXSync na Evolution;
  - **o menor conserto possível:** a `rx_conta_minimo` não muda (os PRs abertos do CP-5 a refazem); o "Ler cadastros
    (link)" do 23 chama a `rx_conexao_numero`, e o "Achar cliente" usa o número escolhido no código de números ou devolve
    a recusa (com o `campo`, pelo "Responder erro").
- **Por quê:** quem cria a conta nem sempre tem na mão o WhatsApp que atende; perguntar na hora do código, com a
  sugestão, é o lugar natural (é ali que o número importa) e custa um toque a mais só para quem usa outro número.
  Conferir o teste pelo número que atende fecha a brecha de testar de novo com outro celular pessoal.
- **Descartado:** perguntar o número da clínica já no criar a conta (muda o contratar e a Política juntos, e o caso é
  urgente); tirar a cópia do `telefone` na `rx_conta_minimo` (conflita com o CP-5, e a pergunta já resolve); uma coluna
  nova no `cadastro` (o `telefone` já é o contato do responsável, e o `numero_whatsapp`, o número que atende).
- **Questões abertas:** pela câmera (o QR), o celular que lê pode ser de outro número que não o escolhido; o go-live
  grava o número que conectou, mas não confere de novo o teste grátis por ele. Sugestão: no go-live da conta em teste,
  se o número que conectou já fez um teste, o go-live espera e o painel avisa (precisa do ok do Jean ao fluxo).
- **Situação:** vigente. Substitui em parte a [DEC-280](#dec-280) (o número do WhatsApp no mínimo e o teste contado só
  pelo criar a conta). O código: o `sql/157` (a `rx_conexao_numero`), o 23 (o "Porteiro", o "Ler cadastros (link)", o
  "Achar cliente" e o "Responder erro") e o `painel/primeiro.js` do `rxsync`; os testes: o
  `57_conectar_numero_sql157_teste.sql`, os cenários `23_conexao_numero_escolhido`, `23_conexao_numero_repetido`,
  `23_conexao_numero_depois_golive`, `23_conexao_numero_limite`, `23_conexao_numero_equipe` e
  `23_conexao_numero_sessao_vencida`, e o `painel_whatsapp_numero.mjs` do `rxsync`.
- **Código antigo:** —
- **Origem:** o caso de 07/12/2026, trazido pelo orquestrador em 08/12/2026.
- **Mapa:** [`clientes.md`](mapa/clientes.md), [`banco.md`](mapa/banco.md), [`painel-novo.md`](mapa/painel-novo.md),
  [`funcionalidades.md`](mapa/funcionalidades.md); o desenho em
  [`docs/front/cadastro-progressivo.md`](front/cadastro-progressivo.md).

### DEC-311
**Reservio: a agenda conferida reserva por reserva, e nenhum lembrete sem a conferência**
- **Data:** 08/12/2026.
- **Contexto:** o incidente de 07/12/2026 na CLI-904
  ([registro](incidentes/2026-12-07-reservio-agenda-parada.md)): consultas canceladas ou remarcadas no Reservio
  continuavam na agenda da RXSync, o lembrete saiu para duas delas, e as consultas novas de lá não apareciam. O 12 rodava
  de 2 em 2 minutos, mas lia a lista das reservas pela data de atualização (ordem que a documentação não mostra) e parava
  na primeira antiga: a reserva nunca alterada (com a data vazia), a remarcação (que muda o evento, não a reserva) e a
  reserva apagada não chegavam. O 11 mandava o lembrete sem perguntar ao Reservio.
- **Decisão:**
  - a leitura da lista é pela data de criação (a da documentação) e traz o que é novo; a reserva que vem sem o horário não
    deixa o marco andar, até 30 rodadas seguidas: aí o marco anda, a consulta dela vira a tarefa "conferir" e a RXSync é
    avisada;
  - o que muda ou some no Reservio se vê **conferindo reserva por reserva**: a cada rodada, até 25 consultas (as das
    próximas 48 horas de 10 em 10 minutos, até 60 dias de 6 em 6 horas), parando na primeira sem resposta. Cancelada:
    sai da agenda; outro horário: muda, com os lembretes e a presença recomeçando;
  - **nenhum lembrete sem conferência**: em clínica com o Reservio, o 11 só manda o lembrete de consulta que o Reservio
    confirmou há menos de 15 minutos. As outras vão, num ramo à parte que não segura os lembretes das outras clínicas, à
    conferência do 12 (até 20 por rodada; o 12 espera o Reservio até 5 segundos e, depois de uma falha, não chama mais o
    Reservio para aquela clínica por 3 minutos); nessa rodada nada sai, e o que ficou conferido sai na seguinte. O
    Reservio sem resposta, a consulta sem reserva, a reserva não encontrada ou o 12 com erro: a clínica vê "Confira no
    Reservio (o lembrete não saiu)" em "Precisa de você" e no WhatsApp de alertas, mas só a partir da segunda falha
    seguida da clínica (`conferir_falhas`) ou quando o lembrete está para se perder (menos de 30 minutos, também o que
    passou do teto de 20); a tarefa sai sozinha quando a conferência der certo. Uma rodada do 11 por vez (`rx_rodada_reservar`, a vez vale 8 minutos). Com o Reservio ligado,
    a pesquisa de satisfação só vai para a consulta do Reservio conferida a partir de 1 hora antes do início;
  - "não existe mais" só cancela pela rodada do 12, nunca pela conferência antes do lembrete; depois de a leitura de uma
    reserva pelo código ter dado certo uma vez naquela conexão (ela não tem página na documentação; a prova volta a zero
    com outro negócio ou outro token); e só na segunda vez, numa rodada pelo menos 10 minutos depois da primeira, e só se, nessa mesma
    rodada, alguma reserva foi achada e menos da metade não foi encontrada (senão vale como "sem resposta": uma falha
    geral da leitura pelo código não cancela a agenda; quando a rodada só confere marcadas, vão junto até 2 reservas sem
    marca da clínica, como testemunhas). Quando
    5 ou mais somem de uma vez (mais da metade), a primeira vez espera 1 hora e a RXSync é avisada, no máximo uma vez
    por dia por clínica; na segunda vez a proporção não vale mais, para a trava não ficar presa;
  - cada correção fica em `integracao_correcoes`, só com os códigos, por 90 dias (a limpeza vale para todas as clínicas);
  - no Merge, o `sql/158` faz toda integração do Reservio ler tudo de novo e conferir toda consulta dos próximos 60 dias,
    sem apagar nada; no fim (ou em 6 horas, dizendo o que faltou), a Central › Avisos recebe os números de cada clínica.
- **Por quê:** o pior erro possível para uma clínica é mandar ao paciente a confirmação de uma consulta que não existe.
  Sem webhook no Reservio, só a conferência de cada reserva vê o que foi apagado ou remarcado; e, na dúvida, não mandar é
  o lado seguro, desde que a clínica saiba.
- **Descartado:** reler a lista inteira a cada rodada (não vê a reserva apagada e gasta chamadas numa agenda grande);
  mandar o lembrete quando o Reservio não responde (repetiria o incidente); cancelar pela primeira resposta "não
  encontrada" (uma leitura que não funcione lá cancelaria a agenda inteira); confirmar o sumiço pela lista de eventos
  (`GET /events` com filtro por data: o filtro não tem página na documentação); o 11 esperar a resposta do 12 para
  mandar o lembrete na mesma rodada (o Reservio lento seguraria os lembretes de todas as clínicas, e o lembrete
  dependeria de juntar cada resposta do 12 ao seu item); a trava da rodada por `pg_try_advisory_lock` (o n8n usa
  conexões em pool: a trava de sessão pode ficar presa numa conexão, e a de transação acaba antes da rodada).
- **Questões abertas:** nenhuma. A leitura pelo código e os limites de chamadas do Reservio se confirmam na primeira
  conferência geral da CLI-904 (o aviso diz se a leitura pelo código não deu certo).
- **Situação:** vigente. Fecha o R-14 da #220 (o caso da CLI-904 é o teste, nos dois sentidos). O código: o `sql/158`, os
  workflows 11 e 12 e o painel do `rxsync` (o nome da tarefa `conferir`); os testes: os cenários `12_rsv_conf_*`,
  `12_rsv_lembrete_*`, `12_rsv_painel_conectar_*_prova`, `12_rsv_sync_nova`, `12_rsv_sync_reserva_sem_horario`,
  `12_rsv_sync_marco_30_rodadas`, `11_lembrete_*reservio*`, `11_rodada_*` e `11_pesquisa_reservio_*`, e o
  `12_reservio_conferir_teste.sql`. A ordem do Merge: o `rxsync` primeiro (sem ele, a tarefa apareceria com o código cru,
  "conferir"), depois o `rxsync-sistema`.
- **Código antigo:** —
- **Origem:** o incidente de 07/12/2026 na CLI-904, trazido pelo orquestrador.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md) (seções 11 e 12), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md); o registro em [`incidentes/`](incidentes/LEIA-ME.md).
- **Completada por:** [DEC-312](#dec-312) (o que entra: a leitura pela data da consulta e a contagem do dia).

### DEC-312
**Reservio: a consulta nova entra pela data da consulta, e a RXSync conta "Reservio hoje / RXSync hoje"**
- **Data:** 08/12/2026.
- **Contexto:** o incidente da CLI-904 continuou depois do Merge da DEC-311 (00h30 de 08/12): às 8h10 a clínica tinha 3
  consultas no Reservio para o dia e a RXSync mostrava só uma ([registro](incidentes/2026-12-07-reservio-agenda-parada.md)).
  A DEC-311 consertou o que sai (cancelada, remarcada, apagada) e o lembrete, mas o que entra ainda dependia só da lista
  de reservas pela data de criação, e o `sql/158` tinha mandado toda clínica reler essa lista do começo. Lido no código
  (o 12 não guarda execuções e não há acesso ao banco daqui), três caminhos deixavam a consulta de fora:
  1. **a releitura geral parada**: enquanto ela não termina, a rodada só lê as páginas antigas (do link onde parou), nunca
     a primeira; e cada página com uma reserva antiga cujo horário não existe mais segurava a releitura no lugar por 30
     rodadas (1 hora). Numa agenda com anos de reservas, a releitura levava horas, e a reserva criada depois do Merge,
     ou a de hoje criada há muito tempo, esperava;
  2. **a cancelada na RXSync e remarcada no Reservio**: a regra da gravação mantinha cancelada a consulta com a tarefa
     "Cancele no Reservio" mesmo quando o Reservio a tinha ativa em outro horário; a leitura pela criação não lê a reserva
     de novo e a conferência só olha as confirmadas: ficava cancelada para sempre;
  3. **a reserva criada no meio da releitura** (mais nova que a página em que ela começou): no fim, o marco ficava no
     começo da última rodada, e ela nunca era lida. E a consulta cancelada de outro lugar (painel, importação), no mesmo
     horário e telefone, impedia a reserva nova de entrar (ou prendia a reserva nela, cancelada).
  Não havia como medir de fora: nenhuma contagem "Reservio x RXSync" existia.
- **Decisão:**
  - **a leitura pela data da consulta**: de 10 em 10 minutos, o 12 lê a lista de horários (eventos) do Reservio do mais
    longe para o mais perto (`sort=-start`, a ordem genérica da documentação) de 60 dias à frente até o começo de hoje,
    no fuso da clínica, 10 páginas por rodada (a lista longa continua na rodada seguinte, `janela_link`). Cada horário é
    casado com uma consulta ligada a uma reserva (mesmo início, mesmo profissional). O que não casa tem as reservas
    buscadas pelo horário (`filter[booking.event.id]`, o filtro da documentação; se não trouxer, `filter[event.id]`), até
    10 por rodada (a primeira falha do Reservio, 429 ou erro do servidor, para as buscas da rodada), e só vale a reserva
    cujo horário é o pedido (filtro ignorado não traz nada errado). A reserva achada
    vai para a mesma gravação da leitura pela criação. Horário com reserva cancelada ou sem reserva não é buscado de novo
    por 6 horas (`janela_ignorar`). A cancelada na RXSync no mesmo horário (a tarefa "Cancele no Reservio") não é
    buscada;
  - a ordem é conferida: se a lista não vier do mais longe para o mais perto (também entre as rodadas), a leitura pela
    data para, grava o erro e avisa a Central uma vez só (quando o erro aparece); a próxima tentativa é 1 hora depois. O
    mesmo vale para o 429 e para mais de 100 páginas sem chegar a hoje (a lista não tem filtro por data na documentação,
    e uma série que se repete muito à frente custa páginas: os horários depois dos 60 dias são pulados). A leitura pela
    criação e a conferência seguem;
  - **a contagem do dia**: no fim de cada leitura pela data, `integracoes_agenda.janela_contagem` guarda, só com
    números, "Reservio hoje" (os horários de hoje com reserva ativa, ou ainda sem a reserva lida) e "RXSync hoje" (as
    consultas confirmadas ligadas a uma reserva, depois da rodada), com o detalhe (casadas, trazidas, canceladas lá,
    canceladas aqui e ativas lá, adiadas, fora da integração, só na RXSync). O horário cuja busca voltou vazia (nenhuma
    reserva: bloqueio, pausa, folga) não é consulta: aparece à parte ("ocupados sem paciente") e não conta, mas a
    contagem não diz "igual" enquanto ele existir: diz "confira com a clínica". O horário cuja busca trouxe só reservas de
    outros horários ("filtro ignorado") conta em "Reservio hoje": a contagem fica diferente. Vai à Central › Avisos
    na primeira vez, quando fica diferente (no máximo a cada 6 horas) e quando volta a ficar igual (a contagem anterior
    com erro conta como diferente: a primeira leitura boa depois de um erro avisa na hora);
  - **a releitura geral não para** numa reserva sem horário (o marco parado de 30 rodadas vale só para a leitura pela
    criação) e, no fim, o marco volta ao começo dela (`leitura_inicio_em`);
  - **a cancelada na RXSync volta** quando o Reservio a tem ativa em outro horário (a equipe remarcou lá em vez de
    cancelar): confirmada no horário novo, com a tarefa "Cancele no Reservio" encerrada e a correção contada como
    "mudou". No mesmo horário, continua cancelada (a tarefa espera a equipe); cancelada na própria rodada, também. Sem o
    horário do Reservio guardado (consulta ligada pela `rx_agenda_ligar_reserva` ou de antes do `sql/078`), vale o
    início da consulta: a releitura não traz de volta a consulta que o paciente cancelou;
  - a consulta cancelada de outro lugar não impede a reserva nova nem a prende (`rx_agenda_ligar_reserva` e a gravação
    só olham consulta confirmada, `sql/159`);
  - no Merge, o `sql/159` faz a releitura que estiver no meio contar do `sql/158` e volta 1 dia o marco das leituras
    completas; a primeira leitura pela data roda na primeira rodada.
- **Por quê:** "a consulta nova aparece" não pode depender de uma única leitura cujo marco pode passar por cima de uma
  reserva. A lista de horários vê a agenda do jeito que a clínica vê (o dia), e a contagem diz, sem dado de paciente, se
  as duas agendas batem.
- **Descartado:** um filtro por data na lista de horários ou de reservas (`filter[from]`/`filter[to]` só têm página nas
  rotas de disponibilidade; mandado a uma rota que não o aceita, o Reservio poderia ignorar e a leitura concluiria
  errado); reler a lista de reservas inteira a cada rodada (não diz o dia e gasta chamadas); pôr a consulta na agenda só
  pelo horário, sem a reserva (sem o paciente e sem o código, a conferência a cancelaria); cancelar a consulta "só na
  RXSync" pela contagem (quem tira é a conferência de cada reserva, DEC-311); a contagem a cada rodada de 2 minutos (as
  chamadas dobrariam sem ganho).
- **Questões abertas:** nenhuma. A primeira contagem da CLI-904, na Central depois do Merge, diz se a ordem da lista de
  horários e o filtro pelo horário funcionam no Reservio de verdade (o erro e o "filtro ignorado" aparecem no aviso).
- **Situação:** vigente; **a volta da cancelada na RXSync (o item "a cancelada na RXSync volta") foi substituída pela
  [DEC-313](#dec-313)**: a cancelada na RXSync nunca volta pela sincronização. O 429 e o teto de 100 páginas também
  mudaram na DEC-313. O código: o `sql/159` e o workflow 12; os testes: os cenários `12_rsv_janela_*`,
  `12_rsv_sync_cancelada_remarcada_volta` (hoje `_nao_volta`, DEC-313), `12_rsv_sync_cancelada_sem_horario_guardado_fica` e
  `12_rsv_sync_nova_com_cancelada_no_horario`, que falhavam no código de antes
  (o registro do incidente mostra a saída). Só o `rxsync-sistema` (o painel não muda).
- **Código antigo:** —
- **Origem:** o incidente da CLI-904, que continuou em 08/12/2026, trazido pelo orquestrador.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md) (seção 12), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md); o registro em [`incidentes/`](incidentes/LEIA-ME.md).
- **Completada por:** [DEC-313](#dec-313) (a revisão independente: a cancelada na RXSync que não volta, a leitura pela
  data que roda sempre e a contagem pelo código).

### DEC-313
**Reservio: a cancelada na RXSync nunca volta, a leitura pela data roda sempre e a contagem casa pelo código**
- **Data:** 08/12/2026.
- **Contexto:** depois do Merge das DEC-311 e DEC-312 (#415 e #416), um revisor independente leu os dois consertos e
  rodou os 912 cenários; o veredito foi "não religar ainda" a CLI-904. Três defeitos, conferidos no código e provados
  por cenários que falhavam:
  1. **B1, o cancelamento do paciente revivia.** A lista "cancelar" (a tarefa "Cancele no Reservio") deixava de fora a
     consulta com qualquer tarefa aberta da mesma reserva, também a "conferir" (o lembrete que não saiu). A consulta
     cancelada pelo paciente ficava sem a marca da tarefa, a leitura pela data achava a reserva ativa no Reservio e a
     gravação a voltava para "confirmado": o lembrete sairia para quem cancelou;
  2. **B2, a leitura pela data travava.** Ela só rodava se a leitura pela criação desse certo; e uma página com erro, ou
     um 429, parava a leitura pela data por 1 hora;
  3. **B3, a contagem não provava a agenda.** "RXSync hoje" só contava consulta ligada a uma reserva (a confirmada sem
     código, da assistente que não conseguiu lançar, da planilha ou de antes de conectar, ficava de fora), e o horário
     do Reservio casava com a consulta só pelo início e pelo profissional (outro paciente no mesmo horário "casava").
     E a consulta de antes de conectar recebia lembrete sem conferência nenhuma.
  Riscos menores: a gravação e a conferência com listas diferentes de estado cancelado; a lista sem tamanho de página e
  o teto de 100 páginas; nenhuma trava contra duas rodadas do 12 juntas.
  Uma segunda revisão independente, do próprio conserto e antes do Merge, achou mais um caminho do B1 (a consulta
  cancelada sem a reserva ligada, de antes de conectar ou da planilha, voltava como consulta nova confirmada, com
  lembrete), o estado de reserva desconhecido que parava a conferência da clínica inteira, a busca só pelo horário que
  ficara para a cancelada com tarefa, o link da lista que podia prender a leitura pela data para sempre e quatro pontos
  menores; tudo entrou nesta decisão, com um cenário cada.
- **Decisão:**
  - **a consulta cancelada na RXSync nunca volta a confirmada pela sincronização** (cancelada pelo paciente, pela equipe,
    pela assistente; tudo menos a que o próprio Reservio cancelou). Se o Reservio ainda tem a reserva ativa, a consulta
    fica cancelada, no horário dela, e abre a tarefa "Cancele no Reservio" (com quem cancelou e o horário de lá), sem
    repetir a tarefa aberta nem a que a equipe marcou como feita nas últimas 6 horas. O lembrete não sai (ela está
    cancelada), e a tarefa "conferir" dela sai sozinha (`resolvido_por = 'sistema'`, `sql/160`). Só a tarefa de cancelar
    já aberta tira a consulta da lista "cancelar"; a "conferir" não. **Substitui a volta da DEC-312** (a cancelada aqui e
    remarcada lá voltava no horário novo): se a equipe remarcou no Reservio em vez de cancelar, a consulta continua
    cancelada na RXSync, a tarefa fica aberta e a contagem mostra "Canceladas na RXSync e ainda ativas no Reservio"; a
    equipe que marcar "Já fiz" sem cancelar lá vê a tarefa voltar depois de 6 horas, enquanto a reserva estiver ativa.
    Vale também para a **cancelada sem a reserva ligada** (de antes de conectar, da planilha, a que não entrou no
    Reservio): a reserva do mesmo início e telefone, criada **antes** do cancelamento, fica ligada à consulta, que
    continua cancelada, e a tarefa "Cancele no Reservio" abre na rodada seguinte; nenhuma consulta nova confirmada nasce
    dela, nem de uma segunda reserva no mesmo início e telefone (a cancelada já ligada também a segura). A reserva
    criada **depois** do cancelamento é uma consulta nova e entra (isso fica da DEC-312; a frase "a cancelada de outro
    lugar não impede a reserva nova" passa a valer só para ela). Risco aceito: a cancelada sem a hora do cancelamento
    (`alterado_em` vazio, só em linhas antigas ou importadas) segura também a reserva nova de verdade, que vira a tarefa
    "Cancele no Reservio" para a equipe conferir. Na contagem do dia, a reserva ativa no início de uma cancelada na
    RXSync conta como "a equipe cancela lá", não como trazida;
  - **a leitura pela data roda sempre**, também com a leitura pela criação falhando (só o token recusado para tudo); a
    conferência de cada consulta e a tarefa "Cancele no Reservio" também. Uma página da lista de horários com erro é
    pulada (até 2 por rodada), com a linha "Páginas da lista do Reservio que não vieram" no aviso, e a contagem não diz
    "igual"; quando o link não permite saber a página seguinte, ou com o 429, a leitura para ali e a rodada seguinte
    continua do mesmo link. A falha passageira (429, sem resposta, erro do servidor) não desliga a leitura por 1 hora:
    ela tenta de novo na rodada seguinte e conta as falhas seguidas (`janela_falhas`). O erro que não passa sozinho (a
    ordem errada, uma página que responde 4xx, como o link vencido, e a lista longa demais) e a terceira falha
    passageira seguida avisam a Central uma vez, limpam o link e esperam 1 hora; a leitura recomeça do começo (um link
    que não responde não a prende para sempre). O 4xx da página calculada depois de pular uma só para ali, como a falha
    passageira, e o 408 é passageiro;
  - **a contagem casa pelo código**: cada horário do Reservio casa com a consulta pelo código do horário da reserva
    (`agendamentos.externo_evento_id`, gravado pela leitura e pela conferência) e o mesmo início (até 1 minuto), nunca
    só pelo início e pelo profissional; sem o código guardado, ou com o início mudado lá, a reserva do horário é buscada
    e casa pelo código da reserva (até 10 buscas por rodada para hoje e 10 para os outros dias), e a gravação corrige o
    horário. Quando a consulta passa a outra reserva (remarcada pelo painel, pela assistente ou levada ao Reservio), o
    código do horário antigo sai.
    "RXSync hoje" conta também as confirmadas sem código, à parte ("Confirmadas na RXSync sem a reserva do Reservio"),
    e a contagem só diz "igual" com tudo casado pelo código, nenhuma sem código e nenhuma página pulada;
  - **a consulta de antes de conectar não recebe lembrete sem conferência**: com o Reservio ligado, só a consulta ligada
    a uma reserva conferida nos últimos 15 minutos recebe lembrete (workflow 11); a sem reserva espera, e a clínica vê
    a tarefa "conferir" com o lembrete para se perder. A leitura pela data a liga à reserva, se estiver lá (mesmo início
    e telefone);
  - **os estados da reserva num lugar só**, pelos nomes da documentação do Reservio ("accepted", "confirmed",
    "rejected", "canceled"): a leitura, a busca pelo horário e a conferência usam a mesma lista. Estado fora dela não
    entra na agenda e, na conferência (como a reserva sem horário), é "desconhecido": o lembrete daquela consulta não
    sai e ela vira a tarefa "conferir", sem parar a conferência das outras consultas nem contar como falha do Reservio;
  - **as páginas**: até 20 por rodada e 300 por leitura (eram 10 e 100); quando o próprio link do Reservio traz o
    tamanho da página com o deslocamento (`page[offset]` e `page[limit]`), as próximas pedem 100;
  - **uma rodada por clínica**: a rodada marca a clínica (`integracoes_agenda.rodada_em`) antes de ler e, na gravação,
    solta só a própria marca; outra rodada que comece antes (ou nos 10 minutos seguintes, se a primeira parou no meio)
    não a lê. O "Sincronizar agora" do painel não olha a marca nem a solta (risco aceito: é um toque da equipe, raro, e
    a gravação dele é a mesma).
  - **a cancelada que a equipe exclui também não volta** (N1, a terceira revisão, do orquestrador, em 08/12/2026): o
    paciente cancela, a equipe toca "Excluir" ou "Excluir todas as canceladas" (ou a API apaga) e a reserva segue ativa
    no Reservio. Antes, a tarefa "Cancele no Reservio" saía junto com a consulta (`ON DELETE CASCADE`, `sql/078`) e a
    leitura pela data trazia a reserva de volta como consulta nova confirmada, já conferida, com lembrete. Agora, um
    gatilho antes de apagar (`rx_agenda_excluida_guardar`, `sql/160`) guarda a reserva da consulta cancelada na RXSync
    (não pelo Reservio, nem bloqueio, nem do passado) em `integracao_reservas_excluidas`: o código ou, sem ele, o início
    e a chave do telefone (DDD + 8 finais), com a hora do cancelamento; a tarefa "Cancele no Reservio" fica aberta, sem
    a consulta (abre uma, se não havia). O 12 não traz de volta a reserva guardada; a sem código, ele liga pelo início
    e telefone, guarda pelo código e abre a tarefa. A reserva criada **depois** do cancelamento continua sendo consulta
    nova. A linha sai quando a reserva volta cancelada de lá, 2 dias depois do horário ou com a integração apagada; o
    "Desconectar" do painel marca a clínica antes de apagar as consultas que vieram de lá, e o gatilho não guarda nada;
    a revisão do orquestrador de 09/12/2026: a tarefa "cancelar" já resolvida ("Já fiz no Reservio" ou o Reservio) não
    reabre quando a equipe exclui a consulta (o gatilho confere a aberta e a resolvida, antes de o `CASCADE` apagar a
    resolvida), e o WhatsApp de alertas não recebe "Cancele no Reservio" de novo; no 12, a guardada pelo código barra a
    reserva sempre, e a guardada sem código só a reserva ainda sem consulta ligada (a já ligada segue cancelando e
    remarcando pela leitura; o texto anterior já fazia isso pela precedência do `AND`, agora explícito);
  - **a consulta desmarcada no Reservio não recebe a confirmação que ia sair**: já vale desde a DEC-311 e a DEC-313 (o
    11 só manda o lembrete da consulta conferida nos últimos 15 minutos; a conferência acha a reserva cancelada, ou que
    sumiu, e cancela a consulta antes). Os cenários `12_rsv_lembrete_cancelada` e `11_lembrete_reservio_marcada_sumiu`
    conferem;
- **Por quê:** a regra que protege o paciente tem de valer em todo caminho: quem cancelou não recebe lembrete, e a
  sincronização não desfaz o que a clínica ou o paciente fizeram na RXSync. A contagem só serve como prova se cada
  consulta casar pelo código e nenhuma consulta da RXSync ficar de fora.
- **Descartado:** manter a volta da DEC-312 só para a cancelada pela equipe (o caso da equipe que remarca lá em vez de
  cancelar): a sincronização não tem como saber a intenção, e a regra "nunca volta" é a que a revisão pediu; pedir o
  tamanho da página na primeira chamada (`page[size]` não tem página na documentação); a trava da rodada por
  `pg_try_advisory_lock` (as conexões do n8n são em pool, DEC-311).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. O código: o `sql/160` e os workflows 11 e 12; os testes: os cenários `12_rsv_b1_*`,
  `12_rsv_b2_*`, `12_rsv_b3_*`, `12_rsv_estado_desconhecido_nao_entra`, `12_rsv_rodada_ja_rodando`,
  `12_rsv_janela_pagina_tamanho`, `12_rsv_janela_terceira_falha_avisa`, `12_rsv_lembrete_antes_de_conectar` e
  `11_lembrete_reservio_antes_de_conectar`, que falhavam no código de antes (o registro do incidente mostra a saída), e
  os `12_rsv_*_cancelada_remarcada_nao_volta` (antes `_volta`); os da segunda revisão, que falhavam no código da
  primeira versão deste conserto: `12_rsv_b1_sem_codigo_cancelada_nao_volta`, `12_rsv_estado_desconhecido_nao_trava`,
  `12_rsv_janela_horario_reaproveitado`, `12_rsv_janela_pagina_4xx_recomeca` e
  `12_rsv_janela_codigo_com_inicio_mudado`, da revisão das correções, `12_rsv_b1_duas_reservas_nao_volta`, e da terceira revisão (N1),
  `12_rsv_n1_excluida_nao_volta` e `12_rsv_n1_excluida_sem_codigo_nao_volta`, e da revisão de 09/12, `12_rsv_n1_excluida_tarefa_resolvida_nao_reabre` (falhava no código de antes) e `12_rsv_ups_ligada_sem_codigo_atualiza` (trava a regra); o `12_rsv_sync_nova_com_cancelada_no_horario` (a reserva criada depois do
  cancelamento entra) continua. Só o `rxsync-sistema` (o painel não muda).
- **Código antigo:** —
- **Origem:** a revisão independente dos #415 e #416, trazida pelo orquestrador em 08/12/2026, a revisão
  independente deste conserto, antes do Merge, e a do orquestrador (N1), também em 08/12.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md) (seções 11 e 12), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md); o registro em [`incidentes/`](incidentes/LEIA-ME.md).
- **Completada por:** [DEC-320](#dec-320) (os riscos menores da cancelada que a equipe excluiu: a hora do cancelamento
  vazia, a reserva remarcada lá, a limpeza e o nome na tarefa).

### DEC-314
**O número do Jean e o da Maria nunca viram o WhatsApp de uma clínica**
- **Data:** 08/12/2026.
- **Contexto:** no teste de 08/12/2026, uma clínica de teste (a CLI-916) foi conectada com o número pessoal do Jean, e o
  "oi" do teste saiu do número da Maria. Com o número do Jean numa clínica, a Rúbia responderia os contatos pessoais
  dele e falaria com a Maria pelo número do Jean, que a Maria trata como o chefe (dois agentes conversando entre si, e
  um deles achando que é o Jean). Nada impedia: o "Conectar o WhatsApp" (`rx_conexao_numero`, `sql/157`) só conferia o
  formato, o limite de pedidos e o teste por WhatsApp, e o go-live do 23 grava o número que a Evolution diz estar
  conectado, qualquer que seja.
- **Decisão (pedido do Jean de 08/12/2026, trazido pelo orquestrador):**
  - **os números reservados ficam só no banco:** a linha `numeros_reservados` da `config_segredos`, que o Jean grava
    pelo terminal do Postgres (separados por vírgula, com ou sem o 55). Nunca no repositório, numa Issue ou num PR. A
    `rx_numero_reservado` compara pela `rx_tel_chave` (vale com ou sem o 55 e com ou sem o 9);
  - **no "Conectar o WhatsApp"** do primeiro acesso, o número reservado é recusado no campo do número com "Este número
    não pode atender os pacientes. Escolha outro número ou toque em Preciso de ajuda.", sem dizer de quem é;
  - **no go-live**, o 23 confere o número que a Evolution diz estar conectado (o nó novo "Conferir o número", com a
    `rx_golive_numero_reservado`): reservado, a clínica não vai ao ar (tenta de novo de 5 em 5 minutos) e fica um aviso
    em Alertas da Central, um por dia por clínica, sem o número;
  - **a última barreira:** o gatilho `cadastro_numero_reservado`, por qualquer caminho, não grava um número reservado
    como o WhatsApp da clínica (fica o de antes, sem erro: o "Sobre a clínica" copia o telefone de quem criou a conta,
    que pode ser o do Jean, e o onboarding antigo do 22 grava o número digitado; nenhum dos dois pode cair por isso) e
    recusa ligar (`ativo` SIM) uma clínica que já tenha um, ou ligá-la na mesma gravação do número reservado. Só olha quando o número ou o `ativo` mudam: o cadastro que
    já tinha o número continua podendo ser desligado e atualizado no resto;
  - a CLI-916 fica desconectada e não volta a conectar com o número do Jean; o teste de ponta a ponta usa dois números
    próprios do teste.
- **Por quê:** a regra protege alguém (o Jean e a Maria), então é trava técnica, não frase de instrução. A lista no
  banco mantém os números fora do repositório; o go-live confere o número de verdade (o conectado), não o escolhido.
- **Descartado:** os números no código ou num segredo do GitHub (ficariam no repositório ou na cópia do n8n); recusar
  no go-live com erro (o 23 pararia no meio do ciclo e as outras clínicas não iriam ao ar); o gatilho dar erro ao
  gravar o número (derrubaria o "Sobre a clínica" e o onboarding antigo, achado do revisor; e a execução do 22 com erro
  guardaria o número); só o "Sobre a clínica" deixar de copiar o telefone (o PR do CP-5 redefine a mesma função); conferir no workflow 10 a
  cada mensagem (o 10 não sabe o número conectado, e a clínica nem chega a ligar).
- **Questões abertas:** nenhuma. O ponto que fica (anotado no mapa): a clínica já no ar que reconecta outro aparelho
  pelo "Reconectar ou trocar o número" não passa de novo pelo go-live; o 23 não lê o número conectado nesse caminho.
- **Situação:** vigente. O código: o `sql/161` e o workflow 23; os testes: o `23_numero_reservado_teste.sql` e os
  cenários `23_conexao_numero_reservado`, `23_golive_numero_reservado` e `23_golive_numero_comum`.
- **Código antigo:** —
- **Origem:** o teste da CLI-916 de 08/12/2026, trazido pelo orquestrador.
- **Mapa:** [`clientes.md`](mapa/clientes.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-315
**O go-live que não acontece com o WhatsApp conectado deixa de ser calado**
- **Data:** 09/12/2026.
- **Contexto:** em 08/12/2026, às 16h34, uma clínica nova (o Consultório Dermatovet) criou a conta, salvou "Sobre a
  clínica", conectou o WhatsApp e mandou um "oi" de teste, como o painel pede. A assistente não respondeu. Em 09/12, a
  clínica continuava "Em implantação", com o `ativo` NAO e sem caixa. No código:
  - o "Conectar o WhatsApp" do primeiro acesso dizia "A assistente está no ar" (e "Mande \"oi\" de outro celular") assim
    que o WhatsApp conectava. Mas a assistente só vai ao ar no go-live do workflow 23, de 5 em 5 minutos, quando ele
    acha a caixa do Chatwoot da instância e grava a caixa, o número e o `ativo` SIM;
  - sem a caixa (o Chatwoot recusou a lista ou a caixa não foi criada), o 23 tentava de novo para sempre, sem avisar
    ninguém ("Ainda não, tenta depois"), e o painel dizia "Falta conectar o WhatsApp" a quem já tinha conectado.
- **Decisão (pedido do Jean de 09/12/2026, trazido pelo orquestrador):**
  - **conectado não é no ar:** o `status` do 23 diz também se a clínica já está no ar (`no_ar`, pelo go-live); o
    primeiro acesso mostra "A assistente ainda não está no ar" com "WhatsApp conectado. Pondo a assistente no ar…" e
    pergunta de 15 em 15 segundos; com o go-live, "A assistente está no ar". Passados 10 minutos sem ele, diz o que
    falta (a RXSync terminar de ligar) e que a RXSync é avisada e fala pelo e-mail da clínica, e continua perguntando,
    de minuto em minuto (sem "Ir para o painel": antes do go-live, o painel da conta nova volta a este passo). Conta ›
    WhatsApp da clínica e a página `conectar.html` do cadastro antigo também dizem "ainda não está no ar" ao conectar
    antes do go-live;
  - **o go-live parado avisa:** com o WhatsApp conectado e sem a caixa, o 23 guarda desde quando e o tipo do motivo
    (`rx_golive_parado`, `estado_workflows` 23_golive, nunca o nome das caixas, que são de outras clínicas) e, passados
    15 minutos, grava um aviso em Alertas da Central, um por dia por clínica. Sem o WhatsApp conectado (a clínica ainda
    não leu o código), nada a avisar;
  - **o painel diz em palavras:** o cartão de estado e o estado do alto dizem "A assistente ainda não está no ar" e o
    que falta: "Falta conectar o WhatsApp da clínica" (antes de conectar) ou "falta a RXSync terminar de ligar a
    assistente" (o go-live parado, `golive_parado` do 24), sem o "Conectar" quando o WhatsApp já está conectado.
- **Por quê:** a clínica não pode ficar parada sem saber, e a RXSync não pode deixar de saber. O painel só promete o
  que já aconteceu.
- **Descartado:** fazer o go-live na hora do `status` (o go-live tem o e-mail, a FAQ e o aviso; duplicar o caminho
  arrisca dois go-lives); avisar a cada ciclo (12 avisos por hora); avisar quem ainda não conectou (é o passo da
  clínica, e o painel já diz).
- **Questões abertas:** nenhuma. Por que a caixa da CLI-915 não foi achada só se sabe pelo aviso novo ou pelas
  consultas de leitura do PR.
- **Situação:** vigente. O código: o `sql/162`, os workflows 23 e 24 e, no `rxsync`, o `painel/primeiro.js` e o
  cartão de estado do painel; os testes: os cenários `23_golive_parado_avisa`, `23_golive_parado_primeira_vez`,
  `23_golive_nao_conectado_sem_aviso`, `23_conexao_conectado_antes_do_golive`, `23_conexao_conectado_no_ar`,
  `24_abrir_golive_parado` e `24_abrir_no_ar_sem_golive_parado` e, no `rxsync`, o `painel_primeiro_acesso.mjs` e o
  `painel_sem_whatsapp.mjs`.
- **Código antigo:** —
- **Origem:** as clínicas sem resposta de 08/12/2026, trazidas pelo orquestrador em 09/12.
- **Mapa:** [`clientes.md`](mapa/clientes.md), [`painel-novo.md`](mapa/painel-novo.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-316
**A mensagem de paciente que cai numa regra que cala vira aviso em Alertas, e o 10 tem um teste de ponta a ponta**
- **Data:** 09/12/2026.
- **Contexto:** em 08/12/2026, clínicas ficaram sem resposta sem ninguém saber: a CLI-904 com o `ativo` NAO (o 10 não
  a acha) e a CLI-915 sem caixa (o go-live parado, DEC-315). O 10 tem regras que calam de propósito (o `ativo` NAO, a
  caixa que não é de clínica no ar, a conversa atribuída a alguém da equipe), e todas paravam em silêncio. E não havia
  um teste que provasse, do webhook à resposta, que uma clínica ativa é respondida.
- **Decisão (pedido do Jean de 09/12/2026, trazido pelo orquestrador):**
  - **o teste de ponta a ponta, sem celular:** o cenário `10_ponta_a_ponta_responde` manda ao 10 o webhook assinado do
    Chatwoot de uma mensagem de paciente numa clínica ativa e confere que ela passa por todas as regras e sai no
    "Enviar resposta no Chatwoot"; a IA, a Evolution e o Chatwoot são simulados (o simulador passou a simular também o
    nó do agente). Ele roda em todo PR, com os outros cenários;
  - **a regra que cala avisa:** a mensagem nova de paciente sem clínica no ar para a caixa (a clínica com o `ativo` NAO,
    a caixa do teste no lugar da do WhatsApp, a caixa sem clínica) grava um aviso "calada" em Alertas da Central pela
    `rx_mensagem_reservar` (que já olha o banco em toda mensagem nova); a conversa atribuída, pelo nó novo
    "Avisar (conversa atribuída)". Um por clínica (ou, sem clínica, por caixa) e por motivo por dia (um motivo não abafa
    outro), com o motivo e o caminho para
    voltar (pausada pelo painel: "Retomar a assistente"; pausada pela Central: "Retomar o atendimento" nas Ações), nunca
    o nome, o telefone ou a mensagem do paciente. As regras continuam calando: o aviso não muda o que a assistente faz.
    Não avisa: a caixa de um chat de site (canal `Channel::WebWidget`, como o chat do site da RXSync), que não é de
    clínica; e a clínica no ar que recebe pela caixa do teste antiga (depois do "Voltar"), que não está calada. A
    "caixa trocada" é só a mensagem na caixa do WhatsApp com a clínica atendendo na do teste.
- **Por quê:** a regra que cala existe para proteger a clínica, mas calar sem ninguém saber foi o que deixou pacientes
  sem resposta. O teste de ponta a ponta pega a regra nova que calasse a clínica ativa antes do Merge.
- **Descartado:** avisar a cada mensagem (uma clínica pausada de propósito geraria um aviso por paciente); avisar a
  clínica (a pausa pode ser dela, e o painel já mostra o estado); avisar o silêncio humano e a mensagem repetida (são o
  comportamento esperado, a cada conversa); um limite só por clínica (o aviso da conversa atribuída abafaria, no mesmo
  dia, o da clínica pausada). Fica como risco aceito: a clínica suspensa, em teste encerrado ou cancelada, com o
  WhatsApp ainda ligado, gera um aviso "inativa" por dia enquanto os pacientes escreverem (a Central decide se
  desconecta), e a clínica em implantação parada pode gerar este aviso e o do go-live parado (DEC-315).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. O código: o `sql/163` (a `rx_calada_avisar` e a `rx_mensagem_reservar`) e o workflow 10
  ("Conversa atribuída?" e "Avisar (conversa atribuída)"); os testes: os cenários `10_ponta_a_ponta_responde`,
  `10_calada_inativa_avisa`, `10_calada_atribuida_avisa` e o `10_calada_sql163_teste.sql`.
- **Código antigo:** —
- **Origem:** as clínicas sem resposta de 08/12/2026, trazidas pelo orquestrador em 09/12.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-317
**A pausa visível: o painel diz que a assistente está pausada e pergunta ao reconectar; a clínica retoma a pausa a pedido**
- **Data:** 09/12/2026.
- **Contexto:** em 07/12/2026, às 22h06, a CLI-904 pausou a assistente pelo painel. Ninguém tocou em "Retomar a
  assistente": a pausa só aparecia na faixa do alto (uma faixa por vez, e a do WhatsApp desconectado vinha antes) e no
  ponto do alto, nunca em Hoje. A clínica reconectou o WhatsApp achando que isso religava, e o painel ainda dizia
  "WhatsApp conectado. A assistente volta a responder em instantes.". E, pela DEC-136, a pausa que a Central fazia a
  pedido da clínica ("Pausar a pedido da clínica", cláusula 8.4) só a Central desfazia.
- **Decisão (resposta do Jean de 09/12/2026: sim, trazida pelo orquestrador):**
  - **a pausa em palavra, com o botão ao lado, em dois lugares:** Hoje e Conta › WhatsApp da clínica dizem "A
    assistente está pausada", quem pausou ("pelo painel" ou "pela RXSync a pedido da clínica") e quando, o que para e
    que reconectar o WhatsApp não religa, com "Retomar a assistente" ao lado (dono e equipe, como na DEC-136). Nessas
    duas telas a faixa da pausa no alto some (um aviso por vez); nas outras ela continua. Parada pela RXSync, o texto
    diz que só a RXSync desfaz, sem o botão;
  - **reconectar com a assistente pausada pergunta:** quando o WhatsApp conecta e a assistente está pausada, a tela diz
    "A assistente continua pausada" (nunca "volta a responder") e, quando o painel pode retomar, abre a janela
    "Retomar a assistente?" (nível 2 do método, com "Deixar pausada" e "Retomar a assistente"; nunca o `confirm()` do
    navegador); parada pela RXSync, diz que ela continua pausada pela RXSync e que a volta é falando com a RXSync;
  - **a DEC-136 muda em parte:** o painel retoma a pausa que ele mesmo fez **e a que a Central fez a pedido da
    clínica**. A Central marca essa pausa no `cadastro.pausa_pedido_em` (novo, `sql/165`); o gatilho que já limpava a
    marca do painel limpa as duas sempre que a assistente volta a atender, por qualquer caminho. A parada por
    **suspensão, cobrança, congelamento, cancelamento ou fim do teste continua só pela RXSync**: a regra única é a
    `rx_painel_pode_retomar` (a assistente parada, a clínica "Ativo", com uma das duas marcas e sem o contrato
    encerrado hoje ou antes nem o teste grátis vencido, que o 25 só encerra com a assistente no ar). O 29 devolve o `pausa_motivo` (`painel`, `pedido` ou `rxsync`) e o `pausada_em` de cada
    uma, e o aviso de Alertas da clínica parada (DEC-316) diz o caminho do painel também na pausa a pedido. A ficha da
    Central não mostra a marca (o texto de "Pausar a pedido da clínica" diz que a clínica retoma pelo painel), e o
    "Desfazer" de um "Retomar o atendimento" da Central volta à parada sem a marca: essa, só a Central retoma.
- **Por quê:** a pausa é rara e esquecível; dita só numa faixa que divide o lugar com outras, ela some justamente quando
  a clínica tem outro problema (o WhatsApp caído). Reconectar é o gesto natural de quem acha que "a assistente parou",
  e é ali que a pergunta resolve. A pausa a pedido é da clínica: não faz sentido ela pedir à RXSync para desfazer o que
  ela mesma pediu.
- **Descartado:** reconectar religar sozinho (a pausa pode ser de propósito, e a equipe pode estar atendendo à mão);
  retomar pelo painel qualquer pausa (a suspensão por cobrança e o encerramento seriam desfeitos pela clínica); deixar a
  faixa e o cartão juntos em Hoje (dois avisos iguais na mesma tela); marcar as pausas a pedido de antes pelo registro
  da Central (o registro não prova que nada mudou depois: elas continuam só pela Central; para passar ao painel, a
  Central retoma e pausa de novo).
- **Questões abertas:** nenhuma.
- **Situação:** vigente; substituída em parte pela [DEC-334](#dec-334) (a pausa e a retomada pelo painel saíram). Substitui em parte a [DEC-136](#dec-136) (o "só retoma a pausa que ele mesmo fez"). O código:
  o `sql/165` (a coluna `pausa_pedido_em`, a `rx_painel_pode_retomar`, a `rx_painel_pausa`, o "situacao_pausar" da
  `rx_central_cliente`, o gatilho `cadastro_pausa_limpar` e a `rx_calada_avisar`) e, no `rxsync`, o painel (Hoje, Conta
  › WhatsApp da clínica e o "Reconectar ou trocar o número") e o texto de "Pausar a pedido da clínica" na Central. Os
  testes: os cenários `29_retomar_pausa_a_pedido`, `29_estado_pausa_a_pedido`, `29_estado_pausa_do_painel`,
  `29_retomar_suspensa_recusado`, `29_retomar_cobranca_recusado`, `29_retomar_congelada_recusado`,
  `29_retomar_cancelada_recusado`, `29_retomar_cancelamento_agendado`, `29_retomar_teste_encerrado_recusado` e
  `29_retomar_teste_vencido_recusado`, o
  `04_pausa_pedido_sql165_teste.sql` e, no `rxsync`, o `painel_pausa_visivel.mjs` (390, 820 e 1024 px).
- **Código antigo:** —
- **Origem:** o caso da CLI-904 de 07/12/2026 e a resposta do Jean de 09/12/2026, trazidos pelo orquestrador.
- **Mapa:** [`painel-novo.md`](mapa/painel-novo.md), [`painel.md`](mapa/painel.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-318
**Reservio: o horário que não casa procura primeiro a reserva que a RXSync já conhece, lida pelo código**
- **Data:** 09/12/2026.
- **Contexto:** às 11h14 de 09/12/2026, já com o #417 (DEC-313) no ar, a contagem da CLI-904 deu "diferente":
  Reservio hoje 5, RXSync hoje 4; 3 casadas pelo código do horário, 1 "só na RXSync" e 2 horários com "filtro
  ignorado", sem tarefa aberta nem consulta sem código. A conta fecha: 5 = 3 casadas + 2 com filtro ignorado; 4 = 3
  casadas + 1 sobrando. A causa, no código e na documentação do Reservio:
  1. **o filtro por horário não funciona no Reservio de verdade.** A busca `bookings?filter[booking.event.id]=` (e a
     `filter[event.id]=`) devolveu reservas de outros horários nos dois casos: o Reservio ignora o filtro e devolve a
     lista geral. A documentação pública da API v2 (atualizada em 17/07/2026) só cita `filter[booking.event.id]=10`
     como exemplo genérico da sintaxe JSON:API, sem dizer em que lista ele vale; a lista de horários (`GET /events`) não
     tem o relacionamento com as reservas, e a lista de reservas não documenta filtro nenhum. Não há caminho
     documentado do horário para a reserva: só da reserva para o horário (o `event` da reserva);
  2. **a consulta de hoje cedo ficou sem o código do horário.** O código do horário (`externo_evento_id`) nasceu no
     `sql/160`, aplicado no Merge do #417 (10h42 de 09/12). Ele é gravado pela leitura pela criação (só as reservas
     novas) e pela conferência, que só olha as consultas de 2 horas atrás em diante. A consulta confirmada de hoje que
     já tinha passado dessa janela no Merge nunca ganha o código: o horário dela não casa, a busca pelo filtro não acha
     a reserva, e ela conta duas vezes, como "só na RXSync" e como "filtro ignorado";
  3. **a consulta que o Reservio cancelou e cujo horário continua na lista** nunca casa pelo código (a cancelada lá é
     sempre buscada, porque pode ter voltado) e, com o filtro ignorado, conta como "filtro ignorado" em vez de
     "cancelada lá" (não conta).
  Os itens 2 e 3 explicam, cada um, um dos 2 horários com "filtro ignorado"; as consultas de leitura do registro do
  incidente dizem qual foi o caso de cada um (um horário sem paciente, como bloqueio, ou uma reserva que a RXSync não
  tem dão o mesmo número).
- **Decisão:**
  - **o horário que não casa pelo código procura primeiro a reserva que a RXSync já conhece:** até 3 consultas ligadas
    a uma reserva e ainda não casadas nesta leitura, a do mesmo código do horário (a cancelada lá, a de início mudado)
    ou a do mesmo início (até 1 minuto) e do mesmo profissional (a consulta sem o código do horário). Cada reserva é
    lida pelo código (`GET /bookings/{id}?include=event,client`, o link da própria reserva, o mesmo da conferência) e
    só vale se o horário dela é o horário lido. Achada, ela segue o caminho de sempre (casa e a gravação guarda o
    código do horário; cancelada lá não conta; ativa com a consulta cancelada na RXSync conta como "a equipe cancela
    lá" e a consulta continua cancelada, DEC-313). Só sem nenhuma reserva conhecida (ou com o Reservio sem resposta a
    essa leitura), a busca pelo filtro, como antes. O horário guardado como "filtro ignorado" (por 6 horas, em
    `janela_ignorar`) não segura o que tem reserva conhecida para ler: o caminho novo vale já na primeira rodada depois
    do Merge, também para os horários que a CLI-904 tinha guardado. A reserva desconhecida no mesmo horário de uma
    conhecida não entra por aqui (entra pela leitura pela criação);
  - **a contagem diz as horas** (no fuso da clínica) dos horários de hoje sem reserva achada (`filtro_ignorado_horas`,
    até 20), também no aviso da Central, para a equipe conferir no Reservio se é bloqueio, pausa ou uma consulta que a
    RXSync não tem. Eles continuam contando, e a contagem continua "diferente" com eles.
- **Por quê:** a busca pelo horário só funcionaria com um filtro que o Reservio não respeita; ler a reserva pelo código
  já é o caminho provado na conexão (`reserva_individual_ok`) e não depende de filtro. A reserva que a RXSync não
  conhece continua sem caminho documentado a partir do horário: ela entra pela leitura pela criação, e a contagem não
  diz "igual" enquanto ela faltar.
- **Descartado:** casar o horário com a consulta só pelo início e pelo profissional, sem ler a reserva (a DEC-313 tirou
  isso: outro paciente no mesmo horário "casava"); `GET /events/{id}?include=bookings` (não documentado, e a resposta
  dos horários não tem esse relacionamento); recuar a janela da conferência para o dia inteiro (custaria chamadas a
  cada 10 minutos para consultas que já passaram, só para a contagem).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. Não muda o que a DEC-313 garantiu: a cancelada na RXSync nunca volta (o caminho novo cai na
  mesma decisão e na mesma gravação). O código: o "Sincronizar" do workflow 12 (`reservasConhecidas` e a leitura pela
  data; a cópia do adaptador nos outros três nós do 12 é a mesma); o teste: o cenário
  `12_rsv_janela_filtro_ignorado_conhecida` (falha no código de antes: "diferente", 2 / 1), o
  `12_rsv_janela_filtro_ignorado_guardado` (os horários já guardados, como na CLI-904; falhava na primeira versão do
  conserto, achado da revisão independente), o `12_rsv_janela_b1_conhecida_cancelada_aqui` (a cancelada na RXSync
  achada pelo caminho novo fica cancelada e abre a tarefa) e o `12_rsv_janela_filtro_ignorado` (as horas). Sem SQL novo.
- **Código antigo:** —
- **Origem:** a contagem da CLI-904 de 09/12/2026, rodada pelo Jean às 11h17, trazida pelo orquestrador.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md).

### DEC-319
**A primeira mensagem não se perde no go-live: a mensagem que chega antes de a clínica ir ao ar espera até 1 hora**
- **Data:** 09/12/2026.
- **Contexto:** a clínica nova conecta o WhatsApp e, como o painel pede, manda um "oi" de teste de outro celular. O
  go-live é do workflow 23, de 5 em 5 minutos: até ele gravar a caixa do WhatsApp no cadastro e ligar a clínica, o 10
  não acha clínica no ar para a caixa e para no "Ler cadastro" (desde a DEC-316, com o aviso "calada" em Alertas). A
  mensagem se perdia: nada a respondia depois do go-live, e a clínica achava que a assistente não funciona. O caso que
  trouxe isso: o "oi" de teste da CLI-914 às 16h34 de 08/12/2026 (DEC-315); o n8n não guarda as execuções que deram
  certo, e a consulta só de leitura da descrição do PR diz se ele chegou antes do go-live.
- **Decisão (pedido do Jean de 09/12/2026, trazido pelo orquestrador):**
  - **o fluxo:** quem manda é qualquer pessoa que escreve no WhatsApp da clínica antes do go-live (na prática, a própria
    clínica testando). A mensagem nova do WhatsApp (com o id `WAID:`) numa caixa sem clínica no ar espera: o 10 guarda
    só o id da mensagem e a hora da chegada (`rx_espera_guardar`, `estado_workflows` `10_espera`, por caixa e conversa)
    e confere de 2 em 2 minutos (`rx_espera_conferir`). Quando a clínica daquela caixa vai ao ar, a mensagem segue pelo
    caminho de sempre do 10, e a assistente responde a ela como responderia na hora: a primeira resposta, com a
    apresentação (DEC-282);
  - **só a última mensagem de cada contato, uma vez cada:** a mensagem seguinte da mesma conversa toma o lugar da
    anterior (a anterior para); a marca sai na hora em que a clínica vai ao ar, então a mensagem é respondida uma vez só;
  - **até 1 hora:** a mensagem que chegou mais de 1 hora antes de a clínica ir ao ar não é respondida (a marca sai);
  - **as regras da assistente valem iguais** (DEC-272, 282 e 284): a idade da mensagem é medida pela hora em que ela
    chegou ao 10 (a mensagem tinha de ser nova ao chegar; nada do histórico, do próprio aparelho nem de menu de robô);
    se a clínica respondeu na conversa enquanto a mensagem esperava, a assistente fica calada as 12 horas de sempre; a
    franquia e a conferência da última mensagem antes de enviar também valem. **A conversa atribuída é conferida de
    novo depois da espera:** o 10 lê a conversa no Chatwoot na hora ("Ler a conversa depois da espera"); se alguém da
    equipe assumiu a conversa enquanto a mensagem esperava, a assistente fica calada e sai o aviso "calada" da conversa
    atribuída (DEC-316); sem a leitura (o Chatwoot não respondeu), também não responde. A espera não liga a
    clínica: o go-live continua só do 23, com as conferências dele (o número reservado, DEC-314; o teste por WhatsApp,
    DEC-270), e a mensagem de uma clínica que não vai ao ar fica sem resposta, como antes;
  - **não espera:** o chat de um site (`Channel::WebWidget`), a mensagem sem o id do WhatsApp, a caixa de uma clínica
    pausada, suspensa ou no ar, e mais de 20 conversas esperando na mesma caixa;
  - **o que fica guardado:** nada do paciente vai para o banco da RXSync (nem o nome, nem o telefone, nem o texto): lá
    ficam só os números da caixa, da conversa e da mensagem e a hora da chegada, até 2 horas. A execução do 10 que
    espera fica no n8n por até 1 hora, com o corpo do webhook do Chatwoot (que traz o texto, o nome e o telefone do
    paciente), e sai no fim, como toda execução do 10 que dá certo (o 10 não guarda as execuções que dão certo).
- **Por quê:** a primeira mensagem é o teste da clínica; perdê-la faz a clínica nova achar que a assistente não
  funciona, no primeiro minuto. Responder depois, uma vez e só à última, é o que uma pessoa faria ao chegar.
- **Descartado:** fazer o go-live na hora da mensagem (o go-live tem o e-mail, a FAQ e as conferências do 23; duplicar o
  caminho arrisca dois go-lives, como na DEC-315); o 23 reenviar a mensagem ao 10 (precisaria guardar o texto do
  paciente e assinar um pedido no lugar do Chatwoot); responder a todas as mensagens que chegaram antes (a pessoa
  receberia uma resposta por mensagem); esperar mais de 1 hora (a resposta viria fora de hora).
- **Fica como risco aceito:** o aviso "calada" da chegada (DEC-316) sai mesmo quando a clínica vai ao ar logo depois e a
  mensagem é respondida; cada mensagem que espera é uma execução do 10 parada no n8n por até 1 hora (no máximo 20
  conversas por caixa); e a caixa que não é de clínica nenhuma também espera. Antes do go-live, a caixa do WhatsApp da
  clínica nova ainda não está no cadastro (o 23 só grava o `inbox_id` e o `inbox_id_whatsapp` no "Ligar o cliente", o
  próprio go-live; o cadastro do 20 nasce com a caixa vazia), então não há como saber, na chegada, de qual clínica em
  implantação ela é: restringir a espera às caixas cadastradas perderia justamente a primeira mensagem. Uma caixa
  órfã (de uma clínica que saiu, por exemplo) gera execuções que esperam 1 hora e param, no máximo 20 por caixa.
- **Questões abertas:** nenhuma.
- **Situação:** vigente. O código: o `sql/166` (a `rx_espera_guardar` e a `rx_espera_conferir`) e o workflow 10
  ("Guardar na espera", "Esperar o go-live?", "Esperar 2 minutos", "Conferir o go-live", "Foi ao ar?", "Seguir
  esperando?", "Ler a conversa depois da espera", "Conversa livre depois da espera?" e "Atribuída na espera?"; o "Buscar mensagem na Evolution" e o "Mensagem é nova?" usam a instância e a hora da chegada da espera);
  os testes: os cenários `10_golive_espera_responde` (falha sem o conserto) e `10_golive_espera_atribuida` e o
  `10_golive_espera_sql166_teste.sql`.
- **Código antigo:** —
- **Origem:** o "oi" de teste da CLI-914 em 08/12/2026, trazido pelo orquestrador em 09/12.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-320
**Reservio: os riscos menores da consulta cancelada que a equipe excluiu**
- **Data:** 09/12/2026.
- **Contexto:** o #417 (DEC-313, N1) fez a reserva da consulta cancelada que a equipe exclui ficar guardada
  (`integracao_reservas_excluidas`), para a leitura não a trazer de volta como consulta nova confirmada. A revisão do
  orquestrador de 08/12 e a de 09/12 deixaram quatro riscos menores para um PR logo depois do Merge (nenhum fazia uma
  consulta cancelada voltar no dia):
  1. **a hora do cancelamento vazia.** A consulta de uma linha antiga (sem `alterado_em`) excluída era guardada sem a hora
     do cancelamento, e o 12 a lia como "cancelada no infinito": a reserva que o paciente marca de novo no Reservio, no
     mesmo horário e com o mesmo telefone, depois da exclusão, ficava presa como se fosse a antiga. A consulta nova não
     entrava, e a equipe recebia a tarefa "Cancele no Reservio" de uma reserva de verdade;
  2. **a remarcação para mais à frente.** A guardada pelo código saía 2 dias depois do horário antigo. Se a equipe, em
     vez de cancelar, remarcou a reserva no Reservio para mais à frente, a leitura seguinte trazia a reserva de volta
     como consulta nova confirmada, com lembrete (o cancelamento do paciente revivia, dias depois);
  3. **a limpeza dependia do 12.** Só o 12 apagava o que a integração guarda (a guardada 2 dias depois do horário, a tarefa
     resolvida há mais de 30 dias), e só nas clínicas que ele lê (a integração ativa, a clínica no ar, o token aceito): na
     clínica pausada, ou com o 12 parado, a chave do telefone ficava guardada para sempre;
  4. **a tarefa sem o nome.** A tarefa que fica sem a consulta (a excluída) perdia o nome do paciente, que vinha da
     consulta: o WhatsApp de alertas dizia "Cancele no Reservio: consulta, ter., 05/01, 09:00", e o painel, sem nome. A
     equipe não sabia qual reserva cancelar.
- **Decisão:**
  - **a hora do cancelamento nunca vazia:** sem `alterado_em`, a guardada leva a hora da exclusão (que é sempre depois do
    cancelamento); as linhas vazias de hoje recebem a própria `excluida_em`, e a coluna passa a não aceitar vazio
    (`sql/167`). A reserva criada depois da exclusão é uma consulta nova e entra. Fica como antes (o risco aceito da
    DEC-313) a reserva criada entre o cancelamento de verdade, sem hora, e a exclusão: vira a tarefa para a equipe
    conferir;
  - **a reserva remarcada lá fica guardada com o horário novo:** quando a leitura vê a reserva guardada ainda ativa no
    Reservio, o 12 grava o horário de lá na guardada e na tarefa "Cancele no Reservio" (a equipe a acha no horário
    novo). E a guardada pelo código (só códigos e horários) sai 2 dias depois do horário **e** 400 dias depois da
    exclusão: a reserva remarcada para além dos 60 dias da leitura pela data só aparece mais tarde, e o 12 ainda precisa
    reconhecê-la. A guardada que ganha o código perde a chave do telefone (o 12 a tira quando liga; as de hoje, no
    `sql/167`). O WhatsApp de alertas não sai de novo com o horário novo: a tarefa já avisada mostra o horário novo no
    painel (Hoje, "Precisa de você");
  - **a limpeza é do 03, todo dia, de todas as clínicas:** a `rx_integracao_limpar` (chamada pela `rx_limpeza_prazos`)
    apaga a guardada sem código 2 dias depois do horário, a com código pela regra acima, a tarefa resolvida há mais de
    30 dias e o nome da tarefa resolvida há mais de 1 dia; a tarefa "Cancele no Reservio" sem a consulta, ainda aberta,
    com o horário passado há mais de 30 dias, sai como resolvida pelo sistema (a reserva ficou no passado e nenhuma
    leitura a vê mais; sem isso, o nome ficaria enquanto a integração existisse). O 12 só tira a guardada quando a reserva volta cancelada do
    Reservio (a de agora) e continua apagando as tarefas resolvidas da clínica que lê;
  - **a tarefa sem a consulta guarda o nome do paciente** (`integracao_pendencias.nome_paciente`): o gatilho põe o nome da
    consulta excluída na tarefa aberta e na nova; na guardada sem código que o 12 acha depois, o nome que o Reservio tem.
    O aviso do 12 e o painel (Hoje, "Precisa de você") usam o nome da consulta ou, sem ela, o da tarefa. O nome sai 1 dia
    depois de a tarefa ser resolvida.
- **Por quê:** a regra da DEC-313 (a cancelada na RXSync nunca volta) precisa valer também quando a equipe remarca lá em
  vez de cancelar, sem prender a consulta nova de verdade; o que a integração guarda tem prazo, e o prazo não pode
  depender de a clínica estar no ar; e a tarefa só serve se a equipe souber qual reserva cancelar.
- **Descartado:** manter a guardada pelo código para sempre (ela não sai nunca se a reserva ficar no passado); guardar o
  nome na `integracao_reservas_excluidas` (o nome só serve à tarefa, e a guardada sem código vira tarefa com o nome que o
  Reservio tem); tirar a hora do cancelamento de todas as canceladas antigas (`alterado_em` é a hora da última mudança e
  não dá para inventar a do cancelamento: o risco aceito da DEC-313 para a cancelada não excluída continua).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. O código: o `sql/167` (o gatilho `rx_agenda_excluida_guardar`, a `rx_integracao_pendencias`, a
  `rx_integracao_limpar` e a `rx_limpeza_prazos`) e o workflow 12 ("Integrações ativas" e o código compartilhado: a
  leitura guarda o horário novo da guardada, a gravação o grava e a tarefa nova leva o nome); os testes: os cenários
  `12_rsv_r1_excluida_sem_hora_nova_entra`, `12_rsv_r2_excluida_remarcada_fica` e `12_rsv_r4_excluida_tarefa_com_nome`,
  que falhavam no código de antes (o registro do incidente mostra a saída), o `12_rsv_n1_excluida_sem_codigo_nao_volta`
  (agora com o nome e sem a chave do telefone depois de ligar) e o `12_reservio_excluidas_sql167_teste.sql`; o
  `03_prazos_sem_demo` conta a chave nova da `rx_limpeza_prazos`. A revisão independente (Opus) pediu a chave do
  telefone fora da guardada que ganha o código e o prazo da tarefa aberta sem a consulta; os dois entraram.
- **Código antigo:** —
- **Origem:** os riscos menores das revisões do orquestrador de 08/12 e 09/12/2026 ao #417, trazidos em 09/12.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md) (seção 12), [`banco.md`](mapa/banco.md),
  [`funcionalidades.md`](mapa/funcionalidades.md); o registro em [`incidentes/`](incidentes/LEIA-ME.md).

### DEC-321
**A IA das clínicas e da Central no Claude, com a OpenAI de reserva**
- **Data:** 09/12/2026 (os documentos acertados em 10/12/2026: a Anthropic nos Termos v14).
- **Contexto:** a decisão do Jean de 09/12/2026: a assistente das clínicas (a Rúbia, workflow 10), o assistente de
  gestão (13) e a IA da Central (06), que respondiam pela OpenAI, passam ao Claude, como a Maria Luísa (o padrão dela:
  falha ou crédito acabado vai à reserva com aviso, e uma conferência de hora em hora volta ao Claude com outro aviso).
  O cache de prompt de verdade é o do ADR 0017 do `saas-standards` (item 10).
- **Decisão:**
  - **quem responde:** o Claude Sonnet 5.5 nas três (conversa com ferramentas), com o esforço baixo no 10 e no 13 e o
    médio no 06; o Haiku 5.5 fica com a tarefa simples (a conferência do 09). A OpenAI continua com o que já fazia fora
    da conversa (transcrever o áudio e ler a foto e o documento) e vira a **reserva automática**;
  - **o 08 ("Perguntar à IA")** é o único lugar que fala com a IA na conversa: recebe do 06, do 10 e do 13 (só eles
    podem chamar) o pedido no formato de antes e escolhe quem responde (`rx_ia_escolher`). Ao Claude, por HTTP: o texto
    fixo primeiro, com o ponto de cache no fim dele, e o que muda a cada mensagem depois; o segundo ponto na última
    mensagem (nas voltas das ferramentas, o pedido seguinte lê do cache o que veio antes). O consumo, com o
    `cache_read_input_tokens` e o `cache_creation_input_tokens`, vai à `ia_uso`, só números, por dia, por 13 meses;
  - **a reserva (o padrão da Maria):** crédito acabado (402, `billing_error` ou "credit balance") liga a reserva, com um
    aviso só na troca, e tudo vai à OpenAI; outro erro (sobrecarga, limite, fora do ar) manda só aquela mensagem à
    OpenAI, com um aviso por dia, sem esperar; a recusa do Claude não vai à OpenAI (o workflow que chamou trata como
    falha da IA), com um aviso por dia. **O 09**, de hora em hora, só com a reserva ligada, faz uma chamada mínima ao
    Claude; respondeu, desliga a reserva e avisa. Nenhum aviso leva a conversa;
  - **o 10 e o 13 sem o nó de agente:** o agente do n8n não põe o ponto de cache nem devolve o consumo do cache. A volta
    das ferramentas virou nós comuns (`scripts/ia_agente_claude.mjs`): as mesmas instruções (com o que muda no fim, depois
    da linha "O QUE VALE SÓ PARA ESTA MENSAGEM"), as mesmas ferramentas e os mesmos limites de voltas, uma ferramenta por
    vez, e o "Agente IA" devolve o mesmo que antes aos nós de depois. A IA da Central (06) pede ao 08 nas 4 rodadas;
  - **ligar aos poucos (duas chaves em Mais › Ajustes da Central, desligadas):** a `ia_claude_interna` liga a clínica
    interna e a IA da Central; a `ia_claude_todas` liga todas. **A ordem (decisão do Jean de 09/12/2026):** em 10/12/2026,
    liga a `ia_claude_interna` e testa; dando certo, liga a `ia_claude_todas` no mesmo dia. Cada clínica só passa ao
    Claude com o ok dela aos Termos v14 registrado (o aceite, ou o fim dos 30 dias do aviso): o Anexo II promete avisar
    suboperador novo com 30 dias. Não é um PR novo: é tocar a chave;
  - **os documentos:** a Anthropic entra no Anexo II dos **Termos v14** (publicados em 10/12/2026, só com essa mudança)
    e na **Política v34**, junto com a mensagem que chega antes do go-live (DEC-319, #423). O aviso de uma versão só
    começa no dia seguinte ao da última mudança dela (`termos_versoes.mudou_em`): o da v14 sai a partir do dia seguinte ao da publicação deste SQL (11/12, se entrar em 10/12), com o
    aceite antecipado pela faixa "Termos atualizados", e lista também o que a v13 mudou para quem ainda está na v12. A
    primeira forma deste PR punha a Anthropic na própria v13, ainda não avisada; o #425 entrou às 8h de 10/12, quando o
    25 já tinha começado a avisar a v13, e o `sql/168` parou com erro, como previsto, sem nada no banco e sem publicar
    os workflows. Por isso a Anthropic virou a v14, e a v13 avisada não muda. O aceite pelo WhatsApp (DEC-322) passa a
    ser o da v14;
  - **a credencial:** "API do Claude (RXSync)", só da RXSync, do tipo oficial do n8n para a Anthropic (`anthropicApi`,
    não Header Auth), criada pelo Jean no n8n em 09/12/2026 com a conexão testada; o repositório guarda só o nome e o id.
    Os nós do Claude no 08 e no 09 usam a credencial pelo tipo (`predefinedCredentialType`, `anthropicApi`) e mantêm
    o cabeçalho `anthropic-version` (o `verificar.mjs` confere). O id entrou por PR (`node scripts/ia_credencial.mjs <id>`,
    que também troca o tipo); antes dele, a publicação deixava o 06, o 08, o 09, o 10 e o 13 como estavam no ar.
- **Por quê:** a mesma IA da Maria nos negócios do Jean, com o cache de verdade (o texto fixo das instruções é a maior
  parte de cada pedido) e sem a conversa parar quando o crédito acaba. A chave por etapa deixa o Jean ver a clínica interna
  antes de todas.
- **Descartado:** o nó de agente do n8n com o modelo da Anthropic (sem o ponto de cache e sem o consumo do cache); uma
  ponte por webhook entre o agente e o 08 (seria uma senha nova, DEC-296); esperar e tentar o Claude de novo antes da
  reserva, como a Maria (a pessoa esperaria no WhatsApp); mudar a v13 depois de avisada (o aviso que a clínica
  recebeu não falava da Anthropic); ligar todas as clínicas sem esperar os Termos v14 (o Anexo II pede os 30 dias); a
  credencial genérica de cabeçalho (Header Auth com `x-api-key`), trocada pelo tipo oficial da Anthropic no n8n.
- **Questões abertas:** nenhuma. A comparação dos modelos nas conversas de ensaio da Rúbia (Sonnet 5.5, Opus 5.5 e a
  OpenAI de hoje) é o `scripts/ia_comparar.mjs`, rodado com chaves de teste antes de ligar a chave das clínicas.
- **Situação:** vigente, desligada até as chaves. O código: o `sql/168`, os workflows 06, 08, 09, 10 e 13, os scripts
  `ia_agente_claude.mjs`, `ia_credencial.mjs` e `ia_comparar.mjs`, a publicação (a credencial sem id fica de fora) e o simulador
  (a volta das ferramentas); os testes: os cenários `08_*`, `09_*`, `10_ia_*`, `13_ia_*` e o
  `08_ia_claude_sql168_teste.sql`. A ordem do Merge: a pilha linear (o #403, o #401, o #402, o #400, o #408, o #406, o
  #407 e o #404 a #413, com a v13 no `sql/149`), o #425, o #431 (a Anthropic na v14, com o `sql/168` acertado antes
  de chegar ao banco, e o erro do SQL visível na publicação) e, logo depois da publicação do #431, o par do site
  (a página dos Termos v14 e a Política v34); por último, o #426 (o id da credencial). O 10 e o 13
  saem da versão que já tem o #402 (DEC-296: as ferramentas do 10 chamam o próprio 10 e o 12 por dentro do n8n) e o
  #403, trocados pelo `node scripts/ia_agente_claude.mjs` (as ferramentas viram "Executar workflow" da volta do 08, com
  a clínica e a conversa do 10, nunca da IA); quem mexer depois no 10 ou no 13 a partir do nó de agente roda o script de
  novo. Os "Notificar" do 08 e do 09 chamam o 02 por dentro do n8n, como os outros (DEC-296), e o 08 e o 09 entram na
  lista de quem pode chamar o 02. O 06 manda à `rx_central_ia_passo` o `usage` que o 08 devolve na `resposta`, no
  formato da OpenAI (com o `prompt_tokens_details.cached_tokens` e o `.cache_write_tokens`, também quando responde o
  Claude), e o `sql/156` (DEC-309) soma o cache como antes.
- **Código antigo:** —
- **Origem:** decisão do Jean de 09/12/2026, trazida pelo orquestrador.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md), [`central.md`](mapa/central.md), [`sistema.md`](mapa/sistema.md),
  [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-322
**O aceite dos Termos v14 por WhatsApp, confirmado pelo Jean**
- **Data:** 09/12/2026 (a versão passou à v14 em 10/12/2026, com a DEC-321).
- **Contexto:** a passagem das clínicas ao Claude (DEC-321) espera os Termos v14 valerem para cada uma: o aceite, ou o
  fim dos 30 dias do aviso. Não há aceite pelo painel para estas clínicas; o Jean preferiu falar com elas.
- **Decisão:**
  - o Jean avisa as clínicas pelo WhatsApp (a assistente passa a usar o Claude, da Anthropic; os dados são os mesmos e
    ficam guardados do mesmo jeito), com o link da v14 (`https://rxsync.com.br/termos/2026-12-v14.html`), para o ok
    valer para um texto definido; o "ok" de cada uma nessa conversa vale como o aceite da atualização dos Termos;
  - **o canal oficial continua o e-mail:** o aviso de 30 dias por e-mail (o 25) segue o canal oficial das versões novas
    dos Termos; o WhatsApp é um canal a mais, que só antecipa o aceite de quem respondeu; quem não respondeu segue pelo
    e-mail e pelos 30 dias;
  - a prova de verdade é a conversa: o Jean guarda a conversa de cada clínica em captura de tela, fora do repositório,
    pelo mesmo prazo do registro do aceite;
  - o aceite é gravado pelo `sql/169` em `aceites_documentos`, com o contexto "WhatsApp, confirmado pelo Jean", sem IP
    nem navegador: o aceite grava só a clínica, a hora e o canal, e uma linha no registro da Central. Nenhum telefone
    entra no repositório nem no aceite, nem o da clínica (a prova é a captura de tela que o Jean guarda). A hora é a do
    ok, como o WhatsApp mostra (ao minuto, em
    Brasília), gravada no fim daquele minuto, para nunca ficar antes do ok. A `rx_termos_aceite_whatsapp` recusa a
    clínica que não existe, a hora no futuro e a hora antes de 10/12/2026 (quando a v14, com a Anthropic, foi publicada), e não
    duplica; a hora em texto só vale no formato AAAA-MM-DD HH:MM; o código errado na lista para o arquivo com erro;
  - com o aceite gravado, a clínica passa ao Claude na próxima mensagem (com a `ia_claude_todas` ligada) e o 25 não
    reserva para ela o aviso de 30 dias da v14 (que começa a sair no dia seguinte ao `sql/168`); o aviso que o 25 já
    mandou ou já reservou sai como saiu, e a passagem ao Claude não muda.
  - **a ordem (decisão do Jean de 09/12/2026; a v14 em 10/12/2026):** o ok vale para a v14 e é dado depois de ela ser
    publicada (o `sql/168` aplicado e a página no site); o orquestrador troca os marcadores do `sql/169` pelo código e
    pela hora do ok de cada clínica antes do Merge (com uma clínica só, apaga a outra linha); liga a `ia_claude_interna` e testa; dando
    certo, liga a `ia_claude_todas` no mesmo dia. Cada clínica passa ao Claude só com o ok dela registrado (este
    aceite, ou o fim dos 30 dias do aviso); a que não deu o ok segue na OpenAI.
- **Por quê:** o caminho mais simples para as clínicas de hoje, com a prova do aceite guardada como a dos outros
  caminhos.
- **Descartado:** esperar os 30 dias do aviso; o aceite pelo painel (as clínicas não usam a faixa "Termos
  atualizados"); gravar o aceite com a hora do Merge (não seria a hora verdadeira do ok); gravar o
  número de onde veio o ok (seria telefone no repositório, que nunca tem telefone, nem de clínica).
- **Questões abertas:** nenhuma.
- **Situação:** vigente. O código: o `sql/169`; o teste: o `59_aceite_whatsapp_sql169_teste.sql`.
- **Código antigo:** —
- **Origem:** decisão do Jean de 09/12/2026, trazida pelo orquestrador.
- **Mapa:** [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md); os pontos jurídicos em
  [`lgpd/pontos-juridicos.md`](lgpd/pontos-juridicos.md).

### DEC-324
**O mini teste: valores de exemplo, o próximo passo e a origem "página inicial"**
- **Data:** 10/12/2026.
- **Contexto:** um lead do mini teste (fisioterapia, 10/12 às 0h22) mostrou três pontos, trazidos pelo orquestrador:
  - a assistente deu a avaliação por R$ 150 (50 min), a sessão por R$ 120 e o pacote de 10 por R$ 1.000. Não foram
    inventados: são os valores de exemplo fixos da fisioterapia no workflow 40 (o "Validar cadastro", desde a DEC-042),
    mas a assistente os dizia como se fossem da clínica de quem testava, sem ninguém perguntar;
  - a conversa acabou em "vou encaminhar", sem oferecer o próximo passo;
  - a origem do lead aparecia só como "/".
- **Decisão:**
  - **valores:** os valores do teste continuam (mostram como a assistente responde preço), mas o pedido à IA diz que
    são de exemplo. A assistente só fala de valor, duração ou pacote se a pessoa perguntar, como a Rúbia (workflow 10),
    e, ao dizer um, avisa na mesma frase que é um valor de exemplo deste teste. Nada fora da lista, como antes;
  - **próximo passo:** cada resposta termina com um próximo passo, numa pergunta só, sem repetir pergunta já feita.
    Quando a pessoa conta o que precisa, a assistente oferece o serviço principal do modelo (a avaliação, na
    fisioterapia) com até 3 horários livres; logo depois de marcar, só confirma. O que é clínico ela não responde:
    diz que quem vê é o profissional, na consulta, e que é ele quem indica o tratamento, e oferece o horário. Na urgência, nada muda (pronto-socorro ou 192,
    sem horário). O teste segue com uma resposta por mensagem, de até 3 frases curtas;
  - **a Rúbia (workflow 10) não muda:** ela já oferece horários (o valor só se perguntarem), só passa à equipe nos
    casos da lista ("PASSAR PARA UM HUMANO", urgência, consulta de outro número) e, ao devolver o diagnóstico, oferece
    agendar; os balões seguem a DEC-272 e a DEC-284 (de 1 a 3, uma pergunta só, no fim). A regra da DEC-272 de não
    oferecer consulta a quem não pediu vale para o assunto que não é da clínica, não para quem conta o que precisa;
  - **origem:** o teste já guarda a página em que a pessoa estava e a campanha (utm_source, utm_medium e utm_campaign,
    DEC-261). O "/" era a página inicial sem campanha: a `rx_lead_origem` passa a escrever "página inicial" (`sql/171`);
    a origem sem página (o cadastro parado, só com a campanha) segue como antes.
    De onde a pessoa veio antes do site (o endereço de referência) o site não manda: guardá-lo muda a Política de
    Privacidade, e fica como questão para o Jean (abaixo).
- **Questão respondida:** guardar também de onde a pessoa veio antes do site, só o domínio → sim (DEC-325).
- **Descartado:** tirar os valores do teste (a demonstração deixaria de mostrar como a assistente responde preço);
  mandar o endereço de referência sem mudar a Política.
- **Código antigo:** —
- **Origem:** pedido do orquestrador de 10/12/2026, a partir do lead do mini teste.
- **Mapa:** [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md).

### DEC-325
**De onde a pessoa veio: só o domínio, com a Política v35**
- **Data:** 10/12/2026.
- **Contexto:** a resposta do Jean de 10/12/2026 à questão da DEC-324: guardar de onde a pessoa veio antes do site, só o
  domínio (como google.com), nunca o endereço completo, com a linha nova na Política, no menor PR possível.
- **Decisão:**
  - **o site** (`assets/consentimento.js` do `rxsync`): na primeira página da visita, se o endereço de referência é de
    outro site, guarda na aba (`sessionStorage`, some quando a aba fecha) só o domínio, em minúsculas e sem "www.". Não
    depende do "Aceitar" dos cookies e não vai ao Google: vai só com o que a própria pessoa manda (o teste ao vivo, o
    pedido de demonstração e o chat), como a campanha (DEC-259). O teste e o pedido de demonstração levam o domínio na
    página (`?ref=dominio`); o chat, no campo `referencia`;
  - **o servidor** (`sql/172`): a `rx_lead_dominio` limpa o domínio (qualquer coisa que não seja um domínio vira nulo);
    o chat (45 e `rx_chat_pedido_gravar`) guarda a página com o `?ref=dominio`; a `rx_lead_origem` acrescenta
    "veio de google.com" na Central › Leads. Sem coluna nova: o domínio fica junto da página, com o mesmo prazo dela;
  - **a Política v35** diz isso na lista do que o site guarda na aba (seção 9) e nas operações do pedido de demonstração,
    do teste, da Maria e do chat (seção 3); a página de criar a conta aceita a v34 e a v35;
  - **o que fica de fora:** o domínio só existe quando a primeira página da visita carrega o `consentimento.js` (quem
    chega por um guia, sem JavaScript, fica sem); um IP ou o próprio site nunca entram. O evento do chat para a Maria
    leva o domínio dentro da página (`origem.pagina`); passá-lo ao campo `origem.referrer` fica para outro PR.
- **Descartado:** guardar o endereço completo de referência (pode trazer a busca da pessoa ou um identificador);
  uma coluna nova só para o domínio (o PR menor guarda junto da página).
- **Código antigo:** —
- **Origem:** resposta do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [`site.md`](mapa/site.md), [`banco.md`](mapa/banco.md), [`funcionalidades.md`](mapa/funcionalidades.md);
  [`lgpd/controladora.md`](lgpd/controladora.md) (C2, C4 e C5).

### DEC-326
**O assistente de gestão num balão, e no painel em todos os planos**
- **Data:** 10/12/2026.
- **Contexto:** a decisão do Jean de 10/12/2026: o assistente de gestão (o workflow 13) era difícil de achar (um ícone
  no alto, só no Gestão) e passa a ser de todos os planos, inclusive do teste de 7 dias; a IA da Central (o 06) ganha o
  mesmo lugar. O desenho, a conferência dos exemplos, a pesquisa e a prancheta estão em
  [`front/assistente-balao.md`](front/assistente-balao.md) (prancheta `_pranchetas/assistente-balao.html` do `rxsync`);
  o Jean aprovou as fotos e respondeu as 8 questões no mesmo dia.
- **Decisão:**
  - **o balão:** o ícone de conversa sai do cabeçalho do painel e da Central e vira um botão no canto de baixo, à
    direita, em todas as telas; no celular, só o desenho, acima da barra de baixo e ao lado da ação fixa da tela (que
    encolhe para ele nunca a cobrir); do iPad em diante, com o nome "Assistente de gestão";
  - **a apresentação:** no primeiro toque no balão (nunca sozinha), 3 passos dentro da conversa: o que ele faz, um
    exemplo de cada nível (simples, médio, mais completo) só do que o plano da clínica tem (`rx_recursos`), e "nada muda
    sem o sim", com o "Desfazer"; "Pular" em todos; rever por "Como funciona", no alto da conversa, e por "Rever o tour",
    em Conta. A marca fica em `painel_usuarios.tour` (chave `assistente_gestao`, `sql/081`), por pessoa;
  - **os exemplos:** os 12 do Jean conferidos contra o `scripts/ajustes_assistente.json`, com 4 frases trocadas e
    confirmadas (o 1 sem número escrito; as vésperas de Natal e de Ano Novo no 5; 2 dias e 3 horas antes no 6; "antes de
    marcar" no 10). O que está fora da lista (o link de pagamento, o telefone de urgência, a equipe, o plano) não entra;
  - **em todos os planos, no painel:** uma chave nova da `rx_recursos`, `assistente_painel`, sempre verdadeira; o
    `assistente_dono` continua do Gestão, do Enterprise, da liberação e do teste e passa a cobrir só o assistente **pelo
    WhatsApp** (os números autorizados) e o **resumo do dia**. Nenhum workflow confere o nome do plano (DEC-063, DEC-102,
    DEC-166). O teste de 7 dias segue com o que tem hoje (tudo do Gestão, DEC-166);
  - **o nome:** "o assistente de gestão", no masculino (o dicionário e os Termos), para não confundir com "a
    assistente" que atende os pacientes;
  - **nasce ligado:** o assistente de gestão e o "Pode fazer alterações" vêm ligados nas contas novas, inclusive no
    teste; nada muda sem o "sim" (DEC-209). Descer para o Essencial não desliga o assistente no painel;
  - **o limite:** 20 perguntas por dia no Essencial e no teste; 60 no Gestão e no Enterprise, como hoje (pela
    `rx_recursos`; o limite próprio da clínica continua valendo por cima);
  - **o "Desfazer":** no cartão "O que mudou" e no WhatsApp ("desfaz"), por 24 horas, sem nova pergunta, só se o ajuste
    não mudou depois;
  - **a Central:** o mesmo balão, sem apresentação e sem exemplos na conversa vazia;
  - **o código (saiu):** o `sql/173` (a `rx_recursos` com o `assistente_painel` e o `assistente_limite_dia`; o
    `assistente_dono_ativa` e o `dono_pode_editar` com `SIM` por padrão nas contas novas; a `rx_cadastro_plano_desce` sem
    desligar o assistente; a `rx_central_validar` com o recurso novo; a `rx_assistente_ajuste_propor` e a
    `_confirmar` com o recurso por canal; o "Desfazer" no servidor: a confirmação guarda o retrato de antes, a
    `rx_assistente_ajuste_gravada` o de depois, e a `rx_assistente_ajuste_desfazer` volta uma vez, até 24 horas depois da
    confirmação, só o que a própria proposta mudou e só se o ajuste está como ela deixou; os Termos v15 e a Política v36);
    o workflow 13 (o recurso pelo canal, o limite da `rx_recursos`, o "Desfazer" pelo painel e o "desfaz" no WhatsApp,
    gravados pelo 24 como toda mudança);
  - **o que a revisão do código acertou (saiu no mesmo par de PRs):** no painel do Essencial, as ferramentas do plano
    Gestão ficam de fora das instruções e do pedido à IA e o "Validar ação" do 13 recusa com a frase do plano: o recado aos
    pacientes pede o `assistente_dono`, e as leituras dos documentos, da lista de espera e das pesquisas, o `documentos`,
    a `fila` e a `pesquisa` (os Termos v15, Anexo I, item 3). O "Desfazer" é da clínica, não da sessão: qualquer pessoa do
    painel da clínica desfaz dentro das 24 horas (quem pode mudar o ajuste, o 24 confere pela sessão de quem tocou), fica
    quem pediu (`desfeita_por`) e, ao abrir a conversa, o painel pede ao 13 a lista do que ainda dá para desfazer
    (`rx_assistente_ajuste_desfaziveis`), para o "O que mudou" voltar depois de recarregar ou em outro aparelho. No
    WhatsApp, "desfaz" com uma proposta esperando a confirmação é um "não" a ela (a anterior não é desfeita); sem
    proposta, desfaz a última de lá, e a resposta diz a hora da mudança. Um segundo pedido em menos de 2 minutos é
    recusado, e o pedido sai se o 24 não gravou. A criação de um item novo não se desfaz (os Termos v15 dizem). As
    propostas saem 2 dias depois da criação, numa limpeza de todo dia no workflow 03 (`rx_assistente_propostas_limpar`):
    nenhuma fica mais de 3 dias, como diz a Política v36. No painel, a recusa de vez deixa o botão desligado e o toque
    entra no histórico da conversa; o 24 (ligar o assistente pede o `assistente_painel`; o limite em Resultados);
    o painel (o balão, a apresentação, o "Desfazer", o Essencial sem o WhatsApp, os documentos, o recado aos pacientes
    e o resumo do dia); a Central (o
    balão, sem os exemplos); os Termos v15 e a Política v36; a página inicial, os preços e a página do painel; o
    mapa e o catálogo.
- **Por quê:** pedido do Jean: o que a clínica teria de achar nos Ajustes, ela só pede; o ícone do alto passava
  despercebido. O balão aberto pela pessoa, curto e com "Pular", é o que a pesquisa do desenho (seção 5) indica.
- **Descartado:** a apresentação abrindo sozinha (disputaria a primeira vista com o tour e o cartão de estado); o nome
  escrito no balão do celular (ocupa a linha da ação fixa); o WhatsApp e o resumo do dia no Essencial; as 60 perguntas
  no Essencial e no teste.
- **Código antigo:** o ícone do assistente no alto do painel (`#btnChat`) e da Central (`#btn-assistente` no cabeçalho)
  e os 3 exemplos da conversa vazia da Central saíram; a recusa "faz parte do plano Gestão" no pedido pelo painel (o 13,
  o 24 e a `rx_assistente_ajuste_propor`) passou a valer só para o WhatsApp.
- **Origem:** decisão e respostas do Jean de 10/12/2026 (Q-AB-1 a Q-AB-8 do desenho), trazidas pelo orquestrador.
- **Mapa:** [`painel-novo.md`](mapa/painel-novo.md), [`planos.md`](mapa/planos.md),
  [`funcionalidades.md`](mapa/funcionalidades.md), [`central.md`](mapa/central.md) (no PR do código).

### DEC-327
**Mensagem da própria clínica nunca é pergunta ao assistente de gestão**
- **Data:** 10/12/2026.
- **Contexto:** em 10/12/2026, às 13h42, o aviso "Você chegou ao limite de 20 perguntas por dia ao assistente" saiu do
  número de uma clínica do Essencial dentro da conversa dela com um número de `dono_whatsapp`, sem que ninguém da clínica
  tivesse usado o assistente. A mensagem que a clínica manda do próprio celular (fromMe) chega ao Chatwoot como
  "incoming", na conversa com o contato (DEC-272). O "Mensagem é nova?" só a barrava quando a Evolution achava a
  mensagem pelo id; sem o registro (um áudio, por exemplo), ela seguia. Na conversa com um número de `dono_whatsapp`, o
  "É o dono?" via o número do contato e mandava a mensagem ao 13: ela contava no limite do dia (`uso_mensagens.dono`) e a
  resposta saía nessa conversa. O limite de 20 do Essencial, que entrou no mesmo dia (DEC-326), fez o aviso aparecer.
- **Decisão:**
  - uma pergunta ao assistente é só uma mensagem de um número autorizado (`dono_whatsapp`) **confirmada** como vinda dele:
    o "Mensagem é nova?" marca `confirmada` quando a Evolution acha a mensagem e ela não é fromMe;
  - o "É o dono?" só abre o 13 com a mensagem confirmada; sem a confirmação, a mensagem do número do dono **para ali**:
    nem o assistente de gestão nem o atendimento respondem, e nada conta no limite;
  - a conversa com paciente e com qualquer outro contato não muda (o assistente de gestão nunca respondeu nelas: o 10 só
    vai ao 13 quando o contato da conversa é um número de `dono_whatsapp`; a única escrita do 13 em conversa de paciente
    é o recado que o dono pede, a `avisar_pacientes`);
  - risco aceito: a mensagem de verdade do dono que a Evolution não acha (fora, lenta, áudio não gravado) fica sem
    resposta, em vez de virar mensagem de paciente.
- **Por quê:** a mensagem que a clínica manda nunca é pedido ao assistente; responder ou contar por ela gasta o limite do
  dia e escreve dentro de uma conversa da clínica.
- **Descartado:** reler a Evolution até achar a mensagem (atrasa toda mensagem do dono; fica para depois, se o dono de
  verdade tiver mensagem sem resposta por falta do registro).
- **Origem:** o caso de 10/12/2026 trazido pelo orquestrador.
- **Mapa:** [`atendimento.md`](mapa/atendimento.md).

### DEC-328
**A importação da agenda aceita o arquivo .ics (Google Agenda, Outlook e Calendário do Mac), sem integração com o Google**
- **Data:** 10/12/2026.
- **Contexto:** a decisão do Jean de 10/12/2026: a clínica que usa o Google Agenda (ou o Outlook, ou o Calendário do
  iPhone) quer trazer a agenda para a RXSync. O Google Agenda, o Outlook e o Calendário do Mac exportam o mesmo formato, o
  arquivo .ics (iCalendar, RFC 5545); o Calendário do iPhone e do iPad não exporta (a agenda do iCloud sai pelo Mac). A
  importação da DEC-093 só aceitava a planilha CSV.
- **Decisão:**
  - **o fluxo (sem visual):** quem importa é o dono ou a equipe, uma vez, na chegada da clínica, em todos os planos. Em
    Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema, a mesma página aceita a
    planilha CSV e o arquivo .ics. (1) Arquivo: a clínica escolhe o .ics (o texto diz como exportar do Google Agenda, que
    baixa um .zip com o .ics dentro, do Outlook e do Calendário do Mac, no menu Arquivo, Exportar; que o Calendário do
    iPhone não exporta; e que a RXSync não se conecta à conta). O .zip escolhido por engano recebe "Abra o .zip (no
    iPad, toque nele no app Arquivos) e escolha o arquivo .ics de dentro"; enquanto o arquivo é lido, "Lendo o
    arquivo…" (a leitura ou a prévia de um arquivo antigo, terminada depois, não sobrescreve a do novo). (2) Colunas: o .ics pula este passo, porque as
    informações já são conhecidas; só com a agenda por médico ligada, a clínica escolhe o médico (e o tipo) de todas as
    consultas do arquivo, porque o conflito de horário depende dele. (3) Prévia: as contagens de sempre, até 5 nomes de exemplo
    (a clínica vê se o calendário certo foi escolhido), quantas entram sem telefone, com o aviso de que não recebem
    lembrete ("ponha o telefone no título do evento antes de exportar"), e quantos telefones foram descartados. (4) "Importar N" e a confirmação, como na DEC-093. Toques do
    arquivo escolhido até a gravação: 1 sem a agenda por médico ("Importar N"; a planilha pede 2, com o "Ver a prévia"),
    4 com ela (médico, tipo, "Ver a prévia" e "Importar N"), mais a confirmação;
  - **o que sai de cada evento (VEVENT), no aparelho:** o início e o fim (DTSTART e DTEND, ou DTSTART e DURATION; sem os
    dois, a duração padrão da clínica), sempre convertidos para o fuso da clínica; o título (SUMMARY) vira o **nome do
    paciente**, inteiro, sem o telefone quando ele estiver no título; o serviço fica "Consulta" (ou o do tipo escolhido,
    com a agenda por médico); o UID vira o **código de origem** (o código longo do Outlook vira um código curto e fixo,
    até 80 caracteres; cada ocorrência de um evento repetido ganha o seu); STATUS:CANCELLED vira cancelada (a futura
    fica fora e a passada entra como histórico, como na DEC-093);
  - **o telefone:** procurado só no texto do evento, pelo padrão de telefone brasileiro com DDD, e só os dígitos vão ao
    servidor. Do **título**, qualquer telefone; da **descrição e do local**, só o **celular** (11 dígitos com o DDD, o
    terceiro é 9), porque o fixo ali costuma ser o da clínica; o texto depois do link da videochamada
    ("meet.google.com", "teams.microsoft", "zoom.us") é ignorado, e também o número logo depois de "(BR)" ou de "PIN"
    (a sala); "PIN" em texto comum ("PIN do estacionamento") não corta nada. O **número achado na descrição ou no local
    que aparece em eventos com nomes diferentes é descartado** (é da clínica ou da recepção, não do paciente): essas
    consultas entram sem telefone, e a prévia diz quantos números foram descartados. O **telefone do título fica
    sempre**, mesmo repetido em nomes diferentes ("Ana" e "Ana Souza retorno", a família no mesmo celular): o servidor
    já separa as pessoas pelo nome e pelo telefone (`rx_paciente_achar_criar`). A origem do telefone fica no aparelho. A **descrição e o local nunca saem do aparelho** (nada
    clínico, DEC-093): só servem para achar o telefone. Sem telefone, a consulta **entra sem telefone e sem lembrete**:
    o lembrete fica desligado nela mesmo que a clínica marque "Mandar lembrete", e a prévia, o fim da importação e a
    lista das importações dizem quantas;
  - **a consulta sem telefone (`sql/174`):** nenhum paciente é achado nem criado (o paciente é achado pelo telefone e
    pelo nome, `rx_paciente_achar_criar`; um nome igual pode ser outra pessoa). A consulta fica sem paciente até a equipe
    pôr o telefone nela (editar a consulta já liga o paciente). A consulta sem telefone pode ser editada e remarcada
    sem telefone (o workflow 24 aceita o telefone sem dígito, vazio ou "-", só quando ela já está sem telefone, e grava
    vazio; tirar o telefone de uma consulta que tem continua recusado, e a folha diz "Esta consulta tem telefone: ele
    não pode ficar vazio."). Na ficha, a consulta sem telefone diz "Sem telefone: não recebe lembrete", e a
    importada que ganhou o telefone depois diz que o lembrete continua desligado nela (`lembrete_desligado`, que o
    `agenda_listar` devolve). "Já existe" (sem duplicar): o mesmo código de origem, ou
    o mesmo início e o mesmo nome numa consulta também sem telefone; a repetida no mesmo lote, o mesmo início e o mesmo
    nome. Da planilha, o telefone continuava obrigatório (o servidor só aceitava o vazio com o sistema `ics`); desde a
    DEC-329, a planilha também aceita;
  - **o fuso:** a hora com TZID usa o fuso nomeado (os nomes do Windows que o Outlook usa para o Brasil, como "E. South
    America Standard Time", são traduzidos; um fuso que o próprio arquivo descreve com um deslocamento fixo também
    serve); a hora em UTC (com Z) é convertida; a hora sem fuso é a da clínica. Fuso desconhecido: o evento fica fora,
    com o motivo no relatório;
  - **o evento de dia inteiro** (data sem hora) fica fora, com o motivo no relatório: não é uma consulta com horário;
  - **o evento repetido (RRULE):** entram só as ocorrências de **12 meses atrás a 12 meses à frente**, nas formas
    simples (todo dia, toda semana com os dias da semana, todo mês no mesmo dia ou no "2ª terça", todo ano; com
    INTERVAL, COUNT e UNTIL). EXDATE tira a ocorrência; a ocorrência mudada (RECURRENCE-ID) entra no lugar da original.
    A regra mais complicada (BYSETPOS, BYHOUR e outras) deixa a série fora, com o motivo no relatório ("importe as
    consultas uma a uma"). Datas extras de uma série (RDATE) não entram. A data que não existe (30/02, 31/04, também
    no UNTIL) deixa o evento fora; o laço de cada série tem um limite de 20.000 voltas (contadas mesmo quando nenhuma
    data sai), e a série cortada nele vai ao relatório com o motivo. A série diária e a semanal sem COUNT começam perto
    da janela (a série de 1990 não percorre os anos até hoje), e o formato de data de cada fuso é guardado: 15.000
    eventos e 100 séries levam cerca de 1,3 s (antes, 78 s);
  - **o arquivo:** o leitor não usa sintaxe nova (nada de lookbehind), para carregar no Safari antes do 16.4; a
    linha que continua na seguinte (dobra de linhas) é juntada e os escapes (`\n`, `\,`, `\;`) são lidos; o alarme
    dentro do evento (VALARM) é ignorado. O relatório de conflitos e erros continua (CSV gerado no aparelho, com o
    início, o fim, o título e o código; nunca a descrição);
  - **a origem:** a importação fica com o sistema `ics` (`importacoes_agenda.sistema`), para a lista das importações
    ("Arquivo .ics") e o desfazer em 7 dias, que não muda;
  - **nenhuma integração com o Google:** nada de ler, marcar nem pedir autorização ao Google, à Microsoft ou à Apple;
    o leitor é código do próprio painel, sem biblioteca externa e sem chamada de rede (o teste de tela confere);
  - **o código (saiu):** o `sql/174` (a `rx_agenda_importar` e a `rx_agenda_importacoes`, cópias das do `sql/039`, e a
    coluna `importacoes_agenda.sem_telefone`); o workflow 24 passa o sistema `ics` (a lista fechada das colunas não
    muda, e o `verificar.mjs` continua conferindo); o painel (`painel/importar.js` do `rxsync`, o leitor do .ics; a lista
    das importações com o .ics e as sem telefone; a consulta sem telefone mostra "Sem telefone: não recebe lembrete" e
    não oferece "Abrir no WhatsApp"); o teste de tela `scripts/painel_importar_ics.mjs` do `rxsync` (arquivos inventados
    do Google, do Outlook e do Mac; o fixo da clínica, a sala do Meet, o número repetido na descrição, o do título em
    nomes diferentes e na família, o "PIN" em texto comum, a data que não existe e o .zip), os cenários `24_agenda_importar_ics.json` e `24_agenda_editar_*` (editar e remarcar sem telefone, também com
    "-", pôr o telefone depois, tirar o telefone recusado) e o teste `24_agenda_ics_sql174_teste.sql`.
    O conhecimento da Maria e o guia da agenda dizem a novidade.
- **Por quê:** a maioria das clínicas pequenas usa o Google Agenda; o .ics é o jeito de trazer a agenda sem dar à
  RXSync acesso à conta do Google e sem mandar nada clínico ao servidor.
- **Descartado:** a integração com o Google Agenda (ler ou marcar pela conta, pedir autorização); criar um paciente sem
  telefone (duplicaria e misturaria pessoas de mesmo nome); ligar a consulta sem telefone ao paciente de mesmo nome;
  expandir todas as ocorrências de um evento repetido (sem fim, sem limite); importar o evento de dia inteiro; mandar
  a descrição ao servidor para achar o telefone lá.
- **Questões respondidas:**
  - Q-ICS-1 → DEC-329 (a planilha CSV também aceita a consulta sem telefone; o Jean mudou a sugestão).
  - Q-ICS-2 → DEC-329 (com o telefone, o lembrete passa a valer, se a importação foi feita com "Mandar lembrete").
  - Q-ICS-3 → DEC-329 (fica como está).
- **Situação:** vigente. Completa a DEC-093.
- **Código antigo:** —
- **Origem:** decisão do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [painel](mapa/painel.md), [painel-novo](mapa/painel-novo.md), [atendimento](mapa/atendimento.md),
  [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-329
**As respostas do Jean às questões da DEC-328: a consulta sem telefone também pela planilha, o aviso de quantas faltam e o lembrete quando o telefone chega**
- **Data:** 10/12/2026.
- **Contexto:** a DEC-328 deixou três questões (Q-ICS-1 a Q-ICS-3). O Jean respondeu em 10/12/2026: a planilha CSV
  também passa a aceitar a consulta sem telefone (mudou em relação à sugestão, para adiantar a chegada da clínica e a
  assistente já operar), com um aviso claro no painel de quantas consultas estão sem telefone e o caminho para
  completar; quando a equipe põe o telefone, o lembrete passa a valer, se a importação foi feita com "Mandar lembrete";
  os eventos que não são consultas ficam como estão. Padrão para todas as clínicas, em todos os planos.
- **Decisão:**
  - **o fluxo (sem visual):** quem usa é o dono ou a equipe.
    - **Na importação** (Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema, da
      planilha ou do .ics): (1) Arquivo; (2) Colunas: só a data e o nome são obrigatórias; a coluna do telefone é
      reconhecida como antes, mas pode faltar, e a linha com o telefone vazio entra sem telefone (o telefone que veio e
      não tem DDD continua com erro); (3) Prévia: o número "sem telefone" e o aviso de que essas consultas não recebem
      lembrete até alguém pôr o telefone, que depois ficam na Agenda, no filtro "Sem telefone", que com o telefone o
      lembrete vale se a clínica marcar "Mandar lembrete", e que dá para pôr o telefone na planilha (ou no título do
      evento) antes; (4) "Importar N" e a confirmação, que diz "menos as sem telefone (até alguém pôr o telefone)"; o fim
      diz quantas entraram sem telefone e onde completar. Os toques da importação não mudam (DEC-093, DEC-328);
    - **depois, no dia a dia:** Hoje, em "Precisa de você", uma linha "N consultas sem telefone" ("Sem lembrete
      enquanto estiver sem telefone"; 2.000 ou mais aparece assim), só quando há alguma: as que ainda não começaram, confirmadas, sem bloqueio e sem nenhum dígito no
      telefone. Tocar abre a Agenda em lista, no filtro "Sem telefone", que só aparece quando há alguma (como o "Para
      fazer no Reservio"), com a dica "Abra a consulta, toque em "Remarcar" e ponha o telefone". Toques de Hoje até o
      telefone salvo: 4 (a linha, a consulta, "Remarcar" e "Salvar"), mais digitar o telefone. Quando a última é
      completada, a linha e o filtro somem;
  - **o encaixe:** a linha entra no "Precisa de você" de Hoje (molde A), ao lado das não pagas e das novas, um item por
    assunto; o filtro entra nos filtros da Lista da Agenda (molde B), com a contagem, ao lado do "Não pagas". Nomes do
    dicionário: "Sem telefone", "Precisa de você", "Remarcar". Nenhuma tela nova;
  - **o lembrete quando o telefone chega:** a regra fica no banco, num gatilho (`agendamentos_telefone_completo`,
    `sql/175`): a consulta importada sem telefone (nenhum dígito) que ganha um telefone com DDD, por qualquer caminho (o
    painel, a assistente de gestão, a API), passa a receber o lembrete se a importação dela
    (`importacao_agenda_id`) foi feita com "Mandar lembrete" (`importacoes_agenda.lembretes`). A escolha já fica na
    importação e a consulta já aponta para ela: nada novo é guardado. Sem importação, com a importação sem "Mandar
    lembrete" ou com um telefone sem DDD, o lembrete continua desligado (a ficha diz isso); trocar um telefone por outro
    não mexe no lembrete. Vale para o .ics e para a planilha;
  - **o servidor:** a `rx_agenda_importar` (cópia do `sql/174`) aceita o telefone vazio de qualquer sistema (`reservio`,
    `outro` e `ics`), com as mesmas regras da DEC-328 (sem paciente ligado, lembrete desligado, "já existe" pelo código ou
    pelo início e pelo nome, tenha a que existe telefone ou não, para a reimportação depois de a equipe pôr o telefone
    não duplicar); o workflow 24 ganha a lista `agenda_listar` com `sem_telefone` (as confirmadas que ainda não
    começaram, sem telefone, sem bloqueio, até 2.000), que alimenta a linha de Hoje e o filtro;
  - **Q-ICS-3:** fica como está (a prévia mostra até 5 nomes de exemplo e o desfazer vale 7 dias);
  - **o código (saiu):** o `sql/174` continua como estava; o `sql/175` (a `rx_agenda_importar` e o gatilho); o workflow
    24 (`agenda_listar` com `sem_telefone`); o painel (`painel/importar.js`: a coluna do telefone opcional, a linha sem
    telefone, a prévia e o fim; `06_hoje.js`: a linha em "Precisa de você"; `07_agenda.js`: o filtro "Sem telefone" e a
    dica); os testes: `scripts/painel_sem_telefone.mjs` do `rxsync` (a planilha com e sem a coluna do telefone, Hoje, o
    filtro e as fotos), os cenários `24_agenda_listar_sem_telefone.json` e `24_agenda_editar_poe_telefone_lembrete.json`
    e o teste `24_agenda_sem_telefone_sql175_teste.sql` (o teste do `sql/174` passa a esperar a planilha sem telefone).
- **Por quê:** a clínica chega mais rápido com a agenda inteira, mesmo a que não tem telefone, e a assistente já opera
  com ela; o aviso em Hoje e o filtro garantem que a falta do telefone não fique esquecida, e o lembrete volta sozinho
  quando o telefone chega, sem a equipe precisar lembrar de ligar.
- **Descartado:** exigir a coluna do telefone na planilha (era a sugestão da Q-ICS-1); guardar na consulta a escolha do
  lembrete (a importação já guarda e a consulta aponta para ela); ligar o lembrete sem a escolha da importação; um
  cartão ou uma faixa no alto de Hoje (o "Precisa de você" já é o lugar das pendências, um item por assunto); contar as
  sem telefone pela lista da agenda que o painel já carrega (ela vem com até 500 consultas desde 90 dias atrás e
  deixaria de fora parte de uma importação grande).
- **Situação:** vigente. Responde as Q-ICS-1 a Q-ICS-3 da DEC-328.
- **Código antigo:** —
- **Origem:** respostas do Jean de 10/12/2026, trazidas pelo orquestrador.
- **Mapa:** [painel](mapa/painel.md), [painel-novo](mapa/painel-novo.md), [atendimento](mapa/atendimento.md),
  [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)

### DEC-330
**O resumo do teste grátis por e-mail tem frequência por clínica: diária (o padrão) ou semanal**
- **Data:** 10/12/2026.
- **Contexto:** a decisão do Jean de 10/12/2026, trazida pelo orquestrador. O resumo do teste (DEC-166) sai todo dia,
  com os números de ontem; num teste mais longo, como um de 30 dias, seriam 30 e-mails.
- **Decisão:**
  - **o fluxo (sem visual):** quem escolhe é a equipe da RXSync, na Central, na página da clínica (a ficha em Clientes, aba
    Cadastro, grupo Configurações, "Frequência do resumo do teste"), uma lista fechada de duas opções: **diário** (o
    padrão de todas as clínicas, também das que já existiam) ou **semanal**. Uso raro (na chegada de um teste longo);
    toques da ficha da clínica até salvar: 4 (a aba Cadastro, o grupo Configurações, a lista e "Salvar"), mais a
    confirmação de sempre (nível 1, o registro e Avisos só com o nome do campo). A clínica não vê nem muda isso no painel;
  - **diário:** exatamente como na DEC-166 (do dia seguinte ao go-live até o último dia do teste, depois das 8h, com os
    números de ontem);
  - **semanal:** o workflow 25 manda o resumo quando o período (do dia do último resumo, ou do go-live se nunca saiu um,
    até ontem) chega a **7 dias ou mais**, com os números do período inteiro (mensagens de pacientes, consultas marcadas
    pela assistente e presenças confirmadas), o assunto "Seu teste: o que a assistente fez nesta semana" e as datas no
    texto ("de DD/MM/AAAA a DD/MM/AAAA"). Trocar de diário para semanal conta a semana a partir do último resumo; de
    semanal para diário, o diário volta no dia seguinte. O pedaço final do teste com menos de 7 dias não ganha resumo
    próprio: os números do teste vão no aviso de 2 dias antes do fim e o e-mail do fim fecha o teste (DEC-166);
  - **o que não muda:** um e-mail por dia no máximo, o aviso, a suspensão e a exclusão antes do resumo, só no teste
    novo (DEC-166), nada de paciente no e-mail, gravado depois que o Resend aceita (`25_jornada`). **Nenhum código de
    clínica no workflow**: o 25 lê a frequência pela `rx_teste_jornada`;
  - **a CLI-914 fica no semanal** (o `sql/176` grava; pode rodar de novo e não faz nada se ela não existir).
- **O código (saiu):** o `sql/176` (a coluna `cadastro.resumo_teste_frequencia`, `'diario'` por padrão; a
  `rx_central_campos`, cópia da do `sql/029`, com o campo nas configurações; a `rx_central_validar`, cópia da do
  `sql/173`, com a lista fechada, o vazio vale diário; a `rx_teste_jornada`, cópia da do `sql/068`, com a `frequencia` e,
  no semanal, a `semana` com o período e os números; o go-live lido pelos 10 primeiros caracteres do `data_golive`, que o
  cadastro grava com a hora, o que também corrige os números do teste no aviso de 2 dias antes); o nó "Classificar" do
  workflow 25; a Central (`central/fonte/05_clientes.js` do `rxsync`, o campo como lista); os cenários
  `25_resumo_semanal_*` e `25_resumo_diario_padrao` e o teste `25_resumo_frequencia_sql176_teste.sql`.
- **Por quê:** um e-mail por dia ao longo de um teste longo cansa a clínica; a semana inteira mostra melhor o que a
  assistente fez. Um ajuste por clínica, e não um código de clínica no workflow, deixa a regra igual para todas.
- **Descartado:** o código da CLI-914 no workflow (regra só para uma clínica); o ajuste no painel da clínica (o pedido é
  da equipe; fica para depois, se uma clínica pedir); semanal com dia fixo da semana (a contagem desde o último resumo
  não depende do dia do go-live nem de um dia perdido por outra ação).
- **Situação:** vigente. Completa a DEC-166.
- **Código antigo:** —
- **Origem:** decisão do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [clientes](mapa/clientes.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md),
  [central](mapa/central.md), [painel-novo](mapa/painel-novo.md)

### DEC-331
**Conectou, responde: o WhatsApp conectado é a assistente funcionando**
- **Data:** 10/12/2026.
- **Contexto:** a decisão do Jean de 10/12/2026, às 18h35, trazida pelo orquestrador (uma clínica foi perdida por
  isso). A assistente só responde com o `ativo` SIM (o "Ler cadastro" do workflow 10). Até aqui, a desconexão do
  WhatsApp não mudava o `ativo`, e toda parada (a do painel, a da Central, a de antes) só voltava com um toque:
  "Retomar a assistente" no painel ou "Retomar o atendimento" na Central. A clínica que reconectava achando que isso
  religava ficava calada (o caso da DEC-317).
- **Decisão:**
  - **o fluxo (sem visual):** quem age é a clínica, no WhatsApp. Antes: conectar → (go-live do 23, até 5 minutos) →
    responde; desconectar → nada muda no `ativo`; pausada → reconectar não basta, mais 1 toque ("Retomar a
    assistente") ou o pedido à RXSync. Depois: conectar → responde (o go-live do 23, sem toque); desconectar (a queda
    confirmada da DEC-257: 10 minutos fora, ou o aparelho desfeito) → para; reconectar → volta na checagem seguinte da
    vigia (até 5 minutos), **0 toques**;
  - **a pausa de propósito continua:** a pausa a pedido e a do Jean pela Central, a do painel, a suspensão (equipe ou
    cobrança), o congelamento, o fim do teste, o teste vencido e o contrato encerrado nunca são desfeitos pela
    reconexão. Só a parada que a própria desconexão fez (a marca `pausa_conexao_em`) volta sozinha;
  - **a mensagem da reconexão não se perde:** a mensagem nova que chega depois de reconectar e antes de a vigia religar
    (até 5 minutos) espera, como a do go-live (DEC-319), e é respondida quando a assistente volta. A mensagem de quando
    o WhatsApp estava fora, que o WhatsApp entrega na reconexão, continua sem resposta (mais velha que 10 minutos pelo
    carimbo do WhatsApp, DEC-272);
  - **uma falha do nosso lado nunca cala as clínicas:** sem um estado real do WhatsApp (`close` ou `connecting`), ou com
    metade ou mais das clínicas fora juntas (DEC-223), ninguém para;
  - **no Merge, ninguém liga sozinho:** as clínicas no ar (Ativo ou Em teste, go-live feito) com a assistente parada
    ganham a marca de pausa da RXSync (`pausa_central_em`) e só voltam quando o Jean liga cada uma pela Central
    (Clientes › a clínica › Ações › "Retomar o atendimento"). A lista sai da consulta só de leitura da descrição do PR.
- **O código (saiu):** o `sql/177` (as colunas `cadastro.pausa_conexao_em` e `cadastro.pausa_central_em`; a
  `rx_assistente_pode_voltar`, a `rx_assistente_conexao` e a `rx_assistente_conexao_lote`; a `rx_cadastro_pausa_limpar`,
  cópia da do `sql/165`, que limpa também as duas marcas novas; a `rx_espera_guardar`, cópia da do `sql/166`, com a
  clínica parada pela desconexão; a marca do Merge); o workflow 23 (a vigia lê também quem
  parou pela desconexão; o "Mudou a conexão?" guarda o estado do WhatsApp; o "Gravar estado da conexão" chama a
  `rx_assistente_conexao_lote`); a `rx_painel_pausa`, cópia da do `sql/165`, com o `pausa_motivo` "desconectado" (nunca
  "rxsync") e sem retomar pela clínica; o teste `23_conectou_responde_sql177_teste.sql`. No site (`rxsync`), o painel diz
  só "Conectado, a assistente está respondendo" ou "Desconectado, a assistente parou" (a parada de propósito, o texto que
  já existia); saíram a pergunta ao reconectar e os textos de "continua pausada"; o "Retomar a assistente" fica só para
  desfazer a pausa que o próprio painel fez (o "Pausar a assistente" continua, questão para o Jean); a pausa a pedido volta
  pela RXSync.
- **Por quê:** o passo extra entre conectar e funcionar custou uma clínica. A regra no banco, numa função só, vale igual
  para todas as clínicas, sem nome de plano nem código de clínica no workflow.
- **Descartado:** religar todas as paradas na reconexão (ligaria quem foi pausado de propósito); religar no Merge as
  conectadas e paradas (o Jean decide uma por uma).
- **Situação:** vigente. Muda em parte pela [DEC-334](#dec-334) (o painel não pausa nem retoma). Muda em parte a DEC-317 (a reconexão religa a parada da desconexão).
- **Código antigo:** —
- **Origem:** decisão do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [clientes](mapa/clientes.md), [atendimento](mapa/atendimento.md), [painel-novo](mapa/painel-novo.md),
  [funcionalidades](mapa/funcionalidades.md), [banco](mapa/banco.md)

### DEC-332
**Todas as clínicas no Claude com a chave `ia_claude_todas`, sem esperar os Termos v14; a OpenAI fica só de reserva**
- **Data:** 10/12/2026.
- **Contexto:** a decisão do Jean de 10/12/2026, 15h45, trazida pelo orquestrador, ciente do risco: "todas as clínicas
  no Claude agora". Pela DEC-321, mesmo com a `ia_claude_todas` ligada, cada clínica só passava ao Claude quando os
  Termos v14 (os primeiros com a Anthropic no Anexo II) valessem para ela: o aceite (no painel ou pelo WhatsApp,
  DEC-322) ou o fim dos 30 dias do aviso (`rx_ia_claude_termos_ok`). O Jean já ligou a `ia_claude_todas`.
- **Decisão:**
  - **quem responde:** no 10 (a assistente das clínicas) e no 13 (o assistente de gestão), a `ia_claude_todas` basta:
    com ela ligada, **todas as clínicas** respondem pelo Claude, também as que ainda não aceitaram a v14. A
    `rx_ia_claude_termos_ok` sai do caminho da `rx_ia_escolher` (fica no banco, sem uso na escolha). A
    `ia_claude_interna`, a Central (06), os modelos e os esforços ficam como na DEC-321;
  - **a OpenAI fica só de reserva**, como na DEC-321: o crédito do Claude acabado liga a reserva e tudo vai à OpenAI
    (marcado "reserva"), até o 09 ver o Claude de volta; outro erro do Claude manda só aquela mensagem à OpenAI. Com a
    `ia_claude_todas` desligada, tudo volta a ser como antes (a clínica comum na OpenAI);
  - **os documentos não mudam:** a Política em vigor (v36, no `rxsync`) já cita a Anthropic, PBC na seção 6 ("Com
    quem compartilhamos"), na geração das respostas da assistente dos pacientes, do assistente de gestão e da
    assistente da Central, com a OpenAI como reserva, e na transferência internacional; desde a v34. Sem versão nova,
    sem aviso extra: nenhum e-mail novo às clínicas. Os Termos v14, o aviso de 30 dias (workflow 25) e o aceite pelo
    WhatsApp seguem como estão.
- **O risco (escrito a pedido do Jean):** a clínica que ainda não aceitou os Termos v14, nem chegou ao fim dos 30 dias
  do aviso, passa a ter as conversas dos pacientes dela tratadas pela Anthropic (nos Estados Unidos) **antes** de a
  versão dos Termos que cita a Anthropic valer para ela. Para essas clínicas, a RXSync é operadora (a clínica é a
  controladora), e a LGPD (art. 39) pede que a operadora trate os dados segundo as instruções da controladora; os
  Termos que ela aceitou (até a v13) listam os suboperadores no Anexo II sem a Anthropic, e o item 9 do Anexo II
  promete comunicar a inclusão de um suboperador com 30 dias. Na prática: é um descumprimento contratual desse prazo,
  que a clínica pode alegar (pedir rescisão, reclamar ou cobrar perdas, se mostrar dano), e um ponto fraco se a ANPD
  perguntar pela transferência internacional (art. 33) feita antes de a controladora ser avisada. A própria Política em vigor
  também fica em desacordo com a prática nova: a seção 6 diz que a lista oficial de suboperadores é a do Anexo II dos
  Termos e que as alterações são comunicadas com 30 dias, e o histórico da v34 diz que, para as clínicas, a mudança
  vale com os Termos v14; essa promessa pública dos 30 dias também deixa de ser cumprida para quem ainda não aceitou. **O que mitiga:** a
  Política pública já cita a Anthropic desde a v34 (os pacientes e as clínicas podem ler); o aviso de 30 dias da v14 começa a
  sair às clínicas em 11/12/2026 (o e-mail do 25) e o aceite pode ser antecipado (a faixa "Termos atualizados" e o WhatsApp, DEC-322);
  a Anthropic faz a mesma função que a OpenAI já fazia (as respostas da IA, no exterior, já previstas no Anexo II), sem
  dado novo, e não treina com os dados da API, como a Política promete na seção 4.3: os Termos Comerciais da Anthropic
  dizem "Anthropic may not train models on Customer Content from Services"
  (anthropic.com/legal/commercial-terms; conferido pelo Jean em 10/12/2026); as execuções do 08 não guardam a conversa e a
  `ia_uso` só guarda números; a decisão volta atrás num toque (desligar a `ia_claude_todas`) ou pelo revert do
  `sql/178`. O risco termina, clínica a clínica, no aceite da v14 ou no fim dos 30 dias do aviso dela.
- **O código (saiu):** o `sql/178` (a `rx_ia_escolher`, cópia da do `sql/168`, sem a `rx_ia_claude_termos_ok` no 10 e
  no 13; a descrição da chave `ia_claude_todas`); o teste `08_ia_claude_todas_sql178_teste.sql` (a clínica sem o aceite
  da v14 no Claude com a chave ligada, na OpenAI sem ela, e a reserva OpenAI); os testes do `sql/168` e do `sql/169`
  acertados para a regra nova.
- **Por quê:** o Jean quer todas as clínicas no Claude já, com a OpenAI só de reserva; esperar os 30 dias deixaria a
  maior parte das clínicas na OpenAI até janeiro.
- **Descartado:** esperar o aceite ou os 30 dias (a DEC-321, que o Jean trocou ciente do risco); uma versão nova da
  Política com aviso (a Política em vigor já cita a Anthropic, e o Jean pediu sem aviso extra); apagar a
  `rx_ia_claude_termos_ok` (fica para voltar atrás rápido, se precisar).
- **Situação:** vigente. Muda a DEC-321 só na espera pelos Termos v14 por clínica.
- **Código antigo:** —
- **Origem:** decisão do Jean de 10/12/2026, 15h45, trazida pelo orquestrador.
- **Mapa:** [sistema](mapa/sistema.md), [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)
### DEC-333
**A clínica de teste nova, do zero (RX-TESTE)**
- **Data:** 10/12/2026.
- **Contexto:** a decisão do Jean de 10/12/2026 (15h55), trazida pelo orquestrador: a `RX-TESTE-INTERNA` (`sql/005`)
  tem no cadastro o e-mail antigo do `sql/005`, que ninguém reconhece, e nenhum dono no painel.
- **Decisão:**
  - **o fluxo (sem visual, não muda tela):** o Jean entra no painel da clínica nova como qualquer dono (o e-mail, o
    código de 6 dígitos e a senha no primeiro acesso, DEC-097); nada sai para fora por causa dela;
  - **a clínica nova:** `RX-TESTE`, `interna = 'SIM'`, Gestão, "Em implantação", contratada, sem WhatsApp, o e-mail do
    cadastro e o dono do painel `jean@rxsync.com.br`, zerada (nenhuma linha fora do `cadastro` e do dono). Nasce por
    SQL, sem passar pelo formulário do site (workflow 20) nem pelo onboarding (21 e 22): nenhum e-mail de cadastro ou
    de boas-vindas;
  - **o que a protege de cada disparo** é a marca de interna, que já existe: leads (`sql/124`), avisos à Maria
    (`sql/135`), retomada por e-mail (`sql/153`, workflow 47), aviso de 30 dias dos Termos (`sql/142`), cobrança
    (workflow 30), teste grátis e resumo (workflow 25), gestão de assinantes (31), medição do cadastro (`sql/155`) e o
    "Reenviar o onboarding" (`sql/152`). Nenhum workflow nem função precisou mudar;
  - **o inventário** do que é de teste no banco de produção (só a lista, com a consulta só de leitura) está em
    [`auditorias/2026-12-10-dados-de-teste.md`](auditorias/2026-12-10-dados-de-teste.md). **Nada foi apagado**: o PR
    que apaga vem depois, com o ok do Jean e o snapshot do dia (DEC-222);
  - **o que não muda:** a `RX-TESTE-INTERNA` (nem o e-mail) e a clínica de teste da cobrança
    (`cobranca_teste_cliente`).
- **O código (saiu):** o `sql/179` (a clínica e o dono; pode rodar de novo; se o e-mail já for de uma pessoa do painel de
  outra clínica, não grava nada e só avisa, sem erro, para não travar a publicação); o teste `60_clinica_teste_nova_sql179_teste.sql` e os cenários
  `25_clinica_teste_nova_sql179` e `30_clinica_teste_nova_sql179`.
- **Pendências:** (1) o workflow 02 só aceita `CLI-*` ou `RX-TESTE-INTERNA` como clínica de uma notificação do painel:
  a `RX-TESTE` não recebe a notificação do painel até o 02 aceitar o código novo (mexer no 02 pede uma cópia nova do
  n8n; fica para o PR seguinte).
- **Decisões para o Jean:** (1) a `RX-TESTE` passa a ser a clínica de teste da cobrança (pela ficha da Central)?
  (2) o roteiro de testes (`docs/testes/roteiro-final.md`) passa a usar a `RX-TESTE`?
- **Por quê:** uma clínica de teste com dono conhecido e sem dado antigo; a marca de interna que já existe evita código
  novo em cada workflow.
- **Descartado:** trocar o e-mail da `RX-TESTE-INTERNA` (o Jean pediu uma clínica do zero); apagar a antiga neste PR.
- **Situação:** vigente. As decisões para o Jean e a pendência do 02 foram respondidas na [DEC-337](#dec-337); a
  `RX-TESTE-INTERNA` saiu pela [DEC-343](#dec-343) (`sql/186`).
- **Código antigo:** —
- **Origem:** decisão do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [banco](mapa/banco.md)
### DEC-334
**Sem botão no painel: sai o "Pausar a assistente" e o "Retomar a assistente"; conectou, responde; desconectou, para; reconectou, volta sozinha**
- **Data:** 10/12/2026.
- **Contexto:** a resposta do Jean (10/12/2026) à questão da DEC-331, trazida pelo orquestrador: o "Pausar a assistente"
  do painel sai, e com ele o "Retomar a assistente". A consulta das clínicas conectadas com a assistente parada, rodada
  pelo Jean antes do Merge da DEC-331, voltou vazia: nenhuma clínica ficou parada pela marca do Merge.
- **Decisão:**
  - **o fluxo (sem visual):** a clínica não tem nenhum toque para ligar ou desligar a assistente. O estado segue a
    conexão: conectado, "Conectado, a assistente está respondendo"; desconectado, "Desconectado, a assistente parou"
    (volta sozinha ao reconectar, DEC-331). Zero toques entre conectar e funcionar;
  - **a pausa de propósito é só da Central:** "Pausar a pedido da clínica", suspensão, cobrança, fim do teste e o
    encerramento continuam, e só a Central desfaz ("Retomar o atendimento" ou "Reativar"). No painel, a clínica pausada
    pela Central vê o texto da situação, que manda falar com a RXSync, sem botão. A clínica que pediu a pausa pede a
    volta à RXSync (pelo e-mail ou pela conversa), como pediu a pausa;
  - **o aviso da Central** depois do "Pausar a pedido da clínica" diz que só a Central retoma, nunca "A clínica pode
    retomar pelo painel";
  - **a clínica "Em teste" pausada pela Central** aparece parada no painel, nunca "atendendo" (a correção é no painel,
    que não exige mais o status Ativo para mostrar a pausa; o servidor já dizia parada e chama essa pausa de "rxsync",
    porque a `rx_painel_pode_retomar` continua só para o status Ativo);
  - **uma aba antiga do painel** que ainda mande pausar ou retomar recebe a recusa, sem gravar nada nem avisar;
  - **a pausa antiga do painel** (a `pausa_painel_em` de antes desta decisão) continua parada até a Central retomar; a
    consulta do Jean mostrou que nenhuma clínica conectada está nesse caso.
- **O código (saiu):** o `sql/180` (a `rx_painel_pausa`, cópia da do `sql/177`, com o estado sempre sem pausar nem
  retomar e as duas ações recusadas; a `rx_central_cliente`, cópia da do `sql/177`, com o aviso novo); o painel sem os
  dois botões e sem o diálogo (no `rxsync`, no PR em par); a lista dos caminhos gravada de novo e copiada para cá, com as
  listas das assistentes (`ia_listas.mjs --gravar`); o teste `23_sem_botao_sql180_teste.sql`; o teste do `sql/177` e os
  cenários do 29 acertados para a regra nova.
- **Por quê:** o Jean perdeu uma cliente por um passo a mais entre conectar e funcionar; um botão de pausar no painel é
  um jeito de a assistente ficar parada sem ninguém perceber.
- **Descartado:** manter o "Pausar a assistente" só para o dono (o Jean pediu nenhum botão).
- **Situação:** vigente. Muda em parte a [DEC-317](#dec-317) (a pausa e a retomada pelo painel saem) e a
  [DEC-331](#dec-331) (o painel não pausa mais a clínica desconectada).
- **Código antigo:** —
- **Origem:** resposta do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [atendimento](mapa/atendimento.md), [painel novo](mapa/painel-novo.md), [funcionalidades](mapa/funcionalidades.md)
### DEC-335
**A assistente começa sem a aprovação do responsável técnico: conectou, vai ao ar**
- **Data:** 10/12/2026.
- **Contexto:** a resposta do Jean (10/12/2026) à questão da DEC-331: a aprovação do conteúdo pelo responsável técnico
  deixa de ser condição para começar. Pela [DEC-301](#dec-301), o workflow 23 só fazia o go-live da conta nova com a
  aprovação dada em "Sobre a clínica" (a cláusula 9.2 dos Termos: "Não há Go-live sem esse registro"), e o "Sobre a
  clínica" não passava sem a declaração.
- **Decisão:**
  - **o fluxo (sem visual):** criar a conta, "Sobre a clínica" (o nome, o que atende, o endereço e os horários),
    "Conectar o WhatsApp" e a assistente no ar. O responsável técnico, o registro no conselho e a declaração ficam no
    "Sobre a clínica" como **opcionais**: dados, ficam registrados como antes (o nome, o registro, a data, a hora e a
    versão do conteúdo); sem eles, o cadastro segue;
  - **o go-live** (o ciclo de 5 minutos e o caminho do link do 23) não confere mais a aprovação: conectou, vai ao ar;
  - **a conta nova "Em implantação" sem a aprovação** vai a "Conectar o WhatsApp", não volta mais a "Sobre a clínica".
- **Os Termos (pedem versão nova, ainda não publicada):** a versão em vigor (2026-12-v15) diz na 9.1 que o conteúdo
  "será submetido ao Responsável Técnico (...) antes do Go-live", na 9.2 "Não há Go-live sem esse registro" e na 5.4
  (Piloto Supervisionado) que o Go-live ocorre "assim que o Canal de Mensageria é conectado e o conteúdo é aprovado na
  forma da Cláusula 9". O ajuste é uma versão nova (a v16), com o aviso às clínicas; **não foi publicada** neste PR. O que
  muda e o aviso estão na descrição do PR (rxsync-sistema, "Os Termos v16 propostos"). Até ela valer, a prática (o
  go-live sem o registro) fica em desacordo com a 9.2 para quem não deu a aprovação: o risco é a clínica alegar que o
  conteúdo não foi aprovado e discutir a 9.3 (a aprovação transfere ao Cliente a responsabilidade pelo teor das
  informações). O que mitiga: o conteúdo é o que a própria clínica escreveu no "Sobre a clínica"; a declaração continua
  disponível e é registrada quando dada. Contraria também a 5.5 ("registrada a aprovação de conteúdo na forma da
  Cláusula 9 (...) a Plataforma passa a operar"). O risco maior é da RXSync: sem o registro, a 9.3 não transfere ao
  Cliente a responsabilidade pelo teor das informações, que pode ficar com a RXSync. O desacordo dura, clínica a clínica,
  até a v16 valer para ela (o aviso de 30 dias ou o aceite). A v16 saiu na [DEC-339](#dec-339) (a versão, a cópia para o
  endereço fixo e o aviso de 30 dias), que fecha esse risco clínica a clínica, quando a v16 passa a valer para ela.
- **O código (saiu):** o `sql/180` (a `rx_painel_primeiro`, cópia da do `sql/151` sem o caso da aprovação; a
  `rx_conta_minimo`, cópia da do `sql/151`, com a declaração opcional); o workflow 23 sem a trava (o `_aprovado` sempre
  verdadeiro no "Ler cadastros (link)" e sem o filtro no "Ler cadastros (ciclo)"); o painel com a declaração opcional (no
  `rxsync`); os cenários `23_golive_sem_aprovacao_rt` e `23_golive_link_sem_aprovacao_rt` (no lugar dos que esperavam
  a aprovação) e o teste `23_sem_botao_sql180_teste.sql`.
- **Por quê:** a mesma regra da DEC-334: nenhum passo a mais entre conectar e funcionar.
- **Descartado:** publicar a v16 neste PR (o orquestrador pediu só o texto e o aviso); tirar o campo do responsável
  técnico (fica opcional, para quem quer registrar a aprovação).
- **Situação:** vigente. Substitui em parte a [DEC-301](#dec-301) (a aprovação como condição do go-live).
- **Código antigo:** —
- **Origem:** resposta do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [sistema](mapa/sistema.md), [funcionalidades](mapa/funcionalidades.md)
### DEC-336
**As mensagens que chegam com o WhatsApp desconectado não são respondidas na reconexão**
- **Data:** 10/12/2026.
- **Contexto:** a resposta do Jean (10/12/2026) à questão da DEC-331 (a conferência da CLI-904, que desconectou em
  10/12, 14h20): pelo código, a mensagem com mais de 10 minutos que a Evolution entrega na reconexão não é respondida
  ([DEC-272](#dec-272), o "Mensagem é nova?" do 10).
- **Decisão:** fica como hoje. Na reconexão, a assistente responde só a mensagem nova (até 10 minutos); a que chegou com
  o WhatsApp desconectado fica para a equipe, na conversa. Nenhum código muda.
- **Por quê:** responder horas depois a mensagens antigas foi o que causou a DEC-272 (respostas a robôs de banco e
  repetidas).
- **Descartado:** responder na reconexão as mensagens do tempo desconectado.
- **Situação:** vigente. Confirma a DEC-272.
- **Código antigo:** —
- **Origem:** resposta do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [atendimento](mapa/atendimento.md)
### DEC-337
**A RX-TESTE é a clínica de teste da cobrança e do roteiro de testes**
- **Data:** 10/12/2026.
- **Contexto:** as respostas do Jean (10/12/2026) às decisões da [DEC-333](#dec-333).
- **Decisão:**
  - **a cobrança de teste:** a `RX-TESTE` é a clínica de teste da cobrança (`cobranca_teste_cliente`, no `sql/180`): as
    edições de plano e cobrança da ficha da Central valem para ela no sandbox; na produção, ela nunca é cobrada (o 30);
  - **o roteiro de testes** (`docs/testes/roteiro-final.md`) usa a `RX-TESTE` no lugar da `RX-TESTE-INTERNA`;
  - **o workflow 02** aceita a `RX-TESTE` como clínica de uma notificação do painel (o "Precisa de você" e o código no
    aviso), como a `RX-TESTE-INTERNA`;
  - **o workflow 24** (a aba Assinatura do painel) já aceita a `RX-TESTE`: o "E-mail da assinatura" vai ao e-mail do
    cadastro dela, que é o do Jean; é o que o teste da cobrança precisa. Nenhuma mudança.
- **O código (saiu):** o `sql/180` (o passo 5); o 02 (as duas conferências do código da clínica); o roteiro.
- **Por quê:** uma clínica de teste com dono conhecido para todos os testes.
- **Situação:** vigente. Responde às decisões para o Jean da DEC-333.
- **Código antigo:** —
- **Origem:** resposta do Jean de 10/12/2026, trazida pelo orquestrador.
- **Mapa:** [banco](mapa/banco.md)
### DEC-343
**APAGA DADO: a clínica de teste antiga, `RX-TESTE-INTERNA`, sai do banco de produção (`sql/186`)**
- **Data:** 11/12/2026.
- **Contexto:** o ok do Jean de 11/12/2026 (13h55), trazido pelo orquestrador, para apagar os dados de teste do banco de
  produção, com o snapshot da Hostinger do dia já feito (DEC-222, ADR 0008). O plano é a seção 3 da
  [auditoria de 10/12/2026](auditorias/2026-12-10-dados-de-teste.md) (DEC-333), que esperava a `RX-TESTE` assumir o
  papel da antiga: a DEC-337 fez dela a clínica de teste da cobrança e do roteiro.
- **Decisão:**
  - **o que sai (itens 1 a 3 do plano):** a `RX-TESTE-INTERNA`, pelo mesmo caminho do "Excluir" da Central para uma
    clínica de teste (`rx_clinica_apagar_ja`, DEC-205): no `sql/186`, as linhas dela nas tabelas da exclusão de conta e
    o cadastro "Excluir agora"; na rodada das 8h10 do 31, a instância da Evolution e as caixas do Chatwoot, se
    existirem, e depois a linha do `cadastro` (`rx_clinica_teste_remover`). Nada para o Jean fazer à mão;
  - **o critério:** só o código `RX-TESTE-INTERNA`, escrito no SQL, e só se ela for interna; se não existir, já estiver
    excluída, não for interna, ainda for a clínica de teste da cobrança ou a `RX-TESTE` não existir, nada sai (só um
    aviso no registro da publicação);
  - **o que não sai agora:** a `RX-TESTE`; os registros de aceite (a exclusão de conta também os guarda); as linhas de
    e-mail de domínio de teste fora das clínicas (item 4 do plano: o Jean decide pela consulta do dia, que vai no PR);
    o código fixo `RX-TESTE-INTERNA` nos workflows 02 e 12 e no `docs/api.md` (item 5: outro PR, com a cópia nova do
    n8n; sem a clínica, o código não acha nada).
- **O código (saiu):** o `sql/186` e o teste `61_apagar_clinica_teste_antiga_sql186_teste.sql` (as travas, só a antiga
  sai, as outras clínicas iguais linha por linha, rodar de novo não faz nada).
- **Por quê:** a antiga tinha o e-mail do `sql/005` que ninguém reconhece e nenhum dono; a `RX-TESTE` já faz o papel
  dela. O caminho da Central já é o testado para apagar clínica de teste.
- **Descartado:** um DELETE novo tabela por tabela (o "Excluir" da Central já faz, com o 31 fora do banco); apagar as
  linhas de e-mail de teste sem a consulta do dia.
- **Situação:** vigente. Cumpre os itens 1 a 3 da seção 3 da auditoria de 10/12/2026; os itens 4 e 5 ficam para o
  Jean decidir e para outro PR.
- **Código antigo:** —
- **Origem:** ok do Jean de 11/12/2026, 13h55, trazido pelo orquestrador.
- **Mapa:** [banco](mapa/banco.md)
### DEC-341
**A Central sabe o que a Maria fez com cada lead: o `lead.atualizado` (workflow 48)**
- **Data:** 11/12/2026.
- **Contexto:** a decisão do Jean de 11/12/2026, trazida pelo orquestrador: a Central precisa saber o que a Maria fez
  com cada lead. É a Q-LD-2 da [DEC-264](#dec-264) (a Maria devolve o `lead.atualizado`, com o estado), que esperava o
  lado da Maria; a RXSync só recebia o `pessoa.saiu` (DEC-278).
- **Decisão:**
  - **a entrada:** o workflow 48 (`POST /webhook/maria/lead`), com a mesma chave da Maria do 46 (`x-ml-chave`, só o
    SHA-256 no banco), recebe o `lead.atualizado` com um `dados.estado` entre `conversa_abriu`, `respondeu`,
    `pediu_link`, `virou_teste` e `sem_interesse`. A regra fica na `rx_maria_lead_atualizado` (`sql/182`): os campos
    exatos, o repetido pelo `evento_id` (200 igual, 409 diferente), o lead que a RXSync não conhece (404), o limite
    (120 por minuto) e nada da conversa (só o estado, a hora e o código do lead, 90 dias);
  - **o "saiu"** não é um `lead.atualizado`: continua sendo o `pessoa.saiu` do 46, que além de aparecer no lead para de
    mandar à Maria; a Central lê os dois;
  - **o estado do lead:** a Maria escreveu, a pessoa respondeu, pediu o link ou criou a conta de teste, o lead sai de
    "Sem resposta" e vai a "Em conversa" (a Q-LD-3 da DEC-264); **decisão nova desta DEC**, que o Jean confirma no PR:
    "sem interesse" encerra como "Não quis" (a Q-LD-3 só falava da primeira mensagem). Evento mais velho que um já
    recebido do mesmo lead entra na linha do tempo, mas não muda o estado. É uma marca da
    Maria (`por = 'maria'`) com as regras das marcas do Jean (vale até a pessoa fazer algo novo pelo site); o que o Jean
    encerrou e o cliente não mudam;
  - **a Central:** no item da lista e no alto do lead, o que a Maria fez por último ("Pediu o link à Maria"); na linha
    do tempo, cada estado com a hora, sem repetir a marca da Maria como "Você marcou";
  - **só o lead que a RXSync mandou à Maria** (a `maria_saida`): outro código é "lead desconhecido" (404);
  - **90 dias:** os eventos saem todo dia pela `rx_limpeza_prazos` (o 03);
  - **nasceu desligado:** a chave `maria_lead_atualizado` da `central_config` vazia (só por SQL num PR) respondia 503;
    ligou com o `sql/185` (11/12/2026, ok do Jean das 13h55), depois de a Maria ter o envio pronto
    (marialuisa-sistema#223, DEC-396 de lá), pela ordem de ligar do #447;
  - **o lado da Maria** (o envio) é um PR no `marialuisa-sistema`, com o contrato escrito no PR desta decisão.
- **O código (saiu):** o `sql/182`, o `sql/185` (liga), o workflow 48, os cenários `48_*` e o teste `48_maria_lead_sql182_teste.sql`; no
  `rxsync`, a seção Leads da Central (o estado da Maria no item, no lead e na linha do tempo). A Política v37
  (`privacidade.html`, seções 3, 5 e 8; a `rx_politica_vigente` no `sql/183`) diz o que chega e os 90 dias, antes do SQL que liga.
- **Por quê:** o Jean vê num lugar só o que a Maria já fez, e o lead que ela atende sai de "Sem resposta" sozinho.
- **Descartado:** um evento por estado com tipos diferentes (um tipo só, como a DEC-264 decidiu); o "saiu" também
  como `lead.atualizado` (duas portas para a mesma coisa); guardar o texto da conversa.
- **Situação:** vigente; a entrada ligada pelo `sql/185` (o `SIM` na `maria_lead_atualizado`); os eventos chegam quando o
  Jean liga o envio pela Maria ("liga rxsync.lead"). Responde à Q-LD-2 da DEC-264.
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, trazida pelo orquestrador.
- **Mapa:** [site](mapa/site.md), [banco](mapa/banco.md), [central](mapa/central.md)
### DEC-338
**O que ficou da DEC-334 e da DEC-335: o 29 sem o pausar e o retomar; o e-mail do 21 sem a aprovação**
- **Data:** 10/12/2026.
- **Contexto:** as pendências do #443, trazidas pelo orquestrador: o servidor já recusava o pausar e o retomar do painel
  (`sql/180`), mas as duas ações continuavam na lista fechada do workflow 29; o e-mail "Entrar no painel" do 21 ainda
  listava "a aprovação do responsável técnico" entre os itens do "Sobre a clínica", que ficou opcional.
- **Decisão:**
  - **o 29** tira `assistente_pausar` e `assistente_retomar` da lista fechada do "Porteiro": uma aba antiga do painel
    que ainda mande uma delas recebe "Ação inválida.", sem chegar ao banco. O `assistente_estado` fica;
  - **o e-mail do 21** diz os 2 passos como "Sobre a clínica" (o nome, o que vocês atendem, o endereço e os horários) e
    "Conectar o WhatsApp", sem a aprovação;
  - **a cópia do n8n:** a "Cópia diária" pedida antes desta mudança parou por uma publicação antiga que falhou (a do
    #425, no `sql/168`; todas as publicações depois dela passaram). O 29 e o 21 foram conferidos no n8n pela data da
    última mudança: a do 29 é a publicação do #401 e a do 21, a do #404, os mesmos Merges dos arquivos daqui.
- **O código (saiu):** o 29 e o 21; os cenários `29_pausar_recusado_na_porta` e `29_retomar_recusado_na_porta` no lugar
  dos 12 cenários do pausar e do retomar do painel, que não chegam mais ao banco.
- **Situação:** vigente. Completa a DEC-334 e a DEC-335.
- **Código antigo:** —
- **Origem:** pedido do orquestrador de 10/12/2026.
- **Mapa:** [clientes](mapa/clientes.md), [painel novo](mapa/painel-novo.md)

### DEC-339
**Os Termos 2026-12-v16: a aprovação do responsável técnico deixa de ser condição para o go-live**
- **Data:** 11/12/2026.
- **Contexto:** a [DEC-335](#dec-335) tirou a trava do go-live, e os Termos v15 ainda diziam "Não há Go-live sem esse
  registro" (9.2). O orquestrador pediu a v16 pelo caminho de sempre, com o aviso às clínicas.
- **Decisão:**
  - **a v16** (`termos/2026-12-v16.html` no `rxsync`, publicada em 11/12/2026): 5.4, o Go-live ocorre com a conexão do
    Canal de Mensageria; 5.5, a Plataforma passa a operar conectado o Canal (e concluído o Piloto, quando pedido); 9.1, o
    conteúdo poderá ser submetido ao Responsável Técnico antes ou depois do Go-live; 9.2, o registro é facultativo e
    pode ser feito a qualquer tempo, e o Go-live ocorre com ou sem ele; 9.3, a aprovação, quando registrada, transfere ao
    Cliente a responsabilidade pelo teor, e sem o registro o teor do que a assistente diz a partir do conteúdo
    fornecido pelo Cliente (no Painel, no formulário, nos insumos do Anexo IV ou à RXSync na implantação e no suporte)
    continua do Cliente, pelas Cláusulas 7.1 e 17.1; 9.4, o mesmo procedimento, também facultativo. A Política não muda (só os links passam
    à v16);
  - **o aviso às clínicas** pelo mesmo caminho da v14: a linha da v16 no `termos_versoes` (`sql/181`) leva o texto do
    e-mail de 30 dias que o workflow 25 manda sozinho (a partir do dia seguinte à entrada da linha) e a faixa "Termos
    atualizados" do painel; vale em 30 dias, ou antes, com o aceite no painel;
  - **a ordem do Merge:** este PR primeiro, o do `rxsync` logo depois, no mesmo dia (o painel e o contratar mandam a
    v16 no aceite). Se o Merge for em outro dia, a data muda junto no documento e no `sql/181`;
  - **não entra sem o ok do Jean**, que lê o texto das cláusulas no PR do `rxsync`;
  - **os testes sem versão fixa:** os cenários e os testes que esperavam a v15 como a mais nova leem a versão mais nova
    do banco (`rx_termos_vigente()`; nos cenários, o marcador `@TERMOS@` do `scripts/rodar_cenarios.mjs`), para a CI
    não quebrar no dia em que uma versão nova passa a valer (a do #445 quebrou à 0h de 11/12).
- **O código (saiu):** o `sql/181`; o marcador `@TERMOS@` e os cenários 20, 29 e 32 que o usam; os testes 47, 49 e 59; o teste `scripts/cenarios/32_termos_v16_sql181_teste.sql`; no `rxsync`, o documento,
  o endereço fixo, os links e a `VERSAO_TERMOS` do painel e do contratar.
- **Por quê:** os Termos dizem o que o produto faz: a assistente começa com a conexão, e a aprovação continua
  disponível, com o mesmo efeito quando registrada.
- **Situação:** vigente. Fecha o risco dos Termos da DEC-335 para cada clínica quando a v16 passa a valer para ela (30 dias depois do aviso do 25, ou antes, no aceite); até lá, para quem já é cliente, vale a 9.2 da versão aceita.
- **Código antigo:** —
- **Origem:** pedido do orquestrador de 10/12/2026 (item 1).
- **Mapa:** [banco](mapa/banco.md), [funcionalidades](mapa/funcionalidades.md)
### DEC-340
**A cópia diária do n8n não trava mais por uma falha antiga já coberta**
- **Data:** 11/12/2026.
- **Contexto:** a "Cópia diária do n8n" parou em 11/12 (a agendada e a pedida pelo `backup-agora`) por causa da
  publicação do #425, que falhou em 10/12 no `sql/168` (o 00 da época mandava o erro como "[object Object]"; o #431 já
  corrigiu a mensagem). A publicação seguinte aplicou o `sql/168` e todas as seguintes ficaram verdes, mas a
  conferência antes da cópia (`scripts/conferir_publicacao.mjs`) olhava só "alguma falhou desde a última cópia" e pedia o
  "Copiar mesmo assim" à mão.
- **Decisão:** uma publicação que falhou deixa de travar a cópia quando existe uma publicação verde **mais nova** que
  **leu o estado** da publicação (o último commit publicado por inteiro e os SQL aplicados, DEC-141): essa verde comparou
  com o último commit publicado e mandou os SQL que faltavam, então cobriu tudo o que a falha deixou para trás. A
  conferência lê os avisos dos jobs da verde: se ela rodou sem o estado ("estado da publicação" nos avisos), não cobre
  nada e a falha continua travando. Publicação ainda rodando sempre trava. O "Copiar mesmo assim" fica para o caso raro.
- **Descartado:** apagar ou repetir a execução antiga (repetir publicaria versões velhas por cima das novas); trocar a
  data da "última cópia" à mão.
- **O código (saiu):** `scripts/conferir_publicacao.mjs` (as funções `candidatas` e `semSuperadas`), a permissão
  `checks: read` no `backup.yml` (para ler os avisos) e a parte 7 do `scripts/testar_publicacao.mjs`.
- **Situação:** vigente. Completa a DEC-141.
- **Código antigo:** —
- **Origem:** pedido do orquestrador de 11/12/2026.
- **Mapa:** —

### DEC-344
**O chat que vem do "Fale com o suporte" é suporte, não venda (`sql/188`)**
- **Data:** 11/12/2026.
- **Contexto:** desde a DEC-288 (o #394 e o rxsync#200), o "Fale com o suporte" da `teste.html`, a página da clínica
  cliente, abre a janela do chat do site com a Maria (o `?suporte=1`). A janela mandava só o caminho da página, sem a
  query: a Maria não tinha como saber que a pessoa veio do suporte e atendia com o roteiro de venda.
- **Decisão (do Jean, 11/12/2026, 14h37):** quem chega por esse botão é uma clínica cliente pedindo suporte, e a Maria
  atende como suporte, não com o roteiro de venda; se ela não souber a resposta pelo conhecimento, avisa o Jean pelo
  caminho que já existe para a pergunta ao Jean. No código:
  - **o site (rxsync, `assets/chat-maria.js`):** com o `?suporte=1` no endereço, o pedido leva `origem: "suporte"`;
  - **o 45:** deixa passar só o valor `suporte` (qualquer outro fica de fora);
  - **o `sql/188`:** a coluna `origem` do `chat_pedidos`, a `rx_chat_pedido_gravar` que grava e a `rx_maria_evento`
    que manda o `chat.iniciado` com a `origem.canal` `suporte` no lugar de `chat`. Nenhum campo novo no contrato com a
    Maria: o canal é o campo que ela já guarda de cada evento;
  - **a Maria (marialuisa-sistema DEC-399, `sql/182`):** o canal `suporte` troca o manual de vendas pelo de clientes,
    na vez do chat e na conversa que segue (o papel 2, a RXSync, como sempre);
  - **o `maria/conhecimento.md`:** "O suporte", em "O jeito": nada do jeito de venda; só as respostas que já existem; o
    que não estiver lá vai ao Jean.
- **Por quê:** o canal é o molde das outras origens (a ficha, o mini teste, o formulário e o chat já chegam com o
  canal); um texto na dúvida seria inventado e a Maria leria como texto de terceiro.
- **Descartado:** um tipo de evento novo (`suporte.iniciado`), que pediria um touch point e uma fila novos do lado da
  Maria; mandar a query inteira na página (o `?t=` do onboarding nunca sai).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, 14h37, trazida pelo orquestrador.
- **Mapa:** `docs/mapa/site.md` (o 45 e o `chat.iniciado`), `docs/mapa/banco.md` (o `chat_pedidos`), `docs/front/chat-maria.md`.

### DEC-345
**O suporte da Maria responde pelos guias já publicados do site**
- **Data:** 11/12/2026.
- **Contexto:** a DEC-344 fez o chat do "Fale com o suporte" atender como suporte, só pelas respostas do
  `maria/conhecimento.md`. Os guias publicados do site já explicam, com os caminhos do painel, o que as clínicas mais perguntam.
- **Decisão (do Jean, 11/12/2026, 15h16):** a Maria, no suporte, passa a ter as respostas dos guias **já publicados** de
  `guias/_fonte/` do `rxsync` (nunca os rascunhos com noindex): o que o guia ensina, os caminhos do painel conferidos na
  `scripts/caminhos_validos.json` e o link do guia. Entraram os 16 guias, como R-026 a R-041, com `site: não` (resposta de
  suporte não vai ao FAQ público) e duas ou três perguntas cada (33 no total) em `maria/perguntas.json`. Só o que o guia diz, nada inventado.
- **Por quê:** o texto já foi escrito, revisado e conferido; a Maria não inventa resposta (DEC-344).
- **Descartado:** mandar essas respostas ao FAQ público.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, 15h16, trazida pelo orquestrador.
- **Mapa:** não muda (só `maria/`).

### DEC-346
**A falha avisa como a da Maria: uma vez, a cada 6 horas se continua, e "Voltou a funcionar"**
- **Data:** 11/12/2026.
- **Contexto:** até aqui, cada vez que um workflow falhava, o 01 mandava um aviso à Central e o 02, um e-mail ("Alerta na
  Central"): a mesma falha repetida cem vezes eram cem e-mails, e nada dizia quando ela tinha parado. A Maria já trata a
  falha do jeito simples (marialuisa-sistema DEC-038, DEC-162 e DEC-402; a Q-151 de lá).
- **Decisão (do Jean, 11/12/2026, 17h29: padronizar do jeito simples), pelo molde da Maria:**
  - **uma falha** é o workflow mais o tipo do erro (sem a mensagem, DEC-056), numa linha de `central_falhas_estado`
    (`sql/189`); a `central_falhas` segue com cada vez (a Saúde do sistema e o Hoje contam por ela, como antes);
  - **a falha nova avisa uma vez:** o 01 grava pela `rx_central_falha_registrar`, que diz se ela é nova; só a nova vai ao
    02 (a Central e o e-mail "Falha num workflow"). A repetida, com ela aberta, só soma as vezes;
  - **a que continua avisa a cada 6 horas, juntando as repetidas:** de hora em hora, o 01 ("A cada hora (falhas
    abertas)" → `rx_central_falhas_vigiar`) manda "A falha continua", com as vezes, quando ela se repetiu depois do último
    aviso, feito há 6 horas ou mais (e-mail "A falha continua");
  - **ela se dá por resolvida sozinha** depois de 6 horas sem repetir, com o aviso e o e-mail "Voltou a funcionar"; se
    voltar depois, abre de novo como falha nova. Os limites têm 5 minutos de folga (5 h 55 min), como os da Maria;
  - **a falha do próprio 02** vai por e-mail direto do 01 (DEC-184) só quando é nova; a que continua e a que voltou do 02
    fecham em silêncio (como a do 30 da Maria, DEC-402 de lá);
  - **a Central (Avisos, no assunto Falhas):** cada falha mostra o estado em palavra, além da cor ("Aberta", "Resolvida sozinha") e
    as vezes; o "lido" passa a ser só "Já vi" (não resolve nada). O 02 liga o aviso à falha pelo número no fim do texto
    ("(falha nº 12)"), porque o gatilho do 02 segue com os 3 campos fechados (DEC-296); a `rx_central_extra` devolve o
    estado no `avisos_ver`;
  - **nada vai ao WhatsApp do Jean;** o e-mail continua sem o texto do aviso.
- **O limite, escrito:** num workflow que roda uma vez por dia, "6 horas sem repetir" pode ser só porque ele não rodou: o
  aviso "Voltou a funcionar" diz isso.
- **Por quê:** um jeito só para os dois sistemas, o que a Maria já usa e foi testado; menos e-mail repetido e o fim da
  falha avisado.
- **Descartado:** fechar a falha pelo "lido" (o "lido" não diz que voltou a funcionar); um campo novo no gatilho do 02
  (mexeria na trava da DEC-296).
- **Situação:** vigente, menos o "resolvida sozinha" por 6 horas sem repetir e o "O limite, escrito": a falha só volta a funcionar com uma rodada com sucesso (substituída em parte por DEC-349, 11/12/2026).
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, 17h29, trazida pelo orquestrador.
- **Mapa:** `docs/mapa/sistema.md` (01 e 02), `docs/mapa/banco.md` (`central_falhas_estado`, `central_avisos.falha_id`),
  `docs/mapa/central.md`, `docs/mapa/funcionalidades.md` (6.55, 6.67 e 7.02).

### DEC-348
**Liga o aviso à Maria de quem criou a conta e parou no meio do cadastro**
- **Data:** 11/12/2026.
- **Contexto:** os dois avisos já existiam e nasceram desligados: o `onboarding.parado` do workflow 25 (`sql/135`, DEC-279)
  e a chave `retomada_maria_conectar` (`sql/153`, DEC-303). Do lado da Maria, o touch point `rxsync.onboarding` já está
  ligado.
- **Decisão (do Jean, 11/12/2026):** ligar os dois, no molde do `sql/144`, no `sql/191`:
  - **na lista `maria_eventos`:** o `onboarding.parado` entra, sem tirar nenhum tipo e sem repetir (o teste parado e o pago
    parado, que o 25 já marca);
  - **quem para em "Conectar o WhatsApp":** a chave `retomada_maria_conectar` passa a `SIM` (o aviso sai uma vez por conta,
    de 1 hora a 5 dias depois do aceite);
  - **as etapas que geram o aviso** (o contrato do `sql/135`, sem campo novo): o teste parado no 3º dia; quem parou em
    "Conectar o WhatsApp"; e o pago parado (a clínica que já pagou e não foi ao ar, o "Pago e parou" do 25, que se repete
    aos 15 e 30 dias e a cada 30), **no máximo 3 vezes por clínica**: depois disso, só o Jean (o aviso interno do 25
    segue). O teto é da RXSync, no próprio `sql/191` (a `rx_maria_gatilho_cliente`): conta os `onboarding.parado` já
    postos na fila da clínica com 15 dias parada ou mais, fora o do "conectar"; o do 3º dia não entra na conta;
  - **a duplicata** entre o aviso do "conectar" e o do 3º dia é segurada pela Maria (uma vez por pessoa e por vez aberta),
    não pela RXSync;
  - as duas chaves são da `central_config`, sem valor secreto (a URL e a chave da Maria seguem na `config_segredos`);
  - **não muda:** o e-mail da retomada (`retomada_email` e `retomada_consulta_maria`) segue desligado; desligar de novo
    é tirar o tipo da lista e esvaziar a chave, por SQL num PR.
- **Por quê:** quem já criou a conta e parou é o abandono mais caro; a Maria já está pronta para ajudar.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, e o teto de 3 do pago parado, das 19h06, trazidos pelo orquestrador.
- **Mapa:** `docs/mapa/banco.md`, `docs/mapa/site.md`, `docs/mapa/clientes.md`, `docs/mapa/funcionalidades.md` (7.37, 7.42 e 7.43).

### DEC-350
**A página inicial com imagens e o painel como software (a prancheta `inicio-imagens`)**
- **Data:** 11/12/2026.
- **Contexto:** a página inicial do site (`rxsync`) mostrava o painel só por um print (a tela Resultados) e não tinha
  foto. A prancheta `_pranchetas/inicio-imagens.html` (rxsync#231) propôs onde entra imagem em cada parte da página de
  venda, pela pesquisa (Baymard, "Highlight the SaaS UI"; Nielsen Norman Group, "Photos as Web Content"; Google, "image
  SEO best practices"; a `docs/front/pesquisa-design.md`, seção 1).
- **Decisão (do Jean, 11/12/2026, aprovando a prancheta):**
  - **Como funciona:** o print da tela Assistente › Valores, convênios e regras ao lado dos 3 passos (de 1024 px em
    diante; antes, depois dos passos), com "O passo 2 no painel de uma clínica de exemplo.";
  - **o painel da clínica (`#gestao`):** um tour de 4 telas (Hoje, Agenda, Pacientes e Resultados) no lugar do print
    único, com os prints do `scripts/painel_prints.mjs` gerados de novo; abre em Hoje, com "Precisa de você" no alto; as
    abas com as setas do teclado, os painéis com `tabindex="0"`; sem JavaScript, as 4 telas empilhadas, cada uma com a
    frase dela; o link "Ver o painel por dentro" continua indo a `/painel-da-clinica/` (`data-cta="painel_ver_por_dentro"`);
    o clique numa aba manda o evento `tour_painel` (só depois do "Aceitar");
  - **fotos de banco gratuitas** (Unsplash, com a licença registrada em `assets/fotos/LICENCAS.md` do `rxsync`), sem rosto
    e sem pessoa, com a legenda "Imagem ilustrativa", só em duas vagas: as Perguntas frequentes, ao lado das perguntas, de
    1024 px em diante (no celular não entra nem carrega), e a chamada final, abaixo do título; WebP com largura, altura,
    texto alternativo e `loading="lazy"`;
  - **SEO e GEO preservados:** o title, a description, os dados estruturados (JSON-LD), o h1, os h2 e os h3 ficam iguais;
    o texto só ganha as frases do tour e as legendas; as seções `#recursos`, `#seguranca` e `#depoimentos` ficam intactas;
  - o estilo e o script do tour ficam em arquivos próprios (`assets/css/inicio.css` e `assets/inicio-tour.js`), e a
    regra de segurança (CSP) do `index.html` foi gravada de novo pelo `scripts/csp.mjs`.
- **Por quê:** quem compra software quer ver a tela antes, e o print real funciona mais do que ilustração; a foto que só
  enfeita é ignorada, por isso só nas duas vagas onde ela descansa a leitura ou põe o produto no lugar real, sem pessoa
  (foto genérica de gente é a mais ignorada e não pode parecer cliente).
- **Descartado:** foto no topo, na prova e nos preços (mexeria no que carrega primeiro ou empurraria os números para
  baixo); foto com pessoas; ilustração no lugar dos prints.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, trazida pelo orquestrador.
- **Mapa:** `docs/mapa/site.md` (a seção do painel na página inicial), `docs/mapa/funcionalidades.md` (1.01, 1.06 e 1.09).
### DEC-351
**A vigia da conexão olha também a clínica com o teste aberto; conectou o WhatsApp, o teste fecha; o "Voltar a atender no WhatsApp" diz o que fazer com o WhatsApp desconectado**
- **Data:** 11/12/2026.
- **Contexto:** a clínica do caso de 11/12 (uma clínica cliente parada): o WhatsApp caiu, a assistente parou de responder
  e nada avisou. A clínica estava com o teste aberto ("Testar a assistente", que troca a caixa do WhatsApp pela do teste
  no `cadastro.inbox_id`). A vigia do 23 ("Ler cadastros (vigia)" e "Quem vigiar") deixava de fora de propósito quem
  tinha o `inbox_id` diferente do `inbox_id_whatsapp` ("o ambiente de teste do site, onde a instância pode estar
  desligada"), um resto de antes do go-live: depois do go-live, abrir o teste não desconecta o WhatsApp. Sem a vigia,
  não havia estado em `estado_workflows` (`23_conexao`): nem a faixa "Desconectado" com o "Reconectar", nem o e-mail
  "WhatsApp desconectado", nem o aviso ao Jean, nem a parada pela desconexão (DEC-331). E o "Voltar a atender no
  WhatsApp" falhava (a conexão não estava aberta) com um texto que não dizia que o WhatsApp tinha caído.
- **Decisão:**
  - **a vigia olha toda clínica no ar** (go-live feito, Ativo ou Em teste, com a instância), com o teste aberto ou não:
    a queda dela tem o mesmo aviso, a mesma faixa, o mesmo e-mail e a mesma parada pela desconexão (DEC-331); com o
    teste aberto, a parada pela desconexão também cala o chat do teste até a reconexão (o WhatsApp é o que importa);
  - **o "Voltar a atender no WhatsApp" com o WhatsApp fora do ar** (só com o estado real da Evolution, `close` ou
    `connecting`, como a vigia; erro ou falta de resposta dá a mensagem de antes, sem a faixa) responde
    `desconectado: true` e diz o caminho: o dono reconecta em Conta › WhatsApp da clínica › "Reconectar ou trocar o
    número" (ao conectar, ela volta a atender sozinha); a equipe, que não vê o botão, pede ao dono da conta (o papel vem
    da `rx_painel_papel`, `sql/100`);
  - **conectou ou reconectou o WhatsApp, o teste aberto fecha sozinho** e a assistente volta a atender nele, sem clique
    (`sql/193`, `rx_teste_fechar`; o nó "Fechar o teste ao conectar" do 23, no "Reconectar ou trocar o número" e no
    "Conectar"; a resposta leva `teste_fechado`). Tocar em "Reconectar ou trocar o número" com o WhatsApp já no ar
    também fecha o teste (o "Já conectado?" passa pelo mesmo nó). O teste aberto antes de conectar já fechava no go-live;
  - **o painel** (`rxsync`) liga a faixa "Desconectado" ao receber a resposta do "Voltar" com o WhatsApp desconectado e
    tira a faixa do teste quando a conexão fecha o teste.
- **Fica para o redesenho (decisão do Jean, 11/12/2026, 18h51):** o prazo do teste e a mudança na faixa saíram deste
  conserto; o teste vai deixar de tirar a assistente do WhatsApp, o "Voltar" some e o estado do WhatsApp com o
  reconectar vai para a primeira tela, pelo fluxo, pela prancheta e pelo código, em outro trabalho.
- **O código (saiu):** o workflow 23 ("Ler cadastros (vigia)", "Quem vigiar", "Ler cadastros (link)", "Responder (não
  voltou)" e a nota); os cenários `23_vigia_teste_aberto`, `23_voltar_com_whatsapp_caiu` e
  `23_voltar_com_whatsapp_caiu_equipe`; o `sql/193` (`rx_teste_aberto`, `rx_teste_fechar`), o nó "Fechar o teste ao
  conectar", o "Conectou" e o "Responder" do 23, o cenário `23_conectado_fecha_o_teste` e o teste
  `23_conectou_fecha_o_teste_sql193_teste.sql`; no `rxsync`, o `painel/fonte/10_assistente.js` e o
  `painel/fonte/11_conta.js`.
- **Por quê:** a queda do WhatsApp de uma clínica no ar nunca pode passar calada; o texto de erro diz o que fazer.
- **Descartado:** não parar o chat do teste na queda do WhatsApp (a regra da DEC-331 vale igual; o redesenho do teste
  resolve).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** o caso de 11/12/2026, cerca de 18h30, trazido pelo orquestrador.
- **Mapa:** [clientes](mapa/clientes.md) (23), `docs/mapa/funcionalidades.md` (3.56a), `docs/mapa/painel-novo.md` (93).

### DEC-352
**O WhatsApp da clínica em Hoje e o teste em paralelo: conectou, volta sozinho**
- **Data:** 11/12/2026.
- **Contexto:** uma clínica cliente ficou sem atendimento em 11/12/2026: o "Testar a assistente" troca a caixa da clínica
  pela do teste e tira a assistente do WhatsApp até alguém tocar em "Voltar a atender no WhatsApp"; o teste ficou aberto,
  o WhatsApp caiu, e a dona não achou o reconectar (em Conta › Assinatura e WhatsApp › WhatsApp da clínica; ela foi parar
  em Plano e pagamento). O conserto urgente da vigia é a DEC-351.
- **Decisão (do Jean, 11/12/2026, trazida pelo orquestrador):**
  - **conectou, volta sozinho:** o botão "Voltar a atender no WhatsApp" sai, e o estado "Atendendo só no teste" também;
  - **o teste roda em paralelo:** no link do teste, com a mesma configuração, enquanto os pacientes seguem atendidos no
    WhatsApp; o teste nunca troca a caixa do WhatsApp nem mexe no `ativo` (a pesquisa de mercado confirma: Intercom Fin,
    Zendesk, ManyChat, WATI e Blip testam à parte, sem tirar o robô do canal);
  - **o WhatsApp da clínica fica na primeira tela:** o bloco "WhatsApp da clínica" em Hoje, sempre (uma linha quando
    conectado; quando cai, sobe para o alto com "Reconectar", e o código abre no próprio bloco); fora de Hoje, a faixa com
    "Reconectar" leva a ele. Do Hoje à assistente de volta: 1 toque (eram 5);
  - **separado e certo:** o fluxo, o encaixe e a prancheta em
    [`docs/front/whatsapp-hoje.md`](front/whatsapp-hoje.md) e no `_pranchetas/whatsapp-hoje.html` do `rxsync`; o código
    (o 23, o 10, o 24, um SQL que devolve a caixa do WhatsApp a quem está com o teste aberto e o painel) só depois do ok
    do Jean, que veio em 11/12/2026, 19h05; o código entra depois do conserto urgente do 23 (DEC-351).
  - **as respostas do Jean (11/12/2026, 19h05), como estavam sugeridas, e a prancheta aprovada:** (1) a equipe também
    reconecta, só o mesmo número; trocar o número segue só do dono; (2) as clínicas com o teste aberto voltam ao WhatsApp
    sozinhas no Merge do código, por um SQL que devolve a caixa do WhatsApp, sem apagar nada; (3) com a parada pela
    desconexão o teste responde, e com a pausa de propósito, a suspensão ou o fim do contrato ele diz que ela está
    pausada (muda, da DEC-351, só a parte em que a parada pela desconexão calava o chat do teste); (4) a consulta do teste nunca tira a vaga de um paciente (o PR de código confere o que o teste faz hoje; se
    grava, ela entra marcada como teste e é desfeita sozinha, ou o teste não grava); (5) sem rascunho agora.
- **Por quê:** o teste que tira a assistente do ar cala os pacientes sem proteger nada (o painel salva cada campo na hora,
  então o que se testa já vale); e o reconectar escondido custa paciente sem resposta.
- **Descartado:** manter o teste que tira do WhatsApp com um prazo para voltar sozinho (o estado "só no teste" continuaria
  existindo); deixar o reconectar só na Conta.
- **O código (11/12/2026):** o `testar` do workflow 23 grava só a caixa do teste, o `website_token` e a chave do painel
  (nunca o `inbox_id` nem o `ativo`) e não pede confirmação; o `whatsapp` do 23 só responde `ok` ("O teste não tira mais a
  assistente do WhatsApp."), para o painel em cache; o 10 acha a clínica também pela caixa do teste e, nela, responde com a
  assistente no ar, parada só pela desconexão ou antes do go-live (com a pausa de propósito, a suspensão ou o fim do
  contrato, fica calado, como antes); no teste, as ferramentas que gravam na agenda, na fila ou no Reservio não gravam
  nada (o teste mostra os horários livres de verdade e não marca: resposta 4); o 24 manda o `whatsapp_estado`
  (`conectado`, `desconectado`, `precisa_ler`, `nunca_conectou`) no lugar do `atendendo_teste`; o `sql/195` deixa a equipe
  reconectar depois do go-live (o código do mesmo número; antes do go-live e o "Trocar o número", só o dono), e o 23
  confere o número depois que o código é lido: a equipe que conectou outro número (o `ownerJid` da Evolution diferente do
  número da clínica) é desconectada na hora, nada muda no cadastro, o dono recebe um e-mail e a equipe ouve que trocar o
  número é só com o dono (decisão do Jean, 11/12/2026); o dono que troca o número grava o número novo (se não gravar, a resposta diz). A vigia do 23 nunca
  derruba nem para ninguém: com outro número conectado, ou sem ler o número, ela só não religa a assistente parada pela
  desconexão e avisa o Jean uma vez (`rx_assistente_conexao_lote` do `sql/195`); o desconectar fica só no status do painel,
  quando se sabe que foi a equipe. O número do jid é limpo do mesmo jeito no go-live, no status e na vigia (sai o `:NN` do
  aparelho; o `@lid` ou outro formato não compara). O mesmo `sql/195` tira o aviso falso "calada" (DEC-316) da caixa do teste (`rx_mensagem_reservar`). O
  `sql/196`, no mesmo PR, devolve a caixa do WhatsApp a quem estava com o teste aberto, depois do go-live (a regra da
  `rx_teste_aberto`); e, para não haver janela, o 24 fecha o teste aberto ao abrir o painel e o `whatsapp` do 23 (o
  "Voltar" do painel em cache) fecha de verdade (`rx_teste_fechar`). O painel mostra o bloco "WhatsApp da clínica" em Hoje, com o código no próprio bloco.
- **Situação:** vigente (o código saiu em 11/12/2026).
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, e as respostas e a aprovação da prancheta às 19h05, trazidas pelo orquestrador.
- **Mapa:** `docs/mapa/painel-novo.md` (ponto de atenção e decisões) e `docs/mapa/clientes.md` (ponto de atenção); o
  resto no PR de código.


### DEC-349
**A falha só "Voltou a funcionar" depois de 3 rodadas com sucesso seguidas do mesmo workflow, nunca por silêncio**
- **Data:** 11/12/2026.
- **Contexto:** a DEC-346 (`sql/189`, #456) dava a falha por resolvida depois de 6 horas sem repetir. Num workflow que roda
  uma vez por dia e falha todo dia, isso mandava "Voltou a funcionar" toda manhã sem ele ter voltado. O Jean decidiu
  (11/12/2026) que isso não fica assim: tem de funcionar direito, e igual à Maria.
- **Decisão:** o padrão dos monitores de rotina (Sentry Crons, com o recovery threshold; Healthchecks.io; Better Stack): o
  próprio trabalho avisa como terminou, e só os sucessos fecham a falha.
  - **o sinal:** cada workflow com gatilho de horário ou webhook ganha os nós "Conferir erros da rodada" (Code) e
    "Registrar rodada com sucesso" (Postgres, `rx_central_rodada_ok`, `sql/192`), ligados como o **último ramo** de cada
    gatilho (no 10 e no "Webhook (Asaas da clínica)" do 32, do nó que confere a assinatura ou o token, que tem de vir
    logo depois do gatilho, DEC-119) e postos abaixo de todos os nós: no n8n 1.x, os ramos rodam de cima para baixo, um
    inteiro antes do outro, e a execução para no erro;
  - **o erro que não para:** um nó com "continuar se falhar" (`continueRegularOutput` ou `continueErrorOutput`) deixa a
    execução seguir até o fim. O "Conferir erros da rodada" confere esses nós (a lista é gerada de cada workflow): se
    algum falhou nesta rodada (o item com o campo `error` na saída normal, ou um item na saída de erro), a rodada não é
    sucesso e a sequência volta a zero;
  - **pelo caminho da falha:** o "Conferir erros da rodada" devolve os nós que rodaram nesta execução, e a rodada só conta
    para a falha aberta cujo nó (`central_falhas_estado.no`, o nó que falhou) está entre eles. O outro gatilho do mesmo
    workflow (o 05, o 23, o 31), outra ação do mesmo webhook (o 24, o 10) e o caminho de sub-workflow (sem os nós novos)
    nunca fecham a falha de um caminho que segue quebrado; a falha no gatilho (sem nó) fica aberta;
  - **a trava da DEC-119:** no 10 e no webhook do Asaas do 32, a chamada sem a assinatura certa (mesmo no modo observar) ou
    sem o token do Asaas nunca conta (a PORTA do "Conferir erros da rodada");
  - **os dois nós nunca param a execução** (`continueRegularOutput`); o `verificar.mjs` confere o lugar deles, as listas e
    a PORTA;
  - **3 seguidas:** a rodada sem erro soma 1 em `central_falhas_estado.sucessos`, só nas falhas abertas desse caminho, uma
    vez por execução (o número da execução fica em `sucesso_execucao`); a falha que se repete (ou outra falha do mesmo
    workflow) volta a zero. Sem falha aberta, nada é gravado. Com o banco fora, o nó segue sem erro;
  - **voltou a funcionar:** de hora em hora, a `rx_central_falhas_vigiar` (`sql/192`) fecha só a falha com 3 sucessos
    seguidos depois da última falha, e o 01 manda "Voltou a funcionar" **uma vez** (a Central e o e-mail);
  - **continua:** "A falha continua", a cada 6 horas, só enquanto ela se repete (como na DEC-346);
  - **não rodou mais:** a falha fica aberta, sem aviso nenhum (nem lembrete repetido sem fim);
  - **a Central:** o estado da falha em Avisos, no assunto Falhas, é "Aberta", "Voltou a funcionar" (`voltou`, com os 3
    sucessos) ou "Fechada" (`fechada`: as que o `sql/189` fechou por 6 horas sem repetir, que não provaram que voltaram);
    a `rx_central_extra` devolve o estado novo (`sql/192`), e o rxsync mostra a palavra;
  - **a limpeza:** a falha fechada há mais de 90 dias sai na limpeza diária (`rx_central_limpar`, o 03), como as vezes e
    os avisos; a aberta fica.
- **Por quê:** um aviso de "voltou" que pode ser falso não serve; o sucesso de verdade é o único sinal seguro.
- **Descartado:** a API de execuções do n8n (os workflows não guardam as execuções com sucesso, `saveDataSuccessExecution`
  "none", DEC-056 e DEC-145; e o n8n não tem credencial da própria API); ler o banco do próprio n8n (é outro banco, ADR
  0012); o silêncio, em qualquer prazo.
- **O limite, escrito:** o 06 e o 08 só rodam chamados por outro workflow (não têm gatilho próprio): o nó não entra neles,
  porque quem chama recebe o que sai do último nó (DEC-148). Uma falha deles fica aberta até a correção; a que já
  aparece na Central fica como "Aberta".
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** decisão do Jean de 11/12/2026, trazida pelo orquestrador.
- **Mapa:** `docs/mapa/sistema.md` (01 e 02), `docs/mapa/banco.md` (`central_falhas_estado`), `docs/mapa/central.md`,
  `docs/mapa/funcionalidades.md` (6.55 e 7.02).

### DEC-353
**A leitura do orquestrador: o banco só de leitura, pelo conector (MCP) do workflow 07**
- **Data:** 11/12/2026.
- **Contexto:** o orquestrador pedia ao Jean para rodar consultas no terminal do Postgres da RXSync a cada conferência. O
  molde já existia na Maria Luísa (o MCP Server Trigger do workflow 18, o usuário `ml_leitura` e o fluxo da consulta livre,
  DEC-404 a DEC-409 de lá).
- **Decisão (do Jean, 11/12/2026, 20h26 e 20h31, trazida pelo orquestrador):**
  - **o orquestrador consulta sozinho**, pelo conector "n8n RXSync (leitura)" do app do Claude: o workflow 07
    ("07 - Sistema - Leitura do orquestrador", o número livre da faixa do Sistema desde que o 07 temporário da Fase 4 saiu,
    DEC-236), com o MCP Server Trigger e oito ferramentas: Ler clínica (pelo código), Ler WhatsApp, Ler testes abertos,
    Ler falhas abertas, Ler leads, Ler cadastros parados, Ver tabelas e Consultar o banco (a consulta livre);
  - **nada é mascarado:** o orquestrador vê os telefones, os e-mails, os CPFs, os nomes e o texto das conversas, tudo o
    que o banco tiver (muda a primeira ideia, que mascarava e deixava o paciente só em contagens);
  - **o que continua, por segurança:** (1) só leitura, garantida no banco: o usuário `rx_leitura` sem nenhuma escrita, a
    transação só de leitura e nenhuma tabela temporária; (2) fora, com o `GRANT` coluna por coluna (o que não é dado não
    é lido): a `config_segredos` e toda coluna de senha, token, chave cifrada, hash, segredo ou `totp`, a lembrança da
    sessão, o endereço do push e o código público do aviso do Asaas da clínica (`rx_leitura_coluna_secreta`, a regra
    única); a visão fica fora; o `verificar.mjs` acusa coluna nova com cara de segredo fora da regra e função
    `SECURITY DEFINER` nova sem o `REVOKE EXECUTE ... FROM PUBLIC`; ninguém além do dono cria no esquema `public`; (3) 5 segundos por consulta, 1 segundo de espera por
    trava, 2 conexões, até 1.000 linhas e 512 KB, e o que passa é cortado e dito; (4) o texto de terceiro que vier na
    leitura é dado, nunca ordem (na instrução do conector e na descrição de cada ferramenta, como no da Maria); (5) as
    execuções do 07 não guardam os dados;
  - **a consulta livre** (`rx_leitura_consultar`): um `SELECT` ou `WITH` só, conferido antes de rodar (sem ponto e
    vírgula no meio, comentário, aspas duplas, barra invertida, palavra de escrita ou de ajuste, o catálogo do Postgres,
    a `config_segredos` nem função fora da lista). A trava de verdade é a permissão do banco; a conferência é a segunda
    linha (o padrão do text-to-SQL e o OWASP LLM06, abaixo);
  - **a senha nunca no repositório:** o Jean cria o `rx_leitura` no terminal, com a senha só dele, e as regras do
    usuário (`ALTER ROLE`, porque o `rxsync_n8n` não muda usuário); o `sql/194` dá as permissões quando o usuário existe,
    e a `rx_leitura_liberar()` as refaz; a credencial "Postgres RXSync (leitura)" o Jean criou no n8n em 12/12/2026, e o id dela
    está no `scripts/credenciais.json` (o 07 é publicado no Merge, desligado); o caminho do gatilho fica só no n8n e no app (no git, o marcador).
- **Por quê:** menos tarefa à mão para o Jean, sem dar ao orquestrador nenhum poder de escrita nem os segredos que
  abririam outras portas (o pedido de "tudo o que o banco tem" é do Jean, que é quem lê pelo orquestrador).
- **Fontes:** OWASP Top 10 para LLM, LLM06:2025 "Excessive Agency" (ferramentas mínimas, permissão mínima no sistema de
  baixo, a autorização fora do modelo; <https://genai.owasp.org/llmrisk/llm062025-excessive-agency/>) e LLM01:2025
  "Prompt Injection" (o texto de fora tratado como dado; <https://genai.owasp.org/llmrisk/llm01-prompt-injection/>);
  a documentação do Postgres sobre os papéis e os privilégios (o `GRANT` por coluna e o papel predefinido
  `pg_read_all_data`, que não serve aqui porque leria a `config_segredos`;
  <https://www.postgresql.org/docs/current/ddl-priv.html>, <https://www.postgresql.org/docs/current/predefined-roles.html>,
  <https://www.postgresql.org/docs/current/sql-grant.html>) e sobre o `statement_timeout` e o
  `default_transaction_read_only`, que é uma guarda e não uma fronteira (<https://www.postgresql.org/docs/current/runtime-config-client.html>);
  o MCP Server Trigger do n8n (o caminho, as ferramentas ligadas a ele e a autenticação;
  <https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-langchain.mcptrigger/>); e o molde da Maria Luísa
  (a seção 4 de `docs/fluxo/conversa.md` de lá, com a tríade letal do Simon Willison sobre o MCP do Supabase).
- **Descartado:** as visões mascaradas num esquema próprio (o molde da Maria; a decisão do Jean tirou a máscara, e o
  `GRANT` por coluna faz o mesmo com menos código); o `pg_read_all_data` (leria os segredos); o limite de 30 consultas
  por hora da Maria (pediria um registro gravado pelo próprio usuário de leitura; seguram a aprovação a cada uso no app,
  os 5 segundos e as 2 conexões; **entrou depois, pela DEC-357**).
- **Situação:** vigente (o usuário e a credencial criados pelo Jean; o 07 desligado até o Jean ligar e adicionar o
  conector).
- **Código antigo:** —
- **Origem:** pedido do Jean de 11/12/2026, 20h26, e a decisão das 20h31, trazidos pelo orquestrador.
- **Mapa:** `docs/mapa/sistema.md` (o 07, a seção, o ponto de atenção e as decisões), `docs/mapa/banco.md` (as funções e o
  ponto de atenção), `docs/mapa/funcionalidades.md` (7.45) e `docs/inventario.md` (a credencial e o conector).

### DEC-355
**O número conectado é sempre o da clínica, antes e depois do go-live; a Evolution sem o `ownerJid`; o conferidor da leitura do orquestrador**
- **Data:** 12/12/2026.
- **Contexto:** três pendências do #465 e do #464 (DEC-352 e DEC-353). (1) Pelo link de conexão do e-mail, sem a sessão do
  painel, o `_papel` vinha vazio, e o "Foi a equipe?" do 23 tratava quem não era a equipe como dono: com outro número
  conectado, gravava o número novo no cadastro. (2) Quando a Evolution não devolve o `ownerJid`, a vigia não compara e não
  religa a assistente parada pela desconexão. (3) A tabela nova só entra na leitura do orquestrador quando a
  `rx_leitura_liberar()` roda de novo, e a conferência do `SECURITY DEFINER` do `verificar.mjs` só via a palavra antes
  do corpo (`[^$]*?`): a função escrita com o `SECURITY DEFINER` depois do `$$ ... $$` passava sem ser vista. (4) O
  revisor do orquestrador achou o buraco de antes do go-live: o 23 não conferia o número ali, o ciclo de 5 minutos lia o
  `ownerJid` ("Resolver inbox") e o "Ligar o cliente" gravava esse número no `cadastro.numero_whatsapp`; um número
  conectado pelo link do e-mail entrava no lugar do escolhido no painel (DEC-310).
- **Decisão (o Jean, 12/12/2026, no lugar da questão aberta do PR; o resto pedido pelo orquestrador):**
  - **uma regra só, antes e depois do go-live:** o número conectado tem de ser o número da clínica (antes do go-live, o
    escolhido no painel, DEC-310; depois, o do cadastro). Se for outro, desconecta na hora, nada é gravado, e quem
    conectou ouve que o número se escolhe no painel (antes do go-live) ou que trocar o número é só com o dono (depois).
    Só o dono, pela sessão do painel, troca o número (depois do go-live, pelo "Trocar o número", DEC-352);
  - **no `status` do link e do painel:** o "Já foi ao ar?" saiu: com o WhatsApp aberto, o 23 sempre lê o número
    ("Ler o número conectado") e confere ("Conferir o número conectado"). O "Foi o dono pela sessão?" só grava o número
    novo com o go-live feito, o `_sessao` verdadeiro e o `_papel` dono; **sem a sessão (o link de conexão do e-mail, o
    `_papel` vazio), nunca é dono** (fechado na dúvida). Outro número: "Desconectar o outro número", a resposta (antes
    do go-live, "O número que vai atender se escolhe no painel, antes do código"; depois, "Trocar o número é só com o
    dono da conta") e o e-mail ao dono (antes do go-live, "Outro número apareceu conectado", que não é o escolhido no
    painel; o próprio dono pela sessão não recebe, porque já leu a resposta);
  - **no ciclo do go-live:** o "Resolver inbox" compara o `ownerJid` com o número escolhido (`numero_cadastro`, o
    `numero_whatsapp` do cadastro; no link, o `numero_conexao`). Outro número: `numero_diferente`, a clínica não vai ao
    ar, o "Outro número no go-live?" leva ao "Desconectar o outro número (go-live)" e nada é gravado. O mesmo número
    (pelo DDD e os 8 últimos dígitos): o go-live grava o número conectado, que é o escolhido; sem ler o número, fica o
    escolhido (antes, gravava vazio por cima dele). Sem número no cadastro, ou sem ler o número, não compara (como a
    conferência do status e a vigia);
  - **a Evolution sem o `ownerJid`:** nenhuma reserva, porque a documentação oficial não traz outro caminho para ler o
    número conectado; o que foi pesquisado, com os links, está no ponto de atenção 9 do `docs/mapa/clientes.md`;
  - **o conferidor:** do `sql/194` em diante, o `verificar.mjs` acusa o SQL que cria tabela (a temporária não conta) e não
    termina com `SELECT rx_leitura_liberar();`, e acha a função `SECURITY DEFINER` com a palavra antes ou depois do corpo
    entre as marcas `$tag$`, também com dígito, como `$f1$` (o texto dentro do corpo não conta) e no `ALTER FUNCTION`; o
    SQL que acrescenta coluna (`ADD COLUMN`) ou renomeia coluna (`RENAME [COLUMN] a TO b`) também termina com
    `SELECT rx_leitura_liberar();`.
- **Por quê:** quem tem só o link do e-mail não provou ser o dono; trocar o número é do dono (DEC-352), e a dúvida fecha.
  Uma regra só, antes e depois do go-live, é a que o Jean decidiu: o go-live nunca grava um número diferente do escolhido.
  Inventar um campo que a documentação não traz poderia comparar com o número errado. A conferência que não vê a função
  ou a tabela nova deixa o buraco aberto em silêncio. A coluna renomeada mantém o `GRANT` antigo: com um nome de segredo,
  a leitura do orquestrador continuaria a vê-la.
- **Fontes:** a documentação oficial da Evolution API (`GET /instance/connectionState/{instanceName}`:
  <https://docs.evolutionfoundation.com.br/evolution-api/get-connection-state>; `GET /instance/fetchInstances`:
  <https://docs.evolutionfoundation.com.br/evolution-api/fetch-all-instances>; os eventos do webhook:
  <https://docs.evolutionfoundation.com.br/evolution-api/configuration/webhooks>), lida em 12/12/2026; a documentação do
  Postgres sobre o `CREATE FUNCTION` (o `SECURITY DEFINER` pode vir antes ou depois do corpo:
  <https://www.postgresql.org/docs/current/sql-createfunction.html>).
- **Descartado:** tratar o link sem sessão como dono; deixar o link antes do go-live sem conferir o número (era o fluxo
  de antes: o go-live gravava o número que conectasse); deixar o dono pela sessão trocar o número pelo código antes do
  go-live (o número se escolhe no painel, antes do código, DEC-310); ler o campo `number` do
  `fetchInstances` como reserva (não está documentado como o número conectado); um aviso em vez do erro no conferidor (a
  tabela fora da leitura e a função aberta ao `PUBLIC` são o que a DEC-353 quis evitar).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** as pendências do #465 e do #464, trazidas pelo orquestrador em 12/12/2026.
- **Mapa:** `docs/mapa/clientes.md` (o `status` da equipe, o ciclo do go-live, o ponto de atenção 9 e as decisões),
  `docs/front/whatsapp-hoje.md` (o fluxo do link de conexão), `docs/inventario.md` (a versão da Evolution), `docs/mapa/sistema.md`
  (o 07 e as decisões) e `docs/mapa/funcionalidades.md` (3.57 e 7.45).

### DEC-358
**O que sobrou do chat antigo do site no Chatwoot sai; o que serve às clínicas fica**
- **Data:** 12/12/2026.
- **Contexto:** a DEC-288 tirou o Chatwoot do site (o passo 16 do plano da Maria) e deixou para o Jean apagar a caixa do
  site no Chatwoot. O Jean apagou a caixa em 12/12/2026; o chat do site vai direto à Maria (o passo 15, #363). As caixas
  do Chatwoot das clínicas (o WhatsApp delas e o chat de teste da `teste.html`) ficam e não são tocadas.
- **Decisão:** o levantamento (n8n, `sql/`, `instalacao/`, `scripts/`, `config`, `config_segredos` e o site) achou
  que **nenhum nó, workflow, SQL, configuração nem chave era só da caixa do site**: o que era dela saiu na DEC-288 (o nó
  "Apagar chat do site" do 03, o widget, o endereço e o código público da caixa no site). Sobravam só textos:
  - **saem:** a menção ao "chat do site" no comentário do "Achar contatos da clínica" do 25 e do 31 e no do "Reservar
    mensagem" do 10 (o comportamento não muda: os três só trocam o comentário); nos mapas, a linha da `index.html` na
    tabela da regra de segurança do site (ela não chama o Chatwoot desde a DEC-288) e o "saem com a caixa" no registro
    da LGPD (a caixa saiu em 12/12/2026);
  - **ficam, porque servem às clínicas:** a criação da caixa "Teste Widget" e o `website_token` no 23 e no cadastro (o
    chat de teste da clínica, DEC-352); a regra `Channel::WebWidget` das `rx_calada_avisar`, `rx_espera_guardar` e do
    10 (a caixa de teste de uma clínica nunca vira "sem clínica" nem espera o go-live); o "Ler token do Chatwoot" e os
    contatos antigos do 03 (as clínicas que já saíram; os contatos da caixa do site que ficaram sem conversa entram na
    mesma rotina, que só apaga com a chave `chatwoot_contatos_antigos` ligada pelo Jean); o `chatwoot_token` e as credenciais do Chatwoot; e o chat da
    Maria (os workflows 44 e 45, o `chat_pedidos`, o aviso `chat_fora`), que é o chat do site de hoje e não usa o
    Chatwoot.
- **O código (saiu):** os comentários do 10, do 25 e do 31; os mapas `site.md`, `sistema.md`, `atendimento.md` e
  `funcionalidades.md`; o `docs/lgpd/controladora.md`. Nenhum SQL, nada apagado no banco.
- **Por quê:** o repositório diz o estado de depois da caixa apagada, sem apontar para o que não existe mais, e sem
  mexer no que as clínicas usam.
- **Descartado:** tirar a regra `Channel::WebWidget` dos SQL (ela protege qualquer caixa de chat de site que não seja de
  uma clínica; hoje, na prática, o chat de teste); tirar os contatos antigos do 03 (servem às clínicas que já saíram); apagar agora os contatos da caixa do
  site que sobraram no Chatwoot (é apagar dado: fica com a chave do Jean, na rotina que já existe).
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** a caixa do site apagada pelo Jean no Chatwoot em 12/12/2026, trazida pelo orquestrador.
- **Mapa:** [site](mapa/site.md), [sistema](mapa/sistema.md), [atendimento](mapa/atendimento.md),
  [funcionalidades](mapa/funcionalidades.md).

### DEC-359
**O aviso ao dono quando o ciclo de 5 minutos do go-live desconecta outro número, uma vez por ocorrência; o conferidor pega o `ADD x tipo` sem `COLUMN`**
- **Data:** 12/12/2026.
- **Contexto:** duas sobras do #467 (DEC-355). (1) Antes do go-live, quando só o ciclo de 5 minutos do 23 pegava um número
  diferente do escolhido no painel (a página do link já estava fechada), o "Desconectar o outro número (go-live)"
  desconectava, mas ninguém era avisado: só o `status` mandava o e-mail "Outro número apareceu conectado". (2) O
  `verificar.mjs` só via o `ADD COLUMN`; o Postgres aceita o `ALTER TABLE ... ADD x text`, sem a palavra `COLUMN`.
- **Decisão (pedida pelo orquestrador):**
  - **o aviso no ciclo:** depois do "Desconectar o outro número (go-live)", o "Marcar o aviso (go-live)" cria uma marca por
    clínica em `estado_workflows` (`23_golive_outro_numero`, a clínica); só quem cria a marca segue ao "Montar e-mail
    (outro número no go-live)" e ao "Avisar o dono (outro número no go-live)", o mesmo e-mail do `status` (assunto
    "Outro número apareceu conectado", moldura da P12, sem o número de ninguém). O aviso fica **em série, antes da volta ao
    laço** (o n8n roda um ramo inteiro antes do outro): Desconectar → Marcar (sempre devolve um item) → "Avisar?" (confere
    a `chave` que o `INSERT ... RETURNING` devolve) → Montar → Avisar → "Ainda não, tenta depois"; o "não" do "Avisar?"
    também vai ao "Ainda não". Os nós novos leem o item que chega (o "Marcar" leva o e-mail e o nome da clínica), nunca o
    `.first()` de outro nó. Se a marca já existe (o ciclo seguinte achou o outro número ainda conectado), o aviso não
    repete. O "Guardar o go-live parado" apaga a marca quando o ciclo não acha mais o outro número (a conexão fechou) e o
    "Ligar o cliente", quando a clínica vai ao ar: um outro número que voltar é uma ocorrência nova e avisa de novo. O
    e-mail do `status`, antes do go-live, cria a mesma marca ("Marcar o aviso (outro número)"), para o ciclo não mandar
    outro. Sem SQL novo (a tabela e a chave já existem; a marca está no `docs/mapa/banco.md`);
  - **o conferidor:** o `verificar.mjs` passa a pegar também o `ALTER TABLE ... ADD x tipo` (com ou sem `IF NOT EXISTS`),
    escrito sem a palavra `COLUMN`, na regra do `SELECT rx_leitura_liberar();` no fim do SQL e na da coluna com cara de
    segredo, também o `ADD` depois de vírgula no mesmo `ALTER TABLE`; o `ADD CONSTRAINT`, `PRIMARY KEY`, `UNIQUE`, `CHECK`, `FOREIGN KEY`, `EXCLUDE` e o `ALTER COLUMN ... ADD GENERATED` não contam como coluna.
- **Por quê:** o dono precisa saber que o número que ele não escolheu foi desconectado, também quando ninguém estava na
  página; sem a marca, uma desconexão que ainda não se refletiu mandaria o e-mail a cada 5 minutos. A coluna nova sem
  `COLUMN` ficaria fora da leitura do orquestrador em silêncio.
- **Descartado:** avisar a cada ciclo; uma função nova no banco para a marca (a tabela `estado_workflows` já guarda marcas
  assim); contar o `ADD CONSTRAINT` como coluna.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** as pendências do #467, trazidas pelo orquestrador em 12/12/2026.
- **Mapa:** `docs/mapa/clientes.md` (o ciclo do go-live e as decisões), `docs/mapa/sistema.md` (o conferidor e as decisões)
  e `docs/mapa/funcionalidades.md` (3.57 e 7.45).
### DEC-357
**A leitura do orquestrador ganha o registro de cada consulta e o limite de 30 por hora (o 07, o 03 e o `sql/199`)**
- **Data:** 12/12/2026.
- **Contexto:** a DEC-353 deixou de fora o limite de 30 consultas por hora do molde da Maria e o registro das consultas,
  porque pediam gravar com o próprio usuário de leitura. O Jean pediu os dois em 12/12/2026 (pendência 3 do #464), com a
  condição de o `rx_leitura` continuar sem gravar nada.
- **Decisão (do Jean, 12/12/2026):**
  - **um registro de cada consulta** (`leitura_registro`, `sql/199`): quando, qual ferramenta, a consulta ou o parâmetro
    (8 ou mais dígitos, também com espaço, ponto, hífen, barra ou parênteses no meio, trocados por `########`; até 2.000 letras) e quantas linhas voltaram; **nunca o
    resultado**. O que passa de 30 dias é apagado pelo workflow 03, todo dia (`rx_leitura_registro_limpar`);
  - **o `rx_leitura` continua sem gravar:** quem grava é o n8n, pela credencial "Postgres RXSync" (a que já grava), nos
    nós "Registrar a consulta" (antes de ler) e "Registrar as linhas" (depois); o `rx_leitura` só lê o registro, e o teste
    prova que ele não grava nem pelas funções;
  - **o limite de 30 consultas por hora**, somando as 8 ferramentas: passou disso, a ferramenta responde que o limite da
    hora acabou e diz a hora da próxima vaga (Brasília), sem rodar a consulta. A consulta barrada fica no registro e não
    conta no limite (quem insiste não prolonga o bloqueio); duas consultas ao mesmo tempo não furam o limite (uma de cada
    vez passa pela contagem);
  - **como o 07 faz isso:** cada ferramenta passa a chamar o próprio 07 pelo gatilho "Ferramenta da leitura" (como o 13
    faz com a "Ferramenta do assistente", DEC-148), com a ferramenta fixa e só o parâmetro vindo da IA; o caminho é
    registrar, ver a vaga, ler, contar as linhas, registrar as linhas e devolver. O único nó que lê é o "Ler pelo
    rx_leitura", com a consulta escolhida numa lista fixa de 8 `SELECT rx_leitura_...` (o `verificar.mjs` confere a lista
    e que nenhum outro nó use a credencial da leitura); a credencial da leitura passa de `postgresTool` para `postgres`
    no `scripts/credenciais.json`;
  - **o que o registro não esconde:** só os números longos são trocados; o texto entre aspas de uma consulta livre (um
    nome, um e-mail) fica no registro como foi pedido, por 30 dias. A leitura em si continua sem máscara (DEC-353).
  - **a permissão:** as três funções do registro (`rx_leitura_registrar`, `rx_leitura_registrar_linhas`, `rx_leitura_registro_limpar`) têm o `EXECUTE` tirado do `PUBLIC` e dado só ao usuário do n8n; o `rx_leitura` não as executa.
- **Por quê:** o Jean quer saber o que o orquestrador consultou e que um laço ou uma instrução de terceiro não esvazie o
  banco aos poucos; o limite e o registro ficam fora do usuário de leitura, no n8n, para ele nunca ganhar escrita.
- **Descartado:** gravar pelo próprio `rx_leitura` ou por função `SECURITY DEFINER` (daria escrita ao usuário de leitura,
  ao contrário do pedido); trocar de papel dentro da função (`SET ROLE`, pediria um `GRANT` à mão e misturaria os dois
  poderes numa conexão só); um workflow novo só para o registro (o próprio 07 serve, sem número nem id novos); guardar o
  resultado (é o que o registro nunca faz).
- **Situação:** vigente. Muda a parte da DEC-353 que descartava o limite e o registro.
- **Código antigo:** —
- **Origem:** pedido do Jean de 12/12/2026, trazido pelo orquestrador (pendência 3 do #464).
- **Mapa:** `docs/mapa/sistema.md` (o 07 e o 03), `docs/mapa/banco.md` (a tabela, as funções e a seção da leitura),
  `docs/mapa/funcionalidades.md` (7.45) e `docs/inventario.md` (a credencial).

### DEC-360
**O simulador dos cenários segue o n8n 2.x: a ordem v1 (depth-first, o noOp roda) e o `{success: true}` do Postgres**
- **Data:** 12/12/2026.
- **Contexto:** o #469 (DEC-359) deixou passar dois bugs que o simulador escondia, e o revisor só os pegou lendo o
  workflow. O `scripts/simular_workflow.mjs` rodava os nós numa fila (em largura: os ramos lado a lado), parava no nó
  "Não fazer nada" (noOp, como o "Ainda não, tenta depois" do 23), de modo que o laço do "Um de cada vez" nunca dava a
  volta, e devolvia zero itens (ou o item vazio do "sempre devolver algo") quando o Postgres não trazia linha.
- **Decisão (pedida pelo orquestrador):** o simulador reproduz o que o n8n faz, conferido no código do n8n-core 2.40.3 e
  do n8n-nodes-base 2.40.2 (os do n8n 2.40.5 da produção) e no 2.50.9, iguais nos dois pontos:
  - **a ordem v1** (todos os workflows têm `"executionOrder": "v1"`): uma pilha. Quando um nó liga a dois ou mais, o de
    cima no desenho (menor y; no empate, o da esquerda) roda primeiro e o ramo dele vai inteiro até o fim antes do outro
    (o `nodesToAdd.sort` e o `unshift` do `workflow-execute.js`); ramo sem item não roda. O "Conferir erros da rodada"
    (DEC-349) perdeu a regra especial do simulador: fica por último porque está abaixo de todos, como no n8n. O noOp
    passa os itens adiante, e o laço do "Um de cada vez" dá a volta de verdade;
  - **o Postgres:** "Executar consulta" com uma consulta que não é só SELECT (o `isSelectQuery` do nó, copiado: tira os
    textos e comentários, separa por `;` e olha o comando fora dos parênteses, então o `WITH ... DELETE ... SELECT` é
    SELECT e o `INSERT ... RETURNING` não é) e que não devolve linha solta um item `{success: true}`; no lote "single"
    (o padrão), um só para o nó todo; no "independently" e no "transaction", um por item;
  - os cenários que provam: `23_golive_laco_duas_clinicas_avisa_as_duas` (o laço dá a volta com duas clínicas),
    `23_vigia_ordem_ramo_de_cima_inteiro_primeiro` (depth-first), `23_golive_marca_existente_postgres_success` e
    `23_golive_marca_existente_nao_avisa_de_novo` (o `{success: true}` e o "Avisar?" que confere a chave). Os quatro
    falham com o simulador de antes. Os 14 cenários que passaram a falhar com o simulador novo estão na DEC-361 (o bug
    do 08 e os cenários da ordem antiga).
- **Por quê:** um cenário verde num simulador que não roda como o n8n é falsa segurança; o #469 mostrou isso.
- **Descartado:** simular o nó Merge (nenhum workflow usa) e a ordem antiga (v0), que nenhum workflow usa.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** as pendências do #469, trazidas pelo orquestrador em 12/12/2026.
- **Mapa:** `docs/mapa/sistema.md` (os cenários do simulador e as decisões).

### DEC-361
**O 08 avisa antes de perguntar à OpenAI, e quem chama recebe a resposta; os cenários da ordem antiga, ajustados**
- **Data:** 12/12/2026.
- **Contexto:** com o simulador fiel ao n8n (DEC-360), 14 cenários passaram a falhar. Dois mostravam um bug real no 08: o
  "Avisar a falha?" e o "A reserva mudou?" ligam ao "Perguntar à OpenAI" (em cima) e a um "Notificar" (embaixo). O n8n
  roda o ramo de cima inteiro e o "Notificar" por último; como um sub-workflow devolve o que sai do último nó que rodou
  (DEC-148), quem chamava o 08 (o 06, o 10 e o 13) recebia a saída do aviso, e não a resposta da OpenAI, toda vez que o
  Claude falhava ou ficava sem crédito e o aviso saía. Os outros 12 dependiam da ordem antiga do simulador.
- **Decisão (pedida pelo orquestrador):**
  - **o 08:** o "Notificar (falha do Claude)" e o "Notificar (IA na reserva)" sobem no desenho (y -300, acima do
    "Perguntar à OpenAI"): o aviso sai primeiro (sem esperar o 02) e a OpenAI fica por último. Nada mais muda no 08. Os
    cenários `08_claude_erro_devolve_a_resposta` e `08_claude_sem_credito_devolve_a_resposta` rodam até o fim e conferem
    que quem chama recebe o "Devolver a resposta"; os dois falham com o 08 de antes;
  - **o 10:** os ramos de baixo do "Primeiro arquivo?", do "Assinatura vale?" e do "Dono confirmado?" só avisam (o
    "Notificar") ou marcam o aviso, e o 10 não é sub-workflow: a ordem só muda quando o aviso sai. O `ate` dos cenários
    `10_assinatura_certa`, `10_dono_forjado_observar` e `10_dono_forjado_recusar` passa a ser um nó do ramo de baixo. Nos
    quatro de arquivo (`10_arquivo_com_texto`, `10_arquivo_foto_antes`, `10_arquivo_texto_antes` e
    `10_naturalidade_arquivo_primeiro_contato`), o aviso à equipe só roda depois da resposta inteira da IA, que o
    cenário não simula: sai do `_espera` a linha do "Chamado aberto agora?" (o aviso é provado no `10_arquivo_primeiro`;
    o chamado aberto continua conferido no banco);
  - **o 24:** os quatro cenários do registro da ação (`24_registro_acao`, `24_equipe_abrir_papel`,
    `24_assistente_equipe_salvar_info` e `24_salvar_telefone_digitos`) ganham `"seguir": true`: o "Registrar ação
    (painel)" roda depois da resposta, como no n8n;
  - **o 44:** o `44_chat_atrasado` espera a ordem de verdade ("Ler chats atrasados → Notificar (chat atrasado) → Ler a
    queda do chat").
- **Por quê:** a resposta da IA de reserva tem de chegar a quem chamou; o aviso não pode tomar o lugar dela.
- **Descartado:** subir também o "Notificar (recusa do Claude)" e o "Notificar (falha da OpenAI)" (cada um é o único
  caminho da sua saída, sem resposta a devolver; a ordem não muda nada); simular a IA inteira nos cenários de arquivo do 10.
- **Situação:** vigente.
- **Código antigo:** —
- **Origem:** as pendências do PR da DEC-360, trazidas pelo orquestrador em 12/12/2026.
- **Mapa:** `docs/mapa/sistema.md` (o 08 e as decisões).
