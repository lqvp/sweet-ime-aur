# Sweet IME AUR packages

Unofficial Arch User Repository packaging for [frost-1256/sweet-ime](https://github.com/frost-1256/sweet-ime), a Japanese input method for fcitx5.

This repository contains two AUR pkgbases:

- `sweet-ime-bin/` repackages upstream's signed and attested prebuilt Linux release archive. This is the normal package for most users.
- `sweet-ime-git/` builds the latest upstream git source for fcitx5, including the Rust components and generated Mozc/Sudachi system dictionary. It is much heavier to build and intended for testing current development snapshots.

Each directory is published to its own AUR git repository (`sweet-ime-bin.git` and `sweet-ime-git.git`).

## Custom pacman repository (`sweet-ime-bin`)

Prebuilt Arch Linux packages for `sweet-ime-bin` (`x86_64`) are also hosted as a custom pacman repository on GitHub Releases (`repo` tag), automatically rebuilt via GitHub Actions.

### `/etc/pacman.conf`

```ini
[sweet-ime-custom]
SigLevel = Optional TrustAll
Server = https://github.com/lqvp/sweet-ime-aur/releases/download/repo
```

### Install

```bash
paru -Sy sweet-ime-bin
```

## Automation

- `validate.yml` builds each package in parallel in a clean `archlinux:base-devel` container, installs the result, checks `.SRCINFO`, `namcap`, linked libraries, and a small settings-app smoke test.
- `update.yml` polls upstream stable releases hourly. When a release appears, it verifies the provenance of upstream's `SHA256SUMS`, updates `sweet-ime-bin` checksums, runs the same Arch validation, opens an update PR, merges it automatically once validation has passed, and dispatches both the AUR publish and custom pacman repo workflows. `sweet-ime-git` is a VCS package and is not updated for normal upstream commits.
- `repo.yml` builds `sweet-ime-bin` inside `archlinux:base-devel`, generates the `sweet-ime-custom` pacman repository database, and uploads the latest package and DB files to the rolling `repo` GitHub Release. It also uploads the package artifact to an idempotent versioned GitHub Release with tags such as `sweet-ime-bin-v1.6.0-1`, so older builds remain available after the rolling repository moves forward.
- `publish.yml` runs after merge to `master` and pushes each package directory to its AUR git repository when the `AUR_SSH_PRIVATE_KEY` repository secret is configured. No upstream-versioned release is created for the VCS package.

The update PR merge is automatic because the same job already validated the package in a clean Arch container before opening the PR. If the auto-merge fails, the PR stays open for manual review.

## Local validation

Docker is required:

```sh
scripts/ci-build.sh sweet-ime-bin
scripts/ci-build.sh sweet-ime-git
```

Refresh `.SRCINFO` without changing checksums:

```sh
scripts/refresh-srcinfo.sh sweet-ime-bin
scripts/refresh-srcinfo.sh sweet-ime-git
```

Regenerate checksums and `.SRCINFO` after changing `pkgver` or source URLs:

```sh
scripts/refresh-srcinfo.sh --update-checksums sweet-ime-bin
```

Downloaded upstream sources are cached under `.cache/aur-sources/`.

## AUR publication setup

1. Create an AUR account and add a dedicated SSH public key to the account.
2. Store the matching private key as this repository's `AUR_SSH_PRIVATE_KEY` Actions secret.
3. Push the initial package contents to `master`, then run `publish.yml` once with **Run workflow**.
4. Confirm that `https://aur.archlinux.org/packages/sweet-ime-bin` and `https://aur.archlinux.org/packages/sweet-ime-git` exist.

The publisher uses a pinned `aur.archlinux.org` Ed25519 host key and never force-pushes to AUR.
