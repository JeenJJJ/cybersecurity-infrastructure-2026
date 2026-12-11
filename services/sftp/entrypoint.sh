#!/bin/sh
# Crée l'utilisateur SFTP "webmaster" (dépôt des fichiers du site) au démarrage
set -e
: "${SFTP_WEB_USER:=webmaster}"
: "${SFTP_WEB_PASSWORD:?SFTP_WEB_PASSWORD doit être défini}"
: "${SFTPGO_DEFAULT_ADMIN_PASSWORD:?SFTPGO_DEFAULT_ADMIN_PASSWORD doit être défini}"

DUMP=/tmp/initial-users.json
cat > "$DUMP" <<JSON
{
  "users": [
    {
      "id": 1,
      "status": 1,
      "username": "${SFTP_WEB_USER}",
      "password": "${SFTP_WEB_PASSWORD}",
      "home_dir": "/srv/sftpgo/web",
      "permissions": { "/": ["*"] },
      "filters": { "denied_protocols": ["FTP", "DAV"] }
    }
  ],
  "version": 15
}
JSON
chmod 600 "$DUMP"

export SFTPGO_LOADDATA_FROM="$DUMP"
exec sftpgo serve
