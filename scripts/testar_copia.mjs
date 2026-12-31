// O teste da cópia do banco (instalacao/copia.sh e os sql/289 e 292, DEC-511 e DEC-512): a cópia, a volta conferida tabela por tabela, quem foi apagado que não
// volta, a troca, o prazo de guarda e as falhas. Num Postgres LOCAL, a partir do banco-modelo dos cenários; só dados inventados.
// Cria e apaga os bancos "rxsync" e "n8n_teste_copia": recusa se já houver um "rxsync" que não seja deste teste.
// Uso: node scripts/rodar_cenarios.mjs --modelo && node scripts/testar_copia.mjs
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { spawnSync } from 'node:child_process';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'copia-')), falsos = fs.mkdtempSync(path.join(os.tmpdir(), 'copia-falsos-'));
const ENV = { ...process.env, PGHOST: host, PGUSER: process.env.PGUSER || 'postgres' };
const roda = (cmd, args, env = {}) => { const r = spawnSync(cmd, args, { encoding: 'utf8', env: { ...ENV, ...env }, maxBuffer: 1 << 28 }); return { ok: r.status === 0, saida: (r.stdout || '') + (r.stderr || '') }; };
const sql = (banco, q) => { const r = roda('psql', ['-X', '-q', '-At', '-v', 'ON_ERROR_STOP=1', '-d', banco, '-c', q]); if (!r.ok) throw new Error(r.saida); return r.saida.trim(); };
const copia = (args = [], env = {}) => roda('sh', ['instalacao/copia.sh', ...args], { COPIAS: pasta, POSTGRES_USER: ENV.PGUSER, POSTGRES_DB: 'n8n_teste_copia', ...env });
// Em produção, o pg_dump é o do contêiner do banco, da mesma versão. Aqui, a máquina pode ter um cliente mais novo (a do GitHub tem), e a
// cópia de um não volta no outro: vale o da versão do banco.
const versao = sql('postgres', `SELECT current_setting('server_version_num')::int / 10000`), daVersao = `/usr/lib/postgresql/${versao}/bin`;
if (fs.existsSync(path.join(daVersao, 'pg_dump'))) { process.env.PATH = daVersao + ':' + process.env.PATH; ENV.PATH = process.env.PATH; }
const doCliente = roda('pg_dump', ['--version']).saida.trim();
if (!doCliente.includes(`) ${versao}.`)) { console.log(`O banco é o Postgres ${versao} e o ${doCliente} é de outra versão: instale o postgresql-client-${versao}.`); process.exit(1); }
let erros = 0;
const ok = (c, msg, extra = '') => { console.log(`${c ? '✓' : '✗'} ${msg}`); if (!c) { erros++; if (extra) console.log('    ' + extra.trim().split('\n').slice(-6).join('\n    ')); } };
const bancos = () => sql('postgres', `SELECT datname FROM pg_database WHERE datname ~ '^rxsync_(volta|antes)_'`).split('\n').filter(Boolean);
const arquivos = () => fs.readdirSync(pasta).filter(f => f.endsWith('.dump') || f.endsWith('.parcial')).sort();
const dia = n => sql('postgres', `SELECT to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date - ${n}, 'YYYYMMDD')`);
const mudaDia = (de, para) => { for (const b of ['rxsync', 'n8n']) fs.renameSync(path.join(pasta, `${b}-${dia(de)}.dump`), path.join(pasta, `${b}-${dia(para)}.dump`)); };
const falso = (nome, corpo) => { fs.writeFileSync(path.join(falsos, nome), '#!/bin/sh\n' + corpo + '\n', { mode: 0o755 }); };
const comFalso = () => ({ PATH: falsos + ':' + process.env.PATH });
// O conteúdo de cada tabela, menos a do registro da própria cópia: a contagem e um resumo das linhas, sem ordem.
const conteudo = b => sql(b, `SELECT string_agg(format('SELECT %L || count(*) || '' '' || COALESCE(md5(string_agg(md5(t::text), '''' ORDER BY md5(t::text))), '''') FROM public.%I t', tablename || ' ', tablename), ' UNION ALL ' ORDER BY tablename) FROM pg_tables WHERE schemaname = 'public' AND tablename <> 'copias_banco'`);
const fotoDe = b => sql(b, conteudo(b) + ' ORDER BY 1');
const estrutura = b => roda('pg_dump', ['-s', '--restrict-key=teste', '-d', b]).saida.replace(/^\\(un)?restrict.*$/gm, '');
const limpa = () => { for (const b of [...bancos(), 'rxsync', 'n8n_teste_copia']) sql('postgres', `DROP DATABASE IF EXISTS ${b} WITH (FORCE)`); };
const criados = [];   // os usuários que este teste criou: saem no fim (os testes da leitura criam o rx_leitura deles)
const MARCA = 'teste da copia';
const dono = sql('postgres', `SELECT COALESCE((SELECT shobj_description(oid, 'pg_database') FROM pg_database WHERE datname = 'rxsync'), CASE WHEN EXISTS (SELECT 1 FROM pg_database WHERE datname = 'rxsync') THEN 'outro' ELSE '' END)`);
if (dono && dono !== MARCA) { console.log('Já existe um banco "rxsync" que não é deste teste: nada foi feito.'); process.exit(1); }

try {
  limpa();
  for (const u of ['rxsync_n8n', 'rx_leitura']) if (!sql('postgres', `SELECT 1 FROM pg_roles WHERE rolname = '${u}'`)) { sql('postgres', `CREATE ROLE ${u} LOGIN`); criados.push(u); }
  // o "rxsync" como em produção: tudo do usuário rxsync_n8n
  const base = path.join(falsos, 'modelo.dump');
  roda('pg_dump', ['-Fc', '-d', 'rx_modelo_cenarios', '-f', base]);
  sql('postgres', 'CREATE DATABASE rxsync OWNER rxsync_n8n TEMPLATE template0'); sql('postgres', `COMMENT ON DATABASE rxsync IS '${MARCA}'`);
  ok(roda('pg_restore', ['--exit-on-error', '--no-owner', '--role=rxsync_n8n', '-d', 'rxsync', base]).ok, 'o banco de teste, com o esquema inteiro, do usuário rxsync_n8n');
  sql('postgres', 'REVOKE TEMPORARY ON DATABASE rxsync FROM PUBLIC');   // como o sql/194 deixou
  const temp = b => sql('postgres', `SELECT has_database_privilege('rx_leitura', '${b}', 'TEMP') || ' ' || has_database_privilege('rx_leitura', '${b}', 'CONNECT')`);
  sql('rxsync', `SELECT rx_leitura_liberar();
    INSERT INTO cadastro (cliente_id, status, ativo, nome_exibicao, email) VALUES ('CLI-A', 'Ativo', 'SIM', 'Clínica Inventada A', 'a@exemplo.invalid'), ('CLI-B', 'Ativo', 'SIM', 'Clínica Inventada B', 'b@exemplo.invalid'),
      ('CLI-C', 'Ativo', 'SIM', 'Clínica Inventada C', 'c@exemplo.invalid');
    INSERT INTO faq (categoria, pergunta, resposta) VALUES ('onb-CLI-B-1', 'Pergunta', 'Resposta com "aspas", \\barra e tab	aqui');
    INSERT INTO pacientes (paciente_id, cliente_id, nome, telefone) SELECT 'P' || g, CASE WHEN g <= 300 THEN 'CLI-A' WHEN g <= 400 THEN 'CLI-B' ELSE 'CLI-C' END, 'Paciente ' || g, '55489999' || lpad(g::text, 5, '0') FROM generate_series(1, 500) g;
    INSERT INTO agendamentos (cliente_id, paciente_id, nome_paciente, telefone_paciente, servico, inicio, fim)
      SELECT cliente_id, paciente_id, nome, telefone, 'Consulta', now() + interval '3 days', now() + interval '3 days 30 minutes' FROM pacientes;`);
  sql('postgres', 'CREATE DATABASE n8n_teste_copia');
  sql('n8n_teste_copia', `CREATE TABLE workflow_entity (id text PRIMARY KEY); INSERT INTO workflow_entity VALUES ('w1');
    CREATE TABLE execution_entity (id int PRIMARY KEY); CREATE TABLE execution_data ("executionId" int REFERENCES execution_entity, data text); INSERT INTO execution_entity VALUES (1); INSERT INTO execution_data VALUES (1, 'dado de paciente inventado');`);

  // 1) a primeira cópia e a volta, tabela por tabela
  // a clínica C foi apagada antes da cópia e voltou depois, com dados novos: eles ficam
  sql('rxsync', `INSERT INTO clinicas_exclusoes VALUES ('CLI-C', now() - interval '1 day')`);
  const antes = fotoDe('rxsync'), esquema = estrutura('rxsync');
  let r = copia();
  ok(r.ok && arquivos().join() === `n8n-${dia(0)}.dump,rxsync-${dia(0)}.dump`, 'a primeira rodada faz as duas cópias', r.saida);
  ok(fs.readdirSync(pasta).filter(f => !f.startsWith('.')).every(f => (fs.statSync(path.join(pasta, f)).mode & 0o77) === 0), 'só o dono lê os arquivos');
  ok(sql('rxsync', 'SELECT copia_em IS NOT NULL AND falha = \'\' AND rx_copia_atraso() IS NULL FROM copias_banco') === 't', 'a cópia boa fica anotada, sem aviso');
  r = copia(['voltar']);
  let [v] = bancos();
  ok(r.ok && !!v && fotoDe(v) === antes, `a volta traz as ${antes.split('\n').length} tabelas iguais, linha por linha`, r.saida);
  ok(esquema.length > 1e5 && estrutura(v) === esquema, 'a estrutura, as funções, os donos e as permissões voltam iguais');
  ok(temp('rxsync') === 'false true' && temp(v) === 'false true' && !/ATENÇÃO/.test(r.saida), 'as permissões do próprio banco voltam (a tabela temporária fechada para o rx_leitura)', temp(v));
  ok(copia(['listar']).saida.includes(v), 'o listar diz o nome do banco que sobrou');
  ok(copia(['apagar', v]).ok && bancos().length === 0, 'o banco da volta se apaga pelo script');
  sql('postgres', 'CREATE DATABASE rxsync_volta_20200101000000');
  ok(roda('pg_restore', ['--exit-on-error', '-d', 'rxsync_volta_20200101000000', path.join(pasta, `n8n-${dia(0)}.dump`)]).ok
    && sql('rxsync_volta_20200101000000', `SELECT (SELECT count(*) FROM workflow_entity) || ' ' || (SELECT count(*) FROM execution_entity) || ' ' || (SELECT count(*) FROM execution_data)`) === '1 0 0', 'o banco do n8n volta, sem as execuções');
  ok(/sobrou de uma volta.*rxsync_volta_20200101000000/.test(sql('rxsync', 'SELECT rx_copia_atraso()')), 'banco de uma volta esquecido há mais de 7 dias vira aviso');
  copia(['apagar', 'rxsync_volta_20200101000000']);

  // 2) quem foi apagado depois da cópia não volta
  sql('rxsync', `UPDATE agendamentos SET status = 'cancelado' WHERE paciente_id = 'P7'; SELECT rx_paciente_excluir('CLI-A', 'P7');
    SELECT rx_paciente_juntar('CLI-A', 'P1', 'P2'); UPDATE agendamentos SET status = 'cancelado' WHERE paciente_id = 'P1'; SELECT rx_paciente_excluir('CLI-A', 'P1');
    SELECT rx_clinica_apagar('CLI-B'); INSERT INTO pacientes (paciente_id, cliente_id, nome) VALUES ('P900', 'CLI-A', 'Chegou depois');`);
  ok(sql('rxsync', `SELECT string_agg(paciente_id || ' ' || origem, ',' ORDER BY paciente_id) FROM pacientes_exclusoes`) === 'P1 painel,P2 juntado,P7 painel', 'apagar o paciente anota também o que tinha sido juntado a ele');
  r = copia(['provar']);
  ok(r.ok && /A volta funciona/.test(r.saida) && /saíram de novo: 4\./.test(r.saida) && bancos().length === 0, 'a prova da volta: confere, conta os 4 apagados e não deixa banco', r.saida);
  r = copia(['voltar', dia(0)]); [v] = bancos();
  ok(r.ok && sql(v, `SELECT (SELECT count(*) FROM pacientes WHERE cliente_id = 'CLI-A') || ' ' || (SELECT count(*) FROM pacientes WHERE cliente_id = 'CLI-B') || ' ' || (SELECT count(*) FROM pacientes WHERE cliente_id = 'CLI-C')`) === '297 0 100', 'na volta, sem o paciente e sem a clínica apagados; a clínica que voltou fica', r.saida);
  ok(sql(v, `SELECT count(*) FROM pacientes WHERE paciente_id IN ('P1', 'P2')`) === '0' && sql(v, `SELECT count(*) FROM agendamentos WHERE nome_paciente IN ('Paciente 1', 'Paciente 2')`) === '0', 'o paciente apagado e o que tinha sido juntado a ele, depois da cópia: nenhum dos dois reaparece');
  ok(sql(v, `SELECT count(*) FROM agendamentos WHERE nome_paciente = 'Paciente 7' OR telefone_paciente LIKE '%00007'`) === '0', 'a consulta futura do paciente apagado fica anônima e cancelada');
  ok(sql(v, `SELECT status || ' ' || ativo || ' ' || (SELECT count(*) FROM faq WHERE categoria LIKE 'onb-CLI-B-%') FROM cadastro WHERE cliente_id = 'CLI-B'`) === 'Excluir agora NAO 0', 'a clínica apagada volta como "Excluir agora", para o 31 terminar');
  let recusou = false; try { sql('rxsync', `SELECT rx_copia_tirar(now(), 'paciente', 'CLI-A', 'P3')`); } catch { recusou = true; }
  ok(recusou && sql('rxsync', `SELECT count(*) FROM pacientes WHERE paciente_id = 'P3'`) === '1', 'a rx_copia_tirar recusa rodar no banco de verdade');

  // 3) a troca, com alguém ligado no banco
  // interrompida no meio: o banco reabre; morta de vez: rodar de novo resolve
  const aberto = () => sql('postgres', `SELECT datallowconn FROM pg_database WHERE datname = 'rxsync'`);
  const interrompe = sinal => { falso('sleep', 'exec /bin/sleep 3'); return spawnSync('sh', ['-c', `sh instalacao/copia.sh usar ${v} & p=$!; /bin/sleep 1.5; psql -X -qAt -d postgres -c "SELECT datallowconn FROM pg_database WHERE datname = 'rxsync'"; kill -${sinal} $p; wait $p; /bin/sleep 3`], { encoding: 'utf8', env: { ...ENV, ...comFalso(), COPIAS: pasta, POSTGRES_USER: ENV.PGUSER } }).stdout.trim(); };
  ok(interrompe('TERM') === 'f' && aberto() === 't' && bancos().join() === v, 'a troca interrompida no meio reabre o banco atual');
  interrompe('KILL'); fs.rmSync(path.join(falsos, 'sleep'));
  ok(aberto() === 'f', 'a troca morta de vez deixa o banco fechado, e rodar de novo resolve (logo abaixo)');
  const ligado = spawnSync('sh', ['-c', `psql -X -d rxsync -c 'SELECT pg_sleep(20)' >/dev/null 2>&1 & sleep 1`], { env: ENV });
  r = copia(['usar', v]);
  const guardado = bancos().find(b => b.startsWith('rxsync_antes_'));
  ok(ligado.status === 0 && r.ok && sql('rxsync', `SELECT count(*) FROM pacientes WHERE paciente_id = 'P900'`) === '0' && !!guardado && sql(guardado, `SELECT count(*) FROM pacientes WHERE paciente_id = 'P900'`) === '1', 'a troca põe a cópia no lugar e guarda o banco de antes', r.saida);
  ok(sql('rxsync', 'SELECT rx_copia_atraso() IS NULL') === 't' && /P7/.test(sql('rxsync', 'SELECT string_agg(paciente_id, \' \') FROM rx_copia_apagados()')), 'depois da troca, sem aviso falso, e a lista dos apagados continua inteira');
  ok(!copia(['apagar', 'rxsync']).ok && !copia(['usar', 'rxsync_volta_20200101000000']).ok && !copia(['voltar', '20200101']).ok && sql('rxsync', 'SELECT 1') === '1', 'nome errado ou cópia que não existe: nada muda');
  copia(['apagar', guardado]);

  ok(temp('rxsync') === 'false true', 'depois da troca, a tabela temporária continua fechada');

  // 4) a cada 2 dias, e o prazo de guarda
  ok(/Em dia/.test(copia().saida) && arquivos().length === 2, 'no mesmo dia, não copia de novo');
  mudaDia(0, 1); ok(/Em dia/.test(copia().saida) && arquivos().length === 2, 'no dia seguinte, também não');
  mudaDia(1, 2); ok(/Cópia feita/.test(copia().saida) && arquivos().length === 4, 'dois dias depois, copia');
  mudaDia(2, 7); copia(); ok(arquivos().length === 4, 'com 7 dias, a cópia fica');
  mudaDia(7, 8); copia(); ok(arquivos().length === 2, 'com 8 dias, a cópia sai');

  // 5) as falhas: nada pela metade, o motivo anotado, e o prazo de guarda continua valendo
  const falha = (msg, motivo) => { const x = copia([], comFalso()); ok(!x.ok && !arquivos().some(f => f.includes(dia(0))) && !arquivos().some(f => f.endsWith('.parcial')) && sql('rxsync', 'SELECT falha FROM copias_banco') === motivo, msg, x.saida); fs.rmSync(path.join(falsos, 'pg_dump'), { force: true }); fs.rmSync(path.join(falsos, 'df'), { force: true }); };
  mudaDia(0, 3);
  const pgDump = roda('sh', ['-c', 'command -v pg_dump']).saida.trim();
  falso('pg_dump', 'echo "COPY pacientes, line 7: Paciente 7" >&2; exit 1');
  const mudo = copia([], { ...comFalso(), CALADO: '1' }), aMao = copia([], comFalso());
  ok(/^ERRO: a cópia do banco do n8n não terminou\n$/.test(mudo.saida) && /Paciente 7/.test(aMao.saida), 'no laço, o log leva só o motivo; o erro do Postgres só aparece à mão', mudo.saida);
  falso('pg_dump', 'exit 1'); falha('o pg_dump falha: nenhuma cópia nova', 'a cópia do banco do n8n não terminou');
  falso('pg_dump', `${pgDump} "$@"; for a; do case $a in *rxsync*.parcial) s=$(wc -c < "$a"); head -c $((s / 2)) "$a" > "$a.x"; mv "$a.x" "$a";; esac; done`);
  const x = copia([], comFalso()); ok(!x.ok && !arquivos().some(f => f.startsWith(`rxsync-${dia(0)}`)), 'a cópia cortada no meio não vale', x.saida);
  fs.rmSync(path.join(falsos, 'pg_dump')); fs.rmSync(path.join(pasta, `n8n-${dia(0)}.dump`), { force: true });
  falso('df', 'echo cabecalho; echo "/dev/x 100 90 10 90% /copias"'); falha('sem espaço no servidor, nem começa', 'falta espaço no servidor');
  falso('df', 'echo cabecalho; echo "/dev/x 100 90 10 90% /copias"');
  for (const o of ['provar', 'voltar']) { const y = copia([o], comFalso()); ok(!y.ok && /falta espaço/.test(y.saida) && !bancos().length, `sem espaço, o ${o} nem começa`, y.saida); }
  mudaDia(3, 9); falso('df', 'echo cabecalho; echo "/dev/x 100 90 10 90% /copias"'); copia([], comFalso()); fs.rmSync(path.join(falsos, 'df'));
  ok(arquivos().length === 0, 'a cópia vencida sai mesmo sem uma nova');

  // 6) o aviso, que o 44 manda pelo 02
  const avisos = () => sql('rxsync', 'SELECT texto FROM rx_copia_aviso()');
  ok(avisos() === '', 'uma falha recente ainda não avisa: a tarefa tenta de novo em 1 hora');
  sql('rxsync', `UPDATE copias_banco SET copia_em = now() - interval '61 hours'`);
  const a1 = avisos(), a2 = avisos();
  ok(/atrasada.*falta espaço no servidor/.test(a1) && a2 === '', 'passou de 60 horas: um aviso por dia, com o motivo', a1);
  sql('rxsync', `UPDATE copias_banco SET sinal_em = now() - interval '7 hours', avisado_em = now() - interval '1 day'`);
  ok(/o contêiner rxsync-copia parou de rodar/.test(avisos()), 'a tarefa parada também avisa, no dia seguinte ao último aviso');
  // a prova da volta que falhou: um aviso por dia, contado de novo a cada hora sem mudar a data, até uma prova passar
  sql('rxsync', `UPDATE copias_banco SET sinal_em = now(), copia_em = now(), avisado_em = now() - interval '1 day'; SELECT rx_copia_registrar('prova_falha')`);
  sql('rxsync', `UPDATE copias_banco SET prova_falha_em = '2026-01-02 15:00Z'; SELECT rx_copia_registrar('prova_falha'); SELECT rx_copia_registrar('sinal'); SELECT rx_copia_registrar('boa')`);
  const p1 = avisos(), p2 = avisos();
  ok(/a prova da volta falhou em 02\/01 às 12:00/.test(p1) && p2 === '', 'a prova que falhou avisa uma vez por dia, com a data da primeira falha', p1);
  sql('rxsync', `SELECT rx_copia_registrar('prova_boa'); UPDATE copias_banco SET avisado_em = NULL`);
  ok(avisos() === '', 'a prova passou: sem aviso');
  sql('rxsync', 'DELETE FROM copias_banco');
  ok(avisos() === '', 'sem a tarefa ligada, nada avisa');
  ok(copia().ok && avisos() === '', 'voltou a copiar: sem aviso');
} catch (e) { erros++; console.log('✗ ' + e.message); } finally {
  try { limpa(); for (const u of criados) sql('postgres', `DROP ROLE ${u}`); } catch (e) { erros++; console.log('✗ ' + e.message); }
  for (const p of [pasta, falsos]) fs.rmSync(p, { recursive: true, force: true });
}
console.log(erros ? `${erros} conferência(s) falharam.` : 'A cópia do banco e a volta: tudo certo.');
process.exit(erros ? 1 : 0);
