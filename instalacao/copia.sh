# A cópia do banco (DEC-511, DEC-512). Roda no contêiner rxsync-copia, da mesma imagem do banco: o pg_dump é o da versão dele. Chega lá pelo
# trecho do Compose (instalacao/copia.compose.yml, gerado daqui: node scripts/copia_compose.mjs --gravar). O passo a passo: docs/copia-do-banco.md.
#   sh /copia.sh                a tarefa: a lista dos apagados e, a cada 2 dias, a cópia
#   sh /copia.sh laco           a tarefa de hora em hora, sem parar; é o que o contêiner roda
#   sh /copia.sh listar         as cópias que existem
#   sh /copia.sh provar         põe a última cópia num banco à parte, confere e apaga esse banco
#   sh /copia.sh voltar [AAAAMMDD]   põe a cópia (sem a data, a mais nova) num banco novo, sem tocar no atual
#   sh /copia.sh usar NOME      troca o banco atual pelo que voltou; o atual fica guardado com outro nome
#   sh /copia.sh apagar NOME    apaga o banco que sobrou de uma volta
set -u
umask 077
P=${COPIAS:-/copias} BANCO=rxsync DONO=rxsync_n8n
export PGUSER="${POSTGRES_USER:-postgres}" PGCONNECT_TIMEOUT=10
LISTA=$P/apagados.tsv PROVA=$P/.prova
exec 3>&2
# No laço, o erro do Postgres não vai para o log, nem o daqui nem o do banco: ele pode citar uma linha com dado de paciente. À mão, aparece.
if [ -n "${CALADO:-}" ]; then exec 2>/dev/null; export PGOPTIONS="-c log_min_messages=fatal"; fi
diz() { echo "$*"; }
erro() { echo "ERRO: $*" >&3; exit 1; }
sql() { b=$1; shift; psql -X -q -A -t -v ON_ERROR_STOP=1 -d "$b" "$@"; }          # como superusuário
do_dono() { PGOPTIONS="${PGOPTIONS:-} -c role=$DONO" sql "$BANCO" "$@"; }          # as funções do produto, com as permissões do usuário dele
falhou() { do_dono -c "SELECT rx_copia_registrar('falha', '$1')" >/dev/null 2>&1; erro "$1"; }
existe() { [ "$(sql postgres -c "SELECT 1 FROM pg_database WHERE datname = '$1'")" = 1 ]; }
nome_ok() { echo "$1" | grep -Eq '^rxsync_(volta|antes)_[0-9]{14}$' || erro "o nome tem de ser rxsync_volta_ ou rxsync_antes_ e 14 números"; }
novas() { ls "$P" | grep -E '^rxsync-[0-9]{8}\.dump$' | sort -r; }

# O banco do n8n é o que tem os workflows, com qualquer nome; o do modelo (POSTGRES_DB) é o primeiro a ser olhado.
banco_n8n() {
  for b in $(sql postgres -c "SELECT datname FROM pg_database WHERE datallowconn AND NOT datistemplate AND datname NOT LIKE 'rxsync%' ORDER BY datname <> '${POSTGRES_DB:-n8n}', datname"); do
    [ "$(sql "$b" -c "SELECT to_regclass('public.workflow_entity') IS NOT NULL")" = t ] && echo "$b" && return 0
  done
  return 1
}

# Precisa sobrar o tamanho dos bancos e mais 2 GB: o disco é o mesmo do banco, e cheio ele para.
folga() { # KB que vão ser usados
  livre=$(df -Pk "$P" | awk 'NR == 2 {print $4}')
  [ "$livre" -gt $(($1 + 2097152)) ]
}
# As permissões e os ajustes do próprio banco: ficam fora do arquivo da cópia.
do_banco() {
  sql postgres -c "SELECT COALESCE((SELECT string_agg(a::text, ' ' ORDER BY a::text) FROM unnest(d.datacl) a), '') || ' ' || COALESCE((SELECT string_agg(s.setrole::text || ':' || array_to_string(s.setconfig, ','), ' ' ORDER BY s.setrole) FROM pg_db_role_setting s WHERE s.setdatabase = d.oid), '') FROM pg_database d WHERE d.datname = '$1'"
}

lista() {
  do_dono -c "COPY (SELECT * FROM rx_copia_apagados()) TO STDOUT" > "$LISTA.parcial" && mv "$LISTA.parcial" "$LISTA"
}

# Uma cópia: o arquivo só ganha o nome de cópia depois de terminar e de ser lido inteiro.
copiar() { # banco, arquivo, opções do pg_dump
  b=$1 f=$2; shift 2
  nice -n 10 pg_dump -Fc -d "$b" -f "$f.parcial" "$@" && pg_restore -f /dev/null "$f.parcial" && sync "$f.parcial" && mv "$f.parcial" "$f" && return 0
  rm -f "${f:?}.parcial"; return 1
}

tarefa() {
  dias=$(sql postgres -c "SELECT to_char(d, 'YYYYMMDD') || ' ' || to_char(d - 1, 'YYYYMMDD') || ' ' || to_char(d - 8, 'YYYYMMDD') FROM (SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date AS d) x") || erro "o banco não respondeu"
  hoje=${dias%% *} velha=${dias##* } ontem=${dias#* }; ontem=${ontem%% *}
  # O prazo de guarda vale mesmo quando a cópia nova falha: 8 dias aqui e até 20 nas cópias da Hostinger cabem nos 30 da Política.
  rm -f "${P:?}"/*.parcial
  for f in $(ls "$P" | grep -E '^(rxsync|n8n)-[0-9]{8}\.dump$'); do
    d=${f#*-}; [ "${d%.dump}" -gt "$velha" ] || rm -f "${P:?}/${f:?}"
  done
  do_dono -c "SELECT rx_copia_registrar('sinal')" >/dev/null || erro "o banco $BANCO não respondeu"
  lista || falhou "a lista dos apagados não foi gravada"
  ultima=$(novas | head -n 1); ultima=${ultima#rxsync-}; ultima=${ultima%.dump}
  if [ "${ultima:-0}" -ge "$ontem" ]; then diz "Em dia: a última cópia é de $ultima."; return 0; fi
  n8n=$(banco_n8n) || falhou "o banco do n8n não foi achado"
  tamanho=$(sql postgres -c "SELECT ((pg_database_size('$BANCO') + pg_database_size('$n8n')) / 1024)::bigint") || falhou "o tamanho do banco não foi lido"
  folga "$tamanho" || falhou "falta espaço no servidor"
  # As execuções do n8n podem ter dado de paciente e se apagam em 7 dias: ficam fora.
  copiar "$n8n" "$P/n8n-$hoje.dump" --exclude-table-data='public.execution*' || falhou "a cópia do banco do n8n não terminou"
  copiar "$BANCO" "$P/rxsync-$hoje.dump" || falhou "a cópia do banco não terminou"
  do_dono -c "SELECT rx_copia_registrar('boa')" >/dev/null || erro "a cópia foi feita, mas não ficou anotada"
  diz "Cópia feita: rxsync-$hoje.dump e n8n-$hoje.dump."
}

# A prova usa um banco de volta com esta marca: interrompida de vez, a rodada seguinte apaga o que sobrou. O de uma volta de verdade não a tem.
MARCA='prova da copia'
tira_provas() {
  for b in $(sql postgres -c "SELECT datname FROM pg_database WHERE datname ~ '^rxsync_volta_[0-9]{14}$' AND shobj_description(oid, 'pg_database') = '$MARCA'"); do
    sql postgres -c "DROP DATABASE $b WITH (FORCE)"
  done
}
provar() {
  de_prova=1; tira_provas; trap tira_provas EXIT; trap 'exit 1' INT TERM
  voltar ""
  tira_provas && ! existe "$NOVO" || erro "a volta funciona, mas o banco da prova não saiu: $NOVO"
  echo "boa $f" > "$PROVA"
  diz "A volta funciona. O banco da prova já foi apagado."
}
# Como foi a última prova, contado ao banco a cada rodada: a que falhou vira aviso em Alertas, um por dia (sql/292), até uma prova passar.
conta_prova() {
  case $(cat "$PROVA" 2>/dev/null) in boa*) fase=prova_boa ;; falhou*) fase=prova_falha ;; *) return 0 ;; esac
  do_dono -c "SELECT rx_copia_registrar('$fase')" >/dev/null 2>&1
}

# O laço do contêiner: espera o banco, roda a tarefa e dorme 1 hora. A primeira cópia boa é provada uma vez; se a prova falhar, a cópia
# seguinte é provada também. O fim do contêiner chega a todos, para nada ficar pela metade.
laco() {
  export CALADO=1
  trap 'trap "" TERM INT; kill -TERM -1 2>/dev/null; wait; sleep 1; exit 0' TERM INT
  espera() { "$@" & wait $!; }
  chmod 700 "$P"
  while :; do
    ate=0
    until espera pg_isready -q; do [ $((ate % 60)) -ne 0 ] || diz "O banco não responde; tento de novo a cada 10 segundos."; ate=$((ate + 1)); espera sleep 10; done
    diz "$(TZ=UTC+3 date '+%d/%m %H:%M')"
    if espera sh "$0" tarefa; then
      f=$(novas | head -n 1)
      if [ -n "$f" ] && ! grep -Eq "^boa |^falhou $f$" "$PROVA" 2>/dev/null; then
        espera sh "$0" provar; r=$?   # 75: alguém está usando o copia.sh à mão; a prova fica para a rodada seguinte
        case $r in 0 | 75) ;; *) echo "falhou $f" > "$PROVA"; diz "A PROVA DA VOLTA FALHOU com $f." ;; esac
      fi
    fi
    espera conta_prova
    espera sleep 3600
  done
}

contas="SELECT 'clínicas ' || (SELECT count(*) FROM cadastro) || ', pacientes ' || (SELECT count(*) FROM pacientes) || ', consultas ' || (SELECT count(*) FROM agendamentos) || ', tabelas ' || (SELECT count(*) FROM pg_tables WHERE schemaname = 'public')"
voltar() { # deixa o nome do banco novo em $NOVO
  if [ -n "${1:-}" ]; then f=rxsync-$1.dump; else f=$(novas | head -n 1); fi
  [ -n "$f" ] && [ -f "$P/$f" ] || erro "essa cópia não existe; veja com: sh $P/copia.sh listar"
  [ -f "$LISTA" ] || erro "falta a lista dos apagados ($LISTA)"
  lista 2>/dev/null || diz "O banco atual não respondeu: vale a lista de apagados guardada, de até 1 hora antes."
  if existe "$BANCO"; then tamanho=$(sql postgres -c "SELECT (pg_database_size('$BANCO') / 1024)::bigint"); else tamanho=$(($(wc -c < "$P/$f") / 1024 * 10)); fi
  folga "$tamanho" || erro "falta espaço no servidor para a volta; nada mudou"
  NOVO=rxsync_volta_$(sql postgres -c "SELECT to_char(now() AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISS')") || erro "o banco não respondeu"
  sql postgres -c "CREATE DATABASE $NOVO OWNER $DONO TEMPLATE template0" || erro "não deu para criar o banco da volta"
  [ -z "${de_prova:-}" ] || sql postgres -c "COMMENT ON DATABASE $NOVO IS '$MARCA'" || erro "o banco da prova não foi marcado: $NOVO"
  if pg_restore --exit-on-error --no-owner --role="$DONO" -d "$NOVO" "$P/$f" && tiradas=$(sql "$NOVO" <<SQL
BEGIN;
CREATE TEMP TABLE saiu (em timestamptz, tipo text, cliente_id text, paciente_id text);
\\copy saiu FROM '$LISTA'
SELECT count(*) FILTER (WHERE rx_copia_tirar(em, tipo, cliente_id, paciente_id)) FROM saiu;
UPDATE copias_banco SET comecou_em = now(), sinal_em = now(), copia_em = NULL, falha = '', falha_em = NULL;
COMMIT;
SQL
  ) && sql postgres -c "REVOKE TEMPORARY ON DATABASE $NOVO FROM PUBLIC"; then   # o do sql/194: é do banco, não vem na cópia
    diz "Voltou: $f, no banco $NOVO."
    diz "Apagados depois dela, que saíram de novo: $tiradas."
    diz "Na cópia: $(sql "$NOVO" -c "$contas")."
    diz "Agora:    $(sql "$BANCO" -c "$contas" 2>/dev/null || echo 'o banco atual não respondeu')."
    if existe "$BANCO" && [ "$(do_banco "$BANCO")" != "$(do_banco "$NOVO")" ]; then
      diz "ATENÇÃO: o banco atual tem uma permissão ou um ajuste a mais, que não veio. Mande esta tela antes do usar."; diz "Atual: $(do_banco "$BANCO")"; diz "Volta: $(do_banco "$NOVO")"
    fi
  else
    sql postgres -c "DROP DATABASE $NOVO WITH (FORCE)"; erro "a cópia não voltou; o banco atual não mudou"
  fi
}

# Interrompida no meio, a troca nunca deixa o banco fechado: reabre o que estiver valendo.
reabre() {
  for b in "$BANCO" "${antes:-}"; do [ -z "$b" ] || sql postgres -c "ALTER DATABASE $b ALLOW_CONNECTIONS true" >/dev/null 2>&1; done
}
usar() {
  nome_ok "${1:-}"; existe "$1" || erro "o banco $1 não existe"
  [ "$(sql "$1" -c "SELECT count(*) FROM copias_banco")" = 1 ] || erro "o banco $1 não está inteiro"
  antes=rxsync_antes_$(sql postgres -c "SELECT to_char(now() AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISS')")
  # Fechado para conexão nova, o n8n não entra no meio da troca; a troca dos dois nomes é uma coisa só.
  existe "$BANCO" && troca="ALTER DATABASE $BANCO RENAME TO $antes;" || { troca=; antes=; }
  trap reabre EXIT; trap 'exit 1' INT TERM; trap '' HUP
  [ -z "$antes" ] || sql postgres -c "ALTER DATABASE $BANCO ALLOW_CONNECTIONS false" || erro "não deu para fechar o banco atual"
  if sql postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname IN ('$BANCO', '$1')" >/dev/null && sleep 1 &&
     sql postgres -c "BEGIN; $troca ALTER DATABASE $1 RENAME TO $BANCO; COMMIT;"; then
    reabre
    diz "Pronto: o sistema usa a cópia que voltou.${antes:+ O banco de antes ficou guardado como $antes.}"
  else
    erro "a troca não aconteceu; o banco atual continua valendo; pode rodar de novo"
  fi
}

apagar() { nome_ok "${1:-}"; existe "$1" || erro "o banco $1 não existe"; sql postgres -c "DROP DATABASE $1 WITH (FORCE)" && diz "Apagado: $1."; }

listar() {
  ls -lh "$P" | grep -E '\.dump$' || diz "Nenhuma cópia ainda."
  diz "Prova da volta: $(cat "$PROVA" 2>/dev/null || echo 'ainda não')."
  sobras=$(sql postgres -c "SELECT datname FROM pg_database WHERE datname ~ '^rxsync_(antes|volta)_' ORDER BY 1")
  [ -z "$sobras" ] || diz "Bancos que sobraram de uma volta:" $sobras
}

# Sem o volume, a cópia sumiria no próximo Deploy.
[ -n "${COPIAS:-}" ] || grep -q " $P " /proc/mounts || falhou "o volume das cópias não está ligado"
command -v flock >/dev/null || falhou "falta o programa flock no contêiner"
[ "${1:-}" != laco ] || laco
exec 9> "$P/.trava"; flock -n 9 || { echo "Já tem uma cópia ou uma volta rodando; espere terminar." >&3; exit 75; }
case ${1:-tarefa} in
  tarefa) tarefa ;;
  listar) listar ;;
  provar) provar ;;
  voltar) voltar "${2:-}" && diz "O banco atual não mudou. Para usar o que voltou: sh $0 usar $NOVO" ;;
  usar) usar "${2:-}" ;;
  apagar) apagar "${2:-}" ;;
  *) erro "não conheço \"$1\"" ;;
esac
