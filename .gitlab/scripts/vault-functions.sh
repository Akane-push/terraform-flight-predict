# shellcheck shell=bash

vault_kv() {
  local out
  out="$(curl -sSf -H "X-Vault-Token: ${VAULT_TOKEN}" \
    "${VAULT_SERVER_URL}/v1/secret/data/$1")" \
    || { echo "vault_kv: cannot read secret/$1" >&2; return 1; }
  jq -er --arg k "$2" '.data.data[$k]' <<<"${out}" \
    || { echo "vault_kv: field '$2' missing in secret/$1" >&2; return 1; }
}

vault_to_tf_var() {
  local value
  value="$(vault_kv "$2" "$3")" || return 1
  export "TF_VAR_$1=${value}"
}
