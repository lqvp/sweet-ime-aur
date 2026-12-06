#!/usr/bin/env bash
set -euo pipefail

[ "$#" -ge 1 ] || {
  echo "usage: $0 <package>..." >&2
  exit 2
}

for package in "$@"; do
  case "$package" in
    sweet-ime-bin | sweet-ime-git) ;;
    *) echo "unknown package: $package" >&2; exit 2 ;;
  esac
done

write_output() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    printf '%s\n' "$1" >> "$GITHUB_OUTPUT"
  fi
}

if [ -z "${AUR_SSH_PRIVATE_KEY:-}" ]; then
  echo "AUR_SSH_PRIVATE_KEY is not configured; skipping $*"
  write_output 'aur_published=false'
  exit 0
fi

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/ssh"
printf '%s\n' "$AUR_SSH_PRIVATE_KEY" > "$work/ssh/aur"
chmod 600 "$work/ssh/aur"
cat > "$work/ssh/known_hosts" <<'EOF'
aur.archlinux.org ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEuBKrPzbawxA/k2g6NcyV5jmqwJ2s+zpgZGZ7tpLIcN
EOF

export GIT_SSH_COMMAND="ssh -i $work/ssh/aur -o IdentitiesOnly=yes -o UserKnownHostsFile=$work/ssh/known_hosts"
export GIT_AUTHOR_NAME='github-actions[bot]'
export GIT_AUTHOR_EMAIL='41898282+github-actions[bot]@users.noreply.github.com'
export GIT_COMMITTER_NAME='github-actions[bot]'
export GIT_COMMITTER_EMAIL='41898282+github-actions[bot]@users.noreply.github.com'

for package in "$@"; do
  clone_dir="$work/aur-${package}"
  git clone "ssh://aur@aur.archlinux.org/${package}.git" "$clone_dir"
  cd "$clone_dir"
  git checkout -B master

  find . -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
  find "$root/$package" -mindepth 1 -maxdepth 1 -type f \
    ! -name '*.pkg.tar.*' \
    ! -name '*.tar.gz' \
    ! -name '*.tar.xz' \
    ! -name '*.zip' \
    -exec cp -a {} . \;
  if [ -f "$root/LICENSE" ]; then
    cp "$root/LICENSE" LICENSE
  fi

  git add -A
  if git diff --cached --quiet; then
    echo "${package}: AUR is already up to date"
    continue
  fi

  if [[ "$package" == *-git ]]; then
    message="Update ${package} packaging"
  else
    pkgver=$(sed -n 's/^pkgver=//p' PKGBUILD | head -n 1)
    pkgrel=$(sed -n 's/^pkgrel=//p' PKGBUILD | head -n 1)
    message="Update ${package} to ${pkgver}-${pkgrel}"
  fi
  git commit -m "$message"
  git push origin HEAD:master

  echo "${package}: pushed to AUR"
done

write_output 'aur_published=true'
