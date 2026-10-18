// Teste das assinaturas conferidas no n8n sem require (DEC-108): roda o código dos nós "Conferir origem" (workflow 00,
// JWT RS256 do GitHub) e "Conferir Face ID" (workflow 04, WebAuthn ES256) num contexto isolado (node:vm) que só tem o
// que o nó Code do n8n tem: Buffer, $, $input e, quando disponível, globalThis.crypto (Web Crypto). Não há require.
// As assinaturas são de verdade: chaves RSA 2048 e EC P-256 geradas aqui e assinadas como o GitHub (JWS RS256) e como o
// autenticador (authenticatorData || SHA-256(clientDataJSON), assinatura DER). Também roda sem o Web Crypto.
// Uso: node scripts/testar_assinaturas.mjs
import fs from 'node:fs'; import vm from 'node:vm'; import crypto from 'node:crypto';
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const codigo = (arq, nome) => JSON.parse(fs.readFileSync('n8n/' + arq, 'utf8')).nodes.find(n => n.name === nome).parameters.jsCode;
const ORIGEM = codigo('00 - Sistema - Aplicar SQL (GitHub).json', 'Conferir origem');
const FACE = codigo('04 - Sistema - Central do administrador.json', 'Conferir Face ID');
async function rodar(js, nos, entrada, comWebCrypto = true) {
  const g = { Buffer, console, Date, JSON, Math, Number, String, Array, Object, Promise, Error };
  if (comWebCrypto) g.crypto = crypto.webcrypto;
  const ctx = vm.createContext(g);
  ctx.$ = nome => { if (!(nome in nos)) throw new Error('sem ' + nome); return { first: () => ({ json: nos[nome] }) }; };
  ctx.$input = { first: () => ({ json: entrada }), all: () => [{ json: entrada }] };
  const semRequire = vm.runInContext('typeof require === "undefined" && typeof module === "undefined"', ctx);
  if (!semRequire) throw new Error('o contexto do teste tem require');
  return (await vm.runInContext('(async () => {\n' + js + '\n})()', ctx))[0].json;
}

// ---------------------------------------------------------------- 00: JWT RS256 do GitHub
const rsa = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
const outra = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwk = { ...rsa.publicKey.export({ format: 'jwk' }), kid: 'kid-teste', alg: 'RS256', use: 'sig' };
const b64u = o => Buffer.from(typeof o === 'string' ? o : JSON.stringify(o)).toString('base64url');
const agora = Math.floor(Date.now() / 1000);
const base = { iss: 'https://token.actions.githubusercontent.com', aud: 'rxsync-aplicar-sql', repository: 'BlushingMoonlight/rxsync-sistema',
  ref: 'refs/heads/main', sha: 'a'.repeat(40), workflow_ref: 'BlushingMoonlight/rxsync-sistema/.github/workflows/publicar.yml@refs/heads/main',
  iat: agora - 10, nbf: agora - 10, exp: agora + 300 };
const jws = (cl, chave = rsa.privateKey, kid = 'kid-teste') => { const a = b64u({ alg: 'RS256', typ: 'JWT', kid }) + '.' + b64u(cl);
  return a + '.' + crypto.sign('RSA-SHA256', Buffer.from(a), chave).toString('base64url'); };
// Conferência independente (node:crypto) de que o JWT de teste é uma assinatura RS256 válida.
const t0 = jws(base); const [h0, p0, s0] = t0.split('.');
ok(crypto.verify('RSA-SHA256', Buffer.from(h0 + '.' + p0), rsa.publicKey, Buffer.from(s0, 'base64url')), '00: o JWT de teste é RS256 válido (conferido pelo node:crypto)');
const o = (jwt, extra = {}) => rodar(ORIGEM, { 'Receber do GitHub': { headers: jwt ? { 'x-github-oidc': jwt } : {} } }, { keys: [jwk] }, extra.wc !== false);
let r = await o(t0); ok(r.ok === true && r.motivo === '' && r.sha === 'a'.repeat(40) && r.sem_webcrypto === false, '00: prova válida da main é aceita pelo Web Crypto');
r = await o(jws(base, outra.privateKey)); ok(!r.ok && r.motivo === 'assinatura da prova não confere', '00: assinatura de outra chave é recusada');
const adulterado = t0.split('.'); adulterado[1] = b64u({ ...base, ref: 'refs/heads/main', sha: 'b'.repeat(40) });
r = await o(adulterado.join('.')); ok(!r.ok && r.motivo === 'assinatura da prova não confere', '00: conteúdo trocado depois de assinado é recusado');
r = await o(jws({ ...base, ref: 'refs/heads/teste' })); ok(!r.ok && /fora da main/.test(r.motivo), '00: prova de outro ramo é recusada');
r = await o(jws({ ...base, workflow_ref: 'BlushingMoonlight/rxsync-sistema/.github/workflows/outra.yml@refs/heads/main' })); ok(!r.ok && r.motivo === 'pedido de outra Action', '00: prova de outra Action é recusada');
r = await o(jws({ ...base, repository: 'alguem/rxsync-sistema' })); ok(!r.ok && r.motivo === 'pedido de outro repositório', '00: prova de outro repositório é recusada');
r = await o(jws({ ...base, aud: 'outro' })); ok(!r.ok && r.motivo === 'prova feita para outro destino', '00: prova para outro destino é recusada');
r = await o(jws({ ...base, exp: agora - 600 })); ok(!r.ok && r.motivo === 'prova vencida', '00: prova vencida é recusada');
r = await o(jws(base, rsa.privateKey, 'kid-desconhecido')); ok(!r.ok && /não publica/.test(r.motivo), '00: chave que o GitHub não publica é recusada');
r = await o(null); ok(!r.ok && /sem a prova/.test(r.motivo), '00: pedido sem a prova é recusado');
r = await o(t0, { wc: false }); ok(r.ok === true && r.sem_webcrypto === true, '00: sem o Web Crypto, não trava (vale o token; o aviso diário sai pelo ramo "Sem Web Crypto?")');

// ---------------------------------------------------------------- 04: WebAuthn ES256
const ec = crypto.generateKeyPairSync('ec', { namedCurve: 'prime256v1' });
const spki = ec.publicKey.export({ format: 'der', type: 'spki' });
const ad = (flags = 0x05, contador = 7) => { const c = Buffer.alloc(4); c.writeUInt32BE(contador);
  return Buffer.concat([crypto.createHash('sha256').update('rxsync.com.br').digest(), Buffer.from([flags]), c]); };
const cdj = (type, origin = 'https://rxsync.com.br') => Buffer.from(JSON.stringify({ type, challenge: 'desafio-de-teste', origin, crossOrigin: false }));
const assinar = (a, c, chave = ec.privateKey) => crypto.sign('sha256', Buffer.concat([a, crypto.createHash('sha256').update(c).digest()]), chave);   // DER, como o autenticador
const credencial = 'credencial-de-teste-123';
const face = (acao, dados, chaveBanco = spki, wc = true) => rodar(FACE, { Porteiro: { acao, dados: { credencial_id: credencial, ...dados } },
  'Ler chave do aparelho': { k: { chave_publica: chaveBanco.toString('base64') } } }, {}, wc);
const entrar = (a, c, s) => ({ client_data: c.toString('base64url'), authenticator_data: a.toString('base64url'), assinatura: s.toString('base64url') });
{
  const a = ad(), c = cdj('webauthn.get'), s = assinar(a, c);
  ok(crypto.verify('sha256', Buffer.concat([a, crypto.createHash('sha256').update(c).digest()]), ec.publicKey, s), '04: a assinatura de teste é ES256 válida em DER (conferida pelo node:crypto)');
  r = await face('retomar', entrar(a, c, s));
  ok(r.dados._crypto === true && r.dados._face_id.ok === true && r.dados._face_id.contador === 7 && r.dados._face_id.desafio === 'desafio-de-teste', '04: entrar com Face ID válido (Web Crypto, DER → r||s)');
  ok(!('assinatura' in r.dados) && !('client_data' in r.dados), '04: os dados brutos não seguem para o banco');
  // Muitas assinaturas: cobre r e s com bit alto (33 bytes no DER) e com zeros à esquerda (menos de 32 bytes).
  let todas = true;
  for (let i = 0; i < 150; i++) { const ci = cdj('webauthn.get'), ai = ad(0x05, i), si = assinar(ai, ci); const x = await face('retomar', entrar(ai, ci, si)); if (x.dados._face_id.ok !== true) { todas = false; break; } }
  ok(todas, '04: 150 assinaturas seguidas aceitas (todos os tamanhos de r e s no DER)');
  const outraEc = crypto.generateKeyPairSync('ec', { namedCurve: 'prime256v1' });
  r = await face('retomar', entrar(a, c, assinar(a, c, outraEc.privateKey))); ok(r.dados._face_id.motivo === 'assinatura', '04: assinatura de outro aparelho é recusada');
  r = await face('retomar', entrar(ad(0x05, 8), c, s)); ok(r.dados._face_id.motivo === 'assinatura', '04: dados trocados depois de assinados são recusados');
  r = await face('retomar', entrar(ad(0x01), c, assinar(ad(0x01), c))); ok(r.dados._face_id.motivo === 'face_id', '04: sem a flag UV (Face ID) é recusado');
  r = await face('retomar', entrar(a, cdj('webauthn.get', 'https://outro.com'), s)); ok(r.dados._face_id.motivo === 'origem', '04: outro endereço é recusado');
  r = await face('retomar', entrar(a, c, Buffer.from('nao-e-der'))); ok(r.dados._face_id.motivo === 'dados', '04: assinatura que não é DER é recusada');
}
{
  const a = ad(0x45), c = cdj('webauthn.create');
  r = await face('aparelho_ativar', { client_data: c.toString('base64url'), authenticator_data: a.toString('base64url'), chave_publica: spki.toString('base64url') });
  ok(r.dados._face_id.ok === true && r.dados._face_id.chave_publica === spki.toString('base64'), '04: ativar devolve a chave pública P-256 (SPKI) igual à enviada');
  const p384 = crypto.generateKeyPairSync('ec', { namedCurve: 'secp384r1' }).publicKey.export({ format: 'der', type: 'spki' });
  r = await face('aparelho_ativar', { client_data: c.toString('base64url'), authenticator_data: a.toString('base64url'), chave_publica: p384.toString('base64url') });
  ok(r.dados._face_id.motivo === 'chave', '04: chave de outra curva (P-384) é recusada');
  r = await face('retomar', entrar(ad(), cdj('webauthn.get'), assinar(ad(), cdj('webauthn.get'))), spki, false);
  ok(r.dados._crypto === false && r.dados._face_id.motivo === 'crypto', '04: sem o Web Crypto, segue o caminho de hoje (_crypto = false, senha + código)');
  r = await face('estado', {}, spki, true); ok(r.dados._crypto === true && !('_face_id' in r.dados), '04: estado só diz se o Web Crypto existe');
}
console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo: as duas conferências funcionam sem require, com assinaturas de verdade.');
process.exit(falhas ? 1 : 0);
