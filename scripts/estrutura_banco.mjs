// Pede ao n8n (workflow 03) a estrutura do Postgres e guarda em banco/estrutura.sql. Só estrutura, sem dados.
// Se o workflow ainda não existir ou falhar, só avisa: a cópia do n8n continua valendo.
import fs from 'node:fs';
const BASE = (process.env.N8N_URL || '').replace(/\/+$/, '');
const TOKEN = process.env.DEPLOY_TOKEN || '';
try {
  const r = await fetch(BASE + '/webhook/estrutura-banco', { method: 'POST', headers: { 'X-Deploy-Token': TOKEN, 'Content-Type': 'application/json' }, body: '{}' });
  const j = await r.json().catch(() => ({}));
  if (!r.ok || !j.ok || !j.estrutura) throw new Error(j.erro || j.message || 'HTTP ' + r.status);
  fs.mkdirSync('banco', { recursive: true });
  fs.writeFileSync('banco/estrutura.sql', j.estrutura.endsWith('\n') ? j.estrutura : j.estrutura + '\n');
  console.log('::notice title=Banco::estrutura copiada (' + j.estrutura.split('\n').length + ' linhas)');
} catch (e) {
  console.log('::warning title=Banco::não consegui copiar a estrutura do banco: ' + e.message);
}
