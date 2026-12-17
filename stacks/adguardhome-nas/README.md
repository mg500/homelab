# AdGuard Home (NAS)

Secondary DNS server in the firewall's DHCP. Rewrites, filters, upstreams and clients come from `adguardhome` on docker-int via `adguardhome-sync` every 10 minutes, change them there only.

Initial setup:

1. Check that port 53 is free on the NAS: `sudo netstat -tulpn | grep ':53 '`
2. Open `http://<NAS>:10005`, in the wizard keep the web UI on port 3000 (otherwise the port mapping does not match), DNS on 53, admin as `REPLICA_USERNAME`/`REPLICA_PASSWORD`.
