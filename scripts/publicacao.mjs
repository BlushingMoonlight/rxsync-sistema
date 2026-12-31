// Último commit publicado com sucesso (#144, DEC-141), guardado no banco pelo workflow 00 (rx_publicacao, sql/060).
// Uso (na Action "Publicar no banco e no n8n"):
//   node scripts/publicacao.mjs estado                 grava em /tmp/publicacao.json {ultimo_commit, aplicados}; se o 00
//                                                      não responder (ou ainda não souber o pedido), grava {} e segue:
//                                                      a publicação faz como antes (o push atual e todos os SQL)
//   node scripts/publicacao.mjs publicado <commit>     grava o commit, depois de todas as etapas darem certo
//   node scripts/publicacao.mjs base <commit_do_push>  escreve o commit de comparação: o último publicado, se ele existir
//                                                      neste repositório; senão, o do push (vazio = nenhum)
import fs from 'node:fs'; import { execFileSync } from 'node:child_process';
import { pedir00, anotarProva } from './n8n_00.mjs';
const [acao, arg] = process.argv.slice(2);
const ARQ = process.env.PUBLICACAO_ESTADO || '/tmp/publicacao.json';
if (acao === 'estado') {
  let estado = {};
  try {
    const r = await pedir00({ acao: 'estado' });
    anotarProva(r.j, 'Ler o estado');
    if (r.ok) estado = JSON.parse(r.j.resultado || '{}');
    else console.log(`::warning::O 00 não deu o estado da publicação (${r.j.erro || 'HTTP ' + r.status}); a publicação faz como antes.`);
  } catch (e) { console.log('::warning::Sem o estado da publicação: ' + e.message); }
  // Sem o último commit (banco zerado, estado vazio): avisa, para a conferência da cópia não contar esta publicação como
  // "leu o estado" (DEC-340).
  if (!/^[0-9a-f]{40}$/.test(estado.ultimo_commit || '')) console.log('::warning::Sem o último commit no estado da publicação: a publicação compara com o push dela.');
  fs.writeFileSync(ARQ, JSON.stringify(estado));
  console.log('Último commit publicado: ' + (estado.ultimo_commit || '(nenhum guardado)') + '; SQL aplicados: ' + Object.keys(estado.aplicados || {}).length);
} else if (acao === 'publicado') {
  const r = await pedir00({ acao: 'publicado', commit: String(arg || '') });
  anotarProva(r.j, 'Guardar o commit publicado');
  if (!r.ok) { console.log(`::warning::Não consegui guardar o commit publicado (${r.j.erro || 'HTTP ' + r.status}). A próxima publicação compara com o push dela.`); process.exit(0); }
  console.log('Commit publicado guardado: ' + arg);
} else if (acao === 'base') {
  let ultimo = '';
  try { ultimo = JSON.parse(fs.readFileSync(ARQ, 'utf8')).ultimo_commit || ''; } catch { ultimo = ''; }
  const existe = c => { try { execFileSync('git', ['cat-file', '-e', c + '^{commit}'], { stdio: 'ignore' }); return true; } catch { return false; } };
  const doPush = /^0+$/.test(arg || '') ? '' : (arg || '');
  process.stdout.write(/^[0-9a-f]{40}$/.test(ultimo) && existe(ultimo) ? ultimo : doPush);
} else { console.log('Uso: node scripts/publicacao.mjs estado | publicado <commit> | base <commit_do_push>'); process.exit(1); }
