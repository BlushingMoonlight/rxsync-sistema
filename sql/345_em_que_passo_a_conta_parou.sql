-- =====================================================================================================================
-- sql/345 · Em que passo do começo a conta nova parou (DEC-582).
-- Pelo primeiro acesso do painel (painel/primeiro.js, no rxsync-website) passam dois momentos que o banco não guardava: a
-- clínica chegou a "As consultas já marcadas" (agenda) e viu o código ou o QR do WhatsApp (codigo). Aqui:
--   1) cadastro_marcos (sql/155) aceita os dois marcos, só na primeira vez, sem dado pessoal;
--   2) rx_painel_tour (sql/081): o tour_marcar com a tela "primeiro/agenda" ou "primeiro/codigo" grava o marco, no lugar
--      do tour; nunca da clínica interna nem de quem já foi ao ar. Nenhuma ação nova no workflow 29;
--   3) rx_clinica_parou(c): o passo em que está a conta que nunca foi ao ar;
--   4) rx_crm_pessoas (a versão em vigor, sql/287): o cartão da coluna "conta", em Leads, leva o selo {"codigo": "parou",
--      "onde": ...}. Nenhuma coluna, etapa ou valor muda.
-- Quem usa: workflow 29 (tour_marcar) e workflow 04 (o quadro e a lista dos Leads). Pode rodar de novo: sim. Apaga dado: não.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) os dois marcos novos
ALTER TABLE cadastro_marcos DROP CONSTRAINT IF EXISTS cadastro_marcos_marco_check;
ALTER TABLE cadastro_marcos ADD CONSTRAINT cadastro_marcos_marco_check CHECK (marco IN ('conta', 'agenda', 'codigo', 'whatsapp', 'plano', 'pago', 'resposta'));
COMMENT ON COLUMN cadastro_marcos.marco IS 'conta (a conta criada, o aceite), agenda (chegou a "As consultas já marcadas", sql/345), codigo (viu o código ou o QR do WhatsApp, sql/345), whatsapp (o go-live do 23, com o WhatsApp conectado), plano (o plano escolhido no painel), pago (o primeiro pagamento, pelo Asaas ou combinado fora dele) ou resposta (a primeira resposta da assistente a um paciente depois do go-live).';

-- ============================================================ 2) quem grava: o tour_marcar, pela sessão da pessoa
DO $do$
DECLARE v text := pg_get_functiondef('rx_painel_tour(text, text, jsonb)'::regprocedure);
        antes text := $a$  IF v_tela = '*' AND v_estado = 'rever' THEN$a$;
BEGIN
  IF strpos(v, 'sql/345') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/345: a rx_painel_tour mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  -- sql/345 (DEC-582): os momentos do primeiro acesso vão para a medição do começo, não para o tour.
  IF v_tela IN ('primeiro/agenda', 'primeiro/codigo') AND v_estado = 'visto' THEN
    INSERT INTO cadastro_marcos (cliente_id, marco, em)
    SELECT c.cliente_id, substr(v_tela, 10), now() FROM cadastro c
     WHERE c.cliente_id = u.cliente_id AND btrim(COALESCE(c.data_golive, '')) = '' AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
     LIMIT 1
    ON CONFLICT DO NOTHING;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tour', u.tour));
  END IF;
$a$ || antes);
END $do$;
COMMENT ON FUNCTION rx_painel_tour(text, text, jsonb) IS 'Tour guiado do painel (DEC-178, sql/081): tour_ler e tour_marcar pela sessão da pessoa (workflow 29). Grava o estado de cada tela; as telas "primeiro/agenda" e "primeiro/codigo" gravam o marco do começo em cadastro_marcos (sql/345, DEC-582). Nenhum dado da clínica.';

-- ============================================================ 3) o passo
CREATE OR REPLACE FUNCTION rx_clinica_parou(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN btrim(COALESCE(c.cliente_id, '')) = '' OR btrim(COALESCE(c.data_golive, '')) <> '' THEN NULL
              WHEN EXISTS (SELECT 1 FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'codigo') THEN 'codigo'
              WHEN rx_clinica_ate_onde(c) = 'whatsapp' THEN 'whatsapp'
              WHEN EXISTS (SELECT 1 FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'agenda') THEN 'agenda'
              ELSE rx_clinica_ate_onde(c) END;
$$;
COMMENT ON FUNCTION rx_clinica_parou(cadastro) IS 'O passo em que está a conta que nunca foi ao ar: conta (só criou), cadastro (preencheu "Sobre a clínica"), agenda (chegou às consultas já marcadas), whatsapp (pediu o código) ou codigo (viu o código e não conectou); nula para quem já foi ao ar (sql/345, DEC-582). Quem usa: rx_crm_pessoas.';

-- ============================================================ 4) o selo no cartão da coluna "conta"
DO $do$
DECLARE v text := pg_get_functiondef('rx_crm_pessoas(bigint)'::regprocedure);
        antes text := $a$              WHEN z.da_conta IS NULL THEN '[]' ELSE rx_clinica_selos($a$;
BEGIN
  IF strpos(v, 'sql/345') > 0 THEN RETURN; END IF;
  IF (length(v) - length(replace(v, antes, ''))) / length(antes) <> 1 THEN RAISE EXCEPTION 'sql/345: a rx_crm_pessoas mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$              WHEN z.da_conta IS NULL AND z.conta AND z.etapa <> 'perdido' AND z.cod IN ('teste', 'fechando') AND rx_clinica_parou(z.c) IS NOT NULL
                THEN jsonb_build_array(jsonb_build_object('codigo', 'parou', 'onde', rx_clinica_parou(z.c)))   -- sql/345 (DEC-582)
$a$ || antes);
END $do$;
