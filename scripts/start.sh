#!/usr/bin/env bash
# Lance l'infrastructure : Apache + SFTPGo + SSH + SNMP
# Usage : ./start.sh [up|down|restart|status|logs|check]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$SCRIPT_DIR/.env"
COMPOSE=(docker compose -f "$SCRIPT_DIR/docker-compose.yml" --env-file "$ENV_FILE")

info()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
ok()    { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
fail()  { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

gen_secret() { LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24; }

preflight() {
  command -v docker >/dev/null || fail "Docker n'est pas installé."
  docker info >/dev/null 2>&1   || fail "Le démon Docker ne tourne pas."
  docker compose version >/dev/null 2>&1 || fail "Docker Compose v2 est requis."
  [[ -f "$ROOT_DIR/services/ssh/id_rsa.pub" ]] \
    || fail "Clé publique absente : services/ssh/id_rsa.pub (ssh-keygen -t rsa -b 4096 -f services/ssh/id_rsa)"
}

ensure_env() {
  [[ -f "$ENV_FILE" ]] && return
  info "Génération de $ENV_FILE avec des secrets aléatoires"
  umask 077
  cat > "$ENV_FILE" <<ENV
# Généré le $(date '+%Y-%m-%d %H:%M:%S') — NE PAS VERSIONNER
HTTP_PORT=8080
SSH_PORT=2222
SFTP_PORT=2022
SNMP_PORT=10161

SSH_USER=admin

SFTPGO_ADMIN_USER=admin
SFTPGO_ADMIN_PASSWORD=$(gen_secret)
SFTP_WEB_USER=webmaster
SFTP_WEB_PASSWORD=$(gen_secret)

SNMP_USER=monitor
SNMP_AUTH_PASS=$(gen_secret)
SNMP_PRIV_PASS=$(gen_secret)
MONITOR_INTERVAL=30
ENV
}

load_env() { set -a; source "$ENV_FILE"; set +a; }

wait_healthy() {
  info "Attente du démarrage des services..."
  for _ in $(seq 1 30); do
    local starting
    starting=$("${COMPOSE[@]}" ps --format '{{.Health}}' | grep -c starting || true)
    [[ "$starting" -eq 0 ]] && return 0
    sleep 2
  done
}

check() {
  load_env
  info "État des services vu par SNMP (v3 authPriv) :"
  docker exec snmp snmpwalk -v3 -l authPriv -u "$SNMP_USER" -a SHA -A "$SNMP_AUTH_PASS" \
    -x AES -X "$SNMP_PRIV_PASS" 127.0.0.1 NET-SNMP-EXTEND-MIB::nsExtendOutput1Line
}

summary() {
  load_env
  cat <<TXT

  Web (Apache)         : http://localhost:${HTTP_PORT}/
  SFTPGo admin (Apache): http://localhost:${HTTP_PORT}/sftpgo/web/admin   (${SFTPGO_ADMIN_USER} / voir scripts/.env)
  SFTP (contenu web)   : sftp -P ${SFTP_PORT} ${SFTP_WEB_USER}@localhost      (mdp : voir scripts/.env)
  SSH (clé uniquement) : ssh -i services/ssh/id_rsa -p ${SSH_PORT} ${SSH_USER}@localhost
  SNMP v3              : snmpwalk -v3 -l authPriv -u ${SNMP_USER} -a SHA -A <auth> -x AES -X <priv> \\
                           localhost:${SNMP_PORT} NET-SNMP-EXTEND-MIB::nsExtendOutput1Line
  Logs supervision     : ./scripts/start.sh logs snmp

TXT
}

case "${1:-up}" in
  up)
    preflight
    ensure_env
    info "Construction et démarrage des conteneurs"
    "${COMPOSE[@]}" up -d --build
    wait_healthy
    "${COMPOSE[@]}" ps
    check || true
    summary
    ok "Infrastructure démarrée."
    ;;
  down)    "${COMPOSE[@]}" down ;;
  restart) "$0" down && "$0" up ;;
  status)  "${COMPOSE[@]}" ps ;;
  logs)    shift; "${COMPOSE[@]}" logs -f "$@" ;;
  check)   check ;;
  *) echo "Usage : $0 [up|down|restart|status|logs [service]|check]"; exit 1 ;;
esac
