#!/usr/bin/env bash
# Arrête toute l'infrastructure (services, Suricata, supervision)
#
# Usage : ./stop.sh [options]
#   (sans option)  arrête et supprime les conteneurs et réseaux ; les données sont conservées
#   --purge        supprime aussi les volumes : contenu du site, base SFTPGo, logs Suricata/SNMP,
#                  données Grafana, Prometheus et Loki (confirmation demandée)
#   --images       supprime aussi les images construites localement (cyberinfra-*)
#   -y, --yes      ne pas demander de confirmation pour --purge
#   -h, --help     affiche cette aide
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"
PROJECT="cyberinfra"

info() { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

PURGE=no; IMAGES=no; YES=no
for arg in "$@"; do
  case "$arg" in
    --purge)   PURGE=yes ;;
    --images)  IMAGES=yes ;;
    -y|--yes)  YES=yes ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) fail "Option inconnue : $arg (voir --help)" ;;
  esac
done

command -v docker >/dev/null || fail "Docker n'est pas installé."
docker info >/dev/null 2>&1   || fail "Le démon Docker ne tourne pas."

if [[ "$PURGE" == yes && "$YES" != yes ]]; then
  warn "--purge supprime définitivement les données : site web, comptes SFTPGo, logs, historique Grafana/Prometheus/Loki."
  read -r -p "Confirmer la suppression des volumes ? [o/N] " answer
  [[ "$answer" =~ ^[oOyY]$ ]] || { info "Annulé, rien n'a été arrêté."; exit 0; }
fi

# Arrêt des conteneurs et suppression des réseaux du projet.
# Avec le .env on passe par le fichier compose ; sans lui, par le nom du projet.
info "Arrêt des conteneurs du projet $PROJECT"
if [[ -f "$ENV_FILE" ]]; then
  docker compose -f "$SCRIPT_DIR/docker-compose.yml" --env-file "$ENV_FILE" down --remove-orphans
else
  docker compose -p "$PROJECT" down --remove-orphans
fi

if [[ "$PURGE" == yes ]]; then
  volumes=$(docker volume ls -q --filter "label=com.docker.compose.project=$PROJECT")
  if [[ -n "$volumes" ]]; then
    info "Suppression des volumes :"
    echo "$volumes" | sed 's/^/    /'
    echo "$volumes" | xargs docker volume rm >/dev/null
  else
    info "Aucun volume à supprimer."
  fi
fi

if [[ "$IMAGES" == yes ]]; then
  images=$(docker images -q --filter "reference=$PROJECT-*" | sort -u)
  if [[ -n "$images" ]]; then
    info "Suppression des images construites ($PROJECT-*)"
    echo "$images" | xargs docker rmi -f >/dev/null
  else
    info "Aucune image $PROJECT-* à supprimer."
  fi
fi

remaining=$(docker ps -aq --filter "label=com.docker.compose.project=$PROJECT")
[[ -z "$remaining" ]] || fail "Des conteneurs du projet existent encore : $(docker ps -a --filter "label=com.docker.compose.project=$PROJECT" --format '{{.Names}}' | tr '\n' ' ')"

ok "Infrastructure arrêtée.$([[ "$PURGE" == yes ]] && echo ' Volumes supprimés.' || echo ' Données conservées (relancer : ./scripts/start.sh).')"
