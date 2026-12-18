#!/usr/bin/env bash
# RESTAURATION SFTP-01 : supprime le compte faible via l'API SFTPGo.
# (Le compte est stocké dans le volume sftpgo_data : une recréation ne suffirait pas.)
source "$(dirname "$0")/../lib.sh"
require_running sftp

GUEST_USER="${1:-guest}"

step "Restauration SFTP-01 : suppression du compte '${GUEST_USER}'"

RESP=$(sftpgo_api DELETE "users/${GUEST_USER}")
[[ "$RESP" == "TOKEN_FAIL" ]] && fail "Impossible d'obtenir un jeton admin SFTPGo."

# Vérification : le compte ne doit plus pouvoir se connecter
RES=$(docker run --rm --network "$SERVICES_NET" -e U="$GUEST_USER" -e P="${GUEST_PASS:-guest}" alpine:3.20 sh -c '
  apk add -q --no-cache openssh-client sshpass >/dev/null 2>&1
  echo bye | sshpass -p "$P" sftp -oBatchMode=no -oStrictHostKeyChecking=no -oUserKnownHostsFile=/dev/null \
    -oConnectTimeout=5 -P 2022 "$U@sftp" 2>&1 || true')

if echo "$RES" | grep -q "Connected to sftp"; then
  warn "Le compte '${GUEST_USER}' se connecte encore — suppression incomplète : $RES"
else
  ok "Compte '${GUEST_USER}' supprimé : connexion de nouveau refusée."
fi
info "Compte légitime 'webmaster' (confiné à /srv/sftpgo/web) inchangé."
