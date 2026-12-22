SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/238 · Os Termos 2026-12-v18 (DEC-428): o item 8 do Anexo V (a RXSync pode tirar do programa de indicação a clínica
-- que usar o link de forma indevida; os meses já ganhos ficam) e o item 7 reescrito (o programa está em vigor desde a
-- data informada pela RXSync, sem parecer que espera outra versão). Decisão do Jean de 21/12/2026, 18h40.
-- O que é: a linha da v18 na termos_versoes, com a data do documento (21/12/2026) e o que muda. O aviso de 30 dias às
-- clínicas sai sozinho pelo workflow 25 (rx_termos_avisos_reservar, sql/168), a partir do dia seguinte ao da entrada da
-- linha e nunca antes da data de publicação (a rx_termos_atual só pega a versão com publicada_em até hoje); a faixa
-- "Termos atualizados" do painel aparece pela mesma regra (rx_painel_termos). Nenhuma função muda (DEC-290).
-- Quem usa: workflows 20, 25, 29 e 32 (pela rx_termos_vigente, a rx_termos_vigente_clinica e a rx_termos_avisos_reservar).
-- Pode rodar de novo: sim (ON CONFLICT DO NOTHING; a v18 só entra uma vez). Apaga dado: não.
-- =====================================================================================================================

INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v18', '2026-12-21', jsonb_build_array(
     jsonb_build_object('titulo', 'O uso indevido do programa de indicação (Anexo V, item 8):',
       'texto', 'a RXSync pode tirar do programa a clínica que usar o link de indicação de forma indevida. Os meses grátis já ganhos ficam, e a clínica indicada antes disso continua com o desconto da primeira mensalidade.'),
     jsonb_build_object('titulo', 'O início do programa de indicação (Anexo V, item 7):',
       'texto', 'o item passa a dizer que o programa está em vigor desde a data informada pela RXSync. As outras regras do programa continuam as mesmas.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;
