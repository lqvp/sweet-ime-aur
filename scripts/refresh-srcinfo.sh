#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "usage: $0 [--update-checksums] <package>..." >&2
  exit 2
}

update_checksums=0
if [ "${1:-}" = "--update-checksums" ]; then
  update_checksums=1
  shift
fi
[ "$#" -ge 1 ] || usage

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

for package in "$@"; do
  case "$package" in
    sweet-ime-bin | sweet-ime-git) ;;
    *) echo "unknown package: $package" >&2; exit 2 ;;
  esac
  mkdir -p "$root/.cache/aur-sources/$package"
  docker run --rm \
    -e "HOST_UID=$(id -u)" \
    -e "HOST_GID=$(id -g)" \
    -v "$root:/repo" \
    -v "$root/.cache/aur-sources/$package:/cache" \
    archlinux:base-devel \
    bash /repo/scripts/refresh-srcinfo-arch.sh "$package" "$update_checksums"
done
