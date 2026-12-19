---
paths:
  - "**/*.sh"
  - "**/*.bash"
  - "**/*.container"
  - "**/*.pod"
  - "**/*.network"
  - "**/*.volume"
  - "**/*.kube"
  - "**/*.service"
  - "**/*.timer"
  - "**/docker-compose*.y*ml"
  - "**/compose*.y*ml"
  - "**/Dockerfile*"
  - "**/Containerfile*"
---

# Shell and Podman rules

## Shell scripts

- Start with `#!/usr/bin/env bash` and `set -euo pipefail`. Quote every expansion.
- Include a `usage()` and handle `-h`. Log to stderr; reserve stdout for data.
- Idempotent: safe to re-run. Check before creating, and don't fail when the
  target already exists.
- Must pass `shellcheck` (and `shfmt -d -i 2` if the repo uses it).
- Once a script passes about 100 lines or needs JSON/HTTP logic, write it in
  Python with `uv run --script` instead.
- Notifications go through my n8n webhooks to Pushover; don't call the Pushover
  API directly from new scripts.
- Scheduling: systemd timers, not cron.
- Shared helpers live in my dotfiles (`~/.config/bin/utilities`, e.g.
  `podman_quadlet.sh`); reuse them, and edit them in the chezmoi source.

## Podman

Rootless Podman on all hosts (pihole2, hp-laptop-ubuntu, homelab-oci02/03).

### Deployed homelab apps ("production")

- The source of truth is `gitops/<app>/docker-compose.yaml`. Compose is the
  *input*; systemd (via a generated quadlet) is what runs and manages the service.
- The deploy agent (`deploy/deploy-agent.sh` in homelab-podman-apps) does, per app:
  `podman-compose pull`, `down`, `up --no-start --force-recreate`, then
  `podman_quadlet.sh create container <app>`, then restarts
  `container-<app>.service` under `systemctl --user`.
- Quadlet files are generated at deploy time into `~/.config/containers/systemd/`.
  Never hand-write or commit `.container` files for deployed apps, and never
  start a deployed app with `podman-compose up` (it fights the systemd unit).
  Change the compose file; the deploy agent regenerates the quadlet.
- One service per compose file, one app per directory. `container_name` must
  equal the app's directory name: the quadlet is generated for that container
  only. Commented-out services kept for reference are fine; leave them commented.
  If an app needs a second container, it gets its own `gitops/<app>/` directory.
- `podman_quadlet.sh` (`create|delete|recreate` `container|network` `<name>`) lives
  in my dotfiles (`~/.config/bin/utilities`, chezmoi-managed) and I also run it
  by hand on hosts. Use it instead of running `podlet` directly: it matches
  podlet to the host's Podman version, adds `[Install] WantedBy=default.target`,
  and reloads and starts the unit. Edit it only in the chezmoi source, and treat
  changes as infra changes (it drives every host's deploys): ask first.
- Debug a unit: `systemctl --user status container-<app>.service`,
  `journalctl --user -u container-<app>.service`, and
  `/usr/libexec/podman/quadlet -dryrun -user` for generator errors. In generated
  quadlets, `HealthCmd=` must be a plain command string, not JSON array syntax.

### Local development and testing

- `podman run` or `podman-compose up` directly is fine. Nothing here touches
  systemd or the deploy agent.

### Conventions for all compose files

- Images: pinned tags; my builds go to `registry.local.timmybtech.com/<app>:<version>`.
  Label `io.containers.autoupdate=registry` where auto-update is wanted.
- SELinux: `:Z` for private bind mounts, `:z` for shared; the podman socket is
  `/run/user/1000/podman/podman.sock`.
- Use the shared Postgres at `postgresql.homelab.lan`; don't bundle database
  containers.
- Secrets: `.app.env` encrypted with SOPS; the deploy agent decrypts to `.env`
  (gitignored). Never commit decrypted files.
- Layout: `gitops/<app>/`; a host subfolder only when the same app runs on
  several hosts. Register new apps in the right `gitops-apps.<host>.conf`.
- Disk is tight on these hosts, but `podman image prune` / `system prune` still
  needs my OK (AGENTS.md guardrails). Suggest it; don't run it.

## Verify

```bash
shellcheck <script>
podman-compose -f gitops/<app>/docker-compose.yaml config   # compose changes
pre-commit run --files <changed files>
# on the target host, after a deploy:
systemctl --user is-active container-<app>.service
/usr/libexec/podman/quadlet -dryrun -user
```
