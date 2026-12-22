// Manda para o n8n (workflow "Aplicar SQL") cada arquivo da pasta sql/ que ainda não foi aplicado, em ordem.
// O banco anota o que já rodou; arquivo já aplicado não roda de novo. Se um falhar, para tudo.
// Desde o #144 (DEC-141): a lista do que já foi aplicado (nome e resumo md5) vem do "estado" que o scripts/publicacao.mjs
// guardou em /tmp/publicacao.json; só vão os arquivos que faltam (os iguais nem são mandados; os mudados depois de
// aplicados só avisam). Sem o estado (o 00 ainda sem o pedido "estado", ou falhou), manda todos, como antes.
// A prova do GitHub e o token: scripts/n8n_00.mjs.
// Falha de rede (DEC-387): o envio que caiu (ou voltou 502/503/504) tenta de novo com espera crescente
// (scripts/retentativa.mjs), mas antes de cada nova tentativa relê o estado do banco: se o arquivo já está em deploy_sql
// (o envio entrou e só a resposta se perdeu), não manda de novo. O rx_aplicar_sql roda o arquivo e grava em deploy_sql na
// mesma transação e pula o que já está lá, então o reenvio nunca aplica um SQL duas vezes. O erro do próprio SQL e o 4xx
// não se repetem. Desde a DEC-405 (sql/221), o banco aplica um pedido de cada vez (a trava); o erro de dois pedidos do
// mesmo arquivo juntos relê o estado e não manda corrigir o arquivo.
// Arquivo renomeado (DEC-444): o banco guarda o nome de quando aplicou. Os números da RENOMEADOS mudaram só de nome (o
// antigo tinha nome de pessoa): com o número já no estado, contam como aplicados. Sem o estado (num banco novo, ele só
// existe depois do sql/060), pede o estado de novo ao chegar no renomeado e decide por ele: sem o número, vai na ordem,
// como qualquer outro. Se o estado não vier, para com erro ali: seguir sem ele poria o renomeado depois dos seguintes.
import fs from 'node:fs'; import path from 'node:path'; import { createHash } from 'node:crypto';
import { BASE, TOKEN, pedir00, pedir00Uma, anotarProva } from './n8n_00.mjs';
import { comRetentativa, ehFalhaDeRede, descrever, HTTP_DE_NOVO } from './retentativa.mjs';
const arquivos = fs.existsSync('sql') ? fs.readdirSync('sql').filter(f => /^\d{3}_[a-z0-9_]+\.sql$/.test(f)).sort() : [];
if (!arquivos.length) { console.log('Nenhum SQL para aplicar.'); process.exit(0); }
if (!BASE || !TOKEN) { console.log('::error::Faltam os secrets N8N_URL e/ou DEPLOY_TOKEN.'); process.exit(1); }
let aplicados = null;
try { aplicados = JSON.parse(fs.readFileSync(process.env.PUBLICACAO_ESTADO || '/tmp/publicacao.json', 'utf8')).aplicados || null; } catch { aplicados = null; }
if (!aplicados) console.log('Sem a lista do que já foi aplicado: todos os arquivos vão ao 00 (os já aplicados não rodam de novo).');
// O erro de quando dois pedidos do mesmo arquivo chegam juntos ao banco (DEC-405): a chave repetida do deploy_sql ou a
// espera pela trava da rx_aplicar_sql que acabou (sql/221).
const OUTRO_PEDIDO = /deploy_sql_pkey|Outra publicação ainda está aplicando/;
const RENOMEADOS = new Set(['107', '113']);
let pulados = 0;
for (const f of arquivos) {
  // O arquivo inteiro já roda numa transação só; BEGIN/COMMIT soltos são tirados.
  const sql = fs.readFileSync(path.join('sql', f), 'utf8').replace(/^\s*(BEGIN|COMMIT)\s*;\s*$/gim, '');
  if (RENOMEADOS.has(f.slice(0, 3)) && !aplicados?.[f]) {
    let lista = aplicados, motivo = '';
    if (!lista) {
      try { const e = await pedir00({ acao: 'estado' }); if (e.ok) lista = JSON.parse(e.j.resultado || '{}').aplicados || null; else motivo = 'HTTP ' + e.status; }
      catch (e) { motivo = descrever(e); }
      if (!lista || typeof lista !== 'object') {
        console.log(`::error title=SQL ${f}::O arquivo mudou de nome e o 00 não deu a lista do que já foi aplicado${motivo ? ' (' + motivo + ')' : ''}.`);
        console.log(`❌ ${f}: sem a lista, não dá para saber se ele já rodou com o nome antigo. Este e os seguintes não foram mandados: rode a publicação outra vez (DEC-444).`);
        process.exit(1);
      }
    }
    if (Object.keys(lista).some(a => a.startsWith(f.slice(0, 4)))) { pulados++; continue; }
  }
  if (aplicados && aplicados[f]) {
    if (aplicados[f] !== createHash('md5').update(sql, 'utf8').digest('hex'))
      console.log(`⚠️ ${f} já tinha sido aplicado e foi alterado depois. Ele não roda de novo: para mudar o banco, crie um arquivo novo.`);
    pulados++; continue;
  }
  // O que o banco diz deste arquivo agora: o resumo md5 gravado, null (não está lá) ou undefined (não deu para ler).
  const hash = createHash('md5').update(sql, 'utf8').digest('hex');
  const confirmar = async () => {
    let h;
    try { const e = await pedir00({ acao: 'estado' }); if (e.ok) h = (JSON.parse(e.j.resultado || '{}').aplicados || {})[f] || null; } catch { h = undefined; }
    if (h) return { ok: true, status: 200, j: { resultado: h === hash ? 'aplicado_confirmado' : 'ja_aplicado_diferente' } };
    return undefined;
  };
  let r, reenviado = false;
  try { r = await comRetentativa('SQL ' + f, t => { if (t) reenviado = true; return pedir00Uma({ arquivo: f, sql }); }, () => confirmar()); }
  catch (e) {
    if (ehFalhaDeRede(e)) r = await confirmar();
    if (!r) { console.log(`::error title=SQL ${f}::${descrever(e)}`); console.log(`❌ ${f}: a conexão com o n8n caiu (${descrever(e)}). Se o arquivo entrou, ele ficou anotado e não roda de novo: rode a publicação outra vez.`); process.exit(1); }
  }
  // Sem resposta boa depois de um reenvio (ou um 502/503/504 até o fim): o primeiro envio pode ter entrado. O banco diz.
  if (!r.ok && (reenviado || HTTP_DE_NOVO.has(r.status))) r = (await confirmar()) || r;
  // A trava da publicação (DEC-405, sql/221): o erro que diz que outro pedido do mesmo arquivo chegou junto (a chave
  // repetida do deploy_sql) ou que a espera pela trava acabou não manda corrigir nada. Relê o estado: se o arquivo está
  // lá, conta como aplicado; se não, a próxima publicação confere (o banco nunca roda o mesmo arquivo duas vezes).
  let naoConfirmado = false;
  if (!r.ok && OUTRO_PEDIDO.test(String(r.j?.erro ?? r.j?.message ?? ''))) { const c = await confirmar(); if (c) r = c; else naoConfirmado = true; }
  const j = r.j;
  anotarProva(j, 'Aplicar SQL');
  // O erro vem como texto; se vier como objeto (o 00 de antes do #431 mandava "[object Object]"), vira JSON, para o erro
  // de verdade aparecer no registro da Action.
  const comoTexto = v => typeof v === 'string' ? v : JSON.stringify(v);
  if (!r.ok) { const txt = (j.erro ? comoTexto(j.erro) : '') || ('HTTP ' + r.status + (j.message ? ' - ' + comoTexto(j.message) : '')); console.log(`::error title=SQL ${f}::${String(txt).replace(/\n/g, ' ')}`); console.log(`❌ ${f}: ${String(txt).replace(/\n/g, ' ')}`); console.log(naoConfirmado ? 'Outro pedido deste arquivo chegou ao banco ao mesmo tempo, e não deu para confirmar se ele entrou: a próxima publicação confere (o banco não roda o mesmo arquivo duas vezes).' : HTTP_DE_NOVO.has(r.status) ? 'O n8n não respondeu. Se o arquivo entrou, ele ficou anotado e não roda de novo: rode a publicação outra vez.' : 'Nada deste arquivo ficou no banco. Corrija e publique de novo.'); process.exit(1); }
  if (j.resultado === 'aplicado') console.log(`::notice title=SQL::${f} aplicado`);
  else if (j.resultado === 'aplicado_confirmado') console.log(`::notice title=SQL::${f} aplicado (a resposta se perdeu na rede; o banco confirmou que ele entrou, uma vez só)`);
  else if (j.resultado === 'ja_aplicado_diferente') console.log(`⚠️ ${f} já tinha sido aplicado e foi alterado depois. Ele não roda de novo: para mudar o banco, crie um arquivo novo.`);
  else console.log(`• ${f} já estava aplicado`);
}
if (pulados) console.log(`${pulados} arquivo(s) já aplicados nem foram mandados (#144).`);
