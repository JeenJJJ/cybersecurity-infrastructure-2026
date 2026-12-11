#!/bin/bash
# Construit la ligne de commande Suricata à partir des variables d'environnement
set -e
exec /docker-entrypoint.sh \
  -i "${SURICATA_IFACE}" \
  -k none \
  -S /opt/cyberinfra/rules/local.rules \
  --set "vars.address-groups.HOME_NET=[${HOME_NET}]" \
  --set "vars.address-groups.MONITOR_NET=[${MONITOR_NET}]" \
  --set "stats.interval=3600" \
  "$@"
