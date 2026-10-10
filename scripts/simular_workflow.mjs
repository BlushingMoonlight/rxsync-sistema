// Simula uma chamada a um workflow do n8n, do webhook até a resposta, num banco Postgres LOCAL.
// Serve para testar uma ação nova pelo caminho inteiro (ex.: workflow 24: Porteiro → token → roteador →
// consulta → resposta), e não só a consulta no banco.
//
// O que faz: começa no nó Webhook, segue as ligações do arquivo e roda de verdade os nós Code, IF, Switch
// e Postgres (no banco local). Nós de aviso e chamadas externas (HTTP, e-mail, Telegram) NÃO rodam:
// aparecem no caminho como "não simulado". Para no primeiro nó "Responder ...".
//
// Uso (precisa de um Postgres local e do pacote pg: `npm install --no-save pg`):
//   node scripts/simular_workflow.mjs --preparar
//       cria a estrutura no banco local: sql/historico/*.sql e depois sql/*.sql, em ordem
//   node scripts/simular_workflow.mjs "n8n/24 - Clientes - Painel do cliente.json" '{"acao":"agenda_listar","token":"...","dados":{}}'
//       simula a chamada; o segundo argumento é o corpo (body) que o site mandaria
// O banco vem das variáveis PGHOST, PGPORT, PGUSER e PGDATABASE. Por segurança, só aceita banco local
// (localhost, 127.0.0.1 ou pasta de socket): nunca aponte para o banco de produção.
// Cabeçalho enviado: x-rxsync-origem: rxsync-site-2026 (troque com --origem=...).
import fs from 'node:fs'; import path from 'node:path';

const args = process.argv.slice(2);
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) {
  console.log(`Banco "${host}" recusado: este script só roda em banco local.`); process.exit(1);
}
let pg;
try { pg = (await import('pg')).default; } catch { console.log('Falta o pacote pg. Rode: npm install --no-save pg'); process.exit(1); }
const db = new pg.Client({ host, port: Number(process.env.PGPORT || 5432), user: process.env.PGUSER || 'postgres', database: process.env.PGDATABASE || 'postgres' });
await db.connect();

if (args[0] === '--preparar') {
  const lista = [...fs.readdirSync('sql/historico').filter(f => f.endsWith('.sql')).sort().map(f => path.join('sql/historico', f)),
                 ...fs.readdirSync('sql').filter(f => /^\d{3}_[a-z0-9_]+\.sql$/.test(f)).sort().map(f => path.join('sql', f))];
  for (const f of lista) {
    try { await db.query('BEGIN'); await db.query(fs.readFileSync(f, 'utf8')); await db.query('COMMIT'); console.log('✓ ' + f); }
    catch (e) { await db.query('ROLLBACK'); console.log(`❌ ${f}: ${e.message}`); await db.end(); process.exit(1); }
  }
  await db.end(); process.exit(0);
}

const [arquivo, corpo] = args.filter(a => !a.startsWith('--'));
if (!arquivo || !corpo) { console.log('Uso: node scripts/simular_workflow.mjs "n8n/<arquivo>.json" \'<corpo JSON>\'  (ou --preparar)'); process.exit(1); }
const origem = (args.find(a => a.startsWith('--origem=')) || '--origem=rxsync-site-2026').slice(9);
const w = JSON.parse(fs.readFileSync(arquivo, 'utf8'));
const N = Object.fromEntries(w.nodes.map(n => [n.name, n]));
const saidas = {}; const caminho = [];
const AF = (async () => {}).constructor;
const $ = nome => {
  if (!saidas[nome]) throw new Error(`o nó "${nome}" ainda não rodou`);
  return { first: () => saidas[nome][0] || { json: {} }, all: () => saidas[nome] };
};
// Expressões do n8n: "={{ ... }}" (valor) ou texto com {{ ... }} no meio.
function avaliar(expr, json, input) {
  if (typeof expr !== 'string') return expr;
  const s = expr.startsWith('=') ? expr.slice(1) : expr;
  const roda = c => new Function('$', '$json', '$input', 'return (' + c + ');')($, json, input);
  const m = s.match(/^\{\{([\s\S]*)\}\}$/);
  return m ? roda(m[1]) : s.replace(/\{\{([\s\S]*?)\}\}/g, (_, c) => String(roda(c)));
}
function condicao(c, json, input) {
  const v = avaliar(c.leftValue, json, input), r = avaliar(c.rightValue, json, input), op = c.operator.operation;
  if (op === 'true') return v === true || v === 'true';
  if (op === 'false') return v === false || v === 'false';
  if (op === 'equals') return String(v) === String(r);
  if (op === 'notEquals') return String(v) !== String(r);
  if (op === 'startsWith') return String(v).startsWith(String(r));
  if (op === 'contains') return String(v).includes(String(r));
  if (op === 'exists') return v !== undefined && v !== null;
  if (op === 'notExists') return v === undefined || v === null;
  if (op === 'empty') return v === undefined || v === null || v === '' || (Array.isArray(v) && !v.length);
  if (op === 'notEmpty') return !(v === undefined || v === null || v === '' || (Array.isArray(v) && !v.length));
  throw new Error(`operação "${op}" não simulada`);
}
const proximos = (nome, saida) => ((w.connections[nome] || {}).main || [])[saida] || [];

let resposta, erro;
try {
  const inicio = w.nodes.find(n => n.type.endsWith('.webhook'));
  saidas[inicio.name] = [{ json: { body: JSON.parse(corpo), headers: { 'x-rxsync-origem': origem } } }];
  caminho.push(inicio.name);
  const fila = proximos(inicio.name, 0).map(c => [c.node, saidas[inicio.name]]);
  while (fila.length && resposta === undefined) {
    const [nome, entrada] = fila.shift(); const n = N[nome]; const tipo = n.type.split('.').pop();
    const json = (entrada[0] || {}).json || {}; const $input = { first: () => entrada[0], all: () => entrada };
    let out = entrada, saida = 0;
    if (tipo === 'code') out = await new AF('$', '$input', '$json', '$getWorkflowStaticData', n.parameters.jsCode)($, $input, json, () => ({}));
    else if (tipo === 'if') saida = n.parameters.conditions.conditions.every(c => condicao(c, json, $input)) ? 0 : 1;
    else if (tipo === 'switch') {
      saida = n.parameters.rules.values.findIndex(r => r.conditions.conditions.every(c => condicao(c, json, $input)));
      if (saida < 0) { caminho.push(nome + ' (nenhuma saída)'); break; }
    } else if (tipo === 'postgres') {
      const q = avaliar(n.parameters.query, json, $input);
      const p = avaliar((n.parameters.options || {}).queryReplacement || '={{ [] }}', json, $input);
      out = (await db.query(q, p)).rows.map(x => ({ json: x }));
      if (!out.length && n.alwaysOutputData) out = [{ json: {} }];
    } else if (tipo === 'respondToWebhook') {
      const b = avaliar(n.parameters.responseBody, json, $input);
      resposta = typeof b === 'string' ? JSON.parse(b) : b; caminho.push(nome); break;
    } else { caminho.push(nome + ' (não simulado)'); continue; }
    saidas[nome] = out; caminho.push(nome + (tipo === 'if' || tipo === 'switch' ? ` [saída ${saida}]` : ''));
    for (const c of proximos(nome, saida)) fila.push([c.node, out]);
  }
} catch (e) { erro = e.message; }
await db.end();
console.log('Caminho: ' + caminho.join(' → '));
console.log(erro ? '❌ Erro: ' + erro : 'Resposta: ' + JSON.stringify(resposta));
process.exit(erro ? 1 : 0);
