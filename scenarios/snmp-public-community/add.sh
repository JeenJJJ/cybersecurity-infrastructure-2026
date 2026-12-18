#!/usr/bin/env bash
# VULN SNMP-01 : active la communauté SNMP v2c "public" en lecture.
# Écart : l'agent n'accepte normalement QUE SNMPv3 authPriv (aucune communauté).
source "$(dirname "$0")/../lib.sh"
require_running snmp

COMMUNITY="${1:-public}"

step "Introduction de la vulnérabilité SNMP-01 (communauté v2c '${COMMUNITY}')"
docker exec snmp sh -c "
  set -e
  grep -q '^rocommunity ${COMMUNITY}' /etc/snmp/snmpd.conf || echo 'rocommunity ${COMMUNITY}' >> /etc/snmp/snmpd.conf
  kill -HUP 1   # snmpd est le PID 1 du conteneur : relit sa configuration
" || fail "Modification de snmpd échouée"

ok "Communauté v2c '${COMMUNITY}' active en lecture seule."
info "Exploiter : ./scenarios/snmp-public-community/exploit.sh"
info "Restaurer : ./scenarios/snmp-public-community/restore.sh"
