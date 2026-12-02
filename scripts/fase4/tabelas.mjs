// Fase 4 (DEC-233 e DEC-234; plano docs/planos/2026-12-01-fase4.md, seção 4.4): o que vem do banco de hoje para o banco
// rxsync novo, tabela por tabela. Quem usa: scripts/fase4.mjs (a Action "Fase 4") e scripts/fase4_teste.mjs.
// A regra: vem tudo o que está no banco de hoje (o que venceu o 03 já apagou todo dia, e o que as clínicas que saíram
// deixaram o 25 e o 31 já limparam), MENOS:
//   - a Clínica Pediátrica Tudech (CLI-903, DEC-234) e a clínica interna de teste de hoje (nasce uma nova, a da
//     montagem, DEC-233, Q-F4-6), em TODAS as tabelas;
//   - as tabelas temporárias, que nascem vazias e se enchem sozinhas (NAO_VEM);
//   - o histórico de Métricas (indicadores_dia, DEC-233, Q-F4-5).
// Toda tabela do banco de hoje precisa estar numa das listas: uma tabela nova fora delas para a cópia (o 07 avisa).

export const EXCLUIDAS = ['CLI-903'];            // além das de interna = 'SIM', lidas na hora
export const NAO_VEM = [
  'painel_sessoes', 'painel_desafios', 'painel_codigos', 'central_sessoes', 'central_desafios', 'central_ia_pedidos',
  'central_ia_propostas', 'assistente_propostas', 'pagamentos_reservas', 'avisos_saida', 'avisos_teste_recebidos',
  'central_avisos', 'central_falhas', 'central_whatsapp', 'central_github', 'mini_teste', 'avisos_internos_dia',
  'conferencias_sql', 'central_aparelhos', 'central_recuperacao', 'indicadores_dia',
  'deploy_sql',                                    // nasce da montagem, com os mesmos nomes e resumos (4.3)
];
// Sem o código da clínica: vêm inteiras (estado_workflows, sem as chaves das clínicas que não vêm).
// O pedido de demonstração não tem o código da clínica (é de quem ainda não é cliente) e só fica 180 dias (o 03 apaga).
export const INTEIRAS = ['config_segredos', 'central_acesso', 'central_config', 'precos', 'nichos', 'feriados_regras',
  'central_push', 'central_lembrancas', 'asaas_eventos_vistos', 'pedidos_demonstracao'];
// Com o código da clínica (cliente_id): tudo, menos as clínicas que não vêm.
export const DA_CLINICA = [
  'cadastro', 'aceites_documentos', 'aceites_registro', 'agendamentos', 'api_chaves', 'api_envios', 'api_uso',
  'asaas_fotos', 'atendimento_chamados', 'avisos_destinos', 'central_pedidos_asaas', 'clinica_ultimo_envio',
  'combinados_comerciais', 'conta_exclusoes', 'conversas_envios', 'documentos_recebidos', 'feriados_config',
  'fila_espera', 'funcoes_medico', 'grade_horarios', 'grade_medicos', 'importacoes_agenda', 'importacoes_pacientes',
  'integracao_pendencias', 'integracoes_agenda', 'integracoes_pagamento', 'medicos', 'pacientes', 'pacientes_exclusoes',
  'pacientes_juntados', 'pagamentos_consulta', 'painel_push', 'painel_registro', 'painel_usuarios',
  'perguntas_preconsulta', 'recursos_liberados', 'relacionamento_envios', 'respostas_preconsulta', 'tipos_consulta',
  'uso_mensagens'];

// As clínicas que não vêm, como uma lista do Postgres (a interna lida no próprio banco de hoje).
const FORA = (ex = EXCLUIDAS) => `(SELECT cliente_id FROM cadastro WHERE interna = 'SIM' AND cliente_id IS NOT NULL UNION SELECT unnest(ARRAY[${ex.map(c => `'${c.replace(/'/g, "''")}'`).join(', ')}]::text[]))`;

// O SELECT de cada tabela no banco de hoje. Só leitura; devolve uma linha com a tabela, quantas linhas vêm, quantas o
// banco tem e as linhas (que não saem do n8n: o 07 as grava no banco novo e só devolve números).
export function leituras(ex = EXCLUIDAS) {
  const ler = (t, onde) => `SELECT '${t}' AS tabela, count(*) AS vem, (SELECT count(*) FROM ${t}) AS tinha, `
    + `coalesce(json_agg(x), '[]'::json)::text AS dados FROM (SELECT * FROM ${t}${onde ? ' WHERE ' + onde : ''}) x`;
  const lista = [];
  for (const t of INTEIRAS) lista.push({ tabela: t, select: ler(t) });
  // O registro da Central guarda a clínica dentro do detalhe (detalhe->>'cliente_id'): o de quem não vem também não vem
  // (DEC-234); o resto vem (o registro de acesso de 12 meses, promessa 56 da Política).
  lista.push({ tabela: 'central_registro', select: ler('central_registro', `coalesce(detalhe->>'cliente_id', '') NOT IN ${FORA(ex)}`) });
  // O estado lembrado entre rodadas: sai a chave que cita quem não vem, ou cujo valor a cita (um resumo de várias
  // clínicas também sai inteiro: é só memória de rotina, que se refaz; a contagem do que saiu vai no relatório).
  lista.push({ tabela: 'estado_workflows', select: ler('estado_workflows',
    `NOT EXISTS (SELECT 1 FROM ${FORA(ex)} f(c) WHERE estado_workflows.chave LIKE '%' || f.c || '%' OR estado_workflows.valor::text LIKE '%' || f.c || '%')`) });
  // A FAQ é da caixa do Chatwoot da clínica (inbox_id), não do código.
  lista.push({ tabela: 'faq', select: ler('faq', `inbox_id IS NULL OR inbox_id::text NOT IN (SELECT x::text FROM cadastro c, unnest(ARRAY[c.inbox_id::text, c.inbox_id_whatsapp::text, c.inbox_id_teste::text]) x WHERE c.cliente_id IN ${FORA(ex)} AND x IS NOT NULL)`) });
  // Os aparelhos do painel são da pessoa (usuario_id), e a pessoa é da clínica.
  lista.push({ tabela: 'painel_aparelhos', select: ler('painel_aparelhos', `usuario_id NOT IN (SELECT id FROM painel_usuarios WHERE cliente_id IN ${FORA(ex)})`) });
  // Linha sem o código (cliente_id vazio) vem: não é de quem não vem.
  for (const t of DA_CLINICA) lista.push({ tabela: t, select: ler(t, `cliente_id IS NULL OR cliente_id NOT IN ${FORA(ex)}`) });
  return lista;
}
// Os contadores do banco de hoje (o valor atual de cada um, nunca o maior número que veio: 4.6).
export const CONTADORES = `SELECT coalesce(json_agg(json_build_object('nome', sequencename, 'valor', last_value::text)), '[]'::json)::text AS contadores FROM pg_sequences WHERE schemaname = 'public'`;
// As clínicas que não vêm, para a conferência do "zero" no banco novo.
export const FORA_LISTA = (ex = EXCLUIDAS) => `SELECT coalesce(json_agg(cliente_id), '[]'::json) AS fora FROM ${FORA(ex)} f(cliente_id)`;
// Todas as tabelas que existem num banco (para conferir que nenhuma ficou sem regra).
export const TABELAS_DO_BANCO = `SELECT coalesce(json_agg(table_name ORDER BY table_name), '[]'::json) AS tabelas FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE'`;
export const TODAS = [...NAO_VEM, ...INTEIRAS, 'central_registro', 'estado_workflows', 'faq', 'painel_aparelhos', ...DA_CLINICA];

// O pedido de gravação, montado como TEXTO (as linhas vêm do banco de hoje já como texto JSON): nenhum número grande
// passa por número do JavaScript e perde precisão. Quem usa: o nó "Juntar a cópia" do 07 (a mesma conta) e o teste.
export function montarPedido(lidas, contadoresTexto, todas = TODAS) {
  const nomes = lidas.map(r => r.tabela);
  const vem = Object.fromEntries(lidas.map(r => [r.tabela, Number(r.vem)]));
  const esvaziar = todas.filter(t => !nomes.includes(t) && t !== 'deploy_sql');
  return '{"tabelas":{' + lidas.map(r => JSON.stringify(r.tabela) + ':' + r.dados).join(',') + '},"vem":' + JSON.stringify(vem)
    + ',"contadores":' + (contadoresTexto || '[]') + ',"esvaziar":' + JSON.stringify(esvaziar) + '}';
}
