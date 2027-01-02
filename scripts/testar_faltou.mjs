// Quem a equipe marcou como "Faltou" não recebe a pesquisa (11) nem o convite do Google, o aviso de retorno e o convite
// para quem sumiu (14), DEC-595. Roda as consultas que estão nos workflows, num Postgres LOCAL (a cópia do banco-modelo dos
// cenários), com dados inventados. O dia útil e a hora do 14 saem da consulta só aqui, para o teste valer a qualquer hora.
// Uso (depois do node scripts/rodar_cenarios.mjs --modelo): node scripts/testar_faltou.mjs
import fs from 'node:fs'; import pg from 'pg';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
const conectar = async database => { const c = new pg.Client({ host, port: Number(process.env.PGPORT || 5432), user: process.env.PGUSER || 'postgres', database }); await c.connect(); return c; };
const consulta = (n, no) => JSON.parse(fs.readFileSync('n8n/' + fs.readdirSync('n8n').find(f => f.startsWith(n + ' - ')), 'utf8')).nodes.find(x => x.name === no).parameters.query;
const BANCO = 'rx_teste_faltou', ID = 'CLI-FALTOU';
const admin = await conectar('postgres');
await admin.query(`DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE)`); await admin.query(`CREATE DATABASE ${BANCO} TEMPLATE rx_modelo_cenarios`);
const b = await conectar(BANCO);
let erros = 0;
const confere = (nome, veio, esperado) => { const ok = JSON.stringify(veio) === JSON.stringify(esperado); if (!ok) erros++; console.log(`${ok ? '✓' : '✗'} ${nome}${ok ? '' : `: veio ${JSON.stringify(veio)}, esperado ${JSON.stringify(esperado)}`}`); };

await b.query(`INSERT INTO cadastro (cliente_id, plano, ativo, nome_exibicao, fuso_horario, inbox_id, instancia_evolution, pesquisa_ativa, link_avaliacao_google, func_feriados)
  VALUES ($1, 'Gestao', 'SIM', 'Clínica Inventada', 'America/Sao_Paulo', '7', 'inventada', 'SIM', 'https://g.page/inventada', 'NAO')`, [ID]);
await b.query(`INSERT INTO pacientes (cliente_id, paciente_id, nome, telefone, conversou_em) VALUES ($1, 'PAC-F', 'Paciente Inventado', '48900000001', now())`, [ID]);
const q11 = consulta('11', 'Pesquisas a enviar');
const q14 = consulta('14', 'Escolher envios')
  .replace(/AND EXTRACT\(ISODOW[^\n]*\n/, '\n').replace(/AND EXTRACT\(HOUR[^\n]*\n/, '\n');
if (/EXTRACT\((ISODOW|HOUR)/.test(q14)) { console.log('✗ a regra do dia e da hora do 14 mudou de lugar: acerte este teste'); erros++; }
// Cada caso: uma consulta que já passou, com o que a equipe marcou, e quem entra em cada lista.
const caso = async ({ dias, comparecimento, pesquisaHa = null, retorno = 'NAO', reativacao = 'NAO', antes = null, falta = '', depois = null }) => {
  await b.query(`DELETE FROM agendamentos WHERE cliente_id = $1`, [ID]); await b.query(`DELETE FROM relacionamento_envios WHERE cliente_id = $1`, [ID]); await b.query(`DELETE FROM clinica_ultimo_envio WHERE cliente_id = $1`, [ID]);
  await b.query(`UPDATE cadastro SET func_retorno = $2, func_reativacao = $3, func_falta = $4, retorno_prazo_dias = '30', reativacao_dias = '90' WHERE cliente_id = $1`, [ID, retorno, reativacao, falta]);
  const nova = (d, c, p) => b.query(`INSERT INTO agendamentos (cliente_id, paciente_id, nome_paciente, telefone_paciente, servico, inicio, fim, criado_em, conversa_id, conta_id, comparecimento, pesquisa_enviada_em)
    VALUES ($1, 'PAC-F', 'Paciente Inventado', '48900000001', 'Consulta', now() - make_interval(days => $2) - interval '1 hour', now() - make_interval(days => $2), now() - make_interval(days => $2 + 5), 5001, 1, $3,
      CASE WHEN $4::int IS NULL THEN NULL ELSE now() - make_interval(days => $4) END)`, [ID, d, c, p]);
  if (antes) await nova(antes.dias, antes.comparecimento, null);
  await nova(dias, comparecimento, pesquisaHa);
  if (depois) await nova(depois.dias, depois.comparecimento, null);
};
const quem11 = async () => (await b.query(q11, [[ID]])).rows.length;
const quem14 = async () => (await b.query(q14)).rows.filter(r => r.cliente_id === ID).map(r => r.tipo);
for (const c of ['', 'chegou']) {
  await caso({ dias: 1, comparecimento: c }); confere(`pesquisa: "${c}" recebe`, await quem11(), 1);
  await caso({ dias: 4, comparecimento: c, pesquisaHa: 3 }); confere(`Google: "${c}" recebe`, await quem14(), ['google']);
  await caso({ dias: 35, comparecimento: c, retorno: 'SIM' }); confere(`retorno: "${c}" recebe`, await quem14(), ['retorno']);
  await caso({ dias: 100, comparecimento: c, reativacao: 'SIM' }); confere(`convite para quem sumiu: "${c}" recebe`, await quem14(), ['reativacao']);
}
await caso({ dias: 1, comparecimento: 'faltou' }); confere('pesquisa: "faltou" não recebe', await quem11(), 0);
await caso({ dias: 4, comparecimento: 'faltou', pesquisaHa: 3 }); confere('Google: "faltou" não recebe', await quem14(), []);
await caso({ dias: 35, comparecimento: 'faltou', retorno: 'SIM' }); confere('retorno: a falta não conta como consulta', await quem14(), []);
await caso({ dias: 100, comparecimento: 'faltou', reativacao: 'SIM' }); confere('convite para quem sumiu: a falta não conta como consulta', await quem14(), []);
await caso({ dias: 3, comparecimento: 'faltou', retorno: 'SIM', antes: { dias: 35, comparecimento: 'chegou' } }); confere('retorno: vale a última consulta em que a pessoa veio', await quem14(), ['retorno']);
// O convite para remarcar a quem faltou (DEC-601, sql/363): só ligado, só no dia seguinte, uma vez, e não a quem já tem outra consulta.
await caso({ dias: 1, comparecimento: 'faltou', falta: 'SIM' }); confere('faltou ontem: recebe o convite', await quem14(), ['falta']);
await b.query(`DELETE FROM clinica_ultimo_envio WHERE cliente_id = $1`, [ID]); await b.query(`INSERT INTO relacionamento_envios (cliente_id, paciente_id, tipo, agendamento_id, status) SELECT $1, 'PAC-F', 'falta', id, 'enviado' FROM agendamentos WHERE cliente_id = $1`, [ID]);
confere('faltou ontem: uma vez só', await quem14(), []);
await caso({ dias: 1, comparecimento: 'faltou' }); confere('faltou ontem, com o convite desligado: não recebe', await quem14(), []);
await caso({ dias: 1, comparecimento: '', falta: 'SIM' }); confere('sem a marca "Faltou": não recebe', await quem14(), []);
await caso({ dias: 2, comparecimento: 'faltou', falta: 'SIM' }); confere('faltou anteontem: não recebe', await quem14(), []);
await caso({ dias: 1, comparecimento: 'faltou', falta: 'SIM', depois: { dias: -5, comparecimento: '' } }); confere('faltou ontem, mas já tem outra marcada: não recebe', await quem14(), []);
await b.query(`UPDATE pacientes SET nao_contatar_em = now() WHERE cliente_id = $1`, [ID]); await caso({ dias: 1, comparecimento: 'faltou', falta: 'SIM' }); confere('pediu para não receber: não recebe', await quem14(), []);
await b.query(`UPDATE pacientes SET nao_contatar_em = NULL, conversou_em = NULL WHERE cliente_id = $1`, [ID]); await caso({ dias: 1, comparecimento: 'faltou', falta: 'SIM' }); confere('nunca conversou com a clínica: não recebe', await quem14(), []);
await b.end(); await admin.query(`DROP DATABASE IF EXISTS ${BANCO} WITH (FORCE)`); await admin.end();
console.log(erros ? `${erros} erro(s)` : 'Tudo certo.'); process.exit(erros ? 1 : 0);
