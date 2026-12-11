#!/bin/sh
set -e
: "${SNMP_USER:=monitor}"
: "${SNMP_AUTH_PASS:?SNMP_AUTH_PASS doit être défini (8 caractères min.)}"
: "${SNMP_PRIV_PASS:?SNMP_PRIV_PASS doit être défini (8 caractères min.)}"

sed -i "s/__SNMP_USER__/${SNMP_USER}/" /etc/snmp/snmpd.conf

# Création de l'utilisateur SNMPv3 (SHA + AES) dans le fichier persistant
if ! grep -q "usmUser" /var/lib/net-snmp/snmpd.conf 2>/dev/null; then
  echo "createUser ${SNMP_USER} SHA \"${SNMP_AUTH_PASS}\" AES \"${SNMP_PRIV_PASS}\"" \
    >> /var/lib/net-snmp/snmpd.conf
fi

# Boucle de supervision (interroge l'agent en SNMPv3 et journalise l'état)
/usr/local/bin/monitor.sh &

exec snmpd -f -Lo
