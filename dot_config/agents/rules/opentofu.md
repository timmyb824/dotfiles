---
paths:
  - "**/*.tf"
  - "**/*.tofu"
  - "**/*.tfvars"
  - "**/.terraform.lock.hcl"
  - "**/terragrunt.hcl"
---

# OpenTofu rules

## Tooling

- OpenTofu (`tofu`), not Terraform, for anything new. Legacy repos still on
  Terraform (e.g. homelab-terraform) keep their tool until I migrate them.
- Pin `required_version` and every provider with `~>`. Commit
  `.terraform.lock.hcl`.
- Proxmox: `bpg/proxmox` provider only. Cloudflare and AWS IAM live in their
  own repos/root modules.

## Structure

- Reuse my existing LXC and VM modules before writing resources directly. If a
  module lacks an option, extend the module rather than forking it.
- One root module per concern (proxmox, cloudflare, aws-iam). Standard files:
  `versions.tf`, `providers.tf`, `main.tf`, `variables.tf`, `outputs.tf`.
- Every variable has `type` and `description`; mark secrets `sensitive = true`.
- `for_each` over maps, not `count`, for anything with identity.
- Adopt existing infra with `import {}` blocks (reviewable in plan), not
  `tofu import` on the CLI.
- Use `moved {}` blocks for renames instead of state surgery.

## State

- Remote S3 backend on RustFS (path-style, skip AWS-only validation flags as the
  repo already does). Never local state, never commit `*.tfstate`.
- Backend credentials come from AWS profiles in `~/.aws` (e.g.
  `rustfs-proxmox-state` for the Proxmox state). I switch them with `awsp`, which
  is interactive: never run it. Set the profile per command instead
  (`AWS_PROFILE=rustfs-proxmox-state tofu plan`), or check `echo $AWS_PROFILE`.
- On an auth error, report which profile was active and stop. Never edit
  `~/.aws/*`, export keys, or put credentials in backend config.
- `tofu state rm|mv|push`, `import`, `apply` and `destroy` need my OK.
  `init`, `validate`, `plan` and `state list|show` are fine.

## Drift

- A systemd-timer drift detector runs `tofu plan` and alerts via Pushover. If you
  see drift, report it with the plan diff; don't apply to "fix" it.

## Verify

```bash
tofu fmt -check -recursive
tofu init -backend=false   # when you only need validate
tofu validate
tofu plan -out=tfplan      # show the "Plan: X to add, Y to change, Z to destroy" line
```

- Run `tflint` if the repo has a `.tflint.hcl`.
- Flag any plan that destroys or replaces (`-/+`) a resource before anything else.
