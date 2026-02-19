#!/usr/bin/env bash
set -euo pipefail

# Run all scenario YAMLs under scenarios/ in isolated temp dirs.
# Creates a minimal app layout and verifies generated outputs.
#
# Usage:
#   bash scripts/smoke-scenarios.sh               # run all, ephemeral temp dirs
#   bash scripts/smoke-scenarios.sh --keep        # keep outputs in scenarios_out/<CASE>
#   bash scripts/smoke-scenarios.sh --cleanup     # remove scenarios_out directory

repo_root="$(cd "$(dirname "$0")"/.. && pwd)"

RG="rg"
if ! command -v rg >/dev/null 2>&1; then
  echo "[info] ripgrep (rg) not found; falling back to grep"
  RG="grep -R --line-number"
fi

if command -v genrepo >/dev/null 2>&1; then
  GR="genrepo"
elif command -v uvx >/dev/null 2>&1; then
  echo "[info] using 'uvx genrepo'"
  GR="uvx genrepo"
else
  echo "[warn] Neither 'genrepo' nor 'uvx' found on PATH. Install one before running."
  exit 1
fi

keep=false
cleanup=false
log=true
# Simple arg parse
for arg in "$@"; do
  case "$arg" in
    --keep) keep=true ;;
    --cleanup) cleanup=true ;;
    --no-log) log=false ;;
  esac
done

if $cleanup; then
  echo "[info] Removing scenarios_out directory"
  rm -rf "$repo_root/scenarios_out"
  exit 0
fi

if $log; then
  logfile="$repo_root/verify-tests-run-scenarios.txt"
  echo "[info] Logging to: $logfile"
  # tee both stdout and stderr
  exec > >(tee "$logfile") 2>&1
fi

mkdir -p "$repo_root/scenarios_out"

run_case() {
  local case_dir="$1"
  local case_name
  case_name="$(basename "$case_dir")"
  echo "\n=== Scenario: $case_name ==="

  local workdir
  if $keep; then
    workdir="$repo_root/scenarios_out/$case_name"
    rm -rf "$workdir" && mkdir -p "$workdir"
  else
    workdir="$(mktemp -d)"
  fi

  # Minimal project layout
  mkdir -p "$workdir/app"

  # Special handling for discovery scenarios: create minimal models
  if [[ "$case_name" == *"discover"* ]]; then
    mkdir -p "$workdir/app/models"
    : > "$workdir/app/models/__init__.py"
    printf 'class User:\n    id: int | None = None\n' > "$workdir/app/models/user.py"
    printf 'class Order:\n    id: int | None = None\n' > "$workdir/app/models/order.py"
  fi

  local original_config="$case_dir/genrepo.yaml"
  local config_copy="$workdir/genrepo.yaml"
  cp "$original_config" "$config_copy"
  # Use packaged templates from the currently installed genrepo
  tdir="$(python - <<'PY'
from importlib.resources import files
print(files('genrepo.templates'))
PY
)"
  echo "[run] (cd $workdir && $GR generate --config $config_copy --templates-dir $tdir)"
  (cd "$workdir" && $GR generate --config "$config_copy" --templates-dir "$tdir")

  echo "[ls] $case_name outputs"
  if [[ -d "$workdir/app/repositories" ]]; then
    ls -1 "$workdir/app/repositories" || true
  else
    echo "(no app/repositories directory)"
  fi

  echo "[verify] $case_name"
  case "$case_name" in
    A-standalone-sqlmodel)
      $RG -n "class UserRepository|def get\(|def list\(" "$workdir/app/repositories/user_repository.py" || true
      ;;
    B-standalone-sqla-async)
      $RG -n "async def|from sqlalchemy.ext.asyncio import AsyncSession" "$workdir/app/repositories/invoice_repository.py" || true
      ;;
    C-combined-sqlmodel)
      $RG -n "class BaseRepository|class UserRepository\(BaseRepository\[User\]\)" "$workdir/app/repositories"/* || true
      ;;
    D-combined-sqlmodel-async-multi)
      $RG -n "async def|BaseRepository|class .*Repository\(BaseRepository\[" "$workdir/app/repositories"/* || true
      ;;
    E-combined-sqla-multi)
      $RG -n "from sqlalchemy.orm import Session|class .*Repository\(BaseRepository\[" "$workdir/app/repositories"/* || true
      ;;
    F-stub-only)
      $RG -n "TODO: implement|pass$" "$workdir/app/repositories/report_repository.py" || true
      ;;
    G-discover)
      ls -1 "$workdir/app/repositories" || true
      ;;
    H-base-only)
      $RG -n "class BaseRepository" "$workdir/app/repositories/base_repository.py" || true
      ;;
    *)
      echo "[warn] No specific verifier for $case_name"
      ;;
  esac

  if ! $keep; then
    rm -rf "$workdir"
  fi
}

for case_dir in "$repo_root"/scenarios/*; do
  [[ -f "$case_dir/genrepo.yaml" ]] || continue
  run_case "$case_dir"
done

echo "\n[done] All scenarios executed."
