# 0005. Two Docker VMs separated by VLAN

Status: accepted (2026-11-20)

## Context

Previously all stacks ran on one Docker host, public and internal services together. Public services are the largest attack surface. Which service is public is controlled by Traefik labels and an allowlist in the repo ([0004](0004-traefik-instead-of-npm.md)). A single mistake in the repo is enough to expose an internal service to the internet.

The Proxmox node is connected to the switch with a VLAN-aware bridge, a firewall routes between the VLANs with policies.

## Decision

There are two Docker VMs: `docker-ext` in a VLAN for externally reachable services and `docker-int` in a VLAN for internal services. Only `docker-ext` is reachable from the internet. Between the two, the firewall only allows the necessary connections. Each VM has its own Traefik.

## Alternatives

Classified afterwards:

- **One host, separation only via Docker networks and Traefik:** a compromised service or host reaches everything, and a configuration mistake in the repo makes an internal service public.
- **One VM per service or group:** even more separation, but too much RAM and maintenance for a node with 16 GB.

## Consequences

- If `docker-ext` is compromised, the attacker does not reach the internal services directly, only through the firewall rules.
- The firewall also catches mistakes in the repo: an internal service on `docker-int` is not reachable from the internet, even if its router is misconfigured.
- Two Traefik instances, each fetches its own certificate. Login via Authentik on `docker-ext` also applies to internal services, which needs a connection from `docker-int` to `docker-ext`.
- Traffic between the VLANs goes through the firewall. NFS therefore has an exception ([0006](0006-nfs-via-separate-nic-in-lan.md)).
- The firewall rules are in the private repo.

## References

- [tofu/README.md](../../tofu/README.md), [README.md](../../README.md) (network diagram)
- Details on the firewall rules in the private repo (`docs/adr-details.md`)
