// Central RXSync (tela Sistema, fase 2): manda ao workflow 05 as últimas execuções das Actions e a contagem de Issues e
// PRs abertos deste repositório. Usa o GITHUB_TOKEN da própria Action (só leitura; nenhum token novo) e o DEPLOY_TOKEN,
// como o aviso do 02. Se o n8n não responder, só avisa (amarelo) e não falha. Roda pela Action central.yml.
const N8N = (process.env.N8N_URL || '').replace(/\/+$/, '');
const DEPLOY = process.env.DEPLOY_TOKEN || '';
const GH = process.env.GITHUB_TOKEN || '';
const REPO = process.env.GITHUB_REPOSITORY || '';
if (!N8N || !DEPLOY || !GH || !REPO) { console.log('::warning::Faltam N8N_URL, DEPLOY_TOKEN, GITHUB_TOKEN ou GITHUB_REPOSITORY.'); process.exit(0); }

const gh = async caminho => {
  const r = await fetch(`https://api.github.com/repos/${REPO}/${caminho}`, {
    headers: { authorization: `Bearer ${GH}`, accept: 'application/vnd.github+json', 'x-github-api-version': '2022-11-28' },
    signal: AbortSignal.timeout(20000) });
  if (!r.ok) throw new Error(`GitHub ${caminho}: HTTP ${r.status}`);
  return r.json();
};

const dados = { gerado_em: new Date().toISOString(), actions: [], issues: { abertas: 0, por_prioridade: {}, p1: [] }, prs_abertos: 0 };
try {
  for (const arq of ['publicar.yml', 'backup.yml', 'conferir.yml', 'etiquetas.yml', 'central.yml']) {
    const ult = ((await gh(`actions/workflows/${arq}/runs?per_page=1`)).workflow_runs || [])[0];
    if (ult) dados.actions.push({ arquivo: arq, nome: ult.name, status: ult.status, resultado: ult.conclusion, quando: ult.created_at, evento: ult.event });
  }
  for (let pagina = 1; pagina <= 5; pagina++) {
    const lista = await gh(`issues?state=open&per_page=100&page=${pagina}`);
    for (const i of lista) {
      if (i.pull_request) continue;
      dados.issues.abertas++;
      const p = (i.labels || []).map(l => String(l.name || '')).map(n => (n.match(/^P([1-4])\b/) || [])[1]).find(Boolean) || 'sem';
      dados.issues.por_prioridade['P' + p] = (dados.issues.por_prioridade['P' + p] || 0) + 1;
      if (p === '1') dados.issues.p1.push({ numero: i.number, titulo: String(i.title || '').slice(0, 120) });
    }
    if (lista.length < 100) break;
  }
  dados.prs_abertos = (await gh('pulls?state=open&per_page=100')).length;
} catch (e) {
  console.log('::warning::Não consegui ler o GitHub: ' + e.message); process.exit(0);
}

try {
  const r = await fetch(`${N8N}/webhook/central-github`, { method: 'POST', headers: { 'content-type': 'application/json', 'x-deploy-token': DEPLOY },
    body: JSON.stringify({ dados }), signal: AbortSignal.timeout(20000) });
  console.log(r.ok ? `Enviado: ${dados.actions.length} Actions, ${dados.issues.abertas} Issues, ${dados.prs_abertos} PRs.` : `::warning::O n8n respondeu HTTP ${r.status} (o workflow 05 está ligado?).`);
} catch (e) {
  console.log('::warning::Não consegui mandar ao n8n: ' + e.message);
}
