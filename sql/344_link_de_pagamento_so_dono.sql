-- =====================================================================================================================
-- sql/344 · O link de pagamento da clínica só o dono muda (DEC-577).
-- O que é: o link para onde o paciente paga passa a ser do dono da conta, como já é conectar o Asaas (DEC-115). A equipe vê o
--   link, liga e desliga o envio, muda a frase e manda o link de uma consulta, como antes.
--   1) rx_painel_campos_so_dono: entra o pagamento_link ("Link de pagamento da clínica");
--   2) rx_painel_pode: a equipe que salva um tipo de consulta com um link diferente do guardado recebe a recusa, e nada é
--      salvo; com o mesmo link (ou sem ele), o tipo é salvo como antes (só no trecho).
-- Quem usa: o workflow 24 (_recusa) e o rx_painel_cadastro_gravar.
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não.
-- Mudada só no trecho (um SQL futuro parte desta versão): rx_painel_pode.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_painel_campos_so_dono() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'email', 'E-mail da conta', 'telefone', 'Telefone do responsável', 'numero_reserva', 'Telefone da recepção',
    'resp_tecnico_nome', 'Responsável técnico', 'resp_tecnico_conselho', 'Registro no conselho',
    'assistente_dono_ativa', 'Assistente de gestão', 'dono_whatsapp', 'Números autorizados',
    'dono_pode_editar', 'O assistente pode fazer alterações', 'briefing_horario', 'Horário do resumo', 'briefing_dias', 'Dias do resumo',
    'pagamento_link', 'Link de pagamento da clínica');
$$;

DO $do$
DECLARE v text := pg_get_functiondef('rx_painel_pode(text, text, jsonb)'::regprocedure);
        antes text := $a$  IF p_acao = 'salvar' AND jsonb_typeof(d) = 'object' THEN$a$;
BEGIN
  IF strpos(v, 'sql/344') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/344: a rx_painel_pode mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  -- sql/344 (DEC-577): o link de pagamento do tipo de consulta, como o geral, só o dono muda.
  IF p_acao = 'agenda_tipo_salvar' AND jsonb_typeof(d) = 'object' AND d ? 'link_pagamento'
     AND (btrim(COALESCE(d->>'link_pagamento', '')) IS DISTINCT FROM btrim(COALESCE((SELECT t.link_pagamento FROM tipos_consulta t
           WHERE t.cliente_id = u.cliente_id AND t.id::text = btrim(COALESCE(d->>'id', ''))), ''))
          -- o código que não acha o tipo (escrito de outro jeito) não passa por tipo novo
          OR (btrim(COALESCE(d->>'id', '')) <> '' AND NOT EXISTS (SELECT 1 FROM tipos_consulta t
           WHERE t.cliente_id = u.cliente_id AND t.id::text = btrim(d->>'id')))) THEN
    RETURN 'Só o dono da conta pode mudar: Link de pagamento. Nada foi salvo.';
  END IF;
$a$ || antes);
END $do$;
