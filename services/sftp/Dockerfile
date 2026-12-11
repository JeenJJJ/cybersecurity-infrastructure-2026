# Serveur SFTP (SFTPGo) : stockage des fichiers du site web servi par Apache
FROM drakkan/sftpgo:v2-alpine

USER root
COPY entrypoint.sh /usr/local/bin/sftp-entrypoint.sh
COPY config/default-index.html /srv/sftpgo/web/index.html
# Le dossier "web" est partagé (volume) avec Apache : propriétaire = sftpgo
RUN chmod +x /usr/local/bin/sftp-entrypoint.sh \
 && chown -R sftpgo:sftpgo /srv/sftpgo/web
USER sftpgo

# Web admin / web client exposés UNIQUEMENT via Apache (reverse proxy /sftpgo)
ENV SFTPGO_HTTPD__WEB_ROOT=/sftpgo \
    SFTPGO_HTTPD__BINDINGS__0__PORT=8080 \
    SFTPGO_SFTPD__BINDINGS__0__PORT=2022 \
    SFTPGO_SFTPD__MAX_AUTH_TRIES=3 \
    SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true \
    SFTPGO_LOADDATA_MODE=1 \
    SFTPGO_LOADDATA_CLEAN=0

EXPOSE 2022 8080
HEALTHCHECK --interval=30s --timeout=5s CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1
ENTRYPOINT ["/usr/local/bin/sftp-entrypoint.sh"]
