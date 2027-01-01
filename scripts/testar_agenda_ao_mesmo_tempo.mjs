// Duas gravações no mesmo horário ao mesmo tempo (DEC-567, sql/321), num Postgres LOCAL: cada caso abre duas conexões; a
// primeira grava e não fecha; a segunda pede o mesmo horário; só então a primeira fecha. Usa o SQL de verdade dos workflows
// 10 (criar_agendamento, aceitar_vaga) e 24 (Montar consulta agenda) e as funções do banco. Dados inventados.
// Uso (depois de node scripts/rodar_cenarios.mjs --modelo): node scripts/testar_agenda_ao_mesmo_tempo.mjs [banco-modelo]
import fs from 'node:fs'; import { spawn, spawnSync } from 'node:child_process';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
const MODELO = process.argv[2] || 'rx_modelo_cenarios', BANCO = 'rx_ao_mesmo_tempo';
const base = ['-h', host, '-U', process.env.PGUSER || 'postgres', '-X', '-qAt', '-v', 'ON_ERROR_STOP=1', '-d'];
const sql = (texto, banco = BANCO) => { const r = spawnSync('psql', [...base, banco], { input: texto, encoding: 'utf8' }); if (r.status) throw new Error(r.stderr || 'psql falhou'); return r.stdout.trim(); };
const no = (n, nome) => JSON.parse(fs.readFileSync('n8n/' + fs.readdirSync('n8n').find(f => f.startsWith(n + ' - ')), 'utf8')).nodes.find(x => x.name === nome).parameters;
const lit = v => v == null ? 'NULL' : "'" + String(v).replace(/'/g, "''") + "'";
const juntar = (q, p) => q.replace(/\$(\d+)/g, (_, k) => lit(p[k - 1])).replace(/;\s*$/, '') + ';';
const espera = ms => new Promise(r => setTimeout(r, ms));
// Uma conexão que fica aberta: manda um comando e espera a marca do fim.
function conexao() {
  const p = spawn('psql', [...base, BANCO]); let saida = '', erro = '';
  p.stdout.on('data', d => { saida += d; }); p.stderr.on('data', d => { erro += d; });
  return {
    manda: t => { saida = ''; p.stdin.write(t + "\nSELECT 'FIM-DO-PEDIDO';\n"); },
    pronta: () => saida.includes('FIM-DO-PEDIDO'),
    async resposta() { for (let i = 0; i < 400 && !saida.includes('FIM-DO-PEDIDO') && !erro; i++) await espera(25); if (erro || !saida.includes('FIM-DO-PEDIDO')) throw new Error(erro || 'sem resposta'); return saida.split('FIM-DO-PEDIDO')[0].trim(); },
    fecha: () => p.stdin.end(),
  };
}
async function juntos(um, dois) {
  const a = conexao(), b = conexao();
  try {
    a.manda('BEGIN;\n' + um); const r1 = await a.resposta();
    b.manda(dois); for (let i = 0; i < 24 && !b.pronta(); i++) await espera(25);   // sem a fila, a segunda já gravou aqui
    a.manda('COMMIT;'); await a.resposta();
    return [r1, await b.resposta()];
  } finally { a.fecha(); b.fecha(); }
}
let certas = 0; const erros = [];
const confere = (ok, oque, veio) => { if (ok) { certas++; console.log('✓ ' + oque); } else { erros.push(oque); console.log(`✗ ${oque}\n    veio: ${JSON.stringify(veio)}`); } };

spawnSync('psql', [...base, 'postgres'], { input: `DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE);\nCREATE DATABASE ${BANCO} TEMPLATE ${MODELO};`, encoding: 'utf8' });
sql(`INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, func_medicos, duracao_padrao_min, func_feriados) VALUES
  ('mt', 'Gestão', 'SIM', 'America/Sao_Paulo', '', '30', 'NAO'), ('mtm', 'Gestão', 'SIM', 'America/Sao_Paulo', 'SIM', '30', 'NAO');
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim) SELECT 'mt', d, '06:00', '22:00' FROM generate_series(0, 6) d;
INSERT INTO medicos (id, cliente_id, nome, ativo) VALUES (95701, 'mtm', 'Dra. Um', true), (95702, 'mtm', 'Dr. Dois', true);
INSERT INTO grade_medicos (cliente_id, medico_id, dia_semana, hora_inicio, hora_fim) SELECT 'mtm', m, d, '06:00', '22:00' FROM generate_series(0, 6) d, unnest(ARRAY[95701, 95702]) m;`);
const dia = sql(`SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date + 5`);
const em = h => `${dia}T${h}:00-03:00`, mais30 = h => new Date(new Date(em(h)).getTime() + 1800000).toISOString();
const noHorario = (c, h) => Number(sql(`SELECT count(*) FROM agendamentos WHERE cliente_id = '${c}' AND status = 'confirmado' AND inicio = '${em(h)}'`));
let conversa = 9000;
const ia = (nome, h, c = 'mt', medico = '') => { conversa++; return juntar(no('10', 'criar_agendamento').query, [c, nome, '55489' + (90000000 + conversa), 'Consulta', em(h), '', 'Resumo', 'America/Sao_Paulo', conversa, 1, 'NAO', medico, '', 'SIM', 'SIM', 'NAO', '', 'NAO', '']); };
const montar = new Function('$input', '$', no('24', 'Montar consulta agenda').jsCode);
const equipe = (acao, dados, c = 'mt') => { const r = montar({ first: () => ({ json: { cliente_id: c, acao, dados, recursos: {}, editaveis: { fuso_horario: 'America/Sao_Paulo' } } }) }, () => ({ first: () => ({ json: {} }) }))[0].json; return juntar(r.query, r.params); };
const novaDaEquipe = (nome, h, forcar) => equipe('agenda_criar', { nome_paciente: nome, telefone_paciente: '48999990000', servico: 'Consulta', inicio: em(h), fim: mais30(h), forcar });
const vaga = (nome, h) => { conversa++; sql(`INSERT INTO fila_espera (cliente_id, conversa_id, nome, telefone, servico, status, vaga_inicio, vaga_fim, oferecida_em, expira_em) VALUES ('mt', ${conversa}, '${nome}', '5548988${conversa}0', 'Consulta', 'oferecida', '${em(h)}', '${mais30(h)}', now(), now() + interval '1 hour')`); return juntar(no('10', 'aceitar_vaga').query, ['mt', conversa, 'America/Sao_Paulo', 'NAO', 'SIM', '', 'NAO']); };
const consulta = (id, tel, h, status = 'confirmado') => sql(`INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por) VALUES (${id}, 'mt', 'Pessoa ${id}', '${tel}', 'Consulta', '${em(h)}', '${mais30(h)}', '${status}', 'ia')`);
const remarcar = (tel, de, para) => `SELECT rx_agenda_remarcar('mt', '${tel}', 0, '${em(de)}', '${em(para)}', '', 'America/Sao_Paulo', 'NAO', 'SIM');`;

try {
  let r = await juntos(ia('Ana', '08:00'), ia('Bia', '08:00'));
  confere(/^\d+$/.test(r[0]) && r[1] === 'conflito' && noHorario('mt', '08:00') === 1, 'dois pacientes pela assistente: um marca, o outro recebe "conflito"', r);
  r = await juntos(ia('Caio', '08:30'), ia('Duda', '08:45'));
  confere(r[1] === 'conflito', 'horários que se cruzam pela metade: o segundo recebe "conflito"', r);
  r = await juntos(ia('Edu', '09:30'), ia('Fabi', '10:00'));
  confere(r.every(x => /^\d+$/.test(x)), 'horários encostados, no mesmo instante: os dois marcam', r);
  r = await juntos(ia('Gil', '08:00', 'mtm', '95701'), ia('Hugo', '08:00', 'mtm', '95702'));
  confere(r.every(x => /^\d+$/.test(x)) && noHorario('mtm', '08:00') === 2, 'médicos diferentes, no mesmo horário: os dois marcam', r);
  r = await juntos(ia('Ivo', '09:00', 'mtm', '95701'), ia('Jade', '09:00', 'mtm', '95701'));
  confere(r[1] === 'conflito' && noHorario('mtm', '09:00') === 1, 'o mesmo médico, no mesmo horário: o segundo recebe "conflito"', r);
  r = await juntos(novaDaEquipe('Kika', '11:00', false), ia('Léo', '11:00'));
  confere(r[0].includes('"ok" : true') && r[1] === 'conflito', 'a equipe e a assistente: a assistente recebe "conflito"', r);
  r = await juntos(ia('Mel', '11:30'), novaDaEquipe('Nico', '11:30', false));
  confere(/"ok" : false.*conflito/.test(r[1]) && noHorario('mt', '11:30') === 1, 'a assistente e a equipe sem encaixe: a equipe vê o conflito', r);
  r = await juntos(ia('Olga', '12:00'), novaDaEquipe('Pedro', '12:00', true));
  confere(r[1].includes('"ok" : true') && noHorario('mt', '12:00') === 2, 'o encaixe da equipe continua entrando', r);
  r = await juntos(vaga('Quel', '13:00'), ia('Rui', '13:00'));
  confere(r[0].startsWith('reservado') && r[1] === 'conflito', 'a vaga da lista de espera e a assistente: o segundo recebe "conflito"', r);
  r = await juntos(ia('Sara', '13:30'), vaga('Téo', '13:30'));
  confere(r[1].startsWith('indisponivel') && noHorario('mt', '13:30') === 1, 'a vaga que acabou de ser ocupada: "indisponivel"', r);
  consulta(95801, '5548977770001', '15:00'); consulta(95802, '5548977770002', '15:30');
  r = await juntos(remarcar('5548977770001', '15:00', '16:00'), remarcar('5548977770002', '15:30', '16:00'));
  confere(r[0] === '95801' && r[1] === 'conflito' && noHorario('mt', '16:00') === 1, 'duas remarcações para o mesmo horário: a segunda recebe "conflito" e fica onde estava', r);
  consulta(95803, '5548977770003', '17:00', 'cancelado');
  r = await juntos(ia('Uli', '17:00'), `SELECT rx_agenda_cancelamento_desfazer('mt', 95803, 'painel');`);
  confere(r[1].includes('ocupado') && noHorario('mt', '17:00') === 1, 'desfazer o cancelamento de um horário que acabou de ser ocupado: "ocupado"', r);
  const linha = JSON.stringify([{ inicio: `${dia} 18:00`, nome: 'Vera', telefone: '48966660000' }]);
  r = await juntos(ia('Wil', '18:00'), `SELECT rx_agenda_importar('mt', '${linha}'::jsonb, true);`);
  confere(r[1].includes('"conflitos": 1') && noHorario('mt', '18:00') === 1, 'a importação continua recusando só a linha em conflito', r);
  // Sem ordem combinada: 12 pedidos de uma vez.
  const doze = Array.from({ length: 12 }, () => conexao()); doze.forEach((c, i) => c.manda(ia('Pessoa ' + i, '19:00')));
  const rs = await Promise.all(doze.map(c => c.resposta())); doze.forEach(c => c.fecha());
  confere(rs.filter(x => /^\d+$/.test(x)).length === 1 && rs.filter(x => x === 'conflito').length === 11, '12 pacientes de uma vez no mesmo horário: um marca, 11 recebem "conflito"', rs);
  // O que já estava em dobro na agenda não é tocado, e mudar o nome numa delas continua dando.
  sql(`SET session_replication_role = replica; INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por) SELECT 95900 + n, 'mt', 'Dobro ' || n, '554895555000' || n, 'Consulta', '${em('20:00')}', '${mais30('20:00')}', 'confirmado', 'ia' FROM generate_series(1, 2) n;`);
  sql(`BEGIN;\n${fs.readFileSync('sql/321_dois_no_mesmo_horario.sql', 'utf8')}\nCOMMIT;`);
  const nome = sql(`UPDATE agendamentos SET nome_paciente = 'Dobro Certo', inicio = inicio, alterado_por = 'ia' WHERE id = 95901 RETURNING 'mudou'`);
  confere(noHorario('mt', '20:00') === 2 && nome === 'mudou', 'duas consultas antigas no mesmo horário: a regra entra, e elas ficam como estão', nome);
} finally { spawnSync('psql', [...base, 'postgres'], { input: `DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE);`, encoding: 'utf8' }); }
console.log(erros.length ? `${erros.length} conferência(s) falharam.` : `Agenda ao mesmo tempo: ${certas} conferências ok.`);
process.exit(erros.length ? 1 : 0);
