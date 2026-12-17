# Backups with Proxmox Backup Server (PBS)

Backs up the VMs on the Proxmox node completely (system and data disk), the datastore lives on the Synology. Hyper Backup takes it off-site. Decision: [ADR 0007](adr/0007-pbs-for-vm-backups.md).

Prerequisite: [bootstrap of the node](proxmox-bootstrap.md) and VMs from [tofu/](../tofu/README.md) with `guest_agent = true`.

## Why PBS

- **Consistent without downtime:** before the snapshot, the guest agent freezes the file systems inside the VM (`fs-freeze`). Postgres and SQLite are then in the state after a power loss, which both handle. No container has to stop.
- **Fast:** after the first run PBS only transfers changed blocks (dirty bitmaps) and deduplicates.
- **Restore** as a whole VM, a single disk or single files in the web UI.

No regular dumps on the VMs. Before a major Postgres upgrade, run `pg_dumpall` by hand.

## Overview

PBS backs up the VMs daily to the NAS, Hyper Backup the most important documents weekly to an on-site target. So far, the only off-site copy is the full backup of the whole NAS to an external disk at another location every six months. Hyper Backup of the datastore off-site (step 6) is planned (dashed).

```mermaid
flowchart LR
    subgraph pve["Proxmox VE"]
        vms["All VMs<br/>docker-ext, docker-int, k8s-int<br/>system and data disk"]
        pbs["PBS on the node"]
    end

    subgraph nas["Synology NAS"]
        datastore[("Datastore pbs<br/>7 daily, 4 weekly, 6 monthly")]
        docs[("Important documents")]
        shares[("Media, docker-share<br/>with Immich uploads")]
        naslocal[("Services on the NAS<br/>Infisical, Dockhand, Uptime Kuma")]
    end

    hb[("Hyper Backup<br/>on-site")]
    offsite[("Off-site<br/>S3 or Storage Box")]
    disk[("External disk<br/>at another location")]
    bw["Bitwarden<br/>key pbs-nas.enc"]

    vms -- "daily 03:00, fs-freeze" --> pbs --> datastore
    docs -- "weekly" --> hb
    datastore -. "planned, daily 06:00" .-> offsite
    nas == "every six months, everything" ==> disk
    pbs -. "key, planned" .-> bw

    style shares stroke:#e8590c,stroke-width:2px
    style naslocal stroke:#e8590c,stroke-width:2px
    style offsite stroke-dasharray:5 5
    style bw stroke-dasharray:5 5
```

Orange: only in the six-monthly full backup. If the NAS fails, up to half a year is missing here, i.e. new photos in the Immich uploads. In case of fire or burglary this applies to everything except the external disk, including the VMs. Re-downloadable media need no more, Immich and the services on the NAS should go into Hyper Backup (open).

PBS runs directly on the node (the package can be installed next to Proxmox VE). That saves a separate VM, which matters with 16 GB RAM for all VMs. The data still does not live on the node but on the NAS. If the node fails, see [rebuilding the node](#rebuilding-the-node).

Alternative: PBS as a VM in the Synology's Virtual Machine Manager, if the model supports it. Then PBS is independent of the node, the rest stays the same.

## 1. Share on the Synology

- Control Panel → Shared Folder → Create: `pbs`, without recycle bin, without compression.
- Edit → NFS Permissions: hostname/IP of the node, read/write, squash "No mapping" for now, security `sys`. After creating the datastore, switch to "Map all users to admin" (see step 3).
- The recycle bin must be off, otherwise the chunks from garbage collection end up there and the space is never freed.
- Node and NAS are both in the management network, no policy on the FortiGate is needed.

## 2. Install PBS on the node

```sh
cat > /etc/apt/sources.list.d/pbs.sources <<'EOF'
Types: deb
URIs: http://download.proxmox.com/debian/pbs
Suites: trixie
Components: pbs-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
EOF

apt update && apt install -y proxmox-backup-server
```

This applies to PVE 9 (Debian trixie). On PVE 8 (Debian bookworm), use the bookworm source instead, otherwise apt mixes Debian 13 packages into the system. The key is already in `trusted.gpg.d` there:

```sh
echo 'deb http://download.proxmox.com/debian/pbs bookworm pbs-no-subscription' \
  > /etc/apt/sources.list.d/pbs.list
```

After upgrading to PVE 9, replace the file with `pbs.sources` from above.

Web UI afterwards at `https://<node>:8007`, login with `root@pam`.

## 3. Datastore on the NAS

```sh
mkdir -p /mnt/pbs
echo '<nas>:/volume1/pbs /mnt/pbs nfs defaults,_netdev,hard 0 0' >> /etc/fstab
systemctl daemon-reload && mount /mnt/pbs
chown backup:backup /mnt/pbs

proxmox-backup-manager datastore create nas /mnt/pbs
```

Afterwards PBS itself cannot access the datastore (`unable to open chunk store … Permission denied`): the Synology checks its own ACLs with NFS, and it does not know UID 34 of `backup`, only `root` got through without mapping. So switch the squash to "Map all users to admin", remount and recreate `.lock` (otherwise owned by UID 34 with `rw-r--r--`, not writable for admin). The chunk folders have 777 and stay as they are.

```sh
umount /mnt/pbs && mount /mnt/pbs
runuser -u backup -- rm /mnt/pbs/.lock
runuser -u backup -- touch /mnt/pbs/.lock
# Test chunk from the atime check of datastore create, otherwise the first backup aborts with "update atime failed … EACCES"
find /mnt/pbs/.chunks -type f ! -uid 1024 -exec runuser -u backup -- rm {} +
systemctl restart proxmox-backup-proxy proxmox-backup
```

Jobs for the datastore (PBS web UI → Datastore `nas`, or in the shell as below):

| Job | Setting |
|---|---|
| Prune | daily, keep-daily 7, keep-weekly 4, keep-monthly 6 |
| Garbage collection | weekly, e.g. Sun 05:00 |
| Verify | weekly, only new snapshots or those not verified for 30 days |

```sh
proxmox-backup-manager prune-job create prune-nas --store nas --schedule 05:00 --keep-daily 7 --keep-weekly 4 --keep-monthly 6
proxmox-backup-manager datastore update nas --gc-schedule 'sun 05:30'
proxmox-backup-manager verify-job create verify-nas --store nas --schedule 'sat 05:00' --ignore-verified true --outdated-after 30
```

## 4. Access for Proxmox VE

A separate user with an API token, allowed to back up and restore only:

```sh
proxmox-backup-manager user create pve@pbs --comment "Proxmox VE"
proxmox-backup-manager user generate-token pve@pbs pve      # secret shown only once
proxmox-backup-manager acl update /datastore/nas DatastoreBackup --auth-id pve@pbs
proxmox-backup-manager acl update /datastore/nas DatastoreBackup --auth-id 'pve@pbs!pve'
proxmox-backup-manager cert info | grep Fingerprint
```

A token may do at most what its user may do, hence the ACL for both. The output of `generate-token` starts with `Result: `, the secret is in `value`. It does not need to go into Bitwarden: PVE stores it in `/etc/pve/priv/storage/pbs-nas.pw`, after a rebuild simply generate a new token.

Add the storage in Proxmox VE (web UI: Datacenter → Storage → Add → Proxmox Backup Server, or):

```sh
pvesm add pbs pbs-nas --server localhost --datastore nas \
  --username 'pve@pbs!pve' --password '<secret>' \
  --fingerprint '<fingerprint>'
```

**Encryption (off so far):** the datastore is unencrypted. Decide before the off-site copy (step 6): either PBS encrypts on the node (then NAS and off-site only see encrypted chunks), or Hyper Backup only encrypts the off-site copy. For PBS: Datacenter → Storage → `pbs-nas` → Edit → Encryption, let it generate a key. This only applies to new backups. Store the key `/etc/pve/priv/storage/pbs-nas.enc` in Bitwarden immediately, without it the backups are unreadable after losing the node.

## 5. Backup job

Proxmox VE web UI: Datacenter → Backup → Add

- Storage `pbs-nas`, schedule `03:00`
- Selection mode: All (new VMs from Tofu are then included automatically)
- Mode: Snapshot
- Notification: on errors (later via ntfy)

Start it once by hand ("Run now") and look for `issuing guest-agent 'fs-freeze' command` in the log. If the line is missing, the guest agent is not running in the VM or `guest_agent` is still `false` in Tofu.

## 6. Off-site with Hyper Backup

Synology: Hyper Backup → Create → Data backup task, target e.g. S3-compatible (B2, Synology C2) or rsync (Storage Box).

- Source: folder `pbs`
- Schedule: after the backup and not during garbage collection, e.g. daily 06:00
- Rotation on. Enable Hyper Backup encryption as long as PBS does not encrypt itself (see step 4)

To restore, copy the folder back to the NAS and mount it as a datastore as below.

## Restore

- **Single files:** Proxmox VE → Storage `pbs-nas` → Backups → snapshot → File Restore. Disk `scsi1` is `DATA_ROOT`.
- **Whole VM:** there → Restore. For testing with a new VM ID and without starting it, otherwise the IP collides.
- **Tofu-managed VM:** after a restore with the same VM ID the state still matches. `tofu plan` then shows small deviations at most.

File restore is tested, restoring a whole VM is still open.

## Rebuilding the node

1. Install Proxmox VE per [bootstrap](proxmox-bootstrap.md), PBS per step 2.
2. Mount NFS as in step 3, but reuse the datastore instead of creating it: `proxmox-backup-manager datastore create nas /mnt/pbs --reuse-datastore true`.
3. User, token and storage as in step 4. If encrypted: copy the key from Bitwarden to `/etc/pve/priv/storage/pbs-nas.enc`.
4. Restore the VMs.
