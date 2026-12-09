// O índice das decisões vigentes (ADR 0017, item 9, do saas-standards; DEC-308): o docs/decisoes-indice.md, gerado da
// tabela "Índice" do docs/decisoes.md. Uma linha por DEC vigente: o número (com o link para a âncora no registro), o
// assunto, as outras DEC que a situação cita e as páginas do mapa (a linha "Mapa:" da DEC e a seção "Decisões" de cada
// página de docs/mapa/). As substituídas, as canceladas, as adiadas e as concluídas ficam só no registro.
// As sessões leem o índice e buscam o trecho da DEC com grep ("### DEC-NNN"), nunca o decisoes.md inteiro.
// Uso: node scripts/decisoes_indice.mjs              grava o índice
//      node scripts/decisoes_indice.mjs --conferir   só confere (sai com erro se o arquivo não bate com o gerado)
// Quem usa: o verificar.mjs (grava quando roda na máquina; na CI, só confere) e quem resolve um conflito de Merge no
// índice (rode o script depois de resolver o decisoes.md; o índice nunca se edita à mão).
import fs from 'node:fs'; import path from 'node:path';
import { fileURLToPath } from 'node:url';

const REGISTRO = 'docs/decisoes.md', INDICE = 'docs/decisoes-indice.md';

export function gerar() {
  const t = fs.readFileSync(REGISTRO, 'utf8'), problemas = [];
  // As âncoras e a linha "Mapa:" de cada DEC (do "### DEC-NNN" até o próximo título).
  const corpos = new Map();
  const partes = t.split(/^(?=#{2,3} )/m);
  for (const p of partes) { const m = p.match(/^### (DEC-\d{3})\b/); if (m) corpos.set(m[1], p); }
  const mapaDe = new Map();
  const junta = (dec, pagina) => { if (!mapaDe.has(dec)) mapaDe.set(dec, new Set()); mapaDe.get(dec).add(pagina); };
  for (const [dec, corpo] of corpos) {
    const linha = (corpo.match(/^- \*\*Mapa:\*\*([\s\S]*?)(?=\n- \*\*|\n\n|$)/m) || [])[1] || '';
    for (const m of linha.matchAll(/mapa\/([a-z0-9-]+)\.md/g)) junta(dec, m[1]);
  }
  const pasta = 'docs/mapa';
  for (const f of fs.existsSync(pasta) ? fs.readdirSync(pasta).filter(x => x.endsWith('.md')).sort() : []) {
    const sec = (fs.readFileSync(path.join(pasta, f), 'utf8').split(/^## Decisões\s*$/m)[1] || '').split(/^## /m)[0];
    for (const m of sec.matchAll(/\[(DEC-\d{3})\]/g)) junta(m[1], f.replace(/\.md$/, ''));
  }
  // A tabela "Índice" do registro é a fonte da situação.
  const tabela = (t.split(/^## Índice\s*$/m)[1] || '').split(/^## /m)[0];
  const linhas = [], fora = {};
  for (const l of tabela.split('\n')) {
    const m = l.match(/^\| \[(DEC-\d{3})\]\(#dec-\d{3}\) \| (.*?) \| (.*?) \| .*\|\s*$/);
    if (!m) continue;
    const [, dec, assunto, situacao] = m;
    if (!corpos.has(dec)) problemas.push(`${REGISTRO}: a ${dec} está no índice do registro, mas falta o "### ${dec}"`);
    if (!/^(vigente\b|substituída em parte\b)/i.test(situacao)) { const s = situacao.split(/[\s(,;]/)[0].toLowerCase(); fora[s] = (fora[s] || 0) + 1; continue; }
    const outras = [...new Set([...situacao.matchAll(/DEC-\d{3}/g)].map(x => x[0]))].filter(x => x !== dec);
    const mapa = [...(mapaDe.get(dec) || [])].sort();
    linhas.push({ n: Number(dec.slice(4)), texto: `- [${dec}](decisoes.md#${dec.toLowerCase()}) ${assunto}`
      + (outras.length ? ` (ver ${outras.join(', ')})` : '') + (mapa.length ? ` · mapa: ${mapa.join(', ')}` : '') });
  }
  for (const dec of corpos.keys()) if (!tabela.includes(`[${dec}]`)) problemas.push(`${REGISTRO}: a ${dec} tem o "### ${dec}", mas falta a linha dela na tabela "Índice"`);
  linhas.sort((a, b) => a.n - b.n);
  const plural = { adiada: 'adiadas', cancelada: 'canceladas', 'concluída': 'concluídas', 'substituída': 'substituídas' };
  const itens = Object.entries(fora).sort().map(([s, n]) => `${n} ${n > 1 ? plural[s] || s : s}`);
  const foraTxt = itens.length > 1 ? itens.slice(0, -1).join(', ') + ' e ' + itens.at(-1) : itens[0] || 'nenhuma';
  const texto = `# Índice das decisões vigentes

<!-- Gerado por scripts/decisoes_indice.mjs a partir da tabela "Índice" do docs/decisoes.md. Não edite à mão: rode o script. -->

Só as decisões **vigentes** (e as substituídas só em parte), uma por linha, na ordem do número (ADR 0017 do \`saas-standards\`, DEC-308).
O texto inteiro de cada uma fica no [registro](decisoes.md): busque o trecho com \`grep -n -A30 '^### DEC-NNN' docs/decisoes.md\`,
nunca o arquivo inteiro. "ver" aponta as decisões que completam ou substituem uma parte desta; "mapa" diz as páginas de
\`docs/mapa/\` que a citam. As substituídas, adiadas e concluídas ficam só no registro.

${linhas.map(x => x.texto).join('\n')}
`;
  return { texto, problemas };
}

// Devolve a lista do que está diferente; com gravar, escreve o índice.
export function aplicar(gravar) {
  const { texto, problemas } = gerar();
  const atual = fs.existsSync(INDICE) ? fs.readFileSync(INDICE, 'utf8') : '';
  if (atual !== texto) {
    if (gravar) fs.writeFileSync(INDICE, texto);
    else problemas.push(`${INDICE}: diferente do gerado da tabela "Índice" do ${REGISTRO}`);
  }
  return problemas;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const conferir = process.argv.includes('--conferir');
  const p = aplicar(!conferir);
  for (const x of p) console.log('❌ ' + x + (conferir ? '. Rode: node scripts/decisoes_indice.mjs' : ''));
  if (!p.length) console.log(conferir ? 'O índice das decisões bate com o registro.' : `Gravado: ${INDICE}.`);
  process.exit(p.length ? 1 : 0);
}
