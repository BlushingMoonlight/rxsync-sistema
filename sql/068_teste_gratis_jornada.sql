-- RXSync: a jornada do teste grátis (DEC-166): o teste libera tudo do Gestão e o workflow 25 manda o lembrete de conectar
-- no dia 0, o resumo diário e, no dia 5, o pedido de pagamento com os números da clínica.
-- O que é:
--   1) rx_teste_novo(c) e rx_teste_libera(c): o teste "novo" é o aceito depois deste SQL (a data fica em estado_workflows,
--      'teste_gestao' / 'desde', gravada uma vez). Quem já estava em teste no dia do Merge continua exatamente como
--      estava até o fim do teste (sem recurso novo no meio, sem e-mail novo). O teste novo, enquanto não termina,
--      libera o que o Gestão libera;
--   2) rx_recursos (cópia do sql/046): cada recurso do Gestão vale também com rx_teste_libera; as informações extras ficam
--      com o limite do Gestão (2.000) no teste. O Enterprise nunca é liberado (DEC-063). O nome do plano continua
--      decidindo só pela rx_plano;
--   3) rx_teste_numeros(clínica, de, até): mensagens recebidas, consultas marcadas pela assistente e presenças confirmadas
--      no período (só do banco; sem nome, telefone ou texto);
--   4) rx_teste_jornada(c): o que o workflow 25 precisa para a jornada: se o teste é novo, os números de ontem e os do teste
--      até hoje, o que já foi mandado hoje (resumo, lembrete de conectar) e, quando o plano escolhido não é o Gestão, a
--      lista do que ele não inclui (para o aviso do dia 5 e o do fim); rx_teste_jornada_marcar(clínica, o quê, dia)
--      grava o que foi mandado (estado_workflows, '25_jornada', uma linha por clínica, 60 dias).
-- Quem usa: workflow 25 (Ler cadastros, Classificar e os nós da jornada) e todos que leem a rx_recursos (10, 11, 13, 14,
--   24, 28 e o painel).
-- Pode rodar de novo sem problema: a data do 'desde' é gravada uma vez só (ON CONFLICT DO NOTHING); o resto é CREATE OR
--   REPLACE. Não cria tabela nem coluna.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_recursos (sql/046); só o trecho marcado
--   "sql/068" muda.
-- Revert: rodar de novo a rx_recursos do sql/046 (as funções novas podem ficar; o 25 antigo não as usa).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) teste novo e o que ele libera

-- A partir de quando o teste libera o Gestão: a hora em que este SQL rodou (gravada uma vez).
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('teste_gestao', 'desde', jsonb_build_object('em', now()))
ON CONFLICT (workflow, chave) DO NOTHING;

-- O teste foi aceito depois deste SQL? (data_aceite: "AAAA-MM-DD HH:MM:SS", horário de Brasília, DEC-105.) Sem a data do
-- 'desde' ou sem o aceite, não é novo: nada muda.
CREATE OR REPLACE FUNCTION rx_teste_novo(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE(left(btrim(c.data_aceite), 19) ~ '^\d{4}-\d{2}-\d{2}( \d{2}:\d{2}(:\d{2})?)?$'
    AND left(btrim(c.data_aceite), 19) >= (SELECT to_char((valor->>'em')::timestamptz AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
                                            FROM estado_workflows WHERE workflow = 'teste_gestao' AND chave = 'desde'), false);
$$;

-- O teste novo libera o Gestão enquanto não termina (no "Teste encerrado", "Suspenso", "Cancelado" ou "Dados apagados",
-- volta ao plano escolhido). A clínica interna fica de fora (ela tem o próprio plano).
CREATE OR REPLACE FUNCTION rx_teste_libera(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' AND COALESCE(btrim(c.interna), '') <> 'SIM'
     AND btrim(COALESCE(c.status, '')) NOT IN ('Teste encerrado', 'Suspenso', 'Cancelado', 'Dados apagados')
     AND rx_teste_novo(c);
$$;

-- ============================================================ 2) rx_recursos com o teste

-- O que vale para a clínica: cada recurso do Gestão = o plano não é Essencial OU há liberação em vigor OU (sql/068) é um
-- teste novo em andamento. Mais enterprise, avisos_eventos, info_extra e a lista dos liberados.
-- (cópia do sql/046; sql/068: o teste novo libera o Gestão, DEC-166)
CREATE OR REPLACE FUNCTION rx_recursos(c cadastro) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_teste boolean := rx_teste_libera(c);
  g boolean := NOT rx_plano_essencial(c.plano) OR v_teste; lib text[]; r jsonb := '{}'; k text; v_ent boolean := rx_plano_enterprise(c.plano);
BEGIN
  SELECT COALESCE(array_agg(l.recurso ORDER BY l.recurso), '{}') INTO lib FROM recursos_liberados l
   WHERE l.cliente_id = c.cliente_id AND l.revogado_em IS NULL AND (l.ate IS NULL OR l.ate >= rx_central_hoje());
  FOREACH k IN ARRAY rx_recursos_liberaveis() LOOP
    r := r || jsonb_build_object(k, g OR k = ANY (lib));
  END LOOP;
  RETURN r || jsonb_build_object(
    'enterprise', v_ent,
    'avisos_eventos', v_ent OR btrim(COALESCE(c.interna, '')) = 'SIM',
    -- Informações extras: o limite da clínica, ou o do plano pela rx_plano (sql/046); no teste novo, o do Gestão (sql/068).
    'info_extra', COALESCE(CASE WHEN btrim(COALESCE(c.limite_info_extra, '')) ~ '^\d{3,5}$' THEN btrim(c.limite_info_extra)::int END,
                           CASE WHEN rx_plano(c.plano) = 'enterprise' THEN 10000
                                WHEN rx_plano(c.plano) = 'gestao' OR v_teste THEN 2000 ELSE 500 END),
    'teste_gestao', v_teste,
    'liberados', to_jsonb(lib));
END $$;

-- ============================================================ 3) os números do teste

-- Mensagens recebidas, consultas marcadas pela assistente (sem bloqueio) e presenças confirmadas pelo lembrete, entre
-- os dias p_de e p_ate (inclusive, no fuso de Brasília). Só contagens.
CREATE OR REPLACE FUNCTION rx_teste_numeros(p_cliente text, p_de date, p_ate date) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'mensagens', COALESCE((SELECT sum(u.recebidas) FROM uso_mensagens u WHERE u.cliente_id = p_cliente AND u.dia BETWEEN p_de AND p_ate), 0),
    'consultas_ia', (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = p_cliente AND a.criado_por = 'ia'
                       AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND (a.criado_em AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_de AND p_ate),
    'confirmacoes', (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = p_cliente AND a.presenca_confirmada
                       AND (a.presenca_em AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_de AND p_ate));
$$;

-- ============================================================ 4) a jornada para o workflow 25

-- O que o Gestão tem e o Essencial não (para dizer, no dia 5 e no fim, o que o plano escolhido não inclui).
CREATE OR REPLACE FUNCTION rx_teste_nao_inclui(c cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_plano_essencial(c.plano) THEN to_jsonb(ARRAY['lista de espera', 'pesquisa de satisfação e convite do Google',
    'avisos de retorno e convites para quem sumiu', 'leitura de fotos e PDFs', 'perguntas antes de agendar', 'agenda por médico',
    'cadastro de pacientes', 'assistente de gestão pelo seu WhatsApp']) ELSE '[]'::jsonb END;
$$;

-- Para o workflow 25: só para o teste novo. Os números de ontem e os do teste (do go-live até ontem), o que já foi
-- mandado (resumo e lembrete de conectar, com o dia) e o que o plano escolhido não inclui.
CREATE OR REPLACE FUNCTION rx_teste_jornada(c cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN NOT rx_teste_novo(c) OR lower(btrim(COALESCE(c.modalidade, ''))) <> 'teste' THEN jsonb_build_object('novo', false)
  ELSE jsonb_build_object(
    'novo', true,
    'ontem', rx_teste_numeros(c.cliente_id, rx_central_hoje() - 1, rx_central_hoje() - 1),
    'no_teste', rx_teste_numeros(c.cliente_id, COALESCE(rx_data_segura(btrim(c.data_golive)), rx_central_hoje()), rx_central_hoje()),
    'enviado', COALESCE((SELECT valor FROM estado_workflows WHERE workflow = '25_jornada' AND chave = c.cliente_id), '{}'::jsonb),
    'nao_inclui', rx_teste_nao_inclui(c)) END;
$$;

-- O workflow 25 grava o que mandou (p_tipo: resumo ou conectar) e o dia. Uma linha por clínica; as de mais de 60 dias saem.
CREATE OR REPLACE FUNCTION rx_teste_jornada_marcar(p_cliente text, p_tipo text, p_dia text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' OR p_tipo NOT IN ('resumo', 'conectar') OR COALESCE(p_dia, '') !~ '^\d{4}-\d{2}-\d{2}$' THEN RETURN false; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('25_jornada', btrim(p_cliente), jsonb_build_object(p_tipo, p_dia))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = estado_workflows.valor || jsonb_build_object(p_tipo, p_dia), atualizado_em = now();
  DELETE FROM estado_workflows WHERE workflow = '25_jornada' AND atualizado_em < now() - interval '60 days';
  RETURN true;
END $$;
