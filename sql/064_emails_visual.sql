-- RXSync: os e-mails montados pelo banco no visual novo (entrega 5 do novo front, DEC-156; P12, onda 6).
-- O que é:
--   1) rx_email_visual(html): passa um corpo de e-mail para as regras da P12, sem mudar o texto: cores do Âncora
--      (texto #15191C, texto 2 #4A545A, divisória #E3E7E8, marca #0A5148, perigo #B42318), o botão (um link com fundo
--      colorido) vira uma tabela com a cor dele, e o link comum fica na cor da marca;
--   2) rx_central_email (cópia do sql/029) e rx_painel_email (cópia do sql/042) com a moldura nova: Arial ou Helvetica,
--      600 px, fundo branco, o logo em PNG (assets/email/rxsync-email.png do site) e corpo de 16 px. O destino continua
--      sendo só o e-mail do cadastro ou o do banco, como antes.
--   Os e-mails montados no n8n (workflows 20 a 25, 30 e 31) mudaram no próprio workflow, com a mesma moldura.
-- Quem usa: workflow 04 (rx_central_email: link do painel, link de conexão, cancelamento, assinatura) e workflow 29
--   (rx_painel_email: código, senha criada, novo acesso, convite da equipe, confirmação da exclusão da conta).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE. Não muda tabela nem dado.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_central_email (sql/029) e rx_painel_email
--   (sql/042); só a moldura mudou (o "Olá, nome." e os rodapés continuam com o mesmo texto).
-- Revert: rodar de novo os trechos das duas funções do sql/029 e do sql/042 (a rx_email_visual pode ficar).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- Corpo de e-mail nas cores e no botão da P12 (só visual; o texto não muda).
CREATE OR REPLACE FUNCTION rx_email_visual(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(
    regexp_replace(regexp_replace(regexp_replace(COALESCE(p, ''),
    '#(334155|0f172a)\M', '#15191C', 'gi'),
    '#(64748b|94a3b8)\M', '#4A545A', 'gi'),
    '#e2e8f0\M', '#E3E7E8', 'gi'),
    '#(059669|047857)\M', '#0A5148', 'gi'),
    '#b91c1c\M', '#B42318', 'gi'),
    '(color|background):#fff([;"])', '\1:#FFFFFF\2', 'gi'),
    'border-radius:10px', 'border-radius:8px', 'g'),
    -- botão: a tabela com a cor do fundo dele, o link dentro da célula
    '<p style="[^"]*"><a href="([^"]*)" style="background:(#[0-9A-Fa-f]{6})[^"]*">([^<]*)</a></p>',
    '<table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin:24px 0"><tr><td style="background:\2;border-radius:8px"><a style="display:inline-block;padding:14px 24px;font-family:Arial,Helvetica,sans-serif;font-size:16px;font-weight:bold;line-height:20px;color:#FFFFFF;text-decoration:none" href="\1">\3</a></td></tr></table>', 'g'),
    -- link comum na cor da marca
    '<a href="([^"]*)">', '<a style="color:#0A5148;text-decoration:underline" href="\1">', 'g'),
    'font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif', 'font-family:Arial,Helvetica,sans-serif', 'g');
$$;

-- Moldura de todo e-mail do banco: 600 px, fundo branco, fonte do sistema e o logo em PNG no alto.
CREATE OR REPLACE FUNCTION rx_email_moldura(p_corpo text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT '<div style="font-family:Arial,Helvetica,sans-serif;max-width:600px;margin:0 auto;padding:24px 16px;background:#FFFFFF;color:#15191C;font-size:16px;line-height:1.5">'
    || '<table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin:0 0 24px"><tr>'
    || '<td style="vertical-align:middle;padding:0 10px 0 0"><img src="https://rxsync.com.br/assets/email/rxsync-email.png" width="32" height="32" alt="" style="display:block;border:0"></td>'
    || '<td style="vertical-align:middle;font-family:Arial,Helvetica,sans-serif;font-size:18px;font-weight:bold;color:#15191C">RXSync</td></tr></table>'
    || rx_email_visual(p_corpo) || '</div>';
$$;

-- E-mail para a clínica (o 04 manda pelo Resend). O destino é sempre o e-mail do cadastro, nunca o da página.
-- (cópia do sql/029; sql/064: a moldura nova)
CREATE OR REPLACE FUNCTION rx_central_email(c cadastro, p_assunto text, p_corpo_html text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN btrim(COALESCE(c.email, '')) ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN jsonb_build_object(
    'para', lower(btrim(c.email)), 'assunto', p_assunto,
    'html', rx_email_moldura(
      '<p>Olá, ' || rx_html(COALESCE(NULLIF(btrim(c.representante_nome), ''), rx_central_nome(c))) || '.</p>' || p_corpo_html
      || '<p style="color:#4A545A;font-size:13px;margin-top:32px;border-top:1px solid #E3E7E8;padding-top:16px">RXSync · Se tiver dúvida, responda este e-mail.</p>')) END;
$$;

-- E-mail que o workflow 29 manda pelo Resend (o destino é sempre o do banco).
-- (cópia do sql/042; sql/064: a moldura nova)
CREATE OR REPLACE FUNCTION rx_painel_email(p_para text, p_assunto text, p_corpo text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN lower(btrim(COALESCE(p_para, ''))) ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' THEN jsonb_build_object('para', lower(btrim(p_para)), 'assunto', p_assunto,
    'html', rx_email_moldura(p_corpo
      || '<p style="font-size:13px;color:#4A545A;margin-top:32px;border-top:1px solid #E3E7E8;padding-top:16px">RXSync Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78</p>')) END;
$$;
