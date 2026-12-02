// Fase 4 (plano, 4.5 e 4.6): o nó "Juntar a cópia" do 07. As linhas lidas no banco de hoje (já como texto JSON, para
// nenhum número grande perder precisão) viram um só pedido de gravação, montado como texto, igual ao montarPedido de
// scripts/fase4/tabelas.mjs (o fase4_teste.mjs confere). As linhas não saem do n8n: a resposta leva só números.
const lidas = $('Ler cada tabela (banco de hoje)').all().map(i => i.json);
const todas = $('Webhook').first().json.body.todas || [];
const contadores = $('Ler os contadores (banco de hoje)').first().json.contadores || '[]';
const nomes = lidas.map(r => r.tabela);
const vem = {}, tinha = {};
for (const r of lidas) { vem[r.tabela] = Number(r.vem); tinha[r.tabela] = Number(r.tinha); }
const esvaziar = todas.filter(t => !nomes.includes(t) && t !== 'deploy_sql');
const dados = '{"tabelas":{' + lidas.map(r => JSON.stringify(r.tabela) + ':' + r.dados).join(',') + '},"vem":' + JSON.stringify(vem)
  + ',"contadores":' + contadores + ',"esvaziar":' + JSON.stringify(esvaziar) + '}';
const fora = $json.fora || [];
return [{ json: { dados, fora: JSON.stringify(fora), tinha, foraLista: fora } }];
