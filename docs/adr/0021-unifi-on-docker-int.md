# 0021. UniFi controller on docker-int with a current MongoDB

Status: accepted (2026-12-19)

## Context

The UniFi Network Application ran on the NAS with MongoDB 4.4. 4.4 is out of support, MongoDB 5.0 and later need AVX, which the NAS's CPU lacks ([0011](0011-application-dictates-database-version.md)). The controller supports MongoDB up to 8.0. The VMs on Proxmox pass the host CPU through (`type = "host"`), so they have AVX.

The access points keep working without the controller. They only need it for configuration, statistics and firmware.

## Decision

We move the controller to `docker-int` (Compose, Dockhand) with MongoDB 8.0. The settings move via a controller backup into a new, empty database.

## Alternatives

- **k8s-int:** meets the criteria of [0015](0015-hybrid-k3s-for-internal-services.md), but it would be the first service with data in the cluster: no PBS restore tested there, no External Secrets Operator yet, the source of the manifests is still open. The controller (Java plus MongoDB, about 1.3 GB) barely fits into the VM's RAM. Inform and STUN would need a LoadBalancer service with fixed ports. Possible later, once a service with data runs in the cluster.
- **Stay on the NAS:** MongoDB without support.
- **Upgrade MongoDB in place (4.4 → 5.0 → 6.0 → 7.0 → 8.0):** four steps with `featureCompatibilityVersion`, not possible on the NAS anyway. The controller backup contains everything.
- **Cloud gateway manages the APs:** only together with replacing the firewall.

## Consequences

- Without Proxmox there is no controller. Acceptable, the WLAN keeps running.
- The APs reach `docker-int` directly on 8080 (inform) and 3478/udp (STUN), the firewall needs a policy for it. AP discovery via 10001/udp (layer 2) does not cross the VLANs, new APs are adopted via `set-inform`.
- The controller's history (statistics, events) is only in the backup if it is exported with it.
- Backup via PBS like the other stacks on `docker-int` ([0007](0007-pbs-for-vm-backups.md)).

## References

- Supersedes the MongoDB part of [0011](0011-application-dictates-database-version.md)
- [stacks/unifi](../../stacks/unifi/)
- [linuxserver/unifi-network-application](https://github.com/linuxserver/docker-unifi-network-application) (supported MongoDB versions)
