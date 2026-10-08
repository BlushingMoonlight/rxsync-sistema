// Conferência que roda em todo pull request: JSON válido, nomes únicos, ligações entre nós e nomes dos SQL.
import fs from 'node:fs'; import path from 'node:path';
let erros = 0; const erro = m => { erros++; console.log('❌ ' + m); };
const nomes = new Map();
for (const f of fs.existsSync('n8n') ? fs.readdirSync('n8n').filter(x => x.endsWith('.json')) : []) {
  let w; try { w = JSON.parse(fs.readFileSync(path.join('n8n', f), 'utf8')); } catch (e) { erro(`${f}: JSON inválido (${e.message})`); continue; }
  if (!w.name || !Array.isArray(w.nodes)) { erro(`${f}: falta name ou nodes`); continue; }
  if (nomes.has(w.name)) erro(`"${w.name}" aparece em ${nomes.get(w.name)} e em ${f}`); nomes.set(w.name, f);
  const nos = new Set(w.nodes.map(n => n.name));
  if (nos.size !== w.nodes.length) erro(`${f}: dois nós com o mesmo nome`);
  for (const [de, saidas] of Object.entries(w.connections || {})) {
    if (!nos.has(de)) erro(`${f}: ligação sai de um nó que não existe ("${de}")`);
    for (const lista of Object.values(saidas)) for (const s of lista || []) for (const c of s || []) if (!nos.has(c.node)) erro(`${f}: ligação para nó inexistente ("${c.node}")`);
  }
}
for (const f of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => x.endsWith('.sql')) : [])
  if (!/^\d{3}_[a-z0-9_]+\.sql$/.test(f)) erro(`sql/${f}: o nome precisa ser 001_assunto.sql (minúsculas, sem acento)`);
console.log(erros ? `${erros} problema(s).` : `Tudo certo (${nomes.size} workflows).`);
process.exit(erros ? 1 : 0);
