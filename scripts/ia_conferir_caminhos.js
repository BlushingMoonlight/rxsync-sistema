// Conferir caminhos da resposta (DEC-207): antes de a resposta da assistente sair, cada caminho escrito (uma área do
// painel ou da Central seguida de "›") é conferido com a lista oficial dos caminhos de toque. Caminho que não existe: se a
// frase cita um campo conhecido, ou o último nome é o de uma tela conhecida, troca pelo caminho certo; se não der,
// troca por 'procure "…" na lupa do painel'. O que existe não muda. Nada da conversa sai daqui: só o número de trocas.
// GERADO pelo scripts/ia_listas.mjs --gravar a partir do scripts/caminhos_validos.json e deste molde
// (scripts/ia_conferir_caminhos.js). Não edite no n8n: mude o molde ou a lista e gere de novo (o verificar.mjs confere).
const D = /*DADOS*/{ arvore: {}, campos: [], telas: [], telasCentral: [], central: [] }/*FIM*/;
const norm = s => String(s == null ? '' : s).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/\s+/g, ' ').trim();
const letra = c => /[\p{L}\p{N}]/u.test(c || ' ');
function conferirCaminhos(texto) {
  let s = String(texto == null ? '' : texto), trocas = 0, voltas = 0;
  const raizes = Object.keys(D.arvore).sort((a, b) => b.length - a.length);
  let i = s.indexOf('›');
  while (i >= 0 && voltas++ < 60) {
    // a área: o nome da raiz que termina logo antes do "›" (asteriscos do negrito e espaços não contam)
    const ate = s.slice(0, i).replace(/[\s*_]+$/, '');
    const area = raizes.find(n => ate.endsWith(n) && !letra(ate.charAt(ate.length - n.length - 1)));
    if (!area) { i = s.indexOf('›', i + 1); continue; }
    const ini = ate.length - area.length;
    let no = D.arvore[area], pos = i, quebra = -1, ultimo = area;
    while (pos >= 0 && s[pos] === '›') {
      const bruto = s.slice(pos + 1), resto = bruto.replace(/^[\s*_]+/, ''), p0 = pos + 1 + (bruto.length - resto.length);
      if (/^["“]/.test(resto)) { pos = -1; i = p0; break; }   // o nome de um botão, entre aspas
      const fim = n => !letra(resto.charAt(n.length));
      const mais = resto.match(/^⋯(\s+Mais)?/);
      let filho = null, escrito = '';
      if (mais && no.Mais) { filho = 'Mais'; escrito = mais[0]; }
      else {
        const nomes = Object.keys(no).filter(k => k !== '*').sort((a, b) => b.length - a.length);
        filho = nomes.find(n => resto.startsWith(n) && fim(n)) || null; escrito = filho || '';
        if (!filho) { const c = nomes.find(n => n.includes(':') && resto.startsWith(n.split(':')[0]) && fim(n.split(':')[0])); if (c) { filho = c; escrito = c.split(':')[0]; } }
        if (!filho && no['*']) {   // um nome daquele lugar (o paciente, o médico, a clínica): vale qualquer um
          const m = resto.match(/^\(?[^›\n.;:!?]{1,60}?(?=\s*›)/);
          if (!m) { pos = -1; i = p0; break; }
          filho = '*'; escrito = m[0];
        }
      }
      if (!filho) { quebra = p0; break; }
      ultimo = escrito; no = no[filho] || {};
      const depois = s.slice(p0 + escrito.length).match(/^[\s*_]*›/);
      pos = depois ? p0 + escrito.length + depois[0].length - 1 : -1;
      if (pos < 0) i = p0 + escrito.length;
    }
    if (quebra < 0) { i = s.indexOf('›', Math.max(i + 1, pos < 0 ? i + 1 : pos + 1)); continue; }
    // o caminho não existe a partir de "quebra": os nomes inventados vão até a pontuação (um ou mais níveis)
    const corte = x => x.split(/\s+(?:para|onde|que|ou|no painel|do painel|na central|da central|e depois|e toque|e clique|e l[aá])\s/i)[0].replace(/\s+$/, '').slice(0, 40);
    let ini2 = quebra, pedaco = (s.slice(quebra).match(/^[^.,;:!?()\n"“”*›]{0,60}/) || [''])[0], mais;
    while ((mais = s.slice(ini2 + pedaco.length).match(/^[\s*_]*›[\s*_]*([^.,;:!?()\n"“”*›]{1,60})/))) { ini2 += pedaco.length + mais[0].length - mais[1].length; pedaco = mais[1]; }
    const pn = norm(pedaco);
    // a tela com esse nome: primeiro entre as do mesmo lugar (a Central ou o painel) em que o caminho começou
    const daCentral = D.central.includes(area), acha = l => l.find(([n]) => pn.startsWith(n) && !letra(pn.charAt(n.length)));
    const tela = daCentral ? (acha(D.telasCentral) || acha(D.telas)) : (acha(D.telas) || acha(D.telasCentral));
    const nome = tela ? pedaco.slice(0, tela[0].length) : corte(pedaco);
    quebra = ini2;
    // o campo conhecido citado na frase (da pontuação anterior à seguinte)
    const f0 = Math.max(s.lastIndexOf('\n', ini), s.lastIndexOf('. ', ini), s.lastIndexOf('? ', ini), s.lastIndexOf('! ', ini)) + 1;
    const f1 = (() => { const m = s.slice(quebra + nome.length).search(/[.!?](\s|$)|\n/); return m < 0 ? s.length : quebra + nome.length + m; })();
    const frase = norm(s.slice(f0, f1));
    const lugares = [...new Set(D.campos.filter(([n]) => frase.includes(n)).map(c => c[1]))];
    const naCentral = daCentral && !lugares.length && !tela;
    const novo = lugares.length === 1 ? lugares[0] : tela ? tela[1]
      : 'procure "' + (nome.trim() || ultimo) + '" ' + (naCentral ? 'na busca da Central' : 'na lupa do painel');
    s = s.slice(0, ini) + novo + s.slice(quebra + nome.length);
    trocas++;
    i = s.indexOf('›', ini + novo.length);
  }
  return { texto: s, trocas };
}
