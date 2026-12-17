# Tailscale

Subnet router on docker-int ([ADR 0008](../../docs/adr/0008-tailscale-instead-of-wg-easy.md)). SNAT is on: requests arrive with docker-int's IP, so no route back into the tailnet and no exception in `lan-only` are needed.

Once in the admin console:

- Create an auth key (`TS_AUTHKEY`), only for the first login, afterwards the key is in the state.
- Approve the routes on the machine and set *Disable key expiry*.
- DNS: AdGuard on docker-int as nameserver, so `*.${DOMAIN}` also resolves when away.
