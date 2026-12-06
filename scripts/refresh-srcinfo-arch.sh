#!/usr/bin/env bash
# Runs inside archlinux:base-devel. Not intended to be called directly.
set -euo pipefail

package=${1:?package required}
update_checksums=${2:-0}

pacman -Sy --noconfirm --needed pacman-contrib >/dev/null

if ! id builder >/dev/null 2>&1; then
  useradd -m builder
fi

work=$(mktemp -d)
find "/repo/${package}" -mindepth 1 -maxdepth 1 -type f \
  ! -name '*.pkg.tar.*' \
  ! -name '*.tar.gz' \
  ! -name '*.tar.xz' \
  ! -name '*.zip' \
  -exec cp -a {} "$work/" \;
chown -R builder:builder "$work" /cache

if [ "$update_checksums" = 1 ]; then
  su builder -s /bin/bash -c "export SRCDEST=/cache; cd '$work' && updpkgsums"
fi

su builder -s /bin/bash -c "export SRCDEST=/cache; cd '$work' && makepkg --printsrcinfo" > "$work/.SRCINFO.new"
install -m 644 -o "$HOST_UID" -g "$HOST_GID" "$work/PKGBUILD" "/repo/${package}/PKGBUILD"
install -m 644 -o "$HOST_UID" -g "$HOST_GID" "$work/.SRCINFO.new" "/repo/${package}/.SRCINFO"
rm -rf "$work"
