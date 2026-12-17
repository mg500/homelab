# 0007. PBS for VM backups, consistency via fs-freeze

Status: accepted (2026-11-22)

## Context

The Docker hosts run as VMs on Proxmox, the services' data lives on a separate disk of each VM, including Postgres and SQLite. The backup must go to the NAS and from there off-site.

Previously Backrest (restic) backed up the data, with database dumps running beforehand. Dump and backup had separate schedules, a failed dump went unnoticed in the backup. SQLite databases had to be listed one by one.

## Decision

Proxmox Backup Server on the node backs up the VMs completely every night. Before the snapshot, the guest agent freezes the file systems inside the VM (`fs-freeze`), no container has to stop. The datastore is on the NAS via NFS. Backrest and the dumps are dropped on the VMs.

## Alternatives

- **Backrest with dumps (previously):** two schedules, dump errors go unnoticed.
- **Sidecar per stack** (e.g. `postgres-backup-local`): GitOps in the compose file, but eight additional containers, SQLite not covered.
- **Hook in Backrest or stopping containers during the backup:** one chain, but needs the Docker socket in Backrest and causes downtime.
- **Snapshot inside the VM** (btrfs or LVM thin), then Backrest: consistent, but the chain would have to be built by hand. PBS does the same at the VM level.

## Consequences

- The databases are in the state after a power loss. Postgres and SQLite handle that.
- After the first run PBS only transfers changed blocks and deduplicates.
- Restore as a whole VM, a single disk or a single file. Before a major Postgres upgrade, additionally run `pg_dumpall` by hand.
- The guest agent must run in every VM, otherwise `fs-freeze` is silently skipped.
- PBS does not back up data that lives directly on the NAS. Hyper Backup remains for that.
- PBS runs on the node it backs up. If the node fails, PBS is reinstalled, the datastore on the NAS remains.

## References

- [docs/proxmox-backup.md](../proxmox-backup.md): setup, jobs, restore
- Open items in `TODO.md` in the private repo
