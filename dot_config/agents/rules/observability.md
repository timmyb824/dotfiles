---
paths:
  - "**/*alert*.y*ml"
  - "**/*rule*.y*ml"
  - "**/*slo*.y*ml"
  - "**/dashboards/**"
  - "**/grafana/**"
  - "**/prometheus/**"
  - "**/loki/**"
  - "**/tempo/**"
  - "**/alloy/**"
  - "**/*.alloy"
  - "**/otel*/**"
  - "**/*collector*.y*ml"
  - "**/*.promql"
---

# Observability rules

Applies at home (Prometheus, Loki, Tempo, OTel Collector, Alloy, Grafana Cloud
remote_write) and to SLO work generally. At work the platform is Grafana and
Honeycomb; follow whatever exists there.

## Metrics

- Prometheus naming: `snake_case`, base units, unit suffix (`_seconds`,
  `_bytes`), counters end in `_total`.
- Keep label cardinality bounded. Never use user IDs, request IDs, full URLs or
  raw error strings as labels.
- PromQL: `rate()` over a window of at least 4x the scrape interval (`[5m]` by
  default); `sum by (...)` with explicit labels; no `irate` in alerts.
- Recording rules follow `level:metric:operations`
  (e.g. `job:http_requests:rate5m`).

## Traces and logs

- OTel semantic conventions; always set `service.name`, `service.version` and
  `deployment.environment`.
- Logs are structured JSON with `trace_id`/`span_id` when a trace exists, so
  Loki and Tempo can link them.

## SLOs

- An SLI is a ratio of good events to valid events, defined from the user's
  point of view. Write the PromQL/Honeycomb query next to its definition.
- Every SLO states target, window (default 30d) and error budget.
- Alert on burn rate, not raw thresholds: multi-window multi-burn-rate
  (page: 14.4x over 1h and 5m; ticket: 6x over 6h and 30m, 1x over 3d).

## Alerts

- Each alert must be actionable. Include `severity` labels and `summary`,
  `description` and `runbook_url` annotations.
- Add a `for:` duration to avoid flapping. Homelab routing goes through n8n to
  Pushover; don't add new channels.
- Alerts must survive the thing they watch: cluster-level alerts belong in
  Grafana Cloud, not only in in-cluster Prometheus.

## Dashboards

- Dashboards as JSON in git. Use datasource template variables (by uid), not
  hard-coded datasource names.
- Proxmox metrics are cluster-aware; don't double-count across nodes, and
  aggregate by `id` or `node` deliberately.

## Verify

```bash
promtool check rules <file>
promtool test rules <test-file>      # when tests exist
promtool check config prometheus.yml
otelcol validate --config <file>     # or the collector distro's binary
alloy fmt <file>                     # Alloy configs
```

- For a new or changed PromQL query, run it against Prometheus (read-only) and
  show a sample of the result.
