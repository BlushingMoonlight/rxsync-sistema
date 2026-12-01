// Arquiva no n8n os workflows cujo arquivo saiu da pasta n8n/ (DEC-224, #295). Antes, apagar o arquivo não mudava o
// n8n: o workflow continuava lá (e a cópia diária o trazia de volta). Agora a saída também vai pelo repositório.
// Uso: node scripts/despublicar_n8n.mjs <commit_base> <commit_novo>
//   Lista os arquivos n8n/*.json apagados entre os dois commits (git diff --diff-filter=D), lê o id e o nome de cada um
//   no commit base e, no n8n, desliga e arquiva o workflow (sem arquivo de volta: a cópia diária não lê os arquivados).
// Travas:
//   - só arquiva o workflow com o MESMO id e o MESMO nome do arquivo apagado (um id que mudou de nome não é tocado);
//   - nunca arquiva um "00 - ..." (o que recebe os SQL) nem um workflow que ainda é chamado pelo nome por um arquivo
//     que ficou (o chamador seria desligado pelo n8n);
//   - workflow que já não existe no n8n (arquivado à mão, por exemplo) só gera um aviso.
// Se o n8n não tiver o arquivamento pela API, apaga (DELETE): o JSON continua no histórico do git.
// Quem usa: a Action "Publicar no banco e no n8n" (passo 5, depois de publicar os workflows que mudaram).
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process';
import { api, listarWorkflows, exigirConfig, nomesChamados } from './n8n_api.mjs';

const [base, novo] = process.argv.slice(2);
if (!base || !novo) { console.log('Sem commit de comparação: nenhum workflow para arquivar.'); process.exit(0); }
const git = (...a) => execFileSync('git', a, { encoding: 'utf8' });
const apagados = git('-c', 'core.quotepath=off', 'diff', '--no-renames', '--name-only', '--diff-filter=D', base, novo, '--', 'n8n/')
  .split('\n').map(s => s.trim()).filter(f => f.startsWith('n8n/') && f.endsWith('.json'));
if (!apagados.length) { console.log('Nenhum workflow saiu do repositório.'); process.exit(0); }

const ficaram = fs.readdirSync('n8n').filter(f => f.endsWith('.json')).map(f => JSON.parse(fs.readFileSync(path.join('n8n', f), 'utf8')));
const chamados = new Set(ficaram.flatMap(w => nomesChamados(w)));
const idsQueFicaram = new Set(ficaram.map(w => w.id).filter(Boolean));
exigirConfig();
const vivos = await listarWorkflows();
let falhas = 0;
for (const arq of apagados) {
  let w;
  try { w = JSON.parse(git('show', `${base}:${arq}`)); } catch (e) { falhas++; console.log(`::error title=Arquivar ${arq}::não consegui ler o arquivo no commit ${base}`); continue; }
  // Arquivo renomeado (o git o conta como apagado): o mesmo id está num arquivo que ficou e já foi publicado com o nome novo.
  if (idsQueFicaram.has(w.id)) { console.log(`::notice title=n8n::${w.name}: o arquivo foi renomeado (o id continua em n8n/); nada a arquivar`); continue; }
  if (/^00 - /.test(w.name)) { falhas++; console.log(`::error title=Arquivar ${arq}::o "${w.name}" recebe os SQL e não é arquivado por aqui`); continue; }
  if (chamados.has(w.name)) { falhas++; console.log(`::error title=Arquivar ${arq}::o "${w.name}" ainda é chamado por um workflow que ficou; não arquivei`); continue; }
  const v = vivos.find(x => x.id === w.id);
  if (!v) { console.log(`::notice title=n8n::${w.name}: já não está no n8n (nada a fazer)`); continue; }
  // Nome diferente no n8n (renomeado à mão lá): não arquiva, só avisa, para não travar as próximas publicações.
  if (v.name !== w.name) { console.log(`::warning title=Arquivar ${arq}::o id ${w.id} no n8n se chama "${v.name}", não "${w.name}"; não arquivei (confira à mão)`); continue; }
  try {
    if (v.active) await api('POST', `/workflows/${v.id}/deactivate`);
    try { await api('POST', `/workflows/${v.id}/archive`); console.log(`::notice title=n8n::${w.name} (desligado e arquivado)`); }
    catch (e) {
      if (!/HTTP (404|405)/.test(e.message)) throw e;
      await api('DELETE', `/workflows/${v.id}`); console.log(`::notice title=n8n::${w.name} (desligado e apagado; esta versão do n8n não arquiva pela API)`);
    }
  } catch (e) { falhas++; console.log(`::error title=Arquivar ${arq}::${String(e.message).replace(/\n/g, ' ')}`); }
}
if (falhas) { console.log(`${falhas} problema(s) ao arquivar. Veja as linhas vermelhas acima.`); process.exit(1); }
