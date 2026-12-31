SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/181 · Os Termos 2026-12-v16 (DEC-339): a aprovação do conteúdo pelo responsável técnico deixa de ser condição
-- para o go-live (Cláusulas 5.4, 5.5 e 9; a prática já mudou na DEC-335, sql/180).
-- O que é: a linha da v16 na termos_versoes, com a data do documento (11/12/2026) e o que muda. O aviso de 30 dias às
-- clínicas sai sozinho pelo workflow 25 (rx_termos_avisos_reservar, sql/168), a partir do dia seguinte ao da entrada da
-- linha e nunca antes da data de publicação (a rx_termos_atual só pega a versão com publicada_em até hoje); a faixa
-- "Termos atualizados" do painel aparece pela mesma regra (rx_painel_termos). Nenhuma função muda.
-- Quem usa: workflows 20, 25, 29 e 32 (pela rx_termos_vigente, a rx_termos_vigente_clinica e a rx_termos_avisos_reservar).
-- Pode rodar de novo: sim (ON CONFLICT DO NOTHING; a v16 só entra uma vez).
-- =====================================================================================================================

INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v16', '2026-12-11', jsonb_build_array(
     jsonb_build_object('titulo', 'A aprovação do conteúdo pelo responsável técnico (Cláusulas 5.4, 5.5 e 9):',
       'texto', 'deixa de ser condição para a assistente começar: ela começa com a conexão do WhatsApp da clínica. A aprovação continua disponível em Sobre a clínica, e quem a registra transfere à clínica a responsabilidade pelo conteúdo, como antes. Sem o registro, o que a assistente diz a partir do que a clínica informa (no painel, no formulário ou à RXSync na implantação e no suporte) continua de responsabilidade da clínica.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;
