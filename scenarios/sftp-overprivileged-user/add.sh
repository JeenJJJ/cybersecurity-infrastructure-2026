#!/usr/bin/env bash
# VULN SFTP-01 : crée un compte SFTP faible ("guest"/"guest") dont le dossier racine est "/"
# (aucun confinement). Écart : le compte légitime "webmaster" est limité à /srv/sftpgo/web.
source "$(dirname "$0")/../lib.sh"
require_running sftp

GUEST_USER="${1:-guest}"
GUEST_PASS="${2:-guest}"

step "Introduction de la vulnérabilité SFTP-01 (compte '${GUEST_USER}' faible, home = /)"

JSON="{\"username\":\"${GUEST_USER}\",\"password\":\"${GUEST_PASS}\",\"home_dir\":\"/\",\"status\":1,\"permissions\":{\"/\":[\"*\"]}}"
RESP=$(sftpgo_api POST users "$JSON")
[[ "$RESP" == "TOKEN_FAIL" ]] && fail "Impossible d'obtenir un jeton admin SFTPGo (vérifier scripts/.env)."

if echo "$RESP" | grep -q "\"username\":\"${GUEST_USER}\""; then
  ok "Compte '${GUEST_USER}' créé (mot de passe '${GUEST_PASS}', dossier racine = /)."
elif echo "$RESP" | grep -qi "already exist"; then
  ok "Compte '${GUEST_USER}' déjà présent."
else
  fail "Création échouée : $RESP"
fi
info "Exploiter : ./scenarios/sftp-overprivileged-user/exploit.sh"
info "Restaurer : ./scenarios/sftp-overprivileged-user/restore.sh"
