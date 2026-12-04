#!/usr/bin/env python3
"""Update sweet-ime AUR PKGBUILD versions from upstream GitHub releases.

This script only updates versions, upstream-pinned dictionary inputs, and the
bin package's checksum arrays. It does not regenerate .SRCINFO; use
scripts/refresh-srcinfo.sh after it, then scripts/ci-build.sh for validation.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

UPSTREAM = "frost-1256/sweet-ime"


def fetch_bytes(url: str) -> bytes:
    headers = {"User-Agent": "sweet-ime-aur-updater"}
    token = os.environ.get("GITHUB_TOKEN")
    if token and url.startswith("https://api.github.com/"):
        headers["Authorization"] = f"Bearer {token}"
    request = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(request, timeout=30) as response:
        return response.read()


def fetch_text(url: str) -> str:
    return fetch_bytes(url).decode("utf-8")


def read_scalar(text: str, name: str) -> str:
    match = re.search(rf"^{re.escape(name)}=(.+)$", text, re.MULTILINE)
    if not match:
        raise ValueError(f"PKGBUILD has no {name}= line")
    return match.group(1).strip().strip("'\"")


def replace_scalar(text: str, name: str, value: str) -> str:
    updated, count = re.subn(
        rf"^{re.escape(name)}=.*$",
        f"{name}={value}",
        text,
        count=1,
        flags=re.MULTILINE,
    )
    if count != 1:
        raise ValueError(f"could not replace {name}= in PKGBUILD")
    return updated


def replace_array(text: str, name: str, values: list[str]) -> str:
    lines = "\n".join(f"  '{value}'" for value in values)
    replacement = f"{name}=(\n{lines}\n)"
    updated, count = re.subn(
        rf"(?ms)^{re.escape(name)}=\(\n.*?\n\)",
        replacement,
        text,
        count=1,
    )
    if count != 1:
        raise ValueError(f"could not replace {name} array in PKGBUILD")
    return updated


def latest_release(version_override: str | None) -> dict:
    if version_override:
        tag = version_override if version_override.startswith("v") else f"v{version_override}"
        url = f"https://api.github.com/repos/{UPSTREAM}/releases/tags/{tag}"
    else:
        url = f"https://api.github.com/repos/{UPSTREAM}/releases/latest"
    return json.loads(fetch_text(url))


def release_file(tag: str, path: str) -> str:
    return fetch_text(f"https://raw.githubusercontent.com/{UPSTREAM}/{tag}/{path}")


def update_source_package(path: Path, release: dict) -> dict | None:
    text = path.read_text(encoding="utf-8")
    old_version = read_scalar(text, "pkgver")
    tag = release["tag_name"]
    new_version = tag.removeprefix("v")
    if old_version == new_version:
        return None

    workflow = release_file(tag, ".github/workflows/windows.yml")
    mozc_match = re.search(r"MOZC_REF:\s*([0-9a-f]{40})", workflow)
    if not mozc_match:
        raise ValueError(f"could not find MOZC_REF in upstream workflow at {tag}")
    mozc_commit = mozc_match.group(1)

    package_script = release_file(tag, "scripts/package-linux.sh")
    sudachi_match = re.search(r'SUDACHI_VER="?([0-9]+)"?', package_script)
    if not sudachi_match:
        raise ValueError(f"could not find SUDACHI_VER in upstream package script at {tag}")
    sudachi_version = sudachi_match.group(1)

    text = replace_scalar(text, "pkgver", new_version)
    text = replace_scalar(text, "pkgrel", "1")
    text = replace_scalar(text, "_mozc_commit", mozc_commit)
    text = replace_scalar(text, "_sudachi_version", sudachi_version)
    path.write_text(text, encoding="utf-8")
    return {
        "package": "sweet-ime",
        "old": old_version,
        "new": new_version,
        "mozc_commit": mozc_commit,
        "sudachi_version": sudachi_version,
    }


def sha256sums_from_release(release: dict) -> dict[str, str]:
    asset = next(
        (asset for asset in release.get("assets", []) if asset.get("name") == "SHA256SUMS"),
        None,
    )
    if asset is None:
        tag = release["tag_name"]
        url = f"https://github.com/{UPSTREAM}/releases/download/{tag}/SHA256SUMS"
    else:
        url = asset["browser_download_url"]
    result: dict[str, str] = {}
    for line in fetch_text(url).splitlines():
        fields = line.split()
        if len(fields) == 2 and re.fullmatch(r"[0-9a-f]{64}", fields[0]):
            result[fields[1]] = fields[0]
    return result


def update_bin_package(path: Path, release: dict) -> dict | None:
    text = path.read_text(encoding="utf-8")
    old_version = read_scalar(text, "pkgver")
    tag = release["tag_name"]
    new_version = tag.removeprefix("v")
    if old_version == new_version:
        return None

    checksums = sha256sums_from_release(release)
    required = {
        "sha256sums_x86_64": f"SweetIME-Linux-x86_64.tar.gz",
        "sha256sums_aarch64": f"SweetIME-Linux-aarch64.tar.gz",
    }
    for array, asset_name in required.items():
        if asset_name not in checksums:
            raise ValueError(f"{asset_name} is missing from upstream SHA256SUMS at {tag}")

    text = replace_scalar(text, "pkgver", new_version)
    text = replace_scalar(text, "pkgrel", "1")
    for array, asset_name in required.items():
        text = replace_array(text, array, [checksums[asset_name]])
    path.write_text(text, encoding="utf-8")
    return {"package": "sweet-ime-bin", "old": old_version, "new": new_version}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("packages", nargs="+", choices=["sweet-ime", "sweet-ime-bin"])
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--version", help="update to this upstream version instead of latest")
    parser.add_argument("--output", type=Path, default=Path("updates.json"))
    args = parser.parse_args()

    release = latest_release(args.version)
    if release.get("draft"):
        raise ValueError("upstream release is a draft")
    updates = []
    for package in args.packages:
        path = args.root / package / "PKGBUILD"
        if package == "sweet-ime":
            update = update_source_package(path, release)
        else:
            update = update_bin_package(path, release)
        if update:
            update["tag"] = release["tag_name"]
            update["release_url"] = release["html_url"]
            updates.append(update)

    args.output.write_text(json.dumps({"updates": updates}, indent=2) + "\n", encoding="utf-8")
    if updates:
        print(json.dumps({"updates": updates}, indent=2))
    else:
        print("all packages are up to date")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print(f"update_versions.py: error: {error}", file=sys.stderr)
        raise SystemExit(1)
