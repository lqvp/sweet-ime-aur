#!/usr/bin/env bash
set -euo pipefail

package=${1:?package required}
case "$package" in
  sweet-ime-bin) ;;
  sweet-ime-git)
    echo "${package} is a VCS package; no upstream-versioned release is created"
    exit 0
    ;;
  *) echo "unknown package: $package" >&2; exit 2 ;;
esac

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pkgver=$(sed -n 's/^pkgver=//p' "$root/$package/PKGBUILD" | head -n 1)
pkgrel=$(sed -n 's/^pkgrel=//p' "$root/$package/PKGBUILD" | head -n 1)
[ -n "$pkgver" ] && [ -n "$pkgrel" ] || {
  echo "could not read pkgver/pkgrel for $package" >&2
  exit 1
}

tag="${package}-v${pkgver}-${pkgrel}"
title="${package} ${pkgver}-${pkgrel}"
notes=$(mktemp)
trap 'rm -f "$notes"' EXIT
cat > "$notes" <<EOF
AUR publication of \`${package}\` ${pkgver}-${pkgrel}.

- AUR: https://aur.archlinux.org/packages/${package}
- Upstream release: https://github.com/frost-1256/sweet-ime/releases/tag/v${pkgver}
EOF

if gh release view "$tag" >/dev/null 2>&1; then
  echo "release $tag already exists"
  exit 0
fi

gh release create "$tag" \
  --title "$title" \
  --notes-file "$notes" \
  --target "${GITHUB_SHA:-master}"
echo "created release $tag"
