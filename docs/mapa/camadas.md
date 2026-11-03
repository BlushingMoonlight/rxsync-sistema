# Camadas da RXSync (para o pente fino)

Tudo o que forma a RXSync separado por **onde mora** (a camada), para o pente fino ser feito uma camada por vez. Cada
peça diz de que pacote do [pacotes.md](pacotes.md) ela é. Esta página é só o mapa: não aponta problema e não muda
nada. Os prompts do pente fino de cada camada estão em [`docs/pente-fino/`](../pente-fino/LEIA-ME.md).

**Conferido em 02/11/2026** com o banco-modelo dos cenários (`node scripts/rodar_cenarios.mjs --modelo`), a pasta
`n8n/`, os arquivos do `rxsync` e os scripts daqui. **Fora do escopo** (DEC-153): o workflow 42, as 5 tabelas `demo_*`,
as 8 funções `demo_*` e a pasta `demo/drandrepontes/` do site.

## Resumo

| # | Camada | O que entra | Totais | Teste automático |
| --- | --- | --- | --- | --- |
| 1 | n8n | os workflows inteiros: lógica, nós, ligações, credenciais pelo nome, tratamento de erro, horários | 33 workflows, 1114 nós | 850 cenários do simulador (todos os workflows têm ao menos 1) |
| 2 | Banco (Postgres) | os SQL, tabelas, funções, gatilhos e prazos de limpeza | 90 SQL + 11 do histórico + 1 de instalação; 109 tabelas; 449 funções; 13 gatilhos; 28 prazos | 17 testes de SQL, a reaplicação do último SQL e o `verificar.mjs` |
| 3 | Interface | site público, painel da clínica, Central e demonstração | 30 páginas + 6 guias montados; 45 telas do painel (43 rotas, a entrada e o chat); 17 telas da Central; 5 páginas da demonstração | 55 scripts do `rxsync` (testes de tela, CSP e o `verificar_site.mjs`) |
| 4 | Textos que saem para as pessoas | e-mails, mensagens do WhatsApp ao paciente e à clínica, avisos internos e notificações, os prompts que geram texto | 27 nós de e-mail em 13 workflows + 12 SQL com a moldura; 31 nós de mensagem no WhatsApp (24 pelo Chatwoot, 7 pela Evolution); 83 chamadas de aviso interno; 5 prompts de IA | os cenários conferem trechos; 2 testes de e-mail; o `verificar.mjs` (moldura, destino, caminhos, frases do CFM) |
| 5 | GitHub e automações | Actions, scripts, verificadores, simulador, modelos | 6 Actions (5 aqui, 1 no site com 3 trabalhos); 19 scripts aqui e 55 no site; 850 cenários e 35 SQL de cenário; 2 modelos de PR e 1 de Issue | `testar_publicacao`, `testar_assinaturas`, `vapid_teste`, `trava_email_teste` |
| 6 | Serviços de fora e configurações | Evolution, Chatwoot, Asaas (RXSync e o das clínicas), Resend, OpenAI, SerpAPI, Reservio, Google, BrasilAPI, GitHub, servidor (Hostinger e Dokploy), domínio e DNS | 14 serviços; 9 credenciais do n8n pelo nome; os lugares fora do código que guardam o endereço do n8n | nenhum (o simulador finge os serviços); o resto é a lista de conferência do Jean |
| 7 | Documentos | Termos, Política, mapa, decisões, catálogo, LGPD, inventário e os CLAUDE.md | 8 versões dos Termos; a Política (v21); 19 páginas do mapa; 192 decisões; 10 documentos da LGPD; 4 do front; 13 auditorias | o `verificar.mjs` e o `verificar_site.mjs` conferem caminhos, nomes, versões e números de achado; o resto é leitura |
| 8 | Limpeza e organização | atravessa as outras: remove o que não tem uso (com prova) e arruma só a superfície (documentos, índices, README, CLAUDE.md, Issues e etiquetas) | nenhuma peça nova; os candidatos estão abaixo e na seção "Peças mortas ou sem uso" do [pacotes.md](pacotes.md) | os testes de todas as camadas, rodados antes e depois de cada remoção |

**Ordem sugerida do pente fino:** 2 Banco → 1 n8n → 4 Textos → 3 Interface → 6 Serviços de fora → 5 GitHub → 7 Documentos
→ 8 Limpeza e organização (a última).
O banco vem primeiro porque é onde fica a regra de dinheiro, de agenda e de prazo que os workflows chamam; os
documentos vêm depois porque são conferidos contra o código já revisado; a limpeza fecha a fila, porque só sai o que as
outras camadas mostraram que não tem uso.

## 1. n8n

**33 workflows, 1114 nós**, todos ligados, todos com o tratamento de erro apontando para o 01 (menos o próprio 01).
Credenciais (pelo nome, como estão nos nós): `Postgres RXSync` (260 nós), `Evolution API` (116; é também a senha do
`/notificar`), `Chatwoot - Bot Assistente RXSync` (35), `Resend` (27), `Asaas Sandbox` (25), `OpenAI account` (14),
`Chatwoot - Admin` (9), `Asaas webhook` (1) e `SerpAPI account` (1).

| Nº | Nome | Nós | Gatilhos (webhook e horário) | Credenciais | Pacote | Cenários |
| --- | --- | --- | --- | --- | --- | --- |
| 00 | Sistema - Aplicar SQL (GitHub) | 19 | /aplicar-sql | Postgres RXSync, Evolution API | P17 | 9 |
| 01 | Sistema - Alerta de erro | 7 | falha de qualquer workflow | Postgres RXSync, Resend, Evolution API | P17 | 5 |
| 02 | Sistema - Avisos | 16 | /notificar; /notificar-github; a cada 1 h | Evolution API, Postgres RXSync, Resend | P17 | 13 |
| 03 | Sistema - Limpeza de dados | 20 | cron 13 3 * * * | Postgres RXSync, Evolution API | P19 | 12 |
| 04 | Sistema - Central do administrador | 32 | /central | Postgres RXSync, Resend, Evolution API | P13 | 184 |
| 05 | Sistema - Coleta da central | 15 | cron 50 23 * * *; a cada 10 min; /central-github | Postgres RXSync, Evolution API | P13 | 2 |
| 06 | Sistema - Assistente da Central | 23 | chamado por outro workflow | Postgres RXSync, OpenAI account | P13 | 9 |
| 10 | Atendimento - IA de atendimento | 132 | /chatwoot; /acionar-equipe; /avaliacao | Chatwoot - Bot Assistente RXSync, Postgres RXSync, OpenAI account, Evolution API | P03 | 69 |
| 11 | Atendimento - Lembretes e fila de espera | 36 | a cada 10 min | Postgres RXSync, Chatwoot - Bot Assistente RXSync, Evolution API | P07 | 4 |
| 12 | Atendimento - Integração de agenda | 33 | /integracao-agenda; a cada 2 min; /agenda-reservio; chamado por outro workflow | Postgres RXSync, Evolution API | P05 | 58 |
| 13 | Atendimento - Assistente do dono | 61 | /assistente-dono; a cada 15 min; chamado por outro workflow | Postgres RXSync, OpenAI account, Chatwoot - Bot Assistente RXSync, Evolution API | P10 | 23 |
| 14 | Atendimento - Relacionamento | 23 | a cada 10 min | Postgres RXSync, Chatwoot - Bot Assistente RXSync | P07 | 3 |
| 20 | Clientes - Cadastro | 21 | /cadastro | Postgres RXSync, Resend, Evolution API | P01 | 16 |
| 21 | Clientes - Liberar onboarding | 9 | a cada 10 min | Postgres RXSync, Evolution API, Resend | P02 | 1 |
| 22 | Clientes - Receber onboarding | 24 | /onboarding | Postgres RXSync, Evolution API, Resend | P02 | 6 |
| 23 | Clientes - Conexão e go-live | 71 | /conectar; a cada 1 min; a cada 10 min; ? | Postgres RXSync, Evolution API, Chatwoot - Admin, Resend | P02 | 16 |
| 24 | Clientes - Painel do cliente | 96 | /autoedicao | Postgres RXSync, Resend, Evolution API, Chatwoot - Bot Assistente RXSync, Asaas Sandbox | P09 | 127 |
| 25 | Clientes - Controle do teste grátis | 58 | a cada 1 h | Postgres RXSync, Resend, Evolution API, Chatwoot - Admin, Asaas Sandbox | P12 | 19 |
| 26 | Clientes - API para extensões | 17 | /api | Postgres RXSync | P16 | 5 |
| 27 | Clientes - Avisos de eventos | 12 | a cada 1 min; /avisos-teste | Postgres RXSync, Evolution API | P16 | 2 |
| 28 | Clientes - Envio de mensagens | 18 | a cada 1 min | Postgres RXSync, Chatwoot - Bot Assistente RXSync, Chatwoot - Admin | P16 | 2 |
| 29 | Clientes - Entrada do painel | 15 | /painel-entrada | Postgres RXSync, Resend, Evolution API | P09 | 65 |
| 30 | Financeiro - Cobrança Asaas | 71 | a cada 15 min; /cobrar-agora; /link-pagamento; /asaas | Postgres RXSync, Asaas Sandbox, Resend, Evolution API, Asaas webhook | P11 | 20 |
| 31 | Financeiro - Gestão de assinantes | 81 | cron 10 8 * * *; a cada 15 min | Postgres RXSync, Asaas Sandbox, Resend, Evolution API, Chatwoot - Admin | P11 | 22 |
| 32 | Financeiro - Pagamento das consultas | 33 | /pagamento-clinica; chamado por outro workflow; /asaas-clinica; a cada 15 min | Postgres RXSync, Evolution API | P08 | 24 |
| 40 | Site - Mini teste | 31 | /mini-teste-iniciar; /mini-teste-mensagem | Postgres RXSync, Evolution API, OpenAI account | P01 | 3 |
| 41 | Site - E-mail e formulário | 28 | /email-recebido; /formulario-site; /formulario-avx | Resend, Evolution API, Postgres RXSync | P01 | 15 |
| 43 | Site - Demonstração por link | 12 | /demonstracao | Postgres RXSync, Evolution API | P15 | 18 |
| 50 | Marketing - Busca de leads | 9 | a cada 30 s | Postgres RXSync, SerpAPI account | P14 | 17 |
| 51 | Marketing - Disparo | 12 | a cada 2 min | Postgres RXSync | P14 | 22 |
| 52 | Marketing - Respostas e IA | 32 | /prospeccao-whatsapp; a cada 15 min; /prospeccao-clique; chamado por outro workflow | Postgres RXSync, OpenAI account | P14 | 33 |
| 53 | Marketing - Rotinas e medição | 17 | a cada 15 min; cron 40 3 * * *; chamado por outro workflow | Postgres RXSync, OpenAI account | P14 | 13 |
| 54 | Marketing - Números de WhatsApp | 30 | chamado por outro workflow; a cada 5 min | Postgres RXSync, Evolution API | P14 | 11 |

**Teste:** cada workflow tem cenários no simulador (`scripts/cenarios/NN_*.json`, `node scripts/rodar_cenarios.mjs NN`), que
rodam o workflow de verdade com os serviços de fora fingidos. **Sem teste:** o comportamento contra os serviços de verdade
(Evolution, Chatwoot, Asaas, OpenAI, SerpAPI, Reservio, Resend); os horários rodando no relógio de verdade; as
execuções guardadas no n8n (7 dias). Mapa: [sistema](sistema.md), [atendimento](atendimento.md),
[clientes](clientes.md), [financeiro](financeiro.md), [site](site.md), [marketing](marketing.md), [central](central.md).

## 2. Banco (Postgres)

### Os SQL (90 + 11 do histórico + 1 de instalação)

`instalacao/preparar_banco.sql`; `sql/historico/`: `01_agendamentos.sql`, `02_grade_horarios.sql`, `03_fila_espera.sql`, `04_uso_mensagens.sql`, `05_assistente_dono.sql`, `06_documentos_recebidos.sql`, `07_pesquisa_satisfacao.sql`, `08_mini_teste.sql`, `09_integracao_agenda.sql`, `10_feriados.sql`, `11_cadastro_faq_nichos.sql`.

`sql/`: `001_teste_publicacao.sql`, `002_padronizar_funcoes_e_limpar_apostrofos.sql`, `003_limpar_apostrofos_de_novo.sql`, `004_indices_tokens.sql`, `005_clinica_teste_interna.sql`, `006_liga_desliga_funcoes.sql`, `007_pacientes.sql`, `008_reconhecer_e_backfill.sql`, `009_empilhamento.sql`, `010_medicos.sql`, `011_grade_medicos_copia.sql`, `012_regras_agenda_medicos.sql`, `013_tipo_consulta_agendamentos.sql`, `014_paciente_consultas_painel.sql`, `015_fila_vaga_tipo.sql`, `016_fila_preferencia_medico.sql`, `017_preconsulta.sql`, `018_preconsulta_indice.sql`, `019_api_extensoes.sql`, `020_relacionamento.sql`, `021_avisos_eventos.sql`, `022_envio_mensagens.sql`, `023_reservio_pacientes.sql`, `024_avisos_internos_dia.sql`, `025_demo_datalog.sql`, `026_pacientes_cadastro.sql`, `027_central.sql`, `028_central_entrada_telegram.sql`, `029_central_clientes.sql`, `030_central_niveis.sql`, `031_prospeccao_base.sql`, `032_prospeccao_motor.sql`, `033_prospeccao_custos_inicio.sql`, `034_prospeccao_politica_v10.sql`, `035_prospeccao_ligada.sql`, `036_prospeccao_publicos.sql`, `037_link_pagamento.sql`, `038_asaas_clinica.sql`, `039_importar_agenda.sql`, `040_conexao_prazo.sql`, `041_central_faceid_e_prompt.sql`, `042_painel_entrada.sql`, `043_prospeccao_sugestoes.sql`, `044_link_pagamento_equipe.sql`, `045_lote_issues_cadastro_cobranca_painel.sql`, `046_plano_precos_estado.sql`, `047_lote_medicos_remarcar_exclusoes.sql`, `048_central_lembrar_aparelho.sql`, `049_prospeccao_implantacao_prompt.sql`, `050_termos_v6_aceite_painel.sql`, `051_pacote_final_conta_equipe_reservio.sql`, `052_chatwoot_assinatura_chat_equipe.sql`, `053_financeiro_clinica_que_volta.sql`, `054_ia_agenda_regras.sql`, `055_busca_30_segundos.sql`, `056_demonstracoes_por_link.sql`, `057_demonstracao_politica_v17.sql`, `058_prospeccao_sair_e_saude.sql`, `059_dados_pessoais_e_prazos.sql`, `060_clientes_e_painel.sql`, `061_ia_central_e_metricas.sql`, `062_pr_b_auditoria.sql`, `063_termos_v7.sql`, `064_emails_visual.sql`, `065_painel_endereco_e_cadastro_5_anos.sql`, `066_agenda_desfazer.sql`, `067_precisam_de_voce.sql`, `068_teste_gratis_jornada.sql`, `069_paciente_excluir_chamados.sql`, `070_resend_sem_segredo_sem_aviso.sql`, `071_central_pedido_ajuda.sql`, `072_feriados_uma_chave.sql`, `073_origem_clique.sql`, `074_chamado_resposta_equipe.sql`, `075_chegou_faltou_motivo.sql`, `076_faq_painel.sql`, `077_conversa_da_consulta.sql`, `078_reservio_servicos.sql`, `079_caminhos_de_toque.sql`, `080_ia_formato_e_lugares.sql`, `081_onboarding_listas_e_tour.sql`, `082_avisos_notificacoes_e_app.sql`, `083_implantacao_completa_e_termos_v8.sql`, `084_cobranca_pix_fora_do_asaas.sql`, `085_busca_pagina_e_telefone_fixo.sql`, `086_excluir_e_marcar_clinica.sql`, `087_ia_lugares_arvore_nova.sql`, `088_estorno_pagamento_duplicado.sql`, `089_prospeccao_numeros_autorizados.sql`, `090_assistente_central_sem_excluir_clinica.sql`.

Cada SQL é de quem o escreveu; o pacote de cada tabela e de cada função está abaixo.

### As tabelas (109, pelo pacote dono)

| Pacote | Tabelas |
| --- | --- |
| P01 Site e contratação | `cadastro`, `mini_teste`, `avisos_internos_dia`, `pedidos_demonstracao` |
| P02 Onboarding e WhatsApp | `faq` |
| P03 Atendimento pela IA | `nichos`, `documentos_recebidos`, `atendimento_chamados`, `uso_mensagens` |
| P04 Agenda | `agendamentos`, `grade_horarios`, `feriados_regras`, `feriados_config`, `medicos`, `tipos_consulta`, `grade_medicos`, `funcoes_medico`, `perguntas_preconsulta`, `respostas_preconsulta`, `importacoes_agenda` |
| P05 Reservio e link | `integracoes_agenda`, `integracao_pendencias` |
| P06 Pacientes | `pacientes`, `pacientes_juntados`, `importacoes_pacientes` |
| P07 Lembretes | `fila_espera`, `relacionamento_envios`, `clinica_ultimo_envio` |
| P08 Pagamento das consultas | `integracoes_pagamento`, `pagamentos_consulta`, `pagamentos_reservas` |
| P09 Painel | `painel_usuarios`, `painel_desafios`, `painel_sessoes`, `painel_aparelhos`, `painel_registro`, `painel_codigos`, `painel_reenvios`, `painel_push`, `aceites_documentos` |
| P11 Cobrança da RXSync | `precos`, `asaas_eventos_vistos`, `asaas_fotos` |
| P12 Teste e fim de contrato | `conversas_envios` |
| P13 Central | `central_acesso`, `central_desafios`, `central_sessoes`, `central_registro`, `central_config`, `central_lembrancas`, `central_aparelhos`, `central_recuperacao`, `central_push`, `central_ia_pedidos`, `central_ia_propostas`, `central_whatsapp`, `central_github`, `indicadores_dia`, `recursos_liberados`, `aceites_registro`, `combinados_comerciais`, `central_pedidos_asaas` |
| P14 Prospecção | `prosp_abordados`, `prosp_ajustes`, `prosp_anotacoes`, `prosp_anuncios`, `prosp_avisos`, `prosp_buscas`, `prosp_campanhas`, `prosp_classificacoes`, `prosp_conjuntos`, `prosp_contatos`, `prosp_custos`, `prosp_indicadores_dia`, `prosp_leads`, `prosp_mensagens`, `prosp_nao_contatar`, `prosp_numeros`, `prosp_numeros_pedidos`, `prosp_numeros_segredos`, `prosp_prompts`, `prosp_publico_contatos`, `prosp_publicos`, `prosp_regras`, `prosp_regras_disparos`, `prosp_relatorios`, `prosp_simulacoes`, `prosp_sinais`, `prosp_sugestoes_pedidos`, `prosp_versoes` |
| P15 Demonstrações | `demonstracoes`, `demonstracao_visitas`, `demonstracao_eventos`, `demonstracao_escopo`, `demonstracao_envios` |
| P16 API Enterprise | `api_chaves`, `api_uso`, `api_envios`, `avisos_destinos`, `avisos_saida`, `avisos_teste_recebidos` |
| P17 Sistema | `config_segredos`, `deploy_sql`, `conferencias_sql`, `estado_workflows`, `central_avisos`, `central_falhas` |
| P19 LGPD | `pacientes_exclusoes`, `conta_exclusoes` |

### As funções (449, pelo pacote dono)

A lista sai do banco-modelo (`select proname from pg_proc where pronamespace = 'public'::regnamespace`, sem as do
`pgcrypto`). Funções com o mesmo nome e argumentos diferentes contam uma vez por versão. O que cada uma faz está no
[banco](banco.md), seção 9.

| Pacote | Quantas | Funções |
| --- | --- | --- |
| P01 Site e contratação | 8 | `rx_cadastro_novo`, `rx_mini_teste_criar`, `rx_mini_teste_reservar`, `rx_planilha_atualizar`, `rx_planilha_inserir`, `rx_resend_assinatura`, `rx_tabela_atualizar`, `rx_texto` |
| P02 Onboarding e WhatsApp | 6 | `rx_conexao_achar`, `rx_conexao_pedir`, `rx_conexao_prazo`, `rx_onboarding_preparar`, `rx_tabela_inserir`, `rx_token_28` |
| P03 Atendimento pela IA | 11 | `rx_cadastro_pausa_limpar`, `rx_chamado_registrar`, `rx_chamado_resolver`, `rx_chamado_respondido`, `rx_chamados_painel`, `rx_chatwoot_assinatura`, `rx_faq_painel`, `rx_faq_salvar`, `rx_json_seguro`, `rx_pausa_minutos`, `rx_retomada_reservar` |
| P04 Agenda | 13 | `feriado_nome`, `pascoa`, `rx_agenda_cancelamento_desfazer`, `rx_agenda_importacao_desfazer`, `rx_agenda_importacoes`, `rx_agenda_importar`, `rx_agenda_regras`, `rx_agenda_remarcar`, `rx_medico_agenda`, `rx_modo_medicos`, `rx_na_grade`, `rx_ocupado`, `rx_ts_ou_nulo` |
| P05 Reservio e link | 7 | `rx_agenda_ligar_reserva`, `rx_integracao_negocio_unico`, `rx_integracao_pendencia_resolver`, `rx_integracao_pendencias`, `rx_paciente_achar_criar`, `rx_reservio_estado`, `rx_reservio_info` |
| P06 Pacientes | 10 | `rx_data_segura`, `rx_importacao_desfazer`, `rx_marcar_conversou`, `rx_novo_paciente_id`, `rx_paciente_importar`, `rx_paciente_juntar`, `rx_paciente_painel`, `rx_tel_chave`, `rx_tel_conversou_em`, `rx_texto_busca` |
| P07 Lembretes | 1 | `rx_lembrete_falhou` |
| P08 Pagamento das consultas | 24 | `rx_agenda_pago`, `rx_link_https`, `rx_pagamento_a_enviar`, `rx_pagamento_asaas_ambiente`, `rx_pagamento_asaas_aviso`, `rx_pagamento_asaas_conectar`, `rx_pagamento_asaas_confirmar`, `rx_pagamento_asaas_desativados`, `rx_pagamento_asaas_desconectar`, `rx_pagamento_asaas_erro`, `rx_pagamento_asaas_links`, `rx_pagamento_asaas_painel`, `rx_pagamento_asaas_preparar`, `rx_pagamento_asaas_rotina`, `rx_pagamento_asaas_situacao`, `rx_pagamento_dados`, `rx_pagamento_equipe`, `rx_pagamento_equipe_marcar`, `rx_pagamento_equipe_soltar`, `rx_pagamento_herdar`, `rx_pagamento_link`, `rx_pagamento_mensagem`, `rx_pagamento_reservar`, `rx_valor_dinheiro` |
| P09 Painel | 43 | `rx_aceite_documento_imutavel`, `rx_painel`, `rx_painel_aberto`, `rx_painel_abrir_sessao`, `rx_painel_acao`, `rx_painel_acao_nivel`, `rx_painel_acessos`, `rx_painel_bloqueado_ate`, `rx_painel_cadastro_gravar`, `rx_painel_campo_norm`, `rx_painel_campos_so_dono`, `rx_painel_cliente`, `rx_painel_conta_presa`, `rx_painel_dono`, `rx_painel_envio`, `rx_painel_equipe_convidar`, `rx_painel_equipe_listar`, `rx_painel_equipe_remover`, `rx_painel_equipe_situacao`, `rx_painel_errou`, `rx_painel_lembrar`, `rx_painel_limpar`, `rx_painel_mascarar`, `rx_painel_nome`, `rx_painel_novo_codigo`, `rx_painel_papel`, `rx_painel_pausa`, `rx_painel_pessoa`, `rx_painel_pode`, `rx_painel_preparar`, `rx_painel_push`, `rx_painel_reenvio`, `rx_painel_registrar`, `rx_painel_resposta_bloqueio`, `rx_painel_sessao_cliente`, `rx_painel_so_baixar`, `rx_painel_termos`, `rx_painel_token`, `rx_painel_tour`, `rx_termos_v7_data`, `rx_termos_v8_data`, `rx_termos_vigente`, `rx_termos_vigente_v7` |
| P10 Assistente de gestão | 6 | `rx_cadastro_painel_aberto`, `rx_cadastro_sem_token`, `rx_painel_codigo_conferir`, `rx_painel_codigo_criar`, `rx_painel_codigo_limite`, `rx_painel_codigo_usar` |
| P11 Cobrança da RXSync | 18 | `rx_asaas_api`, `rx_asaas_evento_visto`, `rx_asaas_foto_gravar`, `rx_asaas_id_ok`, `rx_asaas_pedido_criar`, `rx_asaas_pedido_resultado`, `rx_asaas_pedidos_pegar`, `rx_cadastro_campos_contrato`, `rx_cadastro_plano_desce`, `rx_cobrar_agora_pode`, `rx_contratacao_chave_nova`, `rx_contratacao_link`, `rx_plano`, `rx_plano_enterprise`, `rx_plano_essencial`, `rx_preco_oficial`, `rx_precos`, `rx_taxa_implantacao` |
| P12 Teste e fim de contrato | 10 | `rx_central_conversas_enviar`, `rx_contrato_parado_encerrar`, `rx_conversas_pegar`, `rx_conversas_resultado`, `rx_teste_jornada`, `rx_teste_jornada_marcar`, `rx_teste_libera`, `rx_teste_nao_inclui`, `rx_teste_novo`, `rx_teste_numeros` |
| P13 Central | 107 | `rx_aceite_imutavel`, `rx_base32`, `rx_central`, `rx_central_abrir_sessao`, `rx_central_aparelho_chave`, `rx_central_aparelhos_desativar`, `rx_central_aparelhos_lista`, `rx_central_bloqueado_ate`, `rx_central_campos`, `rx_central_cfg`, `rx_central_cliente`, `rx_central_clinicas`, `rx_central_codigo_conferir`, `rx_central_codigo_email`, `rx_central_conferir_nivel`, `rx_central_desfaziveis`, `rx_central_dia`, `rx_central_editar`, `rx_central_envio`, `rx_central_errou`, `rx_central_extra`, `rx_central_faceid_desafio`, `rx_central_faceid_falta`, `rx_central_faceid_gastar`, `rx_central_faceid_rp`, `rx_central_ficha_completa`, `rx_central_ficha_sensivel`, `rx_central_foto_dia`, `rx_central_funil_dias`, `rx_central_github_gravar`, `rx_central_hoje`, `rx_central_ia`, `rx_central_ia_acoes`, `rx_central_ia_antes`, `rx_central_ia_chaves`, `rx_central_ia_ferramentas`, `rx_central_ia_fim`, `rx_central_ia_fora`, `rx_central_ia_leituras`, `rx_central_ia_ler`, `rx_central_ia_limite`, `rx_central_ia_limpar`, `rx_central_ia_mascarar`, `rx_central_ia_modelo`, `rx_central_ia_passo`, `rx_central_ia_pegar`, `rx_central_ia_prompt`, `rx_central_ia_propor`, `rx_central_leituras`, `rx_central_lembrar`, `rx_central_limite_campo`, `rx_central_linha_tempo`, `rx_central_mascara`, `rx_central_metricas`, `rx_central_msg_codigo`, `rx_central_nav`, `rx_central_niveis`, `rx_central_nivel`, `rx_central_nome`, `rx_central_novo_codigo`, `rx_central_origem_grupo`, `rx_central_pagante`, `rx_central_pedido_conferir`, `rx_central_pedido_gravar`, `rx_central_pode_limitar`, `rx_central_preparar`, `rx_central_quando`, `rx_central_recuperacao_usar`, `rx_central_registrar`, `rx_central_reiniciar`, `rx_central_resposta_bloqueio`, `rx_central_retomar`, `rx_central_senha_limite`, `rx_central_senha_recente`, `rx_central_sessao`, `rx_central_sha`, `rx_central_sorteio`, `rx_central_tela_agregados`, `rx_central_tela_avisos`, `rx_central_tela_chaves_api`, `rx_central_tela_cliente`, `rx_central_tela_clientes`, `rx_central_tela_dinheiro`, `rx_central_tela_funil`, `rx_central_tela_funil_completo`, `rx_central_tela_inicio`, `rx_central_tela_registro`, `rx_central_tela_sessoes`, `rx_central_tela_sistema`, `rx_central_tela_uso`, `rx_central_totp_abrir`, `rx_central_totp_ativo`, `rx_central_totp_cifrar`, `rx_central_totp_ok`, `rx_central_validar`, `rx_central_valor`, `rx_central_valor_mes`, `rx_central_whatsapp_gravar`, `rx_clinica_nunca_pagou`, `rx_clinica_teste_apagar_ja`, `rx_clinica_teste_remover`, `rx_html`, `rx_recursos`, `rx_recursos_cliente`, `rx_recursos_liberaveis`, `rx_totp_codigo`, `rx_valor_txt` |
| P14 Prospecção | 130 | `rx_central_prosp`, `rx_central_prosp_conversas`, `rx_central_prosp_motor`, `rx_central_prosp_prompt`, `rx_central_prosp_publicos`, `rx_prosp_acoes_motor`, `rx_prosp_agora`, `rx_prosp_amostra`, `rx_prosp_avisar_lead`, `rx_prosp_aviso`, `rx_prosp_avisos_enviados`, `rx_prosp_avisos_pegar`, `rx_prosp_busca_gravar`, `rx_prosp_busca_gravar`, `rx_prosp_busca_proxima`, `rx_prosp_buscas_agendar`, `rx_prosp_chaves_ligadas`, `rx_prosp_classificacao_gravar`, `rx_prosp_classificar_pendentes`, `rx_prosp_clique`, `rx_prosp_codigo_lead`, `rx_prosp_config`, `rx_prosp_contam`, `rx_prosp_contar`, `rx_prosp_contato_situacao`, `rx_prosp_contato_tela`, `rx_prosp_contato_texto`, `rx_prosp_conversas_filtro`, `rx_prosp_creditos_mes`, `rx_prosp_creditos_publico_mes`, `rx_prosp_creditos_teto`, `rx_prosp_creditos_total_mes`, `rx_prosp_csv`, `rx_prosp_dia_util`, `rx_prosp_diferenca`, `rx_prosp_disparo_liberado`, `rx_prosp_diz_ser_pessoa`, `rx_prosp_duplicar`, `rx_prosp_envio_resultado`, `rx_prosp_envio_resultados`, `rx_prosp_evento_objetivo`, `rx_prosp_faixa_nota`, `rx_prosp_fora_da_saude`, `rx_prosp_foto_dia`, `rx_prosp_fuso_grupo`, `rx_prosp_fusos`, `rx_prosp_hoje`, `rx_prosp_ia_limpar`, `rx_prosp_ia_pedido`, `rx_prosp_ia_pendentes`, `rx_prosp_ia_preparar`, `rx_prosp_ia_resultado`, `rx_prosp_imutavel`, `rx_prosp_juntar`, `rx_prosp_lead_tela`, `rx_prosp_limpar`, `rx_prosp_lista`, `rx_prosp_listas_classificacao`, `rx_prosp_lote`, `rx_prosp_mais`, `rx_prosp_marcar_clientes`, `rx_prosp_margem`, `rx_prosp_medir`, `rx_prosp_mensagem_publico`, `rx_prosp_migrar_publicos`, `rx_prosp_modelo_ia`, `rx_prosp_motor`, `rx_prosp_motor_vivo`, `rx_prosp_na_janela`, `rx_prosp_nome_nivel3`, `rx_prosp_normal`, `rx_prosp_num`, `rx_prosp_numero_mudar`, `rx_prosp_numero_pedido_pegar`, `rx_prosp_numero_pedido_resultado`, `rx_prosp_numeros_estado`, `rx_prosp_numeros_vigiar`, `rx_prosp_obj`, `rx_prosp_orgao_publico`, `rx_prosp_padrao`, `rx_prosp_pausar_conjunto`, `rx_prosp_pedir`, `rx_prosp_preco_fora`, `rx_prosp_precos_oficiais`, `rx_prosp_preencher`, `rx_prosp_prompt`, `rx_prosp_prompt_alvo`, `rx_prosp_prompt_base`, `rx_prosp_prompt_conferir`, `rx_prosp_prompt_montado`, `rx_prosp_proximo_followup`, `rx_prosp_publico_conjuntos`, `rx_prosp_publico_em_uso`, `rx_prosp_publico_numeros`, `rx_prosp_publico_pedir_buscas`, `rx_prosp_quer_sair`, `rx_prosp_recebida`, `rx_prosp_regras_fixas`, `rx_prosp_regras_rodar`, `rx_prosp_relatorio`, `rx_prosp_reservar`, `rx_prosp_resp`, `rx_prosp_resultado`, `rx_prosp_resumo_inicio`, `rx_prosp_revisar_texto`, `rx_prosp_rotina_dia`, `rx_prosp_sair`, `rx_prosp_salvar`, `rx_prosp_simulacao_pegar`, `rx_prosp_simulacao_resultado`, `rx_prosp_sinal`, `rx_prosp_situacao_de`, `rx_prosp_somar_dias_uteis`, `rx_prosp_sortear_anuncio`, `rx_prosp_sugestao_pegar`, `rx_prosp_sugestao_resultado`, `rx_prosp_tel`, `rx_prosp_tel_do_jid`, `rx_prosp_tel_excluido`, `rx_prosp_tel_resumo`, `rx_prosp_teste`, `rx_prosp_teto_numero`, `rx_prosp_texto_sem_dados`, `rx_prosp_tokens_resultado`, `rx_prosp_tokens_testar`, `rx_prosp_travas`, `rx_prosp_uf_grupo`, `rx_prosp_validar`, `rx_prosp_valor_reais`, `rx_prosp_webhook_url` |
| P15 Demonstrações | 10 | `rx_central_demonstracoes`, `rx_demonstracao_aparelho`, `rx_demonstracao_codigo`, `rx_demonstracao_limpar`, `rx_demonstracao_link`, `rx_demonstracao_mensagem_pronta`, `rx_demonstracao_publico`, `rx_demonstracao_site`, `rx_demonstracao_situacao`, `rx_demonstracao_texto` |
| P16 API Enterprise | 15 | `rx_api_autorizar`, `rx_api_chave_criar`, `rx_api_chave_revogar`, `rx_api_mensagem`, `rx_aviso_agenda`, `rx_aviso_consulta`, `rx_aviso_destino_definir`, `rx_aviso_destino_desligar`, `rx_aviso_iso`, `rx_aviso_ligado`, `rx_aviso_registrar`, `rx_hmac_sha256`, `rx_marcar_envio`, `rx_nao_contatar`, `rx_reservar_envio` |
| P17 Sistema | 9 | `rx_aplicar_sql`, `rx_central_aviso_gravar`, `rx_central_aviso_gravar`, `rx_central_falha_gravar`, `rx_publicacao`, `rx_push_anotar`, `rx_push_destinos`, `rx_push_endpoint_ok`, `rx_push_publica_gravar` |
| P18 E-mails | 5 | `rx_central_email`, `rx_email_moldura`, `rx_email_painel_novo`, `rx_email_visual`, `rx_painel_email` |
| P19 LGPD | 16 | `rx_cadastro_campos_pessoais`, `rx_cadastro_cinco_anos`, `rx_central_limpar`, `rx_chatwoot_antigos_apagados`, `rx_chatwoot_antigos_estado`, `rx_chatwoot_antigos_registrar`, `rx_chatwoot_contatos_filtrar`, `rx_clinica_apagar`, `rx_conta_exclusao_achar`, `rx_conta_exclusao_caso`, `rx_conta_exclusao_confirmar`, `rx_conta_exclusao_pedir`, `rx_conta_exclusao_ver`, `rx_limpeza_prazos`, `rx_paciente_excluir`, `rx_painel_dados_exportar` |

### Os gatilhos (13)

| Tabela | Gatilho | Pacote |
| --- | --- | --- |
| `aceites_documentos` | `aceites_documentos_imutavel` | P09 Painel |
| `aceites_registro` | `aceites_registro_imutavel` | P13 Central |
| `agendamentos` | `rx_aviso_agenda_insert` | P16 API Enterprise |
| `agendamentos` | `rx_aviso_agenda_update` | P16 API Enterprise |
| `cadastro` | `cadastro_conexao_prazo` | P02 Onboarding e WhatsApp |
| `cadastro` | `cadastro_pausa_limpar` | P03 Atendimento pela IA |
| `cadastro` | `rx_cadastro_plano_desce` | P11 Cobrança da RXSync |
| `central_config` | `central_config_termos_v7` | P13 Central |
| `central_config` | `central_config_termos_v8` | P13 Central |
| `integracoes_agenda` | `integracao_negocio_unico` | P05 Reservio e link |
| `prosp_mensagens` | `prosp_mensagens_publico` | P14 Prospecção |
| `prosp_prompts` | `prosp_prompts_imutavel` | P14 Prospecção |
| `prosp_versoes` | `prosp_versoes_imutavel` | P14 Prospecção |

### Os prazos de limpeza (28 linhas)

Estão no [banco](banco.md), seção 10, e a maior parte roda no 03 (`rx_limpeza_prazos`, `rx_central_limpar`,
`rx_cadastro_cinco_anos`); dono P19 LGPD, menos os que cada workflow apaga na hora (28, 40, 52, 53, 24, 29).

**Teste:** 17 testes de SQL (`scripts/cenarios/*_teste.sql`: `04_avisos_app_notificacoes_teste.sql`, `04_central_ia_acoes_teste.sql`, `04_clinicas_excluir_teste.sql`, `04_termos_v7_teste.sql`, `10_agenda_regras_teste.sql`, `10_chamado_resposta_teste.sql`, `10_remarcar_teste.sql`, `22_onboarding_painel_teste.sql`, `24_agenda_desfazer_teste.sql`, `24_faq_painel_teste.sql`, `24_feriados_uma_chave_teste.sql`, `25_teste_gestao_teste.sql`, `29_emails_painel_novo_teste.sql`, `29_emails_visual_teste.sql`, `30_pix_fora_do_asaas_teste.sql`, `32_estorno_duplicado_teste.sql`, `54_prosp_cliente_excluido_teste.sql`);
21 arquivos de dados dos cenários; o `rodar_testes.mjs` monta o banco-modelo do zero (instalação,
histórico e todos os SQL), aplica de novo o último SQL e roda os cenários; o `verificar.mjs` confere as regras dos SQL
(o cabeçalho, o `lock_timeout`, sem `BEGIN`, as funções copiadas por inteiro, o plano pela `rx_recursos`). **Sem teste:**
os gatilhos `prosp_*_imutavel` e `aceites_*_imutavel` só são exercitados pelos cenários que gravam nessas tabelas; os
prazos de limpeza só com datas simuladas; a ordem de aplicação contra a produção (a publicação só roda na `main`).

## 3. Interface

### Páginas do site (30 + 6 guias montados)

| Pacote | Páginas |
| --- | --- |
| P01 Site e contratação | `index.html`, `contratar.html`, `teste.html`, `assistente-whatsapp-clinica/index.html`, `404.html`, `privacidade.html`, `termos/2026-10-v1.html`, `termos/2026-10-v2.html`, `termos/2026-10-v3.html`, `termos/2026-10-v4.html`, `termos/2026-10-v5.html`, `termos/2026-10-v6.html`, `termos/2026-10-v7.html`, `termos/2026-11-v8.html`, `guias/index.html`, `guias/_fonte/molde.html`, `google2b7c7f402d3f3d85.html` |
| P02 Onboarding e WhatsApp | `onboarding.html`, `conectar.html` |
| P09 Painel | `autoedicao.html`, `painel/index.html`, `painel/fonte/pagina.html` |
| P13 Central | `central/index.html`, `central/fonte/pagina.html` |
| P15 Demonstrações | `demo/clinica/index.html`, `demo/clinica/app/index.html`, `demo/clinica/central/index.html`, `demo/clinica/escopo/index.html`, `demo/clinica/manual/index.html` |
| P19 LGPD | `conta-excluir.html` |
| P01 Site e contratação | os guias montados: `guias/agendamento-pelo-whatsapp/`, `guias/ia-whatsapp-clinica-cfm/`, `guias/mensagens-prontas-recepcao/`, `guias/paciente-sem-resposta-whatsapp/`, `guias/reduzir-faltas-consultorio/`, `guias/whatsapp-pessoal-e-da-clinica/` |

Arquivos de base, sem página própria: `assets/consentimento.js` (P01), `assets/ancora/` (tokens, site e guias; P17 como dono
técnico), `assets/css/`, `assets/fontes/`, `assets/icones/`, `assets/vendor/`, `assets/municipios/`, `painel/app.js`,
`painel/sw.js`, `painel/tour.js`, `painel/faq.js` e `painel/manifest.webmanifest` (P09), `demo/clinica/comum/` (P15).

### Telas do painel (45)

| Pacote | Telas (pela rota) |
| --- | --- |
| P09 Painel | `hoje`, `resultados`, `conta`, `conta/acessos`, `conta/contato`, `conta/equipe`, `conta/mudou`, `a entrada (e-mail, senha e código)` |
| P02 Onboarding e WhatsApp | `conta/whatsapp` |
| P03 Atendimento pela IA | `assistente`, `assistente/clinica`, `assistente/valores`, `assistente/extras`, `assistente/conversa`, `assistente/urgencia`, `assistente/limites`, `assistente/funcoes`, `assistente/faq`, `agenda/documentos` |
| P04 Agenda | `agenda`, `agenda/horarios`, `agenda/horarios/grade`, `agenda/horarios/regras`, `agenda/horarios/feriados`, `agenda/horarios/medicos`, `agenda/horarios/perguntas`, `agenda/horarios/integracao/importar`, `agenda/horarios/integracao/importacoes` |
| P05 Reservio e link | `agenda/horarios/integracao`, `agenda/horarios/integracao/reservio`, `agenda/horarios/integracao/link` |
| P06 Pacientes | `pacientes`, `pacientes/ficha`, `pacientes/organizar`, `pacientes/duplicados`, `pacientes/importar`, `pacientes/importacoes` |
| P07 Lembretes | `agenda/espera`, `assistente/automaticas` |
| P08 Pagamento das consultas | `agenda/horarios/pagamento` |
| P10 Assistente de gestão | `conta/gestao`, `o chat do assistente de gestão` |
| P11 Cobrança da RXSync | `conta/assinatura` |
| P12 Teste e fim de contrato | `conta/contrato` |
| P19 LGPD | `conta/dados` |

### Telas da Central (17)

| Pacote | Telas |
| --- | --- |
| P13 Central | `entrada`, `hoje`, `clientes`, `financeiro`, `avisos`, `crescimento`, `metricas`, `uso`, `agregados`, `seguranca`, `ajustes`, `mais`, `assistente` |
| P17 Sistema | `sistema` |
| P14 Prospecção | `prospeccao` |
| P15 Demonstrações | `demonstracoes` |
| P16 API Enterprise | `api` |

As abas de dentro (a ficha da clínica com Cadastro, Recursos, Cobrança e Situação; as abas da Prospecção; o link de cada
demonstração) são da tela de cima.

### Demonstração por link (5 páginas, P15)

`demo/clinica/` (entrada), `app/`, `central/`, `escopo/` e `manual/`; o comum em `demo/clinica/comum/`.

**Teste (no `rxsync`):** `anuncio_analytics.mjs`, `caminhos_conferir.mjs`, `central_acoes.mjs`, `central_assistente.mjs`, `central_avisos_app.mjs`, `central_conversas.mjs`, `central_lembrar.mjs`, `central_telas.mjs`, `conectar_csp.mjs`, `consentimento_token.mjs`, `conta_excluir.mjs`, `contratar_fluxo.mjs`, `contratar_pagamento.mjs`, `contratar_termos.mjs`, `contratar_termos_mudaram.mjs`, `csp_teste.mjs`, `demo_clinica_telas.mjs`, `demo_registro.mjs`, `documentos_csp.mjs`, `guias_telas.mjs`, `index_csp.mjs`, `onboarding_csp.mjs`, `painel_agenda_medico.mjs`, `painel_alcance.mjs`, `painel_chat_confirmar.mjs`, `painel_chegou_faltou.mjs`, `painel_conversa.mjs`, `painel_csp.mjs`, `painel_desfazer.mjs`, `painel_entrada.mjs`, `painel_equipe.mjs`, `painel_faq.mjs`, `painel_fim_contrato.mjs`, `painel_importar_agenda.mjs`, `painel_link_pagamento.mjs`, `painel_p1.mjs`, `painel_pacientes.mjs`, `painel_pausa_acessos.mjs`, `painel_precisam.mjs`, `painel_reservio.mjs`, `painel_revisitar.mjs`, `painel_sem_whatsapp.mjs`, `painel_tour.mjs`, `painel_troca.mjs`, `site_celular.mjs`, `site_identidade.mjs`, `teste_csp.mjs`, `verificar_site.mjs`;
o `painel_alcance.mjs` chega a todas as telas só tocando (360, 820 e 1280 px) e grava a lista dos caminhos; os do painel
rodam também no motor do Safari. **Sem teste:** a hierarquia de cada tela (olho humano, pelo [método](../front/metodo.md));
as notificações no aparelho e o "Instalar" de verdade; o app do paciente da demonstração fora dos testes da demonstração.

## 4. Textos que saem para as pessoas

Os textos estão espalhados pelas três plataformas; o pente fino olha **o texto**, não a lógica (que é da camada 1 ou 2).

| De onde sai | Onde está escrito | Quantos | Pacote |
| --- | --- | --- | --- |
| E-mails à clínica e ao Jean (Resend) | nós "Mandar e-mail…" dos workflows 01, 02, 04, 20, 21, 22, 23, 24, 25, 29, 30, 31 e 41 | 27 nós | do pacote do workflow; a moldura é do P18 |
| E-mails montados no banco | `rx_email_moldura`, `rx_email_visual`, `rx_email_painel_novo`, `rx_central_email`, `rx_painel_email` e as funções que os chamam (12 SQL) | 12 SQL | P18 e o pacote que chama |
| Mensagens ao paciente no WhatsApp (pelo Chatwoot) | nós dos workflows 10, 11, 13, 14, 24 e 28 | 24 nós | P03, P07, P10, P09, P16 |
| Mensagens pela Evolution (urgência à equipe, resumo do dia, avisos do Reservio, prospecção) | nós dos workflows 10, 12, 13, 51 e 52 | 7 nós | P03, P05, P10, P14 |
| Textos fixos do banco que viram mensagem | `rx_pagamento_mensagem`, `rx_teste_jornada`, `rx_demonstracao_mensagem_pronta`, `rx_prosp_regras_fixas`, `rx_prosp_prompt_base`, as respostas da `rx_painel` e da `rx_central` | — | P08, P12, P15, P14, P09, P13 |
| Avisos internos (Central › Avisos, notificação no aparelho e e-mail dos urgentes) | chamadas ao `/notificar` em 24 workflows; o texto final no 02 | 83 chamadas | do pacote que avisa; o 02 é do P17 |
| Prompts que geram texto (IA) | o 10 (assistente), o 13 (assistente de gestão), o 40 (mini teste), o 52 (prospecção, pela `rx_prosp_prompt_montado`), o 06 (IA da Central, `rx_central_ia_prompt`) | 5 | P03, P10, P01, P14, P13 |
| Mensagens do painel e da Central que a pessoa lê na tela | os textos das telas (`painel/fonte/`, `central/fonte/`) | — | camada 3 (a interface); aqui só os que saem por e-mail ou WhatsApp |

**Teste:** os cenários conferem trechos das mensagens (`_espera`); `29_emails_painel_novo_teste.sql` e
`29_emails_visual_teste.sql`; o `verificar.mjs` confere a moldura da P12, que o e-mail só vai ao endereço do banco, os
caminhos escritos ("Agenda › Ajustes da agenda") e as frases fortes do CFM; a [auditoria de 27/10](../auditorias/2026-10-27-emails-escuro-teclado.md)
olhou os 34 e-mails no Gmail e no Outlook. **Sem teste:** o texto das mensagens ao paciente contra o
[dicionário](painel-novo.md) (seção 2) e contra os Termos; a resposta real da IA.

## 5. GitHub e automações

| Peça | Onde | Pacote |
| --- | --- | --- |
| Actions daqui: `publicar.yml` (SQL e workflows na `main`), `backup.yml` (a cópia do n8n e o `backup-agora`), `conferir.yml` (verificar e testes no PR), `central.yml` (coleta do GitHub para a Central), `etiquetas.yml` (etiquetas das Issues) | `.github/workflows/` | P17 (o `central.yml` alimenta o P13) |
| Action do site: `conferir.yml` (verificar_site, testes de tela no Chrome, testes do painel no Safari) | `rxsync/.github/workflows/` | P17 |
| Modelos e arquivos: `pull_request_template.md` (os dois), `ISSUE_TEMPLATE/pendencia.md` e `config.yml`, `etiquetas.json`, `backup-agora` | `.github/` | P17 |
| Scripts daqui (19) | `aplicar_sql.mjs`, `backup_n8n.mjs`, `caminhos_conferir.mjs`, `central_github.mjs`, `conferir_publicacao.mjs`, `etiquetas.mjs`, `n8n_00.mjs`, `n8n_api.mjs`, `publicacao.mjs`, `publicar_n8n.mjs`, `rodar_cenarios.mjs`, `rodar_testes.mjs`, `simular_workflow.mjs`, `testar_assinaturas.mjs`, `testar_publicacao.mjs`, `trava_email_teste.mjs`, `vapid_teste.mjs`, `verificar.mjs`, `historico/recursos_antes_depois.mjs` | P17 |
| Cenários do simulador (850 + 35 SQL) | `scripts/cenarios/` | do pacote do workflow |
| Scripts do site (55) | `rxsync/scripts/` (os testes estão na camada 3; aqui os montadores, o `verificar_site.mjs`, o `csp.mjs`, o `central_simulado.mjs` e o `testes_tela.mjs`) | P17 |
| Listas: `scripts/caminhos_validos.json` (as duas cópias) e `rxsync/scripts/precos_oficiais.json` | os dois repositórios | P17 e P11 |

**Teste:** `testar_publicacao.mjs`, `conferir_publicacao.mjs`, `testar_assinaturas.mjs` (a assinatura do 00 e dos webhooks),
`vapid_teste.mjs`, `trava_email_teste.mjs`; os verificadores conferem a si mesmos só pelo uso. **Sem teste:** as Actions
(o YAML roda só no GitHub); a publicação de verdade contra o n8n; o `backup.yml` contra a API do n8n.

## 6. Serviços de fora e configurações fora do código

| Serviço | Para quê | Onde o código encosta | Pacotes |
| --- | --- | --- | --- |
| Evolution API (`api.rxsync.com.br`) | WhatsApp das clínicas e os números `prospec-` | credencial `Evolution API`; 02, 10, 12, 13, 23, 25, 31, 51, 52, 54 | P02, P03, P14 |
| Chatwoot (`app.rxsync.com.br`) | as conversas, as caixas, o chat do site | credenciais `Chatwoot - Bot…` e `Chatwoot - Admin`; webhook assinado do 10; `config_segredos` | P03, P07, P19 |
| Asaas da RXSync (hoje o sandbox) | assinatura, taxa e cobrança das clínicas | credenciais `Asaas Sandbox` e `Asaas webhook`; `/webhook/asaas`; `rx_asaas_api` | P11 |
| Asaas de cada clínica | link de pagamento por consulta | a chave cifrada em `integracoes_pagamento`; `/webhook/asaas-clinica` | P08 |
| Resend | e-mails enviados e recebidos | credencial `Resend`; `/webhook/email-recebido` (assinado) | P18, P01 |
| OpenAI | a assistente, o assistente de gestão, o mini teste, a prospecção, a IA da Central, áudio, fotos e PDFs | credencial `OpenAI account` | P03, P10, P01, P14, P13 |
| SerpAPI | a busca no Google Maps | credencial `SerpAPI account` (50) | P14 |
| Reservio | a agenda externa | a chave da clínica em `integracoes_agenda` (12) | P05 |
| Google Analytics e Google Ads | medição, com aceite e Consent Mode básico | `G-G5ZS8DRHNM` no `assets/consentimento.js` | P01 |
| Google Search Console | o site no Google | o arquivo `google2b7c7f402d3f3d85.html` e o `sitemap.xml` | P01 |
| BrasilAPI | CEP e CNPJ no contratar | `contratar.html` | P01 |
| GitHub | o site (Pages), as Actions, o OIDC do 00, a coleta do 05 | segredos das Actions (`N8N_URL` e os outros) | P17, P13 |
| Servidor (Hostinger em São Paulo, Dokploy) | n8n, Postgres, Chatwoot, Evolution, Adminer | as variáveis do n8n (`WEBHOOK_URL`, `N8N_EDITOR_BASE_URL`, `EXECUTIONS_DATA_*`) | P17 |
| Domínio e DNS (`rxsync.com.br`, o `CNAME` do site, `sslip.io` do n8n) | os endereços | `CNAME`; o endereço fixo do n8n (DEC-052) | P17 |

Os lugares fora do código que guardam o endereço do n8n estão no [inventário](../inventario.md), "Quem chama o n8n de
fora". **Teste:** nenhum contra o serviço de verdade (o simulador finge todos). O que só o Jean vê no painel de cada
serviço vira a lista de conferência do prompt da camada 6.

## 7. Documentos

| Documento | Onde | Pacote |
| --- | --- | --- |
| Termos de Uso (8 versões: `2026-10-v1.html`, `2026-10-v2.html`, `2026-10-v3.html`, `2026-10-v4.html`, `2026-10-v5.html`, `2026-10-v6.html`, `2026-10-v7.html`, `2026-11-v8.html`; a vigente é a v8) | `rxsync/termos/` | P01 (P11 para a cobrança, P19 para os prazos) |
| Política de Privacidade (v21) | `rxsync/privacidade.html` | P01 e P19 |
| Mapa (19 páginas) | `docs/mapa/`: `README.md`, `atendimento.md`, `banco.md`, `camadas.md`, `central-design.md`, `central.md`, `clientes.md`, `demonstracao-dados.md`, `financeiro.md`, `funcionalidades.md`, `jornadas.md`, `marketing.md`, `pacotes.md`, `painel-novo.md`, `painel.md`, `planos.md`, `sistema.md`, `site.md`, `camadas.md` | o pacote de cada página |
| Decisões (192) | `docs/decisoes.md` | todos |
| Catálogo de funcionalidades | `docs/mapa/funcionalidades.md` | todos |
| LGPD (10) | `docs/lgpd/`: `README.md`, `controladora.md`, `demonstracao-balanceamento.md`, `operadora.md`, `politica-v10-rascunho.md`, `pontos-juridicos.md`, `promessas.md`, `prospeccao-balanceamento.md`, `rotinas.md`, `termo-confidencialidade.md` | P19 |
| Front (4) | `docs/front/`: `guias-fontes.md`, `guias.md`, `metodo.md`, `plano.md` | P09 e P13 (o método vale para todos) |
| Inventário, API, projeto e planos | `docs/inventario.md`, `docs/api.md`, `docs/projeto-1-gestao-inteligente.md`, `docs/planos/` | P17, P16, P13 |
| Auditorias (13) | `docs/auditorias/` | o histórico; não mudam |
| Instruções | os dois `CLAUDE.md`, os dois `README.md` e o `README.md` do mapa | P17 |

**Teste:** o `verificar.mjs` confere os caminhos escritos, os números de achado no site público, as DEC citadas; o
`verificar_site.mjs` confere a versão e a data da Política e dos Termos (`documentos_csp`), os links para os Termos
vigentes e os caminhos. **Sem teste:** se o que o documento diz é o que o código faz (é a conferência desta camada).

## 8. Limpeza e organização

Não tem peça própria: atravessa as camadas 1 a 7 e só vem depois delas. Remove o que a busca prova que não tem uso e
arruma a superfície, sem mudar código nem a estrutura. O prompt é o [`docs/pente-fino/8-limpeza.md`](../pente-fino/8-limpeza.md).

| O que olha | Candidatos de hoje (só o fato; a camada confere antes de remover) | Camada de onde vem |
| --- | --- | --- |
| Documentos | `docs/mapa/painel.md` (o painel antigo; o de hoje está no `painel-novo.md`) | 7 |
| Arquivos do site sem link | `assets/favicon-rxsync.png.PNG` (só o app do paciente da demonstração usa; fica enquanto ele usar); fotos de PR que nenhum documento cita | 3 |
| Scripts e testes | os que nada chama | 5 |
| Banco | `central_aparelhos`, `central_recuperacao`; `rx_planilha_*`, `rx_central_faceid_*`, `rx_central_aparelho_chave`, `rx_central_totp_*`, `rx_totp_codigo`, `rx_base32`, `rx_central_recuperacao_usar`, `rx_prosp_creditos_mes` (por um SQL novo com `DROP`, nunca apagando dado de cliente) | 2 |
| Superfície | os índices (`docs/mapa/README.md`, `docs/auditorias/LEIA-ME.md`), links quebrados, os README e CLAUDE.md, as Issues já resolvidas (fechadas com o PR que resolveu; índice da #89) e as etiquetas sem uso | 7 e 5 |

**Nunca sai:** os Termos e a Política antigos, as decisões antigas, os relatórios de auditoria e o projeto do Dr. André
(DEC-153).

## Conferência

| Peça | Total | Numa camada | Fora do escopo |
| --- | --- | --- | --- |
| Workflows | 34 | 33 (camada 1; os textos deles também na 4) | 1 (42) |
| Tabelas | 114 | 109 (camada 2) | 5 (`demo_*`) |
| Funções | 457 | 449 (camada 2) | 8 (`demo_*`) |
| Gatilhos | 13 | 13 (camada 2) | — |
| SQL | 99 | 99 (camada 2) | — |
| Páginas do site | 36 | 36 (camada 3; os Termos e a Política também na 7) | `demo/drandrepontes/` |
| Telas do painel | 45 | 45 (camada 3) | — |
| Telas da Central | 17 | 17 (camada 3) | — |
| Actions | 6 | 6 (camada 5) | — |
| Scripts e cenários | 74 scripts, 850 cenários, 35 SQL de cenário | todos (camada 5; os testes de tela também na 3) | — |
| Serviços de fora | 14 | 14 (camada 6) | — |
| Documentos | 8 Termos, a Política, 19 do mapa, 10 da LGPD, 4 do front, o inventário, as decisões | todos (camada 7) | — |

- **Nenhuma peça ficou de fora.** Cada workflow, tabela, função, gatilho, SQL, página, tela, Action, script, serviço e
  documento está numa camada; as contagens acima saem do código (como recontar: no fim desta página).
- **Peças em duas camadas, de propósito:** o texto de um workflow é revisto na camada 4 e a lógica na 1; os testes de
  tela são peças da 5, mas a camada 3 os usa; os Termos e a Política são páginas (3) e documentos (7). Em cada caso, a
  camada que revisa diz o que olha.
- **O dono de cada peça** (o pacote) não muda: é o do [pacotes.md](pacotes.md).

**Como recontar:** os workflows, `ls n8n/*.json`; as tabelas, as funções e os gatilhos, no banco-modelo dos cenários
(`node scripts/rodar_cenarios.mjs --modelo` e depois `psql` em `rx_modelo_cenarios`: `pg_tables`, `pg_proc` e
`pg_trigger` do esquema `public`); as páginas, `git ls-files '*.html'` no `rxsync`; as telas, o `painel_alcance.mjs`
(que chega a todas só tocando); os testes, `ls scripts/cenarios` e `ls scripts` nos dois repositórios.
