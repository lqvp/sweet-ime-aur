#!/usr/bin/env python3
"""Render branch, title and body files for an AUR update PR."""

import json
from pathlib import Path

updates = json.load(open("updates.json", encoding="utf-8"))["updates"]
if not updates:
    raise SystemExit("updates.json contains no updates")

version = updates[0]["new"]
release_url = updates[0]["release_url"]
package_names = [update["package"] for update in updates]
packages = ", ".join(f"`{package}`" for package in package_names)
lines = [
    f"Upstream release: {release_url}",
    "",
    "Updated packages:",
    *[f"- `{update['package']}`: {update['old']} -> {update['new']}" for update in updates],
    "",
    "Validation performed by the update workflow before opening this PR:",
    f"- `scripts/refresh-srcinfo.sh --update-checksums {' '.join(package_names)}`",
    f"- `scripts/ci-build.sh {' '.join(package_names)}`",
    "",
    "After this is merged, `publish.yml` pushes the changed package repositories to the AUR when `AUR_SSH_PRIVATE_KEY` is configured.",
]

Path("pr-body.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
Path("update-branch.txt").write_text(f"aur-update/v{version}", encoding="utf-8")
Path("update-title.txt").write_text(
    f"chore: update sweet-ime AUR packages to {version}", encoding="utf-8"
)
print(f"branch=aur-update/v{version}")
print(f"packages={packages}")
