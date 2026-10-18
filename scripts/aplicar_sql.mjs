// Manda para o n8n (workflow "Aplicar SQL") cada arquivo da pasta sql/, em ordem.
// O banco anota o que já rodou; arquivo já aplicado não roda de novo. Se um falhar, para tudo.
// Cada pedido leva o DEPLOY_TOKEN e a prova do GitHub (token OIDC, cabeçalho X-GitHub-OIDC) de que vem desta Action
// rodando na main (DEC-106): o workflow 00 confere a assinatura com as chaves públicas do GitHub. A prova vale poucos
// minutos; um pedido novo a cada arquivo. Precisa de "permissions: id-token: write" no publicar.yml.
import fs from 'node:fs'; import path from 'node:path';
const BASE = (process.env.N8N_URL || '').replace(/\/+$/, '');
const TOKEN = process.env.DEPLOY_TOKEN || '';
const arquivos = fs.existsSync('sql') ? fs.readdirSync('sql').filter(f => /^\d{3}_[a-z0-9_]+\.sql$/.test(f)).sort() : [];
if (!arquivos.length) { console.log('Nenhum SQL para aplicar.'); process.exit(0); }
if (!BASE || !TOKEN) { console.log('::error::Faltam os secrets N8N_URL e/ou DEPLOY_TOKEN.'); process.exit(1); }
async function provaDoGitHub() {
  const url = process.env.ACTIONS_ID_TOKEN_REQUEST_URL, pedido = process.env.ACTIONS_ID_TOKEN_REQUEST_TOKEN;
  if (!url || !pedido) { console.log('::error::Sem a prova do GitHub (OIDC): o publicar.yml precisa de "permissions: id-token: write".'); process.exit(1); }
  const r = await fetch(url + (url.includes('?') ? '&' : '?') + 'audience=rxsync-aplicar-sql', { headers: { Authorization: 'Bearer ' + pedido } });
  const j = await r.json().catch(() => ({}));
  if (!r.ok || !j.value) { console.log(`::error::O GitHub não deu a prova (OIDC): HTTP ${r.status}.`); process.exit(1); }
  return j.value;
}
for (const f of arquivos) {
  // O arquivo inteiro já roda numa transação só; BEGIN/COMMIT soltos são tirados.
  const sql = fs.readFileSync(path.join('sql', f), 'utf8').replace(/^\s*(BEGIN|COMMIT)\s*;\s*$/gim, '');
  const r = await fetch(BASE + '/webhook/aplicar-sql', {
    method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Deploy-Token': TOKEN, 'X-GitHub-OIDC': await provaDoGitHub() },
    body: JSON.stringify({ arquivo: f, sql }),
  });
  let j = {}; const corpo = await r.text(); try { j = JSON.parse(corpo); } catch { j = { message: corpo.slice(0, 300) }; }
  if (!r.ok || !j.ok) { const txt = j.erro || ('HTTP ' + r.status + (j.message ? ' - ' + j.message : '')); console.log(`::error title=SQL ${f}::${String(txt).replace(/\n/g, ' ')}`); console.log(`❌ ${f}: ${txt}`); console.log('Nada deste arquivo ficou no banco. Corrija e publique de novo.'); process.exit(1); }
  if (j.resultado === 'aplicado') console.log(`::notice title=SQL::${f} aplicado`);
  else if (j.resultado === 'ja_aplicado_diferente') console.log(`⚠️ ${f} já tinha sido aplicado e foi alterado depois. Ele não roda de novo: para mudar o banco, crie um arquivo novo.`);
  else console.log(`• ${f} já estava aplicado`);
}
