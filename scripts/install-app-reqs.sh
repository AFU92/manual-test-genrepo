#!/usr/bin/env bash
set -euo pipefail

# Install per-app requirements into the CURRENT Python environment (venv recommended).
# Usage: source .venv/bin/activate && bash scripts/install-app-reqs.sh

repo_root="$(cd "$(dirname "$0")"/.. && pwd)"

if ! command -v pip >/dev/null 2>&1; then
  echo "[error] pip not found on PATH. Activate your venv first."
  exit 1
fi

echo "[info] Installing per-app requirements into: $(python -c 'import sys; print(sys.executable)')"

shopt -s nullglob
for req in "$repo_root"/apps/*/requirements.txt; do
  app_dir="$(dirname "$req")"
  echo "\n=== Installing requirements for: ${app_dir#"$repo_root/"} ==="
  echo "[cmd] pip install -r $req"
  pip install -r "$req"
done
echo "\n[done] Per-app requirements installed."

