// Teste da assinatura conferida no n8n (DEC-108, DEC-228): roda o código do nó "Conferir origem" (workflow 00, JWT RS256
// do GitHub) num contexto isolado (node:vm) que só tem o que o nó Code do n8n tem: Buffer, $, $input e, conforme o
// caso, o require('crypto') (o n8n com NODE_FUNCTION_ALLOW_BUILTIN=crypto; nenhum outro módulo) e o globalThis.crypto
// (Web Crypto). A assinatura é de verdade: chave RSA 2048 gerada aqui e assinada como o GitHub (JWS RS256). Roda nos
// três jeitos: só o crypto do Node (o n8n de produção com a variável), só o Web Crypto e sem nenhum dos dois.
// Uso: node scripts/testar_assinaturas.mjs
import fs from 'node:fs'; import vm from 'node:vm'; import crypto from 'node:crypto';
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };
const codigo = (arq, nome) => JSON.parse(fs.readFileSync('n8n/' + arq, 'utf8')).nodes.find(n => n.name === nome).parameters.jsCode;
const ORIGEM = codigo('00 - Sistema - Aplicar SQL (GitHub).json', 'Conferir origem');
async function rodar(js, nos, entrada, comWebCrypto = true, comNode = false) {
  const g = { Buffer, console, Date, JSON, Math, Number, String, Array, Object, Promise, Error };
  if (comWebCrypto) g.crypto = crypto.webcrypto;
  if (comNode) g.require = m => { if (m === 'crypto') return crypto; throw new Error(`Module '${m}' is disallowed`); };
  const ctx = vm.createContext(g);
  ctx.$ = nome => { if (!(nome in nos)) throw new Error('sem ' + nome); return { first: () => ({ json: nos[nome] }) }; };
  ctx.$input = { first: () => ({ json: entrada }), all: () => [{ json: entrada }] };
  const semRequire = vm.runInContext('typeof module === "undefined"', ctx) && (comNode || vm.runInContext('typeof require === "undefined"', ctx));
  if (!semRequire) throw new Error('o contexto do teste tem require ou module a mais');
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
for (const [modo, wc, node] of [['só o crypto do Node (o n8n com a variável)', false, true], ['só o Web Crypto', true, false], ['os dois (usa o do Node)', true, true]]) {
  const o = jwt => rodar(ORIGEM, { 'Receber do GitHub': { headers: jwt ? { 'x-github-oidc': jwt } : {} } }, { keys: [jwk] }, wc, node);
  console.log('— ' + modo);
  let r = await o(t0); ok(r.ok === true && r.motivo === '' && r.sha === 'a'.repeat(40) && r.sem_webcrypto === false, '00: prova válida da main é aceita');
  ok(r.prova === (node ? 'crypto' : 'webcrypto'), '00: diz por qual método conferiu (' + r.prova + ', DEC-232)');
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
  r = await rodar(ORIGEM, { 'Receber do GitHub': { headers: { 'x-github-oidc': t0 } } }, { keys: [{ ...jwk, n: 'AAAA' }] }, wc, node);
  ok(!r.ok, '00: chave pública com n inválido é recusada (nunca aceita)');
}
console.log('— sem nenhum dos dois (o n8n sem a variável e sem o Web Crypto)');
const r0 = await rodar(ORIGEM, { 'Receber do GitHub': { headers: { 'x-github-oidc': t0 } } }, { keys: [jwk] }, false, false);
ok(r0.ok === true && r0.sem_webcrypto === true, '00: não trava (vale o token; o aviso diário sai pelo ramo "Sem Web Crypto?")');
ok(r0.prova === 'so_token', '00: diz que valeu só o token (so_token, DEC-232)');

// ---------------------------------------------------------------- 07 (Fase 4, DEC-233): a mesma prova, só da Action fase4.yml
const ORIGEM07 = codigo('07 - Sistema - Mudança do banco.json', 'Conferir origem');
const base07 = { ...base, aud: 'rxsync-fase4', workflow_ref: 'BlushingMoonlight/rxsync-sistema/.github/workflows/fase4.yml@refs/heads/main' };
const o7 = (jwt, wc = false, node = true) => rodar(ORIGEM07, { 'Webhook': { headers: jwt ? { 'x-github-oidc': jwt } : {} } }, { keys: [jwk] }, wc, node);
console.log('— 07 (Fase 4)');
let r7 = await o7(jws(base07)); ok(r7.ok === true && r7.prova === 'crypto', '07: prova válida da Action "Fase 4" na main é aceita (crypto do Node)');
r7 = await o7(jws(base07), true, false); ok(r7.ok === true && r7.prova === 'webcrypto', '07: aceita também pelo Web Crypto');
r7 = await o7(jws(base)); ok(!r7.ok, '07: a prova da Action "Publicar" (outro destino e outra Action) é recusada');
r7 = await o7(jws({ ...base07, workflow_ref: base.workflow_ref })); ok(!r7.ok && r7.motivo === 'pedido de outra Action', '07: prova de outra Action é recusada');
r7 = await o7(jws({ ...base07, ref: 'refs/heads/teste' })); ok(!r7.ok && /fora da main/.test(r7.motivo), '07: prova de outro ramo é recusada');
r7 = await o7(null); ok(!r7.ok, '07: pedido sem a prova é recusado');
r7 = await o7(jws(base07), false, false); ok(!r7.ok && /falta o crypto/.test(r7.motivo), '07: sem o crypto e sem o Web Crypto, recusa (não vale só o token)');

console.log(falhas ? `${falhas} falha(s).` : 'Tudo certo: a conferência do 00 funciona com o crypto do Node, com o Web Crypto e, sem os dois, não trava.');
process.exit(falhas ? 1 : 0);
