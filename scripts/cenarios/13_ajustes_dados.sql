-- Dados dos cenários dos ajustes pelo assistente de gestão (DEC-209, sql/094), em cima do 29_painel_dados.sql:
--   CLI-PNL-A: plano Gestão, assistente ligado e com "pode fazer alterações"; alguns ajustes preenchidos; uma pergunta
--     frequente; sem médicos.
--   CLI-PNL-N: plano Essencial com o assistente de gestão liberado pela Central (recursos_liberados): o assistente
--     funciona, mas o que é do Gestão (a pesquisa de satisfação) continua travado pelo plano.
UPDATE cadastro SET plano = 'Gestao', assistente_dono_ativa = 'SIM', dono_pode_editar = 'SIM', servicos = 'Consulta dermatológica', followup_horas = '',
       lembrete_horarios = '', duracao_padrao_min = '30', func_lembretes = 'SIM', numeros_sem_ia = '', whatsapp_alerta = '48911112222', numero_whatsapp = '5548900001111'
 WHERE cliente_id = 'CLI-PNL-A';
UPDATE cadastro SET assistente_dono_ativa = 'SIM', dono_pode_editar = 'SIM', pesquisa_ativa = '' WHERE cliente_id = 'CLI-PNL-N';
INSERT INTO recursos_liberados (cliente_id, recurso, motivo) VALUES ('CLI-PNL-N', 'assistente_dono', 'cenário de teste');
INSERT INTO faq (categoria, inbox_id, ativo, pergunta, resposta) VALUES ('onb-CLI-PNL-A-1', '', 'NAO', 'Atende convênio?', 'Sim, Unimed.');
UPDATE central_config SET valor = 'NAO' WHERE chave = 'painel_link_antigo';
