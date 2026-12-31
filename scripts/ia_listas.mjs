// As listas das assistentes (workflows 06 e 13), geradas das listas oficiais (DEC-207 e DEC-209):
//   - os LUGARES que cada assistente pode citar, com o que fica em cada um (o catálogo de campos do painel), tirados
//     do scripts/caminhos_validos.json (cópia do rxsync-website, gravada pelo painel_alcance.mjs --gravar): a regra 12 das
//     instruções do 13 e a regra "Lugares" da rx_central_ia_prompt (workflow 06, no SQL mais novo que a cria);
//   - o nó "Conferir caminhos da resposta" do 13 e do 06 (o molde é o scripts/ia_conferir_caminhos.js);
//   - a lista dos AJUSTES que o assistente de gestão muda (o catálogo menos o "fora" do scripts/ajustes_assistente.json),
//     dentro do "Validar ação" do 13;
//   - o catálogo dos campos do registro do painel (a rx_painel_campos, DEC-419: o nome, a tela e se o valor pode ir ao
//     registro), no SQL mais novo que a cria.
// Uso: node scripts/ia_listas.mjs            mostra o que está diferente (sai com erro se houver)
//      node scripts/ia_listas.mjs --gravar   escreve nos workflows e no SQL mais novo que cria a rx_central_ia_prompt
// Quem usa: o verificar.mjs (confere que nada ficou diferente) e quem mudar a lista dos caminhos ou a dos ajustes.
import fs from 'node:fs'; import path from 'node:path'; import { mesmoConteudo } from './conteudo_json.mjs';
const ler = f => JSON.parse(fs.readFileSync(f, 'utf8'));
const norm = s => String(s == null ? '' : s).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/\s+/g, ' ').trim();
// Folhas e ações que as assistentes também podem citar (além das telas): conferidas com a lista dos caminhos.
const EXTRAS_PAINEL = ['Agenda › Nova consulta', 'Agenda › Mais › Bloquear horário', 'Pacientes › Novo paciente'];
const semParenteses = t => String(t).replace(/\s*\([^)]*\)/g, '').trim();
const TIPO = { text: 'texto', textarea: 'texto', textarea_limite: 'texto', tel: 'telefone', select: 'escolha', multi: 'lista', number: 'numero', switch: 'chave' };

export function listas(v = ler('scripts/caminhos_validos.json'), aj = ler('scripts/ajustes_assistente.json')) {
  const erros = [];
  for (const e of EXTRAS_PAINEL) if (!v.painel.includes(e)) erros.push(`o caminho "${e}" (EXTRAS_PAINEL do ia_listas.mjs) não está na lista dos caminhos`);
  for (const c of v.campos) if (!c.lugar || !v.painel.includes(c.lugar)) erros.push(`o campo "${c.chave}" está sem lugar na lista dos caminhos`);
  for (const k of Object.keys(aj.fora)) if (!v.campos.some(c => c.chave === k)) erros.push(`ajustes_assistente.json: "${k}" (fora) não é um campo do catálogo do painel`);
  for (const [k, o] of Object.entries(aj.outros)) if (!v.painel.includes(o.lugar)) erros.push(`ajustes_assistente.json: o lugar de "${k}" (${o.lugar}) não está na lista dos caminhos`);
  // ---- os lugares, com o que fica em cada um
  const doLugar = l => v.campos.filter(c => c.lugar === l).map(c => semParenteses(c.nome)).filter((x, i, t) => t.indexOf(x) === i);
  const telasPainel = [...new Set([...v.telas.painel, ...EXTRAS_PAINEL])].sort((a, b) => a.localeCompare(b, 'pt-BR'));
  const item = l => l + (doLugar(l).length ? ' (' + doLugar(l).join(', ') + ')' : '');
  const lugaresPainel = telasPainel.map(item).join('; ');
  const lugaresCentral = v.telas.central.join('; ');
  const regra13 = 'Lugares do painel: quando indicar onde mudar algo, use só um destes caminhos, escritos assim (entre parênteses, o que fica em cada lugar): '
    + lugaresPainel + '. Nunca invente outro caminho nem fale em "aba"; se o assunto não estiver nesta lista, diga para procurar pelo nome na lupa do painel.';
  const regra06 = ['- Lugares da Central: quando indicar onde fazer algo na Central, use só um destes caminhos, escritos assim: ' + lugaresCentral + '. Nunca invente outro caminho; se não souber o lugar, diga para procurar pelo nome na busca da Central.',
    '- Lugares do painel da clínica (o que a clínica vê em /painel/): quando disser onde a clínica muda algo, use só um destes caminhos (entre parênteses, o que fica em cada lugar): ' + lugaresPainel + '. Nunca invente outro caminho; se o assunto não estiver nesta lista, diga para a clínica procurar pelo nome na lupa do painel.'];
  // ---- o nó "Conferir caminhos da resposta"
  const arvore = (caminhos, exemplos) => { const raiz = {};
    for (const cam of caminhos) { let no = raiz; for (const parte of cam.split(' › ')) { const k = exemplos.includes(parte) ? '*' : parte; no[k] = no[k] || {}; no = no[k]; } }
    return raiz; };
  const telasUnicas = (caminhos, comRaiz) => { const por = new Map();
    for (const c of caminhos) { const n = norm(c.split(' › ').pop()); por.set(n, por.has(n) ? null : c); }
    return [...por].filter(([n, c]) => c && (comRaiz || c.includes(' › '))).sort((a, b) => b[0].length - a[0].length); };
  const camposNomes = v.campos.map(c => [norm(semParenteses(c.nome)), c.lugar]).filter(([n], i, t) => n.length >= 8 && t.findIndex(x => x[0] === n) === i);
  const dados13 = { arvore: arvore(v.painel, v.exemplos), campos: camposNomes, telas: telasUnicas(telasPainel), telasCentral: [], central: [] };
  const raizesCentral = [...new Set(v.central.map(c => c.split(' › ')[0]))];
  const dados06 = { arvore: arvore([...v.painel, ...v.central, ...v.central.map(c => 'Central › ' + c)], v.exemplos), campos: camposNomes,
    telas: telasUnicas(telasPainel), telasCentral: telasUnicas(v.telas.central, true), central: ['Central', ...raizesCentral.filter(r => !v.painel.some(p => p.split(' › ')[0] === r))] };
  const molde = fs.readFileSync('scripts/ia_conferir_caminhos.js', 'utf8');
  const no = (dados, rabo) => molde.replace(/\/\*DADOS\*\/[\s\S]*?\/\*FIM\*\//, () => JSON.stringify(dados)) + rabo;
  const no13 = no(dados13, `// Workflow 13: a resposta que o "Dizer o que mudou" montou. O resto (confirmar, o que mudou) segue igual.
const d = $('Dizer o que mudou').first().json;
const r = conferirCaminhos(d.resposta);
return [{ json: Object.assign({}, d, { resposta: r.texto, caminhos_trocados: r.trocas }) }];
`);
  const no06 = no(dados06, `// Workflow 06: o texto que o banco devolveu (já mascarado). As propostas e a pergunta vencida passam como vieram.
const e = $json.r || {};
if (e.ok !== true || typeof e.texto !== 'string') return [{ json: { r: e, caminhos_trocados: 0 } }];
const r = conferirCaminhos(e.texto);
return [{ json: { r: Object.assign({}, e, { texto: r.texto }), caminhos_trocados: r.trocas } }];
`);
  // ---- os ajustes do assistente de gestão
  const entra = v.campos.filter(c => !aj.fora[c.chave]);
  const ajustes = Object.fromEntries(entra.map(c => [c.chave, Object.assign({ n: semParenteses(c.nome), t: TIPO[c.tipo] || 'texto', l: c.lugar },
    c.opcoes ? { o: c.opcoes } : {}, c.padrao ? { p: c.padrao } : {}, c.limite ? { m: c.limite } : {}, c.recurso ? { r: c.recurso } : {})]));
  const fora = Object.fromEntries(Object.keys(aj.fora).map(k => { const c = v.campos.find(x => x.chave === k); return [k, { n: semParenteses(c ? c.nome : k), l: c ? c.lugar : '' }]; }));
  const outros = Object.fromEntries(Object.entries(aj.outros).map(([k, o]) => [k, Object.assign({ n: o.nome, l: o.lugar }, o.recurso ? { r: o.recurso } : {})]));
  const blocoAjustes = '// ajustes-ia: começo (GERADO pelo scripts/ia_listas.mjs --gravar a partir do catálogo do painel e do scripts/ajustes_assistente.json; não edite à mão)\n'
    + 'const AJUSTES = ' + JSON.stringify(ajustes) + ';\nconst AJUSTES_FORA = ' + JSON.stringify(fora) + ';\nconst AJUSTES_OUTROS = ' + JSON.stringify(outros) + ';\n// ajustes-ia: fim';
  // ---- o catálogo do registro do painel (DEC-419): o valor só vai ao registro nos ajustes que não são dado pessoal
  const VALOR_REGISTRO = { switch: 'chave', select: 'ajuste', number: 'ajuste', multi: 'ajuste' };
  const campos = Object.fromEntries(v.campos.map(c => [c.chave, Object.assign({ n: semParenteses(c.nome), l: c.lugar }, VALOR_REGISTRO[c.tipo] ? { v: VALOR_REGISTRO[c.tipo] } : {})]));
  return { erros, regra13, regra06, no13, no06, blocoAjustes, campos, entra: entra.map(c => c.chave), acoesOutros: Object.values(aj.outros).flatMap(o => o.acoes) };
}
const sqlTexto = t => "'" + t.replace(/'/g, "''") + "'";
// Aplica (gravar = true) ou só compara. Devolve a lista do que está diferente.
export function aplicar(gravar) {
  const L = listas(); const dif = [...L.erros];
  const arq = n => path.join('n8n', fs.readdirSync('n8n').find(x => x.startsWith(n + ' - ')));
  const trocar = (f, fn) => { const w = ler(f), antes = structuredClone(w); fn(w); if (!mesmoConteudo(w, antes)) { dif.push(`${f}: diferente das listas`); if (gravar) fs.writeFileSync(f, JSON.stringify(w, null, 2) + (fs.readFileSync(f, 'utf8').endsWith('\n') ? '\n' : '')); } };
  const noDe = (w, nome, f) => { const n = w.nodes.find(x => x.name === nome); if (!n) dif.push(`${f}: falta o nó "${nome}"`); return n; };
  trocar(arq('13'), w => { const f = '13';
    // As instruções ficam no campo "sistema" do "Montar as instruções (dono)" (DEC-321).
    const mi = noDe(w, 'Montar as instruções (dono)', f), ag = mi && (mi.parameters.assignments.assignments || []).find(a => a.name === 'sistema');
    if (mi && !ag) dif.push('13: falta o campo "sistema" no "Montar as instruções (dono)"');
    if (ag) { const sm = String(ag.value || ''), m = sm.match(/\n12\. Lugares do painel:[^\n]*/);
      if (!m) dif.push('13: não achei a regra 12 ("Lugares do painel") nas instruções do "Montar as instruções (dono)"'); else ag.value = sm.replace(m[0], () => '\n12. ' + L.regra13); }
    const cc = noDe(w, 'Conferir caminhos da resposta', f); if (cc) cc.parameters.jsCode = L.no13;
    const va = noDe(w, 'Validar ação', f); if (va) { const m = va.parameters.jsCode.match(/\/\/ ajustes-ia: começo[\s\S]*?\/\/ ajustes-ia: fim/);
      if (!m) dif.push('13: não achei o bloco "ajustes-ia" no "Validar ação"'); else va.parameters.jsCode = va.parameters.jsCode.replace(m[0], () => L.blocoAjustes); } });
  trocar(arq('06'), w => { const cc = noDe(w, 'Conferir caminhos da resposta', '06'); if (cc) cc.parameters.jsCode = L.no06; });
  // A regra dos lugares do 06 mora no banco: o SQL mais novo que cria a rx_central_ia_prompt.
  const sqls = fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort().filter(x => /FUNCTION rx_central_ia_prompt\(/.test(fs.readFileSync(path.join('sql', x), 'utf8')));
  const fsql = path.join('sql', sqls.pop()), t = fs.readFileSync(fsql, 'utf8');
  const m = t.match(/( *)-- lugares-ia: começo[^\n]*\n[\s\S]*?-- lugares-ia: fim/);
  if (!m) dif.push(`${fsql}: a rx_central_ia_prompt em vigor não tem o bloco "lugares-ia" (gerado da lista dos caminhos)`);
  else {
    const novo = m[1] + '-- lugares-ia: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)\n'
      + L.regra06.map((r, i) => m[1] + '|| ' + sqlTexto(r) + (i < L.regra06.length - 1 ? " || E'\\n'" : '')).join('\n') + '\n' + m[1] + '-- lugares-ia: fim';
    if (novo !== m[0]) { dif.push(`${fsql}: os lugares da rx_central_ia_prompt estão diferentes da lista dos caminhos`); if (gravar) fs.writeFileSync(fsql, t.replace(m[0], () => novo)); }
  }
  // O catálogo do registro do painel (DEC-419) mora no banco: o SQL mais novo que cria a rx_painel_campos.
  const sqlsC = fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort().filter(x => /FUNCTION rx_painel_campos\(/.test(fs.readFileSync(path.join('sql', x), 'utf8')));
  if (!sqlsC.length) dif.push('sql/: nenhum SQL cria a rx_painel_campos (o catálogo do registro do painel)');
  else {
    const fc = path.join('sql', sqlsC.pop()), tc = fs.readFileSync(fc, 'utf8');
    const mc = tc.match(/( *)-- campos-painel: começo[^\n]*\n[\s\S]*?-- campos-painel: fim/);
    if (!mc) dif.push(`${fc}: a rx_painel_campos em vigor não tem o bloco "campos-painel" (gerado da lista dos caminhos)`);
    else {
      const novoC = mc[1] + '-- campos-painel: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)\n'
        + mc[1] + sqlTexto(JSON.stringify(L.campos)) + '\n' + mc[1] + '-- campos-painel: fim';
      if (novoC !== mc[0]) { dif.push(`${fc}: o catálogo da rx_painel_campos está diferente da lista dos caminhos`); if (gravar) fs.writeFileSync(fc, tc.replace(mc[0], () => novoC)); }
    }
  }
  return dif;
}
if (process.argv[1] && path.resolve(process.argv[1]) === path.resolve('scripts/ia_listas.mjs')) {
  const gravar = process.argv.includes('--gravar'), dif = aplicar(gravar);
  for (const d of dif) console.log((gravar ? '✎ ' : '✗ ') + d);
  if (!dif.length) console.log('Tudo igual às listas.');
  process.exit(dif.some(d => !/diferente/.test(d)) || (!gravar && dif.length) ? 1 : 0);
}
