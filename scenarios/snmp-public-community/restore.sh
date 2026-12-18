#!/usr/bin/env bash
# RESTAURATION SNMP-01 : recrée le conteneur snmp depuis son image saine
# (snmpd.conf sans communauté, SNMPv3 authPriv uniquement).
source "$(dirname "$0")/../lib.sh"

step "Restauration SNMP-01"
recreate_from_image snmp

# Laisse le temps à l'agent et à l'utilisateur v3 de se réinitialiser
sleep 3
RES=$(docker run --rm --network "$SERVICES_NET" alpine:3.20 sh -c '
  apk add -q --no-cache net-snmp-tools >/dev/null 2>&1
  snmpget -v2c -c public -t 2 -r 0 snmp 1.3.6.1.2.1.1.1.0 2>&1 || true')

if echo "$RES" | grep -qiE "Timeout|No Response"; then
  ok "SNMP v2c de nouveau refusé. SNMPv3 authPriv uniquement rétabli."
else
  warn "Vérification inattendue : $RES"
fi
info "Contrôle complet : ./scripts/validate.sh | grep SEC-05"
