// Teste da nova tentativa na falha de rede (DEC-387), sem rede de verdade: um "00" e uma API do n8n de mentira aqui
// mesmo (servidor local), com as esperas zeradas (RETENTATIVA_ESPERAS=0,0,0). Confere que:
//   1) o SQL que entrou e cuja resposta se perdeu (a conexão caiu depois de gravar) NÃO é mandado de novo: o
//      aplicar_sql.mjs relê o estado e vê o arquivo em deploy_sql;
//   2) o SQL cujo envio caiu antes de rodar, ou voltou 503, é mandado de novo e entra uma vez só;
//   3) o 4xx (pedido recusado) e o erro do próprio SQL não tentam de novo; o erro de dois pedidos do mesmo arquivo juntos
//      (DEC-405) relê o estado: aplicado se o arquivo está lá, senão "a próxima publicação confere";
//   4) o pedido do estado tenta de novo na queda de conexão;
//   5) a API do n8n: o 502 tenta de novo, o 404 não, criar um workflow (POST /workflows) não, e o limite de novas
//      tentativas da rodada (ORCAMENTO) para de repetir quando acaba.
// Uso: node scripts/testar_retentativa.mjs (não fala com nada fora desta máquina).
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import http from 'node:http';
import { execFile } from 'node:child_process'; import { createHash } from 'node:crypto';
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const SCRIPTS = path.resolve('scripts');
const md5 = t => createHash('md5').update(t, 'utf8').digest('hex');
const aplicados = {};            // o deploy_sql de mentira
const envios = {};               // quantas vezes cada SQL chegou ao 00
let modo = {};                   // arquivo -> lista do que fazer a cada envio: 'cai_depois' | 'cai_antes' | 503 | 403 | 'erro_sql' | 'ok'
let quedasEstado = 0;            // quantas vezes o pedido do estado cai antes de responder
const n8n = { pedidos: [], roteiro: [] };   // a API do n8n de mentira: cada pedido tira o próximo status do roteiro
const srv = http.createServer((req, res) => {
  let corpo = ''; req.on('data', c => corpo += c); req.on('end', () => {
    const resp = (status, j) => { res.writeHead(status, { 'content-type': 'application/json' }); res.end(JSON.stringify(j)); };
    if (req.url.startsWith('/oidc')) return resp(200, { value: 'prova' });
    if (req.url.startsWith('/api/v1/')) {
      n8n.pedidos.push(req.method + ' ' + req.url);
      const s = n8n.roteiro.shift() ?? 200;
      if (s === 'cai') return req.socket.destroy();
      return resp(s, s === 200 ? { data: [], id: 'x' } : { message: 'erro ' + s });
    }
    const b = JSON.parse(corpo || '{}');
    if (b.acao === 'estado') { if (quedasEstado > 0) { quedasEstado--; return req.socket.destroy(); } return resp(200, { ok: true, resultado: JSON.stringify({ aplicados }) }); }
    envios[b.arquivo] = (envios[b.arquivo] || 0) + 1;
    const passo = (modo[b.arquivo] || []).shift() || 'ok';
    if (passo === 'cai_antes') return req.socket.destroy();
    if (passo === 503) return resp(503, { message: 'Service Unavailable' });
    if (passo === 403) return resp(403, { ok: false, erro: 'Pedido recusado: token errado. Nada rodou no banco.' });
    if (passo === 'erro_sql') return resp(200, { ok: false, erro: 'syntax error at or near "x"' });
    // DEC-405: o outro pedido do mesmo arquivo gravou antes (a chave repetida) ou a espera pela trava acabou.
    if (passo === 'chave_repetida') { aplicados[b.arquivo] = md5(b.sql); return resp(200, { ok: false, erro: 'duplicate key value violates unique constraint "deploy_sql_pkey"' }); }
    if (passo === 'trava_ocupada') return resp(200, { ok: false, erro: 'Outra publicação ainda está aplicando um SQL no banco (esperei 6 minutos). Nada de ' + b.arquivo + ' rodou agora.' });
    // O rx_aplicar_sql: roda e grava em deploy_sql na mesma transação; o que já está lá não roda de novo.
    const ja = aplicados[b.arquivo];
    if (!ja) aplicados[b.arquivo] = md5(b.sql);
    if (passo === 'cai_depois') return req.socket.destroy();   // gravou, e a resposta se perdeu
    resp(200, { ok: true, resultado: ja ? (ja === md5(b.sql) ? 'ja_aplicado' : 'ja_aplicado_diferente') : 'aplicado' });
  });
});
await new Promise(r => srv.listen(0, '127.0.0.1', r));
const porta = srv.address().port;
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rx-retentativa-'));
const env = { ...process.env, N8N_URL: `http://127.0.0.1:${porta}`, N8N_API_KEY: 'k', DEPLOY_TOKEN: 't', RETENTATIVA_ESPERAS: '0,0,0',
  ACTIONS_ID_TOKEN_REQUEST_URL: `http://127.0.0.1:${porta}/oidc`, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'x', PUBLICACAO_ESTADO: path.join(dir, 'estado.json') };
Object.assign(process.env, env);
const rodar = (script, ...a) => new Promise(r => execFile('node', [path.join(SCRIPTS, script), ...a], { cwd: dir, env }, (e, out, err) => r({ codigo: e ? e.code || 1 : 0, out: out + err })));
// Um SQL por rodada: a pasta sql/ fica só com ele (o aplicar_sql.mjs para no primeiro que falha).
const soEste = (arq, txt = 'SELECT 1;') => { fs.rmSync(path.join(dir, 'sql'), { recursive: true, force: true }); fs.mkdirSync(path.join(dir, 'sql')); fs.writeFileSync(path.join(dir, 'sql', arq), txt); fs.writeFileSync(env.PUBLICACAO_ESTADO, '{}'); };
try {
  // 1) Gravou e a resposta se perdeu: relê o estado e não manda de novo.
  soEste('001_a.sql'); modo = { '001_a.sql': ['cai_depois'] };
  let r = await rodar('aplicar_sql.mjs');
  ok(r.codigo === 0 && envios['001_a.sql'] === 1 && /o banco confirmou/.test(r.out), 'SQL que entrou e perdeu a resposta: não vai de novo (1 envio), e a publicação segue');
  // 2a) A conexão caiu antes de rodar: vai de novo e entra uma vez.
  soEste('002_b.sql'); modo = { '002_b.sql': ['cai_antes'] };
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo === 0 && envios['002_b.sql'] === 2 && aplicados['002_b.sql'] === md5('SELECT 1;') && /tento de novo/.test(r.out), 'queda antes de rodar: tenta de novo e aplica (2 envios)');
  // 2b) 503 duas vezes, depois responde: entra na 3ª tentativa.
  soEste('003_c.sql'); modo = { '003_c.sql': [503, 503] };
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo === 0 && envios['003_c.sql'] === 3 && /aplicado/.test(r.out), '503 do n8n: tenta de novo com espera e aplica (3 envios)');
  // 2c) Cai sempre: desiste depois de 4 envios (1 + 3 novas tentativas), com a publicação vermelha.
  soEste('004_d.sql'); modo = { '004_d.sql': ['cai_antes', 'cai_antes', 'cai_antes', 'cai_antes'] };
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo !== 0 && envios['004_d.sql'] === 4 && !aplicados['004_d.sql'] && /rode a publicação outra vez/.test(r.out), 'queda que não passa: desiste depois de 4 envios e fica vermelha');
  // 3) 4xx e erro do SQL: um envio só.
  soEste('005_e.sql'); modo = { '005_e.sql': [403] };
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo !== 0 && envios['005_e.sql'] === 1, '403 (pedido recusado): não tenta de novo (1 envio)');
  soEste('006_f.sql'); modo = { '006_f.sql': ['erro_sql'] };
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo !== 0 && envios['006_f.sql'] === 1 && /syntax error/.test(r.out) && /Nada deste arquivo ficou no banco/.test(r.out), 'erro do próprio SQL: não tenta de novo (1 envio)');
  // 3b) A trava da publicação (DEC-405): a chave repetida com o arquivo no banco conta como aplicado; a espera que acabou sem
  // o arquivo no banco não manda corrigir: a próxima publicação confere.
  soEste('007_g.sql'); modo = { '007_g.sql': ['chave_repetida'] };
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo === 0 && envios['007_g.sql'] === 1 && /o banco confirmou/.test(r.out) && !/Corrija/.test(r.out), 'chave repetida do deploy_sql com o arquivo no banco: conta como aplicado (1 envio)');
  soEste('008_h.sql'); modo = { '008_h.sql': ['trava_ocupada'] };
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo !== 0 && envios['008_h.sql'] === 1 && /a próxima publicação confere/.test(r.out) && !/Corrija/.test(r.out), 'espera pela trava acabou sem o arquivo no banco: "a próxima publicação confere", sem mandar corrigir');
  // 1b) O já aplicado nem é mandado (o estado lido antes já tem o arquivo).
  soEste('001_a.sql'); await rodar('publicacao.mjs', 'estado'); const antes = envios['001_a.sql'];
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo === 0 && envios['001_a.sql'] === antes, 'SQL já aplicado (no estado): não volta a ser mandado');
  // 4) O pedido do estado: a conexão cai duas vezes, depois responde.
  quedasEstado = 2; fs.writeFileSync(env.PUBLICACAO_ESTADO, '{}');
  r = await rodar('publicacao.mjs', 'estado');
  ok(quedasEstado === 0 && Object.keys(JSON.parse(fs.readFileSync(env.PUBLICACAO_ESTADO, 'utf8')).aplicados || {}).length > 0, 'estado da publicação: a queda de conexão tenta de novo e lê o estado');
  // 5) A API do n8n (no próprio processo).
  const { api } = await import(path.join(SCRIPTS, 'n8n_api.mjs'));
  const conta = async (roteiro, chamada) => { n8n.pedidos = []; n8n.roteiro = [...roteiro]; let erro = null; try { await chamada(); } catch (e) { erro = e; } return { n: n8n.pedidos.length, erro }; };
  let c = await conta([502, 200], () => api('GET', '/workflows?limit=100', undefined, { repetir: true }));
  ok(c.n === 2 && !c.erro, 'API do n8n: 502 tenta de novo (2 pedidos)');
  c = await conta([404], () => api('PUT', '/workflows/x', {}, { repetir: true }));
  ok(c.n === 1 && /HTTP 404/.test(c.erro?.message || ''), 'API do n8n: 404 não tenta de novo (1 pedido)');
  c = await conta([502], () => api('POST', '/workflows', {}));
  ok(c.n === 1 && c.erro, 'API do n8n: criar um workflow não se repete (1 pedido)');
  c = await conta(['cai', 200], () => api('POST', '/workflows/x/activate', undefined, { repetir: true }));
  ok(c.n === 2 && !c.erro, 'API do n8n: a conexão caída ao ligar tenta de novo (2 pedidos)');
  // O limite da rodada (6 novas tentativas): já foram 2 acima; este gasta 3 e o seguinte só tem mais 1.
  c = await conta([503, 503, 503, 503], () => api('GET', '/workflows/x', undefined, { repetir: true }));
  ok(c.n === 4 && c.erro, 'API do n8n: 503 que não passa desiste depois de 4 pedidos');
  c = await conta([503, 503, 503, 503], () => api('GET', '/workflows/y', undefined, { repetir: true }));
  ok(c.n === 2 && c.erro, 'API do n8n: acabou o limite de novas tentativas da rodada, para de repetir (2 pedidos)');
} finally { srv.close(); fs.rmSync(dir, { recursive: true, force: true }); }
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo.');
process.exit(falhas ? 1 : 0);
