-- Teste do sql/090 (pente fino da camada 2, D-01, DEC-193): o assistente da Central não propõe as 5 ações da DEC-190
-- (excluir clínica, excluir em lote, marcar como teste, trocar o e-mail de entrada e a modalidade), que só a tela roda.
-- Antes do sql/090, elas estavam na lista do assistente, a proposta era aceita e o Confirmar devolvia "Ação inválida".
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_central_ia_acoes_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

SELECT pg_temp.ok(NOT (rx_central_ia_acoes() && ARRAY['cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste',
                                                        'cliente_editar_login', 'cliente_editar_modalidade']),
  'as 5 ações da DEC-190 ficam fora da lista do assistente');
SELECT pg_temp.ok(rx_central_ia_acoes() @> ARRAY['cliente_editar_assistente', 'situacao_pausar', 'ligar_chave'],
  'as outras ações continuam na lista');
-- sql/109 (DEC-224): nada da prospecção e o preço do token da IA só pela tela Métricas.
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM unnest(rx_central_ia_acoes()) a WHERE a LIKE 'prosp%') AND NOT ('custo_ia_preco_salvar' = ANY (rx_central_ia_acoes())),
  'a lista do assistente não tem ação da prospecção nem o preço do token');
SELECT pg_temp.ok(NOT (rx_central_ia_ferramentas()::text LIKE '%cliente_excluir%'), 'a lista que a OpenAI recebe não traz as ações de excluir');

-- a proposta de excluir é recusada antes de virar proposta
INSERT INTO central_sessoes (token_hash, expira_em, como) VALUES (rx_central_sha('teste-090'), now() + interval '1 hour', 'teste');
INSERT INTO central_ia_pedidos (sessao_id, mensagens) VALUES ((SELECT id FROM central_sessoes WHERE token_hash = rx_central_sha('teste-090')), '[]');
SELECT pg_temp.ok(rx_central_ia_propor((SELECT max(id) FROM central_ia_pedidos), 'cliente_excluir', '{"cliente_id": "CLI-001", "motivo": "teste"}', 'Excluir')
                  ->> 'mensagem' = 'Esta ação fica fora do assistente: o Jean faz pela tela.',
  'propor excluir uma clínica é recusado: o Jean faz pela tela');

ROLLBACK;
