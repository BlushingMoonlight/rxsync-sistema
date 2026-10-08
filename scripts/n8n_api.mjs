// Conversa com a API pública do n8n (Settings › n8n API). Usa N8N_URL e N8N_API_KEY.
export const BASE = (process.env.N8N_URL || '').replace(/\/+$/, '');
const KEY = process.env.N8N_API_KEY || '';

export function exigirConfig() {
  if (!BASE || !KEY) throw new Error('Faltam os secrets N8N_URL e/ou N8N_API_KEY no GitHub (Settings › Secrets and variables › Actions).');
}

export async function api(metodo, caminho, corpo) {
  const r = await fetch(BASE + '/api/v1' + caminho, {
    method: metodo,
    headers: { 'X-N8N-API-KEY': KEY, 'Content-Type': 'application/json', accept: 'application/json' },
    body: corpo === undefined ? undefined : JSON.stringify(corpo),
  });
  const txt = await r.text();
  let j; try { j = txt ? JSON.parse(txt) : {}; } catch { j = txt; }
  if (!r.ok) throw new Error(`${metodo} ${caminho} -> HTTP ${r.status}: ${String(txt).slice(0, 400)}`);
  return j;
}

// Todos os workflows (sem os arquivados), com paginação.
export async function listarWorkflows() {
  const out = []; let cursor = '';
  for (let i = 0; i < 50; i++) {
    const j = await api('GET', '/workflows?limit=100' + (cursor ? '&cursor=' + encodeURIComponent(cursor) : ''));
    out.push(...(j.data || []));
    cursor = j.nextCursor;
    if (!cursor) break;
  }
  return out.filter(w => !w.isArchived);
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
