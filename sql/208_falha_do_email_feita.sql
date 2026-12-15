SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/208 · A falha do e-mail de cobrança que ficou sem ir ao Asaas fecha quando o e-mail daquela clínica chega lá (DEC-391, #66).
-- O que é: sem o endereço do Asaas vindo do banco, o salvar do painel (workflow 24) grava o cadastro, mas a troca do e-mail
--   de cobrança não vai ao Asaas, e a falha fica aberta na Central (uma por clínica desde 14/12/2026, com o código dela no
--   tipo). Pelo padrão da DEC-349, ela só fecharia depois de 3 rodadas com sucesso do nó "Atualizar e-mail no Asaas", que
--   quase nunca roda: ficaria aberta para sempre. Aqui, a rx_central_falha_feita(workflow, tipo) dá a falha aberta como
--   feita quando o próprio trabalho dela foi feito (o e-mail da clínica chegou ao Asaas): a sequência de sucessos vai a 3
--   na hora, e o 01 (rx_central_falhas_vigiar, sql/192) fecha a falha na hora seguinte, com o "Voltou a funcionar" uma vez,
--   como as outras. A falha que se repete depois volta a sequência a zero, como sempre (rx_central_falha_registrar).
-- Quem usa: o workflow 24, nó "Fechar falha do e-mail (central)", depois do "Atualizar e-mail no Asaas" sem erro.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_central_falha_feita(p_workflow text, p_tipo text) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  -- Só a falha aberta desse workflow e desse tipo; a mesma regra de tamanho da rx_central_falha_registrar (sql/192).
  UPDATE central_falhas_estado SET sucessos = GREATEST(sucessos, 3), sucesso_em = now(), sucesso_execucao = NULL
   WHERE resolvida_em IS NULL AND workflow = left(COALESCE(p_workflow, ''), 120)
     AND tipo = left(COALESCE(NULLIF(trim(p_tipo), ''), 'erro'), 80) AND ultima_em < now();
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_central_falha_feita(text, text) IS 'Workflow 24 ("Fechar falha do e-mail (central)"): o trabalho que a falha aberta pedia foi feito (o e-mail de cobrança da clínica chegou ao Asaas); a sequência de sucessos vai a 3 e o 01 fecha a falha na hora seguinte, com o "Voltou a funcionar" (DEC-391, sql/208; o padrão da DEC-349, sql/192).';
