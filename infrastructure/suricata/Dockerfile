# IDS Suricata : analyse le trafic du réseau des services (ssh, web, sftp, snmp)
# Lancé en network_mode: host pour capturer sur le pont Docker "br-cyberinfra"
FROM jasonish/suricata:8.0

# Hors de /etc/suricata : ce dossier est un VOLUME de l'image de base et masquerait les mises à jour
COPY rules/local.rules /opt/cyberinfra/rules/local.rules
COPY entrypoint.sh /usr/local/bin/suricata-entrypoint.sh
RUN chmod +x /usr/local/bin/suricata-entrypoint.sh

ENV SURICATA_IFACE=br-cyberinfra \
    HOME_NET=172.30.10.0/24 \
    MONITOR_NET=172.30.10.13,172.30.10.20

HEALTHCHECK --interval=30s --timeout=5s CMD pgrep -x Suricata-Main >/dev/null || pgrep suricata >/dev/null || exit 1
ENTRYPOINT ["/usr/local/bin/suricata-entrypoint.sh"]
