// Copia todos os workflows do n8n para a pasta n8n/ (um arquivo por workflow).
// Roda todo dia pelo GitHub Actions; assim o que for mudado direto na tela do n8n também fica guardado.
// Na falha de conexão (ConnectTimeout, "fetch failed") e no 502/503/504, cada leitura tenta de novo com espera crescente,
// como a publicação (DEC-420, o scripts/retentativa.mjs da DEC-387 e da DEC-416): aqui só se lê (GET), então repetir
// não tem efeito dobrado. A primeira leitura (a lista) é a conferência de que o n8n responde. Se a queda não passar, a
// cópia para com uma mensagem clara e não grava nada na main (o passo do commit nem roda); a próxima cópia tenta de novo.
import fs from 'node:fs'; import path from 'node:path';
import { mesmoConteudoTexto } from './conteudo_json.mjs';
import { api, listarWorkflows, nomeArquivo, exigirConfig } from './n8n_api.mjs';
import { ehFalhaDeRede, descrever } from './retentativa.mjs';
exigirConfig();
const PASTA = path.resolve('n8n');
fs.mkdirSync(PASTA, { recursive: true });
// A queda de conexão que não passou: uma linha clara, sem o endereço do servidor, e a cópia vermelha sem gravar nada.
async function lendo(fazer) {
  try { return await fazer(); } catch (e) {
    if (!ehFalhaDeRede(e)) throw e;
    console.log(`::error title=Cópia::Não consegui falar com o n8n (${descrever(e)}), mesmo tentando de novo com espera crescente. A cópia parou e não gravou nada na main; a próxima cópia tenta de novo (ou mude o .github/backup-agora). Se repetir por horas, o n8n ou o caminho até ele está fora do ar.`);
    process.exit(1);
  }
}
const lista = await lendo(() => listarWorkflows({ repetir: true }));
// Lista vazia não é "o n8n não tem workflows": é a API respondendo outra coisa (chave de outro usuário, endereço errado).
// Sem esta parada, a cópia apagaria todos os arquivos da pasta n8n/ e gravaria isso na main.
if (!lista.length) { console.log('::error title=Cópia::O n8n devolveu a lista de workflows vazia. A cópia parou sem apagar nada: confira os secrets N8N_URL e N8N_API_KEY.'); process.exit(1); }
// Chamada de sub-workflow pelo nome ("nome:NN - Área - Nome"): o n8n devolve o código real do chamado, que muda quando
// o chamado é recriado (o 08, em 10/12/2026). A cópia volta ao "nome:" quando o arquivo anterior já chamava pelo nome,
// e sempre na chamada ao 08 (o verificar.mjs exige, DEC-321). Assim, a cópia não troca o nome pelo código.
const SEMPRE_PELO_NOME = new Set(['08 - Sistema - Perguntar à IA']);
function manterPeloNome(nodes, arqAnterior) {
  let antes = [];
  try { antes = JSON.parse(fs.readFileSync(arqAnterior, 'utf8')).nodes || []; } catch { /* arquivo novo */ }
  const peloNome = new Map(antes.map(n => [n.name, n.parameters?.workflowId?.value]).filter(([, v]) => typeof v === 'string' && v.startsWith('nome:')));
  for (const n of nodes) {
    const a = n.parameters?.workflowId;
    if (!a?.__rl || !a.cachedResultName) continue;
    const nome = 'nome:' + a.cachedResultName;
    if (peloNome.get(n.name) !== nome && !SEMPRE_PELO_NOME.has(a.cachedResultName)) continue;
    const { cachedResultName, cachedResultUrl, ...resto } = a;
    n.parameters.workflowId = { ...resto, mode: 'id', value: nome };
  }
  return nodes;
}
const usados = new Map();
for (const w of lista) {
  let arq = nomeArquivo(w.name);
  if (usados.has(arq)) { console.log(`⚠️ Nome repetido no n8n: "${w.name}". Guardando com o id no nome. Apague a cópia que sobrou.`); arq = arq.replace(/\.json$/, ` (${w.id}).json`); }
  usados.set(arq, w.id);
  const completo = await lendo(() => api('GET', '/workflows/' + w.id, undefined, { repetir: true }));
  if (!Array.isArray(completo.nodes)) { console.log(`::error title=Cópia::O workflow "${w.name}" veio sem os nós. A cópia parou e não guardou nada no repositório.`); process.exit(1); }
  // O caminho do MCP Server Trigger (o 07, DEC-353) nunca vai para o git: fica o marcador.
  for (const n of completo.nodes) if (n.type === '@n8n/n8n-nodes-langchain.mcpTrigger') n.parameters = { ...(n.parameters || {}), path: 'caminho-guardado-no-n8n' };
  const salvar = { id: completo.id, name: completo.name, active: !!completo.active, nodes: manterPeloNome(completo.nodes, path.join(PASTA, arq)), connections: completo.connections, settings: completo.settings || {} };
  // Compara o conteúdo, não o texto: se só a ordem das chaves ou o espaço mudou, o arquivo fica como está (sem commit à toa).
  const destino = path.join(PASTA, arq), texto = JSON.stringify(salvar, null, 2) + '\n';
  if (!(fs.existsSync(destino) && mesmoConteudoTexto(fs.readFileSync(destino, 'utf8'), texto))) fs.writeFileSync(destino, texto);
}
// Workflow apagado no n8n: tira o arquivo daqui também (fica no histórico do Git).
for (const f of fs.readdirSync(PASTA)) if (f.endsWith('.json') && !usados.has(f)) { fs.unlinkSync(path.join(PASTA, f)); console.log('removido do repositório (não existe mais no n8n):', f); }
console.log(`::notice title=Cópia::${lista.length} workflows copiados.`);
