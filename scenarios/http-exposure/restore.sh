#!/usr/bin/env bash
# RESTAURATION HTTP-01 : recrée Apache depuis son image saine (Options -Indexes, fichiers
# cachés refusés) et supprime le faux fichier .env déposé dans le volume web.
source "$(dirname "$0")/../lib.sh"

step "Restauration HTTP-01"

# Le fichier .env est dans le volume web_data (persistant) : suppression explicite.
if docker ps --filter "name=^sftp$" -q | grep -q .; then
  docker exec sftp sh -c 'rm -rf /srv/sftpgo/web/.env /srv/sftpgo/web/backups' && info "Fichiers de démonstration supprimés du volume web."
else
  warn "Conteneur sftp absent : supprimez /srv/sftpgo/web/.env manuellement."
fi

recreate_from_image apache

CODE=$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:${HTTP_PORT}/.env")
LIST=$(curl -s "http://localhost:${HTTP_PORT}/" | grep -ci "Index of")
if [[ "$CODE" != "200" && "$LIST" == "0" ]]; then
  ok "Listing désactivé et /.env non accessible (HTTP $CODE). Durcissement rétabli."
else
  warn "Vérification inattendue : /.env=$CODE, listing=$LIST"
fi
info "Contrôle complet : ./scripts/validate.sh | grep SEC-04"
