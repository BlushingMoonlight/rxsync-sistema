// Aplica as etiquetas de .github/etiquetas.json no repositório (GitHub Actions, "Sincronizar etiquetas", só pelo botão).
// Ordem: 1) cria as etiquetas que faltam (sem renomear nada ainda); 2) acrescenta etiquetas em Issues ("acrescentar"),
// enquanto os nomes antigos ainda existem; 3) renomeia os nomes antigos ("antes") e acerta cor e descrição.
// Nunca apaga etiqueta: as que existem no GitHub e não estão no arquivo só são listadas no fim.
// SIMULAR=true: só mostra o que faria. Usa GITHUB_TOKEN (permissão issues: write) e GITHUB_REPOSITORY.
import fs from 'node:fs';
import { pathToFileURL } from 'node:url';

// Monta a lista de passos a partir do arquivo e das etiquetas que já existem (puro: fácil de conferir sem rede).
export function planejar(arq, existentes) {
  const porNome = new Map(existentes.map(e => [e.name, e]));
  const passos = [];
  // 1) Criar só o que não existe nem com o nome novo nem com um nome antigo.
  for (const e of arq.etiquetas) {
    const antiga = (e.antes || []).find(n => porNome.has(n));
    if (!porNome.has(e.nome) && !antiga) passos.push({ tipo: 'criar', nome: e.nome, cor: e.cor, descricao: e.descricao || '' });
  }
  // 2) Acrescentar em Issues.
  for (const a of arq.acrescentar || []) {
    if (a.em_quem_tem) passos.push({ tipo: 'acrescentar_por_etiqueta', etiqueta: a.etiqueta, origem: a.em_quem_tem });
    for (const n of a.issues || []) passos.push({ tipo: 'acrescentar', etiqueta: a.etiqueta, issue: n });
  }
  // 3) Renomear e acertar cor/descrição.
  for (const e of arq.etiquetas) {
    const atual = porNome.get(e.nome) || porNome.get((e.antes || []).find(n => porNome.has(n)));
    if (!atual) continue;
    const muda = atual.name !== e.nome || String(atual.color).toLowerCase() !== e.cor.toLowerCase() || (atual.description || '') !== (e.descricao || '');
    if (muda) passos.push({ tipo: 'atualizar', de: atual.name, nome: e.nome, cor: e.cor, descricao: e.descricao || '' });
  }
  const conhecidas = new Set(arq.etiquetas.flatMap(e => [e.nome, ...(e.antes || [])]));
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
    } else if (p.tipo === 'acrescentar_por_etiqueta') {
      const issues = await todas(`/issues?state=all&labels=${encodeURIComponent(p.origem)}`);
      for (const i of issues) {
        if ((i.labels || []).some(l => l.name === p.etiqueta)) continue;
        console.log(`+ "${p.etiqueta}" na #${i.number} (tinha "${p.origem}")`);
        if (!simular) await gh('POST', `/issues/${i.number}/labels`, { labels: [p.etiqueta] });
        feitos++;
      }
      continue;
    } else if (p.tipo === 'acrescentar') {
      console.log(`+ "${p.etiqueta}" na #${p.issue}`);
      if (!simular) await gh('POST', `/issues/${p.issue}/labels`, { labels: [p.etiqueta] });
    } else if (p.tipo === 'atualizar') {
      console.log(p.de !== p.nome ? `~ renomear "${p.de}" → "${p.nome}" (cor ${p.cor})` : `~ acertar cor e descrição de "${p.nome}"`);
      if (!simular) await gh('PATCH', `/labels/${encodeURIComponent(p.de)}`, { new_name: p.nome, color: p.cor, description: p.descricao });
    }
    feitos++;
  }
  console.log(feitos ? `${feitos} mudança(s)${simular ? ' (simuladas)' : ''}.` : 'Nada a mudar: as etiquetas já estão como o arquivo.');
  if (sobrando.length) console.log(`Etiquetas que existem e não estão no arquivo (não foram apagadas): ${sobrando.map(n => `"${n}"`).join(', ')}.`);
}

if (import.meta.url === pathToFileURL(process.argv[1] || '').href) principal().catch(e => { console.log('::error::' + e.message); process.exit(1); });
