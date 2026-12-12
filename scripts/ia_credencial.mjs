// Grava a credencial "API do Claude (RXSync)" no 08 e no 09 (DEC-321), depois que o Jean a cria no n8n.
// A credencial é do tipo oficial do n8n para a Anthropic (anthropicApi, não Header Auth): os nós HTTP do Claude passam a
// usar "predefinedCredentialType" com "anthropicApi", e o cabeçalho anthropic-version do próprio nó fica.
// Até lá, o id no arquivo começa com "a-criar" e a publicação deixa o 08, o 09 e quem chama o 08 (o 06, o 10 e o 13) com
// a versão que estava no ar (scripts/publicar_n8n.mjs). O id se lê pelo conector "n8n RXSync" (list_credentials), nunca
// o valor da chave. Troca também a linha "Credencial do Claude ...: a criar." das notas do 06, do 10 e do 13, para que
// os cinco arquivos mudem no mesmo PR e a publicação leve os cinco. Pode rodar de novo (não muda nada na segunda vez).
// Uso: node scripts/ia_credencial.mjs <id da credencial>
import fs from 'node:fs'; import { mesmoConteudo } from './conteudo_json.mjs';
const id = String(process.argv[2] || '').trim();
if (!/^[A-Za-z0-9]{8,32}$/.test(id) || /^a-criar/.test(id)) { console.log('Uso: node scripts/ia_credencial.mjs <id da credencial "API do Claude (RXSync)">'); process.exit(1); }
const NOME = 'API do Claude (RXSync)', TIPO = 'anthropicApi';
const arquivos = ['n8n/08 - Sistema - Perguntar à IA.json', 'n8n/09 - Sistema - Voltar à IA.json',
  'n8n/06 - Sistema - Assistente da Central.json', 'n8n/10 - Atendimento - IA de atendimento.json', 'n8n/13 - Atendimento - Assistente de gestão.json'];
for (const f of arquivos) {
  const w = JSON.parse(fs.readFileSync(f, 'utf8')); let mudou = 0;
  for (const n of w.nodes) {
    if (Object.values(n.credentials || {}).some(c => c && c.name === NOME)) {
      const p = n.parameters, antes = structuredClone([p, n.credentials]);
      p.authentication = 'predefinedCredentialType'; p.nodeCredentialType = TIPO; delete p.genericAuthType;
      n.credentials = { [TIPO]: { id, name: NOME } };
      if (!mesmoConteudo([p, n.credentials], antes)) mudou++;
    }
    if (/stickyNote$/.test(n.type)) {
      const c0 = n.parameters.content || '';
      const c1 = c0.replace('Credencial do Claude (no 08 e no 09): a criar.', 'Credencial do Claude (no 08 e no 09): criada.')
        .replace('(Header Auth, `x-api-key`)', '(o tipo "Anthropic" do n8n, `anthropicApi`)');
      if (c1 !== c0) { n.parameters.content = c1; mudou++; }
    }
  }
  if (mudou) fs.writeFileSync(f, JSON.stringify(w, null, 2) + '\n');
  console.log(`${mudou ? '✓' : '·'} ${f}${mudou ? '' : ' (nada a trocar)'}`);
}
