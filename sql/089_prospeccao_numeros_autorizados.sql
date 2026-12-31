-- sql/089: pente fino da camada 2 (o banco). A prospecção nunca aborda um cliente nem quem pediu demonstração (Política,
-- 3.1; docs/mapa/marketing.md, "Clientes, quem pediu demonstração e órgãos públicos fora").
-- O que é: a rx_prosp_tel_excluido e a rx_prosp_marcar_clientes de novo (copiadas do sql/032, a versão em vigor das
-- duas), com duas mudanças, as mesmas nas duas:
--   1) o dono_whatsapp é uma lista (separada por vírgula, ponto e vírgula ou barra, a mesma leitura da
--      rx_painel_campo_norm e da rx_chatwoot_contatos_filtrar) e passa a ser lido número por número. Antes, a lista
--      inteira era lida como um número só: com dois números autorizados ou mais, nenhum era reconhecido como cliente;
--   2) o telefone fixo também é comparado no formato do lead de fixo (55 + DDD + 8 dígitos). Desde o sql/085, a busca
--      grava o fixo a conferir no WhatsApp assim, mas a comparação lia o telefone do cadastro pela rx_prosp_tel, que
--      devolve vazio para fixo: o fixo de uma clínica cliente (ou de quem pediu demonstração) ficava liberado.
-- Antes, a prospecção podia abordar esses números, e o lead que virou cliente por um deles não era marcado (o
-- follow-up seguia e o funil não contava).
-- Quem usa: rx_prosp_busca_gravar e rx_prosp_lote (workflows 50 e 54), que conferem cada contato antes de abordar; a
-- rx_prosp_marcar_clientes, na rotina do dia da prospecção (workflow 53).
-- Teste: scripts/cenarios/54_prosp_cliente_excluido_teste.sql.
-- Pode rodar de novo: só CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- rx_prosp_tel_excluido copiada do sql/032. Mudanças (sql/089): o dono_whatsapp lido número por número; o telefone fixo
-- comparado também no formato do lead de fixo (55 + DDD + 8 dígitos, o mesmo da rx_prosp_busca_gravar, sql/085).
CREATE OR REPLACE FUNCTION rx_prosp_tel_excluido(p_tel text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN COALESCE(p_tel, '') = '' THEN 'invalido'
    WHEN EXISTS (SELECT 1 FROM prosp_nao_contatar WHERE resumo = rx_prosp_tel_resumo(p_tel)) THEN 'nao_contatar'
    WHEN EXISTS (SELECT 1 FROM cadastro c, unnest(ARRAY[c.telefone, c.numero_whatsapp, c.numero_reserva, c.whatsapp_alerta]
                                                  || regexp_split_to_array(COALESCE(c.dono_whatsapp, ''), '[,;/]')) t
                  WHERE btrim(COALESCE(t, '')) <> '' AND p_tel IN (rx_prosp_tel(t)->>'tel', '55' || regexp_replace(regexp_replace(COALESCE(t, ''), '\D', '', 'g'), '^(55(?=\d{10}$))?0*', ''))) THEN 'cliente'
    WHEN EXISTS (SELECT 1 FROM pedidos_demonstracao x WHERE COALESCE(x.telefone, '') <> '' AND p_tel IN (rx_prosp_tel(x.telefone)->>'tel', '55' || regexp_replace(regexp_replace(COALESCE(x.telefone, ''), '\D', '', 'g'), '^(55(?=\d{10}$))?0*', ''))) THEN 'demonstracao'
    WHEN EXISTS (SELECT 1 FROM mini_teste x WHERE COALESCE(x.telefone, '') <> '' AND p_tel IN (rx_prosp_tel(x.telefone)->>'tel', '55' || regexp_replace(regexp_replace(COALESCE(x.telefone, ''), '\D', '', 'g'), '^(55(?=\d{10}$))?0*', ''))) THEN 'demonstracao'
  END;
$$;

COMMENT ON FUNCTION rx_prosp_tel_excluido(text) IS 'Por que um telefone fica fora da prospecção: não contatar, cliente (os telefones do cadastro, fixo inclusive, e cada um dos números autorizados do dono_whatsapp), demonstração ou inválido; NULL = liberado (sql/032, sql/089).';

-- rx_prosp_marcar_clientes copiada do sql/032. Mudanças (sql/089): as mesmas duas da rx_prosp_tel_excluido.
-- Lead que virou cadastro (contratar.html) ou cliente (primeiro pagamento no Asaas): pelo número completo (os números
-- do cadastro) ou pelo código ?ref=PX-… quando o site o mandar no _origem (PR do site). Cliente entra no "não
-- contatar" (origem cliente) e os dados do lead saem em 30 dias. Devolve quantos mudaram.
CREATE OR REPLACE FUNCTION rx_prosp_marcar_clientes() RETURNS int LANGUAGE plpgsql AS $$
DECLARE l prosp_leads; c record; k int := 0; v_pago timestamptz; agora timestamptz := rx_prosp_agora();
BEGIN
  FOR l IN SELECT * FROM prosp_leads WHERE enviada_em IS NOT NULL AND pagou_em IS NULL AND telefone <> '' FOR UPDATE SKIP LOCKED LOOP
    SELECT x.cliente_id INTO c FROM cadastro x
     WHERE position(l.id IN COALESCE(x._origem, '')) > 0
        OR EXISTS (SELECT 1 FROM unnest(ARRAY[x.telefone, x.numero_whatsapp, x.numero_reserva, x.whatsapp_alerta]
                                        || regexp_split_to_array(COALESCE(x.dono_whatsapp, ''), '[,;/]')) t
                    WHERE btrim(COALESCE(t, '')) <> '' AND l.telefone IN (rx_prosp_tel(t)->>'tel', '55' || regexp_replace(regexp_replace(COALESCE(t, ''), '\D', '', 'g'), '^(55(?=\d{10}$))?0*', '')))
     ORDER BY x.cliente_id LIMIT 1;
    CONTINUE WHEN c.cliente_id IS NULL;
    SELECT min(NULLIF(e->>'pago_em', '')::timestamptz) INTO v_pago FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) e
     WHERE f.cliente_id = c.cliente_id AND COALESCE(e->>'pago_em', '') ~ '^\d{4}-\d{2}-\d{2}';
    IF l.cadastrou_em IS NULL OR (v_pago IS NOT NULL AND l.pagou_em IS NULL) THEN
      UPDATE prosp_leads SET cliente_id = c.cliente_id, cadastrou_em = COALESCE(cadastrou_em, agora), pagou_em = COALESCE(pagou_em, v_pago),
        situacao = CASE WHEN v_pago IS NOT NULL THEN 'cliente' ELSE 'cadastrou' END, ia_pendente_desde = NULL, proximo_envio_em = NULL,
        apagar_em = rx_prosp_hoje() + 30 WHERE id = l.id RETURNING * INTO l;
      IF v_pago IS NOT NULL THEN
        INSERT INTO prosp_nao_contatar (resumo, origem, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), 'cliente', l.campanha_id) ON CONFLICT (resumo) DO NOTHING;
      END IF;
      PERFORM rx_prosp_avisar_lead(l, '', CASE WHEN v_pago IS NOT NULL THEN '💰 Prospecção: virou cliente (' || c.cliente_id || ').' ELSE '📝 Prospecção: fez o cadastro (' || c.cliente_id || ').' END);
      k := k + 1;
    END IF;
  END LOOP;
  RETURN k;
END $$;
