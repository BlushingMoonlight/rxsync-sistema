// O trecho do Compose da cópia do banco (instalacao/copia.compose.yml, DEC-512) num Docker de verdade: ligar e tirar sem recriar o Postgres
// nem o n8n, a cópia, a prova, o banco reiniciado e recriado, o fim no meio e a volta inteira. À mão, não roda na CI (baixa o n8n inteiro).
// Só mexe no projeto "copiateste-rxsync"; só dados inventados. Com o Postgres local ligado (é de lá que vem o esquema).
// Uso: node scripts/rodar_cenarios.mjs --modelo && npm install --no-save yaml && node scripts/testar_copia_docker.mjs
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { spawnSync } from 'node:child_process';
import { parse, stringify } from 'yaml';
const P = 'copiateste-rxsync', raiz = fs.mkdtempSync(path.join(os.tmpdir(), 'copiateste-')), code = path.join(raiz, 'code'), arq = path.join(code, 'docker-compose.yml');
fs.mkdirSync(code); const copias = path.join(raiz, 'files/rxsync-copias');
const roda = (cmd, args, extra = {}) => { const r = spawnSync(cmd, args, { encoding: 'utf8', maxBuffer: 1 << 28, ...extra }); return { ok: r.status === 0, saida: (r.stdout || '') + (r.stderr || '') }; };
const d = (...a) => roda('docker', a);
const senha = 'Inventada-' + Math.random().toString(36).slice(2);
const env = { ...process.env, POSTGRES_USER: 'dono_inventado', POSTGRES_PASSWORD: senha, POSTGRES_DB: 'n8n_inventado', N8N_ENCRYPTION_KEY: 'inventada' };
const compose = (...a) => roda('docker', ['compose', '-p', P, '-f', 'docker-compose.yml', ...a], { cwd: code, env });
const sobe = () => compose('up', '-d', '--build', '--remove-orphans');   // o comando do Dokploy
let erros = 0; const ok = (c, m, extra = '') => { console.log(`${c ? '✓' : '✗'} ${m}`); if (!c) { erros++; console.log('    ' + String(extra).trim().split('\n').slice(-12).join('\n    ')); } };
const dorme = s => spawnSync('sleep', [String(s)]);
const espera = (f, s = 120) => { for (let i = 0; i < s; i += 2) { if (f()) return true; dorme(2); } return false; };
const PG = `${P}-rxsync-pg-1`, N8N = `${P}-n8n-1`, C = `${P}-rxsync-copia-1`;
const foto = n => d('inspect', '-f', '{{.Id}} {{.State.StartedAt}}', n).saida.trim();
const log = () => d('logs', C).saida;
const sql = (b, q) => d('exec', PG, 'psql', '-X', '-qAt', '-v', 'ON_ERROR_STOP=1', '-U', env.POSTGRES_USER, '-d', b, '-c', q).saida.trim();
const copia = (...a) => d('exec', C, 'sh', '/copia.sh', ...a);
const HOJE = `services:
  rxsync-pg:
    image: postgres:17-alpine
    restart: unless-stopped
    environment:
      - POSTGRES_USER=\${POSTGRES_USER}
      - POSTGRES_PASSWORD=\${POSTGRES_PASSWORD}
      - POSTGRES_DB=\${POSTGRES_DB}
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U \${POSTGRES_USER} -d \${POSTGRES_DB}"]
      start_period: 30s
      interval: 10s
      timeout: 5s
      retries: 5

  n8n:
    image: docker.n8n.io/n8nio/n8n:2.40.5
    restart: unless-stopped
    environment:
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=rxsync-pg
      - DB_POSTGRESDB_DATABASE=\${POSTGRES_DB}
      - DB_POSTGRESDB_USER=\${POSTGRES_USER}
      - DB_POSTGRESDB_PASSWORD=\${POSTGRES_PASSWORD}
      - N8N_ENCRYPTION_KEY=\${N8N_ENCRYPTION_KEY}
      - N8N_LISTEN_ADDRESS=0.0.0.0
    volumes:
      - n8n_data:/home/node/.n8n
    depends_on:
      rxsync-pg:
        condition: service_healthy

volumes:
  n8n_data:
  postgres_data:
`;
const TRECHO = fs.readFileSync('instalacao/copia.compose.yml', 'utf8');
const poe = c => c.replace('\nvolumes:\n', () => '\n' + TRECHO + 'volumes:\n');
const tira = c => c.replace(/  # >>> COMEÇO: a cópia do banco[\s\S]*  # <<< FIM: a cópia do banco\n/, '');
// O Dokploy lê o Compose colado e grava outro, sem os comentários: o teste passa pelo mesmo caminho.
const grava = c => fs.writeFileSync(arq, stringify(parse(c, { maxAliasCount: 10000, merge: true }), { lineWidth: 1000 }));
const COM = poe(HOJE);
try {
  if (d('ps', '-aq', '--filter', `label=com.docker.compose.project=${P}`).saida.trim()) throw new Error(`já existe o projeto ${P}`);
  console.log(d('compose', 'version').saida.trim());
  ok(COM !== HOJE && tira(COM) === HOJE, 'tirar o trecho devolve o Compose de antes, letra por letra');
  grava(HOJE); let r = sobe(); ok(r.ok, 'o Compose de hoje sobe', r.saida);
  ok(espera(() => sql(env.POSTGRES_DB, `SELECT to_regclass('public.workflow_entity') IS NOT NULL AND to_regclass('public.execution_data') IS NOT NULL`) === 't', 180), 'o n8n criou o banco dele', d('logs', N8N).saida);
  // o rxsync, do usuário dele, a partir do modelo
  for (const u of ['rxsync_n8n', 'rx_leitura']) sql('postgres', `CREATE ROLE ${u} LOGIN PASSWORD 'outra-inventada'`);
  sql('postgres', 'CREATE DATABASE rxsync OWNER rxsync_n8n TEMPLATE template0');
  const base = path.join(raiz, 'modelo.sql');
  roda('pg_dump', ['--no-owner', '-d', 'rx_modelo_cenarios', '-f', base], { env: { ...process.env, PGHOST: process.env.PGHOST || 'localhost', PGUSER: process.env.PGUSER || 'postgres' } });
  const pos = spawnSync('docker', ['exec', '-i', '-e', 'PGOPTIONS=-c role=rxsync_n8n', PG, 'psql', '-X', '-q', '-v', 'ON_ERROR_STOP=1', '-U', env.POSTGRES_USER, '-d', 'rxsync'], { input: fs.readFileSync(base), encoding: 'utf8', maxBuffer: 1 << 28 });
  ok(pos.status === 0, 'o banco rxsync no Postgres 17', pos.stderr);
  sql('postgres', 'REVOKE TEMPORARY ON DATABASE rxsync FROM PUBLIC');
  sql('rxsync', `SELECT rx_leitura_liberar()`);
  sql('rxsync', `INSERT INTO cadastro (cliente_id, status, ativo, nome_exibicao, email) VALUES ('CLI-A', 'Ativo', 'SIM', 'Clínica Inventada A', 'a@exemplo.invalid')`);
  sql('rxsync', `INSERT INTO pacientes (paciente_id, cliente_id, nome, telefone) SELECT 'P' || g, 'CLI-A', 'Paciente Inventado ' || g, '554899' || lpad(g::text, 7, '0') FROM generate_series(1, 100000) g`);
  dorme(3); const antes = [foto(PG), foto(N8N)].join('\n'); const iguais = () => [foto(PG), foto(N8N)].join('\n') === antes;

  // 1) ligar
  grava(COM); r = sobe(); ok(r.ok, 'o Compose com o trecho sobe', r.saida);
  ok(iguais(), 'ligar não recria nem reinicia o Postgres nem o n8n (mesmo id, mesmo StartedAt)', antes + '\n' + foto(PG) + '\n' + foto(N8N));
  ok(d('exec', C, 'cat', '/copia.sh').saida === fs.readFileSync('instalacao/copia.sh', 'utf8'), 'o programa chega inteiro ao contêiner, letra por letra');
  ok(espera(() => /A volta funciona/.test(log())), 'a primeira cópia sai e é provada sozinha', log());
  console.log(log().replace(/^/gm, '      '));
  ok(!/Inventad/.test(log()) && !log().includes(senha), 'o log não tem dado do banco nem a senha');
  const m = roda('sh', ['-c', `stat -c '%a %U' "${copias}" "${copias}"/*.dump`]).saida.trim().split('\n');
  ok(m.join() === '700 root,600 root,600 root', 'a pasta e os arquivos são só do root', m.join());
  ok(sql('rxsync', `SELECT copia_em IS NOT NULL AND falha = '' AND rx_copia_atraso() IS NULL FROM copias_banco`) === 't', 'a cópia boa fica anotada no banco, sem aviso');
  ok(sql('postgres', `SELECT count(*) FROM pg_database WHERE datname LIKE 'rxsync_%'`) === '0', 'nenhum banco sobrou da prova');
  const lim = d('inspect', '-f', '{{.HostConfig.Memory}} {{.HostConfig.NanoCpus}} {{range .Mounts}}{{.Type}}:{{.Destination}} {{end}}', C).saida.trim();
  ok(lim === '268435456 500000000 bind:/copias', 'os limites valem, e não sobra volume sem nome', lim);
  ok(/no password supplied|password authentication failed/.test(d('exec', '-e', 'PGPASSWORD=errada', C, 'psql', '-U', env.POSTGRES_USER, '-d', 'rxsync', '-c', 'SELECT 1').saida), 'a senha é conferida de verdade');

  // 2) o banco reinicia; o banco é recriado
  d('restart', PG); ok(espera(() => copia().ok, 60) && /Em dia/.test(copia().saida), 'o Postgres reiniciou: a tarefa continua, sem ninguém mexer');
  const idC = foto(C); compose('up', '-d', '--force-recreate', '--no-deps', 'rxsync-pg');
  ok(espera(() => copia().ok, 60) && foto(C) === idC, 'o Postgres foi recriado: a tarefa continua no mesmo contêiner', copia().saida);
  // com o banco parado, o contêiner espera e volta
  d('stop', PG); d('restart', C); ok(espera(() => /O banco não responde/.test(log().split('A volta funciona').pop()), 30), 'com o banco parado, a cópia espera', log());
  d('start', PG); ok(espera(() => /Em dia/.test(log().split('O banco não responde').pop()), 60), 'o banco voltou: a cópia segue sozinha', log());

  // 3) o fim no meio de uma cópia e no meio de uma prova
  const apagaCopias = () => d('exec', C, 'sh', '-c', 'rm -f /copias/*.dump /copias/.prova');
  apagaCopias(); sql('rxsync', `CREATE TABLE teste_peso AS SELECT g, md5(g::text) || md5((g + 1)::text) || md5((g + 2)::text) AS t FROM generate_series(1, 3000000) g`);
  sql('rxsync', 'ALTER TABLE teste_peso OWNER TO rxsync_n8n');
  d('restart', C); ok(espera(() => fs.readdirSync(copias).some(f => /^rxsync.*parcial$/.test(f)), 60), 'uma cópia maior no meio');
  let t = Date.now(); d('stop', C); let s = (Date.now() - t) / 1000;
  ok(s < 15 && !fs.readdirSync(copias).some(f => /^rxsync.*\.dump$/.test(f)), `parado no meio da cópia: sai em ${s.toFixed(1)} s, sem cópia pela metade`);
  d('start', C); ok(espera(() => sql('postgres', `SELECT count(*) FROM pg_database WHERE datname LIKE 'rxsync_volta_%'`) === '1', 120), 'religado, a cópia sai e a prova começa', log());
  dorme(2); t = Date.now(); d('stop', C); s = (Date.now() - t) / 1000;
  ok(s < 25 && sql('postgres', `SELECT count(*) FROM pg_database WHERE datname LIKE 'rxsync_volta_%'`) === '0', `parado no meio da prova: sai em ${s.toFixed(1)} s, sem deixar banco`);
  d('start', C); espera(() => sql('postgres', `SELECT count(*) FROM pg_database WHERE datname LIKE 'rxsync_volta_%'`) === '1', 60); dorme(2); d('kill', C);
  ok(sql('postgres', `SELECT count(*) FROM pg_database WHERE datname LIKE 'rxsync_volta_%'`) === '1', 'morto de vez no meio da prova, o banco dela sobra');
  const provas = (log().match(/A volta funciona/g) || []).length;
  d('start', C); ok(espera(() => (log().match(/A volta funciona/g) || []).length > provas, 180) && sql('postgres', `SELECT count(*) FROM pg_database WHERE datname LIKE 'rxsync_volta_%'`) === '0', 'e a rodada seguinte apaga a sobra e prova de novo', log());
  ok(d('inspect', '-f', '{{.State.OOMKilled}}', C).saida.trim() === 'false', 'sem faltar memória, com um banco de uns 400 MB');

  // a prova que falha: aviso, sem repetir a cada rodada nem dado no log; a cópia seguinte é provada e o aviso sai
  apagaCopias(); sql('rxsync', 'DROP TABLE teste_peso'); sql('rxsync', 'ALTER FUNCTION rx_copia_tirar RENAME TO fora_do_lugar');
  const falhas = () => (log().match(/A PROVA DA VOLTA FALHOU/g) || []).length, desde = () => sql('rxsync', 'SELECT prova_falha_em FROM copias_banco');
  d('restart', C); ok(espera(() => falhas() === 1 && desde() !== '') && /a prova da volta falhou/.test(sql('rxsync', 'SELECT rx_copia_atraso()')), 'a prova que falha fica no banco e vira aviso', log());
  const d1 = desde(), rodadas = () => (log().match(/Em dia/g) || []).length, r0 = rodadas();
  d('restart', C); ok(espera(() => rodadas() > r0) && (dorme(3), falhas() === 1) && desde() === d1 && !/Inventad/.test(log()), 'a rodada seguinte não prova a mesma cópia de novo nem muda a data', log());
  sql('rxsync', 'ALTER FUNCTION fora_do_lugar RENAME TO rx_copia_tirar');
  // a cópia que falhou passa a ser de 3 dias atrás: sai uma nova
  d('exec', C, 'sh', '-c', 'cd /copias && dia=$(date -d @$(($(date +%s) - 259200)) +%Y%m%d) && for f in rxsync n8n; do mv $f-*.dump $f-$dia.dump; done && echo "falhou rxsync-$dia.dump" > .prova');
  d('restart', C); ok(espera(() => /Prova da volta: boa/.test(copia('listar').saida) && desde() === '') && sql('rxsync', 'SELECT rx_copia_atraso() IS NULL') === 't', 'a cópia seguinte é provada, e o aviso sai', log());

  // 4) a volta inteira pelo terminal do rxsync-copia
  sql('rxsync', `SELECT rx_paciente_excluir('CLI-A', 'P7'); `); sql('rxsync', `INSERT INTO pacientes (paciente_id, cliente_id, nome) VALUES ('P-DEPOIS', 'CLI-A', 'Chegou depois')`);
  r = copia('voltar'); const v = (r.saida.match(/rxsync_volta_\d{14}/) || [])[0];
  ok(r.ok && /saíram de novo: 1\./.test(r.saida) && r.saida.includes(`sh /copia.sh usar ${v}`) && !/ATENÇÃO/.test(r.saida), 'voltar', r.saida);
  r = copia('usar', v); const guardado = (r.saida.match(/rxsync_antes_\d{14}/) || [])[0];
  ok(r.ok && sql('rxsync', `SELECT count(*) FROM pacientes WHERE paciente_id IN ('P7', 'P-DEPOIS')`) === '0', 'usar: o banco é o da cópia, sem o paciente apagado', r.saida);
  ok(copia('listar').saida.includes(guardado) && /Prova da volta: boa/.test(copia('listar').saida), 'listar', copia('listar').saida);
  ok(copia('apagar', guardado).ok && !copia('listar').saida.includes('rxsync_antes'), 'apagar');

  // 5) falhando sem parar, a cópia não derruba ninguém
  dorme(3); const pg2 = foto(PG), n2 = foto(N8N);
  grava(COM.replace('PGPASSWORD: ${POSTGRES_PASSWORD}', 'PGPASSWORD: errada')); r = sobe();
  ok(r.ok && espera(() => /ERRO: o banco não respondeu/.test(log()), 30) && foto(PG) === pg2 && foto(N8N) === n2, 'com a senha errada, só ela falha, com o motivo no log; o Postgres e o n8n seguem', r.saida + log());

  // 6) desfazer
  const guardadas = fs.readdirSync(copias).join(); grava(tira(COM)); r = sobe();
  ok(r.ok && foto(PG) === pg2 && foto(N8N) === n2 && !d('inspect', C).ok, 'tirar o trecho: a cópia some; o Postgres e o n8n, sem recriar nem reiniciar', r.saida);
  ok(fs.readdirSync(copias).join() === guardadas && /\.dump/.test(guardadas), 'as cópias continuam na pasta');

  // 7) a troca para o jeito oficial (Schedules, dentro do rxsync-pg), com as mesmas cópias
  fs.copyFileSync('instalacao/copia.sh', path.join(copias, 'copia.sh'));
  grava(HOJE.replace('/var/lib/postgresql/data\n', '/var/lib/postgresql/data\n      - ../files/rxsync-copias:/copias\n')); r = sobe();
  const oficial = (...a) => d('exec', '-e', 'CALADO=1', PG, 'sh', '/copias/copia.sh', ...a);
  ok(r.ok && espera(() => /Em dia/.test(oficial().saida), 60) && /A volta funciona/.test(oficial('provar').saida), 'o jeito oficial: o mesmo programa no rxsync-pg acha as cópias, e a prova passa', oficial().saida);
} catch (e) { erros++; console.log('✗ ' + e.message); } finally {
  if (!process.argv.includes('--deixar')) { compose('down', '-v', '--remove-orphans'); fs.rmSync(raiz, { recursive: true, force: true }); }
}
console.log(erros ? `${erros} conferência(s) falharam.` : 'O trecho da cópia no Compose: tudo certo.');
process.exit(erros ? 1 : 0);
