# 0008. Tailscale instead of wg-easy for remote access

Status: accepted (2026-12-03)

## Context

Internal services should be reachable remotely, for two to three users. Previously wg-easy (WireGuard) did this with a port forward on the firewall. AdGuard resolves the names of the internal services in the home network.

## Decision

A Tailscale subnet router runs as a stack on `docker-int` and advertises the internal networks. DNS goes via AdGuard. wg-easy is removed, no port is open on the firewall for it anymore.

## Alternatives

- **Keep wg-easy:** needs an open port and a service reachable from the internet.
- **Self-hosted Headscale or NetBird:** no third-party coordination service, but an own server that must be reachable from outside. Too much effort for two to three users.
- **VPN of the UniFi system:** UniFi only manages the access points here, the gateway is the firewall.

## Consequences

- No inbound port for remote access.
- Dependency on Tailscale's coordination service and account. If it is down, new connections may fail.
- If `docker-int` fails, there is no remote access (and no primary DNS internally).
- Tailscale sets its firewall rules via nftables like Docker, otherwise Docker drops the traffic into the subnets.
- Revisit with significantly more users or changes to the free plan.

## References

- [stacks/tailscale/compose.yaml](../../stacks/tailscale/compose.yaml)
