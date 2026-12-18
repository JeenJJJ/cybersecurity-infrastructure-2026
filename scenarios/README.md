# Scénarios de vulnérabilité (injection → exploitation → remédiation)

> **Avertissement.** Ces scripts dégradent volontairement la sécurité de l'infrastructure.
> Ils sont réservés au **LAB isolé de ce projet** et à ses propres conteneurs. Ne jamais
> les exécuter contre un système que vous n'êtes pas explicitement autorisé à tester.
> Les mots de passe et secrets utilisés sont fictifs et destinés à la démonstration.

Chaque scénario couvre un des serveurs du projet et fournit **3 scripts** :

| Script | Rôle |
|---|---|
| `add.sh` | Introduit la vulnérabilité (écart par rapport à l'état durci) |
| `exploit.sh` | Démontre l'exploitation et produit une **preuve** |
| `restore.sh` | Rétablit l'état durci et le **vérifie** |

Cela matérialise la boucle de remédiation du sujet :
**TEST → ÉCART → PREUVE → ANALYSE → CORRECTION → REDÉPLOIEMENT → RETEST → NON-RÉGRESSION.**

## Les quatre scénarios

| ID | Serveur | Vulnérabilité | Exploitation | Détection / preuve |
|---|---|---|---|---|
| [SSH-01](ssh-weak-password/) | ssh | Authentification par mot de passe + mot de passe faible | Attaque par dictionnaire | Alerte Suricata `1000002` |
| [SNMP-01](snmp-public-community/) | snmp | Communauté v2c `public` activée | Lecture d'informations en v2c | Alerte Suricata `1000030` |
| [HTTP-01](http-exposure/) | apache | Listing de répertoire + fichier `.env` exposé | Énumération + téléchargement de secrets | Alerte Suricata `1000025` |
| [SFTP-01](sftp-overprivileged-user/) | sftp | Compte faible, dossier racine `/` | Lecture hors périmètre (`/etc/passwd`, base SFTPGo) | Connexion SFTP visible (`1000010`) |

## Utilisation

Prérequis : l'infrastructure doit tourner (`./scripts/start.sh`).

```bash
# Exemple complet pour SSH
./scenarios/ssh-weak-password/add.sh        # 1. introduire
./scenarios/ssh-weak-password/exploit.sh    # 2. exploiter + preuve
./scripts/start.sh alerts | grep SSH        #    observer l'alerte
./scenarios/ssh-weak-password/restore.sh    # 3. corriger
./scripts/validate.sh                       # 4. non-régression (20/20 attendu)
```

## Remarques

- Les restaurations des scénarios **SSH, SNMP et HTTP** recréent le conteneur depuis son
  image saine (configuration versionnée) : le retour à l'état de référence est garanti.
- Le scénario **SFTP** supprime le compte via l'API SFTPGo (le compte est stocké dans un
  volume, une recréation ne l'effacerait pas).
- Après n'importe quel scénario, `./scripts/validate.sh` doit de nouveau afficher **20/20**.
- Les scripts d'exploitation tournent dans des conteneurs jetables (l'hôte n'a pas besoin de
  `sshpass`, des outils SNMP ni de `curl` avec les options requises).
