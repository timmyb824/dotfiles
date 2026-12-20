---
paths:
  - "**/*.py"
  - "**/pyproject.toml"
  - "**/uv.lock"
  - "**/requirements*.txt"
---

# Python rules

## Tooling

- `uv` for everything: `uv add`, `uv sync`, `uv run`, `uvx` for one-off tools,
  `uv run --script` (with inline PEP 723 metadata) for standalone scripts. Never
  bare `pip`, `python -m venv`, pipx or poetry.
- Commit `uv.lock`. `requires-python` is the supported range; its lower bound is
  the oldest version I support (default `">=3.12"`).
- For anything that runs (services, CLIs), commit `.python-version` with the
  minor version only (`3.12`, not `3.12.7`). It's the single source for the
  interpreter: CI reads it (`python-version-file: .python-version`), and the
  Dockerfile base image uses the same minor version. Never hardcode the version
  anywhere else. Bump the pin and the `requires-python` lower bound together.
- Single-file `uv run --script` scripts skip `.python-version`; inline
  `requires-python` metadata is enough.
- **Lint/format: ruff.** I'm migrating off black, isort and autopep8. When you
  touch a repo still on them, propose the swap (pyproject config, pre-commit
  hooks, dev deps) as its own `chore:` commit, never mixed with logic changes.
- **Sourcery** (pre-commit hook, where a repo has it) stays alongside ruff; it's
  not part of the black/isort migration. When they disagree, ruff wins; resolve
  the conflict once in `.sourcery.yaml` (`ignore:` the rule) rather than with
  per-line suppressions. Apply other Sourcery suggestions unless they hurt
  readability, and say which you skipped.
- If the Sourcery hook fails because it isn't authenticated, report it. Never
  skip it (`SKIP=`, `--no-verify`) to get a commit through.
- **Types: ty** (`uv run ty check`, or `uvx ty check` if it isn't a dev dep).
  Type hints on every function parameter and return value.
- Dev deps go in `[dependency-groups] dev`, not `optional-dependencies`. In
  older projects that still use extras, `uv sync --all-extras` sets up the env.

Starter config for new projects or migrations:

```toml
[tool.ruff]
line-length = 100
target-version = "py312"

[tool.ruff.lint]
select = ["E", "F", "W", "I", "B", "UP", "SIM", "RUF", "S"]
ignore = ["S101"]  # assert is fine in tests

[tool.pytest.ini_options]
pythonpath = [".", "src"]
```

## Code style

- Layout: `src/<pkg>/`, `tests/`, `pyproject.toml`, `Dockerfile`, `.env.example`.
- Prefer stdlib and small deps. `httpx` over `requests`.
- Config from env vars, read in one place (a settings module or dataclass) and
  documented in `.env.example`. No secrets in code or defaults.
- Services log structured JSON to stdout (`python-json-logger`); no `print`.
  `rich` is fine for CLI output.
- Long-running services expose Prometheus metrics (`prometheus-client`) and a
  health endpoint.
- Docstrings on every class, method and function.
- f-strings for formatting; imports at the top of the file; the walrus operator
  (`:=`) where it makes code clearer.
- Every HTTP call sets an explicit timeout (`httpx` or `requests`).
- Small, explicit functions over clever abstractions. No bare `except:`; catch
  specific exceptions and log context.

## Testing

- pytest. Unit tests don't touch the network or real services; mock at the
  boundary (httpx transport, broker client).
- New logic gets tests; bug fixes get a regression test that failed first.

## Releases and containers

- Repos using python-semantic-release derive versions from Conventional Commit
  types (`feat` = minor, breaking = major), so pick the commit type carefully.
- Dockerfiles: multi-stage with the official uv image, `uv sync --frozen
  --no-dev`, run as non-root, pinned base image tag.

## Verify

```bash
uv run ruff check . && uv run ruff format --check .
uv run ty check
uv run pytest -q
pre-commit run --files <changed files>   # if the repo has hooks
```
