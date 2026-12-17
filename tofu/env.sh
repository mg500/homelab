# shellcheck shell=bash
# Loads token and SSH agent for OpenTofu into the current shell: source env.sh
# Needs the Bitwarden CLI (brew install bitwarden-cli, bw login once).

# No stale token from an earlier run in case something below fails
unset PROXMOX_VE_API_TOKEN

if [[ -z "${BW_SESSION:-}" ]]; then
  BW_SESSION="$(bw unlock --raw)" || return 1
  export BW_SESSION
fi
# Update the local vault, otherwise new entries are missing
bw sync >/dev/null || return 1

# The vault holds the UUID (value from pveum) or the whole token (tofu@pve!tofu=<uuid>).
# One entry per node, other node: PVE_TOKEN_ITEM=<name> source env.sh
_item="${PVE_TOKEN_ITEM:-proxmox-tofu-token-esprimo}"
# No pipe, otherwise bw's error gets lost (e.g. several matches, bw searches for substrings)
_token="$(bw get password "$_item")" || { unset _item; return 1; }
_token="${_token//[[:space:]]/}"
if [[ -z "$_token" ]]; then
  echo "Error: $_item has an empty password field, the UUID belongs there" >&2
  unset _item
  unset _token
  return 1
fi
if [[ "$_token" != *'!'*'='* ]]; then
  _token="tofu@pve!tofu=$_token"
fi
export PROXMOX_VE_API_TOKEN="$_token"
unset _token _item

# Passphrase for the encrypted state (state.tf)
TF_VAR_state_passphrase="$(bw get password tofu-state-passphrase)" || return 1
export TF_VAR_state_passphrase

# The provider imports images over SSH via the agent from SSH_AUTH_SOCK, the key is in Bitwarden
export SSH_AUTH_SOCK="$HOME/Library/Containers/com.bitwarden.desktop/Data/.bitwarden-ssh-agent.sock"
# The agent only runs while the desktop app is open and unlocked (the CLI is not enough)
if ! ssh-add -L >/dev/null 2>&1; then
  echo "Error: no key in the SSH agent. Start and unlock the Bitwarden desktop app." >&2
  return 1
fi

echo "OpenTofu: token, state passphrase and SSH agent loaded"
