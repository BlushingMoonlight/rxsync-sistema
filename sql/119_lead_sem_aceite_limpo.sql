-- sql/119: o "Lead sem aceite" deixa de ter data e IP de aceite (DEC-254, passo 0.2 do plano da Maria).
-- O que é: até o PR desta decisão, o nó "Preparar" do workflow 20 gravava data_aceite e ip_aceite em toda chamada,
--   inclusive no lead da etapa 1, que ainda não aceitou os Termos. Por isso a Central mostrava "Lead sem aceite" na
--   etiqueta (que lê o status, certo) e "Aceite dos Termos ✓" no "Caminho da clínica" (que lê data_aceite, errado).
--   O workflow 20 passou a gravar os dois só no aceite. Este arquivo apaga a data e o IP que ficaram nas linhas que
--   continuam "Lead sem aceite" (os dois campos voltam ao vazio de sempre, ''). APAGA DADO EM PRODUÇÃO: precisa do ok
--   do Jean antes do Merge (DEC-222).
--   A aceites_registro (a cópia fixa do aceite, sql/029) não muda: ela nunca é editada nem apagada, e só ganha linha de
--   quem já passou do aceite. O aviso abaixo conta as que existirem para um lead, para o Jean saber.
-- Quem usa: a Central (o "Caminho da clínica", o "Registro do aceite" da ficha e a contagem do funil), pela data_aceite.
-- Pode rodar de novo: sim (o UPDATE só pega linha de lead com data ou IP preenchidos).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $$
DECLARE n int; r int;
BEGIN
  UPDATE cadastro SET data_aceite = '', ip_aceite = ''
   WHERE btrim(status) = 'Lead sem aceite' AND (btrim(data_aceite) <> '' OR btrim(ip_aceite) <> '');
  GET DIAGNOSTICS n = ROW_COUNT;
  SELECT count(*) INTO r FROM aceites_registro a JOIN cadastro c USING (cliente_id) WHERE btrim(c.status) = 'Lead sem aceite';
  RAISE NOTICE 'sql/119: % lead(s) sem aceite limpos; % cópia(s) fixa(s) de aceite de lead (não mudam)', n, r;
END $$;
