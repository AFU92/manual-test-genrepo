#!/usr/bin/env bash
set -euo pipefail

# Runs generation per app in isolated virtualenvs under each app directory.
# Usage:
#   bash scripts/smoke-per-app-venv.sh           # generate all
#   bash scripts/smoke-per-app-venv.sh --cleanup # remove generated outputs (safe; preserves baseline in J/K)

repo_root="$(cd "$(dirname "$0")"/.. && pwd)"

log=true
cleanup=false
for arg in "$@"; do
  case "$arg" in
    --no-log) log=false ;;
    --cleanup) cleanup=true ;;
  esac
done

if $log; then
  logfile="$repo_root/verify-tests-run-per-app.txt"
  echo "[info] Logging to: $logfile"
  exec > >(tee "$logfile") 2>&1
fi

RG="rg"
if ! command -v rg >/dev/null 2>&1; then
  echo "[info] ripgrep (rg) not found; falling back to grep"
  RG="grep -R --line-number"
fi

:

# Pin genrepo version (override with GR_VERSION env)
GR_VERSION="${GR_VERSION:-0.1.5}"

create_and_use_venv() {
  local app_dir="$1"
  pushd "$app_dir" >/dev/null
  local venv_dir=".venv"
  if [[ ! -d "$venv_dir" ]]; then
    # Use the same Python interpreter running this script (ensures 3.10+ for PEP 604 types)
    local base_py
    base_py="$(python -c 'import sys; print(sys.executable)' 2>/dev/null || command -v python3 || command -v python)"
    echo "[info] creating venv in $app_dir/.venv (python: $base_py)"
    "$base_py" -m venv "$venv_dir"
  fi
  # shellcheck disable=SC1091
  source "$venv_dir/bin/activate"
  python -m pip install --upgrade pip >/dev/null
  python -m pip install --quiet "genrepo==${GR_VERSION}" >/dev/null
  if [[ -f requirements.txt ]]; then
    echo "[info] installing requirements for $(basename "$app_dir")"
    python -m pip install --quiet -r requirements.txt >/dev/null
  fi
  # Ensure the app package is importable as `app.*`
  export PYTHONPATH="$app_dir${PYTHONPATH+:$PYTHONPATH}"
}

do_cleanup() {
  echo "\n=== Cleanup generated repositories per app (isolated) ==="
  shopt -s nullglob
  for app_dir in "$repo_root"/apps/*; do
    case "$(basename "$app_dir")" in
      j-existing-combined-update|k-standalone-mixed-existing-new)
        echo "[skip] preserving baseline repos in $(basename "$app_dir")"
        continue
        ;;
    esac
    local target="$app_dir/app/repositories"
    if [[ -d "$target" ]]; then
      echo "[rm] $target"
      rm -rf "$target"
    fi
  done
  echo "[done] Cleanup finished."
}

run_all() {
  shopt -s nullglob
  for app_dir in "$repo_root"/apps/*; do
    app_name="$(basename "$app_dir")"
    echo "\n=== ${app_name} ==="
    create_and_use_venv "$app_dir"

    # Decide if we force overwrite on certain apps
    extra_flags=""
    case "$app_name" in
      j-existing-combined-update|k-standalone-mixed-existing-new)
        extra_flags="--force"
        ;;
    esac

    echo "[run] genrepo generate $extra_flags"
    tdir="$(python - <<'PY'
from importlib.resources import files
print(files('genrepo.templates'))
PY
)"
    genrepo generate $extra_flags --templates-dir "$tdir"

    echo "[verify] $app_name"
    case "$app_name" in
      a-standalone-sqlmodel)
        ls -1 app/repositories/ || true
        $RG -n "class UserRepository|def get\(|def list\(" app/repositories/user_repository.py || true
        ;;
      b-standalone-sqla-async)
        $RG -n "async def|from sqlalchemy.ext.asyncio import AsyncSession" app/repositories/invoice_repository.py || true
        ;;
      c-combined-sqlmodel)
        ls -1 app/repositories/ || true
        $RG -n "class BaseRepository|class UserRepository\(BaseRepository\[User\]\)" app/repositories/* || true
        ;;
      d-combined-sqlmodel-async-multi)
        ls -1 app/repositories/ || true
        $RG -n "async def|BaseRepository|class .*Repository\(BaseRepository\[" app/repositories/* || true
        ;;
      e-combined-sqla-multi)
        $RG -n "from sqlalchemy.orm import Session|class .*Repository\(BaseRepository\[" app/repositories/* || true
        ;;
      f-stub-only)
        $RG -n "TODO: implement|pass$" app/repositories/report_repository.py || true
        ;;
      g-discover)
        ls -1 app/repositories/ || true
        ;;
      h-base-only)
        $RG -n "class BaseRepository" app/repositories/base_repository.py || true
        ;;
      i-stub-only-missing-imports)
        $RG -n "TODO: implement|pass$" app/repositories/*_repository.py || true
        ;;
      j-existing-combined-update)
        $RG -n "class BaseRepository" app/repositories/base_repository.py || true
        $RG -n "class UserRepository\(BaseRepository\[User\]\)" app/repositories/user_repository.py || true
        $RG -n "def by_email\(" app/repositories/user_repository.py || true
        $RG -n "class OrderRepository\(BaseRepository\[Order\]\)" app/repositories/order_repository.py || true
        $RG -n "def total_amount\(" app/repositories/order_repository.py || true
        ;;
      k-standalone-mixed-existing-new)
        $RG -n "class InvoiceRepository|def create\(|def update\(" app/repositories/invoice_repository.py || true
        $RG -n "class UserRepository|def create\(|def delete\(" app/repositories/user_repository.py || true
        $RG -n "class OrderRepository|def create\(|def calculate_tax\(" app/repositories/order_repository.py || true
        ;;
      *)
        echo "[warn] No specific verifier for $app_name"
        ls -1 app/repositories/ 2>/dev/null || true
        ;;
    esac

    deactivate || true
    unset PYTHONPATH || true
    popd >/dev/null
  done
}

if $cleanup; then
  do_cleanup
else
  run_all
fi
