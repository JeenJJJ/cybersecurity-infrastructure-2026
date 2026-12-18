#!/usr/bin/env bash
# Valide l'infrastructure : une série de tests PASS/FAIL sur des contrôles réels,
# puis affiche les identifiants d'accès de chaque service.
#
# Usage : ./validate.sh [options]
#   --no-secrets   ne pas afficher les mots de passe (les masque par ****)
#   --creds-only   afficher seulement les accès, sans lancer les tests
#   --no-color     sortie sans couleurs
#   -h, --help     affiche cette aide
#
# Code de sortie : 0 si tous les tests passent, 1 sinon.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$SCRIPT_DIR/.env"
COMPOSE_FILE="$SCRIPT_DIR/docker-compose.yml"
SSH_KEY="$ROOT_DIR/services/ssh/id_rsa"
SERVICES_NET="cyberinfra_services_net"

SHOW_SECRETS=yes; CREDS_ONLY=no; COLOR=auto
for arg in "$@"; do
  case "$arg" in
    --no-secrets) SHOW_SECRETS=no ;;
    --creds-only) CREDS_ONLY=yes ;;
    --no-color)   COLOR=no ;;
    -h|--help)    sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Option inconnue : $arg (voir --help)" >&2; exit 2 ;;
  esac
done

if [[ "$COLOR" == auto ]]; then [[ -t 1 ]] && COLOR=yes || COLOR=no; fi
if [[ "$COLOR" == yes ]]; then
  G=$'\033[1;32m'; R=$'\033[1;31m'; B=$'\033[1;34m'; Y=$'\033[1;33m'; N=$'\033[0m'
else G=""; R=""; B=""; Y=""; N=""; fi

[[ -f "$ENV_FILE" ]] || { echo "${R}scripts/.env introuvable. Lancez d'abord ./scripts/start.sh${N}"; exit 2; }
set -a; # shellcheck disable=SC1090
source "$ENV_FILE"; set +a

pass=0; fail=0
section() { printf '\n%s== %s ==%s\n' "$B" "$1" "$N"; }
result() {  # $1=id  $2=description  $3=0(pass)/1(fail)  [$4=détail]
  if [[ "$3" -eq 0 ]]; then
    printf '%s[PASS]%s %-8s %s\n' "$G" "$N" "$1" "$2"; pass=$((pass+1))
  else
    printf '%s[FAIL]%s %-8s %s%s\n' "$R" "$N" "$1" "$2" "${4:+  ($4)}"; fail=$((fail+1))
  fi
}

# --- Helpers d'interrogation (via le proxy de source de données Grafana) ---
GRAF="http://localhost:${GRAFANA_PORT:-3000}"
GAUTH="${GRAFANA_ADMIN_USER:-admin}:${GRAFANA_ADMIN_PASSWORD:-}"
prom_val() {  # $1 = requête PromQL -> affiche la 1re valeur, ou vide
  curl -s -u "$GAUTH" -G "$GRAF/api/datasources/proxy/uid/prometheus/api/v1/query" \
       --data-urlencode "query=$1" 2>/dev/null | python3 -c '
import sys,json
try:
    r=json.load(sys.stdin).get("data",{}).get("result",[])
    print(r[0]["value"][1] if r else "")
except Exception: print("")' 2>/dev/null
}
loki_count() {  # $1 = requête LogQL (instantanée) -> affiche le total, ou 0
  curl -s -u "$GAUTH" -G "$GRAF/api/datasources/proxy/uid/loki/loki/api/v1/query" \
       --data-urlencode "query=$1" 2>/dev/null | python3 -c '
import sys,json
try:
    r=json.load(sys.stdin).get("data",{}).get("result",[])
    print(int(float(r[0]["value"][1])) if r else 0)
except Exception: print(0)' 2>/dev/null
}

run_tests() {
  command -v docker >/dev/null || { echo "${R}Docker absent.${N}"; exit 2; }
  docker ps --filter "label=com.docker.compose.project=cyberinfra" -q | grep -q . \
    || { echo "${R}Aucun conteneur du projet ne tourne. Lancez ./scripts/start.sh${N}"; exit 2; }

  # ============================ Reproductibilité ============================
  section "Reproductibilité (REP)"
  docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" config -q >/dev/null 2>&1
  result REP-01 "La configuration docker-compose est valide" $?

  running=$(docker ps --filter "label=com.docker.compose.project=cyberinfra" --filter "status=running" -q | wc -l | tr -d ' ')
  [[ "$running" -ge 10 ]]
  result REP-02 "Les 10 conteneurs sont démarrés" $? "$running/10"

  # ============================ Services (SRV) ============================
  section "Disponibilité des services (SRV)"
  for svc in apache sftp ssh; do
    v=$(prom_val "nsExtendResult{service=\"$svc\"}")
    [[ "$v" == "0" ]]
    result "SRV-${svc}" "Service $svc vu UP par SNMP" $? "valeur=${v:-aucune}"
  done

  code=$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:${HTTP_PORT}/" 2>/dev/null)
  [[ "$code" == "200" ]]
  result SRV-WEB "Le site web répond (HTTP 200)" $? "code=$code"

  code=$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:${HTTP_PORT}/sftpgo/web/admin/login" 2>/dev/null)
  [[ "$code" == "200" ]]
  result SRV-ADM "L'admin SFTPGo est accessible via Apache (/sftpgo)" $? "code=$code"

  # Connexion SFTP du compte webmaster (via un conteneur jetable : pas de sshpass sur l'hôte)
  docker run --rm --network "$SERVICES_NET" -e P="$SFTP_WEB_PASSWORD" -e U="$SFTP_WEB_USER" alpine:3.20 sh -c '
    apk add -q --no-cache openssh-client sshpass >/dev/null 2>&1
    echo "bye" | sshpass -p "$P" sftp -oBatchMode=no -oStrictHostKeyChecking=no -P 2022 "$U@sftp"' >/dev/null 2>&1
  result SRV-SFTP "Connexion SFTP du compte $SFTP_WEB_USER" $?

  # ============================ Durcissement (SEC) ============================
  section "Durcissement / contrôles de sécurité (SEC)"
  SSHOPT=(-p "${SSH_PORT}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5)

  ssh -i "$SSH_KEY" "${SSHOPT[@]}" -o BatchMode=yes "${SSH_USER}@localhost" true >/dev/null 2>&1
  result SEC-01 "SSH : connexion par clé acceptée" $?

  out=$(ssh "${SSHOPT[@]}" -o BatchMode=yes -o PubkeyAuthentication=no \
        -o PreferredAuthentications=password,keyboard-interactive nobody@localhost true 2>&1)
  echo "$out" | grep -q "publickey"
  result SEC-02 "SSH : mot de passe refusé (clé seule)" $?

  out=$(ssh -i "$SSH_KEY" "${SSHOPT[@]}" -o BatchMode=yes root@localhost true 2>&1)
  [[ $? -ne 0 ]]
  result SEC-03 "SSH : connexion root refusée" $?

  hdrs=$(curl -sI "http://localhost:${HTTP_PORT}/" 2>/dev/null)
  echo "$hdrs" | grep -qi 'X-Frame-Options' && echo "$hdrs" | grep -qi 'X-Content-Type-Options' \
    && ! echo "$hdrs" | grep -qi 'Apache/[0-9]'
  result SEC-04 "Web : en-têtes de sécurité présents, version masquée" $?

  # SNMP v1/v2c doit être refusé (timeout attendu depuis un client jetable)
  v2c=$(docker run --rm --network "$SERVICES_NET" alpine:3.20 sh -c '
    apk add -q --no-cache net-snmp-tools >/dev/null 2>&1
    snmpget -v2c -c public -t 2 -r 0 snmp sysDescr.0 2>&1' )
  ! echo "$v2c" | grep -q "STRING\|INTEGER\|OID"
  result SEC-05 "SNMP : v1/v2c (communauté) refusé" $?

  # SNMPv3 authPriv doit fonctionner pour l'utilisateur légitime
  docker exec snmp snmpget -v3 -l authPriv -u "$SNMP_USER" -a SHA -A "$SNMP_AUTH_PASS" \
    -x AES -X "$SNMP_PRIV_PASS" 127.0.0.1 sysUpTime.0 >/dev/null 2>&1
  result SEC-06 "SNMP : v3 authPriv (SHA/AES) fonctionne" $?

  # ============================ Détection (DET) ============================
  section "Détection Suricata (DET)"
  docker exec suricata sh -c 'pgrep -f suricata >/dev/null' 2>/dev/null \
    && docker exec suricata grep -q "signatures processed" /var/log/suricata/suricata.log 2>/dev/null
  result DET-01 "Suricata tourne et a chargé ses règles" $?

  SIG=1000025  # "acces a un fichier sensible" déclenché par une requête sur /.env
  count_sig() { docker exec suricata sh -c "grep -c $SIG /var/log/suricata/fast.log 2>/dev/null; true" | tr -dc '0-9'; }
  before=$(count_sig); before=${before:-0}
  curl -s -o /dev/null "http://localhost:${HTTP_PORT}/.env" 2>/dev/null
  after=$before
  for _ in $(seq 1 20); do
    after=$(count_sig); after=${after:-0}
    [[ "$after" -gt "$before" ]] && break
    sleep 1
  done
  [[ "$after" -gt "$before" ]]
  result DET-02 "Une attaque web déclenche une alerte Suricata" $? "alertes ${before} -> ${after}"

  # ============================ Observabilité (OBS) ============================
  section "Observabilité (OBS)"
  n=$(prom_val 'count(nsExtendResult)')
  [[ -n "$n" && "$n" -ge 3 ]] 2>/dev/null
  result OBS-01 "Prometheus collecte l'état des services (SNMP)" $? "séries=${n:-0}"

  up=$(prom_val 'up{job="snmp"}')
  [[ "$up" == "1" ]]
  result OBS-02 "La cible SNMP est joignable par Prometheus" $?

  c=0
  for _ in $(seq 1 10); do
    c=$(loki_count 'sum(count_over_time({job="suricata", event_type="alert"}[10m]))')
    [[ "$c" -gt 0 ]] && break; sleep 1
  done
  [[ "$c" -gt 0 ]]
  result OBS-03 "Les alertes Suricata sont visibles dans Loki/Grafana" $? "alertes(10min)=$c"

  code=$(curl -s -o /dev/null -w '%{http_code}' "$GRAF/api/health" 2>/dev/null)
  [[ "$code" == "200" ]]
  result OBS-04 "Grafana est en service" $? "code=$code"

  # ============================ Bilan ============================
  total=$((pass+fail))
  echo
  if [[ "$fail" -eq 0 ]]; then
    printf '%s RÉSULTAT : %d/%d tests réussis — OK %s\n' "$G" "$pass" "$total" "$N"
  else
    printf '%s RÉSULTAT : %d/%d réussis, %d en échec — KO %s\n' "$R" "$pass" "$total" "$fail" "$N"
  fi
}

show_creds() {
  local mask=cat
  [[ "$SHOW_SECRETS" == no ]] && mask='sed "s/./*/g"'
  m() { if [[ "$SHOW_SECRETS" == no ]]; then printf '********'; else printf '%s' "$1"; fi; }

  section "Accès aux services (source : scripts/.env)"
  printf '%s%-22s %-46s %-12s %s%s\n' "$Y" "Service" "URL / commande" "Identifiant" "Mot de passe" "$N"
  printf '%-22s %-46s %-12s %s\n' "Web (Apache)" "http://localhost:${HTTP_PORT}/" "—" "—"
  printf '%-22s %-46s %-12s %s\n' "SFTPGo (admin)" "http://localhost:${HTTP_PORT}/sftpgo/web/admin" "${SFTPGO_ADMIN_USER}" "$(m "$SFTPGO_ADMIN_PASSWORD")"
  printf '%-22s %-46s %-12s %s\n' "SFTP (contenu web)" "sftp -P ${SFTP_PORT} ${SFTP_WEB_USER}@localhost" "${SFTP_WEB_USER}" "$(m "$SFTP_WEB_PASSWORD")"
  printf '%-22s %-46s %-12s %s\n' "SSH" "ssh -i services/ssh/id_rsa -p ${SSH_PORT} ${SSH_USER}@localhost" "${SSH_USER}" "clé SSH (pas de mot de passe)"
  printf '%-22s %-46s %-12s %s\n' "Grafana" "http://localhost:${GRAFANA_PORT}/" "${GRAFANA_ADMIN_USER}" "$(m "$GRAFANA_ADMIN_PASSWORD")"
  echo
  printf '%s%-22s %-46s %-12s %s%s\n' "$Y" "SNMP v3 (authPriv)" "localhost:${SNMP_PORT}/udp — SHA + AES" "${SNMP_USER}" "" "$N"
  printf '%-22s auth : %-39s priv : %s\n' "" "$(m "$SNMP_AUTH_PASS")" "$(m "$SNMP_PRIV_PASS")"
  [[ "$SHOW_SECRETS" == no ]] && echo "  (mots de passe masqués : relancez sans --no-secrets pour les voir)"
}

if [[ "$CREDS_ONLY" == yes ]]; then
  show_creds
  exit 0
fi

run_tests
show_creds
[[ "$fail" -eq 0 ]]
