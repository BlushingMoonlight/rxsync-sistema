-- RXSync: "Precisam de você" (P4, o que faltou do S3 na #203): o chamado sai sozinho quando a equipe responde o paciente,
-- e o painel mostra a hora em que a assistente volta a responder a conversa.
-- O que é:
--   1) atendimento_chamados.resolvido_pela_resposta: true quando o chamado saiu porque a equipe respondeu o paciente (e não
--      pelo "Resolvido" do painel);
--   2) rx_chamado_respondido (workflow 10): a equipe mandou uma mensagem ao paciente na conversa (pelo Chatwoot ou pelo
--      WhatsApp da clínica). Fecha o chamado aberto dessa conversa. Nunca dá erro;
--   3) rx_pausa_minutos: o mesmo cálculo do "pausa_humano_horas" que o workflow 10 faz nos nós "Verificar silêncio humano"
--      e "Montar aviso da equipe" (vazio = 2 horas; "5m" = minutos; "4" = horas; "nao" = não pausa);
--   4) rx_chamados_painel (cópia do sql/067) devolve também volta_em: a hora em que a assistente volta a responder a
--      conversa (o último acionamento + a pausa). Vazio quando ela não parou: pausa desligada num pedido de atendimento
--      (na urgência ela para 2 horas, como no 10) ou aviso que não chegou.
-- Quem usa: workflows 10 (fecha) e 24 (lê, na ação agenda_chamados).
-- Pode rodar de novo sem problema: ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE FUNCTION.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_chamados_painel (sql/067); só os trechos
--   marcados "sql/074" mudam.
-- Revert: rodar de novo a rx_chamados_painel do sql/067 (a coluna e as funções novas podem ficar; o 10 antigo não as usa).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) a coluna

ALTER TABLE atendimento_chamados ADD COLUMN IF NOT EXISTS resolvido_pela_resposta boolean NOT NULL DEFAULT false; -- saiu porque a equipe respondeu
COMMENT ON COLUMN atendimento_chamados.resolvido_pela_resposta IS 'true = o chamado saiu sozinho porque a equipe respondeu o paciente na conversa (sql/074, workflow 10); false = pelo "Resolvido" do painel ou ainda aberto.';

-- ============================================================ 2) a equipe respondeu

-- Workflow 10: chegou do Chatwoot uma mensagem da equipe para o paciente (não é nota interna nem a assistente). Fecha o
-- chamado aberto da conversa. Nunca dá erro (o atendimento não depende disso). Devolve quantos fechou.
CREATE OR REPLACE FUNCTION rx_chamado_respondido(p_conta bigint, p_conversa bigint) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  IF p_conversa IS NULL THEN RETURN 0; END IF;
  UPDATE atendimento_chamados SET resolvido_em = now(), resolvido_pela_resposta = true
   WHERE conversa_id = p_conversa AND conta_id = COALESCE(p_conta, 1) AND resolvido_em IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_chamado_respondido: %', SQLERRM;
  RETURN 0;
END $$;

-- ============================================================ 3) a pausa em minutos

-- O mesmo cálculo do workflow 10. NULL = não pausa ("nao", "0", "desativado"...).
CREATE OR REPLACE FUNCTION rx_pausa_minutos(p text) RETURNS int LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN s ~ '^(nao|não|n|0+|0+\s*m(in)?|desativad[oa]|off|sem pausa)$' THEN NULL
    WHEN s ~ '^\d{1,9}\s*m(in)?$' THEN least(4320, greatest(1, substring(s FROM '^(\d+)')::int))
    WHEN s ~ '^\d{1,9}(\.\d+)?$' AND s::numeric > 0 THEN round(least(72, greatest(1 / 60.0, s::numeric)) * 60)::int
    ELSE 120 END
    FROM (SELECT replace(lower(btrim(COALESCE(p, ''))), ',', '.') AS s) x;
$$;

-- ============================================================ 4) a hora em que a assistente volta, no painel

-- Workflow 24 (agenda_chamados): os chamados abertos das últimas 48 horas, do mais urgente e mais antigo para o mais novo.
-- (cópia do sql/067; sql/074: volta_em)
CREATE OR REPLACE FUNCTION rx_chamados_painel(p_cliente text) RETURNS json LANGUAGE sql STABLE AS $$
  SELECT COALESCE(json_agg(json_build_object('id', h.id, 'urgente', h.urgente, 'nome_paciente', h.nome_paciente, 'telefone', h.telefone,
           'motivo', h.motivo, 'aviso_enviado', h.aviso_enviado, 'criado_em', h.criado_em, 'atualizado_em', h.atualizado_em,
           -- sql/074: a hora em que a assistente volta a responder (vazio = ela não parou)
           'volta_em', CASE WHEN NOT h.aviso_enviado THEN NULL
                            WHEN h.pausa IS NOT NULL THEN h.atualizado_em + make_interval(mins => h.pausa)
                            WHEN h.urgente THEN h.atualizado_em + interval '2 hours' END)
           ORDER BY h.urgente DESC, h.criado_em), '[]'::json)
    FROM (SELECT a.*, rx_pausa_minutos((SELECT c.pausa_humano_horas FROM cadastro c WHERE c.cliente_id = a.cliente_id LIMIT 1)) AS pausa
            FROM atendimento_chamados a WHERE a.cliente_id = btrim(COALESCE(p_cliente, '')) AND a.resolvido_em IS NULL
            AND a.criado_em > now() - interval '48 hours' ORDER BY a.urgente DESC, a.criado_em LIMIT 20) h;
$$;
