-- RXSync: lote de Issues #75, #79, #83 e #84 (18/10/2026).
-- O que é:
--   1) #75, plano numa regra só (DEC-102): rx_plano devolve 'essencial', 'gestao' ou 'enterprise' pelo nome gravado no
--      cadastro; plano vazio ou desconhecido = 'essencial' (o mais restrito). rx_plano_essencial, rx_plano_enterprise, a
--      rx_recursos (inclusive o limite das informações extras) e a rx_preco_oficial passam a perguntar a ela. Antes, plano
--      vazio ganhava tudo do Gestão e o limite das informações extras dependia do nome exato;
--   2) #75, ao descer para o Essencial (pelo painel, pela Central ou à mão), o gatilho rx_cadastro_plano_desce desliga os
--      botões do Gestão (func_documentos, func_fila, pesquisa_ativa, func_reconhecer, func_tipo_visita, func_empilhamento,
--      func_preconsulta, func_medicos, func_retorno, func_reativacao e assistente_dono_ativa), menos os de recurso
--      liberado em vigor para a clínica (recursos_liberados);
--   3) #79, preços num lugar só: a tabela precos guarda a mensalidade, o anual em 12x e à vista de cada plano e a taxa de
--      implantação (só no mensal). rx_preco_oficial lê dela; rx_taxa_implantacao e rx_precos (tudo junto, para os
--      workflows 20 e 24) também. Mudar um preço = um SQL novo que muda esta tabela (e a cópia do site, conferida pelo
--      verificar_site.mjs do rxsync);
--   4) #83, índices para os workflows 20 e 30 acharem a linha do cadastro pelo e-mail, pelo cliente do Asaas e pelo
--      CPF/CNPJ sem ler a tabela inteira;
--   5) #84, estado_workflows: o que os workflows 13 (resumo do dia já enviado) e 23 (estado da conexão do WhatsApp)
--      guardavam na memória do próprio workflow no n8n, que não está no repositório e pode sumir ao publicar.
-- Quem usa: todos os workflows que perguntam à rx_recursos (10, 11, 13, 14, 24, 26 e outros); 20 e 24 (rx_precos e
--   rx_plano); 30 (rx_plano); 04 (rx_preco_oficial, pela Central); 52 (rx_prosp_precos_oficiais); 13 e 23 (estado_workflows).
-- Pode rodar de novo sem problema: CREATE ... IF NOT EXISTS, INSERT ... ON CONFLICT DO NOTHING, CREATE OR REPLACE e o
--   gatilho recriado.
-- Funções copiadas (só os trechos marcados "sql/046" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_plano_essencial, rx_plano_enterprise, rx_recursos e rx_preco_oficial (sql/029), rx_prosp_precos_oficiais (sql/042).
SET client_min_messages = warning;

-- ============================================================ 1) plano (#75)

-- O plano pelo nome gravado: começa com "gest" = gestao; com "enterprise" = enterprise; qualquer outra coisa (vazio,
-- "Essencial", nome desconhecido) = essencial.
CREATE OR REPLACE FUNCTION rx_plano(p_plano text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN btrim(COALESCE(p_plano, '')) ~* '^gest' THEN 'gestao'
              WHEN btrim(COALESCE(p_plano, '')) ~* '^enterprise' THEN 'enterprise'
              ELSE 'essencial' END;
$$;
CREATE OR REPLACE FUNCTION rx_plano_essencial(p_plano text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT rx_plano(p_plano) = 'essencial';   -- sql/046: vazio ou desconhecido também é Essencial
$$;
CREATE OR REPLACE FUNCTION rx_plano_enterprise(p_plano text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT rx_plano(p_plano) = 'enterprise';
$$;

-- rx_recursos copiada do sql/029. Mudança (sql/046): o limite das informações extras segue a rx_plano (antes era o nome
-- exato: "Gestão Inteligente" ou "Enterprise Rede" ficavam com 500).
CREATE OR REPLACE FUNCTION rx_recursos(c cadastro) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  g boolean := NOT rx_plano_essencial(c.plano); lib text[]; r jsonb := '{}'; k text; v_ent boolean := rx_plano_enterprise(c.plano);
BEGIN
  SELECT COALESCE(array_agg(l.recurso ORDER BY l.recurso), '{}') INTO lib FROM recursos_liberados l
   WHERE l.cliente_id = c.cliente_id AND l.revogado_em IS NULL AND (l.ate IS NULL OR l.ate >= rx_central_hoje());
  FOREACH k IN ARRAY rx_recursos_liberaveis() LOOP
    r := r || jsonb_build_object(k, g OR k = ANY (lib));
  END LOOP;
  RETURN r || jsonb_build_object(
    'enterprise', v_ent,
    'avisos_eventos', v_ent OR btrim(COALESCE(c.interna, '')) = 'SIM',
    -- Informações extras: o limite da clínica, ou o do plano pela rx_plano (sql/046).
    'info_extra', COALESCE(CASE WHEN btrim(COALESCE(c.limite_info_extra, '')) ~ '^\d{3,5}$' THEN btrim(c.limite_info_extra)::int END,
                           CASE rx_plano(c.plano) WHEN 'gestao' THEN 2000 WHEN 'enterprise' THEN 10000 ELSE 500 END),
    'liberados', to_jsonb(lib));
END $$;

-- Desceu para o Essencial: desliga os botões do Gestão (menos os de recurso liberado em vigor). Só quando o plano MUDA
-- de outro para o Essencial; salvar o cadastro sem mexer no plano não desliga nada.
CREATE OR REPLACE FUNCTION rx_cadastro_plano_desce() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE lib text[];
BEGIN
  IF rx_plano(NEW.plano) <> 'essencial' OR rx_plano(OLD.plano) = 'essencial' THEN RETURN NEW; END IF;
  SELECT COALESCE(array_agg(l.recurso), '{}') INTO lib FROM recursos_liberados l
   WHERE l.cliente_id = NEW.cliente_id AND l.revogado_em IS NULL AND (l.ate IS NULL OR l.ate >= rx_central_hoje());
  IF NOT 'documentos' = ANY (lib) THEN NEW.func_documentos := ''; END IF;
  IF NOT 'fila' = ANY (lib) THEN NEW.func_fila := ''; END IF;
  IF NOT 'pesquisa' = ANY (lib) THEN NEW.pesquisa_ativa := ''; END IF;
  IF NOT 'reconhecer' = ANY (lib) THEN NEW.func_reconhecer := ''; END IF;
  IF NOT 'tipo_visita' = ANY (lib) THEN NEW.func_tipo_visita := ''; END IF;
  IF NOT 'empilhamento' = ANY (lib) THEN NEW.func_empilhamento := ''; END IF;
  IF NOT 'preconsulta' = ANY (lib) THEN NEW.func_preconsulta := ''; END IF;
  IF NOT 'medicos' = ANY (lib) THEN NEW.func_medicos := ''; END IF;
  IF NOT 'relacionamento' = ANY (lib) THEN NEW.func_retorno := ''; NEW.func_reativacao := ''; END IF;
  IF NOT 'assistente_dono' = ANY (lib) THEN NEW.assistente_dono_ativa := ''; END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS rx_cadastro_plano_desce ON cadastro;
CREATE TRIGGER rx_cadastro_plano_desce BEFORE UPDATE OF plano ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_cadastro_plano_desce();

-- ============================================================ 2) preços (#79)

CREATE TABLE IF NOT EXISTS precos (
  plano  text NOT NULL,   -- essencial, gestao ou implantacao (a taxa de implantação, cobrada uma vez só no plano mensal)
  forma  text NOT NULL,   -- mensal, parcelado (anual em 12x, valor de cada mês) ou avista (anual à vista); a implantação usa mensal
  valor  text NOT NULL,   -- valor em reais, como aparece e é gravado no cadastro ("299", "269,10", "2.990,00")
  PRIMARY KEY (plano, forma)
);
INSERT INTO precos (plano, forma, valor) VALUES
  ('essencial', 'mensal', '299'), ('essencial', 'parcelado', '269,10'), ('essencial', 'avista', '2.990,00'),
  ('gestao', 'mensal', '599'), ('gestao', 'parcelado', '539,10'), ('gestao', 'avista', '5.990,00'),
  ('implantacao', 'mensal', '999')
ON CONFLICT (plano, forma) DO NOTHING;

-- rx_preco_oficial copiada do sql/029. Mudança (sql/046): o valor vem da tabela precos e o plano, da rx_plano. Enterprise
-- continua sem preço (sob consulta).
CREATE OR REPLACE FUNCTION rx_preco_oficial(p_plano text, p_ciclo text, p_forma text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT p.valor FROM precos p
   WHERE p.plano = rx_plano(p_plano) AND p.plano IN ('essencial', 'gestao')
     AND p.forma = CASE WHEN lower(btrim(COALESCE(p_ciclo, ''))) <> 'anual' THEN 'mensal'
                        WHEN lower(btrim(COALESCE(p_forma, ''))) = 'avista' THEN 'avista' ELSE 'parcelado' END;
$$;
CREATE OR REPLACE FUNCTION rx_taxa_implantacao() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT valor FROM precos WHERE plano = 'implantacao' AND forma = 'mensal';
$$;
-- Tudo junto, para os workflows 20 e 24: {essencial: {mensal, parcelado, avista}, gestao: {...}, implantacao}.
CREATE OR REPLACE FUNCTION rx_precos() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'essencial', (SELECT jsonb_object_agg(forma, valor) FROM precos WHERE plano = 'essencial'),
    'gestao', (SELECT jsonb_object_agg(forma, valor) FROM precos WHERE plano = 'gestao'),
    'implantacao', rx_taxa_implantacao());
$$;

-- rx_prosp_precos_oficiais copiada do sql/042. Mudança (sql/046): a taxa de implantação vem da tabela precos.
CREATE OR REPLACE FUNCTION rx_prosp_precos_oficiais() RETURNS numeric[] LANGUAGE sql STABLE AS $$
  SELECT array_agg(rx_prosp_valor_reais(rx_preco_oficial(p, c, f)))
           || ARRAY[rx_prosp_valor_reais(rx_taxa_implantacao())]   -- sql/046: a taxa de implantação da tabela precos
    FROM (VALUES ('essencial', 'mensal', ''), ('essencial', 'anual', 'parcelado'), ('essencial', 'anual', 'avista'),
                 ('gestao', 'mensal', ''), ('gestao', 'anual', 'parcelado'), ('gestao', 'anual', 'avista')) x(p, c, f);
$$;

-- ============================================================ 3) índices do cadastro (#83)

CREATE INDEX IF NOT EXISTS cadastro_email_idx ON cadastro (lower(btrim(email)));
CREATE INDEX IF NOT EXISTS cadastro_asaas_cliente_idx ON cadastro (btrim(asaas_cliente_id));
CREATE INDEX IF NOT EXISTS cadastro_cnpj_dig_idx ON cadastro (regexp_replace(COALESCE(cnpj, ''), '\D', '', 'g'));
CREATE INDEX IF NOT EXISTS cadastro_cpf_dig_idx ON cadastro (regexp_replace(COALESCE(representante_cpf, ''), '\D', '', 'g'));

-- ============================================================ 4) estado dos workflows (#84)

CREATE TABLE IF NOT EXISTS estado_workflows (
  workflow       text        NOT NULL,                 -- quem guarda: '13_resumo' (resumo do dia) ou '23_conexao' (vigia do WhatsApp)
  chave          text        NOT NULL,                 -- no 13, "cliente_id|AAAA-MM-DD" (dia do fuso da clínica); no 23, o cliente_id
  valor          jsonb       NOT NULL DEFAULT '{}',    -- no 23, {falhas, avisado, desde}; no 13, vazio
  atualizado_em  timestamptz NOT NULL DEFAULT now(),   -- última gravação (o 13 apaga as de mais de 3 dias)
  PRIMARY KEY (workflow, chave)
);
