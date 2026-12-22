SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/236 · O programa de indicação liga (DEC-427, a parte 4 da DEC-297): a chave indicacao_ligada passa a SIM.
-- O que é: com a chave ligada, o código de toda clínica que pode indicar vale (rx_indicacao_vale_para), o painel mostra
--   Conta › Indicar uma clínica ao dono (rx_indicacao_painel), o 20 guarda o código do link, o 24 confere o CPF ou CNPJ no
--   pagar, o 30 dá os 15% e o 31 roda o mês grátis (rx_indicacao_age), pelas regras do Anexo V dos Termos. Nenhuma
--   função muda; a descrição da chave na central_config passa a dizer quando ela ligou.
-- Só entra depois de: o Asaas em produção (sql/205, DEC-388) e a decisão do Jean de 19/12/2026 de ligar agora (a data
--   do item 7 do Anexo V, DEC-427). Com o Asaas ainda no sandbox, os descontos e os meses cairiam em cobranças de teste.
-- Quem usa: os workflows 20, 24, 30 e 31, sem mudar nó (pelas funções do sql/147, sql/148 e sql/149).
-- Pode rodar de novo: sim (o mesmo UPDATE).
-- =====================================================================================================================

UPDATE central_config
   SET valor = 'SIM',
       descricao = 'Programa de indicação (DEC-297): o link no painel, o código no contratar, os 15% e o mês grátis. Ligado pelo sql/236 (DEC-427); desligar é outro PR, só por SQL'
 WHERE chave = 'indicacao_ligada';
