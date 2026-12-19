-- sql/219: o plano do meio se chama "Gestão" em todo lugar (DEC-403, decisão do Jean de 15/12/2026; segue a DEC-402).
-- O que é: o valor gravado no cadastro continua "Gestao"; muda só o nome que a pessoa lê. Quatro partes:
--   1) os Termos 2026-12-v17 (a linha na termos_versoes): a troca é só do nome, sem mudar direito nem dever. Sem e-mail
--      (decisão do Jean de 15/12/2026, 19h00): o Jean avisa pelo WhatsApp, como na DEC-322, e o aviso de cada clínica com
--      conta fica registrado à mão (rx_termos_aviso_manual, sql/142), para o workflow 25 não mandar o e-mail de 30 dias;
--      a faixa "Termos atualizados" do painel segue a regra de sempre;
--   2) a Política de Privacidade 2026-12-v40 (a rx_politica_vigente): a mesma troca do nome; a v39 continua aceita, para
--      quem abriu a página de criar a conta antes da troca;
--   3) as funções que ainda diziam "Gestão Inteligente": o aviso à equipe da troca de plano (rx_central_cliente), a
--      resposta do pagar do cadastro progressivo (rx_conta_pagar_ind) e a recusa do assistente de gestão pelo WhatsApp
--      no plano sem ele (rx_assistente_ajuste_propor, _confirmar e _desfazer);
--   4) a situação da clínica em teste (pendência do #520): com o status "Excluir agora" ou "Aguardando dados", a Central
--      mostra o status, e não "Em teste até dd/mm/aaaa" (a rx_central_situacao).
-- Como (3): o mesmo do sql/216 e do sql/218: cada função é lida do banco (pg_get_functiondef), o trecho de hoje é trocado
--   pelo novo e ela é recriada; se o trecho não estiver lá, nada muda e o arquivo para com o erro.
-- Quem usa: o workflow 04 (as ações da Central), o 24 (o pagar do painel), o 13 (o assistente de gestão), o 20 (o criar
--   a conta, pela rx_politica_vigente e a rx_termos_vigente) e o 25 (o aviso dos Termos).
-- O número: o sql/206 está reservado para o #429; o 207 ao 218 já entraram.
-- Pode rodar de novo: sim (ON CONFLICT DO NOTHING, CREATE OR REPLACE e a troca pulada quando já foi feita). Apaga dado: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- 1) Os Termos 2026-12-v17.
INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v17', '2026-12-15', jsonb_build_array(
     jsonb_build_object('titulo', 'O nome do plano:',
       'texto', 'o plano intermediário passa a se chamar "Gestão" (antes, "Gestão Inteligente"), ao lado do Essencial e do Enterprise. A troca é só do nome: os recursos, os preços, os direitos e os deveres continuam os mesmos.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;
-- Sem o e-mail de 30 dias da v17: o aviso de cada clínica com conta fica registrado à mão (o Jean avisa pelo WhatsApp).
SELECT rx_termos_aviso_manual('2026-12-v17', DATE '2026-12-15',
  ARRAY(SELECT c.cliente_id FROM cadastro c WHERE rx_termos_com_conta(c)));

-- 2) A Política 2026-12-v40.
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v40', 'aceitas', '["2026-12-v39", "2026-12-v40"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas; v35 no sql/172, DEC-325, o domínio de onde a pessoa veio; v36 no sql/173, DEC-326, o assistente de gestão no painel em todos os planos; v37 no sql/183, DEC-341, o andamento do contato da Maria com o lead, 90 dias; v38 no sql/187, DEC-288, o Chatwoot fora do site; v39 no sql/210, DEC-394, o Google Ads fora do site; v40 no sql/219, DEC-403, o nome do plano "Gestão"): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';

-- 3) O nome nas funções.
DO $$
DECLARE
  -- a função, o trecho de hoje e o trecho novo (troca todas as vezes que o trecho aparece; nenhuma vez é erro)
  t text[]; v_def text;
  trocas text[][] := ARRAY[
    ARRAY['rx_central_cliente(text,jsonb,bigint,text,text)', 'CASE v_plano WHEN ''Gestao'' THEN ''Gestão Inteligente'' ELSE v_plano END',
          'rx_plano_nome(v_plano)'],
    ARRAY['rx_conta_pagar_ind(text,jsonb)', 'CASE v_plano WHEN ''gestao'' THEN ''Gestão Inteligente'' ELSE ''Essencial'' END',
          'CASE v_plano WHEN ''gestao'' THEN ''Gestão'' ELSE ''Essencial'' END'],
    ARRAY['rx_assistente_ajuste_propor(text,text,text,text,jsonb,text,text,text)', 'faz parte do plano Gestão Inteligente.', 'faz parte do plano Gestão.'],
    ARRAY['rx_assistente_ajuste_confirmar(text,text,text)', 'faz parte do plano Gestão Inteligente.', 'faz parte do plano Gestão.'],
    ARRAY['rx_assistente_ajuste_desfazer(text,text,text)', 'faz parte do plano Gestão Inteligente.', 'faz parte do plano Gestão.']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position(t[2] IN v_def) = 0 THEN
      IF position(t[3] IN v_def) > 0 THEN CONTINUE; END IF;   -- já tem o trecho novo (rodou antes)
      RAISE EXCEPTION 'sql/219: % não tem o trecho %; nada foi mudado', t[1], t[2];
    END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $$;

-- 4) A situação da clínica em teste: "Excluir agora" e "Aguardando dados" ficam na frente do "Em teste até".
CREATE OR REPLACE FUNCTION rx_central_situacao(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_teste_em_curso(c) AND btrim(COALESCE(c.status, '')) NOT IN ('Excluir agora', 'Aguardando dados')
              THEN 'Em teste' || COALESCE(' até ' || to_char(rx_central_dia(c.trial_fim), 'DD/MM/YYYY'), '')
              ELSE NULLIF(btrim(COALESCE(c.status, '')), '') END;
$$;
COMMENT ON FUNCTION rx_central_situacao(cadastro) IS 'A situação que a Central mostra (sql/218, DEC-402): no teste grátis em curso (rx_teste_em_curso), "Em teste até dd/mm/aaaa" (só "Em teste" antes do fim existir), também quando o status gravado é "Ativo"; com o status "Excluir agora" ou "Aguardando dados" (sql/219, DEC-403), o status; fora isso, o status gravado.';
