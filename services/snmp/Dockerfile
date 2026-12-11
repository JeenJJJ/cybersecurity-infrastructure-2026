# Supervision SNMP (v3 authPriv) des services apache, ssh et sftp
FROM alpine:3.20

RUN apk add --no-cache net-snmp net-snmp-tools \
 && mkdir -p /var/lib/net-snmp /var/log/snmp

COPY config/snmpd.conf /etc/snmp/snmpd.conf
COPY check_service.sh /usr/local/bin/check_service.sh
COPY monitor.sh /usr/local/bin/monitor.sh
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /usr/local/bin/check_service.sh /usr/local/bin/monitor.sh /entrypoint.sh

EXPOSE 161/udp
HEALTHCHECK --interval=30s --timeout=5s CMD pgrep snmpd >/dev/null || exit 1
ENTRYPOINT ["/entrypoint.sh"]
