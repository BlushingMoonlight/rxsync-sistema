-- RXSync: clínica de teste interna (Projeto 1 — PASSO 0).
-- O que é: uma coluna "interna" no cadastro e uma clínica de teste marcada com ela.
--   A clínica interna serve para a equipe testar o atendimento e os upgrades do Gestão
--   Inteligente sem risco. Os ciclos de cobrança, teste grátis e resumo (workflows 11, 13,
--   21, 25, 30, 31) ignoram quem tem interna = 'SIM': ela nunca é cobrada, não expira, não
--   recebe aviso automático de cobrança ou de teste, nem entra em resumo/relatório.
--   O go-live e a vigia de conexão (workflow 23) continuam valendo, para dar para conectar
--   um WhatsApp de teste e a clínica entrar no ar.
-- Quem usa: os workflows acima (pelo filtro) e a equipe (pela autoedição da clínica de teste).
-- Pode rodar de novo sem problema: a coluna só é criada se faltar; a clínica só é inserida
--   se ainda não existir (ON CONFLICT DO NOTHING), então rodar de novo não apaga nem troca nada.
SET client_min_messages = warning;

-- Marca de clínica interna. Texto, como as outras colunas do cadastro ('' = não é interna).
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS interna text NOT NULL DEFAULT '';

-- A clínica de teste. Os tokens são sorteados aqui (28 caracteres, o tamanho que os
-- workflows exigem), para não ficarem no repositório; depois de aplicar, leia-os no banco
-- para montar os links (ver o PR). Uso md5(random()...) em vez de gen_random_bytes para não
-- depender da extensão pgcrypto; corto em 28 caracteres (md5 devolve 32).
-- instancia_evolution segue o mesmo padrão do cadastro: cliente_id em minúsculas, só letras,
-- números e hífen. Entra como "Em implantação": ao conectar o WhatsApp, o ciclo de go-live
-- do workflow 23 coloca a clínica no ar sozinho.
INSERT INTO cadastro (
  cliente_id, interna, nome_exibicao, razao_social, representante_nome, email,
  plano, status, modalidade, ativo, fuso_horario, instancia_evolution,
  token_conexao, token_autoedicao
)
VALUES (
  'RX-TESTE-INTERNA', 'SIM', 'Clínica de Teste RXSync',
  'RXSync — clínica de teste interna', 'Equipe RXSync', 'teste@exemplo.invalid',
  'Gestao', 'Em implantação', 'contratado', '', 'America/Sao_Paulo', 'rx-teste-interna',
  substr(md5(random()::text || clock_timestamp()::text), 1, 28),
  substr(md5(random()::text || clock_timestamp()::text), 1, 28)
)
ON CONFLICT (cliente_id) DO NOTHING;
