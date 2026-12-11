# Service SSH : authentification UNIQUEMENT par la clé publique id_rsa.pub du dossier
FROM alpine:3.20

ARG SSH_USER=admin

RUN apk add --no-cache openssh-server \
 && adduser -D -s /bin/sh "${SSH_USER}" \
 # Compte sans mot de passe utilisable ('*') mais non verrouillé ('!'), sinon sshd refuse la clé
 && echo "${SSH_USER}:*" | chpasswd -e \
 && mkdir -p "/home/${SSH_USER}/.ssh" \
 && rm -f /etc/ssh/ssh_host_*

# Seule la clé PUBLIQUE entre dans l'image (la clé privée reste sur l'hôte)
COPY id_rsa.pub /home/${SSH_USER}/.ssh/authorized_keys
COPY config/sshd_config /etc/ssh/sshd_config
COPY entrypoint.sh /entrypoint.sh

RUN chown -R "${SSH_USER}:${SSH_USER}" "/home/${SSH_USER}/.ssh" \
 && chmod 700 "/home/${SSH_USER}/.ssh" \
 && chmod 600 "/home/${SSH_USER}/.ssh/authorized_keys" \
 && sed -i "s/__SSH_USER__/${SSH_USER}/" /etc/ssh/sshd_config \
 && chmod +x /entrypoint.sh

EXPOSE 22
HEALTHCHECK --interval=30s --timeout=5s CMD nc -z 127.0.0.1 22 || exit 1
ENTRYPOINT ["/entrypoint.sh"]
