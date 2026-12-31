SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/288 · Saem a foto do dia, os dados do GitHub na Central e as funções que ninguém chama (DEC-509).
-- O que é:
--   1) a foto diária dos números (rx_central_foto_dia) e a coleta do GitHub (rx_central_github_gravar): as leituras da Central ficam sem
--      "receita_12_meses", "ultima_foto_indicadores" e "github", e a chave tela_sistema_github sai;
--   2) o que a foto fazia além da foto fica: a anotação do que entrou e saiu da receita no dia (rx_receita_movimentar, sql/272) passa à
--      rodada do 44, na mesma hora de antes, as 23h50, antes do CRM e sem depender das chaves dele;
--   3) os contatos antigos do Chatwoot (sql/062, DEC-149): a limpeza terminou em novembro; saem as 3 funções e a chave dela;
--   4) o app autenticador da Central (sql/082), desligado desde o sql/083 (DEC-186): saem as 5 funções e os trechos que as chamavam. A
--      entrada (e-mail, senha e o código no e-mail de cadastro) não muda;
--   5) funções sem quem chame: a rx_ia_claude_termos_ok, as duas rx_termos_aceite_whatsapp* e as formas antigas, com menos argumentos,
--      da rx_central_aviso_gravar, da rx_mensagem_reservar e da rx_maria_saida_resultado.
-- Apaga dado: não. As tabelas ficam (indicadores_dia, central_github, central_recuperacao e as colunas totp_* da central_acesso); saem só
--   duas linhas de ajuste da central_config, as duas em SIM: tela_sistema_github e chatwoot_contatos_antigos.
-- Quem usa: o 04 (a Central) e o 44 (a rodada). Pode rodar de novo: sim. Sem CASCADE: se algo ainda depender delas, para com erro.
-- Voltar atrás: cada função que saiu, pela definição do último arquivo que a cria: 272 (a foto), 027 (o GitHub), 079 (os contatos antigos),
--   082 e 083 (o app autenticador), 168 (a termos_ok), 169 (o aceite pelo WhatsApp).
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1 e 4) os trechos que saem das funções que ficam
-- Cada linha: a função, o trecho que sai, o que entra no lugar e a palavra que prova que ele já saiu (para poder rodar de novo).
DO $do$
DECLARE t record; v text;
BEGIN
  FOR t IN SELECT * FROM (VALUES
    (1, 'rx_central_tela_sistema()', $a$    'ultima_foto_indicadores', (SELECT max(criado_em) FROM indicadores_dia),
$a$, '', 'indicadores_dia'),
    (2, 'rx_central_tela_sistema()', $a$,
    'github', CASE WHEN rx_central_cfg('tela_sistema_github') = 'SIM'
                   THEN (SELECT jsonb_build_object('dados', dados, 'recebido_em', recebido_em) FROM central_github WHERE id = 1) END)$a$, ')', 'central_github'),
    (3, 'rx_central_tela_dinheiro_ind()', $a$,
    'receita_12_meses', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'receita_mensal', dados->'receita_mensal', 'pagantes', dados->'pagantes_no_ar') ORDER BY dia), '[]')
                           FROM indicadores_dia WHERE dia > rx_central_hoje() - 365 AND extract(day FROM dia + 1) = 1))$a$, ')', 'indicadores_dia'),
    (4, 'rx_central_ia_chaves()', $a$'tela_sistema_github', $a$, '', 'tela_sistema_github'),
    (5, 'rx_central_novo_codigo(text,text,text)', $a$  -- sql/082 (DEC-180): com o app autenticador ativado, o desafio é conferido pelo código do app (marca 'totp'); nada vai
  -- por e-mail e nenhum código é sorteado.
  IF rx_central_totp_ativo() THEN
    INSERT INTO central_desafios (hash, finalidade, codigo_hash, expira_em) VALUES (rx_central_sha(v_desafio), p_finalidade, 'totp', now() + interval '10 minutes');
    PERFORM rx_central_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade, 'app', true), p_ip, p_nav, NULL);
    RETURN jsonb_build_object('desafio', v_desafio, 'codigo', NULL, 'totp', true);
  END IF;
$a$, '', 'totp'),
    (6, 'rx_central_codigo_conferir(text,text,text,text,text)', $a$  -- sql/082 (DEC-180): desafio do app autenticador: vale o código do app (30 s, um passo antes e um depois, nunca o
  -- mesmo duas vezes) ou um dos 10 códigos de recuperação (uso único).
  IF dz.codigo_hash = 'totp' THEN
    IF rx_central_totp_ok(v_cod) OR rx_central_recuperacao_usar(p_codigo) THEN
      UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
      RETURN NULL;
    END IF;
    v_cod := 'x';   -- errado: segue a contagem de tentativas abaixo
  END IF;
$a$, '', 'rx_central_totp_ok'),
    (7, 'rx_central_codigo_conferir(text,text,text,text,text)', $a$ OR dz.codigo_hash = 'totp'$a$, '', 'totp'),
    (8, 'rx_central_extra(text,text,jsonb,text,text)', $a$  -- ---- o app autenticador saiu (DEC-186): o código de entrada vai para o e-mail de cadastro.
  ELSIF p_acao IN ('totp_estado', 'totp_iniciar', 'totp_codigos_novos', 'totp_ativar') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'ativo', false,
      'mensagem', 'A Central não usa mais app autenticador: o código de entrada chega no e-mail de cadastro.'));
$a$, '', 'totp')
  ) AS x(ordem, funcao, sai, entra, prova) ORDER BY ordem LOOP
    v := pg_get_functiondef(t.funcao::regprocedure);
    IF strpos(v, t.sai) > 0 THEN
      EXECUTE replace(v, t.sai, t.entra);
    ELSIF strpos(v, t.prova) > 0 THEN
      RAISE EXCEPTION 'sql/288: a % mudou e o trecho % não está como se esperava; nada foi alterado.', t.funcao, t.ordem;
    END IF;
  END LOOP;
END $do$;

-- ============================================================ 2) o que entrou e saiu da receita, às 23h50, sem a foto
-- A receita vem antes do CRM e não depende das chaves dele; cada parte num bloco próprio: a que falha se desfaz sozinha, a outra fica
-- gravada, e a falha vira um aviso em Falhas, um por dia (o nó do 44 "continua se falhar", e o erro solto não avisaria ninguém).
CREATE OR REPLACE FUNCTION rx_crm_rodada() RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_falhas text[] := '{}'; f text;
BEGIN
  UPDATE crm_rodada SET em = now() WHERE id = 1 AND (em IS NULL OR em < now() - interval '270 seconds');
  IF NOT FOUND THEN RETURN false; END IF;
  -- sql/288 (DEC-509): o que mudou na receita no dia, no fim dele (o que mudou e voltou no mesmo dia não entra). Sem mudança, nada é gravado.
  IF (now() AT TIME ZONE 'America/Sao_Paulo')::time >= '23:50' THEN
    BEGIN
      PERFORM pg_advisory_xact_lock(hashtext('rx_crm'));   -- a ordem das travas da rx_central_crm: a do CRM, depois a da receita
      PERFORM rx_receita_movimentar();
    EXCEPTION WHEN OTHERS THEN
      v_falhas := v_falhas || ('⚠️ Receita: o que entrou e saiu hoje não foi anotado às 23h50 (código ' || SQLSTATE || ').');
    END;
  END IF;
  IF rx_crm_ligado() THEN
    BEGIN
      PERFORM rx_crm_sincronizar();
    EXCEPTION WHEN OTHERS THEN
      v_falhas := v_falhas || ('⚠️ CRM dos leads: a rodada do 44 falhou (código ' || SQLSTATE || '). Tenta de novo a cada 5 minutos.');
    END;
  END IF;
  FOREACH f IN ARRAY v_falhas LOOP
    IF NOT EXISTS (SELECT 1 FROM central_avisos WHERE categoria = 'falhas' AND texto = f AND (recebido_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()) THEN
      PERFORM rx_central_aviso_gravar('falhas', 'outro', '', f);
    END IF;
  END LOOP;
  RETURN rx_crm_ligado();
END $$;

-- ============================================================ 1, 3, 4 e 5) as funções que saem
DROP FUNCTION IF EXISTS rx_central_foto_dia();
DROP FUNCTION IF EXISTS rx_central_github_gravar(jsonb);
DROP FUNCTION IF EXISTS rx_chatwoot_antigos_estado();
DROP FUNCTION IF EXISTS rx_chatwoot_antigos_registrar(text, jsonb, integer, boolean);
DROP FUNCTION IF EXISTS rx_chatwoot_antigos_apagados(integer);
DROP FUNCTION IF EXISTS rx_central_recuperacao_usar(text);
DROP FUNCTION IF EXISTS rx_central_totp_ok(text, boolean);
DROP FUNCTION IF EXISTS rx_central_totp_abrir(text);
DROP FUNCTION IF EXISTS rx_central_totp_ativo();
DROP FUNCTION IF EXISTS rx_totp_codigo(bytea, bigint);
DROP FUNCTION IF EXISTS rx_termos_aceite_whatsapp_texto(text, text);
DROP FUNCTION IF EXISTS rx_termos_aceite_whatsapp(text, timestamptz);
DROP FUNCTION IF EXISTS rx_ia_claude_termos_ok(text);
DROP FUNCTION IF EXISTS rx_central_aviso_gravar(text, text, text);
DROP FUNCTION IF EXISTS rx_mensagem_reservar(text, text, text);
DROP FUNCTION IF EXISTS rx_maria_saida_resultado(uuid, integer);

COMMENT ON FUNCTION rx_crm_rodada() IS 'A rodada do CRM pelo 44: a cada 5 minutos, o CRM, com a tela ou a crm_maria ligada (sql/273, DEC-485); das 23h50 à meia-noite, antes dele e sem depender das chaves, o que entrou e saiu da receita no dia (rx_receita_movimentar). A falha de um não desfaz o outro e vira um aviso em Falhas, um por dia (sql/288, DEC-509).';
COMMENT ON FUNCTION rx_central_extra(text, text, jsonb, text, text) IS 'Os avisos com texto (DEC-179) e as notificações no aparelho (DEC-181) da Central (sql/082, #225); o estado da falha no avisos_ver, sql/189 (DEC-346); aberta, voltou ou fechada, sql/192 (DEC-349); a falha que fecha à mão (fecha_a_mao), sql/217 (DEC-401); os não lidos ou o Histórico (historico) e as vezes do aviso, sql/220 (DEC-404); o app autenticador saiu, sql/288 (DEC-509). Quem usa: workflow 04.';

-- As duas chaves que ninguém mais lê
DELETE FROM central_config WHERE chave IN ('tela_sistema_github', 'chatwoot_contatos_antigos');
