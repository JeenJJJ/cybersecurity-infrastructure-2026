# SFTP-01 — Compte faible et sur-privilégié

## État durci (référence)
Le seul compte SFTP, `webmaster`, est confiné à `/srv/sftpgo/web` et sert à publier le site.

## Vulnérabilité introduite (`add.sh`)
Création, via l'API SFTPGo, d'un compte `guest` :
- mot de passe faible (`guest`) ;
- **dossier racine `/`** : aucun confinement, accès à toute l'arborescence du conteneur ;
- toutes les permissions.

```bash
./add.sh                 # guest/guest par défaut
./add.sh bob faible123   # ou un autre identifiant/mot de passe
```

## Exploitation (`exploit.sh`)
Connexion SFTP avec le compte faible, puis lecture hors du périmètre prévu :
`/etc/passwd` est exfiltré et la base SFTPGo (`/var/lib/sftpgo/sftpgo.db`, qui contient les
hachages de mots de passe et les clés d'hôte) est atteignable.

```bash
./exploit.sh
```

## Impact
Contournement de confinement et divulgation : lecture de fichiers système et de la base
d'authentification, qui ouvre la voie à une compromission plus large.

## Remédiation (`restore.sh`)
Suppression du compte via l'API SFTPGo (il est stocké dans le volume `sftpgo_data`, donc une
recréation du conteneur ne l'effacerait pas). Vérifie que la connexion est de nouveau refusée.

```bash
./restore.sh
./scripts/validate.sh    # SRV-SFTP (webmaster) toujours PASS
```

## Rattachement au sujet
Risque : compte sur-privilégié / mal confiné → Exigence : moindre privilège, confinement par
utilisateur → Contrôle : un seul compte confiné à sa racine → Test : connexion `guest` refusée →
Preuve : `exploit.sh` avant/après `restore.sh`.
