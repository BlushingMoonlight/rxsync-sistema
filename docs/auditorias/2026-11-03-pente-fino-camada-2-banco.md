# Pente fino da camada 2: Banco (Postgres), 03/11/2026

O prompt é o [`docs/pente-fino/2-banco.md`](../pente-fino/2-banco.md), com as 4 regras do
[`pacotes.md`](../mapa/pacotes.md): só bug, nada novo, não trocar o que funciona, nenhuma Issue.

## Base

- `rxsync-sistema`: `08d368e` (a `main` de 02/11/2026, com a cópia do n8n das 16h19).
- `rxsync`: `12a3e30` (a `main` de 02/11/2026). Esta camada não mexe no site.
- Banco de teste: Postgres 16 local, banco-modelo montado do zero (`instalacao/`, `sql/historico/` e os 87 `sql/`).
  As funções foram lidas na **versão em vigor**, tirada do próprio banco-modelo (`pg_get_functiondef`), e não do arquivo
  onde nasceram.

## Resultado

**3 bugs**, todos provados por um teste que falha antes e passa depois, e corrigidos em 2 SQL novos (`sql/088` e
`sql/089`). **1 decisão do Jean** (D-01): ele escolheu a opção A no PR, aplicada no `sql/090` (DEC-193), também com
teste. Nada falhava antes. As 449 funções foram lidas por inteiro.

| # | Onde | Pacote | O que acontecia | Correção | Prova |
| --- | --- | --- | --- | --- | --- |
| B-01 | `rx_pagamento_asaas_confirmar` (versão do `sql/053`), estorno | P08 Pagamento das consultas | Consulta paga duas vezes: o estorno do **primeiro** pagamento desmarcava a consulta, com o segundo ainda valendo; a rotina de 15 minutos criava um link novo para o lembrete | `sql/088` | `scripts/cenarios/32_estorno_duplicado_teste.sql` |
| B-02 | `rx_prosp_tel_excluido` e `rx_prosp_marcar_clientes` (versões do `sql/032`) | P14 Prospecção | Os "Números autorizados" (`dono_whatsapp`) eram lidos como um número só: com dois números ou mais, nenhum era reconhecido como cliente | `sql/089` | `scripts/cenarios/54_prosp_cliente_excluido_teste.sql` |
| B-03 | as mesmas duas funções | P14 Prospecção | O telefone fixo de uma clínica cliente (ou de quem pediu demonstração) não era reconhecido no formato do lead de fixo do `sql/085` (55 + DDD + 8 dígitos) | `sql/089` | o mesmo teste |

### B-01: o estorno de um pagamento duplicado desmarcava a consulta paga

- **Onde:** `rx_pagamento_asaas_confirmar`, ramo `REFUNDED` (a versão em vigor é a do `sql/053`, linha 147 em diante).
- **O que o sistema promete:** o comentário do `sql/053` (F-07) e o `financeiro.md`: "o estorno só desmarca a consulta
  se nenhum outro link dela estiver pago". O `duplicado` existe justamente para o pagamento que entrou depois de a
  consulta já estar paga (`banco.md`, `pagamentos_consulta`).
- **O que acontecia:** o paciente paga dois links da mesma consulta. O primeiro fica `pago` e marca a consulta; o
  segundo fica `duplicado`. O workflow 32 avisa no Telegram: "Avise a clínica para devolver ao paciente pelo Asaas
  dela", sem dizer qual dos dois. Se a clínica devolve o **primeiro**, a função procurava outro link só com a situação
  `pago`, não achava (o outro está `duplicado`) e desmarcava a consulta. Com a consulta "não paga" e nenhum link aberto,
  a `rx_pagamento_asaas_rotina` passava a criar um link novo para o lembrete (o teste confere: sem a correção, a rotina
  põe a consulta em "gerar"). O paciente que já pagou podia receber um terceiro pedido de pagamento, e a agenda mostrava
  a consulta como não paga.
- **Prova:** `scripts/cenarios/32_estorno_duplicado_teste.sql`. Antes do `sql/088`, falha em "estornado o primeiro, a
  consulta continua paga"; depois, passa inteiro (também confere que estornados os dois a consulta fica sem pagamento, e
  que o estorno de um pagamento único desmarca, como sempre).
- **Correção:** `sql/088_estorno_pagamento_duplicado.sql`, a função copiada inteira do `sql/053`, com uma mudança só: no
  estorno, `o.situacao IN ('pago', 'duplicado')` no lugar de `o.situacao = 'pago'`.

### B-02: os números autorizados do dono não eram reconhecidos como cliente na prospecção

- **Onde:** `rx_prosp_tel_excluido` e `rx_prosp_marcar_clientes` (as duas só no `sql/032`).
- **O que o sistema promete:** a Política, 3.1, e o `marketing.md` ("Clientes, quem pediu demonstração e órgãos públicos
  fora", pela `rx_prosp_tel_excluido`, conferida no `rx_prosp_lote` antes de cada envio e na busca). O `dono_whatsapp` é
  uma lista de até 3 números separados por vírgula, ponto e vírgula ou barra (`rx_central_validar`, `rx_painel_campo_norm`
  e `rx_chatwoot_contatos_filtrar` leem assim).
- **O que acontecia:** as duas funções passavam o `dono_whatsapp` inteiro para a `rx_prosp_tel`, que tira tudo o que não é
  dígito: "11930000021,11930000022" vira um número de 22 dígitos, inválido. Com um número só, funcionava; com dois ou
  mais, nenhum deles era reconhecido. A prospecção podia abordar o celular do dono ou da equipe de uma clínica cliente
  (se ele não estivesse também em outro campo do cadastro), e o lead que virou cliente por um desses números não era
  marcado (o follow-up seguia e o funil não contava).
- **Prova:** `scripts/cenarios/54_prosp_cliente_excluido_teste.sql`. Antes do `sql/089`, falha em "dois números
  autorizados: o primeiro é cliente"; só com a `rx_prosp_tel_excluido` corrigida, falha em "o lead do segundo número
  autorizado é marcado"; com o `sql/089` inteiro, passa.
- **Correção:** `sql/089_prospeccao_numeros_autorizados.sql`, as duas funções copiadas inteiras do `sql/032`, com a mesma
  mudança nas duas: `ARRAY[...] || regexp_split_to_array(COALESCE(dono_whatsapp, ''), '[,;/]')`, a leitura que a
  `rx_chatwoot_contatos_filtrar` já usa.

### B-03: o telefone fixo de uma clínica cliente não era reconhecido na prospecção

- **Onde:** as mesmas `rx_prosp_tel_excluido` e `rx_prosp_marcar_clientes` (só no `sql/032`).
- **O que o sistema promete:** a mesma regra do B-02 (Política, 3.1). Desde o `sql/085` (DEC-189), o público pode
  "conferir no WhatsApp" o telefone fixo: a `rx_prosp_busca_gravar` grava o lead de fixo como 55 + DDD + 8 dígitos.
- **O que acontecia:** as duas funções comparam o lead com o telefone do cadastro passado pela `rx_prosp_tel`, que
  devolve vazio para fixo (ela só aceita celular). Com o lead de fixo "551133334444" e o cadastro "1133334444", nada
  batia: a `rx_prosp_tel_excluido('551133334444')` devolvia "liberado". Muitas clínicas têm o WhatsApp Business no fixo,
  e um público com "conferir no WhatsApp" podia abordar o fixo de uma clínica cliente (ou de quem pediu demonstração).
- **Prova:** o mesmo `scripts/cenarios/54_prosp_cliente_excluido_teste.sql`, com 5 casos de fixo (o do cadastro, o da
  recepção escrito com parênteses e traço, o de quem pediu demonstração, um fixo qualquer que continua liberado e o lead
  de fixo marcado como da clínica). Sem o `sql/089`, falha em "o fixo do cadastro é cliente"; com ele, passa.
- **Correção:** no `sql/089`, junto com o B-02 (o arquivo ainda não foi aplicado): cada telefone também é comparado na
  forma "55" + os dígitos sem o 55 e sem zero à esquerda, a mesma normalização da `rx_prosp_busca_gravar` para o fixo.
  Para celular, a forma é a mesma de antes.

## Decisões do Jean

### D-01: o assistente da Central propõe 5 ações que o Confirmar não consegue rodar (decidida: opção A, DEC-193)

- **Onde:** `rx_central_ia_acoes` (a lista do que o assistente pode propor) e `rx_central_ia` (o Confirmar da proposta).
- **O que acontece:** a lista do assistente é tirada da tabela de níveis (`rx_central_niveis`). O `sql/086` (DEC-190)
  pôs nela `cliente_excluir`, `cliente_excluir_lote`, `cliente_marcar_teste`, `cliente_editar_login` e
  `cliente_editar_modalidade`, que rodam pela `rx_central_clinicas`. O Confirmar da proposta roda pela `rx_central`,
  que não conhece essas 5 ações e devolve "Ação inválida". Conferido no banco de teste: a proposta é aceita e o
  Confirmar falha. **Nada muda de errado**: a clínica não é excluída nem mexida; só a proposta não serve.
- **Por que é decisão sua:** consertar muda o que o assistente pode fazer.
  - **A (recomendada):** tirar as 5 da lista do assistente, como já ficam fora as chaves da API e o "exportar". O
    assistente passa a dizer "o Jean faz pela tela" (Clientes › a clínica). Excluir clínica é nível 3 e não tem volta.
  - **B:** fazer o Confirmar da proposta rodar também pela `rx_central_clinicas`. O assistente passaria a poder propor
    excluir uma clínica, marcar como teste e trocar o e-mail de entrada (sempre com o Confirmar e o nome digitado).
- **A escolha do Jean (no PR, 03/11/2026): opção A.** Aplicada no `sql/090_assistente_central_sem_excluir_clinica.sql`
  (a `rx_central_ia_acoes` copiada inteira do `sql/061`, com as 5 ações na lista do que fica fora) e registrada na
  DEC-193. Prova: `scripts/cenarios/04_central_ia_acoes_teste.sql` falha sem o `sql/090` ("as 5 ações da DEC-190 ficam
  fora da lista do assistente") e passa com ele (também confere que as outras ações continuam e que a proposta de
  excluir é recusada com "o Jean faz pela tela").

Nenhum dos 3 bugs pede decisão: são o código não fazendo o que o próprio sistema já promete; nenhum prazo, valor ou
texto dos Termos e da Política muda.

## Já falhava antes

Nada. Antes de mexer: `node scripts/rodar_testes.mjs` todo verde (banco-modelo, reaplicação do `sql/087`, 850 cenários,
os 14 testes de SQL, publicação, assinaturas, notificações e a trava do e-mail da Central).

## Como foi feito

1. **Banco de teste:** `service postgresql start`, o banco-modelo do zero e a bateria inteira antes de mexer (verde).
2. **Leitura função por função**, na versão em vigor, pelos pacotes de maior peso primeiro (P11, P08, P04, P09, P19,
   P03, P06, P07) e depois os outros, com as perguntas da lista do prompt: faz o que o `banco.md` diz; dinheiro (valores,
   datas, fuso, arredondamento); permissão (`rx_painel_pode`, `rx_painel_acao_nivel`, `rx_central_nivel` e
   `rx_central_conferir_nivel`, `rx_recursos`, o plano nunca pelo nome); agenda (sobreposição, grade, feriados,
   remarcar, desfazer o cancelamento); cópias inteiras; gatilhos; prazos; colunas e telefones só com dígitos.
3. **Gatilhos (13):** a definição de cada um no banco (`pg_get_triggerdef`) contra a função e o `banco.md`. Os
   `*_imutavel` recusam (os `aceites_*` em UPDATE e DELETE; os `prosp_*` em UPDATE, como o `banco.md` diz: "antes de
   mudar"); o `rx_aviso_agenda_*` só depois de inserir ou mudar status, horário, médico ou tipo, e nunca derruba a
   consulta; o `rx_cadastro_plano_desce`, o `cadastro_pausa_limpar` e o `cadastro_conexao_prazo` disparam nas colunas
   certas (o `rx_tabela_atualizar` grava pelo `UPDATE` com as colunas, então disparam também por ele). Sem achado.
4. **Prazos de limpeza (seção 10 do `banco.md`):** cada linha contra o que o workflow 03 roda de verdade (as consultas de
   cada nó da cópia do n8n) e contra as funções (`rx_limpeza_prazos`, `rx_central_limpar`, `rx_painel_limpar`,
   `rx_cadastro_cinco_anos`, `rx_demonstracao_limpar`, `rx_prosp_limpar`, `rx_central_ia`, `rx_painel_codigo_criar`,
   `rx_painel_reenvio`, `rx_mini_teste_criar`). Todos batem: 90 dias (pré-consulta, uso e pedidos da API, mini teste),
   400 dias (relacionamento), 30 e 7 dias (avisos), 12 meses (registros, pedidos ao Asaas, propostas da IA), 25 meses
   (indicadores), 180 dias (pedidos de demonstração e demonstrações, com os eventos pela chave estrangeira em cascata),
   5 anos (exclusões e os dados pessoais do cadastro, contados de `expurgo_em` − 15 dias), 30 dias (chamados).
5. **Os SQL duas vezes (item 9):** num banco vazio, cada um dos 87 `sql/` aplicado duas vezes seguidas, em ordem, cada vez
   numa transação. Todos rodaram sem erro (de novo depois das correções, com o `sql/088` e o `sql/089`: os 89 também).
6. **Varredura extra em todas as funções:** datas sem o fuso de Brasília (`now()::date`, `current_date`, `::date` em
   horário; a única é a `rx_data_segura`, que só limita a data de nascimento a "até hoje" e não erra no fuso do
   servidor), listas de telefones lidas como um número só (a origem do B-02) e telefone gravado com sinal ou espaço (as
   funções que gravam telefone tiram tudo o que não é dígito; o 40 manda o do mini teste já só com dígitos).
7. **Segunda rodada (pedido do Jean no PR):** as funções da Central (P13), da prospecção (P14) e das demonstrações
   (P15) que na primeira rodada tinham sido conferidas só pela varredura foram lidas por inteiro. Nela saíram o B-03 e a
   D-01. Também nela a `rx_central_ia` foi lida inteira: na primeira rodada, só a parte dos prazos tinha sido olhada,
   embora a lista a desse como lida.

## As peças olhadas

### Os SQL

Os 87 de `sql/` (`001` a `087`), os 11 do `sql/historico/` e o `instalacao/preparar_banco.sql`: montados do zero e os 87
aplicados duas vezes (item 5 acima); depois das correções, os 89. O cabeçalho, o `lock_timeout` e as cópias inteiras são conferidos pelo
`verificar.mjs`.

### As tabelas (109)

As colunas, os índices e as restrições que as funções lidas usam existem no banco-modelo (as funções rodam nos 850
cenários e nos 16 testes de SQL sem erro de coluna). Conferidas uma a uma, com `\d`: `pacientes` (chave em
`paciente_id`, a `rx_paciente_excluir` e a `rx_paciente_juntar` apagam só pelo código, que é único), `pagamentos_consulta`,
`integracao_pendencias` (sem nome nem telefone; sai com a consulta em cascata), `painel_push` (sai com a pessoa em
cascata), `demonstracao_eventos` (sai com a visita em cascata), `prosp_leads`, `prosp_campanhas`, `prosp_conjuntos`.
Sem achado.

### Os gatilhos (13)

`aceites_documentos_imutavel`, `aceites_registro_imutavel`, `rx_aviso_agenda_insert`, `rx_aviso_agenda_update`,
`cadastro_conexao_prazo`, `cadastro_pausa_limpar`, `rx_cadastro_plano_desce`, `central_config_termos_v7`,
`central_config_termos_v8`, `integracao_negocio_unico`, `prosp_mensagens_publico`, `prosp_prompts_imutavel`,
`prosp_versoes_imutavel`. Sem achado.

### As funções (449), por pacote

**Todas lidas por inteiro**, na versão em vigor. Sem achado, menos as marcadas com B-01, B-02, B-03 e D-01.

**A contagem:** o banco-modelo tem 457 funções do schema `public` escritas em SQL ou PL/pgSQL (fora as do `pgcrypto`).
Saem as 8 `demo_*` do projeto do antigo cliente Enterprise, fora do escopo (DEC-153). Ficam **449**, o número do `camadas.md`, que conta
cada versão. Duas funções têm duas versões com argumentos diferentes (`rx_central_aviso_gravar` e
`rx_prosp_busca_gravar`), por isso a lista abaixo tem **447 nomes**. As duas versões de cada uma foram lidas. O
`sql/088` e o `sql/089` trocam funções que já existiam: o total não muda.

- **P01** (8 nomes): `rx_cadastro_novo`, `rx_mini_teste_criar`, `rx_mini_teste_reservar`, `rx_planilha_atualizar`, `rx_planilha_inserir`, `rx_resend_assinatura`, `rx_tabela_atualizar`, `rx_texto`.
- **P02** (6 nomes): `rx_conexao_achar`, `rx_conexao_pedir`, `rx_conexao_prazo`, `rx_onboarding_preparar`, `rx_tabela_inserir`, `rx_token_28`.
- **P03** (11 nomes): `rx_cadastro_pausa_limpar`, `rx_chamado_registrar`, `rx_chamado_resolver`, `rx_chamado_respondido`, `rx_chamados_painel`, `rx_chatwoot_assinatura`, `rx_faq_painel`, `rx_faq_salvar`, `rx_json_seguro`, `rx_pausa_minutos`, `rx_retomada_reservar`.
- **P04** (13 nomes): `feriado_nome`, `pascoa`, `rx_agenda_cancelamento_desfazer`, `rx_agenda_importacao_desfazer`, `rx_agenda_importacoes`, `rx_agenda_importar`, `rx_agenda_regras`, `rx_agenda_remarcar`, `rx_medico_agenda`, `rx_modo_medicos`, `rx_na_grade`, `rx_ocupado`, `rx_ts_ou_nulo`.
- **P05** (7 nomes): `rx_agenda_ligar_reserva`, `rx_integracao_negocio_unico`, `rx_integracao_pendencia_resolver`, `rx_integracao_pendencias`, `rx_paciente_achar_criar`, `rx_reservio_estado`, `rx_reservio_info`.
- **P06** (10 nomes): `rx_data_segura`, `rx_importacao_desfazer`, `rx_marcar_conversou`, `rx_novo_paciente_id`, `rx_paciente_importar`, `rx_paciente_juntar`, `rx_paciente_painel`, `rx_tel_chave`, `rx_tel_conversou_em`, `rx_texto_busca`.
- **P07** (1 nomes): `rx_lembrete_falhou`.
- **P08** (24 nomes): `rx_agenda_pago`, `rx_link_https`, `rx_pagamento_a_enviar`, `rx_pagamento_asaas_ambiente`, `rx_pagamento_asaas_aviso`, `rx_pagamento_asaas_conectar`, `rx_pagamento_asaas_confirmar`, `rx_pagamento_asaas_desativados`, `rx_pagamento_asaas_desconectar`, `rx_pagamento_asaas_erro`, `rx_pagamento_asaas_links`, `rx_pagamento_asaas_painel`, `rx_pagamento_asaas_preparar`, `rx_pagamento_asaas_rotina`, `rx_pagamento_asaas_situacao`, `rx_pagamento_dados`, `rx_pagamento_equipe`, `rx_pagamento_equipe_marcar`, `rx_pagamento_equipe_soltar`, `rx_pagamento_herdar`, `rx_pagamento_link`, `rx_pagamento_mensagem`, `rx_pagamento_reservar`, `rx_valor_dinheiro`.
- **P09** (43 nomes): `rx_aceite_documento_imutavel`, `rx_painel`, `rx_painel_aberto`, `rx_painel_abrir_sessao`, `rx_painel_acao`, `rx_painel_acao_nivel`, `rx_painel_acessos`, `rx_painel_bloqueado_ate`, `rx_painel_cadastro_gravar`, `rx_painel_campo_norm`, `rx_painel_campos_so_dono`, `rx_painel_cliente`, `rx_painel_conta_presa`, `rx_painel_dono`, `rx_painel_envio`, `rx_painel_equipe_convidar`, `rx_painel_equipe_listar`, `rx_painel_equipe_remover`, `rx_painel_equipe_situacao`, `rx_painel_errou`, `rx_painel_lembrar`, `rx_painel_limpar`, `rx_painel_mascarar`, `rx_painel_nome`, `rx_painel_novo_codigo`, `rx_painel_papel`, `rx_painel_pausa`, `rx_painel_pessoa`, `rx_painel_pode`, `rx_painel_preparar`, `rx_painel_push`, `rx_painel_reenvio`, `rx_painel_registrar`, `rx_painel_resposta_bloqueio`, `rx_painel_sessao_cliente`, `rx_painel_so_baixar`, `rx_painel_termos`, `rx_painel_token`, `rx_painel_tour`, `rx_termos_v7_data`, `rx_termos_v8_data`, `rx_termos_vigente`, `rx_termos_vigente_v7`.
- **P10** (6 nomes): `rx_cadastro_painel_aberto`, `rx_cadastro_sem_token`, `rx_painel_codigo_conferir`, `rx_painel_codigo_criar`, `rx_painel_codigo_limite`, `rx_painel_codigo_usar`.
- **P11** (18 nomes): `rx_asaas_api`, `rx_asaas_evento_visto`, `rx_asaas_foto_gravar`, `rx_asaas_id_ok`, `rx_asaas_pedido_criar`, `rx_asaas_pedido_resultado`, `rx_asaas_pedidos_pegar`, `rx_cadastro_campos_contrato`, `rx_cadastro_plano_desce`, `rx_cobrar_agora_pode`, `rx_contratacao_chave_nova`, `rx_contratacao_link`, `rx_plano`, `rx_plano_enterprise`, `rx_plano_essencial`, `rx_preco_oficial`, `rx_precos`, `rx_taxa_implantacao`.
- **P12** (10 nomes): `rx_central_conversas_enviar`, `rx_contrato_parado_encerrar`, `rx_conversas_pegar`, `rx_conversas_resultado`, `rx_teste_jornada`, `rx_teste_jornada_marcar`, `rx_teste_libera`, `rx_teste_nao_inclui`, `rx_teste_novo`, `rx_teste_numeros`.
- **P13** (107 nomes): `rx_aceite_imutavel`, `rx_base32`, `rx_central`, `rx_central_abrir_sessao`, `rx_central_aparelho_chave`, `rx_central_aparelhos_desativar`, `rx_central_aparelhos_lista`, `rx_central_bloqueado_ate`, `rx_central_campos`, `rx_central_cfg`, `rx_central_cliente`, `rx_central_clinicas`, `rx_central_codigo_conferir`, `rx_central_codigo_email`, `rx_central_conferir_nivel`, `rx_central_desfaziveis`, `rx_central_dia`, `rx_central_editar`, `rx_central_envio`, `rx_central_errou`, `rx_central_extra`, `rx_central_faceid_desafio`, `rx_central_faceid_falta`, `rx_central_faceid_gastar`, `rx_central_faceid_rp`, `rx_central_ficha_completa`, `rx_central_ficha_sensivel`, `rx_central_foto_dia`, `rx_central_funil_dias`, `rx_central_github_gravar`, `rx_central_hoje`, `rx_central_ia`, `rx_central_ia_acoes`, `rx_central_ia_antes`, `rx_central_ia_chaves`, `rx_central_ia_ferramentas`, `rx_central_ia_fim`, `rx_central_ia_fora`, `rx_central_ia_leituras`, `rx_central_ia_ler`, `rx_central_ia_limite`, `rx_central_ia_limpar`, `rx_central_ia_mascarar`, `rx_central_ia_modelo`, `rx_central_ia_passo`, `rx_central_ia_pegar`, `rx_central_ia_prompt`, `rx_central_ia_propor`, `rx_central_leituras`, `rx_central_lembrar`, `rx_central_limite_campo`, `rx_central_linha_tempo`, `rx_central_mascara`, `rx_central_metricas`, `rx_central_msg_codigo`, `rx_central_nav`, `rx_central_niveis`, `rx_central_nivel`, `rx_central_nome`, `rx_central_novo_codigo`, `rx_central_origem_grupo`, `rx_central_pagante`, `rx_central_pedido_conferir`, `rx_central_pedido_gravar`, `rx_central_pode_limitar`, `rx_central_preparar`, `rx_central_quando`, `rx_central_recuperacao_usar`, `rx_central_registrar`, `rx_central_reiniciar`, `rx_central_resposta_bloqueio`, `rx_central_retomar`, `rx_central_senha_limite`, `rx_central_senha_recente`, `rx_central_sessao`, `rx_central_sha`, `rx_central_sorteio`, `rx_central_tela_agregados`, `rx_central_tela_avisos`, `rx_central_tela_chaves_api`, `rx_central_tela_cliente`, `rx_central_tela_clientes`, `rx_central_tela_dinheiro`, `rx_central_tela_funil`, `rx_central_tela_funil_completo`, `rx_central_tela_inicio`, `rx_central_tela_registro`, `rx_central_tela_sessoes`, `rx_central_tela_sistema`, `rx_central_tela_uso`, `rx_central_totp_abrir`, `rx_central_totp_ativo`, `rx_central_totp_cifrar`, `rx_central_totp_ok`, `rx_central_validar`, `rx_central_valor`, `rx_central_valor_mes`, `rx_central_whatsapp_gravar`, `rx_clinica_nunca_pagou`, `rx_clinica_teste_apagar_ja`, `rx_clinica_teste_remover`, `rx_html`, `rx_recursos`, `rx_recursos_cliente`, `rx_recursos_liberaveis`, `rx_totp_codigo`, `rx_valor_txt`.
- **P14** (129 nomes, 130 versões): `rx_central_prosp`, `rx_central_prosp_conversas`, `rx_central_prosp_motor`, `rx_central_prosp_prompt`, `rx_central_prosp_publicos`, `rx_prosp_acoes_motor`, `rx_prosp_agora`, `rx_prosp_amostra`, `rx_prosp_avisar_lead`, `rx_prosp_aviso`, `rx_prosp_avisos_enviados`, `rx_prosp_avisos_pegar`, `rx_prosp_busca_gravar` (2 versões: 3 e 4 argumentos), `rx_prosp_busca_proxima`, `rx_prosp_buscas_agendar`, `rx_prosp_chaves_ligadas`, `rx_prosp_classificacao_gravar`, `rx_prosp_classificar_pendentes`, `rx_prosp_clique`, `rx_prosp_codigo_lead`, `rx_prosp_config`, `rx_prosp_contam`, `rx_prosp_contar`, `rx_prosp_contato_situacao`, `rx_prosp_contato_tela`, `rx_prosp_contato_texto`, `rx_prosp_conversas_filtro`, `rx_prosp_creditos_mes`, `rx_prosp_creditos_publico_mes`, `rx_prosp_creditos_teto`, `rx_prosp_creditos_total_mes`, `rx_prosp_csv`, `rx_prosp_dia_util`, `rx_prosp_diferenca`, `rx_prosp_disparo_liberado`, `rx_prosp_diz_ser_pessoa`, `rx_prosp_duplicar`, `rx_prosp_envio_resultado`, `rx_prosp_envio_resultados`, `rx_prosp_evento_objetivo`, `rx_prosp_faixa_nota`, `rx_prosp_fora_da_saude`, `rx_prosp_foto_dia`, `rx_prosp_fuso_grupo`, `rx_prosp_fusos`, `rx_prosp_hoje`, `rx_prosp_ia_limpar`, `rx_prosp_ia_pedido`, `rx_prosp_ia_pendentes`, `rx_prosp_ia_preparar`, `rx_prosp_ia_resultado`, `rx_prosp_imutavel`, `rx_prosp_juntar`, `rx_prosp_lead_tela`, `rx_prosp_limpar`, `rx_prosp_lista`, `rx_prosp_listas_classificacao`, `rx_prosp_lote`, `rx_prosp_mais`, `rx_prosp_marcar_clientes`, `rx_prosp_margem`, `rx_prosp_medir`, `rx_prosp_mensagem_publico`, `rx_prosp_migrar_publicos`, `rx_prosp_modelo_ia`, `rx_prosp_motor`, `rx_prosp_motor_vivo`, `rx_prosp_na_janela`, `rx_prosp_nome_nivel3`, `rx_prosp_normal`, `rx_prosp_num`, `rx_prosp_numero_mudar`, `rx_prosp_numero_pedido_pegar`, `rx_prosp_numero_pedido_resultado`, `rx_prosp_numeros_estado`, `rx_prosp_numeros_vigiar`, `rx_prosp_obj`, `rx_prosp_orgao_publico`, `rx_prosp_padrao`, `rx_prosp_pausar_conjunto`, `rx_prosp_pedir`, `rx_prosp_preco_fora`, `rx_prosp_precos_oficiais`, `rx_prosp_preencher`, `rx_prosp_prompt`, `rx_prosp_prompt_alvo`, `rx_prosp_prompt_base`, `rx_prosp_prompt_conferir`, `rx_prosp_prompt_montado`, `rx_prosp_proximo_followup`, `rx_prosp_publico_conjuntos`, `rx_prosp_publico_em_uso`, `rx_prosp_publico_numeros`, `rx_prosp_publico_pedir_buscas`, `rx_prosp_quer_sair`, `rx_prosp_recebida`, `rx_prosp_regras_fixas`, `rx_prosp_regras_rodar`, `rx_prosp_relatorio`, `rx_prosp_reservar`, `rx_prosp_resp`, `rx_prosp_resultado`, `rx_prosp_resumo_inicio`, `rx_prosp_revisar_texto`, `rx_prosp_rotina_dia`, `rx_prosp_sair`, `rx_prosp_salvar`, `rx_prosp_simulacao_pegar`, `rx_prosp_simulacao_resultado`, `rx_prosp_sinal`, `rx_prosp_situacao_de`, `rx_prosp_somar_dias_uteis`, `rx_prosp_sortear_anuncio`, `rx_prosp_sugestao_pegar`, `rx_prosp_sugestao_resultado`, `rx_prosp_tel`, `rx_prosp_tel_do_jid`, `rx_prosp_tel_excluido`, `rx_prosp_tel_resumo`, `rx_prosp_teste`, `rx_prosp_teto_numero`, `rx_prosp_texto_sem_dados`, `rx_prosp_tokens_resultado`, `rx_prosp_tokens_testar`, `rx_prosp_travas`, `rx_prosp_uf_grupo`, `rx_prosp_validar`, `rx_prosp_valor_reais`, `rx_prosp_webhook_url`.
- **P15** (10 nomes): `rx_central_demonstracoes`, `rx_demonstracao_aparelho`, `rx_demonstracao_codigo`, `rx_demonstracao_limpar`, `rx_demonstracao_link`, `rx_demonstracao_mensagem_pronta`, `rx_demonstracao_publico`, `rx_demonstracao_site`, `rx_demonstracao_situacao`, `rx_demonstracao_texto`.
- **P16** (15 nomes): `rx_api_autorizar`, `rx_api_chave_criar`, `rx_api_chave_revogar`, `rx_api_mensagem`, `rx_aviso_agenda`, `rx_aviso_consulta`, `rx_aviso_destino_definir`, `rx_aviso_destino_desligar`, `rx_aviso_iso`, `rx_aviso_ligado`, `rx_aviso_registrar`, `rx_hmac_sha256`, `rx_marcar_envio`, `rx_nao_contatar`, `rx_reservar_envio`.
- **P17** (8 nomes, 9 versões): `rx_aplicar_sql`, `rx_central_aviso_gravar` (2 versões: 3 e 4 argumentos), `rx_central_falha_gravar`, `rx_publicacao`, `rx_push_anotar`, `rx_push_destinos`, `rx_push_endpoint_ok`, `rx_push_publica_gravar`.
- **P18** (5 nomes): `rx_central_email`, `rx_email_moldura`, `rx_email_painel_novo`, `rx_email_visual`, `rx_painel_email`.
- **P19** (16 nomes): `rx_cadastro_campos_pessoais`, `rx_cadastro_cinco_anos`, `rx_central_limpar`, `rx_chatwoot_antigos_apagados`, `rx_chatwoot_antigos_estado`, `rx_chatwoot_antigos_registrar`, `rx_chatwoot_contatos_filtrar`, `rx_clinica_apagar`, `rx_conta_exclusao_achar`, `rx_conta_exclusao_caso`, `rx_conta_exclusao_confirmar`, `rx_conta_exclusao_pedir`, `rx_conta_exclusao_ver`, `rx_limpeza_prazos`, `rx_paciente_excluir`, `rx_painel_dados_exportar`.

## Uma falha do CI neste PR (bug do teste, não do sistema)

O "Cenários e testes" falhou uma vez neste PR (o commit `792f666`) no `51_publico_fixo_limite.json`: "faltou: Clínica
Inventada|5541988882001|maps|enviado". Não depende da hora: passou aqui no mesmo horário e em todas as outras rodadas do CI.
A causa está na consulta do fim do cenário (`_depois_sql`): `id NOT LIKE 'PX-F%'`, posta para esconder os 15 leads de
fixo que o próprio cenário cria (`PX-F0001` a `PX-F0015`). O código de um lead novo é sorteado pela
`rx_prosp_codigo_lead` ("PX-" + 5 letras de um alfabeto de 24 que inclui o F): em cerca de 1 rodada a cada 24, o lead
da Clínica Inventada ganhava um código começando com F e a consulta o escondia. O sistema fez o certo (a mensagem saiu para
a Clínica Inventada); o teste é que olhava errado. Prova: com a `rx_prosp_codigo_lead` trocada por uma que devolve sempre
"PX-FACDE", o cenário falha igual ao CI; sem o filtro, passa. A correção tira o filtro do código no
`51_publico_fixo_limite.json` e no `51_publico_fixo_conferido.json` (que tinha o mesmo risco). Os 15 leads de fixo
continuam fora da conta, porque estão "sem_whatsapp" e a consulta só conta "enviado". O sistema não muda.

## Notas para outras camadas (não são bug do banco)

- **Camada 7 (documentos):** o comentário da tabela `painel_push` (`sql/082`) diz que ela sai "com a clínica
  (`rx_clinica_apagar`)". Na verdade sai pela chave estrangeira, quando a `rx_painel_limpar` do 03 apaga as pessoas da
  clínica com os dados apagados (até 1 dia depois). A guarda não muda (a linha só tem o endereço do aparelho); é só o
  texto do comentário, que não se edita num SQL aplicado.

## Os testes depois da correção

`node scripts/rodar_testes.mjs`: tudo verde: banco-modelo com o `sql/088`, o `sql/089` e o `sql/090`, o `sql/090` aplicado de novo, 850 cenários sem falha (os dois `51_publico_fixo_*` com a consulta corrigida), os 17 testes de SQL (os 3 novos inclusive), publicação, assinaturas, notificações e a trava do e-mail da Central. No CI, o "Cenários e testes" ficou verde no commit `bd93a6a`.
`node scripts/verificar.mjs`: "Tudo certo (34 workflows)".

## Retomada de 2026-11-18

Este relatório ficou desatualizado: desde a base (`08d368e`), entraram os `sql/091` a `sql/102` (o `sql/088` a `sql/090`
são deste próprio pente fino). As peças mudaram assim (recontado no banco-modelo de 18/11/2026):

- **SQL:** 102 (eram 87); os novos foram lidos por inteiro, cada função comparada com a versão anterior dela.
- **Tabelas:** 103 com dono (eram 109). Entrou `assistente_propostas` (`sql/094`, P10). Saíram `painel_reenvios`
  (`sql/100`), `prosp_sugestoes_pedidos` (`sql/095`) e as 5 `demonstrac*` (`sql/102`, DEC-214).
- **Funções:** 441 com dono (eram 449). Entraram `rx_assistente_ajuste_*` (4), `rx_central_ia_caminho_aviso`,
  `rx_clinica_apagar_ja`, `rx_dados_clinica_csv` e `rx_csv_celula`. Saíram as 10 das demonstrações, `rx_painel_reenvio`,
  `rx_email_painel_novo`, `rx_prosp_creditos_mes`, `rx_prosp_migrar_publicos`, `rx_prosp_sugestao_pegar`,
  `rx_prosp_sugestao_resultado` e as assinaturas antigas com o token do painel (`sql/101`).
- **Prazos:** 26 linhas no `banco.md` (as duas das demonstrações saíram).

Resultado da retomada no banco: **sem bug** (1 decisão do Jean, D-R1, a reativação do plano anual à vista). Detalhes no
[relatório da retomada](2026-11-18-pente-fino-retomada.md).
