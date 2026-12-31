// DEC-515: todo envio pelo Resend leva a chave que impede o e-mail repetido (o cabeçalho Idempotency-Key). O Resend guarda a
// chave por 24 horas (https://resend.com/docs/dashboard/emails/idempotency-keys): a mesma chave com o mesmo texto devolve o
// mesmo envio, sem mandar outro; com outro texto, é recusada (409).
// Quem usa: o verificar.mjs (em todo PR) e o email_chave_teste.mjs. Devolve os erros, um por envio errado.
export const ID_RESEND = 'go96Vh6kalFyVktS';
// O que envia: o nó que chama o /emails (ou o /emails/batch) ou que usa a credencial do Resend sem ser para ler.
export const enviaPeloResend = n => {
  const p = n.parameters || {}, url = String(p.url || '');
  if (!/httpRequest$/i.test(n.type || '')) return false;
  const doResend = /api\.resend\.com/i.test(url) || Object.values(n.credentials || {}).some(c => c.id === ID_RESEND || /resend/i.test(String(c.name || '')));
  return doResend && String(p.method || 'GET').toUpperCase() !== 'GET';
};
export const chaveDoEnvio = n => {
  const c = (((n.parameters || {}).headerParameters || {}).parameters || []).filter(h => String(h.name || '').toLowerCase() === 'idempotency-key');
  return n.parameters?.sendHeaders === true && c.length === 1 ? String(c[0].value || '') : '';
};
export function conferirChaves(lidos) {
  const erros = [], comecos = [];
  for (const { f, w } of lidos) for (const n of w.nodes) {
    if (/\.code$/.test(n.type || '') && /api\.resend\.com/i.test(String(n.parameters?.jsCode || ''))) { erros.push(`${f}: o "${n.name}" fala com o Resend de dentro de um Code; use o workflow 33 ou um nó HTTP com o Idempotency-Key (DEC-515)`); continue; }
    if (!enviaPeloResend(n)) continue;
    const onde = `${f}: o "${n.name}"`, v = chaveDoEnvio(n);
    if (!v) { erros.push(`${onde} manda e-mail sem o cabeçalho Idempotency-Key: a nova tentativa mandaria dois. Mande pelo workflow 33 ou ponha a chave (DEC-515)`); continue; }
    const m = v.match(/^=\{\{ '([a-z0-9-]+-)' \+ (.+) \}\}$/s);
    if (!m) { erros.push(`${onde}: a chave é ={{ 'nome-do-aviso-' + o que identifica este aviso }} (DEC-515)`); continue; }
    if (!/\$execution\.id|\$json\b|\$\(/.test(m[2])) erros.push(`${onde}: a chave é igual em todo envio, e só o primeiro do dia sairia (DEC-515)`);
    if (/\.(e?mail|para|telefone|whatsapp|numero|nome\w*|representante\w*|assunto|corpo|html|cpf|cnpj|codigo\w*)\b/i.test(m[2])) erros.push(`${onde}: a chave leva dado pessoal ou o texto do e-mail; use o código da clínica, o número do pedido ou o da execução (DEC-515)`);
    comecos.push({ onde, c: m[1] });
  }
  for (const a of comecos) for (const b of comecos) if (a !== b && b.c.startsWith(a.c) && (a.c !== b.c || comecos.indexOf(a) < comecos.indexOf(b)))
    erros.push(`${b.onde}: a chave começa como a de outro envio (${a.onde.replace(/: o /, ', ')}, "${a.c}"), e uma poderia calar a outra (DEC-515)`);
  return erros;
}
