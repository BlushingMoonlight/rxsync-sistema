// Os números do mapa (docs/mapa/README.md, seção "Números"), contados do código, para ninguém recontar à mão.
// Quem usa: quem mexe no mapa. Não roda na CI: um número de ontem não pode barrar o PR de hoje; o bloco leva a data.
// Uso: node scripts/numeros_mapa.mjs            (mostra)
//      node scripts/numeros_mapa.mjs --gravar   (regrava o bloco entre as marcas "numeros" do README do mapa)
// As tabelas, as funções e os gatilhos saem do banco-modelo dos cenários, só num Postgres LOCAL:
//   node scripts/rodar_cenarios.mjs --modelo    (antes, para o modelo ter todos os sql/)
import fs from 'node:fs';
const PAGINA = 'docs/mapa/README.md', COMECO = '<!-- numeros: começo (node scripts/numeros_mapa.mjs --gravar) -->', FIM = '<!-- numeros: fim -->';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
const lista = (pasta, re) => fs.readdirSync(pasta).filter(f => re.test(f)).sort();
const wfs = lista('n8n', /\.json$/), nos = wfs.reduce((n, f) => n + JSON.parse(fs.readFileSync('n8n/' + f, 'utf8')).nodes.filter(x => !x.type.endsWith('stickyNote')).length, 0);
const sql = lista('sql', /^\d{3}_.*\.sql$/), casos = lista('scripts/cenarios', /\.json$/), casosSql = lista('scripts/cenarios', /\.sql$/);
let banco;
try {
  const pg = (await import('pg')).default;
  const c = new pg.Client({ host, port: Number(process.env.PGPORT || 5432), user: process.env.PGUSER || 'postgres', database: 'rx_modelo_cenarios' });
  await c.connect();
  // Fora as funções das extensões (o pgcrypto), que não são da RXSync.
  banco = (await c.query(`SELECT
    (SELECT count(*)::int FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE') AS tabelas,
    (SELECT count(*)::int FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND p.prokind = 'f'
       AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')) AS funcoes,
    (SELECT count(*)::int FROM pg_trigger t JOIN pg_class k ON k.oid = t.tgrelid WHERE NOT t.tgisinternal AND k.relnamespace = 'public'::regnamespace) AS gatilhos`)).rows[0];
  await c.end();
} catch (e) { console.log('Sem o banco-modelo local (' + (e.code || e.message) + '): rode "node scripts/rodar_cenarios.mjs --modelo" num Postgres local.'); process.exit(1); }
const mil = n => String(n).replace(/\B(?=(\d{3})+$)/g, '.');
const hoje = new Date().toLocaleDateString('pt-BR', { timeZone: 'America/Sao_Paulo' });
const faixa = `do ${wfs[0].slice(0, 2)} ao ${wfs.at(-1).slice(0, 2)}`;
const bloco = [COMECO, `Contados em ${hoje} (até o \`sql/${sql.at(-1).slice(0, 3)}\`).`, '', '| O quê | Quantos |', '|---|---|',
  `| Workflows no n8n | ${wfs.length} (${faixa}, com faixas vagas) |`, `| Nós dos workflows, sem as notas | ${mil(nos)} |`,
  `| Tabelas no Postgres | ${banco.tabelas} |`, `| Funções no Postgres, fora as do \`pgcrypto\` | ${banco.funcoes} |`, `| Gatilhos | ${banco.gatilhos} |`,
  `| SQL numerados em \`sql/\` | ${sql.length} (mais ${lista('sql/historico', /\.sql$/).length} do histórico) |`,
  `| Cenários do simulador | ${mil(casos.length)} |`, `| SQL de cenário | ${casosSql.length} (${casosSql.filter(f => f.endsWith('_teste.sql')).length} são testes) |`,
  `| Scripts daqui | ${lista('scripts', /\.mjs$/).length} |`, `| Actions daqui | ${lista('.github/workflows', /\.yml$/).length} |`, FIM].join('\n');
if (!process.argv.includes('--gravar')) { console.log(bloco); process.exit(0); }
const s = fs.readFileSync(PAGINA, 'utf8'), i = s.indexOf(COMECO), f = s.indexOf(FIM);
if (i < 0 || f < i) { console.log(`Não achei as marcas "numeros" em ${PAGINA}.`); process.exit(1); }
fs.writeFileSync(PAGINA, s.slice(0, i) + bloco + s.slice(f + FIM.length)); console.log('Gravado: ' + PAGINA);
