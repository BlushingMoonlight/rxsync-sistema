-- sql/090: pente fino da camada 2 (o banco), D-01, decisão do Jean (opção A, DEC-193). O assistente da Central (DEC-145)
-- não propõe mais as 5 ações da DEC-190 (excluir clínica, excluir em lote, marcar como teste, trocar o e-mail de entrada
-- e trocar a modalidade da clínica de teste): o Jean faz pela tela (Clientes › a clínica).
-- O que é: a rx_central_ia_acoes de novo (copiada do sql/061, a versão em vigor), com uma mudança só: as 5 ações entram
-- na lista do que fica fora, como as chaves da API e o "exportar". Antes, elas entravam na lista do assistente porque a
-- lista sai da tabela de níveis (rx_central_niveis), onde o sql/086 as pôs; mas o Confirmar da proposta passa pela
-- rx_central, que não as conhece (elas rodam pela rx_central_clinicas): a proposta era aceita e o Confirmar devolvia
-- "Ação inválida". Nada mudava de errado; só a proposta não servia.
-- Quem usa: rx_central_ia_ferramentas (a lista que a OpenAI recebe) e rx_central_ia_propor (que recusa ação fora dela),
-- workflows 04 e 06. Teste: scripts/cenarios/04_central_ia_acoes_teste.sql.
-- Pode rodar de novo: só CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- rx_central_ia_acoes copiada do sql/061. Mudança (sql/090, DEC-193): as 5 ações da DEC-190 ficam fora do assistente.
CREATE OR REPLACE FUNCTION rx_central_ia_acoes() RETURNS text[] LANGUAGE sql STABLE AS $$
  SELECT ARRAY(SELECT k FROM jsonb_object_keys(rx_central_niveis()->'acoes') k
                WHERE k <> ALL (ARRAY['cliente_editar_empresa', 'chave_api_criar', 'chave_api_revogar', 'chave_api_limites',
                  'aviso_destino_definir', 'aviso_destino_desligar', 'cobranca_teste_definir', 'link_painel_reenviar', 'link_painel_novo',
                  'link_conectar_reenviar', 'prosp_exportar', 'prosp_simular', 'prosp_sugerir', 'dem_ver',
                  -- sql/090 (DEC-193): as ações da DEC-190 rodam pela rx_central_clinicas, só pela tela
                  'cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste', 'cliente_editar_login', 'cliente_editar_modalidade'])
                  AND k NOT LIKE 'prosp\_numero\_%'
                ORDER BY k) || ARRAY['ligar_chave'];
$$;

COMMENT ON FUNCTION rx_central_ia_acoes() IS 'As ações que o assistente da Central pode propor: as da tabela de níveis, menos as que ficam só na tela (chaves da API, links, exportar, números da prospecção e, desde o sql/090, DEC-193, as da DEC-190: excluir, marcar como teste, e-mail de entrada e modalidade) (sql/061, sql/090).';
