# Prometido × existe × prova (RASCUNHO)

O que a Política de Privacidade (v18, publicada em 22/10/2026 e vigente em 23/10/2026) e os Termos de Uso (v6, de 20/10/2026) prometem sobre dados e segurança, se existe hoje e onde
está a prova. O Anexo II, item 12, deixa a clínica pedir essas provas uma vez por ano. Conferido no código em
14/10/2026; linhas 6, 7, 8, 27 e 29 revistas em 18/10/2026 (#101); cabeçalho e linhas 6, 9, 12 e 33 revistos em 22/10/2026 (#148); cabeçalho e linhas 1, 2, 4, 7, 10, 11, 25 e 28 revistos em 23/10/2026 (Política v18, #101, #105). "a conferir" = depende de algo fora do repositório
(servidores, contas, contratos).

**Legenda:** ✅ existe, com prova no repositório · 🟡 em parte · ❌ não existe · ❓ a conferir fora do repositório.

## Segurança (Anexo II, item 7; Política, seção 10)

| # | Promessa | Onde | Hoje | Prova ou o que falta | Issue |
|---|---|---|---|---|---|
| 1 | Backup diário das bases, com pelo menos 7 dias | Termos 6.5; Anexo II 7 (a Política v18 não promete mais) | ❓ | Nada no repositório; a cópia diária é só dos workflows | #100 |
| 2 | Cópias de segurança cifradas e fora da produção | Anexo II 7 (a Política v18 não promete mais) | ❓ | Idem | #100 |
| 3 | TLS 1.2 ou superior em todas as conexões externas | Anexo II 7; Política 10 | 🟡 | Todos os endereços usam `https`; versão do TLS a conferir; o n8n depende do DNS do sslip.io, risco aceito pelo Jean (DEC-052) | #90, #104 |
| 4 | Bancos sem exposição à rede pública | Anexo II 7 (a Política v18 não promete mais) | ✅ | Postgres e Adminer sem porta externa no Dokploy, conferido pelo Jean em 22/10/2026 (registro na #105; sem print anexado) | #105 |
| 5 | Separação lógica por cliente | Anexo II 7; Política 10 | ✅ | O cliente vem sempre do token ou da chave, nunca do pedido (workflows 13, 24 e 26; #7, itens 1 e 5; DEC-031) | — |
| 6 | Acesso individualizado e de menor privilégio | Anexo II 7; Política 10 | 🟡 | Painel: entrada por pessoa com e-mail, senha e código (DEC-097, `sql/042`, workflow 29; cada pessoa em `painel_usuarios`). Equipe: o dono convida até 3 pessoas, cada uma com o próprio e-mail e senha, e o banco recusa o que só o dono faz (DEC-115, `sql/051`); o chat do painel usa a sessão de quem conversa (DEC-119). Falta: o fim do link antigo `?t=` (#139). Central: só o Jean, com níveis por ação (DEC-066) | #101 |
| 7 | Dois fatores nos acessos administrativos | Anexo II 7 | 🟡 | 🟡 Central RXSync: a primeira entrada em cada aparelho é senha + código de 6 dígitos no Telegram particular (DEC-062, `sql/028`, workflow 04; na troca de senha o Telegram é um fator só). Desde a DEC-109 (`sql/048`, sem o Face ID), a Central lembra o aparelho e as entradas seguintes nele são por um fator (a lembrança); o nível 3 pede a senha de novo depois de 12 horas. Desde os Termos v6 (DEC-113), o Anexo II, item 7, diz "dois fatores no primeiro acesso administrativo de cada aparelho, que pode ser lembrado por tempo limitado". ✅ Publicação de SQL: token + prova do GitHub de que veio da Action da `main` (DEC-106). ✅ Hostinger e Dokploy: dois fatores ligados, conferido pelo Jean em 22/10/2026 (#105). ❓ GitHub, n8n, Adminer, Chatwoot: a conferir | #101 |
| 8 | Registro de acessos | Anexo II 7; Política 3 e 10 | 🟡 | ✅ Central RXSync: `central_registro`, 12 meses (DEC-053). ✅ Painel do cliente: entradas em `painel_registro` (DEC-097, `sql/042`) e cada ação (`rx_painel_acao`, `sql/045`, #102), 12 meses, limpos pelo 03. ✅ Pedidos recusados no `aplicar-sql` e no `notificar-github`: aviso no Telegram (DEC-106). ❓ Servidores (n8n, Adminer, Dokploy, Chatwoot): a conferir | #101 |
| 9 | Atualização periódica de imagens e dependências | Anexo II 7 | ❌ | Sem rotina escrita para os servidores. No site, as bibliotecas ficam no próprio site, com versão fixa (#93, fechada) | #101 |
| 10 | Produção separada de testes | Anexo II 7 (a Política v18 não promete mais) | 🟡 | Há banco local para simulação (`scripts/simular_workflow.mjs`); mas a clínica de teste e as tabelas da demo estão na produção | #101 |
| 11 | Termo de confidencialidade para quem trabalha com os dados | Anexo II 6(vii) (a Política v18 não promete mais) | ❓ | Sem registro | #101 |
| 12 | Token do Reservio e chave do Asaas da clínica guardados "com criptografia" | aviso no painel; Termos, Anexo II 9.2 | 🟡 | Cifrados com `chave_integracao` (`sql/038`, workflows 12 e 32), mas essa chave está no mesmo banco | #94 |

## Tratamento como operadora (Anexo II)

| # | Promessa | Onde | Hoje | Prova ou o que falta | Issue |
|---|---|---|---|---|---|
| 13 | Manter registro das operações de tratamento | Anexo II 6(iii) | 🟡 | Este rascunho (`docs/lgpd/`) | — |
| 14 | Não usar dados de pacientes para treinar modelos de terceiros | Anexo II 6(ii); Política 4.3 | ❓ | Depende do contrato e da configuração da conta da OpenAI (a conferir) | — |
| 15 | Ajudar a clínica com pedidos de pacientes em até 5 dias úteis | Anexo II 6(iv) | ❌ | Sem rotina escrita para pedido que chegue à RXSync | pontos jurídicos, 9 |
| 16 | Avisar a clínica em até 24 h de um incidente confirmado | Termos 13.4; Anexo II 11; Política 10 | ❌ | Sem plano de incidente escrito | pontos jurídicos, 8 |
| 17 | Remover identificadores antes de usar histórico na base de conhecimento | Anexo II 8 | ❓ | Nenhum código faz isso; a conferir se essa base existe hoje | #101 |
| 18 | Expurgar os dados de contexto em bases transitórias depois do atendimento | Anexo II 10; Política 8 | ❓ | Execuções do n8n: nenhum workflow guarda as que dão certo; as com erro, 7 dias depois do ajuste no servidor (J-39, DEC-134). Memória do 13: a conferir (#84) | #84 |
| 19 | Lista de suboperadores completa; novo suboperador avisado com 30 dias | Anexo II 9 | 🟡 | Faltam fornecedores; Meta sem contrato | #104 |
| 20 | Hospedagem no Brasil | Termos 6.2; Política 6 | ❓ | A conferir serviço por serviço | #105 |

## Prazos de guarda (Política, seção 8)

| # | Dado | Prometido | Hoje | Issue |
|---|---|---|---|---|
| 21 | Respostas da pré-consulta | 90 dias depois da consulta | ✅ workflow 03 | — |
| 22 | Registro das mensagens de relacionamento | 400 dias | ✅ workflow 03 | — |
| 23 | Avisos de eventos / pedidos de envio da API | 30 dias / texto ao terminar e registro em 90 dias | ✅ workflows 03 e 28 | — |
| 24 | Mini teste | 90 dias | 🟡 só quando chega um teste novo | — |
| 25 | Pedido de demonstração e chat do site | pedido: 180 dias; chat: 180 dias depois da última mensagem (Política v18) | ✅ pedido: `pedidos_demonstracao`, apagada em 180 dias pelo 03 (DEC-053); chat: o 03 apaga as conversas da caixa do site 180 dias depois da última mensagem (#185, DEC-134) | — |
| 26 | Cadastro e aceite | durante o contrato + em regra 5 anos | 🟡 nunca é apagado | — |
| 27 | Dados da clínica no fim do teste ou do contrato | eliminados 15 dias depois | ✅ `rx_clinica_apagar` (DEC-038); fica só a prova das exclusões pedidas pelo titular, sem dado pessoal (DEC-105); fora dele: execuções, Telegram, contatos do Chatwoot, backups | #98, #100 |
| 28 | Histórico das conversas e dados no fim do contrato | Política v18, seção 8; cláusula 19.2 | ✅ painel aberto 15 dias só para "Baixar meus dados" (DEC-131, `rxsync` #76); conversas em CSV a pedido, direto ao e-mail do cadastro (Central + 31, DEC-131) | #67 (fechada) |
| 29 | Registros de acesso | "prazo mínimo do Marco Civil" | ✅ Central e painel do cliente: 12 meses (`sql/027`, `sql/042`, `sql/045`); servidores: ver linha 8 | — |
| 30 | Google Analytics | "em regra de poucos meses" | ❓ configuração da conta | — |

## Atendimento ao paciente (Política, seções 4 e 5)

| # | Promessa | Hoje | Prova |
|---|---|---|---|
| 31 | A assistente se identifica como virtual na primeira interação | ✅ | Workflow 10, prompt da primeira resposta ("deixe claro… que você é a assistente virtual da clínica") |
| 32 | O paciente recebe, na primeira mensagem, o link da política de privacidade da clínica | 🟡 | Só se a clínica preencheu `link_privacidade`; o campo é opcional (Anexo IV pede o link à clínica) |
| 33 | A assistente não dá diagnóstico, prescrição nem interpreta exames | ✅ | Regras do prompt do workflow 10 (Termos 6.3); a leitura de documentos extrai só dados administrativos (Anexo I, item 3) |
| 34 | Quem responde SAIR deixa de receber as mensagens de relacionamento | ✅ | DEC-024 |
