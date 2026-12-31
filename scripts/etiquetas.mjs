// Aplica as etiquetas de .github/etiquetas.json no repositório (GitHub Actions, "Sincronizar etiquetas", só pelo botão).
// Ordem: 1) cria as etiquetas que faltam; 2) acerta cor e descrição das que já existem.
// Nunca apaga etiqueta: as que existem no GitHub e não estão no arquivo só são listadas no fim.
// SIMULAR=true: só mostra o que faria. Usa GITHUB_TOKEN (permissão issues: write) e GITHUB_REPOSITORY.
import fs from 'node:fs';
import { pathToFileURL } from 'node:url';

// Monta a lista de passos a partir do arquivo e das etiquetas que já existem (puro: fácil de conferir sem rede).
export function planejar(arq, existentes) {
  const porNome = new Map(existentes.map(e => [e.name, e]));
  const passos = [];
  for (const e of arq.etiquetas) {
    if (!porNome.has(e.nome)) passos.push({ tipo: 'criar', nome: e.nome, cor: e.cor, descricao: e.descricao || '' });
  }
  for (const e of arq.etiquetas) {
    const atual = porNome.get(e.nome);
    if (!atual) continue;
    const muda = String(atual.color).toLowerCase() !== e.cor.toLowerCase() || (atual.description || '') !== (e.descricao || '');
    if (muda) passos.push({ tipo: 'atualizar', nome: e.nome, cor: e.cor, descricao: e.descricao || '' });
  }
  const conhecidas = new Set(arq.etiquetas.map(e => e.nome));
  const sobrando = existentes.map(e => e.name).filter(n => !conhecidas.has(n));
  return { passos, sobrando };
}

async function principal() {
  const repo = process.env.GITHUB_REPOSITORY, token = process.env.GITHUB_TOKEN || '';
  const simular = process.env.SIMULAR === 'true';
  if (!repo || !token) { console.log('::error::Faltam GITHUB_REPOSITORY e/ou GITHUB_TOKEN.'); process.exit(1); }
  const gh = async (metodo, caminho, corpo) => {
    const r = await fetch(`https://api.github.com/repos/${repo}${caminho}`, {
      method: metodo,
      headers: { Authorization: `Bearer ${token}`, Accept: 'application/vnd.github+json', 'Content-Type': 'application/json' },
      body: corpo === undefined ? undefined : JSON.stringify(corpo),
    });
    const txt = await r.text();
    if (!r.ok) throw new Error(`${metodo} ${caminho} -> HTTP ${r.status}: ${txt.slice(0, 300)}`);
    return txt ? JSON.parse(txt) : {};
  };
  const todas = async caminho => {
    const out = [];
    for (let p = 1; p <= 20; p++) { const l = await gh('GET', `${caminho}${caminho.includes('?') ? '&' : '?'}per_page=100&page=${p}`); out.push(...l); if (l.length < 100) break; }
    return out;
  };

  const arq = JSON.parse(fs.readFileSync('.github/etiquetas.json', 'utf8'));
  const { passos, sobrando } = planejar(arq, await todas('/labels'));
  console.log(simular ? 'SIMULAÇÃO: nada é mudado.' : 'Aplicando as etiquetas.');
  let feitos = 0;
  for (const p of passos) {
    if (p.tipo === 'criar') {
      console.log(`+ criar "${p.nome}"`);
      if (!simular) await gh('POST', '/labels', { name: p.nome, color: p.cor, description: p.descricao });
    } else if (p.tipo === 'atualizar') {
      console.log(`~ acertar cor e descrição de "${p.nome}"`);
      if (!simular) await gh('PATCH', `/labels/${encodeURIComponent(p.nome)}`, { color: p.cor, description: p.descricao });
    }
    feitos++;
  }
  console.log(feitos ? `${feitos} mudança(s)${simular ? ' (simuladas)' : ''}.` : 'Nada a mudar: as etiquetas já estão como o arquivo.');
  if (sobrando.length) console.log(`Etiquetas que existem e não estão no arquivo (não foram apagadas): ${sobrando.map(n => `"${n}"`).join(', ')}.`);
}

if (import.meta.url === pathToFileURL(process.argv[1] || '').href) principal().catch(e => { console.log('::error::' + e.message); process.exit(1); });
