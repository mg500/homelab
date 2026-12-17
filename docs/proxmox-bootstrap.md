# Setting up the Proxmox node (bootstrap)

One-time manual steps until OpenTofu can take over the node. Then continue in [tofu/README.md](../tofu/README.md).

A single node (mini PC, i5, 16 GB RAM), no cluster.

## 1. Installation

1. BIOS: Config → CPU or Security → Virtualization: enable Intel VT-x and VT-d.
2. Write the Proxmox VE 9.x ISO (proxmox.com) to a USB stick (`dd`, balenaEtcher).
3. Installer:
   - File system ext4. This creates the storages `local` (ISOs, images) and `local-lvm` (VM disks).
   - Hostname as FQDN. It is hard to change later.
   - Static IP in the management network, add it as a reservation on the FortiGate (or pick it outside the DHCP range).
   - root password in Bitwarden.

## 2. Package sources and updates

In the node's shell (web UI → node → Shell, or SSH):

```sh
# Enterprise repos need a subscription
for f in pve-enterprise ceph; do echo "Enabled: no" >> /etc/apt/sources.list.d/$f.sources; done

cat > /etc/apt/sources.list.d/proxmox.sources <<'EOF'
Types: deb
URIs: http://download.proxmox.com/debian/pve
Suites: trixie
Components: pve-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
EOF

apt update && apt full-upgrade -y
apt install -y intel-microcode
# Single node: the HA services only cause writes
systemctl disable --now pve-ha-lrm pve-ha-crm
reboot
```

## 3. Network

VMs are attached to `vmbr0` via VLANs. The bridge must be VLAN-aware for that:

- Web UI → node → System → Network → `vmbr0` → tick "VLAN aware" → "Apply Configuration".
- Switch port of the node: management network as native network (otherwise the node becomes unreachable), the VMs' VLANs tagged: VLAN 20 (externally reachable services) and VLAN 21 (internal services).
- FortiGate (routing and policies between the VLANs, UniFi only manages the APs): policies for VLAN 20 and 21 to the internet (apt, images, DNS) and from the admin network via SSH into both VLANs. For stacks with NAS shares, additionally VLAN 20/21 → NAS (NFS). Only VLAN 20 gets port forwards from outside.

## 4. SSH access for root

The key is in Bitwarden's SSH agent, not in a file. `ssh-copy-id` therefore needs `-f` and the public key:

```sh
ssh-copy-id -f -i ~/.ssh/id_ed25519.pub root@<node>   # asks for the root password once
ssh root@<node> true                                  # test, Bitwarden must be unlocked
```

OpenTofu needs this access to import disk images.

Optional: TOTP for `root@pam` (web UI → Datacenter → Permissions → Two Factor).

## 5. Service user for OpenTofu

A separate user with its own role instead of root. Without a password, so no web UI login, API token only.

```sh
pveum role add Tofu -privs "Mapping.Use Datastore.Allocate Datastore.AllocateSpace Datastore.AllocateTemplate Datastore.Audit Pool.Allocate SDN.Use Sys.Audit Sys.Console Sys.Modify VM.Allocate VM.Audit VM.Clone VM.Config.CDROM VM.Config.Cloudinit VM.Config.CPU VM.Config.Disk VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options VM.GuestAgent.Audit VM.Migrate VM.PowerMgmt"
pveum user add tofu@pve --comment "OpenTofu"
pveum aclmod / -user tofu@pve -role Tofu
pveum user token add tofu@pve tofu --privsep 0
```

PVE 8 does not have `VM.GuestAgent.Audit` yet, add `VM.Monitor` to the role there instead.

The token is shown only once: store it in Bitwarden as `proxmox-tofu-token-<node>` (name for `env.sh`, see [tofu/README.md](../tofu/README.md)), in the format `tofu@pve!tofu=<uuid>`.

If OpenTofu lacks a permission later, the error message names the privilege. Add it with `pveum role modify Tofu -append 1 -privs "<privilege>"`.

Existing node without `Mapping.Use`: `pveum role modify Tofu -append 1 -privs "Mapping.Use"`.

## 6. Pass through the iGPU for QuickSync

Only for the node whose VM `docker-ext` gets QuickSync (Jellyfin, Immich). The whole iGPU goes to the VM, the node itself has no video output afterwards. The node must not load the `i915` driver, otherwise the device cannot be handed over.

```sh
# IOMMU: default on Intel since kernel 6.8, check
dmesg | grep -e DMAR -e IOMMU | head
# Load VFIO modules, block i915 on the node
printf 'vfio\nvfio_iommu_type1\nvfio_pci\n' >> /etc/modules
echo 'blacklist i915' > /etc/modprobe.d/blacklist-i915.conf
update-initramfs -u -k all
reboot
lspci -nnk -s 00:02.0    # after the reboot: no "Kernel driver in use: i915"
```

Then in the web UI → Datacenter → Resource Mappings → PCI Devices → Add: name `igpu`, device `0000:00:02.0` (VGA compatible controller). In `terraform.tfvars`, set `pci_mapping = "igpu"` on the VM, then `tofu apply`. The VM then gets the image `generic` (with `i915`) and the machine type `q35`. Check inside the VM: `ls /dev/dri` and `vainfo`.

Only then uncomment the `devices: /dev/dri` lines in the stacks `jellyfin` and `immich`. On a host without `/dev/dri` the container does not start otherwise.

A PCI device can only be attached to one running VM. If another VM had the iGPU before, remove `hostpci` there and set `onboot=0` (`qm set <id> --delete hostpci0 --onboot 0`), otherwise it takes the GPU back on the next node reboot. Settings in Jellyfin and Immich: [igpu-transcoding.md](igpu-transcoding.md).

## 7. Continue with OpenTofu

See [tofu/README.md](../tofu/README.md).
