-- Teste do sql/108 (DEC-223): a clínica que paga por Pix combinado fora do Asaas (CLI-904, a da Dra. Regina Biasoli). Num
-- banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; os dados são de teste.
-- Confere: a coluna pagamento_fora_asaas existe; sem a CLI-904 nada muda; com a CLI-904 contratada e com o aviso de
-- atraso de 29/11, ela fica marcada e o aviso sai; rodar de novo não muda nada; se ela não for contratada, nada muda e a
-- Central avisa; as outras clínicas não mudam.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/31_pix_sql108_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

SELECT pg_temp.ok(EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'cadastro' AND column_name = 'pagamento_fora_asaas'), 'a coluna pagamento_fora_asaas existe');

-- sem a CLI-904: nada muda
INSERT INTO cadastro (cliente_id, nome_exibicao, modalidade, status, valor_mensal, inadimplencia_aviso) VALUES ('CLI-OUTRA', 'Outra Clínica', 'contratado', 'Ativo', '599', '2026-11-29');
DELETE FROM central_avisos;
\i sql/108_pix_fora_do_asaas_sem_atraso.sql
SELECT pg_temp.ok((SELECT pagamento_fora_asaas = '' AND inadimplencia_aviso = '2026-11-29' FROM cadastro WHERE cliente_id = 'CLI-OUTRA') AND NOT EXISTS (SELECT 1 FROM central_avisos),
  'sem a CLI-904: nada muda, nem nas outras clínicas, e a Central não avisa');

-- a CLI-904 contratada, no ar, com o aviso de atraso do 31 (29/11)
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, modalidade, status, ativo, valor_mensal, data_golive, inadimplencia_aviso, asaas_sem_avisos)
VALUES ('CLI-904', 'Consultório da Dra. Regina Biasoli', 'Regina Biasoli', 'contratado', 'Ativo', 'SIM', '299', '2026-11-28', '2026-11-29', 'SIM');
\i sql/108_pix_fora_do_asaas_sem_atraso.sql
SELECT pg_temp.ok((SELECT pagamento_fora_asaas = 'SIM' AND inadimplencia_aviso = '' AND asaas_sem_avisos = 'SIM' AND status = 'Ativo' FROM cadastro WHERE cliente_id = 'CLI-904'),
  'a CLI-904 fica paga por Pix fora do Asaas, sem o aviso de atraso, e o resto não muda');
SELECT pg_temp.ok((SELECT pagamento_fora_asaas = '' AND inadimplencia_aviso = '2026-11-29' FROM cadastro WHERE cliente_id = 'CLI-OUTRA'), 'a outra clínica não muda');

-- rodar de novo: nada muda
\i sql/108_pix_fora_do_asaas_sem_atraso.sql
SELECT pg_temp.ok((SELECT pagamento_fora_asaas = 'SIM' AND inadimplencia_aviso = '' FROM cadastro WHERE cliente_id = 'CLI-904') AND NOT EXISTS (SELECT 1 FROM central_avisos),
  'rodar de novo não muda nada');

-- a CLI-904 que não é contratada: nada muda e a Central avisa
UPDATE cadastro SET pagamento_fora_asaas = '', inadimplencia_aviso = '2026-11-29', modalidade = 'teste' WHERE cliente_id = 'CLI-904';
\i sql/108_pix_fora_do_asaas_sem_atraso.sql
SELECT pg_temp.ok((SELECT pagamento_fora_asaas = '' AND inadimplencia_aviso = '2026-11-29' FROM cadastro WHERE cliente_id = 'CLI-904')
  AND (SELECT count(*) FROM central_avisos WHERE tipo = 'pix_regina_sql108') = 1, 'sem ser contratada: nada muda e a Central avisa');

ROLLBACK;
