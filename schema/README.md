# Schéma du projet

![Architecture](architecture.svg)

## Version Mermaid (modifiable)

GitHub affiche ce bloc directement sous forme de diagramme.

```mermaid
flowchart TB
    visiteur([Visiteur])
    webmaster([Webmaster])
    admin([Administrateur])
    supervision([Supervision SNMPv3])

    subgraph net["Réseau Docker services_net (bridge)"]
        apache["<b>apache</b><br/>httpd 2.4<br/>Serveur Web + reverse proxy /sftpgo"]
        sftp["<b>sftp</b><br/>SFTPGo v2<br/>SFTP :2022 · Web :8080"]
        ssh["<b>ssh</b><br/>OpenSSH<br/>clé publique uniquement"]
        snmp["<b>snmp</b><br/>net-snmp · SNMPv3<br/>extend apache / ssh / sftp"]
        web_data[("web_data")]
    end

    visiteur -- "8080/tcp → 80 (HTTP)" --> apache
    webmaster -- "2022/tcp (SFTP)" --> sftp
    admin -- "2222/tcp → 22 (SSH, clé id_rsa)" --> ssh
    supervision -- "10161/udp → 161 (SNMPv3 authPriv)" --> snmp

    apache -- "/sftpgo → sftp:8080" --> sftp
    sftp -- rw --> web_data
    web_data -- ro --> apache

    snmp -. "HTTP GET /" .-> apache
    snmp -. "bannière SSH :2022" .-> sftp
    snmp -. "bannière SSH :22" .-> ssh
```

## Flux

| Source | Destination | Port hôte → conteneur | Protocole | Authentification |
|---|---|---|---|---|
| Visiteur | apache | 8080 → 80/tcp | HTTP | — |
| Administrateur SFTPGo | apache → sftp | 8080 → 80 → 8080/tcp | HTTP (`/sftpgo`) | identifiants admin (`scripts/.env`) |
| Webmaster | sftp | 2022 → 2022/tcp | SFTP | mot de passe (`scripts/.env`) |
| Administrateur | ssh | 2222 → 22/tcp | SSH | clé `services/ssh/id_rsa` uniquement |
| Supervision | snmp | 10161 → 161/udp | SNMPv3 authPriv | utilisateur + SHA/AES (`scripts/.env`) |
| snmp | apache / sftp / ssh | réseau interne | HTTP / bannière SSH | — |
