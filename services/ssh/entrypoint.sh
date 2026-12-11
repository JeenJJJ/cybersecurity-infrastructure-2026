#!/bin/sh
set -e
# Clés d'hôte générées au premier démarrage (jamais embarquées dans l'image)
ssh-keygen -A >/dev/null
exec /usr/sbin/sshd -D -e
