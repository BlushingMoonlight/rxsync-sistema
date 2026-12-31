// Fala com o workflow 00 ("Aplicar SQL", /webhook/aplicar-sql), da Action "Publicar no banco e no n8n".
// Cada pedido leva o DEPLOY_TOKEN e a prova do GitHub (token OIDC, cabeçalho X-GitHub-OIDC) de que vem desta Action
// rodando na main (DEC-106): o workflow 00 confere a assinatura com as chaves públicas do GitHub. A prova vale poucos
// minutos; um pedido novo a cada chamada. Precisa de "permissions: id-token: write" no publicar.yml.
import fs from 'node:fs'; import { comRetentativa } from './retentativa.mjs';
export const BASE = (process.env.N8N_URL || '').replace(/\/+$/, '');
export const TOKEN = process.env.DEPLOY_TOKEN || '';

async function provaDoGitHub() {
  const url = process.env.ACTIONS_ID_TOKEN_REQUEST_URL, pedido = process.env.ACTIONS_ID_TOKEN_REQUEST_TOKEN;
  if (!url || !pedido) throw new Error('Sem a prova do GitHub (OIDC): o publicar.yml precisa de "permissions: id-token: write".');
  const r = await fetch(url + (url.includes('?') ? '&' : '?') + 'audience=rxsync-aplicar-sql', { headers: { Authorization: 'Bearer ' + pedido } });
  const j = await r.json().catch(() => ({}));
  if (!r.ok || !j.value) throw new Error(`O GitHub não deu a prova (OIDC): HTTP ${r.status}.`);
  return j.value;
}

// Manda um pedido ao 00, uma vez. Devolve { ok, status, j } (j = o JSON da resposta, ou { message } com o começo do texto).
export async function pedir00Uma(corpo) {
  const r = await fetch(BASE + '/webhook/aplicar-sql', {
    method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Deploy-Token': TOKEN, 'X-GitHub-OIDC': await provaDoGitHub() },
    body: JSON.stringify(corpo),
  });
  let j = {}; const texto = await r.text(); try { j = JSON.parse(texto); } catch { j = { message: texto.slice(0, 300) }; }
  return { ok: r.ok && !!j.ok, status: r.status, j };
}
// O pedido do estado e o do commit publicado podem ser repetidos sem efeito dobrado: tentam de novo na falha de rede e
// no 502/503/504 (DEC-387, scripts/retentativa.mjs). O SQL não passa por aqui: o aplicar_sql.mjs relê o banco antes.
export async function pedir00(corpo) {
  return comRetentativa('Workflow 00 (' + (corpo.acao || corpo.arquivo || 'pedido') + ')', () => pedir00Uma(corpo));
}

// Por qual método o 00 conferiu a prova do GitHub (DEC-232): o 00 devolve "prova" em toda resposta que passou pela origem.
// Escreve uma linha no log e no resumo da Action (GITHUB_STEP_SUMMARY), uma vez por etapa. Sem o crypto e sem o Web
// Crypto, vale só o token: sai como aviso (amarelo). O 00 antigo (antes deste campo) não diz: a linha diz isso.
const METODOS = { crypto: 'conferida pelo crypto do Node (DEC-228)', webcrypto: 'conferida pelo Web Crypto (a reserva)', so_token: 'NÃO conferida: sem o crypto e sem o Web Crypto no n8n, valeu só o DEPLOY_TOKEN' };
let provaAnotada = false;
export function anotarProva(j, etapa) {
  if (provaAnotada || !j || typeof j !== 'object') return;
  provaAnotada = true;
  const p = String(j.prova || '');
  // Recusado ou erro de HTTP: a resposta não passa pelo "Responder ok"/"Responder erro" e não traz o método.
  const linha = METODOS[p] ? `Prova do GitHub (${etapa}): ${METODOS[p]}.`
    : (j.ok === false || j.erro || j.message) && !j.resultado ? `Prova do GitHub (${etapa}): o 00 não respondeu sobre a prova (pedido recusado ou erro).`
    : `Prova do GitHub (${etapa}): o 00 não disse o método (o 00 publicado ainda é o de antes da DEC-232).`;
  console.log((p === 'so_token' ? '::warning title=Prova do GitHub::' : '::notice title=Prova do GitHub::') + linha);
  if (process.env.GITHUB_STEP_SUMMARY) { try { fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, '- ' + (p === 'so_token' ? '⚠️ ' : '') + linha + '\n'); } catch { /* sem o resumo, fica o log */ } }
}
