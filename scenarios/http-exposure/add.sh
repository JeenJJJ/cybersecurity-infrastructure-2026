#!/usr/bin/env bash
# VULN HTTP-01 : active le listing de répertoire (Options +Indexes), autorise les fichiers
# cachés, et dépose un faux fichier de secrets .env dans la racine web.
# Écart : Apache interdit normalement l'indexation et l'accès aux fichiers commençant par un point.
source "$(dirname "$0")/../lib.sh"
require_running apache
require_running sftp

step "Introduction de la vulnérabilité HTTP-01 (listing + fichier .env exposé)"

# 1) Relâchement de la configuration Apache (couche inscriptible du conteneur)
docker exec apache sh -c "
  set -e
  sed -i 's/Options -Indexes +FollowSymLinks/Options +Indexes +FollowSymLinks/' /usr/local/apache2/conf/extra/security.conf
  sed -i 's/Require all denied/Require all granted/' /usr/local/apache2/conf/extra/security.conf
  httpd -k graceful
" || fail "Modification d'Apache échouée"

# 2) Dépôt d'un faux fichier de secrets + d'un dossier "backups" indexable (côté serveur SFTP)
docker exec sftp sh -c 'cat > /srv/sftpgo/web/.env <<EOF
# FICHIER DE DEMONSTRATION — SECRETS FICTIFS POUR LE LAB
DB_HOST=db.internal.lab
DB_USER=app
DB_PASSWORD=LAB-FAKE-7f3a9c21
API_TOKEN=LAB-FAKE-TOKEN-do-not-use
EOF
mkdir -p /srv/sftpgo/web/backups
echo "-- sauvegarde fictive de LAB --" > /srv/sftpgo/web/backups/db-dump.sql
echo "note interne de demonstration"   > /srv/sftpgo/web/backups/notes.txt
chown -R sftpgo:sftpgo /srv/sftpgo/web/.env /srv/sftpgo/web/backups' || fail "Dépôt des fichiers échoué"

ok "Listing de répertoire activé et /.env accessible."
info "Exploiter : ./scenarios/http-exposure/exploit.sh"
info "Restaurer : ./scenarios/http-exposure/restore.sh"
