SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/202 · As perguntas antes de agendar com o Reservio (DEC-375, DEC-374, #220).
-- O que é: com o Reservio, a assistente (workflow 10) passa a fazer as perguntas antes de agendar, depois da escolha do
--   horário e antes da reserva, e as respostas ficam só na RXSync (nunca vão ao Reservio). Duas colunas e duas funções:
--   - cadastro.func_preconsulta_reservio: a chave própria, "Perguntas antes de agendar também com o Reservio". Entra
--     DESLIGADA para todas as clínicas (vazio): nada muda para a clínica que usa o Reservio no dia do Merge, mesmo com
--     a chave "Perguntas antes de agendar" ligada e perguntas cadastradas;
--   - perguntas_preconsulta.reservio_servico_id: a pergunta de um serviço do Reservio (o código de lá), no lugar do tipo
--     de consulta. Vazio = não é de um serviço (a de hoje). Sem o Reservio, a pergunta de um serviço não é feita;
--   - rx_preconsulta_reservio_ligada(cliente): o plano (recurso preconsulta), a chave de hoje e a chave nova ligados;
--   - rx_preconsulta_reservio_perguntas(cliente, servico): as perguntas que valem com o Reservio: as gerais (sem tipo e
--     sem serviço) e as do serviço escolhido, na ordem da clínica. A pergunta de um tipo de consulta não é feita (com o
--     Reservio, os tipos não valem). Chave desligada: nenhuma.
-- Quem usa: o workflow 10 (a ferramenta perguntas_preconsulta) e o 12 ("Ler integração (assistente)", o marcar).
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_preconsulta_reservio text NOT NULL DEFAULT '';
COMMENT ON COLUMN cadastro.func_preconsulta_reservio IS 'Perguntas antes de agendar também com o Reservio (DEC-375): SIM liga, junto com func_preconsulta e o plano; vazio = desligado (o padrão, DEC-374).';

ALTER TABLE perguntas_preconsulta ADD COLUMN IF NOT EXISTS reservio_servico_id text;
COMMENT ON COLUMN perguntas_preconsulta.reservio_servico_id IS 'Código do serviço do Reservio da pergunta (DEC-375); vazio = não é de um serviço. Só vale com o Reservio e a chave func_preconsulta_reservio.';

CREATE OR REPLACE FUNCTION rx_preconsulta_reservio_ligada(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT COALESCE((rx_recursos(c) ->> 'preconsulta')::boolean, false)
                          AND upper(btrim(COALESCE(c.func_preconsulta, ''))) = 'SIM'
                          AND upper(btrim(COALESCE(c.func_preconsulta_reservio, ''))) = 'SIM'
                   FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), false);
$$;
COMMENT ON FUNCTION rx_preconsulta_reservio_ligada(text) IS 'As perguntas antes de agendar valem com o Reservio (DEC-375): o plano, func_preconsulta e func_preconsulta_reservio ligados.';

CREATE OR REPLACE FUNCTION rx_preconsulta_reservio_perguntas(p_cliente text, p_servico text)
RETURNS TABLE (id bigint, texto text, obrigatoria boolean, ordem integer, reservio_servico_id text) LANGUAGE sql STABLE AS $$
  SELECT p.id, p.texto, p.obrigatoria, p.ordem, p.reservio_servico_id
  FROM perguntas_preconsulta p
  WHERE rx_preconsulta_reservio_ligada(p_cliente) AND p.cliente_id = p_cliente AND p.ativo AND p.tipo_consulta_id IS NULL
    AND (COALESCE(p.reservio_servico_id, '') = '' OR p.reservio_servico_id = btrim(COALESCE(p_servico, '')))
  ORDER BY p.ordem, (COALESCE(p.reservio_servico_id, '') <> ''), p.id
  LIMIT 20;
$$;
COMMENT ON FUNCTION rx_preconsulta_reservio_perguntas(text, text) IS 'As perguntas antes de agendar com o Reservio (DEC-375): as gerais e as do serviço do Reservio, sem as de tipo de consulta; nenhuma com a chave desligada.';

-- DEC-355: a leitura do orquestrador passa a ver as colunas novas.
SELECT rx_leitura_liberar();
