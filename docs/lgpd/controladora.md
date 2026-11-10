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
- **Hostinger:** hospeda n8n, Postgres, Chatwoot, Evolution e Adminer; Brasil (São Paulo, conferido pelo Jean em 22/10/2026,
  #105; Postgres e Adminer sem porta aberta na internet).
- **Telegram:** avisos internos da equipe; fora do Brasil.
- **GitHub:** hospeda o site; fora do Brasil.

---

## C1. Navegação no site

- **Titulares:** visitantes de rxsync.com.br.
- **Dados:** páginas, cliques, rolagem, aparelho, navegador, origem, localização aproximada, identificador de cookie
  (`_ga`); IP e dados técnicos recebidos por GitHub Pages, Google Fonts, unpkg e Tailwind.
- **Finalidade:** entender como o site é usado e melhorar o conteúdo e a contratação.
- **Base legal (Política diz):** legítimo interesse, art. 7º, IX. A analisar: cookies de medição sem aviso de consentimento
  (o `index.html` carrega o Analytics ao abrir a página).
- **Onde fica:** Google Analytics (`G-G5ZS8DRHNM`); registros de acesso do GitHub, do Google Fonts, do unpkg e do
  Tailwind.
- **Prazo:** Política: "conforme a configuração de retenção da ferramenta, em regra de poucos meses". Configuração do
  Analytics: a conferir.
- **Compartilhamento:** Google, GitHub; unpkg e Tailwind não estão na lista da seção 6 (#104).
- **Fora do Brasil:** sim (Google, GitHub, unpkg, Tailwind).
- **Medidas:** nas páginas com link pessoal, o endereço enviado ao Google sai sem o código do link (`onboarding.html`).
  Bibliotecas sem versão fixa (#93).

## C2. Pedido de demonstração (formulário do site)

- **Titulares:** quem pede demonstração (responsável pela clínica).
- **Dados:** nome, clínica, e-mail, WhatsApp, sistema de gestão e plano de interesse.
- **Finalidade:** responder e apresentar a plataforma.
- **Base legal (Política diz):** procedimentos preliminares a pedido do titular, art. 7º, V.
- **Onde fica:** só a tabela `pedidos_demonstracao` (Postgres da RXSync), mostrada na tela Funil da Central RXSync. O
  Telegram (bot de vendas) recebe só "📋 Novo pedido de demonstração, veja na Central › Crescimento", sem nenhum dado
  (DEC-061). O workflow 41 não guarda as execuções que dão certo.
- **Prazo:** Política v9 (seção 8): até 180 dias do pedido. Código: `pedidos_demonstracao` apagada em 180 dias pelo
  workflow 03 (DEC-053). Pedidos antigos que já estavam no chat de Vendas do Telegram: apagados à mão pelo Jean, uma
  vez (PR #115). Execução do 41 que der erro fica no n8n por 7 dias (`EXECUTIONS_DATA_MAX_AGE=168`, #98; Política v18, seção 8).
- **Compartilhamento:** nenhum (o Telegram não recebe dados do pedido).
- **Fora do Brasil:** não, para os dados do pedido (o aviso sem dados passa pelo Telegram).
- **Medidas:** cabeçalho de origem; validação dos campos; no máximo 30 pedidos gravados por hora; aviso no Telegram
  sem dados e antes da gravação (se o banco falhar, o aviso sai e um segundo aviso diz que o pedido não foi guardado).

## C3. E-mails recebidos

- **Titulares:** quem escreve para contato@ ou jean@rxsync.com.br.
- **Dados:** remetente e conteúdo do e-mail.
- **Finalidade:** atendimento.
- **Base legal:** não está na Política como linha própria. A analisar.
- **Onde fica:** Resend (caixa de entrada); workflow 41 manda um resumo ao Telegram; execução do n8n.
- **Prazo:** não definido.
- **Compartilhamento:** Resend, Telegram.
- **Fora do Brasil:** sim (Resend, Telegram).
- **Medidas:** o 41 só segue para as caixas da RXSync e busca o conteúdo no próprio Resend (#71).

## C4. Mini teste da assistente (página inicial)

- **Titulares:** visitantes que fazem o teste.
- **Dados:** especialidade, nome da clínica, nomes de quem atende, WhatsApp, mensagens do teste, consulta de exemplo,
  página de origem e um código derivado do IP.
- **Finalidade:** permitir o teste, falar com a pessoa sobre ele e apresentar a plataforma; o código do IP limita abusos.
- **Base legal (Política diz):** art. 7º, V e IX.
- **Onde fica:** tabela `mini_teste`; Telegram (avisos de início e fim do teste, com os dados preenchidos e o resumo da
  conversa); OpenAI (gera as respostas).
- **Prazo:** Política: 90 dias. Código: o workflow 40 apaga os de mais de 90 dias **quando chega um teste novo**
  ([sistema, ponto 3](../mapa/sistema.md#pontos-de-atenção)).
- **Compartilhamento:** OpenAI, Telegram.
- **Fora do Brasil:** sim (OpenAI, Telegram).
- **Medidas:** limites de 3 testes por WhatsApp, 8 por IP e 300 por dia (DEC-042); o IP é guardado só como código.

## C5. Chat do site

- **Titulares:** visitantes que usam o chat.
- **Dados:** mensagens e o que a pessoa informar; identificador do navegador para manter a conversa.
- **Finalidade:** atender dúvidas sobre a RXSync.
- **Base legal (Política diz):** art. 7º, V.
- **Onde fica:** Chatwoot (`app.rxsync.com.br`).
- **Prazo:** Política: "pelo tempo necessário…; depois, apagamos ou anonimizamos". Código: nenhuma rotina no Chatwoot.
- **Compartilhamento:** nenhum além da hospedagem.
- **Fora do Brasil:** não (se o Chatwoot estiver em São Paulo, a conferir).
- **Medidas:** o `websiteToken` é de widget, público de propósito (#7, item 29).

## C6. Contratação e teste grátis

- **Titulares:** representante da clínica ou profissional que contrata.
- **Dados:** nome, e-mail, WhatsApp, CPF ou CNPJ, razão social, endereço, representante e CPF dele, plano, modalidade;
  aceite dos Termos (data, hora, IP, versão).
- **Finalidade:** identificar o contratante, firmar e executar o contrato, provar o aceite, impedir mais de um teste
  grátis.
- **Base legal (Política diz):** art. 7º, V; art. 7º, VI; art. 7º, IX (fraude e abuso).
- **Onde fica:** tabela `cadastro` (workflow 20); Telegram (aviso de venda); Resend (comprovante); execução do n8n com erro,
  por 7 dias (desde o #185, nenhum workflow grava as que dão certo; #98).
- **Prazo:** Política: durante o contrato e, depois, em regra 5 anos. Código: o `cadastro` **nunca é apagado**
  (`rx_clinica_apagar` apaga o resto e mantém o cadastro). Desde o `sql/065` (DEC-168, decidido sem advogado em
  26/10/2026): 5 anos do fim do contrato ou do teste, o 03 apaga os dados pessoais do cadastro e ficam o código, as
  datas, o plano e o aceite (a cópia fixa em `aceites_registro` é feita antes, se faltar).
- **Compartilhamento:** Asaas (C8), Resend, Telegram; BrasilAPI recebe o CNPJ e o CEP digitados (#104).
- **Fora do Brasil:** sim (Resend, Telegram, BrasilAPI: a conferir).
- **Medidas:** o servidor decide preço e status (DEC-048); CPF/CNPJ com dígito verificador no site; dados no endereço
  da página dos termos (#69).

## C7. Implantação (onboarding) e conexão do WhatsApp

- **Titulares:** representante, responsável técnico, equipe da clínica.
- **Dados:** dados da clínica, horários, serviços e preços, nome e registro no conselho do responsável técnico, número de
  aviso da equipe, usuários do painel, aprovação do responsável técnico.
- **Finalidade:** configurar a assistente e provar a aprovação do conteúdo.
- **Base legal (Política diz):** art. 7º, V e VI.
- **Onde fica:** `cadastro`, `faq`, `grade_horarios` (workflows 21, 22 e 23); Evolution e Chatwoot (instância e caixa de
  entrada).
- **Prazo:** Política: cadastro iniciado e nunca conectado pode ser eliminado em 30 dias; resto como C6. Código:
  `rx_clinica_apagar` depois de 30 dias parado (25) ou 15 dias depois do fim; o cadastro fica (#73).
- **Compartilhamento:** Telegram (avisos); Resend (links).
- **Fora do Brasil:** sim (Telegram, Resend).
- **Medidas:** link com token (fraco, sem validade, #92).

## C8. Cobrança e nota fiscal

- **Titulares:** contratante.
- **Dados:** nome ou razão social, CPF ou CNPJ, e-mail, endereço, telefone, valores, situação dos pagamentos. Sem dados de
  cartão.
- **Finalidade:** cobrar, conciliar, emitir nota, cumprir obrigações fiscais.
- **Base legal (Política diz):** art. 7º, V; art. 7º, II.
- **Onde fica:** Asaas (hoje no **sandbox**, #66); colunas `asaas_*` do `cadastro`.
- **Prazo:** como C6.
- **Compartilhamento:** Asaas; Telegram (resumo do dia, workflow 31).
- **Fora do Brasil:** Asaas no Brasil; Telegram fora.
- **Medidas:** webhook do Asaas com autenticação; valor conferido no "Pago" (PR #10).

## C9. Uso do painel e suporte

- **Titulares:** usuários do painel da clínica (`/painel/` desde a DEC-156): o dono e até 3 pessoas da equipe que ele
  convida (DEC-097 e DEC-115).
- **Dados:** Política v13: e-mail de acesso, resumo da senha (bcrypt), códigos de confirmação (só bcrypt, 10 minutos),
  sessões e aparelhos lembrados (só SHA-256), registro das entradas (entradas, erradas, bloqueios, IP, aparelho e
  navegador), aceite dos Termos v5 ao criar a senha (IP e navegador), ações realizadas, solicitações de suporte, avisos
  operacionais. Código: `painel_*` e `aceites_documentos` (`sql/042`, workflow 29); avisos ao Telegram das alterações
  (DEC-043) e de "criou a senha".
- **Finalidade:** dar acesso seguro ao painel, operar, proteger e dar suporte.
- **Base legal (Política diz):** art. 7º, V; art. 7º, IX.
- **Onde fica:** Postgres (`painel_*`); no aparelho, só a sessão (sessionStorage) e a lembrança (localStorage); Telegram;
  e-mails de código e de aviso (Resend).
- **Prazo:** registro 12 meses; códigos 1 dia depois de vencer; sessões e aparelhos 30 dias depois do fim; e-mail e senha
  até a clínica ter os dados apagados (03 e 29, `rx_painel_limpar`).
- **Compartilhamento:** Telegram, Resend.
- **Fora do Brasil:** sim (Telegram, Resend).
- **Medidas:** e-mail + senha (10 caracteres) + código no e-mail; bloqueio por IP; o 29 não guarda execuções; sessão no
  cabeçalho, nunca no endereço; a clínica vem do banco (`rx_painel_token`), nunca do navegador. Transição: o link antigo
  (`?t=`) vale até a clínica criar a senha (#92).

## C10. Assistente de gestão (plano Gestão Inteligente)

- **Titulares:** o dono ou os números autorizados da clínica.
- **Dados:** os números autorizados e as conversas com o assistente.
- **Finalidade:** dar ao dono o resumo da agenda e ajudar na gestão.
- **Base legal (Política diz):** art. 7º, V.
- **Onde fica:** `cadastro` (`dono_whatsapp`), `uso_mensagens`; memória do próprio workflow 13 (#84); OpenAI (respostas).
- **Prazo:** não definido para as conversas.
- **Compartilhamento:** OpenAI.
- **Fora do Brasil:** sim (OpenAI).
- **Medidas:** só leitura de pacientes (DEC-041); o "pode editar" vem do cadastro, não do pedido (#7, item 4).

## C11. Registro de uso da demonstração (datalog)

- **Titulares:** quem usa a demonstração do projeto Enterprise (o Dr. André, convidados e a equipe).
- **Dados:** usuário escolhido, aparelho, IP, navegador, sessões, telas, toques, escopos salvos, respostas do
  questionário, perguntas digitadas nos chats.
- **Finalidade:** acompanhar o uso da proposta. **Não está na Política** (#99).
- **Base legal:** a analisar.
- **Onde fica:** tabelas `demo_*` no banco de produção (`sql/025`, workflow 42).
- **Prazo:** nenhum.
- **Compartilhamento:** nenhum.
- **Fora do Brasil:** não (conferido em 22/10/2026, #105).
- **Medidas:** leitura só com a chave sorteada no banco; webhooks só aceitam a origem do site (DEC-050).

## C12. Avisos internos da equipe RXSync

- **Titulares:** clínicas e, em falha de aviso de urgência, pacientes (ver operadora, O8).
- **Dados:** nome da clínica, identificador do cliente e o assunto do aviso.
- **Finalidade:** acompanhar clientes, pagamentos, falhas e testes.
- **Base legal:** a analisar (provavelmente a mesma das operações de origem).
- **Onde fica:** Telegram (workflow 02, todos os bots no mesmo chat, #94, seção 5).
- **Prazo:** o do Telegram (sem rotina).
- **Compartilhamento:** Telegram.
- **Fora do Brasil:** sim.
- **Medidas:** os avisos do painel só levam contagens, nunca dados de paciente. Na Central RXSync, cada aviso fica só
  como categoria, tipo e clínica, sem o texto (`central_avisos`, 90 dias, DEC-055).

## C13. Repositórios e ferramentas de desenvolvimento

- **Titulares:** a equipe e quem aparece nos dados de teste (fictícios).
- **Dados:** código, estrutura do banco, dados de teste fictícios, um e-mail pessoal no `sql/005`, e-mail do autor nos
  commits do `rxsync` (público).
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
    avisos (só categoria, tipo e clínica) e falhas de workflow (sem a mensagem de erro);
  - foto diária só com números (`indicadores_dia`);
  - aba Clientes (fase 4, DEC-063 a DEC-065; tudo começa desligado): edição dos dados da empresa e da assistente pela
    Central; **CPF, CNPJ, faturamento e IP do aceite só numa tela à parte**, com chave própria (no registro de edições,
    CPF e CNPJ vão mascarados); cópia fixa do registro do aceite (`aceites_registro`: data, IP, versão, aceite do
    acordo de tratamento); o que foi combinado com a clínica (`combinados_comerciais`); pedidos ao Asaas
    (`central_pedidos_asaas`) e foto diária das cobranças (`asaas_fotos`: valor, vencimento, situação); recursos
    liberados (`recursos_liberados`); e-mails à clínica (links, suspensão, cancelamento), sempre para o e-mail do
    cadastro.
  - Nada de paciente: as telas de agregados de pacientes (só contagens e médias) ficam desligadas até a análise jurídica
    (DEC-057; ver pontos jurídicos, 16).
  - **IA da Central** (`sql/061`, workflow 06, DEC-145; desligada até o J-38): a pergunta do Jean (até 500 letras,
    mascarada) e o que as telas da Central devolvem, já sem o "nunca" (CPF, CNPJ, senhas, chaves, IP, texto das conversas
    da prospecção e do mini teste; e-mails e números de 8 ou mais dígitos mascarados), vão à OpenAI; as propostas guardam
    o antes e o depois com o mesmo filtro. Declarada na Política v18 (DEC-144).
- **Finalidade:** acompanhar e administrar a operação da RXSync; segurança do acesso administrativo (dois fatores e
  registro, Termos, Anexo II, item 7); prova do aceite e do que foi combinado com a clínica (Termos, cláusula 1.3).
- **Base legal:** a analisar (provavelmente execução de contrato e legítimo interesse, art. 7º, V e IX; para o registro
  de acesso, também o Marco Civil, art. 15, se valer, ponto jurídico 11).
- **Onde fica:** Postgres da RXSync (tabelas `central_*`, `pedidos_demonstracao`, `indicadores_dia`, `aceites_registro`,
  `combinados_comerciais`, `central_pedidos_asaas`, `asaas_fotos`, `recursos_liberados`, `central_ia_pedidos`, `central_ia_propostas`; `sql/027` a `sql/029` e `sql/061`); o código de 6 dígitos vai só no chat particular do Jean no Telegram (direto pelo workflow 04, que não
  guarda execuções); avisos de entrada e de edição no Telegram.
- **Prazo:** registro 12 meses; avisos e falhas 90 dias; pedidos de demonstração 180 dias; indicadores 25 meses;
  sessões 30 dias depois do fim (workflow 03, DEC-053); pedidos ao Asaas 12 meses; foto do Asaas e liberações saem
  quando a clínica fica com os dados apagados; **cópia do aceite e combinados sem prazo automático** (prova do
  contrato; o prazo, por exemplo o da prescrição, fica para o jurídico); IA da Central: a conversa sai no fim da pergunta
  (no máximo 10 minutos), as propostas e a pergunta no registro ficam 12 meses.
- **Compartilhamento:** Telegram (código de entrada e de troca de senha; avisos de entrada, bloqueio e edição);
  Asaas (os pedidos da Central, pelo workflow 31, com a credencial que já existe); Resend (e-mails à clínica); OpenAI
  (IA da Central, sem o "nunca"; o workflow 06 não guarda execuções).
- **Fora do Brasil:** sim (Telegram; o site no GitHub Pages; OpenAI, pela IA da Central).
- **Medidas:** dois fatores; sessão sorteada e guardada só como resumo; bloqueio por tentativas; registro de 12 meses;
  o workflow 04 não guarda execuções; página sem scripts de terceiros; nenhuma tela mostra conversa, nome ou telefone de
  paciente; dados sensíveis da clínica numa tela à parte com chave própria; cópia do aceite protegida por gatilho (não
  muda nem é apagada); a Central nunca chama o Asaas direto (fila).

## C15. Prospecção ativa (Marketing)

- **Titulares:** clínicas e profissionais de saúde encontrados no Google Maps (o telefone comercial muitas vezes é o
  celular do profissional) e quem responde às mensagens.
- **Dados:** do Google Maps, pelo SerpApi, só nome do negócio, telefone, cidade, bairro, nicho, nota, nº de avaliações,
  categoria e `place_id` (DEC-077); a conversa pelo WhatsApp (texto), as datas do funil (entregue, lida, respondeu,
  abriu o link, cadastrou, pagou); a classificação de cada conversa sem telefone, nome ou código (DEC-076); o "não
  contatar" só como resumo HMAC do telefone (DEC-073). Números de WhatsApp da própria RXSync (instâncias `prospec-`),
  com o token de cada instância guardado no banco.
- **Finalidade:** oferecer a Plataforma; responder; cumprir o pedido de sair; medir e melhorar a abordagem.
- **Análise sob demanda ("Sugerir melhorias", DEC-098, `sql/043`):** um conjunto de conversas encerradas (no máximo 20)
  vai para a OpenAI só com o texto limpo (nome do negócio, telefones, e-mails, links e o código do contato trocados por
  marcas) e o resultado de cada conversa; nada da sugestão fica guardado. Coberto pela Política v13 (seção 3.1 e
  seção 6). Travado (`prosp_politica_sugestoes = NAO`) até a revisão do balanceamento de 18/10/2026 ser assinada.
- **Base legal:** legítimo interesse (art. 7º, IX, e art. 10), como publicado na Política v10 (15/10/2026), com o teste
  de balanceamento concluído e assinado pelo Jean em 15/10/2026 ([prospeccao-balanceamento.md](prospeccao-balanceamento.md);
  revisão jurídica: não feita). Escopo: empresas e profissionais que atendem com hora marcada. A base de pacientes das
  clínicas nunca é usada (DEC-083).
- **Onde fica:** Postgres da RXSync (tabelas `prosp_*`, `sql/031`, `sql/032` e `sql/034`); WhatsApp (Meta, pelo cliente não oficial Evolution,
  no mesmo servidor e IP das clínicas, DEC-071); OpenAI (respostas da IA e classificação sem telefone nem nome, workflows 52 e 53); Telegram (só códigos).
- **Prazo:** lead sem resposta 90 dias; que respondeu e não fechou 180 dias; que cadastrou ou pediu para sair, 30 dias;
  linha das mensagens sem texto e sem contato e classificações 25 meses; "não contatar" permanente (só o resumo).
  achado e nunca abordado 90 dias; "abordado" (só o resumo, para a regra de outra campanha) 400 dias. Limpeza pelo
  workflow 53; sem a rotina dele em 48 horas, o disparo para (DEC-083).
- **Compartilhamento:** SerpApi (busca), Meta/WhatsApp, OpenAI, Telegram (só códigos).
- **Fora do Brasil:** sim (SerpApi, OpenAI, Meta, Telegram).
- **Medidas:** travas no banco (DEC-072: teto do número, janela, SAIR fixo, frequência, parada automática; DEC-083:
  órgãos públicos em lista fixa, resposta da IA que diz ser pessoa barrada, sinal de vida do 52 e do 53); a Central
  nunca vê instâncias das clínicas; QR só na tela; os workflows 50 a 54 não guardam execuções; avisos só com códigos;
  exportação sem telefone; tudo começa desligado.
- **Situação:** base, motor, Central e Política v10 publicados; `prosp_politica_v10` e `prosp_balanceamento` ligadas
  (`sql/034`). Os workflows 50 a 53 e as chaves da busca, da IA e do disparo continuam desligados: nenhum dado tratado
  ainda. O tratamento começa quando o Jean ligar a busca; o disparo, quando ele ligar pela Central.

## C16. Demonstração por link (DEC-125)

- **Titulares:** médicos e clínicas a quem o Jean manda um link de demonstração, e quem abrir o link na clínica.
- **Dados:** nome da clínica, "Dr./Dra.", nome do médico, especialidade, cidade (opcional), cor, anotação do Jean,
  código do lead da prospecção (opcional); do uso: códigos aleatórios do aparelho e da aba, tipo de aparelho, família do
  navegador, resumo do IP (md5 com sal), telas, toques, perguntas digitadas nos chats de exemplo, escolhas do escopo e o
  texto do "Quero conversar".
- **Finalidade:** mostrar a demonstração com o nome da clínica e saber se ela foi aberta e o que interessou, para o Jean
  continuar a conversa comercial.
- **Base legal:** legítimo interesse (art. 7º, IX); teste de balanceamento em
  [demonstracao-balanceamento.md](demonstracao-balanceamento.md) (aprovado no Merge do `sql/057`).
- **Onde fica:** Postgres da RXSync (tabelas `demonstracao*`, `sql/056`, workflows 43 e 04); Telegram (só a clínica e
  o DEM-N, nunca o médico).
- **Prazo:** o uso, 180 dias depois do último acesso; o link, quando o último acesso e o vencimento passaram de 180 dias
  (workflow 03).
- **Compartilhamento:** Telegram (só a clínica e o número do link).
- **Fora do Brasil:** sim (Telegram).
- **Medidas:** código de 16 letras e limites contra quem tenta adivinhar; link desativado ou vencido não diz de quem é;
  o site recebe só o que aparece na tela; o 43 não guarda execuções; IP só como resumo; chaves desligadas até a
  Política v17 publicada e o teste assinado (`demo_politica_v17`, só por SQL).
- **Situação:** banco e workflows no `sql/056`; a Central (`rxsync` #68), a demonstração e a Política v17 publicadas;
  `demo_politica_v17` ligada no `sql/057`. O tratamento começa quando o Jean ligar a `demo_links` pela Central.
