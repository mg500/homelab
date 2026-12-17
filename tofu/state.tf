# State encrypted in the private repo (homelab-private/tofu/), backed up and versioned.
# Passphrase from Bitwarden (env.sh → TF_VAR_state_passphrase).
terraform {
  backend "local" {
    path = "../../homelab-private/tofu/terraform.tfstate"
  }

  encryption {
    key_provider "pbkdf2" "state" {
      passphrase = var.state_passphrase
    }
    method "aes_gcm" "state" {
      keys = key_provider.pbkdf2.state
    }
    state {
      method   = method.aes_gcm.state
      enforced = true
    }
    plan {
      method   = method.aes_gcm.state
      enforced = true
    }
  }
}

variable "state_passphrase" {
  description = "Passphrase for encrypting state and plan (at least 16 characters)"
  type        = string
  sensitive   = true
}
