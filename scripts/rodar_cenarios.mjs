// Roda os cenários do simulador (scripts/cenarios/*.json) num Postgres LOCAL, cada um num banco novo.
// Para cada cenário: copia o banco-modelo (criado uma vez com --modelo: instalacao, sql/historico e sql/, em ordem),
// aplica os dados de teste que o "_sobre" pede ("antes: psql -f ... -c '...'"), roda o simulador e confere:
//   "_espera": textos que precisam aparecer na saída; "_nao_espera": textos que não podem aparecer;
//   "_ambiente": variáveis só deste cenário (ex.: {"SIMULAR_SEM_CRYPTO": "1"}, o n8n sem o crypto);
//   "_sessao": "CLI-X" (ou uma lista): depois dos dados de teste, cria a sessão do painel do dono daquela clínica (e o
//      dono, se a clínica ainda não tiver um), com o valor fixo SESSAO_TESTE; o cenário manda esse valor no cabeçalho
//      x-rxsync-painel. O painel só entra pela sessão (sql/100, DEC-212): é assim que os cenários entram como dono;
//   "_depois_sql": consulta rodada no fim (o resultado entra na saída como "Banco depois: ...", para conferir o que ficou gravado).
// Datas relativas (para o cenário não "vencer" quando a data passa): no cenário e nos .sql de dados que ele pede, os
// marcadores abaixo viram datas antes de rodar. A ÂNCORA é a primeira segunda-feira a pelo menos 14 dias de hoje
// (Brasília) cuja semana (segunda a domingo) não tem feriado nacional (feriado_nome do banco-modelo): o dia da semana
// fica o mesmo de sempre e nenhum feriado muda os horários livres.
//   @DIA+N@ ou @DIA-N@: a âncora mais (ou menos) N dias, em AAAA-MM-DD;   @DM+N@: o mesmo dia em DD/MM;
//   @DMA+N@: o mesmo dia em DD/MM/AAAA;   "@EPOCH-N@": agora menos N dias, em segundos Unix, como número (as aspas saem;
//   o last_activity_at do Chatwoot); "@EPOCHH-N@": o mesmo em horas (a pausa de 12 horas do 10, DEC-272); "@EPOCHM-N@": em minutos (DEC-587). Marcador escrito errado (sem o @ do fim, por exemplo) é falha. Nunca ponha marcador num
//   .sql que um *_teste.sql inclua (esses rodam no psql puro, sem a troca).
// @TERMOS@: a versão dos Termos mais nova do banco-modelo (rx_termos_vigente()), para o cenário não depender de uma
//   versão fixa e não quebrar quando uma versão nova passa a valer (DEC-339).
// Cenário sem "_espera" é falha: ele rodaria sem conferir nada e passaria sempre (só "_nao_espera" também passaria
// com o workflow parado no primeiro nó). Nunca roda fora de um banco local.
// Uso: node scripts/rodar_cenarios.mjs --modelo            (recria o banco-modelo a partir dos SQL)
//      node scripts/rodar_cenarios.mjs [prefixo] [--mostrar] [--saida=pasta]   (ex.: 31_ ou 04_metricas)
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { execFileSync } from 'node:child_process';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
let pg; try { pg = (await import('pg')).default; } catch { console.log('Falta o pacote pg. Rode: npm install --no-save pg'); process.exit(1); }
const MODELO = 'rx_modelo_cenarios', TESTE = 'rx_cenario';
// A sessão do painel dos cenários ("_sessao"): 64 letras de 0 a f, como a de verdade; só vale no banco local do teste.
const SESSAO_TESTE = '5e55a0' + '0'.repeat(58);
const conectar = async banco => { const c = new pg.Client({ host, port: Number(process.env.PGPORT || 5432), user: process.env.PGUSER || 'postgres', database: banco }); await c.connect(); return c; };
const args = process.argv.slice(2);
const admin = await conectar('postgres');
const recriar = async (nome, modelo) => { await admin.query(`DROP DATABASE IF EXISTS ${nome} WITH (FORCE)`); await admin.query(`CREATE DATABASE ${nome}${modelo ? ' TEMPLATE ' + modelo : ''}`); };
if (args.includes('--modelo')) {
  await recriar(MODELO);
  execFileSync('node', ['scripts/simular_workflow.mjs', '--preparar'], { env: { ...process.env, PGDATABASE: MODELO }, stdio: 'inherit' });
  await admin.end(); process.exit(0);
}
const filtro = args.find(a => !a.startsWith('--')) || '';
const pasta = (args.find(a => a.startsWith('--saida=')) || '').slice(8);
if (pasta) fs.mkdirSync(pasta, { recursive: true });
let termosVigente = '';
const ancora = await (async () => {
  const db = await conectar(MODELO);
  try {
    termosVigente = (await db.query(`SELECT rx_termos_vigente()->>'versao' AS v`)).rows[0]?.v || '';
    return (await db.query(`SELECT to_char(s, 'YYYY-MM-DD') AS d FROM generate_series(
        (now() AT TIME ZONE 'America/Sao_Paulo')::date + 14, (now() AT TIME ZONE 'America/Sao_Paulo')::date + 400, interval '1 day') s
      WHERE extract(isodow FROM s) = 1 AND NOT EXISTS (SELECT 1 FROM generate_series(0, 6) k WHERE feriado_nome('', (s + k * interval '1 day')::date) IS NOT NULL)
      ORDER BY s LIMIT 1`)).rows[0]?.d;
  } finally { await db.end(); }
})();
if (!ancora) { console.log('Nenhuma semana sem feriado nacional nos próximos 400 dias: a âncora das datas relativas não existe.'); process.exit(1); }
const dia = n => { const d = new Date(ancora + 'T12:00:00Z'); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); };
if (!termosVigente) { console.log('O banco-modelo não tem versão dos Termos vigente: o marcador @TERMOS@ não tem valor.'); process.exit(1); }
const datas = t => t
  .replace(/@TERMOS@/g, termosVigente)
  .replace(/@DIA([+-]\d+)@/g, (_, n) => dia(+n))
  .replace(/@DM([+-]\d+)@/g, (_, n) => dia(+n).slice(8, 10) + '/' + dia(+n).slice(5, 7))
  .replace(/@DMA([+-]\d+)@/g, (_, n) => { const x = dia(+n); return x.slice(8, 10) + '/' + x.slice(5, 7) + '/' + x.slice(0, 4); })
  .replace(/"@EPOCH([+-]\d+)@"/g, (_, n) => String(Math.floor(Date.now() / 1000) + Number(n) * 86400))
  .replace(/"@EPOCHH([+-]\d+)@"/g, (_, n) => String(Math.floor(Date.now() / 1000) + Number(n) * 3600))
  .replace(/"@EPOCHM([+-]\d+)@"/g, (_, n) => String(Math.floor(Date.now() / 1000) + Number(n) * 60));
const resolvidos = fs.mkdtempSync(path.join(os.tmpdir(), 'rx-cenarios-'));
process.on('exit', () => fs.rmSync(resolvidos, { recursive: true, force: true }));
const sobrouMarcador = t => (t.match(/@TERMOS?@?|@(DIA|DMA|DM|EPOCHH|EPOCHM|EPOCH)[+-]\d*@?/) || [])[0];
const arquivos = fs.readdirSync('scripts/cenarios').filter(f => f.endsWith('.json') && f.startsWith(filtro)).sort();
let falhas = 0, conferidos = 0;
for (const f of arquivos) {
  const texto = datas(fs.readFileSync(path.join('scripts/cenarios', f), 'utf8'));
  if (sobrouMarcador(texto)) { falhas++; console.log(`✗ ${f}\n    marcador de data escrito errado: ${sobrouMarcador(texto)}`); continue; }
  const c = JSON.parse(texto);
  const arquivoCenario = path.join(resolvidos, f); fs.writeFileSync(arquivoCenario, texto);
  const sobre = String(c._sobre || '');
  // "(antes: psql -f a.sql -c "SQL" -c 'SQL')": lido token a token, para um ")" dentro do SQL entre aspas não cortar.
  const preparo = { f: [], c: [] };
  let pos = sobre.indexOf('(antes: ');
  if (pos >= 0) {
    pos += 8;
    while (pos < sobre.length) {
      const resto = sobre.slice(pos); let m;
      if ((m = resto.match(/^\s+|^psql\b/))) pos += m[0].length;
      else if ((m = resto.match(/^-f (\S+\.sql)/))) { preparo.f.push(m[1]); pos += m[0].length; }
      else if ((m = resto.match(/^-c \\?"([\s\S]*?)\\?"(?=\s|\)|$)/)) || (m = resto.match(/^-c '([^']*)'/))) { preparo.c.push(m[1]); pos += m[0].length; }
      else if (resto.startsWith(')')) break;
      else pos += (resto.match(/^[^\s)]+/) || [' '])[0].length;   // palavras soltas ("e depois") são puladas
    }
  }
  // Workflow do cenário: pelo número no começo do nome do arquivo.
  const num = f.slice(0, 2);
  const wf = fs.readdirSync('n8n').find(x => x.startsWith(num + ' - '));
  // Sem o workflow (saiu ou mudou de número), o cenário não roda: é falha, não "pulado" (senão o PR fica verde sem conferir
  // nada; pente fino da camada 5, G-01).
  if (!wf) { falhas++; console.log(`✗ ${f}\n    sem o workflow ${num} na pasta n8n/: o cenário não roda (apague o cenário junto com o workflow, ou corrija o número)`); continue; }
  await recriar(TESTE, MODELO);
  const db = await conectar(TESTE);
  try {
    for (const f of preparo.f) { const sql = datas(fs.readFileSync(f, 'utf8')); if (sobrouMarcador(sql)) throw new Error(`${f}: marcador de data escrito errado: ${sobrouMarcador(sql)}`); await db.query(sql); }
    for (const c of preparo.c) await db.query(c);
    // "_sessao": a sessão do dono (SESSAO_TESTE), para os cenários do painel (DEC-212). Uma clínica por sessão: a segunda
    // clínica da lista ganha a sessão seguinte (o último dígito muda).
    for (const [i, cli] of [].concat(c._sessao || []).entries()) {
      await db.query(`INSERT INTO painel_usuarios (cliente_id, email, papel, senha_hash, senha_em)
        SELECT $1::text, 'dono.cenario.' || lower($1::text) || '@teste.test', 'dono', 'sem-senha-de-verdade', now()
         WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE cliente_id = $1::text AND papel = 'dono' AND desativado_em IS NULL)`, [cli]);
      await db.query(`INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
        SELECT rx_central_sha($2::text), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios
         WHERE cliente_id = $1::text AND papel = 'dono' AND desativado_em IS NULL ORDER BY id LIMIT 1`, [cli, SESSAO_TESTE.slice(0, 63) + String(i)]);
    }
  } finally { await db.end(); }
  let saida;
  try { saida = execFileSync('node', ['scripts/simular_workflow.mjs', path.join('n8n', wf), '--cenario=' + arquivoCenario], { env: { ...process.env, PGDATABASE: TESTE, ...(c._ambiente || {}) }, encoding: 'utf8', maxBuffer: 64 << 20 }); }
  catch (e) { saida = String(e.stdout || '') + String(e.stderr || ''); }
  if (c._depois_sql) {
    const db2 = await conectar(TESTE);
    try { saida += 'Banco depois: ' + JSON.stringify((await db2.query(c._depois_sql)).rows) + '\n'; } catch (e) { saida += 'Banco depois: erro ' + e.message + '\n'; }
    finally { await db2.end(); }
  }
  if (pasta) fs.writeFileSync(path.join(pasta, f.replace(/\.json$/, '.txt')), saida);
  const espera = [].concat(c._espera || []), nao = [].concat(c._nao_espera || []);
  if (!espera.length) {
    falhas++;
    console.log(`✗ ${f}\n    sem "_espera": o cenário roda, mas não confere nada (diga o que precisa aparecer na saída)`);
    if (args.includes('--mostrar')) console.log(saida.split('\n').map(l => '    | ' + l.slice(0, 300)).join('\n'));
  } else {
    conferidos++;
    const faltou = espera.filter(t => !saida.includes(t)), sobrou = nao.filter(t => saida.includes(t));
    if (faltou.length || sobrou.length) { falhas++; console.log(`✗ ${f}\n${faltou.map(t => '    faltou: ' + t).join('\n')}${sobrou.map(t => '\n    não podia aparecer: ' + t).join('')}\n${saida.split('\n').map(l => '    | ' + l.slice(0, 400)).join('\n')}`); }
    else console.log(`✓ ${f}`);
  }
}
await admin.query(`DROP DATABASE IF EXISTS ${TESTE} WITH (FORCE)`); await admin.end();
console.log(`${arquivos.length} cenário(s); ${conferidos} com resultado esperado; ${falhas ? falhas + ' falha(s).' : 'nenhuma falha.'}`);
process.exit(falhas ? 1 : 0);
