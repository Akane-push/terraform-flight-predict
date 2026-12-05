#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

: "${SSH_AUTH_SOCK:?agent SSH absent : le job doit hériter de .vault_ssh}"
: "${CI_API_V4_URL:?}" "${CI_PROJECT_ID:?}"
KUBECONFIG_FILE="${KUBECONFIG_FILE:-./terraform-k3s/kubeconfig.yaml}"

# Le job utilise le state "k3s" : on lit l'output du state "infra" à part.
infra_output() {
  export TF_HTTP_ADDRESS="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/terraform/state/infra"
  terraform -chdir=./terraform init -input=false >&2
  terraform -chdir=./terraform output -raw "$1"
}

k3s_ip="$(infra_output k3s_server_ip)"

scp -o BatchMode=yes -o StrictHostKeyChecking=yes \
  "ubuntu@${k3s_ip}:/home/ubuntu/.kube/config" "${KUBECONFIG_FILE}" >&2
chmod 600 "${KUBECONFIG_FILE}"
sed -i "s/127\.0\.0\.1/${k3s_ip}/g" "${KUBECONFIG_FILE}"

kubectl --kubeconfig="${KUBECONFIG_FILE}" get nodes >&2
