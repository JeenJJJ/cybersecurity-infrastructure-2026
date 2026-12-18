# SNMP-01 — Communauté v2c « public »

## État durci (référence)
L'agent n'accepte **que** SNMPv3 `authPriv` (SHA + AES) pour l'utilisateur `monitor`.
Aucune communauté v1/v2c n'est définie.

## Vulnérabilité introduite (`add.sh`)
- ajout de `rocommunity public` dans `snmpd.conf` ;
- rechargement de `snmpd` (`SIGHUP`).

```bash
./add.sh            # communauté "public" par défaut
./add.sh private    # ou une autre communauté
```

## Exploitation (`exploit.sh`)
Lecture en clair, sans authentification forte, depuis un conteneur jetable :
description système, état des services supervisés, liste des processus.

```bash
./exploit.sh
```

Déclenche l'alerte Suricata **`1000030` (requête v1/v2c interdite)** et **`1000031`
(source non autorisée)**.

## Impact
Divulgation d'informations (reconnaissance) : un attaquant cartographie le système et
les services sans authentification, en clair sur le réseau.

## Remédiation (`restore.sh`)
Recréation du conteneur `snmp` depuis son image saine : retour à SNMPv3 `authPriv`
uniquement, vérifié par un test v2c qui doit de nouveau échouer.

```bash
./restore.sh
./scripts/validate.sh    # SEC-05/06 de nouveau PASS
```

## Rattachement au sujet
Risque : exposition d'informations de supervision → Exigence : SNMPv3 chiffré uniquement →
Contrôle : `snmpd.conf` sans communauté → Test : `validate.sh` (SEC-05) → Preuve : alerte Suricata `1000030`.
