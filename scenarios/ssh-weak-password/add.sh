#!/usr/bin/env bash
# VULN SSH-01 : active l'authentification par mot de passe + mot de passe faible sur le compte admin.
# Écart par rapport au durcissement : sshd n'accepte normalement QUE la clé publique.
source "$(dirname "$0")/../lib.sh"
require_running ssh

WEAK_PASS="${1:-Password123}"

step "Introduction de la vulnérabilité SSH-01 (authentification par mot de passe faible)"
docker exec ssh sh -c "
  set -e
  sed -i 's/^PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
  sed -i 's/^AuthenticationMethods publickey/AuthenticationMethods publickey password/' /etc/ssh/sshd_config
  sed -i 's/^PermitRootLogin no/PermitRootLogin no/' /etc/ssh/sshd_config
  echo '${SSH_USER}:${WEAK_PASS}' | chpasswd
  kill -HUP 1   # sshd est le PID 1 du conteneur : relit sa configuration
" || fail "Modification de sshd échouée"

ok "PasswordAuthentication = yes, mot de passe de '${SSH_USER}' = '${WEAK_PASS}'"
info "Exploiter   : ./scenarios/ssh-weak-password/exploit.sh"
info "Restaurer   : ./scenarios/ssh-weak-password/restore.sh"
