-- sql/106: o limite de "Números que ela não responde" (numeros_sem_ia) passa de 300 para 3000 letras (DEC-220).
-- O que é: a rx_central_limite_campo copiada do sql/029, com uma mudança: "numeros_sem_ia": 3000 (antes, 300). Com 300 letras
--   cabiam uns 25 números; a primeira clínica de verdade precisa pôr os números dos médicos e da equipe. Os outros limites
--   não mudam. O mesmo limite muda no painel (rxsync, painel/fonte/04_campos_dados.js) e nos workflows 13, 22 e 24.
-- Quem usa: rx_central_validar (a edição do cadastro pela Central, workflow 04).
-- Pode rodar de novo: só CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_central_limite_campo(p_campo text) RETURNS int LANGUAGE sql IMMUTABLE AS $$
  SELECT (('{"nome_exibicao": 80, "descricao_curta": 600, "servicos": 3000, "nao_oferecemos": 1500, "profissionais": 1200, "endereco_atendimento": 300,
    "como_chegar": 500, "saudacao": 400, "tom_de_voz": 800, "horario_funcionamento": 600, "horario_humano": 200, "mensagem_fora_horario": 600,
    "link_privacidade": 300, "politica_precos": 1500, "formas_pagamento": 600, "convenios_parcerias": 1000, "politica_agendamento": 1500,
    "gatilhos_urgencia": 800, "resposta_urgencia": 800, "telefone_urgencia": 20, "gatilhos_escalonamento": 800, "whatsapp_alerta": 20,
    "restricoes": 1500, "nunca_dizer": 800, "numeros_sem_ia": 3000, "link_avaliacao_google": 300, "link_agendamento": 400, "email": 160,
    "telefone": 20, "numero_reserva": 20, "resp_tecnico_nome": 120, "resp_tecnico_conselho": 60, "usuarios_painel": 600, "sistema_gestao": 200,
    "dono_whatsapp": 60, "razao_social": 200, "representante_nome": 120, "endereco_faturamento": 300, "_nome_fantasia": 120,
    "_logradouro": 200, "_numero": 20, "_complemento": 120, "_bairro": 120, "_cidade": 120}'::jsonb) ->> p_campo)::int;
$$;
COMMENT ON FUNCTION rx_central_limite_campo(text) IS 'Limite de letras de cada campo de texto na edição pela Central (o mesmo do painel, workflow 24). sql/029; sql/106 (DEC-220): numeros_sem_ia com 3000.';
