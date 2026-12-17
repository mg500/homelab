# Debian 13 as cloud image. genericcloud is slim but only ships drivers for VMs
# (no i915). A VM with a passed-through iGPU (pci_mapping or igpu) therefore gets "generic".
# The VM stays on proxmox_virtual_environment_vm: the new proxmox_vm cannot do disks or Cloud-Init yet.
locals {
  vm_igpu  = { for name, vm in var.vms : name => vm.igpu || vm.pci_mapping != null }
  vm_image = { for name, igpu in local.vm_igpu : name => igpu ? "generic" : "genericcloud" }
}

resource "proxmox_download_file" "debian13" {
  for_each = toset(values(local.vm_image))

  node_name    = var.node_name
  datastore_id = var.image_datastore
  content_type = "iso"
  file_name    = "debian-13-${each.key}-amd64.img"
  url          = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-${each.key}-amd64.qcow2"
  # A new "latest" must not replace the VM
  overwrite = false
}

# One VM per entry in var.vms: VLAN 20 for externally reachable services, VLAN 21 for internal ones
resource "proxmox_virtual_environment_vm" "vm" {
  for_each = var.vms

  name        = each.key
  node_name   = var.node_name
  vm_id       = each.value.vm_id
  description = each.value.description
  tags        = each.value.tags

  on_boot = true

  # Order when the node starts: docker-int (DNS) first, delay for AdGuard
  dynamic "startup" {
    for_each = each.value.startup_order == null ? [] : [each.value.startup_order]
    content {
      order    = startup.value
      up_delay = 30
    }
  }

  # Without the guest agent the VM would not shut down on destroy
  stop_on_destroy = true

  agent {
    enabled = each.value.guest_agent
  }

  cpu {
    cores = each.value.cores
    type  = "host"
  }

  memory {
    dedicated = each.value.memory_mb
  }

  operating_system {
    type = "l26"
  }

  # PCIe passthrough only works with q35, otherwise the default (pc) stays
  machine = local.vm_igpu[each.key] ? "q35" : null

  # iGPU for QuickSync (/dev/dri), via a resource mapping in the datacenter. A raw
  # PCI ID (id) does not work with an API token, only with root and password.
  dynamic "hostpci" {
    for_each = each.value.pci_mapping == null ? [] : [each.value.pci_mapping]
    content {
      device  = "hostpci0"
      mapping = hostpci.value
      pcie    = true
    }
  }

  # One controller per disk, only then iothread takes effect
  scsi_hardware = "virtio-scsi-single"

  # System, from the cloud image. Cloud-Init grows the partition on first boot.
  disk {
    datastore_id = var.datastore
    file_id      = proxmox_download_file.debian13[local.vm_image[each.key]].id
    interface    = "scsi0"
    size         = each.value.system_disk_gb
    discard      = "on"
    iothread     = true
    ssd          = true
  }

  # DATA_ROOT, empty. Ansible creates the file system (data_disk_device).
  # Inside the VM: /dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsi1
  disk {
    datastore_id = var.datastore
    interface    = "scsi1"
    size         = each.value.data_disk_gb
    file_format  = "raw"
    discard      = "on"
    iothread     = true
    ssd          = true
  }

  network_device {
    bridge  = var.bridge
    vlan_id = each.value.vlan_id
  }

  # Second NIC untagged in the NAS's LAN: NFS goes straight through the switch instead of the
  # FortiGate, which routes slowly between the VLANs (docs/adr/0006)
  dynamic "network_device" {
    for_each = each.value.nas_ipv4_cidr == null ? [] : [each.value.nas_ipv4_cidr]
    content {
      bridge = var.bridge
    }
  }

  # For the console (qm terminal), the cloud images write to the serial port
  serial_device {}

  initialization {
    datastore_id = var.datastore

    ip_config {
      ipv4 {
        address = each.value.ipv4_cidr
        gateway = each.value.ipv4_gateway
      }
    }

    # No gateway, only the NAS's directly attached network
    dynamic "ip_config" {
      for_each = each.value.nas_ipv4_cidr == null ? [] : [each.value.nas_ipv4_cidr]
      content {
        ipv4 {
          address = ip_config.value
        }
      }
    }

    dns {
      servers = var.dns_servers
    }

    user_account {
      username = var.vm_user
      keys     = [trimspace(file(pathexpand(var.ssh_public_key_file)))]
    }
  }

  lifecycle {
    ignore_changes = [disk[0].file_id]
  }
}
