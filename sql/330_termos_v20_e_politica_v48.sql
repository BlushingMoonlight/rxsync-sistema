SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/330 · Os Termos 2026-12-v20 e a Política 2026-12-v48 (DEC-561): os textos dizem o que o sistema faz.
-- O que é: 1) a linha da v20 na termos_versoes, com a data do documento (31/12/2026) e o que muda; a faixa "Termos atualizados" do painel
--   passa a pedir o aceite dela. O aviso da v19 (sql/316) deixa de contar: a data vale por versão, e os 30 dias recomeçam no aviso da v20,
--   que o Jean manda à mão e se registra com a rx_termos_aviso_manual (DEC-501); 2) a rx_politica_vigente na v48, com as anteriores do mês
--   aceitas de quem abriu a página antes da troca. Nenhuma outra função muda.
-- Manda e-mail: não (a termos_aviso_automatico segue em NAO). Apaga dado: não. Pode rodar de novo: sim (ON CONFLICT DO NOTHING).
-- Quem usa: 20, 29 e 32 (os Termos); 20 e 40 (a Política). Entra antes da página do rxsync-website, no mesmo dia.
-- =====================================================================================================================

INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v20', '2026-12-31', jsonb_build_array(
     jsonb_build_object('titulo', 'A suspensão da assistente (Cláusula 2 e Anexo I, item 1):',
       'texto', 'sai a menção à suspensão pelo painel, que não tem mais esse botão. A clínica continua podendo pedi-la à RXSync a qualquer momento (Cláusula 8.4).'),
     jsonb_build_object('titulo', 'O aceite do acordo de dados (Cláusula 13.1 e Anexo II):',
       'texto', 'o texto passa a dizer, como a Cláusula 1.1 já dizia, que o Anexo II é aceito junto com os Termos.'),
     jsonb_build_object('titulo', 'A importação da agenda (Cláusula 5.6):',
       'texto', 'a ajuda para importar a agenda por planilha ou arquivo .ics deixa de ficar fora do escopo.'),
     jsonb_build_object('titulo', 'As cópias de segurança (Cláusula 6.5):',
       'texto', 'entra a cópia própria do banco de dados, a cada 2 dias, guardada por 8 dias, além da cópia semanal do provedor.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v48', 'aceitas', '["2026-12-v44", "2026-12-v45", "2026-12-v46", "2026-12-v47", "2026-12-v48"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; as versões, cada uma no SQL dela: a v44 no sql/284, a v45 no sql/305, a v46 no sql/310, a v47 no sql/315, a v48 no sql/330, DEC-561): a versão e as que as páginas ainda podem mandar (as anteriores, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';
