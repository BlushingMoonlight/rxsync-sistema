// Teste da trava do sql/083 (DEC-186, revisão do #231): sem um e-mail de cadastro válido na Central, o sql/083 para com o
// erro "A Central precisa de um e-mail de cadastro válido antes deste PR" e nada dele fica no banco; com o e-mail, ele
// aplica, o app autenticador sai e o código de entrada passa a ir para esse e-mail. Aplica o arquivo como a publicação
// (uma transação só) numa cópia do banco-modelo.
// Quem usa: rodar_testes.mjs (e quem quiser rodar à mão). Nunca roda fora de um banco local.
// Uso (precisa do Postgres local e do banco-modelo dos cenários): node scripts/trava_email_teste.mjs
import fs from 'node:fs'; import { spawnSync } from 'node:child_process';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
const arq = 'sql/' + fs.readdirSync('sql').find(f => f.startsWith('083_'));
const env = { ...process.env };
const psql = (banco, ...extra) => spawnSync('psql', ['-h', host, '-U', process.env.PGUSER || 'postgres', '-d', banco, '-v', 'ON_ERROR_STOP=1', '-qtA', ...extra], { encoding: 'utf8', env });
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const BANCO = 'rx_teste_trava';
const preparar = email => {
  psql('postgres', '-c', `DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE)`, '-c', `CREATE DATABASE ${BANCO} TEMPLATE rx_modelo_cenarios`);
  // Marca para ver se algo do arquivo ficou: sem a função que só o sql/083 cria; o e-mail de cadastro e um app ativado.
  const r = psql(BANCO, '-c', `DROP FUNCTION IF EXISTS rx_contratacao_link(text, text)`,
    // As colunas do app autenticador e das novidades saíram no sql/290 (DEC-513): voltam só aqui, como na época do sql/083.
    '-c', `ALTER TABLE central_acesso ADD COLUMN IF NOT EXISTS totp_segredo text NOT NULL DEFAULT '', ADD COLUMN IF NOT EXISTS totp_pendente text NOT NULL DEFAULT '', ADD COLUMN IF NOT EXISTS totp_pendente_em timestamptz, ADD COLUMN IF NOT EXISTS ultimo_passo_totp bigint NOT NULL DEFAULT 0, ADD COLUMN IF NOT EXISTS autenticador_em timestamptz; CREATE TABLE IF NOT EXISTS central_recuperacao (id bigserial PRIMARY KEY, hash text NOT NULL, criado_em timestamptz NOT NULL DEFAULT now(), usado_em timestamptz)`,
    '-c', `UPDATE central_acesso SET usuario = '${email}', totp_segredo = 'antigo' WHERE id = 1`);
  if (r.status !== 0) { console.log(r.stderr); process.exit(1); }
};
const existe = () => psql(BANCO, '-c', `SELECT count(*) FROM pg_proc WHERE proname = 'rx_contratacao_link'`).stdout.trim() === '1';

preparar('');
let r = psql(BANCO, '-1', '-f', arq);
ok(r.status !== 0, 'sem o e-mail de cadastro da Central, o sql/083 para com erro');
ok(/A Central precisa de um e-mail de cadastro válido antes deste PR/.test(r.stderr), 'o erro diz "A Central precisa de um e-mail de cadastro válido antes deste PR"');
ok(!existe(), 'nada do sql/083 ficou no banco');

preparar('jean@rxsync.com.br');
r = psql(BANCO, '-1', '-f', arq);
ok(r.status === 0, 'com o e-mail de cadastro, o sql/083 aplica' + (r.status ? ': ' + r.stderr.slice(0, 200) : ''));
ok(existe(), 'e as funções dele ficam no banco');
ok(psql(BANCO, '-c', `SELECT rx_central_totp_ativo()::text || '|' || (SELECT totp_segredo FROM central_acesso WHERE id = 1)`).stdout.trim() === 'false|', 'o app autenticador sai (desligado e sem segredo)');
const pr = psql(BANCO, '-c', `UPDATE central_acesso SET senha_hash = crypt('senha-de-teste-123', gen_salt('bf', 4)) WHERE id = 1`, '-c', `SELECT rx_central_preparar('entrar', '', '{"email": "jean@rxsync.com.br", "senha": "senha-de-teste-123"}', '1.2.3.4', 'iPad')::text`).stdout;
let ce = {}, resto = {}; try { ({ codigo_email: ce = {}, ...resto } = JSON.parse(pr.trim())); } catch {}
const cod = ((ce.assunto || '').match(/\d{6}/) || [])[0];
ok(ce.para === 'jean@rxsync.com.br' && !!cod && !String(resto.aviso_equipe || '').includes(cod), 'entrar: o código vai só para o e-mail de cadastro, nunca no aviso interno');

psql('postgres', '-c', `DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE)`);
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo: a trava do e-mail segura o sql/083, e o código vai para o e-mail de cadastro.');
process.exit(falhas ? 1 : 0);
