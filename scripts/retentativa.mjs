// Tentar de novo na falha de rede, com espera crescente (DEC-387), para a Action "Publicar no banco e no n8n".
// O padrão de mercado (AWS Builders' Library, "Timeouts, retries and backoff with jitter"; Google Cloud, "Retry strategy"):
//   - só tenta de novo o que pode dar certo depois: a falha de conexão (o "fetch failed" do Node: ConnectTimeout,
//     ECONNRESET, conexão recusada, a conexão caída no meio da resposta) e o 502, 503 e 504 de quem está na frente do n8n;
//     nunca um 4xx (o pedido está errado e vai continuar errado) nem o erro que o próprio SQL devolveu;
//   - só tenta de novo o pedido que pode ser repetido sem efeito dobrado (o "idempotente"); o SQL é tratado à parte
//     pelo aplicar_sql.mjs, que relê o banco antes de mandar de novo;
//   - espera mais a cada tentativa (10, 30 e 60 segundos: até 3 novas tentativas por pedido);
//   - um limite de tentativas por rodada (o "token bucket" da AWS): ORCAMENTO novas tentativas no total do script. Gastou,
//     os pedidos seguintes vão uma vez só, para o n8n fora do ar não prender a Action até o timeout-minutes.
// Sem o sorteio na espera (o "jitter"): ele serve para muitos clientes não voltarem juntos, e aqui é um só (a fila
// "publicar" do publicar.yml roda uma publicação por vez).
// A demora que não é de conexão (o n8n aceitou e não respondeu em 5 minutos, o UND_ERR_HEADERS_TIMEOUT) não se repete:
// o servidor está lento, não fora do ar, e repetir multiplicaria a espera.
// RETENTATIVA_ESPERAS (segundos, separados por vírgula) só existe para o teste (scripts/testar_retentativa.mjs).
export const ESPERAS = (process.env.RETENTATIVA_ESPERAS || '10,30,60').split(',').map(s => Number(s.trim())).filter(n => Number.isFinite(n) && n >= 0);
export const ORCAMENTO = 6;
let restam = ORCAMENTO;
export const HTTP_DE_NOVO = new Set([502, 503, 504]);
const LENTO = new Set(['UND_ERR_HEADERS_TIMEOUT', 'UND_ERR_BODY_TIMEOUT']);

// A falha é de rede (o pedido pode nem ter chegado, ou a resposta se perdeu no caminho)?
export function ehFalhaDeRede(e) {
  if (!e || typeof e !== 'object') return false;
  const codigo = String(e.cause?.code || e.code || '');
  if (LENTO.has(codigo)) return false;
  // O fetch do Node joga TypeError "fetch failed" (a causa traz o código) ou "terminated" (caiu no meio da resposta).
  return (e.name === 'TypeError' && /fetch failed|terminated/i.test(String(e.message))) || /^(ECONNRESET|ECONNREFUSED|ETIMEDOUT|EPIPE|EAI_AGAIN|UND_ERR_CONNECT_TIMEOUT|UND_ERR_SOCKET)$/.test(codigo);
}
// Descreve a falha numa linha, sem o endereço do servidor (a Action é pública).
export function descrever(e, status) {
  if (status) return 'HTTP ' + status;
  const codigo = String(e?.cause?.code || e?.code || '');
  return (codigo || String(e?.message || e)).replace(/https?:\/\/\S+/g, '(servidor)');
}
const dormir = s => new Promise(r => setTimeout(r, s * 1000));

// Roda fazer(tentativa) e tenta de novo na falha de rede (o erro jogado) ou num status 502/503/504 (o { status } que
// fazer devolve). Antes de cada nova tentativa, espera e chama antesDeNovo(tentativa) se houver; se ela devolver algo
// diferente de undefined, esse é o resultado (o aplicar_sql.mjs usa para "o banco já tem: não mande de novo").
// Devolve o último resultado (um 502 que não passou volta como resultado) ou joga o último erro.
export async function comRetentativa(rotulo, fazer, antesDeNovo) {
  for (let tentativa = 0; ; tentativa++) {
    let res, erro, motivo = '';
    try { res = await fazer(tentativa); if (HTTP_DE_NOVO.has(res?.status)) motivo = descrever(null, res.status); }
    catch (e) { erro = e; if (ehFalhaDeRede(e)) motivo = descrever(e); else throw e; }
    if (!motivo) return res;
    if (tentativa >= ESPERAS.length || restam <= 0) {
      console.log(`::warning title=Rede::${rotulo}: ${motivo}; ${restam <= 0 && tentativa < ESPERAS.length ? 'acabou o limite de novas tentativas desta rodada' : 'desisti depois de ' + (tentativa + 1) + ' tentativas'}.`);
      if (erro) throw erro; return res;
    }
    restam--;
    const espera = ESPERAS[tentativa];
    console.log(`::warning title=Rede::${rotulo}: ${motivo}; tento de novo em ${espera} s (${tentativa + 2}ª tentativa).`);
    await dormir(espera);
    if (antesDeNovo) { const pronto = await antesDeNovo(tentativa + 1); if (pronto !== undefined) return pronto; }
  }
}
