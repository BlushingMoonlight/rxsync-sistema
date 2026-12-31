// Roda ANTES da cópia do n8n (GitHub Actions, "Cópia diária do n8n").
// Confere as execuções de "Publicar no banco e no n8n" na main desde a última cópia que terminou bem (com ou
// sem commit: a cópia só grava commit quando algo mudou no n8n).
// Se alguma falhou, foi cancelada ou ainda não terminou, a cópia NÃO roda: ela gravaria na main as versões
// antigas do n8n por cima do PR que não chegou lá (aconteceu com o PR #32, em 11/10/2026).
// Nesse caso, manda o aviso interno (workflow 02, categoria alertas, Central › Avisos) e termina com erro, sem commit.
// "Copiar mesmo assim" (Run workflow, à mão) pula esta conferência.
// Falha superada (DEC-340): desde o #144 (DEC-141), cada publicação compara com o último commit publicado por inteiro
// (guardado no banco só quando todas as etapas dão certo) e manda os SQL que faltam. Então uma publicação verde, mais nova
// que a que falhou e que leu esse estado, já publicou tudo o que a falha deixou para trás: a falha antiga não trava mais.
// Sem o estado (aviso "estado da publicação" no registro dela), a verde comparou só com o próprio push e não supera nada.
import { pathToFileURL } from 'node:url';

const OK = ['success', 'skipped', 'neutral'];

// Execuções criadas depois da última cópia (sem cópia achada: todas as recebidas).
export function depois(execucoes, desde) {
  const lim = desde ? new Date(desde).getTime() : 0;
  return execucoes.filter(r => new Date(r.created_at).getTime() > lim);
}
// Recebe as execuções (mais nova primeiro) e a data da última cópia. Devolve as que travam a cópia.
export function travas(execucoes, desde) {
  return depois(execucoes, desde).filter(r => r.status !== 'completed' || !OK.includes(r.conclusion));
}

// Avisos que mostram que a publicação rodou SEM o estado (scripts/publicacao.mjs): ela não cobre as falhas de antes.
export const SEM_ESTADO = /estado da publica/i;
const verde = r => r.status === 'completed' && r.conclusion === 'success';
// As verdes mais novas que a falha mais antiga, da mais nova para a mais velha (candidatas a superar as falhas).
export function candidatas(ruins, execucoes) {
  if (!ruins.length || ruins.some(r => r.status !== 'completed')) return [];
  const t0 = Math.min(...ruins.map(r => new Date(r.created_at).getTime()));
  return execucoes.filter(e => verde(e) && new Date(e.created_at).getTime() > t0);
}
// Tira das travas as falhas (terminadas) que uma publicação verde mais nova, com o estado, já cobriu.
// comEstado: os ids das verdes conferidas que leram o estado. Publicação ainda rodando sempre trava.
export function semSuperadas(ruins, execucoes, comEstado) {
  return ruins.filter(r => {
    if (r.status !== 'completed') return true;
    const t = new Date(r.created_at).getTime();
    return !execucoes.some(e => verde(e) && comEstado.has(e.id) && new Date(e.created_at).getTime() > t);
  });
}

// Só conta a verde com um job que publicou até o fim: o passo que guarda o commit deu certo. O job pulado não leu nada, e o que
// não se conectou ao n8n termina verde sem publicar e passa a vez a outra máquina (publicar_2 a publicar_4, DEC-456).
export const PASSO_FINAL = '5. Guardar o commit publicado';
export function publicouInteira(jobs) {
  return jobs.some(j => /^publicar(_[234])?$/.test(j.name) && j.conclusion === 'success' && (j.steps || []).some(p => p.name === PASSO_FINAL && p.conclusion === 'success'));
}

// Texto do aviso (sem dado de cliente: só o título do commit e o link da execução).
export function aviso(ruins, maisNova) {
  const linhas = ruins.map(r => `• "${String(r.display_title || '').slice(0, 90)}": ${r.status !== 'completed' ? 'ainda não terminou' : r.conclusion === 'cancelled' ? 'foi cancelada' : 'falhou'}\n${r.html_url}`);
  const soAUltima = ruins.length === 1 && maisNova && ruins[0].id === maisNova.id;
  const rodando = soAUltima && ruins[0].status !== 'completed';
  return '⚠️ Cópia do n8n parada\n\n'
    + 'Publicação no n8n que não ficou verde:\n' + linhas.join('\n') + '\n\n'
    + 'A cópia não gravou nada na main, para não desfazer o que não chegou ao n8n.\n\n'
    + (rodando
      ? 'O que fazer: espere a publicação terminar. Se ela ficar verde, a próxima cópia volta a funcionar; se ficar vermelha, abra o link acima e clique em "Re-run jobs".'
      : soAUltima
      ? 'O que fazer: abra o link acima e clique em "Re-run jobs". Quando ficar verde, a próxima cópia volta a funcionar.'
      : 'O que fazer: NÃO use "Re-run jobs" numa publicação antiga (ela publicaria versões velhas por cima das novas). Normalmente a próxima publicação verde cobre a falha e a cópia volta sozinha (DEC-340); se ela não voltar, peça ao Claude para conferir e, depois, rode a cópia em Actions › Cópia diária do n8n › Run workflow, marcando "Copiar mesmo assim".');
}

async function avisarEquipe(texto) {
  const base = (process.env.N8N_URL || '').replace(/\/+$/, '');
  if (!base || !process.env.DEPLOY_TOKEN) { console.log('::warning::Sem N8N_URL/DEPLOY_TOKEN: o aviso interno não foi enviado.'); return; }
  try {
    const r = await fetch(base + '/webhook/notificar-github', {
      method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Deploy-Token': process.env.DEPLOY_TOKEN },
      body: JSON.stringify({ texto }), signal: AbortSignal.timeout(15000),
    });
    console.log(r.ok ? 'Aviso interno enviado.' : `::warning::O aviso interno não foi aceito (HTTP ${r.status}).`);
  } catch (e) { console.log('::warning::Não consegui mandar o aviso interno: ' + e.message); }
}

async function principal() {
  if (process.env.IGNORAR === 'true') { console.log('"Copiar mesmo assim" marcado: conferência das publicações pulada.'); return; }
  const repo = process.env.GITHUB_REPOSITORY;
  const ghUrl = async url => {
    const r = await fetch(url, {
      signal: AbortSignal.timeout(15000),
      headers: { Authorization: `Bearer ${process.env.GITHUB_TOKEN}`, Accept: 'application/vnd.github+json' },
    });
    if (!r.ok) throw new Error('HTTP ' + r.status);
    return r.json();
  };
  const gh = async caminho => (await ghUrl(`https://api.github.com/repos/${repo}/actions/workflows/${caminho}`)).workflow_runs || [];
  // A verde leu o estado? Olha os avisos (anotações) dos jobs dela: o "sem o estado" sai como ::warning::.
  const leuOEstado = async run => {
    const jobs = (await ghUrl(`https://api.github.com/repos/${repo}/actions/runs/${run.id}/jobs`)).jobs || [];
    for (const j of jobs) {
      const anot = await ghUrl(`https://api.github.com/repos/${repo}/check-runs/${j.id}/annotations?per_page=100`);
      if ((anot || []).some(a => SEM_ESTADO.test(a.message || ''))) return false;
    }
    return publicouInteira(jobs);
  };
  let execucoes, desde;
  try {
    // Última cópia que terminou bem (a desta execução ainda está rodando, então não entra).
    desde = ((await gh('backup.yml/runs?status=success&per_page=1'))[0] || {}).created_at || '';
    execucoes = await gh('publicar.yml/runs?branch=main&per_page=50');
  } catch (e) {
    const t = '⚠️ Cópia do n8n parada\n\nNão consegui conferir as publicações no GitHub (' + e.message + '). Por segurança, a cópia não gravou nada. Ela tenta de novo na próxima vez.';
    console.log('::error::' + t.replace(/\n/g, ' ')); await avisarEquipe(t); process.exit(1);
  }
  let ruins = travas(execucoes, desde);
  if (ruins.length) {
    const comEstado = new Set();
    try {
      for (const e of candidatas(ruins, execucoes).slice(0, 5)) if (await leuOEstado(e)) { comEstado.add(e.id); break; }
    } catch (e) { console.log('::warning::Não consegui conferir os avisos das publicações verdes (' + e.message + '); as falhas continuam travando.'); }
    const antes = ruins.length;
    ruins = semSuperadas(ruins, execucoes, comEstado);
    if (ruins.length < antes) console.log(`${antes - ruins.length} publicação(ões) com falha já superada(s) por uma verde mais nova que leu o estado (DEC-340).`);
  }
  console.log(`Publicações desde a última cópia (${desde || 'nenhuma cópia achada'}): ${depois(execucoes, desde).length}; com problema: ${ruins.length}.`);
  if (!ruins.length) return;
  const t = aviso(ruins, execucoes[0]);
  console.log('::error title=Cópia parada::' + t.replace(/\n/g, ' '));
  await avisarEquipe(t);
  process.exit(1);
}

if (import.meta.url === pathToFileURL(process.argv[1] || '').href) await principal();
