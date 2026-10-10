// Publica no n8n os workflows da pasta n8n/.
// Uso: node scripts/publicar_n8n.mjs --lista arquivo.txt   (só os arquivos listados, um por linha)
//      node scripts/publicar_n8n.mjs --todos
// Acha o workflow pelo id do arquivo; se não achar, pelo nome; se não existir, cria.
// Se o arquivo diz "active": true, o workflow fica ativo (e é religado para valer a versão nova).
import fs from 'node:fs'; import path from 'node:path';
import { api, listarWorkflows, corpoWorkflow, SETTINGS_BASICAS, exigirConfig } from './n8n_api.mjs';
const args = process.argv.slice(2);
let arquivos = [];
if (args[0] === '--todos') arquivos = fs.readdirSync('n8n').filter(f => f.endsWith('.json')).map(f => path.join('n8n', f));
else if (args[0] === '--lista') {
  const linhas = fs.readFileSync(args[1], 'utf8').split('\n').map(s => s.trim()).filter(Boolean);
  // Toda linha da lista precisa ser um arquivo que existe. Antes, uma linha que não batia era pulada em silêncio
  // (foi assim que os workflows com acento no nome deixaram de ser publicados). Agora para tudo, antes de publicar qualquer coisa.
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
for (const arq of arquivos) {
  try {
    const w = JSON.parse(fs.readFileSync(arq, 'utf8'));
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
