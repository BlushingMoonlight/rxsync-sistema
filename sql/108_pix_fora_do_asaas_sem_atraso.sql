-- sql/108: a clínica que paga por Pix combinado fora do Asaas não recebe atraso nem suspensão (DEC-223).
-- O que é:
--   1) uma coluna nova no cadastro, para qualquer clínica: pagamento_fora_asaas (SIM = paga por Pix combinado com a
--      RXSync, fora do Asaas). Com ela:
--      - o workflow 31 nunca manda o e-mail de atraso, o aviso de suspensão nem a suspensão, e nunca suspende sozinho: a
--        mensalidade vencida só gera o alerta para o Jean na Central; um aviso de atraso que já existia é limpo;
--      - o painel (workflow 24, Conta › Assinatura e WhatsApp › Plano e pagamento) mostra "Pagamento por Pix combinado
--        com a RXSync", sem as cobranças do Asaas, sem "Pagar agora" e sem "Pagamento em atraso".
--      Por que uma coluna nova e não a asaas_sem_avisos (sql/084, DEC-188): a asaas_sem_avisos só diz que o Asaas não avisa
--      a clínica (notificationDisabled) e pode valer também para quem paga pelo Asaas; usá-la para nunca suspender
--      tiraria a suspensão de quem deve de verdade. As duas ficam: a da DEC-188 continua desligando os avisos do Asaas;
--   2) a clínica da Dra. Regina Biasoli (CLI-904, Essencial mensal, Pix desde 14/10/2026): a marca nova e, se o 31 já
--      tinha mandado o aviso de atraso (29/11/2026, mensalidade de 18/11 do sandbox), a marca do aviso sai, para não haver
--      suspensão em 04/12. O vencimento dela é todo dia 15 (o Jean mudou na Central em 01/12/2026; a DEC-188 dizia 18).
-- Quem usa: workflows 31 (Decidir) e 24 (Assinatura).
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS; a parte da clínica só muda o que ainda não está feito. Se a CLI-904 não
--   existir (o banco de teste) nada muda; se existir sem ser contratada, nada muda e a Central ganha um aviso em Financeiro.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a coluna nova
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pagamento_fora_asaas text NOT NULL DEFAULT '';   -- SIM = paga por Pix combinado fora do Asaas
COMMENT ON COLUMN cadastro.pagamento_fora_asaas IS 'SIM = a clínica paga por Pix combinado com a RXSync, fora do Asaas: o workflow 31 nunca manda atraso, aviso de suspensão nem suspensão (só o alerta ao Jean) e o painel mostra "Pagamento por Pix combinado com a RXSync", sem cobranças nem "Pagar agora" (DEC-223, sql/108).';

-- ============================================================ 2) a clínica da Dra. Regina Biasoli (CLI-904)
DO $$
DECLARE c cadastro;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = 'CLI-904';
  IF NOT FOUND THEN RETURN; END IF;   -- banco de teste: a clínica não existe
  IF lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' OR COALESCE(btrim(c.status), '') IN ('Dados apagados', 'Cancelado') THEN
    PERFORM rx_central_aviso_gravar('financeiro', 'pix_regina_sql108', c.cliente_id,
      'O sql/108 não marcou a CLI-904 como "paga por Pix fora do Asaas": ela não está como contratada (modalidade '
      || COALESCE(NULLIF(btrim(c.modalidade), ''), 'vazia') || ', situação ' || COALESCE(NULLIF(btrim(c.status), ''), 'vazia') || '). Peça a correção num PR.');
    RETURN;
  END IF;
  UPDATE cadastro SET pagamento_fora_asaas = 'SIM', inadimplencia_aviso = ''
   WHERE cliente_id = 'CLI-904' AND (pagamento_fora_asaas <> 'SIM' OR COALESCE(inadimplencia_aviso, '') <> '');
END $$;
