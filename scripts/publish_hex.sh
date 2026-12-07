#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=true
fi

run_mix() {
  if command -v mise >/dev/null 2>&1; then
    mise exec -- mix "$@"
  else
    mix "$@"
  fi
}

if [[ "$DRY_RUN" == false ]]; then
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "ERROR: Git working tree is not clean. Commit or stash changes before publishing." >&2
    exit 1
  fi
fi

"$ROOT_DIR/scripts/check.sh"

VERSION="$(sed -n 's/^[[:space:]]*@version[[:space:]]*"\([^"]*\)"/\1/p' mix.exs | head -n1)"
if [[ -z "$VERSION" ]]; then
  echo "ERROR: Could not determine @version from mix.exs" >&2
  exit 1
fi

if [[ "$DRY_RUN" == true ]]; then
  echo "==> Dry run complete for device_identifier v${VERSION}"
  run_mix hex.build
  exit 0
fi

echo "==> Verifying Hex authentication"
run_mix hex.user whoami

read -r -p "Publish device_identifier v${VERSION} to Hex.pm? [y/N] " confirm
if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
  echo "Aborted."
  exit 1
fi

run_mix hex.publish --yes

echo ""
echo "==> Published device_identifier v${VERSION} to Hex.pm!"
echo "Next steps:"
echo "  git tag -a v${VERSION} -m \"Release v${VERSION}\""
echo "  git push origin main --tags"
