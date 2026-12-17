# Values without a default are in terraform.tfvars (not in the repo), template: terraform.tfvars.example

variable "pve_endpoint" {
  description = "URL of the Proxmox API, e.g. https://pve.example.lan:8006/"
  type        = string
}

variable "node_name" {
  description = "Name of the Proxmox node (as in the web UI)"
  type        = string
}

variable "datastore" {
  description = "Storage for the VM's disks and Cloud-Init"
  type        = string
  default     = "local-lvm"
}

variable "image_datastore" {
  description = "Storage for the cloud image (needs the ISO content type)"
  type        = string
  default     = "local"
}

variable "vms" {
  description = <<-EOT
    VMs by name (also the hostname). Per VM: VLAN, static address with prefix
    (e.g. 192.0.2.10/24) and gateway, the rest has defaults.
    Set guest_agent to true only after Ansible has installed qemu-guest-agent,
    otherwise tofu apply waits until the timeout. pci_mapping passes through the iGPU (QuickSync),
    only on a node with a resource mapping (docs/proxmox-bootstrap.md).
    igpu prepares the VM for it (image generic, q35) while the iGPU is still in use.
    The image cannot be changed later, so set igpu from the start.
  EOT
  type = map(object({
    vm_id          = optional(number) # null = next free one
    description    = optional(string, "Docker host, managed with OpenTofu (homelab/tofu)")
    tags           = optional(list(string), ["docker", "tofu"])
    vlan_id        = number
    ipv4_cidr      = string
    ipv4_gateway   = string
    cores          = optional(number, 2)
    memory_mb      = optional(number, 4096)
    system_disk_gb = optional(number, 20)
    data_disk_gb   = optional(number, 30) # separate disk for DATA_ROOT
    guest_agent    = optional(bool, false)
    pci_mapping    = optional(string)      # resource mapping of the iGPU (e.g. "igpu"), null = none
    igpu           = optional(bool, false) # image generic and q35 even without pci_mapping
    nas_ipv4_cidr  = optional(string)      # second NIC untagged in the NAS's LAN (NFS), null = none
    startup_order  = optional(number)      # order when the node starts, null = any
  }))
}

variable "bridge" {
  description = "VLAN-aware bridge on the node"
  type        = string
  default     = "vmbr0"
}

variable "dns_servers" {
  description = "DNS servers from Cloud-Init"
  type        = list(string)
}

variable "vm_user" {
  description = "User from Cloud-Init (UID 1000, passwordless sudo), matching docker_user in Ansible"
  type        = string
}

variable "ssh_public_key_file" {
  description = "Public SSH key for vm_user"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}
