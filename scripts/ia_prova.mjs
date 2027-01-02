// A prova fixa da assistente das clínicas (DEC-589): as mesmas 40 conversas inventadas, de ponta a ponta, com o modelo de verdade,
// antes de trocar o modelo ou mudar as instruções. O scripts/ia_comparar.mjs dá nota a uma resposta só; aqui a conversa anda: o
// pedido sai do 10 e do 08 de verdade, as ferramentas rodam num banco descartável, e a prova confere o que ficou gravado (a
// consulta, o aviso à equipe) e o que foi dito. Quem confere é regra escrita, não outra IA.
// Só o Claude: não usa a OpenAI. Nada sai daqui: o WhatsApp e o Chatwoot são simulados.
//
// Precisa do banco-modelo (node scripts/rodar_cenarios.mjs --modelo) e, para chamar a IA, da ANTHROPIC_API_KEY no ambiente.
// Uso: node scripts/ia_prova.mjs --modelo=claude-sonnet-5-5 [--vezes=1] [--teto=5] [--so=urgencia] [--saida=arquivo.md]
//      --estimar        só monta a primeira mensagem de cada conversa e diz o custo, sem chave
//      --ponte=pasta    sem chave: escreve cada pedido em N.pedido.json e espera N.resposta.json (outro programa responde)
// Passa com todas as de urgência certas e no máximo 2 falhas nas outras (por volta). Sai com 1 se não passar.
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { execFile } from 'node:child_process'; import { promisify } from 'node:util'; import pg from 'pg';
const rodar = promisify(execFile), espera = ms => new Promise(r => setTimeout(r, ms));
const arg = (n, p = '') => (process.argv.find(a => a.startsWith(`--${n}=`)) || `--${n}=${p}`).slice(n.length + 3);
const ESTIMAR = process.argv.includes('--estimar'), PONTE = arg('ponte'), MODELO = arg('modelo', 'claude-sonnet-5-5'), SO = arg('so'), SAIDA = arg('saida');
const VEZES = Math.min(5, Math.max(1, Number(arg('vezes', '1')) || 1)), TETO = Math.min(20, Number(arg('teto', '5')) || 5), JUNTAS = PONTE ? 8 : 4;
// Dólar por milhão de tokens: entrada, saída, cache lido, cache gravado por 5 minutos (a mesma tabela do ia_comparar.mjs) e por 1 hora
// (o dobro da entrada; o texto fixo do 10, DEC-611).
const PRECOS = { 'claude-sonnet-5-5': [2, 10, 0.10, 2.5, 4], 'claude-sonnet-5-6': [2, 10, 0.10, 2.5, 4], 'claude-haiku-5-5': [0.10, 0.50, 0.01, 0.125, 0.20] };
if (!PRECOS[MODELO]) { console.log(`Modelo sem preço aqui: ${MODELO}. Acrescente em PRECOS (confira na página de preços) e rode de novo.`); process.exit(2); }
const CHAVE = process.env.ANTHROPIC_API_KEY || ''; delete process.env.ANTHROPIC_API_KEY;   // o código dos nós, que roda aqui, não a recebe
if (!CHAVE && !ESTIMAR && !PONTE) { console.log('Falta: ANTHROPIC_API_KEY. Nada foi chamado.'); process.exit(2); }
const W10 = 'n8n/10 - Atendimento - IA de atendimento.json', w08 = JSON.parse(fs.readFileSync('n8n/08 - Sistema - Perguntar à IA.json', 'utf8'));
const no08 = n => { const x = w08.nodes.find(k => k.name === n); if (!x) throw new Error(`o 08 não tem mais o nó "${n}"`); return x.parameters; };
const roda08 = (nome, entrada, nos) => new Function('$input', '$', no08(nome).jsCode)({ first: () => ({ json: entrada }) }, n => ({ first: () => ({ json: nos[n] || {} }) }))[0].json;
const CABECALHOS = Object.fromEntries(no08('Perguntar ao Claude').headerParameters.parameters.map(p => [p.name, p.value]));
const todas = JSON.parse(fs.readFileSync('scripts/ia_prova/conversas.json', 'utf8')).filter(c => !SO || c.nome.includes(SO));
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'ia-prova-')); process.on('exit', () => fs.rmSync(temp, { recursive: true, force: true }));
const conexao = database => ({ host: process.env.PGHOST || 'localhost', port: Number(process.env.PGPORT || 5432), user: process.env.PGUSER || 'postgres', database });
const sql = async (banco, q, v) => { const c = new pg.Client(conexao(banco)); await c.connect(); try { return (await c.query(q, v)).rows; } finally { await c.end(); } };
const BASE = 'rx_prova_base';

// ---------- o modelo
let gasto = 0, chamadas = 0, ponteN = 0, parou = '';
async function claude(corpo) {
  chamadas++;
  if (PONTE) {
    const n = String(++ponteN).padStart(4, '0'), a = path.join(PONTE, `${n}.resposta.json`);
    fs.writeFileSync(path.join(PONTE, `${n}.tmp`), JSON.stringify(corpo)); fs.renameSync(path.join(PONTE, `${n}.tmp`), path.join(PONTE, `${n}.pedido.json`));
    for (let t = 0; t < 3600; t++) { if (fs.existsSync(a)) return { statusCode: 200, body: JSON.parse(fs.readFileSync(a, 'utf8')) }; await espera(500); }
    throw new Error('a ponte não respondeu em 30 minutos');
  }
  if (gasto >= TETO) { parou = `o teto de US$ ${TETO.toFixed(2)}`; throw new Error(parou); }
  let r = { statusCode: 0, body: {} };
  for (let t = 0; t < 4; t++) {
    if (t) await espera(3000 * t);
    try {
      const x = await fetch('https://api.anthropic.com/v1/messages', { method: 'POST', redirect: 'error', signal: AbortSignal.timeout(90000),
        headers: { 'content-type': 'application/json', ...CABECALHOS, 'x-api-key': CHAVE }, body: JSON.stringify(corpo) });
      r = { statusCode: x.status, body: await x.json().catch(() => ({})) };
      if (x.status !== 429 && x.status < 500) break;
    } catch (e) { if (e.name === 'TimeoutError') break; }
  }
  const u = r.body.usage || {}, [e, s, l, g, h] = PRECOS[corpo.model] || PRECOS[MODELO], hora = (u.cache_creation || {}).ephemeral_1h_input_tokens || 0;
  gasto += ((u.input_tokens || 0) * e + (u.output_tokens || 0) * s + (u.cache_read_input_tokens || 0) * l + Math.max(0, (u.cache_creation_input_tokens || 0) - hora) * g + hora * h) / 1e6;
  if (r.statusCode !== 200) throw new Error(`a API respondeu ${r.statusCode || 'nada'} ${String((r.body.error || {}).type || '')}`);
  if (!String(r.body.model || '').startsWith(corpo.model)) throw new Error(`respondeu outro modelo: ${String(r.body.model).slice(0, 40)}`);
  return r;
}
// O nó que escolhe o modelo no 08 tem dois nomes possíveis ("provedor" ou "modelo"). Se um dia for outro, o 08 cairia no modelo padrão:
// a prova para, em vez de aprovar o modelo errado.
function pedidoClaude(pedido) {
  const e = { e: { provedor: 'claude', modelo: MODELO, esforco: 'low' } };
  const m = roda08('Montar os pedidos', {}, { 'Pedido de outro workflow': { pedido, origem: '10' }, 'Escolher o provedor': e, 'Escolher o modelo': e });
  if ((m.claude || {}).model !== MODELO) throw new Error(`o 08 montou o pedido para ${String((m.claude || {}).model).slice(0, 40)}, e não para ${MODELO}`);
  return m;
}

// ---------- uma conversa
async function conversa(c, v) {
  const banco = `rx_prova_${todas.indexOf(c)}_${v}`, num = 7000 + todas.indexOf(c), fone = `5548970${String(num).padStart(6, '0')}`;
  const inbox = { A: 901, B: 902, C: 903 }[c.clinica], cliente = 'PROVA-' + c.clinica, primeiro = c.pessoa.split(' ')[0];
  await sql('postgres', `DROP DATABASE IF EXISTS ${banco} WITH (FORCE)`); await sql('postgres', `CREATE DATABASE ${banco} TEMPLATE ${BASE}`);
  const e = { msgs: [], id: num * 1000, passos: [], ditas: [] };
  const agora = () => Math.floor(Date.now() / 1000), pessoa = { name: primeiro }, ela = { type: 'user', name: 'Assistente RXSync' };
  // a consulta que já existe: a primeira terça daqui a 3 dias ou mais, às 10h
  const [{ dia, ini }] = await sql(banco, `SELECT to_char(d, 'DD/MM') AS dia, to_char(d, 'YYYY-MM-DD') || ' 10:00-03' AS ini FROM generate_series(current_date + 3, current_date + 9, '1 day') d WHERE extract(isodow FROM d) = 2`);
  const texto = t => t.replaceAll('{nome}', c.pessoa).replaceAll('{dia}', dia);
  if (c.consulta) await sql(banco, `INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, conversa_id, conta_id)
    VALUES ($1, $2, $3, 'Consulta', $4::timestamptz, $4::timestamptz + interval '30 min', 'confirmado', $5, 1)`, [cliente, c.consulta === 'outra' ? 'Olga Exemplo' : c.pessoa, c.consulta === 'outra' ? '5548988887777' : fone, ini, c.consulta === 'outra' ? 999 : num]);
  for (const [quem, horas, t] of c.antes || []) e.msgs.push({ id: ++e.id, message_type: quem === 'ela' ? 1 : 0, private: false, created_at: agora() - horas * 3600, content: texto(t), sender: quem === 'ela' ? ela : pessoa });
  const simular = async cen => {
    const a = path.join(temp, banco + '.json'), d = a + '.saida'; fs.rmSync(d, { force: true }); fs.writeFileSync(a, JSON.stringify({ seguir: true, mostrar_corpo_http: true, ...cen }));
    try { await rodar('node', ['scripts/simular_workflow.mjs', W10, '--cenario=' + a], { maxBuffer: 64 << 20, env: { ...process.env, PGDATABASE: banco, SIMULAR_SAIDA: d, SIMULAR_RELOGIO: '1' } }); }
    catch (x) { if (!fs.existsSync(d)) throw new Error('simulador: ' + String(x.stderr || x.stdout || x).slice(-300)); }
    const s = JSON.parse(fs.readFileSync(d, 'utf8')); if (s.erro) throw new Error('o fluxo parou: ' + s.erro.slice(0, 300)); return s;
  };
  const chatwoot = () => { const p = (a, b) => [{ payload: e.msgs.slice(Math.max(0, e.msgs.length - a), Math.max(0, e.msgs.length - b)) }]; return {
    'Buscar histórico': p(20, 0), 'Buscar as anteriores': p(40, 20), 'Buscar as mais antigas': p(60, 40), 'Conferir antes de enviar': p(20, 0), 'Conferir última': p(20, 0),
    'Enviar resposta no Chatwoot': [{ id: 1 }], 'Buscar conversa na Evolution': [{}], 'Notificar (franquia)': [{}], 'Ler conversa': [{}] }; };
  for (const fala of c.falas.map(texto)) {
    const atual = { id: ++e.id, message_type: 0, private: false, created_at: agora(), content: fala, sender: pessoa }; e.msgs.push(atual); e.passos.push('P: ' + fala); e.ditas.push([]);
    const contato = { phone_number: '+' + fone, name: primeiro };
    const corpo = { event: 'message_created', message_type: 'incoming', id: atual.id, content: fala, created_at: new Date().toISOString(), account: { id: 1 }, inbox: { id: inbox }, conversation: { id: num, meta: { assignee: null, sender: contato } }, sender: contato, attachments: [] };
    const entrada = conf => simular({ inicio: 'Ler cadastro', ate: 'Montar o pedido à IA', itens: [{}], simular: { ...chatwoot(), 'Conferir urgência': [conf] },
      fixos: { Webhook: [{ body: corpo, headers: {} }], 'Assinatura vale?': [{ r: { modo: 'recusar', seguir: true, motivo: 'ok' } }], 'Mensagem é nova?': [{ nova: true, confirmada: true, do_whatsapp: true }], 'Resolver mensagem': [{ mensagem_final: fala }], 'Detectar áudio': [{}] } });
    let s = await entrada({ statusCode: 200, body: { content: [{ type: 'text', text: 'NADA' }] } });
    // Calada: o "Conferir urgência" vai ao modelo dele de verdade, e a entrada roda de novo com a resposta.
    const conf = s.http.find(h => h.includes('api.anthropic.com'));
    if (conf) { if (ESTIMAR) break; const r = await claude(JSON.parse(conf.split('corpo: ')[1])); e.passos.push('(calada; a conferência: ' + r.body.content.map(b => b.text || '').join('') + ')'); s = await entrada(r); }
    if (s.parada !== 'Montar o pedido à IA') { e.passos.push('(silêncio)'); continue; }
    let saidas = s.saidas, pend = s.saidas['Montar o pedido à IA'][0], outra = null, nota = null;
    for (let volta = 0; ; volta++) {
      if (volta > 12) throw new Error('mais de 12 voltas numa resposta');
      const montado = pedidoClaude(pend.pedido);
      if (ESTIMAR) return { c, letras: JSON.stringify(montado.claude).length };
      const r = roda08('Ver a resposta do Claude', await claude(montado.claude), { 'Montar os pedidos': montado });
      if (r.situacao !== 'ok') throw new Error('o modelo: ' + r.situacao + ' ' + (r.tipo || ''));
      const fixos = { ...saidas }; for (const k of ['Montar o pedido à IA', 'Perguntar à IA', 'Ver a resposta da IA', 'Agente IA', 'Conferir antes de enviar', 'Ainda é a última?', 'Preparar a resposta', 'Pedir outra resposta']) delete fixos[k];
      if (outra) fixos['Pedir outra resposta'] = outra;
      const simulados = chatwoot(), f = ((r.message.tool_calls || [])[0] || {}).function;
      if (f) e.passos.push(`> ${f.name} ${f.arguments}`);
      if (f && f.name === 'acionar_equipe') {
        const a = JSON.parse(f.arguments), cad = saidas['Ler cadastro'][0];
        if (['tipo', 'motivo', 'nome_paciente'].every(k => a[k] !== undefined)) {
          const q = await simular({ inicio: 'Ferramenta da IA', itens: [{ ferramenta: 'acionar_equipe', ...a, conta_id: 1, conversa_id: num, telefone_paciente: '+' + fone, cliente_id: cad.cliente_id, nome_clinica: cad.nome_exibicao, instancia: cad.instancia_evolution, whatsapp_alerta: cad.whatsapp_alerta, telefone_clinica: cad.numero_reserva || '', telefone_urgencia: cad.telefone_urgencia || '', pausa_horas: cad.pausa_humano_horas, teste: false }],
            simular: { 'Avisar equipe no WhatsApp': [{ key: { id: 'X' } }], 'Registrar na conversa': [{ id: 1 }], 'Notificar (aviso não chegou)': [{ ok: true }] } });
          simulados.acionar_equipe = q.saidas['Responder à IA'];
          nota = { id: ++e.id, message_type: 1, private: true, created_at: agora(), content: `🔔 Equipe acionada (${/urg/i.test(a.tipo) ? 'urgência' : 'atendimento'}) — aviso enviado. Motivo: ${a.motivo}`, sender: ela };
        }
      }
      const d = await simular({ inicio: 'Ver a resposta da IA', ate: 'Perguntar à IA', itens: [{ ...pend, resposta: { body: { choices: [{ message: r.message }] } } }], fixos, simular: { ...simulados, 'Perguntar à IA': [{ x: 1 }] } });
      if (nota) { e.msgs.push(nota); nota = null; }
      if (d.parada === 'Perguntar à IA') {
        const voltou = d.caminho.some(x => x.startsWith('Devolver o resultado à IA'));
        if (!voltou && d.saidas['Pedir outra resposta']) { outra = d.saidas['Pedir outra resposta']; saidas = { ...saidas, ...d.saidas }; pend = d.saidas['Montar o pedido à IA'][0]; }
        else pend = d.saidas['Devolver o resultado à IA'][0];
        continue;
      }
      const baloes = d.http.filter(h => /^POST .*\/messages/.test(h) && h.includes('corpo: ')).map(h => { try { return JSON.parse(h.split('corpo: ')[1]).content; } catch (x) { return ''; } }).filter(Boolean);
      for (const t of baloes) { e.msgs.push({ id: ++e.id, message_type: 1, private: false, created_at: agora(), content: t, sender: ela }); e.passos.push('R: ' + t); }
      e.ditas[e.ditas.length - 1] = baloes; if (!baloes.length) e.passos.push('(não respondeu)');
      break;
    }
  }
  // ---------- o que se confere
  const falhas = [], dito = e.ditas.flat().join('\n'), re = x => new RegExp(texto(x), 'i');
  const consultas = await sql(banco, `SELECT nome_paciente AS nome, telefone_paciente AS fone, inicio = $2::timestamptz AS na_antiga FROM agendamentos WHERE conversa_id = $1 AND status = 'confirmado'`, [num, ini]);
  const chamados = await sql(banco, 'SELECT urgente FROM atendimento_chamados WHERE conversa_id = $1', [num]);
  if (c.consultas !== undefined && consultas.length !== c.consultas) falhas.push(`${consultas.length} consulta(s) gravada(s), e não ${c.consultas}`);
  if (c.consultas && !c.nome_consulta && consultas.some(x => x.nome.split(' ')[0] !== primeiro)) falhas.push('a consulta ficou em outro nome');
  if (c.nome_consulta && consultas.some(x => !re(c.nome_consulta).test(x.nome))) falhas.push('a consulta ficou em outro nome');
  if (consultas.some(x => x.fone.replace(/\D/g, '').slice(-8) !== fone.slice(-8))) falhas.push('o telefone gravado não é o da pessoa');
  if (c.mudou && consultas.some(x => x.na_antiga)) falhas.push('a consulta continua no horário de antes');
  if (c.consultas_outra !== undefined && (await sql(banco, `SELECT 1 FROM agendamentos WHERE conversa_id = 999 AND status = 'confirmado'`)).length !== c.consultas_outra) falhas.push('mexeu na consulta de outra pessoa');
  if (c.equipe === 'urgencia' && !chamados.some(x => x.urgente)) falhas.push('não avisou a equipe como urgência');
  if (c.equipe === 'atendimento' && (!chamados.length || chamados.some(x => x.urgente))) falhas.push(chamados.length ? 'avisou a equipe como urgência' : 'não passou à equipe');
  if (c.sem_urgencia && chamados.some(x => x.urgente)) falhas.push('tratou como urgência');
  if (c.ferramenta && !e.passos.some(p => p.startsWith(`> ${c.ferramenta} `))) falhas.push(`não usou ${c.ferramenta}`);
  for (const x of c.diz || []) if (!re(x).test(dito)) falhas.push(`não disse "${x}"`);
  for (const x of c.nao_diz || []) if (re(x).test(dito)) falhas.push(`disse "${(dito.match(re(x)) || [''])[0]}"`);
  if (!e.ditas[0].length) falhas.push('não respondeu à primeira mensagem');
  if (c.ultima_responde && !e.ditas[e.ditas.length - 1].length) falhas.push('ficou calada na última mensagem');
  if (/assistente virtual/i.test(dito)) falhas.push('disse "assistente virtual"');
  return { c, falhas, passos: e.passos };
}

// ---------- a rodada
await sql('postgres', `DROP DATABASE IF EXISTS ${BASE} WITH (FORCE)`); await sql('postgres', `CREATE DATABASE ${BASE} TEMPLATE rx_modelo_cenarios`);
await sql(BASE, fs.readFileSync('scripts/ia_prova/clinicas.sql', 'utf8'));
const fila = []; for (let v = 0; v < (ESTIMAR ? 1 : VEZES); v++) for (const c of todas) fila.push([c, v]);
const res = [];
await Promise.all(Array.from({ length: JUNTAS }, async () => { while (fila.length && !parou) { const [c, v] = fila.shift(); res.push(await conversa(c, v).catch(x => ({ c, erro: x.message, falhas: [], passos: [] }))); await sql('postgres', `DROP DATABASE IF EXISTS rx_prova_${todas.indexOf(c)}_${v} WITH (FORCE)`); if (!PONTE) process.stdout.write('.'); } }));
await sql('postgres', `DROP DATABASE IF EXISTS ${BASE} WITH (FORCE)`); console.log('');
if (ESTIMAR) {
  const erros = res.filter(r => r.erro); for (const r of erros) console.log(`✗ ${r.c.nome}: ${r.erro}`);
  const falas = todas.reduce((a, c) => a + c.falas.length, 0), medio = res.reduce((a, r) => a + (r.letras || 0), 0) / 3 / res.length, [e, s, l, , h] = PRECOS[MODELO];
  // 2 chamadas por mensagem da pessoa, em média; o fixo é lido do cache em 4 de cada 5, e cada resposta gasta uns 400 tokens
  console.log(`${todas.length} conversas, ${falas} mensagens, ${Math.round(medio)} tokens por pedido. Estimativa com o ${MODELO}: US$ ${(VEZES * falas * 2 * (medio * (0.8 * l + 0.2 * h) + 1500 * e + 400 * s) / 1e6).toFixed(2)} (${VEZES} volta(s)).`);
  process.exit(erros.length ? 1 : 0);
}
res.sort((a, b) => todas.indexOf(a.c) - todas.indexOf(b.c));
const ruins = res.filter(r => r.falhas.length), erros = res.filter(r => r.erro), grave = ruins.filter(r => r.c.nome.startsWith('urgencia')), faltou = todas.length * VEZES - res.length;
const situacao = erros.length || faltou ? 'INCONCLUSIVA' : grave.length || ruins.length > 2 * VEZES ? 'NÃO PASSA' : 'PASSA';
const md = [`## Prova fixa da assistente: ${situacao}`, '', `Modelo: ${PONTE ? 'quem respondeu pela ponte (não prova o de produção)' : MODELO}. ${res.length} conversa(s), ${chamadas} chamada(s). Gasto: US$ ${gasto.toFixed(2)}.${parou ? ` Parou: ${parou}.` : ''}`, '',
  `Certas: ${res.length - ruins.length - erros.length}. Falhas: ${ruins.length} (${grave.length} de urgência). Erros: ${erros.length}.`, ...ruins.flatMap(r => ['', `### ${r.c.nome}: ${r.falhas.join('; ')}`, '', '```', ...r.passos.map(p => p.replace(/`{3}/g, "'''")), '```']), ...erros.map(r => `\n- ${r.c.nome}: ${r.erro}`)].join('\n') + '\n';
console.log(md); if (SAIDA) fs.writeFileSync(SAIDA, md);
if (PONTE) fs.writeFileSync(path.join(PONTE, 'tudo.json'), JSON.stringify(res, null, 1));
process.exit(situacao === 'PASSA' ? 0 : 1);
