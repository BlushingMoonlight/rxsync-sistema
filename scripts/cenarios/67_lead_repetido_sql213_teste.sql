-- Teste do sql/213 (DEC-396): os três pontos do revisor no "Excluir a clínica" do lead repetido.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, os telefones e os e-mails são inventados.
-- Confere: (a) o nome do representante sozinho não casa (o homônimo de outra clínica e o da clínica interna seguem o
-- caminho de antes) e, junto com o telefone, entra na resposta; (b) o telefone genérico (dígitos todos iguais) não casa;
-- (c) o lead com instância na Evolution, cliente no Asaas ou caixa no Chatwoot (o website_token ou um inbox_id) segue o caminho de antes, pelo 31, sem
-- perder a instância nem o cliente, e a resposta diz que nenhum e-mail vai à clínica (lead sem aceite; desde o sql/233, DEC-424).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/67_lead_repetido_sql213_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.excluir(p_cliente text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_clinicas('cliente_excluir', repeat('1', 64),
    jsonb_build_object('cliente_id', p_cliente, 'confirmacao', 'CONFIRMAR', 'motivo', 'Cadastro repetido',
      'confirmacao_nome', (SELECT rx_central_nome(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY row_number LIMIT 1)),
    '10.0.0.1', 'iPad · Safari') $$;

DELETE FROM cadastro WHERE cliente_id LIKE 'CLI-R213-%';
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, numero_whatsapp, status, modalidade, ativo, interna, data_aceite,
                      instancia_evolution, asaas_cliente_id, website_token) VALUES
  ('CLI-R213-CONTA', 'Clínica Exemplo', 'Ana Exemplo', 'conta@exemplo.com.br', '41999990001', '00000000000', 'Em teste', 'teste', 'NAO', '', '2026-12-14 10:00:00', '', '', ''),
  ('CLI-R213-INT', 'Clínica Interna', 'Davi Interno', 'interna@exemplo.com.br', '41911110009', '', 'Ativo', 'contratado', 'SIM', 'SIM', '2026-01-10 10:00:00', '', '', ''),
  ('CLI-R213-HOM', '', 'Ana Exemplo', 'outra@exemplo.com.br', '41922220002', '', 'Lead sem aceite', '', 'NAO', '', '', '', '', ''),
  ('CLI-R213-HINT', '', 'davi  interno', 'outro@exemplo.com.br', '41933330003', '', 'Lead sem aceite', '', 'NAO', '', '', '', '', ''),
  ('CLI-R213-JUNTO', '', 'ANA exemplo', 'junto@exemplo.com.br', '(41) 99999-0001', '', 'Lead sem aceite', '', 'NAO', '', '', '', '', ''),
  ('CLI-R213-ZERO', '', 'Beto Zero', 'zero@exemplo.com.br', '00000000000', '', 'Lead sem aceite', '', 'NAO', '', '', '', '', ''),
  ('CLI-R213-EVO', '', 'Caio Evo', 'conta@exemplo.com.br', '41944440004', '', 'Lead sem aceite', '', 'NAO', '', '', 'inst-exemplo-213', '', ''),
  ('CLI-R213-ASA', '', 'Dora Asaas', 'conta@exemplo.com.br', '41955550005', '', 'Lead sem aceite', '', 'NAO', '', '', '', 'cus_000000000213', ''),
  ('CLI-R213-CHAT', '', 'Eva Chat', 'conta@exemplo.com.br', '41966660006', '', 'Lead sem aceite', '', 'NAO', '', '', '', '', 'tok-exemplo-213'),
  ('CLI-R213-INBOX', '', 'Ivo Caixa', 'conta@exemplo.com.br', '41977770007', '', 'Lead sem aceite', '', 'NAO', '', '', '', '', '');
UPDATE cadastro SET inbox_id_teste = '213' WHERE cliente_id = 'CLI-R213-INBOX';

-- (a) o homônimo de outra clínica e o da clínica interna: o caminho de antes
SELECT pg_temp.ok(rx_cadastro_conta_igual(c) IS NULL, 'o nome sozinho não casa: ' || c.cliente_id) FROM cadastro c WHERE c.cliente_id IN ('CLI-R213-HOM', 'CLI-R213-HINT');
SELECT pg_temp.ok((SELECT jsonb_typeof(r -> 'email_clinica') IS DISTINCT FROM 'object' AND r -> 'agora' IS NOT NULL FROM (SELECT pg_temp.excluir('CLI-R213-HOM') AS r) x),
  'o homônimo: o caminho de antes, sem o e-mail (lead sem aceite, sql/233)');
-- (a) o nome junto com o telefone: sai sem e-mail e a resposta diz os dois
CREATE TEMP TABLE rj AS SELECT pg_temp.excluir('CLI-R213-JUNTO') AS r;
SELECT pg_temp.ok((SELECT r -> 'email_clinica' IS NULL AND r -> 'resposta' ->> 'mensagem' LIKE '%o mesmo telefone e o mesmo nome do representante%CLI-R213-CONTA%' FROM rj),
  'o nome junto com o telefone: sem e-mail, e a resposta diz os dois');
-- (b) o telefone genérico não casa com o WhatsApp "00000000000" da conta
SELECT pg_temp.ok(rx_cadastro_tel_chave('00000000000') IS NULL AND rx_cadastro_tel_chave('(41) 99999-9999') IS NULL AND rx_cadastro_tel_chave('41999990001') IS NOT NULL,
  'a chave do telefone de dígitos todos iguais é nula');
SELECT pg_temp.ok((SELECT rx_cadastro_conta_igual(c) IS NULL FROM cadastro c WHERE c.cliente_id = 'CLI-R213-ZERO'), 'o telefone genérico não casa');
SELECT pg_temp.ok((SELECT jsonb_typeof(r -> 'email_clinica') IS DISTINCT FROM 'object' AND r -> 'agora' IS NOT NULL FROM (SELECT pg_temp.excluir('CLI-R213-ZERO') AS r) x), 'o telefone genérico: o caminho de antes (sem o e-mail, sql/233)');
-- (c) com algo fora do banco: o caminho de antes, pelo 31, e a resposta diz que não há e-mail
CREATE TEMP TABLE rf AS SELECT c.cliente_id, pg_temp.excluir(c.cliente_id) AS r FROM cadastro c WHERE c.cliente_id IN ('CLI-R213-EVO', 'CLI-R213-ASA', 'CLI-R213-CHAT', 'CLI-R213-INBOX');
SELECT pg_temp.ok(jsonb_typeof(r -> 'email_clinica') IS DISTINCT FROM 'object' AND r -> 'agora' -> 0 ->> 'acao' = 'desconectar'
                  AND r -> 'resposta' ->> 'mensagem' LIKE 'Este lead repete a conta CLI-R213-CONTA, mas tem %nenhum e-mail vai à clínica (lead sem aceite).%',
  'com algo fora do banco, o caminho de antes e o aviso do e-mail: ' || cliente_id) FROM rf;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'mensagem' LIKE '%instância na Evolution%' FROM rf WHERE cliente_id = 'CLI-R213-EVO')
              AND (SELECT r -> 'resposta' ->> 'mensagem' LIKE '%cliente no Asaas%' FROM rf WHERE cliente_id = 'CLI-R213-ASA')
              AND (SELECT r -> 'resposta' ->> 'mensagem' LIKE '%caixa no Chatwoot%' FROM rf WHERE cliente_id = 'CLI-R213-CHAT')
              AND (SELECT r -> 'resposta' ->> 'mensagem' LIKE '%caixa no Chatwoot%' FROM rf WHERE cliente_id = 'CLI-R213-INBOX'), 'a resposta diz o que há fora (também só pelo inbox_id_teste)');
SELECT pg_temp.ok((SELECT instancia_evolution = 'inst-exemplo-213' AND btrim(cancelar_em) <> '' AND status = 'Lead sem aceite' FROM cadastro WHERE cliente_id = 'CLI-R213-EVO')
              AND (SELECT asaas_cliente_id = 'cus_000000000213' FROM cadastro WHERE cliente_id = 'CLI-R213-ASA'),
  'a instância e o cliente do Asaas ficam para o 31');
SELECT pg_temp.ok((SELECT count(*) FROM central_registro WHERE evento = 'lead_repetido_excluido' AND detalhe ->> 'cliente_id' IN ('CLI-R213-EVO', 'CLI-R213-ASA', 'CLI-R213-CHAT', 'CLI-R213-INBOX')) = 0,
  'nenhum deles conta como lead repetido excluído');
ROLLBACK;
