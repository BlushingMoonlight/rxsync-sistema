SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/233 · Consertos pequenos (DEC-424): o lead sem aceite sem e-mail de encerramento e o "Em teste até" só na
--           clínica que está de fato em teste. (O terceiro pedido, o lead de clínica de teste fora do funil dos Leads, #518,
--           já estava pronto desde o sql/224, DEC-407: ganhou só o teste novo, o cenário 76.)
-- O que é:
--   1) rx_central_clinicas (a do sql/213, trechos marcados "sql/233"): o "Excluir a clínica" no lead que nunca aceitou os
--      Termos nem criou conta (status "Lead sem aceite" e sem data de aceite) não manda mais o e-mail "Encerramento da
--      assinatura RXSync" (email_clinica vai nulo; o 04 só manda quando há e-mail). O "Cancelamento concluído" do 31 sai
--      do workflow (o "Decidir" marca sem_email e o nó novo "Manda e-mail de cancelamento?" pula o envio). #509.
--   2) rx_leads_funil (a do sql/229): a etapa "teste" do funil dos Leads segue valendo para a clínica de teste em "Excluir
--      agora", "Aguardando dados" ou "Congelado" (a regra nova do item 3 as tiraria do teste e as levaria a "encerrado").
--   3) rx_teste_em_curso: o teste grátis em curso não vale mais com o status "Excluir agora", "Aguardando dados" ou
--      "Congelado" (antes só "Teste encerrado", "Suspenso", "Cancelado" e "Dados apagados" ficavam fora). A Central
--      (plano "Teste (Gestão)", "Em teste até...") e o "Liberar um recurso" passam a seguir a regra. #520.
-- Quem usa: workflow 04 (a Central), workflow 31 e a Central (Clientes).
-- Pode rodar de novo: sim. Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o lead sem aceite não recebe o e-mail de encerramento
DO $$
DECLARE
  v_def text; v_n int; t text[];
  v_lead text := '(btrim(COALESCE(c.status, '''')) = ''Lead sem aceite'' AND btrim(COALESCE(c.data_aceite, '''')) = '''')';
  trocas text[][] := ARRAY[
    ARRAY[$a$'email_clinica', v_email,
      'aviso_equipe', '🛑$a$,
          $a$'email_clinica', CASE WHEN $a$ || v_lead || $a$ THEN NULL ELSE v_email END,
      'aviso_equipe', '🛑$a$],
    ARRAY[$a$'mensagem', v_fora || 'Contrato encerrado hoje:$a$,
          $a$'mensagem', v_fora || CASE WHEN v_fora = '' AND $a$ || v_lead || $a$ THEN 'Nenhum e-mail foi para a clínica (lead sem aceite). ' ELSE '' END || 'Contrato encerrado hoje:$a$],
    ARRAY[$a$, e a clínica vai receber o e-mail de '
          || CASE WHEN COALESCE(d->>'a_pedido', '') = 'true' THEN 'dados apagados' ELSE 'encerramento' END || '. ';$a$,
          $a$, e ' || CASE WHEN COALESCE(d->>'a_pedido', '') = 'true' THEN 'a clínica vai receber o e-mail de dados apagados' ELSE 'nenhum e-mail vai à clínica (lead sem aceite)' END || '. ';$a$]];
BEGIN
  v_def := pg_get_functiondef('rx_central_clinicas(text, text, jsonb, text, text)'::regprocedure);
  IF position('sql/233' IN v_def) > 0 THEN RETURN; END IF;   -- já trocado (rodou antes)
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_n := (length(v_def) - length(replace(v_def, t[1], ''))) / length(t[1]);
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'sql/233: o trecho % aparece % vezes na rx_central_clinicas (esperava 1); nada foi mudado', left(t[1], 40), v_n;
    END IF;
    v_def := replace(v_def, t[1], t[2]);
  END LOOP;
  -- a marca do que mudou, no próprio corpo (o "rodar de novo" reconhece por ela)
  v_def := replace(v_def, 'v_fora text := '''';', 'v_fora text := ''''; /* sql/233 (DEC-424): o lead sem aceite não recebe o e-mail de encerramento */');
  EXECUTE v_def;
END $$;

-- ============================================================ 2) o funil dos Leads segue como antes
-- A etapa do funil usava a rx_teste_em_curso; com a regra nova (3), a clínica de teste em "Excluir agora", "Aguardando
-- dados" ou "Congelado" iria a "encerrado"/"teste_encerrado". Ela continua em "teste", com a situação que a Central mostra.
-- (cópia da versão valendo, do sql/229; os trechos marcados "sql/233")
CREATE OR REPLACE FUNCTION rx_leads_funil()
 RETURNS TABLE (lead text, ultimo timestamptz, primeiro timestamptz, nome text, clinica text, telefone text, email text, origem text,
                fontes text[], aceite_whatsapp boolean, estado text, motivo text, marca_id bigint, marca_em timestamptz, cliente_id text,
                refs text[], etapa text, situacao text)
 LANGUAGE sql STABLE AS $$
  WITH x AS MATERIALIZED (SELECT * FROM rx_leads()),
  -- As clínicas que aceitaram os Termos e contam nos totais, com a etapa pela regra da Central: no teste em curso
  -- (rx_teste_em_curso), "teste"; o teste que terminou sem contratar, ou a contratada cancelada, "encerrado"; a
  -- contratada, "contratou". A situação é a que a Central mostra (rx_central_situacao).
  c AS MATERIALIZED (
    SELECT c.cliente_id, rx_central_nome(c) AS nome_clinica, rx_central_situacao(c) AS situacao,
           NULLIF(btrim(c.representante_nome), '') AS nome, NULLIF(btrim(c.telefone), '') AS telefone, NULLIF(lower(btrim(c.email)), '') AS email,
           -- sql/229 (DEC-417): a fonte, o meio e a campanha do cadastro (antes, só a campanha).
           rx_lead_origem_utm(NULL, c.utm_source, c.utm_medium, c.utm_campaign) AS origem,
           COALESCE(c.aceite_whatsapp, '') = 'SIM' AS aceite_whatsapp,
           COALESCE(rx_lead_quando(c.data_aceite), rx_lead_quando(c.atualizado_em), timestamptz '2026-01-01 00:00-03') AS aceite_em,
           CASE WHEN (rx_teste_em_curso(c) OR (lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' AND btrim(COALESCE(c.status, '')) IN ('Excluir agora', 'Aguardando dados', 'Congelado'))) THEN 'teste'
                WHEN lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' OR btrim(COALESCE(c.status, '')) = 'Cancelado' THEN 'encerrado'
                ELSE 'contratou' END AS etapa,
           CASE WHEN (rx_teste_em_curso(c) OR (lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' AND btrim(COALESCE(c.status, '')) IN ('Excluir agora', 'Aguardando dados', 'Congelado'))) THEN NULL
                WHEN lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN 'teste_encerrado'
                WHEN btrim(COALESCE(c.status, '')) = 'Cancelado' THEN 'cancelou' END AS motivo
      FROM cadastro c
     WHERE btrim(COALESCE(c.data_aceite, '')) <> '' AND btrim(COALESCE(c.status, '')) NOT IN ('Lead sem aceite', 'Dados apagados')
       AND rx_clinica_nos_totais(c)
  )
  -- O lead (com ou sem clínica): sem clínica, a etapa é o estado do lead; com ela, a etapa da clínica.
  SELECT x.lead, GREATEST(x.ultimo, c.aceite_em), x.primeiro, x.nome, COALESCE(c.nome_clinica, x.clinica), x.telefone, x.email, x.origem,
         x.fontes, x.aceite_whatsapp, x.estado, CASE WHEN c.cliente_id IS NULL THEN x.motivo ELSE c.motivo END, x.marca_id, x.marca_em,
         x.cliente_id, x.refs,
         CASE WHEN c.cliente_id IS NOT NULL THEN c.etapa WHEN x.estado IN ('sem_resposta', 'conversa') THEN x.estado ELSE 'encerrado' END,
         c.situacao
    FROM x LEFT JOIN c ON c.cliente_id = x.cliente_id
  UNION ALL
  -- A clínica que chegou sem lead (o cadastro foi direto ao aceite, sem pedido, teste ao vivo nem chat): entra com a
  -- referência "c-" e o código, sem fontes (na Central, o toque abre a ficha).
  SELECT 'c-' || c.cliente_id, c.aceite_em, c.aceite_em, c.nome, c.nome_clinica, c.telefone, c.email, c.origem,
         '{}'::text[], c.aceite_whatsapp, 'encerrado', c.motivo, NULL::bigint, NULL::timestamptz, c.cliente_id, '{}'::text[],
         c.etapa, c.situacao
    FROM c WHERE NOT EXISTS (SELECT 1 FROM x WHERE x.cliente_id = c.cliente_id)
$$;

COMMENT ON FUNCTION rx_leads_funil() IS 'O funil dos Leads da Central, do lead ao teste e à contratação (sql/224, DEC-407): uma linha por pessoa ou clínica, com a etapa (sem_resposta, conversa, teste, contratou ou encerrado) pela regra da Central e só as clínicas que contam nos totais (rx_clinica_nos_totais). A clínica de teste em "Excluir agora", "Aguardando dados" ou "Congelado" segue em "teste" (sql/233, DEC-424). A clínica que chegou sem lead entra como "c-" e o código; a origem dela com a fonte e o meio desde o sql/229 (DEC-417). Quem usa: rx_central_leads.';

-- ============================================================ 3) o teste grátis em curso
CREATE OR REPLACE FUNCTION rx_teste_em_curso(c cadastro) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT lower(btrim(COALESCE(c.modalidade, ''))) = 'teste'
     AND btrim(COALESCE(c.status, '')) NOT IN ('Teste encerrado', 'Suspenso', 'Cancelado', 'Dados apagados', 'Excluir agora', 'Aguardando dados', 'Congelado');
$$;
COMMENT ON FUNCTION rx_teste_em_curso(cadastro) IS 'A clínica está no teste grátis e ele não terminou (modalidade teste, fora do "Teste encerrado", suspensa, cancelada, com os dados apagados, em "Excluir agora", "Aguardando dados" ou congelada, sql/233, DEC-424). Na Central, mostra "Em teste até..." e "Teste (Gestão)" e libera um recurso para valer depois do teste, qualquer que seja o plano escolhido (sql/209, DEC-392).';
