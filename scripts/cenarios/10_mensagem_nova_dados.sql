-- Dados de teste dos cenários "só mensagem nova" do workflow 10 (DEC-272, sql/128): 10_nova_*.json, 10_arquivo_*.json e
-- 10_mensagem_nova_teste.sql. SÓ PARA O BANCO LOCAL do scripts/simular_workflow.mjs, nunca para produção.
-- Uso: psql -f scripts/cenarios/10_mensagem_nova_dados.sql
-- Pode rodar de novo: apaga e recria a clínica de teste 'msg-nova' (caixa 7701 no Chatwoot, instância 'clinica-msg-nova').
SELECT rx_clinica_apagar('msg-nova');
DELETE FROM cadastro WHERE cliente_id = 'msg-nova';
DELETE FROM atendimento_chamados WHERE cliente_id = 'msg-nova';
DELETE FROM estado_workflows WHERE workflow IN ('10_mensagem', '10_arquivo');
INSERT INTO cadastro (cliente_id, plano, ativo, token_autoedicao, nome_exibicao, fuso_horario, inbox_id, instancia_evolution) VALUES
  ('msg-nova', 'Essencial', 'SIM', 'MSGNOVAMSGNOVAMSGNOVAMSGNOV1', 'Clínica Mensagem Nova', 'America/Sao_Paulo', '7701', 'clinica-msg-nova');
