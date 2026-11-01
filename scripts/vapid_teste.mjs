// Teste da assinatura das notificações (VAPID, ES256) do workflow 02 (sql/082, DEC-181). O código roda no n8n do servidor
// sem Web Crypto e sem require (DEC-108): P-256, SHA-256, HMAC e o k da RFC 6979 em JavaScript puro, no nó "Mandar
// notificações". Aqui ele é tirado do nó como está e conferido com o crypto do Node:
//   1. SHA-256 e HMAC-SHA-256 iguais aos do Node;
//   2. a chave pública calculada da privada é a mesma que o Node calcula;
//   3. o JWT do cabeçalho Authorization ("vapid t=..., k=...") tem a assinatura válida, o aud certo e vence em 12 horas;
//   4. com a mesma chave e a mesma mensagem, a assinatura é a mesma (o k é determinístico; nenhum número aleatório).
//   5. a chave pública que o 02 calcula passa na regra do banco (a última rx_push_publica_gravar em sql/), que a grava;
//      o sql/082 pedia 86 letras e recusava as de verdade (87), corrigido no sql/083.
// Uso: node scripts/vapid_teste.mjs (o rodar_testes.mjs roda junto)
import fs from 'node:fs'; import crypto from 'node:crypto';
const w = JSON.parse(fs.readFileSync('n8n/02 - Sistema - Notificações no Telegram.json', 'utf8'));
const no = w.nodes.find(n => n.name === 'Mandar notificações');
if (!no) { console.log('✗ o 02 não tem o nó "Mandar notificações"'); process.exit(1); }
const cod = no.parameters.jsCode;
if (/require\s*\(|crypto\.subtle|globalThis\.crypto/.test(cod)) { console.log('✗ o nó usa require ou Web Crypto (DEC-108)'); process.exit(1); }
const lib = cod.slice(0, cod.indexOf('// ---- O envio'));
const f = new Function(lib + '; return { vSha256, vHmac, vapidPublica, vAssinar, vapidCabecalho };')();
// A regra do banco: a da última versão da rx_push_publica_gravar nos arquivos sql/ (o que vale depois de todos aplicados).
const ultimaRegra = fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort()
  .map(x => fs.readFileSync('sql/' + x, 'utf8')).filter(s => s.includes('CREATE OR REPLACE FUNCTION rx_push_publica_gravar('))
  .map(s => { const corpo = s.slice(s.lastIndexOf('CREATE OR REPLACE FUNCTION rx_push_publica_gravar(')); return (corpo.slice(0, corpo.indexOf('$$;')).match(/~ '([^']+)'/) || [])[1]; })
  .filter(Boolean).pop();
const regraBanco = ultimaRegra ? new RegExp(ultimaRegra) : null;
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const hex = b => Buffer.from(b).toString('hex'), u8 = s => Uint8Array.from(Buffer.from(s));
ok(!!regraBanco, 'achei a regra da rx_push_publica_gravar em sql/');
ok(['', 'abc', 'x'.repeat(200), 'á'.repeat(70)].every(s => hex(f.vSha256(u8(s))) === crypto.createHash('sha256').update(s).digest('hex')), 'SHA-256 igual ao do Node');
ok(hex(f.vHmac(u8('chave'), u8('mensagem'))) === crypto.createHmac('sha256', 'chave').update('mensagem').digest('hex') && hex(f.vHmac(u8('k'.repeat(100)), u8('m'))) === crypto.createHmac('sha256', 'k'.repeat(100)).update('m').digest('hex'), 'HMAC-SHA-256 igual ao do Node (chave curta e longa)');
for (let i = 0; i < 4; i++) {
  const priv = crypto.randomBytes(32).toString('hex'), pub = f.vapidPublica(priv);
  const ecdh = crypto.createECDH('prime256v1'); ecdh.setPrivateKey(Buffer.from(priv, 'hex'));
  const pubOk = Buffer.from(pub, 'base64url').toString('hex') === ecdh.getPublicKey('hex');
  const cab = f.vapidCabecalho('https://web.push.apple.com/QGuQyavXutnMPa?x=1', priv, pub, 1730000000);
  const [, jwt, k] = cab.match(/^vapid t=([^,]+), k=(.+)$/) || [];
  const [h, p, sig] = String(jwt).split('.');
  const raw = Buffer.from(pub, 'base64url');
  const key = crypto.createPublicKey({ key: { kty: 'EC', crv: 'P-256', x: raw.subarray(1, 33).toString('base64url'), y: raw.subarray(33).toString('base64url') }, format: 'jwk' });
  const valida = crypto.verify('sha256', Buffer.from(h + '.' + p), { key, dsaEncoding: 'ieee-p1363' }, Buffer.from(sig, 'base64url'));
  const corpo = JSON.parse(Buffer.from(p, 'base64url'));
  ok(pubOk && valida && k === pub && corpo.aud === 'https://web.push.apple.com' && corpo.exp === 1730000000 + 12 * 3600 && /^mailto:/.test(corpo.sub) && JSON.parse(Buffer.from(h, 'base64url')).alg === 'ES256',
    `chave ${i + 1}: a pública confere com a do Node e o JWT é válido (aud, exp de 12 h, sub)`);
  ok(f.vapidCabecalho('https://web.push.apple.com/abc', priv, pub, 1730000000) === f.vapidCabecalho('https://web.push.apple.com/abc', priv, pub, 1730000000), `chave ${i + 1}: a mesma mensagem dá a mesma assinatura (k determinístico)`);
  ok(!!regraBanco && pub.length === 87 && regraBanco.test(pub), `chave ${i + 1}: a pública (${pub.length} letras) passa na regra do banco (${ultimaRegra || 'regra não encontrada'})`);
}
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo: a assinatura das notificações do 02 confere com o crypto do Node.');
process.exit(falhas ? 1 : 0);
