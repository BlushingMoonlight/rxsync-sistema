// Troca o "Agente IA" do 10 e o "Agente IA (dono)" do 13 (o nó de agente do n8n, com o modelo da OpenAI) por uma volta
// feita de nós comuns que pede cada resposta ao workflow 08 ("Perguntar à IA"): o Claude, com o cache de verdade, e a
// outro modelo dele de reserva (DEC-321, DEC-606; ADR 0017, item 10). O nó de agente não serve: ele não põe o ponto de
// cache no texto fixo nem devolve o consumo do cache.
//
// O que muda em cada workflow (o resto fica igual):
//   - "Montar as instruções" (Editar campos): as mesmas instruções (systemMessage) e a mesma mensagem (text) do agente.
//     As linhas que mudam a cada mensagem (a hora, a conversa, a primeira resposta, a última pergunta e os avisos desta
//     mensagem) passam para o fim, depois da linha "O QUE VALE SÓ PARA ESTA MENSAGEM": o 08 põe o ponto de cache antes
//     dela, e o texto fixo (as instruções e o que a clínica cadastrou) fica igual em toda chamada;
//   - "Montar o pedido à IA": o pedido no formato da OpenAI (o que o 08 recebe), com as ferramentas do agente (o nome, a
//     descrição e os campos de cada $fromAI), uma por vez;
//   - "Perguntar à IA" (Executar workflow → 08) → "Ver a resposta da IA" → "A IA pediu ferramenta?":
//       sim → "Qual ferramenta a IA pediu?" → a ferramenta (o mesmo nó, agora comum: o Postgres, o HTTP ou o "Executar
//             workflow", com o $fromAI trocado pelo que a IA pediu, em $json.entrada) → "Devolver o resultado à IA" → de
//             novo o "Perguntar à IA";
//       não → "Agente IA" (o mesmo nome: devolve output e intermediateSteps, como o agente, para os nós de depois).
//   - o limite de voltas é o do agente (o maxIterations, ou 10); na última, a IA responde sem ferramentas.
//
// Uso: node scripts/ia_agente_claude.mjs            (troca no 10 e no 13; não faz nada no que já foi trocado)
//      node scripts/ia_agente_claude.mjs --conferir (só diz se falta trocar; sai com erro se faltar)
// Roda de novo depois de um PR que mexa no agente (por exemplo, um PR antigo que ainda tenha o nó de agente).
import fs from 'node:fs'; import { randomUUID } from 'node:crypto';

export const MARCA = 'O QUE VALE SÓ PARA ESTA MENSAGEM';
export const ALVOS = [
  { arquivo: 'n8n/10 - Atendimento - IA de atendimento.json', agente: 'Agente IA', s: '', origem: '10', cliente: "$('Ler cadastro').first().json.cliente_id",
    // Linhas das instruções que mudam a cada mensagem (vão para o fim, depois da MARCA).
    muda: l => /\$now\b|\$json\.(primeira|ultima_pergunta_txt|historico|recon_txt|tipo_visita_txt|empilhar_txt|medicos_txt|aviso_repeticao)\b/.test(l) },
  { arquivo: 'n8n/13 - Atendimento - Assistente de gestão.json', agente: 'Agente IA (dono)', s: ' (dono)', origem: '13', cliente: "$('Achar cliente').first().json.cliente_id",
    muda: l => /\$now\b|\.json\.agora_txt\b/.test(l) }
];
export const nomes = s => ({ instrucoes: 'Montar as instruções' + s, pedido: 'Montar o pedido à IA' + s, perguntar: 'Perguntar à IA' + s,
  ver: 'Ver a resposta da IA' + s, pediu: 'A IA pediu ferramenta?' + s, qual: 'Qual ferramenta a IA pediu?' + s, devolver: 'Devolver o resultado à IA' + s });

// Os $fromAI de um nó: [{ chave, descricao, tipo, padrao (texto do padrão, ou undefined) }].
export function camposDaIa(texto) {
  const out = [];
  const re = /\$fromAI\(\s*'([^']+)'\s*(?:,\s*'((?:[^'\\]|\\.)*)')?\s*(?:,\s*'(\w+)')?\s*(?:,\s*([^)]*?))?\s*\)/g;
  for (const m of texto.matchAll(re)) if (!out.some(c => c.chave === m[1])) out.push({ chave: m[1], descricao: (m[2] || '').replace(/\\'/g, "'"), tipo: m[3] || 'string', padrao: m[4] === undefined || m[4] === '' ? undefined : m[4] });
  return out;
}
const trocarFromAI = v => typeof v === 'string' ? v.replace(/\$fromAI\(\s*'([^']+)'\s*(?:,\s*'(?:[^'\\]|\\.)*')?\s*(?:,\s*'\w+')?\s*(?:,\s*([^)]*?))?\s*\)/g,
  (_, k, p) => p === undefined || p === '' ? `(($json.entrada || {})[${JSON.stringify(k)}] ?? null)` : `(($json.entrada || {})[${JSON.stringify(k)}] ?? ${p})`) :
  Array.isArray(v) ? v.map(trocarFromAI) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, trocarFromAI(x)])) : v;

// As instruções com as linhas que mudam no fim. O título logo acima de uma linha que muda (uma linha só de maiúsculas, como
// "DATA E HORA" e "CONVERSA ATÉ AGORA") vai junto.
export function reordenar(sistema, muda) {
  if (sistema.includes('\n' + MARCA + '\n')) return sistema;
  const linhas = sistema.split('\n'); const fica = [], vai = [];
  for (let i = 0; i < linhas.length; i++) {
    const l = linhas[i];
    if (muda(l)) {
      const t = fica[fica.length - 1];
      if (t !== undefined && /^[A-ZÁÂÃÉÊÍÓÔÕÚÇ][A-ZÁÂÃÉÊÍÓÔÕÚÇ ()]+$/.test(t.trim())) { vai.push('', fica.pop()); }
      vai.push(l);
    } else fica.push(l);
  }
  if (!vai.length) return sistema;
  while (fica.length && fica[fica.length - 1].trim() === '') fica.pop();
  return fica.join('\n') + '\n\n' + MARCA + '\n' + vai.join('\n').replace(/^\n+/, '') + '\n';
}

const PEDIDO = (ferramentas, max) => String.raw`// O pedido à IA (DEC-321), no formato "chat" (o da OpenAI), que o 08 recebe e manda ao Claude (ou ao outro modelo dele, de reserva). Gerado
// pelo scripts/ia_agente_claude.mjs: as ferramentas são as do antigo nó de agente (o nome, a descrição e os campos).
// As instruções vão em duas mensagens de sistema: a primeira é o texto fixo (o ponto de cache do 08 fica no fim dela); a
// segunda, o que vale só para esta mensagem (depois da linha "${MARCA}").
const FERRAMENTAS = ${JSON.stringify(ferramentas)};
const sistema = String($json.sistema || '');
const i = sistema.indexOf('\n${MARCA}\n');
const fixo = i >= 0 ? sistema.slice(0, i) : sistema, muda = i >= 0 ? sistema.slice(i + 1) : '';
const messages = [{ role: 'system', content: fixo }];
if (muda.trim()) messages.push({ role: 'system', content: muda });
messages.push({ role: 'user', content: String($json.mensagem || '').trim() || '(sem texto)' });
const pedido = { messages, tools: FERRAMENTAS.map(f => ({ type: 'function', function: { name: f.nome, description: f.descricao, parameters: f.campos } })), tool_choice: 'auto', reasoning_effort: 'none' };
return [{ json: { pedido, estado: { volta: 0, max: ${max}, passos: [] } } }];
`;

const VER = (ferramentas, s) => String.raw`// A resposta da IA (DEC-321): a mensagem nova entra na conversa (com o _claude, o conteúdo inteiro do Claude, que volta
// como veio). Se a IA pediu uma ferramenta (uma por vez), ela segue para o "Qual ferramenta a IA pediu?" com o que a IA
// preencheu em entrada; faltando um campo obrigatório ou com um nome desconhecido, a ferramenta não roda e a IA recebe o
// erro. Sem ferramenta, ou no limite de voltas, a resposta vai ao "Agente IA${s}".
const OBRIGATORIOS = ${JSON.stringify(Object.fromEntries(ferramentas.map(f => [f.nome, f.campos.required || []])))};
const ped = $json.pedido || {}, est = $json.estado || {};
const m = ((((($json.resposta || {}).body) || {}).choices || [])[0] || {}).message;
if (!m || typeof m !== 'object') throw new Error('a IA não respondeu (08)');
const chamadas = Array.isArray(m.tool_calls) ? m.tool_calls.slice(0, 1) : [];
const msg = { ...m }; if (chamadas.length) msg.tool_calls = chamadas; else delete msg.tool_calls;
const pedido = { ...ped, messages: [...(ped.messages || []), msg] };
if (!chamadas.length || est.volta >= est.max) return [{ json: { fim: true, output: String(m.content || ''), estado: est } }];
const c = chamadas[0], nome = String((c.function || {}).name || '');
let entrada = {}; try { entrada = JSON.parse((c.function || {}).arguments || '{}'); } catch (e) { entrada = {}; }
if (!entrada || typeof entrada !== 'object' || Array.isArray(entrada)) entrada = {};
let ferramenta = nome, problema = '';
if (!Object.prototype.hasOwnProperty.call(OBRIGATORIOS, nome)) { ferramenta = '__nenhuma'; problema = 'Ferramenta desconhecida: ' + nome.slice(0, 60) + '.'; }
else { const falta = OBRIGATORIOS[nome].filter(k => entrada[k] === undefined || entrada[k] === null); if (falta.length) { ferramenta = '__nenhuma'; problema = 'Faltou preencher: ' + falta.join(', ') + '.'; } }
return [{ json: { fim: false, ferramenta, nome, entrada, chamada_id: String(c.id || ''), problema, pedido, estado: est } }];
`;

const DEVOLVER = s => String.raw`// O resultado da ferramenta volta à IA (DEC-321): entra na conversa e nos passos (o intermediateSteps do antigo agente:
// a ferramenta, o que a IA pediu e o resultado em texto JSON), e a volta seguinte começa. Na última volta, a IA responde
// sem ferramentas.
const v = $('Ver a resposta da IA${s}').first().json;
const itens = $input.all().map(i => i.json).filter(j => j && Object.keys(j).length);
let obs = v.ferramenta === '__nenhuma' ? JSON.stringify([{ ok: false, erro: v.problema }]) : JSON.stringify(itens);
if (obs.length > 12000) obs = obs.slice(0, 12000) + ' … (resultado cortado)';
const est = v.estado || {}, volta = (Number(est.volta) || 0) + 1;
const pedido = { ...v.pedido, messages: [...v.pedido.messages, { role: 'tool', tool_call_id: v.chamada_id, content: obs }] };
if (volta >= (Number(est.max) || 10)) pedido.tool_choice = 'none';
const passos = [...(est.passos || []), { action: { tool: v.nome, toolInput: v.entrada, log: '' }, observation: obs }];
return [{ json: { pedido, estado: { ...est, volta, passos } } }];
`;

const FIM = String.raw`// A resposta final da IA, no formato do antigo nó de agente (output e intermediateSteps), para os nós de depois (DEC-321).
const e = $json.estado || {};
return [{ json: { output: String($json.output || ''), intermediateSteps: Array.isArray(e.passos) ? e.passos : [] } }];
`;

const se = expr => ({ conditions: { options: { caseSensitive: true, leftValue: '', typeValidation: 'loose', version: 2 }, conditions: [{ id: randomUUID(), leftValue: expr, rightValue: '', operator: { type: 'boolean', operation: 'true', singleValue: true } }], combinator: 'and' }, looseTypeValidation: true, options: {} });

export function converter(w, alvo) {
  const A = w.nodes.find(n => n.name === alvo.agente && /\.agent$/.test(n.type));
  if (!A) return false;
  const N = nomes(alvo.s);
  const ligadosA = (tipo) => Object.entries(w.connections).filter(([, v]) => (v[tipo] || []).flat().some(c => c && c.node === A.name)).map(([k]) => k);
  const modelos = ligadosA('ai_languageModel'), ferramentasNos = ligadosA('ai_tool').map(k => w.nodes.find(n => n.name === k));
  const [ax, ay] = A.position;
  // As ferramentas: o nome, a descrição e os campos (de cada $fromAI).
  const TIPO = { string: 'string', number: 'number', boolean: 'boolean', json: 'object' };
  const ferramentas = ferramentasNos.map(n => {
    const folhas = []; const junta = v => typeof v === 'string' ? folhas.push(v) : v && typeof v === 'object' ? Object.values(v).forEach(junta) : 0; junta(n.parameters);
    const campos = camposDaIa(folhas.join('\n'));
    return { nome: n.name, descricao: String(n.parameters.toolDescription || n.parameters.description || ''),
      campos: { type: 'object', properties: Object.fromEntries(campos.map(c => [c.chave, { type: TIPO[c.tipo] || 'string', description: c.descricao }])),
        required: campos.filter(c => c.padrao === undefined).map(c => c.chave) } };
  });
  const max = Number((A.parameters.options || {}).maxIterations) || 10;
  const sistema = reordenar(String((A.parameters.options || {}).systemMessage || ''), alvo.muda);
  const novo = (name, type, typeVersion, parameters, pos, extra = {}) => ({ id: randomUUID(), name, type, typeVersion, position: pos, parameters, ...extra });
  const nInstr = novo(N.instrucoes, 'n8n-nodes-base.set', 3.4, { assignments: { assignments: [
    { id: randomUUID(), name: 'sistema', value: sistema, type: 'string' },
    { id: randomUUID(), name: 'mensagem', value: A.parameters.text, type: 'string' }] }, options: {} }, [ax - 440, ay]);
  const nPed = novo(N.pedido, 'n8n-nodes-base.code', 2, { jsCode: PEDIDO(ferramentas, max) }, [ax - 220, ay]);
  const nPerg = novo(N.perguntar, 'n8n-nodes-base.executeWorkflow', 1.2, { source: 'database',
    workflowId: { __rl: true, mode: 'id', value: 'nome:08 - Sistema - Perguntar à IA' },
    workflowInputs: { mappingMode: 'defineBelow', value: { origem: `={{ '${alvo.origem}' }}`, cliente_id: `={{ ${alvo.cliente} }}`, pedido: '={{ $json.pedido }}', estado: '={{ $json.estado }}' },
      matchingColumns: [], schema: [['origem', 'string'], ['cliente_id', 'string'], ['pedido', 'object'], ['estado', 'object']].map(([id, type]) => ({ id, displayName: id, required: false, defaultMatch: false, display: true, canBeUsedToMatch: true, type, removed: false })),
      attemptToConvertTypes: false, convertFieldsToString: false },
    mode: 'once', options: { waitForSubWorkflow: true } }, [ax, ay], A.onError ? { onError: A.onError } : {});
  const nVer = novo(N.ver, 'n8n-nodes-base.code', 2, { jsCode: VER(ferramentas, alvo.s) }, [ax + 220, ay]);
  const nPediu = novo(N.pediu, 'n8n-nodes-base.if', 2.2, se('={{ $json.fim === false }}'), [ax + 440, ay]);
  const nQual = novo(N.qual, 'n8n-nodes-base.switch', 3.2, { rules: { values: ferramentas.map(f => ({ conditions: { options: { caseSensitive: true, leftValue: '', typeValidation: 'loose', version: 2 },
    conditions: [{ id: randomUUID(), leftValue: '={{ $json.ferramenta }}', rightValue: f.nome, operator: { type: 'string', operation: 'equals' } }], combinator: 'and' }, renameOutput: true, outputKey: f.nome })) },
    options: { fallbackOutput: 'extra', renameFallbackOutput: 'nenhuma' } }, [ax + 660, ay + 300]);
  const nDev = novo(N.devolver, 'n8n-nodes-base.code', 2, { jsCode: DEVOLVER(alvo.s) }, [ax + 1100, ay + 300]);
  const nFim = novo(A.name, 'n8n-nodes-base.code', 2, { jsCode: FIM }, [ax + 660, ay - 200]);
  // As ferramentas viram nós comuns, com o mesmo nome, a mesma credencial e o mesmo id.
  for (const n of ferramentasNos) {
    const p = trocarFromAI(JSON.parse(JSON.stringify(n.parameters)));
    if (/postgresTool$/.test(n.type)) { delete p.descriptionType; delete p.toolDescription; n.type = 'n8n-nodes-base.postgres'; }
    else if (/httpRequestTool$/.test(n.type)) { delete p.toolDescription; delete p.optimizeResponse; n.type = 'n8n-nodes-base.httpRequest'; }
    else if (/toolWorkflow$/.test(n.type)) {
      n.type = 'n8n-nodes-base.executeWorkflow'; n.typeVersion = 1.2;
      n.parameters = { source: 'database', workflowId: p.workflowId, workflowInputs: p.workflowInputs, mode: 'once', options: { waitForSubWorkflow: true } };
    } else throw new Error(`ferramenta de tipo não previsto: ${n.name} (${n.type})`);
    if (!/executeWorkflow$/.test(n.type)) n.parameters = p;
    n.alwaysOutputData = true; n.onError = 'continueRegularOutput';
    n.position = [n.position[0], n.position[1] + 400];
  }
  // As ligações: quem chegava no agente chega no "Montar as instruções"; o que saía do agente sai do "Agente IA" novo
  // (a saída normal) ou do "Perguntar à IA" (a saída de erro, quando o agente tinha).
  for (const v of Object.values(w.connections)) for (const t of Object.keys(v)) v[t] = (v[t] || []).map(o => (o || []).map(c => (c && c.node === A.name && t === 'main' ? { ...c, node: N.instrucoes } : c)));
  const saidaA = (w.connections[A.name] || {}).main || [];
  delete w.connections[A.name];
  for (const k of [...modelos, ...ferramentasNos.map(n => n.name)]) { if (w.connections[k]) { delete w.connections[k].ai_tool; delete w.connections[k].ai_languageModel; if (!Object.keys(w.connections[k]).length) delete w.connections[k]; } }
  const liga = (de, para, i = 0) => { const c = w.connections[de] = w.connections[de] || {}; c.main = c.main || []; while (c.main.length <= i) c.main.push([]); c.main[i].push({ node: para, type: 'main', index: 0 }); };
  liga(N.instrucoes, N.pedido); liga(N.pedido, N.perguntar); liga(N.perguntar, N.ver); liga(N.ver, N.pediu);
  liga(N.pediu, N.qual, 0); liga(N.pediu, A.name, 1);
  ferramentas.forEach((f, i) => { liga(N.qual, f.nome, i); liga(f.nome, N.devolver); });
  liga(N.qual, N.devolver, ferramentas.length);
  liga(N.devolver, N.perguntar);
  w.connections[A.name] = { main: [saidaA[0] || []] };
  if (saidaA[1] && saidaA[1].length) w.connections[N.perguntar].main[1] = saidaA[1];
  w.nodes = w.nodes.filter(n => n.name !== A.name && !modelos.includes(n.name));
  w.nodes.push(nInstr, nPed, nPerg, nVer, nPediu, nQual, nDev, nFim);
  return true;
}

// A nota no workflow (o que a volta faz). A última linha diz se a credencial do Claude já existe: o
// scripts/ia_credencial.mjs troca "a criar" por "criada" no mesmo PR que grava o id no 08 e no 09, para a publicação levar
// este workflow junto (a publicação só leva os arquivos que mudaram).
export const CREDENCIAL_A_CRIAR = 'Credencial do Claude (no 08 e no 09): a criar.';
export function garantirNota(w, alvo) {
  const nome = 'Nota: IA' + alvo.s; if (w.nodes.some(n => n.name === nome)) return false;
  const N = nomes(alvo.s), ref = w.nodes.find(n => n.name === N.perguntar); if (!ref) return false;
  w.nodes.push({ id: randomUUID(), name: nome, type: 'n8n-nodes-base.stickyNote', typeVersion: 1, position: [ref.position[0] - 480, ref.position[1] - 420],
    parameters: { width: 620, height: 380, color: 4, content: `## A IA (DEC-321)

"${N.instrucoes}" → "${N.pedido}" → "${N.perguntar}" (o 08: o Claude, com o cache de verdade, e outro modelo dele de reserva) → "${N.ver}".

Se a IA pediu uma ferramenta: "${N.qual}" → a ferramenta (o nó com o nome dela, com o que a IA preencheu em \`$json.entrada\`) → "${N.devolver}" → de novo o "${N.perguntar}". Uma ferramenta por vez; no limite de voltas, a IA responde sem ferramentas.

Sem ferramenta: "${alvo.agente}" devolve a resposta (output e intermediateSteps, como o antigo nó de agente).

As instruções: o texto fixo primeiro; o que muda a cada mensagem depois da linha "${MARCA}" (o ponto de cache do 08 fica antes dela). Gerado pelo scripts/ia_agente_claude.mjs.

${CREDENCIAL_A_CRIAR}` } });
  return true;
}

if (process.argv[1] && process.argv[1].endsWith('ia_agente_claude.mjs')) {
  const conferir = process.argv.includes('--conferir'); let falta = 0;
  for (const alvo of ALVOS) {
    const w = JSON.parse(fs.readFileSync(alvo.arquivo, 'utf8'));
    const tem = w.nodes.some(n => n.name === alvo.agente && /\.agent$/.test(n.type));
    if (!tem) {
      if (!conferir && garantirNota(w, alvo)) { fs.writeFileSync(alvo.arquivo, JSON.stringify(w, null, 2) + '\n'); console.log(`✓ ${alvo.arquivo}: nota da IA posta`); }
      else console.log(`✓ ${alvo.arquivo}: já pede ao 08`);
      continue;
    }
    if (conferir) { console.log(`✗ ${alvo.arquivo}: o "${alvo.agente}" ainda é o nó de agente (rode node scripts/ia_agente_claude.mjs)`); falta++; continue; }
    converter(w, alvo); garantirNota(w, alvo);
    fs.writeFileSync(alvo.arquivo, JSON.stringify(w, null, 2) + '\n');
    console.log(`✓ ${alvo.arquivo}: trocado`);
  }
  process.exit(falta ? 1 : 0);
}
