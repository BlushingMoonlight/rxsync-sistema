// Fase 4 (plano, seção 4.9; DEC-233 e DEC-234): as caixas do Chatwoot e as instâncias da Evolution que sobram, comparadas
// com o cadastro do banco de hoje. Só nomes, números e o código da clínica: nenhuma conversa, nenhum telefone.
// Sobram: a da Tudech (CLI-903, sempre), a da clínica interna de hoje (nasce uma nova), a de clínica que já saiu e a
// sem clínica. A caixa do chat do site (canal "Website") não é de clínica e fica fora da lista.
const clinicas = $input.all().map(i => i.json);
const caixas = ($('Ler as caixas do Chatwoot').first().json.payload || []);
const instancias = $('Ler as instâncias da Evolution').all().map(i => i.json).flat();
const saiu = s => /cancel|exclu|encerr|apagad/i.test(String(s || ''));
const motivo = c => !c ? 'sem clínica no cadastro'
  : c.cliente_id === 'CLI-903' ? 'Tudech (DEC-234): não vem'
  : c.interna === 'SIM' ? 'clínica interna de hoje (nasce uma nova)'
  : saiu(c.status) ? 'clínica que saiu (' + c.status + ')' : '';
const sobras = [];
for (const x of caixas) {
  if (/WebWidget/i.test(String(x.channel_type || ''))) continue;
  const id = String(x.id);
  const c = clinicas.find(k => [k.inbox_id, k.inbox_id_whatsapp, k.inbox_id_teste].includes(id));
  const m = motivo(c);
  if (m) sobras.push({ onde: 'Chatwoot (caixa)', nome: String(x.name || '').slice(0, 80), id, cliente_id: c ? c.cliente_id : '', motivo: m });
}
for (const x of instancias) {
  const nome = String(x.name || x.instanceName || (x.instance && x.instance.instanceName) || '');
  if (!nome) continue;
  const c = clinicas.find(k => String(k.instancia_evolution || '') === nome);
  const m = motivo(c);
  if (m) sobras.push({ onde: 'Evolution (instância)', nome: nome.slice(0, 80), id: String(x.id || ''), cliente_id: c ? c.cliente_id : '', motivo: m });
}
return [{ json: { sobras } }];
