// Teste da nova tentativa na falha de rede (DEC-387), sem rede de verdade: um "00" e uma API do n8n de mentira aqui
// mesmo (servidor local), com as esperas zeradas (RETENTATIVA_ESPERAS=0,0,0). Confere que:
//   1) o SQL que entrou e cuja resposta se perdeu (a conexão caiu depois de gravar) NÃO é mandado de novo: o
//      aplicar_sql.mjs relê o estado e vê o arquivo em deploy_sql;
//   2) o SQL cujo envio caiu antes de rodar, ou voltou 503, é mandado de novo e entra uma vez só;
//   3) o 4xx (pedido recusado) e o erro do próprio SQL não tentam de novo; o erro de dois pedidos do mesmo arquivo juntos
//      (DEC-405) relê o estado: aplicado se o arquivo está lá, senão "a próxima publicação confere";
//   4) o pedido do estado tenta de novo na queda de conexão;
//   5) a API do n8n: o 502 tenta de novo, o 404 não, o POST /workflows sozinho não, e o limite de novas tentativas da
//      rodada (ORCAMENTO) para de repetir quando acaba; criar um workflow (criarWorkflow, #499, DEC-423) tenta de novo
//      só depois de relistar: criado na tentativa que caiu, não manda de novo; não criado, manda e cria um só;
//   6) DEC-416 (as 5 quedas de 16/12/2026 com UND_ERR_CONNECT_TIMEOUT): o fetch passa a ter 30 s para abrir a conexão;
//      as esperas padrão são 7, somando 8 minutos; o connect timeout tenta de novo e relê o estado antes; o limite da
//      rodada é dividido entre os passos da Action (o arquivo RETENTATIVA_ARQ): o passo seguinte só gasta o que sobrou;
//   7) DEC-420: a cópia diária (backup_n8n.mjs) tenta de novo a leitura que caiu e copia; a queda que não passa deixa a
//      cópia vermelha com uma mensagem clara, sem o endereço do servidor e sem gravar nada.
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
      return resp(s, s === 200 ? { data: [{ id: 'w1', name: '10 - A' }], id: 'w1', name: '10 - A', active: true, nodes: [], connections: {}, settings: {} } : { message: 'erro ' + s });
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
    if (passo === 'trava_ocupada') return resp(200, { ok: false, erro: 'Outra publicação ainda está aplicando um SQL no banco (esperei 4 minutos). Nada de ' + b.arquivo + ' rodou agora.' });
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
  ACTIONS_ID_TOKEN_REQUEST_URL: `http://127.0.0.1:${porta}/oidc`, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'x', PUBLICACAO_ESTADO: path.join(dir, 'estado.json'),
  RETENTATIVA_ARQ: path.join(dir, 'retentativa.json') };
const limite = n => n === undefined ? fs.rmSync(env.RETENTATIVA_ARQ, { force: true }) : fs.writeFileSync(env.RETENTATIVA_ARQ, JSON.stringify({ restam: n }));
Object.assign(process.env, env);
const rodar = (script, ...a) => new Promise(r => execFile('node', [path.join(SCRIPTS, script), ...a], { cwd: dir, env }, (e, out, err) => r({ codigo: e ? e.code || 1 : 0, out: out + err })));
// Um SQL por rodada: a pasta sql/ fica só com ele (o aplicar_sql.mjs para no primeiro que falha).
const soEste = (arq, txt = 'SELECT 1;') => { fs.rmSync(path.join(dir, 'sql'), { recursive: true, force: true }); fs.mkdirSync(path.join(dir, 'sql')); fs.writeFileSync(path.join(dir, 'sql', arq), txt); fs.writeFileSync(env.PUBLICACAO_ESTADO, '{}'); limite(); };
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
  // 6a) O limite dividido entre os passos (DEC-416): um passo anterior deixou só 1 nova tentativa; este passo cai sempre e
  // manda só 2 vezes (não as 4 de um passo sozinho), e o arquivo fica com 0.
  soEste('009_i.sql'); modo = { '009_i.sql': ['cai_antes', 'cai_antes', 'cai_antes', 'cai_antes'] }; limite(1);
  r = await rodar('aplicar_sql.mjs');
  ok(r.codigo !== 0 && envios['009_i.sql'] === 2 && JSON.parse(fs.readFileSync(env.RETENTATIVA_ARQ, 'utf8')).restam === 0 && /acabou o limite/.test(r.out),
    'o limite da rodada vale para a publicação inteira: o passo seguinte só gasta o que sobrou (2 envios)');
  // 5) A API do n8n (no próprio processo), com o limite cheio de novo.
  limite();
  const { api, criarWorkflow } = await import(path.join(SCRIPTS, 'n8n_api.mjs'));
  const conta = async (roteiro, chamada) => { n8n.pedidos = []; n8n.roteiro = [...roteiro]; let erro = null; try { await chamada(); } catch (e) { erro = e; } return { n: n8n.pedidos.length, erro }; };
  let c = await conta([502, 200], () => api('GET', '/workflows?limit=100', undefined, { repetir: true }));
  ok(c.n === 2 && !c.erro, 'API do n8n: 502 tenta de novo (2 pedidos)');
  c = await conta([404], () => api('PUT', '/workflows/x', {}, { repetir: true }));
  ok(c.n === 1 && /HTTP 404/.test(c.erro?.message || ''), 'API do n8n: 404 não tenta de novo (1 pedido)');
  c = await conta([502], () => api('POST', '/workflows', {}));
  ok(c.n === 1 && c.erro, 'API do n8n: o POST /workflows sozinho (sem procurar pelo nome) não se repete (1 pedido)');
  // #499 (DEC-423): a lista de mentira tem o "10 - A". A conexão caiu depois de criar: relê, acha pelo nome e não manda de novo.
  let criado;
  c = await conta(['cai', 200], async () => { criado = await criarWorkflow({ name: '10 - A', nodes: [] }); });
  ok(c.n === 2 && !c.erro && criado?.id === 'w1' && n8n.pedidos[1].startsWith('GET /api/v1/workflows'),
    'API do n8n: criar um workflow que caiu depois de criado relê a lista, acha pelo nome e não cria outro (1 POST)');
  // O "10 - B" não está na lista: o 502 veio antes de criar; relê, não acha e manda de novo, uma vez.
  c = await conta([502, 200, 200], () => criarWorkflow({ name: '10 - B', nodes: [] }));
  ok(c.n === 3 && !c.erro && n8n.pedidos.filter(p => p === 'POST /api/v1/workflows').length === 2,
    'API do n8n: criar um workflow que não chegou a ser criado relê a lista, não acha e manda de novo (2 POST)');
  c = await conta(['cai', 200], () => api('POST', '/workflows/x/activate', undefined, { repetir: true }));
  ok(c.n === 2 && !c.erro, 'API do n8n: a conexão caída ao ligar tenta de novo (2 pedidos)');
  c = await conta([503, 503, 503, 503], () => api('GET', '/workflows/x', undefined, { repetir: true }));
  ok(c.n === 4 && c.erro, 'API do n8n: 503 que não passa desiste depois de 4 pedidos');
  // O limite da rodada: sobrou 1 nova tentativa; este pedido vai 2 vezes e para.
  limite(1);
  c = await conta([503, 503, 503, 503], () => api('GET', '/workflows/y', undefined, { repetir: true }));
  ok(c.n === 2 && c.erro, 'API do n8n: acabou o limite de novas tentativas da rodada, para de repetir (2 pedidos)');
  // 6) DEC-416: o tempo para abrir a conexão, as esperas padrão e o connect timeout.
  const ret = await import(path.join(SCRIPTS, 'retentativa.mjs'));
  const desp = globalThis[Symbol.for('undici.globalDispatcher.1')];
  const opcoes = desp && desp[Object.getOwnPropertySymbols(desp).find(x => x.description === 'options')];
  ok(opcoes?.connect?.timeout === 30000 && ret.CONEXAO_S === 30, 'o fetch tem 30 s para abrir a conexão (antes, os 10 s do Node)');
  ok(ret.ESPERAS_PADRAO.length === 7 && ret.ESPERAS_PADRAO.reduce((a, b) => a + b, 0) === 480 && ret.ORCAMENTO === 10,
    'as esperas padrão: 7 novas tentativas, 8 minutos no total; 10 novas tentativas por publicação');
  limite();
  const queda = () => Object.assign(new TypeError('fetch failed'), { cause: Object.assign(new Error('Connect Timeout Error'), { code: 'UND_ERR_CONNECT_TIMEOUT' }) });
  let vezes = 0, releu = 0;
  const res = await ret.comRetentativa('teste', () => { vezes++; if (vezes < 3) throw queda(); return { status: 200 }; }, () => { releu++; return undefined; });
  ok(res.status === 200 && vezes === 3 && releu === 2, 'UND_ERR_CONNECT_TIMEOUT: tenta de novo, relendo o estado antes de cada nova tentativa');
  vezes = 0;
  const pronto = await ret.comRetentativa('teste', () => { vezes++; throw queda(); }, () => ({ status: 200, ja: true }));
  ok(pronto.ja === true && vezes === 1, 'UND_ERR_CONNECT_TIMEOUT: se o estado relido já tem o resultado, não manda de novo');
  // 7) A cópia diária (DEC-420): a lista e o workflow caem uma vez cada e passam na nova tentativa.
  limite(); fs.rmSync(path.join(dir, 'n8n'), { recursive: true, force: true });
  n8n.pedidos = []; n8n.roteiro = ['cai', 200, 'cai', 200];
  r = await rodar('backup_n8n.mjs');
  ok(r.codigo === 0 && n8n.pedidos.length === 4 && fs.existsSync(path.join(dir, 'n8n', '10 - A.json')) && /tento de novo/.test(r.out),
    'cópia do n8n: a leitura que caiu tenta de novo e a cópia sai (4 pedidos)');
  // A queda que não passa: 4 pedidos (1 + 3 novas tentativas), vermelha, com a mensagem clara e sem o endereço.
  limite(); fs.rmSync(path.join(dir, 'n8n'), { recursive: true, force: true });
  n8n.pedidos = []; n8n.roteiro = ['cai', 'cai', 'cai', 'cai'];
  r = await rodar('backup_n8n.mjs');
  ok(r.codigo !== 0 && n8n.pedidos.length === 4 && /::error title=Cópia::Não consegui falar com o n8n/.test(r.out) && !r.out.includes('127.0.0.1')
    && !fs.readdirSync(path.join(dir, 'n8n')).length, 'cópia do n8n: a queda que não passa fica vermelha com a mensagem clara, sem o endereço e sem gravar nada');
} finally { srv.close(); fs.rmSync(dir, { recursive: true, force: true }); }
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo.');
process.exit(falhas ? 1 : 0);
