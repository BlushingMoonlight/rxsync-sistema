# RXSync como controladora (RASCUNHO)

Operações em que a RXSync decide sobre os dados: visitantes do site, quem pede demonstração ou faz o mini teste, e
clínicas (contratantes, representantes, responsáveis técnicos e usuários do painel). Ver o [README](README.md) para o
que é este documento.

**Como ler cada operação:**
- **Base legal:** o que a Política v7 (seção 3) declara, para análise. A base em si é análise jurídica, não deste
  documento.
- **Prazo:** o que a Política promete × o que o código faz.
- **Fora do Brasil:** marca as transferências internacionais (LGPD, art. 33).

Fornecedores comuns a várias operações:
- **Hostinger:** hospeda n8n, Postgres, Chatwoot e Evolution; Brasil (São Paulo, conferido pelo Jean em 22/10/2026,
  #105; Postgres sem porta aberta na internet).
- **Mensageiro antigo dos avisos internos:** não é mais usado desde 01/11/2026 (DEC-184): os avisos internos ficam na Central RXSync (Avisos, 90 dias,
  DEC-179), no mesmo Postgres. As mensagens antigas que ficaram no chat são apagadas à mão pelo Jean (T-12 na #167).
- **GitHub:** hospeda o site; fora do Brasil.

---

## C1. Navegação no site

- **Titulares:** visitantes de rxsync.com.br.
- **Dados:** páginas, cliques, rolagem, aparelho, navegador, origem, localização aproximada, identificador de cookie
  (`_ga`), só depois do "Aceitar" no aviso de cookies (DEC-112); IP e dados técnicos recebidos pelo GitHub Pages. As fontes
  e as bibliotecas ficam no próprio site desde a DEC-117 (sem Google Fonts, unpkg nem Tailwind de fora).
- **Finalidade:** entender como o site é usado e melhorar o conteúdo e a contratação.
- **Base legal (Política diz):** consentimento, art. 7º, I, dado no aviso de cookies (Política, seções 3 e 9; DEC-112). O
  Analytics só carrega depois do "Aceitar".
- **Onde fica:** Google Analytics (`G-G5ZS8DRHNM`); registros de acesso do GitHub.
- **Prazo:** Política: "conforme a configuração de retenção da ferramenta, em regra de poucos meses". Configuração do
  Analytics: a conferir.
- **Compartilhamento:** Google, GitHub (os dois na seção 6 da Política).
- **Fora do Brasil:** sim (Google, GitHub).
- **Medidas:** nas páginas com link pessoal, o endereço enviado ao Google sai sem o código do link (`onboarding.html`).
  Nenhum script de fora (#93 fechada; o `verificar_site.mjs` confere).

## C2. Pedido de demonstração (formulário do site)

- **Titulares:** quem pede demonstração (responsável pela clínica).
- **Dados:** nome, clínica, e-mail, WhatsApp, sistema de gestão e plano de interesse.
- **Finalidade:** responder e apresentar a plataforma.
- **Base legal (Política diz):** procedimentos preliminares a pedido do titular, art. 7º, V.
- **Onde fica:** só a tabela `pedidos_demonstracao` (Postgres da RXSync), mostrada em Central › Crescimento. A
  Central (Avisos, assunto Vendas) recebe só "📋 Novo pedido de demonstração, veja na Central › Crescimento", sem nenhum
  dado (DEC-061; até 01/11/2026 era o mensageiro antigo, DEC-184). O workflow 41 não guarda as execuções que dão certo.
- **Prazo:** Política v9 (seção 8): até 180 dias do pedido. Código: `pedidos_demonstracao` apagada em 180 dias pelo
  workflow 03 (DEC-053). Pedidos antigos que já estavam no chat de Vendas do mensageiro antigo: apagados à mão pelo Jean, uma
  vez (PR #115). Execução do 41 que der erro fica no n8n por 7 dias (`EXECUTIONS_DATA_MAX_AGE=168`, #98; Política v18, seção 8).
- **Contato pelo WhatsApp (DEC-259):** desde o `sql/121`, a caixa desmarcada "Aceito que a RXSync fale comigo pelo
  WhatsApp, inclusive pelo atendimento automático dela." (opcional; no teste ao vivo, condição desde a DEC-475) fica no pedido (`aceite_whatsapp`, a hora e o texto; no teste ao vivo, também a versão da Política), também no
  teste ao vivo (`mini_teste`) e no cadastro (`cadastro.aceite_whatsapp*`); é o consentimento (art. 7º, I) da Política v28,
  retirado respondendo "pare". A campanha (UTM) fica no cadastro, e a página de origem, no pedido, com o domínio do
  site de onde a pessoa veio, quando houver (só o domínio, como google.com; Política v35, DEC-325).
- **Compartilhamento:** nenhum.
- **Fora do Brasil:** não.
- **Medidas:** cabeçalho de origem; validação dos campos; no máximo 30 pedidos gravados por hora; aviso na Central
  sem dados e antes da gravação (se o banco falhar, o aviso sai e um segundo aviso diz que o pedido não foi guardado).

## C3. E-mails recebidos

- **Titulares:** quem escreve para contato@ ou jean@rxsync.com.br.
- **Dados:** remetente e conteúdo do e-mail.
- **Finalidade:** atendimento.
- **Base legal:** não está na Política como linha própria. A analisar.
- **Onde fica:** Resend (caixa de entrada); workflow 41 grava na Central (Avisos) só "Chegou e-mail de alguém @dominio" (DEC-154, DEC-184); execução do n8n com erro.
- **Prazo:** não definido.
- **Compartilhamento:** Resend.
- **Fora do Brasil:** sim (Resend).
- **Medidas:** o 41 só segue para as caixas da RXSync e busca o conteúdo no próprio Resend (#71).
- **As caixas da AVX (DEC-445):** a responsável é a AVX. O 41 não busca o e-mail; a Central (Avisos) recebe só a caixa e o
  domínio de quem mandou.

## C4. Mini teste da assistente (página inicial)

- **Titulares:** visitantes que fazem o teste.
- **Dados:** nome, WhatsApp, a escolha na caixa do WhatsApp, mensagens do teste, a especialidade pedida, consulta de exemplo
  (desde a Política v42, DEC-475; antes, também a clínica e quem atende),
  página de origem (com a campanha e o domínio do site de onde a pessoa veio, quando houver; Política v35, DEC-325) e um
  código derivado do IP.
- **Finalidade:** permitir o teste, falar com a pessoa sobre ele e apresentar a plataforma; o código do IP limita abusos.
- **Base legal (Política diz):** art. 7º, V e IX.
- **Onde fica:** tabela `mini_teste` (mostrada na Central › Crescimento); a Central (Avisos) recebe só a especialidade e a
  origem (DEC-134 e DEC-184); Anthropic (gera as respostas, DEC-607).
- **Prazo:** Política: 90 dias. Código: o workflow 40 apaga os de mais de 90 dias quando chega um teste novo,
  e o 03 também todo dia (`rx_limpeza_prazos`, desde o `sql/062`, N-35).
- **Compartilhamento:** Anthropic.
- **Fora do Brasil:** sim (Anthropic).
- **Condição do teste (DEC-475):** o nome, o WhatsApp e a caixa do WhatsApp; a página avisa antes (LGPD, art. 9º, § 3º). O que se
  escreve antes disso só sai do navegador depois dos três, e quem recusa não deixa dado nenhum. À Anthropic vai só o primeiro nome,
  nunca o WhatsApp. O e-mail interno do teste que começa (nome, WhatsApp e origem) sai pelo Resend (seção 6 da Política). A conversa fica também na aba da pessoa.
- **Medidas:** limites de 3 testes por WhatsApp, 8 por IP e 300 por dia (DEC-042); o IP é guardado só como código.

## C5. Chat do site

- **Titulares:** visitantes que usam o chat.
- **Dados:** o pedido do chat da Maria (`chat_pedidos`): a dúvida, o nome, o WhatsApp, a página, a campanha e o domínio
  do site de onde a pessoa veio, quando houver (só o domínio, Política v35, DEC-325). Nada fica no navegador. O chat da
  equipe no Chatwoot (as mensagens e o identificador do navegador) saiu do site na Política v38 (DEC-288).
- **Finalidade:** atender dúvidas sobre a RXSync.
- **Base legal (Política diz):** art. 7º, V.
- **Onde fica:** o banco `rxsync` (`chat_pedidos`) e a fila à Maria (`maria_saida`); desde a DEC-288, nada no Chatwoot.
- **Prazo:** Política (seção 8, "Pedido no chat do site"): a dúvida e o nome até a Maria receber (ou 30 dias), o resto 6 meses; código: o 03 (`rx_limpeza_prazos`, `sql/125`). As conversas antigas da caixa do site no Chatwoot saíram com a caixa, apagada pelo Jean em 12/12/2026 (DEC-288, DEC-358); a limpeza dos contatos antigos já tinha terminado em novembro e não passou pelos que essa caixa deixou sem conversa (DEC-509).
- **Compartilhamento:** o atendimento automatizado da RXSync (a Maria, que responde no WhatsApp) e os fornecedores dele
  (Política, seções 5 e 6), além da hospedagem.
- **Fora do Brasil:** o banco fica na VPS em São Paulo; o que vai à IA da Maria segue a seção 7 da Política.
- **Medidas:** nada fica no navegador; o `websiteToken` do widget da caixa do site (público de propósito, #7, item 29) saiu
  com ela (DEC-288, DEC-358). O da caixa de teste de cada clínica (a `teste.html`) segue público de propósito.

## C6. Contratação e teste grátis

- **Titulares:** representante da clínica ou profissional que contrata.
- **Dados:** nome, e-mail, WhatsApp, CPF ou CNPJ, razão social, endereço, representante e CPF dele, plano, modalidade;
  aceite dos Termos (data, hora, IP, versão).
- **Finalidade:** identificar o contratante, firmar e executar o contrato, provar o aceite, impedir mais de um teste
  grátis.
- **Base legal (Política diz):** art. 7º, V; art. 7º, VI; art. 7º, IX (fraude e abuso).
- **Onde fica:** tabela `cadastro` (workflow 20); a Central (Avisos, aviso de venda); Resend (comprovante e, só sem a Maria configurada (DEC-520), o e-mail ao Jean do cadastro novo, com o nome, o telefone, o código e o passo); execução do n8n com erro,
  por 7 dias (desde o #185, nenhum workflow grava as que dão certo; #98).
- **Prazo:** Política: durante o contrato e, depois, em regra 5 anos. Código: o `cadastro` **nunca é apagado**
  (`rx_clinica_apagar` apaga o resto e mantém o cadastro). Desde o `sql/065` (DEC-168, decidido sem advogado em
  26/10/2026): 5 anos do fim do contrato ou do teste, o 03 apaga os dados pessoais do cadastro e ficam o código, as
  datas, o plano e o aceite (a cópia fixa em `aceites_registro` é feita antes, se faltar).
- **Compartilhamento:** Asaas (C8), Resend; BrasilAPI recebe o CNPJ e o CEP digitados (#104).
- **Fora do Brasil:** sim (Resend, BrasilAPI: a conferir).
- **Medidas:** o servidor decide preço e status (DEC-048); CPF/CNPJ com dígito verificador no site; dados no endereço
  da página dos termos (#69).

## C7. Implantação (onboarding) e conexão do WhatsApp

- **Titulares:** representante, responsável técnico, equipe da clínica.
- **Dados:** dados da clínica, horários, serviços e preços, nome e registro no conselho do responsável técnico, número de
  aviso da equipe, usuários do painel, aprovação do responsável técnico.
- **Finalidade:** configurar a assistente e provar a aprovação do conteúdo.
- **Base legal (Política diz):** art. 7º, V e VI.
- **Onde fica:** `cadastro`, `faq`, `grade_horarios` (workflows 21, 23, 24 e 29); Evolution e Chatwoot (instância e caixa de
  entrada).
- **Prazo:** Política: cadastro iniciado e nunca conectado pode ser eliminado em 30 dias; resto como C6. Código:
  `rx_clinica_apagar` depois de 30 dias parado (25) ou 15 dias depois do fim; o cadastro fica (#73).
- **Compartilhamento:** Resend (links). Os avisos ficam na Central (Avisos).
- **Fora do Brasil:** sim (Resend).
- **Medidas:** links com token de 28 caracteres sorteado no banco (`rx_token_28`, #92); o do onboarding vale 7 dias e é de
  uso único; o da conexão vale 7 dias antes do go-live (DEC-094).

## C8. Cobrança e nota fiscal

- **Titulares:** contratante.
- **Dados:** nome ou razão social, CPF ou CNPJ, e-mail, endereço, telefone, valores, situação dos pagamentos. Sem dados de
  cartão.
- **Finalidade:** cobrar, conciliar, emitir nota, cumprir obrigações fiscais.
- **Base legal (Política diz):** art. 7º, V; art. 7º, II.
- **Onde fica:** Asaas (na produção desde o `sql/205`, DEC-388); colunas `asaas_*` do `cadastro`.
- **Prazo:** como C6.
- **Compartilhamento:** Asaas.
- **O e-mail do mês grátis (DEC-454, `sql/255`):** à clínica que indicou outra, no e-mail do cadastro, pelo Resend (fora do
  Brasil). Não diz qual clínica foi indicada nem valores. A `indicacao_emails` guarda só as tentativas, o envio e o id do
  Resend, sem endereço nem nome, e sai junto com a indicação.
- **Os e-mails de dinheiro e de contrato (DEC-462, `sql/261`):** à clínica, no e-mail do cadastro, pelo Resend (fora do Brasil), como
  antes. A `emails_saida` guarda o endereço e o texto só até o envio, no máximo 23 horas; depois, fica a prova (o tipo, a clínica, o
  assunto, a hora e o id do Resend), sem nome nem endereço. Desde a DEC-515 (`sql/293`), também o e-mail que avisa que o Asaas
  recusou a chave da clínica, sem a chave.
- **O aviso de atraso à Maria (DEC-455, `sql/256`):** o atendimento automatizado da RXSync recebe o nome, o WhatsApp e o e-mail do
  responsável, o nome da clínica, o vencimento, os dias de atraso e o link da fatura, nunca o valor, para lembrar o pagamento uma vez.
  O cancelamento (só se era teste grátis) e os dias sem uso (só o número) vão do mesmo jeito, nunca com dado de paciente. Base legal: art. 7º, V (os Termos, cláusula
  5.2.1). O corpo sai da `maria_saida` na entrega; com a função desligada na Maria, ela guarda só o id e o tipo do aviso.
- **Fora do Brasil:** não (Asaas no Brasil).
- **Medidas:** webhook do Asaas com autenticação; valor conferido no "Pago" (PR #10).

## C9. Uso do painel e suporte

- **Titulares:** usuários do painel da clínica (`/painel/` desde a DEC-156): o dono e até 3 pessoas da equipe que ele
  convida (DEC-097 e DEC-115).
- **Dados:** Política v13: e-mail de acesso, resumo da senha (bcrypt), códigos de confirmação (só bcrypt, 10 minutos),
  sessões e aparelhos lembrados (só SHA-256), registro das entradas (entradas, erradas, bloqueios, IP, aparelho e
  navegador), aceite dos Termos vigentes ao criar a senha (IP e navegador), ações realizadas (desde o `sql/231`, DEC-419,
  com a tela e o nome dos campos salvos; o valor só nos ajustes que não são dado pessoal; nunca o texto digitado), solicitações de suporte, avisos
  operacionais. Código: `painel_*` e `aceites_documentos` (`sql/042`, workflow 29); avisos na Central (Avisos) das alterações
  (DEC-043) e de "criou a senha".
- **Finalidade:** dar acesso seguro ao painel, operar, proteger e dar suporte.
- **Base legal (Política diz):** art. 7º, V; art. 7º, IX.
- **Onde fica:** Postgres (`painel_*`); no aparelho, só a sessão (sessionStorage) e a lembrança (localStorage); a Central (Avisos);
  e-mails de código e de aviso (Resend).
- **Prazo:** registro 12 meses; códigos 1 dia depois de vencer; sessões e aparelhos 30 dias depois do fim; e-mail e senha
  até a clínica ter os dados apagados (03 e 29, `rx_painel_limpar`).
- **Compartilhamento:** Resend.
- **Fora do Brasil:** sim (Resend).
- **Medidas:** e-mail + senha (10 caracteres) + código no e-mail; bloqueio por IP; o 29 não guarda execuções; sessão no
  cabeçalho, nunca no endereço; a clínica vem do banco (`rx_painel_token`), nunca do navegador. O link que
  entrava sem senha (`?t=`) acabou no `sql/100` (DEC-212): só a sessão abre o painel.

## C10. Assistente de gestão (plano Gestão Inteligente)

- **Titulares:** o dono ou os números autorizados da clínica.
- **Dados:** os números autorizados e as conversas com o assistente. No WhatsApp, só a mensagem que o chama pelo nome vai à IA que responde
  (DEC-498); o áudio desses números é transcrito (pela OpenAI) para saber se ele foi chamado.
- **Finalidade:** dar ao dono o resumo da agenda e ajudar na gestão.
- **Base legal (Política diz):** art. 7º, V.
- **Onde fica:** `cadastro` (`dono_whatsapp`), `uso_mensagens`; memória do próprio workflow 13 (#84); Anthropic (respostas).
- **Prazo:** não definido para as conversas.
- **Compartilhamento:** Anthropic.
- **Fora do Brasil:** sim (Anthropic).
- **Medidas:** só leitura de pacientes (DEC-041); o "pode editar" vem do cadastro, não do pedido (#7, item 4).

## C11. Registro de uso da demonstração (datalog) — encerrado (DEC-221)

> A página saiu do site e da Política (v25, 30/11/2026), o workflow 42 saiu e o `sql/107` apagou as tabelas `demo_*`, sem
> exportar os dados. O tratamento não existe mais; o registro abaixo fica como histórico.

- **Titulares:** quem usa a demonstração do projeto Enterprise (o antigo cliente Enterprise, convidados e a equipe).
- **Dados:** usuário escolhido, aparelho, IP, navegador, sessões, telas, toques, escopos salvos, respostas do
  questionário, perguntas digitadas nos chats.
- **Finalidade:** acompanhar o uso da proposta. Descrito na Política da v18 à v24 (seções 3, 8 e 9; #99 fechada).
- **Base legal:** a analisar.
- **Onde ficava:** tabelas `demo_*` no banco de produção (`sql/025`; o workflow 42, que gravava, e as próprias tabelas saíram em 30/11/2026, DEC-221).
- **Prazo:** 90 dias depois do último uso de cada aparelho, com o IP só resumido (`demo_limpar`, `demo_ip_resumo`, `sql/059`, DEC-134).
- **Compartilhamento:** nenhum.
- **Fora do Brasil:** não (conferido em 22/10/2026, #105).
- **Medidas:** leitura só com a chave sorteada no banco; os webhooks, que só aceitavam a origem do site (DEC-050), saíram com o workflow 42 (DEC-221).

## C12. Avisos internos da equipe RXSync

- **Titulares:** clínicas e, em falha de aviso de urgência, pacientes (ver operadora, O8).
- **Dados:** nome da clínica, identificador do cliente e o assunto do aviso.
- **Finalidade:** acompanhar clientes, pagamentos, falhas e testes.
- **Base legal:** a analisar (provavelmente a mesma das operações de origem).
- **Onde fica:** a Central RXSync, em Avisos (`central_avisos`, com o texto, 90 dias, DEC-179), gravada pelo workflow 02;
  o que chama o Jean vai também à Maria (o atendimento automatizado da RXSync), só com o código e o nome da clínica e um texto fixo; na
  urgência que não chegou à clínica, também o número da conversa (DEC-520; ligado desde 30/12/2026, DEC-525). O que ela não confirma vai por
  e-mail (Resend). O WhatsApp que caiu e o pedido de saída seguem por uma notificação sem conteúdo no aparelho (DEC-181) e, em Alertas e Falhas, por e-mail. O que saiu fica na `aviso_saida`, sem texto.
  Até 01/11/2026 os avisos iam ao mensageiro antigo (DEC-184); as mensagens antigas que ficaram lá são apagadas à mão (T-12).
- **Prazo:** 90 dias (workflow 03).
- **Compartilhamento:** a Maria, no servidor operado pelo Jean, e o WhatsApp, por onde ela chama o Jean; Resend (os e-mails de alerta e de emergência).
- **Fora do Brasil:** sim (Resend).
- **Medidas:** os avisos do painel só levam contagens, nunca dados de paciente; números longos ficam só com os 4 últimos
  dígitos.

## C13. Repositórios e ferramentas de desenvolvimento

- **Titulares:** a equipe e quem aparece nos dados de teste (fictícios).
- **Dados:** código, estrutura do banco, dados de teste fictícios, um e-mail pessoal no `sql/005`, e-mail do autor nos
  commits do `rxsync-website` (público).
- **Finalidade:** desenvolver e publicar o sistema.
- **Base legal:** a analisar.
- **Onde fica:** GitHub; o Claude Code (Anthropic) lê os repositórios para abrir PRs.
- **Prazo:** enquanto existir o repositório.
- **Compartilhamento:** GitHub, Anthropic (não estão na lista da Política como prestadores do desenvolvimento, #104).
- **Fora do Brasil:** sim.
- **Medidas:** um único colaborador; nenhum dado real de paciente no repositório.

## C14. Central RXSync (painel do administrador)

- **Titulares:** o administrador (Jean), as clínicas e seus representantes, e quem pede demonstração (C2).
- **Dados:**
  - do administrador: e-mail (só como nome de usuário), IP e aparelho resumido de cada entrada, tentativa errada,
    saída e edição (registro), senha e código de 6 dígitos só como resumo bcrypt (DEC-062);
  - das clínicas: os mesmos do `cadastro` (sem CPF, CNPJ, tokens ou segredos), uso de mensagens, estado do WhatsApp,
    avisos (categoria, tipo, clínica e, desde a DEC-179, o texto, 90 dias) e falhas de workflow (sem a mensagem de erro);
  - ~~a foto diária só com números~~ (apagada no `sql/290`, DEC-513);
  - aba Clientes (fase 4, DEC-063 a DEC-065; tudo começa desligado): edição dos dados da empresa e da assistente pela
    Central; **CPF, CNPJ, faturamento e IP do aceite só numa tela à parte**, com chave própria (no registro de edições,
    CPF e CNPJ vão mascarados); cópia fixa do registro do aceite (`aceites_registro`: data, IP, versão, aceite do
    acordo de tratamento); o que foi combinado com a clínica (`combinados_comerciais`); pedidos ao Asaas
    (`central_pedidos_asaas`) e foto diária das cobranças (`asaas_fotos`: valor, vencimento, situação); recursos
    liberados (`recursos_liberados`); e-mails à clínica (links, suspensão, cancelamento), sempre para o e-mail do
    cadastro.
  - Nada de paciente: as telas de agregados de pacientes (só contagens e médias) ficam desligadas até a análise jurídica
    (DEC-057; ver pontos jurídicos, 16).
  - **IA da Central** (`sql/061`, workflow 06, DEC-145; ligada desde 23/10/2026): a pergunta do Jean (até 500 letras,
    mascarada) e o que as telas da Central devolvem, já sem o "nunca" (CPF, CNPJ, senhas, chaves, IP, texto das conversas
    do mini teste; e-mails e números de 8 ou mais dígitos mascarados), vão à Anthropic; as propostas guardam
    o antes e o depois com o mesmo filtro. Declarada na Política v18 (DEC-144).
- **Finalidade:** acompanhar e administrar a operação da RXSync; segurança do acesso administrativo (dois fatores e
  registro, Termos, Anexo II, item 7); prova do aceite e do que foi combinado com a clínica (Termos, cláusula 1.3).
- **Base legal:** a analisar (provavelmente execução de contrato e legítimo interesse, art. 7º, V e IX; para o registro
  de acesso, também o Marco Civil, art. 15, se valer, ponto jurídico 11).
- **Onde fica:** Postgres da RXSync (tabelas `central_*`, `pedidos_demonstracao`, `aceites_registro`,
  `combinados_comerciais`, `central_pedidos_asaas`, `asaas_fotos`, `recursos_liberados`, `central_ia_pedidos`, `central_ia_propostas`; `sql/027` a `sql/029` e `sql/061`); o código de 6 dígitos vai só ao e-mail de cadastro da Central (direto pelo workflow 04, que não
  guarda execuções, DEC-186); avisos de entrada e de edição na Central (Avisos).
- **Prazo:** registro 12 meses; avisos e falhas 90 dias; pedidos de demonstração 180 dias; indicadores 25 meses;
  sessões 30 dias depois do fim (workflow 03, DEC-053); pedidos ao Asaas 12 meses; foto do Asaas e liberações saem
  quando a clínica fica com os dados apagados; **cópia do aceite e combinados sem prazo automático** (prova do
  contrato; o prazo, por exemplo o da prescrição, fica para o jurídico); IA da Central: a conversa sai no fim da pergunta
  (no máximo 10 minutos), as propostas e a pergunta no registro ficam 12 meses.
- **Compartilhamento:** Resend (código de entrada e de troca de senha, DEC-186);
  Asaas (os pedidos da Central, pelo workflow 31, com a credencial que já existe); Resend (e-mails à clínica); Anthropic
  (IA da Central, sem o "nunca"; o workflow 06 não guarda execuções).
- **Fora do Brasil:** sim (Resend; o site no GitHub Pages; Anthropic, pela IA da Central).
- **Medidas:** dois fatores; sessão sorteada e guardada só como resumo; bloqueio por tentativas; registro de 12 meses;
  o workflow 04 não guarda execuções; página sem scripts de terceiros; nenhuma tela mostra conversa, nome ou telefone de
  paciente; dados sensíveis da clínica numa tela à parte com chave própria; cópia do aceite protegida por gatilho (não
  muda nem é apagada); a Central nunca chama o Asaas direto (fila).

## C15. ~~Prospecção ativa~~ (deixou de existir em 01/12/2026, DEC-224)

O tratamento acabou em 01/12/2026 (decisão do Jean, DEC-224, #295): os workflows 50 a 54 saíram do n8n, a Central e o site
deixaram de mostrar e de mandar qualquer dado da prospecção (`sql/109`), e a Política v26 deixou de descrevê-la. Os dados
(as tabelas `prosp_*`, com os contatos e as conversas, e as colunas `cadastro.origem_clique` e `cadastro.origem_campanha`)
foram apagados no `sql/112`, sem exportar (como na DEC-221); o teste de balanceamento dela saiu junto. Os contatos saem
também das cópias da Hostinger em até 20 dias depois do Merge do sql/112 (o snapshot do dia vence em 20 dias; as cópias
semanais se renovam em até 2 semanas). O número C15 não é
reaproveitado.

## C16. ~~Demonstração por link~~ (saiu em 13/11/2026, DEC-214)

O tratamento acabou: o `sql/102` apagou as tabelas `demonstracao*` (nada foi guardado, decisão do Jean), o workflow 43
saiu e a Política v23 deixou de descrever a demonstração por link. O número C16 não é reaproveitado.

## C17. Andamento do contato da Maria com quem pediu contato pelo site (DEC-341)

- **Titulares:** quem deixou o contato no site e foi mandado à Maria (o cadastro, o teste ao vivo, o pedido de
  demonstração ou o chat do site).
- **Dados:** o que a Maria conta à RXSync (o `lead.atualizado`): a situação (escreveu, a pessoa respondeu, pediu o link,
  criou a conta de teste ou sem interesse), a hora e o código do lead; nada da conversa. O corpo recebido fica só como
  SHA-256, para conferir o reenvio.
- **Finalidade:** a equipe acompanhar, na Central (Leads), em que ponto está o contato da Maria com cada lead.
- **Base legal (Política diz):** art. 7º, IX (legítimo interesse), Política v37, seções 3 e 5.
- **Onde fica:** a tabela `maria_lead_eventos` (o workflow 48, `sql/182`); a marca da Maria na `leads_marcas`.
- **Prazo:** Política v37 (seção 8): o evento, 90 dias do recebimento; a situação do pedido que resulta dele (a marca
  da Maria), até 12 meses ou até o pedido ser apagado (decisão do Jean de 11/12/2026: a Política diz a verdade, sem
  mudar o sistema). Código: o 03 apaga todo dia (`rx_limpeza_prazos`, `sql/182`), e a própria entrada também; a marca
  da Maria segue as marcas do Jean (`rx_leads_marcas_limpar`, `sql/124`: 12 meses, ou quando o lead some).
- **Teste de balanceamento:** [lead-maria-balanceamento.md](lead-maria-balanceamento.md).
- **Compartilhamento:** nenhum; os dados vêm do servidor da Maria, operado pelo Jean em nome da RXSync.
- **Fora do Brasil:** não.
- **Medidas:** nasceu desligado e ligou pelo `sql/185`, depois da Política v37 (a chave `maria_lead_atualizado`, só
  por SQL num PR); a chave da Maria só em
  SHA-256; só o lead que a RXSync mandou à Maria; o 48 não guarda execuções.

## C18. O CRM dos leads (DEC-485 a DEC-487; ligado com a Política v43)

- **Titulares:** quem pediu contato pelo site, criou conta ou escreveu primeiro no WhatsApp da RXSync. Quem a Maria procurou
  entra desde a Política v43 (DEC-487).
- **Dados:** a etapa, quem cuida, a próxima ação e a data, o que aconteceu (de lista fechada, com a hora), por que se perdeu, o plano provável, o
  preço combinado e a nota curta do Jean. De quem escreveu primeiro, também o nome, a clínica, o WhatsApp, a cidade e a especialidade. Nunca o
  texto da conversa nem dado de paciente.
- **Finalidade:** saber em que ponto está cada contato, quem fala com a pessoa e quando.
- **Base legal:** art. 7º, V (o pedido da pessoa) e IX (acompanhar o contato e procurar a clínica), Política v43, seções 3 e 5.
- **Onde fica:** `crm_leads` e `crm_atividades` (`sql/273`), em São Paulo. O nome de quem veio pelo site não é copiado: fica na fonte. A coluna `chave`
  guarda o telefone (ou o e-mail), para juntar a pessoa, e sai com a linha.
- **Quem saiu do teste sem pagar (DEC-504):** o lead sai junto com os dados da conta, 15 dias depois, e fica só a contagem, sem pessoa. Quem voltou a conversar
  com a RXSync depois de sair fica com o nome e o WhatsApp, sem nada da conta, pelos 6 meses do último contato. Quem pediu para parar, ou para apagar tudo agora, não entra nisso.
- **Prazo:** 6 meses depois do último contato; 90 dias o que a Maria conta de quem veio pelo site; o resto sai com a fonte (o 03,
  `rx_crm_limpar`).
- **"Pare" e "esquecer":** apagam na hora, aqui e na Maria; fica só o código que não deixa ler o número (`rx_crm_esquecer`). Saem também o nome, o e-mail e o
  WhatsApp do pedido de código de quem não criou a conta (`conta_codigos`). O aviso da Maria que
  chega atrasado (até 7 dias) apaga tudo o que é de antes do pedido, com 2 minutos de folga; o que a pessoa mandou depois tem base própria (o pedido novo, art. 7º, V,
  ou o contrato) e fica só com o dono (DEC-530, `sql/307`).
- **Compartilhamento:** nenhum fora da RXSync; a Maria é operada pelo Jean em nome dela, e recebe só códigos, datas e o preço que ela mandou.
- **Fora do Brasil:** não.
- **Teste de balanceamento:** [lead-maria-balanceamento.md](lead-maria-balanceamento.md), a parte do CRM.
