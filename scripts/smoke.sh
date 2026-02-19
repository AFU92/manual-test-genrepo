#!/usr/bin/env bash
set -euo pipefail

# Monorepo runner: executes generation inside apps a–i and verifies outputs.

RG="rg"
if ! command -v rg >/dev/null 2>&1; then
  echo "[info] ripgrep (rg) not found; falling back to grep"
  RG="grep -R --line-number"
fi

log=true
cleanup=false
for arg in "$@"; do
  case "$arg" in
    --no-log) log=false ;;
    --cleanup) cleanup=true ;;
  esac
done

if $log; then
  logfile="$repo_root/verify-tests-run.txt"
  echo "[info] Logging to: $logfile"
  exec > >(tee "$logfile") 2>&1
fi

repo_root="$(cd "$(dirname "$0")"/.. && pwd)"

run_healthcheck() {
  echo "\n=== Healthcheck ==="
  if command -v genrepo >/dev/null 2>&1; then
    GR="genrepo"
  elif command -v uvx >/dev/null 2>&1; then
    echo "[info] using 'uvx genrepo'"
    GR="uvx genrepo"
  else
    echo "[warn] Neither 'genrepo' nor 'uvx' found on PATH. Install one before running."
    exit 1
  fi
  $GR healthcheck --verbose || true
}

case_A() {
  pushd "$repo_root/apps/a-standalone-sqlmodel" >/dev/null
  echo "\n=== A — Standalone (SQLModel, sync) ==="
  $GR generate
  ls -1 app/repositories/
  $RG -n "class UserRepository|def get\(|def list\(" app/repositories/user_repository.py
  popd >/dev/null
}

case_B() {
  pushd "$repo_root/apps/b-standalone-sqla-async" >/dev/null
  echo "\n=== B — Standalone (SQLAlchemy, async) ==="
  $GR generate
  $RG -n "async def|from sqlalchemy.ext.asyncio import AsyncSession" app/repositories/invoice_repository.py
  popd >/dev/null
}

case_C() {
  pushd "$repo_root/apps/c-combined-sqlmodel" >/dev/null
  echo "\n=== C — Combined (SQLModel, sync, single model) ==="
  $GR generate
  ls -1 app/repositories/
  $RG -n "class BaseRepository|class UserRepository\(BaseRepository\[User\]\)" app/repositories/*
  popd >/dev/null
}

case_D() {
  pushd "$repo_root/apps/d-combined-sqlmodel-async-multi" >/dev/null
  echo "\n=== D — Combined (SQLModel, async, multiple models) ==="
  $GR generate
  ls -1 app/repositories/
  $RG -n "async def|BaseRepository|class .*Repository\(BaseRepository\[" app/repositories/*
  popd >/dev/null
}

case_E() {
  pushd "$repo_root/apps/e-combined-sqla-multi" >/dev/null
  echo "\n=== E — Combined (SQLAlchemy, sync, multiple models) ==="
  $GR generate
  $RG -n "from sqlalchemy.orm import Session|class .*Repository\(BaseRepository\[" app/repositories/*
  popd >/dev/null
}

case_F() {
  pushd "$repo_root/apps/f-stub-only" >/dev/null
  echo "\n=== F — Stub-only (signatures, no ORM logic) ==="
  $GR generate
  $RG -n "TODO: implement|pass$" app/repositories/report_repository.py
  popd >/dev/null
}

case_G() {
  pushd "$repo_root/apps/g-discover" >/dev/null
  echo "\n=== G — Discover all models under a package ==="
  $GR generate
  ls -1 app/repositories/
  popd >/dev/null
}

case_H() {
  pushd "$repo_root/apps/h-base-only" >/dev/null
  echo "\n=== H — Base-only (SQLModel, sync) ==="
  $GR generate
  $RG -n "class BaseRepository" app/repositories/base_repository.py
  popd >/dev/null
}

case_I() {
  pushd "$repo_root/apps/i-stub-only-missing-imports" >/dev/null
  echo "\n=== I — Stub-only with missing model imports (no models package) ==="
  $GR generate
  $RG -n "TODO: implement|pass$" app/repositories/*_repository.py
  popd >/dev/null
}

case_J() {
  pushd "$repo_root/apps/j-existing-combined-update" >/dev/null
  echo "\n=== J — Existing repos: regenerate base and add personalized methods ==="
  $GR generate --force
  $RG -n "class BaseRepository" app/repositories/base_repository.py
  $RG -n "class UserRepository\(BaseRepository\[User\]\)" app/repositories/user_repository.py
  $RG -n "def by_email\(" app/repositories/user_repository.py
  $RG -n "class OrderRepository\(BaseRepository\[Order\]\)" app/repositories/order_repository.py
  $RG -n "def total_amount\(" app/repositories/order_repository.py
  popd >/dev/null
}

case_K() {
  pushd "$repo_root/apps/k-standalone-mixed-existing-new" >/dev/null
  echo "\n=== K — Standalone mixed: new repo + edit existing repos per-method ==="
  $GR generate --force
  $RG -n "class InvoiceRepository|def create\(|def update\(" app/repositories/invoice_repository.py
  $RG -n "class UserRepository|def create\(|def delete\(" app/repositories/user_repository.py
  $RG -n "class OrderRepository|def create\(|def calculate_tax\(" app/repositories/order_repository.py
  popd >/dev/null
}

run_all() {
  run_healthcheck
  case_A
  case_B
  case_C
  case_D
  case_E
  case_F
  case_G
  case_H
  case_I
  case_J
  case_K
}

do_cleanup() {
  echo "\n=== Cleanup generated repositories in apps (safe) ==="
  # Preserve baseline repos for J and K (pre-existing/customized tests)
  find "$repo_root/apps" -type d -path "*/app/repositories" \
    -not -path "*/j-existing-combined-update/*" \
    -not -path "*/k-standalone-mixed-existing-new/*" \
    -exec echo "[rm] {}" \; -exec rm -rf {} + || true
  echo "[done] Removed app/repositories (excluding J/K baselines)"
}

if $cleanup; then
  do_cleanup
else
  run_all
fi
