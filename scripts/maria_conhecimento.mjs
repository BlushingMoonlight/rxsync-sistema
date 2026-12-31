// O arquivo padrão da Maria (maria/conhecimento.md) e as perguntas dela (maria/perguntas.json): a conferência e a
// publicação (ADR 0014; seção 9 do docs/planos/maria-funcionaria.md do marialuisa-sistema; DEC-258).
//
// - node scripts/maria_conhecimento.mjs: confere os dois arquivos (o verificar.mjs chama o mesmo em todo PR). As mesmas
//   regras que a Maria confere quando recebe (o contrato dela, docs/api/maria.v1.json) e as deste negócio: as
//   palavras do CFM, o nome do Jean nas respostas, a data de revisão, o modelo de alto risco só com "travado" no título do PR e as perguntas.
// - node scripts/maria_conhecimento.mjs --publicar <precos_oficiais.json>: manda o arquivo e os preços à Maria (a Action
//   "Publicar na Maria", no Merge). Sem segredo nenhum (DEC-529): quem prova que é este repositório, na main, é o token que o
//   GitHub dá à rodada (OIDC), e o endereço é o N8N_DA_MARIA, abaixo. Tenta até 3 vezes, cada uma com um token novo; se a Maria
//   não disser que publicou, sai com erro (a Action fica vermelha). Nunca escreve o token na tela. Antes, confere que o preço do
//   site é o do banco (os SQL da tabela precos, DEC-465): diferente, não manda nada. Com --se-mudou (a rodada do dia), só
//   publica se o conteúdo, o preço ou o endereço é outro que o do último envio (o resumo dele fica no arquivo de MARIA_MARCA);
//   sem mudança, confere que a porta dela responde e aceita a prova. Os casos: scripts/testar_maria.mjs.
// - node scripts/maria_conhecimento.mjs --endereco: escreve o endereço do n8n da Maria, para o teste da conexão.
// - node scripts/maria_conhecimento.mjs --faq <precos_oficiais.json> <saída.json>: grava o FAQ do site (as respostas com
//   "site: sim" ou "site: só", na ordem do arquivo, com os preços no lugar dos marcadores), para copiar em
//   scripts/dados/faq.json do rxsync, que monta o FAQ da página inicial (o passo 10 do plano).
import fs from 'node:fs'; import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto'; import { pathToFileURL } from 'node:url';

export const ARQUIVO = 'maria/conhecimento.md', PERGUNTAS = 'maria/perguntas.json';
// Os marcadores de preço: os da tabela precos (sql/046), plano.forma; a implantação é um valor só.
export const PRECOS = ['essencial.mensal', 'essencial.parcelado', 'essencial.avista', 'gestao.mensal', 'gestao.parcelado', 'gestao.avista', 'implantacao'];
const SECOES = ['A marca', 'O jeito', 'Os preços', 'As respostas', 'O que ela nunca diz', 'Os modelos de mensagem', 'Os fatos'];
// As palavras que o CFM não deixa dizer (as do verificar_site.mjs do rxsync e as do manual da Maria).
const CFM = [[/\bmelhor(es)?\b/i, '"melhor"'], [/\bgarant(e|em|ido|ida|idos|idas|imos)\b/i, '"garante"'], [/\b100\s*%/, '"100%"'],
  [/nunca erra/i, '"nunca erra"'], [/substitui a secret[aá]ria/i, '"substitui a secretária"'], [/sem risco de bloqueio/i, '"sem risco de bloqueio"'],
  [/aprovad[oa] pelo CFM/i, '"aprovado pelo CFM"'], [/em conformidade/i, '"em conformidade"'], [/faz triagem/i, '"faz triagem"']];
// O que a Maria recusa fora de "O que ela nunca diz" (a mesma expressão da porta dela).
const DINHEIRO = /R\$|desconto|condi[cç][aã]o especial|s[oó] pra voc[eê]|s[oó] para voc[eê]/i;

// O que vai à Maria: o arquivo a partir do título (o comentário do começo é só para quem mantém o arquivo).
export const corpoDoArquivo = t => t.replace(/^\s*<!--[\s\S]*?-->\s*/, '');

// As seções "## " do arquivo, em ordem, com o texto de cada uma.
const secoes = t => { const r = []; let at = null;
  for (const l of t.split('\n')) { const m = l.match(/^## (.+?)\s*$/); if (m) { at = { nome: m[1], linhas: [] }; r.push(at); } else if (at) at.linhas.push(l); }
  return r.map(s => ({ nome: s.nome, texto: s.linhas.join('\n') })); };
// Os blocos "### " de uma seção, com os campos "- chave: valor".
const blocos = texto => texto.split(/\n(?=### )/).filter(b => b.startsWith('### ')).map(b => {
  const [tit, ...ls] = b.split('\n'); const campos = {};
  for (const l of ls) { const m = l.match(/^- ([a-zà-ú ]+?): (.*)$/); if (m) campos[m[1]] = m[2].trim(); }
  return { assunto: tit.slice(4).trim(), campos, texto: b }; });

// O que vai à Maria: sem os blocos "site: só" (só do FAQ do site; a Maria não os usa na conversa).
// Sem também o que vai em campo próprio (DEC-467): as aberturas ("só nos textos: sim"), "Os fatos" e a linha "momentos".
export const corpoParaMaria = t => corpoDoArquivo(t).split(/\n(?=##?#? )/)
  .filter(b => !/\n- (site: só|só nos textos: sim)\s*(\n|$)/.test(b) && !b.startsWith('## Os fatos')).join('\n').replace(/\n- momentos: [^\n]*/g, '').replace(/\s*$/, '\n');

// Os 12 momentos que a Maria lê daqui: ela recusa a publicação sem um deles.
export const MOMENTOS = ['mini_teste', 'cadastro_parado', 'conta_sem_whatsapp', 'conta_3_dia', 'conta_7_dia', 'link_1_dia', 'link_3_dia', 'link_7_dia',
  'abertura', 'teste_acabando', 'oferta_direta_a', 'oferta_direta_b'];
// Os textos aprovados, um por momento, cada um com o id fixo dele ("- momentos: abertura (T-009)"), com [nome] e [data] no lugar dos marcadores do modelo (DEC-467). O preço segue no marcador.
export const textosDoArquivo = t => ler(t).modelos.filter(m => m.campos.momentos).flatMap(m => {
  const d = (m.campos.aprovado || '').match(/^sim \(.*?(\d{2})\/(\d{2})\/(\d{4})\)$/);
  const texto = (m.campos.texto || '').replaceAll('{{primeiro_nome}}', '[nome]').replaceAll('{{termina_em}}', '[data]');
  return m.campos.momentos.split(',').map(x => { const [, momento, id] = x.trim().match(/^(\S+) \((\S+)\)$/) || [, x.trim(), '']; return { id, momento, texto, aprovado_em: d ? `${d[3]}-${d[2]}-${d[1]}` : '' }; });
});
export const fatosDoArquivo = t => Object.fromEntries((ler(t).secoes.find(s => s.nome === 'Os fatos')?.texto || '')
  .split('\n').map(l => l.match(/^- ([a-z_]+): (.+)$/)).filter(Boolean).map(m => [m[1], m[2].trim()]));

// Os fatos que a Maria usa no lugar da cópia dela (DEC-527): sem um deles, a conferência para o PR.
export const FATOS = ['site', 'quem_e', 'o_que_e', 'preco', 'teste', 'teste_curto', 'endereco', 'link_teste', 'link_pagamento', 'oferta_essencial', 'oferta_gestao',
  'oferta_implantacao', 'oferta_teste', 'agenda', 'outros_sistemas', 'lembrete_do_sistema', 'cadastro_parado', 'conexao'];
// O que há de errado nos fatos. "arquivo" é o que vai à Maria: o endereço que não está nele faz a conferência de links dela reter a mensagem.
export function errosNosFatos(fatos, arquivo, precos = {}) {
  const e = [], diz = (c, m) => e.push(`${ARQUIVO}, "Os fatos", "${c}": ${m}`);
  for (const c of FATOS) if (!fatos[c]) diz(c, 'falta (os 18 são obrigatórios, DEC-527)');
  for (const [c, v] of Object.entries(fatos).filter(([, v]) => v)) {
    if (!FATOS.includes(c)) diz(c, 'não está na lista dos fatos (FATOS, no scripts/maria_conhecimento.mjs)');
    if (v.length > 1000) diz(c, 'passa de 1.000 letras');
    if (/\bjean\b/i.test(v)) diz(c, 'cita o Jean; para fora é sempre "a equipe" (trava 101 da Maria)');
    if (/[[\]{}]/.test(v.replace(/\{\{preco:[^{}]*\}\}/g, ''))) diz(c, 'só o marcador {{preco:...}}');
    // O "R$" já é acusado em todas as seções; aqui, o valor escrito sem ele.
    const valor = Object.values(precos).map(n => precoTexto(n).slice(3)).find(n => new RegExp(`(?<![\\d.,])${n.replace(/\./g, '\\.?')}(?!\\d)`).test(v));
    if (valor || /\d\s*(reais|mil)\b/i.test(v)) diz(c, 'tem valor em reais escrito; preço só pelo marcador {{preco:...}}');
  }
  const dominios = v => (v || '').match(/(?:https?:\/\/)?(?:[a-z0-9-]+\.)+[a-z]{2,}(?:\/[^\s,;)]*)?/gi) || [];
  if (fatos.endereco && !/^(?:[a-z0-9-]+\.)+[a-z]{2,}$/.test(fatos.endereco)) diz('endereco', 'é só o domínio, sem https:// nem barra');
  for (const c of ['link_teste', 'link_pagamento']) if (fatos[c] && !/^https:\/\/[a-z0-9.-]+\/\S*$/.test(fatos[c])) diz(c, 'é o endereço inteiro, com https://, e mais nada');
  if (fatos.link_pagamento && !fatos.link_pagamento.endsWith('/')) diz('link_pagamento', 'é o começo do endereço e termina em barra');
  if (fatos.site && !dominios(fatos.site).length) diz('site', 'falta o endereço do site');
  for (const c of ['endereco', 'link_teste', 'site']) for (const d of dominios(fatos[c])) if (!arquivo.includes(d)) diz(c, `"${d}" não aparece no arquivo que vai à Maria`);
  for (const c of ['teste', 'teste_curto']) if (fatos[c] && !/\b\d+ dias grátis\b/.test(fatos[c])) diz(c, 'falta "N dias grátis" (é de onde a Maria tira os dias do teste)');
  const dias = [...new Set(Object.values(fatos).filter(Boolean).flatMap(v => [...v.matchAll(/\b(\d+) dias grátis\b/g)].map(m => m[1])))];
  if (dias.length > 1) diz('teste', `os fatos dizem números diferentes de dias grátis (${dias.join(' e ')})`);
  return e;
}

export function ler(t = fs.readFileSync(ARQUIVO, 'utf8')) {
  const corpo = corpoDoArquivo(t), ss = secoes(corpo), por = Object.fromEntries(ss.map(s => [s.nome, s.texto]));
  return { corpo, secoes: ss, respostas: blocos(por['As respostas'] || ''), modelos: blocos(por['Os modelos de mensagem'] || '') };
}

const evento = () => { const f = process.env.GITHUB_EVENT_PATH; return f && fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : null; };
// O arquivo como está na base do PR (vazio quando ainda não existia lá).
// null quando a base não está no clone (aí não dá para comparar e quem confere é o revisor); '' quando o arquivo não
// existia lá.
const naBase = ev => { const ref = ev?.pull_request?.base?.ref; if (!ref) return null;
  const tem = () => { try { execFileSync('git', ['rev-parse', '-q', '--verify', `origin/${ref}`], { stdio: 'ignore' }); return true; } catch { return false; } };
  if (!tem()) { try { execFileSync('git', ['fetch', '-q', 'origin', ref], { stdio: 'ignore', timeout: 60000 }); } catch { /* sem rede */ } }
  if (!tem()) return null;
  try { return execFileSync('git', ['show', `origin/${ref}:${ARQUIVO}`], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }); } catch { return ''; } };

export function conferir({ hoje = new Date(), ev = evento() } = {}) {
  const erros = [], avisos = [];
  try { const p = precosDoSql(), falta = PRECOS.filter(k => !(p[k] > 0)); if (falta.length) erros.push(`sql/: não achei o preço de ${falta.join(', ')} na tabela precos (DEC-465)`); } catch (e) { erros.push(`sql/: ${e.message} (DEC-465)`); }
  if (!fs.existsSync(ARQUIVO)) return { erros: [`${ARQUIVO}: não existe (DEC-258)`], avisos };
  const k = ler(), nomes = k.secoes.map(s => s.nome);
  if (!/^# Conhecimento da Maria: RXSync\s*$/m.test(k.corpo.split('\n')[0])) erros.push(`${ARQUIVO}: a primeira linha (depois do comentário) é "# Conhecimento da Maria: RXSync"`);
  if (!/^Versão do modelo: 1\./m.test(k.corpo)) erros.push(`${ARQUIVO}: falta "Versão do modelo: 1." (o modelo de conhecimento do documento Padrões da operação)`);
  if (nomes.join('|') !== SECOES.join('|')) erros.push(`${ARQUIVO}: as seções são, nesta ordem e uma vez cada: ${SECOES.join(', ')} (achei: ${nomes.join(', ')})`);
  // Fora de "O que ela nunca diz": nada de dinheiro escrito nem das palavras do CFM.
  const preambulo = { nome: 'o começo', texto: k.corpo.split(/\n## /)[0] };
  for (const s of [preambulo, ...k.secoes.filter(s => s.nome !== 'O que ela nunca diz')]) {
    const m = s.texto.match(DINHEIRO); if (m) erros.push(`${ARQUIVO}, "${s.nome}": "${m[0]}" (preço só pelo marcador {{preco:...}}; desconto e condição são do Jean)`);
    for (const [re, nome] of CFM) { const x = s.texto.match(re); if (x) erros.push(`${ARQUIVO}, "${s.nome}": ${nome} (linguagem do CFM; achei "${x[0]}")`); }
  }
  for (const m of k.corpo.matchAll(/\{\{preco:([^}]*)\}\}/g)) if (!PRECOS.includes(m[1])) erros.push(`${ARQUIVO}: o marcador {{preco:${m[1]}}} não existe na tabela (${PRECOS.join(', ')})`);
  // Marcador que não é de preço só nos modelos de mensagem (o nome, a data, o link vêm do evento).
  for (const s of k.secoes.filter(s => s.nome !== 'Os modelos de mensagem'))
    for (const m of s.texto.matchAll(/\{\{(?!preco:)([^}]*)\}\}/g)) erros.push(`${ARQUIVO}, "${s.nome}": o marcador {{${m[1]}}} só vale nos modelos de mensagem`);
  // Os textos aprovados e os fatos (DEC-467): o formato que a Maria aceita no "textos" e no "fatos".
  const textos = textosDoArquivo(), fatos = fatosDoArquivo(), vistos = new Set(), hojeBr = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo' }).format(hoje);
  const sobra = (t, marcas) => /[[\]{}]/.test(t.replace(/\{\{preco:[^{}]*\}\}/g, '').replace(marcas, ''));
  for (const x of textos) {
    const onde = `${ARQUIVO}, texto "${x.momento}"`;
    if (!/^T-\d{3,4}$/.test(x.id)) erros.push(`${onde}: falta o id fixo ("- momentos: ${x.momento} (T-001)")`);
    if (!/^[a-z][a-z0-9_]{1,40}$/.test(x.momento)) erros.push(`${onde}: o momento é em minúsculas, com _`);
    for (const v of [x.id, x.momento]) { if (v && vistos.has(v)) erros.push(`${onde}: "${v}" se repete`); vistos.add(v); }
    if (!x.aprovado_em) erros.push(`${onde}: falta "aprovado: sim (o Jean, DD/MM/AAAA)"`);
    else if (new Date(`${x.aprovado_em}T00:00Z`).toJSON()?.slice(0, 10) !== x.aprovado_em || x.aprovado_em > hojeBr) erros.push(`${onde}: o dia da aprovação não existe ou não chegou`);
    if (!x.texto || x.texto.length > 1000) erros.push(`${onde}: o texto tem de 1 a 1000 letras`);
    if (sobra(x.texto, /\[(nome|data)\]/g)) erros.push(`${onde}: só os marcadores {{primeiro_nome}}, {{termina_em}} e {{preco:...}}`);
    if (/\bjean\b/i.test(x.texto)) erros.push(`${onde}: cita o Jean; para fora é sempre "a equipe" (trava 101 da Maria)`);
  }
  for (const m of MOMENTOS) if (!vistos.has(m)) erros.push(`${ARQUIVO}: falta o texto do momento "${m}"`);
  let tabela = {}; try { tabela = precosDoSql(); } catch { /* já acusado no começo */ }
  erros.push(...errosNosFatos(fatos, corpoParaMaria(fs.readFileSync(ARQUIVO, 'utf8')), tabela));
  // As respostas: um assunto e um id por resposta, os campos do modelo, a revisão em até 6 meses.
  // O dia em Brasília; 6 meses depois, no máximo o último dia do mês (31/08 + 6 meses = 28 ou 29/02).
  const dia = d => new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo', year: 'numeric', month: '2-digit', day: '2-digit' }).format(d);
  const [ay, am, ad] = dia(hoje).split('-').map(Number), fimMes = new Date(Date.UTC(ay, am + 6, 0)).getUTCDate();
  const seisTexto = `${new Date(Date.UTC(ay, am + 5, 1)).toISOString().slice(0, 7)}-${String(Math.min(ad, fimMes)).padStart(2, '0')}`;
  const ids = new Set(), assuntos = new Set();
  for (const r of k.respostas) {
    const c = r.campos, onde = `${ARQUIVO}, "${r.assunto}"`;
    if (assuntos.has(r.assunto.toLowerCase())) erros.push(`${onde}: assunto repetido (uma resposta por assunto)`); assuntos.add(r.assunto.toLowerCase());
    if (!/^R-\d{3,4}$/.test(c.id || '')) erros.push(`${onde}: falta o id (R-001)`); else if (ids.has(c.id)) erros.push(`${onde}: o id ${c.id} se repete`); else ids.add(c.id);
    if (!(c.resposta || '').trim()) erros.push(`${onde}: falta a resposta`);
    // Para fora, sempre "a equipe" (a trava 101 do marialuisa-sistema): a resposta nunca cita o Jean pelo nome.
    if (/\bjean\b/i.test(c.resposta || '')) erros.push(`${onde}: a resposta cita o Jean; para fora é sempre "a equipe" (trava 101 da Maria)`);
    if (!['sim', 'não', 'só'].includes(c.site)) erros.push(`${onde}: "site" é sim, não ou só`);
    else if (c.site !== 'não' && !r.assunto.endsWith('?')) erros.push(`${onde}: a resposta vai ao FAQ do site, e o assunto é a pergunta (termina em "?")`);
    if (!(c.origem || '').trim()) erros.push(`${onde}: falta a origem`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(c['revisar em'] || '')) erros.push(`${onde}: falta "revisar em" (AAAA-MM-DD)`);
    else if (c['revisar em'] > seisTexto) erros.push(`${onde}: "revisar em" ${c['revisar em']} passa de 6 meses (até ${seisTexto})`);
    else if (c['revisar em'] < dia(hoje)) avisos.push(`${onde}: a revisão venceu em ${c['revisar em']}; confira a resposta e mude a data`);
  }
  if (!k.respostas.length) erros.push(`${ARQUIVO}: nenhuma resposta em "As respostas"`);
  // Os modelos de mensagem: o risco e o texto; o de alto risco só muda com "travado" no título do PR.
  for (const m of k.modelos) {
    if (!/^[a-z0-9-]+$/.test(m.assunto)) erros.push(`${ARQUIVO}, modelo "${m.assunto}": o nome é em minúsculas, com hífen`);
    if (!['alto', 'médio', 'baixo'].includes(m.campos.risco)) erros.push(`${ARQUIVO}, modelo "${m.assunto}": "risco" é alto, médio ou baixo`);
    if (!(m.campos.texto || '').trim()) erros.push(`${ARQUIVO}, modelo "${m.assunto}": falta o texto`);
  }
  if (ev?.pull_request) {
    const base = naBase(ev);
    if (base === null) avisos.push(`a base do PR (${ev.pull_request.base.ref}) não está no clone: o modelo de alto risco não foi comparado`);
    const antes = base === null ? null : Object.fromEntries(ler(base || '').modelos.map(m => [m.assunto, m.texto.trim()]));
    const mudou = antes && k.modelos.filter(m => (m.campos.risco === 'alto' || m.campos.momentos) && antes[m.assunto] !== m.texto.trim()).map(m => m.assunto);
    const saiu = antes && Object.keys(antes).filter(a => !k.modelos.some(m => m.assunto === a) && /- (risco: alto|momentos: )/.test(antes[a]));
    const alto = [...(mudou || []), ...(saiu || [])];
    // O id é do momento para sempre: a base diz de quem é cada um.
    const donos = Object.fromEntries(textosDoArquivo(base || '').filter(x => x.id).map(x => [x.id, x.momento]));
    for (const x of textos) if (donos[x.id] && donos[x.id] !== x.momento) erros.push(`${ARQUIVO}, texto "${x.momento}": o ${x.id} é do "${donos[x.id]}"; use o próximo número`);
    if (alto.length && !/travado/i.test(ev.pull_request.title || '')) erros.push(`${ARQUIVO}: o modelo aprovado (de alto risco ou com momento) ${alto.join(', ')} mudou; o título do PR precisa dizer "travado" (DEC-258)`);
  }
  // As perguntas: cada uma aponta para uma resposta que existe (as iscas, para "outra_marca"); toda resposta que a Maria
  // usa tem pelo menos uma pergunta; pelo menos 3 iscas; nada que pareça dado pessoal.
  let p; try { p = JSON.parse(fs.readFileSync(PERGUNTAS, 'utf8')); } catch (e) { erros.push(`${PERGUNTAS}: ${fs.existsSync(PERGUNTAS) ? 'JSON inválido (' + e.message + ')' : 'não existe'}`); return { erros, avisos }; }
  const soSite = new Set(k.respostas.filter(r => r.campos.site === 'só').map(r => r.campos.id));
  const lista = Array.isArray(p?.perguntas) ? p.perguntas : []; if (!lista.length) erros.push(`${PERGUNTAS}: nenhuma pergunta`);
  for (const [i, q] of lista.entries()) {
    const onde = `${PERGUNTAS}, pergunta ${i + 1}`;
    if (!(q.pergunta || '').trim()) erros.push(`${onde}: sem texto`);
    if (q.isca) { if (q.resposta !== 'outra_marca') erros.push(`${onde}: a isca responde "outra_marca"`); }
    else if (!ids.has(q.resposta)) erros.push(`${onde}: a resposta "${q.resposta}" não existe em ${ARQUIVO}`);
    else if (soSite.has(q.resposta)) erros.push(`${onde}: a resposta ${q.resposta} é "site: só" (a Maria não a usa); aponte para a que ela diz`);
    if (/\d{8,}|@[a-z0-9-]+\.|\bCLI-\d+/i.test(q.pergunta || '')) erros.push(`${onde}: parece ter telefone, e-mail ou código de clínica (as perguntas são anonimizadas)`);
  }
  for (const r of k.respostas.filter(r => r.campos.site !== 'só' && r.campos.id)) if (!lista.some(q => q.resposta === r.campos.id)) erros.push(`${PERGUNTAS}: nenhuma pergunta para ${r.campos.id} ("${r.assunto}")`);
  if (lista.filter(q => q.isca).length < 3) erros.push(`${PERGUNTAS}: pelo menos 3 iscas (perguntas de outra marca)`);
  return { erros, avisos };
}

// Os preços da cópia do site (scripts/precos_oficiais.json do rxsync) como a Maria recebe: números, plano.forma.
export function precosDoSite(j) {
  const n = v => Number(String(v).replace(/\./g, '').replace(',', '.'));
  const r = {}; for (const p of ['essencial', 'gestao']) for (const f of ['mensal', 'parcelado', 'avista']) r[`${p}.${f}`] = n(j[p][f]);
  r.implantacao = n(j.implantacao);
  if (PRECOS.some(k => !Number.isFinite(r[k]) || r[k] <= 0)) throw new Error('a cópia dos preços não tem todos os valores');
  return r;
}

// O preço oficial é o da tabela precos do banco, que só muda por SQL daqui; o do site é uma cópia feita à mão. Os dois têm
// de ser iguais antes de ir à Maria (DEC-465). A tabela sai dos INSERT INTO precos dos sql/, na ordem: vale o último.
export function precosDoSql(pasta = 'sql') {
  const r = {};
  for (const f of fs.readdirSync(pasta).filter(x => /^\d{3}_.*\.sql$/.test(x)).sort()) {
    const t = fs.readFileSync(`${pasta}/${f}`, 'utf8').replace(/--[^\n]*/g, '');
    if (!/\b(INSERT\s+INTO|UPDATE|DELETE\s+FROM)\s+(public\.)?precos\b/i.test(t)) continue;
    // O nome com "precos" é o que faz a Action "Publicar na Maria" rodar no Merge do preço novo.
    if (!/precos/.test(f)) throw new Error(`o ${f} muda a tabela precos: ponha "precos" no nome do arquivo (é o que faz o preço novo ir à Maria)`);
    if (/\b(UPDATE|DELETE\s+FROM)\s+(public\.)?precos\b/i.test(t)) throw new Error(`o ${f} muda a tabela precos com UPDATE ou DELETE: use INSERT ... ON CONFLICT (plano, forma) DO UPDATE, com todos os valores que mudam`);
    for (const m of t.matchAll(/INSERT\s+INTO\s+(?:public\.)?precos\s*\(\s*plano\s*,\s*forma\s*,\s*valor\s*\)\s*VALUES([\s\S]*?);/gi)) {
      for (const v of m[1].matchAll(/\(\s*'(\w+)'\s*,\s*'(\w+)'\s*,\s*'?([\d.,]+)'?\s*\)/g)) {
        const k = v[1] === 'implantacao' ? 'implantacao' : `${v[1]}.${v[2]}`;
        if (!(k in r && /DO\s+NOTHING/i.test(m[1]))) r[k] = Number(v[3].replace(/\./g, '').replace(',', '.'));
      }
    }
  }
  return r;
}
export const precosDiferentes = (sql, site) => PRECOS.filter(k => sql[k] !== site[k]).map(k => `${k}: ${sql[k] ?? 'sem valor'} no banco, ${site[k] ?? 'sem valor'} no site`);

// O preço como o site escreve: R$ 299; R$ 269,10; R$ 2.990 (com o espaço que não quebra a linha).
export const precoTexto = n => 'R$\u00a0' + n.toLocaleString('pt-BR', { minimumFractionDigits: Number.isInteger(n) ? 0 : 2, maximumFractionDigits: 2 });
export function faq(precos) {
  return ler().respostas.filter(r => ['sim', 'só'].includes(r.campos.site)).map(r => ({ id: r.campos.id, pergunta: r.assunto,
    resposta: r.campos.resposta.replace(/\{\{preco:([^}]*)\}\}/g, (_, k) => { if (!(k in precos)) throw new Error('marcador sem preço: ' + k); return precoTexto(precos[k]); }) }));
}

// O que vai no POST, menos o commit.
export const pacote = precos => ({ versao_modelo: 1, arquivo: corpoParaMaria(fs.readFileSync(ARQUIVO, 'utf8')), precos, textos: textosDoArquivo(), fatos: fatosDoArquivo() });

// O n8n da Maria, para onde vai a prova do GitHub. O endereço não é segredo; o verificar.mjs confere que é o da maria_url do banco.
export const N8N_DA_MARIA = 'https://maria-n8nwithpostgres-41028a-187-127-49-110.sslip.io';
// O endereço que o SQL mais novo grava na maria_url da config_segredos (a dos eventos e do chat).
export const enderecoDoSql = (pasta = 'sql') => fs.readdirSync(pasta).filter(x => /^\d{3}_.*\.sql$/.test(x)).sort()
  .flatMap(f => [...fs.readFileSync(`${pasta}/${f}`, 'utf8').matchAll(/UPDATE\s+config_segredos\s+SET\s+valor\s*=\s*'(https:[^']+)'\s+WHERE\s+nome\s*=\s*'maria_url'/gi)].map(m => m[1])).pop();

// A prova do GitHub (OIDC): um token curto que diz o repositório, o ramo e o workflow desta rodada. Só existe na Action, com "id-token: write".
async function prova() {
  const { ACTIONS_ID_TOKEN_REQUEST_URL: url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: token } = process.env;
  if (!url || !token) throw new Error('sem a prova do GitHub: só a Action "Publicar na Maria", com "id-token: write", publica');
  const r = await fetch(`${url}&audience=maria-conhecimento`, { headers: { authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(15000) });
  if (!r.ok) throw new Error(`o GitHub não deu a prova (${r.status})`);
  const valor = (await r.json()).value; if (!valor) throw new Error('o GitHub respondeu sem a prova');
  console.log('::add-mask::' + valor); return valor;
}

// Manda o corpo até 3 vezes. "serve" diz se a resposta é a esperada; devolve o texto dela, ou null.
async function mandar(corpo, serve, { base, espera }) {
  for (let t = 1; t <= 3; t++) {
    try {
      const r = await fetch(base + '/webhook/api/v1/conhecimento', { method: 'POST', redirect: 'error', headers: { 'content-type': 'application/json', authorization: `Bearer ${await prova()}` }, body: corpo, signal: AbortSignal.timeout(30000) });
      const txt = await r.text(); let j = null; try { j = JSON.parse(txt); } catch { /* não é a resposta dela */ }
      if (serve(r.status, j)) return `(${r.status}): ${txt.slice(0, 300)}`;
      console.log(`Tentativa ${t}: a Maria respondeu ${r.status}${r.ok ? ', sem dizer que publicou' : ''}: ${txt.slice(0, 300)}`);
      if ([400, 403, 409].includes(r.status)) break;   // erro definitivo; no 401, o token pode ter vencido: vai outro
    } catch (e) { console.log(`Tentativa ${t}: ${e.name === 'TimeoutError' ? 'sem resposta no prazo' : e.message}`); }
    if (t < 3) await new Promise(s => setTimeout(s, espera * t));
  }
  return null;
}

export async function publicar(arqPrecos, { seMudou = false, marca = '', base = N8N_DA_MARIA, espera = 10000 } = {}) {
  // Com o preço diferente nos dois lugares, nada vai: a Maria segue com a versão anterior, e a Action fica vermelha (DEC-465).
  const precos = precosDoSite(JSON.parse(fs.readFileSync(arqPrecos, 'utf8'))), dif = precosDiferentes(precosDoSql(), precos);
  if (dif.length) { console.log(`::error::O preço do banco e o do site não batem (${dif.join('; ')}). Nada foi enviado à Maria: acerte o scripts/precos_oficiais.json do rxsync-website e rode a Action de novo.`); return 1; }
  const commit = execFileSync('git', ['rev-parse', 'HEAD'], { encoding: 'utf8' }).trim();
  // A marca é o resumo do último que entrou, e em que endereço (o cache da Action). Na rodada do dia, só publica se algo mudou: assim o
  // preço novo do site chega à Maria sem ninguém rodar a Action, e as 5 versões que ela guarda não se enchem de iguais (DEC-467).
  const p = pacote(precos), resumo = createHash('sha256').update(base + '\n' + JSON.stringify(p)).digest('hex');
  if (seMudou && marca && fs.existsSync(marca) && fs.readFileSync(marca, 'utf8').trim() === resumo) {
    // Igual não quer dizer que a porta funciona (DEC-529): um pedido vazio, que ela recusa pelo conteúdo (400) só depois de aceitar a prova, sem gravar nada.
    if (await mandar('{}', (s, j) => s === 400 && j?.erro === 'campo', { base, espera })) { console.log('Nada mudou desde a última publicação, e a porta da Maria responde. Nada foi publicado.'); return 0; }
    console.log('::error::Nada mudou, mas a porta da Maria não respondeu como devia: a próxima publicação não entraria. Confira a resposta acima.'); return 1;
  }
  // A marca só vale depois do "publicado": sem ele, nem a próxima rodada nem o conteúdo de antes contam como iguais (DEC-529).
  if (marca) fs.writeFileSync(marca, 'não entrou\n');
  if (process.env.GITHUB_OUTPUT) fs.appendFileSync(process.env.GITHUB_OUTPUT, 'tentou=sim\n');
  const r = await mandar(JSON.stringify({ ...p, commit }), (s, j) => s >= 200 && s < 300 && j?.publicado === true, { base, espera });
  if (r) { if (marca) fs.writeFileSync(marca, resumo + '\n'); console.log('Publicado na Maria ' + r); return 0; }
  console.log('::error::O conhecimento não entrou na Maria. Confira a resposta acima e rode a Action de novo.');
  return 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  if (process.argv[2] === '--faq') {
    const precos = precosDoSite(JSON.parse(fs.readFileSync(process.argv[3], 'utf8')));
    fs.writeFileSync(process.argv[4], JSON.stringify({ _sobre: 'FAQ da página inicial, gerado do maria/conhecimento.md do rxsync-sistema (as respostas com site: sim ou só) por node scripts/maria_conhecimento.mjs --faq. Não edite à mão: mude a resposta lá, por PR, e copie de novo (DEC-258).', respostas: faq(precos) }, null, 2) + '\n');
    console.log('FAQ gravado em ' + process.argv[4]); process.exit(0);
  }
  if (process.argv[2] === '--endereco') { console.log(N8N_DA_MARIA); process.exit(0); }
  if (process.argv[2] === '--publicar') process.exit(await publicar(process.argv[3] || 'precos_oficiais.json', { seMudou: process.argv.includes('--se-mudou'), marca: process.env.MARIA_MARCA }));
  const { erros, avisos } = conferir();
  for (const a of avisos) console.log(`::warning title=Conhecimento da Maria::${a}`);
  for (const e of erros) console.log('❌ ' + e);
  console.log(erros.length ? `${erros.length} problema(s) no conhecimento da Maria.` : `Conhecimento da Maria: tudo certo (${ler().respostas.length} respostas).`);
  process.exit(erros.length ? 1 : 0);
}
