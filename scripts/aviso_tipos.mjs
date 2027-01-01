// DEC-520 (sql/298): nenhum aviso some por falta de classificação. Todo tipo que o 02 reconhece (a lista TIPOS do "Resumir
// aviso (central)") e todo tipo que um SQL grava direto (rx_central_aviso_gravar) está na rx_aviso_tipos, com uma rota; e todo
// "Notificar (assunto)" com o texto fixo cai num tipo da lista, nunca em "outro".
// O texto montado noutro nó ou numa função do banco também é conferido: toda frase que começa com um desenho (o começo de todo aviso)
// cai num tipo, menos as que não vão ao Jean (a lista NAO_VAO, com o motivo).
// Quem usa: o verificar.mjs (em todo PR). Devolve os erros.
import fs from 'node:fs'; import path from 'node:path';
const ROTAS = ['agora', 'emergencia', 'guardar', 'tecnico'];
// O que começa com um desenho e não é aviso ao Jean. Nome de nó ou de função, ou o começo da frase.
const NAO_VAO = [
  [/^01 .*\|Montar aviso$/, 'o texto do e-mail da falha do 02'],
  [/^04 .*\|Depois do e-mail$/, 'a resposta à página da Central'],
  [/^10 .*\|(Classificar avaliação|Extrair dados|Montar aviso da equipe|Montar mensagem de pagamento|Montar|Verificar silêncio humano)$/, 'mensagem da clínica ou do paciente'],
  [/^13 .*\|Montar briefing$/, 'o resumo do dia da clínica'],
  [/^24 .*\|Aviso de (agenda|alteração|pacientes)$/, 'o movimento do painel (painel_movimento, pela categoria)'],
  [/^sql\|(rx_prosp_|rx_central_prosp|rx_demonstracao_site)/, 'a prospecção e a demonstração, que saíram do banco'],
  [/^sql\|rx_pagamento_mensagem$/, 'mensagem do paciente']
];
const FRASES_FORA = /^\S+\s*(Horário ocupado no|Lance no|Bloqueie também no|Cancele no|Confira no|Confirme com o paciente|Painel: |O e-mail "Sua assistente está no ar" NÃO saiu|O Asaas NÃO cancelou a assinatura \(código)/u;   // à clínica (12), painel_movimento, ou o fim de outro aviso
const DESENHO = '(?:\\p{Extended_Pictographic}|[⚠▶⏸↩✏])\\uFE0F? ?';
const primeira = s => s.split(/\n|\\n/)[0].replace(/\$\{[^}]*\}?/g, '1').replace(/\{\{.*?\}\}/g, '1');
function* frasesDosNos(lidos) {
  for (const { f, w } of lidos) if (!/^02 /.test(f)) for (const n of w.nodes)
    for (const m of String(n.parameters?.jsCode || n.parameters?.workflowInputs?.value?.texto || '').matchAll(new RegExp("(['`])(" + DESENHO + '(?:\\\\.|(?!\\1)[^\\\\])*)', 'gu'))) yield [`${f}|${n.name}`, primeira(m[2])];
}
function* frasesDoSql() {
  const ultima = new Map();
  for (const f of fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort())
    for (const m of fs.readFileSync(path.join('sql', f), 'utf8').matchAll(/CREATE (?:OR REPLACE )?FUNCTION (?:public\.)?(\w+)\s*\([\s\S]*?AS (\$\w*\$)([\s\S]*?)\2/g)) ultima.set(m[1], m[3]);
  // Quem grava direto já diz o tipo (conferido acima).
  for (const [nome, corpo] of ultima) if (!/rx_central_aviso_gravar\(/.test(corpo) && !/^rx_indicacao_desconto$|^rx_indicacao_pagou$/.test(nome))
    for (const m of corpo.matchAll(new RegExp("'(" + DESENHO + "(?:''|[^'])*)'", 'gu'))) yield ['sql|' + nome, primeira(m[1])];
}
export function lerTiposSql(pasta = 'sql') {
  let corpo = '';
  for (const f of fs.readdirSync(pasta).filter(x => /^\d{3}_.*\.sql$/.test(x)).sort())
    for (const m of fs.readFileSync(path.join(pasta, f), 'utf8').matchAll(/CREATE OR REPLACE FUNCTION rx_aviso_tipos\(\)[\s\S]*?\$\$([\s\S]*?)\$\$/g)) corpo = m[1];
  return [...corpo.matchAll(/\('([a-z0-9_]+)', '([a-z]+)', '([^']*)', '([^']*)', '([^']*)', '([^']*)'\)/g)].map(m => ({ tipo: m[1], rota: m[2], aviso: m[3], decidir: m[6] }));
}
export function conferirAvisos(lidos) {
  const erros = [], lista = lerTiposSql(), rota = new Map(lista.map(x => [x.tipo, x.rota]));
  if (!lista.length) return ['sql: não achei a rx_aviso_tipos (DEC-520)'];
  if (rota.size !== lista.length) erros.push('sql: a rx_aviso_tipos tem tipo repetido (DEC-520)');
  for (const x of lista) {
    if (!ROTAS.includes(x.rota)) erros.push(`sql: a rota "${x.rota}" do tipo ${x.tipo} não existe (DEC-520)`);
    if (['agora', 'emergencia'].includes(x.rota) && (!x.decidir || x.decidir.length > 200)) erros.push(`sql: o tipo ${x.tipo} chama o Jean e precisa dizer o que decidir, em até 200 letras (DEC-520)`);
  }
  // A Maria separa as causas de um mesmo aviso pelo texto do que decidir: dois iguais calariam um.
  const vistos = new Map();
  for (const x of lista.filter(x => x.rota === 'agora')) { const k = x.aviso + '|' + x.decidir; if (vistos.has(k)) erros.push(`sql: os tipos ${vistos.get(k)} e ${x.tipo} têm o mesmo aviso e o mesmo texto do que decidir; a Maria calaria um (DEC-520)`); vistos.set(k, x.tipo); }
  // Os que um SQL grava direto (o "outro" é a falha de uma rotina, sem nome próprio).
  for (const f of fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)))
    for (const m of fs.readFileSync(path.join('sql', f), 'utf8').matchAll(/rx_central_aviso_gravar\('[a-z_]+', '([a-z0-9_]+)'/g)) {
      const t = m[1] === 'calada_' ? 'calada' : m[1];
      if (t !== 'outro' && !rota.has(t)) erros.push(`sql/${f}: grava o aviso "${t}", que não está na rx_aviso_tipos (DEC-520)`);
    }
  const dois = lidos.find(x => /^02 - /.test(x.w.name));
  const js = String(dois?.w.nodes.find(n => n.name === 'Resumir aviso (central)')?.parameters?.jsCode || '');
  let tipos = [];
  try { tipos = new Function(js.slice(js.indexOf('const TIPOS = ['), js.indexOf('];', js.indexOf('const TIPOS = [')) + 2) + ' return TIPOS;')(); } catch { erros.push('n8n/02: não consegui ler a lista TIPOS do "Resumir aviso (central)" (DEC-520)'); }
  for (const [, t] of tipos) if (!rota.has(t)) erros.push(`n8n/02: o tipo "${t}" da lista TIPOS não está na rx_aviso_tipos (DEC-520)`);
  for (const { f, w } of lidos) for (const n of w.nodes) {
    const v = n.parameters?.workflowInputs?.value;
    if (!/^Notificar \(/.test(n.name) || !v || v.categoria === 'painel') continue;
    // O texto fixo: "=⚠️ ..." ou ={{ '⚠️ ...' + ... }}. O que vem inteiro do banco ou de outro nó tem cenário próprio.
    const cru = String(v.texto || ''), linha = (cru.startsWith('={{') ? (cru.match(/^=\{\{\s*'([^']*)'/) || [])[1] || '' : cru.slice(1)).split(/\n|\\n/)[0].replace(/\{\{.*?\}\}/g, '1').replace(/\{\{.*$/, '');
    if (linha.length > 8 && !tipos.some(([re]) => re.test(linha))) erros.push(`${f}: o aviso do "${n.name}" ("${linha.slice(0, 60)}") não cai em nenhum tipo do 02 e viraria "outro" (DEC-520)`);
  }
  for (const [onde, frase] of [...frasesDosNos(lidos), ...frasesDoSql()]) {
    if (frase.replace(/[^\p{L}]/gu, '').length < 4 || NAO_VAO.some(([re]) => re.test(onde)) || FRASES_FORA.test(frase) && !/banco não respondeu/.test(frase)) continue;
    if (!tipos.some(([re]) => re.test(frase))) erros.push(`${onde.replace('|', ': ')}: o aviso "${frase.slice(0, 70)}" não cai em nenhum tipo do 02 e viraria "outro" (DEC-520). Ponha na lista TIPOS e na rx_aviso_tipos ou, se não vai ao Jean, na NAO_VAO do scripts/aviso_tipos.mjs`);
  }
  return erros;
}
