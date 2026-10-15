// Publica no n8n os workflows da pasta n8n/.
// Uso: node scripts/publicar_n8n.mjs --lista arquivo.txt   (só os arquivos listados, um por linha)
//      node scripts/publicar_n8n.mjs --todos
// Acha o workflow pelo id do arquivo; se não achar, pelo nome; se não existir, cria.
// Se o arquivo diz "active": true, o workflow fica ativo (e é religado para valer a versão nova).
// Sub-workflow chamado pelo nome ("nome:NN - Área - Nome") vira o código real; o chamado é publicado antes (n8n_api.mjs).
import fs from 'node:fs'; import path from 'node:path';
import { api, listarWorkflows, corpoWorkflow, SETTINGS_BASICAS, exigirConfig, resolverSubworkflows, ordenarPorChamadas } from './n8n_api.mjs';

// O git escreve nomes com acento entre aspas e com códigos ("n8n/30 - Financeiro - Cobran\303\247a Asaas.json").
// Isto volta ao nome normal. Sem isso, os workflows com acento no nome eram pulados sem aviso.
function desfazerAspasDoGit(s) {
  if (!(s.length > 1 && s.startsWith('"') && s.endsWith('"'))) return s;
  const t = s.slice(1, -1); const bytes = [];
  const ESC = { n: 10, t: 9, '"': 34, '\\': 92, a: 7, b: 8, f: 12, r: 13, v: 11 };
  for (let i = 0; i < t.length; i++) {
    if (t[i] !== '\\') { bytes.push(...Buffer.from(t[i], 'utf8')); continue; }
    const n = t[i + 1];
    if (/[0-7]/.test(n)) { bytes.push(parseInt(t.substr(i + 1, 3), 8)); i += 3; }
    else { bytes.push(ESC[n] ?? n.charCodeAt(0)); i += 1; }
  }
  return Buffer.from(bytes).toString('utf8');
}

const args = process.argv.slice(2);
let arquivos = [];
if (args[0] === '--todos') arquivos = fs.readdirSync('n8n').filter(f => f.endsWith('.json')).map(f => path.join('n8n', f));
else if (args[0] === '--lista') {
  const linhas = fs.readFileSync(args[1], 'utf8').split('\n').map(s => s.trim()).filter(Boolean).map(desfazerAspasDoGit);
  // Toda linha da lista precisa ser um arquivo que existe. Se alguma não bater, para tudo antes de publicar qualquer coisa.
  const perdidos = linhas.filter(f => !fs.existsSync(f));
  if (perdidos.length) {
    for (const f of perdidos) console.log(`::error title=Publicação::Arquivo da lista não encontrado: ${f}`);
    console.log('Nada foi publicado. Confira os nomes acima.');
    process.exit(1);
  }
  arquivos = linhas.filter(f => f.startsWith('n8n/') && f.endsWith('.json'));
}
// --infra: só os workflows "00 - ..." (o que recebe os SQL), que vão antes do SQL. --resto: todos os outros.
const filtro = args.includes('--infra') ? 'infra' : (args.includes('--resto') ? 'resto' : '');
const ehInfra = f => /^00 - /.test(path.basename(f));
if (filtro) arquivos = arquivos.filter(f => (filtro === 'infra') === ehInfra(f));
if (!arquivos.length) { console.log('Nenhum workflow para publicar.'); process.exit(0); }
exigirConfig();
console.log('Vou publicar:\n' + arquivos.join('\n'));

const vivos = await listarWorkflows();
let falhas = 0;
// Quem é chamado como sub-workflow pelo nome vai antes de quem chama (ex.: o 54 antes do 04).
let fila;
try { fila = ordenarPorChamadas(arquivos.map(arq => ({ arq, w: JSON.parse(fs.readFileSync(arq, 'utf8')) }))); }
catch (e) { console.log(`::error title=Publicação::${e.message}`); process.exit(1); }
for (const { arq, w: lido } of fila) {
  try {
    const w = resolverSubworkflows(lido, vivos);
    let alvo = w.id && vivos.find(v => v.id === w.id);
    if (!alvo) {
      const mesmos = vivos.filter(v => v.name === w.name);
      if (mesmos.length > 1) throw new Error(`existem ${mesmos.length} workflows chamados "${w.name}" no n8n. Apague as cópias e rode de novo.`);
      alvo = mesmos[0];
    }
    // Manda as configurações completas; se esta versão do n8n recusar alguma, manda só as básicas.
    const enviar = async (metodo, caminho) => {
      try { return await api(metodo, caminho, corpoWorkflow(w)); }
      catch (e) { if (!/HTTP 400/.test(e.message) || !/propert/i.test(e.message)) throw e; return await api(metodo, caminho, corpoWorkflow(w, SETTINGS_BASICAS)); }
    };
    let id, estavaAtivo = false;
    if (alvo) {
      id = alvo.id; estavaAtivo = !!alvo.active;
      if (estavaAtivo) await api('POST', `/workflows/${id}/deactivate`);
      try { await enviar('PUT', `/workflows/${id}`); }
      catch (e) { if (estavaAtivo) await api('POST', `/workflows/${id}/activate`).catch(() => {}); throw e; }  // falhou: religa a versão que estava no ar
    } else {
      const novo = await enviar('POST', '/workflows');
      id = novo.id;
      vivos.push({ id, name: w.name, active: false });   // um workflow chamado pelo nome já pode ser achado pelos seguintes
    }
    const ativar = w.active === undefined ? estavaAtivo : !!w.active;
    if (ativar) await api('POST', `/workflows/${id}/activate`);
    console.log(`::notice title=n8n::${w.name} (${alvo ? 'atualizado' : 'criado'}${ativar ? ', ativo' : ', inativo'})`);
  } catch (e) {
    falhas++;
    console.log(`::error title=n8n ${arq}::${String(e.message).replace(/\n/g, ' ')}`);
  }
}
if (falhas) { console.log(`${falhas} workflow(s) com problema.`); process.exit(1); }
