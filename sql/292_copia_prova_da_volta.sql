SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/292 · A prova da volta que falha vira aviso, e o aviso da tarefa parada diz o nome certo (DEC-512).
-- O que é:
--   1) copias_banco.prova_falha_em: desde quando a prova da volta está falhando; nulo = passou ou ainda não rodou;
--   2) rx_copia_registrar aceita mais duas fases, prova_boa e prova_falha; rx_copia_atraso avisa a prova que falhou e troca "a tarefa do
--      Dokploy" por "o contêiner rxsync-copia". Continua um aviso por dia (rx_copia_aviso, sem mudança), em Alertas, do 44 pelo 02.
-- Quem usa: instalacao/copia.sh e o 44. O copia.sh de antes continua valendo com este SQL: só não conta como foi a prova.
-- Apaga dado: não. Pode rodar de novo: sim.
-- Refeitas inteiras a partir do sql/289 (um SQL futuro parte desta versão): rx_copia_registrar e rx_copia_atraso.
-- =====================================================================================================================
SET client_min_messages = warning;

ALTER TABLE copias_banco ADD COLUMN IF NOT EXISTS prova_falha_em timestamptz;   -- desde quando a prova da volta falha; nulo = passou ou ainda não rodou
COMMENT ON TABLE copias_banco IS 'A cópia do banco a cada 2 dias: o último sinal do contêiner rxsync-copia, a última cópia boa e a prova da volta (sql/289 e sql/292, DEC-511 e DEC-512).';

CREATE OR REPLACE FUNCTION rx_copia_registrar(p_fase text, p_falha text DEFAULT '') RETURNS void LANGUAGE sql AS $$
  INSERT INTO copias_banco (id) VALUES (1) ON CONFLICT (id) DO NOTHING;
  UPDATE copias_banco SET sinal_em = now(),
         copia_em = CASE WHEN p_fase = 'boa' THEN now() ELSE copia_em END,
         falha    = CASE p_fase WHEN 'boa' THEN '' WHEN 'falha' THEN left(COALESCE(p_falha, ''), 200) ELSE falha END,
         falha_em = CASE p_fase WHEN 'boa' THEN NULL WHEN 'falha' THEN now() ELSE falha_em END,
         prova_falha_em = CASE p_fase WHEN 'prova_boa' THEN NULL WHEN 'prova_falha' THEN COALESCE(prova_falha_em, now()) ELSE prova_falha_em END
   WHERE id = 1;
$$;
COMMENT ON FUNCTION rx_copia_registrar(text, text) IS 'A tarefa da cópia conta como foi: sinal (rodou), boa (a cópia terminou), falha (com o motivo), prova_boa ou prova_falha (a prova da volta). Quem usa: instalacao/copia.sh (sql/292, DEC-512).';

-- O aviso, ou nulo. Uma cópia a cada 2 dias: passou de 60 horas, atrasou. A tarefa roda de hora em hora: 6 horas sem sinal, parou.
CREATE OR REPLACE FUNCTION rx_copia_atraso() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN sinal_em < now() - interval '6 hours' THEN
      '⚠️ Cópia do banco: o contêiner rxsync-copia parou de rodar. Última cópia boa: ' || v.boa || '.'
    WHEN COALESCE(copia_em, comecou_em) < now() - CASE WHEN copia_em IS NULL THEN interval '6 hours' ELSE interval '60 hours' END THEN
      '⚠️ Cópia do banco: atrasada. Última cópia boa: ' || v.boa || '.' || CASE WHEN falha <> '' THEN ' Motivo: ' || falha || '.' ELSE '' END
    WHEN prova_falha_em IS NOT NULL THEN
      '⚠️ Cópia do banco: a prova da volta falhou em ' || to_char(prova_falha_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI')
      || '. A cópia pode não voltar. A próxima cópia é provada de novo.'
    WHEN v.sobrou IS NOT NULL THEN
      '⚠️ Cópia do banco: sobrou de uma volta, há mais de 7 dias, o banco ' || v.sobrou || '. Ele precisa ser apagado (docs/copia-do-banco.md).'
  END
  FROM copias_banco, LATERAL (SELECT COALESCE(to_char(copia_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI'), 'nenhuma ainda') AS boa,
         (SELECT string_agg(datname, ' e ' ORDER BY datname) FROM pg_database
           WHERE CASE WHEN datname ~ '^rxsync_(antes|volta)_\d{14}$' THEN to_timestamp(right(datname, 14), 'YYYYMMDDHH24MISS') < now() - interval '7 days' END) AS sobrou) v
  WHERE id = 1;
$$;
COMMENT ON FUNCTION rx_copia_atraso() IS 'O texto do aviso quando a cópia do banco atrasou, o contêiner parou ou a prova da volta falhou; nulo quando está em dia ou nunca foi ligada. Quem usa: rx_copia_aviso (sql/292, DEC-512).';

SELECT rx_leitura_liberar();
