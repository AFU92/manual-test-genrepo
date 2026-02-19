Genrepo manual smoke tests (install + generate repos in each mode)

Overview
- Monorepo with apps A–K for manual testing of `genrepo` (modes and ORMs).
- Each app has its own `genrepo.yaml` and, except case I, a minimal `app/models` package.
- Use `scripts/smoke.sh` to generate inside each app and verify classes/method signatures.

Prerequisites
- Python 3.10+ on PATH
- `rg` (ripgrep) for fast verification (script falls back to `grep` if missing)

Install options (pick one)
- From PyPI (recommended)
  - `python -m venv .venv && source .venv/bin/activate`
  - `pip install --upgrade pip`
  - `pip install genrepo`
- From local artifacts (dist/)
  - `python -m venv .venv && source .venv/bin/activate`
  - `pip install dist/genrepo-*.whl` (or the matching `*.tar.gz`)
- With pipx
  - `pipx install genrepo`

Sanity check
- Installed: `genrepo healthcheck --verbose`
- With uvx (no install): `uvx genrepo healthcheck --verbose`

Template source and version
- Ensure you are on `genrepo==0.1.5` (expected templates):
  - `which genrepo` should point to your active venv.
  - `python -c "import genrepo,inspect; print(genrepo.__version__, genrepo.__file__)"` should print `0.1.5`.
  - `python - <<'PY'\nfrom importlib.resources import files\nprint(files('genrepo.templates'))\nPY` shows the actual packaged templates directory.
- These runners force packaged templates via `--templates-dir` so local copies don’t override.
- If needed, reinstall: `pip uninstall -y genrepo && pip install --no-cache-dir genrepo==0.1.5`.

Run all apps
- `bash scripts/smoke.sh`  # walks apps A–K and verifies outputs; logs to `verify-tests-run.txt`
  - If `genrepo` is not on PATH, the script tries `uvx genrepo` automatically.
  - Recommended: install per-app dependencies before running (see below).
  - Safe cleanup: `bash scripts/smoke.sh --cleanup` (keeps J/K baseline repos).

- Run a single scenario
- You can follow the inline steps in `scripts/smoke.sh` or run parts manually using YAMLs in `scenarios/<CASE>/genrepo.yaml`.
- To execute all scenarios in isolation: `bash scripts/smoke-scenarios.sh` (use `--keep` to persist outputs under `scenarios_out/`, logs to `verify-tests-run-scenarios.txt`).
- To execute all scenarios in isolation: `bash scripts/smoke-scenarios.sh` (use `--keep` to persist outputs under `scenarios_out/`).

Scenarios vs Apps
- Scenarios (`scenarios/`): ready-to-run YAMLs with `genrepo generate --config scenarios/<CASE>/genrepo.yaml`. They use `allow_missing_models: true` so you can validate shapes/method coverage without real model imports. Useful as canonical templates and for copy/paste into other repos.
- Apps (`apps/`): end-to-end minimal projects (include `app/models` and their own `genrepo.yaml`). Here `allow_missing_models` is typically `false` to validate real imports. These are what `scripts/smoke.sh` executes and verifies.
- Why both: scenarios document intent and configuration variants in a portable way; apps validate the full flow inside a “real” project. Use one for quick config testing, the other for full E2E runs.

Cleanup
- `bash scripts/smoke.sh --cleanup`  # removes `app/repositories` inside each app (except baselines J/K)

Per-app requirements (simple isolation)
- Each app includes a minimal `requirements.txt` with its ORM (e.g., `sqlmodel` or `SQLAlchemy`).
- Install all into your current venv: `bash scripts/install-app-reqs.sh`
- Or per app: `pip install -r apps/<case>/requirements.txt`

- Per-app venvs (strong isolation)
- Create a dedicated venv per app and run generation/verification within each (logs to `verify-tests-run-per-app.txt`):
  - `bash scripts/smoke-per-app-venv.sh`
- Safe cleanup preserving baselines (J/K):
  - `bash scripts/smoke-per-app-venv.sh --cleanup`

Notes
- ORM cases: SQLModel and SQLAlchemy (sync/async). No-ORM cases: stub-only (F, I).
- App G uses discovery (`models: all`) with `app/models` and minimal stubs.
- App I intentionally has no `app/models`; it uses `stub_only + allow_missing_models: true` to validate generation without real imports.
- Verification prefers `rg`; falls back to `grep` if not available.

Structure
- `apps/a-standalone-sqlmodel/`: Standalone + SQLModel (sync) with `User`.
- `apps/b-standalone-sqla-async/`: Standalone + SQLAlchemy (async) with `Invoice`.
- `apps/c-combined-sqlmodel/`: Combined + SQLModel (sync) with `User` + base.
- `apps/d-combined-sqlmodel-async-multi/`: Combined + SQLModel (async) with `User/Order/Product`.
- `apps/e-combined-sqla-multi/`: Combined + SQLAlchemy (sync) with `Customer/Invoice/Item`.
- `apps/f-stub-only/`: Stub-only (no ORM) with `Report`.
- `apps/g-discover/`: Discovery (`models: all`) with `User/Order`.
- `apps/h-base-only/`: Base-only (SQLModel, sync).
- `apps/i-stub-only-missing-imports/`: Stub-only without `app/models` (missing imports allowed).
- `apps/j-existing-combined-update/`: Pre-existing repos; regenerate base and add personalized methods.
- `apps/k-standalone-mixed-existing-new/`: Standalone; mix of existing repos and a new one; adds `delete` to User, `calculate_tax` to Order, and creates `Invoice` with `create`+`update`.

Using uv to install/run
- Without installing (isolated): `uvx genrepo generate` (or any subcommand)
- Install into a venv with uv:
  - `uv venv && source .venv/bin/activate`
  - `uv pip install --upgrade pip`
  - `uv pip install genrepo`  (or `uv pip install dist/genrepo-*.whl`)
  - Then: `genrepo healthcheck --verbose` and `bash scripts/smoke.sh`

Full reset (optional)
- Safe cleanup of generated repos: `bash scripts/smoke.sh --cleanup`
- Remove per-app venvs: `find apps -type d -name ".venv" -exec rm -rf {} +`
- Remove verification outputs: `rm -f verify-tests-run*.txt`
- Remove J/K baselines (use with care):
  - `rm -rf apps/j-existing-combined-update/app/repositories`
  - `rm -rf apps/k-standalone-mixed-existing-new/app/repositories`
