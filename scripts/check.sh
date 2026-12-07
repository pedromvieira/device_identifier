#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

run_mix() {
  if command -v mise >/dev/null 2>&1; then
    mise exec -- mix "$@"
  else
    mix "$@"
  fi
}

echo "==> Checking formatting"
run_mix format --check-formatted

echo "==> Running full 3-tier test suite (unit, doctests, invariants, regression, full fixtures)"
run_mix test --include full_fixtures

echo "==> Running Credo (--strict)"
run_mix credo --strict

echo "==> Running Dialyzer"
run_mix dialyzer

echo "==> Generating ExDoc documentation"
run_mix docs

echo "==> Auditing Hex package contents"
TMP_UNPACK="$(mktemp -d)"
trap 'rm -rf "$TMP_UNPACK"' EXIT

run_mix hex.build --unpack -o "$TMP_UNPACK"

if find "$TMP_UNPACK" -type f \( \
  -name "*.yml" -o \
  -name "*.yaml" -o \
  -name "*.php" -o \
  -name "*.json" -o \
  -name "*.jsonl" -o \
  -name "*.tar" -o \
  -name "AGENTS.md" -o \
  -name "mix.lock" \
\) | grep -q .; then
  echo "ERROR: Forbidden data or dev files found inside Hex package!" >&2
  find "$TMP_UNPACK" -type f | sort >&2
  exit 1
fi

for forbidden_dir in docs scripts bench test tmp config priv/regexes; do
  if [[ -e "$TMP_UNPACK/$forbidden_dir" ]]; then
    echo "ERROR: Forbidden directory $forbidden_dir found inside Hex package!" >&2
    exit 1
  fi
done

echo "==> All checks passed! Package contents:"
find "$TMP_UNPACK" -maxdepth 4 -type f | sort
