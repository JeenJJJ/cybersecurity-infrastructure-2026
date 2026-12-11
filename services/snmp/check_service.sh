#!/bin/sh
# Vérifie un service et affiche "UP" ou "DOWN" (exposé via NET-SNMP-EXTEND-MIB)
case "$1" in
  apache)
    wget -q -T 3 -O /dev/null "http://${APACHE_HOST:-apache}/" && { echo UP; exit 0; } ;;
  ssh)
    # Vérifie la bannière SSH (et pas seulement le port ouvert)
    echo | nc -w 3 "${SSH_HOST:-ssh}" 22 2>/dev/null | grep -q '^SSH-2.0' && { echo UP; exit 0; } ;;
  sftp)
    echo | nc -w 3 "${SFTP_HOST:-sftp}" 2022 2>/dev/null | grep -q '^SSH-2.0' && { echo UP; exit 0; } ;;
  *)
    echo "UNKNOWN"; exit 3 ;;
esac
echo DOWN
exit 2
