---
paths:
  - "**/manifests/**"
  - "**/app-configs/**"
  - "**/argocd/**"
  - "**/k8s/**"
  - "**/kubernetes/**"
  - "**/charts/**"
  - "**/Chart.yaml"
  - "**/values*.yaml"
---

# Kubernetes rules

Cross-repo conventions. The repo's own AGENTS.md/CLAUDE.md wins on specifics
(e.g. homelab-kubernetes-apps documents its two-source ArgoCD pattern and AVP usage).

## Style

- Plain manifests. No Kustomize. Helm only for upstream charts, consumed by an
  ArgoCD Application with inline `values:`; my own resources stay plain YAML.
- New app = one `install.yaml` in this order: Namespace, ConfigMap, Secret, PVC,
  Deployment (or StatefulSet), Service, Traefik IngressRoute. Separate files only
  when the repo already splits them.
- Centralize config: one ConfigMap and one Secret per app, mounted with
  `envFrom` or as files, not scattered across many objects.
- Labels on every workload: `app: <name>` and `app.kubernetes.io/name: <name>`;
  selectors use `app`.
- Pin image tags (never `latest`). Renovate bumps them; don't hand-edit versions
  Renovate owns unless asked. My own images come from `registry.local.timmybtech.com`.
- Always set resource requests and limits, plus liveness/readiness probes when
  the app exposes a health endpoint.
- Single-replica apps on RWO volumes use `strategy: type: Recreate`.
- `nodeSelector` only when a workload truly needs a node (hardware, heavy
  resources, node-local storage). Leave stateless apps unpinned.

## Storage

- Default `storageClassName: nfs-csi-synologynas`.
- NFS breaks some embedded databases (SQLite locking, Fjall, LMDB). If an app
  uses one, call it out and suggest a local-path PV or an LXC instead.

## Networking

- Traefik `IngressRoute` (`traefik.io/v1alpha1`), never plain `Ingress`;
  entryPoint `websecure`.
- Internal: `<app>.local.timmybtech.com` with `local-timmybtech-com-tls`.
  Public: `<app>.timmybtech.com` with `timmybtech-com-tls`, via the Cloudflare tunnel.
- Every IngressRoute gets the external-dns annotations from the repo's
  CLAUDE.md. Public hosts still need a manual cloudflared ingress entry; remind me.
- After a new app is deployed, offer the app-network-registration skill
  (Traefik/AdGuard/homepage) instead of doing those steps by hand.

## Secrets

- Never plaintext. Use AVP placeholders or SOPS+age, matching the repo.
- Prefer full-path AVP placeholders: `<path:secret/data/<app>#KEY>`. With the full
  path, no `avp.kubernetes.io/path` annotation is needed, and one Secret can pull
  from several Vault paths. The annotation limits you to one path; use it only
  with short `<KEY>` placeholders.
- Files listed in `.sops-required-files` must be encrypted before commit.

## GitOps

- ArgoCD standard: `automated: {prune: true, selfHeal: false}`,
  `CreateNamespace=true`. Changes land via git commit, not `kubectl apply`.
- Never run `argocd app sync`, `kubectl apply/delete/patch`, or Helm installs
  without asking (see AGENTS.md guardrails). Read-only `get/describe/logs` is fine.
- Work EKS is read-only. Don't change kube context; check it with
  `kubectl config current-context` before any command and report it.

## Verify

- `kubeconform -strict -summary -ignore-missing-schemas` plus the CRD catalog:
  `-schema-location default -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'`
- `yamllint` and the repo's `pre-commit run --files <changed>`.
- `kubectl apply --dry-run=server` only if I've confirmed the context is homelab.
- AVP placeholders can fail schema checks for typed fields; say so rather than "fixing" them.
