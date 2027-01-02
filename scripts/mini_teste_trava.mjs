// A trava do mini teste do site (o "Ler resposta" do workflow 40, DEC-439): a frase da IA que afirma uma integração que a
// RXSync não tem, ou a API oficial do WhatsApp, sai, e entra o texto aprovado pelo Jean. Roda o código do nó de verdade
// contra a lista de casos abaixo (só frases inventadas), sem banco nem rede. O verificar.mjs chama o mesmo em todo PR.
// Uso: node scripts/mini_teste_trava.mjs
// E a lista de urgência (DEC-475, o "Montar conversa"): os casos do scripts/urgencia_casos.json, o mesmo arquivo do rxsync.
import crypto from 'node:crypto'; import fs from 'node:fs'; import { pathToFileURL } from 'node:url';

const API = 'A conexão é por QR Code, como no WhatsApp Web, e as conversas continuam no celular da clínica. Não é pela API oficial do WhatsApp.';
const ICLINIC = 'A RXSync não sincroniza com o iClinic, mas a agenda da clínica pode ser trazida para a agenda da RXSync, com ajuda da equipe. Para quem não quer trocar, ela envia ao paciente o link do agendamento online de vocês.';
const CONTROLE = ['Hoje a gente não sincroniza com o ControleODONTO', 'Mas dá pra trazer a sua agenda de lá pra agenda da RXSync, e a nossa equipe te ajuda nisso', 'Aí a assistente marca, remarca e desmarca direto por ali. Quer que eu te explique como funciona?'].join('\n');
const OUTRO = ICLINIC.replace('o iClinic', 'outro sistema'), RESERVIO = 'Só o Reservio conecta direto com a assistente.';
// [o que o visitante escreveu, a frase da IA, o texto que entra no lugar dela (vazio: a frase fica como está)]
export const CASOS = [
  // as que saem
  ['Vocês têm integração com o iClinic?', 'Sim, a integração com o iClinic lê os horários livres e grava o agendamento em tempo real.', ICLINIC],
  ['E o iClinic?', 'Ela marca direto no iClinic.', ICLINIC],
  ['E o iClinic?', 'Funciona com o iClinic normalmente.', ICLINIC],
  ['oi', 'A assistente é compatível com o Doctoralia.', OUTRO],
  ['oi', 'Ela conecta direto ao Google Agenda e ao Reservio.', `${RESERVIO} ${OUTRO}`],
  ['oi', 'Ela conecta direto ao Reservio e ao Tasy.', `${RESERVIO} ${OUTRO}`],
  ['oi', 'Ela integra com o Tasy.', OUTRO],
  ['Integra com o Tasy?', 'Sim, integra.', OUTRO],
  ['Integra com o Tasy?', 'Sim, ela marca direto no Tasy.', OUTRO],
  ['Conecta com o Feegow?', 'Sim, ela conecta direto.', OUTRO],
  ['Grava no Outlook?', 'Sim, grava em tempo real.', OUTRO],
  ['Grava no Outlook?', 'Sim, ela lê os horários livres e marca sozinha.', OUTRO],
  ['oi', 'A RXSync não só integra como grava no iClinic.', ICLINIC],
  ['oi', 'Não se preocupe, ela sincroniza com o Google Calendar.', OUTRO],
  ['oi', 'Ela não grava no iClinic, mas grava no Feegow.', ICLINIC],
  ['É oficial?', 'Sim, a conexão é oficial da Meta.', API],
  ['É oficial?', 'Usamos a API oficial do WhatsApp.', API],
  ['É oficial?', 'Sim, somos parceiros oficiais do WhatsApp.', API],
  ['É oficial?', 'É a integração oficial.', API],
  ['oi', 'Agendamos direto na agenda do Feegow.', OUTRO],
  ['Tem integração?', 'Temos integração com vários sistemas.', OUTRO],
  ['oi', 'Ela se integra ao seu prontuário.', OUTRO],
  ['Vocês sincronizam com o ControleODONTO?', 'Sim, sincroniza.', CONTROLE],
  ['oi', 'Ela grava direto no Controle Odonto.', CONTROLE],
  // as que ficam
  ['Vocês sincronizam com o ControleODONTO?', CONTROLE, ''],
  ['Me manda pelo Outlook?', 'Sua consulta foi gravada na agenda para segunda, às 10h.', ''],
  ['Uso o Google Agenda, quero marcar', 'Marquei a sua consulta para segunda, às 10h, com a Dra. Ana Souza.', ''],
  ['Achei vocês no Doctoralia', 'Que bom! A consulta fica marcada na agenda da clínica.', ''],
  ['oi', 'Se quiser, anote o horário no seu Google Agenda.', ''],
  ['Integra com o iClinic?', ICLINIC, ''],
  ['É pela API oficial?', API, ''],
  ['Integra com o Feegow?', 'Não integra com o Feegow.', ''],
  ['Marca no iClinic?', 'Ela não marca direto no iClinic.', ''],
  ['Marca no iClinic?', 'O paciente marca pelo link do iClinic.', ''],
  ['Integra com o Tasy?', 'Só o Reservio conecta direto.', ''],
  ['Integra com o Reservio?', 'Sim, a RXSync conecta direto com o Reservio.', ''],
  ['Integra com o Tasy?', 'Vou confirmar com a equipe se integra com o Tasy.', ''],
  ['oi', 'Vou conectar você com a equipe.', ''],
  ['oi', 'O acompanhamento é integrado com a nutricionista.', ''],
  ['oi', 'A assistente fica conectada ao WhatsApp da clínica.', ''],
  ['oi', 'Atendemos medicina integrativa às segundas.', ''],
  ['oi', 'Funciona de segunda a sexta, das 8h às 18h.', ''],
  ['oi', 'O recibo é o documento oficial para o reembolso.', ''],
  ['oi', 'A conexão não é oficial da Meta.', '']];

export function conferir() {
  const w = JSON.parse(fs.readFileSync('n8n/40 - Site - Mini teste.json', 'utf8'));
  const codigo = w.nodes.find(n => n.name === 'Ler resposta').parameters.jsCode, no = new Function('$', '$json', codigo), erros = [];
  const FIM = 'Qual horário você prefere?';
  for (const [mensagem, frase, certo] of CASOS) {
    const ctx = { mensagem, sessao: { id: 'x', config: {}, agenda: {}, profissionais: [] } };
    const resposta = { stop_reason: 'end_turn', content: [{ type: 'text', text: JSON.stringify({ resposta: `${frase} ${FIM}`, especialidade: null, agendar: null }) }] };
    const saiu = no(() => ({ first: () => ({ json: ctx }) }), resposta)[0].json.texto, espera = `${certo || frase} ${FIM}`;
    if (saiu !== espera) erros.push(`a trava do mini teste (40, "Ler resposta"): à pergunta "${mensagem}", a frase "${frase}" devia dar "${espera}" e deu "${saiu}"`);
  }
  const conversa = w.nodes.find(n => n.name === 'Montar conversa').parameters.jsCode, trecho = (conversa.match(/\/\/ URGÊNCIA: início[\s\S]*?\/\/ URGÊNCIA: fim\./) || [''])[0];
  const casos = JSON.parse(fs.readFileSync('scripts/urgencia_casos.json', 'utf8')), urgente = new Function(`${trecho}\nreturn typeof ehUrgente === 'function' ? ehUrgente : () => null;`)();
  const resumo = crypto.createHash('sha256').update(trecho.split('\n').map(l => l.trim()).join('\n')).digest('hex');
  if (resumo !== casos.resumo) erros.push(`a lista de urgência do 40 mudou: ponha o mesmo trecho no index.html do rxsync-website e o resumo ${resumo} no urgencia_casos.json dos dois`);
  for (const f of casos.urgente) if (urgente(f) !== true) erros.push(`a lista de urgência do 40 não reconhece "${f}"`);
  for (const f of casos.comum) if (urgente(f) !== false) erros.push(`a lista de urgência do 40 toma "${f}" por urgência`);
  return erros;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const e = conferir(); e.forEach(x => console.log('✗ ' + x));
  console.log(e.length ? `${e.length} de ${CASOS.length} casos falharam.` : `A trava do mini teste: ${CASOS.length} casos certos, e a lista de urgência.`); process.exit(e.length ? 1 : 0);
}
