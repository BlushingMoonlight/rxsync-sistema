// Fase 4 (DEC-233, plano docs/planos/2026-12-01-fase4.md, seções 3 e 6): troca as marcas PREENCHER-…-NOVO pelos
// endereços automáticos que o Dokploy deu ao Chatwoot, à Evolution e ao n8n novos. Os PRs da Fase 4 são abertos com as
// marcas, porque os endereços só existem depois que o Jean os pede no Dokploy; o verificar.mjs (e o verificar_site.mjs
// do rxsync) recusam arquivo com a marca, para nenhum PR entrar sem o endereço de verdade.
// Uso (na pasta do repositório; passe só os endereços que já existem):
//   node scripts/fase4_enderecos.mjs --chatwoot=<nome>.sslip.io --evolution=<nome>.sslip.io --n8n=<nome>.sslip.io
//   node scripts/fase4_enderecos.mjs --cred-antigo=<id> --cred-novo=<id> --cred-ensaio=<id>   (as credenciais do 07)
//   [--pasta=../rxsync]   (roda também no site, e lá monta de novo o painel e a Central e regrava as CSP sozinho;
//                          depois, rode o verificar_site.mjs no site)
// Só aceita um nome do Dokploy na VPS (termina em -187-127-49-110.sslip.io), sem https:// e sem barra.
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process';
const args = Object.fromEntries(process.argv.slice(2).map(a => a.replace(/^--/, '').split('=')));
const NOMES = { chatwoot: 'PREENCHER-CHATWOOT-NOVO', evolution: 'PREENCHER-EVOLUTION-NOVO', n8n: 'PREENCHER-N8N-NOVO' };
// As credenciais temporárias do workflow 07 (PR 4), pelo id que o n8n deu (não é segredo: o segredo fica no n8n).
const CREDENCIAIS = { 'cred-antigo': 'PREENCHER-CREDENCIAL-ANTIGO', 'cred-novo': 'PREENCHER-CREDENCIAL-NOVO', 'cred-ensaio': 'PREENCHER-CREDENCIAL-ENSAIO' };
const VALIDO = /^[a-z0-9][a-z0-9-]{0,80}-187-127-49-110\.sslip\.io$/;
const trocas = [];
for (const [k, marca] of Object.entries(NOMES)) {
  if (!args[k]) continue;
  if (!VALIDO.test(args[k])) { console.log(`❌ --${k}=${args[k]}: não parece um endereço automático do Dokploy nesta VPS`); process.exit(1); }
  trocas.push([marca, args[k]]);
}
for (const [k, marca] of Object.entries(CREDENCIAIS)) {
  if (!args[k]) continue;
  if (!/^[A-Za-z0-9]{8,32}$/.test(args[k])) { console.log(`❌ --${k}=${args[k]}: não parece o id de uma credencial do n8n`); process.exit(1); }
  trocas.push([marca, args[k]]);
}
if (!trocas.length) { console.log('Uso: node scripts/fase4_enderecos.mjs --chatwoot=… --evolution=… --n8n=… [--pasta=../rxsync]'); process.exit(1); }
const FORA = new Set(['scripts/verificar.mjs', 'scripts/fase4_enderecos.mjs', 'scripts/verificar_site.mjs', 'docs/planos/2026-12-01-fase4.md']);
// Sempre a partir da raiz de cada repositório (rodado de dentro de scripts/, o ls-files daria caminhos relativos).
const raiz = p => execFileSync('git', ['-C', p, 'rev-parse', '--show-toplevel'], { encoding: 'utf8' }).trim();
for (const pasta of [raiz('.'), ...(args.pasta ? [raiz(args.pasta)] : [])]) {
  // -z: os nomes com acento ("Conexão", "grátis") vêm como são, sem as aspas e os códigos do git.
  const arquivos = execFileSync('git', ['-C', pasta, 'ls-files', '-z'], { encoding: 'utf8' }).split('\0').filter(Boolean);
  let total = 0;
  for (const f of arquivos) {
    if (FORA.has(f)) continue;
    const p = path.join(pasta, f);
    if (!fs.existsSync(p) || fs.statSync(p).size > 5e6) continue;
    let t = fs.readFileSync(p, 'utf8'); const antes = t; let n = 0;
    for (const [marca, valor] of trocas) t = t.split(marca).join(valor), n += antes.split(marca).length - 1;
    if (t !== antes) { fs.writeFileSync(p, t); total += n; console.log(`${p}: ${n}`); }
  }
  console.log(`${pasta}: ${total} troca(s).`);
  // No site (rxsync): a Central e o painel são montados de novo e as regras de segurança (CSP) de cada página, com os
  // resumos dos scripts, são gravadas de novo, porque o endereço está dentro delas.
  if (total && fs.existsSync(path.join(pasta, 'scripts/csp.mjs')))
    for (const s of ['painel_montar.mjs', 'central_montar.mjs', 'csp.mjs'])
      if (fs.existsSync(path.join(pasta, 'scripts', s))) execFileSync('node', ['scripts/' + s], { cwd: pasta, stdio: 'inherit' });
}
