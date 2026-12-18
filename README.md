# cybersecurity-infrastructure-2026

Reproducible cybersecurity infrastructure using VirtualBox and Docker

Infrastructure de services conteneurisés et durcis : un serveur Web Apache dont le contenu est déposé via un serveur SFTP (SFTPGo), un serveur SSH accessible uniquement par clé, une supervision SNMPv3 des trois services, un IDS Suricata qui analyse tout le trafic, et un tableau de bord Grafana qui réunit l'état des services (SNMP) et les alertes de sécurité (Suricata).

![Architecture](schema/architecture.svg)

Détail des flux et version Mermaid modifiable : [schema/README.md](schema/README.md)

## Services

| Conteneur | Image de base | Rôle | Port hôte |
|---|---|---|---|
| `apache` | `httpd:2.4-alpine` | Sert le site stocké sur le serveur SFTP (volume `web_data` en lecture seule) et publie l'interface SFTPGo sur `/sftpgo` | `8080/tcp` |
| `sftp` | `drakkan/sftpgo:v2-alpine` | Serveur SFTP : l'utilisateur `webmaster` dépose les fichiers du site | `2022/tcp` |
| `ssh` | `alpine:3.20` + OpenSSH | Accès administrateur, authentification par clé publique `services/ssh/id_rsa.pub` uniquement | `2222/tcp` |
| `snmp` | `alpine:3.20` + net-snmp | Agent SNMPv3 qui vérifie l'état de apache, ssh et sftp et le journalise toutes les 30 s | `10161/udp` |

## Détection et supervision

| Conteneur | Image | Rôle | Port hôte |
|---|---|---|---|
| `suricata` | `jasonish/suricata:8.0` | IDS : capture le trafic du pont `br-cyberinfra` (réseau hôte) et applique les règles de `infrastructure/suricata/rules/local.rules` | — |
| `alloy` | `grafana/alloy` | Lit `eve.json` de Suricata et envoie les événements utiles (alert, ssh, http, snmp, anomaly) à Loki | — |
| `loki` | `grafana/loki` | Stocke les événements Suricata | — |
| `snmp-exporter` | `prom/snmp-exporter` | Interroge l'agent `snmp` en SNMPv3 authPriv et expose l'état des services en métriques | — |
| `prometheus` | `prom/prometheus` | Collecte ces métriques toutes les 15 s (rétention 15 jours) | — |
| `grafana` | `grafana/grafana-oss` | Tableau de bord « Cyberinfra — Supervision (Suricata + SNMP) », provisionné automatiquement | `3000/tcp` |

### Règles Suricata

| Service | Ce qui déclenche une alerte |
|---|---|
| SSH (22) | chaque connexion · 5 connexions en 60 s depuis la même source (brute force) · client automatisé (libssh, paramiko, hydra…) |
| SFTP (2022) | chaque connexion · 5 connexions en 60 s depuis la même source |
| Web (80) | accès à l'admin SFTPGo · 5 POST de connexion en 60 s · traversée de répertoire · injection SQL · fichiers sensibles (`.env`, `.git`…) · scanners (nikto, sqlmap…) · 20 erreurs 404 en 60 s |
| SNMP (161) | requête v1/v2c (communauté) · requête depuis une autre source que les sondes internes |
| Tous | balayage de ports : 10 SYN en 10 s vers des ports où aucun service n'écoute |

Les sondes internes (`snmp` .13 et `snmp-exporter` .20, variable `MONITOR_NET`) sont exclues des règles de connexion pour ne pas générer de faux positifs.

Les règles sont copiées dans `/opt/cyberinfra/rules/` et non dans `/etc/suricata/` : l'image de base déclare ce dossier comme volume, ce qui masquerait les mises à jour des règles. Après modification de `local.rules`, relancer `./scripts/start.sh`.

### Tableau de bord Grafana

- **Services** : état UP/DOWN de apache, sftp et ssh (SNMP), état de l'agent SNMP, historique de disponibilité.
- **Suricata** : nombre d'alertes, alertes par signature dans le temps, alertes par service ciblé, top 10 des sources, dernières alertes, connexions SSH/SFTP avec la version du client.

## Démarrage rapide

Prérequis : Docker avec Docker Compose v2, et une paire de clés dans `services/ssh/` :

```bash
ssh-keygen -t rsa -b 4096 -f services/ssh/id_rsa   # seulement si la paire n'existe pas encore
./scripts/start.sh                                 # construit et lance l'ensemble
```

Au premier lancement, `start.sh` génère `scripts/.env` avec des mots de passe aléatoires (admin SFTPGo, utilisateur SFTP, identifiants SNMPv3, admin Grafana). Si le fichier existe déjà, seules les variables manquantes sont ajoutées. Ce fichier n'est pas versionné.

| Commande | Effet |
|---|---|
| `./scripts/start.sh` ou `up` | Construit les images, démarre les conteneurs et affiche l'état SNMP |
| `./scripts/start.sh down` | Arrête et supprime les conteneurs (les volumes sont conservés) |
| `./scripts/start.sh restart` | `down` puis `up` |
| `./scripts/start.sh status` | État des conteneurs |
| `./scripts/start.sh logs [service]` | Suit les logs (ex. `logs snmp`) |
| `./scripts/start.sh check` | Interroge l'agent SNMPv3 sur l'état des 3 services |
| `./scripts/start.sh alerts [n]` | Affiche les n dernières alertes Suricata (20 par défaut) |
| `./scripts/start.sh reset-alerts` | Remet les alertes à zéro : vide les logs Suricata et le stockage Loki (confirmation demandée, `-y` pour l'éviter). L'état SNMP et les services ne sont pas touchés |

Pour tout arrêter :

| Commande | Effet |
|---|---|
| `./scripts/stop.sh` | Arrête et supprime tous les conteneurs et réseaux ; les données (volumes) sont conservées |
| `./scripts/stop.sh --purge` | Supprime aussi les volumes : site, comptes SFTPGo, logs, historique Grafana/Prometheus/Loki (confirmation demandée, `-y` pour l'éviter) |
| `./scripts/stop.sh --images` | Supprime aussi les images construites localement (`cyberinfra-*`) |

Pour valider l'état du PoC (tests PASS/FAIL + identifiants d'accès) :

| Commande | Effet |
|---|---|
| `./scripts/validate.sh` | Lance 20 tests réels (services UP, durcissement SSH/SNMP, détection Suricata, observabilité) et affiche les identifiants de chaque service. Code de sortie 0 si tout passe, 1 sinon |
| `./scripts/validate.sh --no-secrets` | Masque les mots de passe |
| `./scripts/validate.sh --creds-only` | Affiche seulement les accès, sans lancer les tests |

Les tests sont regroupés par thème : **REP** (reproductibilité), **SRV** (disponibilité), **SEC** (durcissement), **DET** (détection Suricata), **OBS** (observabilité). Ils correspondent aux exigences de l'analyse de risque.

## Accès

| Service | Commande / URL |
|---|---|
| Site web | http://localhost:8080/ |
| Administration SFTPGo | http://localhost:8080/sftpgo/web/admin |
| Dépôt de fichiers du site | `sftp -P 2022 webmaster@localhost` |
| SSH | `ssh -i services/ssh/id_rsa -p 2222 admin@localhost` |
| Grafana | http://localhost:3000/ (utilisateur `admin`) |
| SNMPv3 | `snmpwalk -v3 -l authPriv -u monitor -a SHA -A <auth> -x AES -X <priv> localhost:10161 NET-SNMP-EXTEND-MIB::nsExtendOutput1Line` |

Les mots de passe sont dans `scripts/.env`. Les ports se changent dans ce même fichier.

## Sécurité

- **SSH** : clé publique seule (`PasswordAuthentication no`), `PermitRootLogin no`, un seul utilisateur autorisé, algorithmes modernes (curve25519, chacha20/AES-GCM), redirections désactivées. Les clés d'hôte sont générées au démarrage, jamais embarquées dans l'image. La clé privée ne quitte pas l'hôte.
- **SNMP** : v1/v2c désactivés, aucune communauté ; SNMPv3 `authPriv` uniquement (SHA + AES).
- **Apache** : `ServerTokens Prod`, signature et `TRACE` désactivés, pas d'index de répertoires, fichiers cachés refusés, en-têtes `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`. Le contenu est monté en lecture seule.
- **SFTPGo** : l'interface web n'est pas publiée directement, elle passe par Apache ; FTP et WebDAV refusés pour `webmaster` ; 3 tentatives d'authentification maximum.
- **Suricata** : capture passive, sans port exposé ; les sondes internes sont identifiées par IP fixe.
- **Supervision** : Prometheus, Loki, Alloy et snmp-exporter ne publient aucun port sur l'hôte ; seul Grafana est accessible (inscription et accès anonyme désactivés). Les secrets SNMP de snmp-exporter viennent de `scripts/.env`.
- **Secrets** : générés aléatoirement dans `scripts/.env` ; `.env` et `id_rsa` sont exclus par `.gitignore`.

## Scénarios de vulnérabilité

Le dossier [`scenarios/`](scenarios/) contient, pour chaque serveur, trois scripts :
`add.sh` (introduit une faille), `exploit.sh` (la démontre avec une preuve) et
`restore.sh` (rétablit l'état durci). Cela matérialise la boucle de remédiation
**TEST → ÉCART → PREUVE → CORRECTION → RETEST → NON-RÉGRESSION**.

| Scénario | Serveur | Faille | Détection |
|---|---|---|---|
| SSH-01 | ssh | mot de passe faible activé | alerte Suricata `1000002` |
| SNMP-01 | snmp | communauté v2c `public` | alerte Suricata `1000030` |
| HTTP-01 | apache | listing + `.env` exposé | alerte Suricata `1000025` |
| SFTP-01 | sftp | compte faible, racine `/` | connexion SFTP (`1000010`) |

```bash
./scenarios/ssh-weak-password/add.sh       # introduire
./scenarios/ssh-weak-password/exploit.sh   # exploiter + preuve
./scenarios/ssh-weak-password/restore.sh   # corriger
./scripts/validate.sh                      # non-régression (20/20)
```

> Ces scripts dégradent volontairement la sécurité : réservés au LAB isolé du projet.
> Détails et impact de chaque scénario dans [`scenarios/README.md`](scenarios/README.md).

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
│   ├── docker-compose.yml  # orchestration de tous les conteneurs
│   ├── start.sh            # script de lancement
│   ├── stop.sh             # script d'arrêt (--purge, --images)
│   └── validate.sh         # tests PASS/FAIL + identifiants d'accès
├── scenarios/              # vulnérabilités : add / exploit / restore (1 dossier par serveur)
│   ├── ssh-weak-password/
│   ├── snmp-public-community/
│   ├── http-exposure/
│   └── sftp-overprivileged-user/
├── docs/
│   ├── architecture/
│   ├── risk-analysis/
│   └── security/
├── infrastructure/
│   ├── pfsense/
│   └── suricata/           # Dockerfile + rules/local.rules
├── monitoring/
│   ├── grafana/            # Dockerfile + provisioning + tableau de bord
│   ├── prometheus/         # prometheus.yml
│   ├── snmp-exporter/      # snmp.yml (module SNMPv3)
│   └── alloy/              # config.alloy (eve.json → Loki)
├── tests/
└── .github/
    └── workflows/
```
