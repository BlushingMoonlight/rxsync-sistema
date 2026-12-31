// O trecho do Compose que liga a cópia do banco (instalacao/copia.compose.yml, DEC-512), gerado do instalacao/copia.sh. Nunca edite o trecho
// à mão: mude o copia.sh ou o molde aqui. O verificar.mjs confere que os dois batem.
// Uso: node scripts/copia_compose.mjs [--gravar]
import fs from 'node:fs'; import { fileURLToPath } from 'node:url';
export const DESTINO = 'instalacao/copia.compose.yml';
const FIM = 'FIM_DO_COPIA_SH';
export function trecho(sh) {
  if (sh.includes(FIM) || /[ \t]$/m.test(sh) || !sh.endsWith('\n')) throw new Error(`instalacao/copia.sh: não pode ter "${FIM}" nem espaço no fim da linha, e termina com uma linha nova`);
  // No Compose, "$" sozinho é variável: "$$" é o "$" do programa.
  const programa = `cat > /copia.sh <<'${FIM}'\n${sh}${FIM}\nexec sh /copia.sh laco\n`.replaceAll('$', () => '$$')
    .split('\n').map(l => l ? '        ' + l : '').join('\n');
  return `  # >>> COMEÇO: a cópia do banco (rxsync-sistema, DEC-512). Adaptação: o conector do Dokploy não tem Schedules. Tudo dela está até o FIM;
  # >>> tirar daqui até lá devolve o Compose de antes. Gerado: não edite aqui. Como ligar, desfazer e trocar: docs/copia-do-banco.md.
  rxsync-copia:
    image: postgres:17-alpine
    restart: unless-stopped
    environment:
      PGHOST: rxsync-pg
      PGPASSWORD: \${POSTGRES_PASSWORD}
      POSTGRES_USER: \${POSTGRES_USER}
      POSTGRES_DB: \${POSTGRES_DB}
    volumes:
      - ../files/rxsync-copias:/copias
    tmpfs:
      - /var/lib/postgresql/data
    mem_limit: 256m
    cpus: 0.5
    cpu_shares: 128
    pids_limit: 64
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    stop_grace_period: 30s
    logging:
      driver: json-file
      options:
        max-size: 1m
        max-file: "2"
    entrypoint:
      - sh
      - -c
      - |
${programa}  # <<< FIM: a cópia do banco
`;
}
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const novo = trecho(fs.readFileSync('instalacao/copia.sh', 'utf8'));
  if (process.argv.includes('--gravar')) { fs.writeFileSync(DESTINO, novo); console.log(`Gravado: ${DESTINO}`); }
  else if (!fs.existsSync(DESTINO) || fs.readFileSync(DESTINO, 'utf8') !== novo) { console.log(`${DESTINO} não bate com o instalacao/copia.sh: rode node scripts/copia_compose.mjs --gravar`); process.exit(1); }
  else console.log(`${DESTINO}: igual ao instalacao/copia.sh`);
}
