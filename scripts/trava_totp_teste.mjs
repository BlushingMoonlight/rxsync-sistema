// Teste da trava do sql/083 (DEC-184, revisão do #231): sem o app autenticador da Central ativado, o sql/083 para com o
// erro "Ative o app autenticador na Central antes deste PR" e nada dele fica no banco; com o app ativado, ele aplica.
// Aplica o arquivo como a publicação (uma transação só, sem a permissão do banco de teste) numa cópia do banco-modelo.
// Quem usa: rodar_testes.mjs (e quem quiser rodar à mão). Nunca roda fora de um banco local.
// Uso (precisa do Postgres local e do banco-modelo dos cenários): node scripts/trava_totp_teste.mjs
import fs from 'node:fs'; import { spawnSync } from 'node:child_process';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
const arq = 'sql/' + fs.readdirSync('sql').find(f => f.startsWith('083_'));
const env = { ...process.env }; delete env.PGOPTIONS;   // como a publicação: sem rx.permitir_sem_totp
const psql = (banco, ...extra) => spawnSync('psql', ['-h', host, '-U', process.env.PGUSER || 'postgres', '-d', banco, '-v', 'ON_ERROR_STOP=1', '-qtA', ...extra], { encoding: 'utf8', env });
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const BANCO = 'rx_teste_trava';
const preparar = segredo => {
  psql('postgres', '-c', `DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE)`, '-c', `CREATE DATABASE ${BANCO} TEMPLATE rx_modelo_cenarios`);
  // Marca para ver se algo do arquivo ficou: sem a função que só o sql/083 cria, e com o app ligado ou não.
  const r = psql(BANCO, '-c', `DROP FUNCTION IF EXISTS rx_contratacao_link(text, text)`, '-c', `UPDATE central_acesso SET totp_segredo = '${segredo}' WHERE id = 1`);
  if (r.status !== 0) { console.log(r.stderr); process.exit(1); }
};
const existe = () => psql(BANCO, '-c', `SELECT count(*) FROM pg_proc WHERE proname = 'rx_contratacao_link'`).stdout.trim() === '1';

preparar('');
let r = psql(BANCO, '-1', '-f', arq);
ok(r.status !== 0, 'sem o app autenticador ativado, o sql/083 para com erro');
ok(/Ative o app autenticador na Central antes deste PR/.test(r.stderr), 'o erro diz "Ative o app autenticador na Central antes deste PR"');
ok(!existe(), 'nada do sql/083 ficou no banco');

preparar('JBSWY3DPEHPK3PXP');
r = psql(BANCO, '-1', '-f', arq);
ok(r.status === 0, 'com o app autenticador ativado, o sql/083 aplica' + (r.status ? ': ' + r.stderr.slice(0, 200) : ''));
ok(existe(), 'e as funções dele ficam no banco');

psql('postgres', '-c', `DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE)`);
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo: a trava do app autenticador segura o sql/083.');
process.exit(falhas ? 1 : 0);
