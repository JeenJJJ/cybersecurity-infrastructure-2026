# Schéma du projet

![Architecture](architecture.svg)

## Version Mermaid (modifiable)

GitHub affiche ce bloc directement sous forme de diagramme.

```mermaid
flowchart TB
    visiteur([Visiteur])
    webmaster([Webmaster])
    admin([Administrateur])
    analyste([Analyste sécurité])

    subgraph net["services_net 172.30.10.0/24 (pont br-cyberinfra)"]
        apache["<b>apache</b> .10<br/>httpd 2.4<br/>Serveur Web + reverse proxy /sftpgo"]
        sftp["<b>sftp</b> .11<br/>SFTPGo v2<br/>SFTP :2022 · Web :8080"]
        ssh["<b>ssh</b> .12<br/>OpenSSH<br/>clé publique uniquement"]
        snmp["<b>snmp</b> .13<br/>net-snmp · SNMPv3<br/>extend apache / ssh / sftp"]
        web_data[("web_data")]
    end

    suricata["<b>suricata</b><br/>IDS · network_mode: host"]

    subgraph mon["monitoring_net"]
        exporter["<b>snmp-exporter</b> .20<br/>client SNMPv3"]
        prometheus["<b>prometheus</b>"]
        loki["<b>loki</b>"]
        alloy["<b>alloy</b>"]
        grafana["<b>grafana</b><br/>tableau de bord"]
    end

    visiteur -- "8080/tcp → 80 (HTTP)" --> apache
    webmaster -- "2022/tcp (SFTP)" --> sftp
    admin -- "2222/tcp → 22 (SSH, clé id_rsa)" --> ssh
    analyste -- "3000/tcp" --> grafana

    apache -- "/sftpgo → sftp:8080" --> sftp
    sftp -- rw --> web_data
    web_data -- ro --> apache

    snmp -. "HTTP GET /" .-> apache
    snmp -. "bannière SSH :2022" .-> sftp
    snmp -. "bannière SSH :22" .-> ssh

    net -. "capture af-packet" .-> suricata
    suricata -- "eve.json (volume)" --> alloy
    alloy -- push --> loki
    exporter -- "SNMPv3 authPriv udp/161" --> snmp
    prometheus -- scrape --> exporter
    prometheus -- PromQL --> grafana
    loki -- LogQL --> grafana
```

## Flux

| Source | Destination | Port hôte → conteneur | Protocole | Authentification |
|---|---|---|---|---|
| Visiteur | apache | 8080 → 80/tcp | HTTP | — |
| Administrateur SFTPGo | apache → sftp | 8080 → 80 → 8080/tcp | HTTP (`/sftpgo`) | identifiants admin (`scripts/.env`) |
| Webmaster | sftp | 2022 → 2022/tcp | SFTP | mot de passe (`scripts/.env`) |
| Administrateur | ssh | 2222 → 22/tcp | SSH | clé `services/ssh/id_rsa` uniquement |
| Client SNMP externe | snmp | 10161 → 161/udp | SNMPv3 authPriv | utilisateur + SHA/AES (`scripts/.env`) |
| Analyste | grafana | 3000 → 3000/tcp | HTTP | identifiants Grafana (`scripts/.env`) |
| snmp | apache / sftp / ssh | réseau interne | HTTP / bannière SSH | — |
| snmp-exporter | snmp | réseau interne | SNMPv3 authPriv | utilisateur + SHA/AES |
| prometheus | snmp-exporter | réseau interne (9116/tcp) | HTTP | — |
| suricata | pont `br-cyberinfra` | capture passive | af-packet | — |
| alloy → loki | loki | réseau interne (3100/tcp) | HTTP | — |
