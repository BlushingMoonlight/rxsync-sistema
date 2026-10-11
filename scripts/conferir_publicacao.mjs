// Roda ANTES da cópia do n8n (GitHub Actions, "Cópia diária do n8n").
// Confere as execuções de "Publicar no banco e no n8n" na main desde a última cópia que terminou bem (com ou
// sem commit: a cópia só grava commit quando algo mudou no n8n).
// Se alguma falhou, foi cancelada ou ainda não terminou, a cópia NÃO roda: ela gravaria na main as versões
// antigas do n8n por cima do PR que não chegou lá (aconteceu com o PR #32, em 11/10/2026).
// Nesse caso, avisa no Telegram (workflow 02, categoria alertas) e termina com erro, sem commit.
// "Copiar mesmo assim" (Run workflow, à mão) pula esta conferência.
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
      : 'O que fazer: NÃO use "Re-run jobs" numa publicação antiga (ela publicaria versões velhas por cima das novas). Peça ao Claude para conferir; depois rode a cópia em Actions › Cópia diária do n8n › Run workflow, marcando "Copiar mesmo assim".');
}

async function avisarTelegram(texto) {
  const base = (process.env.N8N_URL || '').replace(/\/+$/, '');
  if (!base || !process.env.DEPLOY_TOKEN) { console.log('::warning::Sem N8N_URL/DEPLOY_TOKEN: o aviso no Telegram não foi enviado.'); return; }
  try {
    const r = await fetch(base + '/webhook/notificar-github', {
      method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Deploy-Token': process.env.DEPLOY_TOKEN },
      body: JSON.stringify({ texto }), signal: AbortSignal.timeout(15000),
    });
    console.log(r.ok ? 'Aviso enviado para o Telegram.' : `::warning::O aviso no Telegram não foi aceito (HTTP ${r.status}).`);
  } catch (e) { console.log('::warning::Não consegui mandar o aviso para o Telegram: ' + e.message); }
}

async function principal() {
  if (process.env.IGNORAR === 'true') { console.log('"Copiar mesmo assim" marcado: conferência das publicações pulada.'); return; }
  const repo = process.env.GITHUB_REPOSITORY;
  const gh = async caminho => {
    const r = await fetch(`https://api.github.com/repos/${repo}/actions/workflows/${caminho}`, {
      headers: { Authorization: `Bearer ${process.env.GITHUB_TOKEN}`, Accept: 'application/vnd.github+json' },
    });
    if (!r.ok) throw new Error('HTTP ' + r.status);
    return (await r.json()).workflow_runs || [];
  };
  let execucoes, desde;
  try {
    // Última cópia que terminou bem (a desta execução ainda está rodando, então não entra).
    desde = ((await gh('backup.yml/runs?status=success&per_page=1'))[0] || {}).created_at || '';
    execucoes = await gh('publicar.yml/runs?branch=main&per_page=50');
  } catch (e) {
    const t = '⚠️ Cópia do n8n parada\n\nNão consegui conferir as publicações no GitHub (' + e.message + '). Por segurança, a cópia não gravou nada. Ela tenta de novo na próxima vez.';
    console.log('::error::' + t.replace(/\n/g, ' ')); await avisarTelegram(t); process.exit(1);
  }
  const ruins = travas(execucoes, desde);
  console.log(`Publicações desde a última cópia (${desde || 'nenhuma cópia achada'}): ${depois(execucoes, desde).length}; com problema: ${ruins.length}.`);
  if (!ruins.length) return;
  const t = aviso(ruins, execucoes[0]);
  console.log('::error title=Cópia parada::' + t.replace(/\n/g, ' '));
  await avisarTelegram(t);
  process.exit(1);
}

if (import.meta.url === pathToFileURL(process.argv[1] || '').href) await principal();
