# Prometido × existe × prova (RASCUNHO)

O que a Política de Privacidade (v18; a v19 desde o PR C da #191; hoje, a v23) e os Termos de Uso (v6; a v7 desde o PR C; hoje, a v8) prometem
sobre dados e segurança, se existe hoje e onde está a prova. O Anexo II, item 12, deixa a clínica pedir essas provas
uma vez por ano. Esta página é a lista da Parte 4 da auditoria de 23/10/2026
([`docs/auditorias/2026-10-23-auditoria-completa.md`](../auditorias/2026-10-23-auditoria-completa.md), #189, N-40),
com o que o PR A (`rxsync` #78) e o PR B da #191 corrigiram. Atualize a linha no mesmo PR que muda a prova.

**27/10/2026 (DEC-167 a DEC-169):** o T-6 (TLS) e o T-7 (OpenAI) viraram prova; o termo de confidencialidade tem
modelo e o registro de que hoje só o Jean trata os dados; o backup, manual na época (DEC-158), é a cada 2 dias (DEC-511); a #101 fechou por decisão do
Jean. O que não dá para provar daqui (os registros de acesso dos servidores) fica anotado como está. Os pontos decididos
sem advogado em 26/10/2026 estão no [`pontos-juridicos.md`](pontos-juridicos.md); rever com um advogado no futuro.

**Legenda:** ✅ existe, com prova no repositório · 🟡 em parte · ❌ não existe · ❓ só dá para conferir fora do
repositório (tarefa do Jean). ★ = linha que não estava na versão anterior desta página (até 23/10/2026).

## 1. Segurança (Anexo II, item 7; Política, seção 10)

| # | Promessa | Onde | Hoje | Prova ou o que falta | Achado / Issue |
|---|---|---|---|---|---|
| 1 | ~~Backup diário, 7 dias~~ | Anexo II 7; Termos 6.5 (até a v6) | ❌ | sem backup diário; promessa retirada na v7 (DEC-151). Desde 26/10/2026, o backup do banco é manual, feito pelo Jean (DEC-158); desde a DEC-511, uma cópia automática a cada 2 dias, com 8 dias de guarda; a Cláusula 6.5 diz que não há cópia diária, e não há | #100 (fechada) |
| 1a | Cópia do servidor inteiro, em regra uma vez por semana; o eliminado sai dela em até 30 dias | Termos 6.5 e 19.3 (v19; a v20 cita também a cópia própria a cada 2 dias, DEC-561); Política 8 (v44; a v48, idem) | ❓ | a DEC-224 e o ADR 0012 do documento Padrões da operação registram as cópias semanais, com duas guardadas; a prova é a lista de cópias no painel da Hostinger (só o Jean vê). As cópias manuais dele também não passam de 30 dias (DEC-494) | — |
| 2 | ~~Cópias de segurança cifradas e fora da produção~~ | Anexo II 7 (até a v6) | ❌ | promessa retirada na v7 (DEC-151); as cópias manuais do Jean (DEC-158) não são prometidas | #100 (fechada) |
| 3 | TLS 1.2 ou superior em todas as conexões externas | Anexo II 7; Política 10 | ✅ | T-6 (SSL Labs, 27/10/2026): nota A nos endereços de então do Chatwoot e da Evolution e no do n8n, só TLS 1.2 e 1.3 (os endereços automáticos da Fase 4 refazem o teste no PR 6 do plano), sem 1.0 nem 1.1; o site é do GitHub Pages (`https`) | T-6 (#168, #101) |
| 4 | Bancos sem exposição à rede pública | Anexo II 7 | ✅ | conferido pelo Jean em 22/10 (#105) | — |
| 5 | Separação lógica por cliente | Anexo II 7; Política 10 | ✅ | a clínica vem sempre da sessão, do token ou da chave conferidos no banco (`rx_painel_token`, `rx_api_autorizar`), nunca do pedido | — |
| 6 | Acesso individualizado (na v7 e na v19, o "menor privilégio" vira o que existe hoje, DEC-151) | Anexo II 7; Política 10 | 🟡 | individual: painel (uma pessoa por e-mail, papéis no banco) e Central (um usuário). **Menor privilégio não:** todos os 33 workflows usam a mesma credencial do Postgres, com acesso a tudo, e a `N8N_API_KEY` dá controle total do n8n | **N-72** |
| 7 | Dois fatores no primeiro acesso administrativo de cada aparelho | Anexo II 7 | ✅ | Central: senha + código no e-mail de cadastro (DEC-186; antes, o mensageiro da DEC-062), aparelho lembrado depois (DEC-109, texto já ajustado na v6); painel: senha + código no e-mail | — |
| 8 | Registro de acessos | Anexo II 7; Política 3 e 10 | 🟡 | Central e painel: 12 meses (prova no código); servidores (n8n, Chatwoot, Dokploy): não dá para provar de fora do servidor, fica anotado como está (DEC-169) | — |
| 9 | ~~Atualização periódica de imagens e dependências~~ | Anexo II 7 (até a v6) | — | promessa retirada na v7 e na v19 (DEC-151) | #101 |
| 10 | Produção separada de testes | Anexo II 7 | ❌ | clínica de teste no banco de produção (DEC-020); as `demo_*` saíram no `sql/107` (DEC-221) | #101 |
| 11 | Termo de confidencialidade | Anexo II 6(vii) | ✅ | **hoje só o Jean trata os dados** (registrado em 27/10/2026, DEC-169); o modelo do termo, para assinar antes do primeiro acesso de qualquer colaborador, está em [`termo-confidencialidade.md`](termo-confidencialidade.md) | — |
| 12 | Token do Reservio e chave do Asaas da clínica cifrados | Anexo II 9.2; painel | 🟡 | cifrados com `chave_integracao`, que está no mesmo banco (fica assim, decisão do Jean de 26/10/2026, DEC-161). Desde o PR B da #191, o 12 não guarda execuções (nem as com erro), e o `verificar.mjs` recusa quem tem a chave e guarda | #94 |
| 13 ★ | Painel: senha de pelo menos 10, código por e-mail a cada aparelho novo, bloqueio por tentativas, e-mail a cada acesso novo, troca de senha ou aparelho bloqueado | Política 10 | ✅ | `sql/042`, `sql/051`; testes `painel_entrada`, `painel_equipe` | — |

## 2. Como operadora (Anexo II) e IA (Política 4 e 5)

| # | Promessa | Onde | Hoje | Prova ou o que falta | Achado / Issue |
|---|---|---|---|---|---|
| 14 | Manter registro das operações de tratamento | Anexo II 6(iii) | ✅ | `docs/lgpd/operadora.md`, revisto no PR B da #191 (N-41) | — |
| 15 | Não usar dados de pacientes para treinar modelos de terceiros | Anexo II 6(ii); Política 4.3 | ✅ | T-7: o Jean conferiu em 26/10/2026 que o compartilhamento para treino está desligado na conta da OpenAI (DEC-169) | T-7 |
| 16 | Ajudar a clínica com pedidos de pacientes em até 5 dias úteis | Anexo II 6(iv) | ✅ | rotina escrita em [`rotinas.md`](rotinas.md), seção 2 (27/10/2026) | pontos jurídicos, 9 |
| 17 | Avisar a clínica em até 24 h de um incidente | Termos 13.4; Anexo II 11 | ✅ | plano curto em [`rotinas.md`](rotinas.md), seção 1 (27/10/2026) | pontos jurídicos, 8 |
| 18 | Tirar identificadores antes de mandar histórico para "base de conhecimento" | Anexo II 8 | ✅ (vazio) | não existe envio de histórico para base de conhecimento; a análise de conversas da prospecção saiu com ela (DEC-224) | — |
| 19 | Expurgar "dados de contexto em bases transitórias" depois do atendimento (na v7: os registros de erro do n8n, 7 dias) | Anexo II 10; Política 8 | ✅ | a única cópia transitória são as execuções do n8n: as que dão certo não ficam (33 de 33, contados em 18/11/2026) e as com erro ficam 7 dias (J-39). A memória do 13 (#84) já está no banco, sem dado de paciente | texto vago: **N-72** |
| 20 | Lista de suboperadores completa; novo suboperador avisado com 30 dias | Anexo II 9 | ✅ (com a v7 e o aviso de 30 dias) | a Política lista todos desde a v18; o Anexo II, desde a v7 diz que o Resend recebe dado de paciente (o CSV das conversas, DEC-131; e e-mails recebidos que podem citar pacientes) | — |
| 21 | Hospedagem no Brasil | Termos 6.2; Política 6 | ✅ | Hostinger, São Paulo, conferido pelo Jean em 22/10 (#105) | — |
| 22 | Assistente se identifica como virtual na primeira mensagem | Política 5; Anexo I 1 | ✅ | prompt do 10 (abre com a frase da clínica e acrescenta "atendimento automatizado e não uma pessoa"; DEC-157) | — |
| 23 | Link da política da clínica na primeira mensagem | Anexo I 1 | 🟡 | só se a clínica preencher `link_privacidade` (opcional) | — |
| 24 | Sem diagnóstico, prescrição nem interpretação de exames | Política 4.3; Termos 8.6 | ✅ | prompt do 10; leitura de documentos só administrativa | — |
| 25 ★ | No Essencial, a assistente não abre anexos e diz que a equipe vai ver | Anexo I 3 | ✅ | 10 "Ler o documento?" (recurso `documentos`) | — |
| 26 ★ | Pausa a pedido; a resposta da equipe na conversa pausa a IA (padrão 2 h) | Termos 8.4, 10.3(iii); Anexo I 1 | ✅ | a Central, "Pausar a pedido da clínica" (`situacao_pausar`; desde a DEC-334 o painel não pausa); 10 "Verificar silêncio humano" | — |
| 27 ★ | Retomada (padrão 3 h), lembretes (padrão 24 e 2 h), cancelamento pelo paciente na hora | Anexo I 1 | ✅ | 10 e 11; painel (padrões) | — |
| 28 ★ | Fila: uma pessoa por vez, 1 hora; documentos até 8 MB; assistente de gestão 60 perguntas/dia | Anexo I 3 | ✅ | 11; 10; 13 `dono_limite_dia` | — |
| 29 ★ | Pesquisa: 1 a cada 30 dias; convite do Google a todos, 1 por ano; nota de 0 a 6 avisa a equipe | Anexo I 3; Política 4.2 | ✅ | 11, 10 "Classificar avaliação" (`nota <= 6`), 14 | — |
| 30 ★ | Relacionamento: dias úteis 9h–18h, limite do dia, 10/dia nas 2 primeiras semanas, 5/hora, só quem já conversou, SAIR | Anexo I 3; Política 4.2; Termos 10.5 | ✅ | 14 (`rx_reservar_envio`, regra do "parar" no 10, 11 e 14) | — |
| 31 ★ | IA da Central nunca recebe CPF, CNPJ, senhas, chaves, dados de pacientes, texto das conversas | Política 3, 5 e 6 | ✅ | `rx_central_ia_fora` e `rx_central_ia_mascarar` (`sql/061`); 8 cenários `06_*` com isca passam | ponto 18 do `central.md` (texto livre) |
| 32 ★ | A IA da Central só sugere: nada muda sem a confirmação de uma pessoa | Política 3 e 5 | ✅ | `proposta_confirmar` pela `rx_central`, com o nível; o 06 nunca executa | — |
| 33 ★ | Asaas da clínica: link sem dado do paciente, só os avisos dos links criados, chave apagada ao desconectar ou no fim | Anexo II 9.2; Política 4.2 e 8 | ✅ | 32 (lista fechada), `rx_pagamento_asaas_*`, `rx_clinica_apagar` | — |

## 3. Prazos de guarda (Política, seção 8; Termos 4.12 e 19)

| # | Dado | Prometido | Hoje | Achado |
|---|---|---|---|---|
| 34 | Teste ao vivo do site | 90 dias, "apagamos automaticamente" | ✅ o 40 a cada teste e o 03 todo dia (`rx_limpeza_prazos`, `sql/062`); cenário `03_mini_teste_90_dias` | — |
| 35 | Pedido de demonstração | 180 dias | ✅ `rx_central_limpar` | — |
| 36 | ~~Chat do site~~ (saiu na Política v38, DEC-288) | — | ✅ o chat do site no Chatwoot saiu; a caixa foi apagada pelo Jean em 12/12/2026 (DEC-358), e os **contatos** dela sem conversa entram na rotina dos contatos antigos, que só conta até o Jean dizer "pode" (chave `chatwoot_contatos_antigos`, DEC-149) | **N-33** |
| 36a | Cadastro iniciado e não concluído (Política v47, DEC-539) | até 12 meses depois da última mudança no cadastro, ou antes, a pedido | ✅ o 03 (`rx_cadastro_parado_doze_meses`, `sql/121`, DEC-259); cenário `35_aceite_whatsapp_sql121_teste` | — |
| 36b | Aviso à Maria (nome, telefone e e-mail do lead à assistente virtual, Política v28) | o corpo sai assim que o aviso termina; a linha, 30 dias depois (a do limite da clínica parada, sem dado pessoal, fica até os dados da clínica saírem, DEC-452) | ✅ o 44 (`rx_maria_saida_lote` e `rx_maria_saida_resultado`, `sql/122`, DEC-260); teste `36_maria_saida_sql122_teste` | — |
| 36c | O que a Maria fez com cada lead (o `lead.atualizado`: só a situação e a hora, sem a conversa; DEC-341) e a marca da Maria na `leads_marcas` ("Em conversa" ou encerrado como "Não quis", com os códigos do pedido) | o evento: 90 dias, todo dia; a marca: 12 meses, ou quando o lead some (decisão do Jean de 11/12/2026: a Política diz a verdade, sem mudar o sistema) | ✅ o 03 (`rx_limpeza_prazos`, `sql/182`; `rx_leads_marcas_limpar`, `sql/124`); teste `48_maria_lead_sql182_teste` | Política v37 (seções 3, 5 e 8; `sql/183`) |
| 37 | ~~Prazos da prospecção~~ | saíram da Política na v26 (DEC-224); os dados saíram no `sql/112` | — | — |
| 38 | ~~Demonstração por link: uso 180 d do último acesso; o link, até 180 d~~ | saiu da Política na v23 (DEC-214) | — | — |
| 39 | ~~Demonstração do projeto sob medida: 90 d do último uso por aparelho; IP resumido~~ | saiu da Política na v25 (DEC-221); as tabelas e a `demo_limpar` saíram no `sql/107` | — | — |
| 40 ★ | Perguntas à IA da Central: 12 meses | Política 8 | ✅ `rx_central_limpar` | — |
| 41 | Cadastro, contratação, aceite e cobrança | durante o contrato + em regra 5 anos | ✅ 5 anos do fim do contrato ou do teste, saem os dados pessoais do `cadastro` e ficam o código, as datas, o plano e o aceite (DEC-168): 03, `rx_cadastro_cinco_anos` (`sql/065`), cenário `03_cadastro_5_anos`. O registro do aceite (`aceites_registro`, `aceites_documentos`) fica como prova | N-71 (#190, fechada) |
| 42 | Teste encerrado sem continuidade | 15 dias, depois eliminados | ✅ `rx_clinica_apagar` pelo 25 e, desde o PR B da #191, os contatos da clínica no Chatwoot (menos os protegidos: telefone de paciente de outra clínica ativa, do dono ou da equipe, DEC-149) | — |
| 43 | Cadastro sem WhatsApp conectado (teste) | pode ser eliminado em 30 dias | ✅ 25 (parado 30 dias) | — |
| 44 | Contrato encerrado: 15 dias só para baixar; conversas a pedido; depois eliminação segura e irreversível | Política 8; Termos 19 | 🟡 painel só baixa e sai (DEC-131), conversas pela Central + 31; eliminação pelo 31 com os contatos do Chatwoot desde o PR B da #191 (menos os protegidos, DEC-149) | — |
| 45 ★ | Pedido de exclusão da conta: não confirmado 12 meses; confirmado 5 anos depois do fim | Política 8 | ✅ `rx_painel_limpar` | — |
| 46 ★ | Pedidos de envio das conversas: 12 meses | Política 8 | ✅ `rx_limpeza_prazos` | — |
| 47 | Pré-consulta: 90 dias depois da consulta | Política 8; Anexo I 3 | ✅ 03 | — |
| 48 | Conversas com pacientes: até o fim do contrato | Política 8; Anexo II 10 | ✅ as caixas e, desde o PR B da #191, os contatos saem (menos os protegidos, DEC-149); os de clínicas que saíram antes, só com o "pode" do Jean | **N-33** (os antigos) |
| 49 | Documentos lidos, pagamento, nota da pesquisa, "não contatar", importações: até o fim do contrato | Política 8 | ✅ `rx_clinica_apagar` | — |
| 50 | Relacionamento: 400 dias | Política 8 | ✅ 03 | — |
| 51 ★ | Cadastro do paciente: até o fim; registro da exclusão a pedido do titular: 5 anos depois do fim | Política 8 | ✅ `rx_limpeza_prazos` | — |
| 52 | Avisos de eventos 30 d; pedidos de envio: texto ao terminar, registro 90 d | Política 8 | ✅ 03 e 28 | — |
| 53 ★ | Entrada do painel: e-mail e senha até o fim; equipe removida 30 d; convite 7 d + 7 d; código 10 min (apagado em 1 d); sessão 8 h / 2 h; aparelho 90 / 30 d; registros 30 d depois do fim | Política 8 | ✅ `rx_painel_limpar` | — |
| 54 | Registro do painel: 12 meses | Política 8 | ✅ | — |
| 55 ★ | Execuções com erro: 7 dias; as que dão certo não ficam | Política 8 | ✅ / ❓ as que dão certo: 33 de 33 no código; as com erro: servidor (J-39, conferida pelo Jean em 22/10) | — |
| 56 | Registros de acesso: prazo do Marco Civil | Política 8 | ✅ (Central e painel, 12 meses) | — |
| 57 | Google Analytics: "em regra de poucos meses" | Política 8 | ❓ configuração da conta do GA; o Jean conferiu em 26/10/2026 ("tudo certo"), sem anotar o prazo exato | T-5 |

## 4. Site, cookies e o que fica no navegador (Política 3 e 9)

| # | Promessa | Hoje | Achado |
|---|---|---|---|
| 58 ★ | Google Analytics só depois de "Aceitar"; "Só os necessários" não carrega nada | ✅ `assets/consentimento.js` | — |
| 59 ★ | Nas páginas com link pessoal, o endereço vai ao Google sem o código | ✅ desde o PR A da #191 (`rxsync` #78); o `?ref=` saiu do site com a prospecção (DEC-224) | — |
| 60 ★ | Chat só carrega no toque ou com `?suporte=1` (desde a DEC-288, o chat da Maria; nenhum script de terceiro) | ✅ | — |
| 61 ★ | Armazenamento do painel: só a sessão (na aba) e a lembrança; nada de e-mail, senha ou paciente | ✅ (teste `painel_entrada`) | — |
| 62 | ~~Armazenamento da demonstração por link~~ | saiu da Política na v23 (DEC-214) | — |
| 63 ★ | Fontes e bibliotecas no próprio site | ✅ (nenhum script de fora em nenhuma página do site, sem exceção desde a DEC-221; o `verificar_site.mjs` confere) | — |
| — | ~~O código do link no `sessionStorage` e o registro do clique~~ | saíram da Política na v26 (DEC-224) | — |

## 5. Avisos internos, Resend e fornecedores (Política 6; Anexo II 9)

Desde 01/11/2026 (DEC-184; Política v20 e Termos v8), o mensageiro antigo dos avisos saiu da lista de fornecedores: os avisos internos
ficam na Central RXSync. As linhas 64 a 66 continuam valendo para os avisos da Central.

| # | Promessa | Hoje | Achado |
|---|---|---|---|
| 64 ★ | Avisos internos sem dados de pacientes (desde a DEC-194, nem quando o aviso de urgência não chega) | ✅ cumprem: 10, 11, 12, 24, 25, 40 (conferidos todos os nós "Notificar"); o 41 manda só o aviso do e-mail recebido e o domínio do remetente desde o #194 (N-34, DEC-154; cenário `41_email_so_o_aviso`); o 01 manda só o tipo do erro desde o PR B da #191 (N-60), e o 13 (erro do assistente do dono) também, desde o pente fino de 25/10/2026 (cenários `13_erro_assistente_*`) | — |
| 65 ★ | Avisos do teste ao vivo: só especialidade, origem e se marcou | ✅ 40 | — |
| 66 | ~~Avisos da prospecção: só códigos~~ | saiu da Política na v26 (DEC-224) | — |
| 67 ★ | Resend: e-mails operacionais, o CSV das conversas e os e-mails recebidos | ✅ na Política e no Anexo II da v7 | — |
| 68 ★ | Anthropic: respostas, teste ao vivo, Central; OpenAI: áudio e leitura | ✅ (08, 40; 10) | — |
| 69 ★ | BrasilAPI, sslip.io, GitHub, Google, Asaas na lista (a SerpApi saiu na v26, DEC-224) | ✅ | — |

## 6. Contrato (Termos)

| # | Promessa | Hoje | Achado |
|---|---|---|---|
| 70 ★ | Preços (4.2, 4.3) | ✅ = tabela `precos` | — |
| 71 ★ | Teste de 7 dias contados do go-live; aviso por e-mail antes do fim; suspensão automática no fim; sem cobrança sem confirmação (4.11) | ✅ 23 (`trial_fim`), 25 | — |
| 72 ★ | Um teste por CPF/CNPJ, e-mail e número (4.13) | 🟡 o 20 só **avisa** (Central › Avisos) quando o CPF/CNPJ já testou; a cláusula diz "pode negar", então não é obrigação | — |
| 73 ★ | Suspensão por atraso: 10 dias do vencimento, com aviso de 5 dias; encerrar com 30 dias (11.7) | ✅ 31 | — |
| 74 ★ | Franquia: aviso aos 80%; limitar só depois de 2 meses e 15 dias de aviso (11.4) | ✅ 10 e Central (`editar_limites`) | — |
| 75 ★ | Cancelamento no painel vale como aviso de 30 dias, com e-mail de confirmação (18.1) | ✅ 29 `conta_exclusao_*` | — |
| 76 ★ | Saída: revoga integrações, desconecta o WhatsApp, inativa credenciais (19.1); conversas e contatos em CSV por 15 dias (19.2) | ✅ 31; CSV pela Central + 31 | — |
| 77 ★ | Aceite dos Termos com data, hora, IP e versão (1.3) | ✅ data e IP pelo servidor; a versão é a vigente no banco (`rx_termos_vigente`, PR B da #191) | — |
| 78 ★ | Termos novos para quem já é cliente: aviso de 30 dias e aceite (20.2, 20.4) | ✅ painel (`termos_estado`, `sql/050`); o e-mail de 30 dias é do Jean | — |
