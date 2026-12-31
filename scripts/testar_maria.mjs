// Teste da publicação na Maria (DEC-527 e DEC-529), sem rede de verdade: um GitHub e uma Maria de mentira num servidor local.
//   1. os fatos: os 18 passam, e cada defeito é acusado (falta, "Jean", valor escrito, link fora do arquivo, sem os dias);
//   2. o envio: só com a prova do GitHub, uma nova a cada tentativa; verde só com "publicado: true"; não segue redirecionamento;
//   3. a rodada do dia: sem mudança, confere a porta; o que não entrou vai de novo.
// Quem usa: o rodar_testes.mjs. Uso: node scripts/testar_maria.mjs
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import http from 'node:http';
import { ARQUIVO, FATOS, N8N_DA_MARIA, PRECOS, corpoParaMaria, enderecoDoSql, errosNosFatos, fatosDoArquivo, precosDoSql, publicar } from './maria_conhecimento.mjs';
let falhas = 0; const ok = (c, m) => { console.log((c ? '✓ ' : '✗ ') + m); if (!c) falhas++; };

const arq = corpoParaMaria(fs.readFileSync(ARQUIVO, 'utf8')), fatos = fatosDoArquivo(fs.readFileSync(ARQUIVO, 'utf8')), precos = precosDoSql();
const erros = mais => errosNosFatos({ ...fatos, ...mais }, arq, precos).join('\n');
ok(FATOS.length === 18 && erros({}) === '', 'os 18 fatos de agora passam');
ok(FATOS.every(c => erros({ [c]: undefined }).includes(`"${c}": falta`)), 'a falta de qualquer um deles é acusada');
for (const [mais, re, nome] of [
  [{ agenda: 'O Jean ajuda' }, /cita o Jean/, 'o nome do Jean'], [{ inventado: 'x' }, /não está na lista/, 'a chave fora da lista'],
  [{ oferta_gestao: 'sai por 599 por mês' }, /valor em reais/, 'o preço sem o R$'], [{ oferta_gestao: 'sai por 5990 à vista' }, /valor em reais/, 'o preço sem o ponto'],
  [{ oferta_gestao: 'sai por 500 reais' }, /valor em reais/, 'o valor por extenso'], [{ agenda: 'Oi [nome]' }, /só o marcador/, 'outro marcador'],
  [{ link_teste: 'https://rxsync.com.br/outra.html' }, /link_teste.*não aparece/, 'o link que não está no arquivo'], [{ endereco: 'outro.com.br' }, /endereco.*não aparece/, 'o endereço que não está no arquivo'],
  [{ site: 'O site da RXSync, outro.com.br' }, /site.*não aparece/, 'o link do site que não está no arquivo'], [{ teste: 'O teste é grátis' }, /N dias grátis/, 'o teste sem os dias'],
  [{ teste_curto: '14 dias grátis, sem cartão' }, /números diferentes/, 'os dias que não batem'], [{ link_pagamento: 'https://www.asaas.com/i' }, /termina em barra/, 'o começo do link sem a barra']]) ok(re.test(erros(mais)), nome + ' é acusado');

// O envio: um servidor local faz o papel do GitHub e o da Maria.
let respostas = [], pedidos = [], provas = 0, github = 200;
const srv = http.createServer((q, s) => { let c = ''; q.on('data', d => c += d).on('end', () => {
  if (q.url.startsWith('/prova')) { provas++; s.statusCode = q.headers.authorization === 'Bearer pedido' && q.url.endsWith('&audience=maria-conhecimento') ? github : 400; return s.end(JSON.stringify({ value: 'prova-' + provas })); }
  pedidos.push({ via: q.method + ' ' + q.url, prova: q.headers.authorization, chave: q.headers['x-ml-chave'], corpo: JSON.parse(c) });
  const [codigo, corpo, cab] = respostas[Math.min(pedidos.length, respostas.length) - 1]; s.writeHead(codigo, cab); s.end(corpo); }); });
await new Promise(r => srv.listen(0, '127.0.0.1', r)); const base = 'http://127.0.0.1:' + srv.address().port;
const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'testar-maria-')), arqPrecos = path.join(pasta, 'precos.json'), marca = path.join(pasta, 'marca'), saida = path.join(pasta, 'saida'), br = n => String(n).replace('.', ',');
const gravarPrecos = mais => { const v = { ...precos, ...mais }; fs.writeFileSync(arqPrecos, JSON.stringify({ implantacao: br(v.implantacao), ...Object.fromEntries(['essencial', 'gestao'].map(p => [p, Object.fromEntries(PRECOS.filter(k => k.startsWith(p)).map(k => [k.split('.')[1], br(v[k])]))])) })); };
gravarPrecos();
const comProva = () => Object.assign(process.env, { ACTIONS_ID_TOKEN_REQUEST_URL: base + '/prova?v=1', ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'pedido', GITHUB_OUTPUT: saida }); comProva();
const OK = [200, '{"publicado":true,"respostas":1}'], CAMPO = [400, '{"erro":"campo","campo":"versao_modelo"}'], FORA = [404, '404 page not found'];
const rodar = async (rs, mais = {}) => { respostas = rs; pedidos = []; provas = 0; fs.writeFileSync(saida, ''); const tela = [], log = console.log; console.log = (...x) => tela.push(x.join(' '));
  try { return { codigo: await publicar(arqPrecos, { base, espera: 1, marca, ...mais }), tela: tela.join('\n'), tentou: fs.readFileSync(saida, 'utf8') === 'tentou=sim\n' }; } finally { console.log = log; } };
const dia = (rs, mais) => rodar(rs, { seMudou: true, ...mais });

let r = await rodar([OK]);
ok(r.codigo === 0 && r.tentou && pedidos.length === 1 && pedidos[0].via === 'POST /webhook/api/v1/conhecimento' && pedidos[0].prova === 'Bearer prova-1' && !pedidos[0].chave, 'a prova vai no Authorization, sem chave');
ok(FATOS.every(c => pedidos[0].corpo.fatos[c]) && !pedidos[0].corpo.arquivo.includes('## Os fatos'), 'os 18 fatos vão no campo fatos, e não no arquivo');
ok(r.tela.split('\n').filter(l => l.includes('prova-1')).join() === '::add-mask::prova-1', 'o token só aparece no comando que o esconde do log');
r = await rodar([[401, '{"erro":"prova"}'], [503, 'fora'], OK]); ok(r.codigo === 0 && pedidos.map(p => p.prova).join() === 'Bearer prova-1,Bearer prova-2,Bearer prova-3', 'o 401 e o erro passageiro tentam de novo, com outra prova');
for (const c of [400, 403, 409]) { r = await rodar([[c, '{"erro":"x"}']]); ok(r.codigo === 1 && pedidos.length === 1 && /^::error::/m.test(r.tela), `o ${c} para na hora e fica vermelho`); }
for (const c of ['<html>ok</html>', '{}', '{"publicado":false}']) ok((await rodar([[200, c]])).codigo === 1, `o 200 com ${c} fica vermelho`);
r = await rodar([[302, '', { location: base + '/outro' }]]); ok(r.codigo === 1 && pedidos.every(p => p.via.endsWith('/conhecimento')), 'o redirecionamento não é seguido: a prova não vai a outro endereço');
github = 500; r = await rodar([OK]); ok(r.codigo === 1 && !pedidos.length, 'sem a prova do GitHub, nada vai e fica vermelho'); github = 200;
delete process.env.ACTIONS_ID_TOKEN_REQUEST_URL; ok((await rodar([OK])).codigo === 1 && !pedidos.length, 'fora da Action também'); comProva();
gravarPrecos({ implantacao: precos.implantacao + 1 }); r = await rodar([OK]); ok(r.codigo === 1 && !pedidos.length && !r.tentou, 'com o preço do site diferente do banco, nada vai (DEC-465)'); gravarPrecos();

// A rodada do dia: o que entrou, o que não entrou e a porta.
await rodar([OK]); r = await dia([CAMPO]); ok(r.codigo === 0 && !r.tentou && pedidos.length === 1 && JSON.stringify(pedidos[0].corpo) === '{}' && /Nada mudou/.test(r.tela), 'sem mudança, só confere a porta, sem publicar');
r = await dia([FORA]); ok(r.codigo === 1 && /porta da Maria não respondeu/.test(r.tela), 'sem mudança e com a porta fora (o 404 do endereço velho), fica vermelha');
r = await dia([[403, '{"erro":"prova","motivo":"desligada"}']]); ok(r.codigo === 1, 'sem mudança e com a prova recusada também');
r = await dia([CAMPO]); ok(r.codigo === 0, 'a porta que volta deixa verde de novo');
r = await rodar([FORA]); ok(r.codigo === 1 && r.tentou, 'a publicação que falha guarda a marca de que não entrou');
r = await dia([OK]); ok(r.codigo === 0 && r.tentou && pedidos[0].corpo.fatos, 'e a rodada do dia manda de novo, mesmo com o conteúdo do último que entrou');
fs.writeFileSync(marca, 'outro\n'); r = await dia([OK]); ok(r.tentou && pedidos[0].corpo.fatos, 'com mudança, publica');
r = await dia([OK], { base: base + '/' }); ok(r.tentou, 'o endereço novo também conta como mudança');

const y = fs.readFileSync('.github/workflows/maria.yml', 'utf8');
ok(/^permissions:\n  contents: read\n  id-token: write/m.test(y) && !/secrets\.|pull_request/.test(y) && y.includes('maria_conhecimento.mjs --endereco'), 'a Action: a permissão da prova, nenhum segredo e o endereço do script');
ok(enderecoDoSql() === N8N_DA_MARIA, 'o endereço é o do sql mais novo que grava a maria_url');
srv.closeAllConnections(); srv.close(); fs.rmSync(pasta, { recursive: true });
console.log(falhas ? falhas + ' falha(s).' : 'Publicação na Maria: tudo certo.'); process.exit(falhas ? 1 : 0);
