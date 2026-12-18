#!/usr/bin/env bash
# RESTAURATION SSH-01 : recrée le conteneur ssh depuis son image saine (sshd_config durci,
# aucun mot de passe utilisable). Retour à l'état versionné de référence.
source "$(dirname "$0")/../lib.sh"

step "Restauration SSH-01"
recreate_from_image ssh

# Vérification : le mot de passe doit de nouveau être refusé
RES=$(docker run --rm --network "$SERVICES_NET" -e U="$SSH_USER" alpine:3.20 sh -c '
  apk add -q --no-cache openssh-client sshpass >/dev/null 2>&1
  sshpass -p "Password123" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o PreferredAuthentications=password -o ConnectTimeout=4 "$U@ssh" true 2>&1 || true')

if echo "$RES" | grep -q "Permission denied"; then
  ok "Authentification par mot de passe de nouveau refusée. Durcissement rétabli."
else
  warn "Vérification inattendue : $RES"
fi
info "Contrôle complet : ./scripts/validate.sh | grep SEC-02"
