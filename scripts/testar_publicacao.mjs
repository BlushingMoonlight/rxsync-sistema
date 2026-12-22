// Teste da publicação (#144, DEC-141): um "00" de mentira aqui mesmo (servidor local) guarda o estado como o
// rx_publicacao (último commit publicado e SQL aplicados). Num repositório git de teste:
//   1) o push A muda o workflow 10 e a publicação falha antes da etapa 4 (o commit não é guardado);
//   2) o push B muda o workflow 11: a lista compara com o último commit publicado (o de antes de A) e leva o 10 e o 11;
//   3) a etapa 4 guarda B; o push C não muda workflow: a lista fica vazia;
//   4) o aplicar_sql.mjs manda só o SQL que falta (o já aplicado nem vai) e avisa o que mudou depois de aplicado;
//   5) com o 00 antigo (sem o pedido "estado"), tudo volta a ser como antes: o push atual e todos os SQL;
//   6) a cópia diária (backup_n8n.mjs), com uma API do n8n de mentira: se a resposta vier 200 mas sem a lista de verdade
//      (lista vazia ou uma página que não é JSON), a cópia para com erro e não apaga nada da pasta n8n/;
//   7) a conferência antes da cópia (conferir_publicacao.mjs, DEC-340): uma falha antiga, coberta por uma publicação verde
//      mais nova que leu o estado, não trava mais a cópia; sem o estado, ou com uma publicação ainda rodando, trava.
// Uso: node scripts/testar_publicacao.mjs (não fala com nada fora desta máquina).
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import http from 'node:http';
import { execFileSync } from 'node:child_process'; import { createHash } from 'node:crypto';
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const SCRIPTS = path.resolve('scripts');
const md5 = t => createHash('md5').update(t, 'utf8').digest('hex');
const estado = { ultimo_commit: null, aplicados: {} }; let antigo = false, soDepoisDo060 = false; const recebidos = [];
// A API do n8n de mentira (cópia diária): n8nLista é o que GET /workflows devolve; n8nWorkflow, o de GET /workflows/<id>.
let n8nLista = null, n8nWorkflow = null;
const n8nApi = (req, res) => {
  const corpo = req.url.startsWith('/api/v1/workflows?') ? n8nLista : n8nWorkflow(req.url.split('/').pop());
  res.writeHead(200, { 'content-type': typeof corpo === 'string' ? 'text/html' : 'application/json' });
  res.end(typeof corpo === 'string' ? corpo : JSON.stringify(corpo));
};
const srv = http.createServer((req, res) => {
  let corpo = ''; req.on('data', c => corpo += c); req.on('end', () => {
    if (req.url.startsWith('/api/v1/')) return n8nApi(req, res);
    const b = JSON.parse(corpo || '{}'); const resp = j => { res.writeHead(j.ok ? 200 : 500, { 'content-type': 'application/json' }); res.end(JSON.stringify(j)); };
    if (req.url.startsWith('/oidc')) { res.writeHead(200); return res.end(JSON.stringify({ value: 'prova' })); }
    if (b.acao && antigo) return resp({ ok: false, erro: 'Nome de arquivo inválido' });   // o 00 de antes do sql/060
    if (b.acao === 'estado') return resp({ ok: true, resultado: JSON.stringify(estado) });
    if (b.acao === 'publicado') { estado.ultimo_commit = b.commit; return resp({ ok: true, resultado: 'gravado' }); }
    recebidos.push(b.arquivo); if (soDepoisDo060 && b.arquivo.startsWith('060_')) antigo = false;   // o banco novo: o estado nasce no 060
    if (estado.aplicados[b.arquivo]) return resp({ ok: true, resultado: estado.aplicados[b.arquivo] === md5(b.sql) ? 'ja_aplicado' : 'ja_aplicado_diferente' });
    estado.aplicados[b.arquivo] = md5(b.sql); return resp({ ok: true, resultado: 'aplicado' });
  });
});
await new Promise(r => srv.listen(0, '127.0.0.1', r));
const porta = srv.address().port;
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rx-publicacao-'));
const env = { ...process.env, N8N_URL: `http://127.0.0.1:${porta}`, N8N_API_KEY: 'k', DEPLOY_TOKEN: 't', ACTIONS_ID_TOKEN_REQUEST_URL: `http://127.0.0.1:${porta}/oidc`,
  ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'x', PUBLICACAO_ESTADO: path.join(dir, 'estado.json') };
const git = (...a) => execFileSync('git', a, { cwd: dir, env: { ...env, GIT_AUTHOR_NAME: 't', GIT_AUTHOR_EMAIL: 't@t', GIT_COMMITTER_NAME: 't', GIT_COMMITTER_EMAIL: 't@t' } }).toString().trim();
const no = async (...a) => new Promise((ok_, erro) => {
  import('node:child_process').then(({ execFile }) => execFile('node', a, { cwd: dir, env }, (e, out, err) => (e ? erro(new Error(out + err)) : ok_(out))));
});
const commit = (arq, txt) => { fs.mkdirSync(path.dirname(path.join(dir, arq)), { recursive: true }); fs.writeFileSync(path.join(dir, arq), txt); git('add', '-A'); git('commit', '-qm', arq); return git('rev-parse', 'HEAD'); };
const lista = async antes => { await no(path.join(SCRIPTS, 'publicacao.mjs'), 'estado'); const base = await no(path.join(SCRIPTS, 'publicacao.mjs'), 'base', antes);
  return base ? git('diff', '--no-renames', '--name-only', '--diff-filter=AM', base, 'HEAD', '--', 'n8n/').split('\n').filter(Boolean) : []; };
try {
  git('init', '-q');
  const p0 = commit('n8n/10 - A.json', '{}'); commit('sql/001_a.sql', 'SELECT 1;');
  const p0b = git('rev-parse', 'HEAD');
  await no(path.join(SCRIPTS, 'publicacao.mjs'), 'publicado', p0b);
  ok(estado.ultimo_commit === p0b, 'a etapa 4 guarda o commit publicado');
  const pA = commit('n8n/10 - A.json', '{"v":2}');                          // push A: falha antes da etapa 4
  ok(JSON.stringify(await lista(p0b)) === '["n8n/10 - A.json"]', 'push A: lista o 10');
  const pB = commit('n8n/11 - B.json', '{}');                               // push B: o seguinte
  ok(JSON.stringify(await lista(pA)) === '["n8n/10 - A.json","n8n/11 - B.json"]', 'push B: leva o 10 (que ficou para trás) e o 11');
  await no(path.join(SCRIPTS, 'publicacao.mjs'), 'publicado', pB);
  commit('docs/x.md', 'x');
  ok(JSON.stringify(await lista(pB)) === '[]', 'push C sem workflow: lista vazia');
  // SQL: o 001 já aplicado nem vai; o 002 vai; um 001 mudado só avisa.
  fs.mkdirSync(path.join(dir, 'sql'), { recursive: true }); fs.writeFileSync(path.join(dir, 'sql/002_b.sql'), 'SELECT 2;');
  estado.aplicados['001_a.sql'] = md5('SELECT 1;');
  await no(path.join(SCRIPTS, 'publicacao.mjs'), 'estado'); recebidos.length = 0;
  let out = await no(path.join(SCRIPTS, 'aplicar_sql.mjs'));
  ok(JSON.stringify(recebidos) === '["002_b.sql"]', 'aplicar_sql: só o SQL que falta vai ao 00');
  fs.writeFileSync(path.join(dir, 'sql/001_a.sql'), 'SELECT 11;');
  await no(path.join(SCRIPTS, 'publicacao.mjs'), 'estado'); recebidos.length = 0;
  out = await no(path.join(SCRIPTS, 'aplicar_sql.mjs'));
  ok(recebidos.length === 0 && /001_a\.sql já tinha sido aplicado e foi alterado/.test(out), 'aplicar_sql: o mudado depois de aplicado só avisa');
  // 00 antigo: sem estado, compara com o push e manda todos os SQL.
  antigo = true; recebidos.length = 0;
  ok(JSON.stringify(await lista(pA)) === '["n8n/11 - B.json"]', '00 antigo: compara com o push, como antes');
  await no(path.join(SCRIPTS, 'aplicar_sql.mjs'));
  ok(JSON.stringify(recebidos) === '["001_a.sql","002_b.sql"]', '00 antigo: todos os SQL vão ao 00, como antes');
  // Arquivo renomeado (DEC-444): o 107 aplicado com o nome antigo não roda de novo. Na 1ª rodada sem o estado, ele é pedido
  // de novo ao chegar no 107: num banco novo, o 107 vai na ordem, antes do 108; se o estado não vier, para antes dos dois.
  const saidaDaFalha = async (...a) => { try { await no(...a); return ''; } catch (e) { return e.message; } };
  const semEstado = () => fs.writeFileSync(env.PUBLICACAO_ESTADO, '{}');
  for (const [n, txt] of [['060_estado', 'SELECT 60;'], ['107_nome_novo', 'SELECT 107;'], ['108_seguinte', 'SELECT 108;']]) fs.writeFileSync(path.join(dir, `sql/${n}.sql`), txt);
  semEstado(); estado.aplicados = {}; recebidos.length = 0;
  out = await saidaDaFalha(path.join(SCRIPTS, 'aplicar_sql.mjs'));
  ok(/107_nome_novo\.sql/.test(out) && JSON.stringify(recebidos) === '["001_a.sql","002_b.sql","060_estado.sql"]', 'aplicar_sql: sem o estado até o fim, para com erro no renomeado, sem mandar os seguintes');
  estado.aplicados = {}; recebidos.length = 0; antigo = true; soDepoisDo060 = true; semEstado();
  await no(path.join(SCRIPTS, 'aplicar_sql.mjs')); soDepoisDo060 = false;
  ok(JSON.stringify(recebidos) === '["001_a.sql","002_b.sql","060_estado.sql","107_nome_novo.sql","108_seguinte.sql"]', 'aplicar_sql: banco novo, 1ª rodada: o estado só existe depois do 060, e o renomeado vai na ordem');
  recebidos.length = 0; await no(path.join(SCRIPTS, 'publicacao.mjs'), 'estado'); await no(path.join(SCRIPTS, 'aplicar_sql.mjs'));
  ok(recebidos.length === 0, 'aplicar_sql: banco novo, 2ª rodada: nada vai de novo');
  delete estado.aplicados['107_nome_novo.sql']; estado.aplicados['107_nome_velho.sql'] = md5('SELECT 107;');
  await no(path.join(SCRIPTS, 'publicacao.mjs'), 'estado'); await no(path.join(SCRIPTS, 'aplicar_sql.mjs'));
  ok(recebidos.length === 0, 'aplicar_sql: o renomeado já aplicado com o nome antigo não roda de novo');
  semEstado(); await no(path.join(SCRIPTS, 'aplicar_sql.mjs'));
  ok(!recebidos.includes('107_nome_novo.sql') && recebidos.includes('108_seguinte.sql'), 'aplicar_sql: sem o estado no começo, o renomeado já aplicado não roda de novo, e os outros seguem');
  // 6) Cópia diária: a pasta n8n/ tem o 10 e o 11. Resposta 200 sem a lista de verdade: para com erro e não apaga nada.
  const pastaN8n = () => fs.readdirSync(path.join(dir, 'n8n')).sort().map(f => f + ':' + fs.readFileSync(path.join(dir, 'n8n', f), 'utf8')).join('|');
  const copia = async () => { try { await no(path.join(SCRIPTS, 'backup_n8n.mjs')); return 0; } catch { return 1; } };
  const vivos = [{ id: 'a', name: '10 - A' }, { id: 'b', name: '11 - B' }];
  const completo = id => ({ ...vivos.find(v => v.id === id), active: true, nodes: [], connections: {}, settings: {} });
  for (const [lista, wf, caso] of [[{ data: [] }, completo, 'lista vazia'], ['<html>Em manutenção</html>', completo, 'uma página que não é JSON'],
    [{ data: vivos }, () => '<html>Em manutenção</html>', 'um workflow que veio como página']]) {
    n8nLista = lista; n8nWorkflow = wf;
    const antes = pastaN8n();
    ok(await copia() === 1 && pastaN8n() === antes, `cópia do n8n com ${caso}: para com erro e não apaga nada`);
  }
  n8nLista = { data: vivos }; n8nWorkflow = completo;
  ok(await copia() === 0 && JSON.parse(fs.readFileSync(path.join(dir, 'n8n/11 - B.json'), 'utf8')).id === 'b', 'cópia do n8n com a lista certa: copia');
  // 7) A conferência antes da cópia (DEC-340).
  const cp = await import(path.join(SCRIPTS, 'conferir_publicacao.mjs'));
  const run = (id, h, conclusion, status = 'completed') => ({ id, created_at: `2026-12-10T${h}:00:00Z`, status, conclusion, display_title: 'x', html_url: 'u' });
  const falha = run(1, '11', 'failure'), verde2 = run(2, '12', 'success'), verde3 = run(3, '13', 'success');
  let execs = [verde3, verde2, falha];
  let ruins = cp.travas(execs, '2026-12-09T23:00:00Z');
  ok(ruins.length === 1 && ruins[0].id === 1, 'conferência: a falha depois da última cópia aparece');
  ok(JSON.stringify(cp.candidatas(ruins, execs).map(e => e.id)) === '[3,2]', 'conferência: as verdes mais novas são as candidatas, da mais nova');
  ok(cp.semSuperadas(ruins, execs, new Set([3])).length === 0, 'conferência: a verde mais nova que leu o estado supera a falha antiga');
  ok(cp.semSuperadas(ruins, execs, new Set()).length === 1, 'conferência: sem o estado, a falha continua travando');
  const antiga = run(4, '10', 'success');
  ok(cp.semSuperadas(ruins, [verde3, falha, antiga], new Set([4])).length === 1, 'conferência: uma verde MAIS VELHA que a falha não supera');
  execs = [run(5, '14', null, 'in_progress'), verde3, falha];
  ruins = cp.travas(execs, '2026-12-09T23:00:00Z');
  ok(cp.candidatas(ruins, execs).length === 0 && cp.semSuperadas(ruins, execs, new Set([3])).length === 1, 'conferência: com uma publicação ainda rodando, trava');
  ok(cp.SEM_ESTADO.test('O 00 não deu o estado da publicação (HTTP 500); a publicação faz como antes.') && cp.SEM_ESTADO.test('Sem o estado da publicação: x')
    && !cp.SEM_ESTADO.test('Prova do GitHub (Ler o estado): conferida pelo crypto do Node (DEC-228).'), 'conferência: reconhece os dois avisos de "sem o estado"');
} finally { srv.close(); fs.rmSync(dir, { recursive: true, force: true }); }
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo.');
process.exit(falhas ? 1 : 0);
