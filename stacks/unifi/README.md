# unifi

Controller for the access points ([ADR 0021](../../docs/adr/0021-unifi-on-docker-int.md)). The APs connect to `docker-int` directly, the web UI runs via traefik-int.

| Port | Purpose | Who |
|---|---|---|
| 8080 | Device inform | APs, firewall policy from their network to `docker-int` |
| 3478/udp | STUN | APs, same policy |
| 8443 | Web UI | only via Traefik |

- New AP: discovery does not cross VLANs. Adopt via SSH on the AP: `set-inform http://<docker-int>:8080/inform`.
- Restore: on the first start, choose "Restore from backup" in the setup wizard and upload a `.unf` file.
