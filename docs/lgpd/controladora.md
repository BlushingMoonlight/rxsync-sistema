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
- **Hostinger:** hospeda n8n, Postgres e Chatwoot; Brasil (São Paulo, segundo a Política; a conferir, #105).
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
- **Dados:** nome, clínica, e-mail, WhatsApp e, segundo a Política, sistema de gestão e plano de interesse.
- **Finalidade:** responder e apresentar a plataforma.
- **Base legal (Política diz):** procedimentos preliminares a pedido do titular, art. 7º, V.
- **Onde fica:** não vai para o banco. O workflow 41 manda o pedido ao Telegram (bot de vendas) e a execução do n8n
  guarda uma cópia (o 41 grava as execuções que dão certo, #98).
- **Prazo:** Política: "pelo tempo necessário para responder e acompanhar o contato; depois, apagamos ou anonimizamos".
  Código: **nenhuma rotina**. Fica no Telegram e nas execuções do n8n.
- **Compartilhamento:** Telegram.
- **Fora do Brasil:** sim (Telegram).
- **Medidas:** cabeçalho de origem; validação dos campos.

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
- **Onde fica:** tabela `cadastro` (workflow 20); Telegram (aviso de venda); Resend (comprovante); execução do n8n (o
  20 grava as que dão certo, #98).
- **Prazo:** Política: durante o contrato e, depois, em regra 5 anos. Código: o `cadastro` **nunca é apagado**
  (`rx_clinica_apagar` apaga o resto e mantém o cadastro).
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

- **Titulares:** usuários do painel da clínica.
- **Dados:** Política: "registros de acesso ao painel, ações realizadas, solicitações de suporte, avisos operacionais".
  Código: **não há registro de acesso** (#102). Há avisos ao Telegram das alterações (DEC-043).
- **Finalidade:** operar, proteger e dar suporte.
- **Base legal (Política diz):** art. 7º, V; art. 7º, IX.
- **Onde fica:** Telegram (avisos "Alteração no painel"); execuções do n8n com erro.
- **Prazo:** não definido.
- **Compartilhamento:** Telegram.
- **Fora do Brasil:** sim (Telegram).
- **Medidas:** link do painel (#92); cliente vem sempre do token, nunca do navegador.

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
- **Fora do Brasil:** não (a conferir, #105).
- **Medidas:** leitura só com a chave sorteada no banco; webhooks só aceitam a origem do site (DEC-050).

## C12. Avisos internos da equipe RXSync

- **Titulares:** clínicas e, em falha de aviso de urgência, pacientes (ver operadora, O8).
- **Dados:** nome da clínica, identificador do cliente e o assunto do aviso.
- **Finalidade:** acompanhar clientes, pagamentos, falhas e testes.
- **Base legal:** a analisar (provavelmente a mesma das operações de origem).
- **Onde fica:** Telegram (workflow 02, todos os bots no mesmo chat, #80).
- **Prazo:** o do Telegram (sem rotina).
- **Compartilhamento:** Telegram.
- **Fora do Brasil:** sim.
- **Medidas:** os avisos do painel só levam contagens, nunca dados de paciente.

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
