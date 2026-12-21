#!/usr/bin/env bash
set -euo pipefail

package=${1:?package required}
version=${2:-}
assets_dir=${3:-out}

read_version_file() {
  tr -d '\r\n' < "$1"
}

if [[ -z "${version}" ]]; then
  if [[ -f "${assets_dir}/package-version.txt" ]]; then
    version=$(read_version_file "${assets_dir}/package-version.txt")
  elif [[ -f "${assets_dir}/version.txt" ]]; then
    version=$(read_version_file "${assets_dir}/version.txt")
  fi
fi

if [[ -z "${version}" && -f "${package}/PKGBUILD" ]]; then
  pkgver=$(sed -n 's/^pkgver=//p' "${package}/PKGBUILD" | head -n 1)
  pkgrel=$(sed -n 's/^pkgrel=//p' "${package}/PKGBUILD" | head -n 1)
  version="${pkgver}-${pkgrel}"
elif [[ -z "${version}" && -f PKGBUILD ]]; then
  pkgver=$(sed -n 's/^pkgver=//p' PKGBUILD | head -n 1)
  pkgrel=$(sed -n 's/^pkgrel=//p' PKGBUILD | head -n 1)
  version="${pkgver}-${pkgrel}"
fi

if [[ -z "${version}" ]]; then
  echo "could not determine package version" >&2
  exit 1
fi

version="${version#v}"
tag="${package}-v${version}"
title="${package} ${version}"
notes=$(mktemp)
trap 'rm -f "${notes}"' EXIT

{
  printf 'Built Arch Linux package(s) for `%s` %s.\n' "${package}" "${version}"
  printf '\n'
  if [[ -n "${GITHUB_REPOSITORY:-}" ]]; then
    printf -- '- Custom pacman repository: https://github.com/%s/releases/tag/repo\n' "${GITHUB_REPOSITORY}"
  else
    printf -- '- Custom pacman repository: `repo` release\n'
  fi
  if [[ -n "${UPSTREAM_URL:-}" ]]; then
    printf -- '- Upstream: %s\n' "${UPSTREAM_URL}"
  fi
} > "${notes}"

if gh release view "${tag}" >/dev/null 2>&1; then
  echo "release ${tag} already exists"
else
  gh release create "${tag}" \
    --title "${title}" \
    --notes-file "${notes}" \
    --target "${GITHUB_SHA:-HEAD}"
  echo "created release ${tag}"
fi

existing_assets=$(gh release view "${tag}" --json assets --jq '.assets[] | [.name, (.size | tostring), .state] | @tsv' 2>/dev/null || true)

shopt -s nullglob
assets=("${assets_dir}"/*.pkg.tar.zst)
uploaded=0
for asset in "${assets[@]}"; do
  asset_name=${asset##*/}
  existing_size=$(printf '%s\n' "${existing_assets}" | awk -F '\t' -v name="${asset_name}" '$1 == name { print $2; exit }')
  existing_state=$(printf '%s\n' "${existing_assets}" | awk -F '\t' -v name="${asset_name}" '$1 == name { print $3; exit }')

  if [[ "${existing_state}" == "uploaded" && "${existing_size}" != "0" ]]; then
    echo "asset ${asset_name} already exists on ${tag}; leaving it unchanged"
    continue
  fi
  if [[ -n "${existing_state}" ]]; then
    echo "asset ${asset_name} exists on ${tag} but is incomplete; replacing it"
    gh release delete-asset "${tag}" "${asset_name}" --yes
  fi
  gh release upload "${tag}" "${asset}"
  uploaded=$((uploaded + 1))
done
if ((uploaded)); then
  echo "uploaded ${uploaded} package asset(s) to ${tag}"
fi
