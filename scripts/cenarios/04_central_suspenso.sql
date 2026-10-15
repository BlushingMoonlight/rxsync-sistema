-- Banco LOCAL do simulador (depois do 04_central_dados.sql): 3 códigos de troca de senha perdidos nas últimas 24 horas
-- (5 erros cada). "Esqueci a senha" fica suspenso por 24 horas (DEC-062). Nunca rodar na produção.
INSERT INTO central_registro (evento, detalhe, ip, navegador, quando)
SELECT 'codigo_perdido', '{"finalidade": "senha"}', '10.0.0.9', 'Windows · Chrome', now() - make_interval(hours => h) FROM unnest(ARRAY[1, 2, 3]) h;
