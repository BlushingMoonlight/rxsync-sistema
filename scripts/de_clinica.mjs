// "da Clínica Bem Estar", "do Consultório Modelo", "de Vila Modelo Odontologia" (DEC-500): a regra única do "de", "da" e
// "do" antes do nome da clínica na frase "a assistente (virtual) de ...". A regra mora só aqui (BLOCO); este script a
// copia para os nós Code que escrevem a frase, entre as marcas "de-clinica: começo" e "de-clinica: fim".
// Uso: node scripts/de_clinica.mjs            mostra o que está diferente e os casos que falham (sai com erro se houver)
//      node scripts/de_clinica.mjs --gravar   escreve a regra nos nós que têm as marcas
// Quem usa: o verificar.mjs (confere as cópias, os casos e que nenhum texto monta a frase por conta própria).
import fs from 'node:fs'; import path from 'node:path';

export const BLOCO = `// de-clinica: começo (GERADO pelo scripts/de_clinica.mjs --gravar; não edite à mão)
// DEC-500: "da" ou "do" quando a 1ª palavra do nome é da lista ("Clínica", "Dra.", "Consultório", "Dr."...). Nos outros
// nomes (marca ou pessoa sem título), vale o naDuvida: "de", ou "da" na apresentação do 10. Sem nome (vazio, espaço ou só
// símbolo), vale o semNome. O nome sai como a clínica escreveu.
const deClinica = (nome, semNome = 'da nossa clínica', naDuvida = 'de') => {
  const n = String(nome == null ? '' : nome).trim();
  if (!/[\\p{L}\\p{N}]/u.test(n)) return semNome;
  const s = n.normalize('NFD').replace(/[\\u0300-\\u036f]/g, '').toLowerCase().replace(/^[^a-z0-9]+/, '');
  const p = s.match(/^[a-z]*/)[0];
  if (/^(clinica|policlinica|dra|doutora)$/.test(p) || /^[^\\p{L}\\p{N}]*[Dd][Rr]\\.?(ª|a(?!\\p{L}))/u.test(n) || s === 'nossa clinica') return 'da ' + n;
  return (/^(consultorio|instituto|centro|espaco|hospital|laboratorio|ambulatorio|nucleo|grupo|estudio|studio|dr|doutor)$/.test(p) ? 'do' : naDuvida) + ' ' + n;
};
// de-clinica: fim`;

// Os casos da regra (nomes inventados).
const CASOS = [
  ['Clínica Bem Estar', 'da Clínica Bem Estar'], ['clinica bem estar', 'da clinica bem estar'], ['CLÍNICA BEM ESTAR', 'da CLÍNICA BEM ESTAR'],
  ['  Clínica Bem Estar ', 'da Clínica Bem Estar'], ['Cli\u0301nica Bem Estar', 'da Cli\u0301nica Bem Estar'], ['"Clínica" Modelo', 'da "Clínica" Modelo'],
  ['Clínica', 'da Clínica'], ['Policlínica Modelo', 'da Policlínica Modelo'], ['nossa clínica', 'da nossa clínica'],
  ['Consultório Modelo', 'do Consultório Modelo'], ['Instituto Modelo', 'do Instituto Modelo'], ['Centro Médico Modelo', 'do Centro Médico Modelo'],
  ['Espaço Modelo', 'do Espaço Modelo'], ['Hospital Modelo', 'do Hospital Modelo'], ['LABORATORIO MODELO', 'do LABORATORIO MODELO'],
  ['Ambulatório Modelo', 'do Ambulatório Modelo'], ['Núcleo Modelo', 'do Núcleo Modelo'], ['Grupo Modelo', 'do Grupo Modelo'],
  ['Estúdio Modelo', 'do Estúdio Modelo'], ['Studio Modelo', 'do Studio Modelo'],
  ['Vila Modelo Odontologia', 'de Vila Modelo Odontologia'], ['Odonto Clínica Modelo', 'de Odonto Clínica Modelo'], ['Clinicamente Modelo', 'de Clinicamente Modelo'],
  ['Clinic Modelo', 'de Clinic Modelo'], ['Centroderma Modelo', 'de Centroderma Modelo'], ['Dra. Ana Inventada', 'da Dra. Ana Inventada'],
  ['dra ana inventada', 'da dra ana inventada'], ['Doutora Ana Inventada', 'da Doutora Ana Inventada'], ['Drª Ana Inventada', 'da Drª Ana Inventada'],
  ['Dr.ª Ana Inventada', 'da Dr.ª Ana Inventada'], ['Dr.a Ana Inventada', 'da Dr.a Ana Inventada'], ['Dr.A Inventado', 'do Dr.A Inventado'], ['Dr. Caio Inventado', 'do Dr. Caio Inventado'], ['DR CAIO INVENTADO', 'do DR CAIO INVENTADO'],
  ['Dr.Caio Inventado', 'do Dr.Caio Inventado'], ['Doutor Caio Inventado', 'do Doutor Caio Inventado'], ['Dracena Modelo', 'de Dracena Modelo'], ['Ana Inventada', 'de Ana Inventada'], ['4 Patas Modelo', 'de 4 Patas Modelo'],
  ['', 'da nossa clínica'], ['   ', 'da nossa clínica'], ['—', 'da nossa clínica'], ['***', 'da nossa clínica'], [null, 'da nossa clínica'], [undefined, 'da nossa clínica'],
];
// Na apresentação do 10, o nome sem artigo certo fica com "da", como sempre foi; os outros, iguais aos de cima.
const CASOS_10 = [['Odonto Inventada', 'da Odonto Inventada'], ['Vila Modelo Odontologia', 'da Vila Modelo Odontologia'], ['Ana Inventada', 'da Ana Inventada'],
  ['Clínica Modelo', 'da Clínica Modelo'], ['Dra. Ana Inventada', 'da Dra. Ana Inventada'], ['Dr. Caio Inventado', 'do Dr. Caio Inventado'],
  ['Consultório Modelo', 'do Consultório Modelo'], ['', 'da clínica']];
const MARCAS = /\/\/ de-clinica: começo[\s\S]*?\/\/ de-clinica: fim/g;
// A frase montada por conta própria: "assistente (virtual) de" colado numa expressão que não seja a regra.
const POR_FORA = /(?:assistente (?:virtual )?|[Aa]qui é (?:o atendimento automático )?)d[eao] (?:<strong>)?(?:\$\{|\{\{|\\?['"]\s*(?:\+|\|\|))/;
// O 40 fala só de clínicas de exemplo, com o nome escolhido por nós (sempre "Clínica ...").
const FORA_DA_REGRA = ['40 - Site - Mini teste.json'];

export function aplicar(gravar, pasta = 'n8n') {
  const dif = []; let copias = 0;
  const deClinica = new Function(BLOCO + '\nreturn deClinica;')();
  for (const [nome, certo] of CASOS) { const saiu = deClinica(nome); if (saiu !== certo) dif.push(`de_clinica.mjs: "${nome}" virou "${saiu}", e o certo é "${certo}"`); }
  for (const [nome, certo] of CASOS_10) { const saiu = deClinica(nome, 'da clínica', 'da'); if (saiu !== certo) dif.push(`de_clinica.mjs: na apresentação do 10, "${nome}" virou "${saiu}", e o certo é "${certo}"`); }
  if (deClinica(' ', 'da sua clínica') !== 'da sua clínica') dif.push('de_clinica.mjs: sem nome, o 2º argumento não valeu');
  for (const f of fs.readdirSync(pasta).filter(x => x.endsWith('.json')).sort()) {
    const arq = path.join(pasta, f), w = JSON.parse(fs.readFileSync(arq, 'utf8')); let mudou = false;
    for (const n of w.nodes) {
      const js = n.parameters?.jsCode;
      if (!FORA_DA_REGRA.includes(f) && POR_FORA.test(js || JSON.stringify(n.parameters || {})))
        dif.push(`${f}: o nó "${n.name}" escreve "assistente de" + o nome da clínica por conta própria; use a deClinica() (DEC-500)`);
      if (!js) continue;
      const blocos = js.match(MARCAS) || [];
      if (/\bdeClinica\(/.test(js) && blocos.length !== 1) { dif.push(`${f}: o nó "${n.name}" usa a deClinica() e precisa das marcas "de-clinica" uma vez`); continue; }
      if (!blocos.length) continue;
      copias++;
      if (blocos[0] === BLOCO) continue;
      if (gravar) { n.parameters.jsCode = js.replace(MARCAS, () => BLOCO); mudou = true; }
      else dif.push(`${f}: a regra do "de/da/do" do nó "${n.name}" está diferente da do scripts/de_clinica.mjs`);
    }
    if (mudou) fs.writeFileSync(arq, JSON.stringify(w, null, 2) + '\n');
  }
  if (!copias) dif.push('de_clinica.mjs: nenhum nó tem a regra (as marcas "de-clinica" sumiram)');
  return dif;
}

if (process.argv[1] && path.basename(process.argv[1]) === 'de_clinica.mjs') {
  const dif = aplicar(process.argv.includes('--gravar'));
  dif.forEach(d => console.log('✗ ' + d)); if (dif.length) process.exit(1);
  console.log('✓ a regra do "de/da/do" do nome da clínica está certa e igual em todos os nós');
}
