#!/usr/bin/env bash
# Lance l'infrastructure : Apache + SFTPGo + SSH + SNMP, Suricata (IDS) et Grafana
# Usage : ./start.sh [up|down|restart|status|logs [service]|check|alerts [n]|reset-alerts [-y]]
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

# Ajoute une variable au .env si elle n'y est pas encore (les valeurs existantes sont conservées)
ensure_key() {
  grep -q "^$1=" "$ENV_FILE" || { echo "$1=$2" >> "$ENV_FILE"; info "Ajout de $1 dans scripts/.env"; }
}

ensure_env() {
  umask 077
  if [[ ! -f "$ENV_FILE" ]]; then
    info "Génération de $ENV_FILE avec des secrets aléatoires"
    echo "# Généré le $(date '+%Y-%m-%d %H:%M:%S') — NE PAS VERSIONNER" > "$ENV_FILE"
  fi
  ensure_key HTTP_PORT 8080
  ensure_key SSH_PORT 2222
  ensure_key SFTP_PORT 2022
  ensure_key SNMP_PORT 10161
  ensure_key GRAFANA_PORT 3000

  ensure_key SSH_USER admin

  ensure_key SFTPGO_ADMIN_USER admin
  ensure_key SFTPGO_ADMIN_PASSWORD "$(gen_secret)"
  ensure_key SFTP_WEB_USER webmaster
  ensure_key SFTP_WEB_PASSWORD "$(gen_secret)"

  ensure_key SNMP_USER monitor
  ensure_key SNMP_AUTH_PASS "$(gen_secret)"
  ensure_key SNMP_PRIV_PASS "$(gen_secret)"
  ensure_key MONITOR_INTERVAL 30

  ensure_key GRAFANA_ADMIN_USER admin
  ensure_key GRAFANA_ADMIN_PASSWORD "$(gen_secret)"
}

load_env() { set -a; source "$ENV_FILE"; set +a; }

wait_healthy() {
  info "Attente du démarrage des services..."
  for _ in $(seq 1 45); do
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
  Grafana              : http://localhost:${GRAFANA_PORT}/   (${GRAFANA_ADMIN_USER} / voir scripts/.env)
  Alertes Suricata     : ./scripts/start.sh alerts

TXT
}

# Remet les alertes à zéro : vide les logs Suricata, le stockage Loki et la position de lecture d'Alloy.
# L'état des services (SNMP/Prometheus), Grafana et les données des services ne sont pas touchés.
reset_alerts() {
  ensure_env
  if [[ "${1:-}" != "-y" ]]; then
    read -r -p "Supprimer toutes les alertes et tous les événements Suricata ? [o/N] " answer
    [[ "$answer" =~ ^[oOyY]$ ]] || { info "Annulé."; return 0; }
  fi
  info "Arrêt de suricata, alloy et loki"
  "${COMPOSE[@]}" rm -s -f suricata alloy loki
  info "Suppression des volumes suricata_logs, loki_data et alloy_data"
  docker volume rm cyberinfra_suricata_logs cyberinfra_loki_data cyberinfra_alloy_data >/dev/null
  info "Redémarrage de suricata, alloy et loki"
  "${COMPOSE[@]}" up -d suricata alloy loki
  ok "Alertes remises à zéro."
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
  down)    ensure_env; "${COMPOSE[@]}" down ;;
  restart) "$0" down && "$0" up ;;
  status)  ensure_env; "${COMPOSE[@]}" ps ;;
  logs)    shift; ensure_env; "${COMPOSE[@]}" logs -f "$@" ;;
  check)   check ;;
  alerts)  docker exec suricata tail -n "${2:-20}" /var/log/suricata/fast.log ;;
  reset-alerts) reset_alerts "${2:-}" ;;
  *) echo "Usage : $0 [up|down|restart|status|logs [service]|check|alerts [n]|reset-alerts [-y]]"; exit 1 ;;
esac
