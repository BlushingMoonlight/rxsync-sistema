// Tentar de novo na falha de rede, com espera crescente (DEC-387), para a Action "Publicar no banco e no n8n" e, desde a
// DEC-420, para a "Cópia diária do n8n" (só leituras).
// O padrão de mercado (AWS Builders' Library, "Timeouts, retries and backoff with jitter"; Google Cloud, "Retry strategy"):
//   - só tenta de novo o que pode dar certo depois: a falha de conexão (o "fetch failed" do Node: ConnectTimeout,
//     ECONNRESET, conexão recusada, a conexão caída no meio da resposta) e o 502, 503 e 504 de quem está na frente do n8n;
//     nunca um 4xx (o pedido está errado e vai continuar errado) nem o erro que o próprio SQL devolveu;
//   - só tenta de novo o pedido que pode ser repetido sem efeito dobrado (o "idempotente"); o SQL é tratado à parte
//     pelo aplicar_sql.mjs, que relê o banco antes de mandar de novo;
//   - espera mais a cada tentativa (15, 30, 45, 60, 90, 120 e 120 segundos: até 7 novas tentativas por pedido, espaçadas
//     por 8 minutos no total; DEC-416, depois das 5 quedas de 16/12/2026 que passaram ao rodar de novo);
//   - um limite de tentativas por rodada (o "token bucket" da AWS): ORCAMENTO novas tentativas no total da publicação
//     inteira (DEC-416: contadas num arquivo da rodada, RETENTATIVA_ARQ, que os passos da Action dividem; fora da Action,
//     por script). Gastou, os pedidos seguintes vão uma vez só, para o n8n fora do ar não prender a Action até o
//     timeout-minutes;
//   - o tempo para abrir a conexão (o "connect timeout") de 30 segundos, e não os 10 do fetch do Node (DEC-416): o
//     UND_ERR_CONNECT_TIMEOUT de 16/12/2026 era o servidor demorando a aceitar, não fora do ar.
// Sem o sorteio na espera (o "jitter"): ele serve para muitos clientes não voltarem juntos, e aqui é um só (a fila
// "publicar" do publicar.yml roda uma publicação por vez).
// A demora que não é de conexão (o n8n aceitou e não respondeu em 5 minutos, o UND_ERR_HEADERS_TIMEOUT) não se repete:
// o servidor está lento, não fora do ar, e repetir multiplicaria a espera.
import fs from 'node:fs';
// RETENTATIVA_ESPERAS (segundos, separados por vírgula) só existe para o teste (scripts/testar_retentativa.mjs).
export const ESPERAS_PADRAO = [15, 30, 45, 60, 90, 120, 120];
export const ESPERAS = process.env.RETENTATIVA_ESPERAS ? process.env.RETENTATIVA_ESPERAS.split(',').map(s => Number(s.trim())).filter(n => Number.isFinite(n) && n >= 0) : ESPERAS_PADRAO;
export const ORCAMENTO = 10;
export const CONEXAO_S = 30;

// O tempo para abrir a conexão (DEC-416). O fetch do Node usa um "despachante" global (o Agent do undici que vem dentro
// do Node), com 10 s para conectar. Sem pacote a instalar: o primeiro fetch (de um data:, sem rede) cria o despachante
// padrão, e ele é trocado por um igual com 30 s, pela mesma chave global que o undici lê. Não muda nada além disso (a
// espera pela resposta segue a do Node, 5 minutos).
const DESPACHANTE = Symbol.for('undici.globalDispatcher.1');
try {
  await fetch('data:,');
  const Agente = globalThis[DESPACHANTE]?.constructor;
  if (Agente && !globalThis[DESPACHANTE].__rxConexao) {
    const novo = new Agente({ connect: { timeout: CONEXAO_S * 1000 } });
    novo.__rxConexao = CONEXAO_S;
    globalThis[DESPACHANTE] = novo;
  }
} catch { /* sem o despachante, fica o do Node (10 s) */ }

// O limite da rodada, dividido pelos passos da Action (cada passo é um processo): o que sobra fica no arquivo
// RETENTATIVA_ARQ, que o publicar.yml dá (um por execução e tentativa, na máquina descartável da Action). Sem ele (a
// cópia, os testes, à mão), conta só neste processo.
const ARQ = process.env.RETENTATIVA_ARQ || '';
let restamLocal = ORCAMENTO;
function restam() {
  if (!ARQ) return restamLocal;
  try { const n = JSON.parse(fs.readFileSync(ARQ, 'utf8')).restam; return Number.isInteger(n) && n >= 0 ? n : restamLocal; } catch { return restamLocal; }
}
function gastar() {
  const n = Math.max(0, restam() - 1);
  if (!ARQ) { restamLocal = n; return; }
  try { fs.writeFileSync(ARQ, JSON.stringify({ restam: n })); } catch { restamLocal = n; }
}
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
    const sobra = restam();
    if (tentativa >= ESPERAS.length || sobra <= 0) {
      console.log(`::warning title=Rede::${rotulo}: ${motivo}; ${sobra <= 0 && tentativa < ESPERAS.length ? 'acabou o limite de novas tentativas desta rodada' : 'desisti depois de ' + (tentativa + 1) + ' tentativas'}.`);
      if (erro) throw erro; return res;
    }
    gastar();
    const espera = ESPERAS[tentativa];
    console.log(`::warning title=Rede::${rotulo}: ${motivo}; tento de novo em ${espera} s (${tentativa + 2}ª tentativa).`);
    await dormir(espera);
    if (antesDeNovo) { const pronto = await antesDeNovo(tentativa + 1); if (pronto !== undefined) return pronto; }
  }
}
