// Simula uma chamada a um workflow do n8n, do webhook até a resposta, num banco Postgres LOCAL.
// Serve para testar uma ação nova pelo caminho inteiro (ex.: workflow 24: Porteiro → token → roteador →
// consulta → resposta), e não só a consulta no banco.
//
// O que faz: segue as ligações do arquivo e roda de verdade os nós Code, IF, Switch, Set e Postgres (no banco
// local), item por item como o n8n:
//   - Postgres roda uma vez POR ITEM recebido (com $json = aquele item), ou uma vez só se tiver executeOnce;
//     "sempre devolver algo" (alwaysOutputData) devolve um item vazio quando nada volta;
//   - Code roda uma vez para todos os itens (padrão) ou uma vez por item (modo runOnceForEachItem);
//   - IF e Switch decidem item por item, e cada item segue pela sua saída.
//   - Repetir por lotes (Loop Over Items) solta um lote por volta e, no fim, tudo pela saída "done";
//   - "Não fazer nada" (noOp, como o "Ainda não, tenta depois" do 23) passa os itens adiante: a volta do laço roda.
// A ordem é a do n8n 2.x com "executionOrder": "v1" (todos os workflows; DEC-360, conferida no n8n-core 2.40.3 e
// no 2.50.9, e igual no 3.7.5, o do n8n 3): uma pilha. Quando um nó liga a dois ou mais, o de cima no desenho (menor y; no empate, o da
// esquerda) roda primeiro e INTEIRO, até o fim do ramo, antes do outro (depth-first). Ramo de saída sem item não roda.
// O Postgres que "Executar consulta" (executeQuery) roda uma consulta que não é só SELECT e não devolve linha solta um
// item {success: true}, como o n8n (o isSelectQuery do nó, versão 2.3 em diante): no lote "single" (o padrão), um item
// só para o nó todo quando nenhuma consulta devolveu linha; no "independently" e no "transaction", um por item.
// Esperar (Wait) não espera: os itens seguem na hora. HTTP não sai daqui: é SIMULADO (dá certo e o caminho segue; a
// chamada aparece na lista "HTTP simulado"). Outros tipos de nó aparecem como "não simulado" e param ali. Para no primeiro nó "Responder ...",
// a não ser com --seguir (aí continua depois da resposta, como o n8n).
// Falhas de propósito: --falhar="Nó" (pode repetir) faz aquele nó dar erro; o simulador segue a regra do nó no n8n
// ("continuar" pela saída normal ou pela saída de erro; sem regra, a execução para). Serve para provar, por exemplo,
// que o aviso sai mesmo com o banco fora (scripts/cenarios/01_*, 02_* e 41_*).
//
// Uso (precisa de um Postgres local e do pacote pg: `npm install --no-save pg`):
//   node scripts/simular_workflow.mjs --preparar
//       cria a estrutura no banco local: instalacao/*.sql, sql/historico/*.sql e depois sql/*.sql, em ordem
//   node scripts/simular_workflow.mjs "n8n/24 - Clientes - Painel da clínica.json" '{"acao":"agenda_listar","token":"...","dados":{}}'
//       simula a chamada; o segundo argumento é o corpo (body) que o site mandaria
//   node scripts/simular_workflow.mjs "n8n/10 - ....json" --cenario=cenario.json
//       (cenário com marcadores de data, como @DIA+1@: rode pelo scripts/rodar_cenarios.mjs, que troca os marcadores)
//       começa no meio do workflow. cenario.json: {"inicio": "Nó", "itens": [{...}], "ate": "Nó",
//       "fixos": {"Nó já rodado": [{...}]}}: "inicio" recebe "itens"; "fixos" são as saídas de nós de antes
//       que o código consulta com $('Nó'); para depois de rodar "ate" e mostra a saída dele. O cenário também aceita
//       "falhar": ["Nó", ...] (falha sempre), "falhar_vezes": {"Nó": 2} (falha as 2 primeiras tentativas; quantas ele tem é a
//       regra do nó, retryOnFail) e "seguir": true. "inicio" pode ser o próprio gatilho (webhook, erro, horário, sub-workflow).
//       "simular": {"Nó": [{...}]} dá a resposta de um nó HTTP, de sub-workflow ou do agente de IA (que aqui não saem): por exemplo, o que
//       a Evolution devolveria. Sem isso, o nó devolve {simulado: 'http'} (ou 'subworkflow').
//       "http": {"POST /paymentLinks": {"statusCode": 200, "body": {...}}} responde as chamadas que um nó Code faz com
//       this.helpers.httpRequest (como o 12 e o 32): a chave é o método + o caminho depois de /v3 (ou da URL toda), e um
//       valor em lista responde uma chamada de cada vez. Nada sai daqui: cada chamada aparece em "HTTP simulado" (método
//       e endereço, sem cabeçalhos; com "mostrar_corpo_http", também o corpo). Sem resposta no cenário, a chamada devolve statusCode 599.
//       Nós HTTP (não Code) também aparecem em "HTTP simulado": método, endereço, os NOMES dos cabeçalhos ("(vazio)" quando
//       o valor está vazio; o valor nunca aparece) e, com "mostrar_corpo_http": true no cenário, o corpo montado.
//       Sub-workflow (nó "Executar workflow", como os "Notificar (...)" que chamam o 02, ou a ferramenta "Call n8n Workflow
//       Tool" do 10, DEC-296): aparece em "Sub-workflow
//       simulado" com o nome do workflow chamado e, com "mostrar_corpo_http", os campos montados (workflowInputs). Sem
//       esperar o sub-workflow (waitForSubWorkflow false), o nó devolve os próprios itens, como no n8n.
//       Webhook com a opção "Raw Body" (o 10, DEC-119): o corpo cru vai como arquivo (binary.data), como no n8n, e os nós
//       Code o leem com this.helpers.getBinaryDataBuffer. No cenário, "_corpo_cru" no item dá os bytes exatos (sem ele,
//       vale o JSON do body). "_assinar": "<segredo>" monta X-Chatwoot-Timestamp/Signature como o Chatwoot (com
//       "_assinar_desvio": segundos a somar na hora, para testar a assinatura vencida). "_assinar_svix": "whsec_<base64>"
//       monta svix-id/svix-timestamp/svix-signature como o Resend (o 41, DEC-138).
//       Ferramenta da IA em Postgres (postgresTool, como o criar_agendamento do 10): "inicio" e "ate" no próprio nó, e
//       "ia": {"inicio": "...", ...} dá o que a IA preencheria em cada $fromAI (sem ele, vale o padrão da ferramenta).
//       "memoria": {...} é a memória do workflow ($getWorkflowStaticData) no começo; o nó "Parar com erro" termina a
//       execução com a mensagem dele (no n8n, vai para o workflow de erro).
// O banco vem das variáveis PGHOST, PGPORT, PGUSER e PGDATABASE. Por segurança, só aceita banco local
// (localhost, 127.0.0.1 ou pasta de socket): nunca aponte para o banco de produção.
// Cabeçalho enviado: x-rxsync-origem: rxsync-site-2026 (troque com --origem=...).
// Outros cabeçalhos: --cabecalho=nome:valor (pode repetir; ex.: --cabecalho='authorization:Bearer rx_...').
import fs from 'node:fs'; import path from 'node:path'; import { createHmac } from 'node:crypto'; import * as cryptoNode from 'node:crypto';
// Nó Code como no n8n de produção (DEC-108, DEC-228): só o módulo 'crypto' é liberado (NODE_FUNCTION_ALLOW_BUILTIN=crypto);
// qualquer outro require é recusado ("Module '...' is disallowed"). Com SIMULAR_SEM_CRYPTO=1, o nó roda sem o crypto do
// Node e sem o Web Crypto (o n8n sem a variável): serve para provar que o workflow 00 aceita só com o token e avisa.
const requireCode = m => {
  // SIMULAR_SO_WEBCRYPTO=1: o n8n sem a variável, mas com o Web Crypto (o caminho de reserva do 00).
  if (m === 'crypto' && process.env.SIMULAR_SEM_CRYPTO !== '1' && process.env.SIMULAR_SO_WEBCRYPTO !== '1') return cryptoNode;
  throw new Error(`Module '${m}' is disallowed`);
};
// SIMULAR_AGORA (só no teste, #169): a hora "agora" dos nós Code fica fixa. "HH:MM" = hoje, nessa hora de Brasília
// (os cenários do 25, que só mandam e-mail a partir das 8h); ou uma data ISO completa. Sem a variável, o relógio de verdade.
const agoraFixo = (() => {
  const v = process.env.SIMULAR_AGORA || '';
  if (/^\d{2}:\d{2}$/.test(v)) return Date.parse(new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo' }).format(new Date()) + 'T' + v + ':00-03:00');
  return v ? Date.parse(v) : NaN;
})();
const DataCode = Number.isNaN(agoraFixo) ? Date : class extends Date {
  constructor(...a) { super(...(a.length ? a : [agoraFixo])); }
  static now() { return agoraFixo; }
};
const globalCode = () => process.env.SIMULAR_SEM_CRYPTO === '1' ? new Proxy(globalThis, { get: (t, k) => (k === 'crypto' ? undefined : t[k]) }) : globalThis;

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
  const lista = [...fs.readdirSync('instalacao').filter(f => f.endsWith('.sql')).sort().map(f => path.join('instalacao', f)),
                 ...fs.readdirSync('sql/historico').filter(f => f.endsWith('.sql')).sort().map(f => path.join('sql/historico', f)),
                 ...fs.readdirSync('sql').filter(f => /^\d{3}_[a-z0-9_]+\.sql$/.test(f)).sort().map(f => path.join('sql', f))];
  for (const f of lista) {
    try { await db.query('BEGIN'); await db.query(fs.readFileSync(f, 'utf8')); await db.query('COMMIT'); console.log('✓ ' + f); }
    catch (e) { await db.query('ROLLBACK'); console.log(`❌ ${f}: ${e.message}`); await db.end(); process.exit(1); }
  }
  await db.end(); process.exit(0);
}

const opcao = nome => (args.find(a => a.startsWith(`--${nome}=`)) || '').slice(nome.length + 3);
const [arquivo, corpo] = args.filter(a => !a.startsWith('--'));
const cenario = opcao('cenario') ? JSON.parse(fs.readFileSync(opcao('cenario'), 'utf8')) : null;
if (!arquivo || (!corpo && !cenario)) {
  console.log('Uso: node scripts/simular_workflow.mjs "n8n/<arquivo>.json" \'<corpo JSON>\'  |  --cenario=<arquivo.json>  |  --preparar'); process.exit(1);
}
const origem = opcao('origem') || 'rxsync-site-2026';
const falhas = new Set([...args.filter(a => a.startsWith('--falhar=')).map(a => a.slice(9)), ...((cenario || {}).falhar || [])]);
// "falhar_vezes": {"Nó": N}: as N primeiras tentativas do nó falham; as novas tentativas são as do próprio nó (retryOnFail).
const falharVezes = { ...((cenario || {}).falhar_vezes || {}) };
const seguir = args.includes('--seguir') || !!(cenario || {}).seguir;
const httpSimulado = [];
// this.helpers.httpRequest dos nós Code: nunca sai para a internet (ver "http" no cenário).
// Memória do workflow ($getWorkflowStaticData): começa com "memoria" do cenário e aparece no fim se não estiver vazia.
const memoria = JSON.parse(JSON.stringify((cenario || {}).memoria || {}));
const ctxCode = { helpers: { httpRequest: async o => {
  const url = String(o.url || ''), cam = url.replace(/^https?:\/\/[^/]+(\/v3)?/, '');
  // Com "mostrar_corpo_http", o corpo mandado também (como no nó HTTP): é o que confere o que vai a um serviço de fora.
  const corpoCode = !(cenario || {}).mostrar_corpo_http || o.body == null ? '' : (typeof o.body === 'object' ? JSON.stringify(o.body) : String(o.body));
  httpSimulado.push(`${o.method || 'GET'} ${url}${corpoCode ? ' · corpo: ' + corpoCode : ''}`);
  const mapa = (cenario || {}).http || {};
  let r = mapa[`${o.method || 'GET'} ${cam}`] ?? mapa[`${o.method || 'GET'} ${url}`];
  if (Array.isArray(r)) r = r.length ? r.shift() : undefined;
  return r || { statusCode: 599, body: {} };
} } };
const cabecalhos = { 'x-rxsync-origem': origem };
for (const a of args.filter(a => a.startsWith('--cabecalho='))) { const t = a.slice(12); const i = t.indexOf(':'); if (i > 0) cabecalhos[t.slice(0, i).trim().toLowerCase()] = t.slice(i + 1).trim(); }
const w = JSON.parse(fs.readFileSync(arquivo, 'utf8'));
const N = Object.fromEntries(w.nodes.map(n => [n.name, n]));
const saidas = {}; const caminho = []; const lotes = {}; const porSaidaNo = {};
// $workflow e $execution (o nó "Conferir erros da rodada" e o "Registrar rodada com sucesso", DEC-349).
const $workflow = { name: w.name, id: w.id, active: w.active }; const $execution = { id: 'simulada', mode: 'integrated' };
const AF = (async () => {}).constructor;
// Como no n8n: isExecuted diz se o nó rodou (sem erro); first, all e item param quando ele não rodou; all(n) é a saída n
// (a de erro de um nó com "continuar pela saída de erro", por exemplo).
// O item pareado (pairedItem do n8n): $('Nó').item é o item daquele nó de onde veio o item que está sendo lido agora
// (o "atual", um por vez: o If, o Switch, o Postgres, o HTTP, o Notificar e o Code "uma vez por item"). Cada item que sai
// de um nó guarda a linhagem (a "linhagem", nó → item): o item que passa igual guarda a dele; o item novo vem do item da
// entrada de mesma posição (mesma quantidade) ou do único item da entrada. Sem linhagem (o Code "uma vez para todos"
// com uma quantidade diferente, os "fixos"), vale o primeiro item, como antes (Pendências do #503, DEC-391).
const linhagem = new WeakMap(); let atual = null;
const $ = nome => {
  const rodou = () => { if (!saidas[nome]) throw new Error(`o nó "${nome}" ainda não rodou`); return saidas[nome]; };
  return { isExecuted: !!saidas[nome], first: () => rodou()[0] || { json: {} },
    all: b => (rodou(), b === undefined ? saidas[nome] : ((porSaidaNo[nome] || [])[b] || [])),
    get item() { rodou(); const par = atual && (linhagem.get(atual) || {})[nome]; return par || saidas[nome][0] || { json: {} }; } };
};
// $fromAI das ferramentas da IA (nós "...Tool", rodados como um nó comum): o valor vem de "ia" no cenário; sem ele, vale o
// padrão da ferramenta; sem padrão, o nó falha (a IA teria de preencher).
const $fromAI = (nome, _descricao, _tipo, padrao) => {
  const ia = (cenario || {}).ia || {};
  if (Object.prototype.hasOwnProperty.call(ia, nome)) return ia[nome];
  if (padrao !== undefined) return padrao;
  throw new Error(`a IA não preencheu "${nome}" (ponha em "ia" no cenário)`);
};
// $now das expressões (só o que os prompts usam: setZone, setLocale e toFormat). O texto é fixo: o cenário confere o
// prompt montado, não a hora.
// SIMULAR_RELOGIO=1 (a prova fixa da assistente, scripts/ia_prova.mjs): o dia e a hora de verdade, em Brasília, no texto.
const $now = { setZone() { return this; }, setLocale() { return this; }, toFormat(f) {
  if (f === 'ZZ') return '-03:00';
  if (process.env.SIMULAR_RELOGIO !== '1') return '(agora)';
  const p = Object.fromEntries(new Intl.DateTimeFormat('pt-BR', { timeZone: 'America/Sao_Paulo', weekday: 'long', day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false }).formatToParts(new Date()).map(x => [x.type, x.value]));
  return `${p.weekday}, ${p.day}/${p.month}/${p.year} ${p.hour}:${p.minute}`; } };
// Expressões do n8n: "={{ ... }}" (valor) ou texto com {{ ... }} no meio.
function avaliar(expr, json, input) {
  if (typeof expr !== 'string') return expr;
  const s = expr.startsWith('=') ? expr.slice(1) : expr;
  const roda = c => new Function('$', '$json', '$input', '$fromAI', '$now', '$workflow', '$execution', 'return (' + c + ');')($, json, input, $fromAI, $now, $workflow, $execution);
  // Um {{ }} só do começo ao fim devolve o valor (número, lista); com mais de um {{ }} (o texto começa e termina com
  // chaves, como um aviso), cada um vira texto, como no n8n.
  const m = s.match(/^\{\{([\s\S]*)\}\}$/);
  return m && !/\}\}[\s\S]*\{\{/.test(m[1]) ? roda(m[1]) : s.replace(/\{\{([\s\S]*?)\}\}/g, (_, c) => String(roda(c)));
}
// A consulta do nó Postgres como o n8n monta (executeQuery do n8n-nodes-base 2.40.2, igual no 3.7.6 para o nó na versão 2.5, a daqui; DEC-495): com "=" na
// frente, a expressão inteira é avaliada; depois, cada {{ }} que estiver no texto é trocado com o replace do JavaScript,
// que lê $', $&, $`, $$ e $< no valor como padrões especiais, e não como texto. Não troque por uma função: a consulta com um
// desses padrões tem de quebrar aqui como quebra na produção.
function montarConsulta(texto, json, input) {
  let q = String(texto || '');
  if (q.startsWith('=')) q = String(avaliar(q, json, input));
  for (const r of q.match(/{{[\s\S]*?}}/g) || []) q = q.replace(r, avaliar('=' + r, json, input));
  return q;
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
// A pilha do n8n 2.x (executionOrder "v1", o addNodeToBeExecuted e o processRunExecutionData do n8n-core): junta os
// destinos de todas as saídas com item, ordena pela posição do destino (y maior primeiro; no empate, x maior primeiro) e
// põe cada um NO TOPO da pilha (unshift); o próximo a rodar é o do topo (shift). Assim o de cima no desenho roda antes,
// e o ramo dele vai até o fim antes do de baixo.
const empilhar = (pilha, nome, porSaida) => {
  const novos = [];
  porSaida.forEach((itens, i) => { if (itens && itens.length) for (const c of proximos(nome, i)) novos.push({ pos: (N[c.node] || {}).position || [0, 0], par: [c.node, itens] }); });
  novos.sort((a, b) => (a.pos[1] < b.pos[1] ? 1 : a.pos[1] > b.pos[1] ? -1 : a.pos[0] > b.pos[0] ? -1 : 0));
  for (const x of novos) pilha.unshift(x.par);
};
// O isSelectQuery do nó Postgres (n8n-nodes-base 2.40.2, 2.50.9 e 3.7.6): tira textos e comentários, separa por ";" e confere
// que o comando de cada parte, fora dos parênteses (o WITH ... UPDATE é UPDATE), é SELECT. Sem nenhuma parte, conta como SELECT.
function ehSelect(q) {
  let o = '', i = 0; const t = String(q);
  while (i < t.length) {
    const c = t[i], d = t[i + 1];
    if (c === '/' && d === '*') { const a = i; let k = 1; i += 2; while (i < t.length && k > 0) { if (t[i] === '/' && t[i + 1] === '*') { k++; i += 2; } else if (t[i] === '*' && t[i + 1] === '/') { k--; i += 2; } else i++; } o += ' '.repeat(i - a); continue; }
    if (c === '-' && d === '-') { const a = i; while (i < t.length && t[i] !== '\n' && t[i] !== '\r') i++; o += ' '.repeat(i - a); continue; }
    if (c === "'" || c === '"') {
      const a = i, esc = c === "'" && /[eE]/.test(t[i - 1] || '') && !/[A-Za-z0-9_$]/.test(t[i - 2] || ''); i++;
      while (i < t.length) { if (esc && t[i] === '\\' && i + 1 < t.length) { i += 2; continue; } if (t[i] === c) { if (t[i + 1] === c) { i += 2; continue; } i++; break; } i++; }
      o += c + ' '.repeat(i - a - 1); continue;
    }
    if (c === '$' && !/[A-Za-z0-9_$\u0080-\uFFFF]/.test(t[i - 1] || '')) {
      const m = t.slice(i).match(/^\$(?:[A-Za-z_\u0080-\uFFFF][A-Za-z0-9_\u0080-\uFFFF]*)?\$/);
      if (m) { const a = i, f = t.indexOf(m[0], i + m[0].length); i = f === -1 ? t.length : f + m[0].length; o += '$' + ' '.repeat(i - a - 1); continue; }
    }
    o += c; i++;
  }
  const partes = o.split(';').map(x => x.trim()).filter(Boolean);
  const comando = p => { let k = 0; for (let j = 0; j < p.length;) { const c = p[j]; if (c === '(') { k++; j++; continue; } if (c === ')') { if (k > 0) k--; j++; continue; }
    if (k === 0 && /[A-Za-z_]/.test(c)) { let e = j; while (e < p.length && /[A-Za-z0-9_]/.test(p[e])) e++; const pal = p.slice(j, e).toUpperCase(); if (['SELECT', 'INSERT', 'UPDATE', 'DELETE', 'MERGE'].includes(pal)) return pal; j = e; continue; } j++; } return null; };
  return !partes.length || partes.every(x => comando(x) === 'SELECT');
}
const comoItens = r => (Array.isArray(r) ? r : r == null ? [] : [r]).map(x => (x && typeof x === 'object' && 'json' in x ? x : { json: x }));

// Nó HTTP simulado: anota o método, o endereço, os nomes dos cabeçalhos (sem o valor) e o corpo montado.
function registrarHttp(n, lista, inp) {
  const p = n.parameters || {};
  for (const it of lista) {
    const ev = v => { try { return avaliar(v, it.json, inp([it])); } catch (e) { return `(não montou: ${e.message})`; } };
    const cab = ((p.headerParameters || {}).parameters || []).map(h => h.name + (String(ev(h.value) ?? '') === '' ? ' (vazio)' : ''));
    const corpo = !(cenario || {}).mostrar_corpo_http ? '' : p.jsonBody ? ((v => typeof v === 'object' ? JSON.stringify(v) : v)(ev(p.jsonBody))) : (p.bodyParameters ? JSON.stringify(Object.fromEntries((p.bodyParameters.parameters || []).map(x => [x.name, ev(x.value)]))) : '');
    httpSimulado.push(`${p.method || 'GET'} ${ev(p.url)}${cab.length ? ' · cabeçalhos: ' + cab.join(', ') : ''}${corpo ? ' · corpo: ' + corpo : ''}`);
  }
}
// Nó "Executar workflow" simulado: anota o workflow chamado e, com "mostrar_corpo_http", os campos (workflowInputs).
const subSimulado = [];
// A resposta simulada da 1ª, 2ª... vez que o nó roda ("_por_vez", DEC-321).
const vezesSimulado = {};
function registrarSub(n, lista, inp) {
  const p = n.parameters || {}, alvo = p.workflowId || {};
  const nome = alvo.cachedResultName || String(alvo.value || '?');
  const campos = (p.workflowInputs || {}).value || null;
  for (const it of lista) {
    const ev = v => { try { return avaliar(v, it.json, inp([it])); } catch (e) { return `(não montou: ${e.message})`; } };
    const corpo = (cenario || {}).mostrar_corpo_http && campos ? JSON.stringify(Object.fromEntries(Object.entries(campos).map(([k, v]) => [k, ev(v)]))) : '';
    subSimulado.push(`sub-workflow ${nome}${corpo ? ' · corpo: ' + corpo : ''}`);
  }
}
// Webhook com "Raw Body": o corpo cru vai junto como arquivo (binary.data, base64), como no n8n.
const comCorpoCru = (no, itens, cru) => (((no || {}).parameters || {}).options || {}).rawBody !== true ? itens : itens.map(i => {
  const json = { ...i.json }; const bruto = cru ?? json._corpo_cru ?? JSON.stringify(json.body ?? {}); delete json._corpo_cru;
  // "_assinar": "<segredo de teste>" assina como o Chatwoot (hora de agora + "_assinar_desvio" segundos), só no teste.
  if (json._assinar) {
    const hora = String(Math.floor(Date.now() / 1000) + Number(json._assinar_desvio || 0));
    const sig = 'sha256=' + createHmac('sha256', String(json._assinar)).update(Buffer.concat([Buffer.from(hora + '.'), Buffer.from(String(bruto), 'utf8')])).digest('hex');
    json.headers = { ...(json.headers || {}), 'x-chatwoot-timestamp': hora, 'x-chatwoot-signature': sig };
  }
  // "_assinar_svix": "whsec_<base64>" assina como o Resend (svix-id, svix-timestamp e svix-signature "v1,<base64>"), só no teste.
  if (json._assinar_svix) {
    const id = 'msg_teste', hora = String(Math.floor(Date.now() / 1000) + Number(json._assinar_desvio || 0));
    const chave = Buffer.from(String(json._assinar_svix).replace(/^whsec_/, ''), 'base64');
    const sig = 'v1,' + createHmac('sha256', chave).update(Buffer.from(`${id}.${hora}.${bruto}`, 'utf8')).digest('base64');
    json.headers = { ...(json.headers || {}), 'svix-id': id, 'svix-timestamp': hora, 'svix-signature': sig };
  }
  delete json._assinar; delete json._assinar_desvio; delete json._assinar_svix;
  return { ...i, json, binary: { data: { data: Buffer.from(String(bruto), 'utf8').toString('base64'), mimeType: 'application/json' } } };
});
// Roda um nó com os itens recebidos. Devolve { porSaida: [[itens da saída 0], [itens da saída 1], ...], vezes }.
async function rodarNo(n, entrada) {
  const tipo = n.type.split('.').pop();
  let lista = n.executeOnce ? entrada.slice(0, 1) : entrada;
  // A ferramenta da IA do 10 e do 13 (DEC-321) lê o que a IA preencheu em $json.entrada: no cenário que começa nela, vem de
  // "ia" (como o antigo $fromAI).
  if ((cenario || {}).ia && n.name === cenario.inicio && ['postgres', 'httpRequest', 'executeWorkflow'].includes(tipo))
    lista = lista.map(it => (it.json && it.json.entrada !== undefined ? it : { ...it, json: { ...(it.json || {}), entrada: cenario.ia } }));
  const inp = itens => { atual = itens.length === 1 ? itens[0] : null; return { first: () => itens[0], all: () => itens, item: itens[0] }; };
  if (tipo === 'code') {
    // this.helpers do nó Code: httpRequest (simulado) e o arquivo do item (Raw Body do Webhook).
    const ctx = { helpers: { ...ctxCode.helpers, getBinaryDataBuffer: async (i, prop) => {
      const b = ((lista[i] || {}).binary || {})[prop];
      if (!b) throw new Error(`o item ${i} não tem o arquivo "${prop}"`);
      return Buffer.from(b.data, 'base64');
    } } };
    const fn = new AF('$', '$input', '$json', '$getWorkflowStaticData', 'require', 'globalThis', 'Date', '$workflow', '$execution', n.parameters.jsCode);
    if (n.parameters.mode === 'runOnceForEachItem') {
      let out = [];
      for (const it of lista) out = out.concat(comoItens(await fn.call(ctx, $, inp([it]), it.json, () => memoria, requireCode, globalCode(), DataCode, $workflow, $execution)));
      return { porSaida: [out], vezes: lista.length };
    }
    return { porSaida: [comoItens(await fn.call(ctx, $, inp(lista), (lista[0] || {}).json || {}, () => memoria, requireCode, globalCode(), DataCode, $workflow, $execution))], vezes: 1 };
  }
  if (tipo === 'if') {
    const sim = [], nao = [];
    for (const it of lista) (n.parameters.conditions.conditions.every(c => condicao(c, it.json, inp([it]))) ? sim : nao).push(it);
    return { porSaida: [sim, nao], vezes: lista.length };
  }
  if (tipo === 'switch') {
    const porSaida = [];
    for (const it of lista) {
      const i = n.parameters.rules.values.findIndex(r => r.conditions.conditions.every(c => condicao(c, it.json, inp([it]))));
      // Sem regra que bata, o item vai à saída extra ("fallbackOutput": "extra"), a última; sem ela, some.
      const j = i >= 0 ? i : (((n.parameters || {}).options || {}).fallbackOutput === 'extra' ? n.parameters.rules.values.length : -1);
      if (j >= 0) (porSaida[j] = porSaida[j] || []).push(it);
    }
    return { porSaida, vezes: lista.length };
  }
  // Agente de IA (o "Agente IA" do 10): com "mostrar_prompt" no cenário, monta as instruções (systemMessage) com os dados
  // do cenário e devolve o texto em "prompt", para o cenário conferir o que a IA recebe. Sem isso, o nó não é simulado.
  // DEC-316 (o teste de ponta a ponta do 10): "simular": {"Agente IA": [{"output": "..."}]} dá a resposta da IA, e a execução
  // segue depois dela como no n8n (sem chamar modelo nenhum).
  if (tipo === 'agent' && ((cenario || {}).simular || {})[n.name] && !(cenario || {}).mostrar_prompt) {
    return { porSaida: [comoItens(cenario.simular[n.name]).slice(0, Math.max(lista.length, 1))], vezes: lista.length, simulado: true };
  }
  if (tipo === 'agent' && (cenario || {}).mostrar_prompt) {
    return { porSaida: [lista.map(it => ({ json: { prompt: String(avaliar(((n.parameters || {}).options || {}).systemMessage || '', it.json, inp([it]))) } }))], vezes: lista.length, simulado: true };
  }
  if (['webhook', 'errorTrigger', 'scheduleTrigger', 'manualTrigger', 'executeWorkflowTrigger'].includes(tipo)) return { porSaida: [lista], vezes: 1 };
  // "Não fazer nada" (noOp): os itens passam como chegaram (a volta do "Um de cada vez" do 23 passa por um deles).
  if (tipo === 'noOp') return { porSaida: [lista], vezes: 1 };
  // Esperar (Wait): aqui não espera; os itens seguem como no n8n depois do tempo (o 52 espera 20 s antes da IA).
  if (tipo === 'wait') return { porSaida: [lista], vezes: 1 };
  // Repetir por lotes (Loop Over Items, splitInBatches v3, como o "Passar um balão por vez" do 10): a primeira entrada
  // guarda os itens e solta o primeiro lote pela saída 1 ("loop"); cada volta do laço junta o que voltou e solta o
  // próximo; sem mais nenhum, solta tudo o que voltou pela saída 0 ("done"), como no n8n.
  if (tipo === 'splitInBatches') {
    const tam = Number((n.parameters || {}).batchSize) || 1;
    let st = lotes[n.name];
    if (!st || st.acabou) st = lotes[n.name] = { fila: [...lista], feitos: [], acabou: false };
    else st.feitos.push(...lista);
    if (st.fila.length) return { porSaida: [[], st.fila.splice(0, tam)], vezes: 1 };
    st.acabou = true;
    return { porSaida: [st.feitos, []], vezes: 1 };
  }
  // Editar campos (Set, versão 3): cada atribuição vira um campo do item (com "incluir os outros campos" quando pedido).
  if (tipo === 'set') {
    const at = ((n.parameters.assignments || {}).assignments) || [];
    const saida = lista.map(it => ({ json: { ...(n.parameters.includeOtherFields ? it.json : {}),
      ...Object.fromEntries(at.map(a => [a.name, avaliar(a.value, it.json, inp([it]))])) } }));
    // As instruções da IA do 10 e do 13 (DEC-321): com "mostrar_prompt" no cenário, o "Montar as instruções" devolve
    // também o texto em "prompt", como o antigo nó de agente.
    if ((cenario || {}).mostrar_prompt && /^Montar as instruções/.test(n.name)) for (const x of saida) x.json.prompt = String(x.json.sistema || '');
    return { porSaida: [saida], vezes: lista.length };
  }
  // "Parar com erro" (Stop and Error): a execução termina com erro e o n8n chama o workflow de erro (01).
  if (tipo === 'stopAndError') { const e = new Error('parou com erro, vai para o workflow de erro (01): ' + avaliar(n.parameters.errorMessage, lista[0].json, inp(lista))); e.paradaDeErro = true; throw e; }
  // "simular": {"Nó": {"_por_vez": [r1, r2, ...]}}: a resposta da 1ª vez que o nó roda, da 2ª etc. (a volta das
  // ferramentas do 10 e do 13, DEC-321, pede ao 08 várias vezes); depois da última, repete a última.
  let simulada = ((cenario || {}).simular || {})[n.name];
  if (simulada && typeof simulada === 'object' && Array.isArray(simulada._por_vez)) {
    const k = vezesSimulado[n.name] = (vezesSimulado[n.name] || 0) + 1;
    simulada = simulada._por_vez[Math.min(k, simulada._por_vez.length) - 1];
  }
  if (simulada && tipo === 'httpRequest') registrarHttp(n, lista, inp);
  // Ferramenta da IA "Call n8n Workflow Tool" (toolWorkflow, como as do 10, DEC-296): como um sub-workflow, com o $fromAI de "ia".
  if (tipo === 'executeWorkflow' || tipo === 'toolWorkflow') registrarSub(n, lista, inp);
  // "ecoar_entrada": ["pedido", "estado"]: o sub-workflow simulado devolve também esses campos da entrada, como o 08 faz
  // (DEC-321), para a volta das ferramentas do 10 e do 13 seguir com a conversa.
  if (simulada && tipo === 'executeWorkflow' && Array.isArray((cenario || {}).ecoar_entrada)) {
    const v = ((n.parameters.workflowInputs || {}).value) || {}, it0 = lista[0] || { json: {} };
    const eco = Object.fromEntries(cenario.ecoar_entrada.filter(k => k in v).map(k => [k, avaliar(v[k], it0.json, inp([it0]))]));
    return { porSaida: [comoItens(simulada).slice(0, Math.max(lista.length, 1)).map(x => ({ ...x, json: { ...eco, ...x.json } }))], vezes: lista.length, simulado: true };
  }
  if (simulada && ['httpRequest', 'executeWorkflow', 'toolWorkflow'].includes(tipo)) return { porSaida: [comoItens(simulada).slice(0, Math.max(lista.length, 1))], vezes: lista.length, simulado: true };
  // Sem esperar o sub-workflow, o n8n devolve os próprios itens que entraram no nó. Aqui eles saem iguais; no n8n de
  // verdade, saem com os campos do "workflowInputs" (categoria e texto) por cima e sem os marcados como "removed" no
  // schema. Nenhum nó depois de um "Notificar" lê esses campos, então a diferença não muda o cenário.
  if (tipo === 'executeWorkflow' && ((n.parameters || {}).options || {}).waitForSubWorkflow === false) return { porSaida: [lista], vezes: lista.length, simulado: true };
  if (tipo === 'executeWorkflow' || tipo === 'toolWorkflow') return { porSaida: [lista.map(() => ({ json: { simulado: 'subworkflow' } }))], vezes: lista.length, simulado: true };
  // Ferramenta da IA em HTTP (httpRequestTool): como um nó HTTP, com o $fromAI de "ia".
  if (tipo === 'httpRequest' || tipo === 'httpRequestTool') { registrarHttp(n, lista, inp); return { porSaida: [lista.map(() => ({ json: { simulado: 'http' } }))], vezes: lista.length, simulado: true }; }
  if (tipo === 'postgres' || tipo === 'postgresTool') {
    let out = []; const consultas = [];
    const lote = (n.parameters.options || {}).queryBatching || 'single';
    for (const it of lista) {
      const q = montarConsulta(n.parameters.query, it.json, inp([it]));
      // Como o n8n: a lista vai como está; o texto (o "={{ $('X').item.json.cliente_id }}" do "Apagar agenda no Postgres"
      // do 25 e do 31) é separado pelas vírgulas, cada valor sem os espaços das pontas; outro valor vira uma lista de um.
      const bruto = avaliar((n.parameters.options || {}).queryReplacement || '={{ [] }}', it.json, inp([it]));
      const p = Array.isArray(bruto) ? bruto : typeof bruto === 'string' ? bruto.split(',').map(v => v.trim()) : bruto == null ? [] : [bruto];
      const linhas = (await db.query(q, p)).rows; consultas.push(q);
      // "independently" e "transaction": sem linha e sem ser só SELECT, um {success: true} por item.
      if (lote !== 'single' && !linhas.length && !ehSelect(q)) out.push({ json: { success: true } });
      else out = out.concat(linhas.map(x => ({ json: x })));
    }
    // "single" (o padrão): o n8n roda as consultas juntas; nenhuma linha e alguma que não é só SELECT, um {success: true} só.
    if (lote === 'single' && !out.length && consultas.length && !consultas.every(ehSelect)) out = [{ json: { success: true } }];
    if (!out.length && n.alwaysOutputData) out = [{ json: {} }];
    return { porSaida: [out], vezes: lista.length };
  }
  return null;
}

let resposta, erro, parada, codigoResposta, ultimoNo;
try {
  let pilha;
  if (cenario) {
    // "fixos": {"Nó": [...]} é a saída normal; {"Nó": {"_saidas": [[...], [...]]}} dá cada saída (a 1, a de erro).
    for (const [nome, itens] of Object.entries(cenario.fixos || {})) {
      if (itens && Array.isArray(itens._saidas)) { porSaidaNo[nome] = itens._saidas.map(comoItens); saidas[nome] = porSaidaNo[nome].flat(); }
      else saidas[nome] = comoItens(itens);
    }
    pilha = [[cenario.inicio, comCorpoCru(N[cenario.inicio], comoItens(cenario.itens || [{}]))]];
  } else {
    const inicio = w.nodes.find(n => n.type.endsWith('.webhook'));
    saidas[inicio.name] = comCorpoCru(inicio, [{ json: { body: JSON.parse(corpo), headers: cabecalhos } }], corpo);
    caminho.push(inicio.name);
    pilha = []; empilhar(pilha, inicio.name, [saidas[inicio.name]]);
  }
  while (pilha.length && (seguir || resposta === undefined) && !parada) {
    // O do topo da pilha. O "Conferir erros da rodada" (DEC-349) é o último ramo de cada gatilho e fica abaixo de todos
    // os nós: pela ordem do n8n (DEC-360), só roda depois de todo o resto, sem regra especial aqui.
    const [nome, entrada] = pilha.shift(); const n = N[nome];
    if (!n) throw new Error(`nó "${nome}" não existe`);
    const tipo = n.type.split('.').pop();
    atual = null;
    if (tipo === 'respondToWebhook') {
      atual = entrada[0] || null;
      const b = avaliar(n.parameters.responseBody, entrada[0].json, { first: () => entrada[0], all: () => entrada });
      if (resposta === undefined) resposta = typeof b === 'string' ? JSON.parse(b) : b;
      if (codigoResposta === undefined && (n.parameters.options || {}).responseCode !== undefined) codigoResposta = avaliar(n.parameters.options.responseCode, entrada[0].json, { first: () => entrada[0], all: () => entrada });
      caminho.push(nome); saidas[nome] = entrada;
      if (!seguir) break;
      empilhar(pilha, nome, [entrada]);
      continue;
    }
    let r, falhou = '', tentou = 1;
    try {
      const vezesNo = n.retryOnFail ? Math.min(Math.max(n.maxTries || 3, 2), 5) : 1;   // os limites do n8n: de 2 a 5
      while (falharVezes[nome] > 0) {
        falharVezes[nome]--;
        if (tentou >= vezesNo) throw new Error(`falha simulada na tentativa ${tentou} de ${vezesNo}`);
        tentou++;
      }
      if (falhas.has(nome)) throw new Error('falha simulada (--falhar)');
      r = await rodarNo(n, entrada);
    } catch (e) {
      // Regra do nó no n8n: continuar pela saída de erro, continuar pela saída normal, ou parar a execução.
      if (e.paradaDeErro) { caminho.push(nome); throw e; }
      falhou = e.message;
      if (n.onError === 'continueErrorOutput') r = { porSaida: [[], entrada.map(i => ({ json: { ...i.json, error: e.message } }))], vezes: 1 };
      else if (n.onError === 'continueRegularOutput') r = { porSaida: [entrada.map(() => ({ json: { error: e.message } }))], vezes: 1 };
      else throw new Error(`o nó "${nome}" falhou (${e.message}) e não tem "continuar se falhar": a execução para aqui`);
    }
    if (!r) { caminho.push(nome + ' (não simulado)'); continue; }
    saidas[nome] = r.porSaida.flat().filter(Boolean); porSaidaNo[nome] = r.porSaida; ultimoNo = nome;
    // A linhagem de cada item que saiu (o item pareado, ver o "$" lá em cima).
    for (const saida of r.porSaida) (saida || []).forEach((x, i) => {
      if (!x || typeof x !== 'object') return;
      const fonte = entrada.includes(x) ? x : saida.length === entrada.length ? entrada[i] : entrada.length === 1 ? entrada[0] : null;
      linhagem.set(x, { ...((fonte && linhagem.get(fonte)) || {}), [nome]: x });
    });
    const usadas = r.porSaida.map((x, i) => (x && x.length ? i : -1)).filter(i => i >= 0);
    const info = `${r.vezes > 1 ? ` ×${r.vezes}` : ''}${tipo === 'if' || tipo === 'switch' ? ` [saída ${usadas.join(',') || 'nenhuma'}]` : ''}`;
    caminho.push(nome + info + (falhou ? ' ✗ FALHOU, seguiu' + (n.onError === 'continueErrorOutput' ? ' pela saída de erro' : '') : '') + (r.simulado ? ' (simulado)' : '') + (tentou > 1 && !falhou ? ` (na ${tentou}ª tentativa)` : ''));
    if (cenario && nome === cenario.ate) { parada = nome; break; }
    empilhar(pilha, nome, r.porSaida);
  }
} catch (e) { erro = e.message; }
// SIMULAR_SAIDA=arquivo: o que saiu de cada nó, em JSON, para outro script continuar daqui (a prova fixa da assistente).
if (process.env.SIMULAR_SAIDA) fs.writeFileSync(process.env.SIMULAR_SAIDA, JSON.stringify({ saidas: Object.fromEntries(Object.entries(saidas).map(([k, v]) => [k, (v || []).map(i => i.json)])), caminho, parada, erro, http: httpSimulado }));
await db.end();
console.log('Caminho: ' + caminho.join(' → '));
if (Object.keys(memoria).length) console.log('Memória do workflow: ' + JSON.stringify(memoria));
if (httpSimulado.length) console.log('HTTP simulado (na ordem):\n' + httpSimulado.map(t => '  🌐 ' + t).join('\n'));
if (subSimulado.length) console.log('Sub-workflow simulado (na ordem):\n' + subSimulado.map(t => '  ↪ ' + t).join('\n'));
// A página já recebeu a resposta antes do erro (ex.: o workflow responde "indisponivel" e só depois para com o alerta).
if (erro && resposta !== undefined) console.log('Resposta (já enviada antes do erro): ' + JSON.stringify(resposta));
if (erro) console.log('❌ Erro: ' + erro);
else if (parada) console.log(`Saída de "${parada}" (${saidas[parada].length} item(ns)): ` + JSON.stringify(saidas[parada].map(i => i.json)));
// Sub-workflow (o gatilho "When Executed by Another Workflow", DEC-148 e DEC-296): quem chama recebe o que sai do último nó que rodou.
else if (resposta === undefined && cenario && /executeWorkflowTrigger$/.test((N[cenario.inicio] || {}).type || '') && ultimoNo)
  console.log(`Resposta ao chamador (o último nó, "${ultimoNo}"): ` + JSON.stringify(saidas[ultimoNo].map(i => i.json)));
else console.log('Resposta: ' + JSON.stringify(resposta));
if (codigoResposta !== undefined) console.log('Código da resposta: ' + codigoResposta);
// Sai só depois de a saída toda ir embora: com uma resposta grande (centenas de consultas), sair na hora a cortava no meio.
process.stdout.write('', () => process.exit(erro ? 1 : 0));
