-- Teste do sql/265 (DEC-475): o teste ao vivo com a clínica de exemplo e o nome de quem testa. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados. Tudo numa transação desfeita no fim; as pessoas e os telefones são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/79_teste_ao_vivo_sql265_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM mini_teste;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;

-- 1) Criar: com o nome (10 parâmetros) e como o 40 de antes da publicação (9).
CREATE TEMP TABLE t AS SELECT
  (SELECT id FROM rx_mini_teste_criar('5548984125901', '', 'nao_disse', '["Dra. Helena"]', '{"clinica": "Clínica Vila Modelo", "areas": []}', '{}', 'https://rxsync.com.br/', '200.1.1.1', '{"aceite": "SIM", "texto": "o texto", "politica": "2026-12-v43"}', '  Ana Beatriz ')) AS novo,
  (SELECT id FROM rx_mini_teste_criar('5548984125902', 'Clínica Inventada', 'cardiologia', '["Dra. Ana"]', '{"rotulo": "Cardiologia"}', '{}', '/', '200.1.1.2', '{}')) AS antigo;
SELECT pg_temp.ok((SELECT m.nome = 'Ana Beatriz' AND m.clinica = '' AND m.aceite_whatsapp AND m.aceite_whatsapp_texto = 'o texto' AND m.aceite_whatsapp_politica = '2026-12-v43' FROM mini_teste m, t WHERE m.id::text = t.novo), 'grava o nome, o aceite e a versão da Política, sem clínica');
SELECT pg_temp.ok((SELECT m.nome = '' AND m.clinica = 'Clínica Inventada' AND m.aceite_whatsapp_politica = '' FROM mini_teste m, t WHERE m.id::text = t.antigo), 'a chamada de 9 parâmetros continua valendo');
SELECT pg_temp.ok((SELECT r.sessao->>'nome' = 'Ana Beatriz' FROM t, rx_mini_teste_reservar(t.novo::uuid) r), 'a reserva devolve o nome para a assistente');

-- 2) Os limites continuam: 3 por WhatsApp em 24 horas e 8 por IP.
SELECT rx_mini_teste_criar('5548984125901', '', 'nao_disse', '[]', '{}', '{}', '/', '200.1.1.3', '{}', 'Ana') FROM generate_series(1, 2);
SELECT pg_temp.ok((SELECT id IS NULL AND por_telefone = 3 FROM rx_mini_teste_criar('5548984125901', '', 'nao_disse', '[]', '{}', '{}', '/', '200.1.1.4', '{}', 'Ana')), 'o 4º teste do mesmo WhatsApp no dia não entra');
SELECT rx_mini_teste_criar('554898412600' || g, '', 'nao_disse', '[]', '{}', '{}', '/', '200.9.9.9', '{}', 'Ana') FROM generate_series(1, 8) g;
SELECT pg_temp.ok((SELECT id IS NULL AND por_ip = 8 FROM rx_mini_teste_criar('5548984126009', '', 'nao_disse', '[]', '{}', '{}', '/', '200.9.9.9', '{}', 'Ana')), 'o 9º teste do mesmo IP no dia não entra');

-- 3) A Central: o nome, sem clínica e sem a chave "nao_disse"; depois, a especialidade pedida.
SELECT pg_temp.ok((SELECT f.nome = 'Ana Beatriz' AND f.clinica IS NULL AND f.detalhe->>'especialidade' IS NULL FROM rx_leads_fontes() f, t WHERE f.fonte = 'teste' AND f.ref = t.novo), 'o lead sai com o nome, sem clínica');
SELECT pg_temp.ok((SELECT f.nome IS NULL AND f.clinica = 'Clínica Inventada' AND f.detalhe->>'especialidade' = 'Cardiologia' FROM rx_leads_fontes() f, t WHERE f.fonte = 'teste' AND f.ref = t.antigo), 'o lead do teste de antes fica como era');
SELECT pg_temp.ok((SELECT (d->>'Não disse')::int > 0 AND (d->>'Cardiologia')::int = 1 AND NOT d ? 'nao_disse' FROM (SELECT rx_central_tela_funil_completo()->'mini_teste_por_especialidade_90d' AS d) x), 'Análise › Crescimento: o nome da especialidade e "Não disse", nunca a chave');
CREATE TEMP TABLE velha AS SELECT id FROM rx_mini_teste_criar('5548984125977', '', 'nao_disse', '[]', '{}', '{}', '/', '200.1.1.77', '{"aceite": "SIM", "politica": "2020-01-v1"}', 'Ana');
SELECT pg_temp.ok((SELECT m.aceite_whatsapp AND m.aceite_whatsapp_politica = '' FROM mini_teste m, velha v WHERE m.id::text = v.id), 'versão da Política que não vale não é gravada');

-- 4) A Maria: o nome e o telefone; nunca a clínica de exemplo, quem atende nela nem a especialidade do papel de paciente.
UPDATE mini_teste SET n_msgs = 5, especialidade = 'pediatria', config = config || '{"rotulo": "Pediatria"}' FROM t WHERE id::text IN (t.novo, t.antigo);
SELECT pg_temp.ok((SELECT s.corpo #>> '{pessoa,nome}' = 'Ana Beatriz' AND s.corpo #>> '{pessoa,telefone}' <> '' AND s.corpo #>> '{empresa,nome}' IS NULL
  AND s.corpo #>> '{dados,especialidade}' IS NULL AND s.corpo #> '{dados,profissionais}' = '[]' AND s.corpo #>> '{consentimento,whatsapp}' = 'true' AND s.corpo::text !~ 'Vila Modelo|Helena|ediatria'
  FROM maria_saida s, t WHERE s.tipo = 'mini_teste.concluido' AND s.ref_externa = t.novo), 'a Maria recebe o nome e o aceite, e nada da clínica de exemplo');
SELECT pg_temp.ok((SELECT s.corpo #>> '{empresa,nome}' = 'Clínica Inventada' AND s.corpo #>> '{dados,especialidade}' IS NOT NULL FROM maria_saida s, t WHERE s.tipo = 'mini_teste.concluido' AND s.ref_externa = t.antigo), 'o teste de antes vai como ia');

-- 5) A Política.
SELECT pg_temp.ok(rx_politica_vigente()->>'versao' = '2026-12-v44' AND (rx_politica_vigente()->'aceitas') ? '2026-12-v43', 'a Política v44 (sql/284), com a v43 ainda aceita');
ROLLBACK;
