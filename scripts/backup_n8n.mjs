// Copia todos os workflows do n8n para a pasta n8n/ (um arquivo por workflow).
// Roda todo dia pelo GitHub Actions; assim o que for mudado direto na tela do n8n também fica guardado.
import fs from 'node:fs'; import path from 'node:path';
import { api, listarWorkflows, nomeArquivo, exigirConfig } from './n8n_api.mjs';
exigirConfig();
const PASTA = path.resolve('n8n');
fs.mkdirSync(PASTA, { recursive: true });
const lista = await listarWorkflows();
const usados = new Map();
for (const w of lista) {
  let arq = nomeArquivo(w.name);
  if (usados.has(arq)) { console.log(`⚠️ Nome repetido no n8n: "${w.name}". Guardando com o id no nome. Apague a cópia que sobrou.`); arq = arq.replace(/\.json$/, ` (${w.id}).json`); }
  usados.set(arq, w.id);
  const completo = await api('GET', '/workflows/' + w.id);
  const salvar = { id: completo.id, name: completo.name, active: !!completo.active, nodes: completo.nodes, connections: completo.connections, settings: completo.settings || {} };
  fs.writeFileSync(path.join(PASTA, arq), JSON.stringify(salvar, null, 2) + '\n');
}
// Workflow apagado no n8n: tira o arquivo daqui também (fica no histórico do Git).
for (const f of fs.readdirSync(PASTA)) if (f.endsWith('.json') && !usados.has(f)) { fs.unlinkSync(path.join(PASTA, f)); console.log('removido do repositório (não existe mais no n8n):', f); }
console.log(`::notice title=Cópia::${lista.length} workflows copiados.`);
