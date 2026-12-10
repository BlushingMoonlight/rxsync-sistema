// Manda para o n8n (workflow "Aplicar SQL") cada arquivo da pasta sql/ que ainda não foi aplicado, em ordem.
// O banco anota o que já rodou; arquivo já aplicado não roda de novo. Se um falhar, para tudo.
// Desde o #144 (DEC-141): a lista do que já foi aplicado (nome e resumo md5) vem do "estado" que o scripts/publicacao.mjs
// guardou em /tmp/publicacao.json; só vão os arquivos que faltam (os iguais nem são mandados; os mudados depois de
// aplicados só avisam). Sem o estado (o 00 ainda sem o pedido "estado", ou falhou), manda todos, como antes.
// A prova do GitHub e o token: scripts/n8n_00.mjs.
import fs from 'node:fs'; import path from 'node:path'; import { createHash } from 'node:crypto';
import { BASE, TOKEN, pedir00, anotarProva } from './n8n_00.mjs';
const arquivos = fs.existsSync('sql') ? fs.readdirSync('sql').filter(f => /^\d{3}_[a-z0-9_]+\.sql$/.test(f)).sort() : [];
if (!arquivos.length) { console.log('Nenhum SQL para aplicar.'); process.exit(0); }
if (!BASE || !TOKEN) { console.log('::error::Faltam os secrets N8N_URL e/ou DEPLOY_TOKEN.'); process.exit(1); }
let aplicados = null;
try { aplicados = JSON.parse(fs.readFileSync(process.env.PUBLICACAO_ESTADO || '/tmp/publicacao.json', 'utf8')).aplicados || null; } catch { aplicados = null; }
if (!aplicados) console.log('Sem a lista do que já foi aplicado: todos os arquivos vão ao 00 (os já aplicados não rodam de novo).');
let pulados = 0;
for (const f of arquivos) {
  // O arquivo inteiro já roda numa transação só; BEGIN/COMMIT soltos são tirados.
  const sql = fs.readFileSync(path.join('sql', f), 'utf8').replace(/^\s*(BEGIN|COMMIT)\s*;\s*$/gim, '');
  if (aplicados && aplicados[f]) {
    if (aplicados[f] !== createHash('md5').update(sql, 'utf8').digest('hex'))
      console.log(`⚠️ ${f} já tinha sido aplicado e foi alterado depois. Ele não roda de novo: para mudar o banco, crie um arquivo novo.`);
    pulados++; continue;
  }
  let r;
  try { r = await pedir00({ arquivo: f, sql }); } catch (e) { console.log('::error::' + e.message); process.exit(1); }
  const j = r.j;
  anotarProva(j, 'Aplicar SQL');
  // O erro vem como texto; se vier como objeto (o 00 de antes do #431 mandava "[object Object]"), vira JSON, para o erro
  // de verdade aparecer no registro da Action.
  const comoTexto = v => typeof v === 'string' ? v : JSON.stringify(v);
  if (!r.ok) { const txt = (j.erro ? comoTexto(j.erro) : '') || ('HTTP ' + r.status + (j.message ? ' - ' + comoTexto(j.message) : '')); console.log(`::error title=SQL ${f}::${String(txt).replace(/\n/g, ' ')}`); console.log(`❌ ${f}: ${String(txt).replace(/\n/g, ' ')}`); console.log('Nada deste arquivo ficou no banco. Corrija e publique de novo.'); process.exit(1); }
  if (j.resultado === 'aplicado') console.log(`::notice title=SQL::${f} aplicado`);
  else if (j.resultado === 'ja_aplicado_diferente') console.log(`⚠️ ${f} já tinha sido aplicado e foi alterado depois. Ele não roda de novo: para mudar o banco, crie um arquivo novo.`);
  else console.log(`• ${f} já estava aplicado`);
}
if (pulados) console.log(`${pulados} arquivo(s) já aplicados nem foram mandados (#144).`);
