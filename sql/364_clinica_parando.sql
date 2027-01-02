-- ============================================================================================================
-- sql/364 · A Central mostra a clínica que está parando de usar (DEC-604)
-- O que é: três sinais por clínica que já é cliente e está no ar há 14 dias ou mais, sem nota e sem mensagem à clínica:
--   há quantos dias ninguém entra no painel, as consultas marcadas nos últimos 14 dias contra os 14 dias de antes, e o WhatsApp
--   fora do ar. Em Hoje da Central entram só os dois primeiros (o WhatsApp já tem a linha dele).
-- Quem usa: o workflow 04 (Hoje e a ficha da clínica), pela rx_central_tela_inicio e pela rx_central_tela_cliente.
-- Nada é gravado. Nenhum dado de paciente sai: só contagens. Pode rodar de novo.
-- ============================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) os sinais de uma clínica
-- Nula: não é cliente no ar há 14 dias (o teste e a implantação têm o acompanhamento deles), ou é interna.
CREATE OR REPLACE FUNCTION rx_clinica_sinais(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
           'entrou_em', e.em,
           'dias_sem_entrar', CASE WHEN e.em IS NOT NULL THEN rx_central_hoje() - (e.em AT TIME ZONE 'America/Sao_Paulo')::date END,
           'consultas', a.agora, 'consultas_antes', a.antes,
           'whatsapp_fora_desde', (SELECT w.desde FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id AND w.estado <> 'open'),
           -- Ninguém entra há 14 dias ou mais (ou nunca entrou).
           'sem_entrar', e.em IS NULL OR e.em < now() - interval '14 days',
           -- Caiu para a metade ou menos, e só quando antes havia 6 ou mais: com menos, a diferença é acaso. Precisa dos 28 dias no ar.
           'consultas_cairam', c.golive <= rx_central_hoje() - 28 AND a.antes >= 6 AND a.agora * 2 <= a.antes)
    FROM (SELECT x.cliente_id, rx_maria_data(x.data_golive) AS golive FROM cadastro x
           WHERE x.cliente_id = p_cliente AND rx_clinica_coluna(x) IN ('ativo', 'atraso') ORDER BY x.row_number LIMIT 1) c
    CROSS JOIN LATERAL (SELECT GREATEST((SELECT max(r.quando) FROM painel_registro r WHERE r.cliente_id = c.cliente_id AND r.evento = 'entrada'),
                                        (SELECT max(s.ultimo_uso_em) FROM painel_sessoes s WHERE s.cliente_id = c.cliente_id)) AS em) e
    CROSS JOIN LATERAL (SELECT count(*) FILTER (WHERE g.criado_em >= now() - interval '14 days')::int AS agora,
                               count(*) FILTER (WHERE g.criado_em < now() - interval '14 days')::int AS antes
                          FROM agendamentos g WHERE g.cliente_id = c.cliente_id AND g.criado_em >= now() - interval '28 days'
                           AND COALESCE(g.servico, '') <> 'BLOQUEIO' AND g.importacao_agenda_id IS NULL) a
   WHERE c.golive <= rx_central_hoje() - 14;
$$;
COMMENT ON FUNCTION rx_clinica_sinais(text) IS 'Os sinais de uso de uma clínica cliente, no ar há 14 dias ou mais, para a Central (sql/364, DEC-604): quando alguém entrou no painel, as consultas marcadas nos últimos 14 dias e nos 14 de antes (sem bloqueio nem importada) e o WhatsApp fora. Nula para quem não é cliente no ar. Só contagens, nunca dado de paciente.';

-- ============================================================ 2) a lista para Hoje
CREATE OR REPLACE FUNCTION rx_central_clinicas_parando() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(s.sinais || jsonb_build_object('cliente_id', s.cliente_id, 'nome', s.nome)
                            ORDER BY (s.sinais->>'consultas_cairam')::boolean DESC, s.nome), '[]')
    FROM (SELECT c.cliente_id, rx_central_nome(c) AS nome, rx_clinica_sinais(c.cliente_id) AS sinais FROM cadastro c
           WHERE btrim(COALESCE(c.status, '')) = 'Ativo') s
   WHERE (s.sinais->>'sem_entrar')::boolean OR (s.sinais->>'consultas_cairam')::boolean;
$$;
COMMENT ON FUNCTION rx_central_clinicas_parando() IS 'As clínicas clientes com algum sinal de parada, para Hoje da Central (sql/364, DEC-604): ninguém entra no painel há 14 dias, ou as consultas marcadas caíram para a metade ou menos. O WhatsApp fora tem a linha dele.';

-- ============================================================ 3) as duas telas da Central (cópias do sql/285; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_set(b, '{pendencias}', COALESCE(b->'pendencias', '{}') || rx_central_tela_inicio_indicacoes()
           || jsonb_build_object('clinicas_parando', rx_central_clinicas_parando())   -- sql/364 (DEC-604)
           -- sql/275 (DEC-485): só com o CRM ligado. sql/285 (DEC-496): e quantas clínicas têm "Precisa de você" em cada quadro, a mesma conta do filtro.
           || CASE WHEN rx_central_cfg('tela_leads_crm') = 'SIM' THEN (SELECT jsonb_build_object('leads_esperam', count(*) FILTER (WHERE x.espera),
                'leads_precisam', count(DISTINCT COALESCE((x.l).junto_de, x.id)) FILTER (WHERE x.precisa_jean IS NOT NULL AND x.quadro = 'leads'),
                'clientes_precisam', count(DISTINCT COALESCE((x.l).junto_de, x.id)) FILTER (WHERE x.precisa_jean IS NOT NULL AND x.quadro = 'clientes')) FROM rx_crm_lista() x) ELSE '{}' END)
    FROM (SELECT rx_central_tela_inicio_ind() AS b) t
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  SELECT CASE WHEN jsonb_typeof(b->'cliente') = 'object'
           THEN jsonb_set(b, '{cliente}', (b->'cliente') || jsonb_build_object('indicacao', rx_indicacao_da_clinica(p_cliente),
                    'relacao', (SELECT rx_relacao(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1),   -- sql/272 (DEC-483)
                    'quadro', (SELECT CASE WHEN rx_clinica_coluna(c) IS NOT NULL THEN 'clientes' WHEN rx_relacao(c) IS NOT NULL THEN 'leads' END FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1),   -- sql/285 (DEC-496)
                    'coluna', (SELECT COALESCE(rx_clinica_coluna(c), (SELECT l.coluna FROM crm_leads l WHERE l.cliente_id = c.cliente_id)) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1),
                    'sinais', rx_clinica_sinais(p_cliente))   -- sql/364 (DEC-604)
                  -- sql/232 (DEC-422): o lead repetido, para o diálogo do "Excluir a clínica".
                  || CASE WHEN rx_central_lead_repetido(p_cliente) IS NULL THEN '{}'::jsonb
                          ELSE jsonb_build_object('lead_repetido', rx_central_lead_repetido(p_cliente)) END)
           ELSE b END
    FROM (SELECT rx_central_tela_cliente_ind(p_cliente) AS b) t
$$;

SELECT rx_leitura_liberar();
