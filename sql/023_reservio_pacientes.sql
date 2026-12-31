-- RXSync: consultas importadas do Reservio passam a ficar ligadas ao paciente (Projeto 1, fechamento, PR 3;
--   decisão do Jean de 11/10/2026). Vale para todas as clínicas com o Reservio ligado, todos os planos.
-- O que é: o workflow 12 importava as consultas do Reservio sem paciente_id. A IA (workflow 10) e o painel
--   (workflow 24) já ligam cada consulta ao paciente desde os sql/008 e 014. Este arquivo:
--   1) cria rx_paciente_achar_criar, que acha o paciente pela clínica + telefone (DDD + 8 finais, rx_tel_chave) +
--      nome (o mais antigo, como na IA e no painel) ou cria um novo; o workflow 12 passa a usar em cada importação;
--   2) liga ao paciente as consultas do Reservio que ficaram sem paciente até agora (origem_externa preenchida e
--      paciente_id vazio), no mesmo modelo do sql/014;
--   3) guarda em conferencias_sql quantas consultas e pacientes mudaram (antes e depois, só contagens por clínica,
--      sem nome nem telefone), para conferir no Adminer: SELECT * FROM conferencias_sql WHERE arquivo = '023';
-- Quem usa: workflow 12 (importação do Reservio); workflows 10, 11, 14, 24 e 26 leem o paciente das consultas.
-- Pode rodar de novo sem problema: só CREATE ... IF NOT EXISTS / CREATE OR REPLACE FUNCTION; o preenchimento só mexe
--   em consulta do Reservio ainda sem paciente_id, ignora bloqueios de horário (servico = 'BLOQUEIO'), telefone sem
--   DDD e nome vazio, reaproveita o paciente que já existe e não apaga nada. Rodar de novo só acrescenta outra linha
--   de conferência.
SET client_min_messages = warning;

-- Conferência de arquivos SQL que mudam dados que já existem (contagens antes e depois, sem dado de paciente).
CREATE TABLE IF NOT EXISTS conferencias_sql (
  id       bigserial   PRIMARY KEY,               -- número interno
  arquivo  text        NOT NULL,                  -- número do arquivo SQL (ex.: '023')
  etapa    text        NOT NULL,                  -- 'antes' ou 'depois'
  dados    jsonb       NOT NULL DEFAULT '{}',     -- as contagens (total e por clínica)
  em       timestamptz NOT NULL DEFAULT now()     -- quando foi contado
);

-- Acha o paciente da clínica pelo telefone (DDD + 8 finais) + nome, ou cria um novo. Devolve NULL quando o
-- telefone não tem DDD ou o nome está vazio (não vira paciente). Se houver mais de um paciente igual, vale o mais
-- antigo (como na IA e no painel). Uma trava por clínica evita criar o mesmo paciente duas vezes ao mesmo tempo.
CREATE OR REPLACE FUNCTION rx_paciente_achar_criar(p_cliente_id text, p_nome text, p_telefone text)
RETURNS text LANGUAGE plpgsql VOLATILE AS $f$
DECLARE v_chave text := rx_tel_chave(p_telefone);
        v_id    text;
BEGIN
  IF COALESCE(p_cliente_id, '') = '' OR v_chave IS NULL OR btrim(COALESCE(p_nome, '')) = '' THEN
    RETURN NULL;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
  SELECT p.paciente_id INTO v_id FROM pacientes p
  WHERE p.cliente_id = p_cliente_id
    AND lower(btrim(p.nome)) = lower(btrim(p_nome))
    AND rx_tel_chave(p.telefone) = v_chave
  ORDER BY p.criado_em, p.paciente_id LIMIT 1;
  IF v_id IS NULL THEN
    v_id := rx_novo_paciente_id();
    INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome)
    VALUES (v_id, p_cliente_id, regexp_replace(p_telefone, '\D', '', 'g'), btrim(p_nome));
  END IF;
  RETURN v_id;
END $f$;

-- Contagem ANTES: consultas do Reservio sem paciente, quantas vão ser ligadas e quantos pacientes novos vão ser criados.
INSERT INTO conferencias_sql (arquivo, etapa, dados)
SELECT '023', 'antes', jsonb_build_object(
  'consultas_reservio_sem_paciente', COALESCE(sum(sem_paciente), 0),
  'consultas_a_ligar',               COALESCE(sum(a_ligar), 0),
  'pacientes_novos_previstos',       COALESCE(sum(pacientes_novos), 0),
  'por_clinica', COALESCE(jsonb_object_agg(cliente_id, jsonb_build_object('sem_paciente', sem_paciente, 'a_ligar', a_ligar,
                                                                          'pacientes_novos', pacientes_novos)), '{}'::jsonb))
FROM (
  SELECT a.cliente_id,
         count(*) AS sem_paciente,
         count(*) FILTER (WHERE COALESCE(a.servico, '') <> 'BLOQUEIO' AND rx_tel_chave(a.telefone_paciente) IS NOT NULL
                            AND btrim(COALESCE(a.nome_paciente, '')) <> '') AS a_ligar,
         (SELECT count(*) FROM (
            SELECT DISTINCT rx_tel_chave(b.telefone_paciente) AS chave, lower(btrim(b.nome_paciente)) AS nome_norm
            FROM agendamentos b
            WHERE b.cliente_id = a.cliente_id AND b.origem_externa IS NOT NULL AND b.paciente_id IS NULL
              AND COALESCE(b.servico, '') <> 'BLOQUEIO' AND rx_tel_chave(b.telefone_paciente) IS NOT NULL
              AND btrim(COALESCE(b.nome_paciente, '')) <> '') g
          WHERE NOT EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = a.cliente_id
                              AND lower(btrim(p.nome)) = g.nome_norm AND rx_tel_chave(p.telefone) = g.chave)) AS pacientes_novos
  FROM agendamentos a
  WHERE a.origem_externa IS NOT NULL AND a.paciente_id IS NULL
  GROUP BY a.cliente_id
) c;

-- Liga as consultas do Reservio sem paciente. Uma consulta por vez, da mais recente para a mais antiga: o paciente
-- novo fica com o nome e o telefone da consulta mais recente do grupo (como no sql/014), e as outras do mesmo grupo
-- reaproveitam esse paciente. No fim, grava a contagem DEPOIS: consultas ligadas, pacientes criados e o que continua
-- sem paciente (telefone sem DDD, nome vazio ou bloqueio).
DO $$
DECLARE c record;
        v_ligadas int := 0;
        v_n int;
BEGIN
  FOR c IN
    SELECT a.id, a.cliente_id, a.nome_paciente, a.telefone_paciente
    FROM agendamentos a
    WHERE a.origem_externa IS NOT NULL AND a.paciente_id IS NULL
      AND COALESCE(a.servico, '') <> 'BLOQUEIO'
      AND rx_tel_chave(a.telefone_paciente) IS NOT NULL
      AND btrim(COALESCE(a.nome_paciente, '')) <> ''
    ORDER BY a.cliente_id, a.criado_em DESC, a.id DESC
  LOOP
    UPDATE agendamentos SET paciente_id = rx_paciente_achar_criar(c.cliente_id, c.nome_paciente, c.telefone_paciente)
    WHERE id = c.id AND paciente_id IS NULL;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    v_ligadas := v_ligadas + v_n;
  END LOOP;

  INSERT INTO conferencias_sql (arquivo, etapa, dados)
  SELECT '023', 'depois', jsonb_build_object(
    'consultas_ligadas',               v_ligadas,
    'pacientes_criados',               (SELECT count(*) FROM pacientes WHERE criado_em = now()),
    'consultas_reservio_sem_paciente', (SELECT count(*) FROM agendamentos WHERE origem_externa IS NOT NULL AND paciente_id IS NULL));
END $$;
