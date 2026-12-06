# Architecture

Deux vues : le **flux de la pipeline**, puis les **composants et leurs relations de confiance**.

## 1. Flux de la pipeline

```mermaid
flowchart LR
    subgraph V["validate (runner-validate, sans secrets)"]
        direction TB
        v1[gitleaks]
        v2[trivy config]
        v3[shellcheck / yamllint]
        v4[terraform fmt / validate / tflint]
        v5[ansible-lint]
    end

    subgraph I["Infrastructure (runner-terra)"]
        direction TB
        p1[plan-infra]
        a1{{apply-infra<br/>manuel}}
        c1[configure-infra<br/>Ansible]
        p1 --> a1 --> c1
    end

    subgraph K["Cluster (runner-terra)"]
        direction TB
        p2[plan-k3s]
        a2{{apply-k3s<br/>manuel}}
        p2 --> a2
    end

    subgraph D["destroy (main, manuel)"]
        direction TB
        d1{{plan-destroy-infra}}
        d2{{destroy-infra}}
        d1 --> d2
    end

    V --> I --> K
    K -.-> D

    classDef toneBlue fill:#dbeafe,stroke:#1d4ed8,color:#0f172a
    classDef toneAmber fill:#fef3c7,stroke:#b45309,color:#0f172a
    classDef toneMint fill:#d1fae5,stroke:#047857,color:#0f172a
    classDef toneIndigo fill:#e0e7ff,stroke:#4338ca,color:#0f172a
    class v1,v2,v3,v4,v5 toneBlue
    class p1,c1,p2 toneMint
    class a1,a2,d1,d2 toneAmber
```

## 2. Composants et relations de confiance

```mermaid
flowchart TB
    subgraph GL["GitLab"]
        repo[Dépôt + pipelines]
        state[(State Terraform<br/>infra / k3s)]
    end

    subgraph LAN["Réseau local"]
        rt[runner-terra<br/>shell, refs protégées]
        rv[runner-validate<br/>Docker, sans secrets]
        vault[(Vault<br/>KV v2 + auth JWT)]
    end

    subgraph OVH["OVH Public Cloud"]
        os[API OpenStack]
        sg[Groupe de sécurité par défaut]
        subgraph VM1["VM k3s-server"]
            k3s[K3s]
            ns[Namespace + 4 secrets]
            rk[runner-test-kube]
        end
        subgraph VM2["VM runner-build"]
            dk[Docker]
            rb[runner-build]
        end
    end

    app[Projet flight-predict<br/>déploiement Helm]

    repo --> rv
    repo --> rt
    rt -->|JWT du job| vault
    vault -->|secrets, clef SSH| rt
    rt <-->|lecture / écriture| state
    rt -->|Terraform| os
    os --> VM1
    os --> VM2
    sg -.-> VM1
    sg -.-> VM2
    rt -->|Ansible via ssh-agent| VM1
    rt -->|Ansible via ssh-agent| VM2
    rt -->|Terraform kubernetes| k3s
    k3s --> ns
    app -->|Helm| rk
    app -->|build| rb

    classDef toneBlue fill:#dbeafe,stroke:#1d4ed8,color:#0f172a
    classDef toneAmber fill:#fef3c7,stroke:#b45309,color:#0f172a
    classDef toneMint fill:#d1fae5,stroke:#047857,color:#0f172a
    classDef toneIndigo fill:#e0e7ff,stroke:#4338ca,color:#0f172a
    class repo,state toneBlue
    class rt,rv,vault toneAmber
    class os,sg,k3s,ns,rk,dk,rb toneMint
    class app toneIndigo
```

## Lecture des schémas

- **Schéma 1** : les losanges arrondis sont des jobs manuels. `validate` s'exécute sur toutes les branches, le reste dépend de la branche (voir le README). Le destroy est un chemin à part, en deux étapes.
- **Schéma 2** : seul `runner-terra` parle à Vault et aux VM. `runner-validate` n'a accès à aucun secret. La clef SSH reste en mémoire dans un `ssh-agent` le temps du job.
- Le groupe de sécurité OVH est celui **par défaut** (quota de groupes personnalisés à 0). Le filtrage réel repose aussi sur UFW configuré par Ansible.
- Le déploiement applicatif (Helm, build d'images) appartient au projet `flight-predict`, qui réutilise les runners installés ici.
