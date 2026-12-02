// Fase 4 (DEC-233 e DEC-234; plano docs/planos/2026-12-01-fase4.md, seções 4 e 6.3): os botões da Action "Fase 4"
// (.github/workflows/fase4.yml). Fala com o workflow 07 ("Mudança do banco", /webhook/fase4), com o DEPLOY_TOKEN e a prova
// do GitHub (OIDC) de que vem desta Action na main, como a publicação fala com o 00. Só números e nomes passam por aqui:
// as linhas das tabelas ficam dentro do n8n (o 07 lê no banco de hoje e grava no novo).
// Uso (só na Action; precisa de N8N_URL, DEPLOY_TOKEN e, no "parar", N8N_API_KEY):
//   node scripts/fase4.mjs sobras                  a lista das caixas e instâncias que sobram (4.9), só lendo
//   node scripts/fase4.mjs montar  ensaio|novo     monta o banco (4.3): instalacao, sql/historico e sql/, em ordem
//   node scripts/fase4.mjs estrutura ensaio|novo   compara tabelas, colunas e funções com o banco de hoje (4.7, item 3)
//   node scripts/fase4.mjs copiar  ensaio|novo     esvazia, copia e confere (4.5 a 4.7), numa transação só
//   node scripts/fase4.mjs parar                   desliga todos os workflows menos o 07 e guarda a lista (6.3, passo 3)
import fs from 'node:fs'; import path from 'node:path';
import { leituras, CONTADORES, FORA_LISTA, TABELAS_DO_BANCO, TODAS } from './fase4/tabelas.mjs';

const BASE = (process.env.N8N_URL || '').replace(/\/+$/, '');
const TOKEN = process.env.DEPLOY_TOKEN || '';
const RESUMO = process.env.GITHUB_STEP_SUMMARY || '';
const resumo = linha => { console.log(linha); if (RESUMO) fs.appendFileSync(RESUMO, linha + '\n'); };
const falhar = m => { console.log('::error::' + m); process.exit(1); };
const [acao, destino] = process.argv.slice(2);

async function prova() {
  const url = process.env.ACTIONS_ID_TOKEN_REQUEST_URL, pedido = process.env.ACTIONS_ID_TOKEN_REQUEST_TOKEN;
  if (!url || !pedido) falhar('Sem a prova do GitHub (OIDC): o fase4.yml precisa de "permissions: id-token: write".');
  const r = await fetch(url + (url.includes('?') ? '&' : '?') + 'audience=rxsync-fase4', { headers: { Authorization: 'Bearer ' + pedido } });
  const j = await r.json().catch(() => ({}));
  if (!r.ok || !j.value) falhar(`O GitHub não deu a prova (OIDC): HTTP ${r.status}.`);
  return j.value;
}
async function pedir07(corpo) {
  const r = await fetch(BASE + '/webhook/fase4', {
    method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Deploy-Token': TOKEN, 'X-GitHub-OIDC': await prova() },
    body: JSON.stringify(corpo),
  });
  const texto = await r.text(); let j; try { j = JSON.parse(texto); } catch { j = { ok: false, erro: texto.slice(0, 300) }; }
  if (!r.ok || !j.ok) falhar(`O 07 recusou ou falhou (${corpo.acao}${corpo.arquivo ? ', ' + corpo.arquivo : ''}): ${j.erro || 'HTTP ' + r.status}`);
  return j;
}
const exigirDestino = () => { if (!['ensaio', 'novo'].includes(destino)) falhar('Escolha o destino: ensaio ou novo.'); };

// A montagem, na mesma ordem do banco-modelo dos cenários (scripts/simular_workflow.mjs --preparar).
export function arquivosDaMontagem(raiz = '.') {
  const lista = (pasta, filtro) => fs.readdirSync(path.join(raiz, pasta)).filter(filtro).sort().map(f => path.join(pasta, f));
  return [
    ...lista('instalacao', f => f.endsWith('.sql')).map(f => ({ f, registrar: '' })),
    ...lista('sql/historico', f => f.endsWith('.sql')).map(f => ({ f, registrar: '' })),
    ...lista('sql', f => /^\d{3}_[a-z0-9_]+\.sql$/.test(f)).map(f => ({ f, registrar: path.basename(f) })),
  ];
}
// O 07 roda cada arquivo dentro de uma função, que já é uma transação: o BEGIN e o COMMIT soltos (só o
// sql/historico/10_feriados.sql os tem) saem, e o arquivo continua inteiro ou nada.
export const semTransacao = t => t.replace(/^\s*(BEGIN|COMMIT)\s*;\s*$/gim, '');

if (process.argv[1] && path.resolve(process.argv[1]) === path.resolve(new URL(import.meta.url).pathname)) {
  if (!BASE || !TOKEN) falhar('Faltam os secrets N8N_URL e/ou DEPLOY_TOKEN.');
  if (acao === 'sobras') {
    const j = await pedir07({ acao: 'sobras' });
    resumo(`### Sobras no Chatwoot e na Evolution (4.9): ${j.sobras.length}`);
    resumo('| Onde | Nome | Id | Clínica | Por quê |\n|---|---|---|---|---|');
    for (const s of j.sobras) resumo(`| ${s.onde} | ${s.nome} | ${s.id} | ${s.cliente_id || '—'} | ${s.motivo} |`);
    resumo('\nSó nomes e números: nenhuma conversa. Cada uma sai só com o ok do Jean (DEC-222).');
  } else if (acao === 'montar') {
    exigirDestino();
    await pedir07({ acao: 'preparar', destino });
    const ja = (await pedir07({ acao: 'aplicados', destino })).aplicados || [];
    const feitos = new Map(ja.map(x => [x.arquivo, x.hash]));
    let n = 0;
    for (const { f, registrar } of arquivosDaMontagem()) {
      if (ja.length && !registrar) continue;                // a estrutura de base já está lá: só os sql/ que faltam
      if (registrar && feitos.has(registrar)) continue;
      await pedir07({ acao: 'executar', destino, arquivo: registrar, sql: registrar ? fs.readFileSync(f, 'utf8') : semTransacao(fs.readFileSync(f, 'utf8')) });
      n++; console.log('✓ ' + f);
    }
    await pedir07({ acao: 'executar', destino, arquivo: '', sql: fs.readFileSync('scripts/fase4/gravar.sql', 'utf8') });
    resumo(`### Montagem do banco ${destino}: ${n} arquivo(s) aplicados, mais a função da cópia.`);
  } else if (acao === 'estrutura') {
    exigirDestino();
    const j = await pedir07({ acao: 'estrutura', destino });
    const so = (a, b) => a.filter(x => !b.includes(x));
    const ignorar = x => /^funcao:rx_fase4/.test(x);
    const faltam = so(j.antigo, j.novo).filter(x => !ignorar(x)), sobram = so(j.novo, j.antigo).filter(x => !ignorar(x));
    resumo(`### Estrutura: banco de hoje × ${destino}\n- Só no de hoje (${faltam.length}): ${faltam.join(', ') || 'nada'}\n- Só no ${destino} (${sobram.length}): ${sobram.join(', ') || 'nada'}`);
    resumo('\nO esperado é só o que saiu de propósito (sobras antigas). Qualquer outra diferença para a troca (4.7).');
  } else if (acao === 'copiar') {
    exigirDestino();
    const j = await pedir07({ acao: 'copiar', destino, leituras: leituras(), contadores: CONTADORES, fora: FORA_LISTA(), tabelas_do_banco: TABELAS_DO_BANCO, todas: TODAS });
    const r = j.resultado;
    resumo(`### Cópia para o ${destino}: ${r.tabelas.length} tabelas, ${r.tabelas.every(t => t.igual) ? 'todas iguais' : 'COM DIFERENÇA'}`);
    resumo('| Tabela | No banco de hoje | Vêm | Gravadas | Igual |\n|---|---:|---:|---:|---|');
    for (const t of r.tabelas) resumo(`| ${t.tabela} | ${j.tinha[t.tabela] ?? '—'} | ${t.vem} | ${t.gravadas} | ${t.igual ? '✓' : '✗'} |`);
    resumo(`\nNão vêm (nascem vazias): ${j.nao_vem.join(', ')}. As clínicas que não vêm: ${j.fora.join(', ')} (DEC-233 e DEC-234); o zero delas foi conferido no banco novo.`);
  } else if (acao === 'parar') {
    const { api, listarWorkflows } = await import('./n8n_api.mjs');
    const ligados = (await listarWorkflows()).filter(w => w.active);
    const fica = ligados.filter(w => /^07 - /.test(w.name));
    if (!fica.length) falhar('O 07 não está ligado: nada foi desligado.');
    for (const w of ligados.filter(w => !/^07 - /.test(w.name))) { await api('POST', `/workflows/${w.id}/deactivate`); console.log('desligado: ' + w.name); }
    resumo(`### n8n parado (Fase 4): ${ligados.length - fica.length} workflows desligados; o 07 continua ligado.\n` + ligados.map(w => `- ${w.name}`).join('\n'));
    resumo('\nPara religar: Action "Publicar no banco e no n8n" com "todos".');
  } else falhar('Uso: node scripts/fase4.mjs sobras | montar <destino> | estrutura <destino> | copiar <destino> | parar');
}
