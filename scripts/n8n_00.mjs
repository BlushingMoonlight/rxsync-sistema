// Fala com o workflow 00 ("Aplicar SQL", /webhook/aplicar-sql), da Action "Publicar no banco e no n8n".
// Cada pedido leva o DEPLOY_TOKEN e a prova do GitHub (token OIDC, cabeçalho X-GitHub-OIDC) de que vem desta Action
// rodando na main (DEC-106): o workflow 00 confere a assinatura com as chaves públicas do GitHub. A prova vale poucos
// minutos; um pedido novo a cada chamada. Precisa de "permissions: id-token: write" no publicar.yml.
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

// Manda um pedido ao 00. Devolve { ok, status, j } (j = o JSON da resposta, ou { message } com o começo do texto).
export async function pedir00(corpo) {
  const r = await fetch(BASE + '/webhook/aplicar-sql', {
    method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Deploy-Token': TOKEN, 'X-GitHub-OIDC': await provaDoGitHub() },
    body: JSON.stringify(corpo),
  });
  let j = {}; const texto = await r.text(); try { j = JSON.parse(texto); } catch { j = { message: texto.slice(0, 300) }; }
  return { ok: r.ok && !!j.ok, status: r.status, j };
}
