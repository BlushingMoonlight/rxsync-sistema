// Teste da cópia da Fase 4 (DEC-233 e DEC-234; plano docs/planos/2026-12-01-fase4.md, seções 4.3 a 4.7), num Postgres
// LOCAL, com dois bancos de verdade: o "de hoje" (o banco-modelo dos cenários com clínicas inventadas) e o "novo"
// (montado do zero pelos mesmos arquivos e na mesma ordem que a Action "Fase 4" manda ao workflow 07). Roda as mesmas
// consultas do 07: a função de preparo (tirada do próprio nó do 07), as leituras de scripts/fase4/tabelas.mjs no banco
// de hoje e a rx_fase4_gravar no novo. Confere: a Tudech (CLI-903) e a interna de hoje não vêm em nenhuma tabela; a
// clínica de contrato de pé vem inteira e igual; a interna da montagem fica; as temporárias não vêm; os contadores vêm
// com o valor do banco de hoje; os gatilhos voltam ligados; e uma cópia que não bate não deixa nada gravado.
// Uso (precisa de um Postgres local e do pacote pg; o banco-modelo vem do rodar_cenarios.mjs --modelo):
//   node scripts/fase4_teste.mjs
import fs from 'node:fs'; import crypto from 'node:crypto'; import pg from 'pg';
import { leituras, CONTADORES, FORA_LISTA, TABELAS_DO_BANCO, TODAS, NAO_VEM, montarPedido } from './fase4/tabelas.mjs';
import { arquivosDaMontagem, semTransacao } from './fase4.mjs';

const host = process.env.PGHOST || '127.0.0.1';
if (!['127.0.0.1', 'localhost', '::1'].includes(host)) { console.log('Só roda num Postgres local.'); process.exit(1); }
const conectar = database => { const c = new pg.Client({ host, port: Number(process.env.PGPORT || 5432), user: process.env.PGUSER || 'postgres', database }); return c.connect().then(() => c); };
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };

// A função de preparo é a do próprio nó do 07 (a mesma que roda no n8n).
const w07 = JSON.parse(fs.readFileSync('n8n/07 - Sistema - Mudança do banco.json', 'utf8'));
const PREPARAR = w07.nodes.find(n => n.name === 'Preparar a montagem (novo)').parameters.query;
ok(PREPARAR === fs.readFileSync('scripts/fase4/preparar.sql', 'utf8') && PREPARAR === w07.nodes.find(n => n.name === 'Preparar a montagem (ensaio)').parameters.query,
  'o preparo nos dois nós do 07 é igual ao scripts/fase4/preparar.sql');

const admin = await conectar('postgres');
await admin.query('DROP DATABASE IF EXISTS rx_fase4_hoje WITH (FORCE)'); await admin.query('DROP DATABASE IF EXISTS rx_fase4_novo WITH (FORCE)');
await admin.query('CREATE DATABASE rx_fase4_hoje TEMPLATE rx_modelo_cenarios'); await admin.query('CREATE DATABASE rx_fase4_novo');
const hoje = await conectar('rx_fase4_hoje'), novo = await conectar('rx_fase4_novo');

// O banco de hoje, com clínicas inventadas: CLI-904 (contrato de pé), CLI-903 (a Tudech, DEC-234), CLI-901 (já saiu:
// só o cadastro e o aceite) e a interna de hoje (RX-TESTE-INTERNA, que não vem).
const clonar = (id, extra) => hoje.query(`INSERT INTO cadastro SELECT (jsonb_populate_record(NULL::cadastro, to_jsonb(c) || $1::jsonb
  || jsonb_build_object('row_number', nextval(pg_get_serial_sequence('cadastro', 'row_number'))))).* FROM cadastro c WHERE cliente_id = 'RX-TESTE-INTERNA'`, [JSON.stringify({ cliente_id: id, interna: '', ...extra })]);
await clonar('CLI-904', { inbox_id: '904', instancia_evolution: 'cli-904' });
await clonar('CLI-903', { inbox_id: '903', instancia_evolution: 'cli-903', status: 'Suspenso' });
await clonar('CLI-901', { inbox_id: '', instancia_evolution: '' });
for (const c of ['CLI-904', 'CLI-903', 'RX-TESTE-INTERNA']) {
  const m = (await hoje.query(`INSERT INTO medicos (cliente_id, nome) VALUES ($1, 'Médica de teste') RETURNING id`, [c])).rows[0].id;
  const t = (await hoje.query(`INSERT INTO tipos_consulta (cliente_id, medico_id, nome, duracao_min) VALUES ($1, $2, 'Consulta', 30) RETURNING id`, [c, m])).rows[0].id;
  await hoje.query(`INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, inicio, fim, tipo_consulta_id)
    VALUES ($1, 'Paciente inventado', '5547999990000', now() + interval '1 day', now() + interval '1 day 30 min', $2)`, [c, t]);
  const u = (await hoje.query(`INSERT INTO painel_usuarios (cliente_id, email) VALUES ($1, $2) RETURNING id`, [c, c.toLowerCase() + '@exemplo.com'])).rows[0].id;
  await hoje.query(`INSERT INTO painel_aparelhos (usuario_id, atual_hash, vence_em) VALUES ($1::bigint, 'h' || $1::text, now() + interval '30 days')`, [u]);
  await hoje.query(`INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em) VALUES ($1, $2, $3, now() + interval '1 hour')`, ['s' + u, u, c]);
}
await hoje.query(`INSERT INTO aceites_registro (cliente_id) VALUES ('CLI-901'), ('CLI-903')`);
await hoje.query(`INSERT INTO faq (inbox_id, pergunta, resposta) VALUES (904, 'Horário?', 'Das 8h às 18h'), (903, 'Horário?', 'Fechado')`);
await hoje.query(`INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('23', 'conexao_CLI-903', '{}'), ('23', 'conexao_CLI-904', '{}')`);
await hoje.query(`INSERT INTO indicadores_dia (dia) VALUES (current_date)`);
await hoje.query(`INSERT INTO central_registro (evento, detalhe) VALUES ('ficha_editada', '{"cliente_id": "CLI-903"}'), ('ficha_editada', '{"cliente_id": "CLI-904"}'), ('entrada', '{}')`);
await hoje.query(`INSERT INTO api_uso (cliente_id) VALUES (NULL)`).catch(() => {});
await hoje.query(`SELECT setval('agendamentos_id_seq', 5000)`);
ok(true, 'o banco de hoje tem as clínicas inventadas');

// A montagem do novo, como a Action manda ao 07: o preparo e cada arquivo pela rx_fase4('executar', …).
await novo.query(PREPARAR);
for (const { f, registrar } of arquivosDaMontagem()) {
  const sql = registrar ? fs.readFileSync(f, 'utf8') : semTransacao(fs.readFileSync(f, 'utf8'));
  try { await novo.query('SELECT rx_fase4($1, $2, $3)', ['executar', sql, registrar]); }
  catch (e) { ok(false, `montagem: ${f}: ${e.message}`); process.exit(1); }
}
await novo.query('SELECT rx_fase4($1, $2, $3)', ['executar', fs.readFileSync('scripts/fase4/gravar.sql', 'utf8'), '']);
const aplicados = (await novo.query(`SELECT rx_fase4('aplicados', '', '') AS a`)).rows[0].a;
// O 00 grava o nome e o md5 do arquivo inteiro (rx_aplicar_sql): o banco novo tem de ter os mesmos de cada sql/.
const esperado = arquivosDaMontagem().filter(x => x.registrar).map(x => [x.registrar, crypto.createHash('md5').update(fs.readFileSync(x.f, 'utf8'), 'utf8').digest('hex')]);
ok(JSON.stringify(aplicados.map(a => [a.arquivo, a.hash])) === JSON.stringify(esperado),
  `a montagem gravou no deploy_sql os ${aplicados.length} nomes e resumos que o 00 gravaria (o 00 do n8n novo não reaplica nada)`);
const tabNovo = (await novo.query(TABELAS_DO_BANCO)).rows[0].tabelas, tabHoje = (await hoje.query(TABELAS_DO_BANCO)).rows[0].tabelas;
ok(JSON.stringify(tabNovo) === JSON.stringify(tabHoje), `o banco novo tem as mesmas ${tabNovo.length} tabelas`);
ok(tabHoje.every(t => TODAS.includes(t)), 'toda tabela do banco tem uma regra em scripts/fase4/tabelas.mjs');

// A cópia, como o 07 faz: as leituras no de hoje (cada uma, uma consulta) e a gravação no novo, numa transação só.
async function copiar() {
  const lidas = []; for (const l of leituras()) lidas.push((await hoje.query(l.select)).rows[0]);
  const contadores = (await hoje.query(CONTADORES)).rows[0].contadores;
  const fora = (await hoje.query(FORA_LISTA())).rows[0].fora;
  const pedido = montarPedido(lidas, contadores);
  // O nó "Juntar a cópia" do 07 monta o mesmo texto.
  const JUNTAR = w07.nodes.find(n => n.name === 'Juntar a cópia').parameters.jsCode;
  const vmj = await import('node:vm');
  const nosJ = { 'Ler cada tabela (banco de hoje)': lidas, 'Webhook': [{ body: { todas: TODAS } }], 'Ler os contadores (banco de hoje)': [{ contadores }] };
  const ctxJ = vmj.createContext({ $: n => ({ first: () => ({ json: nosJ[n][0] }), all: () => nosJ[n].map(json => ({ json })) }), $json: { fora }, JSON, Number, Object });
  const saidaJ = vmj.runInContext('(() => {' + JUNTAR + '})()', ctxJ)[0].json;
  if (saidaJ.dados !== pedido) throw new Error('o "Juntar a cópia" do 07 monta um pedido diferente do montarPedido');
  return { fora, pedido, r: (await novo.query('SELECT rx_fase4_gravar($1::jsonb, $2::text[]) AS r', [pedido, fora])).rows[0].r };
}
const { fora, r } = await copiar();
ok(fora.includes('CLI-903') && fora.includes('RX-TESTE-INTERNA'), 'não vêm: a CLI-903 e a interna de hoje');
ok(true, 'o nó "Juntar a cópia" do 07 monta o mesmo pedido (texto) do scripts/fase4/tabelas.mjs');
ok(r.tabelas.every(t => t.igual), `a cópia bateu em todas as ${r.tabelas.length} tabelas (contagem e impressão digital)`);
const conta = async (t, onde) => Number((await novo.query(`SELECT count(*) AS n FROM ${t}${onde ? ' WHERE ' + onde : ''}`)).rows[0].n);
let zero = 0;
for (const t of (await novo.query(`SELECT table_name FROM information_schema.columns WHERE table_schema = 'public' AND column_name = 'cliente_id'`)).rows.map(x => x.table_name))
  zero += await conta(t, `cliente_id = 'CLI-903'`);
ok(zero === 0, 'a CLI-903 não está em nenhuma tabela do banco novo (DEC-234)');
ok(await conta('faq', "inbox_id = '903'") === 0 && await conta('faq', "inbox_id = '904'") === 1, 'a FAQ da CLI-903 não vem; a da CLI-904 vem');
ok(await conta('estado_workflows', `chave LIKE '%CLI-903%'`) === 0 && await conta('estado_workflows', `chave LIKE '%CLI-904%'`) === 1, 'o estado dos workflows sem as chaves da CLI-903');
ok(await conta('painel_aparelhos') === 1, 'os aparelhos do painel só da CLI-904');
ok(await conta('central_registro', `detalhe->>'cliente_id' = 'CLI-903'`) === 0 && await conta('central_registro', `detalhe->>'cliente_id' = 'CLI-904'`) === 1 && await conta('central_registro', `evento = 'entrada'`) >= 1,
  'o registro da Central sem a CLI-903 (detalhe), com o resto (a CLI-904 e as entradas)');
ok(await conta('agendamentos', `cliente_id = 'CLI-904'`) === 1 && await conta('tipos_consulta', `cliente_id = 'CLI-904'`) === 1, 'a CLI-904 vem com a agenda');
ok(await conta('aceites_registro', `cliente_id = 'CLI-901'`) === 1 && await conta('cadastro', `cliente_id = 'CLI-901'`) === 1, 'da clínica que já saiu (CLI-901) vem o que ficou no prazo');
ok(await conta('cadastro', `cliente_id = 'RX-TESTE-INTERNA' AND interna = 'SIM'`) === 1 && await conta('agendamentos', `cliente_id = 'RX-TESTE-INTERNA'`) === 0,
  'a interna é a da montagem (nova), sem nada da interna de hoje');
ok(await conta('conferencias_sql') === 0, 'o que a montagem deixou numa tabela que não recebe cópia saiu (conferencias_sql)');
for (const t of ['painel_sessoes', 'indicadores_dia']) ok(NAO_VEM.includes(t) && await conta(t) === 0, `${t} não vem (nasce vazia)`);
ok(Number((await novo.query(`SELECT last_value FROM agendamentos_id_seq`)).rows[0].last_value) === 5000, 'o contador da agenda veio com o valor do banco de hoje');
ok(Number((await novo.query(`SELECT count(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid WHERE NOT t.tgisinternal AND t.tgenabled = 'D'`)).rows[0].count) === 0, 'os gatilhos voltaram ligados');
const rn = (await novo.query(`SELECT count(*) AS n, count(DISTINCT row_number) AS d FROM cadastro`)).rows[0];
ok(rn.n === rn.d, 'nenhum número de cadastro repetido');

// Uma cópia que não bate (uma linha a mais no que "veio") não grava nada.
const antes = await conta('cadastro');
const dados = { tabelas: { cadastro: [] }, vem: { cadastro: 99 }, contadores: [] };
let recusou = false; try { await novo.query('SELECT rx_fase4_gravar($1::jsonb, $2::text[])', [JSON.stringify(dados), fora]); } catch (e) { recusou = /não bateu/.test(e.message); }
ok(recusou && await conta('cadastro') === antes, 'a cópia que não bate é recusada e nada fica gravado');
// Um erro de linha (um valor que não cabe no tipo) volta só com a tabela e o código do erro, sem o valor.
const ruim = '{"tabelas":{"agendamentos":[{"id":1,"cliente_id":"CLI-904","nome_paciente":"x","telefone_paciente":"VALOR-SECRETO","inicio":"nao-e-data","fim":"nao-e-data"}]},"vem":{"agendamentos":1},"contadores":[],"esvaziar":[]}';
let msg = ''; try { await novo.query('SELECT rx_fase4_gravar($1::jsonb, $2::text[])', [ruim, fora]); } catch (e) { msg = e.message; }
ok(/A cópia falhou na tabela agendamentos \(código do erro/.test(msg) && !/VALOR-SECRETO|nao-e-data/.test(msg) && await conta('cadastro') === antes,
  'um erro numa linha volta sem o valor da linha (só a tabela e o código) e nada fica gravado');
// E rodar de novo dá o mesmo resultado.
const de_novo = await copiar();
ok(de_novo.r.tabelas.every(t => t.igual) && await conta('cadastro') === antes, 'a cópia roda de novo e chega ao mesmo banco');

// A lista das sobras (o nó "Listar as sobras" do 07): a Tudech e a interna de hoje sempre; a que saiu; a sem clínica; o
// chat do site fica de fora; a clínica de contrato de pé não aparece.
const vm = await import('node:vm');
const SOBRAS = w07.nodes.find(n => n.name === 'Listar as sobras').parameters.jsCode;
ok(SOBRAS === fs.readFileSync('scripts/fase4/sobras.js', 'utf8'), 'o nó "Listar as sobras" é o scripts/fase4/sobras.js');
const clin = [{ cliente_id: 'CLI-904', interna: '', status: 'Ativo', inbox_id: '904', inbox_id_whatsapp: '', inbox_id_teste: '', instancia_evolution: 'cli-904' },
  { cliente_id: 'CLI-903', interna: '', status: 'Suspenso', inbox_id: '903', inbox_id_whatsapp: '', inbox_id_teste: '', instancia_evolution: 'cli-903' },
  { cliente_id: 'RX-TESTE-INTERNA', interna: 'SIM', status: '', inbox_id: '1', inbox_id_whatsapp: '', inbox_id_teste: '', instancia_evolution: 'rx-teste-interna' },
  { cliente_id: 'CLI-901', interna: '', status: 'Cancelado', inbox_id: '901', inbox_id_whatsapp: '', inbox_id_teste: '', instancia_evolution: 'cli-901' }];
const nos = { 'Ler as caixas do Chatwoot': [{ payload: [{ id: 904, name: 'Clínica A', channel_type: 'Channel::Api' }, { id: 903, name: 'Tudech', channel_type: 'Channel::Api' },
  { id: 1, name: 'Interna', channel_type: 'Channel::Api' }, { id: 901, name: 'Saiu', channel_type: 'Channel::Api' }, { id: 77, name: 'Sem dono', channel_type: 'Channel::Api' },
  { id: 5, name: 'Site', channel_type: 'Channel::WebWidget' }] }],
  'Ler as instâncias da Evolution': [{ name: 'cli-904' }, { name: 'cli-903' }, { name: 'rx-teste-interna' }, { name: 'velha' }] };
const ctx = vm.createContext({ $: n => ({ first: () => ({ json: nos[n][0] }), all: () => nos[n].map(json => ({ json })) }), $input: { all: () => clin.map(json => ({ json })) }, String, RegExp });
const so = vm.runInContext('(() => {' + SOBRAS + '})()', ctx)[0].json.sobras;
const nomes = so.map(x => x.onde.slice(0, 4) + ':' + x.nome).sort().join(',');
ok(nomes === 'Chat:Interna,Chat:Saiu,Chat:Sem dono,Chat:Tudech,Evol:cli-903,Evol:rx-teste-interna,Evol:velha', 'as sobras: ' + nomes);
ok(so.every(x => Object.keys(x).join() === 'onde,nome,id,cliente_id,motivo'), 'a lista das sobras leva só nomes, números e o código da clínica');

await hoje.end(); await novo.end();
await admin.query('DROP DATABASE rx_fase4_hoje WITH (FORCE)'); await admin.query('DROP DATABASE rx_fase4_novo WITH (FORCE)'); await admin.end();
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo: a montagem e a cópia da Fase 4 funcionam nos dois bancos.');
process.exit(falhas ? 1 : 0);
