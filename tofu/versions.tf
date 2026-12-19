terraform {
  required_version = ">= 1.8"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.126"
    }
  }
}

provider "proxmox" {
  endpoint = var.pve_endpoint
  # Self-signed certificate of the node
  insecure = true
  # API token via the environment variable PROXMOX_VE_API_TOKEN, see README

  # Some actions (importing disk images) run over SSH on the node.
  # Agent from SSH_AUTH_SOCK, on the Mac Bitwarden's (see README)
  ssh {
    agent    = true
    username = "root"
  }
}
