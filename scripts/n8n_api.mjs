// Conversa com a API pública do n8n (Settings › n8n API). Usa N8N_URL e N8N_API_KEY.
import { comRetentativa } from './retentativa.mjs';
export const BASE = (process.env.N8N_URL || '').replace(/\/+$/, '');
const KEY = process.env.N8N_API_KEY || '';

export function exigirConfig() {
  if (!BASE || !KEY) throw new Error('Faltam os secrets N8N_URL e/ou N8N_API_KEY no GitHub (Settings › Secrets and variables › Actions).');
}

// { repetir: true }: na falha de rede e no 502/503/504, tenta de novo com espera crescente (DEC-387,
// scripts/retentativa.mjs). Só para o pedido que pode ser repetido sem efeito dobrado (ler, gravar por cima com PUT,
// ligar, desligar). O POST /workflows, que cria um workflow, só pela criarWorkflow (abaixo), que confere antes de repetir.
// { antesDeNovo }: antes de cada nova tentativa; se devolver algo, esse é o resultado e o pedido não vai de novo.
export async function api(metodo, caminho, corpo, { repetir = false, antesDeNovo } = {}) {
  const pedir = async () => {
    const r = await fetch(BASE + '/api/v1' + caminho, {
      method: metodo,
      headers: { 'X-N8N-API-KEY': KEY, 'Content-Type': 'application/json', accept: 'application/json' },
      body: corpo === undefined ? undefined : JSON.stringify(corpo),
    });
    return { r, status: r.status, txt: await r.text() };
  };
  const conferir = antesDeNovo && (async t => { const j = await antesDeNovo(t); return j === undefined ? undefined : { pronto: j }; });
  const res = repetir ? await comRetentativa(`n8n ${metodo} ${caminho.split('?')[0]}`, pedir, conferir) : await pedir();
  if (res.pronto) return res.pronto;
  const { r, txt } = res;
  let j; try { j = txt ? JSON.parse(txt) : {}; } catch { j = txt; }
  if (!r.ok) throw new Error(`${metodo} ${caminho} -> HTTP ${r.status}: ${String(txt).slice(0, 400)}`);
  // 200 com algo que não é JSON (uma página de manutenção, um endereço errado): não é a resposta da API.
  if (typeof j !== 'object' || j === null) throw new Error(`${metodo} ${caminho} -> HTTP ${r.status}, mas a resposta não é da API do n8n: ${String(txt).slice(0, 200)}`);
  return j;
}

// Todos os workflows (sem os arquivados), com paginação.
export async function listarWorkflows({ repetir = false } = {}) {
  const out = []; let cursor = '';
  for (let i = 0; i < 50; i++) {
    const j = await api('GET', '/workflows?limit=100' + (cursor ? '&cursor=' + encodeURIComponent(cursor) : ''), undefined, { repetir });
    if (!Array.isArray(j.data)) throw new Error('a lista de workflows do n8n veio sem "data" (a resposta não é da API do n8n)');
    out.push(...j.data);
    cursor = j.nextCursor;
    if (!cursor) break;
  }
  return out.filter(w => !w.isArchived);
}

// Cria um workflow (POST /workflows) com nova tentativa segura (#499, DEC-423). Repetir o POST às cegas criaria dois: a
// queda pode vir depois de o n8n criar, com a resposta perdida no caminho. Por isso, antes de cada nova tentativa, relê a
// lista e procura pelo nome: achou um só, é o criado na tentativa anterior (devolve ele, sem mandar de novo); nenhum,
// manda de novo; dois ou mais, para com erro (apague as cópias). Só se chama quando o nome ainda não existe no n8n (o
// publicar_n8n.mjs cria só nesse caso); se existir, o achado na relida não seria o criado agora.
export async function criarWorkflow(corpo) {
  const procurar = async () => {
    const achados = (await listarWorkflows({ repetir: true })).filter(v => v.name === corpo.name);
    if (achados.length > 1) throw new Error(`a criação de "${corpo.name}" caiu e agora existem ${achados.length} workflows com esse nome no n8n. Apague as cópias e rode de novo.`);
    if (!achados.length) return undefined;
    console.log(`::notice title=n8n::${corpo.name}: a resposta da criação se perdeu, mas o workflow foi criado (id ${achados[0].id}); não mandei de novo.`);
    return achados[0];
  };
  return api('POST', '/workflows', corpo, { repetir: true, antesDeNovo: procurar });
}

// Chaves de "settings" que a API do n8n aceita (versões novas). Se a versão instalada recusar alguma,
// a publicação tenta de novo só com as básicas (SETTINGS_BASICAS).
const SETTINGS_OK = ['saveExecutionProgress', 'saveManualExecutions', 'saveDataErrorExecution', 'saveDataSuccessExecution',
  'executionTimeout', 'errorWorkflow', 'timezone', 'executionOrder', 'binaryMode', 'callerPolicy', 'callerIds',
  'timeSavedMode', 'timeSavedPerExecution', 'redactionPolicy', 'availableInMCP', 'customTelemetryTags'];
export const SETTINGS_BASICAS = ['saveExecutionProgress', 'saveManualExecutions', 'saveDataErrorExecution', 'saveDataSuccessExecution',
  'executionTimeout', 'errorWorkflow', 'timezone', 'executionOrder', 'callerPolicy', 'callerIds'];
export function corpoWorkflow(w, chaves = SETTINGS_OK) {
  const settings = {};
  for (const k of chaves) if (w.settings && w.settings[k] !== undefined) settings[k] = w.settings[k];
  return { name: w.name, nodes: w.nodes, connections: w.connections || {}, settings };
}

// Nome do arquivo no repositório para um workflow ("4/9 - Onboarding" -> "4_9 - Onboarding.json").
export function nomeArquivo(nome) {
  return String(nome).replace(/[\/\\:*?"<>|]/g, '_').replace(/\s+/g, ' ').trim() + '.json';
}

// Sub-workflow chamado pelo nome: no arquivo, o nó "Executar workflow" guarda "nome:NN - Área - Nome" no workflowId,
// porque o n8n dá um código novo a cada workflow criado (o 04 não tem como saber de antemão o código do 54). Na
// publicação, o nome vira o código real. Recusa quando o nome não existe ou existe mais de uma vez no n8n.
// nomesChamados: nomes dos sub-workflows que um workflow chama (nó "Executar workflow" ativo), pelo "nome:" do arquivo
// ou, depois da cópia diária (o arquivo passa a ter o código), pelo nome guardado no próprio nó (cachedResultName).
export function nomesChamados(w) {
  const out = [];
  for (const n of w.nodes || []) {
    // Também as ferramentas "Call n8n Workflow Tool" (toolWorkflow), como as do 10 que chamam o 12 (DEC-296).
    if (!/\.(executeWorkflow|toolWorkflow)$/.test(n.type || '') || n.disabled) continue;
    const alvo = n.parameters?.workflowId;
    const nome = typeof alvo?.value === 'string' && alvo.value.startsWith('nome:') ? alvo.value.slice(5) : alvo?.cachedResultName;
    if (nome && !out.includes(nome)) out.push(nome);
  }
  return out;
}
export function resolverSubworkflows(w, vivos) {
  const troca = o => {
    if (Array.isArray(o)) return o.map(troca);
    if (!o || typeof o !== 'object') return o;
    if (o.__rl && typeof o.value === 'string' && o.value.startsWith('nome:')) {
      const nome = o.value.slice(5), achados = vivos.filter(v => v.name === nome);
      if (achados.length !== 1) throw new Error(`o sub-workflow "${nome}" ${achados.length ? 'existe ' + achados.length + ' vezes' : 'não existe'} no n8n`);
      return { ...o, value: achados[0].id, mode: 'id', cachedResultName: nome };
    }
    return Object.fromEntries(Object.entries(o).map(([k, v]) => [k, troca(v)]));
  };
  return { ...w, nodes: troca(w.nodes || []) };
}
// Ordem de publicação: quem é chamado por outro (pelo nome) vai antes de quem chama.
export function ordenarPorChamadas(itens) {
  const nomes = new Set(itens.map(i => i.w.name));
  const chama = i => nomesChamados(i.w).filter(n => nomes.has(n) && n !== i.w.name);
  const feito = new Set(), out = [];
  const visita = (i, pilha = new Set()) => {
    if (feito.has(i.w.name)) return;
    if (pilha.has(i.w.name)) throw new Error(`chamada circular entre workflows ("${i.w.name}")`);
    pilha.add(i.w.name);
    for (const n of chama(i)) visita(itens.find(x => x.w.name === n), pilha);
    feito.add(i.w.name); out.push(i);
  };
  itens.forEach(i => visita(i));
  return out;
}
