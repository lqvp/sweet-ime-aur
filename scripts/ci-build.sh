#!/usr/bin/env bash
set -euo pipefail

[ "$#" -ge 1 ] || {
  echo "usage: $0 <package>..." >&2
  exit 2
}

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

for package in "$@"; do
  case "$package" in
    sweet-ime-bin | sweet-ime-git) ;;
    *) echo "unknown package: $package" >&2; exit 2 ;;
  esac
  mkdir -p "$root/.cache/aur-sources/$package"
  docker run --rm \
    -v "$root:/repo:ro" \
    -v "$root/.cache/aur-sources/$package:/cache" \
    archlinux:base-devel \
    bash /repo/scripts/ci-build-arch.sh "$package"
done
