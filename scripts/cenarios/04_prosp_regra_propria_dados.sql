-- Dados do cenário 04_prosp_regras_proprias_desligadas (sql/096, DEC-211): uma regra própria ligada, como as que o Jean
-- podia criar na tela de Regras antes da DEC-211.
INSERT INTO prosp_regras (nivel, metrica, operador, valor, depois_de, janela_dias, acao, fixa, ligada)
VALUES ('anuncio', 'recusa', '>', 30, 30, 7, 'pausar', false, true);
