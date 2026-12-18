# SSH-01 — Authentification par mot de passe faible

## État durci (référence)
Le serveur SSH n'accepte **que** la clé publique : `PasswordAuthentication no`,
`AuthenticationMethods publickey`, `PermitRootLogin no`, un seul utilisateur autorisé.

## Vulnérabilité introduite (`add.sh`)
- `PasswordAuthentication yes` et ajout de `password` aux méthodes acceptées ;
- un mot de passe faible (`Password123` par défaut) est posé sur le compte `admin` ;
- `sshd` recharge sa configuration (`SIGHUP`).

```bash
./add.sh                 # mot de passe faible par défaut
./add.sh 'motdepasse'    # ou un mot de passe au choix
```

## Exploitation (`exploit.sh`)
Attaque par dictionnaire depuis un conteneur jetable : une liste de mots de passe
courants est essayée jusqu'à la connexion, puis une commande est exécutée à distance.

```bash
./exploit.sh
```

Les tentatives répétées déclenchent l'alerte Suricata **`1000002` (brute force SSH)**.
Vérification : `./scripts/start.sh alerts | grep SSH` ou dans Grafana.

## Impact
Un attaquant qui devine le mot de passe obtient un accès shell au conteneur
d'administration : exécution de commandes, rebond vers les autres services.

## Remédiation (`restore.sh`)
Recréation du conteneur `ssh` depuis son image saine : la configuration durcie et
l'absence de mot de passe utilisable sont rétablies, puis vérifiées.

```bash
./restore.sh
./scripts/validate.sh    # SEC-01/02/03 de nouveau PASS
```

## Rattachement au sujet
Risque : accès non maîtrisé à l'administration → Exigence : accès SSH par clé uniquement →
Contrôle : `sshd_config` durci → Test : `validate.sh` (SEC-02) → Preuve : alerte Suricata `1000002`.
