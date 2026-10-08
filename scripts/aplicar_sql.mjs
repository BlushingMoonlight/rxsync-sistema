// Manda para o n8n (workflow "Aplicar SQL") cada arquivo da pasta sql/, em ordem.
// O banco anota o que já rodou; arquivo já aplicado não roda de novo. Se um falhar, para tudo.
import fs from 'node:fs'; import path from 'node:path';
const BASE = (process.env.N8N_URL || '').replace(/\/+$/, '');
const TOKEN = process.env.DEPLOY_TOKEN || '';
const arquivos = fs.existsSync('sql') ? fs.readdirSync('sql').filter(f => /^\d{3}_[a-z0-9_]+\.sql$/.test(f)).sort() : [];
if (!arquivos.length) { console.log('Nenhum SQL para aplicar.'); process.exit(0); }
if (!BASE || !TOKEN) { console.log('::error::Faltam os secrets N8N_URL e/ou DEPLOY_TOKEN.'); process.exit(1); }
for (const f of arquivos) {
  // O arquivo inteiro já roda numa transação só; BEGIN/COMMIT soltos são tirados.
  const sql = fs.readFileSync(path.join('sql', f), 'utf8').replace(/^\s*(BEGIN|COMMIT)\s*;\s*$/gim, '');
  const r = await fetch(BASE + '/webhook/aplicar-sql', {
    method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Deploy-Token': TOKEN },
    body: JSON.stringify({ arquivo: f, sql }),
  });
  let j = {}; const corpo = await r.text(); try { j = JSON.parse(corpo); } catch { j = { message: corpo.slice(0, 300) }; }
  if (!r.ok || !j.ok) { const txt = j.erro || ('HTTP ' + r.status + (j.message ? ' - ' + j.message : '')); console.log(`::error title=SQL ${f}::${String(txt).replace(/\n/g, ' ')}`); console.log(`❌ ${f}: ${txt}`); console.log('Nada deste arquivo ficou no banco. Corrija e publique de novo.'); process.exit(1); }
  if (j.resultado === 'aplicado') console.log(`::notice title=SQL::${f} aplicado`);
  else if (j.resultado === 'ja_aplicado_diferente') console.log(`⚠️ ${f} já tinha sido aplicado e foi alterado depois. Ele não roda de novo: para mudar o banco, crie um arquivo novo.`);
  else console.log(`• ${f} já estava aplicado`);
}
