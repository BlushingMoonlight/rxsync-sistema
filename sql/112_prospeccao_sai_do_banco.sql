-- sql/112: apaga do banco o que sobrou da prospecção (DEC-224, #295; o último PR do trabalho). APAGA DADO EM PRODUÇÃO.
-- Precisa do ok do Jean e do snapshot da Hostinger do dia antes do Merge (DEC-222). Os dados não são exportados (como na
-- DEC-221). Desde o sql/109 nada usa o que sai aqui: os workflows 50 a 54 foram arquivados e a Central não chama mais
-- essas funções.
-- O que é, nesta ordem (sem CASCADE: se algo de fora ainda dependesse de um objeto, o DROP falharia e nada seria aplicado):
--   1) os 3 gatilhos (prosp_versoes_imutavel, prosp_prompts_imutavel e prosp_mensagens_publico);
--   2) as 126 funções rx_prosp_* e rx_central_prosp* (as 2 dos gatilhos inclusive), antes das tabelas porque algumas
--      recebem o tipo de uma tabela;
--   3) as 27 tabelas prosp_* (contatos, leads, mensagens, conversas, campanhas, públicos, números, regras, custos,
--      indicadores e o resto), das que são referenciadas por último; os índices, as chaves e as sequências próprias saem
--      junto com a tabela;
--   4) as 5 sequências soltas prosp_seq_* (os códigos de campanha, conjunto, anúncio, público e número);
--   5) as colunas cadastro.origem_clique (sql/073) e cadastro.origem_campanha (sql/086) (decisão do Jean: saem também);
--   6) as 8 chaves da prospecção na central_config, os avisos dela na central de avisos (tipos prosp_* e os antigos de
--      tipo "outro" com o texto "Prospecção…") e as linhas do registro da Central da prospecção (as ações prosp_*, ligar
--      e desligar as chaves dela e os erros dessas ações);
--   7) a conferência: nada com prosp sobra (tabela, índice, sequência, função, gatilho, coluna, chave, aviso, registro) e o
--      que fica (a Central, o cadastro, as chaves do preço da IA) continua.
-- Rastreio de 01/12/2026 no banco-modelo com todos os sql/ até o 111: nenhuma visão, nenhuma política e nenhuma chave
--   estrangeira de fora aponta para as prosp_*; nenhuma função de fora as cita (conferido pelo sql/109); as chaves
--   estrangeiras entre elas definem a ordem do passo 3.
-- Cópias: o snapshot da Hostinger do dia vence em 20 dias, e as cópias semanais se renovam em até 2 semanas; depois disso
--   os contatos não existem mais em lugar nenhum (o prazo exato está no PR).
-- Quem usa: ninguém (por isso sai). Pode rodar de novo: DROP ... IF EXISTS, DELETE e a conferência valem nas duas vezes.
-- Revert: não tem (os dados não voltam).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) os 3 gatilhos (as funções deles saem no passo 2)
DROP TRIGGER IF EXISTS prosp_versoes_imutavel ON prosp_versoes;
DROP TRIGGER IF EXISTS prosp_prompts_imutavel ON prosp_prompts;
DROP TRIGGER IF EXISTS prosp_mensagens_publico ON prosp_mensagens;

-- ============================================================ 2) as 126 funções da prospecção (sem CASCADE; antes das tabelas, porque algumas usam o tipo delas)
DROP FUNCTION IF EXISTS rx_central_prosp(text,jsonb,bigint,text,text);
DROP FUNCTION IF EXISTS rx_central_prosp_conversas(text,jsonb,bigint,text,text);
DROP FUNCTION IF EXISTS rx_central_prosp_motor(text,jsonb,bigint,text,text);
DROP FUNCTION IF EXISTS rx_central_prosp_prompt(text,jsonb,bigint,text,text);
DROP FUNCTION IF EXISTS rx_central_prosp_publicos(text,jsonb,bigint,text,text);
DROP FUNCTION IF EXISTS rx_prosp_acoes_motor();
DROP FUNCTION IF EXISTS rx_prosp_agora();
DROP FUNCTION IF EXISTS rx_prosp_amostra(numeric,numeric);
DROP FUNCTION IF EXISTS rx_prosp_avisar_lead(prosp_leads,text,text);
DROP FUNCTION IF EXISTS rx_prosp_aviso(text);
DROP FUNCTION IF EXISTS rx_prosp_avisos_enviados(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_avisos_pegar();
DROP FUNCTION IF EXISTS rx_prosp_busca_gravar(bigint,jsonb,boolean);
DROP FUNCTION IF EXISTS rx_prosp_busca_gravar(bigint,jsonb,boolean,boolean);
DROP FUNCTION IF EXISTS rx_prosp_busca_proxima();
DROP FUNCTION IF EXISTS rx_prosp_buscas_agendar();
DROP FUNCTION IF EXISTS rx_prosp_chaves_ligadas();
DROP FUNCTION IF EXISTS rx_prosp_classificacao_gravar(text,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_classificar_pendentes();
DROP FUNCTION IF EXISTS rx_prosp_clique(text);
DROP FUNCTION IF EXISTS rx_prosp_codigo_lead();
DROP FUNCTION IF EXISTS rx_prosp_config(text,text);
DROP FUNCTION IF EXISTS rx_prosp_contam(integer,text,text,timestamp with time zone);
DROP FUNCTION IF EXISTS rx_prosp_contar(date,date);
DROP FUNCTION IF EXISTS rx_prosp_contato_situacao(prosp_contatos,boolean);
DROP FUNCTION IF EXISTS rx_prosp_contato_tela(prosp_contatos,prosp_publico_contatos);
DROP FUNCTION IF EXISTS rx_prosp_contato_texto(text,text,text,text);
DROP FUNCTION IF EXISTS rx_prosp_conversas_filtro(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_creditos_publico_mes(text);
DROP FUNCTION IF EXISTS rx_prosp_creditos_teto();
DROP FUNCTION IF EXISTS rx_prosp_creditos_total_mes();
DROP FUNCTION IF EXISTS rx_prosp_csv(text);
DROP FUNCTION IF EXISTS rx_prosp_dia_util(date);
DROP FUNCTION IF EXISTS rx_prosp_diferenca(jsonb,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_disparo_liberado();
DROP FUNCTION IF EXISTS rx_prosp_diz_ser_pessoa(text);
DROP FUNCTION IF EXISTS rx_prosp_duplicar(text,text,text,text);
DROP FUNCTION IF EXISTS rx_prosp_envio_resultado(bigint,boolean,text,text,text,integer);
DROP FUNCTION IF EXISTS rx_prosp_envio_resultados(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_evento_objetivo(text);
DROP FUNCTION IF EXISTS rx_prosp_faixa_nota(numeric);
DROP FUNCTION IF EXISTS rx_prosp_fora_da_saude(text,text);
DROP FUNCTION IF EXISTS rx_prosp_foto_dia(date);
DROP FUNCTION IF EXISTS rx_prosp_fuso_grupo(text);
DROP FUNCTION IF EXISTS rx_prosp_fusos();
DROP FUNCTION IF EXISTS rx_prosp_hoje();
DROP FUNCTION IF EXISTS rx_prosp_ia_limpar(text,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_ia_pedido(text,text,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_ia_pendentes();
DROP FUNCTION IF EXISTS rx_prosp_ia_preparar(text,bigint);
DROP FUNCTION IF EXISTS rx_prosp_ia_resultado(text,bigint,jsonb,text);
DROP FUNCTION IF EXISTS rx_prosp_imutavel();
DROP FUNCTION IF EXISTS rx_prosp_juntar(jsonb,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_lead_tela(prosp_leads);
DROP FUNCTION IF EXISTS rx_prosp_limpar();
DROP FUNCTION IF EXISTS rx_prosp_lista(jsonb,integer,integer);
DROP FUNCTION IF EXISTS rx_prosp_listas_classificacao();
DROP FUNCTION IF EXISTS rx_prosp_lote();
DROP FUNCTION IF EXISTS rx_prosp_mais(jsonb,text);
DROP FUNCTION IF EXISTS rx_prosp_marcar_clientes();
DROP FUNCTION IF EXISTS rx_prosp_margem(numeric,numeric);
DROP FUNCTION IF EXISTS rx_prosp_medir(text,text,text,integer);
DROP FUNCTION IF EXISTS rx_prosp_mensagem_publico();
DROP FUNCTION IF EXISTS rx_prosp_modelo_ia();
DROP FUNCTION IF EXISTS rx_prosp_motor();
DROP FUNCTION IF EXISTS rx_prosp_motor_vivo();
DROP FUNCTION IF EXISTS rx_prosp_na_janela(jsonb,timestamp with time zone);
DROP FUNCTION IF EXISTS rx_prosp_nome_nivel3(text,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_normal(numeric);
DROP FUNCTION IF EXISTS rx_prosp_num(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_numero_mudar(integer,text,text);
DROP FUNCTION IF EXISTS rx_prosp_numero_pedido_pegar(bigint);
DROP FUNCTION IF EXISTS rx_prosp_numero_pedido_resultado(bigint,boolean,text,text,text);
DROP FUNCTION IF EXISTS rx_prosp_numeros_estado(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_numeros_vigiar();
DROP FUNCTION IF EXISTS rx_prosp_obj(text,text);
DROP FUNCTION IF EXISTS rx_prosp_orgao_publico(text,text);
DROP FUNCTION IF EXISTS rx_prosp_padrao(text);
DROP FUNCTION IF EXISTS rx_prosp_pausar_conjunto(text,integer,numeric,text);
DROP FUNCTION IF EXISTS rx_prosp_pedir(integer,text,bigint);
DROP FUNCTION IF EXISTS rx_prosp_preco_fora(text);
DROP FUNCTION IF EXISTS rx_prosp_precos_oficiais();
DROP FUNCTION IF EXISTS rx_prosp_preencher(text,prosp_leads,text);
DROP FUNCTION IF EXISTS rx_prosp_prompt(jsonb,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_prompt_alvo(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_prompt_base(jsonb,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_prompt_conferir(text,text);
DROP FUNCTION IF EXISTS rx_prosp_prompt_montado(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_proximo_followup(prosp_leads,integer);
DROP FUNCTION IF EXISTS rx_prosp_publico_conjuntos(text);
DROP FUNCTION IF EXISTS rx_prosp_publico_em_uso(text);
DROP FUNCTION IF EXISTS rx_prosp_publico_numeros(text);
DROP FUNCTION IF EXISTS rx_prosp_publico_pedir_buscas(text,text);
DROP FUNCTION IF EXISTS rx_prosp_quer_sair(text,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_recebida(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_regras_fixas(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_regras_rodar();
DROP FUNCTION IF EXISTS rx_prosp_relatorio(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_reservar(prosp_leads,text,text,bigint,integer,integer);
DROP FUNCTION IF EXISTS rx_prosp_resp(boolean,jsonb,text);
DROP FUNCTION IF EXISTS rx_prosp_resultado(prosp_leads);
DROP FUNCTION IF EXISTS rx_prosp_resumo_inicio();
DROP FUNCTION IF EXISTS rx_prosp_revisar_texto(text,text,integer,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_rotina_dia();
DROP FUNCTION IF EXISTS rx_prosp_sair(text,text);
DROP FUNCTION IF EXISTS rx_prosp_salvar(text,jsonb,text);
DROP FUNCTION IF EXISTS rx_prosp_simulacao_pegar(bigint);
DROP FUNCTION IF EXISTS rx_prosp_simulacao_resultado(bigint,jsonb,text);
DROP FUNCTION IF EXISTS rx_prosp_sinal(text);
DROP FUNCTION IF EXISTS rx_prosp_situacao_de(text,text);
DROP FUNCTION IF EXISTS rx_prosp_somar_dias_uteis(date,integer);
DROP FUNCTION IF EXISTS rx_prosp_sortear_anuncio(text);
DROP FUNCTION IF EXISTS rx_prosp_tel(text);
DROP FUNCTION IF EXISTS rx_prosp_tel_do_jid(text);
DROP FUNCTION IF EXISTS rx_prosp_tel_excluido(text);
DROP FUNCTION IF EXISTS rx_prosp_tel_resumo(text);
DROP FUNCTION IF EXISTS rx_prosp_teste(numeric,numeric,numeric,numeric);
DROP FUNCTION IF EXISTS rx_prosp_teto_numero(prosp_numeros);
DROP FUNCTION IF EXISTS rx_prosp_texto_sem_dados(text,text);
DROP FUNCTION IF EXISTS rx_prosp_tokens_resultado(jsonb);
DROP FUNCTION IF EXISTS rx_prosp_tokens_testar();
DROP FUNCTION IF EXISTS rx_prosp_travas();
DROP FUNCTION IF EXISTS rx_prosp_uf_grupo(text);
DROP FUNCTION IF EXISTS rx_prosp_validar(text,jsonb,jsonb);
DROP FUNCTION IF EXISTS rx_prosp_valor_reais(text);
DROP FUNCTION IF EXISTS rx_prosp_webhook_url();

-- ============================================================ 3) as 27 tabelas prosp_* (sem CASCADE; as referenciadas por último)
DROP TABLE IF EXISTS prosp_abordados;
DROP TABLE IF EXISTS prosp_ajustes;
DROP TABLE IF EXISTS prosp_anotacoes;
DROP TABLE IF EXISTS prosp_avisos;
DROP TABLE IF EXISTS prosp_buscas;
DROP TABLE IF EXISTS prosp_classificacoes;
DROP TABLE IF EXISTS prosp_custos;
DROP TABLE IF EXISTS prosp_indicadores_dia;
DROP TABLE IF EXISTS prosp_mensagens;
DROP TABLE IF EXISTS prosp_nao_contatar;
DROP TABLE IF EXISTS prosp_numeros_pedidos;
DROP TABLE IF EXISTS prosp_numeros_segredos;
DROP TABLE IF EXISTS prosp_publico_contatos;
DROP TABLE IF EXISTS prosp_regras_disparos;
DROP TABLE IF EXISTS prosp_relatorios;
DROP TABLE IF EXISTS prosp_simulacoes;
DROP TABLE IF EXISTS prosp_sinais;
DROP TABLE IF EXISTS prosp_versoes;
DROP TABLE IF EXISTS prosp_contatos;
DROP TABLE IF EXISTS prosp_leads;
DROP TABLE IF EXISTS prosp_prompts;
DROP TABLE IF EXISTS prosp_publicos;
DROP TABLE IF EXISTS prosp_regras;
DROP TABLE IF EXISTS prosp_anuncios;
DROP TABLE IF EXISTS prosp_conjuntos;
DROP TABLE IF EXISTS prosp_campanhas;
DROP TABLE IF EXISTS prosp_numeros;

-- ============================================================ 4) as 5 sequências soltas
DROP SEQUENCE IF EXISTS prosp_seq_anuncio;
DROP SEQUENCE IF EXISTS prosp_seq_campanha;
DROP SEQUENCE IF EXISTS prosp_seq_conjunto;
DROP SEQUENCE IF EXISTS prosp_seq_numero;
DROP SEQUENCE IF EXISTS prosp_seq_publico;

-- ============================================================ 5) as colunas de origem do cadastro
ALTER TABLE cadastro DROP COLUMN IF EXISTS origem_clique;
ALTER TABLE cadastro DROP COLUMN IF EXISTS origem_campanha;

-- ============================================================ 6) chaves, avisos e registro da prospecção
DELETE FROM central_config WHERE chave IN ('tela_prospeccao', 'editar_prospeccao', 'editar_numeros_prospeccao', 'prosp_busca', 'prosp_ia',
                                           'prosp_disparo', 'prosp_politica_v10', 'prosp_balanceamento');
DELETE FROM central_avisos WHERE tipo LIKE 'prosp\_%' OR (tipo = 'outro' AND texto LIKE 'Prospecção%');
DELETE FROM central_registro WHERE evento LIKE 'prosp\_%' OR evento LIKE 'ligar\_chave\_prosp%'
   OR (evento = 'chave' AND COALESCE(detalhe->>'chave', '') LIKE 'prosp\_%')
   OR (evento = 'erro_interno' AND COALESCE(detalhe->>'acao', '') LIKE 'prosp\_%');

-- ============================================================ 7) conferência (desfaz tudo se falhar)
DO $$
DECLARE v_sobra text;
BEGIN
  SELECT string_agg(c.relname, ', ' ORDER BY c.relname) INTO v_sobra
    FROM pg_class c JOIN pg_namespace s ON s.oid = c.relnamespace WHERE s.nspname = 'public' AND c.relname LIKE 'prosp%';
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/112: sobrou tabela, índice ou sequência da prospecção: %. Nada foi aplicado.', v_sobra; END IF;
  SELECT string_agg(p.oid::regprocedure::text, ', ' ORDER BY 1) INTO v_sobra
    FROM pg_proc p JOIN pg_namespace s ON s.oid = p.pronamespace WHERE s.nspname = 'public' AND (p.proname ~ 'prosp' OR p.prosrc ~* 'prosp');
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/112: sobrou função da prospecção (ou que a cita): %. Nada foi aplicado.', v_sobra; END IF;
  SELECT string_agg(t.tgname, ', ') INTO v_sobra FROM pg_trigger t WHERE NOT t.tgisinternal AND t.tgname ~ 'prosp';
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/112: sobrou gatilho da prospecção: %. Nada foi aplicado.', v_sobra; END IF;
  IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND column_name IN ('origem_clique', 'origem_campanha')) THEN
    RAISE EXCEPTION 'sql/112: sobrou a coluna de origem do clique ou da campanha. Nada foi aplicado.';
  END IF;
  IF EXISTS (SELECT 1 FROM central_config WHERE chave ~ 'prosp') OR EXISTS (SELECT 1 FROM central_avisos WHERE tipo LIKE 'prosp\_%')
     OR EXISTS (SELECT 1 FROM central_avisos WHERE tipo = 'outro' AND texto LIKE 'Prospecção%')
     OR EXISTS (SELECT 1 FROM central_registro WHERE evento LIKE 'prosp\_%' OR evento LIKE 'ligar\_chave\_prosp%'
                  OR (evento = 'chave' AND COALESCE(detalhe->>'chave', '') LIKE 'prosp\_%')
                  OR (evento = 'erro_interno' AND COALESCE(detalhe->>'acao', '') LIKE 'prosp\_%')) THEN
    RAISE EXCEPTION 'sql/112: sobrou chave, aviso ou registro da prospecção. Nada foi aplicado.';
  END IF;
  -- O que fica continua.
  IF to_regclass('public.cadastro') IS NULL OR to_regclass('public.central_config') IS NULL
     OR to_regprocedure('public.rx_central(text, text, jsonb, text, text)') IS NULL
     OR (SELECT count(*) FROM central_config WHERE chave IN ('preco_mil_tokens_entrada', 'preco_mil_tokens_saida')) <> 2 THEN
    RAISE EXCEPTION 'sql/112: falta algo que fica (cadastro, central_config, rx_central ou as chaves do preço da IA). Nada foi aplicado.';
  END IF;
END $$;
