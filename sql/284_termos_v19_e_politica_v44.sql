SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/284 · Os Termos 2026-12-v19 e a Política 2026-12-v44 (DEC-494): as cópias de segurança como elas são (Cláusulas 6.5 e
-- 19.3) e a aprovação do responsável técnico, opcional, com o jeito de registrar antes e depois do go-live (Cláusula 9).
-- O que é: 1) a linha da v19 na termos_versoes, com a data do documento (24/12/2026) e o que muda. O aviso de 30 dias às
-- clínicas sai sozinho pelo workflow 25, a partir do dia seguinte ao da entrada da linha (DEC-290); a faixa "Termos
-- atualizados" do painel aparece pela mesma regra; 2) a rx_politica_vigente na v44, com a v43 aceita de quem abriu a página
-- antes da troca. Nenhuma outra função muda.
-- Quem usa: 20, 25, 29 e 32 (os Termos); 20 e 40 (a Política). Entra antes da página no rxsync, no mesmo dia.
-- Pode rodar de novo: sim (ON CONFLICT DO NOTHING; a v19 só entra uma vez). Apaga dado: não.
-- =====================================================================================================================

INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v19', '2026-12-24', jsonb_build_array(
     jsonb_build_object('titulo', 'As cópias de segurança (Cláusulas 6.5 e 19.3):',
       'texto', 'os Termos passam a dizer que o servidor da RXSync é copiado pelo serviço do provedor de hospedagem, em regra uma vez por semana. Não há cópia diária: numa restauração, o que foi registrado depois da última cópia pode se perder. As cópias não servem para recuperar os dados de uma clínica em separado, e não há prazo de restauração assumido. O que for eliminado no fim do contrato sai também das cópias em até 30 dias.'),
     jsonb_build_object('titulo', 'A aprovação do conteúdo pelo responsável técnico (Cláusulas 9.1, 9.2 e 9.4):',
       'texto', 'continua opcional. Antes de a assistente entrar no ar, ela é registrada no painel; depois, a clínica que quiser pode mandá-la por escrito à RXSync.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v44', 'aceitas', '["2026-12-v43", "2026-12-v44"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; as versões, cada uma no SQL dela: a v42 no sql/265, a v43 no sql/276, a v44 no sql/284, DEC-494): a versão e as que as páginas ainda podem mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';
