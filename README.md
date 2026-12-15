# terraform-flight-predict

> Dépôt principal sur GitLab, miroir en lecture sur GitHub.

Infrastructure as Code du projet **flight-predict** : une pipeline GitLab CI provisionne deux VM sur OVH Public Cloud, les configure avec Ansible, puis prépare le cluster K3s (namespace + secrets) avec Terraform. Les secrets viennent d'un Vault local, jamais du dépôt.

Le déploiement applicatif (Helm) se fait depuis le dépôt principal `flight-predict` :
  - [GitHub](https://github.com/Akane-push/flight-predict)
  - [GitLab](https://gitlab.com/Akane-Push/flight-predict)

## Objectif

1. **Terraform (OpenStack)** : création des VM et de la clef SSH.
2. **Ansible** : durcissement, K3s, Docker, GitLab Runners.
3. **Terraform (Kubernetes)** : namespace et secrets applicatifs.

Tout passe par la pipeline : il n'y a pas de mode de déploiement local.

## Infrastructure cible

| VM | Taille | Rôle | Contenu |
|---|---|---|---|
| `k3s-server` | `d2-8` (4 vCPU, 8 Go) | Cluster Kubernetes | K3s, runner `runner-test-kube` (shell) |
| `runner-build` | `d2-4` (2 vCPU, 4 Go) | Build d'images | Docker, runner `runner-build` (Docker, socket montée) |

Schémas détaillés : [ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Structure du dépôt

```text
terraform-flight-predict/
├── .gitlab/
│   ├── validate/             # Contrôles qualité et sécurité (gitleaks, trivy, lint, terraform)
│   ├── scripts/              # Scripts de la CI (gitleaks, inventaire, kubeconfig, variables Vault)
│   ├── provision.yml         # Création des VM (plan-infra, apply-infra)
│   ├── configure.yml         # Configuration des hôtes avec Ansible
│   ├── deploy.yml            # Namespace et secrets K3s (plan-k3s, apply-k3s)
│   ├── destroy.yml           # Destruction manuelle en deux étapes
│   └── terraform-state.yml   # Backend GitLab-managed state (infra, k3s)
├── terraform/                # VM OVH + clef SSH (state « infra »)
├── terraform-k3s/            # Namespace + secrets Kubernetes (state « k3s »)
├── ansible/
│   ├── group_vars/           # Variables par groupe d'hôtes
│   └── roles/
│       ├── common/           # UFW, durcissement SSH
│       ├── k3s/              # Installation de K3s
│       ├── docker/           # Docker Engine
│       └── gitlab_runner/    # Installation et enregistrement des runners
├── .gitlab-ci.yml            # Point d'entrée, templates Vault / SSH
├── .pre-commit-config.yaml   # Contrôles locaux (identiques au stage validate)
├── requirements-lint.txt     # Versions épinglées des outils de lint
├── ARCHITECTURE.md           # Schémas de la pipeline et de l'infrastructure
└── README.md
```

Deux états Terraform séparés, stockés dans le backend **GitLab-managed state** : `infra` et `k3s`.

## Pipeline CI/CD

| Stage | Job | Déclenchement | Runner |
|---|---|---|---|
| validate | gitleaks, trivy-config, shellcheck, yamllint, terraform fmt/validate, tflint, ansible-lint | automatique | `runner-validate` (Docker, sans secrets) |
| plan-infra | `plan-infra` | automatique | `runner-terra` |
| provision | `apply-infra` | **manuel**, `main` | `runner-terra` |
| configure | `configure-infra` | automatique après provision | `runner-terra` |
| configure | `upgrade-hosts` | **manuel**, `main` | `runner-terra` |
| plan-k3s | `plan-k3s` | automatique | `runner-terra` |
| deploy | `apply-k3s` | **manuel**, `main` | `runner-terra` |
| destroy | `plan-destroy-infra` puis `destroy-infra` | **manuel**, `main` | `runner-terra` |

Selon la branche :

- **Merge request** : stage `validate` uniquement.
- **`test`** : `validate` + `plan-infra`.
- **`main`** : pipeline complète, les `apply` et le `destroy` restent manuels.

Chaque `apply` applique un **plan sauvegardé** à l'étape précédente : ce qui est relu est ce qui est appliqué. Les jobs qui touchent à l'état utilisent un `resource_group` pour éviter les exécutions concurrentes.

## Secrets et Vault

Vault tourne sur mon réseau local. La pipeline s'y authentifie en **JWT** (`id_tokens` GitLab), avec un rôle limité par `bound_claims` (`project_id`, `ref_protected`) et un TTL de 15 minutes.

| Chemin Vault | Contenu |
|---|---|
| `flight-predict/ssh` | clef privée SSH |
| `flight-predict/openstack` | identifiants OpenStack (tenant, utilisateur, mot de passe) |
| `flight-predict/lufth-credentials` | identifiants API Lufthansa |
| `flight-predict/grafana` | compte Grafana |
| `flight-predict/auth-api` | clef de l'API d'authentification |
| `flight-predict/gitlab-runners` | tokens d'enregistrement des runners (`build_token`, `test_kube_token`) |

Variables CI GitLab : `VAULT_SERVER_URL` et `VAULT_AUTH_ROLE` (protégée). Aucun autre secret n'est stocké dans GitLab.

La clef SSH est chargée dans un `ssh-agent` depuis Vault (`ssh-add -t 3600 -`) : elle n'est jamais écrite sur disque. Les secrets Terraform passent par `TF_VAR_*`, jamais par un `terraform.tfvars` généré.

### Droits de l'utilisateur OpenStack

L'utilisateur OVH dont les identifiants sont dans `flight-predict/openstack` a seulement le rôle **Compute Operator** : il suffit pour créer et détruire les VM et la clef SSH. Le rôle Administrator n'est pas nécessaire.

## Sécurité

- Secrets hors dépôt (Vault), `gitleaks` en CI et en pre-commit.
- `trivy config` pinné par digest, bloquant sur HIGH/CRITICAL.
- Images CI pinnées par digest, `.terraform.lock.hcl` commité, `-lockfile=readonly`.
- Branches et variables protégées, runner `runner-terra` verrouillé sur le projet et réservé aux refs protégées.
- Pipelines publiques désactivées, Infrastructure limitée aux membres du projet.
- Ansible : `host_key_checking = True`, téléchargements vérifiés par checksum, `no_log` sur l'enregistrement des runners.
- Rôle `common` : UFW (ports ouverts : SSH, API Kubernetes 6443, NodePorts 32080 / 32081 / 32001) et durcissement SSH (connexion par mot de passe et par `root` désactivées).
- Sur OVH Ext-Net, aucun filtrage n'est appliqué en amont de l'instance (testé avec UFW coupé) : UFW est la seule barrière réseau.

## Qualité du code

Les mêmes contrôles tournent en local (`pre-commit`) et en CI (stage `validate`) :

`gitleaks`, `trivy config`, `shellcheck`, `yamllint`, `terraform fmt` / `validate`, `tflint`, `ansible-lint` (profil `moderate`).

```bash
pip install -r requirements-lint.txt
pre-commit install
pre-commit run --all-files
```

## Détruire l'infrastructure

1. Lancer `plan-destroy-infra` (manuel, `main`) et relire le plan.
2. Lancer `destroy-infra`.
3. Supprimer l'état `k3s` dans *Operate > Terraform states*.
4. Vérifier dans la console OVH qu'il ne reste aucune ressource facturée.

## Choix techniques

- **Ansible écrit à la main** plutôt que des rôles tiers : je maîtrise et peux expliquer chaque tâche.
- **Téléchargements pinnés + checksums** (script d'installation K3s, kubectl, Helm, runner).
- **JWT plutôt qu'AppRole** : aucun secret longue durée dans GitLab, identité liée au projet et à la branche.
- **Deux états** : le cluster peut être replanifié sans toucher aux VM.
- **Apply manuel sur plan sauvegardé** : pas de changement d'infra sans validation explicite.
- **Mises à jour des paquets hors de la configuration** : `configure-infra` ne fait que rafraîchir le cache apt, ce qui le rend idempotent (`changed=0` au second passage). Les correctifs de sécurité passent par `unattended-upgrades` (quotidien). `upgrade-hosts` est une mise à jour complète **optionnelle**, à lancer après le premier `configure-infra` si les VM doivent durer (`UPGRADE_ALLOW_REBOOT=true` pour autoriser le redémarrage).

## Limites connues

Projet de démonstration, pas de production :

- UFW est le seul filtre réseau. Le SSH (22) et l'API Kubernetes (6443) sont ouverts à toutes les sources, faute d'adresse fixe : SSH n'accepte que les clefs (mot de passe et root désactivés) et l'API exige un certificat client. Restreindre les sources (VPN) reste à faire.
- Groupe de sécurité OVH **par défaut** : le quota de groupes personnalisés est à 0 sur ce projet, d'où `firewall.tf.example` non appliqué.
- `runner-terra` tourne sur un serveur bare metal personnel.
- Socket Docker montée sur `runner-build`.
- Empreintes SSH acquises au premier contact (`ssh-keyscan`, principe *trust on first use*).
- Les secrets Kubernetes sont en clair dans l'état Terraform (backend restreint aux membres).
- IPv6 désactivé dans le noyau sur `k3s-server` (`ipv6.disable=1`, un redémarrage au premier `configure-infra`) : `registry.k8s.io` répond 403 aux requêtes venant de l'IPv6 d'OVH, et containerd ne permet pas de préférer IPv4. Un simple sysctl ne suffit pas, `systemd-networkd` réactive l'IPv6 sur l'interface. L'accès en IPv6 aux services n'est donc pas possible.
- Cluster mono-nœud ; la VM `k3s-server` (4 vCPU / 8 Go) est juste pour la pile complète Airflow + monitoring.
