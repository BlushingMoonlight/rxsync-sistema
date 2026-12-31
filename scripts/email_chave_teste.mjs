// Teste da chave que impede o e-mail repetido (DEC-515). Não usa banco nem internet:
//   1. envio novo sem a chave, com a chave fixa, com dado pessoal ou com o começo de outra é acusado;
//   2. a chave de cada envio dos workflows, calculada de verdade: o mesmo aviso dá a mesma chave; outro aviso legítimo (outro
//      pedido de código, outra clínica na mesma rodada, outro dia), outra; sem dado pessoal e até 256 letras (o limite do Resend).
// Quem usa: o rodar_testes.mjs. Uso: node scripts/email_chave_teste.mjs
import fs from 'node:fs'; import { conferirChaves, enviaPeloResend, chaveDoEnvio } from './email_chave.mjs';
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const no = (nome, valor, mais = {}) => ({ name: nome, type: 'n8n-nodes-base.httpRequest', parameters: { method: 'POST', url: 'https://api.resend.com/emails', ...(valor === null ? {} : { sendHeaders: true, headerParameters: { parameters: [{ name: 'Idempotency-Key', value: valor }] } }), ...mais } });
const erros = (...nodes) => conferirChaves([{ f: 'novo.json', w: { nodes } }]);
ok(erros(no('Novo', null)).some(e => /sem o cabeçalho/.test(e)), 'envio novo sem a chave é acusado');
ok(erros(no('Lote', null, { url: 'https://api.resend.com/emails/batch' })).length === 1, 'o envio em lote também');
ok(erros({ ...no('Montado', null, { url: '={{ $json.endereco }}' }), credentials: { httpHeaderAuth: { id: 'go96Vh6kalFyVktS', name: 'Resend' } } }).length === 1, 'o endereço montado, pela credencial, também');
ok(erros({ name: 'Code', type: 'n8n-nodes-base.code', parameters: { jsCode: "fetch('https://api.resend.com/emails')" } }).length === 1, 'o envio de dentro de um Code também');
ok(erros(no('Desligada', "={{ 'a-' + $execution.id }}", { sendHeaders: false })).length === 1, 'o cabeçalho escrito e desligado também');
ok(erros(no('Fixa', "={{ 'aviso-' + 'hoje' }}")).some(e => /igual em todo envio/.test(e)), 'a chave igual em todo envio é acusada');
ok(erros(no('Pessoal', "={{ 'aviso-' + $json.email }}")).some(e => /dado pessoal/.test(e)), 'a chave com o e-mail da pessoa é acusada');
ok(erros(no('A', "={{ 'aviso-' + $execution.id }}"), no('B', "={{ 'aviso-clinica-' + $execution.id }}")).length === 1 && erros(no('A', "={{ 'aviso-' + $execution.id }}"), no('B', "={{ 'aviso-' + $execution.id }}")).length === 1, 'duas chaves que podem se confundir são acusadas');
ok(erros(no('Certa', "={{ 'aviso-' + $execution.id }}"), no('Ler', null, { method: 'GET', url: 'https://api.resend.com/emails/receiving/1' })).length === 0, 'a chave certa passa, e ler um e-mail recebido não é envio');

const lidos = fs.readdirSync('n8n').filter(x => x.endsWith('.json')).map(f => ({ f, w: JSON.parse(fs.readFileSync('n8n/' + f, 'utf8')) }));
const envios = lidos.flatMap(({ f, w }) => w.nodes.filter(enviaPeloResend).map(n => ({ f, n })));
ok(conferirChaves(lidos).length === 0 && envios.length > 0, `os ${envios.length} envios dos workflows têm a chave certa`);
// Um aviso de mentira. "Outro" muda só o que faz dele outro aviso.
const base = { cliente_id: 'CLI-901', hoje: '2099-02-10', trial_fim_br: '12/02/2099', jornada_tipo: 'resumo', pedido: 41, versao: '2099-01-v1', vale_em: '2099-03-01', indicacao_id: 7, chave: 'atraso-CLI-901-2099-02-10', id: 55, lote: 'a1b2c3', execution: { id: '800' },
  email: 'pessoa@exemplo.com', para: 'pessoa@exemplo.com', nome: 'Pessoa Inventada' };
const calcular = (v, j, exec) => new Function('$json', '$', '$execution', 'return ' + v.slice(1).replace(/^\{\{|\}\}$/g, ''))(j, () => ({ item: { json: j }, first: () => ({ json: j }) }), { id: exec });
const outros = { cliente_id: 'CLI-902', hoje: '2099-02-11', pedido: 42, versao: '2099-01-v2', indicacao_id: 8, chave: 'atraso-CLI-901-2099-03-10', id: 56, lote: 'd4e5f6', execution: { id: '801' } };
for (const { f, n } of envios) {
  const v = chaveDoEnvio(n), a = calcular(v, base, '100'), erro = [];
  if (a !== calcular(v, { ...base }, '100')) erro.push('o mesmo aviso deu outra chave');
  if (!/^[a-z0-9-]+[A-Za-z0-9._-]+$/.test(a) || a.length > 256 || /undefined|null|exemplo|Pessoa/.test(a)) erro.push('chave fora do formato: ' + a);
  if (/\$execution/.test(v) && !/Falha em workflow/.test(v)) { if (a === calcular(v, base, '101')) erro.push('outro pedido deu a mesma chave'); }
  else if (a !== calcular(v, base, '101')) erro.push('a mesma ocorrência, noutra execução, deu outra chave');
  for (const [k, x] of Object.entries(outros)) if (!(k === 'id' && /Falha em workflow/.test(v)) && new RegExp(`\\.${k}\\b`).test(v.replace(/\$execution\.id/g, '')) && a === calcular(v, { ...base, [k]: x }, '100')) erro.push(`outro ${k} deu a mesma chave`);
  ok(!erro.length, `${f.slice(0, 2)} "${n.name}": ${a}${erro.length ? ' (' + erro.join('; ') + ')' : ''}`);
}
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo: nenhum e-mail sai sem a chave, e cada aviso tem a sua.');
process.exit(falhas ? 1 : 0);
