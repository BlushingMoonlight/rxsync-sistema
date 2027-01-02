// O assistente de gestão no WhatsApp só responde quando é chamado pelo nome (DEC-498): roda o código de verdade dos nós
// "É o dono?" e "Montar pedido do dono" do 10 e "Montar" (o nome) com conversas INVENTADAS, sem rede e sem banco.
//   1. o nome: o mesmo do "Montar", e nenhum quando a "Primeira mensagem" não diz um;
//   2. o que é chamar e o que não é; 3. a continuação, a janela e o encerrar; 4. um dia inteiro de conversa entre a secretária
//   e a médica, com o assistente chamado 2 vezes: só essas 2 (e o "sim") vão ao 13; 5. o histórico só com o que foi com ele.
// Quem usa: o rodar_testes.mjs. Uso: node scripts/assistente_nome_teste.mjs
import fs from 'node:fs';
const arq = fs.readdirSync('n8n').find(f => f.startsWith('10 - '));
const no = n => JSON.parse(fs.readFileSync('n8n/' + arq, 'utf8')).nodes.find(x => x.name === n).parameters.jsCode;
const rodar = (js, dados, entrada) => new Function('$', '$input', js)(n => { if (!(n in dados)) throw new Error('nó não rodou: ' + n); return { first: () => ({ json: dados[n] }) }; }, { first: () => ({ json: entrada || {} }) });
const DONO = no('É o dono?'), PEDIDO = no('Montar pedido do dono');
let falhas = 0, n = 0; const ok = (c, m) => { n++; if (!c) { falhas++; console.log('✗ ' + m); } };
const RUBIA = 'Oi! Aqui é a Rúbia, assistente virtual da Clínica Exemplo.';
const T0 = 1800000000;
// A conversa: [quem, texto, segundos depois da anterior]; quem: s (número autorizado), a (assistente), e (equipe no Chatwoot).
function conversa(passos, op = {}) {
  let t = T0; const msgs = [];
  passos.forEach(([q, texto, dt = 60], i) => { t += dt; msgs.push({ id: i + 1, content: q === 'audio' ? null : texto, _texto: texto, created_at: t, private: false, message_type: q === 'a' || q === 'e' ? 1 : 0,
    attachments: q === 'audio' ? [{ file_type: 'audio' }] : [], sender: q === 'a' ? { type: 'user', name: 'Assistente RXSync' } : q === 'e' ? { type: 'user', name: 'Pessoa da equipe' } : { name: 'Contato' } }); });
  const u = msgs[msgs.length - 1];
  const dados = { 'Ler cadastro': { cliente_id: 'CLI-X', nome_exibicao: 'Clínica Exemplo', saudacao: op.saudacao ?? RUBIA, dono_whatsapp: '41999998888', recursos: { assistente_dono: true }, assistente_dono_ativa: 'SIM', _painel_aberto: true },
    Webhook: { body: { id: u.id, created_at: new Date(u.created_at * 1000).toISOString(), sender: { phone_number: op.fone || '+5541999998888' } } },
    'Mensagem é nova?': { confirmada: true }, 'Resolver mensagem': { mensagem_final: u._texto, ...(op.fim || {}) }, 'Conferir última': { payload: msgs.slice(-20) } };
  const r = rodar(DONO, dados);
  if (!r.length) return null;
  if (r[0].json.explicar) return op.explicar ? r[0].json : null;   // DEC-586: no primeiro contato, o silêncio se explica uma vez
  dados['É o dono?'] = r[0].json;
  return { ...r[0].json, corpo: r[0].json.dono ? rodar(PEDIDO, dados, { payload: msgs.slice(-20) })[0].json.corpo : null };
}
const um = (texto, op) => conversa([['s', texto]], op);
const sim = (texto, op) => ok(um(texto, op)?.dono === true, 'deveria chamar: ' + texto);
const nao = (texto, op) => ok(um(texto, op) === null, 'não deveria chamar: ' + texto);
['Rúbia, como está a agenda de amanhã?', 'Rubia como está a agenda', 'rúbia,agenda', 'RÚBIA: agenda', 'Oi Rúbia, agenda de hoje', 'olá, rubia! agenda', 'Bom dia, Rúbia. Quem vem hoje?', 'ei rubia bloqueia sexta',
  'Oi, bom dia, Rúbia, tudo bem?', 'Rubya, quem vem?', 'Rubiaa quem vem?', 'Ruiba quem vem?', 'Assistente, quem vem hoje?', 'oi assistente quem vem hoje', 'Asistente, quem vem hoje?', 'Rúbia'].forEach(x => sim(x));
['a Rúbia já respondeu?', 'Pergunta pra Rúbia se tem horário', 'Doutora, a paciente das 9h chegou', 'Pare por duas horas', 'sim', 'Confirmo', 'obrigada, Rúbia', 'Rúbia, obrigada!', 'Rúbia, pare', 'Rúbia, pare por duas horas', 'oi', 'bom dia', '👍', 'Rute, já vou', 'O assistente respondeu?', ''].forEach(x => nao(x));
nao('Rúbia, quem vem?', { fim: { mensagem_final: '[A pessoa mandou um arquivo (uma foto, um PDF, um áudio ou outro), sem texto]', _so_arquivo: true } });
// Outro nome parecido não é erro de digitação.
for (const x of ['Mara, já vou', 'Marta, já vou', 'Mário, já vou', 'Marina, já vou']) nao(x, { saudacao: 'Aqui é a Maria, tudo bem?' });
nao('Claro, já vou', { saudacao: 'Aqui é a Clara, tudo bem?' }); nao('Anna, vem?', { saudacao: 'Aqui é a Ana, tudo bem?' });
// Sem um nome claro: só "assistente".
for (const saudacao of ['', 'Olá! Aqui é a assistente virtual da Clínica Exemplo.', 'Aqui é a Clínica Exemplo.', 'Aqui é a Exemplo, tudo bem?', 'Sou a Secretária Virtual.']) { nao('Rúbia, quem vem?', { saudacao }); nao('Clínica, quem vem?', { saudacao }); sim('Assistente, quem vem?', { saudacao }); }
ok(um('Rúbia, desfaz').mensagem === 'desfaz', 'o 13 recebe "desfaz" sem o nome');
ok(um('Rúbia').mensagem === 'Rúbia', 'só o nome: o 13 recebe o nome');
// DEC-586: a explicação só no primeiro contato, nunca no "obrigada", nem depois de uma resposta na conversa.
ok(um('oi', { explicar: true })?.chamar === 'Rúbia' && um('oi', { explicar: true }).dono === false, 'primeiro contato: explica como chamar');
ok(um('oi', { explicar: true, saudacao: '' })?.chamar === 'assistente', 'sem nome claro: "assistente"');
ok(um('obrigada', { explicar: true }) === null, 'encerrar: sem explicação');
ok(conversa([['e', 'Bom dia, doutora'], ['s', 'oi']], { explicar: true }) === null, 'conversa em andamento: sem explicação');
// Paciente com o mesmo texto: segue para o atendimento.
for (const x of ['Rúbia, tem horário amanhã?', 'Quero marcar', 'sim']) ok(um(x, { fone: '+5547999990001' })?.dono === false, 'paciente segue no atendimento: ' + x);

const PEDE = ['s', 'Rúbia, bloqueia sexta à tarde'], CONFIRMA = ['a', 'Vou bloquear sexta, das 13h às 18h.\nConfirma?', 8];
const vai = (passos, m) => ok(conversa(passos)?.dono === true, 'deveria ir ao 13: ' + m), cala = (passos, m) => ok(conversa(passos) === null, 'deveria ficar em silêncio: ' + m);
for (const x of ['sim', 'não', 'pode', 'só até as 16h']) vai([PEDE, CONFIRMA, ['s', x, 40]], 'a resposta à pergunta: ' + x);
vai([PEDE, CONFIRMA, ['s', 'sim', 599]], 'dentro dos 10 minutos');
cala([PEDE, CONFIRMA, ['s', 'sim', 601]], 'a janela venceu');
vai([PEDE, CONFIRMA, ['s', 'Rúbia, sim', 900]], 'chamada depois da janela');
cala([PEDE, CONFIRMA, ['s', 'Chegou a paciente das 9h?', 60], ['s', 'sim', 30]].slice(0, 4), 'o "sim" a outra pessoa, com mensagem no meio');
// A médica escreve no celular da clínica, e a mensagem dela também chega como recebida: o "sim" depois dela não é ao assistente.
for (const dt of [3, 8, 10]) for (const x of ['sim', 'ok', 'pode', 'não', 'Sim!', 'ta bom', '👍']) {
  cala([PEDE, CONFIRMA, ['s', 'A paciente das 9h chegou?', 40], ['s', x, dt]], `depois da pergunta dele, mensagem no meio e "${x}" em ${dt} s`);
  cala([PEDE, ['s', 'A paciente das 9h chegou?', 3], ['s', x, dt]], `depois do nome, mensagem no meio e "${x}" em ${dt} s`);
  cala([PEDE, ['s', x, dt]], `depois do nome com pedido, "${x}" sozinho em ${dt} s`);
  cala([['s', 'Rúbia'], ['s', 'A paciente das 9h chegou?', 3], ['s', x, dt]], `depois só do nome, mensagem no meio e "${x}" em ${dt} s`);
  vai([['s', 'Rúbia'], ['s', x, dt]], `depois só do nome, "${x}" em ${dt} s`);
}
cala([PEDE, CONFIRMA, ['s', 'sim', 20], ['s', 'das 14h às 18h', 5]], 'sem o nome, só a primeira mensagem depois da pergunta');
vai([['s', 'Rúbia, bloqueia sexta'], ['s', 'das 14h às 18h', 12]], 'o pedido completado logo depois do nome');
for (const x of ['para agora', 'para por volta das 14h', 'para por volta das 14 horas', 'para amanhã', 'para as 14h', 'para uma hora', 'para até as 16h']) vai([['s', 'Rúbia, marca a Joana'], ['a', 'Para quando?', 8], ['s', x, 20]], 'a resposta a "Para quando?": ' + x);
for (const x of ['para', 'para aí', 'para, por favor', 'pare por 2 horas', 'pare por 2h', 'para por uma hora', 'para por meia hora', 'para de responder', 'para de responder por duas horas']) { cala([['s', 'Rúbia, marca a Joana'], ['a', 'Para quando?', 8], ['s', x, 20]], 'encerrou: ' + x); nao('Rúbia, ' + x); }
for (const x of ['para', 'Pare', 'pare por duas horas', 'obrigada, Rúbia', 'obrigada', 'valeu!', 'deixa pra lá']) cala([PEDE, CONFIRMA, ['s', x, 20]], 'encerrou: ' + x);
cala([PEDE, CONFIRMA, ['s', 'pare', 20], ['s', 'sim', 5]], 'o "sim" depois do "pare"');
cala([['s', 'Rúbia, quem vem hoje?'], ['a', 'Hoje: 9h, Joana.', 8], ['s', 'Já avisei a Joana', 30]], 'resposta sem pergunta não abre a continuação');
cala([['s', 'Rúbia, quem vem hoje?'], ['a', 'Hoje: 9h, Joana. Posso ajudar em mais alguma coisa?', 8], ['s', 'Já avisei a Joana', 30]], 'pergunta de cortesia não abre a continuação');
vai([PEDE, ['a', 'Pronto, sexta à tarde está bloqueada.', 8], ['s', 'desfaz', 60]], '"desfaz" logo depois da mudança');
vai([['s', 'Rúbia'], ['s', 'como está a agenda de amanhã?', 12]], 'o nome numa mensagem e o pedido na outra');
cala([['s', 'Rúbia, agenda de amanhã?'], ['s', 'Doutora, já volto', 90]], 'mensagem bem depois do chamado');
cala([['s', 'Oi, doutora'], ['e', 'Tudo certo por aí?', 20], ['s', 'sim', 20]], 'a pergunta da equipe não abre nada');
cala([['s', 'Oi, doutora'], ['a', 'Lembrete: sua consulta é amanhã. Você confirma?', 900], ['s', 'sim', 20]], 'o lembrete automático não abre a continuação do assistente');
vai([['audio', 'Rúbia, bloqueia sexta'], CONFIRMA, ['s', 'sim', 20]], 'chamada por áudio, "sim" por texto');
vai([['s', 'Oi, doutora'], ['audio', 'Rúbia, quem vem amanhã?', 20]], 'áudio com o nome');
cala([['s', 'Oi, doutora'], ['audio', 'Doutora, já estou chegando.', 20]], 'áudio sem o nome');
// O resumo da agenda sai pela Evolution e chega como mensagem da conversa: responder a ele pede o nome.
const RESUMO = ['s', '☀️ *Bom dia! Agenda de hoje* Exemplo: "Rúbia, quem vem amanhã?"'];
cala([RESUMO, ['s', 'ok, obrigada', 60]], 'resposta ao resumo sem o nome'); vai([RESUMO, ['s', 'Rúbia, e amanhã?', 60]], 'resposta ao resumo com o nome');
// Sem parar: 7 respostas seguidas sem o nome, só 6 valem.
{ const p = [['s', 'Rúbia, marca uma consulta']]; let foram = 0; for (let i = 0; i < 8; i++) { p.push(['a', 'E agora?', 5], ['s', 'resposta ' + i, 20]); if (conversa(p)) foram++; else break; } ok(foram === 6, 'até 6 respostas seguidas sem o nome (foram ' + foram + ')'); }
// Um dia de conversa, com texto inventado, sem nenhuma chamada.
{ const falas = ['Doutora, a paciente das 9h chegou', 'ok', 'sim', 'já avisei', 'Pare por duas horas', 'pode deixar', 'a Rúbia já respondeu ela?', 'ela pediu para remarcar?', 'obrigada', 'chegou o exame', 'vou almoçar'];
  const p = []; let foram = 0; for (let i = 0; i < 120; i++) { p.push(['s', falas[i % falas.length], 20 + (i * 37) % 400]); if (conversa(p)) foram++; } ok(foram === 0, '120 mensagens de conversa, nenhuma vai ao 13 (foram ' + foram + ')'); console.log(`Um dia de conversa: 120 mensagens, ${foram} ao assistente.`);
  const q = p.slice(0, 40); let c = 0; for (const passo of [['s', 'Rúbia, bloqueia sexta à tarde'], CONFIRMA, ['s', 'sim', 20], ['a', 'Pronto, bloqueado.', 8], ...p.slice(40, 80), ['s', 'Rúbia, quem vem amanhã?']]) { q.push(passo); if (passo[0] === 's' && conversa(q)) c++; } ok(c === 3, 'no mesmo dia, 2 chamadas e um "sim": 3 perguntas (foram ' + c + ')'); }
// O histórico que vai à IA: só o que foi com ele.
{ const r = conversa([['s', 'Doutora, segredo da conversa'], PEDE, CONFIRMA, ['s', 'sim', 20], ['a', 'Pronto.', 5], ['s', 'Outra conversa particular'], ['s', 'Rúbia, e sábado?']]);
  ok(r.corpo.mensagem === 'e sábado?', 'a mensagem vai sem o nome'); ok(JSON.stringify(r.corpo.historico.map(h => h.de)) === '["dono","assistente","dono","assistente"]' && !/segredo|particular/.test(JSON.stringify(r.corpo)), 'o histórico só com o que foi com o assistente'); }
console.log(falhas ? `::error::${falhas} de ${n} conferências falharam.` : `✓ O assistente chamado pelo nome: ${n} conferências.`);
process.exit(falhas ? 1 : 0);
