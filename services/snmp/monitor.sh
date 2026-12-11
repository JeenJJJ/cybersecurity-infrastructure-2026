#!/bin/sh
# Interroge périodiquement l'agent SNMP et journalise l'état des 3 services
INTERVAL="${MONITOR_INTERVAL:-30}"
LOG=/var/log/snmp/services.log
sleep 5
while true; do
  line="$(date '+%Y-%m-%d %H:%M:%S')"
  for svc in apache ssh sftp; do
    state=$(snmpget -v3 -l authPriv -u "$SNMP_USER" -a SHA -A "$SNMP_AUTH_PASS" \
              -x AES -X "$SNMP_PRIV_PASS" -Oqv 127.0.0.1 \
              "NET-SNMP-EXTEND-MIB::nsExtendOutput1Line.\"$svc\"" 2>/dev/null | tr -d '"')
    line="$line ${svc}=${state:-NO_RESPONSE}"
  done
  echo "[monitor] $line" | tee -a "$LOG"
  sleep "$INTERVAL"
done
