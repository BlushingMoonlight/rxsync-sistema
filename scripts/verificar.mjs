// Conferência que roda em todo pull request: JSON válido, nomes únicos, ligações entre nós e nomes dos SQL.
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process';
import { nomesChamados } from './n8n_api.mjs';
import { mesmoConteudo } from './conteudo_json.mjs';
let erros = 0; const erro = m => { erros++; console.log('❌ ' + m); };
const nomes = new Map(); const lidos = [];
const CREDENCIAIS = JSON.parse(fs.readFileSync('scripts/credenciais.json', 'utf8')).credenciais;
// A lista em si: nome e id únicos, id no formato do n8n, sem valor secreto.
for (const [i, k] of CREDENCIAIS.entries()) {
  if (!k.nome || !k.tipo || !k.servico || !Array.isArray(k.nos) || !Array.isArray(k.hosts)) erro(`scripts/credenciais.json: a credencial ${i + 1} precisa de nome, tipo, servico, nos e hosts`);
  // Credencial ainda não criada no n8n: o id começa com "a-criar" e a publicação deixa o workflow de fora (DEC-321, DEC-353).
  if (!/^[A-Za-z0-9]{16}$/.test(String(k.id || '')) && !/^a-criar-[a-z0-9-]+$/.test(String(k.id || ''))) erro(`scripts/credenciais.json: "${k.nome}" sem um id válido do n8n`);
  if (CREDENCIAIS.findIndex(x => x.nome === k.nome) !== i || CREDENCIAIS.findIndex(x => x.id === k.id) !== i) erro(`scripts/credenciais.json: nome ou id repetido em "${k.nome}"`);
}
// A comparação de JSON é pelo conteúdo, nunca pelo texto (ordem das chaves e espaço não contam).
if (!mesmoConteudo({ a: 1, b: { c: [1, { y: 1, x: 2 }] } }, { b: { c: [1, { x: 2, y: 1 }] }, a: 1 }) || mesmoConteudo({ a: [1, 2] }, { a: [2, 1] })) erro('scripts/conteudo_json.mjs: a comparação por conteúdo não funciona');
// DEC-611: o texto fixo das instruções (antes da linha "O QUE VALE SÓ PARA ESTA MENSAGEM") é guardado no cache da IA. Um campo que
// muda a cada mensagem ali faz o texto inteiro ser pago de novo em toda resposta.
for (const [f, nomeNo] of [['n8n/10 - Atendimento - IA de atendimento.json', 'Montar as instruções'], ['n8n/13 - Atendimento - Assistente de gestão.json', 'Montar as instruções (dono)']]) {
  const no = JSON.parse(fs.readFileSync(f, 'utf8')).nodes.find(n => n.name === nomeNo);
  const txt = String(no?.parameters?.assignments?.assignments?.[0]?.value || ''), corte = txt.indexOf('\nO QUE VALE SÓ PARA ESTA MENSAGEM\n');
  if (corte < 0) { erro(`${f}: o "${nomeNo}" não tem a linha "O QUE VALE SÓ PARA ESTA MENSAGEM" (DEC-611)`); continue; }
  for (const [achado] of txt.slice(0, corte).matchAll(/\$now|\$today|\b(?:ultima_resposta_txt|ultima_pergunta_txt|equipe_txt|historico(?:_txt)?|recon_txt|primeira|agora_txt|mensagem(?:_final)?)\b(?= *(?:\|\||\}\}|\?))/g)) erro(`${f}: "${achado}" muda a cada mensagem e está no texto fixo do "${nomeNo}"; ponha depois da linha "O QUE VALE SÓ PARA ESTA MENSAGEM" (DEC-611)`);
}
// A espera do 10 (DEC-611): 10 segundos para juntar as mensagens picadas; o que parece urgência, e a conversa de teste do site, 1 segundo.
{
  const conta = String(JSON.parse(fs.readFileSync('n8n/10 - Atendimento - IA de atendimento.json', 'utf8')).nodes.find(n => n.name === 'Aguardar')?.parameters?.amount || '');
  const espera = (content, name = 'Clínica Inventada') => { try { return new Function('$', 'return ' + conta.slice(3, -2))(() => ({ first: () => ({ json: { body: { content, inbox: { name } } } }) })); } catch { return 'erro'; } };
  const urgentes = [...JSON.parse(fs.readFileSync('scripts/urgencia_casos.json', 'utf8')).urgente, 'É URGENTE', 'passando mal agora', 'reação alérgica forte', 'meu pai tá mole e confuso', 'bebê com 39 de febre'];
  const comuns = ['oi', 'quero marcar uma consulta', 'pode ser quinta 15h', 'qual o valor?', 'quero remarcar', 'obrigada', '', null];
  for (const f of urgentes) if (espera(f) !== 1) erro(`o "Aguardar" do 10 não responde na hora a "${f}" (DEC-611)`);
  for (const f of comuns) if (espera(f) !== 10) erro(`o "Aguardar" do 10 não espera 10 segundos em "${f}" (DEC-611)`);
  if (espera('oi', 'Teste Widget - Inventado') !== 1) erro('o "Aguardar" do 10 não espera 1 segundo na conversa de teste do site (DEC-611)');
}
// DEC-495: o nó Postgres com {{ $json.query }} sem "=" troca o trecho pelo replace do JavaScript, que lê $', $&, $`, $$ e $< na
// consulta como padrões especiais: ela chega estragada ao banco. Olha só o que está dentro dos textos do Code (o que vem de
// ${...} não conta), fora os comentários, as expressões regulares e o texto novo de um .replace(...).
function padroesDoReplace(js) {
  const achados = []; let i = 0;
  const texto = fecha => {
    const antes = js.slice(Math.max(0, i - 200), i - 1); let t = '';
    while (i < js.length && js[i] !== fecha) {
      if (js[i] === '\\') { t += js[i + 1]; i += 2; }
      else if (fecha === '`' && js[i] === '$' && js[i + 1] === '{') { i += 2; codigo(true); t += '…'; }
      else t += js[i++];
    }
    i++;
    if (/\$['&`$<]/.test(t) && !/\.replace(All)?\([^\n]*,\s*$/.test(antes)) achados.push(t.match(/.{0,30}\$['&`$<].{0,10}/)[0]);
  };
  const codigo = dentro => {
    let fundo = 0, ant = '';
    while (i < js.length) {
      const c = js[i], d = js[i + 1];
      if (c === '/' && d === '/') { while (i < js.length && js[i] !== '\n') i++; continue; }
      if (c === '/' && d === '*') { const f = js.indexOf('*/', i + 2); i = f < 0 ? js.length : f + 2; continue; }
      if (c === "'" || c === '"' || c === '`') { i++; texto(c); ant = 'x'; continue; }
      if (c === '/' && (!ant || /[(,=:[!&|?{};+*%<>~^-]/.test(ant) || /\b(return|typeof)\s*$/.test(js.slice(Math.max(0, i - 12), i)))) {
        let classe = false; i++;
        while (i < js.length && js[i] !== '\n' && (classe || js[i] !== '/')) { if (js[i] === '\\') i++; else if (js[i] === '[') classe = true; else if (js[i] === ']') classe = false; i++; }
        i++; ant = 'x'; continue;
      }
      if (c === '{') fundo++;
      if (c === '}' && dentro && !fundo) { i++; return; }
      if (c === '}') fundo--;
      if (!/\s/.test(c)) ant = c;
      i++;
    }
  };
  codigo(false); return achados;
}
// A própria conferência: acusa os cinco primeiros e deixa passar $1, $${n}, comentário, expressão regular e .replace(...).
if ([String.raw`q = "o ~ '^[0-9]$'"`, String.raw`q = 'o ~ \'a$\''`, 'q = `DO $$ x $$`', "q = `${a ? `o ~ 'b$'` : ''}`", "q = `CASE WHEN o ~ '^[0-9]{1,2}$' THEN 1 END`"].some(x => padroesDoReplace(x).length !== 1)
  || padroesDoReplace("q = `x=$1::text AND y=$${n}::int ${/^a'$/.test(v) ? 'z$' : \"$2\"}`; // '^a$'\nr = v.replace(/[.*]/g, '\\\\$&') + '$3';").length)
  erro('scripts/verificar.mjs: a conferência dos padrões do replace na consulta não funciona (DEC-495)');
const AsyncFunction = (async () => {}).constructor;
// Avisos internos (DEC-296): o id do 02 (Avisos), a credencial "Evolution API" (a chave geral da Evolution) e os workflows
// que chamam a Evolution de verdade, os únicos que guardam essa credencial.
const ID_02 = 'h3mha5Vz9UKKlWZM', ID_EVOLUTION = '7RJK1QI2PSCAwlSg', WF_EVOLUTION = new Set(['05', '10', '12', '13', '23', '25', '31']);
// Caminho de um gatilho de sub-workflow (DEC-148, DEC-296): quem chama recebe o que sai do último nó que roda. Nenhum nó do
// caminho responde a webhook nem manda para dois nós ao mesmo tempo, todo caminho termina num dos nós de resposta, e só os
// workflows da lista podem chamar (callerPolicy workflowsFromAList).
let regraDoNome = '';
function caminhoDeSubworkflow(w, f, gatilho, finais, quem) {
  if (!w.nodes.some(n => n.name === gatilho && /executeWorkflowTrigger$/.test(n.type))) { erro(`${f}: falta o gatilho "${gatilho}"`); return; }
  const vistos = new Set(); const fila = [gatilho];
  while (fila.length) { const x = fila.shift(); if (vistos.has(x)) continue; vistos.add(x); for (const o of w.connections[x]?.main || []) for (const c of o || []) fila.push(c.node); }
  for (const x of vistos) {
    const nn = w.nodes.find(n => n.name === x);
    if (/respondToWebhook$/.test(nn?.type || '')) erro(`${f}: o "${x}" responde a webhook, mas está no caminho do "${gatilho}" (a resposta é o último nó)`);
    if ((w.connections[x]?.main || []).some(o => (o || []).length > 1)) erro(`${f}: o "${x}" (do caminho do "${gatilho}") manda para dois nós ao mesmo tempo; quem chama recebe o que sai do último nó que roda (DEC-148)`);
    // Parar com erro também fecha o caminho: quem chama recebe o erro, nunca uma resposta pela metade.
    if (!finais.includes(x) && !/stopAndError$/.test(nn?.type || '') && !(w.connections[x]?.main || []).some(o => (o || []).length)) erro(`${f}: o caminho do "${gatilho}" termina no "${x}"; tem de terminar em ${finais.map(y => `"${y}"`).join(' ou ')} (DEC-148)`);
    if (finais.includes(x) && (w.connections[x]?.main || []).some(o => (o || []).length)) erro(`${f}: o "${x}" é a resposta do "${gatilho}" e não pode mandar para outro nó`);
  }
  for (const y of finais) if (!vistos.has(y)) erro(`${f}: o caminho do "${gatilho}" não chega ao "${y}"`);
  const st = w.settings || {};
  if (st.callerPolicy !== 'workflowsFromAList' || String(st.callerIds || '') !== quem.join(',')) erro(`${f}: só ${quem.join(' e ')} podem chamar este workflow (callerPolicy workflowsFromAList, callerIds ${quem.join(',')}; DEC-296)`);
}
// Corpo da última versão de uma função do banco (o SQL de número mais alto que a cria).
const ultimaFuncao = nome => { let t = ''; for (const x of (fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort() : []))
  for (const m of fs.readFileSync(path.join('sql', x), 'utf8').matchAll(new RegExp('REPLACE FUNCTION ' + nome + '\\([\\s\\S]*?\\$\\$([\\s\\S]*?)\\$\\$', 'g'))) t = m[1]; return t; };
for (const f of fs.existsSync('n8n') ? fs.readdirSync('n8n').filter(x => x.endsWith('.json')) : []) {
  let w; try { w = JSON.parse(fs.readFileSync(path.join('n8n', f), 'utf8')); } catch (e) { erro(`${f}: JSON inválido (${e.message})`); continue; }
  if (!w.name || !Array.isArray(w.nodes)) { erro(`${f}: falta name ou nodes`); continue; }
  // DEC-349 (sql/192): o "Conferir erros da rodada" e o "Registrar rodada com sucesso" são o último ramo de cada gatilho de
  // horário ou webhook (no 10 e no webhook do Asaas do 32, do nó que confere a assinatura ou o token), e a lista do
  // "Conferir" tem todos os nós que "continuam se falhar", com a saída de erro certa: um nó desses fora dela daria um
  // sucesso falso. O 06 e o 08 (só sub-workflows) ficam sem eles (DEC-148).
  {
    const CONF = 'Conferir erros da rodada', REG = 'Registrar rodada com sucesso', no = x => w.nodes.find(n => n.name === x);
    const gatilhos = w.nodes.filter(n => /\.(scheduleTrigger|webhook)$/.test(n.type));
    if (gatilhos.length && !no(CONF)) erro(`${f}: falta o "${CONF}" (DEC-349)`);
    else if (no(CONF)) {
      const nos = w.nodes.filter(n => n.name !== CONF && n.name !== REG).flatMap(n => {
        const m = n.onError || (n.continueOnFail ? 'continueRegularOutput' : '');
        if (m === 'continueRegularOutput') return [[n.name, 0]];
        if (m === 'continueErrorOutput') { const k = (w.connections[n.name]?.main || []).length; return [[n.name, k >= 2 ? k - 1 : 1]]; }
        return [];
      });
      const js = String(no(CONF).parameters?.jsCode || '');
      const ler = k => { try { return JSON.parse((js.match(new RegExp('^const ' + k + ' = (.*);$', 'm')) || [])[1] || 'null'); } catch { return null; } };
      if (JSON.stringify(ler('NOS')) !== JSON.stringify(nos)) erro(`${f}: a lista NOS do "${CONF}" não bate com os nós que "continuam se falhar" (DEC-349); gere de novo`);
      // TODOS: os nós que rodaram dizem de que caminho é a rodada (a falha só conta pelo nó dela, DEC-349).
      const todos = w.nodes.filter(n => n.name !== CONF && n.name !== REG && !/stickyNote$/.test(n.type)).map(n => n.name);
      if (JSON.stringify(ler('TODOS')) !== JSON.stringify(todos)) erro(`${f}: a lista TODOS do "${CONF}" não bate com os nós do workflow (DEC-349); gere de novo`);
      // A chamada sem assinatura (o 10) ou sem o token do Asaas (o 32) nunca conta como sucesso (DEC-119).
      if (f.startsWith('10 ') && !/^const PORTA = .*\$\('Assinatura vale\?'\).*motivo === 'ok'/m.test(js)) erro(`${f}: o "${CONF}" precisa da PORTA da assinatura (a chamada sem assinatura certa não conta, DEC-119 e DEC-349)`);
      if (f.startsWith('32 ') && !/^const PORTA = .*\$\('Conferir token'\).*valido === true/m.test(js)) erro(`${f}: o "${CONF}" precisa da PORTA do token (a chamada sem o token do Asaas não conta, DEC-119 e DEC-349)`);
      // Os dois nós nunca param a execução: com o banco fora ou um erro aqui, ela segue sem falha.
      for (const x of [CONF, REG]) if (no(x)?.onError !== 'continueRegularOutput') erro(`${f}: o "${x}" precisa de "continuar se falhar" (onError continueRegularOutput; DEC-349)`);
      if ((w.connections[CONF]?.main?.[0] || []).map(c => c.node).join() !== REG) erro(`${f}: o "${CONF}" tem de ir só para o "${REG}" (DEC-349)`);
      const pais = Object.entries(w.connections).filter(([, v]) => (v.main || []).some(o => (o || []).some(c => c.node === CONF))).map(([k]) => k);
      const esperados = gatilhos.map(g => f.startsWith('10 ') && g.name === 'Webhook' ? 'Conferir assinatura' : f.startsWith('32 ') && g.name === 'Webhook (Asaas da clínica)' ? 'Conferir token' : g.name);
      if (pais.sort().join('|') !== esperados.sort().join('|')) erro(`${f}: o "${CONF}" tem de sair de cada gatilho (${esperados.join(', ')}), como o último ramo (DEC-349)`);
      const y = no(CONF).position?.[1] ?? 0;
      if (w.nodes.some(n => n.name !== CONF && n.name !== REG && (n.position?.[1] ?? 0) >= y)) erro(`${f}: o "${CONF}" tem de ficar abaixo de todos os nós (o n8n roda os ramos de cima para baixo; DEC-349)`);
      for (const p of pais) { const o = w.connections[p].main[0] || []; if (o[o.length - 1]?.node !== CONF) erro(`${f}: o "${CONF}" tem de ser a última ligação do "${p}" (DEC-349)`); }
    }
  }
  // DEC-540: o "Always Output Data" num nó de mais de uma saída (If, Switch, saída de erro) faz o n8n 2 correr também o caminho vazio, e o n8n 3 não.
  for (const n of w.nodes) if (n.alwaysOutputData && (n.onError === 'continueErrorOutput' || (w.connections?.[n.name]?.main || []).length > 1 || /\.(if|switch)$/.test(n.type)))
    erro(`${f}: o nó "${n.name}" tem mais de uma saída e o "Always Output Data" ligado: o n8n 2 corre os dois caminhos, e o n8n 3, só o certo (DEC-540); desligue`);
  // Credencial sempre pelo nome e pelo id da lista (scripts/credenciais.json), e só no serviço dela (no molde do marialuisa-sistema, DEC-079 de lá).
  for (const n of w.nodes) for (const [tipo, c] of Object.entries(n.credentials || {})) {
    if (!c || !c.name) { erro(`${f}: o nó "${n.name}" usa uma credencial ${tipo} sem nome`); continue; }
    if (!c.id) { erro(`${f}: o nó "${n.name}" cita a credencial "${c.name}" sem id: só o nome deixa o n8n ligar outra credencial do mesmo tipo`); continue; }
    const k = CREDENCIAIS.find(x => x.nome === c.name);
    if (!k) { erro(`${f}: o nó "${n.name}" usa a credencial "${c.name}", que não está em scripts/credenciais.json`); continue; }
    if (k.tipo !== tipo) erro(`${f}: o nó "${n.name}" usa "${c.name}" como ${tipo}, mas ela é ${k.tipo}`);
    if (c.id !== k.id) erro(`${f}: o nó "${n.name}" cita "${c.name}" com o id ${c.id}, mas a lista (scripts/credenciais.json) diz ${k.id}`);
    const tn = String(n.type).split('.').pop();
    if (!k.nos.includes(tn)) erro(`${f}: o nó "${n.name}" (${tn}) usa "${c.name}", que é só de ${k.nos.join(', ')} (serviço: ${k.servico})`);
    if (tn === 'httpRequest') {
      const u = String(n.parameters?.url || '').replace(/^=/, '').trim(), h = (u.match(/^https?:\/\/([A-Za-z0-9.-]+)/) || [])[1];
      if (h ? !k.hosts.includes(h.toLowerCase()) : !k.url_dinamica) erro(`${f}: o nó "${n.name}" usa "${c.name}" em ${h || 'um endereço de expressão'}, fora do serviço dela (${k.servico}; scripts/credenciais.json)`);
    }
  }
  // O nome da assistente (DEC-307, DEC-498): o "Montar" e o "É o dono?" do 10 e os dois do 13 têm de achar o MESMO nome.
  for (const n of w.nodes) if (/const nome_assistente =/.test(n.parameters?.jsCode || '')) {
    const regra = ['_NAO_NOME', '_mNome', '_semAcento', '_daClinica', 'nome_assistente'].map(v => (n.parameters.jsCode.match(new RegExp('^\\s*const ' + v + ' =.*$', 'm')) || [''])[0].trim()).join('\n');
    if (regraDoNome && regra !== regraDoNome) erro(`${f}: o nó "${n.name}" acha o nome da assistente por outra regra; deixe as linhas iguais às do "Montar" do 10 (DEC-498)`);
    regraDoNome = regraDoNome || regra;
  }
  lidos.push({ f, w });
  if (nomes.has(w.name)) erro(`"${w.name}" aparece em ${nomes.get(w.name)} e em ${f}`); nomes.set(w.name, f);
  const nos = new Set(w.nodes.map(n => n.name));
  if (nos.size !== w.nodes.length) erro(`${f}: dois nós com o mesmo nome`);
  // O padrão dos nomes (Pacote F da #265, DEC-379; regras 3 a 5 do docs/nomes/proposta.md): o webhook se chama "Webhook" ou
  // "Webhook (assunto)"; o agendamento, "A cada minuto", "A cada hora", "A cada N minutos", "A cada N horas" ou "Todo dia às
  // 4h" (com ou sem minutos e um "(assunto)" no fim); a nota principal, "Leia-me" (uma só), e as outras, "Nota: assunto".
  for (const n of w.nodes) {
    const tn = String(n.type).split('.').pop();
    if (tn === 'webhook' && !/^Webhook(?: \([^()]+\))?$/.test(n.name))
      erro(`${f}: o webhook "${n.name}" foge do padrão: "Webhook" ou "Webhook (assunto)" (regra 3, DEC-379)`);
    if (/^(scheduleTrigger|cron|interval)$/.test(tn) && !/^(?:A cada (?:minuto|hora|\d+ minutos|\d+ horas)|Todo dia às \d{1,2}h(?:\d{2})?)(?: \([^()]+\))?$/.test(n.name))
      erro(`${f}: o agendamento "${n.name}" foge do padrão: "A cada N minutos", "A cada hora" ou "Todo dia às 4h" (regra 4, DEC-379)`);
    if (tn === 'stickyNote' && n.name !== 'Leia-me' && !/^Nota: \S/.test(n.name))
      erro(`${f}: a nota "${n.name}" foge do padrão: a principal é "Leia-me", as outras "Nota: assunto" (regra 5, DEC-379)`);
  }
  if (w.nodes.filter(n => /stickyNote$/.test(n.type) && n.name === 'Leia-me').length > 1) erro(`${f}: mais de uma nota "Leia-me" (regra 5, DEC-379)`);
  // Toda referência $('Nó') precisa apontar para um nó que existe neste workflow.
  const textos = []; (function junta(o) { if (typeof o === 'string') textos.push(o); else if (o && typeof o === 'object') Object.values(o).forEach(junta); })(w.nodes.map(n => n.parameters));
  for (const t of textos) for (const m of t.matchAll(/\$\(\s*(['"])(.+?)\1\s*\)/g)) if (!nos.has(m[2])) erro(`${f}: referência ao nó "${m[2]}", que não existe`);
  // Recursos por clínica (DEC-063, sql/029): o que o plano libera vem SEMPRE da rx_recursos (plano + liberações).
  // Conferir o nome do plano direto num workflow ("começa com essencial/enterprise") ou o limite das informações extras
  // por nome deixaria a liberação de fora.
  const PLANO_DIRETO = [/\/\^essencial\/i\.test\(/i, /startsWith\(\s*['"]essencial['"]\s*\)/i, /I?LIKE\s+'essencial%'/i, /~\*\s*'\^essencial'/i,
    /~\*\s*'\^enterprise'/i, /\/\^enterprise\/i\.test\(/i, /startsWith\(\s*['"]enterprise['"]\s*\)/i, /Essencial\s*:\s*500/];
  for (const n of w.nodes) {
    const t = JSON.stringify(n.parameters || {});
    const p = PLANO_DIRETO.find(r => r.test(t));
    if (p) erro(`${f}: o nó "${n.name}" confere o plano pelo nome (${p}); use os recursos da rx_recursos (sql/029, DEC-063)`);
  }
  // n8n.rxsync.com.br é de um n8n antigo do Jean (DEC-052): nenhum workflow pode chamar esse servidor.
  for (const t of textos) if (/n8n\.rxsync\.com\.br/i.test(t)) { erro(`${f}: aponta para n8n.rxsync.com.br, o n8n antigo (DEC-052); use https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io`); break; }
  // require no nó Code (DEC-108, DEC-228): o n8n só libera o módulo 'crypto' (NODE_FUNCTION_ALLOW_BUILTIN=crypto no
  // serviço do n8n), e só o "Conferir origem" do 00 o usa, com o Web Crypto de reserva. Nenhum outro nó usa require.
  for (const n of w.nodes) {
    const cod = String(n.parameters?.jsCode || '').replace(/\/\/.*$/gm, '');
    // Qualquer "require" que não seja exatamente require('crypto') no nó liberado é acusado (também r = require; r('fs')).
    const total = (cod.match(/\brequire\b/g) || []).length, certos = (cod.match(/\brequire\('crypto'\)/g) || []).length;
    // O 07 (Fase 4, DEC-233) confere a mesma prova, do mesmo jeito; sai no PR 6 do plano.
    const liberado = /^0[07] - /.test(w.name) && n.name === 'Conferir origem' && total === certos;
    if (total && !liberado) erro(`${f}: o nó "${n.name}" usa require; só o "Conferir origem" do 00 usa o require('crypto') (DEC-108, DEC-228)`);
  }
  // Tokens e códigos nunca com Math.random (#92): sorteio no banco (rx_token_28, gen_random_bytes) ou crypto.
  for (const n of w.nodes)
    for (const linha of String(n.parameters?.jsCode || '').split('\n'))
      if (/Math\.random/.test(linha.replace(/\/\/.*$/, '')) && /ALFABETO|alfabeto|caracteres|toString\(36\)/i.test(linha.replace(/\/\/.*$/, '')))
        erro(`${f}: o nó "${n.name}" sorteia token ou código com Math.random; use rx_token_28 no banco (sql/029, #92)`);
  // Todo nó Code precisa compilar: um erro de sintaxe (ex.: const repetido) faz o nó parar em toda execução.
  // A consulta montada em Code para um nó Postgres com {{ }} sem "=" (12, 24 e 32) não pode ter esses padrões (DEC-495).
  if (w.nodes.some(n => /\.postgres(Tool)?$/.test(n.type) && /^(?!=)[\s\S]*\{\{/.test(String(n.parameters?.query || ''))))
    for (const n of w.nodes) if (/\bquery\b/.test(n.parameters?.jsCode || '')) for (const t of padroesDoReplace(n.parameters.jsCode))
      erro(`${f}: o nó "${n.name}" monta uma consulta com um cifrão que o n8n troca ($', $&, $\`, $$ ou $<): ${t}. Escreva sem ele, por exemplo com SIMILAR TO (DEC-495)`);
  for (const n of w.nodes) for (const campo of ['jsCode', 'functionCode']) {
    const codigo = n.parameters?.[campo]; if (typeof codigo !== 'string') continue;
    try { new AsyncFunction(codigo); } catch (e) { erro(`${f}: o código do nó "${n.name}" não compila (${e.message})`); }
  }
  // Workflow 24: toda ação do painel tratada no "Montar consulta agenda" precisa estar na lista do "Porteiro";
  // senão o Porteiro responde "Ação inválida" antes de a ação chegar à consulta.
  if (/^24 - /.test(w.name)) {
    const cod = nome => (w.nodes.find(n => n.name === nome) || {}).parameters?.jsCode || '';
    const lista = (cod('Porteiro').match(/\[([^\]]*)\]\.includes\(acao\)/) || [])[1];
    if (!lista) erro(`${f}: não achei a lista de ações aceitas no nó "Porteiro"`);
    else {
      const aceitas = new Set([...lista.matchAll(/'([a-z_]+)'/g)].map(m => m[1]));
      const tratadas = new Set([...cod('Montar consulta agenda').matchAll(/'(agenda_[a-z_]+)'/g)].map(m => m[1]));
      for (const a of tratadas) if (!aceitas.has(a)) erro(`${f}: a ação "${a}" é tratada no "Montar consulta agenda" mas falta na lista do "Porteiro"`);
      // Aba Pacientes (sql/026): as ações do objeto ACOES do "Montar consulta de pacientes" e as paciente_ do Porteiro
      // precisam ser as mesmas (uma ação só de um lado ou é recusada no Porteiro, ou volta "acao" do banco).
      const pac = new Set([...cod('Montar consulta de pacientes').matchAll(/\b(paciente_[a-z_]+):\s*'/g)].map(m => m[1]));
      if (!pac.size) erro(`${f}: não achei as ações no nó "Montar consulta de pacientes"`);
      for (const a of pac) if (!aceitas.has(a)) erro(`${f}: a ação "${a}" é tratada no "Montar consulta de pacientes" mas falta na lista do "Porteiro"`);
      for (const a of aceitas) if (a.startsWith('paciente_') && !pac.has(a)) erro(`${f}: a ação "${a}" está no "Porteiro" mas não é tratada no "Montar consulta de pacientes"`);
    }
  }
  // Link de conexão com prazo (DEC-094, sql/040). O 23 acha a clínica pela rx_conexao_achar (que dá o prazo) e o "Achar
  // cliente" recusa o link vencido; o 23 não guarda as execuções que dão certo (passam o QR e o token). O link novo vem da
  // rx_conexao_pedir. O "reenviar o link do painel" do 24 saiu com o painel antigo (sql/100, DEC-212).
  // Nenhum workflow monta o link conectar.html?t= (o 22, que montava, saiu na DEC-472); a Central monta no banco.
  if (/^23 - /.test(w.name)) {
    const n = nome => w.nodes.find(x => x.name === nome) || {};
    if (!/rx_conexao_achar\(\$1::text, \$2::text\)/.test(n('Ler cadastros (link)').parameters?.query || '')) erro(`${f}: o "Ler cadastros (link)" precisa achar a clínica pela rx_conexao_achar(token da conexão, sessão) (DEC-094, DEC-212)`);
    if (!/_prazo_ok/.test(n('Achar cliente').parameters?.jsCode || '')) erro(`${f}: o "Achar cliente" precisa recusar o link de conexão vencido (_prazo_ok, DEC-094)`);
    if (w.settings?.saveDataSuccessExecution !== 'none' || w.settings?.saveDataErrorExecution !== 'none') erro(`${f}: o 23 não pode guardar execuções (QR e token, DEC-094)`);
    if (/TRANSICAO/.test(n('Achar cliente').parameters?.jsCode || '')) erro(`${f}: a transição do token da conexão no "testar" acabou (PR 0.3, DEC-094)`);
  }
  if (/^24 - /.test(w.name)) {
    const n = nome => w.nodes.find(x => x.name === nome) || {};
    const prox = nome => ((w.connections[nome]?.main || [])[0] || []).map(c => c.node);
    if (w.nodes.some(x => /reenv/i.test(x.name) && !/pagamento|onboarding/i.test(x.name)) || /'reenviar'/.test(n('Porteiro').parameters?.jsCode || ''))
      erro(`${f}: o "reenviar o link do painel" saiu com o painel antigo (sql/100, DEC-212)`);
    if (!/rx_conexao_pedir\(/.test(n('Pedir link de conexão').parameters?.query || '')) erro(`${f}: o "Pedir link de conexão" precisa usar a rx_conexao_pedir (DEC-094)`);
    if (/token_conexao/.test(n('Responder abertura').parameters?.responseBody || '')) erro(`${f}: o "abrir" não devolve mais o token da conexão (PR 0.3, DEC-094)`);
  }
  // Entrada do painel com e-mail e senha (DEC-097, sql/042; DEC-212, sql/100): nenhum e-mail leva o token do painel, e os
  // workflows que o painel chama acham a clínica SÓ pela sessão do cabeçalho x-rxsync-painel (rx_painel_token(sessão)). O
  // token que vinha no endereço (?t=) não é lido em lugar nenhum: nenhum nó desses workflows lê body.token (menos o 23, em
  // que o token é o do link de conexão), chama as assinaturas antigas com o token, nem cita a chave do link de antes.
  // No 23, o código (QR) só sai pelo link de conexão antes do go-live ou pela sessão do painel ("Pode mostrar o código?").
  if (textos.some(t => /autoedicao\.html/.test(t))) erro(`${f}: nenhum workflow cita mais a página do painel antigo (saiu na DEC-213; a entrada do painel é o /painel/, com e-mail e senha)`);
  // DEC-148 (sql/062): o 13 acha a clínica pela rx_painel_cliente (a sessão ou o código de uso único do 10); o 23, pela
  // rx_conexao_achar (a sessão ou o token da conexão).
  if (/^(12|13|24|32) - /.test(w.name) && !w.nodes.some(n => /postgres$/.test(n.type) && (/rx_painel_token\(/.test(n.parameters?.query || '') || (/^13 - /.test(w.name) && /rx_painel_cliente\(/.test(n.parameters?.query || '')))))
    erro(`${f}: o painel manda a sessão no cabeçalho x-rxsync-painel; a clínica precisa vir da rx_painel_token (DEC-097; no 13, a rx_painel_cliente, DEC-148)`);
  if (/^(12|13|23|24|29|32) - /.test(w.name)) for (const n of w.nodes) {
    const t = JSON.stringify(n.parameters || {});
    if (!/^23 - /.test(w.name) && /\bbody(\s*\|\|\s*\{\})?\)?\.token\b|\bb\.token\b/.test(t)) erro(`${f}: o nó "${n.name}" lê o token do pedido (body.token); o painel só entra pela sessão (DEC-212)`);
    if (/rx_painel_token\([^()]*,|rx_painel_papel\([^()]*,|rx_painel_pode\((?:[^(),]*,){3}|rx_painel_cadastro_gravar\((?:[^(),]*,){3}|rx_painel_cliente\((?:[^(),]*,){3}|rx_conexao_achar\([^(),]*\)/.test((n.parameters?.query || '').replace(/--[^\n]*/g, '').replace(/::[a-z]+/g, '').replace(/NULLIF\(([^()]*)\)/g, 'x')))
      erro(`${f}: o nó "${n.name}" chama uma função do painel com a assinatura antiga (com o token); use a do sql/100 (DEC-212)`);
    if (/painel_link_antig[o]|senha_pedir_lin[k]|link\s+antigo/.test(t)) erro(`${f}: o nó "${n.name}" ainda cita o link de antes do painel (DEC-212)`);
  }
  if (/^23 - /.test(w.name)) {
    const prox = (nome, i) => ((w.connections[nome]?.main || [])[i] || []).map(c => c.node).join();
    if (prox('Já conectado?', 1) !== 'Pode mostrar o código?' || prox('Pode mostrar o código?', 0) !== 'Existe instância?' || !/so_conectado/.test(JSON.stringify(w.nodes.find(x => x.name === 'Pode mostrar o código?')?.parameters || {})))
      erro(`${f}: entre "Já conectado?" (não) e "Existe instância?" precisa ficar o "Pode mostrar o código?" (so_conectado: depois do go-live, o link não mostra o código, DEC-097)`);
  }
  if (/^29 - /.test(w.name)) {
    const n = nome => w.nodes.find(x => x.name === nome) || {};
    if (w.settings?.saveDataSuccessExecution !== 'none' || w.settings?.saveDataErrorExecution !== 'none' || w.settings?.saveManualExecutions !== false)
      erro(`${f}: o 29 não pode guardar execuções (senha e códigos, DEC-097)`);
    if (!/rx_painel_preparar\(/.test(n('Preparar (código)').parameters?.query || '') || !/rx_painel\(/.test(n('Executar ação').parameters?.query || '') || !/rx_painel_envio\(/.test(n('Registrar envio').parameters?.query || ''))
      erro(`${f}: o 29 só fala com o banco pelas funções fixas rx_painel_preparar, rx_painel_envio e rx_painel (sql/042)`);
    for (const [no, campo] of [['Mandar código por e-mail', 'email_codigo'], ['Mandar aviso por e-mail', 'email_aviso']]) {
      const corpo = String(n(no).parameters?.jsonBody || '');
      if (!corpo.includes(`to: [$json.r.${campo}.para]`) || /\$\('Porteiro'\)|\.body\b|dados/.test(corpo)) erro(`${f}: o "${no}" só pode mandar para $json.r.${campo}.para (o e-mail que está no banco, DEC-097)`);
    }
    if (/email_codigo|email_aviso|codigo/.test((n('Juntar resposta').parameters?.jsCode || '').replace(/\/\/[^\n]*/g, '').replace(/'Mandar aviso por e-mail'/g, '')))
      erro(`${f}: o código e os e-mails não podem passar pelo "Juntar resposta" (só a resposta e o aviso interno)`);
    const cod = n('Porteiro').parameters?.jsCode || '';
    if (!/k\.startsWith\('_'\)\) delete dados\[k\]/.test(cod)) erro(`${f}: o Porteiro precisa apagar as chaves de "dados" que começam com "_" (só o 29 põe o navegador do aceite)`);
    const lista = nome => ((cod.match(new RegExp('const ' + nome + ' = \\[([^\\]]*)\\]')) || [])[1] || '').match(/'[a-z_]+'/g) || [];
    const sql = ['rx_painel_preparar', 'rx_painel', 'rx_painel_tour', 'rx_painel_push'].map(ultimaFuncao).join('\n');
    for (const a of [...lista('MANDA_CODIGO'), ...lista('DIRETAS')]) if (!sql.includes(a)) erro(`${f}: a ação ${a} do Porteiro não é tratada pela rx_painel_preparar, pela rx_painel, pela rx_painel_tour (sql/081) nem pela rx_painel_push (sql/082)`);
    if (!lista('MANDA_CODIGO').length || !lista('DIRETAS').length) erro(`${f}: o Porteiro do 29 precisa das listas MANDA_CODIGO e DIRETAS`);
  }
  // Equipe no painel (DEC-115, sql/051): toda ação do painel nos workflows 12, 23, 24, 29 (com sessão) e 32 está na lista
  // fechada rx_painel_acao_nivel ("todos" ou "dono"), e o workflow pergunta ao banco (rx_painel_pode) antes de fazer. No 24,
  // o cadastro só é gravado pela rx_painel_cadastro_gravar (que recusa de novo). Vale para todos os planos (DEC-063).
  {
    const ACOES_PAINEL = { '12': ['Validar pedido', 'integracao_'], '23': ['Porteiro', 'conexao_'], '24': ['Porteiro', ''], '32': ['Validar pedido (painel)', 'asaas_'] };
    const num = (w.name.match(/^(\d\d) - /) || [])[1];
    const nivel = ultimaFuncao('rx_painel_acao_nivel');
    const [todos, dono] = [...nivel.matchAll(/ARRAY\[([\s\S]*?)\]\)/g)].map(m => new Set([...m[1].replace(/--[^\n]*/g, '').matchAll(/'([a-z_]+)'/g)].map(x => x[1])));
    const classificar = (acoes, onde) => {
      if (!todos || !dono) { erro('rx_painel_acao_nivel: não achei as listas "todos" e "dono" (sql/051)'); return; }
      for (const a of acoes) {
        if (!todos.has(a) && !dono.has(a)) erro(`${f}: a ação "${a}" (${onde}) não está na lista rx_painel_acao_nivel ("todos" ou "dono", DEC-115)`);
        if (todos.has(a) && dono.has(a)) erro(`rx_painel_acao_nivel: a ação "${a}" está nas duas listas`);
      }
    };
    if (ACOES_PAINEL[num]) {
      const [no, prefixo] = ACOES_PAINEL[num];
      const cod = (w.nodes.find(x => x.name === no) || {}).parameters?.jsCode || '';
      const m = cod.match(/if \(!\[([^\]]*)\]\.includes\(acao\)\)/);
      if (!m) erro(`${f}: não achei a lista de ações do painel no nó "${no}"`);
      else classificar([...m[1].matchAll(/'([a-z_]+)'/g)].map(x => prefixo + x[1]), no);
      if (!w.nodes.some(n => /postgres$/.test(n.type) && /rx_painel_pode\(/.test(n.parameters?.query || '')))
        erro(`${f}: o painel precisa perguntar ao banco o que a equipe pode fazer (rx_painel_pode, DEC-115)`);
    }
    // #82 (DEC-140): cada ação que a API (26) repassa ao 24 (mapa PAINEL do Porteiro do 26) existe no Porteiro do 24.
    if (num === '26') {
      const l24 = lidos.find(({ w: x }) => /^24 - /.test(x.name));
      const c24 = String((l24?.w.nodes.find(x => x.name === 'Porteiro') || {}).parameters?.jsCode || '');
      const m24 = c24.match(/if \(!\[([^\]]*)\]\.includes\(acao\)\)/);
      const do24 = new Set(m24 ? [...m24[1].matchAll(/'([a-z_]+)'/g)].map(x => x[1]) : []);
      const c26 = String((w.nodes.find(x => x.name === 'Porteiro') || {}).parameters?.jsCode || '');
      const mapa = (c26.match(/const PAINEL = \{([\s\S]*?)\};/) || [])[1];
      if (!mapa) erro(`${f}: não achei o mapa PAINEL no Porteiro do 26 (#82)`);
      else for (const [, de, para] of mapa.matchAll(/([a-z_]+): '([a-z_]+)'/g))
        if (!do24.has(para)) erro(`${f}: a ação "${de}" da API vai para "${para}", que o Porteiro do 24 não aceita (#82)`);
    }
    if (num === '24') for (const n of w.nodes) if (/rx_tabela_atualizar\(/.test(n.parameters?.query || ''))
      erro(`${f}: o nó "${n.name}" grava o cadastro sem a rx_painel_cadastro_gravar (a equipe não muda o que só o dono muda, DEC-115)`);
    if (num === '29') {
      const cod = (w.nodes.find(x => x.name === 'Porteiro') || {}).parameters?.jsCode || '';
      const diretas = ((cod.match(/const DIRETAS = \[([^\]]*)\]/) || [])[1] || '').match(/'[a-z_]+'/g) || [];
      const SEM_SESSAO = ['entrar_codigo', 'senha_nova', 'retomar', 'lembranca_usada', 'sair', 'conta_exclusao_ver', 'conta_exclusao_confirmar'];
      classificar(diretas.map(x => x.slice(1, -1)).filter(a => !SEM_SESSAO.includes(a)), 'Porteiro');
    }
  }
  if (textos.some(t => /conectar\.html\?t=/.test(t))) erro(`${f}: nenhum workflow monta o link conectar.html?t= (o link novo sai da rx_conexao_pedir ou da Central, DEC-094)`);
  // Workflow 13 (assistente de gestão): só lê pacientes. A ferramenta ver_paciente pode chamar paciente_listar e
  // paciente_ver; nenhuma outra ação de paciente (salvar, juntar, excluir, não contatar, importar) pode aparecer aqui.
  if (/^13 - /.test(w.name)) {
    const acoesPac = new Set(textos.flatMap(t => [...t.matchAll(/\bpaciente_[a-z_]+/g)].map(m => m[0])).filter(a => a !== 'paciente_id'));
    for (const a of acoesPac) if (!['paciente_listar', 'paciente_ver'].includes(a)) erro(`${f}: o assistente de gestão só pode ler pacientes, mas aparece a ação "${a}"`);
    if (!w.nodes.some(n => n.name === 'ver_paciente')) erro(`${f}: falta a ferramenta "ver_paciente"`);
  }
  // Link de pagamento (DEC-091): o link e o texto saem do banco (rx_pagamento_a_enviar), nunca do Agente IA. O nó que
  // envia só manda o texto montado no "Montar mensagem de pagamento", que só lê a lista do "Consultas para pagar".
  // Webhook do Chatwoot assinado (#91, A-01 e A-08, DEC-119, sql/052): o Webhook do 10 entrega o corpo cru e vai só para
  // a conferência da assinatura (feita no banco, rx_chatwoot_assinatura); a mensagem só segue pelo "Seguir?". O assistente
  // de gestão só abre depois de o telefone do dono ser conferido na conversa do Chatwoot ("Dono confirmado?").
  if (/^10 - /.test(w.name)) {
    const no = n => w.nodes.find(x => x.name === n) || {};
    const saem = de => ((w.connections[de] || {}).main || []).map(o => (o || []).map(c => c.node).join());
    const entram = para => Object.keys(w.connections).filter(de => ((w.connections[de] || {}).main || []).flat().filter(Boolean).some(c => c.node === para));
    if ((no('Webhook').parameters?.options || {}).rawBody !== true) erro(`${f}: o Webhook do 10 precisa da opção "Raw Body" (a assinatura do Chatwoot é sobre o corpo cru, DEC-119)`);
    if (saem('Webhook').join('|') !== 'Conferir assinatura') erro(`${f}: o Webhook do 10 só pode ir para o "Conferir assinatura" (DEC-119)`);
    if (!/\brx_chatwoot_assinatura\(/.test(no('Assinatura vale?').parameters?.query || '')) erro(`${f}: o "Assinatura vale?" precisa usar rx_chatwoot_assinatura (sql/052)`);
    if (entram('Mensagem nova do paciente?').join() !== 'Seguir?' || saem('Seguir?')[0] !== 'Mensagem nova do paciente?') erro(`${f}: a mensagem só segue pelo "Seguir?" (saída verdadeira) depois da assinatura (DEC-119)`);
    if (entram('Histórico do dono').join() !== 'É mesmo o dono?' || saem('Falar com o assistente do dono?')[0] !== 'Confirmar dono no Chatwoot') erro(`${f}: o assistente de gestão só abre depois do "Confirmar dono no Chatwoot" e do "É mesmo o dono?" (A-01, DEC-119)`);
  }
  // Pacote 2 (DEC-120 e DEC-121, sql/053): o 25 e o 31 zeram a lista do contrato ao apagar; o 31 confere a resposta do
  // Asaas ao cancelar e ao trocar o valor (sem parar a rodada); o 30 só responde ao Asaas depois de gravar.
  {
    const num = (w.name.match(/^(\d\d) - /) || [])[1];
    const no = n => w.nodes.find(x => x.name === n) || {};
    if (['25', '31'].includes(num) && !/rx_cadastro_campos_contrato\(\)/.test(no('Limpar cadastro').parameters?.query || ''))
      erro(`${f}: o "Limpar cadastro" precisa zerar a lista do contrato (rx_cadastro_campos_contrato, DEC-121)`);
    if (num === '31') {
      if (!/asaas_cancelar_falta/.test(no('Marcar cancelado').parameters?.options?.queryReplacement || '')) erro(`${f}: o "Marcar cancelado" precisa gravar o asaas_cancelar_falta quando o Asaas não cancelou (F-02, DEC-120)`);
      if (no('Atualizar valor no Asaas').onError !== 'continueRegularOutput') erro(`${f}: o "Atualizar valor no Asaas" precisa de "continuar se falhar" (F-05, DEC-120)`);
      if (!((w.connections['Ler assinatura no Asaas'] || {}).main || []).flat().some(c => c && c.node === 'Pode atualizar?')) erro(`${f}: o valor só muda depois do "Ler assinatura no Asaas" e do "Pode atualizar?" (F-01, DEC-120)`);
    }
    if (num === '30' && no('Webhook (Asaas)').parameters?.responseMode !== 'responseNode') erro(`${f}: o "Webhook (Asaas)" só responde depois de gravar (responseNode, F-04, DEC-120)`);
  }
  // Chat do painel com a sessão de quem conversa (N-02, DEC-119): todo pedido do 13 ao 24 leva o cabeçalho x-rxsync-painel
  // e só manda o token quando não há sessão (pelo WhatsApp). Assim o 24 aplica o papel da pessoa (rx_painel_pode).
  if (/^13 - /.test(w.name)) {
    for (const n of w.nodes.filter(x => /httpRequest(Tool)?$/.test(x.type) && /\/webhook\/autoedicao$/.test(x.parameters?.url || ''))) {
      const cab = ((n.parameters.headerParameters || {}).parameters || []).map(h => h.name);
      if (!cab.includes('x-rxsync-painel')) erro(`${f}: o "${n.name}" chama o 24 sem o cabeçalho x-rxsync-painel (a sessão de quem conversa, DEC-119)`);
      if (n.name !== 'Executar no painel' && !/token: \$\('Achar cliente'\)\.first\(\)\.json\.sessao \? '' :/.test(n.parameters.jsonBody || '')) erro(`${f}: o "${n.name}" só pode mandar o token quando não há sessão (DEC-119)`);
    }
  }
  if (/^10 - /.test(w.name)) {
    const no = n => w.nodes.find(x => x.name === n) || {};
    const ligados = de => ((w.connections[de] || {}).main || []).flat().filter(Boolean).map(c => c.node);
    const envia = no('Enviar link de pagamento'), monta = no('Montar mensagem de pagamento'), le = no('Consultas para pagar');
    if (!envia.name || !monta.name || !le.name) erro(`${f}: faltam os nós do link de pagamento ("Consultas para pagar", "Montar mensagem de pagamento", "Enviar link de pagamento")`);
    else {
      const corpo = (envia.parameters?.bodyParameters?.parameters || []).find(p => p.name === 'content');
      if (!corpo || corpo.value !== '={{ $json.texto }}') erro(`${f}: o "Enviar link de pagamento" só pode mandar $json.texto (montado com o que veio do banco)`);
      const entram = Object.keys(w.connections).filter(de => ligados(de).includes('Enviar link de pagamento'));
      if (entram.join() !== 'Montar mensagem de pagamento') erro(`${f}: o "Enviar link de pagamento" só pode receber do "Montar mensagem de pagamento" (recebe de: ${entram.join(', ') || 'nenhum'})`);
      if (/Agente IA|\$fromAI/.test(monta.parameters?.jsCode || '')) erro(`${f}: o "Montar mensagem de pagamento" não pode usar nada do Agente IA (DEC-091)`);
      if (!/\brx_pagamento_a_enviar\(/.test(le.parameters?.query || '')) erro(`${f}: o "Consultas para pagar" precisa usar rx_pagamento_a_enviar (sql/037)`);
      // Desde a DEC-092: Consultas para pagar → "Tem cobrança do Asaas?" → (sim) 32 → Montar; (não) Montar.
      const se = (w.connections['Tem cobrança do Asaas?'] || {}).main || [];
      if (ligados('Consultas para pagar').join() !== 'Tem cobrança do Asaas?') erro(`${f}: o "Consultas para pagar" precisa ir só para o "Tem cobrança do Asaas?"`);
      if ((se[0] || []).map(c => c.node).join() !== 'Gerar cobranças no Asaas (32)' || (se[1] || []).map(c => c.node).join() !== 'Montar mensagem de pagamento') erro(`${f}: o "Tem cobrança do Asaas?" vai ao 32 (sim) e ao "Montar mensagem de pagamento" (não)`);
      if (ligados('Gerar cobranças no Asaas (32)').join() !== 'Montar mensagem de pagamento') erro(`${f}: o "Gerar cobranças no Asaas (32)" precisa ir para o "Montar mensagem de pagamento"`);
      const entramM = Object.keys(w.connections).filter(de => ligados(de).includes('Montar mensagem de pagamento')).sort().join();
      if (entramM !== 'Gerar cobranças no Asaas (32),Tem cobrança do Asaas?') erro(`${f}: o "Montar mensagem de pagamento" só recebe do "Tem cobrança do Asaas?" e do 32 (recebe de: ${entramM})`);
    }
  }
  // Importação da agenda (DEC-093): a consulta importada sem lembrete não recebe lembrete (11); a consulta do Reservio
  // não é criada quando já existe uma com o mesmo início e telefone (12, nos dois lugares do adaptador); o 24 só passa à
  // função as colunas da lista fechada (nunca a linha inteira que veio do aparelho).
  if (/^11 - /.test(w.name) && !/NOT a\.lembrete_desligado/.test(String(w.nodes.find(n => n.name === 'Consultas a lembrar')?.parameters?.query || '')))
    erro(`${f}: o "Consultas a lembrar" precisa deixar de fora a consulta com lembrete_desligado (importada sem lembrete, DEC-093)`);
  // #82 (DEC-140): o código compartilhado do 12 (o adaptador do Reservio) é igual nos quatro nós (DEC-173: mais a "Agenda
  // do Reservio", da assistente, e o "Levar ao Reservio", do 24), até a marca do fim.
  if (/^12 - /.test(w.name)) {
    const fim = '// ================= fim do código compartilhado';
    const parte = k => { const c = String(w.nodes.find(n => n.name === k)?.parameters?.jsCode || ''); const i = c.indexOf(fim); return i < 0 ? null : c.slice(0, i); };
    const NOS12 = ['Executar ação', 'Sincronizar', 'Agenda do Reservio', 'Levar ao Reservio'];
    const partes = NOS12.map(parte);
    if (partes.some(x => x === null)) erro(`${f}: falta a marca "${fim}" em ${NOS12.filter((k, i) => partes[i] === null).map(k => '"' + k + '"').join(', ')} (#82)`);
    else if (partes.some(x => x !== partes[0])) erro(`${f}: o código compartilhado (adaptador do Reservio) mudou num nó e não nos outros; copie a mudança para ${NOS12.map(k => '"' + k + '"').join(', ')} (#82)`);
  }
  if (/^12 - /.test(w.name)) for (const k of ['Executar ação', 'Sincronizar'])
    if (!/rx_tel_chave\(e\.telefone_paciente\) = rx_tel_chave\(d\.tel\)/.test(String(w.nodes.find(n => n.name === k)?.parameters?.jsCode || '')))
      erro(`${f}: o "${k}" precisa conferir se já existe consulta com o mesmo início e telefone antes de criar a do Reservio (DEC-093)`);
  if (/^24 - /.test(w.name)) {
    const m = String(w.nodes.find(n => n.name === 'Montar consulta agenda')?.parameters?.jsCode || '');
    const bloco = (m.match(/a === 'agenda_importar'\) \{([\s\S]*?)\} else if/) || [])[1] || '';
    // Link de pagamento pedido pela equipe (DEC-099): o texto e o link vêm só do banco (rx_pagamento_equipe, sql/044),
    // nunca da página; e a marcação só acontece depois do envio, com o aceite do Chatwoot.
    const envio = String(w.nodes.find(n => n.name === 'Montar envio (equipe)')?.parameters?.jsCode || '');
    if (!envio || /\$\('(Porteiro|Webhook|Achar pelo token|Montar consulta agenda)'\)|dados/.test(envio)) erro(`${f}: o "Montar envio (equipe)" só pode usar o que veio da rx_pagamento_equipe (DEC-099)`);
    if (String(w.nodes.find(n => n.name === 'Enviar link (equipe)')?.parameters?.bodyParameters?.parameters?.[0]?.value || '') !== '={{ $json.texto }}') erro(`${f}: o "Enviar link (equipe)" manda só o texto do "Montar envio (equipe)" (DEC-099)`);
    if (!/rx_pagamento_equipe_marcar/.test(String(w.nodes.find(n => n.name === 'Marcar link enviado (equipe)')?.parameters?.query || '')) || (w.connections['Enviar link (equipe)']?.main?.[0]?.[0]?.node) !== 'Marcar link enviado (equipe)') erro(`${f}: depois do "Enviar link (equipe)" vem o "Marcar link enviado (equipe)" com a rx_pagamento_equipe_marcar (DEC-099)`);
    if (!bloco) erro(`${f}: não achei a ação agenda_importar no "Montar consulta agenda"`);
    else if (/JSON\.stringify\(d\.linhas|\.\.\.l\b|Object\.assign/.test(bloco)) erro(`${f}: a agenda_importar só pode passar as colunas da lista fechada, nunca a linha inteira (DEC-093)`);
  }
  // Asaas DA CLÍNICA (DEC-092): só o 32 fala com ele, num nó só ("Falar com o Asaas"), com a lista FECHADA de endereços
  // do ajuste A do Jean (links de pagamento, leitura de cobrança, avisos e o nome da conta; nada que mova dinheiro). O 32
  // não guarda execuções (a chave passa pelos nós), não usa as credenciais do Asaas da RXSync e confere o token do aviso
  // logo depois do webhook. Nenhum outro workflow lê a chave nem as tabelas do Asaas da clínica.
  // #83: a FAQ nunca é lida inteira (filtrar pela clínica no SQL), e o 20 e o 30 não leem o cadastro inteiro.
  for (const n of w.nodes) {
    const sq = String(n.parameters?.query || '');
    if (/FROM\s+faq\s*(ORDER\s+BY|;|$)/i.test(sq)) erro(`${f}: o nó "${n.name}" lê a FAQ inteira; filtre pela clínica no SQL (#83)`);
    if (/^(20|30) - /.test(w.name) && /FROM\s+cadastro\s*(ORDER\s+BY|;|$)/i.test(sq)) erro(`${f}: o nó "${n.name}" lê o cadastro inteiro; filtre no SQL (#83)`);
  }
  // #84: o 13 e o 23 guardam o que já fizeram no banco (estado_workflows), não na memória do workflow.
  if (/^(13|23) - /.test(w.name) && w.nodes.some(n => /\$getWorkflowStaticData/.test(String(n.parameters?.jsCode || ''))))
    erro(`${f}: guarde o estado na tabela estado_workflows (sql/046, #84), não na memória do workflow`);
  // #84 e #225 (DEC-184): a falha vai à central de avisos pelo 02; quando a falha é do próprio 02, ela sai
  // por e-mail direto ("A falha não é do 02?" → "Avisar por e-mail (falha)").
  if (/^01 - /.test(w.name)) {
    if (w.connections['A falha não é do 02?']?.main?.[1]?.[0]?.node !== 'Avisar por e-mail (falha)') erro(`${f}: a falha do próprio 02 precisa sair por e-mail ("A falha não é do 02?" → "Avisar por e-mail (falha)")`);
  }
  // O 07 (a leitura do orquestrador, sql/194, DEC-353; o registro e o limite, sql/199, DEC-357): o MCP Server Trigger, as 8
  // ferramentas (cada uma chama o próprio 07 pelo gatilho "Ferramenta da leitura", com a ferramenta fixa e só o parâmetro
  // vindo da IA), o caminho do registro (o n8n grava pela credencial "Postgres RXSync", só rx_leitura_registrar e
  // rx_leitura_registrar_linhas) e UM nó que lê, pela credencial da leitura, a consulta escolhida na lista fixa do nó
  // "Escolher a leitura" (cada uma só "SELECT rx_leitura_...($1)"); a credencial da leitura e o MCP Server Trigger não
  // aparecem em outro workflow; o 07 não guarda execuções.
  {
    const ehSete = /^07 - /.test(w.name);
    const FERRAMENTAS = ['clinica', 'whatsapp', 'testes', 'falhas', 'leads', 'cadastros_parados', 'dicionario', 'consultar'];
    for (const n of w.nodes) {
      const leitura = Object.values(n.credentials || {}).some(c => c?.name === 'Postgres RXSync (leitura)');
      if (!ehSete && (leitura || /mcpTrigger$/.test(n.type))) erro(`${f}: o nó "${n.name}" usa a leitura do orquestrador (a credencial ou o MCP Server Trigger) fora do 07 (DEC-353)`);
      if (!ehSete) continue;
      if (!['@n8n/n8n-nodes-langchain.mcpTrigger', '@n8n/n8n-nodes-langchain.toolWorkflow', 'n8n-nodes-base.executeWorkflowTrigger', 'n8n-nodes-base.postgres', 'n8n-nodes-base.if', 'n8n-nodes-base.code', 'n8n-nodes-base.stickyNote'].includes(n.type)) erro(`${f}: o 07 só tem o MCP Server Trigger, as ferramentas, o registro, a leitura e a nota; "${n.name}" é ${n.type} (DEC-353, DEC-357)`);
      // DEC-556: o conector entra com o login do n8n, por quem pode rodar o 07, e a resposta não leva quem entrou.
      if (/mcpTrigger$/.test(n.type) && (n.parameters?.authentication !== 'n8nOAuth2' || !(Number(n.typeVersion) >= 2.1) || n.parameters.requireExecuteAccess !== true || n.parameters.includeUserInOutput !== false))
        erro(`${f}: o "${n.name}" usa o login do n8n (authentication n8nOAuth2, requireExecuteAccess true e includeUserInOutput false, DEC-556)`);
      if (n.type === '@n8n/n8n-nodes-langchain.toolWorkflow') {
        const v = n.parameters?.workflowInputs?.value || {};
        if (n.parameters?.workflowId?.value !== w.id || !FERRAMENTAS.includes(v.ferramenta) || Object.keys(v).some(k => !['ferramenta', 'parametro'].includes(k)) || (v.parametro !== undefined && !/^=\{\{ \$fromAI\('[a-z]+', '[^']*', 'string'\) \}\}$/.test(v.parametro)))
          erro(`${f}: a ferramenta "${n.name}" do 07 chama o próprio 07 com a ferramenta fixa (uma de ${FERRAMENTAS.join(', ')}) e só o parâmetro da IA (DEC-357)`);
      }
      if (n.type === 'n8n-nodes-base.postgres') {
        const q = String(n.parameters?.query || '').replace(/^(--[^\n]*\n)+/, '').trim();
        if (n.name === 'Ler pelo rx_leitura') {
          if (!leitura || q !== '={{ $json.consulta }}') erro(`${f}: o "Ler pelo rx_leitura" lê pela credencial "Postgres RXSync (leitura)" a consulta escolhida pelo "Escolher a leitura" (DEC-357)`);
        } else if (leitura || !/^SELECT rx_leitura_registrar(_linhas)?\(\$1(::bigint)?, \$2(::int)?\)( AS r)?;$/.test(q)) erro(`${f}: o nó "${n.name}" do 07 só grava o registro (rx_leitura_registrar e rx_leitura_registrar_linhas) pela credencial "Postgres RXSync"; a leitura é só o "Ler pelo rx_leitura" (DEC-357)`);
      }
      if (n.name === 'Escolher a leitura') {
        const lista = [...String(n.parameters?.jsCode || '').matchAll(/^  [a-z_]+: '([^']*)'/gm)].map(m => m[1]);
        if (lista.length !== FERRAMENTAS.length || lista.some(x => !/^SELECT rx_leitura_[a-z_]+\(\$1(::int)?\) AS [a-z_]+;$|^SELECT rx_leitura_[a-z_]+\(\) AS [a-z_]+;$/.test(x)))
          erro(`${f}: o "Escolher a leitura" tem de listar as ${FERRAMENTAS.length} leituras, cada uma só "SELECT rx_leitura_...($1)" (DEC-353, DEC-357)`);
      }
    }
    if (ehSete) {
      for (const [de, para] of [['Ferramenta da leitura', 'Registrar a consulta'], ['Registrar a consulta', 'Dentro do limite?'], ['Escolher a leitura', 'Ler pelo rx_leitura'], ['Ler pelo rx_leitura', 'Contar as linhas'], ['Contar as linhas', 'Registrar as linhas'], ['Registrar as linhas', 'Devolver o resultado']])
        if (w.connections[de]?.main?.[0]?.[0]?.node !== para) erro(`${f}: o 07 tem de ir de "${de}" a "${para}" (registro antes e depois da leitura, DEC-357)`);
      if (w.connections['Dentro do limite?']?.main?.[0]?.[0]?.node !== 'Escolher a leitura' || w.connections['Dentro do limite?']?.main?.[1]?.[0]?.node !== 'Limite da hora')
        erro(`${f}: no 07, "Dentro do limite?" leva a "Escolher a leitura" e, sem vaga, a "Limite da hora" (DEC-357)`);
      if (w.settings?.callerPolicy !== 'workflowsFromAList' || String(w.settings?.callerIds || '') !== w.id) erro(`${f}: só o próprio 07 chama a "Ferramenta da leitura" (callerPolicy workflowsFromAList e callerIds = ${w.id}, DEC-357)`);
    }
    if (ehSete && (w.settings?.saveDataSuccessExecution !== 'none' || w.settings?.saveDataErrorExecution !== 'none' || w.settings?.saveManualExecutions !== false))
      erro(`${f}: o 07 não pode guardar execuções (o resultado da leitura passa pelos nós; DEC-353)`);
  }
  // N-52 (DEC-148, sql/062): a IA nunca escolhe a clínica nem o código. Em nenhum workflow um $fromAI dá a clínica, o
  // código, o token ou a sessão; o 10, o 13 e o 26 não usam o token do painel (nem na linha inteira do cadastro, que vem
  // pela rx_cadastro_sem_token); o 10 → 13, as ferramentas do 13 → 24 e o 26 → 24 vão com um código de uso único pedido ao
  // banco a cada chamada; a entrada "ações" do 13 pela internet saiu, e só o próprio 13 chama a "Ferramenta do assistente".
  // A exceção é o 07 (a leitura do orquestrador, DEC-353): quem pergunta é o orquestrador, que lê qualquer clínica, só
  // pelo rx_leitura (sem escrita e sem as colunas secretas); o código da clínica que a IA preenche só escolhe o que ler.
  if (!/^07 - /.test(w.name)) for (const t of textos) {
    // DEC-321: na volta das ferramentas do 10 e do 13, o que a IA preenche chega em $json.entrada.
    const m = t.match(/(?:\$fromAI\(\s*['"]|\$json\.entrada \|\| \{\}\)\[")(cliente_id|cliente|clinica|codigo|token|chave_interna|sessao)['"]/);
    if (m) { erro(`${f}: a IA não pode preencher "${m[1]}" ($fromAI ou $json.entrada); a clínica e o código vêm fixos da entrada do workflow (DEC-148)`); break; }
  }
  if (textos.some(t => /webhook\/assistente-dono-acao/.test(t))) erro(`${f}: a entrada "ações" do 13 pela internet saiu (DEC-148); as ferramentas chamam a "Ferramenta do assistente"`);
  if (/^(10|13|26) - /.test(w.name)) {
    for (const n of w.nodes) {
      const t = JSON.stringify(n.parameters || {});
      if (/\bchave_interna\b/.test(t)) erro(`${f}: o nó "${n.name}" usa a chave interna da clínica (chave_interna); o 10, o 13 e o 26 usam o código de uso único (DEC-148)`);
      const q = String(n.parameters?.query || '');
      const al = (q.match(/\bFROM\s+cadastro(?:\s+(?!WHERE\b|ORDER\b|CROSS\b|JOIN\b|LIMIT\b)(\w+))?/i) || [])[1];
      if (/\bFROM\s+cadastro\b/i.test(q) && (/SELECT\s+\*/i.test(q) || (al && new RegExp(`\\b${al}\\.\\*`).test(q))) && !/rx_cadastro_sem_token\(/.test(q))
        erro(`${f}: o nó "${n.name}" lê a linha inteira do cadastro, com o token do painel; use a rx_cadastro_sem_token (DEC-148)`);
      if ((/agent$/i.test(n.type) || /^Montar (as instruções|o pedido à IA)/.test(n.name)) && /Pedir código|rx_painel_codigo|cliente_id/.test(t)) erro(`${f}: o prompt do "${n.name}" não pode levar a clínica nem o código (DEC-148)`);
    }
    if (/^13 - /.test(w.name) && /webhook\/autoedicao/.test(textos.join(' ')) && w.nodes.some(n => n.name !== 'Executar no painel' && /webhook\/autoedicao/.test(JSON.stringify(n.parameters || {}))))
      erro(`${f}: no 13, só o "Executar no painel" chama o 24 (com o código ou a sessão, DEC-148)`);
  }
  if (/^10 - /.test(w.name)) {
    const pc = w.nodes.find(n => n.name === 'Pedir código (assistente do dono)');
    const pg = w.nodes.find(n => n.name === 'Perguntar ao assistente do dono');
    if (!pc || !/rx_painel_codigo_criar\(\$1::text, 'dono', '13'\)/.test(pc.parameters?.query || '') || w.connections['Pedir código (assistente do dono)']?.main?.[0]?.[0]?.node !== 'Perguntar ao assistente do dono'
        || !/codigo: String\(\$json\.codigo/.test(pg?.parameters?.jsonBody || ''))
      erro(`${f}: o 10 chama o 13 com o código pedido no "Pedir código (assistente do dono)" (rx_painel_codigo_criar, dono, 13; DEC-148)`);
  }
  if (/^13 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.callerPolicy !== 'workflowsFromAList' || String(st.callerIds || '') !== w.id) erro(`${f}: só o próprio 13 pode chamar a "Ferramenta do assistente" (callerPolicy workflowsFromAList e callerIds = ${w.id}, DEC-148)`);
    if (w.nodes.some(n => n.name === 'Webhook (ações)')) erro(`${f}: a entrada "ações" pela internet saiu (DEC-148)`);
    // DEC-321: as ferramentas são as saídas do "Qual ferramenta a IA pediu? (dono)" (a volta que pede ao 08), menos a
    // última (a ferramenta desconhecida, que vai direto ao "Devolver o resultado à IA (dono)").
    const saidasQual = (w.connections['Qual ferramenta a IA pediu? (dono)']?.main || []);
    const ferr = saidasQual.slice(0, -1).flat().filter(Boolean).map(c => w.nodes.find(n => n.name === c.node)).filter(Boolean);
    for (const n of ferr) {
      const v = n.parameters?.workflowInputs?.value || {};
      const ok = /executeWorkflow$/.test(n.type) && n.parameters?.workflowId?.value === w.id
        && ['cliente_id', 'sessao', 'ip', 'nav'].every(k => v[k] === `={{ $('Achar cliente').first().json.${k} }}`)
        && /^[a-z_]+$/.test(String(v.acao || '')) && !/\$fromAI|\$json\.entrada/.test(['acao', 'cliente_id', 'sessao', 'ip', 'nav', 'rodada'].map(k => v[k]).join(' '))
        // DEC-209: a rodada da conversa (a confirmação dos ajustes) também vem do "Achar cliente", nunca da IA.
        && (v.rodada === undefined ? !/_ajuste$/.test(String(v.acao || '')) : v.rodada === "={{ $('Achar cliente').first().json.rodada }}");
      if (!ok) erro(`${f}: a ferramenta "${n.name}" chama a "Ferramenta do assistente" deste workflow, com a ação fixa e a clínica e a sessão do "Achar cliente" (nunca da IA, DEC-148)`);
    }
    if (ferr.length !== 17) erro(`${f}: o assistente do dono tem 17 ferramentas (achei ${ferr.length})`);
    // DEC-209 (sql/094): os ajustes do painel só mudam pela proposta confirmada. Não há ferramenta que grave um ajuste
    // direto; a proposta e a confirmação passam pelo banco, e a confirmação recusa na mesma rodada da proposta.
    {
      const q = n => String((w.nodes.find(x => x.name === n) || {}).parameters?.query || '');
      const prox = (n, i = 0) => ((w.connections[n]?.main || [])[i] || []).map(c => c.node).join();
      if (ferr.some(n => n.name === 'alterar_informacao') || /case 'informacao'/.test(String((w.nodes.find(x => x.name === 'Validar ação') || {}).parameters?.jsCode || '')))
        erro(`${f}: a ferramenta "alterar_informacao" saiu: os ajustes mudam por ver_ajuste, propor_ajuste e confirmar_ajuste (DEC-209)`);
      for (const n of ['ver_ajuste', 'propor_ajuste', 'confirmar_ajuste']) if (!ferr.some(x => x.name === n)) erro(`${f}: falta a ferramenta "${n}" (DEC-209)`);
      if (!/rx_assistente_ajuste_propor\(/.test(q('Guardar proposta')) || !/rx_assistente_ajuste_confirmar\(\$1::text, \$2::text, \$3::text\)/.test(q('Confirmar proposta')))
        erro(`${f}: a proposta e a confirmação dos ajustes passam pelo banco ("Guardar proposta" e "Confirmar proposta", sql/094, DEC-209)`);
      if (prox('Guardar proposta') !== 'Devolver proposta' || prox('Confirmar proposta') !== 'Proposta vale?' || prox('Proposta vale?', 0) !== 'Montar gravação' || prox('Proposta vale?', 1) !== 'Devolver proposta recusada' || prox('Montar gravação') !== 'Pedir código (painel)')
        erro(`${f}: o caminho dos ajustes é "Guardar proposta" → "Devolver proposta" (nada grava) e "Confirmar proposta" → "Proposta vale?" → "Montar gravação" → "Pedir código (painel)" (DEC-209)`);
      if (!/encode\(gen_random_bytes\(12\), 'hex'\) AS _rodada/.test(q('Ler cadastros'))) erro(`${f}: a rodada da conversa vem do banco, no "Ler cadastros" (DEC-209)`);
      // A resposta só sai depois do "Conferir caminhos da resposta" (DEC-207), e o aviso não leva nada da conversa.
      if (prox('Dizer o que mudou') !== 'Conferir caminhos da resposta' || !/\$\('Conferir caminhos da resposta'\)/.test(String((w.nodes.find(x => x.name === 'Responder assistente') || {}).parameters?.responseBody || '')) || /\$\('Dizer o que mudou'\)/.test(String((w.nodes.find(x => x.name === 'Responder assistente') || {}).parameters?.responseBody || '')))
        erro(`${f}: a resposta do assistente passa pelo "Conferir caminhos da resposta" antes do "Responder assistente" (DEC-207)`);
    }
    const pc = w.nodes.find(n => n.name === 'Pedir código (painel)');
    if (!pc || !/rx_painel_codigo_criar\(\$1::text, 'dono', '24'\)/.test(pc.parameters?.query || '') || w.connections['Pedir código (painel)']?.main?.[0]?.[0]?.node !== 'Executar no painel')
      erro(`${f}: o "Executar no painel" vem depois do "Pedir código (painel)" (rx_painel_codigo_criar, dono, 24; DEC-148)`);
    const lc = (w.nodes.find(n => n.name === 'Ler cadastros') || {}).parameters?.query || '';
    if (!/rx_painel_cliente\(/.test(lc)) erro(`${f}: o "Ler cadastros" acha a clínica pela rx_painel_cliente (sessão ou código do 10; DEC-148)`);
    // A resposta da ferramenta é o último nó que roda: nenhum nó da "Ferramenta do assistente" responde a webhook, e
    // nenhum nó dela tem duas saídas que rodam juntas.
    const daFerr = new Set(); const fila = ['Ferramenta do assistente'];
    while (fila.length) { const x = fila.shift(); if (daFerr.has(x)) continue; daFerr.add(x); for (const o of w.connections[x]?.main || []) for (const c of o || []) fila.push(c.node); }
    for (const x of daFerr) {
      const nn = w.nodes.find(n => n.name === x);
      if (/respondToWebhook$/.test(nn?.type || '')) erro(`${f}: o "${x}" responde a webhook, mas está na "Ferramenta do assistente" (a resposta é o último nó, DEC-148)`);
      if ((w.connections[x]?.main || []).some(o => (o || []).length > 1)) erro(`${f}: o "${x}" (da "Ferramenta do assistente") manda para dois nós ao mesmo tempo; o último nó que roda é a resposta (DEC-148)`);
    }
  }
  // Pente fino da camada 1 (B-02): o 24 recebe do 12 o que sai do último nó que roda no "Quando chamado (24 ou IA do 10)"
  // (a mesma regra da "Ferramenta do assistente" do 13, DEC-148; a função caminhoDeSubworkflow).
  // Pente fino da camada 4 (T-01): a assistente dos pacientes tem a barreira clínica no texto FIXO do prompt (Termos v8,
  // cláusula 6.3, (i); Política 4.3), e não só nas restrições do nicho (tabela de produção, fora do repositório) ou da
  // clínica (que ela pode desligar em "regras de linguagem").
  if (/^10 - /.test(w.name)) {
    // DEC-321: as instruções ficam no "Montar as instruções" (o campo sistema), que o 08 manda ao Claude ou à OpenAI.
    const sm = String((w.nodes.find(n => n.name === 'Montar as instruções')?.parameters?.assignments?.assignments || []).find(a => a.name === 'sistema')?.value || '');
    if (!/- Dar diagnóstico, prognóstico, prescrição, nome ou dose de remédio, orientação de tratamento ou aconselhamento clínico, ou interpretar sintomas, exames, receitas e laudos/.test(sm))
      erro(`${f}: as instruções do "Montar as instruções" perderam a proibição fixa de diagnóstico, prescrição e orientação clínica (Termos, cláusula 6.3; pente fino da camada 4, T-01)`);
    // A mesma linha deixa repassar o que a clínica cadastrou (preparo, jejum, suspender remédio antes de procedimento,
    // cuidados depois), sem acrescentar: sem isso, a barreira faria a assistente recusar a FAQ da própria clínica.
    if (!/Repassar as orientações que a própria clínica cadastrou[^\n]*continua permitido: com as palavras da clínica, sem acrescentar nada/.test(sm))
      erro(`${f}: as instruções do "Montar as instruções" perderam a exceção das orientações cadastradas pela clínica (repassar sem acrescentar; pente fino da camada 4, T-01)`);
  }
  // Desde a DEC-296, o mesmo gatilho recebe as ferramentas da IA do 10 (origem ia_atendimento, sem webhook), e esse caminho
  // termina no "Responder assistente"; o 12 só pode ser chamado pelo 10 e pelo 24.
  if (/^12 - /.test(w.name)) caminhoDeSubworkflow(w, f, 'Quando chamado (24 ou IA do 10)', ['Resposta ao 24', 'Responder assistente'], ['E8eqfRbvvWH5c4Cb', 'StNMIaFCMLq9KHJM']);
  // DEC-296: as ferramentas acionar_equipe e registrar_avaliacao chamam a "Ferramenta da IA" do próprio 10 (sem webhook e
  // sem senha), e as *_reservio chamam o 12; a clínica, a conversa e o telefone vêm do 10, nunca da IA.
  if (/^10 - /.test(w.name)) {
    // O detalhe novo juntado ao pedido aberto (DEC-307) responde à IA pelo "Responder à IA (detalhe juntado)".
    caminhoDeSubworkflow(w, f, 'Ferramenta da IA', ['Responder à IA', 'Responder à IA (detalhe juntado)', 'Responder avaliação'], [w.id]);
    // O "Qual ferramenta?" é um caminho fechado (DEC-296): o acionar_equipe e o registrar_avaliacao pelo nome, e o resto
    // para com erro, sem avisar a equipe nem gravar nota.
    const qf = w.nodes.find(n => n.name === 'Qual ferramenta?');
    const regras = (qf?.parameters?.rules?.values || []).map(r => (r.conditions?.conditions || []).map(c => `${c.operator?.operation}:${c.rightValue}`).join('&'));
    const saidas = (w.connections['Qual ferramenta?']?.main || []).map(o => (o || []).map(c => c.node).join('|'));
    const parar = w.nodes.find(n => n.name === saidas[2]);
    if (!/\.switch$/.test(qf?.type || '') || regras.join() !== 'equals:acionar_equipe,equals:registrar_avaliacao' || qf.parameters.options?.fallbackOutput !== 'extra'
        || saidas[0] !== 'Montar aviso da equipe' || saidas[1] !== 'Montar avaliação' || !/stopAndError$/.test(parar?.type || '') || saidas.length !== 3)
      erro(`${f}: o "Qual ferramenta?" manda o acionar_equipe ao "Montar aviso da equipe", o registrar_avaliacao ao "Montar avaliação" e o resto a um "Parar com erro" (DEC-296)`);
    const ALVO = { acionar_equipe: w.id, registrar_avaliacao: w.id, horarios_reservio: 'Em0HKmFVrJyvogPZ', marcar_reservio: 'Em0HKmFVrJyvogPZ', remarcar_reservio: 'Em0HKmFVrJyvogPZ' };
    for (const [nome, alvo] of Object.entries(ALVO)) {
      const n = w.nodes.find(x => x.name === nome), v = n?.parameters?.workflowInputs?.value || {};
      const fixo = alvo === w.id ? v.ferramenta === nome : v.origem === 'ia_atendimento';
      // Desde a DEC-321, a ferramenta é um "Executar workflow" comum na volta do 08 (scripts/ia_agente_claude.mjs): sai do
      // "Qual ferramenta a IA pediu?", e o que a IA pediu chega em $json.entrada, nunca nos campos da clínica e da conversa.
      const daVolta = Object.values(w.connections['Qual ferramenta a IA pediu?']?.main || []).flat().filter(Boolean).some(c => c.node === nome);
      if (!n || !/\.executeWorkflow$/.test(n.type) || n.parameters?.workflowId?.value !== alvo || !fixo || !daVolta
          || ['cliente_id', 'conversa_id', 'conta_id', 'telefone', 'telefone_paciente', 'whatsapp_alerta', 'instancia', 'teste'].some(k => /\$fromAI|\.entrada\b/.test(String(v[k] ?? ''))))
        erro(`${f}: a ferramenta "${nome}" é um "Executar workflow" da volta do 08 ("Qual ferramenta a IA pediu?") para ${alvo === w.id ? 'a "Ferramenta da IA" deste workflow' : 'o 12'}, com a clínica e a conversa do 10, nunca da IA (DEC-296, DEC-321)`);
    }
  }
  if (/^26 - /.test(w.name)) {
    const pc = w.nodes.find(n => n.name === 'Pedir código do painel');
    const ch = w.nodes.find(n => n.name === 'Chamar o painel');
    if (!pc || !/rx_painel_codigo_criar\(\$1::text, 'api', '24'\)/.test(pc.parameters?.query || '') || !/codigo: String\(\$json\.codigo/.test(ch?.parameters?.jsonBody || '') || !/cliente_id: String\(\$\('Conferir chave'\)/.test(ch?.parameters?.jsonBody || ''))
      erro(`${f}: o 26 chama o 24 com o código do "Pedir código do painel" (rx_painel_codigo_criar, api, 24) e a clínica da chave (DEC-148)`);
  }
  if (/^24 - /.test(w.name)) {
    const lc = (w.nodes.find(n => n.name === 'Ler cadastros') || {}).parameters?.query || '';
    if (!/rx_painel_codigo_usar\(\$4::text, '24', \$5::text, \$6::text\)/.test(lc)) erro(`${f}: o "Ler cadastros" aceita o código de uso único do 13 e do 26 (rx_painel_codigo_usar, DEC-148)`);
  }
  // N-33 (DEC-149, revisão de 24/10/2026): antes de apagar contatos do Chatwoot, confere que o token é de um administrador
  // (/api/v1/profile); sem isso, nada é apagado.
  if (/^(25|31) - /.test(w.name)) {
    const nome = 'Achar contatos da clínica';
    const cod = String((w.nodes.find(n => n.name === nome) || {}).parameters?.jsCode || '');
    if (!/\/api\/v1\/profile/.test(cod) || !/'administrator'/.test(cod) || !/if \(!adm\)/.test(cod))
      erro(`${f}: o "${nome}" confere no Chatwoot (/api/v1/profile) que o token é de um administrador antes de apagar contatos (DEC-149)`);
  }
  // DEC-150 (sql/063): quais versões dos Termos valem é o banco que diz (rx_termos_vigente). Nenhum workflow tem lista de
  // versões escrita no código; o 20 segue a regra do contrato novo (aceitas_contrato, com a v6 recusada depois da troca) e o
  // 32 a de quem já é cliente (aceitas).
  for (const n of w.nodes) if (/\[\s*['"]\d{4}-\d{2}-v\d+['"]/.test(String(n.parameters?.jsCode || ''))) erro(`${f}: o nó "${n.name}" tem uma lista de versões dos Termos escrita no código; use a rx_termos_vigente (DEC-150)`);
  // O "Montar linha" do 20 saiu com o caminho antigo do contratar (DEC-301): a conta nova grava a versão pela
  // rx_conta_pedir (sql/138 e sql/139), no banco. A regra vale enquanto o nó existir.
  if (/^20 - /.test(w.name) && w.nodes.some(n => n.name === 'Montar linha') && !/aceitas_contrato/.test(String((w.nodes.find(n => n.name === 'Montar linha') || {}).parameters?.jsCode || '')))
    erro(`${f}: o "Montar linha" grava a versão dos Termos pela regra do contrato novo (aceitas_contrato, DEC-150)`);
  if (/^32 - /.test(w.name) && !/termos\.aceitas/.test(String((w.nodes.find(n => n.name === 'Montar pedido ao Asaas (painel)') || {}).parameters?.jsCode || '')))
    erro(`${f}: o "Montar pedido ao Asaas (painel)" confere a versão dos Termos pela regra de quem já é cliente (aceitas, DEC-150)`);
  if (/^32 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none' || st.saveManualExecutions !== false) erro(`${f}: o 32 não pode guardar execuções (a chave da clínica passa pelos nós)`);
    // Quem chama o 32: o 10 (link da IA) e, desde a DEC-099, o 24 (link pedido pela equipe). Ninguém mais.
    if (st.callerPolicy !== 'workflowsFromAList' || String(st.callerIds || '') !== 'E8eqfRbvvWH5c4Cb,StNMIaFCMLq9KHJM') erro(`${f}: o 32 só pode ser chamado pelos workflows 10 e 24 (callerPolicy workflowsFromAList e callerIds = ids do 10 e do 24)`);
    for (const n of w.nodes) {
      // O 32 não usa nó HTTP. O aviso interno de pagamento em dobro (sql/053, F-07) vai ao 02 por dentro do n8n (DEC-296),
      // sem a chave nem dado do paciente.
      if (/httpRequest/i.test(n.type)) erro(`${f}: o 32 não usa nó HTTP; só o "Falar com o Asaas" fala com o Asaas`);
      if (n.name === 'Notificar (pago em dobro)' && /chave/.test(JSON.stringify(n.parameters))) erro(`${f}: o "${n.name}" não leva a chave da clínica`);
      if (Object.values(n.credentials || {}).some(c => /asaas/i.test(String(c.name || '')))) erro(`${f}: o nó "${n.name}" usa uma credencial do Asaas da RXSync; o 32 usa só a chave da clínica`);
      const cod = String(n.parameters?.jsCode || '');
      if (n.name !== 'Falar com o Asaas' && /helpers\.httpRequest|fetch\(|asaas\.com/.test(cod)) erro(`${f}: só o "Falar com o Asaas" pode chamar o Asaas (achei no "${n.name}")`);
    }
    const falar = w.nodes.find(n => n.name === 'Falar com o Asaas');
    const cod = String(falar?.parameters?.jsCode || '');
    const lista = (cod.match(/const PERMITIDOS = \[([\s\S]*?)\n\];/) || [])[1] || '';
    const ESPERADO = ["['GET', /^\\/myAccount\\/commercialInfo\\/?$/]", "['POST', /^\\/paymentLinks$/]", "['DELETE', /^\\/paymentLinks\\/[A-Za-z0-9_-]{1,64}$/]",
      "['GET', /^\\/payments\\/pay_[A-Za-z0-9]{1,64}$/]", "['POST', /^\\/webhooks$/]", "['DELETE', /^\\/webhooks\\/[A-Za-z0-9_-]{1,64}$/]"];
    if (!falar) erro(`${f}: falta o nó "Falar com o Asaas"`);
    else if (lista.split('\n').map(l => l.trim().replace(/,$/, '')).filter(Boolean).join('|') !== ESPERADO.join('|')) erro(`${f}: a lista PERMITIDOS do "Falar com o Asaas" mudou; ela é fechada (ajuste A, DEC-092)`);
    if (/transfers|\/pix|withdraw|anticipation|bankAccount|subaccount|wallet/i.test(cod)) erro(`${f}: o "Falar com o Asaas" cita um endereço que move dinheiro`);
    if (!/PERMITIDOS\.some\(/.test(cod)) erro(`${f}: o "Falar com o Asaas" precisa conferir cada pedido na lista PERMITIDOS`);
    const ligados32 = de => ((w.connections[de] || {}).main || []).flat().filter(Boolean).map(c => c.node);
    if (ligados32('Webhook (Asaas da clínica)').join() !== 'Conferir token') erro(`${f}: o "Webhook (Asaas da clínica)" precisa ir direto para o "Conferir token"`);
    if (!/rx_pagamento_asaas_aviso\(/.test(String(w.nodes.find(n => n.name === 'Conferir token')?.parameters?.query || ''))) erro(`${f}: o "Conferir token" precisa usar rx_pagamento_asaas_aviso (sql/038)`);
  } else {
    for (const t of textos) if (/integracoes_pagamento|chave_cripto|rx_pagamento_asaas_/.test(t)) { erro(`${f}: só o workflow 32 lê o Asaas da clínica (integracoes_pagamento e rx_pagamento_asaas_*)`); break; }
    if (/^3[01] - /.test(w.name)) for (const t of textos) if (/pagamentos_consulta|pagamento_valor_padrao/.test(t)) { erro(`${f}: o 30 e o 31 são o Asaas da RXSync; não misturam com o Asaas da clínica (DEC-092)`); break; }
  }
  // Sem webhook com a chave geral da Evolution (DEC-296, #94): a credencial "Evolution API" só em nó HTTP que chama a Evolution.
  for (const n of w.nodes) if (Object.values(n.credentials || {}).some(c => c.id === ID_EVOLUTION || /^Evolution API$/.test(String(c.name || '')))
      && (!/\.httpRequest$/.test(n.type) || !/^=?https:\/\/rxsync-evolution-[a-z0-9-]+\.sslip\.io\//.test(String(n.parameters?.url || ''))))
    erro(`${f}: o nó "${n.name}" usa a credencial "Evolution API" sem chamar a Evolution (webhook ou chamada interna com a chave geral como senha; DEC-296)`);
  // Avisos internos sem senha (DEC-296, #94): todo "Notificar (assunto)" de aviso interno chama o 02 por dentro do n8n (nó "Executar
  // workflow", pelo id do 02, um aviso por item, sem esperar e com "continuar se falhar"), nunca pelo /webhook/notificar;
  // só eles chamam o 02. A credencial "Evolution API" (a chave geral da Evolution) fica só em quem chama a Evolution.
  for (const n of w.nodes) {
    const ehChamada02 = /\.executeWorkflow$/.test(n.type) && n.parameters?.workflowId?.value === ID_02;
    // Os "Notificar (e-mail ...)" que mandam e-mail pelo Resend (20, 40, 41, 45) não são aviso interno.
    if (/^Notificar \(/.test(n.name) && !n.disabled && n.parameters?.url !== 'https://api.resend.com/emails') {
      const p = n.parameters || {};
      if (!ehChamada02 || p.workflowId?.cachedResultName !== '02 - Sistema - Avisos' || p.mode !== 'each' || p.options?.waitForSubWorkflow !== false
          || n.onError !== 'continueRegularOutput' || p.workflowInputs?.mappingMode !== 'defineBelow' || !Object.keys(p.workflowInputs?.value || {}).every(k => ['categoria', 'texto', 'cliente_id'].includes(k)))
        erro(`${f}: o "${n.name}" chama o 02 pelo "Executar workflow" (id ${ID_02}, um por item, sem esperar, continuar se falhar, só categoria, texto e cliente_id; DEC-296)`);
    } else if (ehChamada02) erro(`${f}: o nó "${n.name}" chama o 02; só os nós "Notificar (assunto)" chamam o 02 (DEC-296)`);
    if (/\/webhook\/notificar(?!-)/.test(JSON.stringify(n.parameters || {})) && n.type !== 'n8n-nodes-base.stickyNote') erro(`${f}: o nó "${n.name}" chama o /webhook/notificar; o aviso vai ao 02 por dentro do n8n (DEC-296)`);
    if (Object.values(n.credentials || {}).some(c => c.id === ID_EVOLUTION || /^Evolution API$/.test(String(c.name || '')))
        && !WF_EVOLUTION.has(w.name.slice(0, 2)))
      erro(`${f}: o nó "${n.name}" usa a credencial "Evolution API" (a chave geral da Evolution); ela fica só nos que chamam a Evolution (${[...WF_EVOLUTION].join(', ')}; DEC-296)`);
  }
  // Central RXSync (DEC-056, DEC-179): o nó que grava na Central ("Gravar ... (central)" ou "Resumir ... (central)")
  // precisa "continuar se falhar": gravar no banco nunca pode parar o resto do aviso (o e-mail dos urgentes, a falha).
  const centrais = w.nodes.filter(n => /^(Gravar|Resumir) .*\(central\)$/.test(n.name));
  if (centrais.length) {
    for (const n of centrais) {
      if (n.onError !== 'continueRegularOutput') erro(`${f}: o nó "${n.name}" precisa de "continuar se falhar" (onError continueRegularOutput)`);
    }
  }
  // Workflow 06 (IA da Central, sql/061, DEC-145): não guarda execuções (passam dados de clientes); só fala com o 08 (a IA) e
  // com as funções rx_central_ia_*; o banco monta cada pedido e roda as ferramentas (a sessão nunca passa pela IA); o
  // aviso de falha (pelo 01) leva só o tipo do erro, nunca a pergunta.
  if (/^06 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none' || st.saveManualExecutions !== false)
      erro(`${f}: o 06 não pode guardar execuções (saveDataSuccessExecution e saveDataErrorExecution "none", saveManualExecutions false)`);
    for (const n of w.nodes) {
      const t = n.type.split('.').pop();
      if (['stickyNote', 'executeWorkflowTrigger', 'if', 'code'].includes(t)) continue;
      if (t === 'postgres') {
        const q = String(n.parameters?.query || '').replace(/--.*$/gm, '');
        const fns = [...q.matchAll(/\b([a-z_]+)\s*\(/g)].map(m => m[1]);
        // DEC-207 (sql/094): o "Marcar aviso do dia" só manda a origem e o número de trocas (rx_central_ia_caminho_aviso).
        const aviso = n.name === 'Marcar aviso do dia' && fns.join() === 'rx_central_ia_caminho_aviso' && n.parameters?.options?.queryReplacement === '={{ [ Number($json.caminhos_trocados) || 0 ] }}';
        if (!aviso && (!fns.length || fns.some(x => !['rx_central_ia_pegar', 'rx_central_ia_passo'].includes(x)))) erro(`${f}: o nó "${n.name}" só pode chamar rx_central_ia_pegar ou rx_central_ia_passo`);
      } else if (t === 'executeWorkflow' && n.name === 'Notificar (caminho inventado)') {
        // DEC-207: o aviso de caminho trocado vai ao 02 (DEC-296) só com o número de trocas; nunca a pergunta nem a resposta.
        const corpo = JSON.stringify(n.parameters?.workflowInputs?.value || {});
        if (n.parameters?.workflowId?.value !== ID_02 || /\.r\b|texto\b(?!")|pergunta\s*\}|mensagens|pedido|\$json/.test(corpo.replace(/^\{"categoria":"alertas","texto":/, '{')) || !/caminhos_trocados/.test(corpo))
          erro(`${f}: o "${n.name}" só pode levar o número de trocas, nunca a pergunta nem a resposta (DEC-207)`);
      } else if (t === 'executeWorkflow' && /^Perguntar à IA \(\d\)$/.test(n.name)) {
        // DEC-321: a IA (o Claude) só pelo 08, com o pedido que o banco montou, a origem 06 e
        // nenhuma clínica.
        const v = n.parameters?.workflowInputs?.value || {};
        if (n.parameters?.workflowId?.value !== 'nome:08 - Sistema - Perguntar à IA' || !['={{ $json.pedido }}', '={{ $json.r.pedido }}'].includes(v.pedido)
            || v.origem !== "={{ '06' }}" || v.cliente_id !== "={{ '' }}" || Object.keys(v).sort().join() !== 'cliente_id,origem,pedido')
          erro(`${f}: o nó "${n.name}" só pode mandar ao 08 o pedido que o banco montou, com a origem 06 (DEC-321)`);
      } else if (t === 'stopAndError') {
        const m = String(n.parameters?.errorMessage || '');
        if (!/erro_tipo/.test(m) || !/replace\(\/\[\^a-z0-9 \]\/gi, ''\)/.test(m) || /texto|mensagens|pedido|\$\('/.test(m.replace(/sem fim depois de 4 rodadas|banco sem resposta/g, '')))
          erro(`${f}: o nó "${n.name}" só pode levar o tipo do erro (erro_tipo, só letras e números), nunca a pergunta`);
      } else erro(`${f}: nó inesperado no 06 ("${n.name}", ${t})`);
    }
    for (const n of w.nodes.filter(n => n.type.endsWith('.code'))) if (/\$\('Pegar pedido'\)|messages|mensagens/.test(n.parameters?.jsCode || '') && /Montar resposta/.test(n.name))
      erro(`${f}: o nó "${n.name}" não pode reenviar a conversa ao banco (só a mensagem nova e o consumo)`);
    if (w.nodes.some(n => n.type.endsWith('.webhook'))) erro(`${f}: o 06 não tem webhook próprio (só o 04 o chama)`);
    // DEC-207: tudo o que volta à Central passa pelo "Conferir caminhos da resposta".
    const chegam = Object.keys(w.connections).filter(de => (w.connections[de].main || []).flat().filter(Boolean).some(c => c.node === 'Devolver à Central')).sort().join();
    if (chegam !== 'Avisar hoje?,Notificar (caminho inventado),Trocou caminho?' || !/\$\('Conferir caminhos da resposta'\)\.first\(\)\.json\.r/.test(String((w.nodes.find(n => n.name === 'Devolver à Central') || {}).parameters?.jsCode || '')))
      erro(`${f}: a resposta à Central passa pelo "Conferir caminhos da resposta" antes do "Devolver à Central" (DEC-207)`);
  }
  // Workflow 04 (Central): não guarda execuções e o Porteiro só aceita ações que o banco trata (sql/027 ou SQL mais novo).
  // Entrada (DEC-062, DEC-186): sem nó TOTP; o código vai só pelo nó "Mandar código por e-mail", para o e-mail que o banco
  // devolve, e nunca volta para a página.
  if (/^04 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none' || st.saveManualExecutions !== false)
      erro(`${f}: o 04 não pode guardar execuções (saveDataSuccessExecution e saveDataErrorExecution "none", saveManualExecutions false)`);
    const no = nome => w.nodes.find(n => n.name === nome) || {};
    const cod = no('Porteiro').parameters?.jsCode || '';
    const lista = nome => new Set([...((cod.match(new RegExp('const ' + nome + ' = \\[([^\\]]*)\\]')) || [])[1] || '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]));
    const mandaCodigo = lista('MANDA_CODIGO'), diretas = lista('DIRETAS');
    if (!mandaCodigo.size || !diretas.size) erro(`${f}: não achei as listas MANDA_CODIGO e DIRETAS no nó "Porteiro"`);
    const sqls = fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort().map(x => fs.readFileSync(path.join('sql', x), 'utf8'));
    const corpo = nome => { let ultimo = ''; for (const t of sqls) { const i = t.lastIndexOf(`REPLACE FUNCTION ${nome}(`); if (i >= 0) ultimo = t.slice(i, t.indexOf('$$;', t.indexOf('$$', i) + 2)); } return ultimo; };
    const disp = corpo('rx_central'), prep = corpo('rx_central_preparar');
    const tratadas = new Set([...disp.matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...disp.matchAll(/WHEN '([a-z_]+)' THEN (?:'tela_|rx_central_tela_)/g)].map(m => m[1]));
    for (const m of disp.matchAll(/p_acao IN \(([^)]*)\)/g)) for (const a of m[1].matchAll(/'([a-z_]+)'/g)) tratadas.add(a[1]);
    const preparadas = new Set([...prep.matchAll(/p_acao\s*=\s*'([a-z_]+)'/g)].map(m => m[1]));
    // IA da Central e Métricas (sql/061, DEC-145 e DEC-146): o "Executar ação" manda estas à rx_central_ia. Ela as trata;
    // o proposta_confirmar roda a ação proposta pela rx_central, com o nível dela (por isso ficam sem nível aqui).
    const viaIa = new Set([...((no('Executar ação').parameters?.query || '').match(/WHEN \$1::text IN \(([^)]*)\)/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []].map(m => m[1]));
    const tratadasIa = new Set([...corpo('rx_central_ia').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g)].map(m => m[1]));
    for (const a of viaIa) if (!tratadasIa.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_ia, mas ela não a trata`);
    // sql/082 (DEC-179 a DEC-181): avisos com texto, app autenticador e notificações vão à rx_central_extra (ela confere a
    // sessão e o nível das que mudam algo).
    const viaExtra = new Set([...((no('Executar ação').parameters?.query || '').match(/IN \(([^)]*)\)\s*THEN rx_central_extra\(/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []].map(m => m[1]));
    const tratadasExtra = new Set([...corpo('rx_central_extra').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...[...corpo('rx_central_extra').matchAll(/p_acao IN \(([^)]*)\)/g)].flatMap(m => [...m[1].matchAll(/'([a-z_]+)'/g)])].map(m => m[1]));
    for (const a of viaExtra) if (!tratadasExtra.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_extra, mas ela não a trata`);
    // sql/086 (DEC-190): excluir, marcar como teste, o e-mail do dono e a modalidade vão à rx_central_clinicas (que confere a sessão).
    const viaClinicas = new Set([...((no('Executar ação').parameters?.query || '').match(/IN \(([^)]*)\)\s*THEN rx_central_clinicas\(/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []].map(m => m[1]));
    const tratadasClinicas = new Set([...corpo('rx_central_clinicas').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...[...corpo('rx_central_clinicas').matchAll(/p_acao (?:NOT )?IN \(([^)]*)\)/g)].flatMap(m => [...m[1].matchAll(/'([a-z_]+)'/g)])].map(m => m[1]));
    for (const a of viaClinicas) if (!tratadasClinicas.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_clinicas, mas ela não a trata`);
    // sql/124 (DEC-264): os leads vão à rx_central_leads (que confere a sessão e a chave tela_leads). "Já respondi" é nível 0
    // (com Desfazer) e "Encerrar o lead", nível 1 (o Salvar da folha com o motivo): por isso ficam sem nível na rx_central_niveis.
    const qExec = no('Executar ação').parameters?.query || '';
    const antesLeads = qExec.slice(0, Math.max(0, qExec.indexOf('THEN rx_central_leads(')));
    const viaLeads = new Set(qExec.includes('THEN rx_central_leads(') ? [...(([...antesLeads.matchAll(/WHEN \$1::text IN \(([^)]*)\)/g)].pop() || [])[1] || '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]) : []);
    const tratadasLeads = new Set([...corpo('rx_central_leads').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...[...corpo('rx_central_leads').matchAll(/p_acao IN \(([^)]*)\)/g)].flatMap(m => [...m[1].matchAll(/'([a-z_]+)'/g)])].map(m => m[1]));
    for (const a of viaLeads) if (!tratadasLeads.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_leads, mas ela não a trata`);
    if (/^04 - /.test(w.name) && viaLeads.size && !/rg\.evento IN \('lead_marcado', 'lead_encerrado'\)\)\)\s*THEN rx_central_leads\(/.test(no('Executar ação').parameters?.query || ''))
      erro(`${f}: o desfazer de uma marca de lead precisa ir à rx_central_leads (sql/124)`);
    // sql/147 (DEC-297): as indicações vão à rx_central_indicacoes (que confere a sessão e a tela_dinheiro). "Vale" e "Não
    // vale" são nível 1 (o motivo na folha, com Desfazer): por isso ficam sem nível na rx_central_niveis, como os leads.
    const antesInd = qExec.slice(0, Math.max(0, qExec.indexOf('THEN rx_central_indicacoes(')));
    const viaInd = new Set(qExec.includes('THEN rx_central_indicacoes(') ? [...(([...antesInd.matchAll(/WHEN \$1::text IN \(([^)]*)\)/g)].pop() || [])[1] || '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]) : []);
    const tratadasInd = new Set([...corpo('rx_central_indicacoes').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g)].map(m => m[1]));
    for (const a of viaInd) if (!tratadasInd.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_indicacoes, mas ela não a trata`);
    if (viaInd.size && !/rg\.evento = 'indicacao_marcada'\)\)\s*THEN rx_central_indicacoes\(/.test(qExec))
      erro(`${f}: o desfazer do "Vale" ou do "Não vale" precisa ir à rx_central_indicacoes (sql/147)`);
    // sql/217 (DEC-401): o "Já troquei no Asaas" vai à rx_central_falhas (que confere a sessão e o nível 2 sozinha, como a rx_central_extra).
    const viaFalhas = new Set([...qExec.matchAll(/WHEN \$1::text = '([a-z_]+)'[^\n]*\n\s*THEN rx_central_falhas\(/g)].map(m => m[1]));
    const tratadasFalhas = new Set([...corpo('rx_central_falhas').matchAll(/'([a-z_]+)' THEN|DISTINCT FROM '([a-z_]+)'/g)].map(m => m[1] || m[2]));
    for (const a of viaFalhas) if (!tratadasFalhas.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_falhas, mas ela não a trata`);
    // sql/333 (DEC-570): bloquear e liberar a entrada da clínica vão à rx_central_entrada (que confere a sessão e o nível 2).
    const viaEntrada = new Set(qExec.includes('THEN rx_central_entrada(') ? [...(([...qExec.slice(0, qExec.indexOf('THEN rx_central_entrada(')).matchAll(/WHEN \$1::text IN \(([^)]*)\)/g)].pop() || [])[1] || '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]) : []);
    const tratadasEntrada = new Set([...corpo('rx_central_entrada').matchAll(/NOT IN \(([^)]*)\)/g)].flatMap(m => [...m[1].matchAll(/'([a-z_]+)'/g)]).map(m => m[1]));
    for (const a of viaEntrada) if (!tratadasEntrada.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_entrada, mas ela não a trata`);
    if (viaEntrada.size && !/rx_central_conferir_nivel\(p_acao, d, 2\)/.test(corpo('rx_central_entrada'))) erro('rx_central_entrada: bloquear e liberar a entrada precisam do nível 2 (sql/333)');
    // sql/235 (DEC-426): o "Lido" de um aviso vai à rx_central_aviso_lido (que confere a sessão; nível 1, com Desfazer, sem janela).
    const viaLido = new Set([...qExec.matchAll(/WHEN \$1::text = '([a-z_]+)'[^\n]*\n\s*THEN rx_central_aviso_lido\(/g)].map(m => m[1]));
    for (const a of viaLido) if (a !== 'aviso_lido') erro(`${f}: o "Executar ação" manda "${a}" à rx_central_aviso_lido, mas ela só trata o aviso_lido`);
    // sql/275 (DEC-485): o CRM dos leads e a previsão vão à rx_central_crm (que confere a sessão, a chave tela_leads_crm e a versão; nível 1
    // com Desfazer, e o "Pediu para não chamar", que apaga, nível 2 conferido por ela).
    const antesCrm = qExec.slice(0, Math.max(0, qExec.indexOf('THEN rx_central_crm(')));
    const viaCrm = new Set(qExec.includes('THEN rx_central_crm(') ? [...(([...antesCrm.matchAll(/WHEN \$1::text IN \(([^)]*)\)/g)].pop() || [])[1] || '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]) : []);
    const tratadasCrm = new Set([...corpo('rx_central_crm').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...[...corpo('rx_central_crm').matchAll(/p_acao NOT IN \(([^)]*)\)/g)].flatMap(m => [...m[1].matchAll(/'([a-z_]+)'/g)])].map(m => m[1]));
    for (const a of viaCrm) if (!tratadasCrm.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_crm, mas ela não a trata`);
    if (viaCrm.size && !/rg\.evento = 'crm_mudou'\)\)\s*THEN rx_central_crm\(/.test(qExec)) erro(`${f}: o desfazer do CRM dos leads precisa ir à rx_central_crm (sql/275)`);
    if (viaCrm.size && !/rx_central_conferir_nivel\('crm_perdido', d, 2\)/.test(corpo('rx_central_crm'))) erro('rx_central_crm: "Pediu para não chamar" apaga: precisa do nível 2 (sql/275)');
    for (const a of diretas) if (!tratadas.has(a) && !(viaIa.has(a) && tratadasIa.has(a)) && !viaExtra.has(a) && !viaClinicas.has(a) && !viaLeads.has(a) && !viaInd.has(a) && !viaFalhas.has(a) && !viaLido.has(a) && !viaCrm.has(a) && !viaEntrada.has(a)) erro(`${f}: a ação "${a}" está no Porteiro, mas a função rx_central não a trata`);
    for (const a of mandaCodigo) if (!preparadas.has(a)) erro(`${f}: a ação "${a}" manda código, mas rx_central_preparar não a trata`);
    // Níveis de confirmação (DEC-066, sql/030): toda ação que muda algo tem um nível na rx_central_niveis. Só ficam sem
    // nível as telas (leitura), a entrada e a sessão.
    const niv = corpo('rx_central_niveis');
    if (niv) {
      const comNivel = new Set([...((niv.match(/'acoes',\s*'\{([\s\S]*?)\}'::jsonb/) || [])[1] || '').matchAll(/"([a-z_]+)":\s*[123]/g)].map(m => m[1]));
      const SEM_NIVEL = new Set(['estado', 'entrar_codigo', 'senha_nova', 'config', 'ligar_chave', 'sair', 'sair_todos', 'encerrar_sessao', 'inicio', 'clientes',
        // Aparelho lembrado e senha de novo no nível 3 (sql/048, DEC-109), como sair e encerrar_sessao
        'retomar', 'lembranca_usada', 'aparelho_esquecer', 'senha_reconfirmar',
        'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo', 'registro', 'chaves_api', 'agregados', 'cliente_sensivel']);
      // sql/035 em diante: as leituras da lista fixa rx_central_leituras (a mesma que o banco usa para recusar edição sem nível, DEC-085).
      for (const m of (corpo('rx_central_leituras').match(/ARRAY\[([\s\S]*?)\]/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []) SEM_NIVEL.add(m[1]);
      for (const a of diretas) if (!SEM_NIVEL.has(a) && !comNivel.has(a) && !viaIa.has(a) && !viaExtra.has(a) && !viaLeads.has(a) && !viaInd.has(a) && !viaFalhas.has(a) && !viaLido.has(a) && !viaCrm.has(a)) erro(`${f}: a ação "${a}" muda algo, mas não tem nível de confirmação na rx_central_niveis (DEC-066)`);
      for (const a of comNivel) if (!diretas.has(a)) erro(`rx_central_niveis: a ação "${a}" tem nível, mas não está no Porteiro do 04`);
      if (!/v_nivel := rx_central_nivel\(p_acao, d\)/.test(disp)) erro('rx_central: o nível de confirmação precisa ser conferido antes das edições (DEC-066)');
    }
    // Sem Face ID (DEC-109, substitui a DEC-095): nada de passkey no 04 nem na última rx_central; a entrada lembrada vai
    // pela lembrança do aparelho (rx_central_retomar e lembranca_usada). O Porteiro continua tirando da página qualquer
    // chave que comece com "_".
    for (const n of w.nodes) if (n.type !== 'n8n-nodes-base.stickyNote' && /Conferir Face ID|_face_id|retomar_desafio|aparelho_desafio|aparelho_ativar|faceid/.test(JSON.stringify(n.parameters || {})))
      erro(`${f}: o nó "${n.name}" ainda tem o Face ID; a Central lembra o aparelho (DEC-109)`);
    if (/_face_id|rx_central_faceid|\bcentral_aparelhos\b/.test(disp)) erro('rx_central: a última versão ainda usa o Face ID (DEC-109)');
    if (!diretas.has('lembranca_usada') || !/p_acao = 'lembranca_usada'/.test(disp)) erro(`${f}: falta a ação lembranca_usada (fim da folga da lembrança, DEC-109)`);
    if (!/k\.startsWith\('_'\)\) delete dados\[k\]/.test(cod)) erro(`${f}: o Porteiro precisa apagar as chaves de "dados" que começam com "_" (nunca vêm da página)`);
    // A prospecção saiu (DEC-224, substitui a DEC-071, a DEC-096 e a DEC-211): nenhum nó do 04 chama os workflows 50 a 54,
    // e o Porteiro não aceita nenhuma ação prosp_.
    if (w.nodes.some(n => /executeWorkflow$/.test(n.type) && /\b5\d - /.test(JSON.stringify(n.parameters?.workflowId || {}))))
      erro(`${f}: a prospecção saiu (DEC-224); o 04 não chama workflow da faixa 50–59`);
    for (const a of diretas) if (/^prosp_/.test(a)) erro(`${f}: a ação ${a} é da prospecção, que saiu (DEC-224), e não pode voltar ao Porteiro`);
    if (w.nodes.some(n => /\.totp$/i.test(n.type))) erro(`${f}: o 04 não usa mais nó TOTP (DEC-062)`);
    // Entrada pelo e-mail (DEC-186): o "Tem código?" leva ao "Mandar código por e-mail" (Resend), que manda só para o
    // e-mail que o banco devolveu (o de cadastro da Central, rx_central_codigo_email), nunca para um vindo da página; o
    // "Registrar envio" devolve o desafio ou cancela o código se o e-mail não saiu.
    if (w.connections['Tem código?']?.main?.[0]?.[0]?.node !== 'Mandar código por e-mail') erro(`${f}: o "Tem código?" leva ao "Mandar código por e-mail" (DEC-186)`);
    const mce = no('Mandar código por e-mail');
    if (mce.parameters?.url !== 'https://api.resend.com/emails' || mce.onError !== 'continueRegularOutput'
        || !/to: \[\$json\.r\.codigo_email\.para\]/.test(mce.parameters?.jsonBody || '') || /Porteiro|dados|\$\('Webhook/.test(mce.parameters?.jsonBody || ''))
      erro(`${f}: o "Mandar código por e-mail" manda pelo Resend só para o e-mail que o banco devolveu ($json.r.codigo_email.para), com "continuar se falhar" (DEC-186)`);
    if (w.connections['Mandar código por e-mail']?.main?.[0]?.[0]?.node !== 'Registrar envio') erro(`${f}: depois do "Mandar código por e-mail" vem o "Registrar envio" (DEC-186)`);
    if ((no('Responder').parameters?.responseBody || '') !== "={{ JSON.stringify($('Juntar resposta').first().json.resposta) }}")
      erro(`${f}: o nó "Responder" só pode devolver a resposta do "Juntar resposta"`);
    if (/codigo_email/.test(no('Juntar resposta').parameters?.jsCode || '')) erro(`${f}: o código de 6 dígitos não pode passar pelo "Juntar resposta" (iria para a página)`);
    // IA da Central (sql/061, DEC-145): o 04 chama o 06 só com o número do pedido que o banco montou; a resposta volta só
    // para a página.
    const chamarIa = no('Chamar assistente (06)');
    if (chamarIa.name) {
      const alvo = chamarIa.parameters?.workflowId || {};
      if (alvo.value !== 'nome:06 - Sistema - Assistente da Central' && alvo.cachedResultName !== '06 - Sistema - Assistente da Central')
        erro(`${f}: o nó "Chamar assistente (06)" só pode chamar o workflow 06`);
      if (chamarIa.onError !== 'continueRegularOutput') erro(`${f}: o nó "Chamar assistente (06)" precisa de "continuar se falhar" (a página recebe "não respondeu")`);
      const montar = no('Montar pedido do assistente').parameters?.jsCode || '';
      if (!/return \[\{ json: \{ pedido_id: [^}]*\} \}\];\s*$/.test(montar) || /\$\('Porteiro'\)|dados|texto/.test(montar))
        erro(`${f}: para o 06 só pode ir o número do pedido (pedido_id), nada da página`);
      if (/aviso_equipe/.test(no('Depois do assistente').parameters?.jsCode || '')) erro(`${f}: a resposta do assistente só pode ir para a página, nunca para o aviso interno`);
    }
    // E-mail à clínica (aba Clientes, sql/029): só para o e-mail do cadastro, montado pelo banco (nunca o da página).
    const email = no('Mandar e-mail à clínica');
    if (email.name) {
      const corpo = String(email.parameters?.jsonBody || '');
      if (!corpo.includes('to: [$json.r.email_clinica.para]') || /\$\('Porteiro'\)|\.body\b|dados/.test(corpo))
        erro(`${f}: o e-mail à clínica só pode ir para $json.r.email_clinica.para (montado no banco)`);
      if (/email_clinica/.test(no('Juntar resposta').parameters?.jsCode || '')) erro(`${f}: o e-mail (com o link) não pode passar pelo "Juntar resposta"`);
    }
  }
  // A prospecção saiu (DEC-224, substitui da DEC-069 à DEC-088): nenhum workflow fala com a prospecção (tabelas prosp_*,
  // funções rx_prosp_*, instâncias "prospec-" da Evolution, SerpAPI nem o webhook /prospeccao-whatsapp).
  if (/\bprosp_\w+|rx_(central_)?prosp|prospec-|serpapi|prospeccao-whatsapp/i.test(JSON.stringify(w.nodes.map(n => [n.parameters, n.credentials]))))
    erro(`${f}: a prospecção saiu (DEC-224); nenhum nó fala com ela (prosp_*, rx_prosp_*, prospec-, SerpAPI)`);
  // Padrão do nome: "NN - Área - Nome" e arquivo com o mesmo nome.
  if (!/^\d{2} - (Sistema|Atendimento|Clientes|Financeiro|Site) - \S/.test(w.name)) erro(`${f}: nome fora do padrão "NN - Área - Nome" ("${w.name}")`);
  if (f !== w.name.replace(/[\/\\:*?"<>|]/g, '_') + '.json') erro(`${f}: o arquivo deveria se chamar "${w.name}.json"`);
  for (const [de, saidas] of Object.entries(w.connections || {})) {
    if (!nos.has(de)) erro(`${f}: ligação sai de um nó que não existe ("${de}")`);
    for (const lista of Object.values(saidas)) for (const s of lista || []) for (const c of s || []) if (!nos.has(c.node)) erro(`${f}: ligação para nó inexistente ("${c.node}")`);
  }
}
// DEC-461: no 10, as três leituras da conversa no Chatwoot tentam de novo (repetir uma leitura não muda nada; sem isso, um
// soluço deixava o paciente sem resposta), e o que manda mensagem ao paciente nunca tenta (ele receberia em dobro).
{
  const w10 = lidos.find(x => x.f.startsWith('10 '));
  if (w10) {
    for (const nome of ['Conferir última', 'Buscar histórico', 'Conferir antes de enviar']) {
      const n = w10.w.nodes.find(x => x.name === nome);
      if (!n || (n.parameters.method || 'GET') !== 'GET' || n.retryOnFail !== true || !(n.maxTries >= 3)) erro(`${w10.f}: a leitura "${nome}" precisa de nova tentativa (retryOnFail, 3 vezes; DEC-461)`);
    }
    for (const n of w10.w.nodes.filter(x => /httpRequest$/.test(x.type) && x.parameters.method === 'POST' && /\/messages\b/.test(String(x.parameters.url || '')) && !/^https:\/\/api\.anthropic\.com\//.test(String(x.parameters.url))))
      if (n.retryOnFail) erro(`${w10.f}: o "${n.name}" manda mensagem na conversa e não pode ter nova tentativa (sairia em dobro; DEC-461)`);
  }
}
// DEC-462: os e-mails de dinheiro e de contrato saem só pelo 33, que confere a prova do Resend. Quem ainda fala direto com o
// Resend no 24, 25, 30 e 31 está na lista (o teste grátis, as conversas, os Termos e o mês grátis, cada um com a sua conferência).
// E a data do aviso de atraso, da qual conta a suspensão, só nasce na rx_email_gravar: os workflows só a limpam.
{
  const DIRETO = { '24': [], '25': ['Enviar aviso', 'Enviar cobrança', 'Enviar confirmação', 'Enviar e-mail da jornada', 'Enviar aviso dos Termos'], '30': [], '31': ['Enviar conversas', 'Enviar e-mail do mês grátis'] };
  for (const { f, w } of lidos) {
    const n2 = f.slice(0, 2);
    if (DIRETO[n2]) for (const n of w.nodes) if (/api\.resend\.com/.test(String(n.parameters?.url || '')) && !DIRETO[n2].includes(n.name)) erro(`${f}: o "${n.name}" fala direto com o Resend; e-mail de dinheiro ou de contrato sai pelo 33 (DEC-462)`);
    if (n2 === '33') {
      caminhoDeSubworkflow(w, f, 'Pedido de outro workflow', ['Devolver o resultado'], ['StNMIaFCMLq9KHJM', 'eqPdMwnFUPvwpkcm', 'veCCSllVe0DOZuNg', 'uJqOEwd5Xw7aeMVv']);
      const h = w.nodes.find(n => n.name === 'Enviar pelo Resend');
      if (!JSON.stringify(h?.parameters?.headerParameters || '').includes('Idempotency-Key')) erro(`${f}: o "Enviar pelo Resend" precisa da chave de idempotência (sem ela, a nova tentativa mandaria dois; DEC-462)`);
    }
    for (const n of w.nodes) if (/postgres$/.test(n.type) && /inadimplencia_aviso/.test(JSON.stringify(n.parameters).replace(/inadimplencia_aviso\\*": \(v => v == null \? '' : v\)\(\\*"\\*"\)/g, ''))) erro(`${f}: o "${n.name}" grava a data do aviso de atraso; ela só nasce com o e-mail confirmado (rx_email_gravar, DEC-462)`);
  }
}
// DEC-515: todo envio pelo Resend leva a chave que impede o e-mail repetido.
{ const { conferirChaves } = await import('./email_chave.mjs'); for (const e of conferirChaves(lidos)) erro(e); }
// DEC-520: todo tipo de aviso tem uma rota na rx_aviso_tipos, e nenhum aviso fixo cai em "outro".
{ const { conferirAvisos } = await import('./aviso_tipos.mjs'); for (const e of conferirAvisos(lidos)) erro(e); }
// DEC-520: o e-mail de emergência do 01 vai só à caixa dos alertas, que o 41 não transforma em aviso (sem laço).
{
  const um = lidos.find(x => /^01 - /.test(x.w.name)), quatro1 = lidos.find(x => /^41 - /.test(x.w.name)), CAIXA = 'alertas@duartecavalheiro.com';
  for (const n of (um?.w.nodes || []).filter(n => /resend\.com/.test(String(n.parameters?.url || ''))))
    if (!String(n.parameters.jsonBody || '').includes(`to: ['${CAIXA}']`)) erro(`${um.f}: o "${n.name}" manda só à caixa dos alertas (DEC-520)`);
  const dois = lidos.find(x => /^02 - /.test(x.w.name)), fora = dois?.w.nodes.find(n => n.name === 'Mandar e-mail (banco fora)');
  if (!String(fora?.parameters?.jsonBody || '').includes(`to: ['${CAIXA}']`)) erro('n8n/02: com o banco fora, o aviso que não foi gravado sai por e-mail à caixa dos alertas (DEC-520)');
  if (new RegExp("PERMITIDOS = \\[[^\\]]*" + CAIXA).test(JSON.stringify(quatro1?.w.nodes || []))) erro(`${quatro1.f}: a caixa dos alertas não pode gerar aviso (laço com o 01; DEC-520)`);
}
// Sub-workflow chamado por outro (nó "Executar workflow") precisa estar "active": true: o n8n recusa ligar quem chama um
// sub-workflow não publicado e quem chama fica DESLIGADO (PR #120: a Central ficou fora do ar).
for (const { f, w } of lidos) for (const nome of nomesChamados(w)) {
  const chamado = lidos.find(x => x.w.name === nome);
  if (!chamado) erro(`${f}: chama o sub-workflow "${nome}", que não existe na pasta n8n/`);
  else if (chamado.w.active !== true) erro(`${chamado.f}: é chamado como sub-workflow por "${w.name}" e precisa estar "active": true (o n8n não liga quem chama um sub-workflow desligado)`);
}
// Lição do #120 (DEC-080), para os webhooks: um workflow ligado que chama um webhook nosso (/webhook/...) precisa de um
// workflow LIGADO servindo aquele caminho; senão a chamada cai num 404 sem ninguém perceber.
{
  const servidos = new Map();
  for (const { w } of lidos) for (const n of w.nodes) if (/\.webhook$/.test(n.type) && !n.disabled && n.parameters?.path) servidos.set(n.parameters.path, w);
  for (const { f, w } of lidos) {
    if (w.active !== true) continue;
    for (const n of w.nodes.filter(n => !n.disabled)) for (const m of JSON.stringify(n.parameters || {}).matchAll(/rxsync-n8nwithpostgres-a30144-187-127-49-110\.sslip\.io\/webhook\/([a-z0-9-]+)/g)) {
      const dono = servidos.get(m[1]);
      if (!dono) erro(`${f}: o nó "${n.name}" chama /webhook/${m[1]}, que nenhum workflow serve`);
      else if (dono.active !== true) erro(`${f}: o nó "${n.name}" chama /webhook/${m[1]}, servido pelo "${dono.name}", que está desligado`);
    }
  }
}
// O formulário da AVX saiu do RXSync (DEC-229, ADR 0011): o site da AVX fala com o n8n dela. Nenhum workflow recebe o
// formulário da AVX (/formulario-avx, cabeçalho x-avx-origem) nem manda aviso na categoria avx.
for (const { f, w } of lidos) {
  // A exceção do Jean (DEC-445): só no 41, só o nó que avisa do e-mail das caixas da AVX conhece o domínio dela.
  const txt = JSON.stringify(w.nodes.filter(n => !(f.startsWith('41 ') && n.name === 'Juntar e-mails da AVX'
    && !/formulario-avx|x-avx-origem|avx-site-2026|fetch\(|httpRequest/i.test(JSON.stringify(n.parameters)))).map(n => n.parameters));
  if (/formulario-avx|x-avx-origem|avx-site-2026|avxautomacao\.com\.br/i.test(txt) || /categoria\W{1,8}avx\b|["'`]avx["'`\\]/i.test(txt))
    erro(`${f}: o formulário da AVX saiu do RXSync (DEC-229); nenhum nó o recebe nem manda aviso na categoria avx`);
}
// #225 (DEC-184, DEC-225): todo aviso interno vai à central de avisos pelo 02. Nenhum workflow tem nó de mensageiro
// (chat ou bot de outro serviço).
// O 02 recebe os avisos internos só pelo gatilho "Aviso de outro workflow" (DEC-296): campos fechados (categoria, texto e
// cliente_id, sem "passar tudo", que traria o item inteiro de quem chama, com token e dado de paciente), ligado só ao
// "Conferir aviso", e só os workflows que têm um "Notificar (assunto)" podem chamar o 02 (a lista no lugar da antiga senha).
{
  const a02 = lidos.find(x => x.w.id === ID_02);
  if (!a02) erro('n8n/02: o workflow 02 (avisos) sumiu');
  else {
    const { f, w } = a02;
    const gat = w.nodes.filter(n => /\.executeWorkflowTrigger$/.test(n.type));
    const g = gat[0];
    const campos = (g?.parameters?.workflowInputs?.values || []).map(v => v.name);
    const destinos = g ? ((w.connections[g.name] || {}).main || []).flat().filter(Boolean).map(c => c.node) : [];
    if (gat.length !== 1 || g.name !== 'Aviso de outro workflow' || g.disabled
        || !['workflowInputs', undefined].includes(g.parameters?.inputSource)
        || campos.join('|') !== 'categoria|texto|cliente_id' || destinos.join('|') !== 'Conferir aviso')
      erro(`${f}: o 02 recebe os avisos só pelo gatilho "Aviso de outro workflow", com os campos categoria, texto e cliente_id (nunca "passar tudo") e ligado só ao "Conferir aviso" (DEC-296)`);
    const chamam = lidos.filter(x => x.w.nodes.some(n => /\.executeWorkflow$/.test(n.type) && n.parameters?.workflowId?.value === ID_02)).map(x => x.w.id).sort();
    const lista = String(w.settings?.callerPolicy === 'workflowsFromAList' ? (w.settings?.callerIds || '') : '').split(',').map(x => x.trim()).filter(Boolean).sort();
    if (w.settings?.callerPolicy !== 'workflowsFromAList' || lista.join() !== chamam.join())
      erro(`${f}: o 02 só aceita ser chamado pelos workflows que têm um "Notificar (assunto)" (callerPolicy "workflowsFromAList", callerIds com ${chamam.length} ids: ${chamam.join(',')}; DEC-296)`);
  }
}
// DEC-321 e DEC-606 (sql/168, sql/376): a IA das clínicas e da Central é o Claude, pelo 08, com outro modelo dele de reserva. O 10 e o 13 não têm mais
// o nó de agente nem o modelo da OpenAI (a volta das ferramentas pede cada resposta ao 08; scripts/ia_agente_claude.mjs);
// o 08 só é chamado pelo 06, pelo 10 e pelo 13, não guarda execuções e só fala com a Anthropic e o 02; o 09 só
// tenta o Claude e avisa. A credencial do Claude entra pelo nome; enquanto o id começar com "a-criar", a publicação deixa
// o 08, o 09 e quem chama o 08 com a versão que estava no ar (só aviso aqui).
{
  const achar = re => lidos.find(x => re.test(x.w.name));
  const oito = achar(/^08 - /), nove = achar(/^09 - /);
  // O nó do Claude usa a credencial pelo tipo oficial do n8n (anthropicApi), nunca Header Auth.
  const claudeOk = n => n.parameters?.authentication === 'predefinedCredentialType' && n.parameters?.nodeCredentialType === 'anthropicApi' && n.credentials?.anthropicApi?.name === 'API do Claude (RXSync)' && Object.keys(n.credentials).length === 1;
  for (const re of [/^10 - /, /^13 - /]) {
    const x = achar(re); if (!x) continue;
    if (x.w.nodes.some(n => /\.(agent|lmChat\w*)$/.test(n.type))) erro(`${x.f}: a IA pede cada resposta ao 08 (sem o nó de agente nem o modelo da OpenAI); rode node scripts/ia_agente_claude.mjs (DEC-321)`);
    if (x.w.nodes.some(n => /Tool$/.test(n.type))) erro(`${x.f}: ferramenta de agente sobrando; as ferramentas da IA são nós comuns na volta do 08 (DEC-321)`);
  }
  if (!oito) erro('n8n/: falta o 08 - Sistema - Perguntar à IA (DEC-321)');
  else {
    const { f, w } = oito, st = w.settings || {};
    const ids = ['06', '10', '13'].map(n => (achar(new RegExp(`^${n} - `)) || { w: {} }).w.id).sort().join(',');
    if (st.callerPolicy !== 'workflowsFromAList' || String(st.callerIds || '').split(',').map(x => x.trim()).sort().join(',') !== ids)
      erro(`${f}: só o 06, o 10 e o 13 podem chamar o 08 (callerPolicy workflowsFromAList e callerIds = ${ids}, DEC-321)`);
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none' || st.saveManualExecutions !== false)
      erro(`${f}: o 08 não pode guardar execuções (passam as conversas; DEC-321)`);
    // Os "Notificar (assunto)" do 08 chamam o 02 por dentro do n8n (DEC-296) e só levam o assunto, nunca a conversa.
    for (const n of w.nodes.filter(n => /^Notificar \(/.test(n.name)))
      if (!/\.executeWorkflow$/.test(n.type) || n.parameters?.workflowId?.value !== ID_02
          || /pedido|messages?\b|content|Montar os pedidos|Pedido de outro workflow|\$json(?!\.tipo)/.test((JSON.stringify(n.parameters?.workflowInputs?.value || {}).match(/\{\{[\s\S]*?\}\}/g) || []).join(' ')))
        erro(`${f}: o "${n.name}" chama o 02 e só leva o assunto do aviso, nunca a conversa (DEC-296, DEC-321)`);
    for (const n of w.nodes.filter(n => /httpRequest$/.test(n.type))) {
      const u = String(n.parameters?.url || '');
      if (u !== 'https://api.anthropic.com/v1/messages') erro(`${f}: o "${n.name}" só pode falar com a Anthropic ou o 02 (DEC-606)`);
      else if (!claudeOk(n)) erro(`${f}: o "${n.name}" usa a credencial "API do Claude (RXSync)", do tipo anthropicApi (predefinedCredentialType, DEC-321)`);
    }
    // DEC-606: os dois modelos do Claude respondem no mesmo formato, e o código que lê a resposta é um só, em dois nós.
    const ler = ['Ver a resposta do Claude', 'Ver a resposta do outro modelo'].map(x => w.nodes.find(n => n.name === x)?.parameters?.jsCode);
    if (!ler[0] || ler[0] !== ler[1]) erro(`${f}: o "Ver a resposta do Claude" e o "Ver a resposta do outro modelo" têm de ter o mesmo código (DEC-606)`);
  }
  // DEC-607: o mini teste do site (40) também só fala com o Claude, pela mesma credencial.
  const quarenta = achar(/^40 - /);
  if (quarenta) for (const n of quarenta.w.nodes.filter(n => /httpRequest$/.test(n.type) && /api\.(openai|anthropic)\.com/.test(JSON.stringify(n.parameters || {})))) {
    if (n.parameters?.url !== 'https://api.anthropic.com/v1/messages' || !claudeOk(n)) erro(`${quarenta.f}: o "${n.name}" só pode perguntar ao Claude, com a "API do Claude (RXSync)" (DEC-607)`);
  }
  if (nove) {
    for (const n of nove.w.nodes.filter(n => /httpRequest$/.test(n.type))) {
      const u = String(n.parameters?.url || '');
      if (!(u === 'https://api.anthropic.com/v1/messages' && claudeOk(n)))
        erro(`${nove.f}: o "${n.name}" só pode tentar o Claude (com a "API do Claude (RXSync)", anthropicApi); o aviso vai pelo 02 (DEC-296, DEC-321)`);
    }
    for (const n of nove.w.nodes.filter(n => /^Notificar \(/.test(n.name)))
      if (!/\.executeWorkflow$/.test(n.type) || n.parameters?.workflowId?.value !== ID_02) erro(`${nove.f}: o "${n.name}" chama o 02 por dentro do n8n (DEC-296, DEC-321)`);
  }
  const pend = [oito, nove].filter(Boolean).filter(x => x.w.nodes.some(n => Object.values(n.credentials || {}).some(c => /^a-criar/.test(String(c?.id || '')))));
  if (pend.length) console.log(`⚠️ ${pend.map(x => x.f).join(' e ')}: a credencial "API do Claude (RXSync)" ainda está "a criar"; até o PR do id (node scripts/ia_credencial.mjs <id>), a publicação deixa o 08, o 09, o 06, o 10 e o 13 como estão no ar (só aviso).`);
}
for (const { f, w } of lidos) for (const n of w.nodes) if (/\.(\w*gram|slack|discord|mattermost|matrix|whatsApp)\w*$/i.test(n.type)) erro(`${f}: nó de mensageiro ("${n.name}"); desde a DEC-184, os avisos internos vão à central de avisos (02)`);
// #66 (sql/062): o endereço do Asaas da RXSync vem do banco (rx_asaas_api, pela central_config.asaas_ambiente). Nos workflows
// 24, 25, 30 e 31, todo nó Code que escreve o endereço do Asaas lê o _asaas_api; sem ele, nenhuma chamada ao Asaas sai (DEC-391:
// a reserva do sandbox saiu, e nenhum nó volta a cair num endereço escrito no código). O 32 (o Asaas de cada clínica) escolhe
// pelo tipo da chave da clínica e fica de fora.
for (const { f, w } of lidos) {
  if (!['24', '25', '30', '31'].includes(w.name.slice(0, 2))) continue;
  for (const n of w.nodes.filter(n => n.type === 'n8n-nodes-base.code')) {
    const c = String(n.parameters?.jsCode || '').replace(/(^|\s)\/\/[^\n]*/g, '$1');   // sem os comentários
    if (/asaas\.com\/v3/.test(c) && !/_asaas_api/.test(c)) erro(`${f}: o "${n.name}" escreve o endereço do Asaas sem ler o _asaas_api do banco (#66, sql/062)`);
    if (/:\s*'https:\/\/api(-sandbox)?\.asaas\.com\/v3'/.test(c)) erro(`${f}: o "${n.name}" cai num endereço do Asaas escrito no código quando o _asaas_api não vem do banco; sem ele, nada vai ao Asaas (DEC-391)`);
  }
}
// Nenhum workflow guarda as execuções que dão certo (DEC-061, DEC-129 e, para todos, DEC-134, #98): o histórico do n8n
// não guarda dados pessoais; as com erro ficam, pelo prazo do servidor.
for (const { f, w } of lidos) {
  if (w.settings?.saveDataSuccessExecution !== 'none') erro(`${f}: o ${w.name.slice(0, 2)} guarda as execuções que dão certo (saveDataSuccessExecution "none" em todos; DEC-134, #98)`);
  // O conector "n8n RXSync" só lista os workflows (inventário; ADR 0005 e 0009): com isto ligado, quem entra por ele
  // abre e executa o workflow. A leitura do orquestrador é pelo 07, que tem conector próprio.
  if (w.settings?.availableInMCP !== false) erro(`${f}: o ${w.name.slice(0, 2)} está aberto ao conector do n8n (availableInMCP); em todo workflow, "availableInMCP": false`);
  // N-54 (#94): workflow que decifra a chave de uma integração (chave_integracao, como o token do Reservio no 12) não
  // guarda nem as execuções com erro: elas ficariam no n8n com a chave em claro.
  if (JSON.stringify(w.nodes).includes('chave_integracao') && (w.settings?.saveDataErrorExecution !== 'none' || w.settings?.saveManualExecutions !== false))
    erro(`${f}: o ${w.name.slice(0, 2)} lê a chave_integracao e não pode guardar execuções com erro nem manuais (saveDataErrorExecution "none", saveManualExecutions false; #94)`);
}
for (const f of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => x.endsWith('.sql')) : [])
  if (!/^\d{3}_[a-z0-9_]+\.sql$/.test(f)) erro(`sql/${f}: o nome precisa ser 001_assunto.sql (minúsculas, sem acento)`);
// Aviso do mapa (DEC-008, #88): num pull request, workflow ou SQL que mudou sem a página do mapa correspondente.
// Só avisa (amarelo no PR); não conta como problema. Fora de PR (publicação na main, uso local) não roda.
const MAPA = [[/^0[45] /, ['central.md']], [/^0\d /, ['sistema.md']], [/^1\d /, ['atendimento.md']], [/^24 /, ['clientes.md', 'painel.md']],
  [/^2\d /, ['clientes.md']], [/^3\d /, ['financeiro.md']], [/^4\d /, ['site.md']]];
const base = process.env.GITHUB_BASE_REF;
if (base) {
  let mudou = [];
  try { mudou = execFileSync('git', ['diff', '--name-only', `origin/${base}...HEAD`], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).split('\n').filter(Boolean); }
  catch (e) { console.log(`::warning title=Mapa::não consegui comparar com origin/${base}; aviso do mapa pulado.`); }
  const paginasMudadas = new Set(mudou.filter(f => f.startsWith('docs/mapa/')).map(f => f.slice('docs/mapa/'.length)));
  let avisos = 0;
  for (const f of mudou) {
    let paginas = null;
    if (f.startsWith('n8n/') && f.endsWith('.json')) paginas = (MAPA.find(([re]) => re.test(f.slice(4))) || [])[1];
    else if (/^sql\/\d{3}_[a-z0-9_]+\.sql$/.test(f)) paginas = ['banco.md'];
    if (!paginas || paginas.some(p => paginasMudadas.has(p))) continue;
    avisos++;
    console.log(`::warning title=Mapa::${f} mudou, mas ${paginas.map(p => 'docs/mapa/' + p).join(' ou ')} não. Atualize o mapa no mesmo PR (DEC-008) ou diga no PR por que não precisa.`);
  }
  if (avisos) console.log(`⚠️ ${avisos} arquivo(s) mudaram sem a página do mapa (só aviso, não bloqueia).`);
}
// Função do banco fora do mapa (DEC-008): a que os sql/ criam, não apagam depois, e nenhuma página de docs/mapa cita. Só
// avisa, como o aviso de cima.
if (fs.existsSync('sql') && fs.existsSync('docs/mapa')) {
  const vivas = new Map(), mapa = fs.readdirSync('docs/mapa').filter(f => f.endsWith('.md')).map(f => fs.readFileSync('docs/mapa/' + f, 'utf8')).join('\n');
  for (const f of fs.readdirSync('sql').filter(x => x.endsWith('.sql')).sort())
    for (const m of fs.readFileSync('sql/' + f, 'utf8').replace(/--[^\n]*/g, '').matchAll(/\b(CREATE(?:\s+OR\s+REPLACE)?|DROP)\s+FUNCTION\s+(?:IF\s+EXISTS\s+)?(?:public\.)?(rx_\w+)/gi))
      if (/^DROP/i.test(m[1])) vivas.delete(m[2]); else vivas.set(m[2], f);
  const fora = [...vivas].filter(([nome]) => !new RegExp('\\b' + nome + '\\b').test(mapa));
  for (const [nome, f] of fora) console.log(`::warning title=Mapa::a função ${nome} (sql/${f}) não está em nenhuma página de docs/mapa. Acrescente em docs/mapa/banco.md.`);
}
// Importação da agenda (DEC-093): a última versão do gatilho dos avisos (rx_aviso_agenda) ignora a consulta importada.
{
  let t = '';
  for (const x of (fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort() : []))
    for (const m of fs.readFileSync(path.join('sql', x), 'utf8').matchAll(/FUNCTION rx_aviso_agenda\(\)[\s\S]*?\$\$([\s\S]*?)\$\$/g)) t = m[1];
  if (t && !/NEW\.importacao_agenda_id IS NOT NULL THEN RETURN NULL/.test(t)) erro('sql/: a última rx_aviso_agenda precisa ignorar a consulta que entra por importação (DEC-093)');
}
// Entrada do painel (DEC-097): nenhum e-mail montado pelo banco leva o token do painel (última versão das funções que mandam e-mail).
for (const nome of ['rx_central_cliente', 'rx_painel_preparar', 'rx_painel'])
  if (/autoedicao\.html/.test(ultimaFuncao(nome))) erro(`sql/: a última ${nome} ainda cita a página do painel antigo (a entrada é o /painel/, com e-mail e senha, DEC-097 e DEC-213)`);
// O painel antigo saiu por inteiro (DEC-213, sql/101, par 2 da #268): nenhum SQL novo recria uma assinatura com o token nem
// cita a página que saiu, e os documentos de hoje (o mapa, o CLAUDE.md, o README.md e as etiquetas) não falam dela como
// coisa que existe. O endereço /webhook/autoedicao do 24 continua (é do painel de hoje; a coluna token_autoedicao virou chave_interna, sql/203, DEC-376).
{
  const PAGINA = /autoedicao\.html/, ANTIGAS = /FUNCTION\s+(rx_painel_token|rx_painel_papel)\s*\([^()]*,|FUNCTION\s+(rx_painel_pode|rx_painel_cadastro_gravar|rx_painel_cliente)\s*\((?:[^(),]*,){3}|FUNCTION\s+rx_conexao_achar\s*\([^(),]*\)/i;
  for (const x of (fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x) && Number(x.slice(0, 3)) > 101).sort() : [])) {
    const t = fs.readFileSync(path.join('sql', x), 'utf8').replace(/--[^\n]*/g, '').replace(/DROP FUNCTION[^;]*;/gi, '');
    if (ANTIGAS.test(t)) erro(`sql/${x}: recria uma função do painel com a assinatura antiga, que recebia o token (saíram no sql/101, DEC-213)`);
    if (PAGINA.test(t)) erro(`sql/${x}: cita a página do painel antigo, que saiu (DEC-213); o endereço é rxsync.com.br/painel/`);
  }
  const docs = ['CLAUDE.md', 'README.md', '.github/etiquetas.json', ...(fs.existsSync('docs/mapa') ? fs.readdirSync('docs/mapa').filter(x => x.endsWith('.md')).map(x => 'docs/mapa/' + x) : [])];
  for (const d of docs) if (fs.existsSync(d) && PAGINA.test(fs.readFileSync(d, 'utf8'))) erro(`${d}: cita a página do painel antigo, que saiu (DEC-213); escreva "o painel antigo" quando for história`);
}
// A prospecção saiu (DEC-224): nenhum SQL do 109 em diante cria tabela ou função da prospecção, e nenhuma função de fora
// dela volta a citá-la (o sql/109 recriou as da Central sem ela; o sql/112 apaga as tabelas e as funções).
for (const x of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x) && Number(x.slice(0, 3)) >= 109) : []) {
  const t = fs.readFileSync(path.join('sql', x), 'utf8').replace(/--[^\n]*/g, '').replace(/'- Lugares da Central[^\n]*/g, '');
  if (/CREATE\s+(TABLE|OR REPLACE FUNCTION|FUNCTION)\s+(IF NOT EXISTS\s+)?(public\.)?(prosp_|rx_prosp_|rx_central_prosp)/i.test(t)) erro(`sql/${x}: cria tabela ou função da prospecção, que saiu (DEC-224)`);
  for (const m of t.matchAll(/CREATE OR REPLACE FUNCTION (?:public\.)?(\w+)\([\s\S]*?\$(\w*)\$([\s\S]*?)\$\2\$/g))
    // sql/274 (DEC-486): prospeccao_pausada é um código do contrato, o motivo com que a Maria adia uma ação dela.
    if (/prosp|origem_clique|origem_campanha/i.test(m[3].replace(/'prospeccao_pausada'/g, ''))) erro(`sql/${x}: a função ${m[1]} cita a prospecção, que saiu (DEC-224)`);
}
// DEC-405 (sql/221): a rx_aplicar_sql pega a trava (um pedido de cada vez) antes de olhar o deploy_sql.
{ const t = ultimaFuncao('rx_aplicar_sql'), i = t.indexOf("pg_advisory_xact_lock(hashtext('rx_aplicar_sql'))");
  if (i < 0 || i > t.indexOf('deploy_sql')) erro("sql/: a última rx_aplicar_sql precisa pegar a trava pg_advisory_xact_lock(hashtext('rx_aplicar_sql')) antes de olhar o deploy_sql (DEC-405)"); }
// Agenda por médico (DEC-103): o modo médicos só liga com o botão func_medicos.
if (ultimaFuncao('rx_modo_medicos') && !/func_medicos/.test(ultimaFuncao('rx_modo_medicos'))) erro('sql/: a última rx_modo_medicos precisa exigir o botão func_medicos (DEC-103)');
// Remarcação pela IA (DEC-104): muda a mesma consulta e nunca mexe no pagamento nem no link já enviado.
{
  const t = ultimaFuncao('rx_agenda_remarcar');
  if (t && (/\b(pago_em|pago_origem|pagamento_link_enviado_em)\s*=/.test(t) || /INSERT INTO agendamentos/.test(t) || /status\s*=\s*'cancelado'/.test(t)))
    erro('sql/: a última rx_agenda_remarcar muda a mesma consulta, sem cancelar, criar outra ou mexer no pagamento (DEC-104)');
}
// Exclusões do titular ficam depois do fim do contrato (DEC-105).
if (/DELETE FROM pacientes_exclusoes/.test(ultimaFuncao('rx_clinica_apagar'))) erro('sql/: a última rx_clinica_apagar não apaga pacientes_exclusoes (DEC-105)');
// Aplicar SQL (DEC-106, #95): o 00 só chega no "Aplicar no banco" pelo "Veio da main?" (token + prova do GitHub), e a Action
// de publicação pede a prova (id-token: write).
{
  const z = lidos.find(x => /^00 - /.test(x.w.name));
  if (z) {
    // Desde o sql/060 (#144, DEC-141): "Veio da main?" (verdadeira) → "É pedido da publicação?" → "Responder à publicação"
    // (saída verdadeira) ou "Aplicar no banco" (saída falsa). Nenhum dos dois pode vir de outro lugar.
    const vem = alvo => Object.entries(z.w.connections || {}).filter(([, v]) => JSON.stringify(v).includes('"node":"' + alvo + '"')).map(([k, v]) => [k, v.main.findIndex(s => (s || []).some(c => c.node === alvo))]);
    const conf = z.w.nodes.find(n => n.name === 'Conferir origem');
    if (JSON.stringify(vem('É pedido da publicação?')) !== '[["Veio da main?",0]]' || JSON.stringify(vem('Aplicar no banco')) !== '[["É pedido da publicação?",1]]'
        || JSON.stringify(vem('Responder à publicação')) !== '[["É pedido da publicação?",0]]'
        || !conf || !/refs\/heads\/main/.test(conf.parameters.jsCode) || !/publicar\.yml/.test(conf.parameters.jsCode) || !/cripto\.verify\(/.test(conf.parameters.jsCode) || !/subtle\.verify\(/.test(conf.parameters.jsCode)
        || !/if \(!temNode && !subtle\) return \[\{ json: \{ ok: true, motivo: '', sha: '', sem_webcrypto: true, prova: PROVA \} \}\];/.test(conf.parameters.jsCode))
      erro(`${z.f}: o "Aplicar no banco" e o "Responder à publicação" só podem vir do "Veio da main?" (saída verdadeira), pelo "É pedido da publicação?", depois do "Conferir origem" com a assinatura do GitHub, a main e o publicar.yml (DEC-106, DEC-141)`);
    // DEC-232: a resposta do 00 diz por qual método a prova foi conferida (crypto, webcrypto ou so_token), para o resumo da Action.
    const resp = nome => JSON.stringify((z.w.nodes.find(n => n.name === nome) || {}).parameters || {});
    if (!conf || !/const PROVA = temNode \? 'crypto' : \(subtle \? 'webcrypto' : 'so_token'\);/.test(conf.parameters.jsCode)
        || !['Responder ok', 'Responder erro'].every(n => resp(n).includes("prova: $('Conferir origem').first().json.prova")))
      erro(`${z.f}: o "Conferir origem" e o "Responder ok"/"Responder erro" precisam devolver a "prova" (crypto, webcrypto ou so_token), que o resumo da publicação mostra (DEC-232)`);
  }
  const yml = fs.existsSync('.github/workflows/publicar.yml') ? fs.readFileSync('.github/workflows/publicar.yml', 'utf8') : '';
  if (yml && !/^\s*id-token:\s*write\s*$/m.test(yml)) erro('.github/workflows/publicar.yml: falta "id-token: write" (a prova do GitHub para o workflow 00, DEC-106)');
  // Ordem da publicação (revisão do #231, DEC-184 e DEC-186): o SQL vai antes dos workflows (menos o 00, que recebe o SQL) e
  // um erro no SQL para tudo. É o que faz a trava do sql/083 segurar também os workflows.
  if (yml) {
    const pInfra = yml.indexOf('publicar_n8n.mjs --lista /tmp/alterados.txt --infra'), pSql = yml.indexOf('aplicar_sql.mjs'), pResto = yml.indexOf('publicar_n8n.mjs --lista /tmp/alterados.txt --resto');
    if (pInfra < 0 || pSql < 0 || pResto < 0 || !(pInfra < pSql && pSql < pResto))
      erro('.github/workflows/publicar.yml: a ordem tem de ser o 00 (--infra), depois o SQL (aplicar_sql.mjs), depois os outros workflows (--resto) (DEC-184)');
    if (/continue-on-error|if:\s*\$\{\{\s*(always|failure)\(\)/.test(yml))
      erro('.github/workflows/publicar.yml: nenhum passo continua depois de um erro (um SQL que falha segura os workflows, DEC-184)');
  }
  const s083 = fs.readdirSync('sql').find(f => f.startsWith('083_'));
  if (s083 && !/FROM central_acesso WHERE id = 1 AND btrim\(usuario\)[\s\S]{0,160}RAISE EXCEPTION 'A Central precisa de um e-mail de cadastro válido antes deste PR/.test(fs.readFileSync('sql/' + s083, 'utf8')))
    erro(`sql/${s083}: falta a trava do e-mail de cadastro no começo (sem ele, a Central ficaria sem entrada, DEC-186)`);
}
// IA da agenda (DEC-122, #155): as ferramentas do 10 que acham uma consulta usam o telefone do WhatsApp (Webhook), nunca um
// telefone escrito pela IA ($fromAI); o criar e o remarcar passam pelas regras da agenda no banco (rx_agenda_regras).
{
  const dez = lidos.find(x => /^10 - /.test(x.w.name));
  if (dez) {
    const no = nome => dez.w.nodes.find(n => n.name === nome);
    for (const nome of ['cancelar_agendamento', 'remarcar_agendamento', 'confirmar_presenca']) {
      const n = no(nome);
      if (n && /\$fromAI\(\s*'telefone|entrada \|\| \{\}\)\[\\"telefone/.test(JSON.stringify(n.parameters))) erro(`${dez.f}: "${nome}" acha a consulta pelo telefone do WhatsApp (Webhook), nunca pelo que a IA escreveu (DEC-122)`);
    }
    if (no('criar_agendamento') && !/rx_agenda_regras\(/.test(no('criar_agendamento').parameters.query || '')) erro(`${dez.f}: o criar_agendamento passa pela rx_agenda_regras (DEC-122)`);
    if (ultimaFuncao('rx_agenda_remarcar') && fs.existsSync('sql/054_ia_agenda_regras.sql') && !/rx_agenda_regras\(/.test(ultimaFuncao('rx_agenda_remarcar'))) erro('sql/: a última rx_agenda_remarcar passa pela rx_agenda_regras (DEC-122)');
  }
}
// Regra do "parar" (DEC-123, #82): a mesma nos workflows 11 (pesquisa) e 14 (avisos), com as frases de prova. O 10 tinha
// a mesma regra na retomada, que saiu dele (DEC-282).
{
  const blocos = [];
  for (const num of ['11', '14']) {
    const x = lidos.find(y => y.w.name.startsWith(num + ' - '));
    if (!x) continue;
    const cod = x.w.nodes.map(n => n.parameters?.jsCode || '').find(c => c.includes('const PARAR_SO'));
    const linhas = cod ? cod.split('\n').filter(l => /^const (_txt|PARAR_SO|PARAR_FRASE|_pediuParar) =/.test(l)) : [];
    if (linhas.length !== 4) { erro(`${x.f}: falta a regra do "parar" (_txt, PARAR_SO, PARAR_FRASE e _pediuParar; DEC-123)`); continue; }
    blocos.push([x.f, linhas.join('\n')]);
  }
  if (new Set(blocos.map(b => b[1])).size > 1) erro(`a regra do "parar" é diferente em: ${blocos.map(b => b[0]).join(', ')} (tem de ser igual nos dois; DEC-123)`);
  if (blocos.length) {
    const pediu = new Function(blocos[0][1] + '\nreturn _pediuParar;')();
    for (const t of ['SAIR', 'Pare', 'quero sair por favor', 'pare de me mandar mensagem', 'Não quero mais receber', 'me tire da lista'])
      if (!pediu(t)) erro(`regra do "parar": "${t}" tinha de parar (DEC-123)`);
    for (const t of ['pode marcar para sexta?', 'não quero esse horário', 'consulta para minha mãe', 'quero entrar na lista de espera', 'para quando tem horário?'])
      if (pediu(t)) erro(`regra do "parar": "${t}" não pode parar (DEC-123)`);
  }
}
// SQL novo falha rápido em vez de travar a agenda (DEC-122, decisão do Jean de 20/10/2026): do sql/054 em diante, os
// primeiros comandos são SET LOCAL lock_timeout = '5s' e SET LOCAL statement_timeout (até 5 minutos).
for (const x of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x) && Number(x.slice(0, 3)) >= 54) : []) {
  const cmds = fs.readFileSync(path.join('sql', x), 'utf8').split('\n').filter(l => l.trim() && !l.trim().startsWith('--'));
  const st = (cmds[1] || '').match(/^SET LOCAL statement_timeout = '(\d+)(s|min)';$/);
  if (cmds[0] !== "SET LOCAL lock_timeout = '5s';" || !st || Number(st[1]) * (st[2] === 'min' ? 60 : 1) > 300)
    erro(`sql/${x}: os dois primeiros comandos são SET LOCAL lock_timeout = '5s'; e SET LOCAL statement_timeout = '60s'; (até 5 minutos; DEC-122)`);
  // Marcador de valor a trocar antes do Merge (o código da clínica e a hora do ok no sql/169, DEC-322).
  for (const m of fs.readFileSync(path.join('sql', x), 'utf8').match(/'@[A-Z0-9_]+@'/g) || [])
    erro(`sql/${x}: troque o marcador ${m} pelo valor de verdade antes do Merge (o orquestrador, DEC-322)`);
}
// DEC-359: o ADD de coluna com ou sem a palavra COLUMN ("ADD x text"), dentro de um ALTER TABLE; o ADD de CONSTRAINT, PRIMARY KEY,
// UNIQUE, CHECK, FOREIGN KEY, EXCLUDE e o ADD GENERATED (de um ALTER COLUMN) não é coluna; o ADD depois de vírgula, no mesmo ALTER TABLE, conta. O grupo 1 é o nome da coluna.
const ADD_COLUNA = /(?:\bALTER\s+TABLE\b[^;]*?|,\s*)\bADD\s+(?:COLUMN\s+)?(?:IF\s+NOT\s+EXISTS\s+)?(?!(?:CONSTRAINT|PRIMARY|UNIQUE|CHECK|FOREIGN|EXCLUDE|GENERATED)\b)"?([a-z_][a-z0-9_]*)"?\s+(?:[a-z]|")/i;
// A leitura do orquestrador (sql/194, DEC-353), do sql/194 em diante:
//   - coluna nova com cara de segredo (código, chave, pin, otp, webhook, assinatura, credencial, api) que a regra da
//     rx_leitura_coluna_secreta não pega (token, senha, segredo, secret, password, hash, cripto, sha, totp, webhook_publico)
//     é acusada: ponha no nome uma dessas palavras, ou mude a regra no mesmo SQL, ou escreva no SQL a linha
//     "-- rx_leitura: <coluna> não é segredo";
//   - o SQL que cria tabela, acrescenta coluna (com ou sem a palavra COLUMN) ou renomeia coluna termina com "SELECT rx_leitura_liberar();" (DEC-355);
//   - toda função SECURITY DEFINER nova leva "REVOKE EXECUTE ON FUNCTION <nome>... FROM PUBLIC" no mesmo SQL (o rx_leitura,
//     como todo usuário, pode chamar o que o PUBLIC pode).
for (const x of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x) && Number(x.slice(0, 3)) >= 194) : []) {
  const bruto = fs.readFileSync(path.join('sql', x), 'utf8'), t = bruto.replace(/--[^\n]*/g, '');
  const colunas = new Set();
  for (const m of t.matchAll(new RegExp(ADD_COLUNA.source, 'gi'))) colunas.add(m[1].toLowerCase());
  for (const bloco of t.matchAll(/CREATE TABLE[^(]*\(([\s\S]*?)\n\s*\);/gi))
    for (const m of bloco[1].matchAll(/^\s*"?([a-z_][a-z0-9_]*)"?\s+(?:text|varchar|char|bigint|int|integer|smallint|uuid|jsonb|json|boolean|bool|timestamptz|timestamp|bytea|date|numeric|bigserial|serial)\b/gim))
      colunas.add(m[1].toLowerCase());
  const pega = c => /(^|_)(token|senha|segredo|secret|password|hash|cripto|sha|totp)(_|$)/.test(c) || c === 'webhook_publico';
  const cara = c => /(codigo|chave|key|pin|otp|webhook|assinatura|credencial|api)/.test(c);
  const mudouRegra = /FUNCTION rx_leitura_coluna_secreta/.test(t) && x !== '194_leitura_do_orquestrador.sql';
  for (const c of colunas) if (cara(c) && !pega(c) && !mudouRegra && !new RegExp(`-- rx_leitura: ${c} não é segredo`).test(bruto))
    erro(`sql/${x}: a coluna "${c}" parece segredo e a leitura do orquestrador a mostraria; ponha token, senha, segredo, hash, cripto, sha ou totp no nome, mude a rx_leitura_coluna_secreta no mesmo SQL ou escreva "-- rx_leitura: ${c} não é segredo" (DEC-353)`);
  for (const nome of funcoesDefiner(t))
    if (!new RegExp(`REVOKE (?:ALL|EXECUTE) ON FUNCTION ${nome}\\b[^;]*FROM PUBLIC`, 'i').test(t))
      erro(`sql/${x}: a função ${nome} é SECURITY DEFINER e precisa de "REVOKE EXECUTE ON FUNCTION ${nome}(...) FROM PUBLIC" no mesmo SQL (DEC-353)`);
  // DEC-355: tabela ou coluna nova só entra na leitura do orquestrador quando a rx_leitura_liberar() roda de novo, e a
  // coluna renomeada mantém o GRANT antigo (com um nome de segredo, vazaria); o SQL que cria tabela (a temporária não
  // conta), acrescenta coluna (ADD COLUMN, ou só ADD x tipo, sem a palavra COLUMN; DEC-359) ou renomeia coluna (RENAME [COLUMN] a TO b) termina com ela.
  const mudaColunas = /\bCREATE\s+(?:UNLOGGED\s+)?TABLE\b/i.test(t) ? 'cria tabela'
    : ADD_COLUNA.test(t) ? 'acrescenta coluna'
    : /\bRENAME\s+(?:COLUMN\s+)?(?!TO\b)"?[a-z_][a-z0-9_]*"?\s+TO\b/i.test(t) ? 'renomeia coluna' : '';
  if (mudaColunas && !/SELECT\s+rx_leitura_liberar\(\)\s*;\s*$/i.test(t))
    erro(`sql/${x}: ${mudaColunas} e não termina com "SELECT rx_leitura_liberar();" (a leitura do orquestrador ficaria com o acesso de antes; DEC-355)`);
}
// O padrão dos nomes (Pacote F da #265, DEC-379; regra 6 do docs/nomes/proposta.md), do sql/204 em diante (os SQL de antes
// ficam como foram aplicados): a tabela e a coluna novas (criada, acrescentada ou renomeada) em português, minúsculas e
// "_"; a situação de um registro é "situacao", nunca "status" nem "estado" (Q-NOM-1, DEC-378: o "estado" da maria_saida e
// da leads_marcas e os "status" de hoje são exceções escritas, e nenhum SQL novo os cria de novo); a data e hora de um
// acontecimento (timestamptz ou timestamp) termina em "_em". A coluna de data e hora que não é acontecimento leva no SQL a
// linha "-- nomes: <coluna> não é acontecimento".
// O ADD de coluna da DEC-359, com o nome de qualquer letra (para pegar acento e maiúscula) e o tipo.
const ADD_NOME = new RegExp(ADD_COLUNA.source.replace('"?([a-z_][a-z0-9_]*)"?\\s+(?:[a-z]|")', '("?[^\\s",;()]+"?)\\s+([a-z]+)'), 'gi');
if (ADD_NOME.source === ADD_COLUNA.source) erro('scripts/verificar.mjs: o ADD_NOME não acompanhou o ADD_COLUNA (DEC-379)');
const TIPO_COLUNA = '(text|varchar|char|bigint|int|integer|smallint|uuid|jsonb|json|boolean|bool|timestamptz|timestamp|bytea|date|numeric|bigserial|serial)\\b';
for (const x of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x) && Number(x.slice(0, 3)) >= 204) : []) {
  const bruto = fs.readFileSync(path.join('sql', x), 'utf8'), t = bruto.replace(/--[^\n]*/g, '');
  const colunas = [];
  for (const m of t.matchAll(ADD_NOME)) colunas.push([m[1], m[2]]);
  for (const bloco of t.matchAll(/CREATE\s+(?:UNLOGGED\s+)?TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?("?[^\s"(]+"?)\s*\(([\s\S]*?)\n\s*\);/gi)) {
    const tabela = bloco[1].replace(/^public\./, '');
    if (!/^[a-z][a-z0-9_]*$/.test(tabela)) erro(`sql/${x}: a tabela ${tabela} foge do padrão: português, minúsculas e "_" (regra 6, DEC-379)`);
    for (const m of bloco[2].matchAll(new RegExp('^\\s*("?[^\\s",;()]+"?)\\s+' + TIPO_COLUNA, 'gim'))) colunas.push([m[1], m[2]]);
  }
  for (const m of t.matchAll(/\bRENAME\s+(?:COLUMN\s+)?(?!TO\b)"?[a-z_][a-z0-9_]*"?\s+TO\s+("?[^\s",;()]+"?)/gi)) colunas.push([m[1], '']);
  for (const [nome, tipo] of colunas) {
    const c = nome.replace(/"/g, '');
    if (!/^[a-z][a-z0-9_]*$/.test(c)) erro(`sql/${x}: a coluna ${nome} foge do padrão: português, minúsculas e "_" (regra 6, DEC-379)`);
    else if (c === 'status' || c === 'estado') erro(`sql/${x}: a coluna "${c}" foge do padrão: a situação de um registro é "situacao" (regra 6, Q-NOM-1, DEC-378)`);
    else if (/^timestamp/i.test(tipo) && !/_em$/.test(c) && !new RegExp(`-- nomes: ${c} não é acontecimento`).test(bruto))
      erro(`sql/${x}: a coluna "${c}" é data e hora e não termina em "_em"; se não é um acontecimento, escreva no SQL "-- nomes: ${c} não é acontecimento" (regra 6, DEC-379)`);
  }
}
// As funções SECURITY DEFINER de um SQL (DEC-353; DEC-355): o SECURITY DEFINER vale antes do corpo ("... SECURITY DEFINER
// AS $$") ou depois dele ("AS $$ ... $$ SECURITY DEFINER;"); o corpo (entre as marcas $tag$) não conta, para um texto
// dentro dele não confundir. Também o ALTER FUNCTION ... SECURITY DEFINER.
function funcoesDefiner(t) {
  const nomes = new Set();
  for (const m of t.matchAll(/CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+([a-z_][a-z0-9_.]*)\s*\(/gi)) {
    const resto = t.slice(m.index + m[0].length);
    const abre = resto.match(/\$([a-z0-9_]*)\$/i);   // a marca pode ter dígito ($f1$)
    let fora;
    if (!abre || resto.indexOf(';') < abre.index) fora = resto.slice(0, resto.indexOf(';') < 0 ? resto.length : resto.indexOf(';'));
    else {
      const depois = resto.slice(abre.index + abre[0].length), fecha = depois.indexOf(abre[0]);
      const cauda = fecha < 0 ? '' : depois.slice(fecha + abre[0].length);
      fora = resto.slice(0, abre.index) + ' ' + cauda.slice(0, cauda.indexOf(';') < 0 ? cauda.length : cauda.indexOf(';'));
    }
    if (/\bSECURITY\s+DEFINER\b/i.test(fora)) nomes.add(m[1]);
  }
  for (const m of t.matchAll(/ALTER\s+FUNCTION\s+([a-z_][a-z0-9_.]*)\b[^;]*\bSECURITY\s+DEFINER\b/gi)) nomes.add(m[1]);
  return nomes;
}
// O aviso à Maria de quem parou no meio do cadastro (sql/191, DEC-348) só liga: o SQL só tem UPDATE na central_config das
// chaves maria_eventos e retomada_maria_conectar, sem tocar na config_segredos, nem criar, apagar ou inserir nada; e o item
// 7.37 do mapa não volta a dizer que nada sai antes da chave do Jean (J-87).
{
  const f191 = fs.existsSync('sql') ? fs.readdirSync('sql').find(x => /^191_/.test(x)) : null;
  if (f191) {
    const t = fs.readFileSync(path.join('sql', f191), 'utf8').replace(/--[^\n]*/g, '').replace(/^SET LOCAL [^;]*;/gm, '').replace(/CREATE OR REPLACE FUNCTION rx_maria_gatilho_cliente\(\)[\s\S]*?END \$\$;/, ''); // o teto de 3 do pago parado é a única função (DEC-348)
    const cmds = t.split(/;[ \t]*(?:\n|$)/).map(c => c.trim()).filter(Boolean);
    for (const c of cmds) {
      if (!/^UPDATE central_config\b/i.test(c)) erro(`sql/${f191}: só liga: cada comando é um UPDATE da central_config (DEC-348)`);
      else if (!/WHERE\s+chave\s*=\s*'(maria_eventos|retomada_maria_conectar)'/i.test(c)) erro(`sql/${f191}: o UPDATE só mexe nas chaves maria_eventos e retomada_maria_conectar (DEC-348)`);
    }
    if (/config_segredos/i.test(t)) erro(`sql/${f191}: nada de config_segredos: o SQL só liga as chaves (DEC-348)`);
  }
  const fn = 'docs/mapa/funcionalidades.md';
  if (f191 && fs.existsSync(fn)) {
    const l = fs.readFileSync(fn, 'utf8').split('\n').find(x => x.startsWith('| 7.37 |')) || '';
    if (/J-87|nada sai antes/.test(l)) erro(`${fn}: o item 7.37 ainda diz que nada sai antes da chave do Jean (J-87); acerte para o estado de depois do Merge (DEC-348)`);
    if (!/sql\/191/.test(l)) erro(`${fn}: o item 7.37 precisa citar o sql/191 (o onboarding.parado ligado, DEC-348)`);
  }
}
// E-mails no visual da P12 (onda 6, DEC-156, entrega 5): todo e-mail montado num workflow (o nó que abre a moldura
// <div style="font-family…">) e a moldura do banco (rx_email_moldura e rx_email_visual, sql/064) têm 600 px, fonte do
// sistema, o logo em PNG e só as cores da lista; sem fonte de fora, SVG, sombra nem degradê.
{
  const CORES_EMAIL = ['#FFFFFF', '#15191C', '#4A545A', '#E3E7E8', '#848E93', '#0A5148', '#F7F8F8', '#E7F1EF', '#17653F', '#EAF5EE',
    '#7A4A00', '#FDF4E3', '#962318', '#FCEDEB', '#B42318'];
  const conferirEmail = (onde, h) => {
    if (!h.includes('max-width:600px')) erro(`${onde}: o e-mail precisa de 600 px de largura (P12, onda 6)`);
    if (!h.includes('font-family:Arial,Helvetica,sans-serif') || /-apple-system|@import|fonts\.googleapis|<link /.test(h)) erro(`${onde}: o e-mail usa só a fonte do sistema (Arial ou Helvetica), sem fonte de fora`);
    if (!h.includes('https://rxsync.com.br/assets/email/rxsync-email.png')) erro(`${onde}: o e-mail começa com o logo em PNG (assets/email/rxsync-email.png)`);
    if (/<svg|box-shadow|gradient/i.test(h)) erro(`${onde}: e-mail sem SVG, sombra nem degradê`);
    const fora = [...new Set((h.match(/#[0-9a-fA-F]{6}\b|(?:color|background):#[0-9a-fA-F]{3}\b(?![0-9a-fA-F])/g) || []).map(c => c.replace(/^\w+:/, '').toUpperCase()))].filter(c => !CORES_EMAIL.includes(c));
    if (fora.length) erro(`${onde}: cor fora da lista da P12 no e-mail: ${fora.join(', ')}`);
  };
  for (const { f, w } of lidos)
    for (const n of w.nodes) {
      const s = JSON.stringify(n.parameters || {});
      if (s.includes('<div style=\\"font-family')) conferirEmail(`${f}: "${n.name}"`, s.replace(/\\"/g, '"'));
    }
  const moldura = ultimaFuncao('rx_email_moldura') + ultimaFuncao('rx_email_visual');
  if (!moldura) erro('sql/: falta a rx_email_moldura (a moldura dos e-mails do banco, sql/064)');
  else conferirEmail('sql/ (rx_email_moldura)', moldura.replace(/'#\(?[0-9a-fA-F|]+\)?\\M'|'font-family:-apple-system[^']*'/g, ''));   // sem as cores e a fonte velhas que ela troca
  for (const nome of ['rx_central_email', 'rx_painel_email'])
    if (!/rx_email_moldura\(/.test(ultimaFuncao(nome))) erro(`sql/: a última ${nome} precisa usar a rx_email_moldura (P12, sql/064)`);
}
// #219: todo caminho escrito ("Conta › WhatsApp da clínica") nos workflows (e-mails, respostas, avisos, as instruções das
// assistentes) e na última versão de cada função do banco é um caminho de toque que existe no painel ou na Central. A
// lista é a do rxsync-website (lá, scripts/dados/caminhos_validos.json, gravada pelo scripts/testes/painel_alcance.mjs --gravar), copiada aqui; o
// caminhos_conferir.mjs é igual nos dois repositórios. Mudou um caminho no painel: grave a lista lá e copie para cá.
{
  const { arvoreDosCaminhos, caminhosQuebrados } = await import('./caminhos_conferir.mjs');
  const v = JSON.parse(fs.readFileSync('scripts/caminhos_validos.json', 'utf8'));
  const raiz = arvoreDosCaminhos(v.painel, v.central, v.botoes);
  const avisar = (onde, txt) => { for (const q of caminhosQuebrados(txt, raiz)) erro(`${onde}: o caminho "${q.caminho}" não existe como toque (${q.onde.startsWith('"') ? q.onde + ' não é um botão daquela tela' : '"' + q.onde + '" não está ali'}). Corrija o texto (lista: scripts/caminhos_validos.json, cópia do rxsync)`); };
  for (const f of fs.readdirSync('n8n').filter(x => x.endsWith('.json'))) avisar('n8n/' + f, JSON.parse(fs.readFileSync(path.join('n8n', f), 'utf8')).nodes.map(n => JSON.stringify(n.parameters)).join('\n').replace(/\\n/g, '\n'));
  // A última versão de cada função: do "CREATE … FUNCTION nome(" até o próximo comando no começo da linha.
  // Os tipos dos parâmetros, para comparar o CREATE com o DROP ("p text, d jsonb DEFAULT '{}'" e "text, jsonb" dão "text,jsonb").
  const tiposDe = (args, comNome) => args.split(',').map(a => a.replace(/\s+DEFAULT[\s\S]*$/i, '').trim().split(/\s+/)).filter(p => p[0])
    .map(p => (comNome && p.length > 1 ? p.slice(1) : p).join(' ').toLowerCase().replace(/^(in|out|inout)\s+/, '')).join(',');
  const ultimas = new Map();
  for (const x of fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort()) {
    const t = fs.readFileSync(path.join('sql', x), 'utf8');
    for (const m of t.matchAll(/^CREATE (?:OR REPLACE )?FUNCTION\s+(?:public\.)?(\w+)\s*\(/gim)) {
      const resto = t.slice(m.index + m[0].length), fim = resto.search(/\n(CREATE|DROP|COMMENT|ALTER|INSERT|UPDATE|DELETE|SELECT|DO|GRANT|REVOKE|WITH)\b/);
      ultimas.set(m[1], { x, tipos: tiposDe(resto.slice(0, resto.indexOf(')')), true), corpo: fim < 0 ? resto : resto.slice(0, fim) });
    }
    // Função apagada por um SQL mais novo com a mesma assinatura (ex.: as rx_demonstracao_* no sql/102, DEC-214) não está
    // mais em vigor; apagar só uma assinatura antiga (ex.: as do token no sql/101) não tira a versão em vigor.
    for (const m of t.matchAll(/^DROP FUNCTION\s+(?:IF EXISTS\s+)?(?:public\.)?(\w+)\s*\(([^)]*)\)/gim))
      if (ultimas.has(m[1]) && ultimas.get(m[1]).tipos === tiposDe(m[2], false)) ultimas.delete(m[1]);
  }
  for (const [nome, u] of ultimas) if (u.corpo.includes('›')) avisar(`sql/${u.x} (${nome}, a versão em vigor)`, u.corpo.split('\n').filter(l => !/^\s*--/.test(l)).join('\n'));
  // Revisão completa (#219, DEC-208): os documentos atuais (o mapa, o registro da LGPD, o roteiro de testes do Jean, o README e o CLAUDE.md) também
  // são conferidos. Os históricos (decisões, plano do front e planos) guardam os caminhos da época: cada
  // um leva a marca "caminhos-antigos: começo" no alto e fica de fora.
  const md = pasta => (fs.existsSync(pasta) ? fs.readdirSync(pasta, { recursive: true }).map(String).filter(x => x.endsWith('.md')).map(x => path.join(pasta, x)) : []);
  for (const f of [...md('docs/mapa'), ...md('docs/lgpd'), ...md('docs/testes'), 'README.md', 'CLAUDE.md'].filter(f => fs.existsSync(f))) avisar(f, fs.readFileSync(f, 'utf8'));
  for (const f of ['docs/decisoes.md', 'docs/front/plano.md', ...md('docs/planos')].filter(f => fs.existsSync(f)))
    if (!fs.readFileSync(f, 'utf8').split('\n').slice(0, 12).some(l => l.includes('caminhos-antigos: começo'))) erro(`${f}: documento histórico sem a marca "caminhos-antigos: começo" no alto (os caminhos dele são os da época e não são conferidos, DEC-208)`);
  // A descrição do PR (no GitHub): os caminhos que o PR passa ao Jean também existem como toque.
  const evPr = process.env.GITHUB_EVENT_PATH && fs.existsSync(process.env.GITHUB_EVENT_PATH) ? JSON.parse(fs.readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8')).pull_request : null;
  if (evPr) avisar('descrição do PR', String(evPr.title || '') + '\n' + String(evPr.body || ''));
  // As listas das assistentes (DEC-207 e DEC-209): os lugares das instruções do 13 e da rx_central_ia_prompt (06), o nó
  // "Conferir caminhos da resposta" dos dois e os ajustes do "Validar ação" do 13 são gerados da lista dos caminhos e
  // do scripts/ajustes_assistente.json. Diferente = alguém mudou à mão ou esqueceu de gerar (node scripts/ia_listas.mjs --gravar).
  const ia = await import('./ia_listas.mjs');
  for (const d of ia.aplicar(false)) erro(`${d}. Rode: node scripts/ia_listas.mjs --gravar`);
  // A regra única do "de/da/do" antes do nome da clínica (DEC-500): os casos, as cópias nos nós e nenhum texto por fora.
  for (const d of (await import('./de_clinica.mjs')).aplicar(false)) erro(`${d}. A regra: scripts/de_clinica.mjs (node scripts/de_clinica.mjs --gravar)`);
  // Os ajustes do assistente de gestão: uma lista só (scripts/ajustes_assistente.json); o banco e o 24 batem com ela.
  {
    const aj = JSON.parse(fs.readFileSync('scripts/ajustes_assistente.json', 'utf8')), L = ia.listas();
    const igual = (a, b) => [...a].sort().join() === [...b].sort().join();
    const doSql = [...ultimaFuncao('rx_assistente_ajuste_fora').replace(/--[^\n]*/g, '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]);
    if (!igual(doSql, Object.keys(aj.fora))) erro('sql/: a rx_assistente_ajuste_fora não bate com o "fora" do scripts/ajustes_assistente.json (DEC-209)');
    const acoesSql = [...(ultimaFuncao('rx_assistente_ajuste_propor').match(/ALL \(ARRAY\[([\s\S]*?)\]\)/) || ['', ''])[1].matchAll(/'([a-z_]+)'/g)].map(m => m[1]);
    if (!igual(acoesSql, ['salvar', ...L.acoesOutros])) erro('sql/: as ações da rx_assistente_ajuste_propor não batem com as do scripts/ajustes_assistente.json (DEC-209)');
    const w24 = lidos.find(({ w }) => /^24 - /.test(w.name)), cod24 = n => String((w24?.w.nodes.find(x => x.name === n) || {}).parameters?.jsCode || '');
    const lista24 = nome => { try { return JSON.parse((cod24('Validar e montar').match(new RegExp('const ' + nome + ' = (\\[[^\\]]*\\]);')) || [])[1] || '[]'); } catch { return []; } };
    if (!igual(lista24('FORA_DO_ASSISTENTE'), Object.keys(aj.fora))) erro('n8n/24: o FORA_DO_ASSISTENTE do "Validar e montar" não bate com o "fora" do scripts/ajustes_assistente.json (DEC-209)');
    for (const k of L.entra) if (!lista24('EDITAVEIS').includes(k)) erro(`n8n/24: o campo "${k}" está no catálogo do painel, mas o "Validar e montar" (EDITAVEIS) não o grava`);
    const porteiro = (cod24('Porteiro').match(/if \(!\[([^\]]*)\]\.includes\(acao\)\)/) || ['', ''])[1];
    for (const a of ['salvar', ...L.acoesOutros]) if (!porteiro.includes(`'${a}'`)) erro(`n8n/24: a ação "${a}" (ajustes do assistente) não está no Porteiro`);
    if (L.entra.length + Object.keys(aj.fora).length !== v.campos.length) erro('scripts/ajustes_assistente.json: todo campo do catálogo ou entra ou está em "fora"');
  }
}
// Método de produto (docs/front/metodo.md, regra 22, P9): as frases fortes que o CFM não deixa dizer não entram em
// nenhum texto que sai daqui (respostas, e-mails, avisos). "melhor", "garante" e "100%" ficam na lista manual: aqui eles
// aparecem com sentido legítimo (a pesquisa de satisfação, 100% da franquia, width:100%).
{
  const FORTES = /nunca erra|substitui a secret[aá]ria|sem risco de bloqueio|aprovad[oa] pelo CFM|100\s*%\s*(seguro|garantid)/i;
  const arqs = [...fs.readdirSync('n8n').filter(f => f.endsWith('.json')).map(f => path.join('n8n', f)),
    ...fs.readdirSync('sql').filter(f => /^\d{3}_.*\.sql$/.test(f) && +f.slice(0, 3) >= 64).map(f => path.join('sql', f))];
  for (const f of arqs) {
    const t = fs.readFileSync(f, 'utf8').split('\n').filter(l => !/^\s*--/.test(l)).join('\n');
    const m = t.match(FORTES);
    if (m) erro(`${f}: "${m[0]}" (linguagem do CFM, P9; método de produto, regra 22): diga o que a clínica pode fazer, sem prometer`);
  }
}
// Método de produto (docs/front/metodo.md, DEC-192): PR que muda desenho de tela, textos de tela ou e-mail (os documentos
// do front e do painel, a moldura dos e-mails) precisa da seção "Fluxo e design" preenchida. Só no GitHub (onde há a
// descrição do PR) e só avisa.
{
  const ev = process.env.GITHUB_EVENT_PATH && fs.existsSync(process.env.GITHUB_EVENT_PATH) ? JSON.parse(fs.readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8')) : null;
  if (ev && ev.pull_request) {
    const { execSync } = await import('node:child_process');
    let mudados = [];
    try { execSync(`git fetch -q --depth=200 origin ${ev.pull_request.base.ref}`, { stdio: 'ignore', timeout: 60000 });
      mudados = execSync(`git diff --name-only origin/${ev.pull_request.base.ref}...HEAD`, { stdio: ['ignore', 'pipe', 'ignore'] }).toString().split('\n').filter(Boolean); } catch { /* sem histórico */ }
    const telas = mudados.filter(f => /^docs\/front\/(?!metodo\.md)|^docs\/mapa\/(painel-novo|central-design)\.md$/.test(f)
      || (/^sql\/\d{3}_/.test(f) && /rx_email_moldura|rx_central_email\(|rx_painel_email\(/.test(fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '')));
    const secao = ((ev.pull_request.body || '').split(/^##\s+Fluxo e design\s*$/m)[1] || '').split(/^##\s/m)[0];
    if (telas.length && !(/\[x\]/i.test(secao) || /não muda (nenhuma )?tela/i.test(secao)))
      console.log(`::warning title=Método de produto::este PR muda desenho de tela, texto de tela ou e-mail (${telas.slice(0, 5).join(', ')}) e a seção "Fluxo e design" do modelo de PR não está preenchida (marque os itens ou escreva "Não muda tela").`);
  }
}
// O n8n mudou de endereço na Fase 4 (PR 5, plano 3.4), trocado em tudo, sem redirecionar: o endereço antigo só fica
// nos arquivos históricos (decisões, auditorias, planos e o sql/031, já aplicado).
{
  let arquivos = [];
  // -z: os nomes com acento vêm como são (sem -z, o git os põe entre aspas e o arquivo não seria lido).
  try { arquivos = execFileSync('git', ['ls-files', '-z'], { encoding: 'utf8' }).split('\0').filter(Boolean); } catch { arquivos = []; }
  const FORA = new Set(['scripts/verificar.mjs']);
  for (const f of arquivos) {
    if (FORA.has(f) || !fs.existsSync(f) || fs.statSync(f).size > 5e6) continue;
    const t = fs.readFileSync(f, 'utf8');
    if (/^docs\/(decisoes\.md|auditorias\/|planos\/)/.test(f) || f === 'sql/031_prospeccao_base.sql') continue;
    // Os domínios antigos do Chatwoot (app.) e da Evolution (api.) saíram de tudo na Fase 4 (DEC-236); o sql/ já aplicado
    // nunca é editado e os dois cenários _antigo do 10 conferem que ele o recusa.
    if (!/^sql\//.test(f) && !['scripts/cenarios/10_anexo_audio_chatwoot_antigo.json', 'scripts/cenarios/10_anexo_documento_chatwoot_antigo.json'].includes(f) && /\b(app|api)\.rxsync\.com\.br/.test(t))
      erro(`${f}: cita o domínio antigo (app.rxsync.com.br ou api.rxsync.com.br); use o endereço automático do Chatwoot ou da Evolution (Fase 4, DEC-236)`);
    if (/rxsync-n8n-e38038-187-127-49-110/.test(t)) erro(`${f}: cita o endereço antigo do n8n (rxsync-n8n-e38038-…); use https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io (Fase 4, plano 3.4)`);
  }
}
// O conhecimento da Maria (maria/conhecimento.md e maria/perguntas.json, ADR 0014, DEC-258): as mesmas regras que a
// Maria confere quando recebe e as deste negócio (CFM, revisão em até 6 meses, alto risco só com "travado", perguntas).
{
  const mc = await import('./maria_conhecimento.mjs'); const r = mc.conferir();
  for (const a of r.avisos) console.log(`::warning title=Conhecimento da Maria::${a}`);
  for (const e of r.erros) erro(e);
  if (mc.enderecoDoSql() !== mc.N8N_DA_MARIA) erro(`scripts/maria_conhecimento.mjs: o N8N_DA_MARIA não é o endereço que o sql/ mais novo grava na maria_url (${mc.enderecoDoSql()}); os dois mudam juntos (DEC-529)`);
  // A publicação na Maria pede a prova do GitHub (DEC-527).
  if (!/^\s*id-token:\s*write\b/m.test(fs.readFileSync('.github/workflows/maria.yml', 'utf8'))) erro('.github/workflows/maria.yml: falta "id-token: write" (a prova do GitHub para a Maria, DEC-527)');
}
// O mini teste do site (40) não afirma integração que não existe nem a API oficial (DEC-439).
(await import('./mini_teste_trava.mjs')).conferir().forEach(e => erro(e));
// O trecho do Compose da cópia do banco é o copia.sh de agora (DEC-512).
{
  const cc = await import('./copia_compose.mjs');
  if (fs.readFileSync(cc.DESTINO, 'utf8') !== cc.trecho(fs.readFileSync('instalacao/copia.sh', 'utf8'))) erro(`${cc.DESTINO} não bate com o instalacao/copia.sh. Rode: node scripts/copia_compose.mjs --gravar`);
}
// O índice das decisões vigentes (ADR 0017, item 9, DEC-308): gerado da tabela "Índice" do docs/decisoes.md. Na máquina,
// o verificar grava o índice; na CI (GITHUB_ACTIONS), só confere, e o arquivo diferente do gerado é erro.
{
  const di = await import('./decisoes_indice.mjs');
  for (const d of di.aplicar(!process.env.GITHUB_ACTIONS)) erro(`${d}. Rode: node scripts/decisoes_indice.mjs e faça o commit do índice (também resolve um conflito de Merge nele)`);
}
console.log(erros ? `${erros} problema(s).` : `Tudo certo (${nomes.size} workflows).`);
process.exit(erros ? 1 : 0);
