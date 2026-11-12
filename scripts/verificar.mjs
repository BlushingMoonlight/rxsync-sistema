// Conferência que roda em todo pull request: JSON válido, nomes únicos, ligações entre nós e nomes dos SQL.
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process';
import { nomesChamados } from './n8n_api.mjs';
let erros = 0; const erro = m => { erros++; console.log('❌ ' + m); };
const nomes = new Map(); const lidos = [];
const AsyncFunction = (async () => {}).constructor;
// Corpo da última versão de uma função do banco (o SQL de número mais alto que a cria).
const ultimaFuncao = nome => { let t = ''; for (const x of (fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort() : []))
  for (const m of fs.readFileSync(path.join('sql', x), 'utf8').matchAll(new RegExp('REPLACE FUNCTION ' + nome + '\\([\\s\\S]*?\\$\\$([\\s\\S]*?)\\$\\$', 'g'))) t = m[1]; return t; };
// Demonstração por link (DEC-125): o aviso do Telegram leva a clínica e o DEM-N, nunca o médico nem o código; o site recebe
// só o que aparece na tela (nunca a anotação, a mensagem, o lead nem o uso).
{
  const site = ultimaFuncao('rx_demonstracao_site');
  if (site) for (const l of site.split('\n').filter(l => /v_aviso\s*:=/.test(l) || /^\s*\|\|/.test(l)))
    if (/dm\.(medico|codigo|anotacao|mensagem|lead_codigo)|p->>'texto'/.test(l)) erro(`sql: o aviso da rx_demonstracao_site cita o médico, o código ou o texto do médico (DEC-125): ${l.trim()}`);
  const pub = ultimaFuncao('rx_demonstracao_publico');
  if (pub && /anotacao|mensagem|lead_codigo|ver_hash|codigo|visitas|ultimo_acesso/.test(pub)) erro('sql: a rx_demonstracao_publico manda ao site um campo interno (só clínica, médico, especialidade, cidade, cor e escopo; DEC-125)');
}
for (const f of fs.existsSync('n8n') ? fs.readdirSync('n8n').filter(x => x.endsWith('.json')) : []) {
  let w; try { w = JSON.parse(fs.readFileSync(path.join('n8n', f), 'utf8')); } catch (e) { erro(`${f}: JSON inválido (${e.message})`); continue; }
  if (!w.name || !Array.isArray(w.nodes)) { erro(`${f}: falta name ou nodes`); continue; }
  lidos.push({ f, w });
  if (nomes.has(w.name)) erro(`"${w.name}" aparece em ${nomes.get(w.name)} e em ${f}`); nomes.set(w.name, f);
  const nos = new Set(w.nodes.map(n => n.name));
  if (nos.size !== w.nodes.length) erro(`${f}: dois nós com o mesmo nome`);
  // Toda referência $('Nó') precisa apontar para um nó que existe neste workflow.
  const textos = []; (function junta(o) { if (typeof o === 'string') textos.push(o); else if (o && typeof o === 'object') Object.values(o).forEach(junta); })(w.nodes.map(n => n.parameters));
  for (const t of textos) for (const m of t.matchAll(/\$\(\s*(['"])(.+?)\1\s*\)/g)) if (!nos.has(m[2])) erro(`${f}: referência ao nó "${m[2]}", que não existe`);
  // Recursos por clínica (DEC-063, sql/029): o que o plano libera vem SEMPRE da rx_recursos (plano + liberações).
  // Conferir o nome do plano direto num workflow ("começa com essencial/enterprise") ou o limite das informações extras
  // por nome deixaria a liberação de fora.
  const PLANO_DIRETO = [/\/\^essencial\/i\.test\(/i, /startsWith\(\s*['"]essencial['"]\s*\)/i, /I?LIKE\s+'essencial%'/i, /~\*\s*'\^essencial'/i,
    /~\*\s*'\^enterprise'/i, /\/\^enterprise\/i\.test\(/i, /startsWith\(\s*['"]enterprise['"]\s*\)/i, /Essencial\s*:\s*500/];
  for (const n of w.nodes) {
    const t = JSON.stringify(n.parameters || {});
    const p = PLANO_DIRETO.find(r => r.test(t));
    if (p) erro(`${f}: o nó "${n.name}" confere o plano pelo nome (${p}); use os recursos da rx_recursos (sql/029, DEC-063)`);
  }
  // n8n.rxsync.com.br é de um n8n antigo do Jean (DEC-052): nenhum workflow pode chamar esse servidor.
  for (const t of textos) if (/n8n\.rxsync\.com\.br/i.test(t)) { erro(`${f}: aponta para n8n.rxsync.com.br, o n8n antigo (DEC-052); use https://rxsync-n8n-e38038-187-127-49-110.sslip.io`); break; }
  // require no nó Code (DEC-108): o n8n não libera nenhum módulo (nem o 'crypto'; a publicação do #142 parou em
  // "Module 'crypto' is disallowed"). Assinaturas e resumos vão pelo Web Crypto (globalThis.crypto.subtle).
  for (const n of w.nodes)
    if (/\brequire\s*\(/.test(String(n.parameters?.jsCode || '').replace(/\/\/.*$/gm, '')))
      erro(`${f}: o nó "${n.name}" usa require; o n8n não libera módulos. Use o Web Crypto (globalThis.crypto.subtle) (DEC-108)`);
  // Tokens e códigos nunca com Math.random (#92): sorteio no banco (rx_token_28, gen_random_bytes) ou crypto.
  for (const n of w.nodes)
    for (const linha of String(n.parameters?.jsCode || '').split('\n'))
      if (/Math\.random/.test(linha.replace(/\/\/.*$/, '')) && /ALFABETO|alfabeto|caracteres|toString\(36\)/i.test(linha.replace(/\/\/.*$/, '')))
        erro(`${f}: o nó "${n.name}" sorteia token ou código com Math.random; use rx_token_28 no banco (sql/029, #92)`);
  // Todo nó Code precisa compilar: um erro de sintaxe (ex.: const repetido) faz o nó parar em toda execução.
  for (const n of w.nodes) for (const campo of ['jsCode', 'functionCode']) {
    const codigo = n.parameters?.[campo]; if (typeof codigo !== 'string') continue;
    try { new AsyncFunction(codigo); } catch (e) { erro(`${f}: o código do nó "${n.name}" não compila (${e.message})`); }
  }
  // Workflow 24: toda ação do painel tratada no "Montar consulta agenda" precisa estar na lista do "Porteiro";
  // senão o Porteiro responde "Ação inválida" antes de a ação chegar à consulta.
  if (/^24 - /.test(w.name)) {
    const cod = nome => (w.nodes.find(n => n.name === nome) || {}).parameters?.jsCode || '';
    const lista = (cod('Porteiro').match(/\[([^\]]*)\]\.includes\(acao\)/) || [])[1];
    if (!lista) erro(`${f}: não achei a lista de ações aceitas no nó "Porteiro"`);
    else {
      const aceitas = new Set([...lista.matchAll(/'([a-z_]+)'/g)].map(m => m[1]));
      const tratadas = new Set([...cod('Montar consulta agenda').matchAll(/'(agenda_[a-z_]+)'/g)].map(m => m[1]));
      for (const a of tratadas) if (!aceitas.has(a)) erro(`${f}: a ação "${a}" é tratada no "Montar consulta agenda" mas falta na lista do "Porteiro"`);
      // Aba Pacientes (sql/026): as ações do objeto ACOES do "Montar consulta de pacientes" e as paciente_ do Porteiro
      // precisam ser as mesmas (uma ação só de um lado ou é recusada no Porteiro, ou volta "acao" do banco).
      const pac = new Set([...cod('Montar consulta de pacientes').matchAll(/\b(paciente_[a-z_]+):\s*'/g)].map(m => m[1]));
      if (!pac.size) erro(`${f}: não achei as ações no nó "Montar consulta de pacientes"`);
      for (const a of pac) if (!aceitas.has(a)) erro(`${f}: a ação "${a}" é tratada no "Montar consulta de pacientes" mas falta na lista do "Porteiro"`);
      for (const a of aceitas) if (a.startsWith('paciente_') && !pac.has(a)) erro(`${f}: a ação "${a}" está no "Porteiro" mas não é tratada no "Montar consulta de pacientes"`);
    }
  }
  // Link de conexão com prazo (DEC-094, sql/040). O 23 acha a clínica pela rx_conexao_achar (que dá o prazo) e o "Achar
  // cliente" recusa o link vencido; o 23 não guarda as execuções que dão certo (passam o QR e o token). O link novo vem da
  // rx_conexao_pedir. O "reenviar o link do painel" do 24 saiu com o painel antigo (sql/100, DEC-212).
  // Só o 22 (fim do onboarding) monta o link conectar.html?t= num workflow; a Central monta no banco.
  if (/^23 - /.test(w.name)) {
    const n = nome => w.nodes.find(x => x.name === nome) || {};
    if (!/rx_conexao_achar\(\$1::text, \$2::text\)/.test(n('Ler cadastros (link)').parameters?.query || '')) erro(`${f}: o "Ler cadastros (link)" precisa achar a clínica pela rx_conexao_achar(token da conexão, sessão) (DEC-094, DEC-212)`);
    if (!/_prazo_ok/.test(n('Achar cliente').parameters?.jsCode || '')) erro(`${f}: o "Achar cliente" precisa recusar o link de conexão vencido (_prazo_ok, DEC-094)`);
    if (w.settings?.saveDataSuccessExecution !== 'none' || w.settings?.saveDataErrorExecution !== 'none') erro(`${f}: o 23 não pode guardar execuções (QR e token, DEC-094)`);
    if (/TRANSICAO/.test(n('Achar cliente').parameters?.jsCode || '')) erro(`${f}: a transição do token da conexão no "testar" acabou (PR 0.3, DEC-094)`);
  }
  if (/^24 - /.test(w.name)) {
    const n = nome => w.nodes.find(x => x.name === nome) || {};
    const prox = nome => ((w.connections[nome]?.main || [])[0] || []).map(c => c.node);
    if (w.nodes.some(x => /reenv/i.test(x.name) && !/pagamento|onboarding/i.test(x.name)) || /'reenviar'/.test(n('Porteiro').parameters?.jsCode || ''))
      erro(`${f}: o "reenviar o link do painel" saiu com o painel antigo (sql/100, DEC-212)`);
    if (!/rx_conexao_pedir\(/.test(n('Pedir link de conexão').parameters?.query || '')) erro(`${f}: o "Pedir link de conexão" precisa usar a rx_conexao_pedir (DEC-094)`);
    if (/token_conexao/.test(n('Responder abertura').parameters?.responseBody || '')) erro(`${f}: o "abrir" não devolve mais o token da conexão (PR 0.3, DEC-094)`);
  }
  // Entrada do painel com e-mail e senha (DEC-097, sql/042; DEC-212, sql/100): nenhum e-mail leva o token do painel, e os
  // workflows que o painel chama acham a clínica SÓ pela sessão do cabeçalho x-rxsync-painel (rx_painel_token(sessão)). O
  // token que vinha no endereço (?t=) não é lido em lugar nenhum: nenhum nó desses workflows lê body.token (menos o 23, em
  // que o token é o do link de conexão), chama as assinaturas antigas com o token, nem cita a chave do link de antes.
  // No 23, o código (QR) só sai pelo link de conexão antes do go-live ou pela sessão do painel ("Pode mostrar o código?").
  if (textos.some(t => /autoedicao\.html/.test(t))) erro(`${f}: nenhum workflow cita mais a página do painel antigo (saiu na DEC-213; a entrada do painel é o /painel/, com e-mail e senha)`);
  // DEC-148 (sql/062): o 13 acha a clínica pela rx_painel_cliente (a sessão ou o código de uso único do 10); o 23, pela
  // rx_conexao_achar (a sessão ou o token da conexão).
  if (/^(12|13|24|32) - /.test(w.name) && !w.nodes.some(n => /postgres$/.test(n.type) && (/rx_painel_token\(/.test(n.parameters?.query || '') || (/^13 - /.test(w.name) && /rx_painel_cliente\(/.test(n.parameters?.query || '')))))
    erro(`${f}: o painel manda a sessão no cabeçalho x-rxsync-painel; a clínica precisa vir da rx_painel_token (DEC-097; no 13, a rx_painel_cliente, DEC-148)`);
  if (/^(12|13|23|24|29|32) - /.test(w.name)) for (const n of w.nodes) {
    const t = JSON.stringify(n.parameters || {});
    if (!/^23 - /.test(w.name) && /\bbody(\s*\|\|\s*\{\})?\)?\.token\b|\bb\.token\b/.test(t)) erro(`${f}: o nó "${n.name}" lê o token do pedido (body.token); o painel só entra pela sessão (DEC-212)`);
    if (/rx_painel_token\([^()]*,|rx_painel_papel\([^()]*,|rx_painel_pode\((?:[^(),]*,){3}|rx_painel_cadastro_gravar\((?:[^(),]*,){3}|rx_painel_cliente\((?:[^(),]*,){3}|rx_conexao_achar\([^(),]*\)/.test((n.parameters?.query || '').replace(/--[^\n]*/g, '').replace(/::[a-z]+/g, '').replace(/NULLIF\(([^()]*)\)/g, 'x')))
      erro(`${f}: o nó "${n.name}" chama uma função do painel com a assinatura antiga (com o token); use a do sql/100 (DEC-212)`);
    if (/painel_link_antig[o]|senha_pedir_lin[k]|link\s+antigo/.test(t)) erro(`${f}: o nó "${n.name}" ainda cita o link de antes do painel (DEC-212)`);
  }
  if (/^23 - /.test(w.name)) {
    const prox = (nome, i) => ((w.connections[nome]?.main || [])[i] || []).map(c => c.node).join();
    if (prox('Já conectado?', 1) !== 'Pode mostrar o código?' || prox('Pode mostrar o código?', 0) !== 'Existe instância?' || !/so_conectado/.test(JSON.stringify(w.nodes.find(x => x.name === 'Pode mostrar o código?')?.parameters || {})))
      erro(`${f}: entre "Já conectado?" (não) e "Existe instância?" precisa ficar o "Pode mostrar o código?" (so_conectado: depois do go-live, o link não mostra o código, DEC-097)`);
  }
  if (/^29 - /.test(w.name)) {
    const n = nome => w.nodes.find(x => x.name === nome) || {};
    if (w.settings?.saveDataSuccessExecution !== 'none' || w.settings?.saveDataErrorExecution !== 'none' || w.settings?.saveManualExecutions !== false)
      erro(`${f}: o 29 não pode guardar execuções (senha e códigos, DEC-097)`);
    if (!/rx_painel_preparar\(/.test(n('Preparar (código)').parameters?.query || '') || !/rx_painel\(/.test(n('Executar ação').parameters?.query || '') || !/rx_painel_envio\(/.test(n('Registrar envio').parameters?.query || ''))
      erro(`${f}: o 29 só fala com o banco pelas funções fixas rx_painel_preparar, rx_painel_envio e rx_painel (sql/042)`);
    for (const [no, campo] of [['Mandar código por e-mail', 'email_codigo'], ['Mandar aviso por e-mail', 'email_aviso']]) {
      const corpo = String(n(no).parameters?.jsonBody || '');
      if (!corpo.includes(`to: [$json.r.${campo}.para]`) || /\$\('Porteiro'\)|\.body\b|dados/.test(corpo)) erro(`${f}: o "${no}" só pode mandar para $json.r.${campo}.para (o e-mail que está no banco, DEC-097)`);
    }
    if (/email_codigo|email_aviso|codigo/.test((n('Juntar resposta').parameters?.jsCode || '').replace(/\/\/[^\n]*/g, '').replace(/'Mandar aviso por e-mail'/g, '')))
      erro(`${f}: o código e os e-mails não podem passar pelo "Juntar resposta" (só a resposta e o aviso do Telegram)`);
    const cod = n('Porteiro').parameters?.jsCode || '';
    if (!/k\.startsWith\('_'\)\) delete dados\[k\]/.test(cod)) erro(`${f}: o Porteiro precisa apagar as chaves de "dados" que começam com "_" (só o 29 põe o navegador do aceite)`);
    const lista = nome => ((cod.match(new RegExp('const ' + nome + ' = \\[([^\\]]*)\\]')) || [])[1] || '').match(/'[a-z_]+'/g) || [];
    const sql = ['rx_painel_preparar', 'rx_painel', 'rx_painel_tour', 'rx_painel_push'].map(ultimaFuncao).join('\n');
    for (const a of [...lista('MANDA_CODIGO'), ...lista('DIRETAS')]) if (!sql.includes(a)) erro(`${f}: a ação ${a} do Porteiro não é tratada pela rx_painel_preparar, pela rx_painel, pela rx_painel_tour (sql/081) nem pela rx_painel_push (sql/082)`);
    if (!lista('MANDA_CODIGO').length || !lista('DIRETAS').length) erro(`${f}: o Porteiro do 29 precisa das listas MANDA_CODIGO e DIRETAS`);
  }
  // Equipe no painel (DEC-115, sql/051): toda ação do painel nos workflows 12, 23, 24, 29 (com sessão) e 32 está na lista
  // fechada rx_painel_acao_nivel ("todos" ou "dono"), e o workflow pergunta ao banco (rx_painel_pode) antes de fazer. No 24,
  // o cadastro só é gravado pela rx_painel_cadastro_gravar (que recusa de novo). Vale para todos os planos (DEC-063).
  {
    const ACOES_PAINEL = { '12': ['Validar pedido', 'integracao_'], '23': ['Porteiro', 'conexao_'], '24': ['Porteiro', ''], '32': ['Validar pedido (painel)', 'asaas_'] };
    const num = (w.name.match(/^(\d\d) - /) || [])[1];
    const nivel = ultimaFuncao('rx_painel_acao_nivel');
    const [todos, dono] = [...nivel.matchAll(/ARRAY\[([\s\S]*?)\]\)/g)].map(m => new Set([...m[1].replace(/--[^\n]*/g, '').matchAll(/'([a-z_]+)'/g)].map(x => x[1])));
    const classificar = (acoes, onde) => {
      if (!todos || !dono) { erro('rx_painel_acao_nivel: não achei as listas "todos" e "dono" (sql/051)'); return; }
      for (const a of acoes) {
        if (!todos.has(a) && !dono.has(a)) erro(`${f}: a ação "${a}" (${onde}) não está na lista rx_painel_acao_nivel ("todos" ou "dono", DEC-115)`);
        if (todos.has(a) && dono.has(a)) erro(`rx_painel_acao_nivel: a ação "${a}" está nas duas listas`);
      }
    };
    if (ACOES_PAINEL[num]) {
      const [no, prefixo] = ACOES_PAINEL[num];
      const cod = (w.nodes.find(x => x.name === no) || {}).parameters?.jsCode || '';
      const m = cod.match(/if \(!\[([^\]]*)\]\.includes\(acao\)\)/);
      if (!m) erro(`${f}: não achei a lista de ações do painel no nó "${no}"`);
      else classificar([...m[1].matchAll(/'([a-z_]+)'/g)].map(x => prefixo + x[1]), no);
      if (!w.nodes.some(n => /postgres$/.test(n.type) && /rx_painel_pode\(/.test(n.parameters?.query || '')))
        erro(`${f}: o painel precisa perguntar ao banco o que a equipe pode fazer (rx_painel_pode, DEC-115)`);
    }
    // #82 (DEC-140): cada ação que a API (26) repassa ao 24 (mapa PAINEL do Porteiro do 26) existe no Porteiro do 24.
    if (num === '26') {
      const l24 = lidos.find(({ w: x }) => /^24 - /.test(x.name));
      const c24 = String((l24?.w.nodes.find(x => x.name === 'Porteiro') || {}).parameters?.jsCode || '');
      const m24 = c24.match(/if \(!\[([^\]]*)\]\.includes\(acao\)\)/);
      const do24 = new Set(m24 ? [...m24[1].matchAll(/'([a-z_]+)'/g)].map(x => x[1]) : []);
      const c26 = String((w.nodes.find(x => x.name === 'Porteiro') || {}).parameters?.jsCode || '');
      const mapa = (c26.match(/const PAINEL = \{([\s\S]*?)\};/) || [])[1];
      if (!mapa) erro(`${f}: não achei o mapa PAINEL no Porteiro do 26 (#82)`);
      else for (const [, de, para] of mapa.matchAll(/([a-z_]+): '([a-z_]+)'/g))
        if (!do24.has(para)) erro(`${f}: a ação "${de}" da API vai para "${para}", que o Porteiro do 24 não aceita (#82)`);
    }
    if (num === '24') for (const n of w.nodes) if (/rx_tabela_atualizar\(/.test(n.parameters?.query || ''))
      erro(`${f}: o nó "${n.name}" grava o cadastro sem a rx_painel_cadastro_gravar (a equipe não muda o que só o dono muda, DEC-115)`);
    if (num === '29') {
      const cod = (w.nodes.find(x => x.name === 'Porteiro') || {}).parameters?.jsCode || '';
      const diretas = ((cod.match(/const DIRETAS = \[([^\]]*)\]/) || [])[1] || '').match(/'[a-z_]+'/g) || [];
      const SEM_SESSAO = ['entrar_codigo', 'senha_nova', 'retomar', 'lembranca_usada', 'sair', 'conta_exclusao_ver', 'conta_exclusao_confirmar'];
      classificar(diretas.map(x => x.slice(1, -1)).filter(a => !SEM_SESSAO.includes(a)), 'Porteiro');
    }
  }
  if (!/^22 - /.test(w.name) && textos.some(t => /conectar\.html\?t=/.test(t))) erro(`${f}: só o 22 monta o link conectar.html?t= (o link novo sai da rx_conexao_pedir ou da Central, DEC-094)`);
  // Workflow 13 (assistente de gestão): só lê pacientes. A ferramenta ver_paciente pode chamar paciente_listar e
  // paciente_ver; nenhuma outra ação de paciente (salvar, juntar, excluir, não contatar, importar) pode aparecer aqui.
  if (/^13 - /.test(w.name)) {
    const acoesPac = new Set(textos.flatMap(t => [...t.matchAll(/\bpaciente_[a-z_]+/g)].map(m => m[0])).filter(a => a !== 'paciente_id'));
    for (const a of acoesPac) if (!['paciente_listar', 'paciente_ver'].includes(a)) erro(`${f}: o assistente de gestão só pode ler pacientes, mas aparece a ação "${a}"`);
    if (!w.nodes.some(n => n.name === 'ver_paciente')) erro(`${f}: falta a ferramenta "ver_paciente"`);
  }
  // Link de pagamento (DEC-091): o link e o texto saem do banco (rx_pagamento_a_enviar), nunca do Agente IA. O nó que
  // envia só manda o texto montado no "Montar mensagem de pagamento", que só lê a lista do "Consultas para pagar".
  // Webhook do Chatwoot assinado (#91, A-01 e A-08, DEC-119, sql/052): o Webhook do 10 entrega o corpo cru e vai só para
  // a conferência da assinatura (feita no banco, rx_chatwoot_assinatura); a mensagem só segue pelo "Seguir?". O assistente
  // de gestão só abre depois de o telefone do dono ser conferido na conversa do Chatwoot ("Dono confirmado?").
  if (/^10 - /.test(w.name)) {
    const no = n => w.nodes.find(x => x.name === n) || {};
    const saem = de => ((w.connections[de] || {}).main || []).map(o => (o || []).map(c => c.node).join());
    const entram = para => Object.keys(w.connections).filter(de => ((w.connections[de] || {}).main || []).flat().filter(Boolean).some(c => c.node === para));
    if ((no('Webhook').parameters?.options || {}).rawBody !== true) erro(`${f}: o Webhook do 10 precisa da opção "Raw Body" (a assinatura do Chatwoot é sobre o corpo cru, DEC-119)`);
    if (saem('Webhook').join('|') !== 'Conferir assinatura') erro(`${f}: o Webhook do 10 só pode ir para o "Conferir assinatura" (DEC-119)`);
    if (!/\brx_chatwoot_assinatura\(/.test(no('Assinatura vale?').parameters?.query || '')) erro(`${f}: o "Assinatura vale?" precisa usar rx_chatwoot_assinatura (sql/052)`);
    if (entram('Mensagem nova do paciente?').join() !== 'Seguir?' || saem('Seguir?')[0] !== 'Mensagem nova do paciente?') erro(`${f}: a mensagem só segue pelo "Seguir?" (saída verdadeira) depois da assinatura (DEC-119)`);
    if (entram('Histórico do dono').join() !== 'É mesmo o dono?' || saem('Falar com o assistente do dono?')[0] !== 'Confirmar dono no Chatwoot') erro(`${f}: o assistente de gestão só abre depois do "Confirmar dono no Chatwoot" e do "É mesmo o dono?" (A-01, DEC-119)`);
  }
  // Pacote 2 (DEC-120 e DEC-121, sql/053): o 25 e o 31 zeram a lista do contrato ao apagar; o 31 confere a resposta do
  // Asaas ao cancelar e ao trocar o valor (sem parar a rodada); o 30 só responde ao Asaas depois de gravar.
  {
    const num = (w.name.match(/^(\d\d) - /) || [])[1];
    const no = n => w.nodes.find(x => x.name === n) || {};
    if (['25', '31'].includes(num) && !/rx_cadastro_campos_contrato\(\)/.test(no('Limpar cadastro').parameters?.query || ''))
      erro(`${f}: o "Limpar cadastro" precisa zerar a lista do contrato (rx_cadastro_campos_contrato, DEC-121)`);
    if (num === '31') {
      if (!/asaas_cancelar_falta/.test(no('Marcar cancelado').parameters?.options?.queryReplacement || '')) erro(`${f}: o "Marcar cancelado" precisa gravar o asaas_cancelar_falta quando o Asaas não cancelou (F-02, DEC-120)`);
      if (no('Atualizar valor no Asaas').onError !== 'continueRegularOutput') erro(`${f}: o "Atualizar valor no Asaas" precisa de "continuar se falhar" (F-05, DEC-120)`);
      if (!((w.connections['Ler assinatura no Asaas'] || {}).main || []).flat().some(c => c && c.node === 'Pode atualizar?')) erro(`${f}: o valor só muda depois do "Ler assinatura no Asaas" e do "Pode atualizar?" (F-01, DEC-120)`);
    }
    if (num === '30' && no('Webhook (Asaas)').parameters?.responseMode !== 'responseNode') erro(`${f}: o "Webhook (Asaas)" só responde depois de gravar (responseNode, F-04, DEC-120)`);
  }
  // Chat do painel com a sessão de quem conversa (N-02, DEC-119): todo pedido do 13 ao 24 leva o cabeçalho x-rxsync-painel
  // e só manda o token quando não há sessão (pelo WhatsApp). Assim o 24 aplica o papel da pessoa (rx_painel_pode).
  if (/^13 - /.test(w.name)) {
    for (const n of w.nodes.filter(x => /httpRequest(Tool)?$/.test(x.type) && /\/webhook\/autoedicao$/.test(x.parameters?.url || ''))) {
      const cab = ((n.parameters.headerParameters || {}).parameters || []).map(h => h.name);
      if (!cab.includes('x-rxsync-painel')) erro(`${f}: o "${n.name}" chama o 24 sem o cabeçalho x-rxsync-painel (a sessão de quem conversa, DEC-119)`);
      if (n.name !== 'Executar no painel' && !/token: \$\('Achar cliente'\)\.first\(\)\.json\.sessao \? '' :/.test(n.parameters.jsonBody || '')) erro(`${f}: o "${n.name}" só pode mandar o token quando não há sessão (DEC-119)`);
    }
  }
  if (/^10 - /.test(w.name)) {
    const no = n => w.nodes.find(x => x.name === n) || {};
    const ligados = de => ((w.connections[de] || {}).main || []).flat().filter(Boolean).map(c => c.node);
    const envia = no('Enviar link de pagamento'), monta = no('Montar mensagem de pagamento'), le = no('Consultas para pagar');
    if (!envia.name || !monta.name || !le.name) erro(`${f}: faltam os nós do link de pagamento ("Consultas para pagar", "Montar mensagem de pagamento", "Enviar link de pagamento")`);
    else {
      const corpo = (envia.parameters?.bodyParameters?.parameters || []).find(p => p.name === 'content');
      if (!corpo || corpo.value !== '={{ $json.texto }}') erro(`${f}: o "Enviar link de pagamento" só pode mandar $json.texto (montado com o que veio do banco)`);
      const entram = Object.keys(w.connections).filter(de => ligados(de).includes('Enviar link de pagamento'));
      if (entram.join() !== 'Montar mensagem de pagamento') erro(`${f}: o "Enviar link de pagamento" só pode receber do "Montar mensagem de pagamento" (recebe de: ${entram.join(', ') || 'nenhum'})`);
      if (/Agente IA|\$fromAI/.test(monta.parameters?.jsCode || '')) erro(`${f}: o "Montar mensagem de pagamento" não pode usar nada do Agente IA (DEC-091)`);
      if (!/\brx_pagamento_a_enviar\(/.test(le.parameters?.query || '')) erro(`${f}: o "Consultas para pagar" precisa usar rx_pagamento_a_enviar (sql/037)`);
      // Desde a DEC-092: Consultas para pagar → "Tem cobrança do Asaas?" → (sim) 32 → Montar; (não) Montar.
      const se = (w.connections['Tem cobrança do Asaas?'] || {}).main || [];
      if (ligados('Consultas para pagar').join() !== 'Tem cobrança do Asaas?') erro(`${f}: o "Consultas para pagar" precisa ir só para o "Tem cobrança do Asaas?"`);
      if ((se[0] || []).map(c => c.node).join() !== 'Gerar cobranças no Asaas (32)' || (se[1] || []).map(c => c.node).join() !== 'Montar mensagem de pagamento') erro(`${f}: o "Tem cobrança do Asaas?" vai ao 32 (sim) e ao "Montar mensagem de pagamento" (não)`);
      if (ligados('Gerar cobranças no Asaas (32)').join() !== 'Montar mensagem de pagamento') erro(`${f}: o "Gerar cobranças no Asaas (32)" precisa ir para o "Montar mensagem de pagamento"`);
      const entramM = Object.keys(w.connections).filter(de => ligados(de).includes('Montar mensagem de pagamento')).sort().join();
      if (entramM !== 'Gerar cobranças no Asaas (32),Tem cobrança do Asaas?') erro(`${f}: o "Montar mensagem de pagamento" só recebe do "Tem cobrança do Asaas?" e do 32 (recebe de: ${entramM})`);
    }
  }
  // Importação da agenda (DEC-093): a consulta importada sem lembrete não recebe lembrete (11); a consulta do Reservio
  // não é criada quando já existe uma com o mesmo início e telefone (12, nos dois lugares do adaptador); o 24 só passa à
  // função as colunas da lista fechada (nunca a linha inteira que veio do aparelho).
  if (/^11 - /.test(w.name) && !/NOT a\.lembrete_desligado/.test(String(w.nodes.find(n => n.name === 'Consultas a lembrar')?.parameters?.query || '')))
    erro(`${f}: o "Consultas a lembrar" precisa deixar de fora a consulta com lembrete_desligado (importada sem lembrete, DEC-093)`);
  // #82 (DEC-140): o código compartilhado do 12 (o adaptador do Reservio) é igual nos quatro nós (DEC-173: mais a "Agenda
  // do Reservio", da assistente, e o "Levar ao Reservio", do 24), até a marca do fim.
  if (/^12 - /.test(w.name)) {
    const fim = '// ================= fim do código compartilhado';
    const parte = k => { const c = String(w.nodes.find(n => n.name === k)?.parameters?.jsCode || ''); const i = c.indexOf(fim); return i < 0 ? null : c.slice(0, i); };
    const NOS12 = ['Executar ação', 'Sincronizar', 'Agenda do Reservio', 'Levar ao Reservio'];
    const partes = NOS12.map(parte);
    if (partes.some(x => x === null)) erro(`${f}: falta a marca "${fim}" em ${NOS12.filter((k, i) => partes[i] === null).map(k => '"' + k + '"').join(', ')} (#82)`);
    else if (partes.some(x => x !== partes[0])) erro(`${f}: o código compartilhado (adaptador do Reservio) mudou num nó e não nos outros; copie a mudança para ${NOS12.map(k => '"' + k + '"').join(', ')} (#82)`);
  }
  if (/^12 - /.test(w.name)) for (const k of ['Executar ação', 'Sincronizar'])
    if (!/rx_tel_chave\(e\.telefone_paciente\) = rx_tel_chave\(d\.tel\)/.test(String(w.nodes.find(n => n.name === k)?.parameters?.jsCode || '')))
      erro(`${f}: o "${k}" precisa conferir se já existe consulta com o mesmo início e telefone antes de criar a do Reservio (DEC-093)`);
  if (/^24 - /.test(w.name)) {
    const m = String(w.nodes.find(n => n.name === 'Montar consulta agenda')?.parameters?.jsCode || '');
    const bloco = (m.match(/a === 'agenda_importar'\) \{([\s\S]*?)\} else if/) || [])[1] || '';
    // Link de pagamento pedido pela equipe (DEC-099): o texto e o link vêm só do banco (rx_pagamento_equipe, sql/044),
    // nunca da página; e a marcação só acontece depois do envio, com o aceite do Chatwoot.
    const envio = String(w.nodes.find(n => n.name === 'Montar envio (equipe)')?.parameters?.jsCode || '');
    if (!envio || /\$\('(Porteiro|Webhook|Achar pelo token|Montar consulta agenda)'\)|dados/.test(envio)) erro(`${f}: o "Montar envio (equipe)" só pode usar o que veio da rx_pagamento_equipe (DEC-099)`);
    if (String(w.nodes.find(n => n.name === 'Enviar link (equipe)')?.parameters?.bodyParameters?.parameters?.[0]?.value || '') !== '={{ $json.texto }}') erro(`${f}: o "Enviar link (equipe)" manda só o texto do "Montar envio (equipe)" (DEC-099)`);
    if (!/rx_pagamento_equipe_marcar/.test(String(w.nodes.find(n => n.name === 'Marcar link enviado (equipe)')?.parameters?.query || '')) || (w.connections['Enviar link (equipe)']?.main?.[0]?.[0]?.node) !== 'Marcar link enviado (equipe)') erro(`${f}: depois do "Enviar link (equipe)" vem o "Marcar link enviado (equipe)" com a rx_pagamento_equipe_marcar (DEC-099)`);
    if (!bloco) erro(`${f}: não achei a ação agenda_importar no "Montar consulta agenda"`);
    else if (/JSON\.stringify\(d\.linhas|\.\.\.l\b|Object\.assign/.test(bloco)) erro(`${f}: a agenda_importar só pode passar as colunas da lista fechada, nunca a linha inteira (DEC-093)`);
  }
  // Asaas DA CLÍNICA (DEC-092): só o 32 fala com ele, num nó só ("Falar com o Asaas"), com a lista FECHADA de endereços
  // do ajuste A do Jean (links de pagamento, leitura de cobrança, avisos e o nome da conta; nada que mova dinheiro). O 32
  // não guarda execuções (a chave passa pelos nós), não usa as credenciais do Asaas da RXSync e confere o token do aviso
  // logo depois do webhook. Nenhum outro workflow lê a chave nem as tabelas do Asaas da clínica.
  // #83: a FAQ nunca é lida inteira (filtrar pela clínica no SQL), e o 20 e o 30 não leem o cadastro inteiro.
  for (const n of w.nodes) {
    const sq = String(n.parameters?.query || '');
    if (/FROM\s+faq\s*(ORDER\s+BY|;|$)/i.test(sq)) erro(`${f}: o nó "${n.name}" lê a FAQ inteira; filtre pela clínica no SQL (#83)`);
    if (/^(20|30) - /.test(w.name) && /FROM\s+cadastro\s*(ORDER\s+BY|;|$)/i.test(sq)) erro(`${f}: o nó "${n.name}" lê o cadastro inteiro; filtre no SQL (#83)`);
  }
  // #84: o 13 e o 23 guardam o que já fizeram no banco (estado_workflows), não na memória do workflow.
  if (/^(13|23) - /.test(w.name) && w.nodes.some(n => /\$getWorkflowStaticData/.test(String(n.parameters?.jsCode || ''))))
    erro(`${f}: guarde o estado na tabela estado_workflows (sql/046, #84), não na memória do workflow`);
  // #84 e #225 (DEC-184): sem Telegram, a falha vai à central de avisos pelo 02; quando a falha é do próprio 02, ela sai
  // por e-mail direto ("A falha não é do 02?" → "Avisar por e-mail (falha)").
  if (/^01 - /.test(w.name)) {
    if (w.connections['A falha não é do 02?']?.main?.[1]?.[0]?.node !== 'Avisar por e-mail (falha)') erro(`${f}: a falha do próprio 02 precisa sair por e-mail ("A falha não é do 02?" → "Avisar por e-mail (falha)")`);
  }
  // N-52 (DEC-148, sql/062): a IA nunca escolhe a clínica nem o código. Em nenhum workflow um $fromAI dá a clínica, o
  // código, o token ou a sessão; o 10, o 13 e o 26 não usam o token do painel (nem na linha inteira do cadastro, que vem
  // pela rx_cadastro_sem_token); o 10 → 13, as ferramentas do 13 → 24 e o 26 → 24 vão com um código de uso único pedido ao
  // banco a cada chamada; a entrada "ações" do 13 pela internet saiu, e só o próprio 13 chama a "Ferramenta do assistente".
  for (const t of textos) {
    const m = t.match(/\$fromAI\(\s*['"](cliente_id|cliente|clinica|codigo|token|token_autoedicao|sessao)['"]/);
    if (m) { erro(`${f}: a IA não pode preencher "${m[1]}" ($fromAI); a clínica e o código vêm fixos da entrada do workflow (DEC-148)`); break; }
  }
  if (textos.some(t => /webhook\/assistente-dono-acao/.test(t))) erro(`${f}: a entrada "ações" do 13 pela internet saiu (DEC-148); as ferramentas chamam a "Ferramenta do assistente"`);
  if (/^(10|13|26) - /.test(w.name)) {
    for (const n of w.nodes) {
      const t = JSON.stringify(n.parameters || {});
      if (/token_autoedicao/.test(t)) erro(`${f}: o nó "${n.name}" usa o token do painel (token_autoedicao); o 10, o 13 e o 26 usam o código de uso único (DEC-148)`);
      const q = String(n.parameters?.query || '');
      const al = (q.match(/\bFROM\s+cadastro(?:\s+(?!WHERE\b|ORDER\b|CROSS\b|JOIN\b|LIMIT\b)(\w+))?/i) || [])[1];
      if (/\bFROM\s+cadastro\b/i.test(q) && (/SELECT\s+\*/i.test(q) || (al && new RegExp(`\\b${al}\\.\\*`).test(q))) && !/rx_cadastro_sem_token\(/.test(q))
        erro(`${f}: o nó "${n.name}" lê a linha inteira do cadastro, com o token do painel; use a rx_cadastro_sem_token (DEC-148)`);
      if (/agent$/i.test(n.type) && /Pedir código|rx_painel_codigo|cliente_id/.test(t)) erro(`${f}: o prompt do "${n.name}" não pode levar a clínica nem o código (DEC-148)`);
    }
    if (/^13 - /.test(w.name) && /webhook\/autoedicao/.test(textos.join(' ')) && w.nodes.some(n => n.name !== 'Executar no painel' && /webhook\/autoedicao/.test(JSON.stringify(n.parameters || {}))))
      erro(`${f}: no 13, só o "Executar no painel" chama o 24 (com o código ou a sessão, DEC-148)`);
  }
  if (/^10 - /.test(w.name)) {
    const pc = w.nodes.find(n => n.name === 'Pedir código (assistente do dono)');
    const pg = w.nodes.find(n => n.name === 'Perguntar ao assistente do dono');
    if (!pc || !/rx_painel_codigo_criar\(\$1::text, 'dono', '13'\)/.test(pc.parameters?.query || '') || w.connections['Pedir código (assistente do dono)']?.main?.[0]?.[0]?.node !== 'Perguntar ao assistente do dono'
        || !/codigo: String\(\$json\.codigo/.test(pg?.parameters?.jsonBody || ''))
      erro(`${f}: o 10 chama o 13 com o código pedido no "Pedir código (assistente do dono)" (rx_painel_codigo_criar, dono, 13; DEC-148)`);
  }
  if (/^13 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.callerPolicy !== 'workflowsFromAList' || String(st.callerIds || '') !== w.id) erro(`${f}: só o próprio 13 pode chamar a "Ferramenta do assistente" (callerPolicy workflowsFromAList e callerIds = ${w.id}, DEC-148)`);
    if (w.nodes.some(n => n.name === 'Webhook (ações)')) erro(`${f}: a entrada "ações" pela internet saiu (DEC-148)`);
    const ferr = w.nodes.filter(n => w.connections[n.name]?.ai_tool?.[0]?.some(c => c.node === 'Agente IA (dono)'));
    for (const n of ferr) {
      const v = n.parameters?.workflowInputs?.value || {};
      const ok = /toolWorkflow$/.test(n.type) && n.parameters?.workflowId?.value === w.id
        && ['cliente_id', 'sessao', 'ip', 'nav'].every(k => v[k] === `={{ $('Achar cliente').first().json.${k} }}`)
        && /^[a-z_]+$/.test(String(v.acao || '')) && !/\$fromAI/.test(['acao', 'cliente_id', 'sessao', 'ip', 'nav', 'rodada'].map(k => v[k]).join(' '))
        // DEC-209: a rodada da conversa (a confirmação dos ajustes) também vem do "Achar cliente", nunca da IA.
        && (v.rodada === undefined ? !/_ajuste$/.test(String(v.acao || '')) : v.rodada === "={{ $('Achar cliente').first().json.rodada }}");
      if (!ok) erro(`${f}: a ferramenta "${n.name}" chama a "Ferramenta do assistente" deste workflow, com a ação fixa e a clínica e a sessão do "Achar cliente" (nunca da IA, DEC-148)`);
    }
    if (ferr.length !== 17) erro(`${f}: o assistente do dono tem 17 ferramentas (achei ${ferr.length})`);
    // DEC-209 (sql/094): os ajustes do painel só mudam pela proposta confirmada. Não há ferramenta que grave um ajuste
    // direto; a proposta e a confirmação passam pelo banco, e a confirmação recusa na mesma rodada da proposta.
    {
      const q = n => String((w.nodes.find(x => x.name === n) || {}).parameters?.query || '');
      const prox = (n, i = 0) => ((w.connections[n]?.main || [])[i] || []).map(c => c.node).join();
      if (ferr.some(n => n.name === 'alterar_informacao') || /case 'informacao'/.test(String((w.nodes.find(x => x.name === 'Validar ação') || {}).parameters?.jsCode || '')))
        erro(`${f}: a ferramenta "alterar_informacao" saiu: os ajustes mudam por ver_ajuste, propor_ajuste e confirmar_ajuste (DEC-209)`);
      for (const n of ['ver_ajuste', 'propor_ajuste', 'confirmar_ajuste']) if (!ferr.some(x => x.name === n)) erro(`${f}: falta a ferramenta "${n}" (DEC-209)`);
      if (!/rx_assistente_ajuste_propor\(/.test(q('Guardar proposta')) || !/rx_assistente_ajuste_confirmar\(\$1::text, \$2::text, \$3::text\)/.test(q('Confirmar proposta')))
        erro(`${f}: a proposta e a confirmação dos ajustes passam pelo banco ("Guardar proposta" e "Confirmar proposta", sql/094, DEC-209)`);
      if (prox('Guardar proposta') !== 'Devolver proposta' || prox('Confirmar proposta') !== 'Proposta vale?' || prox('Proposta vale?', 0) !== 'Montar gravação' || prox('Proposta vale?', 1) !== 'Devolver proposta recusada' || prox('Montar gravação') !== 'Pedir código (painel)')
        erro(`${f}: o caminho dos ajustes é "Guardar proposta" → "Devolver proposta" (nada grava) e "Confirmar proposta" → "Proposta vale?" → "Montar gravação" → "Pedir código (painel)" (DEC-209)`);
      if (!/encode\(gen_random_bytes\(12\), 'hex'\) AS _rodada/.test(q('Ler cadastros'))) erro(`${f}: a rodada da conversa vem do banco, no "Ler cadastros" (DEC-209)`);
      // A resposta só sai depois do "Conferir caminhos da resposta" (DEC-207), e o aviso não leva nada da conversa.
      if (prox('Dizer o que mudou') !== 'Conferir caminhos da resposta' || !/\$\('Conferir caminhos da resposta'\)/.test(String((w.nodes.find(x => x.name === 'Responder assistente') || {}).parameters?.responseBody || '')) || /\$\('Dizer o que mudou'\)/.test(String((w.nodes.find(x => x.name === 'Responder assistente') || {}).parameters?.responseBody || '')))
        erro(`${f}: a resposta do assistente passa pelo "Conferir caminhos da resposta" antes do "Responder assistente" (DEC-207)`);
    }
    const pc = w.nodes.find(n => n.name === 'Pedir código (painel)');
    if (!pc || !/rx_painel_codigo_criar\(\$1::text, 'dono', '24'\)/.test(pc.parameters?.query || '') || w.connections['Pedir código (painel)']?.main?.[0]?.[0]?.node !== 'Executar no painel')
      erro(`${f}: o "Executar no painel" vem depois do "Pedir código (painel)" (rx_painel_codigo_criar, dono, 24; DEC-148)`);
    const lc = (w.nodes.find(n => n.name === 'Ler cadastros') || {}).parameters?.query || '';
    if (!/rx_painel_cliente\(/.test(lc)) erro(`${f}: o "Ler cadastros" acha a clínica pela rx_painel_cliente (sessão ou código do 10; DEC-148)`);
    // A resposta da ferramenta é o último nó que roda: nenhum nó da "Ferramenta do assistente" responde a webhook, e
    // nenhum nó dela tem duas saídas que rodam juntas.
    const daFerr = new Set(); const fila = ['Ferramenta do assistente'];
    while (fila.length) { const x = fila.shift(); if (daFerr.has(x)) continue; daFerr.add(x); for (const o of w.connections[x]?.main || []) for (const c of o || []) fila.push(c.node); }
    for (const x of daFerr) {
      const nn = w.nodes.find(n => n.name === x);
      if (/respondToWebhook$/.test(nn?.type || '')) erro(`${f}: o "${x}" responde a webhook, mas está na "Ferramenta do assistente" (a resposta é o último nó, DEC-148)`);
      if ((w.connections[x]?.main || []).some(o => (o || []).length > 1)) erro(`${f}: o "${x}" (da "Ferramenta do assistente") manda para dois nós ao mesmo tempo; o último nó que roda é a resposta (DEC-148)`);
    }
  }
  // Pente fino da camada 1 (B-02): o 24 recebe do 12 o que sai do último nó que roda no "Quando chamado pelo 24" (a mesma
  // regra da "Ferramenta do assistente" do 13, DEC-148). Nenhum nó desse caminho manda para dois nós ao mesmo tempo, nem
  // responde a webhook, e o caminho termina no "Resposta ao 24".
  // Pente fino da camada 4 (T-01): a assistente dos pacientes tem a barreira clínica no texto FIXO do prompt (Termos v8,
  // cláusula 6.3, (i); Política 4.3), e não só nas restrições do nicho (tabela de produção, fora do repositório) ou da
  // clínica (que ela pode desligar em "regras de linguagem").
  if (/^10 - /.test(w.name)) {
    const sm = String(w.nodes.find(n => n.name === 'Agente IA')?.parameters?.options?.systemMessage || '');
    if (!/- Dar diagnóstico, prognóstico, prescrição, nome ou dose de remédio, orientação de tratamento ou aconselhamento clínico, ou interpretar sintomas, exames, receitas e laudos/.test(sm))
      erro(`${f}: o prompt do "Agente IA" perdeu a proibição fixa de diagnóstico, prescrição e orientação clínica (Termos, cláusula 6.3; pente fino da camada 4, T-01)`);
    // A mesma linha deixa repassar o que a clínica cadastrou (preparo, jejum, suspender remédio antes de procedimento,
    // cuidados depois), sem acrescentar: sem isso, a barreira faria a assistente recusar a FAQ da própria clínica.
    if (!/Repassar as orientações que a própria clínica cadastrou[^\n]*continua permitido: com as palavras da clínica, sem acrescentar nada/.test(sm))
      erro(`${f}: o prompt do "Agente IA" perdeu a exceção das orientações cadastradas pela clínica (repassar sem acrescentar; pente fino da camada 4, T-01)`);
  }
  if (/^12 - /.test(w.name)) {
    const doPedido = new Set(); const fila = ['Quando chamado pelo 24'];
    while (fila.length) { const x = fila.shift(); if (doPedido.has(x)) continue; doPedido.add(x); for (const o of w.connections[x]?.main || []) for (const c of o || []) fila.push(c.node); }
    for (const x of doPedido) {
      const nn = w.nodes.find(n => n.name === x);
      if (/respondToWebhook$/.test(nn?.type || '')) erro(`${f}: o "${x}" responde a webhook, mas está no caminho do "Quando chamado pelo 24" (a resposta ao 24 é o último nó)`);
      if ((w.connections[x]?.main || []).some(o => (o || []).length > 1)) erro(`${f}: o "${x}" (do caminho do "Quando chamado pelo 24") manda para dois nós ao mesmo tempo; o 24 recebe o que sai do último nó que roda, que tem de ser o "Resposta ao 24" (DEC-148)`);
      if (x !== 'Resposta ao 24' && !(w.connections[x]?.main || []).some(o => (o || []).length)) erro(`${f}: o caminho do "Quando chamado pelo 24" termina no "${x}"; tem de terminar no "Resposta ao 24" (DEC-148)`);
    }
  }
  if (/^26 - /.test(w.name)) {
    const pc = w.nodes.find(n => n.name === 'Pedir código do painel');
    const ch = w.nodes.find(n => n.name === 'Chamar o painel');
    if (!pc || !/rx_painel_codigo_criar\(\$1::text, 'api', '24'\)/.test(pc.parameters?.query || '') || !/codigo: String\(\$json\.codigo/.test(ch?.parameters?.jsonBody || '') || !/cliente_id: String\(\$\('Conferir chave'\)/.test(ch?.parameters?.jsonBody || ''))
      erro(`${f}: o 26 chama o 24 com o código do "Pedir código do painel" (rx_painel_codigo_criar, api, 24) e a clínica da chave (DEC-148)`);
  }
  if (/^24 - /.test(w.name)) {
    const lc = (w.nodes.find(n => n.name === 'Ler cadastros') || {}).parameters?.query || '';
    if (!/rx_painel_codigo_usar\(\$4::text, '24', \$5::text, \$6::text\)/.test(lc)) erro(`${f}: o "Ler cadastros" aceita o código de uso único do 13 e do 26 (rx_painel_codigo_usar, DEC-148)`);
  }
  // N-33 (DEC-149, revisão de 24/10/2026): antes de apagar contatos do Chatwoot, confere que o token é de um administrador
  // (/api/v1/profile); sem isso, nada é apagado (no 03, só conta).
  for (const [re, nome] of [[/^(25|31) - /, 'Achar contatos da clínica'], [/^03 - /, 'Ler contatos antigos']]) {
    if (!re.test(w.name)) continue;
    const cod = String((w.nodes.find(n => n.name === nome) || {}).parameters?.jsCode || '');
    if (!/\/api\/v1\/profile/.test(cod) || !/'administrator'/.test(cod) || !/if \(!adm\)/.test(cod))
      erro(`${f}: o "${nome}" confere no Chatwoot (/api/v1/profile) que o token é de um administrador antes de apagar contatos (DEC-149)`);
  }
  // DEC-150 (sql/063): quais versões dos Termos valem é o banco que diz (rx_termos_vigente). Nenhum workflow tem lista de
  // versões escrita no código; o 20 segue a regra do contrato novo (aceitas_contrato, com a v6 recusada depois da troca) e o
  // 32 a de quem já é cliente (aceitas).
  for (const n of w.nodes) if (/\[\s*['"]\d{4}-\d{2}-v\d+['"]/.test(String(n.parameters?.jsCode || ''))) erro(`${f}: o nó "${n.name}" tem uma lista de versões dos Termos escrita no código; use a rx_termos_vigente (DEC-150)`);
  if (/^20 - /.test(w.name) && !/aceitas_contrato/.test(String((w.nodes.find(n => n.name === 'Montar linha') || {}).parameters?.jsCode || '')))
    erro(`${f}: o "Montar linha" grava a versão dos Termos pela regra do contrato novo (aceitas_contrato, DEC-150)`);
  if (/^32 - /.test(w.name) && !/termos\.aceitas/.test(String((w.nodes.find(n => n.name === 'Montar pedido ao Asaas (painel)') || {}).parameters?.jsCode || '')))
    erro(`${f}: o "Montar pedido ao Asaas (painel)" confere a versão dos Termos pela regra de quem já é cliente (aceitas, DEC-150)`);
  if (/^32 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none' || st.saveManualExecutions !== false) erro(`${f}: o 32 não pode guardar execuções (a chave da clínica passa pelos nós)`);
    // Quem chama o 32: o 10 (link da IA) e, desde a DEC-099, o 24 (link pedido pela equipe). Ninguém mais.
    if (st.callerPolicy !== 'workflowsFromAList' || String(st.callerIds || '') !== 'E8eqfRbvvWH5c4Cb,StNMIaFCMLq9KHJM') erro(`${f}: o 32 só pode ser chamado pelos workflows 10 e 24 (callerPolicy workflowsFromAList e callerIds = ids do 10 e do 24)`);
    for (const n of w.nodes) {
      // Única exceção (sql/053, F-07): o aviso interno de pagamento em dobro, pelo /notificar (sem a chave nem dado do paciente).
      if (/httpRequest/i.test(n.type) && !(n.name === 'Notificar (pago em dobro)' && /\/webhook\/notificar$/.test(n.parameters?.url || '') && !/chave/.test(JSON.stringify(n.parameters))))
        erro(`${f}: o 32 não usa nó HTTP; só o "Falar com o Asaas" fala com o Asaas (e o "Notificar (pago em dobro)" avisa pelo /notificar)`);
      if (Object.values(n.credentials || {}).some(c => /asaas/i.test(String(c.name || '')))) erro(`${f}: o nó "${n.name}" usa uma credencial do Asaas da RXSync; o 32 usa só a chave da clínica`);
      const cod = String(n.parameters?.jsCode || '');
      if (n.name !== 'Falar com o Asaas' && /helpers\.httpRequest|fetch\(|asaas\.com/.test(cod)) erro(`${f}: só o "Falar com o Asaas" pode chamar o Asaas (achei no "${n.name}")`);
    }
    const falar = w.nodes.find(n => n.name === 'Falar com o Asaas');
    const cod = String(falar?.parameters?.jsCode || '');
    const lista = (cod.match(/const PERMITIDOS = \[([\s\S]*?)\n\];/) || [])[1] || '';
    const ESPERADO = ["['GET', /^\\/myAccount\\/commercialInfo\\/?$/]", "['POST', /^\\/paymentLinks$/]", "['DELETE', /^\\/paymentLinks\\/[A-Za-z0-9_-]{1,64}$/]",
      "['GET', /^\\/payments\\/pay_[A-Za-z0-9]{1,64}$/]", "['POST', /^\\/webhooks$/]", "['DELETE', /^\\/webhooks\\/[A-Za-z0-9_-]{1,64}$/]"];
    if (!falar) erro(`${f}: falta o nó "Falar com o Asaas"`);
    else if (lista.split('\n').map(l => l.trim().replace(/,$/, '')).filter(Boolean).join('|') !== ESPERADO.join('|')) erro(`${f}: a lista PERMITIDOS do "Falar com o Asaas" mudou; ela é fechada (ajuste A, DEC-092)`);
    if (/transfers|\/pix|withdraw|anticipation|bankAccount|subaccount|wallet/i.test(cod)) erro(`${f}: o "Falar com o Asaas" cita um endereço que move dinheiro`);
    if (!/PERMITIDOS\.some\(/.test(cod)) erro(`${f}: o "Falar com o Asaas" precisa conferir cada pedido na lista PERMITIDOS`);
    const ligados32 = de => ((w.connections[de] || {}).main || []).flat().filter(Boolean).map(c => c.node);
    if (ligados32('Webhook (Asaas da clínica)').join() !== 'Conferir token') erro(`${f}: o "Webhook (Asaas da clínica)" precisa ir direto para o "Conferir token"`);
    if (!/rx_pagamento_asaas_aviso\(/.test(String(w.nodes.find(n => n.name === 'Conferir token')?.parameters?.query || ''))) erro(`${f}: o "Conferir token" precisa usar rx_pagamento_asaas_aviso (sql/038)`);
  } else {
    for (const t of textos) if (/integracoes_pagamento|chave_cripto|rx_pagamento_asaas_/.test(t)) { erro(`${f}: só o workflow 32 lê o Asaas da clínica (integracoes_pagamento e rx_pagamento_asaas_*)`); break; }
    if (/^3[01] - /.test(w.name)) for (const t of textos) if (/pagamentos_consulta|pagamento_valor_padrao/.test(t)) { erro(`${f}: o 30 e o 31 são o Asaas da RXSync; não misturam com o Asaas da clínica (DEC-092)`); break; }
  }
  // Central RXSync (DEC-056, DEC-179): o nó que grava na Central ("Gravar ... (central)" ou "Resumir ... (central)")
  // precisa "continuar se falhar": gravar no banco nunca pode parar o resto do aviso (o e-mail dos urgentes, a falha).
  // Desde o PR 8 da #225 (DEC-184), não há mais Telegram antes dele.
  const centrais = w.nodes.filter(n => /^(Gravar|Resumir) .*\(central\)$/.test(n.name));
  if (centrais.length) {
    for (const n of centrais) {
      if (n.onError !== 'continueRegularOutput') erro(`${f}: o nó "${n.name}" precisa de "continuar se falhar" (onError continueRegularOutput)`);
    }
  }
  // Workflow 06 (IA da Central, sql/061, DEC-145): não guarda execuções (passam dados de clientes); só fala com a OpenAI e
  // com as funções rx_central_ia_*; o banco monta cada pedido e roda as ferramentas (a sessão nunca passa pela IA); o
  // aviso de falha (pelo 01) leva só o tipo do erro, nunca a pergunta.
  if (/^06 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none' || st.saveManualExecutions !== false)
      erro(`${f}: o 06 não pode guardar execuções (saveDataSuccessExecution e saveDataErrorExecution "none", saveManualExecutions false)`);
    for (const n of w.nodes) {
      const t = n.type.split('.').pop();
      if (['stickyNote', 'executeWorkflowTrigger', 'if', 'code'].includes(t)) continue;
      if (t === 'postgres') {
        const q = String(n.parameters?.query || '').replace(/--.*$/gm, '');
        const fns = [...q.matchAll(/\b([a-z_]+)\s*\(/g)].map(m => m[1]);
        // DEC-207 (sql/094): o "Marcar aviso do dia" só manda a origem e o número de trocas (rx_central_ia_caminho_aviso).
        const aviso = n.name === 'Marcar aviso do dia' && fns.join() === 'rx_central_ia_caminho_aviso' && n.parameters?.options?.queryReplacement === '={{ [ Number($json.caminhos_trocados) || 0 ] }}';
        if (!aviso && (!fns.length || fns.some(x => !['rx_central_ia_pegar', 'rx_central_ia_passo'].includes(x)))) erro(`${f}: o nó "${n.name}" só pode chamar rx_central_ia_pegar ou rx_central_ia_passo`);
      } else if (t === 'httpRequest' && n.name === 'Notificar (caminho inventado)') {
        // DEC-207: o aviso de caminho trocado vai ao 02 só com o número de trocas; nunca a pergunta nem a resposta.
        const corpo = JSON.stringify(n.parameters?.bodyParameters || {});
        if (!/\/webhook\/notificar$/.test(n.parameters?.url || '') || /\.r\b|texto\b(?!")|pergunta\s*\}|mensagens|pedido|\$json/.test(corpo.replace(/"name":"texto"/, '')) || !/caminhos_trocados/.test(corpo))
          erro(`${f}: o "${n.name}" só pode levar o número de trocas, nunca a pergunta nem a resposta (DEC-207)`);
      } else if (t === 'httpRequest') {
        if (n.parameters?.url !== 'https://api.openai.com/v1/chat/completions' || !['={{ $json.pedido }}', '={{ $json.r.pedido }}'].includes(n.parameters?.jsonBody))
          erro(`${f}: o nó "${n.name}" só pode mandar à OpenAI o pedido que o banco montou`);
      } else if (t === 'stopAndError') {
        const m = String(n.parameters?.errorMessage || '');
        if (!/erro_tipo/.test(m) || !/replace\(\/\[\^a-z0-9 \]\/gi, ''\)/.test(m) || /texto|mensagens|pedido|\$\('/.test(m.replace(/sem fim depois de 4 rodadas|banco sem resposta/g, '')))
          erro(`${f}: o nó "${n.name}" só pode levar o tipo do erro (erro_tipo, só letras e números), nunca a pergunta`);
      } else erro(`${f}: nó inesperado no 06 ("${n.name}", ${t})`);
    }
    for (const n of w.nodes.filter(n => n.type.endsWith('.code'))) if (/\$\('Pegar pedido'\)|messages|mensagens/.test(n.parameters?.jsCode || '') && /Montar resposta/.test(n.name))
      erro(`${f}: o nó "${n.name}" não pode reenviar a conversa ao banco (só a mensagem nova e o consumo)`);
    if (w.nodes.some(n => n.type.endsWith('.webhook'))) erro(`${f}: o 06 não tem webhook próprio (só o 04 o chama)`);
    // DEC-207: tudo o que volta à Central passa pelo "Conferir caminhos da resposta".
    const chegam = Object.keys(w.connections).filter(de => (w.connections[de].main || []).flat().filter(Boolean).some(c => c.node === 'Devolver à Central')).sort().join();
    if (chegam !== 'Avisar hoje?,Notificar (caminho inventado),Trocou caminho?' || !/\$\('Conferir caminhos da resposta'\)\.first\(\)\.json\.r/.test(String((w.nodes.find(n => n.name === 'Devolver à Central') || {}).parameters?.jsCode || '')))
      erro(`${f}: a resposta à Central passa pelo "Conferir caminhos da resposta" antes do "Devolver à Central" (DEC-207)`);
  }
  // Workflow 04 (Central): não guarda execuções e o Porteiro só aceita ações que o banco trata (sql/027 ou SQL mais novo).
  // Entrada (DEC-062): sem nó TOTP; o código vai só pelo nó "Mandar código no Telegram", com o chat fixo (o mesmo do
  // aviso de entrada, DEC-059), e nunca volta para a página.
  if (/^04 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none' || st.saveManualExecutions !== false)
      erro(`${f}: o 04 não pode guardar execuções (saveDataSuccessExecution e saveDataErrorExecution "none", saveManualExecutions false)`);
    const no = nome => w.nodes.find(n => n.name === nome) || {};
    const cod = no('Porteiro').parameters?.jsCode || '';
    const lista = nome => new Set([...((cod.match(new RegExp('const ' + nome + ' = \\[([^\\]]*)\\]')) || [])[1] || '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]));
    const mandaCodigo = lista('MANDA_CODIGO'), diretas = lista('DIRETAS');
    if (!mandaCodigo.size || !diretas.size) erro(`${f}: não achei as listas MANDA_CODIGO e DIRETAS no nó "Porteiro"`);
    const sqls = fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort().map(x => fs.readFileSync(path.join('sql', x), 'utf8'));
    const corpo = nome => { let ultimo = ''; for (const t of sqls) { const i = t.lastIndexOf(`REPLACE FUNCTION ${nome}(`); if (i >= 0) ultimo = t.slice(i, t.indexOf('$$;', t.indexOf('$$', i) + 2)); } return ultimo; };
    const disp = corpo('rx_central'), prep = corpo('rx_central_preparar');
    const tratadas = new Set([...disp.matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...disp.matchAll(/WHEN '([a-z_]+)' THEN (?:'tela_|rx_central_tela_)/g)].map(m => m[1]));
    for (const m of disp.matchAll(/p_acao IN \(([^)]*)\)/g)) for (const a of m[1].matchAll(/'([a-z_]+)'/g)) tratadas.add(a[1]);
    const preparadas = new Set([...prep.matchAll(/p_acao\s*=\s*'([a-z_]+)'/g)].map(m => m[1]));
    // IA da Central e Métricas (sql/061, DEC-145 e DEC-146): o "Executar ação" manda estas à rx_central_ia. Ela as trata;
    // o proposta_confirmar roda a ação proposta pela rx_central, com o nível dela (por isso ficam sem nível aqui).
    const viaIa = new Set([...((no('Executar ação').parameters?.query || '').match(/WHEN \$1::text IN \(([^)]*)\)/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []].map(m => m[1]));
    const tratadasIa = new Set([...corpo('rx_central_ia').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g)].map(m => m[1]));
    for (const a of viaIa) if (!tratadasIa.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_ia, mas ela não a trata`);
    // sql/082 (DEC-179 a DEC-181): avisos com texto, app autenticador e notificações vão à rx_central_extra (ela confere a
    // sessão e o nível das que mudam algo).
    const viaExtra = new Set([...((no('Executar ação').parameters?.query || '').match(/IN \(([^)]*)\)\s*THEN rx_central_extra\(/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []].map(m => m[1]));
    const tratadasExtra = new Set([...corpo('rx_central_extra').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...[...corpo('rx_central_extra').matchAll(/p_acao IN \(([^)]*)\)/g)].flatMap(m => [...m[1].matchAll(/'([a-z_]+)'/g)])].map(m => m[1]));
    for (const a of viaExtra) if (!tratadasExtra.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_extra, mas ela não a trata`);
    // sql/086 (DEC-190): excluir, marcar como teste, o e-mail do dono e a modalidade vão à rx_central_clinicas (que confere a sessão).
    const viaClinicas = new Set([...((no('Executar ação').parameters?.query || '').match(/IN \(([^)]*)\)\s*THEN rx_central_clinicas\(/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []].map(m => m[1]));
    const tratadasClinicas = new Set([...corpo('rx_central_clinicas').matchAll(/p_acao\s*=\s*'([a-z_]+)'/g), ...[...corpo('rx_central_clinicas').matchAll(/p_acao (?:NOT )?IN \(([^)]*)\)/g)].flatMap(m => [...m[1].matchAll(/'([a-z_]+)'/g)])].map(m => m[1]));
    for (const a of viaClinicas) if (!tratadasClinicas.has(a)) erro(`${f}: o "Executar ação" manda "${a}" à rx_central_clinicas, mas ela não a trata`);
    for (const a of diretas) if (!tratadas.has(a) && !(viaIa.has(a) && tratadasIa.has(a)) && !viaExtra.has(a) && !viaClinicas.has(a)) erro(`${f}: a ação "${a}" está no Porteiro, mas a função rx_central não a trata`);
    for (const a of mandaCodigo) if (!preparadas.has(a)) erro(`${f}: a ação "${a}" manda código, mas rx_central_preparar não a trata`);
    // Níveis de confirmação (DEC-066, sql/030): toda ação que muda algo tem um nível na rx_central_niveis. Só ficam sem
    // nível as telas (leitura), a entrada e a sessão.
    const niv = corpo('rx_central_niveis');
    if (niv) {
      const comNivel = new Set([...((niv.match(/'acoes',\s*'\{([\s\S]*?)\}'::jsonb/) || [])[1] || '').matchAll(/"([a-z_]+)":\s*[123]/g)].map(m => m[1]));
      const SEM_NIVEL = new Set(['estado', 'entrar_codigo', 'senha_nova', 'config', 'ligar_chave', 'sair', 'sair_todos', 'encerrar_sessao', 'inicio', 'clientes',
        // Aparelho lembrado e senha de novo no nível 3 (sql/048, DEC-109), como sair e encerrar_sessao
        'retomar', 'lembranca_usada', 'aparelho_esquecer', 'senha_reconfirmar',
        'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo', 'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
        // Marketing › Prospecção (sql/031): telas de leitura
        'prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead', 'prosp_relatorio']);
      // sql/035 em diante: as leituras da lista fixa rx_central_leituras (a mesma que o banco usa para recusar edição sem nível, DEC-085).
      for (const m of (corpo('rx_central_leituras').match(/ARRAY\[([\s\S]*?)\]/) || [])[1]?.matchAll(/'([a-z_]+)'/g) || []) SEM_NIVEL.add(m[1]);
      for (const a of diretas) if (!SEM_NIVEL.has(a) && !comNivel.has(a) && !viaIa.has(a) && !viaExtra.has(a)) erro(`${f}: a ação "${a}" muda algo, mas não tem nível de confirmação na rx_central_niveis (DEC-066)`);
      for (const a of comNivel) if (!diretas.has(a)) erro(`rx_central_niveis: a ação "${a}" tem nível, mas não está no Porteiro do 04`);
      if (!/v_nivel := rx_central_nivel\(p_acao, d\)/.test(disp)) erro('rx_central: o nível de confirmação precisa ser conferido antes das edições (DEC-066)');
    }
    // Sem Face ID (DEC-109, substitui a DEC-095): nada de passkey no 04 nem na última rx_central; a entrada lembrada vai
    // pela lembrança do aparelho (rx_central_retomar e lembranca_usada). O Porteiro continua tirando da página qualquer
    // chave que comece com "_".
    for (const n of w.nodes) if (n.type !== 'n8n-nodes-base.stickyNote' && /Conferir Face ID|_face_id|retomar_desafio|aparelho_desafio|aparelho_ativar|faceid/.test(JSON.stringify(n.parameters || {})))
      erro(`${f}: o nó "${n.name}" ainda tem o Face ID; a Central lembra o aparelho (DEC-109)`);
    if (/_face_id|rx_central_faceid|\bcentral_aparelhos\b/.test(disp)) erro('rx_central: a última versão ainda usa o Face ID (DEC-109)');
    if (!diretas.has('lembranca_usada') || !/p_acao = 'lembranca_usada'/.test(disp)) erro(`${f}: falta a ação lembranca_usada (fim da folga da lembrança, DEC-109)`);
    if (!/k\.startsWith\('_'\)\) delete dados\[k\]/.test(cod)) erro(`${f}: o Porteiro precisa apagar as chaves de "dados" que começam com "_" (nunca vêm da página)`);
    // Testar conversa (sql/041, DEC-096): o 04 chama o 52 só com o número do pedido que o banco montou; nada vai ao Telegram.
    const sim = no('Chamar simulador (52)');
    if (sim.name) {
      const alvo = sim.parameters?.workflowId || {};
      if (alvo.cachedResultName !== '52 - Marketing - Respostas e IA') erro(`${f}: o nó "Chamar simulador (52)" só pode chamar o workflow 52`);
      const montar = no('Montar pedido da simulação').parameters?.jsCode || '';
      if (!/return \[\{ json: \{ simulacao_id: [^}]*\} \}\];\s*$/.test(montar) || /\$\('Porteiro'\)|dados/.test(montar)) erro(`${f}: para o 52 só pode ir o número do pedido de simulação (simulacao_id), nada da página`);
      if (/\.telegram\b|telegram\s*:/.test(no('Depois da simulação').parameters?.jsCode || '')) erro(`${f}: a resposta de teste da IA só vai para a página, nunca para o Telegram`);
    }
    // Sem o "Sugerir melhorias" (DEC-211, sql/095): nenhum nó do 04 chama o 53, e o Porteiro não aceita mais o prosp_sugerir,
    // o aprovar e a página Buscas.
    if (w.nodes.some(n => /sugest/i.test(n.name))) erro(`${f}: o "Sugerir melhorias" saiu (DEC-211); nenhum nó de sugestão no 04`);
    for (const a of ['prosp_sugerir', 'prosp_lead_aprovar', 'prosp_leads_aprovar_todos', 'prosp_buscar_agora', 'prosp_buscas'])
      if (diretas.has(a)) erro(`${f}: a ação ${a} saiu (DEC-211) e não pode voltar ao Porteiro`);
    if (w.nodes.some(n => /\.totp$/i.test(n.type))) erro(`${f}: o 04 não usa mais nó TOTP (DEC-062)`);
    // Entrada pelo e-mail (DEC-186): o "Tem código?" leva ao "Mandar código por e-mail" (Resend), que manda só para o
    // e-mail que o banco devolveu (o de cadastro da Central, rx_central_codigo_email), nunca para um vindo da página; o
    // "Registrar envio" devolve o desafio ou cancela o código se o e-mail não saiu.
    if (w.connections['Tem código?']?.main?.[0]?.[0]?.node !== 'Mandar código por e-mail') erro(`${f}: o "Tem código?" leva ao "Mandar código por e-mail" (DEC-186)`);
    const mce = no('Mandar código por e-mail');
    if (mce.parameters?.url !== 'https://api.resend.com/emails' || mce.onError !== 'continueRegularOutput'
        || !/to: \[\$json\.r\.codigo_email\.para\]/.test(mce.parameters?.jsonBody || '') || /Porteiro|dados|\$\('Webhook/.test(mce.parameters?.jsonBody || ''))
      erro(`${f}: o "Mandar código por e-mail" manda pelo Resend só para o e-mail que o banco devolveu ($json.r.codigo_email.para), com "continuar se falhar" (DEC-186)`);
    if (w.connections['Mandar código por e-mail']?.main?.[0]?.[0]?.node !== 'Registrar envio') erro(`${f}: depois do "Mandar código por e-mail" vem o "Registrar envio" (DEC-186)`);
    if ((no('Responder').parameters?.responseBody || '') !== "={{ JSON.stringify($('Juntar resposta').first().json.resposta) }}")
      erro(`${f}: o nó "Responder" só pode devolver a resposta do "Juntar resposta"`);
    if (/codigo_telegram|codigo_email/.test(no('Juntar resposta').parameters?.jsCode || '')) erro(`${f}: o código de 6 dígitos não pode passar pelo "Juntar resposta" (iria para a página)`);
    // Números de WhatsApp da prospecção (sql/031, DEC-071): o 04 chama o 54 só com o número do pedido que o banco criou;
    // o QR volta só para a página (nunca para o Telegram).
    const chamar = no('Chamar números (54)');
    if (chamar.name) {
      const alvo = chamar.parameters?.workflowId || {};
      if (alvo.value !== 'nome:54 - Marketing - Números de WhatsApp' && alvo.cachedResultName !== '54 - Marketing - Números de WhatsApp')
        erro(`${f}: o nó "Chamar números (54)" só pode chamar o workflow 54`);
      const montar = no('Montar pedido do número').parameters?.jsCode || '';
      if (!/return \[\{ json: \{ pedido_id: [^}]*\} \}\];\s*$/.test(montar) || /\$\('Porteiro'\)|dados|instancia/.test(montar))
        erro(`${f}: para o 54 só pode ir o número do pedido (pedido_id), nada da página`);
      if (/qr/.test(no('Juntar resposta').parameters?.jsCode || '') || /telegram/.test(no('Depois do número').parameters?.jsCode || ''))
        erro(`${f}: o QR do número de prospecção só pode ir para a resposta da página, nunca para o Telegram`);
    }
    // IA da Central (sql/061, DEC-145): o 04 chama o 06 só com o número do pedido que o banco montou; a resposta volta só
    // para a página.
    const chamarIa = no('Chamar assistente (06)');
    if (chamarIa.name) {
      const alvo = chamarIa.parameters?.workflowId || {};
      if (alvo.value !== 'nome:06 - Sistema - Assistente da Central' && alvo.cachedResultName !== '06 - Sistema - Assistente da Central')
        erro(`${f}: o nó "Chamar assistente (06)" só pode chamar o workflow 06`);
      if (chamarIa.onError !== 'continueRegularOutput') erro(`${f}: o nó "Chamar assistente (06)" precisa de "continuar se falhar" (a página recebe "não respondeu")`);
      const montar = no('Montar pedido do assistente').parameters?.jsCode || '';
      if (!/return \[\{ json: \{ pedido_id: [^}]*\} \}\];\s*$/.test(montar) || /\$\('Porteiro'\)|dados|texto/.test(montar))
        erro(`${f}: para o 06 só pode ir o número do pedido (pedido_id), nada da página`);
      if (/telegram/.test(no('Depois do assistente').parameters?.jsCode || '')) erro(`${f}: a resposta do assistente só pode ir para a página, nunca para o Telegram`);
    }
    // E-mail à clínica (aba Clientes, sql/029): só para o e-mail do cadastro, montado pelo banco (nunca o da página).
    const email = no('Mandar e-mail à clínica');
    if (email.name) {
      const corpo = String(email.parameters?.jsonBody || '');
      if (!corpo.includes('to: [$json.r.email_clinica.para]') || /\$\('Porteiro'\)|\.body\b|dados/.test(corpo))
        erro(`${f}: o e-mail à clínica só pode ir para $json.r.email_clinica.para (montado no banco)`);
      if (/email_clinica/.test(no('Juntar resposta').parameters?.jsCode || '')) erro(`${f}: o e-mail (com o link) não pode passar pelo "Juntar resposta"`);
    }
  }
  // Demonstração por link (DEC-125): o 43 não guarda execuções (passa o que o médico escreveu), tudo vai por uma função fixa
  // do banco e o Telegram leva só o "avisar" que o banco montou (a clínica e o DEM-N; nunca o médico, o código nem o texto).
  if (/^43 - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none') erro(`${f}: o 43 não guarda execuções (saveDataSuccessExecution e saveDataErrorExecution "none")`);
    for (const n of w.nodes.filter(n => /\.postgres$/.test(n.type)))
      if (!/^\s*(--[^\n]*\n\s*)*SELECT rx_demonstracao_site\(\$1::jsonb, \$2::text, \$3::text\) AS r;?\s*$/.test(String(n.parameters?.query || ''))) erro(`${f}: o nó "${n.name}" só pode chamar rx_demonstracao_site($1::jsonb, $2::text, $3::text)`);
    // Banco fora do ar: a página recebe "indisponivel" na hora e o alerta sai no máximo 1 vez por hora (como no 50).
    const atender = w.nodes.find(n => n.name === 'Atender pedido');
    const erroAtender = (((w.connections || {})['Atender pedido'] || {}).main || [])[1] || [];
    if (!atender || atender.onError !== 'continueErrorOutput' || !erroAtender.some(l => l.node === 'Responder indisponível'))
      erro(`${f}: o "Atender pedido" precisa da saída de erro para o "Responder indisponível" (banco fora do ar)`);
    for (const n of w.nodes.filter(n => /\.httpRequest$/.test(n.type))) {
      const ps = n.parameters?.bodyParameters?.parameters || [];
      const texto = (ps.find(x => x.name === 'texto') || {}).value;
      if (!/\/webhook\/notificar$/.test(String(n.parameters?.url || '')) || texto !== "={{ $('Atender pedido').first().json.r.avisar }}" || ps.length !== 2)
        erro(`${f}: o nó "${n.name}" só pode mandar ao /notificar o "avisar" que o banco montou`);
    }
  }
  // Prospecção (área 50–59 "Marketing", DEC-069 e DEC-071): só o 54 usa a chave geral da Evolution (credencial "Evolution API",
  // a mesma das clínicas), com 6 ações fixas e só instâncias "prospec-"; nenhum workflow de prospecção guarda execuções
  // (passam telefone, conversa ou QR) e nenhum lê uma tabela prosp_* inteira.
  if (/^5\d - /.test(w.name)) {
    const st = w.settings || {};
    if (st.saveDataSuccessExecution !== 'none' || st.saveDataErrorExecution !== 'none') erro(`${f}: workflow de prospecção não guarda execuções (saveDataSuccessExecution e saveDataErrorExecution "none")`);
    const usaEvolution = n => n.credentials?.httpHeaderAuth && (n.credentials.httpHeaderAuth.id === '7RJK1QI2PSCAwlSg' || n.credentials.httpHeaderAuth.name === 'Evolution API');
    if (!/^54 - /.test(w.name)) for (const n of w.nodes) if (usaEvolution(n)) erro(`${f}: o nó "${n.name}" usa a credencial "Evolution API"; na prospecção, só o workflow 54 usa (DEC-071)`);
    for (const n of w.nodes) if (/SELECT\s+\*\s+FROM\s+prosp_\w+\s*(;|$)/i.test(String(n.parameters?.query || ''))) erro(`${f}: o nó "${n.name}" lê uma tabela prosp_* inteira; use uma função fixa do banco`);
    if (/^54 - /.test(w.name)) {
      if (w.nodes.some(n => /\.webhook$/.test(n.type))) erro(`${f}: o 54 não pode ter webhook (só o 04 o chama, como sub-workflow)`);
      const id04 = (() => { try { return JSON.parse(fs.readFileSync(path.join('n8n', '04 - Sistema - Central do administrador.json'), 'utf8')).id; } catch { return ''; } })();
      if (st.callerPolicy !== 'workflowsFromAList' || String(st.callerIds || '') !== id04) erro(`${f}: o 54 só pode ser chamado pelo 04 (callerPolicy workflowsFromAList e callerIds = ${id04})`);
      if (textos.some(t => /fetchInstances|instance\/fetch/i.test(t))) erro(`${f}: o 54 não pode listar instâncias da Evolution`);
      // Relógio do 54 ligado (DEC-084, substitui a parte do relógio da DEC-080): o banco decide o que ele faz. Logo depois do
      // relógio só pode vir um nó Postgres que pergunta a uma das três funções fixas (vigia, teste do token, avisos), e a
      // vigia e o teste do token só devolvem números com uma chave da prospecção ligada (rx_prosp_chaves_ligadas na última
      // versão do SQL). Assim, com prosp_busca, prosp_ia e prosp_disparo desligadas, o relógio não chama a Evolution.
      const FIXAS = /^\s*(--[^\n]*\n\s*)*SELECT \* FROM rx_prosp_(numeros_vigiar|tokens_testar|avisos_pegar)\(\);?\s*$/;
      for (const r of w.nodes.filter(n => /\.(scheduleTrigger|cron|interval)$/.test(n.type) && !n.disabled))
        for (const lista of w.connections?.[r.name]?.main || []) for (const c of lista || []) {
          const n = w.nodes.find(x => x.name === c.node);
          if (!n || !/postgres$/.test(n.type) || !FIXAS.test(String(n.parameters?.query || '')))
            erro(`${f}: depois do relógio "${r.name}" do 54 só pode vir um nó Postgres com rx_prosp_numeros_vigiar(), rx_prosp_tokens_testar() ou rx_prosp_avisos_pegar() ("${c.node}")`);
        }
      const ultimaVersao = nome => { let t = ''; for (const x of (fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort() : []))
        for (const m of fs.readFileSync(path.join('sql', x), 'utf8').matchAll(new RegExp('FUNCTION ' + nome + '\\(\\)[\\s\\S]*?\\$\\$([\\s\\S]*?)\\$\\$', 'g'))) t = m[1]; return t; };
      for (const nome of ['rx_prosp_numeros_vigiar', 'rx_prosp_tokens_testar'])
        if (!/rx_prosp_chaves_ligadas\(\)/.test(ultimaVersao(nome))) erro(`sql/: a ${nome} (última versão) precisa conferir rx_prosp_chaves_ligadas(): com as chaves desligadas, o relógio do 54 não chama a Evolution (DEC-084)`);
      const INST = "\\{\\{ \\$\\('Conferir pedido'\\)\\.first\\(\\)\\.json\\.instancia \\}\\}";
      const PERMITIDAS = [new RegExp('^=https://api\\.rxsync\\.com\\.br/instance/create$'),
        ...['instance/connect/', 'instance/connectionState/', 'instance/logout/', 'instance/delete/', 'webhook/set/'].map(c => new RegExp('^=https://api\\.rxsync\\.com\\.br/' + c.replace(/\//g, '\\/') + INST + '$')),
        /^=https:\/\/api\.rxsync\.com\.br\/instance\/connectionState\/\{\{ \$json\.instancia \}\}$/,
        /^https:\/\/rxsync-n8n-e38038-187-127-49-110\.sslip\.io\/webhook\/notificar$/];
      for (const n of w.nodes.filter(n => /httpRequest$/.test(n.type))) {
        const url = String(n.parameters?.url || '');
        if (!PERMITIDAS.some(r => r.test(url))) erro(`${f}: o nó "${n.name}" chama um endereço fora das 6 ações fixas da prospecção (${url})`);
        if (!usaEvolution(n) && !/^=https:\/\/api\.rxsync\.com\.br\/instance\/connectionState\/\{\{ \$json\.instancia \}\}$/.test(url)) erro(`${f}: o nó "${n.name}" chama a Evolution sem credencial`);
      }
      for (const nome of ['Conferir pedido', 'Separar números', 'Conferir instância (token)']) {
        const cod = w.nodes.find(n => n.name === nome)?.parameters?.jsCode || '';
        if (!cod.includes('/^prospec-[a-z0-9-]{2,30}$/.test(')) erro(`${f}: o nó "${nome}" precisa conferir o prefixo "prospec-" (/^prospec-[a-z0-9-]{2,30}$/)`);
      }
      const ACOES = (w.nodes.find(n => n.name === 'Conferir pedido')?.parameters?.jsCode || '').match(/const ACOES = \[([^\]]*)\]/);
      if (!ACOES || [...ACOES[1].matchAll(/'([a-z]+)'/g)].map(m => m[1]).join(',') !== 'criar,qr,situacao,desconectar,apagar,webhook') erro(`${f}: a lista de ações do 54 é fechada: criar, qr, situacao, desconectar, apagar, webhook`);
    }
  }
  // Padrão do nome: "NN - Área - Nome" e arquivo com o mesmo nome.
  if (!/^\d{2} - (Sistema|Atendimento|Clientes|Financeiro|Site|Marketing) - \S/.test(w.name)) erro(`${f}: nome fora do padrão "NN - Área - Nome" ("${w.name}")`);
  if (f !== w.name.replace(/[\/\\:*?"<>|]/g, '_') + '.json') erro(`${f}: o arquivo deveria se chamar "${w.name}.json"`);
  for (const [de, saidas] of Object.entries(w.connections || {})) {
    if (!nos.has(de)) erro(`${f}: ligação sai de um nó que não existe ("${de}")`);
    for (const lista of Object.values(saidas)) for (const s of lista || []) for (const c of s || []) if (!nos.has(c.node)) erro(`${f}: ligação para nó inexistente ("${c.node}")`);
  }
}
// Sub-workflow chamado por outro (nó "Executar workflow") precisa estar "active": true: o n8n recusa ligar quem chama um
// sub-workflow não publicado e quem chama fica DESLIGADO (PR #120: a Central ficou fora do ar).
for (const { f, w } of lidos) for (const nome of nomesChamados(w)) {
  const chamado = lidos.find(x => x.w.name === nome);
  if (!chamado) erro(`${f}: chama o sub-workflow "${nome}", que não existe na pasta n8n/`);
  else if (chamado.w.active !== true) erro(`${chamado.f}: é chamado como sub-workflow por "${w.name}" e precisa estar "active": true (o n8n não liga quem chama um sub-workflow desligado)`);
}
// Lição do #120 (DEC-080), para os webhooks: um workflow ligado que chama um webhook nosso (/webhook/...) precisa de um
// workflow LIGADO servindo aquele caminho; senão a chamada cai num 404 sem ninguém perceber.
{
  const servidos = new Map();
  for (const { w } of lidos) for (const n of w.nodes) if (/\.webhook$/.test(n.type) && !n.disabled && n.parameters?.path) servidos.set(n.parameters.path, w);
  for (const { f, w } of lidos) {
    if (w.active !== true) continue;
    for (const n of w.nodes.filter(n => !n.disabled)) for (const m of JSON.stringify(n.parameters || {}).matchAll(/rxsync-n8n-e38038-187-127-49-110\.sslip\.io\/webhook\/([a-z0-9-]+)/g)) {
      const dono = servidos.get(m[1]);
      if (!dono) erro(`${f}: o nó "${n.name}" chama /webhook/${m[1]}, que nenhum workflow serve`);
      else if (dono.active !== true) erro(`${f}: o nó "${n.name}" chama /webhook/${m[1]}, servido pelo "${dono.name}", que está desligado`);
    }
  }
}
// Formulário da AVX (DEC-128): a entrada do 41 só aceita o site da AVX e só vai ao Telegram (categoria avx), nunca ao banco;
// no 02, a categoria avx tem bot e reserva próprios, em HTML com o texto escapado, e não passa pela Central.
{
  const alcanca = (w, de) => { const vistos = new Set(); const fila = [de];
    while (fila.length) { const n = fila.shift(); if (vistos.has(n)) continue; vistos.add(n); for (const c of ((w.connections[n] || {}).main || []).flat().filter(Boolean)) fila.push(c.node); }
    return vistos; };
  const q41 = lidos.find(({ w }) => /^41 - /.test(w.name)), q02 = lidos.find(({ w }) => /^02 - /.test(w.name));
  if (q41) {
    const { f, w } = q41; const no = nome => w.nodes.find(n => n.name === nome);
    const wh = no('Webhook (formulário AVX)');
    if (!wh || wh.parameters?.path !== 'formulario-avx' || wh.parameters?.options?.allowedOrigins !== 'https://avxautomacao.com.br,https://www.avxautomacao.com.br')
      erro(`${f}: falta o "Webhook (formulário AVX)" (formulario-avx, só para avxautomacao.com.br; DEC-128)`);
    else {
      const caminho = alcanca(w, wh.name);
      for (const nome of caminho) if (/postgres$|executeWorkflow$/.test(no(nome)?.type || '')) erro(`${f}: o formulário da AVX chega ao nó "${nome}"; nada da AVX vai para o banco (DEC-128)`);
      if (!caminho.has('Notificar (contato AVX)')) erro(`${f}: o "Webhook (formulário AVX)" precisa chegar ao "Notificar (contato AVX)"`);
    }
    const ps = no('Notificar (contato AVX)')?.parameters?.bodyParameters?.parameters || [];
    if (!ps.some(p => p.name === 'categoria' && p.value === 'avx')) erro(`${f}: o "Notificar (contato AVX)" manda na categoria avx (bot próprio, fora da Central; DEC-128)`);
    const cod = no('Montar contato AVX')?.parameters?.jsCode || '';
    if (!cod.includes("origem !== 'avx-site-2026'") || !/b\.website/.test(cod)) erro(`${f}: o "Montar contato AVX" confere o cabeçalho x-avx-origem e o campo escondido (website)`);
  }
  if (q02) {
    const { f, w } = q02; const no = nome => w.nodes.find(n => n.name === nome);
    if (!/"avx"/.test(no('Conferir aviso')?.parameters?.jsCode || '')) erro(`${f}: a categoria avx falta no "Conferir aviso" (DEC-128)`);
    // Desde o PR 8 da #225 (DEC-184, muda a DEC-128): o aviso da AVX vai à central de avisos (assunto avx), sem Telegram.
  }
}
// #225 (DEC-184): nada mais vai ao Telegram. Nenhum workflow tem nó de Telegram.
for (const { f, w } of lidos) for (const n of w.nodes) if (/telegram/i.test(n.type)) erro(`${f}: nó de Telegram ("${n.name}"); desde a DEC-184, os avisos vão à central de avisos (02)`);
// #66 (sql/062): o endereço do Asaas da RXSync vem do banco (rx_asaas_api, pela central_config.asaas_ambiente). Nos workflows
// 24, 25, 30 e 31, todo nó Code que escreve o endereço do Asaas lê o _asaas_api; sem ele, só o sandbox (nunca a produção
// escrita no código). O 32 (o Asaas de cada clínica) escolhe pelo tipo da chave da clínica e fica de fora.
for (const { f, w } of lidos) {
  if (!['24', '25', '30', '31'].includes(w.name.slice(0, 2))) continue;
  for (const n of w.nodes.filter(n => n.type === 'n8n-nodes-base.code')) {
    const c = String(n.parameters?.jsCode || '').replace(/(^|\s)\/\/[^\n]*/g, '$1');   // sem os comentários
    if (/asaas\.com\/v3/.test(c) && !/_asaas_api/.test(c)) erro(`${f}: o "${n.name}" escreve o endereço do Asaas sem ler o _asaas_api do banco (#66, sql/062)`);
  }
}
// Telegram em HTML com o texto escapado (#179, DEC-129): sem parse_mode o nó do n8n manda em Markdown, e um _ ou * sem par
// no texto faz o Telegram recusar o aviso (no bot e no reserva). Todo nó Telegram, em qualquer workflow, escolhe HTML e
// escapa &, < e > no texto que vem de fora. E nenhum workflow guarda as execuções que dão certo (DEC-061, DEC-129 e,
// para todos, DEC-134, #98): o histórico do n8n não guarda dados pessoais; as com erro ficam, pelo prazo do servidor.
for (const { f, w } of lidos) {
  for (const n of w.nodes.filter(n => n.type === 'n8n-nodes-base.telegram')) {
    const t = String(n.parameters?.text || '');
    if (n.parameters?.additionalFields?.parse_mode !== 'HTML') erro(`${f}: o "${n.name}" manda sem parse_mode HTML (o n8n usa Markdown e um _ ou * no texto derruba o aviso; #179)`);
    if (/\{\{/.test(t) && !(t.includes(".replace(/&/g, '&amp;')") && t.includes(".replace(/</g, '&lt;')") && t.includes(".replace(/>/g, '&gt;')"))) erro(`${f}: o "${n.name}" põe texto no aviso sem escapar &, < e > (#179)`);
  }
  if (w.settings?.saveDataSuccessExecution !== 'none') erro(`${f}: o ${w.name.slice(0, 2)} guarda as execuções que dão certo (saveDataSuccessExecution "none" em todos; DEC-134, #98)`);
  // N-54 (#94): workflow que decifra a chave de uma integração (chave_integracao, como o token do Reservio no 12) não
  // guarda nem as execuções com erro: elas ficariam no n8n com a chave em claro.
  if (JSON.stringify(w.nodes).includes('chave_integracao') && (w.settings?.saveDataErrorExecution !== 'none' || w.settings?.saveManualExecutions !== false))
    erro(`${f}: o ${w.name.slice(0, 2)} lê a chave_integracao e não pode guardar execuções com erro nem manuais (saveDataErrorExecution "none", saveManualExecutions false; #94)`);
}
// Motor da prospecção (sql/032, workflows 50 a 53; DEC-071 e DEC-075):
//   - o modelo da IA é o mesmo do workflow 10 (rx_prosp_modelo_ia na última versão do SQL) e nenhum nó escreve um modelo;
//   - cada workflow só usa as credenciais do seu papel (SerpAPI só no 50; OpenAI só no 52 e no 53; Postgres em todos);
//   - na Evolution, só enviar texto e conferir número, com o token da própria instância (cabeçalho apikey) e depois de um
//     nó Code que confere o prefixo "prospec-"; nunca chamam sub-workflow; webhook só no 52, que passa o segredo ao banco.
{
  const sqls = fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort() : [];
  let modeloSql = '';
  for (const x of sqls) for (const m of fs.readFileSync(path.join('sql', x), 'utf8').matchAll(/FUNCTION rx_prosp_modelo_ia\(\)[\s\S]*?SELECT '([^']+)'/g)) modeloSql = m[1];
  const w10 = lidos.find(x => /^10 - /.test(x.w.name));
  const modelos10 = w10 ? [...new Set(w10.w.nodes.filter(n => /lmChatOpenAi$/.test(n.type)).map(n => n.parameters?.model?.value || n.parameters?.model))] : [];
  const motor = lidos.filter(x => /^5[0-3] - /.test(x.w.name));
  if (motor.length && (!modeloSql || modelos10.length !== 1 || modelos10[0] !== modeloSql))
    erro(`sql/: o modelo da IA da prospecção (rx_prosp_modelo_ia = "${modeloSql}") precisa ser o mesmo do workflow 10 (${modelos10.join(', ') || 'não achei'}) (DEC-075)`);
  const CRED = { '50': ['postgres', 'serpApi'], '51': ['postgres'], '52': ['postgres', 'openAiApi'], '53': ['postgres', 'openAiApi'] };
  const PREF = '/^prospec-[a-z0-9-]{2,30}$/.test(';
  for (const { f, w } of motor) {
    const num = w.name.slice(0, 2);
    const antes = nome => Object.entries(w.connections || {}).filter(([, s]) => (s.main || []).some(l => (l || []).some(c => c.node === nome))).map(([de]) => w.nodes.find(n => n.name === de)).filter(Boolean);
    for (const n of w.nodes) {
      for (const tipo of Object.keys(n.credentials || {})) if (!CRED[num].includes(tipo)) erro(`${f}: o nó "${n.name}" usa a credencial ${tipo}; o ${num} só usa ${CRED[num].join(' e ')}`);
      if (/executeWorkflow$/.test(n.type)) erro(`${f}: o motor não chama sub-workflow ("${n.name}"); o que ele precisa vem do banco (DEC-080)`);
      if (/\.webhook$/.test(n.type) && num !== '52') erro(`${f}: só o 52 recebe webhook ("${n.name}")`);
      if (/gpt-|o\d-mini|"model"\s*:/i.test(JSON.stringify(n.parameters || {}))) erro(`${f}: o nó "${n.name}" escreve um modelo de IA; o modelo vem do banco (rx_prosp_modelo_ia, o mesmo do 10)`);
      if (!/httpRequest$/.test(n.type)) continue;
      const url = String(n.parameters?.url || '');
      if (/api\.rxsync\.com\.br/.test(url)) {
        if (!/^=https:\/\/api\.rxsync\.com\.br\/(message\/sendText|chat\/whatsappNumbers)\/\{\{ \$json\.instancia \}\}$/.test(url)) erro(`${f}: o nó "${n.name}" chama a Evolution fora de "enviar texto" e "conferir número" (${url})`);
        const h = (n.parameters?.headerParameters?.parameters || []);
        if (n.credentials || n.parameters?.authentication || h.length !== 1 || h[0].name !== 'apikey' || h[0].value !== '={{ $json.token }}')
          erro(`${f}: o nó "${n.name}" precisa enviar só com o token da própria instância (cabeçalho apikey = {{ $json.token }}, sem credencial; DEC-071)`);
        let ok = false; const visto = new Set(); const fila = [n.name];
        while (fila.length && !ok) { const atual = fila.shift(); for (const a of antes(atual)) { if (visto.has(a.name)) continue; visto.add(a.name);
          if (/\.code$/.test(a.type) && String(a.parameters?.jsCode || '').includes(PREF)) ok = true; else fila.push(a.name); } }
        if (!ok) erro(`${f}: antes do nó "${n.name}" precisa haver um nó Code que confere o prefixo "prospec-" (${PREF}…)`);
      } else if (!/^(=?https:\/\/serpapi\.com\/search\.json\?engine=google_maps|https:\/\/api\.openai\.com\/v1\/chat\/completions$)/.test(url)) {
        erro(`${f}: o nó "${n.name}" chama um endereço fora da prospecção (${url})`);
      }
    }
    if (num === '52') {
      const wh = w.nodes.find(n => n.name === 'Webhook (WhatsApp)');
      const cod = w.nodes.filter(n => /\.code$/.test(n.type)).map(n => n.parameters?.jsCode || '').join('\n');
      if (!wh || wh.parameters?.path !== 'prospeccao-whatsapp' || !cod.includes("'x-rxsync-prospeccao'") || !w.nodes.some(n => /rx_prosp_recebida\(\$1::jsonb\)/.test(String(n.parameters?.query || ''))))
        erro(`${f}: o webhook da Evolution (/prospeccao-whatsapp) precisa passar o segredo do cabeçalho x-rxsync-prospeccao ao banco (rx_prosp_recebida), que confere antes de gravar`);
    }
  }
}
// Base de pacientes fora da prospecção (Política v10, seção 3.1; DEC-083): a RXSync é operadora desses dados e não os usa
// para fim próprio. Nenhum nó dos workflows 50 a 54 e nenhuma função rx_prosp_* ou rx_central_prosp* cita uma tabela de pacientes.
{
  const PAC = /\b(pacientes|pacientes_juntados|pacientes_exclusoes|importacoes_pacientes|relacionamento_envios|clinica_ultimo_envio|agendamentos|fila_espera|respostas_preconsulta|documentos_recebidos)\b/;
  for (const { f, w } of lidos.filter(x => /^5[0-4] - /.test(x.w.name)))
    for (const n of w.nodes) { const m = JSON.stringify(n.parameters || {}).match(PAC); if (m) erro(`${f}: o nó "${n.name}" cita a tabela ${m[1]}; a prospecção não usa a base de pacientes (DEC-083)`); }
  for (const x of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)) : [])
    for (const m of fs.readFileSync(path.join('sql', x), 'utf8').matchAll(/FUNCTION (rx_(?:central_)?prosp\w*)\([\s\S]*?\$\$([\s\S]*?)\$\$/g)) {
      const t = m[2].replace(/--[^\n]*/g, '').match(PAC);
      if (t) erro(`sql/${x}: a função ${m[1]} cita a tabela ${t[1]}; a prospecção não usa a base de pacientes (DEC-083)`);
    }
}
for (const f of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => x.endsWith('.sql')) : [])
  if (!/^\d{3}_[a-z0-9_]+\.sql$/.test(f)) erro(`sql/${f}: o nome precisa ser 001_assunto.sql (minúsculas, sem acento)`);
// Aviso do mapa (DEC-008, #88): num pull request, workflow ou SQL que mudou sem a página do mapa correspondente.
// Só avisa (amarelo no PR); não conta como problema. Fora de PR (publicação na main, uso local) não roda.
const MAPA = [[/^0[45] /, ['central.md']], [/^0\d /, ['sistema.md']], [/^1\d /, ['atendimento.md']], [/^24 /, ['clientes.md', 'painel.md']],
  [/^2\d /, ['clientes.md']], [/^3\d /, ['financeiro.md']], [/^4\d /, ['site.md']], [/^5\d /, ['marketing.md']]];
const base = process.env.GITHUB_BASE_REF;
if (base) {
  let mudou = [];
  try { mudou = execFileSync('git', ['diff', '--name-only', `origin/${base}...HEAD`], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).split('\n').filter(Boolean); }
  catch (e) { console.log(`::warning title=Mapa::não consegui comparar com origin/${base}; aviso do mapa pulado.`); }
  const paginasMudadas = new Set(mudou.filter(f => f.startsWith('docs/mapa/')).map(f => f.slice('docs/mapa/'.length)));
  let avisos = 0;
  for (const f of mudou) {
    let paginas = null;
    if (f.startsWith('n8n/') && f.endsWith('.json')) paginas = (MAPA.find(([re]) => re.test(f.slice(4))) || [])[1];
    else if (/^sql\/\d{3}_[a-z0-9_]+\.sql$/.test(f)) paginas = ['banco.md'];
    if (!paginas || paginas.some(p => paginasMudadas.has(p))) continue;
    avisos++;
    console.log(`::warning title=Mapa::${f} mudou, mas ${paginas.map(p => 'docs/mapa/' + p).join(' ou ')} não. Atualize o mapa no mesmo PR (DEC-008) ou diga no PR por que não precisa.`);
  }
  if (avisos) console.log(`⚠️ ${avisos} arquivo(s) mudaram sem a página do mapa (só aviso, não bloqueia).`);
}
// Importação da agenda (DEC-093): a última versão do gatilho dos avisos (rx_aviso_agenda) ignora a consulta importada.
{
  let t = '';
  for (const x of (fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort() : []))
    for (const m of fs.readFileSync(path.join('sql', x), 'utf8').matchAll(/FUNCTION rx_aviso_agenda\(\)[\s\S]*?\$\$([\s\S]*?)\$\$/g)) t = m[1];
  if (t && !/NEW\.importacao_agenda_id IS NOT NULL THEN RETURN NULL/.test(t)) erro('sql/: a última rx_aviso_agenda precisa ignorar a consulta que entra por importação (DEC-093)');
}
// Entrada do painel (DEC-097): nenhum e-mail montado pelo banco leva o token do painel (última versão das funções que mandam e-mail).
for (const nome of ['rx_central_cliente', 'rx_painel_preparar', 'rx_painel'])
  if (/autoedicao\.html/.test(ultimaFuncao(nome))) erro(`sql/: a última ${nome} ainda cita a página do painel antigo (a entrada é o /painel/, com e-mail e senha, DEC-097 e DEC-213)`);
// O painel antigo saiu por inteiro (DEC-213, sql/101, par 2 da #268): nenhum SQL novo recria uma assinatura com o token nem
// cita a página que saiu, e os documentos de hoje (o mapa, o CLAUDE.md, o README.md e as etiquetas) não falam dela como
// coisa que existe. O endereço /webhook/autoedicao do 24 e a coluna token_autoedicao continuam (são do painel de hoje).
{
  const PAGINA = /autoedicao\.html/, ANTIGAS = /FUNCTION\s+(rx_painel_token|rx_painel_papel)\s*\([^()]*,|FUNCTION\s+(rx_painel_pode|rx_painel_cadastro_gravar|rx_painel_cliente)\s*\((?:[^(),]*,){3}|FUNCTION\s+rx_conexao_achar\s*\([^(),]*\)/i;
  for (const x of (fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x) && Number(x.slice(0, 3)) > 101).sort() : [])) {
    const t = fs.readFileSync(path.join('sql', x), 'utf8').replace(/--[^\n]*/g, '').replace(/DROP FUNCTION[^;]*;/gi, '');
    if (ANTIGAS.test(t)) erro(`sql/${x}: recria uma função do painel com a assinatura antiga, que recebia o token (saíram no sql/101, DEC-213)`);
    if (PAGINA.test(t)) erro(`sql/${x}: cita a página do painel antigo, que saiu (DEC-213); o endereço é rxsync.com.br/painel/`);
  }
  const docs = ['CLAUDE.md', 'README.md', '.github/etiquetas.json', ...(fs.existsSync('docs/mapa') ? fs.readdirSync('docs/mapa').filter(x => x.endsWith('.md')).map(x => 'docs/mapa/' + x) : [])];
  for (const d of docs) if (fs.existsSync(d) && PAGINA.test(fs.readFileSync(d, 'utf8'))) erro(`${d}: cita a página do painel antigo, que saiu (DEC-213); escreva "o painel antigo" quando for história`);
}
// Revisar conversas (DEC-098) nunca devolve o telefone. O "Sugerir melhorias" saiu (DEC-211, sql/095): a última versão não
// pode voltar a montar pedido à IA nem a usar a tabela dos pedidos.
{
  const t = ultimaFuncao('rx_central_prosp_conversas');
  if (t) {
    if (/telefone|\bjid\b/.test(t)) erro('sql/: "Revisar conversas" nunca devolve o telefone (DEC-098)');
    if (/prosp_sugest|prosp_sugerir|prosp_politica_sugestoes/.test(t)) erro('sql/: o "Sugerir melhorias" saiu (DEC-211); a rx_central_prosp_conversas não o trata mais');
  }
}
// "Ligar a campanha" (DEC-211, sql/098): nível 3 (nome e senha recente, na rx_central) e as mesmas travas do ligar_chave: o
// disparo só com a Política v10 e o balanceamento; o número só conectado. E fica fora do assistente da Central.
{
  const t = ultimaFuncao('rx_central_prosp');
  const i = t.indexOf("p_acao = 'prosp_ligar_tudo'");
  if (i < 0) erro('sql/: a última rx_central_prosp precisa tratar o prosp_ligar_tudo (DEC-211)');
  else {
    const ramo = t.slice(i, t.indexOf('ELSIF p_acao', i + 10));
    if (!/prosp_politica_v10/.test(ramo) || !/prosp_balanceamento/.test(ramo)) erro("sql/: o prosp_ligar_tudo só liga o disparo com a Política v10 e o balanceamento (DEC-072, DEC-211)");
    if (!/situacao <> 'conectado'/.test(ramo)) erro('sql/: o prosp_ligar_tudo só liga número conectado (DEC-211)');
  }
  if (!/"prosp_ligar_tudo":\s*3/.test(ultimaFuncao('rx_central_niveis'))) erro('sql/: o prosp_ligar_tudo é nível 3 na rx_central_niveis (DEC-211)');
  if (!/'prosp_ligar_tudo'/.test(ultimaFuncao('rx_central_ia_acoes')) || !/'prosp_campanha_nova'/.test(ultimaFuncao('rx_central_ia_acoes'))) erro('sql/: o prosp_ligar_tudo e o prosp_campanha_nova ficam fora do assistente da Central (rx_central_ia_acoes, DEC-211)');
}
// Agenda por médico (DEC-103): o modo médicos só liga com o botão func_medicos.
if (ultimaFuncao('rx_modo_medicos') && !/func_medicos/.test(ultimaFuncao('rx_modo_medicos'))) erro('sql/: a última rx_modo_medicos precisa exigir o botão func_medicos (DEC-103)');
// Remarcação pela IA (DEC-104): muda a mesma consulta e nunca mexe no pagamento nem no link já enviado.
{
  const t = ultimaFuncao('rx_agenda_remarcar');
  if (t && (/\b(pago_em|pago_origem|pagamento_link_enviado_em)\s*=/.test(t) || /INSERT INTO agendamentos/.test(t) || /status\s*=\s*'cancelado'/.test(t)))
    erro('sql/: a última rx_agenda_remarcar muda a mesma consulta, sem cancelar, criar outra ou mexer no pagamento (DEC-104)');
}
// Exclusões do titular ficam depois do fim do contrato (DEC-105).
if (/DELETE FROM pacientes_exclusoes/.test(ultimaFuncao('rx_clinica_apagar'))) erro('sql/: a última rx_clinica_apagar não apaga pacientes_exclusoes (DEC-105)');
// Aplicar SQL (DEC-106, #95): o 00 só chega no "Aplicar no banco" pelo "Veio da main?" (token + prova do GitHub), e a Action
// de publicação pede a prova (id-token: write).
{
  const z = lidos.find(x => /^00 - /.test(x.w.name));
  if (z) {
    // Desde o sql/060 (#144, DEC-141): "Veio da main?" (verdadeira) → "É pedido da publicação?" → "Responder à publicação"
    // (saída verdadeira) ou "Aplicar no banco" (saída falsa). Nenhum dos dois pode vir de outro lugar.
    const vem = alvo => Object.entries(z.w.connections || {}).filter(([, v]) => JSON.stringify(v).includes('"node":"' + alvo + '"')).map(([k, v]) => [k, v.main.findIndex(s => (s || []).some(c => c.node === alvo))]);
    const conf = z.w.nodes.find(n => n.name === 'Conferir origem');
    if (JSON.stringify(vem('É pedido da publicação?')) !== '[["Veio da main?",0]]' || JSON.stringify(vem('Aplicar no banco')) !== '[["É pedido da publicação?",1]]'
        || JSON.stringify(vem('Responder à publicação')) !== '[["É pedido da publicação?",0]]'
        || !conf || !/refs\/heads\/main/.test(conf.parameters.jsCode) || !/publicar\.yml/.test(conf.parameters.jsCode) || !/subtle\.verify\(/.test(conf.parameters.jsCode))
      erro(`${z.f}: o "Aplicar no banco" e o "Responder à publicação" só podem vir do "Veio da main?" (saída verdadeira), pelo "É pedido da publicação?", depois do "Conferir origem" com a assinatura do GitHub, a main e o publicar.yml (DEC-106, DEC-141)`);
  }
  const yml = fs.existsSync('.github/workflows/publicar.yml') ? fs.readFileSync('.github/workflows/publicar.yml', 'utf8') : '';
  if (yml && !/^\s*id-token:\s*write\s*$/m.test(yml)) erro('.github/workflows/publicar.yml: falta "id-token: write" (a prova do GitHub para o workflow 00, DEC-106)');
  // Ordem da publicação (revisão do #231, DEC-184 e DEC-186): o SQL vai antes dos workflows (menos o 00, que recebe o SQL) e
  // um erro no SQL para tudo. É o que faz a trava do sql/083 segurar também os workflows sem Telegram.
  if (yml) {
    const pInfra = yml.indexOf('publicar_n8n.mjs --lista /tmp/alterados.txt --infra'), pSql = yml.indexOf('aplicar_sql.mjs'), pResto = yml.indexOf('publicar_n8n.mjs --lista /tmp/alterados.txt --resto');
    if (pInfra < 0 || pSql < 0 || pResto < 0 || !(pInfra < pSql && pSql < pResto))
      erro('.github/workflows/publicar.yml: a ordem tem de ser o 00 (--infra), depois o SQL (aplicar_sql.mjs), depois os outros workflows (--resto) (DEC-184)');
    if (/continue-on-error|if:\s*\$\{\{\s*(always|failure)\(\)/.test(yml))
      erro('.github/workflows/publicar.yml: nenhum passo continua depois de um erro (um SQL que falha segura os workflows, DEC-184)');
  }
  const s083 = fs.readdirSync('sql').find(f => f.startsWith('083_'));
  if (s083 && !/FROM central_acesso WHERE id = 1 AND btrim\(usuario\)[\s\S]{0,160}RAISE EXCEPTION 'A Central precisa de um e-mail de cadastro válido antes deste PR/.test(fs.readFileSync('sql/' + s083, 'utf8')))
    erro(`sql/${s083}: falta a trava do e-mail de cadastro no começo (sem ele, a Central ficaria sem entrada, DEC-186)`);
}
// IA da agenda (DEC-122, #155): as ferramentas do 10 que acham uma consulta usam o telefone do WhatsApp (Webhook), nunca um
// telefone escrito pela IA ($fromAI); o criar e o remarcar passam pelas regras da agenda no banco (rx_agenda_regras).
{
  const dez = lidos.find(x => /^10 - /.test(x.w.name));
  if (dez) {
    const no = nome => dez.w.nodes.find(n => n.name === nome);
    for (const nome of ['cancelar_agendamento', 'remarcar_agendamento', 'confirmar_presenca']) {
      const n = no(nome);
      if (n && /\$fromAI\(\s*'telefone/.test(JSON.stringify(n.parameters))) erro(`${dez.f}: "${nome}" acha a consulta pelo telefone do WhatsApp (Webhook), nunca pelo que a IA escreveu (DEC-122)`);
    }
    if (no('criar_agendamento') && !/rx_agenda_regras\(/.test(no('criar_agendamento').parameters.query || '')) erro(`${dez.f}: o criar_agendamento passa pela rx_agenda_regras (DEC-122)`);
    if (ultimaFuncao('rx_agenda_remarcar') && fs.existsSync('sql/054_ia_agenda_regras.sql') && !/rx_agenda_regras\(/.test(ultimaFuncao('rx_agenda_remarcar'))) erro('sql/: a última rx_agenda_remarcar passa pela rx_agenda_regras (DEC-122)');
  }
}
// Regra do "parar" (DEC-123, #82): a mesma nos workflows 10 (retomada), 11 (pesquisa) e 14 (avisos), com as frases de prova.
{
  const blocos = [];
  for (const num of ['10', '11', '14']) {
    const x = lidos.find(y => y.w.name.startsWith(num + ' - '));
    if (!x) continue;
    const cod = x.w.nodes.map(n => n.parameters?.jsCode || '').find(c => c.includes('const PARAR_SO'));
    const linhas = cod ? cod.split('\n').filter(l => /^const (_txt|PARAR_SO|PARAR_FRASE|_pediuParar) =/.test(l)) : [];
    if (linhas.length !== 4) { erro(`${x.f}: falta a regra do "parar" (_txt, PARAR_SO, PARAR_FRASE e _pediuParar; DEC-123)`); continue; }
    blocos.push([x.f, linhas.join('\n')]);
  }
  if (new Set(blocos.map(b => b[1])).size > 1) erro(`a regra do "parar" é diferente em: ${blocos.map(b => b[0]).join(', ')} (tem de ser igual nos três; DEC-123)`);
  if (blocos.length) {
    const pediu = new Function(blocos[0][1] + '\nreturn _pediuParar;')();
    for (const t of ['SAIR', 'Pare', 'quero sair por favor', 'pare de me mandar mensagem', 'Não quero mais receber', 'me tire da lista'])
      if (!pediu(t)) erro(`regra do "parar": "${t}" tinha de parar (DEC-123)`);
    for (const t of ['pode marcar para sexta?', 'não quero esse horário', 'consulta para minha mãe', 'quero entrar na lista de espera', 'para quando tem horário?'])
      if (pediu(t)) erro(`regra do "parar": "${t}" não pode parar (DEC-123)`);
  }
}
// SQL novo falha rápido em vez de travar a agenda (DEC-122, decisão do Jean de 20/10/2026): do sql/054 em diante, os
// primeiros comandos são SET LOCAL lock_timeout = '5s' e SET LOCAL statement_timeout (até 5 minutos).
for (const x of fs.existsSync('sql') ? fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x) && Number(x.slice(0, 3)) >= 54) : []) {
  const cmds = fs.readFileSync(path.join('sql', x), 'utf8').split('\n').filter(l => l.trim() && !l.trim().startsWith('--'));
  const st = (cmds[1] || '').match(/^SET LOCAL statement_timeout = '(\d+)(s|min)';$/);
  if (cmds[0] !== "SET LOCAL lock_timeout = '5s';" || !st || Number(st[1]) * (st[2] === 'min' ? 60 : 1) > 300)
    erro(`sql/${x}: os dois primeiros comandos são SET LOCAL lock_timeout = '5s'; e SET LOCAL statement_timeout = '60s'; (até 5 minutos; DEC-122)`);
}
// E-mails no visual da P12 (onda 6, DEC-156, entrega 5): todo e-mail montado num workflow (o nó que abre a moldura
// <div style="font-family…">) e a moldura do banco (rx_email_moldura e rx_email_visual, sql/064) têm 600 px, fonte do
// sistema, o logo em PNG e só as cores da lista; sem fonte de fora, SVG, sombra nem degradê.
{
  const CORES_EMAIL = ['#FFFFFF', '#15191C', '#4A545A', '#E3E7E8', '#848E93', '#0A5148', '#F7F8F8', '#E7F1EF', '#17653F', '#EAF5EE',
    '#7A4A00', '#FDF4E3', '#962318', '#FCEDEB', '#B42318'];
  const conferirEmail = (onde, h) => {
    if (!h.includes('max-width:600px')) erro(`${onde}: o e-mail precisa de 600 px de largura (P12, onda 6)`);
    if (!h.includes('font-family:Arial,Helvetica,sans-serif') || /-apple-system|@import|fonts\.googleapis|<link /.test(h)) erro(`${onde}: o e-mail usa só a fonte do sistema (Arial ou Helvetica), sem fonte de fora`);
    if (!h.includes('https://rxsync.com.br/assets/email/rxsync-email.png')) erro(`${onde}: o e-mail começa com o logo em PNG (assets/email/rxsync-email.png)`);
    if (/<svg|box-shadow|gradient/i.test(h)) erro(`${onde}: e-mail sem SVG, sombra nem degradê`);
    const fora = [...new Set((h.match(/#[0-9a-fA-F]{6}\b|(?:color|background):#[0-9a-fA-F]{3}\b(?![0-9a-fA-F])/g) || []).map(c => c.replace(/^\w+:/, '').toUpperCase()))].filter(c => !CORES_EMAIL.includes(c));
    if (fora.length) erro(`${onde}: cor fora da lista da P12 no e-mail: ${fora.join(', ')}`);
  };
  for (const { f, w } of lidos)
    for (const n of w.nodes) {
      const s = JSON.stringify(n.parameters || {});
      if (s.includes('<div style=\\"font-family')) conferirEmail(`${f}: "${n.name}"`, s.replace(/\\"/g, '"'));
    }
  const moldura = ultimaFuncao('rx_email_moldura') + ultimaFuncao('rx_email_visual');
  if (!moldura) erro('sql/: falta a rx_email_moldura (a moldura dos e-mails do banco, sql/064)');
  else conferirEmail('sql/ (rx_email_moldura)', moldura.replace(/'#\(?[0-9a-fA-F|]+\)?\\M'|'font-family:-apple-system[^']*'/g, ''));   // sem as cores e a fonte velhas que ela troca
  for (const nome of ['rx_central_email', 'rx_painel_email'])
    if (!/rx_email_moldura\(/.test(ultimaFuncao(nome))) erro(`sql/: a última ${nome} precisa usar a rx_email_moldura (P12, sql/064)`);
}
// #219: todo caminho escrito ("Conta › WhatsApp da clínica") nos workflows (e-mails, respostas, avisos, as instruções das
// assistentes) e na última versão de cada função do banco é um caminho de toque que existe no painel ou na Central. A
// lista é a do rxsync (scripts/caminhos_validos.json, gravada pelo painel_alcance.mjs --gravar), copiada aqui; o
// caminhos_conferir.mjs é igual nos dois repositórios. Mudou um caminho no painel: grave a lista lá e copie para cá.
{
  const { arvoreDosCaminhos, caminhosQuebrados } = await import('./caminhos_conferir.mjs');
  const v = JSON.parse(fs.readFileSync('scripts/caminhos_validos.json', 'utf8'));
  const raiz = arvoreDosCaminhos(v.painel, v.central, v.botoes);
  const avisar = (onde, txt) => { for (const q of caminhosQuebrados(txt, raiz)) erro(`${onde}: o caminho "${q.caminho}" não existe como toque (${q.onde.startsWith('"') ? q.onde + ' não é um botão daquela tela' : '"' + q.onde + '" não está ali'}). Corrija o texto (lista: scripts/caminhos_validos.json, cópia do rxsync)`); };
  for (const f of fs.readdirSync('n8n').filter(x => x.endsWith('.json'))) avisar('n8n/' + f, JSON.parse(fs.readFileSync(path.join('n8n', f), 'utf8')).nodes.map(n => JSON.stringify(n.parameters)).join('\n').replace(/\\n/g, '\n'));
  // A última versão de cada função: do "CREATE … FUNCTION nome(" até o próximo comando no começo da linha.
  const ultimas = new Map();
  for (const x of fs.readdirSync('sql').filter(x => /^\d{3}_.*\.sql$/.test(x)).sort()) {
    const t = fs.readFileSync(path.join('sql', x), 'utf8');
    for (const m of t.matchAll(/^CREATE (?:OR REPLACE )?FUNCTION\s+(?:public\.)?(\w+)\s*\(/gim)) {
      const resto = t.slice(m.index + m[0].length), fim = resto.search(/\n(CREATE|DROP|COMMENT|ALTER|INSERT|UPDATE|DELETE|SELECT|DO|GRANT|REVOKE|WITH)\b/);
      ultimas.set(m[1], { x, corpo: fim < 0 ? resto : resto.slice(0, fim) });
    }
  }
  for (const [nome, u] of ultimas) if (u.corpo.includes('›')) avisar(`sql/${u.x} (${nome}, a versão em vigor)`, u.corpo.split('\n').filter(l => !/^\s*--/.test(l)).join('\n'));
  // Revisão completa (#219, DEC-208): os documentos atuais (o mapa, o registro da LGPD, o README e o CLAUDE.md) também
  // são conferidos. Os históricos (decisões, plano do front, planos e pentes finos) guardam os caminhos da época: cada
  // um leva a marca "caminhos-antigos: começo" no alto e fica de fora.
  const md = pasta => (fs.existsSync(pasta) ? fs.readdirSync(pasta, { recursive: true }).map(String).filter(x => x.endsWith('.md')).map(x => path.join(pasta, x)) : []);
  for (const f of [...md('docs/mapa'), ...md('docs/lgpd'), 'README.md', 'CLAUDE.md'].filter(f => fs.existsSync(f))) avisar(f, fs.readFileSync(f, 'utf8'));
  for (const f of ['docs/decisoes.md', 'docs/front/plano.md', ...md('docs/planos'), ...md('docs/pente-fino')].filter(f => fs.existsSync(f)))
    if (!fs.readFileSync(f, 'utf8').split('\n').slice(0, 12).some(l => l.includes('caminhos-antigos: começo'))) erro(`${f}: documento histórico sem a marca "caminhos-antigos: começo" no alto (os caminhos dele são os da época e não são conferidos, DEC-208)`);
  // A descrição do PR (no GitHub): os caminhos que o PR passa ao Jean também existem como toque.
  const evPr = process.env.GITHUB_EVENT_PATH && fs.existsSync(process.env.GITHUB_EVENT_PATH) ? JSON.parse(fs.readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8')).pull_request : null;
  if (evPr) avisar('descrição do PR', String(evPr.title || '') + '\n' + String(evPr.body || ''));
  // As listas das assistentes (DEC-207 e DEC-209): os lugares das instruções do 13 e da rx_central_ia_prompt (06), o nó
  // "Conferir caminhos da resposta" dos dois e os ajustes do "Validar ação" do 13 são gerados da lista dos caminhos e
  // do scripts/ajustes_assistente.json. Diferente = alguém mudou à mão ou esqueceu de gerar (node scripts/ia_listas.mjs --gravar).
  const ia = await import('./ia_listas.mjs');
  for (const d of ia.aplicar(false)) erro(`${d}. Rode: node scripts/ia_listas.mjs --gravar`);
  // Os ajustes do assistente de gestão: uma lista só (scripts/ajustes_assistente.json); o banco e o 24 batem com ela.
  {
    const aj = JSON.parse(fs.readFileSync('scripts/ajustes_assistente.json', 'utf8')), L = ia.listas();
    const igual = (a, b) => [...a].sort().join() === [...b].sort().join();
    const doSql = [...ultimaFuncao('rx_assistente_ajuste_fora').replace(/--[^\n]*/g, '').matchAll(/'([a-z_]+)'/g)].map(m => m[1]);
    if (!igual(doSql, Object.keys(aj.fora))) erro('sql/: a rx_assistente_ajuste_fora não bate com o "fora" do scripts/ajustes_assistente.json (DEC-209)');
    const acoesSql = [...(ultimaFuncao('rx_assistente_ajuste_propor').match(/ALL \(ARRAY\[([\s\S]*?)\]\)/) || ['', ''])[1].matchAll(/'([a-z_]+)'/g)].map(m => m[1]);
    if (!igual(acoesSql, ['salvar', ...L.acoesOutros])) erro('sql/: as ações da rx_assistente_ajuste_propor não batem com as do scripts/ajustes_assistente.json (DEC-209)');
    const w24 = lidos.find(({ w }) => /^24 - /.test(w.name)), cod24 = n => String((w24?.w.nodes.find(x => x.name === n) || {}).parameters?.jsCode || '');
    const lista24 = nome => { try { return JSON.parse((cod24('Validar e montar').match(new RegExp('const ' + nome + ' = (\\[[^\\]]*\\]);')) || [])[1] || '[]'); } catch { return []; } };
    if (!igual(lista24('FORA_DO_ASSISTENTE'), Object.keys(aj.fora))) erro('n8n/24: o FORA_DO_ASSISTENTE do "Validar e montar" não bate com o "fora" do scripts/ajustes_assistente.json (DEC-209)');
    for (const k of L.entra) if (!lista24('EDITAVEIS').includes(k)) erro(`n8n/24: o campo "${k}" está no catálogo do painel, mas o "Validar e montar" (EDITAVEIS) não o grava`);
    const porteiro = (cod24('Porteiro').match(/if \(!\[([^\]]*)\]\.includes\(acao\)\)/) || ['', ''])[1];
    for (const a of ['salvar', ...L.acoesOutros]) if (!porteiro.includes(`'${a}'`)) erro(`n8n/24: a ação "${a}" (ajustes do assistente) não está no Porteiro`);
    if (L.entra.length + Object.keys(aj.fora).length !== v.campos.length) erro('scripts/ajustes_assistente.json: todo campo do catálogo ou entra ou está em "fora"');
  }
}
// Método de produto (docs/front/metodo.md, regra 22, P9): as frases fortes que o CFM não deixa dizer não entram em
// nenhum texto que sai daqui (respostas, e-mails, avisos). "melhor", "garante" e "100%" ficam na lista manual: aqui eles
// aparecem com sentido legítimo (a pesquisa de satisfação, 100% da franquia, width:100%).
{
  const FORTES = /nunca erra|substitui a secret[aá]ria|sem risco de bloqueio|aprovad[oa] pelo CFM|100\s*%\s*(seguro|garantid)/i;
  const arqs = [...fs.readdirSync('n8n').filter(f => f.endsWith('.json')).map(f => path.join('n8n', f)),
    ...fs.readdirSync('sql').filter(f => /^\d{3}_.*\.sql$/.test(f) && +f.slice(0, 3) >= 64).map(f => path.join('sql', f))];
  for (const f of arqs) {
    const t = fs.readFileSync(f, 'utf8').split('\n').filter(l => !/^\s*--/.test(l)).join('\n');
    const m = t.match(FORTES);
    if (m) erro(`${f}: "${m[0]}" (linguagem do CFM, P9; método de produto, regra 22): diga o que a clínica pode fazer, sem prometer`);
  }
}
// Método de produto (docs/front/metodo.md, DEC-192): PR que muda desenho de tela, textos de tela ou e-mail (os documentos
// do front e do painel, a moldura dos e-mails) precisa da seção "Fluxo e design" preenchida. Só no GitHub (onde há a
// descrição do PR) e só avisa.
{
  const ev = process.env.GITHUB_EVENT_PATH && fs.existsSync(process.env.GITHUB_EVENT_PATH) ? JSON.parse(fs.readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8')) : null;
  if (ev && ev.pull_request) {
    const { execSync } = await import('node:child_process');
    let mudados = [];
    try { execSync(`git fetch -q --depth=200 origin ${ev.pull_request.base.ref}`, { stdio: 'ignore', timeout: 60000 });
      mudados = execSync(`git diff --name-only origin/${ev.pull_request.base.ref}...HEAD`, { stdio: ['ignore', 'pipe', 'ignore'] }).toString().split('\n').filter(Boolean); } catch { /* sem histórico */ }
    const telas = mudados.filter(f => /^docs\/front\/(?!metodo\.md)|^docs\/mapa\/(painel-novo|central-design)\.md$/.test(f)
      || (/^sql\/\d{3}_/.test(f) && /rx_email_moldura|rx_central_email\(|rx_painel_email\(/.test(fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '')));
    const secao = ((ev.pull_request.body || '').split(/^##\s+Fluxo e design\s*$/m)[1] || '').split(/^##\s/m)[0];
    if (telas.length && !(/\[x\]/i.test(secao) || /não muda (nenhuma )?tela/i.test(secao)))
      console.log(`::warning title=Método de produto::este PR muda desenho de tela, texto de tela ou e-mail (${telas.slice(0, 5).join(', ')}) e a seção "Fluxo e design" do modelo de PR não está preenchida (marque os itens ou escreva "Não muda tela").`);
  }
}
console.log(erros ? `${erros} problema(s).` : `Tudo certo (${nomes.size} workflows).`);
process.exit(erros ? 1 : 0);
