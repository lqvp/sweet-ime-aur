#!/usr/bin/env bash
set -euo pipefail

repo_name=${1:?repo name required}
package=${2:?package required}
release_title=${3:?release title required}
extra_notes=${4:-}

TAG="repo"
BUILT_VER=$(tr -d '\r\n' < out/version.txt)
BUILD_DATE=$(date -u +"%Y-%m-%d %H:%M:%S UTC")
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# Preserve the immutable per-version artifact before mutating the rolling
# repository release. If this fails, version.txt remains unchanged and the
# next scheduled run will retry the same version.
"${SCRIPT_DIR}/create-release.sh" "${package}" "" out

if ! gh release view "${TAG}" >/dev/null 2>&1; then
  gh release create "${TAG}" \
    --title "${release_title}" \
    --notes "Latest version: \`${BUILT_VER}\` (built ${BUILD_DATE})"
fi

OLD_PKGS=$(gh release view "${TAG}" --json assets --jq '.assets[].name | select(endswith(".pkg.tar.zst"))' || true)

gh release upload "${TAG}" out/*.pkg.tar.zst --clobber
gh release upload "${TAG}" \
  "out/${repo_name}.db" \
  "out/${repo_name}.db.tar.zst" \
  "out/${repo_name}.files" \
  "out/${repo_name}.files.tar.zst" \
  --clobber

NEW_PKGS=$(cd out && ls -1 *.pkg.tar.zst)
for old in ${OLD_PKGS}; do
  if ! echo "${NEW_PKGS}" | grep -qx "${old}"; then
    echo "Removing old asset: ${old}"
    gh release delete-asset "${TAG}" "${old}" --yes || true
  fi
done

notes=$(mktemp)
trap 'rm -f "${notes}"' EXIT
{
  printf 'Latest version: `%s` (built %s)\n' "${BUILT_VER}" "${BUILD_DATE}"
  if [[ -n "${extra_notes}" ]]; then
    printf '\n%s\n' "${extra_notes}"
  fi
} > "${notes}"
gh release edit "${TAG}" --notes-file "${notes}"

# version.txt is the completion marker used by the scheduler. Update it only
# after every package and repository database asset has been published.
gh release upload "${TAG}" out/version.txt --clobber
