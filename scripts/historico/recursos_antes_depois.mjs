// HISTÓRICO (N-64): prova de uma vez só, guardada como registro. Não roda mais (o simulador e o banco mudaram depois);
// a prova está na DEC-063. Fica fora dos testes (scripts/rodar_testes.mjs).
// Prova da DEC-063: sem liberação, a troca de "confere o nome do plano" por rx_recursos (sql/029) não muda NADA para
// nenhuma clínica. Roda cada um dos 38 pontos que conferiam o plano (33 nos workflows 10, 11, 13, 14, 24 e 28 e 5 nas
// funções rx_modo_medicos, rx_api_chave_criar, rx_api_autorizar, rx_aviso_destino_definir e rx_aviso_ligado) DUAS
// vezes, com a versão antiga (da main) e com a nova, para 22 clínicas de teste (11 nomes de plano × botões ligados e
// desligados), e compara os resultados. No fim, mostra o que muda COM liberação (só o recurso liberado).
//
// Uso: banco LOCAL com sql/ aplicado (node scripts/simular_workflow.mjs --preparar) e o pacote pg:
//   node scripts/historico/recursos_antes_depois.mjs            (compara com f52085f, a main logo antes do sql/029)
//   node scripts/historico/recursos_antes_depois.mjs --base=abc123
// Tudo roda numa transação desfeita no fim: o banco local não muda.
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process';

const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
let pg; try { pg = (await import('pg')).default; } catch { console.log('Falta o pacote pg. Rode: npm install --no-save pg'); process.exit(1); }
const db = new pg.Client({ host, port: Number(process.env.PGPORT || 5432), user: process.env.PGUSER || 'postgres', database: process.env.PGDATABASE || 'postgres' });
await db.connect();

const base = (process.argv.find(a => a.startsWith('--base=')) || '--base=f52085f').slice(7);
const antigo = arq => JSON.parse(execFileSync('git', ['show', `${base}:${arq}`], { encoding: 'utf8', maxBuffer: 64 << 20 }));
const novo = arq => JSON.parse(fs.readFileSync(arq, 'utf8'));
const W = {};
for (const n of ['10 - Atendimento - IA de atendimento', '11 - Atendimento - Lembretes e fila de espera', '13 - Atendimento - Assistente do dono',
                 '14 - Atendimento - Relacionamento', '24 - Clientes - Painel do cliente', '28 - Clientes - Envio de mensagens']) {
  const a = `n8n/${n}.json`; W[n.slice(0, 2)] = { antes: antigo(a), depois: novo(a) };
}
const no = (wf, versao, nome) => { const n = W[wf][versao].nodes.find(x => x.name === nome); if (!n) throw new Error(`nó "${nome}" não existe no ${wf} (${versao})`); return n; };

// ---------------------------------------------------------------- execução de código e expressões (como o n8n)
const AF = (async () => {}).constructor;
const itensDe = v => (Array.isArray(v) ? v : [v]).map(j => ({ json: j }));
const mk$ = fx => nome => {
  if (!(nome in fx)) throw new Error(`nó "${nome}" sem dado de teste`);
  const it = itensDe(fx[nome]);
  return { first: () => it[0], last: () => it[it.length - 1], all: () => it, item: it[0], isExecuted: true };
};
// $now do n8n (Luxon): qualquer cadeia de chamadas devolve ele mesmo, e vira o texto 'AGORA' quando entra num texto.
const $now = new Proxy(function () {}, { get: (t, p) => (p === Symbol.toPrimitive ? () => 'AGORA' : $now), apply: () => $now });
const fromAI = (nome, desc, tipo, padrao) => ({ nota: '9', comentario: 'Gostei muito', medico_id: '1', tipo_id: '' }[nome] ?? `<${nome}>`);
async function codigo(js, fx, entrada) {
  const inp = itensDe(entrada === undefined ? [{}] : entrada);
  const fn = new AF('$', '$input', '$json', '$getWorkflowStaticData', '$now', js);
  const sd = {};
  return await fn(mk$(fx), { first: () => inp[0], all: () => inp, item: inp[0] }, inp[0].json, () => sd, $now);
}
function expr(e, fx, json) {
  const s = String(e).startsWith('=') ? String(e).slice(1) : String(e);
  const roda = c => new Function('$', '$json', '$fromAI', '$now', 'return (' + c + ');')(mk$(fx), json || {}, fromAI, $now);
  const m = s.match(/^\{\{([\s\S]*)\}\}$/);
  return m ? roda(m[1]) : s.replace(/\{\{([\s\S]*?)\}\}/g, (_, c) => String(roda(c)));
}
const igual = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const sem = (o, ...k) => { const c = JSON.parse(JSON.stringify(o)); const tira = x => { if (Array.isArray(x)) x.forEach(tira); else if (x && typeof x === 'object') { for (const kk of k) delete x[kk]; Object.values(x).forEach(tira); } }; tira(c); return c; };

// ---------------------------------------------------------------- clínicas de teste
const PLANOS = ['Essencial', 'essencial plus', 'ESSENCIAL', 'Gestao', 'Gestão Inteligente', 'Gestao ', '', 'Enterprise', 'enterprise rede', 'Outro', 'Essencial'];
await db.query('BEGIN');
const clinicas = [];
let n = 0;
for (const [i, plano] of PLANOS.entries()) for (const ligado of [true, false]) {
  n++; const id = `RA-${String(n).padStart(2, '0')}`; const on = ligado ? 'SIM' : '';
  const tok = ('Tk' + id.replace('-', '') + 'abcdefghijkmnopqrstuvwxyz23456789').slice(0, 28);
  const row = { cliente_id: id, plano, status: 'Ativo', ativo: 'SIM', modalidade: 'contratado', nome_exibicao: `Clínica ${id}`, email: `${id.toLowerCase()}@exemplo.com`,
    inbox_id: String(9000 + n), inbox_id_whatsapp: String(9000 + n), instancia_evolution: id.toLowerCase(), token_autoedicao: tok, fuso_horario: 'America/Sao_Paulo',
    interna: i === PLANOS.length - 1 ? 'SIM' : '', catalogo_de_vendas: 'x'.repeat(3000), numero_whatsapp: '4830000' + String(1000 + n),
    func_documentos: on, func_agendamento: on, func_briefing: on, func_lembretes: on, func_fila: on, func_feriados: on, func_reservio: on,
    func_regras_linguagem: on, func_reconhecer: on, func_tipo_visita: on, func_empilhamento: on, func_medicos: on, func_preconsulta: on,
    func_retorno: on, func_reativacao: on, pesquisa_ativa: on, link_avaliacao_google: 'https://g.page/r/teste', assistente_dono_ativa: on,
    dono_whatsapp: '48999990000', dono_pode_editar: on, briefing_horario: '8', data_golive: '2026-01-10' };
  await db.query('SELECT rx_tabela_inserir($1, $2::jsonb)', ['cadastro', JSON.stringify(row)]);
  await db.query("INSERT INTO medicos (cliente_id, nome, ativo) VALUES ($1, 'Dra. Teste', true)", [id]);
  await db.query("INSERT INTO api_chaves (cliente_id, prefixo, hash, nome) VALUES ($1, 'rx_teste', encode(sha256(convert_to('chave-' || $1, 'UTF8')), 'hex'), 'teste')", [id]);
  await db.query("INSERT INTO avisos_destinos (cliente_id, url, segredo, ativo) VALUES ($1, 'https://exemplo.com/aviso', 'whsec_teste', true) ON CONFLICT (cliente_id) DO NOTHING", [id]);
  clinicas.push(id);
}
const linha = async id => (await db.query('SELECT c.*, rx_recursos(c) AS recursos FROM cadastro c WHERE c.cliente_id = $1', [id])).rows[0];

// Versões antigas das funções do banco, com o nome terminado em _antes (o texto vem dos SQL da base).
const funcAntiga = (arq, nome) => {
  const t = execFileSync('git', ['show', `${base}:${arq}`], { encoding: 'utf8' });
  const i = t.lastIndexOf(`CREATE OR REPLACE FUNCTION ${nome}(`); const a = t.indexOf('$$', i); const b = t.indexOf('$$;', a + 2);
  return t.slice(i, b + 3).replace(`FUNCTION ${nome}(`, `FUNCTION ${nome}_antes(`);
};
for (const [arq, f] of [['sql/012_regras_agenda_medicos.sql', 'rx_modo_medicos'], ['sql/019_api_extensoes.sql', 'rx_api_chave_criar'],
                        ['sql/019_api_extensoes.sql', 'rx_api_autorizar'], ['sql/021_avisos_eventos.sql', 'rx_aviso_destino_definir'],
                        ['sql/021_avisos_eventos.sql', 'rx_aviso_ligado'], ['sql/022_envio_mensagens.sql', 'rx_api_mensagem']])
  await db.query(funcAntiga(arq, f));

// ---------------------------------------------------------------- os pontos
const resultados = []; let falhas = 0;
async function ponto(nome, usos, fn) {
  let iguais = 0, dif = [];
  for (const id of clinicas) {
    try { const [a, b] = await fn(id); if (igual(a, b)) iguais++; else dif.push({ id, antes: a, depois: b }); }
    catch (e) { dif.push({ id, erro: e.message }); }
  }
  const ok = !dif.length; if (!ok) falhas++;
  resultados.push({ nome, usos, ok, iguais });
  console.log(`${ok ? '✓' : '✗'} ${nome} (${usos} ${usos === 1 ? 'ponto' : 'pontos'}): ${iguais}/${clinicas.length} clínicas iguais`);
  for (const d of dif.slice(0, 3)) console.log('    ' + JSON.stringify(d).slice(0, 600));
}
const sp = async f => { await db.query('SAVEPOINT p'); try { return await f(); } catch (e) { return { erro: e.message.replace(/RA-\d+/g, 'RA') }; } finally { await db.query('ROLLBACK TO SAVEPOINT p'); } };
const webhook10 = r => ({ body: { account: { id: 1 }, inbox: { id: r.inbox_id }, conversation: { id: 77, meta: { sender: { phone_number: '+5548999990000' } } },
  sender: { phone_number: '+5548999990000' }, content: 'oi', message_type: 'incoming' } });
const fx10 = r => ({ 'Ler cadastro': r, 'Webhook': webhook10(r), 'Achar pacientes': [{ paciente_id: 'P1', nome: 'Ana Teste', primeira_vez: false }],
  'Ler médicos': [{ id: 1, nome: 'Dra. A', ia_marca: true, tem_horarios: true, tipos: [{ id: 3, nome: 'Retorno', duracao_min: 30 }] },
                  { id: 2, nome: 'Dr. B', ia_marca: true, tem_horarios: true, tipos: [] }],
  'Verificar silêncio humano': { payload: [{ message_type: 0, content: 'oi' }] }, 'Resolver mensagem': { mensagem_final: 'oi' },
  'Juntar FAQ': { faq: 'FAQ' }, 'Buscar nicho': {}, 'Detectar áudio': { docTamanho: 1000 } });

// ---- workflow 10
await ponto('10 · Montar (1 ponto com 8 usos: reconhecer, tipo de visita, empilhamento, fila ×2, pré-consulta, relacionamento, func_fila)', 1, async id => {
  const r = await linha(id);
  return [await codigo(no('10', 'antes', 'Montar').parameters.jsCode, fx10(r)), await codigo(no('10', 'depois', 'Montar').parameters.jsCode, fx10(r))];
});
await ponto('10 · Agente IA (pesquisa e limite das informações extras)', 2, async id => {
  const r = await linha(id); const fx = fx10(r);
  const ja = (await codigo(no('10', 'antes', 'Montar').parameters.jsCode, fx))[0].json, jd = (await codigo(no('10', 'depois', 'Montar').parameters.jsCode, fx))[0].json;
  return [expr(no('10', 'antes', 'Agente IA').parameters.options.systemMessage, fx, ja), expr(no('10', 'depois', 'Agente IA').parameters.options.systemMessage, fx, jd)];
});
for (const [nome, usos] of [['horarios_livres', 1], ['criar_agendamento', 2], ['aceitar_vaga', 1], ['perguntas_preconsulta', 1], ['perguntas_vaga', 1], ['nao_contatar', 1]])
  await ponto(`10 · ${nome} (parâmetros da consulta)`, usos, async id => {
    const r = await linha(id); const qa = no('10', 'antes', nome).parameters, qd = no('10', 'depois', nome).parameters;
    // A consulta só mudou num comentário (nao_contatar); os parâmetros têm de ser os mesmos.
    return [expr(qa.options.queryReplacement, fx10(r)), expr(qd.options.queryReplacement, fx10(r))];
  });
await ponto('10 · entrar_na_fila (SQL e parâmetros: resultado no banco)', 3, async id => {
  const r = await linha(id); const qa = no('10', 'antes', 'entrar_na_fila').parameters, qd = no('10', 'depois', 'entrar_na_fila').parameters;
  const run = async q => sp(async () => (await db.query(q.query, expr(q.options.queryReplacement, fx10(r)))).rows);
  return [await run(qa), await run(qd)];
});
await ponto('10 · registrar_avaliacao + Montar avaliação (pesquisa)', 1, async id => {
  const r = await linha(id); const fx = fx10(r);
  const corpo = v => { const p = no('10', v, 'registrar_avaliacao').parameters; const k = Object.keys(p).find(x => typeof p[x] === 'string' && p[x].includes('plano:')); let b = expr(p[k], fx); return typeof b === 'string' ? JSON.parse(b) : b; };
  const ma = v => codigo(no('10', v, 'Montar avaliação').parameters.jsCode, {}, [{ body: corpo(v) }]);
  return [await ma('antes'), await ma('depois')];
});
await ponto('10 · Ler o documento? (documentos)', 1, async id => {
  const r = await linha(id); const fx = fx10(r);
  return [await codigo(no('10', 'antes', 'Ler o documento?').parameters.jsCode, fx, [r]), await codigo(no('10', 'depois', 'Ler o documento?').parameters.jsCode, fx, [r])];
});
await ponto('10 · É o dono? (assistente de gestão)', 1, async id => {
  const r = await linha(id); const fx = fx10(r);
  return [await codigo(no('10', 'antes', 'É o dono?').parameters.jsCode, fx, [r]), await codigo(no('10', 'depois', 'É o dono?').parameters.jsCode, fx, [r])];
});
await ponto('10 · Ler cadastro e Cadastro (documento): mesma linha (fora "recursos")', 0, async id => {
  const r = await linha(id); const out = [];
  for (const v of ['antes', 'depois']) for (const k of ['Ler cadastro', 'Cadastro (documento)'])
    out.push(sem((await db.query(no('10', v, k).parameters.query, [r.inbox_id, 'SIM'])).rows, 'recursos', 'row_number'));
  return [out.slice(0, 2), out.slice(2)];
});

// ---- workflow 11
await ponto('11 · Preparar clientes (pré-consulta, fila, pesquisa)', 3, async id => {
  const q = v => no('11', v, 'Ler cadastros').parameters.query;
  const rows = (await db.query(q('depois'))).rows.filter(x => x.cliente_id === id);
  const a = sem((await db.query(q('antes'))).rows.filter(x => x.cliente_id === id), 'row_number');
  const b = sem(rows, 'recursos', 'row_number');
  if (!igual(a, b)) return [a, b];
  return [await codigo(no('11', 'antes', 'Preparar clientes').parameters.jsCode, {}, rows), await codigo(no('11', 'depois', 'Preparar clientes').parameters.jsCode, {}, rows)];
});

// ---- workflow 13
await ponto('13 · Achar cliente (assistente de gestão)', 1, async id => {
  const r = await linha(id); const fx = { 'Webhook (assistente)': { body: { token: r.token_autoedicao, mensagem: 'oi', texto: 'oi', pergunta: 'oi', origem: 'painel' }, headers: { 'x-rxsync-origem': 'rxsync-site-2026' } } };
  const rows = v => db.query(no('13', v, 'Ler cadastros').parameters.query, [r.token_autoedicao]).then(x => x.rows);
  return [await codigo(no('13', 'antes', 'Achar cliente').parameters.jsCode, fx, await rows('antes')), await codigo(no('13', 'depois', 'Achar cliente').parameters.jsCode, fx, await rows('depois'))];
});
await ponto('13 · Ler cadastros (briefing) + Quem recebe agora', 2, async id => {
  const run = async v => { const rows = (await db.query(no('13', v, 'Ler cadastros (briefing)').parameters.query)).rows.filter(x => x.cliente_id === id);
    return [sem(rows, 'recursos', 'row_number'), await codigo(no('13', v, 'Quem recebe agora').parameters.jsCode, {}, rows.length ? rows : [{}])]; };
  return [await run('antes'), await run('depois')];
});

// ---- workflow 14 (a parte que escolhe as clínicas e liga retorno, convite e Google)
await ponto('14 · Escolher envios (clínicas e o que cada uma pode mandar)', 1, async id => {
  const corta = q => { const i = q.indexOf('WITH cad AS ('), j = q.indexOf('), aberta AS ('); return q.slice(i, j) + ') SELECT cliente_id, on_ret, on_reat, on_google FROM cli WHERE cliente_id = $1'; };
  return [(await db.query(corta(no('14', 'antes', 'Escolher envios').parameters.query), [id])).rows, (await db.query(corta(no('14', 'depois', 'Escolher envios').parameters.query), [id])).rows];
});

// ---- workflow 24 (painel)
const porteiro24 = (r, acao, dados) => ({ token: r.token_autoedicao, acao, dados: dados || {}, email: '' });
const achar24 = async (v, r, acao, dados) => {
  const rows = (await db.query(no('24', v, 'Ler cadastros').parameters.query, [r.token_autoedicao, ''])).rows;
  return (await codigo(no('24', v, 'Achar pelo token').parameters.jsCode, { Porteiro: porteiro24(r, acao, dados) }, rows))[0].json;
};
await ponto('24 · Achar pelo token (limite das informações extras; o resto igual)', 1, async id => {
  const r = await linha(id); return [sem(await achar24('antes', r, 'abrir'), 'recursos'), sem(await achar24('depois', r, 'abrir'), 'recursos')];
});
for (const [campo, rotulo] of [['func_medicos', 'agenda por médico'], ['func_preconsulta', 'pré-consulta'], ['pesquisa_ativa', 'pesquisa'],
                               ['assistente_dono_ativa', 'assistente de gestão'], ['func_retorno', 'relacionamento']])
  await ponto(`24 · Validar e montar: ligar ${campo} (${rotulo})`, 1, async id => {
    const r = await linha(id); const out = [];
    for (const v of ['antes', 'depois']) { const c = await achar24(v, r, 'salvar', { [campo]: 'SIM' }); out.push(await codigo(no('24', v, 'Validar e montar').parameters.jsCode, { 'Achar pelo token': c })); }
    return out;
  });
for (const [acao, dados] of [['agenda_criar', { nome: 'Ana', telefone: '48999990001', inicio: '2026-11-03T10:00', fim: '2026-11-03T10:30', medico_id: 1 }],
                             ['agenda_medicos_listar', {}], ['agenda_medico_salvar', { nome: 'Dr. Novo' }], ['agenda_preconsulta_listar', {}]])
  await ponto(`24 · Montar consulta agenda: ${acao}`, acao === 'agenda_criar' ? 1 : 0, async id => {
    const r = await linha(id); const out = [];
    for (const v of ['antes', 'depois']) out.push(await codigo(no('24', v, 'Montar consulta agenda').parameters.jsCode, { Webhook: { body: {} } }, [await achar24(v, r, acao, dados)]));
    return out;
  });
await ponto('24 · Montar indicadores (fila)', 1, async id => {
  const r = await linha(id); const out = [];
  for (const v of ['antes', 'depois']) out.push(await codigo(no('24', v, 'Montar indicadores').parameters.jsCode, {}, [await achar24(v, r, 'indicadores')]));
  return out;
});
await ponto('24 · Montar consulta de pacientes (pacientes)', 1, async id => {
  const r = await linha(id); const out = [];
  for (const v of ['antes', 'depois']) out.push(await codigo(no('24', v, 'Montar consulta de pacientes').parameters.jsCode, { Webhook: { body: {} } }, [await achar24(v, r, 'paciente_listar')]));
  return out;
});

// ---- workflow 28 (clínicas que podem enviar mensagens pela API)
await ponto('28 · Pegar mensagens a enviar (clínicas Enterprise)', 1, async id => {
  const corta = q => { const i = q.indexOf('cli AS ('), j = q.indexOf('), cand AS ('); return 'WITH ' + q.slice(i, j) + ') SELECT cliente_id FROM cli WHERE cliente_id = $1'; };
  return [(await db.query(corta(no('28', 'antes', 'Pegar mensagens a enviar').parameters.query), [id])).rows, (await db.query(corta(no('28', 'depois', 'Pegar mensagens a enviar').parameters.query), [id])).rows];
});

// ---- funções do banco
await ponto('SQL · rx_modo_medicos (agenda por médico)', 1, async id => [(await db.query('SELECT rx_modo_medicos_antes($1) v', [id])).rows, (await db.query('SELECT rx_modo_medicos($1) v', [id])).rows]);
await ponto('SQL · rx_api_chave_criar (só Enterprise)', 1, async id => [
  await sp(async () => (await db.query("SELECT rx_api_chave_criar_antes($1, 'x') IS NOT NULL AS criou", [id])).rows),
  await sp(async () => (await db.query("SELECT rx_api_chave_criar($1, 'x') IS NOT NULL AS criou", [id])).rows)]);
await ponto('SQL · rx_api_autorizar (só Enterprise ativo)', 1, async id => [
  await sp(async () => sem((await db.query("SELECT rx_api_autorizar_antes('chave-' || $1, 'teste') v", [id])).rows, 'uso_id', 'chave_id')),
  await sp(async () => sem((await db.query("SELECT rx_api_autorizar('chave-' || $1, 'teste') v", [id])).rows, 'uso_id', 'chave_id'))]);
await ponto('SQL · rx_aviso_destino_definir (Enterprise ou interna)', 1, async id => [
  await sp(async () => (await db.query("SELECT rx_aviso_destino_definir_antes($1, 'https://exemplo.com/a') IS NOT NULL AS ok", [id])).rows),
  await sp(async () => (await db.query("SELECT rx_aviso_destino_definir($1, 'https://exemplo.com/a') IS NOT NULL AS ok", [id])).rows)]);
await ponto('SQL · rx_aviso_ligado (Enterprise ou interna)', 1, async id => [(await db.query('SELECT rx_aviso_ligado_antes($1) v', [id])).rows, (await db.query('SELECT rx_aviso_ligado($1) v', [id])).rows]);
await ponto('SQL · rx_api_mensagem sem limite próprio (envio_limite_dia vazio)', 0, async id => [
  await sp(async () => sem((await db.query("SELECT rx_api_mensagem_antes($1, 'mensagem_enviar', '{\"texto\":\"oi\",\"telefone\":\"48999990002\"}') v", [id])).rows, 'envio_id')),
  await sp(async () => sem((await db.query("SELECT rx_api_mensagem($1, 'mensagem_enviar', '{\"texto\":\"oi\",\"telefone\":\"48999990002\"}') v", [id])).rows, 'envio_id'))]);

const total = resultados.reduce((s, r) => s + r.usos, 0);
console.log(`\n${falhas ? '❌' : '✅'} ${resultados.filter(r => r.ok).length}/${resultados.length} comparações iguais, cobrindo ${total} pontos que conferiam o plano, em ${clinicas.length} clínicas.`);

// ---------------------------------------------------------------- com liberação: só o recurso liberado muda
const ess = clinicas[1];   // Essencial, botões desligados
await db.query("UPDATE cadastro SET func_fila = 'SIM' WHERE cliente_id = $1", [ess]);
const fila = async () => (await linha(ess)).recursos.fila;
const sinal = async () => { const r = await linha(ess); return { fila: r.recursos.fila, outros: Object.entries(r.recursos).filter(([k, v]) => v === true && k !== 'fila').map(([k]) => k) }; };
console.log('\nCom liberação (clínica Essencial ' + ess + '):');
console.log('  sem liberação:            ', JSON.stringify(await sinal()));
await db.query("INSERT INTO recursos_liberados (cliente_id, recurso, motivo) VALUES ($1, 'fila', 'teste')", [ess]);
const lib = await sinal();
const p10 = expr(no('10', 'depois', 'entrar_na_fila').parameters.options.queryReplacement, fx10(await linha(ess)))[7];
console.log('  com "fila" liberada:      ', JSON.stringify(lib), '· 10 entrar_na_fila recebe fila =', p10);
if (p10 !== 'SIM') { console.log('  ✗ o 10 não viu a liberação'); falhas++; }
await db.query("UPDATE recursos_liberados SET ate = rx_central_hoje() - 1 WHERE cliente_id = $1", [ess]);
console.log('  liberação vencida ontem:  ', JSON.stringify(await sinal()));
await db.query("UPDATE recursos_liberados SET ate = NULL, revogado_em = now() WHERE cliente_id = $1", [ess]);
console.log('  liberação revogada:       ', JSON.stringify(await sinal()));
if (lib.fila !== true || lib.outros.length) { console.log('  ✗ a liberação mudou mais do que o recurso liberado'); falhas++; }
if (await fila()) { console.log('  ✗ liberação revogada continua valendo'); falhas++; }

await db.query('ROLLBACK'); await db.end();
process.exit(falhas ? 1 : 0);
