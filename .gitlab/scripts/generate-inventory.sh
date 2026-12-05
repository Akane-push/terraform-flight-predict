#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

TERRAFORM_DIR="${TERRAFORM_DIR:-./terraform}"
INVENTORY_FILE="${INVENTORY_FILE:-./ansible/inventory/hosts.ini}"
KNOWN_HOSTS="${HOME}/.ssh/known_hosts"

log() { echo "$*" >&2; }

scan_host() {
  local ip="$1" keys
  for _ in $(seq 1 10); do
    if keys="$(ssh-keyscan -H -T 5 "${ip}" 2>/dev/null)" && [[ -n "${keys}" ]]; then
      if ssh-keygen -F "${ip}" >/dev/null; then
        ssh-keygen -R "${ip}" >/dev/null 2>&1
      fi
      echo "${keys}" >> "${KNOWN_HOSTS}"
      return 0
    fi
    sleep 5
  done
  log "No SSH host key found for ${ip}"
  return 1
}

mkdir -p "${HOME}/.ssh" && touch "${KNOWN_HOSTS}" && chmod 600 "${KNOWN_HOSTS}"

k3s_ip="$(terraform -chdir="${TERRAFORM_DIR}" output -raw k3s_server_ip)"
runner_ip="$(terraform -chdir="${TERRAFORM_DIR}" output -raw server_build_ip)"

cat > "${INVENTORY_FILE}" <<INVENTORY
[k3s_server]
k3s-server ansible_host=${k3s_ip}

[runner_build]
runner-build ansible_host=${runner_ip}
INVENTORY

scan_host "${k3s_ip}"
scan_host "${runner_ip}"
log "Inventory written: ${INVENTORY_FILE}"
