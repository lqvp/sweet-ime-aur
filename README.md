# sweet-ime AUR packages

Unofficial Arch User Repository packaging for [frost-1256/sweet-ime](https://github.com/frost-1256/sweet-ime), a Japanese input method for fcitx5.

## Packages

- `sweet-ime/` — builds the fcitx5 addon, settings app, tools, and system dictionary from upstream source. This is the canonical package.
- `sweet-ime-bin/` — repackages upstream's signed and attested prebuilt Linux release archive for users who want a fast install. It provides and conflicts with `sweet-ime`.

Only the source package can carry the downstream patch that makes updater guidance package-manager appropriate. The `-bin` package uses upstream binaries unmodified, so do not use its in-app Linux updater; update through the AUR instead.

## Automation

- `validate.yml` builds each package in a clean `archlinux:base-devel` container, installs the result, checks `.SRCINFO`, `namcap`, linked libraries, and a small settings-app smoke test.
- `update.yml` polls upstream stable releases once a day. When a release appears, it updates pinned versions and checksums, runs the same Arch validation, and opens an update PR.
- `publish.yml` runs after merge to `master` and pushes each package directory to its separate AUR git repository when the `AUR_SSH_PRIVATE_KEY` repository secret is configured.

This intentionally keeps a human merge step between automated validation and AUR publication.

## Local validation

Docker is required. Run either package's complete build and smoke validation with:

```sh
scripts/ci-build.sh sweet-ime
scripts/ci-build.sh sweet-ime-bin
```

Refresh `.SRCINFO` without changing checksums:

```sh
scripts/refresh-srcinfo.sh sweet-ime sweet-ime-bin
```

Regenerate checksums and `.SRCINFO` after changing `pkgver` or source URLs:

```sh
scripts/refresh-srcinfo.sh --update-checksums sweet-ime sweet-ime-bin
```

Downloaded upstream sources are cached under `.cache/aur-sources/`.

## AUR publication setup

1. Create an AUR account and add a dedicated SSH public key to the account.
2. Store the matching private key as this repository's `AUR_SSH_PRIVATE_KEY` Actions secret.
3. Push the initial package contents to `master`, then run `publish.yml` once with **Run workflow**.
4. Confirm that these package pages exist:
   - `https://aur.archlinux.org/packages/sweet-ime`
   - `https://aur.archlinux.org/packages/sweet-ime-bin`

The publisher uses a pinned `aur.archlinux.org` Ed25519 host key and never force-pushes to AUR.
