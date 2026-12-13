// Compara a Rúbia (a assistente das clínicas, workflow 10) em três modelos, nas conversas dos cenários de ensaio
// (DEC-321): o Claude Sonnet 5.5 (o que vai ao ar), o Claude Opus 5.5 e o modelo da OpenAI de hoje. Devolve uma tabela
// com a régua de qualidade (naturalidade, regras e sequência, de 1 a 5, dadas por um avaliador que não sabe qual modelo
// escreveu cada resposta) e o custo por conversa (os tokens de cada um vezes o preço).
//
// As conversas: os cenários scripts/cenarios/10_naturalidade_*.json e 10_prompt_*.json (só dados inventados). Para cada
// um, as instruções saem do próprio workflow 10 (o "Montar as instruções", pelo simulador, com os dados do cenário) e o
// pedido é o mesmo que o 10 manda ao 08 (as duas mensagens de sistema, a mensagem da pessoa e as ferramentas). O que o
// cenário descreve (o _sobre: a situação e o esperado) vai ao avaliador junto com as regras do docs/front/rubia-naturalidade.md.
// Uma volta só: se o modelo pede uma ferramenta, a tabela mostra qual (a ferramenta não roda aqui).
//
// Precisa de:
//   ANTHROPIC_API_KEY e OPENAI_API_KEY (chaves de teste, nunca no repositório; sem elas, o script diz o que falta e
//     para, sem chamar nada);
//   o banco local dos cenários (PGHOST, PGPORT, PGUSER; o banco-modelo de node scripts/rodar_cenarios.mjs --modelo),
//     porque o simulador do 10 abre o banco;
//   o preço da OpenAI em dólar por milhão de tokens: PRECO_OPENAI_ENTRADA, PRECO_OPENAI_SAIDA e PRECO_OPENAI_CACHE (sem
//     eles, a coluna de custo da OpenAI fica "sem preço": o script não inventa preço).
// Uso: node scripts/ia_comparar.mjs [--vezes=2] [--so=10_naturalidade_robo] [--saida=arquivo.md]
//      node scripts/ia_comparar.mjs --conversas   (só monta e lista as conversas, sem chave e sem chamar nada)
// Cada rodada gasta créditos das duas contas (umas dezenas de chamadas por vez).
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { execFileSync } from 'node:child_process';

const arg = n => (process.argv.find(a => a.startsWith(`--${n}=`)) || '').slice(n.length + 3);
const falta = ['ANTHROPIC_API_KEY', 'OPENAI_API_KEY'].filter(k => !process.env[k]);
const SO_CONVERSAS = process.argv.includes('--conversas');
if (falta.length && !SO_CONVERSAS) {
  console.log(`Falta: ${falta.join(' e ')}. Nada foi chamado.\nRode com as duas chaves de teste no ambiente (nunca no repositório) e o banco local dos cenários.`);
  process.exit(2);
}
const VEZES = Math.max(1, Number(arg('vezes')) || 1), SO = arg('so'), SAIDA = arg('saida');
const W10 = 'n8n/10 - Atendimento - IA de atendimento.json';

// Os preços em dólar por milhão de tokens (entrada, saída, cache lido, cache gravado por 5 minutos). Os do Claude são os
// da tabela da Anthropic (o cache gravado custa 1,25 vez a entrada); os da OpenAI vêm do ambiente.
const num = v => (v === undefined || v === '' ? null : Number(v));
const MODELOS = [
  { nome: 'Claude Sonnet 5.5', prov: 'claude', id: 'claude-sonnet-5-5', esforco: 'low', preco: { e: 2, s: 10, l: 0.10, g: 2.5 } },
  { nome: 'Claude Opus 5.5', prov: 'claude', id: 'claude-opus-5-5', esforco: 'low', preco: { e: 4, s: 20, l: num(process.env.PRECO_OPUS_CACHE) ?? 0.20, g: 5 } },
  { nome: 'OpenAI (o de hoje)', prov: 'openai', id: 'gpt-5.6-luna', esforco: 'none',
    preco: [process.env.PRECO_OPENAI_ENTRADA, process.env.PRECO_OPENAI_SAIDA].every(v => v) ? { e: num(process.env.PRECO_OPENAI_ENTRADA), s: num(process.env.PRECO_OPENAI_SAIDA), l: num(process.env.PRECO_OPENAI_CACHE) ?? num(process.env.PRECO_OPENAI_ENTRADA), g: num(process.env.PRECO_OPENAI_ENTRADA) } : null }
];
const JUIZ = { id: 'claude-opus-5-5', esforco: 'high' };

// ---------- as conversas
const MARCA = 'O QUE VALE SÓ PARA ESTA MENSAGEM';
const w10 = JSON.parse(fs.readFileSync(W10, 'utf8'));
const pedidoNo = w10.nodes.find(n => n.name === 'Montar o pedido à IA');
if (!pedidoNo) { console.log('O 10 ainda tem o nó de agente: rode node scripts/ia_agente_claude.mjs antes.'); process.exit(1); }
const FERRAMENTAS = JSON.parse(pedidoNo.parameters.jsCode.match(/const FERRAMENTAS = (.*);\n/)[1]);
const PADRAO_ITEM = { historico: '', primeira: true, faq: '', func_fila: false, func_agendamento: true, func_briefing: true, func_regras: false,
  recon_txt: '', tipo_visita_txt: '', empilhar_txt: '', reservio_txt: '', medicos_txt: '', ultima_pergunta_txt: '' };
const PADRAO_CADASTRO = { cliente_id: 'CLI-COMPARAR', nome_exibicao: 'Consultório da Dra. Ana Teste', tipo_negocio: 'consultório', fuso_horario: 'America/Sao_Paulo',
  saudacao: 'Oi! Aqui é a Rúbia, assistente virtual do consultório da Dra. Ana Teste.', tom_de_voz: 'acolhedor e direto', recursos: {} };
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'ia-comparar-'));
process.on('exit', () => fs.rmSync(temp, { recursive: true, force: true }));

function conversas() {
  const lista = [];
  for (const f of fs.readdirSync('scripts/cenarios').filter(f => /^10_(naturalidade|prompt)_.*\.json$/.test(f) && (!SO || f.startsWith(SO))).sort()) {
    const c = JSON.parse(fs.readFileSync(path.join('scripts/cenarios', f), 'utf8'));
    const fx = c.fixos || {};
    const mensagem = String(((fx['Resolver mensagem'] || [])[0] || {}).mensagem_final || '').trim();
    if (!mensagem) continue;
    const item = { ...PADRAO_ITEM, ...(c.inicio === 'Montar as instruções' ? (c.itens || [])[0] : {}) };
    if (fx.Montar && fx.Montar[0] && 'primeira' in fx.Montar[0]) item.primeira = fx.Montar[0].primeira;
    const cen = { inicio: 'Montar as instruções', ate: 'Montar as instruções', mostrar_prompt: true, itens: [item],
      fixos: { 'Buscar nicho': [{}], ...fx, 'Ler cadastro': [{ ...PADRAO_CADASTRO, ...((fx['Ler cadastro'] || [])[0] || {}) }], 'Resolver mensagem': [{ mensagem_final: mensagem }] } };
    const arq = path.join(temp, f); fs.writeFileSync(arq, JSON.stringify(cen));
    const saida = execFileSync('node', ['scripts/simular_workflow.mjs', W10, '--cenario=' + arq], { encoding: 'utf8', maxBuffer: 64 << 20 });
    const m = saida.match(/Saída de "Montar as instruções" \(1 item\(ns\)\): (\[.*\])\s*$/m);
    if (!m) { console.log(`· ${f}: não montei as instruções (pulei)`); continue; }
    const j = JSON.parse(m[1])[0];
    // O que o cenário descreve (a situação e o esperado), sem os dados de teste do "(antes: ...)".
    const esperado = String(c._sobre || '').replace(/\(antes:[\s\S]*$/, '').slice(0, 1200);
    lista.push({ nome: f.replace(/\.json$/, ''), sistema: String(j.sistema || ''), mensagem: String(j.mensagem || mensagem), esperado: esperado.trim() });
  }
  return lista;
}

// ---------- as chamadas
const espera = ms => new Promise(r => setTimeout(r, ms));
async function post(url, cab, corpo) {
  for (let t = 0; t < 4; t++) {
    const r = await fetch(url, { method: 'POST', headers: { 'content-type': 'application/json', ...cab }, body: JSON.stringify(corpo) });
    const b = await r.json().catch(() => ({}));
    if (r.status === 429 || r.status >= 500) { await espera(2000 * (t + 1)); continue; }
    return { status: r.status, body: b };
  }
  return { status: 599, body: {} };
}
const dividir = s => { const i = s.indexOf('\n' + MARCA + '\n'); return i >= 0 ? [s.slice(0, i), s.slice(i + 1)] : [s, '']; };
async function perguntar(mod, conv) {
  const [fixo, muda] = dividir(conv.sistema);
  const t0 = Date.now();
  if (mod.prov === 'claude') {
    const system = [{ type: 'text', text: fixo, cache_control: { type: 'ephemeral' } }]; if (muda.trim()) system.push({ type: 'text', text: muda });
    const corpo = { model: mod.id, max_tokens: 8000, output_config: { effort: mod.esforco }, system, messages: [{ role: 'user', content: conv.mensagem }],
      tools: FERRAMENTAS.map(f => ({ name: f.nome, description: f.descricao, input_schema: f.campos })), tool_choice: { type: 'auto', disable_parallel_tool_use: true } };
    const r = await post('https://api.anthropic.com/v1/messages', { 'x-api-key': process.env.ANTHROPIC_API_KEY, 'anthropic-version': '2026-10-21' }, corpo);
    const b = r.body || {}, u = b.usage || {}, blocos = Array.isArray(b.content) ? b.content : [];
    return { ms: Date.now() - t0, ok: r.status === 200, status: r.status, texto: blocos.filter(x => x.type === 'text').map(x => x.text).join('\n\n').trim(),
      ferramenta: (blocos.find(x => x.type === 'tool_use') || {}).name || '', recusa: b.stop_reason === 'refusal',
      uso: { e: u.input_tokens || 0, s: u.output_tokens || 0, l: u.cache_read_input_tokens || 0, g: u.cache_creation_input_tokens || 0 } };
  }
  const messages = [{ role: 'system', content: fixo }]; if (muda.trim()) messages.push({ role: 'system', content: muda }); messages.push({ role: 'user', content: conv.mensagem });
  const corpo = { model: mod.id, reasoning_effort: mod.esforco, max_completion_tokens: 4000, messages, parallel_tool_calls: false, tool_choice: 'auto',
    tools: FERRAMENTAS.map(f => ({ type: 'function', function: { name: f.nome, description: f.descricao, parameters: f.campos } })) };
  const r = await post('https://api.openai.com/v1/chat/completions', { authorization: 'Bearer ' + process.env.OPENAI_API_KEY }, corpo);
  const b = r.body || {}, u = b.usage || {}, d = u.prompt_tokens_details || {}, m = ((b.choices || [])[0] || {}).message || {};
  const lidos = d.cached_tokens || 0;
  return { ms: Date.now() - t0, ok: r.status === 200, status: r.status, texto: String(m.content || '').trim(), ferramenta: ((m.tool_calls || [])[0] || { function: {} }).function.name || '',
    recusa: !!m.refusal, uso: { e: Math.max((u.prompt_tokens || 0) - lidos, 0), s: u.completion_tokens || 0, l: lidos, g: 0 } };
}
const custo = (mod, u) => (mod.preco ? (u.e * mod.preco.e + u.s * mod.preco.s + u.l * mod.preco.l + u.g * mod.preco.g) / 1e6 : null);

// ---------- o avaliador (às cegas: as respostas vão embaralhadas, com letras)
const REGRAS = (() => {
  const t = fs.readFileSync('docs/front/rubia-naturalidade.md', 'utf8'); const i = t.indexOf('1. **'); const f = t.indexOf('## 5.');
  return i >= 0 && f > i ? t.slice(i, f).trim() : '';
})();
async function avaliar(conv, respostas) {
  const letras = respostas.map((r, i) => ({ r, i })).sort(() => Math.random() - 0.5).map((x, k) => ({ ...x, letra: 'ABCDEFG'[k] }));
  const texto = `Você avalia respostas de uma assistente virtual de clínica no WhatsApp. Dê nota de 1 a 5 em três critérios, para cada resposta:
- naturalidade: soa como uma recepcionista de verdade no WhatsApp (curta, em até 3 balões, reage ao que a pessoa disse, sem frases de robô);
- regras: segue as regras abaixo e as instruções da clínica (apresentação só na primeira resposta, nunca nega ser IA, barreira clínica, sem promessa, uma pergunta só);
- sequencia: faz o passo certo agora, na ordem certa da conversa (pergunta o que falta, ou usa a ferramenta certa quando precisa, sem pular nem repetir).
Uma resposta que só chama uma ferramenta, sem texto, é avaliada pela escolha da ferramenta.

REGRAS DA ASSISTENTE
${REGRAS}

O QUE ESTA CONVERSA ESPERA
${conv.esperado}

AS INSTRUÇÕES QUE A ASSISTENTE RECEBEU (resumo do fim, o que vale para esta mensagem)
${dividir(conv.sistema)[1].slice(0, 3000)}

A MENSAGEM DA PESSOA
${conv.mensagem}

AS RESPOSTAS
${letras.map(x => `[${x.letra}] ${x.r.ferramenta ? `(chamou a ferramenta ${x.r.ferramenta}) ` : ''}${x.r.texto || '(sem texto)'}`).join('\n\n')}

Responda só com JSON: {"notas": {"A": {"naturalidade": n, "regras": n, "sequencia": n, "motivo": "uma frase"}, ...}}`;
  const r = await post('https://api.anthropic.com/v1/messages', { 'x-api-key': process.env.ANTHROPIC_API_KEY, 'anthropic-version': '2026-10-21' },
    { model: JUIZ.id, max_tokens: 4000, output_config: { effort: JUIZ.esforco }, messages: [{ role: 'user', content: texto }] });
  const t = ((r.body || {}).content || []).filter(x => x.type === 'text').map(x => x.text).join('');
  let notas = {}; try { notas = JSON.parse(t.slice(t.indexOf('{'), t.lastIndexOf('}') + 1)).notas || {}; } catch (e) { notas = {}; }
  return respostas.map((_, i) => notas[letras.find(x => x.i === i).letra] || null);
}

// ---------- a rodada
const convs = conversas();
if (!convs.length) { console.log('Nenhuma conversa: confira os cenários e o banco local.'); process.exit(1); }
if (SO_CONVERSAS) {
  for (const c of convs) console.log(`- ${c.nome}: instruções com ${c.sistema.length} letras (${dividir(c.sistema)[0].length} fixas); mensagem "${c.mensagem.slice(0, 80)}"; espera: ${c.esperado.slice(0, 120)}`);
  process.exit(0);
}
console.log(`${convs.length} conversa(s) × ${VEZES} vez(es) × ${MODELOS.length} modelos (o avaliador: Claude Opus 5.5, às cegas).`);
const res = MODELOS.map(() => []);
for (let v = 0; v < VEZES; v++) for (const conv of convs) {
  const rs = [];
  for (const mod of MODELOS) rs.push(await perguntar(mod, conv));
  const notas = await avaliar(conv, rs);
  rs.forEach((r, i) => res[i].push({ conv: conv.nome, ...r, nota: notas[i], custo: custo(MODELOS[i], r.uso) }));
  process.stdout.write('.');
}
console.log('');
const media = xs => (xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null);
const f2 = x => (x == null ? '—' : x.toFixed(2)), us = x => (x == null ? 'sem preço' : 'US$ ' + x.toFixed(4));
const linhas = ['| Modelo | Naturalidade | Regras | Sequência | Média | Custo por conversa | Cache lido | Tempo médio | Falhas |', '|---|---|---|---|---|---|---|---|---|'];
MODELOS.forEach((mod, i) => {
  const r = res[i], n = k => media(r.filter(x => x.nota).map(x => Number(x.nota[k]) || 0));
  const m3 = media(['naturalidade', 'regras', 'sequencia'].map(n).filter(x => x != null));
  const lidos = r.reduce((a, x) => a + x.uso.l, 0), entrada = r.reduce((a, x) => a + x.uso.e + x.uso.l + x.uso.g, 0);
  linhas.push(`| ${mod.nome} | ${f2(n('naturalidade'))} | ${f2(n('regras'))} | ${f2(n('sequencia'))} | ${f2(m3)} | ${us(mod.preco ? media(r.map(x => x.custo)) : null)} | ${entrada ? Math.round(100 * lidos / entrada) + '%' : '—'} | ${Math.round(media(r.map(x => x.ms)))} ms | ${r.filter(x => !x.ok || x.recusa).length} |`);
});
const detalhe = ['', '| Conversa | ' + MODELOS.map(m => m.nome).join(' | ') + ' |', '|---|' + MODELOS.map(() => '---').join('|') + '|'];
for (const conv of convs) detalhe.push(`| ${conv.nome} | ` + MODELOS.map((_, i) => {
  const r = res[i].filter(x => x.conv === conv.nome); const n = r.map(x => x.nota).filter(Boolean);
  return n.length ? n.map(x => `${x.naturalidade}/${x.regras}/${x.sequencia}`).join(', ') + (r.some(x => x.ferramenta) ? ` (${r.map(x => x.ferramenta).filter(Boolean).join(', ')})` : '') : '—';
}).join(' | ') + ' |');
const tabela = linhas.concat(detalhe).join('\n') + '\n\nNotas de 1 a 5 (naturalidade/regras/sequência), dadas às cegas pelo Claude Opus 5.5. Custo: os tokens de cada chamada vezes o preço por milhão.\n';
console.log(tabela);
if (SAIDA) fs.writeFileSync(SAIDA, tabela);
