-- 031_prospeccao_base.sql
-- O que é: a BASE da prospecção ativa (DEC-069 a DEC-079; plano v2 aprovado pelo Jean e pelo revisor em 15/10/2026).
--   1. Estrutura Campanha › Conjunto › Anúncio, com versões imutáveis de cada configuração (prosp_versoes) e dos
--      textos do prompt da IA (prosp_prompts).
--   2. Números de WhatsApp de prospecção na MESMA Evolution das clínicas: só instâncias "prospec-…" (conferido aqui, por
--      CHECK, e de novo no workflow 54), pedidos da Central numa fila (prosp_numeros_pedidos) que só o 54 executa, token
--      e segredo do webhook numa tabela à parte (prosp_numeros_segredos), situação vigiada pelo 54.
--   3. Tabelas que o motor (PR 2: workflows 50 a 53) vai usar: buscas, leads, mensagens, classificações, "não contatar"
--      permanente, regras automáticas, anotações, custos, relatórios salvos, foto do dia e a fila de avisos.
--   4. As travas (rx_prosp_travas) e a conferência de cada configuração (rx_prosp_validar), com a revisão automática dos
--      anúncios.
--   5. Central RXSync: ações da prospecção (rx_central_prosp), níveis de confirmação (exceção à DEC-066, DEC-078: ligar o
--      disparo, ativar campanha e apagar número são nível 3) e as chaves novas, TODAS desligadas. Ligar o disparo é
--      recusado aqui no banco enquanto prosp_politica_v10 e prosp_balanceamento (só por SQL num PR) não forem SIM.
-- Quem usa: workflow 04 (Central, pela rx_central) e workflow 54 (Números de WhatsApp). O motor (50 a 53) chega no PR 2.
-- Pode rodar de novo: sim (CREATE ... IF NOT EXISTS, CREATE OR REPLACE FUNCTION, INSERT ... ON CONFLICT DO NOTHING).
-- Nada aqui manda mensagem: sem o PR 2 não existe disparo, e as chaves começam desligadas.

-- ============================================================ chaves da Central (todas desligadas)

INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('tela_prospeccao',            'NAO', 'Marketing › Prospecção: campanhas, conjuntos, anúncios, números, regras e relatórios (só leitura)', 5, false),
  ('editar_prospeccao',          'NAO', 'Marketing › Prospecção: criar, editar, ligar e pausar campanhas, conjuntos, anúncios e regras', 5, false),
  ('editar_numeros_prospeccao',  'NAO', 'Marketing › Números de WhatsApp: conectar (QR), desconectar, apagar e tetos', 5, false),
  ('prosp_busca',                'NAO', 'Prospecção: busca no Google Maps (gasta créditos do SerpAPI). Ligar = nível 2', 5, false),
  ('prosp_ia',                   'NAO', 'Prospecção: IA de resposta. Ligar = nível 2', 5, false),
  ('prosp_disparo',              'NAO', 'Prospecção: disparo de mensagens. Ligar = nível 3 e só com a Política v10 e o teste de balanceamento', 5, false),
  ('prosp_politica_v10',         'NAO', 'Política de Privacidade v10 publicada (libera o disparo; DEC-072)', 5, true),
  ('prosp_balanceamento',        'NAO', 'Teste de balanceamento da prospecção escrito em docs/lgpd (libera o disparo; DEC-072)', 5, true)
ON CONFLICT (chave) DO NOTHING;

-- Chave do resumo HMAC dos telefones do "não contatar" (DEC-073). Sorteada aqui, nunca sai do banco.
INSERT INTO config_segredos (nome, valor)
SELECT 'prosp_hmac', encode(gen_random_bytes(32), 'hex')
WHERE NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'prosp_hmac');

-- ============================================================ números de WhatsApp (resposta A, DEC-071)

CREATE TABLE IF NOT EXISTS prosp_numeros (
  id                  serial      PRIMARY KEY,                -- número interno
  instancia           text        NOT NULL UNIQUE              -- nome da instância na Evolution: sempre "prospec-…"
                        CHECK (instancia ~ '^prospec-[a-z0-9-]{2,30}$'),
  nome                text        NOT NULL DEFAULT '',        -- nome que o Jean dá ("Prospecção 1")
  situacao            text        NOT NULL DEFAULT 'novo'     -- novo, aguardando_qr, conectado, desconectado, banido, apagado
                        CHECK (situacao IN ('novo', 'aguardando_qr', 'conectado', 'desconectado', 'banido', 'apagado')),
  situacao_desde      timestamptz NOT NULL DEFAULT now(),     -- desde quando está nessa situação
  estado_evolution    text        NOT NULL DEFAULT '',        -- o último estado que a Evolution devolveu (open, close, connecting)
  verificado_em       timestamptz,                            -- última vez que o 54 perguntou à Evolution
  ligado              boolean     NOT NULL DEFAULT false,     -- false = pausado (nada sai por ele, mesmo conectado)
  aquecimento_inicio  date,                                   -- primeiro dia conectado (o aquecimento conta daqui)
  teto_dia            int         CHECK (teto_dia IS NULL OR teto_dia BETWEEN 1 AND 40), -- teto próprio (dentro da trava de 40)
  token_aceito        boolean,                                -- a Evolution aceitou o token da própria instância? (NULL = não testado)
  token_testado_em    timestamptz,                            -- quando foi o teste do token
  criado_em           timestamptz NOT NULL DEFAULT now(),     -- quando foi criado na Central
  apagado_em          timestamptz                             -- quando a instância foi apagada na Evolution
);

-- Segredos de cada número: nunca saem em tela, registro, aviso ou resposta da Central.
CREATE TABLE IF NOT EXISTS prosp_numeros_segredos (
  numero_id            int         PRIMARY KEY REFERENCES prosp_numeros(id) ON DELETE CASCADE, -- o número
  token                text        NOT NULL DEFAULT '',      -- token da instância (a Evolution devolve ao criar); usado no envio (PR 2)
  webhook_segredo_hash text        NOT NULL DEFAULT '',      -- SHA-256 do segredo do cabeçalho x-rxsync-prospeccao (o 52 confere)
  atualizado_em        timestamptz NOT NULL DEFAULT now()    -- última mudança
);

-- Fila de pedidos da Central ao 54 (o único que usa a chave geral da Evolution). Lista fechada de 6 ações.
CREATE TABLE IF NOT EXISTS prosp_numeros_pedidos (
  id         bigserial   PRIMARY KEY,                          -- número do pedido
  numero_id  int         NOT NULL REFERENCES prosp_numeros(id) ON DELETE CASCADE, -- o número
  acao       text        NOT NULL                              -- criar, qr, situacao, desconectar, apagar, webhook
               CHECK (acao IN ('criar', 'qr', 'situacao', 'desconectar', 'apagar', 'webhook')),
  segredo    text,                                             -- segredo novo do webhook (só em criar e webhook); apagado quando o pedido termina
  sessao_id  bigint,                                           -- sessão da Central que pediu
  criado_em  timestamptz NOT NULL DEFAULT now(),               -- quando foi pedido
  pego_em    timestamptz,                                      -- quando o 54 pegou (vale 2 minutos, uma vez só)
  feito_em   timestamptz,                                      -- quando terminou
  ok         boolean,                                          -- deu certo?
  resumo     text        NOT NULL DEFAULT ''                   -- resultado curto, sem QR, sem token
);
CREATE INDEX IF NOT EXISTS prosp_numeros_pedidos_numero_idx ON prosp_numeros_pedidos (numero_id, criado_em DESC);

-- ============================================================ Campanha › Conjunto › Anúncio (F, DEC-070)

CREATE SEQUENCE IF NOT EXISTS prosp_seq_campanha;
CREATE SEQUENCE IF NOT EXISTS prosp_seq_conjunto;
CREATE SEQUENCE IF NOT EXISTS prosp_seq_anuncio;

CREATE TABLE IF NOT EXISTS prosp_campanhas (
  id            text        PRIMARY KEY,                       -- CMP-0001
  nome          text        NOT NULL,                          -- nome da campanha (é o que se digita no nível 3)
  situacao      text        NOT NULL DEFAULT 'rascunho'        -- rascunho, ativa, pausada, encerrada
                  CHECK (situacao IN ('rascunho', 'ativa', 'pausada', 'encerrada')),
  versao        int         NOT NULL DEFAULT 1,                -- versão da configuração em uso (prosp_versoes)
  duplicada_de  text        NOT NULL DEFAULT '',               -- de qual campanha veio a cópia
  criada_em     timestamptz NOT NULL DEFAULT now(),            -- quando foi criada
  atualizada_em timestamptz NOT NULL DEFAULT now()             -- última mudança (configuração ou situação)
);

CREATE TABLE IF NOT EXISTS prosp_conjuntos (
  id            text        PRIMARY KEY,                       -- CJ-0001
  campanha_id   text        NOT NULL REFERENCES prosp_campanhas(id) ON DELETE CASCADE, -- a campanha
  nome          text        NOT NULL,                          -- nome do conjunto
  situacao      text        NOT NULL DEFAULT 'rascunho'        -- rascunho, ativo, pausado, encerrado
                  CHECK (situacao IN ('rascunho', 'ativo', 'pausado', 'encerrado')),
  numero_id     int         REFERENCES prosp_numeros(id),      -- número de WhatsApp que o conjunto usa
  versao        int         NOT NULL DEFAULT 1,                -- versão em uso
  duplicado_de  text        NOT NULL DEFAULT '',               -- de qual conjunto veio a cópia
  pausa_motivo  text        NOT NULL DEFAULT '',               -- por que foi pausado sozinho (número caiu, regra…)
  criado_em     timestamptz NOT NULL DEFAULT now(),            -- quando foi criado
  atualizado_em timestamptz NOT NULL DEFAULT now()             -- última mudança
);
CREATE INDEX IF NOT EXISTS prosp_conjuntos_campanha_idx ON prosp_conjuntos (campanha_id);
CREATE INDEX IF NOT EXISTS prosp_conjuntos_numero_idx ON prosp_conjuntos (numero_id);

CREATE TABLE IF NOT EXISTS prosp_anuncios (
  id            text        PRIMARY KEY,                       -- AN-0001
  conjunto_id   text        NOT NULL REFERENCES prosp_conjuntos(id) ON DELETE CASCADE, -- o conjunto
  nome          text        NOT NULL,                          -- nome do anúncio ("A · Pergunta do WhatsApp")
  situacao      text        NOT NULL DEFAULT 'rascunho'        -- rascunho, ativo, pausado, cortado (pela regra), encerrado
                  CHECK (situacao IN ('rascunho', 'ativo', 'pausado', 'cortado', 'encerrado')),
  versao        int         NOT NULL DEFAULT 1,                -- versão em uso
  duplicado_de  text        NOT NULL DEFAULT '',               -- de qual anúncio veio a cópia
  pausa_motivo  text        NOT NULL DEFAULT '',               -- por que foi cortado ou pausado sozinho
  criado_em     timestamptz NOT NULL DEFAULT now(),            -- quando foi criado
  atualizado_em timestamptz NOT NULL DEFAULT now()             -- última mudança
);
CREATE INDEX IF NOT EXISTS prosp_anuncios_conjunto_idx ON prosp_anuncios (conjunto_id);

-- Cada versão de cada camada, inteira. Nunca editada (gatilho abaixo): salvar cria a versão N+1.
CREATE TABLE IF NOT EXISTS prosp_versoes (
  id         bigserial   PRIMARY KEY,                          -- número da linha
  tipo       text        NOT NULL CHECK (tipo IN ('campanha', 'conjunto', 'anuncio')), -- camada
  objeto_id  text        NOT NULL,                             -- CMP-…, CJ-… ou AN-…
  versao     int         NOT NULL,                             -- 1, 2, 3…
  config     jsonb       NOT NULL,                             -- a configuração inteira, já conferida (rx_prosp_validar)
  motivo     text        NOT NULL DEFAULT '',                  -- motivo da mudança (opcional)
  criada_por text        NOT NULL DEFAULT '',                  -- aparelho da Central que salvou (ou "sistema")
  criada_em  timestamptz NOT NULL DEFAULT now(),               -- quando
  UNIQUE (tipo, objeto_id, versao)
);

-- Texto de cada prompt da IA (modelo, sem dado de lead). Imutável; cada mensagem da IA aponta para o que usou.
CREATE TABLE IF NOT EXISTS prosp_prompts (
  id        bigserial   PRIMARY KEY,                           -- número do prompt
  sha       text        NOT NULL UNIQUE,                       -- SHA-256 do texto (o mesmo texto não se repete)
  texto     text        NOT NULL,                              -- o prompt
  criado_em timestamptz NOT NULL DEFAULT now()                 -- quando apareceu pela primeira vez
);

-- Versões e prompts não mudam depois de gravados (podem sair quando a camada inteira é apagada).
CREATE OR REPLACE FUNCTION rx_prosp_imutavel() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'Esta linha é imutável (%): salve uma versão nova.', TG_TABLE_NAME;
END $$;
DROP TRIGGER IF EXISTS prosp_versoes_imutavel ON prosp_versoes;
CREATE TRIGGER prosp_versoes_imutavel BEFORE UPDATE ON prosp_versoes FOR EACH ROW EXECUTE FUNCTION rx_prosp_imutavel();
DROP TRIGGER IF EXISTS prosp_prompts_imutavel ON prosp_prompts;
CREATE TRIGGER prosp_prompts_imutavel BEFORE UPDATE ON prosp_prompts FOR EACH ROW EXECUTE FUNCTION rx_prosp_imutavel();

-- ============================================================ tabelas do motor (usadas a partir do PR 2)

CREATE TABLE IF NOT EXISTS prosp_buscas (
  id          bigserial   PRIMARY KEY,                         -- número da busca
  conjunto_id text        NOT NULL REFERENCES prosp_conjuntos(id) ON DELETE CASCADE, -- o conjunto
  versao      int         NOT NULL,                            -- versão do conjunto usada
  termo       text        NOT NULL,                            -- termo buscado
  lugar       text        NOT NULL,                            -- cidade ou bairro
  paginas     int         NOT NULL DEFAULT 0,                  -- páginas pedidas
  creditos    int         NOT NULL DEFAULT 0,                  -- créditos do SerpAPI gastos
  contagens   jsonb       NOT NULL DEFAULT '{}',               -- achados, novos, repetidos, fixos, "não contatar", clientes… (só números)
  situacao    text        NOT NULL DEFAULT 'pedida'            -- pedida, rodando, feita, falhou
                CHECK (situacao IN ('pedida', 'rodando', 'feita', 'falhou')),
  pedida_por  text        NOT NULL DEFAULT '',                 -- "agenda" ou o aparelho da Central
  pedida_em   timestamptz NOT NULL DEFAULT now(),              -- quando foi pedida
  feita_em    timestamptz                                      -- quando terminou
);
CREATE INDEX IF NOT EXISTS prosp_buscas_conjunto_idx ON prosp_buscas (conjunto_id, pedida_em DESC);

CREATE TABLE IF NOT EXISTS prosp_leads (
  id               text        PRIMARY KEY,                    -- PX-7KQ3 (sorteado)
  campanha_id      text        NOT NULL REFERENCES prosp_campanhas(id) ON DELETE CASCADE, -- campanha
  conjunto_id      text        NOT NULL REFERENCES prosp_conjuntos(id) ON DELETE CASCADE, -- conjunto
  anuncio_id       text        REFERENCES prosp_anuncios(id),  -- anúncio sorteado (fica preso a ele)
  numero_id        int         REFERENCES prosp_numeros(id),   -- número que abordou
  place_id         text,                                       -- identificador do negócio no Google (não duplicar)
  nome             text        NOT NULL DEFAULT '',            -- nome do negócio
  telefone         text        NOT NULL DEFAULT '',            -- número completo, só dígitos (55 + DDD + 9 + 8)
  jid              text        NOT NULL DEFAULT '',            -- identificador exato no WhatsApp (devolvido no envio)
  cidade           text        NOT NULL DEFAULT '',            -- cidade
  bairro           text        NOT NULL DEFAULT '',            -- bairro
  nicho            text        NOT NULL DEFAULT '',            -- nicho (termo da busca)
  nota             numeric(2,1),                               -- nota no Maps no dia da captura
  avaliacoes       int,                                        -- nº de avaliações no dia da captura
  categoria        text        NOT NULL DEFAULT '',            -- categoria do Maps
  pontos           int         NOT NULL DEFAULT 0,             -- pontuação (0 a 100)
  situacao         text        NOT NULL DEFAULT 'para_aprovar' -- para_aprovar, na_fila, enviado, respondeu, positivo, com_voce, cadastrou, cliente, recusou, saiu, sem_whatsapp, falhou, descartado
                     CHECK (situacao IN ('para_aprovar', 'na_fila', 'enviado', 'respondeu', 'positivo', 'com_voce', 'cadastrou', 'cliente',
                                         'recusou', 'saiu', 'sem_whatsapp', 'falhou', 'descartado')),
  motivo           text        NOT NULL DEFAULT '',            -- motivo da situação (sem dado pessoal)
  tentativas       int         NOT NULL DEFAULT 0,             -- tentativas de envio
  proximo_envio_em timestamptz,                                -- quando pode sair a próxima mensagem
  ia_mensagens     int         NOT NULL DEFAULT 0,             -- mensagens da IA neste lead
  assumido_em      timestamptz,                                -- quando o Jean assumiu a conversa (a IA para)
  cliente_id       text        NOT NULL DEFAULT '',            -- CLI-… quando virou cadastro
  enviada_em       timestamptz,                                -- funil (E): 1ª mensagem enviada
  entregue_em      timestamptz,                                -- entregue (dois tiques)
  lida_em          timestamptz,                                -- lida (tique azul, se a pessoa não desligou)
  respondeu_em     timestamptz,                                -- primeira resposta
  positiva_em      timestamptz,                                -- primeira resposta positiva
  pediu_link_em    timestamptz,                                -- pediu link ou humano
  abriu_link_em    timestamptz,                                -- abriu o link ?ref=
  cadastrou_em     timestamptz,                                -- cadastro no contratar.html
  pagou_em         timestamptz,                                -- primeiro pagamento
  criado_em        timestamptz NOT NULL DEFAULT now(),         -- quando foi capturado
  ultimo_contato_em timestamptz,                               -- última mensagem (qualquer lado)
  apagar_em        date                                        -- prazo LGPD calculado
);
CREATE UNIQUE INDEX IF NOT EXISTS prosp_leads_place_idx ON prosp_leads (place_id) WHERE place_id IS NOT NULL AND place_id <> '';
CREATE UNIQUE INDEX IF NOT EXISTS prosp_leads_telefone_idx ON prosp_leads (telefone) WHERE telefone <> '';
CREATE INDEX IF NOT EXISTS prosp_leads_conjunto_idx ON prosp_leads (conjunto_id, situacao);
CREATE INDEX IF NOT EXISTS prosp_leads_jid_idx ON prosp_leads (jid) WHERE jid <> '';

CREATE TABLE IF NOT EXISTS prosp_mensagens (
  id             bigserial   PRIMARY KEY,                      -- número da mensagem
  lead_id        text        REFERENCES prosp_leads(id) ON DELETE SET NULL, -- lead (vira vazio quando o lead é apagado)
  campanha_id    text        NOT NULL DEFAULT '',              -- campanha (E)
  conjunto_id    text        NOT NULL DEFAULT '',              -- conjunto (E)
  anuncio_id     text        NOT NULL DEFAULT '',              -- anúncio (E)
  anuncio_versao int,                                          -- versão da abordagem (E)
  prompt_id      bigint      REFERENCES prosp_prompts(id),     -- versão do prompt da IA (E)
  numero_id      int,                                          -- número usado (E)
  direcao        text        NOT NULL CHECK (direcao IN ('saiu', 'entrou')), -- saiu (nossa) ou entrou (do lead)
  autor          text        NOT NULL CHECK (autor IN ('disparo', 'followup', 'ia', 'voce', 'lead', 'sistema')), -- quem escreveu
  dia            date        NOT NULL DEFAULT (now() AT TIME ZONE 'America/Sao_Paulo')::date, -- dia (E)
  hora           smallint    NOT NULL DEFAULT extract(hour FROM now() AT TIME ZONE 'America/Sao_Paulo'), -- hora (E)
  nicho          text        NOT NULL DEFAULT '',              -- nicho (E)
  cidade         text        NOT NULL DEFAULT '',              -- cidade (E)
  texto          text,                                         -- o texto; apagado junto com o lead (a linha fica 25 meses, sem texto)
  evolution_id   text        NOT NULL DEFAULT '',              -- id da mensagem na Evolution (entrega, leitura, repetição)
  entregue_em    timestamptz,                                  -- entregue
  lida_em        timestamptz,                                  -- lida
  tokens_entrada int,                                          -- consumo da IA (custo por conversa)
  tokens_saida   int,                                          -- consumo da IA
  criada_em      timestamptz NOT NULL DEFAULT now()            -- quando
);
CREATE INDEX IF NOT EXISTS prosp_mensagens_lead_idx ON prosp_mensagens (lead_id, criada_em);
CREATE INDEX IF NOT EXISTS prosp_mensagens_evolution_idx ON prosp_mensagens (evolution_id) WHERE evolution_id <> '';
CREATE INDEX IF NOT EXISTS prosp_mensagens_dia_idx ON prosp_mensagens (dia, anuncio_id);

-- Classificação de cada conversa encerrada (E): SEM telefone, nome ou código do lead (pseudonimizada). 25 meses.
CREATE TABLE IF NOT EXISTS prosp_classificacoes (
  id               bigserial   PRIMARY KEY,                    -- número
  campanha_id      text        NOT NULL DEFAULT '',            -- campanha
  conjunto_id      text        NOT NULL DEFAULT '',            -- conjunto
  anuncio_id       text        NOT NULL DEFAULT '',            -- anúncio
  nicho            text        NOT NULL DEFAULT '',            -- nicho
  cidade           text        NOT NULL DEFAULT '',            -- cidade
  faixa_nota       text        NOT NULL DEFAULT '',            -- ex.: 4,5–5,0
  etapa            text        NOT NULL DEFAULT '',            -- etapa em que parou
  objecoes         text[]      NOT NULL DEFAULT '{}',          -- lista fixa (preço, já tem secretária, …)
  motivo_recusa    text        NOT NULL DEFAULT '',            -- lista fixa
  mensagens_ia     int         NOT NULL DEFAULT 0,             -- mensagens da IA
  passou_para_voce boolean     NOT NULL DEFAULT false,         -- passou para o Jean
  dia              date        NOT NULL,                       -- dia em que a conversa terminou
  criada_em        timestamptz NOT NULL DEFAULT now()          -- quando foi classificada
);

-- "Não contatar" PERMANENTE, para todas as campanhas (DEC-073): só o resumo HMAC do telefone.
CREATE TABLE IF NOT EXISTS prosp_nao_contatar (
  resumo      text        PRIMARY KEY,                         -- HMAC-SHA256 do telefone (rx_prosp_tel_resumo)
  origem      text        NOT NULL DEFAULT ''                  -- pediu_na_conversa, marcado_na_central, cliente
                CHECK (origem IN ('pediu_na_conversa', 'marcado_na_central', 'cliente', '')),
  campanha_id text        NOT NULL DEFAULT '',                 -- campanha em que pediu (só o código)
  criado_em   timestamptz NOT NULL DEFAULT now()               -- quando
);

-- Regras automáticas (G): SE métrica passar de valor depois de N envios ENTÃO pausar, reduzir ou avisar. Nunca aumentam.
CREATE TABLE IF NOT EXISTS prosp_regras (
  id         serial      PRIMARY KEY,                          -- número
  codigo     text        UNIQUE,                               -- só nas fixas (não mudam nem desligam)
  nivel      text        NOT NULL CHECK (nivel IN ('anuncio', 'conjunto', 'campanha', 'numero')), -- onde mede
  alvo_id    text        NOT NULL DEFAULT '',                  -- vazio = todos daquele nível
  metrica    text        NOT NULL CHECK (metrica IN ('pare', 'recusa', 'sem_entrega', 'falhas_seguidas', 'resposta', 'positiva',
                                                     'custo_resposta', 'custo_cadastro', 'desconectado')), -- o que mede
  operador   text        NOT NULL CHECK (operador IN ('>', '<')), -- passou de / ficou abaixo de
  valor      numeric     NOT NULL,                             -- limite (% ou R$ ou quantidade)
  depois_de  int         NOT NULL DEFAULT 0,                   -- só depois de N envios
  janela_dias int        NOT NULL DEFAULT 0,                   -- 0 = desde o começo; 7 = últimos 7 dias
  acao       text        NOT NULL CHECK (acao IN ('pausar', 'reduzir', 'avisar')), -- o que faz
  fixa       boolean     NOT NULL DEFAULT false,               -- fixa = de segurança, não desliga
  ligada     boolean     NOT NULL DEFAULT true,                -- ligada ou não (as fixas sempre)
  criada_em  timestamptz NOT NULL DEFAULT now(),               -- quando
  atualizada_em timestamptz NOT NULL DEFAULT now()             -- última mudança
);
INSERT INTO prosp_regras (codigo, nivel, metrica, operador, valor, depois_de, janela_dias, acao, fixa, ligada) VALUES
  ('fixa_pare_anuncio',  'anuncio', 'pare',            '>', 5, 20, 0, 'pausar',  true, true),
  ('fixa_pare_numero',   'numero',  'pare',            '>', 3, 0,  7, 'reduzir', true, true),
  ('fixa_numero_caiu',   'numero',  'desconectado',    '>', 0, 0,  0, 'pausar',  true, true),
  ('fixa_falhas',        'conjunto','falhas_seguidas', '>', 4, 0,  0, 'pausar',  true, true)
ON CONFLICT (codigo) DO NOTHING;

CREATE TABLE IF NOT EXISTS prosp_regras_disparos (
  id         bigserial   PRIMARY KEY,                          -- número
  regra_id   int         NOT NULL REFERENCES prosp_regras(id) ON DELETE CASCADE, -- a regra
  alvo_id    text        NOT NULL DEFAULT '',                  -- o que ela atingiu (código)
  medido     numeric,                                          -- valor medido
  acao       text        NOT NULL DEFAULT '',                  -- o que foi feito
  criado_em  timestamptz NOT NULL DEFAULT now()                -- quando (12 meses)
);

CREATE TABLE IF NOT EXISTS prosp_anotacoes (
  id          bigserial   PRIMARY KEY,                         -- número
  dia         date        NOT NULL,                            -- dia na linha do tempo
  texto       text        NOT NULL,                            -- a anotação do Jean
  campanha_id text        NOT NULL DEFAULT '',                 -- campanha (vazio = geral)
  criada_em   timestamptz NOT NULL DEFAULT now()               -- quando (25 meses)
);

CREATE TABLE IF NOT EXISTS prosp_custos (
  tipo          text        PRIMARY KEY                        -- preco_credito_serpapi, preco_mil_tokens_entrada, preco_mil_tokens_saida, fixo_mensal
                  CHECK (tipo IN ('preco_credito_serpapi', 'preco_mil_tokens_entrada', 'preco_mil_tokens_saida', 'fixo_mensal')),
  valor         numeric     NOT NULL DEFAULT 0 CHECK (valor >= 0), -- em reais
  descricao     text        NOT NULL DEFAULT '',               -- ex.: "chip + plano do SerpAPI"
  atualizado_em timestamptz NOT NULL DEFAULT now()             -- última mudança
);

CREATE TABLE IF NOT EXISTS prosp_relatorios (
  id          serial      PRIMARY KEY,                         -- número
  nome        text        NOT NULL UNIQUE,                     -- "Desempenho", "Custos"…
  config      jsonb       NOT NULL DEFAULT '{}',               -- colunas e detalhamento escolhidos (não fica no navegador, DEC-068)
  atualizado_em timestamptz NOT NULL DEFAULT now()             -- última mudança
);

CREATE TABLE IF NOT EXISTS prosp_indicadores_dia (
  dia         date        NOT NULL,                            -- dia
  campanha_id text        NOT NULL DEFAULT '',                 -- campanha
  conjunto_id text        NOT NULL DEFAULT '',                 -- conjunto
  anuncio_id  text        NOT NULL DEFAULT '',                 -- anúncio
  numero_id   int         NOT NULL DEFAULT 0,                  -- número
  numeros     jsonb       NOT NULL DEFAULT '{}',               -- enviados, entregues, responderam… (só contagens)
  PRIMARY KEY (dia, campanha_id, conjunto_id, anuncio_id, numero_id)
);

-- Fila de avisos da prospecção para o Telegram (categoria vendas, DEC-079). Só códigos, nunca telefone ou nome.
-- Quem manda é o 54 (o único da prospecção com a credencial que autentica o /notificar, que é a mesma da Evolution).
CREATE TABLE IF NOT EXISTS prosp_avisos (
  id         bigserial   PRIMARY KEY,                          -- número
  texto      text        NOT NULL,                             -- o aviso (só códigos)
  tentativas int         NOT NULL DEFAULT 0,                   -- tentativas de envio
  criado_em  timestamptz NOT NULL DEFAULT now(),               -- quando
  enviado_em timestamptz                                       -- quando saiu
);

-- ============================================================ travas e conferência das configurações (DEC-072)

-- As travas que a Central NÃO deixa passar, mesmo editando. Um lugar só; a página mostra o que vem daqui.
CREATE OR REPLACE FUNCTION rx_prosp_travas() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'teto_numero_dia', 40, 'teto_numero_hora', 10, 'aquecimento', jsonb_build_array(10, 20, 30, 40),
    'aquecimento_recomeca_dias', 7, 'janela_inicio', 8, 'janela_fim', 18, 'dias', jsonb_build_array('seg', 'ter', 'qua', 'qui', 'sex'),
    'pausa_min_s', 120, 'lote_max', 3, 'tentativas_max', 3, 'frequencia_max', 3, 'intervalo_lead_dias_uteis', 2,
    'followups_max', 2, 'outra_campanha_dias_min', 60, 'paginas_max', 6, 'mensagem_max', 600, 'ia_mensagens_max', 15,
    'ia_hora_inicio_min', 7, 'ia_hora_fim_max', 21, 'resposta_max', 600, 'pare_regra_max', 8,
    'palavras_saida_fixas', jsonb_build_array('sair', 'pare', 'parar', 'remover', 'descadastrar', 'não quero'),
    'nunca_dizer_fixo', jsonb_build_array('que é uma pessoa', 'preço diferente da tabela oficial'),
    'link_contratacao', 'https://rxsync.com.br/contratar.html?ref={lead}');
$$;

-- Configuração padrão de cada camada (os valores recomendados no plano v2).
CREATE OR REPLACE FUNCTION rx_prosp_padrao(p_tipo text) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_tipo
  WHEN 'campanha' THEN jsonb_build_object(
    'marca', '', 'produto', '', 'objetivo', 'positiva', 'link_agenda', '', 'orcamento_msgs_dia', 40, 'creditos_mes', 120,
    'inicio', '', 'fim', '', 'limite_total', 2000, 'atribuicao_dias', 30,
    'ia', jsonb_build_object('ligada', true, 'tom', 'próximo, curto, sem pressão', 'objetivo_texto', 'levar ao teste grátis pelo link',
      'objecoes', '[]'::jsonb, 'nunca_dizer', '[]'::jsonb, 'passar_para_voce', 'quando pedir uma pessoa, orçamento personalizado ou contrato',
      'tamanho_max', 350, 'regras_escrita', jsonb_build_array('sem travessão', 'sem lista', 'no máximo um emoji', 'no máximo três linhas'),
      'max_mensagens', 8, 'hora_inicio', 8, 'hora_fim', 20, 'palavras_saida', '[]'::jsonb,
      'avisar', jsonb_build_object('fechou', true, 'interessado', true, 'pediu_voce', true, 'recusou', false, 'saiu', true)))
  WHEN 'conjunto' THEN jsonb_build_object(
    'busca', jsonb_build_object('termos', '[]'::jsonb, 'lugares', '[]'::jsonb, 'coordenadas', '', 'zoom', 14, 'idioma', 'pt-br', 'pais', 'br',
      'paginas', 3, 'nota_min', 4.0, 'nota_max', 5.0, 'sem_nota', 'descartar', 'avaliacoes_min', 10, 'categorias_aceitas', '[]'::jsonb,
      'categorias_excluidas', '[]'::jsonb, 'palavras_excluem', jsonb_build_array('hospital', 'rede', 'franquia', 'UBS', 'SUS', 'prefeitura', 'laboratório'),
      'tem_site', 'tanto_faz', 'so_celular', true, 'aceitar_wame', true, 'so_aberto', true,
      'repetir', jsonb_build_object('tipo', 'uma_vez', 'dia_semana', 'seg', 'hora', 8), 'creditos_busca', 10, 'nao_repetir_dias', 7),
    'qualificacao', jsonb_build_object('pesos', jsonb_build_object('nota', 40, 'avaliacoes', 25, 'categoria', 20, 'site', 10, 'origem', 5),
      'pontos_min', 50, 'revisao_manual', true, 'revisar_numero', 'whatsapp'),
    'exclusoes', jsonb_build_object('outra_campanha_dias', 90, 'redes_palavras', '[]'::jsonb, 'rede_min_enderecos', 3, 'concorrentes', '[]'::jsonb),
    'entrega', jsonb_build_object('dias', jsonb_build_array('seg', 'ter', 'qua', 'qui', 'sex'), 'janelas', jsonb_build_array(jsonb_build_array('09:00', '11:30'), jsonb_build_array('14:00', '17:30')),
      'fuso', 'America/Sao_Paulo', 'lote', 1, 'pausa_min_s', 180, 'pausa_max_s', 540, 'teto_dia', 20, 'ordem', 'pontuacao',
      'tentativas', 2, 'intervalo_tentativa_dias', 1),
    'frequencia', jsonb_build_object('max_mensagens', 3, 'intervalo_dias_uteis', 2),
    'aprendizado_min', 100)
  WHEN 'anuncio' THEN jsonb_build_object(
    'abordagem', '', 'tamanho_max', 400, 'followups', '[]'::jsonb,
    'texto_saida', 'Se não quiser receber mensagens, responda SAIR.',
    'texto_confirmacao', 'Pronto, não vou mais escrever para este número. Obrigada pela atenção!',
    'palavras_proibidas', '[]'::jsonb, 'prompt_proprio', '')
  END;
$$;

-- Junta a configuração enviada com a padrão, um nível de profundidade (objetos internos também são juntados).
CREATE OR REPLACE FUNCTION rx_prosp_juntar(a jsonb, b jsonb) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(jsonb_object_agg(k, CASE
           WHEN jsonb_typeof(a -> k) = 'object' AND jsonb_typeof(b -> k) = 'object' THEN (a -> k) || (b -> k)
           WHEN b ? k THEN b -> k ELSE a -> k END), '{}'::jsonb)
  FROM (SELECT jsonb_object_keys(a) AS k) t;
$$;

-- Lista de textos de um jsonb (array de strings), cortada e sem vazios.
CREATE OR REPLACE FUNCTION rx_prosp_lista(v jsonb, p_max int, p_tam int) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(jsonb_agg(x), '[]'::jsonb) FROM (
    SELECT left(btrim(e), p_tam) AS x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(v) = 'array' THEN v ELSE '[]'::jsonb END) e
    WHERE btrim(e) <> '' LIMIT p_max) t;
$$;

-- Número de um jsonb (ou NULL quando não é número).
CREATE OR REPLACE FUNCTION rx_prosp_num(v jsonb) RETURNS numeric LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN jsonb_typeof(v) = 'number' THEN (v #>> '{}')::numeric
              WHEN jsonb_typeof(v) = 'string' AND (v #>> '{}') ~ '^-?\d+([.,]\d+)?$' THEN replace(v #>> '{}', ',', '.')::numeric END;
$$;

-- Revisão automática de um texto que vai para o WhatsApp (anúncio e follow-ups): devolve o motivo da recusa ou ''.
CREATE OR REPLACE FUNCTION rx_prosp_revisar_texto(p_texto text, p_saida text, p_tam int, p_proibidas jsonb) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE v_campo text; v_p text; v_total int;
BEGIN
  IF length(btrim(COALESCE(p_texto, ''))) < 20 THEN RETURN 'texto curto demais (mínimo 20 letras)'; END IF;
  v_total := length(btrim(p_texto)) + 2 + length(btrim(COALESCE(p_saida, '')));
  IF v_total > p_tam THEN RETURN 'longo demais com o texto de saída (' || v_total || ' de ' || p_tam || ' letras)'; END IF;
  FOR v_campo IN SELECT m[1] FROM regexp_matches(p_texto, '\{([^}]*)\}', 'g') m LOOP
    IF v_campo NOT IN ('nome', 'cidade', 'bairro', 'nicho', 'marca') THEN RETURN 'campo {' || v_campo || '} não existe (use {nome}, {cidade}, {bairro}, {nicho}, {marca})'; END IF;
  END LOOP;
  -- Link: só do rxsync.com.br (o link de contratação vai sozinho, com o código do lead).
  IF EXISTS (SELECT 1 FROM regexp_matches(p_texto, '((https?://|www\.)[^[:space:]]+)', 'g') m WHERE m[1] !~* '^(https?://)?(www\.)?rxsync\.com\.br(/|$)') THEN
    RETURN 'link que não é do rxsync.com.br';
  END IF;
  FOR v_p IN SELECT lower(x) FROM jsonb_array_elements_text(
      jsonb_build_array('promoção imperdível', 'última chance', 'só hoje', 'urgente', 'grátis para sempre', 'clique aqui') || COALESCE(p_proibidas, '[]'::jsonb)) x LOOP
    IF v_p <> '' AND position(v_p IN lower(p_texto)) > 0 THEN RETURN 'palavra proibida: "' || v_p || '"'; END IF;
  END LOOP;
  RETURN '';
END $$;

-- Confere e completa a configuração de uma camada. Devolve {erros: [...], config: {...}} (config já com os padrões e as
-- partes fixas que não se tiram: palavras de saída, "SAIR", o que a IA nunca diz).
CREATE OR REPLACE FUNCTION rx_prosp_validar(p_tipo text, p_cfg jsonb, p_campanha jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  t jsonb := rx_prosp_travas(); c jsonb; e text[] := '{}'; v numeric; v2 numeric; j jsonb; i int; s text; ia jsonb;
  b jsonb; q jsonb; en jsonb; fq jsonb; ex jsonb; f jsonb; marca text;
BEGIN
  IF p_tipo NOT IN ('campanha', 'conjunto', 'anuncio') THEN RETURN jsonb_build_object('erros', jsonb_build_array('tipo inválido'), 'config', '{}'::jsonb); END IF;
  c := rx_prosp_juntar(rx_prosp_padrao(p_tipo), CASE WHEN jsonb_typeof(p_cfg) = 'object' THEN p_cfg ELSE '{}'::jsonb END);

  IF p_tipo = 'campanha' THEN
    marca := btrim(COALESCE(c->>'marca', ''));
    IF length(marca) NOT BETWEEN 1 AND 40 THEN e := array_append(e, 'Marca: de 1 a 40 letras.'); END IF;
    IF length(btrim(COALESCE(c->>'produto', ''))) NOT BETWEEN 20 AND 1500 THEN e := array_append(e, 'Produto: de 20 a 1.500 letras (é o que a IA conta).'); END IF;
    IF COALESCE(c->>'objetivo', '') NOT IN ('resposta', 'positiva', 'cadastro', 'pagamento') THEN e := array_append(e, 'Objetivo: resposta, positiva, cadastro ou pagamento.'); END IF;
    IF COALESCE(c->>'link_agenda', '') <> '' AND c->>'link_agenda' !~ '^https://[^[:space:]]{4,300}$' THEN e := array_append(e, 'Link da agenda: começa com https://.'); END IF;
    v := rx_prosp_num(c->'orcamento_msgs_dia'); IF v IS NULL OR v NOT BETWEEN 1 AND 400 THEN e := array_append(e, 'Mensagens por dia: de 1 a 400 (o teto de cada número vale por cima).'); END IF;
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês: de 0 a 5.000.'); END IF;
    v := rx_prosp_num(c->'limite_total'); IF v IS NULL OR v NOT BETWEEN 0 AND 100000 THEN e := array_append(e, 'Limite total de mensagens: de 0 a 100.000.'); END IF;
    v := rx_prosp_num(c->'atribuicao_dias'); IF v IS NULL OR v NOT BETWEEN 1 AND 90 THEN e := array_append(e, 'Janela de atribuição: de 1 a 90 dias.'); END IF;
    IF COALESCE(c->>'inicio', '') <> '' AND c->>'inicio' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Início: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'fim', '') <> '' AND c->>'fim' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Fim: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'inicio', '') ~ '^\d{4}-\d{2}-\d{2}$' AND COALESCE(c->>'fim', '') ~ '^\d{4}-\d{2}-\d{2}$' AND (c->>'fim')::date < (c->>'inicio')::date THEN e := array_append(e, 'O fim vem antes do início.'); END IF;
    ia := c->'ia';
    v := rx_prosp_num(ia->'tamanho_max'); IF v IS NULL OR v < 50 OR v > (t->>'resposta_max')::int THEN e := array_append(e, ('IA: tamanho máximo de 50 a ' || (t->>'resposta_max') || ' letras.')); END IF;
    v := rx_prosp_num(ia->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'ia_mensagens_max')::int THEN e := array_append(e, ('IA: de 1 a ' || (t->>'ia_mensagens_max') || ' mensagens antes de passar para você.')); END IF;
    v := rx_prosp_num(ia->'hora_inicio'); v2 := rx_prosp_num(ia->'hora_fim');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'ia_hora_inicio_min')::int OR v2 > (t->>'ia_hora_fim_max')::int OR v >= v2 THEN
      e := array_append(e, ('IA: horário entre ' || (t->>'ia_hora_inicio_min') || 'h e ' || (t->>'ia_hora_fim_max') || 'h (nunca de madrugada).'));
    END IF;
    -- Partes fixas: as 6 palavras de saída e o que a IA nunca diz (o Jean só acrescenta).
    ia := ia || jsonb_build_object(
      'palavras_saida', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'palavras_saida_fixas') || rx_prosp_lista(ia->'palavras_saida', 40, 40)) w),
      'nunca_dizer', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'nunca_dizer_fixo') || rx_prosp_lista(ia->'nunca_dizer', 30, 200)) w),
      'objecoes', rx_prosp_lista(ia->'objecoes', 15, 400), 'regras_escrita', rx_prosp_lista(ia->'regras_escrita', 20, 200),
      'ligada', COALESCE((ia->>'ligada')::boolean, true));
    c := c || jsonb_build_object('ia', ia, 'marca', marca, 'produto', left(btrim(COALESCE(c->>'produto', '')), 1500));

  ELSIF p_tipo = 'conjunto' THEN
    b := c->'busca';
    b := b || jsonb_build_object('termos', rx_prosp_lista(b->'termos', 10, 60), 'lugares', rx_prosp_lista(b->'lugares', 20, 80),
      'categorias_aceitas', rx_prosp_lista(b->'categorias_aceitas', 30, 80), 'categorias_excluidas', rx_prosp_lista(b->'categorias_excluidas', 30, 80),
      'palavras_excluem', rx_prosp_lista(b->'palavras_excluem', 50, 60));
    IF jsonb_array_length(b->'termos') = 0 THEN e := array_append(e, 'Busca: pelo menos um termo.'); END IF;
    IF jsonb_array_length(b->'lugares') = 0 AND COALESCE(b->>'coordenadas', '') = '' THEN e := array_append(e, 'Busca: pelo menos uma cidade ou bairro (ou coordenadas).'); END IF;
    IF COALESCE(b->>'coordenadas', '') <> '' AND b->>'coordenadas' !~ '^-?\d{1,2}\.\d+,-?\d{1,3}\.\d+$' THEN e := array_append(e, 'Busca: coordenadas no formato -25.43,-49.27.'); END IF;
    v := rx_prosp_num(b->'zoom'); IF v IS NULL OR v NOT BETWEEN 10 AND 18 THEN e := array_append(e, 'Busca: zoom de 10 (cidade) a 18 (quarteirão).'); END IF;
    v := rx_prosp_num(b->'paginas'); IF v IS NULL OR v < 1 OR v > (t->>'paginas_max')::int THEN e := array_append(e, ('Busca: de 1 a ' || (t->>'paginas_max') || ' páginas.')); END IF;
    v := rx_prosp_num(b->'nota_min'); v2 := rx_prosp_num(b->'nota_max');
    IF v IS NULL OR v2 IS NULL OR v < 0 OR v2 > 5 OR v > v2 THEN e := array_append(e, 'Busca: nota mínima e máxima entre 0 e 5.'); END IF;
    IF COALESCE(b->>'sem_nota', '') NOT IN ('aceitar', 'descartar') THEN e := array_append(e, 'Busca: sem nota = aceitar ou descartar.'); END IF;
    v := rx_prosp_num(b->'avaliacoes_min'); IF v IS NULL OR v < 0 OR v > 10000 THEN e := array_append(e, 'Busca: avaliações mínimas de 0 a 10.000.'); END IF;
    IF COALESCE(b->>'tem_site', '') NOT IN ('sim', 'nao', 'tanto_faz') THEN e := array_append(e, 'Busca: tem site = sim, não ou tanto faz.'); END IF;
    IF COALESCE(b #>> '{repetir,tipo}', '') NOT IN ('uma_vez', 'semanal') THEN e := array_append(e, 'Busca: repetir = uma vez ou toda semana.'); END IF;
    v := rx_prosp_num(b->'creditos_busca'); IF v IS NULL OR v NOT BETWEEN 1 AND 60 THEN e := array_append(e, 'Busca: de 1 a 60 créditos por busca.'); END IF;
    v := rx_prosp_num(b->'nao_repetir_dias'); IF v IS NULL OR v < 7 THEN e := array_append(e, 'Busca: não repetir o mesmo termo e lugar antes de 7 dias.'); END IF;
    q := c->'qualificacao';
    SELECT sum(rx_prosp_num(value)) INTO v FROM jsonb_each(q->'pesos');
    IF v IS DISTINCT FROM 100 THEN e := array_append(e, 'Qualificação: os pesos da pontuação somam 100.'); END IF;
    v := rx_prosp_num(q->'pontos_min'); IF v IS NULL OR v NOT BETWEEN 0 AND 100 THEN e := array_append(e, 'Qualificação: pontuação mínima de 0 a 100.'); END IF;
    IF COALESCE(q->>'revisar_numero', '') NOT IN ('whatsapp', 'manual', 'descartar') THEN e := array_append(e, 'Qualificação: número "revisar" = conferir no WhatsApp, revisão manual ou descartar.'); END IF;
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'outra_campanha_dias'); IF v IS NULL OR v < (t->>'outra_campanha_dias_min')::int THEN e := array_append(e, ('Exclusões: abordado por outra campanha há pelo menos ' || (t->>'outra_campanha_dias_min') || ' dias.')); END IF;
    ex := ex || jsonb_build_object('redes_palavras', rx_prosp_lista(ex->'redes_palavras', 50, 60), 'concorrentes', rx_prosp_lista(ex->'concorrentes', 100, 120));
    en := c->'entrega';
    IF jsonb_typeof(en->'dias') <> 'array' OR jsonb_array_length(en->'dias') = 0
       OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(en->'dias') d WHERE NOT (t->'dias') ? d) THEN
      e := array_append(e, 'Entrega: só dias úteis (seg a sex).');
    END IF;
    IF jsonb_typeof(en->'janelas') <> 'array' OR jsonb_array_length(en->'janelas') = 0 THEN e := array_append(e, 'Entrega: pelo menos uma janela de horário.');
    ELSE
      FOR j IN SELECT value FROM jsonb_array_elements(en->'janelas') LOOP
        IF jsonb_typeof(j) <> 'array' OR (j->>0) !~ '^\d{2}:\d{2}$' OR (j->>1) !~ '^\d{2}:\d{2}$' OR (j->>0) >= (j->>1)
           OR (j->>0) < lpad((t->>'janela_inicio'), 2, '0') || ':00' OR (j->>1) > lpad((t->>'janela_fim'), 2, '0') || ':00' THEN
          e := array_append(e, ('Entrega: janelas dentro de ' || (t->>'janela_inicio') || 'h–' || (t->>'janela_fim') || 'h, no formato 09:00–11:30.')); EXIT;
        END IF;
      END LOOP;
    END IF;
    IF COALESCE(en->>'fuso', '') NOT IN ('America/Sao_Paulo', 'America/Manaus', 'America/Cuiaba', 'America/Campo_Grande', 'America/Porto_Velho',
        'America/Boa_Vista', 'America/Rio_Branco', 'America/Belem', 'America/Fortaleza', 'America/Recife', 'America/Bahia', 'America/Maceio', 'America/Araguaina', 'America/Noronha') THEN
      e := array_append(e, 'Entrega: fuso do Brasil.');
    END IF;
    v := rx_prosp_num(en->'lote'); IF v IS NULL OR v < 1 OR v > (t->>'lote_max')::int THEN e := array_append(e, ('Entrega: lote de 1 a ' || (t->>'lote_max') || '.')); END IF;
    v := rx_prosp_num(en->'pausa_min_s'); v2 := rx_prosp_num(en->'pausa_max_s');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'pausa_min_s')::int OR v2 < v OR v2 > 3600 THEN e := array_append(e, ('Entrega: pausa sorteada de ' || (t->>'pausa_min_s') || ' s a 1 hora.')); END IF;
    v := rx_prosp_num(en->'teto_dia'); IF v IS NULL OR v < 1 OR v > (t->>'teto_numero_dia')::int THEN e := array_append(e, ('Entrega: teto do conjunto de 1 a ' || (t->>'teto_numero_dia') || ' (o do número vale por cima).')); END IF;
    IF COALESCE(en->>'ordem', '') NOT IN ('pontuacao', 'sorteio') THEN e := array_append(e, 'Entrega: ordem = pontuação ou sorteio.'); END IF;
    v := rx_prosp_num(en->'tentativas'); IF v IS NULL OR v < 0 OR v > (t->>'tentativas_max')::int THEN e := array_append(e, ('Entrega: de 0 a ' || (t->>'tentativas_max') || ' tentativas.')); END IF;
    fq := c->'frequencia';
    v := rx_prosp_num(fq->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'frequencia_max')::int THEN e := array_append(e, ('Frequência: de 1 a ' || (t->>'frequencia_max') || ' mensagens por lead.')); END IF;
    v := rx_prosp_num(fq->'intervalo_dias_uteis'); IF v IS NULL OR v < (t->>'intervalo_lead_dias_uteis')::int THEN e := array_append(e, ('Frequência: pelo menos ' || (t->>'intervalo_lead_dias_uteis') || ' dias úteis entre mensagens ao mesmo lead.')); END IF;
    v := rx_prosp_num(c->'aprendizado_min'); IF v IS NULL OR v NOT BETWEEN 30 AND 2000 THEN e := array_append(e, 'Fase de aprendizado: de 30 a 2.000 envios por anúncio.'); END IF;
    c := c || jsonb_build_object('busca', b, 'exclusoes', ex);

  ELSE -- anúncio (revisão automática)
    v := rx_prosp_num(c->'tamanho_max'); IF v IS NULL OR v < 100 OR v > (t->>'mensagem_max')::int THEN e := array_append(e, ('Tamanho máximo de 100 a ' || (t->>'mensagem_max') || ' letras.')); v := (t->>'mensagem_max')::int; END IF;
    IF btrim(COALESCE(c->>'texto_saida', '')) !~ '\mSAIR\M' THEN e := array_append(e, 'O texto de saída precisa ter a palavra SAIR (não dá para tirar).'); END IF;
    IF length(btrim(COALESCE(c->>'texto_confirmacao', ''))) NOT BETWEEN 10 AND 300 THEN e := array_append(e, 'Confirmação do descadastro: de 10 a 300 letras.'); END IF;
    s := rx_prosp_revisar_texto(c->>'abordagem', c->>'texto_saida', v::int, c->'palavras_proibidas');
    IF s <> '' THEN e := array_append(e, ('Abordagem recusada: ' || s || '.')); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ 'assistente virtual' THEN e := array_append(e, 'Abordagem recusada: precisa dizer que é a assistente virtual.'); END IF;
    -- Política v10 (seção 3.1): a primeira mensagem diz de onde veio o contato.
    IF lower(COALESCE(c->>'abordagem', '')) !~ '(google|maps)' THEN e := array_append(e, 'Abordagem recusada: precisa dizer de onde veio o contato (ex.: "vi no Google Maps").'); END IF;
    marca := btrim(COALESCE(p_campanha->>'marca', ''));
    IF COALESCE(c->>'abordagem', '') !~ '\{marca\}' AND (marca = '' OR position(lower(marca) IN lower(COALESCE(c->>'abordagem', ''))) = 0) THEN
      e := array_append(e, 'Abordagem recusada: precisa ter a marca ({marca} ou o nome dela).');
    END IF;
    IF jsonb_typeof(c->'followups') <> 'array' OR jsonb_array_length(c->'followups') > (t->>'followups_max')::int THEN
      e := array_append(e, ('No máximo ' || (t->>'followups_max') || ' follow-ups.'));
    ELSE
      i := 0;
      FOR f IN SELECT value FROM jsonb_array_elements(c->'followups') LOOP
        i := i + 1;
        v2 := rx_prosp_num(f->'dias_uteis');
        IF v2 IS NULL OR v2 < (t->>'intervalo_lead_dias_uteis')::int OR v2 > 30 THEN e := array_append(e, ('Follow-up ' || i || ': de ' || (t->>'intervalo_lead_dias_uteis') || ' a 30 dias úteis.')); END IF;
        s := rx_prosp_revisar_texto(f->>'texto', c->>'texto_saida', v::int, c->'palavras_proibidas');
        IF s <> '' THEN e := array_append(e, ('Follow-up ' || i || ' recusado: ' || s || '.')); END IF;
      END LOOP;
    END IF;
    IF COALESCE(c->>'prompt_proprio', '') <> '' AND length(c->>'prompt_proprio') NOT BETWEEN 50 AND 8000 THEN e := array_append(e, 'Prompt próprio: de 50 a 8.000 letras (ou vazio para usar o da campanha).'); END IF;
    c := c || jsonb_build_object('palavras_proibidas', rx_prosp_lista(c->'palavras_proibidas', 50, 60));
  END IF;
  RETURN jsonb_build_object('erros', to_jsonb(e), 'config', c);
END $$;

-- Resumo HMAC de um telefone (só dígitos) para o "não contatar" (DEC-073).
CREATE OR REPLACE FUNCTION rx_prosp_tel_resumo(p_tel text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT encode(hmac(regexp_replace(COALESCE(p_tel, ''), '\D', '', 'g'), (SELECT valor FROM config_segredos WHERE nome = 'prosp_hmac'), 'sha256'), 'hex');
$$;

-- Aviso da prospecção para o Telegram (fila; quem manda é o 54). Só códigos.
CREATE OR REPLACE FUNCTION rx_prosp_aviso(p_texto text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO prosp_avisos (texto) VALUES (left(COALESCE(p_texto, ''), 900));
$$;

-- ============================================================ workflow 54: números de WhatsApp

-- Endereço do webhook de respostas (workflow 52, PR 2). O mesmo para todos os números; o segredo é de cada um.
CREATE OR REPLACE FUNCTION rx_prosp_webhook_url() RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT 'https://rxsync-n8n-e38038-187-127-49-110.sslip.io/webhook/prospeccao-whatsapp';
$$;

-- O 54 pega um pedido da Central. Vale uma vez só, por 2 minutos. Confere de novo o prefixo e que a instância não é de
-- nenhuma clínica (cadastro.instancia_evolution). O segredo do webhook só vai em "criar" e "webhook".
CREATE OR REPLACE FUNCTION rx_prosp_numero_pedido_pegar(p_id bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p prosp_numeros_pedidos; n prosp_numeros;
BEGIN
  UPDATE prosp_numeros_pedidos SET pego_em = now()
   WHERE id = p_id AND pego_em IS NULL AND feito_em IS NULL AND criado_em > now() - interval '2 minutes'
  RETURNING * INTO p;
  IF p.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'motivo', 'pedido não encontrado, vencido ou já usado'); END IF;
  SELECT * INTO n FROM prosp_numeros WHERE id = p.numero_id;
  IF n.instancia IS NULL OR n.instancia !~ '^prospec-[a-z0-9-]{2,30}$'
     OR EXISTS (SELECT 1 FROM cadastro WHERE lower(btrim(instancia_evolution)) = n.instancia) THEN
    UPDATE prosp_numeros_pedidos SET feito_em = now(), ok = false, resumo = 'recusado: instância fora da prospecção', segredo = NULL WHERE id = p.id;
    RETURN jsonb_build_object('ok', false, 'motivo', 'instância fora da prospecção');
  END IF;
  IF n.situacao = 'apagado' AND p.acao <> 'situacao' THEN
    UPDATE prosp_numeros_pedidos SET feito_em = now(), ok = false, resumo = 'recusado: número apagado', segredo = NULL WHERE id = p.id;
    RETURN jsonb_build_object('ok', false, 'motivo', 'número apagado');
  END IF;
  RETURN jsonb_build_object('ok', true, 'pedido_id', p.id, 'acao', p.acao, 'instancia', n.instancia,
    'webhook_url', CASE WHEN p.acao IN ('criar', 'webhook') THEN rx_prosp_webhook_url() ELSE '' END,
    'segredo', CASE WHEN p.acao IN ('criar', 'webhook') THEN COALESCE(p.segredo, '') ELSE '' END);
END $$;

-- Situação do número a partir do estado da Evolution.
CREATE OR REPLACE FUNCTION rx_prosp_situacao_de(p_estado text, p_atual text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE lower(COALESCE(p_estado, ''))
    WHEN 'open' THEN 'conectado' WHEN 'connecting' THEN 'aguardando_qr' WHEN 'close' THEN
      CASE WHEN p_atual = 'banido' THEN 'banido' WHEN p_atual IN ('novo', 'aguardando_qr') THEN 'aguardando_qr' ELSE 'desconectado' END
    ELSE p_atual END;
$$;

-- Muda a situação de um número e faz o que vem junto: primeira conexão começa o aquecimento; queda pausa TUDO o que usa
-- o número (conjuntos ativos) e avisa no Telegram (regra fixa "número caiu"). Devolve a situação nova.
CREATE OR REPLACE FUNCTION rx_prosp_numero_mudar(p_numero int, p_situacao text, p_estado text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE n prosp_numeros; v_pausados int := 0;
BEGIN
  SELECT * INTO n FROM prosp_numeros WHERE id = p_numero FOR UPDATE;
  IF n.id IS NULL THEN RETURN ''; END IF;
  UPDATE prosp_numeros SET estado_evolution = left(COALESCE(p_estado, estado_evolution), 30), verificado_em = now() WHERE id = n.id;
  IF p_situacao IS NULL OR p_situacao = '' OR p_situacao = n.situacao THEN RETURN n.situacao; END IF;
  UPDATE prosp_numeros SET situacao = p_situacao, situacao_desde = now(),
    -- aquecimento: começa na primeira conexão; recomeça se ficou fora mais que o prazo da trava
    aquecimento_inicio = CASE WHEN p_situacao = 'conectado' AND (aquecimento_inicio IS NULL
                                OR (n.situacao IN ('desconectado', 'banido') AND n.situacao_desde < now() - make_interval(days => (rx_prosp_travas()->>'aquecimento_recomeca_dias')::int)))
                              THEN rx_central_hoje() ELSE aquecimento_inicio END,
    ligado = CASE WHEN p_situacao <> 'conectado' THEN false ELSE ligado END,
    apagado_em = CASE WHEN p_situacao = 'apagado' THEN now() ELSE apagado_em END
  WHERE id = n.id;
  IF n.situacao = 'conectado' AND p_situacao <> 'conectado' THEN
    WITH x AS (UPDATE prosp_conjuntos SET situacao = 'pausado', pausa_motivo = 'número ' || n.instancia || ' ' || p_situacao, atualizado_em = now()
                WHERE numero_id = n.id AND situacao = 'ativo' RETURNING id)
    SELECT count(*) INTO v_pausados FROM x;
    INSERT INTO prosp_regras_disparos (regra_id, alvo_id, acao)
    SELECT id, n.instancia, 'pausou ' || v_pausados || ' conjunto(s)' FROM prosp_regras WHERE codigo = 'fixa_numero_caiu';
    PERFORM rx_prosp_aviso('📵 Prospecção: o número ' || n.instancia || ' ficou ' || replace(p_situacao, '_', ' ') || '. '
      || v_pausados || ' conjunto(s) pausado(s) sozinho(s). Veja na Central › Números de WhatsApp.');
  ELSIF p_situacao = 'conectado' THEN
    PERFORM rx_prosp_aviso('📱 Prospecção: o número ' || n.instancia || ' está conectado. Ele começa pausado; ligue na Central quando quiser.');
  END IF;
  RETURN p_situacao;
END $$;

-- Resultado do 54 para um pedido. NUNCA recebe o QR (ele só vai para a tela). O token da instância vai para a tabela de
-- segredos; o segredo do webhook vira só o resumo SHA-256.
CREATE OR REPLACE FUNCTION rx_prosp_numero_pedido_resultado(p_id bigint, p_ok boolean, p_estado text, p_token text, p_resumo text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p prosp_numeros_pedidos; v_sit text; n prosp_numeros;
BEGIN
  SELECT * INTO p FROM prosp_numeros_pedidos WHERE id = p_id AND feito_em IS NULL FOR UPDATE;
  IF p.id IS NULL THEN RETURN jsonb_build_object('ok', false); END IF;
  SELECT * INTO n FROM prosp_numeros WHERE id = p.numero_id;
  IF COALESCE(p_ok, false) THEN
    IF p.acao IN ('criar', 'webhook') AND COALESCE(p.segredo, '') <> '' THEN
      INSERT INTO prosp_numeros_segredos (numero_id, webhook_segredo_hash) VALUES (p.numero_id, rx_central_sha(p.segredo))
      ON CONFLICT (numero_id) DO UPDATE SET webhook_segredo_hash = EXCLUDED.webhook_segredo_hash, atualizado_em = now();
    END IF;
    IF p.acao = 'criar' AND COALESCE(p_token, '') ~ '^[A-Za-z0-9_-]{8,200}$' THEN
      INSERT INTO prosp_numeros_segredos (numero_id, token) VALUES (p.numero_id, p_token)
      ON CONFLICT (numero_id) DO UPDATE SET token = EXCLUDED.token, atualizado_em = now();
      UPDATE prosp_numeros SET token_aceito = NULL, token_testado_em = NULL WHERE id = p.numero_id;
    END IF;
    v_sit := CASE p.acao WHEN 'apagar' THEN 'apagado' WHEN 'desconectar' THEN 'desconectado'
                         WHEN 'criar' THEN 'aguardando_qr' ELSE rx_prosp_situacao_de(p_estado, n.situacao) END;
    IF p.acao = 'apagar' THEN DELETE FROM prosp_numeros_segredos WHERE numero_id = p.numero_id; END IF;
    PERFORM rx_prosp_numero_mudar(p.numero_id, v_sit, NULLIF(p_estado, ''));
  END IF;
  UPDATE prosp_numeros_pedidos SET feito_em = now(), ok = COALESCE(p_ok, false), resumo = left(COALESCE(p_resumo, ''), 200), segredo = NULL WHERE id = p.id;
  RETURN jsonb_build_object('ok', COALESCE(p_ok, false), 'situacao', COALESCE(v_sit, n.situacao));
END $$;

-- Quem o 54 vigia a cada 5 minutos: os números que existem na Evolution (nem "novo", nem apagado).
CREATE OR REPLACE FUNCTION rx_prosp_numeros_vigiar() RETURNS TABLE (numero_id int, instancia text) LANGUAGE sql STABLE AS $$
  SELECT id, instancia FROM prosp_numeros WHERE situacao NOT IN ('novo', 'apagado') AND instancia ~ '^prospec-[a-z0-9-]{2,30}$' ORDER BY id;
$$;

-- Estado de cada número (lista [{numero_id, estado}]) que o 54 trouxe da Evolution.
CREATE OR REPLACE FUNCTION rx_prosp_numeros_estado(p_lista jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE x jsonb; n prosp_numeros; k int := 0;
BEGIN
  FOR x IN SELECT value FROM jsonb_array_elements(COALESCE(p_lista, '[]'::jsonb)) LOOP
    SELECT * INTO n FROM prosp_numeros WHERE id = NULLIF(x->>'numero_id', '')::int;
    CONTINUE WHEN n.id IS NULL OR n.situacao IN ('novo', 'apagado');
    PERFORM rx_prosp_numero_mudar(n.id, rx_prosp_situacao_de(x->>'estado', n.situacao), x->>'estado');
    k := k + 1;
  END LOOP;
  RETURN k;
END $$;

-- Números conectados com token ainda não testado: o 54 lê a situação usando o token DA PRÓPRIA instância (no lugar da
-- chave geral) para saber se a Evolution instalada aceita o token no envio (decisão do Jean: confirmar antes do PR 2).
CREATE OR REPLACE FUNCTION rx_prosp_tokens_testar() RETURNS TABLE (numero_id int, instancia text, token text) LANGUAGE sql STABLE AS $$
  SELECT n.id, n.instancia, s.token FROM prosp_numeros n JOIN prosp_numeros_segredos s ON s.numero_id = n.id
   WHERE n.situacao = 'conectado' AND n.token_aceito IS NULL AND s.token <> '' AND n.instancia ~ '^prospec-[a-z0-9-]{2,30}$' ORDER BY n.id;
$$;

CREATE OR REPLACE FUNCTION rx_prosp_tokens_resultado(p_lista jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE x jsonb; k int := 0; n prosp_numeros;
BEGIN
  FOR x IN SELECT value FROM jsonb_array_elements(COALESCE(p_lista, '[]'::jsonb)) LOOP
    UPDATE prosp_numeros SET token_aceito = (x->>'ok')::boolean, token_testado_em = now()
     WHERE id = NULLIF(x->>'numero_id', '')::int AND token_aceito IS NULL RETURNING * INTO n;
    IF n.id IS NOT NULL THEN
      k := k + 1;
      PERFORM rx_prosp_aviso(CASE WHEN n.token_aceito THEN '✅ Prospecção: a Evolution aceitou o token da instância ' || n.instancia || ' (o envio do PR 2 pode usar o token).'
        ELSE '⚠️ Prospecção: a Evolution RECUSOU o token da instância ' || n.instancia || '. Antes do PR 2: usar a alternativa (o 54 envia).' END);
    END IF;
  END LOOP;
  RETURN k;
END $$;

-- Avisos a mandar (até 10 por vez; 5 tentativas no máximo) e o resultado do envio.
CREATE OR REPLACE FUNCTION rx_prosp_avisos_pegar() RETURNS TABLE (id bigint, texto text) LANGUAGE sql AS $$
  UPDATE prosp_avisos a SET tentativas = a.tentativas + 1
   WHERE a.id IN (SELECT b.id FROM prosp_avisos b WHERE b.enviado_em IS NULL AND b.tentativas < 5 ORDER BY b.id LIMIT 10)
  RETURNING a.id, a.texto;
$$;
CREATE OR REPLACE FUNCTION rx_prosp_avisos_enviados(p_lista jsonb) RETURNS int LANGUAGE sql AS $$
  WITH x AS (UPDATE prosp_avisos SET enviado_em = now()
              WHERE id IN (SELECT (e->>'id')::bigint FROM jsonb_array_elements(COALESCE(p_lista, '[]'::jsonb)) e WHERE (e->>'ok')::boolean)
             RETURNING 1)
  SELECT count(*)::int FROM x;
$$;

-- ============================================================ Central › Marketing (DEC-078)

CREATE SEQUENCE IF NOT EXISTS prosp_seq_numero;

-- Resposta padrão da Central (a página só recebe "resposta"; "telegram" vai só para o chat do Jean, pelo 04).
CREATE OR REPLACE FUNCTION rx_prosp_resp(p_ok boolean, p_extra jsonb, p_telegram text DEFAULT '') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('resposta', jsonb_build_object('ok', p_ok) || COALESCE(p_extra, '{}'::jsonb), 'telegram', COALESCE(p_telegram, ''));
$$;

-- Teto de hoje de um número: o aquecimento (10, 20, 30 e 40 por semana desde a primeira conexão) e, por cima, o teto
-- próprio, nunca acima da trava (40).
CREATE OR REPLACE FUNCTION rx_prosp_teto_numero(n prosp_numeros) RETURNS int LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN n.aquecimento_inicio IS NULL THEN 0 ELSE LEAST(
    (rx_prosp_travas()->'aquecimento'->>LEAST(3, GREATEST(0, (rx_central_hoje() - n.aquecimento_inicio) / 7)))::int,
    COALESCE(n.teto_dia, 40), (rx_prosp_travas()->>'teto_numero_dia')::int) END;
$$;

-- Uma camada (campanha, conjunto ou anúncio) como jsonb, ou NULL.
CREATE OR REPLACE FUNCTION rx_prosp_obj(p_tipo text, p_id text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE p_tipo
    WHEN 'campanha' THEN (SELECT jsonb_build_object('tipo', 'campanha', 'id', id, 'nome', nome, 'situacao', situacao, 'versao', versao, 'pai', '') FROM prosp_campanhas WHERE id = p_id)
    WHEN 'conjunto' THEN (SELECT jsonb_build_object('tipo', 'conjunto', 'id', id, 'nome', nome, 'situacao', situacao, 'versao', versao, 'pai', campanha_id, 'numero_id', numero_id, 'pausa_motivo', pausa_motivo) FROM prosp_conjuntos WHERE id = p_id)
    WHEN 'anuncio'  THEN (SELECT jsonb_build_object('tipo', 'anuncio', 'id', id, 'nome', nome, 'situacao', situacao, 'versao', versao, 'pai', conjunto_id, 'pausa_motivo', pausa_motivo) FROM prosp_anuncios WHERE id = p_id)
  END;
$$;

CREATE OR REPLACE FUNCTION rx_prosp_config(p_tipo text, p_id text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT v.config FROM prosp_versoes v WHERE v.tipo = p_tipo AND v.objeto_id = p_id
   AND v.versao = (rx_prosp_obj(p_tipo, p_id)->>'versao')::int;
$$;

-- Diferença campo a campo entre duas configurações (dois níveis), para o antes/depois do histórico.
CREATE OR REPLACE FUNCTION rx_prosp_diferenca(a jsonb, b jsonb) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  WITH campos AS (
    SELECT k, COALESCE(a, '{}') -> k AS va, COALESCE(b, '{}') -> k AS vb FROM (SELECT jsonb_object_keys(COALESCE(a, '{}') || COALESCE(b, '{}')) AS k) t),
  planos AS (
    SELECT k || '.' || k2 AS campo, va -> k2 AS antes, vb -> k2 AS depois FROM campos,
      LATERAL (SELECT jsonb_object_keys(COALESCE(CASE WHEN jsonb_typeof(va) = 'object' THEN va END, '{}') || COALESCE(CASE WHEN jsonb_typeof(vb) = 'object' THEN vb END, '{}')) AS k2) x
     WHERE jsonb_typeof(va) = 'object' OR jsonb_typeof(vb) = 'object'
    UNION ALL
    SELECT k, va, vb FROM campos WHERE NOT (jsonb_typeof(va) = 'object' OR jsonb_typeof(vb) = 'object'))
  SELECT COALESCE(jsonb_agg(jsonb_build_array(campo, COALESCE(antes, 'null'::jsonb), COALESCE(depois, 'null'::jsonb)) ORDER BY campo), '[]'::jsonb)
  FROM planos WHERE antes IS DISTINCT FROM depois;
$$;

-- Nome que se digita no nível 3 de cada ação da prospecção (campanha, conjunto, anúncio, instância ou a chave do disparo).
CREATE OR REPLACE FUNCTION rx_prosp_nome_nivel3(p_acao text, d jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN p_acao = 'ligar_chave_prosp_disparo' THEN 'Disparo de prospecção'
    WHEN p_acao IN ('prosp_numero_apagar') THEN (SELECT instancia FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END)
    WHEN p_acao = 'prosp_conjunto_salvar' THEN rx_prosp_obj('conjunto', d->>'id')->>'nome'
    WHEN p_acao IN ('prosp_ligar', 'prosp_encerrar') AND d->>'tipo' = 'numero' THEN (SELECT instancia FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END)
    WHEN p_acao IN ('prosp_ligar', 'prosp_encerrar') THEN rx_prosp_obj(d->>'tipo', d->>'id')->>'nome'
  END;
$$;

-- Ações da prospecção que só chegam com o motor (PR 2). Já estão no Porteiro do 04 para o PR 2 não mexer no 04.
CREATE OR REPLACE FUNCTION rx_prosp_acoes_motor() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['prosp_leads', 'prosp_lead', 'prosp_relatorio', 'prosp_buscas', 'prosp_buscar_agora', 'prosp_lead_aprovar', 'prosp_leads_aprovar_todos',
               'prosp_lead_marcar', 'prosp_lead_nao_contatar', 'prosp_lead_assumir', 'prosp_lead_devolver', 'prosp_exportar'];
$$;

-- Salvar uma camada: confere (rx_prosp_validar), cria ou grava a versão N+1. Nunca edita uma versão.
CREATE OR REPLACE FUNCTION rx_prosp_salvar(p_tipo text, d jsonb, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_id text := btrim(COALESCE(d->>'id', '')); v_nome text := btrim(COALESCE(d->>'nome', '')); o jsonb; v jsonb; v_cfg jsonb; v_antes jsonb;
  v_pai text; v_camp jsonb; v_num int; v_versao int; v_prompt text;
BEGIN
  IF length(v_nome) NOT BETWEEN 3 AND 80 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Nome: de 3 a 80 letras.'); END IF;
  IF v_id <> '' THEN
    o := rx_prosp_obj(p_tipo, v_id);
    IF o IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Não encontrei ' || v_id || '.'); END IF;
    IF o->>'situacao' = 'encerrada' OR o->>'situacao' = 'encerrado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', v_id || ' está encerrado: duplique para usar de novo.'); END IF;
    v_pai := o->>'pai';
  ELSE
    v_pai := btrim(COALESCE(d->>CASE p_tipo WHEN 'conjunto' THEN 'campanha_id' WHEN 'anuncio' THEN 'conjunto_id' ELSE 'x' END, ''));
  END IF;
  IF p_tipo = 'conjunto' THEN
    IF rx_prosp_obj('campanha', v_pai) IS NULL OR rx_prosp_obj('campanha', v_pai)->>'situacao' = 'encerrada' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Campanha não encontrada ou encerrada.'); END IF;
    IF COALESCE(d->>'numero_id', '') <> '' THEN
      SELECT id INTO v_num FROM prosp_numeros WHERE id = CASE WHEN d->>'numero_id' ~ '^\d{1,9}$' THEN (d->>'numero_id')::int END AND situacao <> 'apagado';
      IF v_num IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Número de WhatsApp não encontrado (ou apagado).'); END IF;
    END IF;
  ELSIF p_tipo = 'anuncio' THEN
    IF rx_prosp_obj('conjunto', v_pai) IS NULL OR rx_prosp_obj('conjunto', v_pai)->>'situacao' = 'encerrado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Conjunto não encontrado ou encerrado.'); END IF;
    v_camp := rx_prosp_config('campanha', rx_prosp_obj('conjunto', v_pai)->>'pai');
  END IF;
  v := rx_prosp_validar(p_tipo, d->'config', v_camp);
  IF jsonb_array_length(v->'erros') > 0 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Confira: ' || (SELECT string_agg(x, ' ') FROM jsonb_array_elements_text(v->'erros') x), 'erros', v->'erros');
  END IF;
  v_cfg := v->'config';
  IF p_tipo = 'anuncio' AND COALESCE(v_cfg->>'prompt_proprio', '') <> '' THEN
    v_prompt := v_cfg->>'prompt_proprio';
    INSERT INTO prosp_prompts (sha, texto) VALUES (rx_central_sha(v_prompt), v_prompt) ON CONFLICT (sha) DO NOTHING;
  END IF;
  IF v_id = '' THEN
    v_id := CASE p_tipo WHEN 'campanha' THEN 'CMP-' || lpad(nextval('prosp_seq_campanha')::text, 4, '0')
                        WHEN 'conjunto' THEN 'CJ-' || lpad(nextval('prosp_seq_conjunto')::text, 4, '0')
                        ELSE 'AN-' || lpad(nextval('prosp_seq_anuncio')::text, 4, '0') END;
    IF p_tipo = 'campanha' THEN INSERT INTO prosp_campanhas (id, nome) VALUES (v_id, v_nome);
    ELSIF p_tipo = 'conjunto' THEN INSERT INTO prosp_conjuntos (id, campanha_id, nome, numero_id) VALUES (v_id, v_pai, v_nome, v_num);
    ELSE INSERT INTO prosp_anuncios (id, conjunto_id, nome) VALUES (v_id, v_pai, v_nome); END IF;
    v_versao := 1;
  ELSE
    v_antes := rx_prosp_config(p_tipo, v_id);
    IF v_antes = v_cfg AND o->>'nome' = v_nome AND (p_tipo <> 'conjunto' OR (o->>'numero_id')::int IS NOT DISTINCT FROM v_num) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Nada mudou.');
    END IF;
    v_versao := (o->>'versao')::int + 1;
    IF p_tipo = 'campanha' THEN UPDATE prosp_campanhas SET nome = v_nome, versao = v_versao, atualizada_em = now() WHERE id = v_id;
    ELSIF p_tipo = 'conjunto' THEN UPDATE prosp_conjuntos SET nome = v_nome, versao = v_versao, numero_id = v_num, atualizado_em = now() WHERE id = v_id;
    ELSE UPDATE prosp_anuncios SET nome = v_nome, versao = v_versao, atualizado_em = now() WHERE id = v_id; END IF;
  END IF;
  INSERT INTO prosp_versoes (tipo, objeto_id, versao, config, motivo, criada_por)
  VALUES (p_tipo, v_id, v_versao, v_cfg, left(btrim(COALESCE(d->>'motivo', '')), 300), left(COALESCE(p_nav, ''), 80));
  RETURN jsonb_build_object('ok', true, 'id', v_id, 'versao', v_versao, 'mudancas', rx_prosp_diferenca(v_antes, v_cfg));
END $$;

-- Duplicar uma camada (a cópia nasce em rascunho, sem leads). A campanha leva os conjuntos e anúncios junto.
CREATE OR REPLACE FUNCTION rx_prosp_duplicar(p_tipo text, p_id text, p_pai text, p_nav text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE o jsonb := rx_prosp_obj(p_tipo, p_id); v_novo text; v_filho record;
BEGIN
  IF o IS NULL THEN RETURN NULL; END IF;
  v_novo := CASE p_tipo WHEN 'campanha' THEN 'CMP-' || lpad(nextval('prosp_seq_campanha')::text, 4, '0')
                        WHEN 'conjunto' THEN 'CJ-' || lpad(nextval('prosp_seq_conjunto')::text, 4, '0')
                        ELSE 'AN-' || lpad(nextval('prosp_seq_anuncio')::text, 4, '0') END;
  IF p_tipo = 'campanha' THEN INSERT INTO prosp_campanhas (id, nome, duplicada_de) VALUES (v_novo, left(o->>'nome' || ' (cópia)', 80), p_id);
  ELSIF p_tipo = 'conjunto' THEN INSERT INTO prosp_conjuntos (id, campanha_id, nome, numero_id, duplicado_de) VALUES (v_novo, COALESCE(p_pai, o->>'pai'), left(o->>'nome' || CASE WHEN p_pai IS NULL THEN ' (cópia)' ELSE '' END, 80), (o->>'numero_id')::int, p_id);
  ELSE INSERT INTO prosp_anuncios (id, conjunto_id, nome, duplicado_de) VALUES (v_novo, COALESCE(p_pai, o->>'pai'), left(o->>'nome' || CASE WHEN p_pai IS NULL THEN ' (cópia)' ELSE '' END, 80), p_id); END IF;
  INSERT INTO prosp_versoes (tipo, objeto_id, versao, config, motivo, criada_por)
  VALUES (p_tipo, v_novo, 1, rx_prosp_config(p_tipo, p_id), 'cópia de ' || p_id || ' (versão ' || (o->>'versao') || ')', left(COALESCE(p_nav, ''), 80));
  IF p_tipo = 'campanha' THEN
    FOR v_filho IN SELECT id FROM prosp_conjuntos WHERE campanha_id = p_id AND situacao <> 'encerrado' ORDER BY id LOOP PERFORM rx_prosp_duplicar('conjunto', v_filho.id, v_novo, p_nav); END LOOP;
  ELSIF p_tipo = 'conjunto' THEN
    FOR v_filho IN SELECT id FROM prosp_anuncios WHERE conjunto_id = p_id AND situacao <> 'encerrado' ORDER BY id LOOP PERFORM rx_prosp_duplicar('anuncio', v_filho.id, v_novo, p_nav); END LOOP;
  END IF;
  RETURN v_novo;
END $$;

-- Pedido ao 54 (fila). No máximo 30 por hora por número e 1 a cada 5 segundos (o QR se renova sozinho na página).
CREATE OR REPLACE FUNCTION rx_prosp_pedir(p_numero int, p_acao text, p_sessao bigint) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v_id bigint;
BEGIN
  IF (SELECT count(*) FROM prosp_numeros_pedidos WHERE numero_id = p_numero AND criado_em > now() - interval '1 hour') >= 30
     OR EXISTS (SELECT 1 FROM prosp_numeros_pedidos WHERE numero_id = p_numero AND criado_em > now() - interval '5 seconds') THEN
    RAISE EXCEPTION 'Muitos pedidos seguidos para este número. Espere um pouco.';
  END IF;
  INSERT INTO prosp_numeros_pedidos (numero_id, acao, segredo, sessao_id)
  VALUES (p_numero, p_acao, CASE WHEN p_acao IN ('criar', 'webhook') THEN rx_central_sorteio(24) END, p_sessao)
  RETURNING id INTO v_id;
  RETURN v_id;
END $$;

-- Telas e edições da prospecção na Central. Chamada só pela rx_central, depois da sessão e do nível de confirmação.
-- Chaves: tela_prospeccao (telas), editar_prospeccao (campanhas, conjuntos, anúncios, regras, custos, anotações,
-- relatórios) e editar_numeros_prospeccao (números). Nunca devolve token, segredo, telefone ou QR (o QR vem do 54,
-- direto na resposta do 04). A Central NUNCA lista instâncias da Evolution: só as linhas de prosp_numeros ("prospec-…").
CREATE OR REPLACE FUNCTION rx_central_prosp(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  TELAS CONSTANT text[] := ARRAY['prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead', 'prosp_relatorio', 'prosp_buscas'];
  v_chave text; r jsonb; o jsonb; n prosp_numeros; v_id text; v_tipo text := COALESCE(d->>'tipo', ''); v_valor text := upper(COALESCE(d->>'valor', ''));
  v_ped bigint; v_txt text; v_num int; v_cont int; x jsonb; v_reg prosp_regras; t jsonb := rx_prosp_travas();
BEGIN
  v_chave := CASE WHEN p_acao = ANY (TELAS) THEN 'tela_prospeccao'
                  WHEN p_acao LIKE 'prosp\_numero\_%' OR (p_acao = 'prosp_ligar' AND v_tipo = 'numero') THEN 'editar_numeros_prospeccao'
                  ELSE 'editar_prospeccao' END;
  IF rx_central_cfg('tela_prospeccao') <> 'SIM' THEN v_chave := 'tela_prospeccao'; END IF;
  IF rx_central_cfg(v_chave) <> 'SIM' THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('desligada', true, 'chave', v_chave, 'mensagem', 'Esta parte está desligada.'));
  END IF;
  IF p_acao = ANY (rx_prosp_acoes_motor()) THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Esta parte chega com o motor da prospecção (próximo pull request).'));
  END IF;
  IF p_acao IN ('prosp_ligar', 'prosp_encerrar', 'prosp_apagar_rascunho', 'prosp_duplicar', 'prosp_objeto', 'prosp_historico')
     AND v_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'numero') THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.'));
  END IF;
  IF v_tipo = 'numero' AND p_acao NOT IN ('prosp_ligar') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.')); END IF;

  -- ---------------------------------------------------------------- telas
  IF p_acao = 'prosp_inicio' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'campanhas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'situacao', c.situacao, 'versao', c.versao, 'atualizada_em', c.atualizada_em,
          'conjuntos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao, 'versao', j.versao, 'pausa_motivo', j.pausa_motivo,
              'numero', (SELECT jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'situacao', nn.situacao) FROM prosp_numeros nn WHERE nn.id = j.numero_id),
              'anuncios', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', a.id, 'nome', a.nome, 'situacao', a.situacao, 'versao', a.versao, 'pausa_motivo', a.pausa_motivo) ORDER BY a.id), '[]') FROM prosp_anuncios a WHERE a.conjunto_id = j.id))
            ORDER BY j.id), '[]') FROM prosp_conjuntos j WHERE j.campanha_id = c.id)) ORDER BY c.atualizada_em DESC), '[]') FROM prosp_campanhas c),
      'numeros', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'nome', nn.nome, 'situacao', nn.situacao, 'ligado', nn.ligado, 'teto_hoje', rx_prosp_teto_numero(nn)) ORDER BY nn.id), '[]') FROM prosp_numeros nn WHERE nn.situacao <> 'apagado'),
      'chaves', jsonb_build_object('prosp_busca', rx_central_cfg('prosp_busca'), 'prosp_ia', rx_central_cfg('prosp_ia'), 'prosp_disparo', rx_central_cfg('prosp_disparo'),
        'prosp_politica_v10', rx_central_cfg('prosp_politica_v10'), 'prosp_balanceamento', rx_central_cfg('prosp_balanceamento')),
      'nao_contatar', (SELECT count(*) FROM prosp_nao_contatar),
      'resultados', NULL, 'travas', t)));

  ELSIF p_acao = 'prosp_objeto' THEN
    IF COALESCE(d->>'id', '') = '' THEN
      RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', NULL, 'config', rx_prosp_padrao(v_tipo), 'versoes', '[]'::jsonb, 'travas', t)));
    END IF;
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', o, 'config', rx_prosp_config(v_tipo, d->>'id'), 'travas', t,
      'versoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('versao', versao, 'criada_em', criada_em, 'criada_por', criada_por, 'motivo', motivo) ORDER BY versao DESC), '[]')
                    FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id'))));

  ELSIF p_acao = 'prosp_historico' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    v_num := CASE WHEN COALESCE(d->>'versao', '') ~ '^\d{1,6}$' THEN (d->>'versao')::int ELSE (o->>'versao')::int END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('versao', v_num, 'mudancas', rx_prosp_diferenca(
      (SELECT config FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id' AND versao = v_num - 1),
      (SELECT config FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id' AND versao = v_num)))));

  ELSIF p_acao = 'prosp_numeros' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('travas', t,
      'numeros', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'nome', nn.nome, 'situacao', nn.situacao, 'desde', nn.situacao_desde,
          'ligado', nn.ligado, 'verificado_em', nn.verificado_em, 'aquecimento_inicio', nn.aquecimento_inicio, 'teto_dia', nn.teto_dia, 'teto_hoje', rx_prosp_teto_numero(nn),
          'token_aceito', nn.token_aceito, 'token_testado_em', nn.token_testado_em,
          'conjuntos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao) ORDER BY j.id), '[]') FROM prosp_conjuntos j WHERE j.numero_id = nn.id AND j.situacao <> 'encerrado'),
          'ultimo_pedido', (SELECT jsonb_build_object('acao', p.acao, 'criado_em', p.criado_em, 'ok', p.ok, 'resumo', p.resumo) FROM prosp_numeros_pedidos p WHERE p.numero_id = nn.id ORDER BY p.id DESC LIMIT 1))
        ORDER BY nn.situacao = 'apagado', nn.id), '[]') FROM prosp_numeros nn))));

  ELSIF p_acao = 'prosp_regras' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('regras', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', g.id, 'fixa', g.fixa, 'ligada', g.ligada,
      'nivel', g.nivel, 'alvo_id', g.alvo_id, 'metrica', g.metrica, 'operador', g.operador, 'valor', g.valor, 'depois_de', g.depois_de, 'janela_dias', g.janela_dias, 'acao', g.acao,
      'disparos_30d', (SELECT count(*) FROM prosp_regras_disparos x WHERE x.regra_id = g.id AND x.criado_em > now() - interval '30 days')) ORDER BY g.fixa DESC, g.id), '[]') FROM prosp_regras g))));

  -- ---------------------------------------------------------------- campanhas, conjuntos e anúncios
  ELSIF p_acao IN ('prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar') THEN
    v_tipo := split_part(p_acao, '_', 2);
    r := rx_prosp_salvar(v_tipo, d, p_nav);
    IF NOT (r->>'ok')::boolean THEN RETURN rx_prosp_resp(false, r - 'ok'); END IF;
    PERFORM rx_central_registrar('prosp_salvar', jsonb_build_object('tipo', v_tipo, 'id', r->>'id', 'versao', (r->>'versao')::int,
      'campos', (SELECT COALESCE(jsonb_agg(m->>0), '[]') FROM jsonb_array_elements(r->'mudancas') m)), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', r->>'id', 'versao', (r->>'versao')::int, 'mudancas', r->'mudancas', 'mensagem', 'Salvo (versão ' || (r->>'versao') || ').'),
      '✏️ Prospecção: ' || (r->>'id') || ' salvo (versão ' || (r->>'versao') || ').');

  ELSIF p_acao = 'prosp_duplicar' THEN
    v_id := rx_prosp_duplicar(v_tipo, d->>'id', NULL, p_nav);
    IF v_id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    PERFORM rx_central_registrar('prosp_duplicar', jsonb_build_object('tipo', v_tipo, 'de', d->>'id', 'para', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_id, 'mensagem', 'Cópia criada em rascunho: ' || v_id || '.'));

  ELSIF p_acao = 'prosp_ligar' THEN
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    IF v_tipo = 'numero' THEN
      SELECT * INTO n FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END FOR UPDATE;
      IF n.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Número não encontrado.')); END IF;
      IF v_valor = 'SIM' AND n.situacao <> 'conectado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Só dá para ligar um número conectado.')); END IF;
      UPDATE prosp_numeros SET ligado = (v_valor = 'SIM') WHERE id = n.id;
      PERFORM rx_central_registrar('prosp_ligar', jsonb_build_object('tipo', 'numero', 'id', n.instancia, 'antes', n.ligado, 'depois', v_valor = 'SIM'), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN n.ligado THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor),
        CASE WHEN v_valor = 'SIM' THEN '▶️' ELSE '⏸️' END || ' Prospecção: número ' || n.instancia || CASE WHEN v_valor = 'SIM' THEN ' ligado.' ELSE ' pausado.' END);
    END IF;
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    IF o->>'situacao' IN ('encerrada', 'encerrado') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Encerrado não volta: duplique para usar de novo.')); END IF;
    v_txt := CASE WHEN v_valor = 'NAO' THEN CASE WHEN o->>'situacao' IN ('ativa', 'ativo') THEN CASE v_tipo WHEN 'campanha' THEN 'pausada' ELSE 'pausado' END ELSE o->>'situacao' END
                  ELSE CASE v_tipo WHEN 'campanha' THEN 'ativa' ELSE 'ativo' END END;
    IF v_txt = o->>'situacao' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Já está ' || v_txt || '.')); END IF;
    IF v_tipo = 'conjunto' AND v_valor = 'SIM' AND rx_prosp_obj('campanha', o->>'pai')->>'situacao' = 'encerrada' THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A campanha está encerrada.'));
    END IF;
    IF v_tipo = 'campanha' THEN UPDATE prosp_campanhas SET situacao = v_txt, atualizada_em = now() WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN UPDATE prosp_conjuntos SET situacao = v_txt, pausa_motivo = '', atualizado_em = now() WHERE id = o->>'id';
    ELSE UPDATE prosp_anuncios SET situacao = v_txt, pausa_motivo = '', atualizado_em = now() WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_ligar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id', 'antes', o->>'situacao', 'depois', v_txt), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', o->>'situacao', 'depois', v_txt),
      CASE WHEN v_valor = 'SIM' THEN '▶️' ELSE '⏸️' END || ' Prospecção: ' || (o->>'id') || ' ' || v_txt || '.');

  ELSIF p_acao = 'prosp_encerrar' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL OR o->>'situacao' IN ('encerrada', 'encerrado') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei (ou já está encerrado).')); END IF;
    IF v_tipo = 'campanha' THEN
      UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE conjunto_id IN (SELECT id FROM prosp_conjuntos WHERE campanha_id = o->>'id');
      UPDATE prosp_conjuntos SET situacao = 'encerrado', atualizado_em = now() WHERE campanha_id = o->>'id';
      UPDATE prosp_campanhas SET situacao = 'encerrada', atualizada_em = now() WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN
      UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE conjunto_id = o->>'id';
      UPDATE prosp_conjuntos SET situacao = 'encerrado', atualizado_em = now() WHERE id = o->>'id';
    ELSE UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_encerrar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id', 'antes', o->>'situacao'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', (o->>'id') || ' encerrado.'), '⏹️ Prospecção: ' || (o->>'id') || ' encerrado.');

  ELSIF p_acao = 'prosp_apagar_rascunho' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL OR o->>'situacao' <> 'rascunho' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Só dá para apagar rascunho.')); END IF;
    IF EXISTS (SELECT 1 FROM prosp_leads WHERE (v_tipo = 'campanha' AND campanha_id = o->>'id') OR (v_tipo = 'conjunto' AND conjunto_id = o->>'id') OR (v_tipo = 'anuncio' AND anuncio_id = o->>'id'))
       OR (v_tipo = 'campanha' AND EXISTS (SELECT 1 FROM prosp_conjuntos WHERE campanha_id = o->>'id' AND situacao <> 'rascunho'))
       OR (v_tipo = 'conjunto' AND EXISTS (SELECT 1 FROM prosp_anuncios WHERE conjunto_id = o->>'id' AND situacao <> 'rascunho')) THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tem algo ligado ou com leads dentro: encerre em vez de apagar.'));
    END IF;
    DELETE FROM prosp_versoes WHERE (tipo = v_tipo AND objeto_id = o->>'id')
       OR (v_tipo = 'campanha' AND tipo = 'conjunto' AND objeto_id IN (SELECT id FROM prosp_conjuntos WHERE campanha_id = o->>'id'))
       OR (v_tipo IN ('campanha', 'conjunto') AND tipo = 'anuncio' AND objeto_id IN (SELECT a.id FROM prosp_anuncios a JOIN prosp_conjuntos j ON j.id = a.conjunto_id
                                                                                      WHERE j.id = o->>'id' OR j.campanha_id = o->>'id'));
    IF v_tipo = 'campanha' THEN DELETE FROM prosp_campanhas WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN DELETE FROM prosp_conjuntos WHERE id = o->>'id';
    ELSE DELETE FROM prosp_anuncios WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_apagar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Rascunho apagado.'));

  -- ---------------------------------------------------------------- números de WhatsApp (pedidos ao 54)
  ELSIF p_acao = 'prosp_numero_criar' THEN
    v_txt := btrim(COALESCE(d->>'nome', ''));
    IF length(v_txt) NOT BETWEEN 3 AND 40 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nome: de 3 a 40 letras.')); END IF;
    IF (SELECT count(*) FROM prosp_numeros WHERE situacao <> 'apagado') >= 5 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'No máximo 5 números de prospecção ao mesmo tempo.'));
    END IF;
    LOOP
      v_id := 'prospec-' || lpad(nextval('prosp_seq_numero')::text, 2, '0');
      EXIT WHEN NOT EXISTS (SELECT 1 FROM prosp_numeros WHERE instancia = v_id)
            AND NOT EXISTS (SELECT 1 FROM cadastro WHERE lower(btrim(instancia_evolution)) = v_id);
    END LOOP;
    INSERT INTO prosp_numeros (instancia, nome) VALUES (v_id, v_txt) RETURNING id INTO v_num;
    v_ped := rx_prosp_pedir(v_num, 'criar', p_sessao);
    PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', 'criar', 'instancia', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('numero', jsonb_build_object('id', v_num, 'instancia', v_id), 'mensagem', 'Número ' || v_id || ' criado. Leia o código no celular.'),
      '📱 Central RXSync: número de prospecção ' || v_id || ' criado.') || jsonb_build_object('pedido_numero', v_ped);

  ELSIF p_acao IN ('prosp_numero_qr', 'prosp_numero_situacao', 'prosp_numero_desconectar', 'prosp_numero_apagar', 'prosp_numero_webhook', 'prosp_numero_teto') THEN
    SELECT * INTO n FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END;
    IF n.id IS NULL OR n.situacao = 'apagado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Número não encontrado (ou já apagado).')); END IF;
    IF p_acao = 'prosp_numero_teto' THEN
      IF COALESCE(d->>'teto', '') <> '' AND (d->>'teto' !~ '^\d{1,3}$' OR (d->>'teto')::int NOT BETWEEN 1 AND (t->>'teto_numero_dia')::int) THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Teto: de 1 a ' || (t->>'teto_numero_dia') || ' (vazio = só o aquecimento).'));
      END IF;
      UPDATE prosp_numeros SET teto_dia = NULLIF(d->>'teto', '')::int WHERE id = n.id;
      PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', 'teto', 'instancia', n.instancia, 'antes', n.teto_dia, 'depois', NULLIF(d->>'teto', '')), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', n.teto_dia, 'depois', NULLIF(d->>'teto', '')), '🎚️ Prospecção: teto do número ' || n.instancia || ' mudado.');
    END IF;
    v_txt := CASE p_acao WHEN 'prosp_numero_qr' THEN CASE WHEN n.situacao = 'novo' THEN 'criar' ELSE 'qr' END WHEN 'prosp_numero_situacao' THEN 'situacao'
             WHEN 'prosp_numero_desconectar' THEN 'desconectar' WHEN 'prosp_numero_apagar' THEN 'apagar' ELSE 'webhook' END;
    IF v_txt IN ('qr', 'desconectar', 'webhook') AND n.situacao = 'novo' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Este número ainda não foi criado na Evolution: toque em "Mostrar o código".')); END IF;
    BEGIN
      v_ped := rx_prosp_pedir(n.id, v_txt, p_sessao);
    EXCEPTION WHEN raise_exception THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', SQLERRM));
    END;
    IF v_txt = 'desconectar' THEN UPDATE prosp_numeros SET ligado = false WHERE id = n.id; END IF;
    IF v_txt <> 'situacao' THEN
      PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', v_txt, 'instancia', n.instancia), p_ip, p_nav, p_sessao);
    END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('numero', jsonb_build_object('id', n.id, 'instancia', n.instancia)),
      CASE v_txt WHEN 'desconectar' THEN '🔌 Central RXSync: número ' || n.instancia || ' desconectado.' WHEN 'apagar' THEN '🗑️ Central RXSync: número ' || n.instancia || ' apagado.'
                 WHEN 'webhook' THEN '🔗 Central RXSync: webhook do número ' || n.instancia || ' configurado de novo.' ELSE '' END) || jsonb_build_object('pedido_numero', v_ped);

  -- ---------------------------------------------------------------- regras, anotações, custos e relatórios
  ELSIF p_acao = 'prosp_regra_salvar' THEN
    IF COALESCE(d->>'id', '') <> '' THEN
      SELECT * INTO v_reg FROM prosp_regras WHERE id = CASE WHEN d->>'id' ~ '^\d{1,9}$' THEN (d->>'id')::int END;
      IF v_reg.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra não encontrada.')); END IF;
      IF v_reg.fixa THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra fixa de segurança: não muda.')); END IF;
    END IF;
    IF COALESCE(d->>'nivel', '') NOT IN ('anuncio', 'conjunto', 'campanha', 'numero')
       OR COALESCE(d->>'metrica', '') NOT IN ('pare', 'recusa', 'sem_entrega', 'falhas_seguidas', 'resposta', 'positiva', 'custo_resposta', 'custo_cadastro')
       OR COALESCE(d->>'operador', '') NOT IN ('>', '<') OR COALESCE(d->>'acao', '') NOT IN ('pausar', 'reduzir', 'avisar')
       OR rx_prosp_num(d->'valor') IS NULL OR rx_prosp_num(d->'valor') < 0
       OR COALESCE(d->>'depois_de', '0') !~ '^\d{1,6}$' OR COALESCE(d->>'janela_dias', '0') !~ '^\d{1,3}$' THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra incompleta: nível, métrica, passou de/abaixo de, valor, depois de N envios e ação (pausar, reduzir ou avisar).'));
    END IF;
    IF d->>'metrica' = 'pare' AND d->>'operador' = '>' AND rx_prosp_num(d->'valor') > (t->>'pare_regra_max')::numeric THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'O "pare" não pode ser configurado acima de ' || (t->>'pare_regra_max') || '% (trava).'));
    END IF;
    IF v_reg.id IS NULL THEN
      INSERT INTO prosp_regras (nivel, alvo_id, metrica, operador, valor, depois_de, janela_dias, acao)
      VALUES (d->>'nivel', left(COALESCE(d->>'alvo_id', ''), 20), d->>'metrica', d->>'operador', rx_prosp_num(d->'valor'), COALESCE(d->>'depois_de', '0')::int, COALESCE(d->>'janela_dias', '0')::int, d->>'acao')
      RETURNING * INTO v_reg;
    ELSE
      UPDATE prosp_regras SET nivel = d->>'nivel', alvo_id = left(COALESCE(d->>'alvo_id', ''), 20), metrica = d->>'metrica', operador = d->>'operador', valor = rx_prosp_num(d->'valor'),
        depois_de = COALESCE(d->>'depois_de', '0')::int, janela_dias = COALESCE(d->>'janela_dias', '0')::int, acao = d->>'acao', atualizada_em = now()
      WHERE id = v_reg.id RETURNING * INTO v_reg;
    END IF;
    PERFORM rx_central_registrar('prosp_regra', jsonb_build_object('id', v_reg.id, 'metrica', v_reg.metrica, 'valor', v_reg.valor, 'acao', v_reg.acao), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_reg.id, 'mensagem', 'Regra salva.'));

  ELSIF p_acao = 'prosp_regra_ligar' THEN
    SELECT * INTO v_reg FROM prosp_regras WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END;
    IF v_reg.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra não encontrada.')); END IF;
    IF v_reg.fixa THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra fixa de segurança: não desliga.')); END IF;
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    UPDATE prosp_regras SET ligada = (v_valor = 'SIM'), atualizada_em = now() WHERE id = v_reg.id;
    PERFORM rx_central_registrar('prosp_regra', jsonb_build_object('id', v_reg.id, 'antes', v_reg.ligada, 'depois', v_valor = 'SIM'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN v_reg.ligada THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor));

  ELSIF p_acao = 'prosp_anotar' THEN
    IF COALESCE(d->>'dia', '') !~ '^\d{4}-\d{2}-\d{2}$' OR length(btrim(COALESCE(d->>'texto', ''))) NOT BETWEEN 3 AND 500 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Anotação: dia (aaaa-mm-dd) e texto de 3 a 500 letras.'));
    END IF;
    INSERT INTO prosp_anotacoes (dia, texto, campanha_id) VALUES ((d->>'dia')::date, btrim(d->>'texto'), left(COALESCE(d->>'campanha_id', ''), 20));
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Anotado.'));

  ELSIF p_acao = 'prosp_custos_salvar' THEN
    IF jsonb_typeof(d->'itens') <> 'array' OR jsonb_array_length(d->'itens') = 0 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nada para salvar.')); END IF;
    FOR x IN SELECT value FROM jsonb_array_elements(d->'itens') LOOP
      IF COALESCE(x->>'tipo', '') NOT IN ('preco_credito_serpapi', 'preco_mil_tokens_entrada', 'preco_mil_tokens_saida', 'fixo_mensal')
         OR rx_prosp_num(x->'valor') IS NULL OR rx_prosp_num(x->'valor') < 0 OR rx_prosp_num(x->'valor') > 100000 THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Custo inválido (tipo ou valor).'));
      END IF;
      INSERT INTO prosp_custos (tipo, valor, descricao) VALUES (x->>'tipo', rx_prosp_num(x->'valor'), left(btrim(COALESCE(x->>'descricao', '')), 120))
      ON CONFLICT (tipo) DO UPDATE SET valor = EXCLUDED.valor, descricao = EXCLUDED.descricao, atualizado_em = now();
    END LOOP;
    PERFORM rx_central_registrar('prosp_custos', jsonb_build_object('itens', d->'itens'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Custos salvos.'));

  ELSIF p_acao = 'prosp_relatorio_salvar' THEN
    IF length(btrim(COALESCE(d->>'nome', ''))) NOT BETWEEN 3 AND 40 OR jsonb_typeof(d->'config') <> 'object' OR length((d->'config')::text) > 4000 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Relatório: nome de 3 a 40 letras e colunas válidas.'));
    END IF;
    INSERT INTO prosp_relatorios (nome, config) VALUES (btrim(d->>'nome'), d->'config')
    ON CONFLICT (nome) DO UPDATE SET config = EXCLUDED.config, atualizado_em = now();
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Colunas salvas.'));
  END IF;

  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ níveis de confirmação (sql/030 + prospecção, DEC-078)
-- Cópia das funções do sql/030 com as ações da prospecção acrescentadas (o resto não muda).

CREATE OR REPLACE FUNCTION rx_central_niveis() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'acoes', '{
      "cliente_editar_assistente": 1, "cliente_editar_configuracoes": 1, "cliente_editar_recursos": 1, "editar_limites": 1,
      "franquia_aviso_registrar": 1, "chave_api_limites": 1, "asaas_foto_atualizar": 1,
      "situacao_pausar": 2, "situacao_retomar": 2, "situacao_reativar": 2, "cancelamento_desfazer": 2,
      "link_painel_reenviar": 2, "link_conectar_reenviar": 2, "reenviar_onboarding": 2, "recurso_liberar": 2, "recurso_revogar": 2,
      "cliente_editar_empresa": 2, "chave_api_criar": 2, "aviso_destino_definir": 2, "aviso_destino_desligar": 2, "desfazer": 2,
      "plano_trocar": 3, "situacao_suspender": 3, "cancelamento_agendar": 3, "preco_especial": 3, "cobranca_proxima_data": 3,
      "cobranca_vencimento": 3, "implantacao_isentar": 3, "pagamento_receber_dinheiro": 3, "teste_estender": 3,
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3,
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_aprovar": 1, "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_buscar_agora": 2, "prosp_leads_aprovar_todos": 2, "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "prosp_ligar": "desligar/pausar = um toque (nível 1); ligar campanha = nível 3 (nome da campanha); ligar conjunto, anúncio ou número = nível 2",
      "prosp_salvar": "salvar uma camada ativa sobe para o nível 2; trocar o número de um conjunto = nível 3 (nome do conjunto)",
      "prosp_regra_ligar": "desligar uma regra sua = nível 2",
      "prosp_encerrar": "nível 3: o nome da campanha, do conjunto ou do anúncio",
      "prosp_numero_apagar": "nível 3: o nome da instância (prospec-…)",
      "ligar_chave": "prosp_busca e prosp_ia: ligar = nível 2; prosp_disparo: ligar = nível 3 (\"Disparo de prospecção\") e só com a Política v10 e o balanceamento; desligar = um toque"
    }'::jsonb);
$$;

CREATE OR REPLACE FUNCTION rx_central_nivel(p_acao text, d jsonb) RETURNS int LANGUAGE plpgsql STABLE AS $$
DECLARE o jsonb; v_tipo text;
BEGIN
  IF p_acao = 'editar_limites' AND upper(btrim(COALESCE(d #>> '{campos,limitar_franquia}', ''))) = 'SIM' THEN RETURN 2; END IF;
  IF p_acao = 'cobranca_teste_definir' AND COALESCE(d ->> 'cliente_id', '') = '' THEN RETURN 2; END IF;
  -- Prospecção (sql/031, DEC-078): desligar/pausar é um toque; ligar campanha é nível 3; o resto, nível 2.
  IF p_acao = 'prosp_ligar' THEN
    RETURN CASE WHEN upper(COALESCE(d->>'valor', '')) = 'NAO' THEN 1 WHEN d->>'tipo' = 'campanha' THEN 3 ELSE 2 END;
  END IF;
  IF p_acao = 'prosp_regra_ligar' THEN RETURN CASE WHEN upper(COALESCE(d->>'valor', '')) = 'NAO' THEN 2 ELSE 1 END; END IF;
  IF p_acao IN ('prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar') AND COALESCE(d->>'id', '') <> '' THEN
    v_tipo := split_part(p_acao, '_', 2);
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NOT NULL THEN
      IF v_tipo = 'conjunto' AND (o->>'numero_id') IS NOT NULL AND (o->>'numero_id') IS DISTINCT FROM NULLIF(d->>'numero_id', '') THEN RETURN 3; END IF;
      IF o->>'situacao' IN ('ativa', 'ativo') THEN RETURN 2; END IF;
    END IF;
  END IF;
  RETURN (rx_central_niveis() #>> ARRAY['acoes', p_acao])::int;
END $$;

-- Confere o nível. Devolve NULL quando pode seguir, ou a resposta de recusa (sem dado pessoal).
CREATE OR REPLACE FUNCTION rx_central_conferir_nivel(p_acao text, d jsonb, p_nivel int) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_nome text;
BEGIN
  IF p_nivel IS NULL OR p_nivel <= 1 THEN RETURN NULL; END IF;
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('ok', false, 'nivel', p_nivel, 'mensagem', 'Toque em Confirmar para seguir.');
  END IF;
  IF p_nivel = 2 THEN RETURN NULL; END IF;
  -- Prospecção (sql/031): no nível 3 se digita o nome da campanha, do conjunto, do anúncio, da instância ou da chave.
  IF p_acao LIKE 'prosp\_%' OR p_acao LIKE 'ligar\_chave\_prosp%' THEN
    v_nome := rx_prosp_nome_nivel3(p_acao, d);
    IF v_nome IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Não encontrei o que confirmar.'); END IF;
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (' || v_nome || ').');
    END IF;
    RETURN NULL;
  END IF;
  -- Nível 3: o nome da clínica que a ação muda (na chave da API, a clínica dona da chave).
  IF p_acao = 'chave_api_revogar' THEN
    SELECT x.* INTO c FROM api_chaves k JOIN cadastro x ON x.cliente_id = k.cliente_id
     WHERE k.id = CASE WHEN COALESCE(d ->> 'id', '') ~ '^\d{1,18}$' THEN (d ->> 'id')::bigint END ORDER BY x.row_number LIMIT 1;
  ELSE
    SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d ->> 'cliente_id', '') ORDER BY row_number LIMIT 1;
  END IF;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Clínica não encontrada.'); END IF;
  v_nome := rx_central_nome(c);
  IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
    RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome da clínica (' || v_nome || ').');
  END IF;
  RETURN NULL;
END $$;

-- ============================================================ rx_central (sql/030) com a prospecção
-- Cópia da rx_central do sql/030 com duas mudanças: (1) ligar as chaves prosp_busca, prosp_ia e prosp_disparo pede o
-- nível (e o disparo, a Política v10 e o balanceamento); (2) as ações prosp_* vão para a rx_central_prosp.

CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');

  ELSIF p_acao = 'senha_nova' THEN
    -- A senha é conferida antes do código: senha curta não gasta tentativa.
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    r := rx_central_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    v_primeira := a.senha_hash IS NULL;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), senha_trocada_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE encerrada_em IS NULL;
    UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;   -- códigos de entrada pendentes também caem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'niveis', rx_central_niveis()));

  ELSIF p_acao = 'ligar_chave' THEN
    -- Num toque (DEC-066, substitui o CONFIRMAR da DEC-062): registro, aviso no Telegram e "Desfazer" na página (que é
    -- mudar de novo). Chave "só por SQL" continua recusada (DEC-057).
    SELECT * INTO k FROM central_config WHERE chave = d->>'chave' FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF k.so_por_sql THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    -- Prospecção (DEC-078, DEC-072): desligar é um toque; ligar a busca e a IA é nível 2; ligar o disparo é nível 3 (digitar
    -- "Disparo de prospecção") e só depois da Política v10 publicada e do teste de balanceamento (chaves só por SQL).
    IF k.chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_' || k.chave, d, CASE WHEN k.chave = 'prosp_disparo' THEN 3 ELSE 2 END);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF k.chave = 'prosp_disparo' AND (rx_central_cfg('prosp_politica_v10') <> 'SIM' OR rx_central_cfg('prosp_balanceamento') <> 'SIM') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'O disparo só liga depois da Política de Privacidade v10 publicada e do teste de balanceamento (DEC-072).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Níveis de confirmação (DEC-066, sql/030): conferidos aqui, antes de qualquer edição. Passou: o pedido segue para as
  -- funções de sempre (rx_central_cliente e rx_central_editar, sem mudança), com o "CONFIRMAR" e o código da clínica que
  -- elas esperam.
  v_nivel := rx_central_nivel(p_acao, d);
  IF v_nivel IS NOT NULL THEN
    r := rx_central_conferir_nivel(p_acao, d, v_nivel);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_buscas', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_aprovar', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_buscar_agora', 'prosp_leads_aprovar_todos',
                'prosp_lead_nao_contatar', 'prosp_lead_devolver', 'prosp_exportar', 'prosp_encerrar', 'prosp_numero_apagar') THEN
    BEGIN
      RETURN rx_central_prosp(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Aba Clientes (sql/029): ações novas e os limites (com as regras da cláusula 11.4). O desfazer das edições novas
  -- fica aqui; o das antigas continua na rx_central_editar.
  IF p_acao IN ('cliente_sensivel', 'cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes',
                'cliente_editar_recursos', 'editar_limites', 'franquia_aviso_registrar', 'recurso_liberar', 'recurso_revogar',
                'plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                'pagamento_receber_dinheiro', 'asaas_foto_atualizar', 'teste_estender', 'cobranca_teste_definir', 'situacao_suspender',
                'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer',
                'link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar', 'chave_api_limites')
     OR (p_acao = 'desfazer' AND EXISTS (SELECT 1 FROM central_registro rg WHERE rg.id = NULLIF(d->>'registro_id', '')::bigint
                                          AND rg.evento = ANY (rx_central_desfaziveis()))) THEN
    BEGIN
      RETURN rx_central_cliente(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Edições (fase 3)
  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'chave_api_revogar', 'aviso_destino_definir',
                'aviso_destino_desligar', 'desfazer') THEN
    BEGIN
      RETURN rx_central_editar(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Telas (leitura)
  v_tela := CASE p_acao WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
    WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
    WHEN 'funil' THEN 'tela_funil' WHEN 'sessoes' THEN 'tela_sessoes' WHEN 'funil_completo' THEN 'tela_funil_completo'
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes' END;
  IF v_tela IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF rx_central_cfg(v_tela) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_tela, 'mensagem', 'Esta tela está desligada.'));
  END IF;
  r := CASE p_acao
    WHEN 'inicio' THEN rx_central_tela_inicio()
    WHEN 'clientes' THEN rx_central_tela_clientes()
    WHEN 'cliente' THEN rx_central_tela_cliente(d->>'cliente_id')
    WHEN 'dinheiro' THEN rx_central_tela_dinheiro()
    WHEN 'uso' THEN rx_central_tela_uso()
    WHEN 'sistema' THEN rx_central_tela_sistema()
    WHEN 'avisos' THEN rx_central_tela_avisos(d)
    WHEN 'funil' THEN rx_central_tela_funil()
    WHEN 'sessoes' THEN rx_central_tela_sessoes(v_sessao)
    WHEN 'funil_completo' THEN rx_central_tela_funil_completo()
    WHEN 'registro' THEN rx_central_tela_registro()
    WHEN 'chaves_api' THEN rx_central_tela_chaves_api()
    WHEN 'agregados' THEN rx_central_tela_agregados() END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
