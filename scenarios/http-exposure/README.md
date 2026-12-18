# HTTP-01 — Listing de répertoire et fichier `.env` exposé

## État durci (référence)
Apache interdit l'indexation (`Options -Indexes`) et l'accès aux fichiers cachés
(`FilesMatch "^\."` → `Require all denied`). La version serveur est masquée.

## Vulnérabilité introduite (`add.sh`)
- `Options +Indexes` (listing de répertoire activé) ;
- fichiers cachés autorisés (`Require all granted`) ;
- dépôt d'un faux fichier de secrets `/.env` et d'un dossier `/backups/` indexable
  (secrets **fictifs** de démonstration).

```bash
./add.sh
```

## Exploitation (`exploit.sh`)
Énumération du dossier `/backups/` (listing), puis téléchargement de `/.env`.

```bash
./exploit.sh
curl http://localhost:8080/backups/      # listing
curl http://localhost:8080/.env          # secrets
```

L'accès à `/.env` déclenche l'alerte Suricata **`1000025` (fichier sensible)**.

## Impact
Fuite d'informations : un attaquant parcourt l'arborescence web et récupère des fichiers
de configuration contenant des secrets (ici fictifs).

## Remédiation (`restore.sh`)
Suppression des fichiers de démonstration dans le volume web, puis recréation du conteneur
`apache` depuis son image saine. Vérifie que `/.env` renvoie 403 et que le listing est désactivé.

```bash
./restore.sh
./scripts/validate.sh    # SEC-04 de nouveau PASS
```

## Rattachement au sujet
Risque : exposition de fichiers non prévus → Exigence : seules les ressources publiées sont
accessibles → Contrôle : `security.conf` (pas d'index, fichiers cachés refusés) →
Test : `validate.sh` (SEC-04) → Preuve : alerte Suricata `1000025`.
