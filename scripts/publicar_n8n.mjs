// Publica no n8n os workflows da pasta n8n/.
// Uso: node scripts/publicar_n8n.mjs --lista arquivo.txt   (só os arquivos listados, um por linha)
//      node scripts/publicar_n8n.mjs --todos
// Acha o workflow pelo id do arquivo; se não achar, pelo nome; se não existir, cria.
// Se o arquivo diz "active": true, o workflow fica ativo (e é religado para valer a versão nova).
// Sub-workflow chamado pelo nome ("nome:NN - Área - Nome") vira o código real; o chamado é publicado e ligado antes, e
// quem o chama é religado depois (n8n_api.mjs e o fim deste arquivo).
// Falha de rede (DEC-387): ler, gravar por cima, ligar e desligar tentam de novo com espera crescente
// (scripts/retentativa.mjs); criar um workflow novo também, mas antes de mandar de novo relê a lista e procura pelo nome,
// para não criar dois (criarWorkflow, no n8n_api.mjs; #499, DEC-423).
import fs from 'node:fs'; import path from 'node:path';
import { randomBytes } from 'node:crypto';
import { api, criarWorkflow, listarWorkflows, corpoWorkflow, SETTINGS_BASICAS, exigirConfig, resolverSubworkflows, ordenarPorChamadas, nomesChamados } from './n8n_api.mjs';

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

// Na falha de rede e no 502/503/504, os pedidos que podem ser repetidos tentam de novo (DEC-387); criar um workflow, só
// depois de procurar pelo nome (DEC-423).
const R = { repetir: true };
const vivos = await listarWorkflows(R);
let falhas = 0;
const problema = (titulo, msg) => { falhas++; console.log(`::error title=${titulo}::${String(msg).replace(/\n/g, ' ')}`); };
const ativar = async (id, nome) => {
  try { await api('POST', `/workflows/${id}/activate`, undefined, R); }
  catch (e) { throw new Error(`"${nome}" ficou DESLIGADO no n8n (o n8n recusou ligar: ${e.message})`); }
  const v = vivos.find(x => x.id === id); if (v) v.active = true;
};
// Todos os arquivos da pasta n8n/ (não só os da lista): para saber quem chama quem, inclusive quem não mudou.
const todos = fs.readdirSync('n8n').filter(f => f.endsWith('.json')).map(f => JSON.parse(fs.readFileSync(path.join('n8n', f), 'utf8')));
const chamados = new Set(todos.flatMap(w => nomesChamados(w)));
const acharVivo = w => (w.id && vivos.find(v => v.id === w.id)) || vivos.find(v => v.name === w.name);

// O n8n só publica (liga) um workflow que chama um sub-workflow se o sub-workflow já estiver publicado (PR #120: o 04
// ficou desligado porque o 54 ainda não estava). Por isso: (1) quem é chamado pelo nome vai antes de quem chama e é
// sempre ligado; (2) se o chamado falhar, quem chama nem é mexido (fica com a versão que estava no ar); (3) no fim, quem
// chama e não estava na lista, mas no arquivo está "active": true e no n8n está desligado, é religado.
let fila;
try { fila = ordenarPorChamadas(arquivos.map(arq => ({ arq, w: JSON.parse(fs.readFileSync(arq, 'utf8')) }))); }
catch (e) { console.log(`::error title=Publicação::${e.message}`); process.exit(1); }
const falhou = new Set();
const MCP_TRIGGER = '@n8n/n8n-nodes-langchain.mcpTrigger', MARCADOR_MCP = 'caminho-guardado-no-n8n';
// Credencial ainda não criada no n8n (o id no arquivo começa com "a-criar", DEC-321): o workflow fica de fora, sem erro,
// e quem o chama também, com a versão que estava no ar. Depois que o Jean cria a credencial, um PR troca o id e publica.
const adiado = new Set();
const pendentes = w => w.nodes.flatMap(n => Object.values(n.credentials || {})).filter(c => /^a-criar/.test(String((c || {}).id || '')));
for (const { arq, w: lido } of fila) {
  const pend = pendentes(lido), esperando = nomesChamados(lido).filter(n => adiado.has(n));
  if (pend.length || esperando.length) {
    adiado.add(lido.name);
    console.log(`::warning title=n8n::não publiquei "${lido.name}": ` + (pend.length ? `a credencial "${pend[0].name}" ainda não existe no n8n (o id no arquivo é "${pend[0].id}"); crie a credencial e troque o id por PR` : `o sub-workflow ${esperando.map(n => `"${n}"`).join(', ')} espera uma credencial`) + '. Ele continua com a versão que estava no ar.');
    continue;
  }
  try {
    const travado = nomesChamados(lido).filter(n => falhou.has(n));
    if (travado.length) throw new Error(`não publiquei "${lido.name}" porque o sub-workflow ${travado.map(n => `"${n}"`).join(', ')} falhou acima; ele continua com a versão que estava no ar`);
    // Sub-workflow chamado que não está na lista, mas está desligado no n8n: liga antes (senão o n8n recusa quem chama).
    for (const n of nomesChamados(lido)) {
      const v = vivos.find(x => x.name === n);
      if (v && !v.active && !fila.some(i => i.w.name === n)) { await ativar(v.id, n); console.log(`::notice title=n8n::${n} (sub-workflow, ligado antes de "${lido.name}")`); }
    }
    const w = resolverSubworkflows(lido, vivos);
    let alvo = w.id && vivos.find(v => v.id === w.id);
    if (!alvo) {
      const mesmos = vivos.filter(v => v.name === w.name);
      if (mesmos.length > 1) throw new Error(`existem ${mesmos.length} workflows chamados "${w.name}" no n8n. Apague as cópias e rode de novo.`);
      alvo = mesmos[0];
      // O id do arquivo não existe no n8n, mas o nome existe: grava por cima pelo nome (nunca cria outro) e avisa, porque
      // quem guarda o id do arquivo (os callerIds do 02) fica errado até a próxima cópia gravar o id real.
      if (alvo && w.id) console.log(`::warning title=n8n::${w.name}: o id do arquivo (${w.id}) não existe no n8n; gravei por cima do mesmo nome (id ${alvo.id}). A próxima cópia grava o id real; confira os callerIds do 02.`);
    }
    // O caminho do MCP Server Trigger (o 07, DEC-353) fica só no n8n e no app do Claude: no git, o marcador. Publica com o
    // caminho que o nó já tem no n8n; o gatilho novo ganha um caminho longo e aleatório. O caminho nunca é impresso.
    if (w.nodes.some(n => n.type === MCP_TRIGGER)) {
      const vivo = alvo ? await api('GET', `/workflows/${alvo.id}`, undefined, R) : null;
      for (const n of w.nodes.filter(x => x.type === MCP_TRIGGER)) {
        const atual = String((vivo?.nodes || []).find(x => x.name === n.name && x.type === MCP_TRIGGER)?.parameters?.path || '');
        n.parameters = { ...n.parameters, path: atual && atual !== MARCADOR_MCP ? atual : 'rx-' + randomBytes(24).toString('hex') };
      }
    }
    // Manda as configurações completas; se esta versão do n8n recusar alguma, manda só as básicas.
    // O PUT tenta de novo na queda; o POST (criar) também, pela criarWorkflow, que procura pelo nome antes (DEC-423).
    const enviar = async (metodo, caminho) => {
      const mandar = corpo => metodo === 'POST' ? criarWorkflow(corpo) : api(metodo, caminho, corpo, { repetir: true });
      try { return await mandar(corpoWorkflow(w)); }
      catch (e) { if (!/HTTP 400/.test(e.message) || !/propert/i.test(e.message)) throw e; return await mandar(corpoWorkflow(w, SETTINGS_BASICAS)); }
    };
    let id, estavaAtivo = false;
    if (alvo) {
      id = alvo.id; estavaAtivo = !!alvo.active;
      if (estavaAtivo) {
        // Sub-workflow em uso por quem está ligado: se o n8n não deixar desligar, grava por cima e liga de novo abaixo.
        try { await api('POST', `/workflows/${id}/deactivate`, undefined, R); }
        catch (e) { if (!chamados.has(w.name)) throw e; console.log(`::notice title=n8n::${w.name}: o n8n não deixou desligar (sub-workflow em uso); gravo por cima e publico de novo.`); }
      }
      try { await enviar('PUT', `/workflows/${id}`); }
      catch (e) { if (estavaAtivo) await api('POST', `/workflows/${id}/activate`, undefined, R).catch(() => {}); throw e; }  // falhou: religa a versão que estava no ar
      alvo.active = false;
    } else {
      const novo = await enviar('POST', '/workflows');
      id = novo.id;
      // O n8n escolhe o id do workflow novo e ignora o do arquivo. Até a próxima cópia gravar o id real, quem guarda o
      // id do arquivo (os callerIds do 02, que recusa o "Notificar" de quem não está lá) fica errado.
      if (w.id !== id) console.log(`::warning title=n8n::${w.name}: criado com o id ${id} (o arquivo dizia ${w.id || 'nenhum'}). Peça uma cópia nova e ponha o id ${id} nos callerIds do 02 se ele tiver um "Notificar".`);
      vivos.push({ id, name: w.name, active: false });   // um workflow chamado pelo nome já pode ser achado pelos seguintes
    }
    // Sub-workflow chamado pelo nome é sempre ligado (o verificar.mjs também exige "active": true no arquivo).
    const ligar = chamados.has(w.name) || (w.active === undefined ? estavaAtivo : !!w.active);
    if (ligar) await ativar(id, w.name);
    console.log(`::notice title=n8n::${w.name} (${alvo ? 'atualizado' : 'criado'}${ligar ? ', ativo' : ', inativo'})`);
  } catch (e) {
    falhou.add(lido.name);
    problema(`n8n ${arq}`, e.message);
  }
}
// Religa quem chama um sub-workflow publicado agora e ficou desligado no n8n (ex.: o 04 depois do 54).
const publicados = new Set(fila.map(i => i.w.name).filter(n => !falhou.has(n) && !adiado.has(n)));
for (const w of todos) {
  if (!w.active || fila.some(i => i.w.name === w.name) || !nomesChamados(w).some(n => publicados.has(n))) continue;
  const v = acharVivo(w);
  if (!v || v.active) continue;
  try { await ativar(v.id, w.name); console.log(`::notice title=n8n::${w.name} (religado, chama um sub-workflow publicado agora)`); }
  catch (e) { problema(`n8n ${w.name}`, e.message); }
}
if (falhas) { console.log(`${falhas} problema(s) na publicação. Veja as linhas vermelhas acima.`); process.exit(1); }
