#!/usr/bin/env python3
"""Add versioned Craft ebuilds without removing existing versions."""
import datetime
import json
import os
from pathlib import Path
import re
import tomllib
import urllib.request

PACKAGES = {
    "vectorcraft": "media-gfx",
    "photocraft": "media-gfx",
    "pdfcraft": "app-office",
}


def fetch(url, api=False):
    headers = {"User-Agent": "emcyc-overlay-craft-updater"}
    if api:
        headers["Authorization"] = "Bearer " + os.environ["GH_TOKEN"]
        headers["Accept"] = "application/vnd.github+json"
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=60) as response:
        return response.read().decode()


for name, category in PACKAGES.items():
    release = json.loads(fetch(f"https://api.github.com/repos/storytold/{name}/releases/latest", True))
    tag = release["tag_name"]
    match = re.fullmatch(r"v(\d+\.\d+\.\d+)", tag)
    if not match or release["prerelease"] or release["draft"]:
        raise RuntimeError(f"Unexpected release: {name} {tag}")
    version = match[1]
    key = lambda v: tuple(map(int, v.split(".")))
    directory = Path(category) / name
    versions = {}
    for path in directory.glob(f"{name}-*.ebuild"):
        found = re.fullmatch(re.escape(name) + r"-(\d+\.\d+\.\d+)\.ebuild", path.name)
        if found:
            versions[found[1]] = path
    if not versions:
        raise RuntimeError(f"No base ebuild for {name}")
    newest = max(versions, key=key)
    if key(version) <= key(newest):
        continue
    sha = json.loads(fetch(f"https://api.github.com/repos/storytold/{name}/commits/{tag}", True))["sha"]
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise RuntimeError("Invalid upstream commit")
    cargo = tomllib.loads(fetch(f"https://raw.githubusercontent.com/storytold/{name}/{sha}/Cargo.toml"))
    package = cargo["workspace"]["package"]
    if package["version"] != version:
        raise RuntimeError(f"Version mismatch for {name}")
    rust = package["rust-version"]
    if not re.fullmatch(r"\d+\.\d+(?:\.\d+)?", rust):
        raise RuntimeError("Invalid Rust version")
    date = release["published_at"][:10]
    datetime.date.fromisoformat(date)
    content = versions[newest].read_text()
    content, n = re.subn(r'^RUST_MIN_VER="[^"]+"$', f'RUST_MIN_VER="{rust}"', content, flags=re.M)
    if n != 1:
        raise RuntimeError(f"Missing Rust version in {name}")
    content, n = re.subn(rf'^{name.upper()}_RELEASE_DATE="[^"]+"$', f'{name.upper()}_RELEASE_DATE="{date}"', content, flags=re.M)
    if n != 1:
        raise RuntimeError(f"Missing release date in {name}")
    (directory / f"{name}-{version}.ebuild").write_text(content)
    print(f"{category}/{name}: {newest} -> {version}")
