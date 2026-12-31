SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/289 · A cópia do banco a cada 2 dias: o registro, o aviso de atraso e a lista de quem foi apagado (DEC-511).
-- O que é:
--   1) copias_banco: uma linha só, com o último sinal da tarefa e a última cópia boa. A tarefa é a do Dokploy, de hora em hora
--      (instalacao/copia.sh); o 44 confere e, com atraso, avisa pelo 02, em Alertas: a Central, o aparelho e o e-mail, um por dia (rx_copia_aviso);
--   2) clinicas_exclusoes: a clínica com os dados apagados, só o código e a hora (o par da pacientes_exclusoes), gravada pela
--      rx_clinica_apagar; e o paciente que tinha sido juntado ao que se apagou, na pacientes_exclusoes, pela rx_paciente_excluir;
--   3) rx_copia_apagados: as duas listas dos últimos 40 dias, que a tarefa guarda num arquivo ao lado das cópias; rx_copia_tirar: na
--      cópia que volta, apaga de novo cada um. A clínica volta como "Excluir agora", e o 31 termina, como na exclusão pela Central.
-- Quem usa: instalacao/copia.sh (no contêiner do Postgres) e o 44. Sem a tarefa ligada, nada avisa.
-- Apaga dado: não aqui; a rx_copia_tirar só apaga no banco da volta, que tem outro nome. Pode rodar de novo: sim.
-- Mudadas só no trecho (um SQL futuro parte desta versão): rx_clinica_apagar (sql/207) e rx_paciente_excluir (sql/069).
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE TABLE IF NOT EXISTS copias_banco (
  id        int         PRIMARY KEY DEFAULT 1 CHECK (id = 1),   -- uma linha só
  comecou_em timestamptz NOT NULL DEFAULT now(),                 -- a primeira rodada da tarefa (ou a última volta de uma cópia)
  sinal_em  timestamptz NOT NULL DEFAULT now(),                 -- a última rodada; dentro de uma cópia, a hora em que ela começou
  copia_em  timestamptz,                                        -- a última cópia boa
  falha     text        NOT NULL DEFAULT '',                    -- por que a última tentativa falhou (texto fixo do copia.sh); vazio = boa
  falha_em  timestamptz,                                        -- quando falhou
  avisado_em timestamptz                                        -- o último aviso de atraso
);
COMMENT ON TABLE copias_banco IS 'A cópia do banco a cada 2 dias: o último sinal da tarefa do Dokploy e a última cópia boa (sql/289, DEC-511).';

CREATE TABLE IF NOT EXISTS clinicas_exclusoes (
  cliente_id  text        PRIMARY KEY,                          -- o código da clínica com os dados apagados
  excluido_em timestamptz NOT NULL DEFAULT now()                -- a última vez que os dados dela foram apagados
);
COMMENT ON TABLE clinicas_exclusoes IS 'Clínica com os dados apagados: só o código e a hora, para não voltar com uma cópia do banco (sql/289, DEC-511).';

-- ============================================================ 1) o registro e o atraso
CREATE OR REPLACE FUNCTION rx_copia_registrar(p_fase text, p_falha text DEFAULT '') RETURNS void LANGUAGE sql AS $$
  INSERT INTO copias_banco (id) VALUES (1) ON CONFLICT (id) DO NOTHING;
  UPDATE copias_banco SET sinal_em = now(),
         copia_em = CASE WHEN p_fase = 'boa' THEN now() ELSE copia_em END,
         falha    = CASE p_fase WHEN 'boa' THEN '' WHEN 'falha' THEN left(COALESCE(p_falha, ''), 200) ELSE falha END,
         falha_em = CASE p_fase WHEN 'boa' THEN NULL WHEN 'falha' THEN now() ELSE falha_em END
   WHERE id = 1;
$$;
COMMENT ON FUNCTION rx_copia_registrar(text, text) IS 'A tarefa da cópia conta como foi: sinal (rodou), boa (a cópia terminou) ou falha (com o motivo). Quem usa: instalacao/copia.sh (sql/289, DEC-511).';

-- O aviso, ou nulo. Uma cópia a cada 2 dias: passou de 60 horas, atrasou. A tarefa roda de hora em hora: 6 horas sem sinal, parou.
CREATE OR REPLACE FUNCTION rx_copia_atraso() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN sinal_em < now() - interval '6 hours' THEN
      '⚠️ Cópia do banco: a tarefa do Dokploy parou de rodar. Última cópia boa: ' || v.boa || '.'
    WHEN COALESCE(copia_em, comecou_em) < now() - CASE WHEN copia_em IS NULL THEN interval '6 hours' ELSE interval '60 hours' END THEN
      '⚠️ Cópia do banco: atrasada. Última cópia boa: ' || v.boa || '.' || CASE WHEN falha <> '' THEN ' Motivo: ' || falha || '.' ELSE '' END
    WHEN v.sobrou IS NOT NULL THEN
      '⚠️ Cópia do banco: sobrou de uma volta, há mais de 7 dias, o banco ' || v.sobrou || '. Ele precisa ser apagado (docs/copia-do-banco.md).'
  END
  FROM copias_banco, LATERAL (SELECT COALESCE(to_char(copia_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI'), 'nenhuma ainda') AS boa,
         (SELECT string_agg(datname, ' e ' ORDER BY datname) FROM pg_database
           WHERE CASE WHEN datname ~ '^rxsync_(antes|volta)_\d{14}$' THEN to_timestamp(right(datname, 14), 'YYYYMMDDHH24MISS') < now() - interval '7 days' END) AS sobrou) v
  WHERE id = 1;
$$;
COMMENT ON FUNCTION rx_copia_atraso() IS 'O texto do aviso quando a cópia do banco atrasou ou a tarefa parou; nulo quando está em dia ou nunca foi ligada. Quem usa: rx_copia_aviso (sql/289, DEC-511).';

-- O aviso de hoje, uma vez só: devolve uma linha e anota; em dia ou já avisado hoje, nenhuma.
CREATE OR REPLACE FUNCTION rx_copia_aviso() RETURNS TABLE (texto text) LANGUAGE sql AS $$
  UPDATE copias_banco c SET avisado_em = now() FROM (SELECT rx_copia_atraso() AS texto) a
   WHERE c.id = 1 AND a.texto IS NOT NULL
     AND (c.avisado_em IS NULL OR (c.avisado_em AT TIME ZONE 'America/Sao_Paulo')::date < (now() AT TIME ZONE 'America/Sao_Paulo')::date)
  RETURNING a.texto;
$$;
COMMENT ON FUNCTION rx_copia_aviso() IS 'O aviso da cópia do banco atrasada, uma vez por dia. Quem usa: o 44, que manda pelo 02 em Alertas (sql/289, DEC-511).';

-- ============================================================ 2) a clínica apagada fica anotada
DO $do$
DECLARE v text := pg_get_functiondef('rx_clinica_apagar(text)'::regprocedure);
        antes text := $a$  IF COALESCE(btrim(p_cliente_id), '') = '' THEN RAISE EXCEPTION 'rx_clinica_apagar: cliente vazio'; END IF;
$a$;
BEGIN
  IF strpos(v, 'clinicas_exclusoes') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/289: a rx_clinica_apagar mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, antes || $a$  -- sql/289 (DEC-511): anotada, para não voltar com uma cópia do banco.
  INSERT INTO clinicas_exclusoes (cliente_id) VALUES (p_cliente_id) ON CONFLICT (cliente_id) DO UPDATE SET excluido_em = now();
$a$);
END $do$;

-- O paciente juntado a outro some do cadastro, mas numa cópia de antes da junção ele ainda existe: apagado o que ficou, o código dele também
-- é anotado.
DO $do$
DECLARE v text := pg_get_functiondef('rx_paciente_excluir(text,text,text)'::regprocedure);
        antes text := $a$  DELETE FROM pacientes_juntados WHERE cliente_id = p_cliente_id AND para_id = p_paciente_id;
$a$;
BEGIN
  IF strpos(v, 'sql/289') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/289: a rx_paciente_excluir mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  -- sql/289 (DEC-511): os que tinham sido juntados a ele, para não voltarem com uma cópia do banco.
  INSERT INTO pacientes_exclusoes (cliente_id, paciente_id, origem)
    SELECT cliente_id, de_id, 'juntado' FROM pacientes_juntados WHERE cliente_id = p_cliente_id AND para_id = p_paciente_id;
$a$ || antes);
END $do$;

-- ============================================================ 3) quem foi apagado não volta
CREATE OR REPLACE FUNCTION rx_copia_apagados() RETURNS TABLE (em timestamptz, tipo text, cliente_id text, paciente_id text) LANGUAGE sql STABLE AS $$
  SELECT x.excluido_em, 'clinica', x.cliente_id, '' FROM clinicas_exclusoes x WHERE x.excluido_em > now() - interval '40 days'
  UNION ALL
  SELECT p.excluido_em, 'paciente', p.cliente_id, p.paciente_id FROM pacientes_exclusoes p WHERE p.excluido_em > now() - interval '40 days'
  ORDER BY 1;
$$;
COMMENT ON FUNCTION rx_copia_apagados() IS 'As clínicas e os pacientes apagados nos últimos 40 dias, só os códigos: a lista que fica ao lado das cópias do banco. Quem usa: instalacao/copia.sh (sql/289, DEC-511).';

-- Só no banco da volta, e só como superusuário (o copia.sh): a trava do nome protege o banco de verdade. Devolve true quando apagou alguém.
CREATE OR REPLACE FUNCTION rx_copia_tirar(p_em timestamptz, p_tipo text, p_cliente_id text, p_paciente_id text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  IF current_database() !~ '^rxsync_volta_\d{14}$' THEN RAISE EXCEPTION 'rx_copia_tirar: só roda no banco de uma volta.'; END IF;
  IF p_tipo = 'clinica' THEN
    -- Apagada antes de a cópia começar: a cópia já veio sem os dados dela, e o que houver é de depois (a clínica que voltou).
    IF p_em < (SELECT sinal_em FROM copias_banco WHERE id = 1) - interval '5 minutes' THEN RETURN false; END IF;
    IF NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente_id AND btrim(COALESCE(status, '')) <> 'Dados apagados') THEN RETURN false; END IF;
    PERFORM rx_clinica_apagar(p_cliente_id);
    DELETE FROM faq WHERE left(categoria, length('onb-' || p_cliente_id || '-')) = 'onb-' || p_cliente_id || '-';
    DELETE FROM painel_sessoes WHERE cliente_id = p_cliente_id;
    DELETE FROM painel_aparelhos a USING painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = p_cliente_id;
    DELETE FROM painel_desafios z USING painel_usuarios u WHERE u.id = z.usuario_id AND u.cliente_id = p_cliente_id;
    DELETE FROM painel_usuarios WHERE cliente_id = p_cliente_id;
    -- Sem os gatilhos: a saída já foi avisada (à Maria, à clínica) quando aconteceu. O 31 termina: limpa o cadastro.
    SET LOCAL session_replication_role = replica;
    UPDATE cadastro SET status = 'Excluir agora', ativo = 'NAO' WHERE cliente_id = p_cliente_id;
    SET LOCAL session_replication_role = origin;
    RETURN true;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente_id AND p.paciente_id = p_paciente_id) THEN RETURN false; END IF;
  -- A consulta futura barra a exclusão: na hora do pedido ela já tinha sido cancelada; na cópia, pode ainda estar de pé.
  SET LOCAL session_replication_role = replica;
  UPDATE agendamentos a SET status = 'cancelado' WHERE a.cliente_id = p_cliente_id AND a.paciente_id = p_paciente_id AND a.status = 'confirmado' AND a.inicio > now();
  SET LOCAL session_replication_role = origin;
  r := rx_paciente_excluir(p_cliente_id, p_paciente_id, 'copia');
  IF NOT COALESCE((r->>'ok')::boolean, false) THEN RAISE EXCEPTION 'rx_copia_tirar: um paciente não saiu (%).', r->>'erro'; END IF;
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_copia_tirar(timestamptz, text, text, text) IS 'Na cópia que volta, apaga de novo a clínica ou o paciente apagado depois dela; recusa rodar no banco de verdade. Quem usa: instalacao/copia.sh, como superusuário (sql/289, DEC-511).';

SELECT rx_leitura_liberar();
