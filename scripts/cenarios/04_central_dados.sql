-- Dados de teste da Central (workflow 04) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Senha: senha-de-teste-123; primeiro acesso já feito; limpa sessões, desafios e registro.
DELETE FROM central_sessoes; DELETE FROM central_desafios; DELETE FROM central_registro; DELETE FROM central_recuperacao;
UPDATE central_acesso SET senha_hash = crypt('senha-de-teste-123', gen_salt('bf', 4)), autenticador_em = now(), concluido_em = now(),
       ultimo_passo_totp = 0 WHERE id = 1;
