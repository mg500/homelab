# 0006. NFS via a separate NIC in the LAN

Status: accepted (2026-11-21)

## Context

`docker-int` mounts shares of the NAS via NFS. The NAS is in a different network than the VM ([0005](0005-two-docker-vms-by-vlan.md)), so the traffic went through the firewall. It routes slowly between the VLANs, NFS was too slow for media and backups.

## Decision

`docker-int` gets a second network card, untagged in the NAS's network, without a gateway. NFS then goes straight through the switch at line speed. The NFS shares on the NAS only apply to this address. `docker-ext` deliberately gets no such card.

## Alternatives

Not weighed at the time. Afterwards:

- **Keep NFS through the firewall:** too slow.
- **Replace the firewall with one that routes faster:** a separate, larger project.

## Consequences

- `docker-int` is in two networks, the firewall does not separate them for this VM. Acceptable because `docker-int` is not reachable from the internet.
- That is why `docker-ext` has no second card. Its NFS access stays slow.
- Revisit when the firewall is replaced. Then remove the card and route NFS through the firewall again.

## References

- [tofu/README.md](../../tofu/README.md) (`nas_ipv4_cidr`)
- Details on the firewall and open observations in the private repo (`docs/adr-details.md`)
