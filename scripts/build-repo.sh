#!/usr/bin/env bash
set -euo pipefail

REPO_NAME="sweet-ime-custom"
PKG_DIR="/work/sweet-ime-bin"

PKGVER=$(sed -n 's/^pkgver=//p' "${PKG_DIR}/PKGBUILD" | head -n 1)
PKGREL=$(sed -n 's/^pkgrel=//p' "${PKG_DIR}/PKGBUILD" | head -n 1)

if [[ -z "${PKGVER}" || -z "${PKGREL}" ]]; then
  echo "Failed to parse pkgver/pkgrel from ${PKG_DIR}/PKGBUILD" >&2
  exit 1
fi

TARGET_VERSION="${PKGVER}-${PKGREL}"

echo "==> Updating Arch container and installing build prerequisites..."
pacman -Syu --noconfirm --needed base-devel sudo

# Create unprivileged builder user for makepkg
if ! id -u builder &>/dev/null; then
  useradd -m builder
  echo "builder ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/builder
  chmod 440 /etc/sudoers.d/builder
fi

# Speed up package compression in CI
sed -i 's/^COMPRESSZST=.*/COMPRESSZST=(zstd -c -T0 --fast -)/' /etc/makepkg.conf

BUILD_DIR="/tmp/build/sweet-ime-bin"
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}"

find "${PKG_DIR}" -mindepth 1 -maxdepth 1 -type f \
  ! -name '*.pkg.tar.*' \
  ! -name '*.tar.gz' \
  ! -name '*.tar.xz' \
  ! -name '*.zip' \
  -exec cp -a {} "${BUILD_DIR}/" \;
chown -R builder:builder "${BUILD_DIR}"

echo "==> Building sweet-ime-bin ${TARGET_VERSION}..."
su - builder -c "cd '${BUILD_DIR}' && makepkg -s --noconfirm"

echo "==> Collecting packages and generating pacman repository database..."
OUT_DIR="/work/out"
rm -rf "${OUT_DIR}"
mkdir -p "${OUT_DIR}"

cp "${BUILD_DIR}/"*.pkg.tar.zst "${OUT_DIR}/"

cd "${OUT_DIR}"
repo-add "${REPO_NAME}.db.tar.zst" *.pkg.tar.zst

# GitHub Releases does not preserve symlinks; replace with real copies
rm -f "${REPO_NAME}.db" "${REPO_NAME}.files"
cp "${REPO_NAME}.db.tar.zst" "${REPO_NAME}.db"
cp "${REPO_NAME}.files.tar.zst" "${REPO_NAME}.files"

echo "${TARGET_VERSION}" > "${OUT_DIR}/version.txt"
echo "${TARGET_VERSION}" > "${OUT_DIR}/package-version.txt"

ls -lh "${OUT_DIR}"
echo "==> Build completed: $(cat "${OUT_DIR}/version.txt")"
