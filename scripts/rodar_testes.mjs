// Roda todos os testes do sistema num Postgres LOCAL, um depois do outro, e mostra o resumo:
//   1. recria o banco-modelo dos cenários (instalacao/, sql/historico/ e sql/, em ordem) e aplica o SQL mais novo de novo
//      por cima (todo SQL tem de poder rodar de novo; os antigos, cada um na sua época, porque os seguintes mudam funções);
//   2. os cenários do simulador (scripts/cenarios/*.json);
//   3. os testes avulsos de SQL (scripts/cenarios/*_teste.sql), cada um numa cópia do banco-modelo;
//   4. a agenda com gravações ao mesmo tempo (testar_agenda_ao_mesmo_tempo.mjs, DEC-567) e a cópia do banco e a volta
//      (testar_copia.mjs, DEC-511);
//   5. os testes da publicação (testar_publicacao.mjs e testar_retentativa.mjs) e das assinaturas (testar_assinaturas.mjs).
// Quem usa: o GitHub em todo pull request (conferir.yml, com um Postgres só do teste) e quem quiser rodar tudo aqui.
// Nunca roda fora de um banco local. Uso (precisa do Postgres local e do pacote pg): node scripts/rodar_testes.mjs
import fs from 'node:fs'; import { spawnSync } from 'node:child_process';
const host = process.env.PGHOST || 'localhost';
if (!/^(localhost|127\.0\.0\.1|::1|\/.*)$/.test(host)) { console.log(`Banco "${host}" recusado: só banco local.`); process.exit(1); }
const falhas = [];
const passo = (nome, cmd, args, env = {}) => {
  const inicio = Date.now();
  const r = spawnSync(cmd, args, { encoding: 'utf8', env: { ...process.env, ...env }, maxBuffer: 256 * 1024 * 1024 });
  const saida = (r.stdout || '') + (r.stderr || '');
  const ok = r.status === 0;
  console.log(`${ok ? '✓' : '✗'} ${nome} (${Math.round((Date.now() - inicio) / 1000)} s)`);
  if (!ok) { falhas.push(nome); console.log(saida.split('\n').filter(l => !l.startsWith('✓')).slice(-30).map(l => '    ' + l).join('\n')); }
  return saida;
};
const psql = (banco, ...extra) => ['-h', host, '-U', process.env.PGUSER || 'postgres', '-d', banco, '-v', 'ON_ERROR_STOP=1', ...extra];
passo('banco-modelo (instalacao, sql/historico e sql)', 'node', ['scripts/rodar_cenarios.mjs', '--modelo']);
// O SQL mais novo pode rodar de novo sem erro (CLAUDE.md): aplicado outra vez por cima do banco-modelo, numa transação.
const ultimo = fs.readdirSync('sql').filter(f => /^\d{3}_.*\.sql$/.test(f)).sort().pop();
passo(`sql/${ultimo} aplicado de novo`, 'psql', psql('rx_modelo_cenarios', '-q', '-1', '-f', 'sql/' + ultimo));
const cen = passo('cenários do simulador', 'node', ['scripts/rodar_cenarios.mjs']);
const resumo = (cen.match(/\d+ cenário\(s\);[^\n]*/) || [''])[0];
if (resumo) console.log('    ' + resumo);
for (const t of fs.readdirSync('scripts/cenarios').filter(f => /_teste\.sql$/.test(f)).sort()) {
  passo(`teste avulso ${t}`, 'bash', ['-c', `psql ${psql('postgres', '-q').join(' ')} -c "DROP DATABASE IF EXISTS rx_teste_avulso WITH (FORCE)" -c "CREATE DATABASE rx_teste_avulso TEMPLATE rx_modelo_cenarios" && psql ${psql('rx_teste_avulso').join(' ')} -f scripts/cenarios/${t}`]);
}
passo('teste de duas gravações no mesmo horário ao mesmo tempo (DEC-567)', 'node', ['scripts/testar_agenda_ao_mesmo_tempo.mjs']);
passo('teste de quem faltou, sem pesquisa nem convite (DEC-595)', 'node', ['scripts/testar_faltou.mjs']);
passo('teste da cópia do banco e da volta (DEC-511)', 'node', ['scripts/testar_copia.mjs']);
passo('teste da publicação', 'node', ['scripts/testar_publicacao.mjs']);
passo('teste da cópia do n8n no ramo dela (DEC-571)', 'node', ['scripts/testar_guardar_copia.mjs']);
passo('teste da nova tentativa na falha de rede (DEC-387)', 'node', ['scripts/testar_retentativa.mjs']);
passo('teste da conexão com o n8n e da troca de máquina (DEC-456)', 'node', ['scripts/testar_conexao.mjs']);
passo('teste do assistente chamado pelo nome (DEC-498)', 'node', ['scripts/assistente_nome_teste.mjs']);
passo('teste das assinaturas', 'node', ['scripts/testar_assinaturas.mjs']);
passo('teste da chave contra o e-mail repetido (DEC-515)', 'node', ['scripts/email_chave_teste.mjs']);
passo('teste da publicação na Maria (DEC-527)', 'node', ['scripts/testar_maria.mjs']);
passo('teste das notificações (VAPID do 02)', 'node', ['scripts/vapid_teste.mjs']);
passo('teste da trava do e-mail da Central (sql/083)', 'node', ['scripts/trava_email_teste.mjs']);
console.log(falhas.length ? `::error::${falhas.length} teste(s) falharam: ${falhas.join(', ')}` : 'Tudo certo: banco-modelo, cenários, testes avulsos, publicação e assinaturas.');
process.exit(falhas.length ? 1 : 0);
