-- Teste do sql/064 (DEC-156, entrega 5): os e-mails montados pelo banco no visual novo, num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: a moldura (600 px, fonte do sistema, fundo branco, logo em PNG), as cores da lista da P12, o botão em tabela,
-- o link na cor da marca, o texto sem mudança e o destino de sempre (e-mail inválido = sem e-mail).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/29_emails_visual_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
-- As regras da P12 que valem para todo e-mail (as mesmas que o verificar.mjs confere nos workflows).
CREATE FUNCTION pg_temp.p12(h text) RETURNS boolean LANGUAGE sql AS $$
  SELECT h LIKE '%max-width:600px%' AND h LIKE '%font-family:Arial,Helvetica,sans-serif%' AND h LIKE '%https://rxsync.com.br/assets/email/rxsync-email.png%'
    AND h !~* '<svg|@import|fonts\.googleapis|-apple-system|box-shadow|gradient'
    AND NOT EXISTS (SELECT 1 FROM regexp_matches(h, '#[0-9A-Fa-f]{6}\M', 'g') m
                    WHERE upper(m[1]) NOT IN ('#FFFFFF', '#15191C', '#4A545A', '#E3E7E8', '#848E93', '#0A5148', '#F7F8F8', '#E7F1EF',
                                              '#17653F', '#EAF5EE', '#7A4A00', '#FDF4E3', '#962318', '#FCEDEB', '#B42318')) $$;

-- 1) workflow 29: o código, com o botão vermelho da exclusão da conta e um link comum
SELECT pg_temp.ok(pg_temp.p12(rx_painel_email('dono@clinica.test', 'Assunto',
  '<p style="font-size:18px;color:#0f172a"><strong>Seu código: 123456</strong></p><p>Entre em <a href="https://rxsync.com.br/autoedicao.html">rxsync.com.br/autoedicao.html</a>.</p>'
  || '<p style="margin:18px 0"><a href="https://rxsync.com.br/conta-excluir.html#x" style="background:#b91c1c;color:#fff;text-decoration:none;padding:12px 20px;border-radius:10px;font-weight:600;display:inline-block">Ver e confirmar</a></p>') ->> 'html'),
  'workflow 29: moldura, cores e logo da P12');
SELECT pg_temp.ok((rx_painel_email('dono@clinica.test', 'A', '<p style="margin:18px 0"><a href="https://x.test/#y" style="background:#b91c1c;color:#fff;padding:12px 20px;border-radius:10px;display:inline-block">Ver e confirmar</a></p>') ->> 'html')
  LIKE '%<td style="background:#B42318;border-radius:8px"><a style="display:inline-block;%" href="https://x.test/#y">Ver e confirmar</a></td>%', 'o botão vira tabela, com a cor dele');
SELECT pg_temp.ok((rx_painel_email('dono@clinica.test', 'A', '<p>Entre em <a href="https://rxsync.com.br/">o site</a>.</p>') ->> 'html')
  LIKE '%<p>Entre em <a style="color:#0A5148;text-decoration:underline" href="https://rxsync.com.br/">o site</a>.</p>%', 'o link comum na cor da marca, com o texto igual');
SELECT pg_temp.ok((rx_painel_email('Dono@Clinica.test ', 'A', '<p>x</p>') ->> 'para') = 'dono@clinica.test', 'o destino continua o do banco');
SELECT pg_temp.ok(rx_painel_email('sem-arroba', 'A', '<p>x</p>') IS NULL, 'e-mail inválido: sem e-mail');

-- 2) workflow 04: o e-mail da Central à clínica (só para o e-mail do cadastro)
INSERT INTO cadastro (cliente_id, email, representante_nome, nome_exibicao) VALUES ('t064', 'Clinica@064.test', 'Ana', 'Clínica 064');
SELECT pg_temp.ok(pg_temp.p12(rx_central_email(c, 'Assunto', '<p><a href="https://rxsync.com.br/conectar.html?t=abc">Conectar o WhatsApp</a></p>') ->> 'html')
  AND (rx_central_email(c, 'Assunto', '<p>x</p>') ->> 'html') LIKE '%<p>Olá, Ana.</p><p>x</p>%'
  AND (rx_central_email(c, 'Assunto', '<p>x</p>') ->> 'para') = 'clinica@064.test', 'workflow 04: moldura da P12, o "Olá" e o destino do cadastro')
  FROM cadastro c WHERE cliente_id = 't064';

DO $$ BEGIN RAISE NOTICE 'sql/064: conferências ok'; END $$;
ROLLBACK;
