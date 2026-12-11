# cybersecurity-infrastructure-2026

Reproducible cybersecurity infrastructure using VirtualBox and Docker

Infrastructure de services conteneurisés et durcis : un serveur Web Apache dont le contenu est déposé via un serveur SFTP (SFTPGo), un serveur SSH accessible uniquement par clé, et une supervision SNMPv3 des trois services.

![Architecture](schema/architecture.svg)

Détail des flux et version Mermaid modifiable : [schema/README.md](schema/README.md)

## Services

| Conteneur | Image de base | Rôle | Port hôte |
|---|---|---|---|
| `apache` | `httpd:2.4-alpine` | Sert le site stocké sur le serveur SFTP (volume `web_data` en lecture seule) et publie l'interface SFTPGo sur `/sftpgo` | `8080/tcp` |
| `sftp` | `drakkan/sftpgo:v2-alpine` | Serveur SFTP : l'utilisateur `webmaster` dépose les fichiers du site | `2022/tcp` |
| `ssh` | `alpine:3.20` + OpenSSH | Accès administrateur, authentification par clé publique `services/ssh/id_rsa.pub` uniquement | `2222/tcp` |
| `snmp` | `alpine:3.20` + net-snmp | Agent SNMPv3 qui vérifie l'état de apache, ssh et sftp et le journalise toutes les 30 s | `10161/udp` |

## Démarrage rapide

Prérequis : Docker avec Docker Compose v2, et une paire de clés dans `services/ssh/` :

```bash
ssh-keygen -t rsa -b 4096 -f services/ssh/id_rsa   # seulement si la paire n'existe pas encore
./scripts/start.sh                                 # construit et lance l'ensemble
```

Au premier lancement, `start.sh` génère `scripts/.env` avec des mots de passe aléatoires (admin SFTPGo, utilisateur SFTP, identifiants SNMPv3). Ce fichier n'est pas versionné.

| Commande | Effet |
|---|---|
| `./scripts/start.sh` ou `up` | Construit les images, démarre les conteneurs et affiche l'état SNMP |
| `./scripts/start.sh down` | Arrête et supprime les conteneurs (les volumes sont conservés) |
| `./scripts/start.sh restart` | `down` puis `up` |
| `./scripts/start.sh status` | État des conteneurs |
| `./scripts/start.sh logs [service]` | Suit les logs (ex. `logs snmp`) |
| `./scripts/start.sh check` | Interroge l'agent SNMPv3 sur l'état des 3 services |

## Accès

| Service | Commande / URL |
|---|---|
| Site web | http://localhost:8080/ |
| Administration SFTPGo | http://localhost:8080/sftpgo/web/admin |
| Dépôt de fichiers du site | `sftp -P 2022 webmaster@localhost` |
| SSH | `ssh -i services/ssh/id_rsa -p 2222 admin@localhost` |
| SNMPv3 | `snmpwalk -v3 -l authPriv -u monitor -a SHA -A <auth> -x AES -X <priv> localhost:10161 NET-SNMP-EXTEND-MIB::nsExtendOutput1Line` |

Les mots de passe sont dans `scripts/.env`. Les ports se changent dans ce même fichier.

## Sécurité

- **SSH** : clé publique seule (`PasswordAuthentication no`), `PermitRootLogin no`, un seul utilisateur autorisé, algorithmes modernes (curve25519, chacha20/AES-GCM), redirections désactivées. Les clés d'hôte sont générées au démarrage, jamais embarquées dans l'image. La clé privée ne quitte pas l'hôte.
- **SNMP** : v1/v2c désactivés, aucune communauté ; SNMPv3 `authPriv` uniquement (SHA + AES).
- **Apache** : `ServerTokens Prod`, signature et `TRACE` désactivés, pas d'index de répertoires, fichiers cachés refusés, en-têtes `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`. Le contenu est monté en lecture seule.
- **SFTPGo** : l'interface web n'est pas publiée directement, elle passe par Apache ; FTP et WebDAV refusés pour `webmaster` ; 3 tentatives d'authentification maximum.
- **Secrets** : générés aléatoirement dans `scripts/.env` ; `.env` et `id_rsa` sont exclus par `.gitignore`.

## Arborescence

```
cybersecurity-infrastructure-2026/
├── README.md
├── schema/                 # schéma d'architecture (SVG + Mermaid)
├── services/
│   ├── apache/             # Dockerfile + conf/security.conf
│   ├── sftp/               # Dockerfile SFTPGo + entrypoint (création de webmaster)
│   ├── ssh/                # Dockerfile + sshd_config + id_rsa.pub
│   └── snmp/               # Dockerfile + snmpd.conf + scripts de contrôle et de suivi
├── scripts/
│   ├── docker-compose.yml  # orchestration des 4 services
│   └── start.sh            # script de lancement
├── docs/
│   ├── architecture/
│   ├── risk-analysis/
│   └── security/
├── infrastructure/
│   ├── pfsense/
│   └── suricata/
├── monitoring/
│   └── grafana/
├── tests/
└── .github/
    └── workflows/
```
