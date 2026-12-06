#!/usr/bin/env bash
# Runs inside archlinux:base-devel. Not intended to be called directly.
set -euo pipefail

package=${1:?package required}

pacman -Sy --noconfirm --needed sudo namcap >/dev/null

if ! id builder >/dev/null 2>&1; then
  useradd -m builder
fi
printf 'builder ALL=(ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/builder
chmod 440 /etc/sudoers.d/builder

work=$(mktemp -d)
find "/repo/${package}" -mindepth 1 -maxdepth 1 -type f \
  ! -name '*.pkg.tar.*' \
  ! -name '*.tar.gz' \
  ! -name '*.tar.xz' \
  ! -name '*.zip' \
  -exec cp -a {} "$work/" \;
chown -R builder:builder "$work" /cache

su builder -s /bin/bash -c "cd '$work' && makepkg --printsrcinfo" > "$work/.SRCINFO.generated"
if [[ "$package" == *-git ]]; then
  # VCS package versions are computed from the upstream clone at build time;
  # the checked-in .SRCINFO is intentionally not regenerated for each commit.
  sed 's/^	pkgver = .*/	pkgver = VCS/' "$work/.SRCINFO" > "$work/.SRCINFO.normalized"
  sed 's/^	pkgver = .*/	pkgver = VCS/' "$work/.SRCINFO.generated" > "$work/.SRCINFO.generated.normalized"
  srcinfo_a="$work/.SRCINFO.normalized"
  srcinfo_b="$work/.SRCINFO.generated.normalized"
else
  srcinfo_a="$work/.SRCINFO"
  srcinfo_b="$work/.SRCINFO.generated"
fi
if ! diff -u "$srcinfo_a" "$srcinfo_b"; then
  echo "${package}: .SRCINFO is not up to date" >&2
  exit 1
fi

su builder -s /bin/bash -c "export SRCDEST=/cache; cd '$work' && makepkg -f --syncdeps --noconfirm"

pkgfile=$(find "$work" -maxdepth 1 -type f -name "${package}-[0-9]*-x86_64.pkg.tar.zst" | sort | tail -n 1)
if [ -z "$pkgfile" ]; then
  echo "${package}: built package not found" >&2
  exit 1
fi

pacman -U --noconfirm "$pkgfile"

echo "--- namcap ${package} ---"
namcap_output=$(namcap "$pkgfile" 2>&1 || true)
printf '%s\n' "$namcap_output"
if printf '%s\n' "$namcap_output" | grep -Eq '(^|[[:space:]])E:'; then
  echo "${package}: namcap reported errors" >&2
  exit 1
fi

echo "--- smoke ${package} ---"
test -s /usr/lib/fcitx5/sweetime.so
test -s /usr/lib/fcitx5/sweetui.so
test -s /usr/share/sweet-ime/system.dict
for binary in \
  /usr/lib/fcitx5/sweetime.so \
  /usr/lib/fcitx5/sweetui.so \
  /usr/bin/sweet-settings \
  /usr/bin/sweet-zenz-pack; do
  if ldd "$binary" | grep -q 'not found'; then
    echo "${package}: unresolved shared library in $binary" >&2
    ldd "$binary" >&2
    exit 1
  fi
done
fcitx5 --version >/dev/null
rm -rf /tmp/sweet-ime-theme-test
mkdir -p /tmp/sweet-ime-theme-test
sweet-settings --write-fcitx-themes /tmp/sweet-ime-theme-test
test "$(find /tmp/sweet-ime-theme-test -type f | wc -l)" -gt 0

echo "${package}: build, install, .SRCINFO, namcap and smoke checks passed"
rm -rf "$work"
