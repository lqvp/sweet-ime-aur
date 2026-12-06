# sweet-ime-bin AUR package

Unofficial Arch User Repository packaging for [frost-1256/sweet-ime](https://github.com/frost-1256/sweet-ime), a Japanese input method for fcitx5.

`sweet-ime-bin/` repackages upstream's signed and attested prebuilt Linux release archive. Only the binary package is published: building the large Rust/C++/dictionary source tree on every user's machine is impractical for normal AUR installs.

The package uses upstream binaries unmodified, so do not use the in-app Linux updater; update through the AUR instead.

## Automation

- `validate.yml` builds the package in a clean `archlinux:base-devel` container, installs the result, checks `.SRCINFO`, `namcap`, linked libraries, and a small settings-app smoke test.
- `update.yml` polls upstream stable releases once a day. When a release appears, it verifies the provenance of upstream's `SHA256SUMS`, updates checksums, runs the same Arch validation, opens an update PR, merges it automatically once validation has passed, and dispatches the publish workflow.
- `publish.yml` runs after merge to `master` and pushes `sweet-ime-bin/` to its AUR git repository when the `AUR_SSH_PRIVATE_KEY` repository secret is configured.

The merge is automatic because the same job already validated the package in a clean Arch container before opening the PR. If the auto-merge fails, the PR stays open for manual review.

## Local validation

Docker is required:

```sh
scripts/ci-build.sh sweet-ime-bin
```

Refresh `.SRCINFO` without changing checksums:

```sh
scripts/refresh-srcinfo.sh sweet-ime-bin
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
4. Confirm that `https://aur.archlinux.org/packages/sweet-ime-bin` exists.

The publisher uses a pinned `aur.archlinux.org` Ed25519 host key and never force-pushes to AUR.
