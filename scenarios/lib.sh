#!/usr/bin/env bash
# Bibliothèque commune aux scénarios de vulnérabilité (add / exploit / restore).
# À sourcer en début de chaque script : source "$(dirname "$0")/../lib.sh"
#
# AVERTISSEMENT : ces scripts dégradent volontairement la sécurité de l'infrastructure.
# Ils sont réservés au LAB isolé de ce projet et à ses propres conteneurs. Ne jamais
# les exécuter contre un système que vous n'êtes pas explicitement autorisé à tester.
set -uo pipefail

SCENARIO_DIR="$(cd "$(dirname "${BASH_SOURCE[1]}")" && pwd)"
ROOT_DIR="$(cd "$SCENARIO_DIR/../.." && pwd)"
SCRIPTS_DIR="$ROOT_DIR/scripts"
ENV_FILE="$SCRIPTS_DIR/.env"
COMPOSE_FILE="$SCRIPTS_DIR/docker-compose.yml"
SERVICES_NET="cyberinfra_services_net"

if [[ -t 1 ]]; then
  G=$'\033[1;32m'; R=$'\033[1;31m'; B=$'\033[1;34m'; Y=$'\033[1;33m'; N=$'\033[0m'
else G=""; R=""; B=""; Y=""; N=""; fi

step() { printf '%s\n-- %s%s\n' "$B" "$1" "$N"; }
ok()   { printf '%s[ OK ]%s %s\n' "$G" "$N" "$*"; }
warn() { printf '%s[WARN]%s %s\n' "$Y" "$N" "$*"; }
info() { printf '%s[INFO]%s %s\n' "$B" "$N" "$*"; }
fail() { printf '%s[FAIL]%s %s\n' "$R" "$N" "$*" >&2; exit 1; }

[[ -f "$ENV_FILE" ]] || fail "scripts/.env introuvable. Lancez d'abord ./scripts/start.sh"
set -a; source "$ENV_FILE"; set +a

command -v docker >/dev/null || fail "Docker n'est pas disponible."
docker info >/dev/null 2>&1 || fail "Le démon Docker ne tourne pas."

dc() { docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" "$@"; }

# Vérifie qu'un conteneur du projet tourne
require_running() {
  docker ps --filter "label=com.docker.compose.project=cyberinfra" --filter "name=^$1$" -q | grep -q . \
    || fail "Le conteneur '$1' ne tourne pas. Lancez ./scripts/start.sh"
}

# Recrée un service depuis son image (configuration saine versionnée) et attend qu'il soit sain
recreate_from_image() {
  local svc="$1"
  info "Recréation de '$svc' depuis l'image saine..."
  dc up -d --force-recreate --no-deps "$svc" >/dev/null 2>&1 || fail "Échec de la recréation de $svc"
  for _ in $(seq 1 30); do
    local health
    health=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$svc" 2>/dev/null)
    [[ "$health" == healthy || "$health" == none ]] && break
    sleep 1
  done
}

# Demande confirmation, sauf si -y / --yes est passé en argument du script
confirm() {
  for a in "$@"; do [[ "$a" == "-y" || "$a" == "--yes" ]] && return 0; done
  read -r -p "${Y}$1${N} [o/N] " rep
  [[ "$rep" =~ ^[oOyY]$ ]] || { info "Annulé."; exit 0; }
}

# Appel de l'API admin SFTPGo. Le jeton JWT étant lié à l'IP qui le demande, on obtient
# le jeton ET on fait l'appel depuis le même conteneur jetable (sur le réseau des services).
#   sftpgo_api MÉTHODE CHEMIN [CORPS_JSON]   (CHEMIN relatif à /api/v2, ex. "users")
sftpgo_api() {
  docker run --rm --network "$SERVICES_NET" \
    -e AU="${SFTPGO_ADMIN_USER}" -e AP="${SFTPGO_ADMIN_PASSWORD}" \
    -e M="$1" -e PATHV="$2" -e BODY="${3:-}" alpine:3.20 sh -c '
      apk add -q --no-cache curl >/dev/null 2>&1
      T=$(curl -s -u "$AU:$AP" http://sftp:8080/api/v2/token \
            | sed -n "s/.*\"access_token\":\"\([^\"]*\)\".*/\1/p")
      [ -n "$T" ] || { echo "TOKEN_FAIL"; exit 1; }
      if [ -n "$BODY" ]; then
        curl -s -X "$M" -H "Authorization: Bearer $T" -H "Content-Type: application/json" \
             --data "$BODY" "http://sftp:8080/api/v2/$PATHV"
      else
        curl -s -X "$M" -H "Authorization: Bearer $T" "http://sftp:8080/api/v2/$PATHV"
      fi'
}
